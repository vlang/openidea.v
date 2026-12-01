module childprocess

import os
import strings

const default_pathext = '.COM;.EXE;.BAT;.CMD'

pub fn executable_names(name &string, windows bool, pathext ?string) []string {
	if !windows {
		return [name.clone()]
	}
	provided := pathext or { default_pathext }
	list := if provided.trim_space() == '' { default_pathext } else { provided.clone() }
	lower := name.to_lower_ascii()
	mut names := []string{}
	for entry in list.split(';') {
		extension := entry.trim_space().to_lower_ascii()
		if extension.len < 2 || !extension.starts_with('.') {
			continue
		}
		if lower.ends_with(extension) {
			return [name.clone()]
		}
		names << *name + extension
	}
	return names
}

pub fn path_entries(search &string, windows bool) []string {
	if !windows {
		return search.split(':')
	}
	mut out := []string{}
	mut part := strings.new_builder(search.len)
	mut quoted := false
	for c in search.bytes() {
		if c == `"` {
			quoted = !quoted
		} else if c == `;` && !quoted {
			out << part.str()
			part.clear()
		} else {
			part.write_u8(c)
		}
	}
	out << part.str()
	return out
}

fn join_path_entries(entries &[]string, windows bool) ?string {
	if !windows {
		for entry in entries {
			if entry.contains(':') {
				return none
			}
		}
		return entries.join(':')
	}
	mut parts := []string{}
	for entry in entries {
		if entry.contains('"') {
			return none
		}
		parts << if entry.contains(';') { '"${*entry}"' } else { entry.clone() }
	}
	return parts.join(';')
}

fn native_windows() bool {
	return $if windows { true } $else { false }
}

pub fn find_executable_in(name &string, search &string, windows bool, pathext ?string) ?string {
	names := executable_names(name, windows, pathext)
	for dir in path_entries(search, windows) {
		if dir == '' {
			continue
		}
		if candidate := executable_in_dir(&names, &dir) {
			return candidate.clone()
		}
	}
	return none
}

fn executable_in_dir(names &[]string, dir &string) ?string {
	for name in names {
		path := if os.is_abs_path(*name) { name.clone() } else { os.join_path(*dir, *name) }
		if os.is_file(path) {
			return path.clone()
		}
	}
	return none
}

pub fn find_executable(name &string, search &string) ?string {
	key := 'PATHEXT'
	return find_executable_in(name, search, native_windows(), host_var_os(&key))
}

pub fn needs_sh(program &string) bool {
	$if windows {
		return false
	} $else {
		if !os.is_abs_path(*program) {
			return false
		}
		info := os.stat(*program) or { return false }
		if info.get_filetype() != .regular || info.mode & 0o111 != 0 {
			return false
		}
		mut file := os.open(*program) or { return false }
		defer { file.close() }
		mut magic := []u8{len: 2}
		count := file.read(mut magic) or { return false }
		return count == 2 && magic[0] == `#` && magic[1] == `!`
	}
}

pub fn with_user_path(path &string) string {
	if extra := user_path() {
		return append_path_entries(path, &extra)
	}
	return path.clone()
}

fn append_path_entries(path &string, extra &string) string {
	windows := native_windows()
	mut dirs := path_entries(path, windows).filter(it != '')
	for dir in path_entries(extra, windows) {
		if dir != '' && dir !in dirs {
			dirs << dir.clone()
		}
	}
	return join_path_entries(&dirs, windows) or { path.clone() }
}

$if !windows {
	pub fn user_path() ?string {
		return none
	}
}
