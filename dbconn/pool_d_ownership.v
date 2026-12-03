module dbconn

import sync.arc
import time
import dbsql

pub struct Physical {
mut:
	handle         u64
	context        Context
	options        ConnectOptions
	in_transaction bool
	live           bool = true
}

fn (h &Physical) deref() u64 {
	if !h.live { panic('live connection') }
	return h.handle
}

fn (mut h Physical) deref_mut() u64 {
	if !h.live { panic('live connection') }
	return h.handle
}

pub struct Manager {
	options ConnectOptions
}

fn (m &Manager) initialize(s &Services, handle u64) !Physical {
	cancel := new_deadline_token(m.options.timeout_secs)
	return m.initialize_with_cancel(s, handle, &cancel)
}

fn (m &Manager) initialize_with_cancel(s &Services, handle u64, cancel &CancellationToken) !Physical {
	d := s.deps()
	mut context := Context{}
	if m.options.source.driver == .postgres {
		initial := initialize_postgres(&m.options, s, handle, cancel) or {
			d.disconnect(&d.context, handle)
			return err
		}
		context = new_context(optional_text(initial.value))
	} else if m.options.source.driver == .mysql {
		initial := initialize_mysql(s, handle, &m.options.init, m.options.timeout_secs, cancel) or {
			d.disconnect(&d.context, handle)
			return err
		}
		context = new_context(optional_text(initial.value))
	} else {
		for statement in m.options.init {
			d.command(&d.context, handle, &statement, m.options.timeout_secs, cancel) or {
				d.disconnect(&d.context, handle)
				return err
			}
		}
	}
	return Physical{ handle: handle, context: context, options: m.options.clone() }
}

fn (m &Manager) connect(s &Services) !Physical {
	cancel := new_deadline_token(m.options.timeout_secs)
	return m.connect_with_cancel(s, &cancel)
}

fn (m &Manager) connect_with_cancel(s &Services, cancel &CancellationToken) !Physical {
	cancel.check()!
	d := s.deps()
	handle := d.connect(&d.context, &m.options, cancel)!
	if m.options.source.driver == .postgres {
		po := PostgresOptions{ connection: m.options.clone() }
		po.verify_read_only(s, handle, cancel) or {
			d.disconnect(&d.context, handle)
			return err
		}
	}
	return m.initialize_with_cancel(s, handle, cancel)
}

fn (m &Manager) is_valid(s &Services, conn &Physical) ! {
	cancel := new_deadline_token(m.options.timeout_secs)
	m.is_valid_with_cancel(s, conn, &cancel)!
}

fn (m &Manager) is_valid_with_cancel(s &Services, conn &Physical, cancel &CancellationToken) ! {
	cancel.check()!
	d := s.deps()
	d.ping(&d.context, conn.handle, cancel)!
}

fn (m &Manager) has_broken(conn &Physical) bool {
	return !conn.live || (m.options.source.driver == .postgres && m.options.read_only == .transaction && conn.in_transaction)
}

pub struct PostgresOptions {
	connection ConnectOptions
}

fn (o &PostgresOptions) connect(s &Services) !u64 {
	d := s.deps()
	cancel := new_deadline_token(o.connection.timeout_secs)
	handle := d.connect(&d.context, &o.connection, &cancel)!
	o.verify_read_only(s, handle, &cancel) or {
		d.disconnect(&d.context, handle)
		return err
	}
	return handle
}

fn (o &PostgresOptions) verify_read_only(s &Services, handle u64, cancel &CancellationToken) ! {
	if o.connection.read_only == .session && !pg_setting_on(s, handle, 'SHOW default_transaction_read_only', o.connection.timeout_secs, cancel)! {
		return failure(.invalid_input, 'PostgreSQL did not enable the requested default_transaction_read_only setting. Check the Advanced properties and startup script. ${pg_read_only_hint}')
	}
}

fn (o &PostgresOptions) verify_startup_script(s &Services, handle u64, cancel &CancellationToken) ! {
	o.verify_read_only(s, handle, cancel)!
	if o.connection.read_only == .session && !pg_setting_on(s, handle, 'SHOW transaction_read_only', o.connection.timeout_secs, cancel)! {
		return failure(.invalid_input, 'The startup script left a writable transaction open on a read-only PostgreSQL source.')
	}
}

pub fn pg_setting_on(s &Services, handle u64, show string, timeout_secs u64, cancel &CancellationToken) !bool {
	cancel.check()!
	row := fetch(s, handle, &show, 0, 1, .text, cancel, timeout_secs)!
	if row.rows.len == 0 || row.rows[0].len == 0 || row.rows[0][0].is_null {
		return failure(.protocol, 'PostgreSQL setting query returned no text value')
	}
	return row.rows[0][0].text == 'on'
}

fn initialize_postgres(options &ConnectOptions, s &Services, handle u64, cancel &CancellationToken) !OptionalString {
	d := s.deps()
	guarded := options.read_only == .transaction
	if guarded {
		d.command(&d.context, handle, &text_begin_read_only, options.timeout_secs, cancel)!
	}
	for statement in options.init {
		if guarded { d.pg_check_single(&d.context, handle, &statement)! }
		d.command(&d.context, handle, &statement, options.timeout_secs, cancel)!
	}
	if !guarded && options.init.len > 0 {
		po := PostgresOptions{ connection: options.clone() }
		po.verify_startup_script(s, handle, cancel)!
	}
	fetched := fetch(s, handle, &text_show_search_path, 0, 1, .text, cancel, options.timeout_secs)!
	if fetched.rows.len == 0 || fetched.rows[0].len == 0 {
		return failure(.protocol, 'PostgreSQL search_path query returned no row')
	}
	path := fetched.rows[0][0]
	if guarded { d.command(&d.context, handle, &text_commit, options.timeout_secs, cancel)! }
	if path.is_null { return OptionalString{} }
	return OptionalString{
		value: if guarded {
			path.text.clone()
		} else {
			'SET search_path TO ${path.text}'
		}
	}
}

fn initialize_mysql(s &Services, handle u64, init &[]string, timeout_secs u64, cancel &CancellationToken) !OptionalString {
	d := s.deps()
	for statement in init { d.command(&d.context, handle, statement, timeout_secs, cancel)! }
	fetched := fetch(s, handle, &text_select_database, 0, 1, .text, cancel, timeout_secs)!
	if fetched.rows.len == 0 || fetched.rows[0].len == 0 {
		return failure(.protocol, 'MySQL database query returned no row')
	}
	if fetched.rows[0][0].is_null { return OptionalString{} }
	return OptionalString{ value: dbsql.use_schema(.mysql, fetched.rows[0][0].text.clone()) }
}

pub struct MssqlConnectionManager {
	options ConnectOptions
}

pub type MssqlClient = u64
pub type MssqlConnection = Physical

fn (m &MssqlConnectionManager) connect(s &Services) !Physical {
	cancel := new_deadline_token(m.options.timeout_secs)
	return m.connect_with_cancel(s, &cancel)
}

fn (m &MssqlConnectionManager) connect_with_cancel(s &Services, cancel &CancellationToken) !Physical {
	d := s.deps()
	cancel.check()!
	handle := d.connect(&d.context, &m.options, cancel) or {
		if err is NativeError {
			if err.kind == .routing {
				mut redirected := m.options.clone()
				redirected.host = err.redirect_host.clone()
				redirected.port = err.redirect_port
				redirected.sqlserver.host = err.redirect_host.clone()
				redirected.sqlserver.port = err.redirect_port
				d.connect(&d.context, &redirected, cancel)!
			} else {
				return err
			}
		} else {
			return err
		}
	}
	fetched := mssql_fetch(s, handle, &text_select_db_name, 0, 1, cancel, m.options.timeout_secs) or {
		d.disconnect(&d.context, handle)
		return err
	}
	mut default_value := ?string(none)
	if fetched.rows.len > 0 && fetched.rows[0].len > 0 && !fetched.rows[0][0].is_null {
		default_value = 'USE ' + dbsql.quote_ident(.sql_server, fetched.rows[0][0].text.clone())
	}
	return Physical{ handle: handle, context: new_context(default_value), options: m.options.clone() }
}

fn (m &MssqlConnectionManager) is_valid(s &Services, conn &Physical) ! {
	cancel := new_deadline_token(m.options.timeout_secs)
	m.is_valid_with_cancel(s, conn, &cancel)!
}

fn (m &MssqlConnectionManager) is_valid_with_cancel(s &Services, conn &Physical, cancel &CancellationToken) ! {
	cancel.check()!
	mssql_command(s, conn.handle, &text_select_1, m.options.timeout_secs, cancel)!
}

fn (m &MssqlConnectionManager) has_broken(conn &Physical) bool { return !conn.live }

struct PoolState {
mut:
	idle  []Physical
	total int
}

struct PoolCell implements Drop {
	services        Services
	options         ConnectOptions
	state           chan PoolState
	closed          arc.Atomic[bool]
	external_handle u64
	external        bool
}

pub struct Pool implements IClone, Drop {
	cell arc.Arc[PoolCell]
}

pub type ServerPool = Pool

pub fn (p &Pool) clone() Pool { return Pool{ cell: p.cell.clone() } }

pub fn (mut p Pool) drop() { p.cell.drop() }

fn (mut c PoolCell) drop() {
	mut state := <-c.state
	d := c.services.deps()
	for connection in state.idle {
		if connection.live { d.disconnect(&d.context, connection.handle) }
	}
	state.idle = []Physical{}
	c.state.close()
	if c.external { d.disconnect(&d.context, c.external_handle) }
	c.closed.drop()
	c.services.drop()
}

pub fn connect(source &DataSource, password ?string, root ?string) !Pool {
	mut s := services(Dependencies{})
	defer { s.drop() }
	return connect_with_services(source, password, root, &s)
}

pub fn connect_with_services(source &DataSource, password ?string, root ?string, s &Services) !Pool {
	setup := setup_with_services(source, s)!
	mut options := connection_options(source, password, root, &setup, s)!
	if source.driver == .jdbc {
		return failure(.invalid_input, 'An installed JDBC driver profile is required')
	}
	d := s.deps()
	external := source.driver in [.clickhouse, .snowflake, .oracle]
	mut external_handle := u64(0)
	mut idle := []Physical{}
	if external {
		cancel := new_cancellation_token()
		external_handle = d.connect(&d.context, &options, &cancel) or { return db_err(err) }
	} else if source.driver == .postgres {
		mut try_plain := source.ssl == .prefer
		mut fallback := source.read_only
		for {
			cancel := new_deadline_token(options.timeout_secs)
			handle := d.connect(&d.context, &options, &cancel) or {
				mut error_interface := err
				if try_plain && tls_failed(&error_interface) {
					try_plain = false
					options.ssl = .disable
					continue
				}
				if fallback && err is NativeError {
					if _ := postgres_read_only_hint(true, optional_text(err.database_code), &err.message) {
						fallback = false
						try_plain = false
						options.params = if options.params.len > 1 {
							options.params[1..].clone()
						} else {
							[]Parameter{}
						}
						options.statement_cache = u64(0)
						options.read_only = .transaction
						startup := d.pg_startup(&d.context, &options.init)!
						options.init = startup.statements.clone()
						options.local_settings = startup.settings.clone()
						continue
					}
				}
				return postgres_connect_error(err, source.read_only)
			}
			po := PostgresOptions{ connection: options.clone() }
			po.verify_read_only(s, handle, &cancel) or {
				d.disconnect(&d.context, handle)
				return postgres_connect_error(err, source.read_only)
			}
			manager := Manager{ options: options.clone() }
			first := manager.initialize_with_cancel(s, handle, &cancel) or { return postgres_connect_error(err, source.read_only) }
			idle << first
			break
		}
	} else if source.driver == .mysql {
		mut tried_plain := false
		mut tried_eof := false
		for {
			manager := Manager{ options: options.clone() }
			first := manager.connect(s) or {
				mut error_interface := err
				if !tried_plain && source.ssl == .prefer && tls_failed(&error_interface) {
					tried_plain = true
					options.ssl = .disable
					continue
				}
				if !tried_eof && legacy_eof(&error_interface) {
					tried_eof = true
					tried_plain = true
					options.deprecate_eof = false
					continue
				}
				return db_err(err)
			}
			idle << first
			break
		}
	} else if source.driver == .sql_server {
		manager := MssqlConnectionManager{ options: options.clone() }
		first := manager.connect(s) or { return mssql_err(err) }
		manager.is_valid(s, &first) or {
			d.disconnect(&d.context, first.handle)
			return mssql_err(err)
		}
		idle << first
	} else {
		manager := Manager{ options: options.clone() }
		idle << manager.connect(s) or { return db_err(err) }
	}
	state := chan PoolState{cap: 1}
	state <- PoolState{ idle: idle, total: if external { 0 } else { 1 } }
	return Pool{ cell: arc.new(PoolCell{ services: s.clone(), options: options, state: state, closed: arc.new_atomic(false), external_handle: external_handle, external: external }) }
}

pub fn (p &Pool) driver() DbDriver { return p.cell.get().options.source.driver }

pub fn (p &Pool) transaction_read_only() bool {
	return p.driver() == .postgres && p.cell.get().options.read_only == .transaction
}

pub fn (p &Pool) keeps_cursors() bool { return p.driver() in [.sqlite, .postgres, .mysql] }

pub fn (p &Pool) ping_sql() string {
	return if p.driver() == .oracle { 'SELECT 1 FROM DUAL' } else { text_select_1 }
}

pub fn (p &Pool) ping() ! {
	c := p.cell.get()
	d := c.services.deps()
	if p.driver() in [.jdbc, .clickhouse] {
		cancel := new_cancellation_token()
		d.ping(&d.context, c.external_handle, &cancel)!
		return
	}
	statement := p.ping_sql()
	p.rows(&statement, 1)!
}

pub fn (p &Pool) is_closed() bool {
	c := p.cell.get()
	if p.driver() == .sql_server { return false }
	if p.driver() in [.oracle, .clickhouse, .jdbc, .snowflake] {
		d := c.services.deps()
		return d.engine_closed(&d.context, p.driver(), c.external_handle)
	}
	return c.closed.load()
}

pub fn (p &Pool) close() {
	if p.driver() in [.sql_server, .oracle] { return }
	c := p.cell.get()
	if p.driver() in [.clickhouse, .jdbc, .snowflake] {
		d := c.services.deps()
		d.engine_close(&d.context, p.driver(), c.external_handle)
	}
	c.closed.store(true)
	if p.driver() == .sqlite {
		mut state := <-c.state
		// Extract identities before resetting the owning array. No array alias
		// survives returning the pool-state gate to other owners.
		mut retired := []u64{cap: state.idle.len}
		for state.idle.len > 0 {
			connection := state.idle.pop()
			if connection.live { retired << connection.handle }
			state.total--
		}
		state.idle = []Physical{}
		c.state <- state
		d := c.services.deps()
		for handle in retired { d.disconnect(&d.context, handle) }
	}
}

fn (p &Pool) get() !Physical {
	cancel := new_cancellation_token()
	return p.get_with_cancel(&cancel)
}

fn (p &Pool) get_with_cancel(cancel &CancellationToken) !Physical {
	c := p.cell.get()
	started := time.sys_mono_now()
	timeout := i64(c.options.timeout_secs) * 1000000000
	budget := cancel.with_deadline(started + timeout)
	for {
		cancel.check()!
		if budget.is_expired() { return failure(.io, 'timed out connecting to the database') }
		if c.closed.load() { return failure(.io, 'database connection is closed') }
		mut state := <-c.state
		if state.idle.len > 0 {
			connection := state.idle.pop()
			c.state <- state
			manager := Manager{ options: c.options.clone() }
			if manager.has_broken(&connection) {
				p.release(connection, true)
				continue
			}
			if p.driver() == .sql_server {
				ms := MssqlConnectionManager{ options: c.options.clone() }
				ms.is_valid_with_cancel(&c.services, &connection, &budget) or {
					p.release(connection, true)
					continue
				}
			} else {
				manager.is_valid_with_cancel(&c.services, &connection, &budget) or {
					p.release(connection, true)
					continue
				}
			}
			cancel.check() or {
				p.release(connection, true)
				return err
			}
			return connection
		}
		if state.total < max_connections {
			state.total++
			c.state <- state
			connection := p.fresh_with_cancel(&budget) or {
				mut failed := <-c.state
				failed.total--
				c.state <- failed
				return db_err(err)
			}
			cancel.check() or {
				p.release(connection, true)
				return err
			}
			return connection
		}
		c.state <- state
		if time.sys_mono_now() - started >= timeout {
			return failure(.io, 'timed out connecting to the database')
		}
		time.sleep(time.millisecond)
	}
}

fn (p &Pool) fresh() !Physical {
	cancel := new_deadline_token(p.cell.get().options.timeout_secs)
	return p.fresh_with_cancel(&cancel)
}

fn (p &Pool) fresh_with_cancel(cancel &CancellationToken) !Physical {
	c := p.cell.get()
	if p.driver() == .sql_server {
		m := MssqlConnectionManager{ options: c.options.clone() }
		return m.connect_with_cancel(&c.services, cancel)
	}
	m := Manager{ options: c.options.clone() }
	return m.connect_with_cancel(&c.services, cancel)
}

fn (p &Pool) release(connection Physical, discard bool) {
	c := p.cell.get()
	broken := discard || !connection.live || c.closed.load() || (p.transaction_read_only() && connection.in_transaction)
	mut state := <-c.state
	if broken {
		state.total--
		c.state <- state
		if connection.live {
			d := c.services.deps()
			d.disconnect(&d.context, connection.handle)
		}
	} else {
		state.idle << connection
		c.state <- state
	}
}

const text_begin_read_only = 'BEGIN READ ONLY'

const text_show_search_path = 'SHOW search_path'

const text_commit = 'COMMIT'

const text_select_database = 'SELECT DATABASE()'

const text_select_db_name = 'SELECT DB_NAME()'

const text_select_1 = 'SELECT 1'

// Sibling JDBC/Oracle/HTTP engines can transfer a pool already opened by their
// own module, mirroring the public Rust Pool enum variants. This does not open
// or authenticate anything and never fabricates a successful connection.
pub fn from_engine(source DataSource, handle u64, s &Services) !Pool {
	if source.driver !in [.jdbc, .oracle, .clickhouse, .snowflake] {
		return failure(.invalid_input, 'from_engine requires a sibling database engine')
	}
	state := chan PoolState{cap: 1}
	state <- PoolState{}
	return Pool{ cell: arc.new(PoolCell{ services: s.clone(), options: ConnectOptions{ source: source }, state: state, closed: arc.new_atomic(false), external_handle: handle, external: true }) }
}
