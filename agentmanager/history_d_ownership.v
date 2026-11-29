module agentmanager

import os
import sync.arc
import x.json2

fn canonical_uuid(id string) bool {
	if id.len != 36 { return false }
	for i, c in id.bytes() {
		if i in [8, 13, 18, 23] {
			if c != `-` { return false }
		} else if !((c >= `0` && c <= `9`) || (c >= `a` && c <= `f`)) {
			return false
		}
	}
	return true
}

fn (pending &PendingModel) apply(mut wanted []AgentConfigChoice, confirmed &[]AgentConfigOption) {
	mut kept := []AgentConfigChoice{}
	for c in wanted {
		mut remove := c.id == pending.model.id
		for option in pending.options { if c.id == option.id { remove = true } }
		for option in confirmed {
			if c.id == option.id && config_is_per_model_option(option) { remove = true }
		}
		if !remove { kept << c.clone() }
	}
	kept << pending.model.clone()
	kept << pending.choices.clone()
	if tier := pending.retained_service_tier {
		if !kept.any(it.id == tier.id) { kept << tier.clone() }
	}
	wanted = kept.clone()
}

fn history_new(entries []AgentEntry, subs []SavedSubagent, last ?TurnStart, turns []?TurnStart) History {
	mut history := History{ conversation: conversation_restore(entries, subs) }
	for turn in turns {
		if start := turn { history.turns << arc.new(start.clone()) } else { history.turns << none }
	}
	if history.turns.len == 0 {
		if start := last {
			count := turn_starts(&history.conversation.main.entries).len
			for _ in 0 .. if count > 0 { count - 1 } else { 0 } { history.turns << none }
			history.turns << arc.new(start.clone())
		}
	}
	return history
}

fn read_head(path string) !(TaskFile, int) {
	content := os.read_file(path) or { return err }
	selected := j_decode_selected(content, true) or { return err }
	value := upgrade(selected.value)
	head := decode_task_file(&value) or { return err }
	return head, selected.entry_count
}

fn read_body(path string) !History {
	content := os.read_file(path) or { return err }
	selected := j_decode_selected(content, false) or { return err }
	value := selected.value
	raw := j_get(&value, 'entries') or { return error('missing entries') }
	items := j_array(&raw)
	if raw !is []json2.Any { return error('invalid entries') }
	mut entries := []AgentEntry{}
	for entry in items {
		mut upgraded := j_clone(&entry)
		upgrade_entry(mut upgraded)
		decoded := decode_agent_entry(&upgraded) or { return err }
		entries << decoded
	}
	rawsubs := j_get(&value, 'subagents') or { json2.Any([]json2.Any{}) }
	subs := decode_array_saved_subagent(&rawsubs) or { return err }
	turn := decode_turn_start_text(selected.turn_raw) or { return err }
	turns := decode_turns_text(selected.turns_raw) or { return err }
	return history_new(entries, subs, turn.value, turns)
}

fn history_read(path string) History {
	mut history := read_body(path) or {
		eprintln('reading agent task history ${path}: ${err}')
		return History{ unreadable: true }
	}
	history.conversation.settle(now_ms())
	return history
}

fn stored_history_loaded(history History) StoredHistory {
	return StoredHistory{ loaded: true, value: history }
}

fn stored_history_on_disk(path string) StoredHistory { return StoredHistory{ file: path } }

fn (history &StoredHistory) is_loaded() bool { return history.loaded }

fn (mut history StoredHistory) ensure() {
	if history.loaded { return }
	history.value = if path := history.file { history_read(path) } else { History{} }
	history.loaded = true
}

fn (mut state TaskState) change_status(status AgentStatus, message ?string) {
	state.task.retry = none
	match status {
		.starting, .running, .archived {
			state.task.interrupted = none
			state.task.unread = false
		}
		.failed, .limited, .needs_input { state.task.interrupted = none }
		else {}
	}
	state.task.status = status
	state.task.error = message
	state.task.updated_ms = now_ms()
}

fn (state &TaskState) snapshot() AgentTask {
	mut out := state.task.clone()
	if pending := state.pending_model_copy() { apply_pending_snapshot(mut out, &pending) }
	return out
}

fn apply_pending_snapshot(mut task AgentTask, pending &PendingModel) {
	for mut option in task.config {
		if option.id == pending.model.id {
			option.current = pending.model.value.clone()
			if candidate := pending.candidate {
				if !option.values.any(it.value == candidate.value) {
					option.values << candidate.clone()
				}
			}
		}
	}
	task.config = task.config.clone().filter(!config_is_per_model_option(it))
	for option in pending.options {
		mut copy := option.clone()
		for choice in pending.choices {
			if copy.id == choice.id { copy.current = choice.value.clone() }
		}
		if tier := pending.retained_service_tier {
			if copy.id == tier.id { copy.current = tier.value.clone() }
		}
		task.config << copy
	}
}

fn task_restore(mut file TaskFile, common arc.Arc[Shared]) arc.Arc[Task] {
	adopt := file.entries.len == 0 && file.session_id != none
	history := history_new(file.entries.clone(), file.subagents.clone(), file.turn, file.turns.clone())
	file.entries.clear()
	file.subagents.clear()
	file.turn = none
	file.turns.clear()
	return task_assemble(file, stored_history_loaded(history), adopt, common)
}

fn task_restore_saved(file TaskFile, entries int, path string, common arc.Arc[Shared]) arc.Arc[Task] {
	return task_assemble(file, stored_history_on_disk(path), entries == 0 && file.session_id != none, common)
}

fn task_assemble(file TaskFile, history StoredHistory, adopt bool, common_owner arc.Arc[Shared]) arc.Arc[Task] {
	common := common_owner.get()
	mut model := file.task.clone()
	config_add_client_options(model.provider.clone(), mut model.config)
	mut wanted := file.wanted.clone()
	mut pending := file.pending_switch
	if pending == none {
		if legacy := file.pending_model {
			mut index := -1
			for i, c in wanted {
				if c.id == legacy {
					index = i
					break
				}
			}
			if index >= 0 {
				selected := wanted[index].clone()
				wanted.delete(index)
				if value := model.model {
					wanted << AgentConfigChoice{ id: legacy.clone(), value: value.clone() }
				}
				catalog := common.ports.catalog_cached(model.provider.clone(), common.paths.project_root.clone())
				mut candidate := ?AgentConfigValue(none)
				for option in catalog.config {
					if option.category == ?string('model') {
						for v in option.values {
							if v.value == selected.value { candidate = v.clone() }
						}
					}
				}
				options := catalog.thought_levels[selected.value] or { []AgentConfigOption{} }
				pending = PendingModel{ model: selected, candidate: candidate, options: options.clone() }
			}
		}
	}
	pending_value := OptionalValue[PendingModel]{ value: pending }
	complete_pending := retain_service_tier(&pending_value, common, model.provider.clone(), &wanted)
	mut touched := ?arc.Arc[StringSet](none)
	if value := file.touched { touched = arc.new(value.clone()) }
	task := arc.new(Task{ id: model.id.clone(), common: common_owner, state: TaskState{ task: model, session_id: file.session_id, history: history, wanted: wanted, pending_model: complete_pending, before: arc.new(Snapshot{ files: file.before.clone() }), saved: file.saved, touched: touched, pending_rollback: file.pending_rollback, title_renamed: file.title_renamed, ephemeral: file.ephemeral, pending_native_fork: file.pending_native_fork }, live: TaskLive{}, control: TaskControl{ adopting_replay: adopt }, pending: PermissionState{}, streaming: StreamingState{}, file: SavedFile{}, self_ref: TaskWeak{}, network_poke: chan bool{cap: 1} })
	data := task.get()
	lock data.self_ref {
		data.self_ref.value = task.downgrade()
	}
	return task
}

fn write_file(path string, bytes []u8) ! {
	dir := os.dir(path)
	if dir != '' { os.mkdir_all(dir) or { return err } }
	name := os.file_name(path)
	dot := name.last_index('.') or { -1 }
	temp := if dot > 0 {
		path[..path.len - name.len + dot] + '.json.tmp'
	} else {
		path + '.json.tmp'
	}
	os.write_file_array(temp, bytes) or { return err }
	os.mv(temp, path.clone()) or { return err }
	$if test {
		record_file_write(path.clone())
	}
}

fn retain_service_tier(source &OptionalValue[PendingModel], common &Shared, provider string, wanted &[]AgentConfigChoice) ?PendingModel {
	if previous := source.value {
		mut value := previous.clone()
		if value.retained_service_tier == none {
			if spec := common.spec(provider) {
				if spec.driver == .codex {
					for choice in wanted {
						if choice.id == 'service_tier' {
							value.retained_service_tier = choice.clone()
							break
						}
					}
				}
			}
		}
		return value
	}
	return none
}
