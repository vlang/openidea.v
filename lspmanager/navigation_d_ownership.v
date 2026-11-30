module lspmanager

import os
import time
import x.json2

fn goto_method(kind GotoKind) (string, string, string) {
	return match kind {
		.definition { 'textDocument/definition', 'definitionProvider', 'go to definition' }
		.declaration { 'textDocument/declaration', 'declarationProvider', 'go to declaration' }
		.type_definition {
			'textDocument/typeDefinition', 'typeDefinitionProvider', 'go to type definition'
		}
		.implementation {
			'textDocument/implementation', 'implementationProvider', 'go to implementation'
		}
	}
}

fn goto_is_empty(value &json2.Any) bool {
	if value is json2.Null { return true }
	if value is []json2.Any { return value.len == 0 }
	return false
}

pub fn merge_locations(first []Location, more []Location) []Location {
	mut out := first.clone()
	for location in more {
		if !out.any(it.path == location.path && it.range.start == location.range.start) {
			out << location.clone()
		}
	}
	return out
}

fn decode_uri(uri string) string {
	return uri.replace('%20', ' ').replace('%23', '#').replace('%3F', '?').replace('%25', '%')
}

fn parse_location(value &json2.Any) ?Location {
	uri := j_text(value, 'uri') or { j_text(value, 'targetUri') or { j_text(value, 'path') or { return none } } }
	r := j_get(value, 'targetSelectionRange') or { field(value, 'range') }
	range := json_range(&r)
	if uri.starts_with('file://') { return Location{ path: decode_uri(uri[7..]), range: range } }
	if uri.contains(':') && !os.is_abs_path(uri) {
		return Location{ path: uri.clone(), uri: uri, range: range }
	}
	return Location{ path: uri, range: range }
}

fn (m &LspManager) locations(t &Target, value &json2.Any) []Location {
	entries := if value is []json2.Any {
		j_array(value)
	} else if value is json2.Null {
		[]json2.Any{}
	} else {
		[j_clone(value)]
	}
	mut out := []Location{}
	for item in entries {
		mut location := parse_location(&item) or { continue }
		if t.enc() != .utf16 {
			converter := m.conv(t.enc())
			location = Location{ path: location.path.clone(), uri: location.uri, range: converter.range(location.path.clone(), location.range) }
		}
		out << location
	}
	return out
}

fn locations_json(locations &[]Location) json2.Any {
	mut out := []json2.Any{}
	for loc in locations {
		mut value := obj({
			'path':  json2.Any(loc.path.clone())
			'range': range_json(loc.range)
		})
		if uri := loc.uri { j_put(mut value, 'uri', json2.Any(uri.clone())) }
		out << value
	}
	return arr(out)
}

fn identifier_at(text string, pos Pos) ?string {
	range := word_range_at(text.clone(), pos) or { return none }
	start := byte_offset(text.clone(), range.start, .utf16) or { return none }
	end := byte_offset(text.clone(), range.end, .utf16) or { return none }
	return text[start..end].clone()
}

fn (m &LspManager) library_sources(snap &DocSnap, pos Pos, locations []Location) []Location {
	name := identifier_at(snap.text.clone(), pos) or { ''.to_owned() }
	mut out := []Location{}
	for location in locations {
		uri := location.uri or {
			out << location.clone()
			continue
		}
		if uri.starts_with('jdt://contents/') && uri.contains('.class') {
			source := m.external('library_source::project_class_source', obj({
				'root': json2.Any(m.project_root())
				'uri':  json2.Any(uri.clone())
			})) or {
				out << location.clone()
				continue
			}
			path := j_string(&source) or {
				out << location.clone()
				continue
			}
			text := os.read_file(path) or { ''.to_owned() }
			found := m.external('library_source::declaration_range', obj({
				'text': json2.Any(text)
				'name': json2.Any(name.clone())
			})) or { j_null() }
			out << Location{ path: path, range: json_range(&found) }
		} else if uri.starts_with('jar:') && uri.ends_with('.class') {
			source := m.external('library_source::class_source', obj({
				'uri': json2.Any(uri.clone())
			})) or {
				out << location.clone()
				continue
			}
			source_uri := txt(&source, 'uri')
			if source_uri == '' {
				out << location.clone()
				continue
			}
			text := txt(&source, 'text')
			found := m.external('library_source::declaration_range', obj({
				'text': json2.Any(text)
				'name': json2.Any(name.clone())
			})) or { j_null() }
			out << Location{ path: source_uri.clone(), uri: source_uri, range: json_range(&found) }
		} else {
			out << location.clone()
		}
	}
	return out
}

fn (m &LspManager) call_while_loading(t &Target, method string, params json2.Any, cancel &CancellationToken) !json2.Any {
	until := time.now().add(10 * time.second)
	for {
		result := m.call(t, method.clone(), j_clone(&params), cancel, default_timeout) or { return err }
		current := m.server(t.server.id) or { return result }
		if !goto_is_empty(&result) || !current.loading || time.now() >= until { return result }
		time.sleep(100 * time.millisecond)
	}
	return j_null()
}

pub fn (m &LspManager) goto(doc u64, pos Pos, kind GotoKind) ![]Location {
	if kind == .definition {
		snap := m.snapshot(doc) or { return err }
		token := new_cancellation_token()
		config := m.configuration_navigation(&snap, pos, false, false, &token) or { return err }
		if found := config.value {
			if found.locations.len > 0 { return found.locations.clone() }
		}
		vue := m.external('vue_refs::vue_ref_navigation', obj({
			'doc':      json2.Any(doc)
			'position': pos_json(pos)
		})) or { j_null() }
		if vue !is json2.Null {
			mut out := []Location{}
			for value in j_array(&vue) { if loc := parse_location(&value) { out << loc } }
			return out
		}
	}
	method, cap, feature := goto_method(kind)
	snap, targets := m.doc_targets(doc, feature, cap) or { return err }
	token := new_cancellation_token()
	return m.goto_in(&snap, targets, method, pos, &token, none) or { return err }
}

pub fn (m &LspManager) goto_implementation(doc u64, pos Pos, cancel &CancellationToken, partial Partial) ![]Location {
	method, cap, feature := goto_method(.implementation)
	snap, targets := m.doc_targets(doc, feature, cap) or { return err }
	return m.goto_in(&snap, targets, method, pos, cancel, partial) or { return err }
}

struct LocationsReply {
	values      []Location
	error_value ?LspError
}

fn implementation_worker(m LspManager, snap DocSnap, targets []Target, pos Pos, token CancellationToken, ch chan LocationsReply) {
	values := m.goto_in(&snap, targets, 'textDocument/implementation', pos, &token, none) or {
		ch <- LocationsReply{ error_value: error_record(err) }
		return
	}
	ch <- LocationsReply{ values: values }
}

pub fn (m &LspManager) implementations(doc u64, positions &[]Pos, cancel &CancellationToken) ![][]Location {
	_, cap, feature := goto_method(.implementation)
	snap, targets := m.doc_targets(doc, feature, cap) or { return err }
	mut result := [][]Location{}
	mut first_error := ?LspError(none)
	mut successes := 0
	for offset := 0; offset < positions.len; offset += implementation_concurrency {
		mut jobs := []chan LocationsReply{}
		limit := if offset + implementation_concurrency < positions.len {
			offset + implementation_concurrency
		} else {
			positions.len
		}
		for i in offset .. limit {
			ch := chan LocationsReply{cap: 1}
			jobs << ch
			spawn implementation_worker(m.clone(), snap.clone(), targets.clone(), positions[i], cancel.clone(), ch)
		}
		for job in jobs {
			reply := <-job
			if e := reply.error_value {
				if first_error == none { first_error = e.clone() }
				result << []Location{}
			} else {
				successes++
				result << reply.values.clone()
			}
		}
	}
	if cancel.is_cancelled() { return cancelled() }
	if positions.len > 0 && successes == 0 {
		if e := first_error { return e.clone() }
	}
	return result
}

fn (m &LspManager) java_source_implementations(snap &DocSnap, t &Target, pos Pos, cancel &CancellationToken) SourceImplementations {
	if t.server.name != 'jdtls' || java_implementations !in t.server.caps.commands {
		return SourceImplementations{}
	}
	at := snap.position(t, pos)
	result := m.call(t, 'workspace/executeCommand', obj({
		'command':   json2.Any(java_implementations)
		'arguments': arr([json2.Any(snap.uri.clone()), json2.Any(at.line), json2.Any(at.col)])
	}), cancel, default_timeout) or { return SourceImplementations{} }
	raw := field(&result, 'locations')
	locations := m.library_sources(snap, pos, m.locations(t, &raw))
	m.note_locations(t.server.id, &locations)
	return SourceImplementations{ locations: locations, complete: j_flag(&result, 'complete') }
}

fn (m &LspManager) java_implementation_locations(snap &DocSnap, t &Target, pos Pos, locations []Location, cancel &CancellationToken) []Location {
	if t.server.name != 'jdtls' || java_implementation_locations !in t.server.caps.commands {
		return locations
	}
	mut ids := []int{}
	mut uris := []string{}
	for i, location in locations {
		if uri := location.uri {
			if uri.starts_with('jdt:') && location.range.start.line == 0 {
				ids << i
				uris << uri.clone()
			}
		}
	}
	if ids.len == 0 { return locations }
	at := snap.position(t, pos)
	result := m.call(t, 'workspace/executeCommand', obj({
		'command':   json2.Any(java_implementation_locations)
		'arguments': arr([json2.Any(snap.uri.clone()), json2.Any(at.line), json2.Any(at.col),
			j_values_strings(&uris)])
	}), cancel, long_timeout) or { return locations }
	raw := field(&result, 'locations')
	values := j_array(&raw)
	if values.len != ids.len { return locations }
	mut out := locations.clone()
	for i, value in values {
		parsed := m.locations(t, &value)
		if parsed.len > 0 { out[ids[i]] = parsed[0].clone() }
	}
	return out
}

pub fn (m &LspManager) implementation_locations(doc u64, pos Pos, locations []Location, cancel &CancellationToken) ![]Location {
	_, cap, feature := goto_method(.implementation)
	snap, targets := m.doc_targets(doc, feature, cap) or { return err }
	mut out := locations.clone()
	for t in targets { out = m.java_implementation_locations(&snap, &t, pos, out, cancel) }
	return out
}

fn (m &LspManager) jdt_library_classes(snap &DocSnap, pos Pos, locations []Location) []Location {
	if !m.all_servers().any(it.name == 'jdtls' && it.running()) { return locations }
	name := identifier_at(snap.text.clone(), pos) or { ''.to_owned() }
	mut out := []Location{}
	for location in locations {
		original := location.uri or {
			out << location.clone()
			continue
		}
		jdt := original.starts_with('jdt://contents/') && original.contains('.class')
		if !(original.starts_with('jar:') && original.ends_with('.class')) && !jdt {
			out << location.clone()
			continue
		}
		uri := if jdt {
			original.clone()
		} else {
			result := m.external('jdtls::archive_class', obj({
				'uri':            json2.Any(original.clone())
				'uniqueFallback': json2.Any(true)
			})) or {
				out << location.clone()
				continue
			}
			j_string(&result) or {
				out << location.clone()
				continue
			}
		}
		mut range := if jdt { location.range } else { Range{} }
		if doc := m.virtual_document(uri.clone()) {
			exact := if found := identifier_at(doc.text.clone(), range.start) {
				found == name
			} else {
				false
			}
			if !jdt || !exact {
				found := m.external('library_source::declaration_range', obj({
					'text': json2.Any(doc.text.clone())
					'name': json2.Any(name.clone())
				})) or { j_null() }
				candidate := json_range(&found)
				if !jdt || candidate != Range{} { range = candidate }
			}
		}
		out << Location{ path: if jdt { location.path.clone() } else { uri.clone() }, uri: uri, range: range }
	}
	return out
}

fn (m &LspManager) goto_in(snap &DocSnap, targets []Target, method string, pos Pos, cancel &CancellationToken, partial ?Partial) ![]Location {
	mut outcome := new_outcome()
	for t in targets {
		if !snap.asks(&t, pos, &m.cell.get().services) { continue }
		mut first := []Location{}
		if method == 'textDocument/implementation' {
			quick := m.java_source_implementations(snap, &t, pos, cancel)
			if quick.complete && quick.locations.len > 0 { return quick.locations.clone() }
			if callback := partial {
				if quick.locations.len > 0 {
					callback(quick.locations.clone())
					first = quick.locations.clone()
				}
			}
		}
		result := m.call_while_loading(&t, method.clone(), snap.pos_params(&t, pos), cancel) or {
			if first.len > 0 && !is_cancelled(err) { return first }
			outcome.fail(err)
			continue
		}
		if result is json2.Null {
			if first.len > 0 { return first }
			outcome.value = j_null()
			continue
		}
		mut locations := m.library_sources(snap, pos, m.locations(&t, &result))
		if method == 'textDocument/implementation' && partial != none {
			locations = m.java_implementation_locations(snap, &t, pos, locations.clone(), cancel)
		}
		m.note_locations(t.server.id, &locations)
		m.side_effect('arduino::note_arduino_sources', locations_json(&locations))
		locations = m.jdt_library_classes(snap, pos, locations.clone())
		// Retain the source array until the replacement is constructed. This
		// also avoids an owning self-assignment in the pinned compiler.
		locations = merge_locations(first, locations.clone())
		if locations.len > 0 { return locations }
		outcome.value = j_null()
	}
	outcome.finish(j_null()) or { return err }
	return []Location{}
}

fn (m &LspManager) configuration_navigation(snap &DocSnap, pos Pos, references bool, include_declaration bool, cancel &CancellationToken) !MaybeReferences {
	if cancel.is_cancelled() { return cancelled() }
	value := m.external('jdtls::configuration::configuration_navigation', obj({
		'path':               json2.Any(snap.path.clone())
		'text':               json2.Any(snap.text.clone())
		'position':           pos_json(pos)
		'references':         json2.Any(references)
		'includeDeclaration': json2.Any(include_declaration)
	})) or { return MaybeReferences{} }
	if value is json2.Null { return MaybeReferences{} }
	raw := field(&value, 'locations')
	mut locations := []Location{}
	for item in j_array(&raw) { if loc := parse_location(&item) { locations << loc } }
	return MaybeReferences{ value: References{ locations: locations, incomplete: j_text(&value, 'incomplete') } }
}

struct ReferenceReply {
	native_id   u64
	native      bool
	found       bool
	result      References
	error_value ?LspError
}

fn configuration_worker(m LspManager, snap DocSnap, pos Pos, project_wide bool, include_declaration bool, token CancellationToken, ch chan ReferenceReply) {
	if !project_wide || snap.language != 'java' {
		ch <- ReferenceReply{}
		return
	}
	result := m.configuration_navigation(&snap, pos, true, include_declaration, &token) or {
		ch <- ReferenceReply{ error_value: error_record(err) }
		return
	}
	if found := result.value {
		ch <- ReferenceReply{ found: true, result: found.clone() }
	} else {
		ch <- ReferenceReply{}
	}
}

fn references_worker(m LspManager, doc u64, pos Pos, include_declaration bool, project_wide bool, libraries bool, token CancellationToken, partial ?PartialReferences, ch chan ReferenceReply) {
	result := m.native_references(doc, pos, include_declaration, project_wide, libraries, &token, partial) or {
		ch <- ReferenceReply{ native: true, error_value: error_record(err) }
		return
	}
	ch <- ReferenceReply{ native: true, found: true, result: result }
}

pub fn (m &LspManager) references_streaming(doc u64, pos Pos, include_declaration bool, project_wide bool, libraries bool, cancel &CancellationToken, partial ?PartialReferences) !References {
	snap := m.snapshot(doc) or { return err }
	if snap.language != 'java' {
		config := m.configuration_navigation(&snap, pos, true, include_declaration, cancel) or { return err }
		if found := config.value { return found.clone() }
	}
	ch := chan ReferenceReply{cap: 2}
	spawn configuration_worker(m.clone(), snap.clone(), pos, project_wide, include_declaration, cancel.clone(), ch)
	spawn references_worker(m.clone(), doc, pos, include_declaration, project_wide, libraries, cancel.clone(), partial, ch)
	first := <-ch
	if first.native && first.error_value == none && first.result.locations.len > 0 {
		if callback := partial { callback(first.result.clone()) }
	}
	second := <-ch
	if e := first.error_value { return e.clone() }
	if e := second.error_value { return e.clone() }
	mut result := if first.native { first.result.clone() } else { second.result.clone() }
	config := if first.native { second.result.clone() } else { first.result.clone() }
	result.locations = merge_locations(result.locations, config.locations.clone())
	if result.incomplete == none { result.incomplete = config.incomplete }
	return result
}

struct Widened implements IClone {
	first      json2.Any
	second     ?json2.Any
	incomplete ?string
}

fn (m &LspManager) widened(snap &DocSnap, t &Target, pos Pos, method string, params json2.Any, cancel &CancellationToken, enabled bool, partial ?PartialReferences) !Widened {
	first := m.call(t, method.clone(), j_clone(&params), cancel, long_timeout) or { return err }
	if callback := partial {
		locs := m.locations(t, &first)
		if locs.len > 0 && t.server.name != css_server {
			callback(References{ locations: locs.clone() })
		}
	}
	if !enabled || t.server.name == 'angular' { return Widened{ first: first } }
	context := obj({
		'path':     json2.Any(snap.path.clone())
		'text':     json2.Any(snap.text.clone())
		'position': pos_json(pos)
		'server':   json2.Any(t.server.id)
		'found':    j_clone(&first)
	})
	scope := m.external('scope::open_candidates', context) or { return Widened{ first: first, incomplete: err.msg() } }
	defer { m.side_effect('scope::close_transient', j_clone(&scope)) }
	if !j_flag(&scope, 'queryAgain') {
		return Widened{ first: first, incomplete: j_text(&scope, 'incomplete') }
	}
	second := m.call(t, method, params, cancel, long_timeout) or {
		if is_cancelled(err) { return err }
		return Widened{ first: first, incomplete: err.msg() }
	}
	return Widened{ first: first, second: second, incomplete: j_text(&scope, 'incomplete') }
}

fn (m &LspManager) java_reference_query(doc u64, snap &DocSnap, t &Target, pos Pos, include_declaration bool, sources bool, cancel &CancellationToken) !json2.Any {
	m.check_version(doc, snap.version) or { return err }
	if cancel.is_cancelled() { return cancelled() }
	at := snap.position(t, pos)
	mut args := [json2.Any(snap.uri.clone()), json2.Any(at.line), json2.Any(at.col),
		json2.Any(include_declaration)]
	if sources { args << json2.Any('sources') }
	result := m.call(t, 'workspace/executeCommand', obj({
		'command':   json2.Any('openidea.java.usages')
		'arguments': arr(args)
	}), cancel, long_timeout) or { return err }
	m.check_version(doc, snap.version) or { return err }
	return result
}

fn (m &LspManager) classified_references(doc u64, snap &DocSnap, t &Target, pos Pos, include_declaration bool, project_wide bool, libraries bool, cancel &CancellationToken, partial ?PartialReferences) !References {
	first := m.java_reference_query(doc, snap, t, pos, include_declaration, project_wide || !libraries, cancel) or { return err }
	mut rows := j_array(&first)
	mut incomplete := ?string(none)
	if project_wide {
		if callback := partial {
			shown := classified_rows(t, &rows)
			if shown.locations.len > 0 { callback(shown) }
		}
		scope := m.external('scope::open_candidates', obj({
			'path':       json2.Any(snap.path.clone())
			'position':   pos_json(pos)
			'server':     json2.Any(t.server.id)
			'classified': arr(rows.clone())
		})) or { obj({
			'incomplete': json2.Any(err.msg())
		}) }
		defer { m.side_effect('scope::close_transient', j_clone(&scope)) }
		incomplete = j_text(&scope, 'incomplete')
		if j_flag(&scope, 'queryAgain') {
			second := m.java_reference_query(doc, snap, t, pos, include_declaration, true, cancel) or { return err }
			mut preferred := j_array(&second)
			preferred << rows
			rows = preferred.clone()
		}
		if libraries {
			if callback := partial {
				found := classified_rows(t, &rows)
				if found.locations.len > 0 { callback(found) }
			}
			all := m.java_reference_query(doc, snap, t, pos, include_declaration, false, cancel) or { return err }
			rows << j_array(&all)
		}
	}
	m.check_version(doc, snap.version) or { return err }
	mut result := classified_rows(t, &rows)
	result.incomplete = incomplete
	result.libraries_skipped = !libraries
	m.note_locations(t.server.id, &result.locations)
	return result.clone()
}

fn classified_rows(_ &Target, rows &[]json2.Any) References {
	mut locations := []Location{}
	mut classified := []json2.Any{}
	for row in rows {
		location_value := field(row, 'location')
		location := parse_location(&location_value) or { continue }
		if locations.any(it == location) { continue }
		locations << location.clone()
		classified << j_clone(row)
	}
	return References{ locations: locations.clone(), classified: classified.clone() }
}

fn (m &LspManager) native_references(doc u64, pos Pos, include_declaration bool, project_wide bool, libraries bool, cancel &CancellationToken, partial ?PartialReferences) !References {
	snap, targets := m.doc_targets(doc, 'find references', 'referencesProvider') or { return err }
	if targets.len == 1 && targets[0].server.name == 'jdtls' && 'openidea.java.usages' in targets[0].server.caps.commands {
		t := targets[0].clone()
		result := m.classified_references(doc, &snap, &t, pos, include_declaration, project_wide, libraries, cancel, partial) or {
			if is_cancelled(err) || cancel.is_cancelled() { return cancelled() }
			m.check_version(doc, snap.version) or { return err }
			if m.first_message('jdtls', 'Java usages extension failed; using standard references') {
				m.emit(Event{ kind: 'warning', server: t.server.id, value: json2.Any(err.msg()) })
			}
			References{ incomplete: 'extension_failed' }
		}
		if result.incomplete != ?string('extension_failed') { return result }
	}
	mut declarations := []Location{}
	if targets.any((it.server.name == 'angular' && !include_declaration) || it.server.name == css_server) {
		defining := m.ready_targets(snap.servers.clone(), 'definitionProvider')
		declarations = m.goto_in(&snap, defining, 'textDocument/definition', pos, cancel, none) or { []Location{} }
	}
	mut jobs := []chan ReferenceReply{}
	for t in targets {
		ch := chan ReferenceReply{cap: 1}
		jobs << ch
		spawn native_reference_worker(m.clone(), snap.clone(), t.clone(), pos, include_declaration, project_wide, cancel.clone(), if targets.len == 1 {
			partial
		} else {
			none
		}, ch)
	}
	mut outcome := new_outcome()
	mut out := References{}
	for job in jobs {
		reply := <-job
		if e := reply.error_value {
			outcome.fail(e.clone())
			continue
		}
		outcome.value = j_null()
		mut found := reply.result.locations.clone()
		source := reply.result.incomplete or { ''.to_owned() }
		_ = source
		// Workers preserve the originating server ID in the auxiliary native field.
		id := u64(reply.native_id)
		server := m.server(id) or { continue }
		if server.name == 'angular' {
			mut kept := []Location{}
			for loc in found { if !declarations.any(it == loc) { kept << loc.clone() } }
			found = kept.clone()
		}
		if server.name == css_server {
			mut kept := []Location{}
			for loc in found {
				if !declarations.any(it.path == loc.path && it.uri == loc.uri && ranges_overlap(it.range, loc.range)) {
					kept << loc.clone()
				}
			}
			found = kept.clone()
		}
		m.note_locations(id, &found)
		m.side_effect('arduino::note_arduino_sources', locations_json(&found))
		out.locations = merge_locations(out.locations, found)
		if out.incomplete == none { out.incomplete = reply.result.incomplete }
	}
	if cancel.is_cancelled() { return cancelled() }
	outcome.finish(j_null()) or { return err }
	if project_wide && snap.language == 'go' && targets.len > 0 {
		if callback := partial {
			if out.locations.len > 0 { callback(out.clone()) }
		}
		more := m.external('go_scope::go_mentions_beyond_search', obj({
			'path':     json2.Any(snap.path.clone())
			'position': pos_json(pos)
			'callers':  json2.Any(false)
		})) or { j_null() }
		values := field(&more, 'locations')
		t := targets[0].clone()
		out.locations = merge_locations(out.locations, m.locations(&t, &values))
		if cancel.is_cancelled() { return cancelled() }
	}
	return out
}

fn native_reference_worker(m LspManager, snap DocSnap, t Target, pos Pos, include_declaration bool, project_wide bool, cancel CancellationToken, partial ?PartialReferences, ch chan ReferenceReply) {
	mut params := snap.pos_params(&t, pos)
	j_put(mut params, 'context', obj({
		'includeDeclaration': json2.Any(include_declaration)
	}))
	result := m.widened(&snap, &t, pos, 'textDocument/references', params, &cancel, project_wide, partial) or {
		ch <- ReferenceReply{ native_id: t.server.id, error_value: error_record(err) }
		return
	}
	mut locations := m.locations(&t, &result.first)
	if more := result.second {
		locations = merge_locations(locations.clone(), m.locations(&t, &more))
	}
	ch <- ReferenceReply{ native_id: t.server.id, result: References{ locations: locations.clone(), incomplete: result.incomplete } }
}

pub fn (m &LspManager) prepare_rename(doc u64, pos Pos) !MaybeRange {
	snap, targets := m.doc_targets(doc, 'rename', 'renameProvider') or { return err }
	mut outcome := new_outcome()
	for t in targets {
		value := m.prepare_rename_on(&snap, &t, pos) or {
			outcome.fail(err)
			continue
		}
		if range := value.value { return MaybeRange{ value: range } }
		outcome.value = j_null()
	}
	outcome.finish(j_null()) or { return err }
	return MaybeRange{}
}

fn (m &LspManager) prepare_rename_on(snap &DocSnap, t &Target, pos Pos) !MaybeRange {
	if !t.server.caps.has_sub('renameProvider', 'prepareProvider') {
		return MaybeRange{ value: word_range_at(snap.text.clone(), pos) }
	}
	token := new_cancellation_token()
	result := m.call(t, 'textDocument/prepareRename', snap.pos_params(t, pos), &token, default_timeout) or { return err }
	if result is json2.Null { return MaybeRange{} }
	if j_has(&result, 'defaultBehavior') {
		return MaybeRange{ value: if j_flag(&result, 'defaultBehavior') {
			word_range_at(snap.text.clone(), pos)
		} else {
			?Range(none)
		} }
	}
	value := j_get(&result, 'range') or { j_clone(&result) }
	range := json_range(&value)
	return MaybeRange{ value: Range{ start: convert_position(snap.text.clone(), range.start, t.enc(), .utf16), end: convert_position(snap.text.clone(), range.end, t.enc(), .utf16) } }
}

fn (m &LspManager) rename_targets(snap &DocSnap, targets []Target, pos Pos) []Target {
	if targets.len > 1 {
		mut able := []Target{}
		for t in targets {
			value := m.prepare_rename_on(snap, &t, pos) or { continue }
			if value.value != none { able << t.clone() }
		}
		if able.any(it.server.name == 'vtsls') { return able.filter(it.server.name != css_server) }
		if able.len > 0 { return able }
	}
	return if targets.len > 0 { [targets[0].clone()] } else { []Target{} }
}

fn (m &LspManager) rename_query(t &Target, params &json2.Any, cancel &CancellationToken) !json2.Any {
	for attempt in 0 .. rename_attempts {
		result := m.call(t, 'textDocument/rename', j_clone(params), cancel, long_timeout) or {
			if is_cancelled(err) && !cancel.is_cancelled() {
				if attempt + 1 == rename_attempts {
					return failure(.invalid, '${t.server.name} was still analysing a change and withdrew the rename; try again')
				}
				time.sleep(rename_retry_delay)
				continue
			}
			return err
		}
		return result
	}
	return cancelled()
}

fn (m &LspManager) rename_on(snap &DocSnap, t &Target, pos Pos, new_name string, cancel &CancellationToken) !Renamed {
	mut params := snap.pos_params(t, pos)
	j_put(mut params, 'newName', json2.Any(new_name.clone()))
	mut response := m.rename_query(t, &params, cancel) or { return err }
	if t.server.name == 'angular' {
		edit := m.convert('workspace_edit', snap, t, response) or { return err }
		files := field(&edit, 'files')
		return Renamed{ edit: edit, incomplete: if j_array(&files).len == 0 && t.server.indexing {
			?string('indexing')
		} else {
			none
		} }
	}
	mut incomplete := ?string(none)
	if t.server.name != 'angular' {
		scope := m.external('scope::open_candidates', obj({
			'path':     json2.Any(snap.path.clone())
			'position': pos_json(pos)
			'server':   json2.Any(t.server.id)
			'found':    j_clone(&response)
		})) or { obj({
			'incomplete': json2.Any(err.msg())
		}) }
		defer { m.side_effect('scope::close_transient', j_clone(&scope)) }
		incomplete = j_text(&scope, 'incomplete')
		if j_flag(&scope, 'queryAgain') {
			response = m.rename_query(t, &params, cancel) or { return err }
		}
	}
	mut edit := m.convert('workspace_edit', snap, t, response) or { return err }
	more := m.external('go_scope::go_mentions_beyond_search', obj({
		'path':     json2.Any(snap.path.clone())
		'position': pos_json(pos)
		'callers':  json2.Any(false)
	})) or { j_null() }
	if cancel.is_cancelled() { return cancelled() }
	raw := field(&more, 'locations')
	mut files := []json2.Any{}
	for loc in m.locations(t, &raw) {
		files << obj({
			'kind':  json2.Any('edit')
			'path':  json2.Any(loc.path.clone())
			'edits': arr([obj({
				'range':   range_json(loc.range)
				'newText': json2.Any(new_name.clone())
			})])
		})
	}
	if files.len > 0 {
		edit = merge_workspace_edits(edit, obj({
			'files': arr(files)
		}))
	}
	return Renamed{ edit: edit, incomplete: incomplete }
}

struct RenameReply {
	result      Renamed
	error_value ?LspError
}

fn rename_worker(m LspManager, snap DocSnap, t Target, pos Pos, name string, token CancellationToken, ch chan RenameReply) {
	value := m.rename_on(&snap, &t, pos, name, &token) or {
		ch <- RenameReply{ error_value: error_record(err) }
		return
	}
	ch <- RenameReply{ result: value }
}

pub fn (m &LspManager) rename(doc u64, pos Pos, new_name string, cancel &CancellationToken) !Renamed {
	snap, targets := m.doc_targets(doc, 'rename', 'renameProvider') or { return err }
	renaming := m.rename_targets(&snap, targets, pos)
	mut jobs := []chan RenameReply{}
	for t in renaming {
		ch := chan RenameReply{cap: 1}
		jobs << ch
		spawn rename_worker(m.clone(), snap.clone(), t.clone(), pos, new_name.clone(), cancel.clone(), ch)
	}
	mut outcome := new_outcome()
	mut edit := obj({
		'files': arr([]json2.Any{})
	})
	mut incomplete := ?string(none)
	for job in jobs {
		reply := <-job
		if e := reply.error_value {
			outcome.fail(e.clone())
			continue
		}
		outcome.value = j_null()
		edit = merge_workspace_edits(edit, j_clone(&reply.result.edit))
		if incomplete == none { incomplete = reply.result.incomplete }
	}
	if cancel.is_cancelled() { return cancelled() }
	outcome.finish(j_null()) or { return err }
	return Renamed{ edit: edit, incomplete: incomplete }
}

fn merge_workspace_edits(first json2.Any, more json2.Any) json2.Any {
	mut out := j_object(&first)
	a := field(&first, 'files')
	b := field(&more, 'files')
	mut files := j_array(&a)
	for file in j_array(&b) {
		mut exists := false
		for current in files {
			if json_equal(&current, &file) {
				exists = true
				break
			}
		}
		if !exists { files << j_clone(&file) }
	}
	j_insert(mut out, 'files', arr(files.clone()))
	return obj(out)
}

fn json_equal(left &json2.Any, right &json2.Any) bool { return *left == *right }
