// vtest vflags: -ownership
module pluginruntime

import os
import x.json2
import time
import withost

fn ext(kind string) Extension { return Extension{ kind: kind, data: '{}' } }

fn test_readonly_field_extensions_are_parsed_and_unknown_or_malformed_fields_are_skipped() {
	kinds := ['label', 'readonly-text', 'readonly-text', 'label', 'readonly-text', 'future']
	data := [json2.encode('Title "quoted"'), '{"text":"one\\ntwo","multiline":true}',
		'{"text":"author"}', '{}', '{"text":false}', 'null']
	mut fields := []ViewField{}
	for i in 0 .. kinds.len {
		fields << ViewField{ key: i.str(), label: 'Field', value: FieldValue{ kind: .other, extension: Extension{ kind: kinds[i].clone(), data: data[i].clone() } } }
	}
	view := view_from_wit(View{ body: ViewBody{ kind: .form, fields: fields } })
	assert view.body.kind == .form
	assert view.body.fields.len == 3
	assert view.body.fields[0].value.kind == .label
	assert view.body.fields[0].value.text == 'Title "quoted"'
	assert view.body.fields[1].value.text == 'one\ntwo'
	assert view.body.fields[1].value.multiline
	assert view.body.fields[2].value.text == 'author'
	assert !view.body.fields[2].value.multiline
}

fn test_a_closed_dialog_leaves_as_an_other_event() {
	event := event_to_wit_view(ViewEvent{ kind: .closed })
	assert event.kind == .other
	assert event.extension.kind == 'closed'
	assert event.extension.data == '{}'
}

fn test_table_row_events_leave_through_released_extension_case() {
	for kind in [ViewEventKind.table_select, ViewEventKind.table_activate] {
		event := event_to_wit_view(ViewEvent{ kind: kind, row: 51 })
		assert event.kind == .other
		assert event.extension.kind == kind.str().replace('_', '-')
		assert event.extension.data == '{"row":51}'
	}
}

fn test_provider_and_resolved_action_paths_match_ipc_events() {
	paths := [r'C:\project\Example.java', r'\\?\C:\project\Example.java', r'\\server\share\Example.java']
	expected := ['C:/project/Example.java', 'C:/project/Example.java', '//server/share/Example.java']
	for i in 0 .. paths.len {
		assert windows_ipc(&paths[i]) == expected[i]
		$if windows {
			doc := ProviderDocument{ path: paths[i].clone() }
			assert doc_to_wit(&doc).path == expected[i]
			action := CodeAction{ title: 'Fix', edits: [FileEdit{ path: paths[i].clone() }] }
			assert code_action_to_wit(&action).edits[0].path == expected[i]
		}
	}
}

fn test_bodies_and_fields_of_a_newer_api_degrade() {
	shown := view_from_wit(View{ body: ViewBody{ kind: .other, extension: ext('markdown') } })
	assert shown.body.kind == .message
	assert shown.body.text == 'This view needs a newer version of OpenIDEA (markdown).'
	form := view_from_wit(View{
		body: ViewBody{
			kind:   .form
			fields: [
				ViewField{ key: 'color', label: 'color', value: FieldValue{ kind: .other, extension: ext('color') } },
				ViewField{ key: 'name', label: 'name', value: FieldValue{ kind: .text, text: 'n' } },
			]
		}
	})
	assert form.body.kind == .form
	assert form.body.fields.map(it.key) == ['name']
}

fn test_a_sortable_table_arrives_through_other() {
	data := '{"columns":["ext","files"],"totalRows":3,"firstRow":1,"rows":[["rs","2"],["md","1"]],"editable":false,"sort":{"column":1,"descending":true}}'
	shown := view_from_wit(View{ body: ViewBody{ kind: .other, extension: Extension{ kind: 'table', data: data } } })
	assert shown.body.kind == .table
	assert shown.body.table.columns == ['ext', 'files']
	assert shown.body.table.total_rows == 3
	assert shown.body.table.first_row == 1
	assert !shown.body.table.editable
	assert shown.body.table.sortable
	sort := shown.body.table.sort or { panic('sort missing') }
	assert sort.column == 1 && sort.descending
	fresh := '{"columns":["a"],"totalRows":0,"firstRow":0,"rows":[],"editable":false,"sort":null}'
	value := sortable_table_from_json(&fresh) or { panic('table missing') }
	assert value.sortable
	assert value.sort == none
	broken := view_from_wit(View{ body: ViewBody{ kind: .other, extension: Extension{ kind: 'table', data: '{not json' } } })
	assert broken.body.kind == .message
}

fn test_a_sort_click_leaves_as_an_other_extension() {
	event := event_to_wit_view(ViewEvent{ kind: .sort, column: 2, descending: true })
	assert event.kind == .other
	assert event.extension.kind == 'sort'
	assert event.extension.data == '{"column":2,"descending":true}'
}

fn test_utf8_clipping_stderr_and_full_width_versions() {
	assert clip('a😀界'.to_owned(), 4) == 'a'
	assert clip('a😀界'.to_owned(), 5) == 'a😀'
	assert utf8_lossy(&[u8(0xf0), 0x9f, 0x92]) == '�'
	assert utf8_lossy(&[u8(0xe0), 0x80, 0x80]) == '���'
	assert utf8_lossy(&[u8(0xe2), 0x82, `A`]) == '�A'
	max_version := '18446744073709551615.19.0-alpha.12+build'
	parsed := parse_version(&max_version) or { panic(err) }
	assert parsed.major == u64(0xffffffffffffffff)
	for invalid in ['1.2', '01.2.3', '1.2.3-01', '1.2.3+', '1.2.3-α', '18446744073709551616.0.0'] {
		if _ := parse_version(&invalid) {
			assert false, 'accepted ${invalid}'
		}
	}
	names := ['wasi:io/streams@0.2.0', 'openidea:plugin/log@1.18.2', 'openidea:plugin/a@1.19.0-alpha',
		'openidea:plugin/b@1.19.0']
	built := component_api(&names) or { panic(err) }
	assert built.present && built.value.minor == 19 && built.value.prerelease == ''
	check_api(&Version{ major: 1, minor: 18, patch: 99 }, host_api()) or { panic(err) }
	if _ := check_api(&Version{ major: 1, minor: 20 }, host_api()) {
		assert false
	}
	if _ := check_api(&Version{ major: 0, minor: 1 }, &Version{ major: 0, minor: 2 }) {
		assert false
	}
}

fn test_soft_and_hard_cancellation_reset_shared_token() {
	mut cancel := new_call_cancel()
	peer := cancel.clone()
	old := cancel.token()
	peer.cancel_soft()
	assert old.is_cancelled()
	assert !old.is_set() && !cancel.is_set()
	cancel.reset()
	new := cancel.token()
	assert !new.is_cancelled()
	assert old.is_cancelled()
	peer.cancel()
	assert new.is_set() && new.is_cancelled() && cancel.is_set()
	cancel.drop()
	assert peer.is_set()
}

struct Journal implements IClone {
mut:
	steps         []string
	failure       string
	optional      []string
	imports       []string
	exports       []string
	reply         GuestReply
	requests      []CallRequest
	invocations   []withost.Invocation
	interactive   []bool
	user_invoked  []bool
	prompts       []string
	ended         []u64
	new_tasks     []u64
	stderr        []u8
	compile_count int
	refill        bool
	fuel          u64
}

struct Fixture {
	journal   chan Journal
	engine    PluginEngine
	component Component
}

fn journal_step(journal chan Journal, message string) ! {
	mut state := <-journal
	fail := state.failure == message
	state.steps << message.clone()
	journal <- state
	if fail { return error('fixture ${message}') }
}

struct TestEngineContext implements Drop {
	journal chan Journal
}

fn (_ &TestEngineContext) name() string { return 'test component engine' }

fn (mut context TestEngineContext) drop() {
	journal_step(context.journal, 'engine-context-drop') or { panic(err) }
}

fn engine_journal(context &EngineContext) chan Journal {
	if context is TestEngineContext { return context.journal }
	panic('wrong fixture engine context')
}

fn fixture() Fixture {
	journal := chan Journal{cap: 1}
	journal <- Journal{}
	services := EngineServices{
		context:            TestEngineContext{ journal: journal }
		create:             fn (context &EngineContext, config &EngineConfig) !u64 {
			journal := engine_journal(context)

			assert config.component_model && config.consume_fuel && config.epoch_interruption
			journal_step(journal, 'engine') or { return err }
			return 11
		}
		link_wasi:          fn (context &EngineContext, _ u64) ! {
			journal := engine_journal(context)

			journal_step(journal, 'wasi') or { return err }
		}
		link_plugin:        fn (context &EngineContext, _ u64) ! {
			journal := engine_journal(context)

			journal_step(journal, 'link-plugin') or { return err }
		}
		task_hooks:         fn (context &EngineContext, _ u64, name &string, methods &[]string, shadow bool) ! {
			journal := engine_journal(context)

			assert *name == 'openidea:plugin/tasks@1.19.0'
			assert *methods == ['begin', '[method]task.report', '[method]task.is-cancelled']
			assert shadow
			journal_step(journal, 'task-hooks') or { return err }
		}
		compile:            fn (context &EngineContext, _ u64, _ &[]u8) !ComponentInfo {
			journal := engine_journal(context)

			journal_step(journal, 'compile') or { return err }
			mut state := <-journal
			state.compile_count++
			result := ComponentInfo{ handle: 22, imports: state.imports.clone(), exports: state.exports.clone() }
			journal <- state
			return result
		}
		deserialize:        fn (context &EngineContext, _ u64, path &string) !ComponentInfo {
			journal := engine_journal(context)

			journal_step(journal, 'deserialize') or { return err }
			text := os.read_file(path.clone()) or { return err }
			if text != 'compiled' { return error('corrupt cache') }
			return ComponentInfo{ handle: 22 }
		}
		serialize:          fn (context &EngineContext, _ u64) ![]u8 {
			journal := engine_journal(context)

			journal_step(journal, 'serialize') or { return err }
			return 'compiled'.bytes()
		}
		compatibility_hash: fn (_ &EngineContext, _ u64) u64 { return 0xfedcba9876543210 }
		prepare:            fn (context &EngineContext, _ u64, _ u64) !u64 {
			journal := engine_journal(context)

			journal_step(journal, 'prepare') or { return err }
			return 33
		}
		release_prepared:   fn (context &EngineContext, _ u64) {
			journal := engine_journal(context)

			journal_step(journal, 'release-prepared') or { panic(err) }
		}
		probe:              fn (context &EngineContext, _ u64, name &string) !u64 {
			journal := engine_journal(context)

			journal_step(journal, 'probe:${*name}') or { return err }
			if *name == 'plugin' { return 1 }
			state := <-journal
			present := *name in state.optional
			journal <- state
			if !present { return error('missing optional') }
			for i, item in optional_probe_order { if item == *name { return u64(i + 100) } }
			return error('unknown interface')
		}
		create_store:       fn (context &EngineContext, _ u64, config &StoreConfig, mut data StoreData) !u64 {
			journal := engine_journal(context)

			assert config.memory_bytes == 256 << 20
			assert config.instances == 32 && config.tables == 64 && config.memories == 8
			assert config.trap_on_grow_failure
			assert config.preopened_directories.len == 0 && config.environment.len == 0 && config.arguments.len == 0 && !config.network
			assert data.host.plugin_id == 'fixture'
			journal_step(journal, 'create-store') or { return err }
			return 44
		}
		set_fuel:           fn (context &EngineContext, _ u64, amount u64) ! {
			journal := engine_journal(context)

			journal_step(journal, 'fuel') or { return err }
			mut state := <-journal
			state.fuel = amount
			journal <- state
		}
		set_epoch_deadline: fn (context &EngineContext, _ u64, ticks u64) {
			journal := engine_journal(context)

			assert ticks == 1
			journal_step(journal, 'deadline') or { panic(err) }
		}
		instantiate:        fn (context &EngineContext, _ u64, _ u64, mut data StoreData) !u64 {
			journal := engine_journal(context)

			assert data.host.active_fuel == 5_000_000_000
			data.epoch_check(time.sys_mono_now()) or { return err }
			journal_step(journal, 'instantiate') or { return err }
			return 55
		}
		load:               fn (context &EngineContext, index u64, _ u64, _ u64) !u64 {
			journal := engine_journal(context)

			name := if index == 1 {
				'plugin'
			} else {
				optional_probe_order[int(index - 100)].clone()
			}
			journal_step(journal, 'load:${name}') or { return err }
			return index + 1000
		}
		invoke:             fn (context &EngineContext, _ u64, request &CallRequest, mut data StoreData) GuestReply {
			journal := engine_journal(context)

			mut state := <-journal
			state.requests << request.clone()
			state.invocations << data.host.invocation.clone()
			state.interactive << data.host.interactive
			state.user_invoked << data.host.user_invoked
			state.prompts << (data.host.action_prompt_client or { ''.to_owned() })
			data.host.open_tasks << state.new_tasks.clone()
			data.write_stderr(&state.stderr) or { panic(err) }
			refill := state.refill
			reply := state.reply.clone()
			journal <- state
			if refill {
				data.host.renew_background(time.sys_mono_now())
				data.refill_task_fuel() or { panic(err) }
			}
			return reply
		}
		release_store:      fn (context &EngineContext, _ u64) {
			journal := engine_journal(context)

			journal_step(journal, 'release-store') or { panic(err) }
		}
		release_instance:   fn (context &EngineContext, _ u64) {
			journal := engine_journal(context)

			journal_step(journal, 'release-instance') or { panic(err) }
		}
		release_component:  fn (context &EngineContext, _ u64) {
			journal := engine_journal(context)

			journal_step(journal, 'release-component') or { panic(err) }
		}
		release_engine:     fn (context &EngineContext, _ u64) {
			journal := engine_journal(context)

			journal_step(journal, 'release-engine') or { panic(err) }
		}
	}
	engine := new_engine(services) or { panic(err) }
	component := engine.compile_bytes(&[]u8{len: 8}) or { panic(err) }
	return Fixture{ journal: journal, engine: engine, component: component }
}

struct TestHostContext implements Drop {
	journal chan Journal
}

fn (_ &TestHostContext) name() string { return 'test full host' }

fn (mut context TestHostContext) drop() {
	journal_step(context.journal, 'host-context-drop') or { panic(err) }
}

fn host_journal(context &withost.HostContext) chan Journal {
	if context is TestHostContext { return context.journal }
	panic('wrong fixture host context')
}

fn (fixture &Fixture) setup() RuntimeSetup {
	journal := fixture.journal
	return RuntimeSetup{
		plugin_id: 'fixture'.to_owned()
		version:   '1.0.0'.to_owned()
		host:      withost.HostApi{
			context:  TestHostContext{ journal: journal }
			task_end: fn (context &withost.HostContext, id u64) ! {
				journal := host_journal(context)
				mut state := <-journal
				state.ended << id
				journal <- state
			}
		}
	}
}

fn (fixture &Fixture) runtime() Runtime {
	return instantiate(&fixture.engine, &fixture.component, fixture.setup()) or { panic(err) }
}

fn test_instantiation_native_order_and_failure_cleanup() {
	for failure in ['prepare', 'probe:plugin', 'instantiate', 'load:plugin', 'load:syntax-provider'] {
		fixture := fixture()
		mut state := <-fixture.journal
		state.optional = ['syntax-provider']
		state.failure = failure.clone()
		fixture.journal <- state
		if _ := instantiate(&fixture.engine, &fixture.component, fixture.setup()) {
			assert false, failure
		}
		observed := <-fixture.journal
		assert 'release-store' in observed.steps
		if failure != 'prepare' {
			assert 'release-prepared' in observed.steps
		}
		if failure.starts_with('load:') {
			assert 'release-instance' in observed.steps
		}
		assert observed.steps.index('fuel') < observed.steps.index('prepare')
		fixture.journal <- observed
	}
	fixture := fixture()
	mut initial := <-fixture.journal
	initial.optional = optional_probe_order.clone()
	initial.failure = 'probe:syntax-provider'
	fixture.journal <- initial
	mut runtime := fixture.runtime()
	assert !runtime.has_syntax()
	assert runtime.has_run_anything()
	observed := <-fixture.journal
	loaded := observed.steps.filter(it.starts_with('load:'))
	mut expected := optional_load_before_plugin.map('load:' + it)
	expected << 'load:plugin'
	expected << optional_load_after_plugin.filter(it != 'syntax-provider').map('load:' + it)
	assert loaded == expected
	fixture.journal <- observed
	runtime.drop()
}

fn test_calls_preserve_host_context_cleanup_and_guest_trap_distinction() {
	fixture := fixture()
	mut state := <-fixture.journal
	state.optional = ['view-provider', 'providers', 'file-actions']
	state.reply = GuestReply{ text: 'ok' }
	state.new_tasks = [u64(7), 8]
	fixture.journal <- state
	mut runtime := fixture.runtime()
	command := 'run'
	result := runtime.run_command(&command, none, withost.Invocation{ client: 'window', workspace_root: '/root', selected_paths: ['a'], command_chain: ['parent'] }) or { panic(err) }
	assert result.present && result.value == 'ok'
	assert runtime.store.host.invocation.client == none
	assert !runtime.store.host.interactive && !runtime.store.host.user_invoked
	assert runtime.store.host.open_tasks.len == 0
	observed := <-fixture.journal
	assert observed.ended == [u64(7), 8]
	assert observed.interactive == [true] && observed.user_invoked == [true]
	assert observed.invocations[0].selected_paths == ['a']
	assert observed.invocations[0].command_chain == ['parent']
	assert observed.requests[0].invocation_resource != none
	fixture.journal <- observed
	mut guest := <-fixture.journal
	guest.reply = GuestReply{ guest_error: GuestError{ kind: .cancelled } }
	guest.new_tasks = []u64{}
	fixture.journal <- guest
	if _ := runtime.run_command(&command, none, withost.Invocation{}) {
		assert false
	} else {
		assert err is CallError
		if err is CallError {
			assert !err.is_trap && err.guest.kind == .cancelled
		}
	}
	mut trapped := <-fixture.journal
	trapped.reply = GuestReply{ trap: Trap{ kind: .out_of_fuel } }
	trapped.stderr = 'old\nfirst\nsecond\nthird\nfourth\nnote: suppressed\n'.bytes()
	trapped.refill = true
	fixture.journal <- trapped
	if _ := runtime.run_command(&command, none, withost.Invocation{}) {
		assert false
	} else {
		assert err is CallError
		assert err.msg().starts_with('exceeded its CPU budget (60000000000 fuel per call)')
		assert err.msg().ends_with('first\nsecond\nthird\nfourth')
		assert !err.msg().contains('note:')
	}
	assert runtime.store.host.open_tasks.len == 0
	assert runtime.store.drain_stderr() == ''
}

fn test_cache_hit_corruption_fallback_and_api_validation() {
	fixture := fixture()
	directory := os.join_path(os.temp_dir(), 'pluginruntime-cache-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(directory) or { panic(err) }
	defer { os.rmdir_all(directory) or {} }
	wasm := os.join_path(directory.clone(), 'module.wasm')
	os.write_file(wasm, 'component') or { panic(err) }
	first := fixture.engine.compile_cached(&wasm, &directory) or { panic(err) }
	_ := first
	name := fixture.engine.precompile(&wasm, &directory) or { panic(err) }
	assert name.ends_with('-fedcba9876543210.cwasm')
	second := fixture.engine.compile_cached(&wasm, &directory) or { panic(err) }
	_ := second
	observed := <-fixture.journal
	assert observed.compile_count == 2 // Initial fixture component plus first miss.
	fixture.journal <- observed
	cache := os.join_path(directory.clone(), name.clone())
	os.write_file(cache, 'corrupt') or { panic(err) }
	third := fixture.engine.compile_cached(&wasm, &directory) or { panic(err) }
	_ := third
	assert os.read_file(cache) or { panic(err) } == 'compiled'
	built := fixture.engine.check_component(&fixture.component) or { panic(err) }
	assert !built.present
	mut foreign := <-fixture.journal
	foreign.imports = ['unapproved:package/interface@1.0.0']
	fixture.journal <- foreign
	component := fixture.engine.compile_bytes(&[]u8{}) or { panic(err) }
	if _ := fixture.engine.check_component(&component) {
		assert false
	} else {
		assert err.msg().contains('does not provide')
	}
}

fn test_provider_limits_fallbacks_utf16_and_interaction_flags() {
	fixture := fixture()
	mut state := <-fixture.journal
	state.optional = ['providers', 'completion-list-provider', 'run-configuration-completion',
		'view-provider', 'file-actions', 'language-features']
	state.reply = GuestReply{ completions: [WitCompletionItem{ label: 'long'.repeat(100), insert_text: 'x' }], incomplete: true }
	fixture.journal <- state
	mut runtime := fixture.runtime()
	doc := ProviderDocument{ path: '/x', text: 'a😀b' }
	completion := runtime.provide_completion_list(&doc, Pos{}, none, time.second) or { panic(err) }
	assert completion.incomplete
	assert completion.items[0].label.len == 256
	mut completing := <-fixture.journal
	completing.reply = GuestReply{
		run_completions: [
			WitRunConfigCompletion{ label: 'valid', replace_start: 1, replace_end: 3 },
			WitRunConfigCompletion{ label: 'outside', replace_start: 0, replace_end: 5 },
			WitRunConfigCompletion{ label: 'reversed', replace_start: 2, replace_end: 1 },
		]
	}
	fixture.journal <- completing
	config := 'test'
	field := 'args'
	text := 'a😀b'
	items := runtime.run_configuration_complete(&config, &field, &text, 3, withost.Invocation{}, time.second) or { panic(err) }
	assert items.len == 1 && items[0].insert == 'valid'
	view := 'view'
	runtime.view_event(&view, ViewEvent{ kind: .message }, withost.Invocation{ client: 'w' }) or { panic(err) }
	runtime.view_event(&view, ViewEvent{ kind: .button }, withost.Invocation{ client: 'w' }) or { panic(err) }
	action := CodeAction{ file_action: true }
	_ := runtime.resolve_code_action(&doc, &action, withost.Invocation{ client: 'prompt-window' }, time.second) or { panic(err) }
	observed := <-fixture.journal
	assert observed.user_invoked == [false, false, false, true, false]
	assert observed.interactive == [false, false, true, true, false]
	assert observed.prompts.last() == 'prompt-window'
	assert observed.requests.last().export_handle != 0
	fixture.journal <- observed
	assert runtime.store.host.action_prompt_client == none
}

// Plain callbacks borrow explicit owned contexts. No closure capture retains a
// dangling backend, and the weak ticker must not keep the final owner alive.
fn release_context_fixture() chan Journal {
	fixture := fixture()
	mut runtime := fixture.runtime()
	runtime.drop()
	observed := <-fixture.journal
	assert observed.steps.filter(it == 'host-context-drop').len == 1
	assert 'engine-context-drop' !in observed.steps
	fixture.journal <- observed
	return fixture.journal
}

fn test_backend_contexts_release_after_the_final_owner() {
	journal := release_context_fixture()
	deadline := time.sys_mono_now() + i64(time.second)
	for {
		observed := <-journal
		finished := 'engine-context-drop' in observed.steps
		if finished {
			assert observed.steps.filter(it == 'release-engine').len == 1
			assert observed.steps.filter(it == 'engine-context-drop').len == 1
		}
		journal <- observed
		if finished { return }
		assert time.sys_mono_now() < deadline
		time.sleep(time.millisecond)
	}
}
