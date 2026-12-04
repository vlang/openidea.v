module javasdk

import encoding.utf8
import strings

// Rust String::from_utf8_lossy groups a truncated valid prefix into one U+FFFD.
fn lossy_utf8(text &string) string {
	if utf8.validate_str(text.clone()) { return text.clone() }
	mut out := strings.new_builder(text.len)
	mut i := 0
	for i < text.len {
		b := (*text)[i]
		if b < 0x80 {
			out.write_u8(b)
			i++
			continue
		}
		width := if b >= 0xc2 && b < 0xe0 {
			2
		} else if b >= 0xe0 && b < 0xf0 {
			3
		} else if b >= 0xf0 && b < 0xf5 {
			4
		} else {
			0
		}
		if width == 0 {
			out.write_string('�')
			i++
			continue
		}
		mut valid := 1
		for valid < width && i + valid < text.len {
			next := (*text)[i + valid]
			if next & 0xc0 != 0x80 { break }
			if valid == 1 && ((b == 0xe0 && next < 0xa0) || (b == 0xed && next >= 0xa0) || (b == 0xf0 && next < 0x90) || (b == 0xf4 && next >= 0x90)) {
				break
			}
			valid++
		}
		if valid == width {
			out.write_string(text[i..i + width])
			i += width
		} else {
			out.write_string('�')
			i += valid
		}
	}
	return out.str()
}
