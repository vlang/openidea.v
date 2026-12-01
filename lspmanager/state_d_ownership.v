module lspmanager

import languagemarkers
import os
import strings
import sync.arc
import time
import x.json2

struct AppliedEdit implements IClone {
	server u64
	edit   json2.Any
}

struct ManagerState {
mut:
	servers         map[u64]Server
	server_events   map[u64]ServerEvents
	next_pull       u64 = 1
	order           []u64
	next_server     u64 = 1
	docs            map[u64]DocState
	content_roots   []string
	import_roots    []string
	workspace       JdtlsWorkspace
	config_hook     ?ConfigFn
	prepare_hook    ?PrepareFn
	servers_hook    ?ServersFn
	shared_hook     ?JdtlsSharedFn
	watch_hook      ?WatchRootsFn
	edit_hook       ?ApplyEditHook
	hook_context    HookHandle
	applied_edits   []AppliedEdit
	shown_messages  map[string][]string
	virtual_origins map[string]u64
	virtual_docs    map[string]VirtualDocument
	virtual_stamps  map[string]i64
}

struct ManagerCell implements Drop {
mut:
	state             chan ManagerState
	reconfigure_gate  chan bool
	document_gate     chan bool
	project_root      string
	languages         []LanguageDefinition
	services          Services
	shutting_down     arc.Atomic[bool]
	execution_allowed arc.Atomic[bool]
}

pub struct LspManager implements IClone, Drop {
	cell arc.Arc[ManagerCell]
}

pub fn new(project_root string, languages []LanguageDefinition) LspManager {
	return with_launcher(project_root, languages, Services{})
}

pub fn with_launcher(project_root string, languages []LanguageDefinition, services Services) LspManager {
	state := chan ManagerState{cap: 1}
	state <- ManagerState{}
	reconfigure := chan bool{cap: 1}
	reconfigure <- true
	document := chan bool{cap: 1}
	document <- true
	return LspManager{ cell: arc.new(ManagerCell{ state: state, reconfigure_gate: reconfigure, document_gate: document, project_root: project_root, languages: languages.clone(), services: services, shutting_down: arc.new_atomic(false), execution_allowed: arc.new_atomic(true) }) }
}

pub fn (m &LspManager) clone() LspManager { return LspManager{ cell: m.cell.clone() } }

pub fn (mut m LspManager) drop() { m.cell.drop() }

fn (mut cell ManagerCell) drop() {
	mut state := <-cell.state
	for _, server in state.servers {
		server.start_token.cancel()
		if server.peer != 0 {
			cell.services.kill(server.peer, server.name == 'jdtls' && server.pid != none) or {}
		}
	}
	state.hook_context = HookHandle{}
	cell.state.close()
	cell.reconfigure_gate.close()
	cell.document_gate.close()
	cell.shutting_down.drop()
	cell.execution_allowed.drop()
	cell.project_root = ''
	cell.languages = []LanguageDefinition{}
	cell.services = Services{}
}

fn (m &LspManager) emit(event Event) { m.cell.get().services.event(event) }

pub fn (m &LspManager) sink() fn (Event) { return m.cell.get().services.event }

fn (m &LspManager) project_root() string { return m.cell.get().project_root.clone() }

fn (m &LspManager) server(id u64) ?Server {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	if s := state.servers[id] { return s.clone() }
	return none
}

fn (m &LspManager) all_servers() []Server {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut result := []Server{}
	for id in state.order { if s := state.servers[id] { result << s.clone() } }
	return result
}

fn (m &LspManager) save_server(s Server) {
	mut state := <-m.cell.get().state
	if s.id in state.servers { state.servers[s.id] = s }
	m.cell.get().state <- state
}

fn (m &LspManager) doc_states() map[u64]DocState {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	return state.docs.clone()
}

fn (m &LspManager) doc_version(doc u64) ?int {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	if d := state.docs[doc] { return d.version }
	return none
}

fn (m &LspManager) check_version(doc u64, version int) ! {
	current := m.doc_version(doc) or { return cancelled() }
	if current != version { return cancelled() }
}

pub fn (m &LspManager) first_message(server string, text string) bool {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut messages := []string{}
	for name, values in state.shown_messages {
		if name != server { continue }
		for value in values {
			if value == text { return false }
			messages << value.clone()
		}
	}
	messages << text.clone()
	state.shown_messages[server.clone()] = messages.clone()
	return true
}

pub fn (m &LspManager) shown_message_containing(server string, needle string) bool {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	for name, values in state.shown_messages {
		if name == server {
			for value in values { if value.contains(needle) { return true } }
		}
	}
	return false
}

pub fn (m &LspManager) set_content_roots(roots []string) {
	mut state := <-m.cell.get().state
	changed := state.content_roots != roots
	state.content_roots = roots
	m.cell.get().state <- state
	shared_workspace, _ := m.desired_jdtls_workspace()
	if changed && shared_workspace { m.reconfigure_soon() }
}

pub fn (m &LspManager) set_jdtls_import_roots(roots []string) {
	mut filtered := []string{}
	for root in roots {
		if os.is_abs_path(root) && os.is_dir(root) && !path_under(root, m.cell.get().project_root) && root !in filtered {
			filtered << root.clone()
		}
	}
	filtered.sort()
	mut state := <-m.cell.get().state
	changed := state.import_roots != filtered
	state.import_roots = filtered
	m.cell.get().state <- state
	if changed { m.reconfigure_soon() }
}

pub fn (m &LspManager) jdtls_import_roots() []string {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	return state.import_roots.clone()
}

pub fn (m &LspManager) set_jdtls_shared_hook(hook JdtlsSharedFn) {
	mut state := <-m.cell.get().state
	state.shared_hook = hook
	m.cell.get().state <- state
}

pub fn (m &LspManager) set_config_hook(hook ConfigFn) {
	mut state := <-m.cell.get().state
	state.config_hook = hook
	m.cell.get().state <- state
}

pub fn (m &LspManager) set_prepare_hook(hook PrepareFn) {
	mut state := <-m.cell.get().state
	state.prepare_hook = hook
	m.cell.get().state <- state
}

pub fn (m &LspManager) set_servers_hook(hook ServersFn) {
	mut state := <-m.cell.get().state
	state.servers_hook = hook
	m.cell.get().state <- state
}

pub fn (m &LspManager) set_apply_edit_hook(hook ApplyEditHook) {
	mut state := <-m.cell.get().state
	state.edit_hook = hook
	m.cell.get().state <- state
}

pub fn (m &LspManager) apply_edit_hook() ?ApplyEditHook {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	return state.edit_hook
}

pub fn (m &LspManager) apply_edit(server u64, edit json2.Any) bool {
	mut registered := <-m.cell.get().state
	mut context := registered.hook_context.clone()
	defer { context.drop() }
	hook := registered.edit_hook
	m.cell.get().state <- registered
	accepted := if context.present() {
		context.apply_edit(j_clone(&edit))
	} else if callback := hook {
		callback(j_clone(&edit))
	} else { false }
	if !accepted { return false }
	mut state := <-m.cell.get().state
	state.applied_edits << AppliedEdit{ server: server, edit: edit }
	if state.applied_edits.len > 64 { state.applied_edits.delete(0) }
	m.cell.get().state <- state
	return true
}

fn (m &LspManager) desired_jdtls_workspace() (bool, []string) {
	mut state := <-m.cell.get().state
	hook := state.shared_hook
	mut context := state.hook_context.clone()
	defer { context.drop() }
	content := state.content_roots.clone()
	m.cell.get().state <- state
	shared_workspace := if context.present() { context.shared_workspace() } else if f := hook { f() } else { false }
	mut roots := []string{}
	if shared_workspace {
		roots << m.project_root()
		for root in content {
			if os.is_abs_path(root) && os.is_dir(root) && root !in roots { roots << root.clone() }
		}
	}
	return shared_workspace, roots
}

fn (m &LspManager) jdtls_workspace_state() JdtlsWorkspace {
	shared_workspace, roots := m.desired_jdtls_workspace()
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	if !state.workspace.initialized {
		state.workspace = JdtlsWorkspace{ initialized: true, shared_workspace: shared_workspace, roots: roots }
	}
	return state.workspace.clone()
}

fn is_local_jdtls(config &LanguageServerConfig) bool { return config.name == 'jdtls' }

fn (m &LspManager) server_workspace_roots(server &Server) []string {
	if is_local_jdtls(&server.config) {
		workspace := m.jdtls_workspace_state()
		if workspace.shared_workspace { return workspace.roots.clone() }
		if server.root == m.cell.get().project_root { return m.project_and_import_roots() }
	}
	return [server.root.clone()]
}

fn (m &LspManager) project_and_import_roots() []string {
	mut roots := [m.project_root()]
	for root in m.jdtls_import_roots() {
		if os.is_abs_path(root) && os.is_dir(root) && root !in roots { roots << root.clone() }
	}
	return roots
}

fn (m &LspManager) imports_external_java(config &LanguageServerConfig, path string) bool {
	if !is_local_jdtls(config) { return false }
	for root in m.jdtls_import_roots() { if path_under(path, root) { return true } }
	return false
}

pub fn (m &LspManager) project_root_for(path string) string {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut best := m.project_root()
	mut length := if path_under(path, best) { best.len } else { 0 }
	for root in state.content_roots {
		if path_under(path, root) && root.len > length {
			best = root.clone()
			length = root.len
		}
	}
	return best
}

fn path_under(path &string, root &string) bool {
	return *path == *root || path.starts_with(root.trim_right('/\\') + os.path_separator)
}

fn canonical(path string) string {
	return if os.exists(path) { os.real_path(path) } else { path.clone() }
}

fn (m &LspManager) in_project_spelling(path string) string {
	key := canonical(path)
	if path_under(key, m.project_root_for(key.clone())) { return key }
	return path
}

pub fn (m &LspManager) route(config &LanguageServerConfig, language string, path string) u64 {
	return m.server_for(config, language, path)
}

fn (m &LspManager) server_for(config &LanguageServerConfig, language string, path string) u64 {
	project := m.project_root_for(path.clone())
	workspace := m.jdtls_workspace_state()
	forced := (is_local_jdtls(config) && workspace.shared_workspace) || m.imports_external_java(config, path.clone())
	mut root := if forced {
		m.project_root()
	} else {
		languagemarkers.marked_root(project.clone(), &path, &config.root_markers) or { ''.to_owned() }
	}
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	if root == '' {
		if path_under(path, project) {
			root = project.clone()
		} else {
			for id in state.order {
				if s := state.servers[id] {
					if s.name == config.name && (root == '' || s.root == m.cell.get().project_root) {
						root = s.root.clone()
					}
				}
			}
			if root == '' { root = m.project_root() }
		}
	}
	for id in state.order {
		if s := state.servers[id] {
			if s.name == config.name && s.root == root {
				mut next := s.clone()
				next.add_language(&language)
				state.servers[id] = next
				return id
			}
		}
	}
	id := state.next_server
	state.next_server++
	state.servers[id] = new_server(id, config, root, language)
	state.order << id
	return id
}

fn (m &LspManager) language_servers(language string) []LanguageServerConfig {
	if !m.cell.get().execution_allowed.load() { return []LanguageServerConfig{} }
	mut servers := []LanguageServerConfig{}
	for definition in m.cell.get().languages {
		if definition.id == language {
			servers = definition.servers.clone()
			break
		}
	}
	mut state := <-m.cell.get().state
	hook := state.servers_hook
	mut context := state.hook_context.clone()
	defer { context.drop() }
	m.cell.get().state <- state
	if context.present() { return context.servers(language, servers) }
	if f := hook { return f(language, servers) }
	return servers
}

fn (m &LspManager) detect(path string) string {
	extension := os.file_ext(path).trim_left('.')
	for definition in m.cell.get().languages {
		if extension in definition.extensions { return definition.id.clone() }
	}
	return 'plain-text'
}

fn (m &LspManager) servers_for(language string, path string) []u64 {
	spelling := m.in_project_spelling(path)
	mut ids := []u64{}
	mut available_before := false
	mut replaced := []string{}
	for config in m.language_servers(language.clone()) {
		if (config.fallback && available_before) || config.name in replaced { continue }
		if config.require_root_marker && languagemarkers.marked_root(m.project_root_for(spelling.clone()), &spelling, &config.root_markers) == none {
			continue
		}
		id := m.server_for(&config, language.clone(), spelling.clone())
		server := m.server(id) or { continue }
		available_before = available_before || !config.require_root_marker && !server.gave_up()
		if !server.gave_up() { replaced << config.replaces.clone() }
		ids << id
	}
	return ids
}

pub fn (m &LspManager) servers() []ServerInfo {
	mut out := []ServerInfo{}
	for s in m.all_servers() {
		out << ServerInfo{ id: s.id, name: s.name.clone(), root: s.root.clone(), languages: s.languages.clone(), status: s.status, pid: s.pid, label: s.name.clone() }
	}
	return out
}

fn (m &LspManager) configured(server &Server) LanguageServerConfig {
	mut config := server.config.clone()
	if !m.cell.get().execution_allowed.load() {
		config.launch_error = 'Project is in Restricted Mode'
		return config
	}
	mut state := <-m.cell.get().state
	hook := state.config_hook
	mut context := state.hook_context.clone()
	defer { context.drop() }
	m.cell.get().state <- state
	if context.present() { context.configure(mut config, server.root.clone()) }
	else if f := hook { f(mut config, server.root.clone()) }
	if config.name == 'yaml-language-server' {
		value := m.external('compose::configure_yaml_compose_schemas', obj({
			'settings': j_clone(&config.settings)
			'files':    j_values_strings(m.open_compose_files())
		})) or { j_clone(&config.settings) }
		config.settings = value
	}
	if config.name == 'lemminx' {
		config.initialization_options = m.external('xml_catalog::configure_lemminx_catalogs', j_clone(&config.initialization_options)) or { j_clone(&config.initialization_options) }
	}
	return config
}

fn (m &LspManager) open_compose_files() []string {
	mut files := []string{}
	for _, doc in m.doc_states() {
		if doc.compose_detected && doc.path !in files { files << doc.path.clone() }
	}
	files.sort()
	return files
}

fn obj(value map[string]json2.Any) json2.Any { return json2.Any(value) }

fn arr(value []json2.Any) json2.Any { return json2.Any(value) }

fn field(value &json2.Any, key string) json2.Any { return j_get(value, key) or { j_null() } }

fn txt(value &json2.Any, key string) string { return j_text(value, key) or { ''.to_owned() } }

fn integer(value &json2.Any) int { return int(j_number(value) or { 0.0 }) }

fn json_strings(value &json2.Any) []string {
	mut out := []string{}
	for item in j_array(value) { if s := j_string(&item) { out << s } }
	return out
}

fn path_uri(path string) string {
	mut normalized := path.clone()
	mut share := false
	$if windows {
		normalized = path.replace('\\', '/')
		if normalized.starts_with('//?/UNC/') {
			normalized = normalized[8..]
			share = true
		} else if normalized.starts_with('//?/') {
			normalized = normalized[4..]
		} else if normalized.starts_with('//') {
			normalized = normalized[2..]
			share = true
		}
	}
	mut out := strings.new_builder(normalized.len + 8)
	out.write_string('file://')
	if !share && !normalized.starts_with('/') { out.write_u8(`/`) }
	hex := '0123456789ABCDEF'
	for byte in normalized {
		if byte < 0x20 || byte >= 0x7f || r' "#%<>?[\]^`{|}'.contains_u8(byte) {
			out.write_u8(`%`)
			out.write_u8(hex[byte >> 4])
			out.write_u8(hex[byte & 15])
		} else {
			out.write_u8(byte)
		}
	}
	return out.str()
}

fn now_ms() i64 { return time.now().unix_milli() }
