module gradlemodel

import encoding.utf8
import strings

struct Literal {
	value string
	end   int
}

fn strip_comments(text &string) string {
	mut out := strings.new_builder(text.len)
	mut at := 0
	mut quote := u8(0)
	for at < text.len {
		ch := (*text)[at]
		next := if at + 1 < text.len { (*text)[at + 1] } else { u8(0) }
		if quote != 0 {
			out.write_u8(ch)
			if ch == `\\` && at + 1 < text.len {
				out.write_u8(next)
				at++
			} else if ch == quote {
				quote = 0
			}
		} else if ch == `"` || ch == `\'` {
			quote = ch
			out.write_u8(ch)
		} else if ch == `/` && next == `/` {
			at += 2
			for at < text.len && (*text)[at] != `\n` {
				at++
			}
			if at < text.len {
				out.write_u8(`\n`)
			}
		} else if ch == `/` && next == `*` {
			at += 2
			for at + 1 < text.len && ((*text)[at] != `*` || (*text)[at + 1] != `/`) {
				at++
			}
			at++
		} else {
			out.write_u8(ch)
		}
		at++
	}
	return out.str()
}

fn quoted(byte u8) bool {
	return byte == `"` || byte == `\'`
}

fn literal(text &string, start int) ?Literal {
	if start >= text.len || !quoted((*text)[start]) {
		return none
	}
	quote := (*text)[start]
	mut at := start + 1
	for at < text.len {
		ch := (*text)[at]
		if ch == quote {
			return Literal{ value: text[start + 1..at], end: at + 1 }
		}
		if ch == `\\` {
			at += 2
		} else if quote == `"` && ch == `$` && at + 1 < text.len && (*text)[at + 1] == `{` {
			end := matching_brace(text, at + 2) or { return none }
			at = end + 1
		} else {
			at++
		}
	}
	return none
}

fn matching_brace(text &string, start int) ?int {
	mut depth := 1
	mut at := start
	for at < text.len {
		ch := (*text)[at]
		if quoted(ch) {
			value := literal(text, at) or { return none }
			at = value.end
			continue
		}
		if ch == `{` {
			depth++
		} else if ch == `}` {
			depth--
			if depth == 0 {
				return at
			}
		}
		at++
	}
	return none
}

fn literals(text &string) []string {
	mut out := []string{}
	mut at := 0
	for at < text.len {
		if quoted((*text)[at]) {
			value := literal(text, at) or { break }
			out << value.value.clone()
			at = value.end
		} else {
			at++
		}
	}
	return out
}

fn first_literal(text &string) ?string {
	for i in 0 .. text.len {
		if quoted((*text)[i]) {
			value := literal(text, i) or { return none }
			return value.value.clone()
		}
	}
	return none
}

fn whitespace(text &string, start int) int {
	mut at := start
	for at < text.len {
		r := utf8.get_rune(*text, at)
		if !utf8.is_space(r) {
			break
		}
		at += utf8_char_len((*text)[at])
	}
	return at
}

fn word_char(r rune) bool {
	return r == `_` || utf8.is_letter(r) || utf8.is_number(r)
}

fn starts_word(text &string, index int) bool {
	if index == 0 {
		return true
	}
	mut at := index - 1
	for at > 0 && (*text)[at] & 0xc0 == 0x80 {
		at--
	}
	last := utf8.get_rune(*text, at)
	return !word_char(last) && last != `.`
}

fn identifier(text &string, start int) int {
	mut at := start
	for at < text.len && word_char(utf8.get_rune(*text, at)) {
		at += utf8_char_len((*text)[at])
	}
	return at
}

struct CodeWord {
	start int
	end   int
}

fn code_words(text &string) []CodeWord {
	mut result := []CodeWord{}
	mut at := 0
	for at < text.len {
		if quoted((*text)[at]) {
			value := literal(text, at) or { break }
			at = value.end
		} else {
			r := utf8.get_rune(*text, at)
			if r == `_` || utf8.is_letter(r) {
				end := identifier(text, at)
				result << CodeWord{ start: at, end: end }
				at = end
			} else {
				at += utf8_char_len((*text)[at])
			}
		}
	}
	return result
}

fn statements(text &string) []string {
	mut out := []string{}
	mut start := 0
	mut at := 0
	for at < text.len {
		ch := (*text)[at]
		if quoted(ch) {
			value := literal(text, at) or { break }
			at = value.end
			continue
		}
		if ch in [`{`, `}`, `;`, `\n`] {
			out << text[start..at]
			start = at + 1
		}
		at++
	}
	out << text[start..]
	return out
}

fn assigned_literal(text &string, start int) ?string {
	at := whitespace(text, start)
	if at >= text.len || (*text)[at] != `=` {
		return none
	}
	value := literal(text, whitespace(text, at + 1)) or { return none }
	mut tail := value.end
	for tail < text.len && (*text)[tail] in [` `, `\t`, `\r`] {
		tail++
	}
	if tail == text.len || (*text)[tail] in [`\n`, `;`, `}`] {
		return value.value.clone()
	}
	return none
}
