module agentworktree

import os
import encoding.utf8
import crypto.blake3

fn canonical(path &string) !string {
	return canonical_native(path) or { return err }
}

// PathBuf::join preserves Unix backslashes and lets an absolute right operand
// replace the base; os.join_path deliberately uses different conventions.
fn path_join(base &string, child &string) string {
	$if windows {
		if child.len >= 2 && (*child)[1] == `:` { return child.clone() }
		if child.starts_with('\\\\') || child.starts_with('//') { return child.clone() }
		if base.starts_with('\\\\?\\') && child.len != 0 {
			return windows_verbatim_join(base, child)
		}
		if child.starts_with('\\') || child.starts_with('/') {
			if base.len >= 2 && (*base)[1] == `:` { return base[..2] + *child }
			if base.starts_with('\\\\') || base.starts_with('//') {
				parts := base.replace('\\', '/').split('/').filter(it != '')
				if parts.len >= 2 { return '\\\\' + parts[0] + '\\' + parts[1] + *child }
			}
			return child.clone()
		}
		if *base == '' { return child.clone() }
		if base.len == 2 && (*base)[1] == `:` { return base.clone() + *child }
		return base.clone() + if base.ends_with('/') || base.ends_with('\\') { '' } else { '\\' } + *child
	} $else {
		if child.starts_with('/') || *base == '' { return child.clone() }
		return base.clone() + if base.ends_with('/') { '' } else { '/' } + *child
	}
}

// Path::components ignores repeated separators and interior current-directory
// components, but preserves parent components until real filesystem resolution.
fn component_path(path &string) string {
	mut input := path.clone()
	mut separator := '/'
	mut verbatim := false
	$if windows {
		verbatim = path.starts_with('\\\\?\\')
		if verbatim { separator = '\\' } else { input = input.replace('\\', '/') }
	}
	mut parts := []string{}
	for index, part in input.split(separator) {
		if part == '' { continue }
		if part == '.' && index != 0 && !verbatim { continue }
		parts << part.clone()
	}
	mut prefix := if input.starts_with('/') { os.path_separator } else { ''.to_owned() }
	$if windows {
		if input.starts_with('//') || (verbatim && input.starts_with('\\\\')) { prefix = '\\\\' }
	}
	return prefix + parts.join(os.path_separator)
}

fn component_prefix(root &string, path &string) bool {
	base := component_path(root)
	candidate := component_path(path)
	if base == '' { return true }
	if candidate == base { return true }
	prefix := base.trim_right(os.path_separator) + os.path_separator
	return candidate.starts_with(prefix)
}

fn relative(root &string, path &string) ?string {
	base := component_path(root)
	candidate := component_path(path)
	if base == '' { return candidate.clone() }
	if base == candidate { return '' }
	prefix := base.trim_right(os.path_separator) + os.path_separator
	if candidate.starts_with(prefix) { return candidate[prefix.len..].clone() }
	return none
}

// Native support for ide_core::real_path: resolve the deepest existing ancestor
// first, then apply the missing tail, preserving the effect of parent symlinks.
fn resolve_real(joined &string) string {
	mut tail := []string{}
	mut candidate := joined.clone()
	mut real := ''
	for {
		if found := canonical(&candidate) {
			real = found.clone()
			break
		}
		components := component_path(&candidate)
		parent := os.parent_dir(components.clone())
		if parent == components || parent == '' { return joined.clone() }
		tail << components.all_after_last(os.path_separator)
		candidate = parent.clone()
	}
	for index := tail.len - 1; index >= 0; index-- {
		part := tail[index].clone()
		if part == '..' {
			parent := os.parent_dir(real.clone())
			if parent != '' { real = parent.clone() }
		} else if part != '.' {
			real = path_join(real, part)
		}
	}
	return real
}

fn names_git_dir(rel &string) bool {
	mut normalized := rel.clone()
	$if windows {
		normalized = normalized.replace('\\', '/')
	}
	for part in normalized.split('/') {
		name := part.split(':')[0].trim_right('. ')
		if name.to_lower_ascii() == '.git' { return true }
	}
	return false
}

fn reaches_git_dir(root &string, real &string) bool {
	if rel := relative(root, real) {
		if names_git_dir(&rel) { return true }
	}
	resolved := resolve_real(real)
	if rel := relative(root, &resolved) { return names_git_dir(&rel) }
	return false
}

fn new_confined(root &string, repos &[]Repository) !Confined {
	mut metadata := []string{}
	if repos.len != 0 {
		if !os.is_dir(repos[0].root) || repos[0].metadata.len == 0 || !os.is_dir(repos[0].metadata[0]) {
			return worktree_error(.unavailable, 'git repository worktree or metadata directory is no longer available')
		}
		for path in repos[0].metadata { metadata << resolve_real(path) }
	}
	return Confined{ root: canonical(root)!, metadata: metadata }
}

fn (side &Confined) allows(rel &string) bool {
	path := path_join(side.root, *rel)
	if names_git_dir(rel) || direct_link(&path) { return false }
	real := resolve_real(&path)
	if !component_prefix(&side.root, &real) || reaches_git_dir(&side.root, &real) { return false }
	for directory in side.metadata { if component_prefix(directory, &real) { return false } }
	return true
}

fn same_file(first &string, second &string) bool {
	a := canonical(first) or { return false }
	b := canonical(second) or { return false }
	return a == b
}

fn existing(path &string) Existing {
	bytes := os.read_bytes(*path) or {
		if err.code() == 2 { return Existing{ readable: true } }
		return Existing{}
	}
	return Existing{ readable: true, content: content(bytes) }
}

fn read_content(path &string) Content {
	bytes := os.read_bytes(*path) or { return Content{} }
	return content(bytes)
}

fn equal_content(left &Content, right &Content) bool {
	return left.present == right.present && (!left.present || left.bytes == right.bytes)
}

fn crlf_to_lf(bytes &[]u8) []u8 {
	mut result := []u8{cap: bytes.len}
	for index, byte in bytes {
		if *byte == `\r` && index + 1 < bytes.len && bytes[index + 1] == `\n` { continue }
		result << *byte
	}
	return result
}

fn relative_file(root &string, path &string) !string {
	if rel := relative(root, path) { return rel.clone() }
	resolved_root := canonical(root) or { return worktree_error(.invalid, '${*path} is outside the repository') }
	parent := os.parent_dir(*path)
	resolved_parent := canonical(&parent) or { return worktree_error(.invalid, '${*path} is outside the repository') }
	rel_parent := relative(&resolved_root, &resolved_parent) or { return worktree_error(.invalid, '${*path} is outside the repository') }
	rel := if rel_parent == '' {
		os.file_name(*path)
	} else {
		path_join(rel_parent, os.file_name(*path))
	}
	return rel.clone()
}

fn rel_in(root &string, path &string) !string {
	rel := relative_file(root, path)!
	bytes := rel.replace(os.path_separator, '/').bytes()
	return lossy_utf8(&bytes)
}

fn root_key(root &string) string {
	bytes := root.bytes()
	return lossy_utf8(&bytes)
}

fn lossy_utf8(bytes &[]u8) string {
	mut output := []u8{cap: bytes.len}
	mut index := 0
	for index < bytes.len {
		first := bytes[index]
		if first < 0x80 {
			output << first
			index++
			continue
		}
		length := if first >= 0xc2 && first <= 0xdf {
			2
		} else if first >= 0xe0 && first <= 0xef {
			3
		} else if first >= 0xf0 && first <= 0xf4 {
			4
		} else {
			0
		}
		if length == 0 {
			output << [u8(0xef), 0xbf, 0xbd]
			index++
			continue
		}
		mut valid := 1
		for valid < length && index + valid < bytes.len {
			byte := bytes[index + valid]
			if byte < 0x80 || byte > 0xbf { break }
			if valid == 1 && ((first == 0xe0 && byte < 0xa0) || (first == 0xed && byte > 0x9f) || (first == 0xf0 && byte < 0x90) || (first == 0xf4 && byte > 0x8f)) {
				break
			}
			valid++
		}
		if valid == length {
			output << bytes[index..index + length]
			index += length
		} else {
			output << [u8(0xef), 0xbf, 0xbd]
			index += valid
		}
	}
	return output.bytestr()
}

fn added(path string, rel_path string) AgentChange {
	mut count := u32(0)
	if text := os.read_file(path) {
		if utf8.validate_str(text.clone()) { count = rust_lines(&text) }
	}
	return AgentChange{ path: path, rel_path: rel_path, kind: .added, added: count }
}

fn rust_lines(text &string) u32 {
	if *text == '' { return 0 }
	return u32(text.count('\n') + if text.ends_with('\n') { 0 } else { 1 })
}

pub fn slugify(title &string) string {
	mut output := []u8{}
	for character in title.runes() {
		if (character >= `a` && character <= `z`) || (character >= `A` && character <= `Z`) || (character >= `0` && character <= `9`) {
			output << if character >= `A` && character <= `Z` {
				u8(character + 32)
			} else {
				u8(character)
			}
		} else if output.len != 0 && output[output.len - 1] != `-` {
			output << `-`
		}
		if output.len >= 32 { break }
	}
	name := output.bytestr().trim('-')
	return if name == '' { 'task'.to_owned() } else { name.clone() }
}

pub fn unique_slug(base &string, taken fn (&string) bool) string {
	if !taken(base) { return base.clone() }
	mut number := u64(2)
	for {
		name := '${*base}-${number}'
		if !taken(&name) { return name.clone() }
		number++
	}
	return ''
}

fn is_false(value &bool) bool { return !*value }

fn rotate(value u64, shift u32) u64 { return (value << shift) | (value >> (64 - shift)) }

fn sip_round(mut state []u64) {
	state[0] += state[1]
	state[1] = rotate(state[1], 13)
	state[1] ^= state[0]
	state[0] = rotate(state[0], 32)
	state[2] += state[3]
	state[3] = rotate(state[3], 16)
	state[3] ^= state[2]
	state[0] += state[3]
	state[3] = rotate(state[3], 21)
	state[3] ^= state[0]
	state[2] += state[1]
	state[1] = rotate(state[1], 17)
	state[1] ^= state[2]
	state[2] = rotate(state[2], 32)
}

// Rust DefaultHasher::new() uses zero-key SipHash-1-3. Hash for str appends FF.
fn saved_name(rel &string) string {
	mut bytes := rel.bytes()
	bytes << u8(0xff)
	mut state := [u64(0x736f6d6570736575), 0x646f72616e646f6d, 0x6c7967656e657261, 0x7465646279746573]
	mut offset := 0
	for offset + 8 <= bytes.len {
		mut word := u64(0)
		for j in 0 .. 8 { word |= u64(bytes[offset + j]) << u32(j * 8) }
		state[3] ^= word
		sip_round(mut state)
		state[0] ^= word
		offset += 8
	}
	mut tail := u64(bytes.len & 255) << 56
	for j in offset .. bytes.len { tail |= u64(bytes[j]) << u32((j - offset) * 8) }
	state[3] ^= tail
	sip_round(mut state)
	state[0] ^= tail
	state[2] ^= u64(0xff)
	for _ in 0 .. 3 { sip_round(mut state) }
	value := state[0] ^ state[1] ^ state[2] ^ state[3]
	return '${value:016x}'
}

fn turn_copy_name(rel &string, value &Stamp) string {
	mut bytes := rel.bytes()
	bytes << u8(0)
	if value.present {
		bytes << u8(1)
		for number in [value.length, value.modified_low, value.modified_high] {
			for shift in 0 .. 8 { bytes << u8(number >> u32(shift * 8)) }
		}
	}
	hex := blake3.sum256(bytes).hex()
	return 't' + hex[..16]
}

fn (start &TurnStart) copy_name(rel &string) ?string {
	if !start.stamped { return saved_name(rel) }
	if *rel !in start.before { return none }
	value := start.before[*rel]
	return turn_copy_name(rel, &value)
}
