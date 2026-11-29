module agentmanager

import os
import rand
import sync.arc
import time
import x.json2

// Tests use the real manager/Task/Client/OpeningPeer ownership graph. Only the
// explicitly imported provider and transport boundaries are replaced.
struct SessionTestHarness {
	state shared SessionTestState
}

struct SessionTestState {
mut:
	methods     []string
	kills       int
	fail_method string
	callbacks   ?ClientCallbacks
}

struct SessionTestFixture {
	root    string
	id      string
	manager AgentManager
	harness arc.Arc[SessionTestHarness]
}

fn (harness &SessionTestHarness) methods() []string {
	rlock harness.state {
		return harness.state.methods.clone()
	}
}

fn (harness &SessionTestHarness) kills() int {
	rlock harness.state {
		return harness.state.kills
	}
}

fn (harness &SessionTestHarness) callback_copy() ?ClientCallbacks {
	rlock harness.state {
		return harness.state.callbacks
	}
}

fn session_test_providers(_ ?string, _ ?arc.Arc[SecretsBox]) []ProviderSpec {
	return [ProviderSpec{ id: 'fixture', name: 'Fixture', driver: .acp, command: 'fixture' }]
}

fn session_test_resolve(spec &ProviderSpec, _ string) !ProviderSpec { return spec.clone() }

fn session_test_no_git() bool { return false }

fn session_test_fixture(fail_method string) !SessionTestFixture {
	root := os.join_path(os.vtmp_dir(), 'agent-session-' + rand.uuid_v4())
	os.mkdir_all(os.join_path(root, 'tasks')) or { return err }
	harness := arc.new(SessionTestHarness{ state: SessionTestState{ fail_method: fail_method } })
	connector_owner := harness.clone()
	connector := fn [connector_owner] (_ &ProviderSpec, _ string, callbacks ClientCallbacks, _ fn (string)) !Peer {
		harness := connector_owner.get()
		lock harness.state {
			harness.state.callbacks = callbacks
		}
		request_owner := connector_owner.clone()
		kill_owner := connector_owner.clone()
		return new_peer(PeerHooks{
			request: fn [request_owner] (method string, _ json2.Any, _ u64) !json2.Any {
				harness := request_owner.get()
				mut fail := false
				lock harness.state {
					harness.state.methods << method.clone()
					fail = harness.state.fail_method == method
				}
				if fail { return RpcError{ code: -32042, message: 'fixture request failed' } }
				return match method {
					'initialize' {
						json2.Any({
							'agentCapabilities': json2.Any({
								'loadSession': json2.Any(true)
							})
						})
					}
					'session/new', 'session/load' {
						json2.Any({
							'sessionId': json2.Any('fixture-session')
						})
					}
					else { json2.Any(map[string]json2.Any{}) }
				}
			}
			kill:    fn [kill_owner] () {
				harness := kill_owner.get()
				lock harness.state {
					harness.state.kills++
				}
			}
			notify:  fn (_ string, _ json2.Any) ! {}
		})
	}
	paths := AgentPaths{
		project_root:  root.clone()
		store_dir:     os.join_path(root, 'tasks')
		worktrees_dir: os.join_path(root, 'worktrees')
		models_file:   os.join_path(root, 'models.json')
	}
	ports := ExternalPorts{
		provider_load: session_test_providers
		session:       SessionPorts{ resolve_launch: session_test_resolve }
	}
	manager := new_manager_with_connector(paths, ports, connector)
	common := manager.common.get()
	lock common.state {
		common.state.git_enabled = session_test_no_git
	}
	task := manager.create(NewAgentTask{ provider: 'fixture', prompt: AgentPrompt{ text: 'Initial title' }, idle: true }) or {
		return err
	}
	return SessionTestFixture{ root: root, id: task.id.clone(), manager: manager, harness: harness }
}

fn (fixture &SessionTestFixture) cleanup() {
	fixture.manager.shutdown()
	// Delayed persistence jobs have a stale epoch after shutdown and cannot write.
	os.rmdir_all(fixture.root) or {}
}

fn test_opening_guard_hands_off_live_and_cached_connection_is_reused() {
	fixture := session_test_fixture('') or { panic(err) }
	defer { fixture.cleanup() }
	owner := fixture.manager.task(fixture.id.clone()) or { panic(err) }
	task := owner.get()
	epoch := task.common.get().shutdown_epoch()
	live := task.ensure_session(epoch) or { panic(err) }
	assert live.session == 'fixture-session'
	assert live.resumable
	assert !live.peer.is_closed()
	again := task.ensure_session(epoch) or { panic(err) }
	assert again.session == live.session
	assert fixture.harness.get().methods() == ['initialize', 'session/new']
	rlock task.live {
		assert task.live.value != none
		assert task.live.connecting_peer == none
	}
	assert fixture.harness.get().kills() == 0
	task.kill()
	assert fixture.harness.get().kills() == 1
	assert live.peer.is_closed()
}

fn test_opening_guard_kills_and_unregisters_failed_handshake() {
	fixture := session_test_fixture('initialize') or { panic(err) }
	defer { fixture.cleanup() }
	owner := fixture.manager.task(fixture.id.clone()) or { panic(err) }
	task := owner.get()
	mut failed := false
	task.ensure_session(task.common.get().shutdown_epoch()) or {
		failed = true
		assert err.msg().contains('fixture request failed')
	}
	assert failed
	assert fixture.harness.get().kills() == 1
	rlock task.live {
		assert task.live.value == none
		assert task.live.connecting_peer == none
	}
}

fn test_client_epoch_rejects_late_notifications() {
	fixture := session_test_fixture('') or { panic(err) }
	defer { fixture.cleanup() }
	owner := fixture.manager.task(fixture.id.clone()) or { panic(err) }
	task := owner.get()
	task.ensure_session(task.common.get().shutdown_epoch()) or { panic(err) }
	callbacks := fixture.harness.get().callback_copy() or { panic('missing callbacks') }
	callbacks.notification('session/update', json2.Any({
		'sessionId': json2.Any('fixture-session')
		'update':    json2.Any({
			'sessionUpdate': json2.Any('session_info_update')
			'title':         json2.Any('Accepted title')
		})
	}))
	rlock task.state {
		assert task.state.task.title == 'Accepted title'
	}
	task.common.get().advance_shutdown_epoch()
	callbacks.notification('session/update', json2.Any({
		'sessionId': json2.Any('fixture-session')
		'update':    json2.Any({
			'sessionUpdate': json2.Any('session_info_update')
			'title':         json2.Any('Stale title')
		})
	}))
	callbacks.notification(warning_notification, json2.Any({
		'message': json2.Any('stale warning')
	}))
	rlock task.state {
		assert task.state.task.title == 'Accepted title'
	}
	entries := fixture.manager.entries(fixture.id.clone(), none) or { panic(err) }
	assert entries.len == 0
}

fn test_weak_callback_upgrades_release_temporary_strong_owners() {
	fixture := session_test_fixture('') or { panic(err) }
	defer { fixture.cleanup() }
	mut owner := fixture.manager.task(fixture.id.clone()) or { panic(err) }
	defer { owner.drop() }
	task := owner.get()
	epoch := task.common.get().shutdown_epoch()
	mut client_owner := new_client(task, epoch, none) or { panic(err) }
	defer { client_owner.drop() }
	client := client_owner.get()
	weak := task.weak() or { panic('missing weak handle') }
	on_stderr := task_stderr_callback(weak, epoch)
	baseline := owner.strong_count()
	for _ in 0 .. 16 {
		// Missing updates and empty warnings exercise two early return paths
		// without starting background persistence jobs that could alter counts.
		client.on_notification('session/update', json2.Any(map[string]json2.Any{}))
		assert owner.strong_count() == baseline
		client.on_notification(warning_notification, json2.Any({'message': json2.Any('')}))
		assert owner.strong_count() == baseline
		if _ := client.on_request('unsupported', j_null()) {
			assert false
		} else {
			assert err.code() == -32601
		}
		assert owner.strong_count() == baseline
		if _ := client.on_request_raw('elicitation/create', j_null(), []u8{}) {
			assert false
		} else {
			assert err.code() == -32602
		}
		assert owner.strong_count() == baseline
		on_stderr('diagnostic')
		assert owner.strong_count() == baseline
	}
	task.common.get().advance_shutdown_epoch()
	on_stderr('stale diagnostic')
	client.on_notification('session/update', json2.Any({'update': j_null()}))
	assert owner.strong_count() == baseline
	rlock task.control { assert task.control.stderr.len == 16 }
}

fn session_test_ask(owner arc.Arc[Task], epoch u64, results chan json2.Any) {
	task := owner.get()
	params := json2.Any({
		'toolCall': json2.Any({
			'title': json2.Any('Read project')
		})
		'options':  json2.Any([json2.Any({
			'optionId': json2.Any('allow')
			'name':     json2.Any('Allow once')
			'kind':     json2.Any('allow_once')
		})])
	})
	results <- task.ask_permission(&params, epoch)
}

fn test_permission_reply_is_persisted_before_result_returns() {
	fixture := session_test_fixture('') or { panic(err) }
	defer { fixture.cleanup() }
	owner := fixture.manager.task(fixture.id.clone()) or { panic(err) }
	task := owner.get()
	results := chan json2.Any{cap: 1}
	spawn session_test_ask(owner.clone(), task.common.get().shutdown_epoch(), results)
	deadline := time.now().unix_milli() + 2000
	for !task.pending_permissions() && time.now().unix_milli() < deadline {
		time.sleep(time.millisecond)
	}
	assert task.pending_permissions()
	fixture.manager.respond(fixture.id.clone(), 1, 'allow') or { panic(err) }
	mut response := j_null()
	mut completed := false
	select {
		value := <-results {
			response = value
			completed = true
		}
		2 * time.second {
		}
	}
	assert completed
	selected := j_ptr(&response, '/outcome/optionId') or { panic('missing selected permission') }
	assert (j_string(&selected) or { '' }) == 'allow'
	assert !task.pending_permissions()
	path := os.join_path(fixture.root, 'tasks', fixture.id + '.json')
	history := read_body(path) or { panic(err) }
	assert history.conversation.main.entries.len == 1
	entry := history.conversation.main.entries[0].clone()
	assert entry is AgentEntryPermission
	if entry is AgentEntryPermission {
		assert entry.chosen == ?string('Allow once')
	}
	rlock task.state {
		assert task.state.task.status == .running
	}
}

fn test_saved_task_is_loaded_lazily_and_preserves_history() {
	fixture := session_test_fixture('') or { panic(err) }
	defer { fixture.cleanup() }
	owner := fixture.manager.task(fixture.id.clone()) or { panic(err) }
	task := owner.get()
	task.push_entry(AgentEntry(AgentEntryUser{ text: 'Stored user text', images: []AgentImage{} }))
	task.push_entry(AgentEntry(AgentEntryAgent{ text: 'Stored agent text' }))
	task.persist()
	fixture.manager.shutdown()
	paths := fixture.manager.common.get().paths.clone()
	manager := new_manager_with_connector(paths, ExternalPorts{ provider_load: session_test_providers }, missing_connector)
	defer { manager.shutdown() }
	restored_owner := manager.task(fixture.id.clone()) or { panic(err) }
	restored := restored_owner.get()
	rlock restored.state {
		assert !restored.state.history.is_loaded()
	}
	entries := manager.entries(fixture.id.clone(), none) or { panic(err) }
	assert entries.len == 2
	first := entries[0].clone()
	last := entries[1].clone()
	if first is AgentEntryUser {
		assert first.text == 'Stored user text'
	} else {
		assert false
	}
	if last is AgentEntryAgent {
		assert last.text == 'Stored agent text'
	} else {
		assert false
	}
	rlock restored.state {
		assert restored.state.history.is_loaded()
	}
}

fn test_persistence_rejects_invalid_required_fields_and_lossy_integers() {
	for source in ['null', '{}', '{"id":"task","title":null}', '{"id":"task","status":"bogus"}'] {
		value := j_decode(source.clone()) or { panic(err) }
		mut rejected := false
		decode_agent_task(&value) or { rejected = true }
		assert rejected, source
	}
	for source in ['-1', '1.5', '1.0', 'null'] {
		value := j_decode(source.clone()) or { panic(err) }
		mut rejected := false
		decode_u64(&value) or { rejected = true }
		assert rejected, source
	}
	precise := j_decode('18446744073709551615') or { panic(err) }
	assert (decode_u64(&precise) or { panic(err) }) == u64(18446744073709551615)
	overflow := j_decode('4294967296') or { panic(err) }
	mut rejected := false
	decode_u32(&overflow) or { rejected = true }
	assert rejected
}

fn test_upstream_stamp_and_path_sets_keep_their_saved_wire_shapes() {
	value := j_decode('[17,1700000000000000001]') or { panic(err) }
	stamp := decode_stamp(&value) or { panic(err) }
	assert stamp.exists
	assert stamp.len == 17
	assert stamp.modified_ns == u64(1700000000000000001)
	assert stamp.modified_hi == 0
	encoded := encode_stamp(&stamp)
	items := j_array(&encoded)
	assert encoded is []json2.Any
	assert items.len == 2
	assert (j_u64(&items[1]) or { 0 }) == u64(1700000000000000001)
	null_value := j_null()
	absent := decode_stamp(&null_value) or { panic(err) }
	assert !absent.exists
	assert encode_stamp(&absent) is json2.Null
	paths := j_decode('["z.txt","a.txt","z.txt"]') or { panic(err) }
	set := decode_string_set(&paths) or { panic(err) }
	assert set.values.len == 2
	set_encoded := encode_string_set(&set)
	sorted := j_array(&set_encoded)
	assert set_encoded is []json2.Any
	assert (j_string(&sorted[0]) or { '' }) == 'a.txt'
	assert (j_string(&sorted[1]) or { '' }) == 'z.txt'
}

fn test_head_counts_opaque_history_while_body_ignores_task_metadata() {
	fixture := session_test_fixture('') or { panic(err) }
	defer { fixture.cleanup() }
	owner := fixture.manager.task(fixture.id.clone()) or { panic(err) }
	task := owner.get()
	mut snapshot := AgentTask{}
	rlock task.state {
		snapshot = task.state.task.clone()
	}
	task_value := encode_agent_task(&snapshot)
	task_json := json2.encode(task_value)
	path := os.join_path(fixture.root, 'selective.json')
	// Counted deserializes IgnoredAny entries. A huge numeric leaf must not be
	// materialized into f64 just to count the history during startup.
	os.write_file(path.clone(), '{"task":${task_json},"entries":[1e400,{"unused":1e400}],"subagents":1e400,"turns":false}') or { panic(err) }
	head, count := read_head(path.clone()) or { panic(err) }
	assert count == 2
	assert head.task.id == fixture.id
	assert head.entries.len == 0
	entry := AgentEntry(AgentEntryAgent{ text: 'Body only' })
	entry_value := encode_agent_entry(&entry)
	entry_json := json2.encode(entry_value)
	os.write_file(path.clone(), '{"task":1e400,"unrelated":{"huge":1e400},"entries":[${entry_json}]}') or { panic(err) }
	body := read_body(path.clone()) or { panic(err) }
	assert body.conversation.main.entries.len == 1
	os.write_file(path.clone(), '{"task":null,"entries":{}}') or { panic(err) }
	mut rejected := false
	read_body(path) or { rejected = true }
	assert rejected
}
