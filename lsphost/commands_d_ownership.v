module lsphost

import lspmanager
import x.json2

fn record_before_multi_file_edit(project &Project, edit &WorkspaceEdit) {
	if edit.files.len <= 1 { return }
	mut paths := []string{}
	for file in edit.files { if file.kind == .edit { paths << file.path.clone() } }
	token := new_cancellation_token()
	project.document(DocumentRequest{ op: .record_history, paths: paths, label: 'Apply changes' }, &token) or {
		message := err.msg()
		project.cell.get().services.warn(&message)
	}
}

pub fn apply_workspace_edit(host &Host, window &string, edit WorkspaceEdit) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	record_before_multi_file_edit(&p, &edit)
	p.document(DocumentRequest{ op: .apply_edit, edit: edit.clone() }, &token) or { return err }
}

pub fn apply_agent_workspace_edit(host &Host, window &string, edit WorkspaceEdit) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	record_before_multi_file_edit(&p, &edit)
	p.document(DocumentRequest{ op: .apply_agent_edit, edit: edit.clone() }, &token) or { return err }
}

pub fn prepare_workspace_edit(host &Host, window &string, edit WorkspaceEdit) !WorkspaceEdit {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.document(DocumentRequest{ op: .prepare_edit, edit: edit.clone() }, &token) or { return err }
	return r.edit.clone()
}

pub fn undo_workspace_edit(host &Host, window &string, id u32) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	p.document(DocumentRequest{ op: .undo, id: id }, &token) or { return err }
}

pub fn redo_workspace_edit(host &Host, window &string, id u32) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	p.document(DocumentRequest{ op: .redo, id: id }, &token) or { return err }
}

fn invocation(p &Project, snap &Snapshot) Invocation {
	return Invocation{ client: p.window(), workspace_root: p.root(), document: provider_document(snap), selected_paths: [snap.path.clone()] }
}

pub fn lsp_execute_command(host &Host, window &string, doc u64, command Command) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	if command.command.starts_with('openidea.plugin-language:') {
		rest := command.command['openidea.plugin-language:'.len..]
		colon := rest.index(':') or { return failure(.invalid_input, 'Invalid plugin command') }
		if !p.cell.get().services.has_plugin_host() {
			return failure(.not_found, 'Plugin host unavailable')
		}
		mut argument := []string{}
		if command.arguments.len > 0 {
			if text := lspmanager.j_string(&command.arguments[0]) {
				if value := json2.decode[json2.Any](text) {
					if s := lspmanager.j_string(&value) { argument << s }
				}
			}
		}
		snap := p.snapshot(doc) or { return err }
		p.plugin(PluginRequest{
			op:         .run_language_command
			plugin:     rest[..colon].clone()
			command:    rest[colon + 1..].clone()
			argument:   if argument.len > 0 {
				?string(argument[0].clone())
			} else {
				?string(none)
			}
			invocation: invocation(&p, &snap)
		}, &token) or { return err }
		return
	}
	if run_plugin_server_command(host, window, doc, none, &command) or { return err } { return }
	p.server(ServerRequest{ op: .execute_command, doc: doc, command: command }, &token) or { return err }
}

fn run_plugin_server_command(host &Host, window &string, doc u64, server ?u64, requested &Command) !bool {
	p := host.project(window) or { return false }
	if !p.cell.get().services.has_plugin_host() { return false }
	token := new_cancellation_token()
	provided := p.server(ServerRequest{ op: .provides_command, doc: doc, server: server, command: requested.clone() }, &token) or { return err }
	if provided.flag { return false }
	names := p.server(ServerRequest{ op: .server_names, doc: doc, server: server }, &token) or { return err }
	claimed := p.plugin(PluginRequest{ op: .server_command, server_names: names.paths.clone(), command: requested.command.clone() }, &token) or { return err }
	pair := claimed.command or { return false }
	if pair.len != 2 {
		return failure(.protocol, 'plugin server-command adapter returned an invalid claim')
	}
	snap := p.snapshot(doc) or { return err }
	arguments := json2.Any(requested.arguments.clone()).json_str()
	p.plugin(PluginRequest{ op: .run_language_command, plugin: pair[0].clone(), command: pair[1].clone(), argument: arguments, invocation: invocation(&p, &snap) }, &token) or { return err }
	return true
}

pub fn lsp_resolve_command(host &Host, window &string, request u64, doc u64, server u64, input_command Command, answers []json2.Any) !json2.Any {
	p := host.project(window) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	native_request := ServerRequest{ op: .resolve_command, doc: doc, server: server, command: input_command, items: answers }
	reply := p.server(native_request, &token) or { return err }
	return lspmanager.j_clone(&reply.payload)
}

pub fn lsp_execute_code_action(host &Host, window &string, request u64, doc u64, action CodeAction, answers []json2.Any) ![]string {
	p := host.project(window) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	check_cancel(&token) or { return err }
	edited := action.edit != none
	reference := plugin_action_open(&action)
	if edit := action.edit {
		p.document(DocumentRequest{ op: .apply_edit, edit: edit.clone() }, &token) or { return err }
	}
	if command := action.command {
		if run_plugin_server_command(host, window, doc, action.server, &command) or { return err } {
			return []string{}
		}
		if edited && is_client_follow_up(&p, doc, action.server, &command) or { return err } {
			return []string{}
		}
		r := p.server(ServerRequest{ op: .execute_action_command, doc: doc, server: action.server, command: command.clone(), items: answers }, &token) or { return err }
		return r.paths.clone()
	}
	if r := reference {
		if open := r.open { return [open.clone()] }
	}
	return []string{}
}

pub fn plugin_language_visuals(host &Host, window &string, doc u64) !PluginLanguageVisuals {
	p := host.project(window) or { return err }
	snap := p.snapshot(doc) or { return err }
	token := new_cancellation_token()
	generation := p.server(ServerRequest{ op: .injection_generation }, &token) or { return err }
	d := provider_document(&snap)
	mut out := PluginLanguageVisuals{ version: d.version }
	if d.text.len <= max_document_bytes && p.cell.get().services.has_plugin_host() {
		result := p.plugin(PluginRequest{ op: .visuals, document: d.clone() }, &token) or { return err }
		out = PluginLanguageVisuals{ version: d.version, injections: result.visuals.injections.clone(), colors: result.visuals.colors.clone(), gutter_actions: result.visuals.gutter_actions.clone(), hover_actions: result.visuals.hover_actions.clone() }
	}
	p.server(ServerRequest{ op: .set_injections, doc: doc, version: u32(d.version), generation: generation.generation, injections: out.injections.clone() }, &token) or { return err }
	return out
}

pub fn plugin_color_presentations(host &Host, window &string, doc u64, plugin string, range Range, color json2.Any) ![]string {
	p := host.project(window) or { return err }
	snap := p.snapshot(doc) or { return err }
	token := new_cancellation_token()
	start := utf16_offset(&snap.text, Pos(range.start)) or { return failure(.invalid_input, 'Invalid color range') }
	end := utf16_offset(&snap.text, Pos(range.end)) or { return failure(.invalid_input, 'Invalid color range') }
	if end < start { return failure(.invalid_input, 'Invalid color range') }
	if !p.cell.get().services.has_plugin_host() { return []string{} }
	r := p.plugin(PluginRequest{ op: .color_presentations, document: provider_document(&snap), plugin: plugin, range: range, payload: color }, &token) or { return err }
	return r.strings.clone()
}

pub fn plugin_formatters(services &Services) ![]json2.Any {
	if !services.has_plugin_host() { return []json2.Any{} }
	token := new_cancellation_token()
	q := PluginRequest{ op: .formatters }
	r := services.call_plugin(&q, &token) or { return err }
	return r.items.clone()
}
