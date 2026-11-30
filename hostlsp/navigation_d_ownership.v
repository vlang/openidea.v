module hostlsp

import os

pub fn merge_language_locations(server []Location, plugin []Location) []Location {
	mut out := server.clone()
	for location in plugin { if location !in out { out << location.clone() } }
	return out.clone()
}

pub fn merge_language_highlights(server []Highlight, plugin []PluginHighlight) []Highlight {
	mut out := server.clone()
	for item in plugin {
		mut seen := false
		for native in out {
			if native.range == item.range {
				seen = true
				break
			}
		}
		if !seen {
			out << Highlight{
				range: item.range
				kind:  match item.kind {
					'read' { .read }
					'write' { .write }
					else { .text }
				}
			}
		}
	}
	return out.clone()
}

fn generated_helper(l &Location) bool {
	path := l.path.replace('\\', '/')
	file := path.all_after_last('/')
	return file.starts_with('_ide_helper') || file == '.phpstorm.meta.php' || path.contains('/vendor/_laravel_ide')
}

pub fn without_generated_helpers(locations []Location) []Location {
	mut real := []Location{}
	for l in locations { if !generated_helper(&l) { real << l.clone() } }
	return if real.len == 0 { locations.clone() } else { real.clone() }
}

pub fn definition_targets(server &Answer, plugin []Location, in_string bool) ![]Location {
	if plugin.len == 0 {
		r := server.unwrap() or { return err }
		return without_generated_helpers(r.locations.clone())
	}
	if in_string { return plugin.clone() }
	mut out := plugin.clone()
	for location in without_generated_helpers(server.reply.locations.clone()) {
		mut same := false
		for p in plugin {
			if p.path == location.path && p.range.start.line == location.range.start.line {
				same = true
				break
			}
		}
		if !same { out << location.clone() }
	}
	return out.clone()
}

pub fn lsp_goto(h &Host, window string, doc u64, pos Pos, kind GotoKind) ![]Location {
	h.require_trust(window.clone()) or { return err }
	target := position_document(h, window.clone(), doc, pos) or { return err }
	if target == doc && kind == .definition && h.cell.get().services.has_plugins() && !on_declaration_name(h, window.clone(), doc, pos) {
		if snap := h.snapshot(window.clone(), doc) {
			if snap.has_identity {
				project := h.project(window.clone()) or { return err }
				callback_host := h.clone()
				callback_window := window.clone()
				versions := fn [callback_host, callback_window] (path string) ?u32 {
					id := callback_host.cell.get().services.by_path(callback_window.clone(), path) or { return none }
					return callback_host.version(callback_window.clone(), id) or { return none }
				}
				p := h.optional_plugin(.navigation_at, Call{ window: window.clone(), doc: doc, pos: pos, root: project.root.clone(), path: snap.path.clone(), version: snap.version, version_for_path: versions })
				if found := p.navigation { return found.targets.clone() }
			}
		}
	}
	server := h.simple_answer(.goto_, Call{ window: window.clone(), doc: target, pos: pos, goto_kind: kind })
	if kind in [.implementation, .type_definition] {
		provider := if kind == .implementation {
			ProviderKind.implementation
		} else {
			ProviderKind.type_definition
		}
		op := if kind == .implementation {
			PluginOperation.implementation
		} else {
			PluginOperation.type_definition
		}
		if d := plugin_providers(h, window.clone(), doc, provider) {
			p := h.optional_plugin(op, Call{ window: window.clone(), doc: doc, provider: d, pos: pos })
			r := provider_server(&server) or { return err }
			return merge_language_locations(r.locations.clone(), p.locations.clone())
		}
		r := server.unwrap() or { return err }
		return r.locations.clone()
	}
	if kind != .definition {
		r := server.unwrap() or { return err }
		return r.locations.clone()
	}
	mut found := []Location{}
	if maven := h.query(.maven_placeholder, Call{ window: window.clone(), doc: doc, pos: pos }) {
		if location := maven.location { found << location }
	}
	if d := plugin_providers(h, window.clone(), doc, .definition) {
		p := h.optional_plugin(.definition, Call{ window: window.clone(), doc: doc, provider: d, pos: pos })
		found << p.locations.clone()
	}
	in_string := found.len > 0 && in_string_literal(h, window.clone(), doc, pos)
	return definition_targets(&server, found, in_string) or { return err }
}

pub fn plugin_line_markers(h &Host, window string, doc u64) ![]LineMarkerInfo {
	h.require_trust(window.clone()) or { return err }
	d := plugin_providers(h, window.clone(), doc, .line_markers) or { return []LineMarkerInfo{} }
	p := h.optional_plugin(.line_markers, Call{ window: window, doc: doc, provider: d })
	return p.markers.clone()
}

pub fn lsp_file_references(h &Host, window string, request u64, doc u64) ![]Location {
	r := h.request(.file_references, request, Call{ window: window, doc: doc }) or { return err }
	return r.locations.clone()
}

pub fn lsp_implementations(h &Host, window string, request u64, doc u64, positions []Pos) ![][]Location {
	first := if positions.len > 0 { positions[0] } else { Pos{} }
	_, cancel := begin_position_request(h, window.clone(), request, doc, first) or { return err }
	defer { h.end_request(request) }
	mut groups := map[u64][]int{}
	for i, pos in positions {
		r := h.run(.injected_document, &Call{ window: window.clone(), doc: doc, pos: pos }, &cancel) or { return err }
		groups[r.doc] << i
	}
	if groups.len == 0 { groups[doc] = []int{} }
	mut out := [][]Location{len: positions.len}
	mut first_error := ?HostError(none)
	mut succeeded := false
	mut ids := groups.keys()
	ids.sort()
	workers := chan thread GroupAnswer{cap: ids.len}
	defer { workers.close() }
	for id in ids {
		indices := groups[id]
		mut points := []Pos{}
		for i in indices { points << positions[i] }
		worker := spawn implementation_worker(h.clone(), Call{ window: window.clone(), doc: id, positions: points }, indices.clone(), cancel.clone())
		workers <- worker
	}
	for _ in ids {
		worker := <-workers
		result := worker.wait()
		if failure := result.answer.failure {
			if first_error == none { first_error = failure }
			continue
		}
		succeeded = true
		for j, found in result.answer.reply.groups {
			if j < result.indices.len { out[result.indices[j]] = found.clone() }
		}
	}
	if cancel.is_cancelled() { return cancelled() }
	mut server := Answer{ reply: Reply{ groups: out.clone() } }
	if !succeeded { server = Answer{ failure: first_error } }
	if d := plugin_providers(h, window.clone(), doc, .implementation) {
		base := provider_server(&server) or { return err }
		out = base.groups.clone()
		for out.len < positions.len { out << []Location{} }
		for i, pos in positions {
			p := h.optional_plugin(.implementation, Call{ window: window.clone(), doc: doc, provider: d.clone(), pos: pos })
			out[i] = merge_language_locations(out[i].clone(), p.locations.clone())
		}
		return out.clone()
	}
	r := server.unwrap() or { return err }
	return r.groups.clone()
}

pub fn lsp_implementation_locations(h &Host, window string, request u64, doc u64, pos Pos, targets []Location) ![]Location {
	_, cancel := begin_position_request(h, window.clone(), request, doc, pos) or { return err }
	defer { h.end_request(request) }
	r := h.run(.implementation_locations, &Call{ window: window, doc: doc, pos: pos, targets: targets }, &cancel) or { return err }
	return r.locations.clone()
}

pub fn lsp_goto_implementation(h &Host, window string, request u64, doc u64, pos Pos, on_partial fn ([]Location)) ![]Location {
	target, cancel := begin_position_request(h, window.clone(), request, doc, pos) or { return err }
	defer { h.end_request(request) }
	server := h.answer(.goto_implementation, &Call{ window: window.clone(), doc: target, pos: pos, on_locations: on_partial }, &cancel)
	if d := plugin_providers(h, window.clone(), doc, .implementation) {
		p := h.optional_plugin(.implementation, Call{ window: window, doc: doc, provider: d, pos: pos })
		r := provider_server(&server) or { return err }
		return merge_language_locations(r.locations.clone(), p.locations.clone())
	}
	r := server.unwrap() or { return err }
	return r.locations.clone()
}

pub fn indexed_lsp_error(error HostError) !Maybe[ReferencesIncomplete] {
	return match error.kind {
		.not_found, .unavailable { Maybe[ReferencesIncomplete]{} }
		.protocol { Maybe[ReferencesIncomplete]{ value: .server_failed } }
		else { return error }
	}
}

pub fn indexed_symbol(h &Host, window string, doc u64, pos Pos) !Maybe[IndexedSymbol] {
	if !h.cell.get().services.has_plugins() { return Maybe[IndexedSymbol]{} }
	p := h.project(window.clone()) or { return err }
	snap := h.snapshot(window.clone(), doc) or { return Maybe[IndexedSymbol]{} }
	if !snap.has_identity { return Maybe[IndexedSymbol]{} }
	reply := h.optional_plugin(.indexed_symbol, Call{ window: window, doc: doc, pos: pos, root: p.root.clone(), path: os.real_path(snap.path.clone()) })
	return Maybe[IndexedSymbol]{ value: reply.symbol }
}

pub fn validate_indexed_symbol(h &Host, window string, symbol &IndexedSymbol, cancel &CancellationToken) ! {
	p := h.project(window.clone()) or { return err }
	root := os.real_path(p.root.clone())
	for file in symbol.files {
		if cancel.is_cancelled() { return cancelled() }
		path := simplified_path(file.path.clone())
		real := resolve_target(path.clone(), 40) or { return stale('indexed document changed; wait for indexing and try again') }
		if !within(root.clone(), real.clone()) || real != path {
			return stale('indexed document changed; wait for indexing and try again')
		}
		mut text := ''
		if id := h.cell.get().services.by_path(window.clone(), path.clone()) {
			snap := h.snapshot(window.clone(), id) or { return err }
			if snap.large {
				return stale('indexed document changed; wait for indexing and try again')
			}
			if version := file.version {
				if version != snap.version {
					return stale('indexed document changed; wait for indexing and try again')
				}
			}
			text = snap.text.clone()
		} else {
			if os.file_size(path.clone()) > u64(max_document_bytes) {
				return stale('indexed document changed; wait for indexing and try again')
			}
			text = os.read_file(path.clone()) or { return stale('indexed document changed; wait for indexing and try again') }
			if text.contains('\x00') {
				return stale('indexed document changed; wait for indexing and try again')
			}
		}
		if text.len > max_document_bytes || snapshot_hash(text.clone()) != file.hash {
			return stale('indexed document changed; wait for indexing and try again')
		}
		for range in file.ranges {
			for pos in [range.start, range.end] {
				utf16_offset(text.clone(), pos) or { return failure(.invalid, 'indexed name is not on a UTF-16 character boundary') }
			}
		}
	}
}

fn same_location(a &Location, b &Location) bool {
	return simplified_path(a.path.clone()) == simplified_path(b.path.clone()) && a.range == b.range && a.uri == b.uri
}

pub fn merge_indexed_references(server References, symbol &IndexedSymbol) References {
	mut out := server.clone()
	for file in symbol.files {
		for range in file.ranges {
			location := Location{ path: file.path.clone(), range: range }
			mut seen := false
			for present in out.locations {
				if same_location(&present, &location) {
					seen = true
					break
				}
			}
			if !seen { out.locations << location.clone() }
		}
	}
	return out.clone()
}

pub fn lsp_references(h &Host, window string, request u64, doc u64, pos Pos, include_declaration bool, project_wide bool, libraries bool, on_partial fn (References)) !References {
	target, cancel := begin_position_request(h, window.clone(), request, doc, pos) or { return err }
	defer { h.end_request(request) }
	mut symbol := Maybe[IndexedSymbol]{}
	if target == doc { symbol = indexed_symbol(h, window.clone(), doc, pos) or { return err } }
	if indexed := symbol.clone().value {
		validate_indexed_symbol(h, window.clone(), &indexed, &cancel) or { return err }
		on_partial(merge_indexed_references(References{}, &indexed))
	}
	stream_symbol := symbol.clone()
	stream := fn [stream_symbol, on_partial] (refs References) {
		if indexed := stream_symbol.clone().value {
			on_partial(merge_indexed_references(refs, &indexed))
		} else {
			on_partial(refs)
		}
	}
	answer := h.answer(.references, &Call{ window: window.clone(), doc: target, pos: pos, include_declaration: include_declaration, project_wide: project_wide, libraries: libraries, on_references: stream }, &cancel)
	if cancel.is_cancelled() { return cancelled() }
	if indexed := symbol.clone().value {
		mut result := answer.reply.references.clone()
		if e := answer.failure {
			incomplete := indexed_lsp_error(e) or { return err }
			result = References{ incomplete: incomplete.value }
		}
		validate_indexed_symbol(h, window.clone(), &indexed, &cancel) or { return err }
		return merge_indexed_references(result, &indexed)
	}
	r := answer.unwrap() or { return err }
	return r.references.clone()
}

pub fn lsp_document_highlights(h &Host, window string, doc u64, pos Pos) ![]Highlight {
	h.require_trust(window.clone()) or { return err }
	target := position_document(h, window.clone(), doc, pos) or { return err }
	server := h.simple_answer(.document_highlights, Call{ window: window.clone(), doc: target, pos: pos })
	if d := plugin_providers(h, window.clone(), doc, .document_highlights) {
		p := h.optional_plugin(.document_highlights, Call{ window: window, doc: doc, provider: d, pos: pos })
		r := provider_server(&server) or { return err }
		return merge_language_highlights(r.highlights.clone(), p.highlights.clone())
	}
	r := server.unwrap() or { return err }
	return r.highlights.clone()
}

pub fn indexed_code_identifier(h &Host, window string, doc u64, range Range, cancel &CancellationToken) !Maybe[HostError] {
	if cancel.is_cancelled() { return cancelled() }
	snap := h.snapshot(window, doc) or { return err }
	if snap.large { return Maybe[HostError]{} }
	identifier := identifier_at(h, &snap, range, cancel)
	if cancel.is_cancelled() { return cancelled() }
	if !identifier { return Maybe[HostError]{} }
	language := if snap.language_name.len > 0 {
		snap.language_name.clone()
	} else {
		snap.language.clone()
	}
	return Maybe[HostError]{ value: failure(.invalid, "The ${language} language server can't rename this symbol; renaming only the plugin's indexed names would leave it half renamed") }
}
