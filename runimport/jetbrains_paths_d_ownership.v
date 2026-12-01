module runimport

import encoding.utf8
import json2
import os
import strings

const import_whitespace = ' \t\r\n\v\f\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000'

enum Quotes {
	double
	single
}

fn parse_params(line &string, quotes Quotes) []string {
	chars := line.trim(import_whitespace).runes()
	mut token := []rune{}
	mut out := []string{}
	mut quote := rune(0)
	mut has_quotes := false
	mut i := 0
	for i < chars.len {
		ch := chars[i]
		if parameter_quote(ch, quote, quotes) {
			quote = if quote == 0 { ch } else { rune(0) }
			has_quotes = true
		} else if quote == 0 && utf8.is_space(ch) {
			if token.len > 0 || has_quotes {
				out << token.string()
				token = []rune{}
				has_quotes = false
			}
		} else if ch == `\\` && i + 1 < chars.len && parameter_quote(chars[i + 1], quote, quotes) {
			i++
			token << chars[i]
		} else {
			token << ch
		}
		i++
	}
	if token.len > 0 || has_quotes {
		out << token.string()
	}
	return out
}

fn parameter_quote(ch rune, opened rune, quotes Quotes) bool {
	if opened != 0 {
		return ch == opened
	}
	return ch == `"` || (quotes == .single && ch == `'`)
}

fn dot_slash(path string) string {
	if os.is_abs_path(path) || path.starts_with('./') || path.starts_with('../') {
		return path
	}
	return './${path}'
}

const path_separator = $if windows { `;` } $else { `:` }

fn split_env_files(value &string, separator u8) []string {
	mut out := []string{}
	mut start := 0
	for i, ch in *value {
		if ch != separator {
			continue
		}
		field := value[start..i]
		if separator == `:` && env_file_url_prefix(&field) {
			continue
		}
		if field.trim(import_whitespace) != '' {
			out << field.clone()
		}
		start = i + 1
	}
	tail := value[start..]
	if tail.trim(import_whitespace) != '' {
		out << tail
	}
	return out
}

fn env_file_url_prefix(field &string) bool {
	prefix := field.trim_left(import_whitespace)
	if prefix.to_lower() == 'file' {
		return true
	}
	if !prefix.starts_with('file:') {
		return false
	}
	body := prefix[5..].trim_left('/')
	path := if body.to_lower().starts_with('localhost/') { body[10..] } else { body.clone() }
	return path.len == 1 && path[0].is_letter()
}

fn file_url_path(value &string) string {
	if !value.starts_with('file:') {
		return value.clone()
	}
	mut rest := value[5..]
	if rest.to_lower().starts_with('//localhost/') {
		rest = rest[12..]
	}
	body := rest.trim_left('/')
	if body.len >= 2 && body[0].is_letter() && body[1] == `:` {
		return body
	}
	if rest.starts_with('//') && !rest.starts_with('///') {
		return '//${body}'
	}
	return '/${body}'
}

fn strip_quotes(s &string) string {
	t := s.trim(import_whitespace)
	if t.len >= 2 && (t[0] == `"` || t[0] == `'`) && t[t.len - 1] == t[0] {
		return t[1..t.len - 1]
	}
	return t
}

fn json_string(raw &string) string {
	return json2.decode_standard[string](*raw, strict: true) or { raw.clone() }
}

fn format_args(args &[]string) string {
	mut out := []string{cap: args.len}
	for arg in *args {
		if arg == '' {
			out << "''"
		} else if arg.runes().any(utf8.is_space(it) || '\'"\\\$`'.contains(it.str())) {
			out << "'${arg.replace("'", "'\\''")}'"
		} else {
			out << arg.clone()
		}
	}
	return out.join(' ')
}

fn regex_escape(s &string) string {
	mut out := strings.new_builder(s.len)
	for ch in *s {
		if r'\^$.|?*+()[]{}'.contains_u8(ch) {
			out.write_u8(`\\`)
		}
		out.write_u8(ch)
	}
	return out.str()
}

fn normalize(path &string) string {
	return os.norm_path(*path)
}

fn project_path(root &string, path &string) string {
	$if windows {
		if path.len >= 2 && (*path)[1] == `:` {
			return normalize(path)
		}
		if os.is_abs_path(*path) && !path.starts_with('//') && !path.starts_with(r'\\') {
			if root.len >= 2 && (*root)[1] == `:` {
				return os.norm_path(root[..2] + *path)
			}
			return normalize(path)
		}
	}
	if os.is_abs_path(*path) {
		return normalize(path)
	}
	return os.norm_path(os.join_path(*root, *path))
}

fn path_within(path &string, base &string) bool {
	if *path == *base {
		return true
	}
	if *base == '.' {
		return !os.is_abs_path(*path) && *path != '..' && !path.starts_with('..${os.path_separator}')
	}
	return path.starts_with(if base.ends_with(os.path_separator) {
		base.clone()
	} else {
		*base + os.path_separator
	})
}

fn relative_to(path &string, base &string) ?string {
	// The source returns no relative path for unrelated relative roots.
	if !os.is_abs_path(*path) && !os.is_abs_path(*base) && *path != *base {
		prefix := path.all_before(os.path_separator)
		if prefix == '.' || prefix != base.all_before(os.path_separator) {
			return none
		}
	}
	rel := os.path_rel(*base, *path) or { return none }
	$if windows {
		return rel.replace('\\', '/')
	} $else {
		return rel
	}
}

fn path_from(root &string, value string, dir &string) string {
	if !os.is_abs_path(value) {
		return value
	}
	$if windows {
		if !value.starts_with('//') && !value.starts_with(r'\\') && (value.len < 2 || value[1] != `:`) {
			return value
		}
	}
	path := normalize(&value)
	if path_within(&path, root) && path_within(dir, root) {
		return relative_to(&path, dir) or { value.clone() }
	}
	return value
}

fn working_dir(root &string, cwd &string) (string, ?string) {
	absolute := project_path(root, cwd)
	if absolute == *root {
		return absolute, none
	}
	if path_within(&absolute, root) {
		relative := os.path_rel(*root, absolute) or { absolute.clone() }
		$if windows {
			return absolute, relative.replace('\\', '/')
		} $else {
			return absolute, relative
		}
	}
	return absolute.clone(), absolute
}

fn user_home(env &map[string]string) ?string {
	homes := $if windows { ['USERPROFILE', 'HOME'] } $else { ['HOME', 'USERPROFILE'] }
	for name in homes {
		if value := env_var(env, &name) {
			return value
		}
	}
	return none
}

fn env_var(env &map[string]string, name &string) ?string {
	value := exact_env_var(env, name)
	if value != none {
		return value
	}
	$if windows {
		mut keys := env.keys()
		keys.sort()
		for key in keys {
			if key.to_upper_ascii() == *name {
				return exact_env_var(env, &key)
			}
		}
	}
	return none
}

fn exact_env_var(env &map[string]string, name &string) ?string {
	if value := (*env)[*name] {
		return value.clone()
	}
	return none
}

fn command_name(cmd &string) string {
	name := cmd.replace('\\', '/').all_after_last('/')
	if name.ends_with('.cmd') || name.ends_with('.exe') {
		return name[..name.len - 4]
	}
	return name
}

fn package_manager(dir &string) string {
	mut current := dir.clone()
	for {
		if raw := os.read_file(os.join_path(current, 'package.json')) {
			pkg := json2.decode_standard[PackageJson](raw, strict: true) or { PackageJson{} }
			manager := pkg.package_manager.all_before('@')
			if manager in ['pnpm', 'yarn', 'bun', 'npm'] {
				return manager
			}
		}
		for marker, pm in {
			'pnpm-lock.yaml':    'pnpm'
			'yarn.lock':         'yarn'
			'bun.lock':          'bun'
			'bun.lockb':         'bun'
			'package-lock.json': 'npm'
		} {
			if os.is_file(os.join_path(current, marker)) {
				return pm.clone()
			}
		}
		parent := os.parent_dir(current.clone())
		if parent == '' {
			if !os.is_abs_path(current) && current != '.' && current != '' {
				current = '.'
				continue
			}
			break
		}
		current = parent
	}
	return 'npm'
}

struct PackageJson {
	package_manager string @[json: 'packageManager']
}

fn module_count(root &string) int {
	path := os.join_path(*root, '.idea/modules.xml')
	doc := read_document(&path) or { return 0 }
	mut count := count_modules(&doc)
	for c in doc.children {
		count += count_modules(&c)
	}
	return count
}

fn count_modules(c &El) int {
	if !c.is_component('ProjectModuleManager') {
		return 0
	}
	mut count := 0
	for modules in c.children_named('modules') {
		for m in modules.children {
			if m.name == 'module' {
				count++
			}
		}
	}
	return count
}

enum ModuleMatch {
	artifact
	folder
}

fn module_dir(root &string, name &string) ?string {
	if dir := find_module(root, name, .artifact) {
		return dir
	}
	if dir := find_module(root, name, .folder) {
		return dir
	}
	gradle := if name.ends_with('.main') || name.ends_with('.test') {
		name[..name.len - 5]
	} else {
		name.clone()
	}
	last := gradle.all_after_last('.')
	if last != *name {
		return find_module(root, &last, .folder)
	}
	return none
}

fn find_module(root &string, name &string, mode ModuleMatch) ?string {
	mut level := [root.clone()]
	for depth in 0 .. 5 {
		for dir in level {
			if os.is_file(os.join_path(dir, 'pom.xml')) || os.is_file(os.join_path(dir, 'build.gradle'))
				|| os.is_file(os.join_path(dir, 'build.gradle.kts')) {
				matched := if mode == .artifact {
					pom_artifact(&dir) == ?string(name.clone())
				} else {
					os.file_name(dir.clone()) == *name
				}
				if matched {
					if dir == *root {
						return ''
					}
					return relative_to(&dir, root)
				}
			}
		}
		if depth == 4 {
			break
		}
		mut next := []string{}
		for dir in level {
			names := os.ls(dir) or { continue }
			for child in names {
				if child.starts_with('.') || child in ['node_modules', 'target', 'build', 'out',
					'src'] {
					continue
				}
				path := os.join_path(dir, child)
				if os.is_dir(path) {
					next << path.clone()
				}
			}
		}
		next.sort()
		level = next.clone()
	}
	return none
}

fn pom_artifact(dir &string) ?string {
	pom := os.read_file(os.join_path(*dir, 'pom.xml')) or { return none }
	mut own := pom.clone()
	start_parent := pom.index('<parent>') or { -1 }
	end_parent := pom.index('</parent>') or { -1 }
	if start_parent >= 0 && start_parent < end_parent {
		own = pom[..start_parent] + pom[end_parent..]
	}
	start := (own.index('<artifactId>') or { return none }) + '<artifactId>'.len
	end := own.index_after('</artifactId>', start) or { return none }
	return own[start..end].trim(import_whitespace)
}

fn settings_module(value &string, root &string, dir &string) string {
	if !value.ends_with('.py') {
		return value.clone()
	}
	stem := value[..value.len - 3]
	file := project_path(root, &stem)
	rel := if path_within(&file, dir) {
		relative_to(&file, dir) or { stem.clone() }
	} else {
		stem.clone()
	}
	if rel == '.' {
		return ''
	}
	$if windows {
		return rel.replace('\\', '.').replace('/', '.')
	} $else {
		return rel.replace('/', '.')
	}
}
