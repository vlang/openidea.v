module lsphost

import os
import x.json2

fn prepare_actions(project &Project, doc u64, version u32, actions []CodeAction) ![]CodeAction {
	if project.version(doc) or { return err } != version {
		return failure(.out_of_sync, 'document changed while computing code actions; request them again')
	}
	token := new_cancellation_token()
	mut out := actions
	for mut action in out {
		if edit := action.edit {
			reply := project.document(DocumentRequest{ op: .prepare_edit, edit: edit.clone() }, &token) or { return err }
			action.edit = reply.edit.clone()
		}
	}
	return out
}

pub fn organizes_imports(action &CodeAction) bool {
	k := action.kind or { return false }
	return k == organize_imports || k.starts_with('source.organizeImports.')
}

fn with_ruff_organize_imports(host &Host, window &string, doc u64, only &[]string, result &ServerOutcome, token &CancellationToken) ![]CodeAction {
	check_cancel(token) or { return err }
	if organize_imports !in *only || (result.error_value == none && result.reply.actions.any(organizes_imports(&it))) {
		r := result.value() or { return err }
		return r.actions.clone()
	}
	if e := result.error_value {
		if e.kind !in [.not_found, .unavailable] { return e.clone() }
	}
	fallback := ruff_organize_imports(host, window, doc, token) or { return err }
	if action := fallback.value {
		mut out := result.reply.actions.clone()
		out << action.clone()
		return out
	}
	r := result.value() or { return err }
	return r.actions.clone()
}

fn ruff_organize_imports(host &Host, window &string, doc u64, token &CancellationToken) !MaybeAction {
	p := host.project(window) or { return err }
	mut disabled := []string{}
	mut files := []FileEdit{}
	reply := p.external(ExternalRequest{ op: .python_import_edits, doc: doc }, token) or {
		if err is HostError && err.missing_tool {
			disabled << 'Install Ruff to optimize imports in Python files'
			ExternalReply{ present: true }
		} else {
			return err
		}
	}
	if !reply.present { return MaybeAction{} }
	if disabled.len == 0 {
		files << FileEdit{ kind: .edit, path: reply.path.clone(), edits: reply.edits.clone() }
	}
	return MaybeAction{
		value: CodeAction{
			title:           'Optimize Imports (Ruff)'
			kind:            ruff_organize_imports_kind
			is_preferred:    true
			disabled_reason: if disabled.len > 0 {
				?string(disabled[0].clone())
			} else {
				?string(none)
			}
			edit:            if disabled.len == 0 {
				?WorkspaceEdit(WorkspaceEdit{ files: files })
			} else {
				?WorkspaceEdit(none)
			}
			server:          plugin_server
		}
	}
}

fn plugin_edit_roots(project &Project) []string {
	mut roots := [project.root()]
	roots << project.cell.get().content_roots.clone()
	return roots
}

pub fn plugin_file_edits(roots &[]string, a &PluginCodeAction) !([]FileEdit, ?string) {
	mut files := []FileEdit{}
	mut created_with_text := []string{}
	for operation in a.operations {
		match operation.kind {
			.create {
				path := native_resolve_path(roots, &operation.path, true) or { return err }
				files << FileEdit{ kind: .create, path: path.clone(), overwrite: operation.overwrite }
				if operation.text != '' {
					files << FileEdit{ kind: .edit, path: path.clone(), edits: [TextEdit{ range: Range{}, new_text: operation.text.clone() }] }
					created_with_text << path
				}
			}
			.rename {
				from := native_resolve_path(roots, &operation.from, false) or { return err }
				to := native_resolve_path(roots, &operation.to, false) or { return err }
				files << FileEdit{ kind: .rename, from: from, to: to }
			}
			.delete {
				path := native_resolve_path(roots, &operation.path, false) or { return err }
				files << FileEdit{ kind: .delete, path: path }
			}
			.edit { return failure(.invalid_input, 'plugin file operation cannot be a text edit') }
		}
	}
	for edit in a.edits {
		path := native_resolve_path(roots, &edit.path, true) or { return err }
		if path in created_with_text {
			return failure(.invalid_input, 'put the text of a created file in its `create`, not in an edit')
		}
		files << FileEdit{ kind: .edit, path: path, edits: edit.edits.clone() }
	}
	open := if value := a.open {
		?string(native_resolve_path(roots, &value, true) or { return err })
	} else {
		?string(none)
	}
	return files, open
}

pub fn plugin_code_action_in(plugin &string, roots &[]string, a PluginCodeAction) CodeAction {
	lazy := a.edits.len == 0 && a.operations.len == 0 && a.data != none
	mut disabled := []string{}
	files, open := plugin_file_edits(roots, &a) or {
		disabled << err.msg()
		[]FileEdit{}, ?string(none)
	}
	data := if lazy || open != none {
		action_ref_json(&PluginActionRef{
			plugin: plugin.clone()
			data:   if lazy {
				a.data
			} else {
				?string(none)
			}
			open:   open
			file:   a.file_action
		})
	} else {
		json2.Any(json2.Null{})
	}
	return CodeAction{
		title:           a.title
		kind:            a.kind
		is_preferred:    a.preferred
		disabled_reason: if disabled.len > 0 {
			?string(disabled[0].clone())
		} else {
			?string(none)
		}
		edit:            if lazy {
			?WorkspaceEdit(none)
		} else {
			?WorkspaceEdit(WorkspaceEdit{ files: files })
		}
		data:            data
		server:          plugin_server
	}
}

fn resolve_action(host &Host, window &string, doc u64, action CodeAction) !CodeAction {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	if action.server != plugin_server {
		r := p.server(ServerRequest{ op: .resolve_code_action, doc: doc, action: action }, &token) or { return err }
		return r.action.clone()
	}
	reference := action_ref(&action.data) or { return action }
	d := plugin_providers(host, window, doc, .code_actions) or { return failure(.unavailable, 'the plugin that offered this action is gone') }
	pending := PluginCodeAction{ title: action.title.clone(), kind: action.kind, preferred: action.is_preferred, data: reference.data, file_action: reference.file }
	r := p.plugin(PluginRequest{ op: .resolve_code_action, document: d, plugin: reference.plugin.clone(), action: pending, invocation: Invocation{ client: window.clone() } }, &token) or { return err }
	roots := plugin_edit_roots(&p)
	return plugin_code_action_in(&reference.plugin, &roots, PluginCodeAction{ title: r.action.title.clone(), kind: r.action.kind, preferred: r.action.preferred, edits: r.action.edits.clone(), operations: r.action.operations.clone(), open: r.action.open, file_action: r.action.file_action })
}

pub fn lsp_code_actions(host &Host, window &string, doc u64, range Range, only []string) ![]CodeAction {
	p := host.project(window) or { return err }
	version := p.version(doc) or { return err }
	target := position_document(host, window, doc, Pos(range.start)) or { return err }
	token := new_cancellation_token()
	mapped := p.server(ServerRequest{ op: .injected_request_range, doc: target, range: range }, &token) or { return err }
	request_range := mapped.range or { range }
	result := query(&p, ServerRequest{ op: .code_actions, doc: target, range: request_range, only: only.clone() }, &token)
	mut ruff_result := ServerOutcome{}
	actions := with_ruff_organize_imports(host, window, doc, &only, &result, &token) or {
		ruff_result = ServerOutcome{ error_value: error_record(err) }
		[]CodeAction{}
	}
	if ruff_result.error_value == none {
		ruff_result = ServerOutcome{ reply: ServerReply{ actions: actions } }
	}
	mut plugin_actions := []CodeAction{}
	if d := plugin_providers(host, window, doc, .code_actions) {
		r := plugin_call(&p, PluginRequest{ op: .code_actions, document: d, range: request_range }, &token)
		roots := plugin_edit_roots(&p)
		for a in r.actions {
			action := plugin_code_action_in(&a.plugin, &roots, a.action.clone())
			kind := action.kind or { ''.to_owned() }
			if only.len == 0 || only.any(kind == it || kind.starts_with(it + '.')) {
				plugin_actions << action
			}
		}
	}
	if plugin_actions.len == 0 {
		r := ruff_result.value() or { return err }
		return prepare_actions(&p, doc, version, r.actions.clone()) or { return err }
	}
	r := provider_server(&ruff_result) or { return err }
	mut merged := r.actions.clone()
	merged << plugin_actions.clone()
	return prepare_actions(&p, doc, version, merged) or { return err }
}

pub fn lsp_code_action_query(host &Host, window &string, request u64, doc u64, range Range, only []string) !CodeActionQuery {
	p := host.project(window) or { return err }
	version := p.version(doc) or { return err }
	target, token := begin_position_request(host, window, request, doc, Pos(range.start)) or { return err }
	defer { host.end_request(request) }
	mapped := p.server(ServerRequest{ op: .injected_request_range, doc: target, range: range }, &token) or { return err }
	server := query(&p, ServerRequest{ op: .code_action_query, doc: target, range: mapped.range or { range }, only: only.clone() }, &token)
	action_result := ServerOutcome{ reply: ServerReply{ actions: server.reply.query.actions.clone() }, error_value: server.error_value }
	actions := with_ruff_organize_imports(host, window, doc, &only, &action_result, &token) or { return err }
	prepared := prepare_actions(&p, doc, version, actions) or { return err }
	return CodeActionQuery{ actions: prepared, advertised_kinds: server.reply.query.advertised_kinds }
}

pub fn lsp_resolve_code_action(host &Host, window &string, doc u64, action CodeAction) !CodeAction {
	if action.edit != none { return action }
	p := host.project(window) or { return err }
	version := p.version(doc) or { return err }
	resolved := resolve_action(host, window, doc, action) or { return err }
	prepared := prepare_actions(&p, doc, version, [resolved]) or { return err }
	return prepared[0].clone()
}

fn plugin_action_open(action &CodeAction) ?PluginActionRef {
	if action.server != plugin_server { return none }
	reference := action_ref(&action.data) or { return none }
	if reference.open == none { return none }
	return reference
}

fn open_plugin_action_target(project &Project, action &CodeAction) {
	reference := plugin_action_open(action) or { return }
	if !project.cell.get().services.has_plugin_host() { return }
	token := new_cancellation_token()
	project.plugin(PluginRequest{ op: .open_file, plugin: reference.plugin.clone(), argument: reference.open }, &token) or {
		message := err.msg()
		project.cell.get().services.warn(&message)
	}
}

fn is_client_follow_up(project &Project, doc u64, server ?u64, command &Command) !bool {
	token := new_cancellation_token()
	result := project.server(ServerRequest{ op: .provides_command, doc: doc, server: server, command: command.clone() }, &token) or { return err }
	return !result.flag
}

pub fn lsp_apply_code_action(host &Host, window &string, doc u64, action CodeAction) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	resolved := if action.edit == none && (action.command == none || action.data !is json2.Null) {
		version := p.version(doc) or { return err }
		result := resolve_action(host, window, doc, action) or { return err }
		prepared := prepare_actions(&p, doc, version, [result]) or { return err }
		prepared[0].clone()
	} else {
		action
	}
	if reason := resolved.disabled_reason { return failure(.invalid_input, reason.clone()) }
	if edit := resolved.edit {
		p.document(DocumentRequest{ op: .apply_edit, edit: edit.clone() }, &token) or { return err }
	}
	open_plugin_action_target(&p, &resolved)
	if command := resolved.command {
		if run_plugin_server_command(host, window, doc, none, &command) or { return err } { return }
		if resolved.edit != none && is_client_follow_up(&p, doc, none, &command) or { return err } {
			return
		}
		p.server(ServerRequest{ op: .execute_command, doc: doc, command: command.clone() }, &token) or { return err }
	}
}

fn deduplicate_workspace(mut edit WorkspaceEdit) {
	mut files := []FileEdit{}
	mut batch := map[string]int{}
	mut aliases := true
	for file in edit.files {
		if file.kind != .edit {
			files << file.clone()
			batch = map[string]int{}
			aliases = false
			continue
		}
		path := if aliases && os.exists(file.path) {
			os.real_path(file.path)
		} else {
			file.path.clone()
		}
		if path !in batch {
			batch[path] = files.len
			copy := file.clone()
			files << FileEdit{ ...copy, path: path.clone(), edits: []TextEdit{} }
		}
		index := batch[path]
		if files[index].version != none && file.version != none && files[index].version != file.version {
			copy := file.clone()
			files << FileEdit{ ...copy, path: path.clone() }
			continue
		}
		if files[index].version == none { files[index].version = file.version }
		prior := files[index].edits.clone()
		for e in file.edits { if !prior.any(it == e) { files[index].edits << e.clone() } }
	}
	edit.files = files
}

pub fn merge_indexed_rename(mut renamed Renamed, symbol &IndexedSymbol, new_name &string, project &Project) {
	renamed.preview = true
	server := renamed.edit.files.clone()
	mut additions := [][]FileEdit{len: server.len + 1}
	for file in symbol.files {
		mut path := simplify_path(&file.path)
		mut at := server.len
		for index, operation in server {
			if operation.kind == .edit && simplify_path(&operation.path) == path {
				at = index
				break
			}
			if operation.kind == .rename {
				from := simplify_path(&operation.from)
				if contains_path(&from, &path) {
					suffix := path[from.len..].trim_left('/\\')
					path = os.join_path(simplify_path(&operation.to), suffix)
				}
			}
		}
		mut covered := []TextEdit{}
		for operation in server[at..] {
			if operation.kind != .edit { break }
			if simplify_path(&operation.path) == path { covered << operation.edits.clone() }
		}
		mut edits := []TextEdit{}
		for range in file.ranges {
			if !covered.any(it.range == range || (pos_lt(it.range.start, range.end) && pos_lt(range.start, it.range.end))) {
				edits << TextEdit{ range: range, new_text: new_name.clone() }
			}
		}
		if edits.len == 0 { continue }
		version := if snap := project.by_path(&file.path) {
			if snap.version <= u32(2147483647) { ?i32(i32(snap.version)) } else { ?i32(none) }
		} else {
			?i32(none)
		}
		additions[at] << FileEdit{ kind: .edit, path: path, version: version, edits: edits }
	}
	renamed.edit.files = []FileEdit{}
	for index, operation in server {
		renamed.edit.files << operation.clone()
		renamed.edit.files << additions[index].clone()
	}
	renamed.edit.files << additions[server.len].clone()
	deduplicate_workspace(mut renamed.edit)
}
