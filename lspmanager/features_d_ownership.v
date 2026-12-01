module lspmanager

import time
import x.json2

struct RequestJob implements IClone {
	target  Target
	method  string
	params  json2.Any
	retry   bool
	timeout time.Duration = default_timeout
}

struct Reply {
	target      Target
	value       json2.Any = json2.Any(json2.Null{})
	error_value ?LspError
}

fn perform_request(m &LspManager, job &RequestJob, token &CancellationToken) Reply {
	value := if job.retry {
		m.call_retrying(&job.target, job.method.clone(), j_clone(&job.params), job.timeout) or { return Reply{ target: job.target.clone(), error_value: error_record(err) } }
	} else {
		m.call(&job.target, job.method.clone(), j_clone(&job.params), token, job.timeout) or { return Reply{ target: job.target.clone(), error_value: error_record(err) } }
	}
	return Reply{ target: job.target.clone(), value: value }
}

fn error_record(err IError) LspError {
	if err is LspError { return LspError{ kind: err.kind, message: err.message.clone() } }
	return LspError{ kind: .protocol, message: err.msg() }
}

fn (m &LspManager) requests(jobs []RequestJob, token &CancellationToken) []Reply {
	mut workers := []chan Reply{}
	for job in jobs {
		reply := chan Reply{cap: 1}
		workers << reply
		spawn request_worker(m.clone(), job.clone(), token.clone(), reply)
	}
	mut replies := []Reply{}
	for worker in workers { replies << <-worker }
	return replies
}

fn (m &LspManager) converted_items(kind string, snap &DocSnap, t &Target, value json2.Any) ![]json2.Any {
	v := m.convert(kind, snap, t, value) or { return err }
	return j_array(&v)
}

pub fn (m &LspManager) completion(doc u64, pos Pos, trigger ?string, cancel &CancellationToken) !CompletionList {
	snap, targets := m.doc_targets(doc, 'completion', 'completionProvider') or { return err }
	mut jobs := []RequestJob{}
	for t in targets {
		if !snap.asks(&t, pos, &m.cell.get().services) { continue }
		mut context := obj({
			'triggerKind': json2.Any(1)
		})
		if character := trigger {
			if character in t.server.caps.completion_triggers {
				context = obj({
					'triggerKind':      json2.Any(2)
					'triggerCharacter': json2.Any(character.clone())
				})
			}
		}
		mut params := snap.pos_params(&t, pos)
		j_put(mut params, 'context', context)
		jobs << RequestJob{ target: t.clone(), method: 'textDocument/completion', params: params, timeout: completion_timeout }
	}
	mut outcome := new_outcome()
	mut out := CompletionList{}
	for reply in m.requests(jobs, cancel) {
		if e := reply.error_value {
			outcome.fail(e.clone())
			continue
		}
		outcome.value = j_null()
		incomplete, items := parse_completion_response(&reply.value)
		out.is_incomplete = out.is_incomplete || incomplete
		mut converter := m.response_conv(reply.target.enc(), &snap)
		for item in items {
			converted := completion_item(mut converter, &snap.path, &item, reply.target.server.id)
			bound := m.external('injections::bound_completion', obj({
				'doc':  json2.Any(doc)
				'item': j_clone(&converted)
			})) or { converted }
			if bound !is json2.Null { out.items << bound }
		}
	}
	outcome.finish(j_null()) or { return err }
	return out
}

pub fn (m &LspManager) inline_completion(doc u64, pos Pos, automatic bool, cancel &CancellationToken) ![]json2.Any {
	snap, targets := m.doc_targets(doc, 'inline completion', 'inlineCompletionProvider') or { return err }
	mut jobs := []RequestJob{}
	for t in targets {
		mut params := snap.pos_params(&t, pos)
		j_put(mut params, 'context', obj({
			'triggerKind': json2.Any(if automatic { 2 } else { 1 })
		}))
		jobs << RequestJob{ target: t.clone(), method: 'textDocument/inlineCompletion', params: params, timeout: completion_timeout }
	}
	return m.merge_feature_replies(&snap, m.requests(jobs, cancel), 'inline_completion_items') or { return err }
}

fn (m &LspManager) merge_feature_replies(snap &DocSnap, replies []Reply, converter string) ![]json2.Any {
	mut outcome := new_outcome()
	mut out := []json2.Any{}
	for reply in replies {
		if e := reply.error_value {
			outcome.fail(e.clone())
			continue
		}
		converted := m.converted_items(converter.clone(), snap, &reply.target, j_clone(&reply.value)) or {
			outcome.fail(err)
			continue
		}
		outcome.value = j_null()
		if converter == 'workspace_symbols' {
			for item in converted {
				location := field(&item, 'location')
				m.note_item(reply.target.server.id, &location)
			}
		}
		for item in converted { out << j_clone(&item) }
	}
	outcome.finish(j_null()) or { return err }
	return out
}

fn (m &LspManager) first_feature(doc u64, pos Pos, cap string, method string, feature string, converter string, cancel &CancellationToken, signature bool) !json2.Any {
	snap, targets := m.doc_targets(doc, feature, cap) or { return err }
	mut outcome := new_outcome()
	for t in targets {
		if !snap.asks(&t, pos, &m.cell.get().services) { continue }
		mut params := snap.pos_params(&t, pos)
		if signature {
			j_put(mut params, 'context', obj({
				'triggerKind': json2.Any(1)
				'isRetrigger': json2.Any(false)
			}))
		}
		result := m.call(&t, method.clone(), params, cancel, default_timeout) or {
			if is_cancelled(err) && !signature { return err }
			if t.server.loading && err.code() == int(ErrorKind.timed_out) {
				outcome.value = j_null()
			} else {
				outcome.fail(err)
			}
			continue
		}
		if result !is json2.Null {
			value := m.convert(converter.clone(), &snap, &t, result) or {
				outcome.fail(err)
				continue
			}
			if value !is json2.Null { return value }
		}
		outcome.value = j_null()
	}
	return outcome.finish(j_null()) or { return err }
}

pub fn (m &LspManager) hover(doc u64, pos Pos, cancel &CancellationToken) !json2.Any {
	return m.first_feature(doc, pos, 'hoverProvider', 'textDocument/hover', 'hover', 'hover', cancel, false) or { return err }
}

pub fn (m &LspManager) signature_help(doc u64, pos Pos) !json2.Any {
	token := new_cancellation_token()
	return m.first_feature(doc, pos, 'signatureHelpProvider', 'textDocument/signatureHelp', 'signature help', 'signature_help', &token, true) or { return err }
}

pub fn (m &LspManager) resolve_completion(doc u64, item json2.Any) !json2.Any {
	snap := m.snapshot(doc) or { return err }
	id_value := field(&item, 'server')
	id := j_u64(&id_value) or { return item }
	if id !in snap.servers { return item }
	targets := m.ready_targets([id], 'completionProvider')
	if targets.len == 0 || !targets[0].server.caps.has_sub('completionProvider', 'resolveProvider') {
		return item
	}
	t := targets[0].clone()
	completion_request := m.convert('lsp_completion_item', &snap, &t, j_clone(&item)) or { return err }
	token := new_cancellation_token()
	response := m.call(&t, 'completionItem/resolve', completion_request, &token, default_timeout) or { return err }
	return m.convert('overlay_completion', &snap, &t, obj({
		'original':        item
		'resolved':        response
	})) or { return err }
}

pub fn (m &LspManager) document_highlights(doc u64, pos Pos) ![]json2.Any {
	snap, targets := m.doc_targets(doc, 'document highlights', 'documentHighlightProvider') or { return err }
	token := new_cancellation_token()
	mut outcome := new_outcome()
	for t in targets {
		result := m.call(&t, 'textDocument/documentHighlight', snap.pos_params(&t, pos), &token, default_timeout) or {
			outcome.fail(err)
			continue
		}
		if j_array(&result).len > 0 {
			return m.converted_items('highlights', &snap, &t, result) or { return err }
		}
		outcome.value = j_null()
	}
	outcome.finish(j_null()) or { return err }
	return []json2.Any{}
}

pub fn (m &LspManager) document_symbols(doc u64) !MaybeItems {
	snap := m.snapshot(doc) or { return err }
	targets := m.ready_targets(snap.servers.clone(), 'documentSymbolProvider')
	token := new_cancellation_token()
	mut outcome := new_outcome()
	mut supported := false
	for t in targets {
		result := m.call(&t, 'textDocument/documentSymbol', obj({
			'textDocument': snap.ident()
		}), &token, default_timeout) or {
			outcome.fail(err)
			continue
		}
		supported = true
		outcome.value = j_null()
		if result !is json2.Null {
			values := m.converted_items('document_symbols', &snap, &t, result) or { return err }
			return MaybeItems{ value: values }
		}
	}
	outcome.finish(j_null()) or { return err }
	return MaybeItems{ value: if supported { ?[]json2.Any([]json2.Any{}) } else { none } }
}

pub fn (m &LspManager) flutter_outline(doc u64) ?[]json2.Any {
	docs := m.doc_states()
	d := docs[doc] or { return none }
	outline := d.flutter_outline or { return none }
	if !d.servers.any(it.server == outline.server) { return none }
	server := m.server(outline.server) or { return none }
	if !server.running() || server.generation != outline.generation { return none }
	return outline.items.clone()
}

pub fn (m &LspManager) editable_arguments(doc u64, pos Pos) !json2.Any {
	snap, targets := m.doc_targets(doc, 'the property editor', '') or { return err }
	token := new_cancellation_token()
	for t in targets {
		if t.server.name == dart_server {
			return m.call(&t, 'dart/textDocument/editableArguments', snap.pos_params(&t, pos), &token, default_timeout) or { return err }
		}
	}
	return j_null()
}

pub fn (m &LspManager) edit_argument(doc u64, pos Pos, name string, value json2.Any) ! {
	snap, targets := m.doc_targets(doc, 'the property editor', '') or { return err }
	token := new_cancellation_token()
	for t in targets {
		if t.server.name == dart_server {
			mut params := snap.pos_params(&t, pos)
			j_put(mut params, 'edit', obj({
				'name':     json2.Any(name.clone())
				'newValue': j_clone(&value)
			}))
			m.call(&t, 'dart/textDocument/editArgument', params, &token, default_timeout) or { return err }
			return
		}
	}
	return failure(.unavailable, 'no Dart language server serves this document')
}

pub fn (m &LspManager) set_flutter_outline(path string, server u64, generation u64, items ?[]json2.Any) bool {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut changed := false
	for id in state.docs.keys() {
		mut d := state.docs[id].clone()
		if d.path != path { continue }
		changed = changed || d.flutter_outline != none || items != none
		d.flutter_outline = if values := items {
			?FlutterOutline(FlutterOutline{ server: server, generation: generation, items: values.clone() })
		} else {
			none
		}
		state.docs[id] = d
	}
	return changed
}

pub fn (m &LspManager) set_closing_labels(path string, server u64, generation u64, enc Encoding, labels []json2.Any) bool {
	docs := m.doc_states()
	mut changed := false
	for id, d in docs {
		if d.path != path || d.notebook != none { continue }
		converted := m.external('closing_labels::hints', obj({
			'path':     json2.Any(path.clone())
			'text':     json2.Any(d.text.clone())
			'encoding': json2.Any(enc.str())
			'labels':   arr(labels.clone())
		})) or { continue }
		hints := j_array(&converted)
		changed = changed || hints.len > 0 || d.closing_labels != none
		mut state := <-m.cell.get().state
		if current := state.docs[id] {
			mut next := current.clone()
			next.closing_labels = ClosingLabels{ server: server, generation: generation, hints: hints }
			state.docs[id] = next
		}
		m.cell.get().state <- state
	}
	return changed
}

fn (m &LspManager) closing_label_hints(doc u64, range Range) []json2.Any {
	docs := m.doc_states()
	d := docs[doc] or { return []json2.Any{} }
	labels := d.closing_labels or { return []json2.Any{} }
	server := m.server(labels.server) or { return []json2.Any{} }
	if !server.running() || server.generation != labels.generation || !d.servers.any(it.server == server.id) {
		return []json2.Any{}
	}
	mut hints := []json2.Any{}
	for h in labels.hints {
		p := field(&h, 'position')
		pos := json_pos(&p)
		if pos_before(range.start, pos) && pos_before(pos, range.end) { hints << j_clone(&h) }
	}
	return hints
}

pub fn (m &LspManager) workspace_symbols(query string, cancel &CancellationToken) ![]json2.Any {
	ids := m.all_servers().map(it.id)
	targets := m.ready_targets(ids.clone(), 'workspaceSymbolProvider')
	if targets.len == 0 { return m.unsupported(ids, 'workspace symbols') }
	mut jobs := []RequestJob{}
	for t in targets {
		jobs << RequestJob{ target: t.clone(), method: 'workspace/symbol', params: obj({
			'query': json2.Any(query.clone())
		}) }
	}
	snap := DocSnap{}
	result := m.merge_feature_replies(&snap, m.requests(jobs, cancel), 'workspace_symbols') or { return err }
	if cancel.is_cancelled() { return cancelled() }
	return result
}

pub fn source_actions_only(only &[]string) bool {
	return only.len > 0 && only.all(it == 'source' || it.starts_with('source.'))
}

pub fn (m &LspManager) code_actions(doc u64, range Range, only []string) ![]json2.Any {
	token := new_cancellation_token()
	query := m.query_code_actions(doc, range, only, &token) or { return err }
	return query.actions.clone()
}

pub fn (m &LspManager) code_action_query(doc u64, range Range, only []string, cancel &CancellationToken) !CodeActionQuery {
	result := m.query_code_actions(doc, range, only, cancel) or { return err }
	if cancel.is_cancelled() { return cancelled() }
	return result
}

fn (m &LspManager) query_code_actions(doc u64, range Range, only []string, cancel &CancellationToken) !CodeActionQuery {
	snap, targets := m.doc_targets(doc, 'code actions', 'codeActionProvider') or { return err }
	mut advertised := []string{}
	mut all_advertised := true
	mut jobs := []RequestJob{}
	for t in targets {
		if kinds := t.server.caps.code_action_kinds {
			for kind in kinds { if kind !in advertised { advertised << kind.clone() } }
		} else {
			all_advertised = false
		}
		converted := snap.range(&t, range)
		mut diagnostics := []json2.Any{}
		if !source_actions_only(&only) {
			for d in t.server.diagnostics[snap.path] {
				r := field(&d, 'range')
				if ranges_overlap(json_range(&r), converted) { diagnostics << j_clone(&d) }
			}
		}
		mut context := obj({
			'diagnostics': arr(diagnostics.clone())
			'triggerKind': json2.Any(1)
		})
		if only.len > 0 { j_put(mut context, 'only', j_values_strings(&only)) }
		jobs << RequestJob{ target: t.clone(), method: 'textDocument/codeAction', params: obj({
			'textDocument': snap.ident()
			'range':        range_json(converted)
			'context':      j_clone(&context)
		}) }
	}
	mut outcome := new_outcome()
	mut actions := []json2.Any{}
	for reply in m.requests(jobs, cancel) {
		if e := reply.error_value {
			outcome.fail(e.clone())
			continue
		}
		outcome.value = j_null()
		for a in j_array(&reply.value) {
			action := m.convert('code_action', &snap, &reply.target, j_clone(&a)) or {
				outcome.fail(err)
				continue
			}
			kind := txt(&action, 'kind')
			allowed := reply.target.server.effective.code_action_kinds
			if allowed.len > 0 && !allowed.any(kind == it || kind.starts_with(it + '.')) {
				continue
			}
			actions << action
		}
	}
	outcome.finish(j_null()) or { return err }
	return CodeActionQuery{ actions: actions, advertised_kinds: if all_advertised {
		?[]string(advertised.clone())
	} else {
		none
	} }
}

pub fn (m &LspManager) resolve_code_action(doc u64, action json2.Any) !json2.Any {
	snap := m.snapshot(doc) or { return err }
	id_value := field(&action, 'server')
	id := j_u64(&id_value) or { return action }
	targets := m.ready_targets([id], 'codeActionProvider')
	if targets.len == 0 || !targets[0].server.caps.has_sub('codeActionProvider', 'resolveProvider') {
		return action
	}
	t := targets[0].clone()
	token := new_cancellation_token()
	params := m.convert('lsp_code_action', &snap, &t, j_clone(&action)) or { return err }
	resolved := m.call(&t, 'codeAction/resolve', params, &token, default_timeout) or { return err }
	return m.convert('merge_code_action', &snap, &t, obj({
		'original': action
		'resolved': resolved
	})) or { return err }
}

pub fn (m &LspManager) can_format(doc u64) !bool {
	snap := m.snapshot(doc) or { return err }
	return m.ready_targets(snap.servers.clone(), 'documentFormattingProvider').len > 0
}

fn (m &LspManager) snapshot_targets(path string, language string, feature string, cap string) ![]Target {
	servers := m.servers_for(language.clone(), path.clone())
	for server in servers { m.ensure_started(server) }
	mut targets := m.ready_targets(servers.clone(), cap.clone()).filter(it.server.caps.open_close)
	if targets.len == 0 {
		candidates := m.servers_for(language, path)
		if candidates.any(it !in servers) {
			for server in candidates { m.ensure_started(server) }
			targets = m.ready_targets(candidates, cap).filter(it.server.caps.open_close)
		}
	}
	if targets.len == 0 { return m.unsupported(servers, feature) }
	return targets
}

fn (m &LspManager) text_format_targets(path string, language string) ![]Target {
	return m.snapshot_targets(path, language, 'snapshot formatting', 'documentFormattingProvider') or { return err }
}

pub fn (m &LspManager) can_format_text(path string, language string) bool {
	m.text_format_targets(path, language) or { return false }
	return true
}

pub fn (m &LspManager) format_text(path string, language string, text string, options FormatOptions) ![]json2.Any {
	snapshot_value := m.external('scope::snapshot_path', obj({
		'path':      json2.Any(path.clone())
		'operation': json2.Any('format')
	})) or { return err }
	snapshot_path := j_string(&snapshot_value) or { return failure(.internal, 'invalid snapshot path') }
	targets := m.text_format_targets(path, language.clone()) or { return err }
	target := targets[0].clone()
	uri := path_uri(snapshot_path.clone())
	token := new_cancellation_token()
	m.notify(&target, 'textDocument/didOpen', obj({
		'textDocument': obj({
			'uri':        json2.Any(uri.clone())
			'languageId': json2.Any(language)
			'version':    json2.Any(0)
			'text':       json2.Any(text.clone())
		})
	}))
	defer { m.notify(&target, 'textDocument/didClose', obj({
		'textDocument': obj({
			'uri': json2.Any(uri.clone())
		})
	})) }
	edits := m.call(&target, 'textDocument/formatting', obj({
		'textDocument': obj({
			'uri': json2.Any(uri.clone())
		})
		'options':      format_options(options)
	}), &token, default_timeout) or { return err }
	snap := DocSnap{ path: snapshot_path, text: text, uri: uri }
	return m.converted_items('text_edits', &snap, &target, edits) or { return err }
}

fn format_options(options FormatOptions) json2.Any {
	return obj({
		'tabSize':      json2.Any(options.tab_size)
		'insertSpaces': json2.Any(options.insert_spaces)
	})
}

pub fn (m &LspManager) format(doc u64, range ?Range, options FormatOptions) ![]json2.Any {
	cap := if range != none {
		'documentRangeFormattingProvider'
	} else {
		'documentFormattingProvider'
	}
	method := if range != none { 'textDocument/rangeFormatting' } else { 'textDocument/formatting' }
	snap, targets := m.doc_targets(doc, 'formatting', cap) or { return err }
	t := targets[0].clone()
	token := new_cancellation_token()
	mut params := obj({
		'textDocument': snap.ident()
		'options':      format_options(options)
	})
	if r := range { j_put(mut params, 'range', range_json(snap.range(&t, r))) }
	edits := m.call(&t, method, params, &token, default_timeout) or { return err }
	return m.converted_items('text_edits', &snap, &t, edits) or { return err }
}

pub fn (m &LspManager) inlay_hints(doc u64, range Range) ![]json2.Any {
	snap, targets := m.doc_targets(doc, 'inlay hints', 'inlayHintProvider') or { return err }
	token := new_cancellation_token()
	mut jobs := []RequestJob{}
	for t in targets {
		if t.server.name == 'angular' {
			value := m.external('angular::serves_inlay_hints', obj({
				'language': json2.Any(snap.language.clone())
				'text':     json2.Any(snap.text.clone())
			})) or { json2.Any(false) }
			if !(j_bool(&value) or { false }) { continue }
		}
		jobs << RequestJob{ target: t.clone(), method: 'textDocument/inlayHint', params: obj({
			'textDocument': snap.ident()
			'range':        range_json(snap.range(&t, range))
		}), retry: true }
	}
	mut out := m.merge_feature_replies(&snap, m.requests(jobs, &token), 'inlay_hints') or { return err }
	for item in m.closing_label_hints(doc, range) { out << j_clone(&item) }
	out.sort_with_compare(fn (a &json2.Any, b &json2.Any) int {
		av := field(a, 'position')
		bv := field(b, 'position')
		ap := json_pos(&av)
		bp := json_pos(&bv)
		return if ap == bp {
			0
		} else if pos_before(ap, bp) {
			-1
		} else {
			1
		}
	})
	return out
}

pub fn (m &LspManager) semantic_tokens(doc u64) !json2.Any {
	snap := m.snapshot(doc) or { return err }
	targets := m.ready_targets(snap.servers.clone(), 'semanticTokensProvider')
	for t in targets {
		if !t.server.caps.has_sub('semanticTokensProvider', 'full') || t.server.caps.semantic_types.len == 0 {
			continue
		}
		result := m.call_retrying(&t, 'textDocument/semanticTokens/full', obj({
			'textDocument': snap.ident()
		}), default_timeout) or { return err }
		data := field(&result, 'data')
		if data !is []json2.Any { return j_null() }
		converted := m.convert('decode_semantic_tokens', &snap, &t, data) or { return err }
		return obj({
			'data':           converted
			'tokenTypes':     j_values_strings(&t.server.caps.semantic_types)
			'tokenModifiers': j_values_strings(&t.server.caps.semantic_modifiers)
		})
	}
	return j_null()
}

fn (m &LspManager) resolving_feature(doc u64, cap string, method string, resolve string, member string, converter string, retry bool) ![]json2.Any {
	snap, targets := m.doc_targets(doc, method.clone(), cap.clone()) or { return err }
	token := new_cancellation_token()
	mut jobs := []RequestJob{}
	for t in targets {
		jobs << RequestJob{ target: t.clone(), method: method.clone(), params: obj({
			'textDocument': snap.ident()
		}), retry: retry }
	}
	mut outcome := new_outcome()
	mut out := []json2.Any{}
	for reply in m.requests(jobs, &token) {
		if e := reply.error_value {
			outcome.fail(e.clone())
			continue
		}
		mut items := j_array(&reply.value)
		if reply.target.server.caps.has_sub(cap.clone(), 'resolveProvider') {
			mut resolving := []RequestJob{}
			mut indices := []int{}
			for index, item in items {
				if !j_has(&item, member.clone()) {
					indices << index
					resolving << RequestJob{ target: reply.target.clone(), method: resolve.clone(), params: j_clone(&item) }
				}
			}
			for index, resolved in m.requests(resolving, &token) {
				if resolved.error_value == none { items[indices[index]] = j_clone(&resolved.value) }
			}
		}
		converted := m.converted_items(converter.clone(), &snap, &reply.target, arr(items)) or {
			outcome.fail(err)
			continue
		}
		outcome.value = j_null()
		for item in converted { out << j_clone(&item) }
	}
	outcome.finish(j_null()) or { return err }
	return out
}

pub fn (m &LspManager) code_lens(doc u64) ![]json2.Any {
	return m.resolving_feature(doc, 'codeLensProvider', 'textDocument/codeLens', 'codeLens/resolve', 'command', 'code_lenses', true) or { return err }
}

pub fn (m &LspManager) document_links(doc u64) ![]json2.Any {
	return m.resolving_feature(doc, 'documentLinkProvider', 'textDocument/documentLink', 'documentLink/resolve', 'target', 'document_links', false) or { return err }
}

pub fn (m &LspManager) document_colors(doc u64) ![]json2.Any {
	snap, targets := m.doc_targets(doc, 'document colors', 'colorProvider') or { return err }
	token := new_cancellation_token()
	mut jobs := []RequestJob{}
	for t in targets {
		jobs << RequestJob{ target: t.clone(), method: 'textDocument/documentColor', params: obj({
			'textDocument': snap.ident()
		}), retry: true }
	}
	out := m.merge_feature_replies(&snap, m.requests(jobs, &token), 'document_colors') or { return err }
	m.check_version(doc, snap.version) or { return err }
	return out
}

pub fn (m &LspManager) color_presentations(doc u64, color json2.Any) ![]json2.Any {
	snap := m.snapshot(doc) or { return err }
	id_value := field(&color, 'server')
	id := j_u64(&id_value) or { return []json2.Any{} }
	if id !in snap.servers { return []json2.Any{} }
	targets := m.ready_targets([id], 'colorProvider')
	if targets.len == 0 { return []json2.Any{} }
	t := targets[0].clone()
	token := new_cancellation_token()
	range := field(&color, 'range')
	mut rgba := map[string]json2.Any{}
	for key in ['red', 'green', 'blue', 'alpha'] {
		j_insert(mut rgba, key.clone(), field(&color, key.clone()))
	}
	response := m.call(&t, 'textDocument/colorPresentation', obj({
		'textDocument': snap.ident()
		'color':        obj(rgba)
		'range':        range_json(snap.range(&t, json_range(&range)))
	}), &token, default_timeout) or { return err }
	m.check_version(doc, snap.version) or { return err }
	mut converter := m.response_conv(t.enc(), &snap)
	mut presentations := []json2.Any{}
	for raw in j_array(&response) {
		presentations << color_presentation(mut converter, &snap.path, json_range(&range), &raw)
	}
	return presentations
}

fn request_worker(m LspManager, job RequestJob, token CancellationToken, ch chan Reply) {
	ch <- perform_request(&m, &job, &token)
}
