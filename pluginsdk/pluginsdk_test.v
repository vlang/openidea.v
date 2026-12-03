module pluginsdk

import os
import sdkhost

fn sample_range() sdkhost.Range {
	return sdkhost.Range{ start: sdkhost.Position{ line: 3, character: 5 }, end: sdkhost.Position{ line: 7, character: 11 } }
}

fn sample_doc() Document {
	return Document{ path: '/work/main.lang', language: 'lang', version: 9876543210, text: 'α🙂\nvalue' }
}

fn sample_location() sdkhost.Location {
	return sdkhost.Location{ path: '/work/declaration.lang', range: sample_range() }
}

fn sample_edit() sdkhost.TextEdit {
	return sdkhost.TextEdit{ range: sample_range(), text: 'replacement🙂' }
}

fn sample_action() CodeAction {
	return CodeAction{ title: 'fix', kind: 'quickfix', preferred: true, edits: [FileEdit{ path: '/work/fix.lang', edits: [sample_edit()] }], data: '{"id":7}' }
}

fn sample_file_action() FileAction {
	return FileAction{
		title:      'rename'
		kind:       'refactor'
		preferred:  true
		operations: [
			FileOperation(CreateFile{ path: 'new', text: 'content', overwrite: true }),
			RenameFile{ from: 'old', to: 'new' },
			DeleteFile{ path: 'obsolete' },
		]
		edits:      [FileEdit{ path: 'new', edits: [sample_edit()] }]
		open:       'new'
		data:       '{"id":8}'
	}
}

fn sample_completion() CompletionItem {
	return CompletionItem{ label: 'call', detail: '', kind: .type_parameter, insert_text: 'call(${1:x})', snippet: true, replace: sample_range(), sort_text: '01', filter_text: 'call', documentation: '**documentation**', additional_edits: [sample_edit()] }
}

fn sample_run() RunConfiguration {
	return RunConfiguration{ id: 'run', name: 'Run this', program: 'v', args: ['run', 'main.v'], cwd: '/work', test: true, framework: 'vtest' }
}

fn sample_launch() LaunchConfiguration {
	return LaunchConfiguration{ config: sample_run(), env: [sdkhost.Pair{ key: 'EXAMPLE', value: 'value' }], debugger: AttachChildDebugger{ kind: 'native', command_contains: 'main' } }
}

fn all_exports() []Export {
	return [.run_target_validation, .run_anything, .run_configuration_completion, .injections,
		.language_features, .mcp, .run_configurations, .launch_configurations,
		.execution_configurations, .test_results, .providers, .views, .indexing, .semantic_tokens,
		.file_actions, .hover_actions, .completion_list, .search, .endpoints, .details, .diagnostics,
		.hover, .commit_checks, .inlay_hints, .syntax]
}

struct FixturePlugin {
	DefaultPlugin
mut:
	calls       []string
	events      []sdkhost.Event
	activations int
}

fn fixture_plugin() FixturePlugin { return FixturePlugin{} }

fn increment_retained_plugin(mut p FixturePlugin) int {
	p.activations++
	return p.activations
}

fn assert_required_interfaces[T]() {
	$if T !is Plugin {
		$compile_error('fixture must implement required Plugin.run_command')
	}
	$if T !is McpProvider {
		$compile_error('fixture must implement required McpProvider.call')
	}
}

fn test_required_interfaces_and_generic_with_share_one_retained_owner() {
	assert_required_interfaces[FixturePlugin]()
	mut c := register_plugin[FixturePlugin](fixture_plugin, [.mcp])
	assert with_plugin[FixturePlugin, int](mut c, increment_retained_plugin) == 1
	assert with_plugin[FixturePlugin, int](mut c, increment_retained_plugin) == 2
	c.deactivate()
	assert with_plugin[FixturePlugin, int](mut c, increment_retained_plugin) == 1
}

fn (mut p FixturePlugin) activate(ctx &Context) ! {
	p.activations++
	p.calls << 'activate:${ctx.plugin_id}:${ctx.plugin_version}:${ctx.api_version}:${ctx.capabilities.join(',')}'
	if ctx.plugin_id == 'reject' { return sdkhost.Error{ kind: .denied, message: 'no grant' } }
}

fn (mut p FixturePlugin) run_command(id &string, ctx &sdkhost.Invocation, arg &sdkhost.MaybeString) !sdkhost.MaybeString {
	if *id == 'history' { return sdkhost.MaybeString{ value: p.calls.join('|') } }
	if *id == 'events' { return sdkhost.MaybeString{ value: '${p.events.len}' } }
	if *id == 'fail' { return sdkhost.Error{ kind: .cancelled } }
	paths := ctx.selected_paths()
	assert paths == ['/chosen/a', '/chosen/b']
	p.calls << 'run'
	return sdkhost.MaybeString{ value: if v := arg.value { v.clone() } else { none } }
}

fn (mut p FixturePlugin) handle_events(events &[]sdkhost.Event, _ctx &sdkhost.Invocation) {
	p.events = events.clone()
	p.calls << 'events'
}

fn (mut p FixturePlugin) call(tool &string, arguments &string, ctx &sdkhost.Invocation) !string {
	assert ctx.selected_paths() == ['/chosen/a', '/chosen/b']
	p.calls << 'mcp'
	return '${*tool}:${*arguments}'
}

fn verify_doc(d &Document) {
	assert *d == sample_doc()
}

fn (mut p FixturePlugin) completion(d &Document, pos sdkhost.Position, trigger &sdkhost.MaybeString) []CompletionItem {
	verify_doc(d)
	assert pos == sample_range().start
	assert (trigger.value or { panic('missing trigger') }) == '.'
	p.calls << 'completion'
	return [sample_completion(), CompletionItem{ label: 'plain', insert_text: 'plain' }]
}

fn (mut p FixturePlugin) completion_list(d &Document, pos sdkhost.Position, trigger &sdkhost.MaybeString) CompletionList {
	return CompletionList{ items: p.completion(d, pos, trigger), incomplete: true }
}

fn (mut p FixturePlugin) inline_completion(d &Document, pos sdkhost.Position) ?InlineSuggestion {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'inline'
	return InlineSuggestion{ insert_text: 'inline', replace: sample_range() }
}

fn (mut p FixturePlugin) code_actions(d &Document, selection sdkhost.Range) []CodeAction {
	verify_doc(d)
	assert selection == sample_range()
	p.calls << 'actions'
	return [sample_action()]
}

fn (mut p FixturePlugin) resolve_code_action(d &Document, action CodeAction) !CodeAction {
	verify_doc(d)
	assert action == sample_action()
	p.calls << 'resolve'
	return action
}

fn (mut p FixturePlugin) definition(d &Document, pos sdkhost.Position) []sdkhost.Location {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'definition'
	return [sample_location()]
}

fn (mut p FixturePlugin) line_markers(d &Document) []LineMarker {
	verify_doc(d)
	p.calls << 'markers'
	return [LineMarker{ line: 12, icon: 'implemented', tooltip: 'definition', target: sample_location() }]
}

fn (mut p FixturePlugin) index(d &IndexDocument) Edges {
	assert d.path == '/work/main.lang' && d.text == 'α🙂\nvalue'
	assert (d.symbols[0].container or { panic('missing container') }) == 'module'
	assert d.symbols[0].range == sample_range()
	p.calls << 'index'
	return Edges{ definitions: [Anchor{ key: 'def', range: sample_range() }], references: [Anchor{ key: 'ref', range: sample_range() }], aliases: [Alias{ prefix: 'local#', target: 'external#' }], markers: [Anchor{ key: 'mark', range: sample_range() }] }
}

fn (mut p FixturePlugin) semantic_tokens(d &Document) []SemanticToken {
	verify_doc(d)
	p.calls << 'tokens'
	return [SemanticToken{
		range:     sample_range()
		kind:      .enum_member
		modifiers: [
			.declaration,
			.default_library,
		]
	}]
}

fn (mut p FixturePlugin) diagnostics(d &Document) []sdkhost.Diagnostic {
	verify_doc(d)
	p.calls << 'diagnostics'
	return [sdkhost.Diagnostic{ range: sample_range(), severity: .warning, message: 'warning', source: 'provider' }]
}

fn (mut p FixturePlugin) hover(d &Document, pos sdkhost.Position) ?Hover {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'hover'
	return Hover{ markdown: '**hover**', range: sample_range() }
}

fn (mut p FixturePlugin) inlay_hints(d &Document, selection sdkhost.Range) []InlayHint {
	verify_doc(d)
	assert selection == sample_range()
	p.calls << 'inlay'
	return [InlayHint{ position: selection.start, label: ':Type', kind: .type_kind, tooltip: 'type name', padding_left: true, padding_right: true }]
}

fn (mut p FixturePlugin) file_actions(d &Document, selection sdkhost.Range) []FileAction {
	verify_doc(d)
	assert selection == sample_range()
	p.calls << 'files'
	return [sample_file_action()]
}

fn (mut p FixturePlugin) resolve_file_action(d &Document, action FileAction) !FileAction {
	verify_doc(d)
	assert action == sample_file_action()
	p.calls << 'resolve-file'
	return action
}

fn (mut p FixturePlugin) hover_actions(d &Document) []HoverAction {
	verify_doc(d)
	p.calls << 'hover-actions'
	return [HoverAction{ line: 4, start_line: 3, end_line: 8, icon: 'run', label: 'run test', tooltip: 'execute', command: 'test', argument: '{"id":9}' }]
}

fn (mut p FixturePlugin) highlights(language &string, text &string) []SyntaxToken {
	assert *language == 'lang' && *text == 'α🙂\nvalue'
	p.calls << 'syntax'
	return [SyntaxToken{ range: ByteRange{ start: 2, end: u64(4294967296) }, kind: .function_call }]
}

fn (mut p FixturePlugin) outline(language &string, text &string) []SyntaxSymbol {
	assert *language == 'lang' && *text == 'α🙂\nvalue'
	p.calls << 'outline'
	return [SyntaxSymbol{ name: 'item', detail: 'detail', kind: .type_alias, range: ByteRange{ start: 1, end: u64(4294967296) }, name_range: ByteRange{ start: 2, end: 9 }, parent: u64(4294967297) }]
}

fn (mut p FixturePlugin) syntax_folding(language &string, text &string) []SyntaxFold {
	assert *language == 'lang' && *text == 'α🙂\nvalue'
	p.calls << 'folding'
	return [SyntaxFold{ start_line: 1, end_line: 4, kind: .region },
		SyntaxFold{ start_line: 5, end_line: 8, kind: .comment },
		SyntaxFold{ start_line: 9, end_line: 12, kind: .imports }]
}

fn (mut p FixturePlugin) render(view &string, viewport &MaybeViewport, ctx &sdkhost.Invocation) !View {
	assert *view == 'view'
	assert (viewport.value or { panic('missing viewport') }) == Viewport{ first_row: 12, rows: 20 }
	assert ctx.selected_paths() == ['/chosen/a', '/chosen/b']
	p.calls << 'render'
	return View{
		toolbar: [Button{ id: 'go', label: 'Go', icon: 'run', enabled: true }]
		body:    BodyForm{
			fields: [Field{
				key:   'mode'
				label: 'Mode'
				value: ChoiceField{
					options:  [
						'one',
						'two',
					]
					selected: 'two'
				}
			}]
		}
		status:  'ready'
	}
}

fn (mut p FixturePlugin) handle(view &string, event ViewEvent, ctx &sdkhost.Invocation) ! {
	assert *view == 'view'
	assert ctx.selected_paths() == ['/chosen/a', '/chosen/b']
	assert event is FieldEvent
	if event is FieldEvent {
		assert event.key == 'mode' && event.value == 'one'
	}
	p.calls << 'view-event'
}

fn (mut p FixturePlugin) suggest(project &string, prefix &string, text &string) []RunAnythingItem {
	assert *project == '/work' && *prefix == 'task' && *text == 'task b'
	p.calls << 'suggest'
	return [RunAnythingItem{ label: 'build', detail: '', line: 'task build' }]
}

fn (mut p FixturePlugin) run(project &string, prefix &string, line &string) bool {
	assert *project == '/work' && *prefix == 'task' && *line == 'task build'
	p.calls << 'run-anything'
	return true
}

fn (mut p FixturePlugin) complete(project &string, config &string, field &string, text &string, caret u32) []RunConfigurationCompletionItem {
	assert *project == '/work' && *config == 'run' && *field == 'arguments' && *text == 'α flag' && caret == 2
	p.calls << 'config-completion'
	return [RunConfigurationCompletionItem{ label: 'flag', detail: 'description', insert: '--flag', replace_start: 2, replace_end: 6 }]
}

fn (mut p FixturePlugin) validate(project &string, target &string, launch &RunTargetLaunch) ! {
	assert *project == '/work' && *target == 'run'
	assert launch.program == 'v' && launch.cwd == '/work'
	p.calls << 'validate'
	if launch.operation == .test { return error('test target refused') }
}

fn (mut p FixturePlugin) run_configurations(project &string) []RunConfiguration {
	assert *project == '/work'
	p.calls << 'run-configs'
	return [sample_run()]
}

fn (mut p FixturePlugin) launch_configurations(project &string) []LaunchConfiguration {
	assert *project == '/work'
	p.calls << 'launch-configs'
	return [sample_launch(),
		LaunchConfiguration{ config: sample_run(), debugger: LaunchDebugger{ language: 'v' } }]
}

fn (mut p FixturePlugin) execution_configurations(project &string) []ExecutionConfiguration {
	assert *project == '/work'
	p.calls << 'execution-configs'
	return [ExecutionConfiguration{ launch: sample_launch(), output_mode: .pty },
		ExecutionConfiguration{ launch: LaunchConfiguration{ config: sample_run() }, output_mode: .pipes }]
}

fn (mut p FixturePlugin) select_tests(config &string, tests &[][]string) sdkhost.MaybeStrings {
	assert *config == 'run' && *tests == [['suite', 'case']]
	p.calls << 'select-tests'
	return sdkhost.MaybeStrings{ value: []string{} }
}

fn sample_test_events() []TestEvent {
	return [
		TestEvent(SuiteStarted{ id: 's', name: 'suite', location: sample_location() }),
		TestStarted{ id: 't', parent: 's', name: 'case', location: sample_location() },
		TestPassed{ id: 'pass', duration_ms: u32(0) },
		TestFailed{ id: 'fail', duration_ms: u32(100), message: 'failed', expected: '', actual: 'bad', location: sample_location() },
		TestSkipped{ id: 'skip', reason: 'unsupported' },
		TestOutput{ id: 't', text: 'output' },
		Extension{ kind: 'new-test-event', data: '{"future":true}' },
	]
}

fn (mut p FixturePlugin) parse(config &string, chunk &string) []TestEvent {
	assert *config == 'run' && *chunk == 'chunk\n'
	p.calls << 'parse'
	return sample_test_events()
}

fn (mut p FixturePlugin) search(category &string, query &string, limit u32, ctx &sdkhost.Invocation) !SearchPage {
	assert *category == 'symbols' && *query == 'main' && limit == 7
	assert ctx.selected_paths() == ['/chosen/a', '/chosen/b']
	p.calls << 'search'
	return SearchPage{
		items:    [
			SearchItem{ id: 'loc', title: 'location', description: '', target: sample_location() },
			SearchItem{ id: 'cmd', title: 'command', target: CommandTarget{ id: 'run', arg: '{"id":5}' } },
		]
		has_more: true
	}
}

fn (mut p FixturePlugin) endpoints(ctx &sdkhost.Invocation) ![]Endpoint {
	assert ctx.selected_paths() == ['/chosen/a', '/chosen/b']
	p.calls << 'endpoints'
	return [
		Endpoint{ method: 'GET', path: '/items', framework: 'web', handler: 'items', location: sample_location() },
		Endpoint{ path: '/any', framework: 'web', location: sample_location() },
	]
}

fn (mut p FixturePlugin) detail(view &string, key &string, ctx &sdkhost.Invocation) ![]DetailTab {
	assert *view == 'view' && *key == 'item'
	assert ctx.selected_paths() == ['/chosen/a', '/chosen/b']
	p.calls << 'detail'
	return [
		DetailTab{ id: 'message', label: 'Message', body: PaneMessage{ text: 'message' } },
		DetailTab{ id: 'text', label: 'Text', body: PaneText{ text: 'text' } },
		DetailTab{ id: 'log', label: 'Log', body: ProcessLog{ program: 'v', args: ['run'], toggles: [LogToggle{ id: 'verbose', label: 'Verbose', args: ['-v'] }] } },
	]
}

fn (mut p FixturePlugin) check(check &string, draft &sdkhost.CommitDraft, ctx &sdkhost.Invocation) ![]CommitProblem {
	assert *check == 'check' && draft.message == 'message'
	assert ctx.selected_paths() == ['/chosen/a', '/chosen/b']
	p.calls << 'commit'
	return [CommitProblem{ message: 'problem', location: sample_location() },
		CommitProblem{ message: 'general' }]
}

fn selected_paths(_context &sdkhost.HostContext, invocation sdkhost.InvocationRef) []string {
	assert invocation == sdkhost.InvocationRef(77)
	return ['/chosen/a', '/chosen/b']
}

fn fixture_client() sdkhost.Client {
	return sdkhost.new_client(sdkhost.HostApi{ invocation_selected_paths: selected_paths })
}

fn test_core_lifecycle_activation_errors_and_borrowed_invocations() {
	mut c := register_plugin[FixturePlugin](fixture_plugin, [.mcp])
	client := fixture_client()
	invocation := sdkhost.InvocationRef(77)
	assert !c.is_initialized()
	context := Context{
		plugin_id:      'reject'
		plugin_version: '2.0'
		api_version:    '1.19'
		capabilities:   [
			'project.read',
			'network',
		]
	}
	c.activate(&context) or {
		assert err is sdkhost.WireError
		assert err.msg().contains('no grant')
	}
	assert c.is_initialized()
	history := 'history'
	empty := sdkhost.MaybeString{}
	retained := c.run_command(&history, &client, &invocation, &empty)!
	assert retained.value? == 'activate:reject:2.0:1.19:project.read,network'
	id := 'echo'
	arg := sdkhost.MaybeString{ value: '' }
	result := c.run_command(&id, &client, &invocation, &arg)!
	assert result.value? == ''
	no_arg := c.run_command(&id, &client, &invocation, &empty)!
	assert no_arg.value == none
	fail := 'fail'
	c.run_command(&fail, &client, &invocation, &empty) or {
		assert err is sdkhost.WireError
		if err is sdkhost.WireError {
			assert err.kind == .cancelled
		}
	}
	events := [sdkhost.WireEvent(sdkhost.FileOpened{ path: '/opened' }),
		sdkhost.OtherEvent{ kind: 'future', data: '{"a":1}' }]
	c.handle_events(&events, &client, &invocation)
	events_id := 'events'
	received := c.run_command(&events_id, &client, &invocation, &empty)!
	assert received.value? == '2'
	tool := 'tool'
	arguments := '{"x":1}'
	assert c.mcp_call(&tool, &arguments, &client, &invocation)! == 'tool:{"x":1}'
	c.deactivate()
	assert !c.is_initialized()
	recreated := c.run_command(&history, &client, &invocation, &empty)!
	assert recreated.value? == ''
}

fn test_provider_dispatch_preserves_records_kinds_ranges_and_options() {
	mut c := register_plugin[FixturePlugin](fixture_plugin, all_exports())
	d := sample_doc()
	r := sample_range()
	trigger := sdkhost.MaybeString{ value: '.' }
	completions := c.completion(&d, r.start, &trigger)
	assert completions.len == 2
	expected_completion := sample_completion()
	assert completions[0] == completion_item_out(&expected_completion)
	assert completions[0].kind? == 'type-parameter'
	assert completions[0].detail? == ''
	assert completions[1].kind == none && completions[1].detail == none
	list := c.completion_list(&d, r.start, &trigger)
	assert list.incomplete && list.items == completions
	inline := c.inline_completion(&d, r.start)?
	assert inline.insert_text == 'inline' && inline.replace? == r
	actions := c.code_actions(&d, r)
	assert actions == [sample_action()]
	assert c.resolve_code_action(&d, &actions[0])! == sample_action()
	assert c.definition(&d, r.start) == [sample_location()]
	markers := c.line_markers(&d)
	assert markers[0].target? == sample_location()
	index := IndexDocument{ path: d.path.clone(), text: d.text.clone(), symbols: [IndexSymbol{ name: 'symbol', kind: 'function', container: 'module', range: r }] }
	edges := c.index_document(&index)
	assert edges.definitions[0].key == 'def' && edges.references[0].key == 'ref' && edges.markers[0].key == 'mark'
	assert edges.aliases[0] == Alias{ prefix: 'local#', target: 'external#' }
	tokens := c.semantic_tokens(&d)
	assert tokens[0] == WireSemanticToken{
		range:     r
		kind:      'enum-member'
		modifiers: [
			'declaration',
			'default-library',
		]
	}
	diagnostic := c.diagnostics(&d)
	assert diagnostic[0].message == 'warning'
	h := c.hover(&d, r.start)?
	assert h.markdown == '**hover**' && h.range? == r
	hints := c.inlay_hints(&d, r)
	assert hints[0].kind == 'type' && hints[0].padding_left && hints[0].padding_right
	files := c.file_actions(&d, r)
	assert file_action_in(&files[0]) == sample_file_action()
	assert c.resolve_file_action(&d, &files[0])! == files[0]
	hover_actions := c.hover_actions(&d)
	assert hover_actions[0].start_line == 3 && hover_actions[0].end_line == 8 && hover_actions[0].argument? == '{"id":9}'
	highlights := c.highlights(&d.language, &d.text)
	assert highlights == [WireSyntaxToken{ start: 2, end: 4294967295, kind: 'function-call' }]
	symbols := c.outline(&d.language, &d.text)
	assert symbols[0].parent? == u32(4294967295) && symbols[0].name_start == 2 && symbols[0].name_end == 9 && symbols[0].kind == 'type-alias'
	folds := c.folding(&d.language, &d.text)
	assert folds.map(it.kind) == ['region', 'comment', 'imports']
}

fn test_views_execution_search_and_service_dispatch() {
	mut c := register_plugin[FixturePlugin](fixture_plugin, all_exports())
	client := fixture_client()
	invocation := sdkhost.InvocationRef(77)
	view := 'view'
	viewport := MaybeViewport{ value: Viewport{ first_row: 12, rows: 20 } }
	rendered := c.render_view(&view, &viewport, &client, &invocation)!
	assert rendered.status? == 'ready' && rendered.toolbar[0].enabled
	assert rendered.body is BodyForm
	event := ViewEvent(FieldEvent{ key: 'mode', value: 'one' })
	c.view_event(&view, &event, &client, &invocation)!
	project := '/work'
	prefix := 'task'
	text := 'task b'
	assert c.run_anything_suggest(&project, &prefix, &text)[0].line? == 'task build'
	line := 'task build'
	assert c.run_anything_run(&project, &prefix, &line)
	config := 'run'
	field := 'arguments'
	command := 'α flag'
	completed := c.run_configuration_complete(&project, &config, &field, &command, 2)
	assert completed[0].insert? == '--flag' && completed[0].replace_start == 2 && completed[0].replace_end == 6
	launch := RunTargetLaunch{ operation: .run, program: 'v', cwd: '/work' }
	c.validate_run_target(&project, &config, &launch)!
	test_launch := RunTargetLaunch{ operation: .test, program: 'v', cwd: '/work' }
	c.validate_run_target(&project, &config, &test_launch) or { assert err.msg() == 'test target refused' }
	assert c.configurations(&project) == [sample_run()]
	launches := c.launch_configurations(&project)
	assert launches.len == 2 && launches[0].env == [sdkhost.Pair{ key: 'EXAMPLE', value: 'value' }]
	assert launches[1].debugger? is LaunchDebugger
	executions := c.execution_configurations(&project)
	assert executions[0].output_mode == .pty && executions[1].output_mode == .pipes
	assert executions[1].debugger == none
	selected := c.select_tests(&config, &[['suite', 'case']])
	assert selected.value? == []string{}
	chunk := 'chunk\n'
	assert c.test_results(&config, &chunk) == sample_test_events()
	category := 'symbols'
	query := 'main'
	page := c.search(&category, &query, 7, &client, &invocation)!
	assert page.has_more && page.items.len == 2 && page.items[0].description? == ''
	assert page.items[0].target is sdkhost.Location && page.items[1].target is CommandTarget
	endpoints := c.endpoints(&client, &invocation)!
	assert endpoints[0].method? == 'GET' && endpoints[0].handler? == 'items'
	assert endpoints[1].method == none && endpoints[1].handler == none
	key := 'item'
	tabs := c.service_detail(&view, &key, &client, &invocation)!
	assert tabs.len == 3 && tabs[0].body is PaneMessage && tabs[1].body is PaneText && tabs[2].body is ProcessLog
	check := 'check'
	draft := sdkhost.CommitDraft{ message: 'message' }
	problems := c.commit_check(&check, &draft, &client, &invocation)!
	assert problems[0].location? == sample_location() && problems[1].location == none
}

fn test_every_view_and_event_variant_is_preserved_and_independently_owned() {
	bodies := [Body(BodyMessage{ text: 'message' }),
		BodyTree{ items: [TreeItem{ key: 'child', parent: 'parent', label: 'Child', icon: 'file', detail: 'detail', expandable: true, expanded: true }] },
		BodyList{ items: [ListItem{ key: 'key', label: 'Label', icon: '', detail: 'detail' }] },
		BodyForm{
			fields: [
				Field{ key: 'text', label: 'Text', value: TextField{ text: 'text' } },
				Field{ key: 'multiline', label: 'Multiline', value: MultilineField{ text: 'line1\nline2' } },
				Field{ key: 'checkbox', label: 'Checkbox', value: CheckboxField{ checked: true } },
				Field{
					key:   'choice'
					label: 'Choice'
					value: ChoiceField{
						options:  [
							'one',
							'two',
						]
						selected: 'two'
					}
				},
				Field{ key: 'future', label: 'Future', value: Extension{ kind: 'new-field', data: '{"x":1}' } },
			]
		}, Table{
			columns:    [
				'a',
				'b',
			]
			total_rows: 100
			first_row:  30
			rows:       [
				[
					'1',
					'2',
				],
				[
					'3',
					'4',
				],
			]
			editable:   true
		}, BodyHtml{ html: '<p>body</p>' }, Extension{ kind: 'new-body', data: '{"b":2}' }]
	for body in bodies {
		original := View{ toolbar: [Button{ id: 'id', label: 'Label', icon: '', enabled: true }], body: body, status: '' }
		copied := view_out(&original)
		assert copied == original
		assert original.status? == ''
	}
	events := [ViewEvent(ButtonEvent{ id: 'id' }), ActivateEvent{ key: 'active' },
		SelectEvent{ key: 'selected' }, ExpandEvent{ key: 'expand' }, CollapseEvent{ key: 'collapse' },
		FieldEvent{ key: 'field', value: 'new' }, CellEvent{ row: 12, column: 3, value: 'changed' },
		InsertRowEvent{ row: 7 }, DeleteRowsEvent{ rows: [u32(2), 9] },
		MessageEvent{ message: 'message' }, Extension{ kind: 'new-event', data: '{"c":3}' }]
	for original in events {
		copied := view_event_in(&original)
		assert copied == original
	}
	assert bodies.len == 7 && events.len == 11
}

fn test_error_variants_offsets_and_imported_engine_absence_are_explicit() {
	for kind in [sdkhost.ErrorKind.denied, .stale, .not_found, .invalid, .cancelled, .failed] {
		original := sdkhost.Error{ kind: kind, message: 'payload' }
		output := error_out(&original)
		assert output.kind == kind
		assert output.message == if kind in [.stale, .cancelled] { '' } else { 'payload' }
	}
	assert offset(0) == 0 && offset(4294967295) == u32(4294967295) && offset(~u64(0)) == u32(4294967295)
	emit_wasm_component() or {
		assert err.msg().contains('wit-bindgen')
		return
	}
	assert false
}

fn drop_trace_path() string {
	return os.join_path(os.temp_dir(), 'pluginsdk-drop-${os.getpid()}.txt')
}

fn record_drop_event(event string) {
	path := drop_trace_path()
	previous := os.read_file(path) or { '' }
	os.write_file(path, previous + event + '\n') or { panic(err) }
}

struct DroppingPlugin implements Drop {
	DefaultPlugin
mut:
	payload string
}

fn new_dropping_plugin() DroppingPlugin {
	record_drop_event('create')
	return DroppingPlugin{ payload: 'owned'.clone() }
}

fn (mut p DroppingPlugin) drop() {
	assert p.payload == 'owned'
	record_drop_event('drop')
}

fn (mut p DroppingPlugin) deactivate() { record_drop_event('deactivate') }

fn (mut p DroppingPlugin) run_command(_id &string, _ctx &sdkhost.Invocation, _arg &sdkhost.MaybeString) !sdkhost.MaybeString {
	return sdkhost.MaybeString{}
}

fn retained_instance_scope() {
	mut c := register_plugin[DroppingPlugin](new_dropping_plugin, [])
	assert !c.is_initialized()
	c.deactivate()
	assert !c.is_initialized()
	context := Context{ plugin_id: 'plugin' }
	c.activate(&context) or { panic(err) }
	assert c.is_initialized()
}

fn test_deactivate_lazily_creates_then_drops_and_component_drop_releases_once() {
	path := drop_trace_path()
	os.rm(path) or {}
	retained_instance_scope()
	assert os.read_file(path)! == 'create\ndeactivate\ndrop\ncreate\ndrop\n'
	os.rm(path)!
}

// Explicit test adapters for the unselected language_features::wasm sibling.
// Every adapter receives the same retained mutable FixturePlugin instance.
fn imported_format(mut p FixturePlugin, d &Document, range ?sdkhost.Range, options &FormatOptions) ![]sdkhost.TextEdit {
	verify_doc(d)
	assert (range or { panic('missing format range') }) == sample_range()
	assert options.insert_spaces
	if options.tab_size == 0 {
		return sdkhost.WireError{ kind: .invalid, message: 'zero tab size' }
	}
	assert options.tab_size == 4
	p.calls << 'language-format'
	return [sample_edit()]
}

fn imported_signature_help(mut p FixturePlugin, d &Document, pos sdkhost.Position) ?SignatureHelp {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'language-signature'
	return SignatureHelp{
		signatures:       [Signature{
			label:         'f(value)'
			documentation: 'docs'
			parameters:    [
				Parameter{ label: TextParameter{ text: 'value' }, documentation: '' },
				Parameter{ label: OffsetParameter{ start: 2, end: 7 } },
			]
		}]
		active_signature: 1
		active_parameter: 2
	}
}

fn imported_highlights(mut p FixturePlugin, d &Document, pos sdkhost.Position) []DocumentHighlight {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'language-highlights'
	return [DocumentHighlight{ range: sample_range(), kind: 'write' }]
}

fn imported_links(mut p FixturePlugin, d &Document) []DocumentLink {
	verify_doc(d)
	p.calls << 'language-links'
	return [DocumentLink{ range: sample_range(), target: 'file:///work/main.lang' }]
}

fn imported_lenses(mut p FixturePlugin, d &Document) []CodeLens {
	verify_doc(d)
	p.calls << 'language-lenses'
	return [CodeLens{ range: sample_range(), title: 'Run', command: 'run', argument: 'arg' }]
}

fn imported_selections(mut p FixturePlugin, d &Document, pos sdkhost.Position) []sdkhost.Range {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'language-selections'
	return [sample_range()]
}

fn imported_folding(mut p FixturePlugin, d &Document) []FoldRange {
	verify_doc(d)
	p.calls << 'language-folding'
	return [FoldRange{ start_line: 2, end_line: 8, kind: 'region' }]
}

fn imported_colors(mut p FixturePlugin, d &Document) []ColorInfo {
	verify_doc(d)
	p.calls << 'language-colors'
	return [ColorInfo{ range: sample_range(), red: 0.1, green: 0.2, blue: 0.3, alpha: 0.4 }]
}

fn imported_color_presentations(mut p FixturePlugin, d &Document, color &ColorInfo) []string {
	verify_doc(d)
	assert color.range == sample_range() && color.red == f32(0.1) && color.alpha == f32(0.4)
	p.calls << 'language-color-presentations'
	return ['rgba(0.1,0.2,0.3,0.4)']
}

fn imported_symbols(mut p FixturePlugin, d &Document) []DocumentSymbol {
	verify_doc(d)
	p.calls << 'language-symbols'
	return [DocumentSymbol{ name: 'name', detail: 'detail', kind: 'function', range: sample_range(), selection_range: sample_range(), parent: u32(0) }]
}

fn imported_implementation(mut p FixturePlugin, d &Document, pos sdkhost.Position) []sdkhost.Location {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'language-implementation'
	return [sample_location()]
}

fn imported_type_definition(mut p FixturePlugin, d &Document, pos sdkhost.Position) []sdkhost.Location {
	verify_doc(d)
	assert pos == sample_range().start
	p.calls << 'language-type-definition'
	return [sample_location()]
}

fn imported_gutter(mut p FixturePlugin, d &Document) []GutterAction {
	verify_doc(d)
	p.calls << 'language-gutter'
	return [GutterAction{ line: 8, icon: 'run', tooltip: 'Run test', command: 'test', argument: 'id' }]
}

fn imported_injections(mut p FixturePlugin, d &Document) []Injection {
	verify_doc(d)
	p.calls << 'language-injections'
	return [Injection{ range: sample_range(), language: 'sql' }]
}

fn test_all_inline_language_export_macros_forward_to_typed_imports_and_one_plugin() {
	mut c := register_plugin[FixturePlugin](fixture_plugin, [.language_features, .injections])
	d := sample_doc()
	range := sample_range()
	options := FormatOptions{ tab_size: 4, insert_spaces: true }
	mut unavailable := false
	c.format(&d, range, &options) or {
		unavailable = true
		assert err.msg().contains('language_features::wasm::format')
	}
	assert unavailable && c.is_initialized()
	c.set_language_feature_api(LanguageFeatureApi[FixturePlugin]{ format: imported_format, signature_help: imported_signature_help, document_highlights: imported_highlights, document_links: imported_links, code_lenses: imported_lenses, selection_ranges: imported_selections, language_folding: imported_folding, colors: imported_colors, color_presentations: imported_color_presentations, document_symbols: imported_symbols, implementation: imported_implementation, type_definition: imported_type_definition, gutter_actions: imported_gutter, injections: imported_injections })
	assert c.format(&d, range, &options)! == [sample_edit()]
	signature := c.signature_help(&d, range.start)?
	assert signature.active_signature == 1 && signature.active_parameter == 2
	assert signature.signatures[0].parameters[0].label is TextParameter && signature.signatures[0].parameters[1].label is OffsetParameter
	assert c.document_highlights(&d, range.start) == [DocumentHighlight{ range: range, kind: 'write' }]
	assert c.document_links(&d)[0].target == 'file:///work/main.lang'
	assert c.code_lenses(&d)[0].argument? == 'arg'
	assert c.selection_ranges(&d, range.start) == [range]
	assert c.language_folding(&d) == [FoldRange{ start_line: 2, end_line: 8, kind: 'region' }]
	colors := c.colors(&d)
	assert colors[0].red == f32(0.1) && colors[0].green == f32(0.2) && colors[0].blue == f32(0.3) && colors[0].alpha == f32(0.4)
	assert c.color_presentations(&d, &colors[0]) == ['rgba(0.1,0.2,0.3,0.4)']
	assert c.document_symbols(&d)[0].selection_range == range
	assert c.implementation(&d, range.start) == [sample_location()]
	assert c.type_definition(&d, range.start) == [sample_location()]
	assert c.gutter_actions(&d)[0].command == 'test'
	assert c.injections(&d) == [Injection{ range: range, language: 'sql' }]
	client := fixture_client()
	invocation := sdkhost.InvocationRef(77)
	history := 'history'
	arg := sdkhost.MaybeString{}
	result := c.run_command(&history, &client, &invocation, &arg)!
	assert (result.value or { panic('missing history') }).split('|').len == 14
	invalid := FormatOptions{ insert_spaces: true }
	mut rejected := false
	c.format(&d, range, &invalid) or {
		rejected = true
		assert err is sdkhost.WireError
		if err is sdkhost.WireError {
			assert err.kind == .invalid && err.message == 'zero tab size'
		}
	}
	assert rejected
}
