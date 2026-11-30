module pluginruntime

// Owned domain and ABI records. Wit-prefixed records carry component values;
// the other records carry native values. No browser renderer is part of this module.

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
	other
	tree
	list
	form
	table
	html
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
}

pub enum WitEventKind {
	other
	file_opened
	file_saved
	editor_focused
	vcs_changed
	scheduled
	action_performed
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

pub enum ParameterLabelKind {
	text
	offsets
}

pub struct Pos implements IClone {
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
	start Pos
	end   Pos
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

pub struct WitLocation implements IClone {
pub mut:
	path  string
	range WitRange
}

pub struct TextEdit implements IClone {
pub mut:
	range    Range
	new_text string
}

pub struct WitTextEdit implements IClone {
pub mut:
	range WitRange
	text  string
}

pub struct ProviderDocument implements IClone {
pub mut:
	path     string
	language string
	version  u64
	text     string
}

pub struct WitDocument implements IClone {
pub mut:
	path     string
	language string
	version  u64
	text     string
}

pub struct Extension implements IClone {
pub mut:
	kind string
	data string
}

pub struct Context implements IClone {
pub mut:
	plugin_id      string
	plugin_version string
	api_version    string
	capabilities   []string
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
	insert        string
	replace_start u32
	replace_end   u32
}

pub struct WitRunConfigCompletion implements IClone {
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

pub struct Debugger implements IClone {
pub mut:
	kind             DebuggerKind
	language         string
	command_contains string
	attach_kind      string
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
	env         map[string]string
	debugger    ?Debugger
	output_mode OutputMode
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

pub struct WitIndexSymbol implements IClone {
pub mut:
	name      string
	kind      string
	container ?string
	range     WitRange
}

pub struct WitIndexDocument implements IClone {
pub mut:
	path    string
	text    string
	symbols []WitIndexSymbol
}

pub struct Anchor implements IClone {
pub mut:
	key   string
	range Range
}

pub struct WitAnchor implements IClone {
pub mut:
	key   string
	range WitRange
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

pub struct WitEdges implements IClone {
pub mut:
	definitions []WitAnchor
	references  []WitAnchor
	aliases     []Alias
	markers     []WitAnchor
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

pub struct WitCompletionItem implements IClone {
pub mut:
	label            string
	detail           ?string
	kind             ?string
	insert_text      string
	snippet          bool
	replace          ?WitRange
	sort_text        ?string
	filter_text      ?string
	documentation    ?string
	additional_edits []WitTextEdit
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

pub struct WitInlineSuggestion implements IClone {
pub mut:
	insert_text string
	replace     ?WitRange
}

pub struct FileEdit implements IClone {
pub mut:
	path  string
	edits []TextEdit
}

pub struct WitFileEdit implements IClone {
pub mut:
	path  string
	edits []WitTextEdit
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

pub struct WitCodeAction implements IClone {
pub mut:
	title      string
	kind       ?string
	preferred  bool
	edits      []WitFileEdit
	operations []FileOperation
	open       ?string
	data       ?string
}

pub struct LineMarker implements IClone {
pub mut:
	line    u32
	icon    ?string
	tooltip string
	target  ?Location
}

pub struct WitLineMarker implements IClone {
pub mut:
	line    u32
	icon    ?string
	tooltip string
	target  ?WitLocation
}

pub struct SemanticToken implements IClone {
pub mut:
	range     Range
	kind      string
	modifiers []string
}

pub struct WitSemanticToken implements IClone {
pub mut:
	range     WitRange
	kind      string
	modifiers []string
}

pub struct PluginHover implements IClone {
pub mut:
	markdown string
	range    ?Range
}

pub struct WitHover implements IClone {
pub mut:
	markdown string
	range    ?WitRange
}

pub struct PluginInlayHint implements IClone {
pub mut:
	position      Pos
	label         string
	kind          string
	tooltip       ?string
	padding_left  bool
	padding_right bool
}

pub struct WitInlayHint implements IClone {
pub mut:
	position      WitPosition
	label         string
	kind          string
	tooltip       ?string
	padding_left  bool
	padding_right bool
}

pub struct Viewport implements IClone {
pub mut:
	first_row u32
	rows      u32
}

pub struct SearchTarget implements IClone {
pub mut:
	kind     SearchTargetKind
	location Location
	command  string
	argument ?string
}

pub struct WitSearchTarget implements IClone {
pub mut:
	kind     SearchTargetKind
	location WitLocation
	command  string
	argument ?string
}

pub struct SearchItem implements IClone {
pub mut:
	id          string
	title       string
	description ?string
	target      SearchTarget
}

pub struct WitSearchItem implements IClone {
pub mut:
	id          string
	title       string
	description ?string
	target      WitSearchTarget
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

pub struct WitEndpoint implements IClone {
pub mut:
	method    string
	path      string
	framework string
	handler   string
	location  WitLocation
}

pub struct CommitProblem implements IClone {
pub mut:
	message string
	path    ?string
	range   ?Range
}

pub struct WitCommitProblem implements IClone {
pub mut:
	message  string
	location ?WitLocation
}

pub struct ServiceLogToggle implements IClone {
pub mut:
	id    string
	label string
	args  []string
}

pub struct ServiceLog implements IClone {
pub mut:
	program string
	args    []string
	toggles []ServiceLogToggle
}

pub struct ServicePane implements IClone {
pub mut:
	kind ServicePaneKind
	text string
	log  ServiceLog
}

pub struct ServiceTab implements IClone {
pub mut:
	id    string
	label string
	body  ServicePane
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

pub struct ViewBody implements IClone {
pub mut:
	kind      ViewBodyKind
	text      string
	extension Extension
	tree      []ViewTreeItem
	list      []ViewListItem
	fields    []ViewField
	table     ViewTable
}

pub struct ViewButton implements IClone {
pub mut:
	id      string
	label   string
	icon    ?string
	enabled bool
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
	kind     WorkbenchEventKind
	path     ?string
	keys     []string
	data     string
	line     u32
	col      u32
	settled  bool
	action   string
	title    string
	source   string
	shortcut ?string
}

pub struct WitEvent implements IClone {
pub mut:
	kind      WitEventKind
	path      ?string
	extension Extension
	action    string
	title     string
	source    string
	shortcut  ?string
}

pub struct PluginTestEvent implements IClone {
pub mut:
	kind        TestEventKind
	id          string
	parent      ?string
	name        string
	location    ?Location
	duration_ms ?u64
	message     string
	expected    ?string
	actual      ?string
	reason      ?string
	text        string
	extension   Extension
}

pub struct WitTestEvent implements IClone {
pub mut:
	kind        TestEventKind
	id          string
	parent      ?string
	name        string
	location    ?WitLocation
	duration_ms ?u64
	message     string
	expected    ?string
	actual      ?string
	reason      ?string
	text        string
	extension   Extension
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

pub struct WitHighlight implements IClone {
pub mut:
	range WitRange
	kind  string
}

pub struct DocumentLink implements IClone {
pub mut:
	range  Range
	target string
}

pub struct WitDocumentLink implements IClone {
pub mut:
	range  WitRange
	target string
}

pub struct CodeLens implements IClone {
pub mut:
	range    Range
	title    string
	command  string
	argument ?string
}

pub struct WitCodeLens implements IClone {
pub mut:
	range    WitRange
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

pub struct WitColorInfo implements IClone {
pub mut:
	range WitRange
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

pub struct WitDocumentSymbol implements IClone {
pub mut:
	name            string
	detail          string
	kind            string
	range           WitRange
	selection_range WitRange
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
	start_line ?u32
	end_line   ?u32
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

pub struct WitInjection implements IClone {
pub mut:
	range    WitRange
	language string
}

pub struct FormatOptions implements IClone {
pub mut:
	tab_size      u32
	insert_spaces bool
}

pub struct StringResult implements IClone {
pub:
	present bool
	value   string
}

pub struct StringsResult implements IClone {
pub:
	present bool
	value   []string
}

pub struct HoverResult implements IClone {
pub:
	present bool
	value   PluginHover
}

pub struct InlineResult implements IClone {
pub:
	present bool
	value   InlineSuggestion
}

pub struct SignatureHelpResult implements IClone {
pub:
	present bool
	value   SignatureHelp
}

pub struct ValidationResult implements IClone {
pub:
	valid   bool
	message string
}
