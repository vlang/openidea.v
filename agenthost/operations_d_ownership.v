module agenthost

import agentmanager

pub fn agent_unsubscribe(host &Host, window &string, subscriber string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().unsubscribe(subscriber)
}

pub fn agent_set_command(host &Host, window &string, id string, command ?string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().set_builtin_command(id, command) or { return err }
}

pub fn agent_set_additional_args(host &Host, window &string, id string, args []string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().set_builtin_additional_args(id, args) or { return err }
}

pub fn agent_set_env(host &Host, window &string, id string, env map[string]string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().set_builtin_env(id, env) or { return err }
}

pub fn save_custom_agent(host &Host, window &string, input agentmanager.CustomAgentInput) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().save_custom_agent(input) or { return err }
}

pub fn remove_custom_agent(host &Host, window &string, id string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().remove_custom_agent(id) or { return err }
}

pub fn import_acp_agents(host &Host, window &string, text string) ![]agentmanager.AcpImportOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().import_acp_agents(text) or { return err }
}

pub fn agent_commands(host &Host, window &string, provider string, task ?string) ![]agentmanager.AgentCommand {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().commands(provider, task) or { return err }
}

pub fn agent_entries(host &Host, window &string, task string, subagent ?string) ![]agentmanager.AgentEntry {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().entries(task, subagent) or { return err }
}

pub fn agent_external_sessions(host &Host, window &string) ![]agentmanager.ExternalSession {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().external_sessions()
}

pub fn agent_import_session(host &Host, window &string, provider string, session_id string) !agentmanager.AgentTask {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().import_session(provider, session_id) or { return err }
}

pub fn agent_fork_session(host &Host, window &string, provider string, session_id string, cwd string) !agentmanager.AgentTask {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().fork_session(provider, session_id, cwd) or { return err }
}

pub fn agent_prompt(host &Host, window &string, task string, prompt agentmanager.AgentPrompt, now bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().prompt(task, prompt, now) or { return err }
}

pub fn agent_answer_question(host &Host, window &string, task string, question string, answer ?string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().answer_question(task, question, answer) or { return err }
}

pub fn agent_unqueue(host &Host, window &string, task string, queued string) !agentmanager.AgentQueued {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().unqueue(task, queued) or { return err }
}

pub fn agent_send_queued_now(host &Host, window &string, task string, queued string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().send_queued_now(task, queued) or { return err }
}

pub fn agent_set_config(host &Host, window &string, task string, option string, value string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().set_config(task, option, value) or { return err }
}

pub fn agent_fork(host &Host, window &string, task string, turns ?u32) !agentmanager.AgentTask {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().fork(task, turns) or { return err }
}

pub fn agent_rollback(host &Host, window &string, task string, turns u32, files bool) !agentmanager.OptionalValue[agentmanager.AgentPrompt] {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().rollback(task, turns, files) or { return err }
}

pub fn agent_probe(host &Host, window &string, provider string, refresh bool) !agentmanager.AgentProbe {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().probe(provider, refresh) or { return err }
}

pub fn agent_context_usage(host &Host, window &string, task string) !agentmanager.AgentContextUsage {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().context_usage(task) or { return err }
}

pub fn agent_cancel(host &Host, window &string, task string, subagent ?string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().cancel(task, subagent) or { return err }
}

pub fn agent_resume_task(host &Host, window &string, task string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().resume(task) or { return err }
}

pub fn agent_resume_all_interrupted(host &Host, window &string) ![]string {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().resume_all_interrupted() or { return err }
}

pub fn agent_dismiss_interrupted(host &Host, window &string, task string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().dismiss_interrupted(task) or { return err }
}

pub fn agent_mark_read(host &Host, window &string, task string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().mark_read(task) or { return err }
}

pub fn agent_set_recovery_window(host &Host, window &string, task string, minutes ?u32) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().set_recovery_window(task, minutes) or { return err }
}

pub fn agent_set_auto_resume_once(host &Host, window &string, tasks []string, enabled bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().set_auto_resume_once(tasks, enabled)
}

pub fn agent_poke_network(host &Host, window &string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().poke_network()
}

pub fn agent_reconcile_interrupted(host &Host, window &string) !agentmanager.AgentRecoveryReport {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().reconcile_interrupted()
}

pub fn agent_stop_background(host &Host, window &string, task string, background string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().stop_background(task, background) or { return err }
}

pub fn agent_respond(host &Host, window &string, task string, permission u32, option ?string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().respond(task, permission, option) or { return err }
}

pub fn agent_archive(host &Host, window &string, task string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().archive(task) or { return err }
}

pub fn agent_unarchive(host &Host, window &string, task string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().unarchive(task) or { return err }
}

pub fn agent_rename(host &Host, window &string, task string, title string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().rename(task, title) or { return err }
}

pub fn agent_delete(host &Host, window &string, task string, remove_worktree bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().delete(task, remove_worktree) or { return err }
}

pub fn agent_grouped_changes(host &Host, window &string, task string) !agentmanager.AgentChanges {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().grouped_changes(task) or { return err }
}

pub fn agent_base_text(host &Host, window &string, task string, path string, view ?agentmanager.AgentChangesView) !agentmanager.OptionalValue[string] {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().base_text(task, path, view or { agentmanager.AgentChangesView.since_start }) or { return err }
}

pub fn agent_rollback_changes(host &Host, window &string, task string, paths ?[]string, view ?agentmanager.AgentChangesView) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.cell.get().manager.get().rollback_changes(task, paths, view or { agentmanager.AgentChangesView.since_start }) or { return err }
}

pub fn agent_accept_changes(host &Host, window &string, task string, paths ?[]string) !agentmanager.AgentAcceptOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().accept_changes(task, paths) or { return err }
}

pub fn agent_set_mcp_overrides(host &Host, window &string, task string, overrides map[string]bool) !agentmanager.AgentTask {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().set_mcp_overrides(task, overrides) or { return err }
}

pub fn agent_set_skill_overrides(host &Host, window &string, task string, overrides map[string]agentmanager.AgentSkillMode) !agentmanager.AgentTask {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().set_skill_overrides(task, overrides) or { return err }
}

pub fn agent_set_memory_overrides(host &Host, window &string, task string, overrides agentmanager.AgentMemoryOverrides) !agentmanager.AgentTask {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().set_memory_overrides(task, overrides) or { return err }
}

pub fn agent_subscribe(host &Host, window &string, on_event AgentChannel, subscriber string) ![]agentmanager.AgentTask {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return p.cell.get().manager.get().subscribe_as(subscriber, fn [on_event] (event agentmanager.AgentEvent) {
		on_event(event) or {}
	})
}

pub fn agent_create(host &Host, window &string, request agentmanager.NewAgentTask) !agentmanager.AgentTask {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut updated := request
	requested := task_root_copy(&updated)
	updated.project_root = validate_project_root(host, &p.cell.get().config.root, requested) or { return err }
	return p.cell.get().manager.get().create(updated) or { return err }
}

pub fn agent_shell(host &Host, window &string, task string, command string, request u64) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	cancel := host.begin_request(request)
	defer { host.end_request(request) }
	p.cell.get().manager.get().run_shell(task, command, &cancel.inner) or { return err }
}

pub fn agent_changes(host &Host, window &string, task string, view ?agentmanager.AgentChangesView) ![]agentmanager.AgentChange {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	match view or { agentmanager.AgentChangesView.since_start } {
		.since_start { return p.cell.get().manager.get().changes(task) or { return err } }
		.group {
			group := p.cell.get().manager.get().grouped_changes(task) or { return err }
			return group.uncommitted.clone()
		}
		.last_turn { return p.cell.get().manager.get().turn_changes(task) or { return err } }
	}
}
