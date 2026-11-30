module hostlsp

import os

pub fn lsp_prepare_rename(h &Host, window string, doc u64, pos Pos) !Maybe[Range] {
	h.require_trust(window.clone()) or { return err }
	found := indexed_symbol(h, window.clone(), doc, pos) or { return err }
	if symbol := found.value {
		cancel := new_cancellation_token()
		refusal := indexed_code_identifier(h, window.clone(), doc, symbol.range, &cancel) or { return err }
		if reason := refusal.value {
			server := h.simple_answer(.prepare_rename, Call{ window: window.clone(), doc: doc, pos: pos })
			if e := server.failure {
				incomplete := indexed_lsp_error(e) or { return err }
				if incomplete.value == none { return reason }
			}
		}
		validate_indexed_symbol(h, window.clone(), &symbol, &cancel) or { return err }
		return Maybe[Range]{ value: symbol.range }
	}
	r := h.query(.prepare_rename, Call{ window: window, doc: doc, pos: pos }) or { return err }
	return Maybe[Range]{ value: r.range }
}

fn deduplicate_edit(edit &WorkspaceEdit) WorkspaceEdit {
	mut files := []FileEdit{}
	mut batch := map[string]int{}
	mut resolve_aliases := true
	for operation in edit.files {
		if operation.kind != .edit {
			batch.clear()
			resolve_aliases = false
			files << operation.clone()
			continue
		}
		// The imported WorkspaceEdit::deduplicate resolves aliases only before
		// resource operations. Later paths describe a filesystem state yet to exist.
		path := if resolve_aliases && os.exists(operation.path) {
			os.real_path(operation.path.clone())
		} else {
			operation.path.clone()
		}
		mut index := batch[path] or { -1 }
		if index < 0 {
			index = files.len
			batch[path] = index
			files << FileEdit{ path: path.clone(), version: operation.version }
		}
		mut combined := files[index].clone()
		if combined.version != none && operation.version != none && combined.version != operation.version {
			// Keep conflicting constraints so application can reject the whole edit.
			files << FileEdit{ path: path.clone(), edits: operation.edits.clone(), version: operation.version }
			continue
		}
		if combined.version == none { combined.version = operation.version }
		// Repeats in one entry are intentional ordered inserts. Only compare with
		// edits already merged from earlier entries, not this entry's additions.
		merged := combined.edits.len
		for text_edit in operation.edits {
			if text_edit !in combined.edits[..merged] { combined.edits << text_edit.clone() }
		}
		files[index] = combined.clone()
	}
	return WorkspaceEdit{ files: files, preconditions: edit.preconditions.clone() }
}

pub fn merge_indexed_rename(h &Host, window string, renamed Renamed, symbol &IndexedSymbol, new_name string) Renamed {
	server := renamed.edit.files.clone()
	mut additions := [][]FileEdit{len: server.len + 1}
	for file in symbol.files {
		mut path := simplified_path(file.path.clone())
		mut at := server.len
		for i, operation in server {
			if operation.kind == .edit && simplified_path(operation.path.clone()) == path {
				at = i
				break
			}
			if operation.kind == .rename {
				from := simplified_path(operation.from.clone())
				if within(from.clone(), path.clone()) {
					suffix := path[from.len..].trim_left('/\\')
					path = os.join_path(simplified_path(operation.to.clone()), suffix)
				}
			}
		}
		mut covered := []TextEdit{}
		for i := at; i < server.len; i++ {
			op := server[i].clone()
			if op.kind != .edit { break }
			if simplified_path(op.path.clone()) == path { covered << op.edits.clone() }
		}
		mut edits := []TextEdit{}
		for range in file.ranges {
			mut intersects := false
			for native in covered {
				if native.range == range || (pos_before(native.range.start, range.end) && pos_before(range.start, native.range.end)) {
					intersects = true
					break
				}
			}
			if !intersects { edits << TextEdit{ range: range, new_text: new_name.clone() } }
		}
		if edits.len == 0 { continue }
		mut version := ?i32(none)
		if id := h.cell.get().services.by_path(window.clone(), file.path.clone()) {
			if v := h.version(window.clone(), id) {
				if v <= u32(2147483647) { version = i32(v) }
			}
		}
		additions[at] << FileEdit{ path: path.clone(), version: version, edits: edits.clone() }
	}
	mut files := []FileEdit{}
	for i, op in server {
		files << op.clone()
		files << additions[i].clone()
	}
	files << additions[server.len].clone()
	dedup := deduplicate_edit(&WorkspaceEdit{ files: files, preconditions: renamed.edit.preconditions.clone() })
	return Renamed{ preview: true, edit: dedup, incomplete: renamed.incomplete }
}

pub fn lsp_rename(h &Host, window string, request u64, doc u64, pos Pos, new_name string) !Renamed {
	h.require_trust(window.clone()) or { return err }
	version := h.version(window.clone(), doc) or { return err }
	cancel := h.begin_request(request)
	defer { h.end_request(request) }
	found := indexed_symbol(h, window.clone(), doc, pos) or { return err }
	mut native_owned := false
	mut answer := Answer{}
	mut query_rename := true
	if symbol := found.clone().value {
		prepared := h.answer(.prepare_rename, &Call{ window: window.clone(), doc: doc, pos: pos }, &cancel)
		if e := prepared.failure {
			answer = Answer{ failure: e }
			query_rename = false
		} else if prepared.reply.range != ?Range(symbol.range) {
			query_rename = false
		} else {
			native_owned = true
		}
	}
	if query_rename {
		answer = h.answer(.rename, &Call{ window: window.clone(), doc: doc, pos: pos, name: new_name.clone() }, &cancel)
	}
	if cancel.is_cancelled() { return cancelled() }
	mut renamed := answer.reply.renamed.clone()
	if e := answer.failure {
		if found.value == none || native_owned { return e }
		incomplete := indexed_lsp_error(e) or { return err }
		if incomplete.value == none {
			if symbol := found.clone().value {
				refusal := indexed_code_identifier(h, window.clone(), doc, symbol.range, &cancel) or { return err }
				if reason := refusal.value { return reason }
			}
		}
		renamed = Renamed{ incomplete: incomplete.value }
	}
	if native_owned {
		mut has_edit := false
		for file in renamed.edit.files {
			if file.kind != .edit || file.edits.len > 0 { has_edit = true }
		}
		if !has_edit { return failure(.invalid, 'Native server declined rename') }
	}
	current := h.version(window.clone(), doc) or { return err }
	if current != version {
		return stale('document changed while computing rename; request it again')
	}
	if symbol := found.clone().value {
		renamed = merge_indexed_rename(h, window.clone(), renamed.clone(), &symbol, new_name)
	}
	renamed.edit = h.prepare_edit(window.clone(), renamed.edit.clone()) or { return err }
	if symbol := found.clone().value {
		validate_indexed_symbol(h, window, &symbol, &cancel) or { return err }
	}
	if cancel.is_cancelled() { return cancelled() }
	return renamed.clone()
}
