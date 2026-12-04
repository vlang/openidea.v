module agenthost

import os

#include "@VMODROOT/agenthost/native_paths.h"

fn C.openidea_agenthost_canonical(&char, &char, int) int

fn canonical_path(path &string) !string {
	if path.contains('\x00'.to_owned()) {
		return failure(.io, 'path contains an interior NUL'.to_owned())
	}
	mut buffer := []u8{len: 131072}
	count := unsafe { C.openidea_agenthost_canonical(&char(path.str), &char(buffer.data), buffer.len) }
	if count < 0 { return error_with_code('cannot canonicalize ${*path}'.to_owned(), -count) }
	resolved := buffer[..count].bytestr()
	$if windows {
		return simplify_windows_canonical(&resolved)
	}
	return resolved.clone()
}

fn path_components(path &string) []string {
	mut spelling := (*path).clone()
	$if windows {
		spelling = spelling.replace('\\'.to_owned(), '/'.to_owned())
	}
	mut out := []string{}
	if spelling.starts_with('/'.to_owned()) { out << '/' }
	for index, part in spelling.split('/'.to_owned()) {
		if part.len == 0 { continue }
		if part == '.' {
			if index == 0 && !spelling.starts_with('/'.to_owned()) { out << '.' }
			continue
		}
		out << part.clone()
	}
	return out
}

fn path_equal(a &string, b &string) bool { return path_components(a) == path_components(b) }

pub fn validate_project_root(host &Host, root &string, requested ?string) !string {
	path := requested or { return (*root).clone() }
	if !os.is_abs_path(path) {
		return failure(.invalid_input, 'Choose an absolute project root'.to_owned())
	}
	canonical := canonical_path(&path) or { return err }
	window_root := canonical_path(root) or { return err }
	if path_equal(&canonical, &window_root) { return canonical }
	members := host.cell.get().services.cell.get().value.workspace(root) or { return err }
	for member in members { if path_equal(&member, &canonical) { return canonical } }
	return failure(.invalid_input, 'Agent project must be the window project or a workspace member'.to_owned())
}
