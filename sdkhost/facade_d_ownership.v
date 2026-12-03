module sdkhost

// L1280:upsert_data_source — Project::upsert_data_source
pub fn (s &Project) upsert_data_source(source &PluginDataSource) ! {
	s.client.imp_database_upsert(s.inner, source) or { return err }
}

// L1284:remove_data_source — Project::remove_data_source
pub fn (s &Project) remove_data_source(id &string) ! {
	s.client.imp_database_remove(s.inner, id) or { return err }
}

// L1288:data_sources — Project::data_sources
pub fn (s &Project) data_sources() ![]string {
	return s.client.imp_database_sources(s.inner) or { return err }
}

// L1294:generation — Project::generation
pub fn (s &Project) generation() !u64 {
	return s.client.imp_project_generation(s.inner) or { return err }
}

// L1298:set_data_source_credential — Project::set_data_source_credential
pub fn (s &Project) set_data_source_credential(id &string, password &string) ! {
	s.client.imp_database_credential(s.inner, id, password) or { return err }
}

// L1302:connect_data_source — Project::connect_data_source
pub fn (s &Project) connect_data_source(id &string) ! {
	s.client.imp_database_connect(s.inner, id) or { return err }
}

// L1313:language_server_request — Project::language_server_request
pub fn (s &Project) language_server_request(server &string, method &string, params &MaybeString) !string {
	return s.client.imp_lsp_request(s.inner, server, method, params) or { return err }
}

// L1317:language_server_notify — Project::language_server_notify
pub fn (s &Project) language_server_notify(server &string, method &string, params &MaybeString) ! {
	s.client.imp_lsp_notify(s.inner, server, method, params) or { return err }
}

// L1327:build_dependencies — Project::build_dependencies
pub fn (s &Project) build_dependencies(module_name &MaybeString) ![]DependencyNode {
	return s.client.imp_build_dependencies(s.inner, module_name) or { return err }
}

// L1333:search_text — Project::search_text
pub fn (s &Project) search_text(query &TextQuery, limit u32) !TextSearch {
	return s.client.imp_project_search_text(s.inner, query, limit) or { return err }
}

// L1337:vcs_log — Project::vcs_log
pub fn (s &Project) vcs_log(path &MaybeString, limit u32) ![]CommitInfo {
	return s.client.imp_vcs_log(s.inner, path, limit) or { return err }
}

// L1341:vcs_blame — Project::vcs_blame
pub fn (s &Project) vcs_blame(path &string) ![]BlameLine {
	return s.client.imp_vcs_blame(s.inner, path) or { return err }
}

// L1345:vcs_diff — Project::vcs_diff
pub fn (s &Project) vcs_diff(path &MaybeString, against &MaybeString) !MaybeString {
	return s.client.imp_vcs_diff(s.inner, path, against) or { return err }
}

// L1353:notify — Project::notify
pub fn (s &Project) notify(level NotificationLevel, title &string, body &string, actions &[]NotificationAction) ! {
	s.client.imp_notify_project(s.inner, level, title, body, actions) or { return err }
}

// L1364:root — Project::root
pub fn (s &Project) root() !string {
	return s.client.imp_project_root(s.inner) or { return err }
}

// L1371:read_file — Project::read_file
pub fn (s &Project) read_file(path &string) !string {
	return s.client.imp_project_read(s.inner, path) or { return err }
}

// L1379:read_bytes — Project::read_bytes
pub fn (s &Project) read_bytes(path &string) ![]u8 {
	return s.client.imp_project_read_bytes(s.inner, path) or { return err }
}

// L1385:document — Project::document
pub fn (s &Project) document(path &string) !Document {
	return s.client.imp_project_document(s.inner, path) or { return err }
}

// L1391:apply_document_edits — Project::apply_document_edits
pub fn (s &Project) apply_document_edits(path &string, version u64, edits &[]TextEdit) !u64 {
	return s.client.imp_project_apply_document_edits(s.inner, path, version, edits) or { return err }
}

// L1400:write_file — Project::write_file
pub fn (s &Project) write_file(path &string, text &string) ! {
	s.client.imp_project_write(s.inner, path, text) or { return err }
}

// L1407:exists — Project::exists
pub fn (s &Project) exists(path &string) !bool {
	return s.client.imp_project_exists(s.inner, path) or { return err }
}

// L1413:stat — Project::stat
pub fn (s &Project) stat(path &string) !FileStat {
	return s.client.imp_project_stat(s.inner, path) or { return err }
}

// L1418:vcs_status — Project::vcs_status
pub fn (s &Project) vcs_status() !MaybeRepositoryStatus {
	return s.client.imp_vcs_status(s.inner) or { return err }
}

// L1423:vcs_remotes — Project::vcs_remotes
pub fn (s &Project) vcs_remotes() ![]Pair {
	return s.client.imp_vcs_remotes(s.inner) or { return err }
}

// L1428:vcs_roots — Project::vcs_roots
pub fn (s &Project) vcs_roots() ![]string {
	return s.client.imp_vcs_roots(s.inner) or { return err }
}

// L1434:vcs_repository_at — Project::vcs_repository_at
pub fn (s &Project) vcs_repository_at(path &string) !MaybeRepositoryInfo {
	return s.client.imp_vcs_repository_at(s.inner, path) or { return err }
}

// L1439:vcs_fetch — Project::vcs_fetch
pub fn (s &Project) vcs_fetch() ! {
	s.client.imp_vcs_fetch(s.inner) or { return err }
}

// L1445:find_files — Project::find_files
pub fn (s &Project) find_files(glob &string, limit u32) ![]string {
	return s.client.imp_project_find(s.inner, glob, limit) or { return err }
}

// L1456:symbols — Project::symbols
pub fn (s &Project) symbols(query &string, limit u32) ![]SymbolInfo {
	return s.client.imp_project_symbols(s.inner, query, limit) or { return err }
}

// L1461:run_process — Project::run_process
pub fn (s &Project) run_process(program &string, args &[]string, stdin &MaybeString) !ProcessOutput {
	return s.client.imp_run_process(program, args, s.inner, stdin) or { return err }
}

// L1475:pending_commit — pending_commit
pub fn (h &Client) pending_commit() !MaybeCommitDraft {
	return h.imp_pending_commit() or { return err }
}

// L1483:set_commit_message — set_commit_message
pub fn (h &Client) set_commit_message(revision u64, message &string) ! {
	h.imp_set_commit_message(revision, message) or { return err }
}

// L1489:publish_diagnostics — publish_diagnostics
pub fn (h &Client) publish_diagnostics(path &string, items &[]Diagnostic) ! {
	h.imp_publish_diagnostics(path, items) or { return err }
}

// L1496:fetch — fetch
pub fn (h &Client) fetch(request &HttpRequest) !HttpResponse {
	return h.imp_fetch(request) or { return err }
}

// L1524:status — ResponseStream::status
pub fn (s &ResponseStream) status() u16 {
	return s.client.imp_response_stream_status(s.inner)
}

// L1527:headers — ResponseStream::headers
pub fn (s &ResponseStream) headers() []Pair {
	return s.client.imp_response_stream_headers(s.inner)
}

// L1541:close — ResponseStream::close
pub fn (s &ResponseStream) close() {
	s.client.imp_response_stream_close(s.inner)
}

// L1568:id — WebSocket::id
pub fn (s &WebSocket) id() u64 {
	return s.client.imp_websocket_id(s.inner)
}

// L1571:send — WebSocket::send
pub fn (s &WebSocket) send(bytes &[]u8) ! {
	s.client.imp_websocket_send(s.inner, bytes) or { return err }
}

// L1574:drain — WebSocket::drain
pub fn (s &WebSocket) drain(limit u32) !WebSocketBatch {
	return s.client.imp_websocket_drain(s.inner, limit) or { return err }
}

// L1577:close — WebSocket::close
pub fn (s &WebSocket) close() ! {
	s.client.imp_websocket_close(s.inner) or { return err }
}

// L1592:secret_is_set — secret_is_set
pub fn (h &Client) secret_is_set(name &string) bool {
	return h.imp_secret_is_set(name)
}

// L1597:refresh_view — refresh_view
pub fn (h &Client) refresh_view(view &string) {
	h.imp_refresh_view(view)
}

// L1602:post_view_message — post_view_message
pub fn (h &Client) post_view_message(view &string, message &string) ! {
	h.imp_post_view_message(view, message) or { return err }
}

// L1609:open_terminal — open_terminal
pub fn (h &Client) open_terminal(title &string, program &string, args &[]string) ! {
	h.imp_open_terminal(title, program, args) or { return err }
}

// L1617:open_log_tab — open_log_tab
pub fn (h &Client) open_log_tab(key &string, title &string, log &ProcessLog) ! {
	h.imp_open_log_tab(key, title, log) or { return err }
}

// L1621:open_location — open_location
pub fn (h &Client) open_location(path &string, line u32, column u32) ! {
	h.imp_open_location(path, line, column) or { return err }
}

// L1627:setting — setting
pub fn (h &Client) setting(key &string) ?string {
	return h.imp_setting(key)
}

// L1637:open_settings — open_settings
pub fn (h &Client) open_settings(page &MaybeString) ! {
	h.imp_open_settings(page) or { return err }
}

// L1644:open_permissions — open_permissions
pub fn (h &Client) open_permissions() ! {
	h.imp_open_permissions() or { return err }
}

// L1667:run_process — run_process
pub fn (h &Client) run_process(program &string, args &[]string, stdin &MaybeString) !ProcessOutput {
	return h.imp_run_process(program, args, none, stdin) or { return err }
}

// L1732:poll — Child::poll
pub fn (s &Child) poll(max_bytes u32) !Chunk {
	return s.client.imp_child_poll(s.inner, max_bytes) or { return err }
}

// L1737:write — Child::write
pub fn (s &Child) write(text &string) ! {
	s.client.imp_child_write(s.inner, text) or { return err }
}

// L1742:close_stdin — Child::close_stdin
pub fn (s &Child) close_stdin() ! {
	s.client.imp_child_close_stdin(s.inner) or { return err }
}

// L1747:kill — Child::kill
pub fn (s &Child) kill() ! {
	s.client.imp_child_kill(s.inner) or { return err }
}

// L1753:wait — Child::wait
pub fn (s &Child) wait(timeout_ms u32) !Chunk {
	return s.client.imp_child_wait(s.inner, timeout_ms) or { return err }
}

// L1760:run_command — run_command
pub fn (h &Client) run_command(cmd &Command, project ?&Project, stdin &MaybeString) !ProcessOutput {
	if p := project { h.check_project(p) or { return err } }
	project_id := if p := project { ?ProjectRes(p.inner) } else { ?ProjectRes(none) }
	return h.imp_run_command(cmd, project_id, stdin) or { return err }
}

// L1774:run_captured — run_captured
pub fn (h &Client) run_captured(cmd &Command, project ?&Project, stdin &MaybeString, options ?ProcessOptions) !ProcessOutput {
	if p := project { h.check_project(p) or { return err } }
	project_id := if p := project { ?ProjectRes(p.inner) } else { ?ProjectRes(none) }
	return h.imp_run_captured(cmd, project_id, stdin, options) or { return err }
}

// L1820:set_selections — TextEditor::set_selections
pub fn (s &TextEditor) set_selections(ranges &[]Range) ! {
	s.client.imp_editor_set_selections(s.inner, ranges) or { return err }
}

// L1824:reveal — TextEditor::reveal
pub fn (s &TextEditor) reveal(range Range) ! {
	s.client.imp_editor_reveal(s.inner, range) or { return err }
}

// L1828:path — TextEditor::path
pub fn (s &TextEditor) path() string {
	return s.client.imp_editor_path(s.inner)
}

// L1832:language — TextEditor::language
pub fn (s &TextEditor) language() string {
	return s.client.imp_editor_language(s.inner)
}

// L1837:document — TextEditor::document
pub fn (s &TextEditor) document() !Document {
	return s.client.imp_editor_document(s.inner) or { return err }
}

// L1842:selections — TextEditor::selections
pub fn (s &TextEditor) selections() ![]Range {
	return s.client.imp_editor_selections(s.inner) or { return err }
}

// L1849:apply_edits — TextEditor::apply_edits
pub fn (s &TextEditor) apply_edits(version u64, edits &[]TextEdit) !u64 {
	return s.client.imp_editor_apply(s.inner, version, edits) or { return err }
}

// L1886:report — Task::report
pub fn (s &Task) report(done u32, total ?u32, message &MaybeString) {
	s.client.imp_task_report(s.inner, done, total, message)
}

// L1891:is_cancelled — Task::is_cancelled
pub fn (s &Task) is_cancelled() bool {
	return s.client.imp_task_cancelled(s.inner)
}

// L1902:log — log
pub fn (h &Client) log(level LogLevel, message &string) {
	h.imp_log(level, message)
}

// L1908:notify — notify
pub fn (h &Client) notify(level NotificationLevel, title &string, body &string) {
	h.imp_notify(level, title, body)
}

// L1913:set_status_item — set_status_item
pub fn (h &Client) set_status_item(id &string, item &StatusItem) {
	h.imp_set_status_item(id, item)
}

// L1917:remove_status_item — remove_status_item
pub fn (h &Client) remove_status_item(id &string) {
	h.imp_remove_status_item(id)
}

// L1927:set_console_rules — set_console_rules
pub fn (h &Client) set_console_rules(rules &[]ConsoleRule) ! {
	h.imp_set_console_rules(rules) or { return err }
}

// L1935:set_context — set_context
pub fn (h &Client) set_context(key &string, value ContextValue) ! {
	h.imp_set_context(key, value) or { return err }
}

// L1940:remove_context — remove_context
pub fn (h &Client) remove_context(key &string) {
	h.imp_remove_context(key)
}

// L1945:copy_to_clipboard — copy_to_clipboard
pub fn (h &Client) copy_to_clipboard(text &string) ! {
	h.imp_copy_to_clipboard(text) or { return err }
}

// L1954:read_clipboard — read_clipboard
pub fn (h &Client) read_clipboard() !ClipboardContent {
	return h.imp_read_clipboard() or { return err }
}

// L1959:open_url — open_url
pub fn (h &Client) open_url(url &string) ! {
	h.imp_open_url(url) or { return err }
}

// L1968:pick — pick
pub fn (h &Client) pick(title &string, items &[]PickItem) !MaybeString {
	return h.imp_pick(title, items) or { return err }
}

// L1973:pick_many — pick_many
pub fn (h &Client) pick_many(title &string, items &[]PickItem) !MaybeStrings {
	return h.imp_pick_many(title, items) or { return err }
}

// L1979:input — input
pub fn (h &Client) input(prompt &string, value &MaybeString) !MaybeString {
	return h.imp_input(prompt, value) or { return err }
}

// L1986:input_multiline — input_multiline
pub fn (h &Client) input_multiline(prompt &string, value &MaybeString) !MaybeString {
	return h.imp_input_multiline(prompt, value) or { return err }
}

// L1992:confirm — confirm
pub fn (h &Client) confirm(title &string, body &string) !bool {
	return h.imp_confirm(title, body) or { return err }
}

// L1998:reveal_view — reveal_view
pub fn (h &Client) reveal_view(view &string) ! {
	h.imp_reveal_view(view) or { return err }
}

// L2007:locale — locale
pub fn (h &Client) locale() string {
	return h.imp_locale()
}

// L2014:subscribe_paths — subscribe_paths
pub fn (h &Client) subscribe_paths(kind &string, globs &[]string) ! {
	h.imp_subscribe_paths(kind, globs) or { return err }
}

// L2020:subscribe_paths_with_options — subscribe_paths_with_options
pub fn (h &Client) subscribe_paths_with_options(kind &string, options &SubscriptionOptions) ! {
	h.imp_subscribe_paths_with_options(kind, options) or { return err }
}

// L2027:subscribe — subscribe
pub fn (h &Client) subscribe(kind EventKind) ! {
	h.imp_subscribe(kind) or { return err }
}

// L2031:unsubscribe — unsubscribe
pub fn (h &Client) unsubscribe(kind EventKind) {
	h.imp_unsubscribe(kind)
}

// L2050:watch_paths — watch_paths
pub fn (h &Client) watch_paths(paths &[]string) ! {
	h.imp_watch_paths(paths) or { return err }
}

// L2069:plugin_dir — fs::plugin_dir
pub fn (h &Client) fs_plugin_dir() !string {
	return h.imp_fs_plugin_dir() or { return err }
}

// L2083:read_file — fs::read_file
pub fn (h &Client) fs_read_file(path &string) !string {
	return h.imp_fs_read_file(path) or { return err }
}

// L2088:read_bytes — fs::read_bytes
pub fn (h &Client) fs_read_bytes(path &string) ![]u8 {
	return h.imp_fs_read_bytes(path) or { return err }
}

// L2093:stat — fs::stat
pub fn (h &Client) fs_stat(path &string) !FileStat {
	return h.imp_fs_stat(path) or { return err }
}

// L2099:read_dir — fs::read_dir
pub fn (h &Client) fs_read_dir(path &string) ![]DirEntry {
	return h.imp_fs_read_dir(path) or { return err }
}

// L2110:write_file — fs::write_file
pub fn (h &Client) fs_write_file(path &string, text &string) ! {
	h.imp_fs_write_file(path, text) or { return err }
}

// L2116:write_bytes — fs::write_bytes
pub fn (h &Client) fs_write_bytes(path &string, bytes &[]u8) ! {
	h.imp_fs_write_bytes(path, bytes) or { return err }
}

// L2127:get — storage::get
pub fn (h &Client) storage_get(key &string) !MaybeString {
	return h.imp_storage_get(key) or { return err }
}

// L2131:set — storage::set
pub fn (h &Client) storage_set(key &string, value &string) ! {
	h.imp_storage_set(key, value) or { return err }
}

// L2135:delete — storage::delete
pub fn (h &Client) storage_delete(key &string) ! {
	h.imp_storage_delete(key) or { return err }
}

// L2140:keys — storage::keys
pub fn (h &Client) storage_keys(prefix &string) ![]string {
	return h.imp_storage_keys(prefix) or { return err }
}

// L2151:pick_directory — pick_directory
pub fn (h &Client) pick_directory(title &string, initial &MaybeString) !MaybeString {
	return h.imp_pick_directory(title, initial) or { return err }
}

// L2157:pick_file — pick_file
pub fn (h &Client) pick_file(title &string, dialog &FileDialog) !MaybeString {
	return h.imp_pick_file(title, dialog) or { return err }
}

// L2165:open_project — open_project
pub fn (h &Client) open_project(path &string, new_window bool) ! {
	h.imp_open_project(path, new_window) or { return err }
}

// L2172:notify_with_actions — notify_with_actions
pub fn (h &Client) notify_with_actions(level NotificationLevel, title &string, body &string, actions &[]NotificationAction) ! {
	h.imp_notify_with_actions(level, title, body, actions) or { return err }
}

// L2188:set_window_status_item — set_window_status_item
pub fn (h &Client) set_window_status_item(id &string, item &StatusItem) ! {
	h.imp_set_window_status_item(id, item) or { return err }
}

// L2192:remove_window_status_item — remove_window_status_item
pub fn (h &Client) remove_window_status_item(id &string) ! {
	h.imp_remove_window_status_item(id) or { return err }
}

// L2201:set_status_item_menu — set_status_item_menu
pub fn (h &Client) set_status_item_menu(id &string, item &StatusItem, menu &[]StatusMenuEntry) ! {
	h.imp_set_status_item_menu(id, item, menu) or { return err }
}

// L2206:set_window_status_item_menu — set_window_status_item_menu
pub fn (h &Client) set_window_status_item_menu(id &string, item &StatusItem, menu &[]StatusMenuEntry) ! {
	h.imp_set_window_status_item_menu(id, item, menu) or { return err }
}

// L2216:write — Connection::write
pub fn (s &Connection) write(bytes &[]u8) ! {
	s.client.imp_ipc_write(s.inner, bytes) or { return err }
}

// L2220:read — Connection::read
pub fn (s &Connection) read(max_bytes u32, timeout_ms u32) ![]u8 {
	return s.client.imp_ipc_read(s.inner, max_bytes, timeout_ms) or { return err }
}

// L2224:close — Connection::close
pub fn (s &Connection) close() ! {
	s.client.imp_ipc_close(s.inner) or { return err }
}

// L2237:execute_command — execute_command
pub fn (h &Client) execute_command(id &string, arg &MaybeString) !MaybeString {
	return h.imp_execute_command(id, arg) or { return err }
}

// L2242:secret_set — secret_set
pub fn (h &Client) secret_set(name &string, value &string) ! {
	h.imp_secret_set(name, value) or { return err }
}

// L2246:secret_delete — secret_delete
pub fn (h &Client) secret_delete(name &string) ! {
	h.imp_secret_delete(name) or { return err }
}

// L2255:redirect_uri — Loopback::redirect_uri
pub fn (s &Loopback) redirect_uri() string {
	return s.client.imp_loopback_uri(s.inner)
}

// L2259:wait — Loopback::wait
pub fn (s &Loopback) wait(timeout_ms u32) !MaybeString {
	return s.client.imp_loopback_wait(s.inner, timeout_ms) or { return err }
}

// L2269:output_append — output_append
pub fn (h &Client) output_append(channel &string, text &string) ! {
	h.imp_output_append(channel, text) or { return err }
}

// L2273:output_clear — output_clear
pub fn (h &Client) output_clear(channel &string) ! {
	h.imp_output_clear(channel) or { return err }
}

// L2277:output_reveal — output_reveal
pub fn (h &Client) output_reveal(channel &string) ! {
	h.imp_output_reveal(channel) or { return err }
}

// L2282:open_editors — open_editors
pub fn (h &Client) open_editors() ![]OpenEditor {
	return h.imp_open_editors() or { return err }
}

// L2288:open_editor — open_editor
pub fn (h &Client) open_editor(path &string, selection ?Range) ! {
	h.imp_editor_open(path, selection) or { return err }
}

// L2292:problems — problems
pub fn (h &Client) problems(path &MaybeString) ![]FileProblems {
	return h.imp_problems(path) or { return err }
}

// L2296:set_decorations — set_decorations
pub fn (h &Client) set_decorations(path &string, set &string, items &[]Decoration) ! {
	h.imp_set_decorations(path, set, items) or { return err }
}

// L2301:set_markdown_decorations — set_markdown_decorations
pub fn (h &Client) set_markdown_decorations(path &string, set &string, items &[]MarkdownDecoration) ! {
	h.imp_set_markdown_decorations(path, set, items) or { return err }
}

// L2307:set_styled_decorations — set_styled_decorations
pub fn (h &Client) set_styled_decorations(path &string, set &string, items &[]StyledDecoration) ! {
	h.imp_set_styled_decorations(path, set, items) or { return err }
}

// L2311:clear_decorations — clear_decorations
pub fn (h &Client) clear_decorations(set &string) ! {
	h.imp_clear_decorations(set) or { return err }
}

// L2315:set_file_decoration — set_file_decoration
pub fn (h &Client) set_file_decoration(path &string, set &string, item &FileDecoration) ! {
	h.imp_set_file_decoration(path, set, item) or { return err }
}

// L2319:clear_file_decorations — clear_file_decorations
pub fn (h &Client) clear_file_decorations(set &string) ! {
	h.imp_clear_file_decorations(set) or { return err }
}

// L2324:set_file_note — set_file_note
pub fn (h &Client) set_file_note(path &string, set &string, note &string, tooltip &MaybeString) ! {
	h.imp_set_file_note(path, set, note, tooltip) or { return err }
}

// L2329:set_file_icon — set_file_icon
pub fn (h &Client) set_file_icon(path &string, set &string, icon &string, tooltip &MaybeString) ! {
	h.imp_set_file_icon(path, set, icon, tooltip) or { return err }
}

// L2334:set_file_icons — set_file_icons
pub fn (h &Client) set_file_icons(set &string, items &[]Pair) ! {
	h.imp_set_file_icons(set, items) or { return err }
}

// L2339:start_run — start_run
pub fn (h &Client) start_run(config &string, args &[]string, debug bool) !string {
	return h.imp_start_run(config, args, debug) or { return err }
}

// L2343:start_run_with_options — start_run_with_options
pub fn (h &Client) start_run_with_options(config &string, args &[]string, options &RunStartOptions) !string {
	return h.imp_start_run_with_options(config, args, options) or { return err }
}

// L2351:open_terminal_session — open_terminal_session
pub fn (h &Client) open_terminal_session(key &string, title &string, cmd &Command) !string {
	return h.imp_open_terminal_session(key, title, cmd) or { return err }
}

// L2357:open_terminal_session_in — open_terminal_session_in
pub fn (h &Client) open_terminal_session_in(key &string, title &string, cmd &Command, cwd &string) !string {
	return h.imp_open_terminal_session_in(key, title, cmd, cwd) or { return err }
}

// L2361:write_terminal — write_terminal
pub fn (h &Client) write_terminal(key &string, text &string) ! {
	h.imp_write_terminal(key, text) or { return err }
}

// L2365:open_content_tab — open_content_tab
pub fn (h &Client) open_content_tab(tab &ContentTab) ! {
	h.imp_open_content_tab(tab) or { return err }
}

// L2369:reply_content_tab — reply_content_tab
pub fn (h &Client) reply_content_tab(request &string, reply &ContentTabReply) ! {
	h.imp_reply_content_tab(request, reply) or { return err }
}

// L2374:open_diff — open_diff
pub fn (h &Client) open_diff(diff &ContentDiff, file_name &MaybeString) ! {
	h.imp_open_diff(diff, file_name) or { return err }
}

// L2379:open_file_diff — open_file_diff
pub fn (h &Client) open_file_diff(diff &FileDiff, file_name &MaybeString) ! {
	h.imp_open_file_diff(diff, file_name) or { return err }
}

// L2384:register_run_target — register_run_target
pub fn (h &Client) register_run_target(project &Project, target &PluginRunTarget) ! {
	h.check_project(project) or { return err }
	h.imp_register_run_target(project.inner, target) or { return err }
}

// L2389:register_run_target_with_overrides — register_run_target_with_overrides
pub fn (h &Client) register_run_target_with_overrides(project &Project, target &PluginRunTargetWithOverrides) ! {
	h.check_project(project) or { return err }
	h.imp_register_run_target_with_overrides(project.inner, target) or { return err }
}

// L2396:unregister_run_target — unregister_run_target
pub fn (h &Client) unregister_run_target(project &Project, id &string) {
	h.check_project(project) or { panic(err) }
	h.imp_unregister_run_target(project.inner, id)
}

// L2401:mcp_stdio_command — mcp_stdio_command
pub fn (h &Client) mcp_stdio_command() ?[]string {
	return h.imp_mcp_stdio_command()
}

// L2411:extension_contributions — extension_contributions
pub fn (h &Client) extension_contributions(point &string) ![]Contribution {
	return h.imp_extension_contributions(point) or { return err }
}

// L2422:fork_agent_session — fork_agent_session
pub fn (h &Client) fork_agent_session(agent &string, session_id &string, cwd &string) !string {
	return h.imp_fork_agent_session(agent, session_id, cwd) or { return err }
}
