module dbmanager

import dbsql
import strconv

fn finish_definitions(definitions &[]string, schema &string, name &string) !string {
	if definitions.len == 0 { return failure(.not_found, '${*schema}.${*name}') }
	mut out := []string{}
	for definition in definitions {
		out << definition.trim_right(' \t\r\n').trim_right(';') + ';\n'
	}
	return out.join('\n')
}

pub fn (m &DbManager) object_ddl(id &string, schema &string, kind DbObjectKind, name &string) !string {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	if pool.driver() == .snowflake {
		definitions := d.snowflake_ddl(&d.context, pool.spec().handle, schema, kind, name)!
		return finish_definitions(&definitions, schema, name)
	}
	mut definitions := []string{}
	if kind == .package {
		for body in [false, true] {
			query := dbsql.package_ddl(pool.driver(), schema.clone(), name.clone(), body) or { continue }
			rows := pool.rows(&query, max_meta_rows) or {
				if body { continue }
				return err
			}
			for value in cells(&rows, 0) { definitions << value.clone() }
		}
	} else {
		definition := dbsql.object_ddl(pool.driver(), schema.clone(), kind, name.clone()) or { return failure(.invalid_input, 'no ${kind} objects in this database') }
		rows := pool.rows(&definition.query, max_meta_rows)!
		definitions = cells(&rows, definition.column)
	}
	return finish_definitions(&definitions, schema, name)
}

pub fn (m &DbManager) ddl(id &string, schema &string, name &string) !string {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	driver := pool.driver()
	if driver == .jdbc {
		return failure(.invalid_input, 'Custom JDBC sources do not provide vendor-specific DDL')
	}
	if driver == .sqlite {
		query := dbsql.sqlite_ddl(schema.clone(), name.clone())
		rows := pool.rows(&query, max_meta_rows)!
		definitions := cells(&rows, 0)
		return finish_definitions(&definitions, schema, name)
	}
	if driver in [.mysql, .clickhouse] {
		query := 'SHOW CREATE TABLE ' + dbsql.qualified(driver, schema.clone(), name.clone())
		rows := pool.rows(&query, 1)!
		definition := first_value(&rows, if driver == .mysql { 1 } else { 0 }) or { return failure(.not_found, '${*schema}.${*name}') }
		if driver == .mysql { return definition + ';\n' }
		return definition.trim_right(' \t\r\n').trim_right(';') + ';\n'
	}
	if driver == .sql_server {
		object := '${*schema}.${*name}'.replace("'", "''")
		query := "SELECT OBJECT_DEFINITION(OBJECT_ID('${object}'))"
		rows := pool.rows(&query, 1)!
		definition := first_value(&rows, 0) or { return failure(.not_found, '${*schema}.${*name}') }
		return definition + ';\n'
	}
	if driver == .oracle {
		schema_literal := dbsql.quote_literal(driver, schema.clone())
		name_literal := dbsql.quote_literal(driver, name.clone())
		query := "SELECT object_type FROM all_objects WHERE owner = ${schema_literal} AND object_name = ${name_literal} AND object_type IN ('TABLE', 'VIEW') AND ROWNUM = 1"
		rows := pool.rows(&query, 1)!
		kind := first_value(&rows, 0) or { return failure(.not_found, '${*schema}.${*name}') }
		definition_query := "SELECT DBMS_METADATA.GET_DDL('${kind.replace("'", "''")}', ${name_literal}, ${schema_literal}) FROM DUAL"
		definitions := pool.rows(&definition_query, 1)!
		definition := first_value(&definitions, 0) or { return failure(.not_found, '${*schema}.${*name}') }
		return definition.trim_right(' \t\r\n').trim_right(';') + ';\n'
	}
	if driver == .snowflake {
		prefix := if database := pool.spec().database_ident { database + '.' } else { '' }
		target := dbsql.quote_literal(driver, prefix + dbsql.qualified(driver, schema.clone(), name.clone()))
		for kind in ['TABLE', 'VIEW'] {
			query := "SELECT GET_DDL('${kind}', ${target})"
			rows := pool.rows(&query, 1) or {
				if kind == 'TABLE' { continue }
				return err
			}
			definition := first_value(&rows, 0) or { return failure(.not_found, '${*schema}.${*name}') }
			return definition.trim_right(' \t\r\n').trim_right(';') + ';\n'
		}
		return failure(.not_found, '${*schema}.${*name}')
	}
	return postgres_ddl(&pool, schema, name)
}

fn postgres_ddl(pool &Pool, schema &string, name &string) !string {
	query := dbsql.postgres_relation(schema.clone(), name.clone())
	relation := pool.rows(&query, 1)!
	if relation.len == 0 || relation[0].len != 4 {
		return failure(.not_found, '${*schema}.${*name}')
	}
	row := relation[0].clone()
	oid_text := value_at(&row, 0) or { return failure(.not_found, '${*schema}.${*name}') }
	kind := value_at(&row, 1) or { return failure(.not_found, '${*schema}.${*name}') }
	parsed := strconv.parse_uint(oid_text, 10, 32) or { return failure(.invalid_input, err.msg()) }
	oid := u32(parsed)
	owner := value_at(&row, 2)
	comment := value_at(&row, 3)
	if kind == 'v' || kind == 'm' {
		definition_query := 'SELECT pg_get_viewdef(${oid}, true)'
		rows := pool.rows(&definition_query, 1)!
		definition := first_value(&rows, 0) or { '' }
		what := if kind == 'm' { 'materialized view' } else { 'view' }
		target := dbsql.qualified(.postgres, schema.clone(), name.clone())
		return 'create ${what} ${target} as\n${definition.trim_right(' \t\r\n').trim_right(';')};\n'
	}
	columns_query := dbsql.postgres_ddl_columns(oid)
	column_rows := pool.rows(&columns_query, max_meta_rows)!
	mut columns := []dbsql.DdlColumn{}
	for i in 0 .. column_rows.len {
		values := column_rows[i].clone()
		column := value_at(&values, 0) or { continue }
		columns << dbsql.DdlColumn{ name: column, data_type: text_at(&values, 1), not_null: flag_at(&values, 2), default_value: value_at(&values, 3), comment: value_at(&values, 4) }
	}
	constraints_query := dbsql.postgres_ddl_constraints(oid)
	constraint_rows := pool.rows(&constraints_query, max_meta_rows)!
	mut constraints := []dbsql.DdlConstraint{}
	for i in 0 .. constraint_rows.len {
		values := constraint_rows[i].clone()
		constraint_name := value_at(&values, 0) or { continue }
		definition := value_at(&values, 1) or { continue }
		constraints << dbsql.DdlConstraint{ name: constraint_name, definition: definition }
	}
	indexes_query := dbsql.postgres_ddl_indexes(oid)
	index_rows := pool.rows(&indexes_query, max_meta_rows)!
	indexes := cells(&index_rows, 0)
	grants_query := dbsql.postgres_ddl_grants(oid)
	grant_rows := pool.rows(&grants_query, max_meta_rows)!
	mut grants := []dbsql.DdlGrant{}
	for i in 0 .. grant_rows.len {
		values := grant_rows[i].clone()
		grantee := value_at(&values, 0) or { continue }
		privilege := value_at(&values, 1) or { continue }
		grants << dbsql.DdlGrant{ grantee: grantee, privileges: privilege, grantable: flag_at(&values, 2) }
	}
	triggers_query := dbsql.postgres_ddl_triggers(oid)
	trigger_rows := pool.rows(&triggers_query, max_meta_rows)!
	extras := dbsql.DdlExtras{ comment: comment, owner: owner, grants: grants, triggers: cells(&trigger_rows, 0) }
	return dbsql.postgres_table_ddl(schema.clone(), name.clone(), columns, constraints, indexes, &extras)
}
