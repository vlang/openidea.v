// Native port of crates/ide-host/src/ops/lsp.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
module hostlsp

import sync.arc
import x.json2

pub const plugin_server = u64(0)
pub const organize_imports = 'source.organizeImports'
pub const ruff_organize_imports_kind = 'source.organizeImports.ruff'
pub const max_document_bytes = 2 << 20
pub const large_file_threshold = 5 * 1024 * 1024

pub enum ErrorKind {
	invalid
	not_found
	unavailable
	cancelled
	protocol
	out_of_sync
	internal
}

pub struct HostError implements IClone {
pub:
	kind         ErrorKind
	message      string
	missing_tool bool
}

pub fn (e &HostError) msg() string { return e.message.clone() }

pub fn (e &HostError) code() int { return int(e.kind) }

pub fn failure(kind ErrorKind, message string) HostError {
	return HostError{ kind: kind, message: message }
}

fn as_error(e IError) HostError {
	if e is HostError {
		return HostError{ kind: e.kind, message: e.message.clone(), missing_tool: e.missing_tool }
	}
	return failure(.internal, e.msg())
}

fn cancelled() HostError { return failure(.cancelled, 'request cancelled') }

fn stale(message string) HostError { return failure(.out_of_sync, message) }

pub struct CancellationToken implements IClone, Drop {
	flag arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ flag: arc.new_atomic(false) }
}

pub fn (c &CancellationToken) clone() CancellationToken {
	return CancellationToken{ flag: c.flag.clone() }
}

pub fn (c &CancellationToken) cancel() { c.flag.store(true) }

pub fn (c &CancellationToken) is_cancelled() bool { return c.flag.load() }

pub fn (mut c CancellationToken) drop() { c.flag.drop() }

pub struct Pos {
pub:
	line u32
	col  u32
}

pub struct Range {
pub:
	start Pos
	end   Pos
}

pub struct Location implements IClone {
pub:
	path  string
	range Range
	uri   ?string
}

pub struct TextEdit implements IClone {
pub:
	range    Range
	new_text string
}

pub enum FileEditKind {
	edit
	create
	rename
	delete
}

pub struct FileEdit implements IClone {
pub mut:
	kind      FileEditKind
	path      string
	from      string
	to        string
	edits     []TextEdit
	version   ?i32
	overwrite bool
	recursive bool
}

pub struct WorkspaceEdit implements IClone {
pub mut:
	files         []FileEdit
	preconditions []json2.Any
}

pub struct Command implements IClone {
pub:
	title     string
	command   string
	arguments []json2.Any
}

pub struct CodeAction implements IClone {
pub mut:
	title                string
	diagnostics          []json2.Any
	original_diagnostics ?json2.Any
	kind                 ?string
	is_preferred         bool
	disabled_reason      ?string
	edit                 ?WorkspaceEdit
	command              ?Command
	data                 ?json2.Any
	server               u64
}

pub struct PluginActionRef implements IClone {
pub:
	plugin string
	data   ?string
	open   ?string
	file   bool
}

pub struct PluginCodeAction implements IClone {
pub:
	title       string
	kind        ?string
	preferred   bool
	edits       []PathEdits
	operations  []FileOperation
	open        ?string
	data        ?string
	file_action bool
}

pub struct PathEdits implements IClone {
pub:
	path  string
	edits []TextEdit
}

pub enum FileOperationKind {
	create
	rename
	delete
}

pub struct FileOperation implements IClone {
pub:
	kind      FileOperationKind
	path      string
	from      string
	to        string
	text      string
	overwrite bool
}

pub enum CompletionKind {
	text
	method
	function
	constructor
	field
	variable
	class
	interface
	module_
	property
	unit
	value
	enum_
	keyword
	snippet
	color
	file
	reference
	folder
	enum_member
	constant
	struct_
	event
	operator
	type_parameter
}

pub struct Markup implements IClone {
pub:
	kind  string = 'markdown'
	value string
}

pub struct CompletionItem implements IClone {
pub:
	label             string
	label_detail      ?string
	label_description ?string
	detail            ?string
	kind              ?CompletionKind
	documentation     ?Markup
	sort_text         ?string
	filter_text       ?string
	preselect         bool
	deprecated        bool
	insert_text       ?string
	is_snippet        bool
	replace_range     ?Range
	replace_range_tab ?Range
	additional_edits  []TextEdit
	commit_characters []string
	command           ?Command
	data              ?json2.Any
	server            u64
}

pub struct PluginCompletionItem implements IClone {
pub:
	label            string
	detail           ?string
	kind             ?string
	documentation    ?string
	sort_text        ?string
	filter_text      ?string
	insert_text      ?string
	snippet          bool
	replace          ?Range
	additional_edits []TextEdit
}

pub struct CompletionList implements IClone {
pub mut:
	is_incomplete bool
	items         []CompletionItem
}

pub struct CompletionWord implements IClone {
pub:
	line   u32
	before string
}

pub struct CompletionSession implements IClone {
pub mut:
	doc        u64
	word       CompletionWord
	kept       []CompletionItem
	incomplete []string
}

pub struct PluginCompletion implements IClone {
pub:
	plugin string
	item   PluginCompletionItem
}

pub struct PluginCompletionAnswer implements IClone {
pub:
	items      []PluginCompletion
	incomplete []string
	covered    bool
}

pub struct InlineCompletionItem implements IClone {
pub:
	insert_text string
	range       ?Range
	filter_text ?string
	command     ?Command
	server      u64
}

pub struct Hover implements IClone {
pub:
	contents []Markup
	range    ?Range
}

pub struct SignatureHelp implements IClone {
pub:
	signatures       []json2.Any
	active_signature ?u32
	active_parameter ?u32
}

pub enum HighlightKind {
	text
	read
	write
}

pub struct Highlight {
pub:
	range Range
	kind  HighlightKind
}

pub struct PluginHighlight implements IClone {
pub:
	range Range
	kind  string
}

pub enum GotoKind {
	definition
	declaration
	implementation
	type_definition
}

pub enum ReferencesIncomplete {
	server_failed
	indexing
	files_skipped
}

pub struct References implements IClone {
pub mut:
	locations         []Location
	classified        []json2.Any
	incomplete        ?ReferencesIncomplete
	libraries_skipped bool
}

pub struct Renamed implements IClone {
pub mut:
	preview    bool
	edit       WorkspaceEdit
	incomplete ?ReferencesIncomplete
}

pub struct IndexedAnchors implements IClone {
pub:
	path    string
	version ?u32
	hash    string
	ranges  []Range
}

pub struct IndexedSymbol implements IClone {
pub:
	range Range
	files []IndexedAnchors
}

pub struct Node implements IClone {
pub:
	kind  string
	field ?string
}

pub struct NodeAt implements IClone {
pub:
	node      Node
	ancestors []Node
}

pub struct Snapshot implements IClone {
pub:
	doc           u64
	path          string
	language      string
	language_name string
	text          string
	version       u32
	large         bool
	binary        bool
	has_identity  bool = true
}

pub struct ProviderDocument implements IClone {
pub:
	path     string
	language string
	version  u64
	text     string
}

pub struct Project implements IClone {
pub:
	window        string
	root          string
	content_roots []string
	trusted       bool
	kotlin_bridge bool
}

pub struct LineMarkerInfo implements IClone {
pub:
	plugin_id string
	line      u32
	icon      string
	tooltip   string
	target    ?Location
}

pub struct CodeActionQuery implements IClone {
pub:
	actions          []CodeAction
	advertised_kinds ?[]string
}

pub struct ServerRefactored implements IClone {
pub mut:
	edit     ?WorkspaceEdit
	metadata json2.Any = json2.Null{}
}

pub struct FormatOptions {
pub:
	tab_size      u32  = 4
	insert_spaces bool = true
}

pub struct DocumentLink implements IClone {
pub:
	range    Range
	path     ?string
	url      ?string
	fragment ?string
	tooltip  ?string
}

pub struct PluginDocumentLink implements IClone {
pub:
	range  Range
	target string
}

pub struct CodeLens implements IClone {
pub:
	range   Range
	command ?Command
}

pub struct PluginCodeLens implements IClone {
pub:
	plugin   string
	range    Range
	title    string
	command  string
	argument ?string
}

pub struct DocumentColor {
pub:
	range  Range
	red    f64
	green  f64
	blue   f64
	alpha  f64
	server u64
}

pub struct Injection implements IClone {
pub:
	range    Range
	language string
}

pub struct PluginColor {
pub:
	range Range
	red   f64
	green f64
	blue  f64
	alpha f64
}

pub struct NamedColor implements IClone {
pub:
	plugin string
	color  PluginColor
}

pub struct NamedVisual implements IClone {
pub:
	plugin string
	value  json2.Any = json2.Null{}
}

pub struct PluginLanguageVisuals implements IClone {
pub mut:
	version        u64
	injections     []Injection
	colors         []NamedColor
	gutter_actions []NamedVisual
	hover_actions  []NamedVisual
}

pub struct VirtualDocument implements IClone {
pub:
	uri      string
	path     string
	text     string
	language string
}

pub struct ServerInfo implements IClone {
pub:
	id     u64
	name   string
	status string
}

pub struct MavenArtifact implements IClone {
pub:
	group   string
	name    string
	version string
}

pub struct MavenOwner implements IClone {
pub mut:
	path         string
	dependencies []MavenArtifact
	options      []string
}

pub struct LibraryPlan implements IClone {
pub:
	archive      ?string
	repository   ?string
	artifact     ?MavenArtifact
	has_projects bool
	projects     []MavenOwner
	profiles     []string
}

// These imported protocol records are passed through unchanged by this source.
// Their complete wire value is retained until ide-lsp/types.rs is ported.
pub struct ProtocolValue implements IClone {
pub:
	value json2.Any = json2.Null{}
}

pub type EditableArguments = ProtocolValue
pub type ArgumentValue = ProtocolValue
pub type ExceptionClassRef = ProtocolValue
pub type HierarchyMembers = ProtocolValue
pub type HierarchyChoice = ProtocolValue
pub type MethodSignature = ProtocolValue
pub type ExtractInterfaceInfo = ProtocolValue
pub type InlayHint = ProtocolValue
pub type SemanticTokens = ProtocolValue
pub type ColorPresentation = ProtocolValue
pub type CallHierarchy = ProtocolValue
pub type HierarchyItem = ProtocolValue
pub type WorkspaceSymbol = ProtocolValue
pub type Diagnostic = ProtocolValue
pub type FormAnswer = ProtocolValue
pub type CommandForm = ProtocolValue
pub type FormatterChoice = ProtocolValue

pub enum HierarchyDirection {
	incoming
	outgoing
}

pub enum HierarchyRefactoring {
	pull_up
	push_down
}

pub struct Maybe[T] implements IClone {
pub:
	value ?T
}
