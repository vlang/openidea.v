module agenthost

import agentmanager
import coresettings
import x.json2
import workspacesettings

const user_mcp_values = 'mcp/user/'

struct McpValue {
	key    string
	server string
	name   string
	header bool
}

fn clone_mcp_map(value &McpServerMap) McpServerMap {
	mut out := McpServerMap{}
	for k, v in value { out[k.clone()] = v.clone() }
	return out
}

fn mcp_values(value &McpServerMap) []McpValue {
	mut out := []McpValue{}
	mut servers := value.keys()
	servers.sort()
	for server in servers {
		cfg := (*value)[server]
		escaped_server := server.replace('%'.to_owned(), '%25'.to_owned()).replace('/'.to_owned(), '%2F'.to_owned())
		for header in [false, true] {
			entries := if header { cfg.headers.clone() } else { cfg.env.clone() }
			mut names := entries.keys()
			names.sort()
			for name in names {
				escaped := name.replace('%'.to_owned(), '%25'.to_owned()).replace('/'.to_owned(), '%2F'.to_owned())
				kind := if header { 'header' } else { 'env' }
				out << McpValue{ key: '${user_mcp_values}${escaped_server}/${kind}/${escaped}', server: server.clone(), name: name.clone(), header: header }
			}
		}
	}
	return out
}

fn has_mcp_values(value &McpServerMap) bool {
	for _, s in value {
		for _, v in s.env { if v.len > 0 { return true } }
		for _, v in s.headers { if v.len > 0 { return true } }
	}
	return false
}

fn mcp_value(value &McpServerMap, at &McpValue) string {
	return if at.header {
		(*value)[at.server].headers[at.name].clone()
	} else {
		(*value)[at.server].env[at.name].clone()
	}
}

fn set_mcp_value(mut value McpServerMap, at &McpValue, text string) {
	mut cfg := value[at.server].clone()
	if at.header { cfg.headers[at.name.clone()] = text } else { cfg.env[at.name.clone()] = text }
	value[at.server.clone()] = cfg
}

fn fill_mcp_values(services &Services, mut value McpServerMap) {
	for at in mcp_values(value) {
		if mcp_value(value, &at).len == 0 {
			if saved := services.cell.get().value.secret_get(&at.key) {
				set_mcp_value(mut value, &at, saved)
			}
		}
	}
}

fn take_mcp_values(services &Services, mut value McpServerMap) !Kept {
	mut kept := Kept.store
	mut current := map[string]bool{}
	for at in mcp_values(value) {
		text := mcp_value(value, &at)
		if text.len == 0 {
			services.cell.get().value.secret_delete(&at.key)
		} else {
			mut same := false
			if saved := services.cell.get().value.secret_get(&at.key) { same = saved == text }
			if !same {
				saved := services.cell.get().value.secret_set(&at.key, &text) or { return err }
				if saved == .local_file { kept = .local_file }
			}
		}
		set_mcp_value(mut value, &at, ''.to_owned())
		current[at.key.clone()] = true
	}
	for key in services.cell.get().value.secret_keys(user_mcp_values) {
		if key !in current { services.cell.get().value.secret_delete(&key) }
	}
	return kept
}

pub fn move_user_mcp_values(host &Host) {
	settings := host.cell.get().settings.effective()
	mut user := McpServerMap(settings.agents.mcp_servers.clone())
	if !has_mcp_values(&user) { return }
	fill_mcp_values(&host.cell.get().services, mut user)
	persist_mcp_map(host, &[]Project{}, .user, &user) or {
		message := 'MCP servers: could not move values out of the user settings: ${err.msg()}'
		host.cell.get().services.cell.get().value.warning(&message)
	}
}

struct McpMaps {
mut:
	user      McpServerMap
	workspace McpServerMap
	project   []Project
}


fn mcp_maps(host &Host, window &string) McpMaps {
	move_user_mcp_values(host)
	settings := host.cell.get().settings.effective()
	mut user := McpServerMap(settings.agents.mcp_servers.clone())
	fill_mcp_values(&host.cell.get().services, mut user)
	project := host.optional_project(window)
	mut workspace := McpServerMap{}
	if project.len > 0 {
		layer := project[0].cell.get().settings.layer(.project)
		workspace = McpServerMap(layer.agents.mcp_servers.clone())
	}
	return McpMaps{ user: user, workspace: workspace, project: project }
}

fn mcp_json(value &McpServerMap) json2.Any {
	if value.len == 0 { return null_json() }
	mut out := map[string]json2.Any{}
	for key, cfg in value { out[key.clone()] = coresettings.encode_agent_mcp_server(cfg) }
	return json2.Any(out)
}

fn persist_mcp_map(host &Host, project &[]Project, scope McpScope, value &McpServerMap) ! {
	mut saved := clone_mcp_map(value)
	kept := if scope == .user {
		take_mcp_values(&host.cell.get().services, mut saved) or { return err }
	} else {
		Kept.store
	}
	payload := mcp_json(&saved)
	event := HostEvent{ kind: .settings_changed, key: 'agents.mcpServers' }
	if scope == .user {
		host.cell.get().settings.set(.global, &event.key, payload) or { return err }
		mut all := host.projects()
		defer { drop_owned(all) }
		for p in all {
			p.cell.get().settings.reload()
			p.cell.get().manager.get().notify_mcp_servers_changed()
			host.cell.get().services.cell.get().value.emit(&p.cell.get().config.window, &event)
			if kept == .local_file {
				host.cell.get().services.cell.get().value.emit(&p.cell.get().config.window, &HostEvent{ kind: .kept_locally })
			}
		}
	} else {
		if project.len == 0 {
			return failure(.invalid_input, 'Open a project to configure workspace MCP servers'.to_owned())
		}
		p := &(*project)[0]
		p.cell.get().settings.set(.project, &event.key, payload) or { return err }
		p.cell.get().manager.get().notify_mcp_servers_changed()
		host.cell.get().services.cell.get().value.emit(&p.cell.get().config.window, &event)
	}
}

fn update_mcp_maps(host &Host, window &string, approve &[]string, edit McpEdit) ![]agentmanager.McpServer {
	mut maps := mcp_maps(host, window)
	prev_user := clone_mcp_map(&maps.user)
	prev_workspace := clone_mcp_map(&maps.workspace)
	root := project_root(&maps.project)
	if edit.kind == .import_workspace && maps.project.len == 0 {
		return failure(.invalid_input, 'Open a project to import workspace MCP servers'.to_owned())
	}
	saved_names := host.cell.get().services.cell.get().value.mcp_edit(&edit, root, mut maps.user, mut maps.workspace) or { return failure(.invalid_input, err.msg()) }
	mut names := (*approve).clone()
	if edit.kind == .save_json && edit.scope == .workspace { names << saved_names }
	if maps.project.len > 0 {
		root_path := maps.project[0].root()
		for name in names {
			if name in maps.workspace {
				approve_map_entry(&host.cell.get().services, &root_path, &name, &maps.workspace) or { return err }
			}
		}
	}
	if maps.workspace != prev_workspace {
		persist_mcp_map(host, &maps.project, .workspace, &maps.workspace) or { return err }
	}
	if maps.user != prev_user {
		persist_mcp_map(host, &maps.project, .user, &maps.user) or { return err }
	}
	return listed(host, &maps.project, &maps.user, clone_mcp_map(&maps.workspace))
}

fn apply_approvals(services &Services, root &string, value McpServerMap) McpServerMap {
	mut out := clone_mcp_map(&value)
	for name in out.keys() {
		if !map_entry_approved(services, root, &name, &out) {
			mut cfg := out[name].clone()
			cfg.enabled = false
			out[name.clone()] = cfg
		}
	}
	return out
}

fn listed(host &Host, project &[]Project, user &McpServerMap, workspace McpServerMap) []agentmanager.McpServer {
	raw := clone_mcp_map(&workspace)
	adjusted := if project.len > 0 {
		apply_approvals(&host.cell.get().services, &(*project)[0].cell.get().config.root, workspace)
	} else {
		clone_mcp_map(&workspace)
	}
	mut out := servers_from_settings(user, &adjusted)
	if project.len > 0 {
		root := (*project)[0].root()
		for mut server in out {
			if server.scope == .workspace && server.name in raw {
				server.unapproved = !map_entry_approved(&host.cell.get().services, &root, &server.name, &raw)
			}
		}
	}
	return out
}

pub fn session_mcp_servers(settings &workspacesettings.SettingsStore, services &Services, root &string) []agentmanager.McpServer {
	global := settings.layer(.global)
	mut user := McpServerMap(global.agents.mcp_servers.clone())
	fill_mcp_values(services, mut user)
	layer := settings.layer(.project)
	raw := McpServerMap(layer.agents.mcp_servers.clone())
	workspace := apply_approvals(services, root, clone_mcp_map(&raw))
	mut out := servers_from_settings(&user, &workspace)
	for mut server in out {
		if server.scope == .workspace && server.name in raw {
			server.unapproved = !map_entry_approved(services, root, &server.name, &raw)
		}
	}
	return out
}

pub fn agent_mcp_list(host &Host, window &string) ![]agentmanager.McpServer {
	mut maps := mcp_maps(host, window)
	return listed(host, &maps.project, &maps.user, clone_mcp_map(&maps.workspace))
}

pub fn agent_mcp_save(host &Host, window &string, input agentmanager.McpServerInput) ![]agentmanager.McpServer {
	mut approve := []string{}
	if input.scope == .workspace { approve << rust_trim(input.name.clone()) }
	return update_mcp_maps(host, window, &approve, McpEdit{ kind: .save, input: input }) or { return err }
}

pub fn agent_mcp_save_json(host &Host, window &string, scope McpScope, raw_json string, fallback_name ?string, agents []string) ![]agentmanager.McpServer {
	return update_mcp_maps(host, window, &[]string{}, McpEdit{ kind: .save_json, scope: scope, raw_json: raw_json, fallback_name: fallback_name, agents: agents }) or { return err }
}

pub fn agent_mcp_set_enabled(host &Host, window &string, id string, enabled bool) ![]agentmanager.McpServer {
	mut approve := []string{}
	if parsed := parse_server_id(&id) {
		if enabled && parsed.scope == .workspace { approve << parsed.name.clone() }
	}
	return update_mcp_maps(host, window, &approve, McpEdit{ kind: .set_enabled, id: id, enabled: enabled }) or { return err }
}

pub fn agent_mcp_remove(host &Host, window &string, id string) ![]agentmanager.McpServer {
	return update_mcp_maps(host, window, &[]string{}, McpEdit{ kind: .remove, id: id }) or { return err }
}

pub fn agent_mcp_import(host &Host, window &string) ![]agentmanager.McpServer {
	return update_mcp_maps(host, window, &[]string{}, McpEdit{ kind: .import_workspace }) or { return err }
}

pub fn agent_mcp_discover_sources(host &Host, window &string) ![]agentmanager.McpExternalSource {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	return host.cell.get().services.cell.get().value.mcp_discover(host.cell.get().config.system_home_copy(), project_root(&project))
}

pub fn agent_mcp_import_selected(host &Host, window &string, scope McpScope, selections []agentmanager.McpImportSelection, overwrite bool) ![]agentmanager.McpServer {
	return update_mcp_maps(host, window, &[]string{}, McpEdit{ kind: .import_selected, scope: scope, selections: selections, overwrite: overwrite, home: host.cell.get().config.system_home_copy() }) or { return err }
}

pub fn agent_mcp_test(host &Host, window &string, id string) !agentmanager.McpProbeResult {
	host.require_trust(window) or { return err }
	mut maps := mcp_maps(host, window)
	parsed := parse_server_id(&id) or { return failure(.not_found, 'MCP server `${id}` not found'.to_owned()) }
	values := if parsed.scope == .user {
		clone_mcp_map(&maps.user)
	} else {
		clone_mcp_map(&maps.workspace)
	}
	if parsed.name !in values {
		return failure(.not_found, 'MCP server `${parsed.name}` not found'.to_owned())
	}
	server := values[parsed.name].clone()
	if parsed.scope == .workspace {
		if maps.project.len == 0 {
			return failure(.invalid_input, 'Open a project to test workspace MCP servers'.to_owned())
		}
		root := maps.project[0].root()
		if !host.cell.get().services.cell.get().value.approved(&root, &parsed.name, &server) {
			return failure(.invalid_input, 'Enable this workspace MCP server first before testing it'.to_owned())
		}
	}
	cwd := if maps.project.len > 0 { maps.project[0].root() } else { fallback_cwd(host) }
	return if server.transport == .stdio {
		host.cell.get().services.cell.get().value.mcp_stdio(&server, &cwd)
	} else {
		probe_http_mcp_server(host, &server)
	}
}

struct ParsedServer {
	scope McpScope
	name  string
}

fn parse_server_id(id &string) ?ParsedServer {
	at := id.index('::'.to_owned()) or { return none }
	name := (*id)[at + 2..].clone()
	if name.len == 0 { return none }
	return match (*id)[..at] {
		'user' { ParsedServer{ scope: .user, name: name.clone() } }
		'workspace' { ParsedServer{ scope: .workspace, name: name.clone() } }
		else { none }
	}
}

fn core_optional(value &coresettings.OptionalString) ?string {
	if value.values.len > 0 { return value.values[0].clone() }
	return none
}

fn key_values(value &map[string]string) []agentmanager.McpKeyValue {
	mut out := []agentmanager.McpKeyValue{}
	mut keys := value.keys()
	keys.sort()
	for k in keys { out << agentmanager.McpKeyValue{ name: k.clone(), value: (*value)[k].clone() } }
	return out
}

fn servers_from_settings(user &McpServerMap, workspace &McpServerMap) []agentmanager.McpServer {
	mut out := []agentmanager.McpServer{}
	for scope in [McpScope.user, McpScope.workspace] {
		values := if scope == .user { clone_mcp_map(user) } else { clone_mcp_map(workspace) }
		mut names := values.keys()
		names.sort()
		for name in names {
			cfg := values[name]
			prefix := if scope == .user { 'user' } else { 'workspace' }
			out << agentmanager.McpServer{ id: '${prefix}::${name}', name: name.clone(), scope: agentmanager.McpScope(scope), transport: agentmanager.McpTransport(cfg.transport), enabled: cfg.enabled, command: core_optional(&cfg.command), args: cfg.args.clone(), env: key_values(&cfg.env), url: core_optional(&cfg.url), headers: key_values(&cfg.headers), agents: cfg.agents.clone() }
		}
	}
	return out
}

fn approve_map_entry(services &Services, root &string, name &string, values &McpServerMap) ! {
	cfg := (*values)[*name].clone()
	services.cell.get().value.approve(root, name, &cfg) or { return err }
}

fn map_entry_approved(services &Services, root &string, name &string, values &McpServerMap) bool {
	cfg := (*values)[*name].clone()
	return services.cell.get().value.approved(root, name, &cfg)
}
