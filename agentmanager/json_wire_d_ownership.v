module agentmanager

import encoding.utf8
import math
import strconv
import x.json2

// serde_json::Value distinguishes u64, i64 and f64. V json2.Any deliberately
// prefers floats when decoding, which would lose large integer identifiers and
// make as_u64-style protocol checks reject integer tokens. This native reader
// retains their lexical kind while using json2 for escaped string decoding.
struct JsonWireParser {
mut:
	source   string
	position int
}

// serde_json keeps floating-point tokens distinct from integer tokens. V's
// standard encoder removes a terminal .0, so the native wire writer retains it
// while delegating scalar escaping and finite float formatting to json2.
pub fn j_encode(value &json2.Any) string {
	return match value {
		[]json2.Any {
			mut parts := []string{}
			for item in value { parts << j_encode(&item) }
			'[' + parts.join(',') + ']'
		}
		map[string]json2.Any {
			mut encoded := map[string]string{}
			for key, item in value { encoded[key.clone()] = j_encode(&item) }
			mut keys := encoded.keys()
			keys.sort()
			mut parts := []string{}
			for key in keys {
				parts << json2.encode(key.clone()) + ':' + encoded[key].clone()
			}
			'{' + parts.join(',') + '}'
		}
		f64 { j_float_text(f64(value)) }
		f32 { j_float_text(f64(value)) }
		else { json2.encode(j_clone(value)) }
	}
}

fn j_float_text(value f64) string {
	text := json2.encode(value)
	if text == 'null' || text.contains('.') || text.contains('e') || text.contains('E') {
		return text
	}
	return text + '.0'
}

pub fn j_decode(source string) !json2.Any {
	if !utf8.validate_str(source) { return error('invalid UTF-8 in JSON') }
	mut parser := JsonWireParser{ source: source }
	value := parser.value(0) or { return err }
	parser.whitespace()
	if parser.position != parser.source.len {
		return error('trailing JSON data at byte ${parser.position}')
	}
	return value
}

fn (mut parser JsonWireParser) whitespace() {
	for parser.position < parser.source.len && parser.source[parser.position] in [` `, `\t`, `\r`,
		`\n`] {
		parser.position++
	}
}

fn (mut parser JsonWireParser) value(depth int) !json2.Any {
	parser.whitespace()
	if parser.position >= parser.source.len { return error('unexpected end of JSON') }
	match parser.source[parser.position] {
		`"` {
			text := parser.string_value() or { return err }
			return json2.Any(text)
		}
		`{` {
			if depth >= 127 { return error('JSON recursion limit exceeded') }
			parser.position++
			parser.whitespace()
			mut object := map[string]json2.Any{}
			if parser.position < parser.source.len && parser.source[parser.position] == `}` {
				parser.position++
				return json2.Any(object)
			}
			for {
				parser.whitespace()
				key := parser.string_value() or { return err }
				parser.whitespace()
				if parser.position >= parser.source.len || parser.source[parser.position] != `:` {
					return error('expected JSON colon at byte ${parser.position}')
				}
				parser.position++
				item := parser.value(depth + 1) or { return err }
				j_insert(mut object, key, item)
				parser.whitespace()
				if parser.position >= parser.source.len { return error('unterminated JSON object') }
				if parser.source[parser.position] == `}` {
					parser.position++
					return json2.Any(object)
				}
				if parser.source[parser.position] != `,` {
					return error('expected JSON comma at byte ${parser.position}')
				}
				parser.position++
			}
		}
		`[` {
			if depth >= 127 { return error('JSON recursion limit exceeded') }
			parser.position++
			parser.whitespace()
			mut items := []json2.Any{}
			if parser.position < parser.source.len && parser.source[parser.position] == `]` {
				parser.position++
				return json2.Any(items)
			}
			for {
				item := parser.value(depth + 1) or { return err }
				items << item
				parser.whitespace()
				if parser.position >= parser.source.len { return error('unterminated JSON array') }
				if parser.source[parser.position] == `]` {
					parser.position++
					return json2.Any(items)
				}
				if parser.source[parser.position] != `,` {
					return error('expected JSON comma at byte ${parser.position}')
				}
				parser.position++
			}
		}
		`t` {
			parser.literal('true') or { return err }
			return json2.Any(true)
		}
		`f` {
			parser.literal('false') or { return err }
			return json2.Any(false)
		}
		`n` {
			parser.literal('null') or { return err }
			return j_null()
		}
		else { return parser.number_value(false) }
	}
	return error('invalid JSON')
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
			token := parser.source[start..parser.position]
			return json2.decode[string](token) or { return err }
		}
		if byte < 0x20 { return error('unescaped control byte in JSON string') }
		if byte == `\\` {
			if parser.position >= parser.source.len { return error('unterminated JSON escape') }
			escape := parser.source[parser.position]
			parser.position++
			if escape !in [`"`, `\\`, `/`, `b`, `f`, `n`, `r`, `t`, `u`] {
				return error('invalid JSON escape')
			}
			if escape == `u` {
				if parser.position + 4 > parser.source.len {
					return error('incomplete JSON unicode escape')
				}
				for offset in 0 .. 4 {
					digit := parser.source[parser.position + offset]
					if !((digit >= `0` && digit <= `9`) || (digit >= `a` && digit <= `f`) || (digit >= `A` && digit <= `F`)) {
						return error('invalid JSON unicode escape')
					}
				}
				parser.position += 4
			}
		}
	}
	return error('unterminated JSON string')
}

fn (mut parser JsonWireParser) number_value(ignore_range bool) !json2.Any {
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
	mut floating := false
	if parser.position < parser.source.len && parser.source[parser.position] == `.` {
		floating = true
		parser.position++
		fraction := parser.position
		for parser.position < parser.source.len && parser.source[parser.position] >= `0` && parser.source[parser.position] <= `9` {
			parser.position++
		}
		if parser.position == fraction { return error('missing JSON fractional digits') }
	}
	if parser.position < parser.source.len && parser.source[parser.position] in [`e`, `E`] {
		floating = true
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
	if ignore_range { return json2.Any(0) }
	token := parser.source[start..parser.position]
	if !floating && token != '-0' {
		if token.starts_with('-') {
			if integer := token.parse_int(10, 64) { return json2.Any(i64(integer)) }
		} else {
			if integer := token.parse_uint(10, 64) { return json2.Any(u64(integer)) }
		}
	}
	number := strconv.atof64(token) or { return err }
	if math.is_inf(number, 0) || math.is_nan(number) { return error('JSON number out of range') }
	return json2.Any(number)
}

struct JsonSelectedFields {
	value       json2.Any
	entry_count int
	turn_raw    string = 'null'
	turns_raw   string = '[]'
}

// SavedHead and SavedBody deserialize only their own fields. Ignored history is
// scanned for valid JSON without building a timeline or converting its numbers.
fn j_decode_selected(source string, head bool) !JsonSelectedFields {
	if !utf8.validate_str(source) { return error('invalid UTF-8 in JSON') }
	mut parser := JsonWireParser{ source: source }
	parser.whitespace()
	if parser.position >= parser.source.len || parser.source[parser.position] != `{` {
		return error('expected task file object')
	}
	parser.position++
	parser.whitespace()
	mut fields := map[string]json2.Any{}
	mut seen := map[string]bool{}
	mut entry_count := -1
	mut turn_raw := 'null'
	mut turns_raw := '[]'
	if parser.position < parser.source.len && parser.source[parser.position] == `}` {
		return error('missing entries')
	}
	for {
		parser.whitespace()
		key := parser.string_value() or { return err }
		parser.whitespace()
		if parser.position >= parser.source.len || parser.source[parser.position] != `:` {
			return error('expected task field colon')
		}
		parser.position++
		history := key in ['entries', 'subagents', 'turn', 'turns']
		if history {
			if key in seen { return error('duplicate task field ${key}') }
			seen[key.clone()] = true
		}
		if head && key == 'entries' {
			entry_count = parser.count_array(1) or { return err }
			j_insert(mut fields, key, json2.Any([]json2.Any{}))
		} else if !head && key in ['turn', 'turns'] {
			// These fields deserialize directly into typed worktree records in Rust.
			// Preserve their tokens so a u128 stamp never passes through JSON Value.
			parser.whitespace()
			start := parser.position
			parser.skip_value(1) or { return err }
			if key == 'turn' {
				turn_raw = parser.source[start..parser.position].clone()
			} else {
				turns_raw = parser.source[start..parser.position].clone()
			}
		} else if (head && !history) || (!head && history) {
			value := parser.value(1) or { return err }
			j_insert(mut fields, key, value)
		} else {
			parser.skip_value(1) or { return err }
		}
		parser.whitespace()
		if parser.position >= parser.source.len { return error('unterminated task file') }
		if parser.source[parser.position] == `}` {
			parser.position++
			break
		}
		if parser.source[parser.position] != `,` { return error('expected task field comma') }
		parser.position++
	}
	parser.whitespace()
	if parser.position != parser.source.len { return error('trailing task file data') }
	if 'entries' !in seen { return error('missing entries') }
	return JsonSelectedFields{ value: json2.Any(fields), entry_count: entry_count, turn_raw: turn_raw, turns_raw: turns_raw }
}

// Typed deserializers can inspect raw fields without rounding integers or
// interpreting unknown fields. Duplicate struct fields are errors; map keys
// retain their last value, just as serde's map deserializer does.
fn j_raw_object(source string, known []string, reject_duplicates bool) !map[string]string {
	if !utf8.validate_str(source) { return error('invalid UTF-8 in JSON') }
	mut parser := JsonWireParser{ source: source }
	parser.whitespace()
	if parser.position >= parser.source.len || parser.source[parser.position] != `{` {
		return error('expected JSON object')
	}
	parser.position++
	parser.whitespace()
	mut fields := map[string]string{}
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
			parser.skip_value(1) or { return err }
			if known.len == 0 || key in known {
				if reject_duplicates && key in fields { return error('duplicate field ${key}') }
				fields[key.clone()] = parser.source[start..parser.position].clone()
			}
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

fn j_raw_array(source string) ![]string {
	if !utf8.validate_str(source) { return error('invalid UTF-8 in JSON') }
	mut parser := JsonWireParser{ source: source }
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
