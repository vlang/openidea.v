module maven

import os
import compress.szip
import strconv

pub fn default_local_repo() ?string {
	home := os.home_dir()
	if home == '' { return none }
	settings := os.join_path(home, '.m2', 'settings.xml')
	if repo := local_repository_of(&settings) { return repo.clone() }
	return os.join_path(home, '.m2', 'repository')
}

pub fn user_settings_file(root &string, settings &MavenSettings) ?string {
	configured := settings.user_settings.trim_space()
	home := os.home_dir()
	if configured == '' {
		if home == '' { return none }
		return os.join_path(home, '.m2', 'settings.xml')
	}
	mut path := configured.clone()
	if configured.starts_with('~/') {
		if home == '' { return none }
		path = os.join_path(home, configured[2..])
	}
	return join_path(root, &path)
}

pub fn settings_profiles(settings &string) []MavenProfile {
	text := read_xml(settings) or { return []MavenProfile{} }
	root := parse_xml(&text) or { return []MavenProfile{} }
	active := texts(&root, 'activeProfiles', 'activeProfile')
	mut out := []MavenProfile{}
	mut seen := map[string]bool{}
	for p in root.list('profiles', 'profile') {
		id := p.text_of('id') or { continue }
		if id in seen { continue }
		seen[id.clone()] = true
		mut by_default := false
		if a := p.at('activation/activeByDefault') { by_default = a.text.trim_space() == 'true' }
		out << MavenProfile{ id: id.clone(), active_by_default: by_default || id in active }
	}
	return out
}

pub fn local_repository_of(settings &string) ?string {
	text := read_xml(settings) or { return none }
	root := parse_xml(&text) or { return none }
	value := root.text_of('localRepository') or { return none }
	repo := value.trim_space()
	if repo == '' { return none }
	return repo.replace('$' + '{user.home}', os.home_dir())
}

pub fn local_repository_for(options &[]string) ?string {
	for arg in options {
		if arg.starts_with('-Dmaven.repo.local=') { return arg['-Dmaven.repo.local='.len..] }
	}
	mut i := 0
	for i < options.len {
		arg := options[i].clone()
		mut path := ''
		mut found := false
		if arg in ['-s', '--settings'] {
			i++
			if i < options.len {
				path = options[i].clone()
				found = true
			}
		} else if arg.starts_with('-s=') {
			path = arg[3..]
			found = true
		} else if arg.starts_with('--settings=') {
			path = arg[11..]
			found = true
		}
		if found {
			if repo := local_repository_of(&path) { return repo.clone() }
			return default_local_repo()
		}
		i++
	}
	return default_local_repo()
}

pub fn plugin_goal(goal &string, repo ?string) string {
	colon := goal.index(':') or { panic('expected prefix:goal') }
	prefix := goal[..colon]
	rest := goal[colon + 1..]
	artifact := match prefix {
		'help' { 'maven-help-plugin' }
		'dependency' { 'maven-dependency-plugin' }
		else { panic('not an IDE Maven goal: ' + prefix) }
	}
	mut version := if prefix == 'help' { '3.5.1' } else { '3.8.1' }
	if path := repo {
		if newest := newest_local_plugin(&path, &artifact, 3) { version = newest.clone() }
	}
	return 'org.apache.maven.plugins:' + artifact + ':' + version + ':' + rest
}

pub fn newest_local_plugin(repo &string, artifact &string, min_major u64) ?string {
	dir := os.join_path(repo.clone(), 'org', 'apache', 'maven', 'plugins', artifact.clone())
	entries := os.ls(dir) or { return none }
	mut best := ''
	mut best_numbers := []u64{}
	for version in entries {
		mut numbers := []u64{}
		mut valid := true
		for part in version.split('.') {
			n := strconv.parse_uint(part, 10, 64) or {
				valid = false
				break
			}
			numbers << n
		}
		if !valid || numbers.len == 0 || numbers[0] < min_major { continue }
		jar := os.join_path(dir, version.clone(), artifact.clone() + '-' + version + '.jar')
		if !os.is_file(jar) { continue }
		mut cmp := 0
		for i in 0 .. int_min(numbers.len, best_numbers.len) {
			if numbers[i] > best_numbers[i] {
				cmp = 1
				break
			}
			if numbers[i] < best_numbers[i] {
				cmp = -1
				break
			}
		}
		if cmp == 0 {
			if numbers.len > best_numbers.len {
				cmp = 1
			} else if numbers.len < best_numbers.len {
				cmp = -1
			}
		}
		if best == '' || cmp > 0 || (cmp == 0 && version > best) {
			best = version.clone()
			best_numbers = numbers.clone()
		}
	}
	if best == '' { return none }
	return best
}

pub fn goal_prefix(artifact_id &string) string {
	if artifact_id.starts_with('maven-') && artifact_id.ends_with('-plugin') {
		return artifact_id[6..artifact_id.len - 7]
	}
	if artifact_id.ends_with('-maven-plugin') { return artifact_id[..artifact_id.len - 13] }
	if artifact_id.ends_with('-plugin') { return artifact_id[..artifact_id.len - 7] }
	return artifact_id.clone()
}

fn descriptor_goals(repo &string, group &string, artifact &string, version &string) []string {
	mut cache := Cache{}
	return cache.descriptor_goals(repo, group, artifact, version)
}

fn (mut cache Cache) descriptor_goals(repo &string, group &string, artifact &string, version &string) []string {
	dir := os.join_path(repo.clone(), group.replace('.', os.path_separator), artifact.clone(), version.clone())
	jar := plugin_jar(&dir, artifact, version) or { return []string{} }
	if jar in cache.descriptor { return cache.descriptor[jar].clone() }
	// Failed reads are deliberately not cached: Maven may still be writing the jar.
	goals := read_descriptor(&jar) or { return []string{} }
	cache.descriptor[jar.clone()] = goals.clone()
	return goals
}

fn plugin_jar(dir &string, artifact &string, version &string) ?string {
	exact := os.join_path(dir.clone(), artifact.clone() + '-' + version.clone() + '.jar')
	if os.is_file(exact) { return exact.clone() }
	names := os.ls(dir.clone()) or { return none }
	prefix := artifact.clone() + '-'
	mut best := ''
	mut modified := i64(-1)
	for name in names {
		if !name.starts_with(prefix) || !name.ends_with('.jar')
			|| name.ends_with('-sources.jar') || name.ends_with('-javadoc.jar') {
			continue
		}
		path := os.join_path(dir.clone(), name.clone())
		if !os.is_file(path) { continue }
		t := modified_ns(&path)
		if best == '' || t > modified {
			best = path.clone()
			modified = t
		}
	}
	if best == '' { return none }
	return best
}

fn read_descriptor(jar &string) ?[]string {
	mut archive := szip.open(jar.clone(), .no_compression, .read_only) or { return none }
	defer { archive.close() }
	archive.open_entry('META-INF/maven/plugin.xml') or { return none }
	defer { archive.close_entry() }
	bytes := archive.read_entry_bytes() or { return none }
	text := bytes.bytestr()
	root := parse_xml(&text) or { return none }
	mut goals := []string{}
	for mojo in root.list('mojos', 'mojo') {
		goal := mojo.text_of('goal') or { continue }
		g := goal.trim_space()
		if g != '' && g !in goals { goals << g.clone() }
	}
	goals.sort()
	return goals
}

pub fn plugin(group &string, artifact &string, version ?string, goals &[]string, repo ?string) MavenPlugin {
	mut cache := Cache{}
	return cache.plugin(group, artifact, version, goals, repo)
}

pub fn (mut cache Cache) plugin(group &string, artifact &string, version ?string, goals &[]string, repo ?string) MavenPlugin {
	mut all := known_goals(artifact)
	mut actual_repo := clone_opt(if opt := repo { ?string(opt.clone()) } else { ?string(none) })
	if actual_repo == none { actual_repo = default_local_repo() }
	if path := actual_repo {
		if v := version {
			if !v.contains('$' + '{') {
				for g in cache.descriptor_goals(&path, group, artifact, &v) {
					if g !in all { all << g.clone() }
				}
			}
		}
	}
	for g in goals { if g !in all { all << g.clone() } }
	all.sort()
	return MavenPlugin{
		group_id:    group.clone()
		artifact_id: artifact.clone()
		version:     clone_opt(if opt := version { ?string(opt.clone()) } else { ?string(none) })
		prefix:      goal_prefix(artifact)
		goals:       all
	}
}

fn usable_plugin_version(value ?string, props &map[string]string) ?string {
	raw := value or { return none }
	version := interpolate(&raw, props)
	if version.contains('$' + '{') { return none }
	return version
}
