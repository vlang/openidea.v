module pluginruntime

import withost
import time

// The complete HostApi contract reuses rank 10's field-complete DTOs.
// Owned callbacks are retained by the actual withost.StoreData used by calls.
pub struct HostApi {
pub:
	callbacks withost.HostApi
}

pub fn (host &HostApi) notify(a0 &withost.MaybeString, a1 withost.NotificationLevel, a2 string, a3 string, a4 []withost.NotificationAction) ! {
	host.callbacks.notify(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) notify_project(a0 &string, a1 withost.NotificationLevel, a2 string, a3 string, a4 []withost.NotificationAction) ! {
	host.callbacks.notify_project(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) status_item(a0 &string, a1 ?withost.StatusItem) ! {
	host.callbacks.status_item(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) window_status_item(a0 &string, a1 &string, a2 ?withost.StatusItem) ! {
	host.callbacks.window_status_item(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) check_status_menu(a0 &[]withost.StatusMenuEntry) ! {
	host.callbacks.check_status_menu(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) console_rules(a0 []withost.ConsoleRule) ! {
	host.callbacks.console_rules(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) set_context(a0 &withost.MaybeString, a1 &string, a2 &withost.MaybeString) ! {
	host.callbacks.set_context(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) ask(a0 &withost.MaybeString, a1 withost.Prompt, a2 &withost.CancelToken) !withost.MaybeStrings {
	return host.callbacks.ask(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) net_ask(a0 &string, a1 &withost.MaybeString, a2 &string, a3 &withost.CancelToken) !withost.MaybeBool {
	return host.callbacks.net_ask(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) copy_to_clipboard(a0 &withost.MaybeString, a1 string) ! {
	host.callbacks.copy_to_clipboard(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) read_clipboard(a0 &string, a1 &withost.CancelToken) !withost.ClipboardContent {
	return host.callbacks.read_clipboard(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) open_url(a0 &withost.MaybeString, a1 string) ! {
	host.callbacks.open_url(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) locale() !string {
	return host.callbacks.locale(&host.callbacks.context) or { return err }
}

pub fn (host &HostApi) storage_get(a0 &string) !withost.MaybeString {
	return host.callbacks.storage_get(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) storage_set(a0 &string, a1 &withost.MaybeString) ! {
	host.callbacks.storage_set(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) storage_keys(a0 &string) ![]string {
	return host.callbacks.storage_keys(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) open_project(a0 &withost.MaybeString, a1 string, a2 bool) ! {
	host.callbacks.open_project(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) project_of(a0 &string) !withost.MaybeString {
	return host.callbacks.project_of(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) projects() ![]string {
	return host.callbacks.projects(&host.callbacks.context) or { return err }
}

pub fn (host &HostApi) project_generation(a0 &string) !u64 {
	return host.callbacks.project_generation(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) member_roots(a0 &string) ![]string {
	return host.callbacks.member_roots(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) search_text(a0 &withost.MaybeString, a1 &string, a2 withost.TextQuery, a3 u32, a4 &withost.CancelToken, a5 i64) !withost.TextSearch {
	return host.callbacks.search_text(&host.callbacks.context, a0, a1, a2, a3, a4, a5) or { return err }
}

pub fn (host &HostApi) buffer_text(a0 &string) !withost.MaybeString {
	return host.callbacks.buffer_text(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) document(a0 &string) !withost.MaybeDocument {
	return host.callbacks.document(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) find_files(a0 &string, a1 &string, a2 int) ![]string {
	return host.callbacks.find_files(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) symbols(a0 &string, a1 &string, a2 int, a3 &withost.CancelToken, a4 i64) ![]withost.SymbolInfo {
	return host.callbacks.symbols(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) write_text_file(a0 &string, a1 &string) ! {
	host.callbacks.write_text_file(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) write_bytes_file(a0 &string, a1 &[]u8) ! {
	host.callbacks.write_bytes_file(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) read_text_file(a0 &string, a1 int) !string {
	return host.callbacks.read_text_file(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) apply_edits(a0 &withost.MaybeString, a1 &string, a2 u64, a3 []withost.TextEdit) !u64 {
	return host.callbacks.apply_edits(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) open_editors(a0 &string) ![]withost.OpenEditor {
	return host.callbacks.open_editors(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) editor_open(a0 &string, a1 &string, a2 ?withost.Range) ! {
	host.callbacks.editor_open(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) editor_ranges(a0 &string, a1 &string, a2 []withost.Range, a3 bool) ! {
	host.callbacks.editor_ranges(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) vcs_log(a0 &string, a1 &withost.MaybeString, a2 int, a3 &withost.CancelToken) ![]withost.CommitInfo {
	return host.callbacks.vcs_log(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) vcs_blame(a0 &withost.MaybeString, a1 &string, a2 &string) ![]withost.BlameLine {
	return host.callbacks.vcs_blame(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) vcs_diff(a0 &string, a1 &withost.MaybeString, a2 &withost.MaybeString, a3 &withost.CancelToken) !withost.MaybeString {
	return host.callbacks.vcs_diff(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) vcs_status(a0 &string) !withost.MaybeRepositoryStatus {
	return host.callbacks.vcs_status(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) vcs_fetch(a0 &string, a1 &withost.CancelToken) ! {
	host.callbacks.vcs_fetch(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) vcs_remotes(a0 &string) ![]withost.Pair {
	return host.callbacks.vcs_remotes(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) vcs_roots(a0 &string) ![]string {
	return host.callbacks.vcs_roots(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) vcs_repository_at(a0 &string, a1 &string) !withost.MaybeRepositoryInfo {
	return host.callbacks.vcs_repository_at(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) build_dependencies(a0 &string, a1 &withost.MaybeString) ![]withost.DependencyNode {
	return host.callbacks.build_dependencies(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) pending_commit(a0 &withost.MaybeString, a1 &withost.CancelToken) !withost.MaybeCommitDraft {
	return host.callbacks.pending_commit(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) set_commit_message(a0 &withost.MaybeString, a1 u64, a2 string) ! {
	host.callbacks.set_commit_message(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) require_api(a0 &string, a1 int) ! {
	host.callbacks.require_api(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) subscribe(a0 &string) ! {
	host.callbacks.subscribe(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) subscribe_paths(a0 &string, a1 []string) ! {
	host.callbacks.subscribe_paths(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) subscribe_paths_with_options(a0 &string, a1 []string, a2 ?u32) ! {
	host.callbacks.subscribe_paths_with_options(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) unsubscribe(a0 &string) ! {
	host.callbacks.unsubscribe(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) watch_paths(a0 &string, a1 &string, a2 []string) ! {
	host.callbacks.watch_paths(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) task_begin(a0 &withost.MaybeString, a1 string, a2 bool, a3 withost.CancelToken) !u64 {
	return host.callbacks.task_begin(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) task_report(a0 u64, a1 u32, a2 ?u32, a3 ?string) ! {
	host.callbacks.task_report(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) task_cancelled(a0 u64) !bool {
	return host.callbacks.task_cancelled(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) task_end(a0 u64) ! {
	host.callbacks.task_end(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) problems(a0 &string, a1 &withost.MaybeString) ![]withost.FileProblems {
	return host.callbacks.problems(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) publish_diagnostics(a0 &string, a1 []withost.CoreDiagnostic) ! {
	host.callbacks.publish_diagnostics(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) fetch(a0 withost.HttpRequest, a1 &withost.CancelToken) !withost.HttpResponse {
	return host.callbacks.fetch(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) fetch_stream(a0 withost.HttpRequest, a1 &withost.CancelToken) !withost.HttpStreamHead {
	return host.callbacks.fetch_stream(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) websocket_connect(a0 &string, a1 withost.WebSocketRequest, a2 time.Duration) !u64 {
	return host.callbacks.websocket_connect(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) websocket_send(a0 u64, a1 []u8) ! {
	host.callbacks.websocket_send(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) websocket_drain(a0 u64, a1 int) !withost.WebSocketBatch {
	return host.callbacks.websocket_drain(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) websocket_close(a0 u64) ! {
	host.callbacks.websocket_close(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) http_stream_read(a0 u64, a1 int, a2 time.Duration, a3 &withost.CancelToken) !withost.BodyChunk {
	return host.callbacks.http_stream_read(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) http_stream_close(a0 u64) ! {
	host.callbacks.http_stream_close(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) secret_set(a0 &string, a1 &withost.MaybeString) ! {
	host.callbacks.secret_set(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) secret_is_set(a0 &string) !bool {
	return host.callbacks.secret_is_set(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) run_process(a0 withost.ProcessCommand, a1 &withost.MaybeString, a2 &withost.MaybeString, a3 &withost.CancelToken, a4 time.Duration) !withost.ProcessOutput {
	return host.callbacks.run_process(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) run_process_with_options(a0 withost.ProcessCommand, a1 &withost.MaybeString, a2 &withost.MaybeString, a3 &withost.CancelToken, a4 time.Duration, a5 ?withost.ProcessOptions) !withost.ProcessOutput {
	return host.callbacks.run_process_with_options(&host.callbacks.context, a0, a1, a2, a3, a4, a5) or { return err }
}

pub fn (host &HostApi) start_process(a0 withost.ProcessCommand, a1 &withost.MaybeString, a2 &withost.MaybeString) !u64 {
	return host.callbacks.start_process(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) start_process_stream(a0 withost.ProcessCommand, a1 &withost.MaybeString, a2 &withost.MaybeString, a3 ?withost.ProcessOptions) !u64 {
	return host.callbacks.start_process_stream(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) poll_process(a0 u64, a1 int) !withost.ProcessChunk {
	return host.callbacks.poll_process(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) wait_process(a0 u64, a1 int, a2 time.Duration, a3 &withost.CancelToken) !withost.ProcessChunk {
	return host.callbacks.wait_process(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) write_process(a0 u64, a1 &string, a2 &withost.CancelToken, a3 time.Duration) ! {
	host.callbacks.write_process(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) close_process_stdin(a0 u64) ! {
	host.callbacks.close_process_stdin(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) kill_process(a0 u64) ! {
	host.callbacks.kill_process(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) release_process(a0 u64) ! {
	host.callbacks.release_process(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) open_terminal_session(a0 &string, a1 string, a2 string, a3 withost.ProcessCommand, a4 &withost.MaybeString, a5 &withost.CancelToken, a6 time.Duration) !string {
	return host.callbacks.open_terminal_session(&host.callbacks.context, a0, a1, a2, a3, a4, a5, a6) or { return err }
}

pub fn (host &HostApi) write_terminal(a0 &string, a1 &string, a2 string, a3 &withost.CancelToken, a4 time.Duration) ! {
	host.callbacks.write_terminal(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) open_content_tab(a0 &string, a1 withost.ContentTab, a2 &withost.CancelToken, a3 time.Duration) ! {
	host.callbacks.open_content_tab(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) open_diff(a0 &string, a1 withost.FileDiff, a2 &withost.MaybeString) ! {
	host.callbacks.open_diff(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) reply_content_tab(a0 &string, a1 &string, a2 withost.ContentReply) ! {
	host.callbacks.reply_content_tab(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) refresh_view(a0 &string) ! {
	host.callbacks.refresh_view(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) reveal_view(a0 &withost.MaybeString, a1 &string) ! {
	host.callbacks.reveal_view(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) post_view_message(a0 &string, a1 string) ! {
	host.callbacks.post_view_message(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) open_terminal(a0 &withost.MaybeString, a1 string, a2 &string, a3 []string, a4 &withost.MaybeString) ! {
	host.callbacks.open_terminal(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) open_log_tab(a0 &string, a1 string, a2 string, a3 withost.ServiceLog) ! {
	host.callbacks.open_log_tab(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) open_location(a0 &withost.MaybeString, a1 &string, a2 u32, a3 u32) ! {
	host.callbacks.open_location(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) setting(a0 &withost.MaybeString, a1 &string) !withost.MaybeString {
	return host.callbacks.setting(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) open_settings(a0 &withost.MaybeString, a1 withost.SettingsTarget) ! {
	host.callbacks.open_settings(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) plugin_dir() !string {
	return host.callbacks.plugin_dir(&host.callbacks.context) or { return err }
}

pub fn (host &HostApi) install_dir() !string {
	return host.callbacks.install_dir(&host.callbacks.context) or { return err }
}

pub fn (host &HostApi) register_run_target(a0 &string, a1 withost.RunTarget, a2 ?u64) ! {
	host.callbacks.register_run_target(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) unregister_run_target(a0 &string, a1 &string) ! {
	host.callbacks.unregister_run_target(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) start_run(a0 &string, a1 &string, a2 []string, a3 withost.RunStartOptions, a4 &withost.CancelToken, a5 time.Duration) !string {
	return host.callbacks.start_run(&host.callbacks.context, a0, a1, a2, a3, a4, a5) or { return err }
}

pub fn (host &HostApi) ipc_connect(a0 &string, a1 &withost.CancelToken, a2 time.Duration) !u64 {
	return host.callbacks.ipc_connect(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) ipc_write(a0 u64, a1 []u8, a2 &withost.CancelToken, a3 time.Duration) ! {
	host.callbacks.ipc_write(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) ipc_read(a0 u64, a1 int, a2 time.Duration, a3 &withost.CancelToken) ![]u8 {
	return host.callbacks.ipc_read(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn (host &HostApi) ipc_close(a0 u64) ! {
	host.callbacks.ipc_close(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) owns_command(a0 &string) !bool {
	return host.callbacks.owns_command(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) execute_command(a0 &withost.Invocation, a1 &string, a2 &withost.MaybeString, a3 &withost.CancelToken, a4 time.Duration) !withost.MaybeString {
	return host.callbacks.execute_command(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) begin_loopback(a0 &string, a1 &string) !withost.LoopbackStart {
	return host.callbacks.begin_loopback(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) wait_loopback(a0 u64, a1 time.Duration, a2 &withost.CancelToken) !withost.MaybeString {
	return host.callbacks.wait_loopback(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) close_loopback(a0 u64) ! {
	host.callbacks.close_loopback(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) output_write(a0 &string, a1 &withost.MaybeString) ! {
	host.callbacks.output_write(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) output_reveal(a0 &string, a1 &string) ! {
	host.callbacks.output_reveal(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) decorations(a0 &withost.MaybeString, a1 &string, a2 []withost.Decoration) ! {
	host.callbacks.decorations(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) file_decorations(a0 &withost.MaybeString, a1 &string, a2 ?withost.FileDecoration) ! {
	host.callbacks.file_decorations(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) file_icon_decorations(a0 &string, a1 []withost.FileIcon) ! {
	host.callbacks.file_icon_decorations(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) database_upsert(a0 &string, a1 withost.DataSource) ! {
	host.callbacks.database_upsert(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) database_remove(a0 &string, a1 &string) ! {
	host.callbacks.database_remove(&host.callbacks.context, a0, a1) or { return err }
}

pub fn (host &HostApi) database_sources(a0 &string) ![]string {
	return host.callbacks.database_sources(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) database_credential(a0 &string, a1 &string, a2 string) ! {
	host.callbacks.database_credential(&host.callbacks.context, a0, a1, a2) or { return err }
}

pub fn (host &HostApi) database_connect(a0 &string, a1 &string, a2 &string, a3 &withost.CancelToken, a4 time.Duration) ! {
	host.callbacks.database_connect(&host.callbacks.context, a0, a1, a2, a3, a4) or { return err }
}

pub fn (host &HostApi) lsp_request(a0 &string, a1 &string, a2 &string, a3 &withost.MaybeString, a4 bool, a5 &withost.CancelToken, a6 time.Duration) !string {
	return host.callbacks.lsp_request(&host.callbacks.context, a0, a1, a2, a3, a4, a5, a6) or { return err }
}

pub fn (host &HostApi) extension_contributions(a0 &string) ![]withost.Contribution {
	return host.callbacks.extension_contributions(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) mcp_stdio_command(a0 &string) !withost.MaybeStrings {
	return host.callbacks.mcp_stdio_command(&host.callbacks.context, a0) or { return err }
}

pub fn (host &HostApi) fork_agent_session(a0 &string, a1 &string, a2 &string, a3 &string) !string {
	return host.callbacks.fork_agent_session(&host.callbacks.context, a0, a1, a2, a3) or { return err }
}

pub fn host_project_of(host &HostApi, path &string) !withost.MaybeString {
	normalized := path.replace('\\', '/').trim_right('/')
	roots := host.projects() or { return err }
	mut best := ?string(none)
	mut best_len := -1
	for root in roots {
		prefix := root.replace('\\', '/').trim_right('/')
		if (normalized == prefix || normalized.starts_with(prefix + '/')) && prefix.len > best_len {
			best = root.clone()
			best_len = prefix.len
		}
	}
	return withost.MaybeString{ value: best }
}

pub fn host_subscribe_paths(host &HostApi, kind &string, globs []string) ! {
	host.subscribe_paths_with_options(kind, globs, none) or { return err }
}

pub fn host_watch_paths(_ &string, _ &string, _ []string) ! {
	return error('watching paths is unavailable here')
}
