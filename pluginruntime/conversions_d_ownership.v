module pluginruntime

import x.json2

// The limit counts UTF-8 bytes and never bisects a Unicode scalar.
pub fn clip(input string, maximum int) string {
	if input.len <= maximum { return input }
	mut end := if maximum < 0 { 0 } else { maximum }
	for end > 0 && (input[end] & 0xc0) == 0x80 { end-- }
	return input[..end].clone()
}

pub fn opt_clip(input ?string, maximum int) ?string {
	if value := input { return clip(value.clone(), maximum) }
	return none
}

fn take_strings(input &[]string, count int, maximum int) []string {
	mut out := []string{cap: min(input.len, count)}
	for i in 0 .. min(input.len, count) { out << clip(input[i].clone(), maximum) }
	return out
}

pub fn to_ipc(path &string) string {
	$if windows {
		return windows_ipc_path(path)
	}
	return path.clone()
}

pub fn windows_ipc_path(path &string) string {
	mut out := path.replace('\\', '/')
	if out.starts_with('//?/UNC/') {
		out = '//' + out[8..]
	} else if out.starts_with('//?/') {
		out = out[4..].clone()
	}
	return out
}

pub fn pos_to_wit(p Position) WitPosition { return WitPosition{ line: p.line, character: p.col } }

pub fn range_to_wit(r Range) WitRange {
	return WitRange{ start: pos_to_wit(r.start), end: pos_to_wit(r.end) }
}

pub fn range_from_wit(r WitRange) Range {
	return Range{ start: Position{r.start.line, r.start.character}, end: Position{r.end.line, r.end.character} }
}

pub fn location_from_wit(l &Location) Location { return l.clone() }

pub fn doc_to_wit(d &ProviderDocument) ProviderDocument {
	return ProviderDocument{ path: to_ipc(&d.path), language: d.language.clone(), version: d.version, text: d.text.clone() }
}

pub fn file_action_doc(d &ProviderDocument) ProviderDocument { return doc_to_wit(d) }

pub fn edit_from_wit(e &TextEdit) TextEdit { return e.clone() }

pub fn anchor_from_wit(a &Anchor) Anchor { return a.clone() }

pub fn operation_from_wit(op &FileOperation) FileOperation { return op.clone() }

pub fn code_action_from_wit(a &CodeAction) CodeAction {
	mut out := a.clone()
	out.title = clip(a.title.clone(), max_title)
	out.kind = opt_clip(a.kind, 64)
	out.operations = []FileOperation{}
	out.open = none
	out.data = opt_clip(a.data, 64 << 10)
	out.file_action = false
	return out
}

pub fn file_action_from_wit(a &CodeAction) CodeAction {
	mut out := a.clone()
	out.title = clip(a.title.clone(), max_title)
	out.kind = opt_clip(a.kind, 64)
	out.data = opt_clip(a.data, 64 << 10)
	out.operations = []FileOperation{}
	for i in 0 .. min(a.operations.len, max_file_operations) {
		out.operations << operation_from_wit(&a.operations[i])
	}
	out.file_action = true
	return out
}

pub fn code_action_to_wit(a &CodeAction) CodeAction {
	mut out := a.clone()
	for i in 0 .. out.edits.len { out.edits[i].path = to_ipc(&a.edits[i].path) }
	out.operations = []FileOperation{}
	out.open = none
	out.file_action = false
	return out
}

pub fn file_action_to_wit(a &CodeAction) CodeAction {
	mut out := a.clone()
	for i in 0 .. out.edits.len { out.edits[i].path = to_ipc(&a.edits[i].path) }
	for i in 0 .. out.operations.len {
		out.operations[i].path = to_ipc(&a.operations[i].path)
		if a.operations[i].kind == .rename {
			out.operations[i].new_path = to_ipc(&a.operations[i].new_path)
		}
	}
	if path := a.open { out.open = to_ipc(&path) }
	out.file_action = true
	return out
}

pub fn completion_from_wit(i &CompletionItem) CompletionItem {
	mut out := i.clone()
	out.label = clip(i.label.clone(), max_title)
	out.detail = opt_clip(i.detail, max_title)
	out.kind = opt_clip(i.kind, 32)
	out.insert_text = clip(i.insert_text.clone(), 64 << 10)
	out.sort_text = opt_clip(i.sort_text, 64)
	out.filter_text = opt_clip(i.filter_text, max_title)
	out.documentation = opt_clip(i.documentation, 16 << 10)
	out.additional_edits = []TextEdit{}
	for n in 0 .. min(i.additional_edits.len, max_additional_edits) {
		out.additional_edits << edit_from_wit(&i.additional_edits[n])
	}
	return out
}

pub fn commit_problem_from_wit(p &CommitProblem) CommitProblem {
	mut out := CommitProblem{ message: clip(p.message.clone(), 4096) }
	if l := p.location {
		out.path = clip(l.path.clone(), 4096)
		out.range = l.range
	}
	return out
}

fn args_fit(args &[]string) bool {
	if args.len > max_log_args { return false }
	for a in args { if a.len > max_log_arg { return false } }
	return true
}

pub fn service_tab_from_wit(t &ServiceTab) ServiceTab {
	mut pane := t.body.clone()
	match pane.kind {
		.message { pane.text = clip(t.body.text.clone(), 16 << 10) }
		.text { pane.text = clip(t.body.text.clone(), max_text) }
		.log {
			mut fits := args_fit(&t.body.log.args) && t.body.log.toggles.len <= max_log_toggles
			for toggle in t.body.log.toggles { if !args_fit(&toggle.args) { fits = false } }
			if fits {
				pane.log.program = clip(t.body.log.program.clone(), 256)
				for i in 0 .. pane.log.toggles.len {
					pane.log.toggles[i].id = clip(t.body.log.toggles[i].id.clone(), 64)
					pane.log.toggles[i].label = clip(t.body.log.toggles[i].label.clone(), max_title)
				}
			} else {
				pane = ServicePane{ kind: .message, text: 'This log asks for more than ${max_log_args} arguments of ${max_log_arg} bytes or ${max_log_toggles} toggles.' }
			}
		}
	}
	return ServiceTab{ id: clip(t.id.clone(), 64), label: clip(t.label.clone(), max_title), body: pane }
}

fn bounded_table(t &ViewTable, sortable bool) ViewTable {
	mut out := ViewTable{ columns: take_strings(&t.columns, 1000, max_title), total_rows: t.total_rows, first_row: t.first_row, editable: t.editable, sortable: sortable }
	if sortable { out.sort = t.sort }
	for i in 0 .. min(t.rows.len, max_table_rows) {
		out.rows << take_strings(&t.rows[i], 1000, max_cell)
	}
	return out
}

fn valid_u32(value json2.Any) bool {
	match value {
		f64 { return value >= 0 && value <= 4294967295 && f64(u32(value)) == value }
		i64 { return value >= 0 && value <= 4294967295 }
		u64 { return value <= 4294967295 }
		int { return value >= 0 }
		else { return false }
	}
}

pub fn sortable_table_from_json(data &string) ?ViewTable {
	obj := json2.decode[json2.Any](data.clone()) or { return none }
	if obj !is map[string]json2.Any { return none }
	for key in ['totalRows', 'firstRow'] {
		if value := obj[key] {
			if !valid_u32(value) { return none }
		}
	}
	if value := obj['editable'] {
		if value !is bool { return none }
	}
	if value := obj['columns'] {
		if value !is []json2.Any { return none }
		for column in value { if column !is string { return none } }
	}
	if value := obj['rows'] {
		if value !is []json2.Any { return none }
		for row in value {
			if row !is []json2.Any { return none }
			for cell in row { if cell !is string { return none } }
		}
	}
	if value := obj['sort'] {
		if value !is json2.Null {
			if value !is map[string]json2.Any { return none }
			column := value['column'] or { return none }
			descending := value['descending'] or { return none }
			if !valid_u32(column) || descending !is bool { return none }
		}
	}
	decoded := json2.decode[JsonTable](data.clone()) or { return none }
	table := ViewTable{ columns: decoded.columns.clone(), total_rows: decoded.total_rows, first_row: decoded.first_row, rows: decoded.rows.clone(), editable: decoded.editable, sort: decoded.sort }
	return bounded_table(&table, true)
}

fn field_from_wit(f &ViewField) ?ViewField {
	mut value := f.value.clone()
	match f.value.kind {
		.text { value.text = clip(f.value.text.clone(), max_cell) }
		.multiline { value.text = clip(f.value.text.clone(), 1 << 20) }
		.checkbox {}
		.choice {
			value.options = take_strings(&f.value.options, 1000, max_title)
			value.selected = clip(f.value.selected.clone(), max_title)
		}
		.other {
			data := json2.decode[json2.Any](f.value.extension.data.clone()) or { return none }
			match f.value.extension.kind {
				'label' {
					if data !is string { return none }
					value = FieldValue{ kind: .label, text: clip(data.clone(), max_cell) }
				}
				'readonly-text' {
					if data !is map[string]json2.Any { return none }
					text := data['text'] or { return none }
					if text !is string { return none }
					mut multiline := false
					if ml := data['multiline'] {
						if ml !is bool { return none }
						multiline = ml
					}
					value = FieldValue{
						kind:      .readonly_text
						text:      clip(text.clone(), if multiline {
							1 << 20
						} else {
							max_cell
						})
						multiline: multiline
					}
				}
				else { return none }
			}
		}
		.label { value.text = clip(f.value.text.clone(), max_cell) }
		.readonly_text {
			value.text = clip(f.value.text.clone(), if f.value.multiline {
				1 << 20
			} else {
				max_cell
			})
		}
	}
	return ViewField{ key: clip(f.key.clone(), 128), label: clip(f.label.clone(), max_title), value: value }
}

pub fn view_from_wit(v &View) View {
	mut body := ViewBody{ kind: v.body.kind }
	match v.body.kind {
		.message { body.text = clip(v.body.text.clone(), 16 << 10) }
		.html { body.text = clip(v.body.text.clone(), max_html) }
		.other {
			if v.body.extension.kind == 'table' {
				if table := sortable_table_from_json(&v.body.extension.data) {
					body.kind = .table
					body.table = table
				} else {
					body.kind = .message
					body.text = 'This view needs a newer version of OpenIDEA (table).'
				}
			} else {
				body.kind = .message
				body.text = 'This view needs a newer version of OpenIDEA (${clip(v.body.extension.kind.clone(), 64)}).'
			}
		}
		.tree {
			for i in 0 .. min(v.body.tree.len, max_view_items) {
				t := &v.body.tree[i]
				body.tree << ViewTreeItem{ key: clip(t.key.clone(), 1024), parent: opt_clip(t.parent, 1024), label: clip(t.label.clone(), max_title), icon: opt_clip(t.icon, 64), detail: opt_clip(t.detail, max_title), expandable: t.expandable, expanded: t.expanded }
			}
		}
		.list {
			for i in 0 .. min(v.body.list.len, max_view_items) {
				t := &v.body.list[i]
				body.list << ViewListItem{ key: clip(t.key.clone(), 1024), label: clip(t.label.clone(), max_title), icon: opt_clip(t.icon, 64), detail: opt_clip(t.detail, max_title) }
			}
		}
		.form {
			for i in 0 .. min(v.body.fields.len, max_view_items) {
				if field := field_from_wit(&v.body.fields[i]) { body.fields << field }
			}
		}
		.table { body.table = bounded_table(&v.body.table, false) }
	}
	mut out := View{ body: body, status: opt_clip(v.status, 1024) }
	for i in 0 .. min(v.toolbar.len, 32) {
		b := &v.toolbar[i]
		out.toolbar << ViewButton{ id: clip(b.id.clone(), 64), label: clip(b.label.clone(), max_title), icon: opt_clip(b.icon, 64), enabled: b.enabled }
	}
	return out
}

pub fn event_to_wit_view(e &ViewEvent) ViewEvent {
	mut out := e.clone()
	match e.kind {
		.table_select, .table_activate {
			out.kind = .other
			out.extension = Extension{
				kind: if e.kind == .table_select {
					'table-select'
				} else {
					'table-activate'
				}
				data: '{"row":${e.row}}'
			}
		}
		.sort {
			out.kind = .other
			out.extension = Extension{ kind: 'sort', data: '{"column":${e.column},"descending":${e.descending}}' }
		}
		.closed {
			out.kind = .other
			out.extension = Extension{ kind: 'closed', data: '{}' }
		}
		else {}
	}
	return out
}

pub fn event_to_wit(e &WorkbenchEvent) WorkbenchEvent {
	mut out := e.clone()
	kind := match e.kind {
		.document_changed { 'document-changed' }
		.websocket_ready { 'websocket-ready' }
		.run_exited { 'run-exited' }
		.terminal_exited { 'terminal-exited' }
		.content_tab_action { 'content-tab-action' }
		.file_closed { 'file-closed' }
		.settings_changed { 'settings-changed' }
		.extensions_changed { 'extensions-changed' }
		.input_mode_changed { 'input-mode-changed' }
		.caret_moved { 'caret-moved' }
		.files_changed { 'files-changed' }
		.watched_files_changed { 'watched-files-changed' }
		.problems_changed { 'problems-changed' }
		.project_closed { 'project-closed' }
		else { '' }
	}
	if e.kind == .action_performed { out.source = action_source_name(e.action_source) }
	if kind == '' { return out }
	data := match e.kind {
		.file_closed, .project_closed { json2.encode(e.path) }
		.settings_changed, .extensions_changed { json2.encode(e.keys) }
		.input_mode_changed { input_mode_json(&e.input_mode) }
		.caret_moved {
			'{"path":${json2.encode(e.path)},"line":${e.line},"col":${e.col},"settled":${e.settled}}'
		}
		.problems_changed { '{}' }
		.document_changed { document_changed_json(&e.document_changed) }
		.websocket_ready { websocket_ready_json(&e.websocket_ready) }
		.run_exited { run_exited_json(&e.run_exited) }
		.terminal_exited { terminal_exited_json(&e.terminal_exited) }
		.content_tab_action { content_tab_action_json(&e.content_tab_action) }
		.files_changed, .watched_files_changed { files_changed_json(&e.files_changed) }
		else { e.data.clone() }
	}
	out.kind = .other
	out.extension = Extension{ kind: kind, data: data }
	return out
}

pub fn test_event_from_wit(e &TestEvent) TestEvent { return e.clone() }

pub fn parameter_label_from(v &ParameterLabel) ParameterLabel {
	mut out := v.clone()
	if v.kind == .text { out.text = clip(v.text.clone(), 4096) }
	return out
}

pub fn parameter_from(v &Parameter) Parameter {
	return Parameter{ label: parameter_label_from(&v.label), documentation: opt_clip(v.documentation, 65536) }
}

pub fn signature_from(v &Signature) Signature {
	mut out := Signature{ label: clip(v.label.clone(), 65536), documentation: opt_clip(v.documentation, 65536) }
	for i in 0 .. min(v.parameters.len, 10000) {
		out.parameters << parameter_from(&v.parameters[i])
	}
	return out
}

pub fn signature_help_from(v &SignatureHelp) SignatureHelp {
	mut out := SignatureHelp{ active_signature: v.active_signature, active_parameter: v.active_parameter }
	for i in 0 .. min(v.signatures.len, 10000) {
		out.signatures << signature_from(&v.signatures[i])
	}
	return out
}

pub fn highlight_from(v &Highlight) Highlight {
	return Highlight{ range: v.range, kind: clip(v.kind.clone(), 65536) }
}

pub fn document_link_from(v &DocumentLink) DocumentLink {
	return DocumentLink{ range: v.range, target: clip(v.target.clone(), 65536) }
}

pub fn code_lens_from(v &CodeLens) CodeLens {
	return CodeLens{ range: v.range, title: clip(v.title.clone(), 65536), command: clip(v.command.clone(), 65536), argument: opt_clip(v.argument, 65536) }
}

pub fn fold_range_from(v &FoldRange) FoldRange {
	return FoldRange{ start_line: v.start_line, end_line: v.end_line, kind: clip(v.kind.clone(), 65536) }
}

pub fn color_info_from(v &ColorInfo) ColorInfo { return v.clone() }

pub fn document_symbol_from(v &DocumentSymbol) DocumentSymbol {
	return DocumentSymbol{ name: clip(v.name.clone(), 65536), detail: clip(v.detail.clone(), 65536), kind: clip(v.kind.clone(), 65536), range: v.range, selection_range: v.selection_range, parent: v.parent }
}

pub fn gutter_action_from(v &GutterAction) GutterAction {
	return GutterAction{ line: v.line, icon: opt_clip(v.icon, 65536), tooltip: clip(v.tooltip.clone(), 65536), command: clip(v.command.clone(), 65536), argument: opt_clip(v.argument, 65536) }
}

pub fn hover_action_from(v &HoverAction) HoverAction {
	return HoverAction{ line: v.line, start_line: v.start_line, end_line: v.end_line, icon: opt_clip(v.icon, 65536), label: clip(v.label.clone(), 65536), tooltip: opt_clip(v.tooltip, 65536), command: clip(v.command.clone(), 65536), argument: opt_clip(v.argument, 65536) }
}
