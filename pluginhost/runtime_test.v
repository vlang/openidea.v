// vtest vflags: -ownership
module pluginhost

import json2
import os
import pluginapi
import sync.arc
import time

fn fixture_root(name string) string {
	path := os.join_path(os.temp_dir(), 'openidea-pluginhost-${name}-${monotonic_now()}')
	os.mkdir_all(path.clone()) or { panic(err) }
	return path
}

fn fixture_manifest(dir &string) !Manifest {
	text := os.read_file(os.join_path(dir.clone(), 'plugin.toml')) or { return err }
	return json2.decode[Manifest](text) or { return err }
}

fn fixture_prepare(pkg &Package) !PreparedSet {
	if pkg.manifest.version == '2.0.0-prepare' { return error('injected prepare failure') }
	mut items := []UiContribution{}
	for point, entries in pkg.manifest.contributes {
		for entry in entries {
			items << UiContribution{ plugin_id: pkg.manifest.id.clone(), point: point.clone(), key: entry.key.clone(), declaration: entry.clone() }
		}
	}
	return PreparedSet{ items: items }
}

fn fixture_commit(pkg &Package, _ &PreparedSet) ! {
	if pkg.manifest.version == '3.0.0-commit' { return error('injected commit failure') }
}

fn fixture_compile(_ &string, _ &string) ! {}

fn fixture_activate(_ &Package, _ &[]string, _ &Limits, _ pluginapi.PluginApi) !RuntimeInstance {
	return RuntimeInstance{ handle: u64(monotonic_now()), has_syntax: true }
}

fn fixture_signature(_ &string, _ &string, _ &string) Signature {
	return Signature{ publisher: 'fixture' }
}

fn fixture_recover(_ &string) ! {}

fn fixture_cleanup(_ &string, _ &string) ! {}

fn fixture_database_cleanup(_ &string) ! {}

fn fixture_filter(_ &string, _ &Invocation, events &[]WorkbenchEvent, _ &pluginapi.Shared) ![]WorkbenchEvent {
	return events.clone()
}

fn fixture_path_validation(_ &string, _ &[]string, _ ?time.Duration) ! {}

fn fixture_hash(_ &string, _ &[]string) !string { return 'fixture-hash' }

fn fixture_runtime(_ u64, request &CallRequest, cancel &pluginapi.CancellationToken, _ time.Duration) ActorReply {
	if request.name == 'block-events' {
		os.write_file(request.text + '.started', 'ready') or { panic(err) }
		until := monotonic_now() + i64(5 * time.second)
		for !os.exists(request.text + '.release') && monotonic_now() < until && !cancel.is_cancelled() {
			time.sleep(time.millisecond)
		}
	}
	if request.kind == .events && request.events.any(it.values.contains('posted-host-panic')) {
		return ActorReply{ failure: .trap, message: 'posted host callback panic' }
	}
	if request.kind == .events {
		if root := request.invocation.workspace_root {
			file := os.join_path(root.clone(), 'events.jsonl')
			old := os.read_file(file.clone()) or { '' }
			os.write_file(file, old + json2.encode(request.events.clone()) + '\n') or { panic(err) }
		}
	}
	if request.name in ['host-panic', 'completion-panic'] {
		time.sleep(25 * time.millisecond)
		return ActorReply{
			failure: .trap
			message: if request.name == 'completion-panic' {
				'completion callback panic'
			} else {
				'host call panic'
			}
		}
	}
	if cancel.is_cancelled() { return ActorReply{ failure: .cancelled } }
	return ActorReply{ value: CallValue{ text: request.name.clone(), claimed: true, tokens: [NativeToken{ start: 0, end: u32(request.text.len), kind: 'keyword' }] } }
}

fn fixture_services() Services {
	return Services{ load_manifest: fixture_manifest, prepare: fixture_prepare, commit: fixture_commit, compile: fixture_compile, activate: fixture_activate, runtime_call: fixture_runtime, signature: fixture_signature, recover: fixture_recover, cleanup: fixture_cleanup, remove_database_sources: fixture_database_cleanup, event_filter: fixture_filter, package_hash: fixture_hash, install_version: fixture_install_version, activate_version: fixture_activate_version, copy_signature: fixture_copy_signature, prune_versions: fixture_prune_versions, shared: pluginapi.Services{ validate_path_filter: fixture_path_validation } }
}

fn fixture_package(root &string, name string, activation []ActivationEvent) string {
	dir := os.join_path(root.clone(), name.clone())
	os.mkdir_all(dir.clone()) or { panic(err) }
	manifest := Manifest{
		id:          name.clone()
		name:        name
		version:     '1.0.0'
		wasm:        'module.wasm'
		required:    ['events']
		activation:  activation
		contributes: {
			'themes':      [Declaration{ key: 'dark' }]
			'runAnything': [Declaration{ key: 'echo' }]
			'secrets':     [Declaration{ key: 'token' }]
		}
	}
	os.write_file(os.join_path(dir.clone(), 'plugin.toml'), json2.encode(manifest)) or { panic(err) }
	os.write_file(os.join_path(dir.clone(), 'module.wasm'), 'fixture') or { panic(err) }
	return dir
}

fn fixture_host(root &string) PluginHost {
	return new_host(os.join_path(root.clone(), 'plugins'), fixture_services(), Limits{ restart_backoff: 0 }) or { panic(err) }
}

fn fixture_load(h &PluginHost, dir &string) LoadedPlugin {
	id := h.load_dir(dir, .linked, none)
	consent := consent_all()
	_ := h.grant(&id, &consent) or { panic(err) }
	return h.get(&id) or { panic(err) }
}

fn test_globs() {
	cases := [['**/*Mapper.xml', 'src/main/UserMapper.xml'], ['**/*Mapper.xml', 'UserMapper.xml'],
		['pom.xml', 'pom.xml'], ['src/**', 'src/a/b'], ['a?c', 'abc']]
	for pair in cases {
		assert glob_match(&pair[0], &pair[1])
	}
	bad := [['*.xml', 'a/b.xml'], ['a?c', 'a/c']]
	for pair in bad {
		assert !glob_match(&pair[0], &pair[1])
	}
}

fn test_percentile_window_consent_and_native_theme() {
	mut meta := new_meta()
	for i in 1 .. 201 { meta.record_call(time.Duration(i) * time.millisecond, i % 2 == 0) }
	assert meta.stats.calls == 200
	assert meta.stats.errors == 100
	assert meta.latencies.len == 128
	assert meta.p95() == 194
	assert meta.stats.max_call_ms == 200
	for color in ['#Ab3', '#12345678'] {
		assert is_hex_color(&color)
	}
	for color in ['#1234', '#zzzzzz'] {
		assert !is_hex_color(&color)
	}
	capability := 'net:crates.io'.to_owned()
	assert consent_all().accepts(&capability)
	root := fixture_root('theme')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	dir := fixture_package(&root, 'fixture.theme', [])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	_ := host.set_theme(ThemeRef{ plugin: plugin.id().clone(), theme: 'dark' }) or { panic(err) }
	host.set_theme_frame('#123456') or { panic(err) }
	assert host.startup_frame() or { '' } == '#123456'
	assert host.active_theme() != none
	host.set_enabled(plugin.id(), false) or { panic(err) }
	assert host.startup_frame() == none
	assert host.active_theme() == none
	host.shutdown()
}

fn actor_call_test(input Actor, name string, soft time.Duration, done chan ActorReply) {
	mut actor := input
	defer { actor.drop() }
	cancel := pluginapi.new_cancellation_token()
	done <- actor.call(CallRequest{ kind: .command, name: name }, &cancel, soft, 5 * time.second)
}

fn receive_reply(done chan ActorReply) ActorReply {
	select {
		reply := <-done {
			return reply
		}
		5 * time.second {
			panic('actor failed to reply')
		}
	}
	return ActorReply{}
}

fn test_host_panics_stop_actor_and_reply_on_every_call_path() {
	// External runtime panic catchers report typed traps to this native mailbox.
	for mode in 0 .. 5 {
		services := fixture_services()
		mut actor := new_actor(RuntimeInstance{ handle: u64(mode + 1) }, &services)
		first := chan ActorReply{cap: 1}
		second := chan ActorReply{cap: 1}
		name := if mode == 4 { 'completion-panic' } else { 'host-panic' }
		soft := if mode in [1, 2] { 5 * time.second } else { time.Duration(0) }
		spawn actor_call_test(actor.clone(), name, soft, first)
		deadline := monotonic_now() + i64(time.second)
		for !actor.is_busy() && monotonic_now() < deadline { time.sleep(time.millisecond) }
		assert actor.is_busy()
		spawn actor_call_test(actor.clone(), 'must not run'.to_owned(), 0, second)
		result := receive_reply(first)
		assert result.failure == .trap
		assert result.message.contains('panic')
		assert receive_reply(second).failure == .stopped
		actor.stop(true)
		assert !actor.is_alive() && !actor.is_busy()
		cancel := pluginapi.new_cancellation_token()
		assert actor.call(CallRequest{}, &cancel, 0, 0).failure == .stopped
		crash := actor.take_crash() or { panic('supervisor must see the trap') }
		assert crash.contains(if mode == 4 {
			'completion callback panic'
		} else {
			'host call panic'
		})
		assert actor.take_crash() == none
		actor.drop()
	}
}

struct TestWorkspace {
	pluginapi.WorkspaceDefaults
	root string
}

fn (w &TestWorkspace) projects() []string { return [w.root.clone()] }

fn (_ &TestWorkspace) buffer_text(_ &string) ?string { return none }

fn (_ &TestWorkspace) document(_ &string) ?pluginapi.Document { return none }

fn (_ &TestWorkspace) apply_edits(_ &string, _ u64, _ &[]pluginapi.TextEdit, _ bool) !u64 {
	return error('unused')
}

fn (_ &TestWorkspace) trusted(_ &string) bool { return true }

fn (w &TestWorkspace) project_of(_ &string) ?string { return w.root.clone() }

fn (_ &TestWorkspace) publish_diagnostics(_ &string, _ &string, _ []pluginapi.Diagnostic) ! {}

fn (w &TestWorkspace) buffer_text_in(_ &pluginapi.Scope, path &string) ?string {
	return w.buffer_text(path)
}

fn (w &TestWorkspace) document_in(_ &string, path &string) ?pluginapi.Document {
	return w.document(path)
}

fn concurrent_activate(input_host PluginHost, input_plugin LoadedPlugin, gate chan bool, done chan bool) {
	mut host := input_host
	defer { host.drop() }
	mut plugin := input_plugin
	defer { plugin.drop() }
	_ := <-gate
	mut actor, _ := host.ensure_active(&plugin, 'main') or { panic(err) }
	defer { actor.drop() }
	done <- true
}

fn concurrent_flush(input PluginHost, gate chan bool, done chan bool) {
	mut host := input
	defer { host.drop() }
	_ := <-gate
	for _ in 0 .. 50 {
		host.flush_events()
		time.sleep(time.microsecond)
	}
	done <- true
}

fn concurrent_post(input PluginHost, path string, gate chan bool, done chan bool) {
	mut host := input
	defer { host.drop() }
	_ := <-gate
	main := 'main'.to_owned()
	for _ in 0 .. 20 {
		host.post_window_events(&main, [WorkbenchEvent{ kind: .file_opened, path: path.clone() }], none)
		time.sleep(time.microsecond)
	}
	done <- true
}

fn test_event_dispatch_does_not_deadlock_with_concurrent_activation() {
	root := fixture_root('concurrency')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	workspace := TestWorkspace{ root: root.clone() }
	assert workspace.projects() == [root.clone()]
	assert workspace.buffer_text(&root) == none
	assert workspace.document(&root) == none
	assert workspace.trusted(&root)
	main := 'main'.to_owned()
	assert workspace.project_of(&main) or { '' } == root
	test_name := 'test'.to_owned()
	workspace.publish_diagnostics(&test_name, &root, []) or { panic(err) }
	host.set_workspace(pluginapi.plugin_workspace(workspace))
	dir := fixture_package(&root, 'fixture.events', [ActivationEvent{ kind: .event, value: 'file-opened' }])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	file := os.join_path(root.clone(), 'app.yaml')
	for _ in 0 .. 20 {
		mut actor, _ := host.ensure_active(&plugin, main.clone()) or { panic(err) }
		defer { actor.drop() }
		assert host.reclaim(&plugin, &actor)
		host.post_window_events(&main, [WorkbenchEvent{ kind: .file_opened, path: file.clone() }], none)
		gate := chan bool{cap: 3}
		done := chan bool{cap: 3}
		spawn concurrent_activate(host.clone(), plugin.clone(), gate, done)
		spawn concurrent_flush(host.clone(), gate, done)
		spawn concurrent_post(host.clone(), file.clone(), gate, done)
		for _ in 0 .. 3 { gate <- true }
		for _ in 0 .. 3 {
			select {
				_ := <-done {
				}
				10 * time.second {
					panic('concurrent activation / dispatch deadlocked')
				}
			}
		}
		assert host.wait_events(5 * time.second)
	}
	host.shutdown()
}

fn test_budget_validation_weak_syntax_and_source_comments_contract() {
	root := fixture_root('calls')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	syntax := host.syntax_provider()
	dir := fixture_package(&root, 'fixture.calls', [])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	hello := 'hello'.to_owned()
	response := host.run_command(plugin.id(), &hello, none, Invocation{}) or { panic(err) }
	assert response.value or { '' } == 'hello'
	assert host.instances() == 1
	main := 'main'.to_owned()
	echo := 'echo'.to_owned()
	command := 'echo hello'.to_owned()
	result := host.run_anything_run(plugin.id(), &main, none, &echo, &command) or { panic(err) }
	assert result
	other := 'other command'.to_owned()
	host.run_anything_run(plugin.id(), &main, none, &echo, &other) or { assert err.msg().contains('prefix') }
	cancel := pluginapi.new_cancellation_token()
	cancel.cancel()
	host.run_command_with_cancel(plugin.id(), &hello, none, Invocation{}, &cancel) or { assert err.msg() == 'cancelled' }
	host.shutdown()
	host.drop()
	language := 'language'.to_owned()
	text := 'text'.to_owned()
	assert syntax.highlights(&language, &text) == none
}

fn fixture_install_version(src &string, root &string, version &string, _ &[]string, hash &string) !pluginapi.MaybeString {
	previous := if value := os.read_file(os.join_path(root.clone(), 'active')) {
		?string(value.trim_space().clone())
	} else {
		?string(none)
	}
	dir := os.join_path(root.clone(), version.clone())
	os.mkdir_all(dir.clone()) or { return err }
	for name in ['plugin.toml', 'module.wasm'] {
		bytes := os.read_file(os.join_path(src.clone(), name.clone())) or { continue }
		os.write_file(os.join_path(dir.clone(), name.clone()), bytes) or { return err }
	}
	os.write_file(os.join_path(dir.clone(), '.package-hash'), hash.clone()) or { return err }
	os.write_file(os.join_path(root.clone(), 'active'), version.clone()) or { return err }
	if before := clone_optional_string(&previous) {
		os.write_file(os.join_path(root.clone(), 'previous'), before.clone()) or { return err }
	}
	return pluginapi.MaybeString{ value: previous }
}

fn fixture_activate_version(root &string, version &string) ! {
	if !os.is_file(os.join_path(root.clone(), version.clone(), 'plugin.toml')) {
		return error('missing fixture rollback version')
	}
	os.write_file(os.join_path(root.clone(), 'active'), version.clone()) or { return err }
}

fn fixture_copy_signature(_ &string, _ &string) ! {}

fn fixture_prune_versions(_ &string) ! {}

fn fixture_version(root &string, id &string, version string) string {
	dir := os.join_path(root.clone(), version.clone())
	os.mkdir_all(dir.clone()) or { panic(err) }
	manifest := Manifest{
		id:          id.clone()
		name:        'transaction'
		version:     version.clone()
		contributes: {
			'themes':   [Declaration{ key: version.clone() }]
			'settings': [Declaration{ key: 'network', properties: [SettingProperty{ key: 'endpoint', kind: 'string', default_value: '"https://api.example"' }] }]
		}
		required:    ['events']
		optional:    ['net:ask', 'net:setting:endpoint', 'process:fixture-tool']
	}
	os.write_file(os.join_path(dir.clone(), 'plugin.toml'), json2.encode(manifest)) or { panic(err) }
	return dir
}

fn test_prepare_and_commit_failures_preserve_installed_contributions_and_grants() {
	root := fixture_root('transactions')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	id := 'fixture.transaction'.to_owned()
	first := fixture_version(&root, &id, '1.0.0')
	bad_prepare := fixture_version(&root, &id, '2.0.0-prepare')
	bad_commit := fixture_version(&root, &id, '3.0.0-commit')
	consent := consent_all()
	before := host.install_from_dir(&first, &consent) or { panic(err) }
	assert before.version == '1.0.0'
	registry := host.registry()
	initial := registry.contributions(&id)
	assert initial.any(it.point == 'themes' && it.key == '1.0.0')
	subject := 'installed:${id}'
	grant_before := host.grant_for(&subject) or { panic('initial grant missing') }
	host.install_from_dir(&bad_prepare, &consent) or { assert err.msg().contains('injected prepare failure') }
	assert (host.info_of(&id) or { panic(err) }).version == '1.0.0'
	assert registry.contributions(&id) == initial
	host.install_from_dir(&bad_commit, &consent) or { assert err.msg().contains('version 1.0.0 was restored') }
	assert (host.info_of(&id) or { panic(err) }).version == '1.0.0'
	assert registry.contributions(&id) == initial
	assert (host.grant_for(&subject) or { panic('restored grant missing') }).granted == grant_before.granted
	mut restored := host.get(&id) or { panic(err) }
	defer { restored.drop() }
	api := host.api_for(&restored)
	defer { drop_owned(api) }
	key := 'endpoint'.to_owned()
	assert api.setting(&pluginapi.Scope{}, &key) or { '' } == '"https://api.example"'
	assert !os.exists(os.join_path(host.plugins_dir().clone(), id.clone(), '3.0.0-commit'))
	host.shutdown()
}

fn test_consent_revocation_reaches_plugin_api_and_drops_session_hosts_and_project_pins() {
	root := fixture_root('grant-sync')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	id := 'fixture.permissions'.to_owned()
	dir := fixture_version(&root, &id, '1.0.0')
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	api := host.api_for(&plugin)
	defer { drop_owned(api) }
	subject := plugin.subject()
	setting := 'endpoint'.to_owned()
	setting_capability := 'net:setting:endpoint'.to_owned()
	expected := 'api.example'.to_owned()
	net_ask := 'net:ask'.to_owned()
	process := 'process:fixture-tool'.to_owned()
	_ := host.approve_net_setting(&id, &setting, false, &expected) or { panic(err) }
	assert api.net_setting_hosts(&subject)[0].approved or { '' } == expected
	_ := host.forget_net_setting(&id, &setting, false) or { panic(err) }
	assert api.net_setting_hosts(&subject)[0].approved == none
	assert api.net_setting_hosts(&subject)[0].pending or { '' } == expected
	host.set_net_hosts_session_only()
	_ := host.approve_net_setting(&id, &setting, false, &expected) or { panic(err) }
	assert api.net_setting_hosts(&subject)[0].approved or { '' } == expected
	_ := host.set_capability(&id, &setting_capability, false) or { panic(err) }
	assert api.net_setting_hosts(&subject)[0].approved == none
	snapshot := host.cell.get().shared.grant_snapshot(&subject) or { panic('shared grant missing') }
	assert !snapshot.capabilities.any(it.kind == .net_setting)
	_ := host.set_capability(&id, &setting_capability, true) or { panic(err) }
	assert api.net_setting_hosts(&subject)[0].approved == none
	mut grant := host.grant_for(&subject) or { panic('grant missing') }
	grant.net_hosts = ['remembered.example']
	host.store_grant(&subject, grant)
	_ := host.set_capability(&id, &net_ask, false) or { panic(err) }
	_ := host.set_capability(&id, &net_ask, true) or { panic(err) }
	assert (host.cell.get().shared.grant_snapshot(&subject) or { panic('shared grant missing') }).net_hosts.len == 0
	executable := os.join_path(root.clone(), 'tool')
	os.write_file(executable.clone(), '#!/bin/sh\nexit 0\n') or { panic(err) }
	os.chmod(executable.clone(), 0o755) or { panic(err) }
	_ := host.choose_program(&id, &process, none, executable.clone()) or { panic(err) }
	_ := host.choose_program(&id, &process, root.clone(), executable.clone()) or { panic(err) }
	_ := host.set_capability(&id, &process, false) or { panic(err) }
	revoked := host.grant_for(&subject) or { panic('grant missing') }
	assert process !in revoked.binaries
	assert process !in revoked.project_binaries[root]
	_ := host.choose_program(&id, &process, none, executable.clone()) or { panic(err) }
	_ := host.choose_program(&id, &process, root.clone(), executable.clone()) or { panic(err) }
	os.write_file(executable.clone(), '#!/bin/sh\nexit 1\n') or { panic(err) }
	_ := host.choose_program(&id, &process, root.clone(), none) or { panic(err) }
	assert process !in (host.grant_for(&subject) or { panic('grant missing') }).granted
	host.shutdown()
}

fn fixture_batches(root &string) [][]WorkbenchEvent {
	text := os.read_file(os.join_path(root.clone(), 'events.jsonl')) or { return [][]WorkbenchEvent{} }
	mut batches := [][]WorkbenchEvent{}
	for line in text.split_into_lines() {
		batches << json2.decode[[]WorkbenchEvent](line) or { panic(err) }
	}
	return batches
}

fn fixture_wait_file(path &string) {
	until := monotonic_now() + i64(3 * time.second)
	for !os.exists(path.clone()) && monotonic_now() < until { time.sleep(time.millisecond) }
	assert os.exists(path.clone())
}

fn fixture_block(input Actor, barrier string, done chan ActorReply) {
	mut actor := input
	defer { actor.drop() }
	cancel := pluginapi.new_cancellation_token()
	done <- actor.call(CallRequest{ kind: .command, name: 'block-events', text: barrier }, &cancel, 0, 5 * time.second)
}

fn test_event_coalescing_debounce_protection_and_closed_generation_at_actual_dequeue() {
	root := fixture_root('event-state')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	host.set_workspace(pluginapi.plugin_workspace(TestWorkspace{ root: root.clone() }))
	dir := fixture_package(&root, 'fixture.queue', [
		ActivationEvent{ kind: .event, value: 'files-changed' },
		ActivationEvent{ kind: .event, value: 'file-saved' },
		ActivationEvent{ kind: .event, value: 'document-changed' },
		ActivationEvent{ kind: .event, value: 'run-exited' },
	])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	api := host.api_for(&plugin)
	defer { drop_owned(api) }
	files_kind := 'files-changed'.to_owned()
	main := 'main'.to_owned()
	api.subscribe_paths_with_options(&files_kind, ['**'], u32(1000)) or { panic(err) }
	mut actor, _ := host.ensure_active(&plugin, main.clone()) or { panic(err) }
	defer { actor.drop() }
	source := FilesSource{ project: root.clone(), generation: 1 }
	host.post_events_from(main.clone(), [WorkbenchEvent{ kind: .files_changed, project: root.clone(), values: ['a'] }], source.clone())
	host.post_events_from(main.clone(), [WorkbenchEvent{
		kind:    .files_changed
		project: root.clone()
		values:  [
			'a',
			'b',
		]
	}], source.clone())
	state := <-host.cell.get().state
	queued := state.queues.values()[0].queue.clone()
	host.cell.get().state <- state
	assert queued.events.len == 1 && queued.events[0].values == ['a', 'b']
	host.flush_events_at(queued.last_event + i64(500 * time.millisecond))
	held := <-host.cell.get().state
	held_count := held.queues.len
	host.cell.get().state <- held
	assert held_count == 1
	host.post_events(main.clone(), [WorkbenchEvent{ kind: .file_saved, path: 'saved' }])
	host.flush_events()
	after_split := <-host.cell.get().state
	split_count := after_split.queues.len
	only_files := after_split.queues.values().all(it.queue.events.all(it.kind == .files_changed))
	host.cell.get().state <- after_split
	assert split_count == 1
	assert only_files
	// Removing the runtime filter must also remove its old debounce snapshot.
	api.unsubscribe(&files_kind)
	host.flush_events()
	assert host.wait_events(3 * time.second)
	observed := fixture_batches(&root)
	assert observed.any(it.any(it.kind == .file_saved))
	assert observed.any(it.any(it.kind == .files_changed && it.values == ['a', 'b']))
	barrier := os.join_path(root.clone(), 'blocked')
	done := chan ActorReply{cap: 1}
	spawn fixture_block(actor.clone(), barrier.clone(), done)
	started := barrier + '.started'
	fixture_wait_file(&started)
	host.post_events_from(main.clone(), [WorkbenchEvent{ kind: .files_changed, project: root.clone(), values: ['c'] }], source.clone())
	host.flush_events()
	host.post_events_from(main.clone(), [WorkbenchEvent{ kind: .files_changed, project: root.clone(), values: ['d'] }], source.clone())
	host.flush_events()
	pending := <-plugin.cell.get().batches.get().state
	pending_count := pending.pending
	mailbox_count := pending.files_pending.len
	merged_files := mailbox_count == 1 && pending.files_pending.values()[0].queue.events[0].values == [
		'c',
		'd',
	]
	running_count := pending.running.len
	plugin.cell.get().batches.get().state <- pending
	assert pending_count == 1
	assert mailbox_count == 1
	assert merged_files
	assert running_count == 0
	host.project_closed(&root, &main)
	newer := FilesSource{ project: root.clone(), generation: 2 }
	host.post_events_from(main.clone(), [WorkbenchEvent{ kind: .files_changed, project: root.clone(), values: ['fresh'] }], newer)
	host.flush_events()
	host.post_events_from(main.clone(), [WorkbenchEvent{ kind: .files_changed, project: root.clone(), values: ['stale'] }], source.clone())
	host.flush_events()
	os.write_file(barrier + '.release', 'done') or { panic(err) }
	assert receive_reply(done).failure == .none
	assert host.wait_events(3 * time.second)
	completed := fixture_batches(&root)
	assert !completed.any(it.any(it.values.any(it in ['c', 'd', 'stale'])))
	assert completed.any(it.any(it.values == ['fresh']))
	mut burst := []WorkbenchEvent{}
	for i in 0 .. 520 { burst << WorkbenchEvent{ kind: .document_changed, path: 'doc-${i}' } }
	burst << WorkbenchEvent{ kind: .run_exited, values: ['exit-one'] }
	burst << WorkbenchEvent{ kind: .run_exited, values: ['exit-two'] }
	host.post_events(main.clone(), burst)
	bounded := <-host.cell.get().state
	final_events := bounded.queues.values()[0].queue.events.clone()
	host.cell.get().state <- bounded
	assert final_events.len == max_queued_events
	assert final_events.filter(it.kind == .run_exited).len == 2
	host.shutdown()
}

fn test_actor_unbounded_mailbox_preserves_protected_batches_and_rejects_after_shutdown() {
	root := fixture_root('mailbox')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	host.set_workspace(pluginapi.plugin_workspace(TestWorkspace{ root: root.clone() }))
	dir := fixture_package(&root, 'fixture.mailbox', [ActivationEvent{ kind: .event, value: 'run-exited' }])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	main := 'main'.to_owned()
	mut actor, _ := host.ensure_active(&plugin, main.clone()) or { panic(err) }
	defer { actor.drop() }
	barrier := os.join_path(root.clone(), 'saturation')
	started := barrier + '.started'
	done := chan ActorReply{cap: 1}
	spawn fixture_block(actor.clone(), barrier.clone(), done)
	fixture_wait_file(&started)
	for index in 0 .. 160 {
		host.post_events(main.clone(), [WorkbenchEvent{ kind: .run_exited, values: ['terminal-${index}'] }])
		host.flush_events()
	}
	batches := <-plugin.cell.get().batches.get().state
	pending_count := batches.pending
	plugin.cell.get().batches.get().state <- batches
	assert pending_count == 160
	actor_state := <-actor.cell.get().state
	queue_count := actor_state.queue.len
	actor.cell.get().state <- actor_state
	assert queue_count == 160
	os.write_file(barrier + '.release', 'done') or { panic(err) }
	assert receive_reply(done).failure == .none
	assert host.wait_events(5 * time.second)
	delivered := fixture_batches(&root)
	assert delivered.len == 160
	for index, batch in delivered {
		assert batch[0].values == ['terminal-${index}']
	}
	actor.stop(true)
	mut pending := <-plugin.cell.get().batches.get().state
	pending.pending++
	plugin.cell.get().batches.get().state <- pending
	owners_before := host.cell.strong_count()
	mut ticket := arc.new(BatchTicket{ batches: plugin.cell.get().batches.clone(), token: 999999 })
	mut rejected_delivery := EventDelivery{ host: host.clone(), plugin: plugin.clone(), kinds: [.run_exited], ordinary: EventQueue{ events: [WorkbenchEvent{ kind: .run_exited }] }, ticket: ticket.clone() }
	actor.post_event(&rejected_delivery)
	rejected_delivery.drop()
	ticket.drop()
	rejected := <-plugin.cell.get().batches.get().state
	rejected_pending := rejected.pending
	plugin.cell.get().batches.get().state <- rejected
	assert rejected_pending == 0
	assert host.cell.strong_count() == owners_before
	host.shutdown()
}

fn test_reaping_reused_runtime_handle_preserves_new_actor_ownership() {
	root := fixture_root('actor-identity')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	dir := fixture_package(&root, 'fixture.identity', [])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	mut old_actor, _ := host.ensure_active(&plugin, none) or { panic(err) }
	defer { old_actor.drop() }
	old_actor.stop(true)
	mut replacement := new_actor(RuntimeInstance{ handle: old_actor.cell.get().id }, &host.cell.get().services)
	defer { replacement.drop() }
	mut state := <-plugin.cell.get().state
	state.runtime = replacement.clone()
	plugin.cell.get().state <- state
	host.reap(&plugin, &old_actor, none)
	mut current := plugin.actor() or { panic('reaping old handle cleared its replacement') }
	defer { current.drop() }
	assert arc.ptr_eq(&current.cell, &replacement.cell)
	assert !host.reclaim(&plugin, &old_actor)
	host.shutdown()
}

fn test_final_host_owner_drops_on_event_worker_without_self_join() {
	root := fixture_root('worker-final-owner')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	host.set_workspace(pluginapi.plugin_workspace(TestWorkspace{ root: root.clone() }))
	dir := fixture_package(&root, 'fixture.final-owner', [ActivationEvent{ kind: .event, value: 'run-exited' }])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	main := 'main'.to_owned()
	mut actor, _ := host.ensure_active(&plugin, main.clone()) or { panic(err) }
	defer { actor.drop() }
	weak := host.cell.downgrade()
	barrier := os.join_path(root.clone(), 'last-owner')
	started := barrier + '.started'
	done := chan ActorReply{cap: 1}
	spawn fixture_block(actor.clone(), barrier.clone(), done)
	fixture_wait_file(&started)
	host.post_events(main.clone(), [WorkbenchEvent{ kind: .run_exited, values: ['last-owner-event'] }])
	host.flush_events()
	host.drop()
	os.write_file(barrier + '.release', 'done') or { panic(err) }
	assert receive_reply(done).failure == .none
	until := monotonic_now() + i64(3 * time.second)
	for !actor.cell.get().exited.load() && monotonic_now() < until { time.sleep(time.millisecond) }
	assert actor.cell.get().exited.load()
	assert weak.upgrade() == none
	assert fixture_batches(&root).len == 1
}

fn test_plugin_cell_drop_releases_retained_batch_owner() {
	root := fixture_root('batch-ownership')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	dir := fixture_package(&root, 'fixture.batch-owner', [])
	mut plugin := fixture_load(&host, &dir)
	assert plugin.cell.strong_count() == 2
	mut batches := plugin.cell.get().batches.clone()
	defer { batches.drop() }
	assert batches.strong_count() == 2
	host.shutdown()
	host.drop()
	plugin.drop()
	assert batches.strong_count() == 1
}

fn test_posted_host_trap_stops_actor_and_releases_batch_ticket() {
	root := fixture_root('posted-trap')
	defer { os.rmdir_all(root) or {} }
	mut host := fixture_host(&root)
	defer { host.drop() }
	dir := fixture_package(&root, 'fixture.posted-trap', [ActivationEvent{ kind: .event, value: 'run-exited' }])
	mut plugin := fixture_load(&host, &dir)
	defer { plugin.drop() }
	mut actor, _ := host.ensure_active(&plugin, none) or { panic(err) }
	defer { actor.drop() }
	host.post_events(none, [WorkbenchEvent{ kind: .run_exited, values: ['posted-host-panic'] }])
	host.flush_events()
	assert host.wait_events(3 * time.second)
	assert !actor.is_alive()
	batches := <-plugin.cell.get().batches.get().state
	finished := batches.pending == 0 && batches.running.len == 0
	plugin.cell.get().batches.get().state <- batches
	assert finished
	host.shutdown()
}
