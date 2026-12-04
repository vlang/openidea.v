module pluginuipoints

import encoding.utf8
import json2
import strconv
import math

// Native lexical scanner shared with agentmanager. Wide numeric tokens are not rounded.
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
	mut parser := JsonWireParser{ source: source.clone() }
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
