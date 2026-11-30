module pluginruntime

import os
import time
import pluginapi
import sync.arc

fn test_readonly_field_extensions_are_parsed_and_unknown_or_malformed_fields_are_skipped() {
	kinds := ['label', 'readonly-text', 'readonly-text', 'label', 'readonly-text', 'future']
	payloads := ['"Title \\"quoted\\""', '{"text":"one\\ntwo","multiline":true}', '{"text":"author"}',
		'{}', '{"text":false}', 'null']
	mut fields := []ViewField{}
	for i in 0 .. kinds.len {
		fields << ViewField{ key: i.str(), label: 'Field', value: FieldValue{ kind: .other, extension: Extension{ kind: kinds[i].clone(), data: payloads[i].clone() } } }
	}
	view := View{ body: ViewBody{ kind: .form, fields: fields } }
	shown := view_from_wit(&view)
	assert shown.body.fields.len == 3
	assert shown.body.fields[0].value.kind == .label
	assert shown.body.fields[0].value.text == 'Title "quoted"'
	assert shown.body.fields[1].value.text == 'one\ntwo'
	assert shown.body.fields[1].value.multiline
	assert !shown.body.fields[2].value.multiline
}

fn test_a_closed_dialog_leaves_as_an_other_event() {
	value := event_to_wit_view(&ViewEvent{ kind: .closed })
	assert value.kind == .other
	assert value.extension.kind == 'closed'
	assert value.extension.data == '{}'
}

fn test_table_row_events_leave_through_released_extension_case() {
	for kind in [ViewEventKind.table_select, .table_activate] {
		value := event_to_wit_view(&ViewEvent{ kind: kind, row: 51 })
		assert value.kind == .other
		assert value.extension.kind == if kind == .table_select {
			'table-select'
		} else {
			'table-activate'
		}
		assert value.extension.data == '{"row":51}'
	}
}

fn test_provider_and_resolved_action_paths_match_ipc_events() {
	// Exercise the Windows policy on every host, and the selected-platform path.
	paths := [r'C:\project\Example.java', r'\\?\C:\project\Example.java', r'\\server\share\Example.java']
	expected := ['C:/project/Example.java', 'C:/project/Example.java', '//server/share/Example.java']
	for i, path in paths {
		assert windows_ipc_path(&path) == expected[i]
		doc := ProviderDocument{ path: path.clone() }
		action := CodeAction{ title: 'Fix', edits: [FileEdit{ path: path.clone() }] }
		$if windows {
			assert doc_to_wit(&doc).path == expected[i]
			assert code_action_to_wit(&action).edits[0].path == expected[i]
		} $else {
			assert doc_to_wit(&doc).path == path
			assert code_action_to_wit(&action).edits[0].path == path
		}
	}
}

fn extension_fixture(kind string) Extension { return Extension{ kind: kind, data: '{}' } }

fn test_bodies_and_fields_of_a_newer_api_degrade() {
	view := View{ body: ViewBody{ kind: .other, extension: extension_fixture('markdown') } }
	shown := view_from_wit(&view)
	assert shown.body.kind == .message
	assert shown.body.text == 'This view needs a newer version of OpenIDEA (markdown).'
	form := View{
		body: ViewBody{
			kind:   .form
			fields: [
				ViewField{ key: 'color', value: FieldValue{ kind: .other, extension: extension_fixture('color') } },
				ViewField{ key: 'name', value: FieldValue{ kind: .text, text: 'n' } },
			]
		}
	}
	displayed := view_from_wit(&form)
	assert displayed.body.fields.len == 1
	assert displayed.body.fields[0].key == 'name'
}

fn test_a_sortable_table_arrives_through_other() {
	data := '{"columns":["ext","files"],"totalRows":3,"firstRow":1,"rows":[["rs","2"],["md","1"]],"editable":false,"sort":{"column":1,"descending":true}}'
	view := View{ body: ViewBody{ kind: .other, extension: Extension{ kind: 'table', data: data } } }
	shown := view_from_wit(&view)
	assert shown.body.kind == .table
	assert shown.body.table.columns == ['ext', 'files']
	assert shown.body.table.total_rows == 3
	assert shown.body.table.first_row == 1
	assert !shown.body.table.editable
	assert shown.body.table.sortable
	sort := shown.body.table.sort or { panic('missing sort') }
	assert sort.column == 1 && sort.descending
	fresh := View{ body: ViewBody{ kind: .other, extension: Extension{ kind: 'table', data: '{"columns":["a"],"sort":null}' } } }
	fresh_view := view_from_wit(&fresh)
	assert fresh_view.body.table.sortable
	assert fresh_view.body.table.sort == none
	broken := View{ body: ViewBody{ kind: .other, extension: Extension{ kind: 'table', data: '{not json' } } }
	assert view_from_wit(&broken).body.kind == .message
	for invalid_json in ['{"rows":[[5]]}', '{"totalRows":-1}', '{"totalRows":1.5}',
		'{"totalRows":4294967296}', '{"editable":1}', '{"sort":{"column":1}}', '{"columns":null}'] {
		assert sortable_table_from_json(&invalid_json) == none
	}
}

fn test_a_sort_click_leaves_as_an_other_extension() {
	wit := event_to_wit_view(&ViewEvent{ kind: .sort, column: 2, descending: true })
	assert wit.kind == .other
	assert wit.extension.kind == 'sort'
	assert wit.extension.data == '{"column":2,"descending":true}'
}

fn test_utf8_limits_error_classes_and_semantic_versions() {
	assert clip('a😀z'.to_owned(), 4) == 'a'
	assert clip('a😀z'.to_owned(), 5) == 'a😀'
	utf16_text := 'a😀z'
	assert utf16_len(&utf16_text) == 4
	assert lossy_utf8([u8(0x61), 0xf0, 0x9f]) == 'a�'
	assert lossy_utf8([u8(0xed), 0xa0, 0x80]) == '���'
	failed := GuestError{ kind: .failed, detail: 'failed' }
	denied := GuestError{ kind: .denied, detail: 'fs.read' }
	assert failed.is_failure() && !denied.is_failure()
	assert denied.str() == 'permission fs.read was not granted'
	assert guest_error_to_ide(&denied).kind == .permission_denied
	host := host_api()
	for text in ['1.0.0', '1.19.999', '1.19.0-preview.1'] {
		v := parse_api_version(&text) or { panic(err) }
		check_api(&v, &host) or { panic(err) }
	}
	for text in ['1.20.0', '2.0.0', '0.19.0'] {
		v := parse_api_version(&text) or { panic(err) }
		if _ := check_api(&v, &host) {
			assert false
		}
	}
	huge := fixture_version('18446744073709551615.0.0') or { panic(err) }
	assert huge.major == ~u64(0)
	for invalid_version in ['1.0', '01.0.0', '1.0.0-', '1.0.0+', '1.0.0-01', '1.0.0-a..b', '1.0.0+bad!',
		'18446744073709551616.0.0', 'v1.0.0'] {
		if _ := parse_api_version(&invalid_version) {
			assert false, 'accepted ' + invalid_version
		}
	}
	names := ['wasi:cli/run@0.2.0', 'openidea:plugin/log@1.18.0', 'openidea:plugin/tasks@1.19.0']
	highest := component_api(&names) or { panic(err) }
	assert highest.present && highest.value.minor == 19
	unversioned := ['openidea:plugin/log']
	if _ := component_api(&unversioned) {
		assert false
	}
	prerelease := fixture_version('1.0.0-alpha.9') or { panic(err) }
	next := fixture_version('1.0.0-alpha.10') or { panic(err) }
	release := fixture_version('1.0.0') or { panic(err) }
	assert prerelease.less(&next) && next.less(&release)
	metadata_order := ['1.0.0', '1.0.0+demo', '1.0.0+demo.85', '1.0.0+demo.90', '1.0.0+demo.090',
		'1.0.0+demo.200', '1.0.0+demo.18446744073709551616', '1.0.0+demo.1a0', '1.0.0+demo.a',
		'1.0.0+memo']
	for i in 1 .. metadata_order.len {
		previous := fixture_version(metadata_order[i - 1].clone()) or { panic(err) }
		later := fixture_version(metadata_order[i].clone()) or { panic(err) }
		assert previous.less(&later) && !later.less(&previous)
	}
	metadata_imports := ['openidea:plugin/a@1.19.0+demo.90', 'openidea:plugin/b@1.19.0+demo.090']
	metadata_highest := component_api(&metadata_imports) or { panic(err) }
	assert metadata_highest.present && metadata_highest.value.metadata == 'demo.090'
	if _ := new_plugin_engine(MissingEngine{}) {
		assert false
	}
}

fn test_numeric_build_metadata_preserves_equal_value_ties_and_borrowed_inputs() {
	for pair in [['0', '00'], ['90', '090'], ['0009', '10'],
		['18446744073709551615', '18446744073709551616'],
		['18446744073709551616', '018446744073709551616']] {
		left := pair[0].clone()
		right := pair[1].clone()
		for _ in 0 .. 3 {
			assert numeric_metadata_less(&left, &right)
			assert !numeric_metadata_less(&right, &left)
			assert !numeric_metadata_less(&left, &left)
			assert left == pair[0] && right == pair[1]
		}
		before := fixture_version('1.19.0+demo.' + left) or { panic(err) }
		after := fixture_version('1.19.0+demo.' + right) or { panic(err) }
		assert before.less(&after) && !after.less(&before)
	}
}

struct ProbeState implements IClone {
mut:
	response         GuestResponse
	last             GuestRequest
	config           EngineConfig
	policy           SandboxPolicy
	exports          Exports
	fuel             u64
	fuel_sets        int
	epochs           u64
	deadline         u64
	closed           int
	compiled         int
	cached           int
	test_task        bool
	test_soft_cancel bool
	trap             ?EngineTrap
}

struct ProbeCell implements Drop {
	state chan ProbeState
}

fn (mut c ProbeCell) drop() {
	state := <-c.state
	_ = state
	c.state.close()
}

struct Probe implements IClone, Drop {
	cell arc.Arc[ProbeCell]
}

fn probe_new(exports Exports) Probe {
	channel := chan ProbeState{cap: 1}
	channel <- ProbeState{ exports: exports }
	return Probe{ cell: arc.new(ProbeCell{ state: channel }) }
}

fn (p &Probe) clone() Probe { return Probe{ cell: p.cell.clone() } }

fn (mut p Probe) drop() { p.cell.drop() }

fn (p &Probe) snapshot() ProbeState {
	state := <-p.cell.get().state
	out := state.clone()
	p.cell.get().state <- state
	return out
}

fn (p &Probe) respond(response GuestResponse) {
	mut state := <-p.cell.get().state
	state.response = response
	p.cell.get().state <- state
}

fn (p &Probe) task_mode(soft bool) {
	mut state := <-p.cell.get().state
	state.test_task = true
	state.test_soft_cancel = soft
	p.cell.get().state <- state
}

fn (p &Probe) trap_next(trap EngineTrap) {
	mut state := <-p.cell.get().state
	state.trap = trap
	p.cell.get().state <- state
}

fn (p &Probe) configure(config EngineConfig) ! {
	mut state := <-p.cell.get().state
	state.config = config
	p.cell.get().state <- state
}

fn (p &Probe) compatibility_hash() u64 { return 0x1234 }

fn (p &Probe) compile(bytes []u8) !Component {
	if bytes.len == 0 { return error('empty component') }
	mut state := <-p.cell.get().state
	state.compiled++
	p.cell.get().state <- state
	return Component{ handle: 1, imports: ['openidea:plugin/types@1.19.0'], exports: ['openidea:plugin/lifecycle@1.19.0'] }
}

fn (p &Probe) deserialize(bytes []u8) !Component {
	mut state := <-p.cell.get().state
	state.cached++
	p.cell.get().state <- state
	if bytes != [u8(9), 8, 7] { return error('corrupt cache') }
	return Component{ handle: 2, imports: ['openidea:plugin/types@1.19.0'], exports: ['openidea:plugin/lifecycle@1.19.0'] }
}

fn (p &Probe) serialize(_component &Component) ![]u8 { return [u8(9), 8, 7] }

fn (p &Probe) check_link(component &Component) ! {
	if component.handle == 0 { return error('missing plugin world') }
}

fn (p &Probe) instantiate(_component &Component, policy &SandboxPolicy, mut data StoreData) !GuestInstance {
	mut state := <-p.cell.get().state
	state.policy = policy.clone()
	state.fuel = policy.initial_fuel
	state.fuel_sets++
	p.cell.get().state <- state
	assert data.imports.active_fuel == policy.initial_fuel
	data.epoch_check() or { return err }
	return p.clone()
}

fn (p &Probe) increment_epoch() {
	mut state := <-p.cell.get().state
	state.epochs++
	p.cell.get().state <- state
}

fn (p &Probe) exports() Exports {
	state := <-p.cell.get().state
	exports := state.exports.clone()
	p.cell.get().state <- state
	return exports
}

fn (p &Probe) set_fuel(fuel u64) ! {
	mut state := <-p.cell.get().state
	state.fuel = fuel
	state.fuel_sets++
	p.cell.get().state <- state
}

fn (p &Probe) set_epoch_deadline(ticks u64) ! {
	mut state := <-p.cell.get().state
	state.deadline = ticks
	p.cell.get().state <- state
}

fn (p &Probe) close() {
	mut state := <-p.cell.get().state
	state.closed++
	p.cell.get().state <- state
}

fn (p &Probe) call(request GuestRequest, mut store StoreData) !GuestResponse {
	mut state := <-p.cell.get().state
	state.last = request
	settings := state.clone()
	p.cell.get().state <- state
	if settings.last.operation == .run_command && settings.last.name == 'command' {
		assert store.imports.invocation.editor[0].selections[0].start.character == 3
	}
	if settings.last.needs_invocation {
		assert settings.last.invocation_resource.id > 0
	}
	if settings.test_task {
		task := store.task_begin_refill(p.clone(), 'background task'.to_owned(), true) or { return err }
		assert store.imports.active_task_count() == 1
		assert store.imports.active_fuel >= store.imports.limits.fuel
		if settings.test_soft_cancel {
			store.cancel.cancel_soft()
			assert store.imports.cancel.is_cancelled()
			assert !store.cancel.is_set()
			assert store.task_cancelled_refill(p.clone(), task) or { panic(err) }
		}
		store.task_report_refill(p.clone(), task, 1, u32(2), 'half') or { return err }
	}
	if trap := settings.trap {
		bytes := 'first\nsecond\nthird\nfourth\nfifth\nnote: omitted\n'.bytes()
		store.write_stderr(&bytes)
		return trap.clone()
	}
	return settings.response.clone()
}

fn fixture_setup() RuntimeSetup {
	shared := pluginapi.new_shared()
	api := pluginapi.new_api(pluginapi.Package{ manifest: pluginapi.Manifest{ id: 'fixture', api_minor: 19 } }, shared)
	return RuntimeSetup{ plugin_id: 'fixture'.to_owned(), version: '0.1'.to_owned(), host: api, limits: Limits{ fuel: 1000, timeout: time.second, background: 10 * time.second } }
}

fn test_runtime_guards_shared_import_context_and_cleanup() {
	command := 'command'
	view := 'view'
	probe := probe_new(Exports{ views: true, mcp: true, providers: true, language_features: true, completion_list: true, run_config_completion: true, execution_configurations: true, launch_configurations: true, run_configurations: true })
	mut engine := new_plugin_engine(probe.clone()) or { panic(err) }
	component := Component{ handle: 1 }
	mut runtime := instantiate(&engine, &component, fixture_setup()) or { panic(err) }
	probe.task_mode(true)
	probe.respond(GuestResponse{ optional_text: 'ok' })
	reply := runtime.run_command(&command, none, Invocation{ client: 'window', workspace_root: '/project', editor: EditorContext{ path: '/project/a', language: 'v', selections: [Range{ start: Position{ line: 2, col: 3 } }] } }) or { panic(err) }
	assert reply.present && reply.value == 'ok'
	assert runtime.store.imports.active_task_count() == 0
	assert !runtime.store.imports.interactive && !runtime.store.imports.user_invoked
	assert !runtime.store.imports.invocation.client.present
	snapshot := probe.snapshot()
	assert snapshot.last.user_invoked && snapshot.last.interactive
	assert snapshot.policy.preopened_dirs.len == 0 && snapshot.policy.environment.len == 0 && !snapshot.policy.network
	assert snapshot.config.consume_fuel && snapshot.config.component_model && snapshot.config.epoch_interruption
	assert snapshot.config.task_refill_imports.len == 3
	assert snapshot.fuel == runtime.store.imports.active_fuel
	assert snapshot.fuel_sets >= 4
	runtime.view_event(&view, ViewEvent{ kind: .message, text: 'hello' }, Invocation{}) or { panic(err) }
	assert !probe.snapshot().last.user_invoked
	runtime.drop()
	assert probe.snapshot().closed == 1
	engine.drop()
}

fn test_provider_limits_optional_exports_and_utf16_ranges() {
	config := 'config'
	field := 'args'
	input := 'a😀'
	empty := ''
	probe := probe_new(Exports{ providers: true, completion_list: true, run_config_completion: true, execution_configurations: true, launch_configurations: true, run_configurations: true })
	mut engine := new_plugin_engine(probe.clone()) or { panic(err) }
	component := Component{ handle: 1 }
	mut runtime := instantiate(&engine, &component, fixture_setup()) or { panic(err) }
	probe.respond(GuestResponse{ completions: [CompletionItem{ label: 'x'.repeat(300), insert_text: 'a', additional_edits: []TextEdit{len: 101} }], incomplete: true })
	doc := ProviderDocument{ path: '/a', language: 'v' }
	list := runtime.provide_completion_list(&doc, Position{}, none, time.second) or { panic(err) }
	assert list.items[0].label.len == max_title && list.items[0].additional_edits.len == 100 && list.incomplete
	assert probe.snapshot().last.iface == .completion_list
	probe.respond(GuestResponse{
		run_completions: [
			RunConfigCompletion{ label: 'valid', replace_start: 1, replace_end: 3 },
			RunConfigCompletion{ label: 'invalid', replace_start: 0, replace_end: 4 },
		]
	})
	completions := runtime.run_configuration_complete(&config, &field, &input, 3, Invocation{}, time.second) or { panic(err) }
	assert completions.len == 1
	insert := completions[0].insert or { panic('insert') }
	assert insert == 'valid'
	probe.respond(GuestResponse{ configurations: [RunConfiguration{ id: 'run', output_mode: .pty, env: [Pair{'k', 'v'}] }] })
	configs := runtime.run_configurations('/root'.to_owned(), time.second) or { panic(err) }
	assert probe.snapshot().last.iface == .execution_configurations && configs[0].output_mode == .pty
	runtime.exports.execution_configurations = false
	configs2 := runtime.run_configurations('/root'.to_owned(), time.second) or { panic(err) }
	assert probe.snapshot().last.iface == .launch_configurations && configs2[0].output_mode == .pipes
	runtime.exports.launch_configurations = false
	configs3 := runtime.run_configurations('/root'.to_owned(), time.second) or { panic(err) }
	assert configs3[0].env.len == 0
	assert !runtime.has_run_anything()
	items := runtime.run_anything_suggest(&empty, &empty, Invocation{}, time.second) or { panic(err) }
	assert items.len == 0
	valid := runtime.validate_run_target(''.to_owned(), ''.to_owned(), RunTargetLaunch{}, time.second) or { panic(err) }
	assert !valid.present
	runtime.drop()
	engine.drop()
}

fn test_traps_poison_instance_append_only_stderr_tail_and_end_tasks() {
	command := 'crash'
	probe := probe_new(Exports{})
	mut engine := new_plugin_engine(probe.clone()) or { panic(err) }
	component := Component{ handle: 1 }
	mut runtime := instantiate(&engine, &component, fixture_setup()) or { panic(err) }
	probe.task_mode(false)
	probe.trap_next(EngineTrap{ kind: .out_of_fuel, detail: 'fuel' })
	runtime.run_command(&command, none, Invocation{}) or {
		assert err is CallError
		assert err.msg().contains('exceeded its CPU budget')
		assert !err.msg().contains('first') && !err.msg().contains('note:')
		assert err.msg().ends_with('second\nthird\nfourth\nfifth')
		assert runtime.store.imports.active_task_count() == 0
		assert runtime.poisoned
		runtime.drop()
		engine.drop()
		return
	}
	assert false, 'expected guest trap'
}

fn test_component_cache_fallback_and_import_compatibility() {
	probe := probe_new(Exports{})
	mut engine := new_plugin_engine(probe.clone()) or { panic(err) }
	root := os.join_path(os.vtmp_dir(), 'pluginruntime-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(root.clone()) or { panic(err) }
	defer { os.rmdir_all(root.clone()) or {} }
	path := os.join_path(root.clone(), 'plugin.wasm')
	os.write_file(path.clone(), 'component') or { panic(err) }
	first := engine.compile_cached(&path, &root) or { panic(err) }
	second := engine.compile_cached(&path, &root) or { panic(err) }
	assert first.handle == 1 && second.handle == 2
	assert probe.snapshot().compiled == 1 && probe.snapshot().cached == 1
	bytes := 'component'.bytes()
	key := engine.cache_key(&bytes)
	assert key.len == 49 && key.ends_with('-0000000000001234')
	cache := os.join_path(root.clone(), key + '.cwasm')
	os.write_file(cache.clone(), 'broken') or { panic(err) }
	_ = engine.compile_cached(&path, &root) or { panic(err) }
	assert probe.snapshot().compiled == 2
	_ = engine.precompile(&path, &root) or { panic(err) }
	assert probe.snapshot().compiled == 2
	checked := engine.check_component(&first) or { panic(err) }
	assert checked.present && checked.value.minor == 19
	foreign := Component{ handle: 1, imports: ['foreign:unsafe/api@1.0.0'] }
	if _ := engine.check_component(&foreign) {
		assert false
	}
	missing := Component{}
	if _ := engine.check_component(&missing) {
		assert false
	}
	engine.drop()
}

fn fixture_version(value string) !ApiVersion { return parse_api_version(&value) or { return err } }

fn test_event_payloads_preserve_optional_shapes_and_full_width_numbers() {
	changed := WorkbenchEvent{ kind: .document_changed, document_changed: DocumentChanged{ path: 'a', base_version: ~u64(0), version: 42, changes: [DocumentTextChange{ from: 1, to: 2, insert: '"' }] } }
	wire := event_to_wit(&changed)
	assert wire.extension.kind == 'document-changed'
	assert wire.extension.data == '{"path":"a","project":null,"baseVersion":18446744073709551615,"version":42,"changes":[{"from":1,"to":2,"insert":"\\""}]}'
	mode := WorkbenchEvent{ kind: .input_mode_changed, input_mode: InputMode{ path: 'a', mode: 'visual', sub: 'line' } }
	assert event_to_wit(&mode).extension.data == '{"path":"a","mode":"visual","sub":"line"}'
	files := WorkbenchEvent{ kind: .files_changed, files_changed: FilesChanged{ project: '/root', generation: ~u64(0), created: ['new'] } }
	assert event_to_wit(&files).extension.data == '{"project":"/root","generation":18446744073709551615,"created":["new"],"modified":[],"removed":[]}'
	action := WorkbenchEvent{ kind: .action_performed, action_source: .context_menu, action: 'run' }
	assert event_to_wit(&action).source == 'context-menu'
}

fn test_guest_rejection_keeps_instance_and_hard_cancel_shares_import_token() {
	probe := probe_new(Exports{})
	mut engine := new_plugin_engine(probe.clone()) or { panic(err) }
	component := Component{ handle: 1 }
	mut runtime := instantiate(&engine, &component, fixture_setup()) or { panic(err) }
	command := 'denied'
	probe.respond(GuestResponse{ guest_error: GuestError{ kind: .denied, detail: 'project.read' } })
	mut rejected := false
	runtime.run_command(&command, none, Invocation{}) or {
		rejected = true
		assert err is CallError
		assert err.code() == int(GuestErrorKind.denied) + 1
		assert !runtime.poisoned
	}
	assert rejected
	probe.respond(GuestResponse{ optional_text: 'still usable' })
	reply := runtime.run_command(&command, none, Invocation{}) or { panic(err) }
	assert reply.present && reply.value == 'still usable'
	handle := runtime.cancel_handle()
	handle.cancel()
	assert runtime.store.imports.hard_cancel.is_cancelled()
	assert runtime.store.imports.cancel.is_cancelled()
	if _ := runtime.store.epoch_check() {
		assert false
	}
	runtime.arm(Invocation{}, time.second) or { panic(err) }
	assert !runtime.store.imports.hard_cancel.is_cancelled() && !runtime.store.imports.cancel.is_cancelled()
	runtime.drop()
	engine.drop()
}
