module dbclickhouse

import encoding.utf8
import json2
import strconv
import math

// A native RawValue scanner: numeric lexemes stay exact, and structural validation
// is separate from materializing header or cell strings.
struct JsonWireParser {
mut:
	source   string
	position int
	ignored  bool
}

fn (mut parser JsonWireParser) whitespace() {
	for parser.position < parser.source.len && parser.source[parser.position] in [` `, `\t`, `\r`,
		`\n`] {
		parser.position++
	}
}

fn (mut parser JsonWireParser) literal(expected string) ! {
	if parser.position + expected.len > parser.source.len || parser.source[parser.position..parser.position + expected.len] != expected {
		return error('invalid JSON literal at byte ${parser.position}')
	}
	parser.position += expected.len
}

fn (mut parser JsonWireParser) string_value() !string {
	start := parser.position
	if start >= parser.source.len || parser.source[start] != `"` {
		return error('expected JSON string at byte ${start}')
	}
	parser.position++
	for parser.position < parser.source.len {
		byte := parser.source[parser.position]
		parser.position++
		if byte == `"` {
			if parser.ignored { return ''.to_owned() }
			token := parser.source[start..parser.position]
			return json2.decode[string](token) or { return err }
		}
		if byte < 0x20 { return error('unescaped control byte in JSON string') }
		if byte == `\\` {
			if parser.position >= parser.source.len { return error('unterminated JSON escape') }
			escape_byte := parser.source[parser.position]
			parser.position++
			if escape_byte !in [`"`, `\\`, `/`, `b`, `f`, `n`, `r`, `t`, `u`] {
				return error('invalid JSON escape')
			}
			if escape_byte == `u` {
				if parser.position + 4 > parser.source.len {
					return error('incomplete JSON unicode escape')
				}
				for offset in 0 .. 4 {
					digit := parser.source[parser.position + offset]
					if !((digit >= `0` && digit <= `9`) || (digit >= `a` && digit <= `f`) || (digit >= `A` && digit <= `F`)) {
						return error('invalid JSON unicode escape')
					}
				}
				code := strconv.parse_uint(parser.source[parser.position..parser.position + 4], 16, 16) or { return error('invalid JSON unicode escape') }
				parser.position += 4
				if !parser.ignored && code >= 0xd800 && code <= 0xdbff {
					if parser.position + 6 > parser.source.len || parser.source[parser.position..parser.position + 2] != '\\u' {
						return error('unpaired high surrogate in JSON string')
					}
					low := strconv.parse_uint(parser.source[parser.position + 2..parser.position + 6], 16, 16) or { return error('invalid JSON low surrogate') }
					if low < 0xdc00 || low > 0xdfff { return error('invalid JSON low surrogate') }
					parser.position += 6
				} else if !parser.ignored && code >= 0xdc00 && code <= 0xdfff {
					return error('unpaired low surrogate in JSON string')
				}
			}
		}
	}
	return error('unterminated JSON string')
}

fn (mut parser JsonWireParser) number_value(_ bool) !json2.Any {
	start := parser.position
	if parser.source[parser.position] == `-` { parser.position++ }
	if parser.position >= parser.source.len { return error('incomplete JSON number') }
	first := parser.source[parser.position]
	if first == `0` {
		parser.position++
	} else if first >= `1` && first <= `9` {
		for parser.position < parser.source.len && parser.source[parser.position] >= `0` && parser.source[parser.position] <= `9` {
			parser.position++
		}
	} else {
		return error('invalid JSON number at byte ${start}')
	}

	if parser.position < parser.source.len && parser.source[parser.position] == `.` {
		parser.position++
		fraction := parser.position
		for parser.position < parser.source.len && parser.source[parser.position] >= `0` && parser.source[parser.position] <= `9` {
			parser.position++
		}
		if parser.position == fraction { return error('missing JSON fractional digits') }
	}
	if parser.position < parser.source.len && parser.source[parser.position] in [`e`, `E`] {
		parser.position++
		if parser.position < parser.source.len && parser.source[parser.position] in [
			`+`,
			`-`,
		] {
			parser.position++
		}
		exponent := parser.position
		for parser.position < parser.source.len && parser.source[parser.position] >= `0` && parser.source[parser.position] <= `9` {
			parser.position++
		}
		if parser.position == exponent { return error('missing JSON exponent digits') }
	}
	if parser.ignored { return json2.Any(0) }
	token := parser.source[start..parser.position]
	value := strconv.atof64(token) or { return error('JSON number out of range') }
	if math.is_inf(value, 0) || math.is_nan(value) { return error('JSON number out of range') }
	return json2.Any(0)
}

fn raw_object(source &string) ![]RawProperty {
	return raw_object_mode(source, false) or { return err }
}

// SchemaFile ignores unknown top-level fields before materializing any Value.
// Serde's ignored-any path validates escape syntax without pairing surrogates
// or converting unused numeric values to finite machine numbers.
fn raw_object_mode(source &string, schema_file bool) ![]RawProperty {
	if !utf8.validate_str(source.clone()) { return error('invalid UTF-8 in JSON') }
	mut parser := JsonWireParser{ source: source.clone() }
	parser.whitespace()
	if parser.position >= parser.source.len || parser.source[parser.position] != `{` {
		return error('expected JSON object')
	}
	parser.position++
	parser.whitespace()
	mut fields := []RawProperty{}
	if parser.position < parser.source.len && parser.source[parser.position] == `}` {
		parser.position++
	} else {
		for {
			parser.whitespace()
			key := parser.string_value() or { return err }
			parser.whitespace()
			if parser.position >= parser.source.len || parser.source[parser.position] != `:` {
				return error('expected JSON colon')
			}
			parser.position++
			parser.whitespace()
			start := parser.position
			parser.ignored = schema_file && key != 'properties'
			parser.skip_value(1) or { return err }
			parser.ignored = false
			fields << RawProperty{ key: key.clone(), raw: parser.source[start..parser.position].clone() }
			parser.whitespace()
			if parser.position >= parser.source.len { return error('unterminated JSON object') }
			if parser.source[parser.position] == `}` {
				parser.position++
				break
			}
			if parser.source[parser.position] != `,` { return error('expected JSON object comma') }
			parser.position++
		}
	}
	parser.whitespace()
	if parser.position != parser.source.len { return error('trailing JSON data') }
	return fields
}

fn raw_array(source &string) ![]string {
	if !utf8.validate_str(source.clone()) { return error('invalid UTF-8 in JSON') }
	mut parser := JsonWireParser{ source: source.clone(), ignored: true }
	parser.whitespace()
	if parser.position >= parser.source.len || parser.source[parser.position] != `[` {
		return error('expected JSON array')
	}
	parser.position++
	parser.whitespace()
	mut items := []string{}
	if parser.position < parser.source.len && parser.source[parser.position] == `]` {
		parser.position++
	} else {
		for {
			parser.whitespace()
			start := parser.position
			parser.skip_value(1) or { return err }
			items << parser.source[start..parser.position].clone()
			parser.whitespace()
			if parser.position >= parser.source.len { return error('unterminated JSON array') }
			if parser.source[parser.position] == `]` {
				parser.position++
				break
			}
			if parser.source[parser.position] != `,` { return error('expected JSON array comma') }
			parser.position++
		}
	}
	parser.whitespace()
	if parser.position != parser.source.len { return error('trailing JSON data') }
	return items
}

fn (mut parser JsonWireParser) count_array(depth int) !int {
	parser.whitespace()
	if parser.position >= parser.source.len || parser.source[parser.position] != `[` {
		return error('expected an array')
	}
	if depth >= 127 { return error('JSON recursion limit exceeded') }
	parser.position++
	parser.whitespace()
	mut count := 0
	if parser.position < parser.source.len && parser.source[parser.position] == `]` {
		parser.position++
		return count
	}
	for {
		parser.skip_value(depth + 1) or { return err }
		count++
		parser.whitespace()
		if parser.position >= parser.source.len { return error('unterminated JSON array') }
		if parser.source[parser.position] == `]` {
			parser.position++
			return count
		}
		if parser.source[parser.position] != `,` { return error('expected JSON array comma') }
		parser.position++
	}
	return count
}

fn (mut parser JsonWireParser) skip_value(depth int) ! {
	if parser.ignored {
		parser.skip_raw_value() or { return err }
		return
	}
	parser.whitespace()
	if parser.position >= parser.source.len { return error('unexpected end of JSON') }
	match parser.source[parser.position] {
		`[` { _ := parser.count_array(depth) or { return err } }
		`{` {
			if depth >= 127 { return error('JSON recursion limit exceeded') }
			parser.position++
			parser.whitespace()
			if parser.position < parser.source.len && parser.source[parser.position] == `}` {
				parser.position++
				return
			}
			for {
				parser.whitespace()
				_ := parser.string_value() or { return err }
				parser.whitespace()
				if parser.position >= parser.source.len || parser.source[parser.position] != `:` {
					return error('expected JSON object colon')
				}
				parser.position++
				parser.skip_value(depth + 1) or { return err }
				parser.whitespace()
				if parser.position >= parser.source.len { return error('unterminated JSON object') }
				if parser.source[parser.position] == `}` {
					parser.position++
					return
				}
				if parser.source[parser.position] != `,` {
					return error('expected JSON object comma')
				}
				parser.position++
			}
		}
		`"` { _ := parser.string_value() or { return err } }
		`t` { parser.literal('true') or { return err } }
		`f` { parser.literal('false') or { return err } }
		`n` { parser.literal('null') or { return err } }
		else { _ := parser.number_value(true) or { return err } }
	}
}

struct RawProperty implements IClone {
	key string
	raw string
}

fn decoded_string(raw &string) !string {
	if !utf8.validate_str(raw.clone()) { return error('invalid UTF-8 in JSON string') }
	mut parser := JsonWireParser{ source: raw.clone() }
	value := parser.string_value() or { return err }
	if parser.position != raw.len { return error('trailing JSON string data') }
	return value
}

fn summary_affected(raw &string) ?f64 {
	fields := raw_object(raw) or { return none }
	mut text := ''.to_owned()
	mut found := false
	for field in fields {
		if field.key == 'written_rows' {
			text = field.raw.clone()
			found = true
		}
	}
	if !found { return none }
	if text.starts_with('"') {
		text = decoded_string(&text) or { return none }
		if text.starts_with('+') { text = text[1..].clone() }
	}
	if text.len == 0 || text.bytes().any(it < `0` || it > `9`) { return none }
	value := strconv.parse_uint(text, 10, 64) or { return none }
	return f64(value)
}

// RawValue uses serde's iterative ignore_value path, without Value's recursion
// depth guard. Stack states track delimiters but never decode numbers/strings.
fn (mut parser JsonWireParser) skip_raw_value() ! {
	mut stack := [0]
	for stack.len > 0 {
		parser.whitespace()
		if parser.position >= parser.source.len { return error('unterminated raw JSON value') }
		state := stack[stack.len - 1]
		byte := parser.source[parser.position]
		match state {
			0 {
				stack.delete_last()
				match byte {
					`[` {
						parser.position++
						stack << 10
					}
					`{` {
						parser.position++
						stack << 20
					}
					`"` { _ := parser.string_value() or { return err } }
					`t` { parser.literal('true') or { return err } }
					`f` { parser.literal('false') or { return err } }
					`n` { parser.literal('null') or { return err } }
					else { _ := parser.number_value(true) or { return err } }
				}
			}
			10, 12 {
				if state == 10 && byte == `]` {
					parser.position++
					stack.delete_last()
				} else {
					stack[stack.len - 1] = 11
					stack << 0
				}
			}
			11 {
				if byte == `]` {
					parser.position++
					stack.delete_last()
				} else if byte == `,` {
					parser.position++
					stack[stack.len - 1] = 12
				} else {
					return error('expected raw array comma')
				}
			}
			20, 24 {
				if state == 20 && byte == `}` {
					parser.position++
					stack.delete_last()
				} else {
					_ := parser.string_value() or { return err }
					stack[stack.len - 1] = 22
				}
			}
			22 {
				if byte != `:` { return error('expected raw object colon') }
				parser.position++
				stack[stack.len - 1] = 23
				stack << 0
			}
			23 {
				if byte == `}` {
					parser.position++
					stack.delete_last()
				} else if byte == `,` {
					parser.position++
					stack[stack.len - 1] = 24
				} else {
					return error('expected raw object comma')
				}
			}
			else { return error('invalid raw JSON parser state') }
		}
	}
}
