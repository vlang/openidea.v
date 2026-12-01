module lspmanager

import strings
import x.json2

fn apply_item_defaults(mut item json2.Any, defaults &json2.Any) {
	if !j_is_object(defaults) || !j_is_object(&item) {
		return
	}
	mut out := j_object(&item)
	for key in ['commitCharacters', 'insertTextFormat', 'insertTextMode', 'data'] {
		if key !in out {
			if value := j_get(defaults, key.clone()) { j_insert(mut out, key.clone(), value) }
		}
	}
	if 'textEdit' !in out {
		if range := j_get(defaults, 'editRange') {
			text := j_get(&item, 'textEditText') or { j_get(&item, 'insertText') or { field(&item, 'label') } }
			edit := if insert := j_get(&range, 'insert') {
				obj({
					'newText': text
					'insert':  insert
					'replace': field(&range, 'replace')
				})
			} else {
				obj({
					'newText': text
					'range':   j_clone(&range)
				})
			}
			j_insert(mut out, 'textEdit', edit)
		}
	}
	item = obj(out)
}

fn parse_completion_response(value &json2.Any) (bool, []json2.Any) {
	items := if value is []json2.Any { j_array(value) } else { array_field(value, 'items') }
	defaults := field(value, 'itemDefaults')
	mut out := []json2.Any{cap: items.len}
	for item in items {
		mut enriched := j_clone(&item)
		apply_item_defaults(mut enriched, &defaults)
		if valid_completion_item(&enriched) {
			out << enriched
		}
	}
	return j_flag(value, 'isIncomplete'), out
}

fn protocol_pos_valid(value &json2.Any) bool {
	line := field(value, 'line')
	column := field(value, 'character')
	return valid_lsp_u32(&line) && valid_lsp_u32(&column)
}

fn valid_lsp_u32(value &json2.Any) bool {
	n := j_number(value) or { return false }
	return n >= 0 && n <= 0xffffffff && n == f64(u32(n))
}

fn protocol_range_valid(value &json2.Any) bool {
	start := field(value, 'start')
	end := field(value, 'end')
	return protocol_pos_valid(&start) && protocol_pos_valid(&end)
}

fn valid_completion_item(item &json2.Any) bool {
	if j_text(item, 'label') == none { return false }
	for key in ['detail', 'sortText', 'filterText', 'insertText'] {
		value := field(item, key.clone())
		if value !is json2.Null && value !is string { return false }
	}
	for key in ['deprecated', 'preselect'] {
		value := field(item, key.clone())
		if value !is json2.Null && value !is bool { return false }
	}
	for key in ['kind', 'insertTextFormat', 'insertTextMode'] {
		value := field(item, key.clone())
		if value !is json2.Null && !valid_lsp_u32(&value) { return false }
	}
	edit := field(item, 'textEdit')
	if edit !is json2.Null {
		if j_text(&edit, 'newText') == none { return false }
		range := field(&edit, 'range')
		if !protocol_range_valid(&range) {
			insert := field(&edit, 'insert')
			replace := field(&edit, 'replace')
			if !protocol_range_valid(&insert) || !protocol_range_valid(&replace) { return false }
		}
	}
	return true
}

fn completion_item(mut c Conv, path &string, item &json2.Any, server u64) json2.Any {
	mut out := {
		'label':            json2.Any(txt(item, 'label'))
		'labelDetail':      j_null()
		'labelDescription': j_null()
		'detail':           j_null()
		'kind':             j_null()
		'documentation':    j_null()
		'sortText':         j_null()
		'filterText':       j_null()
		'preselect':        json2.Any(false)
		'deprecated':       json2.Any(false)
		'insertText':       json2.Any('')
		'isSnippet':        json2.Any(false)
		'replaceRange':     j_null()
		'replaceRangeTab':  j_null()
		'additionalEdits':  arr([]json2.Any{})
		'commitCharacters': arr([]json2.Any{})
		'command':          j_null()
		'data':             j_null()
		'server':           json2.Any(server)
	}
	overlay_completion(mut c, path, mut out, item, true)
	return obj(out)
}

fn overlay_completion(mut c Conv, path &string, mut out map[string]json2.Any, item &json2.Any, full bool) {
	details := field(item, 'labelDetails')
	description := field(&details, 'description')
	label_detail := field(&details, 'detail')
	if label_detail is string {
		j_insert(mut out, 'labelDetail', json2.Any(label_detail.clone()))
	}
	if description is string {
		j_insert(mut out, 'labelDescription', json2.Any(description.clone()))
	}
	detail := field(item, 'detail')
	if detail is string {
		j_insert(mut out, 'detail', json2.Any(detail.clone()))
	} else if description is string {
		j_insert(mut out, 'detail', json2.Any(description.clone()))
	}
	if kind := completion_kind(numeric_field(item, 'kind')) {
		j_insert(mut out, 'kind', json2.Any(kind))
	}
	raw_docs := field(item, 'documentation')
	docs := documentation(&raw_docs)
	if docs !is json2.Null {
		j_insert(mut out, 'documentation', docs)
	}
	for key in ['sortText', 'filterText', 'data'] {
		if full || j_has(item, key.clone()) {
			j_insert(mut out, key.clone(), field(item, key.clone()))
		}
	}
	if j_has(item, 'preselect') {
		j_insert(mut out, 'preselect', json2.Any(j_flag(item, 'preselect')))
	}
	tagged := has_numeric_tag(item, 1)
	if full || tagged || j_has(item, 'deprecated') {
		j_insert(mut out, 'deprecated', json2.Any(tagged || j_flag(item, 'deprecated')))
	}
	edit := field(item, 'textEdit')
	if full || edit !is json2.Null || j_has(item, 'insertText') {
		j_insert(mut out, 'isSnippet', json2.Any(numeric_field(item, 'insertTextFormat') == 2))
		set_completion_edit(mut c, path, mut out, item, &edit)
	}
	if j_has(item, 'additionalTextEdits') || full {
		edits := field(item, 'additionalTextEdits')
		j_insert(mut out, 'additionalEdits', arr(c.text_edits(path, &edits)))
	}
	if j_has(item, 'commitCharacters') {
		j_insert(mut out, 'commitCharacters', field(item, 'commitCharacters'))
	}
	if j_has(item, 'command') {
		cmd := field(item, 'command')
		j_insert(mut out, 'command', command(&cmd))
	}
}

fn has_numeric_tag(value &json2.Any, tag int) bool {
	tags := field(value, 'tags')
	return j_array(&tags).any(integer(&it) == tag)
}

fn set_completion_edit(mut c Conv, path &string, mut out map[string]json2.Any, item &json2.Any, edit &json2.Any) {
	mut range := j_null()
	mut tab := j_null()
	text := if *edit is json2.Null {
		j_text(item, 'insertText') or { txt(item, 'label') }
	} else {
		if j_has(edit, 'range') {
			range = c.range_field(path, edit, 'range')
		} else {
			range = c.range_field(path, edit, 'insert')
			replace := c.range_field(path, edit, 'replace')
			if !json_equal(&range, &replace) { tab = j_clone(&replace) }
		}
		txt(edit, 'newText')
	}
	j_insert(mut out, 'replaceRange', range)
	j_insert(mut out, 'replaceRangeTab', tab)
	j_insert(mut out, 'insertText', json2.Any(text))
}

fn lsp_completion_item(text &string, enc Encoding, item &json2.Any) json2.Any {
	mut out := {
		'label':            json2.Any(txt(item, 'label'))
		'insertTextFormat': json2.Any(if j_flag(item, 'isSnippet') { 2 } else { 1 })
	}
	copy_fields(mut out, item, &['detail', 'sortText', 'filterText', 'data'])
	mut label_details := map[string]json2.Any{}
	for src, dest in {
		'labelDetail':      'detail'
		'labelDescription': 'description'
	} {
		if j_has(item, src.clone()) {
			j_insert(mut label_details, dest.clone(), field(item, src.clone()))
		}
	}
	if label_details.len > 0 { j_insert(mut out, 'labelDetails', obj(label_details)) }
	if name := j_text(item, 'kind') {
		if kind := lsp_completion_kind(&name) { j_insert(mut out, 'kind', json2.Any(kind)) }
	}
	if j_has(item, 'documentation') {
		docs := field(item, 'documentation')
		j_insert(mut out, 'documentation', lsp_documentation(&docs))
	}
	for key in ['deprecated', 'preselect'] {
		if j_flag(item, key.clone()) { j_insert(mut out, key.clone(), json2.Any(true)) }
	}
	insertion := txt(item, 'insertText')
	if j_has(item, 'replaceRange') {
		edit_range := field(item, 'replaceRange')
		insert := lsp_range(text, enc, json_range(&edit_range))
		edit := if j_has(item, 'replaceRangeTab') {
			replace := field(item, 'replaceRangeTab')
			obj({
				'newText': json2.Any(insertion.clone())
				'insert':  insert
				'replace': lsp_range(text, enc, json_range(&replace))
			})
		} else {
			obj({
				'newText': json2.Any(insertion.clone())
				'range':   insert
			})
		}
		j_insert(mut out, 'textEdit', edit)
	} else {
		j_insert(mut out, 'insertText', json2.Any(insertion.clone()))
	}
	mut edits := []json2.Any{}
	additional := field(item, 'additionalEdits')
	for edit in j_array(&additional) {
		edits << lsp_text_edit(text, enc, &edit)
	}
	if edits.len > 0 { j_insert(mut out, 'additionalTextEdits', arr(edits)) }
	if j_has(item, 'command') {
		cmd := field(item, 'command')
		j_insert(mut out, 'command', lsp_command(&cmd))
	}
	commit := field(item, 'commitCharacters')
	if j_array(&commit).len > 0 { j_insert(mut out, 'commitCharacters', j_clone(&commit)) }
	return obj(out)
}

fn inline_completion_items(mut c Conv, path &string, value &json2.Any, server u64) []json2.Any {
	items := if value is []json2.Any { j_array(value) } else { array_field(value, 'items') }
	mut out := []json2.Any{}
	for item in items {
		raw := field(&item, 'insertText')
		text := if raw is string {
			raw.clone()
		} else if txt(&raw, 'kind') == 'snippet' {
			snippet := txt(&raw, 'value')
			snippet_text(&snippet)
		} else {
			''
		}
		if text == '' { continue }
		range := field(&item, 'range')
		cmd := field(&item, 'command')
		out << obj({
			'insertText': json2.Any(text.clone())
			'range':      if protocol_range_valid(&range) {
				ide_range_json(c.range(path, json_range(&range)))
			} else {
				j_null()
			}
			'filterText': field(&item, 'filterText')
			'command':    if valid_command(&cmd) { command(&cmd) } else { j_null() }
			'server':     json2.Any(server)
		})
	}
	return out
}

pub fn snippet_text(snippet &string) string {
	mut index := 0
	mut out := strings.new_builder(snippet.len)
	// Each stack entry is a placeholder default whose closing brace is omitted.
	mut nested := 0
	for index < snippet.len {
		ch := (*snippet)[index]
		next := if index + 1 < snippet.len { (*snippet)[index + 1] } else { u8(0) }
		if ch == `\\` && index + 1 < snippet.len {
			out.write_u8(next)
			index += 2
		} else if ch == `}` && nested > 0 {
			nested--
			index++
		} else if ch == `$` && next.is_digit() {
			index++
			for index < snippet.len && (*snippet)[index].is_digit() { index++ }
		} else if ch == `$` && next == `{` {
			index += 2
			for index < snippet.len && ((*snippet)[index].is_alnum() || (*snippet)[index] == `_`) {
				index++
			}
			if index < snippet.len {
				match (*snippet)[index] {
					`:` {
						index++
						nested++
					}
					`|` { index = first_snippet_choice(snippet, index + 1, mut out) }
					`}` { index++ }
					else {}
				}
			}
		} else {
			out.write_u8(ch)
			index++
		}
	}
	return out.str()
}

fn first_snippet_choice(snippet &string, start int, mut out strings.Builder) int {
	mut index := start
	mut first := true
	for index < snippet.len && (*snippet)[index] != `|` {
		ch := (*snippet)[index]
		first = first && ch != `,`
		if first { out.write_u8(ch) }
		index++
	}
	return if index + 2 > snippet.len { snippet.len } else { index + 2 }
}
