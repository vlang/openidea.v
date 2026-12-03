module pluginsdk

import sdkhost

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Context implements IClone {
pub mut:
	plugin_id      string
	plugin_version string
	api_version    string
	capabilities   []string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Document implements IClone {
pub mut:
	path     string
	language string
	version  u64
	text     string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CompletionItem implements IClone {
pub mut:
	label            string
	detail           ?string
	kind             ?CompletionKind
	insert_text      string
	snippet          bool
	replace          ?sdkhost.Range
	sort_text        ?string
	filter_text      ?string
	documentation    ?string
	additional_edits []sdkhost.TextEdit
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireCompletionItem implements IClone {
pub mut:
	label            string
	detail           ?string
	kind             ?string
	insert_text      string
	snippet          bool
	replace          ?sdkhost.Range
	sort_text        ?string
	filter_text      ?string
	documentation    ?string
	additional_edits []sdkhost.TextEdit
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CompletionList implements IClone {
pub mut:
	items      []CompletionItem
	incomplete bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireCompletionList implements IClone {
pub mut:
	items      []WireCompletionItem
	incomplete bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct InlineSuggestion implements IClone {
pub mut:
	insert_text string
	replace     ?sdkhost.Range
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct FileEdit implements IClone {
pub mut:
	path  string
	edits []sdkhost.TextEdit
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CodeAction implements IClone {
pub mut:
	title     string
	kind      ?string
	preferred bool
	edits     []FileEdit
	data      ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct LineMarker implements IClone {
pub mut:
	line    u32
	icon    ?string
	tooltip string
	target  ?sdkhost.Location
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct IndexSymbol implements IClone {
pub mut:
	name      string
	kind      string
	container ?string
	range     sdkhost.Range
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct IndexDocument implements IClone {
pub mut:
	path    string
	text    string
	symbols []IndexSymbol
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Anchor implements IClone {
pub mut:
	key   string
	range sdkhost.Range
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Alias implements IClone {
pub mut:
	prefix string
	target string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Edges implements IClone {
pub mut:
	definitions []Anchor
	references  []Anchor
	aliases     []Alias
	markers     []Anchor
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SemanticToken implements IClone {
pub mut:
	range     sdkhost.Range
	kind      TokenKind
	modifiers []TokenModifier
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireSemanticToken implements IClone {
pub mut:
	range     sdkhost.Range
	kind      string
	modifiers []string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Hover implements IClone {
pub mut:
	markdown string
	range    ?sdkhost.Range
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct InlayHint implements IClone {
pub mut:
	position      sdkhost.Position
	label         string
	kind          InlayKind
	tooltip       ?string
	padding_left  bool
	padding_right bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireInlayHint implements IClone {
pub mut:
	position      sdkhost.Position
	label         string
	kind          string
	tooltip       ?string
	padding_left  bool
	padding_right bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CreateFile implements IClone {
pub mut:
	path      string
	text      string
	overwrite bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct RenameFile implements IClone {
pub mut:
	from string
	to   string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireRenameFile implements IClone {
pub mut:
	path     string
	new_path string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct DeleteFile implements IClone {
pub mut:
	path string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct FileAction implements IClone {
pub mut:
	title      string
	kind       ?string
	preferred  bool
	operations []FileOperation
	edits      []FileEdit
	open       ?string
	data       ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireFileAction implements IClone {
pub mut:
	title      string
	kind       ?string
	preferred  bool
	operations []WireFileOperation
	edits      []FileEdit
	open       ?string
	data       ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Extension implements IClone {
pub mut:
	kind string
	data string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Button implements IClone {
pub mut:
	id      string
	label   string
	icon    ?string
	enabled bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TreeItem implements IClone {
pub mut:
	key        string
	parent     ?string
	label      string
	icon       ?string
	detail     ?string
	expandable bool
	expanded   bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ListItem implements IClone {
pub mut:
	key    string
	label  string
	icon   ?string
	detail ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TextField implements IClone {
pub mut:
	text string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct MultilineField implements IClone {
pub mut:
	text string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CheckboxField implements IClone {
pub mut:
	checked bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ChoiceField implements IClone {
pub mut:
	options  []string
	selected string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Field implements IClone {
pub mut:
	key   string
	label string
	value FieldValue
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Table implements IClone {
pub mut:
	columns    []string
	total_rows u32
	first_row  u32
	rows       [][]string
	editable   bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct BodyMessage implements IClone {
pub mut:
	text string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct BodyTree implements IClone {
pub mut:
	items []TreeItem
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct BodyList implements IClone {
pub mut:
	items []ListItem
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct BodyForm implements IClone {
pub mut:
	fields []Field
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct BodyHtml implements IClone {
pub mut:
	html string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct View implements IClone {
pub mut:
	toolbar []Button
	body    Body
	status  ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Viewport implements IClone {
pub mut:
	first_row u32
	rows      u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct MaybeViewport implements IClone {
pub mut:
	value ?Viewport
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ButtonEvent implements IClone {
pub mut:
	id string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ActivateEvent implements IClone {
pub mut:
	key string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SelectEvent implements IClone {
pub mut:
	key string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ExpandEvent implements IClone {
pub mut:
	key string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CollapseEvent implements IClone {
pub mut:
	key string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct FieldEvent implements IClone {
pub mut:
	key   string
	value string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CellEvent implements IClone {
pub mut:
	row    u32
	column u32
	value  string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct InsertRowEvent implements IClone {
pub mut:
	row u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct DeleteRowsEvent implements IClone {
pub mut:
	rows []u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct MessageEvent implements IClone {
pub mut:
	message string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct RunAnythingItem implements IClone {
pub mut:
	label  string
	detail ?string
	line   ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct RunConfigurationCompletionItem implements IClone {
pub mut:
	label         string
	detail        ?string
	insert        ?string
	replace_start u32
	replace_end   u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct RunTargetLaunch implements IClone {
pub mut:
	operation RunTargetOperation
	program   string
	cwd       string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct RunConfiguration implements IClone {
pub mut:
	id        string
	name      string
	program   string
	args      []string
	cwd       ?string
	test      bool
	framework ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct LaunchDebugger implements IClone {
pub mut:
	language string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct AttachChildDebugger implements IClone {
pub mut:
	kind             string
	command_contains ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct LaunchConfiguration implements IClone {
pub mut:
	config   RunConfiguration
	env      []sdkhost.Pair
	debugger ?Debugger
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ExecutionConfiguration implements IClone {
pub mut:
	launch      LaunchConfiguration
	output_mode sdkhost.OutputMode
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireLaunchConfiguration implements IClone {
pub mut:
	id        string
	name      string
	program   string
	args      []string
	cwd       ?string
	test      bool
	framework ?string
	env       []sdkhost.Pair
	debugger  ?Debugger
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireExecutionConfiguration implements IClone {
pub mut:
	id          string
	name        string
	program     string
	args        []string
	cwd         ?string
	test        bool
	framework   ?string
	env         []sdkhost.Pair
	debugger    ?Debugger
	output_mode sdkhost.OutputMode
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SuiteStarted implements IClone {
pub mut:
	id       string
	parent   ?string
	name     string
	location ?sdkhost.Location
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TestStarted implements IClone {
pub mut:
	id       string
	parent   ?string
	name     string
	location ?sdkhost.Location
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TestPassed implements IClone {
pub mut:
	id          string
	duration_ms ?u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TestFailed implements IClone {
pub mut:
	id          string
	duration_ms ?u32
	message     string
	expected    ?string
	actual      ?string
	location    ?sdkhost.Location
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TestSkipped implements IClone {
pub mut:
	id     string
	reason ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TestOutput implements IClone {
pub mut:
	id   string
	text string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CommandTarget implements IClone {
pub mut:
	id  string
	arg ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SearchItem implements IClone {
pub mut:
	id          string
	title       string
	description ?string
	target      SearchTarget
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SearchPage implements IClone {
pub mut:
	items    []SearchItem
	has_more bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Endpoint implements IClone {
pub mut:
	method    ?string
	path      string
	framework string
	handler   ?string
	location  sdkhost.Location
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct LogToggle implements IClone {
pub mut:
	id    string
	label string
	args  []string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ProcessLog implements IClone {
pub mut:
	program string
	args    []string
	toggles []LogToggle
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct PaneMessage implements IClone {
pub mut:
	text string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct PaneText implements IClone {
pub mut:
	text string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct DetailTab implements IClone {
pub mut:
	id    string
	label string
	body  Pane
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CommitProblem implements IClone {
pub mut:
	message  string
	location ?sdkhost.Location
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ByteRange implements IClone {
pub mut:
	start u64
	end   u64
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SyntaxToken implements IClone {
pub mut:
	range ByteRange
	kind  HighlightKind
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SyntaxSymbol implements IClone {
pub mut:
	name       string
	detail     ?string
	kind       SymbolKind
	range      ByteRange
	name_range ByteRange
	parent     ?u64
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SyntaxFold implements IClone {
pub mut:
	start_line u32
	end_line   u32
	kind       FoldKind
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireSyntaxToken implements IClone {
pub mut:
	start u32
	end   u32
	kind  string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireSyntaxSymbol implements IClone {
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

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct WireSyntaxFold implements IClone {
pub mut:
	start_line u32
	end_line   u32
	kind       string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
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

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct FormatOptions implements IClone {
pub mut:
	tab_size      u32
	insert_spaces bool
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct TextParameter implements IClone {
pub mut:
	text string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct OffsetParameter implements IClone {
pub mut:
	start u32
	end   u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Parameter implements IClone {
pub mut:
	label         ParameterLabel
	documentation ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Signature implements IClone {
pub mut:
	label         string
	documentation ?string
	parameters    []Parameter
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct SignatureHelp implements IClone {
pub mut:
	signatures       []Signature
	active_signature u32
	active_parameter u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct DocumentHighlight implements IClone {
pub mut:
	range sdkhost.Range
	kind  string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct DocumentLink implements IClone {
pub mut:
	range  sdkhost.Range
	target string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct CodeLens implements IClone {
pub mut:
	range    sdkhost.Range
	title    string
	command  string
	argument ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct FoldRange implements IClone {
pub mut:
	start_line u32
	end_line   u32
	kind       string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct ColorInfo implements IClone {
pub mut:
	range sdkhost.Range
	red   f32
	green f32
	blue  f32
	alpha f32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct DocumentSymbol implements IClone {
pub mut:
	name            string
	detail          string
	kind            string
	range           sdkhost.Range
	selection_range sdkhost.Range
	parent          ?u32
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct GutterAction implements IClone {
pub mut:
	line     u32
	icon     ?string
	tooltip  string
	command  string
	argument ?string
}

// Field-complete SDK/WIT contract, pinned to API 1.19.
pub struct Injection implements IClone {
pub mut:
	range    sdkhost.Range
	language string
}

pub type FileOperation = CreateFile | RenameFile | DeleteFile

pub type WireFileOperation = CreateFile | WireRenameFile | DeleteFile

pub type FieldValue = TextField | MultilineField | CheckboxField | ChoiceField | Extension

pub type Body = BodyMessage | BodyTree | BodyList | BodyForm | Table | BodyHtml | Extension

pub type ViewEvent = ButtonEvent
	| ActivateEvent
	| SelectEvent
	| ExpandEvent
	| CollapseEvent
	| FieldEvent
	| CellEvent
	| InsertRowEvent
	| DeleteRowsEvent
	| MessageEvent
	| Extension

pub type Debugger = LaunchDebugger | AttachChildDebugger

pub type TestEvent = SuiteStarted
	| TestStarted
	| TestPassed
	| TestFailed
	| TestSkipped
	| TestOutput
	| Extension

pub type SearchTarget = sdkhost.Location | CommandTarget

pub type Pane = PaneMessage | PaneText | ProcessLog

pub type ParameterLabel = TextParameter | OffsetParameter
