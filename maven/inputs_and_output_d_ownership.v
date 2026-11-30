module maven

import os

pub fn launch_inputs(root &string, projects &[]MavenProject, local_repo ?string) ?[]string {
	return project_inputs(root, projects, local_repo, true)
}

pub fn model_inputs(root &string, projects &[]MavenProject, local_repo ?string) ?[]string {
	return project_inputs(root, projects, local_repo, false)
}

fn input_roots(el &Element, parent &string, dir &string, sources bool, mut out []string) ?bool {
	mut input := el.name in ['sourceDirectory', 'testSourceDirectory', 'sourceDir', 'testSourceDir']
		|| (*parent in ['sources', 'sourceDirs', 'testSources', 'testSourceDirs'] && el.name in [
			'source',
			'sourceDir',
			'testSourceDir',
		])
		|| (*parent in ['resource', 'testResource', 'source', 'testSource'] && el.name == 'directory')
		|| (*parent == 'filters' && el.name == 'filter')
	activation := *parent == 'file' && el.name in ['exists', 'missing']
	input = input && sources
	if input || activation {
		// Generated sources are build outputs, including custom build directories.
		if !(input && el.text.contains('$' + '{project.build.directory}')) {
			value := el.text.trim_space().replace('$' + '{project.basedir}', dir.clone()).replace('$' + '{basedir}', dir.clone())
			if value.contains('$' + '{') { return none }
			if value != '' {
				path := join_path(dir, &value)
				target := os.join_path(dir.clone(), 'target')
				if !(input && has_prefix(&path, &target)) { out << path.clone() }
			}
		}
	}
	for child in el.children {
		input_roots(&child, &el.name, dir, sources, mut out) or { return none }
	}
	return true
}

fn project_inputs(root &string, projects &[]MavenProject, local_repo ?string, sources bool) ?[]string {
	mut repo := clone_opt(if opt := local_repo { ?string(opt.clone()) } else { ?string(none) })
	if repo == none { repo = default_local_repo() }
	mut resolver := new_resolver(repo, &[]string{})
	mut out := []string{}
	for project in projects {
		dir := join_path(root, &project.dir)
		if sources { out << os.join_path(dir.clone(), 'src') }
		mut path := join_path(root, &project.pom)
		resolver.context(&path, 0)
		mut seen := map[string]bool{}
		for {
			if !os.exists(path) { return none }
			canon := os.real_path(path)
			if canon in seen { return none }
			seen[canon.clone()] = true
			if seen.len > max_parent_depth { return none }
			out << path.clone()
			text := read_xml(&path) or { return none }
			xml := parse_xml(&text) or { return none }
			empty := ''
			input_roots(&xml, &empty, &dir, sources, mut out) or { return none }
			raw := resolver.pom(&path) or { return none }
			parent := raw.parent or { break }
			parent_dir := os.dir(path)
			path = resolver.parent_path(&parent_dir, &parent) or { return none }
		}
	}
	for p, _ in resolver.poms { if p !in out { out << p.clone() } }
	out.sort()
	mut unique := []string{}
	for p in out { if unique.len == 0 || unique.last() != p { unique << p.clone() } }
	return unique
}

pub fn parse_effective_pom(text &string) []EffectiveProject {
	return parse_effective_pom_projects(text, none).clone()
}

pub fn parse_effective_pom_in(text &string, local_repo ?string) []EffectiveProject {
	return parse_effective_pom_projects(text, local_repo).clone()
}

// The pinned compiler can lose ownership inference for arrays populated inside
// loops. Each public entry point clones this parser result once, establishing
// an owned result even when parsing returns an empty array early.
fn parse_effective_pom_projects(text &string, local_repo ?string) []EffectiveProject {
	root := parse_xml(text) or { return []EffectiveProject{} }
	mut projects := []Element{}
	if root.name == 'projects' {
		for p in root.children { if p.name == 'project' { projects << p.clone() } }
	} else {
		projects << root.clone()
	}
	mut out := []EffectiveProject{}
	mut cache := Cache{}
	for p in projects {
		raw := read_raw(&p)
		mut group := opt_text(raw.copy_group_id(), '')
		if group == '' {
			if parent := raw.parent { group = parent.group_id.clone() }
		}
		mut plugins := []MavenPlugin{}
		for pl in raw.plugins {
			plugins << cache.plugin(&pl.group_id, &pl.artifact_id, pl.copy_version(), &pl.goals, clone_opt(if opt := local_repo {
				?string(opt.clone())
			} else {
				?string(none)
			}))
		}
		mut deps := []MavenDependency{}
		for d in raw.deps {
			deps << MavenDependency{
				group_id:    d.group_id.clone()
				artifact_id: d.artifact_id.clone()
				version:     d.copy_version()
				kind:        opt_text(d.copy_kind(), 'jar')
				classifier:  d.copy_classifier()
				scope:       opt_text(d.copy_scope(), 'compile')
				optional:    d.optional
			}
		}
		out << EffectiveProject{group + ':' + raw.artifact_id, plugins, deps}
	}
	return out
}

fn parse_coords(value &string) ?MavenDependency {
	mut s := value.trim_space()
	wrapped := s.starts_with('(') && s.ends_with(')')
	if wrapped { s = s[1..s.len - 1] }
	coords := s.all_before(' ')
	notes := if i := s.index(' ') { s[i + 1..] } else { '' }
	parts := coords.split(':')
	if parts.len !in [4, 5, 6] { return none }
	mut dep := MavenDependency{
		group_id:    parts[0].clone()
		artifact_id: parts[1].clone()
		kind:        parts[2].clone()
		scope:       'compile'
	}
	if parts.len == 6 {
		dep.classifier = parts[3].clone()
		dep.version = parts[4].clone()
		dep.scope = parts[5].clone()
	} else {
		dep.version = parts[3].clone()
		if parts.len == 5 { dep.scope = parts[4].clone() }
	}
	normalized := notes.replace('(', ';').replace(')', ';').replace(' - ', ';')
	for raw in normalized.split(';') {
		note := raw.trim_space().trim_left('- ').trim_space()
		if note == 'optional' {
			dep.optional = true
		} else if note.starts_with('omitted for conflict with ') {
			dep.omitted = .conflict
			dep.conflict_with = note['omitted for conflict with '.len..].trim_space()
		} else if note == 'omitted for duplicate' {
			dep.omitted = .duplicate
		} else if note == 'omitted for cycle' {
			dep.omitted = .cycle
		} else if note.starts_with('version managed from ') {
			dep.managed_from = note['version managed from '.len..].trim_space()
		}
	}
	if wrapped && dep.omitted == none { dep.omitted = .duplicate }
	return dep
}

fn insert_at(mut list []MavenDependency, depth int, dep MavenDependency) {
	if depth == 0 || list.len == 0 {
		list << dep
		return
	}
	last := list.len - 1
	mut node := list[last].clone()
	insert_at(mut node.children, depth - 1, dep)
	list[last] = node
}

pub fn parse_dependency_tree(output &string) []DependencyTree {
	mut out := []DependencyTree{}
	mut current := -1
	mut expect_root := false
	for raw in output.split_into_lines() {
		line := raw.trim_right(' \t\r\n')
		mut body := ''
		if line.starts_with('[INFO] ') {
			body = line[7..]
		} else if line.starts_with('[INFO]') {
			body = line[6..]
		} else {
			current = -1
			continue
		}
		if body.starts_with('--- ') && body.contains(':tree ') {
			expect_root = true
			current = -1
			continue
		}
		if expect_root {
			mut found := false
			if !body.contains(' ') {
				if root := parse_coords(&body) {
					out << DependencyTree{ key: root.group_id + ':' + root.artifact_id }
					current = out.len - 1
					expect_root = false
					found = true
				}
			}
			if !found && (body.starts_with('---') || body.starts_with('BUILD')) {
				expect_root = false
			}
			continue
		}
		if current < 0 { continue }
		marker := body.index('+- ') or { body.index('\\- ') or {
			current = -1
			continue
		} }
		mut valid := true
		for c in body[..marker].bytes() {
			if c != 32 && c != 124 {
				valid = false
				break
			}
		}
		if !valid {
			current = -1
			continue
		}
		value := body[marker + 3..]
		if dep := parse_coords(&value) {
			insert_at(mut out[current].dependencies, marker / 3, dep.clone())
		}
	}
	return out
}
