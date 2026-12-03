module sdkhost

// Field-complete imported SDK contracts. See imported_contracts.json.

pub enum LogLevel {
	trace
	debug
	info
	warn
	error
}

pub enum NotificationLevel {
	info
	warning
	error
}

pub enum EventKind {
	document_changed
	websocket_ready
	file_closed
	settings_changed
	input_mode_changed
	run_exited
	terminal_exited
	content_tab_action
	extensions_changed
	file_opened
	file_saved
	files_changed
	editor_focused
	caret_moved
	action_performed
	vcs_changed
	problems_changed
	scheduled
	project_closed
	watched_files_changed
}

pub enum ActionSource {
	keyboard
	menu
	toolbar
	context_menu
	search
	other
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

pub struct SymbolInfo implements IClone {
pub mut:
	name      string
	kind      string
	container ?string
	location  Location
}

pub struct Document implements IClone {
pub mut:
	version u64
	text    string
}

pub struct StatusItem implements IClone {
pub mut:
	text    string
	tooltip ?string
	command ?string
}

pub struct ClipboardContent implements IClone {
pub mut:
	text  ?string
	image ?[]u8
}

pub struct FileFilter implements IClone {
pub mut:
	name       string
	extensions []string
}

pub struct FileDialog implements IClone {
pub mut:
	save    bool
	name    ?string
	filters []FileFilter
}

pub struct PickItem implements IClone {
pub mut:
	key         string
	label       string
	description ?string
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

pub struct Contribution implements IClone {
pub mut:
	plugin string
	data   string
}

pub struct DocumentTextChange implements IClone {
pub mut:
	from   u32
	to     u32
	insert string
}

pub struct DocumentChanged implements IClone {
pub mut:
	path         string
	project      ?string
	base_version u64
	version      u64
	changes      []DocumentTextChange
}

pub struct WebSocketReady implements IClone {
pub mut:
	plugin_id  string
	connection u64
}

pub struct ActionPerformed implements IClone {
pub mut:
	action   string
	title    string
	source   ActionSource
	shortcut ?string
}

pub struct FilesChanged implements IClone {
pub mut:
	project    ?string
	generation ?u64
	created    []string
	modified   []string
	removed    []string
}

pub struct SubscriptionOptions implements IClone {
pub mut:
	globs       []string
	debounce_ms ?u32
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

pub struct FileStat implements IClone {
pub mut:
	kind     FileKind = .other
	size     u64
	modified ?u64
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

pub struct Location implements IClone {
pub mut:
	path  string
	range Range
}

pub struct Diagnostic implements IClone {
pub mut:
	range       Range
	severity    Severity
	message     string
	code        ?string
	source      ?string
	unnecessary bool
	deprecated  bool
	related     []RelatedInformation
}

pub struct RelatedInformation implements IClone {
pub mut:
	location Location
	message  string
}

pub struct HttpRequest implements IClone {
pub mut:
	method     string
	url        string
	headers    []Pair
	body       ?[]u8
	timeout_ms ?u32
}

pub struct HttpResponse implements IClone {
pub mut:
	status  u16
	headers []Pair
	body    []u8
}

pub struct ProcessOutput implements IClone {
pub mut:
	status ?int
	stdout string
	stderr string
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

pub struct FileProblems implements IClone {
pub mut:
	path        string
	source      string
	diagnostics []Diagnostic
}

pub struct Decoration implements IClone {
pub mut:
	range Range
	style string
	hover ?string
	after ?string
}

pub struct MarkdownDecoration implements IClone {
pub mut:
	range          Range
	style          string
	hover          ?string
	after          ?string
	markdown_hover ?string
}

pub struct DecorationColors implements IClone {
pub mut:
	foreground ?string
	background ?string
}

pub struct StyledDecoration implements IClone {
pub mut:
	range          Range
	style          string
	hover          ?string
	after          ?string
	markdown_hover ?string
	colors         ?DecorationColors
}

pub struct FileDecoration implements IClone {
pub mut:
	badge   ?string
	style   string
	tooltip ?string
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

pub struct PluginDataSource implements IClone {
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

pub struct ContentTabReply implements IClone {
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

pub struct PluginRunTarget implements IClone {
pub mut:
	id             string
	name           string
	program        string
	args           []string
	workdir_args   []string
	container_root ?string
	commands       []CommandArgs
}

pub struct PluginCommandOverride implements IClone {
pub mut:
	name         string
	args         []string
	workdir_args ?[]string
}

pub struct PluginRunTargetWithOverrides implements IClone {
pub mut:
	id             string
	name           string
	program        string
	args           []string
	workdir_args   []string
	container_root ?string
	commands       []PluginCommandOverride
}

pub struct LogToggle implements IClone {
pub mut:
	id    string
	label string
	args  []string
}

pub struct ProcessLog implements IClone {
pub mut:
	program string
	args    []string
	toggles []LogToggle
}

pub struct BodyChunk implements IClone {
pub mut:
	bytes []u8
	done  bool
}

pub struct WebSocketRequest implements IClone {
pub mut:
	url         string
	headers     []Pair
	subprotocol string
}

pub struct WebSocketBatch implements IClone {
pub mut:
	messages [][]u8
	closed   bool
}

pub struct Command implements IClone {
pub mut:
	program string
	args    []string
	env     []Pair
}

pub struct Chunk implements IClone {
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

pub struct DirEntry implements IClone {
pub mut:
	name string
	kind FileKind
}

pub struct Pair implements IClone {
pub mut:
	key   string
	value string
}

pub struct CommandArgs implements IClone {
pub mut:
	name string
	args []string
}

pub struct StatusMenuAction implements IClone {
pub mut:
	label       string
	description ?string
	command     string
	argument    ?string
}

pub struct StatusMenuSeparator {}

pub struct StatusMenuHeader implements IClone {
pub mut:
	label string
}

pub type StatusMenuEntry = StatusMenuAction | StatusMenuSeparator | StatusMenuHeader

pub type ContextValue = bool | f64 | string
