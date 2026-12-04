module pluginuipoints

import os
import encoding.utf8

// Asset validation and WHATWG URL decoding belong to unselected sibling/external
// engines. Adapters receive borrowed data and return owned exact results. Their
// defaults fail explicitly and never accept unvalidated HTML or SVG.
pub struct Services {
pub:
	web_files     fn (&Package, &string, &string) ![]string = missing_web_files
	read_icon     fn (&Package, &string, int) !string       = missing_read_icon
	parse_url     fn (&string) !ParsedUrl                   = missing_parse_url
	validate_glob fn (&string) ! = missing_validate_glob
}

pub struct ParsedUrl implements IClone {
pub:
	scheme string
	// Canonical WHATWG host; IPv6 is unbracketed for net:<host> matching.
	host         ?string
	loopback     bool
	username     string
	has_password bool
	path         string
	has_query    bool
	has_fragment bool
	ascii_origin string
}

fn missing_web_files(_ &Package, _ &string, _ &string) ![]string {
	return error('unavailable import: plugins::web::web_files')
}

fn missing_read_icon(_ &Package, _ &string, _ int) !string {
	return error('unavailable import: plugins::icons::read_icon (sanitized SVG)')
}

fn missing_parse_url(_ &string) !ParsedUrl {
	return error('unavailable import: url::Url::parse (WHATWG URL, IDNA, canonical origin)')
}

fn missing_validate_glob(_ &string) ! {
	return error('unavailable import: globset::Glob::new')
}

pub fn (pkg &Package) needs_api(what string, minor u64) ! {
	mut older := pkg.legacy
	for admitted in pkg.admitted_api_minors {
		if admitted < minor { older = true }
	}
	if older {
		return error('${what} is new in plugin API 1.${minor}: set engines.openidea to "^1.${minor}"')
	}
}

// Native counterpart of Package::read_text. All path components stay inside the
// package, including existing symlink ancestors, and the text must be valid UTF-8.
pub fn (pkg &Package) read_text(path &string) !string {
	mut relative := path.clone()
	$if windows {
		relative = relative.replace('\\', '/')
	}
	if relative.len == 0 || os.is_abs_path(relative) || relative.contains('\x00') || relative == '.' || relative.starts_with('./') {
		return error('invalid package path ${*path}: must be relative inside the plugin')
	}
	for part in relative.split('/') {
		if part == '..' { return error('package path escapes package: ${*path}') }
	}
	if pkg.dir.len == 0 { return error('plugin directory: no such file') }
	root := os.real_path(pkg.dir)
	joined := os.join_path(root, *path)
	if !os.is_file(joined) { return error('${*path}: no such file') }
	actual := os.real_path(joined)
	if actual != root && !actual.starts_with(root.trim_right(os.path_separator) + os.path_separator) {
		return error('package path escapes package: ${*path}')
	}
	if os.file_size(actual) > 8 << 20 { return error('${*path}: larger than 8 MiB') }
	data := os.read_bytes(actual) or { return err }
	if !utf8.validate_str(data.clone().bytestr()) { return error('${*path}: invalid UTF-8') }
	return data.bytestr()
}

pub fn validate_item_id(id &string, what string) ! {
	if id.len == 0 || id.len > 64 || !(ascii_lower((*id)[0]) || (*id)[0].is_digit()) {
		return error('invalid ${what} ${*id}: use a-z, 0-9, ., -, _, starting with a letter or digit (max 64)')
	}
	for c in id.bytes() {
		if !(ascii_lower(c) || c.is_digit() || c in [`-`, `_`, `.`]) {
			return error('invalid ${what} ${*id}: use a-z, 0-9, ., -, _, starting with a letter or digit (max 64)')
		}
	}
}

fn has_capability(pkg &Package, capability string) bool {
	return capability in pkg.capabilities
}

fn net_covers(pkg &Package, host &string) bool {
	h := host.trim_right('.').to_lower()
	for capability in pkg.capabilities {
		if !capability.starts_with('net:') { continue }
		pattern := capability[4..].to_lower()
		if pattern == 'ask' || pattern.starts_with('setting:') { continue }
		if pattern == h { return true }
		if pattern.starts_with('*.') {
			suffix := pattern[2..]
			if h.len > suffix.len + 1 && h.ends_with('.' + suffix) { return true }
		}
	}
	return false
}

fn ascii_lower(c u8) bool { return c >= `a` && c <= `z` }

fn ascii_upper(c u8) bool { return c >= `A` && c <= `Z` }

fn is_control(r rune) bool { return r < 0x20 || (r >= 0x7f && r <= 0x9f) }

fn rust_whitespace(r rune) bool {
	return (r >= 9 && r <= 13) || r in [rune(0x20), 0x85, 0xa0, 0x1680, 0x2028, 0x2029, 0x202f,
		0x205f, 0x3000] || (r >= 0x2000 && r <= 0x200a)
}

fn rust_trim(s &string) string {
	runes := s.runes()
	mut a := 0
	mut b := runes.len
	for a < b && rust_whitespace(runes[a]) { a++ }
	for b > a && rust_whitespace(runes[b - 1]) { b-- }
	return runes[a..b].string()
}

fn rust_trim_end(s &string) string {
	runes := s.runes()
	mut end := runes.len
	for end > 0 && rust_whitespace(runes[end - 1]) { end-- }
	return runes[..end].string()
}
