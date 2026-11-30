module pluginhost

import json2
import os
import pluginapi
import time

struct PendingUninstall implements IClone {
mut:
	id      string
	name    string
	version string
	flat    bool
	secrets []string
	error   ?string
}

fn (h &PluginHost) signature(id &string, src &string) Signature {
	mut previous := ''
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if *p.id() == *id {
			previous = p.dir().clone()
			break
		}
	}
	return h.cell.get().services.signature(id, src, &previous)
}

pub fn (h &PluginHost) preview_install(src &string) !InstallPreview {
	pkg, prepared := h.validate_package(src) or { return err }
	signature := h.signature(&pkg.manifest.id, src)
	if problem := signature.problem { return error('refusing ${pkg.manifest.id}: ${problem}') }
	mut replaces := ?string(none)
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if *p.id() == pkg.manifest.id {
			replaces = p.manifest().version.clone()
			break
		}
	}
	subject := 'installed:${pkg.manifest.id}'
	grant := if replaces != none { h.grant_for(&subject) } else { ?Grant(none) }
	mut capabilities := capability_infos(&pkg.manifest, &prepared.capabilities, clone_optional_grant(&grant))
	annotate_java_agent_vm_options(mut capabilities, &pkg.manifest)
	capabilities.sort_with_compare(fn (a &CapabilityInfo, b &CapabilityInfo) int {
		if a.risk != b.risk { return b.risk - a.risk }
		return compare_strings(a.id, b.id)
	})
	mut needs_consent := signature.publisher == none || signature.signer_changed
	if g := clone_optional_grant(&grant) {
		if !g.confirmed { needs_consent = true }
		for cap in capabilities {
			if !cap.granted && !(cap.optional && cap.id in g.declined) { needs_consent = true }
		}
	} else {
		needs_consent = true
	}
	docs := h.cell.get().services.docs(&pkg) or { PluginDocs{ description: pkg.manifest.description.clone() } }
	return InstallPreview{
		id:             pkg.manifest.id.clone()
		name:           pkg.manifest.name.clone()
		version:        pkg.manifest.version.clone()
		description:    docs.description.clone()
		authors:        pkg.manifest.authors.clone()
		has_code:       pkg.manifest.wasm != none
		capabilities:   capabilities
		contributions:  counts(&pkg.manifest)
		warnings:       prepared.warnings.clone()
		replaces:       replaces
		unsigned:       signature.publisher == none
		publisher:      signature.clone().publisher
		signer_changed: signature.signer_changed
		needs_consent:  needs_consent
	}
}

pub fn (h &PluginHost) install_from_dir(src &string, consent &Consent) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	pkg, prepared := h.validate_package(src) or { return err }
	id := pkg.manifest.id.clone()
	mut found := false
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if *p.id() != id { continue }
		found = true
		h.check_not_uninstalling(p) or { return err }
		if p.cell.get().source != .installed {
			return error('a development plugin with id ${id} is loaded from ${*p.dir()}')
		}
	}
	if !found { h.check_uninstall_pending(&id) or { return err } }
	signature := h.signature(&id, src)
	if problem := signature.problem { return error('refusing ${id}: ${problem}') }
	if !consent.signer_change && signature.signer_changed {
		return error('refusing ${id}: it is signed by another key than the installed version; confirm the change of signer')
	}
	if reason := signature.revoked {
		return error('${id} ${pkg.manifest.version} was revoked: ${reason}')
	}
	mut files := prepared.files.clone()
	if wasm := pkg.manifest.wasm { files << wasm.clone() }
	hash := h.cell.get().services.package_hash(src, &files) or { return err }
	root := os.join_path(h.cell.get().plugins_dir.clone(), id.clone())
	current := active_dir(&root)
	same_dir := if active := clone_optional_string(&current) {
		os.real_path(src.clone()) == os.real_path(active.clone())
	} else {
		false
	}
	subject := 'installed:${id}'
	old_grant := h.grant_for(&subject)
	h.unload(&id)
	mut previous := ?string(none)
	if same_dir {
		active := current or { return error('the installed version is missing') }
		os.write_file(os.join_path(active.clone(), '.package-hash'), hash.clone()) or { return err }
	} else {
		installed := h.cell.get().services.install_version(src, &root, &pkg.manifest.version, &files, &hash) or { return err }
		previous = maybe_string_value(&installed)
		destination := os.join_path(root.clone(), pkg.manifest.version.clone())
		h.cell.get().services.copy_signature(src, &destination) or { h.emit(none, HostEvent{ kind: 'warning', body: err.msg() }) }
	}
	request := request_for(&subject, &pkg.manifest, &hash, &prepared.capabilities)
	dir := active_dir(&root) or { return error('the installed version is missing') }
	h.record_consent(&request, consent, agent_jar_grant(&pkg.manifest, &dir))
	h.load_dir(&dir, .installed, none)
	if before := previous {
		if mut loaded := h.get(&id) {
			defer { loaded.drop() }
			if loaded.status() == .failed {
				data := <-loaded.cell.get().state
				reason := data.meta.error or { 'it failed to load' }
				loaded.cell.get().state <- data
				h.roll_back(&id, &before, &pkg.manifest.version, clone_optional_grant(&old_grant))
				h.settle_dependents(&id)
				h.changed()
				return error('${pkg.manifest.name} ${pkg.manifest.version} could not start (${reason}); version ${before} was restored')
			}
		}
		if pkg.manifest.wasm != none {
			mut state := <-h.cell.get().state
			state.updates[id.clone()] = PendingUpdate{ previous: before.clone(), grant: clone_optional_grant(&old_grant) }
			h.cell.get().state <- state
		}
	}
	h.cell.get().services.prune_versions(&root) or { h.emit(none, HostEvent{ kind: 'warning', body: err.msg() }) }
	h.settle_dependents(&id)
	h.changed()
	return h.info_of(&id) or { return err }
}

fn (h &PluginHost) roll_back(id &string, previous &string, failed &string, grant ?Grant) {
	if mut p := h.get(id) {
		defer { p.drop() }
		h.check_not_uninstalling(&p) or { return }
	} else {
		h.check_uninstall_pending(id) or { return }
	}
	root := os.join_path(h.cell.get().plugins_dir.clone(), id.clone())
	h.unload(id)
	h.cell.get().services.activate_version(&root, previous) or {
		h.emit(none, HostEvent{ kind: 'warning', body: 'rolling back ${*id}: ${err}' })
		return
	}
	if *failed != *previous { os.rmdir_all(os.join_path(root.clone(), failed.clone())) or {} }
	subject := 'installed:${*id}'
	mut state := <-h.cell.get().state
	if old := grant {
		state.ledger[subject.clone()] = old.clone()
		h.sync_api_grant(&subject, &old)
	} else {
		state.ledger.delete(subject.clone())
		h.cell.get().shared.remove_grant(&subject)
	}
	state.updates.delete(*id)
	h.cell.get().state <- state
	h.save_ledger()
	if dir := active_dir(&root) { h.load_dir(&dir, .installed, none) }
}

fn (h &PluginHost) roll_back_failed_update(p &LoadedPlugin, reason &string, client ?string) ?string {
	mut state := <-h.cell.get().state
	pending := if update := state.updates[*p.id()] {
		?PendingUpdate(update.clone())
	} else {
		?PendingUpdate(none)
	}
	state.updates.delete(*p.id())
	h.cell.get().state <- state
	update := pending or { return none }
	mut acquired := false
	// Activation can already be inside the lifecycle transaction. Bound this wait.
	select {
		_ := <-h.cell.get().lifecycle {
			acquired = true
		}
		5 * time.second {
		}
	}
	h.roll_back(p.id(), &update.previous, &p.manifest().version, update.clone().grant)
	if acquired { h.cell.get().lifecycle <- true }
	message := '${p.manifest().name} ${p.manifest().version} failed to start (${*reason}); version ${update.previous} was restored'
	h.emit(client, HostEvent{ kind: 'notification', plugin_id: p.id().clone(), level: 'warning', title: '${p.manifest().name} update rolled back', body: message.clone() })
	h.changed()
	return message
}

pub fn (h &PluginHost) roll_back_update(id &string) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	if p.cell.get().source != .installed {
		return error('only installed plugins have versions to roll back to')
	}
	root := os.join_path(h.cell.get().plugins_dir.clone(), id.clone())
	previous := previous_version(&root) or { return error('${*id} has no earlier version to roll back to') }
	subject := p.subject()
	grant := h.grant_for(&subject)
	h.roll_back(id, &previous, &p.manifest().version, grant)
	h.changed()
	return h.info_of(id) or { return err }
}

fn (h &PluginHost) package_hash_of(p &LoadedPlugin) string {
	if p.cell.get().source != .installed { return '' }
	file := os.join_path(p.dir().clone(), '.package-hash')
	if hash := os.read_file(file.clone()) { return hash.trim_space().clone() }
	prepared := h.prepare(&p.cell.get().pkg) or { PreparedSet{} }
	mut files := prepared.files.clone()
	if wasm := p.manifest().wasm { files << wasm.clone() }
	hash := h.cell.get().services.package_hash(p.dir(), &files) or { return '' }
	os.write_file(file, hash.clone()) or {}
	return hash
}

fn (h &PluginHost) check_uninstall_pending(id &string) ! {
	file := os.join_path(h.cell.get().plugins_dir.clone(), '.uninstall', '${*id}.json')
	if os.exists(file) { return error('Uninstall incomplete; retry Uninstall to finish cleanup.') }
}

fn (h &PluginHost) remember_uninstall(pending &PendingUninstall) ! {
	if !safe_segment(&pending.id) || !safe_segment(&pending.version) {
		return error('invalid plugin cleanup identity')
	}
	dir := os.join_path(h.cell.get().plugins_dir.clone(), '.uninstall')
	os.mkdir_all(dir.clone()) or { return err }
	os.write_file(os.join_path(dir, '${pending.id}.json'), json2.encode(pending.clone())) or { return err }
}

fn safe_segment(value &string) bool {
	return value.len > 0 && !value.starts_with('.') && !value.contains('/') && !value.contains('\\')
}

fn cleanup_path(root &string, path &string) ! {
	base := os.real_path(root.clone())
	normalized := os.norm_path(path.clone())
	if !normalized.starts_with(base + os.path_separator) {
		return error('invalid plugin cleanup path')
	}
	mut current := normalized.clone()
	for current != base {
		if os.is_link(current.clone()) { return error('refusing symlink in plugin cleanup path') }
		next := os.dir(current.clone())
		if next == current { return error('invalid plugin cleanup parent') }
		current = next
	}
}

fn (h &PluginHost) restore_pending_uninstalls() {
	directory := os.join_path(h.cell.get().plugins_dir.clone(), '.uninstall')
	entries := os.ls(directory.clone()) or { return }
	for name in entries {
		text := os.read_file(os.join_path(directory.clone(), name.clone())) or { continue }
		pending := json2.decode[PendingUninstall](text) or { continue }
		if !safe_segment(&pending.id) || !safe_segment(&pending.version) { continue }
		mut state := <-h.cell.get().state
		exists := pending.id in state.plugins
		h.cell.get().state <- state
		if exists { continue }
		dir := if pending.flat {
			os.join_path(h.cell.get().plugins_dir.clone(), pending.id.clone())
		} else {
			os.join_path(h.cell.get().plugins_dir.clone(), pending.id.clone(), pending.version.clone())
		}
		mut manifest := placeholder_manifest(&dir)
		manifest.id = pending.id.clone()
		manifest.name = pending.name.clone()
		manifest.version = pending.version.clone()
		mut secrets := []Declaration{}
		for secret in pending.secrets { secrets << Declaration{ key: secret.clone() } }
		manifest.contributes['secrets'] = secrets
		p := h.new_loaded(Package{ manifest: manifest, dir: dir }, .installed, none, false)
		mut data := <-p.cell.get().state
		data.meta.uninstalling = true
		data.meta.status = .failed
		data.meta.error = pending.error or { 'Uninstall incomplete; retry Uninstall to finish cleanup.' }
		p.cell.get().state <- data
		mut update := <-h.cell.get().state
		update.plugins[pending.id.clone()] = p
		h.cell.get().state <- update
	}
}

pub fn (h &PluginHost) uninstall(id &string) ! {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	if p.cell.get().source != .installed {
		return error('development plugins are removed by deleting them from .openidea/plugins or unlinking them')
	}
	mut names := []string{}
	for declaration in p.manifest().contributes['secrets'] { names << declaration.key.clone() }
	mut pending := PendingUninstall{ id: id.clone(), name: p.manifest().name.clone(), version: p.manifest().version.clone(), flat: *p.dir() == os.join_path(h.cell.get().plugins_dir.clone(), id.clone()), secrets: names.clone() }
	if !p.cell.get().invalid { h.remember_uninstall(&pending) or { return err } }
	h.cell.get().shared.block_prompts(id)
	_ := <-p.cell.get().activating
	mut data := <-p.cell.get().state
	data.meta.uninstalling = true
	data.meta.status = .disabled
	p.cell.get().state <- data
	p.cell.get().activating <- true
	h.stop(&p)
	h.cleanup_install(&p, &names) or {
		pending.error = err.msg()
		if !p.cell.get().invalid { h.remember_uninstall(&pending) or {} }
		h.set_failed(&p, err.msg())
		h.changed()
		return err
	}
	subject := p.subject()
	mut state := <-h.cell.get().state
	state.updates.delete(*id)
	state.ledger.delete(subject.clone())
	h.cell.get().shared.remove_grant(&subject)
	state.persisted.disabled = state.persisted.disabled.filter(it != *id)
	if theme := state.persisted.theme {
		if theme.plugin == *id { state.persisted.theme = none }
	}
	h.cell.get().state <- state
	h.save_ledger()
	h.save_state()
	journal := os.join_path(h.cell.get().plugins_dir.clone(), '.uninstall', '${*id}.json')
	if os.exists(journal.clone()) {
		os.rm(journal) or {
			h.set_failed(&p, err.msg())
			h.changed()
			return err
		}
	}
	h.unload(id)
	h.reconcile()
	h.changed()
}

fn (h &PluginHost) cleanup_install(p &LoadedPlugin, names &[]string) ! {
	h.cell.get().services.remove_database_sources(p.id()) or { return err }
	data := os.join_path(h.cell.get().plugins_dir.clone(), '.data', p.id().clone())
	target := os.join_path(h.cell.get().plugins_dir.clone(), p.id().clone())
	cleanup_path(h.plugins_dir(), &data) or { return err }
	cleanup_path(h.plugins_dir(), p.dir()) or { return err }
	for name in ['secrets.json', 'secrets.tmp'] {
		path := os.join_path(data.clone(), name.clone())
		cleanup_path(h.plugins_dir(), &path) or { return err }
	}
	store := h.cell.get().shared.secrets()
	for name in *names {
		store.set(p.id(), &name, &pluginapi.Scope{}) or { return error('cannot delete secret ${name}: ${err}') }
	}
	if os.exists(data.clone()) { os.rmdir_all(data) or { return err } }
	if os.exists(target.clone()) { os.rmdir_all(target) or { return err } }
}
