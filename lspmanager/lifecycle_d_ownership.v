module lspmanager

import os
import sync.arc
import time
import x.json2

fn (m &LspManager) ensure_started(id u64) {
	if m.cell.get().shutting_down.load() || !m.cell.get().execution_allowed.load() { return }
	server := m.server(id) or { return }
	if is_local_jdtls(&server.config) {
		workspace := m.jdtls_workspace_state()
		desired, roots := m.desired_jdtls_workspace()
		if workspace.transitioning { return }
		if workspace.shared_workspace != desired || desired && workspace.roots != roots {
			m.reconfigure_soon()
			return
		}
	}
	mut state := <-m.cell.get().state
	mut current := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if current.status !in [.idle, .stopped] {
		m.cell.get().state <- state
		return
	}
	current.generation++
	current.status = .starting
	current.start_token = new_cancellation_token()
	generation := current.generation
	state.servers[id] = current
	m.cell.get().state <- state
	if !os.is_dir(server.root) {
		m.forget([id])
		return
	}
	spawn start_worker(m.clone(), id, generation)
}

fn start_worker(m LspManager, id u64, generation u64) { m.run_instance(id, generation) }

fn (m &LspManager) live_generation(id u64, generation u64) bool {
	server := m.server(id) or { return false }
	return server.generation == generation && server.status == .starting && !server.start_token.is_cancelled()
}

fn (m &LspManager) startup_failure(id u64, generation u64, status ServerStatus, message string) {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if s.generation != generation || s.status != .starting {
		m.cell.get().state <- state
		return
	}
	s.status = status
	s.start_error = message.clone()
	state.servers[id] = s
	m.cell.get().state <- state
	m.emit(Event{ kind: 'language-server-status', server: id, value: obj({
		'status':  json2.Any(status.str())
		'message': json2.Any(message)
	}) })
	m.fallbacks_take_over()
}

fn (m &LspManager) run_instance(id u64, generation u64) {
	original := m.server(id) or { return }
	if !m.live_generation(id, generation) { return }
	m.emit(Event{ kind: 'language-server-status', server: id, value: json2.Any('starting') })
	m.side_effect('ide_core::project_env::wait', json2.Any(original.root.clone()))
	mut config := m.configured(&original)
	if !m.cell.get().execution_allowed.load() || original.start_token.is_cancelled() { return }
	mut state := <-m.cell.get().state
	prepare := state.prepare_hook
	mut context := state.hook_context.clone()
	defer { context.drop() }
	m.cell.get().state <- state
	if m.cell.get().services.available(&config, original.root.clone()) {
		if context.present() {
			context.prepare(&config, original.root.clone(), &original.start_token)
			config = m.configured(&original)
		} else if f := prepare {
			f(&config, original.root.clone(), &original.start_token)
			config = m.configured(&original)
		}
	}
	if message := config.launch_error {
		status := if m.cell.get().services.available(&config, original.root.clone()) {
			ServerStatus.misconfigured
		} else {
			ServerStatus.missing
		}
		m.startup_failure(id, generation, status, message.clone())
		return
	}
	if !m.live_generation(id, generation) || !m.cell.get().execution_allowed.load() { return }
	launched := m.cell.get().services.launch(&config, original.root.clone(), &original.start_token, LaunchContext{ manager: m.cell.downgrade(), server: id, generation: generation }) or {
		missing := !m.cell.get().services.available(&config, original.root.clone())
		message := if missing {
			config.install_hint or { '${config.command} was not found on PATH' }
		} else {
			err.msg()
		}
		m.startup_failure(id, generation, if missing { .missing } else { .crashed }, message)
		return
	}
	if !m.live_generation(id, generation) {
		m.cell.get().services.kill(launched.peer, original.name == 'jdtls' && launched.pid != none) or {}
		return
	}
	mut server := m.server(id) or { return }
	server.peer = launched.peer
	server.pid = launched.pid
	server.effective = config
	m.save_server(server.clone())
	target := Target{ server: server.clone() }
	mut params := m.initialize_params(&server)
	if server.name == 'jdtls' {
		options := field(&params, 'initializationOptions')
		if !j_has(&options, 'triggerFiles') {
			if paths := j_ptr(&options, '/settings/java/project/sourcePaths') {
				trigger := m.external('jdtls::source_trigger', obj({
					'root':  json2.Any(server.root.clone())
					'paths': j_clone(&paths)
				})) or { j_null() }
				if path := j_string(&trigger) {
					mut next := j_clone(&options)
					j_put(mut next, 'triggerFiles', arr([json2.Any(path_uri(path))]))
					j_put(mut params, 'initializationOptions', next)
				}
			}
		}
	}
	response := m.call(&target, 'initialize', params, &server.start_token, initialize_timeout) or {
		m.startup_failure(id, generation, .crashed, 'initialize failed (${err.msg()})')
		m.kill_peer(&server)
		m.on_instance_closed(id, generation, none)
		return
	}
	if !m.live_generation(id, generation) {
		m.kill_peer(&server)
		return
	}
	mut caps_value := field(&response, 'capabilities')
	if server.name == 'arduino-language-server' {
		caps_value = m.external('arduino::sanitize_server_capabilities', j_clone(&caps_value)) or { j_clone(&caps_value) }
	}
	server.caps = parse_caps(caps_value)
	for disabled in server.effective.features {
		if disabled.starts_with('-') {
			mut raw := j_object(&server.caps.raw)
			raw.delete(disabled[1..])
			server.caps.raw = obj(raw)
		}
	}
	server.status = .ready
	m.notify(&target, 'initialized', obj({}))
	all := all_settings(&server.effective)
	settings := if all is json2.Null { obj({}) } else { j_clone(&all) }
	m.notify(&target, 'workspace/didChangeConfiguration', obj({
		'settings': settings
	}))
	m.side_effect('external_project::refresh_external_project', obj({
		'server':     json2.Any(id)
		'generation': json2.Any(generation)
	}))
	// The document gate publishes readiness and opens documents atomically with edits.
	_ = <-m.cell.get().document_gate
	mut locked := <-m.cell.get().state
	if current := locked.servers[id] {
		if current.generation != generation || current.start_token.is_cancelled() {
			m.cell.get().state <- locked
			m.cell.get().document_gate <- true
			m.kill_peer(&server)
			return
		}
	} else {
		m.cell.get().state <- locked
		m.cell.get().document_gate <- true
		m.kill_peer(&server)
		return
	}
	locked.servers[id] = server.clone()
	mut opened := []u64{}
	mut notifications := []json2.Any{}
	keys := locked.docs.keys()
	for doc in keys {
		mut d := locked.docs[doc].clone()
		if d.notebook != none { continue }
		for mut attached in d.servers {
			if attached.server == id && attached.opened_gen != ?u64(generation) {
				if server.caps.open_close { notifications << d.did_open_params() }
				attached.opened_gen = generation
				opened << doc
			}
		}
		locked.docs[doc] = d
	}
	m.cell.get().state <- locked
	ready := Target{ server: server.clone() }
	for notification in notifications {
		m.notify(&ready, 'textDocument/didOpen', j_clone(&notification))
	}
	m.cell.get().document_gate <- true
	for doc in opened {
		m.side_effect('pull::schedule_pull', obj({
			'doc':    json2.Any(doc)
			'server': json2.Any(id)
			'delay':  json2.Any(0)
		}))
	}
	for symbol in ['notebook::reopen_notebooks', 'clang_tidy::check_clang_tidy',
		'vue_navigation::check_vue_navigation'] {
		m.side_effect(symbol.clone(), json2.Any(id))
	}
	m.emit(Event{ kind: 'language-server-status', server: id, value: json2.Any('ready') })
	m.spawn_supervisor(id, generation, server.peer)
}

fn (m &LspManager) spawn_supervisor(id u64, generation u64, peer u64) {
	weak := m.cell.downgrade()
	services := m.cell.get().services
	spawn supervisor_worker(weak, services, id, generation, peer)
}

fn supervisor_worker(weak arc.Weak[ManagerCell], services Services, id u64, generation u64, peer u64) {
	code := services.closed(peer, 0) or { return }
	mut cell := weak.upgrade() or { return }
	defer { cell.drop() }
	m := LspManager{ cell: cell.clone() }
	m.on_instance_closed(id, generation, code)
}

fn (m &LspManager) on_instance_closed(id u64, generation u64, code ?int) {
	if m.cell.get().shutting_down.load() { return }
	original := m.server(id) or { return }
	if original.generation != generation || original.status == .stopped { return }
	decision := m.cell.get().services.on_closed(&original, generation, code) or { ClosedDecision{ message: err.msg() } }
	if !decision.active { return }
	mut state := <-m.cell.get().state
	mut server := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if server.generation != generation || server.status == .stopped {
		m.cell.get().state <- state
		return
	}
	server.peer = 0
	server.restarts++
	server.status = if decision.retry_after != none { .idle } else { decision.status }
	server.start_error = decision.message.clone()
	root := server.root.clone()
	state.servers[id] = server
	m.cell.get().state <- state
	m.file_watch_roots_changed()
	if !os.is_dir(root) {
		m.forget([id])
		return
	}
	if delay := decision.retry_after {
		time.sleep(delay)
		current := m.server(id) or { return }
		if current.generation == generation && current.status == .idle { m.ensure_started(id) }
	} else {
		m.fallbacks_take_over()
	}
}

fn parse_caps(raw json2.Any) ServerCaps {
	mut caps := ServerCaps{ raw: j_clone(&raw) }
	encoding := txt(&raw, 'positionEncoding')
	caps.encoding = match encoding {
		'utf-8' { .utf8 }
		'utf-32' { .utf32 }
		else { .utf16 }
	}
	sync := field(&raw, 'textDocumentSync')
	kind := if j_is_object(&sync) { field(&sync, 'change') } else { j_clone(&sync) }
	caps.sync_kind = match integer(&kind) {
		1 { .full }
		2 { .incremental }
		else { .none }
	}
	caps.open_close = if j_is_object(&sync) {
		j_flag(&sync, 'openClose')
	} else {
		integer(&kind) != 0
	}
	save := field(&sync, 'save')
	if save is bool {
		if save { caps.save = false }
	} else if j_is_object(&save) {
		caps.save = j_flag(&save, 'includeText')
	}
	commands := j_ptr(&raw, '/executeCommandProvider/commands') or { arr([]json2.Any{}) }
	caps.commands = json_strings(&commands)
	triggers := j_ptr(&raw, '/completionProvider/triggerCharacters') or { arr([]json2.Any{}) }
	caps.completion_triggers = json_strings(&triggers)
	if kinds := j_ptr(&raw, '/codeActionProvider/codeActionKinds') {
		caps.code_action_kinds = json_strings(&kinds)
	}
	schemes := j_ptr(&raw, '/workspace/textDocumentContent/schemes') or { arr([]json2.Any{}) }
	caps.content_schemes = json_strings(&schemes)
	types := j_ptr(&raw, '/semanticTokensProvider/legend/tokenTypes') or { arr([]json2.Any{}) }
	modifiers := j_ptr(&raw, '/semanticTokensProvider/legend/tokenModifiers') or { arr([]json2.Any{}) }
	caps.semantic_types = json_strings(&types)
	caps.semantic_modifiers = json_strings(&modifiers)
	return caps
}

fn (m &LspManager) initialize_params(server &Server) json2.Any {
	mut options := j_clone(&server.effective.initialization_options)
	if server.name == 'jdtls' {
		if options !is map[string]json2.Any { options = obj({}) }
		j_put(mut options, 'settings', all_settings(&server.effective))
		roots := m.server_workspace_roots(server)
		workspace := m.jdtls_workspace_state()
		if workspace.shared_workspace || roots.len > 1 {
			mut uris := []string{}
			for root in roots { uris << path_uri(root.clone()) }
			j_put(mut options, 'workspaceFolders', j_values_strings(&uris))
		}
		mut triggers := []string{}
		for _, d in m.doc_states() {
			if d.language == 'java' && os.is_abs_path(d.path) && d.servers.any(it.server == server.id) {
				triggers << path_uri(d.path.clone())
			}
		}
		if triggers.len > 0 && !j_has(&options, 'triggerFiles') {
			j_put(mut options, 'triggerFiles', j_values_strings(&triggers))
		}
	}
	mut caps := m.external('caps::client_capabilities', j_null()) or { obj({
		'general': obj({
			'positionEncodings': arr([json2.Any('utf-16'), json2.Any('utf-8'), json2.Any('utf-32')])
		})
	}) }
	if server.name == 'arduino-language-server' {
		caps = m.external('arduino::configure_client_capabilities', j_clone(&caps)) or { obj({}) }
	}
	if server.name == 'gopls' {
		j_put(mut caps, 'experimental', obj({
			'interactiveResolve': obj({
				'inputTypes': arr([json2.Any('string')])
			})
		}))
	}
	if server.name == 'csharp-ls' {
		j_put(mut caps, 'experimental', obj({
			'csharp': obj({
				'metadataUris': json2.Any(true)
			})
		}))
	}
	mut params := obj({
		'processId':        json2.Any(os.getpid())
		'clientInfo':       obj({
			'name':    json2.Any('OpenIDEA')
			'version': json2.Any('0.1.0')
		})
		'locale':           json2.Any('en')
		'rootPath':         json2.Any(server.root.clone())
		'rootUri':          json2.Any(path_uri(server.root.clone()))
		'workspaceFolders': m.workspace_folders(server)
		'capabilities':     j_clone(&caps)
		'trace':            json2.Any('off')
	})
	if options !is json2.Null { j_put(mut params, 'initializationOptions', options) }
	return params
}

fn (m &LspManager) workspace_folders(server &Server) json2.Any {
	mut folders := []json2.Any{}
	for root in m.server_workspace_roots(server) {
		folders << obj({
			'uri':  json2.Any(path_uri(root.clone()))
			'name': json2.Any(os.file_name(root))
		})
	}
	return arr(folders)
}

fn (m &LspManager) attach_fallbacks() {
	for id, d in m.doc_states() {
		if d.notebook != none { continue }
		wanted := m.servers_for(d.language.clone(), d.path.clone())
		mut added := []u64{}
		mut state := <-m.cell.get().state
		mut current := (state.docs[id] or {
			m.cell.get().state <- state
			continue
		}).clone()
		for server in wanted {
			if !current.servers.any(it.server == server) {
				current.servers << Attached{ server: server }
				added << server
			}
		}
		mut sorted := []Attached{}
		for server in wanted {
			for a in current.servers { if a.server == server { sorted << a.clone() } }
		}
		for a in current.servers { if a.server !in wanted { sorted << a.clone() } }
		current.servers = sorted
		state.docs[id] = current
		m.cell.get().state <- state
		for server in added {
			if s := m.server(server) {
				if s.running() { m.open_attached(id, &s) }
			}
			m.ensure_started(server)
		}
	}
}

fn (m &LspManager) fallbacks_take_over() {
	m.attach_fallbacks()
	m.detach_shadowed_fallbacks()
}

fn (m &LspManager) detach_shadowed_fallbacks() {
	mut detached := []u64{}
	for id, d in m.doc_states() {
		configs := m.language_servers(d.language.clone())
		wanted := m.servers_for(d.language.clone(), d.path.clone())
		mut gone := []u64{}
		for a in d.servers {
			s := m.server(a.server) or { continue }
			if a.server in wanted { continue }
			if configs.any((it.fallback && it.name == s.name) || s.name in it.replaces) || s.name == 'clangd' && wanted.any(m.server_name(it) == 'arduino-language-server') {
				gone << a.server
				if s.running() && a.opened_gen == ?u64(s.generation) && s.caps.open_close {
					m.notify(&Target{ server: s.clone() }, 'textDocument/didClose', obj({
						'textDocument': obj({
							'uri': json2.Any(d.uri.clone())
						})
					}))
				}
				m.emit(Event{ kind: 'diagnostics', path: d.path.clone(), source: s.name.clone(), value: arr([]json2.Any{}) })
			}
		}
		if gone.len == 0 { continue }
		mut state := <-m.cell.get().state
		if value := state.docs[id] {
			mut updated := value.clone()
			updated.servers = updated.servers.filter(it.server !in gone)
			state.docs[id] = updated
		}
		m.cell.get().state <- state
		for server in gone { if server !in detached { detached << server } }
	}
	mut unused := []u64{}
	for id in detached {
		mut used := false
		for _, d in m.doc_states() { if d.servers.any(it.server == id) { used = true } }
		if !used { unused << id }
	}
	for id in unused { m.stop_instance(id, true) }
	m.forget(unused)
}

fn (m &LspManager) server_name(id u64) string {
	s := m.server(id) or { return ''.to_owned() }
	return s.name.clone()
}

fn (m &LspManager) stop_unlisted() {
	mut gone := []u64{}
	for s in m.all_servers() {
		mut used := false
		for language in s.languages {
			if m.language_servers(language.clone()).any(it.name == s.name) { used = true }
		}
		if !used {
			m.stop_instance(s.id, true)
			gone << s.id
		}
	}
	mut state := <-m.cell.get().state
	for id in state.docs.keys() {
		mut d := state.docs[id].clone()
		d.servers = d.servers.filter(it.server !in gone)
		state.docs[id] = d
	}
	m.cell.get().state <- state
	m.forget(gone)
}

fn (m &LspManager) forget(gone []u64) {
	mut state := <-m.cell.get().state
	for id in gone { state.servers.delete(id) }
	state.order = state.order.filter(it !in gone)
	m.cell.get().state <- state
	for id in gone { m.emit(Event{ kind: 'language-server-removed', server: id }) }
}

pub fn (m &LspManager) set_execution_allowed(allowed bool) {
	previous := m.cell.get().execution_allowed.load()
	m.cell.get().execution_allowed.store(allowed)
	if !allowed {
		m.side_effect('go_mod::Queries::cancel_all', j_null())
		for server in m.all_servers() { server.start_token.cancel() }
	}
	if allowed && !previous {
		for server in m.all_servers() {
			m.reset_server(server.id)
			m.ensure_started(server.id)
		}
	}
	if allowed != previous { m.side_effect('injections::injection_providers_changed', j_null()) }
}

fn (m &LspManager) reset_server(id u64) {
	mut s := m.server(id) or { return }
	s.status = .idle
	s.restarts = 0
	s.start_error = ''
	m.save_server(s)
}

pub fn (m &LspManager) reconfigure_soon() { spawn reconfigure_worker(m.clone()) }

fn reconfigure_worker(m LspManager) { m.reconfigure() }

pub fn (m &LspManager) reconfigure() {
	_ = <-m.cell.get().reconfigure_gate
	defer { m.cell.get().reconfigure_gate <- true }
	if !m.cell.get().execution_allowed.load() {
		for s in m.all_servers() { m.stop_instance(s.id, true) }
		return
	}
	existing := m.all_servers().map(it.id)
	m.reconfigure_jdtls_workspace()
	m.stop_unlisted()
	for s in m.all_servers() {
		if s.id !in existing { continue }
		next := m.configured(&s)
		if next == s.effective { continue }
		mut a := next.clone()
		a.settings = j_null()
		mut b := s.effective.clone()
		b.settings = j_null()
		if s.running() && a == b && !source_paths_removed(&s.effective, &next) {
			mut updated := s.clone()
			updated.effective = next.clone()
			m.save_server(updated)
			m.notify(&Target{ server: s.clone() }, 'workspace/didChangeConfiguration', obj({
				'settings': all_settings(&next)
			}))
			continue
		}
		if s.status != .stopped {
			m.stop_instance(s.id, false)
			m.reset_server(s.id)
			m.ensure_started(s.id)
		}
	}
	m.attach_fallbacks()
	m.detach_shadowed_fallbacks()
	m.side_effect('injections::injection_providers_changed', j_null())
}

fn (m &LspManager) reconfigure_jdtls_workspace() {
	desired, roots := m.desired_jdtls_workspace()
	current := m.jdtls_workspace_state()
	if current.shared_workspace == desired && (!desired || current.roots == roots) { return }
	_ = <-m.cell.get().document_gate
	mut state := <-m.cell.get().state
	state.workspace = JdtlsWorkspace{ initialized: true, shared_workspace: desired, roots: roots, transitioning: true }
	mut retired := []u64{}
	for id, s in state.servers { if is_local_jdtls(&s.config) { retired << id } }
	for id in state.docs.keys() {
		mut d := state.docs[id].clone()
		d.servers = d.servers.filter(it.server !in retired)
		state.docs[id] = d
	}
	m.cell.get().state <- state
	m.cell.get().document_gate <- true
	for id in retired { m.stop_instance(id, true) }
	m.forget(retired)
	mut next := <-m.cell.get().state
	next.workspace.transitioning = false
	m.cell.get().state <- next
	m.attach_fallbacks()
}

pub fn (m &LspManager) restart(id u64) ! {
	_ = <-m.cell.get().reconfigure_gate
	server := m.server(id) or {
		m.cell.get().reconfigure_gate <- true
		return failure(.not_found, 'unknown language server ${id}')
	}
	if !os.is_dir(server.root) {
		m.cell.get().reconfigure_gate <- true
		return failure(.unavailable, 'the workspace root of ${server.name} is gone: ${server.root}')
	}
	m.stop_instance(id, false)
	m.reset_server(id)
	m.ensure_started(id)
	m.detach_shadowed_fallbacks()
	m.cell.get().reconfigure_gate <- true
	if m.wait_ready(id, 60 * time.second) != none { return }
	current := m.server(id) or { return failure(.unavailable, 'language server was removed') }
	if current.status != .starting {
		return failure(.unavailable, if current.start_error == '' {
			'${current.name} failed to start'
		} else {
			current.start_error.clone()
		})
	}
}

pub fn (m &LspManager) stop(id u64) ! {
	_ = <-m.cell.get().reconfigure_gate
	defer { m.cell.get().reconfigure_gate <- true }
	if m.server(id) == none { return failure(.not_found, 'unknown language server ${id}') }
	m.stop_instance(id, true)
}

fn (m &LspManager) stop_instance(id u64, final_stop bool) {
	mut server := m.server(id) or { return }
	server.start_token.cancel()
	server.status = if final_stop { .stopped } else { .idle }
	m.save_server(server.clone())
	if server.peer == 0 { return }
	if server.pid == none && server.effective.connect != none {
		m.kill_peer(&server)
	} else {
		m.side_effect('external_project::close_external_project', json2.Any(id))
		token := new_cancellation_token()
		m.cell.get().services.request(server.peer, 'shutdown', j_null(), &token, 3 * time.second) or {}
		m.cell.get().services.notify(server.peer, 'exit', j_null()) or {}
		m.cell.get().services.closed(server.peer, 3 * time.second) or {}
		m.kill_peer(&server)
	}
	server.peer = 0
	server.pid = none
	m.save_server(server)
	m.file_watch_roots_changed()
}

fn (m &LspManager) kill_peer(server &Server) {
	m.cell.get().services.kill(server.peer, is_local_jdtls(&server.config) && server.pid != none) or {}
}

pub fn (m &LspManager) shutdown_all() {
	m.cell.get().shutting_down.store(true)
	m.side_effect('go_mod::Queries::cancel_all', j_null())
	_ = <-m.cell.get().reconfigure_gate
	defer { m.cell.get().reconfigure_gate <- true }
	mut tasks := []thread{}
	for s in m.all_servers() { tasks << spawn stop_worker(m.clone(), s.id) }
	tasks.wait()
}

fn stop_worker(m LspManager, id u64) { m.stop_instance(id, true) }

pub fn (m &LspManager) resend_diagnostics() {
	for server in m.all_servers() {
		for path, items in server.diagnostics {
			m.emit(Event{ kind: 'diagnostics', server: server.id, path: path.clone(), source: server.name.clone(), value: arr(items.clone()) })
		}
	}
}

// Small native dependency adapters for handler.rs/jdtls.rs: their settings
// merge is required to preserve the selected file's restart decision.
fn merge_json(base &json2.Any, overlay &json2.Any) json2.Any {
	if j_is_object(base) && j_is_object(overlay) {
		mut out := j_object(base)
		for key, value in j_object(overlay) {
			previous := if item := out[key] { j_clone(&item) } else { j_null() }
			j_insert(mut out, key.clone(), merge_json(&previous, &value))
		}
		return obj(out)
	}
	return j_clone(overlay)
}

fn all_settings(config &LanguageServerConfig) json2.Any {
	mut out := j_clone(&config.initialization_options)
	if config.name == 'jdtls' {
		out = j_get(&out, 'settings') or { obj({}) }
		if nested := j_get(&config.settings, 'settings') { out = merge_json(&out, &nested) }
		mut direct := j_object(&config.settings)
		direct.delete('settings')
		value := obj(direct)
		return merge_json(&out, &value)
	}
	if config.settings !is json2.Null { out = merge_json(&out, &config.settings) }
	return out
}

fn source_paths_removed(current &LanguageServerConfig, next &LanguageServerConfig) bool {
	if current.name != 'jdtls' { return false }
	before := all_settings(current)
	after := all_settings(next)
	return j_ptr(&before, '/java/project/sourcePaths') != none && j_ptr(&after, '/java/project/sourcePaths') == none
}
