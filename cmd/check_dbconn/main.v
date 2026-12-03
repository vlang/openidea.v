module main

import dbconn

fn main() {
	text := 'a😀b'
	assert dbconn.fnv1a_utf16(&text) == u32(2412414209)
	assert dbconn.begin_statement(.mysql) == 'START TRANSACTION'
	mut result := dbconn.QueryResult{ rows: [[dbconn.text_cell('a😀b')]] }
	result.cap_cells(2)
	assert result.rows[0][0].text == 'a'
	assert result.truncated[0].length == 4
	println('dbconn smoke passed')
}
