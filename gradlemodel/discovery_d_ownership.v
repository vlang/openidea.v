@[has_globals]
module gradlemodel

import buildroots
import os
import sync
import time

const build_dirs_ttl = 30 * time.second

struct BuildDirsEntry {
	at   i64
	dirs []string
}

struct BuildDirsCache {
mut:
	entries map[string]BuildDirsEntry
	mutex   &sync.Mutex = unsafe { nil }
}

__global build_dirs_state = &BuildDirsCache{ mutex: sync.new_mutex() }

fn markers() []string {
	mut names := settings_files.clone()
	names << build_files_names.clone()
	return names
}

fn discover(root &string) []string {
	names := markers()
	return buildroots.discover(root, &names)
}

pub fn build_dir(root &string) ?string {
	dirs := build_dirs(root)
	if dirs.len == 0 {
		return none
	}
	return dirs[0].clone()
}

fn build_dirs(root &string) []string {
	// Keep invalidation and refresh ordered across callers, including a watcher
	// firing while a directory is being scanned.
	mut state := build_dirs_state
	state.mutex.lock()
	defer { state.mutex.unlock() }
	return refresh_build_dirs(root, mut state)
}

fn refresh_build_dirs(root &string, mut state BuildDirsCache) []string {
	dirs := discover(root)
	now := i64(time.sys_mono_now())
	for path in state.entries.keys() {
		if now - state.entries[path].at >= build_dirs_ttl {
			state.entries.delete(path)
		}
	}
	state.entries[root.clone()] = BuildDirsEntry{ at: now, dirs: dirs.clone() }
	return dirs
}

fn cached_build_dirs(root &string) []string {
	mut state := build_dirs_state
	state.mutex.lock()
	defer { state.mutex.unlock() }
	if entry := state.entries[*root] {
		if i64(time.sys_mono_now()) - entry.at < build_dirs_ttl {
			return entry.dirs.clone()
		}
	}
	return refresh_build_dirs(root, mut state)
}

pub fn forget_build_dirs(root &string) {
	mut state := build_dirs_state
	state.mutex.lock()
	defer { state.mutex.unlock() }
	for key in state.entries.keys() {
		if within(root, &key) || within(&key, root) {
			state.entries.delete(key)
		}
	}
}

fn join(root &string, path &string) string {
	if os.is_abs_path(*path) || *root == '' {
		return path.clone()
	}
	if *path == '' {
		return root.clone()
	}
	$if windows {
		return os.join_path(*root, *path)
	}
	return root.trim_right('/') + '/' + *path
}

fn path_parts(path &string) []string {
	$if windows {
		return path.split_any('/\\').filter(it != '' && it != '.')
	}
	return path.split('/').filter(it != '' && it != '.')
}

fn is_network(path &string) bool {
	spelling := path.replace('\\', '/').to_lower_ascii()
	return spelling.starts_with('//?/unc/') || (spelling.starts_with('//') && !spelling.starts_with('//?/'))
}

fn within(path &string, root &string) bool {
	if os.is_abs_path(*path) != os.is_abs_path(*root) {
		return false
	}
	$if windows {
		if is_network(path) != is_network(root) {
			return false
		}
	}
	parts := path_parts(path)
	base := path_parts(root)
	return parts.len >= base.len && parts[..base.len] == base
}

fn rel(root &string, path &string) string {
	if within(path, root) {
		parts := path_parts(path)
		base := path_parts(root)
		return parts[base.len..].join('/')
	}
	return path.replace('\\', '/')
}

fn normalize(path &string) string {
	return os.norm_path(*path)
}

pub fn normalize_linked_projects(root &string, dirs &[]string) ![]string {
	if !os.is_dir(*root) {
		return error('Gradle project root does not exist: ${*root}')
	}
	base := os.real_path(*root)
	names := markers()
	mut identities := []string{}
	for dir in dirs {
		path := join(&base, dir)
		if !os.is_dir(path) || !buildroots.has_marker(&path, &names) {
			return error('No Gradle build in ${path}')
		}
		canon := os.real_path(path)
		identity := rel(&base, &canon)
		if identity !in identities {
			identities << identity.clone()
		}
	}
	return identities
}

pub fn linked_project_key(root &string, dir &string) string {
	path := join(root, dir)
	if os.exists(*root) && os.exists(path) {
		base := os.real_path(*root)
		canon := os.real_path(path)
		return rel(&base, &canon)
	}
	return dir.replace('\\', '/')
}

pub fn linked_dirs(root &string, projects ?[]string) []string {
	return linked_dirs_from(root, projects, build_dirs)
}

pub fn linked_dirs_cached(root &string, projects ?[]string) []string {
	return linked_dirs_from(root, projects, cached_build_dirs)
}

fn linked_dirs_from(root &string, projects ?[]string, discover_fn fn (&string) []string) []string {
	mut out := []string{}
	if dirs := projects {
		for dir in dirs {
			asked := [dir.clone()]
			linked := normalize_linked_projects(root, &asked) or { continue }
			if linked[0] !in out {
				out << linked[0].clone()
			}
		}
	} else {
		for dir in discover_fn(root) {
			out << rel(root, &dir)
		}
	}
	return out
}

pub fn external_roots(root &string, dirs &[]string) []string {
	mut paths := []string{}
	for dir in dirs {
		path := join(root, dir)
		if !within(&path, root) {
			paths << path.clone()
		}
	}
	paths.sort()
	mut out := []string{}
	for path in paths {
		if !within_any(&path, &out) {
			out << path.clone()
		}
	}
	return out
}

fn within_any(path &string, parents &[]string) bool {
	for parent in parents {
		if within(path, parent) {
			return true
		}
	}
	return false
}

pub fn cache_dir(cache &string, build_dir &string) string {
	if *build_dir == '' {
		return cache.clone()
	}
	mut hash := u64(0xcbf29ce484222325)
	for byte in build_dir.bytes() {
		hash = (hash ^ u64(byte)) * u64(0x100000001b3)
	}
	return os.join_path(*cache, 'gradle', '${hash:016x}')
}
