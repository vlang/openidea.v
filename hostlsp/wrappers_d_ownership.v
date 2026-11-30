module hostlsp

import os
import x.json2

pub fn json_argument(args string) !json2.Any {
	return j_decode(args) or { return failure(.invalid, 'invalid refactoring arguments: ${err}') }
}

pub fn json_strings(values []json2.Any) []string {
	mut out := []string{}
	for value in values { out << j_encode(&value) }
	return out
}

fn prepare_refactored(h &Host, window string, doc u64, version ?u32, result ServerRefactored) !ServerRefactored {
	if previous := version {
		current := h.version(window.clone(), doc) or { return err }
		if previous != current {
			return stale('document changed while computing the refactoring; request it again')
		}
	}
	mut out := result.clone()
	if edit := out.edit { out.edit = h.prepare_edit(window.clone(), edit) or { return err } }
	return out.clone()
}

pub fn lsp_virtual_document(h &Host, window string, uri string) !VirtualDocument {
	h.require_trust(window.clone()) or { return err }
	op := if uri.starts_with('git-revision:') {
		Operation.revision_virtual_document
	} else {
		Operation.virtual_document
	}
	r := h.query(op, Call{ window: window, uri: uri }) or { return err }
	return r.virtual_document.clone()
}

pub fn lsp_can_download_sources(h &Host, window string, uri string) !bool {
	p := h.project(window.clone()) or { return err }
	if !p.trusted { return false }
	r := h.query(.library_plan, Call{ window: window, root: p.root.clone(), uri: uri, kind: 'availability' }) or { return err }
	return r.library.archive != none && r.library.repository != none && r.library.artifact != none && r.library.has_projects
}

pub fn lsp_library_sources(h &Host, window string, request u64, uri string, pos Pos, sources ?string) !Maybe[Location] {
	h.require_trust(window.clone()) or { return err }
	p := h.project(window.clone()) or { return err }
	cancel := h.begin_project_request(window.clone(), request) or { return err }
	defer { h.end_request(request) }
	mut selected := sources
	if selected == none {
		r := h.run(.library_plan, &Call{ window: window.clone(), root: p.root.clone(), uri: uri.clone(), kind: 'download' }, &cancel) or { return err }
		plan := r.library
		if plan.archive == none { return failure(.invalid, 'not a library class') }
		repository := plan.repository or { return failure(.unavailable, 'Maven local repository is unavailable') }
		artifact := plan.artifact or { return failure(.invalid, 'not an artifact in the Maven local repository') }
		if plan.projects.len == 0 { return failure(.unavailable, 'no Maven project') }
		mut owner := plan.projects[0].clone()
		for candidate in plan.projects {
			mut owns := false
			for dep in candidate.dependencies {
				if dep.group == artifact.group && dep.name == artifact.name {
					owns = true
					break
				}
			}
			if owns {
				owner = candidate.clone()
				break
			}
		}
		if plan.profiles.len > 0 { owner.options << '-P' + plan.profiles.join(',') }
		download := h.run(.download_sources, &Call{ window: window.clone(), root: p.root.clone(), path: repository, artifact: artifact, owner: owner }, &cancel) or { return err }
		selected = download.path
	}
	if source := selected {
		r := h.run(.library_source_location, &Call{ window: window, uri: uri, path: source, pos: pos }, &cancel) or { return err }
		return Maybe[Location]{ value: r.location }
	}
	return Maybe[Location]{}
}

pub fn lsp_resolve_class_file(h &Host, window string, path string) !string {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.java_class_file, Call{ window: window, path: path, kind: 'split_archive_path' }) or { return err }
	return r.text.clone()
}

pub fn lsp_hierarchy_refactor(h &Host, window string, request u64, doc u64, pos Pos, kind HierarchyRefactoring, target ?string, choices []ProtocolValue) !ServerRefactored {
	version := h.version(window.clone(), doc) or { return err }
	r := h.request(.hierarchy_refactor, request, Call{ window: window.clone(), doc: doc, pos: pos, hierarchy_kind: kind, optional_text: target, values: choices }) or { return err }
	return prepare_refactored(h, window, doc, version, r.refactored.clone()) or { return err }
}

pub fn lsp_change_signature(h &Host, window string, request u64, doc u64, pos Pos, signature ProtocolValue, delegate bool, confirmation ?string) !ServerRefactored {
	version := h.version(window.clone(), doc) or { return err }
	r := h.request(.change_signature, request, Call{ window: window.clone(), doc: doc, pos: pos, value: signature, delegate: delegate, optional_text: confirmation }) or { return err }
	return prepare_refactored(h, window, doc, version, r.refactored.clone()) or { return err }
}

pub fn lsp_java_move_destinations(h &Host, window string, request u64, doc u64, kind string, args string) ![]string {
	value := json_argument(args) or { return err }
	r := h.request(.java_move_destinations, request, Call{ window: window, doc: doc, kind: kind, json: value }) or { return err }
	return json_strings(r.json_values.clone())
}

pub fn lsp_java_source_types(h &Host, window string, request u64, doc u64, project_name ?string) ![]string {
	r := h.request(.java_source_types, request, Call{ window: window, doc: doc, optional_text: project_name }) or { return err }
	return json_strings(r.json_values.clone())
}

pub fn lsp_java_move(h &Host, window string, request u64, doc u64, kind string, args string, confirmation ?string) !ServerRefactored {
	value := json_argument(args) or { return err }
	r := h.request(.java_move, request, Call{ window: window.clone(), doc: doc, kind: kind, json: value, optional_text: confirmation }) or { return err }
	return prepare_refactored(h, window, doc, none, r.refactored.clone()) or { return err }
}

pub fn lsp_extract_interface(h &Host, window string, request u64, doc u64, pos Pos, members []string, name string, destination string, confirmation ?string) !ServerRefactored {
	value := json_argument(destination) or { return err }
	r := h.request(.extract_interface, request, Call{ window: window.clone(), doc: doc, pos: pos, strings: members, name: name, json: value, optional_text: confirmation }) or { return err }
	return prepare_refactored(h, window, doc, none, r.refactored.clone()) or { return err }
}

fn snapshot_query(h &Host, window string, request u64, path string, text string, op Operation, pos Pos, kind string) !Reply {
	h.require_trust(window.clone()) or { return err }
	if !os.is_abs_path(path.clone()) || os.file_name(path.trim_right('/\\')).len == 0 {
		return failure(.invalid, 'a text snapshot requires a file path')
	}
	if text.len > large_file_threshold { return Reply{} }
	language := h.query(.language_of, Call{ window: window.clone(), path: path.clone(), text: text.all_before('\n') }) or { return err }
	return h.project_read_request(op, request, Call{ window: window, path: path, text: text, language: language.text.clone(), kind: kind, pos: pos }) or { return err }
}

pub fn lsp_source_action_text(h &Host, window string, path string, text string, kind string, request u64) ![]TextEdit {
	r := snapshot_query(h, window, request, path, text, .source_action_text, Pos{}, kind) or { return err }
	return r.edits.clone()
}

pub fn lsp_snapshot_diagnostics(h &Host, window string, path string, text string, request u64) ![]ProtocolValue {
	r := snapshot_query(h, window, request, path, text, .snapshot_diagnostics, Pos{}, '') or { return err }
	return r.values.clone()
}

pub fn lsp_snapshot_completion(h &Host, window string, path string, text string, pos Pos, request u64) ![]CompletionItem {
	r := snapshot_query(h, window, request, path, text, .snapshot_completion, pos, '') or { return err }
	return r.completion.items.clone()
}

pub fn lsp_editable_arguments(h &Host, window string, doc u64, pos Pos) !Maybe[ProtocolValue] {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.editable_arguments, Call{ window: window, doc: doc, pos: pos }) or { return err }
	return Maybe[ProtocolValue]{ value: r.optional_value }
}

pub fn lsp_edit_argument(h &Host, window string, doc u64, pos Pos, name string, value ?ProtocolValue) ! {
	h.require_trust(window.clone()) or { return err }
	h.query(.edit_argument, Call{ window: window, doc: doc, pos: pos, name: name, optional_input: value }) or { return err }
}

pub fn lsp_exception_class_at(h &Host, window string, request u64, doc u64, pos Pos) !Maybe[ProtocolValue] {
	r := h.request(.exception_class_at, request, Call{ window: window, doc: doc, pos: pos }) or { return err }
	return Maybe[ProtocolValue]{ value: r.optional_value }
}

pub fn lsp_hierarchy_members(h &Host, window string, request u64, doc u64, pos Pos, kind HierarchyRefactoring) !ProtocolValue {
	r := h.request(.hierarchy_members, request, Call{ window: window, doc: doc, pos: pos, hierarchy_kind: kind }) or { return err }
	return r.value.clone()
}

pub fn lsp_signature_info(h &Host, window string, request u64, doc u64, pos Pos) !ProtocolValue {
	r := h.request(.change_signature_info, request, Call{ window: window, doc: doc, pos: pos }) or { return err }
	return r.value.clone()
}

pub fn lsp_extract_interface_info(h &Host, window string, request u64, doc u64, pos Pos) !ProtocolValue {
	r := h.request(.extract_interface_info, request, Call{ window: window, doc: doc, pos: pos }) or { return err }
	return r.value.clone()
}

pub fn lsp_workspace_symbols(h &Host, window string, request u64, query string) ![]ProtocolValue {
	r := h.request(.workspace_symbols, request, Call{ window: window, text: query }) or { return err }
	return r.values.clone()
}

pub fn lsp_format(h &Host, window string, doc u64, range ?Range, options FormatOptions) ![]TextEdit {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.format, Call{ window: window, doc: doc, optional_range: range, options: options }) or { return err }
	return r.edits.clone()
}

pub fn lsp_format_text(h &Host, window string, path string, text string, options FormatOptions) ![]TextEdit {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.format_text, Call{ window: window, path: path, text: text, options: options }) or { return err }
	return r.edits.clone()
}

pub fn ruff_fix(h &Host, window string, doc u64) ![]TextEdit {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.ruff_fix, Call{ window: window, doc: doc }) or { return err }
	return r.edits.clone()
}

pub fn ruff_fix_text(h &Host, window string, path string, text string) ![]TextEdit {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.ruff_fix_text, Call{ window: window, path: path, text: text }) or { return err }
	return r.edits.clone()
}

pub fn lsp_document_colors(h &Host, window string, doc u64) ![]DocumentColor {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.document_colors, Call{ window: window, doc: doc }) or { return err }
	return r.colors.clone()
}

pub fn lsp_color_presentations(h &Host, window string, doc u64, color DocumentColor) ![]ProtocolValue {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.color_presentations, Call{ window: window, doc: doc, color: color }) or { return err }
	return r.values.clone()
}

pub fn lsp_call_hierarchy(h &Host, window string, request u64, doc u64, pos Pos, direction HierarchyDirection) !ProtocolValue {
	r := h.request(.call_hierarchy, request, Call{ window: window, doc: doc, pos: pos, direction: direction }) or { return err }
	return r.value.clone()
}

pub fn lsp_type_hierarchy(h &Host, window string, doc u64, pos Pos, direction HierarchyDirection) ![]ProtocolValue {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.type_hierarchy, Call{ window: window, doc: doc, pos: pos, direction: direction }) or { return err }
	return r.values.clone()
}

pub fn lsp_prepare_type_hierarchy(h &Host, window string, doc u64, pos Pos) !Maybe[ProtocolValue] {
	h.require_trust(window.clone()) or { return err }
	r := h.query(.prepare_type_hierarchy, Call{ window: window, doc: doc, pos: pos }) or { return err }
	return Maybe[ProtocolValue]{ value: r.optional_value }
}

pub fn lsp_stop(h &Host, window string, server u64) ! {
	h.require_trust(window.clone()) or { return err }
	h.query(.stop, Call{ window: window, server: server }) or { return err }
}

pub fn lsp_resolve_command(h &Host, window string, request u64, doc u64, server u64, command Command, answers []ProtocolValue) !Maybe[ProtocolValue] {
	r := h.request(.resolve_command, request, Call{ window: window, doc: doc, server: server, command: command, values: answers }) or { return err }
	return Maybe[ProtocolValue]{ value: r.optional_value }
}
