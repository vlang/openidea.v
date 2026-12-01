module languagemarkers

import os
import strings
import toml
import x.json2

// Rust Path strips interior "." components and repeated separators. Preserve
// ".." during prefix comparison because a symlink can change its meaning.
fn path_components(path &string) []string {
	$if windows {
		parts := path.split_any('/\\')
		return parts.filter(it != '' && it != '.')
	} $else {
		return path.split('/').filter(it != '' && it != '.')
	}
}

fn within(path &string, root &string) bool {
	if os.is_abs_path(*path) != os.is_abs_path(*root) {
		return false
	}
	components := path_components(path)
	base := path_components(root)
	return components.len >= base.len && components[..base.len] == base
}

pub fn parent(path &string) string {
	$if windows {
		cleaned := path.trim_right('/\\')
		if cleaned.len == 2 && cleaned[1] == `:` && os.is_abs_path(*path) {
			return cleaned + os.path_separator
		}
		directory := os.dir(cleaned)
		if directory.len == 2 && directory[1] == `:` && os.is_abs_path(*path) {
			return directory + os.path_separator
		}
		return directory
	}
	cleaned := path.trim_right('/')
	if cleaned == '' && os.is_abs_path(*path) {
		return '/'
	}
	if separator := cleaned.last_index('/') {
		return if separator == 0 { '/' } else { cleaned[..separator] }
	}
	return '.'
}

pub fn project_spelling(path &string, project ?string) string {
	if root := project {
		if !within(path, &root) && os.exists(*path) {
			canonical := os.real_path(*path)
			if within(&canonical, &root) {
				return canonical
			}
		}
	}
	return path.clone()
}

// marked_root finds the outermost marked ancestor within the project boundary.
pub fn marked_root(project ?string, path &string, markers &[]string) ?string {
	bounded := project != none
	root := project or { '' }
	mut dir := if os.is_dir(*path) { path.clone() } else { parent(path) }
	mut best := ?string(none)
	for {
		if bounded && !within(&dir, &root) {
			break
		}
		for marker in markers {
			if has_marker(&dir, marker) {
				best = dir.clone()
				break
			}
		}
		next := parent(&dir)
		if next == dir {
			break
		}
		dir = next
	}
	return best
}

fn has_marker(dir &string, marker &string) bool {
	if separator := marker.index('#') {
		return has_content_marker(dir, marker, separator)
	}
	if separator := marker.index('*') {
		return has_glob_marker(dir, marker, separator)
	}
	return os.exists(marker_path(dir, marker))
}

fn marker_path(dir &string, marker &string) string {
	// Rust Path::join lets an absolute marker replace the directory.
	if os.is_abs_path(*marker) {
		return marker.clone()
	}
	return os.join_path(*dir, *marker)
}

fn has_content_marker(dir &string, marker &string, hash int) bool {
	name := (*marker)[..hash]
	path := marker_path(dir, &name)
	key := (*marker)[hash + 1..].split('.')
	if name.ends_with('.json') {
		return json_marker(&path, &key, 0) == .enabled
	}
	return has_toml_marker(&path, &key)
}

fn has_toml_marker(path &string, key &[]string) bool {
	text := os.read_file(*path) or { return false }
	doc := toml.parse_text(text) or { return false }
	value := doc.to_any()
	return has_toml_table(&value, key, 0)
}

fn has_glob_marker(dir &string, marker &string, star int) bool {
	prefix := (*marker)[..star]
	suffix := (*marker)[star + 1..]
	entries := os.ls(*dir) or { return false }
	for entry in entries {
		if matches_marker_name(&entry, &prefix, &suffix) {
			return true
		}
	}
	return false
}

fn matches_marker_name(name &string, prefix &string, suffix &string) bool {
	return name.len >= prefix.len + suffix.len && name.starts_with(*prefix)
		&& name.ends_with(*suffix)
}

pub fn is_marker_path(path &string, marker &string) bool {
	name := marker.all_before('#')
	if star := name.index('*') {
		base := os.base(*path)
		prefix := name[..star]
		suffix := name[star + 1..]
		return matches_marker_name(&base, &prefix, &suffix)
	}
	if os.is_abs_path(name) {
		return *path == name
	}
	marker_parts := path_components(&name)
	parts := path_components(path)
	return parts.len >= marker_parts.len && parts[parts.len - marker_parts.len..] == marker_parts
}

fn has_toml_table(value &toml.Any, key &[]string, at int) bool {
	if value !is map[string]toml.Any {
		return false
	}
	if at == key.len {
		return true
	}
	for name, item in value {
		if name == key[at] {
			return has_toml_table(&item, key, at + 1)
		}
	}
	return false
}

enum MarkerValue {
	missing
	disabled
	enabled
}

fn inspect_json_key(value &json2.Any, key &[]string, at int) MarkerValue {
	if at == key.len {
		if value is json2.Null || (value is bool && !value) {
			return .disabled
		}
		return .enabled
	}
	if value is map[string]json2.Any {
		for name, item in value {
			if name == key[at] {
				return inspect_json_key(&item, key, at + 1)
			}
		}
	}
	return .missing
}

fn local_bases(value &json2.Any) []string {
	if value is map[string]json2.Any {
		for key, item in value {
			if key != 'extends' {
				continue
			}
			if item is string {
				return [item.clone()]
			}
			if item is []json2.Any {
				mut paths := []string{cap: item.len}
				for entry in item {
					if entry is string {
						paths << entry.clone()
					}
				}
				return paths
			}
			break
		}
	}
	return []
}

fn json_marker(path &string, key &[]string, depth int) MarkerValue {
	text := os.read_file(*path) or { return .missing }
	value := json2.decode[json2.Any](strip_jsonc(&text)) or { return .missing }
	found := inspect_json_key(&value, key, 0)
	if found != .missing {
		return found
	}
	name := os.base(*path)
	if depth >= 8 || !(name.starts_with('tsconfig') || name.starts_with('jsconfig')) {
		return .missing
	}
	for base in local_bases(&value) {
		if !base.starts_with('./') && !base.starts_with('../') {
			continue
		}
		mut full := os.join_path(os.dir(*path), base)
		if !os.is_file(full) {
			full += '.json'
		}
		inherited := json_marker(&full, key, depth + 1)
		if inherited != .missing {
			return inherited
		}
	}
	return .missing
}

fn strip_jsonc(source &string) string {
	mut buffer := strings.new_builder(source.len)
	mut i := if source.starts_with('\ufeff') { 3 } else { 0 }
	mut quoted := false
	for i < source.len {
		c := (*source)[i]
		if quoted {
			buffer.write_u8(c)
			if c == `\\` && i + 1 < source.len {
				i++
				buffer.write_u8((*source)[i])
			} else if c == `"` {
				quoted = false
			}
		} else if c == `"` {
			quoted = true
			buffer.write_u8(c)
		} else if c == `/` && i + 1 < source.len && (*source)[i + 1] == `/` {
			i += 2
			for i < source.len && (*source)[i] != `\n` {
				i++
			}
			if i < source.len {
				buffer.write_u8(`\n`)
			}
		} else if c == `/` && i + 1 < source.len && (*source)[i + 1] == `*` {
			i += 2
			for i < source.len {
				if (*source)[i] == `*` && i + 1 < source.len && (*source)[i + 1] == `/` {
					i++
					break
				}
				if (*source)[i] == `\n` {
					buffer.write_u8(`\n`)
				}
				i++
			}
		} else {
			buffer.write_u8(c)
		}
		i++
	}
	text := buffer.str()
	mut output := strings.new_builder(text.len)
	quoted = false
	for i = 0; i < text.len; i++ {
		c := text[i]
		if quoted {
			if c == `\\` && i + 1 < text.len {
				output.write_u8(c)
				i++
				output.write_u8(text[i])
				continue
			}
			quoted = c != `"`
		} else if c == `"` {
			quoted = true
		} else if c == `,` {
			mut next := i + 1
			for next < text.len && text[next] in [` `, `\t`, `\r`, `\n`] {
				next++
			}
			if next < text.len && text[next] in [`}`, `]`] {
				continue
			}
		}
		output.write_u8(c)
	}
	return output.str()
}
