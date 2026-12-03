module jdtls

import os
import time
import x.json2

struct RecordedRequest implements IClone {
	method string
	params json2.Any
}

struct FixtureState {
mut:
	server              Server
	build_codes         []i64
	classpath           JavaClasspath
	classpath_errors    map[int]JavaError
	vm_error            ?JavaError
	requests            []RecordedRequest
	diagnostics         []Diagnostic
	cp_calls            int
	build_calls         int
	full_builds         int
	acquired            int
	released            int
	held                bool
	suspended           bool
	notifications       []json2.Any
	notify_fail_at      int
	notify_problem      ?JavaError
	debug_port          json2.Any = json2.Any(53122)
	debug_settings_fail bool
	archive_query       string
	archive_entry       string
}

struct FixtureHost {
	MissingHost
	state chan FixtureState
}

fn fixture_host(root string, classpath JavaClasspath, build_codes []i64) (FixtureHost, chan FixtureState) {
	state := chan FixtureState{cap: 1}
	state <- FixtureState{ server: Server{ id: 9, generation: 1, root: root, status: .ready, running: true }, classpath: classpath, build_codes: build_codes }
	return FixtureHost{ state: state }, state
}

fn (host &FixtureHost) server_for(_ &string) !Server {
	mut state := <-host.state
	server := state.server.clone()
	host.state <- state
	return server
}

fn (host &FixtureHost) server(_ u64) !Server {
	mut state := <-host.state
	mut config := state.server.config.clone()
	config.settings = set_json_path(&config.settings, ['java', 'autobuild', 'enabled'], json2.Any(!state.suspended))
	server := Server{
		id:         state.server.id
		generation: state.server.generation
		name:       state.server.name.clone()
		root:       state.server.root.clone()
		status:     state.server.status
		running:    state.server.running
		starting:   state.server.starting
		config:     config
		commands:   state.server.commands.clone()
	}
	host.state <- state
	return server
}

fn (_ &FixtureHost) ensure_started(_ &Server) ! {}

fn (_ &FixtureHost) wait_ready(_ &Server, _ time.Duration, cancel &CancellationToken) !bool {
	if cancel.is_cancelled() { return cancelled() }
	return true
}

fn (host &FixtureHost) acquire_build(_ &Server, cancel &CancellationToken) ! {
	if cancel.is_cancelled() { return cancelled() }
	mut state := <-host.state
	if state.held {
		host.state <- state
		return failure(.internal, 'build lock was acquired twice')
	}
	state.acquired++
	state.held = true
	host.state <- state
}

fn (host &FixtureHost) release_build(_ &Server) {
	mut state := <-host.state
	assert state.held
	state.held = false
	state.released++
	host.state <- state
}

fn (host &FixtureHost) suspend_autobuild(_ &Server, suspended bool) ! {
	mut state := <-host.state
	state.suspended = suspended
	host.state <- state
}

fn (host &FixtureHost) diagnostics(_ &Server) ![]Diagnostic {
	mut state := <-host.state
	diagnostics := state.diagnostics.clone()
	host.state <- state
	return diagnostics.clone()
}

fn (_ &FixtureHost) wait_diagnostics(_ &Server, _ time.Duration, cancel &CancellationToken) ! {
	if cancel.is_cancelled() { return cancelled() }
}

fn (host &FixtureHost) notify(_ &Server, method &string, params json2.Any) ! {
	assert *method == rpc_configuration || *method == rpc_project_update
	mut state := <-host.state
	state.notifications << params
	fail := state.notify_fail_at > 0 && state.notifications.len == state.notify_fail_at
	if problem := state.notify_problem {
		preserved := problem.clone()
		host.state <- state
		return preserved
	}
	host.state <- state
	if fail { return failure(.protocol, 'notification failed') }
}

fn (host &FixtureHost) request(_ &Server, method &string, params json2.Any, timeout time.Duration, cancel &CancellationToken) !json2.Any {
	if cancel.is_cancelled() { return cancelled() }
	mut state := <-host.state
	state.requests << RecordedRequest{ method: method.clone(), params: clone_json(&params) }
	if *method == rpc_build {
		assert timeout == build_timeout
		assert state.held
		state.build_calls++
		if params is bool && params { state.full_builds++ }
		code := if state.build_codes.len > 0 { state.build_codes[0] } else { i64(1) }
		if state.build_codes.len > 0 { state.build_codes.delete(0) }
		host.state <- state
		return json2.Any(code)
	}
	command_value := get_json(&params, 'command') or { json2.Any('') }
	command := as_string(&command_value) or { '' }
	if command == command_get_classpaths {
		assert state.held
		state.cp_calls++
		if problem := state.classpath_errors[state.cp_calls] {
			copy := problem.clone()
			host.state <- state
			return copy
		}
		root := state.classpath.project_root or { '' }
		reply := object({
			'projectRoot': json2.Any(root.clone())
			'classpaths':  strings_json(&state.classpath.class_paths)
			'modulepaths': strings_json(&state.classpath.module_paths)
		})
		host.state <- state
		return reply
	}
	if command == command_get_settings {
		if problem := state.vm_error {
			copy := problem.clone()
			host.state <- state
			return copy
		}
		host.state <- state
		return object({
			'org.eclipse.jdt.ls.core.vm.location': json2.Any('/jdk21')
		})
	}
	if command == command_start_debug {
		value := clone_json(&state.debug_port)
		host.state <- state
		return value
	}
	if command == command_debug_settings {
		fail := state.debug_settings_fail
		host.state <- state
		if fail { return failure(.protocol, 'optional debug settings rejected') }
		return json2.Any(json2.Null{})
	}
	if command == command_get_all {
		host.state <- state
		return json2.Any([]json2.Any{})
	}
	host.state <- state
	return failure(.protocol, 'unexpected fixture request ${*method}: ${command}')
}

fn (host &FixtureHost) workspace_symbols(query &string, _ &CancellationToken) ![]string {
	mut state := <-host.state
	state.archive_query = query.clone()
	host.state <- state
	return ['jdt://contents/model.jar/pkg/Outer.class?real-handle']
}

fn (host &FixtureHost) pick_class(uris &[]string, jar &string, package &string, name &string, any_archive bool) !StringOption {
	assert *jar == '/m2/model.jar'
	assert *package == 'pkg'
	assert *name == 'Outer'
	assert !any_archive
	mut state := <-host.state
	state.archive_entry = '${*package}.${*name}'
	host.state <- state
	return StringOption{ value: uris[0].clone() }
}

fn test_missing_outputs_rebuild_once_and_preserve_classpath_after_refresh_failure() {
	root := orchestration_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	module_path := os.join_path(root.clone(), 'app')
	output := os.join_path(module_path.clone(), 'target/classes')
	cp := JavaClasspath{ class_paths: [output.clone()], project_root: module_path.clone() }
	host, gate := fixture_host(root.clone(), cp, [i64(1), 1, 1])
	mut state := <-gate
	state.classpath_errors[2] = JavaError{ kind: .protocol, message: 'classpath refresh failed' }
	gate <- state
	mut manager := new_manager(root.clone(), host)
	defer { manager.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	first := manager.java_launch(&module_path, false, true, false, false, &cancel) or { panic(err) }
	assert first.class_paths == [output.clone()]
	assert first.java_home == ?string('/jdk21')
	second := manager.java_launch(&module_path, false, true, false, false, &cancel) or { panic(err) }
	assert second.class_paths == [output.clone()]
	final_state := <-gate
	assert final_state.build_calls == 3
	assert final_state.full_builds == 1
	assert final_state.cp_calls == 3
	assert final_state.acquired == final_state.released
	assert !final_state.held
	gate <- final_state
}

fn test_external_build_guard_restores_current_configuration_and_releases_on_failure() {
	for fail in [false, true] {
		root := orchestration_dir()
		defer { os.rmdir_all(root.clone()) or {} }
		host, gate := fixture_host(root.clone(), JavaClasspath{}, []i64{})
		mut state := <-gate
		state.notify_fail_at = if fail { 1 } else { 0 }
		gate <- state
		mut manager := new_manager(root.clone(), host)
		defer { manager.drop() }
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		mut guard := manager.java_external_build(&root, &cancel) or {
			assert fail
			assert err.msg() == 'notification failed'
			finished := <-gate
			assert !finished.suspended && !finished.held
			assert finished.acquired == 1 && finished.released == 1
			assert finished.notifications.len == 2
			gate <- finished
			continue
		}
		assert !fail
		mut during := <-gate
		assert during.suspended && during.held
		during.server = Server{
			id:         during.server.id
			generation: during.server.generation
			root:       during.server.root.clone()
			status:     .ready
			running:    true
			config:     LanguageServerConfig{ settings: orchestration_decode('{"java":{"changed":"while-building"}}') }
		}
		gate <- during
		guard.drop()
		guard.drop()
		finished := <-gate
		assert !finished.suspended && !finished.held
		assert finished.acquired == 1 && finished.released == 1
		assert finished.notifications.len == 2
		last := clone_json(&finished.notifications[1])
		assert (json_at(&last, '/settings/java/autobuild/enabled') or { panic('missing autobuild') }) == json2.Any(true)
		assert (json_at(&last, '/settings/java/changed') or { panic('missing changed settings') }) == json2.Any('while-building')
		gate <- finished
	}
}

fn test_delegated_external_launch_does_not_acquire_lock_twice() {
	root := orchestration_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	output := os.join_path(root.clone(), 'target/classes')
	os.mkdir_all(output.clone()) or { panic(err) }
	host, gate := fixture_host(root.clone(), JavaClasspath{ class_paths: [output.clone()] }, []i64{})
	mut state := <-gate
	state.held = true
	state.diagnostics = [orchestration_error_at(os.join_path(root.clone(), 'src/main/java/Broken.java'))]
	gate <- state
	mut manager := new_manager(root.clone(), host)
	defer { manager.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	launch := manager.java_launch(&root, false, false, false, true, &cancel) or { panic(err) }
	assert launch.build == ?JavaBuildStatus(.with_errors)
	assert launch.error_count == 1
	finished := <-gate
	assert finished.acquired == 0 && finished.released == 0 && finished.held
	gate <- finished
}

fn test_build_errors_are_demoted_only_when_resolved_launch_scope_has_no_errors() {
	for resolved in [false, true] {
		root := orchestration_dir()
		defer { os.rmdir_all(root.clone()) or {} }
		output := os.join_path(root.clone(), 'app/target/classes')
		module_path := os.join_path(root.clone(), 'app')
		os.mkdir_all(output.clone()) or { panic(err) }
		cp := if resolved {
			JavaClasspath{ class_paths: [output.clone()] }
		} else {
			JavaClasspath{ class_paths: ['/unknown/output'] }
		}
		host, gate := fixture_host(root.clone(), cp, [i64(2)])
		mut state := <-gate
		state.diagnostics = [orchestration_error_at(os.join_path(root.clone(), 'other/src/main/java/Unrelated.java'))]
		gate <- state
		mut manager := new_manager(root.clone(), host)
		defer { manager.drop() }
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		launch := manager.java_launch(&module_path, false, true, true, false, &cancel) or { panic(err) }
		if resolved {
			assert launch.build == ?JavaBuildStatus(.succeeded)
			assert launch.error_count == 0
		} else {
			assert launch.build == ?JavaBuildStatus(.with_errors)
			assert launch.error_count == 1
		}
	}
}

fn test_classpath_cancellation_and_build_problems_take_precedence_over_failed_build() {
	for kind in [ErrorKind.cancelled, .invalid_input] {
		root := orchestration_dir()
		defer { os.rmdir_all(root.clone()) or {} }
		host, gate := fixture_host(root.clone(), JavaClasspath{}, [i64(0)])
		mut state := <-gate
		state.classpath_errors[1] = JavaError{
			kind:           kind
			message:        'original failure'
			build_problems: if kind == .invalid_input {
				['bad pom']
			} else {
				[]string{}
			}
		}
		gate <- state
		mut manager := new_manager(root.clone(), host)
		defer { manager.drop() }
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		manager.java_launch(&root, false, true, false, false, &cancel) or {
			assert err.msg() == 'original failure'
			assert err.code() == int(kind)
			finished := <-gate
			assert finished.acquired == finished.released && !finished.held
			gate <- finished
			continue
		}
		assert false, 'classpath failure must be returned'
	}
}

fn test_failed_build_with_unavailable_classpath_keeps_all_diagnostics() {
	root := orchestration_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	host, gate := fixture_host(root.clone(), JavaClasspath{}, [i64(0)])
	mut state := <-gate
	state.classpath_errors[1] = JavaError{ kind: .protocol, message: 'classpath unavailable' }
	state.diagnostics = [orchestration_error_at('/other/src/main/java/Failure.java')]
	gate <- state
	mut manager := new_manager(root.clone(), host)
	defer { manager.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	launch := manager.java_launch(&root, false, true, false, false, &cancel) or { panic(err) }
	assert launch.build == ?JavaBuildStatus(.failed)
	assert launch.class_paths.len == 0
	assert launch.error_count == 1
}

fn test_debug_port_is_recorded_when_optional_settings_fail() {
	root := '/project'
	host, gate := fixture_host(root.clone(), JavaClasspath{}, []i64{})
	mut state := <-gate
	state.debug_settings_fail = true
	gate <- state
	mut manager := new_manager(root.clone(), host)
	defer { manager.drop() }
	assert manager.java_debug_server(&root) or { panic(err) } == 53122
	assert manager.java_debug_server_module(53122) == ?string(root.clone())
	assert manager.java_debug_server_module(4711) == none
}

fn test_archive_resolution_uses_server_model_and_outer_multi_release_class() {
	root := '/project'
	host, gate := fixture_host(root.clone(), JavaClasspath{}, []i64{})
	mut manager := new_manager(root.clone(), host)
	defer { manager.drop() }
	uri := manager.archive_class('/m2/model.jar', 'META-INF/versions/21/pkg/Outer\$Inner.class', false) or { panic(err) }
	assert uri == 'jdt://contents/model.jar/pkg/Outer.class?real-handle'
	state := <-gate
	assert state.archive_query == 'pkg.Outer'
	assert state.archive_entry == 'pkg.Outer'
	gate <- state
}

fn test_project_update_preserves_structured_failure_data() {
	root := '/project'
	host, gate := fixture_host(root.clone(), JavaClasspath{}, []i64{})
	mut state := <-gate
	state.notify_problem = JavaError{ kind: .invalid_input, message: 'unresolved plugin', build_problems: ['pom.xml: unresolved plugin'] }
	gate <- state
	mut manager := new_manager(root.clone(), host)
	defer { manager.drop() }
	files := ['/project/pom.xml']
	manager.java_update_project_configs(&files, none) or {
		assert is_build_problem(err)
		assert err.msg() == 'unresolved plugin'
		assert err.code() == int(ErrorKind.invalid_input)
		return
	}
	assert false, 'project update must return the original structured failure'
}

fn orchestration_dir() string {
	root := os.join_path(os.temp_dir(), 'openidea-jdtls-orchestration-${time.sys_mono_now()}')
	os.mkdir_all(root.clone()) or { panic(err) }
	return root.clone()
}

fn orchestration_error_at(path string) Diagnostic {
	return Diagnostic{ path: path, severity: 1, message: 'boom' }
}

fn orchestration_decode(raw string) json2.Any {
	return json2.decode[json2.Any](raw) or { panic(err) }
}
