module withost

import pluginapi
import os

pub fn (s &StoreData) storage_get(key string) !pluginapi.MaybeString {
	s.require_named('storage') or { return err }
	return s.host().storage_get(&key) or { return err }
}

pub fn (s &StoreData) storage_set(key string, value string) ! {
	s.require_named('storage') or { return err }
	scope := pluginapi.Scope{ present: true, window: value }
	s.host().storage_set(&key, &scope) or { return err }
}

pub fn (s &StoreData) storage_delete(key string) ! {
	s.require_named('storage') or { return err }
	scope := pluginapi.Scope{}
	s.host().storage_set(&key, &scope) or { return err }
}

pub fn (s &StoreData) storage_keys(prefix string) ![]string {
	s.require_named('storage') or { return err }
	return s.host().storage_keys(&prefix) or { return err }
}

pub fn (s &StoreData) open_project(path string, new_window bool) ! {
	s.require_interactive() or { return err }
	validate_ui_path(&path) or { return err }
	s.host().open_project(&s.invocation.client, path, new_window) or { return err }
}

pub fn (mut s StoreData) project_of(path string) ![]Resource {
	roots := s.services.project_of(&path) or { return err }
	if roots.len == 0 { return []Resource{} }
	root := roots[0].clone()
	generation := s.host().project_generation(&root) or { u64(0) }
	resource := s.push(ProjectRes{ root: root, generation: generation }) or { return err }
	return [resource]
}

pub fn (mut s StoreData) invoking_project() ![]Resource {
	if !s.invocation.workspace_root.present || s.invocation.workspace_root.window !in s.host().projects() {
		return []Resource{}
	}
	root := s.invocation.workspace_root.window.clone()
	generation := s.host().project_generation(&root) or { u64(0) }
	resource := s.push(ProjectRes{ root: root, generation: generation }) or { return err }
	return [resource]
}

pub fn (mut s StoreData) projects() ![]Resource {
	s.require_named('project.read') or { return err }
	mut out := []Resource{}
	for root in s.host().projects() {
		generation := s.host().project_generation(&root) or { u64(0) }
		out << s.push(ProjectRes{ root: root.clone(), generation: generation }) or { return err }
	}
	return out
}

pub fn (s &StoreData) project_search_text(project Resource, query pluginapi.TextQuery, limit u32) !pluginapi.TextSearch {
	s.require_named('project.read') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().search_text(&s.invocation.client, &root, query, min(limit, max_find), &s.cancel, s.deadline) or { return err }
}

pub fn (s &StoreData) project_root_path(project Resource) !string {
	s.require_named('project.read') or { return err }
	root := s.project_root(project) or { return err }
	return to_ipc(&root)
}

fn to_ipc(path &string) string {
	$if windows {
		mut native := path.clone()
		if native.starts_with(r'\\?\UNC\') {
			native = r'\\' + native[8..]
		} else if native.starts_with(r'\\?\') && native.len >= 7 && native[5] == `:` {
			native = native[4..].clone()
		}
		mut ipc := native.replace('\\', '/')
		if ipc.len >= 2 && ipc[1] == `:` {
			ipc = ipc[..1].to_upper() + ipc[1..]
		}
		return ipc
	}
	return path.clone()
}

fn resolution_error(message string) IError {
	if message.ends_with('no such file') { return not_found(message) }
	return invalid(message)
}

pub fn (s &StoreData) project_read_file(project Resource, path string) !string {
	s.require_named('project.read') or { return err }
	root := s.project_root(project) or { return err }
	real := s.resolve_in_project(&root, &path) or { return resolution_error(err.msg()) }
	if text := s.host().buffer_text(&real) { return text }
	return s.services.sandbox_read_text(&real) or { return failed(err.msg()) }
}

pub fn (s &StoreData) project_read_bytes(project Resource, path string) ![]u8 {
	s.require_named('project.read') or { return err }
	root := s.project_root(project) or { return err }
	real := s.resolve_in_project(&root, &path) or { return resolution_error(err.msg()) }
	return s.services.sandbox_read_bytes(&real) or { return failed(err.msg()) }
}

pub fn (s &StoreData) project_exists(project Resource, path string) !bool {
	s.require_named('project.read') or { return err }
	root := s.project_root(project) or { return err }
	inside := s.inside_project(&root, &path) or { return invalid(err.msg()) }
	if !inside { return invalid('${path}: access outside the project root is not allowed') }
	if native_absolute(&path) { return os.exists(path) }
	if os.exists(os.join_path(root.clone(), path.clone())) { return true }
	for member in s.host().member_roots(&root) {
		if os.exists(os.join_path(member.clone(), path.clone())) { return true }
	}
	return false
}

pub fn (s &StoreData) project_stat(project Resource, path string) !FileStat {
	s.require_named('project.read') or { return err }
	root := s.project_root(project) or { return err }
	real := s.resolve_in_project(&root, &path) or { return resolution_error(err.msg()) }
	return file_stat(&real, &path) or { return err }
}

pub fn (s &StoreData) project_find_files(project Resource, glob string, limit u32) ![]string {
	s.require_named('project.read') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().find_files(&root, &glob, int(min(limit, max_find))) or { return err }
}

pub fn (s &StoreData) project_symbols(project Resource, query string, limit u32) ![]pluginapi.SymbolInfo {
	s.require_named('project.read') or { return err }
	if query.len > 256 { return invalid('symbol query exceeds 256 UTF-8 bytes') }
	root := s.project_root(project) or { return err }
	return s.host().symbols(&root, &query, int(min(limit, u32(1000))), &s.cancel, s.deadline) or { return err }
}

pub fn (s &StoreData) project_write_file(project Resource, path string, text string) ! {
	s.require_named('project.write') or { return err }
	if text.len > s.services.max_write_bytes {
		return too_much_to_write(&path, s.services.max_write_bytes)
	}
	root := s.project_root(project) or { return err }
	real := s.resolve_writable_in_project(&root, &path) or { return invalid(err.msg()) }
	os.mkdir_all(os.dir(real.clone())) or { return failed('${path}: ${err}') }
	s.host().write_text_file(&real, &text) or { return err }
}

pub fn (s &StoreData) project_generation(project Resource) !u64 {
	s.require_named('project.read') or { return err }
	s.require_api('project.generation', 18) or { return err }
	root := s.project_root(project) or { return err }
	return s.host().project_generation(&root) or { return err }
}

pub fn (mut s StoreData) project_drop(project Resource) ! {
	s.check_resource(project, .project) or { return err }
	s.delete_resource(project) or { return err }
}

pub fn (s &StoreData) document_at(project Resource, path string) !pluginapi.Document {
	s.require_named('project.read') or { return err }
	s.require_named('editor.read') or { return err }
	root := s.project_root(project) or { return err }
	real := s.resolve_in_project(&root, &path) or { return invalid(err.msg()) }
	return s.host().document(&real) or { return not_found('${real} is not open') }
}

fn check_edits(edits &[]pluginapi.TextEdit) ! {
	if edits.len > max_edits { return invalid('more than ${max_edits} edits') }
	mut total := u64(0)
	for edit in edits { total += u64(edit.text.len) }
	if total > u64(max_text * 8) { return invalid('edits too large') }
}

pub fn (s &StoreData) apply_edits_at(project Resource, path string, version u64, edits []pluginapi.TextEdit) !u64 {
	s.require_named('project.read') or { return err }
	s.require_named('editor.write') or { return err }
	check_edits(&edits) or { return err }
	root := s.project_root(project) or { return err }
	real := s.resolve_background_document_in_project(&root, &path) or { return invalid(err.msg()) }
	background := pluginapi.Scope{}
	return s.host().apply_edits(&background, &real, version, &edits) or { return err }
}

pub fn (s &StoreData) open_editors() ![]pluginapi.OpenEditor {
	s.require_named('editor.read') or { return err }
	s.require_window() or { return err }
	return s.host().open_editors(&s.invocation.client.window) or { return err }
}

pub fn (s &StoreData) editor_open(path string, selection ?pluginapi.Range) ! {
	s.require_window() or { return err }
	real := s.openable_path(&path) or { return err }
	s.services.editor_open(&s.invocation.client.window, &real, selection) or { return err }
}

pub fn (s &StoreData) editor_set_selections(editor Resource, selections []pluginapi.Range) ! {
	s.require_window() or { return err }
	if selections.len < 1 || selections.len > 1000 { return invalid('requires 1-1000 selections') }
	ctx := s.editor_context(editor) or { return err }
	s.host().editor_ranges(&s.invocation.client.window, &ctx.path, selections, false) or { return err }
}

pub fn (s &StoreData) editor_reveal(editor Resource, range pluginapi.Range) ! {
	s.require_window() or { return err }
	ctx := s.editor_context(editor) or { return err }
	s.host().editor_ranges(&s.invocation.client.window, &ctx.path, [core_range(range)], true) or { return err }
}

pub fn (s &StoreData) editor_path(editor Resource) !string {
	ctx := s.editor_context(editor) or { return err }
	return to_ipc(&ctx.path)
}

pub fn (s &StoreData) editor_language(editor Resource) !string {
	ctx := s.editor_context(editor) or { return err }
	return ctx.language.clone()
}

pub fn (s &StoreData) editor_document(editor Resource) !pluginapi.Document {
	s.require_named('editor.read') or { return err }
	ctx := s.editor_context(editor) or { return err }
	return s.host().document(&ctx.path) or { return not_found('${ctx.path} is not open') }
}

pub fn (s &StoreData) editor_selections(editor Resource) ![]pluginapi.Range {
	s.require_named('editor.read') or { return err }
	ctx := s.editor_context(editor) or { return err }
	return ctx.selections.clone()
}

pub fn (s &StoreData) editor_apply_edits(editor Resource, version u64, edits []pluginapi.TextEdit) !u64 {
	s.require_named('editor.write') or { return err }
	check_edits(&edits) or { return err }
	ctx := s.editor_context(editor) or { return err }
	return s.host().apply_edits(&s.invocation.client, &ctx.path, version, &edits) or { return err }
}

pub fn (mut s StoreData) editor_drop(editor Resource) ! {
	s.check_resource(editor, .editor) or { return err }
	s.delete_resource(editor) or { return err }
}

pub fn (mut s StoreData) invocation_project(invocation Resource) ![]Resource {
	_ = invocation
	if !s.invocation.workspace_root.present { return []Resource{} }
	root := s.invocation.workspace_root.window.clone()
	generation := s.host().project_generation(&root) or { u64(0) }
	result := s.push(ProjectRes{ root: root, generation: generation }) or { return err }
	return [result]
}

pub fn (mut s StoreData) invocation_editor(invocation Resource) ![]Resource {
	_ = invocation
	if s.invocation.editor.len == 0 { return []Resource{} }
	result := s.push(EditorRes{ ctx: s.invocation.editor[0].clone() }) or { return err }
	return [result]
}

pub fn (s &StoreData) invocation_selected_paths(invocation Resource) []string {
	_ = invocation
	mut out := []string{}
	for i, path in s.invocation.selected_paths {
		if i >= int(max_find) { break }
		out << to_ipc(&path)
	}
	return out
}

pub fn file_kind(kind os.FileType) FileKind {
	return match kind {
		.regular { .file }
		.directory { .directory }
		.symbolic_link { .symlink }
		else { .other }
	}
}

pub fn file_stat(real &string, shown &string) !FileStat {
	info := os.lstat(real.clone()) or {
		if err.code() == 2 { return not_found('${*shown}: no such file') }
		return failed(err.msg())
	}
	return FileStat{
		kind:     file_kind(info.get_filetype())
		size:     info.size
		modified: if info.mtime >= 0 {
			?u64(u64(info.mtime))
		} else {
			none
		}
	}
}

pub fn (s &StoreData) fs_plugin_dir() !string {
	dir := s.host().plugin_dir() or { return err }
	return to_ipc(&dir)
}

pub fn (s &StoreData) fs_read_file(path string) !string {
	real := s.granted_file(&path) or { return err }
	return s.host().read_text_file(&real, s.services.max_read_bytes) or { return err }
}

pub fn (s &StoreData) fs_read_bytes(path string) ![]u8 {
	real := s.granted_file(&path) or { return err }
	mut file := os.open(real.clone()) or {
		if err.code() == 2 { return not_found('${path}: no such file') }
		return failed('${path}: ${err}')
	}
	defer { file.close() }
	mut bytes := []u8{}
	for bytes.len <= s.services.max_read_bytes {
		wanted := min(64 << 10, s.services.max_read_bytes + 1 - bytes.len)
		mut chunk := []u8{len: wanted}
		count := file.read(mut chunk) or {
			if err is os.Eof { break }
			return failed('${path}: ${err}')
		}
		if count == 0 { break }
		bytes << chunk[..count]
	}
	if bytes.len > s.services.max_read_bytes {
		return invalid('${path}: larger than ${s.services.max_read_bytes >> 20} MiB')
	}
	return bytes
}

pub fn (s &StoreData) fs_stat(path string) !FileStat {
	real := s.granted_file(&path) or { return err }
	return file_stat(&real, &path) or { return err }
}

pub fn (s &StoreData) fs_read_dir(path string) ![]DirEntry {
	real := s.granted_file(&path) or { return err }
	names := os.ls(real.clone()) or {
		if err.code() == 2 { return not_found('${path}: no such directory') }
		if os.is_file(real.clone()) { return invalid('${path}: not a directory') }
		return failed('${path}: ${err}')
	}
	mut out := []DirEntry{}
	for i, name in names {
		if i >= s.services.max_list_entries { break }
		kind := if info := os.lstat(os.join_path(real.clone(), name.clone())) {
			file_kind(info.get_filetype())
		} else {
			FileKind.other
		}
		out << DirEntry{ name: name.clone(), kind: kind }
	}
	out.sort(a.name < b.name)
	return out
}

pub fn too_much_to_write(path &string, limit int) IError {
	return invalid('${*path}: more than ${limit >> 20} MiB to write')
}

pub fn (s &StoreData) fs_write_file(path string, text string) ! {
	if text.len > s.services.max_write_bytes {
		return too_much_to_write(&path, s.services.max_write_bytes)
	}
	real := s.writable_file(&path) or { return err }
	s.host().write_text_file(&real, &text) or { return err }
}

pub fn (s &StoreData) fs_write_bytes(path string, bytes []u8) ! {
	if bytes.len > s.services.max_write_bytes {
		return too_much_to_write(&path, s.services.max_write_bytes)
	}
	real := s.writable_file(&path) or { return err }
	s.host().write_bytes_file(&real, &bytes) or { return err }
}
