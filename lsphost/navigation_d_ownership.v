module lsphost

import os

pub fn lsp_file_references(host &Host, window &string, request u64, doc u64) ![]Location {
	p := host.project(window) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	check_cancel(&token) or { return err }
	r := p.server(ServerRequest{ op: .file_references, doc: doc }, &token) or { return err }
	check_cancel(&token) or { return err }
	return r.locations.clone()
}

struct IndexedPosition {
	index int
	pos   Pos
}

struct ImplementationJob {
	target  u64
	entries []IndexedPosition
	result  chan ServerOutcome
}

pub fn lsp_implementations(host &Host, window &string, request u64, doc u64, positions []Pos) ![][]Location {
	p := host.project(window) or { return err }
	first := if positions.len > 0 { positions[0] } else { Pos{} }
	_, token := begin_position_request(host, window, request, doc, first) or { return err }
	mut groups := map[u64][]IndexedPosition{}
	for index, pos in positions {
		r := p.server(ServerRequest{ op: .injected_document, doc: doc, pos: pos }, &token) or {
			host.end_request(request)
			return err
		}
		groups[r.doc] << IndexedPosition{ index: index, pos: pos }
	}
	if groups.len == 0 { groups[doc] = []IndexedPosition{} }
	mut targets := groups.keys()
	targets.sort()
	mut jobs := []ImplementationJob{}
	for target in targets {
		entries := groups[target].clone()
		mut points := []Pos{}
		for e in entries { points << e.pos }
		jobs << ImplementationJob{ target: target, entries: entries, result: start_server(&p, ServerRequest{ op: .implementations, doc: target, positions: points }, &token) }
	}
	mut out := [][]Location{len: positions.len}
	mut errors := []HostError{}
	mut succeeded := false
	for job in jobs {
		result := <-job.result
		if e := result.error_value {
			if errors.len == 0 { errors << e.clone() }
			continue
		}
		succeeded = true
		for i, entry in job.entries {
			if i >= result.reply.grouped_locations.len { break }
			out[entry.index] = result.reply.grouped_locations[i].clone()
		}
	}
	mut result := if succeeded {
		ServerOutcome{ reply: ServerReply{ grouped_locations: out } }
	} else {
		ServerOutcome{ error_value: errors[0].clone() }
	}
	if token.is_cancelled() { result = ServerOutcome{ error_value: error_record(cancelled()) } }
	host.end_request(request)
	if d := plugin_providers(host, window, doc, .implementation) {
		r := provider_server(&result) or { return err }
		mut merged := [][]Location{cap: positions.len}
		for i, pos in positions {
			found := plugin_call(&p, PluginRequest{ op: .implementation, document: d.clone(), pos: pos }, &token)
			server := if i < r.grouped_locations.len {
				r.grouped_locations[i].clone()
			} else {
				[]Location{}
			}
			merged << merge_language_locations(server, &found.locations)
		}
		return merged
	}
	r := result.value() or { return err }
	return r.grouped_locations.clone()
}

pub fn lsp_implementation_locations(host &Host, window &string, request u64, doc u64, pos Pos, targets []Location) ![]Location {
	p := host.project(window) or { return err }
	_, token := begin_position_request(host, window, request, doc, pos) or { return err }
	defer { host.end_request(request) }
	r := p.server(ServerRequest{ op: .implementation_locations, doc: doc, pos: pos, locations: targets }, &token) or { return err }
	return r.locations.clone()
}

pub fn lsp_goto_implementation(host &Host, window &string, request u64, doc u64, pos Pos, on_partial fn ([]Location)) ![]Location {
	p := host.project(window) or { return err }
	target, token := begin_position_request(host, window, request, doc, pos) or { return err }
	result := query(&p, ServerRequest{ op: .goto_implementation, doc: target, pos: pos, partial_locations: on_partial }, &token)
	host.end_request(request)
	if d := plugin_providers(host, window, doc, .implementation) {
		found := plugin_call(&p, PluginRequest{ op: .implementation, document: d, pos: pos }, &token)
		r := provider_server(&result) or { return err }
		return merge_language_locations(r.locations.clone(), &found.locations)
	}
	r := result.value() or { return err }
	return r.locations.clone()
}

fn indexed_symbol(host &Host, window &string, doc u64, pos Pos) ![]IndexedSymbol {
	p := host.project(window) or { return err }
	if !p.cell.get().services.has_plugin_host() { return []IndexedSymbol{} }
	snap := p.snapshot(doc) or { return []IndexedSymbol{} }
	token := new_cancellation_token()
	real := os.real_path(snap.path)
	d := ProviderDocument{ ...provider_document(&snap), path: real }
	r := p.plugin(PluginRequest{ op: .indexed_symbol, document: d, pos: pos }, &token) or { return err }
	if symbol := r.navigation { return [symbol.clone()] }
	return []IndexedSymbol{}
}

pub fn validate_indexed_symbol(project &Project, symbol &IndexedSymbol, token &CancellationToken) ! {
	root := project.root()
	for file in symbol.files {
		check_cancel(token) or { return err }
		path := simplify_path(&file.path)
		real := os.real_path(path)
		real_root := os.real_path(root)
		if !os.exists(path) || !contains_path(&real_root, &real) || real != path { return stale() }
		snapshot := if snap := project.by_path(&path) {
			if snap.large { return stale() }
			if version := file.version {
				if version != snap.version { return stale() }
			}
			snap.clone()
		} else {
			reply := project.document(DocumentRequest{ op: .load_file, path: path.clone(), limit: max_document_bytes }, token) or { return stale() }
			if reply.snapshot.binary || reply.snapshot.large { return stale() }
			reply.snapshot.clone()
		}
		if snapshot.text.len > max_document_bytes || project.cell.get().services.hash_snapshot(&snapshot.text) != file.hash {
			return stale()
		}
		for range in file.ranges {
			for pos in [range.start, range.end] {
				utf16_offset(&snapshot.text, Pos(pos)) or { return failure(.invalid_input, 'indexed name is not on a UTF-16 character boundary') }
			}
		}
	}
}

pub fn lsp_references(host &Host, window &string, request u64, doc u64, pos Pos, include_declaration bool, project_wide bool, libraries bool, on_partial fn (References)) !References {
	p := host.project(window) or { return err }
	target, token := begin_position_request(host, window, request, doc, pos) or { return err }
	defer { host.end_request(request) }
	symbols := if target == doc {
		indexed_symbol(host, window, doc, pos) or { return err }
	} else {
		[]IndexedSymbol{}
	}
	if symbols.len > 0 {
		validate_indexed_symbol(&p, &symbols[0], &token) or { return err }
		on_partial(merge_indexed_references(References{}, &symbols[0]))
	}
	callback_symbols := symbols.clone()
	callback := fn [callback_symbols, on_partial] (refs References) {
		if callback_symbols.len > 0 {
			on_partial(merge_indexed_references(refs, &callback_symbols[0]))
		} else {
			on_partial(refs)
		}
	}
	result := query(&p, ServerRequest{ op: .references, doc: target, pos: pos, include_declaration: include_declaration, project_wide: project_wide, libraries: libraries, partial_references: callback }, &token)
	check_cancel(&token) or { return err }
	if symbols.len == 0 {
		r := result.value() or { return err }
		return r.references.clone()
	}
	server := if e := result.error_value {
		incomplete := indexed_lsp_error(e.clone()) or { return err }
		References{ incomplete: incomplete.value }
	} else {
		result.reply.references.clone()
	}
	validate_indexed_symbol(&p, &symbols[0], &token) or { return err }
	return merge_indexed_references(server, &symbols[0])
}

fn indexed_code_identifier(host &Host, window &string, doc u64, range Range, token &CancellationToken) ![]HostError {
	p := host.project(window) or { return err }
	check_cancel(token) or { return err }
	snap := p.snapshot(doc) or { return err }
	if snap.large { return []HostError{} }
	identifier := identifier_at(&p, &snap, range, token)
	check_cancel(token) or { return err }
	if !identifier { return []HostError{} }
	language := if reply := p.document(DocumentRequest{ op: .language_name, text: snap.language.clone() }, token) {
		if reply.language != '' { reply.language.clone() } else { snap.language.clone() }
	} else {
		snap.language.clone()
	}
	return [HostError{ kind: .invalid_input, message: "The ${language} language server can't rename this symbol; renaming only the plugin's indexed names would leave it half renamed" }]
}

pub fn lsp_prepare_rename(host &Host, window &string, doc u64, pos Pos) ![]Range {
	symbols := indexed_symbol(host, window, doc, pos) or { return err }
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	if symbols.len > 0 {
		refusal := indexed_code_identifier(host, window, doc, symbols[0].range, &token) or { return err }
		if refusal.len > 0 {
			p.server(ServerRequest{ op: .prepare_rename, doc: doc, pos: pos }, &token) or {
				missing := indexed_lsp_error(err) or { return err }
				if missing.value == none { return refusal[0].clone() }
			}
		}
		validate_indexed_symbol(&p, &symbols[0], &token) or { return err }
		return [symbols[0].range]
	}
	r := p.server(ServerRequest{ op: .prepare_rename, doc: doc, pos: pos }, &token) or { return err }
	if range := r.range { return [range] }
	return []Range{}
}

struct NativeRename {
	outcome ServerOutcome
	owned   bool
}

fn native_rename(project &Project, doc u64, pos Pos, new_name &string, symbols &[]IndexedSymbol, token &CancellationToken) NativeRename {
	if symbols.len > 0 {
		check_cancel(token) or { return NativeRename{ outcome: ServerOutcome{ error_value: error_record(err) } } }
		r := project.server(ServerRequest{ op: .prepare_rename, doc: doc, pos: pos }, token) or { return NativeRename{ outcome: ServerOutcome{ error_value: error_record(err) } } }
		if r.range == none || (r.range or { Range{} }) != symbols[0].range {
			return NativeRename{ outcome: ServerOutcome{} }
		}
		return NativeRename{ outcome: query(project, ServerRequest{ op: .rename, doc: doc, pos: pos, name: new_name.clone() }, token), owned: true }
	}
	return NativeRename{ outcome: query(project, ServerRequest{ op: .rename, doc: doc, pos: pos, name: new_name.clone() }, token) }
}

pub fn lsp_rename(host &Host, window &string, request u64, doc u64, pos Pos, new_name string) !Renamed {
	p := host.project(window) or { return err }
	version := p.version(doc) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	symbols := indexed_symbol(host, window, doc, pos) or { return err }
	native := native_rename(&p, doc, pos, &new_name, &symbols, &token)
	check_cancel(&token) or { return err }
	mut renamed := native.outcome.reply.renamed.clone()
	if e := native.outcome.error_value {
		if symbols.len == 0 || native.owned { return e.clone() }
		incomplete := indexed_lsp_error(e.clone()) or { return err }
		if incomplete.value == none {
			refusal := indexed_code_identifier(host, window, doc, symbols[0].range, &token) or { return err }
			if refusal.len > 0 { return refusal[0].clone() }
		}
		renamed = Renamed{ incomplete: incomplete.value }
	}
	if native.owned && !renamed.edit.files.any(it.kind != .edit || it.edits.len > 0) {
		return failure(.invalid_input, 'Native server declined rename')
	}
	if p.version(doc) or { return err } != version {
		return failure(.out_of_sync, 'document changed while computing rename; request it again')
	}
	if symbols.len > 0 { merge_indexed_rename(mut renamed, &symbols[0], &new_name, &p) }
	prepared := p.document(DocumentRequest{ op: .prepare_edit, edit: renamed.edit.clone() }, &token) or { return err }
	renamed.edit = prepared.edit.clone()
	if symbols.len > 0 { validate_indexed_symbol(&p, &symbols[0], &token) or { return err } }
	check_cancel(&token) or { return err }
	return renamed
}
