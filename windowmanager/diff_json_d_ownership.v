module windowmanager

import x.json2

fn required_json_string(fields &map[string]json2.Any, key string) !string {
	value := (*fields)[key] or { return error('missing diff field ${key}') }
	if value is string { return value.clone() }
	return error('diff field ${key} must be a string')
}

fn optional_json_string(fields &map[string]json2.Any, key string) ![]string {
	value := (*fields)[key] or { return []string{} }
	if value is json2.Null { return []string{} }
	if value is string { return [value.clone()] }
	return error('diff field ${key} must be a string or null')
}

pub fn diff_side_from_json(text &string) !DiffSide {
	value := json2.decode[json2.Any](*text)!
	if value !is map[string]json2.Any { return error('diff side must be an object') }
	fields := value.as_map()
	tag := required_json_string(fields, 'type')!
	kind := match tag {
		'rev' { DiffKind.rev }
		'worktree' { .worktree }
		'file' { .file }
		'text' { .text }
		'history' { .history }
		else { return error('unknown diff side ${tag}') }
	}
	label := optional_json_string(fields, 'label')!
	details := optional_json_string(fields, 'labelDetail')!
	path := optional_json_string(fields, 'path')!
	mut side := DiffSide{ kind: kind, label: first_string(label), label_detail: first_string(details), path: first_string(path) }
	match kind {
		.rev { side.rev = required_json_string(fields, 'rev')! }
		.worktree {}
		.file { side.path = required_json_string(fields, 'path')! }
		.text {
			side.text = required_json_string(fields, 'text')!
			side.label = required_json_string(fields, 'label')!
		}
		.history {
			side.id = required_json_string(fields, 'id')!
			side.label = required_json_string(fields, 'label')!
		}
	}
	return side
}

pub fn diff_side_to_json(side &DiffSide) string {
	mut fields := map[string]json2.Any{}
	fields['type'] = json2.Any(side.kind.str())
	match side.kind {
		.rev {
			fields['rev'] = json2.Any(side.rev.clone())
			if path := side.path { fields['path'] = json2.Any(path.clone()) }
			if label := side.label { fields['label'] = json2.Any(label.clone()) }
		}
		.worktree {
			if label := side.label { fields['label'] = json2.Any(label.clone()) }
			if detail := side.label_detail { fields['labelDetail'] = json2.Any(detail.clone()) }
		}
		.file {
			fields['path'] = json2.Any(side.path or { '' })
			if label := side.label { fields['label'] = json2.Any(label.clone()) }
		}
		.text {
			fields['text'] = json2.Any(side.text.clone())
			fields['label'] = json2.Any(side.label or { '' })
			if detail := side.label_detail { fields['labelDetail'] = json2.Any(detail.clone()) }
		}
		.history {
			fields['id'] = json2.Any(side.id.clone())
			fields['label'] = json2.Any(side.label or { '' })
		}
	}
	return json2.Any(fields).str()
}
