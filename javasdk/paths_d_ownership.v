module javasdk

import os
import childprocess

fn exe(name &string) string {
	$if windows {
		return *name + '.exe'
	} $else {
		return name.clone()
	}
}

// Platform-explicit forms keep Windows component semantics testable on Unix.
fn path_join(base &string, child &string) string {
	$if windows {
		return path_join_for(base, child, true)
	} $else {
		return path_join_for(base, child, false)
	}
}

fn path_join_for(base &string, child &string, windows bool) string {
	if !windows {
		if child.starts_with('/') || *base == '' { return child.clone() }
		return *base + if base.ends_with('/') { '' } else { '/' } + *child
	}
	if windows_prefix(child).length > 0 { return child.clone() }
	if base.starts_with('\\\\?\\') && child.len > 0 { return windows_verbatim_join(base, child) }
	if child.starts_with('\\') || child.starts_with('/') {
		prefix := windows_prefix(base)
		return base[..prefix.length] + *child
	}
	if *base == '' { return child.clone() }
	prefix := windows_prefix(base)
	if prefix.disk && base.len == prefix.length { return *base + *child }
	return *base + if base.ends_with('/') || base.ends_with('\\') { '' } else { '\\' } + *child
}

struct WindowsPrefix {
	length   int
	disk     bool
	verbatim bool
	rooted   bool
	key      string
}

fn windows_prefix(path &string) WindowsPrefix {
	if path.len >= 4 && path.starts_with('\\\\?\\') {
		if path[4..].starts_with('UNC\\') {
			end := unc_prefix_end(path, 8, true)
			if end > 8 {
				return WindowsPrefix{ length: end, verbatim: true, rooted: true, key: path[..end].clone() }
			}
		}
		if path.len >= 6 && ascii_letter((*path)[4]) && (*path)[5] == `:` {
			return WindowsPrefix{ length: 6, disk: true, verbatim: true, key: path[..6].to_upper_ascii() }
		}
		mut end := 4
		for end < path.len && (*path)[end] != `\\` { end++ }
		return WindowsPrefix{ length: end, verbatim: true, rooted: true, key: path[..end].clone() }
	}
	if path.len >= 4 && path.starts_with('\\\\.\\') {
		mut end := 4
		for end < path.len && (*path)[end] != `\\` && (*path)[end] != `/` { end++ }
		return WindowsPrefix{ length: end, rooted: true, key: path[..end].replace('/', '\\') }
	}
	if path.len >= 2 && win_separator((*path)[0], false) && win_separator((*path)[1], false) {
		end := unc_prefix_end(path, 2, false)
		if end > 2 {
			return WindowsPrefix{ length: end, rooted: true, key: path[..end].replace('/', '\\') }
		}
	}
	if path.len >= 2 && ascii_letter((*path)[0]) && (*path)[1] == `:` {
		return WindowsPrefix{ length: 2, disk: true, key: path[..2].to_upper_ascii() }
	}
	return WindowsPrefix{}
}

fn ascii_letter(b u8) bool { return (b >= `a` && b <= `z`) || (b >= `A` && b <= `Z`) }

fn win_separator(b u8, verbatim bool) bool { return b == `\\` || (!verbatim && b == `/`) }

fn unc_prefix_end(path &string, start int, verbatim bool) int {
	mut end := start
	for end < path.len && !win_separator((*path)[end], verbatim) { end++ }
	if end == start || end >= path.len { return 0 }
	end++
	share := end
	for end < path.len && !win_separator((*path)[end], verbatim) { end++ }
	return if end > share { end } else { 0 }
}

struct PathComponent implements IClone {
	text   string
	end    int
	root   bool
	prefix bool
}

fn (part &PathComponent) clone() PathComponent {
	return PathComponent{ text: part.text.clone(), end: part.end, root: part.root, prefix: part.prefix }
}

fn parsed_components(path &string, windows bool) []PathComponent {
	mut result := []PathComponent{}
	prefix := if windows { windows_prefix(path) } else { WindowsPrefix{} }
	mut at := prefix.length
	if at > 0 { result << PathComponent{ text: prefix.key.clone(), end: at, prefix: true } }
	rooted := at < path.len && (if windows {
		win_separator((*path)[at], prefix.verbatim)
	} else {
		(*path)[at] == `/`
	})
	if rooted || prefix.rooted {
		end := if rooted { at + 1 } else { at }
		result << PathComponent{ text: if windows { '\\' } else { '/' }, end: end, root: true }
	}
	for at < path.len {
		separator := if windows {
			win_separator((*path)[at], prefix.verbatim)
		} else {
			(*path)[at] == `/`
		}
		if separator {
			at++
			continue
		}
		start := at
		for at < path.len && !(if windows {
			win_separator((*path)[at], prefix.verbatim)
		} else {
			(*path)[at] == `/`
		}) {
			at++
		}
		part := path[start..at]
		if part == '.' && !prefix.verbatim && !(start == 0 && result.len == 0) { continue }
		result << PathComponent{ text: part.clone(), end: at }
	}
	return result.clone()
}

fn path_components(path &string) []string {
	mut result := []string{}
	$if windows {
		for part in parsed_components(path, true) { result << part.text.clone() }
	} $else {
		for part in parsed_components(path, false) { result << part.text.clone() }
	}
	return result
}

fn starts_path(path &string, root &string) bool {
	left := path_components(path)
	right := path_components(root)
	if left.len < right.len { return false }
	for i, part in right { if part != left[i] { return false } }
	return true
}

fn parent_path(path &string) ?string {
	$if windows {
		return parent_for(path, true)
	} $else {
		return parent_for(path, false)
	}
}

fn parent_for(path &string, windows bool) ?string {
	parts := parsed_components(path, windows)
	if parts.len == 0 || parts[parts.len - 1].root || parts[parts.len - 1].prefix { return none }
	if parts.len == 1 { return ''.to_owned() }
	return path[..parts[parts.len - 2].end].clone()
}

fn file_name(path &string) ?string {
	$if windows {
		return filename_for(path, true)
	} $else {
		return filename_for(path, false)
	}
}

fn filename_for(path &string, windows bool) ?string {
	parts := parsed_components(path, windows)
	if parts.len == 0 { return none }
	last := parts[parts.len - 1]
	if last.root || last.prefix || last.text in ['.', '..'] { return none }
	return last.text.clone()
}

fn windows_verbatim_join(base &string, child &string) string {
	prefix := windows_prefix(base)
	mut components := []string{}
	if !child.starts_with('/') && !child.starts_with('\\') {
		for part in base[prefix.length..].split('\\') {
			if part != '' { components << part.clone() }
		}
	}
	for part in child.replace('/', '\\').split('\\') {
		if part == '' || part == '.' { continue }
		if part == '..' {
			if components.len > 0 && components.last() !in ['.', '..'] { components.delete_last() }
			continue
		}
		components << part.clone()
	}
	return base[..prefix.length] + '\\' + components.join('\\')
}

fn launch_path(path &string) ?string {
	real := canonical_path(path) or { return none }
	$if windows {
		if path.len >= 3 && (*path)[1] == `:` && (real.len < 2 || path[..2].to_lower_ascii() != real[..2].to_lower_ascii()) {
			root := path[..2] + '\\'
			mapped := canonical_path(root) or { return real.clone() }
			if starts_path(real, mapped) {
				return path_join(root, real[mapped.len..].trim_left('\\/'.to_owned()))
			}
		}
	}
	return real.clone()
}

fn children(dir &string) []string {
	mut out := []string{}
	for name in os.ls(dir.clone()) or { return out } { out << path_join(dir, name) }
	out.sort()
	return out
}

fn jdk_homes(root &string) []string {
	mut out := []string{}
	for dir in children(root) {
		out << path_join(dir, 'Contents/Home'.to_owned())
		out << path_join(dir, 'libexec/openjdk.jdk/Contents/Home'.to_owned())
		out << dir.clone()
	}
	return out
}

fn host_home() ?string {
	$if windows {
		return os.getenv_opt('USERPROFILE')
	} $else {
		if value := os.getenv_opt('HOME') { return value }
		return none
	}
}

fn path_entries(value &string) []string {
	$if windows {
		return childprocess.path_entries(value, true)
	} $else {
		return childprocess.path_entries(value, false)
	}
}
