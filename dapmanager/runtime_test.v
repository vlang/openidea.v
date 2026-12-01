module dapmanager

import os
import sync.arc
import time
import x.json2

struct RecordedCall implements IClone {
pub:
	name    string
	session u64
	args    json2.Any
	timeout time.Duration
}

struct FixtureState {
mut:
	calls                      []RecordedCall
	caps                       json2.Any = json2.Any({
		'supportsConfigurationDoneRequest': json2.Any(true)
		'supportsFunctionBreakpoints':      json2.Any(true)
		'supportsDataBreakpoints':          json2.Any(true)
		'supportsSetVariable':              json2.Any(true)
		'supportsReadMemoryRequest':        json2.Any(true)
		'supportsDisassembleRequest':       json2.Any(true)
		'supportsSteppingGranularity':      json2.Any(true)
		'supportsStepInTargetsRequest':     json2.Any(true)
		'supportsRestartFrame':             json2.Any(true)
	})
	next_ticket                u64 = 1
	tickets                    map[u64]string
	responses                  map[string]json2.Any
	managers                   []WeakDebugManager
	launch_after_configuration bool
	early_launch               bool
	fail_initialize            bool
	fail_cargo                 bool
	close_initialize           bool
	cancel_initialize          bool
	fail_wait                  bool
	wait_kind                  ErrorKind = .failed
	fail_breakpoints           bool
	block_breakpoints          bool
	breakpoint_started         chan bool = chan bool{cap: 1}
	fail_first_stack           bool
	stack_calls                int
	second_stop                bool
	auto_lazy                  bool
	stopped_during_threads     bool
	cancel                     CancellationToken = new_cancellation_token()
}

struct FixtureCell implements Drop {
mut:
	state chan FixtureState
}

fn (mut c FixtureCell) drop() {
	mut st := <-c.state
	for i in 0 .. st.managers.len { st.managers[i].drop() }
	st.managers = []WeakDebugManager{}
	st.cancel.drop()
	c.state.close()
}

struct Fixture implements IClone, Drop {
	cell arc.Arc[FixtureCell]
}

fn fixture() Fixture {
	state := chan FixtureState{cap: 1}
	state <- FixtureState{}
	return Fixture{ cell: arc.new(FixtureCell{ state: state }) }
}

fn (f &Fixture) clone() Fixture { return Fixture{ cell: f.cell.clone() } }

fn (mut f Fixture) drop() { f.cell.drop() }

struct FixtureContext implements Drop {
mut:
	fixture Fixture
}

fn (c &FixtureContext) description() string { return 'typed deterministic DAP primitive fixture' }

fn (mut c FixtureContext) drop() { c.fixture.drop() }

fn context_fixture(ctx &DependencyContext) &FixtureCell {
	if ctx is FixtureContext { return ctx.fixture.cell.get() }
	panic('wrong test dependency context')
}

fn (f &Fixture) calls() []RecordedCall {
	mut st := <-f.cell.get().state
	defer { f.cell.get().state <- st }
	return st.calls.clone()
}

fn (f &Fixture) names() []string { return f.calls().map(it.name.clone()) }

fn (f &Fixture) clear_calls() {
	mut st := <-f.cell.get().state
	st.calls = []RecordedCall{}
	f.cell.get().state <- st
}

fn (f &Fixture) reply(command string, value json2.Any) {
	mut st := <-f.cell.get().state
	st.responses[command] = value
	f.cell.get().state <- st
}

fn record(ctx &DependencyContext, name string, session u64, args json2.Any, timeout time.Duration) {
	cell := context_fixture(ctx)
	mut st := <-cell.state
	st.calls << RecordedCall{ name: name, session: session, args: args, timeout: timeout }
	cell.state <- st
}

fn mock_resolve(ctx &DependencyContext, adapter string, cwd string) !AdapterSpec {
	cell := context_fixture(ctx)
	mut st := <-cell.state
	lazy := st.auto_lazy
	cell.state <- st
	return AdapterSpec{ adapter: adapter.clone(), command: adapter, cwd: cwd, resolve_lazy_variables: lazy }
}

fn mock_browser(_ &DependencyContext, args json2.Any, _ string) !json2.Any { return args }

fn mock_launch(ctx &DependencyContext, spec &AdapterSpec, port ?u16, cancel &CancellationToken) !AdapterIo {
	check_cancel(cancel) or { return err }
	record(ctx, 'launch_adapter', 0, json2.Any({
		'command': json2.Any(spec.command.clone())
		'cwd':     json2.Any(spec.cwd.clone())
		'args':    j_values_strings(&spec.args)
	}), 0)
	cell := context_fixture(ctx)
	mut st := <-cell.state
	after := st.launch_after_configuration
	cell.state <- st
	return AdapterIo{ handle: 9, port: port, launch_after_configuration: after }
}

fn mock_open(ctx &DependencyContext, io &AdapterIo) !u64 {
	record(ctx, 'open_connection', 0, obj(), 0)
	return io.handle
}

fn mock_release(ctx &DependencyContext, _ &AdapterIo) ! { record(ctx, 'release_io', 0, obj(), 0) }

fn mock_request(ctx &DependencyContext, s &Session, command string, args json2.Any, timeout time.Duration, cancel &CancellationToken) !json2.Any {
	check_cancel(cancel) or { return err }
	record(ctx, command.clone(), s.id(), j_clone(&args), timeout)
	cell := context_fixture(ctx)
	mut st := <-cell.state
	if command == 'initialize' {
		failed := st.fail_initialize
		closed := st.close_initialize
		cancelled_start := st.cancel_initialize
		caps := j_clone(&st.caps)
		if cancelled_start { st.cancel.cancel() }
		cell.state <- st
		if closed {
			s.mark_closed()
			return failure(.closed, 'closed')
		}
		if failed { return failure(.failed, 'initialize rejected') }
		if cancelled_start { return cancelled() }
		return caps
	}
	if command == 'stackTrace' && st.fail_first_stack {
		st.stack_calls++
		call := st.stack_calls
		cell.state <- st
		if call == 1 || call == 3 { return failure(.failed, 'frame source lookup failed') }
		return parse_json(if call == 2 {
			'{"totalFrames":3,"stackFrames":[{"id":1,"name":"top","line":1,"column":1}]}'
		} else {
			'{"stackFrames":[{"id":3,"name":"bottom","line":9,"column":2}]}'
		})
	}
	response := j_get(&json2.Any(st.responses.clone()), command) or { obj() }
	stop_threads := st.stopped_during_threads && command == 'threads'
	cell.state <- st
	if command in ['disconnect', 'terminate'] {
		if !s.snapshot().terminated { s.emit(DebugEvent{ kind: .terminated }) }
		s.mark_terminated()
	}
	if stop_threads { s.record_stop(i64(99), false) }
	return response
}

fn mock_send(ctx &DependencyContext, s &Session, command string, args json2.Any, cancel &CancellationToken) !u64 {
	check_cancel(cancel) or { return err }
	record(ctx, 'send:' + command.clone(), s.id(), args, 0)
	cell := context_fixture(ctx)
	mut st := <-cell.state
	id := st.next_ticket
	st.next_ticket++
	st.tickets[id] = command
	cell.state <- st
	return id
}

fn mock_wait(ctx &DependencyContext, s &Session, ticket u64, cancel &CancellationToken) !json2.Any {
	check_cancel(cancel) or { return err }
	cell := context_fixture(ctx)
	mut st := <-cell.state
	mut command := ''
	for id, name in st.tickets { if id == ticket { command = name.clone() } }
	failed := st.fail_wait
	wait_kind := st.wait_kind
	cell.state <- st
	record(ctx, 'wait:' + command, s.id(), obj(), 0)
	if failed { return failure(wait_kind, 'launch rejected') }
	return obj()
}

fn mock_startup(ctx &DependencyContext, s &Session, wait StartupWait, cancel &CancellationToken) !StartupSignal {
	check_cancel(cancel) or { return err }
	cell := context_fixture(ctx)
	mut st := <-cell.state
	early := st.early_launch
	cell.state <- st
	record(ctx, if wait.wait_reply { 'race' } else { 'await-initialized' }, s.id(), obj(), wait.timeout)
	if wait.wait_reply && early { return .launch_answered }
	if early && wait.timeout > 0 { return .timed_out }
	s.mark_initialized()
	return .initialized
}

fn mock_discard(ctx &DependencyContext, s &Session, _ u64) ! {
	record(ctx, 'discard_reply', s.id(), obj(), 0)
}

fn mock_loop(ctx &DependencyContext, manager WeakDebugManager, session Session) ! {
	record(ctx, 'event_loop', session.id(), obj(), 0)
	cell := context_fixture(ctx)
	mut st := <-cell.state
	st.managers << manager
	cell.state <- st
}

fn mock_drain(ctx &DependencyContext, session Session) ! {
	record(ctx, 'drain_output', session.id(), obj(), 0)
}

fn mock_close(ctx &DependencyContext, s &Session) ! {
	record(ctx, 'close', s.id(), obj(), 0)
	s.mark_closed()
}

fn mock_kill(ctx &DependencyContext, s &Session) ! { record(ctx, 'kill', s.id(), obj(), 0) }

fn mock_stderr(_ &DependencyContext, _ &Session) []string { return ['fatal adapter stderr'] }

fn mock_operation(ctx &DependencyContext, s &Session, operation SessionOperation, args json2.Any, _ &CancellationToken) !json2.Any {
	record(ctx, 'op:' + operation.str(), s.id(), j_clone(&args), 0)
	if operation in [.wait_debuggee, .wait_debuggee_detach] {
		cell := context_fixture(ctx)
		mut st := <-cell.state
		second := st.second_stop
		mut managers := []WeakDebugManager{}
		if second && st.managers.len > 0 { managers << st.managers[0].clone() }
		cell.state <- st
		for i in 0 .. managers.len {
			if manager := managers[i].upgrade() {
				mut m := manager
				m.stop(s.id()) or { panic(err) }
				m.drop()
			}
			managers[i].drop()
		}

		s.mark_terminated()
	}
	return args
}

fn mock_mirror(_ &DependencyContext, _ string) !SourceMirror {
	return SourceMirror{ handle: 1, root: '/native/source-mirror' }
}

fn mock_link(_ &DependencyContext, _ &Session, _ JdwpTarget) !JdwpLink {
	return JdwpLink{ handle: 1, port: 5006 }
}

fn mock_breakpoints(ctx &DependencyContext, s &Session, path string, list &[]Breakpoint, temp ?u32, cancel &CancellationToken) ![]BreakpointState {
	check_cancel(cancel) or { return err }
	mut args := json2.Any({
		'path':  json2.Any(path)
		'count': json2.Any(list.len)
	})
	if line := temp { j_put(mut args, 'temporary', json2.Any(line)) }
	record(ctx, 'breakpoints', s.id(), args, 0)
	cell := context_fixture(ctx)
	mut st := <-cell.state
	failed := st.fail_breakpoints
	blocked := st.block_breakpoints
	started := st.breakpoint_started
	cell.state <- st
	if blocked {
		started <- true
		for !cancel.is_cancelled() { time.sleep(time.millisecond) }
		return cancelled()
	}
	if failed { return failure(.failed, 'breakpoint rejected') }
	mut result := []BreakpointState{}
	for b in list {
		result << BreakpointState{
			line:     b.line
			verified: b.enabled
			message:  if b.enabled {
				?string('session:${s.id()}')
			} else {
				?string('Disabled')
			}
		}
	}
	return result
}

fn mock_functions(ctx &DependencyContext, s &Session, list &[]FunctionBreakpoint, cancel &CancellationToken) ![]BreakpointState {
	check_cancel(cancel) or { return err }
	record(ctx, 'functions', s.id(), json2.Any(list.len), 0)
	mut result := []BreakpointState{}
	for b in list { result << BreakpointState{ verified: b.enabled } }
	return result
}

fn mock_data(ctx &DependencyContext, s &Session, list &[]DataBreakpoint, cancel &CancellationToken) ![]BreakpointState {
	check_cancel(cancel) or { return err }
	record(ctx, 'data', s.id(), json2.Any(list.len), 0)
	mut result := []BreakpointState{}
	for b in list { result << BreakpointState{ verified: b.enabled } }
	return result
}

fn mock_arm(ctx &DependencyContext, s &Session, _ &[]ExceptionClassBreakpoint, _ bool, cancel &CancellationToken) ! {
	check_cancel(cancel) or { return err }
	record(ctx, 'arm_exceptions', s.id(), obj(), 0)
}

fn mock_event(ctx &SinkContext, id u64, event DebugEvent) {
	if ctx is FixtureContext {
		mut st := <-ctx.fixture.cell.get().state
		st.calls << RecordedCall{ name: 'event:' + event.kind.str(), session: id, args: json2.Any(event.path.clone()) }
		ctx.fixture.cell.get().state <- st
	}
}

fn mock_release_resources(ctx &DependencyContext, resources SessionResources) {
	mut links := []json2.Any{}
	for id in resources.jdwp_links { links << json2.Any(id) }
	record(ctx, 'release_resources', resources.connection, json2.Any(links), 0)
}

fn mock_cargo(ctx &DependencyContext, build &CargoBuild, cancel &CancellationToken) !string {
	check_cancel(cancel) or { return err }
	record(ctx, 'cargo_build', build.session, j_values_strings(&build.args), 0)
	cell := context_fixture(ctx)
	mut st := <-cell.state
	failed := st.fail_cargo
	cell.state <- st
	if failed { return failure(.failed, 'cargo build failed') }
	return '/workspace/project/target/debug/app'
}

fn mock_owner(f &Fixture, key string) SessionOwner {
	return session_owner(key, event_sink(FixtureContext{ fixture: f.clone() }, mock_event))
}

fn mock_dependencies(f &Fixture) Dependencies {
	return Dependencies{ release_resources: mock_release_resources, context: FixtureContext{ fixture: f.clone() }, resolve_adapter: mock_resolve, cargo_build: mock_cargo, set_browser_profile: mock_browser, launch: mock_launch, open_connection: mock_open, release_io: mock_release, request: mock_request, send_request: mock_send, wait_reply: mock_wait, wait_startup: mock_startup, discard_reply: mock_discard, event_loop: mock_loop, drain_output: mock_drain, close_connection: mock_close, kill_processes: mock_kill, stderr_tail: mock_stderr, session_operation: mock_operation, source_mirror: mock_mirror, start_jdwp_link: mock_link, send_breakpoints: mock_breakpoints, send_function_breakpoints: mock_functions, send_data_breakpoints: mock_data, arm_exception_classes: mock_arm }
}

fn parse_json(text string) json2.Any { return j_decode(text) or { panic(err) } }

fn launch_config(adapter string) LaunchConfig {
	return LaunchConfig{ name: 'test', adapter: adapter, request: 'launch', cwd: '/workspace/project' }
}

fn test_launch_arguments_merge_types_and_validation() {
	config := LaunchConfig{
		name:       'base'
		adapter:    'codelldb'
		request:    'launch'
		program:    'app'
		args:       ['first']
		cwd:        '/tmp'
		env:        {
			'BASE': '1'
		}
		extra_json: '{"name":"override","args":["second"],"env":null,"custom":{"x":1}}'
	}
	args := launch_arguments(&config) or { panic(err) }
	assert j_text(&args, 'type') or { '' } == 'lldb'
	assert j_text(&args, 'name') or { '' } == 'override'
	assert j_get(&args, 'env') or { obj() } is json2.Null
	assert config.args == ['first']
	for text in ['[]', 'null', 'true', '"text"', '{'] {
		if _ := launch_arguments(&LaunchConfig{ extra_json: text }) {
			assert false, 'invalid launch JSON accepted'
		}
	}
	test_value_0 := parse_json('{"name":"  retained  "}')
	assert child_name(&test_value_0, 'parent') == '  retained  '
	test_value_1 := parse_json('{"name":"about:blank"}')
	assert child_name(&test_value_1, 'parent') == 'parent'
	test_value_2 := parse_json('{"name":"  "}')
	assert child_name(&test_value_2, 'parent') == 'parent'
}

const port_calls = arc.new_atomic(0)

fn selected_port() !u16 {
	_ = port_calls.add(1)
	return u16(43210)
}

fn unavailable_port() !u16 { return error('no port') }

fn test_free_port_is_lazy_cached_and_preserves_parent_array_keys() {
	port_calls.store(0)
	mut args := parse_json(r'{"port":"${freePort}","attachSimplePort":["${freePort}"],"env":{"P":"${freePort}"},"args":["--inspect=${freePort}"],"other":"${freePort}"}')
	substitute_free_port(mut args, selected_port) or { panic(err) }
	assert port_calls.load() == 1
	assert j_unsigned(&args, 'port') or { 0 } == 43210
	values := j_list(&args, 'attachSimplePort')
	assert j_u64(&values[0]) or { 0 } == 43210
	env := j_get(&args, 'env') or { panic('env') }
	assert j_text(&env, 'P') or { '' } == '43210'
	assert j_text(&args, 'other') or { '' } == '43210'
	mut unused := parse_json('{"port":12}')
	substitute_free_port(mut unused, unavailable_port) or { panic(err) }
	mut needed := parse_json(r'{"port":"${freePort}"}')
	if _ := substitute_free_port(mut needed, unavailable_port) {
		assert false
	}
	assert j_text(&needed, 'port') or { '' } == free_port_placeholder
}

fn test_debug_server_address_validation_removes_the_marker() {
	for item in ['4711', '"4711"', '"  [::1]:4711 "', '"remote.example:4711"', '"+4711"'] {
		mut args := parse_json('{"debugServer":' + item + '}')
		got := take_debug_server(mut args) or { panic(err) }
		if server := got.server {
			assert server.port == 4711
		} else {
			panic('server missing')
		}
		assert !j_contains(&args, 'debugServer')
	}
	for item in ['0', '65536', '4711.0', '-1', 'true', 'null', '"0"', '"host:70000"', '"host:4.1"',
		'{}'] {
		mut args := parse_json('{"debugServer":' + item + '}')
		if _ := take_debug_server(mut args) {
			assert false, 'invalid server ' + item
		}
		assert !j_contains(&args, 'debugServer')
	}
	mut absent := obj()
	got := take_debug_server(mut absent) or { panic(err) }
	assert got.server == none
}

fn test_subprocess_loopback_and_flutter_uri_boundaries() {
	spec := AdapterSpec{ server_host: 'retained.remote' }
	test_value_3 := parse_json('{"subProcessId":0,"connect":{"port":0}}')
	kept := subprocess_connection(&test_value_3, &spec) or { panic('child') }
	assert kept.spec.server_host or { '' } == 'retained.remote'
	for host in ['localhost', '127.0.0.1', '127.3.2.1', '::1', '0:0:0:0:0:0:0:1', '0::1', '::0001'] {
		test_value_4 := parse_json('{"subProcessId":1,"connect":{"host":"' + host + '","port":9000}}')
		child := subprocess_connection(&test_value_4, &spec) or { panic(host.clone()) }
		assert child.spec.server_host == none, host
	}
	for host in ['127.00.0.1', '::ffff:127.0.0.1', '127.1', 'remote'] {
		assert !loopback(host)
	}
	test_value_5 := parse_json('{"subProcessId":1,"connect":{"port":65536}}')
	assert subprocess_connection(&test_value_5, &spec) == none
	assert source_path('file:///a%20b/%ZZ') or { '' } == '/a b/%ZZ'
	assert source_path('file:/a%2') or { '' } == '/a%2'
	assert source_path('file://remote/a') == none
	assert source_path('file:/bad%FF') == none
	assert source_path('/plain/path') == none
	test_value_6 := parse_json('{"kind":"navigate","data":{"resolvedFileUri":"file:///a%20b","line":0,"column":2}}')
	event := flutter_navigation(&test_value_6) or { panic('navigate') }
	assert event.path == '/a b' && event.line == 0 && event.column == 1
	test_value_7 := parse_json('{"kind":"navigate","data":{"fileUri":"file:///a"}}')
	assert flutter_navigation(&test_value_7) == none
}

fn test_conversions_keep_exact_integer_and_optional_semantics() {
	test_value_8 := parse_json('{"id":9223372036854775807,"name":"f","line":0,"column":3,"presentationHint":"","source":{"presentationHint":"deemphasize","path":"/a"},"instructionPointerReference":"0xffffffffffffffff"}')
	frame := frame_from(&test_value_8)
	assert frame.id == i64(9223372036854775807) && frame.line == 0 && frame.column == 2
	assert frame.presentation_hint or { 'missing' } == ''
	assert frame.instruction_pointer_reference or { '' } == '0xffffffffffffffff'
	test_value_9 := parse_json('{"name":"x","value":"v","type":"","variablesReference":2147483648,"evaluateName":"","presentationHint":{"lazy":true},"memoryReference":""}')
	var := variable_from(&test_value_9)
	assert var.type_name == none && var.lazy && var.variables_reference == i64(2147483648) && var.memory_reference == none
	assert var.evaluate_name or { 'missing' } == ''
	test_value_10 := parse_json('{"exceptionBreakpointFilters":[{"filter":"uncaught","default":true},{"filter":"all"},{"label":"invalid"}]}')
	filters := exception_filters_from(&test_value_10)
	assert filters.len == 2
	enabled := enabled_filters(&filters, &{
		'uncaught':      true
		'java:uncaught': false
		'all':           true
	}, 'java')
	assert enabled == ['all']
	test_value_11 := parse_json('{"changedClasses":["A",2,"B"],"errorMessage":""}')
	result := hot_swap_result(&test_value_11)
	assert result.changed_classes == ['A', 'B'] && result.error_message == none
	assert hot_code_replace_type(json2.Any(-2)) == 'WARNING'
	assert hot_code_replace_type(json2.Any(f64(2))) == 'UNKNOWN'
}

fn test_offline_breakpoint_store_replaces_and_isolates_owners() {
	mut m := new()
	defer { m.drop() }
	first := m.set_breakpoints('one', '/a', [Breakpoint{ line: 3, enabled: true },
		Breakpoint{ line: 5 }]) or { panic(err) }
	assert first.len == 2 && !first[0].verified && (first[1].message or { '' }) == 'Disabled'
	_ = m.set_breakpoints('two', '/a', [Breakpoint{ line: 9, enabled: true }]) or { panic(err) }
	m.replace_breakpoints('one', {
		'/b':     [Breakpoint{ line: 7, enabled: true }]
		'/empty': []Breakpoint{}
	}) or { panic(err) }
	lines, _, _ := m.breakpoints('one')
	assert lines.keys() == ['/b']
	assert m.stored_breakpoints('one', '/a').len == 0
	assert m.stored_breakpoints('two', '/a')[0].line == 9
	assert m.breakpoint_states('/a').len == 0
	test_value_12 := obj()
	assert m.update_breakpoint_state('/missing', 0, &test_value_12) == false
	m.forget_breakpoints('one')
	empty, _, _ := m.breakpoints('one')
	assert empty.len == 0
	funcs := m.set_function_breakpoints('one', [FunctionBreakpoint{ name: 'f', enabled: false }]) or { panic(err) }
	assert funcs.len == 1 && (funcs[0].message or { '' }) == 'Disabled'
}

fn test_configuration_orders_requests_and_shutdown_releases_contexts() {
	mut f := fixture()
	defer { f.drop() }
	base := f.cell.strong_count()
	mut m := with_launcher(mock_dependencies(&f))
	_ = m.set_breakpoints('owner', '/a', [Breakpoint{ line: 4, enabled: true }]) or { panic(err) }
	id := m.start(launch_config('native'), mock_owner(&f, 'owner')) or { panic(err) }
	names := f.names()
	assert names.index('event:started') < names.index('event_loop')
	assert names.index('initialize') < names.index('send:launch')
	assert names.index('send:launch') < names.index('race')
	assert names.index('breakpoints') < names.index('configurationDone')
	assert names.index('configurationDone') < names.index('wait:launch')
	assert m.sessions('owner').len == 1 && m.sessions('other').len == 0
	states := m.breakpoint_states('/a')
	assert states[0].verified
	m.stop(id) or { panic(err) }
	assert m.sessions(none).len == 0
	assert f.names().contains('event:terminated')
	m.drop()
	assert f.cell.strong_count() == base, 'callback owner not released'
}

fn test_gdb_delays_launch_and_early_launch_waits_for_initialization() {
	mut f := fixture()
	defer { f.drop() }
	{
		mut st := <-f.cell.get().state
		st.launch_after_configuration = true
		f.cell.get().state <- st
	}
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	id := m.start(launch_config('gdb'), mock_owner(&f, 'o')) or { panic(err) }
	names := f.names()
	assert names.index('configurationDone') < names.index('send:launch')
	m.stop(id) or { panic(err) }
	f.clear_calls()
	{
		mut st := <-f.cell.get().state
		st.launch_after_configuration = false
		st.early_launch = true
		f.cell.get().state <- st
	}
	id2 := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	calls := f.calls()
	assert calls.filter(it.name == 'await-initialized')[0].timeout == init_timeout
	assert f.names().filter(it == 'wait:launch').len == 1
	assert f.names().index('wait:launch') < f.names().index('await-initialized')
	m.stop(id2) or { panic(err) }
}

fn test_failed_and_cancelled_starts_remove_sessions_and_preserve_diagnostics() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	{
		mut st := <-f.cell.get().state
		st.fail_initialize = true
		f.cell.get().state <- st
	}
	if _ := m.start(launch_config('native'), mock_owner(&f, 'o')) {
		assert false
	}
	assert m.sessions(none).len == 0 && f.names().contains('close') && f.names().contains('kill')
	f.clear_calls()
	{
		mut st := <-f.cell.get().state
		st.fail_initialize = false
		st.close_initialize = true
		f.cell.get().state <- st
	}
	if _ := m.start(launch_config('native'), mock_owner(&f, 'o')) {
		assert false
	} else {
		assert err.msg().contains('fatal adapter stderr')
	}
	assert m.sessions(none).len == 0
	{
		mut st := <-f.cell.get().state
		st.close_initialize = false
		st.cancel_initialize = true
		f.cell.get().state <- st
	}
	mut token := new_cancellation_token()
	defer { token.drop() }
	{
		mut st := <-f.cell.get().state
		st.cancel = token.clone()
		f.cell.get().state <- st
	}
	if _ := m.start_with_cancel(launch_config('native'), mock_owner(&f, 'o'), no_custom, BackendHandle{}, token.clone()) {
		assert false
	}
	assert token.is_cancelled() && m.sessions(none).len == 0
}

fn test_owners_first_session_notebook_filtering_and_kotlin_failure_policy() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	_ = m.set_breakpoints('o', '/a', [Breakpoint{ line: 2, enabled: true }]) or { panic(err) }
	_ = m.set_breakpoints('o', 'vscode-notebook-cell:/book#1', [Breakpoint{ line: 1, enabled: true }]) or { panic(err) }
	id := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	f.clear_calls()
	id2 := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	assert m.breakpoint_states('/a')[0].message or { '' } == 'session:${id}'
	assert f.calls().filter(it.name == 'breakpoints').len == 1
	f.clear_calls()
	book := m.start_over(AdapterIo{ handle: 22 }, 'book', notebook_adapter, obj(), mock_owner(&f, 'o'), 'vscode-notebook-cell:/book#') or { panic(err) }
	assert f.calls().filter(it.name == 'breakpoints').len == 2
	{
		mut st := <-f.cell.get().state
		st.fail_breakpoints = true
		f.cell.get().state <- st
	}
	fallback := m.set_breakpoints('o', '/a', [Breakpoint{ line: 3, enabled: true }]) or { panic(err) }
	assert !fallback[0].verified
	kotlin_config := LaunchConfig{ name: 'Kotlin', adapter: 'kotlin-debug-adapter', request: 'attach', extra_json: '{"hostName":"localhost","port":5005}', cwd: '/workspace/project' }
	if _ := m.start(kotlin_config, mock_owner(&f, 'o')) {
		assert false, 'Kotlin breakpoint error must fail startup'
	}
	assert m.sessions(none).len == 3
	m.stop(id) or { panic(err) }
	m.stop(id2) or { panic(err) }
	m.stop(book) or { panic(err) }
}

fn test_force_run_to_restores_lists_and_second_stop_forces() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	_ = m.set_breakpoints('o', '/a', [Breakpoint{ line: 2, enabled: true }]) or { panic(err) }
	_ = m.set_breakpoints('o', '/b', [Breakpoint{ line: 6, enabled: true }]) or { panic(err) }
	_ = m.set_function_breakpoints('o', [FunctionBreakpoint{ name: 'f', enabled: true }]) or { panic(err) }
	_ = m.set_data_breakpoints('o', [DataBreakpoint{ data_id: 'd', enabled: true }]) or { panic(err) }
	id := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	mut session := m.session(id) or { panic(err) }
	defer { session.drop() }
	session.record_stop(i64(1), true)
	f.clear_calls()
	m.run_to(id, 1, '/a', 20, true) or { panic(err) }
	names := f.names()
	assert names.contains('functions') && names.contains('data') && names.index('continue') > names.index('data')
	f.clear_calls()
	m.restore_breakpoints(&session)
	assert f.calls().filter(it.name == 'breakpoints').len == 2
	{
		mut st := <-f.cell.get().state
		st.second_stop = true
		f.cell.get().state <- st
	}
	m.stop(id) or { panic(err) }
	assert session.snapshot().stop_force
}

fn test_stack_fallback_lazy_resolution_and_evaluation_policy() {
	mut f := fixture()
	defer { f.drop() }
	{
		mut st := <-f.cell.get().state
		st.fail_first_stack = true
		st.auto_lazy = true
		f.cell.get().state <- st
	}
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	id := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	frames := m.stack_trace(id, 1) or { panic(err) }
	assert frames.len == 2 && frames[0].id == 1 && frames[1].id == 3
	f.reply('variables', parse_json('{"variables":[{"name":"child","value":"resolved","type":"T","variablesReference":0,"memoryReference":"0x44"}]}'))
	lazy := Variable{ name: 'original', value: 'pending', evaluate_name: 'expr', lazy: true, variables_reference: 8 }
	resolved := m.resolve_variable(id, lazy) or { panic(err) }
	assert resolved.name == 'original' && resolved.value == 'resolved' && (resolved.evaluate_name or { '' }) == 'expr'
	f.reply('evaluate', parse_json('{"result":"42","type":"int","variablesReference":0}'))
	result := m.evaluate_in(id, i64(11), 'expr', 'hover') or { panic(err) }
	assert result.value == '42'
	calls := f.calls().filter(it.name == 'evaluate')
	last_call := calls.last()
	assert j_text(&last_call.args, 'context') or { '' } == 'watch'
	m.stop(id) or { panic(err) }
}

fn test_flutter_rdbg_and_delve_filesystem_helpers() {
	root := os.join_path(os.temp_dir(), 'dapmanager-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(os.join_path(root, 'nested', 'src')) or { panic(err) }
	defer { os.rmdir_all(root) or {} }
	os.write_file(os.join_path(root, 'Gemfile'), 'source "fixture"') or { panic(err) }
	os.write_file(os.join_path(root, 'Gemfile.lock'), 'GEM\n  specs:\n    debug (1.9.2)\n') or { panic(err) }
	mut spec := AdapterSpec{ command: 'rdbg', args: ['--open'] }
	rdbg_command_line(mut spec, &LaunchConfig{
		request: 'launch'
		program: 'a file;literal'
		env:     {
			'K': 'V'
		}
	}, os.join_path(root, 'nested')) or { panic(err) }
	assert spec.command == 'bundle'
	assert spec.args == ['exec', 'rdbg', '--open', '--', 'ruby', '-S', '--', 'a file;literal']
	os.write_file(os.join_path(root, 'pubspec.yaml'), 'dependencies:\n  flutter:\n    sdk: flutter\n') or { panic(err) }
	assert is_flutter_project('/elsewhere', os.join_path(root, 'nested', 'src', 'main.dart'))
	for name in ['__debug_bin', '__debug_bin123', '__debug_bin.exe12', '__debug_bin.go', 'ordinary'] {
		os.write_file(os.join_path(root, name), 'x') or { panic(err) }
	}
	os.mkdir(os.join_path(root, '__debug_bin555')) or { panic(err) }
	remove_delve_binaries(root.clone())
	assert !os.exists(os.join_path(root, '__debug_bin')) && !os.exists(os.join_path(root, '__debug_bin.exe12'))
	assert os.exists(os.join_path(root, '__debug_bin.go')) && os.is_dir(os.join_path(root, '__debug_bin555'))
}

fn test_kotlin_known_threads_follow_generation_and_running_state() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	id := m.start(LaunchConfig{ name: 'kotlin', adapter: 'kotlin-lsp', request: 'attach', cwd: '/project', extra_json: '{"hostName":"127.0.0.1","port":5005}' }, mock_owner(&f, 'o')) or { panic(err) }
	mut s := m.session(id) or { panic(err) }
	defer { s.drop() }
	s.check_thread(999) or { panic(err) }
	s.record_stop(i64(18), true)
	assert s.snapshot().stopped_thread == none
	s.check_thread(18) or { panic(err) }
	if _ := s.check_thread(6) {
		assert false, 'unknown current-stop thread accepted'
	}
	ticket := s.snapshot().stop_seq
	s.saw_threads(ticket, &[ThreadInfo{ id: 6 }])
	s.check_thread(6) or { panic(err) }
	s.check_thread(18) or { panic(err) }
	s.saw_threads(ticket - 1, &[ThreadInfo{ id: 7 }])
	if _ := s.check_thread(7) {
		assert false, 'stale thread reply changed current IDs'
	}
	s.record_stop(none, true)
	s.check_thread(6) or { panic(err) }
	s.record_stop(i64(10), false)
	if _ := s.check_thread(6) {
		assert false
	}
	s.record_continued(none, true)
	s.check_thread(6) or { panic(err) }
	s.step_sent()
	assert s.stop_reason('breakpoint') == 'step'
	assert s.stop_reason('breakpoint') == 'breakpoint'
	s.step_sent()
	s.resume_sent()
	assert s.stop_reason('breakpoint') == 'breakpoint'
	m.stop(id) or { panic(err) }
}

fn test_resume_preserves_newer_stops_and_emits_continued_once() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	id := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	mut s := m.session(id) or { panic(err) }
	defer { s.drop() }
	f.clear_calls()
	s.record_stop(i64(1), false)
	s.record_stop(i64(2), false)
	before := s.snapshot().stop_seq
	s.finish_resume(before, 2, false)
	assert s.snapshot().suspended && (s.snapshot().stopped_thread or { i64(0) }) == 1
	assert s.snapshot().stop_seq == before + 1
	assert f.names().filter(it == 'event:continued').len == 1
	stale := s.snapshot().stop_seq
	s.record_stop(i64(1), false)
	s.finish_resume(stale, 1, false)
	assert s.snapshot().suspended
	assert f.names().filter(it == 'event:continued').len == 1
	s.finish_resume(s.snapshot().stop_seq, 1, false)
	assert !s.snapshot().suspended
	assert f.names().filter(it == 'event:continued').len == 2
	s.finish_resume(s.snapshot().stop_seq, 1, false)
	assert f.names().filter(it == 'event:continued').len == 2
	m.stop(id) or { panic(err) }
}

fn test_network_reply_closed_is_reported_but_dropped_receiver_is_not() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	id := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	mut s := m.session(id) or { panic(err) }
	defer { s.drop() }
	f.clear_calls()
	{
		mut st := <-f.cell.get().state
		st.fail_wait = true
		st.wait_kind = .closed
		f.cell.get().state <- st
	}
	s.mark_closed()
	network_reply_worker(s.clone(), 99)
	assert f.names().filter(it == 'event:js_network_unavailable').len == 1
	{
		mut st := <-f.cell.get().state
		st.wait_kind = .reply_dropped
		f.cell.get().state <- st
	}
	network_reply_worker(s.clone(), 99)
	assert f.names().filter(it == 'event:js_network_unavailable').len == 1
	m.session_closed(&s)
}

fn test_close_releases_jvm_owners_before_retained_session_drops() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	id := m.start(launch_config('native'), mock_owner(&f, 'o')) or { panic(err) }
	mut s := m.session(id) or { panic(err) }
	base := f.cell.strong_count()
	{
		mut backend := backend_handle(FixtureContext{ fixture: f.clone() })
		mut st := <-s.cell.get().state
		st.jvm_inspector = backend.clone()
		st.jdwp_link = [JdwpLink{ handle: 321, inspector: backend.clone() }]
		s.cell.get().state <- st
		backend.drop()
	}
	assert f.cell.strong_count() == base + 1
	m.stop(id) or { panic(err) }
	assert s.ended()
	assert !s.snapshot().jvm_inspector
	assert f.cell.strong_count() == base
	mut link_releases := 0
	for call in f.calls() {
		if call.name == 'release_resources' && j_array(&call.args).len == 1 { link_releases++ }
	}
	assert link_releases == 1
	s.drop()
	m.drop()
	assert f.cell.strong_count() == 1
}

fn test_stop_under_uses_lexical_path_components() {
	assert path_under('/a//b/./c', '/a/b')
	assert !path_under('/a/bc', '/a/b')
	assert path_under('/a/../b', '/a')
	assert !path_under('/a/../b', '/b')
	assert !path_under('a', '.')
	assert path_under('./a', '.')
	assert !path_under('./a', 'a')
	assert path_under('/a', '')
	assert path_under('/a', '/')
	assert !path_under('relative', '/')
	assert path_under('a/', 'a/.')
	$if windows {
		assert path_under('C:\\a\\b', 'c:/a')
		assert !path_under('C:a', 'C:/')
		assert path_under('\\\\server\\share\\a', '//server/share')
	}
}

struct StartReply {
	failed bool
	kind   ErrorKind
}

fn cancellation_start_worker(manager DebugManager, owner SessionOwner, cancellation CancellationToken, reply chan StartReply) {
	mut m := manager
	defer { m.drop() }
	m.start_with_cancel(launch_config('native'), owner, no_custom, BackendHandle{}, cancellation) or {
		reply <- StartReply{ failed: true, kind: as_dap_error(err).kind }
		return
	}
	reply <- StartReply{}
}

fn test_cancel_pending_breakpoint_configuration_stops_promptly() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	_ = m.set_breakpoints('o', '/a', [Breakpoint{ line: 1, enabled: true }]) or { panic(err) }
	mut st := <-f.cell.get().state
	st.block_breakpoints = true
	started := st.breakpoint_started
	f.cell.get().state <- st
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	reply := chan StartReply{cap: 1}
	spawn cancellation_start_worker(m.clone(), mock_owner(&f, 'o'), cancel.clone(), reply)
	mut entered := false
	select {
		_ := <-started {
			entered = true
		}
		2 * time.second {
		}
	}
	assert entered, 'configuration never reached the pending breakpoint request'
	cancel.cancel()
	mut completed := false
	select {
		result := <-reply {
			assert result.failed && result.kind == .cancelled
			completed = true
		}
		1 * time.second {
		}
	}
	assert completed, 'startup cancellation waited for the adapter timeout'
	assert m.sessions(none).len == 0
	assert f.names().contains('close')
}

fn test_dependency_and_finder_contexts_release_without_a_session() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	assert f.cell.strong_count() == 2
	mut finder := backend_handle(FixtureContext{ fixture: f.clone() })
	{
		view := finder.context() or { panic(err) }
		assert view.description() == 'typed deterministic DAP primitive fixture'
	}
	m.set_jvm_finder(finder)
	assert f.cell.strong_count() == 3
	m.set_jvm_finder(BackendHandle{})
	assert f.cell.strong_count() == 2
	m.drop()
	assert f.cell.strong_count() == 1
}

fn test_repeated_breakpoint_snapshots_preserve_owned_store_strings() {
	mut m := new()
	defer { m.drop() }
	_ = m.set_breakpoints('owner', '/src', [Breakpoint{ line: 3, enabled: true, condition: 'condition'.to_owned(), log_message: 'log message'.to_owned() }]) or { panic(err) }
	m.save_states('/src', [BreakpointState{ line: 3, verified: true, message: 'stable verification'.to_owned() }])
	for _ in 0 .. 4 {
		mut lines := m.stored_breakpoints('owner', '/src')
		assert (lines[0].condition or { '' }) == 'condition'
		lines[0].condition = 'changed'
		mut states := m.breakpoint_states('/src')
		assert (states[0].message or { '' }) == 'stable verification'
		states[0].message = 'changed'
	}
	assert (m.stored_breakpoints('owner', '/src')[0].log_message or { '' }) == 'log message'
	assert (m.breakpoint_states('/src')[0].message or { '' }) == 'stable verification'
}

fn test_early_launch_rejection_is_checked_before_configuration() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	{
		mut st := <-f.cell.get().state
		st.early_launch = true
		st.fail_wait = true
		f.cell.get().state <- st
	}
	if _ := m.start(launch_config('native'), mock_owner(&f, 'o')) {
		assert false
	} else {
		assert err.msg() == 'launch rejected'
	}
	assert !f.names().contains('configurationDone')
	assert m.sessions(none).len == 0
}

fn test_cargo_callback_releases_temporary_owner_on_success_and_error() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	config := LaunchConfig{ name: 'rust', adapter: 'codelldb', request: 'launch', cwd: '/workspace/project', extra_json: '{"cargo":{"args":[]}}' }
	id := m.start(config.clone(), mock_owner(&f, 'o')) or { panic(err) }
	cargo_calls := f.calls().filter(it.name == 'cargo_build')
	assert cargo_calls.len == 1 && j_array(&cargo_calls[0].args).len == 0
	m.stop(id) or { panic(err) }
	assert f.cell.strong_count() == 2
	{
		mut st := <-f.cell.get().state
		st.fail_cargo = true
		f.cell.get().state <- st
	}
	if _ := m.start(config, mock_owner(&f, 'o')) {
		assert false
	} else {
		assert err.msg() == 'cargo build failed'
	}
	assert f.cell.strong_count() == 2
	m.drop()
	assert f.cell.strong_count() == 1
}

fn test_unity_order_and_child_page_lifecycle() {
	mut f := fixture()
	defer { f.drop() }
	mut m := with_launcher(mock_dependencies(&f))
	defer { m.drop() }
	_ = m.set_breakpoints('o', '/a', [Breakpoint{ line: 1, enabled: true }]) or { panic(err) }
	unity := m.start(launch_config('unity'), mock_owner(&f, 'o')) or { panic(err) }
	names := f.names()
	assert names.index('wait:launch') < names.index('op:unity_wait_threads')
	assert names.index('op:unity_wait_threads') < names.index('breakpoints')
	assert names.index('configurationDone') < names.index('op:unity_settle')
	assert names.index('op:unity_settle') < names.index('event:initialized')
	assert names.filter(it == 'wait:launch').len == 1
	m.stop(unity) or { panic(err) }
	f.clear_calls()
	parent_id := m.start(launch_config('js-debug'), mock_owner(&f, 'o')) or { panic(err) }
	mut parent := m.session(parent_id) or { panic(err) }
	defer { parent.drop() }
	m.start_child(&parent, 'launch', parse_json('{"type":"pwa-chrome","name":"about:blank"}')) or { panic(err) }
	children := m.sessions('o').filter(it.parent != none)
	assert children.len == 1
	assert (children[0].parent or { u64(0) }) == parent_id
	assert children[0].name == 'test'
	assert f.names().contains('send:enableNetworking')
	page_caps := m.capabilities(children[0].id) or { panic(err) }
	assert page_caps.js_page
	m.stop(parent_id) or { panic(err) }
	assert m.sessions(none).len == 0
	disconnects := f.calls().filter(it.name == 'disconnect')
	assert disconnects.len == 2
	assert disconnects[0].session == children[0].id && disconnects[1].session == parent_id
}
