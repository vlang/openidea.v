module lspmanager

import sync.arc
import time
import x.json2

pub const dart_server = 'dart'
pub const css_server = 'vscode-css-language-server'
pub const default_timeout = 10 * time.second
pub const completion_timeout = 5 * time.second
pub const long_timeout = 30 * time.second
pub const initialize_timeout = 300 * time.second
pub const start_wait = 10 * time.second
pub const file_op_start_wait = 20 * time.second
pub const file_op_sample = 200
pub const virtual_cache_limit = 256
pub const rename_attempts = 5
pub const rename_retry_delay = 300 * time.millisecond
pub const stale_retries = 2
pub const stale_retry_delay = 150 * time.millisecond
pub const implementation_concurrency = 4
pub const java_implementations = 'openidea.java.implementations'
pub const java_implementation_locations = 'openidea.java.implementationLocations'

pub enum Encoding {
	utf8
	utf16
	utf32
}

pub enum SyncKind {
	none
	full
	incremental
}

pub enum GotoKind {
	definition
	declaration
	type_definition
	implementation
}

pub enum HierarchyDirection {
	incoming
	outgoing
}

pub enum ServerStatus {
	idle
	starting
	ready
	busy
	missing
	misconfigured
	crashed
	stopped
}

pub enum ErrorKind {
	cancelled
	unavailable
	protocol
	invalid
	not_found
	internal
	timed_out
}

pub struct LspError implements IClone {
pub:
	kind    ErrorKind
	message string
}

pub fn (e &LspError) msg() string { return e.message.clone() }

pub fn (e &LspError) code() int { return int(e.kind) }

fn failure(kind ErrorKind, message string) IError {
	return LspError{ kind: kind, message: message }
}

fn cancelled() IError { return failure(.cancelled, 'request cancelled') }

fn is_cancelled(e IError) bool { return e is LspError && e.kind == .cancelled }

pub struct CancellationToken implements IClone, Drop {
	flag arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ flag: arc.new_atomic(false) }
}

pub fn (t &CancellationToken) clone() CancellationToken {
	return CancellationToken{ flag: t.flag.clone() }
}

pub fn (t &CancellationToken) cancel() { t.flag.store(true) }

pub fn (t &CancellationToken) is_cancelled() bool { return t.flag.load() }

pub fn (mut t CancellationToken) drop() { t.flag.drop() }

pub struct Pos {
pub:
	line int
	col  int
}

pub struct Range {
pub:
	start Pos
	end   Pos
}

pub struct AppliedChange implements IClone {
pub:
	range Range
	text  string
}

pub struct Location implements IClone {
pub:
	path  string
	range Range
	uri   ?string
}

pub struct References implements IClone {
pub mut:
	locations         []Location
	classified        []json2.Any
	incomplete        ?string
	libraries_skipped bool
}

pub struct CompletionList implements IClone {
pub mut:
	is_incomplete bool
	items         []json2.Any
}

pub struct CodeActionQuery implements IClone {
pub:
	actions          []json2.Any
	advertised_kinds ?[]string
}

pub struct Renamed implements IClone {
pub:
	preview    bool
	edit       json2.Any
	incomplete ?string
}

pub struct FileRenameEdits implements IClone {
pub mut:
	edit    json2.Any = json2.Any(map[string]json2.Any{})
	servers []string
	errors  []string
}

pub struct CallHierarchy implements IClone {
pub:
	root       ?json2.Any
	items      []json2.Any
	incomplete ?string
}

pub struct FormatOptions {
pub:
	tab_size      int  = 4
	insert_spaces bool = true
}

pub struct FileMove implements IClone {
pub:
	from   string
	to     string
	is_dir bool
}

pub struct PathKind implements IClone {
pub:
	path   string
	is_dir bool
}

// Native scope-engine boundary, shared with the project host's candidate hook.
pub struct CandidateQuery implements IClone {
pub:
	root      string
	word      string
	languages []string
	skip      []string
	limit     int
}

pub struct CandidateFiles implements IClone {
pub:
	files     []string
	limit_hit bool
}

// SDK configuration retains TypeScript project extras when it passes through
// the LSP manager. The arrays and nested map values belong to this snapshot.
pub struct ProjectExtras implements IClone {
pub mut:
	extensions []string
	paths      map[string][]string
}

pub struct LanguageServerConfig implements IClone {
pub mut:
	name                   string
	command                string
	args                   []string
	env                    map[string]string
	requires_env           []string
	root_markers           []string
	fallback               bool
	require_root_marker    bool
	replaces               []string
	tsserver_project       bool
	tsserver_project_extras ProjectExtras
	resync_on_configuration bool
	settings               json2.Any = json2.Any(json2.Null{})
	initialization_options json2.Any = json2.Any(json2.Null{})
	features               []string
	code_action_kinds      []string
	launch_error           ?string
	install_hint           ?string
	connect                ?string
	max_java               ?u32
	display_name           ?string
	pinned                 ?string
}

pub struct LanguageDefinition implements IClone {
pub:
	id         string
	extensions []string
	servers    []LanguageServerConfig
}

pub struct ServerCaps implements IClone {
pub mut:
	raw                 json2.Any = json2.Any(map[string]json2.Any{})
	encoding            Encoding  = .utf16
	sync_kind           SyncKind
	open_close          bool
	save                ?bool
	commands            []string
	completion_triggers []string
	code_action_kinds   ?[]string
	content_schemes     []string
	semantic_types      []string
	semantic_modifiers  []string
}

pub fn (c &ServerCaps) has(name string) bool {
	v := j_get(&c.raw, name) or { return false }
	if v is bool { return v }
	return v !is json2.Null
}

pub fn (c &ServerCaps) has_sub(name string, key string) bool {
	v := j_ptr(&c.raw, '/${name}/${key}') or { return false }
	if v is bool { return v }
	return v !is json2.Null
}

struct Attached implements IClone {
mut:
	server     u64
	opened_gen ?u64
}

struct ClosingLabels implements IClone {
	server     u64
	generation u64
	hints      []json2.Any
}

struct FlutterOutline implements IClone {
	server     u64
	generation u64
	items      []json2.Any
}

struct DocState implements IClone {
mut:
	path             string
	canonical        string
	uri              string
	language         string
	version          int
	text             string
	servers          []Attached
	compose_detected bool
	notebook         ?string
	changed          i64
	flutter_outline  ?FlutterOutline
	closing_labels   ?ClosingLabels
}

pub struct Server implements IClone {
pub mut:
	id          u64
	name        string
	root        string
	config      LanguageServerConfig
	effective   LanguageServerConfig
	languages   []string
	generation  u64
	status      ServerStatus
	caps        ServerCaps
	peer        u64
	pid         ?int
	restarts    int
	loading     bool
	indexing    bool
	stderr      []string
	start_error string
	resolved_binary ?string
	watch_roots []string
	watchers    json2.Any = json2.Any([]json2.Any{})
	diagnostics map[string][]json2.Any
	progress    map[string]Progress
	start_token CancellationToken = new_cancellation_token()
	java_autobuild_suspended bool
	external_loading u64
mut:
	conn        ?Conn
	phase       Phase
	phase_epoch u64
	restarting  bool
	ready_since ?u64
	launch_error string
	launch_error_generation ?u64
	initialized ?Running
	has_effective bool
	java_ready bool
	import_state ?json2.Any
	transient map[string]Transient
	pushed map[string][]json2.Any
	pulled map[string]Pulled
	pulls map[string]u64
	published map[string]u64
	published_epoch u64
}

struct Target implements IClone {
	server Server
}

fn (t &Target) enc() Encoding { return t.server.caps.encoding }

fn (t &Target) caps() ServerCaps { return t.server.caps.clone() }

struct DocSnap implements IClone {
	version  int
	path     string
	uri      string
	language string
	text     string
	servers  []u64
	changed  i64
}

struct JdtlsWorkspace implements IClone {
mut:
	initialized      bool
	shared_workspace bool
	roots            []string
	transitioning    bool
}

struct Decoding implements IClone {
	encoding   string
	has_bom    bool
	can_reload bool
}

fn server_text() Decoding { return Decoding{ encoding: 'utf-8' } }

struct SourceAttachment implements IClone {
	path              ?string
	encoding          ?string
	can_edit_encoding bool
}

struct SourceImplementations implements IClone {
	locations []Location
	complete  bool
}

struct TargetImplementations implements IClone {
	locations []?Location
}

pub struct LoadedText implements IClone {
pub:
	text     string
	encoding string = 'utf-8'
	has_bom  bool
}

pub struct JarSource implements IClone {
pub:
	entry  string
	loaded LoadedText
}

pub struct VirtualDocument implements IClone {
pub:
	uri                 string
	text                string
	language_id         string
	title               string
	description         ?string
	decompiled          bool
	encoding            string
	has_bom             bool
	can_reload_encoding bool
}

pub struct ServerInfo implements IClone {
pub:
	id        u64
	name      string
	root      string
	languages []string
	status    ServerStatus
	pid       ?int
	label     string
}

pub struct Event implements IClone {
pub:
	kind   string
	server u64
	path   string
	source string
	value  json2.Any = json2.Any(json2.Null{})
}

pub type ApplyEditHook = fn (json2.Any) bool
pub type ConfigFn = fn (mut LanguageServerConfig, string)
pub type ConfigHook = fn (mut LanguageServerConfig, string)
pub type PrepareFn = fn (&LanguageServerConfig, string, &CancellationToken)
pub type ServersFn = fn (string, []LanguageServerConfig) []LanguageServerConfig
pub type WatchRootsFn = fn ([]string)
pub type JdtlsSharedFn = fn () bool
pub type Partial = fn ([]Location)
pub type PartialReferences = fn (References)

struct Outcome {
mut:
	value       ?json2.Any
	error_value ?LspError
}

fn new_outcome() Outcome { return Outcome{} }

fn (mut o Outcome) fail(e IError) {
	converted := error_record(e)
	if converted.kind == .cancelled || o.error_value == none { o.error_value = converted }
}

fn (o &Outcome) finish(empty json2.Any) !json2.Any {
	if v := o.value { return j_clone(&v) }
	if e := o.error_value { return e.clone() }
	return empty
}

pub struct MaybeRange {
pub:
	value ?Range
}

pub struct MaybeReferences {
pub:
	value ?References
}

pub struct MaybeLocation {
pub:
	value ?Location
}

pub struct MaybeItems {
pub:
	value ?[]json2.Any
}
