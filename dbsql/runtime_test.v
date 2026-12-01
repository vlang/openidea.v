module dbsql

fn cv(column string, value ?string) CellValue {
	return CellValue{ column: column, value: value }
}

fn test_quoting() {
	assert quote_ident(.postgres, 'a"b') == '"a""b"'
	assert quote_ident(.mysql, 'a`b') == '`a``b`'
	assert quote_literal(.sqlite, "it's \\") == "'it''s \\'"
	assert quote_literal(.mysql, "it's \\") == "'it''s \\\\'"
}

fn test_comments_are_read_where_the_engine_keeps_them() {
	assert columns(.postgres, 'public', 't').contains('col_description(')
	assert columns(.mysql, 'db', 't').contains('column_comment')
	assert columns(.oracle, 'S', 'T').contains('all_col_comments')
	assert columns(.clickhouse, 'db', 't').contains('is_in_primary_key, comment')
	assert tables(.postgres, 'public').contains("obj_description(c.oid, 'pg_class')")
	assert tables(.mysql, 'db').contains('table_comment')
	assert tables(.oracle, 'S').contains('all_tab_comments')
	assert tables(.clickhouse, 'db').contains('END, comment FROM system.tables')
	assert tables(.sql_server, 'dbo').contains('sys.extended_properties')
	scope := CompletionScope(All{})
	assert completion_columns(.postgres, &scope).contains('col_description(c.oid, a.attnum)')
	assert completion_columns(.mysql, &scope).contains('ELSE 0 END, c.column_comment')
	oracle := completion_columns(.oracle, &scope)
	assert oracle.contains('cc.comments') && oracle.contains('all_col_comments')
	assert completion_columns(.clickhouse, &scope).contains('c.is_in_primary_key, 1, c.comment')
	assert completion_columns(.snowflake, &scope).contains('ELSE 0 END, c.comment')
	for driver in [DbDriver.sqlite, .sql_server] {
		assert completion_columns(driver, &scope).contains('ELSE 0 END, NULL')
	}
	pg := table_comment(.postgres, 'public', "o'rders") or { panic('expected query') }
	assert pg.contains("obj_description(c.oid, 'pg_class')") && pg.contains("'o''rders'")
	assert (table_comment(.mysql, 'db', 't') or { '' }).contains('table_comment')
	assert (table_comment(.oracle, 'S', 'T') or { '' }).contains('all_tab_comments')
	assert (table_comment(.clickhouse, 'db', 't') or { '' }).contains('system.tables')
	for driver in [DbDriver.sqlite, .sql_server, .snowflake] {
		assert table_comment(driver, 's', 't') == none
	}
}

fn test_clickhouse_escapes_backslashes_and_delimiters() {
	assert quote_literal(.clickhouse, r"path\O'Brien") == r"'path\\O''Brien'"
	assert quote_ident(.clickhouse, r'a\`b') == r'`a\\\`b`'
	assert qualified(.clickhouse, 'data base', 'event`log') == r'`data base`.`event\`log`'
}

fn test_clickhouse_metadata_preserves_types_defaults_and_nonunique_keys() {
	assert schemas(.clickhouse, true) == 'SELECT name FROM system.databases ORDER BY name'
	assert schemas(.clickhouse, false).contains("lower(name) NOT IN ('system', 'information_schema')")
	assert (current_schema(.clickhouse) or { '' }) == 'SELECT currentDatabase()'
	relations := tables(.clickhouse, "event's\\db")
	assert relations.contains("WHEN 'MaterializedView' THEN 'materialized view'")
	assert relations.contains('END, comment FROM system.tables')
	assert relations.contains(r"WHERE database = 'event''s\\db' AND is_temporary = 0")
	fields := columns(.clickhouse, 'default', 'events')
	assert fields.starts_with("SELECT name, type, CASE WHEN startsWith(type, 'Nullable(')")
	assert fields.contains("startsWith(type, 'LowCardinality(Nullable(')")
	assert fields.contains("if(default_kind = '', NULL, default_expression), is_in_primary_key")
	assert fields.ends_with("WHERE database = 'default' AND table = 'events' ORDER BY position")
	keys := indexes(.clickhouse, 'default', 'events')
	assert keys.contains("'PRIMARY KEY' AS index_name, 0 AS is_unique, primary_key AS expression")
	assert keys.contains('SELECT name, 0, expr FROM system.data_skipping_indices')
	completion := completion_columns(.clickhouse, &CompletionScope(All{}))
	assert completion.contains('c.is_in_primary_key, 1')
	assert completion.contains('ORDER BY c.database, c.table, c.position LIMIT 50000')
}

fn test_clickhouse_has_no_foreign_key_trigger_or_schema_routine_catalogs() {
	assert foreign_keys(.clickhouse) == "SELECT '', '', '', '', '', '', '' WHERE 0"
	assert table_foreign_keys(.clickhouse, 'default', 'events') == foreign_keys(.clickhouse)
	assert triggers(.clickhouse, 'default', 'events') == "SELECT '', '', '' WHERE 0"
	assert routines(.clickhouse, 'default') == none
	assert sequences(.clickhouse, 'default') == none
	assert object_ddl(.clickhouse, 'default', .trigger, 't') == none
}

fn test_clickhouse_pages_quote_keys_and_fetch_one_extra_row() {
	sort := [SortKey{ column: 'event`id', descending: true }]
	assert table_page(.clickhouse, 'default', 'events', 'WHERE id > 3', sort, 50, 25) ==
		r'SELECT * FROM `default`.`events` WHERE id > 3 ORDER BY `event\`id` DESC LIMIT 26 OFFSET 50'
}

fn test_clickhouse_keys_never_enable_transactional_table_edits() {
	edits := [
		DbRowEdit(Update{ key: [cv('id', '1')], values: [cv('name', 'new')] }),
		DbRowEdit(Delete{ key: [cv('id', '1')] }),
		DbRowEdit(Insert{ values: [cv('name', 'new')] }),
		DbRowEdit(Insert{}),
	]
	for edit in edits {
		edit_statement(.clickhouse, 'default', 'events', &edit) or {
			assert err.msg().contains('primary keys do not uniquely identify rows')
			continue
		}
		assert false
	}
}

fn test_pages() {
	sort := [SortKey{ column: 'id', descending: true }]
	assert table_page(.postgres, 'public', 'users', 'WHERE age > 3', sort, 100, 50) ==
		'SELECT * FROM "public"."users" WHERE age > 3 ORDER BY "id" DESC LIMIT 51 OFFSET 100'
	assert table_page(.mysql, '', 't', '  ', [], 0, 10) == 'SELECT * FROM `t` LIMIT 11 OFFSET 0'
	assert table_page(.sql_server, 'dbo', 'users', 'id = 1;', [], 0, 500) ==
		'SELECT * FROM [dbo].[users] WHERE id = 1 ORDER BY (SELECT 1) OFFSET 0 ROWS FETCH NEXT 501 ROWS ONLY'
	assert table_page(.sqlite, 'main', 't', '\u00a0where id = 1\u2003', [], 0, 1) ==
		'SELECT * FROM "main"."t" WHERE id = 1 LIMIT 2 OFFSET 0'
}

fn test_edits() {
	update := DbRowEdit(Update{ key: [cv('id', '1')], values: [cv('name', "O'Brien"), cv('note', none)] })
	insert := DbRowEdit(Insert{ values: [cv('a', 'x')] })
	delete := DbRowEdit(Delete{ key: [cv('k', none)] })
	assert (edit_statement(.sqlite, 'main', 't', &update) or { '' }) ==
		'UPDATE "main"."t" SET "name" = \'O\'\'Brien\', "note" = NULL WHERE "id" = \'1\''
	assert (edit_statement(.mysql, 'db', 't', &insert) or { '' }) ==
		"INSERT INTO `db`.`t` (`a`) VALUES ('x')"
	assert (edit_statement(.postgres, 's', 't', &delete) or { '' }) ==
		'DELETE FROM "s"."t" WHERE "k" IS NULL'
	edit_statement(.postgres, 's', 't', &DbRowEdit(Delete{})) or {
		assert err.msg().contains('primary key')
		return
	}
	assert false
}

fn test_postgres_lists_the_schemas_the_user_may_use() {
	for system in [false, true] {
		query := schemas(.postgres, system)
		assert query.contains('FROM pg_catalog.pg_namespace')
		assert query.contains("has_schema_privilege(nspname, 'USAGE')")
		assert query.contains(r"NOT LIKE 'pg\_toast%'")
		assert query.contains("NOT IN ('pg_catalog', 'information_schema')") == !system
	}
}

fn test_sqlserver_quoting_and_schema() {
	assert quote_ident(.sql_server, 'a]b') == '[a]]b]'
	assert qualified(.sql_server, 'dbo', 't') == '[dbo].[t]'
	assert qualified(.sql_server, '', 't') == '[t]'
	assert (current_schema(.sql_server) or { '' }) == 'SELECT SCHEMA_NAME()'
	assert schemas(.sql_server, true) ==
		'SELECT SCHEMA_NAME FROM INFORMATION_SCHEMA.SCHEMATA ORDER BY 1'
	assert schemas(.sql_server, false).contains("NOT IN ('sys', 'INFORMATION_SCHEMA', 'guest')")
}

fn test_sqlserver_introspection_queries() {
	assert tables(.sql_server, 'dbo').contains('INFORMATION_SCHEMA.TABLES')
	assert tables(.sql_server, 'dbo').contains('sys.extended_properties')
	assert columns(.sql_server, 'dbo', 't').contains('INFORMATION_SCHEMA.COLUMNS')
	assert indexes(.sql_server, 'dbo', 't').contains('sys.indexes')
	assert foreign_keys(.sql_server).contains('sys.foreign_key_columns')
	assert table_foreign_keys(.sql_server, 'dbo', 't').contains("OBJECT_ID(N'[dbo].[t]')")
	assert completion_columns(.sql_server, &CompletionScope(All{})).contains('INFORMATION_SCHEMA.COLUMNS')
}

const sqlserver_catalog_names = ['information_schema', 'schema_name', 'table_name', 'table_schema',
	'table_type', 'column_name', 'data_type', 'is_nullable', 'column_default', 'constraint_name',
	'constraint_type', 'ordinal_position', 'routine_name', 'routine_type', 'routine_schema']

fn test_sqlserver_catalog_names_keep_their_declared_case() {
	driver := DbDriver.sql_server

	for query in [
		schemas(driver, true),
		schemas(driver, false),
		tables(driver, 'dbo'),
		columns(driver, 'dbo', 't'),
		indexes(driver, 'dbo', 't'),
		completion_columns(driver, &CompletionScope(All{})),
		foreign_keys(driver),
		table_foreign_keys(driver, 'dbo', 't'),
		routines(driver, 'dbo') or { panic('expected SQL Server routines') },
	] {
		mut start := 0
		mut previous := ''
		for i in 0 .. query.len + 1 {
			if i < query.len && (query[i].is_alnum() || query[i] == `_`) {
				continue
			}
			word := query[start..i]
			if word.to_lower() in sqlserver_catalog_names || (previous == 'INFORMATION_SCHEMA' && word != '') {
				assert word == word.to_upper()
			}
			previous = word
			start = i + 1
		}
		assert !query.contains('referenced_table_name')
	}
}

fn test_oracle_quoting_pages_and_current_schema() {
	assert quote_ident(.oracle, 'a"b') == '"a""b"'
	assert quote_literal(.oracle, "it's") == "'it''s'"
	assert qualified(.oracle, 'hr', 'employees') == '"hr"."employees"'
	assert (current_schema(.oracle) or { '' }) == "SELECT SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') FROM DUAL"
	sort := [SortKey{ column: 'id', descending: true }]
	assert table_page(.oracle, 'hr', 'employees', 'WHERE id > 3', sort, 50, 25) ==
		'SELECT * FROM "hr"."employees" WHERE id > 3 ORDER BY "id" DESC OFFSET 50 ROWS FETCH FIRST 26 ROWS ONLY'
	assert table_page(.oracle, '', 't', none, [], 0, 10) ==
		'SELECT * FROM "t" OFFSET 0 ROWS FETCH FIRST 11 ROWS ONLY'
}

fn test_oracle_introspection_queries() {
	assert schemas(.oracle, true).contains('all_users')
	assert schemas(.oracle, false).contains("'MDSYS'")
	relations := tables(.oracle, 'hr')
	assert relations.contains('all_tab_comments')
	assert relations.contains("table_type = 'VIEW'")
	assert relations.contains('comments')
	cols := columns(.oracle, 'hr', 'employees')
	assert cols.contains('all_tab_columns')
	assert cols.contains("DECODE(c.nullable, 'Y', 'YES', 'NO')")
	assert cols.contains("constraint_type = 'P'")
	assert indexes(.oracle, 'hr', 't').contains('all_indexes')
	assert foreign_keys(.oracle).contains("constraint_type = 'R'")
	assert table_foreign_keys(.oracle, 'hr', 't').contains('all_cons_columns')
	assert completion_columns(.oracle, &CompletionScope(All{})).contains('all_tab_columns')
	assert triggers(.oracle, 'hr', 't').contains('all_triggers')
	assert (routines(.oracle, 'hr') or { '' }).contains('all_objects')
	assert (packages(.oracle, 'hr') or { '' }).contains("object_type = 'PACKAGE'")
	assert (sequences(.oracle, 'hr') or { '' }).contains('all_sequences')
}

fn test_oracle_edits_and_object_ddl() {
	edit := DbRowEdit(Update{ key: [cv('id', '1')], values: [cv('n', 'x')] })
	assert (edit_statement(.oracle, 'hr', 't', &edit) or { '' }) ==
		'UPDATE "hr"."t" SET "n" = \'x\' WHERE "id" = \'1\''
	failed := edit_statement(.oracle, 'hr', 't', &DbRowEdit(Insert{})) or { err.msg() }
	assert failed == 'Oracle needs at least one column value to insert'
	ddl := object_ddl(.oracle, 'hr', .procedure, 'p') or { panic('expected procedure DDL query') }
	assert ddl.query.contains("DBMS_METADATA.GET_DDL('PROCEDURE'")
	assert ddl.column == 0
	assert (object_ddl(.oracle, 'hr', .sequence, 'q') or { ObjectDdl{} }).query.contains('all_sequences')
	assert (package_ddl(.oracle, 'hr', 'pkg', false) or { '' }).contains("DBMS_METADATA.GET_DDL('PACKAGE', 'pkg', 'hr')")
	assert (package_ddl(.oracle, 'hr', 'pkg', true) or { '' }).contains("DBMS_METADATA.GET_DDL('PACKAGE_BODY', 'pkg', 'hr')")
	assert package_ddl(.postgres, 'public', 'pkg', false) == none
}

fn test_sqlite_trigger_events() {
	first_timing, first_event := sqlite_trigger_event('CREATE TRIGGER t BEFORE UPDATE OF a ON x BEGIN SELECT 1; END')
	assert first_timing == 'before' && first_event == 'update'
	second_timing, second_event := sqlite_trigger_event('create trigger t instead of insert on v begin end')
	assert second_timing == 'instead of' && second_event == 'insert'
	last_timing, last_event := sqlite_trigger_event('CREATE TRIGGER t\rDELETE ON x BEGIN END')
	assert last_timing == 'after' && last_event == 'delete'
}

fn test_schema_objects_per_dialect() {
	assert routines(.sqlite, 'main') == none
	assert packages(.sqlite, 'main') == none
	assert sequences(.mysql, 'db') == none
	assert (routines(.postgres, 'public') or { '' }).contains("n.nspname = 'public'")
	ddl := object_ddl(.mysql, 'db', .procedure, 'p') or { panic('expected procedure DDL query') }
	assert ddl.query == 'SHOW CREATE PROCEDURE `db`.`p`' && ddl.column == 2
	assert object_ddl(.sqlite, 'main', .function, 'f') == none
	assert (object_ddl(.postgres, 's', .sequence, 'q') or { ObjectDdl{} }).query.contains("sequencename = 'q'")
}

fn test_schema_switch_statement_per_dialect() {
	assert (use_schema(.postgres, 'app data') or { '' }) == 'SET search_path TO "app data"'
	assert (use_schema(.mysql, 'a`b') or { '' }) == 'USE `a``b`'
	assert use_schema(.sql_server, 'dbo') == none
	assert (use_schema(.postgres, 'a"b') or { '' }) == 'SET search_path TO "a""b"'
	assert (use_schema(.oracle, 'a"b') or { '' }) == 'ALTER SESSION SET CURRENT_SCHEMA = "a""b"'
	assert sqlserver_databases().contains('state = 0 AND HAS_DBACCESS(name) = 1')
	assert (use_schema(.oracle, 'hr') or { '' }) == 'ALTER SESSION SET CURRENT_SCHEMA = "hr"'
	assert use_schema(.sqlite, 'main') == none
	assert use_schema(.clickhouse, 'default') == none
}

fn test_postgres_ddl() {
	cols := [
		DdlColumn{ name: 'id', data_type: 'integer', not_null: true },
		DdlColumn{ name: 'name', data_type: 'character varying(40)', default_value: "'x'::character varying" },
	]
	constraints := [DdlConstraint{ name: 't_pkey', definition: 'PRIMARY KEY (id)' }]
	assert postgres_table_ddl('public', 't', cols, constraints, [
		'CREATE INDEX t_name ON public.t USING btree (name)',
	], &DdlExtras{}) == 'create table "public"."t"\n(\n    "id" integer not null,\n    "name" character varying(40) default \'x\'::character varying,\n    constraint "t_pkey" PRIMARY KEY (id)\n);\n\nCREATE INDEX t_name ON public.t USING btree (name);\n'
}

fn test_postgres_ddl_rebuilds_comments_owner_grants_and_triggers() {
	cols := [
		DdlColumn{ name: 'id', data_type: 'integer', not_null: true },
		DdlColumn{ name: 'note', data_type: 'text', comment: "what's this" },
	]
	extras := DdlExtras{
		comment:  'Orders'
		owner:    'app owner'
		grants:   [
			DdlGrant{ grantee: 'PUBLIC', privileges: 'select' },
			DdlGrant{ grantee: 'reader', privileges: 'insert, select', grantable: true },
		]
		triggers: ['CREATE TRIGGER t_audit AFTER INSERT ON public.t FOR EACH ROW EXECUTE FUNCTION audit();  ']
	}
	assert postgres_table_ddl('public', 't', cols, [], [
		'CREATE INDEX t_note ON public.t USING btree (note)',
	], &extras) == [
		'create table "public"."t"',
		'(',
		'    "id" integer not null,',
		'    "note" text',
		');',
		'',
		'comment on table "public"."t" is \'Orders\';',
		'',
		'comment on column "public"."t"."note" is \'what\'\'s this\';',
		'',
		'alter table "public"."t"',
		'    owner to "app owner";',
		'',
		'grant select on "public"."t" to public;',
		'grant insert, select on "public"."t" to "reader" with grant option;',
		'',
		'CREATE INDEX t_note ON public.t USING btree (note);',
		'',
		'CREATE TRIGGER t_audit AFTER INSERT ON public.t FOR EACH ROW EXECUTE FUNCTION audit();',
		'',
	].join('\n')
}

fn test_snowflake_quotes_names_and_reads_its_information_schema() {
	driver := DbDriver.snowflake
	assert quote_ident(driver, 'My "Table"') == '"My ""Table"""'
	assert quote_literal(driver, "it's a \\ path") == "'it''s a \\\\ path'"
	assert qualified(driver, 'PUBLIC', 'ORDERS') == '"PUBLIC"."ORDERS"'
	assert (current_schema(driver) or { '' }) == 'SELECT CURRENT_SCHEMA()'
	assert (use_schema(driver, 'Sales') or { '' }) == 'USE SCHEMA "Sales"'
	assert schemas(driver, true).contains('information_schema.schemata')
	assert schemas(driver, false).contains("<> 'INFORMATION_SCHEMA'")
	assert tables(driver, 'PUBLIC').contains("table_schema = 'PUBLIC'")
	query := columns(driver, 'PUBLIC', 'ORDERS')
	assert query.contains("'NUMBER(' || numeric_precision")
	assert query.contains("table_name = 'ORDERS' ORDER BY ordinal_position")
	assert completion_columns(driver, &CompletionScope(All{})).contains('LIMIT 50000')
	assert (routines(driver, 'PUBLIC') or { '' }).contains('information_schema.procedures')
	assert (sequences(driver, 'PUBLIC') or { '' }).contains('information_schema.sequences')
	assert table_page(driver, 'PUBLIC', 'ORDERS', none, [], 50, 25) ==
		'SELECT * FROM "PUBLIC"."ORDERS" LIMIT 26 OFFSET 50'
	failed := edit_statement(driver, 'PUBLIC', 'T', &DbRowEdit(Insert{})) or { err.msg() }
	assert failed == 'Snowflake needs at least one column value to insert'
}

fn test_completion_reads_the_default_schema_without_the_shared_cap() {
	only := completion_columns(.oracle, &CompletionScope(Only{ schema: "APP's" }))
	assert only.ends_with("AND c.owner = 'APP''s' ORDER BY c.owner, c.table_name, c.column_id")
	rest := completion_columns(.oracle, &CompletionScope(Except{ schema: 'APP' }))
	assert rest.contains("AND c.owner <> 'APP' ORDER BY")
	assert rest.ends_with(' FETCH FIRST 50000 ROWS ONLY')
	all := completion_columns(.oracle, &CompletionScope(All{}))
	assert all.ends_with("'XS\$NULL') ORDER BY c.owner, c.table_name, c.column_id FETCH FIRST 50000 ROWS ONLY")
	schema_columns := {
		DbDriver.postgres:   'n.nspname'
		DbDriver.mysql:      'c.table_schema'
		DbDriver.clickhouse: 'c.database'
		DbDriver.snowflake:  'c.table_schema'
		DbDriver.sql_server: 'c.TABLE_SCHEMA'
		DbDriver.sqlite:     "'main'"
	}
	for driver, column in schema_columns {
		selected := completion_columns(driver, &CompletionScope(Only{ schema: 'app' }))
		excluded := completion_columns(driver, &CompletionScope(Except{ schema: 'app' }))
		assert selected.contains(" AND ${column} = 'app' ORDER BY ")
		assert !selected.contains('LIMIT') && !selected.contains('FETCH FIRST')
		assert excluded.contains(" AND ${column} <> 'app' ORDER BY ")
		assert excluded.ends_with(' LIMIT 50000') == (driver !in [.sqlite, .sql_server])
	}
}

fn test_postgres_catalog_queries_run_on_older_servers() {
	driver := DbDriver.postgres
	completion := completion_columns(driver, &CompletionScope(All{}))
	index_query := indexes(driver, 's', 't')
	routine_query := routines(driver, 's') or { panic('expected PostgreSQL routines query') }
	for query in [
		schemas(driver, true),
		schemas(driver, false),
		tables(driver, 's'),
		columns(driver, 's', 't'),
		index_query.clone(),
		completion.clone(),
		foreign_keys(driver),
		table_foreign_keys(driver, 's', 't'),
		triggers(driver, 's', 't'),
		routine_query.clone(),
		sequences(driver, 's') or { panic('expected PostgreSQL sequences query') },
	] {
		upper := query.to_upper_ascii()
		assert !upper.contains('LATERAL') && !upper.contains('ORDINALITY') && !upper.contains('ATTIDENTITY')
	}
	assert postgres_legacy(completion) == none
	assert postgres_legacy(index_query) == none
	legacy := postgres_legacy(routine_query) or { panic('expected legacy routine query') }
	assert !legacy.contains('prokind') && legacy.contains('NOT p.proisagg')
	properties := postgres_legacy(table_properties(driver, 's', 't') or { '' }) or { '' }
	assert properties != '' && !properties.contains('relam') && !properties.contains('partkeydef')
}
