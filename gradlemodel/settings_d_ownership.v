module gradlemodel

import encoding.utf8

fn include_args(after &string) []string {
	at := whitespace(after, 0)
	if at < after.len && (*after)[at] == `(` {
		return parenthesized_includes(after, at + 1)
	}
	mut names := []string{}
	for line in after.split_into_lines() {
		names << literals(&line)
		if !line.trim_right(' \t\r').ends_with(',') {
			break
		}
	}
	return names
}

fn parenthesized_includes(text &string, start int) []string {
	args := text[start..].all_before(')')
	parsed := literals(&args)
	return parsed
}

fn gradle_path(name &string) string {
	return if name.starts_with(':') { name.clone() } else { ':' + *name }
}

pub fn parse_settings(text &string) Settings {
	script := strip_comments(text)
	mut result := Settings{}
	mut at := 0
	for {
		hit := script.index_after('rootProject.name', at) or { break }
		at = hit + 'rootProject.name'.len
		line := script[at..].all_before('\n')
		if name := first_literal(&line) {
			result.name = name.clone()
		}
	}
	at = 0
	for {
		hit := script.index_after('include', at) or { break }
		at = hit + 'include'.len
		flat := script[at..].starts_with('Flat')
		if flat {
			at += 'Flat'.len
		}
		if !starts_word(&script, hit) || at == script.len
			|| (script[at] != `(` && !utf8.is_space(utf8.get_rune(script, at))) {
			continue
		}
		after := script[at..]
		for name in include_args(&after) {
			if name.contains('$') {
				continue
			}
			path := gradle_path(&name)
			if path.len <= 1 {
				continue
			}
			if flat {
				result.dirs[path.clone()] = '../' + path.trim_left(':')
			}
			if path !in result.includes {
				result.includes << path.clone()
			}
		}
	}
	for line in script.split_into_lines() {
		parse_project_dir(&line, mut result.dirs)
	}
	return result
}

fn parse_project_dir(line &string, mut dirs map[string]string) {
	marker := line.index('.projectDir') or { return }
	left := line[..marker]
	mut right := line[marker + '.projectDir'.len..].trim_space()
	if !right.starts_with('=') {
		return
	}
	right = right[1..].trim_space()
	if !right.starts_with('file') {
		return
	}
	decl := left.last_index('project') or { return }
	name_arg := left[decl + 'project'.len..]
	name := first_literal(&name_arg) or { return }
	dir := first_literal(&right) or { return }
	if !name.contains('$') && !dir.contains('$') {
		dirs[gradle_path(&name)] = dir.clone()
	}
}

pub fn script_java_version(text &string) ?u32 {
	for key in ['JavaLanguageVersion.of(', 'sourceCompatibility', 'jvmToolchain('] {
		if index := text.index(key) {
			after := text[index + key.len..]
			if version := language_version(&after) {
				return version
			}
		}
	}
	return none
}

fn language_version(text &string) ?u32 {
	mut raw := text.trim_left(' =\t("\'')
	if raw.starts_with('JavaVersion.VERSION_') {
		raw = raw['JavaVersion.VERSION_'.len..]
	}
	if raw.starts_with('1_') || raw.starts_with('1.') {
		raw = raw[2..]
	}
	mut end := 0
	for end < raw.len && raw[end].is_digit() {
		end++
	}
	if end == 0 {
		return none
	}
	value := raw[..end].parse_uint(10, 32) or { return none }
	return u32(value)
}
