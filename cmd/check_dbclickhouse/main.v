module main

import dbclickhouse

fn main() {
	mut reader := dbclickhouse.new_row_reader(0, 1)
	data := '["n"]\n["UInt64"]\n[18446744073709551615]\n'.bytes()
	reader.push(&data) or { panic(err) }
	result := reader.finish() or { panic(err) }
	assert result.rows[0][0].text == '18446744073709551615'
	statement := '-- leading\nBEGIN'.to_owned()
	assert dbclickhouse.transaction_statement(&statement)
	println('dbclickhouse smoke passed')
}
