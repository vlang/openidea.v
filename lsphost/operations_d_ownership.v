module lsphost

import os
import lspmanager
import x.json2

pub fn lsp_virtual_document(host &Host, window &string, uri string) !json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	if uri.starts_with('git-revision:') {
		r := p.external(ExternalRequest{ op: .revision_virtual_document, uri: uri }, &token) or { return err }
		return lspmanager.j_clone(&r.payload)
	}
	r := p.server(ServerRequest{ op: .virtual_document, path: uri }, &token) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_can_download_sources(host &Host, window &string, uri string) !bool {
	p := host.project(window) or { return err }
	if !p.cell.get().trusted { return false }
	jar := lspmanager.library_archive(uri) or { return false }
	token := new_cancellation_token()
	repository := p.external(ExternalRequest{ op: .maven_repository }, &token) or { return err }
	if !repository.present { return false }
	artifact := p.external(ExternalRequest{ op: .maven_artifact, path: jar, repository: repository.path.clone() }, &token) or { return err }
	if !artifact.present { return false }
	projects := p.external(ExternalRequest{ op: .maven_has_projects }, &token) or { return err }
	return projects.present
}

pub fn lsp_library_sources(host &Host, window &string, request u64, uri string, pos Pos, sources ?string) ![]Location {
	p := host.project(window) or { return err }
	p.require_trust() or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	mut attached := []string{}
	if path := sources {
		attached << path.clone()
	} else {
		jar := lspmanager.library_archive(uri.clone()) or { return failure(.invalid_input, 'not a library class') }
		repository := p.external(ExternalRequest{ op: .maven_repository }, &token) or { return err }
		if !repository.present {
			return failure(.unavailable, 'Maven local repository is unavailable')
		}
		artifact := p.external(ExternalRequest{ op: .maven_artifact, path: jar, repository: repository.path.clone() }, &token) or { return err }
		if !artifact.present {
			return failure(.invalid_input, 'not an artifact in the Maven local repository')
		}
		model := p.external(ExternalRequest{ op: .maven_projects }, &token) or { return err }
		if model.projects.len == 0 { return failure(.unavailable, 'no Maven project') }
		mut owner := model.projects[0].clone()
		for candidate in model.projects {
			if candidate.dependencies.any(it.group == artifact.artifact.group && it.name == artifact.artifact.name) {
				owner = candidate.clone()
				break
			}
		}
		profiles := p.external(ExternalRequest{ op: .maven_profiles }, &token) or { return err }
		if profiles.profiles.len > 0 { owner.options << '-P' + profiles.profiles.join(',') }
		downloaded := p.external(ExternalRequest{ op: .maven_download, owner: owner, artifact: artifact.artifact.clone(), repository: repository.path.clone() }, &token) or { return err }
		if downloaded.present { attached << downloaded.path.clone() }
	}
	if attached.len == 0 { return []Location{} }
	r := p.server(ServerRequest{ op: .library_source_location, path: uri, name: attached[0].clone(), pos: pos }, &token) or { return err }
	return r.locations.clone()
}

pub fn lsp_resolve_class_file(host &Host, window &string, path string) !string {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .java_class_file, path: path }, &token) or { return err }
	return lspmanager.j_string(&r.payload) or { return failure(.protocol, 'class file adapter did not return a URI') }
}

pub fn lsp_document_highlights(host &Host, window &string, doc u64, pos Pos) ![]Highlight {
	target := position_document(host, window, doc, pos) or { return err }
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	result := query(&p, ServerRequest{ op: .document_highlights, doc: target, pos: pos }, &token)
	if d := plugin_providers(host, window, doc, .document_highlights) {
		reply := plugin_call(&p, PluginRequest{ op: .document_highlights, document: d, pos: pos }, &token)
		r := provider_server(&result) or { return err }
		return merge_language_highlights(r.highlights.clone(), &reply.highlights)
	}
	r := result.value() or { return err }
	return r.highlights.clone()
}

pub fn lsp_workspace_symbols(host &Host, window &string, request u64, name string) ![]json2.Any {
	p := host.project(window) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	r := p.server(ServerRequest{ op: .workspace_symbols, name: name }, &token) or { return err }
	return r.items.clone()
}

fn refactoring_query(host &Host, window &string, request u64, q ServerRequest, version_check bool, prepare bool) !ServerReply {
	p := host.project(window) or { return err }
	version := if version_check { p.version(q.doc) or { return err } } else { u32(0) }
	token := host.begin_request(request)
	result := query(&p, q.clone(), &token)
	host.end_request(request)
	r := result.value() or { return err }
	if !prepare { return r }
	if version_check && p.version(q.doc) or { return err } != version {
		return failure(.out_of_sync, 'document changed while computing the refactoring; request it again')
	}
	mut refactored := r.refactored.clone()
	if edit := refactored.edit {
		prepared := p.document(DocumentRequest{ op: .prepare_edit, edit: edit.clone() }, &token) or { return err }
		refactored.edit = prepared.edit.clone()
	}
	return ServerReply{ ...r, refactored: refactored }
}

pub fn lsp_exception_class_at(host &Host, window &string, request u64, doc u64, pos Pos) !json2.Any {
	r := refactoring_query(host, window, request, ServerRequest{ op: .exception_class_at, doc: doc, pos: pos }, false, false) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_hierarchy_members(host &Host, window &string, request u64, doc u64, pos Pos, kind string) !json2.Any {
	r := refactoring_query(host, window, request, ServerRequest{ op: .hierarchy_members, doc: doc, pos: pos, name: kind }, false, false) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_hierarchy_refactor(host &Host, window &string, request u64, doc u64, pos Pos, kind string, target ?string, choices []json2.Any) !ServerRefactored {
	r := refactoring_query(host, window, request, ServerRequest{ op: .hierarchy_refactor, doc: doc, pos: pos, name: kind, trigger: target, items: choices }, true, true) or { return err }
	return r.refactored.clone()
}

pub fn lsp_signature_info(host &Host, window &string, request u64, doc u64, pos Pos) !json2.Any {
	r := refactoring_query(host, window, request, ServerRequest{ op: .signature_info, doc: doc, pos: pos }, false, false) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_change_signature(host &Host, window &string, request u64, doc u64, pos Pos, signature json2.Any, delegate bool, confirmation ?string) !ServerRefactored {
	r := refactoring_query(host, window, request, ServerRequest{ op: .change_signature, doc: doc, pos: pos, payload: signature, automatic: delegate, trigger: confirmation }, true, true) or { return err }
	return r.refactored.clone()
}

pub fn lsp_java_move_destinations(host &Host, window &string, request u64, doc u64, kind string, args string) ![]string {
	value := json_argument(&args) or { return err }
	r := refactoring_query(host, window, request, ServerRequest{ op: .java_move_destinations, doc: doc, name: kind, payload: value }, false, false) or { return err }
	return json_strings(&r.items)
}

pub fn lsp_java_source_types(host &Host, window &string, request u64, doc u64, project_name ?string) ![]string {
	r := refactoring_query(host, window, request, ServerRequest{ op: .java_source_types, doc: doc, trigger: project_name }, false, false) or { return err }
	return json_strings(&r.items)
}

pub fn lsp_java_move(host &Host, window &string, request u64, doc u64, kind string, args string, confirmation ?string) !ServerRefactored {
	value := json_argument(&args) or { return err }
	r := refactoring_query(host, window, request, ServerRequest{ op: .java_move, doc: doc, name: kind, payload: value, trigger: confirmation }, false, true) or { return err }
	return r.refactored.clone()
}

pub fn lsp_extract_interface_info(host &Host, window &string, request u64, doc u64, pos Pos) !json2.Any {
	r := refactoring_query(host, window, request, ServerRequest{ op: .extract_interface_info, doc: doc, pos: pos }, false, false) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_extract_interface(host &Host, window &string, request u64, doc u64, pos Pos, members []string, name string, destination string, confirmation ?string) !ServerRefactored {
	value := json_argument(&destination) or { return err }
	r := refactoring_query(host, window, request, ServerRequest{ op: .extract_interface, doc: doc, pos: pos, only: members, name: name, payload: value, trigger: confirmation }, false, true) or { return err }
	return r.refactored.clone()
}

pub fn lsp_format(host &Host, window &string, doc u64, range ?Range, options FormatOptions) ![]TextEdit {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.external(ExternalRequest{ op: .format, doc: doc, range: range, options: options }, &token) or { return err }
	return r.edits.clone()
}

pub fn lsp_format_text(host &Host, window &string, path string, text string, options FormatOptions) ![]TextEdit {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.external(ExternalRequest{ op: .format_text, path: path, text: text, options: options }, &token) or { return err }
	return r.edits.clone()
}

pub fn ruff_fix(host &Host, window &string, doc u64) ![]TextEdit {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.external(ExternalRequest{ op: .ruff_fix, doc: doc }, &token) or { return err }
	return r.edits.clone()
}

pub fn ruff_fix_text(host &Host, window &string, path string, text string) ![]TextEdit {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.external(ExternalRequest{ op: .ruff_fix_text, path: path, text: text }, &token) or { return err }
	return r.edits.clone()
}

fn snapshot_request(host &Host, window &string, request u64, path string, text string, pos Pos, op ServerOp, kind string) !ServerReply {
	p := host.project(window) or { return err }
	if !os.is_abs_path(path) || os.file_name(path) == '' || path == os.dir(path) {
		return failure(.invalid_input, 'a text snapshot requires a file path')
	}
	if text.len > large_file_threshold { return ServerReply{} }
	temp := new_cancellation_token()
	language := p.document(DocumentRequest{ op: .language_of, path: path.clone(), text: text.all_before('\n') }, &temp) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	return p.server(ServerRequest{ op: op, path: path, text: text, pos: pos, name: kind, trigger: language.language.clone() }, &token) or { return err }
}

pub fn lsp_source_action_text(host &Host, window &string, path string, text string, kind string, request u64) ![]TextEdit {
	r := snapshot_request(host, window, request, path, text, Pos{}, .source_action_text, kind) or { return err }
	return decode_text_edits(&r.items)
}

pub fn lsp_snapshot_diagnostics(host &Host, window &string, path string, text string, request u64) ![]json2.Any {
	r := snapshot_request(host, window, request, path, text, Pos{}, .snapshot_diagnostics, ''.to_owned()) or { return err }
	return r.items.clone()
}

pub fn lsp_snapshot_completion(host &Host, window &string, path string, text string, pos Pos, request u64) ![]CompletionItem {
	r := snapshot_request(host, window, request, path, text, pos, .snapshot_completion, ''.to_owned()) or { return err }
	return r.completion.items.clone()
}

pub fn lsp_inlay_hints(host &Host, window &string, doc u64, range Range) ![]json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	if d := plugin_providers(host, window, doc, .inlay_hints) {
		pending := start_server(&p, ServerRequest{ op: .inlay_hints, doc: doc, range: range }, &token)
		hints := plugin_call(&p, PluginRequest{ op: .inlay_hints, document: d, range: range }, &token)
		result := <-pending
		if hints.items.len == 0 {
			r := result.value() or { return err }
			return r.items.clone()
		}
		r := provider_server(&result) or { return err }
		merged := p.plugin(PluginRequest{ op: .merge_inlay_hints, range: range, items: hints.items.clone(), payload: json2.Any(r.items.clone()) }, &token) or { return err }
		return merged.items.clone()
	}
	r := p.server(ServerRequest{ op: .inlay_hints, doc: doc, range: range }, &token) or { return err }
	return r.items.clone()
}

pub fn lsp_semantic_tokens(host &Host, window &string, doc u64) !json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	if d := plugin_providers(host, window, doc, .semantic_tokens) {
		pending := start_server(&p, ServerRequest{ op: .semantic_tokens, doc: doc }, &token)
		tokens := plugin_call(&p, PluginRequest{ op: .semantic_tokens, document: d }, &token)
		result := <-pending
		if tokens.items.len == 0 {
			r := result.value() or { return err }
			return lspmanager.j_clone(&r.payload)
		}
		r := provider_server(&result) or { return err }
		merged := p.plugin(PluginRequest{ op: .merge_semantic_tokens, items: tokens.items.clone(), payload: lspmanager.j_clone(&r.payload) }, &token) or { return err }
		return lspmanager.j_clone(&merged.payload)
	}
	r := p.server(ServerRequest{ op: .semantic_tokens, doc: doc }, &token) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_code_lens(host &Host, window &string, doc u64) ![]CodeLens {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	server := query(&p, ServerRequest{ op: .code_lens, doc: doc }, &token)
	d := plugin_providers(host, window, doc, .code_lenses) or {
		r := server.value() or { return err }
		return r.code_lenses.clone()
	}
	items := plugin_call(&p, PluginRequest{ op: .code_lenses, document: d }, &token)
	r := provider_server(&server) or { return err }
	mut out := r.code_lenses.clone()
	for i in items.code_lenses {
		argument := optional_json(i.argument).json_str()
		out << CodeLens{ range: i.range, command: Command{ title: i.title.clone(), command: 'openidea.plugin-language:${i.plugin}:${i.command}', arguments: [json2.Any(argument)] } }
	}
	return out
}

fn virtual_uri(text &string) bool {
	colon := text.index(':') or { return false }
	if colon < 2 { return false }
	scheme := text[..colon]
	return scheme.to_lower() != 'file' && scheme[0].is_letter() && scheme.bytes().all(it.is_alnum() || it in [
		`+`,
		`-`,
		`.`,
	])
}

pub fn lsp_document_links(host &Host, window &string, doc u64) ![]DocumentLink {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	server := query(&p, ServerRequest{ op: .document_links, doc: doc }, &token)
	d := plugin_providers(host, window, doc, .document_links) or {
		r := server.value() or { return err }
		return r.links.clone()
	}
	items := plugin_call(&p, PluginRequest{ op: .document_links, document: d }, &token)
	r := provider_server(&server) or { return err }
	mut out := r.links.clone()
	for i in items.links {
		url := i.target.starts_with('https://') || i.target.starts_with('http://')
		if !url && virtual_uri(&i.target) { continue }
		path := if url {
			?string(none)
		} else {
			?string(if os.is_abs_path(i.target) {
				i.target.clone()
			} else {
				os.join_path(p.root(), i.target)
			})
		}
		out << DocumentLink{
			range: i.range
			path:  path
			url:   if url {
				?string(i.target.clone())
			} else {
				?string(none)
			}
		}
	}
	return out
}

pub fn lsp_document_colors(host &Host, window &string, doc u64) ![]json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .document_colors, doc: doc }, &token) or { return err }
	return r.items.clone()
}

pub fn lsp_color_presentations(host &Host, window &string, doc u64, color json2.Any) ![]json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .color_presentations, doc: doc, payload: color }, &token) or { return err }
	return r.items.clone()
}

pub fn lsp_call_hierarchy(host &Host, window &string, request u64, doc u64, pos Pos, direction HierarchyDirection) !json2.Any {
	p := host.project(window) or { return err }
	token := host.begin_request(request)
	defer { host.end_request(request) }
	r := p.server(ServerRequest{ op: .call_hierarchy, doc: doc, pos: pos, direction: direction }, &token) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_type_hierarchy(host &Host, window &string, doc u64, pos Pos, direction HierarchyDirection) ![]json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .type_hierarchy, doc: doc, pos: pos, direction: direction }, &token) or { return err }
	return r.items.clone()
}

pub fn lsp_prepare_type_hierarchy(host &Host, window &string, doc u64, pos Pos) !json2.Any {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .prepare_type_hierarchy, doc: doc, pos: pos }, &token) or { return err }
	return lspmanager.j_clone(&r.payload)
}

pub fn lsp_servers(host &Host, window &string) ![]ServerInfo {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	r := p.server(ServerRequest{ op: .servers }, &token) or { return err }
	return r.servers.clone()
}

pub fn lsp_message_request_answer(services &Services, id u32, choice ?string) ! {
	services.answer(id, choice) or { return err }
}

pub fn lsp_resend_diagnostics(host &Host, window &string) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	p.server(ServerRequest{ op: .resend_diagnostics }, &token) or { return err }
}

pub fn lsp_restart(host &Host, window &string, server u64) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	infos := p.server(ServerRequest{ op: .servers }, &token) or { return err }
	java := infos.servers.any(it.id == server && it.name == 'jdtls')
	p.server(ServerRequest{ op: .restart, server: server }, &token) or { return err }
	if java && p.cell.get().kotlin_bridge {
		p.external(ExternalRequest{ op: .schedule_kotlin_bridge }, &token) or { return err }
	}
}

pub fn lsp_stop(host &Host, window &string, server u64) ! {
	p := host.project(window) or { return err }
	token := new_cancellation_token()
	p.server(ServerRequest{ op: .stop, server: server }, &token) or { return err }
}

pub fn lsp_restart_named(host &Host, name &string) ! {
	token := new_cancellation_token()
	for p in host.projects() {
		infos := p.server(ServerRequest{ op: .servers }, &token) or { return err }
		ids := infos.servers.filter(it.name == *name)
		if ids.len == 0 { continue }
		for server in ids {
			p.server(ServerRequest{ op: .restart, server: server.id }, &token) or {
				message := 'restart after a tool update (${*name}, ${p.root()}): ${err.msg()}'
				p.cell.get().services.warn(&message)
			}
		}
		if *name == 'jdtls' && p.cell.get().kotlin_bridge {
			p.external(ExternalRequest{ op: .schedule_kotlin_bridge }, &token) or {
				message := err.msg()
				p.cell.get().services.warn(&message)
			}
		}
	}
}
