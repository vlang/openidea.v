module agentmanager

import os
import time
import rand
import sync.arc
import x.json2

fn (task &Task) skill_states() []AgentSkillState {
	common := task.common.get()
	mut hook := ?SkillsPolicyFn(none)
	rlock common.state {
		hook = common.state.skills_policy_hook
	}
	policy := if f := hook { f() } else { SkillsPolicy{} }
	mut overrides := map[string]AgentSkillMode{}
	mut roots := []string{}
	rlock task.state {
		overrides = task.state.task.skill_overrides.clone()
		if root := task.state.task.project_root { roots << root.clone() }
	}
	roots << policy.workspace_roots.clone()
	roots << common.paths.project_root.clone()
	owner := task.common.clone()
	return blocking[[]AgentSkillState](fn [owner, roots, policy, overrides] () ![]AgentSkillState {
		return owner.get().ports.resolve_skills(roots.clone(), owner.get().paths.home_dir, policy.clone(), overrides.clone())
	}) or { []AgentSkillState{} }
}

fn (task &Task) stage_skills(provider string, cwd string) ?SkillsDelivery {
	common := task.common.get()
	states := task.skill_states()
	farm := session_skills_farm(common.paths.store_dir.clone(), task.id.clone())
	owner := task.common.clone()
	return blocking[SkillsDelivery](fn [owner, farm, provider, states, cwd] () !SkillsDelivery {
		return owner.get().ports.stage_skills(farm.clone(), provider.clone(), states.clone(), cwd.clone(), owner.get().paths.home_dir)
	}) or {
		eprintln('agent task ${task.id}: staging its skills failed: ${err}')
		return none
	}
}

fn (task &Task) stage_memory(provider string, cwd string) ?MemoryDelivery {
	common := task.common.get()
	mut hook := ?MemoryPolicyFn(none)
	rlock common.state {
		hook = common.state.memory_policy_hook
	}
	mut policy := if f := hook { f() } else { MemoryPolicy{} }
	mut overrides := ?AgentMemoryOverrides(none)
	mut roots := []string{}
	rlock task.state {
		if m := task.state.task.memory_overrides { overrides = m.clone() }
		if root := task.state.task.project_root { roots << root.clone() }
	}
	roots << policy.workspace_roots.clone()
	roots << common.paths.project_root.clone()
	policy.workspace_roots = roots
	farm := session_memory_farm(common.paths.store_dir.clone(), task.id.clone())
	owner := task.common.clone()
	return blocking[MemoryDelivery](fn [owner, farm, provider, policy, overrides, cwd] () !MemoryDelivery {
		return owner.get().ports.stage_memory(farm.clone(), provider.clone(), policy.clone(), overrides, cwd.clone(), owner.get().paths.home_dir)
	}) or {
		eprintln('agent task ${task.id}: staging its memory failed: ${err}')
		return none
	}
}

// Option<Arc<_>> must clone the Arc, not copy an owning optional field header.
// The borrowed containing record keeps the stored snapshot live across reads.
fn (state &TaskState) touched_owner() ?arc.Arc[StringSet] {
 if touched:=state.touched{return touched.clone()}
 return none
}

fn (task &Task) attribution() (arc.Arc[Snapshot], ?arc.Arc[StringSet]) {
	rlock task.state {
		return task.state.before.clone(), task.state.touched_owner()
	}
}

fn (task &Task) turn_dir() string {
	return os.join_path(task.common.get().paths.store_dir, '${task.id}.turn')
}

fn (task &Task) last_turn() (string, ?arc.Arc[TurnStart], string) {
	lock task.state {
		task.state.history.ensure()
		mut last := ?arc.Arc[TurnStart](none)
		if task.state.history.value.turns.len > 0 {
			if value := task.state.history.value.turns.last() { last = value.clone() }
		}
		return task.state.task.cwd.clone(), last, task.turn_dir()
	}
}

fn (task &Task) checkout_before_turn(epoch u64) {
	common := task.common.get()
	mut cwd := ''
	mut index := 0
	mut earlier := []?arc.Arc[TurnStart]{}
	lock task.state {
		task.state.history.ensure()
		cwd = task.state.task.cwd.clone()
		count := turn_starts(&task.state.history.value.conversation.main.entries).len
		index = if count > 0 { count - 1 } else { 0 }
		for i, t in task.state.history.value.turns {
			if i >= index { break }
			if start := t { earlier << start.clone() } else { earlier << none }
		}
	}
	mut turn := ?arc.Arc[TurnStart](none)
	owner := task.common.clone()
	dir := task.turn_dir()
	kept := earlier.clone()
	for {
		start := vcs[TurnStart](common, fn [owner, cwd, dir, kept] () !TurnStart {
			start := owner.get().ports.start_turn(cwd.clone(), dir.clone()) or { return err }
			mut retain := []TurnStart{}
			for t in kept { if entry := t { retain << entry.get().clone() } }
			retain << start.clone()
			owner.get().ports.prune_turns(dir.clone(), retain)
			return start
		}) or {
			eprintln('recording the checkout as agent task ${task.id} starts: ${err}')
			break
		}
		turn = arc.new(start)
		break
	}
	lock task.state {
		if common.shut_down_since(epoch) { return }
		task.state.history.value.turns = earlier
		for task.state.history.value.turns.len < index { task.state.history.value.turns << none }
		task.state.history.value.turns << turn
	}
	task.persist_soon_for_epoch(epoch)
}

struct RecordedTurnChanges {
	local StringSet
	all   StringSet
}

fn (task &Task) record_turn_changes(epoch u64) {
	common := task.common.get()
	cwd, last, _ := task.last_turn()
	turn := last or { return }
	owner := task.common.clone()
	start := turn.clone()
	changed := vcs[RecordedTurnChanges](common, fn [owner, cwd, start] () !RecordedTurnChanges {
		local, all := owner.get().ports.changed_in_turn(cwd.clone(), start.get()) or { return err }
		return RecordedTurnChanges{ local: local, all: all }
	}) or { return }
	in_worktree := changed.local
	all := changed.all
	lock task.state {
		if common.shut_down_since(epoch) { return }
		if in_worktree.values.len > 0 {
			if touched := task.state.touched {
				mut next := touched.get().clone()
				for key, _ in in_worktree.values { next.values[key.clone()] = true }
				task.state.touched = arc.new(next)
			}
		}
		if task.state.history.value.turns.len > 0 {
			mut copy := turn.get().clone()
			copy.changed = all
			task.state.history.value.turns[task.state.history.value.turns.len - 1] = arc.new(copy)
		}
	}
	task.persist_soon_for_epoch(epoch)
}

fn (task &Task) base() TaskBase {
	rlock task.state {
		return TaskBase{
			cwd:       task.state.task.cwd.clone()
			isolation: task.state.task.isolation
			start:     if task.state.task.isolation == .worktree {
				?string(task.state.task.base_commit or { 'HEAD' })
			} else {
				task.state.task.base_commit
			}
		}
	}
}

fn (task &Task) emit_task() {
	mut snapshot := AgentTask{}
	rlock task.state {
		snapshot = task.state.snapshot()
	}
	task.common.get().emit(AgentEventTask{ task: snapshot })
}

fn (task &Task) take_queued(id string, for_send bool) !(AgentQueued, bool, u64) {
	mut out := AgentQueued{}
	mut busy := false
	mut found := false
	epoch := task.common.get().shutdown_epoch()
	lock task.state {
		for i, item in task.state.task.queue {
			if item.id == id {
				out = item.clone()
				task.state.task.queue.delete(i)
				busy = task.state.busy
				task.state.busy = busy || for_send
				found = true
				break
			}
		}
	}
	if !found {
		task.emit_task()
		return error('Message is no longer queued')
	}
	task.persist()
	task.emit_task()
	return out, busy, epoch
}

fn (task &Task) set_retry(retry ?AgentRetry) {
	lock task.state {
		if task.state.task.retry == retry { return }
		task.state.task.retry = retry
	}
	task.emit_task()
}

fn (task &Task) set_background_tasks(tasks []json2.Any) bool {
	mut emptied := false
	mut changed := false
	lock task.state {
		if task.state.background_tasks == tasks { return false }
		emptied = task.state.background_tasks.len > 0 && tasks.len == 0
		background := shown_background(tasks.clone(), task.state.task.background.clone())
		changed = background != task.state.task.background
		task.state.task.background = background
		task.state.background_tasks = tasks
	}
	if emptied { task.increment(.idle_epoch) }
	if changed { task.emit_task() }
	return emptied
}

fn (task &Task) clear_shown_background() {
	mut cleared := false
	lock task.state {
		cleared = task.state.task.background.len > 0
		task.state.task.background.clear()
	}
	if cleared { task.emit_task() }
}

fn (task &Task) set_status(status AgentStatus, message ?string) {
	lock task.state {
		task.state.change_status(status, message)
	}
	task.persist()
	task.emit_task()
}

fn (task &Task) finish_status_for_epoch(status AgentStatus, message ?string, mark_unread bool, epoch u64) bool {
	lock task.file {
		if task.common.get().shut_down_since(epoch) { return false }
		task.finish_change_status(status, message, mark_unread)
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
	task.emit_task()
	return true
}

fn (task &Task) finish_change_status(status AgentStatus, message ?string, mark_unread bool) {
	lock task.state {
		task.state.change_status(status, message)
		if mark_unread { task.state.task.unread = true }
	}
}

fn (task &Task) resume_running(epoch u64) {
	lock task.state {
		if task.common.get().shut_down_since(epoch) { return }
		task.state.change_status(.running, none)
	}
	task.persist_soon_for_epoch(epoch)
	task.emit_task()
}

fn (task &Task) emit_attention(reason AgentAttentionReason) {
	common := task.common.get()
	mut n := u64(0)
	lock common.state {
		n = common.state.attention_seq
		common.state.attention_seq++
	}
	tag := match reason {
		.finished { 'finished' }
		.input { 'input' }
		.failed { 'failed' }
	}
	common.emit(AgentEventAttention{ task: task.id.clone(), event_id: '${task.id}:${tag}:${n}', reason: reason })
}

fn (task &Task) emit_attention_if_input_pending(epoch u64) {
	pending := task.pending_permissions()
	mut waiting := false
	mut marked := false
	lock task.state {
		waiting = pending && task.state.task.status == .needs_input
		if waiting && !task.state.task.unread {
			task.state.task.unread = true
			marked = true
		}
	}
	if marked {
		task.persist_soon_for_epoch(epoch)
		task.emit_task()
	}
	if waiting { task.emit_attention(.input) }
}

fn (task &Task) persist() {
	task.increment(.saves_asked)
	task.save()
}

fn (task &Task) persist_for_epoch(epoch u64) {
	lock task.file {
		if task.common.get().shut_down_since(epoch) { return }
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
}

fn (task &Task) persist_soon() { task.persist_soon_for_epoch(task.common.get().shutdown_epoch()) }

fn (task &Task) persist_soon_for_epoch(epoch u64) {
	if task.common.get().shut_down_since(epoch) { return }
	task.increment(.saves_asked)
	if !task.swap_flag(.save_scheduled, true) {
		owner := task.owner() or { return }
		spawn delayed_save(owner, epoch)
	}
}

fn delayed_save(owner arc.Arc[Task], epoch u64) {
	time.sleep(save_delay_ms * time.millisecond)
	task := owner.get()
	if task.common.get().shut_down_since(epoch) { return }
	task.set_flag(.save_scheduled, false)
	task.save_for_epoch(epoch)
}

fn (task &Task) save() {
	lock task.file {
		task.save_locked(mut task.file)
	}
}

fn (task &Task) save_for_epoch(epoch u64) {
	lock task.file {
		if task.common.get().shut_down_since(epoch) { return }
		task.save_locked(mut task.file)
	}
}

fn (task &Task) save_locked(mut file SavedFile) {
	asked := task.counter(.saves_asked)
	if file.deleted || file.saved >= asked { return }
	mut copy := TaskFile{}
	lock task.state {
		if task.state.ephemeral { return }
		task.state.history.ensure()
		if task.state.history.value.unreadable {
			eprintln('not saving agent task ${task.id}: its conversation could not be read')
			return
		}
		mut turns := []?TurnStart{}
		for turn in task.state.history.value.turns {
			if start := turn { turns << start.get().clone() } else { turns << none }
		}
		mut touched := ?StringSet(none)
		if set := task.state.touched { touched = set.get().clone() }
		copy = TaskFile{ task: task.state.task.clone(), session_id: task.state.session_id, entries: task.state.history.value.conversation.main.entries.clone(), wanted: task.state.wanted.clone(), pending_switch: task.state.pending_model, before: task.state.before.get().files.clone(), saved: task.state.saved, touched: touched, turns: turns, subagents: task.state.history.value.conversation.saved_subagents(), pending_rollback: task.state.pending_rollback, title_renamed: task.state.title_renamed, ephemeral: task.state.ephemeral, pending_native_fork: task.state.pending_native_fork }
	}
	bytes := task_file_json_text(&copy).bytes()
	path := os.join_path(task.common.get().paths.store_dir, '${task.id}.json')
	write_file(path, bytes) or {
		eprintln('saving agent task ${task.id}: ${err}')
		return
	}
	file.saved = asked
	file.writes++
}

fn (task &Task) finish_shutdown(was_live bool, reason AgentShutdownReason) {
	lock task.file {
		once := task.swap_flag(.auto_resume_on_close, false)
		settled := task.settle_for_shutdown(was_live, reason, once)
		if settled {
			task.set_flag(.cancel_pending, false)
			task.set_flag(.explicit_stop, false)
			task.set_flag(.send_now, false)
			task.increment(.saves_asked)
		}
		task.save_locked(mut task.file)
		task.set_flag(.save_scheduled, false)
	}
}

fn (task &Task) settle_for_shutdown(was_live bool, reason AgentShutdownReason, once bool) bool {
	lock task.state {
		archived := task.state.task.status == .archived
		in_flight := !archived && (task.state.busy || task.state.task.status in [
			.running,
			.needs_input,
			.starting,
		])
		if !(was_live || task.state.busy || in_flight) { return false }
		waiting := task.state.task.status == .needs_input
		task.state.busy = false
		if prompt := task.state.pending_prompt {
			if !archived {
				task.state.history.ensure()
				task.state.history.value.conversation.main.push(user_entry(&prompt, false, none))
			}
			task.state.pending_prompt = none
		}
		if in_flight {
			fingerprint := config_approval_fingerprint(&task.state.task.config)
			task.state.task.status = .ready
			task.state.task.error = none
			task.state.task.unread = true
			task.state.task.interrupted = AgentInterrupted{ reason: reason.interruption(), at_ms: now_ms(), was_waiting_for_input: waiting, approval_mode: fingerprint, auto_resume_once: once && !waiting }
		}
		task.state.task.retry = none
		task.state.task.background.clear()
		task.state.background_tasks.clear()
		if task.state.history.is_loaded() { task.state.history.value.conversation.settle(now_ms()) }
		return true
	}
}

fn (task &Task) mark_dirty(indices []DirtyIndex) {
	lock task.streaming {
		for index in indices {
			if !task.streaming.dirty.any(it.session == index.session && it.index == index.index) {
				task.streaming.dirty << index.clone()
			}
		}
	}
	if !task.swap_flag(.flush_scheduled, true) {
		owner := task.owner() or { return }
		spawn delayed_flush(owner)
	}
}

fn delayed_flush(owner arc.Arc[Task]) {
	time.sleep(flush_delay_ms * time.millisecond)
	task := owner.get()
	task.set_flag(.flush_scheduled, false)
	task.flush()
}

fn (task &Task) flush() {
	mut indices := []DirtyIndex{}
	lock task.streaming {
		indices = task.streaming.dirty.clone()
		task.streaming.dirty.clear()
	}
	indices.sort_with_compare(compare_dirty)
	entries := task.entries_for_flush(indices)
	mut events := []AgentEvent{}
	lock task.streaming {
		for item in entries {
			if event := entry_event(task.id.clone(), mut task.streaming.streamed, item.session, item.index, &item.entry) {
				events << event.clone()
			}
		}
	}
	for event in events { task.common.get().emit(event) }
}

struct FlushEntry {
	session ?string
	index   int
	entry   AgentEntry
}

fn compare_dirty(a &DirtyIndex, b &DirtyIndex) int {
	ka := if id := a.session { '1' + id } else { '0' }
	kb := if id := b.session { '1' + id } else { '0' }
	if ka < kb { return -1 }
	if ka > kb { return 1 }
	return if a.index < b.index {
		-1
	} else if a.index > b.index {
		1
	} else {
		0
	}
}

fn (task &Task) entries_for_flush(indices []DirtyIndex) []FlushEntry {
	mut out := []FlushEntry{}
	lock task.state {
		task.state.history.ensure()
		for item in indices {
			entry := task.state.history.value.conversation.entry(item.session, item.index) or { continue }
			out << FlushEntry{ session: item.session, index: item.index, entry: entry }
		}
	}
	return out
}

fn (task &Task) apply_local(update &json2.Any) {
	mut changed := []DirtyIndex{}
	lock task.state {
		task.state.history.ensure()
		changed = task.state.history.value.conversation.apply(none, update, now_ms())
	}
	task.mark_dirty(changed)
}

fn (task &Task) shell(command string, cwd string, cancel &CancellationToken) {
	call := 'shell-' + rand.uuid_v4().replace('-', '')
	first := json2.Any({
		'sessionUpdate': json2.Any('tool_call')
		'toolCallId':    json2.Any(call.clone())
		'title':         json2.Any('! ${command}')
		'kind':          json2.Any('execute')
		'status':        json2.Any('in_progress')
	})
	task.apply_local(&first)
	ran := task.common.get().ports.shell_run(command.clone(), cwd, cancel)
	status := if ran.code == ?int(0) { 'completed' } else { 'failed' }
	update := json2.Any({
		'sessionUpdate': json2.Any('tool_call_update')
		'toolCallId':    json2.Any(call)
		'status':        json2.Any(status)
		'content':       json2.Any([json2.Any({
			'type':    json2.Any('content')
			'content': json2.Any({
				'type': json2.Any('text')
				'text': json2.Any(ran.shown())
			})
		})])
	})
	task.apply_local(&update)
	lock task.state {
		task.state.shell_context << ran.context(command)
	}
	task.persist()
}

fn (task &Task) take_entries() []AgentEntry {
	mut entries := []AgentEntry{}
	lock task.state {
		task.state.history.ensure()
		entries = task.state.history.value.conversation.main.entries.clone()
		task.state.history.value.conversation.truncate(0)
	}
	lock task.streaming {
		task.streaming.streamed.clear()
	}
	task.common.get().emit(AgentEventTruncated{ task: task.id.clone(), length: 0 })
	return entries
}

fn (task &Task) push_entry(entry AgentEntry) int {
	mut index := 0
	lock task.state {
		task.state.history.ensure()
		index = task.state.history.value.conversation.main.push(entry)
	}
	task.mark_dirty([DirtyIndex{ index: index }])
	return index
}

fn user_entry(prompt &AgentPrompt, steered bool, recovery ?InterruptionReason) AgentEntry {
	mut attachments := []string{}
	for path in prompt.files { attachments << file_name(path.clone()) }
	for image in prompt.images { attachments << image.name or { 'image' } }
	return AgentEntryUser{ text: prompt.text.clone(), attachments: attachments, images: prompt.images.clone(), sent_ms: now_ms(), steered: steered, recovery: recovery }
}
