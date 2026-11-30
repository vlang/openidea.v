module pluginruntime

import x.json2

fn optional_string_json(value ?string) string {
	if text := value { return json2.encode(text) }
	return 'null'
}

fn optional_u64_json(value ?u64) string {
	if number := value { return number.str() }
	return 'null'
}

fn optional_int_json(value ?int) string {
	if number := value { return number.str() }
	return 'null'
}

fn action_source_name(value ActionSource) string {
	return match value {
		.keyboard { 'keyboard' }
		.menu { 'menu' }
		.toolbar { 'toolbar' }
		.context_menu { 'context-menu' }
		.search { 'search' }
		.other { 'other' }
	}
}

fn input_mode_json(value &InputMode) string {
	return '{"path":${json2.encode(value.path)},"mode":${json2.encode(value.mode)},"sub":${optional_string_json(value.sub)}}'
}

fn document_changed_json(value &DocumentChanged) string {
	mut changes := []string{}
	for change in value.changes {
		changes << '{"from":${change.from},"to":${change.to},"insert":${json2.encode(change.insert)}}'
	}
	return '{"path":${json2.encode(value.path)},"project":${optional_string_json(value.project)},"baseVersion":${value.base_version},"version":${value.version},"changes":[${changes.join(',')}]}'
}

fn websocket_ready_json(value &WebsocketReady) string {
	return '{"pluginId":${json2.encode(value.plugin_id)},"connection":${value.connection}}'
}

fn run_exited_json(value &RunExited) string {
	return '{"id":${json2.encode(value.id)},"config":${json2.encode(value.config)},"status":${optional_int_json(value.status)},"killed":${value.killed}}'
}

fn terminal_exited_json(value &TerminalExited) string {
	return '{"id":${json2.encode(value.id)},"key":${json2.encode(value.key)},"status":${optional_int_json(value.status)},"closed":${value.closed}}'
}

fn content_tab_action_json(value &ContentTabAction) string {
	return '{"requestId":${json2.encode(value.request_id)},"key":${json2.encode(value.key)},"action":${json2.encode(value.action)},"content":${json2.encode(value.content)}}'
}

fn files_changed_json(value &FilesChanged) string {
	return '{"project":${optional_string_json(value.project)},"generation":${optional_u64_json(value.generation)},"created":${json2.encode(value.created)},"modified":${json2.encode(value.modified)},"removed":${json2.encode(value.removed)}}'
}
