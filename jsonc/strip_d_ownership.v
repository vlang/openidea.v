module jsonc

import strings

// strip removes comments, trailing commas and a leading BOM from JSONC.
pub fn strip(source &string) string {
	mut buffer := strings.new_builder(source.len)
	mut i := if source.starts_with('\ufeff') { 3 } else { 0 }
	mut quoted := false
	for i < source.len {
		c := (*source)[i]
		if quoted {
			buffer.write_u8(c)
			if c == `\\` && i + 1 < source.len {
				i++
				buffer.write_u8((*source)[i])
			} else if c == `"` {
				quoted = false
			}
		} else if c == `"` {
			quoted = true
			buffer.write_u8(c)
		} else if c == `/` && i + 1 < source.len && (*source)[i + 1] == `/` {
			i += 2
			for i < source.len && (*source)[i] != `\n` {
				i++
			}
			if i < source.len {
				buffer.write_u8(`\n`)
			}
		} else if c == `/` && i + 1 < source.len && (*source)[i + 1] == `*` {
			i += 2
			for i < source.len {
				if (*source)[i] == `*` && i + 1 < source.len && (*source)[i + 1] == `/` {
					i++
					break
				}
				if (*source)[i] == `\n` {
					buffer.write_u8(`\n`)
				}
				i++
			}
		} else {
			buffer.write_u8(c)
		}
		i++
	}
	text := buffer.str()
	mut output := strings.new_builder(text.len)
	quoted = false
	for i = 0; i < text.len; i++ {
		c := text[i]
		if quoted {
			if c == `\\` && i + 1 < text.len {
				output.write_u8(c)
				i++
				output.write_u8(text[i])
				continue
			}
			quoted = c != `"`
		} else if c == `"` {
			quoted = true
		} else if c == `,` {
			mut next := i + 1
			for next < text.len && text[next] in [` `, `\t`, `\r`, `\n`] {
				next++
			}
			if next < text.len && text[next] in [`}`, `]`] {
				continue
			}
		}
		output.write_u8(c)
	}
	return output.str()
}
