module dbmanager

import dbsql

pub fn table_kind_from_catalog(kind ?string) DbTableKind {
	if value := kind {
		if value == 'view' { return .view }
		if value == 'materialized view' { return .materialized_view }
	}
	return .table
}

pub fn key_kind_from_catalog(value ?string) ?DbKeyKind {
	if v := value {
		if v == 'p' { return .primary }
		if v == 'u' { return .unique }
	}
	return none
}

pub fn persistence_from_catalog(value &string) ?DbPersistence {
	return match *value {
		'p' { DbPersistence.permanent }
		'u' { DbPersistence.unlogged }
		't' { DbPersistence.temporary }
		else { none }
	}
}

fn postgres_console_mode_changed() IError {
	return failure(.out_of_sync, 'PostgreSQL console transaction mode changed. Set the mode again before running SQL.')
}

fn optional_text(value ?string) ?string {
	if v := value { return v.clone() }
	return none
}

fn optional_console(value ?&ConsoleId) ?ConsoleId {
	if v := value { return v.clone() }
	return none
}

fn text_at(row &[]Cell, at int) string {
	if at < 0 || at >= row.len || row[at].is_null { return '' }
	return row[at].text.clone()
}

fn value_at(row &[]Cell, at int) ?string {
	if at < 0 || at >= row.len || row[at].is_null { return none }
	return row[at].text.clone()
}

fn nonempty_at(row &[]Cell, at int) ?string {
	value := value_at(row, at) or { return none }
	if value == '' { return none }
	return value.clone()
}

fn first_value(rows &[][]Cell, at int) ?string {
	if rows.len == 0 { return none }
	return value_at(rows[0].clone(), at)
}

fn cells(rows &[][]Cell, at int) []string {
	mut out := []string{}
	for i in 0 .. rows.len { if value := value_at(rows[i].clone(), at) { out << value.clone() } }
	return out.clone()
}

fn flag(value &Cell) bool { return !value.is_null && value.text in ['1', 't', 'true', 'YES'] }

fn flag_at(row &[]Cell, at int) bool { return at < row.len && flag(row[at].clone()) }

fn catalog_rows(pool &Pool, query &string) ![][]Cell {
	rows := pool.rows(query, max_meta_rows) or {
		original := DbError{ kind: error_kind(err), message: err.msg() }
		if pool.driver() == .postgres {
			if legacy := dbsql.postgres_legacy(query.clone()) {
				return pool.rows(&legacy, max_meta_rows) or { return original }
			}
		}
		return original
	}
	return rows.clone()
}

fn read_table_properties(mut details TableDetails, row &[]Cell) {
	details.owner = nonempty_at(row, 0)
	details.tablespace = nonempty_at(row, 1)
	details.access_method = nonempty_at(row, 2)
	mut options := []StorageOption{}
	raw := text_at(row, 3)
	for line in raw.split_into_lines() {
		if index := line.index('=') {
			options << StorageOption{ name: line[..index].clone(), value: line[index + 1..].clone() }
		}
	}
	details.storage_options = options
	details.partitioning = nonempty_at(row, 4)
	code := text_at(row, 5)
	details.persistence = persistence_from_catalog(&code)
}

fn group_foreign_keys(rows &[][]Cell, tables &[]CompletionTable) []ForeignKey {
	mut out := []ForeignKey{}
	mut constraints := []string{}
	for i in 0 .. rows.len {
		row := rows[i].clone()
		schema := value_at(row, 0) or { continue }
		table := value_at(row, 1) or { continue }
		constraint := value_at(row, 2) or { continue }
		column := value_at(row, 3) or { continue }
		ref_schema := value_at(row, 4) or { schema.clone() }
		ref_table := value_at(row, 5) or { continue }
		last := out.len - 1
		if last < 0 || constraints[last] != constraint || out[last].schema != schema || out[last].table != table {
			out << ForeignKey{ schema: schema.clone(), table: table.clone(), ref_schema: ref_schema, ref_table: ref_table }
			constraints << constraint.clone()
		}
		out[out.len - 1].columns << column.clone()
		if ref_column := value_at(row, 6) { out[out.len - 1].ref_columns << ref_column.clone() }
	}
	mut resolved := []ForeignKey{}
	for i in 0 .. out.len {
		if out[i].ref_columns.len == 0 {
			mut found := false
			for j in 0 .. tables.len {
				if tables[j].schema != out[i].ref_schema || tables[j].name != out[i].ref_table {
					continue
				}
				found = true
				for k in 0 .. tables[j].columns.len {
					if tables[j].columns[k].primary_key {
						out[i].ref_columns << tables[j].columns[k].name.clone()
					}
				}
				break
			}
			if !found && tables.len == 0 {
				resolved << out[i].clone()
				continue
			}
			if !found { continue }
		}
		if out[i].columns.len == out[i].ref_columns.len { resolved << out[i].clone() }
	}
	return resolved.clone()
}

fn tunneled(driver DbDriver) bool { return driver !in [.sqlite, .snowflake, .jdbc] }

fn default_port(driver DbDriver) u16 {
	return match driver {
		.postgres { 5432 }
		.mysql { 3306 }
		.sql_server { 1433 }
		.oracle { 1521 }
		.clickhouse { 8123 }
		.snowflake { 443 }
		else { 0 }
	}
}

fn tunnel_target(source &DataSource) (string, u16) {
	host := source.host.trim_space()
	return if host == '' { 'localhost' } else { host.clone() }, source.port or { default_port(source.driver) }
}

fn is_duckdb(source &DataSource) bool {
	return source.driver == .jdbc && (source.vendor == 'duckdb' || source.url.trim_space().to_lower_ascii().starts_with(duckdb_prefix))
}

const duckdb_prefix = 'jdbc:duckdb:'
const max_catalog_rows = u64(20000)

fn duckdb_catalog(pool &Pool, database &string) ![]CatalogSchema {
	name := dbsql.quote_literal(.jdbc, database.clone())
	query := 'SELECT schema_name AS schema, NULL::VARCHAR AS name, NULL::VARCHAR AS kind, NULL::VARCHAR AS comment FROM system.main.duckdb_schemas() WHERE database_name = ${name} UNION ALL SELECT table_schema, table_name, lower(table_type), table_comment FROM system.information_schema.tables WHERE table_catalog = ${name} ORDER BY name NULLS FIRST, schema LIMIT ${max_catalog_rows}'
	rows := pool.rows(&query, max_catalog_rows)!
	mut names := []string{}
	mut grouped := map[string][]TableInfo{}
	for i in 0 .. rows.len {
		schema := value_at(rows[i].clone(), 0) or { continue }
		if schema !in grouped {
			grouped[schema.clone()] = []TableInfo{}
			names << schema.clone()
		}
		if table := value_at(rows[i].clone(), 1) {
			mut existing := grouped[schema].clone()
			existing << TableInfo{ name: table.clone(), kind: table_kind_from_catalog(value_at(rows[i].clone(), 2)), comment: nonempty_at(rows[i].clone(), 3) }
			grouped[schema.clone()] = existing
		}
	}
	names.sort()
	mut out := []CatalogSchema{}
	for schema_name in names {
		out << CatalogSchema{ name: schema_name.clone(), tables: grouped[schema_name].clone() }
	}
	return out.clone()
}

pub fn split_target(target &string) (string, ?string) {
	if index := target.index(':') {
		id := target[..index].clone()
		if index == target.len - 1 { return id, none }
		return id, target[index + 1..].clone()
	}
	return target.clone(), none
}

fn reject_duck_lake_password(password ?string) ! {
	if value := password {
		if value != '' {
			return failure(.invalid_input, 'DuckLake uses a catalog file or named secret without a JDBC or SSH password')
		}
	}
}

fn through_tunnel(e IError, source &DataSource, via ?string) IError {
	if host := via {
		if error_kind(e) == .io {
			port := source.port or { default_port(source.driver) }
			return failure(.io, '${e.msg()} through the SSH tunnel (${source.host}:${port} as seen from ${host})')
		}
	}
	return failure(error_kind(e), e.msg())
}
