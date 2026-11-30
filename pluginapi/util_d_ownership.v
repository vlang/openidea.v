module pluginapi

import os
import sync.arc
import time
import net.urllib
import encoding.base64
import encoding.punycode

pub struct CancellationToken implements IClone, Drop {
	cancelled arc.Atomic[bool]
mut:
	parents []arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ cancelled: arc.new_atomic(false) }
}

pub fn (c &CancellationToken) clone() CancellationToken {
	mut parents := []arc.Atomic[bool]{}
	for index in 0 .. c.parents.len { parents << c.parents[index].clone() }
	return CancellationToken{ cancelled: c.cancelled.clone(), parents: parents }
}

pub fn (mut c CancellationToken) drop() {
	c.cancelled.drop()
	// Replacing the owned field releases its original ancestors in place and
	// leaves an empty array when an explicit drop is followed by scope cleanup.
	c.parents = []arc.Atomic[bool]{}
}

pub fn (c &CancellationToken) child_token() CancellationToken {
	mut parents := []arc.Atomic[bool]{}
	for index in 0 .. c.parents.len { parents << c.parents[index].clone() }
	parents << c.cancelled.clone()
	return CancellationToken{ cancelled: arc.new_atomic(false), parents: parents }
}

pub fn (c &CancellationToken) cancel() { c.cancelled.store(true) }

pub fn (c &CancellationToken) is_cancelled() bool {
	if c.cancelled.load() { return true }
	for index in 0 .. c.parents.len { if c.parents[index].load() { return true } }
	return false
}

fn now() i64 { return time.sys_mono_now() }

fn deadline(timeout time.Duration) i64 { return now() + i64(timeout) }

fn scope_equal(a &Scope, b &Scope) bool {
	return a.present == b.present && (!a.present || a.window == b.window)
}

fn compound(parts []string) string {
	mut out := ''
	for p in parts { out += '${p.len}:${p}' }
	return out
}

fn has_path_prefix(path &string, root &string) bool {
	p := path.replace('\\', '/').trim_right('/')
	r := root.replace('\\', '/').trim_right('/')
	return p == r || p.starts_with(r + '/')
}

fn canonical(path &string) !string {
	if !os.exists(path.clone()) { return not_found('${*path}: no such file') }
	return os.real_path(path.clone())
}

pub fn project_subdirectory(root &string, cwd &string) !string {
	if cwd.len > 4096 || cwd.contains('\x00') {
		return invalid('terminal directory ${*cwd}: invalid path')
	}
	if os.is_abs_path(cwd.clone()) {
		return invalid('terminal directory ${*cwd}: must be relative to the project')
	}
	base := canonical(root) or { return invalid('terminal directory ${*cwd}: project directory is gone') }
	joined := os.join_path(base.clone(), cwd.clone())
	path := canonical(&joined) or { return invalid('terminal directory ${*cwd}: no such directory') }
	if !has_path_prefix(&path, &base) {
		return invalid('terminal directory ${*cwd}: outside the project')
	}
	if !os.is_dir(path.clone()) { return invalid('terminal directory ${*cwd}: not a directory') }
	return path
}

fn resolve_new_in_root(root &string, path &string) !string {
	base := canonical(root) or { return err }
	joined := if os.is_abs_path(path.clone()) {
		path.clone()
	} else {
		os.join_path(base.clone(), path.clone())
	}
	mut current := joined.clone()
	mut suffix := []string{}
	for !os.exists(current.clone()) && !os.is_link(current.clone()) {
		suffix << os.file_name(current.clone())
		parent := os.dir(current.clone())
		if parent == current { return invalid('no existing parent for ${*path}') }
		current = parent
	}
	mut resolved := canonical(&current) or { return err }
	for i := suffix.len - 1; i >= 0; i-- { resolved = os.join_path(resolved, suffix[i].clone()) }
	resolved = os.abs_path(resolved)
	if !has_path_prefix(&resolved, &base) {
		return invalid('path is outside the project: ${*path}')
	}
	return resolved
}

pub fn check_write_path(path &string) ! {
	parent := os.dir(path.clone())
	if parent == '' || parent == *path { return invalid('no directory to put it in') }
	checked := resolve_new_in_root(&parent, path) or { return err }
	if checked != *path { return invalid('${*path}: file path changed before writing') }
}

fn validate_id(value &string, what &string) ! {
	if value.len == 0 || value.len > 128 { return invalid('${*what} must be 1-128 bytes') }
	for c in value.bytes() {
		if !((c >= `a` && c <= `z`) || (c >= `0` && c <= `9`) || c in [`-`, `_`, `.`]) {
			return invalid('invalid ${*what}: ${*value}')
		}
	}
}

fn validate_label(value &string, what &string, max int) ! {
	_ = what
	mut units := 0
	for c in value.runes() {
		if c < 32 || (c >= 127 && c <= 159) {
			return invalid('expected 1-${max} characters without controls')
		}
		units += if c > 0xffff { 2 } else { 1 }
	}
	if units == 0 || units > max { return invalid('expected 1-${max} characters without controls') }
}

fn string_boundary(text &string, index int) bool {
	return index == text.len || (index >= 0 && index < text.len && ((*text)[index] & 0xc0) != 0x80)
}

fn utf8_step(data &[]u8, i int) (int, bool, bool) {
	b := data[i]
	if b < 0x80 { return 1, true, false }
	n := if b >= 0xc2 && b <= 0xdf {
		2
	} else if b >= 0xe0 && b <= 0xef {
		3
	} else if b >= 0xf0 && b <= 0xf4 {
		4
	} else {
		0
	}
	if n == 0 { return 1, false, false }
	for j in 1 .. n {
		if i + j >= data.len { return data.len - i, false, true }
		c := data[i + j]
		if (c & 0xc0) != 0x80 || (j == 1 && ((b == 0xe0 && c < 0xa0) || (b == 0xed && c >= 0xa0) || (b == 0xf0 && c < 0x90) || (b == 0xf4 && c >= 0x90))) {
			return j, false, false
		}
	}
	return n, true, false
}

pub fn take_text(mut bytes []u8, requested int, eof bool) string {
	budget := clamp_int(requested, 1, max_pending)
	mut out := []u8{}
	mut used := 0
	for used < bytes.len {
		n, valid, partial := utf8_step(&bytes, used)
		if partial && !eof { break }
		width := if valid { n } else { 3 }
		if out.len > 0 && out.len + width > budget { break }
		if valid { out << bytes[used..used + n] } else { out << [u8(0xef), 0xbf, 0xbd] }
		used += n
		if out.len >= budget { break }
	}
	bytes.delete_many(0, used)
	return out.bytestr()
}

fn valid_utf8(bytes &[]u8) bool {
	mut i := 0
	for i < bytes.len {
		n, valid, _ := utf8_step(bytes, i)
		if !valid { return false }
		i += n
	}
	return true
}

fn lossy_utf8(bytes &[]u8) string {
	mut remaining_bytes := bytes.clone()
	mut out := ''
	for remaining_bytes.len > 0 { out += take_text(mut remaining_bytes, max_pending, true) }
	return out
}

fn clamp_int(value int, low int, high int) int {
	return if value < low {
		low
	} else if value > high {
		high
	} else {
		value
	}
}

fn saturating_add(a u64, b u64) u64 { return if a > ~u64(0) - b { ~u64(0) } else { a + b } }

pub fn without_credentials(url &string) string {
	at_scheme := url.index('://') or { return url.clone() }
	rest := url[at_scheme + 3..]
	end := rest.index('/') or { rest.len }
	if at := rest[..end].last_index('@') { return url[..at_scheme + 3] + rest[at + 1..] }
	return url.clone()
}

fn net_host(url &string) !string {
	parsed := urllib.parse(url.clone()) or { return invalid('invalid URL: ${err}') }
	if parsed.scheme !in ['http', 'https'] { return invalid('unsupported scheme ${parsed.scheme}') }
	mut host := parsed.hostname().trim_right('.').to_lower()
	mut labels := []string{}
	for label in host.split('.') {
		mut non_ascii := false
		for c in label.bytes() { if c >= 128 { non_ascii = true } }
		labels << if non_ascii {
			'xn--' + (punycode.encode(label.clone()) or { return invalid(err.msg()) })
		} else {
			label.clone()
		}
	}
	host = labels.join('.')
	if host.len == 0 || host.contains('*') { return invalid('URL must name one exact host') }
	return host
}

pub fn redirect_capability(from &string, to &string) !Capability {
	host := net_host(to) or { return err }
	kind := if to.starts_with('http:') && (from.starts_with('https:') || host !in [
		'localhost',
		'127.0.0.1',
		'::1',
	]) {
		CapabilityKind.net_http
	} else {
		CapabilityKind.net
	}
	return Capability{ kind: kind, host: host }
}

fn (c &Capability) name() string {
	return match c.kind {
		.net { 'net:${c.host}' }
		.net_http { 'net.http:${c.host}' }
		.net_ask { 'net:ask' }
		.net_setting {
			if c.http { 'net.http:setting:${c.key}' } else { 'net:setting:${c.key}' }
		}
		.process { 'process:${c.key}' }
		.other { c.key.clone() }
	}
}

fn (c &Capability) covers(wanted &Capability) bool {
	if c.kind != wanted.kind { return false }
	if c.kind in [.net, .net_http] {
		return c.host == wanted.host || (c.host.starts_with('*.') && wanted.host.ends_with(c.host[1..]))
	}
	return c.key == wanted.key
}

fn setting_key(cap &Capability) string {
	return if cap.kind == .net_setting { cap.key.clone() } else { '' }
}

pub fn setting_host(value &string) !MaybeString {
	trimmed := value.trim_space()
	if trimmed.len == 0 { return MaybeString{} }
	host := if trimmed.contains('://') {
		net_host(&trimmed) or { return err }
	} else {
		trimmed.trim_right('.').to_lower()
	}
	if !manifest_host_valid(&host) {
		return invalid('${*value} is not a host (example.com) or a URL (https://example.com/)')
	}
	return MaybeString{ value: host }
}

pub fn clipboard_content(answer ClipboardAnswer) !ClipboardContent {
	if answer.kind == .refused { return denied('clipboard.read (the user refused)') }
	if answer.kind == .failed { return failed(answer.message.clone()) }
	max := 16 << 20
	text := answer.text or { '' }
	png := answer.png or { '' }
	if text.len > max || png.len > ((max + 2) / 3) * 4 {
		return failed('clipboard content exceeds 16 MiB')
	}
	mut image := ?[]u8(none)
	if png.len > 0 {
		// Decode only canonical Base64; decode() alone silently accepts malformed input.
		decoded := base64.decode(png.clone())
		if base64.encode(decoded) != png { return failed('clipboard image is not valid base64') }
		if decoded.len > max { return failed('clipboard content exceeds 16 MiB') }
		image = decoded.clone()
	}
	return ClipboardContent{ text: if text.len > 0 { text.clone() } else { none }, image: image }
}

fn manifest_host_valid(host &string) bool {
	if host.len == 0 || host.len > 253 { return false }
	for label in host.split('.') {
		if label.len == 0 || label.len > 63 { return false }
		for c in label.bytes() {
			if !((c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || (c >= `0` && c <= `9`) || c == `-`) {
				return false
			}
		}
	}
	return true
}
