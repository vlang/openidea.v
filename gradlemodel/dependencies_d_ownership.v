module gradlemodel

import encoding.utf8
import strings

const dependency_configurations = ['implementation', 'api', 'compileOnly', 'runtimeOnly',
	'compileOnlyApi', 'annotationProcessor', 'kapt', 'ksp', 'compile', 'runtime', 'testCompile',
	'testRuntime', 'developmentOnly']

fn is_dependency_configuration(name &string) bool {
	for entry in dependency_configurations {
		if *name == entry || (name.len > entry.len && name.ends_with(entry.capitalize())) {
			return true
		}
	}
	return false
}

fn map_value(text &string, key string) ?string {
	at := text.index(key) or { return none }
	marker := whitespace(text, at + key.len)
	if marker == text.len || (*text)[marker] !in [`:`, `=`] {
		return none
	}
	after := text[marker + 1..]
	return first_literal(&after)
}

fn dependency_coordinate(text &string) ?Dependency {
	if group := map_value(text, 'group') {
		if artifact := map_value(text, 'name') {
			if version := map_value(text, 'version') {
				return Dependency{ group: group.clone(), artifact: artifact.clone(), version: version.clone() }
			}
		}
	}
	coordinate := first_literal(text) or { return none }
	parts := coordinate.all_before('@').split(':')
	if parts.len < 3 {
		return none
	}
	return Dependency{ group: parts[0].clone(), artifact: parts[1].clone(), version: parts[2].clone() }
}

fn plain_coordinate(value &string) bool {
	if value.len == 0 {
		return false
	}
	for i in 0 .. value.len {
		c := (*value)[i]
		if !c.is_alnum() && c !in [`.`, `-`, `_`, `+`] {
			return false
		}
	}
	return true
}

pub fn script_dependencies(text &string, properties &map[string]string) []Dependency {
	clean := strip_comments(text)
	mut out := []Dependency{}
	for line in clean.split_into_lines() {
		for statement in statements(&line) {
			start := whitespace(&statement, 0)
			mut end := start
			for end < statement.len && (statement[end].is_alnum() || statement[end] == `_`) {
				end++
			}
			name := statement[start..end]
			if !is_dependency_configuration(&name) {
				continue
			}
			rest := statement[end..]
			coordinate := dependency_coordinate(&rest) or { continue }
			version := interpolate(&coordinate.version, properties)
			if plain_coordinate(&coordinate.group) && plain_coordinate(&coordinate.artifact)
				&& plain_coordinate(&version) && !version.contains('+') {
				out << Dependency{ group: coordinate.group.clone(), artifact: coordinate.artifact.clone(), version: version }
			}
		}
	}
	return out
}

pub fn applied_scripts(text &string) []string {
	script := strip_comments(text)
	mut out := []string{}
	for word in code_words(&script) {
		if script[word.start..word.end] != 'apply' || !starts_word(&script, word.start) {
			continue
		}
		mut at := whitespace(&script, word.end)
		if at < script.len && script[at] == `(` {
			at = whitespace(&script, at + 1)
		}
		if !script[at..].starts_with('from') {
			continue
		}
		at = whitespace(&script, at + 'from'.len)
		if at == script.len || script[at] !in [`:`, `=`] {
			continue
		}
		at = whitespace(&script, at + 1)
		if script[at..].starts_with('file') {
			inner := whitespace(&script, at + 'file'.len)
			if inner < script.len && script[inner] == `(` {
				at = whitespace(&script, inner + 1)
			}
		}
		if value := literal(&script, at) {
			out << value.value.clone()
		}
	}
	return out
}

pub fn script_properties(text &string) map[string]string {
	script := strip_comments(text)
	mut out := map[string]string{}
	for word in code_words(&script) {
		if !starts_word(&script, word.start) {
			continue
		}
		name := script[word.start..word.end]
		at := whitespace(&script, word.end)
		match name {
			'val', 'var' { parse_delegated_property(&script, at, mut out) }
			'ext', 'extra' { parse_extra_property(&script, at, mut out) }
			else {}
		}
	}
	return out
}

fn parse_delegated_property(script &string, start int, mut out map[string]string) {
	end := identifier(script, start)
	at := whitespace(script, end)
	if end == start || !script[at..].starts_with('by') {
		return
	}
	extra := whitespace(script, at + 'by'.len)
	if !script[extra..].starts_with('extra') {
		return
	}
	call := whitespace(script, extra + 'extra'.len)
	if call == script.len || (*script)[call] != `(` {
		return
	}
	value := literal(script, whitespace(script, call + 1)) or { return }
	if script[whitespace(script, value.end)..].starts_with(')') {
		out[script[start..end]] = value.value.clone()
	}
}

fn parse_extra_property(script &string, start int, mut out map[string]string) {
	if start == script.len {
		return
	}
	match (*script)[start] {
		`{` {
			end := matching_brace(script, start + 1) or { return }
			section := script[start + 1..end]
			for key, item in assignments(&section) {
				out[key.clone()] = item.clone()
			}
		}
		`.` {
			at := start + 1
			end := identifier(script, at)
			if end > at {
				if value := assigned_literal(script, end) {
					out[script[at..end]] = value.clone()
				}
			}
		}
		`[` {
			name := literal(script, whitespace(script, start + 1)) or { return }
			close := whitespace(script, name.end)
			if close < script.len && (*script)[close] == `]` {
				if value := assigned_literal(script, close + 1) {
					out[name.value.clone()] = value.clone()
				}
			}
		}
		else {}
	}
}

fn assignments(text &string) map[string]string {
	mut out := map[string]string{}
	for statement in statements(text) {
		start := whitespace(&statement, 0)
		end := identifier(&statement, start)
		if end > start {
			if value := assigned_literal(&statement, end) {
				out[statement[start..end]] = value.clone()
			}
		}
	}
	return out
}

fn property_key(name &string) string {
	for prefix in ['ext.', 'extra.'] {
		if name.starts_with(prefix) {
			return name[prefix.len..]
		}
	}
	for prefix in ['ext[', 'extra['] {
		if name.starts_with(prefix) {
			value := literal(name, whitespace(name, prefix.len)) or { break }
			if name[value.end..].trim_space() == ']' {
				return value.value.clone()
			}
		}
	}
	return name.clone()
}

fn interpolate(value &string, properties &map[string]string) string {
	if !value.contains('$') {
		return value.clone()
	}
	mut out := strings.new_builder(value.len)
	mut at := 0
	for at < value.len {
		if (*value)[at] != `$` {
			out.write_u8((*value)[at])
			at++
			continue
		}
		at++
		braced := at < value.len && (*value)[at] == `{`
		if braced {
			at++
		}
		start := at
		if braced {
			for at < value.len && (*value)[at] != `}` {
				at++
			}
		} else {
			for at < value.len {
				ch := utf8.get_rune(*value, at)
				if !word_char(ch) && ch != `.` {
					break
				}
				at += utf8_char_len((*value)[at])
			}
		}
		name := value[start..at]
		key := property_key(&name)
		if name != '' && key in properties {
			out.write_string(properties[key].clone())
		} else {
			out.write_u8(`$`)
			if braced {
				out.write_u8(`{`)
			}
			out.write_string(name.clone())
			if braced {
				out.write_u8(`}`)
			}
		}
		if braced && at < value.len {
			at++
		}
	}
	return out.str()
}
