module agentmanager

import rand
import sync.arc
import x.json2

pub fn (manager &AgentManager) fork(id string, turns ?u32) !AgentTask {
	source := manager.task(id) or { return err }
	task := source.get()
	rlock task.state {
		if task.state.busy { return error('wait until the agent is done') }
	}
	common := manager.common.get()
	epoch := common.shutdown_epoch()
	live := task.ensure_session(epoch) or { return err }
	mut total := u32(0)
	mut cwd := ''
	mut provider := ''
	mut overrides := map[string]bool{}
	mut project_root := ?string(none)
	lock task.state {
		task.state.history.ensure()
		total = u32(turn_starts(&task.state.history.value.conversation.main.entries).len)
		cwd = task.state.task.cwd.clone()
		provider = task.state.task.provider.clone()
		overrides = task.state.task.mcp_overrides.clone()
		project_root = task.state.task.project_root
	}
	requested := turns or { total }
	keep := if requested < total { requested } else { total }
	if !live.capabilities.fork || (keep < total && !live.capabilities.rollback) {
		return error("this agent can't copy a conversation from there")
	}
	mcp := common.mcp_servers_for_session(provider, &live.init, &overrides)
	roots := common.additional_directories(&live.init, cwd.clone(), project_root)
	skills := task.stage_skills(stage_key(live.driver), cwd.clone())
	memory := task.stage_memory(live.provider.clone(), cwd.clone())
	canonical := canonical_path(cwd)
	mut params := session_params(canonical, &mcp, &skills, &memory, &roots)
	j_put(mut params, 'sessionId', json2.Any(live.session.clone()))
	reply := live.peer.request('session/fork', params, 0) or { return error(task.describe(rpc_error(err))) }
	session := j_text(&reply, 'sessionId') or { return error('the agent returned no session') }
	mut file := TaskFile{}
	lock task.state {
		mut entries := task.state.history.value.conversation.main.entries.clone()
		starts := turn_starts(&entries)
		if int(keep) < starts.len { entries = entries[..starts[int(keep)]].clone() }
		now := now_ms()
		mut copy := task.state.task.clone()
		copy.id = rand.uuid_v4().replace('-', '')
		copy.status = .ready
		copy.error = none
		copy.created_ms = now
		copy.updated_ms = now
		copy.usage = none
		copy.queue.clear()
		copy.resets_ms = none
		copy.retry = none
		copy.background.clear()
		copy.stats = AgentSessionStats{}
		copy.interrupted = none
		copy.unread = false
		mut touched := ?StringSet(none)
		if set := task.state.touched { touched = set.get().clone() }
		file = TaskFile{ task: copy, session_id: session, entries: entries, wanted: task.state.wanted.clone(), before: task.state.before.get().files.clone(), saved: task.state.saved, touched: touched, subagents: task.state.history.value.conversation.saved_subagents(), pending_rollback: total - keep, title_renamed: task.state.title_renamed, ephemeral: task.state.ephemeral }
	}
	task.release_when_idle()
	owner := task_restore(mut file, manager.common.clone())
	manager.insert_task(owner.clone())
	copy := owner.get()
	copy.persist()
	copy.emit_task()
	rlock copy.state {
		return copy.state.task.clone()
	}
}

fn (task &Task) release_busy() {
	lock task.state {
		task.state.busy = false
	}
}

pub fn (manager &AgentManager) rollback(id string, turns u32, files bool) !OptionalValue[AgentPrompt] {
	owner := manager.task(id.clone()) or { return err }
	task := owner.get()
	mut starts := []int{}
	mut cut := 0
	lock task.state {
		if task.state.busy { return error('wait until the agent is done') }
		task.state.history.ensure()
		starts = turn_starts(&task.state.history.value.conversation.main.entries)
		if int(turns) >= starts.len { return OptionalValue[AgentPrompt]{} }
		cut = starts[int(turns)]
		task.state.busy = true
	}
	// Claim busy across the complete rollback, including awaited file planning.
	// Disarm before an explicit release so a deferred release cannot clear a newer turn.
	mut owns_busy := true
	defer { if owns_busy { task.release_busy() } }
	// Plan every restore before changing either the conversation or its files.
	mut planned := []PutBack{}
	if files { planned = manager.plan_rewind(task, int(turns), starts.len) or { return err } }
	if turns == 0 {
		// Removing the first turn discards the native session. The returned prompt
		// can start a fresh conversation without asking the agent to undo all history.
		task.kill()
		restamped := manager.write_rewind(task, planned) or { return err }
		mut first := ?AgentPrompt(none)
		mut kept := []?arc.Arc[TurnStart]{}
		lock task.state {
			if cut < task.state.history.value.conversation.main.entries.len {
				entry := task.state.history.value.conversation.main.entries[cut].clone()
				if entry is AgentEntryUser { first = AgentPrompt{ text: entry.text.clone() } }
			}
			task.state.session_id = none
			task.state.pending_model = none
			task.state.model_choice++
			task.state.discovering_model = none
			task.state.history.value.conversation = Conversation{}
			task.state.task.usage = none
			task.state.pending_rollback = 0
			task.state.task.updated_ms = now_ms()
			finish_rewind(mut task.state, 0, restamped)
			kept = task.state.history.value.turns.clone()
		}
		owns_busy = false
		task.release_busy()
		lock task.streaming {
			task.streaming.streamed.clear()
		}
		task.persist()
		manager.common.get().emit(AgentEventTruncated{ task: id, length: 0 })
		task.emit_task()
		manager.prune_turn_copies(task.turn_dir(), kept)
		return OptionalValue[AgentPrompt]{ value: first }
	}
	epoch := manager.common.get().shutdown_epoch()
	live := task.ensure_session(epoch) or { return err }
	if !live.capabilities.rollback { return error("this agent can't undo turns") }
	drop_turns := u32(starts.len) - turns
	live.peer.request('_openidea/rollback', json2.Any({
		'sessionId': json2.Any(live.session.clone())
		'turns':     json2.Any(drop_turns)
	}), 0) or { return error(task.describe(rpc_error(err))) }
	restamped := manager.write_rewind(task, planned) or { return err }
	mut first := ?AgentPrompt(none)
	mut kept := []?arc.Arc[TurnStart]{}
	lock task.state {
		if cut < task.state.history.value.conversation.main.entries.len {
			entry := task.state.history.value.conversation.main.entries[cut].clone()
			if entry is AgentEntryUser { first = AgentPrompt{ text: entry.text.clone() } }
		}
		task.state.history.value.conversation.truncate(cut)
		task.state.task.updated_ms = now_ms()
		finish_rewind(mut task.state, int(turns), restamped)
		kept = task.state.history.value.turns.clone()
	}
	owns_busy = false
	task.release_busy()
	lock task.streaming {
		task.streaming.streamed.clear()
	}
	task.persist()
	manager.common.get().emit(AgentEventTruncated{ task: id, length: u32(cut) })
	task.emit_task()
	manager.prune_turn_copies(task.turn_dir(), kept)
	task.release_when_idle()
	return OptionalValue[AgentPrompt]{ value: first }
}
