module jdtls

import os
import encoding.utf8
import x.json2

fn is_absolute(path &string) bool {
	return path.starts_with('/') || path.starts_with('\\') || (path.len > 2 && (*path)[1] == `:` && (*path)[2] in [
		`/`,
		`\\`,
	])
}

fn normalize_path(path &string) string {
	replaced := path.replace('\\', '/')
	mut parts := []string{}
	for part in replaced.split('/') {
		if part == '' || part == '.' { continue }
		parts << part.clone()
	}
	joined := parts.join('/')
	if replaced.starts_with('//') { return '//${joined}' }
	if replaced.starts_with('/') { return '/${joined}' }
	return if joined == '' { '.' } else { joined.clone() }
}

fn path_join(root &string, child &string) string {
	if is_absolute(child) { return normalize_path(child) }
	joined := '${root.trim_right('/\\')}/${*child}'
	return normalize_path(&joined)
}

fn strip_path_prefix(path &string, root &string) ?string {
	p := normalize_path(path)
	r := normalize_path(root)
	if p == r { return '' }
	prefix := if r == '/' { '/' } else { '${r}/' }
	if p.starts_with(prefix) { return p[prefix.len..].clone() }
	return none
}

fn path_parent(path &string) ?string {
	p := normalize_path(path)
	if p == '/' || p == '.' || (p.len == 2 && p[1] == `:`) { return none }
	index := p.last_index('/') or { return none }
	return if index == 0 { '/' } else { p[..index].clone() }
}

fn path_name(path &string) string {
	p := normalize_path(path)
	return p.all_after_last('/').clone()
}

fn percent_decode(value &string) ?string {
	mut bytes := []u8{}
	mut i := 0
	for i < value.len {
		if (*value)[i] == `%` && i + 2 < value.len {
			a := hex_digit((*value)[i + 1])
			b := hex_digit((*value)[i + 2])
			if a >= 0 && b >= 0 {
				bytes << u8(a * 16 + b)
				i += 3
				continue
			}
		}
		bytes << (*value)[i]
		i++
	}
	text := bytes.bytestr()
	if !utf8.validate_str(text) { return none }
	return text.clone()
}

fn hex_digit(b u8) int {
	return if b >= `0` && b <= `9` {
		int(b - `0`)
	} else if b >= `a` && b <= `f` {
		int(b - `a` + 10)
	} else if b >= `A` && b <= `F` {
		int(b - `A` + 10)
	} else {
		-1
	}
}

pub fn project_path(uri &string) ?string {
	mut normalized := uri.clone()
	if uri.starts_with('file:') && !uri[5..].starts_with('//') { normalized = 'file://${uri[5..]}' }
	if !normalized.starts_with('file://') && !normalized.starts_with('FILE://') { return none }
	rest := normalized[7..]
	separator := rest.index('/') or { return none }
	host := rest[..separator]
	local := host == '' || host.to_lower() == 'localhost'
	mut path := rest[separator..].clone()
	for marker in ['?', '#'] { if i := path.index(marker) { path = path[..i].clone() } }
	decoded := percent_decode(&path) or { return none }
	$if windows {
		if !local {
			decoded_host := percent_decode(&host) or { return none }
			return '\\\\${decoded_host}${decoded.replace('/', '\\')}'
		}
		trimmed := if decoded.len > 2 && decoded[0] == `/` && decoded[2] == `:` {
			decoded[1..].clone()
		} else {
			decoded.clone()
		}
		mut result := trimmed.replace('/', '\\')
		if result.len > 1 && result[1] == `:` { result = result[..1].to_upper() + result[1..] }
		return result
	} $else {
		if !local { return none }
		return decoded.clone()
	}
}

pub fn path_to_uri(path &string) string {
	mut value := path.clone()
	$if windows {
		value = value.replace('\\', '/')
	}
	mut out := 'file://'
	$if windows {
		if value.starts_with('//') {
			value = value[2..].clone()
		} else if !value.starts_with('/') {
			out += '/'
		}
	} $else {
		if !value.starts_with('/') { out += '/' }
	}
	hex := '0123456789ABCDEF'
	for b in value.bytes() {
		if b < 32 || b >= 127 || b in [` `, `"`, `#`, `%`, `<`, `>`, `?`, `[`, `\\`, `]`, `^`,
			96, `{`, `|`, `}`] {
			out += '%${hex[int(b >> 4)].ascii_str()}${hex[int(b & 15)].ascii_str()}'
		} else {
			out += b.ascii_str()
		}
	}
	return out
}

pub fn launch_path(path &string) string {
	mut ancestor := path.clone()
	mut resolved := path.clone()
	for {
		if os.exists(ancestor) {
			real := os.real_path(ancestor)
			if suffix := strip_path_prefix(path, &ancestor) { resolved = path_join(&real, &suffix) }
			break
		}
		ancestor = path_parent(&ancestor) or { break }
	}
	mut result := normalize_path(&resolved)
	if result.len > 1 && result[1] == `:` { result = result[..1].to_lower() + result[1..] }
	return result
}

pub fn parse_classpaths(value &json2.Any) JavaClasspath {
	mut root := ?string(none)
	if item := get_json(value, 'projectRoot') {
		if text := as_string(&item) { root = project_path(&text) or { text.clone() } }
	}
	classes := get_json(value, 'classpaths') or { json2.Any(json2.Null{}) }
	modules := get_json(value, 'modulepaths') or { json2.Any(json2.Null{}) }
	return JavaClasspath{ project_root: root, class_paths: json_strings(&classes), module_paths: json_strings(&modules) }
}

pub fn missing_outputs(cp &JavaClasspath, project_root &string) []string {
	mut out := []string{}
	mut paths := cp.class_paths.clone()
	paths << cp.module_paths.clone()
	for path in paths {
		if strip_path_prefix(&path, project_root) != none && os.file_ext(path) == '' && !os.exists(path) {
			out << path.clone()
		}
	}
	return out
}

pub fn parse_port(value &json2.Any) ?u16 {
	mut number := i64(-1)
	if integer := as_i64(value) {
		number = integer
	} else if text := as_string(value) {
		trimmed := text.trim_space()
		if trimmed == '' || trimmed.starts_with('-') { return none }
		parsed := trimmed.parse_uint(10, 64) or { return none }
		if parsed > 65535 { return none }
		return u16(parsed)
	}
	if number < 0 || number > 65535 { return none }
	return u16(number)
}

pub fn parse_vm_location(value &json2.Any) ?string {
	item := get_json(value, 'org.eclipse.jdt.ls.core.vm.location') or { return none }
	text := as_string(&item) or { return none }
	if text == '' { return none }
	return text.clone()
}
