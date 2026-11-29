module agentmanager

import os
import sync.arc
import time
import x.json2

// Optional owning fields are read through an immutable containing-record
// borrow, then explicitly cloned. Taking &record.optional is not supported by
// V, and binding directly from a mutable shared record would move its value.
fn (state &TaskState) session_id_copy() ?string {
	if value := state.session_id { return value.clone() }
	return none
}

fn (state &TaskState) pending_model_copy() ?PendingModel {
	if value := state.pending_model { return value.clone() }
	return none
}

fn (state &TaskState) native_fork_copy() ?ForkStart {
	if value := state.pending_native_fork { return value.clone() }
	return none
}

fn (state &TaskLive) copy_value() ?Live {
	if value := state.value { return value.clone() }
	return none
}

fn (value &AgentTask) session_project_root_copy() ?string {
	if root := value.project_root { return root.clone() }
	return none
}

fn (value &AgentTask) session_model_copy() ?string {
	if model := value.model { return model.clone() }
	return none
}

fn (value &AgentTask) session_cost_copy() ?AgentCost {
	if usage := value.usage {
		if cost := usage.cost { return cost.clone() }
	}
	return none
}

fn (value &AgentTask) session_interrupted_copy() ?AgentInterrupted {
	if interrupted := value.interrupted { return interrupted.clone() }
	return none
}

fn (value &AgentTask) session_memory_overrides_copy() ?AgentMemoryOverrides {
	if overrides := value.memory_overrides { return overrides.clone() }
	return none
}

// Rust L4687: Task::ensure_session. The connecting mutex spans the handshake;
// shared state locks are short-lived, as in the original async state machine.
fn (task &Task) ensure_session(epoch u64) !Live {
	task.connecting.lock()
	defer { task.connecting.unlock() }
	common := task.common.get()
	if common.shut_down_since(epoch) { return error('The agent manager shut down.') }
	if live := task.live_copy() {
		if !live.peer.is_closed() { return live.clone() }
	}
	mut provider_id := ''
	mut cwd := ''
	mut saved := ?string(none)
	mut pending := ?PendingModel(none)
	rlock task.state {
		provider_id = task.state.task.provider.clone()
		cwd = task.state.task.cwd.clone()
		saved = task.state.session_id_copy()
		pending = task.state.pending_model_copy()
	}
	raw_spec := common.spec(provider_id.clone()) or { return error('unknown agent ${provider_id}') }
	can_fallback := raw_spec.driver == .copilot && !common.uses_copilot_acp_fallback(&raw_spec)
	primary_spec := if raw_spec.driver == .copilot && !can_fallback {
		common.ports.session.copilot_fallback(&raw_spec)
	} else {
		raw_spec.clone()
	}
	live := task.open_session(provider_id.clone(), primary_spec, cwd.clone(), &saved, &pending, epoch) or {
		failure := session_open_failure(err)
		if can_fallback && failure.allow_acp_fallback && !common.shut_down_since(epoch) {
			eprintln('agent task ${task.id}: Copilot headless session setup failed (${failure.message}); falling back to `copilot --acp`')
			common.mark_copilot_acp_fallback(&raw_spec)
			acp_spec := common.ports.session.copilot_fallback(&raw_spec)
			task.open_session(provider_id.clone(), acp_spec, cwd.clone(), &saved, &pending, epoch) or {
				task.clear_failed_pending(&pending, epoch)
				return error(err.msg())
			}
		} else {
			task.clear_failed_pending(&pending, epoch)
			return error(failure.message.clone())
		}
	}
	lock task.live {
		if common.shut_down_since(epoch) || live.peer.is_closed() {
			task.live.connecting_peer = none
			live.peer.kill()
			return error('The agent manager shut down.')
		}
		task.live.value = live.clone()
		task.live.connecting_peer = none
	}
	return live
}

fn session_open_failure(err IError) SessionOpenError {
	if err is SessionOpenError {
		return SessionOpenError{ message: err.message.clone(), allow_acp_fallback: err.allow_acp_fallback }
	}
	return SessionOpenError{ message: err.msg() }
}

fn append_copilot_memory_args(mut args []string, memory ?&MemoryDelivery) {
	if delivery := memory {
		if delivery.copilot_enable_memory == ?bool(true) { args << '--enable-memory' }
		if delivery.copilot_exclude_store_memory { args << ['--excluded-tools', 'store_memory'] }
		if delivery.copilot_disable_custom_instructions { args << '--no-custom-instructions' }
	}
}

fn (task &Task) clear_failed_pending(pending ?&PendingModel, epoch u64) {
	common := task.common.get()
	if common.shut_down_since(epoch) { return }
	mut changed := false
	lock task.state {
		if expected := pending {
			if actual := task.state.pending_model_copy() {
				if actual == *expected {
					task.state.pending_model = none
					changed = true
				}
			}
		}
	}
	if changed {
		task.persist_for_epoch(epoch)
		task.emit_task()
	}
}

// Rust L4753: Task::open_session. Transport calls block only the native worker
// executing this method; callbacks own Arc<Client>, whose task handle is Weak.
fn (task &Task) open_session(provider_id string, launch_spec ProviderSpec, cwd string,
	saved ?&string, pending_model ?&PendingModel, epoch u64) !Live {
	common := task.common.get()
	mut spec := common.ports.session.resolve_launch(&launch_spec, cwd.clone()) or {
		return SessionOpenError{ message: err.msg() }
	}
	if common.shut_down_since(epoch) {
		return SessionOpenError{ message: 'The agent manager shut down.' }
	}
	memory_delivery := task.stage_memory(provider_id.clone(), cwd.clone())
	if spec.driver == .acp && common.ports.session.is_copilot(provider_id.clone()) {
		mut overrides := map[string]bool{}
		rlock task.state {
			overrides = task.state.task.mcp_overrides.clone()
		}
		for name in common.mcp_off(provider_id.clone(), &overrides) {
			spec.args << '--disable-mcp-server'
			spec.args << name.clone()
		}
		append_copilot_memory_args(mut spec.args, &memory_delivery)
	}
	lock task.control {
		task.control.stderr.clear()
		task.control.config_sent.clear()
	}
	weak := task.weak() or { return SessionOpenError{ message: 'The agent manager shut down.' } }
	on_stderr := task_stderr_callback(weak, epoch)
	// Speaks ACP v1 or v2, whichever the agent chooses; the task sees v1 either way.
	mut opening_session := ?string(none)
	if pending_model != none {
		if id := saved { opening_session = id.clone() }
	}
	client_owner := new_client(task, epoch, opening_session) or {
		return SessionOpenError{ message: err.msg() }
	}
	client := client_owner.get()
	peer := common.connector(&spec, cwd.clone(), client_callbacks(&client_owner), on_stderr) or {
		return SessionOpenError{
			message:            "Couldn't start ${spec.name} (`${spec.command}`): ${err.msg()}"
			allow_acp_fallback: !common.ports.session.missing_binary(err)
		}
	}
	mut stop_on_err := register_opening_peer(task, peer.clone(), epoch) or {
		return SessionOpenError{ message: 'The agent manager shut down.' }
	}
	// The guard owns its peer throughout the handshake. Pin its cleanup to this
	// lexical scope as well: the current ownership compiler can omit Drop for
	// an Option-unwrapped guard on an early Result return. hand_off disarms both
	// this defer and the native Drop hook after publication succeeds.
	defer { stop_on_err.cleanup() }
	init := common.ports.session.initialize(&peer, client_info()) or {
		rpc := rpc_error(err)
		is_auth := rpc.kind == .server && acp_auth_required(rpc.code, rpc.message.clone())
		return SessionOpenError{ message: task.describe(rpc.clone()), allow_acp_fallback: !is_auth }
	}
	for method in init.auth_methods {
		if (j_text(&method, 'type') or { '' }) != 'terminal' { continue }
		raw_args := j_get(&method, 'args') or { continue }
		if raw_args !is []json2.Any { continue }
		mut args := []string{}
		mut valid := true
		for item in j_array(&raw_args) {
			if text := j_string(&item) {
				args << text.clone()
			} else {
				valid = false
				break
			}
		}
		if valid {
			lock common.state {
				session_insert_auth_args(mut common.state.terminal_auth_args, provider_id.clone(), args)
			}
			break
		}
	}
	sign_in_message := common.ports.session.sign_in_message(&spec, init.auth_methods.clone())
	can_load := init.load_session()
	capabilities, embedded := capabilities_of(&init)
	mut overrides := map[string]bool{}
	mut project_root := ?string(none)
	rlock task.state {
		overrides = task.state.task.mcp_overrides.clone()
		project_root = task.state.task.session_project_root_copy()
	}
	mcp_servers := common.mcp_servers_for_session(provider_id.clone(), &init, &overrides)
	roots := common.additional_directories(&init, cwd.clone(), project_root)
	skills_delivery := task.stage_skills(stage_key(spec.driver), cwd.clone())
	// Agents that compare canonical paths fail in a symlinked directory (macOS `/tmp`).
	cwd_s := if os.exists(cwd) { os.real_path(cwd) } else { cwd.clone() }
	mut pending_native_fork := ?ForkStart(none)
	rlock task.state {
		pending_native_fork = task.state.native_fork_copy()
	}
	mut opening_params := session_params(cwd_s, &mcp_servers, &skills_delivery, &memory_delivery, roots)
	if spec.driver == .codex {
		mut wanted := []AgentConfigChoice{}
		mut config := []AgentConfigOption{}
		rlock task.state {
			wanted = task.state.wanted.clone()
			config = task.state.task.config.clone()
		}
		if pending := pending_model { pending.apply(mut wanted, &config) }
		// Restore intent even when the resumed model cannot expose the Fast control.
		for choice in wanted {
			if choice.id == 'service_tier' && choice.value in ['true', 'false'] {
				session_put_openidea(mut opening_params, 'codexFast', json2.Any(choice.value == 'true'))
				break
			}
		}
	}
	mut tried_auth := AuthAttempt{}
	mut session := ?OpenedSession(none)
	if fork := pending_native_fork {
		if !capabilities.fork {
			return SessionOpenError{ message: "the agent can't continue a recorded session" }
		}
		mut params := j_clone(&opening_params)
		j_put(mut params, 'sessionId', json2.Any(fork.source.clone()))
		if target := fork.target {
			session_put_openidea(mut params, 'forkSessionId', json2.Any(target.clone()))
		}
		reply := task.request_with_auth(&peer, &init, mut tried_auth, 'session/fork', params) or {
			return SessionOpenError{ message: task.describe(rpc_error(err)) }
		}
		id := j_text(&reply, 'sessionId') or { return SessionOpenError{ message: 'the agent returned no session' } }
		session = OpenedSession{ id: id, result: reply }
	} else {
		start_fresh := task.flag(.start_fresh)
		if pending_model != none && (saved == none || !can_load || start_fresh) {
			return SessionOpenError{ message: 'The agent does not support resuming this session.' }
		}
		if id := saved {
			if can_load && !start_fresh {
				// The replay goes before what this turn already showed (the user's message).
				mut shown := ?[]AgentEntry(none)
				if task.adopts_replay() { shown = task.take_entries() }
				task.set_flag(.replaying, true)
				mut params := j_clone(&opening_params)
				j_put(mut params, 'sessionId', json2.Any(id.clone()))
				mut loaded := ?json2.Any(none)
				mut load_error := ?RpcError(none)
				if value := task.request_with_auth(&peer, &init, mut tried_auth, 'session/load', params) {
					loaded = j_clone(&value)
				} else {
					load_error = rpc_error(err)
				}
				time.sleep(replay_grace_ms * time.millisecond)
				task.set_flag(.replaying, false)
				if entries := shown {
					if loaded != none {
						task.set_flag(.adopting_replay, false)
						mut changed := []DirtyIndex{}
						lock task.state {
							task.state.history.ensure()
							changed = task.state.history.value.conversation.end_turn(none)
						}
						task.mark_dirty(changed)
					} else {
						// A failed load may still have replayed part of it.
						task.take_entries()
					}
					for entry in entries { task.push_entry(entry.clone()) }
				}
				if result := loaded {
					session = OpenedSession{ id: id.clone(), result: j_clone(&result) }
				}
				// Not silently: a new session would lose the conversation and replace the saved id.
				if failure := load_error {
					if common.shut_down_since(epoch) {
						return SessionOpenError{ message: 'The agent manager shut down.' }
					}
					eprintln('agent task ${task.id}: session/load failed: ${failure.message}')
					if message := task.sign_in_error(&failure, sign_in_message.clone()) {
						return SessionOpenError{ message: message.clone() }
					}
					if pending_model != none {
						return SessionOpenError{ message: "Couldn't reopen this conversation's ${spec.name} session: ${task.describe(failure.clone())}" }
					}
					task.set_flag(.start_fresh, true)
					return SessionOpenError{ message: "Couldn't reopen this conversation's ${spec.name} session: ${task.describe(failure.clone())}\n\nSend the message again to continue in a new session. The agent won't see the earlier conversation." }
				}
			}
		}
	}
	resumed := session != none
	opened := if existing := session {
		existing.clone()
	} else {
		mut params := j_clone(&opening_params)
		rlock task.state {
			if task.state.ephemeral { mark_ephemeral(mut params) }
		}
		result := task.request_with_auth(&peer, &init, mut tried_auth, 'session/new', params) or {
			failure := rpc_error(err)
			if message := task.sign_in_error(&failure, sign_in_message.clone()) {
				return SessionOpenError{ message: message.clone() }
			}
			return SessionOpenError{ message: task.describe(failure), allow_acp_fallback: true }
		}
		id := j_text(&result, 'sessionId') or { return SessionOpenError{ message: 'the agent returned no session', allow_acp_fallback: true } }
		OpenedSession{ id: id, result: result }
	}
	session_id := opened.id.clone()
	result := j_clone(&opened.result)
	// A fork of an earlier point: the copied session still has the later turns.
	mut rollback := u32(0)
	lock task.state {
		rollback = task.state.pending_rollback
		task.state.pending_rollback = 0
	}
	if rollback > 0 {
		if resumed && capabilities.rollback {
			params := json2.Any({
				'sessionId': json2.Any(session_id.clone())
				'turns':     json2.Any(rollback)
			})
			peer.request('_openidea/rollback', params, 0) or {
				eprintln('agent task ${task.id}: dropping ${rollback} forked turns failed: ${err.msg()}')
			}
		} else {
			eprintln("agent task ${task.id}: can't drop ${rollback} forked turns")
		}
	}
	// The session's settings, then the user's choices on top.
	// A session that reports none keeps the last known ones, but what is set is unknown.
	mut reported := config_options_of(&result)
	if update := client.take_opening_config() {
		if config := j_get(&update, 'configOptions') {
			if !reported.any(it.category == ?string('model')) {
				config_merge_update(mut reported, &config)
			}
		}
	}
	known := reported.len > 0
	if known {
		common.remember(provider_id.clone(), reported.clone(), none, config_model_of(&reported))
	}
	mut options := []AgentConfigOption{}
	mut wanted := []AgentConfigChoice{}
	rlock task.state {
		options = if known { reported.clone() } else { task.state.task.config.clone() }
		wanted = task.state.wanted.clone()
		if pending := pending_model { pending.apply(mut wanted, &task.state.task.config) }
	}
	config_add_client_options(provider_id.clone(), mut options)
	// Changing model can replace the effort / context-tier choices; validate those only afterwards.
	mut ordered := []AgentConfigChoice{}
	for priority in 0 .. 3 {
		for choice in wanted {
			if session_choice_priority(&choice, pending_model, &options) == priority {
				ordered << choice.clone()
			}
		}
	}
	wanted = ordered.clone()
	mut model_options := known
	for choice in wanted {
		mut pending := false
		mut explicit := false
		if model := pending_model {
			pending = model.model == choice
			explicit = choice in model.choices
		}
		if pending && !session_offers_choice(&options, &choice, known) {
			return SessionOpenError{ message: 'The reloaded session does not offer model ${choice.value}.' }
		}
		if explicit && (!model_options || !session_offers_per_model_choice(&options, &choice)) {
			return SessionOpenError{ message: 'The selected model no longer offers ${choice.id} value ${choice.value}.' }
		}
		// An option the session doesn't offer yet is set once it does (apply_late_choices).
		option := session_find_option(&options, choice.id.clone()) or { continue }
		if option.id == cursor_approval {
			if option.values.any(it.value == choice.value) {
				session_set_current(mut options, choice.id.clone(), choice.value.clone())
			}
			continue
		}
		if config_is_per_model_option(option) && !model_options { continue }
		// A displayed tier can be inherited. Preserve an explicit Fast/Standard choice
		// even when it currently looks the same, so subsequent turns receive the override.
		already := option.id != 'service_tier' && (known || explicit) && option.current == ?string(choice.value)
		if already || !option.values.any(it.value == choice.value) { continue }
		task.config_mark_sent(choice.id.clone(), choice.value.clone())
		method, mut params := config_set_request(&option, choice.value.clone())
		j_put(mut params, 'sessionId', json2.Any(session_id.clone()))
		if reply := peer.request(method, params, 0) {
			observed := client.take_opening_config()
			mut report := j_clone(&reply)
			if !j_has(&reply, 'configOptions') {
				if update := observed { report = j_clone(&update) }
			}
			if pending && !config_accepts_model(&report, option.id.clone(), choice.value.clone()) {
				return SessionOpenError{ message: 'The reloaded session did not switch to model ${choice.value}.' }
			}
			if fresh := j_get(&report, 'configOptions') {
				config_merge_update(mut options, &fresh)
				if explicit && !options.any(it.id == choice.id && it.current == ?string(choice.value)) {
					return SessionOpenError{ message: 'The selected model did not accept ${choice.id} value ${choice.value}.' }
				}
				model_options = true
			} else if option.category == ?string('model') {
				if option.current != ?string(choice.value) {
					options = options.filter(!config_is_per_model_option(&it))
				}
				model_options = false
			}
			session_set_current(mut options, choice.id.clone(), choice.value.clone())
		} else {
			if pending || explicit {
				return SessionOpenError{ message: task.describe(rpc_error(err)) }
			}
			eprintln('agent task ${task.id}: setting ${option.id} to ${choice.value} failed: ${err.msg()}')
		}
	}
	if common.shut_down_since(epoch) {
		return SessionOpenError{ message: 'The agent manager shut down.' }
	}
	model := if model_options { config_model_of(&options) } else { ?string(none) }
	common.remember(provider_id.clone(), options.clone(), none, model)
	lock task.state {
		if common.shut_down_since(epoch) {
			return SessionOpenError{ message: 'The agent manager shut down.' }
		}
		if pending := pending_model {
			if task.state.pending_model != ?PendingModel(pending.clone()) {
				return SessionOpenError{ message: 'The pending model settings changed while reopening the session.' }
			}
			pending.apply(mut task.state.wanted, &task.state.task.config)
		}
		if selected := config_model_of(&options) { task.state.task.model = selected.clone() }
		task.state.task.config = options
		task.state.pending_model = none
		task.state.task.capabilities = capabilities
		task.state.session_id = session_id.clone()
		// The recorded session is forked (or the fork resumed): the one-shot intent is spent.
		task.state.pending_native_fork = none
		task.set_flag(.start_fresh, false)
		// The (re)started process runs nothing yet: whatever it reports next is all of it.
		task.state.background_tasks.clear()
		task.state.task.background.clear()
		client.finish_opening()
	}
	task.persist_soon_for_epoch(epoch)
	task.emit_task()
	stop_on_err.hand_off()
	return Live{
		provider:        provider_id
		driver:          spec.driver
		sign_in_message: sign_in_message
		peer:            peer
		session:         session_id
		capabilities:    capabilities
		embedded:        embedded
		resumable:       can_load
		init:            init
	}
}

struct OpenedSession implements IClone {
	id     string
	result json2.Any
}

fn task_stderr_callback(weak arc.Weak[Task], epoch u64) fn (string) {
	return fn [weak, epoch] (line string) {
		if mut owner := weak.upgrade() {
			// Optional upgrades own a temporary strong reference. Make its lifetime
			// explicit even on stale-epoch/early-return callback paths.
			defer { owner.drop() }
			task := owner.get()
			common := task.common.get()
			if !common.shut_down_since(epoch) {
				lock task.control {
					if task.control.stderr.len == stderr_lines { task.control.stderr.delete(0) }
					task.control.stderr << line
				}
			}
		}
	}
}

fn session_insert_auth_args(mut values map[string][]string, key string, args []string) {
	values[key] = args
}

fn session_put_openidea(mut params json2.Any, key string, value json2.Any) {
	mut meta := j_get(&params, '_meta') or { json2.Any(map[string]json2.Any{}) }
	mut openidea := j_get(&meta, 'openidea') or { json2.Any(map[string]json2.Any{}) }
	j_put(mut openidea, key, value)
	j_put(mut meta, 'openidea', openidea)
	j_put(mut params, '_meta', meta)
}

fn session_choice_priority(choice &AgentConfigChoice, pending ?&PendingModel, options &[]AgentConfigOption) int {
	if model := pending {
		if model.model == *choice { return 0 }
		if *choice in model.choices { return 2 }
	}
	for option in options {
		if option.id != choice.id { continue }
		if option.category == ?string('model') { return 0 }
		if config_is_per_model_option(option) { return 2 }
		break
	}
	return 1
}

fn session_offers_choice(options &[]AgentConfigOption, choice &AgentConfigChoice, known bool) bool {
	for option in options {
		if option.id == choice.id
			&& (option.values.any(it.value == choice.value) || (known && option.current == ?string(choice.value))) {
			return true
		}
	}
	return false
}

fn session_offers_per_model_choice(options &[]AgentConfigOption, choice &AgentConfigChoice) bool {
	for option in options {
		if option.id == choice.id && config_is_per_model_option(option) && option.values.any(it.value == choice.value) {
			return true
		}
	}
	return false
}

fn session_find_option(options &[]AgentConfigOption, id string) ?AgentConfigOption {
	for option in options { if option.id == id { return option.clone() } }
	return none
}

fn session_set_current(mut options []AgentConfigOption, id string, value string) {
	for mut option in options {
		if option.id == id {
			option.current = value.clone()
			return
		}
	}
}

fn (task &Task) config_mark_sent(id string, value string) bool {
	// A JSON tuple is an injective key even when an option or value contains separators.
	key := j_values_strings([id, value]).json_str()
	lock task.control {
		if key in task.control.config_sent { return false }
		task.control.config_sent[key.clone()] = true
		return true
	}
}

struct DueConfig implements IClone {
	option AgentConfigOption
	value  string
}

// Rust L5189: Sends the user's choices that the session offers only now: an
// option advertised after startup, or a value exposed by the running model.
fn (task &Task) apply_late_choices() {
	live := task.live_copy() or { return }
	if live.peer.is_closed() { return }
	mut due := []DueConfig{}
	rlock task.state {
		for choice in task.state.wanted {
			option := session_find_option(&task.state.task.config, choice.id.clone()) or { continue }
			if option.id == cursor_approval { continue }
			if option.current != ?string(choice.value) && option.values.any(it.value == choice.value)
				&& task.config_mark_sent(choice.id.clone(), choice.value.clone()) {
				due << DueConfig{ option: option, value: choice.value.clone() }
			}
		}
	}
	if due.len == 0 {
		task.approve_pending()
		return
	}
	owner := task.owner() or { return }
	epoch := task.common.get().shutdown_epoch()
	spawn run_late_choices(owner, live, due, epoch)
}

fn run_late_choices(owner arc.Arc[Task], live Live, due []DueConfig, epoch u64) {
	task := owner.get()
	common := task.common.get()
	for setting in due {
		if common.shut_down_since(epoch) { return }
		method, mut params := config_set_request(&setting.option, setting.value.clone())
		j_put(mut params, 'sessionId', json2.Any(live.session.clone()))
		if reply := live.peer.request(method, params, 0) {
			mut provider := ''
			mut options := []AgentConfigOption{}
			mut model := ?string(none)
			lock task.state {
				if common.shut_down_since(epoch) { return }
				if fresh := j_get(&reply, 'configOptions') {
					config_merge_update(mut task.state.task.config, &fresh)
				} else if setting.option.category == ?string('model') {
					task.state.task.config = task.state.task.config.filter(!config_is_per_model_option(&it))
				}
				session_set_current(mut task.state.task.config, setting.option.id.clone(), setting.value.clone())
				if selected := config_model_of(&task.state.task.config) {
					task.state.task.model = selected.clone()
				}
				sync_usage_context_size(mut task.state.task)
				// As in set_config: a copy without per-model options can't vouch for them.
				if j_has(&reply, 'configOptions') || (setting.option.category != ?string('model')
					&& task.state.task.config.any(config_is_per_model_option(&it))) {
					model = task.state.task.session_model_copy()
				}
				provider = task.state.task.provider.clone()
				options = task.state.task.config.clone()
			}
			common.remember(provider, options, none, model)
		} else {
			if common.shut_down_since(epoch) { return }
			eprintln('agent task ${task.id}: setting ${setting.option.id} to ${setting.value} failed: ${err.msg()}')
		}
	}
	if common.shut_down_since(epoch) { return }
	task.approve_pending()
	task.persist_soon_for_epoch(epoch)
	task.emit_task()
}

// Rust L5261: A user-facing failure, including the last stderr lines after exit.
fn (task &Task) describe(failure RpcError) string {
	if failure.kind == .closed {
		mut tail := []string{}
		rlock task.control {
			tail = task.control.stderr.clone()
		}
		if tail.len == 0 { return 'The agent process exited.' }
		return 'The agent process exited:\n' + tail.join('\n')
	}
	if failure.kind == .server {
		if data := failure.data { return with_details(failure.message.clone(), &data) }
		return with_details(failure.message.clone(), none)
	}
	return failure.msg()
}

// Rust L5278: Applies a session/update to the task or one of its subagents.
// Kept as a private convenience method so the source's cfg(test) path is ported.
fn (task &Task) on_update(session ?string, update &json2.Any) {
	task.on_update_for_epoch(session, update, task.common.get().shutdown_epoch())
}

// Rust L5282: Task::on_update_for_epoch.
fn (task &Task) on_update_for_epoch(session ?string, update &json2.Any, epoch u64) {
	common := task.common.get()
	if common.shut_down_since(epoch) { return }
	kind := j_text(update, 'sessionUpdate') or { '' }
	// A subagent's title, settings and usage are its own, not the task's.
	mut subagent := false
	lock task.state {
		task.state.history.ensure()
		subagent = task.state.history.value.conversation.owner(session) != none
	}
	if subagent {
		if kind !in session_state && (!task.flag(.replaying) || task.adopts_replay()) {
			task.apply(session, kind, update, epoch)
		}
		return
	}
	if kind == retry_update {
		if !task.flag(.replaying) { task.set_retry(retry_of(update, now_ms())) }
		return
	}
	if kind == limits_update {
		if !task.flag(.replaying) {
			mut provider := ''
			rlock task.state {
				provider = task.state.task.provider.clone()
			}
			common.emit(AgentEvent(AgentEventLimits{ provider: provider, limits: config_limits_of(update) }))
		}
		return
	}
	if kind == background_tasks_update {
		if !task.flag(.replaying) {
			raw := j_get(update, 'tasks') or { j_null() }
			// The last one finished while the agent is up: the usual delay starts over.
			if task.set_background_tasks(j_array(&raw)) { task.release_when_idle() }
		}
		return
	}
	if kind == 'session_info_update' {
		if raw := j_ptr(update, '/_meta/hermes/sessionProvenance/compressionDepth') {
			if depth := j_u64(&raw) {
				if depth <= u64(0xffffffff) {
					mut changed := false
					lock task.state {
						changed = task.state.task.stats.compressions != u32(depth)
						task.state.task.stats.compressions = u32(depth)
					}
					if changed {
						task.persist_soon_for_epoch(epoch)
						task.emit_task()
					}
				}
			}
		}
		// The agent's own title replaces the prompt's first line unless the user
		// named the task. Check and write under one lock so a rename cannot be lost.
		if raw_title := j_text(update, 'title') {
			title := raw_title.trim_space()
			if title != '' {
				mut changed := false
				lock task.state {
					user_named := j_flag(update, 'userNamed')
					flag_changed := user_named && !task.state.title_renamed
					if user_named { task.state.title_renamed = true }
					if (user_named || !task.state.title_renamed) && task.state.task.title != title {
						task.state.task.title = title.clone()
						changed = true
					} else {
						changed = flag_changed
					}
				}
				if changed {
					task.persist_soon_for_epoch(epoch)
					task.emit_task()
				}
			}
		}
		return
	}
	// Session state is applied also while session/load replays history.
	mut provider := ''
	mut task_changed := false
	lock task.state {
		provider = task.state.task.provider.clone()
		match kind {
			'config_option_update' {
				if options := j_get(update, 'configOptions') {
					config_merge_update(mut task.state.task.config, &options)
					if model := config_model_of(&task.state.task.config) {
						task.state.task.model = model.clone()
					}
				}
				task_changed = true
			}
			'current_mode_update' {
				if mode := j_text(update, 'currentModeId') {
					config_set_mode(mut task.state.task.config, mode.clone())
				}
				task_changed = true
			}
			'available_commands_update' {
				task.state.task.commands = config_commands_of(update, provider.clone())
				task_changed = true
			}
			'usage_update' {
				if mut usage := config_usage_of(update) {
					if usage.cost == none {
						usage.cost = task.state.task.session_cost_copy()
					}
					task.state.task.usage = usage
				}
				task_changed = true
			}
			else {}
		}
	}
	if task_changed {
		mut config := []AgentConfigOption{}
		mut commands := []AgentCommand{}
		mut model := ?string(none)
		rlock task.state {
			config = task.state.task.config.clone()
			commands = task.state.task.commands.clone()
			if kind == 'config_option_update' {
				model = task.state.task.session_model_copy()
			}
		}
		common.remember(provider, config, commands, model)
		if kind != 'usage_update' { task.persist_soon_for_epoch(epoch) }
		task.emit_task()
		if kind == 'config_option_update' && !task.flag(.replaying) { task.apply_late_choices() }
		if !task.flag(.replaying) && kind == 'current_mode_update' { task.approve_pending() }
		return
	}
	if task.flag(.replaying) {
		if task.adopts_replay() {
			if kind == 'user_message_chunk' {
				task.adopt_user_chunk(update)
			} else {
				task.apply(session, kind, update, epoch)
			}
		}
		return
	}
	// The first sign that the agent took the prompt: a stop sent before it is repeated.
	if !task.swap_flag(.turn_started, true) && task.flag(.cancel_pending) {
		if live := task.live_copy() {
			live.peer.notify('session/cancel', json2.Any({
				'sessionId': json2.Any(live.session.clone())
			})) or {}
		}
	}
	task.apply(session, kind, update, epoch)
}

// Rust L5432: Task::adopts_replay.
fn (task &Task) adopts_replay() bool { return task.flag(.adopting_replay) }

// Rust L5437: A user message of adopted history: live turns show the user's
// own entry, so only replay chunks are adopted here.
fn (task &Task) adopt_user_chunk(update &json2.Any) {
	common := task.common.get()
	content := j_get(update, 'content') or { j_null() }
	image := common.ports.session.image_from_content(&content)
	text := if image != none { '' } else { common.ports.session.content_text(&content) or { '' } }
	if text == '' && image == none { return }
	mut changed := 0
	lock task.state {
		task.state.history.ensure()
		length := task.state.history.value.conversation.main.entries.len
		mut appended := false
		// The chunks of one message arrive in a row.
		if length > 0 {
			mut last := task.state.history.value.conversation.main.entries[length - 1].clone()
			if mut last is AgentEntryUser {
				last.text += text
				append_session_image(mut last.images, &image)
				task.state.history.value.conversation.main.entries[length - 1] = AgentEntry(last)
				changed = length - 1
				appended = true
			}
		}
		if !appended {
			mut images := []AgentImage{}
			append_session_image(mut images, &image)
			changed = task.state.history.value.conversation.main.push(AgentEntry(AgentEntryUser{ text: text.clone(), images: images }))
		}
	}
	task.mark_dirty([DirtyIndex{ index: changed }])
}

fn append_session_image(mut images []AgentImage, image ?&AgentImage) {
	if item := image { images << item.clone() }
}

// Rust L5467: Task::apply.
fn (task &Task) apply(session ?string, kind string, update &json2.Any, epoch u64) {
	// Output again: the retried request went through.
	task.set_retry(none)
	mut applied := []DirtyIndex{}
	lock task.state {
		task.state.history.ensure()
		applied = task.state.history.value.conversation.apply(session, update, now_ms())
	}
	task.mark_dirty(applied)
	// A subagent can start or finish after its parent turn: nothing else saves it then.
	if kind in ['subagent_update', 'user_question'] { task.persist_soon_for_epoch(epoch) }
}

fn permission_cancelled() json2.Any {
	return json2.Any({
		'outcome': json2.Any({
			'outcome': json2.Any('cancelled')
		})
	})
}

fn permission_selected(option string) json2.Any {
	return json2.Any({
		'outcome': json2.Any({
			'outcome':  json2.Any('selected')
			'optionId': json2.Any(option)
		})
	})
}

fn (task &Task) permission_id() u32 {
	lock task.control {
		id := task.control.next_permission
		task.control.next_permission++
		return id
	}
}

fn permission_options(params &json2.Any) []AgentPermissionOption {
	raw := j_get(params, 'options') or { return []AgentPermissionOption{} }
	mut out := []AgentPermissionOption{}
	for item in j_array(&raw) {
		id := j_text(&item, 'optionId') or { continue }
		out << AgentPermissionOption{ id: id, name: j_text(&item, 'name') or { '' }, kind: j_text(&item, 'kind') or { '' } }
	}
	return out
}

fn permission_choice(options &[]AgentPermissionOption, kind string, prefix bool) ?AgentPermissionOption {
	for option in options {
		if (prefix && option.kind.starts_with(kind)) || (!prefix && option.kind == kind) {
			return option.clone()
		}
	}
	return none
}

fn permission_answer_text(item &json2.Any) string {
	if item is []json2.Any {
		mut pieces := []string{}
		for value in item { if text := j_string(&value) { pieces << text.clone() } }
		return pieces.join(', ')
	}
	return j_string(item) or { '' }
}

// Rust L5479: Blocks the calling native worker until the user answers.
fn (task &Task) ask_permission(params &json2.Any, epoch u64) json2.Any {
	common := task.common.get()
	if common.shut_down_since(epoch) { return permission_cancelled() }
	id := task.permission_id()
	questions, by_index := asked_questions(params)
	mut title := permission_title(params)
	// An index-answering agent titles its request "Ask user N question(s)";
	// its first question states the actual request, as the Claude adapter does.
	if by_index && questions.len > 0 { title = questions[0].question.clone() }
	title = task.labelled(params, title)
	options := permission_options(params)
	mut asked := []string{}
	for question in questions { asked << question.answer_key or { question.question.clone() } }
	command := common.ports.session.extract_command(params)
	// Name the command only when the request does not grant more than running it.
	mut shown := ?string(none)
	if value := command {
		if !common.ports.session.widens_access(params) { shown = shown_command(value) }
	}
	mut security := ?SecurityHook(none)
	rlock common.state {
		security = common.state.security
	}
	if hook := security {
		if value := command {
			policy := hook()
			decision := common.ports.session.evaluate_command(value.clone(), &policy)
			match decision.kind {
				.blocked {
					reject := permission_choice(&options, 'reject', true)
					task.push_entry(AgentEntry(AgentEntryPermission{
						id:      id
						title:   title.clone()
						command: shown
						options: options.clone()
						chosen:  'Blocked by policy (${decision.pattern})'
					}))
					if option := reject { return permission_selected(option.id.clone()) }
					return permission_cancelled()
				}
				.allowed {
					if !common.ports.session.widens_access(params) {
						mut allow := permission_choice(&options, 'allow_once', false)
						if allow == none { allow = permission_choice(&options, 'allow', true) }
						if option := allow {
							task.push_entry(AgentEntry(AgentEntryPermission{
								id:      id
								title:   title.clone()
								command: shown
								options: options.clone()
								chosen:  '${option.name} (whitelisted)'
							}))
							return permission_selected(option.id.clone())
						}
					}
				}
				.ask_user {}
			}
		}
	}
	// A one-slot channel is the native equivalent of the one-shot sender: a
	// responder removes the sole pending sender before depositing an answer.
	reply := chan PermissionAnswer{cap: 1}
	mut entry := 0
	lock task.file {
		if common.shut_down_since(epoch) { return permission_cancelled() }
		entry = task.queue_permission(id, AgentEntryPermission{
			id:        id
			title:     title
			command:   shown
			options:   options.clone()
			questions: questions
		}, reply)
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
	task.mark_dirty([DirtyIndex{ index: entry }])
	task.emit_task()
	task.approve_pending()
	task.emit_attention_if_input_pending(epoch)
	answer_message := <-reply or { PermissionAnswer{} }
	answer := answer_message.value
	if common.shut_down_since(epoch) { return permission_cancelled() }
	answers := parse_permission_answers(&answer, asked.len > 0)
	name := permission_answer_name(&answers, &answer, &asked, &options)
	task.settle(entry, name, epoch)
	return permission_outcome(&answers, &answer, by_index, &asked, &options)
}

fn parse_permission_answers(answer ?&string, has_questions bool) ?json2.Any {
	if text := answer {
		if has_questions {
			if parsed := j_decode(text.clone()) {
				copy := j_clone(&parsed)
				if parsed is map[string]json2.Any { return copy }
			}
		}
	}
	return none
}

fn permission_answer_name(answers ?&json2.Any, answer ?&string, asked &[]string,
	options &[]AgentPermissionOption) string {
	mut name := 'Cancelled'
	if values := answers {
		mut pieces := []string{}
		for question in asked {
			if item := j_get(values, question) { pieces << permission_answer_text(&item) }
		}
		name = pieces.join('; ')
	} else if chosen := answer {
		for option in options {
			if option.id == *chosen {
				name = option.name.clone()
				break
			}
		}
	}
	return name
}

fn permission_outcome(answers ?&json2.Any, answer ?&string, by_index bool,
	asked &[]string, options &[]AgentPermissionOption) json2.Any {
	// An index-answering agent reads answers beside the outcome, keyed by
	// question index, with Submit selected; anything less cancels the request.
	if by_index {
		mut submit := permission_choice(options, 'allow_once', false)
		if submit == none && options.len > 0 { submit = options[0].clone() }
		if values := answers {
			if option := submit {
				mut picked := map[string]json2.Any{}
				for index, question in asked {
					item := j_get(values, question) or { continue }
					j_insert(mut picked, index.str(), json2.Any(permission_answer_text(&item)))
				}
				mut response := permission_selected(option.id.clone())
				j_put(mut response, 'answers', json2.Any(picked))
				return response
			}
		}
		return permission_cancelled()
	}
	if chosen := answer { return permission_selected(chosen.clone()) }
	return permission_cancelled()
}

// Rust L5641: A subagent's request is answered in the task's conversation and
// named after that subagent.
fn (task &Task) labelled(params &json2.Any, title string) string {
	if session := j_text(params, 'sessionId') {
		lock task.state {
			task.state.history.ensure()
			if label := task.state.history.value.conversation.label(session) {
				return '${label}: ${title}'
			}
		}
	}
	return title
}

// Rust L5651: An agent's form is asked in the conversation like a permission,
// answered with its values, declined, or cancelled. Blocks like ask_permission.
fn (task &Task) elicit(params &json2.Any, raw ?[]u8, epoch u64) !json2.Any {
	common := task.common.get()
	mut form := common.ports.session.form_of(params) or { return err }
	if bytes := raw { common.ports.session.form_in_schema_order(mut form, bytes.clone()) }
	if common.shut_down_since(epoch) {
		response, _ := common.ports.session.form_answer(&form, none)
		return response
	}
	id := task.permission_id()
	raw_message := j_text(params, 'message') or { '' }
	message := raw_message.trim_space().clone()
	reply := chan PermissionAnswer{cap: 1}
	mut entry := 0
	lock task.file {
		if common.shut_down_since(epoch) {
			response, _ := common.ports.session.form_answer(&form, none)
			return response
		}
		title := task.labelled(params, message)
		entry = task.queue_permission(id, AgentEntryPermission{
			id:      id
			title:   title
			options: common.ports.session.form_options()
			form:    form.clone()
		}, reply)
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
	task.mark_dirty([DirtyIndex{ index: entry }])
	task.emit_task()
	task.emit_attention_if_input_pending(epoch)
	answer := <-reply or { PermissionAnswer{} }
	response, chosen := common.ports.session.form_answer(&form, answer.value)
	if common.shut_down_since(epoch) { return response }
	task.settle(entry, chosen, epoch)
	return response
}

// Rust L5701: Records the answer; the turn resumes once nothing else waits.
// Save before returning (and before telling the agent), so a restart keeps it.
fn (task &Task) settle(entry int, chosen string, epoch u64) {
	common := task.common.get()
	mut resumed := false
	lock task.file {
		if common.shut_down_since(epoch) { return }
		resumed = task.settle_permission_state(entry, chosen)
		task.increment(.saves_asked)
		task.save_locked(mut task.file)
	}
	task.mark_dirty([DirtyIndex{ index: entry }])
	if resumed { task.emit_task() }
}

// Rust L5728: Task::approve_pending.
fn (task &Task) approve_pending() {
	lock task.state {
		if task.flag(.cancel_pending) || !config_bypass_approvals(&task.state.task.config) {
			return
		}
		task.state.history.ensure()
		task.approve_permission_entries(&task.state.history.value.conversation.main.entries)
	}
}

// Inner locks are factored into methods because V forbids syntactically nested
// lock blocks. The caller retains the outer guard, preserving Rust's ordering.
fn (task &Task) queue_permission(id u32, permission AgentEntryPermission, reply chan PermissionAnswer) int {
	lock task.state {
		task.state.history.ensure()
		entry := task.state.history.value.conversation.main.push(AgentEntry(permission))
		task.insert_permission_reply(id, reply)
		task.state.change_status(.needs_input, none)
		return entry
	}
}

fn (task &Task) insert_permission_reply(id u32, reply chan PermissionAnswer) {
	lock task.pending {
		task.pending.values[id] = reply
	}
}

fn (task &Task) settle_permission_state(entry int, chosen string) bool {
	lock task.state {
		task.state.history.ensure()
		if entry >= 0 && entry < task.state.history.value.conversation.main.entries.len {
			mut item := task.state.history.value.conversation.main.entries[entry].clone()
			if mut item is AgentEntryPermission {
				item.chosen = chosen.clone()
				task.state.history.value.conversation.main.entries[entry] = AgentEntry(item)
			}
		}
		resumed := task.state.task.status == .needs_input && !task.pending_permissions()
		if resumed { task.state.change_status(.running, none) }
		return resumed
	}
}

fn (task &Task) approve_permission_entries(entries &[]AgentEntry) {
	lock task.pending {
		mut index := entries.len
		for index > 0 {
			index--
			entry := entries[index].clone()
			// A request with questions is never satisfied by a bypass: its Submit
			// option would answer with no answers.
			if entry is AgentEntryPermission && entry.chosen == none && entry.questions.len == 0 {
				if option := permission_choice(&entry.options, 'allow_once', false) {
					if reply := task.pending.values[entry.id] {
						task.pending.values.delete(entry.id)
						reply <- PermissionAnswer{ value: option.id.clone() }
					}
				}
			}
		}
	}
}

// Rust L5747: Task::cancel_permissions.
fn (task &Task) cancel_permissions() {
	lock task.pending {
		for _, reply in task.pending.values { reply <- PermissionAnswer{} }
		task.pending.values.clear()
	}
}

// Rust L5753: Task::cancel_explicit.
fn (task &Task) cancel_explicit() {
	rlock task.state {
		if task.state.busy { task.set_flag(.explicit_stop, true) }
	}
	task.cancel()
}

// Rust L5760: Task::cancel.
fn (task &Task) cancel() {
	// Also before the turn starts; there is nothing to stop when idle.
	rlock task.state {
		if task.state.busy { task.set_flag(.cancel_pending, true) }
	}
	task.wake_network()
	task.cancel_permissions()
	if live := task.live_copy() {
		live.peer.notify('session/cancel', json2.Any({
			'sessionId': json2.Any(live.session.clone())
		})) or {}
	}
}

// Rust L5773: Stops the agent and returns its connection, allowing the caller
// to wait for the process to exit.
fn (task &Task) kill() ?Peer {
	task.cancel_permissions()
	mut connecting := ?Peer(none)
	lock task.live {
		if peer := task.live.connecting_peer { connecting = peer.clone() }
		task.live.connecting_peer = none
	}
	if peer := connecting { peer.kill() }
	live := task.take_live() or { return none }
	live.peer.kill()
	task.clear_shown_background()
	return live.peer.clone()
}
