module dbmanager

import dbsql
import strconv

pub fn (m &DbManager) server_version(id &string) !u32 {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	if pool.driver() != .postgres { return failure(.invalid_input, 'not a PostgreSQL data source') }
	rows := pool.rows_text('SHOW server_version_num', 1)!
	value := first_value(&rows, 0) or { return failure(.internal, 'no server version') }
	parsed := strconv.parse_uint(value.trim_space(), 10, 32) or { return failure(.internal, 'no server version') }
	return u32(parsed)
}

pub fn (m &DbManager) create_database(target &string, template &string, statement &string) ! {
	id, _ := split_target(target)
	source := m.source(&id)!
	if source.read_only { return failure(.permission_denied, 'the data source is read-only') }
	disconnect := '${id}:${*template}'
	m.disconnect(&disconnect, false)
	mut pool := m.pool(&id)!
	defer { pool.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	pool.query(&QueryRequest{ kind: .execute, statement: statement.clone() }, &cancel)!
	m.remember_statement(&id, statement)
}

pub fn (m &DbManager) drop_database(target &string, database &string, statement &string) ! {
	id, _ := split_target(target)
	source := m.source(&id)!
	if source.read_only { return failure(.permission_denied, 'the data source is read-only') }
	all := m.databases(&id)!
	if all.current == *database {
		return failure(.invalid_input, 'the data source connects to ${*database}; it cannot drop it')
	}
	disconnect := '${id}:${*database}'
	m.disconnect(&disconnect, false)
	mut pool := m.pool(&id)!
	defer { pool.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	pool.query(&QueryRequest{ kind: .execute, statement: statement.clone() }, &cancel)!
	m.remember_statement(&id, statement)
}

pub fn (m &DbManager) databases(target &string) !Databases {
	id, _ := split_target(target)
	source := m.source(&id)!
	system := source.introspection.show_system
	mut pool := m.pool(&id)!
	defer { pool.drop() }
	if pool.driver() == .jdbc && is_duckdb(&source) {
		rows := pool.metadata(['catalogs'])!
		mut current := ''
		mut names := []string{}
		for i in 0 .. rows.len {
			if rows[i].len != 2 { continue }
			name := value_at(rows[i].clone(), 0) or { continue }
			if text_at(rows[i].clone(), 1) == '1' {
				current = name.clone()
				names.prepend(name.clone())
			} else if system || name != 'system' {
				names << name.clone()
			}
		}
		return Databases{ current: current, names: names }
	}
	if pool.driver() == .sql_server {
		current_rows := pool.rows_text('SELECT DB_NAME()', 1)!
		query := dbsql.sqlserver_databases()
		name_rows := pool.rows(&query, max_meta_rows)!
		return Databases{ current: first_value(&current_rows, 0) or { '' }, names: cells(&name_rows, 0) }
	}
	if pool.driver() == .snowflake {
		current_rows := pool.rows_text('SELECT CURRENT_DATABASE()', 1)!
		name_rows := pool.rows_text('SHOW TERSE DATABASES', max_meta_rows)!
		return Databases{ current: first_value(&current_rows, 0) or { '' }, names: cells(&name_rows, 1) }
	}
	if pool.driver() != .postgres {
		return failure(.invalid_input, 'this data source does not list databases')
	}
	current_rows := pool.rows_text('SELECT current_database()', 1)!
	current := first_value(&current_rows, 0) or { '' }
	query := dbsql.databases(source.introspection.show_templates)
	name_rows := pool.rows(&query, max_meta_rows)!
	mut names := []string{}
	for value in cells(&name_rows, 0) {
		if system || value == current || value !in dbsql.internal_databases {
			names << value.clone()
		}
	}
	if current !in names { names.prepend(current.clone()) }
	return Databases{ current: current, names: names }
}

pub fn (m &DbManager) database_catalog(target &string, database &string) ![]CatalogSchema {
	id, _ := split_target(target)
	mut pool := m.pool(&id)!
	defer { pool.drop() }
	source := m.source(&id)!
	if pool.driver() == .jdbc && is_duckdb(&source) { return duckdb_catalog(&pool, database) }
	if pool.driver() != .snowflake {
		return failure(.invalid_input, 'this data source does not list other databases')
	}
	d := m.deps()
	schemas := d.snowflake_catalog(&d.context, pool.spec().handle, database)!
	d.catalog_put(&d.context, m.catalog_scope(), &id, database, &schemas) or {}
	return schemas.clone()
}

pub fn (m &DbManager) saved_catalog(target &string) !OptionalCatalog {
	id, _ := split_target(target)
	d := m.deps()
	return d.catalog_load(&d.context, m.catalog_scope(), &id)
}

pub fn (m &DbManager) retain_catalog(target &string, databases []string) ! {
	id, _ := split_target(target)
	d := m.deps()
	return d.catalog_retain(&d.context, m.catalog_scope(), &id, &databases)
}

pub fn (m &DbManager) session_context(id &string) !SessionContext {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	if pool.driver() != .snowflake {
		return failure(.invalid_input, 'this data source has no warehouse or role')
	}
	d := m.deps()
	return d.snowflake_session(&d.context, pool.spec().handle)
}

pub fn (m &DbManager) schemas(id &string) ![]string {
	source := m.source(id)!
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	if pool.driver() == .snowflake {
		return d.snowflake_schemas(&d.context, pool.spec().handle, source.introspection.show_system)
	}
	mut rows := [][]Cell{}
	if pool.driver() == .jdbc {
		rows = pool.metadata(['schemas'])!
	} else {
		query := dbsql.schemas(pool.driver(), source.introspection.show_system)
		rows = pool.rows(&query, max_meta_rows)!
	}
	return cells(&rows, 0)
}

pub fn (m &DbManager) tables(id &string, schema &string) ![]TableInfo {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	if pool.driver() == .snowflake {
		return d.snowflake_tables(&d.context, pool.spec().handle, schema)
	}
	mut rows := [][]Cell{}
	if pool.driver() == .jdbc {
		rows = pool.metadata(['tables', schema.clone()])!
	} else {
		query := dbsql.tables(pool.driver(), schema.clone())
		rows = pool.rows(&query, max_meta_rows)!
	}
	mut out := []TableInfo{}
	for i in 0 .. rows.len {
		name := value_at(rows[i].clone(), 0) or { continue }
		out << TableInfo{ name: name, kind: table_kind_from_catalog(value_at(rows[i].clone(), 1)), comment: nonempty_at(rows[i].clone(), 2) }
	}
	return out.clone()
}

fn (m &DbManager) duckdb_catalog_pool(id &string) !Pool {
	source := m.source(id)!
	if *id != source.id || source.driver != .jdbc || source.vendor != 'duckdb' {
		return failure(.invalid_input, 'Catalog browsing requires a DuckDB data source')
	}
	return m.pool(id)
}

pub fn (m &DbManager) catalog_table_details(id &string, catalog &string, schema &string, table &string) !TableDetails {
	mut pool := m.duckdb_catalog_pool(id)!
	defer { pool.drop() }
	return table_details_on(&pool, catalog.clone(), schema, table)
}

pub fn (m &DbManager) table_details(id &string, schema &string, table &string) !TableDetails {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	return table_details_on(&pool, none, schema, table)
}

fn columns_from_rows(rows &[][]Cell) []ColumnInfo {
	mut columns := []ColumnInfo{}
	for i in 0 .. rows.len {
		name := value_at(rows[i].clone(), 0) or { continue }
		columns << ColumnInfo{ name: name, data_type: text_at(rows[i].clone(), 1), nullable: flag_at(rows[i].clone(), 2), default_value: value_at(rows[i].clone(), 3), primary_key: flag_at(rows[i].clone(), 4), comment: nonempty_at(rows[i].clone(), 5) }
	}
	return columns.clone()
}

fn table_details_on(pool &Pool, catalog ?string, schema &string, table &string) !TableDetails {
	d := pool.deps()
	driver := pool.driver()
	if driver == .snowflake {
		return d.snowflake_details(&d.context, pool.spec().handle, schema, table)
	}
	mut rows := [][]Cell{}
	if driver == .jdbc {
		mut args := ['columns', schema.clone(), table.clone()]
		if cat := catalog { args << cat.clone() }
		rows = pool.metadata(args)!
	} else {
		query := dbsql.columns(driver, schema.clone(), table.clone())
		rows = pool.rows(&query, max_meta_rows)!
	}
	columns := columns_from_rows(&rows)
	if driver == .jdbc { return TableDetails{ columns: columns } }
	index_query := dbsql.indexes(driver, schema.clone(), table.clone())
	index_rows := pool.rows(&index_query, max_meta_rows)!
	mut indexes := []IndexInfo{}
	for i in 0 .. index_rows.len {
		name := value_at(index_rows[i].clone(), 0) or { continue }
		column := value_at(index_rows[i].clone(), 2) or { continue }
		if indexes.len > 0 && indexes[indexes.len - 1].name == name {
			indexes[indexes.len - 1].columns << column.clone()
		} else {
			indexes << IndexInfo{ name: name.clone(), unique: flag_at(index_rows[i].clone(), 1), columns: [column.clone()], key: key_kind_from_catalog(value_at(index_rows[i].clone(), 3)) }
		}
	}
	mut fk_rows := [][]Cell{}
	if driver !in [.clickhouse, .snowflake] {
		query := dbsql.table_foreign_keys(driver, schema.clone(), table.clone())
		fk_rows = pool.rows(&query, max_meta_rows) or { [][]Cell{} }
	}
	mut foreign_keys := group_foreign_keys(&fk_rows, &[]CompletionTable{})
	mut retained := []ForeignKey{}
	for i in 0 .. foreign_keys.len {
		if foreign_keys[i].ref_columns.len == 0 {
			query := dbsql.columns(driver, foreign_keys[i].ref_schema.clone(), foreign_keys[i].ref_table.clone())
			referenced := pool.rows(&query, max_meta_rows)!
			for j in 0 .. referenced.len {
				if flag_at(referenced[j].clone(), 4) {
					if name := value_at(referenced[j].clone(), 0) {
						foreign_keys[i].ref_columns << name.clone()
					}
				}
			}
		}
		if foreign_keys[i].columns.len == foreign_keys[i].ref_columns.len {
			retained << foreign_keys[i].clone()
		}
	}
	mut trigger_rows := [][]Cell{}
	if driver !in [.clickhouse, .snowflake] {
		query := dbsql.triggers(driver, schema.clone(), table.clone())
		trigger_rows = pool.rows(&query, max_meta_rows) or { [][]Cell{} }
	}
	mut triggers := []TriggerInfo{}
	for i in 0 .. trigger_rows.len {
		name := value_at(trigger_rows[i].clone(), 0) or { continue }
		if driver == .sqlite {
			timing, events := dbsql.sqlite_trigger_event(text_at(trigger_rows[i].clone(), 1))
			triggers << TriggerInfo{ name: name.clone(), timing: timing, events: events }
		} else {
			triggers << TriggerInfo{ name: name.clone(), timing: text_at(trigger_rows[i].clone(), 1), events: text_at(trigger_rows[i].clone(), 2) }
		}
	}
	mut comment := ?string(none)
	if query := dbsql.table_comment(driver, schema.clone(), table.clone()) {
		if result := pool.rows(&query, 1) {
			if result.len > 0 { comment = nonempty_at(result[0].clone(), 0) }
		}
	}
	mut details := TableDetails{ comment: comment, columns: columns, indexes: indexes, foreign_keys: retained, triggers: triggers }
	if query := dbsql.table_properties(driver, schema.clone(), table.clone()) {
		if result := catalog_rows(pool, &query) {
			if result.len > 0 { read_table_properties(mut details, result[0].clone()) }
		}
	}
	return details.clone()
}

pub fn (m &DbManager) table_grants(id &string, schema &string, table &string) ![]TableGrant {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	query := dbsql.table_grants(pool.driver(), schema.clone(), table.clone()) or { return []TableGrant{} }
	rows := pool.rows(&query, max_meta_rows)!
	mut out := []TableGrant{}
	for i in 0 .. rows.len {
		grantee := value_at(rows[i].clone(), 0) or { continue }
		privilege := value_at(rows[i].clone(), 2) or { continue }
		out << TableGrant{ grantee: grantee, grantor: nonempty_at(rows[i].clone(), 1), privilege: privilege.to_upper_ascii(), grantable: flag_at(rows[i].clone(), 3) }
	}
	return out.clone()
}

pub fn (m &DbManager) schema_objects(id &string, schema &string) !SchemaObjects {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	driver := pool.driver()
	if driver == .snowflake { return d.snowflake_objects(&d.context, pool.spec().handle, schema) }
	mut out := SchemaObjects{}
	if query := dbsql.routines(driver, schema.clone()) {
		rows := catalog_rows(&pool, &query)!
		for i in 0 .. rows.len {
			name := value_at(rows[i].clone(), 0) or { continue }
			kind := if text_at(rows[i].clone(), 1) == 'procedure' {
				DbObjectKind.procedure
			} else {
				DbObjectKind.function
			}
			returns := if kind == .function {
				nonempty_at(rows[i].clone(), 3)
			} else {
				?string(none)
			}
			out.routines << RoutineInfo{ name: name, kind: kind, arguments: text_at(rows[i].clone(), 2), returns: returns }
		}
	}
	if query := dbsql.packages(driver, schema.clone()) {
		rows := pool.rows(&query, max_meta_rows)!
		for i in 0 .. rows.len {
			if name := value_at(rows[i].clone(), 0) {
				out.packages << PackageInfo{ name: name.clone() }
			}
		}
	}
	if query := dbsql.sequences(driver, schema.clone()) {
		rows := pool.rows(&query, max_meta_rows)!
		for i in 0 .. rows.len {
			if name := value_at(rows[i].clone(), 0) {
				out.sequences << SequenceInfo{ name: name.clone(), data_type: text_at(rows[i].clone(), 1) }
			}
		}
	}
	return out.clone()
}

pub fn (m &DbManager) completion(id &string) !CompletionModel {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	driver := pool.driver()
	if driver == .jdbc { return d.jdbc_completion(&d.context, pool.spec().handle, id) }
	mut default_schema := 'main'
	if query := dbsql.current_schema(driver) {
		rows := pool.rows(&query, 1)!
		default_schema = first_value(&rows, 0) or { '' }
	}
	mut tables := []CompletionTable{}
	mut rows := [][]Cell{}
	if driver == .snowflake {
		tables = d.snowflake_completion(&d.context, pool.spec().handle)!
	} else if default_schema != '' {
		only := dbsql.CompletionScope(dbsql.Only{ schema: default_schema.clone() })
		query := dbsql.completion_columns(driver, &only)
		rows = pool.rows(&query, max_schema_completion_rows)!
		except := dbsql.CompletionScope(dbsql.Except{ schema: default_schema.clone() })
		rest_query := dbsql.completion_columns(driver, &except)
		rest := pool.rows(&rest_query, max_meta_rows)!
		for i in 0 .. rest.len { rows << rest[i].clone() }
	} else {
		all := dbsql.CompletionScope(dbsql.All{})
		query := dbsql.completion_columns(driver, &all)
		rows = pool.rows(&query, max_meta_rows)!
	}
	for i in 0 .. rows.len {
		schema := text_at(rows[i].clone(), 0)
		name := text_at(rows[i].clone(), 1)
		column_name := text_at(rows[i].clone(), 3)
		if name == '' || column_name == '' { continue }
		raw_comment := text_at(rows[i].clone(), 8)
		column := CompletionColumn{
			name:        column_name
			data_type:   text_at(rows[i].clone(), 4)
			nullable:    flag_at(rows[i].clone(), 5)
			primary_key: flag_at(rows[i].clone(), 6)
			has_default: flag_at(rows[i].clone(), 7)
			comment:     if raw_comment.trim_space() == '' {
				none
			} else {
				raw_comment.clone()
			}
		}
		if tables.len > 0 && tables[tables.len - 1].schema == schema && tables[tables.len - 1].name == name {
			tables[tables.len - 1].columns << column
		} else {
			tables << CompletionTable{ schema: schema, name: name, kind: table_kind_from_catalog(value_at(rows[i].clone(), 2)), columns: [column] }
		}
	}
	mut fk_rows := [][]Cell{}
	if driver !in [.clickhouse, .snowflake] {
		query := dbsql.foreign_keys(driver)
		fk_rows = pool.rows(&query, max_meta_rows) or { [][]Cell{} }
	}
	foreign_keys := group_foreign_keys(&fk_rows, &tables)
	return CompletionModel{ default_schema: default_schema, tables: tables, foreign_keys: foreign_keys }
}
