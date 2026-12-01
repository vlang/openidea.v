module pluginhost

import sync.arc
import time

pub const state_file = 'state.json'
pub const links_file = 'links.json'
pub const dev_plugins_dir = '.openidea/plugins'
const latency_window = 128
const max_queued_events = 500
const idle_batch = 2 * time.second
const max_debounce_wait = 5 * time.second

pub enum PluginStatus {
	disabled
	@static
	inactive
	active
	needs_consent
	failed
	blocked
}

pub fn (s PluginStatus) is_live() bool { return s in [.@static, .inactive, .active] }

pub enum PluginSource {
	installed
	dev
	linked
}

pub enum ActivationKind {
	startup_finished
	command
	language
	file
	view
	event
	schedule
}

pub struct ActivationEvent implements IClone {
pub:
	kind    ActivationKind
	value   string
	seconds u32
}

pub struct SettingProperty implements IClone {
pub:
	key           string
	kind          string
	default_value string
}

pub struct Declaration implements IClone {
pub:
	key        string
	title      string
	location   string
	detail     bool
	payload    string
	properties []SettingProperty
}

pub struct Manifest implements IClone {
pub mut:
	id                    string
	name                  string
	version               string = '0.0.0'
	description           string
	authors               []string
	homepage              ?string
	change_notes          ?string
	icon                  ?string
	icon_dark             ?string
	wasm                  ?string
	legacy                bool
	activation            []ActivationEvent
	required              []string
	optional              []string
	depends               []string
	extension_points      []string
	contributes           map[string][]Declaration
	java_agent_jar        ?string
	java_agent_vm_options []string
}

pub fn (m &Manifest) declares(cap &string) bool { return *cap in m.required || *cap in m.optional }

pub struct Package implements IClone {
pub:
	manifest Manifest
	dir      string
	digest   string
}

pub struct PreparedSet implements IClone {
pub mut:
	files        []string
	capabilities []string
	warnings     []string
	items        []UiContribution
}

// Native declarations are consumed by ui2 adapters; payload is declaration data,
// never executable JavaScript, HTML, a webview, or a browser transport.
pub struct UiContribution implements IClone {
pub:
	plugin_id   string
	point       string
	key         string
	declaration Declaration
}

pub struct PluginDocs implements IClone {
pub:
	description          string
	description_locales  map[string]string
	change_notes         ?string
	change_notes_locales map[string]string
	files                []string
}

pub struct ContributionCount implements IClone {
pub:
	point string
	count int
}

pub struct CapabilityInfo implements IClone {
pub mut:
	id          string
	optional    bool
	granted     bool
	risk        int
	description string
}

pub struct PluginStats implements IClone {
pub mut:
	activations   u32
	activation_ms f64
	calls         u32
	errors        u32
	max_call_ms   f64
	p95_call_ms   f64
	slow_calls    u32
	crashes       u32
	reclaims      u32
}

struct Meta implements IClone {
mut:
	uninstalling              bool
	status                    PluginStatus
	error                     ?string
	warnings                  []string
	granted                   []string
	pending                   []string
	declared_extra            []string
	stats                     PluginStats
	latencies                 []f32
	failures                  u32
	retry_at                  ?i64
	has_syntax                bool
	has_run_target_validation bool
	next_schedule             ?i64
	publisher                 ?string
}

fn new_meta() Meta { return Meta{ status: .disabled } }

fn (mut m Meta) record_call(elapsed time.Duration, ok bool) {
	ms := f64(elapsed) / f64(time.millisecond)
	m.stats.calls++
	if ms > m.stats.max_call_ms { m.stats.max_call_ms = ms }
	if !ok { m.stats.errors++ }
	if m.latencies.len == latency_window { m.latencies.delete(0) }
	m.latencies << f32(ms)
}

fn (m &Meta) p95() f64 {
	if m.latencies.len == 0 { return 0 }
	mut sorted := m.latencies.clone()
	sorted.sort()
	return f64(sorted[(sorted.len * 95 + 99) / 100 - 1])
}

pub struct Consent implements IClone {
pub:
	optional      []string
	signer_change bool
}

pub fn consent_all() Consent { return Consent{ optional: ['*'], signer_change: true } }

fn (c &Consent) accepts(cap &string) bool { return '*' in c.optional || *cap in c.optional }

pub struct ThemeRef implements IClone {
pub mut:
	plugin string
	theme  string
	frame  ?string
}

struct PersistedState implements IClone {
mut:
	disabled   []string
	theme      ?ThemeRef
	market_url ?string
}

struct Links implements IClone {
mut:
	paths []string
}

pub struct ActiveTheme implements IClone {
pub:
	plugin_id   string
	key         string
	declaration Declaration
}

pub struct BinaryGrant implements IClone {
pub:
	path string
	hash string
}

pub struct Grant implements IClone {
pub mut:
	confirmed        bool
	ask_on_use       bool
	version          string
	hash             string
	granted          []string
	declined         []string
	net_hosts        []string
	setting_hosts    map[string]string
	binaries         map[string]BinaryGrant
	project_binaries map[string]map[string]BinaryGrant
	program_choices  map[string]string
}

pub struct GrantRequest implements IClone {
pub:
	subject      string
	plugin_id    string
	version      string
	package_hash string
	required     []string
	optional     []string
}

pub struct Decision implements IClone {
pub:
	allowed bool
	granted []string
	pending []string
}

pub struct PluginNetSetting implements IClone {
pub:
	setting string
	http    bool
	host    ?string
	pending ?string
}

pub struct PluginJavaAgent implements IClone {
pub:
	file_name  string
	vm_options []string
	approved   bool
}

pub struct PluginInfo implements IClone {
pub:
	id                   string
	name                 string
	version              string
	description          string
	description_locales  map[string]string
	authors              []string
	homepage             ?string
	change_notes         ?string
	change_notes_locales map[string]string
	icon                 ?string
	java_agent           ?PluginJavaAgent
	source               PluginSource
	path                 string
	enabled              bool
	status               PluginStatus
	error                ?string
	has_code             bool
	capabilities         []CapabilityInfo
	net_hosts            []string
	net_settings         []PluginNetSetting
	contributions        []ContributionCount
	activation           []ActivationEvent
	warnings             []string
	stats                PluginStats
	publisher            ?string
	previous_version     ?string
	depends              []string
	dependents           []string
	extension_points     []string
}

pub struct PluginsSnapshot implements IClone {
pub:
	plugins      []PluginInfo
	active_theme ?ActiveTheme
	ui           []UiContribution
}

pub struct InstallPreview implements IClone {
pub:
	id             string
	name           string
	version        string
	description    string
	authors        []string
	has_code       bool
	capabilities   []CapabilityInfo
	contributions  []ContributionCount
	warnings       []string
	replaces       ?string
	unsigned       bool
	publisher      ?string
	signer_changed bool
	needs_consent  bool
}

pub struct CatalogPlugin implements IClone {
pub:
	id                   string
	name                 string
	version              string
	description          string
	description_locales  map[string]string
	authors              []string
	homepage             ?string
	change_notes         ?string
	change_notes_locales map[string]string
	icon                 ?string
	path                 string
	problem              ?string
	has_code             bool
	capabilities         []CapabilityInfo
	contributions        []ContributionCount
}

pub struct Limits {
pub:
	timeout         time.Duration = 30 * time.second
	edit_soft       time.Duration = 100 * time.millisecond
	edit_hard       time.Duration = 5 * time.second
	idle_timeout    ?time.Duration
	max_failures    u32           = 3
	restart_backoff time.Duration = time.second
}

fn (l &Limits) backoff(failures u32) time.Duration {
	shift := if failures > 7 {
		u32(6)
	} else if failures == 0 {
		u32(0)
	} else {
		failures - 1
	}
	return l.restart_backoff * i64(u64(1) << shift)
}

pub type ProjectPolicy = fn (&string) bool
pub type PathVar = fn () ?string

pub struct Invocation implements IClone {
pub:
	client          ?string
	workspace_root  ?string
	editor          ?EditorSnapshot
	selected_paths  []string
	global_settings bool
	command_chain   []string
}

pub enum EventKind {
	document_changed
	file_closed
	input_mode_changed
	caret_moved
	editor_focused
	file_opened
	file_saved
	files_changed
	watched_files_changed
	settings_changed
	extensions_changed
	run_exited
	terminal_exited
	content_tab_action
	websocket_ready
	project_closed
	scheduled
	action_performed
	vcs_changed
	problems_changed
}

pub struct WorkbenchEvent implements IClone {
pub:
	kind       EventKind
	path       string
	project    ?string
	plugin_id  string
	values     []string
	generation u64
}

pub struct FilesSource implements IClone {
pub:
	project    string
	generation u64
}

struct EventQueue implements IClone {
mut:
	since        i64
	last_event   i64
	events       []WorkbenchEvent
	files_source ?FilesSource
}

struct QueueKey implements IClone {
	plugin string
	client ?string
}

struct FilesQueueKey implements IClone {
	client ?string
	root   ?string
}

struct PendingFiles implements IClone {
mut:
	queue EventQueue
	actor arc.Weak[ActorCell]
	token u64
}

struct Batches {
mut:
	pending       u32
	running       []EventKind
	files_pending map[string]PendingFiles
	running_token u64
}

struct BatchCell implements Drop {
	state chan Batches
}

fn (mut b BatchCell) drop() {
	value := <-b.state
	drop_owned(value)
	b.state.close()
}

struct BatchTicket implements Drop {
mut:
	batches   arc.Arc[BatchCell]
	files_key ?string
	token     u64
}

fn (mut ticket BatchTicket) drop() {
	mut batches := <-ticket.batches.get().state
	if key := ticket.files_key {
		if pending := batches.files_pending[key] {
			if pending.token == ticket.token { batches.files_pending.delete(key) }
		}
	}
	if batches.pending > 0 { batches.pending-- }
	if batches.running_token == ticket.token {
		batches.running = []
		batches.running_token = 0
	}
	ticket.batches.get().state <- batches
	ticket.batches.drop()
	ticket.files_key = none
}

struct PluginCell implements Drop {
mut:
	pkg        Package
	docs       PluginDocs
	icon       ?string
	invalid    bool
	source     PluginSource
	dev_root   ?string
	serial     u64
	state      chan PluginState
	activating chan bool
	batches    arc.Arc[BatchCell]
}

struct PluginState {
mut:
	meta    Meta
	runtime ?Actor
}

pub struct LoadedPlugin implements IClone, Drop {
	cell arc.Arc[PluginCell]
}

pub fn (p &LoadedPlugin) clone() LoadedPlugin { return LoadedPlugin{ cell: p.cell.clone() } }

fn (mut p LoadedPlugin) drop() { p.cell.drop() }

fn (mut p PluginCell) drop() {
	plugin_state := <-p.state
	if actor := plugin_state.runtime { actor.stop(false) }
	drop_owned(plugin_state)
	p.state.close()
	p.activating.close()
	p.batches.drop()
	p.pkg = Package{}
	p.docs = PluginDocs{}
	p.icon = none
	p.dev_root = none
}

fn (p &LoadedPlugin) record_call(elapsed time.Duration, ok bool, healthy bool) {
	mut plugin_state := <-p.cell.get().state
	plugin_state.meta.record_call(elapsed, ok)
	if healthy && plugin_state.meta.failures > 0 {
		plugin_state.meta.failures = 0
		plugin_state.meta.retry_at = none
		plugin_state.meta.error = none
	}
	p.cell.get().state <- plugin_state
}

pub fn (p &'a LoadedPlugin) id['a]() &'a string { return &p.cell.get().pkg.manifest.id }

fn (p &'a LoadedPlugin) manifest['a]() &'a Manifest { return &p.cell.get().pkg.manifest }

fn (p &'a LoadedPlugin) dir['a]() &'a string { return &p.cell.get().pkg.dir }

pub fn (p &LoadedPlugin) status() PluginStatus {
	state := <-p.cell.get().state
	value := state.meta.status
	p.cell.get().state <- state
	return value
}

fn (p &LoadedPlugin) subject() string {
	if p.cell.get().source == .installed { return 'installed:${*p.id()}' }
	return 'path:${*p.dir()}'
}

struct PendingUpdate implements IClone {
	previous string
	grant    ?Grant
}

pub struct HostEvent implements IClone {
pub:
	kind         string
	plugin_id    string
	client       ?string
	level        string
	title        string
	body         string
	capabilities []CapabilityInfo
	theme        ?ActiveTheme
}

pub struct WatchChange implements IClone {
pub:
	plugin  string
	client  string
	project string
	events  []WorkbenchEvent
}

pub struct LanguageConfig implements IClone {
pub:
	plugin   string
	id       string
	programs []string
	payload  string
}

pub struct RemoteLanguage implements IClone {
pub:
	plugin   string
	language LanguageConfig
	granted  []string
}

pub struct SecretState implements IClone {
pub:
	name string
	set  bool
}

pub struct CommitCheckRef implements IClone {
pub:
	plugin_id string
	check     string
}

pub struct CommitCheckResult implements IClone {
pub:
	plugin_id string
	check     string
	title     string
	problems  []string
	error     ?string
}
