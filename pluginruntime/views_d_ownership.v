module pluginruntime

import json2

struct TableJson implements IClone {
	columns    []string
	total_rows u32 @[json: 'totalRows']
	first_row  u32 @[json: 'firstRow']
	rows       [][]string
	editable   bool
	sort       ?TableSort
}

struct ReadonlyText implements IClone {
	text      string @[required]
	multiline bool
}

pub fn sortable_table_from_json(data &string) ?ViewTable {
	json := json2.decode[TableJson](data.clone()) or { return none }
	mut columns := []string{}
	for value in json.columns[..min(json.columns.len, 1000)] {
		columns << clip(value.clone(), max_title)
	}
	mut rows := [][]string{}
	for row in json.rows[..min(json.rows.len, max_table_rows)] {
		mut cells := []string{}
		for cell in row[..min(row.len, 1000)] { cells << clip(cell.clone(), max_cell) }
		rows << cells
	}
	return ViewTable{ columns: columns, total_rows: json.total_rows, first_row: json.first_row, rows: rows, editable: json.editable, sortable: true, sort: json.sort }
}

fn converted_field(value &ViewField) ?ViewField {
	mut result := FieldValue{}
	match value.value.kind {
		.text { result = FieldValue{ kind: .text, text: clip(value.value.text.clone(), max_cell) } }
		.multiline {
			result = FieldValue{ kind: .multiline, text: clip(value.value.text.clone(), 1 << 20) }
		}
		.checkbox { result = FieldValue{ kind: .checkbox, checked: value.value.checked } }
		.choice {
			mut options := []string{}
			for option in value.value.options[..min(value.value.options.len, 1000)] {
				options << clip(option.clone(), max_title)
			}
			result = FieldValue{ kind: .choice, options: options, selected: clip(value.value.selected.clone(), max_title) }
		}
		.other {
			extension := &value.value.extension
			match extension.kind {
				'label' {
					text := json2.decode[string](extension.data.clone()) or { return none }
					result = FieldValue{ kind: .label, text: clip(text, max_cell) }
				}
				'readonly-text' {
					text := json2.decode[ReadonlyText](extension.data.clone()) or { return none }
					result = FieldValue{
						kind:      .readonly_text
						text:      clip(text.text.clone(), if text.multiline {
							1 << 20
						} else {
							max_cell
						})
						multiline: text.multiline
					}
				}
				else { return none }
			}
		}
		.label, .readonly_text { return none } // Native-only variants do not occur in the WIT enum.
	}
	return ViewField{ key: clip(value.key.clone(), 128), label: clip(value.label.clone(), max_title), value: result }
}

pub fn view_from_wit(value View) View {
	mut body := ViewBody{}
	match value.body.kind {
		.message {
			body = ViewBody{ kind: .message, text: clip(value.body.text.clone(), 16 << 10) }
		}
		.other {
			extension := &value.body.extension
			if extension.kind == 'table' {
				if table := sortable_table_from_json(&extension.data) {
					body = ViewBody{ kind: .table, table: table }
				} else {
					body = ViewBody{ kind: .message, text: 'This view needs a newer version of OpenIDEA (table).' }
				}
			} else {
				body = ViewBody{ kind: .message, text: 'This view needs a newer version of OpenIDEA (${clip(extension.kind.clone(), 64)}).' }
			}
		}
		.tree {
			mut items := []ViewTreeItem{}
			for item in value.body.tree[..min(value.body.tree.len, max_view_items)] {
				items << ViewTreeItem{ key: clip(item.key.clone(), 1024), parent: opt_clip(clone_optional_string(item.parent), 1024), label: clip(item.label.clone(), max_title), icon: opt_clip(clone_optional_string(item.icon), 64), detail: opt_clip(clone_optional_string(item.detail), max_title), expandable: item.expandable, expanded: item.expanded }
			}
			body = ViewBody{ kind: .tree, tree: items }
		}
		.list {
			mut items := []ViewListItem{}
			for item in value.body.list[..min(value.body.list.len, max_view_items)] {
				items << ViewListItem{ key: clip(item.key.clone(), 1024), label: clip(item.label.clone(), max_title), icon: opt_clip(clone_optional_string(item.icon), 64), detail: opt_clip(clone_optional_string(item.detail), max_title) }
			}
			body = ViewBody{ kind: .list, list: items }
		}
		.form {
			mut fields := []ViewField{}
			// Take BEFORE filtering, exactly as upstream: unknown fields still
			// consume an input slot and cannot bypass the work bound.
			for field in value.body.fields[..min(value.body.fields.len, max_view_items)] {
				if converted := converted_field(&field) { fields << converted }
			}
			body = ViewBody{ kind: .form, fields: fields }
		}
		.table {
			table := &value.body.table
			mut columns := []string{}
			for column in table.columns[..min(table.columns.len, 1000)] {
				columns << clip(column.clone(), max_title)
			}
			mut rows := [][]string{}
			for row in table.rows[..min(table.rows.len, max_table_rows)] {
				mut cells := []string{}
				for cell in row[..min(row.len, 1000)] { cells << clip(cell.clone(), max_cell) }
				rows << cells
			}
			body = ViewBody{ kind: .table, table: ViewTable{ columns: columns, total_rows: table.total_rows, first_row: table.first_row, rows: rows, editable: table.editable, sortable: false } }
		}
		.html { body = ViewBody{ kind: .html, text: clip(value.body.text.clone(), max_html) } }
	}
	mut toolbar := []ViewButton{}
	for button in value.toolbar[..min(value.toolbar.len, 32)] {
		toolbar << ViewButton{ id: clip(button.id.clone(), 64), label: clip(button.label.clone(), max_title), icon: opt_clip(clone_optional_string(button.icon), 64), enabled: button.enabled }
	}
	return View{ toolbar: toolbar, body: body, status: opt_clip(clone_optional_string(value.status), 1024) }
}

// A ui2 host can use all native forms/tables/trees directly. HTML remains inert
// provenance in view_from_wit and is never an executable UI in this port.
pub fn native_view(value &View) View {
	mut result := value.clone()
	if result.body.kind == .html {
		result.body = ViewBody{ kind: .message, text: 'This plugin view requires HTML, which is unavailable in the native UI.' }
	}
	return result
}

pub fn event_to_wit_view(value ViewEvent) ViewEvent {
	return match value.kind {
		.button { ViewEvent{ kind: .button, id: value.id.clone() } }
		.activate, .select, .expand, .collapse {
			ViewEvent{ kind: value.kind, key: value.key.clone() }
		}
		.field { ViewEvent{ kind: .field, key: value.key.clone(), value: value.value.clone() } }
		.cell {
			ViewEvent{ kind: .cell, row: value.row, column: value.column, value: value.value.clone() }
		}
		.insert_row { ViewEvent{ kind: .insert_row, before: value.before } }
		.delete_rows { ViewEvent{ kind: .delete_rows, rows: value.rows.clone() } }
		.message { ViewEvent{ kind: .message, text: value.text.clone() } }
		.table_select {
			ViewEvent{ kind: .other, extension: Extension{ kind: 'table-select', data: '{"row":${value.row}}' } }
		}
		.table_activate {
			ViewEvent{ kind: .other, extension: Extension{ kind: 'table-activate', data: '{"row":${value.row}}' } }
		}
		.sort {
			ViewEvent{ kind: .other, extension: Extension{ kind: 'sort', data: '{"column":${value.column},"descending":${value.descending}}' } }
		}
		.closed { ViewEvent{ kind: .other, extension: Extension{ kind: 'closed', data: '{}' } } }
		.other { value.clone() }
	}
}

pub fn event_to_wit(value WorkbenchEvent) WitEvent {
	return match value.kind {
		.file_opened { WitEvent{ kind: .file_opened, path: clone_optional_string(value.path) } }
		.file_saved { WitEvent{ kind: .file_saved, path: clone_optional_string(value.path) } }
		.editor_focused {
			WitEvent{ kind: .editor_focused, path: clone_optional_string(value.path) }
		}
		.vcs_changed { WitEvent{ kind: .vcs_changed, path: clone_optional_string(value.path) } }
		.scheduled { WitEvent{ kind: .scheduled } }
		.action_performed {
			WitEvent{ kind: .action_performed, action: value.action.clone(), title: value.title.clone(), source: value.source.clone(), shortcut: clone_optional_string(value.shortcut) }
		}
		.file_closed, .project_closed {
			kind := if value.kind == .file_closed { 'file-closed' } else { 'project-closed' }
			path := value.path or { ''.to_owned() }
			WitEvent{ kind: .other, extension: Extension{ kind: kind, data: json2.encode(path) } }
		}
		.settings_changed, .extensions_changed {
			kind := if value.kind == .settings_changed {
				'settings-changed'
			} else {
				'extensions-changed'
			}
			WitEvent{ kind: .other, extension: Extension{ kind: kind, data: json2.encode(value.keys) } }
		}
		.problems_changed {
			WitEvent{ kind: .other, extension: Extension{ kind: 'problems-changed', data: '{}' } }
		}
		.caret_moved {
			path := value.path or { ''.to_owned() }
			WitEvent{ kind: .other, extension: Extension{ kind: 'caret-moved', data: '{"path":${json2.encode(path)},"line":${value.line},"col":${value.col},"settled":${value.settled}}' } }
		}
		.input_mode_changed {
			WitEvent{ kind: .other, extension: Extension{ kind: 'input-mode-changed', data: json2.encode(value.data) } }
		}
		.document_changed, .websocket_ready, .run_exited, .terminal_exited, .content_tab_action,
		.files_changed, .watched_files_changed {
			// These payload records belong to imported types. Their exact JSON is
			// carried as data, not reparsed through lossy floating point numbers.
			kind := value.kind.str().replace('_', '-')
			WitEvent{ kind: .other, extension: Extension{ kind: kind, data: value.data.clone() } }
		}
	}
}
