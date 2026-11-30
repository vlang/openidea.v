module maven

import os
import strconv

fn read_dep(e &Element) ?RawDep {
	group := e.text_of('groupId') or { return none }
	artifact := e.text_of('artifactId') or { return none }
	return RawDep{
		group_id:    group
		artifact_id: artifact
		version:     e.text_of('version')
		kind:        e.text_of('type')
		classifier:  e.text_of('classifier')
		scope:       e.text_of('scope')
		optional:    e.text_of('optional') or { '' } == 'true'
	}
}

fn read_plugin(e &Element) ?RawPlugin {
	mut goals := []string{}
	for exec in e.list('executions', 'execution') {
		for g in exec.list('goals', 'goal') {
			value := g.text.trim_space()
			if value != '' && value !in goals { goals << value.clone() }
		}
	}
	artifact := e.text_of('artifactId') or { return none }
	return RawPlugin{
		group_id:    e.text_of('groupId') or { 'org.apache.maven.plugins' }
		artifact_id: artifact
		version:     e.text_of('version')
		goals:       goals
	}
}

fn read_properties(e &Element) []Property {
	mut out := []Property{}
	if props := e.child('properties') {
		for c in props.children { out << Property{c.name.clone(), c.text.trim_space()} }
	}
	return out
}

fn texts(e &Element, path string, item string) []string {
	mut out := []string{}
	for child in e.list(path, item) {
		t := child.text.trim_space()
		if t != '' { out << t.clone() }
	}
	return out
}

fn module_names(e &Element) []string {
	mut out := texts(e, 'modules', 'module')
	out << texts(e, 'subprojects', 'subproject')
	return out
}

fn read_build(e &Element, mut plugins []RawPlugin, mut managed []RawPlugin) {
	for p in e.list('build/plugins', 'plugin') { if v := read_plugin(&p) { plugins << v.clone() } }
	for p in e.list('build/pluginManagement/plugins', 'plugin') {
		if v := read_plugin(&p) { managed << v.clone() }
	}
}

fn compiler_level(project &Element, path string) ?string {
	for p in project.list(path, 'plugin') {
		if p.text_of('artifactId') or { '' } != 'maven-compiler-plugin' { continue }
		c := p.child('configuration') or { return none }
		if release := c.text_of('release') { return release.clone() }
		return c.text_of('source')
	}
	return none
}

fn read_deps(e &Element, path string) []RawDep {
	mut deps := []RawDep{}
	for d in e.list(path, 'dependency') { if value := read_dep(&d) { deps << value.clone() } }
	return deps
}

fn read_raw(project &Element) RawPom {
	mut pom := RawPom{
		group_id:    project.text_of('groupId')
		artifact_id: project.text_of('artifactId') or { '' }
		version:     project.text_of('version')
		packaging:   project.text_of('packaging')
		name:        project.text_of('name')
		properties:  read_properties(project)
		modules:     module_names(project)
		deps:        read_deps(project, 'dependencies')
		managed:     read_deps(project, 'dependencyManagement/dependencies')
	}
	if p := project.child('parent') {
		if group := p.text_of('groupId') {
			if artifact := p.text_of('artifactId') {
				mut parent := ParentRef{
					group_id:    group.clone()
					artifact_id: artifact.clone()
					version:     p.text_of('version') or { '' }
				}
				// An explicitly empty relativePath disables local parent lookup.
				if rel := p.child('relativePath') { parent.relative_path = rel.text.trim_space() }
				pom.parent = parent
			}
		}
	}
	read_build(project, mut pom.plugins, mut pom.managed_plugins)
	pom.compiler_release = compiler_level(project, 'build/plugins')
	if pom.compiler_release == none {
		pom.compiler_release = compiler_level(project, 'build/pluginManagement/plugins')
	}
	for p in project.list('profiles', 'profile') {
		mut profile := RawProfile{
			id:         p.text_of('id') or { 'default' }
			modules:    module_names(&p)
			properties: read_properties(&p)
			deps:       read_deps(&p, 'dependencies')
			managed:    read_deps(&p, 'dependencyManagement/dependencies')
		}
		if a := p.at('activation/activeByDefault') {
			profile.active_by_default = a.text.trim_space() == 'true'
		}
		if a := p.at('activation/jdk') {
			value := a.text.trim_space()
			if value != '' { profile.activation_jdk = value.clone() }
		}
		read_build(&p, mut profile.plugins, mut profile.managed_plugins)
		pom.profiles << profile
	}
	return pom.clone()
}

fn parse_pom(text &string) ?RawPom {
	root := parse_xml(text) or { return none }
	if root.name != 'project' { return none }
	return read_raw(&root)
}

// Resolve nested properties at most ten times; unknown and cyclic references
// remain literal. pom.* aliases project.*, and env.* reads the native environment.
pub fn interpolate(s &string, props &map[string]string) string {
	mut out := s.clone()
	for _ in 0 .. 10 {
		if !out.contains('$' + '{') { break }
		mut next := ''
		mut at := 0
		for at < out.len {
			start := out[at..].index('$' + '{') or {
				next += out[at..]
				break
			}
			next += out[at..at + start]
			tail_start := at + start + 2
			end := out[tail_start..].index('}') or {
				next += out[at + start..]
				break
			}
			key := out[tail_start..tail_start + end]
			mut value := ''
			mut present := false
			if key in *props {
				value = (*props)[key].clone()
				present = true
			} else if key.starts_with('pom.') {
				alias := 'project.' + key[4..]
				if alias in *props {
					value = (*props)[alias].clone()
					present = true
				}
			} else if key.starts_with('env.') {
				if env := os.getenv_opt(key[4..]) {
					value = env.clone()
					present = true
				}
			}
			next += if present { value.clone() } else { out[at + start..tail_start + end + 1] }
			at = tail_start + end + 1
		}
		if next == out { break }
		out = next
	}
	return out
}

// Rust merge_by's three concrete uses retain order and replace matching entries.
fn merge_properties(mut base []Property, own &[]Property) {
	for item in own {
		mut index := -1
		for i, b in base {
			if b.key == item.key {
				index = i
				break
			}
		}
		if index < 0 { base << item.clone() } else { base[index] = item.clone() }
	}
}

fn merge_deps(mut base []RawDep, own &[]RawDep) {
	for item in own {
		mut index := -1
		for i, b in base {
			if b.key() == item.key() {
				index = i
				break
			}
		}
		if index < 0 { base << item.clone() } else { base[index] = item.clone() }
	}
}

fn merge_profiles(mut base []ProfileChoice, own &[]ProfileChoice) {
	for item in own {
		mut index := -1
		for i, b in base {
			if b.id == item.id {
				index = i
				break
			}
		}
		if index < 0 { base << item.clone() } else { base[index] = item.clone() }
	}
}

fn merge_plugins(mut base []RawPlugin, own &[]RawPlugin) {
	for p in own {
		mut index := -1
		for i, b in base {
			if b.key() == p.key() {
				index = i
				break
			}
		}
		if index < 0 {
			base << p.clone()
			continue
		}
		if p.version != none { base[index].version = p.copy_version() }
		for g in p.goals { if g !in base[index].goals { base[index].goals << g.clone() } }
	}
}

fn new_resolver(local_repo ?string, profiles &[]string) Resolver {
	return new_resolver_with_jdk(local_repo, profiles, none)
}

fn new_resolver_with_jdk(local_repo ?string, profiles &[]string, jdk_version ?u32) Resolver {
	return Resolver{ local_repo: local_repo, profiles: profiles.clone(), jdk_version: jdk_version }
}

fn (r &Resolver) active(profiles &[]RawProfile) []RawProfile {
	mut any_active := false
	for p in profiles {
		if choice := profile_choice(&r.profiles, &p.id) {
			if choice { any_active = true }
		} else if spec := p.activation_jdk {
			if jdk_matches(&spec, r.jdk_version) { any_active = true }
		}
	}
	mut out := []RawProfile{}
	for p in profiles {
		mut on := false
		if choice := profile_choice(&r.profiles, &p.id) {
			on = choice
		} else {
			if spec := p.activation_jdk { on = jdk_matches(&spec, r.jdk_version) }
			on = on || (p.active_by_default && !any_active)
		}
		if on { out << p.clone() }
	}
	return out
}

fn (mut r Resolver) pom(path &string) ?RawPom {
	if *path in r.poms {
		stored := r.poms[*path].clone()
		if value := stored.value { return value.clone() }
		return none
	}
	text := read_xml(path) or {
		r.poms[path.clone()] = CachedPom{}
		return none
	}
	value := parse_pom(&text) or {
		r.poms[path.clone()] = CachedPom{}
		return none
	}
	r.poms[path.clone()] = CachedPom{ value: value.clone() }
	return value
}

fn (r &Resolver) repo_pom(group &string, artifact &string, version &string) ?string {
	if *version == '' || version.contains('$' + '{') { return none }
	repo := r.local_repo or { return none }
	g := group.replace('.', os.path_separator)
	path := os.join_path(repo.clone(), g, artifact.clone(), version.clone(), artifact.clone() + '-' + version.clone() + '.pom')
	if os.is_file(path) { return path.clone() }
	return none
}

fn (mut r Resolver) parent_path(dir &string, parent &ParentRef) ?string {
	rel := opt_text(parent.copy_relative_path(), '../pom.xml')
	if rel != '' {
		mut candidate := join_path(dir, &rel)
		if os.is_dir(candidate) { candidate = os.join_path(candidate, 'pom.xml') }
		if p := r.pom(&candidate) {
			mut group := opt_text(p.copy_group_id(), '')
			if group == '' {
				if pp := p.parent { group = pp.group_id.clone() }
			}
			if p.artifact_id == parent.artifact_id && group == parent.group_id {
				return candidate.clone()
			}
		}
	}
	return r.repo_pom(&parent.group_id, &parent.artifact_id, &parent.version)
}

fn (mut r Resolver) context(path &string, depth int) Inherited {
	if *path in r.contexts { return r.contexts[*path].clone() }
	pom := r.pom(path) or { return Inherited{} }
	dir := os.dir(path.clone())
	mut ctx := Inherited{}
	if parent := pom.parent {
		if depth < max_parent_depth {
			if pp := r.parent_path(&dir, &parent) { ctx = r.context(&pp, depth + 1) }
		}
	}
	ctx.group_id = first_opt(pom.copy_group_id(), ctx.copy_group_id())
	ctx.version = first_opt(pom.copy_version(), ctx.copy_version())
	if parent := pom.parent {
		if ctx.group_id == none { ctx.group_id = parent.group_id.clone() }
		if ctx.version == none { ctx.version = parent.version.clone() }
	} else {
		if ctx.group_id == none { ctx.group_id = '' }
		if ctx.version == none { ctx.version = '' }
	}
	merge_properties(mut ctx.properties, &pom.properties)
	merge_deps(mut ctx.deps, &pom.deps)
	merge_plugins(mut ctx.plugins, &pom.plugins)
	merge_plugins(mut ctx.managed_plugins, &pom.managed_plugins)
	if pom.compiler_release != none { ctx.compiler_release = pom.copy_compiler_release() }
	active := r.active(&pom.profiles)
	for p in active {
		merge_properties(mut ctx.properties, &p.properties)
		merge_deps(mut ctx.deps, &p.deps)
		merge_plugins(mut ctx.plugins, &p.plugins)
		merge_plugins(mut ctx.managed_plugins, &p.managed_plugins)
	}
	mut choices := []ProfileChoice{}
	for p in pom.profiles { choices << ProfileChoice{p.id.clone(), p.active_by_default} }
	merge_profiles(mut ctx.profiles, &choices)
	// Own managed entries win; imported BOMs fill only the remaining keys.
	props := r.properties_for(&pom, &ctx, &dir)
	mut local := pom.managed.clone()
	for p in active { merge_deps(mut local, &p.managed) }
	mut imported := []RawDep{}
	mut own := []RawDep{}
	for m in local {
		if opt_text(m.copy_scope(), '') == 'import' {
			if depth < max_parent_depth {
				g := interpolate(&m.group_id, &props)
				a := interpolate(&m.artifact_id, &props)
				raw_v := opt_text(m.copy_version(), '')
				v := interpolate(&raw_v, &props)
				if bom := r.repo_pom(&g, &a, &v) { imported << r.resolved_managed(&bom, depth + 1) }
			}
		} else {
			own << m.clone()
		}
	}
	merge_deps(mut ctx.managed, &own)
	mut known := map[string]bool{}
	for d in ctx.managed { known[d.key()] = true }
	for d in imported {
		key := d.key()
		if key !in known {
			known[key.clone()] = true
			ctx.managed << d.clone()
		}
	}
	r.contexts[path.clone()] = ctx.clone()
	return ctx
}

fn (mut r Resolver) resolved_managed(bom &string, depth int) []RawDep {
	ctx := r.context(bom, depth)
	pom := r.pom(bom) or { return []RawDep{} }
	dir := os.dir(bom.clone())
	props := r.properties_for(&pom, &ctx, &dir)
	mut out := []RawDep{}
	for d in ctx.managed {
		mut next := d.clone()
		next.group_id = interpolate(&d.group_id, &props)
		next.artifact_id = interpolate(&d.artifact_id, &props)
		next.version = interpolated_opt(d.copy_version(), &props)
		out << next
	}
	return out
}

fn (r &Resolver) properties_for(pom &RawPom, ctx &Inherited, dir &string) map[string]string {
	mut props := map[string]string{}
	for p in ctx.properties { props[p.key.clone()] = p.value.clone() }
	group := first_opt(pom.copy_group_id(), ctx.copy_group_id())
	version := first_opt(pom.copy_version(), ctx.copy_version())
	props['project.groupId'] = opt_text(if opt := group {
		?string(opt.clone())
	} else {
		?string(none)
	}, '')
	props['project.artifactId'] = pom.artifact_id.clone()
	props['project.version'] = opt_text(if opt := version {
		?string(opt.clone())
	} else {
		?string(none)
	}, '')
	props['project.packaging'] = opt_text(pom.copy_packaging(), 'jar')
	props['project.basedir'] = dir.clone()
	props['basedir'] = dir.clone()
	props['project.build.directory'] = dir.clone() + '/target'
	if name := pom.name { props['project.name'] = name.clone() }
	if p := pom.parent {
		props['project.parent.groupId'] = p.group_id.clone()
		props['project.parent.artifactId'] = p.artifact_id.clone()
		props['project.parent.version'] = p.version.clone()
		props['parent.version'] = p.version.clone()
	}
	return props
}

fn java_version(value &string) ?u32 {
	parts := value.trim_space().split('.')
	if parts.len == 0 { return none }
	first := strconv.parse_uint(parts[0].trim_space(), 10, 32) or { return none }
	if first != 1 { return u32(first) }
	if parts.len < 2 { return none }
	second := strconv.parse_uint(parts[1].trim_space(), 10, 32) or { return none }
	return u32(second)
}

fn jdk_matches(spec &string, jdk_version ?u32) bool {
	jdk := jdk_version or { return false }
	term := spec.trim_space()
	if term.starts_with('!') {
		s := term[1..].trim_space()
		return !jdk_term_matches(&s, jdk)
	}
	return jdk_term_matches(&term, jdk)
}

fn jdk_term_matches(value &string, jdk u32) bool {
	term := value.trim_space()
	if !term.starts_with('[') && !term.starts_with('(') {
		v := java_version(&term) or { return false }
		return v == jdk
	}
	comma := term.index(',') or {
		v := java_version(&term) or { return false }
		return v == jdk
	}
	// Keep owned bound strings at one scope: the pinned compiler duplicates
	// cleanup when these locals escape through an early return in nested guards.
	lower := term[1..comma].trim_space().trim_right('])')
	upper := term[comma + 1..].trim_space().trim_right('])')
	mut low_ok := lower == ''
	mut high_ok := upper == ''
	if v := java_version(&lower) { low_ok = if term.starts_with('[') { jdk >= v } else { jdk > v } }
	if v := java_version(&upper) { high_ok = if term.ends_with(']') { jdk <= v } else { jdk < v } }
	return low_ok && high_ok
}

fn profile_choice(chosen &[]string, id &string) ?bool {
	for i := chosen.len - 1; i >= 0; i-- {
		c := chosen[i].trim_space()
		if c == *id { return true }
		if (c.starts_with('!') || c.starts_with('-')) && c[1..] == *id { return false }
	}
	return none
}
