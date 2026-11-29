module pluginapi

import time

// Every callback below is an original call into another Rust module.
// Defaults return an explicit dependency error; source-local algorithms live in this module.
pub struct NetworkChunk {
pub:
	bytes         []u8
	eof           bool
	error_message ?string
}

// Owned response lifetime cancels its one-hop transport when the response is discarded.
pub struct NetworkResponse implements Drop {
pub:
	status  u16
	headers []Pair
	chunks  chan NetworkChunk
pub mut:
	cancel CancellationToken = new_cancellation_token()
}

pub fn (mut response NetworkResponse) drop() { response.cancel.cancel() }

pub struct Services {
pub:
	database_settings         fn (DatabaseSource) !DatabaseSource            = missing_database_settings
	remember_database_project fn (&string, &string, &string) !               = missing_remember_database_project
	database_source           fn (&string, &string, &string) !DatabaseSource = missing_database_source
	database_disconnect       fn (&string, &string, bool) !                  = missing_database_disconnect
	credential_get            fn (&string) ?string                                              = missing_credential_get
	credential_set            fn (&string, &string) !                                           = missing_credential_set
	credential_delete         fn (&string) !                                                    = missing_credential_delete
	loopback_begin            fn (&string, &string, &string) !LoopbackStart                     = missing_loopback_begin
	loopback_wait             fn (&string, u64, time.Duration, &CancellationToken) !MaybeString = missing_loopback_wait
	loopback_close            fn (&string, u64) ! = missing_loopback_close
	loopback_forget_window    fn (&string) !      = missing_loopback_forget_window
	loopback_clear            fn (&string) !      = missing_loopback_clear
	ipc_connect               fn (&string, &string, &CancellationToken, time.Duration) !u64   = missing_ipc_connect
	ipc_write                 fn (&string, u64, []u8, &CancellationToken, time.Duration) !    = missing_ipc_write
	ipc_read                  fn (&string, u64, int, time.Duration, &CancellationToken) ![]u8 = missing_ipc_read
	ipc_close                 fn (&string, u64) ! = missing_ipc_close
	ipc_clear                 fn (&string) !      = missing_ipc_clear
	// Send exactly ONE HTTP hop. Redirects are followed only by request_worker after native grant checks.
	// The adapter must stop connection/body IO when cancel becomes cancelled, including blocked sends.
	http_send                fn (HttpRequest, &CancellationToken, bool) !NetworkResponse = missing_http_send
	http_stream_check        fn (&string) !                     = missing_http_stream_check
	http_stream_insert       fn (&string, NetworkResponse) !u64 = missing_http_stream_insert
	http_stream_read         fn (&string, u64, int, time.Duration, &CancellationToken) !HttpRead = missing_http_stream_read
	http_stream_close        fn (&string, u64) ! = missing_http_stream_close
	http_stream_clear        fn (&string) !      = missing_http_stream_clear
	websocket_connect        fn (&string, &string, WebSocketRequest, time.Duration) !u64 = missing_websocket_connect
	websocket_send           fn (&string, u64, []u8) !                    = missing_websocket_send
	websocket_drain          fn (&string, u64, int) !WebSocketBatch       = missing_websocket_drain
	websocket_close          fn (&string, u64) !                          = missing_websocket_close
	websocket_clear          fn (&string) !                               = missing_websocket_clear
	ledger_save              fn ([]Grant) !                               = missing_ledger_save
	register_run_target      fn (&string, &string, RunTargetSpec, ?u64) ! = missing_register_run_target
	unregister_run_target    fn (&string, &string, &string) !             = missing_unregister_run_target
	withdraw_run_targets     fn (&string) ! = missing_withdraw_run_targets
	run_configurations_clear fn (&string) ! = missing_run_configurations_clear
	watch_paths              fn (&string, &string, &string, []string) ! = missing_watch_paths
	watches_remove_plugin    fn (&string) ! = missing_watches_remove_plugin
	validate_path_filter     fn (&string, &[]string, ?time.Duration) ! = missing_validate_path_filter
	validate_tab             fn (&ContentTab) !                        = missing_validate_tab
	validate_reply           fn (&ContentReply) !                      = missing_validate_reply
	validate_file_diff       fn (&FileDiff) !                  = missing_validate_file_diff
	normalize_console_rules  fn ([]ConsoleRule) ![]ConsoleRule = missing_normalize_console_rules
	window_request           fn (&string, &string, Event, &CancellationToken, time.Duration) ! = missing_window_request
	terminal_write           fn (u64, &string) !                       = missing_terminal_write
	database_upsert          fn (&string, &string, DatabaseSource) !   = missing_database_upsert
	database_remove          fn (&string, &string, &string) !          = missing_database_remove
	database_sources         fn (&string, &string) ![]string           = missing_database_sources
	database_credential      fn (&string, &string, &string, &string) ! = missing_database_credential
	database_connect         fn (&string, &string, &string, &string, &CancellationToken, time.Duration) ! = missing_database_connect
	mcp_stdio                fn (&string, &string) !MaybeProcessCommand                              = missing_mcp_stdio
	repo_discover            fn (&string) ![]Repository                                              = missing_repo_discover
	repo_branch_info         fn (&Repository) !BranchInfo                                            = missing_repo_branch_info
	repo_status              fn (&Repository) ![]string                                              = missing_repo_status
	repo_remotes             fn (&Repository) ![]Pair                                                = missing_repo_remotes
	repo_fetch               fn (&Repository, &CancellationToken) !                                  = missing_repo_fetch
	repo_log                 fn (&Repository, &Scope, int, &CancellationToken) ![]RepoCommit         = missing_repo_log
	repo_blame               fn (&Repository, &string, &Scope, &string) ![]RepoBlame                 = missing_repo_blame
	repo_patch               fn (&Repository, &Scope, &Scope, int, &CancellationToken) !string       = missing_repo_patch
	repo_pending_changes     fn (&Repository, &CommitOptions, int, &WorkspaceHandle) ![]CommitChange = missing_repo_pending_changes
	glob_compile             fn (&string, bool) !GlobMatcher       = missing_glob_compile
	walk_open                fn (&string, WalkOptions) !FileWalker = missing_walk_open
	find_symbols_until       fn (&Project, &string, &[]string, int, &CancellationToken, i64) ![]SymbolInfo = missing_find_symbols_until
	vfs_load_text_bounded    fn (&string, int) !LoadedText                                     = missing_vfs_load_text_bounded
	vfs_load_text            fn (&string) !LoadedText                                          = missing_vfs_load_text
	vfs_encode               fn (&string, &string, bool) ![]u8                                 = missing_vfs_encode
	vfs_write_atomic         fn (&string, &[]u8) !                                             = missing_vfs_write_atomic
	vfs_save_text            fn (&string, &string, &string, bool) !                            = missing_vfs_save_text
	apply_sdk                fn (RunConfig, &Project) !RunConfig                               = missing_apply_sdk
	debug_adapter            fn (&Project, &string, &string) !MaybeString                      = missing_debug_adapter
	detect_language          fn (&Project, &string, &Scope) !string                            = missing_detect_language
	fork_session             fn (&Project, &string, &string, &string) !string                  = missing_fork_session
	search_project           fn (&Project, &TextQuery, int, &CancellationToken) !SearchSummary = missing_search_project
	match_ranges             fn (&string, &TextQuery) ![]MatchBytes = missing_match_ranges
	lsp_method_allowed       fn (&string) !bool                     = missing_lsp_method_allowed
	lsp_request              fn (&Project, &string, &string, &string, &Scope, bool, &CancellationToken, time.Duration) !string = missing_lsp_request
	build_analyze            fn (&Project, &string) !BuildGraph         = missing_build_analyze
	dependency_nodes         fn (&BuildGraph, &Scope) ![]DependencyNode = missing_dependency_nodes
}

fn missing_database_settings(source DatabaseSource) !DatabaseSource {
	_ = source
	return missing('plugins::database', 'settings')
}

fn missing_remember_database_project(plugin &string, root &string, id &string) ! {
	_ = plugin
	_ = root
	_ = id
	return missing('plugins::database', 'remember_database_project')
}

fn missing_database_source(plugin &string, root &string, id &string) !DatabaseSource {
	_ = plugin
	_ = root
	_ = id
	return missing('ide_db', 'plugin_source')
}

fn missing_database_disconnect(root &string, id &string, forget bool) ! {
	_ = root
	_ = id
	_ = forget
	return missing('ide_db', 'disconnect_source / forget_plugin_source')
}

fn missing_credential_get(key &string) ?string {
	_ = key
	return none
}

fn missing_credential_set(key &string, value &string) ! {
	_ = key
	_ = value
	return missing('ide_ssh::secrets', 'set')
}

fn missing_credential_delete(key &string) ! {
	_ = key
	return missing('ide_ssh::secrets', 'delete')
}

fn missing_loopback_begin(plugin &string, client &string, path &string) !LoopbackStart {
	_ = plugin
	_ = client
	_ = path
	return missing('plugins::loopback', 'begin')
}

fn missing_loopback_wait(plugin &string, id u64, timeout time.Duration, cancel &CancellationToken) !MaybeString {
	_ = plugin
	_ = id
	_ = timeout
	_ = cancel
	return missing('plugins::loopback', 'wait')
}

fn missing_loopback_close(plugin &string, id u64) ! {
	_ = plugin
	_ = id
	return missing('plugins::loopback', 'close')
}

fn missing_loopback_forget_window(client &string) ! {
	_ = client
	return missing('plugins::loopback', 'forget_window')
}

fn missing_loopback_clear(plugin &string) ! {
	_ = plugin
	return missing('plugins::loopback', 'clear')
}

fn missing_ipc_connect(plugin &string, name &string, cancel &CancellationToken, timeout time.Duration) !u64 {
	_ = plugin
	_ = name
	_ = cancel
	_ = timeout
	return missing('plugins::connections', 'connect')
}

fn missing_ipc_write(plugin &string, id u64, bytes []u8, cancel &CancellationToken, timeout time.Duration) ! {
	_ = plugin
	_ = id
	_ = bytes
	_ = cancel
	_ = timeout
	return missing('plugins::connections', 'write')
}

fn missing_ipc_read(plugin &string, id u64, max int, timeout time.Duration, cancel &CancellationToken) ![]u8 {
	_ = plugin
	_ = id
	_ = max
	_ = timeout
	_ = cancel
	return missing('plugins::connections', 'read')
}

fn missing_ipc_close(plugin &string, id u64) ! {
	_ = plugin
	_ = id
	return missing('plugins::connections', 'close')
}

fn missing_ipc_clear(plugin &string) ! {
	_ = plugin
	return missing('plugins::connections', 'clear')
}

fn missing_http_send(request HttpRequest, cancel &CancellationToken, headers_only bool) !NetworkResponse {
	_ = request
	_ = cancel
	_ = headers_only
	return missing('ide_http::client', 'send')
}

fn missing_http_stream_check(plugin &string) ! {
	_ = plugin
	return missing('plugins::http_streams', 'check')
}

fn missing_http_stream_insert(plugin &string, response NetworkResponse) !u64 {
	_ = plugin
	_ = response
	return missing('plugins::http_streams', 'insert')
}

fn missing_http_stream_read(plugin &string, id u64, max int, timeout time.Duration, cancel &CancellationToken) !HttpRead {
	_ = plugin
	_ = id
	_ = max
	_ = timeout
	_ = cancel
	return missing('plugins::http_streams', 'read')
}

fn missing_http_stream_close(plugin &string, id u64) ! {
	_ = plugin
	_ = id
	return missing('plugins::http_streams', 'close')
}

fn missing_http_stream_clear(plugin &string) ! {
	_ = plugin
	return missing('plugins::http_streams', 'clear')
}

fn missing_websocket_connect(plugin &string, root &string, request WebSocketRequest, timeout time.Duration) !u64 {
	_ = plugin
	_ = root
	_ = request
	_ = timeout
	return missing('plugins::websocket', 'connect')
}

fn missing_websocket_send(plugin &string, id u64, bytes []u8) ! {
	_ = plugin
	_ = id
	_ = bytes
	return missing('plugins::websocket', 'send')
}

fn missing_websocket_drain(plugin &string, id u64, limit int) !WebSocketBatch {
	_ = plugin
	_ = id
	_ = limit
	return missing('plugins::websocket', 'drain')
}

fn missing_websocket_close(plugin &string, id u64) ! {
	_ = plugin
	_ = id
	return missing('plugins::websocket', 'disconnect')
}

fn missing_websocket_clear(plugin &string) ! {
	_ = plugin
	return missing('plugins::websocket', 'disconnect_plugin')
}

fn missing_ledger_save(grants []Grant) ! {
	_ = grants
	return missing('ide_extension::Ledger', 'save')
}

fn missing_register_run_target(plugin &string, root &string, target RunTargetSpec, generation ?u64) ! {
	_ = plugin
	_ = root
	_ = target
	_ = generation
	return missing('plugins::execution', 'register_run_target')
}

fn missing_unregister_run_target(plugin &string, root &string, id &string) ! {
	_ = plugin
	_ = root
	_ = id
	return missing('plugins::execution', 'unregister_run_target')
}

fn missing_withdraw_run_targets(plugin &string) ! {
	_ = plugin
	return missing('plugins::execution', 'withdraw_run_targets')
}

fn missing_run_configurations_clear(plugin &string) ! {
	_ = plugin
	return missing('plugins::run_detectors', 'remove_plugin')
}

fn missing_watch_paths(plugin &string, client &string, project &string, paths []string) ! {
	_ = plugin
	_ = client
	_ = project
	_ = paths
	return missing('plugins::event_paths', 'set')
}

fn missing_watches_remove_plugin(plugin &string) ! {
	_ = plugin
	return missing('plugins::event_paths', 'remove_plugin')
}

fn missing_validate_path_filter(kind &string, globs &[]string, debounce ?time.Duration) ! {
	_ = kind
	_ = globs
	_ = debounce
	return missing('plugins::event_paths', 'PathFilter::with_debounce')
}

fn missing_validate_tab(tab &ContentTab) ! {
	_ = tab
	return missing('ide_plugin::execution', 'validate_tab')
}

fn missing_validate_reply(reply &ContentReply) ! {
	_ = reply
	return missing('ide_plugin::execution', 'validate_reply')
}

fn missing_validate_file_diff(diff &FileDiff) ! {
	_ = diff
	return missing('ide_plugin::execution', 'validate_file_diff')
}

fn missing_normalize_console_rules(rules []ConsoleRule) ![]ConsoleRule {
	_ = rules
	return missing('ide_console', 'normalize_plugin_rules')
}

fn missing_window_request(plugin &string, client &string, event Event, cancel &CancellationToken, timeout time.Duration) ! {
	_ = plugin
	_ = client
	_ = event
	_ = cancel
	_ = timeout
	return missing('plugins::execution', 'window_request')
}

fn missing_terminal_write(handle u64, text &string) ! {
	_ = handle
	_ = text
	return missing('Host::terminals', 'write')
}

fn missing_database_upsert(plugin &string, client &string, source DatabaseSource) ! {
	_ = plugin
	_ = client
	_ = source
	return missing('plugins::database', 'upsert')
}

fn missing_database_remove(plugin &string, root &string, id &string) ! {
	_ = plugin
	_ = root
	_ = id
	return missing('plugins::database', 'remove')
}

fn missing_database_sources(plugin &string, root &string) ![]string {
	_ = plugin
	_ = root
	return missing('ide_db', 'plugin_sources')
}

fn missing_database_credential(plugin &string, root &string, id &string, password &string) ! {
	_ = plugin
	_ = root
	_ = id
	_ = password
	return missing('Host::database', 'set_password')
}

fn missing_database_connect(plugin &string, root &string, client &string, id &string, cancel &CancellationToken, timeout time.Duration) ! {
	_ = plugin
	_ = root
	_ = client
	_ = id
	_ = cancel
	_ = timeout
	return missing('plugins::database', 'connect_database')
}

fn missing_mcp_stdio(client &string, root &string) !MaybeProcessCommand {
	_ = client
	_ = root
	return missing('ide_mcp', 'stdio_command')
}

fn missing_repo_discover(root &string) ![]Repository {
	_ = root
	return missing('ide_vcs::Repo', 'discover')
}

fn missing_repo_branch_info(repo &Repository) !BranchInfo {
	_ = repo
	return missing('ide_vcs::Repo', 'branch_info')
}

fn missing_repo_status(repo &Repository) ![]string {
	_ = repo
	return missing('ide_vcs::Repo', 'status')
}

fn missing_repo_remotes(repo &Repository) ![]Pair {
	_ = repo
	return missing('ide_vcs::Repo', 'remotes')
}

fn missing_repo_fetch(repo &Repository, cancel &CancellationToken) ! {
	_ = repo
	_ = cancel
	return missing('ide_vcs::Repo', 'fetch')
}

fn missing_repo_log(repo &Repository, path &Scope, limit int, cancel &CancellationToken) ![]RepoCommit {
	_ = repo
	_ = path
	_ = limit
	_ = cancel
	return missing('ide_vcs::Repo', 'log_cancellable')
}

fn missing_repo_blame(repo &Repository, path &string, text &Scope, encoding &string) ![]RepoBlame {
	_ = repo
	_ = path
	_ = text
	_ = encoding
	return missing('ide_vcs::Repo', 'blame')
}

fn missing_repo_patch(repo &Repository, path &Scope, against &Scope, max int, cancel &CancellationToken) !string {
	_ = repo
	_ = path
	_ = against
	_ = max
	_ = cancel
	return missing('ide_vcs::Repo', 'working_tree_patch')
}

fn missing_repo_pending_changes(repo &Repository, options &CommitOptions, budget int, workspace &WorkspaceHandle) ![]CommitChange {
	_ = repo
	_ = options
	_ = budget
	_ = workspace
	return missing('ide_vcs::Repo', 'pending_changes')
}

fn missing_vfs_load_text(path &string) !LoadedText {
	_ = path
	return missing('ide_vfs', 'load_text')
}

fn missing_vfs_encode(text &string, encoding &string, bom bool) ![]u8 {
	_ = text
	_ = encoding
	_ = bom
	return missing('ide_vfs', 'encode')
}

fn missing_vfs_save_text(path &string, text &string, encoding &string, bom bool) ! {
	_ = path
	_ = text
	_ = encoding
	_ = bom
	return missing('ide_vfs', 'save_text')
}

fn missing_apply_sdk(config RunConfig, project &Project) !RunConfig {
	_ = config
	_ = project
	return missing('ide_sdk::apply', 'apply_to_run_configs')
}

fn missing_debug_adapter(project &Project, language &string, path &string) !MaybeString {
	_ = project
	_ = language
	_ = path
	return missing('Project::languages', 'debugger')
}

fn missing_detect_language(project &Project, path &string, first_line &Scope) !string {
	_ = project
	_ = path
	_ = first_line
	return missing('Project::languages', 'detect')
}

fn missing_fork_session(project &Project, agent &string, session &string, cwd &string) !string {
	_ = project
	_ = agent
	_ = session
	_ = cwd
	return missing('Project::agents', 'fork_session')
}

fn missing_search_project(project &Project, query &TextQuery, max int, cancel &CancellationToken) !SearchSummary {
	_ = project
	_ = query
	_ = max
	_ = cancel
	return missing('ops::search', 'search_project')
}

fn missing_match_ranges(text &string, query &TextQuery) ![]MatchBytes {
	_ = text
	_ = query
	return missing('ide_search', 'match_ranges')
}

fn missing_lsp_method_allowed(method &string) !bool {
	_ = method
	return missing('ide_lsp', 'plugin_method_allowed')
}

fn missing_lsp_request(project &Project, root &string, server &string, method &string, params &Scope, notify bool, cancel &CancellationToken, timeout time.Duration) !string {
	_ = project
	_ = root
	_ = server
	_ = method
	_ = params
	_ = notify
	_ = cancel
	_ = timeout
	return missing('Project::lsp', 'server_request')
}

fn missing_build_analyze(project &Project, root &string) !BuildGraph {
	_ = project
	_ = root
	return missing('ops::build', 'analyzed_dependencies')
}

fn missing_dependency_nodes(graph &BuildGraph, module_name &Scope) ![]DependencyNode {
	_ = graph
	_ = module_name
	return missing('plugins::build_graph', 'dependency_nodes')
}

fn missing_vfs_write_atomic(path &string, bytes &[]u8) ! {
	_ = path
	_ = bytes
	return missing('ide_vfs', 'write_atomic')
}

fn missing_walk_open(root &string, options WalkOptions) !FileWalker {
	_ = root
	_ = options
	return missing('ignore', 'WalkBuilder')
}

fn missing_find_symbols_until(project &Project, query &string, roots &[]string, limit int, cancel &CancellationToken, until i64) ![]SymbolInfo {
	_ = project
	_ = query
	_ = roots
	_ = limit
	_ = cancel
	_ = until
	return missing('ide_index', 'find_symbols_until')
}

fn missing_vfs_load_text_bounded(path &string, max int) !LoadedText {
	_ = path
	_ = max
	return missing('documents', 'load_file_bounded')
}

fn missing_windows_stdio() ! {
	return missing('native Windows process adapter', 'supervised_stdio')
}

pub fn missing_ui2_publish(events []Event) ! {
	_ = events
	return missing('native ui2 event consumer', 'publish')
}

fn missing_glob_compile(pattern &string, literal_separator bool) !GlobMatcher {
	_ = pattern
	_ = literal_separator
	return missing('globset', 'GlobBuilder::compile_matcher')
}
