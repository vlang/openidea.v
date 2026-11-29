module agentmanager

import math
import time
import sync.arc
import x.json2

fn (failure &Failure) msg() string { return failure.message.clone() }

fn (failure &Failure) code() int { return 0 }

fn failure_copy(failure &Failure) Failure {
	return Failure{ message: failure.message.clone(), limit: failure.limit, network: failure.network }
}

fn rpc_error(err IError) RpcError {
	if err is RpcError { return rpc_error_copy(&err) }
	return RpcError{ kind: .transport, message: err.msg() }
}

fn rpc_error_copy(value &RpcError) RpcError { return value.clone() }

struct TurnFailure {
mut:
	value ?Failure
}

fn (value &TurnFailure) copy_value() ?Failure {
	if failure := value.value { return failure_copy(&failure) }
	return none
}

fn spawn_task_run(owner arc.Arc[Task], prompt AgentPrompt, recovery ?InterruptionReason, epoch u64) {
	owner.get().run_with_recovery(prompt, recovery, epoch)
}

fn (task &Task) run(prompt AgentPrompt, epoch u64) { task.run_with_recovery(prompt, none, epoch) }

fn (task &Task) run_with_recovery(initial AgentPrompt, initial_recovery ?InterruptionReason, epoch u64) {
	mut prompt := initial
	mut recovery := initial_recovery
	common := task.common.get()
	task.set_flag(.explicit_stop, false)
	task.set_flag(.force_resume_now, false)
	mut network_resumes := u32(0)
	for {
		if common.shut_down_since(epoch) { return }
		if !task.show_prompt(&prompt, recovery, epoch) { return }
		recovery = none
		task.checkout_before_turn(epoch)
		if common.shut_down_since(epoch) { return }
		mut failure := TurnFailure{}
		mut stop := ''
		for {
			result := task.turn(&prompt, epoch) or {
				if err is Failure {
					failure.value = failure_copy(&err)
				} else {
					failure.value = failure_from(err.msg())
				}
				break
			}
			stop = result
			break
		}
		if common.shut_down_since(epoch) { return }
		explicit := task.swap_flag(.explicit_stop, false)
		if explicit && failure.value != none {
			failure = TurnFailure{}
			stop = 'cancelled'
		}
		task.set_flag(.cancel_pending, false)
		time.sleep(turn_grace_ms * time.millisecond)
		if common.shut_down_since(epoch) { return }
		task.record_turn_changes(epoch)
		if common.shut_down_since(epoch) { return }
		if failed := failure.copy_value() {
			if failed.network && !explicit {
				if task.effective_recovery_window_mins() == 0 {
					task.settle_network_timeout(epoch)
					return
				}
				if network_resumes < max_network_resumes_per_turn {
					if live := task.take_live() { live.peer.kill() }
					waited := task.wait_for_network(failed.message.clone(), now_ms(), epoch)
					match waited.kind {
						.shut_down { return }
						.cancelled {
							failure = TurnFailure{}
							stop = 'cancelled'
						}
						.expired {
							task.settle_network_timeout(epoch)
							return
						}
						.recovered {
							if waited.forced || task.record_auto_resume_attempt(now_ms()) {
								mut changed := []DirtyIndex{}
								lock task.state {
									task.state.history.ensure()
									changed = task.state.history.value.conversation.end_turn(now_ms())
								}
								task.mark_dirty(changed)
								network_resumes++
								prompt = continuation_prompt_for(.network_timeout)
								recovery = .network_timeout
								continue
							} else {
								task.settle_network_timeout(epoch)
								return
							}
						}
					}
				}
			}
		}
		send_now := task.swap_flag(.send_now, false)
		mut changed := []DirtyIndex{}
		mut next := ?AgentQueued(none)
		mut archived := false
		lock task.state {
			if common.shut_down_since(epoch) { return }
			task.state.history.ensure()
			changed = task.state.history.value.conversation.end_turn(now_ms())
			archived = task.state.task.status == .archived
			go_on := !archived && failure.value == none && (stop != 'cancelled' || send_now)
			if go_on && task.state.task.queue.len > 0 {
				next = task.state.task.queue[0].clone()
				task.state.task.queue.delete(0)
			}
			if next == none { task.state.busy = false }
		}
		task.mark_dirty(changed)
		if archived {
			task.persist_for_epoch(epoch)
			return
		}
		if failure.value == none && stop == 'refusal' {
			if common.shut_down_since(epoch) { return }
			task.push_entry(AgentEntryError{ message: 'The agent declined to continue.' })
		}
		if queued := next {
			if common.shut_down_since(epoch) { return }
			task.emit_task()
			network_resumes = 0
			prompt = queued.prompt.clone()
			recovery = none
			continue
		}
		if failed := failure.copy_value() {
			task.fail(failed, epoch)
			return
		}
		completed := stop != 'cancelled'
		if !task.finish_status_for_epoch(.ready, none, completed, epoch) { return }
		if completed { task.emit_attention(.finished) }
		reload := task.swap_flag(.mcp_reload_pending, false) || task.swap_flag(.skills_reload_pending, false) || task.swap_flag(.memory_reload_pending, false)
		mut background := false
		rlock task.state {
			background = task.state.background_tasks.len > 0
		}
		if reload && !background {
			task.recycle_resumable_session()
			return
		}
		task.release_when_idle()
		return
	}
}

fn (task &Task) effective_recovery_window_mins() u32 {
	mut value := ?u32(none)
	rlock task.state {
		value = task.state.task.recovery_window_mins
	}
	if n := value { return n }
	window, _ := task.common.get().recovery_settings()
	return window.minutes()
}

fn (task &Task) record_auto_resume_attempt(now f64) bool {
	lock task.control {
		for task.control.auto_resume_times.len > 0 && now - task.control.auto_resume_times[0] > auto_resume_sliding_window_ms {
			task.control.auto_resume_times.delete(0)
		}
		if task.control.auto_resume_times.len >= max_auto_resumes_per_window { return false }
		task.control.auto_resume_times << now
		return true
	}
}

fn (task &Task) wait_for_network(message string, outage_started f64, epoch u64) NetworkWaitOutcome {
	common := task.common.get()
	mut provider := ''
	lock task.state {
		if common.shut_down_since(epoch) { return NetworkWaitOutcome{ kind: .shut_down } }
		if task.state.task.status == .starting { task.state.task.status = .running }
		provider = task.state.task.provider.clone()
	}
	mut attempt := u32(1)
	mut delay := u64(10)
	mut max_delay := u64(10)
	rlock common.state {
		delay = if common.state.network_probe_initial_ms < 10 {
			u64(10)
		} else {
			common.state.network_probe_initial_ms
		}
		max_delay = if common.state.network_probe_max_ms < delay {
			delay
		} else {
			common.state.network_probe_max_ms
		}
	}
	for {
		if common.shut_down_since(epoch) { return NetworkWaitOutcome{ kind: .shut_down } }
		if task.flag(.cancel_pending) || task.flag(.explicit_stop) || task.flag(.send_now) {
			task.set_retry(none)
			return NetworkWaitOutcome{ kind: .cancelled }
		}
		if task.swap_flag(.force_resume_now, false) {
			task.set_retry(none)
			return NetworkWaitOutcome{ kind: .recovered, forced: true }
		}
		window := task.effective_recovery_window_mins()
		deadline := outage_started + f64(window) * 60000.0
		now := now_ms()
		if window == 0 || now >= deadline {
			task.set_retry(none)
			return NetworkWaitOutcome{ kind: .expired }
		}
		remaining := u64(math.max(math.ceil(deadline - now), 1))
		wait_ms := if delay < remaining { delay } else { remaining }
		task.set_retry(AgentRetry{ attempt: attempt, retry_at_ms: now + f64(wait_ms), error: message.clone(), deadline_ms: deadline })
		select {
			_ := <-task.network_poke {
			}
			time.Duration(wait_ms) * time.millisecond {
			}
		}
		if common.shut_down_since(epoch) { return NetworkWaitOutcome{ kind: .shut_down } }
		if task.flag(.cancel_pending) || task.flag(.explicit_stop) || task.flag(.send_now) {
			task.set_retry(none)
			return NetworkWaitOutcome{ kind: .cancelled }
		}
		if task.swap_flag(.force_resume_now, false) {
			task.set_retry(none)
			return NetworkWaitOutcome{ kind: .recovered, forced: true }
		}
		next_window := task.effective_recovery_window_mins()
		if next_window == 0 || now_ms() >= outage_started + f64(next_window) * 60000.0 {
			task.set_retry(none)
			return NetworkWaitOutcome{ kind: .expired }
		}
		if common.probe_network(provider.clone()) {
			task.set_retry(none)
			return NetworkWaitOutcome{ kind: .recovered }
		}
		if attempt < u32(0xffffffff) { attempt++ }
		delay = if delay > max_delay / 2 { max_delay } else { delay * 2 }
	}
}

fn (task &Task) settle_network_timeout(epoch u64) {
	task.cancel_permissions()
	if live := task.take_live() { live.peer.kill() }
	mut dirty := []DirtyIndex{}
	lock task.file {
		if task.common.get().shut_down_since(epoch) { return }
		dirty = task.settle_timeout_state()
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
	task.mark_dirty(dirty)
	task.emit_task()
	task.emit_attention(.failed)
}

fn (task &Task) settle_timeout_state() []DirtyIndex {
	lock task.state {
		task.state.history.ensure()
		now := now_ms()
		dirty := task.state.history.value.conversation.settle(now)
		fingerprint := config_approval_fingerprint(&task.state.task.config)
		task.state.busy = false
		task.state.task.background.clear()
		task.state.background_tasks.clear()
		task.state.change_status(.ready, none)
		task.state.task.unread = true
		task.state.task.interrupted = AgentInterrupted{ reason: .network_timeout, at_ms: now, approval_mode: fingerprint }
		return dirty
	}
}

fn (task &Task) recycle_resumable_session() {
	task.set_flag(.mcp_reload_pending, false)
	mut old := ?Live(none)
	lock task.live {
		if live := task.live.value {
			if live.resumable && !live.peer.is_closed() {
				old = live.clone()
				task.live.value = none
			}
		}
	}
	if live := old {
		live.peer.kill()
		task.clear_shown_background()
	}
}

fn (task &Task) release_when_idle() {
	turn := task.counter(.turns)
	epoch := task.counter(.idle_epoch)
	common := task.common.get()
	shutdown := common.shutdown_epoch()
	mut delay := u64(0)
	rlock common.state {
		delay = common.state.idle_release_ms
	}
	weak := task.weak() or { return }
	spawn release_idle_after(weak, turn, epoch, shutdown, delay)
}

fn release_idle_after(weak arc.Weak[Task], turn u64, epoch u64, shutdown u64, delay u64) {
	time.sleep(time.Duration(delay) * time.millisecond)
	mut owner := weak.upgrade() or { return }
	defer { owner.drop() }
	task := owner.get()
	if task.common.get().shut_down_since(shutdown) || task.counter(.turns) != turn || task.counter(.idle_epoch) != epoch || task.pending_permissions() {
		return
	}
	mut busy := false
	mut waiting := false
	rlock task.state {
		busy = task.state.busy
		waiting = task.state.background_tasks.len > 0
	}
	if busy { return }
	if waiting {
		if live := task.live_copy() {
			if live.resumable && !live.peer.is_closed() {
				task.release_when_idle()
				return
			}
		}
	}
	mut old := ?Live(none)
	lock task.live {
		if live := task.live.value {
			if live.resumable && !live.peer.is_closed() {
				old = live.clone()
				task.live.value = none
			}
		}
	}
	if live := old {
		live.peer.kill()
		task.clear_shown_background()
	}
}

fn (task &Task) fail(failure Failure, epoch u64) {
	if task.common.get().shut_down_since(epoch) { return }
	task.cancel_permissions()
	live := task.live_copy()
	mut gone := true
	if l := live { gone = l.peer.is_closed() }
	if !gone {
		if l := task.take_live() { l.peer.kill() }
	}
	mut dirty := []DirtyIndex{}
	lock task.file {
		if task.common.get().shut_down_since(epoch) { return }
		dirty = task.fail_state(&failure, gone)
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
	task.mark_dirty(dirty)
	task.emit_task()
	task.emit_attention(.failed)
}

fn (task &Task) fail_state(failure &Failure, gone bool) []DirtyIndex {
	lock task.state {
		task.state.history.ensure()
		mut dirty := []DirtyIndex{}
		if gone { dirty = task.state.history.value.conversation.settle(now_ms()) }
		i := task.state.history.value.conversation.main.push(AgentEntryError{ message: failure.message.clone() })
		dirty << DirtyIndex{ index: i }
		task.state.task.background.clear()
		task.state.busy = false
		if limit := failure.limit {
			task.state.task.resets_ms = limit.resets_ms
			task.state.change_status(.limited, failure.message.clone())
		} else {
			task.state.change_status(.failed, failure.message.clone())
		}
		task.state.task.unread = true
		return dirty
	}
}

// Native optional return represents Rust Result<(), AgentPrompt>: none means sent,
// some(prompt) gives ownership back to the caller for queueing or retry.
fn (task &Task) steer(prompt AgentPrompt) ?AgentPrompt {
	live := task.live_copy() or { return prompt }
	mut running := false
	rlock task.state {
		running = task.state.busy && task.state.task.status == .running
	}
	if !running || !live.capabilities.steer || live.peer.is_closed() || prompt.images.len > 0 && !live.capabilities.images {
		return prompt
	}
	method := steer_method(&live.init) or { return prompt }
	content := task.content(&live, &prompt)
	reply := live.peer.request(method, json2.Any({
		'sessionId': json2.Any(live.session.clone())
		'prompt':    json2.Any(content)
	}), 0) or { return prompt }
	if outcome := j_text(&reply, 'outcome') {
		if outcome != 'injected' { return prompt }
	}
	task.push_entry(user_entry(&prompt, true, none))
	return none
}

fn (task &Task) show_prompt(prompt &AgentPrompt, recovery ?InterruptionReason, epoch u64) bool {
	mut starting := true
	if live := task.live_copy() { starting = live.peer.is_closed() }
	mut index := 0
	lock task.file {
		if task.common.get().shut_down_since(epoch) { return false }
		index = task.push_prompt_state(prompt, recovery, starting)
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
	task.mark_dirty([DirtyIndex{ index: index }])
	task.emit_task()
	return true
}

fn (task &Task) push_prompt_state(prompt &AgentPrompt, recovery ?InterruptionReason, starting bool) int {
	lock task.state {
		task.state.pending_prompt = none
		task.state.history.ensure()
		index := task.state.history.value.conversation.main.push(user_entry(prompt, false, recovery))
		task.state.change_status(if starting { .starting } else { .running }, none)
		return index
	}
}

fn (task &Task) turn(prompt &AgentPrompt, epoch u64) !string {
	task.increment(.turns)
	task.set_flag(.turn_started, false)
	lock task.state {
		task.state.task.resets_ms = none
	}
	mut live := task.ensure_session(epoch) or { return failure_from(err.msg()) }
	common := task.common.get()
	if common.shut_down_since(epoch) || task.flag(.cancel_pending) { return 'cancelled' }
	task.resume_running(epoch)
	if prompt.images.len > 0 && !live.capabilities.images {
		return failure_from("This agent can't read images.")
	}
	mut shell := []string{}
	lock task.state {
		shell = task.state.shell_context.clone()
		task.state.shell_context.clear()
	}
	mut retry := true
	for {
		mut content := task.content(&live, prompt)
		if shell.len > 0 {
			content.insert(0, json2.Any({
				'type': json2.Any('text')
				'text': json2.Any(shell.join('\n'))
			}))
		}
		mut failed := ?RpcError(none)
		mut reply := j_null()
		for {
			value := live.peer.request('session/prompt', json2.Any({
				'sessionId': json2.Any(live.session.clone())
				'prompt':    json2.Any(content)
			}), 0) or {
				failed = rpc_error(err)
				break
			}
			reply = value
			break
		}
		if common.shut_down_since(epoch) { return 'cancelled' }
		if e := failed {
			if retry && live.driver == .copilot && !task.flag(.turn_started) && e.is_server() && is_headless_protocol_error(e.code) && !acp_auth_required(e.code, e.message.clone()) {
				if spec := common.spec(live.provider.clone()) {
					common.mark_copilot_acp_fallback(&spec)
				}
				live.peer.kill()
				lock task.live {
					task.live.value = none
				}
				live = task.ensure_session(epoch) or { return failure_from(err.msg()) }
				retry = false
				if common.shut_down_since(epoch) { return 'cancelled' }
				if prompt.images.len > 0 && !live.capabilities.images {
					return failure_from("This agent can't read images.")
				}
				continue
			}
			return task.failure(e.clone())
		}
		if tokens := config_tokens_of(&reply) {
			lock task.state {
				task.state.task.stats.tokens = tokens
			}
			task.emit_task()
		}
		return j_text(&reply, 'stopReason') or { 'end_turn' }
	}
	return 'end_turn'
}

fn (task &Task) content(live &Live, prompt &AgentPrompt) []json2.Any {
	mut contents := []?string{}
	if live.embedded && prompt.files.len > 0 {
		for path in prompt.files { contents << embeddable(path.clone()) }
	}
	return blocks(prompt, contents)
}

fn (task &Task) failure(e RpcError) Failure {
	if limit := usage_limit(&e) {
		message := if e.is_server() && e.message != '' {
			e.message.clone()
		} else {
			'The usage limit was reached.'
		}
		return Failure{ message: message, limit: limit }
	}
	network := is_transient_network_error(&e)
	mut guidance := ?string(none)
	if live := task.live_copy() { guidance = live.sign_in_message.clone() }
	message := task.sign_in_error(&e, guidance) or { task.describe(e.clone()) }
	return Failure{ message: message, network: network }
}

fn (task &Task) sign_in_error(e &RpcError, guidance ?string) ?string {
	if !e.is_server() || !acp_auth_required(e.code, e.message.clone()) { return none }
	text := guidance or { return e.message.clone() }
	if e.message.trim_space() == '' || text.contains(e.message) { return text.clone() }
	return '${text}\n\n${e.message}'
}

struct AuthAttempt {
mut:
	tried bool
}

fn (task &Task) request_with_auth(peer &Peer, init &Negotiated, mut tried_auth AuthAttempt, method string, params json2.Any) !json2.Any {
	mut original := ?RpcError(none)
	for {
		value := peer.request(method.clone(), j_clone(&params), 0) or {
			original = rpc_error(err)
			break
		}
		return value
	}
	first := original or { return error('request failed') }
	if !tried_auth.tried && first.is_server() && acp_auth_required(first.code, first.message.clone()) {
		if method_id := init.agent_auth_method() {
			tried_auth.tried = true
			for {
				_ := peer.request('authenticate', json2.Any({
					'methodId': json2.Any(method_id)
				}), 0) or { break }
				return peer.request(method, params, 0)
			}
		}
	}
	return first
}
