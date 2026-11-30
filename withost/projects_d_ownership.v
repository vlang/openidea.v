module withost

import os

fn ipc_path(path &string) string {
	$if windows {
		return path.replace('\\', '/')
	}
	return path.clone()
}

fn (s &StoreData) builtin_read_roots() []Capability {
	mut roots := []Capability{}
	if directory := s.host.get().plugin_dir(&s.host.get().context) {
		roots << Capability{ kind: .fs_read, value: ipc_path(&directory) }
	}
	if directory := s.host.get().install_dir(&s.host.get().context) {
		roots << Capability{ kind: .fs_read, value: ipc_path(&directory) }
	}
	return roots
}

pub fn (s &StoreData) granted_file(path &string) !string {
	mut grants := s.granted.clone()
	grants << s.builtin_read_roots()
	return s.sandbox.resolve(&s.sandbox.context, .granted, &[]string{}, &grants, path) or { return err }
}

pub fn (s &StoreData) writable_file(path &string) !string {
	mut grants := s.granted.clone()
	if directory := s.host.get().plugin_dir(&s.host.get().context) {
		grants << Capability{ kind: .fs_write, value: ipc_path(&directory) }
	}
	return s.sandbox.resolve(&s.sandbox.context, .writable_granted, &[]string{}, &grants, path) or { return err }
}

fn (s &StoreData) resolve_project(kind ResolveKind, root &string, path &string) !string {
	resolved_first := s.sandbox.resolve(&s.sandbox.context, kind, &[root.clone()], &[]Capability{}, path) or {
		root_error := err
		members := s.host.get().member_roots(&s.host.get().context, root) or { return root_error }
		return s.sandbox.resolve(&s.sandbox.context, kind, &members, &[]Capability{}, path) or { return root_error }
	}
	return resolved_first
}

pub fn (s &StoreData) resolve_in_project(root &string, path &string) !string {
	return s.resolve_project(.read_root, root, path) or { return err }
}

pub fn (s &StoreData) resolve_writable_in_project(root &string, path &string) !string {
	return s.resolve_project(.writable_root, root, path) or { return err }
}

pub fn (s &StoreData) resolve_background_document_in_project(root &string, path &string) !string {
	return s.resolve_project(.background_root, root, path) or { return err }
}

pub fn (s &StoreData) inside_project(root &string, path &string) !bool {
	return s.sandbox.inside(&s.sandbox.context, &[root.clone()], path) or {
		root_error := err
		members := s.host.get().member_roots(&s.host.get().context, root) or { return root_error }
		return s.sandbox.inside(&s.sandbox.context, &members, path) or { return root_error }
	}
}

pub fn (s &StoreData) decoration_path(path &string) !string {
	if os.is_abs_path(path.clone()) { return path.clone() }
	root := s.invocation.workspace_root or { return invalid('relative decorations need an invoking project') }
	return s.sandbox.resolve(&s.sandbox.context, .read_root, &[root.clone()], &[]Capability{}, path) or { return invalid(err.msg()) }
}

pub fn (s &StoreData) openable_path(path &string) !string {
	roots := s.builtin_read_roots()
	if real := s.sandbox.resolve(&s.sandbox.context, .granted, &[]string{}, &roots, path) {
		return real
	}
	s.require(Capability{ kind: .project_read }) or { return err }
	root := s.invocation.workspace_root or { return invalid('no project is open in this window') }
	return s.sandbox.resolve(&s.sandbox.context, .read_root, &[root.clone()], &[]Capability{}, path) or { return invalid(err.msg()) }
}

fn resolve_read_error(message string) IError {
	if message.ends_with('no such file') { return WitError{ kind: .not_found, message: message } }
	return invalid(message)
}

pub fn (s &StoreData) open_project(path string, new_window bool) ! {
	s.require_interactive() or { return err }
	validate_ui_path(&path) or { return err }
	client := s.client()
	s.host.get().open_project(&s.host.get().context, &client, path, new_window) or { return err }
}

pub fn (mut s StoreData) project_of(path string) !MaybeHandle {
	found := s.host.get().project_of(&s.host.get().context, &path) or { return err }
	if root := found.value {
		generation := s.host.get().project_generation(&s.host.get().context, &root) or { u64(0) }
		handle := s.push(ResourceSlot{ kind: .project, project: ProjectRes{ root: root.clone(), generation: generation } }) or { return err }
		return MaybeHandle{ value: handle }
	}
	return MaybeHandle{}
}

pub fn (mut s StoreData) invoking_project() !MaybeHandle {
	if root := s.invocation.workspace_root {
		roots := s.host.get().projects(&s.host.get().context) or { return err }
		if root in roots {
			generation := s.host.get().project_generation(&s.host.get().context, &root) or { u64(0) }
			handle := s.push(ResourceSlot{ kind: .project, project: ProjectRes{ root: root.clone(), generation: generation } }) or { return err }
			return MaybeHandle{ value: handle }
		}
	}
	return MaybeHandle{}
}

pub fn (mut s StoreData) projects() ![]Handle {
	s.require(Capability{ kind: .project_read }) or { return err }
	roots := s.host.get().projects(&s.host.get().context) or { return err }
	mut result := []Handle{}
	for root in roots {
		generation := s.host.get().project_generation(&s.host.get().context, &root) or { u64(0) }
		result << s.push(ResourceSlot{ kind: .project, project: ProjectRes{ root: root.clone(), generation: generation } }) or { return err }
	}
	return result
}

pub fn (s &StoreData) project_search_text(handle Handle, query TextQuery, limit u32) !TextSearch {
	s.require(Capability{ kind: .project_read }) or { return err }
	p := s.resource(handle, .project) or { return err }
	client := s.client()
	mut result := s.host.get().search_text(&s.host.get().context, &client, &p.project.root, query, min(limit, max_find), &s.cancel, s.deadline) or { return err }
	for mut item in result.matches { item.location.path = ipc_path(&item.location.path) }
	return result
}

pub fn (s &StoreData) project_root(handle Handle) !string {
	s.require(Capability{ kind: .project_read }) or { return err }
	p := s.resource(handle, .project) or { return err }
	return ipc_path(&p.project.root)
}

pub fn (s &StoreData) project_read_file(handle Handle, path string) !string {
	s.require(Capability{ kind: .project_read }) or { return err }
	p := s.resource(handle, .project) or { return err }
	real := s.resolve_in_project(&p.project.root, &path) or { return resolve_read_error(err.msg()) }
	buffer := s.host.get().buffer_text(&s.host.get().context, &real) or { return err }
	if text := buffer.value { return text.clone() }
	return s.sandbox.read_text(&s.sandbox.context, &real) or { return failed(err.msg()) }
}

pub fn (s &StoreData) project_read_bytes(handle Handle, path string) ![]u8 {
	s.require(Capability{ kind: .project_read }) or { return err }
	p := s.resource(handle, .project) or { return err }
	real := s.resolve_in_project(&p.project.root, &path) or { return resolve_read_error(err.msg()) }
	return s.sandbox.read_bytes(&s.sandbox.context, &real) or { return failed(err.msg()) }
}

pub fn (s &StoreData) project_exists(handle Handle, path string) !bool {
	s.require(Capability{ kind: .project_read }) or { return err }
	p := s.resource(handle, .project) or { return err }
	inside := s.inside_project(&p.project.root, &path) or { return invalid(err.msg()) }
	if !inside { return invalid('${path}: access outside the project root is not allowed') }
	if os.is_abs_path(path.clone()) { return os.exists(path) }
	if os.exists(os.join_path(p.project.root.clone(), path.clone())) { return true }
	members := s.host.get().member_roots(&s.host.get().context, &p.project.root) or { return err }
	for root in members { if os.exists(os.join_path(root.clone(), path.clone())) { return true } }
	return false
}

pub fn (s &StoreData) project_stat(handle Handle, path string) !FileStat {
	s.require(Capability{ kind: .project_read }) or { return err }
	p := s.resource(handle, .project) or { return err }
	real := s.resolve_in_project(&p.project.root, &path) or { return resolve_read_error(err.msg()) }
	return file_stat(&real, &path) or { return err }
}

pub fn (s &StoreData) project_find_files(handle Handle, glob string, limit u32) ![]string {
	s.require(Capability{ kind: .project_read }) or { return err }
	p := s.resource(handle, .project) or { return err }
	return s.host.get().find_files(&s.host.get().context, &p.project.root, &glob, int(min(limit, max_find))) or { return err }
}

pub fn (s &StoreData) project_symbols(handle Handle, query string, limit u32) ![]SymbolInfo {
	s.require(Capability{ kind: .project_read }) or { return err }
	if query.len > 256 { return invalid('symbol query exceeds 256 UTF-8 bytes') }
	p := s.resource(handle, .project) or { return err }
	mut symbols := s.host.get().symbols(&s.host.get().context, &p.project.root, &query, int(min(limit, u32(1000))), &s.cancel, s.deadline) or { return err }
	for mut symbol in symbols { symbol.location.path = ipc_path(&symbol.location.path) }
	return symbols
}

pub fn (s &StoreData) project_write_file(handle Handle, path string, text string) ! {
	s.require(Capability{ kind: .project_write }) or { return err }
	if text.len > max_write_bytes { return too_much_to_write(&path) }
	p := s.resource(handle, .project) or { return err }
	real := s.resolve_writable_in_project(&p.project.root, &path) or { return invalid(err.msg()) }
	os.mkdir_all(os.dir(real.clone())) or { return failed('${path}: ${err.msg()}') }
	s.host.get().write_text_file(&s.host.get().context, &real, &text) or { return err }
}

pub fn (s &StoreData) project_generation(handle Handle) !u64 {
	s.require(Capability{ kind: .project_read }) or { return err }
	what := 'project.generation'
	s.host.get().require_api(&s.host.get().context, &what, 18) or { return err }
	p := s.resource(handle, .project) or { return err }
	return s.host.get().project_generation(&s.host.get().context, &p.project.root) or { return err }
}

pub fn (mut s StoreData) project_drop(handle Handle) ! {
	s.release(handle, .project) or { return err }
}

pub fn (s &StoreData) document_at(project Handle, path string) !Document {
	s.require(Capability{ kind: .project_read }) or { return err }
	s.require(Capability{ kind: .editor_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	real := s.resolve_in_project(&p.project.root, &path) or { return invalid(err.msg()) }
	result := s.host.get().document(&s.host.get().context, &real) or { return err }
	if document := result.value { return document.clone() }
	return WitError{ kind: .not_found, message: '${real} is not open' }
}

fn validate_edits(edits &[]TextEdit) ! {
	if edits.len > max_edits { return invalid('more than ${max_edits} edits') }
	mut total := u64(0)
	for e in *edits { total += u64(e.text.len) }
	if total > u64(max_text * 8) { return invalid('edits too large') }
}

pub fn (s &StoreData) apply_edits_at(project Handle, path string, version u64, edits []TextEdit) !u64 {
	s.require(Capability{ kind: .project_read }) or { return err }
	s.require(Capability{ kind: .editor_write }) or { return err }
	validate_edits(&edits) or { return err }
	p := s.resource(project, .project) or { return err }
	real := s.resolve_background_document_in_project(&p.project.root, &path) or { return invalid(err.msg()) }
	return s.host.get().apply_edits(&s.host.get().context, &MaybeString{}, &real, version, edits) or { return err }
}

pub fn (s &StoreData) open_editors() ![]OpenEditor {
	s.require(Capability{ kind: .editor_read }) or { return err }
	s.require_window() or { return err }
	client := s.window() or { return err }
	return s.host.get().open_editors(&s.host.get().context, &client) or { return err }
}

pub fn (s &StoreData) editor_open(path string, selection ?Range) ! {
	s.require_window() or { return err }
	real := s.openable_path(&path) or { return err }
	client := s.window() or { return err }
	s.host.get().editor_open(&s.host.get().context, &client, &real, selection) or { return err }
}

pub fn (s &StoreData) editor_set_selections(handle Handle, selections []Range) ! {
	s.require_window() or { return err }
	if selections.len < 1 || selections.len > 1000 { return invalid('requires 1-1000 selections') }
	p := s.resource(handle, .editor) or { return err }
	client := s.window() or { return err }
	s.host.get().editor_ranges(&s.host.get().context, &client, &p.editor.ctx.path, selections, false) or { return err }
}

pub fn (s &StoreData) editor_reveal(handle Handle, range Range) ! {
	s.require_window() or { return err }
	p := s.resource(handle, .editor) or { return err }
	client := s.window() or { return err }
	s.host.get().editor_ranges(&s.host.get().context, &client, &p.editor.ctx.path, [range], true) or { return err }
}

pub fn (s &StoreData) editor_path(handle Handle) !string {
	p := s.resource(handle, .editor) or { return err }
	return ipc_path(&p.editor.ctx.path)
}

pub fn (s &StoreData) editor_language(handle Handle) !string {
	p := s.resource(handle, .editor) or { return err }
	return p.editor.ctx.language.clone()
}

pub fn (s &StoreData) editor_document(handle Handle) !Document {
	s.require(Capability{ kind: .editor_read }) or { return err }
	p := s.resource(handle, .editor) or { return err }
	result := s.host.get().document(&s.host.get().context, &p.editor.ctx.path) or { return err }
	if document := result.value { return document.clone() }
	return WitError{ kind: .not_found, message: '${p.editor.ctx.path} is not open' }
}

pub fn (s &StoreData) editor_selections(handle Handle) ![]Range {
	s.require(Capability{ kind: .editor_read }) or { return err }
	p := s.resource(handle, .editor) or { return err }
	return p.editor.ctx.selections.clone()
}

pub fn (s &StoreData) editor_apply_edits(handle Handle, version u64, edits []TextEdit) !u64 {
	s.require(Capability{ kind: .editor_write }) or { return err }
	validate_edits(&edits) or { return err }
	p := s.resource(handle, .editor) or { return err }
	client := s.client()
	return s.host.get().apply_edits(&s.host.get().context, &client, &p.editor.ctx.path, version, edits) or { return err }
}

pub fn (mut s StoreData) editor_drop(handle Handle) ! {
	s.release(handle, .editor) or { return err }
}

pub fn (mut s StoreData) invocation_project(_ Handle) !MaybeHandle {
	if root := s.invocation.workspace_root {
		generation := s.host.get().project_generation(&s.host.get().context, &root) or { u64(0) }
		handle := s.push(ResourceSlot{ kind: .project, project: ProjectRes{ root: root.clone(), generation: generation } }) or { return err }
		return MaybeHandle{ value: handle }
	}
	return MaybeHandle{}
}

pub fn (mut s StoreData) invocation_editor(_ Handle) !MaybeHandle {
	if ctx := s.invocation.editor {
		handle := s.push(ResourceSlot{ kind: .editor, editor: EditorRes{ ctx: ctx.clone() } }) or { return err }
		return MaybeHandle{ value: handle }
	}
	return MaybeHandle{}
}

pub fn (s &StoreData) invocation_selected_paths(_ Handle) []string {
	mut paths := []string{}
	for p in s.invocation.selected_paths[..min(s.invocation.selected_paths.len, int(max_find))] {
		paths << ipc_path(&p)
	}
	return paths
}

pub fn (s &StoreData) invocation_drop(_ Handle) {} // Host owns the invocation for the complete call.
