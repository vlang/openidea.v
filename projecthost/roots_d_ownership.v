module projecthost

import os
import maven
import net.urllib

fn normalized(path &string) string { return path.replace('\\', '/').trim('/') }

fn ipc_path(path &string) string { return path.replace('\\', '/') }

fn within(path &string, root &string) bool {
	p := path.replace('\\', '/').trim_right('/')
	r := root.replace('\\', '/').trim_right('/')
	return p == r || p.starts_with(r + '/')
}

fn relative_to(path &string, root &string) ?string {
	if !within(path, root) { return none }
	p := path.replace('\\', '/')
	r := root.replace('\\', '/').trim_right('/')
	return p[r.len..].trim_left('/')
}

fn resolve(root &string, path &string) string {
	if os.is_abs_path(path.clone()) { return path.clone() }
	return os.join_path(root.clone(), path.clone())
}

fn canonical(path &string) !string {
	if !os.exists(path.clone()) { return error('path does not exist: ${*path}') }
	return os.real_path(path.clone())
}

pub fn project_key(root &string) string {
	mut hash := u64(0xcbf29ce484222325)
	for byte in root.bytes() {
		hash ^= u64(byte)
		hash *= u64(0x100000001b3)
	}
	return '${hash:016x}'
}

pub fn history_retention(settings &Settings) Retention {
	return Retention{
		working_days: settings.local_history_days
		max_bytes:    u64(if settings.local_history_max_mb > 0 {
			settings.local_history_max_mb
		} else {
			u32(1)
		}) * 1024 * 1024
	}
}

pub fn agent_worktrees_dir(root &string, fallback fn () string) string {
	parent := os.dir(root.clone())
	name := os.file_name(root.clone())
	if parent != *root && name != '' && name != '/' {
		return os.join_path(parent, name + '.worktrees')
	}
	return fallback()
}

pub fn ts_config_changed(paths &[]string) bool {
	for index in 0 .. paths.len {
		path := paths[index].clone()
		name := os.file_name(path.clone())
		if 'node_modules' !in path.replace('\\', '/').split('/') && (name.starts_with('tsconfig') || name.starts_with('jsconfig')) && name.ends_with('.json') {
			return true
		}
	}
	return false
}

pub fn composer_changed(root &string, paths &[]string) bool {
	composer := os.join_path(root.clone(), 'composer.json')
	return composer in paths
}

pub fn vcs_path_changed(path &string, services &Services) bool {
	return os.file_name(path.clone()) != 'index' || !services.own_index_write(path)
}

pub fn (roots &ProjectRoots) excluded_globs() []string {
	mut result := []string{}
	for index in 0 .. roots.roots.len {
		folder := &roots.roots[index]
		if folder.kind != .excluded { continue }
		name := normalized(&folder.path)
		if name != '' { result << '/' + name }
	}
	return result.clone()
}

pub fn linked_roots(root &string, settings &Settings, detected &[]SourceFolder) ProjectRoots {
	unlinked := maven.unlinked_load(root, &settings.maven)
	mut roots := []SourceFolder{}
	for index in 0 .. detected.len {
		folder := detected[index].clone()
		if folder.detected_from.len > 0 && unlinked.contains(&folder.detected_from[0]) { continue }
		roots << folder.clone()
	}
	// Explicit Project Structure marks replace the detected classification at that path.
	for index in 0 .. settings.marked_roots.len {
		mark := &settings.marked_roots[index]
		mut retained := []SourceFolder{}
		for j in 0 .. roots.len {
			if normalized(&roots[j].path) != normalized(&mark.path) { retained << roots[j].clone() }
		}
		retained << mark.clone()
		roots = retained.clone()
	}
	for index in 0 .. settings.excluded.len {
		path := normalized(&settings.excluded[index])
		mut retained := []SourceFolder{}
		for j in 0 .. roots.len {
			if normalized(&roots[j].path) != path { retained << roots[j].clone() }
		}
		retained << SourceFolder{ path: path, kind: .excluded }
		roots = retained.clone()
	}
	return ProjectRoots{ roots: roots }
}

pub fn member_excludes(settings &Settings, root &string, config_dir &string, services &Services) MemberExcludes {
	workspace := services.workspace(root) or { return MemberExcludes{} }
	if !workspace.present { return MemberExcludes{} }
	shared := if workspace.container {
		linked_roots(root, settings, &[]SourceFolder{}).excluded_globs()
	} else {
		[]string{}
	}
	mut out := MemberExcludes{}
	for index in 0 .. workspace.projects.len {
		project := &workspace.projects[index]
		if *project == *root || !os.is_dir(project.clone()) { continue }
		own := services.settings(config_dir, project)
		detected := services.detect_roots(project)
		mut globs := shared.clone()
		globs << linked_roots(project, &own, &detected).excluded_globs()
		out[project.clone()] = globs
	}
	return out.clone()
}

pub fn root_globs(settings &Settings, members &MemberExcludes, dir &string) ?[]string {
	if *dir !in members { return none }
	mut globs := settings.file_excludes.clone()
	globs << members[*dir].clone()
	return globs.clone()
}

pub fn nested_member_globs(root &string, members &MemberExcludes) []string {
	mut out := []string{}
	mut keys := members.keys()
	keys.sort()
	for dir in keys {
		if rel := relative_to(&dir, root) {
			items := members[dir].clone()
			for item in items { out << '/${rel}${item}' }
		}
	}
	return out.clone()
}

pub fn exclude_globs(root &string, settings &Settings, detected &[]SourceFolder, members &MemberExcludes) []string {
	mut out := settings.file_excludes.clone()
	out << linked_roots(root, settings, detected).excluded_globs()
	out << nested_member_globs(root, members)
	return out.clone()
}

pub fn workspace_member_roots(root &string, services &Services) []string {
	workspace := services.workspace(root) or { return []string{} }
	if workspace.present && workspace.container { return workspace.projects.clone() }
	return []string{}
}

pub fn extra_content_roots(settings &Settings, root &string, build_cache &string, trusted bool, services &Services) []string {
	mut candidates := []string{}
	for path in settings.content_roots { candidates << path.trim_space() }
	for path in settings.dependencies { candidates << path.trim_space() }
	candidates << services.gradle_external(root, build_cache, &settings.gradle)
	candidates << maven_external_roots(root, build_cache, settings, trusted)
	mut out := []string{}
	for index in 0 .. candidates.len {
		path := candidates[index].clone()
		if os.is_abs_path(path.clone()) && os.is_dir(path.clone()) && !within(&path, root) && path !in out {
			out << path.clone()
		}
	}
	return out.clone()
}

pub fn content_roots(settings &Settings, root &string, build_cache &string, trusted bool, services &Services) []string {
	workspace := services.workspace(root) or { Workspace{} }
	if workspace.present && workspace.container { return workspace.projects.clone() }
	mut out := []string{}
	if workspace.present {
		for index in 0 .. workspace.projects.len {
			path := &workspace.projects[index]
			if !within(path, root) || services.walk_skips(root, path) { out << path.clone() }
		}
	}
	for path in extra_content_roots(settings, root, build_cache, trusted, services) {
		if path !in out { out << path.clone() }
	}
	return out.clone()
}

pub fn language_server_roots(root &string, roots []string, services &Services) []string {
	mut out := roots.clone()
	workspace := services.workspace(root) or { Workspace{} }
	if workspace.present && !workspace.container {
		for index in 0 .. workspace.projects.len {
			path := &workspace.projects[index]
			if *path != *root && within(path, root) && *path !in out { out << path.clone() }
		}
	}
	return out.clone()
}

pub fn index_roots(root &string, folders []string, settings &Settings, members &MemberExcludes, services &Services) IndexRoots {
	workspace := services.workspace(root) or { Workspace{} }
	mut filtered := []string{}
	mut exclusions := map[string][]string{}
	for index in 0 .. folders.len {
		folder := &folders[index]
		if *folder == *root { continue }
		filtered << folder.clone()
		if globs := root_globs(settings, members, folder) {
			exclusions[folder.clone()] = globs.clone()
		}
	}
	return IndexRoots{ include_root: !(workspace.present && workspace.container), folders: filtered, excludes: exclusions }
}

pub fn member_dependencies_for(dependencies &map[string][]string, own_key &string) ?[]string {
	if *own_key in dependencies { return dependencies[*own_key].clone() }
	mut keys := dependencies.keys()
	keys.sort()
	for key in keys {
		if ipc_path(&key) == *own_key { return dependencies[key].clone() }
	}
	return none
}

pub fn python_dependency_roots(settings &Settings, root &string, services &Services) []string {
	workspace := services.workspace(root) or { Workspace{} }
	key := ipc_path(root)
	configured := if workspace.present {
		member_dependencies_for(&settings.member_dependencies, &key) or { []string{} }
	} else {
		settings.dependencies.clone()
	}
	mut out := []string{}
	for item in configured {
		path := item.trim_space()
		if !os.is_abs_path(path.clone()) || !os.is_dir(path.clone()) { continue }
		out << path.clone()
		src := os.join_path(path.clone(), 'src')
		if os.is_dir(src.clone()) { out << src.clone() }
	}
	return out.clone()
}

pub fn with_gradle_roots(root &string, cache &string, settings &GradleSettings, detected &[]SourceFolder, services &Services) []SourceFolder {
	reported := services.gradle_roots(root, cache, settings)
	mut out := []SourceFolder{}
	mut seen := []string{}
	for index in 0 .. reported.len {
		item := &reported[index]
		if !os.is_dir(item.directory.clone()) { continue }
		rel := relative_to(&item.directory, root) or { item.directory.clone() }
		path := normalized(&rel)
		if path in seen { continue }
		seen << path.clone()
		project := canonical(&item.project) or { item.project.clone() }
		mut owner := 'Gradle'
		if sub := relative_to(&project, root) {
			if sub != '' { owner = normalized(&sub) + '/Gradle' }
		} else if !within(root, &project) && os.dir(project.clone()) != project {
			raw := project.replace('\\', '/').trim_right('/')
			drive := raw.len == 2 && raw[0].is_letter() && raw[1] == `:`
			if raw != '' && !drive { owner = raw + '/Gradle' }
		}
		out << SourceFolder{ path: path, kind: item.kind, detected_from: [owner] }
	}
	for index in 0 .. detected.len {
		folder := detected[index].clone()
		if folder.path !in seen { out << folder.clone() }
	}
	return out.clone()
}

pub fn unlinked_maven_poms(root &string, settings &Settings) []string {
	return maven.unlinked_load(root, &settings.maven).poms()
}

pub fn jdtls_maven_import(root &string, settings &Settings, services &Services) ImportSelection {
	if settings.maven.unlinked_projects.len == 0 && !settings.gradle.explicit_links {
		return ImportSelection{}
	}
	model := maven.load_linked(root, &settings.maven)
	unlinked := maven.unlinked_from_model(&model, &settings.maven)
	excluded := unlinked.poms()
	mut poms := []string{}
	mut explicit := false
	if imports := unlinked.import_poms(&model) {
		poms = imports.clone()
		explicit = true
	} else if settings.gradle.explicit_links {
		explicit = true
		for index in 0 .. model.projects.len {
			project := &model.projects[index]
			if !project.aggregated && !unlinked.contains(&project.pom) {
				poms << project.pom.clone()
			}
		}
	}
	mut build_files := []string{}
	if explicit {
		for pom in poms {
			absolute := resolve(root, &pom)
			build_files << path_uri(&absolute)
		}
		for project in services.gradle_projects(root, &settings.gradle) {
			dir := resolve(root, &project)
			for name in ['settings.gradle', 'settings.gradle.kts', 'build.gradle', 'build.gradle.kts'] {
				file := os.join_path(dir.clone(), name)
				if os.is_file(file.clone()) {
					build_files << path_uri(&file)
					break
				}
			}
		}
		if settings.gradle.explicit_links {
			for file in independent_eclipse_projects(root) { build_files << path_uri(&file) }
		}
	}
	return ImportSelection{ excluded: excluded, explicit_files: explicit, build_files: build_files }
}

fn path_uri(path &string) string {
	absolute := os.abs_path(path.clone()).replace('\\', '/')
	mut segments := []string{}
	for part in absolute.split('/') { segments << urllib.path_escape(part) }
	joined := segments.join('/')
	return if joined.starts_with('/') { 'file://' + joined } else { 'file:///' + joined }
}

fn managed_build(dir &string) bool {
	for name in ['pom.xml', 'settings.gradle', 'settings.gradle.kts', 'build.gradle', 'build.gradle.kts'] {
		if os.is_file(os.join_path(dir.clone(), name)) { return true }
	}
	return false
}

pub fn independent_eclipse_projects(root &string) []string {
	if managed_build(root) { return []string{} }
	mut pending := [root.clone()]
	mut result := []string{}
	for pending.len > 0 {
		dir := pending.pop()
		if managed_build(&dir) { continue }
		project := os.join_path(dir.clone(), '.project')
		if os.is_file(project.clone()) {
			result << project
			continue
		}
		entries := os.ls(dir.clone()) or { continue }
		for name in entries {
			if name.starts_with('.') || name in ['node_modules', 'target', 'build', 'dist', 'out',
				'bin', 'vendor'] {
				continue
			}
			child := os.join_path(dir.clone(), name.clone())
			if os.is_dir(child.clone()) && !os.is_link(child.clone()) { pending << child }
		}
	}
	result.sort()
	return result.clone()
}
