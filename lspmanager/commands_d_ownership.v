module lspmanager

import x.json2

fn (m &LspManager) command_target(doc u64, server u64, name string) !Target {
	snap := m.snapshot(doc) or { return err }
	for target in m.ready_targets(snap.servers.clone(), '') {
		if target.server.id == server && name in target.server.caps.commands {
			return target.clone()
		}
	}
	return failure(.unavailable, 'no language server provides command `${name}`')
}

pub fn (m &LspManager) provides_command(doc u64, server ?u64, name string) bool {
	if name == 'openidea.injected.executeCommand' {
		result := m.external('injections::provides_injected_command', obj({
			'doc':  json2.Any(doc)
			'name': json2.Any(name.clone())
		})) or { return false }
		return j_bool(&result) or { false }
	}
	ids := if snap := m.snapshot(doc) { snap.servers.clone() } else { m.all_servers().map(it.id) }
	for t in m.ready_targets(ids, '') {
		if (server == none || server == ?u64(t.server.id)) && name in t.server.caps.commands {
			return true
		}
	}
	return false
}

fn (m &LspManager) injected_command(doc u64, command json2.Any) !(u64, json2.Any, ?u64) {
	if txt(&command, 'command') != 'openidea.injected.executeCommand' { return doc, command, none }
	result := m.external('injections::injected_command', obj({
		'doc':     json2.Any(doc)
		'command': command
	})) or { return err }
	doc_value := field(&result, 'doc')
	server_value := field(&result, 'server')
	actual := j_u64(&doc_value) or { doc }
	return actual, field(&result, 'command'), j_u64(&server_value)
}

pub fn (m &LspManager) execute_command(doc u64, command json2.Any) ! {
	if txt(&command, 'command') == 'openidea.injected.executeCommand' {
		m.external('injections::refresh_injections', json2.Any(doc)) or { return err }
	}
	actual, cmd, pinned := m.injected_command(doc, command) or { return err }
	ids := if snap := m.snapshot(actual) {
		snap.servers.clone()
	} else {
		m.all_servers().map(it.id)
	}
	name := txt(&cmd, 'command')
	token := new_cancellation_token()
	for t in m.ready_targets(ids, '') {
		if pinned != none && pinned != ?u64(t.server.id) { continue }
		if name !in t.server.caps.commands { continue }
		m.call(&t, 'workspace/executeCommand', obj({
			'command':   json2.Any(name.clone())
			'arguments': field(&cmd, 'arguments')
		}), &token, long_timeout) or { return err }
		return
	}
	return failure(.unavailable, 'no language server provides command `${name}`')
}

pub fn (m &LspManager) file_references(doc u64, cancel &CancellationToken) ![]Location {
	snap := m.snapshot(doc) or { return err }
	for t in m.ready_targets(snap.servers.clone(), '') {
		if !t.server.config.tsserver_project || 'typescript.tsserverRequest' !in t.server.caps.commands {
			continue
		}
		result := m.call(&t, 'workspace/executeCommand', obj({
			'command':   json2.Any('typescript.tsserverRequest')
			'arguments': arr([json2.Any('fileReferences'), obj({
				'file': json2.Any(snap.path.clone())
			})])
		}), cancel, long_timeout) or { return err }
		converted := m.external('ts_file_moves::file_references', result) or { return err }
		return m.locations(&t, &converted)
	}
	return failure(.unavailable, 'No language server finds file references')
}

pub fn (m &LspManager) resolve_command(doc u64, server u64, command json2.Any, answers []json2.Any, cancel &CancellationToken) !json2.Any {
	actual, cmd, pinned := m.injected_command(doc, command) or { return err }
	if pinned != none && pinned != ?u64(server) { return cancelled() }
	name := txt(&cmd, 'command')
	if !m.provides_command(actual, server, name.clone()) { return j_null() }
	t := m.command_target(actual, server, name.clone()) or { return err }
	kinds := j_ptr(&t.server.caps.raw, '/experimental/interactiveResolveProvider/kinds') or { j_null() }
	if t.server.name != 'gopls' || 'command' !in json_strings(&kinds) { return j_null() }
	result := m.call(&t, 'command/resolve', obj({
		'command':     json2.Any(name.clone())
		'arguments':   field(&cmd, 'arguments')
		'formAnswers': arr(answers)
	}), cancel, long_timeout) or { return err }
	fields := field(&result, 'formFields')
	for f in j_array(&fields) {
		kind := j_ptr(&f, '/type/kind') or { j_null() }
		if j_string(&kind) != ?string('string') {
			return failure(.unavailable, 'unsupported command input type')
		}
	}
	resolved_name := j_text(&result, 'command') or { return failure(.internal, 'command form omitted command') }
	resolved_arguments := field(&result, 'arguments')
	form_answers := field(&result, 'formAnswers')
	return obj({
		'command':     obj({
			'title':     field(&cmd, 'title')
			'command':   json2.Any(resolved_name)
			'arguments': arr(j_array(&resolved_arguments))
		})
		'formFields':  arr(j_array(&fields))
		'formAnswers': arr(j_array(&form_answers))
	})
}

pub fn (m &LspManager) execute_action_command(doc u64, server u64, command json2.Any, answers []json2.Any, cancel &CancellationToken) ![]string {
	if txt(&command, 'command') == 'openidea.injected.executeCommand' {
		m.external('injections::refresh_injections', json2.Any(doc)) or { return err }
	}
	actual, cmd, pinned := m.injected_command(doc, command) or { return err }
	if pinned != none && pinned != ?u64(server) { return cancelled() }
	name := txt(&cmd, 'command')
	t := m.command_target(actual, server, name.clone()) or { return err }
	open_created := t.server.name == 'gopls' && name == 'gopls.add_test'
	mut state := <-m.cell.get().state
	before := state.applied_edits.len
	m.cell.get().state <- state
	mut params := obj({
		'command':   json2.Any(name.clone())
		'arguments': field(&cmd, 'arguments')
	})
	if answers.len > 0 { j_put(mut params, 'formAnswers', arr(answers)) }
	m.call(&t, 'workspace/executeCommand', params, cancel, long_timeout) or { return err }
	mut after := <-m.cell.get().state
	edits := after.applied_edits.clone()
	m.cell.get().state <- after
	mut created := []string{}
	if open_created {
		for index, edit in edits {
			if index < before || edit.server != server { continue }
			files := field(&edit.edit, 'files')
			for file in j_array(&files) {
				if txt(&file, 'kind') == 'create' {
					path := txt(&file, 'path')
					if path != '' { created << path }
				}
			}
		}
	}
	return created
}

fn no_hierarchy_target() IError {
	return failure(.not_found, 'No symbol to show the hierarchy of at the caret')
}

pub fn (m &LspManager) prepare_type_hierarchy(doc u64, pos Pos) !json2.Any {
	snap, targets := m.doc_targets(doc, 'type hierarchy', 'typeHierarchyProvider') or { return err }
	t := targets[0].clone()
	token := new_cancellation_token()
	result := m.call(&t, 'textDocument/prepareTypeHierarchy', snap.pos_params(&t, pos), &token, default_timeout) or { return err }
	for item in j_array(&result) {
		converted := m.convert('type_item', &snap, &t, j_clone(&item)) or { continue }
		if converted !is json2.Null { return converted }
	}
	return j_null()
}

pub fn (m &LspManager) type_hierarchy(doc u64, pos Pos, direction HierarchyDirection) ![]json2.Any {
	snap, targets := m.doc_targets(doc, 'type hierarchy', 'typeHierarchyProvider') or { return err }
	t := targets[0].clone()
	token := new_cancellation_token()
	prepared := m.call(&t, 'textDocument/prepareTypeHierarchy', snap.pos_params(&t, pos), &token, default_timeout) or { return err }
	items := j_array(&prepared)
	if items.len == 0 { return no_hierarchy_target() }
	method := if direction == .incoming {
		'typeHierarchy/supertypes'
	} else {
		'typeHierarchy/subtypes'
	}
	mut out := []json2.Any{}
	for item in items {
		related := m.call(&t, method.clone(), obj({
			'item': j_clone(&item)
		}), &token, long_timeout) or { return err }
		for value in j_array(&related) {
			converted := m.convert('type_item', &snap, &t, j_clone(&value)) or { continue }
			if converted !is json2.Null {
				m.note_item(t.server.id, &converted)
				out << converted
			}
		}
	}
	return out
}

fn (m &LspManager) hierarchy_query(snap &DocSnap, t &Target, items &[]json2.Any, direction HierarchyDirection, cancel &CancellationToken) ![]json2.Any {
	mut out := []json2.Any{}
	method := if direction == .incoming {
		'callHierarchy/incomingCalls'
	} else {
		'callHierarchy/outgoingCalls'
	}
	for item in items {
		result := m.call(t, method.clone(), obj({
			'item': j_clone(item)
		}), cancel, long_timeout) or { return err }
		for call in j_array(&result) {
			node := if direction == .incoming { field(&call, 'from') } else { field(&call, 'to') }
			value := m.convert('call_item', snap, t, obj({
				'item':      node
				'ranges':    field(&call, 'fromRanges')
				'source':    j_clone(item)
				'direction': json2.Any(direction.str())
			})) or { continue }
			if value !is json2.Null { out << value }
		}
	}
	return out
}

pub fn (m &LspManager) call_hierarchy(doc u64, pos Pos, direction HierarchyDirection, cancel &CancellationToken) !CallHierarchy {
	snap, targets := m.doc_targets(doc, 'call hierarchy', 'callHierarchyProvider') or { return err }
	t := targets[0].clone()
	prepared := m.call(&t, 'textDocument/prepareCallHierarchy', snap.pos_params(&t, pos), cancel, default_timeout) or { return err }
	items := j_array(&prepared)
	if items.len == 0 { return no_hierarchy_target() }
	first := items[0]
	root := m.convert('call_item', &snap, &t, obj({
		'item':   j_clone(&first)
		'ranges': arr([]json2.Any{})
	})) or { j_null() }
	mut out := m.hierarchy_query(&snap, &t, &items, direction, cancel) or { return err }
	mut incomplete := ?string(none)
	if direction == .incoming {
		scope := m.external('scope::open_candidates', obj({
			'path':     json2.Any(snap.path.clone())
			'position': pos_json(pos)
			'server':   json2.Any(t.server.id)
			'found':    arr(out.clone())
		})) or { obj({
			'incomplete': json2.Any(err.msg())
		}) }
		defer { m.side_effect('scope::close_transient', j_clone(&scope)) }
		incomplete = j_text(&scope, 'incomplete')
		if j_flag(&scope, 'queryAgain') {
			out = m.hierarchy_query(&snap, &t, &items, direction, cancel) or { return err }
		}
		more := m.external('go_scope::go_mentions_beyond_search', obj({
			'path':     json2.Any(snap.path.clone())
			'position': pos_json(pos)
			'callers':  json2.Any(true)
		})) or { j_null() }
		callers := field(&more, 'callers')
		for caller in j_array(&callers) {
			mut merged := false
			for index, item in out {
				a := field(&item, 'range')
				b := field(&caller, 'range')
				if txt(&item, 'path') == txt(&caller, 'path') && a == b {
					mut next := j_clone(&item)
					old_ranges := field(&item, 'fromRanges')
					new_ranges := field(&caller, 'fromRanges')
					mut ranges := j_array(&old_ranges)
					ranges << j_array(&new_ranges)
					j_put(mut next, 'fromRanges', arr(ranges))
					out[index] = next
					merged = true
					break
				}
			}
			if !merged { out << j_clone(&caller) }
		}
	}
	if cancel.is_cancelled() { return cancelled() }
	m.note_item(t.server.id, &root)
	for item in out { m.note_item(t.server.id, &item) }
	return CallHierarchy{ root: if root is json2.Null { none } else { ?json2.Any(root) }, items: out, incomplete: incomplete }
}
