module sdkhost

import math
import strconv
import strings

// These helpers retain Rust FromStr behavior. No JSON truthiness or numeric
// string coercion is applied to settings.
pub fn (h &Client) setting_bool(key &string) ?bool {
	value := h.setting(key) or { return none }
	if value == 'true' { return true }
	if value == 'false' { return false }
	return none
}

pub fn (h &Client) setting_string(key &string) ?string {
	value := h.setting(key) or { return none }
	if value.len < 2 || value[0] != `"` || value[value.len - 1] != `"` { return none }
	inner := value[1..value.len - 1].clone()
	return unescape_json(&inner)
}

pub fn (h &Client) setting_number(key &string) ?f64 {
	value := h.setting(key) or { return none }
	return parse_rust_float(&value)
}

fn parse_rust_float(source &string) ?f64 {
	value := *source
	if value.len == 0 { return none }
	mut at := 0
	mut negative := false
	if value[at] == `+` || value[at] == `-` {
		negative = value[at] == `-`
		at++
	}
	if at == value.len { return none }
	remaining := value[at..].to_lower()
	if remaining == 'inf' || remaining == 'infinity' {
		return math.inf(if negative { -1 } else { 1 })
	}
	if remaining == 'nan' { return if negative { -math.nan() } else { math.nan() } }
	mut digits := 0
	for at < value.len && value[at] >= `0` && value[at] <= `9` {
		at++
		digits++
	}
	if at < value.len && value[at] == `.` {
		at++
		for at < value.len && value[at] >= `0` && value[at] <= `9` {
			at++
			digits++
		}
	}
	if digits == 0 { return none }
	if at < value.len && (value[at] == `e` || value[at] == `E`) {
		at++
		if at < value.len && (value[at] == `+` || value[at] == `-`) { at++ }
		start := at
		for at < value.len && value[at] >= `0` && value[at] <= `9` { at++ }
		if at == start { return none }
	}
	if at != value.len { return none }
	return strconv.atof64(value, allow_overflow: true) or { return none }
}

pub fn new_command(program &string) Command {
	return Command{ program: program.clone(), args: []string{}, env: []Pair{} }
}

// Consuming builders transfer the command and own copies of the borrowed input.
pub fn (command Command) arg(value &string) Command {
	mut result := command
	result.args << value.clone()
	return result
}

pub fn (command Command) with_args(values &[]string) Command {
	mut result := command
	for i in 0 .. values.len { result.args << values[i].clone() }
	return result
}

pub fn (command Command) with_env(name &string, value &string) Command {
	mut result := command
	result.env << Pair{ key: name.clone(), value: value.clone() }
	return result
}

// FnMut's owned backing state is explicit. The selection-transform call borrows
// it exclusively and never retains it or a hidden owning closure capture.
pub interface SelectionTransform {
mut:
	transform(text &string) string
}

pub fn (s &TextEditor) transform_selections(mut transform SelectionTransform) !u64 {
	selections := s.selections() or { return err }
	for _ in 0 .. 2 {
		doc := s.document() or { return err }
		mut edits := []TextEdit{cap: selections.len}
		for selection in selections {
			old := doc.text_in(selection) or { return Error{ kind: .invalid, message: 'selection outside the document' } }
			new_text := transform.transform(&old)
			if new_text != old { edits << TextEdit{ range: selection, text: new_text } }
		}
		version := s.apply_edits(doc.version, &edits) or {
			if err is Error && err.kind == .stale { continue }
			return err
		}
		return version
	}
	return Error{ kind: .stale }
}

// Exact native support for the imported Document::text_in/text::offset helpers.
// Mid-surrogate columns advance past that character and columns past the line
// clamp to its end, matching the source helper rather than rejecting them.
pub fn text_offset(source &string, pos Position) ?int {
	text := *source
	mut line_start := 0
	for _ in 0 .. pos.line {
		mut found := false
		for at in line_start .. text.len {
			if text[at] == `\n` {
				line_start = at + 1
				found = true
				break
			}
		}
		if !found { return none }
	}
	mut line_end := text.len
	for at in line_start .. text.len {
		if text[at] == `\n` {
			line_end = at
			break
		}
	}
	mut at := line_start
	mut units := u32(0)
	for at < line_end {
		if units >= pos.character { return at }
		b := text[at]
		width := if b < 0x80 {
			1
		} else if b < 0xe0 {
			2
		} else if b < 0xf0 {
			3
		} else {
			4
		}
		units += if width == 4 { u32(2) } else { u32(1) }
		at += width
	}
	return line_end
}

pub fn (doc &Document) text_in(range Range) ?string {
	start := text_offset(&doc.text, range.start) or { return none }
	end := text_offset(&doc.text, range.end) or { return none }
	left := if start < end { start } else { end }
	right := if start < end { end } else { start }
	return doc.text[left..right].clone()
}

fn hex_runes(chars &[]rune, start int, length int) ?u32 {
	if length == 0 { return none }
	mut value := u32(0)
	for index in start .. start + length {
		c := chars[index]
		digit := if c >= `0` && c <= `9` {
			int(c - `0`)
		} else if c >= `a` && c <= `f` {
			int(c - `a`) + 10
		} else if c >= `A` && c <= `F` {
			int(c - `A`) + 10
		} else {
			return none
		}
		value = value * 16 + u32(digit)
	}
	return value
}

// The imported SDK decoder is intentionally permissive: unknown escapes lose
// their slash; a trailing slash vanishes; invalid scalar values become U+FFFD.
pub fn unescape_json(text &string) string {
	chars := text.runes()
	mut out := strings.new_builder(text.len)
	mut at := 0
	for at < chars.len {
		c := chars[at]
		at++
		if c != `\\` {
			out.write_rune(c)
			continue
		}
		if at == chars.len { break }
		escaped := chars[at]
		at++
		match escaped {
			`n` { out.write_u8(`\n`) }
			`t` { out.write_u8(`\t`) }
			`r` { out.write_u8(`\r`) }
			`b` { out.write_u8(8) }
			`f` { out.write_u8(12) }
			`u` {
				length := if chars.len - at < 4 { chars.len - at } else { 4 }
				mut code := hex_runes(&chars, at, length) or { u32(0xfffd) }
				at += length
				if code >= 0xd800 && code < 0xdc00 && at + 6 <= chars.len && chars[at] == `\\` && chars[at + 1] == `u` {
					if low := hex_runes(&chars, at + 2, 4) {
						at += 6
						code = u32(0x10000) + ((code - 0xd800) << 10) + (low - 0xdc00)
					}
				}
				if code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff) { code = 0xfffd }
				out.write_rune(rune(code))
			}
			else { out.write_rune(escaped) }
		}
	}
	return out.str()
}
