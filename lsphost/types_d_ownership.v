module lsphost

import lspmanager
import x.json2

pub const plugin_server = u64(0)
pub const organize_imports = 'source.organizeImports'
pub const ruff_organize_imports_kind = 'source.organizeImports.ruff'
pub const max_document_bytes = 2 << 20
pub const large_file_threshold = 5 * 1024 * 1024

pub type Pos = lspmanager.Pos
pub type Range = lspmanager.Range

pub struct Location implements IClone {
pub:
	path  string
	range Range
	uri   ?string
}

pub struct CancellationToken implements IClone, Drop {
	inner lspmanager.CancellationToken
}

pub fn (t &CancellationToken) clone() CancellationToken {
	return CancellationToken{ inner: t.inner.clone() }
}

pub fn (t &CancellationToken) cancel() { t.inner.cancel() }

pub fn (t &CancellationToken) is_cancelled() bool { return t.inner.is_cancelled() }

pub fn (mut t CancellationToken) drop() { t.inner.drop() }

pub type GotoKind = lspmanager.GotoKind
pub type HierarchyDirection = lspmanager.HierarchyDirection
pub type FormatOptions = lspmanager.FormatOptions

pub enum ErrorKind {
	cancelled
	not_found
	unavailable
	protocol
	out_of_sync
	invalid_input
	internal
}

pub struct HostError implements IClone {
pub:
	kind         ErrorKind
	message      string
	missing_tool bool
}

pub fn (e &HostError) msg() string { return e.message.clone() }

pub fn (e &HostError) code() int { return 100 + int(e.kind) }

pub fn failure(kind ErrorKind, message string) IError {
	return HostError{ kind: kind, message: message }
}

fn error_kind(err &IError) ErrorKind {
	if err is HostError { return err.kind }
	if err is lspmanager.LspError {
		return match err.kind {
			.cancelled { .cancelled }
			.not_found { .not_found }
			.unavailable { .unavailable }
			.invalid { .invalid_input }
			.internal { .internal }
			else { .protocol }
		}
	}
	return .internal
}

fn error_record(err IError) HostError {
	return HostError{ kind: error_kind(&err), message: err.msg(), missing_tool: err is HostError && err.missing_tool }
}

fn cancelled() IError { return failure(.cancelled, 'request cancelled') }

fn stale() IError {
	return failure(.out_of_sync, 'indexed document changed; wait for indexing and try again')
}

fn check_cancel(token &CancellationToken) ! { if token.is_cancelled() { return cancelled() } }

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ inner: lspmanager.new_cancellation_token() }
}

pub enum CompletionKind {
	text
	method
	function
	constructor
	field
	variable
	class
	interface_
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
	kind  string
	value string
}

pub struct TextEdit implements IClone {
pub:
	range    Range
	new_text string
}

pub struct Command implements IClone {
pub:
	title     string
	command   string
	arguments []json2.Any
}

pub fn (c &Command) clone() Command {
	mut arguments := []json2.Any{cap: c.arguments.len}
	for arg in c.arguments { arguments << lspmanager.j_clone(&arg) }
	return Command{ title: c.title.clone(), command: c.command.clone(), arguments: arguments }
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
	insert_text       string
	is_snippet        bool
	replace_range     ?Range
	replace_range_tab ?Range
	additional_edits  []TextEdit
	commit_characters []string
	command           ?Command
	data              json2.Any = json2.Any(json2.Null{})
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
	insert_text      string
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
	line   int
	before string
}

pub struct CompletionSession implements IClone {
pub:
	doc  u64
	word CompletionWord
	kept []CompletionItem
pub mut:
	incomplete []string
}

pub struct ProviderCompletion implements IClone {
pub:
	plugin string
	item   PluginCompletionItem
}

pub struct CompletionAnswer implements IClone {
pub:
	items      []ProviderCompletion
	incomplete []string
	covered    bool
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

pub struct InlineCompletionItem implements IClone {
pub:
	insert_text string
	range       ?Range
	filter_text ?string
	command     ?Command
	server      u64
}

pub struct References implements IClone {
pub mut:
	locations         []Location
	classified        []json2.Any
	incomplete        ?string
	libraries_skipped bool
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

pub struct Renamed implements IClone {
pub mut:
	preview    bool
	edit       WorkspaceEdit
	incomplete ?string
}

pub struct CodeAction implements IClone {
pub:
	title                string
	diagnostics          []json2.Any
	original_diagnostics ?string
	kind                 ?string
	is_preferred         bool
	disabled_reason      ?string
	command              ?Command
	data                 json2.Any = json2.Any(json2.Null{})
	server               u64
pub mut:
	edit ?WorkspaceEdit
}

pub struct CodeActionQuery implements IClone {
pub:
	actions          []CodeAction
	advertised_kinds ?[]string
}

pub struct PluginActionRef implements IClone {
pub:
	plugin string
	data   ?string
	open   ?string
	file   bool
}

pub struct PluginFileOperation implements IClone {
pub:
	kind      FileEditKind
	path      string
	from      string
	to        string
	text      string
	overwrite bool
}

pub struct PluginEdits implements IClone {
pub:
	path  string
	edits []TextEdit
}

pub struct PluginCodeAction implements IClone {
pub:
	title       string
	kind        ?string
	preferred   bool
	edits       []PluginEdits
	operations  []PluginFileOperation
	open        ?string
	data        ?string
	file_action bool
}

pub struct NamedCodeAction implements IClone {
pub:
	plugin string
	action PluginCodeAction
}

pub struct Snapshot implements IClone {
pub:
	doc      u64
	path     string
	language string
	version  u32
	text     string
	large    bool
	binary   bool
}

pub struct ProviderDocument implements IClone {
pub:
	path     string
	language string
	version  u64
	text     string
}

pub struct SyntaxNode implements IClone {
pub:
	kind  string
	field ?string
}

pub struct NodeAt implements IClone {
pub:
	node      SyntaxNode
	ancestors []SyntaxNode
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

pub struct ServerRefactored implements IClone {
pub mut:
	edit ?WorkspaceEdit
pub:
	payload json2.Any = json2.Any(json2.Null{})
}

pub struct Injection implements IClone {
pub:
	range    Range
	language string
}

pub struct PluginLanguageVisuals implements IClone {
pub:
	version        u64
	injections     []Injection
	colors         []json2.Any
	gutter_actions []json2.Any
	hover_actions  []json2.Any
}

pub struct PluginDocumentLink implements IClone {
pub:
	range  Range
	target string
}

pub struct DocumentLink implements IClone {
pub:
	range    Range
	path     ?string
	url      ?string
	fragment ?string
	tooltip  ?string
}

pub struct PluginCodeLens implements IClone {
pub:
	plugin   string
	range    Range
	title    string
	command  string
	argument ?string
}

pub struct CodeLens implements IClone {
pub:
	range   Range
	command ?Command
}

pub struct LineMarker implements IClone {
pub:
	plugin_id string
	line      int
	icon      string
	tooltip   ?string
	target    ?Location
}

pub struct ServerInfo implements IClone {
pub:
	id      u64
	name    string
	payload json2.Any = json2.Any(json2.Null{})
}

pub struct Artifact implements IClone {
pub:
	group   string
	name    string
	version string
	sources string
	binary  string
}

pub struct MavenOwner implements IClone {
pub:
	path         string
	dependencies []Artifact
	payload      json2.Any = json2.Any(json2.Null{})
pub mut:
	options []string
}

pub struct Invocation implements IClone {
pub:
	client         string
	workspace_root string
	document       ProviderDocument
	selected_paths []string
}

pub struct MaybeString implements IClone {
pub:
	value ?string
}

pub struct MaybeAction implements IClone {
pub:
	value ?CodeAction
}
