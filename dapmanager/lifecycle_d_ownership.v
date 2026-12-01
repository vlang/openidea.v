module dapmanager

import os
import sync.arc
import time
import x.json2

fn no_custom(_ string) ?string { return none }

fn debugpy_listens(adapter string, request string, arguments &json2.Any) bool {
	return adapter == 'debugpy' && request == 'attach' && j_contains(arguments, 'listen')
}

fn check_cancel(cancel &CancellationToken) ! { if cancel.is_cancelled() { return cancelled() } }

pub fn (m &DebugManager) start(config LaunchConfig, owner SessionOwner) !u64 {
	return m.start_with(config, owner, no_custom)
}

pub fn (m &DebugManager) start_with(config LaunchConfig, owner SessionOwner, custom_command fn (string) ?string) !u64 {
	return m.start_with_exception_classes(config, owner, custom_command, BackendHandle{})
}

pub fn (m &DebugManager) start_with_exception_classes(config LaunchConfig, owner SessionOwner, custom_command fn (string) ?string, exception_classes BackendHandle) !u64 {
	return m.start_with_cancel(config, owner, custom_command, exception_classes, new_cancellation_token())
}

pub fn (m &DebugManager) start_with_cancel(launch_config LaunchConfig, owner SessionOwner, custom_command fn (string) ?string, exception_classes BackendHandle, cancellation CancellationToken) !u64 {
	mut inputs := StartInputs{ config: launch_config, owner: owner, exception_classes: exception_classes, cancel: cancellation }
	defer { inputs.drop() }
	return m.start_owned(&inputs, custom_command)
}

fn (m &DebugManager) start_owned(inputs &StartInputs, custom_command fn (string) ?string) !u64 {
	config := &inputs.config
	cancel := &inputs.cancel
	check_cancel(cancel) or { return err }
	mut prepared_args := launch_arguments(config) or { return err }
	defer { prepared_args = j_null() }
	if debugpy_listens(config.adapter, config.request, &prepared_args) {
		m.deps().require_debugpy_port(&m.deps().context, &prepared_args) or { return err }
	}
	flutter := j_remove(mut prepared_args, '__flutter') or { json2.Any(false) }
	force_flutter := j_bool(&flutter) or { false }
	device := j_remove(mut prepared_args, '__flutterDevice')
	cwd := if directory := config.cwd { directory.clone() } else { os.getwd() }
	mut spec := m.deps().resolve_adapter(&m.deps().context, config.adapter.clone(), cwd.clone()) or { return err }
	defer { spec = AdapterSpec{} }
	if config.adapter == 'js-debug' {
		prepared_args = m.deps().set_browser_profile(&m.deps().context, j_clone(&prepared_args), cwd.clone()) or { return err }
	}
	if config.adapter == 'kotlin-debug-adapter' {
		if raw := j_remove(mut prepared_args, '__adapterJavaHome') {
			if home := j_string(&raw) {
				spec.env << EnvEntry{ key: 'JAVA_HOME', value: home.clone() }
			}
		}
	}
	if config.adapter == 'delve' {
		for k, v in config.env { spec.env << EnvEntry{ key: k.clone(), value: v.clone() } }
	}
	if config.adapter == 'rdbg' {
		rdbg_command_line(mut spec, config, cwd.clone()) or { return err }
	}
	if config.adapter == 'dart' {
		program := j_text(&prepared_args, 'program')
		if force_flutter || is_flutter_project(cwd.clone(), program) {
			if spec.command == 'dart' { spec.command = 'flutter' }
			if d := device { add_flutter_device(mut prepared_args, j_clone(&d)) }
		}
	}
	if command := custom_command(spec.command.clone()) { spec.command = command.clone() }
	if config.adapter == 'debugpy' {
		if launcher := j_text(&prepared_args, 'debugLauncherPython') {
			spec.command = launcher.clone()
		} else if python := j_get(&prepared_args, 'python') {
			if text := j_string(&python) {
				spec.command = text.clone()
			} else if python is []json2.Any {
				if python.len > 0 {
					if text := j_string(&python[0]) { spec.command = text.clone() }
				}
			}
		}
	}
	id := m.next_id()
	server_result := take_debug_server(mut prepared_args) or { return err }
	mut port := ?u16(none)
	if server := server_result.server {
		spec.server_host = server.host
		port = server.port
	}
	if config.adapter == 'gdb' && config.request == 'launch' && port == none {
		mut explicit_env := false
		if extra := config.extra_json {
			if parsed := j_decode(extra) {
				explicit_env = j_contains(&parsed, 'env')
			}
		}
		if !explicit_env {
			for k, v in config.env { spec.env << EnvEntry{ key: k.clone(), value: v.clone() } }
			_ = j_remove(mut prepared_args, 'env')
		}
	}
	if cargo := j_remove(mut prepared_args, 'cargo') {
		mut args := []string{}
		if a := j_get(&cargo, 'args') {
			if a is []json2.Any {
				for value in a { if text := j_string(&value) { args << text.clone() } }
			} else {
				args = ['build']
			}
		} else {
			args = ['build']
		}
		filter := j_get(&cargo, 'filter') or { j_null() }
		mut build := CargoBuild{ cwd: cwd.clone(), args: args, filter: filter, owner: inputs.owner.clone(), session: id }
		defer { build.drop() }
		program := m.deps().cargo_build(&m.deps().context, &build, cancel) or { return err }
		check_cancel(cancel) or { return err }
		j_put(mut prepared_args, 'program', json2.Any(program))
	}
	if config.adapter == 'js-debug' && config.request == 'attach' && !j_contains(&prepared_args, 'port') {
		if raw := j_get(&prepared_args, 'processId') {
			mut pid := ?u32(none)
			if raw is string {
				p := raw.split(':')[0].trim_space()
				if p != '' && ascii_decimal_digits(&p) {
					n := p.parse_uint(10, 32) or { u64(4294967296) }
					if n <= 4294967295 { pid = u32(n) }
				}
			} else if n := j_u64(&raw) {
				if n <= 4294967295 { pid = u32(n) }
			}
			if p := pid {
				check_cancel(cancel) or { return err }
				inspector_port := m.deps().enable_node_inspector(&m.deps().context, p, cancel) or { return err }
				check_cancel(cancel) or { return err }
				_ = j_remove(mut prepared_args, 'processId')
				j_put(mut prepared_args, 'port', json2.Any(inspector_port))
				if !j_contains(&prepared_args, 'address') {
					j_put(mut prepared_args, 'address', json2.Any('127.0.0.1'))
				}
			}
		}
	}
	substitute_free_port(mut prepared_args, m.deps().free_port) or { return err }
	if config.adapter == 'js-debug' && !j_contains(&prepared_args, '__workspaceFolder') {
		j_put(mut prepared_args, '__workspaceFolder', json2.Any(cwd.clone()))
	}
	if config.adapter == 'godot' {
		if project := j_text(&prepared_args, 'project') {
			if os.exists(project) {
				j_put(mut prepared_args, 'project', json2.Any(os.real_path(project)))
			}
		}
	}
	if config.adapter == 'codelldb' {
		if !j_contains(&prepared_args, 'sourceLanguages') {
			j_put(mut prepared_args, 'sourceLanguages', j_values_strings(&['rust']))
		}
		if settings := j_get(&prepared_args, '_adapterSettings') {
			if j_is_object(&settings) && !j_contains(&settings, 'consoleMode') {
				mut adjusted := j_clone(&settings)
				j_put(mut adjusted, 'consoleMode', json2.Any('evaluate'))
				j_put(mut prepared_args, '_adapterSettings', adjusted)
			}
		} else {
			j_put(mut prepared_args, '_adapterSettings', json2.Any({
				'consoleMode': json2.Any('evaluate')
			}))
		}
	}
	return m.start_session(StartSession{ id: id, owner: inputs.owner.clone(), name: config.name.clone(), adapter: config.adapter.clone(), request: config.request.clone(), arguments: j_clone(&prepared_args), spec: spec.clone(), reuse_port: port, exception_classes: inputs.exception_classes.clone(), cancel: inputs.cancel.clone() })
}

struct StartSession implements Drop {
mut:
	id                u64
	owner             SessionOwner
	name              string
	adapter           string
	parent            ?u64
	request           string
	arguments         json2.Any
	spec              AdapterSpec
	reuse_port        ?u16
	exception_classes BackendHandle
	cancel            CancellationToken
	connected         []ConnectedAdapter
}

pub fn (m &DebugManager) start_over(io AdapterIo, name string, adapter string, arguments json2.Any, owner SessionOwner, notebook_cells ?string) !u64 {
	return m.start_session(StartSession{ id: m.next_id(), owner: owner, name: name, adapter: adapter.clone(), request: 'attach', arguments: arguments, spec: AdapterSpec{ adapter: adapter }, cancel: new_cancellation_token(), connected: [ConnectedAdapter{ io: io, notebook_cells: notebook_cells }] })
}

pub fn (m &DebugManager) start_child(parent &Session, request string, configuration json2.Any) ! {
	name := child_name(&configuration, parent.cell.get().name)
	mut args := j_clone(&configuration)
	if j_is_object(&args) && !j_contains(&args, 'request') {
		j_put(mut args, 'request', json2.Any(request.clone()))
	}
	mut spec := parent.cell.get().spec.clone()
	mut port := parent.cell.get().port
	if port == none {
		if child := subprocess_connection(&configuration, &spec) {
			spec = child.spec.clone()
			port = child.port
		}
	}
	m.start_session(StartSession{ id: m.next_id(), owner: parent.cell.get().owner.clone(), name: name, adapter: parent.adapter(), parent: parent.id(), request: request, arguments: args, spec: spec, reuse_port: port, cancel: new_cancellation_token() }) or { return err }
}

fn (m &DebugManager) start_session(input StartSession) !u64 {
	mut start := input
	defer { start.drop() }
	if start.request !in ['launch', 'attach'] {
		return failure(.invalid, 'request must be `launch` or `attach`, got `${start.request}`')
	}
	check_cancel(&start.cancel) or { return err }
	io := if start.connected.len > 0 {
		start.connected[0].io.clone()
	} else {
		m.deps().launch(&m.deps().context, &start.spec, start.reuse_port, &start.cancel) or { return err }
	}
	connection := m.deps().open_connection(&m.deps().context, &io) or {
		m.deps().release_io(&m.deps().context, &io) or {}
		return err
	}
	mut session_args := j_clone(&start.arguments)
	run := take_run_link(mut session_args)
	state := chan SessionState{cap: 1}
	state <- SessionState{
		exception_classes: start.exception_classes.clone()
		run:               run
		launch_type:       j_text(&session_args, 'type')
		debuggee_pid:      if start.adapter == 'rdbg' && start.request == 'launch' {
			i64(io.child or { u32(0) })
		} else {
			i64(0)
		}
	}
	stops := chan StopState{cap: 1}
	stops <- StopState{}
	gate := chan bool{cap: 1}
	gate <- true
	mut s := Session{
		cell: arc.new(SessionCell{
			id:             start.id
			owner:          start.owner.clone()
			name:           start.name.clone()
			adapter:        start.adapter.clone()
			parent:         start.parent
			request:        start.request.clone()
			spec:           start.spec.clone()
			port:           io.port
			notebook_cells: if start.connected.len > 0 {
				if prefix := start.connected[0].notebook_cells {
					?string(prefix.clone())
				} else {
					none
				}
			} else {
				none
			}
			connection:     connection
			state:          state
			stops:          stops
			exception_gate: gate
			services:       m.cell.get().services.clone()
			startup_cancel: new_cancellation_token()
			ended:          new_cancellation_token()
		})
	}
	defer { s.drop() }
	mut st := <-m.cell.get().state
	aborted := start.cancel.is_cancelled()
	if !aborted {
		st.sessions << s.clone()
		st.order << start.id
	}
	m.cell.get().state <- st
	if aborted {
		s.deps().close_connection(&s.deps().context, &s) or {}
		s.mark_closed()
		s.kill_processes()
		return cancelled()
	}
	if io.program_output {
		mut ss := <-s.cell.get().state
		ss.output_drained = false
		s.cell.get().state <- ss
		s.deps().drain_output(&s.deps().context, s.clone()) or {
			s.mark_terminated()
			m.shutdown(&s, true)
			return err
		}
	}
	s.emit(DebugEvent{ kind: .started, name: s.cell.get().name.clone(), adapter: s.adapter(), parent: start.parent })
	s.deps().event_loop(&s.deps().context, m.downgrade(), s.clone()) or {
		s.mark_terminated()
		m.shutdown(&s, true)
		return err
	}
	if debugpy_listens(s.cell.get().adapter, s.cell.get().request, &session_args) {
		mut ss := <-s.cell.get().state
		ss.debugpy_version_unchecked = true
		s.cell.get().state <- ss
	}
	mut cancel := combine_cancellation(&s.cell.get().startup_cancel, &start.cancel)
	defer { cancel.drop() }
	mut outcome := ConfigOutcome.done
	mut problem := DapError{}
	mut failed := false
	configured := chan ConfigurationReply{cap: 1}
	spawn configuration_worker(m.clone(), s.clone(), session_args, io.launch_after_configuration && start.request == 'launch', cancel.clone(), configured)
	mut ready := false
	for !ready && !cancel.is_cancelled() {
		select {
			reply := <-configured {
				failed = reply.failed
				problem = reply.problem.clone()
				ready = true
			}
			1 * time.millisecond {
			}
		}
	}
	if ready { configured.close() } else { spawn discard_configuration(configured) }
	if s.startup_cancelled() {
		outcome = .stopped
	} else if start.cancel.is_cancelled() {
		outcome = .cancelled
	}
	match outcome {
		.stopped { return cancelled() }
		.cancelled {
			m.stop(start.id) or {}
			return cancelled()
		}
		.done {
			if !failed { return start.id }
			if s.snapshot().closed {
				mut message := 'debug adapter `${s.cell.get().adapter}` exited during startup'
				tail := s.deps().stderr_tail(&s.deps().context, &s).join('\n')
				if tail != '' { message += ':\n' + tail }
				if hint := s.cell.get().spec.install_hint { message += '\n' + hint }
				problem = DapError{ kind: .unavailable, message: message }
			}
			s.mark_terminated()
			m.shutdown(&s, true)
			return problem
		}
	}
}

fn (m &DebugManager) configure(s &Session, arguments json2.Any, launch_in_config bool, cancel &CancellationToken) ! {
	mut configuration_args := j_clone(&arguments)
	if s.cell.get().adapter == 'kotlin-debug-adapter' {
		project := j_text(&configuration_args, 'projectRoot') or { s.cell.get().spec.cwd.clone() }
		mirror := s.deps().source_mirror(&s.deps().context, project) or { return err }
		j_put(mut configuration_args, 'projectRoot', json2.Any(mirror.root.clone()))
		mut st := <-s.cell.get().state
		st.mirror = [mirror]
		s.cell.get().state <- st
	}
	check_cancel(cancel) or { return err }
	is_klsp := s.cell.get().adapter == 'kotlin-lsp'
	caps := s.deps().request(&s.deps().context, s, 'initialize', json2.Any({
		'clientID':                            json2.Any('openidea')
		'clientName':                          json2.Any('OpenIDEA')
		'adapterID':                           json2.Any(if is_klsp {
			'intellij_jvm'
		} else {
			s.adapter()
		})
		'locale':                              json2.Any('en')
		'linesStartAt1':                       json2.Any(true)
		'columnsStartAt1':                     json2.Any(true)
		'pathFormat':                          json2.Any('path')
		'supportsVariableType':                json2.Any(true)
		'supportsVariablePaging':              json2.Any(false)
		'supportsRunInTerminalRequest':        json2.Any(true)
		'supportsStartDebuggingRequest':       json2.Any(true)
		'supportsProgressReporting':           json2.Any(true)
		'supportsInvalidatedEvent':            json2.Any(is_klsp)
		'supportsMemoryReferences':            json2.Any(true)
		'supportsArgsCanBeInterpretedByShell': json2.Any(false)
	}), init_timeout, cancel) or { return err }
	s.set_caps(if j_is_object(&caps) { j_clone(&caps) } else { obj() })
	if s.cell.get().adapter == 'java-analyzer' && s.cell.get().request == 'launch' {
		configuration_args = s.operation(.shorten_java_classpath, j_clone(&configuration_args), cancel) or { return err }
	}
	kotlin := s.cell.get().adapter in ['kotlin-debug-adapter', 'kotlin-lsp']
	mut request := s.cell.get().request.clone()
	if kotlin && request == 'launch' {
		configuration_args = s.operation(.start_kotlin_debuggee, j_clone(&configuration_args), cancel) or { return err }
		request = 'attach'
	}
	if request == 'attach' {
		if target := s.deps().attach_target(&s.deps().context, &configuration_args) {
			mut st := <-s.cell.get().state
			st.attach_target = target.clone()
			s.cell.get().state <- st
		}
	}
	$if !windows {
		if s.cell.get().request == 'attach' && s.cell.get().adapter in jvm_memory_adapters {
			if port := s.deps().local_jdwp_port(&s.deps().context, &configuration_args) {
				if s.deps().listen_relay(&s.deps().context, port) {
					mut st := <-s.cell.get().state
					st.listen_relay = true
					s.cell.get().state <- st
				} else {
					mut st := <-m.cell.get().state
					mut finder := st.jvm_finder.clone()
					m.cell.get().state <- st
					s.deps().find_attached_jvm(&s.deps().context, s, port, &finder) or {}
					finder.drop()
				}
			}
		}
	}
	if kotlin {
		host := j_text(&configuration_args, 'hostName') or { return failure(.invalid, 'Missing Kotlin JDWP host') }
		port := j_unsigned(&configuration_args, 'port') or { return failure(.invalid, 'Invalid Kotlin JDWP port') }
		if port == 0 || port > 65535 { return failure(.invalid, 'Invalid Kotlin JDWP port') }
		link := s.deps().start_jdwp_link(&s.deps().context, s, JdwpTarget{ host: host, port: u16(port) }) or { return err }
		mut st := <-s.cell.get().state
		st.jvm_inspector = link.inspector.clone()
		st.jdwp_link = [link.clone()]
		s.cell.get().state <- st
		s.operation(.watch_jdwp, obj(), cancel) or { return err }
		j_put(mut configuration_args, 'hostName', json2.Any('127.0.0.1'))
		j_put(mut configuration_args, 'port', json2.Any(link.port))
	}
	{
		mut st := <-s.cell.get().state
		st.jvm_located = true
		s.cell.get().state <- st
	}
	check_cancel(cancel) or { return err }
	mut launch := ?u64(none)
	if !launch_in_config {
		launch = s.send(request.clone(), j_clone(&configuration_args), cancel) or { return err }
	}
	signal := s.deps().wait_startup(&s.deps().context, s, StartupWait{ reply: launch or { u64(0) }, wait_reply: launch != none }, cancel) or { return err }
	mut launch_done := false
	match signal {
		.launch_answered {
			ticket := launch or { return failure(.internal, 'launch readiness without a pending reply') }
			s.wait(ticket, cancel) or { return err }
			launch_done = true
			_ = s.deps().wait_startup(&s.deps().context, s, StartupWait{ timeout: init_timeout }, cancel) or { StartupSignal.closed }
		}
		.initialized {}
		.stopped, .cancelled { return cancelled() }
		.closed { return failure(.closed, 'debug adapter connection closed') }
		.timed_out { return failure(.internal, 'unexpected unbounded initialization timeout') }
	}
	check_cancel(cancel) or { return err }
	if s.cell.get().adapter == 'unity' {
		if !launch_done {
			if ticket := launch {
				s.wait(ticket, cancel) or { return err }
				launch_done = true
			}
		}
		s.operation(.unity_wait_threads, obj(), cancel) or { return err }
	}
	lines, _, _ := m.breakpoints(s.owner_key())
	mut files := []FileBreakpoints{}
	mut idle := []FileBreakpoints{}
	mut paths := lines.keys()
	paths.sort()
	for path in paths {
		if !s.takes(path.clone()) { continue }
		list := owned_lines(&lines, path.clone())
		f := FileBreakpoints{ path: path.clone(), list: list.clone() }
		if list.any(it.enabled) { files << f } else { idle << f }
	}
	sent := parallel_breakpoints_with_cancel(s, &files, cancel)
	check_cancel(cancel) or { return err }
	owners := m.sessions(s.owner_key())
	first := owners.len > 0 && owners[0].id == s.id()
	for i, r in sent {
		if r.failed {
			if s.cell.get().adapter == 'kotlin-debug-adapter' { return r.problem }
			continue
		}
		if first {
			m.save_states(files[i].path.clone(), r.states.clone())
			s.emit(DebugEvent{ kind: .breakpoints_changed, path: files[i].path.clone() })
		}
	}
	if first {
		for f in idle {
			m.save_states(f.path.clone(), unsent(&f.list))
			s.emit(DebugEvent{ kind: .breakpoints_changed, path: f.path.clone() })
		}
	}
	functions := m.function_breakpoints(s.owner_key())
	if functions.len > 0 && s.supports('supportsFunctionBreakpoints') {
		s.deps().send_function_breakpoints(&s.deps().context, s, &functions, cancel) or {}
	}
	data := m.data_breakpoints(s.owner_key())
	if data.len > 0 && s.supports('supportsDataBreakpoints') {
		s.deps().send_data_breakpoints(&s.deps().context, s, &data, cancel) or {}
	}
	current_caps := s.caps()
	filters := j_get(&current_caps, 'exceptionBreakpointFilters') or { j_null() }
	check_cancel(cancel) or { return err }
	acquire_exception_turn(s, cancel) or { return err }
	if j_is_array(&filters) { m.send_exception_breakpoints_with_cancel(s, cancel) or {} }
	m.arm_exception_classes_with_cancel(s, false, cancel)
	s.cell.get().exception_gate <- true
	check_cancel(cancel) or { return err }
	if s.supports('supportsConfigurationDoneRequest') {
		if s.cell.get().adapter == 'kotlin-debug-adapter' {
			ticket := s.send('configurationDone', obj(), cancel) or { return err }
			s.deps().discard_reply(&s.deps().context, s, ticket) or { return err }
		} else {
			s.deps().request(&s.deps().context, s, 'configurationDone', j_null(), request_timeout, cancel) or { return err }
		}
	}
	check_cancel(cancel) or { return err }
	{
		mut st := <-s.cell.get().state
		st.configured = true
		s.cell.get().state <- st
	}
	if ticket := launch {
		if !launch_done { s.wait(ticket, cancel) or { return err } }
	} else {
		ticket := s.send(request, configuration_args, cancel) or { return err }
		s.wait(ticket, cancel) or { return err }
	}
	check_cancel(cancel) or { return err }
	{
		mut st := <-s.cell.get().state
		st.launched = true
		s.cell.get().state <- st
	}
	if s.is_page() {
		ticket := s.send('enableNetworking', json2.Any({
			'mirrorEvents': j_values_strings(&['requestWillBeSent', 'responseReceived',
				'loadingFinished', 'loadingFailed'])
		}), cancel) or { return err }
		spawn network_reply_worker(s.clone(), ticket)
	}
	{
		mut st := <-s.cell.get().state
		has_link := st.jdwp_link.len > 0
		s.cell.get().state <- st
		if has_link { s.operation(.release_jdwp, obj(), cancel) or { return err } }
	}
	if s.cell.get().adapter == 'unity' {
		s.operation(.unity_settle, obj(), cancel) or {}
		s.emit(DebugEvent{ kind: .initialized })
	}
}

fn network_reply_worker(session Session, ticket u64) {
	mut s := session
	defer { s.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	// Inner::close resolves pending replies with DapError::Closed. Only the
	// outer oneshot receiver disappearing suppresses this source notification.
	s.deps().wait_reply(&s.deps().context, &s, ticket, &cancel) or {
		if as_dap_error(err).kind != .reply_dropped {
			s.emit(DebugEvent{ kind: .js_network_unavailable })
		}
	}
}

pub fn (m &DebugManager) session_closed(s &Session) {
	s.kill_processes()
	mut st := <-m.cell.get().state
	mut retained := []Session{}
	mut removed := false
	for i in 0 .. st.sessions.len {
		if st.sessions[i].id() == s.id() {
			removed = true
		} else {
			retained << st.sessions[i].clone()
		}
	}
	drop_sessions(mut st.sessions)
	st.sessions = retained
	st.order = st.order.filter(it != s.id())
	m.cell.get().state <- st
	mut ss := <-s.cell.get().state
	emit := removed && !ss.terminated
	if emit { ss.terminated = true }
	ss.closed = true
	s.cell.get().state <- ss
	s.cell.get().ended.cancel()
	if emit { s.emit(DebugEvent{ kind: .terminated }) }
}

pub fn (m &DebugManager) shutdown(s &Session, terminate bool) {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	if terminate { s.operation(.remember_debuggee, obj(), &cancel) or {} }
	snap := s.snapshot()
	own_terminate := terminate && s.cell.get().request == 'launch' && snap.debuggee_pid > 0
	graceful := terminate && s.cell.get().request == 'launch' && s.cell.get().adapter != 'rdbg' && s.supports('supportsTerminateRequest')
	killed := own_terminate && !graceful && snap.suspended
	if killed { s.operation(.signal_force, obj(), &cancel) or {} }
	if !s.snapshot().closed {
		if graceful {
			s.request('terminate', json2.Any({
				'restart': json2.Any(false)
			}), shutdown_timeout) or {}
		}
		if !graceful && (!own_terminate || killed) {
			s.request('disconnect', json2.Any({
				'restart':           json2.Any(false)
				'terminateDebuggee': json2.Any(s.cell.get().request == 'launch')
			}), shutdown_timeout) or {}
		}
	}
	if own_terminate && !graceful && !killed { s.operation(.signal_soft, obj(), &cancel) or {} }
	if graceful {
		deadline := time.sys_mono_now() + 10 * time.second
		for !s.snapshot().terminated && time.sys_mono_now() < deadline {
			time.sleep(50 * time.millisecond)
		}
	}
	s.operation(if terminate { .wait_debuggee } else { .wait_debuggee_detach }, obj(), &cancel) or {}
	if terminate && s.cell.get().request == 'launch' && !killed {
		deadline := time.sys_mono_now() + 6 * time.second
		for !s.snapshot().terminated && !s.snapshot().closed && time.sys_mono_now() < deadline {
			time.sleep(50 * time.millisecond)
		}
	}
	if graceful && !s.snapshot().closed {
		s.request('disconnect', json2.Any({
			'restart':           json2.Any(false)
			'terminateDebuggee': json2.Any(false)
		}), shutdown_timeout) or {}
	}
	s.deps().close_connection(&s.deps().context, s) or {}
	s.mark_closed()
	m.session_closed(s)
	if s.cell.get().adapter == 'delve' && s.cell.get().spec.server_host == none {
		remove_delve_binaries(s.cell.get().spec.cwd.clone())
	}
}

pub fn (m &DebugManager) stop_key(key string) {
	for s in m.sessions(key) { m.stop(s.id) or {} }
}

fn path_under(path string, root string) bool {
	components := native_path_components(path)
	prefix := native_path_components(root)
	if prefix.len > components.len { return false }
	for i, component in prefix { if components[i] != component { return false } }
	return true
}

pub fn (m &DebugManager) stop_under(root string) {
	mut sessions := m.live_sessions()
	defer { drop_sessions(mut sessions) }
	for i in 0 .. sessions.len {
		if path_under(sessions[i].cell.get().spec.cwd, root) { m.stop(sessions[i].id()) or {} }
	}
}

pub fn (m &DebugManager) stop(id u64) ! {
	mut st := <-m.cell.get().state
	for i in 0 .. st.stopping.len {
		if st.stopping[i].id() == id {
			mut ss := <-st.stopping[i].cell.get().state
			ss.stop_force = true
			st.stopping[i].cell.get().state <- ss
			m.cell.get().state <- st
			return
		}
	}
	m.cell.get().state <- st
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	mut current := <-m.cell.get().state
	current.stopping << s.clone()
	m.cell.get().state <- current
	m.stop_tree(&s)
	mut finished := <-m.cell.get().state
	mut remaining := []Session{}
	for i in 0 .. finished.stopping.len {
		if finished.stopping[i].id() != id { remaining << finished.stopping[i].clone() }
	}
	drop_sessions(mut finished.stopping)
	finished.stopping = remaining
	m.cell.get().state <- finished
}

fn (m &DebugManager) stop_tree(s &Session) {
	s.cell.get().startup_cancel.cancel()
	mut children := m.live_sessions()
	defer { drop_sessions(mut children) }
	for i in 0 .. children.len {
		if parent := children[i].cell.get().parent {
			if parent == s.id() {
				children[i].cell.get().startup_cancel.cancel()
				mut child := children[i].clone()
				m.shutdown(&child, true)
				child.drop()
			}
		}
	}
	m.shutdown(s, true)
}

struct ConfigurationReply {
	failed  bool
	problem DapError
}

fn configuration_worker(manager DebugManager, session Session, arguments json2.Any, after bool, cancellation CancellationToken, out chan ConfigurationReply) {
	mut m := manager
	mut s := session
	mut cancel := cancellation
	mut reply := ConfigurationReply{}
	m.configure(&s, arguments, after, &cancel) or {
		reply = ConfigurationReply{ failed: true, problem: as_dap_error(err) }
	}
	cancel.drop()
	s.drop()
	m.drop()
	out <- reply
}

fn discard_configuration(reply chan ConfigurationReply) {
	_ = <-reply
	reply.close()
}

fn acquire_exception_turn(s &Session, cancel &CancellationToken) ! {
	mut ready := false
	for !ready {
		check_cancel(cancel) or { return err }
		select {
			_ := <-s.cell.get().exception_gate {
				ready = true
			}
			1 * time.millisecond {
			}
		}
	}
}

// Explicit scoped owners survive the pinned compiler's callback-related
// heap lifting: their resource cleanup runs on every early return as well as
// successful transfer into the session's cloned owners.
struct StartInputs implements Drop {
mut:
	config            LaunchConfig
	owner             SessionOwner
	exception_classes BackendHandle
	cancel            CancellationToken
}

fn (mut input StartInputs) drop() {
	input.owner.sink.drop()
	input.owner = SessionOwner{}
	input.exception_classes.drop()
	input.cancel.drop()
	input.config = LaunchConfig{}
}

fn (mut start StartSession) drop() {
	start.owner.sink.drop()
	start.owner = SessionOwner{}
	start.exception_classes.drop()
	start.cancel.drop()
	start.name = ''
	start.adapter = ''
	start.request = ''
	start.arguments = j_null()
	start.spec = AdapterSpec{}
	start.connected = []ConnectedAdapter{}
}
