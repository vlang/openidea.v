module sdkhost

pub interface HostContext {
	name() string
}

pub struct EmptyHostContext {}

pub fn (_ &EmptyHostContext) name() string { return 'unconfigured SDK host' }

pub struct HostApi {
pub:
	context HostContext = EmptyHostContext{}

	log fn (&HostContext, LogLevel, &string) = missing_log

	notify fn (&HostContext, NotificationLevel, &string, &string) = missing_notify

	notify_with_actions fn (&HostContext, NotificationLevel, &string, &string, &[]NotificationAction) ! = missing_notify_with_actions

	notify_project fn (&HostContext, ProjectRes, NotificationLevel, &string, &string, &[]NotificationAction) ! = missing_notify_project

	set_status_item fn (&HostContext, &string, &StatusItem) = missing_set_status_item

	set_window_status_item fn (&HostContext, &string, &StatusItem) ! = missing_set_window_status_item

	remove_window_status_item fn (&HostContext, &string) ! = missing_remove_window_status_item

	set_status_item_menu fn (&HostContext, &string, &StatusItem, &[]StatusMenuEntry) ! = missing_set_status_item_menu

	set_window_status_item_menu fn (&HostContext, &string, &StatusItem, &[]StatusMenuEntry) ! = missing_set_window_status_item_menu

	execute_command fn (&HostContext, &string, &MaybeString) !MaybeString = missing_execute_command

	ipc_connect fn (&HostContext, &string) !ConnectionRes = missing_ipc_connect

	ipc_write fn (&HostContext, ConnectionRes, &[]u8) ! = missing_ipc_write

	ipc_read fn (&HostContext, ConnectionRes, u32, u32) ![]u8 = missing_ipc_read

	ipc_close fn (&HostContext, ConnectionRes) ! = missing_ipc_close

	remove_status_item fn (&HostContext, &string) = missing_remove_status_item

	set_console_rules fn (&HostContext, &[]ConsoleRule) ! = missing_set_console_rules

	set_context fn (&HostContext, &string, ContextValue) ! = missing_set_context

	remove_context fn (&HostContext, &string) = missing_remove_context

	copy_to_clipboard fn (&HostContext, &string) ! = missing_copy_to_clipboard

	read_clipboard fn (&HostContext) !ClipboardContent = missing_read_clipboard

	open_url fn (&HostContext, &string) ! = missing_open_url

	pick fn (&HostContext, &string, &[]PickItem) !MaybeString = missing_pick

	pick_file fn (&HostContext, &string, &FileDialog) !MaybeString = missing_pick_file

	pick_directory fn (&HostContext, &string, &MaybeString) !MaybeString = missing_pick_directory

	open_project fn (&HostContext, &string, bool) ! = missing_open_project

	pick_many fn (&HostContext, &string, &[]PickItem) !MaybeStrings = missing_pick_many

	input fn (&HostContext, &string, &MaybeString) !MaybeString = missing_input

	input_multiline fn (&HostContext, &string, &MaybeString) !MaybeString = missing_input_multiline

	confirm fn (&HostContext, &string, &string) !bool = missing_confirm

	reveal_view fn (&HostContext, &string) ! = missing_reveal_view

	locale fn (&HostContext) string = missing_locale

	storage_get fn (&HostContext, &string) !MaybeString = missing_storage_get

	storage_set fn (&HostContext, &string, &string) ! = missing_storage_set

	storage_delete fn (&HostContext, &string) ! = missing_storage_delete

	storage_keys fn (&HostContext, &string) ![]string = missing_storage_keys

	projects fn (&HostContext) ![]ProjectRes = missing_projects

	project_of fn (&HostContext, &string) ?ProjectRes = missing_project_of

	invoking_project fn (&HostContext) ?ProjectRes = missing_invoking_project

	project_root fn (&HostContext, ProjectRes) !string = missing_project_root

	project_read fn (&HostContext, ProjectRes, &string) !string = missing_project_read

	project_read_bytes fn (&HostContext, ProjectRes, &string) ![]u8 = missing_project_read_bytes

	project_write fn (&HostContext, ProjectRes, &string, &string) ! = missing_project_write

	project_document fn (&HostContext, ProjectRes, &string) !Document = missing_project_document

	project_apply_document_edits fn (&HostContext, ProjectRes, &string, u64, &[]TextEdit) !u64 = missing_project_apply_document_edits

	invocation_project fn (&HostContext, InvocationRef) ?ProjectRes = missing_invocation_project

	invocation_editor fn (&HostContext, InvocationRef) ?EditorRes = missing_invocation_editor

	invocation_selected_paths fn (&HostContext, InvocationRef) []string = missing_invocation_selected_paths

	editor_path fn (&HostContext, EditorRes) string = missing_editor_path

	editor_language fn (&HostContext, EditorRes) string = missing_editor_language

	editor_document fn (&HostContext, EditorRes) !Document = missing_editor_document

	editor_selections fn (&HostContext, EditorRes) ![]Range = missing_editor_selections

	editor_apply fn (&HostContext, EditorRes, u64, &[]TextEdit) !u64 = missing_editor_apply

	open_editors fn (&HostContext) ![]OpenEditor = missing_open_editors

	editor_open fn (&HostContext, &string, ?Range) ! = missing_editor_open

	editor_set_selections fn (&HostContext, EditorRes, &[]Range) ! = missing_editor_set_selections

	editor_reveal fn (&HostContext, EditorRes, Range) ! = missing_editor_reveal

	project_search_text fn (&HostContext, ProjectRes, &TextQuery, u32) !TextSearch = missing_project_search_text

	problems fn (&HostContext, &MaybeString) ![]WireFileProblems = missing_problems

	set_decorations fn (&HostContext, &string, &string, &[]Decoration) ! = missing_set_decorations

	set_markdown_decorations fn (&HostContext, &string, &string, &[]MarkdownDecoration) ! = missing_set_markdown_decorations

	set_styled_decorations fn (&HostContext, &string, &string, &[]StyledDecoration) ! = missing_set_styled_decorations

	clear_decorations fn (&HostContext, &string) ! = missing_clear_decorations

	set_file_decoration fn (&HostContext, &string, &string, &FileDecoration) ! = missing_set_file_decoration

	clear_file_decorations fn (&HostContext, &string) ! = missing_clear_file_decorations

	set_file_note fn (&HostContext, &string, &string, &string, &MaybeString) ! = missing_set_file_note

	set_file_icon fn (&HostContext, &string, &string, &string, &MaybeString) ! = missing_set_file_icon

	set_file_icons fn (&HostContext, &string, &[]Pair) ! = missing_set_file_icons

	vcs_log fn (&HostContext, ProjectRes, &MaybeString, u32) ![]CommitInfo = missing_vcs_log

	vcs_blame fn (&HostContext, ProjectRes, &string) ![]BlameLine = missing_vcs_blame

	vcs_diff fn (&HostContext, ProjectRes, &MaybeString, &MaybeString) !MaybeString = missing_vcs_diff

	vcs_status fn (&HostContext, ProjectRes) !MaybeRepositoryStatus = missing_vcs_status

	vcs_fetch fn (&HostContext, ProjectRes) ! = missing_vcs_fetch

	vcs_remotes fn (&HostContext, ProjectRes) ![]Pair = missing_vcs_remotes

	vcs_roots fn (&HostContext, ProjectRes) ![]string = missing_vcs_roots

	vcs_repository_at fn (&HostContext, ProjectRes, &string) !MaybeRepositoryInfo = missing_vcs_repository_at

	pending_commit fn (&HostContext) !MaybeCommitDraft = missing_pending_commit

	set_commit_message fn (&HostContext, u64, &string) ! = missing_set_commit_message

	subscribe_paths fn (&HostContext, &string, &[]string) ! = missing_subscribe_paths

	subscribe_paths_with_options fn (&HostContext, &string, &SubscriptionOptions) ! = missing_subscribe_paths_with_options

	subscribe fn (&HostContext, &string) ! = missing_subscribe

	watch_paths fn (&HostContext, &[]string) ! = missing_watch_paths

	unsubscribe fn (&HostContext, &string) = missing_unsubscribe

	begin_task fn (&HostContext, &string, bool) TaskRes = missing_begin_task

	task_report fn (&HostContext, TaskRes, u32, ?u32, &MaybeString) = missing_task_report

	task_cancelled fn (&HostContext, TaskRes) bool = missing_task_cancelled

	project_symbols fn (&HostContext, ProjectRes, &string, u32) ![]SymbolInfo = missing_project_symbols

	project_find fn (&HostContext, ProjectRes, &string, u32) ![]string = missing_project_find

	project_exists fn (&HostContext, ProjectRes, &string) !bool = missing_project_exists

	project_stat fn (&HostContext, ProjectRes, &string) !FileStat = missing_project_stat

	project_generation fn (&HostContext, ProjectRes) !u64 = missing_project_generation

	fs_read_file fn (&HostContext, &string) !string = missing_fs_read_file

	fs_read_bytes fn (&HostContext, &string) ![]u8 = missing_fs_read_bytes

	fs_stat fn (&HostContext, &string) !FileStat = missing_fs_stat

	fs_read_dir fn (&HostContext, &string) ![]DirEntry = missing_fs_read_dir

	fs_plugin_dir fn (&HostContext) !string = missing_fs_plugin_dir

	fs_write_file fn (&HostContext, &string, &string) ! = missing_fs_write_file

	fs_write_bytes fn (&HostContext, &string, &[]u8) ! = missing_fs_write_bytes

	publish_diagnostics fn (&HostContext, &string, &[]WireDiagnostic) ! = missing_publish_diagnostics

	fetch_stream fn (&HostContext, &WireRequest) !ResponseStreamRes = missing_fetch_stream

	response_stream_status fn (&HostContext, ResponseStreamRes) u16 = missing_response_stream_status

	response_stream_headers fn (&HostContext, ResponseStreamRes) []WireHeader = missing_response_stream_headers

	response_stream_read fn (&HostContext, ResponseStreamRes, u32, u32) !BodyChunk = missing_response_stream_read

	response_stream_close fn (&HostContext, ResponseStreamRes) = missing_response_stream_close

	fetch fn (&HostContext, &WireRequest) !WireHttpResponse = missing_fetch

	websocket_connect fn (&HostContext, ProjectRes, &WireWebSocketRequest) !WebSocketRes = missing_websocket_connect

	websocket_id fn (&HostContext, WebSocketRes) u64 = missing_websocket_id

	websocket_send fn (&HostContext, WebSocketRes, &[]u8) ! = missing_websocket_send

	websocket_drain fn (&HostContext, WebSocketRes, u32) !WebSocketBatch = missing_websocket_drain

	websocket_close fn (&HostContext, WebSocketRes) ! = missing_websocket_close

	secret_set fn (&HostContext, &string, &string) ! = missing_secret_set

	secret_delete fn (&HostContext, &string) ! = missing_secret_delete

	begin_loopback fn (&HostContext, &string) !LoopbackRes = missing_begin_loopback

	loopback_uri fn (&HostContext, LoopbackRes) string = missing_loopback_uri

	loopback_wait fn (&HostContext, LoopbackRes, u32) !MaybeString = missing_loopback_wait

	output_append fn (&HostContext, &string, &string) ! = missing_output_append

	output_clear fn (&HostContext, &string) ! = missing_output_clear

	output_reveal fn (&HostContext, &string) ! = missing_output_reveal

	secret_is_set fn (&HostContext, &string) bool = missing_secret_is_set

	refresh_view fn (&HostContext, &string) = missing_refresh_view

	post_view_message fn (&HostContext, &string, &string) ! = missing_post_view_message

	database_upsert fn (&HostContext, ProjectRes, &PluginDataSource) ! = missing_database_upsert

	database_remove fn (&HostContext, ProjectRes, &string) ! = missing_database_remove

	database_sources fn (&HostContext, ProjectRes) ![]string = missing_database_sources

	database_credential fn (&HostContext, ProjectRes, &string, &string) ! = missing_database_credential

	database_connect fn (&HostContext, ProjectRes, &string) ! = missing_database_connect

	lsp_request fn (&HostContext, ProjectRes, &string, &string, &MaybeString) !string = missing_lsp_request

	lsp_notify fn (&HostContext, ProjectRes, &string, &string, &MaybeString) ! = missing_lsp_notify

	build_dependencies fn (&HostContext, ProjectRes, &MaybeString) ![]DependencyNode = missing_build_dependencies

	mcp_stdio_command fn (&HostContext) ?[]string = missing_mcp_stdio_command

	register_run_target fn (&HostContext, ProjectRes, &PluginRunTarget) ! = missing_register_run_target

	register_run_target_with_overrides fn (&HostContext, ProjectRes, &PluginRunTargetWithOverrides) ! = missing_register_run_target_with_overrides

	unregister_run_target fn (&HostContext, ProjectRes, &string) = missing_unregister_run_target

	start_run fn (&HostContext, &string, &[]string, bool) !string = missing_start_run

	start_run_with_options fn (&HostContext, &string, &[]string, &RunStartOptions) !string = missing_start_run_with_options

	open_terminal_session fn (&HostContext, &string, &string, &Command) !string = missing_open_terminal_session

	open_terminal_session_in fn (&HostContext, &string, &string, &Command, &string) !string = missing_open_terminal_session_in

	write_terminal fn (&HostContext, &string, &string) ! = missing_write_terminal

	open_content_tab fn (&HostContext, &ContentTab) ! = missing_open_content_tab

	reply_content_tab fn (&HostContext, &string, &ContentTabReply) ! = missing_reply_content_tab

	open_diff fn (&HostContext, &ContentDiff, &MaybeString) ! = missing_open_diff

	open_file_diff fn (&HostContext, &FileDiff, &MaybeString) ! = missing_open_file_diff

	open_terminal fn (&HostContext, &string, &string, &[]string) ! = missing_open_terminal

	open_log_tab fn (&HostContext, &string, &string, &ProcessLog) ! = missing_open_log_tab

	open_location fn (&HostContext, &string, u32, u32) ! = missing_open_location

	setting fn (&HostContext, &string) ?string = missing_setting

	open_settings fn (&HostContext, &MaybeString) ! = missing_open_settings

	open_permissions fn (&HostContext) ! = missing_open_permissions

	extension_contributions fn (&HostContext, &string) ![]Contribution = missing_extension_contributions

	fork_agent_session fn (&HostContext, &string, &string, &string) !string = missing_fork_agent_session

	run_process fn (&HostContext, &string, &[]string, ?ProjectRes, &MaybeString) !ProcessOutput = missing_run_process

	run_command fn (&HostContext, &Command, ?ProjectRes, &MaybeString) !ProcessOutput = missing_run_command

	start fn (&HostContext, &Command, ?ProjectRes) !ChildRes = missing_start

	run_captured fn (&HostContext, &Command, ?ProjectRes, &MaybeString, ?ProcessOptions) !ProcessOutput = missing_run_captured

	start_stream fn (&HostContext, &Command, ?ProjectRes, ?ProcessOptions) !ChildRes = missing_start_stream

	child_poll fn (&HostContext, ChildRes, u32) !Chunk = missing_child_poll

	child_write fn (&HostContext, ChildRes, &string) ! = missing_child_write

	child_close_stdin fn (&HostContext, ChildRes) ! = missing_child_close_stdin

	child_kill fn (&HostContext, ChildRes) ! = missing_child_kill

	child_wait fn (&HostContext, ChildRes, u32) !Chunk = missing_child_wait

	release_resource fn (&HostContext, ResourceKind, u64) = missing_release_resource
}

fn missing_log(_ &HostContext, _ LogLevel, _ &string) {
	panic(unavailable('log').msg())
}

fn missing_notify(_ &HostContext, _ NotificationLevel, _ &string, _ &string) {
	panic(unavailable('notify').msg())
}

fn missing_notify_with_actions(_ &HostContext, _ NotificationLevel, _ &string, _ &string, _ &[]NotificationAction) ! {
	return unavailable('notify_with_actions')
}

fn missing_notify_project(_ &HostContext, _ ProjectRes, _ NotificationLevel, _ &string, _ &string, _ &[]NotificationAction) ! {
	return unavailable('notify_project')
}

fn missing_set_status_item(_ &HostContext, _ &string, _ &StatusItem) {
	panic(unavailable('set_status_item').msg())
}

fn missing_set_window_status_item(_ &HostContext, _ &string, _ &StatusItem) ! {
	return unavailable('set_window_status_item')
}

fn missing_remove_window_status_item(_ &HostContext, _ &string) ! {
	return unavailable('remove_window_status_item')
}

fn missing_set_status_item_menu(_ &HostContext, _ &string, _ &StatusItem, _ &[]StatusMenuEntry) ! {
	return unavailable('set_status_item_menu')
}

fn missing_set_window_status_item_menu(_ &HostContext, _ &string, _ &StatusItem, _ &[]StatusMenuEntry) ! {
	return unavailable('set_window_status_item_menu')
}

fn missing_execute_command(_ &HostContext, _ &string, _ &MaybeString) !MaybeString {
	return unavailable('execute_command')
}

fn missing_ipc_connect(_ &HostContext, _ &string) !ConnectionRes {
	return unavailable('ipc_connect')
}

fn missing_ipc_write(_ &HostContext, _ ConnectionRes, _ &[]u8) ! {
	return unavailable('ipc_write')
}

fn missing_ipc_read(_ &HostContext, _ ConnectionRes, _ u32, _ u32) ![]u8 {
	return unavailable('ipc_read')
}

fn missing_ipc_close(_ &HostContext, _ ConnectionRes) ! {
	return unavailable('ipc_close')
}

fn missing_remove_status_item(_ &HostContext, _ &string) {
	panic(unavailable('remove_status_item').msg())
}

fn missing_set_console_rules(_ &HostContext, _ &[]ConsoleRule) ! {
	return unavailable('set_console_rules')
}

fn missing_set_context(_ &HostContext, _ &string, _ ContextValue) ! {
	return unavailable('set_context')
}

fn missing_remove_context(_ &HostContext, _ &string) {
	panic(unavailable('remove_context').msg())
}

fn missing_copy_to_clipboard(_ &HostContext, _ &string) ! {
	return unavailable('copy_to_clipboard')
}

fn missing_read_clipboard(_ &HostContext) !ClipboardContent {
	return unavailable('read_clipboard')
}

fn missing_open_url(_ &HostContext, _ &string) ! {
	return unavailable('open_url')
}

fn missing_pick(_ &HostContext, _ &string, _ &[]PickItem) !MaybeString {
	return unavailable('pick')
}

fn missing_pick_file(_ &HostContext, _ &string, _ &FileDialog) !MaybeString {
	return unavailable('pick_file')
}

fn missing_pick_directory(_ &HostContext, _ &string, _ &MaybeString) !MaybeString {
	return unavailable('pick_directory')
}

fn missing_open_project(_ &HostContext, _ &string, _ bool) ! {
	return unavailable('open_project')
}

fn missing_pick_many(_ &HostContext, _ &string, _ &[]PickItem) !MaybeStrings {
	return unavailable('pick_many')
}

fn missing_input(_ &HostContext, _ &string, _ &MaybeString) !MaybeString {
	return unavailable('input')
}

fn missing_input_multiline(_ &HostContext, _ &string, _ &MaybeString) !MaybeString {
	return unavailable('input_multiline')
}

fn missing_confirm(_ &HostContext, _ &string, _ &string) !bool {
	return unavailable('confirm')
}

fn missing_reveal_view(_ &HostContext, _ &string) ! {
	return unavailable('reveal_view')
}

fn missing_locale(_ &HostContext) string {
	panic(unavailable('locale').msg())
}

fn missing_storage_get(_ &HostContext, _ &string) !MaybeString {
	return unavailable('storage_get')
}

fn missing_storage_set(_ &HostContext, _ &string, _ &string) ! {
	return unavailable('storage_set')
}

fn missing_storage_delete(_ &HostContext, _ &string) ! {
	return unavailable('storage_delete')
}

fn missing_storage_keys(_ &HostContext, _ &string) ![]string {
	return unavailable('storage_keys')
}

fn missing_projects(_ &HostContext) ![]ProjectRes {
	return unavailable('projects')
}

fn missing_project_of(_ &HostContext, _ &string) ?ProjectRes {
	panic(unavailable('project_of').msg())
}

fn missing_invoking_project(_ &HostContext) ?ProjectRes {
	panic(unavailable('invoking_project').msg())
}

fn missing_project_root(_ &HostContext, _ ProjectRes) !string {
	return unavailable('project_root')
}

fn missing_project_read(_ &HostContext, _ ProjectRes, _ &string) !string {
	return unavailable('project_read')
}

fn missing_project_read_bytes(_ &HostContext, _ ProjectRes, _ &string) ![]u8 {
	return unavailable('project_read_bytes')
}

fn missing_project_write(_ &HostContext, _ ProjectRes, _ &string, _ &string) ! {
	return unavailable('project_write')
}

fn missing_project_document(_ &HostContext, _ ProjectRes, _ &string) !Document {
	return unavailable('project_document')
}

fn missing_project_apply_document_edits(_ &HostContext, _ ProjectRes, _ &string, _ u64, _ &[]TextEdit) !u64 {
	return unavailable('project_apply_document_edits')
}

fn missing_invocation_project(_ &HostContext, _ InvocationRef) ?ProjectRes {
	panic(unavailable('invocation_project').msg())
}

fn missing_invocation_editor(_ &HostContext, _ InvocationRef) ?EditorRes {
	panic(unavailable('invocation_editor').msg())
}

fn missing_invocation_selected_paths(_ &HostContext, _ InvocationRef) []string {
	panic(unavailable('invocation_selected_paths').msg())
}

fn missing_editor_path(_ &HostContext, _ EditorRes) string {
	panic(unavailable('editor_path').msg())
}

fn missing_editor_language(_ &HostContext, _ EditorRes) string {
	panic(unavailable('editor_language').msg())
}

fn missing_editor_document(_ &HostContext, _ EditorRes) !Document {
	return unavailable('editor_document')
}

fn missing_editor_selections(_ &HostContext, _ EditorRes) ![]Range {
	return unavailable('editor_selections')
}

fn missing_editor_apply(_ &HostContext, _ EditorRes, _ u64, _ &[]TextEdit) !u64 {
	return unavailable('editor_apply')
}

fn missing_open_editors(_ &HostContext) ![]OpenEditor {
	return unavailable('open_editors')
}

fn missing_editor_open(_ &HostContext, _ &string, _ ?Range) ! {
	return unavailable('editor_open')
}

fn missing_editor_set_selections(_ &HostContext, _ EditorRes, _ &[]Range) ! {
	return unavailable('editor_set_selections')
}

fn missing_editor_reveal(_ &HostContext, _ EditorRes, _ Range) ! {
	return unavailable('editor_reveal')
}

fn missing_project_search_text(_ &HostContext, _ ProjectRes, _ &TextQuery, _ u32) !TextSearch {
	return unavailable('project_search_text')
}

fn missing_problems(_ &HostContext, _ &MaybeString) ![]WireFileProblems {
	return unavailable('problems')
}

fn missing_set_decorations(_ &HostContext, _ &string, _ &string, _ &[]Decoration) ! {
	return unavailable('set_decorations')
}

fn missing_set_markdown_decorations(_ &HostContext, _ &string, _ &string, _ &[]MarkdownDecoration) ! {
	return unavailable('set_markdown_decorations')
}

fn missing_set_styled_decorations(_ &HostContext, _ &string, _ &string, _ &[]StyledDecoration) ! {
	return unavailable('set_styled_decorations')
}

fn missing_clear_decorations(_ &HostContext, _ &string) ! {
	return unavailable('clear_decorations')
}

fn missing_set_file_decoration(_ &HostContext, _ &string, _ &string, _ &FileDecoration) ! {
	return unavailable('set_file_decoration')
}

fn missing_clear_file_decorations(_ &HostContext, _ &string) ! {
	return unavailable('clear_file_decorations')
}

fn missing_set_file_note(_ &HostContext, _ &string, _ &string, _ &string, _ &MaybeString) ! {
	return unavailable('set_file_note')
}

fn missing_set_file_icon(_ &HostContext, _ &string, _ &string, _ &string, _ &MaybeString) ! {
	return unavailable('set_file_icon')
}

fn missing_set_file_icons(_ &HostContext, _ &string, _ &[]Pair) ! {
	return unavailable('set_file_icons')
}

fn missing_vcs_log(_ &HostContext, _ ProjectRes, _ &MaybeString, _ u32) ![]CommitInfo {
	return unavailable('vcs_log')
}

fn missing_vcs_blame(_ &HostContext, _ ProjectRes, _ &string) ![]BlameLine {
	return unavailable('vcs_blame')
}

fn missing_vcs_diff(_ &HostContext, _ ProjectRes, _ &MaybeString, _ &MaybeString) !MaybeString {
	return unavailable('vcs_diff')
}

fn missing_vcs_status(_ &HostContext, _ ProjectRes) !MaybeRepositoryStatus {
	return unavailable('vcs_status')
}

fn missing_vcs_fetch(_ &HostContext, _ ProjectRes) ! {
	return unavailable('vcs_fetch')
}

fn missing_vcs_remotes(_ &HostContext, _ ProjectRes) ![]Pair {
	return unavailable('vcs_remotes')
}

fn missing_vcs_roots(_ &HostContext, _ ProjectRes) ![]string {
	return unavailable('vcs_roots')
}

fn missing_vcs_repository_at(_ &HostContext, _ ProjectRes, _ &string) !MaybeRepositoryInfo {
	return unavailable('vcs_repository_at')
}

fn missing_pending_commit(_ &HostContext) !MaybeCommitDraft {
	return unavailable('pending_commit')
}

fn missing_set_commit_message(_ &HostContext, _ u64, _ &string) ! {
	return unavailable('set_commit_message')
}

fn missing_subscribe_paths(_ &HostContext, _ &string, _ &[]string) ! {
	return unavailable('subscribe_paths')
}

fn missing_subscribe_paths_with_options(_ &HostContext, _ &string, _ &SubscriptionOptions) ! {
	return unavailable('subscribe_paths_with_options')
}

fn missing_subscribe(_ &HostContext, _ &string) ! {
	return unavailable('subscribe')
}

fn missing_watch_paths(_ &HostContext, _ &[]string) ! {
	return unavailable('watch_paths')
}

fn missing_unsubscribe(_ &HostContext, _ &string) {
	panic(unavailable('unsubscribe').msg())
}

fn missing_begin_task(_ &HostContext, _ &string, _ bool) TaskRes {
	panic(unavailable('begin_task').msg())
}

fn missing_task_report(_ &HostContext, _ TaskRes, _ u32, _ ?u32, _ &MaybeString) {
	panic(unavailable('task_report').msg())
}

fn missing_task_cancelled(_ &HostContext, _ TaskRes) bool {
	panic(unavailable('task_cancelled').msg())
}

fn missing_project_symbols(_ &HostContext, _ ProjectRes, _ &string, _ u32) ![]SymbolInfo {
	return unavailable('project_symbols')
}

fn missing_project_find(_ &HostContext, _ ProjectRes, _ &string, _ u32) ![]string {
	return unavailable('project_find')
}

fn missing_project_exists(_ &HostContext, _ ProjectRes, _ &string) !bool {
	return unavailable('project_exists')
}

fn missing_project_stat(_ &HostContext, _ ProjectRes, _ &string) !FileStat {
	return unavailable('project_stat')
}

fn missing_project_generation(_ &HostContext, _ ProjectRes) !u64 {
	return unavailable('project_generation')
}

fn missing_fs_read_file(_ &HostContext, _ &string) !string {
	return unavailable('fs_read_file')
}

fn missing_fs_read_bytes(_ &HostContext, _ &string) ![]u8 {
	return unavailable('fs_read_bytes')
}

fn missing_fs_stat(_ &HostContext, _ &string) !FileStat {
	return unavailable('fs_stat')
}

fn missing_fs_read_dir(_ &HostContext, _ &string) ![]DirEntry {
	return unavailable('fs_read_dir')
}

fn missing_fs_plugin_dir(_ &HostContext) !string {
	return unavailable('fs_plugin_dir')
}

fn missing_fs_write_file(_ &HostContext, _ &string, _ &string) ! {
	return unavailable('fs_write_file')
}

fn missing_fs_write_bytes(_ &HostContext, _ &string, _ &[]u8) ! {
	return unavailable('fs_write_bytes')
}

fn missing_publish_diagnostics(_ &HostContext, _ &string, _ &[]WireDiagnostic) ! {
	return unavailable('publish_diagnostics')
}

fn missing_fetch_stream(_ &HostContext, _ &WireRequest) !ResponseStreamRes {
	return unavailable('fetch_stream')
}

fn missing_response_stream_status(_ &HostContext, _ ResponseStreamRes) u16 {
	panic(unavailable('response_stream_status').msg())
}

fn missing_response_stream_headers(_ &HostContext, _ ResponseStreamRes) []WireHeader {
	panic(unavailable('response_stream_headers').msg())
}

fn missing_response_stream_read(_ &HostContext, _ ResponseStreamRes, _ u32, _ u32) !BodyChunk {
	return unavailable('response_stream_read')
}

fn missing_response_stream_close(_ &HostContext, _ ResponseStreamRes) {
	panic(unavailable('response_stream_close').msg())
}

fn missing_fetch(_ &HostContext, _ &WireRequest) !WireHttpResponse {
	return unavailable('fetch')
}

fn missing_websocket_connect(_ &HostContext, _ ProjectRes, _ &WireWebSocketRequest) !WebSocketRes {
	return unavailable('websocket_connect')
}

fn missing_websocket_id(_ &HostContext, _ WebSocketRes) u64 {
	panic(unavailable('websocket_id').msg())
}

fn missing_websocket_send(_ &HostContext, _ WebSocketRes, _ &[]u8) ! {
	return unavailable('websocket_send')
}

fn missing_websocket_drain(_ &HostContext, _ WebSocketRes, _ u32) !WebSocketBatch {
	return unavailable('websocket_drain')
}

fn missing_websocket_close(_ &HostContext, _ WebSocketRes) ! {
	return unavailable('websocket_close')
}

fn missing_secret_set(_ &HostContext, _ &string, _ &string) ! {
	return unavailable('secret_set')
}

fn missing_secret_delete(_ &HostContext, _ &string) ! {
	return unavailable('secret_delete')
}

fn missing_begin_loopback(_ &HostContext, _ &string) !LoopbackRes {
	return unavailable('begin_loopback')
}

fn missing_loopback_uri(_ &HostContext, _ LoopbackRes) string {
	panic(unavailable('loopback_uri').msg())
}

fn missing_loopback_wait(_ &HostContext, _ LoopbackRes, _ u32) !MaybeString {
	return unavailable('loopback_wait')
}

fn missing_output_append(_ &HostContext, _ &string, _ &string) ! {
	return unavailable('output_append')
}

fn missing_output_clear(_ &HostContext, _ &string) ! {
	return unavailable('output_clear')
}

fn missing_output_reveal(_ &HostContext, _ &string) ! {
	return unavailable('output_reveal')
}

fn missing_secret_is_set(_ &HostContext, _ &string) bool {
	panic(unavailable('secret_is_set').msg())
}

fn missing_refresh_view(_ &HostContext, _ &string) {
	panic(unavailable('refresh_view').msg())
}

fn missing_post_view_message(_ &HostContext, _ &string, _ &string) ! {
	return unavailable('post_view_message')
}

fn missing_database_upsert(_ &HostContext, _ ProjectRes, _ &PluginDataSource) ! {
	return unavailable('database_upsert')
}

fn missing_database_remove(_ &HostContext, _ ProjectRes, _ &string) ! {
	return unavailable('database_remove')
}

fn missing_database_sources(_ &HostContext, _ ProjectRes) ![]string {
	return unavailable('database_sources')
}

fn missing_database_credential(_ &HostContext, _ ProjectRes, _ &string, _ &string) ! {
	return unavailable('database_credential')
}

fn missing_database_connect(_ &HostContext, _ ProjectRes, _ &string) ! {
	return unavailable('database_connect')
}

fn missing_lsp_request(_ &HostContext, _ ProjectRes, _ &string, _ &string, _ &MaybeString) !string {
	return unavailable('lsp_request')
}

fn missing_lsp_notify(_ &HostContext, _ ProjectRes, _ &string, _ &string, _ &MaybeString) ! {
	return unavailable('lsp_notify')
}

fn missing_build_dependencies(_ &HostContext, _ ProjectRes, _ &MaybeString) ![]DependencyNode {
	return unavailable('build_dependencies')
}

fn missing_mcp_stdio_command(_ &HostContext) ?[]string {
	panic(unavailable('mcp_stdio_command').msg())
}

fn missing_register_run_target(_ &HostContext, _ ProjectRes, _ &PluginRunTarget) ! {
	return unavailable('register_run_target')
}

fn missing_register_run_target_with_overrides(_ &HostContext, _ ProjectRes, _ &PluginRunTargetWithOverrides) ! {
	return unavailable('register_run_target_with_overrides')
}

fn missing_unregister_run_target(_ &HostContext, _ ProjectRes, _ &string) {
	panic(unavailable('unregister_run_target').msg())
}

fn missing_start_run(_ &HostContext, _ &string, _ &[]string, _ bool) !string {
	return unavailable('start_run')
}

fn missing_start_run_with_options(_ &HostContext, _ &string, _ &[]string, _ &RunStartOptions) !string {
	return unavailable('start_run_with_options')
}

fn missing_open_terminal_session(_ &HostContext, _ &string, _ &string, _ &Command) !string {
	return unavailable('open_terminal_session')
}

fn missing_open_terminal_session_in(_ &HostContext, _ &string, _ &string, _ &Command, _ &string) !string {
	return unavailable('open_terminal_session_in')
}

fn missing_write_terminal(_ &HostContext, _ &string, _ &string) ! {
	return unavailable('write_terminal')
}

fn missing_open_content_tab(_ &HostContext, _ &ContentTab) ! {
	return unavailable('open_content_tab')
}

fn missing_reply_content_tab(_ &HostContext, _ &string, _ &ContentTabReply) ! {
	return unavailable('reply_content_tab')
}

fn missing_open_diff(_ &HostContext, _ &ContentDiff, _ &MaybeString) ! {
	return unavailable('open_diff')
}

fn missing_open_file_diff(_ &HostContext, _ &FileDiff, _ &MaybeString) ! {
	return unavailable('open_file_diff')
}

fn missing_open_terminal(_ &HostContext, _ &string, _ &string, _ &[]string) ! {
	return unavailable('open_terminal')
}

fn missing_open_log_tab(_ &HostContext, _ &string, _ &string, _ &ProcessLog) ! {
	return unavailable('open_log_tab')
}

fn missing_open_location(_ &HostContext, _ &string, _ u32, _ u32) ! {
	return unavailable('open_location')
}

fn missing_setting(_ &HostContext, _ &string) ?string {
	panic(unavailable('setting').msg())
}

fn missing_open_settings(_ &HostContext, _ &MaybeString) ! {
	return unavailable('open_settings')
}

fn missing_open_permissions(_ &HostContext) ! {
	return unavailable('open_permissions')
}

fn missing_extension_contributions(_ &HostContext, _ &string) ![]Contribution {
	return unavailable('extension_contributions')
}

fn missing_fork_agent_session(_ &HostContext, _ &string, _ &string, _ &string) !string {
	return unavailable('fork_agent_session')
}

fn missing_run_process(_ &HostContext, _ &string, _ &[]string, _ ?ProjectRes, _ &MaybeString) !ProcessOutput {
	return unavailable('run_process')
}

fn missing_run_command(_ &HostContext, _ &Command, _ ?ProjectRes, _ &MaybeString) !ProcessOutput {
	return unavailable('run_command')
}

fn missing_start(_ &HostContext, _ &Command, _ ?ProjectRes) !ChildRes {
	return unavailable('start')
}

fn missing_run_captured(_ &HostContext, _ &Command, _ ?ProjectRes, _ &MaybeString, _ ?ProcessOptions) !ProcessOutput {
	return unavailable('run_captured')
}

fn missing_start_stream(_ &HostContext, _ &Command, _ ?ProjectRes, _ ?ProcessOptions) !ChildRes {
	return unavailable('start_stream')
}

fn missing_child_poll(_ &HostContext, _ ChildRes, _ u32) !Chunk {
	return unavailable('child_poll')
}

fn missing_child_write(_ &HostContext, _ ChildRes, _ &string) ! {
	return unavailable('child_write')
}

fn missing_child_close_stdin(_ &HostContext, _ ChildRes) ! {
	return unavailable('child_close_stdin')
}

fn missing_child_kill(_ &HostContext, _ ChildRes) ! {
	return unavailable('child_kill')
}

fn missing_child_wait(_ &HostContext, _ ChildRes, _ u32) !Chunk {
	return unavailable('child_wait')
}

fn missing_release_resource(_ &HostContext, kind ResourceKind, id u64) {
	panic('SDK host cannot release ${kind} resource ${id}: adapter unavailable')
}
