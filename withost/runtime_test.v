// vtest vflags: -ownership
module withost

import pluginapi
import os
import time

fn test_validates_ui_paths_without_using_the_plugin_hosts_os() {
	for path in ['/work/repo', 'C:/work/repo', r'C:\work\repo', r'\\server\share\repo'] {
		validate_ui_path(&path) or { panic(err) }
	}
	for path in ['repo', 'C:repo', '/bad\npath', '', '/bad\u0085path'] {
		mut rejected := false
		validate_ui_path(&path) or { rejected = true }
		assert rejected
	}
	oversized := '/' + 'x'.repeat(8192)
	mut rejected := false
	validate_ui_path(&oversized) or { rejected = true }
	assert rejected
}

fn fixture_store(fixture_grants []pluginapi.Capability) StoreData {
	api := pluginapi.new_api(pluginapi.Package{ manifest: pluginapi.Manifest{ id: 'test.withost'.to_owned(), api_minor: 18 } }, pluginapi.new_shared())
	config := StoreConfig{ plugin_id: 'test.withost'.to_owned(), granted: fixture_grants, interactive: true, user_invoked: true, invocation: Invocation{ client: pluginapi.Scope{ present: true, window: 'window'.to_owned() }, workspace_root: pluginapi.Scope{ present: true, window: '/project'.to_owned() } }, limits: Limits{ timeout: time.second, background: 10 * time.second, fuel: 100 } }
	return new_store(api, config)
}

fn grant(name string) pluginapi.Capability {
	return pluginapi.Capability{ kind: .other, key: name }
}

fn test_capabilities_cover_domains_paths_and_ipc_without_widening_authority() {
	assert capability_covers(&pluginapi.Capability{ kind: .net, host: '*.EXAMPLE.COM'.to_owned() }, &pluginapi.Capability{ kind: .net, host: 'api.example.com.'.to_owned() })
	assert !capability_covers(&pluginapi.Capability{ kind: .net, host: '*.example.com'.to_owned() }, &pluginapi.Capability{ kind: .net, host: 'example.com'.to_owned() })
	assert !capability_covers(&pluginapi.Capability{ kind: .net, host: 'example.com'.to_owned() }, &pluginapi.Capability{ kind: .net_http, host: 'example.com'.to_owned() })
	assert !capability_covers(&pluginapi.Capability{ kind: .net_setting, key: 'endpoint'.to_owned() }, &pluginapi.Capability{ kind: .net_setting, key: 'endpoint'.to_owned(), http: true })
	fs_grant := grant('fs.read:/data'.to_owned())
	fs_child := grant('fs.read:/data/file'.to_owned())
	fs_sibling := grant('fs.read:/database/file'.to_owned())
	ipc_grant := grant('ipc:/tmp/app-*.sock'.to_owned())
	ipc_match := grant('ipc:/tmp/app-123.sock'.to_owned())
	ipc_other_parent := grant('ipc:/tmp/sub/app-123.sock'.to_owned())
	assert capability_covers(&fs_grant, &fs_child)
	assert !capability_covers(&fs_grant, &fs_sibling)
	normalized_path := grant('fs.read:/data//./file'.to_owned())
	assert capability_covers(&fs_grant, &normalized_path)
	normalized_grant := grant('fs.read:/data/./'.to_owned())
	assert capability_covers(&normalized_grant, &fs_child)
	parent_component := grant('fs.read:/data/../other'.to_owned())
	assert capability_covers(&fs_grant, &parent_component) // lexical; sandbox resolves the real path
	assert capability_covers(&ipc_grant, &ipc_match)
	assert !capability_covers(&ipc_grant, &ipc_other_parent)
}

fn test_capability_errors_remain_distinct_from_resource_traps() {
	mut denied_store := fixture_store([]pluginapi.Capability{})
	bad := Resource{ id: 99, kind: .project }
	mut denied_result := false
	denied_store.project_root_path(bad) or { denied_result = err is pluginapi.HostError && err.code() == int(pluginapi.ErrorKind.denied) }
	assert denied_result
	mut allowed_store := fixture_store([grant('project.read'.to_owned())])
	mut trapped := false
	allowed_store.project_root_path(bad) or { trapped = err is ResourceTrap }
	assert trapped
	handle := allowed_store.push(ProjectRes{ root: '/work'.to_owned(), generation: 9 }) or { panic(err) }
	assert allowed_store.project_root_path(handle) or { panic(err) } == '/work'
	wrong := Resource{ id: handle.id, kind: .editor }
	mut wrong_kind := false
	allowed_store.editor_path(wrong) or { wrong_kind = err is ResourceTrap }
	assert wrong_kind
	allowed_store.project_drop(handle) or { panic(err) }
	mut stale := false
	allowed_store.project_root_path(handle) or { stale = err is ResourceTrap }
	assert stale
}

fn test_budget_renewal_grace_soft_and_hard_cancellation() {
	mut store := fixture_store([]pluginapi.Capability{})
	store.deadline = time.sys_mono_now() - 1
	store.cancel.cancel()
	store.grant_io_error_grace()
	assert store.host_io_grace_used
	assert store.remaining() > 0
	before := store.deadline
	store.grant_io_error_grace()
	assert store.deadline == before
	store.arm_call(Invocation{}, pluginapi.new_cancellation_token(), time.second)
	store.hard_cancel.cancel()
	store.deadline = time.sys_mono_now() - 1
	store.grant_io_error_grace()
	assert !store.host_io_grace_used
	now := time.sys_mono_now()
	store.renew_background(now)
	assert store.deadline >= now + i64(10 * time.second)
	assert store.active_fuel == 1000
}

fn test_resource_cleanup_and_runtime_finish_share_task_state() {
	mut store := fixture_store([]pluginapi.Capability{})
	retained := store.host().shared.clone()
	task := store.task_begin('working'.to_owned(), true) or { panic(err) }
	assert store.active_task_count() == 1
	store.task_report(task, 1, u32(10), 'tick'.to_owned()) or { panic(err) }
	store.task_report(task, 2, u32(10), 'suppressed'.to_owned()) or { panic(err) }
	store.task_report(task, 10, u32(10), 'complete'.to_owned()) or { panic(err) }
	events := retained.drain_events()
	mut reports := 0
	for event in events { if event.kind == .task_progress { reports++ } }
	assert reports == 2
	store.finish_call()
	assert store.active_task_count() == 0
	assert !store.interactive
	assert !store.invocation.client.present
	after := retained.drain_events()
	assert after.any(it.kind == .task_ended)
	store.drop()
	assert retained.drain_events().len == 0
}

fn prompt_answer_worker(retained pluginapi.Shared) bool {
	for _ in 0 .. 500 {
		events := retained.drain_events()
		for event in events {
			if event.kind == .prompt_requested {
				time.sleep(20 * time.millisecond)
				return retained.answer_prompt(event.id.u64(), pluginapi.PromptAnswer{ keys: ['chosen'.to_owned()] })
			}
		}
		time.sleep(time.millisecond)
	}
	return false
}

fn test_prompt_wait_is_excluded_and_resolution_client_is_scoped() {
	mut store := fixture_store([]pluginapi.Capability{})
	store.set_call_context(false, false, pluginapi.Scope{ present: true, window: 'resolver'.to_owned() })
	before := store.deadline
	worker := spawn prompt_answer_worker(store.host().shared.clone())
	answer := store.input('value'.to_owned(), none) or { panic(err) }
	assert worker.wait()
	assert answer.value or { '' } == 'chosen'
	assert store.deadline - before >= i64(20 * time.millisecond)
	mut refused := false
	store.input_multiline('value'.to_owned(), none) or { refused = err.code() == int(pluginapi.ErrorKind.invalid) }
	assert refused
}

fn test_utf8_clipping_status_menus_and_notification_limits() {
	text := 'a€b'.to_owned()
	assert clip(&text, 3) == 'a'
	assert clip(&text, 4) == 'a€'
	good := status_menu([
		pluginapi.StatusMenuEntry{ kind: .action, label: 'Run'.to_owned(), command: 'run'.to_owned() },
		pluginapi.StatusMenuEntry{ kind: .separator },
	]) or { panic(err) }
	assert good.len == 2
	mut bad := false
	status_menu([pluginapi.StatusMenuEntry{ kind: .header, label: 'bad\nlabel'.to_owned() }]) or { bad = true }
	assert bad
	mut excessive := false
	notification_actions([]pluginapi.NotificationAction{len: 4}) or { excessive = true }
	assert excessive
	mut oversized := false
	notification_actions([pluginapi.NotificationAction{ label: 'Go'.to_owned(), argument: 'x'.repeat((64 << 10) + 1) }]) or { oversized = true }
	assert oversized
}

fn test_commands_validate_environment_and_transfer_approval_root() {
	mut store := fixture_store([pluginapi.Capability{ kind: .process, key: 'tool'.to_owned() }])
	cmd := store.command(pluginapi.ProcessCommand{ program: 'tool'.to_owned(), args: ['a'.to_owned()], env: [pluginapi.Pair{ key: 'NAME'.to_owned(), value: 'value'.to_owned() }] }) or { panic(err) }
	assert cmd.approval_root or { '' } == '/project'
	mut invalid_env := false
	store.command(pluginapi.ProcessCommand{ program: 'tool'.to_owned(), env: [pluginapi.Pair{ key: 'BAD=NAME'.to_owned() }] }) or { invalid_env = true }
	assert invalid_env
	mut invalid_value := false
	store.command(pluginapi.ProcessCommand{ program: 'tool'.to_owned(), env: [pluginapi.Pair{ key: 'NAME'.to_owned(), value: 'bad\x00value'.to_owned() }] }) or { invalid_value = true }
	assert invalid_value
	mut too_many := false
	store.command(pluginapi.ProcessCommand{ program: 'tool'.to_owned(), args: []string{len: 257} }) or { too_many = true }
	assert too_many
}

fn test_network_body_and_secret_authority_and_timeout() {
	mut store := fixture_store([pluginapi.Capability{ kind: .net, host: 'example.com'.to_owned() }])
	store.deadline = time.sys_mono_now() + i64(2 * time.second)
	request := store.net_request(NetRequest{ method: 'GET'.to_owned(), url: 'https://example.com/'.to_owned(), timeout_ms: 30000 }) or { panic(err) }
	assert request.timeout <= 1750 * time.millisecond
	assert request.grants.len == 1
	mut secret_denied := false
	store.net_request(NetRequest{ method: 'GET'.to_owned(), url: 'https://example.com/'.to_owned(), headers: [pluginapi.Pair{ key: 'Authorization'.to_owned(), value: '{{secret:token}}'.to_owned() }] }) or { secret_denied = err.code() == int(pluginapi.ErrorKind.denied) }
	assert secret_denied
	mut body_refused := false
	store.net_request(NetRequest{ method: 'POST'.to_owned(), url: 'https://example.com/'.to_owned(), body: []u8{len: max_request_body + 1} }) or { body_refused = err.code() == int(pluginapi.ErrorKind.invalid) }
	assert body_refused
}

fn test_diagnostic_conversion_keeps_provenance_tags_and_bounds() {
	source := 'my.plugin'.to_owned()
	input := Diagnostic{
		message: 'x'.repeat(4200)
		tags:    ['unnecessary'.to_owned(), 'deprecated'.to_owned(), 'ignored'.to_owned()]
		code:    'c'.repeat(140)
	}
	out := diagnostics_from_wit([input], &source)
	assert out.len == 1
	assert out[0].message.len == 4096
	assert out[0].code or { '' } == 'c'.repeat(128)
	assert out[0].source or { '' } == source
	assert out[0].server or { '' } == source
	converted := diagnostic_to_wit(out[0])
	assert converted.tags == ['unnecessary', 'deprecated']
	assert converted.related.len == 0
}

fn test_external_path_resolution_is_explicit_and_never_assumed() {
	mut store := fixture_store([grant('project.read'.to_owned())])
	project := store.push(ProjectRes{ root: '/project'.to_owned() }) or { panic(err) }
	mut rejected := false
	store.project_read_file(project, 'file.txt'.to_owned()) or { rejected = err.msg().contains('sandbox::resolve') }
	assert rejected
}

// The test resolver authorizes only an exact, explicitly supplied read grant.
// Production never uses this fixture; its sandbox adapter fails closed by default.
fn fixture_fs_resolve(request &SandboxRequest) !string {
	if request.mode != .read || !request.grant_mode {
		return invalid('unexpected test resolution mode')
	}
	for capability in request.grants {
		if capability.kind == .other && capability.key == 'fs.read:' + request.path {
			return request.path.clone()
		}
	}
	return denied('test path has no exact grant')
}

fn test_bounded_binary_reads_metadata_and_directory_order() {
	temp := os.join_path(os.temp_dir(), 'withost-fs-${time.sys_mono_now()}')
	os.mkdir_all(temp.clone()) or { panic(err) }
	defer { os.rmdir_all(temp.clone()) or {} }
	full := os.join_path(temp.clone(), 'z-full')
	empty := os.join_path(temp.clone(), 'a-empty')
	large := os.join_path(temp.clone(), 'm-large')
	missing := os.join_path(temp.clone(), 'missing')
	os.write_file(full.clone(), 'abcd') or { panic(err) }
	os.write_file(empty.clone(), '') or { panic(err) }
	os.write_file(large.clone(), 'abcde') or { panic(err) }
	mut store := fixture_store([grant('fs.read:' + full), grant('fs.read:' + empty),
		grant('fs.read:' + large), grant('fs.read:' + missing), grant('fs.read:' + temp)])
	store.services = Services{ resolve: fixture_fs_resolve, max_read_bytes: 4 }
	bytes := store.fs_read_bytes(full.clone()) or { panic(err) }
	assert bytes == 'abcd'.bytes()
	empty_bytes := store.fs_read_bytes(empty.clone()) or { panic(err) }
	assert empty_bytes.len == 0
	mut excessive_bytes := false
	store.fs_read_bytes(large.clone()) or { excessive_bytes = err.code() == int(pluginapi.ErrorKind.invalid) }
	assert excessive_bytes
	mut missing_file := false
	store.fs_read_bytes(missing.clone()) or { missing_file = err.code() == int(pluginapi.ErrorKind.not_found) }
	assert missing_file
	info := store.fs_stat(full.clone()) or { panic(err) }
	assert info.kind == .file
	assert info.size == 4
	assert info.modified or { u64(0) } > 0
	entries := store.fs_read_dir(temp.clone()) or { panic(err) }
	assert entries.map(it.name) == ['a-empty', 'm-large', 'z-full']
}

fn fixture_editor_resolve(request &SandboxRequest) !string {
	if request.mode == .read && request.roots == ['/project'] && request.path == '/project/file' {
		return request.path.clone()
	}
	return invalid('outside editor test root')
}

fn fixture_editor_open(client &string, path &string, selection ?pluginapi.Range) ! {
	assert *client == 'window'
	assert *path == '/project/file'
	selected := selection or { return invalid('selection was lost') }
	assert selected.start.line == 3
	assert selected.end.character == 8
}

fn test_editor_open_keeps_selection_in_one_complete_host_request() {
	mut store := fixture_store([grant('project.read'.to_owned())])
	store.services = Services{ resolve: fixture_editor_resolve, editor_open: fixture_editor_open }
	selection := pluginapi.Range{ start: pluginapi.Position{ line: 3 }, end: pluginapi.Position{ character: 8 } }
	store.editor_open('/project/file'.to_owned(), selection) or { panic(err) }
}

fn test_optional_payload_validation_preserves_transferred_owners() {
	actions := notification_actions([pluginapi.NotificationAction{
		label:    'Go'.to_owned()
		command:  'run'.to_owned()
		argument: '{"key":"value"}'.to_owned()
	}]) or { panic(err) }
	assert actions[0].argument or { '' } == '{"key":"value"}'
	entries := status_menu([pluginapi.StatusMenuEntry{
		kind:        .action
		label:       'Go'.to_owned()
		command:     'run'.to_owned()
		description: 'Details'.to_owned()
		argument:    'payload'.to_owned()
	}]) or { panic(err) }
	assert entries[0].description or { '' } == 'Details'
	assert entries[0].argument or { '' } == 'payload'
	item := pluginapi.StatusItem{ text: 'status'.to_owned(), tooltip: 'tooltip'.to_owned(), command: 'run'.to_owned() }
	clipped := clipped_status(&item)
	assert clipped.tooltip or { '' } == 'tooltip'
	assert item.tooltip or { '' } == 'tooltip'
	clipboard := pluginapi.ClipboardContent{ text: 'clip'.to_owned(), image: [u8(1), 2, 3] }
	validate_clipboard_content(&clipboard) or { panic(err) }
	assert clipboard.text or { '' } == 'clip'
	assert clipboard.image or { []u8{} } == [u8(1), 2, 3]
	mut store := fixture_store([pluginapi.Capability{ kind: .net, host: 'example.com'.to_owned() }])
	request := store.net_request(NetRequest{
		method: 'POST'.to_owned()
		url:    'https://example.com/'.to_owned()
		body:   [
			u8(5),
			6,
			7,
		]
	}) or { panic(err) }
	assert request.body or { []u8{} } == [u8(5), 6, 7]
}

fn test_content_reply_preserves_empty_diff_sides_and_absence() {
	converted := content_reply_from_wit(ContentReply{
		saved: false
		diff:  ContentDiff{
			left:  ''.to_owned()
			right: 'right'.to_owned()
			title: 'Diff'.to_owned()
		}
	})
	diff := converted.diff or { panic('content diff was lost') }
	assert diff.left or { panic('empty side became absent') } == ''
	assert diff.right or { panic('right side became absent') } == 'right'
	assert converted.saved == ?bool(false)
	absent := content_reply_from_wit(ContentReply{})
	assert absent.diff == none
	assert absent.saved == none
}
