module withost

import time

pub struct EditorContext implements IClone {
pub mut:
	path       string
	language   string
	selections []Range
}

pub struct Invocation implements IClone {
pub mut:
	command_chain   []string
	client          ?string
	workspace_root  ?string
	global_settings bool
	editor          ?EditorContext
	selected_paths  []string
}

pub struct StatusItem implements IClone {
pub mut:
	text    string
	tooltip ?string
	command ?string
	menu    []StatusMenuEntry
}

pub struct ConsoleRule implements IClone {
pub mut:
	pattern     string
	ignore_case bool
	foreground  ?string
	background  ?string
	styles      []string
	whole_line  bool
	enabled     bool
}

pub struct PickItem implements IClone {
pub mut:
	key         string
	label       string
	description ?string
}

pub struct FileFilter implements IClone {
pub mut:
	name       string
	extensions []string
}

pub struct RepositoryStatus implements IClone {
pub mut:
	root          string
	branch        ?string
	commit        ?string
	upstream      ?string
	ahead         u32
	behind        u32
	operation     ?string
	changed_files u32
}

pub struct RepositoryInfo implements IClone {
pub mut:
	root          string
	relative_path string
	branch        ?string
	commit        ?string
	upstream      ?string
	ahead         u32
	remotes       []Pair
}

pub struct CommitChange implements IClone {
pub mut:
	repository string
	path       string
	old_path   ?string
	status     string
	diff       ?string
	truncated  bool
}

pub struct CommitDraft implements IClone {
pub mut:
	revision u64
	message  string
	amend    bool
	changes  []CommitChange
}

pub struct HttpRequest implements IClone {
pub mut:
	method  string
	url     string
	headers []Pair
	body    ?[]u8
	timeout time.Duration
	grants  []Capability
}

pub struct HttpResponse implements IClone {
pub mut:
	status  u16
	headers []Pair
	body    []u8
}

pub struct HttpStreamHead implements IClone {
pub mut:
	id      u64
	status  u16
	headers []Pair
}

pub struct ProcessOutput implements IClone {
pub mut:
	status ?int
	stdout string
	stderr string
}

pub struct ProcessCommand implements IClone {
pub mut:
	approval_root ?string
	program       string
	args          []string
	env           []Pair
}

pub struct ProcessChunk implements IClone {
pub mut:
	stdout string
	stderr string
	status ?int
}

pub struct ProcessOptions implements IClone {
pub mut:
	max_output_bytes ?u32
	buffer_bytes     ?u32
}

pub struct Location implements IClone {
pub mut:
	path  string
	range Range
}

pub struct SymbolInfo implements IClone {
pub mut:
	name      string
	kind      string
	container ?string
	location  Location
}

pub struct ServiceLog implements IClone {
pub mut:
	program string
	args    []string
	toggles []ServiceLogToggle
}

pub struct ServiceLogToggle implements IClone {
pub mut:
	id    string
	label string
	args  []string
}

pub struct ClipboardContent implements IClone {
pub mut:
	text  ?string
	image ?[]u8
}

pub struct NotificationAction implements IClone {
pub mut:
	label    string
	command  string
	argument ?string
}

pub struct OpenEditor implements IClone {
pub mut:
	path     string
	language string
	dirty    bool
	active   bool
}

pub struct TextQuery implements IClone {
pub mut:
	pattern        string
	regex          bool
	case_sensitive bool
	whole_word     bool
	include        []string
	exclude        []string
}

pub struct TextMatch implements IClone {
pub mut:
	location Location
	line     string
}

pub struct TextSearch implements IClone {
pub mut:
	matches   []TextMatch
	limit_hit bool
}

pub struct Decoration implements IClone {
pub mut:
	range          Range
	style          string
	hover          ?string
	after          ?string
	markdown_hover ?string
	colors         ?DecorationColors
}

pub struct DecorationColors implements IClone {
pub mut:
	foreground ?string
	background ?string
}

pub struct FileDecoration implements IClone {
pub mut:
	badge   ?string
	style   string
	tooltip ?string
	note    ?string
	icon    ?string
}

pub struct CommitInfo implements IClone {
pub mut:
	id           string
	short_id     string
	author       string
	author_email string
	date         i64
	subject      string
	body         string
	parents      []string
}

pub struct BlameLine implements IClone {
pub mut:
	line    u32
	commit  string
	author  string
	date    i64
	summary string
}

pub struct DependencyNode implements IClone {
pub mut:
	group             string
	artifact          string
	version           string
	scope             string
	status            DependencyStatus
	requested_version ?string
	parent            ?u32
}

pub struct DataSource implements IClone {
pub mut:
	id       string
	name     string
	driver   string
	host     ?string
	port     ?u16
	database ?string
	user     ?string
	url      ?string
	options  []Pair
}

pub struct ContentAction implements IClone {
pub mut:
	id      string
	label   string
	icon    ?string
	primary bool
	save    bool
}

pub struct ContentTab implements IClone {
pub mut:
	key       string
	title     string
	file_name ?string
	language  ?string
	content   string
	read_only bool
	actions   []ContentAction
}

pub struct ContentDiff implements IClone {
pub mut:
	left        string
	right       string
	left_label  ?string
	right_label ?string
	title       ?string
}

pub struct FileDiff implements IClone {
pub mut:
	left        ?string
	right       ?string
	left_label  ?string
	right_label ?string
	title       ?string
}

pub struct ContentReply implements IClone {
pub mut:
	content   ?string
	saved     ?bool
	read_only ?bool
	status    ?string
	error     ?string
	diff      ?ContentDiff
}

pub struct RunStartOptions implements IClone {
pub mut:
	debug       bool
	output_mode ?OutputMode
}

pub struct RunTarget implements IClone {
pub mut:
	id             string
	name           string
	program        string
	args           []string
	workdir_args   []string
	container_root ?string
	commands       []CommandOverride
}

pub struct CommandOverride implements IClone {
pub mut:
	name         string
	args         []string
	workdir_args ?[]string
}

pub struct Pair implements IClone {
pub mut:
	key   string
	value string
}

pub struct Position implements IClone {
pub mut:
	line      u32
	character u32
}

pub struct Range implements IClone {
pub mut:
	start Position
	end   Position
}

pub struct TextEdit implements IClone {
pub mut:
	range Range
	text  string
}

pub struct Document implements IClone {
pub mut:
	version u64
	text    string
}

pub struct StatusMenuEntry implements IClone {
pub mut:
	kind        MenuKind
	label       string
	description ?string
	command     string
	argument    ?string
}

pub struct Prompt implements IClone {
pub mut:
	kind      PromptKind
	title     string
	message   string
	items     []PickItem
	multiple  bool
	value     ?string
	multiline bool
	initial   ?string
	save      bool
	name      ?string
	filters   []FileFilter
}

pub struct FileDialog implements IClone {
pub mut:
	save    bool
	name    ?string
	filters []FileFilter
}

pub struct FileStat implements IClone {
pub mut:
	kind     FileKind
	size     u64
	modified ?u64
}

pub struct DirEntry implements IClone {
pub mut:
	name string
	kind FileKind
}

pub struct Capability implements IClone {
pub mut:
	kind  CapabilityKind
	value string
}

pub struct Request implements IClone {
pub mut:
	method     string
	url        string
	headers    []Pair
	body       ?[]u8
	timeout_ms ?u32
}

pub struct WebSocketRequest implements IClone {
pub mut:
	url         string
	headers     []Pair
	subprotocol ?string
}

pub struct WebSocketBatch implements IClone {
pub mut:
	messages [][]u8
	closed   bool
}

pub struct BodyChunk implements IClone {
pub mut:
	bytes []u8
	done  bool
}

pub struct LoopbackStart implements IClone {
pub mut:
	id  u64
	uri string
}

pub struct Diagnostic implements IClone {
pub mut:
	range    Range
	severity Severity
	message  string
	code     ?string
	source   ?string
	tags     []string
	related  []Location
}

pub struct CoreDiagnostic implements IClone {
pub mut:
	range       Range
	severity    Severity
	message     string
	code        ?string
	source      ?string
	unnecessary bool
	deprecated  bool
	server      ?string
}

pub struct FileProblems implements IClone {
pub mut:
	path        string
	source      string
	diagnostics []CoreDiagnostic
}

pub struct WitFileProblems implements IClone {
pub mut:
	path        string
	source      string
	diagnostics []Diagnostic
}

pub struct FileIcon implements IClone {
pub mut:
	path string
	icon string
}

pub struct Contribution implements IClone {
pub mut:
	plugin string
	data   string
}

pub struct SubscriptionOptions implements IClone {
pub mut:
	globs       []string
	debounce_ms ?u32
}

pub struct SettingsTarget implements IClone {
pub mut:
	permissions bool
	page        ?string
}

pub struct Refusal implements IClone {
pub mut:
	denied  bool
	message string
}

pub struct NativeFileType implements IClone {
pub mut:
	file      bool
	directory bool
	symlink   bool
}

pub struct ProjectRes implements IClone {
pub mut:
	root       string
	generation u64
}

pub struct EditorRes implements IClone {
pub mut:
	ctx EditorContext
}

pub struct InvocationRes implements IClone {
}

pub struct TaskRes implements IClone {
pub mut:
	id u64
}

pub struct Limits implements IClone {
pub mut:
	fuel       u64           = 5_000_000_000
	timeout    time.Duration = 5 * time.second
	background time.Duration = 60 * time.second
}

pub struct MaybeString implements IClone {
pub mut:
	value ?string
}

pub struct MaybeStrings implements IClone {
pub mut:
	value ?[]string
}

pub struct MaybeBool implements IClone {
pub mut:
	value ?bool
}

pub struct MaybeProject implements IClone {
pub mut:
	value ?ProjectRes
}

pub struct MaybeEditor implements IClone {
pub mut:
	value ?EditorContext
}

pub struct MaybeDocument implements IClone {
pub mut:
	value ?Document
}

pub struct MaybeHandle implements IClone {
pub mut:
	value ?Handle
}

pub struct MaybeRepositoryStatus implements IClone {
pub mut:
	value ?RepositoryStatus
}

pub struct MaybeRepositoryInfo implements IClone {
pub mut:
	value ?RepositoryInfo
}

pub struct MaybeCommitDraft implements IClone {
pub mut:
	value ?CommitDraft
}

pub enum NotificationLevel {
	info
	warning
	error
}

pub enum LogLevel {
	trace
	debug
	info
	warn
	error
}

pub enum MenuKind {
	action
	separator
	header
}

pub enum PromptKind {
	quick_pick
	input
	confirm
	pick_directory
	pick_file
}

pub enum FileKind {
	file
	directory
	symlink
	other
}

pub enum Severity {
	error
	warning
	info
	hint
}

pub enum DependencyStatus {
	resolved
	omitted_for_conflict
	omitted_for_duplicate
	version_managed
}

pub enum OutputMode {
	pipes
	pty
}

pub enum CapabilityKind {
	project_read
	project_write
	editor_read
	editor_write
	vcs_read
	vcs_write
	build_read
	storage
	clipboard
	clipboard_read
	secrets
	events
	input_events
	process
	fs_read
	fs_write
	net
	net_http
	net_ask
	lsp
	ipc
	ide_commands
	database_sources
	agents
}

pub enum ContextKind {
	flag
	number
	text
}

pub enum ResourceKind {
	project
	editor
	invocation
	task
	child
	connection
	websocket
	response_stream
	loopback
}

pub enum ResolveKind {
	read_root
	writable_root
	background_root
	inside_root
	new_root
	granted
	writable_granted
}

pub struct ContextValue implements IClone {
pub mut:
	kind   ContextKind
	flag   bool
	number f64
	text   string
}
