module gradlemodel

import encoding.utf8
import os

const max_scripts = 256
const max_depth = 32

struct PendingScript {
	path  string
	depth int
}

pub fn file_properties(build_dir &string) map[string]string {
	file := os.join_path(*build_dir, 'gradle.properties')
	text := read_text(&file) or { return map[string]string{} }
	mut entries := map[string]string{}
	for line in text.split_into_lines() {
		clean := line.trim_space()
		if clean.starts_with('#') || clean.starts_with('!') {
			continue
		}
		mut at := 0
		for ch in clean.runes() {
			if ch == `=` || ch == `:` || utf8.is_space(ch) {
				break
			}
			at += utf8_char_len(clean[at])
		}
		if at > 0 && at < clean.len {
			entries[clean[..at]] = clean[at..].trim_space().trim_left('=:').trim_space()
		}
	}
	return entries
}

pub fn scripts_of(root &string, project_dir &string, build_dir &string, build_file &string) []Script {
	joined := join(root, build_file)
	first := normalize(&joined)
	if !os.is_file(first) {
		return []
	}
	mut seen := {
		os.real_path(first): true
	}
	mut pending := [PendingScript{ path: first.clone() }]
	mut scripts := []Script{}
	for pending.len != 0 {
		entry := pending.pop()
		text := read_text(&entry.path) or { continue }
		if entry.depth < max_depth {
			targets := script_targets(&entry, &text, project_dir, build_dir, mut seen)
			for i := targets.len - 1; i >= 0; i-- {
				pending << PendingScript{ path: targets[i].clone(), depth: entry.depth + 1 }
			}
		}
		scripts << Script{ path: entry.path.clone(), text: text }
	}
	return scripts
}

fn script_targets(entry &PendingScript, text &string, project &string, build &string, mut seen map[string]bool) []string {
	mut targets := []string{}
	for spec in applied_scripts(text) {
		if seen.len == max_scripts {
			break
		}
		path := resolve_script(&spec, &entry.path, project, build) or { continue }
		identity := os.real_path(path)
		if identity !in seen {
			seen[identity] = true
			targets << path.clone()
		}
	}
	return targets
}

fn resolve_script(spec &string, script &string, project &string, build &string) ?string {
	trimmed := spec.trim_space()
	if trimmed.contains('://') {
		return none
	}
	properties := {
		'rootDir':                build.clone()
		'rootProject.projectDir': build.clone()
		'projectDir':             project.clone()
	}
	path := interpolate(&trimmed, &properties)
	if path.contains('$') {
		return none
	}
	if os.is_abs_path(path) {
		if os.is_file(path) {
			return normalize(&path)
		}
		return none
	}
	project_path := join(project, &path)
	relative := normalize(&project_path)
	if os.is_file(relative) {
		return relative.clone()
	}
	dir := os.parent_dir(*script)
	if dir == '' {
		return none
	}
	alongside := join(&dir, &path)
	sibling := normalize(&alongside)
	if os.is_file(sibling) {
		return sibling.clone()
	}
	return none
}

pub fn project_build_dir(root &string, model &GradleModel, project &GradleProject) string {
	if build := project.build {
		for candidate in model.projects {
			if candidate.path == build {
				return join(root, &candidate.dir)
			}
		}
	}
	return join(root, &model.dir)
}

pub fn build_files(root &string, model &GradleModel) []string {
	dir := join(root, &model.dir)
	mut files := map[string]bool{}
	add_existing(&dir, &settings_files, mut files)
	extras := ['gradle.properties', 'gradle/wrapper/gradle-wrapper.properties']
	add_existing(&dir, &extras, mut files)
	for project in model.projects {
		if script := project.build_file {
			files[join(root, &script)] = true
			build := project_build_dir(root, model, project)
			properties := ['gradle.properties']
			add_existing(&build, &properties, mut files)
			project_dir := join(root, &project.dir)
			scripts := scripts_of(root, &project_dir, &build, &script)
			for index in 1 .. scripts.len {
				files[scripts[index].path.clone()] = true
			}
		}
		if build := project.build {
			if build == project.path {
				nested := join(root, &project.dir)
				add_existing(&nested, &settings_files, mut files)
			}
		}
	}
	gradle := os.join_path(dir.clone(), 'gradle')
	for name in os.ls(gradle.clone()) or { []string{} } {
		if name.ends_with('.versions.toml') {
			path := os.join_path(gradle, name)
			if os.is_file(path) {
				files[path.clone()] = true
			}
		}
	}
	return files.keys().sorted()
}

fn add_existing(dir &string, names &[]string, mut files map[string]bool) {
	for name in names {
		path := join(dir, name)
		if os.is_file(path) {
			files[path.clone()] = true
		}
	}
}
