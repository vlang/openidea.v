module dbsql

import strings

// Unicode White_Space is the delimiter set used by Rust's str trim and split_whitespace.
const rust_whitespace = ' \t\n\v\f\r\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000'

pub enum DbDriver {
	sqlite
	postgres
	mysql
	sql_server
	clickhouse
	oracle
	snowflake
	jdbc
}

pub enum DbObjectKind {
	function
	procedure
	package
	trigger
	sequence
}

pub fn quote_ident(driver DbDriver, name string) string {
	return match driver {
		.clickhouse { '`${name.replace('\\', '\\\\').replace('`', '\\`')}`' }
		.mysql { '`${name.replace('`', '``')}`' }
		.sql_server { '[${name.replace(']', ']]')}]' }
		else { '"${name.replace('"', '""')}"' }
	}
}

pub fn quote_literal(driver DbDriver, value string) string {
	escaped := value.replace("'", "''")
	if driver in [.mysql, .clickhouse, .snowflake] {
		return "'${escaped.replace('\\', '\\\\')}'"
	}
	return "'${escaped}'"
}

fn literal_or_null(driver DbDriver, value ?string) string {
	if text := value {
		return quote_literal(driver, text)
	}
	return 'NULL'
}

pub fn qualified(driver DbDriver, schema string, table string) string {
	if schema == '' {
		return quote_ident(driver, table)
	}
	return '${quote_ident(driver, schema)}.${quote_ident(driver, table)}'
}

pub struct SortKey {
pub:
	column     string
	descending bool
}

// table_select also serves JDBC callers that supply their own identifier quoter.
pub fn table_select(qualified_name string, filter ?string, sort []SortKey, quote fn (string) string) string {
	mut statement := strings.new_builder(128)
	statement.write_string('SELECT * FROM ${qualified_name}')
	if predicate := filter {
		mut condition := predicate.trim(rust_whitespace)
		if condition.starts_with('WHERE ') || condition.starts_with('where ') {
			condition = condition[6..]
		}
		if end := condition.index(';') {
			condition = condition[..end]
		}
		condition = condition.trim(rust_whitespace)
		if condition != '' {
			statement.write_string(' WHERE ${condition}')
		}
	}
	for idx, key in sort {
		statement.write_string(if idx == 0 { ' ORDER BY ' } else { ', ' })
		statement.write_string(quote(key.column))
		if key.descending {
			statement.write_string(' DESC')
		}
	}
	return statement.str()
}

// table_page requests one extra row to detect another page.
pub fn table_page(driver DbDriver, schema string, table string, filter ?string, sort []SortKey, offset u64, limit u64) string {
	select_query := table_select(qualified(driver, schema, table), filter, sort, fn [driver] (name string) string {
		return quote_ident(driver, name)
	})
	size := limit + 1
	return match driver {
		.sql_server {
			order := if sort.len == 0 { ' ORDER BY (SELECT 1)' } else { '' }
			'${select_query}${order} OFFSET ${offset} ROWS FETCH NEXT ${size} ROWS ONLY'
		}
		.oracle { '${select_query} OFFSET ${offset} ROWS FETCH FIRST ${size} ROWS ONLY' }
		else { '${select_query} LIMIT ${size} OFFSET ${offset}' }
	}
}

pub struct CellValue {
pub:
	column string
	value  ?string
}

pub struct Update {
pub:
	key    []CellValue
	values []CellValue
}

pub struct Insert {
pub:
	values []CellValue
}

pub struct Delete {
pub:
	key []CellValue
}

pub type DbRowEdit = Delete | Insert | Update

fn where_key(driver DbDriver, key []CellValue) string {
	mut predicates := []string{cap: key.len}
	for cell in key {
		column := quote_ident(driver, cell.column)
		if value := cell.value {
			predicates << '${column} = ${quote_literal(driver, value)}'
		} else {
			predicates << '${column} IS NULL'
		}
	}
	return predicates.join(' AND ')
}

pub fn edit_statement(driver DbDriver, schema string, table string, edit &DbRowEdit) !string {
	if driver == .jdbc {
		return error('Custom JDBC table editing is unsupported')
	}
	if driver == .clickhouse {
		return error('ClickHouse table editing is unsupported: primary keys do not uniquely identify rows and edits require transactions')
	}
	target := qualified(driver, schema, table)
	return match edit {
		Update {
			if edit.key.len == 0 {
				return error('rows can only be updated in tables with a primary key')
			}
			if edit.values.len == 0 {
				return error('nothing to update')
			}
			mut assignments := []string{cap: edit.values.len}
			for cell in edit.values {
				assignments << '${quote_ident(driver, cell.column)} = ${literal_or_null(driver, cell.value)}'
			}
			'UPDATE ${target} SET ${assignments.join(', ')} WHERE ${where_key(driver, edit.key)}'
		}
		Insert {
			if edit.values.len == 0 {
				return match driver {
					.mysql { 'INSERT INTO ${target} () VALUES ()' }
					.oracle { return error('Oracle needs at least one column value to insert') }
					.snowflake {
						return error('Snowflake needs at least one column value to insert')
					}
					else { 'INSERT INTO ${target} DEFAULT VALUES' }
				}
			}
			mut cols := []string{cap: edit.values.len}
			mut vals := []string{cap: edit.values.len}
			for cell in edit.values {
				cols << quote_ident(driver, cell.column)
				vals << literal_or_null(driver, cell.value)
			}
			'INSERT INTO ${target} (${cols.join(', ')}) VALUES (${vals.join(', ')})'
		}
		Delete {
			if edit.key.len == 0 {
				return error('rows can only be deleted in tables with a primary key')
			}
			'DELETE FROM ${target} WHERE ${where_key(driver, edit.key)}'
		}
	}
}

pub fn sqlite_trigger_event(statement string) (string, string) {
	words := statement.to_upper_ascii().split_any(rust_whitespace).filter(it != '')
	mut timing := 'after'
	if 'BEFORE' in words {
		timing = 'before'
	} else {
		for i in 1 .. words.len {
			if words[i - 1] == 'INSTEAD' && words[i] == 'OF' {
				timing = 'instead of'
				break
			}
		}
	}
	for event in ['INSERT', 'UPDATE', 'DELETE'] {
		if event in words {
			return timing, event.to_lower()
		}
	}
	return timing, ''
}
