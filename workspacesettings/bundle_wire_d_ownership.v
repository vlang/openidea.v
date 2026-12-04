module workspacesettings

import x.json2
import encoding.utf8

const bundle_field_names = ['format', 'version', 'settings', 'storage']

// serde_json 1.0.154 materializes top-level keys and known field strings, which
// require paired UTF-16 surrogates. Its IgnoredAny path only checks that each
// unknown-field \u escape has four hex digits (read.rs::ignore_escape). Normalize
// those ignored escapes in a private decoder copy, so json2 does not eagerly
// reject their intentionally uninterpreted surrogate code units. All remaining
// JSON syntax and known-field types are checked by decode_bundle's decoder.
fn bundle_decoder_text(text &string) !string {
	if !utf8.validate_str(text.clone()) { return error('invalid UTF-8 in settings bundle JSON') }
	mut decoder_bytes := text.bytes()
	mut start := 0
	for start < text.len && (*text)[start] in [` `, `\t`, `\r`, `\n`] {
		start++
	}
	if start == text.len || (*text)[start] != `{` {
		return decoder_bytes.bytestr()
	}
	mut index := start
	mut depth := 0
	mut expecting_key := false
	mut known_value := false
	mut seen := map[string]bool{}
	for index < text.len {
		c := (*text)[index]
		if c == `"` {
			end := bundle_string_end(text, index) or { return err }
			if depth == 1 && expecting_key {
				bundle_string_unicode(text, index, end, false, mut decoder_bytes) or { return err }
				raw := (*text)[index..end]
				key := json2.decode[string](raw.clone()) or { return err }
				known_value = key in bundle_field_names
				if known_value {
					if key in seen {
						return error('duplicate field `${key}`')
					}
					seen[key.clone()] = true
				}
				expecting_key = false
			} else {
				bundle_string_unicode(text, index, end, !known_value, mut decoder_bytes) or { return err }
			}
			index = end
			continue
		}
		if c == `{` || c == `[` {
			depth++
			if depth == 1 {
				expecting_key = true
			}
		} else if c == `}` || c == `]` {
			depth--
			if depth <= 0 {
				return decoder_bytes.bytestr()
			}
		} else if c == `,` && depth == 1 {
			expecting_key = true
			known_value = false
		}
		index++
	}
	return decoder_bytes.bytestr()
}

fn bundle_hex_unit(text &string, start int, end int) !u32 {
	if start + 4 > end - 1 { return error('incomplete JSON Unicode escape') }
	mut value := u32(0)
	for i in start .. start + 4 {
		c := (*text)[i]
		digit := if c >= `0` && c <= `9` {
			u32(c - `0`)
		} else if c >= `a` && c <= `f` {
			u32(c - `a` + 10)
		} else if c >= `A` && c <= `F` {
			u32(c - `A` + 10)
		} else {
			return error('invalid JSON Unicode escape')
		}
		value = (value << 4) | digit
	}
	return value
}

fn bundle_string_unicode(text &string, start int, end int, ignored bool, mut decoder_bytes []u8) ! {
	mut index := start + 1
	for index < end - 1 {
		if (*text)[index] < 0x20 { return error('unescaped control byte in JSON string') }
		if (*text)[index] != `\\` {
			index++
			continue
		}
		index++
		if index >= end - 1 { return error('incomplete JSON escape') }
		if (*text)[index] != `u` {
			index++
			continue
		}
		index++
		unit := bundle_hex_unit(text, index, end) or { return err }
		if ignored {
			for offset in 0 .. 4 { decoder_bytes[index + offset] = `0` }
			index += 4
			continue
		}
		index += 4
		if unit >= 0xdc00 && unit <= 0xdfff { return error('unpaired low JSON surrogate') }
		if unit < 0xd800 || unit > 0xdbff { continue }
		if index + 2 > end - 1 || (*text)[index] != `\\` || (*text)[index + 1] != `u` {
			return error('unpaired high JSON surrogate')
		}
		low := bundle_hex_unit(text, index + 2, end) or { return err }
		if low < 0xdc00 || low > 0xdfff { return error('invalid low JSON surrogate') }
		index += 6
	}
}

fn bundle_string_end(text &string, start int) !int {
	mut index := start + 1
	for index < text.len {
		if (*text)[index] == `"` {
			return index + 1
		}
		if (*text)[index] == `\\` {
			index += 2
		} else {
			index++
		}
	}
	return error('unterminated JSON string')
}
