module pluginhost

import json2
import os
import pluginapi
import sync.arc
import time

struct QueuedEvents {
mut:
	key   QueueKey
	queue EventQueue
}

// Native persistence retains migration completion independently of whether
// any ordinary grant has already been saved. A failed dependency can be retried
// after reopening the host without losing the grants confirmed meanwhile.
struct NativeLedgerFile implements IClone {
	format   int = 1          @[required]
	migrated bool             @[required]
	grants   map[string]Grant @[required]
}

fn read_native_ledger(text &string) NativeLedgerFile {
	if saved := json2.decode[NativeLedgerFile](text.clone()) {
		if saved.format == 1 { return saved.clone() }
		return NativeLedgerFile{ format: 1, migrated: false, grants: map[string]Grant{} }
	}
	// Earlier native versions stored a bare map. Accept their known subject
	// keys, but never reinterpret a malformed envelope as a completed migration.
	legacy := json2.decode[map[string]Grant](text.clone()) or { return NativeLedgerFile{ format: 1, migrated: false, grants: map[string]Grant{} } }
	for subject in legacy.keys() {
		if !subject.starts_with('installed:') && !subject.starts_with('path:') {
			return NativeLedgerFile{ format: 1, migrated: false, grants: map[string]Grant{} }
		}
	}
	return NativeLedgerFile{ format: 1, migrated: true, grants: legacy }
}

struct HostState {
mut:
	plugins               map[string]LoadedPlugin
	persisted             PersistedState
	ledger                map[string]Grant
	needs_migration       bool
	ui                    []UiContribution
	queues                map[string]QueuedEvents
	events                []HostEvent
	extension_changes     []string
	point_owners          map[string]string
	languages             []LanguageConfig
	language_revision     u64
	announced_languages   u64
	skills_revision       u64
	announced_skills      u64
	announced_theme       ?ActiveTheme
	pins                  map[string]BinaryGrant
	project_pins          map[string]BinaryGrant
	updates               map[string]PendingUpdate
	subscriptions         map[string][]EventKind
	debounces             map[string]time.Duration
	editors               map[string]EditorSnapshot
	project_generations   map[string]u64
	clients               map[string]string
	closed_clients        []string
	session_setting_hosts map[string]map[string]string
	session_hosts_only    bool
	settings              map[string]map[string]string
	locale                string        = 'en'
	project_policy        ProjectPolicy = restricted_project
	path_var              PathVar       = environment_path
	initial_load          bool
	startup_finished      bool
	shutting_down         bool
}

struct HostCell implements Drop {
mut:
	plugins_dir string
	services    Services
	limits      Limits
	shared      pluginapi.Shared
	state       chan HostState
	lifecycle   chan bool
	next_token  arc.Atomic[u64]
	sink        fn (&HostEvent) = discard_event
}

pub struct PluginHost implements IClone, Drop {
	cell arc.Arc[HostCell]
}

pub fn new_host(plugins_dir string, services Services, limits Limits) !PluginHost {
	return new_host_with_sink(plugins_dir, services, limits, discard_event) or { return err }
}

pub fn new_host_with_sink(plugins_dir string, services Services, limits Limits, sink fn (&HostEvent)) !PluginHost {
	os.mkdir_all(plugins_dir.clone()) or { return err }
	mut recovery_error := ?string(none)
	services.recover(&plugins_dir) or { recovery_error = err.msg() }
	text := os.read_file(os.join_path(plugins_dir.clone(), state_file)) or { '' }
	persisted := json2.decode[PersistedState](text) or { PersistedState{} }
	ledger_text := os.read_file(os.join_path(plugins_dir.clone(), 'grants.v.json')) or { '' }
	saved_ledger := read_native_ledger(&ledger_text)
	state := chan HostState{cap: 1}
	state <- HostState{ persisted: persisted, ledger: saved_ledger.grants.clone(), needs_migration: !saved_ledger.migrated }
	lifecycle := chan bool{cap: 1}
	lifecycle <- true
	shared := pluginapi.shared_with_services(os.join_path(plugins_dir.clone(), '.data'), services.shared)
	host := PluginHost{
		cell: arc.new(HostCell{
			plugins_dir: plugins_dir
			services:    services
			limits:      limits
			shared:      shared
			state:       state
			lifecycle:   lifecycle
			next_token:  arc.new_atomic(u64(1))
			sink:        sink
		})
	}
	host.refresh_pins()
	if message := recovery_error {
		host.emit(none, HostEvent{ kind: 'dependency_unavailable', body: message.clone() })
	}
	return host
}

pub fn (h &PluginHost) clone() PluginHost { return PluginHost{ cell: h.cell.clone() } }

pub fn (mut h PluginHost) drop() { h.cell.drop() }

fn (mut cell HostCell) drop() {
	// Snapshot owners and release the catalog before runtime callbacks or joins.
	state := <-cell.state
	mut owners := []LoadedPlugin{}
	for id in state.plugins.keys() { owners << state.plugins[id].clone() }
	cell.state <- state
	plugins := owners
	defer { drop_owned(plugins) }
	mut actor_owners := []Actor{}
	for index in 0 .. plugins.len {
		p := &plugins[index]
		cell.shared.block_prompts(p.id())
		mut data := <-p.cell.get().state
		if actor := data.runtime {
			actor_owners << actor.clone()
			data.runtime = none
		}
		p.cell.get().state <- data
	}
	actors := actor_owners
	defer { drop_owned(actors) }
	for index in 0 .. actors.len { actors[index].stop(false) }
	for index in 0 .. actors.len { actors[index].stop(true) }
	cell.shared.finish_process_shutdowns()
	mut final_state := <-cell.state
	final_state.plugins = map[string]LoadedPlugin{}
	drop_owned(final_state)
	cell.state.close()
	cell.lifecycle.close()
	cell.shared.drop()
	cell.next_token.drop()
	cell.plugins_dir = ''.to_owned()
}

fn discard_event(_ &HostEvent) {}

fn restricted_project(_ &string) bool { return false }

fn environment_path() ?string { return os.getenv_opt('PATH') }

fn monotonic_now() i64 { return time.sys_mono_now() }

fn compound(parts []string) string {
	mut out := ''
	for part in parts { out += '${part.len}:${part}' }
	return out
}

fn key_of(key &QueueKey) string {
	client := if value := key.client { compound(['some', value.clone()]) } else { 'none' }
	return compound([key.plugin.clone(), client])
}

fn mailbox_key(key &FilesQueueKey) string {
	// Preserve both Option discriminants: None and Some("") are different keys.
	client := if value := key.client { compound(['some', value.clone()]) } else { 'none' }
	root := if value := key.root { compound(['some', value.clone()]) } else { 'none' }
	return compound([client, root])
}

fn (h &PluginHost) plugins() []LoadedPlugin {
	state := <-h.cell.get().state
	mut out := []LoadedPlugin{}
	mut ids := state.plugins.keys()
	ids.sort()
	for id in ids { out << state.plugins[id].clone() }
	h.cell.get().state <- state
	return out
}

fn (h &PluginHost) is_disabled(id &string) bool {
	state := <-h.cell.get().state
	value := *id in state.persisted.disabled
	h.cell.get().state <- state
	return value
}

fn (h &PluginHost) trusted(root &string) bool {
	state := <-h.cell.get().state
	policy := state.project_policy
	h.cell.get().state <- state
	return policy(root)
}

fn (h &PluginHost) grant_for(subject &string) ?Grant {
	state := <-h.cell.get().state
	candidate := if grant := state.ledger[*subject] { ?Grant(grant.clone()) } else { ?Grant(none) }
	h.cell.get().state <- state
	mut result := candidate or { return none }
	if current := h.cell.get().shared.grant_snapshot(subject) {
		result.net_hosts = current.net_hosts.clone()
		result.setting_hosts = current.setting_hosts.clone()
	}
	return result
}

fn (h &PluginHost) get(id &string) !LoadedPlugin {
	state := <-h.cell.get().state
	result := if p := state.plugins[*id] { ?LoadedPlugin(p.clone()) } else { ?LoadedPlugin(none) }
	h.cell.get().state <- state
	mut p := result or { return error('no plugin "${*id}"') }
	if root := p.cell.get().dev_root {
		if !h.trusted(&root) {
			p.drop()
			return error('Project is in Restricted Mode')
		}
	}
	return p
}

fn (h &PluginHost) is_loaded_from(dir &string) bool {
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		if *plugins[index].dir() == *dir { return true }
	}
	return false
}

pub fn (h &'a PluginHost) plugins_dir['a]() &'a string { return &h.cell.get().plugins_dir }

pub fn (h &PluginHost) ui_snapshot() []UiContribution {
	state := <-h.cell.get().state
	items := state.ui.clone()
	h.cell.get().state <- state
	return items
}

pub fn (h &PluginHost) set_program_path(path PathVar) {
	mut state := <-h.cell.get().state
	state.path_var = path
	h.cell.get().state <- state
}

pub fn (h &PluginHost) set_project_policy(policy ProjectPolicy) {
	mut state := <-h.cell.get().state
	state.project_policy = policy
	h.cell.get().state <- state
}

pub fn (h &PluginHost) drain_events() []HostEvent {
	mut state := <-h.cell.get().state
	values := state.events.clone()
	state.events.clear()
	h.cell.get().state <- state
	return values
}

fn (h &PluginHost) emit(client ?string, event HostEvent) {
	emitted := HostEvent{ kind: event.kind.clone(), plugin_id: event.plugin_id.clone(), client: client, level: event.level.clone(), title: event.title.clone(), body: event.body.clone(), capabilities: event.capabilities.clone(), theme: event.clone().theme }
	mut state := <-h.cell.get().state
	state.events << emitted.clone()
	h.cell.get().state <- state
	h.cell.get().sink(&emitted)
}

fn (h &PluginHost) save_state() {
	state := <-h.cell.get().state
	snapshot := state.persisted.clone()
	h.cell.get().state <- state
	text := json2.encode(snapshot)
	os.write_file(os.join_path(h.cell.get().plugins_dir.clone(), state_file), text) or {
		h.emit(none, HostEvent{ kind: 'warning', body: 'saving plugin state: ${err}' })
	}
}

fn (h &PluginHost) links() Links {
	text := os.read_file(os.join_path(h.cell.get().plugins_dir.clone(), links_file)) or { return Links{} }
	return json2.decode[Links](text) or { Links{} }
}

fn (h &PluginHost) save_links(links &Links) ! {
	text := json2.encode(links.clone())
	os.write_file(os.join_path(h.cell.get().plugins_dir.clone(), links_file), text) or { return err }
}
