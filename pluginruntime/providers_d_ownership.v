module pluginruntime

import withost
import time

fn (mut runtime Runtime) syntax_call(timeout time.Duration, request CallRequest) !GuestReply {
	runtime.require_export('syntax-provider') or { return err }
	return runtime.call(withost.Invocation{}, timeout, request, CallOptions{}) or { return err }
}

pub fn (mut runtime Runtime) syntax_highlights(language &string, text &string, timeout time.Duration) ![]SyntaxToken {
	reply := runtime.syntax_call(timeout, CallRequest{ kind: .syntax_highlights, name: language.clone(), text: text.clone() }) or { return err }
	mut out := []SyntaxToken{}
	for t in reply.tokens[..min(reply.tokens.len, max_syntax_items)] {
		out << SyntaxToken{ start: t.start, end: t.end, kind: clip(t.kind.clone(), 32) }
	}
	return out
}

pub fn (mut runtime Runtime) syntax_outline(language &string, text &string, timeout time.Duration) ![]SyntaxSymbol {
	reply := runtime.syntax_call(timeout, CallRequest{ kind: .syntax_outline, name: language.clone(), text: text.clone() }) or { return err }
	mut out := []SyntaxSymbol{}
	for s in reply.symbols[..min(reply.symbols.len, max_syntax_items)] {
		out << SyntaxSymbol{ name: clip(s.name.clone(), max_title), detail: opt_clip(clone_optional_string(s.detail), max_title), kind: clip(s.kind.clone(), 32), start: s.start, end: s.end, name_start: s.name_start, name_end: s.name_end, parent: s.parent }
	}
	return out
}

pub fn (mut runtime Runtime) syntax_folding(language &string, text &string, timeout time.Duration) ![]SyntaxFold {
	reply := runtime.syntax_call(timeout, CallRequest{ kind: .syntax_folding, name: language.clone(), text: text.clone() }) or { return err }
	mut out := []SyntaxFold{}
	for f in reply.folds[..min(reply.folds.len, max_syntax_items)] {
		out << SyntaxFold{ start_line: f.start_line, end_line: f.end_line, kind: clip(f.kind.clone(), 32) }
	}
	return out
}

fn anchor(value WitAnchor) Anchor {
	return Anchor{ key: value.key, range: range_from_wit(value.range) }
}

pub fn (mut runtime Runtime) index_document(path &string, text &string, symbols &[]IndexSymbol, invocation withost.Invocation) !Edges {
	runtime.require_export('document-indexer') or { return err }
	mut converted := []WitIndexSymbol{}
	for symbol in *symbols {
		converted << WitIndexSymbol{ name: symbol.name.clone(), kind: symbol.kind.clone(), container: clone_optional_string(symbol.container), range: range_to_wit(symbol.range) }
	}
	document := WitIndexDocument{ path: path.clone(), text: text.clone(), symbols: converted }
	reply := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .index_document, index_document: document }, CallOptions{}) or { return err }
	mut definitions := []Anchor{}
	mut references := []Anchor{}
	mut markers := []Anchor{}
	for a in reply.edges.definitions { definitions << anchor(a.clone()) }
	for a in reply.edges.references { references << anchor(a.clone()) }
	for a in reply.edges.markers { markers << anchor(a.clone()) }
	return Edges{ definitions: definitions, references: references, aliases: reply.edges.aliases.clone(), markers: markers }
}

fn (mut runtime Runtime) provider_call(timeout time.Duration, request CallRequest) !GuestReply {
	runtime.require_export('providers') or { return err }
	return runtime.call(withost.Invocation{}, timeout, request, CallOptions{}) or { return err }
}

fn completion_from_wit(item &WitCompletionItem) CompletionItem {
	mut edits := []TextEdit{}
	for edit in item.additional_edits[..min(item.additional_edits.len, max_additional_edits)] {
		edits << edit_from_wit(edit.clone())
	}
	replace := if range := item.replace { ?Range(range_from_wit(range)) } else { ?Range(none) }
	return CompletionItem{ label: clip(item.label.clone(), max_title), detail: opt_clip(clone_optional_string(item.detail), max_title), kind: opt_clip(clone_optional_string(item.kind), 32), insert_text: clip(item.insert_text.clone(), 64 << 10), snippet: item.snippet, replace: replace, sort_text: opt_clip(clone_optional_string(item.sort_text), 64), filter_text: opt_clip(clone_optional_string(item.filter_text), max_title), documentation: opt_clip(clone_optional_string(item.documentation), 16 << 10), additional_edits: edits }
}

pub fn (mut runtime Runtime) provide_completion(doc &ProviderDocument, at Pos, trigger ?string, timeout time.Duration) ![]CompletionItem {
	list := runtime.provide_completion_list(doc, at, trigger, timeout) or { return err }
	return list.items.clone()
}

pub fn (mut runtime Runtime) provide_completion_list(doc &ProviderDocument, at Pos, trigger ?string, timeout time.Duration) !CompletionList {
	new_api := runtime.exports.has('completion-list-provider')
	request := CallRequest{
		kind:     if new_api {
			CallKind.completion_list
		} else {
			CallKind.completion
		}
		document: doc_to_wit(doc)
		position: pos_to_wit(at)
		value:    clone_optional_string(trigger)
	}
	reply := if new_api {
		runtime.call(withost.Invocation{}, timeout, request, CallOptions{}) or { return err }
	} else {
		runtime.provider_call(timeout, request) or { return err }
	}
	mut items := []CompletionItem{}
	for item in reply.completions[..min(reply.completions.len, max_provider_items)] {
		items << completion_from_wit(&item)
	}
	return CompletionList{ items: items, incomplete: new_api && reply.incomplete }
}

pub fn (mut runtime Runtime) provide_inline_completion(doc &ProviderDocument, at Pos, timeout time.Duration) !InlineResult {
	reply := runtime.provider_call(timeout, CallRequest{ kind: .inline_completion, document: doc_to_wit(doc), position: pos_to_wit(at) }) or { return err }
	if suggestion := reply.inline_suggestion {
		replace := if range := suggestion.replace {
			?Range(range_from_wit(range))
		} else {
			?Range(none)
		}
		return InlineResult{ present: true, value: InlineSuggestion{ insert_text: clip(suggestion.insert_text.clone(), 64 << 10), replace: replace } }
	}
	return InlineResult{}
}

pub fn (mut runtime Runtime) provide_code_actions(doc &ProviderDocument, selection Range, timeout time.Duration) ![]CodeAction {
	mut actions := []CodeAction{}
	if runtime.exports.has('providers') {
		reply := runtime.provider_call(timeout, CallRequest{ kind: .code_actions, document: doc_to_wit(doc), range: range_to_wit(selection) }) or { return err }
		for action in reply.actions[..min(reply.actions.len, max_provider_items)] {
			actions << code_action_from_wit(action.clone())
		}
	}
	if runtime.exports.has('file-actions') {
		reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .file_actions, document: file_action_doc(doc), range: range_to_wit(selection) }, CallOptions{}) or { return err }
		for action in reply.actions[..min(reply.actions.len, max_provider_items)] {
			actions << file_action_from_wit(action.clone())
		}
	}
	if actions.len == 0 && !runtime.exports.has('providers') { return missing_export('providers') }
	return actions
}

pub fn (mut runtime Runtime) resolve_code_action(doc &ProviderDocument, action &CodeAction, invocation withost.Invocation, timeout time.Duration) !CodeAction {
	if action.file_action {
		runtime.require_export('file-actions') or { return err }
		reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .resolve_file_action, document: file_action_doc(doc), action: file_action_to_wit(action) }, CallOptions{ action_prompt_client: clone_optional_string(invocation.client) }) or { return err }
		reply.check_guest() or { return err }
		return file_action_from_wit(reply.action.clone())
	}
	runtime.require_export('providers') or { return err }
	reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .resolve_code_action, document: doc_to_wit(doc), action: code_action_to_wit(action) }, CallOptions{ action_prompt_client: clone_optional_string(invocation.client) }) or { return err }
	reply.check_guest() or { return err }
	return code_action_from_wit(reply.action.clone())
}

pub fn (mut runtime Runtime) provide_definition(doc &ProviderDocument, at Pos, timeout time.Duration) ![]Location {
	reply := runtime.provider_call(timeout, CallRequest{ kind: .definition, document: doc_to_wit(doc), position: pos_to_wit(at) }) or { return err }
	mut locations := []Location{}
	for location in reply.locations[..min(reply.locations.len, max_provider_items)] {
		locations << location_from_wit(location.clone())
	}
	return locations
}

pub fn (mut runtime Runtime) provide_line_markers(doc &ProviderDocument, timeout time.Duration) ![]LineMarker {
	reply := runtime.provider_call(timeout, CallRequest{ kind: .line_markers, document: doc_to_wit(doc) }) or { return err }
	mut markers := []LineMarker{}
	for marker in reply.line_markers[..min(reply.line_markers.len, max_provider_items)] {
		target := if location := marker.target {
			?Location(location_from_wit(location.clone()))
		} else {
			?Location(none)
		}
		markers << LineMarker{ line: marker.line, icon: opt_clip(clone_optional_string(marker.icon), 256), tooltip: clip(marker.tooltip.clone(), 1024), target: target }
	}
	return markers
}

pub fn (mut runtime Runtime) provide_semantic_tokens(doc &ProviderDocument, timeout time.Duration) ![]SemanticToken {
	runtime.require_export('semantic-tokens-provider') or { return err }
	reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .semantic_tokens, document: doc_to_wit(doc) }, CallOptions{}) or { return err }
	mut tokens := []SemanticToken{}
	for token in reply.semantic_tokens[..min(reply.semantic_tokens.len, max_semantic_tokens)] {
		mut modifiers := []string{}
		for modifier in token.modifiers[..min(token.modifiers.len, max_token_modifiers)] {
			modifiers << clip(modifier.clone(), 32)
		}
		tokens << SemanticToken{ range: range_from_wit(token.range), kind: clip(token.kind.clone(), 32), modifiers: modifiers }
	}
	return tokens
}

pub fn (mut runtime Runtime) provide_diagnostics(doc &ProviderDocument, timeout time.Duration) ![]withost.CoreDiagnostic {
	runtime.require_export('diagnostics-provider') or { return err }
	reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .diagnostics, document: doc_to_wit(doc) }, CallOptions{}) or { return err }
	return diagnostics_from_wit(&reply.diagnostics, &runtime.store.host.plugin_id)
}

pub fn (mut runtime Runtime) provide_hover(doc &ProviderDocument, at Pos, timeout time.Duration) !HoverResult {
	runtime.require_export('hover-provider') or { return err }
	reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .hover, document: doc_to_wit(doc), position: pos_to_wit(at) }, CallOptions{}) or { return err }
	if hover := reply.hover {
		if hover.markdown.trim_space().len == 0 { return HoverResult{} }
		range := if r := hover.range { ?Range(range_from_wit(r)) } else { ?Range(none) }
		return HoverResult{ present: true, value: PluginHover{ markdown: clip(hover.markdown.clone(), max_hover_bytes), range: range } }
	}
	return HoverResult{}
}

pub fn (mut runtime Runtime) provide_inlay_hints(doc &ProviderDocument, range Range, timeout time.Duration) ![]PluginInlayHint {
	runtime.require_export('inlay-hints-provider') or { return err }
	reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .inlay_hints, document: doc_to_wit(doc), range: range_to_wit(range) }, CallOptions{}) or { return err }
	mut hints := []PluginInlayHint{}
	for hint in reply.inlay_hints {
		if hint.label.trim_space().len == 0 { continue }
		if hints.len >= max_provider_items { break }
		hints << PluginInlayHint{ position: Pos{ line: hint.position.line, col: hint.position.character }, label: clip(hint.label.clone(), 256), kind: clip(hint.kind.clone(), 32), tooltip: opt_clip(clone_optional_string(hint.tooltip), 1024), padding_left: hint.padding_left, padding_right: hint.padding_right }
	}
	return hints
}
