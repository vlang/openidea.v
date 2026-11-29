module agentmanager

fn builtin_commands(provider string, common &Shared) []AgentCommand {
	return match provider {
		'codex' { common.ports.codex_builtin_commands() }
		'opencode' {
			[AgentCommand{ name: 'compact', description: 'compact the conversation', source: .command }]
		}
		else { []AgentCommand{} }
	}
}

pub fn (manager &AgentManager) set_memory_overrides(id string, overrides AgentMemoryOverrides) !AgentTask {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut entries := map[string]AgentMemoryMode{}
	for key, value in overrides.entries {
		cleaned := key.trim_space()
		if cleaned != '' { entries[cleaned] = value }
	}
	cleaned := AgentMemoryOverrides{ auto_memory: overrides.auto_memory, entries: entries }
	mut next := ?AgentMemoryOverrides(none)
	if !cleaned.is_empty() { next = cleaned.clone() }
	mut changed := false
	mut busy := false
	mut background := false
	mut out := AgentTask{}
	lock task.state {
		if task.state.task.status == .archived { return error('the task is archived') }
		changed = task.state.task.memory_overrides != next
		if changed {
			task.state.task.memory_overrides = next
			task.state.task.updated_ms = now_ms()
		}
		busy = task.state.busy
		background = task.state.background_tasks.len > 0
		out = task.state.task.clone()
	}
	if changed {
		task.persist()
		task.emit_task()
		if busy || background || task.pending_permissions() {
			task.set_flag(.memory_reload_pending, true)
		} else {
			task.recycle_resumable_session()
		}
	}
	return out
}

pub fn (manager &AgentManager) notify_mcp_servers_changed() {
	for owner in manager.handles() {
		task := owner.get()
		mut archived := false
		mut busy := false
		mut background := false
		rlock task.state {
			archived = task.state.task.status == .archived
			busy = task.state.busy
			background = task.state.background_tasks.len > 0
		}
		if archived { continue }
		if busy || background || task.pending_permissions() {
			task.set_flag(.mcp_reload_pending, true)
		} else {
			task.recycle_resumable_session()
		}
	}
}

pub fn (manager &AgentManager) set_mcp_overrides(id string, overrides map[string]bool) !AgentTask {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut cleaned := map[string]bool{}
	for key, value in overrides {
		name := key.trim_space()
		if name != '' { cleaned[name] = value }
	}
	mut changed := false
	mut busy := false
	mut background := false
	mut out := AgentTask{}
	lock task.state {
		if task.state.task.status == .archived { return error('the task is archived') }
		changed = task.state.task.mcp_overrides != cleaned
		if changed {
			task.state.task.mcp_overrides = cleaned
			task.state.task.updated_ms = now_ms()
		}
		busy = task.state.busy
		background = task.state.background_tasks.len > 0
		out = task.state.snapshot()
	}
	if changed {
		task.persist()
		task.emit_task()
		if busy || background || task.pending_permissions() {
			task.set_flag(.mcp_reload_pending, true)
		} else {
			task.recycle_resumable_session()
		}
	}
	return out
}

pub fn (manager &AgentManager) set_skill_overrides(id string, overrides map[string]AgentSkillMode) !AgentTask {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut cleaned := map[string]AgentSkillMode{}
	for key, value in overrides {
		name := key.trim_space()
		if name != '' { cleaned[name] = value }
	}
	mut changed := false
	mut busy := false
	mut background := false
	mut out := AgentTask{}
	lock task.state {
		if task.state.task.status == .archived { return error('the task is archived') }
		changed = task.state.task.skill_overrides != cleaned
		if changed {
			task.state.task.skill_overrides = cleaned
			task.state.task.updated_ms = now_ms()
		}
		busy = task.state.busy
		background = task.state.background_tasks.len > 0
		out = task.state.task.clone()
	}
	if changed {
		task.persist()
		task.emit_task()
		if busy || background || task.pending_permissions() {
			task.set_flag(.skills_reload_pending, true)
		} else {
			task.recycle_resumable_session()
		}
	}
	return out
}
