// Typed generated-ABI replacement. The backend exchanges canonical native DTOs.
module pluginruntime

import pluginapi
import withost

pub enum GuestOperation {
	run_anything_suggest
	run_anything_run
	run_configuration_complete
	validate_run_target
	run_configurations
	select_tests
	parse_test_results
	syntax_highlights
	syntax_outline
	syntax_folding
	index_document
	provide_completion
	provide_completion_list
	provide_inline_completion
	provide_code_actions
	resolve_code_action
	provide_definition
	provide_line_markers
	provide_semantic_tokens
	provide_diagnostics
	provide_hover
	provide_inlay_hints
	activate
	run_command
	render_view
	search
	endpoints
	service_detail
	commit_check
	view_event
	handle_events
	deactivate
	language_format
	language_signature_help
	language_document_highlights
	language_document_links
	language_code_lenses
	language_selection_ranges
	language_folding
	language_colors
	language_color_presentations
	language_document_symbols
	language_implementation
	language_type_definition
	language_gutter_actions
	language_hover_actions
	provide_injections
	mcp_call
}

pub enum GuestInterface {
	plugin
	run_target_validation
	run_anything
	run_config_completion
	language_features
	injections
	syntax
	providers
	indexer
	file_actions
	views
	semantic
	details
	diagnostics
	hover
	commit_checks
	inlay
	endpoints
	search
	hover_actions
	completion_list
	run_configurations
	launch_configurations
	execution_configurations
	test_results
	mcp
}

pub struct GuestRequest implements IClone {
pub mut:
	operation            GuestOperation
	iface                GuestInterface
	doc                  ProviderDocument
	position             Position
	range                ?Range
	options              FormatOptions
	color                ColorInfo
	name                 string
	prefix               string
	field                string
	text                 string
	argument             ?string
	root                 string
	target               string
	launch               RunTargetLaunch
	tests                [][]string
	symbols              []IndexSymbol
	action               CodeAction
	viewport             ?Viewport
	limit                u32
	key                  string
	draft                pluginapi.CommitDraft
	view_event           ViewEvent
	events               []WorkbenchEvent
	context              Context
	caret                u32
	interactive          bool
	user_invoked         bool
	action_prompt_client ?string
	needs_invocation     bool
	invocation_resource  withost.Resource
}

pub struct GuestResponse implements IClone {
pub mut:
	guest_error       ?GuestError
	claimed           bool
	validation_error  ?string
	optional_text     ?string
	text              string
	optional_strings  Optional[[]string]
	run_anything      []RunAnythingItem
	run_completions   []RunConfigCompletion
	configurations    []RunConfiguration
	test_events       []TestEvent
	syntax_tokens     []SyntaxToken
	syntax_symbols    []SyntaxSymbol
	syntax_folds      []SyntaxFold
	edges             Edges
	completions       []CompletionItem
	incomplete        bool
	inline_suggestion ?InlineSuggestion
	actions           []CodeAction
	action            CodeAction
	locations         []Location
	markers           []LineMarker
	semantic_tokens   []SemanticToken
	diagnostics       []withost.Diagnostic
	hover             ?PluginHover
	inlay_hints       []PluginInlayHint
	view              View
	search_page       SearchPage
	endpoints         []Endpoint
	tabs              []ServiceTab
	commit_problems   []CommitProblem
	edits             []TextEdit
	signature_help    ?SignatureHelp
	highlights        []Highlight
	links             []DocumentLink
	lenses            []CodeLens
	ranges            []Range
	folds             []FoldRange
	colors            []ColorInfo
	strings           []string
	symbols           []DocumentSymbol
	gutter_actions    []GutterAction
	hover_actions     []HoverAction
	injections        []Injection
}

pub interface GuestInstance {
	exports() Exports
	set_fuel(fuel u64) !
	set_epoch_deadline(ticks u64) !
	call(request GuestRequest, mut data StoreData) !GuestResponse
	close()
}

// A zero-resource terminal state used only after Runtime.drop has closed its guest.
struct ClosedGuest {}

fn (g ClosedGuest) exports() Exports { return Exports{ plugin: false } }

fn (g ClosedGuest) set_fuel(_fuel u64) ! { return error('plugin instance is closed') }

fn (g ClosedGuest) set_epoch_deadline(_ticks u64) ! { return error('plugin instance is closed') }

fn (g ClosedGuest) call(_request GuestRequest, mut _store StoreData) !GuestResponse {
	return error('plugin instance is closed')
}

fn (g ClosedGuest) close() {}
