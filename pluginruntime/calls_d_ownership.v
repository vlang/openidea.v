module pluginruntime

import time
import pluginapi
import withost

pub fn (r &Runtime) has_run_anything() bool { return r.exports.run_anything }

pub fn (r &Runtime) has_run_target_validation() bool { return r.exports.run_target_validation }

pub fn (r &Runtime) has_syntax() bool { return r.exports.syntax }

fn (mut r Runtime) syntax_call(timeout time.Duration, request GuestRequest) !GuestResponse {
	if !r.exports.syntax { return missing_export('syntax-provider') }
	return r.call(Invocation{}, timeout, request) or { return err }
}

fn (mut r Runtime) provider_call(timeout time.Duration, request GuestRequest) !GuestResponse {
	if !r.exports.providers { return missing_export('providers') }
	return r.call(Invocation{}, timeout, request) or { return err }
}

fn (mut r Runtime) language_feature_call(timeout time.Duration, request GuestRequest) !GuestResponse {
	return r.language_feature_call_in(none, timeout, request) or { return err }
}

fn (mut r Runtime) language_feature_call_in(project ?string, timeout time.Duration, request GuestRequest) !GuestResponse {
	if !r.exports.language_features { return missing_export('language-features') }
	return r.call(Invocation{ workspace_root: project }, timeout, request) or { return err }
}

pub fn (mut r Runtime) run_anything_suggest(prefix &string, text &string, invocation Invocation, timeout time.Duration) ![]RunAnythingItem {
	if !r.exports.run_anything { return []RunAnythingItem{} }
	root := if v := invocation.workspace_root { to_ipc(&v) } else { '' }
	response := r.call(invocation, timeout, GuestRequest{ operation: .run_anything_suggest, iface: .run_anything, root: root, prefix: prefix.clone(), text: text.clone() }) or { return err }
	mut out := []RunAnythingItem{}
	for i in 0 .. min(response.run_anything.len, max_run_anything_items) {
		item := &response.run_anything[i]
		out << RunAnythingItem{ label: clip(item.label.clone(), max_title), detail: opt_clip(item.detail, max_title), line: opt_clip(item.line, 4096) }
	}
	return out
}

pub fn (mut r Runtime) run_anything_run(prefix &string, line &string, invocation Invocation, timeout time.Duration) !bool {
	if !r.exports.run_anything { return false }
	root := if v := invocation.workspace_root { to_ipc(&v) } else { '' }
	response := r.call(invocation, timeout, GuestRequest{ operation: .run_anything_run, iface: .run_anything, root: root, prefix: prefix.clone(), text: line.clone() }) or { return err }
	return response.claimed
}

fn utf16_len(text &string) u32 {
	mut count := u32(0)
	for c in text.runes() { count += if c > 0xffff { u32(2) } else { u32(1) } }
	return count
}

pub fn (mut r Runtime) run_configuration_complete(config &string, field &string, text &string, caret u32, invocation Invocation, timeout time.Duration) ![]RunConfigCompletion {
	if !r.exports.run_config_completion { return []RunConfigCompletion{} }
	root := if v := invocation.workspace_root { to_ipc(&v) } else { '' }
	response := r.call(invocation, timeout, GuestRequest{ operation: .run_configuration_complete, iface: .run_config_completion, root: root, name: config.clone(), field: field.clone(), text: text.clone(), caret: caret }) or { return err }
	length := utf16_len(text)
	mut out := []RunConfigCompletion{}
	for item in response.run_completions {
		if item.replace_start > item.replace_end || item.replace_end > length { continue }
		if out.len >= max_run_config_completions { break }
		insert := if v := item.insert { v.clone() } else { item.label.clone() }
		out << RunConfigCompletion{ insert: clip(insert, 4096), label: clip(item.label.clone(), max_title), detail: opt_clip(item.detail, max_title), replace_start: item.replace_start, replace_end: item.replace_end }
	}
	return out
}

pub fn (mut r Runtime) validate_run_target(root string, target string, launch RunTargetLaunch, timeout time.Duration) !Optional[string] {
	if !r.exports.run_target_validation { return Optional[string]{} }
	invocation := Invocation{ workspace_root: root.clone() }
	response := r.call(invocation, timeout, GuestRequest{ operation: .validate_run_target, iface: .run_target_validation, root: root, target: target, launch: launch }) or { return err }
	if failure := response.validation_error {
		return Optional[string]{ present: true, value: clip(failure.clone(), 4096) }
	}
	return Optional[string]{}
}

pub fn (mut r Runtime) run_configurations(root string, timeout time.Duration) ![]RunConfiguration {
	iface := if r.exports.execution_configurations {
		GuestInterface.execution_configurations
	} else if r.exports.launch_configurations {
		GuestInterface.launch_configurations
	} else if r.exports.run_configurations {
		GuestInterface.run_configurations
	} else {
		return missing_export('run-configurations')
	}
	response := r.call(Invocation{ workspace_root: root.clone() }, timeout, GuestRequest{ operation: .run_configurations, iface: iface, root: root }) or { return err }
	if response.configurations.len > 1000 { return invalid('too many run configurations') }
	mut out := []RunConfiguration{}
	for source in response.configurations {
		mut item := source.clone()
		if debugger := source.debugger {
			if debugger.kind == .other { item.debugger = none }
		}
		if iface != .execution_configurations { item.output_mode = .pipes }
		if iface == .run_configurations {
			item.env = []Pair{}
			item.debugger = none
		}
		out << item
	}
	return out
}

pub fn (mut r Runtime) select_tests(config string, tests [][]string, invocation Invocation, timeout time.Duration) !Optional[[]string] {
	if !r.exports.test_results { return missing_export('test-results') }
	response := r.call(invocation, timeout, GuestRequest{ operation: .select_tests, iface: .test_results, name: config, tests: tests }) or { return err }
	return response.optional_strings.clone()
}

pub fn (mut r Runtime) parse_test_results(config string, chunk string, invocation Invocation, timeout time.Duration) ![]TestEvent {
	if !r.exports.test_results { return missing_export('test-results') }
	response := r.call(invocation, timeout, GuestRequest{ operation: .parse_test_results, iface: .test_results, name: config, text: chunk }) or { return err }
	if response.test_events.len > 10000 { return invalid('too many test events') }
	mut out := []TestEvent{}
	for e in response.test_events { out << test_event_from_wit(&e) }
	return out
}

pub fn (mut r Runtime) syntax_highlights(language &string, text &string, timeout time.Duration) ![]SyntaxToken {
	response := r.syntax_call(timeout, GuestRequest{ operation: .syntax_highlights, iface: .syntax, name: language.clone(), text: text.clone() }) or { return err }
	mut out := []SyntaxToken{}
	for i in 0 .. min(response.syntax_tokens.len, max_syntax_items) {
		t := &response.syntax_tokens[i]
		out << SyntaxToken{ start: t.start, end: t.end, kind: clip(t.kind.clone(), 32) }
	}
	return out
}

pub fn (mut r Runtime) syntax_outline(language &string, text &string, timeout time.Duration) ![]SyntaxSymbol {
	response := r.syntax_call(timeout, GuestRequest{ operation: .syntax_outline, iface: .syntax, name: language.clone(), text: text.clone() }) or { return err }
	mut out := []SyntaxSymbol{}
	for i in 0 .. min(response.syntax_symbols.len, max_syntax_items) {
		t := &response.syntax_symbols[i]
		out << SyntaxSymbol{ name: clip(t.name.clone(), max_title), detail: opt_clip(t.detail, max_title), kind: clip(t.kind.clone(), 32), start: t.start, end: t.end, name_start: t.name_start, name_end: t.name_end, parent: t.parent }
	}
	return out
}

pub fn (mut r Runtime) syntax_folding(language &string, text &string, timeout time.Duration) ![]SyntaxFold {
	response := r.syntax_call(timeout, GuestRequest{ operation: .syntax_folding, iface: .syntax, name: language.clone(), text: text.clone() }) or { return err }
	mut out := []SyntaxFold{}
	for i in 0 .. min(response.syntax_folds.len, max_syntax_items) {
		t := &response.syntax_folds[i]
		out << SyntaxFold{ start_line: t.start_line, end_line: t.end_line, kind: clip(t.kind.clone(), 32) }
	}
	return out
}

pub fn (mut r Runtime) index_document(path &string, text &string, symbols &[]IndexSymbol, invocation Invocation) !Edges {
	if !r.exports.indexer { return missing_export('document-indexer') }
	response := r.call(invocation, r.limits.timeout, GuestRequest{ operation: .index_document, iface: .indexer, doc: ProviderDocument{ path: path.clone(), text: text.clone() }, symbols: symbols.clone() }) or { return err }
	mut out := Edges{ aliases: response.edges.aliases.clone() }
	for a in response.edges.definitions { out.definitions << anchor_from_wit(&a) }
	for a in response.edges.references { out.references << anchor_from_wit(&a) }
	for a in response.edges.markers { out.markers << anchor_from_wit(&a) }
	return out
}

pub fn (mut r Runtime) provide_completion(doc &ProviderDocument, at Position, trigger ?string, timeout time.Duration) ![]CompletionItem {
	list := r.provide_completion_list(doc, at, trigger, timeout) or { return err }
	return list.items.clone()
}

pub fn (mut r Runtime) provide_completion_list(doc &ProviderDocument, at Position, trigger ?string, timeout time.Duration) !CompletionList {
	iface := if r.exports.completion_list {
		GuestInterface.completion_list
	} else {
		GuestInterface.providers
	}
	if iface == .providers && !r.exports.providers { return missing_export('providers') }
	response := r.call(Invocation{}, timeout, GuestRequest{
		operation: if iface == .completion_list {
			.provide_completion_list
		} else {
			.provide_completion
		}
		iface:     iface
		doc:       doc_to_wit(doc)
		position:  at
		argument:  trigger
	}) or { return err }
	mut out := CompletionList{ incomplete: iface == .completion_list && response.incomplete }
	for i in 0 .. min(response.completions.len, max_provider_items) {
		out.items << completion_from_wit(&response.completions[i])
	}
	return out
}

pub fn (mut r Runtime) provide_inline_completion(doc &ProviderDocument, at Position, timeout time.Duration) !Optional[InlineSuggestion] {
	response := r.provider_call(timeout, GuestRequest{ operation: .provide_inline_completion, iface: .providers, doc: doc_to_wit(doc), position: at }) or { return err }
	if item := response.inline_suggestion {
		return Optional[InlineSuggestion]{ present: true, value: InlineSuggestion{ insert_text: clip(item.insert_text.clone(), 64 << 10), replace: item.replace } }
	}
	return Optional[InlineSuggestion]{}
}

pub fn (mut r Runtime) provide_code_actions(doc &ProviderDocument, selection Range, timeout time.Duration) ![]CodeAction {
	mut out := []CodeAction{}
	if r.exports.providers {
		response := r.provider_call(timeout, GuestRequest{ operation: .provide_code_actions, iface: .providers, doc: doc_to_wit(doc), range: selection }) or { return err }
		for i in 0 .. min(response.actions.len, max_provider_items) {
			out << code_action_from_wit(&response.actions[i])
		}
	}
	if r.exports.file_actions {
		response := r.call(Invocation{}, timeout, GuestRequest{ operation: .provide_code_actions, iface: .file_actions, doc: file_action_doc(doc), range: selection }) or { return err }
		for i in 0 .. min(response.actions.len, max_provider_items) {
			out << file_action_from_wit(&response.actions[i])
		}
	}
	if out.len == 0 && !r.exports.providers { return missing_export('providers') }
	return out
}

pub fn (mut r Runtime) resolve_code_action(doc &ProviderDocument, action &CodeAction, invocation Invocation, timeout time.Duration) !CodeAction {
	iface := if action.file_action { GuestInterface.file_actions } else { GuestInterface.providers }
	if action.file_action && !r.exports.file_actions { return missing_export('file-actions') }
	if !action.file_action && !r.exports.providers { return missing_export('providers') }
	response := r.call(Invocation{}, timeout, GuestRequest{
		operation:            .resolve_code_action
		iface:                iface
		doc:                  doc_to_wit(doc)
		action:               if action.file_action {
			file_action_to_wit(action)
		} else {
			code_action_to_wit(action)
		}
		action_prompt_client: invocation.client
	}) or { return err }
	check_guest(&response) or { return err }
	return if action.file_action {
		file_action_from_wit(&response.action)
	} else {
		code_action_from_wit(&response.action)
	}
}

pub fn (mut r Runtime) provide_definition(doc &ProviderDocument, at Position, timeout time.Duration) ![]Location {
	response := r.provider_call(timeout, GuestRequest{ operation: .provide_definition, iface: .providers, doc: doc_to_wit(doc), position: at }) or { return err }
	mut out := []Location{}
	for i in 0 .. min(response.locations.len, max_provider_items) {
		out << location_from_wit(&response.locations[i])
	}
	return out
}

pub fn (mut r Runtime) provide_line_markers(doc &ProviderDocument, timeout time.Duration) ![]LineMarker {
	response := r.provider_call(timeout, GuestRequest{ operation: .provide_line_markers, iface: .providers, doc: doc_to_wit(doc) }) or { return err }
	mut out := []LineMarker{}
	for i in 0 .. min(response.markers.len, max_provider_items) {
		m := &response.markers[i]
		out << LineMarker{ line: m.line, icon: opt_clip(m.icon, 256), tooltip: clip(m.tooltip.clone(), 1024), target: m.target }
	}
	return out
}

pub fn (mut r Runtime) provide_semantic_tokens(doc &ProviderDocument, timeout time.Duration) ![]SemanticToken {
	if !r.exports.semantic { return missing_export('semantic-tokens-provider') }
	response := r.call(Invocation{}, timeout, GuestRequest{ operation: .provide_semantic_tokens, iface: .semantic, doc: doc_to_wit(doc) }) or { return err }
	mut out := []SemanticToken{}
	for i in 0 .. min(response.semantic_tokens.len, max_semantic_tokens) {
		t := &response.semantic_tokens[i]
		out << SemanticToken{ range: t.range, kind: clip(t.kind.clone(), 32), modifiers: take_strings(&t.modifiers, max_token_modifiers, 32) }
	}
	return out
}

pub fn (mut r Runtime) provide_diagnostics(doc &ProviderDocument, timeout time.Duration) ![]withost.CoreDiagnostic {
	if !r.exports.diagnostics { return missing_export('diagnostics-provider') }
	response := r.call(Invocation{}, timeout, GuestRequest{ operation: .provide_diagnostics, iface: .diagnostics, doc: doc_to_wit(doc) }) or { return err }
	return withost.diagnostics_from_wit(response.diagnostics.clone(), &r.store.imports.plugin_id)
}

pub fn (mut r Runtime) provide_hover(doc &ProviderDocument, at Position, timeout time.Duration) !Optional[PluginHover] {
	if !r.exports.hover { return missing_export('hover-provider') }
	response := r.call(Invocation{}, timeout, GuestRequest{ operation: .provide_hover, iface: .hover, doc: doc_to_wit(doc), position: at }) or { return err }
	if hover := response.hover {
		if hover.markdown.trim_space() != '' {
			return Optional[PluginHover]{ present: true, value: PluginHover{ markdown: clip(hover.markdown.clone(), max_hover_bytes), range: hover.range } }
		}
	}
	return Optional[PluginHover]{}
}

pub fn (mut r Runtime) provide_inlay_hints(doc &ProviderDocument, range Range, timeout time.Duration) ![]PluginInlayHint {
	if !r.exports.inlay { return missing_export('inlay-hints-provider') }
	response := r.call(Invocation{}, timeout, GuestRequest{ operation: .provide_inlay_hints, iface: .inlay, doc: doc_to_wit(doc), range: range }) or { return err }
	mut out := []PluginInlayHint{}
	for h in response.inlay_hints {
		if h.label.trim_space() == '' { continue }
		if out.len >= max_provider_items { break }
		out << PluginInlayHint{ position: h.position, label: clip(h.label.clone(), 256), kind: clip(h.kind.clone(), 32), tooltip: opt_clip(h.tooltip, 1024), padding_left: h.padding_left, padding_right: h.padding_right }
	}
	return out
}

pub fn (mut r Runtime) activate() ! {
	mut capabilities := []string{}
	for capability in r.store.imports.granted {
		capabilities << withost.capability_name(&capability)
	}
	context := Context{ plugin_id: r.store.imports.plugin_id.clone(), plugin_version: r.version.clone(), api_version: api_version, capabilities: capabilities }
	response := r.call(Invocation{}, r.limits.timeout, GuestRequest{ operation: .activate, iface: .plugin, context: context }) or { return err }
	check_guest(&response) or { return err }
}

pub fn (mut r Runtime) run_command(id &string, arg ?string, invocation Invocation) !Optional[string] {
	response := r.call(invocation, r.limits.timeout, GuestRequest{ operation: .run_command, iface: .plugin, name: id.clone(), argument: arg, needs_invocation: true, interactive: true, user_invoked: true }) or { return err }
	check_guest(&response) or { return err }
	if text := response.optional_text {
		return Optional[string]{ present: true, value: text.clone() }
	}
	return Optional[string]{}
}

pub fn (mut r Runtime) render_view(view &string, viewport ?Viewport, invocation Invocation) !View {
	if !r.exports.views { return missing_export('view-provider') }
	bounded := if v := viewport {
		?Viewport(Viewport{
			first_row: v.first_row
			rows:      if v.rows > u32(max_table_rows) {
				u32(max_table_rows)
			} else {
				v.rows
			}
		})
	} else {
		?Viewport(none)
	}
	response := r.call(invocation, r.limits.timeout, GuestRequest{ operation: .render_view, iface: .views, name: view.clone(), viewport: bounded, needs_invocation: true }) or { return err }
	check_guest(&response) or { return err }
	return view_from_wit(&response.view)
}

pub fn (mut r Runtime) search(category &string, query &string, limit u32, invocation Invocation) !SearchPage {
	if !r.exports.search { return missing_export('search-provider') }
	response := r.call(invocation, 2 * time.second, GuestRequest{ operation: .search, iface: .search, name: category.clone(), text: query.clone(), limit: limit, needs_invocation: true }) or { return err }
	check_guest(&response) or { return err }
	if u64(response.search_page.items.len) > u64(limit) {
		return invalid('too many search results')
	}
	return response.search_page.clone()
}

pub fn (mut r Runtime) endpoints(invocation Invocation, timeout time.Duration) ![]Endpoint {
	if !r.exports.endpoints { return missing_export('endpoints-provider') }
	response := r.call(invocation, timeout, GuestRequest{ operation: .endpoints, iface: .endpoints, needs_invocation: true }) or { return err }
	check_guest(&response) or { return err }
	if response.endpoints.len > max_provider_items { return invalid('too many endpoints') }
	return response.endpoints.clone()
}

pub fn (mut r Runtime) service_detail(view &string, key &string, invocation Invocation) ![]ServiceTab {
	if !r.exports.details { return missing_export('detail-provider') }
	response := r.call(invocation, r.limits.timeout, GuestRequest{ operation: .service_detail, iface: .details, name: view.clone(), key: key.clone(), needs_invocation: true }) or { return err }
	check_guest(&response) or { return err }
	mut out := []ServiceTab{}
	for i in 0 .. min(response.tabs.len, max_service_tabs) {
		out << service_tab_from_wit(&response.tabs[i])
	}
	return out
}

pub fn (mut r Runtime) commit_check(check &string, draft pluginapi.CommitDraft, invocation Invocation) ![]CommitProblem {
	if !r.exports.commit_checks { return missing_export('commit-checker') }
	response := r.call(invocation, r.limits.timeout, GuestRequest{ operation: .commit_check, iface: .commit_checks, name: check.clone(), draft: draft, needs_invocation: true }) or { return err }
	check_guest(&response) or { return err }
	mut out := []CommitProblem{}
	for i in 0 .. min(response.commit_problems.len, max_commit_problems) {
		out << commit_problem_from_wit(&response.commit_problems[i])
	}
	return out
}

pub fn (mut r Runtime) view_event(view &string, event ViewEvent, invocation Invocation) ! {
	if !r.exports.views { return missing_export('view-provider') }
	user_invoked := event.kind != .message
	response := r.call(invocation, r.limits.timeout, GuestRequest{ operation: .view_event, iface: .views, name: view.clone(), view_event: event_to_wit_view(&event), needs_invocation: true, interactive: true, user_invoked: user_invoked }) or { return err }
	check_guest(&response) or { return err }
}

pub fn (mut r Runtime) handle_events(events []WorkbenchEvent, invocation Invocation) ! {
	mut converted := []WorkbenchEvent{}
	for i in 0 .. min(events.len, max_batch) { converted << event_to_wit(&events[i]) }
	_ = r.call(invocation, r.limits.timeout, GuestRequest{ operation: .handle_events, iface: .plugin, events: converted, needs_invocation: true, interactive: true }) or { return err }
}

pub fn (mut r Runtime) deactivate() {
	_ = r.call(Invocation{}, r.limits.timeout, GuestRequest{ operation: .deactivate, iface: .plugin }) or {
		eprintln('plugin ${r.store.imports.plugin_id}: deactivate failed: ${err.msg()}')
		return
	}
}

pub fn (mut r Runtime) mcp_call(tool &string, arguments &string, invocation Invocation) !string {
	if !r.exports.mcp { return missing_export('mcp-provider') }
	response := r.call(invocation, r.limits.timeout, GuestRequest{ operation: .mcp_call, iface: .mcp, name: tool.clone(), text: arguments.clone(), needs_invocation: true }) or { return err }
	check_guest(&response) or { return err }
	if response.text.len > 4 << 20 { return invalid('MCP result exceeds 4 MiB') }
	return response.text.clone()
}
