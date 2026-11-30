module lspmanager

import os
import time
import x.json2

fn scheme(uri string) string { return uri.all_before(':') }

fn jar_parts(uri string) ?(string, string) {
	if !uri.starts_with('jar:') { return none }
	at := uri.index('!/') or { return none }
	mut archive := uri[4..at].clone()
	if archive.starts_with('file://') { archive = archive[7..].clone() }
	return decode_uri(archive), decode_uri(uri[at + 2..])
}

pub fn library_archive(uri string) ?string {
	if archive, _ := jar_parts(uri.clone()) { return archive }
	// jdt://contents/<jar>/<package>/<class>?... stores an absolute archive in
	// its escaped query; a title alone never identifies the binary archive.
	for part in uri.split('?').last().split('&') {
		value := decode_uri(part.all_after('='))
		if value.ends_with('.jar') && os.is_abs_path(value) { return value }
	}
	return none
}

fn archive_stamp(uri string) ?i64 {
	archive := library_archive(uri) or { return none }
	if !os.exists(archive) { return none }
	return os.file_last_mod_unix(archive)
}

fn (m &LspManager) read_jar_source(uri string, encoding ?string) ?JarSource {
	archive, entry := jar_parts(uri.clone()) or { return none }
	symbol := if entry.ends_with('.class') {
		'library_source::class_source'
	} else {
		'library_source::read_entry'
	}
	mut params := obj({
		'uri':     json2.Any(uri)
		'archive': json2.Any(archive)
		'entry':   json2.Any(entry.clone())
	})
	if enc := encoding { j_put(mut params, 'encoding', json2.Any(enc.clone())) }
	value := m.external(symbol, params) or { return none }
	text := j_text(&value, 'text') or { return none }
	source := j_text(&value, 'entry') or { entry.clone() }
	return JarSource{ entry: source, loaded: LoadedText{ text: text, encoding: j_text(&value, 'encoding') or { 'utf-8'.to_owned() }, has_bom: j_flag(&value, 'hasBom') } }
}

fn (m &LspManager) note_virtual(server u64, uris []string) {
	mut state := <-m.cell.get().state
	for uri in uris { state.virtual_origins[uri.clone()] = server }
	m.cell.get().state <- state
}

fn (m &LspManager) note_locations(server u64, locations &[]Location) {
	mut uris := []string{}
	for location in locations { if uri := location.uri { uris << uri.clone() } }
	m.note_virtual(server, uris)
}

fn (m &LspManager) note_item(server u64, item &json2.Any) {
	if uri := j_text(item, 'uri') { m.note_virtual(server, [uri]) }
}

fn (m &LspManager) origin_server(uri string) ?Server {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	id := state.virtual_origins[uri] or { return none }
	if s := state.servers[id] { return s.clone() }
	return none
}

pub fn (m &LspManager) library_source_location(uri string, sources string, pos Pos, cancel &CancellationToken) !MaybeLocation {
	if cancel.is_cancelled() { return cancelled() }
	previous := m.virtual_document(uri.clone()) or { return err }
	name := identifier_at(previous.text.clone(), pos) or { ''.to_owned() }
	found := m.external('library_source::source_in_archive', obj({
		'uri':     json2.Any(uri.clone())
		'archive': json2.Any(sources.clone())
	})) or { return MaybeLocation{} }
	if cancel.is_cancelled() { return cancelled() }
	source_uri := j_text(&found, 'uri') or { return MaybeLocation{} }
	text := txt(&found, 'text')
	range_value := m.external('library_source::declaration_range', obj({
		'text': json2.Any(text)
		'name': json2.Any(name)
	})) or { j_null() }
	if scheme(uri.clone()) == 'jdt' {
		result := m.jdt_command('java.project.updateSourceAttachment', [obj({
			'classFileUri': json2.Any(uri.clone())
			'attributes':   obj({
				'sourceAttachmentPath': json2.Any(sources)
			})
		})], cancel) or { return err }
		message := txt(&result, 'errorMessage')
		if message != '' { return failure(.unavailable, message) }
	}
	m.invalidate_virtual(uri)
	return MaybeLocation{ value: Location{ path: source_uri.clone(), uri: source_uri, range: json_range(&range_value) } }
}

pub fn (m &LspManager) library_class_changed(uri string) bool {
	mut state := <-m.cell.get().state
	stamp := state.virtual_stamps[uri] or {
		m.cell.get().state <- state
		return false
	}
	m.cell.get().state <- state
	return archive_stamp(uri) != ?i64(stamp)
}

pub fn (m &LspManager) changed_library_archives() []string {
	mut state := <-m.cell.get().state
	uris := state.virtual_stamps.keys()
	m.cell.get().state <- state
	mut archives := []string{}
	for uri in uris {
		if m.library_class_changed(uri.clone()) {
			if archive := library_archive(uri.clone()) {
				if archive !in archives { archives << archive }
			}
		}
	}
	archives.sort()
	return archives
}

pub fn (m &LspManager) invalidate_library_archives(archives &[]string) {
	if archives.len == 0 { return }
	mut state := <-m.cell.get().state
	for uri in state.virtual_docs.keys() {
		if archive := library_archive(uri.clone()) {
			if archive in archives { state.virtual_docs.delete(uri) }
		}
	}
	m.cell.get().state <- state
}

fn (m &LspManager) invalidate_virtual(uri string) {
	mut state := <-m.cell.get().state
	state.virtual_docs.delete(uri)
	m.cell.get().state <- state
}

fn virtual_title(uri string, decompiled bool) string {
	if _, entry := jar_parts(uri.clone()) { return os.file_name(entry) }
	title := decode_uri(uri.all_before('?').all_after_last('/'))
	if decompiled && title.ends_with('.class') { return title.all_before_last('.') + '.java' }
	return title
}

fn is_decompiled(text string) bool {
	return text.contains('/* compiled code */') || text.contains('decompiled') || text.contains('Decompiled')
}

pub fn (m &LspManager) virtual_document(uri string) !VirtualDocument {
	mut state := <-m.cell.get().state
	cached := if value := state.virtual_docs[uri] { ?VirtualDocument(value.clone()) } else { none }
	stamp := if value := state.virtual_stamps[uri] { ?i64(value) } else { none }
	m.cell.get().state <- state
	if doc := cached {
		if stamp == none || stamp == archive_stamp(uri.clone()) { return doc.clone() }
		m.invalidate_virtual(uri.clone())
	}
	kind := scheme(uri.clone())
	mut jar_class := false
	if _, entry := jar_parts(uri.clone()) { jar_class = entry.ends_with('.class') }
	if kind == 'jar' {
		if source := m.read_jar_source(uri.clone(), none) {
			return m.store_jar_entry(uri, source.entry.clone(), source.loaded.clone())
		}
	}
	class_file := kind == 'jdt' || kind == 'file' && uri.ends_with('.class')
	mut ids := []u64{}
	if origin := m.origin_server(uri.clone()) { ids << origin.id }
	for server in m.all_servers() { if server.id !in ids { ids << server.id } }
	targets := m.ready_targets(ids, '')
	mut first_error := ?LspError(none)
	token := new_cancellation_token()
	for t in targets {
		serves_scheme := kind in t.server.caps.content_schemes
		method, params := if serves_scheme && !class_file {
			'workspace/textDocumentContent', obj({
				'uri': json2.Any(uri.clone())
			})
		} else if class_file && 'java' in t.server.languages {
			'java/classFileContents', obj({
				'uri': json2.Any(uri.clone())
			})
		} else if kind == 'csharp' && t.server.name == 'csharp-ls' {
			'csharp/metadata', obj({
				'textDocument': obj({
					'uri': json2.Any(uri.clone())
				})
			})
		} else if jar_class && 'decompile' in t.server.caps.commands {
			'workspace/executeCommand', obj({
				'command':   json2.Any('decompile')
				'arguments': arr([json2.Any(uri.clone())])
			})
		} else {
			continue
		}
		value := m.call(&t, method, params, &token, long_timeout) or {
			if first_error == none { first_error = error_record(err) }
			continue
		}
		mut text := j_string(&value) or { ''.to_owned() }
		mut description := ?string(none)
		if text == '' {
			if kind == 'csharp' {
				text = txt(&value, 'source')
				name := txt(&value, 'assemblyName')
				if name != '' { description = name }
			} else {
				for key in ['code', 'text', 'content'] {
					candidate := txt(&value, key.clone())
					if candidate != '' {
						text = candidate
						break
					}
				}
			}
		}
		if text == '' { continue }
		mut decoding := server_text()
		if kind == 'jdt' && t.server.name == 'jdtls' && !is_decompiled(text.clone()) {
			if attachment := m.jdt_source_attachment(uri.clone()) {
				if attachment.path != none {
					decoding = Decoding{ encoding: attachment.encoding or { 'utf-8'.to_owned() }, can_reload: attachment.can_edit_encoding }
				}
			}
		}
		return m.store_virtual(uri, text, none, description, t.server.languages.clone(), t.server.id, decoding)
	}
	if e := first_error { return e.clone() }
	if jar_class {
		return failure(.not_found, 'no source or decompiler is available for ${virtual_title(uri, false)}: its sources jar is not in the local Maven or Gradle cache, and no language server decompiles it')
	}
	return failure(.not_found, 'no language server provides the contents of ${uri}')
}

fn (m &LspManager) store_virtual(uri string, text string, title ?string, description ?string, languages []string, server ?u64, decoding Decoding) VirtualDocument {
	decompiled := is_decompiled(text.clone()) || scheme(uri.clone()) == 'csharp'
	label := title or { virtual_title(uri.clone(), decompiled) }
	mut language := m.detect(label.clone())
	if label.ends_with('.class') && text.contains('class ') {
		language = m.detect(label.all_before_last('.') + '.java')
	}
	if language == 'plain-text' && languages.len > 0 { language = languages[0].clone() }
	doc := VirtualDocument{ uri: uri.clone(), text: text, language_id: language, title: label, description: description, decompiled: decompiled, encoding: decoding.encoding.clone(), has_bom: decoding.has_bom, can_reload_encoding: decoding.can_reload }
	stamp := archive_stamp(uri.clone())
	mut state := <-m.cell.get().state
	if id := server {
		if uri !in state.virtual_origins { state.virtual_origins[uri.clone()] = id }
	}
	if state.virtual_docs.len >= virtual_cache_limit {
		state.virtual_docs.clear()
		state.virtual_stamps.clear()
	}
	state.virtual_docs[uri.clone()] = doc.clone()
	if value := stamp {
		state.virtual_stamps[uri.clone()] = value
	} else {
		state.virtual_stamps.delete(uri)
	}
	m.cell.get().state <- state
	return doc
}

fn (m &LspManager) store_jar_entry(uri string, entry string, loaded LoadedText) VirtualDocument {
	server := if origin := m.origin_server(uri.clone()) { ?u64(origin.id) } else { none }
	return m.store_virtual(uri, loaded.text.clone(), os.file_name(entry), none, []string{}, server, Decoding{ encoding: loaded.encoding.clone(), has_bom: loaded.has_bom, can_reload: true })
}

fn (m &LspManager) jdt_command(command string, arguments []json2.Any, cancel &CancellationToken) !json2.Any {
	servers := m.all_servers().filter(it.name == 'jdtls').map(it.id)
	targets := m.ready_targets(servers, '')
	for t in targets {
		if command in t.server.caps.commands {
			return m.call(&t, 'workspace/executeCommand', obj({
				'command':   json2.Any(command.clone())
				'arguments': arr(arguments.clone())
			}), cancel, long_timeout) or { return err }
		}
	}
	return failure(.unavailable, 'no running JDT LS provides ${command}')
}

fn (m &LspManager) jdt_source_attachment(uri string) ?SourceAttachment {
	token := new_cancellation_token()
	result := m.jdt_command('java.project.resolveSourceAttachment', [obj({
		'classFileUri': json2.Any(uri)
	})], &token) or { return none }
	if txt(&result, 'errorMessage') != '' { return none }
	attributes := j_get(&result, 'attributes') or { return none }
	path := txt(&attributes, 'sourceAttachmentPath')
	encoding := txt(&attributes, 'sourceAttachmentEncoding')
	can_edit := if value := j_get(&attributes, 'canEditEncoding') {
		j_bool(&value) or { true }
	} else {
		true
	}
	return SourceAttachment{ path: if path == '' { none } else { ?string(path) }, encoding: if encoding == '' {
		none
	} else {
		?string(encoding)
	}, can_edit_encoding: can_edit }
}

fn (m &LspManager) update_jdt_source_encoding(uri string, path string, encoding string) ! {
	token := new_cancellation_token()
	result := m.jdt_command('java.project.updateSourceAttachment', [obj({
		'classFileUri': json2.Any(uri)
		'attributes':   obj({
			'sourceAttachmentPath':     json2.Any(path)
			'sourceAttachmentEncoding': json2.Any(encoding)
		})
	})], &token) or { return err }
	message := txt(&result, 'errorMessage')
	if message != '' { return failure(.unavailable, message) }
}

fn (m &LspManager) wait_for_jdt_source_encoding(uri string, encoding string, until time.Time) bool {
	for {
		if attachment := m.jdt_source_attachment(uri.clone()) {
			if attachment.encoding == ?string(encoding) { return true }
		}
		if time.now() >= until { return false }
		time.sleep(150 * time.millisecond)
	}
	return false
}

pub fn (m &LspManager) reload_virtual(uri string, encoding string) !VirtualDocument {
	m.external('ide_vfs::encode', obj({
		'text':     json2.Any('')
		'encoding': json2.Any(encoding.clone())
		'bom':      json2.Any(false)
	})) or { return err }
	if scheme(uri.clone()) == 'jar' {
		source := m.read_jar_source(uri.clone(), encoding) or { return failure(.not_found, 'no source is available for ${virtual_title(uri.clone(), false)}') }
		return m.store_jar_entry(uri, source.entry.clone(), source.loaded.clone())
	}
	origin := m.origin_server(uri.clone())
	if scheme(uri.clone()) == 'jdt' && (origin == none || m.server_name((origin or { Server{} }).id) == 'jdtls') {
		attachment := m.jdt_source_attachment(uri.clone()) or { return failure(.unavailable, 'jdtls cannot resolve the source attachment of this class') }
		path := attachment.path or { return failure(.invalid, 'this class has no attached sources to re-decode') }
		if !attachment.can_edit_encoding {
			return failure(.invalid, 'the source attachment encoding of this library cannot be changed')
		}
		m.update_jdt_source_encoding(uri.clone(), path.clone(), encoding.clone()) or { return err }
		deadline := time.now().add(10 * time.second)
		if !m.wait_for_jdt_source_encoding(uri.clone(), encoding.clone(), time.now().add(3 * time.second)) {
			m.update_jdt_source_encoding(uri.clone(), path.clone(), encoding.clone()) or { return err }
			if !m.wait_for_jdt_source_encoding(uri.clone(), encoding.clone(), deadline) {
				return failure(.unavailable, 'jdtls did not apply the source attachment encoding; try reloading again')
			}
		}
		found := m.external('library_source::source_in_archive', obj({
			'uri':      json2.Any(uri.clone())
			'archive':  json2.Any(path)
			'encoding': json2.Any(encoding.clone())
		})) or { j_null() }
		if text := j_text(&found, 'text') {
			id := if server := m.origin_server(uri.clone()) { ?u64(server.id) } else { none }
			return m.store_virtual(uri, text, none, none, []string{}, id, Decoding{ encoding: encoding, has_bom: j_flag(&found, 'hasBom'), can_reload: true })
		}
		m.invalidate_virtual(uri.clone())
		return m.virtual_document(uri) or { return err }
	}
	return failure(.invalid, "this document's content is generated by a language server and cannot be re-decoded with another encoding")
}
