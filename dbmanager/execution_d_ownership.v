module dbmanager

import dbsql
import time

pub fn (m &DbManager) execute(id &string, statement &string, max_rows u64, cancel &CancellationToken) !QueryResult {
	return m.execute_from(id, statement, 0, max_rows, cancel, none)
}

pub fn (m &DbManager) validate_script(id &string, statements &[]SqlStatement) ! {
	return m.validate_console_script(id, statements, none)
}

pub fn (m &DbManager) validate_console_script(id &string, statements &[]SqlStatement, console ?ConsoleId) ! {
	if statements.len <= 1 { return }
	source := m.source(id) or { return }
	if source.driver != .postgres || !source.read_only { return }
	mut pool := m.pool(id)!
	defer { pool.drop() }
	if !pool.spec().transaction_read_only { return }
	d := m.deps()
	for statement in statements {
		d.validate_pg_read_only(&d.context, &statement.text) or {
			message := err.msg()
			if editor := optional_console(&console) {
				m.finish_postgres_console_transaction(id, &editor, false)!
			} else {
				m.finish_transaction(id, false)!
			}
			return failure(.invalid_input, message)
		}
	}
}

pub fn (m &DbManager) execute_from(id &string, statement &string, skip u64, max_rows u64, cancel &CancellationToken, schema ?string) !QueryResult {
	return m.execute_in_console(id, statement, skip, max_rows, cancel, schema, none)
}

pub fn (m &DbManager) execute_in_console(id &string, statement &string, skip u64, max_rows u64, cancel &CancellationToken, schema ?string, console ?ConsoleId) !QueryResult {
	result := m.run(id, statement, skip, max_rows, cancel, schema, console) or {
		kind := error_kind(err)
		message := err.msg()
		if kind !in [.cancelled, .permission_denied] { m.remember_statement(id, statement) }
		return failure(kind, message)
	}
	m.remember_statement(id, statement)
	return result.clone()
}

pub fn (m &DbManager) read_row(id &string, statement &string, row u64, cancel &CancellationToken, schema ?string) !QueryResult {
	return m.read_console_row(id, statement, row, cancel, schema, none)
}

pub fn (m &DbManager) read_console_row(id &string, statement &string, row u64, cancel &CancellationToken, schema ?string, console ?ConsoleId) !QueryResult {
	return m.run_paged(id, statement, row, 1, cancel, schema, console, false)
}

pub fn (m &DbManager) release_result(id &string, statement &string, schema ?string) {
	m.release_console_result(id, statement, schema, none)
}

pub fn (m &DbManager) release_console_result(id &string, statement &string, schema ?string, console ?ConsoleId) {
	d := m.deps()
	d.cursor(&d.context, &CursorRequest{ kind: .release, target: id.clone(), statement: statement.clone(), schema: schema, console: console })
}

fn (m &DbManager) remember_statement(id &string, statement &string) {
	source, _ := split_target(id)
	stamp := f64(time.now().unix_milli())
	mut queue := <-m.cell.get().recorder
	queue.records << HistoryRecord{ source: source, entry: HistoryEntry{ text: statement.clone(), time: stamp } }
	m.cell.get().recorder <- queue
	notify_recorder(m.cell.get().recorder_wake)
}

pub fn (m &DbManager) history(id &string) ![]HistoryEntry {
	source, _ := split_target(id)
	d := m.deps()
	return d.history_list(&d.context, m.history_scope(), &source)
}

pub fn (m &DbManager) remove_history(id &string, texts &TextSelection) ! {
	source, _ := split_target(id)
	d := m.deps()
	return d.history_remove(&d.context, m.history_scope(), &source, texts)
}

pub fn (m &DbManager) explain(id &string, statement &string, cancel &CancellationToken, schema ?string) ![]PlanNode {
	return m.explain_in_console(id, statement, cancel, schema, none)
}

pub fn (m &DbManager) explain_in_console(id &string, statement &string, cancel &CancellationToken, schema ?string, console ?ConsoleId) ![]PlanNode {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	driver := pool.driver()
	if driver == .jdbc {
		source := m.source(id)!
		if source.vendor != 'duckdb' || !pool.spec().version.starts_with('DuckDB ') {
			return failure(.invalid_input, 'Custom JDBC execution plans are unsupported')
		}
		sql := statement.trim_space().trim_right(';')
		if sql.contains(';') {
			literal := dbsql.quote_literal(driver, sql.clone())
			check := "SELECT json_array_length(json_serialize_plan(${literal}), '\$.plans')"
			result := m.run(id, &check, 0, 1, cancel, optional_text(schema), optional_console(&console))!
			if first_value(&result.rows, 0) or { '' } != '1' {
				return failure(.invalid_input, 'Choose one statement to explain')
			}
		}
		query := 'EXPLAIN (FORMAT JSON) ${sql}'
		result := m.run(id, &query, 0, 3, cancel, schema, console)!
		return d.plan_parse(&d.context, driver, &result, true)
	}
	if driver == .oracle {
		plan_id := 'OPENIDEA${time.now().nanosecond}'
		query := "EXPLAIN PLAN SET STATEMENT_ID = '${plan_id}' FOR ${statement.trim_space().trim_right(';')}"
		m.run(id, &query, 0, max_meta_rows, cancel, schema, none)!
		read := d.oracle_plan_query(&d.context, &plan_id, false)!
		result := m.run(id, &read, 0, max_meta_rows, cancel, none, none)!
		nodes := d.plan_parse(&d.context, driver, &result, false) or {
			if cleanup := d.oracle_plan_query(&d.context, &plan_id, true) {
				m.run(id, &cleanup, 0, 0, cancel, none, none) or {}
			}
			return err
		}
		if cleanup := d.oracle_plan_query(&d.context, &plan_id, true) {
			m.run(id, &cleanup, 0, 0, cancel, none, none) or {}
		}
		return nodes.clone()
	}
	query := d.plan_explain(&d.context, driver, statement)!
	result := m.run(id, &query, 0, max_meta_rows, cancel, schema, console)!
	return d.plan_parse(&d.context, driver, &result, false)
}

fn (m &DbManager) run(id &string, statement &string, skip u64, max_rows u64, cancel &CancellationToken, schema ?string, console ?ConsoleId) !QueryResult {
	return m.run_paged(id, statement, skip, max_rows, cancel, schema, console, true)
}

fn (m &DbManager) run_paged(id &string, statement &string, skip u64, max_rows u64, cancel &CancellationToken, schema ?string, console ?ConsoleId, paging bool) !QueryResult {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	driver := pool.driver()
	mut expected := ?bool(none)
	if editor := optional_console(&console) { expected = editor.expected_manual }
	if expected != none && driver != .postgres { return postgres_console_mode_changed() }
	if driver == .jdbc {
		return pool.query(&QueryRequest{ kind: .jdbc_console, statement: statement.clone(), skip: skip, max_rows: max_rows, schema: schema, console: console }, cancel)
	}
	if driver == .clickhouse && console != none {
		return pool.query(&QueryRequest{ kind: .clickhouse_console, statement: statement.clone(), skip: skip, max_rows: max_rows, console: console }, cancel)
	}
	editor := if driver == .postgres { optional_console(&console) } else { ?ConsoleId(none) }
	mut session := u64(0)
	mut has_session := false
	if editor_value := optional_console(&editor) {
		found := d.session(&d.context, &SessionRequest{ kind: .get_console, target: id.clone(), pool: pool.spec().handle, console: editor_value.clone() })!
		session = found.session
		has_session = found.present
	} else {
		mut st := <-m.cell.get().state
		has_session = *id in st.sessions
		session = st.sessions[*id]
		m.cell.get().state <- st
	}
	if manual := expected {
		if manual != has_session { return postgres_console_mode_changed() }
	}
	protected := pool.spec().transaction_read_only
	cursor := protected || d.cursor_statement(&d.context, statement)
	if !cursor || (protected && skip == 0 && paging) {
		d.cursor(&d.context, &CursorRequest{ kind: .release_target, target: id.clone() })
	}
	if paging && !has_session && (skip > 0 || protected) && pool.spec().keeps_cursors && cursor {
		started := time.now().unix_milli()
		request := QueryRequest{ kind: .cursor_resume, statement: statement.clone(), skip: skip, max_rows: max_rows, schema: optional_text(schema), console: optional_console(&editor), protected: protected }
		resumed := d.resume(&d.context, pool.spec().handle, id, &request, cancel)!
		if resumed.available {
			mut result := resumed.result.clone()
			result.statement = statement.clone()
			result.elapsed_ms = f64(time.now().unix_milli() - started)
			return result.clone()
		}
		if protected && skip > 0 {
			return failure(.invalid_input, 'This read-only result is no longer open at this page. Run the query again.')
		}
		held := d.acquire(&d.context, pool.spec().handle)!
		d.apply_context(&d.context, held, optional_text(schema)) or {
			d.held_release(&d.context, held, false)
			return err
		}
		// Starting the cursor consumes the held connection, including on failure.
		mut result := pool.query(&QueryRequest{ kind: .cursor_start, held: held, statement: statement.clone(), skip: skip, max_rows: max_rows, schema: schema, console: editor, protected: protected }, cancel)!
		result.statement = statement.clone()
		result.elapsed_ms = f64(time.now().unix_milli() - started)
		return result.clone()
	}
	if !has_session {
		if schema == none {
			return pool.query(&QueryRequest{ kind: .execute, statement: statement.clone(), skip: skip, max_rows: max_rows }, cancel)
		}
		held := d.acquire(&d.context, pool.spec().handle)!
		mut discard := false
		defer { d.held_release(&d.context, held, discard) }
		d.apply_context(&d.context, held, optional_text(schema)) or {
			if cancel.is_cancelled() {
				discard = true
				return failure(.cancelled, 'cancelled')
			}
			return err
		}
		result := pool.query(&QueryRequest{ kind: .held, held: held, statement: statement.clone(), skip: skip, max_rows: max_rows, schema: schema }, cancel) or {
			if cancel.is_cancelled() {
				discard = true
				return failure(.cancelled, 'cancelled')
			}
			return err
		}
		if cancel.is_cancelled() {
			discard = true
			return failure(.cancelled, 'cancelled')
		}
		return result.clone()
	}
	if driver == .clickhouse {
		return failure(.invalid_input, 'ClickHouse manual transactions are unsupported')
	}
	return pool.query(&QueryRequest{ kind: .manual, session: session, statement: statement.clone(), skip: skip, max_rows: max_rows, schema: schema, console: editor }, cancel)
}

pub fn (m &DbManager) set_manual_commit(id &string, manual bool) ! {
	d := m.deps()
	if manual {
		source := m.source(id)!
		if source.driver == .jdbc {
			return failure(.invalid_input, 'Custom JDBC manual transactions are unsupported')
		}
		if source.driver == .clickhouse {
			return failure(.invalid_input, 'ClickHouse manual transactions are unsupported')
		}
		mut st := <-m.cell.get().state
		exists := *id in st.sessions
		m.cell.get().state <- st
		if exists { return }
		reply := d.session(&d.context, &SessionRequest{ kind: .create, target: id.clone() })!
		mut publish := <-m.cell.get().state
		if *id in publish.sessions {
			m.cell.get().state <- publish
			m.end_session(reply.session)
			return
		}
		publish.sessions[id.clone()] = reply.session
		m.cell.get().state <- publish
	} else {
		mut st := <-m.cell.get().state
		exists := *id in st.sessions
		session := st.sessions[*id]
		st.sessions.delete(*id)
		m.cell.get().state <- st
		if exists { m.end_session(session) }
	}
}

pub fn (m &DbManager) finish_transaction(id &string, commit bool) ! {
	if source := m.source(id) {
		if source.driver == .clickhouse {
			return failure(.invalid_input, 'ClickHouse manual transactions are unsupported')
		}
		if source.driver == .jdbc {
			return failure(.invalid_input, 'Custom JDBC manual transactions are unsupported')
		}
	}
	mut st := <-m.cell.get().state
	exists := *id in st.sessions
	session := st.sessions[*id]
	m.cell.get().state <- st
	if !exists { return }
	d := m.deps()
	d.session(&d.context, &SessionRequest{ kind: .finish, target: id.clone(), session: session, commit: commit })!
}

pub fn (m &DbManager) set_postgres_console_manual(id &string, console &ConsoleId, manual bool) !bool {
	source := m.source(id)!
	if source.driver != .postgres {
		return failure(.invalid_input, 'Scoped manual transactions require a PostgreSQL data source')
	}
	d := m.deps()
	if manual {
		mut pool := m.pool(id)!
		defer { pool.drop() }
		reply := d.session(&d.context, &SessionRequest{ kind: .enable_console, target: id.clone(), pool: pool.spec().handle, console: console.clone() })!
		return reply.created
	}
	if mut pool := m.opened_pool(id) {
		defer { pool.drop() }
		d.session(&d.context, &SessionRequest{ kind: .release_console, target: id.clone(), pool: pool.spec().handle, console: console.clone() })!
	}
	return false
}

pub fn (m &DbManager) finish_postgres_console_transaction(id &string, console &ConsoleId, commit bool) ! {
	mut pool := m.opened_pool(id) or { return postgres_console_mode_changed() }
	defer { pool.drop() }
	d := m.deps()
	session := d.session(&d.context, &SessionRequest{ kind: .get_console, target: id.clone(), pool: pool.spec().handle, console: console.clone() })!
	if !session.present { return postgres_console_mode_changed() }
	d.session(&d.context, &SessionRequest{ kind: .finish, target: id.clone(), pool: pool.spec().handle, session: session.session, console: console.clone(), commit: commit })!
}

pub fn (m &DbManager) table_page(id &string, schema &string, table &string, filter ?string, sort &[]SortKey, offset u64, limit u64, cancel &CancellationToken) !TablePage {
	mut pool := m.pool(id)!
	defer { pool.drop() }
	return table_page_on(&pool, none, schema, table, filter, sort, offset, limit, cancel)
}

pub fn (m &DbManager) catalog_table_page(id &string, catalog &string, schema &string, table &string, filter ?string, sort &[]SortKey, offset u64, limit u64, cancel &CancellationToken) !TablePage {
	mut pool := m.duckdb_catalog_pool(id)!
	defer { pool.drop() }
	return table_page_on(&pool, catalog.clone(), schema, table, filter, sort, offset, limit, cancel)
}

fn jdbc_quote(name &string, quote &string) string {
	if *quote == '' { return name.clone() }
	return '${*quote}${name.replace(*quote, *quote + *quote)}${*quote}'
}

fn table_page_on(pool &Pool, catalog ?string, schema &string, table &string, filter ?string, sort &[]SortKey, offset u64, limit u64, cancel &CancellationToken) !TablePage {
	details := table_details_on(pool, optional_text(catalog), schema, table)!
	mut result := QueryResult{}
	if pool.driver() == .jdbc {
		quote := pool.spec().identifier_quote.clone()
		mut names := []string{}
		if cat := catalog { names << cat.clone() }
		if catalog != none || *schema != '' { names << schema.clone() }
		names << table.clone()
		if quote == '' {
			mut validate := names.clone()
			for key in sort { validate << key.column.clone() }
			for name in validate {
				for character in name.bytes() {
					if !character.is_alnum() && character != `_` {
						return failure(.invalid_input, 'This JDBC driver cannot quote the selected identifier')
					}
				}
			}
		}
		mut qualified := []string{}
		for name in names { qualified << jdbc_quote(&name, &quote) }
		name := qualified.join('.')
		mut query := 'SELECT * FROM ${name}'
		// Match sql::table_select while retaining the JDBC quote as an explicit
		// owned value rather than hiding its lifetime in an owning closure capture.
		if clause := filter {
			mut condition := clause.trim_space()
			if condition.starts_with('WHERE ') || condition.starts_with('where ') {
				condition = condition[6..]
			}
			if at := condition.index(';') { condition = condition[..at] }
			condition = condition.trim_space()
			if condition != '' { query += ' WHERE ${condition}' }
		}
		if sort.len > 0 {
			mut order := []string{}
			for key in sort {
				order << jdbc_quote(&key.column, &quote) + if key.descending { ' DESC' } else { '' }
			}
			query += ' ORDER BY ' + order.join(', ')
		}
		result = pool.query(&QueryRequest{ kind: .jdbc_page, statement: query, skip: offset, max_rows: limit }, cancel)!
	} else {
		query := dbsql.table_page(pool.driver(), schema.clone(), table.clone(), filter, sort.clone(), offset, limit)
		result = pool.query(&QueryRequest{ kind: .execute, statement: query, max_rows: limit }, cancel)!
	}
	if result.columns.len == 0 {
		for column in details.columns {
			result.columns << ResultColumn{ name: column.name.clone(), type_name: column.data_type.clone() }
		}
	}
	return TablePage{ result: result, details: details, offset: f64(offset) }
}

pub fn (m &DbManager) apply_edits(id &string, schema &string, table &string, edits &[]DbRowEdit) !u64 {
	source := m.source(id)!
	if source.read_only { return failure(.permission_denied, 'the data source is read-only') }
	if source.driver == .clickhouse {
		return failure(.invalid_input, 'ClickHouse table editing is unsupported')
	}
	mut pool := m.pool(id)!
	defer { pool.drop() }
	mut statements := []EditStatement{}
	for edit in edits {
		query := dbsql.edit_statement(pool.driver(), schema.clone(), table.clone(), edit) or { return failure(.invalid_input, err.msg()) }
		statements << EditStatement{ sql: query, exactly_one: edit !is dbsql.Insert }
	}
	d := m.deps()
	return d.transaction(&d.context, pool.spec().handle, &statements)
}
