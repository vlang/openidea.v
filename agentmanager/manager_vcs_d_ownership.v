module agentmanager

import os
import sync.arc

pub fn (manager &AgentManager) changes(id string) ![]AgentChange {
	owner := manager.task(id) or { return err }
	at := owner.get().base()
	before, touched := owner.get().attribution()
	common := manager.common.clone()
	return read_changes(manager.common.get(), fn [common, at, before, touched] () ![]AgentChange {
		return common.get().ports.changes(&at, before.get(), vcs_touched(&touched))
	})
}

// The task's uncommitted changes and, for a worktree task, the commits made since it
// started (newest first). Both are read against the same `HEAD`.
pub fn (manager &AgentManager) grouped_changes(id string) !AgentChanges {
	owner := manager.task(id) or { return err }
	at := owner.get().base()
	before, touched := owner.get().attribution()
	common := manager.common.clone()
	return read_changes(manager.common.get(), fn [common, at, before, touched] () !AgentChanges {
		mut grouped := common.get().ports.grouped_changes(&at, before.get()) or { return err }
		grouped.uncommitted = vcs_made_by_task(grouped.uncommitted, vcs_touched(&touched))
		return grouped
	})
}

// The files the task's last turn changed, against the checkout as it started (while a
// turn runs: that turn's so far). None before the task's first turn.
pub fn (manager &AgentManager) turn_changes(id string) ![]AgentChange {
	owner := manager.task(id) or { return err }
	cwd, last, dir := owner.get().last_turn()
	turn := last or { return []AgentChange{} }
	common := manager.common.clone()
	return read_changes(manager.common.get(), fn [common, cwd, turn, dir] () ![]AgentChange {
		changed := vcs_turn_changed(common.get(), cwd.clone(), turn.get()) or { return err }
		return common.get().ports.turn_changes(cwd.clone(), turn.get(), dir.clone(), &changed)
	})
}

// Content of `path` (in the task's directory) as `view` compares it: when the task
// started, in `HEAD`, or when the last turn started.
pub fn (manager &AgentManager) base_text(id string, path string, view AgentChangesView) !OptionalValue[string] {
	owner := manager.task(id) or { return err }
	common := manager.common.clone()
	if view == .last_turn {
		cwd, last, dir := owner.get().last_turn()
		turn := last or { return OptionalValue[string]{} }
		return vcs(manager.common.get(), fn [common, cwd, path, turn, dir] () !OptionalValue[string] {
			return common.get().ports.turn_text(cwd.clone(), path.clone(), turn.get(), dir.clone())
		})
	}
	at := owner.get().base()
	return vcs(manager.common.get(), fn [common, at, path, view] () !OptionalValue[string] {
		result := common.get().ports.revision(&at, view == .group) or { return err }
		revision := result.value or { return OptionalValue[string]{} }
		return common.get().ports.file_at(at.cwd.clone(), path.clone(), revision)
	})
}

// What rolling the task's files back to the start of its turn `turn` writes.
fn (manager &AgentManager) plan_rewind(task &Task, turn int, total_turns int) ![]PutBack {
	mut cwd := ''
	mut first := ?arc.Arc[TurnStart](none)
	mut snapshot := arc.new(Snapshot{})
	mut saved := ?string(none)
	mut touched := ?arc.Arc[StringSet](none)
	mut dropped_changed := ?StringSet(none)
	rlock task.state {
		cwd = task.state.task.cwd.clone()
		if turn >= 0 && turn < task.state.history.value.turns.len {
			if item := vcs_history_turn(&task.state.history.value, turn) { first = item }
		}
		snapshot = task.state.before.clone()
		if name := task.state.saved {
			saved = os.join_path(manager.common.get().paths.store_dir, name)
		}
		if set := task.state.touched { touched = set.clone() }
		count := if turn >= 0 && turn <= task.state.history.value.turns.len {
			task.state.history.value.turns.len - turn
		} else {
			0
		}
		mut complete := count == total_turns - turn
		mut changed := StringSet{}
		if complete && turn >= 0 && turn <= task.state.history.value.turns.len {
			for i, item in task.state.history.value.turns {
				if i < turn { continue }
				start := item or {
					complete = false
					break
				}
				paths := start.get().changed or {
					complete = false
					break
				}
				for path, _ in paths.values { changed.values[path.clone()] = true }
			}
		}
		if complete { dropped_changed = changed }
	}
	common := manager.common.clone()
	start := first or {
		// The task's own start is the first turn's.
		if turn == 0 {
			at := task.base()
			return vcs(manager.common.get(), fn [common, at, snapshot, saved, touched] () ![]PutBack {
				return common.get().ports.plan_restore(&at, snapshot.get(), saved, vcs_touched(&touched))
			})
		}
		return error("the files weren't recorded as this message was sent: roll them back in the Changes view instead")
	}
	dir := task.turn_dir()
	return vcs(manager.common.get(), fn [common, cwd, start, dir, touched, dropped_changed] () ![]PutBack {
		_, all := common.get().ports.changed_in_turn(cwd.clone(), start.get()) or { return err }
		mut changed := all
		// In the project's own checkout, only files the rolled-back turns changed are put back.
		if set := touched {
			scope := dropped_changed or { set.get().clone() }
			for path in changed.values.keys() {
				if path !in scope.values { changed.values.delete(path) }
			}
		}
		return common.get().ports.rewind(cwd.clone(), start.get(), dir.clone(), &changed)
	})
}

// Writes what `plan_rewind` planned on the blocking VCS pool and computes any `before`
// restamps off-lock.
fn (manager &AgentManager) write_rewind(task &Task, planned []PutBack) ![]Restamp {
	if planned.len == 0 { return []Restamp{} }
	mut before := arc.new(Snapshot{})
	mut saved := ?string(none)
	rlock task.state {
		before = task.state.before.clone()
		if name := task.state.saved {
			saved = os.join_path(manager.common.get().paths.store_dir, name)
		}
	}
	common := manager.common.clone()
	return vcs(manager.common.get(), fn [common, planned, before, saved] () ![]Restamp {
		return common.get().ports.put_back(planned, before.get(), saved)
	})
}

// Drops the records of the turns from `turn` on and applies any restamps to `before`.
fn finish_rewind(mut state TaskState, turn int, restamped []Restamp) {
	if turn < state.history.value.turns.len {
		state.history.value.turns.trim(if turn < 0 { 0 } else { turn })
	}
	vcs_restamp(mut state, &restamped)
}

fn (manager &AgentManager) prune_turn_copies(dir string, kept []?arc.Arc[TurnStart]) {
	common := manager.common.clone()
	vcs(manager.common.get(), fn [common, dir, kept] () !bool {
		mut turns := []TurnStart{}
		for item in kept { if turn := item { turns << turn.get().clone() } }
		common.get().ports.prune_turns(dir.clone(), turns)
		return true
	}) or {}
}

// Rollback: puts the task's changed files among `rel_paths` (all with `None`) back as
// `view` compares them: as they were when it started, as they are in `HEAD`, or as they
// were when its last turn started.
pub fn (manager &AgentManager) rollback_changes(id string, rel_paths ?[]string, view AgentChangesView) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	rlock task.state {
		if task.state.busy {
			return error('the agent is working: stop it before rolling back its changes')
		}
	}
	if view == .last_turn { return manager.rollback_turn(task, rel_paths) }
	at := task.base()
	mut before := arc.new(Snapshot{})
	mut saved := ?string(none)
	mut touched := ?arc.Arc[StringSet](none)
	rlock task.state {
		before = task.state.before.clone()
		if name := task.state.saved {
			saved = os.join_path(manager.common.get().paths.store_dir, name)
		}
		if set := task.state.touched { touched = set.clone() }
	}
	common := manager.common.clone()
	result := vcs(manager.common.get(), fn [common, at, before, saved, touched, rel_paths, view] () !VcsRestoreResult {
		mut candidates := []AgentChange{}
		if view == .group {
			grouped := common.get().ports.grouped_changes(&at, before.get()) or { return err }
			candidates = grouped.uncommitted
		} else {
			unrestricted := ?StringSet(none)
			candidates = common.get().ports.changes(&at, before.get(), unrestricted) or { return err }
		}
		revision_result := common.get().ports.revision(&at, view == .group) or { return err }
		revision := revision_result.value
		changes := vcs_made_by_task(candidates, vcs_touched(&touched))
		mut sources := map[string]AgentChange{}
		if rev := revision {
			sources = common.get().ports.rename_sources(at.cwd.clone(), rev.clone()) or { return err }
		}
		mut result := VcsRestoreResult{}
		for change in changes {
			if !vcs_path_selected(&rel_paths, change.rel_path) { continue }
			// A rename goes back to its old path too; the new one is taken away first, so a
			// case-only rename on a case-insensitive disk ends as the old file.
			mut restore := [change.clone()]
			if old := sources[change.rel_path] { restore << old.clone() }
			for item in restore {
				common.get().ports.restore_file(at.cwd.clone(), vcs_string_copy(&revision), &item, before.get(), vcs_string_copy(&saved)) or { return err }
				// Back to the user's own edits: not a change of the task any more.
				if item.rel_path in before.get().files {
					result.restamped << Restamp{ path: item.rel_path.clone(), stamp: common.get().ports.stamp(item.path.clone()) }
				}
				result.restored << item.rel_path.clone()
			}
		}
		return result
	}) or { return err }
	lock task.state {
		vcs_restamp(mut task.state, &result.restamped)
		// Rolled back further than the last turn: what it changed there is gone, not the turn's to list.
		last := task.state.history.value.turns.len - 1
		if last >= 0 {
			if turn := vcs_history_turn(&task.state.history.value, last) {
				if changed := turn.get().changed {
					mut intersects := false
					for rel in result.restored {
						if rel in changed.values {
							intersects = true
							break
						}
					}
					if intersects {
						mut next := turn.get().clone()
						mut retained := StringSet{}
						for rel, _ in changed.values {
							if rel !in result.restored { retained.values[rel.clone()] = true }
						}
						next.changed = retained
						task.state.history.value.turns[last] = arc.new(next)
					}
				}
			}
		}
	}
	task.persist()
}

// Puts the last turn's changed files among `rel_paths` (all with `None`) back as they
// were when it started.
fn (manager &AgentManager) rollback_turn(task &Task, rel_paths ?[]string) ! {
	cwd, last, dir := task.last_turn()
	turn := last or { return }
	mut before := arc.new(Snapshot{})
	mut saved := ?string(none)
	rlock task.state {
		before = task.state.before.clone()
		if name := task.state.saved {
			saved = os.join_path(manager.common.get().paths.store_dir, name)
		}
	}
	common := manager.common.clone()
	restamped := vcs(manager.common.get(), fn [common, cwd, turn, dir, rel_paths, before, saved] () ![]Restamp {
		changed := vcs_turn_changed(common.get(), cwd.clone(), turn.get()) or { return err }
		changes := common.get().ports.turn_changes(cwd.clone(), turn.get(), dir.clone(), &changed) or { return err }
		mut restamped := []Restamp{}
		for change in changes {
			if !vcs_path_selected(&rel_paths, change.rel_path) { continue }
			common.get().ports.restore_turn(cwd.clone(), turn.get(), dir.clone(), &change) or { return err }
			// Back to the user's own edits from before the task: not a change of the task.
			if initial := before.get().files[change.rel_path] {
				if !initial.exists { continue }
				folder := saved or { continue }
				copy := common.get().ports.saved_copy(folder.clone(), change.rel_path.clone()) or { continue }
				now := os.read_bytes(change.path) or { continue }
				if now == copy {
					restamped << Restamp{ path: change.rel_path.clone(), stamp: common.get().ports.stamp(change.path.clone()) }
				}
			}
		}
		return restamped
	}) or { return err }
	if restamped.len > 0 {
		lock task.state {
			vcs_restamp(mut task.state, &restamped)
		}
	}
	task.persist()
}

// Accept: copies the task's changed files among `rel_paths` (all with `None`) from its
// worktree into the local checkout, uncommitted, for the user to review and commit.
// Files the checkout changed itself are left alone and reported. Only worktree tasks
// have anything to accept.
pub fn (manager &AgentManager) accept_changes(id string, rel_paths ?[]string) !AgentAcceptOutcome {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut isolation := Isolation.local
	mut cwd := ''
	mut base := ?string(none)
	mut root := ''
	mut before := Snapshot{}
	rlock task.state {
		if task.state.busy {
			return error('the agent is working: stop it before accepting its changes')
		}
		isolation = task.state.task.isolation
		cwd = task.state.task.cwd.clone()
		if revision := task.state.task.base_commit { base = revision.clone() }
		root = (task.state.task.project_root or { manager.common.get().paths.project_root }).clone()
		before = task.state.before.get().clone()
	}
	if isolation != .worktree {
		return error('the task works in the local checkout: there is nothing to accept')
	}
	revision := base or { return error('the task has no base revision to accept from') }
	common := manager.common.clone()
	return vcs(manager.common.get(), fn [common, cwd, revision, root, before, rel_paths] () !AgentAcceptOutcome {
		at := TaskBase{ cwd: cwd.clone(), isolation: .worktree, start: revision.clone() }
		// The empty snapshot asks the external worktree reader for all changes.
		empty := Snapshot{}
		unrestricted := ?StringSet(none)
		changes := common.get().ports.changes(&at, &empty, unrestricted) or { return err }
		mut wanted := []AgentChange{}
		for change in changes {
			if initial := before.files[change.rel_path] {
				if initial == common.get().ports.stamp(change.path.clone()) { continue }
			}
			if vcs_path_selected(&rel_paths, change.rel_path) { wanted << change.clone() }
		}
		return common.get().ports.accept(root.clone(), cwd.clone(), revision.clone(), wanted)
	})
}

struct VcsRestoreResult {
mut:
	restamped []Restamp
	restored  []string
}

fn vcs_string_copy(value ?&string) ?string {
	if text := value { return text.clone() }
	return none
}

fn vcs_touched(value ?&arc.Arc[StringSet]) ?StringSet {
	if set := value { return set.get().clone() }
	return none
}

fn vcs_path_selected(paths ?&[]string, path string) bool {
	if selected := paths { return path in *selected }
	return true
}

// Small exact worktree dependencies: preserving rename attribution and stamps
// here keeps the selected manager's orchestration testable without a Git backend.
fn vcs_made_by_task(changes []AgentChange, touched ?StringSet) []AgentChange {
	set := touched or { return changes }
	mut out := []AgentChange{}
	for change in changes {
		mut include := change.rel_path in set.values
		if old := change.old_path { include = include || old in set.values }
		if include { out << change.clone() }
	}
	return out
}

fn vcs_turn_changed(common &Shared, cwd string, turn &TurnStart) !StringSet {
	if changed := turn.changed { return changed.clone() }
	_, changed := common.ports.changed_in_turn(cwd, turn) or { return err }
	return changed
}

fn vcs_restamp(mut state TaskState, stamps &[]Restamp) {
	if stamps.len == 0 { return }
	mut before := state.before.get().clone()
	for item in stamps { before.files[item.path.clone()] = item.stamp.clone() }
	state.before = arc.new(before)
}

fn vcs_history_turn(history &History, index int) ?arc.Arc[TurnStart] {
	if index < 0 || index >= history.turns.len { return none }
	if turn := history.turns[index] { return turn.clone() }
	return none
}
