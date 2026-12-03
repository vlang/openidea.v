module pluginsdk

import sdkhost

pub fn (mut c Component[T]) completion(d &Document, pos sdkhost.Position, trigger &sdkhost.MaybeString) []WireCompletionItem {
	c.begin(.providers)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].completion(&document, at(pos), trigger)
	mut output := []WireCompletionItem{cap: result.len}
	for item in result { output << completion_item_out(&item) }
	return output
}

pub fn (mut c Component[T]) completion_list(d &Document, pos sdkhost.Position, trigger &sdkhost.MaybeString) WireCompletionList {
	c.begin(.completion_list)
	defer { c.finish() }
	document := doc(d)
	list := c.instance[0].completion_list(&document, at(pos), trigger)
	mut items := []WireCompletionItem{cap: list.items.len}
	for item in list.items { items << completion_item_out(&item) }
	return WireCompletionList{ items: items, incomplete: list.incomplete }
}

pub fn (mut c Component[T]) inline_completion(d &Document, pos sdkhost.Position) ?InlineSuggestion {
	c.begin(.providers)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].inline_completion(&document, at(pos)) or { return none }
	return InlineSuggestion{
		insert_text: result.insert_text.clone()
		replace:     if r := result.replace {
			sdkhost.range_to(r)
		} else {
			none
		}
	}
}

pub fn (mut c Component[T]) code_actions(d &Document, selection sdkhost.Range) []CodeAction {
	c.begin(.providers)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].code_actions(&document, sdkhost.range_from(selection))
	mut output := []CodeAction{cap: result.len}
	for action in result { output << action_out(&action) }
	return output
}

pub fn (mut c Component[T]) resolve_code_action(d &Document, action &CodeAction) !CodeAction {
	c.begin(.providers)
	defer { c.finish() }
	document := doc(d)
	converted := action_in(action)
	result := c.instance[0].resolve_code_action(&document, converted) or { return export_error(err) }
	return action_out(&result)
}

pub fn (mut c Component[T]) definition(d &Document, pos sdkhost.Position) []sdkhost.Location {
	c.begin(.providers)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].definition(&document, at(pos))
	mut output := []sdkhost.Location{cap: result.len}
	for location in result { output << loc(&location) }
	return output
}

pub fn (mut c Component[T]) line_markers(d &Document) []LineMarker {
	c.begin(.providers)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].line_markers(&document)
	mut output := []LineMarker{cap: result.len}
	for marker in result {
		output << LineMarker{
			line:    marker.line
			icon:    if v := marker.icon {
				v.clone()
			} else {
				none
			}
			tooltip: marker.tooltip.clone()
			target:  if target := marker.target {
				loc(&target)
			} else {
				none
			}
		}
	}
	return output
}

pub fn (mut c Component[T]) index_document(d &IndexDocument) Edges {
	c.begin(.indexing)
	defer { c.finish() }
	document := index_doc(d)
	result := c.instance[0].index(&document)
	return edges_out(&result)
}

pub fn (mut c Component[T]) semantic_tokens(d &Document) []WireSemanticToken {
	c.begin(.semantic_tokens)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].semantic_tokens(&document)
	mut output := []WireSemanticToken{cap: result.len}
	for token in result {
		mut modifiers := []string{cap: token.modifiers.len}
		for modifier in token.modifiers { modifiers << modifier.as_str() }
		output << WireSemanticToken{ range: sdkhost.range_to(token.range), kind: token.kind.as_str(), modifiers: modifiers }
	}
	return output
}

pub fn (mut c Component[T]) diagnostics(d &Document) []sdkhost.WireDiagnostic {
	c.begin(.diagnostics)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].diagnostics(&document)
	mut output := []sdkhost.WireDiagnostic{cap: result.len}
	for diagnostic in result { output << sdkhost.diagnostic_to(&diagnostic) }
	return output
}

pub fn (mut c Component[T]) hover(d &Document, pos sdkhost.Position) ?Hover {
	c.begin(.hover)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].hover(&document, at(pos)) or { return none }
	return Hover{
		markdown: result.markdown.clone()
		range:    if r := result.range {
			sdkhost.range_to(r)
		} else {
			none
		}
	}
}

pub fn (mut c Component[T]) inlay_hints(d &Document, selection sdkhost.Range) []WireInlayHint {
	c.begin(.inlay_hints)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].inlay_hints(&document, sdkhost.range_from(selection))
	mut output := []WireInlayHint{cap: result.len}
	for hint in result {
		output << WireInlayHint{
			position:      at(hint.position)
			label:         hint.label.clone()
			kind:          hint.kind.as_str()
			tooltip:       if v := hint.tooltip {
				v.clone()
			} else {
				none
			}
			padding_left:  hint.padding_left
			padding_right: hint.padding_right
		}
	}
	return output
}

pub fn (mut c Component[T]) file_actions(d &Document, selection sdkhost.Range) []WireFileAction {
	c.begin(.file_actions)
	defer { c.finish() }
	document := file_doc(d)
	result := c.instance[0].file_actions(&document, sdkhost.range_from(selection))
	mut output := []WireFileAction{cap: result.len}
	for action in result { output << file_action_out(&action) }
	return output
}

pub fn (mut c Component[T]) resolve_file_action(d &Document, action &WireFileAction) !WireFileAction {
	c.begin(.file_actions)
	defer { c.finish() }
	document := file_doc(d)
	converted := file_action_in(action)
	result := c.instance[0].resolve_file_action(&document, converted) or { return export_error(err) }
	return file_action_out(&result)
}

pub fn (mut c Component[T]) hover_actions(d &Document) []HoverAction {
	c.begin(.hover_actions)
	defer { c.finish() }
	document := doc(d)
	result := c.instance[0].hover_actions(&document)
	mut output := []HoverAction{cap: result.len}
	for action in result {
		output << HoverAction{
			line:       action.line
			start_line: action.start_line
			end_line:   action.end_line
			icon:       if v := action.icon {
				v.clone()
			} else {
				none
			}
			label:      action.label.clone()
			tooltip:    if v := action.tooltip { v.clone() } else { none }
			command:    action.command.clone()
			argument:   if v := action.argument {
				v.clone()
			} else {
				none
			}
		}
	}
	return output
}

pub fn (mut c Component[T]) highlights(language &string, text &string) []WireSyntaxToken {
	c.begin(.syntax)
	defer { c.finish() }
	result := c.instance[0].highlights(language, text)
	mut output := []WireSyntaxToken{cap: result.len}
	for token in result { output << token_out(&token) }
	return output
}

pub fn (mut c Component[T]) outline(language &string, text &string) []WireSyntaxSymbol {
	c.begin(.syntax)
	defer { c.finish() }
	result := c.instance[0].outline(language, text)
	mut output := []WireSyntaxSymbol{cap: result.len}
	for symbol in result { output << symbol_out(&symbol) }
	return output
}

pub fn (mut c Component[T]) folding(language &string, text &string) []WireSyntaxFold {
	c.begin(.syntax)
	defer { c.finish() }
	result := c.instance[0].syntax_folding(language, text)
	mut output := []WireSyntaxFold{cap: result.len}
	for fold in result { output << fold_out(fold) }
	return output
}
