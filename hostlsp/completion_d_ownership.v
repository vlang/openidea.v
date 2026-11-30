module hostlsp

pub fn plugin_completion_kind(kind string) ?CompletionKind {
	return match kind {
		'text' { .text }
		'method' { .method }
		'function' { .function }
		'constructor' { .constructor }
		'field' { .field }
		'variable' { .variable }
		'class' { .class }
		'interface' { .interface }
		'module' { .module_ }
		'property' { .property }
		'unit' { .unit }
		'value' { .value }
		'enum' { .enum_ }
		'keyword' { .keyword }
		'snippet' { .snippet }
		'color' { .color }
		'file' { .file }
		'reference' { .reference }
		'folder' { .folder }
		'enum-member' { .enum_member }
		'constant' { .constant }
		'struct' { .struct_ }
		'event' { .event }
		'operator' { .operator }
		'type-parameter' { .type_parameter }
		else { none }
	}
}

pub fn plugin_completion(item PluginCompletionItem) CompletionItem {
	mut kind := ?CompletionKind(none)
	if name := item.kind { kind = plugin_completion_kind(name) }
	mut documentation := ?Markup(none)
	if text := item.documentation { documentation = Markup{ value: text } }
	return CompletionItem{
		label:            item.label.clone()
		detail:           item.detail
		kind:             kind
		documentation:    documentation
		sort_text:        item.sort_text
		filter_text:      item.filter_text
		insert_text:      item.insert_text
		is_snippet:       item.snippet
		replace_range:    item.replace
		additional_edits: item.additional_edits.clone()
		server:           plugin_server
	}
}

pub fn lsp_completion(h &Host, window string, request u64, doc u64, pos Pos, trigger ?string) !CompletionList {
	h.require_trust(window.clone()) or { return err }
	mut word := Maybe[CompletionWord]{}
	if snap := h.snapshot(window.clone(), doc) {
		word = Maybe[CompletionWord]{ value: completion_word_at(snap.text.clone(), pos) }
	}
	if current := word.clone().value {
		if trigger == none {
			if session := h.session(window.clone()) {
				if session.resumes(doc, &current) {
					d := plugin_providers(h, window.clone(), doc, .completion) or {
						h.clear_session(window.clone())
						return CompletionList{ items: session.kept.clone() }
					}
					answer := h.optional_plugin(.completion, Call{ window: window.clone(), doc: doc, provider: d, pos: pos, only: session.incomplete.clone() }).completion
					mut items := session.kept.clone()
					for pair in answer.items { items << plugin_completion(pair.item.clone()) }
					h.update_incomplete(window.clone(), session.incomplete.clone(), answer.incomplete.clone())
					return CompletionList{ is_incomplete: answer.incomplete.len > 0, items: items }
				}
			}
		}
	}
	h.clear_session(window.clone())
	target, cancel := begin_position_request(h, window.clone(), request, doc, pos) or { return err }
	result := h.answer(.completion, &Call{ window: window.clone(), doc: target, pos: pos, trigger: trigger }, &cancel)
	h.end_request(request)
	d := plugin_providers(h, window.clone(), doc, .completion) or {
		r := result.unwrap() or { return err }
		return r.completion.clone()
	}
	answer := h.optional_plugin(.completion, Call{ window: window.clone(), doc: doc, provider: d, pos: pos, trigger: trigger }).completion
	if answer.items.len == 0 && answer.incomplete.len == 0 {
		if answer.covered {
			r := result.unwrap() or { return CompletionList{ is_incomplete: true } }
			return r.completion.clone()
		}
		r := result.unwrap() or { return err }
		return r.completion.clone()
	}
	mut list := result.reply.completion.clone()
	server_complete := !list.is_incomplete
	mut fresh := []CompletionItem{}
	for pair in answer.items {
		item := plugin_completion(pair.item.clone())
		if pair.plugin in answer.incomplete {
			fresh << item.clone()
		} else {
			list.items << item.clone()
		}
	}
	if answer.incomplete.len > 0 {
		if current := word.clone().value {
			if server_complete {
				h.save_session(window.clone(), CompletionSession{ doc: doc, word: current, kept: list.items.clone(), incomplete: answer.incomplete.clone() })
			}
		}
		list.is_incomplete = true
	}
	list.items << fresh.clone()
	return list.clone()
}

pub fn lsp_inline_completion(h &Host, window string, request u64, doc u64, pos Pos, automatic bool) ![]InlineCompletionItem {
	h.require_trust(window.clone()) or { return err }
	cancel := h.begin_request(request)
	defer { h.end_request(request) }
	server := h.answer(.inline_completion, &Call{ window: window.clone(), doc: doc, pos: pos, automatic: automatic }, &cancel)
	if server.failure != none || server.reply.inline_items.len == 0 {
		if d := plugin_providers(h, window.clone(), doc, .inline_completion) {
			if reply := plugin_call(h, .inline_completion, Call{ window: window.clone(), doc: doc, provider: d, pos: pos }, &cancel) {
				if item := reply.inline_item {
					return [InlineCompletionItem{ insert_text: item.insert_text.clone(), range: item.range, server: plugin_server }]
				}
			}
		}
	}
	r := server.unwrap() or { return err }
	return r.inline_items.clone()
}

pub fn lsp_resolve_completion(h &Host, window string, doc u64, item CompletionItem) !CompletionItem {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.resolve_completion, Call{ window: window, doc: doc, item: item }) or { return err }
	return r.item.clone()
}

pub fn lsp_hover(h &Host, window string, request u64, doc u64, pos Pos) !Maybe[Hover] {
	target, cancel := begin_position_request(h, window.clone(), request, doc, pos) or { return err }
	defer { h.end_request(request) }
	if d := plugin_providers(h, window.clone(), doc, .hover) {
		worker := spawn answer_worker(h.clone(), .hover, Call{ window: window.clone(), doc: target, pos: pos }, cancel.clone())
		p := h.optional_plugin(.hover, Call{ window: window.clone(), doc: doc, provider: d, pos: pos })
		server := worker.wait()
		if p.hovers.len > 0 {
			r := provider_server(&server) or { return err }
			merged := h.cell.get().services.merge(.hover, &r, &p, Range{}) or { return err }
			return Maybe[Hover]{ value: merged.hover }
		}
		r := server.unwrap() or { return err }
		return Maybe[Hover]{ value: r.hover }
	}
	r := h.run(.hover, &Call{ window: window, doc: target, pos: pos }, &cancel) or { return err }
	return Maybe[Hover]{ value: r.hover }
}

pub fn lsp_signature_help(h &Host, window string, doc u64, pos Pos) !Maybe[SignatureHelp] {
	h.require_trust(window.clone()) or { return err }
	target := position_document(h, window.clone(), doc, pos) or { return err }
	server := h.simple_answer(.signature_help, Call{ window: window.clone(), doc: target, pos: pos })
	if s := server.reply.signature {
		if server.failure == none && s.signatures.len > 0 {
			return Maybe[SignatureHelp]{ value: s }
		}
	}
	if d := plugin_providers(h, window.clone(), doc, .signature_help) {
		p := h.optional_plugin(.signature_help, Call{ window: window.clone(), doc: doc, provider: d, pos: pos })
		if help := p.signature {
			provider_server(&server) or { return err }
			return Maybe[SignatureHelp]{ value: help }
		}
	}
	r := server.unwrap() or { return err }
	return Maybe[SignatureHelp]{ value: r.signature }
}
