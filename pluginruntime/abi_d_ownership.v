module pluginruntime

import withost

pub enum CallKind {
	activate
	deactivate
	run_command
	render_view
	search
	endpoints
	service_detail
	commit_check
	view_event
	handle_events
	run_anything_suggest
	run_anything_run
	run_configuration_complete
	validate_run_target
	execution_configurations
	launch_configurations
	run_configurations
	select_tests
	parse_test_results
	syntax_highlights
	syntax_outline
	syntax_folding
	index_document
	completion_list
	completion
	inline_completion
	code_actions
	file_actions
	resolve_code_action
	resolve_file_action
	definition
	line_markers
	semantic_tokens
	diagnostics
	hover
	inlay_hints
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
	injections
	mcp_call
}

pub struct CallRequest implements IClone {
pub mut:
	kind                CallKind
	export_handle       u64
	name                string
	text                string
	value               ?string
	prefix              string
	field               string
	caret               u32
	limit               u32
	position            WitPosition
	range               ?WitRange
	document            WitDocument
	index_document      WitIndexDocument
	context             Context
	launch              RunTargetLaunch
	config              string
	tests               [][]string
	viewport            ?Viewport
	draft               withost.CommitDraft
	view_event          ViewEvent
	events              []WitEvent
	action              WitCodeAction
	format_options      FormatOptions
	color               WitColorInfo
	invocation_resource ?u32
	root                string
}

pub struct GuestReply implements IClone {
pub mut:
	trap                ?Trap
	guest_error         ?GuestError
	text                ?string
	string_value        string
	strings             ?[]string
	claimed             bool
	invalid_message     ?string
	run_anything        []RunAnythingItem
	run_completions     []WitRunConfigCompletion
	run_configurations  []RunConfiguration
	test_events         []WitTestEvent
	tokens              []SyntaxToken
	symbols             []SyntaxSymbol
	folds               []SyntaxFold
	edges               WitEdges
	completions         []WitCompletionItem
	incomplete          bool
	inline_suggestion   ?WitInlineSuggestion
	actions             []WitCodeAction
	action              WitCodeAction
	locations           []WitLocation
	line_markers        []WitLineMarker
	semantic_tokens     []WitSemanticToken
	diagnostics         []withost.Diagnostic
	hover               ?WitHover
	inlay_hints         []WitInlayHint
	view                View
	search_items        []WitSearchItem
	has_more            bool
	endpoints           []WitEndpoint
	tabs                []ServiceTab
	problems            []WitCommitProblem
	edits               []WitTextEdit
	signature_help      ?SignatureHelp
	highlights          []WitHighlight
	links               []WitDocumentLink
	lenses              []WitCodeLens
	ranges              []WitRange
	fold_ranges         []FoldRange
	colors              []WitColorInfo
	color_presentations []string
	document_symbols    []WitDocumentSymbol
	gutter_actions      []GutterAction
	hover_actions       []HoverAction
	injections          []WitInjection
}
