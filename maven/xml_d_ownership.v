module maven

import os
import encoding.iconv
import encoding.utf8
import strconv

// Native dependency adapter for the not-yet-ported ide-build/xml module.
// Element offsets retain byte positions; navigation converts them to UTF-16.
struct Element implements IClone {
mut:
	name      string
	text      string
	children  []Element
	start     int
	inner_end int
	end       int
}

fn (e &Element) child(name string) ?Element {
	for c in e.children { if c.name == name { return c.clone() } }
	return none
}

fn (e &Element) at(path string) ?Element {
	mut node := e.clone()
	for name in path.split('/') {
		next := node.child(name) or { return none }
		node = next
	}
	return node
}

fn (e &Element) list(path string, name string) []Element {
	parent := e.at(path) or { return []Element{} }
	mut out := []Element{}
	for c in parent.children { if c.name == name { out << c.clone() } }
	return out
}

fn (e &Element) text_of(name string) ?string {
	c := e.child(name) or { return none }
	t := c.text.trim_space()
	if t == '' { return none }
	return t
}

fn local_name(name &string) string { return name.all_after_last(':') }

fn decode_entities(raw &string) string {
	mut out := ''
	mut i := 0
	for i < raw.len {
		if (*raw)[i] != 38 {
			out += raw[i..i + 1]
			i++
			continue
		}
		end := raw[i..].index(';') or {
			out += '&'
			i++
			continue
		}
		if end > 12 {
			out += '&'
			i++
			continue
		}
		entity := raw[i + 1..i + end]
		mut value := match entity {
			'lt' { '<' }
			'gt' { '>' }
			'amp' { '&' }
			'quot' { '"' }
			'apos' { "'" }
			else { '' }
		}
		if entity.starts_with('#') {
			hex := entity.starts_with('#x') || entity.starts_with('#X')
			number := if hex { entity[2..] } else { entity[1..] }
			code := strconv.parse_uint(number, if hex { 16 } else { 10 }, 32) or { 0 }
			if code <= 0x10ffff && !(code >= 0xd800 && code <= 0xdfff) && code > 0 {
				value = rune(code).str()
			}
		}
		out += if value == '' { raw[i..i + end + 1] } else { value.clone() }
		i += end + 1
	}
	return out
}

fn parse_xml(text &string) ?Element {
	mut stack := [Element{}]
	mut at := 0
	for at < text.len {
		lt := text[at..].index('<') or {
			tail := text[at..]
			stack[stack.len - 1].text += decode_entities(&tail)
			break
		}
		if lt > 0 {
			part := text[at..at + lt]
			stack[stack.len - 1].text += decode_entities(&part)
		}
		at += lt
		if text[at..].starts_with('<!--') {
			end := text[at + 4..].index('-->') or {
				at = text.len
				break
			}
			at += 4 + end + 3
			continue
		}
		if text[at..].starts_with('<![CDATA[') {
			end := text[at + 9..].index(']]>') or {
				stack[stack.len - 1].text += text[at + 9..]
				at = text.len
				break
			}
			stack[stack.len - 1].text += text[at + 9..at + 9 + end]
			at += 9 + end + 3
			continue
		}
		if text[at..].starts_with('<?') {
			end := text[at + 2..].index('?>') or {
				at = text.len
				break
			}
			at += 2 + end + 2
			continue
		}
		if text[at..].starts_with('<!') {
			end := text[at..].index('>') or {
				at = text.len
				break
			}
			at += end + 1
			continue
		}
		if text[at..].starts_with('</') {
			end := text[at + 2..].index('>') or { text.len - at - 2 }
			raw := text[at + 2..at + 2 + end].trim_space()
			name := local_name(&raw)
			close_start := at
			at = int_min(text.len, at + 2 + end + 1)
			mut match_at := -1
			for j := stack.len - 1; j > 0; j-- {
				if stack[j].name == name {
					match_at = j
					break
				}
			}
			if match_at > 0 {
				for stack.len > match_at {
					mut done := stack[stack.len - 1].clone()
					stack.delete_last()
					done.inner_end = close_start
					done.end = if stack.len == match_at { at } else { close_start }
					stack[stack.len - 1].children << done
				}
			}
			continue
		}
		mut i := at + 1
		mut quote := u8(0)
		for i < text.len {
			b := (*text)[i]
			if quote != 0 {
				if b == quote { quote = 0 }
			} else if b == 34 || b == 39 {
				quote = b
			} else if b == 62 {
				break
			}
			i++
		}
		inner := text[at + 1..i].trim_right(' \t\r\n')
		empty := inner.ends_with('/')
		body := inner.trim_right('/')
		mut name_end := 0
		for name_end < body.len && body[name_end] !in [u8(32), 9, 13, 10] { name_end++ }
		raw := body[..name_end]
		after := int_min(text.len, i + 1)
		el := Element{ name: local_name(&raw), start: at, inner_end: after, end: after }
		if empty { stack[stack.len - 1].children << el } else { stack << el }
		at = after
	}
	for stack.len > 1 {
		mut done := stack[stack.len - 1].clone()
		stack.delete_last()
		done.inner_end = text.len
		done.end = text.len
		stack[stack.len - 1].children << done
	}
	if stack[0].children.len == 0 { return none }
	return stack[0].children[0].clone()
}

fn int_min(a int, b int) int { return if a < b { a } else { b } }

fn read_xml(path &string) ?string {
	bytes := os.read_bytes(path.clone()) or { return none }
	if bytes.len >= 3 && bytes[0] == 239 && bytes[1] == 187 && bytes[2] == 191 {
		return bytes[3..].bytestr()
	}
	if bytes.len >= 2 && ((bytes[0] == 255 && bytes[1] == 254) || (bytes[0] == 254 && bytes[1] == 255)) {
		code := if bytes[0] == 255 { 'UTF-16LE' } else { 'UTF-16BE' }
		return iconv.encoding_to_vstring(bytes[2..].clone(), code) or { return none }
	}
	text := bytes.clone().bytestr()
	head := text[..int_min(text.len, 1024)].all_before('?>')
	if start := head.index('encoding') {
		tail := head[start + 8..].trim_space()
		if tail.starts_with('=') {
			value := tail[1..].trim_space()
			if value.len > 1 && (value[0] == 34 || value[0] == 39) {
				quote := value[..1]
				if end := value[1..].index(quote) {
					enc := value[1..1 + end].trim_space()
					if enc.to_lower() !in ['utf-8', 'utf8'] {
						return iconv.encoding_to_vstring(bytes.clone(), enc) or { return none }
					}
				}
			}
		}
	}
	if utf8.validate_str(text) { return text.clone() }
	// encoding_rs/chardetng is an external module. Declared encodings and BOMs
	// are honored natively; the no-declaration compatibility fallback is CP1252.
	return iconv.encoding_to_vstring(bytes.clone(), 'WINDOWS-1252') or { return none }
}
