module projecthost

import os
import sync.arc
import lspmanager

pub struct LspObserver implements IClone, Drop {
	manager lspmanager.LspManager
}

pub fn new_lsp_observer(project &Project) LspObserver {
	return LspObserver{ manager: project.cell.get().lsp.clone() }
}

pub fn (observer &LspObserver) clone() LspObserver {
	return LspObserver{ manager: observer.manager.clone() }
}

pub fn (mut observer LspObserver) drop() { observer.manager.drop() }

pub fn (observer &LspObserver) opened(info &DocumentInfo) {
	if info.large { return }
	if info.uri.len > 0 {
		observer.manager.did_open_virtual(info.id, info.uri[0].clone(), info.language.clone(), info.version, info.text.clone())
	} else {
		observer.manager.did_open(info.id, info.path.clone(), info.language.clone(), info.version, info.text.clone())
	}
}

pub fn (observer &LspObserver) changed(doc u64, _ &string, version u32, changes &[]AppliedChange, full_text fn () string) {
	mut edits := []lspmanager.AppliedChange{}
	for change in changes {
		edits << lspmanager.AppliedChange{ range: lspmanager.Range{ start: lspmanager.Pos{ line: int(change.start_line), col: int(change.start_column) }, end: lspmanager.Pos{ line: int(change.end_line), col: int(change.end_column) } }, text: change.text.clone() }
	}
	observer.manager.did_change(doc, version, &edits, full_text)
}

pub fn (observer &LspObserver) saved(doc u64, _ &string, text &string) {
	observer.manager.did_save(doc, text.clone())
}

pub fn (observer &LspObserver) closed(doc u64, _ &string) { observer.manager.did_close(doc) }

pub struct NotebookLspObserver implements IClone {
	hooks ProjectHooks
}

pub fn new_notebook_lsp_observer(project &Project) NotebookLspObserver {
	return NotebookLspObserver{ hooks: project.hooks() }
}

pub fn (observer &NotebookLspObserver) changed(path &string, cells &[]NotebookCell) {
	mut project := observer.hooks.upgrade() or { return }
	defer { project.drop() }
	mut code := []NotebookCell{}
	for cell in cells { if cell.cell_type == 'code' { code << cell.clone() } }
	project.ignored(EngineRequest{ op: .lsp_notebook_sync, root: project.root(), window: project.window(), path: path.clone(), name: 'python', cells: code })
}

pub fn (observer &NotebookLspObserver) closed(path &string) {
	mut project := observer.hooks.upgrade() or { return }
	defer { project.drop() }
	project.ignored(EngineRequest{ op: .lsp_notebook_close, root: project.root(), window: project.window(), path: path.clone() })
}

pub struct SyntaxObserver implements IClone {
	hooks ProjectHooks
}

pub fn new_syntax_observer(project &Project) SyntaxObserver {
	return SyntaxObserver{ hooks: project.hooks() }
}

pub fn (observer &SyntaxObserver) opened(info &DocumentInfo) {
	if info.large { return }
	mut project := observer.hooks.upgrade() or { return }
	defer { project.drop() }
	project.ignored(EngineRequest{ op: .syntax_open, root: project.root(), window: project.window(), document: info.clone() })
}

pub fn (observer &SyntaxObserver) edited(doc u64, version u32, edits &[]ByteEdit) {
	mut project := observer.hooks.upgrade() or { return }
	defer { project.drop() }
	project.ignored(EngineRequest{ op: .syntax_edit, root: project.root(), window: project.window(), number: doc, second_number: version, edits: edits.clone() })
}

pub fn (observer &SyntaxObserver) closed(doc u64, _ &string) {
	mut project := observer.hooks.upgrade() or { return }
	defer { project.drop() }
	project.ignored(EngineRequest{ op: .syntax_close, root: project.root(), window: project.window(), number: doc })
}

struct HistoryCell implements Drop {
	hooks  ProjectHooks
	edited chan map[u64]bool
}

pub struct HistoryObserver implements IClone, Drop {
	cell arc.Arc[HistoryCell]
}

pub fn new_history_observer(project &Project) HistoryObserver {
	edited := chan map[u64]bool{cap: 1}
	edited <- map[u64]bool{}
	return HistoryObserver{ cell: arc.new(HistoryCell{ hooks: project.hooks(), edited: edited }) }
}

pub fn (observer &HistoryObserver) clone() HistoryObserver {
	return HistoryObserver{ cell: observer.cell.clone() }
}

pub fn (mut observer HistoryObserver) drop() { observer.cell.drop() }

fn (mut cell HistoryCell) drop() {
	edited := <-cell.edited
	drop_owned(edited)
	cell.edited.close()
	cell.hooks.drop()
}

pub fn (observer &HistoryObserver) changed(doc u64, path &string, _ u32, _ &[]AppliedChange, _ fn () string) {
	mut edited := <-observer.cell.get().edited
	first := doc !in edited
	edited[doc] = true
	observer.cell.get().edited <- edited
	if !first { return }
	mut project := observer.cell.get().hooks.upgrade() or { return }
	defer { project.drop() }
	project.ignored(EngineRequest{ op: .history_original, root: project.root(), window: project.window(), path: path.clone() })
}

pub fn (observer &HistoryObserver) saved(_ u64, path &string, text &string) {
	mut project := observer.cell.get().hooks.upgrade() or { return }
	defer { project.drop() }
	project.ignored(EngineRequest{ op: .history_record, root: project.root(), window: project.window(), path: path.clone(), text: text.clone(), name: 'Saved' })
}

pub fn (observer &HistoryObserver) closed(doc u64, _ &string) {
	mut edited := <-observer.cell.get().edited
	edited.delete(doc)
	observer.cell.get().edited <- edited
}

pub struct DeployObserver implements IClone {
	hooks ProjectHooks
}

pub fn new_deploy_observer(project &Project) DeployObserver {
	return DeployObserver{ hooks: project.hooks() }
}

pub fn (observer &DeployObserver) saved(_ u64, path &string, _ &string) {
	mut project := observer.hooks.upgrade() or { return }
	defer { project.drop() }
	if !project.is_trusted() { return }
	spawn upload_saved(project.clone(), path.clone())
}

fn upload_saved(project Project, path string) {
	settings := project.settings().clone()
	result := project.cell.get().services.deployment(false, &project.cell.get().root, &[path.clone()], &settings) or {
		notify_transfer(&project, 'Upload', &path, TransferReport{}, &[err.msg()])
		return
	}
	if result.applicable { notify_transfer(&project, 'Upload', &path, result, &[]string{}) }
}

fn delete_deployed(project Project, removed []string) { spawn delete_worker(project, removed) }

fn delete_worker(project Project, removed []string) {
	settings := project.settings().clone()
	first := if removed.len > 0 { removed[0].clone() } else { ''.to_owned() }
	result := project.cell.get().services.deployment(true, &project.cell.get().root, &removed, &settings) or {
		notify_transfer(&project, 'Delete on server', &first, TransferReport{}, &[err.msg()])
		return
	}
	if result.applicable {
		notify_transfer(&project, 'Delete on server', &first, result, &[]string{})
	}
}

fn notify_transfer(project &Project, what string, path &string, report TransferReport, failure &[]string) {
	if failure.len == 0 && report.errors.len == 0 { return }
	mut errors := []string{}
	for item in report.errors { errors << '${item.path}: ${item.message}' }
	body := if failure.len > 0 { failure[0].clone() } else { errors.join('\n') }
	name := os.file_name(path.clone())
	project.cell.get().services.emit(&Event{ kind: .notify, root: project.root(), window: project.window(), level: .error, title: '${what} failed: ${name}', body: [body] })
}

pub fn new_agent_env_secrets(services Services, window string) AgentEnvSecrets {
	return AgentEnvSecrets{ services: services, window: window, told: arc.new_atomic(false) }
}

pub fn (secrets &AgentEnvSecrets) clone() AgentEnvSecrets {
	return AgentEnvSecrets{ services: secrets.services.clone(), window: secrets.window.clone(), told: secrets.told.clone() }
}

pub fn (mut secrets AgentEnvSecrets) drop() {
	secrets.told.drop()
	secrets.window = ''.to_owned()
	secrets.services = Services{}
}

pub fn (secrets &AgentEnvSecrets) get(key &string) ?string {
	return secrets.services.secret_get(key)
}

pub fn (secrets &AgentEnvSecrets) set(key &string, value &string) ! {
	local := secrets.services.secret_set(key, value) or { return err }
	if local && !secrets.told.swap(true) {
		secrets.services.emit(&Event{ kind: .notify, window: secrets.window.clone(), level: .warning, title: 'Agent environment secrets kept locally', body: ['The native secret store used an owner-only local file.'] })
	}
}

pub fn (secrets &AgentEnvSecrets) delete(key &string) { secrets.services.secret_delete(key) }

pub fn (secrets &AgentEnvSecrets) keys(prefix &string) []string {
	return secrets.services.secret_keys(prefix)
}

pub fn (hooks &ProjectHooks) agent_security() string {
	mut project := hooks.upgrade() or { return ''.to_owned() }
	defer { project.drop() }
	return project.settings().agent_security.clone()
}

pub fn (hooks &ProjectHooks) env_secrets() ?AgentEnvSecrets {
	mut project := hooks.upgrade() or { return none }
	defer { project.drop() }
	state := <-project.cell.get().state
	if state.agent_env_secrets.len == 0 {
		project.cell.get().state <- state
		return none
	}
	secrets := state.agent_env_secrets[0].clone()
	project.cell.get().state <- state
	return secrets
}

pub fn (hooks &ProjectHooks) workspace_roots() []string {
	mut project := hooks.upgrade() or { return []string{} }
	defer { project.drop() }
	mut roots := [project.root()]
	roots << project.cell.get().services.trusted_attachments(&project.cell.get().root)
	return roots.clone()
}

pub fn (hooks &ProjectHooks) git_executable() ?string {
	mut project := hooks.upgrade() or { return none }
	defer { project.drop() }
	return project.git_executable()
}

pub fn (hooks &ProjectHooks) git_enabled() bool {
	mut project := hooks.upgrade() or { return false }
	defer { project.drop() }
	return project.git_enabled()
}

pub fn (hooks &ProjectHooks) new_task_approvals() string {
	mut project := hooks.upgrade() or { return ''.to_owned() }
	defer { project.drop() }
	return project.settings().new_task_approvals.clone()
}

pub fn (hooks &ProjectHooks) recovery_settings() (u64, bool) {
	mut project := hooks.upgrade() or { return u64(0), false }
	defer { project.drop() }
	settings := project.settings()
	return settings.network_retry_window, settings.resume_interrupted
}

pub fn (hooks &ProjectHooks) skills_policy() SkillsPolicy {
	mut project := hooks.upgrade() or { return SkillsPolicy{} }
	defer { project.drop() }
	settings := project.settings()
	trusted := project.cell.get().services.trusted(&project.cell.get().root) or { false }
	return SkillsPolicy{ user: settings.global_skill_policy.clone(), workspace: settings.project_skill_policy.clone(), workspace_trusted: trusted, workspace_roots: project.cell.get().services.workspace_skill_roots(&project.cell.get().root), plugin_dirs: project.cell.get().services.plugin_skill_dirs(&project.cell.get().root, trusted) }
}

pub fn (hooks &ProjectHooks) memory_policy() MemoryPolicy {
	mut project := hooks.upgrade() or { return MemoryPolicy{} }
	defer { project.drop() }
	settings := project.settings()
	trusted := project.cell.get().services.trusted(&project.cell.get().root) or { false }
	return MemoryPolicy{ user: settings.global_memory_policy.clone(), workspace: settings.project_memory_policy.clone(), workspace_trusted: trusted, workspace_roots: project.cell.get().services.workspace_skill_roots(&project.cell.get().root) }
}

pub fn (hooks &ProjectHooks) session_mcp_servers() !EngineReply {
	mut project := hooks.upgrade() or { return unavailable('project is closed') }
	defer { project.drop() }
	return project.operation(EngineRequest{ op: .session_mcp_servers, root: project.root(), window: project.window(), settings: project.settings() }) or { return err }
}

pub fn (hooks &ProjectHooks) mcp_executable() !EngineReply {
	mut project := hooks.upgrade() or { return unavailable('project is closed') }
	defer { project.drop() }
	return project.operation(EngineRequest{ op: .mcp_executable, root: project.root(), window: project.window() }) or { return err }
}
