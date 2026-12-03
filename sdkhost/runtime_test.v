module sdkhost

import math
import sync.arc

struct FixtureState {
mut:
	settings           map[string]string
	selections         []Range
	documents          []Document
	selection_calls    int
	document_calls     int
	apply_calls        int
	stale_attempts     int
	fatal              ?ErrorKind
	versions           []u64
	edits              [][]TextEdit
	closed             int
	releases           []ResourceKind
	requests           []WireRequest
	websocket_requests []WireWebSocketRequest
	process_commands   []Command
	process_scopes     []MaybeProjectId
	process_options    []ProcessOptions
	stream_chunks      []BodyChunk
	stream_reads       int
	last_diagnostics   []WireDiagnostic
	menus              []StatusMenuEntry
	content_tabs       []ContentTab
	diffs              []FileDiff
	run_targets        []PluginRunTargetWithOverrides
	events             []string
}

struct MaybeProjectId {
	value ?ProjectRes
}

struct Fixture implements Drop {
	gate   chan FixtureState
	marker arc.Atomic[bool]
}

fn (mut f Fixture) drop() {
	_ := <-f.gate
	f.gate.close()
	f.marker.store(true)
	f.marker.drop()
}

struct FixtureContext implements Drop {
	owner arc.Arc[Fixture]
}

fn (c &FixtureContext) name() string { return 'SDK fixture' }

fn (mut c FixtureContext) drop() { c.owner.drop() }

fn fixture_gate(context &HostContext) chan FixtureState {
	if context is FixtureContext { return context.owner.get().gate }
	panic('unexpected host context')
}

fn fixture_api(gate chan FixtureState, marker arc.Atomic[bool]) HostApi {
	return HostApi{
		context:                            FixtureContext{ owner: arc.new(Fixture{ gate: gate, marker: marker }) }
		setting:                            fixture_setting
		project_of:                         fixture_project_of
		invoking_project:                   fixture_invoking_project
		projects:                           fixture_projects
		project_root:                       fixture_root
		invocation_project:                 fixture_invocation_project
		invocation_editor:                  fixture_invocation_editor
		invocation_selected_paths:          fixture_selected_paths
		editor_selections:                  fixture_selections
		editor_document:                    fixture_document
		editor_apply:                       fixture_apply
		websocket_connect:                  fixture_websocket_connect
		websocket_close:                    fixture_websocket_close
		websocket_id:                       fixture_websocket_id
		fetch:                              fixture_fetch
		fetch_stream:                       fixture_fetch_stream
		response_stream_status:             fixture_stream_status
		response_stream_headers:            fixture_stream_headers
		response_stream_read:               fixture_stream_read
		response_stream_close:              fixture_stream_close
		ipc_connect:                        fixture_ipc_connect
		begin_loopback:                     fixture_loopback
		begin_task:                         fixture_begin_task
		start:                              fixture_start
		start_stream:                       fixture_start_stream
		run_command:                        fixture_run_command
		run_captured:                       fixture_run_captured
		publish_diagnostics:                fixture_publish
		problems:                           fixture_problems
		set_status_item_menu:               fixture_menu
		open_content_tab:                   fixture_tab
		open_file_diff:                     fixture_diff
		register_run_target_with_overrides: fixture_run_target
		subscribe:                          fixture_subscribe
		unsubscribe:                        fixture_unsubscribe
		release_resource:                   fixture_release
	}
}

fn fixture_setting(context &HostContext, key &string) ?string {
	gate := fixture_gate(context)
	state := <-gate
	if *key !in state.settings {
		gate <- state
		return none
	}
	result := state.settings[*key].clone()
	gate <- state
	return result
}

fn fixture_project_of(_ &HostContext, path &string) ?ProjectRes {
	if *path == 'missing' { return none }
	return ProjectRes(11)
}

fn fixture_invoking_project(_ &HostContext) ?ProjectRes { return ProjectRes(11) }

fn fixture_projects(_ &HostContext) ![]ProjectRes { return [ProjectRes(11), ProjectRes(12)] }

fn fixture_root(_ &HostContext, project ProjectRes) !string { return '/project/${u64(project)}' }

fn fixture_invocation_project(_ &HostContext, _ InvocationRef) ?ProjectRes { return ProjectRes(11) }

fn fixture_invocation_editor(_ &HostContext, _ InvocationRef) ?EditorRes { return EditorRes(22) }

fn fixture_selected_paths(_ &HostContext, _ InvocationRef) []string {
	return ['/a'.to_owned(), '/b'.to_owned()]
}

fn fixture_selections(context &HostContext, _ EditorRes) ![]Range {
	gate := fixture_gate(context)
	mut state := <-gate
	state.selection_calls++
	result := state.selections.clone()
	gate <- state
	return result
}

fn fixture_document(context &HostContext, _ EditorRes) !Document {
	gate := fixture_gate(context)
	mut state := <-gate
	index := if state.document_calls < state.documents.len {
		state.document_calls
	} else {
		state.documents.len - 1
	}
	state.document_calls++
	result := state.documents[index].clone()
	gate <- state
	return result
}

fn fixture_apply(context &HostContext, _ EditorRes, version u64, edits &[]TextEdit) !u64 {
	gate := fixture_gate(context)
	mut state := <-gate
	state.apply_calls++
	state.versions << version
	state.edits << edits.clone()
	stale := state.apply_calls <= state.stale_attempts
	fatal := state.fatal
	gate <- state
	if failure := fatal { return WireError{ kind: failure, message: 'fixture failure' } }
	if stale { return WireError{ kind: .stale } }
	return version + 1
}

fn fixture_release(context &HostContext, kind ResourceKind, _ u64) {
	gate := fixture_gate(context)
	mut state := <-gate
	state.releases << kind
	gate <- state
}

fn fixture_websocket_connect(context &HostContext, project ProjectRes, request &WireWebSocketRequest) !WebSocketRes {
	assert u64(project) == 11
	gate := fixture_gate(context)
	mut state := <-gate
	state.websocket_requests << request.clone()
	gate <- state
	return WebSocketRes(33)
}

fn fixture_websocket_id(_ &HostContext, resource WebSocketRes) u64 { return u64(resource) }

fn fixture_websocket_close(context &HostContext, _ WebSocketRes) ! {
	gate := fixture_gate(context)
	mut state := <-gate
	state.closed++
	gate <- state
}

fn fixture_fetch(context &HostContext, request &WireRequest) !WireHttpResponse {
	gate := fixture_gate(context)
	mut state := <-gate
	state.requests << request.clone()
	gate <- state
	return WireHttpResponse{
		status:  207
		headers: [
			WireHeader{ name: 'x'.to_owned(), value: 'one'.to_owned() },
			WireHeader{ name: 'x'.to_owned(), value: 'two'.to_owned() },
		]
		body:    [u8(0), 255, 65]
	}
}

fn fixture_fetch_stream(context &HostContext, request &WireRequest) !ResponseStreamRes {
	gate := fixture_gate(context)
	mut state := <-gate
	state.requests << request.clone()
	gate <- state
	return ResponseStreamRes(44)
}

fn fixture_stream_status(_ &HostContext, _ ResponseStreamRes) u16 { return 200 }

fn fixture_stream_headers(_ &HostContext, _ ResponseStreamRes) []WireHeader {
	return [WireHeader{ name: 'content-type'.to_owned(), value: 'text/event-stream'.to_owned() }]
}

fn fixture_stream_read(context &HostContext, _ ResponseStreamRes, max_bytes u32, _ u32) !BodyChunk {
	assert max_bytes == 64 << 10
	gate := fixture_gate(context)
	mut state := <-gate
	assert state.stream_reads < state.stream_chunks.len
	result := state.stream_chunks[state.stream_reads].clone()
	state.stream_reads++
	gate <- state
	return result
}

fn fixture_stream_close(context &HostContext, _ ResponseStreamRes) {
	gate := fixture_gate(context)
	mut state := <-gate
	state.closed++
	gate <- state
}

fn fixture_ipc_connect(_ &HostContext, _ &string) !ConnectionRes { return ConnectionRes(55) }

fn fixture_loopback(_ &HostContext, _ &string) !LoopbackRes { return LoopbackRes(66) }

fn fixture_begin_task(_ &HostContext, _ &string, _ bool) TaskRes { return TaskRes(77) }

fn remember_command(context &HostContext, command &Command, project ?ProjectRes, options ?ProcessOptions) {
	gate := fixture_gate(context)
	mut state := <-gate
	state.process_commands << command.clone()
	state.process_scopes << MaybeProjectId{ value: project }
	if opts := options { state.process_options << opts }
	gate <- state
}

fn fixture_start(context &HostContext, command &Command, project ?ProjectRes) !ChildRes {
	remember_command(context, command, project, none)
	return ChildRes(88)
}

fn fixture_start_stream(context &HostContext, command &Command, project ?ProjectRes, options ?ProcessOptions) !ChildRes {
	remember_command(context, command, project, options)
	return ChildRes(88)
}

fn fixture_run_command(context &HostContext, command &Command, project ?ProjectRes, _ &MaybeString) !ProcessOutput {
	remember_command(context, command, project, none)
	return ProcessOutput{ status: 0, stdout: 'ok'.to_owned() }
}

fn fixture_run_captured(context &HostContext, command &Command, project ?ProjectRes, _ &MaybeString, options ?ProcessOptions) !ProcessOutput {
	remember_command(context, command, project, options)
	return ProcessOutput{ status: none, stderr: 'signal'.to_owned() }
}

fn fixture_publish(context &HostContext, _ &string, diagnostics &[]WireDiagnostic) ! {
	gate := fixture_gate(context)
	mut state := <-gate
	state.last_diagnostics = diagnostics.clone()
	gate <- state
}

fn fixture_problems(context &HostContext, _ &MaybeString) ![]WireFileProblems {
	gate := fixture_gate(context)
	state := <-gate
	diagnostics := state.last_diagnostics.clone()
	gate <- state
	return [WireFileProblems{ path: '/doc'.to_owned(), source: 'server'.to_owned(), diagnostics: diagnostics }]
}

fn fixture_menu(context &HostContext, _ &string, _ &StatusItem, menu &[]StatusMenuEntry) ! {
	gate := fixture_gate(context)
	mut state := <-gate
	state.menus = wit_status_menu(menu)
	gate <- state
}

fn fixture_tab(context &HostContext, tab &ContentTab) ! {
	gate := fixture_gate(context)
	mut state := <-gate
	state.content_tabs << tab.clone()
	gate <- state
}

fn fixture_diff(context &HostContext, diff &FileDiff, _ &MaybeString) ! {
	gate := fixture_gate(context)
	mut state := <-gate
	state.diffs << diff.clone()
	gate <- state
}

fn fixture_run_target(context &HostContext, _ ProjectRes, target &PluginRunTargetWithOverrides) ! {
	gate := fixture_gate(context)
	mut state := <-gate
	state.run_targets << target.clone()
	gate <- state
}

fn fixture_subscribe(context &HostContext, name &string) ! {
	gate := fixture_gate(context)
	mut state := <-gate
	state.events << name.clone()
	gate <- state
}

fn fixture_unsubscribe(context &HostContext, name &string) {
	fixture_subscribe(context, name) or { panic(err) }
}

fn test_error_variants_and_unavailable_adapter() {
	for kind in [ErrorKind.denied, .stale, .not_found, .invalid, .cancelled, .failed] {
		wire := WireError{ kind: kind, message: 'detail'.to_owned() }
		native := error_in(&wire)
		assert native.kind == kind
		assert native.message == if kind in [.stale, .cancelled] { '' } else { 'detail' }
	}
	mut client := new_client(HostApi{})
	key := 'x'
	client.storage_get(&key) or {
		assert err is Error
		assert err.kind == .failed
		assert err.msg().contains('storage_get is unavailable')
		client.drop()
		return
	}
	assert false
}

fn test_command_builders_keep_owned_argument_and_environment_order() {
	program := 'tool'.to_owned()
	first := 'first'.to_owned()
	values := ['second'.to_owned(), 'third'.to_owned()]
	name := 'NEW_VAR'.to_owned()
	value := 'one'.to_owned()
	command := new_command(&program).arg(&first).with_args(&values).with_env(&name, &value).with_env(&name, &value)
	assert command.program == 'tool'
	assert command.args == ['first', 'second', 'third']
	assert command.env == [Pair{'NEW_VAR', 'one'}, Pair{'NEW_VAR', 'one'}]
	assert program == 'tool' && values == ['second', 'third']
	mut clone := command.clone()
	clone.args[0] = 'changed'.to_owned()
	clone.env[0].value = 'changed'.to_owned()
	assert command.args[0] == 'first' && command.env[0].value == 'one'
}

fn test_typed_settings_preserve_exact_rust_parsing() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{
		settings: {
			't':         'true'.to_owned()
			'f':         'false'.to_owned()
			'wrong':     '1'.to_owned()
			'space':     ' true'.to_owned()
			's':         '"a\\n\\ud83d\\ude00\\q"'.to_owned()
			'number':    '-1.25e2'.to_owned()
			'overflow':  '1e400'.to_owned()
			'underflow': '-1e-4000'.to_owned()
			'null':      'null'.to_owned()
			'quoted':    '"3"'.to_owned()
		}
	}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	for key in ['t', 'f'] {
		assert (client.setting_bool(&key) or { panic('missing boolean') }) == (key == 't')
	}
	for key in ['missing', 'wrong', 'space', 'null', 'quoted'] {
		assert client.setting_bool(&key) == none
	}
	string_key := 's'
	assert (client.setting_string(&string_key) or { panic('missing string') }) == 'a\n😀q'
	number_key := 'number'
	assert (client.setting_number(&number_key) or { panic('missing number') }) == -125.0
	overflow := 'overflow'
	assert math.is_inf(client.setting_number(&overflow) or { 0.0 }, 1)
	underflow := 'underflow'
	assert math.signbit(client.setting_number(&underflow) or { 1.0 })
	for key in ['missing', 'null', 'quoted', 'space'] {
		assert client.setting_number(&key) == none
	}
	client.drop()
	assert marker.load()
}

fn test_rust_float_grammar_and_extremes() {
	for value in ['', ' ', '1 ', ' 1', '1_0', '0x1', '1e', '.', '+', '1.0x', '\t2'] {
		assert parse_rust_float(&value) == none
	}
	for value in ['1.', '.5', '+1.5', '-0', '1E+2', '1e-2'] {
		assert parse_rust_float(&value) != none
	}
	positive := '1e400'
	negative := '-1e400'
	tiny := '-1e-4000'
	nan := '-NaN'
	assert math.is_inf(parse_rust_float(&positive) or { 0.0 }, 1)
	assert math.is_inf(parse_rust_float(&negative) or { 0.0 }, -1)
	assert math.signbit(parse_rust_float(&tiny) or { 1.0 })
	assert math.is_nan(parse_rust_float(&nan) or { 1.0 })
}

fn test_unescape_json_keeps_sdk_permissive_edges() {
	for input, expected in {
		'\\q':            'q'
		'x\\':            'x'
		'\\u0041':        'A'
		'\\u12':          '\u0012'
		'\\uZZZZ':        '�'
		'\\ud83d\\ude00': '😀'
		'\\ud800':        '�'
		'\\udc00':        '�'
		'\\b\\f':         '\b\f'
	} {
		assert unescape_json(&input) == expected
	}
}

struct PrefixTransform {
mut:
	calls []string
}

fn (mut transform PrefixTransform) transform(text &string) string {
	transform.calls << text.clone()
	return '[' + *text + ']'
}

struct IdentityTransform {}

fn (_ IdentityTransform) transform(text &string) string { return text.clone() }

fn get_editor(client &Client) TextEditor {
	token := InvocationRef(1)
	invocation := new_invocation(client, &token)
	assert invocation.selected_paths() == ['/a', '/b']
	return invocation.editor() or { panic('missing editor') }
}

fn test_transform_retries_once_with_new_document_and_original_selections() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{
		selections:     [
			Range{ start: Position{0, 1}, end: Position{0, 3} },
			Range{ start: Position{0, 4}, end: Position{0, 4} },
		]
		documents:      [Document{ version: 7, text: 'a😀b'.to_owned() },
			Document{ version: 9, text: 'axxb'.to_owned() }]
		stale_attempts: 1
	}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	mut editor := get_editor(&client)
	mut transform := PrefixTransform{}
	assert (editor.transform_selections(mut transform) or { panic(err) }) == 10
	assert transform.calls == ['😀', '', 'xx', '']
	state := <-gate
	assert state.selection_calls == 1 && state.document_calls == 2 && state.apply_calls == 2
	assert state.versions == [u64(7), 9]
	assert state.edits[0][0].text == '[😀]' && state.edits[1][0].text == '[xx]'
	gate <- state
	editor.drop()
	client.drop()
	assert marker.load()
}

fn test_transform_returns_second_stale_without_third_attempt() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{ selections: [Range{}], documents: [Document{ version: 1, text: ''.to_owned() }], stale_attempts: 5 }
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	mut editor := get_editor(&client)
	mut transform := PrefixTransform{}
	mut rejected := false
	editor.transform_selections(mut transform) or {
		rejected = true
		assert err is Error && err.kind == .stale
	}
	assert rejected
	state := <-gate
	assert state.apply_calls == 2 && state.document_calls == 2
	gate <- state
	editor.drop()
	client.drop()
	assert marker.load()
}

fn test_transform_propagates_non_stale_error_and_applies_empty_changes() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{ selections: [Range{ end: Position{0, 1} }], documents: [Document{ version: 1, text: 'a'.to_owned() }], fatal: .denied }
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	mut editor := get_editor(&client)
	mut transform := IdentityTransform{}
	mut rejected := false
	editor.transform_selections(mut transform) or {
		rejected = true
		assert err is Error && err.kind == .denied
	}
	assert rejected
	state := <-gate
	assert state.apply_calls == 1 && state.document_calls == 1 && state.edits[0].len == 0
	gate <- state
	editor.drop()
	client.drop()
	assert marker.load()
}

fn test_transform_rejects_nonexistent_line_before_callback_or_edit() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{ selections: [Range{ start: Position{2, 0}, end: Position{2, 1} }], documents: [Document{ version: 1, text: 'a'.to_owned() }] }
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	mut editor := get_editor(&client)
	mut transform := PrefixTransform{}
	mut rejected := false
	editor.transform_selections(mut transform) or {
		rejected = true
		assert err is Error && err.kind == .invalid
	}
	assert rejected
	assert transform.calls.len == 0
	state := <-gate
	assert state.apply_calls == 0
	gate <- state
	editor.drop()
	client.drop()
	assert marker.load()
}

fn test_document_utf16_clamping_reverse_ranges_and_empty_last_line() {
	doc := Document{ text: 'a😀b\r\nlast\n'.to_owned() }
	assert (doc.text_in(Range{ start: Position{0, 3}, end: Position{0, 1} }) or { panic('range') }) == '😀'
	assert (text_offset(&doc.text, Position{0, 2}) or { -1 }) == 5
	assert (text_offset(&doc.text, Position{0, 99}) or { -1 }) == 7
	assert (text_offset(&doc.text, Position{2, 0}) or { -1 }) == doc.text.len
	assert text_offset(&doc.text, Position{3, 0}) == none
}

fn test_diagnostics_roundtrip_preserves_related_messages_tags_and_optionals() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	path := '/doc'
	diagnostic := Diagnostic{ range: Range{ start: Position{3, 65535}, end: Position{4, 0} }, severity: .hint, message: 'message'.to_owned(), code: ''.to_owned(), source: none, unnecessary: true, deprecated: true, related: [RelatedInformation{ location: Location{ path: '/other'.to_owned(), range: Range{} }, message: 'explanation'.to_owned() }] }
	items := [diagnostic.clone()]
	client.publish_diagnostics(&path, &items) or { panic(err) }
	problems := client.problems(&MaybeString{}) or { panic(err) }
	assert problems[0].diagnostics[0] == diagnostic
	state := <-gate
	assert state.last_diagnostics[0].tags == ['unnecessary', 'deprecated']
	gate <- state
	mut wire := diagnostic_to(&diagnostic)
	wire.tags << 'future'.to_owned()
	wire.related[0].message = 'changed'.to_owned()
	assert diagnostic.related[0].message == 'explanation'
	assert diagnostic_in(&wire).related[0].message == 'changed'
	client.drop()
	assert marker.load()
}

fn test_http_and_websocket_headers_preserve_duplicates_and_empty_body() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	request := HttpRequest{
		method:     'POST'.to_owned()
		url:        'https://example.test'.to_owned()
		headers:    [
			Pair{'X', 'a'},
			Pair{'X', 'b'},
		]
		body:       []u8{}
		timeout_ms: 0
	}
	response := client.fetch(&request) or { panic(err) }
	assert response.status == 207 && response.headers == [Pair{'x', 'one'}, Pair{'x', 'two'}] && response.body == [
		u8(0),
		255,
		65,
	]
	mut project := client.invoking_project() or { panic('project') }
	socket_request := WebSocketRequest{ url: 'wss://example.test'.to_owned(), headers: request.headers.clone(), subprotocol: ''.to_owned() }
	mut socket := websocket_connect(&project, &socket_request) or { panic(err) }
	assert socket.id() == 33
	state := <-gate
	assert state.requests[0].headers == [WireHeader{'X', 'a'}, WireHeader{'X', 'b'}]
	assert state.requests[0].body != none && state.requests[0].timeout_ms == ?u32(0)
	assert state.websocket_requests[0].subprotocol == ''
	gate <- state
	socket.drop()
	project.drop()
	client.drop()
	assert marker.load()
}

fn test_resources_retain_context_and_drop_each_resource_once() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	mut project := client.invoking_project() or { panic('project') }
	mut socket := websocket_connect(&project, &WebSocketRequest{}) or { panic(err) }
	mut response := client.fetch_stream(&HttpRequest{}) or { panic(err) }
	name := '/socket'
	mut connection := client.ipc_connect(&name) or { panic(err) }
	mut loopback := client.begin_loopback(&name) or { panic(err) }
	mut task := client.begin_task(&name, true)
	mut child := client.start(&Command{}, none) or { panic(err) }
	mut editor := get_editor(&client)
	client.drop()
	assert !marker.load()
	assert (project.root() or { panic(err) }) == '/project/11'
	socket.drop()
	socket.drop()
	response.drop()
	connection.drop()
	loopback.drop()
	task.drop()
	child.drop()
	editor.drop()
	state := <-gate
	assert state.closed == 1
	assert state.releases == [ResourceKind.websocket, .response_stream, .connection, .loopback,
		.task, .child, .editor]
	gate <- state
	assert !marker.load()
	project.drop()
	assert marker.load()
}

fn test_project_lists_and_borrowed_invocation_return_independent_owners() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	mut projects := client.projects() or { panic(err) }
	assert projects.len == 2
	assert (projects[0].root() or { panic(err) }) == '/project/11'
	assert (projects[1].root() or { panic(err) }) == '/project/12'
	missing := 'missing'
	assert client.project_of(&missing) == none
	token := InvocationRef(9)
	invocation := new_invocation(&client, &token)
	mut selected := invocation.project() or { panic('project') }
	assert (selected.root() or { panic(err) }) == '/project/11'
	for i in 0 .. projects.len { projects[i].drop() }
	state := <-gate
	assert state.releases == [ResourceKind.project, .project]
	gate <- state
	client.drop()
	assert !marker.load()
	selected.drop()
	assert marker.load()
}

fn test_process_optional_scope_and_options_remain_distinct() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	mut project := client.invoking_project() or { panic('project') }
	command := Command{ program: 'tool'.to_owned(), args: ['a'.to_owned()], env: [Pair{'X', 'Y'}] }
	_ := client.run_command(&command, none, &MaybeString{}) or { panic(err) }
	output := client.run_captured(&command, &project, &MaybeString{ value: ''.to_owned() }, ProcessOptions{ max_output_bytes: 0, buffer_bytes: 4096 }) or { panic(err) }
	assert output.status == none
	state := <-gate
	assert state.process_commands == [command.clone(), command.clone()]
	assert state.process_scopes[0].value == none && state.process_scopes[1].value == ?ProjectRes(ProjectRes(11))
	assert state.process_options == [ProcessOptions{ max_output_bytes: 0, buffer_bytes: 4096 }]
	gate <- state
	project.drop()
	client.drop()
	assert marker.load()
}

fn test_cross_client_resources_are_rejected_before_host_calls() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{}
	marker := arc.new_atomic(false)
	mut first := new_client(fixture_api(gate, marker.clone()))
	mut project := first.invoking_project() or { panic('project') }
	mut other := new_client(HostApi{})
	other.run_command(&Command{}, &project, &MaybeString{}) or { assert err is Error && err.kind == .invalid }
	other.start_stream(&Command{}, &project, none) or { assert err is Error && err.kind == .invalid }
	other.register_run_target_with_overrides(&project, &PluginRunTargetWithOverrides{}) or { assert err is Error && err.kind == .invalid }
	other.drop()
	project.drop()
	first.drop()
	assert marker.load()
}

fn test_menu_content_and_run_target_conversion_fields() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	menu := [StatusMenuEntry(StatusMenuHeader{ label: 'Group'.to_owned() }), StatusMenuSeparator{},
		StatusMenuAction{ label: 'Run'.to_owned(), description: ''.to_owned(), command: 'cmd'.to_owned(), argument: none }]
	id := 'status'
	client.set_status_item_menu(&id, &StatusItem{ text: 'text'.to_owned() }, &menu) or { panic(err) }
	tab := ContentTab{ key: 'key'.to_owned(), title: 'title'.to_owned(), file_name: ''.to_owned(), language: none, content: 'text'.to_owned(), read_only: true, actions: [ContentAction{ id: 'save'.to_owned(), label: 'Save'.to_owned(), icon: none, primary: true, save: true }] }
	client.open_content_tab(&tab) or { panic(err) }
	diff := FileDiff{ left: none, right: ''.to_owned(), left_label: ''.to_owned(), right_label: none, title: 'Added'.to_owned() }
	client.open_file_diff(&diff, &MaybeString{}) or { panic(err) }
	mut project := client.invoking_project() or { panic('project') }
	target := PluginRunTargetWithOverrides{
		id:             'target'.to_owned()
		name:           'Target'.to_owned()
		program:        'wrapper'.to_owned()
		args:           ['x'.to_owned()]
		workdir_args:   ['-C'.to_owned()]
		container_root: none
		commands:       [
			PluginCommandOverride{ name: 'a'.to_owned(), args: ['1'.to_owned()], workdir_args: none },
			PluginCommandOverride{ name: 'b'.to_owned(), args: ['2'.to_owned()], workdir_args: []string{} },
		]
	}
	client.register_run_target_with_overrides(&project, &target) or { panic(err) }
	client.subscribe(.watched_files_changed) or { panic(err) }
	client.unsubscribe(.document_changed)
	state := <-gate
	assert state.menus == menu
	assert state.content_tabs[0] == tab && state.diffs[0] == diff && state.run_targets[0] == target
	assert state.events == ['watched-files-changed', 'document-changed']
	gate <- state
	project.drop()
	client.drop()
	assert marker.load()
}

fn test_event_conversion_keeps_variants_and_unknown_action_sources() {
	wire := WireEvent(WireActionPerformed{ action: 'a'.to_owned(), title: 'A'.to_owned(), source: 'pen'.to_owned(), shortcut: ''.to_owned() })
	converted := event(&wire)
	assert converted is ActionPerformed && converted.source == .other && converted.shortcut == ?string('')
	focused := WireEvent(EditorFocused{ path: none })
	result := event(&focused)
	assert result is EditorFocused && result.path == none
}

fn test_additive_event_decoding_preserves_u64_and_malformed_payloads() {
	kind := 'document-changed'
	data := '{"path":"a","project":"/p","baseVersion":9007199254740993,"version":18446744073709551615,"changes":[{"from":1,"to":3,"insert":"😀"}],"ignored":1e9999}'
	converted := event_from_other(&kind, &data)
	assert converted is DocumentChanged
	assert converted.base_version == 9007199254740993 && converted.version == ~u64(0)
	assert converted.changes[0].insert == '😀'
	for malformed in ['{}', '{"path":"a","baseVersion":1.0,"version":2,"changes":[]}',
		'{"path":"a","path":"b","baseVersion":1,"version":2,"changes":[]}',
		'{"path":"a","baseVersion":-1,"version":2,"changes":[]}',
		'{"path":"a","baseVersion":1,"version":2,"changes":[{"from":4294967296,"to":1,"insert":"a"}]}'] {
		value := event_from_other(&kind, &malformed)
		assert value is OtherEvent && value.kind == kind && value.data == malformed
	}
	unknown := 'future'
	payload := '{"x":1}'
	value := event_from_other(&unknown, &payload)
	assert value is OtherEvent && value.data == payload
}

fn test_files_and_websocket_events_distinguish_optional_generation() {
	watch := 'watched-files-changed'
	body := '{"project":"/p","generation":0,"created":["a"],"modified":[],"removed":[]}'
	value := event_from_other(&watch, &body)
	assert value is WatchedFilesChanged && value.batch.generation == ?u64(0) && value.batch.project == ?string('/p')
	ready := 'websocket-ready'
	payload := '{"pluginId":"plugin","connection":18446744073709551615}'
	event := event_from_other(&ready, &payload)
	assert event is WebSocketReady && event.connection == ~u64(0)
	closed := 'project-closed'
	root := '"/project"'
	close_event := event_from_other(&closed, &root)
	assert close_event is ProjectClosed && close_event.path == '/project'
}

fn test_sse_parser_split_utf8_crlf_bom_ids_and_retry() {
	mut parser := SseParser{}
	first := '\ufeffdata: a\r'.bytes()
	assert parser.push(&first).len == 0
	second := '\ndata:b\r\n\r\nevent: delta\nid: 7\ndata: {"x":1}\n\n: comment\n\n'.bytes()
	events := parser.push(&second)
	assert events.len == 2 && events[0].data == 'a\nb' && events[0].event == 'message'
	assert events[1].event == 'delta' && events[1].id == ?string('7')
	third := 'data: next\rretry: +5\r\r'.bytes()
	next := parser.push(&third)
	assert next[0].id == ?string('7'), '${next}'
	assert next[0].retry == ?u32(5), '${next}'
	bytes := [u8(`d`), `a`, `t`, `a`, `:`, 0xe4, 0xbd, 0xa0, 0xe5]
	assert parser.push(&bytes).len == 0
	rest := [u8(0xa5), 0xbd, `\n`, `\n`]
	final := parser.push(&rest)
	assert final[0].data == '你好' && final[0].retry == none
}

fn test_sse_empty_events_invalid_retry_nul_id_and_lossy_bytes() {
	mut parser := SseParser{}
	ignored := 'event: ping\nretry: 5\n\nfoo: bar\n\n'.bytes()
	assert parser.push(&ignored).len == 0
	payload := 'data\nid: good\nid: bad\0id\nretry: 1x\n\n'.bytes()
	events := parser.push(&payload)
	assert events[0].data == '' && events[0].event == 'message' && events[0].retry == none && events[0].id == ?string('good')
	broken := [u8(`d`), `a`, `t`, `a`, `:`, 0xf0, 0x9f, 0x92, `\n`, `\n`]
	assert parser.push(&broken)[0].data == '�'
}

fn test_sse_stream_timeout_queue_completion_and_owned_response() {
	gate := chan FixtureState{cap: 1}
	gate <- FixtureState{
		stream_chunks: [BodyChunk{ bytes: []u8{}, done: false },
			BodyChunk{ bytes: 'data: one\n\ndata: two\n\nunfinished'.bytes(), done: true }]
	}
	marker := arc.new_atomic(false)
	mut client := new_client(fixture_api(gate, marker.clone()))
	response := client.fetch_stream(&HttpRequest{}) or { panic(err) }
	mut stream := response.events()
	client.drop()
	assert !marker.load()
	assert stream.response().status() == 200
	assert stream.response().headers()[0].value == 'text/event-stream'
	assert (stream.next(10) or { panic(err) }).value == none && !stream.is_done()
	first := (stream.next(10) or { panic(err) }).value or { panic('first') }
	assert first.data == 'one'
	assert !stream.is_done()
	second := (stream.next(10) or { panic(err) }).value or { panic('second') }
	assert second.data == 'two'
	assert stream.is_done() && (stream.next(10) or { panic(err) }).value == none
	state := <-gate
	assert state.stream_reads == 2
	gate <- state
	stream.drop()
	assert marker.load()
}
