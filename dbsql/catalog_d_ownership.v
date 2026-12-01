// Native port of crates/ide-db/src/sql.rs from OpenIDEA (Apache-2.0).

module dbsql

pub const internal_databases = ['rdsadmin', 'azure_maintenance', 'azure_sys', 'cloudsqladmin']

pub const completion_row_cap = 50_000

const snowflake_type = "CASE WHEN data_type = 'NUMBER' THEN 'NUMBER(' || numeric_precision || ',' || numeric_scale || ')' \
WHEN data_type = 'TEXT' THEN 'VARCHAR(' || character_maximum_length || ')' \
WHEN data_type LIKE 'TIME%' THEN data_type || '(' || datetime_precision || ')' ELSE data_type END"

/// PostgreSQL databases one can connect to; template databases only with `templates`.
pub fn databases(templates bool) string {
	return if templates {
		'SELECT datname FROM pg_database WHERE datallowconn ORDER BY datname'
	} else {
		'SELECT datname FROM pg_database WHERE NOT datistemplate AND datallowconn ORDER BY datname'
	}
}

/// Databases available to this login; offline/restoring databases cannot be selected.
pub fn sqlserver_databases() string {
	return 'SELECT name FROM sys.databases WHERE state = 0 AND HAS_DBACCESS(name) = 1 ORDER BY name'
}

pub fn schemas(driver DbDriver, system bool) string {
	if system {
		if driver == .clickhouse { return 'SELECT name FROM system.databases ORDER BY name' }

		if driver == .postgres {
			return "SELECT nspname FROM pg_catalog.pg_namespace \
WHERE nspname NOT LIKE 'pg\\_toast%' AND nspname NOT LIKE 'pg\\_temp%' \
AND has_schema_privilege(nspname, 'USAGE') ORDER BY 1"
		}

		if driver == .mysql {
			return 'SELECT schema_name FROM information_schema.schemata ORDER BY 1'
		}

		if driver == .sql_server {
			return 'SELECT SCHEMA_NAME FROM INFORMATION_SCHEMA.SCHEMATA ORDER BY 1'
		}

		if driver == .snowflake {
			return 'SELECT schema_name FROM information_schema.schemata ORDER BY 1'
		}

		if driver == .oracle { return 'SELECT username FROM all_users ORDER BY username' }
	}

	return match driver {
		.jdbc { panic('JDBC introspection uses DatabaseMetaData') }
		.sqlite { "SELECT name FROM pragma_database_list WHERE name <> 'temp' ORDER BY seq" }
		.clickhouse {
			"SELECT name FROM system.databases WHERE lower(name) NOT IN ('system', 'information_schema') ORDER BY name"
		}
		// `information_schema.schemata` lists only owned schemas before PostgreSQL 10 (and on servers
		// built on such a core): a read-only account would see none. Any schema it may use is listed.
		.snowflake {
			"SELECT schema_name FROM information_schema.schemata WHERE schema_name <> 'INFORMATION_SCHEMA' ORDER BY 1"
		}
		.oracle {
			"SELECT username FROM all_users WHERE username NOT IN \
('CTXSYS', 'DBSFWUSER', 'DVSYS', 'GSMADMIN_INTERNAL', 'LBACSYS', 'MDDATA', 'MDSYS', 'OLAPSYS', \
'OUTLN', 'SYS', 'SYSTEM', 'XDB', 'XS\$NULL') ORDER BY username"
		}
		.postgres {
			"SELECT nspname FROM pg_catalog.pg_namespace \
WHERE nspname NOT IN ('pg_catalog', 'information_schema') \
AND nspname NOT LIKE 'pg\\_toast%' AND nspname NOT LIKE 'pg\\_temp%' \
AND has_schema_privilege(nspname, 'USAGE') ORDER BY 1"
		}
		.mysql {
			"SELECT schema_name FROM information_schema.schemata \
WHERE schema_name NOT IN ('information_schema', 'mysql', 'performance_schema', 'sys') ORDER BY 1"
		}
		.sql_server {
			"SELECT SCHEMA_NAME FROM INFORMATION_SCHEMA.SCHEMATA \
WHERE SCHEMA_NAME NOT IN ('sys', 'INFORMATION_SCHEMA', 'guest') ORDER BY 1"
		}
	}
}

/// Rows: `name, kind, comment` where kind is `table`, `view` or `materialized view`.
pub fn tables(driver DbDriver, schema string) string {
	return match driver {
		.jdbc { panic('JDBC introspection uses DatabaseMetaData') }
		.clickhouse {
			"SELECT name, CASE engine WHEN 'View' THEN 'view' WHEN 'MaterializedView' THEN 'materialized view' \
WHEN 'WindowView' THEN 'view' ELSE 'table' END, comment FROM system.tables \
WHERE database = ${quote_literal(driver, schema)} AND is_temporary = 0 ORDER BY name"
		}
		.sqlite {
			"SELECT name, type, NULL FROM ${quote_ident(driver, schema)}.sqlite_master WHERE type IN ('table', 'view') \
AND name NOT LIKE 'sqlite\\_%' ESCAPE '\\' ORDER BY name"
		}
		.snowflake {
			"SELECT table_name, CASE table_type WHEN 'VIEW' THEN 'view' WHEN 'MATERIALIZED VIEW' THEN 'materialized view' \
ELSE 'table' END, comment FROM information_schema.tables WHERE table_schema = ${quote_literal(driver, schema)} ORDER BY 1"
		}
		.oracle {
			"SELECT table_name, CASE WHEN table_type = 'VIEW' THEN 'view' ELSE 'table' END, comments \
FROM all_tab_comments WHERE owner = ${quote_literal(driver, schema)} ORDER BY 1"
		}
		.postgres {
			"SELECT c.relname, CASE c.relkind WHEN 'v' THEN 'view' WHEN 'm' THEN 'materialized view' ELSE 'table' END, \
obj_description(c.oid, 'pg_class') \
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace \
WHERE n.nspname = ${quote_literal(driver, schema)} AND c.relkind IN ('r', 'v', 'm', 'p', 'f') ORDER BY 1"
		}
		.mysql {
			"SELECT table_name, CASE WHEN table_type LIKE '%VIEW%' THEN 'view' ELSE 'table' END, \
CASE WHEN table_type LIKE '%VIEW%' THEN NULL ELSE NULLIF(table_comment, '') END \
FROM information_schema.tables WHERE table_schema = ${quote_literal(driver, schema)} ORDER BY 1"
		}
		.sql_server {
			"SELECT t.TABLE_NAME, CASE WHEN t.TABLE_TYPE LIKE '%VIEW%' THEN 'view' ELSE 'table' END, \
CAST(ep.value AS nvarchar(max)) \
FROM INFORMATION_SCHEMA.TABLES t \
LEFT JOIN sys.extended_properties ep \
ON ep.major_id = OBJECT_ID(QUOTENAME(t.TABLE_SCHEMA) + '.' + QUOTENAME(t.TABLE_NAME)) \
AND ep.minor_id = 0 AND ep.name = 'MS_Description' \
WHERE t.TABLE_SCHEMA = ${quote_literal(driver, schema)} ORDER BY 1"
		}
	}
}

/// Rows: `name, type, nullable (YES/NO or 0/1), default, is_pk (0/1)`, and the column's
/// comment on the engines that keep one (PostgreSQL, MySQL, Oracle, ClickHouse).
pub fn columns(driver DbDriver, schema string, table string) string {
	s := quote_literal(driver, schema)

	t := quote_literal(driver, table)

	return match driver {
		.jdbc { panic('JDBC introspection uses DatabaseMetaData') }
		.clickhouse {
			"SELECT name, type, CASE WHEN startsWith(type, 'Nullable(') \
OR startsWith(type, 'LowCardinality(Nullable(') THEN 'YES' ELSE 'NO' END, \
if(default_kind = '', NULL, default_expression), is_in_primary_key, comment \
FROM system.columns WHERE database = ${s} AND table = ${t} ORDER BY position"
		}
		.sqlite {
			'SELECT name, type, CASE WHEN "notnull" = 0 THEN \'YES\' ELSE \'NO\' END, dflt_value, \
CASE WHEN pk > 0 THEN 1 ELSE 0 END FROM pragma_table_info(${t}, ${s}) ORDER BY cid'
		}
		.postgres {
			"SELECT c.column_name, c.data_type, c.is_nullable, c.column_default, \
CASE WHEN EXISTS (SELECT 1 FROM information_schema.table_constraints tc \
JOIN information_schema.key_column_usage k ON k.constraint_name = tc.constraint_name \
AND k.table_schema = tc.table_schema AND k.table_name = tc.table_name \
WHERE tc.constraint_type = 'PRIMARY KEY' AND tc.table_schema = c.table_schema \
AND tc.table_name = c.table_name AND k.column_name = c.column_name) THEN 1 ELSE 0 END, \
col_description(format('%I.%I', c.table_schema, c.table_name)::regclass, c.ordinal_position::int) \
FROM information_schema.columns c WHERE c.table_schema = ${s} AND c.table_name = ${t} \
ORDER BY c.ordinal_position"
		}
		.mysql {
			"SELECT column_name, column_type, is_nullable, column_default, \
CASE WHEN column_key = 'PRI' THEN 1 ELSE 0 END, column_comment \
FROM information_schema.columns WHERE table_schema = ${s} AND table_name = ${t} \
ORDER BY ordinal_position"
		}
		.sql_server {
			"SELECT COLUMN_NAME, DATA_TYPE, IS_NULLABLE, COLUMN_DEFAULT, \
CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc \
JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE k ON k.CONSTRAINT_NAME = tc.CONSTRAINT_NAME \
AND k.TABLE_SCHEMA = tc.TABLE_SCHEMA AND k.TABLE_NAME = tc.TABLE_NAME \
WHERE tc.CONSTRAINT_TYPE = 'PRIMARY KEY' AND tc.TABLE_SCHEMA = ${s} \
AND tc.TABLE_NAME = ${t} AND k.COLUMN_NAME = c.COLUMN_NAME) THEN 1 ELSE 0 END \
FROM INFORMATION_SCHEMA.COLUMNS c WHERE c.TABLE_SCHEMA = ${s} AND c.TABLE_NAME = ${t} \
ORDER BY c.ORDINAL_POSITION"
		}
		.snowflake {
			'SELECT column_name, ${snowflake_type}, is_nullable, column_default, 0 \
FROM information_schema.columns WHERE table_schema = ${s} AND table_name = ${t} ORDER BY ordinal_position'
		}
		.oracle {
			"SELECT c.column_name, c.data_type, DECODE(c.nullable, 'Y', 'YES', 'NO'), c.data_default, \
CASE WHEN k.column_name IS NOT NULL THEN 1 ELSE 0 END, cc.comments \
FROM all_tab_columns c \
LEFT JOIN all_col_comments cc ON cc.owner = c.owner AND cc.table_name = c.table_name \
AND cc.column_name = c.column_name \
LEFT JOIN (SELECT kc.column_name FROM all_constraints con \
JOIN all_cons_columns kc ON kc.owner = con.owner AND kc.table_name = con.table_name \
AND kc.constraint_name = con.constraint_name \
WHERE con.constraint_type = 'P' AND con.owner = ${s} AND con.table_name = ${t}) k \
ON k.column_name = c.column_name \
WHERE c.owner = ${s} AND c.table_name = ${t} ORDER BY c.column_id"
		}
	}
}

/// One row, one column: the table's comment (`NULL` or empty for none). `None` for the
/// engines whose comments the IDE doesn't read here (Snowflake reads it with `SHOW`).
pub fn table_comment(driver DbDriver, schema string, table string) ?string {
	s := quote_literal(driver, schema)

	t := quote_literal(driver, table)

	return match driver {
		.postgres {
			"SELECT obj_description(c.oid, 'pg_class') FROM pg_class c \
JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = ${s} AND c.relname = ${t}"
		}
		// A view's `table_comment` is the word `VIEW`.
		.mysql {
			"SELECT CASE WHEN table_type = 'VIEW' THEN NULL ELSE table_comment END \
FROM information_schema.tables WHERE table_schema = ${s} AND table_name = ${t}"
		}
		.oracle { 'SELECT comments FROM all_tab_comments WHERE owner = ${s} AND table_name = ${t}' }
		.clickhouse { 'SELECT comment FROM system.tables WHERE database = ${s} AND name = ${t}' }
		else { none }
	}
}

/// One row: `owner, tablespace, access method, storage options (name=value per line),
/// partition key, persistence (p/u/t)` of a table. `None` for the engines whose tables have none
/// of these the IDE reads (all but PostgreSQL).
pub fn table_properties(driver DbDriver, schema string, table string) ?string {
	s := quote_literal(driver, schema)

	t := quote_literal(driver, table)

	return match driver {
		// `reltablespace` 0 is the database's default tablespace; the TOAST table's options are
		// set as `toast.name`.
		.postgres {
			"SELECT pg_get_userbyid(c.relowner), COALESCE(ts.spcname, (SELECT dt.spcname FROM pg_database d \
JOIN pg_tablespace dt ON dt.oid = d.dattablespace WHERE d.datname = current_database())), \
am.amname, array_to_string(array_cat(c.reloptions, \
(SELECT array_agg('toast.' || o) FROM unnest(tc.reloptions) o)), chr(10)), \
pg_get_partkeydef(c.oid), c.relpersistence \
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace \
LEFT JOIN pg_class tc ON tc.oid = c.reltoastrelid \
LEFT JOIN pg_tablespace ts ON ts.oid = c.reltablespace LEFT JOIN pg_am am ON am.oid = c.relam \
WHERE n.nspname = ${s} AND c.relname = ${t} AND c.relkind IN ('r', 'p')"
		}
		else { none }
	}
}

/// Rows: `index name, unique (0/1), column, key` (one row per indexed column, in order); `key` is
/// `p` for the primary key's index, `u` for a unique constraint's, NULL otherwise (ClickHouse: absent).
// Key columns are paired from one series up to `max_index_keys` (the server's INDEX_MAX_KEYS, the
// most columns an index or key has): unlike a series per catalog row, it lets the planner find the
// table's rows through the catalog's index first.
pub fn indexes(driver DbDriver, schema string, table string) string {
	s := quote_literal(driver, schema)

	t := quote_literal(driver, table)

	return match driver {
		.jdbc { panic('JDBC introspection uses DatabaseMetaData') }
		.clickhouse {
			"SELECT * FROM (SELECT 'PRIMARY KEY' AS index_name, 0 AS is_unique, primary_key AS expression \
FROM system.tables WHERE database = ${s} AND name = ${t} AND primary_key != '' \
UNION ALL SELECT name, 0, expr FROM system.data_skipping_indices \
WHERE database = ${s} AND table = ${t}) ORDER BY index_name"
		}
		.sqlite {
			'SELECT il.name, il."unique", ii.name, CASE il.origin WHEN \'pk\' THEN \'p\' WHEN \'u\' THEN \'u\' END \
FROM pragma_index_list(${t}, ${s}) il \
JOIN pragma_index_info(il.name, ${s}) ii ORDER BY il.name, ii.seqno'
		}
		.postgres {
			"SELECT i.relname, CASE WHEN ix.indisunique THEN 1 ELSE 0 END, a.attname, \
CASE WHEN ix.indisprimary THEN 'p' WHEN EXISTS (SELECT 1 FROM pg_constraint con \
WHERE con.conindid = ix.indexrelid AND con.conrelid = ix.indrelid AND con.contype = 'u') THEN 'u' END \
FROM pg_index ix JOIN pg_class t ON t.oid = ix.indrelid JOIN pg_class i ON i.oid = ix.indexrelid \
JOIN pg_namespace n ON n.oid = t.relnamespace \
JOIN generate_series(0, current_setting('max_index_keys')::int - 1) AS k(ord) ON k.ord < ix.indnatts \
JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = ix.indkey[k.ord] \
WHERE n.nspname = ${s} AND t.relname = ${t} ORDER BY i.relname, k.ord"
		}
		.mysql {
			"SELECT index_name, CASE WHEN non_unique = 0 THEN 1 ELSE 0 END, column_name, \
CASE WHEN index_name = 'PRIMARY' THEN 'p' WHEN non_unique = 0 THEN 'u' END \
FROM information_schema.statistics WHERE table_schema = ${s} AND table_name = ${t} \
ORDER BY index_name, seq_in_index"
		}
		.sql_server {
			"SELECT i.name, CASE WHEN i.is_unique = 1 THEN 1 ELSE 0 END, c.name, \
CASE WHEN i.is_primary_key = 1 THEN 'p' WHEN i.is_unique_constraint = 1 THEN 'u' END \
FROM sys.indexes i JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id \
JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id \
WHERE OBJECT_SCHEMA_NAME(i.object_id) = ${s} AND OBJECT_NAME(i.object_id) = ${t} AND i.name IS NOT NULL \
ORDER BY i.name, ic.key_ordinal"
		}
		.snowflake { "SELECT '', 0, '' WHERE 1 = 0".to_owned() }
		.oracle {
			"SELECT i.index_name, CASE WHEN i.uniqueness = 'UNIQUE' THEN 1 ELSE 0 END, ic.column_name, \
(SELECT MIN(LOWER(con.constraint_type)) FROM all_constraints con WHERE con.owner = i.table_owner \
AND con.table_name = i.table_name AND con.index_name = i.index_name AND con.constraint_type IN ('P', 'U')) \
FROM all_indexes i JOIN all_ind_columns ic \
ON ic.index_owner = i.owner AND ic.index_name = i.index_name \
WHERE i.owner = ${s} AND i.table_name = ${t} ORDER BY i.index_name, ic.column_position"
		}
	}
}

/// Rows: `schema, table, constraint, column, ref schema, ref table, ref column`
/// (one row per column pair, in key order). SQLite leaves the ref column NULL
/// when the key references the primary key implicitly.
pub fn foreign_keys(driver DbDriver) string {
	return match driver {
		.jdbc { panic('JDBC introspection uses DatabaseMetaData') }
		.clickhouse { "SELECT '', '', '', '', '', '', '' WHERE 0" }
		.snowflake { "SELECT '', '', '', '', '', '', '' WHERE 1 = 0" }
		.sqlite {
			'SELECT \'main\', m.name, f.id, f."from", \'main\', f."table", f."to" \
FROM sqlite_master m JOIN pragma_foreign_key_list(m.name) f \
WHERE m.type = \'table\' ORDER BY m.name, f.id, f.seq'
		}
		.postgres {
			"SELECT sn.nspname, sc.relname, con.conname, sa.attname, tn.nspname, tc.relname, ta.attname \
FROM pg_constraint con \
JOIN pg_class sc ON sc.oid = con.conrelid JOIN pg_namespace sn ON sn.oid = sc.relnamespace \
JOIN pg_class tc ON tc.oid = con.confrelid JOIN pg_namespace tn ON tn.oid = tc.relnamespace \
JOIN generate_series(1, current_setting('max_index_keys')::int) AS k(ord) ON k.ord <= array_upper(con.conkey, 1) \
JOIN pg_attribute sa ON sa.attrelid = sc.oid AND sa.attnum = con.conkey[k.ord] \
JOIN pg_attribute ta ON ta.attrelid = tc.oid AND ta.attnum = con.confkey[k.ord] \
WHERE con.contype = 'f' AND sn.nspname NOT IN ('pg_catalog', 'information_schema') \
ORDER BY 1, 2, 3, k.ord LIMIT 20000"
		}
		.mysql {
			"SELECT table_schema, table_name, constraint_name, column_name, \
referenced_table_schema, referenced_table_name, referenced_column_name \
FROM information_schema.key_column_usage WHERE referenced_table_name IS NOT NULL \
AND table_schema NOT IN ('information_schema', 'mysql', 'performance_schema', 'sys') \
ORDER BY table_schema, table_name, constraint_name, ordinal_position LIMIT 20000"
		}
		.sql_server {
			'SELECT OBJECT_SCHEMA_NAME(fk.parent_object_id), OBJECT_NAME(fk.parent_object_id), fk.name, pc.name, \
OBJECT_SCHEMA_NAME(fk.referenced_object_id), OBJECT_NAME(fk.referenced_object_id), rc.name \
FROM sys.foreign_keys fk JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id \
JOIN sys.columns pc ON pc.object_id = fkc.parent_object_id AND pc.column_id = fkc.parent_column_id \
JOIN sys.columns rc ON rc.object_id = fkc.referenced_object_id AND rc.column_id = fkc.referenced_column_id \
WHERE fk.is_ms_shipped = 0 ORDER BY 1, 2, 3, fkc.constraint_column_id'
		}
		.oracle {
			"SELECT con.owner, con.table_name, con.constraint_name, col.column_name, \
rcon.owner, rcon.table_name, rcol.column_name \
FROM all_constraints con \
JOIN all_cons_columns col ON col.owner = con.owner AND col.table_name = con.table_name \
AND col.constraint_name = con.constraint_name \
JOIN all_constraints rcon ON rcon.owner = con.r_owner AND rcon.constraint_name = con.r_constraint_name \
JOIN all_cons_columns rcol ON rcol.owner = rcon.owner AND rcol.table_name = rcon.table_name \
AND rcol.constraint_name = rcon.constraint_name \
WHERE con.constraint_type = 'R' AND con.owner NOT IN ('CTXSYS', 'DBSFWUSER', 'DVSYS', \
'GSMADMIN_INTERNAL', 'LBACSYS', 'MDDATA', 'MDSYS', 'OLAPSYS', 'OUTLN', 'SYS', 'SYSTEM', 'XDB', 'XS\$NULL') \
ORDER BY 1, 2, 3, col.position FETCH FIRST 20000 ROWS ONLY"
		}
	}
}

/// [`foreign_keys`] rows of one table.
pub fn table_foreign_keys(driver DbDriver, schema string, table string) string {
	s := quote_literal(driver, schema)

	t := quote_literal(driver, table)

	return match driver {
		.jdbc { panic('JDBC introspection uses DatabaseMetaData') }
		.clickhouse, .snowflake { foreign_keys(driver).to_owned() }
		.sqlite {
			'SELECT ${s}, ${t}, f.id, f."from", ${s}, f."table", f."to"              FROM pragma_foreign_key_list(${t}, ${s}) f ORDER BY f.id, f.seq'
		}
		.postgres {
			"SELECT sn.nspname, sc.relname, con.conname, sa.attname, tn.nspname, tc.relname, ta.attname              FROM pg_constraint con              JOIN pg_class sc ON sc.oid = con.conrelid JOIN pg_namespace sn ON sn.oid = sc.relnamespace              JOIN pg_class tc ON tc.oid = con.confrelid JOIN pg_namespace tn ON tn.oid = tc.relnamespace              JOIN generate_series(1, current_setting('max_index_keys')::int) AS k(ord) ON k.ord <= array_upper(con.conkey, 1)              JOIN pg_attribute sa ON sa.attrelid = sc.oid AND sa.attnum = con.conkey[k.ord]              JOIN pg_attribute ta ON ta.attrelid = tc.oid AND ta.attnum = con.confkey[k.ord]              WHERE con.contype = 'f' AND sn.nspname = ${s} AND sc.relname = ${t} ORDER BY 3, k.ord"
		}
		.mysql {
			'SELECT table_schema, table_name, constraint_name, column_name,              referenced_table_schema, referenced_table_name, referenced_column_name              FROM information_schema.key_column_usage WHERE referenced_table_name IS NOT NULL              AND table_schema = ${s} AND table_name = ${t} ORDER BY constraint_name, ordinal_position'
		}
		.sql_server {
			'SELECT OBJECT_SCHEMA_NAME(fk.parent_object_id), OBJECT_NAME(fk.parent_object_id), fk.name, pc.name, \
OBJECT_SCHEMA_NAME(fk.referenced_object_id), OBJECT_NAME(fk.referenced_object_id), rc.name \
FROM sys.foreign_keys fk JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id \
JOIN sys.columns pc ON pc.object_id = fkc.parent_object_id AND pc.column_id = fkc.parent_column_id \
JOIN sys.columns rc ON rc.object_id = fkc.referenced_object_id AND rc.column_id = fkc.referenced_column_id \
WHERE fk.parent_object_id = OBJECT_ID(N${quote_literal(driver, qualified(driver, schema, table))}) ORDER BY 3, fkc.constraint_column_id'
		}
		.oracle {
			"SELECT con.owner, con.table_name, con.constraint_name, col.column_name,              rcon.owner, rcon.table_name, rcol.column_name              FROM all_constraints con              JOIN all_cons_columns col ON col.owner = con.owner AND col.table_name = con.table_name              AND col.constraint_name = con.constraint_name              JOIN all_constraints rcon ON rcon.owner = con.r_owner AND rcon.constraint_name = con.r_constraint_name              JOIN all_cons_columns rcol ON rcol.owner = rcon.owner AND rcol.table_name = rcon.table_name              AND rcol.constraint_name = rcon.constraint_name              WHERE con.constraint_type = 'R' AND con.owner = ${s} AND con.table_name = ${t}              ORDER BY con.constraint_name, col.position"
		}
	}
}

/// The schema unqualified names resolve to (`None`: always `main`).
pub fn current_schema(driver DbDriver) ?string {
	return match driver {
		.clickhouse { 'SELECT currentDatabase()' }
		.sqlite, .jdbc { none }
		.postgres { 'SELECT current_schema()' }
		.mysql { 'SELECT DATABASE()' }
		// The login's default schema; the database is the console's target (IDEA's `database.schema`).
		.sql_server { 'SELECT SCHEMA_NAME()' }
		.oracle { "SELECT SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') FROM DUAL" }
		.snowflake { 'SELECT CURRENT_SCHEMA()' }
	}
}

/// The statement that makes unqualified names resolve in `schema` on the
/// connection that runs it (a query console's active schema; `None`: the driver
/// has no schema to switch — SQLite's `main`, ClickHouse's `USE` differs, and SQL Server
/// cannot change a session's default schema, so its console schema only scopes resolution).
pub fn use_schema(driver DbDriver, schema string) ?string {
	return match driver {
		.sqlite, .clickhouse, .jdbc, .sql_server { none }
		.postgres { 'SET search_path TO ${quote_ident(driver, schema)}' }
		.mysql { 'USE ${quote_ident(driver, schema)}' }
		.oracle { 'ALTER SESSION SET CURRENT_SCHEMA = ${quote_ident(driver, schema)}' }
		.snowflake { 'USE SCHEMA ${quote_ident(driver, schema)}' }
	}
}

/// Rows: `sql` — the statements that created a SQLite table or view, then its indexes and triggers.
pub fn sqlite_ddl(schema string, name string) string {
	return "SELECT sql FROM ${quote_ident(.sqlite, schema)}.sqlite_master WHERE tbl_name = ${quote_literal(.sqlite, name)} AND sql IS NOT NULL \
ORDER BY CASE type WHEN 'index' THEN 1 WHEN 'trigger' THEN 2 ELSE 0 END, name"
}

/// Rows: `oid, relkind, owner, comment` of a PostgreSQL relation.
pub fn postgres_relation(schema string, name string) string {
	return "SELECT c.oid::text, c.relkind::text, pg_get_userbyid(c.relowner), obj_description(c.oid, 'pg_class') \
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace \
WHERE n.nspname = ${quote_literal(.postgres, schema)} AND c.relname = ${quote_literal(.postgres, name)}"
}

/// Rows: `name, type, not null (0/1), default, comment` of relation `oid`.
pub fn postgres_ddl_columns(oid u32) string {
	return 'SELECT a.attname, format_type(a.atttypid, a.atttypmod), CASE WHEN a.attnotnull THEN 1 ELSE 0 END, \
pg_get_expr(d.adbin, d.adrelid), col_description(a.attrelid, a.attnum) FROM pg_attribute a \
LEFT JOIN pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum \
WHERE a.attrelid = ${oid} AND a.attnum > 0 AND NOT a.attisdropped ORDER BY a.attnum'
}

/// Rows: `name, definition` of the constraints of relation `oid` (primary key first).
pub fn postgres_ddl_constraints(oid u32) string {
	return "SELECT conname, pg_get_constraintdef(oid, true) FROM pg_constraint WHERE conrelid = ${oid} \
ORDER BY CASE contype WHEN 'p' THEN 0 WHEN 'u' THEN 1 WHEN 'c' THEN 2 WHEN 'f' THEN 3 ELSE 4 END, conname"
}

/// Rows: `CREATE INDEX …` of relation `oid`, except the indexes behind constraints.
pub fn postgres_ddl_indexes(oid u32) string {
	return 'SELECT pg_get_indexdef(i.indexrelid) FROM pg_index i WHERE i.indrelid = ${oid} \
AND NOT EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conindid = i.indexrelid AND c.conrelid = i.indrelid) \
ORDER BY 1'
}

/// Rows: `grantee` (`PUBLIC` for everyone), privileges (`insert, select`), grantable (0/1) of
/// the privileges relation `oid` grants beyond its owner's. A relation whose ACL was never
/// changed (`relacl` null) grants none.
pub fn postgres_ddl_grants(oid u32) string {
	return "SELECT CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END, \
string_agg(lower(a.privilege_type), ', ' ORDER BY a.privilege_type), \
CASE WHEN a.is_grantable THEN 1 ELSE 0 END \
FROM pg_class c CROSS JOIN LATERAL aclexplode(c.relacl) a \
WHERE c.oid = ${oid} AND a.grantee <> c.relowner GROUP BY 1, 3 ORDER BY 1, 3"
}

/// Rows: `CREATE TRIGGER …` of the user triggers of relation `oid`.
pub fn postgres_ddl_triggers(oid u32) string {
	return 'SELECT pg_get_triggerdef(oid, true) FROM pg_trigger WHERE tgrelid = ${oid} AND NOT tgisinternal \
ORDER BY tgname'
}

/// Rows: `name, timing, events` of the triggers of a table (SQLite: `name, sql`).
pub fn triggers(driver DbDriver, schema string, table string) string {
	s := quote_literal(driver, schema)

	t := quote_literal(driver, table)

	return match driver {
		.jdbc { panic('JDBC introspection uses DatabaseMetaData') }
		.clickhouse { "SELECT '', '', '' WHERE 0".to_owned() }
		.snowflake { "SELECT '', '', '' WHERE 1 = 0".to_owned() }
		.sqlite {
			"SELECT name, sql FROM ${quote_ident(driver, schema)}.sqlite_master WHERE type = 'trigger' AND tbl_name = ${t} ORDER BY name"
		}
		.postgres {
			"SELECT t.tgname, CASE WHEN t.tgtype & 2 <> 0 THEN 'before' WHEN t.tgtype & 64 <> 0 THEN 'instead of' \
ELSE 'after' END, concat_ws(' or ', CASE WHEN t.tgtype & 4 <> 0 THEN 'insert' END, \
CASE WHEN t.tgtype & 16 <> 0 THEN 'update' END, CASE WHEN t.tgtype & 8 <> 0 THEN 'delete' END, \
CASE WHEN t.tgtype & 32 <> 0 THEN 'truncate' END) \
FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace \
WHERE NOT t.tgisinternal AND n.nspname = ${s} AND c.relname = ${t} ORDER BY 1"
		}
		.mysql {
			'SELECT trigger_name, lower(action_timing), lower(event_manipulation) FROM information_schema.triggers \
WHERE event_object_schema = ${s} AND event_object_table = ${t} ORDER BY 1'
		}
		.sql_server {
			"SELECT t.name, lower(te.type_desc), '' FROM sys.triggers t \
WHERE OBJECT_SCHEMA_NAME(t.parent_id) = ${s} AND OBJECT_NAME(t.parent_id) = ${t} ORDER BY 1"
		}
		.oracle {
			"SELECT trigger_name, CASE WHEN trigger_type LIKE 'BEFORE%' THEN 'before' \
WHEN trigger_type LIKE 'INSTEAD%' THEN 'instead of' ELSE 'after' END, \
lower(replace(triggering_event, ' OR ', ',')) \
FROM all_triggers WHERE owner = ${s} AND table_name = ${t} ORDER BY 1"
		}
	}
}

/// `grantee, grantor, privilege, grantable` rows of `table`'s object privileges, for the
/// engines whose catalog keeps them per table: PostgreSQL's ACL (its implicit owner
/// privileges when `relacl` is null) and MySQL's `TABLE_PRIVILEGES` (no grantor). `None`
/// for the other engines, which then run no query.
pub fn table_grants(driver DbDriver, schema string, table string) ?string {
	s := quote_literal(driver, schema)

	t := quote_literal(driver, table)

	return match driver {
		.postgres {
			"SELECT CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END, \
pg_get_userbyid(a.grantor), a.privilege_type, CASE WHEN a.is_grantable THEN 'YES' ELSE 'NO' END \
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace \
CROSS JOIN LATERAL aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a \
WHERE n.nspname = ${s} AND c.relname = ${t} ORDER BY 1, 2"
		}
		.mysql {
			'SELECT grantee, NULL, privilege_type, is_grantable FROM information_schema.table_privileges \
WHERE table_schema = ${s} AND table_name = ${t} ORDER BY 1'
		}
		else { none }
	}
}

/// Rows: `name, kind (function/procedure), arguments, result` of a schema's routines (none in SQLite).
pub fn routines(driver DbDriver, schema string) ?string {
	s := quote_literal(driver, schema)

	return match driver {
		.sqlite, .clickhouse, .jdbc { none }
		// Functions of extensions are left out, as in IDEA.
		.postgres {
			"SELECT p.proname, CASE WHEN p.prokind = 'p' THEN 'procedure' ELSE 'function' END, \
pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid) \
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace \
WHERE n.nspname = ${s} AND p.prokind IN ('f', 'p') \
AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e') ORDER BY 1, 3"
		}
		.mysql {
			"SELECT r.routine_name, lower(r.routine_type), \
(SELECT GROUP_CONCAT(CONCAT(p.parameter_name, ' ', p.dtd_identifier) ORDER BY p.ordinal_position \
SEPARATOR ', ') FROM information_schema.parameters p WHERE p.specific_schema = r.routine_schema \
AND p.specific_name = r.specific_name AND p.ordinal_position > 0), r.dtd_identifier \
FROM information_schema.routines r WHERE r.routine_schema = ${s} ORDER BY 1"
		}
		.sql_server {
			"SELECT r.ROUTINE_NAME, lower(r.ROUTINE_TYPE), '', r.DATA_TYPE \
FROM INFORMATION_SCHEMA.ROUTINES r WHERE r.ROUTINE_SCHEMA = ${s} ORDER BY 1"
		}
		.snowflake {
			"SELECT function_name, 'function', argument_signature, data_type FROM information_schema.functions \
WHERE function_schema = ${s} UNION ALL \
SELECT procedure_name, 'procedure', argument_signature, data_type FROM information_schema.procedures \
WHERE procedure_schema = ${s} ORDER BY 1, 3"
		}
		.oracle {
			"SELECT object_name, CASE object_type WHEN 'PROCEDURE' THEN 'procedure' ELSE 'function' END, '', NULL \
FROM all_objects WHERE owner = ${s} AND object_type IN ('PROCEDURE', 'FUNCTION') \
AND object_name NOT LIKE 'BIN\$%' ORDER BY 1"
		}
	}
}

/// Rows: `name` of a schema's packages (Oracle only; their procedures and functions are not
/// listed separately, as in IDEA).
pub fn packages(driver DbDriver, schema string) ?string {
	return match driver {
		.oracle {
			"SELECT object_name FROM all_objects WHERE owner = ${quote_literal(driver, schema)} AND object_type = 'PACKAGE' \
AND object_name NOT LIKE 'BIN\$%' ORDER BY 1"
		}
		else { none }
	}
}

/// Rows: `name, data type` of a schema's sequences (PostgreSQL, Oracle).
pub fn sequences(driver DbDriver, schema string) ?string {
	return match driver {
		.postgres {
			'SELECT sequence_name, data_type FROM information_schema.sequences WHERE sequence_schema = ${quote_literal(driver, schema)} ORDER BY 1'
		}
		.snowflake {
			'SELECT sequence_name, data_type FROM information_schema.sequences WHERE sequence_schema = ${quote_literal(driver, schema)} ORDER BY 1'
		}
		// Every sequence is numeric; ALL_SEQUENCES has no data_type column before 18c.
		.oracle {
			"SELECT sequence_name, 'NUMBER' FROM all_sequences WHERE sequence_owner = ${quote_literal(driver, schema)} ORDER BY 1"
		}
		else { none }
	}
}
