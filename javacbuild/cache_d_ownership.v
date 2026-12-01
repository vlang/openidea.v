module javacbuild

import x.json2
import os
import rand

const classpath_cache_version = u32(1)

struct CachedClasspath {
	version   u32
	digest    string
	classpath string
}

struct Probe {
	target      SingleFileTarget
	fingerprint string
	cache_path  string
}

pub fn module_classpath(root &string, model &BuildModel, module_path &string, test bool, local_repo ?string, cache &string, cancel &CancellationToken) !string {
	modules := [module_path.clone()]
	return module_classpaths(root, model, &modules, test, local_repo, cache, cancel)
}

pub fn module_classpath_without_build(root &string, model &BuildModel, module_path &string, test bool, cache &string, cancel &CancellationToken) !string {
	check_cancelled(cancel)!
	target := module_target(root, model, module_path, test)!
	if path := classpath_cache_path(root, cache, &target.module, test) {
		if cached := read_classpath(root, &path) {
			return cached.classpath.clone()
		}
	}
	return classpath(root, model, &target, if test { 'test' } else { 'runtime' }, false, cancel)
}

pub fn module_classpaths(root &string, model &BuildModel, modules &[]string, test bool, local_repo ?string, cache &string, cancel &CancellationToken) !string {
	check_cancelled(cancel)!
	repo := local_repo or { '' }
	mut probes := []Probe{}
	for i, module_path in modules {
		target := module_target(root, model, module_path, test) or {
			if i == 0 {
				return err
			}
			continue
		}
		if i > 0 && !can_batch(&probes, &target) {
			continue
		}
		fingerprint := launch_fingerprint(root, model, &target, if repo == '' {
			?string(none)
		} else {
			?string(repo.clone())
		}, cancel)!
		cache_path := classpath_cache_path(root, cache, &target.module, test) or { '' }
		if cached := warm_classpath(root, &cache_path, &fingerprint) {
			if i == 0 {
				return cached.clone()
			}
			continue
		}
		probes << Probe{
			target:      target
			fingerprint: fingerprint
			cache_path:  cache_path
		}
	}
	scope := if test { 'test' } else { 'runtime' }
	return execute_probes(root, model, &probes, &scope, cancel)
}

fn execute_probes(root &string, model &BuildModel, probes &[]Probe, scope &string, cancel &CancellationToken) !string {
	mut targets := []&SingleFileTarget{cap: probes.len}
	for i in 0 .. probes.len {
		targets << &probes[i].target
	}
	paths := classpaths(root, model, &targets, scope, true, cancel) or {
		if targets.len <= 1 || cancel.is_cancelled() {
			return err
		}
		// A failing secondary target must not prevent the requested module from launching.
		first := [targets[0]]
		classpaths(root, model, &first, scope, true, cancel)!
	}
	check_cancelled(cancel)!
	for i, probe in probes {
		if i == paths.len {
			break
		}
		path := paths[i].clone()
		save_probe(probe, &path)
	}
	return paths[0].clone()
}

fn can_batch(probes &[]Probe, target &SingleFileTarget) bool {
	if probes[0].target.top.dir != target.top.dir {
		return false
	}
	for i in 0 .. probes.len {
		if probes[i].target.module == target.module {
			return false
		}
	}
	return true
}

fn warm_classpath(root &string, path &string, digest &string) ?string {
	if *digest == '' || *path == '' {
		return none
	}
	cached := read_classpath(root, path) or { return none }
	if cached.digest != *digest {
		return none
	}
	return cached.classpath.clone()
}

fn read_classpath(root &string, path &string) ?CachedClasspath {
	content := os.read_file(*path) or { return none }
	cached := json2.decode[CachedClasspath](content) or { return none }
	if cached.version != classpath_cache_version || !classpath_entries_exist(root, &cached.classpath) {
		return none
	}
	return cached
}

fn save_probe(probe &Probe, classpath &string) {
	if probe.cache_path != '' {
		cached := CachedClasspath{
			version:   classpath_cache_version
			digest:    probe.fingerprint.clone()
			classpath: classpath.clone()
		}
		cache_classpath(&probe.cache_path, &cached) or {}
	}
}

fn classpath_cache_path(root &string, cache &string, module_path &string, test bool) ?string {
	relative := relative_under(root, module_path) or { return none }
	if '..' in relative.split('/') {
		return none
	}
	return os.join_path(*cache, 'java-launch', 'classpaths', if relative == '' {
		'_root'
	} else {
		relative.clone()
	},
		if test { 'test.json' } else { 'runtime.json' })
}

fn cache_classpath(path &string, cached &CachedClasspath) ! {
	payload := json2.encode(*cached)
	write_atomic(path, &payload)!
}

fn write_atomic(path &string, payload &string) ! {
	os.mkdir_all(os.dir(*path))!
	temp := '${*path}.${rand.uuid_v4()}.tmp'
	defer { os.rm(temp) or {} }
	os.write_file(temp, *payload)!
	replace_path(&temp, path)!
}

fn classpath_entries_exist(root &string, classpath &string) bool {
	canonical := os.real_path(*root)
	for entry in classpath.split(classpath_separator()) {
		if os.exists(entry) {
			continue
		}
		normalized := path_text(&entry)
		output := normalized.ends_with('/target/classes') || normalized.ends_with('/target/test-classes')
		if !output || (relative_under(root, &entry) == none && relative_under(&canonical, &entry) == none) {
			return false
		}
	}
	return true
}
