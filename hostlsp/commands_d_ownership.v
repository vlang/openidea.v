module hostlsp

import x.json2

fn invocation(h &Host, window string, doc u64, plugin string, command string, argument ?string) !Call {
	p := h.project(window.clone()) or { return err }
	s := h.snapshot(window.clone(), doc) or { return err }
	return Call{
		window:   window
		doc:      doc
		root:     p.root.clone()
		plugin:   plugin
		name:     command
		argument: argument
		provider: ProviderDocument{ path: s.path.clone(), language: s.language.clone(), text: s.text.clone(), version: u64(s.version) }
		strings:  [s.path.clone()]
	}
}

pub fn run_plugin_server_command(h &Host, window string, doc u64, server ?u64, command &Command) !bool {
	if !h.cell.get().services.has_plugins() { return false }
	h.project(window.clone()) or { return false }
	provided := h.query(.provides_command, Call{ window: window.clone(), doc: doc, server: server, command: command.clone() }) or { return false }
	if provided.boolean { return false }
	names := h.query(.server_names, Call{ window: window.clone(), doc: doc, server: server }) or { return false }
	p := h.optional_plugin(.server_command, Call{ window: window.clone(), doc: doc, command: command.clone(), strings: names.strings.clone() })
	claim := p.plugin_command or { return false }
	argument_values := json2.Any(command.arguments.clone())
	serialized_arguments := j_encode(&argument_values)
	call := invocation(h, window, doc, claim.plugin.clone(), claim.command.clone(), serialized_arguments) or { return err }
	cancel := new_cancellation_token()
	h.required_plugin(.run_language_command, call, &cancel) or { return err }
	return true
}

pub fn lsp_execute_command(h &Host, window string, doc u64, command Command) ! {
	h.require_trust(window.clone()) or { return err }
	prefix := 'openidea.plugin-language:'
	if command.command.starts_with(prefix) {
		rest := command.command[prefix.len..]
		sep := rest.index(':') or { return failure(.invalid, 'Invalid plugin command') }
		if !h.cell.get().services.has_plugins() {
			return failure(.not_found, 'Plugin host unavailable')
		}
		mut argument := ?string(none)
		if command.arguments.len > 0 {
			first := command.arguments[0]
			if first is string {
				if parsed := json2.decode[json2.Any](first.clone()) {
					if parsed is string { argument = parsed.clone() }
				}
			}
		}
		call := invocation(h, window, doc, rest[..sep].clone(), rest[sep + 1..].clone(), argument) or { return err }
		cancel := new_cancellation_token()
		h.required_plugin(.run_language_command, call, &cancel) or { return err }
		return
	}
	if run_plugin_server_command(h, window.clone(), doc, none, &command) or { return err } {
		return
	}
	h.query(.execute_command, Call{ window: window, doc: doc, command: command }) or { return err }
}

pub fn lsp_execute_code_action(h &Host, window string, request u64, doc u64, action CodeAction, answers []ProtocolValue) ![]string {
	h.require_trust(window.clone()) or { return err }
	cancel := h.begin_request(request)
	defer { h.end_request(request) }
	if cancel.is_cancelled() { return cancelled() }
	edited := action.edit != none
	mut paths := []string{}
	if ref := plugin_action_open(&action) {
		if path := ref.open { paths << path }
	}
	if edit := action.edit {
		h.query(.apply_edit, Call{ window: window.clone(), edit: edit }) or { return err }
	}
	if command := action.command {
		if run_plugin_server_command(h, window.clone(), doc, action.server, &command) or { return err } {
			return []string{}
		}
		if edited && is_client_follow_up(h, window.clone(), doc, action.server, &command) {
			return []string{}
		}
		r := h.run(.execute_action_command, &Call{ window: window, doc: doc, server: action.server, command: command, values: answers }, &cancel) or { return err }
		return r.strings.clone()
	}
	return paths
}

pub fn lsp_servers(h &Host, window string) ![]ServerInfo {
	h.project(window.clone()) or { return err }
	r := h.query(.servers, Call{ window: window }) or { return err }
	return r.servers.clone()
}

pub fn lsp_message_request_answer(h &Host, id u32, choice ?string) ! {
	h.query(.answer_message, Call{ id: id, optional_text: choice }) or { return err }
}

pub fn lsp_resend_diagnostics(h &Host, window string) ! {
	h.project(window.clone()) or { return err }
	h.query(.resend_diagnostics, Call{ window: window }) or { return err }
}

pub fn lsp_restart(h &Host, window string, server u64) ! {
	h.require_trust(window.clone()) or { return err }
	p := h.project(window.clone()) or { return err }
	servers := lsp_servers(h, window.clone()) or { return err }
	mut java := false
	for s in servers { if s.id == server && s.name == 'jdtls' { java = true } }
	h.query(.restart, Call{ window: window.clone(), server: server }) or { return err }
	if java && p.kotlin_bridge {
		h.query(.schedule_kotlin, Call{ window: window }) or { return err }
	}
}

pub fn lsp_restart_named(h &Host, name string) ! {
	for p in h.projects() {
		servers := lsp_servers(h, p.window.clone()) or {
			h.warn(p.window.clone(), err.msg())
			continue
		}
		mut ids := []u64{}
		for s in servers { if s.name == name { ids << s.id } }
		if ids.len == 0 { continue }
		for id in ids {
			h.query(.restart, Call{ window: p.window.clone(), server: id }) or { h.warn(p.window.clone(), err.msg()) }
		}
		if name == 'jdtls' && p.kotlin_bridge {
			h.query(.schedule_kotlin, Call{ window: p.window.clone() }) or { h.warn(p.window.clone(), err.msg()) }
		}
	}
}

pub fn record_before_multi_file_edit(h &Host, window string, edit &WorkspaceEdit) {
	if edit.files.len <= 1 { return }
	mut paths := []string{}
	for file in edit.files { if file.kind == .edit { paths << file.path.clone() } }
	h.query(.record_history, Call{ window: window.clone(), strings: paths, name: 'Apply changes' }) or { h.warn(window.clone(), err.msg()) }
}

pub fn apply_workspace_edit(h &Host, window string, edit WorkspaceEdit) ! {
	h.project(window.clone()) or { return err }
	record_before_multi_file_edit(h, window.clone(), &edit)
	h.query(.apply_edit, Call{ window: window, edit: edit }) or { return err }
}

pub fn apply_agent_workspace_edit(h &Host, window string, edit WorkspaceEdit) ! {
	h.project(window.clone()) or { return err }
	record_before_multi_file_edit(h, window.clone(), &edit)
	h.query(.apply_agent_edit, Call{ window: window, edit: edit }) or { return err }
}

pub fn prepare_workspace_edit(h &Host, window string, edit WorkspaceEdit) !WorkspaceEdit {
	h.project(window.clone()) or { return err }
	return h.prepare_edit(window, edit) or { return err }
}

pub fn undo_workspace_edit(h &Host, window string, id u32) ! {
	h.project(window.clone()) or { return err }
	h.query(.undo_edit, Call{ window: window, id: id }) or { return err }
}

pub fn redo_workspace_edit(h &Host, window string, id u32) ! {
	h.project(window.clone()) or { return err }
	h.query(.redo_edit, Call{ window: window, id: id }) or { return err }
}
