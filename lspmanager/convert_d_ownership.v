module lspmanager

import encoding.utf8
import os
import x.json2

// The converter owns its per-response cache and borrows each input value.
pub type Lookup = fn (&string) ?string
pub type MapLocation = fn (Location) ?Location
pub type MapEdit = fn (mut json2.Any)

struct CachedText {
	found bool
	text  string
}

pub struct Conv {
pub:
	enc Encoding
mut:
	lookup       Lookup      = no_doc_lookup
	map_location MapLocation = keep_location
	map_edit     MapEdit     = keep_edit
	cache        map[string]CachedText
	manager      ?LspManager
}

pub fn new_conv(enc Encoding, lookup Lookup) Conv {
	return Conv{ enc: enc, lookup: lookup }
}

pub fn (mut c Conv) with_injections(location MapLocation, edit MapEdit) {
	c.map_location = location
	c.map_edit = edit
}

pub fn utf16_conv() Conv {
	return new_conv(.utf16, no_doc_lookup)
}

fn no_doc_lookup(_ &string) ?string { return none }

fn keep_location(location Location) ?Location { return location }

fn keep_edit(mut _ json2.Any) {}

fn (mut c Conv) text(path &string) ?string {
	if cached := c.cache[*path] {
		return if cached.found { ?string(cached.text.clone()) } else { none }
	}
	if found := c.read_text(path) {
		c.cache[*path] = CachedText{ found: true, text: found.clone() }
		return found
	}
	c.cache[*path] = CachedText{}
	return none
}

fn (c &Conv) read_text(path &string) ?string {
	if m := c.manager {
		if text := m.text_for_path(path.clone()) {
			return text
		}
	}
	if text := c.lookup(path) {
		return text
	}
	if !os.is_file(*path) {
		return none
	}
	raw := os.read_file(*path) or { return none }
	if !utf8.validate_str(raw.clone()) {
		return none
	}
	return raw
}

pub fn (mut c Conv) pos(path &string, p Pos) Pos {
	if c.enc == .utf16 {
		return p
	}
	text := c.text(path) or { return p }
	return position_in(&text, p, c.enc, .utf16)
}

pub fn (mut c Conv) range(path &string, r Range) Range {
	if c.enc == .utf16 { return r }
	text := c.text(path) or { return r }
	return Range{
		start: position_in(&text, r.start, c.enc, .utf16)
		end:   position_in(&text, r.end, c.enc, .utf16)
	}
}

pub fn (mut c Conv) location(uri &string, range Range) ?Location {
	path, virtual_uri := lsp_uri_target(uri)
	loc := Location{ range: c.range(&path, range), path: path, uri: virtual_uri }
	return c.map_location(loc)
}

pub fn (mut c Conv) text_edit(path &string, edit &json2.Any) json2.Any {
	src := field(edit, 'range')
	return obj({
		'range':   ide_range_json(c.range(path, json_range(&src)))
		'newText': json2.Any(txt(edit, 'newText'))
	})
}

pub fn (mut c Conv) text_edits(path &string, edits &json2.Any) []json2.Any {
	mut out := []json2.Any{}
	for e in j_array(edits) {
		out << c.text_edit(path, &e)
	}
	return out
}

fn document_line(text &string, line int) string {
	if line < 0 {
		return ''
	}
	mut start := 0
	for _ in 0 .. line {
		at := text.index_after('\n', start) or { return '' }
		start = at + 1
	}
	end := text.index_after('\n', start) or { text.len }
	if end > start && (*text)[end - 1] == `\r` {
		return text[start..end - 1]
	}
	return text[start..end]
}

fn convert_column(line &string, col int, from Encoding, to Encoding) int {
	if from == to {
		return col
	}
	mut before := 0
	mut after := 0
	for ch in line.runes() {
		before += units(ch, from)
		if before > col {
			break
		}
		after += units(ch, to)
	}
	return after
}

fn position_in(text &string, pos Pos, from Encoding, to Encoding) Pos {
	if from == to {
		return pos
	}
	line := document_line(text, pos.line)
	return Pos{ line: pos.line, col: convert_column(&line, pos.col, from, to) }
}

fn convert_offsets(line &string, start int, end int, enc Encoding) (int, int) {
	if enc == .utf16 {
		return start, end
	}
	a := convert_column(line, start, enc, .utf16)
	b := convert_column(line, end, enc, .utf16)
	return a, if b < a { a } else { b }
}

fn lsp_range(text &string, enc Encoding, r Range) json2.Any {
	return range_json(Range{
		start: position_in(text, r.start, .utf16, enc)
		end:   position_in(text, r.end, .utf16, enc)
	})
}

fn lsp_text_edit(text &string, enc Encoding, edit &json2.Any) json2.Any {
	range := field(edit, 'range')
	return obj({
		'range':   lsp_range(text, enc, json_range(&range))
		'newText': json2.Any(txt(edit, 'newText'))
	})
}

fn ide_pos_json(pos Pos) json2.Any {
	return obj({
		'line': json2.Any(pos.line)
		'col':  json2.Any(pos.col)
	})
}

fn ide_range_json(range Range) json2.Any {
	return obj({
		'start': ide_pos_json(range.start)
		'end':   ide_pos_json(range.end)
	})
}

fn (mut c Conv) range_field(path &string, value &json2.Any, key string) json2.Any {
	range := field(value, key)
	return ide_range_json(c.range(path, json_range(&range)))
}

fn (mut c Conv) optional_range(path &string, val &json2.Any, key string) json2.Any {
	range := field(val, key)
	if range is json2.Null {
		return j_null()
	}
	return ide_range_json(c.range(path, json_range(&range)))
}

fn numeric_field(value &json2.Any, key string) int {
	number := field(value, key)
	return integer(&number)
}

fn copy_fields(mut dest map[string]json2.Any, src &json2.Any, keys &[]string) {
	for key in *keys {
		if j_has(src, key.clone()) {
			j_insert(mut dest, key.clone(), field(src, key.clone()))
		}
	}
}

fn lsp_uri_target(uri &string) (string, ?string) {
	if path := lsp_uri_path(uri) {
		return path, none
	}
	return uri.clone(), uri.clone()
}

fn uri_path(uri &string) ?string {
	return lsp_uri_path(uri)
}

fn lsp_uri_path(uri &string) ?string {
	if !uri.starts_with('file://') && !uri.starts_with('FILE://') {
		return none
	}
	at := uri.index_after('/', 7) or { return none }
	host := uri[7..at]
	tail := uri[at..]
	path := tail.all_before('?').all_before('#')
	decoded := decode_percent(&path)
	if decoded.contains_u8(0) || !utf8.validate_str(decoded.clone()) {
		return none
	}
	local := host == '' || host.to_lower_ascii() == 'localhost'
	$if windows {
		slashes := decoded.replace('/', '\\')
		if !local {
			decoded_host := decode_percent(&host)
			if !utf8.validate_str(decoded_host.clone()) { return none }
			return '\\\\${decoded_host}${slashes}'
		}
		if slashes.len >= 3 && slashes[0] == `\\` && slashes[2] == `:` {
			return slashes[1..2].to_upper_ascii() + slashes[2..]
		}
		return slashes
	} $else {
		return if local { ?string(decoded) } else { none }
	}
}

fn hex_digit(ch u8) int {
	return match ch {
		`0`...`9` { int(ch - `0`) }
		`a`...`f` { int(ch - `a`) + 10 }
		`A`...`F` { int(ch - `A`) + 10 }
		else { -1 }
	}
}

fn decode_percent(text &string) string {
	mut out := []u8{cap: text.len}
	mut i := 0
	for i < text.len {
		if (*text)[i] == `%` && i + 2 < text.len {
			hi := hex_digit((*text)[i + 1])
			lo := hex_digit((*text)[i + 2])
			if hi >= 0 && lo >= 0 {
				out << u8(hi * 16 + lo)
				i += 3
				continue
			}
		}
		out << (*text)[i]
		i++
	}
	return out.bytestr()
}

fn symbol_kind(kind int) string {
	return match kind {
		1 { 'file' }
		2 { 'module' }
		3 { 'namespace' }
		4 { 'package' }
		5 { 'class' }
		6 { 'method' }
		7 { 'property' }
		8 { 'field' }
		9 { 'constructor' }
		10 { 'enum' }
		11 { 'interface' }
		12 { 'function' }
		13, 18, 19 { 'variable' }
		14, 15, 16, 17, 21 { 'constant' }
		20 { 'key' }
		22 { 'enumMember' }
		23 { 'struct' }
		24 { 'event' }
		25 { 'operator' }
		26 { 'typeParameter' }
		else { 'unknown' }
	}
}

const completion_kinds = [
	'text',
	'method',
	'function',
	'constructor',
	'field',
	'variable',
	'class',
	'interface',
	'module',
	'property',
	'unit',
	'value',
	'enum',
	'keyword',
	'snippet',
	'color',
	'file',
	'reference',
	'folder',
	'enumMember',
	'constant',
	'struct',
	'event',
	'operator',
	'typeParameter',
]

fn completion_kind(kind int) ?string {
	if kind < 1 || kind > completion_kinds.len {
		return none
	}
	return completion_kinds[kind - 1].clone()
}

fn lsp_completion_kind(kind &string) ?int {
	index := completion_kinds.index(*kind)
	return if index >= 0 { ?int(index + 1) } else { none }
}

fn markup_content(m &json2.Any) json2.Any {
	return obj({
		'kind':  json2.Any(if txt(m, 'kind') == 'markdown' { 'markdown' } else { 'plaintext' })
		'value': json2.Any(txt(m, 'value'))
	})
}

fn documentation(d &json2.Any) json2.Any {
	m := if d is string {
		obj({
			'kind':  json2.Any('plaintext')
			'value': json2.Any(d.clone())
		})
	} else {
		markup_content(d)
	}
	return if txt(&m, 'value').trim_space() == '' { j_null() } else { j_clone(&m) }
}

fn lsp_documentation(m &json2.Any) json2.Any {
	return markup_content(m)
}

fn marked_string(m &json2.Any) string {
	if m is string {
		return m.clone()
	}
	language := txt(m, 'language')
	value := txt(m, 'value')
	return '```${language}\n${value}\n```'
}

fn hover(mut c Conv, path &string, val &json2.Any) json2.Any {
	raw := field(val, 'contents')
	mut contents := j_null()
	if raw is []json2.Any {
		mut parts := []string{}
		for entry in raw {
			text := marked_string(&entry)
			if text.trim_space() != '' { parts << text.clone() }
		}
		contents = obj({
			'kind':  json2.Any('markdown')
			'value': json2.Any(parts.join('\n\n'))
		})
	} else if raw is string || j_has(&raw, 'language') {
		contents = obj({
			'kind':  json2.Any('markdown')
			'value': json2.Any(marked_string(&raw))
		})
	} else {
		contents = markup_content(&raw)
	}
	if txt(&contents, 'value').trim_space() == '' { return j_null() }
	return obj({
		'contents': contents
		'range':    c.optional_range(path, val, 'range')
	})
}

fn array_field(value &json2.Any, key string) []json2.Any {
	raw := field(value, key)
	return j_array(&raw)
}

fn range_in(value &json2.Any, key string) Range {
	raw := field(value, key)
	return json_range(&raw)
}
