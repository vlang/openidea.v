// Typed contract for all source HostApi methods. Imported DTOs reuse the existing native plugin API.
module pluginruntime

import pluginapi
import withost
import time

pub enum SubjectKind {
	installed
	linked
	project
}

pub struct GrantSubject implements IClone {
pub:
	kind     SubjectKind
	identity string
}

pub struct VersionedText implements IClone {
pub:
	version u64
	text    string
}

pub struct ByteRead implements IClone {
pub:
	bytes []u8
	eof   bool
}

pub interface HostApi {
	database_upsert(root &string, source withost.DataSource) !
	database_remove(root &string, id &string) !
	database_sources(root &string) ![]string
	database_credential(root &string, id &string, password string) !
	database_connect(root &string, client &string, id &string, cancel &pluginapi.CancellationToken, timeout time.Duration) !
	lsp_request(root &string, server &string, method &string, params ?string, notify bool, cancel &pluginapi.CancellationToken, timeout time.Duration) !string
	build_dependencies(root &string, module_name ?string) ![]withost.DependencyNode
	mcp_stdio_command(client &string) ?[]string
	extension_contributions(point &string) ![]Pair
	register_run_target(root &string, target withost.RunTarget, generation ?u64) !
	unregister_run_target(root &string, id &string)
	start_run(client &string, config &string, args []string, options pluginapi.RunStartOptions, cancel &pluginapi.CancellationToken, timeout time.Duration) !string
	open_terminal_session(client &string, key string, title string, cmd pluginapi.ProcessCommand, cwd ?string, cancel &pluginapi.CancellationToken, timeout time.Duration) !string
	write_terminal(client &string, key &string, text string, cancel &pluginapi.CancellationToken, timeout time.Duration) !
	open_content_tab(client &string, tab pluginapi.ContentTab, cancel &pluginapi.CancellationToken, timeout time.Duration) !
	open_diff(client &string, diff pluginapi.FileDiff, file_name ?string) !
	reply_content_tab(client &string, request &string, reply pluginapi.ContentReply) !
	open_editors(client &string) ![]pluginapi.OpenEditor
	editor_open(client &string, path &string, selection ?pluginapi.Range) !
	editor_ranges(client &string, path &string, ranges []pluginapi.Range, reveal bool) !
	search_text(client ?string, root &string, query pluginapi.TextQuery, limit u32, cancel &pluginapi.CancellationToken, deadline i64) !pluginapi.TextSearch
	problems(client &string, path ?string) ![]withost.FileProblems
	decorations(path ?string, set &string, items []pluginapi.Decoration) !
	file_decorations(path ?string, set &string, item ?pluginapi.FileDecoration) !
	file_icon_decorations(set &string, items []Pair) !
	fork_agent_session(client &string, agent &string, session_id &string, cwd &string) !string
	vcs_log(root &string, path ?string, limit u32, cancel &pluginapi.CancellationToken) ![]pluginapi.CommitInfo
	vcs_blame(client ?string, root &string, path &string) ![]pluginapi.BlameLine
	vcs_diff(root &string, path ?string, against ?string, cancel &pluginapi.CancellationToken) !Optional[string]
	notify(client ?string, level pluginapi.NotificationLevel, title string, body string, actions []pluginapi.NotificationAction) !
	notify_project(root &string, level pluginapi.NotificationLevel, title string, body string, actions []pluginapi.NotificationAction) !
	copy_to_clipboard(client ?string, text string) !
	read_clipboard(client &string, cancel &pluginapi.CancellationToken) !pluginapi.ClipboardContent
	open_url(client ?string, url string) !
	open_project(client ?string, path string, new_window bool) !
	ask(client ?string, prompt pluginapi.Prompt, cancel &pluginapi.CancellationToken) !Optional[[]string]
	reveal_view(client ?string, view &string) !
	open_settings(client ?string, target SettingsTarget) !
	owns_command(id &string) bool
	execute_command(invocation &withost.Invocation, id &string, arg ?string, cancel &pluginapi.CancellationToken, timeout time.Duration) !Optional[string]
	output_write(channel &string, text ?string) !
	output_reveal(client &string, channel &string) !
	require_api(what &string, minor u64) !
	status_item(id &string, item ?pluginapi.StatusItem)
	check_status_menu(menu &[]pluginapi.StatusMenuEntry) !
	window_status_item(client &string, id &string, item ?pluginapi.StatusItem) !
	console_rules(rules []pluginapi.ConsoleRule) !
	set_context(client ?string, key &string, value ?string) !
	projects() []string
	member_roots(root &string) []string
	symbols(root &string, query &string, limit int, cancel &pluginapi.CancellationToken, deadline i64) ![]pluginapi.SymbolInfo
	buffer_text(path &string) ?string
	document(path &string) ?VersionedText
	apply_edits(client ?string, path &string, version u64, edits []pluginapi.TextEdit) !u64
	storage_get(key &string) !Optional[string]
	storage_set(key &string, value ?string) !
	storage_keys(prefix &string) ![]string
	vcs_status(root &string) !Optional[pluginapi.RepositoryStatus]
	vcs_remotes(root &string) ![]Pair
	vcs_roots(root &string) ![]string
	vcs_repository_at(root &string, path &string) !Optional[pluginapi.RepositoryInfo]
	vcs_fetch(root &string, cancel &pluginapi.CancellationToken) !
	pending_commit(client ?string, cancel &pluginapi.CancellationToken) !Optional[pluginapi.CommitDraft]
	set_commit_message(client ?string, revision u64, message string) !
	find_files(root &string, glob &string, limit int) ![]string
	publish_diagnostics(path &string, items []withost.CoreDiagnostic) !
	fetch(request pluginapi.HttpRequest, cancel &pluginapi.CancellationToken) !pluginapi.HttpResponse
	fetch_stream(request pluginapi.HttpRequest, cancel &pluginapi.CancellationToken) !pluginapi.HttpStreamHead
	http_stream_read(id u64, max int, timeout time.Duration, cancel &pluginapi.CancellationToken) !ByteRead
	http_stream_close(id u64)
	websocket_connect(root &string, request pluginapi.WebSocketRequest, timeout time.Duration) !u64
	websocket_send(connection u64, bytes []u8) !
	websocket_drain(connection u64, limit int) !pluginapi.WebSocketBatch
	websocket_close(connection u64)
	net_ask(subject &GrantSubject, client ?string, host &string, cancel &pluginapi.CancellationToken) !Optional[bool]
	secret_is_set(name &string) bool
	secret_set(name &string, value ?string) !
	begin_loopback(client &string, path &string) !VersionedText
	wait_loopback(id u64, timeout time.Duration, cancel &pluginapi.CancellationToken) !Optional[string]
	close_loopback(id u64)
	ipc_connect(name &string, cancel &pluginapi.CancellationToken, timeout time.Duration) !u64
	ipc_write(id u64, bytes []u8, cancel &pluginapi.CancellationToken, timeout time.Duration) !
	ipc_read(id u64, max int, timeout time.Duration, cancel &pluginapi.CancellationToken) ![]u8
	ipc_close(id u64)
	run_process(cmd pluginapi.ProcessCommand, cwd ?string, stdin ?string, cancel &pluginapi.CancellationToken, timeout time.Duration) !pluginapi.ProcessOutput
	run_process_with_options(cmd pluginapi.ProcessCommand, cwd ?string, stdin ?string, cancel &pluginapi.CancellationToken, timeout time.Duration, options ?pluginapi.ProcessOptions) !pluginapi.ProcessOutput
	subscribe(kind pluginapi.EventKind)
	subscribe_paths_with_options(kind &string, globs []string, debounce_ms ?u32) !
	project_generation(root &string) !u64
	unsubscribe(kind &string)
	start_process(cmd pluginapi.ProcessCommand, cwd ?string, client ?string) !u64
	start_process_stream(cmd pluginapi.ProcessCommand, cwd ?string, client ?string, options ?pluginapi.ProcessOptions) !u64
	poll_process(id u64, max int) !pluginapi.ProcessChunk
	write_process(id u64, text &string, cancel &pluginapi.CancellationToken, timeout time.Duration) !
	close_process_stdin(id u64) !
	kill_process(id u64) !
	release_process(id u64)
	wait_process(id u64, max int, timeout time.Duration, cancel &pluginapi.CancellationToken) !pluginapi.ProcessChunk
	task_begin(client ?string, title string, cancellable bool, cancel pluginapi.CancellationToken) u64
	task_report(id u64, done u32, total ?u32, message ?string)
	task_cancelled(id u64) bool
	task_end(id u64)
	refresh_view(view &string)
	post_view_message(view &string, message string) !
	open_terminal(client ?string, title string, program &string, args []string, cwd ?string) !
	open_location(client ?string, path &string, line u32, column u32) !
	open_log_tab(client &string, key string, title string, log ServiceLog) !
	locale() string
	setting(root ?string, key &string) ?string
	read_text_file(real &string, max int) !string
	plugin_dir() !string
	install_dir() !string
	write_text_file(real &string, text &string) !
	write_bytes_file(real &string, bytes &[]u8) !
}

pub interface ProjectsHost {
	projects() []string
	innermost_project_root(roots []string, path &string) ?string
}

pub interface PathSubscriptionHost {
	subscribe_paths_with_options(kind &string, globs []string, debounce_ms ?u32) !
}

pub interface RuntimeHost {
	task_end(id u64)
}

// The source's trait defaults remain executable policies.
pub fn host_project_of(host ProjectsHost, path &string) ?string {
	roots := host.projects()
	// The imported sandbox helper must resolve real roots and reject paths whose
	// lexical form is unsafe to resolve, including outside network paths.
	return host.innermost_project_root(roots, path)
}

pub fn host_subscribe_paths(host PathSubscriptionHost, kind &string, globs []string) ! {
	host.subscribe_paths_with_options(kind, globs, none) or { return err }
}

pub fn host_watch_paths(_client &string, _project &string, _paths []string) ! {
	return error('watching paths is unavailable here')
}
