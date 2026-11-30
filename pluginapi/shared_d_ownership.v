module pluginapi

import sync.arc
import time

struct TaskEntry {
	plugin string
	cancel CancellationToken
mut:
	cancelled bool
}

enum WaiterKind {
	prompt
	commit
	command
	clipboard
}

enum AnswerKind {
	prompt
	commit
	command
	clipboard
	cancelled
}

struct Answer {
	kind      AnswerKind
	prompt    PromptAnswer
	commit    CommitAnswer
	command   CommandAnswer
	clipboard ClipboardAnswer
}

struct PromptEntry {
	plugin string
	client string
	kind   WaiterKind
	reply  chan Answer
}

struct ContextEntry {
	scope  Scope
	plugin string
	key    string
	value  string
}

struct StatusEntry {
	plugin string
	id     string
	item   StatusItem
}

struct WindowStatusEntry {
	client string
	plugin string
	id     string
	item   StatusItem
}

struct ContentEntry {
	plugin string
	window string
	tab    ContentTab
}

struct ContentRequest {
	plugin  string
	window  string
	id      string
	key     string
	created i64
}

struct LogTab {
	key string
	log ServiceLog
}

struct LogEntry {
	plugin string
	window string
	tabs   []LogTab
}

struct SettingSnapshot {
	scope  Scope
	plugin string
	values map[string]string
}

struct PathSubscription {
	plugin   string
	kind     string
	globs    []string
	debounce ?time.Duration
}

pub struct PathFilterSnapshot implements IClone {
pub:
	plugin   string
	kind     string
	globs    []string
	debounce ?time.Duration
}

struct SharedState {
mut:
	values                  map[string]string
	workspace               ?WorkspaceHandle
	secrets                 ?SecretHandle
	tasks                   map[u64]TaskEntry
	processes               map[string]Proc
	process_shutdowns       []thread
	prompts                 map[u64]PromptEntry
	prompts_blocked         map[string]bool
	net_prompts             map[string]i64
	session_net_hosts       map[string][]string
	session_setting_hosts   map[string]map[string]string
	grants                  map[string]Grant
	operations              map[string]Operation
	content_tabs            map[string]ContentEntry
	content_requests        map[string]ContentRequest
	output                  map[string]Pair
	decorations             map[string][]DecorationSet
	console_rules           map[string][]ConsoleRule
	status                  map[string]StatusEntry
	window_status           map[string]WindowStatusEntry
	contexts                map[string]ContextEntry
	closed_clients          map[string]bool
	setting_snapshots       map[string]SettingSnapshot
	diagnostics             map[string][]string
	project_generations     map[string]u64
	pins                    map[string]ProgramPin
	project_pins            map[string]ProgramPin
	ui                      []UiContribution
	point_owners            map[string]string
	extension_contributions map[string][]ExtensionContribution
	locale                  string = 'en'
	log_tabs                map[string]LogEntry
	subscriptions           map[string][]EventKind
	path_subscriptions      map[string]PathSubscription
	events                  []Event
}

struct SharedCell implements Drop {
	state                  chan SharedState
	data_dir               string
	services               Services
	next_task              arc.Atomic[u64]
	next_process           arc.Atomic[u64]
	next_prompt            arc.Atomic[u64]
	net_hosts_session_only arc.Atomic[bool]
}

pub struct Shared implements IClone, Drop {
	cell arc.Arc[SharedCell]
}

pub fn new_shared() Shared { return shared_with_services(''.to_owned(), Services{}) }

pub fn shared_with_services(data_dir string, services Services) Shared {
	state := chan SharedState{cap: 1}
	state <- SharedState{ secrets: secret_store(FileSecretStore{ dir: data_dir.clone() }) }
	return Shared{ cell: arc.new(SharedCell{ state: state, data_dir: data_dir, services: services, next_task: arc.new_atomic(u64(1)), next_process: arc.new_atomic(u64(1)), next_prompt: arc.new_atomic(u64(1)), net_hosts_session_only: arc.new_atomic(false) }) }
}

pub fn (s &Shared) clone() Shared { return Shared{ cell: s.cell.clone() } }

pub fn (mut s Shared) drop() { s.cell.drop() }

pub fn (s &Shared) put(key string, value string) {
	mut state := <-s.cell.get().state
	state.values[key] = value
	s.cell.get().state <- state
}

pub fn (s &Shared) value(key &string) ?string {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if *key in state.values { return state.values[*key].clone() }
	return none
}

pub fn (s &Shared) set_workspace(workspace HostWorkspace) {
	mut state := <-s.cell.get().state
	state.workspace = plugin_workspace(workspace)
	s.cell.get().state <- state
}

// The plugin host may detach its workspace while existing borrowed snapshots
// still hold their own Arc handles. Clearing this slot releases only its owner.
pub fn (s &Shared) clear_workspace() {
	mut state := <-s.cell.get().state
	state.workspace = none
	s.cell.get().state <- state
}

// Host locale changes must be visible to the same Shared state read by PluginApi.
pub fn (s &Shared) set_locale(tag &string) {
	mut state := <-s.cell.get().state
	state.locale = tag.clone()
	s.cell.get().state <- state
}

pub fn (s &Shared) locale() string {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	return state.locale.clone()
}

pub fn (s &Shared) workspace() ?WorkspaceHandle {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if w := state.workspace { return w.clone() }
	return none
}

pub fn (s &Shared) project_of(window &string) ?string {
	workspace := s.workspace() or { return none }
	return workspace.project_of(window)
}

pub fn (s &Shared) project_generation(root &string) !u64 {
	workspace := s.workspace() or { return cancelled() }
	if *root !in workspace.projects() { return not_found('project is not open') }
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if *root !in state.project_generations { state.project_generations[root.clone()] = 1 }
	return state.project_generations[*root]
}

pub fn (s &Shared) bump_project_generation(root &string) {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	state.project_generations[root.clone()] = saturating_add(state.project_generations[*root] or { u64(1) }, 1)
}

pub fn (s &Shared) close_project(root &string) { s.bump_project_generation(root) }

fn emit_locked(mut state SharedState, scope &Scope, event Event) {
	mut owned := event
	owned.scope = scope.clone()
	state.events << owned
}

fn (s &Shared) emit(scope &Scope, event Event) {
	mut state := <-s.cell.get().state
	emit_locked(mut state, scope, event)
	s.cell.get().state <- state
}

pub fn (s &Shared) drain_events() []Event {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := []Event{}
	for event in state.events { out << event.clone() }
	state.events.clear()
	return out
}

pub fn (s &Shared) add_ui(item UiContribution) {
	mut state := <-s.cell.get().state
	state.ui << item
	s.cell.get().state <- state
}

// Commit/dispose in the native plugin host updates the declarations read by
// PluginApi without replacing other plugins' contributions.
pub fn (s &Shared) replace_plugin_ui(plugin &string, items []UiContribution) {
	mut state := <-s.cell.get().state
	mut retained := []UiContribution{}
	for item in state.ui {
		if item.plugin != *plugin { retained << item.clone() }
	}
	for item in items {
		mut owned := item.clone()
		owned.plugin = plugin.clone()
		retained << owned
	}
	state.ui = retained
	s.cell.get().state <- state
}

fn (s &Shared) ui_items(point &string, plugin &string) []UiContribution {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := []UiContribution{}
	for item in state.ui {
		if item.point == *point && (plugin.len == 0 || item.plugin == *plugin) {
			out << item.clone()
		}
	}
	return out
}

pub fn (s &Shared) approve_program(plugin &string, program &string, pin ProgramPin, root &Scope) {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if root.present {
		state.project_pins[compound([plugin.clone(), 'process:${*program}', root.window.clone()])] = pin
	} else {
		state.pins[compound([plugin.clone(), 'process:${*program}'])] = pin
	}
}

pub fn (s &Shared) set_grant(grant Grant) {
	mut state := <-s.cell.get().state
	state.grants[grant.subject.clone()] = grant
	s.cell.get().state <- state
}

pub fn (s &Shared) grant_snapshot(subject &string) ?Grant {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if grant := state.grants[*subject] { return grant.clone() }
	return none
}

// Runtime subscriptions live in Shared so host batching observes changes made
// through the plugin-facing API, including changes after an idle reclaim.
pub fn (s &Shared) subscription_kinds() map[string][]EventKind {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := map[string][]EventKind{}
	for plugin, kinds in state.subscriptions { out[plugin.clone()] = kinds.clone() }
	return out
}

pub fn (s &Shared) file_debounces() map[string]time.Duration {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := map[string]time.Duration{}
	for _, filter in state.path_subscriptions {
		if filter.kind != 'files-changed' { continue }
		if delay := filter.debounce { out[filter.plugin.clone()] = delay }
	}
	return out
}

pub fn (s &Shared) path_filters() []PathFilterSnapshot {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := []PathFilterSnapshot{}
	for _, filter in state.path_subscriptions {
		out << PathFilterSnapshot{
			plugin: filter.plugin.clone()
			kind: filter.kind.clone()
			globs: filter.globs.clone()
			debounce: filter.debounce
		}
	}
	return out
}

pub fn (s &Shared) remove_grant(subject &string) {
	mut state := <-s.cell.get().state
	state.grants.delete(*subject)
	s.cell.get().state <- state
}

pub fn (s &Shared) clear_program_pins(plugin &string) {
	prefix := compound([plugin.clone()])
	mut state := <-s.cell.get().state
	for key, _ in state.pins {
		if key.starts_with(prefix) { state.pins.delete(key) }
	}
	for key, _ in state.project_pins {
		if key.starts_with(prefix) { state.project_pins.delete(key) }
	}
	s.cell.get().state <- state
}

pub fn (s &Shared) set_session_setting_host(plugin &string, cap &string, host &Scope) {
	mut state := <-s.cell.get().state
	mut hosts := state.session_setting_hosts[*plugin].clone()
	if host.present {
		hosts[cap.clone()] = host.window.clone()
	} else {
		hosts.delete(*cap)
	}
	if hosts.len == 0 {
		state.session_setting_hosts.delete(*plugin)
	} else {
		state.session_setting_hosts[plugin.clone()] = hosts
	}
	s.cell.get().state <- state
}

pub fn (s &Shared) set_session_hosts_only(enabled bool) {
	s.cell.get().net_hosts_session_only.store(enabled)
}

pub fn (s &Shared) client_closed(client &string) bool {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	return state.closed_clients[*client]
}

pub fn (s &Shared) reopen_client(client &string) {
	mut state := <-s.cell.get().state
	state.closed_clients.delete(*client)
	s.cell.get().state <- state
}

pub fn (s &Shared) forget_client(client &string) {
	mut doomed := []Proc{}
	mut state := <-s.cell.get().state
	state.closed_clients[client.clone()] = true
	for id, prompt in state.prompts {
		if prompt.client == *client {
			select {
				prompt.reply <- Answer{ kind: .cancelled } {
				}
				else {
				}
			}
			state.prompts.delete(id)
		}
	}
	for key, entry in state.contexts {
		if entry.scope.present && entry.scope.window == *client { state.contexts.delete(key) }
	}
	for key, entry in state.window_status {
		if entry.client == *client { state.window_status.delete(key) }
	}
	for key, entry in state.operations {
		if entry.client == *client { state.operations.delete(key) }
	}
	for key, entry in state.content_tabs {
		if entry.window == *client { state.content_tabs.delete(key) }
	}
	for key, entry in state.content_requests {
		if entry.window == *client { state.content_requests.delete(key) }
	}
	for key, entry in state.setting_snapshots {
		if entry.scope.present && entry.scope.window == *client {
			state.setting_snapshots.delete(key)
		}
	}
	for key, proc in state.processes {
		if proc.client_matches(client) {
			doomed << proc.clone()
			state.processes.delete(key)
		}
	}
	s.cell.get().state <- state
	s.cell.get().services.loopback_forget_window(client) or {}
	if doomed.len > 0 {
		worker := spawn kill_all_processes(doomed)
		mut latest := <-s.cell.get().state
		latest.process_shutdowns << worker
		s.cell.get().state <- latest
	}
}

fn kill_all_processes(processes []Proc) {
	for p in processes { p.kill() }
}

pub fn (s &Shared) finish_process_shutdowns() {
	mut state := <-s.cell.get().state
	workers := state.process_shutdowns
	state.process_shutdowns = []thread{}
	s.cell.get().state <- state
	for worker in workers { worker.wait() }
}

pub fn (s &Shared) cancel_task(id u64) bool {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if id !in state.tasks { return false }
	state.tasks[id].cancelled = true
	state.tasks[id].cancel.cancel()
	return true
}

pub fn (s &Shared) end_task(id u64) {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if id in state.tasks {
		plugin := state.tasks[id].plugin.clone()
		state.tasks.delete(id)
		emit_locked(mut state, &Scope{}, Event{ kind: .task_ended, plugin: plugin, id: id.str() })
	}
}

pub fn (s &Shared) withdraw_prompts(plugin &string) {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	for id, entry in state.prompts {
		if entry.plugin == *plugin {
			select {
				entry.reply <- Answer{ kind: .cancelled } {
				}
				else {
				}
			}
			emit_locked(mut state, &Scope{}, Event{ kind: .prompt_closed, plugin: plugin.clone(), id: id.str() })
			state.prompts.delete(id)
		}
	}
}

pub fn (s &Shared) block_prompts(plugin &string) {
	mut state := <-s.cell.get().state
	state.prompts_blocked[plugin.clone()] = true
	s.cell.get().state <- state
	s.withdraw_prompts(plugin)
}

pub fn (s &Shared) allow_prompts(plugin &string) {
	mut state := <-s.cell.get().state
	state.prompts_blocked.delete(*plugin)
	s.cell.get().state <- state
}

pub fn (s &Shared) waiting_elsewhere(plugin &string, client &string) ?string {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	for _, entry in state.prompts {
		if entry.plugin == *plugin && entry.client != *client { return entry.client.clone() }
	}
	return none
}

fn (s &Shared) answer(id u64, client &Scope, kind WaiterKind, answer Answer) bool {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if id !in state.prompts { return false }
	entry := state.prompts[id]
	if entry.kind != kind || (client.present && entry.client != client.window) { return false }
	state.prompts.delete(id)
	select {
		entry.reply <- answer {
			return true
		}
		else {
			return false
		}
	}
	return false
}

pub fn (s &Shared) answer_prompt(id u64, answer PromptAnswer) bool {
	return s.answer(id, &Scope{}, .prompt, Answer{ kind: .prompt, prompt: answer })
}

pub fn (s &Shared) answer_command(client &string, id u64, answer CommandAnswer) bool {
	return s.answer(id, &Scope{ window: client.clone(), present: true }, .command, Answer{ kind: .command, command: answer })
}

pub fn (s &Shared) answer_clipboard(client &string, id u64, answer ClipboardAnswer) bool {
	return s.answer(id, &Scope{ window: client.clone(), present: true }, .clipboard, Answer{ kind: .clipboard, clipboard: answer })
}

pub fn (s &Shared) answer_commit(id u64, answer CommitAnswer) bool {
	return s.answer(id, &Scope{}, .commit, Answer{ kind: .commit, commit: answer })
}

fn (s &Shared) storage_dir(plugin &string) string {
	return s.cell.get().data_dir + '/' + *plugin + '/storage'
}

pub fn (s &Shared) kill_processes(plugin &string) {
	mut doomed := []Proc{}
	mut state := <-s.cell.get().state
	for key, proc in state.processes {
		if key.starts_with('${plugin.len}:${*plugin}') {
			doomed << proc.clone()
			state.processes.delete(key)
		}
	}
	s.cell.get().state <- state
	kill_all_processes(doomed)
}

pub fn (s &Shared) publish_diagnostics(plugin &string, path &string, items []Diagnostic) ! {
	workspace := s.workspace() or { return not_found('no project is open') }
	empty := items.len == 0
	workspace.publish_diagnostics(plugin, path, items) or { return err }
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut paths := state.diagnostics[*plugin].clone()
	if empty {
		paths = paths.filter(it != *path)
	} else if *path !in paths {
		paths << path.clone()
	}
	if paths.len == 0 {
		state.diagnostics.delete(*plugin)
	} else {
		state.diagnostics[plugin.clone()] = paths
	}
}

pub fn (s &Shared) decoration_sets() map[string][]DecorationSet {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := map[string][]DecorationSet{}
	for k, v in state.decorations { out[k.clone()] = clone_array_decorationset(&v) }
	return out
}

pub fn (s &Shared) console_rule_snapshot() map[string][]ConsoleRule {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := map[string][]ConsoleRule{}
	for k, v in state.console_rules { out[k.clone()] = clone_array_consolerule(&v) }
	return out
}

pub fn (s &Shared) status_items() []StatusSnapshot {
	return s.status_snapshot(&literal_6f49cdbd80, false)
}

pub fn (s &Shared) status_snapshot(client &string, include_window bool) []StatusSnapshot {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut out := []StatusSnapshot{}
	for _, e in state.status {
		out << StatusSnapshot{ plugin: e.plugin.clone(), id: e.id.clone(), item: e.item.clone() }
	}
	if include_window {
		for _, e in state.window_status {
			if e.client == *client {
				out << StatusSnapshot{ plugin: e.plugin.clone(), id: e.id.clone(), item: e.item.clone(), window: true }
			}
		}
	}
	out.sort_with_compare(fn (a &StatusSnapshot, b &StatusSnapshot) int {
		ka := a.plugin + '\x00' + a.id
		kb := b.plugin + '\x00' + b.id
		return if ka < kb {
			-1
		} else if ka > kb {
			1
		} else {
			0
		}
	})
	return out
}

pub fn (s &Shared) context_keys(scope &Scope) []PluginContextKey {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut chosen := map[string]PluginContextKey{}
	for pass in 0 .. 2 {
		for _, e in state.contexts {
			if (pass == 0 && !e.scope.present) || (pass == 1 && scope.present && e.scope.present && e.scope.window == scope.window) {
				chosen[compound([e.plugin.clone(), e.key.clone()])] = PluginContextKey{ plugin: e.plugin.clone(), key: e.key.clone(), value: e.value.clone() }
			}
		}
	}
	mut keys := chosen.keys()
	keys.sort()
	mut out := []PluginContextKey{}
	for key in keys { out << chosen[key].clone() }
	return out
}

pub fn (s &Shared) log_tab(plugin &string, window &string, key &string) ?ServiceLog {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	index := compound([plugin.clone(), window.clone()])
	if index !in state.log_tabs { return none }
	for t in state.log_tabs[index].tabs { if t.key == *key { return t.log.clone() } }
	return none
}

pub fn (s &Shared) forget_log_tabs(plugin &Scope, window &Scope) {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	for key, e in state.log_tabs {
		if (!plugin.present || plugin.window == e.plugin) && (!window.present || window.window == e.window) {
			state.log_tabs.delete(key)
		}
	}
}

pub struct PluginApi {
pub:
	pkg    Package
	shared Shared
}

pub fn new_api(pkg Package, shared Shared) PluginApi {
	return PluginApi{ pkg: pkg, shared: shared }
}

pub fn (api &PluginApi) clone() PluginApi {
	return PluginApi{ pkg: api.pkg.clone(), shared: api.shared.clone() }
}

pub fn (api &^a PluginApi) id[^a]() &^a string { return &api.pkg.manifest.id }

fn (api &PluginApi) require_api(what &string, minor int) ! {
	if api.pkg.manifest.api_minor < minor {
		return invalid('${*what} requires OpenIDEA API 1.${minor}')
	}
}

fn (mut cell SharedCell) drop() {
	mut value := <-cell.state
	_ = value
	cell.state.close()
}

pub fn (s &Shared) set_plugin_workspace(workspace WorkspaceHandle) {
	mut state := <-s.cell.get().state
	state.workspace = workspace
	s.cell.get().state <- state
}
