module pluginsdk

import sdkhost

// This is the typed boundary of the unselected language_features::wasm sibling.
// The selected lib.rs export macros forward these exact records and the same
// retained plugin instance. An integration installs real conversion callbacks;
// every omitted callback fails explicitly (the protocol has no error case for
// most providers, so absence is an infallible-boundary panic).
pub struct LanguageFeatureApi[T] {
pub:
	format              fn (mut T, &Document, ?sdkhost.Range, &FormatOptions) ![]sdkhost.TextEdit = missing_format[T]
	signature_help      fn (mut T, &Document, sdkhost.Position) ?SignatureHelp                    = missing_signature_help[T]
	document_highlights fn (mut T, &Document, sdkhost.Position) []DocumentHighlight               = missing_document_highlights[T]
	document_links      fn (mut T, &Document) []DocumentLink                       = missing_document_links[T]
	code_lenses         fn (mut T, &Document) []CodeLens                           = missing_code_lenses[T]
	selection_ranges    fn (mut T, &Document, sdkhost.Position) []sdkhost.Range    = missing_selection_ranges[T]
	language_folding    fn (mut T, &Document) []FoldRange                          = missing_language_folding[T]
	colors              fn (mut T, &Document) []ColorInfo                          = missing_colors[T]
	color_presentations fn (mut T, &Document, &ColorInfo) []string                 = missing_color_presentations[T]
	document_symbols    fn (mut T, &Document) []DocumentSymbol                     = missing_document_symbols[T]
	implementation      fn (mut T, &Document, sdkhost.Position) []sdkhost.Location = missing_implementation[T]
	type_definition     fn (mut T, &Document, sdkhost.Position) []sdkhost.Location = missing_type_definition[T]
	gutter_actions      fn (mut T, &Document) []GutterAction                       = missing_gutter_actions[T]
	injections          fn (mut T, &Document) []Injection = missing_injections[T]
}

fn missing_format[T](mut _plugin T, _doc &Document, _range ?sdkhost.Range, _options &FormatOptions) ![]sdkhost.TextEdit {
	return sdkhost.WireError{ kind: .failed, message: 'unavailable imported engine: language_features::wasm::format' }
}

fn missing_signature_help[T](mut _plugin T, _doc &Document, _at sdkhost.Position) ?SignatureHelp {
	panic('unavailable imported engine: language_features::wasm::signature_help')
}

fn missing_document_highlights[T](mut _plugin T, _doc &Document, _at sdkhost.Position) []DocumentHighlight {
	panic('unavailable imported engine: language_features::wasm::document_highlights')
}

fn missing_document_links[T](mut _plugin T, _doc &Document) []DocumentLink {
	panic('unavailable imported engine: language_features::wasm::document_links')
}

fn missing_code_lenses[T](mut _plugin T, _doc &Document) []CodeLens {
	panic('unavailable imported engine: language_features::wasm::code_lenses')
}

fn missing_selection_ranges[T](mut _plugin T, _doc &Document, _at sdkhost.Position) []sdkhost.Range {
	panic('unavailable imported engine: language_features::wasm::selection_ranges')
}

fn missing_language_folding[T](mut _plugin T, _doc &Document) []FoldRange {
	panic('unavailable imported engine: language_features::wasm::folding')
}

fn missing_colors[T](mut _plugin T, _doc &Document) []ColorInfo {
	panic('unavailable imported engine: language_features::wasm::colors')
}

fn missing_color_presentations[T](mut _plugin T, _doc &Document, _color &ColorInfo) []string {
	panic('unavailable imported engine: language_features::wasm::color_presentations')
}

fn missing_document_symbols[T](mut _plugin T, _doc &Document) []DocumentSymbol {
	panic('unavailable imported engine: language_features::wasm::document_symbols')
}

fn missing_implementation[T](mut _plugin T, _doc &Document, _at sdkhost.Position) []sdkhost.Location {
	panic('unavailable imported engine: language_features::wasm::implementation')
}

fn missing_type_definition[T](mut _plugin T, _doc &Document, _at sdkhost.Position) []sdkhost.Location {
	panic('unavailable imported engine: language_features::wasm::type_definition')
}

fn missing_gutter_actions[T](mut _plugin T, _doc &Document) []GutterAction {
	panic('unavailable imported engine: language_features::wasm::gutter_actions')
}

fn missing_injections[T](mut _plugin T, _doc &Document) []Injection {
	panic('unavailable imported engine: language_features::wasm::injections')
}

pub fn (mut c Component[T]) format(doc &Document, range ?sdkhost.Range, options &FormatOptions) ![]sdkhost.TextEdit {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.format(mut c.instance[0], doc, range, options)!
}

pub fn (mut c Component[T]) signature_help(doc &Document, at sdkhost.Position) ?SignatureHelp {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.signature_help(mut c.instance[0], doc, at)
}

pub fn (mut c Component[T]) document_highlights(doc &Document, at sdkhost.Position) []DocumentHighlight {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.document_highlights(mut c.instance[0], doc, at)
}

pub fn (mut c Component[T]) document_links(doc &Document) []DocumentLink {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.document_links(mut c.instance[0], doc)
}

pub fn (mut c Component[T]) code_lenses(doc &Document) []CodeLens {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.code_lenses(mut c.instance[0], doc)
}

pub fn (mut c Component[T]) selection_ranges(doc &Document, at sdkhost.Position) []sdkhost.Range {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.selection_ranges(mut c.instance[0], doc, at)
}

pub fn (mut c Component[T]) language_folding(doc &Document) []FoldRange {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.language_folding(mut c.instance[0], doc)
}

pub fn (mut c Component[T]) colors(doc &Document) []ColorInfo {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.colors(mut c.instance[0], doc)
}

pub fn (mut c Component[T]) color_presentations(doc &Document, color &ColorInfo) []string {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.color_presentations(mut c.instance[0], doc, color)
}

pub fn (mut c Component[T]) document_symbols(doc &Document) []DocumentSymbol {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.document_symbols(mut c.instance[0], doc)
}

pub fn (mut c Component[T]) implementation(doc &Document, at sdkhost.Position) []sdkhost.Location {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.implementation(mut c.instance[0], doc, at)
}

pub fn (mut c Component[T]) type_definition(doc &Document, at sdkhost.Position) []sdkhost.Location {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.type_definition(mut c.instance[0], doc, at)
}

pub fn (mut c Component[T]) gutter_actions(doc &Document) []GutterAction {
	c.begin(.language_features)
	defer { c.finish() }
	return c.language_api.gutter_actions(mut c.instance[0], doc)
}

pub fn (mut c Component[T]) injections(doc &Document) []Injection {
	c.begin(.injections)
	defer { c.finish() }
	return c.language_api.injections(mut c.instance[0], doc)
}
