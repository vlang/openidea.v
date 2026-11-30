module pluginruntime

import time

pub fn (mut r Runtime) language_document_highlights(doc &ProviderDocument, at Position, timeout time.Duration) ![]Highlight {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_document_highlights, iface: .language_features, doc: doc_to_wit(doc), position: at }) or { return err }
	mut out := []Highlight{}
	for i in 0 .. min(response.highlights.len, 10000) {
		out << highlight_from(&response.highlights[i])
	}
	return out
}

pub fn (mut r Runtime) language_document_links(doc &ProviderDocument, timeout time.Duration) ![]DocumentLink {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_document_links, iface: .language_features, doc: doc_to_wit(doc) }) or { return err }
	mut out := []DocumentLink{}
	for i in 0 .. min(response.links.len, 10000) { out << document_link_from(&response.links[i]) }
	return out
}

pub fn (mut r Runtime) language_code_lenses(doc &ProviderDocument, timeout time.Duration) ![]CodeLens {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_code_lenses, iface: .language_features, doc: doc_to_wit(doc) }) or { return err }
	mut out := []CodeLens{}
	for i in 0 .. min(response.lenses.len, 10000) { out << code_lens_from(&response.lenses[i]) }
	return out
}

pub fn (mut r Runtime) language_selection_ranges(doc &ProviderDocument, at Position, timeout time.Duration) ![]Range {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_selection_ranges, iface: .language_features, doc: doc_to_wit(doc), position: at }) or { return err }
	mut out := []Range{}
	for i in 0 .. min(response.ranges.len, 10000) { out << response.ranges[i] }
	return out
}

pub fn (mut r Runtime) language_folding(doc &ProviderDocument, timeout time.Duration) ![]FoldRange {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_folding, iface: .language_features, doc: doc_to_wit(doc) }) or { return err }
	mut out := []FoldRange{}
	for i in 0 .. min(response.folds.len, 10000) { out << fold_range_from(&response.folds[i]) }
	return out
}

pub fn (mut r Runtime) language_colors(doc &ProviderDocument, timeout time.Duration) ![]ColorInfo {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_colors, iface: .language_features, doc: doc_to_wit(doc) }) or { return err }
	mut out := []ColorInfo{}
	for i in 0 .. min(response.colors.len, 10000) { out << color_info_from(&response.colors[i]) }
	return out
}

pub fn (mut r Runtime) language_document_symbols(doc &ProviderDocument, timeout time.Duration) ![]DocumentSymbol {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_document_symbols, iface: .language_features, doc: doc_to_wit(doc) }) or { return err }
	mut out := []DocumentSymbol{}
	for i in 0 .. min(response.symbols.len, 10000) {
		out << document_symbol_from(&response.symbols[i])
	}
	return out
}

pub fn (mut r Runtime) language_implementation(doc &ProviderDocument, at Position, timeout time.Duration) ![]Location {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_implementation, iface: .language_features, doc: doc_to_wit(doc), position: at }) or { return err }
	mut out := []Location{}
	for i in 0 .. min(response.locations.len, 10000) {
		out << location_from_wit(&response.locations[i])
	}
	return out
}

pub fn (mut r Runtime) language_type_definition(doc &ProviderDocument, at Position, timeout time.Duration) ![]Location {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_type_definition, iface: .language_features, doc: doc_to_wit(doc), position: at }) or { return err }
	mut out := []Location{}
	for i in 0 .. min(response.locations.len, 10000) {
		out << location_from_wit(&response.locations[i])
	}
	return out
}

pub fn (mut r Runtime) language_gutter_actions(doc &ProviderDocument, project ?string, timeout time.Duration) ![]GutterAction {
	response := r.language_feature_call_in(project, timeout, GuestRequest{ operation: .language_gutter_actions, iface: .language_features, doc: doc_to_wit(doc) }) or { return err }
	mut out := []GutterAction{}
	for i in 0 .. min(response.gutter_actions.len, 10000) {
		out << gutter_action_from(&response.gutter_actions[i])
	}
	return out
}

pub fn (mut r Runtime) language_format(doc &ProviderDocument, range ?Range, options FormatOptions, timeout time.Duration) ![]TextEdit {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_format, iface: .language_features, doc: doc_to_wit(doc), range: range, options: options }) or { return err }
	check_guest(&response) or { return err }
	mut out := []TextEdit{}
	for i in 0 .. min(response.edits.len, 10000) { out << edit_from_wit(&response.edits[i]) }
	return out
}

pub fn (mut r Runtime) language_signature_help(doc &ProviderDocument, at Position, timeout time.Duration) !Optional[SignatureHelp] {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_signature_help, iface: .language_features, doc: doc_to_wit(doc), position: at }) or { return err }
	if help := response.signature_help {
		return Optional[SignatureHelp]{ present: true, value: signature_help_from(&help) }
	}
	return Optional[SignatureHelp]{}
}

pub fn (mut r Runtime) language_color_presentations(doc &ProviderDocument, color ColorInfo, timeout time.Duration) ![]string {
	response := r.language_feature_call(timeout, GuestRequest{ operation: .language_color_presentations, iface: .language_features, doc: doc_to_wit(doc), color: color }) or { return err }
	return take_strings(&response.strings, 10000, 65536)
}

pub fn (mut r Runtime) language_hover_actions(doc &ProviderDocument, project ?string, timeout time.Duration) ![]HoverAction {
	if !r.exports.hover_actions { return missing_export('hover-actions') }
	response := r.call(Invocation{ workspace_root: project }, timeout, GuestRequest{ operation: .language_hover_actions, iface: .hover_actions, doc: doc_to_wit(doc) }) or { return err }
	mut out := []HoverAction{}
	for i in 0 .. min(response.hover_actions.len, 10000) {
		out << hover_action_from(&response.hover_actions[i])
	}
	return out
}

pub fn (mut r Runtime) provide_injections(doc &ProviderDocument, timeout time.Duration) ![]Injection {
	if !r.exports.injections { return missing_export('injections') }
	response := r.call(Invocation{}, timeout, GuestRequest{ operation: .provide_injections, iface: .injections, doc: doc_to_wit(doc) }) or { return err }
	mut out := []Injection{}
	for i in 0 .. min(response.injections.len, 10000) {
		v := &response.injections[i]
		out << Injection{ range: v.range, language: clip(v.language.clone(), 64) }
	}
	return out
}
