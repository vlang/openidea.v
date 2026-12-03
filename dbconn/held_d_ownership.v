module dbconn

import dbsql
import time

pub struct Held implements Drop {
	pool Pool
mut:
	slots       []Physical
	external    bool
	engine_held bool
	discarded   bool
	schema      ?string
}

pub fn acquire(pool &Pool) !Held {
	cancel := new_cancellation_token()
	return acquire_with_cancel(pool, &cancel)
}

fn acquire_with_cancel(pool &Pool, cancel &CancellationToken) !Held {
	driver := pool.driver()
	c := pool.cell.get()
	if driver == .jdbc {
		return failure(.invalid_input, 'Custom JDBC manual transactions are unsupported')
	}
	if driver in [.clickhouse, .snowflake] {
		if pool.is_closed() {
			return failure(.io, if driver == .clickhouse {
				'ClickHouse connection is closed'
			} else {
				'Snowflake connection is closed'
			})
		}
		return Held{ pool: pool.clone(), slots: [Physical{ handle: c.external_handle, options: c.options.clone() }], external: true }
	}
	if driver == .oracle {
		d := c.services.deps()
		connection := d.engine_acquire(&d.context, driver, c.external_handle, cancel)!
		return Held{ pool: pool.clone(), slots: [Physical{ handle: connection.handle, context: connection.context.clone(), options: c.options.clone() }], engine_held: true }
	}
	connection := pool.get_with_cancel(cancel)!
	return Held{ pool: pool.clone(), slots: [connection] }
}

pub fn (mut h Held) drop() {
	if h.slots.len > 0 {
		connection := h.slots.pop()
		if h.engine_held {
			if connection.live {
				c := h.pool.cell.get()
				d := c.services.deps()
				d.engine_release(&d.context, .oracle, c.external_handle, connection.handle, h.discarded)
			}
		} else if !h.external {
			h.pool.release(connection, h.discarded)
		}
	}
	h.slots = []Physical{}
	h.pool.drop()
}

pub fn (h &Held) context() ?Context {
	if h.slots.len == 0 || h.pool.driver() !in [.postgres, .mysql, .sql_server, .oracle] {
		return none
	}
	return h.slots[0].context.clone()
}

pub fn (mut h Held) invalidate_context() {
	if h.slots.len > 0 && h.pool.driver() in [.postgres, .mysql, .sql_server, .oracle] {
		h.slots[0].context.known = false
	}
}

fn control_statement(statement &string) string {
	return statement.trim_space().trim_right(';').trim_space().to_upper()
}

fn (mut h Held) before_statement(statement &string) {
	control := control_statement(statement)
	if h.pool.driver() == .mysql {
		if control in ['BEGIN', 'START TRANSACTION'] {
			h.slots[0].in_transaction = true
			return
		}
		if control in ['COMMIT', 'ROLLBACK'] { return }
	}
	if context_may_change(statement) { h.invalidate_context() }
}

fn (mut h Held) after_statement(statement &string) {
	if h.pool.driver() == .mysql && control_statement(statement) in ['COMMIT', 'ROLLBACK'] {
		h.slots[0].in_transaction = false
	}
}

fn (h &Held) ensure_live() ! {
	if h.slots.len == 0 || !h.slots[0].live { return failure(.io, 'database connection is closed') }
}

fn (mut h Held) begin_read_only() !bool {
	cancel := new_deadline_token(h.pool.cell.get().options.timeout_secs)
	return h.begin_read_only_with_cancel(&cancel)
}

fn (mut h Held) begin_read_only_with_cancel(cancel &CancellationToken) !bool {
	h.ensure_live()!
	if !h.pool.transaction_read_only() || h.slots[0].in_transaction { return false }
	c := h.pool.cell.get()
	d := c.services.deps()
	d.pg_start(&d.context, h.slots[0].handle, &h.slots[0].options.local_settings, optional_text(h.slots[0].context.current), cancel)!
	h.slots[0].in_transaction = true
	return true
}

fn (h &Held) require_read_only_transaction() ! {
	if h.pool.transaction_read_only() && (h.slots.len == 0 || !h.slots[0].live || !h.slots[0].in_transaction) {
		return failure(.internal, 'PostgreSQL read-only transaction has not started')
	}
}

fn (mut h Held) check_protected_statement(statement &string) ! {
	h.require_read_only_transaction()!
	if h.pool.transaction_read_only() {
		c := h.pool.cell.get()
		d := c.services.deps()
		d.pg_validate(&d.context, statement)!
		d.pg_check_single(&d.context, h.slots[0].handle, statement)!
	}
}

fn (mut h Held) end_read_only(commit bool) ! {
	if !h.pool.transaction_read_only() { return }
	h.ensure_live()!
	c := h.pool.cell.get()
	d := c.services.deps()
	d.pg_end(&d.context, h.slots[0].handle, commit) or {
		h.disconnect_current()
		return err
	}
	h.slots[0].in_transaction = false
	h.slots[0].context = new_context(optional_text(h.slots[0].context.default_value))
}

fn (mut h Held) finish_error(owned bool, e IError) IError {
	if owned { h.end_read_only(false) or {} }
	return e
}

pub fn (mut h Held) apply_context(schema ?string) ! {
	h.ensure_live()!
	driver := h.pool.driver()
	if driver == .snowflake {
		h.schema = if value := schema {
			if value != '' { ?string(value.clone()) } else { none }
		} else {
			none
		}
		return
	}
	if driver !in [.postgres, .mysql, .sql_server, .oracle] { return }
	if h.pool.transaction_read_only() {
		wanted := if value := schema {
			if value != '' {
				?string(dbsql.quote_ident(driver, value.clone()))
			} else {
				optional_text(h.slots[0].context.default_value)
			}
		} else {
			optional_text(h.slots[0].context.default_value)
		}
		if !h.slots[0].context.known || h.slots[0].context.current != wanted {
			c := h.pool.cell.get()
			d := c.services.deps()
			// The imported pg_read_only primitive applies SET LOCAL only while a
			// transaction owns the backend, matching the selected source's call.
			if h.slots[0].in_transaction {
				d.pg_select_path(&d.context, h.slots[0].handle, optional_text(wanted))!
			}
			h.slots[0].context.current = optional_text(wanted)
			h.slots[0].context.known = true
		}
		return
	}
	wanted := h.slots[0].context.wanted(driver, schema)
	if h.slots[0].context.known && h.slots[0].context.current == wanted { return }
	h.slots[0].context.known = false
	if statement := wanted {
		h.raw_command(&statement)!
	} else {
		if driver !in [.mysql, .postgres] {
			return failure(.internal, 'server context has no default')
		}
		if h.slots[0].in_transaction {
			return failure(.invalid_input, 'commit or roll back before clearing the selected database')
		}
		c := h.pool.cell.get()
		manager := Manager{ options: h.slots[0].options.clone() }
		fresh := manager.connect(&c.services) or { return db_err(err) }
		d := c.services.deps()
		d.disconnect(&d.context, h.slots[0].handle)
		h.slots[0] = fresh
	}
	h.slots[0].context.current = optional_text(wanted)
	h.slots[0].context.known = true
}

pub fn (mut h Held) restore_default() ! { h.apply_context(none)! }

fn (mut h Held) fetch_rows(statement &string, max u64) !Fetched {
	cancel := new_cancellation_token()
	return h.fetch_rows_with_cancel(statement, max, &cancel)
}

fn (mut h Held) fetch_rows_with_cancel(statement &string, max u64, cancel &CancellationToken) !Fetched {
	h.require_read_only_transaction()!
	h.ensure_live()!
	h.before_statement(statement)
	c := h.pool.cell.get()
	cancel.check()!
	fetched := if h.pool.driver() == .sql_server {
		mssql_fetch(&c.services, h.slots[0].handle, statement, 0, max, cancel, c.options.timeout_secs)!
	} else if h.pool.driver() == .oracle {
		d := c.services.deps()
		d.engine_execute(&d.context, .oracle, h.slots[0].handle, ?string(none), statement, 0, max, .text, cancel)!
	} else {
		fetch(&c.services, h.slots[0].handle, statement, 0, max, .text, cancel, c.options.timeout_secs)!
	}
	h.after_statement(statement)
	return fetched
}

pub fn (mut h Held) command(statement &string) ! {
	owned := h.begin_read_only()!
	h.check_protected_statement(statement) or { return h.finish_error(owned, err) }
	h.run_command(statement) or { return h.finish_error(owned, err) }
	if owned { h.end_read_only(true)! }
}

pub fn (mut h Held) begin_manual(driver DbDriver) ! {
	if h.pool.transaction_read_only() {
		h.begin_read_only()!
		return
	}
	statement := begin_statement(driver)
	h.run_command(&statement)!
}

pub fn (mut h Held) finish_manual(commit bool) ! {
	if h.pool.transaction_read_only() {
		h.end_read_only(commit)!
		return
	}
	statement := if commit { 'COMMIT' } else { 'ROLLBACK' }
	h.run_command(&statement)!
}

fn (mut h Held) run_command(statement &string) ! {
	h.before_statement(statement)
	h.raw_command(statement)!
	h.after_statement(statement)
}

fn (mut h Held) raw_command(statement &string) ! {
	h.ensure_live()!
	h.require_read_only_transaction()!
	driver := h.pool.driver()
	c := h.pool.cell.get()
	d := c.services.deps()
	cancel := new_cancellation_token()
	if driver == .clickhouse {
		return failure(.invalid_input, 'ClickHouse does not support transactions')
	}
	if driver in [.oracle, .snowflake] {
		text := if driver == .oracle { statement.trim_space() } else { statement.clone() }
		if text.trim_space() == '' { return }
		d.engine_execute(&d.context, driver, h.slots[0].handle, optional_text(h.schema), &text, 0, 0, .text, &cancel)!
		return
	}
	if driver == .sql_server {
		mssql_command(&c.services, h.slots[0].handle, statement, c.options.timeout_secs, &cancel)!
		return
	}
	d.command(&d.context, h.slots[0].handle, statement, c.options.timeout_secs, &cancel) or { return db_err(err) }
}

fn (mut h Held) disconnect_current() {
	if h.slots.len == 0 || !h.slots[0].live { return }
	if h.engine_held {
		c := h.pool.cell.get()
		d := c.services.deps()
		d.engine_release(&d.context, .oracle, c.external_handle, h.slots[0].handle, true)
		h.slots[0].live = false
	} else if !h.external {
		c := h.pool.cell.get()
		d := c.services.deps()
		d.disconnect(&d.context, h.slots[0].handle)
		h.slots[0].live = false
	}
	h.discarded = true
}

pub fn (mut h Held) discard() { h.disconnect_current() }

pub fn (mut h Held) execute(pool &Pool, statement &string, max_rows u64, cancel &CancellationToken) !QueryResult {
	return h.execute_from(pool, statement, 0, max_rows, cancel)
}

pub fn (mut h Held) execute_from(pool &Pool, statement &string, skip u64, max_rows u64, cancel &CancellationToken) !QueryResult {
	h.ensure_live()!
	if h.pool.driver() in [.clickhouse, .snowflake] {
		c := h.pool.cell.get()
		d := c.services.deps()
		started := time.sys_mono_now()
		fetched := d.engine_execute(&d.context, h.pool.driver(), h.slots[0].handle, optional_text(h.schema), statement, skip, max_rows, .display, cancel)!
		return query_result(statement, fetched, started)
	}
	owned := h.begin_read_only()!
	h.check_protected_statement(statement) or { return h.finish_error(owned, err) }
	result := h.run_statement(pool, statement, skip, max_rows, cancel) or {
		if cancel.is_cancelled() && h.pool.transaction_read_only() {
			h.disconnect_current()
			return failure(.cancelled, 'cancelled')
		}
		return h.finish_error(owned, err)
	}
	if cancel.is_cancelled() && h.pool.transaction_read_only() {
		h.disconnect_current()
		return failure(.cancelled, 'cancelled')
	}
	if owned { h.end_read_only(true)! }
	return result
}

fn (mut h Held) run_statement(pool &Pool, statement &string, skip u64, max_rows u64, cancel &CancellationToken) !QueryResult {
	h.require_read_only_transaction()!
	h.before_statement(statement)
	started := time.sys_mono_now()
	c := h.pool.cell.get()
	d := c.services.deps()
	driver := h.pool.driver()
	mut backend := ?string(none)
	if driver == .postgres {
		query := 'SELECT pg_backend_pid()'
		backend = backend_id(&c.services, h.slots[0].handle, &query, cancel, c.options.timeout_secs)
	}
	if driver == .mysql {
		query := 'SELECT CONNECTION_ID()'
		backend = backend_id(&c.services, h.slots[0].handle, &query, cancel, c.options.timeout_secs)
	}
	if cancel.is_cancelled() {
		h.signal_cancel(pool, backend)
		return failure(.cancelled, 'cancelled')
	}
	mut fetched := if driver == .sql_server {
		mssql_fetch(&c.services, h.slots[0].handle, statement, skip, max_rows, cancel, c.options.timeout_secs) or {
			if cancel.is_cancelled() { return failure(.cancelled, 'cancelled') }
			return err
		}
	} else if driver == .oracle {
		d.engine_execute(&d.context, driver, h.slots[0].handle, ?string(none), statement, skip, max_rows, .display, cancel)!
	} else {
		fetch(&c.services, h.slots[0].handle, statement, skip, max_rows, .display, cancel, c.options.timeout_secs) or {
			if cancel.is_cancelled() {
				h.signal_cancel(pool, backend)
				return failure(.cancelled, 'cancelled')
			}
			return err
		}
	}
	if cancel.is_cancelled() {
		h.signal_cancel(pool, backend)
		return failure(.cancelled, 'cancelled')
	}
	if driver in [.sqlite, .postgres, .mysql] && fetched.columns.len == 0 && looks_like_query(statement) {
		columns := d.prepare(&d.context, h.slots[0].handle, statement) or { []ResultColumn{} }
		fetched.columns = statement_columns(&columns)
	}
	h.after_statement(statement)
	return query_result(statement, fetched, started)
}

fn (h &Held) signal_cancel(pool &Pool, backend ?string) {
	if id := backend {
		statement := if h.pool.driver() == .postgres {
			'SELECT pg_cancel_backend(${id})'
		} else if h.pool.driver() == .mysql {
			'KILL QUERY ${id}'
		} else {
			''
		}
		if statement != '' { pool.cancel_query(statement) }
	}
}
