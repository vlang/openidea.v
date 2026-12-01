module dbsql

import strings

pub fn postgres_legacy(query string) ?string {
	// PostgreSQL before 11 has proisagg/proiswindow. Table access methods and
	// partitioned tables also require newer catalogs.
	legacy := query.replace("CASE WHEN p.prokind = 'p' THEN 'procedure' ELSE 'function' END", "'function'")
		.replace("p.prokind IN ('f', 'p')", 'NOT p.proisagg AND NOT p.proiswindow')
		.replace(' LEFT JOIN pg_am am ON am.oid = c.relam', '')
		.replace('am.amname', 'NULL')
		.replace('pg_get_partkeydef(c.oid)', 'NULL')
		.replace("c.relkind IN ('r', 'p')", "c.relkind = 'r'")
	if legacy != query {
		return legacy
	}
	return none
}

pub fn package_ddl(driver DbDriver, schema string, name string, body bool) ?string {
	if driver != .oracle {
		return none
	}
	kind := if body { 'PACKAGE_BODY' } else { 'PACKAGE' }
	return "SELECT DBMS_METADATA.GET_DDL('${kind}', ${quote_literal(driver, name)}, ${quote_literal(driver, schema)}) FROM DUAL"
}

pub struct ObjectDdl {
pub:
	query  string
	column int
}

pub fn object_ddl(driver DbDriver, schema string, kind DbObjectKind, name string) ?ObjectDdl {
	s := quote_literal(driver, schema)
	n := quote_literal(driver, name)
	target := qualified(driver, schema, name)
	match driver {
		.sqlite {
			if kind == .trigger {
				return ObjectDdl{ query: "SELECT sql FROM ${quote_ident(driver, schema)}.sqlite_master WHERE type = 'trigger' AND name = ${n}" }
			}
		}
		.postgres {
			query := match kind {
				.function, .procedure {
					'SELECT pg_get_functiondef(p.oid) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = ${s} AND p.proname = ${n} ORDER BY pg_get_function_identity_arguments(p.oid)'
				}
				.trigger {
					'SELECT pg_get_triggerdef(t.oid, true) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace WHERE NOT t.tgisinternal AND n.nspname = ${s} AND t.tgname = ${n}'
				}
				.sequence {
					"SELECT format(E'create sequence %s\\n    as %s\\n    increment by %s\\n    minvalue %s\\n    maxvalue %s\\n    start with %s%s', ${quote_literal(driver, target)}, data_type, increment_by, min_value, max_value, start_value, CASE WHEN cycle THEN E'\\n    cycle' ELSE '' END) FROM pg_sequences WHERE schemaname = ${s} AND sequencename = ${n}"
				}
				else { return none }
			}
			return ObjectDdl{ query: query }
		}
		.mysql {
			if kind in [.function, .procedure, .trigger] {
				return ObjectDdl{
					query:  'SHOW CREATE ${kind.str().to_upper()} ${target}'
					column: 2
				}
			}
		}
		.oracle {
			query := match kind {
				.function, .procedure, .trigger {
					"SELECT DBMS_METADATA.GET_DDL('${kind.str().to_upper()}', ${n}, ${s}) FROM DUAL"
				}
				.sequence {
					"SELECT 'create sequence ' || ${n} || E'\\n    increment by ' || increment_by || E'\\n    minvalue ' || min_value || E'\\n    maxvalue ' || max_value || E'\\n    start with ' || last_number || CASE WHEN cycle_flag = 'Y' THEN E'\\n    cycle' ELSE '' END FROM all_sequences WHERE sequence_owner = ${s} AND sequence_name = ${n}"
				}
				else { return none }
			}
			return ObjectDdl{ query: query }
		}
		else {}
	}
	return none
}

pub struct DdlColumn {
pub:
	name          string
	data_type     string
	not_null      bool
	default_value ?string
	comment       ?string
}

pub struct DdlConstraint {
pub:
	name       string
	definition string
}

pub struct DdlGrant {
pub:
	grantee    string
	privileges string
	grantable  bool
}

pub struct DdlExtras {
pub:
	comment  ?string
	owner    ?string
	grants   []DdlGrant
	triggers []string
}

pub fn postgres_table_ddl(schema string, table string, columns []DdlColumn, constraints []DdlConstraint, indexes []string, extras &DdlExtras) string {
	driver := DbDriver.postgres
	target := qualified(driver, schema, table)
	mut out := strings.new_builder(256)
	out.write_string('create table ${target}\n(\n')
	mut items := []string{cap: columns.len + constraints.len}
	for col in columns {
		mut definition := '    ${quote_ident(driver, col.name)} ${col.data_type}'
		if value := col.default_value {
			definition += ' default ${value}'
		}
		if col.not_null {
			definition += ' not null'
		}
		items << definition
	}
	for constraint in constraints {
		items << '    constraint ${quote_ident(driver, constraint.name)} ${constraint.definition}'
	}
	out.write_string(items.join(',\n'))
	out.write_string('\n);\n')
	if comment := extras.comment {
		out.write_string('\ncomment on table ${target} is ${quote_literal(driver, comment)};\n')
	}
	for col in columns {
		if comment := col.comment {
			out.write_string('\ncomment on column ${target}.${quote_ident(driver, col.name)} is ${quote_literal(driver, comment)};\n')
		}
	}
	if owner := extras.owner {
		out.write_string('\nalter table ${target}\n    owner to ${quote_ident(driver, owner)};\n')
	}
	if extras.grants.len != 0 {
		out.write_u8(10)
	}
	for grant in extras.grants {
		to := if grant.grantee == 'PUBLIC' { 'public' } else { quote_ident(driver, grant.grantee) }
		option := if grant.grantable { ' with grant option' } else { '' }
		out.write_string('grant ${grant.privileges} on ${target} to ${to}${option};\n')
	}
	for index in indexes {
		out.write_string('\n${index.trim_right(rust_whitespace).trim_right(';')};\n')
	}
	for trigger in extras.triggers {
		out.write_string('\n${trigger.trim_right(rust_whitespace).trim_right(';')};\n')
	}
	return out.str()
}
