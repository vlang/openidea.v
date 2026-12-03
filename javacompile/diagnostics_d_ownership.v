module javacompile

import os

struct CachedLines {
	lines  []string
	exists bool
}

pub struct Lines {
mut:
	files map[string]CachedLines
}

pub fn (mut lines Lines) line(path &string, line u32) ?string {
	if *path !in lines.files {
		if bytes := os.read_file(*path) {
			text := lossy_utf8(&bytes)
			mut content := text.split('\n')
			if content.len > 0 && content.last() == '' { content.delete_last() }
			for i in 0 .. content.len {
				if (i < content.len - 1 || text.ends_with('\n')) && content[i].ends_with('\r') {
					content[i] = content[i][..content[i].len - 1].clone()
				}
			}
			lines.files[path.clone()] = CachedLines{ lines: content, exists: true }
		} else {
			lines.files[path.clone()] = CachedLines{}
		}
	}
	if cached := lines.files[*path] {
		if cached.exists && int(line) < cached.lines.len { return cached.lines[int(line)].clone() }
	}
	return none
}

pub fn utf16_col(text ?string, col u32, unit ColUnit) u32 {
	n := if col > 0 { col - 1 } else { u32(0) }
	value := text or { return n }
	if unit == .utf16 { return n }
	if unit == .char {
		mut count := u32(0)
		mut chars := u32(0)
		for r in value.runes() {
			if chars >= n { break }
			count += if r > 0xffff { u32(2) } else { u32(1) }
			chars++
		}
		return count + if n > chars { n - chars } else { u32(0) }
	}
	mut b := if u64(n) < u64(value.len) { int(n) } else { value.len }
	for b > 0 && b < value.len && value[b] & 0xc0 == 0x80 { b-- }
	mut count := u32(0)
	for r in value[..b].runes() { count += if r > 0xffff { u32(2) } else { u32(1) } }
	return count + if u64(n) > u64(value.len) { n - u32(value.len) } else { u32(0) }
}

pub fn identifier_len(text &string, col u32) u32 {
	mut at := u32(0)
	mut length := u32(0)
	for r in text.runes() {
		size := if r > 0xffff { u32(2) } else { u32(1) }
		if at >= col {
			if !identifier_alphanumeric_rune(r) && r != `_` && r != `$` { break }
			length += size
		}
		at += size
	}
	return length
}

pub fn resolve(raw RawMessage, cwd &string, paths &PathMap, mut lines Lines) BuildMessage {
	path := if p := raw.path { ?string(paths.resolve(&p, cwd, raw.base)) } else { ?string(none) }
	mut range := ?Range(none)
	if p := path {
		if line := raw.line {
			l := line - 1
			start_col := if col := raw.col {
				utf16_col(lines.line(&p, l), col, raw.unit)
			} else {
				u32(0)
			}
			mut end := Pos{}
			mut explicit_end := false
			if el := raw.end_line {
				if ec := raw.end_col {
					if el >= line {
						end = Pos{ line: el - 1, col: utf16_col(lines.line(&p, el - 1), ec, raw.unit) }
						explicit_end = true
					}
				}
			}
			if !explicit_end {
				word := if t := lines.line(&p, l) { identifier_len(&t, start_col) } else { u32(0) }
				end = Pos{ line: l, col: start_col + word }
			}
			range = Range{ start: Pos{ line: l, col: start_col }, end: end }
		}
	}
	return BuildMessage{ severity: raw.severity, text: raw.text.clone(), path: path, range: range, code: raw.code }
}

// Only path, range and text participate: source ignores changed severity/code.
fn message_key(message &BuildMessage) string {
	p := if path := message.path { '1:${path.len}:${path}' } else { '0:' }
	r := if range := message.range {
		'1:${range.start.line},${range.start.col},${range.end.line},${range.end.col}'
	} else {
		'0'
	}
	return '${p};${r};${message.text}'
}

pub struct Diagnostic implements IClone {
pub:
	range       Range
	severity    Severity
	message     string
	source      ?string
	code        ?string
	unnecessary bool
	deprecated  bool
	server      ?string
}

pub fn diagnostics(messages &[]BuildMessage) map[string][]Diagnostic {
	return diagnostics_from(messages, &diagnostics_source)
}

pub fn diagnostics_from(messages &[]BuildMessage, source &string) map[string][]Diagnostic {
	mut out := map[string][]Diagnostic{}
	for m in messages {
		if path := m.path {
			if range := m.range {
				mut group := []Diagnostic{}
				group = diagnostic_group(&out, &path)
				group << Diagnostic{
					range:    range
					severity: m.severity
					message:  m.text.clone()
					source:   source.clone()
					code:     if m.code != none {
						?string(m.code.clone())
					} else {
						?string(none)
					}
					server:   source.clone()
				}
				insert_diagnostic_group(mut out, path.clone(), group)
			}
		}
	}
	return out
}

pub struct XcodebuildMessages {
mut:
	parser OutputParser
	cwd    string
	paths  PathMap
	lines  Lines
	seen   map[string]bool
	done   bool
}

pub fn new_xcodebuild_messages(root &string, cwd &string, factory &ParserFactory) !XcodebuildMessages {
	parser := factory.new_parser(.xcode) or { return err }
	return XcodebuildMessages{ parser: parser, cwd: cwd.clone(), paths: new_path_map(root) }
}

pub fn (mut x XcodebuildMessages) feed(line &string) []BuildMessage {
	if x.done { return []BuildMessage{} }
	result := strip_ansi(line).trim_space()
	if result.len > 6 && result.starts_with('** ') && result.ends_with(' **') {
		x.done = true
		return x.finish()
	}
	parsed := x.parser.feed(line)
	return x.resolve(parsed.messages)
}

pub fn (mut x XcodebuildMessages) finish() []BuildMessage {
	raws := x.parser.finish()
	return x.resolve(raws)
}

fn (mut x XcodebuildMessages) resolve(raws []RawMessage) []BuildMessage {
	mut out := []BuildMessage{}
	for raw in raws {
		mut m := resolve(raw.clone(), &x.cwd, &x.paths, mut x.lines)
		if p := m.path {
			if !path_under(&p, &x.paths.root) {
				if real := canonical_path(&p) {
					mapped := x.paths.resolve(&real, &x.cwd, none)
					if path_under(&mapped, &x.paths.root) { m.path = mapped.clone() }
				}
			}
		}
		key := message_key(&m)
		if key !in x.seen {
			x.seen[key] = true
			out << m
		}
	}
	return out
}

fn diagnostic_group(values &map[string][]Diagnostic, key &string) []Diagnostic {
	if old := (*values)[*key] { return old.clone() }
	return []Diagnostic{}
}

fn insert_diagnostic_group(mut values map[string][]Diagnostic, key string, group []Diagnostic) {
	values[key] = group
}
