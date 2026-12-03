module sdkhost

// L42:log — imp::log
fn (h &Client) imp_log(level LogLevel, message &string) {
	h.host.get().log(&h.host.get().context, level, message)
}

// L54:notify — imp::notify
fn (h &Client) imp_notify(level NotificationLevel, title &string, body &string) {
	h.host.get().notify(&h.host.get().context, level, title, body)
}

// L64:notify_with_actions — imp::notify_with_actions
fn (h &Client) imp_notify_with_actions(level NotificationLevel, title &string, body &string, actions &[]NotificationAction) ! {
	wire_actions := actions.clone()
	h.host.get().notify_with_actions(&h.host.get().context, level, title, body, &wire_actions) or { return host_error(err) }
}

// L86:notify_project — imp::notify_project
fn (h &Client) imp_notify_project(p ProjectRes, level NotificationLevel, title &string, body &string, actions &[]NotificationAction) ! {
	wire_actions := actions.clone()
	h.host.get().notify_project(&h.host.get().context, p, level, title, body, &wire_actions) or { return host_error(err) }
}

// L109:set_status_item — imp::set_status_item
fn (h &Client) imp_set_status_item(id &string, item &StatusItem) {
	wire_item := wit_status_item(item)
	h.host.get().set_status_item(&h.host.get().context, id, &wire_item)
}

// L118:set_window_status_item — imp::set_window_status_item
fn (h &Client) imp_set_window_status_item(id &string, item &StatusItem) ! {
	wire_item := wit_status_item(item)
	h.host.get().set_window_status_item(&h.host.get().context, id, &wire_item) or { return host_error(err) }
}

// L129:remove_window_status_item — imp::remove_window_status_item
fn (h &Client) imp_remove_window_status_item(id &string) ! {
	h.host.get().remove_window_status_item(&h.host.get().context, id) or { return host_error(err) }
}

// L151:set_status_item_menu — imp::set_status_item_menu
fn (h &Client) imp_set_status_item_menu(id &string, item &StatusItem, menu &[]StatusMenuEntry) ! {
	wire_item := wit_status_item(item)
	wire_menu := wit_status_menu(menu)
	h.host.get().set_status_item_menu(&h.host.get().context, id, &wire_item, &wire_menu) or { return host_error(err) }
}

// L154:set_window_status_item_menu — imp::set_window_status_item_menu
fn (h &Client) imp_set_window_status_item_menu(id &string, item &StatusItem, menu &[]StatusMenuEntry) ! {
	wire_item := wit_status_item(item)
	wire_menu := wit_status_menu(menu)
	h.host.get().set_window_status_item_menu(&h.host.get().context, id, &wire_item, &wire_menu) or { return host_error(err) }
}

// L157:execute_command — imp::execute_command
fn (h &Client) imp_execute_command(id &string, arg &MaybeString) !MaybeString {
	wire_arg := arg.clone()
	return h.host.get().execute_command(&h.host.get().context, id, &wire_arg) or { return host_error(err) }
}

// L161:ipc_connect — imp::ipc_connect
fn (h &Client) imp_ipc_connect(name &string) !ConnectionRes {
	return h.host.get().ipc_connect(&h.host.get().context, name) or { return host_error(err) }
}

// L164:ipc_write — imp::ipc_write
fn (h &Client) imp_ipc_write(c ConnectionRes, bytes &[]u8) ! {
	h.host.get().ipc_write(&h.host.get().context, c, bytes) or { return host_error(err) }
}

// L167:ipc_read — imp::ipc_read
fn (h &Client) imp_ipc_read(c ConnectionRes, max u32, timeout u32) ![]u8 {
	return h.host.get().ipc_read(&h.host.get().context, c, max, timeout) or { return host_error(err) }
}

// L170:ipc_close — imp::ipc_close
fn (h &Client) imp_ipc_close(c ConnectionRes) ! {
	h.host.get().ipc_close(&h.host.get().context, c) or { return host_error(err) }
}

// L174:remove_status_item — imp::remove_status_item
fn (h &Client) imp_remove_status_item(id &string) {
	h.host.get().remove_status_item(&h.host.get().context, id)
}

// L178:set_console_rules — imp::set_console_rules
fn (h &Client) imp_set_console_rules(rules &[]ConsoleRule) ! {
	wire_rules := rules.clone()
	h.host.get().set_console_rules(&h.host.get().context, &wire_rules) or { return host_error(err) }
}

// L194:set_context — imp::set_context
fn (h &Client) imp_set_context(key &string, value ContextValue) ! {
	h.host.get().set_context(&h.host.get().context, key, value) or { return host_error(err) }
}

// L203:remove_context — imp::remove_context
fn (h &Client) imp_remove_context(key &string) {
	h.host.get().remove_context(&h.host.get().context, key)
}

// L207:copy_to_clipboard — imp::copy_to_clipboard
fn (h &Client) imp_copy_to_clipboard(text &string) ! {
	h.host.get().copy_to_clipboard(&h.host.get().context, text) or { return host_error(err) }
}

// L211:read_clipboard — imp::read_clipboard
fn (h &Client) imp_read_clipboard() !ClipboardContent {
	return h.host.get().read_clipboard(&h.host.get().context) or { return host_error(err) }
}

// L216:open_url — imp::open_url
fn (h &Client) imp_open_url(url &string) ! {
	h.host.get().open_url(&h.host.get().context, url) or { return host_error(err) }
}

// L231:pick — imp::pick
fn (h &Client) imp_pick(title &string, items &[]PickItem) !MaybeString {
	wire_items := pick_items(items)
	return h.host.get().pick(&h.host.get().context, title, &wire_items) or { return host_error(err) }
}

// L235:pick_file — imp::pick_file
fn (h &Client) imp_pick_file(title &string, dialog &FileDialog) !MaybeString {
	wire_dialog := dialog.clone()
	return h.host.get().pick_file(&h.host.get().context, title, &wire_dialog) or { return host_error(err) }
}

// L245:pick_directory — imp::pick_directory
fn (h &Client) imp_pick_directory(title &string, initial &MaybeString) !MaybeString {
	wire_initial := initial.clone()
	return h.host.get().pick_directory(&h.host.get().context, title, &wire_initial) or { return host_error(err) }
}

// L248:open_project — imp::open_project
fn (h &Client) imp_open_project(path &string, new_window bool) ! {
	h.host.get().open_project(&h.host.get().context, path, new_window) or { return host_error(err) }
}

// L252:pick_many — imp::pick_many
fn (h &Client) imp_pick_many(title &string, items &[]PickItem) !MaybeStrings {
	wire_items := pick_items(items)
	return h.host.get().pick_many(&h.host.get().context, title, &wire_items) or { return host_error(err) }
}

// L256:input — imp::input
fn (h &Client) imp_input(prompt &string, value &MaybeString) !MaybeString {
	wire_value := value.clone()
	return h.host.get().input(&h.host.get().context, prompt, &wire_value) or { return host_error(err) }
}

// L260:input_multiline — imp::input_multiline
fn (h &Client) imp_input_multiline(prompt &string, value &MaybeString) !MaybeString {
	wire_value := value.clone()
	return h.host.get().input_multiline(&h.host.get().context, prompt, &wire_value) or { return host_error(err) }
}

// L264:confirm — imp::confirm
fn (h &Client) imp_confirm(title &string, body &string) !bool {
	return h.host.get().confirm(&h.host.get().context, title, body) or { return host_error(err) }
}

// L268:reveal_view — imp::reveal_view
fn (h &Client) imp_reveal_view(view &string) ! {
	h.host.get().reveal_view(&h.host.get().context, view) or { return host_error(err) }
}

// L272:locale — imp::locale
fn (h &Client) imp_locale() string {
	return h.host.get().locale(&h.host.get().context)
}

// L276:storage_get — imp::storage_get
fn (h &Client) imp_storage_get(key &string) !MaybeString {
	return h.host.get().storage_get(&h.host.get().context, key) or { return host_error(err) }
}

// L280:storage_set — imp::storage_set
fn (h &Client) imp_storage_set(key &string, value &string) ! {
	h.host.get().storage_set(&h.host.get().context, key, value) or { return host_error(err) }
}

// L284:storage_delete — imp::storage_delete
fn (h &Client) imp_storage_delete(key &string) ! {
	h.host.get().storage_delete(&h.host.get().context, key) or { return host_error(err) }
}

// L288:storage_keys — imp::storage_keys
fn (h &Client) imp_storage_keys(prefix &string) ![]string {
	return h.host.get().storage_keys(&h.host.get().context, prefix) or { return host_error(err) }
}

// L292:projects — imp::projects
fn (h &Client) imp_projects() ![]ProjectRes {
	return h.host.get().projects(&h.host.get().context) or { return host_error(err) }
}

// L296:project_of — imp::project_of
fn (h &Client) imp_project_of(path &string) ?ProjectRes {
	return h.host.get().project_of(&h.host.get().context, path)
}

// L300:invoking_project — imp::invoking_project
fn (h &Client) imp_invoking_project() ?ProjectRes {
	return h.host.get().invoking_project(&h.host.get().context)
}

// L304:project_root — imp::project_root
fn (h &Client) imp_project_root(p ProjectRes) !string {
	return h.host.get().project_root(&h.host.get().context, p) or { return host_error(err) }
}

// L308:project_read — imp::project_read
fn (h &Client) imp_project_read(p ProjectRes, path &string) !string {
	return h.host.get().project_read(&h.host.get().context, p, path) or { return host_error(err) }
}

// L312:project_read_bytes — imp::project_read_bytes
fn (h &Client) imp_project_read_bytes(p ProjectRes, path &string) ![]u8 {
	return h.host.get().project_read_bytes(&h.host.get().context, p, path) or { return host_error(err) }
}

// L316:project_write — imp::project_write
fn (h &Client) imp_project_write(p ProjectRes, path &string, text &string) ! {
	h.host.get().project_write(&h.host.get().context, p, path, text) or { return host_error(err) }
}

// L320:project_document — imp::project_document
fn (h &Client) imp_project_document(p ProjectRes, path &string) !Document {
	return h.host.get().project_document(&h.host.get().context, p, path) or { return host_error(err) }
}

// L324:project_apply_document_edits — imp::project_apply_document_edits
fn (h &Client) imp_project_apply_document_edits(p ProjectRes, path &string, version u64, edits &[]TextEdit) !u64 {
	wire_edits := edits.clone()
	return h.host.get().project_apply_document_edits(&h.host.get().context, p, path, version, &wire_edits) or { return host_error(err) }
}

// L337:invocation_project — imp::invocation_project
fn (h &Client) imp_invocation_project(i InvocationRef) ?ProjectRes {
	return h.host.get().invocation_project(&h.host.get().context, i)
}

// L341:invocation_editor — imp::invocation_editor
fn (h &Client) imp_invocation_editor(i InvocationRef) ?EditorRes {
	return h.host.get().invocation_editor(&h.host.get().context, i)
}

// L345:invocation_selected_paths — imp::invocation_selected_paths
fn (h &Client) imp_invocation_selected_paths(i InvocationRef) []string {
	return h.host.get().invocation_selected_paths(&h.host.get().context, i)
}

// L349:editor_path — imp::editor_path
fn (h &Client) imp_editor_path(e EditorRes) string {
	return h.host.get().editor_path(&h.host.get().context, e)
}

// L353:editor_language — imp::editor_language
fn (h &Client) imp_editor_language(e EditorRes) string {
	return h.host.get().editor_language(&h.host.get().context, e)
}

// L357:editor_document — imp::editor_document
fn (h &Client) imp_editor_document(e EditorRes) !Document {
	return h.host.get().editor_document(&h.host.get().context, e) or { return host_error(err) }
}

// L361:editor_selections — imp::editor_selections
fn (h &Client) imp_editor_selections(e EditorRes) ![]Range {
	return h.host.get().editor_selections(&h.host.get().context, e) or { return host_error(err) }
}

// L365:editor_apply — imp::editor_apply
fn (h &Client) imp_editor_apply(e EditorRes, version u64, edits &[]TextEdit) !u64 {
	wire_edits := edits.clone()
	return h.host.get().editor_apply(&h.host.get().context, e, version, &wire_edits) or { return host_error(err) }
}

// L371:open_editors — imp::open_editors
fn (h &Client) imp_open_editors() ![]OpenEditor {
	return h.host.get().open_editors(&h.host.get().context) or { return host_error(err) }
}

// L380:editor_open — imp::editor_open
fn (h &Client) imp_editor_open(path &string, selection ?Range) ! {
	h.host.get().editor_open(&h.host.get().context, path, selection) or { return host_error(err) }
}

// L383:editor_set_selections — imp::editor_set_selections
fn (h &Client) imp_editor_set_selections(e EditorRes, ranges &[]Range) ! {
	wire_ranges := ranges.clone()
	h.host.get().editor_set_selections(&h.host.get().context, e, &wire_ranges) or { return host_error(err) }
}

// L386:editor_reveal — imp::editor_reveal
fn (h &Client) imp_editor_reveal(e EditorRes, range Range) ! {
	h.host.get().editor_reveal(&h.host.get().context, e, range) or { return host_error(err) }
}

// L389:project_search_text — imp::project_search_text
fn (h &Client) imp_project_search_text(p ProjectRes, q &TextQuery, limit u32) !TextSearch {
	wire_q := q.clone()
	return h.host.get().project_search_text(&h.host.get().context, p, &wire_q, limit) or { return host_error(err) }
}

// L436:problems — imp::problems
fn (h &Client) imp_problems(path &MaybeString) ![]FileProblems {
	wire_path := path.clone()
	wire := h.host.get().problems(&h.host.get().context, &wire_path) or { return host_error(err) }
	mut result := []FileProblems{}
	for i in 0 .. wire.len {
		mut diagnostics := []Diagnostic{}
		for j in 0 .. wire[i].diagnostics.len {
			diagnostics << diagnostic_in(&wire[i].diagnostics[j])
		}
		result << FileProblems{ path: wire[i].path.clone(), source: wire[i].source.clone(), diagnostics: diagnostics }
	}
	return result
}

// L449:set_decorations — imp::set_decorations
fn (h &Client) imp_set_decorations(path &string, set &string, items &[]Decoration) ! {
	wire_items := items.clone()
	h.host.get().set_decorations(&h.host.get().context, path, set, &wire_items) or { return host_error(err) }
}

// L461:set_markdown_decorations — imp::set_markdown_decorations
fn (h &Client) imp_set_markdown_decorations(path &string, set &string, items &[]MarkdownDecoration) ! {
	wire_items := items.clone()
	h.host.get().set_markdown_decorations(&h.host.get().context, path, set, &wire_items) or { return host_error(err) }
}

// L474:set_styled_decorations — imp::set_styled_decorations
fn (h &Client) imp_set_styled_decorations(path &string, set &string, items &[]StyledDecoration) ! {
	wire_items := items.clone()
	h.host.get().set_styled_decorations(&h.host.get().context, path, set, &wire_items) or { return host_error(err) }
}

// L491:clear_decorations — imp::clear_decorations
fn (h &Client) imp_clear_decorations(set &string) ! {
	h.host.get().clear_decorations(&h.host.get().context, set) or { return host_error(err) }
}

// L494:set_file_decoration — imp::set_file_decoration
fn (h &Client) imp_set_file_decoration(path &string, set &string, item &FileDecoration) ! {
	wire_item := item.clone()
	h.host.get().set_file_decoration(&h.host.get().context, path, set, &wire_item) or { return host_error(err) }
}

// L506:clear_file_decorations — imp::clear_file_decorations
fn (h &Client) imp_clear_file_decorations(set &string) ! {
	h.host.get().clear_file_decorations(&h.host.get().context, set) or { return host_error(err) }
}

// L509:set_file_note — imp::set_file_note
fn (h &Client) imp_set_file_note(path &string, set &string, note &string, tooltip &MaybeString) ! {
	wire_tooltip := tooltip.clone()
	h.host.get().set_file_note(&h.host.get().context, path, set, note, &wire_tooltip) or { return host_error(err) }
}

// L512:set_file_icon — imp::set_file_icon
fn (h &Client) imp_set_file_icon(path &string, set &string, icon &string, tooltip &MaybeString) ! {
	wire_tooltip := tooltip.clone()
	h.host.get().set_file_icon(&h.host.get().context, path, set, icon, &wire_tooltip) or { return host_error(err) }
}

// L515:set_file_icons — imp::set_file_icons
fn (h &Client) imp_set_file_icons(set &string, items &[]Pair) ! {
	wire_items := items.clone()
	h.host.get().set_file_icons(&h.host.get().context, set, &wire_items) or { return host_error(err) }
}

// L518:vcs_log — imp::vcs_log
fn (h &Client) imp_vcs_log(p ProjectRes, path &MaybeString, limit u32) ![]CommitInfo {
	wire_path := path.clone()
	return h.host.get().vcs_log(&h.host.get().context, p, &wire_path, limit) or { return host_error(err) }
}

// L536:vcs_blame — imp::vcs_blame
fn (h &Client) imp_vcs_blame(p ProjectRes, path &string) ![]BlameLine {
	return h.host.get().vcs_blame(&h.host.get().context, p, path) or { return host_error(err) }
}

// L551:vcs_diff — imp::vcs_diff
fn (h &Client) imp_vcs_diff(p ProjectRes, path &MaybeString, against &MaybeString) !MaybeString {
	wire_path := path.clone()
	wire_against := against.clone()
	return h.host.get().vcs_diff(&h.host.get().context, p, &wire_path, &wire_against) or { return host_error(err) }
}

// L554:vcs_status — imp::vcs_status
fn (h &Client) imp_vcs_status(p ProjectRes) !MaybeRepositoryStatus {
	return h.host.get().vcs_status(&h.host.get().context, p) or { return host_error(err) }
}

// L571:vcs_fetch — imp::vcs_fetch
fn (h &Client) imp_vcs_fetch(p ProjectRes) ! {
	h.host.get().vcs_fetch(&h.host.get().context, p) or { return host_error(err) }
}

// L575:vcs_remotes — imp::vcs_remotes
fn (h &Client) imp_vcs_remotes(p ProjectRes) ![]Pair {
	return h.host.get().vcs_remotes(&h.host.get().context, p) or { return host_error(err) }
}

// L579:vcs_roots — imp::vcs_roots
fn (h &Client) imp_vcs_roots(p ProjectRes) ![]string {
	return h.host.get().vcs_roots(&h.host.get().context, p) or { return host_error(err) }
}

// L583:vcs_repository_at — imp::vcs_repository_at
fn (h &Client) imp_vcs_repository_at(p ProjectRes, path &string) !MaybeRepositoryInfo {
	return h.host.get().vcs_repository_at(&h.host.get().context, p, path) or { return host_error(err) }
}

// L599:pending_commit — imp::pending_commit
fn (h &Client) imp_pending_commit() !MaybeCommitDraft {
	wire := h.host.get().pending_commit(&h.host.get().context) or { return host_error(err) }
	if value := wire.value { return MaybeCommitDraft{ value: draft_in(&value) } }
	return MaybeCommitDraft{}
}

// L603:set_commit_message — imp::set_commit_message
fn (h &Client) imp_set_commit_message(revision u64, message &string) ! {
	h.host.get().set_commit_message(&h.host.get().context, revision, message) or { return host_error(err) }
}

// L628:subscribe_paths — imp::subscribe_paths
fn (h &Client) imp_subscribe_paths(kind &string, globs &[]string) ! {
	h.host.get().subscribe_paths(&h.host.get().context, kind, globs) or { return host_error(err) }
}

// L632:subscribe_paths_with_options — imp::subscribe_paths_with_options
fn (h &Client) imp_subscribe_paths_with_options(kind &string, options &SubscriptionOptions) ! {
	wire_options := options.clone()
	h.host.get().subscribe_paths_with_options(&h.host.get().context, kind, &wire_options) or { return host_error(err) }
}

// L637:subscribe — imp::subscribe
fn (h &Client) imp_subscribe(k EventKind) ! {
	event_name := event_kind_name(k)
	h.host.get().subscribe(&h.host.get().context, &event_name) or { return host_error(err) }
}

// L641:watch_paths — imp::watch_paths
fn (h &Client) imp_watch_paths(paths &[]string) ! {
	h.host.get().watch_paths(&h.host.get().context, paths) or { return host_error(err) }
}

// L645:unsubscribe — imp::unsubscribe
fn (h &Client) imp_unsubscribe(k EventKind) {
	event_name := event_kind_name(k)
	h.host.get().unsubscribe(&h.host.get().context, &event_name)
}

// L649:begin_task — imp::begin_task
fn (h &Client) imp_begin_task(title &string, cancellable bool) TaskRes {
	return h.host.get().begin_task(&h.host.get().context, title, cancellable)
}

// L653:task_report — imp::task_report
fn (h &Client) imp_task_report(t TaskRes, done u32, total ?u32, message &MaybeString) {
	wire_message := message.clone()
	h.host.get().task_report(&h.host.get().context, t, done, total, &wire_message)
}

// L657:task_cancelled — imp::task_cancelled
fn (h &Client) imp_task_cancelled(t TaskRes) bool {
	return h.host.get().task_cancelled(&h.host.get().context, t)
}

// L661:project_symbols — imp::project_symbols
fn (h &Client) imp_project_symbols(p ProjectRes, query &string, limit u32) ![]SymbolInfo {
	return h.host.get().project_symbols(&h.host.get().context, p, query, limit) or { return host_error(err) }
}

// L677:project_find — imp::project_find
fn (h &Client) imp_project_find(p ProjectRes, glob &string, limit u32) ![]string {
	return h.host.get().project_find(&h.host.get().context, p, glob, limit) or { return host_error(err) }
}

// L681:project_exists — imp::project_exists
fn (h &Client) imp_project_exists(p ProjectRes, path &string) !bool {
	return h.host.get().project_exists(&h.host.get().context, p, path) or { return host_error(err) }
}

// L685:project_stat — imp::project_stat
fn (h &Client) imp_project_stat(p ProjectRes, path &string) !FileStat {
	wire := h.host.get().project_stat(&h.host.get().context, p, path) or { return host_error(err) }
	return file_stat(wire)
}

// L689:project_generation — imp::project_generation
fn (h &Client) imp_project_generation(p ProjectRes) !u64 {
	return h.host.get().project_generation(&h.host.get().context, p) or { return host_error(err) }
}

// L707:fs_read_file — imp::fs_read_file
fn (h &Client) imp_fs_read_file(path &string) !string {
	return h.host.get().fs_read_file(&h.host.get().context, path) or { return host_error(err) }
}

// L711:fs_read_bytes — imp::fs_read_bytes
fn (h &Client) imp_fs_read_bytes(path &string) ![]u8 {
	return h.host.get().fs_read_bytes(&h.host.get().context, path) or { return host_error(err) }
}

// L715:fs_stat — imp::fs_stat
fn (h &Client) imp_fs_stat(path &string) !FileStat {
	wire := h.host.get().fs_stat(&h.host.get().context, path) or { return host_error(err) }
	return file_stat(wire)
}

// L719:fs_read_dir — imp::fs_read_dir
fn (h &Client) imp_fs_read_dir(path &string) ![]DirEntry {
	return h.host.get().fs_read_dir(&h.host.get().context, path) or { return host_error(err) }
}

// L724:fs_plugin_dir — imp::fs_plugin_dir
fn (h &Client) imp_fs_plugin_dir() !string {
	return h.host.get().fs_plugin_dir(&h.host.get().context) or { return host_error(err) }
}

// L728:fs_write_file — imp::fs_write_file
fn (h &Client) imp_fs_write_file(path &string, text &string) ! {
	h.host.get().fs_write_file(&h.host.get().context, path, text) or { return host_error(err) }
}

// L732:fs_write_bytes — imp::fs_write_bytes
fn (h &Client) imp_fs_write_bytes(path &string, bytes &[]u8) ! {
	h.host.get().fs_write_bytes(&h.host.get().context, path, bytes) or { return host_error(err) }
}

// L768:publish_diagnostics — imp::publish_diagnostics
fn (h &Client) imp_publish_diagnostics(path &string, items &[]Diagnostic) ! {
	mut wire_items := []WireDiagnostic{}
	for i in 0 .. items.len {
		item := items[i].clone()
		wire_items << diagnostic_to(&item)
	}
	h.host.get().publish_diagnostics(&h.host.get().context, path, &wire_items) or { return host_error(err) }
}

// L785:fetch_stream — imp::fetch_stream
fn (h &Client) imp_fetch_stream(req &HttpRequest) !ResponseStreamRes {
	wire_req := net_request(req)
	return h.host.get().fetch_stream(&h.host.get().context, &wire_req) or { return host_error(err) }
}

// L788:response_stream_status — imp::response_stream_status
fn (h &Client) imp_response_stream_status(r ResponseStreamRes) u16 {
	return h.host.get().response_stream_status(&h.host.get().context, r)
}

// L791:response_stream_headers — imp::response_stream_headers
fn (h &Client) imp_response_stream_headers(r ResponseStreamRes) []Pair {
	wire := h.host.get().response_stream_headers(&h.host.get().context, r)
	return headers_in(&wire)
}

// L794:response_stream_read — imp::response_stream_read
fn (h &Client) imp_response_stream_read(r ResponseStreamRes, max u32, timeout u32) !BodyChunk {
	return h.host.get().response_stream_read(&h.host.get().context, r, max, timeout) or { return host_error(err) }
}

// L797:response_stream_close — imp::response_stream_close
fn (h &Client) imp_response_stream_close(r ResponseStreamRes) {
	h.host.get().response_stream_close(&h.host.get().context, r)
}

// L801:fetch — imp::fetch
fn (h &Client) imp_fetch(req &HttpRequest) !HttpResponse {
	wire_req := net_request(req)
	wire := h.host.get().fetch(&h.host.get().context, &wire_req) or { return host_error(err) }
	return HttpResponse{ status: wire.status, headers: headers_in(&wire.headers), body: wire.body.clone() }
}

// L813:websocket_connect — imp::websocket_connect
fn (h &Client) imp_websocket_connect(project ProjectRes, req &WebSocketRequest) !WebSocketRes {
	wire_req := websocket_request_to(req)
	return h.host.get().websocket_connect(&h.host.get().context, project, &wire_req) or { return host_error(err) }
}

// L826:websocket_id — imp::websocket_id
fn (h &Client) imp_websocket_id(connection WebSocketRes) u64 {
	return h.host.get().websocket_id(&h.host.get().context, connection)
}

// L830:websocket_send — imp::websocket_send
fn (h &Client) imp_websocket_send(connection WebSocketRes, bytes &[]u8) ! {
	h.host.get().websocket_send(&h.host.get().context, connection, bytes) or { return host_error(err) }
}

// L834:websocket_drain — imp::websocket_drain
fn (h &Client) imp_websocket_drain(connection WebSocketRes, limit u32) !WebSocketBatch {
	return h.host.get().websocket_drain(&h.host.get().context, connection, limit) or { return host_error(err) }
}

// L841:websocket_close — imp::websocket_close
fn (h &Client) imp_websocket_close(connection WebSocketRes) ! {
	h.host.get().websocket_close(&h.host.get().context, connection) or { return host_error(err) }
}

// L845:secret_set — imp::secret_set
fn (h &Client) imp_secret_set(name &string, value &string) ! {
	h.host.get().secret_set(&h.host.get().context, name, value) or { return host_error(err) }
}

// L848:secret_delete — imp::secret_delete
fn (h &Client) imp_secret_delete(name &string) ! {
	h.host.get().secret_delete(&h.host.get().context, name) or { return host_error(err) }
}

// L852:begin_loopback — imp::begin_loopback
fn (h &Client) imp_begin_loopback(path &string) !LoopbackRes {
	return h.host.get().begin_loopback(&h.host.get().context, path) or { return host_error(err) }
}

// L855:loopback_uri — imp::loopback_uri
fn (h &Client) imp_loopback_uri(l LoopbackRes) string {
	return h.host.get().loopback_uri(&h.host.get().context, l)
}

// L858:loopback_wait — imp::loopback_wait
fn (h &Client) imp_loopback_wait(l LoopbackRes, timeout_ms u32) !MaybeString {
	return h.host.get().loopback_wait(&h.host.get().context, l, timeout_ms) or { return host_error(err) }
}

// L861:output_append — imp::output_append
fn (h &Client) imp_output_append(channel &string, text &string) ! {
	h.host.get().output_append(&h.host.get().context, channel, text) or { return host_error(err) }
}

// L864:output_clear — imp::output_clear
fn (h &Client) imp_output_clear(channel &string) ! {
	h.host.get().output_clear(&h.host.get().context, channel) or { return host_error(err) }
}

// L867:output_reveal — imp::output_reveal
fn (h &Client) imp_output_reveal(channel &string) ! {
	h.host.get().output_reveal(&h.host.get().context, channel) or { return host_error(err) }
}

// L870:secret_is_set — imp::secret_is_set
fn (h &Client) imp_secret_is_set(name &string) bool {
	return h.host.get().secret_is_set(&h.host.get().context, name)
}

// L874:refresh_view — imp::refresh_view
fn (h &Client) imp_refresh_view(view &string) {
	h.host.get().refresh_view(&h.host.get().context, view)
}

// L878:post_view_message — imp::post_view_message
fn (h &Client) imp_post_view_message(view &string, message &string) ! {
	h.host.get().post_view_message(&h.host.get().context, view, message) or { return host_error(err) }
}

// L935:database_upsert — imp::database_upsert
fn (h &Client) imp_database_upsert(project ProjectRes, source &PluginDataSource) ! {
	wire_source := source.clone()
	h.host.get().database_upsert(&h.host.get().context, project, &wire_source) or { return host_error(err) }
}

// L952:database_remove — imp::database_remove
fn (h &Client) imp_database_remove(project ProjectRes, id &string) ! {
	h.host.get().database_remove(&h.host.get().context, project, id) or { return host_error(err) }
}

// L955:database_sources — imp::database_sources
fn (h &Client) imp_database_sources(project ProjectRes) ![]string {
	return h.host.get().database_sources(&h.host.get().context, project) or { return host_error(err) }
}

// L958:database_credential — imp::database_credential
fn (h &Client) imp_database_credential(project ProjectRes, id &string, password &string) ! {
	h.host.get().database_credential(&h.host.get().context, project, id, password) or { return host_error(err) }
}

// L961:database_connect — imp::database_connect
fn (h &Client) imp_database_connect(project ProjectRes, id &string) ! {
	h.host.get().database_connect(&h.host.get().context, project, id) or { return host_error(err) }
}

// L964:lsp_request — imp::lsp_request
fn (h &Client) imp_lsp_request(project ProjectRes, server &string, method &string, params &MaybeString) !string {
	wire_params := params.clone()
	return h.host.get().lsp_request(&h.host.get().context, project, server, method, &wire_params) or { return host_error(err) }
}

// L972:lsp_notify — imp::lsp_notify
fn (h &Client) imp_lsp_notify(project ProjectRes, server &string, method &string, params &MaybeString) ! {
	wire_params := params.clone()
	h.host.get().lsp_notify(&h.host.get().context, project, server, method, &wire_params) or { return host_error(err) }
}

// L975:build_dependencies — imp::build_dependencies
fn (h &Client) imp_build_dependencies(project ProjectRes, module_name &MaybeString) ![]DependencyNode {
	wire_module_name := module_name.clone()
	return h.host.get().build_dependencies(&h.host.get().context, project, &wire_module_name) or { return host_error(err) }
}

// L999:mcp_stdio_command — imp::mcp_stdio_command
fn (h &Client) imp_mcp_stdio_command() ?[]string {
	return h.host.get().mcp_stdio_command(&h.host.get().context)
}

// L1003:register_run_target — imp::register_run_target
fn (h &Client) imp_register_run_target(project ProjectRes, target &PluginRunTarget) ! {
	wire_target := target.clone()
	h.host.get().register_run_target(&h.host.get().context, project, &wire_target) or { return host_error(err) }
}

// L1018:register_run_target_with_overrides — imp::register_run_target_with_overrides
fn (h &Client) imp_register_run_target_with_overrides(project ProjectRes, target &PluginRunTargetWithOverrides) ! {
	wire_target := target.clone()
	h.host.get().register_run_target_with_overrides(&h.host.get().context, project, &wire_target) or { return host_error(err) }
}

// L1044:unregister_run_target — imp::unregister_run_target
fn (h &Client) imp_unregister_run_target(project ProjectRes, id &string) {
	h.host.get().unregister_run_target(&h.host.get().context, project, id)
}

// L1047:start_run — imp::start_run
fn (h &Client) imp_start_run(config &string, args &[]string, debug bool) !string {
	return h.host.get().start_run(&h.host.get().context, config, args, debug) or { return host_error(err) }
}

// L1050:start_run_with_options — imp::start_run_with_options
fn (h &Client) imp_start_run_with_options(config &string, args &[]string, options &RunStartOptions) !string {
	wire_options := options.clone()
	return h.host.get().start_run_with_options(&h.host.get().context, config, args, &wire_options) or { return host_error(err) }
}

// L1062:open_terminal_session — imp::open_terminal_session
fn (h &Client) imp_open_terminal_session(key &string, title &string, cmd &Command) !string {
	wire_cmd := cmd.clone()
	return h.host.get().open_terminal_session(&h.host.get().context, key, title, &wire_cmd) or { return host_error(err) }
}

// L1070:open_terminal_session_in — imp::open_terminal_session_in
fn (h &Client) imp_open_terminal_session_in(key &string, title &string, cmd &Command, cwd &string) !string {
	wire_cmd := cmd.clone()
	return h.host.get().open_terminal_session_in(&h.host.get().context, key, title, &wire_cmd, cwd) or { return host_error(err) }
}

// L1079:write_terminal — imp::write_terminal
fn (h &Client) imp_write_terminal(key &string, text &string) ! {
	h.host.get().write_terminal(&h.host.get().context, key, text) or { return host_error(err) }
}

// L1082:open_content_tab — imp::open_content_tab
fn (h &Client) imp_open_content_tab(tab &ContentTab) ! {
	wire_tab := content_tab_to(tab)
	h.host.get().open_content_tab(&h.host.get().context, &wire_tab) or { return host_error(err) }
}

// L1085:reply_content_tab — imp::reply_content_tab
fn (h &Client) imp_reply_content_tab(request &string, reply &ContentTabReply) ! {
	wire_reply := content_tab_reply_to(reply)
	h.host.get().reply_content_tab(&h.host.get().context, request, &wire_reply) or { return host_error(err) }
}

// L1088:open_diff — imp::open_diff
fn (h &Client) imp_open_diff(diff &ContentDiff, file_name &MaybeString) ! {
	wire_diff := content_diff_to(diff)
	wire_file_name := file_name.clone()
	h.host.get().open_diff(&h.host.get().context, &wire_diff, &wire_file_name) or { return host_error(err) }
}

// L1091:open_file_diff — imp::open_file_diff
fn (h &Client) imp_open_file_diff(diff &FileDiff, file_name &MaybeString) ! {
	wire_diff := file_diff_to(diff)
	wire_file_name := file_name.clone()
	h.host.get().open_file_diff(&h.host.get().context, &wire_diff, &wire_file_name) or { return host_error(err) }
}

// L1095:open_terminal — imp::open_terminal
fn (h &Client) imp_open_terminal(title &string, program &string, args &[]string) ! {
	h.host.get().open_terminal(&h.host.get().context, title, program, args) or { return host_error(err) }
}

// L1099:open_log_tab — imp::open_log_tab
fn (h &Client) imp_open_log_tab(key &string, title &string, log &ProcessLog) ! {
	wire_log := log.clone()
	h.host.get().open_log_tab(&h.host.get().context, key, title, &wire_log) or { return host_error(err) }
}

// L1107:open_location — imp::open_location
fn (h &Client) imp_open_location(path &string, line u32, column u32) ! {
	h.host.get().open_location(&h.host.get().context, path, line, column) or { return host_error(err) }
}

// L1111:setting — imp::setting
fn (h &Client) imp_setting(key &string) ?string {
	return h.host.get().setting(&h.host.get().context, key)
}

// L1115:open_settings — imp::open_settings
fn (h &Client) imp_open_settings(page &MaybeString) ! {
	wire_page := page.clone()
	h.host.get().open_settings(&h.host.get().context, &wire_page) or { return host_error(err) }
}

// L1119:open_permissions — imp::open_permissions
fn (h &Client) imp_open_permissions() ! {
	h.host.get().open_permissions(&h.host.get().context) or { return host_error(err) }
}

// L1123:extension_contributions — imp::extension_contributions
fn (h &Client) imp_extension_contributions(point &string) ![]Contribution {
	return h.host.get().extension_contributions(&h.host.get().context, point) or { return host_error(err) }
}

// L1128:fork_agent_session — imp::fork_agent_session
fn (h &Client) imp_fork_agent_session(agent &string, session_id &string, cwd &string) !string {
	return h.host.get().fork_agent_session(&h.host.get().context, agent, session_id, cwd) or { return host_error(err) }
}

// L1132:run_process — imp::run_process
fn (h &Client) imp_run_process(program &string, args &[]string, cwd ?ProjectRes, stdin &MaybeString) !ProcessOutput {
	wire_stdin := stdin.clone()
	return h.host.get().run_process(&h.host.get().context, program, args, cwd, &wire_stdin) or { return host_error(err) }
}

// L1145:run_command — imp::run_command
fn (h &Client) imp_run_command(cmd &Command, cwd ?ProjectRes, stdin &MaybeString) !ProcessOutput {
	wire_cmd := cmd.clone()
	wire_stdin := stdin.clone()
	return h.host.get().run_command(&h.host.get().context, &wire_cmd, cwd, &wire_stdin) or { return host_error(err) }
}

// L1156:start — imp::start
fn (h &Client) imp_start(cmd &Command, cwd ?ProjectRes) !ChildRes {
	wire_cmd := cmd.clone()
	return h.host.get().start(&h.host.get().context, &wire_cmd, cwd) or { return host_error(err) }
}

// L1161:run_captured — imp::run_captured
fn (h &Client) imp_run_captured(cmd &Command, cwd ?ProjectRes, stdin &MaybeString, options ?ProcessOptions) !ProcessOutput {
	wire_cmd := cmd.clone()
	wire_stdin := stdin.clone()
	return h.host.get().run_captured(&h.host.get().context, &wire_cmd, cwd, &wire_stdin, options) or { return host_error(err) }
}

// L1177:start_stream — imp::start_stream
fn (h &Client) imp_start_stream(cmd &Command, cwd ?ProjectRes, options ?ProcessOptions) !ChildRes {
	wire_cmd := cmd.clone()
	return h.host.get().start_stream(&h.host.get().context, &wire_cmd, cwd, options) or { return host_error(err) }
}

// L1190:child_poll — imp::child_poll
fn (h &Client) imp_child_poll(child ChildRes, max u32) !Chunk {
	wire := h.host.get().child_poll(&h.host.get().context, child, max) or { return host_error(err) }
	return chunk_in(&wire)
}

// L1194:child_write — imp::child_write
fn (h &Client) imp_child_write(child ChildRes, text &string) ! {
	h.host.get().child_write(&h.host.get().context, child, text) or { return host_error(err) }
}

// L1198:child_close_stdin — imp::child_close_stdin
fn (h &Client) imp_child_close_stdin(child ChildRes) ! {
	h.host.get().child_close_stdin(&h.host.get().context, child) or { return host_error(err) }
}

// L1202:child_kill — imp::child_kill
fn (h &Client) imp_child_kill(child ChildRes) ! {
	h.host.get().child_kill(&h.host.get().context, child) or { return host_error(err) }
}

// L1206:child_wait — imp::child_wait
fn (h &Client) imp_child_wait(child ChildRes, timeout_ms u32) !Chunk {
	wire := h.host.get().child_wait(&h.host.get().context, child, timeout_ms) or { return host_error(err) }
	return chunk_in(&wire)
}
