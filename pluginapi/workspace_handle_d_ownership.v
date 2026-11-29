module pluginapi

import sync.arc
import time

// Rust Arc<dyn PluginWorkspace> becomes an Arc-owned native V interface.
pub interface PluginWorkspace {
	database_host() ?Host
	projects() []string
	member_roots(root &string) []string
	project_of(window &string) ?string
	project_windows(root &string) []string
	trusted(root &string) bool
	git_enabled(root &string) bool
	git_executable(root &string) ?string
	buffer_text(path &string) ?string
	buffer_text_in(scope &Scope, path &string) ?string
	document(path &string) ?Document
	document_in(client &string, path &string) ?Document
	buffer_dirty(path &string) bool
	indexed_files(root &string, matcher &GlobMatcher, limit int) ?[]string
	open_editors(client &string) ![]OpenEditor
	run_configuration(client &string, plugin &string, config_id &string) !RunConfig
	fork_agent_session(client &string, agent &string, session &string, cwd &string) !string
	apply_edits(path &string, version u64, edits &[]TextEdit, background bool) !u64
	search_text(scope &Scope, root &string, query TextQuery, limit u32, cancel &CancellationToken) !TextSearch
	problems(client &string, path &Scope) ![]FileProblems
	symbols(root &string, query &string, limit int, cancel &CancellationToken, until i64) ![]SymbolInfo
	lsp_request(root &string, server &string, method &string, params &Scope, notify bool, cancel &CancellationToken, timeout time.Duration) !string
	build_graph(root &string) !BuildGraph
	repositories(root &string) ![]Repository
	publish_diagnostics(source &string, path &string, items []Diagnostic) !
	vcs_encoding(path &string) string
	plugin_settings(plugin &string, root &Scope) map[string]string
}

struct WorkspaceCell {
	workspace PluginWorkspace
}

pub struct WorkspaceHandle implements IClone, Drop {
	cell arc.Arc[WorkspaceCell]
}

pub fn plugin_workspace(workspace PluginWorkspace) WorkspaceHandle {
	return WorkspaceHandle{ cell: arc.new(WorkspaceCell{ workspace: workspace }) }
}

pub fn (h &WorkspaceHandle) clone() WorkspaceHandle {
	return WorkspaceHandle{ cell: h.cell.clone() }
}

pub fn (mut h WorkspaceHandle) drop() { h.cell.drop() }

pub fn (h &WorkspaceHandle) database_host() ?Host { return h.cell.get().workspace.database_host() }

pub fn (h &WorkspaceHandle) projects() []string { return h.cell.get().workspace.projects() }

pub fn (h &WorkspaceHandle) member_roots(root &string) []string {
	return h.cell.get().workspace.member_roots(root)
}

pub fn (h &WorkspaceHandle) project_of(window &string) ?string {
	return h.cell.get().workspace.project_of(window)
}

pub fn (h &WorkspaceHandle) project_windows(root &string) []string {
	return h.cell.get().workspace.project_windows(root)
}

pub fn (h &WorkspaceHandle) trusted(root &string) bool {
	return h.cell.get().workspace.trusted(root)
}

pub fn (h &WorkspaceHandle) git_enabled(root &string) bool {
	return h.cell.get().workspace.git_enabled(root)
}

pub fn (h &WorkspaceHandle) git_executable(root &string) ?string {
	return h.cell.get().workspace.git_executable(root)
}

pub fn (h &WorkspaceHandle) buffer_text(path &string) ?string {
	return h.cell.get().workspace.buffer_text(path)
}

pub fn (h &WorkspaceHandle) buffer_text_in(scope &Scope, path &string) ?string {
	return h.cell.get().workspace.buffer_text_in(scope, path)
}

pub fn (h &WorkspaceHandle) document(path &string) ?Document {
	return h.cell.get().workspace.document(path)
}

pub fn (h &WorkspaceHandle) document_in(client &string, path &string) ?Document {
	return h.cell.get().workspace.document_in(client, path)
}

pub fn (h &WorkspaceHandle) buffer_dirty(path &string) bool {
	return h.cell.get().workspace.buffer_dirty(path)
}

pub fn (h &WorkspaceHandle) indexed_files(root &string, matcher &GlobMatcher, limit int) ?[]string {
	return h.cell.get().workspace.indexed_files(root, matcher, limit)
}

pub fn (h &WorkspaceHandle) open_editors(client &string) ![]OpenEditor {
	return h.cell.get().workspace.open_editors(client)
}

pub fn (h &WorkspaceHandle) run_configuration(client &string, plugin &string, config_id &string) !RunConfig {
	return h.cell.get().workspace.run_configuration(client, plugin, config_id)
}

pub fn (h &WorkspaceHandle) fork_agent_session(client &string, agent &string, session &string, cwd &string) !string {
	return h.cell.get().workspace.fork_agent_session(client, agent, session, cwd)
}

pub fn (h &WorkspaceHandle) apply_edits(path &string, version u64, edits &[]TextEdit, background bool) !u64 {
	return h.cell.get().workspace.apply_edits(path, version, edits, background)
}

pub fn (h &WorkspaceHandle) search_text(scope &Scope, root &string, query TextQuery, limit u32, cancel &CancellationToken) !TextSearch {
	return h.cell.get().workspace.search_text(scope, root, query, limit, cancel)
}

pub fn (h &WorkspaceHandle) problems(client &string, path &Scope) ![]FileProblems {
	return h.cell.get().workspace.problems(client, path)
}

pub fn (h &WorkspaceHandle) symbols(root &string, query &string, limit int, cancel &CancellationToken, until i64) ![]SymbolInfo {
	return h.cell.get().workspace.symbols(root, query, limit, cancel, until)
}

pub fn (h &WorkspaceHandle) lsp_request(root &string, server &string, method &string, params &Scope, notify bool, cancel &CancellationToken, timeout time.Duration) !string {
	return h.cell.get().workspace.lsp_request(root, server, method, params, notify, cancel, timeout)
}

pub fn (h &WorkspaceHandle) build_graph(root &string) !BuildGraph {
	return h.cell.get().workspace.build_graph(root)
}

pub fn (h &WorkspaceHandle) repositories(root &string) ![]Repository {
	return h.cell.get().workspace.repositories(root)
}

pub fn (h &WorkspaceHandle) publish_diagnostics(source &string, path &string, items []Diagnostic) ! {
	h.cell.get().workspace.publish_diagnostics(source, path, items) or { return err }
}

pub fn (h &WorkspaceHandle) vcs_encoding(path &string) string {
	return h.cell.get().workspace.vcs_encoding(path)
}

pub fn (h &WorkspaceHandle) plugin_settings(plugin &string, root &Scope) map[string]string {
	return h.cell.get().workspace.plugin_settings(plugin, root)
}

fn (h &WorkspaceHandle) project_snapshots() []Project {
	mut host := h.database_host() or { return []Project{} }
	defer { host.drop() }
	mut state := <-host.cell.get().state
	defer { host.cell.get().state <- state }
	return clone_array_project(&state.projects)
}

fn clone_array_project(values &[]Project) []Project {
	mut out := []Project{}
	for value in *values { out << value.clone() }
	return out
}

// V interfaces have no inherited default bodies; these adapters are the Rust trait defaults.
pub fn workspace_default_buffer_text_in(workspace &PluginWorkspace, scope &Scope, path &string) ?string {
	_ = scope
	return workspace.buffer_text(path)
}

pub fn workspace_default_document_in(workspace &PluginWorkspace, client &string, path &string) ?Document {
	_ = client
	return workspace.document(path)
}
