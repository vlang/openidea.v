module pluginapi

import time

pub enum CapabilityKind {
	net
	net_http
	net_ask
	net_setting
	process
	other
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
	net_permission
}

pub enum ClipboardAnswerKind {
	content
	refused
	failed
}

pub enum CommandAnswerKind {
	value
	not_found
	failed
}

pub enum CommitRequestKind {
	selection
	set_message
}

pub enum CommitAnswerKind {
	no_repository
	selection
	done
	stale
}

pub enum NotificationLevel {
	info
	warning
	error
}

pub enum OutputMode {
	pipes
	pty
}

pub enum OperationKind {
	run
	terminal
}

pub enum SettingKind {
	string
	boolean
	number
	object
	array
	any
}

pub enum EventKind {
	notification
	prompt_requested
	prompt_closed
	commit_requested
	clipboard_requested
	execute_command
	commands_changed
	subscriptions_changed
	output_changed
	reveal_output
	status_item_changed
	window_status_item_changed
	context_changed
	task_started
	task_progress
	task_ended
	view_changed
	view_message
	open_terminal
	open_location
	open_log_tab
	copy_to_clipboard
	open_url
	open_project
	reveal_view
	open_settings
	editor_open
	editor_ranges
	open_diff
	content_tab_reply
	window_request_run
	window_request_terminal
	window_request_content
	decorations_changed
	console_rules_changed
	database_changed
	diagnostics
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
	project_closed
	watched_files_changed
	scheduled
}

pub struct Scope {
pub mut:
	window  string
	present bool
}

pub struct Pair {
pub mut:
	key   string
	value string
}

pub struct Capability {
pub mut:
	kind CapabilityKind
	http bool
	host string
	key  string
}

pub struct Manifest {
pub mut:
	id           string
	api_minor    int
	capabilities []Capability
}

pub struct Package {
pub mut:
	manifest Manifest
	dir      string
}

pub struct Position {
pub mut:
	line      u32
	character u32
}

pub struct Range {
pub mut:
	start Position
	end   Position
}

pub struct TextEdit {
pub mut:
	range Range
	text  string
}

// The native document adapter retains the editor's foreground/background edit distinction.
pub struct Document {
pub mut:
	version         u64
	text            string
	dirty           bool
	read_only       bool
	undo            []string
	local_changes   u64
	last_background bool
}

pub struct Location {
pub mut:
	path  string
	range Range
}

pub struct Diagnostic {
pub mut:
	range    Range
	message  string
	severity string
	source   ?string
}

pub struct OpenEditor {
pub mut:
	path     string
	language string
	dirty    bool
	active   bool
}

pub struct TextQuery {
pub mut:
	pattern        string
	regex          bool
	case_sensitive bool
	whole_word     bool
	include        []string
	exclude        []string
}

pub struct TextMatch {
pub mut:
	location Location
	line     string
}

pub struct TextSearch {
pub mut:
	matches   []TextMatch
	limit_hit bool
}

pub struct FileProblems {
pub mut:
	path        string
	source      string
	diagnostics []Diagnostic
}

pub struct SymbolInfo {
pub mut:
	name      string
	kind      string
	container ?string
	location  Location
}

pub struct DependencyNode {
pub mut:
	id       string
	name     string
	children []string
}

pub struct BuildGraph {
pub mut:
	nodes []DependencyNode
}

pub struct NotificationAction {
pub mut:
	label    string
	command  string
	argument ?string
}

pub struct StatusMenuEntry {
pub mut:
	kind        MenuKind
	label       string
	description ?string
	command     string
	argument    ?string
}

pub struct StatusItem {
pub mut:
	text    string
	tooltip ?string
	command ?string
	menu    []StatusMenuEntry
}

pub struct ConsoleRule {
pub mut:
	pattern     string
	ignore_case bool
	foreground  ?string
	background  ?string
	styles      []string
	whole_line  bool
	enabled     bool
}

pub struct PickItem {
pub mut:
	key         string
	label       string
	description ?string
}

pub struct FileFilter {
pub mut:
	name       string
	extensions []string
}

pub struct Prompt {
pub mut:
	kind         PromptKind
	title        string
	message      string
	items        []PickItem
	multiple     bool
	value        ?string
	multiline    bool
	initial      ?string
	save         bool
	name         ?string
	filters      []FileFilter
	host         string
	session_only bool
}

pub struct PromptAnswer {
pub mut:
	keys ?[]string
}

pub struct ClipboardAnswer {
pub mut:
	kind    ClipboardAnswerKind
	text    ?string
	png     ?string
	message string
}

pub struct ClipboardContent {
pub mut:
	text  ?string
	image ?[]u8
}

pub struct CommandAnswer {
pub mut:
	kind    CommandAnswerKind
	value   ?string
	message string
}

pub struct CommitRequest {
pub mut:
	kind     CommitRequestKind
	revision u64
	message  string
}

pub struct CommitOptions {
pub mut:
	paths             []string
	amend             bool
	include_untracked bool
}

pub struct CommitSelectionRepo {
pub mut:
	root    string
	options CommitOptions
}

pub struct CommitSelection {
pub mut:
	revision     u64
	message      string
	amend        bool
	repositories []CommitSelectionRepo
}

pub struct CommitAnswer {
pub mut:
	kind      CommitAnswerKind
	selection CommitSelection
}

pub struct CommitChange {
pub mut:
	repository string
	path       string
	old_path   ?string
	status     string
	diff       ?string
	truncated  bool
}

pub struct CommitDraft {
pub mut:
	revision u64
	message  string
	amend    bool
	changes  []CommitChange
}

pub struct Invocation {
pub mut:
	scope Scope
	chain []string
}

pub struct ContentAction {
pub mut:
	id      string
	label   string
	icon    ?string
	primary bool
	save    bool
}

pub struct ContentTab {
pub mut:
	key       string
	title     string
	file_name ?string
	language  ?string
	content   string
	read_only bool
	actions   []ContentAction
}

pub struct FileDiff {
pub mut:
	left        ?string
	right       ?string
	left_label  ?string
	right_label ?string
	title       ?string
}

pub struct ContentReply {
pub mut:
	content   ?string
	saved     ?bool
	read_only ?bool
	status    ?string
	error     ?string
	diff      ?FileDiff
}

pub struct DecorationColors {
pub mut:
	foreground ?string
	background ?string
}

pub struct Decoration {
pub mut:
	range          Range
	style          string
	hover          ?string
	after          ?string
	markdown_hover ?string
	colors         ?DecorationColors
}

pub struct FileDecoration {
pub mut:
	badge   ?string
	style   string
	tooltip ?string
	note    ?string
	icon    ?string
}

pub struct DecorationSet {
pub mut:
	root   string
	path   string
	set_id string
	tree   bool
	items  []Decoration
	file   ?FileDecoration
}

pub struct FileIcon {
pub mut:
	path string
	icon string
}

pub struct ServiceLogToggle {
pub mut:
	id    string
	label string
	args  []string
}

pub struct ServiceLog {
pub mut:
	program string
	args    []string
	toggles []ServiceLogToggle
}

pub struct ProcessCommand {
pub mut:
	approval_root ?string
	program       string
	args          []string
	env           []Pair
}

pub struct ProcessOptions {
pub mut:
	max_output_bytes ?u32
	buffer_bytes     ?u32
}

pub struct ProcessOutput {
pub mut:
	status ?int
	stdout string
	stderr string
}

pub struct ProcessChunk {
pub mut:
	stdout string
	stderr string
	status ?int
}

pub struct OutputLine {
pub mut:
	stderr bool
	text   string
}

pub struct HttpRequest {
pub mut:
	method  string
	url     string
	headers []Pair
	body    ?[]u8
	timeout time.Duration
	grants  []Capability
}

pub struct HttpResponse {
pub mut:
	status  u16
	headers []Pair
	body    []u8
}

pub struct HttpStreamHead {
pub mut:
	id      u64
	status  u16
	headers []Pair
}

pub struct HttpRead {
pub mut:
	bytes []u8
	eof   bool
}

pub struct WebSocketRequest {
pub mut:
	url         string
	headers     []Pair
	subprotocol ?string
}

pub struct WebSocketBatch {
pub mut:
	messages [][]u8
	closed   bool
	error    ?string
}

pub struct LoopbackStart {
pub mut:
	id  u64
	url string
}

pub struct NetSettingHost {
pub mut:
	capability Capability
	approved   ?string
	pending    ?string
}

pub struct Grant {
pub mut:
	subject       string
	confirmed     bool
	capabilities  []Capability
	net_hosts     []string
	setting_hosts map[string]string
}

pub struct ProgramPin {
pub mut:
	path string
	hash string
}

pub struct RunStartOptions {
pub mut:
	debug       bool
	output_mode ?OutputMode
}

pub struct RunConfig {
pub mut:
	id               string
	command          string
	args             []string
	cwd              ?string
	detected         bool
	debug_adapter    ?string
	target           ?string
	emulate_terminal bool
	test             bool
	stdin_file       ?string
	params           map[string]string
}

pub struct PluginTerminal {
pub mut:
	key     string
	title   string
	command ProcessCommand
	cwd     ?string
}

pub struct RunTargetSpec {
pub mut:
	id      string
	label   string
	command ProcessCommand
}

pub struct Operation {
pub mut:
	id              string
	plugin          string
	client          string
	root            string
	kind            OperationKind
	key             string
	configuration   string
	program         string
	terminal_handle ?u64
}

pub struct DatabaseSource {
pub mut:
	id     string
	name   string
	driver string
	url    string
}

pub struct PluginContextKey {
pub mut:
	plugin string
	key    string
	value  string
}

pub struct StatusSnapshot {
pub mut:
	plugin string
	id     string
	item   StatusItem
	window bool
}

pub struct SettingSchema {
pub mut:
	key           string
	kind          SettingKind
	default_value string
}

pub struct UiContribution {
pub mut:
	plugin   string
	point    string
	key      string
	settings []SettingSchema
	pages    []string
	data     string
}

pub struct ExtensionContribution {
pub mut:
	plugin string
	data   string
}

pub struct OpenSettings {
pub mut:
	permissions bool
	page        ?string
}

pub struct Repository {
pub mut:
	root              string
	execution_allowed bool
	git_executable    ?string
}

pub struct BranchInfo {
pub mut:
	head        ?string
	head_commit ?string
	upstream    ?string
	ahead       u32
	behind      u32
	operation   ?string
}

pub struct RepositoryStatus {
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

pub struct RepositoryInfo {
pub mut:
	root          string
	relative_path string
	branch        ?string
	commit        ?string
	upstream      ?string
	ahead         u32
	remotes       []Pair
}

pub struct RepoCommit {
pub mut:
	id           string
	short_id     string
	author       string
	author_email string
	time_ms      f64
	summary      string
	message      string
	parents      []string
}

pub struct CommitInfo {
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

pub struct RepoBlame {
pub mut:
	commit  string
	author  string
	time_ms f64
	summary string
}

pub struct BlameLine {
pub mut:
	line    u32
	commit  string
	author  string
	date    i64
	summary string
}

pub struct LoadedText {
pub mut:
	text      string
	binary    bool
	too_large bool
	encoding  string
	has_bom   bool
}

pub struct SearchSummary {
pub mut:
	files     []string
	cancelled bool
	limit_hit bool
}

pub struct MatchBytes {
pub mut:
	start int
	end   int
}

pub struct Project {
pub mut:
	root             string
	members          []string
	trusted          bool
	git_enabled      bool
	git_executable   ?string
	documents        map[string]Document
	indexed          bool
	indexed_files    []string
	symbols          []SymbolInfo
	repositories     []Repository
	settings         map[string]string
	run_configs      []RunConfig
	user_run_configs []RunConfig
	search_excludes  []string
	build            BuildGraph
	encodings        map[string]string
}

pub struct Window {
pub mut:
	id         string
	root       string
	editors    []string
	active     ?string
	focused_at i64
}

pub struct TextEditsContainer {
pub mut:
	edits []TextEdit
}

pub struct Event {
pub mut:
	kind        EventKind
	scope       Scope
	plugin      string
	id          string
	key         string
	title       string
	message     string
	text        ?string
	path        string
	url         string
	line        u32
	column      u32
	number      u64
	done        u32
	total       ?u32
	flag        bool
	level       NotificationLevel
	actions     []NotificationAction
	status      ?StatusItem
	prompt      Prompt
	commit      CommitRequest
	ranges      []Range
	decorations []DecorationSet
	rules       []ConsoleRule
	tab         ContentTab
	reply       ContentReply
	diff        FileDiff
	log         ServiceLog
	command     ProcessCommand
	config      RunConfig
	chain       []string
}

pub fn (v &Scope) clone() Scope {
	return Scope{
		window:  v.window.clone()
		present: v.present
	}
}

pub fn (v &Pair) clone() Pair {
	return Pair{
		key:   v.key.clone()
		value: v.value.clone()
	}
}

pub fn (v &Capability) clone() Capability {
	return Capability{
		kind: v.kind
		http: v.http
		host: v.host.clone()
		key:  v.key.clone()
	}
}

pub fn (v &Manifest) clone() Manifest {
	return Manifest{
		id:           v.id.clone()
		api_minor:    v.api_minor
		capabilities: clone_array_capability(&v.capabilities)
	}
}

pub fn (v &Package) clone() Package {
	return Package{
		manifest: v.manifest.clone()
		dir:      v.dir.clone()
	}
}

pub fn (v &Position) clone() Position {
	return Position{
		line:      v.line
		character: v.character
	}
}

pub fn (v &Range) clone() Range {
	return Range{
		start: v.start.clone()
		end:   v.end.clone()
	}
}

pub fn (v &TextEdit) clone() TextEdit {
	return TextEdit{
		range: v.range.clone()
		text:  v.text.clone()
	}
}

pub fn (v &Document) clone() Document {
	return Document{ version: v.version, text: v.text.clone(), dirty: v.dirty, read_only: v.read_only, undo: v.undo.clone(), local_changes: v.local_changes, last_background: v.last_background }
}

pub fn (v &Location) clone() Location {
	return Location{
		path:  v.path.clone()
		range: v.range.clone()
	}
}

pub fn (v &Diagnostic) clone() Diagnostic {
	return Diagnostic{
		range:    v.range.clone()
		message:  v.message.clone()
		severity: v.severity.clone()
		source:   if cv := v.source { cv.clone() } else { none }
	}
}

pub fn (v &OpenEditor) clone() OpenEditor {
	return OpenEditor{
		path:     v.path.clone()
		language: v.language.clone()
		dirty:    v.dirty
		active:   v.active
	}
}

pub fn (v &TextQuery) clone() TextQuery {
	return TextQuery{
		pattern:        v.pattern.clone()
		regex:          v.regex
		case_sensitive: v.case_sensitive
		whole_word:     v.whole_word
		include:        clone_array_string(&v.include)
		exclude:        clone_array_string(&v.exclude)
	}
}

pub fn (v &TextMatch) clone() TextMatch {
	return TextMatch{
		location: v.location.clone()
		line:     v.line.clone()
	}
}

pub fn (v &TextSearch) clone() TextSearch {
	return TextSearch{
		matches:   clone_array_textmatch(&v.matches)
		limit_hit: v.limit_hit
	}
}

pub fn (v &FileProblems) clone() FileProblems {
	return FileProblems{
		path:        v.path.clone()
		source:      v.source.clone()
		diagnostics: clone_array_diagnostic(&v.diagnostics)
	}
}

pub fn (v &SymbolInfo) clone() SymbolInfo {
	return SymbolInfo{
		name:      v.name.clone()
		kind:      v.kind.clone()
		container: if cv := v.container { cv.clone() } else { none }
		location:  v.location.clone()
	}
}

pub fn (v &DependencyNode) clone() DependencyNode {
	return DependencyNode{
		id:       v.id.clone()
		name:     v.name.clone()
		children: clone_array_string(&v.children)
	}
}

pub fn (v &BuildGraph) clone() BuildGraph {
	return BuildGraph{
		nodes: clone_array_dependencynode(&v.nodes)
	}
}

pub fn (v &NotificationAction) clone() NotificationAction {
	return NotificationAction{
		label:    v.label.clone()
		command:  v.command.clone()
		argument: if cv := v.argument { cv.clone() } else { none }
	}
}

pub fn (v &StatusMenuEntry) clone() StatusMenuEntry {
	return StatusMenuEntry{
		kind:        v.kind
		label:       v.label.clone()
		description: if cv := v.description { cv.clone() } else { none }
		command:     v.command.clone()
		argument:    if cv := v.argument { cv.clone() } else { none }
	}
}

pub fn (v &StatusItem) clone() StatusItem {
	return StatusItem{
		text:    v.text.clone()
		tooltip: if cv := v.tooltip { cv.clone() } else { none }
		command: if cv := v.command { cv.clone() } else { none }
		menu:    clone_array_statusmenuentry(&v.menu)
	}
}

pub fn (v &ConsoleRule) clone() ConsoleRule {
	return ConsoleRule{
		pattern:     v.pattern.clone()
		ignore_case: v.ignore_case
		foreground:  if cv := v.foreground { cv.clone() } else { none }
		background:  if cv := v.background { cv.clone() } else { none }
		styles:      clone_array_string(&v.styles)
		whole_line:  v.whole_line
		enabled:     v.enabled
	}
}

pub fn (v &PickItem) clone() PickItem {
	return PickItem{
		key:         v.key.clone()
		label:       v.label.clone()
		description: if cv := v.description { cv.clone() } else { none }
	}
}

pub fn (v &FileFilter) clone() FileFilter {
	return FileFilter{
		name:       v.name.clone()
		extensions: clone_array_string(&v.extensions)
	}
}

pub fn (v &Prompt) clone() Prompt {
	return Prompt{
		kind:         v.kind
		title:        v.title.clone()
		message:      v.message.clone()
		items:        clone_array_pickitem(&v.items)
		multiple:     v.multiple
		value:        if cv := v.value { cv.clone() } else { none }
		multiline:    v.multiline
		initial:      if cv := v.initial { cv.clone() } else { none }
		save:         v.save
		name:         if cv := v.name { cv.clone() } else { none }
		filters:      clone_array_filefilter(&v.filters)
		host:         v.host.clone()
		session_only: v.session_only
	}
}

pub fn (v &PromptAnswer) clone() PromptAnswer {
	return PromptAnswer{
		keys: if cv := v.keys { clone_array_string(&cv) } else { none }
	}
}

pub fn (v &ClipboardAnswer) clone() ClipboardAnswer {
	return ClipboardAnswer{
		kind:    v.kind
		text:    if cv := v.text { cv.clone() } else { none }
		png:     if cv := v.png { cv.clone() } else { none }
		message: v.message.clone()
	}
}

pub fn (v &ClipboardContent) clone() ClipboardContent {
	return ClipboardContent{
		text:  if cv := v.text { cv.clone() } else { none }
		image: if cv := v.image { clone_array_u8(&cv) } else { none }
	}
}

pub fn (v &CommandAnswer) clone() CommandAnswer {
	return CommandAnswer{
		kind:    v.kind
		value:   if cv := v.value { cv.clone() } else { none }
		message: v.message.clone()
	}
}

pub fn (v &CommitRequest) clone() CommitRequest {
	return CommitRequest{
		kind:     v.kind
		revision: v.revision
		message:  v.message.clone()
	}
}

pub fn (v &CommitOptions) clone() CommitOptions {
	return CommitOptions{
		paths:             clone_array_string(&v.paths)
		amend:             v.amend
		include_untracked: v.include_untracked
	}
}

pub fn (v &CommitSelectionRepo) clone() CommitSelectionRepo {
	return CommitSelectionRepo{
		root:    v.root.clone()
		options: v.options.clone()
	}
}

pub fn (v &CommitSelection) clone() CommitSelection {
	return CommitSelection{
		revision:     v.revision
		message:      v.message.clone()
		amend:        v.amend
		repositories: clone_array_commitselectionrepo(&v.repositories)
	}
}

pub fn (v &CommitAnswer) clone() CommitAnswer {
	return CommitAnswer{
		kind:      v.kind
		selection: v.selection.clone()
	}
}

pub fn (v &CommitChange) clone() CommitChange {
	return CommitChange{
		repository: v.repository.clone()
		path:       v.path.clone()
		old_path:   if cv := v.old_path { cv.clone() } else { none }
		status:     v.status.clone()
		diff:       if cv := v.diff { cv.clone() } else { none }
		truncated:  v.truncated
	}
}

pub fn (v &CommitDraft) clone() CommitDraft {
	return CommitDraft{
		revision: v.revision
		message:  v.message.clone()
		amend:    v.amend
		changes:  clone_array_commitchange(&v.changes)
	}
}

pub fn (v &Invocation) clone() Invocation {
	return Invocation{
		scope: v.scope.clone()
		chain: clone_array_string(&v.chain)
	}
}

pub fn (v &ContentAction) clone() ContentAction {
	return ContentAction{
		id:      v.id.clone()
		label:   v.label.clone()
		icon:    if cv := v.icon { cv.clone() } else { none }
		primary: v.primary
		save:    v.save
	}
}

pub fn (v &ContentTab) clone() ContentTab {
	return ContentTab{
		key:       v.key.clone()
		title:     v.title.clone()
		file_name: if cv := v.file_name { cv.clone() } else { none }
		language:  if cv := v.language { cv.clone() } else { none }
		content:   v.content.clone()
		read_only: v.read_only
		actions:   clone_array_contentaction(&v.actions)
	}
}

pub fn (v &FileDiff) clone() FileDiff {
	return FileDiff{
		left:        if cv := v.left { cv.clone() } else { none }
		right:       if cv := v.right { cv.clone() } else { none }
		left_label:  if cv := v.left_label { cv.clone() } else { none }
		right_label: if cv := v.right_label { cv.clone() } else { none }
		title:       if cv := v.title { cv.clone() } else { none }
	}
}

pub fn (v &ContentReply) clone() ContentReply {
	return ContentReply{
		content:   if cv := v.content { cv.clone() } else { none }
		saved:     if cv := v.saved { cv } else { none }
		read_only: if cv := v.read_only { cv } else { none }
		status:    if cv := v.status { cv.clone() } else { none }
		error:     if cv := v.error { cv.clone() } else { none }
		diff:      if cv := v.diff { cv.clone() } else { none }
	}
}

pub fn (v &DecorationColors) clone() DecorationColors {
	return DecorationColors{
		foreground: if cv := v.foreground { cv.clone() } else { none }
		background: if cv := v.background { cv.clone() } else { none }
	}
}

pub fn (v &Decoration) clone() Decoration {
	return Decoration{
		range:          v.range.clone()
		style:          v.style.clone()
		hover:          if cv := v.hover { cv.clone() } else { none }
		after:          if cv := v.after { cv.clone() } else { none }
		markdown_hover: if cv := v.markdown_hover { cv.clone() } else { none }
		colors:         if cv := v.colors { cv.clone() } else { none }
	}
}

pub fn (v &FileDecoration) clone() FileDecoration {
	return FileDecoration{
		badge:   if cv := v.badge { cv.clone() } else { none }
		style:   v.style.clone()
		tooltip: if cv := v.tooltip { cv.clone() } else { none }
		note:    if cv := v.note { cv.clone() } else { none }
		icon:    if cv := v.icon { cv.clone() } else { none }
	}
}

pub fn (v &DecorationSet) clone() DecorationSet {
	return DecorationSet{
		root:   v.root.clone()
		path:   v.path.clone()
		set_id: v.set_id.clone()
		tree:   v.tree
		items:  clone_array_decoration(&v.items)
		file:   if cv := v.file { cv.clone() } else { none }
	}
}

pub fn (v &FileIcon) clone() FileIcon {
	return FileIcon{
		path: v.path.clone()
		icon: v.icon.clone()
	}
}

pub fn (v &ServiceLogToggle) clone() ServiceLogToggle {
	return ServiceLogToggle{
		id:    v.id.clone()
		label: v.label.clone()
		args:  clone_array_string(&v.args)
	}
}

pub fn (v &ServiceLog) clone() ServiceLog {
	return ServiceLog{
		program: v.program.clone()
		args:    clone_array_string(&v.args)
		toggles: clone_array_servicelogtoggle(&v.toggles)
	}
}

pub fn (v &ProcessCommand) clone() ProcessCommand {
	return ProcessCommand{
		approval_root: if cv := v.approval_root { cv.clone() } else { none }
		program:       v.program.clone()
		args:          clone_array_string(&v.args)
		env:           clone_array_pair(&v.env)
	}
}

pub fn (v &ProcessOptions) clone() ProcessOptions {
	return ProcessOptions{
		max_output_bytes: if cv := v.max_output_bytes { cv } else { none }
		buffer_bytes:     if cv := v.buffer_bytes { cv } else { none }
	}
}

pub fn (v &ProcessOutput) clone() ProcessOutput {
	return ProcessOutput{
		status: if cv := v.status { cv } else { none }
		stdout: v.stdout.clone()
		stderr: v.stderr.clone()
	}
}

pub fn (v &ProcessChunk) clone() ProcessChunk {
	return ProcessChunk{
		stdout: v.stdout.clone()
		stderr: v.stderr.clone()
		status: if cv := v.status { cv } else { none }
	}
}

pub fn (v &OutputLine) clone() OutputLine {
	return OutputLine{
		stderr: v.stderr
		text:   v.text.clone()
	}
}

pub fn (v &HttpRequest) clone() HttpRequest {
	return HttpRequest{
		method:  v.method.clone()
		url:     v.url.clone()
		headers: clone_array_pair(&v.headers)
		body:    if cv := v.body { clone_array_u8(&cv) } else { none }
		timeout: v.timeout
		grants:  clone_array_capability(&v.grants)
	}
}

pub fn (v &HttpResponse) clone() HttpResponse {
	return HttpResponse{
		status:  v.status
		headers: clone_array_pair(&v.headers)
		body:    clone_array_u8(&v.body)
	}
}

pub fn (v &HttpStreamHead) clone() HttpStreamHead {
	return HttpStreamHead{
		id:      v.id
		status:  v.status
		headers: clone_array_pair(&v.headers)
	}
}

pub fn (v &HttpRead) clone() HttpRead {
	return HttpRead{
		bytes: clone_array_u8(&v.bytes)
		eof:   v.eof
	}
}

pub fn (v &WebSocketRequest) clone() WebSocketRequest {
	return WebSocketRequest{
		url:         v.url.clone()
		headers:     clone_array_pair(&v.headers)
		subprotocol: if cv := v.subprotocol { cv.clone() } else { none }
	}
}

pub fn (v &WebSocketBatch) clone() WebSocketBatch {
	return WebSocketBatch{
		messages: clone_array_array_u8(&v.messages)
		closed:   v.closed
		error:    if cv := v.error { cv.clone() } else { none }
	}
}

pub fn (v &LoopbackStart) clone() LoopbackStart {
	return LoopbackStart{
		id:  v.id
		url: v.url.clone()
	}
}

pub fn (v &NetSettingHost) clone() NetSettingHost {
	return NetSettingHost{
		capability: v.capability.clone()
		approved:   if cv := v.approved { cv.clone() } else { none }
		pending:    if cv := v.pending { cv.clone() } else { none }
	}
}

pub fn (v &Grant) clone() Grant {
	return Grant{
		subject:       v.subject.clone()
		confirmed:     v.confirmed
		capabilities:  clone_array_capability(&v.capabilities)
		net_hosts:     clone_array_string(&v.net_hosts)
		setting_hosts: clone_map_string(&v.setting_hosts)
	}
}

pub fn (v &ProgramPin) clone() ProgramPin {
	return ProgramPin{
		path: v.path.clone()
		hash: v.hash.clone()
	}
}

pub fn (v &RunStartOptions) clone() RunStartOptions {
	return RunStartOptions{
		debug:       v.debug
		output_mode: if cv := v.output_mode { cv } else { none }
	}
}

pub fn (v &RunConfig) clone() RunConfig {
	return RunConfig{
		id:               v.id.clone()
		command:          v.command.clone()
		args:             clone_array_string(&v.args)
		cwd:              if cv := v.cwd { cv.clone() } else { none }
		detected:         v.detected
		debug_adapter:    if cv := v.debug_adapter { cv.clone() } else { none }
		target:           if cv := v.target { cv.clone() } else { none }
		emulate_terminal: v.emulate_terminal
		test:             v.test
		stdin_file:       if cv := v.stdin_file { cv.clone() } else { none }
		params:           clone_map_string(&v.params)
	}
}

pub fn (v &PluginTerminal) clone() PluginTerminal {
	return PluginTerminal{
		key:     v.key.clone()
		title:   v.title.clone()
		command: v.command.clone()
		cwd:     if cv := v.cwd { cv.clone() } else { none }
	}
}

pub fn (v &RunTargetSpec) clone() RunTargetSpec {
	return RunTargetSpec{
		id:      v.id.clone()
		label:   v.label.clone()
		command: v.command.clone()
	}
}

pub fn (v &Operation) clone() Operation {
	return Operation{
		id:              v.id.clone()
		plugin:          v.plugin.clone()
		client:          v.client.clone()
		root:            v.root.clone()
		kind:            v.kind
		key:             v.key.clone()
		configuration:   v.configuration.clone()
		program:         v.program.clone()
		terminal_handle: if cv := v.terminal_handle { cv } else { none }
	}
}

pub fn (v &DatabaseSource) clone() DatabaseSource {
	return DatabaseSource{
		id:     v.id.clone()
		name:   v.name.clone()
		driver: v.driver.clone()
		url:    v.url.clone()
	}
}

pub fn (v &PluginContextKey) clone() PluginContextKey {
	return PluginContextKey{
		plugin: v.plugin.clone()
		key:    v.key.clone()
		value:  v.value.clone()
	}
}

pub fn (v &StatusSnapshot) clone() StatusSnapshot {
	return StatusSnapshot{
		plugin: v.plugin.clone()
		id:     v.id.clone()
		item:   v.item.clone()
		window: v.window
	}
}

pub fn (v &SettingSchema) clone() SettingSchema {
	return SettingSchema{
		key:           v.key.clone()
		kind:          v.kind
		default_value: v.default_value.clone()
	}
}

pub fn (v &UiContribution) clone() UiContribution {
	return UiContribution{
		plugin:   v.plugin.clone()
		point:    v.point.clone()
		key:      v.key.clone()
		settings: clone_array_settingschema(&v.settings)
		pages:    clone_array_string(&v.pages)
		data:     v.data.clone()
	}
}

pub fn (v &ExtensionContribution) clone() ExtensionContribution {
	return ExtensionContribution{
		plugin: v.plugin.clone()
		data:   v.data.clone()
	}
}

pub fn (v &OpenSettings) clone() OpenSettings {
	return OpenSettings{
		permissions: v.permissions
		page:        if cv := v.page { cv.clone() } else { none }
	}
}

pub fn (v &Repository) clone() Repository {
	return Repository{
		root:              v.root.clone()
		execution_allowed: v.execution_allowed
		git_executable:    if cv := v.git_executable { cv.clone() } else { none }
	}
}

pub fn (v &BranchInfo) clone() BranchInfo {
	return BranchInfo{
		head:        if cv := v.head { cv.clone() } else { none }
		head_commit: if cv := v.head_commit { cv.clone() } else { none }
		upstream:    if cv := v.upstream { cv.clone() } else { none }
		ahead:       v.ahead
		behind:      v.behind
		operation:   if cv := v.operation { cv.clone() } else { none }
	}
}

pub fn (v &RepositoryStatus) clone() RepositoryStatus {
	return RepositoryStatus{
		root:          v.root.clone()
		branch:        if cv := v.branch { cv.clone() } else { none }
		commit:        if cv := v.commit { cv.clone() } else { none }
		upstream:      if cv := v.upstream { cv.clone() } else { none }
		ahead:         v.ahead
		behind:        v.behind
		operation:     if cv := v.operation { cv.clone() } else { none }
		changed_files: v.changed_files
	}
}

pub fn (v &RepositoryInfo) clone() RepositoryInfo {
	return RepositoryInfo{
		root:          v.root.clone()
		relative_path: v.relative_path.clone()
		branch:        if cv := v.branch { cv.clone() } else { none }
		commit:        if cv := v.commit { cv.clone() } else { none }
		upstream:      if cv := v.upstream { cv.clone() } else { none }
		ahead:         v.ahead
		remotes:       clone_array_pair(&v.remotes)
	}
}

pub fn (v &RepoCommit) clone() RepoCommit {
	return RepoCommit{
		id:           v.id.clone()
		short_id:     v.short_id.clone()
		author:       v.author.clone()
		author_email: v.author_email.clone()
		time_ms:      v.time_ms
		summary:      v.summary.clone()
		message:      v.message.clone()
		parents:      clone_array_string(&v.parents)
	}
}

pub fn (v &CommitInfo) clone() CommitInfo {
	return CommitInfo{
		id:           v.id.clone()
		short_id:     v.short_id.clone()
		author:       v.author.clone()
		author_email: v.author_email.clone()
		date:         v.date
		subject:      v.subject.clone()
		body:         v.body.clone()
		parents:      clone_array_string(&v.parents)
	}
}

pub fn (v &RepoBlame) clone() RepoBlame {
	return RepoBlame{
		commit:  v.commit.clone()
		author:  v.author.clone()
		time_ms: v.time_ms
		summary: v.summary.clone()
	}
}

pub fn (v &BlameLine) clone() BlameLine {
	return BlameLine{
		line:    v.line
		commit:  v.commit.clone()
		author:  v.author.clone()
		date:    v.date
		summary: v.summary.clone()
	}
}

pub fn (v &LoadedText) clone() LoadedText {
	return LoadedText{
		text:      v.text.clone()
		binary:    v.binary
		too_large: v.too_large
		encoding:  v.encoding.clone()
		has_bom:   v.has_bom
	}
}

pub fn (v &SearchSummary) clone() SearchSummary {
	return SearchSummary{
		files:     clone_array_string(&v.files)
		cancelled: v.cancelled
		limit_hit: v.limit_hit
	}
}

pub fn (v &MatchBytes) clone() MatchBytes {
	return MatchBytes{
		start: v.start
		end:   v.end
	}
}

pub fn (v &Project) clone() Project {
	return Project{
		root:             v.root.clone()
		members:          clone_array_string(&v.members)
		trusted:          v.trusted
		git_enabled:      v.git_enabled
		git_executable:   if cv := v.git_executable { cv.clone() } else { none }
		documents:        clone_map_document(&v.documents)
		indexed:          v.indexed
		indexed_files:    clone_array_string(&v.indexed_files)
		symbols:          clone_array_symbolinfo(&v.symbols)
		repositories:     clone_array_repository(&v.repositories)
		settings:         clone_map_string(&v.settings)
		run_configs:      clone_array_runconfig(&v.run_configs)
		user_run_configs: clone_array_runconfig(&v.user_run_configs)
		search_excludes:  clone_array_string(&v.search_excludes)
		build:            v.build.clone()
		encodings:        clone_map_string(&v.encodings)
	}
}

pub fn (v &Window) clone() Window {
	return Window{
		id:         v.id.clone()
		root:       v.root.clone()
		editors:    clone_array_string(&v.editors)
		active:     if cv := v.active { cv.clone() } else { none }
		focused_at: v.focused_at
	}
}

pub fn (v &TextEditsContainer) clone() TextEditsContainer {
	return TextEditsContainer{
		edits: clone_array_textedit(&v.edits)
	}
}

pub fn (v &Event) clone() Event {
	return Event{
		kind:        v.kind
		scope:       v.scope.clone()
		plugin:      v.plugin.clone()
		id:          v.id.clone()
		key:         v.key.clone()
		title:       v.title.clone()
		message:     v.message.clone()
		text:        if cv := v.text { cv.clone() } else { none }
		path:        v.path.clone()
		url:         v.url.clone()
		line:        v.line
		column:      v.column
		number:      v.number
		done:        v.done
		total:       if cv := v.total { cv } else { none }
		flag:        v.flag
		level:       v.level
		actions:     clone_array_notificationaction(&v.actions)
		status:      if cv := v.status { cv.clone() } else { none }
		prompt:      v.prompt.clone()
		commit:      v.commit.clone()
		ranges:      clone_array_range(&v.ranges)
		decorations: clone_array_decorationset(&v.decorations)
		rules:       clone_array_consolerule(&v.rules)
		tab:         v.tab.clone()
		reply:       v.reply.clone()
		diff:        v.diff.clone()
		log:         v.log.clone()
		command:     v.command.clone()
		config:      v.config.clone()
		chain:       clone_array_string(&v.chain)
	}
}

fn clone_array_capability(v &[]Capability) []Capability {
	mut out := []Capability{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_string(v &[]string) []string {
	mut out := []string{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_textmatch(v &[]TextMatch) []TextMatch {
	mut out := []TextMatch{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_diagnostic(v &[]Diagnostic) []Diagnostic {
	mut out := []Diagnostic{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_dependencynode(v &[]DependencyNode) []DependencyNode {
	mut out := []DependencyNode{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_statusmenuentry(v &[]StatusMenuEntry) []StatusMenuEntry {
	mut out := []StatusMenuEntry{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_pickitem(v &[]PickItem) []PickItem {
	mut out := []PickItem{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_filefilter(v &[]FileFilter) []FileFilter {
	mut out := []FileFilter{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_u8(v &[]u8) []u8 {
	mut out := []u8{cap: v.len}
	for value in *v {
		out << value
	}
	return out
}

fn clone_array_commitselectionrepo(v &[]CommitSelectionRepo) []CommitSelectionRepo {
	mut out := []CommitSelectionRepo{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_commitchange(v &[]CommitChange) []CommitChange {
	mut out := []CommitChange{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_contentaction(v &[]ContentAction) []ContentAction {
	mut out := []ContentAction{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_decoration(v &[]Decoration) []Decoration {
	mut out := []Decoration{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_servicelogtoggle(v &[]ServiceLogToggle) []ServiceLogToggle {
	mut out := []ServiceLogToggle{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_pair(v &[]Pair) []Pair {
	mut out := []Pair{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_array_u8(v &[][]u8) [][]u8 {
	mut out := [][]u8{cap: v.len}
	for value in *v {
		out << clone_array_u8(&value)
	}
	return out
}

fn clone_map_string(v &map[string]string) map[string]string {
	mut out := map[string]string{}
	for key, value in *v {
		out[key.clone()] = value.clone()
	}
	return out
}

fn clone_array_settingschema(v &[]SettingSchema) []SettingSchema {
	mut out := []SettingSchema{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_map_document(v &map[string]Document) map[string]Document {
	mut out := map[string]Document{}
	for key, value in *v {
		out[key.clone()] = value.clone()
	}
	return out
}

fn clone_array_symbolinfo(v &[]SymbolInfo) []SymbolInfo {
	mut out := []SymbolInfo{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_repository(v &[]Repository) []Repository {
	mut out := []Repository{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_runconfig(v &[]RunConfig) []RunConfig {
	mut out := []RunConfig{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_textedit(v &[]TextEdit) []TextEdit {
	mut out := []TextEdit{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_notificationaction(v &[]NotificationAction) []NotificationAction {
	mut out := []NotificationAction{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_range(v &[]Range) []Range {
	mut out := []Range{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_decorationset(v &[]DecorationSet) []DecorationSet {
	mut out := []DecorationSet{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

fn clone_array_consolerule(v &[]ConsoleRule) []ConsoleRule {
	mut out := []ConsoleRule{cap: v.len}
	for value in *v {
		out << value.clone()
	}
	return out
}

pub struct MaybeString {
pub:
	value ?string
}

pub struct MaybeInt {
pub:
	value ?int
}

pub struct MaybeBool {
pub:
	value ?bool
}

pub struct MaybeProcessCommand {
pub:
	value ?ProcessCommand
}
