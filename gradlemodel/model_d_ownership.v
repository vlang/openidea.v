module gradlemodel

import buildroots
import encoding.utf8
import encoding.utf8.validate
import os
import strings
import x.json2

const model_line = '@openidea-model\t'

fn task(group &string, name &string) GradleTask {
	return GradleTask{ name: name.clone(), group: group.clone() }
}

pub fn default_tasks(is_root bool, script &string) []GradleTask {
	mut default_gradle_tasks := []GradleTask{}
	if is_root {
		default_gradle_tasks << GradleTask{ name: 'init', group: 'build setup' }
		default_gradle_tasks << GradleTask{ name: 'wrapper', group: 'build setup' }
	}
	help_group := 'help'
	for name in ['buildEnvironment', 'dependencies', 'dependencyInsight', 'help', 'javaToolchains',
		'projects', 'properties', 'tasks'] {
		default_gradle_tasks << task(&help_group, &name)
	}
	if has_jvm_plugin(script) {
		build_group := 'build'
		for name in ['assemble', 'build', 'buildDependents', 'buildNeeded', 'classes', 'clean',
			'jar', 'testClasses'] {
			default_gradle_tasks << task(&build_group, &name)
		}
		default_gradle_tasks << GradleTask{ name: 'check', group: 'verification' }
		default_gradle_tasks << GradleTask{ name: 'test', group: 'verification' }
		default_gradle_tasks << GradleTask{ name: 'javadoc', group: 'documentation' }
	}
	if script.contains('application') {
		default_gradle_tasks << GradleTask{ name: 'run', group: 'application' }
	}
	if script.contains('org.springframework.boot') {
		default_gradle_tasks << GradleTask{ name: 'bootRun', group: 'application' }
		default_gradle_tasks << GradleTask{ name: 'bootJar', group: 'build' }
	}
	return default_gradle_tasks.clone()
}

fn has_jvm_plugin(script &string) bool {
	for plugin in ['java', 'application', 'kotlin(', 'org.jetbrains.kotlin', 'groovy', 'scala',
		'org.springframework.boot', 'war'] {
		if script.contains(plugin) {
			return true
		}
	}
	return false
}

fn wrapper(dir &string) string {
	name := $if windows { 'gradlew.bat' } $else { 'gradlew' }
	script := join(dir, &name)
	if os.is_file(script) {
		return script.clone()
	}
	return $if windows { 'gradle.bat' } $else { 'gradle' }
}

fn read_text(path &string) !string {
	text := os.read_file(*path)!
	if !validate.utf8_string(text) {
		return error('invalid UTF-8 in ${*path}')
	}
	return text
}

fn read_first(dir &string, names &[]string) ?Script {
	for name in names {
		file := join(dir, name)
		text := read_text(&file) or { continue }
		return Script{ path: file, text: text }
	}
	return none
}

fn project_at(root &string, path string, name string, dir &string) GradleProject {
	script := read_first(dir, &build_files_names) or { Script{} }
	return GradleProject{
		build_file: if script.path == '' { ?string(none) } else { ?string(rel(root, &script.path)) }
		dir:        rel(root, dir)
		tasks:      default_tasks(path == ':', &script.text)
		path:       path
		name:       name
	}
}

pub fn load(root &string) ?GradleModel {
	dir := build_dir(root) or { return none }
	relative := rel(root, &dir)
	return load_build(root, &relative)
}

pub fn load_build(root &string, dir &string) ?GradleModel {
	directory := join(root, dir)
	names := markers()
	if !buildroots.has_marker(&directory, &names) {
		return none
	}
	settings := if script := read_first(&directory, &settings_files) {
		parse_settings(&script.text)
	} else {
		Settings{}
	}
	name := settings.name or { os.base(directory.clone()) }
	mut projects := [project_at(root, ':', name.clone(), &directory)]
	for path in settings.includes {
		dir_name := settings.dirs[path] or { path.trim_left(':').replace(':', '/') }
		absolute := join(&directory, &dir_name)
		module_dir := normalize(&absolute)
		projects << project_at(root, path.clone(), path.all_after_last(':'), &module_dir)
	}
	release := configured_java_version(root, &projects)
	return GradleModel{
		dir:          rel(root, &directory)
		projects:     projects
		command:      wrapper(&directory)
		java_version: release
	}
}

fn configured_java_version(root &string, projects &[]GradleProject) ?u32 {
	for project in projects {
		if build_file := project.build_file {
			path := join(root, &build_file)
			text := read_text(&path) or { continue }
			clean := strip_comments(&text)
			if version := script_java_version(&clean) {
				return version
			}
		}
	}
	return none
}

pub fn load_linked(root &string, linked ?[]string) []GradleModel {
	mut out := []GradleModel{}
	for dir in linked_dirs(root, linked) {
		if model := load_build(root, &dir) {
			out << model
		}
	}
	return out
}

pub fn parse_reported_projects(output &string) []ReportedProject {
	mut projects := []ReportedProject{}
	for line in output.split_into_lines() {
		if line.starts_with(model_line) {
			payload := line[model_line.len..]
			project := json2.decode[ReportedProject](payload) or { continue }
			projects << project
		}
	}
	return projects
}

pub fn reported_source_roots(reported &[]ReportedProject) []SourceRoot {
	mut roots := []SourceRoot{}
	mut seen := map[string]bool{}
	for project in reported {
		for set in project.source_sets {
			add_reported_roots(&project.dir, &set.src, if set.test {
				ReportedRoot.test
			} else {
				.source
			}, mut seen, mut roots)
			add_reported_roots(&project.dir, &set.res, if set.test {
				ReportedRoot.test_resources
			} else {
				.resources
			}, mut seen, mut roots)
		}
		if dir := project.build_dir {
			roots << SourceRoot{ dir: dir.clone(), kind: .excluded, project: project.dir.clone() }
			seen[dir.clone()] = true
		}
	}
	return roots
}

fn add_reported_roots(project &string, dirs &[]string, kind ReportedRoot, mut seen map[string]bool, mut roots []SourceRoot) {
	for dir in dirs {
		if *dir !in seen {
			seen[dir.clone()] = true
			roots << SourceRoot{ dir: dir.clone(), kind: kind, project: project.clone() }
		}
	}
}

pub fn merge_reported_projects(root &string, mut model GradleModel, reported &[]ReportedProject) {
	if reported.len == 0 {
		return
	}
	mut root_name := ''
	for project in model.projects {
		if project.path == ':' {
			root_name = project.name.clone()
			break
		}
	}
	mut projects := []GradleProject{cap: reported.len}
	mut highest := ?u32(none)
	for report in reported {
		name := if report.path == ':' { root_name.clone() } else { report.path.all_after_last(':') }
		mut project := project_at(root, report.path.clone(), name, &report.dir)
		if build := report.build {
			if build.ends_with(':buildSrc') {
				project.tasks = []GradleTask{}
			}
			project.build = build.clone()
		}
		if configurations := report.resolvable_configurations {
			project.resolvable_configurations = ?[]string(configurations.clone())
		}
		projects << project
		if version := report.java {
			if highest == none || version > (highest or { u32(0) }) {
				highest = version
			}
		}
	}
	projects.sort(a.path < b.path)
	model.projects = projects
	if highest != none {
		model.java_version = highest
	}
}

pub fn script_fingerprint(text &string) string {
	script := strip_comments(text)
	mut result := strings.new_builder(script.len)
	mut pending_space := false
	for ch in script.runes() {
		if utf8.is_space(ch) {
			pending_space = result.len != 0
		} else {
			if pending_space {
				result.write_u8(` `)
				pending_space = false
			}
			result.write_rune(ch)
		}
	}
	return result.str()
}

pub fn parse_tasks(output &string) []ProjectTask {
	lines := output.split_into_lines()
	mut result := []ProjectTask{}
	mut group := ''
	mut active := false
	mut at := 0
	for at < lines.len {
		line := lines[at].trim_right(' \t\r')
		if at + 1 < lines.len && line != '' && !line.starts_with('-') {
			underline := lines[at + 1].trim_right(' \t\r')
			if underline.len >= 3 && underline.trim('-') == '' {
				active = line.ends_with(' tasks')
				group = if active { line[..line.len - ' tasks'.len].to_lower() } else { '' }
				at += 2
				continue
			}
		}
		if line == '' {
			active = false
		} else if active {
			if entry := parse_task(&group, &line) {
				result << entry
			}
		}
		at++
	}
	return result
}

fn parse_task(group &string, line &string) ?ProjectTask {
	mut name := line.trim_space()
	mut description := ?string(none)
	if delimiter := line.index(' - ') {
		name = line[..delimiter].trim_space()
		description = line[delimiter + 3..].trim_space()
	}
	if name == '' || name.runes().any(utf8.is_space(it)) {
		return none
	}
	project := if colon := name.last_index(':') { ':' + name[..colon].trim_left(':') } else { ':' }
	leaf := if colon := name.last_index(':') { name[colon + 1..] } else { name.clone() }
	return ProjectTask{ project: project, task: GradleTask{ name: leaf, group: group.clone(), description: description } }
}

pub fn has_war_plugin(script &string) bool {
	without_comments := strip_comments(script)
	mut start := 0
	mut at := 0
	for ch in without_comments.runes() {
		if !word_char(ch) {
			if without_comments[start..at] == 'war' {
				return true
			}
			start = at + utf8_char_len(without_comments[at])
		}
		at += utf8_char_len(without_comments[at])
	}
	return without_comments[start..] == 'war'
}

// Read the project portion of a published sync cache. Earlier caches may omit it.
struct CachedReport {
	projects []ReportedProject
}

pub fn read_reported_cache(cache &string) []ReportedProject {
	path := os.join_path(*cache, 'gradle.json')
	payload := read_text(&path) or { return []ReportedProject{} }
	report := json2.decode[CachedReport](payload) or { return []ReportedProject{} }
	return report.projects.clone()
}
