module agentmanager

import os
import sync.arc
import x.json2

struct ProbeFailure implements IClone {
	message        string
	allow_fallback bool
}

fn (e &ProbeFailure) msg() string { return e.message.clone() }

fn (e &ProbeFailure) code() int { return 0 }

struct ProbeLines {
	value shared ProbeLog
}

struct ProbeLog {
mut:
	lines []string
}

fn (manager &AgentManager) probe_once(spec &ProviderSpec) !json2.Any {
	common := manager.common.get()
	lines := arc.new(ProbeLines{ value: ProbeLog{} })
	capture := lines.clone()
	on_stderr := fn [capture] (line string) {
		data := capture.get()
		lock data.value {
			data.value.lines << line
		}
	}
	peer := common.connector(spec, common.paths.project_root.clone(), ClientCallbacks{}, on_stderr) or {
		detail := err.msg()
		allow := !common.ports.session.missing_binary(err)
		return ProbeFailure{ message: "Couldn't start ${spec.name} (`${spec.command}`): ${detail}", allow_fallback: allow }
	}
	info := client_info()
	params := acp_initialize_params(&info)
	defer { peer.kill() }
	reply := peer.request('initialize', params, probe_timeout_ms) or {
		e := rpc_error(err)
		mut message := e.msg()
		data := lines.get()
		rlock data.value {
			if data.value.lines.len > 0 { message += ': ' + data.value.lines.last() }
		}
		return ProbeFailure{
			message:        if e.kind == .timeout {
				'the agent did not answer'
			} else {
				message
			}
			allow_fallback: !(e.is_server() && acp_auth_required(e.code, e.message.clone()))
		}
	}
	return reply
}

pub fn (manager &AgentManager) probe(provider string, refresh bool) !AgentProbe {
	common := manager.common.get()
	if !refresh {
		rlock common.state {
			if p := common.state.probes[provider] { return p.clone() }
		}
	}
	raw := common.spec(provider.clone()) or { return error('unknown agent ${provider}') }
	can_fallback := raw.driver == .copilot && !common.uses_copilot_acp_fallback(&raw)
	mut active := raw.clone()
	if raw.driver == .copilot && !can_fallback {
		active = common.ports.session.copilot_fallback(&raw)
	}
	mut reply := ?json2.Any(none)
	mut failure := ?string(none)
	for {
		value := manager.probe_once(&active) or {
			mut allow := false
			if err is ProbeFailure { allow = err.allow_fallback }
			if can_fallback && allow {
				common.mark_copilot_acp_fallback(&raw)
				active = common.ports.session.copilot_fallback(&raw)
				v := manager.probe_once(&active) or {
					failure = err.msg()
					break
				}
				reply = v
			} else {
				failure = err.msg()
			}
			break
		}
		reply = value
		break
	}
	mut probe := AgentProbe{
		provider: active.id.clone()
		protocol: if active.driver == .acp {
			'ACP'
		} else {
			'native'
		}
		error:    failure
	}
	if value := reply {
		init := negotiated_from_initialize(&value)
		if info := init.agent_info {
			probe.name = probe_agent_name(&info)
			probe.version = j_text(&info, 'version')
		}
		if active.driver == .acp { probe.protocol = 'ACP v${init.generation}' }
		caps, _ := capabilities_of(&init)
		probe.capabilities = caps
		for method in init.auth_methods {
			raw_name := j_get(&method, 'name') or { j_get(&method, 'id') or { continue } }
			if name := j_string(&raw_name) { probe.auth_methods << name.clone() }
		}
	}
	if probe.error == none {
		lock common.state {
			common.state.probes[active.id.clone()] = probe.clone()
		}
	}
	return probe
}

pub fn (manager &AgentManager) cancel(id string, subagent ?string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	if sub := subagent {
		if live := task.live_copy() {
			live.peer.notify('session/cancel', json2.Any({
				'sessionId': json2.Any(sub.clone())
			})) or {}
		}
	} else {
		task.cancel_explicit()
	}
}

pub fn (manager &AgentManager) resume(id string) ! {
	owner := manager.task(id.clone()) or { return err }
	task := owner.get()
	mut wake := false
	mut prompt := AgentPrompt{}
	mut recovery := ?InterruptionReason(none)
	mut truncated := false
	mut epoch := u64(0)
	lock task.state {
		if task.state.task.status == .archived { return error('the task is archived') }
		if task.state.discovering_model != none { return error('Model settings are still loading') }
		if task.state.busy {
			if retry := task.state.task.retry {
				if retry.deadline_ms != none { wake = true }
			}
			if !wake { return error('the agent is already running') }
		} else {
			interrupted := task.state.task.interrupted or { return error('the task is not interrupted') }
			task.state.task.interrupted = none
			task.state.task.unread = false
			task.state.history.ensure()
			entries := task.state.history.value.conversation.main.entries.clone()
			mut unsent := false
			if task.state.session_id == none && entries.len == 1 {
				first := entries[0].clone()
				if first is AgentEntryUser { unsent = !first.steered }
			}
			prompt = continuation_prompt_for(interrupted.reason)
			recovery = interrupted.reason
			if unsent {
				first := entries[0].clone()
				task.state.history.value.conversation.truncate(0)
				task.state.history.value.turns.clear()
				if first is AgentEntryUser {
					prompt = AgentPrompt{ text: first.text.clone(), images: first.images.clone() }
					recovery = none
					truncated = true
				}
			}
			epoch = manager.common.get().shutdown_epoch()
			task.state.busy = true
		}
	}
	if wake {
		task.set_flag(.force_resume_now, true)
		task.wake_network()
	} else {
		if truncated {
			lock task.streaming {
				task.streaming.streamed.clear()
			}
			manager.common.get().emit(AgentEventTruncated{ task: id, length: 0 })
		}
		spawn spawn_task_run(owner, prompt, recovery, epoch)
	}
}

struct RecoveryOrder {
	id string
	at f64
}

pub fn (manager &AgentManager) resume_all_interrupted() ![]string {
	mut candidates := []RecoveryOrder{}
	for owner in manager.handles() {
		task := owner.get()
		rlock task.state {
			if task.state.task.status == .archived || task.state.busy { continue }
			if interrupted := task.state.task.interrupted {
				candidates << RecoveryOrder{ id: task.id.clone(), at: interrupted.at_ms }
			}
		}
	}
	candidates.sort(a.at > b.at)
	mut resumed := []string{}
	for c in candidates {
		manager.resume(c.id.clone()) or { continue }
		resumed << c.id.clone()
	}
	return resumed
}

pub fn (manager &AgentManager) dismiss_interrupted(id string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut changed := false
	lock task.state {
		changed = task.state.task.interrupted != none || task.state.task.unread
		task.state.task.interrupted = none
		task.state.task.unread = false
	}
	if changed {
		task.persist()
		task.emit_task()
	}
}

pub fn (manager &AgentManager) mark_read(id string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut changed := false
	lock task.state {
		changed = task.state.task.unread
		task.state.task.unread = false
	}
	if changed {
		task.persist()
		task.emit_task()
	}
}

pub fn (manager &AgentManager) set_recovery_window(id string, minutes ?u32) ! {
	if n := minutes {
		if n > 7 * 24 * 60 { return error('recovery window exceeds maximum') }
	}
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut changed := false
	lock task.state {
		changed = task.state.task.recovery_window_mins != minutes
		task.state.task.recovery_window_mins = minutes
	}
	if changed {
		task.persist()
		task.emit_task()
		task.wake_network()
	}
}

pub fn (manager &AgentManager) set_auto_resume_once(ids []string, enabled bool) {
	for id in ids {
		owner := manager.task(id.clone()) or { continue }
		task := owner.get()
		task.set_flag(.auto_resume_on_close, enabled)
		mut changed := false
		lock task.state {
			if mut interrupted := task.state.task.interrupted {
				if interrupted.auto_resume_once != enabled {
					interrupted.auto_resume_once = enabled && !interrupted.was_waiting_for_input
					changed = true
				}
			}
		}
		if changed {
			task.persist()
			task.emit_task()
		}
	}
}

pub fn (manager &AgentManager) poke_network() {
	for owner in manager.handles() { owner.get().wake_network() }
}

struct ReconcileCandidate {
	handle        arc.Arc[Task]
	intr          AgentInterrupted
	isolation     Isolation
	cwd           string
	override_mins ?u32
	safe_session  bool
	current_fp    ?string
}

pub fn (manager &AgentManager) reconcile_interrupted() AgentRecoveryReport {
	common := manager.common.get()
	mut first := false
	lock common.state {
		first = !common.state.reconciled
		common.state.reconciled = true
	}
	default_window, policy := common.recovery_settings()
	now := now_ms()
	mut active := map[string]bool{}
	mut counts := map[string]int{}
	mut candidates := []ReconcileCandidate{}
	for owner in manager.handles() {
		task := owner.get()
		rlock task.state {
			if task.state.task.status == .archived { continue }
			cwd := canonical_path(task.state.task.cwd.clone())
			if task.state.busy || task.state.task.status in [.starting, .running, .needs_input] {
				if task.state.task.isolation == .local { active[cwd] = true }
				continue
			}
			if interrupted := task.state.task.interrupted {
				if task.state.task.isolation == .local {
					counts[cwd.clone()] = (counts[cwd] or { 0 }) + 1
				}
				candidates << ReconcileCandidate{ handle: owner.clone(), intr: interrupted.clone(), isolation: task.state.task.isolation, cwd: cwd, override_mins: task.state.task.recovery_window_mins, safe_session: !task.state.ephemeral, current_fp: config_approval_fingerprint(&task.state.task.config) }
			}
		}
	}
	candidates.sort(a.intr.at_ms > b.intr.at_ms)
	mut resumed := []string{}
	mut remaining := []string{}
	for c in candidates {
		task := c.handle.get()
		window := c.override_mins or { default_window.minutes() }
		within := window > 0 && now - c.intr.at_ms <= f64(window) * 60000.0
		allows := c.intr.auto_resume_once || match policy {
			.off, .ask { false }
			.restart { c.intr.reason in [.restart, .backend_upgrade] }
			.window { within }
		}
		conflict := c.isolation == .local && (c.cwd in active || (counts[c.cwd] or { 0 }) > 1)
		eligible := first && allows && c.safe_session && !c.intr.was_waiting_for_input && c.intr.approval_mode == c.current_fp && !conflict && resumed.len < max_concurrent_auto_resumes && task.record_auto_resume_attempt(now)
		mut did_resume := false
		if eligible {
			for {
				manager.resume(task.id.clone()) or { break }
				did_resume = true
				break
			}
		}
		if did_resume {
			if c.isolation == .local { active[c.cwd.clone()] = true }
			resumed << task.id.clone()
		} else {
			if first && c.intr.auto_resume_once {
				mut cleared := false
				lock task.state {
					if mut current := task.state.task.interrupted {
						if current.auto_resume_once {
							current.auto_resume_once = false
							cleared = true
						}
					}
				}
				if cleared {
					task.persist()
					task.emit_task()
				}
			}
			remaining << task.id.clone()
		}
	}
	return AgentRecoveryReport{ instance_id: common.instance_id.clone(), first_reconcile: first, auto_resumed: resumed, interrupted: remaining }
}

pub fn (manager &AgentManager) context_usage(id string) !AgentContextUsage {
	owner := manager.task(id) or { return err }
	task := owner.get()
	live := task.live_copy() or { return error('the agent session is offline') }
	if !live.capabilities.context_usage {
		return error('this agent does not report context details')
	}
	reply := live.peer.request('_openidea/context_usage', json2.Any({
		'sessionId': json2.Any(live.session.clone())
	}), 0) or { return error(task.describe(rpc_error(err))) }
	return decode_agent_context_usage(&reply)
}

pub fn (manager &AgentManager) stop_background(id string, background string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	live := task.live_copy() or { return error('the agent is not running') }
	if !live.capabilities.background_tasks {
		return error("this agent can't stop a background task")
	}
	live.peer.request('_openidea/stop_task', json2.Any({
		'sessionId': json2.Any(live.session.clone())
		'taskId':    json2.Any(background)
	}), 0) or { return error(task.describe(rpc_error(err))) }
}

pub fn (manager &AgentManager) respond(id string, permission u32, option ?string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut channel := chan PermissionAnswer{}
	mut found := false
	lock task.pending {
		if reply := task.pending.values[permission] {
			channel = reply
			task.pending.values.delete(permission)
			found = true
		}
	}
	if !found { return error('the request was already answered') }
	channel <- PermissionAnswer{ value: option }
}

pub fn (manager &AgentManager) answer_question(id string, question string, answer ?string) ! {
	owner := manager.task(id.clone()) or { return err }
	task := owner.get()
	task.answering_questions.lock()
	defer { task.answering_questions.unlock() }
	mut questions := []AgentQuestion{}
	mut found := false
	lock task.state {
		task.state.history.ensure()
		for entry in task.state.history.value.conversation.main.entries {
			if entry is AgentEntryQuestion && entry.id == question && entry.chosen == none {
				questions = entry.questions.clone()
				found = true
				break
			}
		}
	}
	if !found { return error('the question was already answered') }
	mut chosen := 'Skipped'
	if response := answer {
		text, record := manager.common.get().ports.answer_question(questions, response.clone()) or { return err }
		chosen = record
		if returned := task.steer(AgentPrompt{ text: text }) {
			rlock task.state {
				if task.state.busy {
					return error('the reply could not join the running turn; try again')
				}
			}
			manager.prompt(id, returned.clone(), false) or { return err }
		}
	}
	mut changed := []DirtyIndex{}
	lock task.state {
		if index := record_question_answer(mut task.state.history.value.conversation.main.entries, question.clone(), chosen.clone()) {
			changed << DirtyIndex{ index: index }
		}
	}
	task.mark_dirty(changed)
	task.persist()
}

pub fn (manager &AgentManager) archive(id string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	task.kill()
	lock task.state {
		task.state.task.commands.clear()
	}
	task.set_status(.archived, none)
}

pub fn (manager &AgentManager) unarchive(id string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	lock task.state {
		if task.state.task.status != .archived { return }
		if task.state.busy { return error('the task is still stopping') }
		task.state.task.status = .ready
		task.state.task.error = none
		task.state.task.updated_ms = now_ms()
	}
	task.persist()
	task.emit_task()
}

pub fn (manager &AgentManager) rename(id string, title string) ! {
	cleaned := title.trim_space()
	if cleaned == '' { return error('the title is empty') }
	chars := cleaned.runes()
	cut := if chars.len > 200 { chars[..200].string() } else { cleaned.clone() }
	owner := manager.task(id) or { return err }
	task := owner.get()
	lock task.state {
		if task.state.task.title == cut && task.state.title_renamed { return }
		task.state.task.title = cut
		task.state.title_renamed = true
		task.state.task.updated_ms = now_ms()
	}
	task.persist()
	task.emit_task()
}

pub fn (manager &AgentManager) delete(id string, remove_worktree bool) ! {
	owner := manager.task(id.clone()) or { return err }
	task := owner.get()
	live := task.kill()
	common := manager.common.get()
	mut cwd := ''
	mut root := ''
	mut isolation := Isolation.local
	mut saved := ?string(none)
	rlock task.state {
		cwd = task.state.task.cwd.clone()
		root = task.state.task.project_root or { common.paths.project_root.clone() }
		isolation = task.state.task.isolation
		saved = task.state.saved
	}
	mut shares := false
	for other in manager.handles() {
		t := other.get()
		rlock t.state {
			if t.id != id && t.state.task.cwd == cwd { shares = true }
		}
	}
	lock manager.tasks {
		manager.tasks.values.delete(id)
	}
	lock task.file {
		task.file.deleted = true
	}
	os.rm(os.join_path(common.paths.store_dir, '${id}.json')) or {}
	os.rmdir_all(task.turn_dir()) or {}
	os.rmdir_all(session_skills_farm(common.paths.store_dir.clone(), id.clone())) or {}
	os.rmdir_all(session_memory_farm(common.paths.store_dir.clone(), id.clone())) or {}
	if name := saved {
		mut kept := false
		for other in manager.handles() {
			t := other.get()
			rlock t.state {
				if t.state.saved == ?string(name) { kept = true }
			}
		}
		if !kept { os.rmdir_all(os.join_path(common.paths.store_dir, name)) or {} }
	}
	common.emit(AgentEventRemoved{ id: id })
	if remove_worktree && !shares && isolation == .worktree && os.exists(cwd) {
		if peer := live { peer.exited(exit_wait_ms) }
		shared_owner := manager.common.clone()
		worktrees := common.paths.worktrees_dir.clone()
		vcs[bool](common, fn [shared_owner, root, worktrees, cwd] () !bool {
			shared_owner.get().ports.remove_worktree(root.clone(), worktrees.clone(), cwd.clone()) or { return err }
			return true
		}) or { return err }
	}
}

pub fn (manager &AgentManager) detach_sinks() {
	common := manager.common.get()
	lock common.state {
		common.state.sinks.clear()
	}
}

pub fn (manager &AgentManager) shutdown() { manager.shutdown_with(.quit) }

pub fn (manager &AgentManager) shutdown_with(reason AgentShutdownReason) {
	common := manager.common.get()
	mut handles := []arc.Arc[Task]{}
	rlock manager.tasks {
		common.advance_shutdown_epoch()
		for _, owner in manager.tasks.values { handles << owner.clone() }
	}
	manager.detach_sinks()
	for owner in handles {
		task := owner.get()
		was_live := task.kill() != none
		task.finish_shutdown(was_live, reason)
	}
}

fn record_question_answer(mut entries []AgentEntry, id string, chosen string) ?int {
	for i, mut entry in entries {
		if mut entry is AgentEntryQuestion {
			if entry.id == id {
				entry.chosen = chosen.clone()
				return i
			}
		}
	}
	return none
}

fn probe_agent_name(info &json2.Any) ?string {
	if title := j_text(info, 'title') { return title }
	return j_text(info, 'name')
}
