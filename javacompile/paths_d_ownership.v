module javacompile

import os

// Path::components removes redundant separators and internal dots without
// resolving parent components. normalize additionally resolves removable .. .
fn components(path &string, resolve_parents bool) string {
	$if windows {
		return path_components(path, resolve_parents, true)
	}
	return path_components(path, resolve_parents, false)
}

// The platform parameter makes drive/UNC root handling testable on every host.
fn path_components(path &string, resolve_parents bool, windows bool) string {
	text := if windows { path.replace('/', '\\') } else { path.clone() }
	sep := if windows { '\\' } else { '/' }
	mut prefix := ''
	mut body := text.clone()
	mut rooted_prefix := false
	if windows {
		mut unc := ''
		if body.starts_with('\\\\?\\UNC\\') {
			unc = '\\\\?\\UNC\\'
			body = body[8..].clone()
		} else if body.starts_with('\\\\?\\') {
			prefix = '\\\\?\\'
			body = body[4..].clone()
		} else if body.starts_with('\\\\') {
			unc = '\\\\'
			body = body[2..].clone()
		}
		if unc != '' {
			names := body.split('\\')
			if names.len >= 2 && names[0] != '' && names[1] != '' {
				prefix = unc + names[0] + '\\' + names[1]
				body = names[2..].join('\\')
				rooted_prefix = true
			} else {
				prefix = unc.clone()
			}
		}
		if body.len >= 2 && body[1] == `:` {
			prefix += body[..2]
			body = body[2..].clone()
		}
	}
	absolute := rooted_prefix || body.starts_with(sep)
	mut parts := []string{}
	if !resolve_parents && prefix == '' && !absolute && (body == '.' || body.starts_with('.' + sep)) {
		parts << '.'
	}
	for part in body.split(sep) {
		if part == '' || part == '.' { continue }
		if resolve_parents && part == '..' && parts.len > 0 && parts.last() != '..' {
			parts.delete_last()
		} else {
			parts << part.clone()
		}
	}
	joined := parts.join(sep.clone())
	return prefix + if absolute { sep } else { '' } + joined
}

// Rust Path::file_name returns no name for roots, current directories and
// unresolved parent components. os.base keeps those spellings verbatim.
fn path_file_name(path &string) string {
	clean := components(path, false)
	if clean == '' || clean.ends_with(os.path_separator) { return '' }
	name := os.base(clean)
	if name in ['', '.', '..', os.path_separator] { return '' }
	$if windows {
		if name.len == 2 && name[1] == `:` { return '' }
	}
	return name
}

pub fn normalize(path &string) string { return components(path, true) }

fn normalize_path(path string) string { return normalize(&path) }

pub fn subdir(root &string, rel &string) string {
	if os.is_abs_path(*rel) { return components(rel, false) }
	value := if rel.len == 0 { root.clone() } else { *root + os.path_separator + *rel }
	return components(&value, false)
}

fn relative_under(path &string, root &string) ?string {
	p := components(path, false)
	r := components(root, false)
	if p == r { return '' }
	if r == '' { return p.clone() }
	prefix := if r.ends_with(os.path_separator) { r.clone() } else { r + os.path_separator }
	if p.starts_with(prefix) { return p[prefix.len..].clone() }
	return none
}

fn path_under(path &string, root &string) bool { return relative_under(path, root) != none }

fn path_depth(path &string) int {
	return path.split(os.path_separator).filter(it != '').len + if os.is_abs_path(*path) {
		1
	} else {
		0
	}
}

pub fn rel_str(root &string, dir &string) string {
	return (relative_under(dir, root) or { dir.clone() }).replace('\\', '/')
}

fn parent_path(path &string) string {
	p := components(path, false)
	if p == os.path_separator { return '' }
	mut parent := os.dir(p)
	if parent == p { return '' }
	if parent == '.' && !p.contains(os.path_separator) { parent = '' }
	return parent
}

fn ancestors(path &string) []string {
	mut out := []string{}
	mut cursor := components(path, false)
	for {
		out << cursor.clone()
		if cursor == '' || cursor == os.path_separator { break }
		next := parent_path(&cursor)
		if next == cursor { break }
		cursor = next
	}
	return out
}

fn ancestors_within(root &string, file &string) []string {
	start := if os.is_dir(*file) { file.clone() } else { parent_path(file) }
	mut out := []string{}
	for dir in ancestors(&start) {
		if !path_under(&dir, root) { break }
		out << dir.clone()
	}
	return out
}

pub struct PathMap implements IClone {
pub:
	root      string
	canonical ?string
}

pub fn new_path_map(root &string) PathMap {
	canonical := canonical_path(root) or { return PathMap{ root: root.clone() } }
	return PathMap{
		root:      root.clone()
		canonical: if canonical != *root {
			?string(canonical.clone())
		} else {
			?string(none)
		}
	}
}

pub fn (paths &PathMap) resolve(printed &string, cwd &string, base ?string) string {
	mut abs := printed.clone()
	if !os.is_abs_path(*printed) {
		mut found := false
		if b := base {
			for dir in ancestors(&b) {
				candidate := subdir(&dir, printed)
				if os.exists(candidate) {
					abs = candidate.clone()
					found = true
					break
				}
			}
		}
		if !found { abs = subdir(cwd, printed) }
	}
	normalized := normalize(&abs)
	if canonical := paths.canonical {
		if rel := relative_under(&normalized, &canonical) { return subdir(&paths.root, &rel) }
	}
	return normalized
}
