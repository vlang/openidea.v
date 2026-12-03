module sdkhost

import encoding.utf8
import math
import strconv
import x.json2

// Integer-preserving native reader shared in behavior with coresettings.
// Schema metadata below follows the imported SDK event records.
struct EventJsonParser {
mut:
	source   string
	position int
}

fn (mut parser EventJsonParser) whitespace() {
	for parser.position < parser.source.len && parser.source[parser.position] in [` `, `\t`, `\r`,
		`\n`] {
		parser.position++
	}
}

fn (mut parser EventJsonParser) value(depth int, expected &string) !json2.Any {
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
			mut seen := map[string]bool{}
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
				child_type := event_json_child_type(expected, &key)
				if event_json_is_record(expected) && child_type != '@ignored' && key in seen {
					return error('duplicate field ${key}')
				}
				seen[key.clone()] = true
				item := parser.value(depth + 1, &child_type) or { return err }
				event_json_insert(mut object, key, item)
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
				child_type := event_json_array_type(expected)
				item := parser.value(depth + 1, &child_type) or { return err }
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
			return json2.Any(json2.Null{})
		}
		else { return parser.number_value(*expected == '@ignored') }
	}
	return error('invalid JSON')
}

fn (mut parser EventJsonParser) literal(expected string) ! {
	if parser.position + expected.len > parser.source.len || parser.source[parser.position..parser.position + expected.len] != expected {
		return error('invalid JSON literal at byte ${parser.position}')
	}
	parser.position += expected.len
}

fn (mut parser EventJsonParser) string_value() !string {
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

fn (mut parser EventJsonParser) number_value(ignore_range bool) !json2.Any {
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

fn decode_event_json(source string, expected string) !json2.Any {
	if !utf8.validate_str(source) { return error('invalid UTF-8 in JSON') }
	mut parser := EventJsonParser{ source: source }
	value := parser.value(0, &expected) or { return err }
	parser.whitespace()
	if parser.position != parser.source.len {
		return error('trailing JSON data at byte ${parser.position}')
	}
	return value
}

fn event_json_insert(mut object map[string]json2.Any, key string, value json2.Any) {
	object[key] = value
}

fn event_json_is_record(expected &string) bool {
	return *expected in ['DocumentChanged', 'DocumentTextChange', 'FilesChanged', 'WebSocketReady']
}

fn event_json_array_type(expected &string) string {
	if *expected == '@ignored' { return '@ignored' }
	if expected.starts_with('[]') { return expected[2..].clone() }
	return ''
}

fn event_json_child_type(expected &string, key &string) string {
	return match *expected {
		'DocumentChanged' {
			match *key {
				'path', 'project' { 'string' }
				'baseVersion', 'version' { 'u64' }
				'changes' { '[]DocumentTextChange' }
				else { '@ignored' }
			}
		}
		'DocumentTextChange' {
			match *key {
				'from', 'to' { 'u32' }
				'insert' { 'string' }
				else { '@ignored' }
			}
		}
		'FilesChanged' {
			match *key {
				'project' { 'string' }
				'generation' { 'u64' }
				'created', 'modified', 'removed' { '[]string' }
				else { '@ignored' }
			}
		}
		'WebSocketReady' {
			match *key {
				'pluginId' { 'string' }
				'connection' { 'u64' }
				else { '@ignored' }
			}
		}
		else { '@ignored' }
	}
}
