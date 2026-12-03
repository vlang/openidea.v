module dbconn

import encoding.utf8
import strings

pub const days_1900_01_01 = i64(693595)

pub fn fnv1a_utf16(text &string) u32 {
	mut hash := u32(0x811c9dc5)
	for ch in text.runes() {
		code := u32(ch)
		if code <= 0xffff {
			hash = (hash ^ code) * u32(0x01000193)
		} else {
			value := code - u32(0x10000)
			hash = (hash ^ (u32(0xd800) + (value >> 10))) * u32(0x01000193)
			hash = (hash ^ (u32(0xdc00) + (value & 0x3ff))) * u32(0x01000193)
		}
	}
	return hash
}

pub fn (mut r QueryResult) cap_cells(limit u64) {
	for ri in 0 .. r.rows.len {
		for ci in 0 .. r.rows[ri].len {
			if r.rows[ri][ci].is_null { continue }
			text := r.rows[ri][ci].text.clone()
			if u64(text.len) <= limit { continue }
			mut units := u64(0)
			mut cut := text.len
			mut at := 0
			for ch in text.runes() {
				size := ch.str().len
				next := if u32(ch) > 0xffff { u64(2) } else { u64(1) }
				if units + next > limit && cut == text.len { cut = at }
				units += next
				at += size
			}
			if units <= limit { continue }
			hash := fnv1a_utf16(&text)
			r.rows[ri][ci].text = text[..cut].clone()
			r.truncated << TruncatedCell{ row: u32(ri), column: u32(ci), length: u32(units), hash: hash }
		}
	}
}

fn div_euclid(value i64, divisor i64) i64 {
	q := value / divisor
	return if value % divisor < 0 { q - 1 } else { q }
}

fn rem_euclid(value i64, divisor i64) i64 {
	r := value % divisor
	return if r < 0 { r + divisor } else { r }
}

pub fn format_date(days i64) string {
	z := days + 306
	era := div_euclid(z, 146097)
	doe := rem_euclid(z, 146097)
	yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	y := yoe + era * 400
	doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	mp := (5 * doy + 2) / 153
	d := doy - (153 * mp + 2) / 5 + 1
	m := if mp < 10 { mp + 3 } else { mp - 9 }
	year := if m <= 2 { y + 1 } else { y }
	return '${year:04}-${m:02}-${d:02}'
}

pub fn format_hms(secs u64, frac u64, scale u8) string {
	base := '${secs / 3600:02}:${(secs / 60) % 60:02}:${secs % 60:02}'
	if scale == 0 || frac == 0 { return base }
	digits := frac.str()
	padded := '0'.repeat(if int(scale) > digits.len { int(scale) - digits.len } else { 0 }) + digits
	return base + '.' + padded.trim_right('0')
}

fn power10(scale u8) u64 {
	mut out := u64(1)
	for _ in 0 .. int(scale) { out *= 10 }
	return out
}

pub fn format_time(increments u64, scale u8) string {
	s := if scale > 7 { u8(7) } else { scale }
	div := power10(s)
	return format_hms(increments / div, increments % div, s)
}

// Decimal coefficient text preserves the complete signed 128-bit domain of
// Tiberius Numeric, including values wider than the native machine integer.
pub fn format_numeric(coefficient &string, scale u8) string {
	if scale == 0 { return coefficient.clone() }
	negative := coefficient.starts_with('-')
	absolute := if negative { (*coefficient)[1..].clone() } else { coefficient.clone() }
	padded := '0'.repeat(if absolute.len <= int(scale) { int(scale) + 1 - absolute.len } else { 0 }) + absolute
	split := padded.len - int(scale)
	return (if negative { '-' } else { '' }) + padded[..split] + '.' + padded[split..]
}

pub fn tiberius_cell(c &TdsCell) Cell {
	if c.is_null { return null_cell() }
	text := match c.kind {
		.u8_value, .i16_value, .i32_value, .i64_value { c.integer.str() }
		.f32_value { f32(c.float).str() }
		.f64_value {
			if c.money { '${c.float:.4f}' } else { c.float.str() }
		}
		.bit { c.boolean.str() }
		.text, .xml { c.text.clone() }
		.guid { c.text.to_lower() }
		.binary { hex(&c.bytes) }
		.numeric { format_numeric(&c.text, c.scale) }
		.date { format_date(c.days) }
		.time { format_time(c.increments, c.scale) }
		.datetime {
			ms := (c.increments * 1000 + 150) / 300
			format_date(days_1900_01_01 + c.days) + ' ' + format_hms(ms / 1000, ms % 1000, 3)
		}
		.small_datetime {
			format_date(days_1900_01_01 + c.days) + ' ' + format_hms(c.increments * 60, 0, 0)
		}
		.datetime2 { format_date(c.days) + ' ' + format_time(c.increments, c.scale) }
		.datetime_offset {
			scale := if c.scale > 7 { u8(7) } else { c.scale }
			div := power10(scale)
			seconds := c.days * 86400 + i64(c.increments / div) + i64(c.offset_minutes) * 60
			sign := if c.offset_minutes < 0 { '-' } else { '+' }
			offset := if c.offset_minutes < 0 {
				-int(c.offset_minutes)
			} else {
				int(c.offset_minutes)
			}
			format_date(div_euclid(seconds, 86400)) + ' ' + format_hms(u64(rem_euclid(seconds, 86400)), c.increments % div, scale) + '${sign}${offset / 60:02}:${offset % 60:02}'
		}
	}
	return text_cell(text)
}

pub fn hex(bytes &[]u8) string {
	mut b := strings.new_builder(2 + bytes.len * 2)
	b.write_string('0x')
	for v in bytes { b.write_string('${v:02X}') }
	return b.str()
}

pub fn binary_type(name &string, text bool) bool {
	upper := name.to_upper()
	return (upper.contains('BLOB') || upper.contains('BINARY')) && !text
}

pub fn is_binary(raw &RawCell) bool { return binary_type(&raw.type_name, raw.text_compatible) }

fn lossy_text(text &string) string {
	data := text.bytes()
	mut result := strings.new_builder(data.len)
	mut i := 0
	for i < data.len {
		lead := data[i]
		if lead < 0x80 {
			result.write_u8(lead)
			i++
			continue
		}
		expected := if lead >= 0xc2 && lead <= 0xdf {
			2
		} else if lead >= 0xe0 && lead <= 0xef {
			3
		} else if lead >= 0xf0 && lead <= 0xf4 {
			4
		} else {
			1
		}
		mut consumed := 1
		for consumed < expected && i + consumed < data.len {
			byte := data[i + consumed]
			if byte < 0x80 || byte > 0xbf { break }
			if consumed == 1 && ((lead == 0xe0 && byte < 0xa0) || (lead == 0xed && byte >= 0xa0) || (lead == 0xf0 && byte < 0x90) || (lead == 0xf4 && byte > 0x8f)) {
				break
			}
			consumed++
		}
		if expected > 1 && consumed == expected {
			result.write_string(data[i..i + consumed].bytestr())
		} else {
			result.write_string('�')
		}
		i += consumed
	}
	return result.str()
}

pub fn bytes_text(bytes []u8, mode Cells) string {
	text := bytes.bytestr()
	if utf8.validate_str(text.clone()) { return text.clone() }
	if mode == .display { return hex(&bytes) }
	return lossy_text(&text)
}

pub fn cell(row &RawRow, index int, mode Cells) Cell {
	if index < 0 || index >= row.cells.len { return null_cell() }
	raw := &row.cells[index]
	if raw.inaccessible || raw.is_null { return null_cell() }
	if raw.tds.len > 0 { return tiberius_cell(&raw.tds[0]) }
	if mode == .display && is_binary(raw) {
		return if raw.bytes_valid { text_cell(hex(&raw.bytes)) } else { null_cell() }
	}
	if text := raw.text_value { return text_cell(text.clone()) }
	return if raw.bytes_valid {
		text_cell(bytes_text(raw.bytes.clone(), mode))
	} else {
		null_cell()
	}
}

pub fn result_columns(row &RawRow) []ResultColumn { return row.columns.clone() }

pub fn statement_columns(columns &[]ResultColumn) []ResultColumn { return columns.clone() }
