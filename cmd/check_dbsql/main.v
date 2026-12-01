module main

import dbsql

fn main() {
	assert dbsql.table_page(.postgres, 'public', 'entries', none, [], 0, 20) ==
		'SELECT * FROM "public"."entries" LIMIT 21 OFFSET 0'
}
