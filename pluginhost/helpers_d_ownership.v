module pluginhost

import os
import pluginapi

fn check_setting_grants(pkg &Package) ! {
	mut keys := []string{}
	for declaration in pkg.manifest.contributes['settings'] {
		for property in declaration.properties {
			if property.kind == 'string' { keys << property.key.clone() }
		}
	}
	mut capabilities := pkg.manifest.required.clone()
	capabilities << pkg.manifest.optional.clone()
	for cap in capabilities {
		key := setting_key(&cap) or { continue }
		if key !in keys {
			return error("capability `${cap}` needs a `string` setting ${key} in the plugin's own settings schema")
		}
	}
}

fn annotate_java_agent_vm_options(mut capabilities []CapabilityInfo, manifest &Manifest) {
	if manifest.java_agent_vm_options.len == 0 { return }
	flags := manifest.java_agent_vm_options.join(' ')
	for mut cap in capabilities {
		if cap.id == 'java.agent' { cap.description += '; JVM options: ${flags}' }
	}
}

fn counts(manifest &Manifest) []ContributionCount {
	mut points := manifest.contributes.keys()
	points.sort()
	mut result := []ContributionCount{}
	for point in points {
		result << ContributionCount{ point: point.clone(), count: manifest.contributes[point].len }
	}
	return result
}

pub fn activation_matches(declared &ActivationEvent, fired &ActivationEvent) bool {
	if declared.kind != fired.kind { return false }
	return match declared.kind {
		.language { declared.value == fired.value || declared.value == '*' }
		.view { declared.value == fired.value }
		.file { glob_match(&declared.value, &fired.value) }
		else { false }
	}
}

pub fn glob_match(glob &string, path &string) bool { return glob_go(glob, path, 0, 0) }

fn glob_go(glob &string, path &string, p int, s int) bool {
	if p == glob.len { return s == path.len }
	c := (*glob)[p]
	if c == `*` && p + 1 < glob.len && (*glob)[p + 1] == `*` {
		mut rest := p + 2
		if rest < glob.len && (*glob)[rest] == `/` { rest++ }
		if rest == glob.len { return true }
		for i := s; i <= path.len; i++ {
			if (i == s || (*path)[i - 1] == `/`) && glob_go(glob, path, rest, i) { return true }
		}
		return glob_go(glob, path, rest, s)
	}
	if c == `*` {
		for i := s; i <= path.len; i++ {
			if i > s && (*path)[i - 1] == `/` { break }
			if glob_go(glob, path, p + 1, i) { return true }
		}
		return false
	}
	if c == `?` { return s < path.len && (*path)[s] != `/` && glob_go(glob, path, p + 1, s + 1) }
	return s < path.len && c == (*path)[s] && glob_go(glob, path, p + 1, s + 1)
}

pub fn is_hex_color(color &string) bool {
	if color.len !in [4, 7, 9] || (*color)[0] != `#` { return false }
	for b in (*color)[1..] {
		if !((b >= `0` && b <= `9`) || (b >= `a` && b <= `f`) || (b >= `A` && b <= `F`)) {
			return false
		}
	}
	return true
}

pub fn package_dirs(dir &string) []string {
	entries := os.ls(dir.clone()) or { return []string{} }
	mut result := []string{}
	for entry in entries {
		if entry.starts_with('.') { continue }
		root := os.join_path(dir.clone(), entry.clone())
		if active := active_dir(&root) { result << active }
	}
	result.sort()
	return result
}

fn placeholder_manifest(dir &string) Manifest {
	name := os.base(dir.clone())
	mut suffix := ''
	for c in name.to_lower().runes() {
		if (c >= `a` && c <= `z`) || (c >= `0` && c <= `9`) {
			suffix += c.str()
		} else {
			suffix += '-'
		}
	}
	return Manifest{ id: 'invalid-${suffix}', name: name, version: '0.0.0' }
}

fn capability_infos(manifest &Manifest, extra &[]string, grant ?Grant) []CapabilityInfo {
	mut result := []CapabilityInfo{}
	mut caps := manifest.required.clone()
	caps << manifest.optional.clone()
	for cap in *extra { if cap !in caps { caps << cap.clone() } }
	for cap in caps {
		granted := if g := clone_optional_grant(&grant) {
			g.confirmed && cap in g.granted
		} else {
			false
		}
		risk := if cap.starts_with('process:') || cap == 'java.agent' {
			3
		} else if cap.starts_with('net:') {
			2
		} else {
			1
		}
		result << CapabilityInfo{ id: cap.clone(), optional: cap !in manifest.required, granted: granted, risk: risk, description: cap.clone() }
	}
	return result
}

fn (h &PluginHost) info(p &LoadedPlugin) PluginInfo {
	mut snapshots := []PluginInfo{}
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		item := &loaded_plugins[plugin_index]
		snapshots << PluginInfo{ id: item.id().clone(), status: item.status() }
	}
	relations := if p.manifest().depends.len > 0 || p.manifest().extension_points.len > 0 {
		h.cell.get().services.dependencies(p.id(), &snapshots) or { Relations{ depends: p.manifest().depends.clone(), extension_points: p.manifest().extension_points.clone() } }
	} else {
		Relations{}
	}
	subject := p.subject()
	grant := h.grant_for(&subject)
	data := <-p.cell.get().state
	meta := data.meta.clone()
	p.cell.get().state <- data
	mut capabilities := capability_infos(p.manifest(), &meta.declared_extra, clone_optional_grant(&grant))
	annotate_java_agent_vm_options(mut capabilities, p.manifest())
	mut net_hosts := []string{}
	if g := clone_optional_grant(&grant) {
		ask := 'net:ask'
		if g.confirmed && ask in g.granted && p.manifest().declares(&ask) {
			net_hosts = g.net_hosts.clone()
		}
	}
	mut java_agent := ?PluginJavaAgent(none)
	if jar := p.manifest().java_agent_jar {
		path := os.join_path(p.dir().clone(), jar.clone())
		mut approved := false
		if g := clone_optional_grant(&grant) {
			if 'java.agent' in g.granted {
				if pin := g.binaries['java.agent'] {
					if pin.path == path {
						if hash := file_hash(&pin.path) { approved = hash == pin.hash }
					}
				}
			}
		}
		java_agent = PluginJavaAgent{ file_name: os.base(path), vm_options: p.manifest().java_agent_vm_options.clone(), approved: approved }
	}
	mut stats := meta.stats.clone()
	stats.p95_call_ms = meta.p95()
	root := os.join_path(h.cell.get().plugins_dir.clone(), p.id().clone())
	return PluginInfo{
		id:                   p.id().clone()
		name:                 p.manifest().name.clone()
		version:              p.manifest().version.clone()
		description:          p.cell.get().docs.description.clone()
		description_locales:  p.cell.get().docs.description_locales.clone()
		authors:              p.manifest().authors.clone()
		homepage:             p.manifest().clone().homepage
		change_notes:         p.cell.get().docs.clone().change_notes
		change_notes_locales: p.cell.get().docs.change_notes_locales.clone()
		icon:                 p.icon()
		java_agent:           java_agent
		source:               p.cell.get().source
		path:                 p.dir().clone()
		enabled:              !h.is_disabled(p.id())
		status:               meta.status
		error:                meta.clone().error
		has_code:             p.manifest().wasm != none
		capabilities:         capabilities
		net_hosts:            net_hosts
		net_settings:         h.net_settings(p)
		contributions:        counts(p.manifest())
		activation:           p.manifest().activation.clone()
		warnings:             meta.warnings.clone()
		stats:                stats
		publisher:            meta.clone().publisher
		previous_version:     if p.cell.get().source == .installed {
			previous_version(&root)
		} else {
			none
		}
		depends:              relations.depends.clone()
		dependents:           relations.dependents.clone()
		extension_points:     relations.extension_points.clone()
	}
}

pub fn (h &PluginHost) catalog(dirs &[]string) []CatalogPlugin {
	mut result := []CatalogPlugin{}
	mut ids := []string{}
	for directory in *dirs {
		for dir in package_dirs(&directory) {
			manifest := h.cell.get().services.load_manifest(&dir) or { continue }
			if manifest.id in ids { continue }
			ids << manifest.id.clone()
			pkg := Package{ manifest: manifest.clone(), dir: dir.clone() }
			mut problem := ?string(none)
			_ := h.prepare(&pkg) or {
				problem = err.msg()
				PreparedSet{}
			}
			if problem == none {
				if wasm := manifest.wasm {
					if !os.is_file(os.join_path(dir.clone(), wasm.clone())) {
						problem = '${wasm} is missing; build the plugin first'
					}
				}
			}
			docs := h.cell.get().services.docs(&pkg) or { PluginDocs{ description: manifest.description.clone(), change_notes: manifest.clone().change_notes } }
			icon_reply := h.cell.get().services.icon(&pkg) or { pluginapi.MaybeString{} }
			icon := maybe_string_value(&icon_reply)
			result << CatalogPlugin{ id: manifest.id.clone(), name: manifest.name.clone(), version: manifest.version.clone(), description: docs.description.clone(), description_locales: docs.description_locales.clone(), authors: manifest.authors.clone(), homepage: manifest.clone().homepage, change_notes: docs.clone().change_notes, change_notes_locales: docs.change_notes_locales.clone(), icon: icon, path: dir.clone(), problem: problem, has_code: manifest.wasm != none, capabilities: capability_infos(&manifest, &[]string{}, none), contributions: counts(&manifest) }
		}
	}
	result.sort(a.name.to_lower() < b.name.to_lower())
	return result
}

fn to_api_capability(cap &string) pluginapi.Capability {
	if cap.starts_with('net.http:setting:') {
		return pluginapi.Capability{ kind: .net_setting, http: true, key: cap.all_after('net.http:setting:') }
	}
	if cap.starts_with('net:setting:') {
		return pluginapi.Capability{ kind: .net_setting, key: cap.all_after('net:setting:') }
	}
	if *cap == 'net:ask' { return pluginapi.Capability{ kind: .net_ask } }
	if cap.starts_with('net.http:') {
		return pluginapi.Capability{ kind: .net_http, host: cap.all_after('net.http:') }
	}
	if cap.starts_with('net:') {
		return pluginapi.Capability{ kind: .net, host: cap.all_after('net:') }
	}
	if cap.starts_with('process:') {
		return pluginapi.Capability{ kind: .process, key: cap.all_after('process:') }
	}
	return pluginapi.Capability{ kind: .other, key: cap.clone() }
}

fn (h &PluginHost) api_for(p &LoadedPlugin) pluginapi.PluginApi {
	mut caps := []pluginapi.Capability{}
	for cap in p.manifest().required { caps << to_api_capability(&cap) }
	for cap in p.manifest().optional { caps << to_api_capability(&cap) }
	return pluginapi.new_api(pluginapi.Package{ manifest: pluginapi.Manifest{ id: p.id().clone(), api_minor: 18, capabilities: caps }, dir: p.dir().clone() }, h.cell.get().shared.clone())
}

fn (h &PluginHost) sync_api_grant(subject &string, grant &Grant) {
	mut capabilities := []pluginapi.Capability{}
	for cap in grant.granted { capabilities << to_api_capability(&cap) }
	h.cell.get().shared.set_grant(pluginapi.Grant{ subject: subject.clone(), confirmed: grant.confirmed, capabilities: capabilities, net_hosts: grant.net_hosts.clone(), setting_hosts: grant.setting_hosts.clone() })
}

fn (h &PluginHost) sync_api_ui(id &string, items &[]UiContribution) {
	mut ui := []pluginapi.UiContribution{}
	for item in *items {
		mut settings := []pluginapi.SettingSchema{}
		for property in item.declaration.properties {
			kind := match property.kind {
				'string' { pluginapi.SettingKind.string }
				'boolean' { .boolean }
				'number' { .number }
				'object' { .object }
				'array' { .array }
				else { .any }
			}
			settings << pluginapi.SettingSchema{ key: property.key.clone(), kind: kind, default_value: property.default_value.clone() }
		}
		ui << pluginapi.UiContribution{ plugin: id.clone(), point: item.point.clone(), key: item.key.clone(), data: item.declaration.payload.clone(), settings: settings }
	}
	h.cell.get().shared.replace_plugin_ui(id, ui)
}

pub struct ExtensionRegistry implements IClone {
	host PluginHost
}

pub fn (h &PluginHost) registry() ExtensionRegistry { return ExtensionRegistry{ host: h.clone() } }

pub fn (r &ExtensionRegistry) register_point(point string, owner string) ! {
	if point.len == 0 { return error('extension point name must not be empty') }
	mut state := <-r.host.cell.get().state
	if point in state.point_owners {
		r.host.cell.get().state <- state
		return error('extension point already registered')
	}
	state.point_owners[point.clone()] = owner
	state.extension_changes << point.clone()
	r.host.cell.get().state <- state
}

pub fn (r &ExtensionRegistry) point_owner(point &string) ?string {
	state := <-r.host.cell.get().state
	result := if owner := state.point_owners[*point] {
		?string(owner.clone())
	} else {
		?string(none)
	}
	r.host.cell.get().state <- state
	return result
}

pub fn (r &ExtensionRegistry) contributions(id &string) []UiContribution {
	mut out := []UiContribution{}
	for item in r.host.ui_snapshot() { if item.plugin_id == *id { out << item.clone() } }
	return out
}

pub struct MaybeTheme {
pub:
	value ?ActiveTheme
}

fn maybe_string_value(value &pluginapi.MaybeString) ?string {
	if text := value.value { return text.clone() }
	return none
}

fn (p &LoadedPlugin) root() ?string {
	if root := p.cell.get().dev_root { return root.clone() }
	return none
}

fn (p &LoadedPlugin) icon() ?string {
	if icon := p.cell.get().icon { return icon.clone() }
	return none
}

fn (h &PluginHost) sync_api_pins() {
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		h.cell.get().shared.clear_program_pins(p.id())
		subject := p.subject()
		grant := h.grant_for(&subject) or { continue }
		for cap, pin in grant.binaries {
			if !cap.starts_with('process:') || cap !in grant.granted { continue }
			program := cap.all_after('process:')
			h.cell.get().shared.approve_program(p.id(), &program, pluginapi.ProgramPin{ path: pin.path.clone(), hash: pin.hash.clone() }, &pluginapi.Scope{})
		}
		for root, entries in grant.project_binaries {
			for cap, pin in entries {
				if !cap.starts_with('process:') || cap !in grant.granted { continue }
				program := cap.all_after('process:')
				h.cell.get().shared.approve_program(p.id(), &program, pluginapi.ProgramPin{ path: pin.path.clone(), hash: pin.hash.clone() }, &pluginapi.Scope{ present: true, window: root.clone() })
			}
		}
	}
}

fn clone_optional_string(value ?&string) ?string {
	if inner := value { return inner.clone() }
	return none
}

fn clone_optional_theme_ref(value ?&ThemeRef) ?ThemeRef {
	if inner := value { return inner.clone() }
	return none
}

fn clone_optional_active_theme(value ?&ActiveTheme) ?ActiveTheme {
	if inner := value { return inner.clone() }
	return none
}

fn clone_optional_grant(value ?&Grant) ?Grant {
	if inner := value { return inner.clone() }
	return none
}

fn clone_optional_files_source(value ?&FilesSource) ?FilesSource {
	if inner := value { return inner.clone() }
	return none
}
