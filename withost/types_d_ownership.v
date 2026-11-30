// Native translation of ide-plugin/src/wit_host.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
module withost

import pluginapi
import time

pub const max_edits = 10000
pub const max_diagnostics = 5000
pub const max_request_body = 8 << 20
pub const websocket_handshake_timeout = 10 * time.second
pub const max_find = u32(10000)
pub const max_status_text = 128
pub const max_pick_items = 5000
pub const max_pick_key = 256
pub const max_file_filters = 32
pub const max_args = 256
pub const max_arg_bytes = 4096
pub const max_env = 64
pub const max_env_name = 256
pub const max_env_value = 4096
pub const max_chunk = 1 << 20
pub const max_stdin_bytes = 1 << 20
pub const max_menu_entries = 64
pub const max_actions = 3
pub const max_commit_message = 64 << 10
pub const max_watched_paths = 32
pub const host_io_unwind_grace = 250 * time.millisecond
pub const max_view_message = 8 << 20
pub const max_lsp_method = 256
pub const max_lsp_params = 1 << 20
pub const max_title = 256
pub const max_text = 1 << 20
pub const max_clipboard_bytes = 16 << 20

// Native !T retains two classes of failure: guest-visible HostError and table traps.
pub type Fallible = ResourceTrap | pluginapi.HostError

pub struct ResourceTrap {
	Error
pub:
	message string
}

pub fn (e ResourceTrap) msg() string { return e.message.clone() }

pub fn (e ResourceTrap) code() int { return -1 }

pub enum ResourceKind {
	project
	editor
	invocation
	task
	child
	websocket
	response_stream
	connection
	loopback
}

pub struct Resource {
pub:
	id   u32
	kind ResourceKind
}

pub struct ProjectRes {
pub:
	root       string
	generation u64
}

pub struct EditorContext {
pub:
	path       string
	language   string
	selections []pluginapi.Range
}

pub struct EditorRes {
pub:
	ctx EditorContext
}

pub struct InvocationRes {}

pub struct TaskRes {
pub:
	id u64
}

pub struct ChildRes {
pub:
	id u64
}

pub struct WebSocketRes {
pub:
	id u64
}

pub struct ResponseStreamRes {
pub:
	id      u64
	status  u16
	headers []pluginapi.Pair
}

pub struct ConnectionRes {
pub:
	id u64
}

pub struct LoopbackRes {
pub:
	id  u64
	uri string
}

pub type ResourceValue = ChildRes
	| ConnectionRes
	| EditorRes
	| InvocationRes
	| LoopbackRes
	| ProjectRes
	| ResponseStreamRes
	| TaskRes
	| WebSocketRes

pub struct Invocation {
pub:
	client          pluginapi.Scope
	workspace_root  pluginapi.Scope
	editor          []EditorContext
	selected_paths  []string
	command_chain   []string
	global_settings bool
}

pub struct Limits {
pub:
	timeout    time.Duration = 5 * time.second
	background time.Duration = 60 * time.second
	fuel       u64           = 5000000000
}

pub struct StoreConfig {
pub:
	plugin_id            string
	subject              string
	granted              []pluginapi.Capability
	invocation           Invocation
	interactive          bool
	user_invoked         bool
	action_prompt_client pluginapi.Scope
	limits               Limits
	services             Services
}

pub struct StoreData implements Drop {
pub mut:
	host_owners []pluginapi.PluginApi
	services    Services
	plugin_id   string
	subject     string
	granted     []pluginapi.Capability
	limits      Limits

	invocation           Invocation
	interactive          bool
	user_invoked         bool
	action_prompt_client pluginapi.Scope
	cancel               pluginapi.CancellationToken
	hard_cancel          pluginapi.CancellationToken = pluginapi.new_cancellation_token()
	deadline             i64
	call_started         i64
	timeout              time.Duration
	active_fuel          u64
	host_io_grace_used   bool
	last_report          i64
mut:
	next_resource     u32
	kinds             map[u32]ResourceKind
	projects_table    map[u32]ProjectRes
	editors_table     map[u32]EditorRes
	tasks_table       map[u32]TaskRes
	children_table    map[u32]ChildRes
	websockets_table  map[u32]WebSocketRes
	streams_table     map[u32]ResponseStreamRes
	connections_table map[u32]ConnectionRes
	loopbacks_table   map[u32]LoopbackRes
	open_tasks        []u64
}

pub fn new_store(host pluginapi.PluginApi, config StoreConfig) StoreData {
	now := time.sys_mono_now()
	return StoreData{
		host_owners:          [host]
		services:             config.services
		plugin_id:            config.plugin_id
		subject:              config.subject
		granted:              config.granted
		invocation:           config.invocation
		interactive:          config.interactive
		user_invoked:         config.user_invoked
		action_prompt_client: config.action_prompt_client
		limits:               config.limits
		cancel:               pluginapi.new_cancellation_token()
		deadline:             now + i64(config.limits.timeout)
		call_started:         now
		timeout:              config.limits.timeout
		active_fuel:          config.limits.fuel
	}
}

pub fn (r &ProjectRes) clone() ProjectRes {
	return ProjectRes{ root: r.root.clone(), generation: r.generation }
}

pub fn (e &EditorContext) clone() EditorContext {
	return EditorContext{ path: e.path.clone(), language: e.language.clone(), selections: e.selections.clone() }
}

pub fn (e &EditorRes) clone() EditorRes { return EditorRes{ ctx: e.ctx.clone() } }

pub fn (r &ResponseStreamRes) clone() ResponseStreamRes {
	mut headers := []pluginapi.Pair{}
	for h in r.headers { headers << h.clone() }
	return ResponseStreamRes{ id: r.id, status: r.status, headers: headers }
}

pub fn (r &LoopbackRes) clone() LoopbackRes { return LoopbackRes{ id: r.id, uri: r.uri.clone() } }

pub fn (r &ChildRes) drop(host &pluginapi.PluginApi) { host.release_process(r.id) }

pub fn (r &WebSocketRes) drop(host &pluginapi.PluginApi) { host.websocket_close(r.id) }

pub fn (r &ResponseStreamRes) drop(host &pluginapi.PluginApi) { host.http_stream_close(r.id) }

pub fn (r &ConnectionRes) drop(host &pluginapi.PluginApi) { host.ipc_close(r.id) }

pub fn (r &LoopbackRes) drop(host &pluginapi.PluginApi) { host.close_loopback(r.id) }

pub fn (mut s StoreData) push(value ResourceValue) !Resource {
	if s.next_resource == ~u32(0) { return ResourceTrap{ message: 'resource table exhausted' } }
	s.next_resource++
	id := s.next_resource
	kind := match value {
		ProjectRes {
			s.projects_table[id] = value.clone()
			ResourceKind.project
		}
		EditorRes {
			s.editors_table[id] = value.clone()
			ResourceKind.editor
		}
		InvocationRes { ResourceKind.invocation }
		TaskRes {
			s.tasks_table[id] = value
			ResourceKind.task
		}
		ChildRes {
			s.children_table[id] = value
			ResourceKind.child
		}
		WebSocketRes {
			s.websockets_table[id] = value
			ResourceKind.websocket
		}
		ResponseStreamRes {
			s.streams_table[id] = value.clone()
			ResourceKind.response_stream
		}
		ConnectionRes {
			s.connections_table[id] = value
			ResourceKind.connection
		}
		LoopbackRes {
			s.loopbacks_table[id] = value.clone()
			ResourceKind.loopback
		}
	}
	s.kinds[id] = kind
	return Resource{ id: id, kind: kind }
}

fn (s &StoreData) check_resource(r Resource, kind ResourceKind) ! {
	actual := s.kinds[r.id] or { return ResourceTrap{ message: 'unknown or released resource' } }
	if r.kind != kind || actual != kind { return ResourceTrap{ message: 'resource type mismatch' } }
}

pub fn (mut s StoreData) delete_resource(r Resource) ! {
	s.check_resource(r, r.kind) or { return err }
	match r.kind {
		.project { s.projects_table.delete(r.id) }
		.editor { s.editors_table.delete(r.id) }
		.invocation {}
		.task {
			id := s.tasks_table[r.id].id
			s.host().task_end(id)
			s.open_tasks = s.open_tasks.filter(it != id)
			s.tasks_table.delete(r.id)
		}
		.child {
			s.children_table[r.id].drop(s.host())
			s.children_table.delete(r.id)
		}
		.websocket {
			s.websockets_table[r.id].drop(s.host())
			s.websockets_table.delete(r.id)
		}
		.response_stream {
			s.streams_table[r.id].drop(s.host())
			s.streams_table.delete(r.id)
		}
		.connection {
			s.connections_table[r.id].drop(s.host())
			s.connections_table.delete(r.id)
		}
		.loopback {
			s.loopbacks_table[r.id].drop(s.host())
			s.loopbacks_table.delete(r.id)
		}
	}
	s.kinds.delete(r.id)
}

pub fn (mut s StoreData) drop() {
	ids := s.kinds.keys()
	for id in ids {
		kind := s.kinds[id]
		s.delete_resource(Resource{ id: id, kind: kind }) or {}
	}
	for id in s.open_tasks { s.host().task_end(id) }
	s.open_tasks = []u64{}
	s.cancel.drop()
	s.hard_cancel.drop()
	s.host_owners = []pluginapi.PluginApi{}
	s.plugin_id = ''.to_owned()
	s.subject = ''.to_owned()
	s.granted = []pluginapi.Capability{}
	s.invocation = Invocation{}
	s.action_prompt_client = pluginapi.Scope{}
	s.kinds = map[u32]ResourceKind{}
	s.projects_table = map[u32]ProjectRes{}
	s.editors_table = map[u32]EditorRes{}
	s.tasks_table = map[u32]TaskRes{}
	s.children_table = map[u32]ChildRes{}
	s.websockets_table = map[u32]WebSocketRes{}
	s.streams_table = map[u32]ResponseStreamRes{}
	s.connections_table = map[u32]ConnectionRes{}
	s.loopbacks_table = map[u32]LoopbackRes{}
}

pub fn (mut s StoreData) new_invocation() !Resource {
	return s.push(InvocationRes{}) or { return err }
}

pub fn (mut s StoreData) drop_invocation(r Resource) { s.delete_resource(r) or {} }

pub fn (s &StoreData) invocation_drop(r Resource) {
	_ = r
	_ = s.next_resource
}

pub fn (s &StoreData) client() pluginapi.Scope { return s.invocation.client.clone() }

fn (s &StoreData) project_root(r Resource) !string {
	s.check_resource(r, .project) or { return err }
	return s.projects_table[r.id].root.clone()
}

fn (s &StoreData) editor_context(r Resource) !EditorContext {
	s.check_resource(r, .editor) or { return err }
	return s.editors_table[r.id].ctx.clone()
}

fn (s &StoreData) resource_id(r Resource, kind ResourceKind) !u64 {
	s.check_resource(r, kind) or { return err }
	return match kind {
		.task { s.tasks_table[r.id].id }
		.child { s.children_table[r.id].id }
		.websocket { s.websockets_table[r.id].id }
		.response_stream { s.streams_table[r.id].id }
		.connection { s.connections_table[r.id].id }
		.loopback { s.loopbacks_table[r.id].id }
		else { return ResourceTrap{ message: 'resource has no host identifier' } }
	}
}

pub enum FileKind {
	file
	directory
	symlink
	other
}

pub struct FileStat {
pub:
	kind     FileKind
	size     u64
	modified ?u64
}

pub struct DirEntry {
pub:
	name string
	kind FileKind
}

pub enum ResolveMode {
	read
	write
	background
	inside
	new_path
}

pub struct SandboxRequest {
pub:
	mode       ResolveMode
	roots      []string
	grants     []pluginapi.Capability
	path       string
	grant_mode bool
}

pub enum Severity {
	error
	warning
	info
	hint
}

pub struct RelatedDiagnostic {
pub:
	location pluginapi.Location
	message  string
}

pub struct Diagnostic {
pub:
	range    pluginapi.Range
	severity Severity
	message  string
	code     ?string
	source   ?string
	tags     []string
	related  []RelatedDiagnostic
}

pub struct CoreDiagnostic {
pub:
	range       pluginapi.Range
	severity    Severity
	message     string
	code        ?string
	source      ?string
	unnecessary bool
	deprecated  bool
	server      ?string
}

pub struct FileProblems {
pub:
	path        string
	source      string
	diagnostics []CoreDiagnostic
}

pub struct WitFileProblems {
pub:
	path        string
	source      string
	diagnostics []Diagnostic
}

pub enum DependencyStatus {
	resolved
	omitted_for_conflict
	omitted_for_duplicate
	version_managed
}

pub struct DependencyNode {
pub:
	group             string
	artifact          string
	version           string
	scope             string
	status            DependencyStatus
	requested_version ?string
	parent            ?u32
}

pub struct RunCommandOverride {
pub:
	name         string
	args         []string
	workdir_args ?[]string
}

pub struct RunTarget {
pub:
	id             string
	name           string
	program        string
	args           []string
	workdir_args   []string
	container_root ?string
	commands       []RunCommandOverride
}

pub struct LegacyRunTarget {
pub:
	id             string
	name           string
	program        string
	args           []string
	workdir_args   []string
	container_root ?string
	commands       []LegacyRunCommand
}

pub struct LegacyRunCommand {
pub:
	name string
	args []string
}

pub struct DataSource {
pub:
	id       string
	name     string
	driver   string
	host     ?string
	port     ?u16
	database ?string
	user     ?string
	url      ?string
	options  []pluginapi.Pair
}

pub struct NetRequest {
pub:
	method     string
	url        string
	headers    []pluginapi.Pair
	body       ?[]u8
	timeout_ms ?u32
}

pub struct WebsocketBatch {
pub:
	messages [][]u8
	closed   bool
}

pub struct BodyChunk {
pub:
	bytes []u8
	done  bool
}

pub struct ContentDiff {
pub:
	left        string
	right       string
	left_label  ?string
	right_label ?string
	title       ?string
}

// WIT content-tab replies contain a complete content diff: both sides exist.
// FileDiff is broader because its absent sides represent missing files.
pub struct ContentReply {
pub:
	content   ?string
	saved     ?bool
	read_only ?bool
	status    ?string
	error     ?string
	diff      ?ContentDiff
}

pub struct FileDialog {
pub:
	save    bool
	name    ?string
	filters []pluginapi.FileFilter
}

pub type ContextValue = bool | f64 | string

pub enum LogLevel {
	trace
	debug
	info
	warn
	error
}

pub fn (s &^a StoreData) host[^a]() &^a pluginapi.PluginApi { return &s.host_owners[0] }
