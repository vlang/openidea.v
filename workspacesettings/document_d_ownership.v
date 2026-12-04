module workspacesettings

import coresettings
import encoding.utf8
import math
import toml
import x.json2

fn parse_layer(text &string) !json2.Any {
	if !utf8.validate_str(*text) { return error('invalid UTF-8 in TOML') }
	doc := toml.parse_text(text.clone()) or { return err }
	value := doc.to_any()
	return toml_json(&value)
}

fn toml_json(value &toml.Any) json2.Any {
	return match value {
		map[string]toml.Any {
			mut object := map[string]json2.Any{}
			for k, v in value { put_json(mut object, k.clone(), toml_json(&v)) }
			json2.Any(object)
		}
		[]toml.Any {
			mut out := []json2.Any{}
			for v in value { out << toml_json(&v) }
			json2.Any(out)
		}
		string { json2.Any(value.clone()) }
		bool { json2.Any(bool(value)) }
		int { json2.Any(i64(value)) }
		i64 { json2.Any(i64(value)) }
		u64 { json2.Any(u64(value)) }
		f32 {
			if math.is_inf(f64(value), 0) || math.is_nan(f64(value)) {
				json2.Any(json2.Null{})
			} else {
				json2.Any(f64(value))
			}
		}
		f64 {
			if math.is_inf(f64(value), 0) || math.is_nan(f64(value)) {
				json2.Any(json2.Null{})
			} else {
				json2.Any(f64(value))
			}
		}
		toml.Date { datetime_json(value.str()) }
		toml.Time { datetime_json(value.str()) }
		toml.DateTime { datetime_json(value.str()) }
		else { json2.Any(json2.Null{}) }
	}
}

// toml_datetime's serde implementation serializes a one-field private struct,
// not a JSON string. Retaining it prevents datetime tokens satisfying string
// settings and preserves unknown plugin settings in global_layer().
fn datetime_json(text string) json2.Any {
	mut value := map[string]json2.Any{}
	put_json(mut value, '\$__toml_private_datetime', json2.Any(text))
	return json2.Any(value)
}

fn toml_key(key &string) string {
	if key.len > 0 {
		mut bare := true
		for c in key.bytes() {
			if !(c >= `a` && c <= `z`) && !(c >= `A` && c <= `Z`) && !(c >= `0` && c <= `9`) && c !in [
				`_`,
				`-`,
			] {
				bare = false
				break
			}
		}
		if bare { return key.clone() }
	}
	return json2.encode(key.clone())
}

fn toml_path(path &[]string) string {
	mut parts := []string{}
	for key in *path { parts << toml_key(&key) }
	return parts.join('.')
}

fn json_to_toml(value &json2.Any) !string {
	return match value {
		json2.Null { return invalid('null is not allowed inside a settings value') }
		string { json2.encode(value.clone()) }
		bool { bool(value).str() }
		int { int(value).str() }
		i8 { i8(value).str() }
		i16 { i16(value).str() }
		i32 { i32(value).str() }
		i64 { i64(value).str() }
		u8 { u8(value).str() }
		u16 { u16(value).str() }
		u32 { u32(value).str() }
		u64 {
			if u64(value) <= u64(9223372036854775807) {
				u64(value).str()
			} else {
				f64(u64(value)).str()
			}
		}
		f32 { f64(value).str() }
		f64 { f64(value).str() }
		[]json2.Any {
			mut parts := []string{}
			for child in value { parts << json_to_toml(&child)! }
			'[' + parts.join(', ') + ']'
		}
		map[string]json2.Any {
			mut parts := []string{}
			mut keys := value.keys()
			keys.sort()
			for key in keys {
				child := member(value, &key)
				if child is json2.Null { continue }
				parts << toml_key(&key) + ' = ' + json_to_toml(&child)!
			}
			if parts.len == 0 { '{}' } else { '{ ' + parts.join(', ') + ' }' }
		}
		else { return invalid('unsupported settings number') }
	}
}

enum NodeKind {
	entry
	table
	array_table
}

struct DocNode {
	kind        NodeKind
	path        []string
	context     []string
	start       int
	end         int
	value_start int
	value_end   int
}

// This scanner only locates already validated TOML tokens. The native TOML
// parser handles grammar; byte spans retain every untouched comment and space.
fn value_end(text &string, start int, inline bool) int {
	mut i := start
	mut quote := u8(0)
	mut triple := false
	mut square := 0
	mut curly := 0
	mut comment := false
	mut last := start
	for i < text.len {
		c := (*text)[i]
		if comment {
			if c == `\n` {
				comment = false
				if square == 0 && curly == 0 { return last }
			}
			i++
			continue
		}
		if quote != 0 {
			if quote == `"` && c == `\\` {
				i += if i + 1 < text.len { 2 } else { 1 }
				last = i
				continue
			}
			if c == quote {
				if !triple {
					quote = 0
					i++
					last = i
					continue
				}
				if i + 2 < text.len && (*text)[i + 1] == quote && (*text)[i + 2] == quote {
					i += 3
					for i < text.len && (*text)[i] == quote { i++ }
					quote = 0
					triple = false
					last = i
					continue
				}
			}
			i++
			last = i
			continue
		}
		if c in [`"`, `'`] {
			quote = c
			triple = i + 2 < text.len && (*text)[i + 1] == c && (*text)[i + 2] == c
			i += if triple { 3 } else { 1 }
			last = i
			continue
		}
		if c == `#` {
			comment = true
			i++
			continue
		}
		if square == 0 && curly == 0 && ((inline && c in [`,`, `}`]) || c == `\n` || c == `\r`) {
			return last
		}
		if c == `[` { square++ }
		if c == `]` { square-- }
		if c == `{` { curly++ }
		if c == `}` { curly-- }
		i++
		if c !in [` `, `\t`, `\r`, `\n`] { last = i }
	}
	return last
}

fn equal_position(text &string, start int, limit int) int {
	mut quote := u8(0)
	mut escape := false
	for i in start .. limit {
		c := (*text)[i]
		if escape {
			escape = false
			continue
		}
		if quote != 0 {
			if quote == `"` && c == `\\` {
				escape = true
			} else if c == quote {
				quote = 0
			}
			continue
		}
		if c in [`"`, `'`] {
			quote = c
		} else if c == `=` {
			return i
		}
	}
	return -1
}

fn key_parts(text &string) ![]string {
	mut parts := []string{}
	mut start := 0
	mut quote := u8(0)
	mut escaped := false
	for i := 0; i <= text.len; i++ {
		c := if i < text.len { (*text)[i] } else { u8(`.`) }
		if escaped {
			escaped = false
			continue
		}
		if quote != 0 {
			if quote == `"` && c == `\\` {
				escaped = true
			} else if c == quote {
				quote = 0
			}
			continue
		}
		if c in [`"`, `'`] {
			quote = c
			continue
		}
		if c == `.` {
			part := (*text)[start..i].trim_space()
			if part.starts_with('"') {
				// Basic TOML keys also allow \UXXXXXXXX (and TOML 1.1 escapes),
				// so a JSON string decoder cannot substitute for this grammar.
				document := toml.parse_text(part + ' = 0\n') or { return err }
				decoded := document.to_any()
				if decoded is map[string]toml.Any {
					for key, _ in decoded { parts << key.clone() }
				} else {
					return error('invalid quoted TOML key')
				}
			} else if part.starts_with("'") {
				parts << part[1..part.len - 1].clone()
			} else {
				parts << part.clone()
			}
			start = i + 1
		}
	}
	return parts
}

fn document_nodes(text &string) ![]DocNode {
	mut nodes := []DocNode{}
	mut table := []string{}
	mut pos := 0
	for pos < text.len {
		start := pos
		mut first := pos
		for first < text.len && (*text)[first] in [` `, `\t`, `\r`] { first++ }
		if first >= text.len { break }
		if (*text)[first] in [`#`, `\n`] {
			for pos < text.len && (*text)[pos] != `\n` { pos++ }
			if pos < text.len { pos++ }
			continue
		}
		if (*text)[first] == `[` {
			array := first + 1 < text.len && (*text)[first + 1] == `[`
			width := if array { 2 } else { 1 }
			mut close := first + width
			mut quote := u8(0)
			mut escaped := false
			for close < text.len {
				c := (*text)[close]
				if escaped {
					escaped = false
					close++
					continue
				}
				if quote != 0 {
					if c == `\\` && quote == `"` {
						escaped = true
					} else if c == quote {
						quote = 0
					}
				} else if c in [`"`, `'`] {
					quote = c
				} else if c == `]` {
					break
				}
				close++
			}
			key := (*text)[first + width..close].clone()
			table = key_parts(&key)!
			pos = close + width
			for pos < text.len && (*text)[pos] != `\n` { pos++ }
			if pos < text.len { pos++ }
			nodes << DocNode{ kind: if array { .array_table } else { .table }, path: table.clone(), start: start, end: pos }
			continue
		}
		equal := equal_position(text, first, text.len)
		if equal < 0 { return error('TOML assignment missing equals') }
		key := (*text)[first..equal].trim_space()
		mut path := table.clone()
		path << key_parts(&key)!
		mut begin := equal + 1
		for begin < text.len && (*text)[begin] in [` `, `\t`] { begin++ }
		end := value_end(text, begin, false)
		pos = end
		for pos < text.len && (*text)[pos] != `\n` { pos++ }
		if pos < text.len { pos++ }
		nodes << DocNode{ kind: .entry, path: path, context: table.clone(), start: start, end: pos, value_start: begin, value_end: end }
	}
	return nodes
}

fn replace_span(text &string, start int, end int, replacement &string) string {
	return (*text)[..start] + *replacement + (*text)[end..]
}

fn inline_nodes(text &string) ![]DocNode {
	mut nodes := []DocNode{}
	mut pos := 1
	for pos < text.len - 1 {
		for pos < text.len - 1 && (*text)[pos] in [` `, `\t`, `\r`, `\n`, `,`] { pos++ }
		if pos >= text.len - 1 { break }
		start := pos
		equal := equal_position(text, pos, text.len - 1)
		if equal < 0 { return error('invalid inline TOML key') }
		key := (*text)[start..equal].trim_space()
		path := key_parts(&key)!
		mut begin := equal + 1
		for begin < text.len && (*text)[begin] in [` `, `\t`] { begin++ }
		end := value_end(text, begin, true)
		nodes << DocNode{ path: path, start: start, end: end, value_start: begin, value_end: end }
		pos = end
	}
	return nodes
}

fn edit_inline(text &string, path &[]string, value &json2.Any) !string {
	nodes := inline_nodes(text)!
	remove := value is json2.Null
	for index, node in nodes {
		if node.path == *path {
			if remove {
				start := if index > 0 { nodes[index - 1].value_end } else { node.start }
				end := if index == 0 && nodes.len > 1 { nodes[1].start } else { node.value_end }
				empty := ''
				return replace_span(text, start, end, &empty)
			}
			replacement := json_to_toml(value)!
			return replace_span(text, node.value_start, node.value_end, &replacement)
		}
		if starts_path(path, &node.path) && node.path.len < path.len {
			rest := (*path)[node.path.len..].clone()
			old := (*text)[node.value_start..node.value_end].clone()
			if old.starts_with('{') {
				replacement := edit_inline(&old, &rest, value)!
				return replace_span(text, node.value_start, node.value_end, &replacement)
			}
			if remove { return text.clone() }
			empty := json2.Any(map[string]json2.Any{})
			replacement_value := changed_json(&empty, &rest, value, false)
			replacement := json_to_toml(&replacement_value)!
			return replace_span(text, node.value_start, node.value_end, &replacement)
		}
	}
	// Dotted inline entries represent logical parent tables. Removing/replacing
	// that parent must remove every dotted descendant before adding its value.
	mut descendant_paths := [][]string{}
	for node in nodes {
		if node.path.len > path.len && starts_path(&node.path, path) {
			descendant_paths << node.path.clone()
		}
	}
	if descendant_paths.len > 0 {
		mut reduced := text.clone()
		null := json2.Any(json2.Null{})
		for descendant in descendant_paths { reduced = edit_inline(&reduced, &descendant, &null)! }
		if remove { return reduced }
		return edit_inline(&reduced, path, value)
	}
	if remove { return text.clone() }
	assignment := toml_path(path) + ' = ' + json_to_toml(value)!
	if nodes.len == 0 { return '{ ' + assignment + ' }' }
	end := nodes[nodes.len - 1].value_end
	insertion := ', ' + assignment
	return replace_span(text, end, end, &insertion)
}

fn table_body(value &json2.Any) !string {
	if value !is map[string]json2.Any { return error('expected object for TOML table') }
	mut keys := value.keys()
	keys.sort()
	mut text := ''
	for key in keys {
		child := member(value, &key)
		if child is json2.Null { continue }
		text += toml_key(&key) + ' = ' + json_to_toml(&child)! + '\n'
	}
	return text
}

fn set_in_document(text &string, segments &[]string, value &json2.Any, map_entry bool) !string {
	if segments.len == 0 { return text.clone() }
	nodes := document_nodes(text)!
	remove := value is json2.Null
	for node in nodes {
		if node.kind == .array_table && node.path.len < segments.len && starts_path(segments, &node.path) {
			if remove { return text.clone() }
			null := json2.Any(json2.Null{})
			reduced := set_in_document(text, &node.path, &null, false)!
			return set_in_document(&reduced, segments, value, map_entry)
		}
		if node.kind != .entry { continue }
		if node.path == *segments {
			if remove {
				empty := ''
				return replace_span(text, node.start, node.end, &empty)
			}
			replacement := json_to_toml(value)!
			return replace_span(text, node.value_start, node.value_end, &replacement)
		}
		if starts_path(segments, &node.path) && node.path.len < segments.len {
			old := (*text)[node.value_start..node.value_end].clone()
			if old.starts_with('{') {
				rest := (*segments)[node.path.len..].clone()
				replacement := edit_inline(&old, &rest, value)!
				return replace_span(text, node.value_start, node.value_end, &replacement)
			}
			if remove { return text.clone() }
			// A scalar ancestor becomes the implicit table required by the key.
			empty := ''
			reduced := replace_span(text, node.start, node.end, &empty)
			return set_in_document(&reduced, segments, value, map_entry)
		}
	}
	// Removing/replacing a table consumes only its own nodes. Sibling tables and
	// comments outside those token ranges survive byte-for-byte.
	mut descendants := []DocNode{}
	for node in nodes { if starts_path(&node.path, segments) { descendants << node } }
	if descendants.len > 0 {
		mut reduced := text.clone()
		empty := ''
		position := descendants[0].start
		for i := descendants.len - 1; i >= 0; i-- {
			start := descendants[i].start
			end := descendants[i].end
			reduced = replace_span(&reduced, start, end, &empty)
		}
		if remove { return reduced }
		if map_entry && value is map[string]json2.Any {
			replacement := '[' + toml_path(segments) + ']\n' + table_body(value)!
			return replace_span(&reduced, position, position, &replacement)
		}
		return set_in_document(&reduced, segments, value, map_entry)
	}
	if remove { return text.clone() }
	if map_entry && value is map[string]json2.Any {
		prefix := if text.len == 0 {
			''
		} else if text.ends_with('\n\n') {
			''
		} else if text.ends_with('\n') {
			'\n'
		} else {
			'\n\n'
		}
		return *text + prefix + '[' + toml_path(segments) + ']\n' + table_body(value)!
	}
	parents := (*segments)[..segments.len - 1].clone()
	last := (*segments)[segments.len - 1].clone()
	line := toml_key(&last) + ' = ' + json_to_toml(value)! + '\n'
	mut found := parents.len == 0
	mut at := text.len
	for node in nodes {
		if node.kind != .entry {
			if found {
				at = node.start
				break
			}
			if node.path == parents {
				found = true
				at = node.end
			}
		} else if found {
			at = node.end
		}
	}
	if found {
		separator := if at > 0 && (*text)[at - 1] != `\n` { '\n' } else { '' }
		insert := separator + line
		return replace_span(text, at, at, &insert)
	}
	// Dotted assignments create implicit tables that cannot subsequently be
	// declared with a bracket header. Keep their existing dotted representation.
	mut dotted_context := []string{}
	mut dotted_end := -1
	for node in nodes {
		if node.kind == .entry && node.context.len < parents.len && starts_path(&parents, &node.context) && starts_path(&node.path, &parents) {
			dotted_context = node.context.clone()
			dotted_end = node.end
		}
	}
	if dotted_end >= 0 {
		relative := (*segments)[dotted_context.len..].clone()
		assignment := toml_path(&relative) + ' = ' + json_to_toml(value)! + '\n'
		separator := if dotted_end > 0 && (*text)[dotted_end - 1] != `\n` { '\n' } else { '' }
		insert := separator + assignment
		return replace_span(text, dotted_end, dotted_end, &insert)
	}
	prefix := if text.len == 0 {
		''
	} else if text.ends_with('\n\n') {
		''
	} else if text.ends_with('\n') {
		'\n'
	} else {
		'\n\n'
	}
	return *text + prefix + '[' + toml_path(&parents) + ']\n' + line
}

fn decode_bundle(text &string) !SettingsBundle {
	value := coresettings.j_decode(text.clone())!
	if value !is map[string]json2.Any { return error('expected bundle object') }
	validate_bundle_fields(text)!
	for key in ['format', 'version', 'settings'] {
		if key !in value { return error('missing field ${key}') }
	}
	format_key := 'format'
	version_key := 'version'
	settings_key := 'settings'
	storage_key := 'storage'
	format_value := member(value, &format_key)
	version_value := member(value, &version_key)
	settings_value := member(value, &settings_key)
	format := coresettings.decode_string(&format_value) or { return err }
	version := coresettings.decode_u32(&version_value) or { return err }
	settings := coresettings.decode_string(&settings_value) or { return err }
	mut storage := map[string]string{}
	if 'storage' in value {
		items := member(value, &storage_key)
		if items !is map[string]json2.Any { return error('expected storage map') }
		for key, item in items { storage[key.clone()] = coresettings.decode_string(&item)! }
	}
	return SettingsBundle{ format: format, version: version, settings: settings, storage: storage }
}

fn validate_bundle_fields(text &string) ! {
	mut depth := 0
	mut quoted := false
	mut escaped := false
	mut key_expected := false
	mut key_start := -1
	mut seen := []string{}
	for i, c in text.bytes() {
		if escaped {
			escaped = false
			continue
		}
		if quoted {
			if c == `\\` {
				escaped = true
			} else if c == `"` {
				quoted = false
				if key_start >= 0 {
					encoded := (*text)[key_start..i + 1].clone()
					decoded := coresettings.j_decode(encoded) or { return err }
					if decoded is string {
						if decoded in ['format', 'version', 'settings', 'storage'] {
							if decoded in seen { return error('duplicate field ${decoded}') }
							seen << decoded.clone()
						}
					}
					key_start = -1
					key_expected = false
				}
			}
			continue
		}
		if c == `"` {
			quoted = true
			if depth == 1 && key_expected { key_start = i }
		} else if c in [`{`, `[`] {
			depth++
			if depth == 1 { key_expected = true }
		} else if c in [`}`, `]`] {
			depth--
		} else if c == `,` && depth == 1 {
			key_expected = true
		}
	}
}

fn pretty_json(value &json2.Any, depth int) string {
	indent := '  '.repeat(depth)
	child_indent := '  '.repeat(depth + 1)
	if value is map[string]json2.Any {
		if value.len == 0 { return '{}' }
		mut keys := value.keys()
		keys.sort()
		if depth == 0 && 'format' in value && 'version' in value && 'settings' in value && 'storage' in value {
			keys = ['format', 'version', 'settings', 'storage']
		}
		mut lines := []string{}
		for key in keys {
			child := member(value, &key)
			lines << child_indent + json2.encode(key.clone()) + ': ' + pretty_json(&child, depth + 1)
		}
		return '{\n' + lines.join(',\n') + '\n' + indent + '}'
	}
	if value is []json2.Any {
		if value.len == 0 { return '[]' }
		mut lines := []string{}
		for item in value { lines << child_indent + pretty_json(&item, depth + 1) }
		return '[\n' + lines.join(',\n') + '\n' + indent + ']'
	}
	return coresettings.j_encode(value)
}
