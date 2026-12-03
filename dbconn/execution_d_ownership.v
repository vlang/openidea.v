module dbconn

import time

fn (p &Pool) cancel_query(statement string) {
	cancel := new_cancellation_token()
	p.cancel_query_with_cancel(statement, &cancel)
}

fn (p &Pool) cancel_query_with_cancel(statement string, parent &CancellationToken) {
	parent.check() or { return }
	c := p.cell.get()
	d := c.services.deps()
	if p.transaction_read_only() {
		mut options := c.options.clone()
		options.timeout_secs = 2
		manager := Manager{ options: options }
		cancel := parent.with_deadline(time.sys_mono_now() + i64(2) * 1000000000)
		mut connection := manager.connect_with_cancel(&c.services, &cancel) or { return }
		defer { if connection.live { d.disconnect(&d.context, connection.handle) } }
		d.pg_start(&d.context, connection.handle, &connection.options.local_settings, optional_text(connection.context.current), &cancel) or { return }
		query := statement + '; ROLLBACK'
		d.command(&d.context, connection.handle, &query, 2, &cancel) or {}
	} else {
		p.rows_with_cancel(&statement, 1, parent) or {}
	}
}

pub fn (p &Pool) rows(statement &string, max u64) ![][]Cell {
	cancel := new_cancellation_token()
	return p.rows_with_cancel(statement, max, &cancel)
}

fn (p &Pool) rows_with_cancel(statement &string, max u64, cancel &CancellationToken) ![][]Cell {
	c := p.cell.get()
	driver := p.driver()
	if driver in [.jdbc, .clickhouse, .snowflake] {
		d := c.services.deps()
		cancel.check()!
		fetched := d.engine_execute(&d.context, driver, c.external_handle, ?string(none), statement, 0, max, .text, cancel)!
		return fetched.rows.clone()
	}
	mut connection := acquire_with_cancel(p, cancel)!
	defer { connection.drop() }
	connection.apply_context(none)!
	owned := connection.begin_read_only_with_cancel(cancel)!
	connection.check_protected_statement(statement) or { return connection.finish_error(owned, err) }
	fetched := connection.fetch_rows_with_cancel(statement, max, cancel) or { return connection.finish_error(owned, err) }
	if owned { connection.end_read_only(true)! }
	return fetched.rows.clone()
}

pub fn (p &Pool) execute(statement &string, max_rows u64, cancel &CancellationToken) !QueryResult {
	return p.execute_from(statement, 0, max_rows, cancel)
}

pub fn (p &Pool) execute_from(statement &string, skip u64, max_rows u64, cancel &CancellationToken) !QueryResult {
	c := p.cell.get()
	driver := p.driver()
	if driver in [.jdbc, .clickhouse, .snowflake] {
		d := c.services.deps()
		started := time.sys_mono_now()
		fetched := d.engine_execute(&d.context, driver, c.external_handle, ?string(none), statement, skip, max_rows, .display, cancel)!
		return query_result(statement, fetched, started)
	}
	mut connection := acquire(p)!
	defer { connection.drop() }
	connection.apply_context(none) or {
		if cancel.is_cancelled() {
			connection.discard()
			return failure(.cancelled, 'cancelled')
		}
		return err
	}
	result := connection.execute_from(p, statement, skip, max_rows, cancel) or {
		if cancel.is_cancelled() {
			connection.discard()
			return failure(.cancelled, 'cancelled')
		}
		return err
	}
	if cancel.is_cancelled() {
		connection.discard()
		return failure(.cancelled, 'cancelled')
	}
	return result
}

pub fn (p &Pool) transaction(statements &[]EditStatement) !u64 {
	if p.transaction_read_only() {
		return failure(.invalid_input, 'Cannot submit table changes on a read-only PostgreSQL source')
	}
	driver := p.driver()
	c := p.cell.get()
	d := c.services.deps()
	if driver == .jdbc {
		return failure(.invalid_input, 'Custom JDBC table editing is unsupported')
	}
	if driver == .clickhouse {
		return failure(.invalid_input, 'ClickHouse does not support transactions')
	}
	if driver == .snowflake {
		return d.engine_transaction(&d.context, driver, c.external_handle, statements)
	}
	mut connection := acquire(p)!
	defer { connection.drop() }
	connection.apply_context(none)!
	if driver == .oracle {
		total := d.engine_transaction(&d.context, driver, connection.slots[0].handle, statements) or {
			connection.discard()
			return err
		}
		return total
	}
	total := transaction_on(mut connection, statements) or {
		rollback := if driver == .sql_server {
			'IF @@TRANCOUNT > 0 ROLLBACK TRAN'
		} else {
			'ROLLBACK'
		}
		connection.raw_command(&rollback) or { connection.discard() }
		return err
	}
	return total
}

fn transaction_on(mut connection Held, statements &[]EditStatement) !u64 {
	driver := connection.pool.driver()
	c := connection.pool.cell.get()
	d := c.services.deps()
	cancel := new_cancellation_token()
	begin := begin_statement(driver)
	connection.raw_command(&begin)!
	mut total := u64(0)
	for item in statements {
		n := d.command(&d.context, connection.slots[0].handle, &item.statement, c.options.timeout_secs, &cancel) or {
			return if driver == .sql_server {
				mssql_err(err)
			} else {
				db_err(err)
			}
		}
		mismatch := if driver == .sql_server {
			n != 1
		} else {
			n > 1 || (n == 0 && driver != .mysql)
		}
		if item.expect_one && mismatch {
			return failure(.invalid_input, '${item.statement}: expected to change 1 row, changed ${n}; nothing was saved')
		}
		total += n
	}
	commit := if driver == .sql_server { 'COMMIT TRAN' } else { 'COMMIT' }
	connection.raw_command(&commit)!
	return total
}

pub fn (p &Pool) read_workspace_postgres(request &WorkspaceInputRequest, selection ?[]string, cancel &CancellationToken) !WorkspaceInput {
	if p.driver() != .postgres {
		return failure(.internal, 'Expected a PostgreSQL workspace connection')
	}
	cancel.check()!
	mut connection := acquire_with_cancel(p, cancel)!
	defer { connection.drop() }
	c := p.cell.get()
	d := c.services.deps()
	mut backend := BackendIdentity{}
	budget := cancel.with_deadline(time.sys_mono_now() + i64(30) * 1000000000)
	result := workspace_on(mut connection, request, selection, &budget, mut backend) or {
		if pid := backend.value {
			cleanup := new_deadline_token(3)
			p.cancel_query_with_cancel('SELECT pg_catalog.pg_cancel_backend(${pid})', &cleanup)
		}
		connection.discard()
		return err
	}
	// Successful reads release their backend by rollback without a PID cancel.
	rollback := 'ROLLBACK'
	cleanup := new_deadline_token(3)
	d.command(&d.context, connection.slots[0].handle, &rollback, 3, &cleanup) or {
		connection.discard()
		return result
	}
	connection.slots[0].in_transaction = false
	return result
}

fn workspace_on(mut connection Held, request &WorkspaceInputRequest, selection ?[]string, cancel &CancellationToken, mut backend BackendIdentity) !WorkspaceInput {
	c := connection.pool.cell.get()
	d := c.services.deps()
	cancel.check()!
	if connection.pool.transaction_read_only() {
		connection.begin_read_only_with_cancel(cancel)!
	} else {
		begin := 'BEGIN READ ONLY'
		d.command(&d.context, connection.slots[0].handle, &begin, 30, cancel) or { return db_err(err) }
	}
	query := "SELECT pg_catalog.pg_backend_pid(), pg_catalog.current_setting('transaction_read_only') = 'on'"
	fetched := fetch(&c.services, connection.slots[0].handle, &query, 0, 1, .text, cancel, 30)!
	if fetched.rows.len == 0 || fetched.rows[0].len < 2 {
		return failure(.protocol, 'PostgreSQL workspace transaction check returned no row')
	}
	pid := fetched.rows[0][0].text.clone()
	for ch in pid.bytes() {
		if !ch.is_digit() { return failure(.protocol, 'invalid PostgreSQL backend id') }
	}
	backend.value = pid
	if fetched.rows[0][1].text !in ['t', 'true'] {
		return failure(.permission_denied, 'Workspace PostgreSQL transaction is not read-only')
	}
	cancel.check()!
	result := d.workspace_read(&d.context, connection.slots[0].handle, request, selection, cancel, 30)!
	cancel.check()!
	return result
}
