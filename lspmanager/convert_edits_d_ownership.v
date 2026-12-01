module lspmanager

import os
import x.json2

fn valid_command(value &json2.Any) bool {
	return j_text(value, 'title') != none && j_text(value, 'command') != none
}

fn command(value &json2.Any) json2.Any {
	return obj({
		'title':     json2.Any(txt(value, 'title'))
		'command':   json2.Any(txt(value, 'command'))
		'arguments': arr(array_field(value, 'arguments'))
	})
}

fn lsp_command(value &json2.Any) json2.Any {
	mut out := {
		'title':   json2.Any(txt(value, 'title'))
		'command': json2.Any(txt(value, 'command'))
	}
	args := array_field(value, 'arguments')
	if args.len > 0 { j_insert(mut out, 'arguments', arr(args.clone())) }
	return obj(out)
}

fn diagnostic(mut c Conv, path &string, value &json2.Any, server_name &string) json2.Any {
	severity := match numeric_field(value, 'severity') {
		2 { 'warning' }
		3 { 'info' }
		4 { 'hint' }
		else { 'error' }
	}
	raw_code := field(value, 'code')
	code := if raw_code is string {
		json2.Any(raw_code.clone())
	} else if j_number(&raw_code) != none {
		json2.Any(integer(&raw_code).str())
	} else {
		j_null()
	}
	return obj({
		'range':       c.range_field(path, value, 'range')
		'severity':    json2.Any(severity)
		'message':     json2.Any(txt(value, 'message'))
		'source':      json2.Any(j_text(value, 'source') or { server_name.clone() })
		'code':        code
		'unnecessary': json2.Any(has_numeric_tag(value, 1))
		'deprecated':  json2.Any(has_numeric_tag(value, 2))
		'server':      json2.Any(server_name.clone())
	})
}

fn code_action(mut c Conv, path &string, raw &json2.Any, server u64, server_name &string) json2.Any {
	mut converted := []json2.Any{}
	mut original := j_null()
	mut edit := j_null()
	mut cmd := j_null()
	mut reason := j_null()
	mut preferred := false
	mut kind := j_null()
	mut data := j_null()
	if valid_command(raw) {
		cmd = command(raw)
	} else {
		diagnostics := field(raw, 'diagnostics')
		if diagnostics is []json2.Any {
			original = json2.Any(diagnostics.str())
			for d in diagnostics {
				converted << diagnostic(mut c, path, &d, server_name)
			}
		}
		if j_has(raw, 'edit') {
			wire_edit := field(raw, 'edit')
			edit = workspace_edit(mut c, &wire_edit)
		}
		if j_has(raw, 'command') {
			wire_cmd := field(raw, 'command')
			cmd = command(&wire_cmd)
		}
		disabled := field(raw, 'disabled')
		reason = field(&disabled, 'reason')
		preferred = j_flag(raw, 'isPreferred')
		kind = field(raw, 'kind')
		data = field(raw, 'data')
	}
	return obj({
		'title':               json2.Any(txt(raw, 'title'))
		'diagnostics':         arr(converted)
		'originalDiagnostics': original
		'kind':                kind
		'isPreferred':         json2.Any(preferred)
		'disabledReason':      reason
		'edit':                edit
		'command':             cmd
		'data':                data
		'server':              json2.Any(server)
	})
}

fn lsp_code_action(action &json2.Any) json2.Any {
	mut out := {
		'title': json2.Any(txt(action, 'title'))
	}
	copy_fields(mut out, action, &['kind', 'data'])
	if original := j_text(action, 'originalDiagnostics') {
		diagnostics := json2.decode[json2.Any](original) or { j_null() }
		if diagnostics is []json2.Any { j_insert(mut out, 'diagnostics', arr(diagnostics.clone())) }
	}
	if j_has(action, 'command') {
		cmd := field(action, 'command')
		j_insert(mut out, 'command', lsp_command(&cmd))
	}
	if j_flag(action, 'isPreferred') { j_insert(mut out, 'isPreferred', json2.Any(true)) }
	if reason := j_text(action, 'disabledReason') {
		j_insert(mut out, 'disabled', obj({
			'reason': json2.Any(reason)
		}))
	}
	return obj(out)
}

fn merge_code_action(mut c Conv, original &json2.Any, resolved &json2.Any) json2.Any {
	mut out := j_object(original)
	if j_has(resolved, 'edit') {
		edit := field(resolved, 'edit')
		j_insert(mut out, 'edit', workspace_edit(mut c, &edit))
	}
	if j_has(resolved, 'command') {
		cmd := field(resolved, 'command')
		j_insert(mut out, 'command', command(&cmd))
	}
	if j_has(resolved, 'data') { j_insert(mut out, 'data', field(resolved, 'data')) }
	if j_has(resolved, 'disabled') {
		disabled := field(resolved, 'disabled')
		j_insert(mut out, 'disabledReason', field(&disabled, 'reason'))
	}
	return obj(out)
}

fn workspace_edit(mut c Conv, value &json2.Any) json2.Any {
	mut files := []json2.Any{}
	operations := field(value, 'documentChanges')
	if operations is []json2.Any {
		for op in operations {
			if change := workspace_operation(mut c, &op) {
				files << change
			}
		}
	} else {
		raw := field(value, 'changes')
		changes := j_object(&raw)
		mut uris := changes.keys()
		uris.sort()
		for uri in uris {
			path := uri_path(&uri) or { continue }
			wire_edits := changes[uri] or { continue }
			files << file_text_edits(&path, c.text_edits(&path, &wire_edits), j_null())
		}
	}
	mut edit := obj({
		'files':         arr(files)
		'preconditions': arr([]json2.Any{})
	})
	c.map_edit(mut edit)
	return deduplicate_workspace_edit(&edit)
}

fn workspace_operation(mut c Conv, value &json2.Any) ?json2.Any {
	options := field(value, 'options')
	overwrite := j_flag(&options, 'overwrite')
	ignore_exists := j_flag(&options, 'ignoreIfExists') && !overwrite
	kind := txt(value, 'kind')
	match kind {
		'create' {
			return workspace_create(value, overwrite, ignore_exists)
		}
		'rename' {
			return workspace_rename(value, overwrite, ignore_exists)
		}
		'delete' {
			return workspace_delete(value, &options)
		}
		else {
			return workspace_document_edit(mut c, value)
		}
	}
}

fn workspace_create(value &json2.Any, overwrite bool, ignore_exists bool) ?json2.Any {
	uri := txt(value, 'uri')
	path := uri_path(&uri) or { return none }
	if ignore_exists && os.exists(path) {
		return none
	}
	return obj({
		'kind':      json2.Any('create')
		'path':      json2.Any(path)
		'overwrite': json2.Any(overwrite)
	})
}

fn workspace_rename(value &json2.Any, overwrite bool, ignore_exists bool) ?json2.Any {
	old_uri := txt(value, 'oldUri')
	new_uri := txt(value, 'newUri')
	from := uri_path(&old_uri) or { return none }
	to := uri_path(&new_uri) or { return none }
	if ignore_exists && os.exists(to) {
		return none
	}
	return obj({
		'kind':      json2.Any('rename')
		'from':      json2.Any(from)
		'to':        json2.Any(to)
		'overwrite': json2.Any(overwrite)
	})
}

fn workspace_delete(value &json2.Any, options &json2.Any) ?json2.Any {
	uri := txt(value, 'uri')
	path := uri_path(&uri) or { return none }
	if j_flag(options, 'ignoreIfNotExists') && !os.exists(path) {
		return none
	}
	return obj({
		'kind':      json2.Any('delete')
		'path':      json2.Any(path)
		'recursive': json2.Any(j_flag(options, 'recursive'))
	})
}

fn workspace_document_edit(mut c Conv, value &json2.Any) ?json2.Any {
	doc := field(value, 'textDocument')
	uri := txt(&doc, 'uri')
	path := uri_path(&uri) or { return none }
	edits := field(value, 'edits')
	return file_text_edits(&path, c.text_edits(&path, &edits), field(&doc, 'version'))
}

fn file_text_edits(path &string, edits []json2.Any, version json2.Any) json2.Any {
	return obj({
		'kind':    json2.Any('edit')
		'path':    json2.Any(path.clone())
		'edits':   arr(edits)
		'version': version
	})
}

fn version_conflict(old &json2.Any, new &json2.Any) bool {
	return *old !is json2.Null && *new !is json2.Null && !equal_version(old, new)
}

fn equal_version(old &json2.Any, new &json2.Any) bool {
	a := j_number(old) or { return json_equal(old, new) }
	b := j_number(new) or { return false }
	return a == b
}

fn merged_version(a &json2.Any, b &json2.Any) json2.Any {
	if *a is json2.Null { return j_clone(b) }
	return j_clone(a)
}

fn deduplicate_workspace_edit(edit &json2.Any) json2.Any {
	raw := field(edit, 'files')
	mut files := []json2.Any{}
	mut batch := map[string]int{}
	mut resolve_aliases := true
	for file in j_array(&raw) {
		if txt(&file, 'kind') != 'edit' {
			batch.clear()
			resolve_aliases = false
			files << j_clone(&file)
			continue
		}
		original_path := txt(&file, 'path')
		path := if resolve_aliases {
			canonical(original_path.clone())
		} else {
			original_path.clone()
		}
		version := field(&file, 'version')
		edits := array_field(&file, 'edits')
		index := batch[path] or { -1 }
		if index >= 0 {
			current := edit_item(&files, index)
			old := field(&current, 'version')
			if version_conflict(&old, &version) {
				files << file_text_edits(&path, edits.clone(), j_clone(&version))
				continue
			}
			mut own := array_field(&current, 'edits')
			previous := own.len
			for item in edits {
				if !own[..previous].any(json_equal(&it, &item)) {
					own << j_clone(&item)
				}
			}
			files[index] = file_text_edits(&path, own.clone(), merged_version(&old, &version))
		} else {
			batch[path] = files.len
			files << file_text_edits(&path, edits.clone(), j_clone(&version))
		}
	}
	mut out := j_object(edit)
	j_insert(mut out, 'files', arr(files))
	return obj(out)
}

fn merge_workspace_edit(first &json2.Any, extra &json2.Any) json2.Any {
	mut files := array_field(first, 'files')
	mut preconditions := array_field(first, 'preconditions')
	for guard in array_field(extra, 'preconditions') {
		preconditions << j_clone(&guard)
	}
	for file in array_field(extra, 'files') {
		if txt(&file, 'kind') != 'edit' {
			if !files.any(json_equal(&it, &file)) { files << j_clone(&file) }
			continue
		}
		path := txt(&file, 'path')
		mut target := -1
		for i, own in files {
			if txt(&own, 'kind') == 'edit' && txt(&own, 'path') == path {
				target = i
				break
			}
		}
		if target < 0 {
			files << j_clone(&file)
			continue
		}
		current := edit_item(&files, target)
		a := field(&current, 'version')
		b := field(&file, 'version')
		if version_conflict(&a, &b) {
			files << j_clone(&file)
			continue
		}
		mut own := array_field(&current, 'edits')
		mut added := []json2.Any{}
		for edit in array_field(&file, 'edits') {
			range := range_in(&edit, 'range')
			if !own.any(overlap_edit(range_in(&it, 'range'), range)) { added << j_clone(&edit) }
		}
		if added.len > 0 {
			for edit in added {
				own << j_clone(&edit)
			}
			own = stable_text_edit_order(&own)
		}
		files[target] = file_text_edits(&path, own.clone(), merged_version(&a, &b))
	}
	mut out := j_object(first)
	j_insert(mut out, 'files', arr(files))
	j_insert(mut out, 'preconditions', arr(preconditions))
	return obj(out)
}

fn strict_pos_before(a Pos, b Pos) bool {
	return a.line < b.line || (a.line == b.line && a.col < b.col)
}

fn overlap_edit(a Range, b Range) bool {
	return a == b || (strict_pos_before(a.start, b.end) && strict_pos_before(b.start, a.end))
}

struct OrderedTextEdit {
	item  json2.Any
	start Pos
	order int
}

fn stable_text_edit_order(values &[]json2.Any) []json2.Any {
	mut ordered := []OrderedTextEdit{cap: values.len}
	for i, value in *values {
		ordered << OrderedTextEdit{ item: j_clone(&value), start: range_in(&value, 'range').start, order: i }
	}
	ordered.sort_with_compare(fn (a &OrderedTextEdit, b &OrderedTextEdit) int {
		return if a.start == b.start {
			a.order - b.order
		} else if strict_pos_before(a.start, b.start) {
			-1
		} else {
			1
		}
	})
	return ordered.map(j_clone(&it.item))
}

fn edit_item(files &[]json2.Any, index int) json2.Any {
	item := (*files)[index]
	return j_clone(&item)
}
