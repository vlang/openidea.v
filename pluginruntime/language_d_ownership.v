module pluginruntime

import time
import withost

fn diagnostics_from_wit(items &[]withost.Diagnostic, source &string) []withost.CoreDiagnostic {
	return withost.diagnostics_from_wit(items.clone(), source)
}

fn (mut runtime Runtime) language_feature_call(timeout time.Duration, request CallRequest) !GuestReply {
	return runtime.language_feature_call_in(none, timeout, request) or { return err }
}

fn (mut runtime Runtime) language_feature_call_in(project ?string, timeout time.Duration, request CallRequest) !GuestReply {
	runtime.require_export('language-features') or { return err }
	invocation := withost.Invocation{ workspace_root: clone_optional_string(project) }
	return runtime.call(invocation, timeout, request, CallOptions{}) or { return err }
}

pub fn (mut runtime Runtime) language_format(doc &ProviderDocument, range ?Range, options FormatOptions, timeout time.Duration) ![]TextEdit {
	converted := if r := range { ?WitRange(range_to_wit(r)) } else { ?WitRange(none) }
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_format, document: doc_to_wit(doc), range: converted, format_options: options }) or { return err }
	reply.check_guest() or { return err }
	mut edits := []TextEdit{}
	for edit in reply.edits[..min(reply.edits.len, 10000)] { edits << edit_from_wit(edit.clone()) }
	return edits
}

pub fn (mut runtime Runtime) language_signature_help(doc &ProviderDocument, at Pos, timeout time.Duration) !SignatureHelpResult {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_signature_help, document: doc_to_wit(doc), position: pos_to_wit(at) }) or { return err }
	if value := reply.signature_help {
		return SignatureHelpResult{ present: true, value: signature_help_from(value.clone()) }
	}
	return SignatureHelpResult{}
}

pub fn (mut runtime Runtime) language_document_highlights(doc &ProviderDocument, at Pos, timeout time.Duration) ![]Highlight {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_document_highlights, document: doc_to_wit(doc), position: pos_to_wit(at) }) or { return err }
	mut out := []Highlight{}
	for value in reply.highlights[..min(reply.highlights.len, 10000)] {
		out << highlight_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_document_links(doc &ProviderDocument, timeout time.Duration) ![]DocumentLink {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_document_links, document: doc_to_wit(doc) }) or { return err }
	mut out := []DocumentLink{}
	for value in reply.links[..min(reply.links.len, 10000)] {
		out << document_link_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_code_lenses(doc &ProviderDocument, timeout time.Duration) ![]CodeLens {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_code_lenses, document: doc_to_wit(doc) }) or { return err }
	mut out := []CodeLens{}
	for value in reply.lenses[..min(reply.lenses.len, 10000)] {
		out << code_lens_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_selection_ranges(doc &ProviderDocument, at Pos, timeout time.Duration) ![]Range {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_selection_ranges, document: doc_to_wit(doc), position: pos_to_wit(at) }) or { return err }
	mut out := []Range{}
	for value in reply.ranges[..min(reply.ranges.len, 10000)] {
		out << range_from_wit(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_folding(doc &ProviderDocument, timeout time.Duration) ![]FoldRange {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_folding, document: doc_to_wit(doc) }) or { return err }
	mut out := []FoldRange{}
	for value in reply.fold_ranges[..min(reply.fold_ranges.len, 10000)] {
		out << fold_range_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_colors(doc &ProviderDocument, timeout time.Duration) ![]ColorInfo {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_colors, document: doc_to_wit(doc) }) or { return err }
	mut out := []ColorInfo{}
	for value in reply.colors[..min(reply.colors.len, 10000)] {
		out << color_info_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_document_symbols(doc &ProviderDocument, timeout time.Duration) ![]DocumentSymbol {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_document_symbols, document: doc_to_wit(doc) }) or { return err }
	mut out := []DocumentSymbol{}
	for value in reply.document_symbols[..min(reply.document_symbols.len, 10000)] {
		out << document_symbol_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_implementation(doc &ProviderDocument, at Pos, timeout time.Duration) ![]Location {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_implementation, document: doc_to_wit(doc), position: pos_to_wit(at) }) or { return err }
	mut out := []Location{}
	for value in reply.locations[..min(reply.locations.len, 10000)] {
		out << location_from_wit(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_type_definition(doc &ProviderDocument, at Pos, timeout time.Duration) ![]Location {
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_type_definition, document: doc_to_wit(doc), position: pos_to_wit(at) }) or { return err }
	mut out := []Location{}
	for value in reply.locations[..min(reply.locations.len, 10000)] {
		out << location_from_wit(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_color_presentations(doc &ProviderDocument, color ColorInfo, timeout time.Duration) ![]string {
	converted := WitColorInfo{ range: range_to_wit(color.range), red: color.red, green: color.green, blue: color.blue, alpha: color.alpha }
	reply := runtime.language_feature_call(timeout, CallRequest{ kind: .language_color_presentations, document: doc_to_wit(doc), color: converted }) or { return err }
	mut out := []string{}
	for value in reply.color_presentations[..min(reply.color_presentations.len, 10000)] {
		out << clip(value.clone(), 65536)
	}
	return out
}

pub fn (mut runtime Runtime) language_gutter_actions(doc &ProviderDocument, project ?string, timeout time.Duration) ![]GutterAction {
	reply := runtime.language_feature_call_in(project, timeout, CallRequest{ kind: .language_gutter_actions, document: doc_to_wit(doc) }) or { return err }
	mut out := []GutterAction{}
	for value in reply.gutter_actions[..min(reply.gutter_actions.len, 10000)] {
		out << gutter_action_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) language_hover_actions(doc &ProviderDocument, project ?string, timeout time.Duration) ![]HoverAction {
	runtime.require_export('hover-actions') or { return err }
	invocation := withost.Invocation{ workspace_root: clone_optional_string(project) }
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .language_hover_actions, document: doc_to_wit(doc) }, CallOptions{}) or { return err }
	mut out := []HoverAction{}
	for value in reply.hover_actions[..min(reply.hover_actions.len, 10000)] {
		out << hover_action_from(value.clone())
	}
	return out
}

pub fn (mut runtime Runtime) provide_injections(doc &ProviderDocument, timeout time.Duration) ![]Injection {
	runtime.require_export('injections') or { return err }
	reply := runtime.call(withost.Invocation{}, timeout, CallRequest{ kind: .injections, document: doc_to_wit(doc) }, CallOptions{}) or { return err }
	mut out := []Injection{}
	for value in reply.injections[..min(reply.injections.len, 10000)] {
		out << Injection{ range: range_from_wit(value.range), language: clip(value.language.clone(), 64) }
	}
	return out
}
