module lsphost

import lspmanager
import time
import x.json2

fn position_document(host &Host, window &string, doc u64, pos Pos) !u64 {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	p.server(ServerRequest{ op: .refresh_injections, doc: doc }, &token) or { return err }
	r := p.server(ServerRequest{ op: .injected_document, doc: doc, pos: pos }, &token) or { return err }
	return r.doc
}

fn position_worker(project Project, doc u64, pos Pos, token CancellationToken, out chan ServerOutcome) {
	project.server(ServerRequest{ op: .refresh_injections, doc: doc }, &token) or {
		out <- ServerOutcome{ error_value: error_record(err) }
		return
	}
	result := query(&project, ServerRequest{ op: .injected_document, doc: doc, pos: pos }, &token)
	out <- result
}

fn await_position(out chan ServerOutcome, token &CancellationToken) !u64 {
	for {
		check_cancel(token) or { return err }
		select {
			result := <-out {
				check_cancel(token) or { return err }
				reply := result.value() or { return err }
				return reply.doc
			}
			5 * time.millisecond {
			}
		}
	}
	return failure(.internal, 'position request wait ended unexpectedly')
}

fn begin_position_request(host &Host, window &string, request u64, doc u64, pos Pos) !(u64, CancellationToken) {
	token := host.begin_request(request)
	p := host.project(window) or {
		host.end_request(request)
		return err
	}
	check_cancel(&token) or {
		host.end_request(request)
		return err
	}
	// A buffered reply lets a dependency finish after cancellation without
	// borrowing the caller's stack or blocking its result delivery.
	out := chan ServerOutcome{cap: 1}
	spawn position_worker(p.clone(), doc, pos, token.clone(), out)
	target := await_position(out, &token) or {
		host.end_request(request)
		return err
	}
	return target, token
}

fn provider_document(s &Snapshot) ProviderDocument {
	return ProviderDocument{ path: s.path.clone(), language: s.language.clone(), version: u64(s.version), text: s.text.clone() }
}

fn plugin_providers(host &Host, window &string, doc u64, kind ProviderKind) ?ProviderDocument {
	p := host.project(window) or { return none }
	if !p.cell.get().services.has_provider(kind) { return none }
	snap := p.snapshot(doc) or { return none }
	return provider_document(&snap)
}

struct PluginOutcome {
	reply       PluginReply
	error_value ?HostError
}

fn plugin_worker(project Project, request PluginRequest, token CancellationToken, out chan PluginOutcome) {
	reply := project.plugin(request, &token) or {
		out <- PluginOutcome{ error_value: error_record(err) }
		return
	}
	out <- PluginOutcome{ reply: reply }
}

fn plugin_call(project &Project, request PluginRequest, token &CancellationToken) PluginReply {
	out := chan PluginOutcome{cap: 1}
	spawn plugin_worker(project.clone(), request, token.clone(), out)
	answer := <-out
	return answer.reply.clone()
}

fn server_worker(project Project, request ServerRequest, token CancellationToken, out chan ServerOutcome) {
	out <- query(&project, request, &token)
}

fn start_server(project &Project, request ServerRequest, token &CancellationToken) chan ServerOutcome {
	out := chan ServerOutcome{cap: 1}
	spawn server_worker(project.clone(), request, token.clone(), out)
	return out
}

pub fn lsp_completion(host &Host, window &string, request u64, doc u64, pos Pos, trigger ?string) !CompletionList {
	p := host.project(window) or { return err }
	mut words := []CompletionWord{}
	if snap := p.snapshot(doc) {
		if w := completion_word_at(&snap.text, pos) { words << w }
	}
	if trigger == none {
		if words.len > 0 {
			w := words[0].clone()
			if session := p.completion_session() {
				if session.resumes(doc, &w) {
					d := plugin_providers(host, window, doc, .completion) or {
						p.set_completion_session([]CompletionSession{})
						return CompletionList{ items: session.kept.clone() }
					}
					token := new_cancellation_token()
					reply := plugin_call(&p, PluginRequest{ op: .completion, document: d, pos: pos, only: session.incomplete.clone() }, &token)
					mut items := session.kept.clone()
					for item in reply.completion.items {
						items << plugin_completion(item.item.clone())
					}
					p.update_incomplete(&session.incomplete, reply.completion.incomplete.clone())
					return CompletionList{ is_incomplete: reply.completion.incomplete.len > 0, items: items }
				}
			}
		}
	}
	p.set_completion_session([]CompletionSession{})
	target, token := begin_position_request(host, window, request, doc, pos) or { return err }
	server := query(&p, ServerRequest{ op: .completion, doc: target, pos: pos, trigger: trigger }, &token)
	host.end_request(request)
	d := plugin_providers(host, window, doc, .completion) or {
		r := server.value() or { return err }
		return r.completion.clone()
	}
	reply := plugin_call(&p, PluginRequest{ op: .completion, document: d, pos: pos, trigger: trigger }, &token)
	answer := reply.completion.clone()
	if answer.items.len == 0 && answer.incomplete.len == 0 {
		if answer.covered {
			if server.error_value != none { return CompletionList{ is_incomplete: true } }
			return server.reply.completion.clone()
		}
		r := server.value() or { return err }
		return r.completion.clone()
	}
	mut list := server.reply.completion.clone()
	server_complete := !list.is_incomplete
	mut fresh := []CompletionItem{}
	for entry in answer.items {
		item := plugin_completion(entry.item.clone())
		if entry.plugin in answer.incomplete { fresh << item } else { list.items << item }
	}
	if answer.incomplete.len > 0 {
		if server_complete {
			if words.len > 0 {
				w := words[0].clone()
				p.set_completion_session([CompletionSession{ doc: doc, word: w.clone(), kept: list.items.clone(), incomplete: answer.incomplete.clone() }])
			}
		}
		list.is_incomplete = true
	}
	list.items << fresh.clone()
	return list.clone()
}

pub fn lsp_inline_completion(host &Host, window &string, request u64, doc u64, pos Pos, automatic bool) ![]InlineCompletionItem {
	p := host.project(window) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	server := query(&p, ServerRequest{ op: .inline_completion, doc: doc, pos: pos, automatic: automatic }, &token)
	if server.error_value == none && server.reply.inline_items.len > 0 {
		return server.reply.inline_items.clone()
	}
	if d := plugin_providers(host, window, doc, .inline_completion) {
		reply := plugin_call(&p, PluginRequest{ op: .inline_completion, document: d, pos: pos }, &token)
		if item := reply.inline_item {
			return [InlineCompletionItem{ insert_text: item.insert_text.clone(), range: item.range, server: plugin_server }]
		}
	}
	r := server.value() or { return err }
	return r.inline_items.clone()
}

pub fn lsp_resolve_completion(host &Host, window &string, doc u64, item CompletionItem) !CompletionItem {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .resolve_completion, doc: doc, item: item }, &token) or { return err }
	return r.item.clone()
}

pub fn lsp_hover(host &Host, window &string, request u64, doc u64, pos Pos) !json2.Any {
	p := host.project(window) or { return err }
	target, token := begin_position_request(host, window, request, doc, pos) or { return err }
	defer { host.end_request(request) }
	if d := plugin_providers(host, window, doc, .hover) {
		pending := start_server(&p, ServerRequest{ op: .hover, doc: target, pos: pos }, &token)
		reply := plugin_call(&p, PluginRequest{ op: .hover, document: d, pos: pos }, &token)
		server := <-pending
		if reply.items.len == 0 {
			r := server.value() or { return err }
			return lspmanager.j_clone(&r.payload)
		}
		r := provider_server(&server) or { return err }
		merged := p.plugin(PluginRequest{ op: .merge_hover, payload: lspmanager.j_clone(&r.payload), items: reply.items.clone() }, &token) or { return err }
		return lspmanager.j_clone(&merged.payload)
	}
	r := p.server(ServerRequest{ op: .hover, doc: target, pos: pos }, &token) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_signature_help(host &Host, window &string, doc u64, pos Pos) !json2.Any {
	target := position_document(host, window, doc, pos) or { return err }
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	server := query(&p, ServerRequest{ op: .signature_help, doc: target, pos: pos }, &token)
	if server.error_value == none && field_array(&server.reply.payload, 'signatures').len > 0 {
		return lspmanager.j_clone(&server.reply.payload)
	}
	if d := plugin_providers(host, window, doc, .signature_help) {
		reply := plugin_call(&p, PluginRequest{ op: .signature_help, document: d, pos: pos }, &token)
		if reply.payload !is json2.Null {
			provider_server(&server) or { return err }
			return lspmanager.j_clone(&reply.payload)
		}
	}
	r := server.value() or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_editable_arguments(host &Host, window &string, doc u64, pos Pos) !json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .editable_arguments, doc: doc, pos: pos }, &token) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_edit_argument(host &Host, window &string, doc u64, pos Pos, name string, value json2.Any) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	p.server(ServerRequest{ op: .edit_argument, doc: doc, pos: pos, name: name, payload: value }, &token) or { return err }
}

fn on_declaration_name(host &Host, window &string, doc u64, pos Pos) bool {
	p := host.project(window) or { return false }
	snap := p.snapshot(doc) or { return false }
	if snap.large { return false }
	token := new_cancellation_token()
	at := p.document(DocumentRequest{ op: .node_at, doc: doc, version: snap.version, language: snap.language.clone(), text: snap.text.clone(), range: Range{ start: pos, end: pos } }, &token) or { return false }
	node := at.node or { return false }
	return is_declaration_name(&node)
}

fn in_string_literal(host &Host, window &string, doc u64, pos Pos) bool {
	p := host.project(window) or { return false }
	snap := p.snapshot(doc) or { return false }
	if snap.large { return false }
	return string_at(&p, &snap, pos)
}

fn string_at(p &Project, snap &Snapshot, pos Pos) bool {
	token := new_cancellation_token()
	at := p.document(DocumentRequest{ op: .node_at, doc: snap.doc, version: snap.version, language: snap.language.clone(), text: snap.text.clone(), range: Range{ start: pos, end: pos } }, &token) or { return false }
	node := at.node or { return false }
	return string_at_node(&node)
}

fn identifier_at(p &Project, snap &Snapshot, range Range, token &CancellationToken) bool {
	at := p.document(DocumentRequest{ op: .node_at, doc: snap.doc, version: snap.version, language: snap.language.clone(), text: snap.text.clone(), range: range }, token) or { return false }
	node := at.node or { return false }
	return identifier_at_node(&node)
}

pub fn lsp_goto(host &Host, window &string, doc u64, pos Pos, kind GotoKind) ![]Location {
	target := position_document(host, window, doc, pos) or { return err }
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	if target == doc && kind == .definition && p.cell.get().services.has_plugin_host() && !on_declaration_name(host, window, doc, pos) {
		if snap := p.snapshot(doc) {
			if found := p.plugin(PluginRequest{ op: .navigation_at, document: provider_document(&snap), pos: pos }, &token) {
				if locations := found.navigation_targets { return locations.clone() }
			}
		}
	}
	server := query(&p, ServerRequest{ op: .goto, doc: target, pos: pos, kind: kind }, &token)
	if kind in [.implementation, .type_definition] {
		provider := if kind == .implementation {
			ProviderKind.implementation
		} else {
			ProviderKind.type_definition
		}
		if d := plugin_providers(host, window, doc, provider) {
			op := if kind == .implementation {
				PluginOp.implementation
			} else {
				PluginOp.type_definition
			}
			reply := plugin_call(&p, PluginRequest{ op: op, document: d, pos: pos }, &token)
			r := provider_server(&server) or { return err }
			return merge_language_locations(r.locations.clone(), &reply.locations)
		}
		r := server.value() or { return err }
		return r.locations.clone()
	}
	if kind != .definition {
		r := server.value() or { return err }
		return r.locations.clone()
	}
	mut found := []Location{}
	if maven := p.external(ExternalRequest{ op: .maven_placeholder, doc: doc, pos: pos }, &token) {
		if location := maven.location { found << location.clone() }
	}
	if d := plugin_providers(host, window, doc, .definition) {
		reply := plugin_call(&p, PluginRequest{ op: .definition, document: d, pos: pos }, &token)
		found << reply.locations.clone()
	} else if found.len == 0 {
		r := server.value() or { return err }
		return r.locations.clone()
	}
	in_string := found.len > 0 && in_string_literal(host, window, doc, pos)
	return definition_targets(&server, found, in_string) or { return err }
}

pub fn plugin_line_markers(host &Host, window &string, doc u64) ![]LineMarker {
	d := plugin_providers(host, window, doc, .line_markers) or { return []LineMarker{} }
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := plugin_call(&p, PluginRequest{ op: .line_markers, document: d }, &token)
	return r.markers.clone()
}
