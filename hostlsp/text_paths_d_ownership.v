module hostlsp

import os
import crypto.blake3

fn pos_before(a Pos, b Pos) bool { return a.line < b.line || (a.line == b.line && a.col < b.col) }

// Document::new and indexed snapshot hashes share LF-normalized text.
fn normalize_line_endings(text string) string {
	if !text.contains('\r') { return text }
	return text.replace('\r\n', '\n').replace('\r', '\n')
}

pub fn utf16_offset(text string, pos Pos) ?int {
	normalized := normalize_line_endings(text)
	mut row := u32(0)
	mut col := u32(0)
	mut offset := 0
	for r in normalized.runes() {
		if row == pos.line && col == pos.col { return offset }
		if r == `\n` {
			row++
			col = 0
		} else {
			col += if r > 0xffff { u32(2) } else { u32(1) }
		}
		offset += r.str().len
	}
	if row == pos.line && col == pos.col { return offset }
	return none
}

pub fn completion_word_at(text string, pos Pos) ?CompletionWord {
	lines := text.split('\n')
	if pos.line >= u32(lines.len) { return none }
	line := lines[int(pos.line)].trim_right('\r')
	mut col := u32(0)
	mut end := line.len
	mut offset := 0
	for r in line.runes() {
		if col >= pos.col {
			end = offset
			break
		}
		col += if r > 0xffff { u32(2) } else { u32(1) }
		offset += r.str().len
	}
	if col < pos.col { return none }
	head := line[..end]
	mut word_len := 0
	runes := head.runes()
	for i := runes.len - 1; i >= 0; i-- {
		r := runes[i]
		if !(rust_alphanumeric(r) || r == `_` || r == `$`) { break }
		word_len += r.str().len
	}
	return CompletionWord{ line: pos.line, before: head[..head.len - word_len].clone() }
}

pub fn (s &CompletionSession) resumes(doc u64, word &CompletionWord) bool {
	return s.doc == doc && s.word == *word && s.incomplete.len > 0
}

pub fn is_declaration_name(at &NodeAt) bool {
	if (at.node.field or { '' }) != 'name' || at.ancestors.len == 0 { return false }
	kind := at.ancestors[0].kind
	return kind.ends_with('declaration') || kind.ends_with('definition') || kind.ends_with('declarator')
}

fn stringy(kind string) bool {
	return kind.contains('string') || kind.contains('heredoc') || kind.contains('nowdoc')
}

pub fn string_node(at &NodeAt) bool {
	kind := at.node.kind.clone()
	part := kind.contains('content') || kind.contains('fragment') || kind.contains('escape')
	return stringy(kind.clone()) || (part && at.ancestors.len > 0 && stringy(at.ancestors[0].kind.clone()))
}

pub fn identifier_node(at &NodeAt) bool {
	return at.node.kind.contains('identifier') || at.node.kind in ['name', 'constant', 'label_name',
		'variable_name', 'instance_variable', 'class_variable', 'global_variable']
}

pub fn string_at(h &Host, snap &Snapshot, pos Pos) bool {
	cancel := new_cancellation_token()
	result := h.cell.get().services.node_at(snap, Range{ start: pos, end: pos }, &cancel) or { return false }
	at := result.value or { return false }
	return string_node(&at)
}

pub fn identifier_at(h &Host, snap &Snapshot, range Range, cancel &CancellationToken) bool {
	result := h.cell.get().services.node_at(snap, range, cancel) or { return false }
	at := result.value or { return false }
	return identifier_node(&at)
}

pub fn on_declaration_name(h &Host, window string, doc u64, pos Pos) bool {
	snap := h.snapshot(window, doc) or { return false }
	if snap.large { return false }
	cancel := new_cancellation_token()
	result := h.cell.get().services.node_at(&snap, Range{ start: pos, end: pos }, &cancel) or { return false }
	at := result.value or { return false }
	return is_declaration_name(&at)
}

pub fn in_string_literal(h &Host, window string, doc u64, pos Pos) bool {
	snap := h.snapshot(window, doc) or { return false }
	return !snap.large && string_at(h, &snap, pos)
}

pub fn snapshot_hash(text string) string {
	return blake3.sum256(normalize_line_endings(text).bytes()).hex()
}

pub fn simplified_path(path string) string {
	$if windows {
		if path.starts_with('\\\\?\\UNC\\') { return '\\\\' + path[8..] }
		if path.starts_with('\\\\?\\') { return path[4..].clone() }
	}
	return path.clone()
}

fn within(root string, path string) bool {
	mut base := root.trim_right('/')
	$if windows {
		base = base.trim_right('\\')
	}
	if base.len == 0 { return path.starts_with(os.path_separator) }
	return path == base || path.starts_with(base + os.path_separator)
}

fn normalize_path(path string) string { return os.norm_path(simplified_path(path)) }

// Preserve parent components until the filesystem resolves them.
fn unresolved_join(base string, tail string) string {
	if tail.len == 0 { return base.clone() }
	return if base.ends_with(os.path_separator) {
		base + tail
	} else {
		base + os.path_separator + tail
	}
}

fn absolute_unresolved(path string) string {
	if os.is_abs_path(path.clone()) { return path.clone() }
	return unresolved_join(os.getwd(), path)
}

struct PathTail {
	parent string
	name   string
}

// Rust Path components ignore trailing separators. Peel both pieces from the
// same spelling, without collapsing any parent steps or following a link.
fn peel_path_component(path &string) !PathTail {
	mut component := path.trim_right('/')
	$if windows {
		component = path.trim_right('/\\')
		if component.len == 2 && component[1] == `:` && os.is_abs_path(path.clone()) {
			return failure(.invalid, 'no directory to put it in')
		}
	}
	if component.len == 0 { return failure(.invalid, 'no directory to put it in') }
	parent := os.dir(component.clone())
	if parent == component { return failure(.invalid, 'no directory to put it in') }
	return PathTail{ parent: parent, name: os.base(component) }
}

// Only traversed links consume the cycle budget, not missing components.
// Content writes must resolve a link before applying a following parent step.
fn resolve_target(path string, budget int) !string {
	if _ := os.stat(path.clone()) { return simplified_path(os.real_path(path)) }
	if metadata := os.lstat(path.clone()) {
		if metadata.get_filetype() != .symbolic_link {
			return failure(.invalid, 'cannot resolve path ${path}')
		}
		if budget <= 0 { return failure(.invalid, 'too many symbolic links') }
		link := os.readlink(path.clone()) or { return failure(.invalid, err.msg()) }
		next := if os.is_abs_path(link.clone()) {
			link.clone()
		} else {
			unresolved_join(os.dir(path.clone()), link.clone())
		}
		return resolve_target(next, budget - 1) or { return err }
	} else {
		if err.code() != os.error_code_noent { return failure(.invalid, err.msg()) }
	}
	// Keep the original stat/lstat errors above: a slash after an existing file
	// is invalid even though peeling an absent path ignores trailing slashes.
	tail := peel_path_component(&path) or { return err }
	mut real := resolve_target(tail.parent, budget) or { return err }
	name := tail.name
	if name == '..' {
		real = os.dir(real)
	} else if name != '.' {
		real = unresolved_join(real, name)
	}
	if real != path { return resolve_target(real, budget) or { return err } }
	return real
}

// Entry operations preserve the final link and canonicalize the deepest parent.
fn existing_ancestor(path string) !string {
	mut candidate := path.clone()
	mut tail := []string{}
	for !os.exists(candidate.clone()) {
		part := peel_path_component(&candidate) or { return failure(.invalid, 'cannot resolve path ${path}') }
		tail << part.name
		candidate = part.parent
	}
	os.stat(candidate.clone()) or { return failure(.invalid, err.msg()) }
	mut real := simplified_path(os.real_path(candidate))
	for i := tail.len - 1; i >= 0; i-- {
		part := tail[i]
		if part == '..' {
			real = os.dir(real)
		} else if part != '.' {
			real = unresolved_join(real, part.clone())
		}
	}
	return real
}

fn git_component(path string) bool {
	mut native := path.clone()
	$if windows {
		native = native.replace('\\', '/')
	}
	for component in native.split('/') {
		name := component.all_before(':').trim_right(' .').to_lower()
		if name == '.git' { return true }
	}
	return false
}

fn reaches_git(root string, path string) bool {
	if within(root.clone(), path.clone()) && git_component(path[root.len..].clone()) { return true }
	real := existing_ancestor(path.clone()) or { return false }
	return within(root.clone(), real.clone()) && git_component(real[root.len..].clone())
}

fn confined_one(root string, path string, writable bool) !string {
	if path.len == 0 || path.contains('\x00') { return failure(.invalid, 'invalid file path') }
	absolute_root := absolute_unresolved(root.clone())
	os.stat(absolute_root.clone()) or { return failure(.invalid, 'project root unavailable: ${err.msg()}') }
	base := simplified_path(os.real_path(absolute_root))
	joined := if os.is_abs_path(path.clone()) {
		path.clone()
	} else {
		unresolved_join(base.clone(), path.clone())
	}
	validate_windows_request(root, base.clone(), joined.clone()) or { return err }
	mut real := ''
	if writable {
		real = resolve_target(joined.clone(), 40) or { return err }
	} else {
		lexical := normalize_path(joined)
		parent := os.dir(lexical.clone())
		if parent == lexical {
			return failure(.invalid, '${path}: access outside the project root is not allowed')
		}
		real = unresolved_join(existing_ancestor(parent) or { return err }, os.base(lexical))
	}
	if !within(base.clone(), real.clone()) {
		return failure(.invalid, '${path}: access outside the project root is not allowed')
	}
	if reaches_git(base, real.clone()) {
		return failure(.invalid, "${path}: writing git's own files is not allowed")
	}
	return real
}

pub fn resolve_in_roots(roots []string, path string, writable bool) !string {
	mut first := failure(.invalid, '${path}: access outside the project root is not allowed')
	for i, root in roots {
		result := confined_one(root.clone(), path.clone(), writable) or {
			if i == 0 { first = as_error(err) }
			continue
		}
		return result
	}
	return first
}

pub fn plugin_edit_roots(project &Project) []string {
	mut roots := [project.root.clone()]
	roots << project.content_roots.clone()
	return roots
}

fn windows_device_name(name string) bool {
	stem := name.all_before('.').trim_right(' ').to_upper()
	if stem in ['CON', 'PRN', 'AUX', 'NUL', 'CONIN$', 'CONOUT$'] { return true }
	if stem.starts_with('COM') || stem.starts_with('LPT') {
		return stem[3..] in ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '¹', '²', '³']
	}
	return false
}

// On Windows, checking an unapproved network or device path may itself open it.
fn validate_windows_request(root string, canonical_root string, path string) ! {
	$if windows {
		raw := path.replace('/', '\\')
		if raw.starts_with('\\\\.\\') {
			return failure(.invalid, 'devices, pipes and file streams are not allowed')
		}
		if raw.starts_with('\\\\?\\') && !raw.starts_with('\\\\?\\UNC\\') {
			rest := raw[4..]
			if rest.len < 3 || rest[1] != `:` || rest[2] != `\\` {
				return failure(.invalid, 'devices, pipes and file streams are not allowed')
			}
		}
		native := simplified_path(raw)
		remote := native.starts_with('\\\\')
		parts := native.split('\\').filter(it.len > 0)
		for i, part in parts {
			if remote && i < 2 { continue }
			if !remote && i == 0 && part.len == 2 && part[1] == `:` { continue }
			if part.contains(':') || windows_device_name(part.clone()) {
				return failure(.invalid, 'devices, pipes and file streams are not allowed')
			}
		}
		if remote {
			lexical := normalize_path(native).to_lower()
			first := normalize_path(root.clone()).to_lower()
			second := normalize_path(canonical_root.clone()).to_lower()
			if !within(first, lexical.clone()) && !within(second, lexical) {
				return failure(.invalid, 'access outside the project root is not allowed')
			}
		}
	} $else {
		_ = root
		_ = canonical_root
		_ = path
	}
}
