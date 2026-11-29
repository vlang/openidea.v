module agentmanager

import os
import rand
import sync.arc

fn test_git_worker_scope_and_permit_survive_result_errors() {
	events := chan string{cap: 12}
	ports := ExternalPorts{
		git_scope: fn [events] (git ?string) GitScope {
			chosen := git or { panic('missing configured git') }
			events <- 'enter:' + chosen
			return GitScope{ leave: fn [events] () { events <- 'leave' } }
		}
	}
	manager := new_manager_with_connector(AgentPaths{}, ports, missing_connector)
	manager.set_git_executable_hook(fn () ?string { return '/configured/git' })
	common := manager.common.get()
	for _ in 0 .. 2 {
		mut failed := false
		read_changes[bool](common, fn [events] () !bool {
			events <- 'work'
			return error('fixture failure')
		}) or {
			assert err.msg() == 'fixture failure'
			failed = true
		}
		assert failed
		assert <-events == 'enter:/configured/git'
		assert <-events == 'work'
		assert <-events == 'leave'
		assert common.change_reads.len == 0
	}
	manager.set_git_enabled_hook(fn () bool { return false })
	mut blocked := false
	read_changes[bool](common, fn [events] () !bool {
		events <- 'unexpected'
		return true
	}) or {
		assert err.msg() == 'Git integration is disabled'
		blocked = true
	}
	assert blocked
	assert events.len == 0
	assert common.change_reads.len == 0
}

fn test_atomic_write_counts_success_and_uses_filename_extension() {
	root := os.join_path(os.vtmp_dir(), 'agent.write-' + rand.uuid_v4())
	defer { os.rmdir_all(root) or {} }
	path := os.join_path(root, 'state')
	write_file(path.clone(), 'one'.bytes()) or { panic(err) }
	write_file(path.clone(), 'two'.bytes()) or { panic(err) }
	assert os.read_file(path) or { panic(err) } == 'two'
	assert file_write_count(path.clone()) == 2
	assert !os.exists(path + '.json.tmp')
	hidden := os.join_path(root, '.state')
	write_file(hidden.clone(), 'hidden'.bytes()) or { panic(err) }
	assert os.read_file(hidden) or { panic(err) } == 'hidden'
	assert file_write_count(hidden.clone()) == 1
	assert !os.exists(hidden + '.json.tmp')
}

fn test_pending_model_replaces_only_its_settings_and_keeps_service_tier() {
	pending := PendingModel{
		model:                 AgentConfigChoice{ id: 'model', value: 'next' }
		options:               [AgentConfigOption{ id: 'effort' }]
		choices:               [AgentConfigChoice{ id: 'effort', value: 'high' }]
		retained_service_tier: AgentConfigChoice{ id: 'service_tier', value: 'priority' }
	}
	mut wanted := [AgentConfigChoice{ id: 'model', value: 'old' },
		AgentConfigChoice{ id: 'effort', value: 'low' },
		AgentConfigChoice{ id: 'approval', value: 'ask' },
		AgentConfigChoice{ id: 'obsolete', value: 'x' }]
	confirmed := [AgentConfigOption{ id: 'obsolete', category: 'model_config' }]
	pending.apply(mut wanted, &confirmed)
	assert wanted == [AgentConfigChoice{ id: 'approval', value: 'ask' },
		AgentConfigChoice{ id: 'model', value: 'next' },
		AgentConfigChoice{ id: 'effort', value: 'high' },
		AgentConfigChoice{ id: 'service_tier', value: 'priority' }]
}

fn test_status_transition_retains_interruption_only_where_source_does() {
	mut state := TaskState{ before: arc.new(Snapshot{}), task: AgentTask{ interrupted: AgentInterrupted{ reason: .unexpected_exit }, unread: true, retry: AgentRetry{ attempt: 1 } } }
	state.change_status(.ready, none)
	assert state.task.interrupted != none
	assert state.task.unread
	assert state.task.retry == none
	state.change_status(.running, none)
	assert state.task.interrupted == none
	assert !state.task.unread
	assert state.task.status == .running
}

fn test_session_farm_paths_preserve_imported_layout_and_skill_sanitization() {
	assert session_skills_farm('/store', '../a-b_C9') == '/store/session-skills/a-bC9'
	assert session_memory_farm('/store', 'a-b') == '/store/session-memory/a-b'
}

fn test_catalog_weak_callback_releases_each_temporary_strong_owner() {
	callbacks := chan AgentSink{cap: 1}
	ports := ExternalPorts{ catalog_subscribe: fn [callbacks] (sink AgentSink) { callbacks <- sink } }
	manager := new_manager_with_connector(AgentPaths{}, ports, missing_connector)
	callback := <-callbacks
	count := manager.common.strong_count()
	for _ in 0 .. 3 {
		callback(AgentEventProviders{})
		assert manager.common.strong_count() == count
	}
}

fn test_idle_weak_callback_releases_owner_on_early_exit() {
	manager := new_manager_with_connector(AgentPaths{}, ExternalPorts{}, missing_connector)
	mut saved := TaskFile{ task: AgentTask{ id: 'idle-owner' }, ephemeral: true }
	owner := task_restore(mut saved, manager.common.clone())
	task := owner.get()
	lock task.state {
		task.state.busy = true
	}
	count := owner.strong_count()
	weak := owner.downgrade()
	release_idle_after(weak, task.counter(.turns), task.counter(.idle_epoch), task.common.get().shutdown_epoch(), 0)
	assert owner.strong_count() == count
}
