module lspmanager

import os
import time
import x.json2

fn server_fixture(name string) Server {
	config := LanguageServerConfig{ name: name.clone(), command: name.clone() }
	return new_server(1, &config, os.getwd(), 'vue')
}

fn server_with_manager(services Services) (LspManager, u64) {
	root := os.getwd()
	manager := with_launcher(root.clone(), []LanguageDefinition{}, services)
	config := LanguageServerConfig{ name: 'gopls', command: 'gopls' }
	id := manager.route(&config, 'go', os.join_path(root, 'main.go'))
	return manager, id
}

fn fixture_begin(m &LspManager, id u64) u64 {
	mut state := <-m.cell.get().state
	mut s := state.servers[id].clone()
	generation := s.begin_start() or { panic('server is not idle') }
	state.servers[id] = s
	m.cell.get().state <- state
	return generation
}

fn fixture_retire(m &LspManager, id u64, generation u64, stopping bool) {
	mut state := <-m.cell.get().state
	mut s := state.servers[id].clone()
	if stopping {
		s.conn = .stopping
		assert state.end_stop(mut s, generation)
	} else {
		decision := state.on_closed(mut s, generation, none, none) or { panic('close ignored') }
		assert decision.retry_after == ?time.Duration(500 * time.millisecond)
	}
	state.servers[id] = s
	m.cell.get().state <- state
	m.publish_server(id)
}

fn server_diagnostic(message string) json2.Any {
	return obj({
		'message': json2.Any(message)
	})
}

fn test_retirement_events_preserve_successor_diagnostics_on_the_same_path() {
	for stopping in [false, true] {
		path := 'same.vue'
		holder := chan LspManager{cap: 1}
		seen := chan int{cap: 12}
		manager, id := server_with_manager(Services{
			event: fn [holder, seen, path] (event Event) {
				if event.kind == 'diagnostics' {
					seen <- j_array(&event.value).len
				} else if event.kind == 'task' && j_flag(&event.value, 'done') {
					mgr := <-holder
					generation := fixture_begin(&mgr, event.server)
					mgr.publish_diagnostics(event.server, generation, &path, none, [server_diagnostic('replacement')])
					holder <- mgr
				}
			}
		})
		holder <- manager.clone()
		old := fixture_begin(&manager, id)
		manager.publish_diagnostics(id, old, &path, none, [server_diagnostic('old')])
		assert <-seen == 1
		manager.report_progress(id, old, 'old', Progress{ task: 1, title: 'Old work', last: time.sys_mono_now() })
		fixture_retire(&manager, id, old, stopping)
		assert <-seen == 0
		assert <-seen == 1
		current := manager.server(id) or { panic('missing server') }
		assert current.diagnostics_for(&path).len == 1
		diagnostics := current.diagnostics_for(&path)
		assert txt(&diagnostics[0], 'message') == 'replacement'
		_ = <-holder
		holder.close()
	}
}

fn test_a_progress_task_turns_silent_once_its_reports_stop() {
	stale := 180 * time.second
	mut p := Progress{ task: 1, title: 'Importing Maven project(s)', message: 'maven', last: 1, fraction: f32(0.44) }
	assert !p.silent_at(stale, 1)
	assert p.silent_at(stale, 1 + u64(stale))
	p.last = 1 + u64(stale)
	p.stalled = true
	assert !p.silent_at(stale, 1 + u64(stale))
	p.stalled = false
	assert !p.silent_at(stale, 1 + u64(stale))
}

fn test_a_stalled_progress_task_does_not_keep_the_server_busy() {
	mut s := server_fixture('test')
	s.progress['p'] = Progress{ task: 1, title: 'Importing Maven project(s)', stalled: true }
	assert !s.is_busy()
	s.progress['p'] = Progress{ task: 1, title: 'Importing Maven project(s)' }
	assert s.is_busy()
	token := 'p'
	assert s.has_progress(&token)
}

fn test_only_time_spent_ready_counts_as_uptime() {
	mut state := ManagerState{}
	mut s := server_fixture('s')
	for n in 1 .. max_restarts + 2 {
		generation := s.begin_start() or { panic('start blocked') }
		assert s.ready_since == none
		s.set_start_error(generation, 'it did not answer initialize within 300 s')
		decision := state.on_closed(mut s, generation, none, none) or { panic('close ignored') }
		assert (decision.retry_after != none) == (n <= max_restarts)
		assert decision.message.starts_with('s failed to start: it did not answer initialize')
	}
	assert s.gave_up()
}

fn test_an_instance_is_live_from_its_start_until_it_is_retired() {
	mut s := server_fixture('s')
	generation := s.begin_start() or { panic('start failed') }
	assert s.is_live(generation)
	assert !s.is_live(generation + 1)
	assert s.fail_start(generation, .failed)
	assert !s.is_live(generation)
}

fn test_crashes_of_short_lived_instances_exhaust_the_budget_whatever_the_spacing() {
	mut s := server_fixture('s')
	for n in 0 .. max_restarts {
		s.ready_since = time.sys_mono_now()
		assert s.record_crash() == ?time.Duration(500 * time.millisecond * (1 << n))
	}
	s.ready_since = time.sys_mono_now()
	assert s.record_crash() == none
	s.reset_for_restart()
	assert s.record_crash() == ?time.Duration(500 * time.millisecond)
}

fn test_a_stable_run_resets_the_budget() {
	mut s := server_fixture('s')
	for _ in 0 .. max_restarts {
		assert s.record_crash() != none
	}
	s.ready_since = u64(1)
	assert s.record_crash_at(1 + u64(stable_uptime)) == ?time.Duration(500 * time.millisecond)
}

fn test_external_build_suspends_only_the_effective_autobuild_setting() {
	mut s := server_fixture('jdtls')
	s.effective.settings = json2.decode[json2.Any]('{"java":{"autobuild":{"enabled":true},"other":"kept"}}')!
	s.java_autobuild_suspended = true
	effective := s.effective_config()
	settings := all_settings(&effective)
	enabled := j_ptr(&settings, '/java/autobuild/enabled') or { panic('missing flag') }
	assert j_bool(&enabled) == ?bool(false)
	other := j_ptr(&settings, '/java/other') or { panic('lost other setting') }
	assert j_string(&other) == ?string('kept')
	s.java_autobuild_suspended = false
	base := s.effective_config()
	assert json_equal(&base.settings, &s.effective.settings)
}

fn fixture_wait_for_failure(m LspManager, id u64) ServerStatus {
	assert m.wait_ready(id, time.second) == none
	s := m.server(id) or { panic('missing server') }
	return s.status_value()
}

fn test_a_failed_start_reports_its_status_before_waiters_wake() {
	manager, id := server_with_manager(Services{})
	generation := fixture_begin(&manager, id)
	assert manager.publish_starting(id, generation)
	waiter := spawn fixture_wait_for_failure(manager.clone(), id)
	manager.startup_failure(id, generation, .crashed, 'boom')
	assert waiter.wait() == .crashed
}

fn test_an_expired_build_is_not_restarted() {
	mut state := ManagerState{}
	mut s := server_fixture('s')
	generation := s.begin_start() or { panic('start failed') }
	assert s.push_stderr(generation, 'idea.system.path=/tmp/idea-system')
	assert s.push_stderr(generation, 'This build of kotlin-server has expired. Please download a new build')
	decision := state.on_closed(mut s, generation, 7, none) or { panic('close ignored') }
	assert decision.retry_after == none
	message := s.status_message() or { panic('missing report') }
	assert message.ends_with('This build has expired; update it to start it again.')
	assert s.status == .crashed && s.connection() == .failed
	s.reset_for_restart()
	next := s.begin_start() or { panic('manual restart failed') }
	assert s.push_stderr(next, 'Exception in thread main')
	retry := state.on_closed(mut s, next, 1, none) or { panic('close ignored') }
	assert retry.retry_after == ?time.Duration(500 * time.millisecond)
}

fn test_a_superseded_start_is_not_announced() {
	mut s := server_fixture('s')
	mut state := ManagerState{}
	first := s.begin_start() or { panic('start failed') }
	state.begin_stop(mut s, false)
	assert !s.fail_start(first, .failed)
	assert s.status == .stopped
}

fn test_final_stop_cancels_pending_restarts_in_every_phase() {
	for phase in ['starting', 'stopping', 'between'] {
		manager, id := server_with_manager(Services{})
		generation := fixture_begin(&manager, id)
		mut state := <-manager.cell.get().state
		mut s := state.servers[id].clone()
		if phase == 'starting' {
			state.begin_stop(mut s, false)
		} else {
			s.conn = .stopping
			s.restarting = true
		}
		if phase == 'between' {
			assert state.end_stop(mut s, generation)
		}
		state.servers[id] = s
		manager.cell.get().state <- state
		before := manager.server(id) or { panic('missing server') }
		assert before.current_phase() == .starting
		manager.stop_state(id, true)
		manager.finish_stop(id, generation)
		after := manager.server(id) or { panic('missing server') }
		assert after.current_phase() == .down
		assert manager.wait_ready(id, time.second) == none
	}
}

fn test_failure_publication_can_restart_without_overwriting_the_new_phase() {
	for conn in [Conn.missing, .failed] {
		holder := chan LspManager{cap: 1}
		seen := chan string{cap: 8}
		manager, id := server_with_manager(Services{
			event: fn [holder, seen] (event Event) {
				if event.kind != 'language-server-status' { return }
				status := txt(&event.value, 'status')
				seen <- status.clone()
				if status == 'crashed' {
					m := <-holder
					m.reset_server(event.server)
					next := fixture_begin(&m, event.server)
					assert m.publish_starting(event.server, next)
					holder <- m
				}
			}
		})
		holder <- manager.clone()
		old := fixture_begin(&manager, id)
		mut state := <-manager.cell.get().state
		mut s := state.servers[id].clone()
		assert s.fail_start(old, conn)
		state.queue_status(mut s, .crashed, 'boom')
		state.servers[id] = s
		manager.cell.get().state <- state
		manager.publish_server(id)
		next := manager.server(id) or { panic('missing server') }
		assert next.current_phase() == .starting
		assert next.status == .starting
		assert <-seen == 'crashed'
		assert <-seen == 'starting'
		_ = <-holder
		holder.close()
	}
}

fn test_retirement_callbacks_cannot_clear_successor_state() {
	for stopping in [false, true] {
		holder := chan LspManager{cap: 1}
		manager, id := server_with_manager(Services{
			event: fn [holder] (event Event) {
				if event.kind == 'diagnostics' && j_array(&event.value).len == 0 {
					m := <-holder
					next := fixture_begin(&m, event.server)
					path := 'new'
					m.publish_diagnostics(event.server, next, &path, none, [server_diagnostic('new')])
					m.set_server_loading(event.server, next, true)
					assert m.publish_starting(event.server, next)
					holder <- m
				}
			}
		})
		holder <- manager.clone()
		old := fixture_begin(&manager, id)
		path := 'old'
		manager.publish_diagnostics(id, old, &path, none, [server_diagnostic('old')])
		manager.set_server_loading(id, old, true)
		fixture_retire(&manager, id, old, stopping)
		manager.on_instance_closed(id, old, 1)
		manager.finish_stop(id, old)
		current := manager.server(id) or { panic('missing server') }
		assert current.current_phase() == .starting
		assert current.status == .starting
		assert current.diagnostics_for(&path).len == 0
		next_path := 'new'
		assert current.diagnostics_for(&next_path).len == 1
		assert current.is_loading()
		_ = <-holder
		holder.close()
	}
}

fn test_a_start_keeps_its_cancel_token_when_publication_restarts_it() {
	holder := chan LspManager{cap: 1}
	seen := chan bool{cap: 1}
	seen <- false
	manager, id := server_with_manager(Services{
		event: fn [holder, seen] (event Event) {
			if event.kind != 'language-server-status' || txt(&event.value, 'status') != 'starting' {
				return
			}
			first := !<-seen
			seen <- true
			if first {
				m := <-holder
				m.stop_state(event.server, false)
				next := fixture_begin(&m, event.server)
				assert m.publish_starting(event.server, next)
				holder <- m
			}
		}
	})
	holder <- manager.clone()
	old := fixture_begin(&manager, id)
	initial := manager.server(id) or { panic('missing server') }
	cancel := initial.start_cancel_token()
	assert !manager.publish_starting(id, old)
	successor := manager.server(id) or { panic('missing server') }
	assert cancel.is_cancelled()
	assert !successor.start_token.is_cancelled()
	assert !manager.publish_starting(id, old)
	assert successor.current_phase() == .starting
	assert successor.status == .starting
	_ = <-holder
	holder.close()
}

fn test_abandoned_start_cannot_replace_successor_launch_metadata() {
	mut s := server_fixture('s')
	mut state := ManagerState{}
	old := s.begin_start() or { panic('start failed') }
	state.begin_stop(mut s, false)
	next := s.begin_start() or { panic('restart failed') }
	config := LanguageServerConfig{ name: 's', command: 'successor' }
	s.set_effective_config(next, &config)
	assert s.set_resolved_binary(next, 'successor')
	assert s.push_stderr(next, 'successor output')
	stale := LanguageServerConfig{ name: 's', command: 'abandoned' }
	s.set_effective_config(old, &stale)
	assert !s.set_resolved_binary(old, 'abandoned')
	assert !s.push_stderr(old, 'abandoned output')
	assert s.effective_config().command == 'successor'
	assert s.resolved_binary == ?string('successor')
	assert s.stderr_tail(5) == 'successor output'
}

fn test_crash_report_quotes_only_the_crashed_instance_without_colour_codes() {
	mut s := server_fixture('s')
	mut state := ManagerState{}
	first := s.begin_start() or { panic('start failed') }
	assert s.push_stderr(first, '\x1b[31;1mfirst failure\x1b[0m')
	assert s.stderr_tail(5) == 'first failure'
	state.on_closed(mut s, first, 1, none) or { panic('close ignored') }
	second := s.begin_start() or { panic('restart failed') }
	assert s.push_stderr(second, '\x1b[31;1m\x1b[31;1msecond failure\x1b[0m')
	assert s.stderr_tail(5) == 'second failure'
}

fn test_intentional_close_is_retired_only_by_the_stop_owner() {
	mut s := server_fixture('s')
	mut state := ManagerState{}
	generation := s.begin_start() or { panic('start failed') }
	s.conn = .stopping
	path := 'old'
	s.set_diagnostics(&path, [server_diagnostic('old')])
	assert state.on_closed(mut s, generation, none, none) == none
	assert s.diagnostics_for(&path).len == 1
	assert s.begin_start() == none
	assert state.end_stop(mut s, generation)
	assert s.diagnostics_for(&path).len == 0
	next := s.begin_start() or { panic('restart failed') }
	assert state.starting_status(mut s, next) != none
	assert state.on_closed(mut s, generation, none, none) == none
	assert s.current_phase() == .starting
	assert s.restarts == 0
}

fn test_crash_excerpt_keeps_the_exception_line() {
	node := [
		r'C:\tools\node_modules\@vue\language-server\lib\server.js:40',
		"       projectInfoPromise = sendTsServerRequest('_vue:' + ts.server.protocol.CommandTypes.ProjectInfo, {",
		'              ^',
		'',
		"TypeError: Cannot read properties of undefined (reading 'protocol')",
		'    at Object.getLanguageService (server.js:40:86)',
		'    at Immediate.<anonymous> (features.js:744:62)',
		'    at process.processImmediate (node:internal/timers:504:21)',
		'',
		'Node.js v24.12.0',
	]
	tail := crash_excerpt(&node, 5)
	assert tail.starts_with('TypeError: Cannot read properties')
	assert tail.ends_with('Node.js v24.12.0')
	python := ['Traceback (most recent call last):', '  File "x.py", line 1',
		"ModuleNotFoundError: No module named 'jedi'"]
	assert crash_excerpt(&python, 5) == python.join('\n')
	mut stack := ['Exception in thread "main" java.lang.IllegalStateException: boom']
	stack << []string{len: 30, init: '\tat a.b.C.d(C.java:1)'}
	out := crash_excerpt(&stack, 5)
	assert out.starts_with('Exception in thread "main"')
	assert out.split_into_lines().len == 7
	plain := ['starting', 'listening', 'bye']
	assert crash_excerpt(&plain, 2) == 'listening\nbye'
	prose := ['No Error here: fine', 'a', 'b']
	assert crash_excerpt(&prose, 2) == 'a\nb'
}

fn test_push_pull_and_transient_diagnostic_reports() {
	manager, id := server_with_manager(Services{})
	generation := fixture_begin(&manager, id)
	path := 'inspect.go'
	assert manager.update_transient(id, generation, &path, .hold)
	assert !manager.update_transient(id, generation, &path, .hold)
	watch := manager.watch_transient(id, generation, &path) or { panic('missing watcher') }
	manager.publish_diagnostics(id, generation, &path, 1, [server_diagnostic('not a snapshot')])
	assert watch.snapshot().revision == 0
	manager.publish_diagnostics(id, generation, &path, 0, [server_diagnostic('snapshot')])
	assert watch.snapshot().revision == 1
	assert watch.snapshot().items.len == 1
	transient := manager.server(id) or { panic('missing server') }
	assert transient.suppresses_diagnostics(&path)
	assert transient.last_published(&path) == none
	assert !manager.update_transient(id, generation, &path, .release)
	assert manager.update_transient(id, generation, &path, .release)
	assert watch.snapshot().closed
	manager.publish_diagnostics(id, generation, &path, none, [server_diagnostic('late')])
	grace := manager.server(id) or { panic('missing server') }
	assert grace.last_published(&path) == none
	assert !manager.update_transient(id, generation, &path, .take)
	manager.publish_diagnostics(id, generation, &path, none, [server_diagnostic('pushed')])
	old := manager.next_pull(id, generation, &path) or { panic('missing pull') }
	next := manager.next_pull(id, generation, &path) or { panic('missing pull') }
	assert !manager.publish_pulled(id, generation, old, &path, 'stale', [server_diagnostic('stale')])
	assert manager.publish_pulled(id, generation, next, &path, 'cached', [
		server_diagnostic('pushed'),
		server_diagnostic('pulled'),
	])
	shown := manager.server(id) or { panic('missing server') }
	assert shown.diagnostics_for(&path).len == 2
	assert shown.pulled_result_id(&path) == ?string('cached')
	assert shown.last_published(&path) != none
	assert manager.publish_pulled(id, generation, next, &path, 'still cached', none)
	manager.clear_pulled_diagnostics(id, generation, &path)
	final := manager.server(id) or { panic('missing server') }
	assert final.diagnostics_for(&path).len == 1
	assert final.pulled_result_id(&path) == none
}

fn test_native_close_policy_reports_an_expired_build_without_retrying() {
	seen := chan Event{cap: 8}
	manager, id := server_with_manager(Services{
		event: fn [seen] (event Event) {
			if event.kind == 'language-server-status' { seen <- event }
		}
	})
	generation := fixture_begin(&manager, id)
	assert manager.publish_starting(id, generation)
	context := LaunchContext{ manager: manager.cell.downgrade(), server: id, generation: generation }
	context.stderr('\x1b[31mThis build of kotlin-server has expired\x1b[0m')
	manager.on_instance_closed(id, generation, 7)
	initial := <-seen
	stopped := <-seen
	assert txt(&initial.value, 'status') == 'starting'
	assert txt(&stopped.value, 'status') == 'crashed'
	message := txt(&stopped.value, 'message')
	assert message.contains('exited with code 7')
	assert message.contains('This build has expired; update it to start it again.')
	assert !message.contains_u8(27)
	s := manager.server(id) or { panic('missing server') }
	assert s.generation == generation && s.gave_up()
}

fn test_launch_context_keeps_wire_diagnostics_and_publishes_utf16() {
	seen := chan Event{cap: 8}
	manager, id := server_with_manager(Services{
		event: fn [seen] (event Event) {
			if event.kind == 'diagnostics' { seen <- event }
		}
	})
	generation := fixture_begin(&manager, id)
	path := os.join_path(os.getwd(), 'main.go')
	uri := path_uri(path.clone())
	mut state := <-manager.cell.get().state
	mut s := state.servers[id].clone()
	s.caps = ServerCaps{ encoding: .utf8 }
	state.servers[id] = s
	state.docs[1] = DocState{
		path:    path.clone()
		uri:     uri.clone()
		version: 2
		text:    '😀 dependency'
		servers: [Attached{ server: id, opened_gen: generation }]
	}
	manager.cell.get().state <- state
	context := LaunchContext{ manager: manager.cell.downgrade(), server: id, generation: generation }
	raw := json2.decode[json2.Any]('{"message":"unused","range":{"start":{"line":0,"character":5},"end":{"line":0,"character":15}}}')!
	context.notify('textDocument/publishDiagnostics', obj({
		'uri':         json2.Any(uri.clone())
		'version':     json2.Any(1)
		'diagnostics': arr([j_clone(&raw)])
	}))!
	event := <-seen
	items := j_array(&event.value)
	assert range_in(&items[0], 'range') == Range{ start: Pos{ col: 3 }, end: Pos{ col: 13 } }
	server := manager.server(id) or { panic('missing server') }
	stored := server.diagnostics_for(&path)
	assert range_in(&stored[0], 'range') == Range{ start: Pos{ col: 5 }, end: Pos{ col: 15 } }
	assert server.last_published(&path) == none
	context.notify('textDocument/publishDiagnostics', obj({
		'uri':         json2.Any(uri.clone())
		'version':     json2.Any(2)
		'diagnostics': arr([j_clone(&raw)])
	}))!
	token := new_cancellation_token()
	assert manager.wait_diagnostics(id, generation, server.diagnostics_epoch(), 0, &token)
	current := manager.server(id) or { panic('missing server') }
	assert current.last_published(&path) != none
}
