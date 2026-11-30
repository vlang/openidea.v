// Native translation of crates/ide-plugin/src/runtime.rs at 37e2e250.
// Domain records below replace generated component ABI records; no Rust runtime is used.
module pluginruntime

import time

pub const api_version = '1.19'
pub const engine_version = '1.19.0'
pub const epoch_tick = 10 * time.millisecond
pub const max_text = 1 << 20
pub const max_clipboard_bytes = 16 << 20
pub const max_title = 256
pub const stderr_capacity = 256 << 10
pub const cancelled = 'was cancelled'
pub const plugin_package_prefix = 'openidea:plugin/'
pub const max_syntax_items = 200000
pub const max_batch = 1000
pub const max_provider_items = 10000
pub const max_semantic_tokens = 1 << 16
pub const max_token_modifiers = 8
pub const max_hover_bytes = 64 * 1024
pub const max_table_rows = 2000
pub const max_view_items = 20000
pub const max_cell = 64 << 10
pub const max_html = 4 << 20
pub const max_additional_edits = 100
pub const max_file_operations = 1000
pub const max_commit_problems = 50
pub const max_service_tabs = 8
pub const max_log_toggles = 8
pub const max_log_args = 256
pub const max_log_arg = 4096
pub const max_run_anything_items = 100
pub const max_run_config_completions = 200

pub struct Limits {
pub:
	fuel         u64           = 5000000000
	timeout      time.Duration = 5 * time.second
	background   time.Duration = 60 * time.second
	memory_bytes u64           = 256 << 20
}

pub enum SettingsTargetKind {
	page
	permissions
}

pub struct SettingsTarget implements IClone {
pub:
	kind SettingsTargetKind
	page ?string
}

pub struct Optional[T] implements IClone {
pub:
	present bool
	value   T
}

pub enum GuestErrorKind {
	denied
	stale
	not_found
	invalid
	cancelled
	failed
}

pub struct GuestError implements IClone {
pub:
	kind   GuestErrorKind
	detail string
}

pub fn (e &GuestError) is_failure() bool { return e.kind == .failed }

pub fn (e &GuestError) str() string {
	return match e.kind {
		.denied { 'permission ${e.detail} was not granted' }
		.stale { 'the document changed meanwhile' }
		.not_found { 'not found: ${e.detail}' }
		.invalid { 'invalid: ${e.detail}' }
		.cancelled { 'cancelled' }
		.failed { e.detail.clone() }
	}
}

pub fn (e &GuestError) msg() string { return e.str() }

pub fn (e &GuestError) code() int { return int(e.kind) + 1 }

pub enum IdeErrorKind {
	permission_denied
	out_of_sync
	not_found
	invalid_input
	cancelled
	internal
}

pub struct IdeError implements IClone {
pub:
	kind    IdeErrorKind
	message string
}

pub fn guest_error_to_ide(e &GuestError) IdeError {
	kind := match e.kind {
		.denied { IdeErrorKind.permission_denied }
		.stale { .out_of_sync }
		.not_found { .not_found }
		.invalid { .invalid_input }
		.cancelled { .cancelled }
		.failed { .internal }
	}
	return IdeError{ kind: kind, message: e.str() }
}

pub enum CallErrorKind {
	guest
	trap
}

pub struct CallError implements IClone {
pub:
	kind   CallErrorKind
	guest  GuestError
	detail string
}

pub fn missing_export(name string) CallError {
	return CallError{ kind: .guest, guest: GuestError{ kind: .failed, detail: 'the plugin does not export ${name}' } }
}

pub fn (e &CallError) str() string {
	return if e.kind == .guest { e.guest.str() } else { e.detail.clone() }
}

pub fn (e &CallError) msg() string { return e.str() }

pub fn (e &CallError) code() int { return if e.kind == .trap { 100 } else { e.guest.code() } }

fn invalid(message string) CallError {
	return CallError{ kind: .guest, guest: GuestError{ kind: .invalid, detail: message } }
}

pub enum TrapKind {
	other
	out_of_fuel
	interrupt
	unreachable
	wasm
}

pub struct EngineTrap implements IClone {
pub:
	kind   TrapKind
	detail string
}

pub fn (e &EngineTrap) msg() string { return e.detail.clone() }

pub fn (e &EngineTrap) code() int { return 200 + int(e.kind) }

pub enum RunTargetOperation {
	run
	test
}

pub enum DebuggerKind {
	launch
	attach_child
	other
}

pub enum OutputMode {
	pipes
	pty
}

pub enum TestEventKind {
	suite_started
	test_started
	passed
	failed
	skipped
	output
	other
}

pub enum FileOperationKind {
	create
	rename
	delete
}

pub enum SearchTargetKind {
	location
	command
}

pub enum ServicePaneKind {
	message
	text
	log
}

pub enum FieldValueKind {
	text
	multiline
	checkbox
	choice
	other
	label
	readonly_text
}

pub enum ViewBodyKind {
	message
	tree
	list
	form
	table
	html
	other
}

pub enum ViewEventKind {
	button
	activate
	select
	expand
	collapse
	field
	cell
	insert_row
	delete_rows
	message
	table_select
	table_activate
	sort
	closed
	other
}

pub enum WorkbenchEventKind {
	document_changed
	websocket_ready
	run_exited
	terminal_exited
	content_tab_action
	file_closed
	settings_changed
	extensions_changed
	input_mode_changed
	caret_moved
	file_opened
	file_saved
	files_changed
	watched_files_changed
	editor_focused
	vcs_changed
	problems_changed
	project_closed
	scheduled
	action_performed
	other
}

pub enum ParameterLabelKind {
	text
	offsets
}

pub struct Position implements IClone {
pub mut:
	line u32
	col  u32
}

pub struct WitPosition implements IClone {
pub mut:
	line      u32
	character u32
}

pub struct Range implements IClone {
pub mut:
	start Position
	end   Position
}

pub struct WitRange implements IClone {
pub mut:
	start WitPosition
	end   WitPosition
}

pub struct Location implements IClone {
pub mut:
	path  string
	range Range
}

pub struct ProviderDocument implements IClone {
pub mut:
	path     string
	language string
	version  u64
	text     string
}

pub struct Invocation implements IClone {
pub mut:
	client          ?string
	workspace_root  ?string
	editor          ?EditorContext
	selected_paths  []string
	global_settings bool
	command_chain   []string
}

pub struct TextEdit implements IClone {
pub mut:
	range    Range
	new_text string
}

pub struct FileEdit implements IClone {
pub mut:
	path  string
	edits []TextEdit
}

pub struct Extension implements IClone {
pub mut:
	kind string
	data string
}

pub struct RunAnythingItem implements IClone {
pub mut:
	label  string
	detail ?string
	line   ?string
}

pub struct RunConfigCompletion implements IClone {
pub mut:
	label         string
	detail        ?string
	insert        ?string
	replace_start u32
	replace_end   u32
}

pub struct RunTargetLaunch implements IClone {
pub mut:
	operation RunTargetOperation
	program   string
	cwd       string
}

pub struct RunConfiguration implements IClone {
pub mut:
	id          string
	name        string
	program     string
	args        []string
	cwd         ?string
	test        bool
	framework   ?string
	env         []Pair
	debugger    ?Debugger
	output_mode OutputMode
}

pub struct Pair implements IClone {
pub mut:
	key   string
	value string
}

pub struct Debugger implements IClone {
pub mut:
	kind             DebuggerKind
	language         string
	debugger_kind    string
	command_contains ?string
}

pub struct TestEvent implements IClone {
pub mut:
	kind        TestEventKind
	id          string
	parent      ?string
	name        string
	location    ?Location
	duration_ms ?u32
	message     string
	expected    ?string
	actual      ?string
	reason      ?string
	text        string
	extension   Extension
}

pub struct SyntaxToken implements IClone {
pub mut:
	start u32
	end   u32
	kind  string
}

pub struct SyntaxSymbol implements IClone {
pub mut:
	name       string
	detail     ?string
	kind       string
	start      u32
	end        u32
	name_start u32
	name_end   u32
	parent     ?u32
}

pub struct SyntaxFold implements IClone {
pub mut:
	start_line u32
	end_line   u32
	kind       string
}

pub struct IndexSymbol implements IClone {
pub mut:
	name      string
	kind      string
	container ?string
	range     Range
}

pub struct Anchor implements IClone {
pub mut:
	key   string
	range Range
}

pub struct Alias implements IClone {
pub mut:
	prefix string
	target string
}

pub struct Edges implements IClone {
pub mut:
	definitions []Anchor
	references  []Anchor
	aliases     []Alias
	markers     []Anchor
}

pub struct CompletionItem implements IClone {
pub mut:
	label            string
	detail           ?string
	kind             ?string
	insert_text      string
	snippet          bool
	replace          ?Range
	sort_text        ?string
	filter_text      ?string
	documentation    ?string
	additional_edits []TextEdit
}

pub struct CompletionList implements IClone {
pub mut:
	items      []CompletionItem
	incomplete bool
}

pub struct InlineSuggestion implements IClone {
pub mut:
	insert_text string
	replace     ?Range
}

pub struct FileOperation implements IClone {
pub mut:
	kind      FileOperationKind
	path      string
	new_path  string
	text      string
	overwrite bool
}

pub struct CodeAction implements IClone {
pub mut:
	title       string
	kind        ?string
	preferred   bool
	edits       []FileEdit
	operations  []FileOperation
	open        ?string
	data        ?string
	file_action bool
}

pub struct LineMarker implements IClone {
pub mut:
	line    u32
	icon    ?string
	tooltip string
	target  ?Location
}

pub struct SemanticToken implements IClone {
pub mut:
	range     Range
	kind      string
	modifiers []string
}

pub struct Diagnostic implements IClone {
pub mut:
	range    Range
	severity string
	message  string
	code     ?string
	source   ?string
}

pub struct PluginHover implements IClone {
pub mut:
	markdown string
	range    ?Range
}

pub struct PluginInlayHint implements IClone {
pub mut:
	position      Position
	label         string
	kind          string
	tooltip       ?string
	padding_left  bool
	padding_right bool
}

pub struct Context implements IClone {
pub mut:
	plugin_id      string
	plugin_version string
	api_version    string
	capabilities   []string
}

pub struct Viewport implements IClone {
pub mut:
	first_row u32
	rows      u32
}

pub struct SearchItem implements IClone {
pub mut:
	id          string
	title       string
	description ?string
	target      SearchTarget
}

pub struct SearchTarget implements IClone {
pub mut:
	kind     SearchTargetKind
	location Location
	command  string
	arg      ?string
}

pub struct SearchPage implements IClone {
pub mut:
	has_more bool
	items    []SearchItem
}

pub struct Endpoint implements IClone {
pub mut:
	method    string
	path      string
	framework string
	handler   string
	location  Location
}

pub struct CommitProblem implements IClone {
pub mut:
	message  string
	location ?Location
	path     ?string
	range    ?Range
}

pub struct ServiceTab implements IClone {
pub mut:
	id    string
	label string
	body  ServicePane
}

pub struct ServicePane implements IClone {
pub mut:
	kind ServicePaneKind
	text string
	log  ServiceLog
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

pub struct TableSort implements IClone {
pub mut:
	column     u32
	descending bool
}

pub struct ViewTable implements IClone {
pub mut:
	columns    []string
	total_rows u32
	first_row  u32
	rows       [][]string
	editable   bool
	sortable   bool
	sort       ?TableSort
}

pub struct JsonTable implements IClone {
pub mut:
	columns    []string
	total_rows u32 @[json: totalRows]
	first_row  u32 @[json: firstRow]
	rows       [][]string
	editable   bool
	sort       ?TableSort
}

pub struct ViewTreeItem implements IClone {
pub mut:
	key        string
	parent     ?string
	label      string
	icon       ?string
	detail     ?string
	expandable bool
	expanded   bool
}

pub struct ViewListItem implements IClone {
pub mut:
	key    string
	label  string
	icon   ?string
	detail ?string
}

pub struct FieldValue implements IClone {
pub mut:
	kind      FieldValueKind
	text      string
	checked   bool
	options   []string
	selected  string
	multiline bool
	extension Extension
}

pub struct ViewField implements IClone {
pub mut:
	key   string
	label string
	value FieldValue
}

pub struct ReadonlyText implements IClone {
pub mut:
	text      string
	multiline bool
}

pub struct ViewButton implements IClone {
pub mut:
	id      string
	label   string
	icon    ?string
	enabled bool
}

pub struct ViewBody implements IClone {
pub mut:
	kind      ViewBodyKind
	text      string
	tree      []ViewTreeItem
	list      []ViewListItem
	fields    []ViewField
	table     ViewTable
	extension Extension
}

pub struct View implements IClone {
pub mut:
	toolbar []ViewButton
	body    ViewBody
	status  ?string
}

pub struct ViewEvent implements IClone {
pub mut:
	kind       ViewEventKind
	id         string
	key        string
	value      string
	row        u32
	column     u32
	before     u32
	rows       []u32
	text       string
	descending bool
	extension  Extension
}

pub struct WorkbenchEvent implements IClone {
pub mut:
	kind               WorkbenchEventKind
	path               string
	data               string
	keys               []string
	mode               string
	line               u32
	col                u32
	settled            bool
	action             string
	title              string
	source             string
	shortcut           ?string
	extension          Extension
	document_changed   DocumentChanged
	websocket_ready    WebsocketReady
	run_exited         RunExited
	terminal_exited    TerminalExited
	content_tab_action ContentTabAction
	files_changed      FilesChanged
	input_mode         InputMode
	focused_path       ?string
	action_source      ActionSource
}

pub struct ParameterLabel implements IClone {
pub mut:
	kind  ParameterLabelKind
	text  string
	start u32
	end   u32
}

pub struct Parameter implements IClone {
pub mut:
	label         ParameterLabel
	documentation ?string
}

pub struct Signature implements IClone {
pub mut:
	label         string
	documentation ?string
	parameters    []Parameter
}

pub struct SignatureHelp implements IClone {
pub mut:
	signatures       []Signature
	active_signature ?u32
	active_parameter ?u32
}

pub struct Highlight implements IClone {
pub mut:
	range Range
	kind  string
}

pub struct DocumentLink implements IClone {
pub mut:
	range  Range
	target string
}

pub struct CodeLens implements IClone {
pub mut:
	range    Range
	title    string
	command  string
	argument ?string
}

pub struct FoldRange implements IClone {
pub mut:
	start_line u32
	end_line   u32
	kind       string
}

pub struct ColorInfo implements IClone {
pub mut:
	range Range
	red   f64
	green f64
	blue  f64
	alpha f64
}

pub struct DocumentSymbol implements IClone {
pub mut:
	name            string
	detail          string
	kind            string
	range           Range
	selection_range Range
	parent          ?u32
}

pub struct GutterAction implements IClone {
pub mut:
	line     u32
	icon     ?string
	tooltip  string
	command  string
	argument ?string
}

pub struct HoverAction implements IClone {
pub mut:
	line       u32
	start_line u32
	end_line   u32
	icon       ?string
	label      string
	tooltip    ?string
	command    string
	argument   ?string
}

pub struct Injection implements IClone {
pub mut:
	range    Range
	language string
}

pub struct FormatOptions implements IClone {
pub mut:
	tab_size      u32
	insert_spaces bool
}

pub struct Exports implements IClone {
pub mut:
	plugin                   bool = true
	run_target_validation    bool
	run_anything             bool
	run_config_completion    bool
	language_features        bool
	injections               bool
	syntax                   bool
	providers                bool
	indexer                  bool
	file_actions             bool
	views                    bool
	semantic                 bool
	details                  bool
	diagnostics              bool
	hover                    bool
	commit_checks            bool
	inlay                    bool
	endpoints                bool
	search                   bool
	hover_actions            bool
	completion_list          bool
	run_configurations       bool
	launch_configurations    bool
	execution_configurations bool
	test_results             bool
	mcp                      bool
}

fn min(a int, b int) int { return if a < b { a } else { b } }

fn max(a int, b int) int { return if a > b { a } else { b } }

pub struct EditorContext implements IClone {
pub:
	path       string
	language   string
	selections []Range
}

pub enum ActionSource {
	keyboard
	menu
	toolbar
	context_menu
	search
	other
}

pub struct FilesChanged implements IClone {
pub:
	project    ?string
	generation ?u64
	created    []string
	modified   []string
	removed    []string
}

pub struct InputMode implements IClone {
pub:
	path string
	mode string
	sub  ?string
}

pub struct DocumentTextChange implements IClone {
pub:
	from   u32
	to     u32
	insert string
}

pub struct DocumentChanged implements IClone {
pub:
	path         string
	project      ?string
	base_version u64
	version      u64
	changes      []DocumentTextChange
}

pub struct WebsocketReady implements IClone {
pub:
	plugin_id  string
	connection u64
}

pub struct RunExited implements IClone {
pub:
	id     string
	config string
	status ?int
	killed bool
}

pub struct TerminalExited implements IClone {
pub:
	id     string
	key    string
	status ?int
	closed bool
}

pub struct ContentTabAction implements IClone {
pub:
	request_id string
	key        string
	action     string
	content    string
}
