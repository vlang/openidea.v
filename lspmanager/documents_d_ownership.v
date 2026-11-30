module lspmanager

import time
import x.json2

fn (d &DocState) did_open_params() json2.Any {
	return obj({
		'textDocument': obj({
			'uri':        json2.Any(d.uri.clone())
			'languageId': json2.Any(d.language.clone())
			'version':    json2.Any(d.version)
			'text':       json2.Any(d.text.clone())
		})
	})
}

fn (s &DocSnap) ident() json2.Any {
	return obj({
		'uri': json2.Any(s.uri.clone())
	})
}

fn pos_json(pos Pos) json2.Any {
	return obj({
		'line':      json2.Any(pos.line)
		'character': json2.Any(pos.col)
	})
}

fn range_json(range Range) json2.Any {
	return obj({
		'start': pos_json(range.start)
		'end':   pos_json(range.end)
	})
}

fn json_pos(value &json2.Any) Pos {
	line := field(value, 'line')
	column := j_get(value, 'character') or { field(value, 'col') }
	return Pos{ line: integer(&line), col: integer(&column) }
}

fn json_range(value &json2.Any) Range {
	start := field(value, 'start')
	end := field(value, 'end')
	return Range{ start: json_pos(&start), end: json_pos(&end) }
}

fn pos_before(a Pos, b Pos) bool { return a.line < b.line || a.line == b.line && a.col <= b.col }

fn ranges_overlap(a Range, b Range) bool {
	return pos_before(a.start, b.end) && pos_before(b.start, a.end)
}

fn pos_equal(a Pos, b Pos) bool { return a.line == b.line && a.col == b.col }

fn units(r rune, encoding Encoding) int {
	return match encoding {
		.utf8 { r.str().len }
		.utf16 {
			if r > 0xffff { 2 } else { 1 }
		}
		.utf32 { 1 }
	}
}

fn byte_offset(text &string, pos Pos, encoding Encoding) ?int {
	if pos.line < 0 || pos.col < 0 { return none }
	mut offset := 0
	mut line := 0
	for line < pos.line {
		index := text[offset..].index('\n') or { return none }
		offset += index + 1
		line++
	}
	mut column := 0
	for r in text[offset..].runes() {
		if column == pos.col { return offset }
		if r == `\n` || r == `\r` { return none }
		width := units(r, encoding)
		if column + width > pos.col { return none }
		column += width
		offset += r.str().len
	}
	return if column == pos.col { ?int(offset) } else { none }
}

fn convert_position(text string, pos Pos, from Encoding, to Encoding) Pos {
	if from == to { return pos }
	end := byte_offset(text, pos, from) or { return pos }
	start := byte_offset(text, Pos{ line: pos.line }, from) or { return pos }
	mut column := 0
	for r in text[start..end].runes() { column += units(r, to) }
	return Pos{ line: pos.line, col: column }
}

fn (s &DocSnap) position(t &Target, pos Pos) Pos {
	return convert_position(s.text.clone(), pos, .utf16, t.enc())
}

fn (s &DocSnap) range(t &Target, range Range) Range {
	return Range{ start: s.position(t, range.start), end: s.position(t, range.end) }
}

fn (s &DocSnap) pos_params(t &Target, pos Pos) json2.Any {
	return obj({
		'textDocument': s.ident()
		'position':     pos_json(s.position(t, pos))
	})
}

fn (s &DocSnap) asks(t &Target, pos Pos, services &Services) bool {
	if t.server.name != 'angular' { return true }
	offset := byte_offset(s.text.clone(), pos, .utf16) or { return false }
	result := services.external('angular::serves_position', obj({
		'language': json2.Any(s.language.clone())
		'text':     json2.Any(s.text.clone())
		'offset':   json2.Any(offset)
	})) or { return false }
	return j_bool(&result) or { false }
}

fn word_range_at(text string, pos Pos) ?Range {
	at := byte_offset(text.clone(), pos, .utf16) or { return none }
	mut start := at
	mut end := at
	for start > 0 && word_byte(text[start - 1]) { start-- }
	for end < text.len && word_byte(text[end]) { end++ }
	if start == end { return none }
	return Range{ start: Pos{ line: pos.line, col: pos.col - (at - start) }, end: Pos{ line: pos.line, col: pos.col + (end - at) } }
}

fn word_byte(c u8) bool {
	return (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || (c >= `0` && c <= `9`) || c in [
		`_`,
		`$`,
	]
}

fn apply_change(text string, change &AppliedChange) !string {
	start := byte_offset(text, change.range.start, .utf16) or { return failure(.invalid, 'edit start is outside the document') }
	end := byte_offset(text, change.range.end, .utf16) or { return failure(.invalid, 'edit end is outside the document') }
	if end < start { return failure(.invalid, 'edit range is reversed') }
	return text[..start] + change.text + text[end..]
}

fn did_change_content(sync_kind SyncKind, in_sync bool, key u8, events &map[u8][]json2.Any, mut full []json2.Any, text string) json2.Any {
	if !in_sync || sync_kind == .full {
		if full.len == 0 {
			full << obj({
				'text': json2.Any(text)
			})
		}
		return arr(full.clone())
	}
	values := events[key] or { []json2.Any{} }
	return arr(values.clone())
}

fn (m &LspManager) user_did_open(server &Server, path string, uri string, params json2.Any) {
	mut current := m.server(server.id) or { return }
	transient := current.transient[path] or { u64(0) }
	if transient == server.generation {
		current.transient.delete(path)
		m.save_server(current)
		m.notify(&Target{ server: server.clone() }, 'textDocument/didClose', obj({
			'textDocument': obj({
				'uri': json2.Any(uri)
			})
		}))
	}
	m.notify(&Target{ server: server.clone() }, 'textDocument/didOpen', params)
}

pub fn (m &LspManager) did_open(doc u64, path string, language string, version u32, text string) {
	_ = <-m.cell.get().document_gate
	defer { m.cell.get().document_gate <- true }
	if m.doc_version(doc) != none {
		m.side_effect('injections::close_injections', json2.Any(doc))
		m.close_document(doc)
	}
	servers := m.servers_for(language.clone(), path.clone())
	m.attach(doc, path.clone(), path_uri(path), language, version, text, servers)
	m.side_effect('injections::schedule_injections', json2.Any(doc))
}

pub fn (m &LspManager) did_open_virtual(doc u64, uri string, language string, version u32, text string) {
	_ = <-m.cell.get().document_gate
	defer { m.cell.get().document_gate <- true }
	if m.doc_version(doc) != none {
		m.side_effect('injections::close_injections', json2.Any(doc))
		m.close_document(doc)
	}
	if !uri.contains(':') { return }
	servers := if s := m.origin_server(uri.clone()) {
		[s.id]
	} else {
		m.servers_for(language.clone(), m.project_root())
	}
	m.attach(doc, uri.clone(), uri, language, version, text, servers)
}

fn (m &LspManager) attach(doc u64, path string, uri string, language string, version u32, text string, servers []u64) {
	mut compose := false
	if language == 'yaml' {
		value := m.external('compose::is_content_detected_compose_file', obj({
			'path': json2.Any(path.clone())
			'text': json2.Any(text.clone())
		})) or { json2.Any(false) }
		compose = j_bool(&value) or { false }
	}
	mut d := DocState{ canonical: canonical(path.clone()), path: path, uri: uri, language: language, version: int(version), text: text, changed: now_ms(), compose_detected: compose }
	for id in servers { d.servers << Attached{ server: id } }
	mut state := <-m.cell.get().state
	mut already := false
	for _, other in state.docs {
		if other.compose_detected && other.path == d.path { already = true }
	}
	state.docs[doc] = d
	m.cell.get().state <- state
	for id in servers {
		if server := m.server(id) {
			if server.running() { m.open_attached(doc, &server) }
		}
		m.ensure_started(id)
		if m.server_name(id) == 'gopls' {
			m.side_effect('go_mod::check_go_mod', obj({
				'doc':    json2.Any(doc)
				'server': json2.Any(id)
			}))
		}
		if compose && !already && m.server_name(id) == 'yaml-language-server' {
			m.reconfigure_soon()
		}
	}
	m.side_effect('pull::schedule_pull', obj({
		'doc':   json2.Any(doc)
		'delay': json2.Any(0)
	}))
}

fn (m &LspManager) open_attached(doc u64, server &Server) {
	mut state := <-m.cell.get().state
	mut d := (state.docs[doc] or {
		m.cell.get().state <- state
		return
	}).clone()
	params := d.did_open_params()
	for mut a in d.servers { if a.server == server.id { a.opened_gen = server.generation } }
	path := d.path.clone()
	uri := d.uri.clone()
	state.docs[doc] = d
	m.cell.get().state <- state
	if server.caps.open_close { m.user_did_open(server, path, uri, params) }
}

pub fn (m &LspManager) did_change(doc u64, version u32, changes &[]AppliedChange, full_text fn () string) {
	_ = <-m.cell.get().document_gate
	defer { m.cell.get().document_gate <- true }
	mut state := <-m.cell.get().state
	mut d := (state.docs[doc] or {
		m.cell.get().state <- state
		return
	}).clone()
	d.version = int(version)
	d.changed = now_ms()
	d.closing_labels = none
	mut targets := []Target{}
	for attached in d.servers {
		if s := state.servers[attached.server] {
			if s.running() && attached.opened_gen == ?u64(s.generation) && s.caps.sync_kind != .none {
				targets << Target{ server: s.clone() }
			}
		}
	}
	mut events := map[u8][]json2.Any{}
	mut in_sync := true
	for change in changes {
		for enc in [Encoding.utf8, .utf16, .utf32] {
			if !targets.any(it.server.caps.sync_kind == .incremental && it.enc() == enc) {
				continue
			}
			range := Range{ start: convert_position(d.text.clone(), change.range.start, .utf16, enc), end: convert_position(d.text.clone(), change.range.end, .utf16, enc) }
			key := encoding_key(enc)
			mut entries := (events[key] or { []json2.Any{} }).clone()
			entries << obj({
				'range': range_json(range)
				'text':  json2.Any(change.text.clone())
			})
			events[key] = entries
		}
		d.text = apply_change(d.text.clone(), change) or {
			in_sync = false
			break
		}
	}
	if !in_sync { d.text = full_text() }
	mut full := []json2.Any{}
	mut notifications := []json2.Any{}
	for target in targets {
		content := did_change_content(target.server.caps.sync_kind, in_sync, encoding_key(target.enc()), &events, mut full, d.text.clone())
		notifications << obj({
			'textDocument':   obj({
				'uri':     json2.Any(d.uri.clone())
				'version': json2.Any(d.version)
			})
			'contentChanges': content
		})
	}
	old_compose := d.compose_detected
	language := d.language.clone()
	path := d.path.clone()
	updated_text := d.text.clone()
	state.docs[doc] = d
	m.cell.get().state <- state
	for index, notification in notifications {
		target := targets[index].clone()
		m.notify(&target, 'textDocument/didChange', j_clone(&notification))
	}
	if language == 'yaml' {
		value := m.external('compose::is_content_detected_compose_file', obj({
			'path': json2.Any(path.clone())
			'text': json2.Any(updated_text)
		})) or { json2.Any(old_compose) }
		detected := j_bool(&value) or { old_compose }
		if detected != old_compose {
			mut locked := <-m.cell.get().state
			if current := locked.docs[doc] {
				mut next := current.clone()
				next.compose_detected = detected
				locked.docs[doc] = next
			}
			m.cell.get().state <- locked
			m.reconfigure_soon()
		}
	}
	m.side_effect('pull::schedule_pull', obj({
		'doc':   json2.Any(doc)
		'delay': json2.Any(150)
	}))
	m.side_effect('injections::invalidate_injections', json2.Any(doc))
	m.side_effect('injections::schedule_injections', json2.Any(doc))
}

fn encoding_key(enc Encoding) u8 {
	return match enc {
		.utf8 { u8(8) }
		.utf16 { u8(16) }
		.utf32 { u8(32) }
	}
}

pub fn (m &LspManager) resync_documents(id u64, generation u64) {
	server := m.server(id) or { return }
	if !server.running() || server.generation != generation || server.caps.sync_kind == .none {
		return
	}
	for _, doc in m.doc_states() {
		if doc.notebook != none || !doc.servers.any(it.server == id && it.opened_gen == ?u64(generation)) {
			continue
		}
		m.notify(&Target{ server: server.clone() }, 'textDocument/didChange', obj({
			'textDocument':   obj({
				'uri':     json2.Any(doc.uri.clone())
				'version': json2.Any(doc.version)
			})
			'contentChanges': arr([obj({
				'text': json2.Any(doc.text.clone())
			})])
		}))
	}
}

pub fn (m &LspManager) did_save(doc u64, text string) {
	mut state := <-m.cell.get().state
	mut d := (state.docs[doc] or {
		m.cell.get().state <- state
		return
	}).clone()
	d.text = text.clone()
	snapshot := d.clone()
	state.docs[doc] = d
	m.cell.get().state <- state
	for a in snapshot.servers {
		server := m.server(a.server) or { continue }
		if !server.running() || a.opened_gen != ?u64(server.generation) { continue }
		include := server.caps.save or { continue }
		mut params := obj({
			'textDocument': obj({
				'uri': json2.Any(snapshot.uri.clone())
			})
		})
		if include { j_put(mut params, 'text', json2.Any(text.clone())) }
		m.notify(&Target{ server: server.clone() }, 'textDocument/didSave', params)
	}
	for symbol in ['pull::schedule_pull', 'pull::pull_dependents', 'go_mod::go_mod_saved'] {
		m.side_effect(symbol.clone(), json2.Any(doc))
	}
}

pub fn (m &LspManager) did_close(doc u64) {
	_ = <-m.cell.get().document_gate
	defer { m.cell.get().document_gate <- true }
	m.side_effect('injections::close_injections', json2.Any(doc))
	m.close_document(doc)
}

fn (m &LspManager) close_document(doc u64) {
	m.side_effect('go_mod::Queries::cancel', json2.Any(doc))
	mut state := <-m.cell.get().state
	d := (state.docs[doc] or {
		m.cell.get().state <- state
		return
	}).clone()
	state.docs.delete(doc)
	mut compose_removed := d.compose_detected
	for _, other in state.docs {
		if other.compose_detected && other.path == d.path { compose_removed = false }
	}
	m.cell.get().state <- state
	if compose_removed { m.reconfigure_soon() }
	for a in d.servers {
		server := m.server(a.server) or { continue }
		m.side_effect('pull::forget_pulled', obj({
			'server': json2.Any(server.id)
			'path':   json2.Any(d.path.clone())
		}))
		if server.running() && a.opened_gen == ?u64(server.generation) && server.caps.open_close {
			m.notify(&Target{ server: server.clone() }, 'textDocument/didClose', obj({
				'textDocument': obj({
					'uri': json2.Any(d.uri.clone())
				})
			}))
		}
	}
}

fn (m &LspManager) snapshot(doc u64) !DocSnap {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	d := (state.docs[doc] or { return failure(.not_found, '${doc} is not open') }).clone()
	mut servers := []u64{}
	for a in d.servers {
		if d.notebook != none {
			s := (state.servers[a.server] or { continue }).clone()
			if !s.running() || a.opened_gen != ?u64(s.generation) { continue }
		}
		servers << a.server
	}
	return DocSnap{ version: d.version, path: d.path.clone(), uri: d.uri.clone(), language: d.language.clone(), text: d.text.clone(), servers: servers, changed: d.changed }
}

pub fn (m &LspManager) text_for_path(path string) ?string {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	for _, d in state.docs { if d.path == path { return d.text.clone() } }
	key := canonical(path.clone())
	for _, d in state.docs { if d.canonical == key { return d.text.clone() } }
	if d := state.virtual_docs[path] { return d.text.clone() }
	return none
}

struct Converter implements IClone {
	manager  LspManager
	encoding Encoding
}

fn (m &LspManager) conv(encoding Encoding) Converter {
	return Converter{ manager: m.clone(), encoding: encoding }
}

fn (converter &Converter) range(path string, range Range) Range {
	text := converter.manager.text_for_path(path) or { return range }
	return Range{ start: convert_position(text.clone(), range.start, converter.encoding, .utf16), end: convert_position(text, range.end, converter.encoding, .utf16) }
}

fn (m &LspManager) wait_ready(id u64, timeout time.Duration) ?Target {
	until := time.now().add(timeout)
	for {
		s := m.server(id) or { return none }
		if s.running() { return Target{ server: s } }
		if s.status != .starting || time.now() >= until { return none }
		time.sleep(5 * time.millisecond)
	}
	return none
}

struct ReadyReply {
	value ?Target
}

fn wait_target(m LspManager, id u64, ch chan ReadyReply) {
	ch <- ReadyReply{ value: m.wait_ready(id, start_wait) }
}

fn (m &LspManager) ready_targets(ids []u64, capability string) []Target {
	mut jobs := []chan ReadyReply{}
	for id in ids {
		ch := chan ReadyReply{cap: 1}
		jobs << ch
		spawn wait_target(m.clone(), id, ch)
	}
	mut targets := []Target{}
	for job in jobs {
		reply := <-job
		target := reply.value or { continue }
		if capability == '' || target.server.caps.has(capability.clone()) { targets << target }
	}
	return targets
}

fn (m &LspManager) unsupported(ids []u64, feature string) IError {
	mut names := []string{}
	for id in ids {
		if s := m.server(id) {
			if s.running() { names << s.name.clone() }
		}
	}
	return failure(.unavailable, if names.len == 0 {
		'no running language server supports ${feature}'
	} else {
		names.join(', ') + " doesn't support " + feature
	})
}

fn (m &LspManager) doc_targets(doc u64, feature string, capability string) !(DocSnap, []Target) {
	snap := m.snapshot(doc) or { return err }
	targets := m.ready_targets(snap.servers.clone(), capability)
	if targets.len == 0 { return m.unsupported(snap.servers.clone(), feature) }
	return snap, targets
}

fn rpc_err(server string, method string, e IError) IError {
	if e is LspError { return LspError{ kind: e.kind, message: e.message.clone() } }
	if e.code() in [-32800, -32801] { return cancelled() }
	return failure(.protocol, '${server}: ${method}: ${e.msg()}')
}

fn (m &LspManager) call(t &Target, method string, params json2.Any, cancel &CancellationToken, timeout time.Duration) !json2.Any {
	if cancel.is_cancelled() { return cancelled() }
	value := m.cell.get().services.request(t.server.peer, method.clone(), params, cancel, timeout) or { return rpc_err(t.server.name.clone(), method, err) }
	if cancel.is_cancelled() { return cancelled() }
	// normalize_uris is an unported helper; standard file URIs need no rewrite.
	normalized := m.external('virtual_doc::normalize_uris', j_clone(&value)) or { return value }
	return normalized
}

fn (m &LspManager) call_retrying(t &Target, method string, params json2.Any, timeout time.Duration) !json2.Any {
	token := new_cancellation_token()
	for attempt in 0 .. stale_retries + 1 {
		result := m.call(t, method.clone(), j_clone(&params), &token, timeout) or {
			if is_cancelled(err) && attempt < stale_retries {
				time.sleep(stale_retry_delay)
				continue
			}
			return err
		}
		return result
	}
	return cancelled()
}
