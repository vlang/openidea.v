module agentmanager

import sync.arc

fn vcs_fixture(ports ExternalPorts, model AgentTask, before Snapshot, touched ?StringSet, turns []?TurnStart) AgentManager {
	manager := new_manager_with_connector(AgentPaths{ project_root: '/project' }, ports, missing_connector)
	mut file := TaskFile{ task: model, before: before.files.clone(), touched: touched, turns: turns, ephemeral: true }
	owner := task_restore(mut file, manager.common.clone())
	manager.insert_task(owner)
	return manager
}

fn vcs_task_model(isolation Isolation) AgentTask {
	return AgentTask{ id: 'vcs-test', cwd: '/project/work', project_root: '/project', base_commit: 'base', isolation: isolation }
}

fn test_grouped_changes_preserves_rename_attribution_and_commits() {
	ports := ExternalPorts{
		grouped_changes: fn (_ &TaskBase, _ &Snapshot) !AgentChanges {
			return AgentChanges{
				uncommitted: [AgentChange{ rel_path: 'new', old_path: 'old' },
					AgentChange{ rel_path: 'unrelated' }]
				commits:     [AgentCommit{ id: 'commit' }]
			}
		}
	}
	manager := vcs_fixture(ports, vcs_task_model(.local), Snapshot{}, StringSet{
		values: {
			'old': true
		}
	}, [])
	result := manager.grouped_changes('vcs-test') or { panic(err) }
	assert result.uncommitted.len == 1
	assert result.uncommitted[0].rel_path == 'new'
	assert result.commits[0].id == 'commit'
	// Reading the same task again must keep the snapshots and Arc state intact.
	again := manager.grouped_changes('vcs-test') or { panic(err) }
	assert again.uncommitted.len == 1
}

fn test_rollback_restores_new_rename_path_before_old_and_updates_last_turn() {
	order := chan string{cap: 4}
	ports := ExternalPorts{
		changes:        fn (_ &TaskBase, _ &Snapshot, _ ?StringSet) ![]AgentChange {
			return [AgentChange{ path: '/project/new', rel_path: 'new', old_path: 'old' }]
		}
		revision:       fn (_ &TaskBase, _ bool) !OptionalValue[string] {
			return OptionalValue[string]{ value: 'base' }
		}
		rename_sources: fn (_ string, _ string) !map[string]AgentChange {
			return {
				'new': AgentChange{ path: '/project/old', rel_path: 'old' }
			}
		}
		restore_file:   fn [order] (_ string, _ ?string, change &AgentChange, _ &Snapshot, _ ?string) ! {
			order <- change.rel_path.clone()
		}
		stamp:          fn (_ string) Stamp { return Stamp{ exists: true, len: 7 } }
	}
	model := vcs_task_model(.local)
	before := Snapshot{
		files: {
			'old': Stamp{ exists: true, len: 2 }
		}
	}
	turn := TurnStart{
		changed: StringSet{
			values: {
				'new':  true
				'old':  true
				'kept': true
			}
		}
	}
	manager := vcs_fixture(ports, model, before, none, [?TurnStart(turn)])
	manager.rollback_changes('vcs-test', none, .since_start) or { panic(err) }
	assert <-order == 'new'
	assert <-order == 'old'
	owner := manager.task('vcs-test') or { panic(err) }
	task := owner.get()
	mut changed := StringSet{}
	rlock task.state {
		assert task.state.before.get().files['old'].len == 7
		changed = vcs_test_last_changed(&task.state.history.value)
	}
	assert changed.values.len == 1
	assert 'kept' in changed.values
}

fn vcs_test_last_changed(history &History) StringSet {
	mut last := vcs_history_turn(history, 0) or { panic('missing turn') }
	defer { last.drop() }
	changed := last.get().changed or { panic('missing changed paths') }
	return changed.clone()
}

fn test_accept_preserves_user_edits_filters_selection_and_rejects_busy_tasks() {
	accepted := chan string{cap: 4}
	ports := ExternalPorts{
		changes: fn (_ &TaskBase, _ &Snapshot, _ ?StringSet) ![]AgentChange {
			return [AgentChange{ path: 'user', rel_path: 'user' },
				AgentChange{ path: 'agent', rel_path: 'agent' },
				AgentChange{ path: 'skip', rel_path: 'skip' }]
		}
		stamp:   fn (_ string) Stamp { return Stamp{ exists: true, len: 3 } }
		accept:  fn [accepted] (_ string, _ string, _ string, changes []AgentChange) !AgentAcceptOutcome {
			mut paths := []string{}
			for change in changes {
				accepted <- change.rel_path.clone()
				paths << change.rel_path.clone()
			}
			return AgentAcceptOutcome{ accepted: paths }
		}
	}
	manager := vcs_fixture(ports, vcs_task_model(.worktree), Snapshot{
		files: {
			'user': Stamp{ exists: true, len: 3 }
		}
	}, none, [])
	result := manager.accept_changes('vcs-test', ?[]string(['user', 'agent'])) or { panic(err) }
	assert result.accepted == ['agent']
	assert <-accepted == 'agent'
	owner := manager.task('vcs-test') or { panic(err) }
	task := owner.get()
	lock task.state {
		task.state.busy = true
	}
	if _ := manager.accept_changes('vcs-test', none) {
		assert false, 'busy task accepted changes'
	}
}

fn test_rewind_limits_restores_to_dropped_turns_and_replaces_snapshot_arc() {
	planned := chan string{cap: 4}
	ports := ExternalPorts{
		changed_in_turn: fn (_ string, _ &TurnStart) !(StringSet, StringSet) {
			return StringSet{}, StringSet{
				values: {
					'dropped': true
					'older':   true
					'other':   true
				}
			}
		}
		rewind:          fn [planned] (_ string, _ &TurnStart, _ string, changed &StringSet) ![]PutBack {
			mut keys := changed.values.keys()
			keys.sort()
			for path in keys { planned <- path.clone() }
			return [PutBack{ rel: 'dropped' }]
		}
	}
	turns := [
		?TurnStart(TurnStart{
			changed: StringSet{
				values: {
					'older': true
				}
			}
		})
		?TurnStart(TurnStart{
			changed: StringSet{
				values: {
					'dropped': true
				}
			}
		}),
	]
	manager := vcs_fixture(ports, vcs_task_model(.local), Snapshot{
		files: {
			'user': Stamp{ len: 1 }
		}
	}, StringSet{
		values: {
			'older':   true
			'dropped': true
		}
	}, turns)
	owner := manager.task('vcs-test') or { panic(err) }
	task := owner.get()
	result := manager.plan_rewind(task, 1, 2) or { panic(err) }
	assert result.len == 1
	assert planned.len == 1
	assert <-planned == 'dropped'
	mut previous := arc.new(Snapshot{})
	lock task.state {
		previous = task.state.before.clone()
		finish_rewind(mut task.state, 1, [Restamp{ path: 'user', stamp: Stamp{ len: 9 } }])
		assert task.state.history.value.turns.len == 1
		assert task.state.before.get().files['user'].len == 9
	}
	assert previous.get().files['user'].len == 1
}
