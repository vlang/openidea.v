module sdkdiscover

import os
import childprocess

fn join(base_borrow &string, path_borrow &string) string {
	base := base_borrow.clone()
	path := path_borrow.clone()

	if os.is_abs_path(path) { return path.clone() }
	return os.join_path(base, path)
}

fn parent(path_borrow &string) ?string {
	path := path_borrow.clone()

	if path == '' || path == os.path_separator { return none }
	p := os.dir(path.clone())
	if p == path { return none }
	return if p == '.' && !path.contains(os.path_separator) { ''.to_owned() } else { p.clone() }
}

fn grandparent(path_borrow &string) ?string {
	path := path_borrow.clone()
	p := parent(path) or { return none }
	return parent(p)
}

fn filename(path_borrow &string) string {
	path := path_borrow.clone()
	return os.file_name(path.trim_right(os.path_separator))
}

fn starts_path(path_borrow &string, root_borrow &string) bool {
	path := path_borrow.clone()
	root := root_borrow.clone()

	return path == root || path.starts_with(root.trim_right(os.path_separator) + os.path_separator)
}

fn ends_path(path_borrow &string, suffix_borrow &string) bool {
	path := path_borrow.clone()
	suffix := suffix_borrow.clone()
	return path == suffix || path.ends_with(os.path_separator + suffix)
}

fn canonical(path_borrow &string) ?string {
	path := path_borrow.clone()
	if !os.exists(path) { return none }
	return os.real_path(path)
}

fn real_or_path(path_borrow &string) string {
	path := path_borrow.clone()
	return canonical(path) or { path.clone() }
}

fn bin_dir() string {
	$if windows {
		return 'Scripts'
	} $else {
		return 'bin'
	}
}

fn exe(name_borrow &string) string {
	name := name_borrow.clone()
	$if windows {
		return name + '.exe'
	} $else {
		return name.clone()
	}
}

fn home_dir() ?string {
	if home := os.getenv_opt('HOME') { return home }
	return os.getenv_opt('USERPROFILE')
}

fn host_env() map[string]string {
	mut result := map[string]string{}
	for item in childprocess.host_vars() { result[item.name.clone()] = item.value.clone() }
	return result
}

fn project_env(root_borrow &string) map[string]string {
	root := root_borrow.clone()

	mut result := map[string]string{}
	for item in childprocess.host_vars_in(&root) { result[item.name.clone()] = item.value.clone() }
	return result
}

fn nonempty(env &map[string]string, key_borrow &string) ?string {
	key := key_borrow.clone()

	if value := env[key] {
		if value != '' { return value.clone() }
	}
	return none
}

fn search_path() string { return search_path_in(''.to_owned()) }

fn split_path(path_borrow &string) []string {
	path := path_borrow.clone()

	$if windows {
		return childprocess.path_entries(&path, true)
	} $else {
		return childprocess.path_entries(&path, false)
	}
}

fn which(name_borrow &string) ?string {
	name := name_borrow.clone()
	path := search_path()
	return childprocess.find_executable(&name, &path)
}

fn executables_in(name_borrow &string, dirs &[]string) []string {
	name := name_borrow.clone()

	key := 'PATHEXT'
	ext := childprocess.host_var_os(&key)
	names := childprocess.executable_names(&name, current() == .windows, ext)
	mut found := []string{}
	for dir in dirs {
		if *dir == '' { continue }
		for candidate in names {
			p := join(dir, candidate)
			if os.is_file(p) {
				found << p
				break
			}
		}
	}
	return found
}

fn native_is_shims_dir(path &string) bool {
	for manager in manager_directories() {
		if *path == join(manager.path, 'shims'.to_owned()) { return true }
	}
	return false
}

fn (d &Discovery) is_shim(path_borrow &string) bool {
	path := path_borrow.clone()

	p := parent(path) or { return false }
	return d.services.is_shims_dir(p)
}

fn is_system_dir(path &string) bool { return *path in system_dirs }

fn venv_of(python_borrow &string) ?string {
	python := python_borrow.clone()

	home := grandparent(python) or { return none }
	if os.is_file(join(home, 'pyvenv.cfg'.to_owned())) { return home.clone() }
	return none
}

pub fn subdirs(dir_borrow &string) []string {
	dir := dir_borrow.clone()

	mut out := []string{}
	for name in os.ls(dir) or { return out } {
		path := join(dir, name)
		if os.is_dir(path) { out << path }
	}
	out.sort()
	return out
}

pub fn dedupe_by_real_path(paths &[]Candidate) []Candidate {
	mut seen := map[string]bool{}
	mut out := []Candidate{}
	for i in 0 .. paths.len {
		if !os.is_file(paths[i].path) { continue }
		real := real_or_path(paths[i].path)
		if real in seen { continue }
		seen[real] = true
		out << paths[i].clone()
	}
	return out
}

fn ancestors(root_borrow &string) []string {
	root := root_borrow.clone()

	mut dirs := []string{}
	mut next := root.clone()
	for {
		dirs << next.clone()
		p := parent(next) or { break }
		next = p
	}
	return dirs
}

fn launch_path(path_borrow &string) ?string {
	path := path_borrow.clone()

	real := canonical(path) or { return none }
	$if windows {
		if path.len >= 3 && path[1] == `:` && (real.len < 2 || path[..2].to_lower() != real[..2].to_lower()) {
			root := path[..2] + '\\'
			mapped := canonical(root) or { return real.clone() }
			if starts_path(real, mapped) { return join(root, real[mapped.len..].trim_left('\\/')) }
		}
	}
	return real.clone()
}

fn min(a int, b int) int { return if a < b { a } else { b } }
