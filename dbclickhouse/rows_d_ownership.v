module dbclickhouse

import dbconn

pub struct RowReader {
mut:
	skip          u64
	max_rows      u64
	pending       []u8
	names         []string
	types         []string
	has_names     bool
	has_types     bool
	rows          [][]dbconn.Cell
	more          bool
	exception     string
	has_exception bool
}

pub fn new_row_reader(skip u64, max_rows u64) RowReader {
	return RowReader{ skip: skip, max_rows: max_rows }
}

pub fn (mut r RowReader) push(chunk &[]u8) ! {
	r.pending << chunk.clone()
	buffer := r.pending.clone()
	r.pending = []u8{}
	mut start := 0
	for i, b in buffer {
		if b == `\n` {
			part := buffer[start..i].clone()
			r.line(&part) or { return err }
			start = i + 1
		}
	}
	r.pending = buffer[start..].clone()
}

fn header_strings(values &[]string) ![]string {
	mut out := []string{}
	for value in *values {
		text := decoded_string(&value) or { return protocol('invalid ClickHouse result header: ${err.msg()}') }
		out << text
	}
	return out
}

pub fn (mut r RowReader) line(line &[]u8) ! {
	if r.has_exception {
		if r.exception.len < 16384 { r.exception += dbconn.bytes_text(line.clone(), .text) + '\n' }
		return
	}
	text := line.bytestr().trim(' \t\r\n\v\f')
	if text.len == 0 { return }
	if text[0] != `[` {
		r.exception = dbconn.bytes_text(line.clone(), .text) + '\n'
		r.has_exception = true
		return
	}
	if r.has_names && r.has_types {
		if r.skip > 0 {
			r.skip--
			return
		}
		if u64(r.rows.len) >= r.max_rows {
			r.more = true
			return
		}
	}
	values := raw_array(&text) or {
		r.exception = dbconn.bytes_text(line.clone(), .text) + '\n'
		r.has_exception = true
		return
	}
	if !r.has_names {
		r.names = header_strings(&values) or { return err }
		r.has_names = true
		return
	}
	if !r.has_types {
		r.types = header_strings(&values) or { return err }
		r.has_types = true
		return
	}
	if values.len != r.names.len {
		return protocol('ClickHouse result row width does not match its metadata')
	}
	mut row := []dbconn.Cell{}
	for value in values {
		if value == 'null' {
			row << dbconn.null_cell()
		} else if value.starts_with('"') {
			decoded := decoded_string(&value) or { return protocol(err.msg()) }
			row << dbconn.text_cell(decoded)
		} else {
			row << dbconn.text_cell(value.clone())
		}
	}
	r.rows << row
}

pub fn (mut r RowReader) finish() !DecodedResult {
	rest := r.pending.clone()
	r.pending = []u8{}
	r.line(&rest) or { return err }
	if r.has_exception {
		detail := exception_text(&r.exception)
		return invalid('ClickHouse: ' + if session_not_found(&detail) {
			session_lost
		} else {
			detail.clone()
		})
	}
	if !r.has_names { return DecodedResult{} }
	if r.types.len != r.names.len {
		return protocol('ClickHouse result types do not match its columns')
	}
	mut columns := []dbconn.ResultColumn{}
	for i, name in r.names {
		columns << dbconn.ResultColumn{ name: name.clone(), type_name: r.types[i].clone() }
	}
	return DecodedResult{ columns: columns, rows: r.rows.clone(), has_more: r.more }
}
