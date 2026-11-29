module agentmanager

import x.json2

pub fn (manager &AgentManager) set_config(id string, option string, value string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	common := manager.common.get()
	mut provider := ''
	rlock task.state {
		provider = task.state.task.provider.clone()
	}
	catalog := common.ports.catalog_cached(provider.clone(), common.paths.project_root.clone())
	mut discovered := ?AgentConfigOption(none)
	for o in catalog.config {
		if o.id == option && o.category == ?string('model') {
			discovered = o.clone()
			break
		}
	}
	mut target := AgentConfigOption{}
	mut changed_pending := false
	mut ordinary := false
	mut generation := u64(0)
	mut previous_levels := ?[]AgentConfigOption(none)
	lock task.state {
		if mut pending := task.state.pending_model {
			for o in pending.options {
				if o.id == option {
					if task.state.task.status == .archived || task.state.busy {
						return error('The pending model settings cannot be changed now')
					}
					if !o.values.any(it.value == value) {
						return error('${o.name} has no value ${value}')
					}
					pending.choices = pending.choices.filter(it.id != option)
					pending.choices << AgentConfigChoice{ id: option.clone(), value: value.clone() }
					changed_pending = true
					break
				}
			}
		}
		if !changed_pending {
			mut session_target := ?AgentConfigOption(none)
			for o in task.state.task.config {
				if o.id == option {
					session_target = o.clone()
					break
				}
			}
			recovered := session_target == none
			target = session_target or { discovered or { return error('no such setting') } }
			if task.state.pending_model != none && config_is_per_model_option(target) {
				return error('This setting is not available on the selected model')
			}
			if !recovered && target.values.any(it.value == value) {
				switching := target.category == ?string('model')
				if switching {
					if task.state.pending_model != none && task.state.busy {
						return error('The pending model settings cannot be changed now')
					}
					task.state.model_choice++
					task.state.pending_model = none
					task.state.discovering_model = none
				}
				if switching && target.current != ?string(value) {
					previous_levels = task.state.task.config.filter(config_is_per_model_option(it))
					task.state.task.config = task.state.task.config.filter(!config_is_per_model_option(it))
				}
				task.state.wanted = task.state.wanted.filter(it.id != option)
				task.state.wanted << AgentConfigChoice{ id: option.clone(), value: value.clone() }
				config_set_current(mut task.state.task.config, option.clone(), value.clone())
				if model := config_model_of(&task.state.task.config) {
					task.state.task.model = model.clone()
				}
				generation = task.state.model_choice
				ordinary = true
			} else if target.category != ?string('model') {
				return error('${target.name} has no value ${value}')
			}
		}
	}
	if changed_pending {
		task.persist()
		task.emit_task()
		return
	}
	if !ordinary { return task.switch_discovered_model(target, value) }
	previous := target.current
	task.persist()
	task.emit_task()
	mut live := TaskLive{ value: task.live_copy() }
	if l := live.copy_value() {
		if l.peer.is_closed() { live.value = none }
	}
	mut model_options := false
	rlock task.state {
		model_options = (target.category != ?string('model') || previous == ?string(value)) && task.state.task.config.any(config_is_per_model_option(it))
	}
	if live.value == none && target.category == ?string('model') && (previous != ?string(value) || !model_options) {
		mut levels := []AgentConfigOption{}
		mut lookup_error := ?string(none)
		for {
			found := common.ports.catalog_levels(provider.clone(), value.clone()) or {
				lookup_error = err.msg()
				break
			}
			levels = found.clone()
			break
		}
		rlock task.state {
			if task.state.model_choice != generation { return }
		}
		if message := lookup_error {
			restore_config_choice(task, &target, value.clone(), previous, generation, previous_levels)
			task.persist()
			task.emit_task()
			return error(message.clone())
		}
		lock task.state {
			if task.state.model_choice != generation { return }
			task.state.task.config = task.state.task.config.filter(!config_is_per_model_option(it))
			task.state.task.config << levels
			model_options = true
		}
	}
	if active := live.copy_value() {
		if option != cursor_approval {
			method, mut params := config_set_request(&target, value.clone())
			j_put(mut params, 'sessionId', json2.Any(active.session.clone()))
			reply := active.peer.request(method, params, 0) or {
				restore_config_choice(task, &target, value.clone(), previous, generation, previous_levels)
				task.persist()
				task.emit_task()
				return error(task.describe(rpc_error(err)))
			}
			lock task.state {
				if target.category == ?string('model') && task.state.model_choice != generation {
					return
				}
				if options := j_get(&reply, 'configOptions') {
					config_merge_update(mut task.state.task.config, &options)
					model_options = true
				} else if target.category == ?string('model') {
					model_options = task.state.task.config.any(config_is_per_model_option(it))
				}
			}
		}
	}
	mut config := []AgentConfigOption{}
	mut model := ?string(none)
	lock task.state {
		if target.category == ?string('model') && task.state.model_choice != generation { return }
		if !model_options && target.category == ?string('model') {
			task.state.task.config = task.state.task.config.filter(!config_is_per_model_option(it))
		}
		config_set_current(mut task.state.task.config, option.clone(), value.clone())
		if current := config_model_of(&task.state.task.config) {
			task.state.task.model = current.clone()
		}
		sync_usage_context_size(mut task.state.task)
		config = task.state.task.config.clone()
		if model_options { model = task.state.task.model }
	}
	common.remember(provider, config, none, model)
	task.approve_pending()
	task.persist()
	task.emit_task()
}

fn restore_config_choice(task &Task, target &AgentConfigOption, value string, previous ?string, model_choice u64, previous_levels ?[]AgentConfigOption) {
	option := target.id.clone()
	is_model := target.category == ?string('model')
	lock task.state {
		if (is_model && task.state.model_choice != model_choice) || !task.state.task.config.any(it.id == option && it.current == ?string(value)) {
			return
		}
		task.state.wanted = task.state.wanted.filter(it.id != option)
		if old := previous {
			task.state.wanted << AgentConfigChoice{ id: option.clone(), value: old.clone() }
		}
		config_set_optional_current(mut task.state.task.config, option.clone(), previous)
		if levels := previous_levels {
			task.state.task.config = task.state.task.config.filter(!config_is_per_model_option(it))
			task.state.task.config << levels.clone()
		}
		if model := config_model_of(&task.state.task.config) {
			task.state.task.model = model.clone()
		}
	}
}

fn (task &Task) clear_discovering(generation u64) {
	lock task.state {
		if task.state.discovering_model == ?u64(generation) { task.state.discovering_model = none }
	}
}

fn (task &Task) switch_discovered_model(target AgentConfigOption, value string) ! {
	common := task.common.get()
	mut provider := ''
	rlock task.state {
		provider = task.state.task.provider.clone()
	}
	candidate := common.ports.catalog_listed_model(provider.clone(), value.clone()) or { return error('${target.name} has no value ${value} in the current model catalog') }
	mut generation := u64(0)
	lock task.state {
		if task.state.task.status == .archived { return error('the task is archived') }
		task.state.model_choice++
		generation = task.state.model_choice
		task.state.discovering_model = generation
	}
	defer { task.clear_discovering(generation) }
	task.connecting.lock()
	mut connecting := true
	defer { if connecting { task.connecting.unlock() } }
	rlock task.state {
		if task.state.model_choice != generation { return }
		if task.state.task.status == .archived { return error('the task is archived') }
	}
	live := TaskLive{ value: task.live_copy() }
	mut accepted := ?json2.Any(none)
	mut refused := ?string(none)
	if active := live.copy_value() {
		if !active.peer.is_closed() {
			method, mut params := config_set_request(&target, value.clone())
			j_put(mut params, 'sessionId', json2.Any(active.session.clone()))
			for {
				reply := active.peer.request(method, params, 0) or {
					refused = task.describe(rpc_error(err))
					break
				}
				if config_accepts_model(&reply, target.id.clone(), value.clone()) {
					accepted = j_clone(&reply)
				} else {
					refused = 'The agent did not switch to model ${value}.'
				}
				break
			}
		}
	}
	if reply := accepted {
		mut config := []AgentConfigOption{}
		mut model := ?string(none)
		lock task.state {
			if task.state.model_choice != generation { return }
			if task.state.task.status == .archived { return error('the task is archived') }
			if options := j_get(&reply, 'configOptions') {
				config_merge_update(mut task.state.task.config, &options)
			} else if task.state.task.model != ?string(value) {
				task.state.task.config = task.state.task.config.filter(!config_is_per_model_option(it))
			}
			mut index := -1
			for i, o in task.state.task.config {
				if o.category == ?string('model') {
					index = i
					break
				}
			}
			if index < 0 {
				task.state.task.config << target.clone()
				index = task.state.task.config.len - 1
			}
			if !task.state.task.config[index].values.any(it.value == value) {
				task.state.task.config[index].values << candidate.clone()
			}
			task.state.task.config[index].current = value.clone()
			task.state.task.model = value.clone()
			sync_usage_context_size(mut task.state.task)
			task.state.pending_model = none
			task.state.wanted = task.state.wanted.filter(it.id != target.id)
			task.state.wanted << AgentConfigChoice{ id: target.id.clone(), value: value.clone() }
			config = task.state.task.config.clone()
			if config.any(config_is_per_model_option(it)) { model = task.state.task.model }
		}
		common.remember(provider, config, none, model)
		task.persist()
		task.emit_task()
		return
	}
	mut nonresumable := false
	if active := live.copy_value() { nonresumable = !active.resumable }
	rlock task.state {
		if task.state.model_choice != generation { return }
		if task.state.session_id == none || nonresumable || task.flag(.start_fresh) {
			return error(refused or { 'The agent does not support resuming this session.' })
		}
		if task.state.busy || task.state.background_tasks.len > 0 || task.pending_permissions() {
			return error('wait until the agent is done')
		}
	}
	task.connecting.unlock()
	connecting = false
	mut levels := ?[]AgentConfigOption(none)
	mut lookup_error := ?string(none)
	for {
		options := common.ports.catalog_levels(provider.clone(), value.clone()) or {
			lookup_error = err.msg()
			break
		}
		levels = options
		break
	}
	task.connecting.lock()
	connecting = true
	lock task.state {
		if task.state.model_choice != generation { return }
		if task.state.task.status == .archived { return error('the task is archived') }
		if task.state.busy || task.state.background_tasks.len > 0 || task.pending_permissions() {
			return error('wait until the agent is done')
		}
		if message := lookup_error { return error(message.clone()) }
		options := levels or { []AgentConfigOption{} }
		mut choices := []AgentConfigChoice{}
		if pending := task.state.pending_model {
			if pending.model.value == value { choices = pending.choices.clone() }
		}
		mut tier := ?AgentConfigChoice(none)
		if spec := common.spec(provider.clone()) {
			if spec.driver == .codex {
				for c in task.state.wanted {
					if c.id == 'service_tier' {
						tier = c.clone()
						break
					}
				}
			}
		}
		task.state.pending_model = PendingModel{ model: AgentConfigChoice{ id: target.id.clone(), value: value.clone() }, candidate: candidate, options: options, choices: choices, retained_service_tier: tier }
	}
	task.recycle_resumable_session()
	task.persist()
	task.emit_task()
}
