module tomcatrun

import x.json2
import os

fn copy_tree(from &string, to &string) ! {
	os.mkdir_all(*to)!
	for name in os.ls(*from)! {
		path := os.join_path(*from, name)
		target := os.join_path(*to, name)
		if os.is_dir(path) && !os.is_link(path) {
			copy_tree(&path, &target)!
		} else {
			os.cp(path, target)!
		}
	}
}

// zip 9.2.3 parses archive paths using typed-path 0.13.0's Windows
// components on every host. Prefixes may be dropped only before normal parts.
fn archive_separator(ch u8, normalize bool) bool {
	return ch == `\\` || (normalize && ch == `/`)
}

fn archive_component_end(name &string, start int, normalize bool) int {
	mut end := start
	for end < name.len && !archive_separator((*name)[end], normalize) { end++ }
	return end
}

fn archive_unc_end(name &string, start int, normalize bool) int {
	end := archive_component_end(name, start, normalize)
	if end == start { return -1 }
	if end == name.len { return end }
	return archive_component_end(name, end + 1, normalize)
}

fn archive_drive_at(name &string, at int) bool {
	if at + 1 >= name.len { return false }
	ch := (*name)[at]
	return ((ch >= `a` && ch <= `z`) || (ch >= `A` && ch <= `Z`)) && (*name)[at + 1] == `:`
}

fn archive_verbatim(name &string) bool {
	return name.len >= 4 && (*name)[0] == `\\` && (*name)[1] == `\\` && (*name)[2] == `?` && (*name)[3] == `\\`
}

fn archive_prefix_length(name &string) int {
	normalize := !archive_verbatim(name)
	two_separators := name.len >= 2 && archive_separator((*name)[0], true) && archive_separator((*name)[1], true)
	if two_separators && name.len >= 4 && (*name)[2] == `?` && archive_separator((*name)[3], true) {
		if name.len >= 8 && name[4..7] == 'UNC' && archive_separator((*name)[7], normalize) {
			end := archive_unc_end(name, 8, normalize)
			if end >= 0 { return end }
		}
		if archive_drive_at(name, 4) { return 6 }
		end := archive_component_end(name, 4, normalize)
		if end > 4 || (name.len > 4 && archive_separator((*name)[4], normalize)) { return end }
	}
	if two_separators && name.len >= 4 && (*name)[2] == `.` && archive_separator((*name)[3], true) {
		end := archive_component_end(name, 4, true)
		if end > 4 { return end }
	}
	if two_separators {
		end := archive_unc_end(name, 2, true)
		if end >= 0 { return end }
	}
	if archive_drive_at(name, 0) { return 2 }
	return 0
}

fn windows_invalid_archive_component(part &string) bool {
	if part.len == 0 || part.ends_with('.') || part.ends_with(' ') { return true }
	mut units := 0
	for ch in part.runes() {
		units += if ch > 0xffff { 2 } else { 1 }
		if ch <= 31 || ch == 127 || ch in [`<`, `>`, `:`, `"`, `/`, `\\`, `|`, `?`, `*`] {
			return true
		}
	}
	if units > 255 { return true }
	stem := part.all_before('.').all_before(':').trim_right(' .').to_upper()
	if stem in ['CON', 'PRN', 'AUX', 'NUL', 'CONIN$', 'CONOUT$', 'CLOCK$'] { return true }
	if stem.starts_with('COM') || stem.starts_with('LPT') {
		rest := stem[3..].runes()
		if rest.len == 1 {
			// Preserve the source's byte cast when recognizing DOS port numbers.
			ch := rest[0]
			return (u8(ch) >= `1` && u8(ch) <= `9`) || ch in [`¹`, `²`, `³`]
		}
	}
	return false
}

fn archive_part(raw &string, depth int) !string {
	mut offset := 0
	for archive_drive_at(raw, offset) { offset += 2 }
	if offset > 0 && depth > 0 { return invalid('WAR contains an invalid path') }
	return raw[offset..].clone()
}

fn archive_path(name &string) !string {
	if name.contains('\x00') { return invalid('WAR contains an invalid path') }
	offset := archive_prefix_length(name)
	raw := name[offset..].clone()
	components := if archive_verbatim(name) { raw.split('\\') } else { raw.split_any('/\\') }
	mut parts := []string{}
	for component in components {
		part := archive_part(&component, parts.len)!
		if part == '' || part == '.' { continue }
		if part == '..' {
			if parts.len == 0 { return invalid('WAR contains an invalid path') }
			parts.delete_last()
			continue
		}
		if part.contains('/') || part.contains('\\') {
			return invalid('WAR contains an invalid path')
		}
		$if windows {
			if windows_invalid_archive_component(&part) {
				return invalid('WAR contains an invalid path')
			}
		}
		parts << part.clone()
	}
	return parts.join(os.path_separator)
}

fn skip_resource(path &string) bool {
	return os.file_ext(*path) == '.class' || path_within(path, os.join_path('WEB-INF', 'lib'))
}

fn write_changed(path &string, bytes &[]u8) ! {
	if old := os.read_bytes(*path) {
		if old == *bytes { return }
	}
	os.mkdir_all(os.dir(*path))!
	os.write_file_array(*path, *bytes)!
}

pub fn explode(war &string, destination &string, resources_only bool) ! {
	mut zip := open_zip(war)!
	defer { zip.drop() }
	os.mkdir_all(*destination)!
	mut expected := map[string]bool{}
	for i in 0 .. zip.total()! {
		zip.open_entry_by_index(i)!
		name := zip.name()
		path := archive_path(&name)!
		expected[path.clone()] = true
		if zip.is_dir()! { continue }
		if resources_only && skip_resource(&path) { continue }
		bytes := zip.read_entry_bytes()!
		write_changed(joined(destination, &path), &bytes)!
	}
	remove_stale(destination, destination, &expected, resources_only)!
}

fn relative_path(root &string, path &string) string {
	root_parts := lexical_path_components(root)
	path_parts := lexical_path_components(path)
	if path_parts.len <= root_parts.len { return '' }
	return path_parts[root_parts.len..].join(os.path_separator)
}

fn remove_stale(root &string, dir &string, expected &map[string]bool, resources bool) ! {
	for name in os.ls(*dir)! {
		path := joined(dir, &name)
		if os.is_dir(path) && !os.is_link(path) {
			remove_stale(root, &path, expected, resources)!
		} else {
			rel := relative_path(root, &path)
			if rel !in expected && !(resources && skip_resource(&rel)) { os.rm(path)! }
		}
	}
}

fn modified_since(dir &string, since i64) bool {
	for name in os.ls(*dir) or { return false } {
		path := joined(dir, &name)
		if os.is_link(path) { continue }
		if os.is_dir(path) {
			if modified_since(&path, since) { return true }
		} else if os.is_file(path) && modified_ns(&path) > since {
			return true
		}
	}
	return false
}

fn sync_tree(root &string, from &string, to &string, prefix &string, resources_only bool, mut seen map[string]bool) ! {
	for name in os.ls(*from)! {
		path := joined(from, &name)
		if os.is_link(path) { continue }
		if os.is_dir(path) {
			sync_tree(root, &path, to, prefix, resources_only, mut seen)!
			continue
		}
		if !os.is_file(path) { continue }
		rel := relative_path(root, &path)
		key := joined(prefix, &rel).replace('\\', '/')
		seen[key] = true
		if resources_only && os.file_ext(rel) == '.class' { continue }
		bytes := os.read_bytes(path)!
		write_changed(joined(to, &rel), &bytes)!
	}
}

pub fn sync_outputs(base &string, module_path &string, class_paths &[]string, resources_only bool) !bool {
	dest := os.join_path(*base, 'deployment')
	manifest := os.join_path(*base, 'synced-files.json')
	mut since := ?i64(none)
	for path in [os.join_path(*base, 'artifact-path.txt'), manifest.clone()] {
		if os.exists(path) {
			time := modified_ns(&path)
			if prev := since {
				if time > prev { since = time }
			} else {
				since = time
			}
		}
	}
	stamp := since or { return false }
	if !os.is_dir(os.join_path(dest, 'WEB-INF')) { return false }
	mut own := []string{}
	for path in class_paths {
		if !os.is_dir(path) { continue }
		if path_within(path, module_path) {
			own << path.clone()
		} else if modified_since(path, stamp) {
			return false
		}
	}
	if own.len == 0 { return false }
	previous := json2.decode[[]string](os.read_file(manifest) or { '[]' }) or { []string{} }
	mut current := map[string]bool{}
	classes := os.join_path(dest, 'WEB-INF/classes')
	for dir in own {
		sync_tree(&dir, &dir, &classes, os.join_path('WEB-INF', 'classes'), resources_only, mut current)!
	}
	for source in web_sources(module_path) {
		if os.is_dir(source.directory) {
			sync_tree(&source.directory, &source.directory, joined(&dest, &source.target), &source.target, resources_only, mut current)!
		}
	}
	for rel in previous {
		if rel !in current {
			path := joined(&dest, &rel)
			if os.is_file(path) { os.rm(path)! }
		}
	}
	mut keys := current.keys()
	keys.sort()
	os.write_file(manifest, json2.encode(keys))!
	return true
}

pub struct WebSource implements IClone {
pub:
	directory string
	target    string
}

fn web_relative(module_path &string, raw &string) string {
	mut dir := raw.clone()
	for prefix in ['\${project.basedir}/', '\${basedir}/'] {
		if dir.starts_with(prefix) {
			dir = dir[prefix.len..].clone()
			break
		}
	}
	return joined(module_path, dir.trim_space())
}

fn maven_web_sources(module_path &string, war &string) []WebSource {
	source := tag(war, 'warSourceDirectory'.to_owned()) or { 'src/main/webapp' }
	mut out := [WebSource{ directory: web_relative(module_path, &source) }]
	mut rest := tag_block(war, 'webResources'.to_owned()) or { '' }
	for {
		start := rest.index('<resource>') or { break }
		offset := rest[start..].index('</resource>') or { rest.len - start }
		end := start + offset
		resource := rest[start..end].clone()
		if dir := tag(&resource, 'directory'.to_owned()) {
			target := tag(&resource, 'targetPath'.to_owned()) or { '' }
			out << WebSource{ directory: web_relative(module_path, &dir), target: target }
		}
		rest = rest[end..].clone()
	}
	return out
}

pub fn web_sources(module_path &string) []WebSource {
	if pom := read_text(os.join_path(*module_path, 'pom.xml')) {
		if war := war_plugin(&pom) { return maven_web_sources(module_path, &war) }
	}
	mut gradle := ''
	for name in ['build.gradle', 'build.gradle.kts'] {
		if contents := read_text(os.join_path(*module_path, name)) {
			gradle = contents.clone()
			break
		}
	}
	mut directory := 'src/main/webapp'
	for line in gradle.split_into_lines() {
		if line.trim_left(' \t').starts_with('//') { continue }
		if line.contains('webAppDirName') || line.contains('webAppDirectory') {
			parts := line.split_any('"\'')
			if parts.len > 1 { directory = parts[1].clone() }
			break
		}
	}
	return [WebSource{ directory: web_relative(module_path, &directory) }]
}

fn war_plugin(pom &string) ?string {
	at := pom.index('<artifactId>maven-war-plugin</artifactId>')?
	start := pom[..at].last_index('<plugin>')?
	end := pom[at..].index('</plugin>') or { pom.len - at }
	return pom[start..at + end].clone()
}

fn tag_block(raw &string, name &string) ?string {
	open := '<${*name}>'
	start := raw.index(open)? + open.len
	end := raw[start..].index('</${*name}>')?
	return raw[start..start + end].clone()
}

fn tag(raw &string, name &string) ?string {
	value := tag_block(raw, name)?.trim_space()
	if value == '' { return none }
	return value
}

fn is_war(path &string) bool { return os.file_ext(*path).to_lower() == '.war' }

fn newest_mtime_under(path &string) ?i64 {
	os.stat(*path) or { return none }
	mut newest := modified_ns(path)
	if os.is_dir(*path) {
		for name in os.ls(*path) or { return none } {
			if at := newest_mtime_under(os.join_path(*path, name)) {
				if at > newest { newest = at }
			}
		}
	}
	return newest
}

fn find_built_war(root &string, module_path &string) ?string {
	module_root := module_dir(root, module_path)
	mut newest := ?string(none)
	mut stamp := i64(0)
	for directory in ['target', 'build/libs'] {
		dir := os.join_path(module_root, directory)
		for name in os.ls(dir) or { continue } {
			path := os.join_path(dir, name)
			if os.is_file(path) && is_war(&path) {
				mtime := modified_ns(&path)
				if newest == none || mtime > stamp {
					newest = path.clone()
					stamp = mtime
				}
			}
		}
	}
	return newest
}

fn recorded_war(base &string, config &RunConfig) ?string {
	selected := config.extras.params['artifact'] or { '' }
	recorded_id := read_text(os.join_path(*base, 'artifact-id.txt')) or { '' }
	if selected != '' && recorded_id.trim_space() != selected { return none }
	path := read_text(os.join_path(*base, 'artifact-path.txt')) or { return none }
	return path.trim_space()
}

pub fn artifact_is_current(root &string, base &string, config &RunConfig, modules &[]string) bool {
	kind := config.extras.params['deployment'] or { 'artifact' }
	if kind != 'artifact' { return true }
	module_path := artifact_module_dir(root, config)
	mut war := recorded_war(base, config) or { '' }
	if !os.is_file(war) || !is_war(&war) {
		war = find_built_war(root, module_path) or { return false }
	}
	os.stat(war.clone()) or { return false }
	stamp := modified_ns(&war)
	mut newest := newest_mtime_under(os.join_path(module_path, 'src')) or { min_i64 }
	for source in web_sources(&module_path) {
		if at := newest_mtime_under(&source.directory) {
			if at > newest { newest = at }
		}
	}
	mut dirs := [module_path.clone(), root.clone()]
	for path in modules { dirs << joined(root, path) }
	for dir in dirs {
		if dir != module_path {
			if at := newest_mtime_under(os.join_path(dir, 'src')) {
				if at > newest { newest = at }
			}
		}
		for name in ['pom.xml', 'build.gradle', 'build.gradle.kts'] {
			path := os.join_path(dir, name)
			if os.exists(path) {
				at := modified_ns(&path)
				if at > newest { newest = at }
			}
		}
	}
	return newest <= stamp
}

fn artifact_war(root &string, base &string, config &RunConfig) !string {
	if recorded := recorded_war(base, config) {
		if !os.is_file(recorded) || !is_war(&recorded) {
			return invalid('The built WAR artifact does not exist: ${recorded}')
		}
		return recorded.clone()
	}
	module_path := artifact_module_dir(root, config)
	war := find_built_war(root, &module_path) or { return invalid("No built WAR artifact found - build the project first, or add 'Build' to Before launch") }
	return war.clone()
}

fn artifact_deployment(root &string, base &string, config &RunConfig, resources_only bool) !string {
	war := artifact_war(root, base, config) or { return err }
	dest := os.join_path(*base, 'deployment')
	explode(&war, &dest, resources_only)!
	return dest
}

fn manual_deployment(root &string, config &RunConfig, kind &string) !string {
	value := config.extras.params['deploymentPath'] or { '' }
	if value.trim_space() == '' { return invalid('Choose a WAR file or exploded directory') }
	input := joined(root, &value)
	path := canonical_existing(&input) or { return invalid('Invalid Tomcat deployment: ${input} (${err.msg()})') }
	if (*kind == 'war' && (!os.is_file(path) || !is_war(&path))) || (*kind == 'directory' && !os.is_dir(path)) {
		return invalid('Invalid Tomcat deployment: ${path}')
	}
	return path
}

pub fn deployment(root &string, base &string, config &RunConfig, resources_only bool) !string {
	kind := config.extras.params['deployment'] or { 'artifact' }
	match kind {
		'artifact' { return artifact_deployment(root, base, config, resources_only) }
		'war', 'directory' { return manual_deployment(root, config, &kind) }
		else { return invalid('Unknown Tomcat deployment type') }
	}
}

pub fn effective_context(config &RunConfig, doc &string) string {
	if path := config.extras.params['contextPath'] {
		if path != '' { return path.clone() }
	}
	name := config.extras.params['artifactName'] or { os.file_name(*doc).all_before_last('.') }
	if name == 'ROOT' { return '/' }
	return '/${name}'
}
