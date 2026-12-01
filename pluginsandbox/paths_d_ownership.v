module pluginsandbox

import os

enum Lexical {
	resolvable
	outside
	refused
}

struct LexicalPath {
	parts    []string
	remote   bool
	absolute bool
}

fn judge(path &string, bases &[]string, windows bool) Lexical {
	asked := lexical_parts(path, windows) or { return .refused }
	if !asked.remote {
		return .resolvable
	}
	for base in bases {
		if parts := lexical_parts(base, windows) {
			if parts.absolute && prefix_parts(&asked.parts, &parts.parts) {
				return .resolvable
			}
		}
	}
	return .outside
}

fn prefix_parts(path &[]string, base &[]string) bool {
	if base.len > path.len {
		return false
	}
	for i in 0 .. base.len {
		if path[i] != base[i] {
			return false
		}
	}
	return true
}

fn lexical_parts(path &string, windows bool) ?LexicalPath {
	if path.contains('\x00') {
		return none
	}
	mut text := if windows { path.replace('\\', '/') } else { path.clone() }
	if windows && text.starts_with('//./') {
		return none
	}
	if windows && text.starts_with('//?/') {
		remainder := text[4..]
		if remainder.to_lower_ascii().starts_with('unc/') {
			text = '//' + remainder[4..]
		} else if drive_prefix(&remainder) && remainder.len > 2 && remainder[2] == `/` {
			text = remainder.clone()
		} else {
			return none
		}
	}
	mut parts := []string{}
	mut remote := false
	mut absolute := false
	mut start := 0
	if windows && text.starts_with('//') {
		share := text[2..].split('/')
		if share.len < 2 || share[0] in ['', '.', '..'] || share[1] in ['', '.', '..']
			|| share[0].contains(':') || share[1].contains(':') {
			return none
		}
		parts << '//${share[0]}/${share[1]}'.to_lower()
		start = 3 + share[0].len + share[1].len
		remote = true
		absolute = true
	} else if windows && drive_prefix(&text) {
		parts << text[..2].to_lower_ascii()
		start = 2
		absolute = text.len > 2 && text[2] == `/`
	}
	if remote || (start < text.len && text[start] == `/`) {
		parts << '/'
		if !windows {
			absolute = true
		}
	}
	anchored := parts.len
	for part in text[start..].split('/') {
		match part {
			'', '.' {}
			'..' {
				if parts.len > anchored {
					parts.pop()
				}
			}
			else {
				if windows && (part.contains(':') || names_device(&part)) {
					return none
				}
				parts << if windows { part.to_lower() } else { part.clone() }
			}
		}
	}
	return LexicalPath{ parts: parts, remote: remote, absolute: absolute }
}

fn drive_prefix(path &string) bool {
	return path.len >= 2 && (*path)[0].is_letter() && (*path)[1] == `:`
}

fn names_device(name &string) bool {
	stem := name.all_before('.').trim_right(' ').to_upper_ascii()
	if stem in ['CON', 'PRN', 'AUX', 'NUL', 'CONIN$', 'CONOUT$'] {
		return true
	}
	return (stem.starts_with('COM') || stem.starts_with('LPT')) && stem[3..] in [
		'0',
		'1',
		'2',
		'3',
		'4',
		'5',
		'6',
		'7',
		'8',
		'9',
		'¹',
		'²',
		'³',
	]
}

fn is_absolute(path &string) bool {
	$if windows {
		// A drive-relative or drive-root-relative name is not absolute.
		parsed := lexical_parts(path, true) or { return false }
		return parsed.absolute
	} $else {
		return path.starts_with('/')
	}
}

fn path_parts(path &string) []string {
	$if windows {
		return path.split_any('\\/').filter(it != '' && it != '.')
	} $else {
		return path.split('/').filter(it != '' && it != '.')
	}
}

fn relative_to(path &string, root &string) ?[]string {
	plain_path := strip_verbatim(path)
	plain_root := strip_verbatim(root)
	$if windows {
		if (plain_path.starts_with('\\\\') || plain_path.starts_with('//')) !=
			(plain_root.starts_with('\\\\') || plain_root.starts_with('//')) {
			return none
		}
	}
	parts := path_parts(&plain_path)
	base := path_parts(&plain_root)
	if !prefix_parts(&parts, &base) {
		return none
	}
	return parts[base.len..]
}

fn refused(path &string) IError {
	return error('${*path}: devices, pipes and file streams are not allowed')
}

fn outside(path &string) IError {
	return error('${*path}: access outside the project root is not allowed')
}

fn is_windows() bool {
	return $if windows { true } $else { false }
}

fn strip_verbatim(path &string) string {
	$if windows {
		if path.starts_with('\\\\?\\') {
			rest := path[4..]
			if drive_prefix(&rest) && rest.len < 260 && rest.len >= 3 && rest[2] == `\\` {
				for part in rest[3..].split('\\') {
					if part.ends_with(' ') || part.ends_with('.') || part.contains('/') {
						return path.clone()
					}
				}
				return rest.clone()
			}
		}
	}
	return path.clone()
}

fn join_path(base string, name string) string {
	$if windows {
		return os.join_path(base, name)
	} $else {
		if name == '' {
			return base
		}
		return base.trim_right('/') + '/' + name
	}
}

fn parent_of(path &string) ?string {
	parent := os.parent_dir(*path)
	if parent == '' {
		return none
	}
	return parent
}

fn joined_path(root &string, path &string) !JoinedPath {
	if *path == '' {
		return error('empty path')
	}
	if lexical_parts(root, is_windows()) == none {
		return refused(root)
	}
	if lexical_parts(path, is_windows()) == none {
		return refused(path)
	}
	real_root := canonical(root) or {
		return error('project root unavailable: ${err.msg()}')
	}
	joined := if is_absolute(path) { path.clone() } else { join_path(real_root.clone(), *path) }
	bases := [root.clone(), real_root.clone()]
	match judge(&joined, &bases, is_windows()) {
		.outside { return JoinedPath{} }
		.refused { return refused(path) }
		.resolvable { return JoinedPath{ root: real_root, path: joined } }
	}
}

struct JoinedPath {
	root string
	path string
}

pub fn resolve_real(path &string) string {
	mut candidate := path.clone()
	mut tail := []string{}
	for {
		if real := canonical(&candidate) {
			mut resolved := real.clone()
			for i := tail.len - 1; i >= 0; i-- {
				if tail[i] == '..' {
					resolved = parent_of(&resolved) or { resolved.clone() }
				} else if tail[i] != '.' {
					resolved = join_path(resolved, tail[i].clone())
				}
			}
			return resolved
		}
		parent := parent_of(&candidate) or { return path.clone() }
		tail << os.base(candidate)
		candidate = parent
	}
	return path.clone()
}

fn protected_name(name &string) string {
	return name.all_before(':').trim_right(' .').to_lower_ascii()
}

fn names_git_dir(parts &[]string) bool {
	for part in parts {
		if protected_name(part) == '.git' {
			return true
		}
	}
	return false
}

fn reaches_git_dir(root &string, path &string) bool {
	if relative := relative_to(path, root) {
		if names_git_dir(&relative) {
			return true
		}
	}
	real := resolve_real(path)
	if relative := relative_to(&real, root) {
		return names_git_dir(&relative)
	}
	return false
}
