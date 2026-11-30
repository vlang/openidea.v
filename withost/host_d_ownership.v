module withost

import time

// Typed imported HostApi methods. Missing adapters report the exact unavailable operation.
pub interface HostContext {
	name() string
}

struct EmptyHostContext {}

fn (_ &EmptyHostContext) name() string { return 'unconfigured native host' }

// Callback backing state is owned explicitly; callbacks borrow it and must not
// retain owning captures in function-valued fields.
pub struct HostApi {
pub:
	context                      HostContext = EmptyHostContext{}
	notify                       fn (&HostContext, &MaybeString, NotificationLevel, string, string, []NotificationAction) ! = missing_host_notify
	notify_project               fn (&HostContext, &string, NotificationLevel, string, string, []NotificationAction) !      = missing_host_notify_project
	status_item                  fn (&HostContext, &string, ?StatusItem) !                                  = missing_host_status_item
	window_status_item           fn (&HostContext, &string, &string, ?StatusItem) !                         = missing_host_window_status_item
	check_status_menu            fn (&HostContext, &[]StatusMenuEntry) !                                    = missing_host_check_status_menu
	console_rules                fn (&HostContext, []ConsoleRule) !                                         = missing_host_console_rules
	set_context                  fn (&HostContext, &MaybeString, &string, &MaybeString) !                   = missing_host_set_context
	ask                          fn (&HostContext, &MaybeString, Prompt, &CancelToken) !MaybeStrings        = missing_host_ask
	net_ask                      fn (&HostContext, &string, &MaybeString, &string, &CancelToken) !MaybeBool = missing_host_net_ask
	copy_to_clipboard            fn (&HostContext, &MaybeString, string) !                  = missing_host_copy_to_clipboard
	read_clipboard               fn (&HostContext, &string, &CancelToken) !ClipboardContent = missing_host_read_clipboard
	open_url                     fn (&HostContext, &MaybeString, string) !                  = missing_host_open_url
	locale                       fn (&HostContext) !string                       = missing_host_locale
	storage_get                  fn (&HostContext, &string) !MaybeString         = missing_host_storage_get
	storage_set                  fn (&HostContext, &string, &MaybeString) !      = missing_host_storage_set
	storage_keys                 fn (&HostContext, &string) ![]string            = missing_host_storage_keys
	open_project                 fn (&HostContext, &MaybeString, string, bool) ! = missing_host_open_project
	project_of                   fn (&HostContext, &string) !MaybeString         = missing_host_project_of
	projects                     fn (&HostContext) ![]string                     = missing_host_projects
	project_generation           fn (&HostContext, &string) !u64                 = missing_host_project_generation
	member_roots                 fn (&HostContext, &string) ![]string            = missing_host_member_roots
	search_text                  fn (&HostContext, &MaybeString, &string, TextQuery, u32, &CancelToken, i64) !TextSearch = missing_host_search_text
	buffer_text                  fn (&HostContext, &string) !MaybeString                                   = missing_host_buffer_text
	document                     fn (&HostContext, &string) !MaybeDocument                                 = missing_host_document
	find_files                   fn (&HostContext, &string, &string, int) ![]string                        = missing_host_find_files
	symbols                      fn (&HostContext, &string, &string, int, &CancelToken, i64) ![]SymbolInfo = missing_host_symbols
	write_text_file              fn (&HostContext, &string, &string) !                                             = missing_host_write_text_file
	write_bytes_file             fn (&HostContext, &string, &[]u8) !                                               = missing_host_write_bytes_file
	read_text_file               fn (&HostContext, &string, int) !string                                           = missing_host_read_text_file
	apply_edits                  fn (&HostContext, &MaybeString, &string, u64, []TextEdit) !u64                    = missing_host_apply_edits
	open_editors                 fn (&HostContext, &string) ![]OpenEditor                                          = missing_host_open_editors
	editor_open                  fn (&HostContext, &string, &string, ?Range) !                                     = missing_host_editor_open
	editor_ranges                fn (&HostContext, &string, &string, []Range, bool) !                              = missing_host_editor_ranges
	vcs_log                      fn (&HostContext, &string, &MaybeString, int, &CancelToken) ![]CommitInfo         = missing_host_vcs_log
	vcs_blame                    fn (&HostContext, &MaybeString, &string, &string) ![]BlameLine                    = missing_host_vcs_blame
	vcs_diff                     fn (&HostContext, &string, &MaybeString, &MaybeString, &CancelToken) !MaybeString = missing_host_vcs_diff
	vcs_status                   fn (&HostContext, &string) !MaybeRepositoryStatus               = missing_host_vcs_status
	vcs_fetch                    fn (&HostContext, &string, &CancelToken) !                      = missing_host_vcs_fetch
	vcs_remotes                  fn (&HostContext, &string) ![]Pair                              = missing_host_vcs_remotes
	vcs_roots                    fn (&HostContext, &string) ![]string                            = missing_host_vcs_roots
	vcs_repository_at            fn (&HostContext, &string, &string) !MaybeRepositoryInfo        = missing_host_vcs_repository_at
	build_dependencies           fn (&HostContext, &string, &MaybeString) ![]DependencyNode      = missing_host_build_dependencies
	pending_commit               fn (&HostContext, &MaybeString, &CancelToken) !MaybeCommitDraft = missing_host_pending_commit
	set_commit_message           fn (&HostContext, &MaybeString, u64, string) !                  = missing_host_set_commit_message
	require_api                  fn (&HostContext, &string, int) !                               = missing_host_require_api
	subscribe                    fn (&HostContext, &string) !                                    = missing_host_subscribe
	subscribe_paths              fn (&HostContext, &string, []string) !                          = missing_host_subscribe_paths
	subscribe_paths_with_options fn (&HostContext, &string, []string, ?u32) !                    = missing_host_subscribe_paths_with_options
	unsubscribe                  fn (&HostContext, &string) !                                    = missing_host_unsubscribe
	watch_paths                  fn (&HostContext, &string, &string, []string) !                 = missing_host_watch_paths
	task_begin                   fn (&HostContext, &MaybeString, string, bool, CancelToken) !u64 = missing_host_task_begin
	task_report                  fn (&HostContext, u64, u32, ?u32, ?string) !                    = missing_host_task_report
	task_cancelled               fn (&HostContext, u64) !bool = missing_host_task_cancelled
	task_end                     fn (&HostContext, u64) !     = missing_host_task_end
	problems                     fn (&HostContext, &string, &MaybeString) ![]FileProblems         = missing_host_problems
	publish_diagnostics          fn (&HostContext, &string, []CoreDiagnostic) !                   = missing_host_publish_diagnostics
	fetch                        fn (&HostContext, HttpRequest, &CancelToken) !HttpResponse       = missing_host_fetch
	fetch_stream                 fn (&HostContext, HttpRequest, &CancelToken) !HttpStreamHead     = missing_host_fetch_stream
	websocket_connect            fn (&HostContext, &string, WebSocketRequest, time.Duration) !u64 = missing_host_websocket_connect
	websocket_send               fn (&HostContext, u64, []u8) !                                      = missing_host_websocket_send
	websocket_drain              fn (&HostContext, u64, int) !WebSocketBatch                         = missing_host_websocket_drain
	websocket_close              fn (&HostContext, u64) !                                            = missing_host_websocket_close
	http_stream_read             fn (&HostContext, u64, int, time.Duration, &CancelToken) !BodyChunk = missing_host_http_stream_read
	http_stream_close            fn (&HostContext, u64) !                   = missing_host_http_stream_close
	secret_set                   fn (&HostContext, &string, &MaybeString) ! = missing_host_secret_set
	secret_is_set                fn (&HostContext, &string) !bool           = missing_host_secret_is_set
	run_process                  fn (&HostContext, ProcessCommand, &MaybeString, &MaybeString, &CancelToken, time.Duration) !ProcessOutput                  = missing_host_run_process
	run_process_with_options     fn (&HostContext, ProcessCommand, &MaybeString, &MaybeString, &CancelToken, time.Duration, ?ProcessOptions) !ProcessOutput = missing_host_run_process_with_options
	start_process                fn (&HostContext, ProcessCommand, &MaybeString, &MaybeString) !u64                  = missing_host_start_process
	start_process_stream         fn (&HostContext, ProcessCommand, &MaybeString, &MaybeString, ?ProcessOptions) !u64 = missing_host_start_process_stream
	poll_process                 fn (&HostContext, u64, int) !ProcessChunk = missing_host_poll_process
	wait_process                 fn (&HostContext, u64, int, time.Duration, &CancelToken) !ProcessChunk = missing_host_wait_process
	write_process                fn (&HostContext, u64, &string, &CancelToken, time.Duration) !         = missing_host_write_process
	close_process_stdin          fn (&HostContext, u64) ! = missing_host_close_process_stdin
	kill_process                 fn (&HostContext, u64) ! = missing_host_kill_process
	release_process              fn (&HostContext, u64) ! = missing_host_release_process
	open_terminal_session        fn (&HostContext, &string, string, string, ProcessCommand, &MaybeString, &CancelToken, time.Duration) !string = missing_host_open_terminal_session
	write_terminal               fn (&HostContext, &string, &string, string, &CancelToken, time.Duration) ! = missing_host_write_terminal
	open_content_tab             fn (&HostContext, &string, ContentTab, &CancelToken, time.Duration) !      = missing_host_open_content_tab
	open_diff                    fn (&HostContext, &string, FileDiff, &MaybeString) !                       = missing_host_open_diff
	reply_content_tab            fn (&HostContext, &string, &string, ContentReply) !                        = missing_host_reply_content_tab
	refresh_view                 fn (&HostContext, &string) !               = missing_host_refresh_view
	reveal_view                  fn (&HostContext, &MaybeString, &string) ! = missing_host_reveal_view
	post_view_message            fn (&HostContext, &string, string) !       = missing_host_post_view_message
	open_terminal                fn (&HostContext, &MaybeString, string, &string, []string, &MaybeString) ! = missing_host_open_terminal
	open_log_tab                 fn (&HostContext, &string, string, string, ServiceLog) !                   = missing_host_open_log_tab
	open_location                fn (&HostContext, &MaybeString, &string, u32, u32) !                       = missing_host_open_location
	setting                      fn (&HostContext, &MaybeString, &string) !MaybeString                      = missing_host_setting
	open_settings                fn (&HostContext, &MaybeString, SettingsTarget) ! = missing_host_open_settings
	plugin_dir                   fn (&HostContext) !string                         = missing_host_plugin_dir
	install_dir                  fn (&HostContext) !string                         = missing_host_install_dir
	register_run_target          fn (&HostContext, &string, RunTarget, ?u64) !     = missing_host_register_run_target
	unregister_run_target        fn (&HostContext, &string, &string) !             = missing_host_unregister_run_target
	start_run                    fn (&HostContext, &string, &string, []string, RunStartOptions, &CancelToken, time.Duration) !string = missing_host_start_run
	ipc_connect                  fn (&HostContext, &string, &CancelToken, time.Duration) !u64   = missing_host_ipc_connect
	ipc_write                    fn (&HostContext, u64, []u8, &CancelToken, time.Duration) !    = missing_host_ipc_write
	ipc_read                     fn (&HostContext, u64, int, time.Duration, &CancelToken) ![]u8 = missing_host_ipc_read
	ipc_close                    fn (&HostContext, u64) !         = missing_host_ipc_close
	owns_command                 fn (&HostContext, &string) !bool = missing_host_owns_command
	execute_command              fn (&HostContext, &Invocation, &string, &MaybeString, &CancelToken, time.Duration) !MaybeString = missing_host_execute_command
	begin_loopback               fn (&HostContext, &string, &string) !LoopbackStart               = missing_host_begin_loopback
	wait_loopback                fn (&HostContext, u64, time.Duration, &CancelToken) !MaybeString = missing_host_wait_loopback
	close_loopback               fn (&HostContext, u64) !                                                    = missing_host_close_loopback
	output_write                 fn (&HostContext, &string, &MaybeString) !                                  = missing_host_output_write
	output_reveal                fn (&HostContext, &string, &string) !                                       = missing_host_output_reveal
	decorations                  fn (&HostContext, &MaybeString, &string, []Decoration) !                    = missing_host_decorations
	file_decorations             fn (&HostContext, &MaybeString, &string, ?FileDecoration) !                 = missing_host_file_decorations
	file_icon_decorations        fn (&HostContext, &string, []FileIcon) !                                    = missing_host_file_icon_decorations
	database_upsert              fn (&HostContext, &string, DataSource) !                                    = missing_host_database_upsert
	database_remove              fn (&HostContext, &string, &string) !                                       = missing_host_database_remove
	database_sources             fn (&HostContext, &string) ![]string                                        = missing_host_database_sources
	database_credential          fn (&HostContext, &string, &string, string) !                               = missing_host_database_credential
	database_connect             fn (&HostContext, &string, &string, &string, &CancelToken, time.Duration) ! = missing_host_database_connect
	lsp_request                  fn (&HostContext, &string, &string, &string, &MaybeString, bool, &CancelToken, time.Duration) !string = missing_host_lsp_request
	extension_contributions      fn (&HostContext, &string) ![]Contribution                    = missing_host_extension_contributions
	mcp_stdio_command            fn (&HostContext, &string) !MaybeStrings                      = missing_host_mcp_stdio_command
	fork_agent_session           fn (&HostContext, &string, &string, &string, &string) !string = missing_host_fork_agent_session
}

fn missing_host_notify(_ &HostContext, _ &MaybeString, _ NotificationLevel, _ string, _ string, _ []NotificationAction) ! {
	return missing('HostApi.notify')
}

fn missing_host_notify_project(_ &HostContext, _ &string, _ NotificationLevel, _ string, _ string, _ []NotificationAction) ! {
	return missing('HostApi.notify_project')
}

fn missing_host_status_item(_ &HostContext, _ &string, _ ?StatusItem) ! {
	return missing('HostApi.status_item')
}

fn missing_host_window_status_item(_ &HostContext, _ &string, _ &string, _ ?StatusItem) ! {
	return missing('HostApi.window_status_item')
}

fn missing_host_check_status_menu(_ &HostContext, _ &[]StatusMenuEntry) ! {
	return missing('HostApi.check_status_menu')
}

fn missing_host_console_rules(_ &HostContext, _ []ConsoleRule) ! {
	return missing('HostApi.console_rules')
}

fn missing_host_set_context(_ &HostContext, _ &MaybeString, _ &string, _ &MaybeString) ! {
	return missing('HostApi.set_context')
}

fn missing_host_ask(_ &HostContext, _ &MaybeString, _ Prompt, _ &CancelToken) !MaybeStrings {
	return missing('HostApi.ask')
}

fn missing_host_net_ask(_ &HostContext, _ &string, _ &MaybeString, _ &string, _ &CancelToken) !MaybeBool {
	return missing('HostApi.net_ask')
}

fn missing_host_copy_to_clipboard(_ &HostContext, _ &MaybeString, _ string) ! {
	return missing('HostApi.copy_to_clipboard')
}

fn missing_host_read_clipboard(_ &HostContext, _ &string, _ &CancelToken) !ClipboardContent {
	return missing('HostApi.read_clipboard')
}

fn missing_host_open_url(_ &HostContext, _ &MaybeString, _ string) ! {
	return missing('HostApi.open_url')
}

fn missing_host_locale(_ &HostContext) !string {
	return missing('HostApi.locale')
}

fn missing_host_storage_get(_ &HostContext, _ &string) !MaybeString {
	return missing('HostApi.storage_get')
}

fn missing_host_storage_set(_ &HostContext, _ &string, _ &MaybeString) ! {
	return missing('HostApi.storage_set')
}

fn missing_host_storage_keys(_ &HostContext, _ &string) ![]string {
	return missing('HostApi.storage_keys')
}

fn missing_host_open_project(_ &HostContext, _ &MaybeString, _ string, _ bool) ! {
	return missing('HostApi.open_project')
}

fn missing_host_project_of(_ &HostContext, _ &string) !MaybeString {
	return missing('HostApi.project_of')
}

fn missing_host_projects(_ &HostContext) ![]string {
	return missing('HostApi.projects')
}

fn missing_host_project_generation(_ &HostContext, _ &string) !u64 {
	return missing('HostApi.project_generation')
}

fn missing_host_member_roots(_ &HostContext, _ &string) ![]string {
	return missing('HostApi.member_roots')
}

fn missing_host_search_text(_ &HostContext, _ &MaybeString, _ &string, _ TextQuery, _ u32, _ &CancelToken, _ i64) !TextSearch {
	return missing('HostApi.search_text')
}

fn missing_host_buffer_text(_ &HostContext, _ &string) !MaybeString {
	return missing('HostApi.buffer_text')
}

fn missing_host_document(_ &HostContext, _ &string) !MaybeDocument {
	return missing('HostApi.document')
}

fn missing_host_find_files(_ &HostContext, _ &string, _ &string, _ int) ![]string {
	return missing('HostApi.find_files')
}

fn missing_host_symbols(_ &HostContext, _ &string, _ &string, _ int, _ &CancelToken, _ i64) ![]SymbolInfo {
	return missing('HostApi.symbols')
}

fn missing_host_write_text_file(_ &HostContext, _ &string, _ &string) ! {
	return missing('HostApi.write_text_file')
}

fn missing_host_write_bytes_file(_ &HostContext, _ &string, _ &[]u8) ! {
	return missing('HostApi.write_bytes_file')
}

fn missing_host_read_text_file(_ &HostContext, _ &string, _ int) !string {
	return missing('HostApi.read_text_file')
}

fn missing_host_apply_edits(_ &HostContext, _ &MaybeString, _ &string, _ u64, _ []TextEdit) !u64 {
	return missing('HostApi.apply_edits')
}

fn missing_host_open_editors(_ &HostContext, _ &string) ![]OpenEditor {
	return missing('HostApi.open_editors')
}

fn missing_host_editor_open(_ &HostContext, _ &string, _ &string, _ ?Range) ! {
	return missing('HostApi.editor_open')
}

fn missing_host_editor_ranges(_ &HostContext, _ &string, _ &string, _ []Range, _ bool) ! {
	return missing('HostApi.editor_ranges')
}

fn missing_host_vcs_log(_ &HostContext, _ &string, _ &MaybeString, _ int, _ &CancelToken) ![]CommitInfo {
	return missing('HostApi.vcs_log')
}

fn missing_host_vcs_blame(_ &HostContext, _ &MaybeString, _ &string, _ &string) ![]BlameLine {
	return missing('HostApi.vcs_blame')
}

fn missing_host_vcs_diff(_ &HostContext, _ &string, _ &MaybeString, _ &MaybeString, _ &CancelToken) !MaybeString {
	return missing('HostApi.vcs_diff')
}

fn missing_host_vcs_status(_ &HostContext, _ &string) !MaybeRepositoryStatus {
	return missing('HostApi.vcs_status')
}

fn missing_host_vcs_fetch(_ &HostContext, _ &string, _ &CancelToken) ! {
	return missing('HostApi.vcs_fetch')
}

fn missing_host_vcs_remotes(_ &HostContext, _ &string) ![]Pair {
	return missing('HostApi.vcs_remotes')
}

fn missing_host_vcs_roots(_ &HostContext, _ &string) ![]string {
	return missing('HostApi.vcs_roots')
}

fn missing_host_vcs_repository_at(_ &HostContext, _ &string, _ &string) !MaybeRepositoryInfo {
	return missing('HostApi.vcs_repository_at')
}

fn missing_host_build_dependencies(_ &HostContext, _ &string, _ &MaybeString) ![]DependencyNode {
	return missing('HostApi.build_dependencies')
}

fn missing_host_pending_commit(_ &HostContext, _ &MaybeString, _ &CancelToken) !MaybeCommitDraft {
	return missing('HostApi.pending_commit')
}

fn missing_host_set_commit_message(_ &HostContext, _ &MaybeString, _ u64, _ string) ! {
	return missing('HostApi.set_commit_message')
}

fn missing_host_require_api(_ &HostContext, _ &string, _ int) ! {
	return missing('HostApi.require_api')
}

fn missing_host_subscribe(_ &HostContext, _ &string) ! {
	return missing('HostApi.subscribe')
}

fn missing_host_subscribe_paths(_ &HostContext, _ &string, _ []string) ! {
	return missing('HostApi.subscribe_paths')
}

fn missing_host_subscribe_paths_with_options(_ &HostContext, _ &string, _ []string, _ ?u32) ! {
	return missing('HostApi.subscribe_paths_with_options')
}

fn missing_host_unsubscribe(_ &HostContext, _ &string) ! {
	return missing('HostApi.unsubscribe')
}

fn missing_host_watch_paths(_ &HostContext, _ &string, _ &string, _ []string) ! {
	return missing('HostApi.watch_paths')
}

fn missing_host_task_begin(_ &HostContext, _ &MaybeString, _ string, _ bool, _ CancelToken) !u64 {
	return missing('HostApi.task_begin')
}

fn missing_host_task_report(_ &HostContext, _ u64, _ u32, _ ?u32, _ ?string) ! {
	return missing('HostApi.task_report')
}

fn missing_host_task_cancelled(_ &HostContext, _ u64) !bool {
	return missing('HostApi.task_cancelled')
}

fn missing_host_task_end(_ &HostContext, _ u64) ! {
	return missing('HostApi.task_end')
}

fn missing_host_problems(_ &HostContext, _ &string, _ &MaybeString) ![]FileProblems {
	return missing('HostApi.problems')
}

fn missing_host_publish_diagnostics(_ &HostContext, _ &string, _ []CoreDiagnostic) ! {
	return missing('HostApi.publish_diagnostics')
}

fn missing_host_fetch(_ &HostContext, _ HttpRequest, _ &CancelToken) !HttpResponse {
	return missing('HostApi.fetch')
}

fn missing_host_fetch_stream(_ &HostContext, _ HttpRequest, _ &CancelToken) !HttpStreamHead {
	return missing('HostApi.fetch_stream')
}

fn missing_host_websocket_connect(_ &HostContext, _ &string, _ WebSocketRequest, _ time.Duration) !u64 {
	return missing('HostApi.websocket_connect')
}

fn missing_host_websocket_send(_ &HostContext, _ u64, _ []u8) ! {
	return missing('HostApi.websocket_send')
}

fn missing_host_websocket_drain(_ &HostContext, _ u64, _ int) !WebSocketBatch {
	return missing('HostApi.websocket_drain')
}

fn missing_host_websocket_close(_ &HostContext, _ u64) ! {
	return missing('HostApi.websocket_close')
}

fn missing_host_http_stream_read(_ &HostContext, _ u64, _ int, _ time.Duration, _ &CancelToken) !BodyChunk {
	return missing('HostApi.http_stream_read')
}

fn missing_host_http_stream_close(_ &HostContext, _ u64) ! {
	return missing('HostApi.http_stream_close')
}

fn missing_host_secret_set(_ &HostContext, _ &string, _ &MaybeString) ! {
	return missing('HostApi.secret_set')
}

fn missing_host_secret_is_set(_ &HostContext, _ &string) !bool {
	return missing('HostApi.secret_is_set')
}

fn missing_host_run_process(_ &HostContext, _ ProcessCommand, _ &MaybeString, _ &MaybeString, _ &CancelToken, _ time.Duration) !ProcessOutput {
	return missing('HostApi.run_process')
}

fn missing_host_run_process_with_options(_ &HostContext, _ ProcessCommand, _ &MaybeString, _ &MaybeString, _ &CancelToken, _ time.Duration, _ ?ProcessOptions) !ProcessOutput {
	return missing('HostApi.run_process_with_options')
}

fn missing_host_start_process(_ &HostContext, _ ProcessCommand, _ &MaybeString, _ &MaybeString) !u64 {
	return missing('HostApi.start_process')
}

fn missing_host_start_process_stream(_ &HostContext, _ ProcessCommand, _ &MaybeString, _ &MaybeString, _ ?ProcessOptions) !u64 {
	return missing('HostApi.start_process_stream')
}

fn missing_host_poll_process(_ &HostContext, _ u64, _ int) !ProcessChunk {
	return missing('HostApi.poll_process')
}

fn missing_host_wait_process(_ &HostContext, _ u64, _ int, _ time.Duration, _ &CancelToken) !ProcessChunk {
	return missing('HostApi.wait_process')
}

fn missing_host_write_process(_ &HostContext, _ u64, _ &string, _ &CancelToken, _ time.Duration) ! {
	return missing('HostApi.write_process')
}

fn missing_host_close_process_stdin(_ &HostContext, _ u64) ! {
	return missing('HostApi.close_process_stdin')
}

fn missing_host_kill_process(_ &HostContext, _ u64) ! {
	return missing('HostApi.kill_process')
}

fn missing_host_release_process(_ &HostContext, _ u64) ! {
	return missing('HostApi.release_process')
}

fn missing_host_open_terminal_session(_ &HostContext, _ &string, _ string, _ string, _ ProcessCommand, _ &MaybeString, _ &CancelToken, _ time.Duration) !string {
	return missing('HostApi.open_terminal_session')
}

fn missing_host_write_terminal(_ &HostContext, _ &string, _ &string, _ string, _ &CancelToken, _ time.Duration) ! {
	return missing('HostApi.write_terminal')
}

fn missing_host_open_content_tab(_ &HostContext, _ &string, _ ContentTab, _ &CancelToken, _ time.Duration) ! {
	return missing('HostApi.open_content_tab')
}

fn missing_host_open_diff(_ &HostContext, _ &string, _ FileDiff, _ &MaybeString) ! {
	return missing('HostApi.open_diff')
}

fn missing_host_reply_content_tab(_ &HostContext, _ &string, _ &string, _ ContentReply) ! {
	return missing('HostApi.reply_content_tab')
}

fn missing_host_refresh_view(_ &HostContext, _ &string) ! {
	return missing('HostApi.refresh_view')
}

fn missing_host_reveal_view(_ &HostContext, _ &MaybeString, _ &string) ! {
	return missing('HostApi.reveal_view')
}

fn missing_host_post_view_message(_ &HostContext, _ &string, _ string) ! {
	return missing('HostApi.post_view_message')
}

fn missing_host_open_terminal(_ &HostContext, _ &MaybeString, _ string, _ &string, _ []string, _ &MaybeString) ! {
	return missing('HostApi.open_terminal')
}

fn missing_host_open_log_tab(_ &HostContext, _ &string, _ string, _ string, _ ServiceLog) ! {
	return missing('HostApi.open_log_tab')
}

fn missing_host_open_location(_ &HostContext, _ &MaybeString, _ &string, _ u32, _ u32) ! {
	return missing('HostApi.open_location')
}

fn missing_host_setting(_ &HostContext, _ &MaybeString, _ &string) !MaybeString {
	return missing('HostApi.setting')
}

fn missing_host_open_settings(_ &HostContext, _ &MaybeString, _ SettingsTarget) ! {
	return missing('HostApi.open_settings')
}

fn missing_host_plugin_dir(_ &HostContext) !string {
	return missing('HostApi.plugin_dir')
}

fn missing_host_install_dir(_ &HostContext) !string {
	return missing('HostApi.install_dir')
}

fn missing_host_register_run_target(_ &HostContext, _ &string, _ RunTarget, _ ?u64) ! {
	return missing('HostApi.register_run_target')
}

fn missing_host_unregister_run_target(_ &HostContext, _ &string, _ &string) ! {
	return missing('HostApi.unregister_run_target')
}

fn missing_host_start_run(_ &HostContext, _ &string, _ &string, _ []string, _ RunStartOptions, _ &CancelToken, _ time.Duration) !string {
	return missing('HostApi.start_run')
}

fn missing_host_ipc_connect(_ &HostContext, _ &string, _ &CancelToken, _ time.Duration) !u64 {
	return missing('HostApi.ipc_connect')
}

fn missing_host_ipc_write(_ &HostContext, _ u64, _ []u8, _ &CancelToken, _ time.Duration) ! {
	return missing('HostApi.ipc_write')
}

fn missing_host_ipc_read(_ &HostContext, _ u64, _ int, _ time.Duration, _ &CancelToken) ![]u8 {
	return missing('HostApi.ipc_read')
}

fn missing_host_ipc_close(_ &HostContext, _ u64) ! {
	return missing('HostApi.ipc_close')
}

fn missing_host_owns_command(_ &HostContext, _ &string) !bool {
	return missing('HostApi.owns_command')
}

fn missing_host_execute_command(_ &HostContext, _ &Invocation, _ &string, _ &MaybeString, _ &CancelToken, _ time.Duration) !MaybeString {
	return missing('HostApi.execute_command')
}

fn missing_host_begin_loopback(_ &HostContext, _ &string, _ &string) !LoopbackStart {
	return missing('HostApi.begin_loopback')
}

fn missing_host_wait_loopback(_ &HostContext, _ u64, _ time.Duration, _ &CancelToken) !MaybeString {
	return missing('HostApi.wait_loopback')
}

fn missing_host_close_loopback(_ &HostContext, _ u64) ! {
	return missing('HostApi.close_loopback')
}

fn missing_host_output_write(_ &HostContext, _ &string, _ &MaybeString) ! {
	return missing('HostApi.output_write')
}

fn missing_host_output_reveal(_ &HostContext, _ &string, _ &string) ! {
	return missing('HostApi.output_reveal')
}

fn missing_host_decorations(_ &HostContext, _ &MaybeString, _ &string, _ []Decoration) ! {
	return missing('HostApi.decorations')
}

fn missing_host_file_decorations(_ &HostContext, _ &MaybeString, _ &string, _ ?FileDecoration) ! {
	return missing('HostApi.file_decorations')
}

fn missing_host_file_icon_decorations(_ &HostContext, _ &string, _ []FileIcon) ! {
	return missing('HostApi.file_icon_decorations')
}

fn missing_host_database_upsert(_ &HostContext, _ &string, _ DataSource) ! {
	return missing('HostApi.database_upsert')
}

fn missing_host_database_remove(_ &HostContext, _ &string, _ &string) ! {
	return missing('HostApi.database_remove')
}

fn missing_host_database_sources(_ &HostContext, _ &string) ![]string {
	return missing('HostApi.database_sources')
}

fn missing_host_database_credential(_ &HostContext, _ &string, _ &string, _ string) ! {
	return missing('HostApi.database_credential')
}

fn missing_host_database_connect(_ &HostContext, _ &string, _ &string, _ &string, _ &CancelToken, _ time.Duration) ! {
	return missing('HostApi.database_connect')
}

fn missing_host_lsp_request(_ &HostContext, _ &string, _ &string, _ &string, _ &MaybeString, _ bool, _ &CancelToken, _ time.Duration) !string {
	return missing('HostApi.lsp_request')
}

fn missing_host_extension_contributions(_ &HostContext, _ &string) ![]Contribution {
	return missing('HostApi.extension_contributions')
}

fn missing_host_mcp_stdio_command(_ &HostContext, _ &string) !MaybeStrings {
	return missing('HostApi.mcp_stdio_command')
}

fn missing_host_fork_agent_session(_ &HostContext, _ &string, _ &string, _ &string, _ &string) !string {
	return missing('HostApi.fork_agent_session')
}
