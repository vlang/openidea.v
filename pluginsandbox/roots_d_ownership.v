module pluginsandbox

import encoding.utf8.validate
import os

pub const max_list_entries = 4096
pub const max_read_bytes = 16 << 20
pub const max_write_bytes = 16 << 20

pub fn resolve_in_root(root &string, path &string) !string {
	joined := joined_path(root, path)!
	if joined.root == '' {
		return outside(path)
	}
	real := canonical(&joined.path) or { return error('${*path}: no such file') }
	if relative_to(&real, &joined.root) == none {
		return outside(path)
	}
	return real
}

pub fn resolve_in_roots(roots &[]string, path &string) !string {
	if roots.len == 0 {
		return error('${*path}: no such file')
	}
	return first_root_resolving(roots, path, resolve_in_root)
}

fn background_control_name(name &string) bool {
	return protected_name(name) in ['.git', '.hg', '.svn', '.idea', '.openidea', '.vscode']
}

pub fn resolve_background_document_in_root(root &string, path &string) !string {
	if *path == '' || os.is_abs_path(*path) || (is_windows() && drive_prefix(path)) {
		return error('${*path}: background document paths must be project-relative')
	}
	if lexical_parts(path, is_windows()) == none {
		return refused(path)
	}
	parts := path_parts(path)
	if parts.len == 0 || '..' in parts || *path == '.' || path.starts_with('./')
		|| (is_windows() && path.starts_with('.\\')) {
		return error('${*path}: background document paths must not leave the project')
	}
	if lexical_parts(root, is_windows()) == none {
		return refused(root)
	}
	mut current := canonical(root) or { return error('project root unavailable: ${err.msg()}') }
	for i, part in parts {
		if background_control_name(&part) {
			return error('${*path}: background edits may not target VCS or IDE control files')
		}
		current = join_path(current, part.clone())
		meta := os.lstat(current.clone()) or { return error('${*path}: no such open document') }
		if is_link_or_reparse(&current, meta)! {
			return error('${*path}: background edits refuse symbolic links')
		}
		if i + 1 < parts.len && meta.get_filetype() != .directory {
			return error('${*path}: not a directory')
		}
		if i + 1 == parts.len && meta.get_filetype() != .regular {
			return error('${*path}: not a file')
		}
	}
	return current
}

pub fn resolve_background_document_in_roots(roots &[]string, path &string) !string {
	return first_root_resolving(roots, path, resolve_background_document_in_root)
}

pub fn inside_root(root &string, path &string) !bool {
	joined := joined_path(root, path)!
	if joined.root == '' {
		return false
	}
	real := resolve_real(&joined.path)
	return relative_to(&real, &joined.root) != none
}

pub fn inside_roots(roots &[]string, path &string) !bool {
	for root in roots {
		if inside_root(root, path)! {
			return true
		}
	}
	return false
}

pub fn innermost_root(roots &[]string, path &string) ?string {
	if !is_absolute(path) {
		return none
	}
	mut bases := []string{cap: roots.len * 2}
	mut canonical_roots := []string{cap: roots.len}
	for root in roots {
		real := resolve_real(root)
		bases << root.clone()
		bases << real.clone()
		canonical_roots << real
	}
	if judge(path, &bases, is_windows()) != .resolvable {
		return none
	}
	real := resolve_real(path)
	mut best := -1
	mut depth := -1
	for i, root in canonical_roots {
		if relative_to(&real, &root) != none {
			spelling := roots[i].clone()
			parts := path_parts(&spelling)
			if parts.len >= depth {
				depth = parts.len
				best = i
			}
		}
	}
	if best < 0 {
		return none
	}
	return roots[best].clone()
}

pub fn resolve_new_in_root(root &string, path &string) !string {
	joined := joined_path(root, path)!
	if joined.root == '' {
		return outside(path)
	}
	lexical := os.norm_path(joined.path.clone())
	mut parent := parent_of(&lexical) or { return outside(path) }
	name := os.base(lexical)
	mut missing := []string{}
	for !os.exists(parent.clone()) {
		above := parent_of(&parent) or { return outside(path) }
		missing << os.base(parent)
		parent = above
	}
	mut real := canonical(&parent) or { return error('${*path}: ${err.msg()}') }
	for i := missing.len - 1; i >= 0; i-- {
		real = join_path(real, missing[i].clone())
	}
	destination := join_path(real, name)
	return check_project_write(&joined.root, path, &destination)
}

pub fn resolve_writable_in_root(root &string, path &string) !string {
	joined := joined_path(root, path)!
	if joined.root == '' {
		return outside(path)
	}
	real := resolve_write_target(&joined.path, 40) or { return error('${*path}: ${err.msg()}') }
	return check_project_write(&joined.root, path, &real)
}

fn check_project_write(root &string, requested &string, destination &string) !string {
	if relative_to(destination, root) == none {
		return outside(requested)
	}
	if reaches_git_dir(root, destination) {
		return error("${*requested}: writing git's own files is not allowed")
	}
	return destination.clone()
}

pub fn resolve_writable_in_roots(roots &[]string, path &string) !string {
	return first_root_resolving(roots, path, resolve_writable_in_root)
}

pub fn resolve_new_in_roots(roots &[]string, path &string) !string {
	return first_root_resolving(roots, path, resolve_new_in_root)
}

fn first_root_resolving(roots &[]string, path &string, resolve fn (&string, &string) !string) !string {
	if roots.len == 0 {
		return outside(path)
	}
	first := roots[0].clone()
	result := resolve(&first, path) or { return resolve_members(roots, path, resolve, err) }
	return result
}

fn resolve_members(roots &[]string, path &string, resolve fn (&string, &string) !string, refusal IError) !string {
	for i, root in roots {
		if i > 0 {
			if real := resolve(root, path) {
				return real.clone()
			}
		}
	}
	return refusal
}

fn resolve_write_target(path &string, links_left int) !string {
	if lexical_parts(path, is_windows()) == none {
		return refused(path)
	}
	real := canonical(path) or { return resolve_missing_write(path, links_left, err) }
	return real
}

fn resolve_missing_write(path &string, links_left int, canonical_error IError) !string {
	if meta := os.lstat(*path) {
		if is_link_or_reparse(path, meta)! {
			if links_left == 0 {
				return error('too many symbolic links')
			}
			target := read_link(path)!
			if is_absolute(&target) {
				return resolve_write_target(&target, links_left - 1)
			}
			parent := parent_of(path) or { return error('no directory to put it in') }
			joined := join_path(parent, target)
			return resolve_write_target(&joined, links_left - 1)
		}
		return canonical_error
	} else {
		if err.code() != 2 {
			return canonical_error
		}
	}
	parent := parent_of(path) or { return error('no directory to put it in') }
	resolved := resolve_write_target(&parent, links_left)!
	name := os.base(*path)
	real := append_missing_part(&resolved, &name)
	if real != *path {
		return resolve_write_target(&real, links_left)
	}
	return real
}

fn append_missing_part(parent &string, leaf &string) string {
	if *leaf == '..' {
		return parent_of(parent) or { parent.clone() }
	}
	if *leaf == '.' {
		return parent.clone()
	}
	return join_path(*parent, *leaf)
}

pub fn read_text(real &string) !string {
	bytes := read_bytes(real)!
	text := bytes.bytestr()
	if !validate.utf8_string(text) {
		return error('${*real}: not valid UTF-8 text')
	}
	return text
}

pub fn read_bytes(real &string) ![]u8 {
	meta := os.stat(*real)!
	if meta.get_filetype() != .regular {
		return error('${*real}: not a file')
	}
	if meta.size > max_read_bytes {
		return too_large(real)
	}
	mut file := os.open(*real)!
	defer { file.close() }
	mut bytes := []u8{cap: int(meta.size)}
	mut buffer := []u8{len: 8192}
	for bytes.len <= max_read_bytes {
		count := file.read(mut buffer) or {
			if err is os.Eof {
				break
			}
			return err
		}
		if count == 0 {
			break
		}
		if count > max_read_bytes - bytes.len {
			return too_large(real)
		}
		bytes << buffer[..count]
	}
	return bytes
}

fn too_large(real &string) IError {
	return error('${*real}: file is larger than ${max_read_bytes >> 20} MiB')
}
