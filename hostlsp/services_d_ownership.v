module hostlsp

import sync.arc
import x.json2

// Typed operations identify imported implementations. Missing required
// operations fail explicitly; optional providers are absent until installed.
pub enum Operation {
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
	goto_
	file_references
	implementations
	implementation_locations
	goto_implementation
	virtual_document
	revision_virtual_document
	library_plan
	download_sources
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
	python_import_edits
	exception_class_at
	hierarchy_members
	hierarchy_refactor
	change_signature_info
	change_signature
	java_move_destinations
	java_source_types
	java_move
	extract_interface_info
	extract_interface
	format
	format_text
	ruff_fix
	ruff_fix_text
	language_of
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
	answer_message
	resend_diagnostics
	restart
	stop
	schedule_kotlin
	prepare_edit
	apply_edit
	apply_agent_edit
	record_history
	undo_edit
	redo_edit
	execute_command
	provides_command
	server_names
	resolve_command
	execute_action_command
	injection_generation
	set_injections
	maven_placeholder
}

pub enum ProviderKind {
	completion
	inline_completion
	hover
	signature_help
	definition
	implementation
	type_definition
	line_markers
	code_actions
	document_highlights
	inlay_hints
	semantic_tokens
	code_lenses
	document_links
}

pub enum PluginOperation {
	completion
	inline_completion
	hover
	signature_help
	definition
	implementation
	type_definition
	line_markers
	code_actions
	resolve_code_action
	document_highlights
	inlay_hints
	semantic_tokens
	code_lenses
	document_links
	navigation_at
	indexed_symbol
	server_command
	run_language_command
	open_file
	injections
	colors
	gutter_actions
	hover_actions
	color_presentations
	formatter_choices
}

pub enum FeatureMerge {
	hover
	inlay_hints
	semantic_tokens
}

pub struct Call implements IClone {
pub:
	window              string
	doc                 u64
	pos                 Pos
	range               Range
	optional_range      ?Range
	positions           []Pos
	targets             []Location
	trigger             ?string
	only                []string
	name                string
	kind                string
	text                string
	path                string
	uri                 string
	language            string
	argument            ?string
	optional_text       ?string
	include_declaration bool
	project_wide        bool
	libraries           bool
	automatic           bool
	delegate            bool
	goto_kind           GotoKind
	direction           HierarchyDirection
	hierarchy_kind      HierarchyRefactoring
	options             FormatOptions
	server              ?u64
	id                  u32
	version             u32
	generation          u64
	item                CompletionItem
	action              CodeAction
	plugin_action       PluginCodeAction
	command             Command
	edit                WorkspaceEdit
	value               ProtocolValue
	optional_input      ?ProtocolValue
	values              []ProtocolValue
	strings             []string
	json                json2.Any = json2.Null{}
	provider            ProviderDocument
	plugin              string
	color               DocumentColor
	plugin_color        PluginColor
	injections          []Injection
	owner               MavenOwner
	artifact            MavenArtifact
	root                string
	version_for_path    fn (string) ?u32 = no_document_version
	on_locations        fn ([]Location)  = ignore_locations
	on_references       fn (References)  = ignore_references
}

pub struct Reply implements IClone {
pub:
	doc              u64
	range            ?Range
	boolean          bool
	text             string
	path             ?string
	strings          []string
	json_values      []json2.Any
	completion       CompletionList
	item             CompletionItem
	inline_items     []InlineCompletionItem
	hover            ?Hover
	signature        ?SignatureHelp
	locations        []Location
	location         ?Location
	groups           [][]Location
	references       References
	renamed          Renamed
	highlights       []Highlight
	actions          []CodeAction
	action           CodeAction
	query            CodeActionQuery
	refactored       ServerRefactored
	edits            []TextEdit
	edit             WorkspaceEdit
	value            ProtocolValue
	optional_value   ?ProtocolValue
	values           []ProtocolValue
	links            []DocumentLink
	lenses           []CodeLens
	colors           []DocumentColor
	servers          []ServerInfo
	virtual_document VirtualDocument
	library          LibraryPlan
	generation       u64
}

pub struct PluginReply implements IClone {
pub:
	completion     PluginCompletionAnswer
	inline_item    ?InlineCompletionItem
	hovers         []Hover
	signature      ?SignatureHelp
	locations      []Location
	markers        []LineMarkerInfo
	actions        []NamedAction
	action         PluginCodeAction
	highlights     []PluginHighlight
	lenses         []PluginCodeLens
	links          []PluginDocumentLink
	values         []ProtocolValue
	navigation     ?NavigationFound
	symbol         ?IndexedSymbol
	plugin_command ?PluginCommand
	injections     []Injection
	colors         []NamedColor
	visuals        []NamedVisual
	strings        []string
}

pub struct NamedAction implements IClone {
pub:
	plugin string
	action PluginCodeAction
}

pub struct PluginCommand implements IClone {
pub:
	plugin  string
	command string
}

pub struct Answer implements IClone {
pub:
	reply   Reply
	failure ?HostError
}

pub fn (a &Answer) unwrap() !Reply {
	if e := a.failure { return e }
	return a.reply.clone()
}

pub struct Services {
pub:
	run         fn (Operation, &Call, &CancellationToken) !Reply         = missing_run
	snapshot    fn (string, u64) !Snapshot                               = missing_snapshot
	by_path     fn (string, string) ?u64                                 = no_document
	node_at     fn (&Snapshot, Range, &CancellationToken) !Maybe[NodeAt] = missing_node
	has_plugins fn () bool             = no_plugins
	available   fn (ProviderKind) bool = no_provider
	plugin      fn (PluginOperation, &Call, &CancellationToken) !PluginReply = missing_plugin
	merge       fn (FeatureMerge, &Reply, &PluginReply, Range) !Reply        = missing_merge
	event       fn (string, string, string) = ignore_event
}

fn missing_run(op Operation, _ &Call, _ &CancellationToken) !Reply {
	return failure(.unavailable, 'missing host LSP dependency: ${op}')
}

fn missing_snapshot(_ string, _ u64) !Snapshot {
	return failure(.unavailable, 'missing dependency: ide_workspace::Documents::snapshot')
}

fn no_document(_ string, _ string) ?u64 { return none }

fn missing_node(_ &Snapshot, _ Range, _ &CancellationToken) !Maybe[NodeAt] {
	return failure(.unavailable, 'missing dependency: ide_syntax::StructureService::node_at')
}

fn no_plugins() bool { return false }

fn no_provider(_ ProviderKind) bool { return false }

fn missing_plugin(op PluginOperation, _ &Call, _ &CancellationToken) !PluginReply {
	return failure(.unavailable, 'missing plugin host dependency: ${op}')
}

fn missing_merge(kind FeatureMerge, _ &Reply, _ &PluginReply, _ Range) !Reply {
	return failure(.unavailable, 'missing plugin language merge dependency: ${kind}')
}

fn ignore_event(_ string, _ string, _ string) {}

fn ignore_locations(_ []Location) {}

fn ignore_references(_ References) {}

struct HostState {
mut:
	projects       []Project
	requests       map[u64]CancellationToken
	request_scopes map[u64]RequestScope
	completion     map[string]CompletionSession
}

struct HostCell implements Drop {
	services Services
mut:
	state chan HostState
}

pub struct Host implements IClone, Drop {
	cell arc.Arc[HostCell]
}

pub fn new(projects []Project, services Services) Host {
	state := chan HostState{cap: 1}
	state <- HostState{ projects: projects }
	return Host{ cell: arc.new(HostCell{ services: services, state: state }) }
}

pub fn (h &Host) clone() Host { return Host{ cell: h.cell.clone() } }

pub fn (mut h Host) drop() { h.cell.drop() }

fn (mut c HostCell) drop() {
	state := <-c.state
	for _, token in state.requests { token.cancel() }
	c.state.close()
}

pub fn (h &Host) project(window string) !Project {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	for p in state.projects { if p.window == window { return p.clone() } }
	return failure(.not_found, 'project is not open in window ${window}')
}

pub fn (h &Host) projects() []Project {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	return state.projects.clone()
}

pub fn (h &Host) require_trust(window string) ! {
	p := h.project(window) or { return err }
	if !p.trusted { return failure(.invalid, 'workspace is not trusted') }
}

pub fn (h &Host) begin_request(id u64) CancellationToken {
	cancel := new_cancellation_token()
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	if old := state.requests[id] { old.cancel() }
	state.requests[id] = cancel.clone()
	return cancel
}

pub fn (h &Host) end_request(id u64) {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	state.requests.delete(id)
	state.request_scopes.delete(id)
}

pub fn (h &Host) cancel_request(id u64) {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	if token := state.requests[id] { token.cancel() }
}

pub fn (h &Host) request_count() int {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	return state.requests.len
}

fn (h &Host) session(window string) ?CompletionSession {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	if s := state.completion[window] { return s.clone() }
	return none
}

fn (h &Host) clear_session(window string) {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	state.completion.delete(window)
}

fn (h &Host) save_session(window string, session CompletionSession) {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	state.completion[window] = session
}

fn (h &Host) update_incomplete(window string, asked []string, fresh []string) {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	if current := state.completion[window] {
		if current.incomplete == asked {
			mut next := current.clone()
			next.incomplete = fresh
			state.completion[window] = next
		}
	}
}

fn (h &Host) snapshot(window string, doc u64) !Snapshot {
	h.project(window.clone()) or { return err }
	return h.cell.get().services.snapshot(window, doc) or { return err }
}

fn (h &Host) version(window string, doc u64) !u32 {
	snap := h.snapshot(window, doc) or { return err }
	return snap.version
}

fn (h &Host) run(op Operation, call &Call, cancel &CancellationToken) !Reply {
	if cancel.is_cancelled() { return cancelled() }
	response := h.cell.get().services.run(op, call, cancel) or { return err }
	if cancel.is_cancelled() { return cancelled() }
	return response
}

fn (h &Host) query(op Operation, call Call) !Reply {
	token := new_cancellation_token()
	return h.run(op, &call, &token) or { return err }
}

fn (h &Host) answer(op Operation, call &Call, token &CancellationToken) Answer {
	r := h.run(op, call, token) or { return Answer{ failure: as_error(err) } }
	return Answer{ reply: r }
}

fn (h &Host) simple_answer(op Operation, call Call) Answer {
	token := new_cancellation_token()
	return h.answer(op, &call, &token)
}

fn (h &Host) warn(window string, message string) {
	h.cell.get().services.event('warning', window, message)
}

fn (h &Host) prepare_edit(window string, edit WorkspaceEdit) !WorkspaceEdit {
	r := h.query(.prepare_edit, Call{ window: window, edit: edit }) or { return err }
	return r.edit.clone()
}

fn (h &Host) request(op Operation, id u64, call Call) !Reply {
	h.require_trust(call.window.clone()) or { return err }
	cancel := h.begin_request(id)
	defer { h.end_request(id) }
	return h.run(op, &call, &cancel) or { return err }
}

pub fn plugin_providers(h &Host, window string, doc u64, kind ProviderKind) ?ProviderDocument {
	if !h.cell.get().services.available(kind) { return none }
	s := h.snapshot(window, doc) or { return none }
	return ProviderDocument{ path: s.path.clone(), language: s.language.clone(), version: u64(s.version), text: s.text.clone() }
}

fn plugin_worker(h Host, operation PluginOperation, call Call, cancel CancellationToken) !PluginReply {
	return h.cell.get().services.plugin(operation, &call, &cancel) or { return err }
}

// The native worker is joined. Its host, call and token are owned independently.
pub fn plugin_call(h &Host, operation PluginOperation, call Call, cancel &CancellationToken) ?PluginReply {
	worker := spawn plugin_worker(h.clone(), operation, call, cancel.clone())
	return worker.wait() or { return none }
}

fn (h &Host) optional_plugin(op PluginOperation, call Call) PluginReply {
	token := new_cancellation_token()
	return plugin_call(h, op, call, &token) or { PluginReply{} }
}

fn (h &Host) required_plugin(op PluginOperation, call Call, cancel &CancellationToken) !PluginReply {
	worker := spawn plugin_worker(h.clone(), op, call, cancel.clone())
	return worker.wait() or { return err }
}

pub fn position_document(h &Host, window string, doc u64, pos Pos) !u64 {
	h.project(window.clone()) or { return err }
	h.query(.refresh_injections, Call{ window: window.clone(), doc: doc }) or { return err }
	r := h.query(.injected_document, Call{ window: window, doc: doc, pos: pos }) or { return err }
	return r.doc
}

pub fn begin_position_request(h &Host, window string, request u64, doc u64, pos Pos) !(u64, CancellationToken) {
	h.require_trust(window.clone()) or { return err }
	cancel := h.begin_request(request)
	h.run(.refresh_injections, &Call{ window: window.clone(), doc: doc }, &cancel) or {
		h.end_request(request)
		return err
	}
	r := h.run(.injected_document, &Call{ window: window, doc: doc, pos: pos }, &cancel) or {
		h.end_request(request)
		return err
	}
	return r.doc, cancel
}

pub fn provider_server(server &Answer) !Reply {
	if e := server.failure {
		if e.kind in [.not_found, .unavailable] { return Reply{} }
		return e
	}
	return server.reply.clone()
}

pub struct NavigationFound implements IClone {
pub:
	targets []Location
}

fn no_document_version(_ string) ?u32 { return none }

fn answer_worker(h Host, op Operation, call Call, cancel CancellationToken) Answer {
	return h.answer(op, &call, &cancel)
}

struct GroupAnswer implements IClone {
	indices []int
	answer  Answer
}

fn implementation_worker(h Host, call Call, indices []int, cancel CancellationToken) GroupAnswer {
	return GroupAnswer{ indices: indices, answer: h.answer(.implementations, &call, &cancel) }
}

struct RequestScope implements IClone {
	window         string
	root           string
	requires_trust bool
}

// The native integration updates projects when a window changes roots or trust.
// Requests scoped by the source to that project are cancelled synchronously.
pub fn (h &Host) set_projects(projects []Project) {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	for id, scope in state.request_scopes {
		mut valid := false
		for project in projects {
			if project.window == scope.window && project.root == scope.root && (!scope.requires_trust || project.trusted) {
				valid = true
				break
			}
		}
		if !valid {
			if token := state.requests[id] { token.cancel() }
		}
	}
	state.projects = projects.clone()
}

fn (h &Host) begin_scoped_request(window string, id u64, requires_trust bool) !CancellationToken {
	mut state := <-h.cell.get().state
	defer { h.cell.get().state <- state }
	for project in state.projects {
		if project.window != window { continue }
		if requires_trust && !project.trusted {
			return failure(.invalid, 'workspace is not trusted')
		}
		if old := state.requests[id] { old.cancel() }
		cancel := new_cancellation_token()
		state.requests[id] = cancel.clone()
		state.request_scopes[id] = RequestScope{ window: window.clone(), root: project.root.clone(), requires_trust: requires_trust }
		return cancel
	}
	return failure(.not_found, 'project is not open in window ${window}')
}

pub fn (h &Host) begin_project_request(window string, id u64) !CancellationToken {
	return h.begin_scoped_request(window, id, true) or { return err }
}

pub fn (h &Host) begin_project_read_request(window string, id u64) !CancellationToken {
	return h.begin_scoped_request(window, id, false) or { return err }
}

fn (h &Host) project_read_request(op Operation, id u64, call Call) !Reply {
	cancel := h.begin_project_read_request(call.window.clone(), id) or { return err }
	defer { h.end_request(id) }
	return h.run(op, &call, &cancel) or { return err }
}
