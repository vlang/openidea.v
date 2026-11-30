module withost

import os

fn validate_ipc_name(name &string, pattern bool) ! {
	pipe := name.starts_with('\\\\.\\pipe\\')
	unix := name.starts_with('/') || name.starts_with('~/') || name.starts_with('$TMPDIR/') || name.starts_with('$XDG_RUNTIME_DIR/')
	parts := if pipe { name[9..].split('\\') } else { name.split('/') }
	if !(pipe || unix) || name.contains('\x00') || name.contains('?') || name.len > 4096 || parts.len == 0 || parts.last().len == 0 {
		return invalid('ipc: expected an absolute socket path or named pipe; wildcards belong only in the last grant segment')
	}
	for i, part in parts {
		if part == '.' || part == '..' || (i + 1 < parts.len && part.contains('*')) {
			return invalid('ipc: invalid path segment')
		}
	}
	if !pattern && name.contains('*') {
		return invalid('ipc: connection name cannot contain a wildcard')
	}
}

pub fn native_ipc_name(name &string, expand bool) !string {
	validate_ipc_name(name, expand) or { return err }
	if !expand { return name.clone() }
	for prefix, key in {
		'~/':                'HOME'
		'$TMPDIR/':          'TMPDIR'
		'$XDG_RUNTIME_DIR/': 'XDG_RUNTIME_DIR'
	} {
		if name.starts_with(prefix) {
			base := os.getenv_opt(key.clone()) or { return invalid('${key} is not set') }
			expanded := base.trim_right('/') + '/' + name[prefix.len..]
			validate_ipc_name(&expanded, true) or { return err }
			return expanded
		}
	}
	return name.clone()
}

fn ipc_matches(pattern &string, name &string) bool {
	expanded := native_ipc_name(pattern, true) or { return false }
	target := native_ipc_name(name, true) or { return false }
	validate_ipc_name(&target, false) or { return false }
	separator := if expanded.starts_with('\\\\.\\pipe\\') { '\\' } else { '/' }
	pi := expanded.last_index(separator) or { return false }
	ti := target.last_index(separator) or { return false }
	if expanded[..pi] != target[..ti] { return false }
	pieces := expanded[pi + 1..].split('*')
	mut rest := target[ti + 1..].clone()
	if !rest.starts_with(pieces[0]) { return false }
	rest = rest[pieces[0].len..].clone()
	if pieces.len == 1 { return rest.len == 0 }
	for i in 1 .. pieces.len {
		piece := pieces[i]
		if i + 1 == pieces.len { return rest.ends_with(piece) }
		at := rest.index(piece) or { return false }
		rest = rest[at + piece.len..].clone()
	}
	return true
}
