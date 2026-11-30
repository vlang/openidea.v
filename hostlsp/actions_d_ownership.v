module hostlsp

import x.json2

fn encode_action_ref(r &PluginActionRef) json2.Any {
	mut object := map[string]json2.Any{}
	object['plugin'] = json2.Any(r.plugin.clone())
	object['data'] = if s := r.data { json2.Any(s) } else { json2.Any(json2.Null{}) }
	object['open'] = if s := r.open { json2.Any(s) } else { json2.Any(json2.Null{}) }
	if r.file { object['file'] = json2.Any(true) }
	return json2.Any(object)
}

fn decode_action_ref(value json2.Any) ?PluginActionRef {
	if value !is map[string]json2.Any { return none }
	p := value['plugin'] or { return none }
	if p !is string { return none }
	mut data := ?string(none)
	mut open := ?string(none)
	mut file := false
	if d := value['data'] {
		if d is string {
			data = d.clone()
		} else if d !is json2.Null {
			return none
		}
	}
	if d := value['open'] {
		if d is string {
			open = d.clone()
		} else if d !is json2.Null {
			return none
		}
	}
	if f := value['file'] {
		if f is bool { file = f } else { return none }
	}
	return PluginActionRef{ plugin: p.clone(), data: data, open: open, file: file }
}

pub fn plugin_file_edits(roots []string, a &PluginCodeAction) !([]FileEdit, ?string) {
	mut files := []FileEdit{}
	mut created := []string{}
	for op in a.operations {
		match op.kind {
			.create {
				path := resolve_in_roots(roots.clone(), op.path.clone(), true) or { return err }
				files << FileEdit{ kind: .create, path: path.clone(), overwrite: op.overwrite }
				if op.text.len > 0 {
					files << FileEdit{ path: path.clone(), edits: [TextEdit{ new_text: op.text.clone() }] }
					created << path.clone()
				}
			}
			.rename {
				from := resolve_in_roots(roots.clone(), op.from.clone(), false) or { return err }
				to := resolve_in_roots(roots.clone(), op.to.clone(), false) or { return err }
				files << FileEdit{ kind: .rename, from: from, to: to }
			}
			.delete {
				path := resolve_in_roots(roots.clone(), op.path.clone(), false) or { return err }
				files << FileEdit{ kind: .delete, path: path }
			}
		}
	}
	for edit in a.edits {
		path := resolve_in_roots(roots.clone(), edit.path.clone(), true) or { return err }
		if path in created {
			return failure(.invalid, 'put the text of a created file in its `create`, not in an edit')
		}
		files << FileEdit{ path: path, edits: edit.edits.clone() }
	}
	mut open := ?string(none)
	if path := a.open { open = resolve_in_roots(roots.clone(), path, true) or { return err } }
	return files, open
}

pub fn plugin_code_action(plugin string, root string, action PluginCodeAction) CodeAction {
	return plugin_code_action_in(plugin, [root], action)
}

pub fn plugin_code_action_in(plugin string, roots []string, a PluginCodeAction) CodeAction {
	lazy := a.edits.len == 0 && a.operations.len == 0 && a.data != none
	mut disabled := ?string(none)
	files, open := plugin_file_edits(roots, &a) or {
		disabled = err.msg()
		[]FileEdit{}, ?string(none)
	}
	mut data := ?json2.Any(none)
	if lazy || open != none {
		ref := PluginActionRef{ plugin: plugin, data: if lazy { a.data } else { none }, open: open, file: a.file_action }
		data = encode_action_ref(&ref)
	}
	return CodeAction{
		title:           a.title.clone()
		kind:            a.kind
		is_preferred:    a.preferred
		disabled_reason: disabled
		edit:            if lazy {
			?WorkspaceEdit(none)
		} else {
			?WorkspaceEdit(WorkspaceEdit{ files: files })
		}
		data:            data
		server:          plugin_server
	}
}

pub fn organizes_imports(action &CodeAction) bool {
	kind := action.kind or { return false }
	return kind == organize_imports || kind.starts_with('source.organizeImports.')
}

pub fn ruff_organize_imports(h &Host, window string, doc u64, cancel &CancellationToken) !Maybe[CodeAction] {
	mut disabled := ?string(none)
	mut edit := ?WorkspaceEdit(none)
	r := h.run(.python_import_edits, &Call{ window: window, doc: doc }, cancel) or {
		e := as_error(err)
		if !e.missing_tool { return err }
		disabled = 'Install Ruff to optimize imports in Python files'
		Reply{}
	}
	if disabled == none {
		path := r.path or { return Maybe[CodeAction]{} }
		edit = WorkspaceEdit{ files: [FileEdit{ path: path, edits: r.edits.clone() }] }
	}
	return Maybe[CodeAction]{ value: CodeAction{ title: 'Optimize Imports (Ruff)', kind: ruff_organize_imports_kind, is_preferred: true, disabled_reason: disabled, edit: edit, server: plugin_server } }
}

pub fn with_ruff_organize_imports(h &Host, window string, doc u64, only []string, result &Answer, cancel &CancellationToken) ![]CodeAction {
	if cancel.is_cancelled() { return cancelled() }
	mut supplied := false
	if result.failure == none {
		for a in result.reply.actions {
			if organizes_imports(&a) {
				supplied = true
				break
			}
		}
	}
	if organize_imports !in only || supplied {
		r := result.unwrap() or { return err }
		return r.actions.clone()
	}
	if e := result.failure {
		if e.kind !in [.not_found, .unavailable] { return e }
	}
	fallback := ruff_organize_imports(h, window, doc, cancel) or { return err }
	if action := fallback.value {
		mut out := result.reply.actions.clone()
		out << action
		return out
	}
	r := result.unwrap() or { return err }
	return r.actions.clone()
}

pub fn prepare_actions(h &Host, window string, doc u64, version u32, actions []CodeAction) ![]CodeAction {
	current := h.version(window.clone(), doc) or { return err }
	if current != version {
		return stale('document changed while computing code actions; request them again')
	}
	mut out := []CodeAction{}
	for action in actions {
		mut a := action.clone()
		if edit := a.edit { a.edit = h.prepare_edit(window.clone(), edit) or { return err } }
		out << a
	}
	return out
}

pub fn lsp_code_actions(h &Host, window string, doc u64, range Range, only []string) ![]CodeAction {
	h.require_trust(window.clone()) or { return err }
	project := h.project(window.clone()) or { return err }
	version := h.version(window.clone(), doc) or { return err }
	target := position_document(h, window.clone(), doc, range.start) or { return err }
	converted := h.query(.injected_request_range, Call{ window: window.clone(), doc: target, range: range }) or { return err }
	request_range := converted.range or { range }
	server := h.simple_answer(.code_actions, Call{ window: window.clone(), doc: target, range: request_range, only: only.clone() })
	cancel := new_cancellation_token()
	mut result := Answer{}
	actions := with_ruff_organize_imports(h, window.clone(), doc, only.clone(), &server, &cancel) or {
		result = Answer{ failure: as_error(err) }
		[]CodeAction{}
	}
	if result.failure == none { result = Answer{ reply: Reply{ actions: actions } } }
	mut offered := []CodeAction{}
	if d := plugin_providers(h, window.clone(), doc, .code_actions) {
		p := h.optional_plugin(.code_actions, Call{ window: window.clone(), doc: doc, provider: d, range: request_range })
		for named in p.actions {
			a := plugin_code_action_in(named.plugin.clone(), plugin_edit_roots(&project), named.action.clone())
			mut keep := only.len == 0
			if kind := a.kind {
				for prefix in only {
					if kind == prefix || kind.starts_with(prefix + '.') { keep = true }
				}
			}
			if keep { offered << a }
		}
	}
	base := if offered.len == 0 {
		result.unwrap() or { return err }
	} else {
		provider_server(&result) or { return err }
	}
	mut merged := base.actions.clone()
	merged << offered.clone()
	return prepare_actions(h, window, doc, version, merged) or { return err }
}

pub fn resolve_action(h &Host, window string, doc u64, action CodeAction) !CodeAction {
	if action.server != plugin_server {
		r := h.query(.resolve_code_action, Call{ window: window, doc: doc, action: action }) or { return err }
		return r.action.clone()
	}
	data := action.data or { return action.clone() }
	ref := decode_action_ref(data) or { return action.clone() }
	d := plugin_providers(h, window.clone(), doc, .code_actions) or { return failure(.unavailable, 'the plugin that offered this action is gone') }
	pending := PluginCodeAction{ title: action.title.clone(), kind: action.kind, preferred: action.is_preferred, data: ref.data, file_action: ref.file }
	cancel := new_cancellation_token()
	r := h.required_plugin(.resolve_code_action, Call{ window: window.clone(), doc: doc, provider: d, plugin: ref.plugin.clone(), plugin_action: pending }, &cancel) or { return err }
	p := h.project(window.clone()) or { return err }
	resolved := PluginCodeAction{ ...r.action, data: none }
	return plugin_code_action_in(ref.plugin.clone(), plugin_edit_roots(&p), resolved)
}

pub fn lsp_code_action_query(h &Host, window string, request u64, doc u64, range Range, only []string) !CodeActionQuery {
	version := h.version(window.clone(), doc) or { return err }
	target, cancel := begin_position_request(h, window.clone(), request, doc, range.start) or { return err }
	defer { h.end_request(request) }
	converted := h.run(.injected_request_range, &Call{ window: window.clone(), doc: target, range: range }, &cancel) or { return err }
	answer := h.answer(.code_action_query, &Call{ window: window.clone(), doc: target, range: converted.range or { range }, only: only.clone() }, &cancel)
	result := Answer{ failure: answer.failure, reply: Reply{ actions: answer.reply.query.actions.clone() } }
	actions := with_ruff_organize_imports(h, window.clone(), doc, only, &result, &cancel) or { return err }
	prepared := prepare_actions(h, window, doc, version, actions) or { return err }
	return CodeActionQuery{ actions: prepared, advertised_kinds: answer.reply.query.advertised_kinds }
}

pub fn lsp_resolve_code_action(h &Host, window string, doc u64, action CodeAction) !CodeAction {
	h.require_trust(window.clone()) or { return err }
	if action.edit != none { return action }
	version := h.version(window.clone(), doc) or { return err }
	resolved := resolve_action(h, window.clone(), doc, action) or { return err }
	prepared := prepare_actions(h, window, doc, version, [resolved]) or { return err }
	return prepared[0].clone()
}

pub fn plugin_action_open(action &CodeAction) ?PluginActionRef {
	if action.server != plugin_server { return none }
	data := action.data or { return none }
	r := decode_action_ref(data) or { return none }
	if r.open == none { return none }
	return r
}

pub fn open_plugin_action_target(h &Host, action &CodeAction, window string) {
	if !h.cell.get().services.has_plugins() { return }
	r := plugin_action_open(action) or { return }
	path := r.open or { return }
	h.optional_plugin(.open_file, Call{ window: window, plugin: r.plugin.clone(), path: path })
}

pub fn is_client_follow_up(h &Host, window string, doc u64, server ?u64, command &Command) bool {
	r := h.query(.provides_command, Call{ window: window, doc: doc, server: server, command: command.clone() }) or { return true }
	return !r.boolean
}

pub fn lsp_apply_code_action(h &Host, window string, doc u64, offered CodeAction) ! {
	h.require_trust(window.clone()) or { return err }
	mut action := offered.clone()
	if action.edit == none && (action.command == none || action.data != none) {
		version := h.version(window.clone(), doc) or { return err }
		resolved := resolve_action(h, window.clone(), doc, action.clone()) or { return err }
		prepared := prepare_actions(h, window.clone(), doc, version, [resolved]) or { return err }
		action = prepared[0].clone()
	}
	if reason := action.disabled_reason { return failure(.invalid, reason) }
	if edit := action.edit {
		h.query(.apply_edit, Call{ window: window.clone(), edit: edit }) or { return err }
	}
	open_plugin_action_target(h, &action, window.clone())
	if command := action.command {
		if run_plugin_server_command(h, window.clone(), doc, none, &command) or { return err } {
			return
		}
		if !(action.edit != none && is_client_follow_up(h, window.clone(), doc, none, &command)) {
			h.query(.execute_command, Call{ window: window, doc: doc, command: command }) or { return err }
		}
	}
}
