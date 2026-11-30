module lsphost

import x.json2

pub enum DocumentOp {
	snapshot
	by_path
	load_file
	language_of
	prepare_edit
	apply_edit
	apply_agent_edit
	undo
	redo
	record_history
	node_at
	language_name
}

pub struct DocumentRequest implements IClone {
pub mut:
	op       DocumentOp
	root     string
	window   string
	doc      u64
	version  u32
	language string
	path     string
	text     string
	range    Range
	edit     WorkspaceEdit
	id       u32
	paths    []string
	limit    int
	label    string
}

pub struct DocumentReply implements IClone {
pub:
	found    bool
	snapshot Snapshot
	language string
	edit     WorkspaceEdit
	node     ?NodeAt
}

pub enum ServerOp {
	refresh_injections
	injected_document
	injected_request_range
	completion
	inline_completion
	resolve_completion
	hover
	signature_help
	editable_arguments
	edit_argument
	goto
	implementations
	implementation_locations
	goto_implementation
	file_references
	virtual_document
	library_source_location
	java_class_file
	references
	prepare_rename
	rename
	document_highlights
	workspace_symbols
	code_actions
	code_action_query
	resolve_code_action
	exception_class_at
	hierarchy_members
	hierarchy_refactor
	signature_info
	change_signature
	java_move_destinations
	java_source_types
	java_move
	extract_interface_info
	extract_interface
	source_action_text
	snapshot_diagnostics
	snapshot_completion
	inlay_hints
	semantic_tokens
	code_lens
	document_links
	document_colors
	color_presentations
	call_hierarchy
	type_hierarchy
	prepare_type_hierarchy
	servers
	message_request_answer
	resend_diagnostics
	restart
	stop
	provides_command
	server_names
	execute_command
	resolve_command
	execute_action_command
	injection_generation
	set_injections
}

pub struct ServerRequest implements IClone {
pub:
	op                  ServerOp
	doc                 u64
	pos                 Pos
	range               Range
	positions           []Pos
	locations           []Location
	trigger             ?string
	automatic           bool
	kind                GotoKind
	direction           HierarchyDirection
	include_declaration bool
	project_wide        bool
	libraries           bool
	path                string
	text                string
	name                string
	only                []string
	item                CompletionItem
	action              CodeAction
	command             Command
	server              ?u64
	edit                WorkspaceEdit
	payload             json2.Any = json2.Any(json2.Null{})
	items               []json2.Any
	partial_locations   fn ([]Location) = discard_locations
	partial_references  fn (References) = discard_references
	version             u32
	generation          u64
	injections          []Injection
}

pub struct ServerReply implements IClone {
pub:
	doc               u64
	range             ?Range
	ranges            []Range
	completion        CompletionList
	inline_items      []InlineCompletionItem
	item              CompletionItem
	locations         []Location
	grouped_locations [][]Location
	references        References
	renamed           Renamed
	highlights        []Highlight
	actions           []CodeAction
	query             CodeActionQuery
	action            CodeAction
	refactored        ServerRefactored
	payload           json2.Any = json2.Any(json2.Null{})
	items             []json2.Any
	paths             []string
	flag              bool
	servers           []ServerInfo
	generation        u64
	code_lenses       []CodeLens
	links             []DocumentLink
}

pub enum ProviderKind {
	completion
	inline_completion
	hover
	signature_help
	implementation
	type_definition
	definition
	line_markers
	document_highlights
	code_actions
	inlay_hints
	semantic_tokens
	code_lenses
	document_links
}

pub enum PluginOp {
	completion
	inline_completion
	hover
	signature_help
	implementation
	type_definition
	definition
	line_markers
	navigation_at
	indexed_symbol
	code_actions
	resolve_code_action
	document_highlights
	inlay_hints
	semantic_tokens
	code_lenses
	document_links
	merge_hover
	merge_inlay_hints
	merge_semantic_tokens
	server_command
	run_language_command
	open_file
	visuals
	color_presentations
	formatters
}

pub struct PluginRequest implements IClone {
pub mut:
	op           PluginOp
	root         string
	window       string
	document     ProviderDocument
	pos          Pos
	range        Range
	trigger      ?string
	only         ?[]string
	plugin       string
	action       PluginCodeAction
	command      string
	argument     ?string
	invocation   Invocation
	server_names []string
	payload      json2.Any = json2.Any(json2.Null{})
	items        []json2.Any
}

pub struct PluginReply implements IClone {
pub:
	completion         CompletionAnswer
	inline_item        ?InlineCompletionItem
	locations          []Location
	navigation         ?IndexedSymbol
	navigation_targets ?[]Location
	actions            []NamedCodeAction
	action             PluginCodeAction
	highlights         []PluginHighlight
	items              []json2.Any
	payload            json2.Any = json2.Any(json2.Null{})
	code_lenses        []PluginCodeLens
	links              []PluginDocumentLink
	markers            []LineMarker
	command            ?[]string
	visuals            PluginLanguageVisuals
	strings            []string
}

pub enum ExternalOp {
	maven_placeholder
	python_import_edits
	format
	format_text
	ruff_fix
	ruff_fix_text
	revision_virtual_document
	maven_repository
	maven_artifact
	maven_projects
	maven_has_projects
	maven_profiles
	maven_download
	schedule_kotlin_bridge
}

pub struct ExternalRequest implements IClone {
pub mut:
	op         ExternalOp
	root       string
	window     string
	doc        u64
	pos        Pos
	range      ?Range
	options    FormatOptions
	path       string
	text       string
	uri        string
	repository string
	artifact   Artifact
	owner      MavenOwner
}

pub struct ExternalReply implements IClone {
pub:
	present  bool
	path     string
	edits    []TextEdit
	location ?Location
	artifact Artifact
	projects []MavenOwner
	profiles []string
	payload  json2.Any = json2.Any(json2.Null{})
}

pub struct Services implements IClone, Drop {
mut:
	context ServiceHandle
pub:
	document       fn (&DocumentRequest, &CancellationToken) !DocumentReply       = missing_document
	server         fn (&Project, &ServerRequest, &CancellationToken) !ServerReply = native_server
	providers      fn (ProviderKind) bool = no_provider
	plugin_host    fn () bool             = no_plugin_host
	plugin         fn (&PluginRequest, &CancellationToken) !PluginReply               = missing_plugin
	external       fn (&Project, &ExternalRequest, &CancellationToken) !ExternalReply = missing_external
	snapshot_hash  fn (&string) string = native_snapshot_hash
	answer_message fn (u32, ?string) ! = missing_answer_message
	warning        fn (&string)        = discard_warning
}

fn missing_document(request &DocumentRequest, _ &CancellationToken) !DocumentReply {
	return failure(.unavailable, 'document dependency ${request.op} is not installed')
}

fn missing_plugin(request &PluginRequest, _ &CancellationToken) !PluginReply {
	return failure(.unavailable, 'plugin dependency ${request.op} is not installed')
}

fn missing_external(_ &Project, request &ExternalRequest, _ &CancellationToken) !ExternalReply {
	return failure(.unavailable, 'host dependency ${request.op} is not installed')
}

fn no_provider(_ ProviderKind) bool { return false }

fn no_plugin_host() bool { return false }

fn discard_warning(_ &string) {}

fn discard_locations(_ []Location) {}

fn discard_references(_ References) {}

// All calls receive a live borrowed cancellation token. The native manager
// adapter handles the already-ported manager methods; sibling LSP helpers use
// an explicit unavailable result until an application supplies their adapter.
fn missing_server(request &ServerRequest) !ServerReply {
	return failure(.unavailable, 'LSP sibling dependency ${request.op} is not installed')
}

fn missing_answer_message(_ u32, _ ?string) ! {
	return failure(.unavailable, 'language-server message-request registry is not installed')
}
