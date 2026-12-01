module withost

import os
import sync.arc
import time

fn store(grants []Capability) StoreData {
	return new_store('fixture'.to_owned(), HostApi{}, SandboxServices{}, grants, Limits{})
}

struct TestHostContext implements Drop {
mut:
	owner arc.Arc[int]
	calls arc.Atomic[u32]
}

fn (_ &TestHostContext) name() string { return 'tracked native host' }

fn (mut context TestHostContext) drop() {
	context.owner.drop()
	context.calls.drop()
}

fn count_close(context &HostContext, id u64) ! {
	assert id == 77
	if context is TestHostContext { context.calls.add(1) }
}

fn count_release(context &HostContext, _ u64) ! {
	if context is TestHostContext { context.calls.add(1) }
}

fn count_run_target(context &HostContext, _ &string, target RunTarget, generation ?u64) ! {
	assert generation or { 0 } == 9
	assert target.commands[0].workdir_args == none
	if context is TestHostContext { context.calls.add(1) }
}

fn test_final_store_owner_releases_host_and_sandbox_contexts() {
	mut owner := arc.new(17)
	calls := arc.new_atomic(u32(0))
	mut s := new_store('test'.to_owned(), HostApi{ context: TestHostContext{ owner: owner.clone(), calls: calls.clone() }, websocket_close: count_close }, SandboxServices{ context: TestHostContext{ owner: owner.clone(), calls: calls.clone() } }, [], Limits{})
	weak_host := s.host.downgrade()
	weak_owner := owner.downgrade()
	assert owner.strong_count() == 3
	h := s.push(ResourceSlot{ kind: .websocket, id: 77 }) or { panic(err) }
	s.websocket_close(h) or { panic(err) }
	assert calls.load() == 1
	s.drop()
	assert calls.load() == 2
	assert weak_host.upgrade() == none
	assert owner.strong_count() == 1
	owner.drop()
	assert weak_owner.upgrade() == none
}

fn test_validates_ui_paths_without_using_the_plugin_hosts_os() {
	for path in ['/work/repo', 'C:/work/repo', 'C:\\work\\repo', '\\\\server\\share\\repo'] {
		validate_ui_path(&path) or { assert false, '${path}: ${err.msg()}' }
	}
	for path in ['repo', 'C:repo', '/bad\npath', '', '/bad\u0085path'] {
		if _ := validate_ui_path(&path) {
			assert false, path
		}
	}
	long := '/' + 'x'.repeat(8192)
	if _ := validate_ui_path(&long) {
		assert false
	}
}

fn test_clipping_preserves_utf8_byte_limits_and_guest_error_kinds() {
	assert clip('é界x'.to_owned(), 4) == 'é'
	assert clip('é界x'.to_owned(), 5) == 'é界'
	e := guest_error_from(WitError{ kind: .denied, message: 'é'.repeat(3000) })
	assert e.kind == .denied && e.message.len == 4096
}

fn test_capabilities_and_command_checks_precede_host_dispatch() {
	mut s := store([])
	if _ := s.command(ProcessCommand{ program: 'tool'.to_owned(), args: ['x'.repeat(4097)] }) {
		assert false
	} else {
		assert err is WitError
		assert err.code() == int(ErrorKind.denied)
	}
	s.granted = [Capability{ kind: .process, value: 'tool'.to_owned() }]
	if _ := s.command(ProcessCommand{ program: 'tool'.to_owned(), env: [Pair{ key: 'BAD=NAME'.to_owned(), value: 'ok'.to_owned() }] }) {
		assert false
	} else {
		assert err.code() == int(ErrorKind.invalid)
	}
	s.invocation = Invocation{ workspace_root: '/approved'.to_owned() }
	cmd := s.command(ProcessCommand{ program: 'tool'.to_owned(), args: ['a'.to_owned()], env: [Pair{ key: 'X'.to_owned(), value: 'y'.to_owned() }] }) or { panic(err) }
	assert cmd.approval_root or { '' } == '/approved'
	assert cmd.args == ['a'] && cmd.env[0].key == 'X'
}

fn test_hard_and_soft_cancellation_have_different_grace_semantics() {
	mut soft := store([])
	soft.deadline = monotonic_now() - time.second
	soft.cancel.cancel_soft()
	assert soft.cancel.is_cancelled() && !soft.cancel.is_set()
	soft.grant_io_error_grace()
	assert soft.host_io_grace_used
	deadline := soft.deadline
	soft.grant_io_error_grace()
	assert soft.deadline == deadline
	mut hard := store([])
	hard.deadline = monotonic_now() - time.second
	before := hard.deadline
	hard.cancel.cancel()
	hard.grant_io_error_grace()
	assert hard.deadline == before && !hard.host_io_grace_used
	mut early := store([])
	before_early := early.deadline
	early.grant_io_error_grace()
	assert early.deadline == before_early && !early.host_io_grace_used
}

fn test_background_budget_renews_without_shrinking_and_fuel_saturates() {
	mut s := new_store('test'.to_owned(), HostApi{}, SandboxServices{}, [], Limits{ timeout: time.second, background: 3 * time.second, fuel: 100 })
	start := s.call_started
	s.renew_background(start)
	assert s.deadline == start + 3 * time.second
	assert s.active_fuel == 300
	s.deadline = start + 20 * time.second
	s.renew_background(start)
	assert s.deadline == start + 20 * time.second
	s.limits = Limits{ timeout: time.millisecond, background: 60 * time.second, fuel: u64(0xffffffffffffffff) }
	s.renew_background(start)
	assert s.active_fuel == u64(0xffffffffffffffff)
}

fn test_transport_resources_close_on_drop_and_keep_explicit_close_live() {
	calls := arc.new_atomic(u32(0))
	owner := arc.new(17)
	host := HostApi{ context: TestHostContext{ owner: owner.clone(), calls: calls.clone() }, websocket_close: count_close }
	mut s := new_store('test'.to_owned(), host, SandboxServices{}, [], Limits{})
	h := s.push(ResourceSlot{ kind: .websocket, id: 77 }) or { panic(err) }
	s.websocket_close(h) or { panic(err) }
	assert calls.load() == 1
	assert s.websocket_id(h) or { 0 } == 77
	s.websocket_drop(h) or { panic(err) }
	assert calls.load() == 2
	if _ := s.websocket_id(h) {
		assert false
	} else {
		assert err is TrapError
	}
	s.drop()
	assert calls.load() == 2
	assert owner.strong_count() == 1
}

fn test_resource_types_and_failed_allocation_release_native_transport() {
	calls := arc.new_atomic(u32(0))
	owner := arc.new(17)
	host := HostApi{ context: TestHostContext{ owner: owner.clone(), calls: calls.clone() }, release_process: count_release }
	mut s := new_store('test'.to_owned(), host, SandboxServices{}, [], Limits{})
	h := s.push(ResourceSlot{ kind: .child, id: 44 }) or { panic(err) }
	if _ := s.websocket_id(h) {
		assert false
	} else {
		assert err is TrapError
	}
	s.next_resource = 0
	if _ := s.push(ResourceSlot{ kind: .child, id: 45 }) {
		assert false
	} else {
		assert err is TrapError
	}
	assert calls.load() == 1
	s.drop()
	assert calls.load() == 2
	assert owner.strong_count() == 1
}

fn test_prompt_context_and_wait_are_preserved() {
	host := HostApi{
		ask: fn (_ &HostContext, client &MaybeString, p Prompt, _ &CancelToken) !MaybeStrings {
			assert client.value or { '' } == 'action-window'
			assert p.kind == .input && !p.multiline
			time.sleep(3 * time.millisecond)
			return MaybeStrings{ value: ['answer'.to_owned()] }
		}
	}
	mut s := new_store('test'.to_owned(), host, SandboxServices{}, [], Limits{})
	s.action_prompt_client = 'action-window'.to_owned()
	old_deadline := s.deadline
	old_start := s.call_started
	answer := s.input('Prompt'.to_owned(), none) or { panic(err) }
	assert answer.value or { '' } == 'answer'
	assert s.deadline - old_deadline == s.call_started - old_start
	assert s.deadline > old_deadline
	if _ := s.input_multiline('Prompt'.to_owned(), none) {
		assert false
	} else {
		assert err.code() == int(ErrorKind.invalid)
	}
}

fn test_status_menus_and_notification_limits_validate_before_side_effects() {
	if _ := status_menu([StatusMenuEntry{ kind: .action, label: 'bad\nlabel'.to_owned() }]) {
		assert false
	}
	if _ := notification_actions([NotificationAction{}, NotificationAction{}, NotificationAction{},
		NotificationAction{}]) {
		assert false
	}
	menu := status_menu([StatusMenuEntry{ kind: .separator },
		StatusMenuEntry{ kind: .header, label: 'Section'.to_owned() },
		StatusMenuEntry{ kind: .action, label: 'Run'.to_owned(), argument: 'x'.to_owned() }]) or { panic(err) }
	assert menu.len == 3 && menu[2].argument or { '' } == 'x'
}

fn fixture_capability(_ &HostContext, _ &string, ws bool) !Capability {
	return Capability{
		kind:  .net
		value: if ws {
			'socket.example'.to_owned()
		} else {
			'api.example'.to_owned()
		}
	}
}

fn test_net_permission_secret_and_body_gates_and_timeout_clipping() {
	host := HostApi{
		net_ask: fn (_ &HostContext, _ &string, client &MaybeString, _ &string, _ &CancelToken) !MaybeBool {
			assert client.value == none
			return MaybeBool{ value: false }
		}
	}
	mut s := new_store('test'.to_owned(), host, SandboxServices{ net_capability: fixture_capability }, [Capability{ kind: .net_ask }], Limits{})
	request := s.net_request(Request{ url: 'https://api.example'.to_owned(), timeout_ms: 1 }) or { panic(err) }
	assert request.timeout == time.millisecond
	assert request.grants.len == 2
	if _ := s.net_request(Request{ url: 'https://api.example'.to_owned(), headers: [Pair{ value: '{{secret:token}}'.to_owned() }] }) {
		assert false
	} else {
		assert err.code() == int(ErrorKind.denied)
	}
	s.granted = [Capability{ kind: .net, value: 'api.example'.to_owned() }]
	if _ := s.net_request(Request{ url: 'https://api.example'.to_owned(), body: []u8{len: max_request_body + 1} }) {
		assert false
	} else {
		assert err.code() == int(ErrorKind.invalid)
	}
}

fn test_diagnostic_conversion_keeps_source_fields_and_limits() {
	items := []Diagnostic{len: max_diagnostics + 1, init: Diagnostic{
		message: 'x'.repeat(4200)
		code:    'code'.to_owned()
		tags:    [
			'deprecated'.to_owned(),
			'unnecessary'.to_owned(),
		]
	}}
	source := 'plugin.test'
	converted := diagnostics_from_wit(items, &source)
	assert converted.len == max_diagnostics && converted[0].message.len == 4096
	assert converted[0].server or { '' } == source
	assert converted[0].source or { '' } == source
	assert converted[0].unnecessary && converted[0].deprecated
	back := diagnostic_to_wit(converted[0].clone())
	assert back.tags == ['unnecessary', 'deprecated']
	assert back.code or { '' } == 'code'
}

fn test_project_generation_and_legacy_registration() {
	seen := arc.new_atomic(u32(0))
	owner := arc.new(17)
	host := HostApi{ context: TestHostContext{ owner: owner.clone(), calls: seen.clone() }, require_api: fn (_ &HostContext, _ &string, _ int) ! {}, register_run_target: count_run_target }
	mut s := new_store('test'.to_owned(), host, SandboxServices{}, [Capability{ kind: .process, value: 'tool'.to_owned() }], Limits{})
	h := s.push(ResourceSlot{ kind: .project, project: ProjectRes{ root: '/root'.to_owned(), generation: 9 } }) or { panic(err) }
	s.run_target_register(h, RunTarget{ program: 'tool'.to_owned(), commands: [CommandOverride{ name: 'run'.to_owned(), workdir_args: ['--cwd'.to_owned()] }] }) or { panic(err) }
	assert seen.load() == 1
}

fn test_missing_dependencies_fail_and_guest_errors_remain_distinct_from_traps() {
	mut s := store([Capability{ kind: .storage }])
	if _ := s.storage_get('key'.to_owned()) {
		assert false
	} else {
		assert err is WitError
		assert err.code() == int(ErrorKind.failed)
		assert err.msg().contains('HostApi.storage_get')
	}
	if _ := s.editor_path(Handle{ id: 999, kind: .editor }) {
		assert false
	} else {
		assert err is TrapError
	}
}

fn test_file_stat_uses_lstat_and_native_binary_reads_are_bounded() {
	dir := os.join_path(os.vtmp_dir(), 'withost-${os.getpid()}')
	os.mkdir_all(dir.clone()) or { panic(err) }
	defer { os.rmdir_all(dir.clone()) or {} }
	path := os.join_path(dir.clone(), 'binary')
	os.write_file_array(path.clone(), [u8(0), 1, 255]) or { panic(err) }
	mut s := new_store('test'.to_owned(), HostApi{}, SandboxServices{}, [
		Capability{kind: .fs_read, value: dir.clone()},
	], Limits{})
	bytes := s.fs_read_bytes(path.clone()) or { panic(err) }
	assert bytes == [u8(0), 1, 255]
	stat := s.fs_stat(path.clone()) or { panic(err) }
	assert stat.kind == .file && stat.size == 3
	roots := [dir.clone()]
	assert s.sandbox.inside(&s.sandbox.context, &roots, &path) or { false }
	ungranted := os.join_path(os.vtmp_dir(), 'withost-sibling-${os.getpid()}')
	os.write_file(ungranted.clone(), 'other') or { panic(err) }
	defer { os.rm(ungranted.clone()) or {} }
	if _ := s.fs_read_bytes(ungranted.clone()) {
		assert false
	} else {
		assert err.code() == int(ErrorKind.denied)
	}
	$if !windows {
		link := os.join_path(dir.clone(), 'link')
		os.symlink(path.clone(), link.clone()) or { panic(err) }
		lstat := file_stat(&link, &link) or { panic(err) }
		assert lstat.kind == .symlink
	}
}
