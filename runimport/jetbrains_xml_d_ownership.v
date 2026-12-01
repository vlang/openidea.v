module runimport

import encoding.xml

struct El implements IClone {
	name  string
	attrs map[string]string
mut:
	children []El
}

fn (e &El) attr(key string) ?string {
	value := e.attrs[key] or { return none }
	return value.clone()
}

fn (e &El) attribute(key string) string {
	return e.attr(key) or { '' }
}

fn (e &El) child(name string) ?El {
	for c in e.children {
		if c.name == name {
			return c.clone()
		}
	}
	return none
}

fn (e &El) children_named(name string) []El {
	mut children := []El{}
	for c in e.children {
		if c.name == name {
			children << c.clone()
		}
	}
	return children
}

fn (e &El) option_opt(key string) ?string {
	for c in e.children {
		if c.name == 'option' && c.attr('name') == ?string(key) {
			return c.attr('value')
		}
	}
	return none
}

fn (e &El) option(key string) string {
	return e.option_opt(key) or { '' }
}

fn (e &El) value_opt(key string) ?string {
	c := e.child(key)?
	return c.attr('value')
}

fn (e &El) value(key string) string {
	return e.value_opt(key) or { '' }
}

fn (e &El) flag(key string) bool {
	return e.option(key) == 'true'
}

fn (e &El) is_component(manager string) bool {
	return e.name == 'component' && e.attribute('name') == manager
}

fn (e &El) has_children(name string) bool {
	child := e.child(name) or { return false }
	return child.children.len > 0
}

// JetBrains uses element and attribute data only. Keep the last root, as
// quick-xml does in the upstream importer, and decode the attribute values.
fn parse(raw &string) !El {
	mut stack := [El{}]
	mut cursor := 0
	for cursor < raw.len {
		start := raw.index_after('<', cursor) or { break }
		tail := &raw[start..]
		if tail.starts_with('<!--') {
			cursor = skip_xml_section(raw, start + 4, '-->')!
		} else if tail.starts_with('<![CDATA[') {
			cursor = skip_xml_section(raw, start + 9, ']]>')!
		} else if tail.starts_with('<?') {
			cursor = skip_xml_section(raw, start + 2, '?>')!
		} else if tail.starts_with('<!DOCTYPE') {
			cursor = skip_doctype(raw, start + '<!DOCTYPE'.len)!
		} else if tail.starts_with('<!') {
			return error('invalid XML declaration')
		} else if tail.starts_with('</') {
			end := raw.index_after('>', start + 2) or { return error('unclosed end tag') }
			name := raw[start + 2..end].trim_right(' \t\r\n')
			if stack.len <= 1 || stack.last().name != name {
				return error('unbalanced XML end tag ${name}')
			}
			el := stack.pop()
			stack[stack.len - 1].children << el
			cursor = end + 1
		} else {
			el, end, empty := parse_start_tag(raw, start + 1)!
			if empty {
				stack[stack.len - 1].children << el
			} else {
				stack << el
			}
			cursor = end
		}
	}
	if stack.len != 1 {
		return error('unclosed XML element')
	}
	if stack[0].children.len == 0 {
		return error('no root element')
	}
	return stack[0].children.last().clone()
}

fn skip_xml_section(raw &string, start int, terminator string) !int {
	end := raw.index_after(terminator, start) or { return error('unclosed XML section') }
	return end + terminator.len
}

fn skip_doctype(raw &string, start int) !int {
	mut quote := u8(0)
	mut depth := 0
	mut i := start
	for i < raw.len {
		ch := (*raw)[i]
		if quote != 0 {
			if ch == quote {
				quote = 0
			}
		} else if ch == `"` || ch == `'` {
			quote = ch
		} else if ch == `[` {
			depth++
		} else if ch == `]` && depth > 0 {
			depth--
		} else if ch == `>` && depth == 0 {
			return i + 1
		} else if ch == `<` && raw[i..].starts_with('<!--') {
			i = skip_xml_section(raw, i + 4, '-->')!
			continue
		} else if ch == `<` && raw[i..].starts_with('<?') {
			i = skip_xml_section(raw, i + 2, '?>')!
			continue
		}
		i++
	}
	return error('unclosed XML document type')
}

fn parse_start_tag(raw &string, start int) !(El, int, bool) {
	mut i := xml_name_end(raw, start)
	if i == start {
		return error('missing XML element name')
	}
	name := raw[start..i]
	mut attrs := map[string]string{}
	for i < raw.len {
		before_space := i
		i = skip_xml_space(raw, i)
		if i >= raw.len {
			break
		}
		if (*raw)[i] == `>` {
			return El{ name: name, attrs: attrs }, i + 1, false
		}
		if (*raw)[i] == `/` && i + 1 < raw.len && (*raw)[i + 1] == `>` {
			return El{ name: name, attrs: attrs }, i + 2, true
		}
		if before_space == i {
			return error('expected a space before XML attribute')
		}
		key_start := i
		key_end := xml_name_end(raw, i)
		i = skip_xml_space(raw, key_end)
		if key_start == key_end || i >= raw.len || (*raw)[i] != `=` {
			return error('XML attribute lacks a value')
		}
		i = skip_xml_space(raw, i + 1)
		if i >= raw.len || ((*raw)[i] != `"` && (*raw)[i] != `'`) {
			return error('XML attribute value must be quoted')
		}
		quote := (*raw)[i]
		i++
		value_start := i
		for i < raw.len && (*raw)[i] != quote {
			i++
		}
		if i == raw.len {
			return error('unclosed XML attribute value')
		}
		key := raw[key_start..key_end]
		if key in attrs {
			return error('duplicate XML attribute ${key}')
		}
		value := raw[value_start..i].replace_each(['\r\n', ' ', '\r', ' ', '\n', ' ', '\t', ' '])
		attrs[key] = xml.unescape_text(value)!
		i++
	}
	return error('unclosed XML start tag')
}

fn xml_name_end(raw &string, start int) int {
	mut i := start
	for i < raw.len {
		ch := (*raw)[i]
		if ch in [` `, `\t`, `\r`, `\n`, `=`, `/`, `>`, `<`, `"`, `'`] {
			break
		}
		i++
	}
	return i
}

fn skip_xml_space(raw &string, start int) int {
	mut i := start
	for i < raw.len && (*raw)[i] in [` `, `\t`, `\r`, `\n`] {
		i++
	}
	return i
}
