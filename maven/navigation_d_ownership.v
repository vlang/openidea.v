module maven

import os

pub type ModuleLoader = fn () []ModulePom

fn empty_modules() []ModulePom { return []ModulePom{} }

struct ModuleMemo {
	load ModuleLoader = empty_modules
mut:
	loaded bool
	values []ModulePom
}

fn (mut m ModuleMemo) get() []ModulePom {
	if !m.loaded {
		m.values = m.load()
		m.loaded = true
	}
	return m.values.clone()
}

struct ManagedSearch {
	options PomNavigationOptions
	key     DependencyKey
	kind    PomGotoKind
mut:
	visited map[string]bool
}

pub fn offset_at(text &string, pos Pos) int {
	mut line_seen := u32(0)
	mut at := 0
	if pos.line > 0 {
		for i, b in text.bytes() {
			if b == 10 {
				line_seen++
				if line_seen == pos.line {
					at = i + 1
					break
				}
			}
		}
		if line_seen < pos.line { return text.len }
	}
	line_end := if offset := text[at..].index('\n') { at + offset } else { text.len }
	mut col := u32(0)
	mut byte := at
	for r in text[at..line_end].runes() {
		width := if u32(r) > 0xffff { u32(2) } else { u32(1) }
		if col + width > pos.col { break }
		col += width
		byte += r.str().len
	}
	return byte
}

pub fn pos_at(text &string, at int) Pos {
	before := text[..int_min(text.len, at)]
	mut line := u32(0)
	mut col := u32(0)
	for r in before.runes() {
		if r == 10 {
			line++
			col = 0
		} else {
			col += if u32(r) > 0xffff { u32(2) } else { u32(1) }
		}
	}
	return Pos{ line: line, col: col }
}

fn property_ref_at(text &string, at int) ?PropertyRef {
	if at < 0 || at > text.len { return none }
	open := text[..at].last_index('$' + '{') or {
		if text[at..].starts_with('$' + '{') { at } else { return none }
	}
	end := text[open + 2..].index('}') or { return none }
	close := open + 2 + end
	if close < at { return none }
	return PropertyRef{text[open + 2..close].trim_space(), open, close + 1}
}

fn element_path(root &Element, at int) []Element {
	mut path := [root.clone()]
	for {
		last := path[path.len - 1].clone()
		mut found := false
		for child in last.children {
			if child.start <= at && at < child.end {
				path << child.clone()
				found = true
				break
			}
		}
		if !found { return path }
	}
	return path
}

struct Coordinates implements IClone {
	group    string
	artifact string
}

fn coordinates(e &Element, props &map[string]string) ?Coordinates {
	mut group := ''
	if e.name == 'plugin' && e.text_of('groupId') == none {
		group = 'org.apache.maven.plugins'
	} else {
		raw := e.text_of('groupId') or { return none }
		group = interpolate(&raw, props)
	}
	raw := e.text_of('artifactId') or { return none }
	return Coordinates{group, interpolate(&raw, props)}
}

pub fn goto_declaration(text &string, path &string, pos Pos, local_repo ?string) ?PomGoto {
	return goto_declaration_with(text, path, pos, PomNavigationOptions{ local_repo: local_repo }, empty_modules)
}

pub fn property_declaration(pom &string, name &string, local_repo ?string) ?PomGoto {
	text := read_xml(pom) or { return none }
	options := PomNavigationOptions{ local_repo: local_repo }
	return property_target(&text, pom, name, &options)
}

pub fn goto_declaration_in(text &string, path &string, pos Pos, local_repo ?string, modules ModuleLoader) ?PomGoto {
	return goto_declaration_with(text, path, pos, PomNavigationOptions{ local_repo: local_repo }, modules)
}

pub fn goto_declaration_with(text &string, path &string, pos Pos, options PomNavigationOptions, modules ModuleLoader) ?PomGoto {
	root := parse_xml(text) or { return none }
	if root.name != 'project' { return none }
	at := offset_at(text, pos)
	if property := property_ref_at(text, at) {
		if property.name != '' { return property_target(text, path, &property.name, &options) }
	}
	// The workspace model loader is evaluated at most once, and only when an
	// artifact or workspace BOM can answer the lookup.
	mut module_poms := ModuleMemo{ load: modules }
	elements := element_path(&root, at)
	if elements.len > 1 && elements[1].name == 'parent' {
		return parent_target(&elements[1], path, text, &options, mut module_poms)
	}
	mut candidate := ?Element(none)
	mut managed := false
	for e in elements {
		if e.name in ['dependencyManagement', 'pluginManagement'] { managed = true }
		if e.name in ['dependency', 'plugin'] { candidate = e.clone() }
	}
	e := candidate or { return none }
	if managed { return artifact_target(text, path, &e, &options, mut module_poms, false) }
	if found := artifact_target(text, path, &e, &options, mut module_poms, true) {
		return found.clone()
	}
	// Explicit versions never fall back to a different management version.
	if e.text_of('version') != none { return none }
	kind := if e.name == 'dependency' {
		PomGotoKind.managed_dependency
	} else {
		PomGotoKind.managed_plugin
	}
	found := managed_target(text, path, &e, kind, &options, mut module_poms) or { return none }
	return found.target.clone()
}

pub fn managed_declarations(text &string, path &string, local_repo ?string, modules ModuleLoader) []PomManagedDeclaration {
	return managed_declarations_with(text, path, PomNavigationOptions{ local_repo: local_repo }, modules)
}

pub fn managed_declarations_with(text &string, path &string, options PomNavigationOptions, modules ModuleLoader) []PomManagedDeclaration {
	root := parse_xml(text) or { return []PomManagedDeclaration{} }
	if root.name != 'project' { return []PomManagedDeclaration{} }
	mut module_poms := ModuleMemo{ load: modules }
	mut out := []PomManagedDeclaration{}
	mut seen := map[u32]bool{}
	active := active_profile_ids(text, &options)
	mut scopes := [root.clone()]
	for profile in root.list('profiles', 'profile') {
		id := profile.text_of('id') or { continue }
		if id in active { scopes << profile.clone() }
	}
	for scope in scopes {
		mut entries := scope.list('dependencies', 'dependency')
		entries << scope.list('build/plugins', 'plugin')
		for e in entries {
			if e.text_of('version') != none { continue }
			kind := if e.name == 'plugin' {
				PomGotoKind.managed_plugin
			} else {
				PomGotoKind.managed_dependency
			}
			found := managed_target(text, path, &e, kind, &options, mut module_poms) or { continue }
			line := pos_at(text, e.start).line
			if line in seen { continue }
			seen[line] = true
			out << PomManagedDeclaration{line, found.copy_version(), found.target.clone()}
		}
	}
	out.sort(a.line < b.line)
	return out
}

fn parent_target(parent &Element, path &string, text &string, options &PomNavigationOptions, mut modules ModuleMemo) ?PomGoto {
	group := parent.text_of('groupId') or { return none }
	artifact := parent.text_of('artifactId') or { return none }
	version := parent.text_of('version') or { '' }
	for m in modules.get() {
		if module_matches(&m, &group, &artifact, version.clone()) {
			if t := read_xml(&m.pom) { return pom_goto(m.pom.clone(), &t, artifact.clone()) }
			break
		}
	}
	chain := parent_chain(path, text, options.copy_local_repo())
	if chain.len > 1 { return pom_goto(chain[1].path.clone(), &chain[1].text, artifact.clone()) }
	r := new_resolver_with_jdk(options.copy_local_repo(), &options.profiles, options.jdk_version)
	pom := r.repo_pom(&group, &artifact, &version) or { return none }
	pom_text := read_xml(&pom) or { return none }
	return pom_goto(pom.clone(), &pom_text, artifact.clone())
}

fn artifact_target(text &string, path &string, e &Element, options &PomNavigationOptions, mut modules ModuleMemo, use_managed_version bool) ?PomGoto {
	mut resolver := new_resolver_with_jdk(options.copy_local_repo(), &options.profiles, options.jdk_version)
	chain := parent_chain(path, text, options.copy_local_repo())
	props := properties_at(mut resolver, &chain, 0)
	coords := coordinates(e, &props) or { return none }
	label := coords.group + ':' + coords.artifact
	explicit := e.text_of('version')
	mut version := interpolated_opt(if opt := explicit {
		?string(opt.clone())
	} else {
		?string(none)
	}, &props)
	if version == none && use_managed_version {
		kind := if e.name == 'plugin' {
			PomGotoKind.managed_plugin
		} else {
			PomGotoKind.managed_dependency
		}
		if m := managed_target(text, path, e, kind, options, mut modules) {
			version = m.copy_version()
		}
	}
	for m in modules.get() {
		if module_matches(&m, &coords.group, &coords.artifact, clone_opt(if opt := version {
			?string(opt.clone())
		} else {
			?string(none)
		})) {
			if t := read_xml(&m.pom) { return pom_goto(m.pom.clone(), &t, label.clone()) }
			break
		}
	}
	v := version or { return none }
	pom := resolver.repo_pom(&coords.group, &coords.artifact, &v) or { return none }
	pom_text := read_xml(&pom) or { return none }
	return pom_goto(pom.clone(), &pom_text, label.clone())
}

fn module_matches(m &ModulePom, group &string, artifact &string, version ?string) bool {
	if m.group_id != *group || m.artifact_id != *artifact { return false }
	if v := version { return v == '' || v.contains('$' + '{') || m.version == v }
	return true
}

fn pom_goto(path string, text &string, label string) PomGoto {
	mut range := Range{}
	if root := parse_xml(text) {
		if root.name == 'project' {
			if e := root.child('artifactId') { range = range_of(text, &e) }
		}
	}
	return PomGoto{path, range, .artifact_pom, label}
}

fn parent_chain(path &string, text &string, local_repo ?string) []ParentPom {
	mut resolver := new_resolver(local_repo, &[]string{})
	canon := canonical(path)
	mut chain := [ParentPom{canon.clone(), text.clone()}]
	mut dir := os.dir(canon)
	mut pom := parse_pom(text)
	for _ in 0 .. max_parent_depth {
		p := pom or { return chain }
		parent := p.parent or { return chain }
		pp := resolver.parent_path(&dir, &parent) or { return chain }
		actual := canonical(&pp)
		next := read_xml(&actual) or { return chain }
		pom = resolver.pom(&actual)
		dir = os.dir(actual.clone())
		chain << ParentPom{actual.clone(), next.clone()}
	}
	return chain
}

fn properties_at(mut resolver Resolver, chain &[]ParentPom, i int) map[string]string {
	if i < 0 || i >= chain.len { return map[string]string{} }
	entry := chain[i].clone()
	pom := parse_pom(&entry.text) or { return map[string]string{} }
	dir := os.dir(entry.path.clone())
	ctx := resolver.context(&entry.path, 0)
	return resolver.properties_for(&pom, &ctx, &dir)
}

fn property_target(text &string, path &string, raw_name &string, options &PomNavigationOptions) ?PomGoto {
	name := if raw_name.starts_with('pom.') { 'project.' + raw_name[4..] } else { raw_name.clone() }
	resolver := new_resolver_with_jdk(options.copy_local_repo(), &options.profiles, options.jdk_version)
	chain := parent_chain(path, text, options.copy_local_repo())
	if chain.len == 0 { return none }
	if name in ['project.parent.groupId', 'project.parent.artifactId', 'project.parent.version',
		'parent.groupId', 'parent.version'] {
		key := name.all_after_last('.')
		root := parse_xml(&chain[0].text) or { return none }
		if root.name != 'project' { return none }
		parent := root.child('parent') or { return none }
		e := parent.child(key) or { return none }
		return PomGoto{chain[0].path.clone(), range_of(&chain[0].text, &e), .property, name.clone()}
	}
	mut built_in := ''
	if name.starts_with('project.') {
		key := name[8..]
		if key in ['groupId', 'artifactId', 'version', 'packaging', 'name'] {
			built_in = key.clone()
		}
	} else if name in ['groupId', 'artifactId', 'version', 'packaging', 'name'] {
		if found := properties_target(&chain, &name, &resolver) { return found.clone() }
		built_in = name.clone()
	}
	if built_in != '' {
		for p in chain {
			root := parse_xml(&p.text) or { continue }
			if root.name != 'project' { continue }
			e := root.child(built_in.clone()) or { continue }
			if e.text.trim_space() == '' { continue }
			return PomGoto{p.path.clone(), range_of(&p.text, &e), .property, name.clone()}
		}
		return none
	}
	return properties_target(&chain, &name, &resolver)
}

fn properties_target(chain &[]ParentPom, name &string, resolver &Resolver) ?PomGoto {
	for p in chain {
		root := parse_xml(&p.text) or { continue }
		if root.name != 'project' { continue }
		mut candidate := ?Element(none)
		if properties := root.child('properties') { candidate = properties.child(name.clone()) }
		if candidate == none {
			pom := parse_pom(&p.text) or { continue }
			active := resolver.active(&pom.profiles)
			mut ids := []string{}
			for a in active { ids << a.id.clone() }
			for profile in root.list('profiles', 'profile') {
				id := profile.text_of('id') or { '' }
				if id !in ids { continue }
				properties := profile.child('properties') or { continue }
				if e := properties.child(name.clone()) {
					candidate = e.clone()
					break
				}
			}
		}
		if e := candidate {
			return PomGoto{p.path.clone(), range_of(&p.text, &e), .property, name.clone()}
		}
	}
	return none
}

fn managed_target(text &string, path &string, e &Element, kind PomGotoKind, options &PomNavigationOptions, mut modules ModuleMemo) ?ManagedDeclaration {
	mut resolver := new_resolver_with_jdk(options.copy_local_repo(), &options.profiles, options.jdk_version)
	chain := parent_chain(path, text, options.copy_local_repo())
	props := properties_at(mut resolver, &chain, 0)
	key := dependency_key(e, &props) or { return none }
	mut search := ManagedSearch{ options: options.clone(), key: key, kind: kind }
	return search.in_pom(path, text, 0, mut modules)
}

fn active_profile_ids(text &string, options &PomNavigationOptions) []string {
	pom := parse_pom(text) or { return []string{} }
	resolver := new_resolver_with_jdk(none, &options.profiles, options.jdk_version)
	mut out := []string{}
	for p in resolver.active(&pom.profiles) { out << p.id.clone() }
	return out
}

fn (mut search ManagedSearch) in_pom(path &string, text &string, depth int, mut modules ModuleMemo) ?ManagedDeclaration {
	if depth >= max_parent_depth { return none }
	canon := canonical(path)
	if canon in search.visited { return none }
	search.visited[canon.clone()] = true
	chain := parent_chain(path, text, search.options.copy_local_repo())
	mut resolver := new_resolver_with_jdk(search.options.copy_local_repo(), &search.options.profiles, search.options.jdk_version)
	for i, p in chain {
		root := parse_xml(&p.text) or { continue }
		if root.name != 'project' { continue }
		props := properties_at(mut resolver, &chain, i)
		section := match search.kind {
			.managed_dependency { 'dependencyManagement/dependencies' }
			.managed_plugin { 'build/pluginManagement/plugins' }
			else { return none }
		}
		item := if search.kind == .managed_plugin { 'plugin' } else { 'dependency' }
		base := root.list(section, item)
		active := active_profile_ids(&p.text, &search.options)
		mut profile_entries := []Element{}
		for profile in root.list('profiles', 'profile') {
			id := profile.text_of('id') or { continue }
			if id in active { profile_entries << profile.list(section, item) }
		}
		// Later active profiles override earlier profiles and the base model.
		mut entries := []Element{}
		for j := profile_entries.len - 1; j >= 0; j-- { entries << profile_entries[j].clone() }
		entries << base.clone()
		for entry in entries {
			if entry.text_of('scope') or { '' } == 'import' { continue }
			key := dependency_key(&entry, &props) or { continue }
			if key != search.key { continue }
			target := entry.child('artifactId') or { entry.clone() }
			raw_version := entry.text_of('version')
			resolved_version := interpolated_opt(raw_version, &props)
			return ManagedDeclaration{
				target:  PomGoto{p.path.clone(), range_of(&p.text, &target), search.kind, search.key.label()}
				version: resolved_version
			}
		}
		if search.kind != .managed_dependency { continue }
		for entry in entries {
			if entry.text_of('scope') or { '' } != 'import' { continue }
			coords := coordinates(&entry, &props) or { continue }
			raw_version := entry.text_of('version') or { continue }
			version := interpolate(&raw_version, &props)
			mut bom := ?string(none)
			for m in modules.get() {
				if module_matches(&m, &coords.group, &coords.artifact, version.clone()) {
					bom = m.pom.clone()
					break
				}
			}
			if bom == none { bom = resolver.repo_pom(&coords.group, &coords.artifact, &version) }
			bom_path := bom or { continue }
			bom_text := read_xml(&bom_path) or { continue }
			if found := search.in_pom(&bom_path, &bom_text, depth + 1, mut modules) {
				return found.clone()
			}
		}
	}
	return none
}

fn dependency_key(e &Element, props &map[string]string) ?DependencyKey {
	coords := coordinates(e, props) or { return none }
	if e.name == 'plugin' {
		return DependencyKey{coords.group.clone(), coords.artifact.clone(), 'plugin', ''}
	}
	kind := e.text_of('type') or { 'jar' }
	classifier := e.text_of('classifier') or { '' }
	return DependencyKey{coords.group.clone(), coords.artifact.clone(), interpolate(&kind, props), interpolate(&classifier, props)}
}

fn range_of(text &string, e &Element) Range {
	return Range{pos_at(text, e.start), pos_at(text, e.end)}
}
