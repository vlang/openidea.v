module lsphost

import lspmanager
import x.json2

fn field(v &json2.Any, k string) json2.Any {
	return lspmanager.j_get(v, k) or { json2.Any(json2.Null{}) }
}

fn field_text(v &json2.Any, k string) string {
	f := field(v, k)
	return lspmanager.j_string(&f) or { ''.to_owned() }
}

fn field_optional(v &json2.Any, k string) ?string {
	f := field(v, k)
	return lspmanager.j_string(&f)
}

fn field_array(v &json2.Any, k string) []json2.Any {
	f := field(v, k)
	return lspmanager.j_array(&f)
}

fn field_flag(v &json2.Any, k string) bool {
	f := field(v, k)
	return lspmanager.j_bool(&f) or { false }
}

fn field_number(v &json2.Any, k string) int {
	f := field(v, k)
	return int(lspmanager.j_number(&f) or { 0 })
}

fn field_u64(v &json2.Any, k string) u64 {
	f := field(v, k)
	return lspmanager.j_u64(&f) or { u64(lspmanager.j_number(&f) or { 0 }) }
}

fn pos_json(p lspmanager.Pos) json2.Any {
	return json2.Any({
		'line': json2.Any(p.line)
		'col':  json2.Any(p.col)
	})
}

fn range_json(r lspmanager.Range) json2.Any {
	return json2.Any({
		'start': pos_json(r.start)
		'end':   pos_json(r.end)
	})
}

fn decode_pos(v &json2.Any) lspmanager.Pos {
	return lspmanager.Pos{ line: field_number(v, 'line'), col: field_number(v, 'col') }
}

fn decode_range(v &json2.Any) Range {
	a := field(v, 'start')
	b := field(v, 'end')
	return Range{ start: decode_pos(&a), end: decode_pos(&b) }
}

fn optional_range(v &json2.Any, k string) ?Range {
	f := field(v, k)
	if f is json2.Null { return none }
	return decode_range(&f)
}

fn optional_json(s ?string) json2.Any {
	return if v := s { json2.Any(v.clone()) } else { json2.Any(json2.Null{}) }
}

fn text_edits_json(edits &[]TextEdit) json2.Any {
	mut out := []json2.Any{}
	for e in edits {
		out << json2.Any({
			'range':    range_json(e.range)
			'new_text': json2.Any(e.new_text.clone())
		})
	}
	return json2.Any(out)
}

fn decode_text_edits(items &[]json2.Any) []TextEdit {
	mut out := []TextEdit{}
	for i in items {
		r := field(i, 'range')
		out << TextEdit{ range: decode_range(&r), new_text: field_text(i, 'new_text') }
	}
	return out
}

fn command_json(c &Command) json2.Any {
	return json2.Any({
		'title':     json2.Any(c.title.clone())
		'command':   json2.Any(c.command.clone())
		'arguments': json2.Any(c.arguments.clone())
	})
}

fn decode_command(v &json2.Any) ?Command {
	if v is json2.Null { return none }
	return Command{ title: field_text(v, 'title'), command: field_text(v, 'command'), arguments: field_array(v, 'arguments') }
}

fn workspace_json(w &WorkspaceEdit) json2.Any {
	mut files := []json2.Any{}
	for f in w.files {
		mut m := map[string]json2.Any{}
		m['kind'] = json2.Any(f.kind.str())
		if f.kind == .rename {
			m['from'] = json2.Any(f.from.clone())
			m['to'] = json2.Any(f.to.clone())
		} else {
			m['path'] = json2.Any(f.path.clone())
		}
		match f.kind {
			.edit {
				m['edits'] = text_edits_json(&f.edits)
				m['version'] = if n := f.version { json2.Any(n) } else { json2.Any(json2.Null{}) }
			}
			.create { m['overwrite'] = json2.Any(f.overwrite) }
			.delete { m['recursive'] = json2.Any(f.recursive) }
			.rename {}
		}
		files << json2.Any(m)
	}
	return json2.Any({
		'files':         json2.Any(files)
		'preconditions': json2.Any(w.preconditions.clone())
	})
}

fn decode_workspace(v &json2.Any) WorkspaceEdit {
	mut files := []FileEdit{}
	for f in field_array(v, 'files') {
		kind := match field_text(&f, 'kind') {
			'create' { FileEditKind.create }
			'rename' { FileEditKind.rename }
			'delete' { FileEditKind.delete }
			else { FileEditKind.edit }
		}
		version := field(&f, 'version')
		n := if version is json2.Null {
			?i32(none)
		} else {
			?i32(i32(lspmanager.j_number(&version) or { 0 }))
		}
		items := field_array(&f, 'edits')
		files << FileEdit{ kind: kind, path: field_text(&f, 'path'), from: field_text(&f, 'from'), to: field_text(&f, 'to'), edits: decode_text_edits(&items), version: n, overwrite: field_flag(&f, 'overwrite'), recursive: field_flag(&f, 'recursive') }
	}
	return WorkspaceEdit{ files: files, preconditions: field_array(v, 'preconditions') }
}

fn action_json(a &CodeAction) json2.Any {
	return json2.Any({
		'title':               json2.Any(a.title.clone())
		'diagnostics':         json2.Any(a.diagnostics.clone())
		'originalDiagnostics': optional_json(a.original_diagnostics)
		'kind':                optional_json(a.kind)
		'isPreferred':         json2.Any(a.is_preferred)
		'disabledReason':      optional_json(a.disabled_reason)
		'edit':                if e := a.edit {
			workspace_json(&e)
		} else {
			json2.Any(json2.Null{})
		}
		'command':             if c := a.command {
			command_json(&c)
		} else {
			json2.Any(json2.Null{})
		}
		'data':                lspmanager.j_clone(&a.data)
		'server':              json2.Any(a.server)
	})
}

fn decode_action(v &json2.Any) CodeAction {
	e := field(v, 'edit')
	c := field(v, 'command')
	return CodeAction{
		title:                field_text(v, 'title')
		diagnostics:          field_array(v, 'diagnostics')
		original_diagnostics: field_optional(v, 'originalDiagnostics')
		kind:                 field_optional(v, 'kind')
		is_preferred:         field_flag(v, 'isPreferred')
		disabled_reason:      field_optional(v, 'disabledReason')
		edit:                 if e is json2.Null {
			?WorkspaceEdit(none)
		} else {
			?WorkspaceEdit(decode_workspace(&e))
		}
		command:              decode_command(&c)
		data:                 field(v, 'data')
		server:               field_u64(v, 'server')
	}
}

fn decode_actions(values &[]json2.Any) []CodeAction {
	mut out := []CodeAction{}
	for v in values { out << decode_action(v) }
	return out
}

fn kind_wire(k CompletionKind) string {
	return match k {
		.interface_ { 'interface' }
		.module_ { 'module' }
		.enum_ { 'enum' }
		.struct_ { 'struct' }
		.enum_member { 'enumMember' }
		.type_parameter { 'typeParameter' }
		else { k.str() }
	}
}

fn completion_json(c &CompletionItem) json2.Any {
	return json2.Any({
		'label':            json2.Any(c.label.clone())
		'labelDetail':      optional_json(c.label_detail)
		'labelDescription': optional_json(c.label_description)
		'detail':           optional_json(c.detail)
		'kind':             if k := c.kind {
			json2.Any(kind_wire(k))
		} else {
			json2.Any(json2.Null{})
		}
		'documentation':    if d := c.documentation {
			json2.Any({
				'kind':  json2.Any(d.kind.clone())
				'value': json2.Any(d.value.clone())
			})
		} else {
			json2.Any(json2.Null{})
		}
		'sortText':         optional_json(c.sort_text)
		'filterText':       optional_json(c.filter_text)
		'preselect':        json2.Any(c.preselect)
		'deprecated':       json2.Any(c.deprecated)
		'insertText':       json2.Any(c.insert_text.clone())
		'isSnippet':        json2.Any(c.is_snippet)
		'replaceRange':     if r := c.replace_range {
			range_json(r)
		} else {
			json2.Any(json2.Null{})
		}
		'replaceRangeTab':  if r := c.replace_range_tab {
			range_json(r)
		} else {
			json2.Any(json2.Null{})
		}
		'additionalEdits':  text_edits_json(&c.additional_edits)
		'commitCharacters': strings_json(&c.commit_characters)
		'command':          if q := c.command { command_json(&q) } else { json2.Any(json2.Null{}) }
		'data':             lspmanager.j_clone(&c.data)
		'server':           json2.Any(c.server)
	})
}

fn strings_json(strings &[]string) json2.Any {
	mut out := []json2.Any{}
	for s in strings { out << json2.Any(s.clone()) }
	return json2.Any(out)
}

fn decode_completion(v &json2.Any) CompletionItem {
	name := field_text(v, 'kind').replace('enumMember', 'enum-member').replace('typeParameter', 'type-parameter')
	d := field(v, 'documentation')
	c := field(v, 'command')
	edits := field_array(v, 'additionalEdits')
	mut chars := []string{}
	for ch in field_array(v, 'commitCharacters') { if s := lspmanager.j_string(&ch) { chars << s } }
	return CompletionItem{
		label:             field_text(v, 'label')
		label_detail:      field_optional(v, 'labelDetail')
		label_description: field_optional(v, 'labelDescription')
		detail:            field_optional(v, 'detail')
		kind:              plugin_completion_kind(&name)
		documentation:     if d is json2.Null {
			?Markup(none)
		} else {
			?Markup(Markup{ kind: field_text(&d, 'kind'), value: field_text(&d, 'value') })
		}
		sort_text:         field_optional(v, 'sortText')
		filter_text:       field_optional(v, 'filterText')
		preselect:         field_flag(v, 'preselect')
		deprecated:        field_flag(v, 'deprecated')
		insert_text:       field_text(v, 'insertText')
		is_snippet:        field_flag(v, 'isSnippet')
		replace_range:     optional_range(v, 'replaceRange')
		replace_range_tab: optional_range(v, 'replaceRangeTab')
		additional_edits:  decode_text_edits(&edits)
		commit_characters: chars
		command:           decode_command(&c)
		data:              field(v, 'data')
		server:            field_u64(v, 'server')
	}
}

fn decode_completions(values &[]json2.Any) []CompletionItem {
	mut out := []CompletionItem{}
	for v in values { out << decode_completion(v) }
	return out
}
