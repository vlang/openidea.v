module maven

import os

fn join_path(root &string, path &string) string {
	if os.is_abs_path(path.clone()) { return path.clone() }
	return os.join_path(root.clone(), path.clone())
}

fn canonical(path &string) string {
	if os.exists(path.clone()) { return os.real_path(path.clone()) }
	return path.clone()
}

fn has_prefix(path &string, root &string) bool {
	p := path.replace('\\', '/').trim_right('/')
	r := root.replace('\\', '/').trim_right('/')
	return p == r || p.starts_with(r + '/')
}

struct SearchDir {
	dir   string
	depth int
}

// Native adapter for ide_core::project_roots::discover: bounded, deterministic,
// no directory symlinks; src is inspected only when it has its own POM.
fn top_level_poms(root &string) []string {
	mut pending := [SearchDir{root.clone(), 0}]
	mut out := []string{}
	for pending.len > 0 {
		item := pending.pop()
		pom := os.join_path(item.dir.clone(), 'pom.xml')
		if os.is_file(pom) {
			out << pom.clone()
			continue
		}
		source := os.join_path(item.dir.clone(), 'src')
		source_pom := os.join_path(source, 'pom.xml')
		if os.is_dir(source) && !os.is_link(source) && os.is_file(source_pom) {
			out << source_pom.clone()
		}
		if item.depth >= 3 { continue }
		mut names := os.ls(item.dir.clone()) or { continue }
		names.sort()
		for i := names.len - 1; i >= 0; i-- {
			name := names[i].clone()
			if name.starts_with('.') || name in ['src', 'node_modules', 'target', 'build', 'dist',
				'vendor', 'out', 'bin', 'obj', 'venv'] {
				continue
			}
			dir := os.join_path(item.dir.clone(), name)
			if os.is_dir(dir) && !os.is_link(dir) {
				pending << SearchDir{dir.clone(), item.depth + 1}
			}
		}
	}
	out.sort()
	return out
}

pub fn is_maven_project(root &string) bool { return top_level_poms(root).len > 0 }

fn wrapper(root &string, dir &string) string {
	name := $if windows { 'mvnw.cmd' } $else { 'mvnw' }
	base := canonical(root)
	start := canonical(dir)
	external := !has_prefix(&start, &base)
	mut current := start.clone()
	for {
		candidate := os.join_path(current.clone(), name)
		if os.is_file(candidate) { return candidate.clone() }
		if !external && current == base { break }
		parent := os.dir(current.clone())
		if parent == current || parent == '' { break }
		if external && (has_prefix(&parent, &base) || has_prefix(&base, &parent)) { break }
		current = parent
	}
	return $if windows { 'mvn.cmd' } $else { 'mvn' }
}

pub fn load(root &string) MavenModel { return load_with_repo(root, default_local_repo()) }

pub fn load_linked(root &string, settings &MavenSettings) MavenModel {
	profiles := settings.profiles()
	return load_with_linked(root, default_local_repo(), &profiles, &settings.linked_projects)
}

pub fn load_with_repo(root &string, local_repo ?string) MavenModel {
	return load_with(root, local_repo, &[]string{})
}

pub fn load_with(root &string, local_repo ?string, profiles &[]string) MavenModel {
	return load_with_linked(root, local_repo, profiles, &[]string{})
}

fn linked_poms(root &string, linked &[]string) []string {
	base := canonical(root)
	mut out := []string{}
	for entry in linked {
		raw := entry.trim_space()
		path := join_path(&base, &raw)
		if !os.exists(path) { continue }
		actual := os.real_path(path)
		if is_pom_file(&actual) && actual !in out { out << actual.clone() }
	}
	return out
}

fn is_pom_file(path &string) bool {
	if !os.is_file(path.clone()) { return false }
	name := os.file_name(path.clone())
	return $if windows { name.to_lower() == 'pom.xml' } $else { name == 'pom.xml' }
}

fn project_rel(root &string, path &string) string {
	if *path == *root { return '' }
	if has_prefix(path, root) {
		return path[root.trim_right('/\\').len + 1..].replace('\\', '/')
	}
	return path.replace('\\', '/')
}

fn linked_identities(root &string, linked &[]string) map[string]string {
	mut out := map[string]string{}
	for entry in linked {
		value := entry.trim_space()
		if value == '' { continue }
		path := join_path(root, &value)
		if !os.exists(path) { continue }
		actual := os.real_path(path)
		if is_pom_file(&actual) && actual !in out { out[actual.clone()] = value.replace('\\', '/') }
	}
	return out
}

pub fn normalize_linked_poms(root &string, poms &[]string) []string {
	mut out := []string{}
	if !os.exists(root.clone()) {
		for p in poms {
			value := normalized_pom(p)
			if value != '' && pom_name_ok(&value) && value !in out { out << value.clone() }
		}
		return out
	}
	base := os.real_path(root.clone())
	for p in poms {
		value := p.trim_space()
		if value == '' { continue }
		path := join_path(&base, &value)
		mut key := ''
		if os.exists(path) {
			actual := os.real_path(path)
			if !is_pom_file(&actual) { continue }
			key = project_rel(&base, &actual)
		} else {
			key = normalized_pom(&value)
			if !pom_name_ok(&key) { continue }
		}
		if key != '' && key !in out { out << key.clone() }
	}
	return out
}

fn pom_name_ok(path &string) bool {
	name := path.all_after_last('/')
	return $if windows { name.to_lower() == 'pom.xml' } $else { name == 'pom.xml' }
}

pub fn external_pom_dirs(root &string, linked &[]string) []string {
	base := canonical(root)
	mut out := []string{}
	for p in linked_poms(root, linked) {
		dir := os.dir(p)
		if !has_prefix(&dir, &base) && dir !in out { out << dir.clone() }
	}
	return out
}

fn file_stamp(path &string) FileStamp {
	if !os.exists(path.clone()) { return FileStamp{} }
	return FileStamp{ exists: true, modified: modified_ns(path), size: os.file_size(path.clone()) }
}

pub fn reactor_external_dirs(root &string, profiles &[]string, unlinked &[]string) []string {
	scan := reactor(root, profiles, unlinked)
	return scan.dirs.clone()
}

pub fn reactor_member_dirs(root &string, profiles &[]string) []string {
	scan := reactor(root, profiles, &[]string{})
	return scan.members.clone()
}

fn reactor(root &string, profiles &[]string, unlinked &[]string) ReactorScan {
	mut cache := Cache{}
	return cache.reactor(root, profiles, unlinked)
}

fn (mut cache Cache) reactor(root &string, profiles &[]string, unlinked &[]string) ReactorScan {
	mut found := -1
	for i, memo in cache.memo {
		if memo.root != *root || memo.profiles != *profiles || memo.unlinked != *unlinked {
			continue
		}
		found = i
		mut fresh := true
		for stamp in memo.scan.stamps {
			if file_stamp(&stamp.path) != stamp.stamp {
				fresh = false
				break
			}
		}
		if fresh { return memo.scan.clone() }
		break
	}
	scan := scan_reactor(root, profiles, unlinked)
	memo := ReactorMemo{root.clone(), profiles.clone(), unlinked.clone(), scan.clone()}
	if found < 0 { cache.memo << memo } else { cache.memo[found] = memo }
	return scan
}

pub fn (mut cache Cache) reactor_external_dirs(root &string, profiles &[]string, unlinked &[]string) []string {
	scan := cache.reactor(root, profiles, unlinked)
	return scan.dirs.clone()
}

pub fn (mut cache Cache) reactor_member_dirs(root &string, profiles &[]string) []string {
	scan := cache.reactor(root, profiles, &[]string{})
	return scan.members.clone()
}

fn module_path(dir &string, name &string) string {
	joined := join_path(dir, name)
	mut path := normalized_pom(&joined)
	if os.is_dir(path) || os.file_ext(path) != '.xml' { path = os.join_path(path, 'pom.xml') }
	return path
}

fn scan_reactor(root &string, profiles &[]string, unlinked &[]string) ReactorScan {
	base := canonical(root)
	chosen := new_resolver(none, profiles)
	mut excluded := map[string]bool{}
	for p in unlinked { excluded[normalized_pom(p)] = true }
	first := os.join_path(root.clone(), 'pom.xml')
	mut scan := ReactorScan{ stamps: [StampedFile{first.clone(), file_stamp(&first)}] }
	mut pending := [first.clone()]
	mut seen := map[string]bool{}
	for pending.len > 0 {
		if seen.len >= max_projects { break }
		path := pending.pop()
		canon := canonical(&path)
		if canon in seen || project_rel(&base, &canon) in excluded { continue }
		seen[canon.clone()] = true
		text := read_xml(&path) or { continue }
		pom := parse_pom(&text) or { continue }
		dir := os.dir(path.clone())
		dir_canon := canonical(&dir)
		scan.members << dir_canon.clone()
		if !has_prefix(&dir_canon, &base) {
			if has_prefix(&base, &dir_canon) { continue }
			scan.dirs << dir_canon.clone()
		}
		active := chosen.active(&pom.profiles)
		mut props := map[string]string{}
		for p in pom.properties { props[p.key.clone()] = p.value.clone() }
		mut modules := pom.modules.clone()
		for p in active {
			for property in p.properties { props[property.key.clone()] = property.value.clone() }
			modules << p.modules.clone()
		}
		for name in modules {
			value := interpolate(&name, &props)
			if value.contains('$' + '{') { continue }
			mp := module_path(&dir, &value)
			scan.stamps << StampedFile{mp.clone(), file_stamp(&mp)}
			if os.is_file(mp) { pending << mp.clone() }
		}
	}
	return scan
}

pub fn has_projects(root &string, settings &MavenSettings) bool {
	return is_maven_project(root) || linked_poms(root, &settings.linked_projects).len > 0
}

pub fn load_with_linked(root &string, local_repo ?string, profiles &[]string, linked &[]string) MavenModel {
	return load_with_linked_jdk(root, local_repo, profiles, none, linked)
}

struct PendingPom implements IClone {
	path   string
	origin int = -1
	inside bool
}

pub fn load_with_linked_jdk(root &string, local_repo ?string, profiles &[]string, jdk_version ?u32, linked &[]string) MavenModel {
	mut resolver := new_resolver_with_jdk(local_repo, profiles, jdk_version)
	mut cache := Cache{}
	mut model := MavenModel{}
	mut seen := map[string]int{}
	base := canonical(root)
	linked_ids := linked_identities(&base, linked)
	mut tops := top_level_poms(root)
	for path in linked_poms(root, linked) { if path !in tops { tops << path.clone() } }
	mut pending := []PendingPom{}
	for i := tops.len - 1; i >= 0; i-- { pending << PendingPom{ path: tops[i].clone() } }
	for pending.len > 0 {
		item := pending[pending.len - 1].clone()
		pending.delete_last()
		if model.projects.len >= max_projects { break }
		path := item.path.clone()
		canon := canonical(&path)
		if canon in seen {
			known := seen[canon]
			if known >= 0 && item.origin >= 0 && item.inside && known != item.origin {
				model.projects[known].aggregated = true
			}
			continue
		}
		seen[canon.clone()] = -1
		pom := resolver.pom(&path) or { continue }
		dir := os.dir(path.clone())
		dir_canon := canonical(&dir)
		ctx := resolver.context(&path, 0)
		props := resolver.properties_for(&pom, &ctx, &dir)
		mut names := pom.modules.clone()
		for p in resolver.active(&pom.profiles) { names << p.modules.clone() }
		mut modules := []string{}
		for name in names {
			value := interpolate(&name, &props)
			mp := module_path(&dir, &value)
			if os.is_file(mp) && mp !in modules { modules << mp.clone() }
		}
		raw_packaging := opt_text(pom.copy_packaging(), 'jar')
		packaging := interpolate(&raw_packaging, &props)
		mut dependencies := []MavenDependency{}
		for d in ctx.deps {
			mut managed := RawDep{}
			for m in ctx.managed {
				if m.key() == d.key() {
					managed = m.clone()
					break
				}
			}
			version := first_opt(d.copy_version(), managed.copy_version())
			scope := first_opt(d.copy_scope(), managed.copy_scope())
			dependencies << MavenDependency{
				group_id:    interpolate(&d.group_id, &props)
				artifact_id: interpolate(&d.artifact_id, &props)
				version:     interpolated_opt(if opt := version {
					?string(opt.clone())
				} else {
					?string(none)
				}, &props)
				kind:        opt_text(d.copy_kind(), 'jar')
				classifier:  d.copy_classifier()
				scope:       opt_text(if opt := scope {
					?string(opt.clone())
				} else {
					?string(none)
				}, 'compile')
				optional:    d.optional
			}
		}
		mut raw_plugins := ctx.plugins.clone()
		for artifact in lifecycle_plugins(&packaging) {
			mut exists := false
			for p in raw_plugins {
				if p.artifact_id == artifact {
					exists = true
					break
				}
			}
			if !exists {
				raw_plugins << RawPlugin{ group_id: 'org.apache.maven.plugins', artifact_id: artifact.clone() }
			}
		}
		mut plugins := []MavenPlugin{}
		for p in raw_plugins {
			mut version := p.copy_version()
			if version == none {
				for m in ctx.managed_plugins {
					if m.key() == p.key() {
						version = m.copy_version()
						break
					}
				}
			}
			version = usable_plugin_version(version, &props)
			g := interpolate(&p.group_id, &props)
			a := interpolate(&p.artifact_id, &props)
			plugins << cache.plugin(&g, &a, version, &p.goals, resolver.copy_local_repo())
		}
		mut jv := ?u32(none)
		mut compiler := ?string(none)
		for key in ['maven.compiler.release', 'java.version', 'maven.compiler.source',
			'maven.compiler.target'] {
			if key in props {
				raw_value := props[key].clone()
				compiler = interpolate(&raw_value, &props)
				break
			}
		}
		if compiler == none { compiler = interpolated_opt(ctx.copy_compiler_release(), &props) }
		if value := compiler { jv = java_version(&value) }
		for p in ctx.profiles {
			mut exists := false
			for have in model.profiles {
				if have.id == p.id {
					exists = true
					break
				}
			}
			if !exists {
				model.profiles << MavenProfile{ id: p.id.clone(), active_by_default: p.active }
			}
		}
		artifact := interpolate(&pom.artifact_id, &props)
		mut module_ids := []string{}
		for m in modules {
			actual := canonical(&m)
			module_ids << if actual in linked_ids {
				linked_ids[actual].clone()
			} else {
				project_rel(&base, &actual)
			}
		}
		mut display_name := artifact.clone()
		if name := pom.name {
			value := interpolate(&name, &props)
			if value != '' { display_name = value.clone() }
		}
		mut parent := ?string(none)
		if p := pom.parent {
			parent = p.group_id + ':' + p.artifact_id + ':' + interpolate(&p.version, &props)
		}
		mut project_profiles := []string{}
		for p in ctx.profiles { project_profiles << p.id.clone() }
		raw_group := props['project.groupId'].clone()
		raw_version := props['project.version'].clone()
		model.projects << MavenProject{
			pom:          if canon in linked_ids {
				linked_ids[canon].clone()
			} else {
				project_rel(&base, &canon)
			}
			dir:          project_rel(&base, &dir_canon)
			group_id:     interpolate(&raw_group, &props)
			version:      interpolate(&raw_version, &props)
			display_name: display_name
			artifact_id:  artifact
			packaging:    packaging
			parent:       parent
			modules:      module_ids
			aggregated:   item.origin >= 0
			plugins:      plugins
			dependencies: dependencies
			profiles:     project_profiles
			java_version: jv
			command:      wrapper(&base, &dir_canon)
		}
		index := model.projects.len - 1
		seen[canon.clone()] = index
		origin := if item.origin >= 0 { item.origin } else { index }
		inside := has_prefix(&dir_canon, &base)
		for i := modules.len - 1; i >= 0; i-- {
			pending << PendingPom{modules[i].clone(), origin, inside}
		}
	}
	return model.clone()
}

pub fn unlinked_load(root &string, settings &MavenSettings) UnlinkedProjects {
	if settings.unlinked_projects.len == 0 { return UnlinkedProjects{} }
	model := load_linked(root, settings)
	return unlinked_from_model(&model, settings)
}

pub fn unlinked_from_model(model &MavenModel, settings &MavenSettings) UnlinkedProjects {
	mut result := UnlinkedProjects{}
	mut pending := settings.unlinked_projects.clone()
	for pending.len > 0 {
		raw := pending.pop()
		pom := normalized_pom(&raw)
		if pom in result.excluded { continue }
		result.excluded << pom.clone()
		for project in model.projects {
			if normalized_pom(&project.pom) == pom {
				pending << project.modules.clone()
				break
			}
		}
	}
	result.excluded.sort()
	return result
}

pub fn (u &UnlinkedProjects) contains(pom &string) bool { return normalized_pom(pom) in u.excluded }

pub fn (u &UnlinkedProjects) poms() []string { return u.excluded.clone() }

fn (u &UnlinkedProjects) reaches_unlinked(pom &string, model &MavenModel) bool {
	mut pending := [normalized_pom(pom)]
	mut seen := map[string]bool{}
	for pending.len > 0 {
		p := pending.pop()
		if p in seen { continue }
		seen[p.clone()] = true
		for project in model.projects {
			if normalized_pom(&project.pom) != p { continue }
			for module_pom in project.modules {
				if u.contains(&module_pom) { return true }
				pending << normalized_pom(&module_pom)
			}
			break
		}
	}
	return false
}

pub fn (u &UnlinkedProjects) import_poms(model &MavenModel) ?[]string {
	mut needs_individual := false
	for p in model.projects {
		if u.contains(&p.pom) { continue }
		for m in p.modules {
			if u.contains(&m) {
				needs_individual = true
				break
			}
		}
	}
	if !needs_individual { return none }
	mut out := []string{}
	for p in model.projects {
		if !u.contains(&p.pom) && !u.reaches_unlinked(&p.pom, model) {
			out << normalized_pom(&p.pom)
		}
	}
	return out
}

pub fn (u &UnlinkedProjects) filter(mut model MavenModel) {
	mut projects := []MavenProject{}
	for p in model.projects {
		if u.contains(&p.pom) { continue }
		mut project := p.clone()
		mut modules := []string{}
		for m in p.modules { if !u.contains(&m) { modules << m.clone() } }
		project.modules = modules
		projects << project
	}
	model.projects = projects
	mut profiles := []MavenProfile{}
	for p in model.profiles {
		for project in model.projects {
			if p.id in project.profiles {
				profiles << p.clone()
				break
			}
		}
	}
	model.profiles = profiles
}

fn normalized_pom(pom &string) string {
	path := pom.replace('\\', '/')
	unc := path.starts_with('//')
	absolute := path.starts_with('/')
	mut parts := []string{}
	for part in path.split('/') {
		if part == '' || part == '.' { continue }
		if part == '..' && parts.len > 0 && parts.last() != '..' && !parts.last().ends_with(':') {
			parts.pop()
		} else {
			parts << part.clone()
		}
	}
	joined := parts.join('/')
	return if unc {
		'//' + joined
	} else if absolute {
		'/' + joined
	} else {
		joined.clone()
	}
}

pub fn build_files(root &string, model &MavenModel) []string {
	mut out := []string{}
	for p in model.projects { out << join_path(root, &p.pom) }
	return out
}
