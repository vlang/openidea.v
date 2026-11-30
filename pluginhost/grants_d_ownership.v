module pluginhost

import json2
import os
import pluginapi

fn (h &PluginHost) decide(request &GrantRequest) Decision {
	mut grant := h.grant_for(&request.subject) or { return Decision{ pending: request.required.clone() } }
	retain_declared_hosts(mut grant, request)
	if !grant.confirmed {
		h.publish_grant(&request.subject, &grant)
		return Decision{ pending: request.required.clone() }
	}
	mut missing := []string{}
	for cap in request.required { if cap !in grant.granted { missing << cap.clone() } }
	if missing.len > 0 && !grant.ask_on_use {
		h.publish_grant(&request.subject, &grant)
		return Decision{ pending: missing }
	}
	grant.version = request.version.clone()
	grant.hash = request.package_hash.clone()
	mut granted := []string{}
	for cap in request.required { if cap in grant.granted { granted << cap.clone() } }
	for cap in request.optional { if cap in grant.granted { granted << cap.clone() } }
	if 'net:ask' in granted {
		for host in grant.net_hosts { granted << 'net:${host}' }
	}
	h.publish_grant(&request.subject, &grant)
	return Decision{ allowed: true, granted: granted, pending: missing }
}

// A decision can remove obsolete host approvals even when consent is still
// required. Publish that mutation before the caller persists the ledger.
fn (h &PluginHost) publish_grant(subject &string, grant &Grant) {
	h.sync_api_grant(subject, grant)
	mut state := <-h.cell.get().state
	state.ledger[subject.clone()] = grant.clone()
	h.cell.get().state <- state
}

fn retain_declared_hosts(mut grant Grant, request &GrantRequest) {
	if 'net:ask' !in request.required && 'net:ask' !in request.optional { grant.net_hosts.clear() }
	for cap in grant.setting_hosts.keys() {
		if cap !in request.required && cap !in request.optional { grant.setting_hosts.delete(cap) }
	}
}

fn revoke_grant_capability(mut grant Grant, capability &string) {
	grant.granted = grant.granted.filter(it != *capability)
	if capability.starts_with('net:') && !capability.starts_with('net:setting:') && *capability != 'net:ask' {
		host := capability.all_after('net:')
		mut hosts := []string{}
		for remembered in grant.net_hosts { if remembered != host { hosts << remembered.clone() } }
		grant.net_hosts = hosts
	}
	if *capability == 'net:ask' { grant.net_hosts.clear() }
	grant.setting_hosts.delete(*capability)
	grant.binaries.delete(*capability)
	for project in grant.project_binaries.keys() {
		grant.project_binaries[project].delete(*capability)
	}
}

fn request_for(subject &string, m &Manifest, hash &string, declared &[]string) GrantRequest {
	mut optional := m.optional.clone()
	for cap in *declared { if !m.declares(&cap) && cap !in optional { optional << cap.clone() } }
	return GrantRequest{ subject: subject.clone(), plugin_id: m.id.clone(), version: m.version.clone(), package_hash: hash.clone(), required: m.required.clone(), optional: optional }
}

fn (h &PluginHost) record_consent(request &GrantRequest, consent &Consent, agent_jar ?BinaryGrant) {
	mut accepted := []string{}
	mut granted := request.required.clone()
	for cap in request.optional {
		if consent.accepts(&cap) {
			accepted << cap.clone()
			if cap !in granted { granted << cap.clone() }
		}
	}
	old := h.grant_for(&request.subject) or { Grant{} }
	mut binaries := old.binaries.clone()
	for cap in granted {
		if cap.starts_with('process:') {
			program := cap.all_after('process:')
			pin := if path := old.program_choices[cap] {
				approve_binary(&path) or { continue }
			} else {
				h.resolve_binary(&program) or { continue }
			}
			binaries[cap.clone()] = pin
		} else if cap == 'java.agent' {
			if jar := agent_jar { binaries[cap.clone()] = jar.clone() }
		}
	}
	mut retained := old.granted.clone()
	for cap in granted { if cap !in retained { retained << cap.clone() } }
	mut declined := old.declined.clone()
	for cap in request.optional {
		if cap in accepted {
			declined = declined.filter(it != cap)
		} else if cap !in retained && cap !in declined {
			declined << cap.clone()
		}
	}
	mut grant := Grant{ confirmed: true, ask_on_use: false, version: request.version.clone(), hash: request.package_hash.clone(), granted: retained, declined: declined, binaries: binaries, program_choices: old.program_choices.clone(), net_hosts: old.net_hosts.clone(), setting_hosts: old.setting_hosts.clone(), project_binaries: old.project_binaries.clone() }
	retain_declared_hosts(mut grant, request)
	mut state := <-h.cell.get().state
	state.ledger[request.subject.clone()] = grant.clone()
	h.cell.get().state <- state
	h.sync_api_grant(&request.subject, &grant)
	h.save_ledger()
}

fn (h &PluginHost) save_ledger() {
	state := <-h.cell.get().state
	mut ledger := state.ledger.clone()
	h.cell.get().state <- state
	for subject in ledger.keys() {
		if current := h.grant_for(&subject) { ledger[subject.clone()] = current.clone() }
	}
	mut state_next := <-h.cell.get().state
	state_next.ledger = ledger.clone()
	migrated := !state_next.needs_migration
	h.cell.get().state <- state_next
	for subject, grant in ledger { h.sync_api_grant(&subject, &grant) }
	path := os.join_path(h.cell.get().plugins_dir.clone(), 'grants.v.json')
	write_native_ledger(&path, NativeLedgerFile{ format: 1, migrated: migrated, grants: ledger }) or {
		h.emit(none, HostEvent{ kind: 'warning', body: 'saving plugin grants: ${err}' })
	}
	h.refresh_pins()
	mut changed := <-h.cell.get().state
	if changed.languages.len > 0 { changed.language_revision++ }
	h.cell.get().state <- changed
}

fn write_native_ledger(path &string, ledger NativeLedgerFile) ! {
	encoded := json2.encode(ledger)
	temporary := *path + '.tmp'
	os.write_file(temporary.clone(), encoded) or { return err }
	os.mv(temporary, path.clone()) or { return err }
}

fn (h &PluginHost) refresh_pins() {
	state := <-h.cell.get().state
	ledger := state.ledger.clone()
	h.cell.get().state <- state
	mut pins := map[string]BinaryGrant{}
	mut project_pins := map[string]BinaryGrant{}
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		subject := p.subject()
		if grant := ledger[subject] {
			for root, entries in grant.project_binaries {
				for cap, pin in entries {
					if cap in grant.granted {
						project_pins[compound([p.id().clone(), cap.clone(), root.clone()])] = pin.clone()
					}
				}
			}
			data := <-p.cell.get().state
			extra := data.meta.declared_extra.clone()
			p.cell.get().state <- data
			mut declared := p.manifest().required.clone()
			declared << p.manifest().optional.clone()
			declared << extra
			for cap in declared {
				if (cap.starts_with('process:') || cap == 'java.agent') && cap in grant.granted {
					if pin := grant.binaries[cap] {
						pins[compound([p.id().clone(), cap.clone()])] = pin.clone()
					}
				}
			}
		}
	}
	mut current := <-h.cell.get().state
	if current.pins != pins { current.language_revision++ }
	current.pins = pins
	current.project_pins = project_pins
	h.cell.get().state <- current
	h.sync_api_pins()
}

fn (h &PluginHost) resolve_binary(program &string) ?BinaryGrant {
	state := <-h.cell.get().state
	getter := state.path_var
	h.cell.get().state <- state
	path := getter() or { '' }
	if os.is_abs_path(program.clone()) || program.contains(os.path_separator) {
		return approve_binary(program) or { none }
	}
	for dir in path.split(os.path_delimiter) {
		if !os.is_abs_path(dir.clone()) { continue }
		file := os.join_path(dir.clone(), program.clone())
		if os.is_file(file.clone()) && os.is_executable(file.clone()) {
			return approve_binary(&file) or { none }
		}
	}
	return none
}

fn agent_jar_grant(manifest &Manifest, dir &string) ?BinaryGrant {
	jar := manifest.java_agent_jar or { return none }
	path := os.join_path(dir.clone(), jar.clone())
	hash := file_hash(&path) or { return none }
	return BinaryGrant{ path: path, hash: hash }
}

fn (h &PluginHost) migrate_grants(installed &[]string) {
	state := <-h.cell.get().state
	needed := state.needs_migration
	ledger := state.ledger.clone()
	h.cell.get().state <- state
	if !needed { return }
	mut requests := []GrantRequest{}
	empty_hash := ''.to_owned()
	empty_caps := []string{}
	for dir in *installed {
		manifest := h.cell.get().services.load_manifest(&dir) or { continue }
		subject := 'installed:${manifest.id}'
		requests << request_for(&subject, &manifest, &empty_hash, &empty_caps)
	}
	migrated := h.cell.get().services.migrate_ledger(&requests, &ledger) or {
		h.emit(none, HostEvent{ kind: 'dependency_unavailable', body: err.msg() })
		return
	}
	mut complete := <-h.cell.get().state
	complete.ledger = migrated.clone()
	complete.needs_migration = false
	h.cell.get().state <- complete
	for subject, grant in migrated { h.sync_api_grant(&subject, &grant) }
	h.save_ledger()
}

pub fn (h &PluginHost) grant(id &string, consent &Consent) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	if p.cell.get().invalid { return error("the plugin's manifest is invalid") }
	hash := h.package_hash_of(&p)
	data := <-p.cell.get().state
	extras := data.meta.declared_extra.clone()
	p.cell.get().state <- data
	subject := p.subject()
	request := request_for(&subject, p.manifest(), &hash, &extras)
	h.record_consent(&request, consent, agent_jar_grant(p.manifest(), p.dir()))
	h.restart_after_grant(&p)
	return h.info(&p)
}

fn (h &PluginHost) restart_after_grant(p &LoadedPlugin) {
	h.stop(p)
	if !h.is_disabled(p.id()) { h.start(p) }
	h.settle_dependents(p.id())
	h.changed()
}

pub fn (h &PluginHost) revoke_net_host(id &string, host &string) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	subject := p.subject()
	mut grant := h.grant_for(&subject) or { return error('host is not remembered for this plugin') }
	if *host !in grant.net_hosts { return error('host is not remembered for this plugin') }
	grant.net_hosts = grant.net_hosts.filter(it != *host)
	h.store_grant(&subject, grant)
	h.restart_after_grant(&p)
	return h.info(&p)
}

fn (h &PluginHost) store_grant(subject &string, grant Grant) {
	h.sync_api_grant(subject, &grant)
	mut state := <-h.cell.get().state
	state.ledger[subject.clone()] = grant
	h.cell.get().state <- state
	h.save_ledger()
}

fn setting_cap(setting &string, http bool) string {
	return if http { 'net.http:setting:${*setting}' } else { 'net:setting:${*setting}' }
}

fn setting_key(cap &string) ?string {
	if cap.starts_with('net:setting:') { return cap.all_after('net:setting:') }
	if cap.starts_with('net.http:setting:') { return cap.all_after('net.http:setting:') }
	return none
}

pub fn (h &PluginHost) net_setting_host(id &string, setting &string, value &string) !string {
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	cap := setting_cap(setting, false)
	cap_http := setting_cap(setting, true)
	if !p.manifest().declares(&cap) && !p.manifest().declares(&cap_http) {
		return error('plugin ${*id} does not declare a setting grant for ${*setting}')
	}
	result := pluginapi.setting_host(value) or { return err }
	return result.value or { return error('${*value} holds no host') }
}

pub fn (h &PluginHost) approve_net_setting(id &string, setting &string, http bool, expected &string) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	cap := setting_cap(setting, http)
	if !p.manifest().declares(&cap) { return error('plugin ${*id} does not declare ${cap}') }
	state := <-h.cell.get().state
	session_only := state.session_hosts_only
	h.cell.get().state <- state
	api := h.api_for(&p)
	defer { drop_owned(api) }
	encoded := api.setting(&pluginapi.Scope{}, setting) or { return error('setting ${*setting} holds no value') }
	decoded := json2.decode[json2.Any](encoded) or { return error('setting ${*setting} holds no string value') }
	value := if decoded is string {
		decoded.clone()
	} else {
		return error('setting ${*setting} holds no string value')
	}
	host := h.net_setting_host(id, setting, &value) or { return err }
	if host != *expected {
		return error('setting ${*setting} now holds ${host}, not ${*expected}: approve the new value instead')
	}
	subject := p.subject()
	if !session_only {
		mut grant := h.grant_for(&subject) or { return error('plugin ${*id} does not have ${cap} granted') }
		if cap !in grant.granted { return error('plugin ${*id} does not have ${cap} granted') }
		grant.setting_hosts[cap.clone()] = host.clone()
		h.store_grant(&subject, grant)
	}
	h.stop(&p)
	if session_only {
		mut current := <-h.cell.get().state
		current.session_setting_hosts[id.clone()][cap.clone()] = host.clone()
		h.cell.get().state <- current
		h.cell.get().shared.set_session_setting_host(id, &cap, &pluginapi.Scope{ present: true, window: host.clone() })
	}
	if !h.is_disabled(id) { h.start(&p) }
	h.settle_dependents(id)
	h.changed()
	return h.info(&p)
}

pub fn (h &PluginHost) forget_net_setting(id &string, setting &string, http bool) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	cap := setting_cap(setting, http)
	subject := p.subject()
	if old := h.grant_for(&subject) {
		mut grant := old.clone()
		grant.setting_hosts.delete(cap)
		h.store_grant(&subject, grant)
	}
	mut state := <-h.cell.get().state
	state.session_setting_hosts[*id].delete(cap)
	h.cell.get().state <- state
	h.cell.get().shared.set_session_setting_host(id, &cap, &pluginapi.Scope{})
	h.restart_after_grant(&p)
	return h.info(&p)
}

pub fn (h &PluginHost) set_capability(id &string, capability &string, granted bool) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	data := <-p.cell.get().state
	extra := data.meta.declared_extra.clone()
	p.cell.get().state <- data
	if !p.manifest().declares(capability) && *capability !in extra {
		return error('plugin ${*id} does not declare ${*capability}')
	}
	subject := p.subject()
	mut grant := h.grant_for(&subject) or { return error('plugin ${*id} has not been confirmed yet') }
	if granted {
		if *capability !in grant.granted { grant.granted << capability.clone() }
		grant.declined = grant.declined.filter(it != *capability)
		if *capability == 'java.agent' {
			if jar := agent_jar_grant(p.manifest(), p.dir()) {
				grant.binaries[capability.clone()] = jar
			}
		}
		if capability.starts_with('process:') {
			program := capability.all_after('process:')
			pin := if path := grant.program_choices[*capability] {
				approve_binary(&path) or { BinaryGrant{} }
			} else {
				h.resolve_binary(&program) or { BinaryGrant{} }
			}
			if pin.path.len > 0 { grant.binaries[capability.clone()] = pin }
		}
	} else {
		revoke_grant_capability(mut grant, capability)
		mut state := <-h.cell.get().state
		state.session_setting_hosts[*id].delete(*capability)
		h.cell.get().state <- state
		h.cell.get().shared.set_session_setting_host(id, capability, &pluginapi.Scope{})
	}
	h.store_grant(&subject, grant)
	h.restart_after_grant(&p)
	return h.info(&p)
}

pub fn (h &PluginHost) program_for(id &string, program &string) !string {
	return h.program_for_project(id, program, none) or { return err }
}

pub fn (h &PluginHost) program_for_project(id &string, program &string, root ?string) !string {
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	subject := p.subject()
	grant := h.grant_for(&subject) or { return error('permission denied: process:${*program}') }
	cap := 'process:${*program}'
	if !grant.confirmed || cap !in grant.granted { return error('permission denied: ${cap}') }
	mut pin := ?BinaryGrant(none)
	if project := root {
		if project_pin := grant.project_binaries[project][cap] { pin = project_pin.clone() }
	}
	if pin == none {
		if global := grant.binaries[cap] { pin = global.clone() }
	}
	binary := pin or { return error('confirm the executable for ${cap} again') }
	actual := file_hash(&binary.path) or { return error('confirm the executable for ${cap} again: ${err}') }
	if actual != binary.hash { return error('approved executable changed; confirm ${cap} again') }
	return binary.path.clone()
}

pub fn (h &PluginHost) choose_program(id &string, capability &string, root ?string, path ?string) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	if !capability.starts_with('process:') || capability.len <= 8 {
		return error('expected a process capability')
	}
	data := <-p.cell.get().state
	extras := data.meta.declared_extra.clone()
	p.cell.get().state <- data
	if !p.manifest().declares(capability) && *capability !in extras {
		return error('undeclared process capability')
	}
	program := capability.all_after('process:')
	binary := if selected := path {
		?BinaryGrant(approve_binary(&selected) or { return err })
	} else if root == none {
		h.resolve_binary(&program)
	} else {
		?BinaryGrant(none)
	}
	subject := p.subject()
	mut grant := h.grant_for(&subject) or { return error("confirm this plugin's permissions first") }
	mut allow := false
	if project := root {
		if pin := binary {
			grant.project_binaries[project.clone()][capability.clone()] = pin.clone()
		} else {
			grant.project_binaries[project].delete(*capability)
		}
		allow = path != none
		if !allow && grant.confirmed && *capability in grant.granted {
			if fallback := grant.binaries[*capability] {
				actual := file_hash(&fallback.path) or { ''.to_owned() }
				allow = actual.len > 0 && actual == fallback.hash
			}
		}
	} else if pin := binary {
		if selected := path {
			grant.program_choices[capability.clone()] = selected.clone()
		} else {
			grant.program_choices.delete(*capability)
		}
		grant.binaries[capability.clone()] = pin.clone()
		allow = true
	} else {
		grant.program_choices.delete(*capability)
		grant.binaries.delete(*capability)
	}
	if allow {
		if *capability !in grant.granted { grant.granted << capability.clone() }
		grant.declined = grant.declined.filter(it != *capability)
	} else {
		revoke_grant_capability(mut grant, capability)
	}
	h.store_grant(&subject, grant)
	h.restart_after_grant(&p)
	return h.info(&p)
}

fn (h &PluginHost) net_settings(p &LoadedPlugin) []PluginNetSetting {
	subject := p.subject()
	grant := h.grant_for(&subject) or { return []PluginNetSetting{} }
	if !grant.confirmed { return []PluginNetSetting{} }
	api := h.api_for(p)
	defer { drop_owned(api) }
	mut result := []PluginNetSetting{}
	for entry in api.net_setting_hosts(&subject) {
		cap := setting_cap(&entry.capability.key, entry.capability.http)
		if cap !in grant.granted { continue }
		result << PluginNetSetting{ setting: entry.capability.key.clone(), http: entry.capability.http, host: entry.clone().approved, pending: entry.clone().pending }
	}
	return result
}
