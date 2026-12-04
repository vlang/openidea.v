module dbclickhouse

import dbconn
import dbsql
import sync.arc

pub fn connect(source &dbconn.DataSource, password ?string, setup dbconn.Setup) !ClickhousePool {
	mut svc := services(Dependencies{})
	defer { svc.drop() }
	return connect_with_services(source, password, setup, &svc) or { return err }
}

pub fn connect_with_services(source &dbconn.DataSource, password ?string, setup dbconn.Setup, services &Services) !ClickhousePool {
	if source.options.transaction == .manual { return transaction_error() }
	mut use_http_session := true
	mut seen_session := false
	mut read_timeout := default_read_timeout
	mut seen_timeout := false
	mut settings := []dbconn.Parameter{}
	for pair in setup.params {
		low := ascii_lower(&pair.name)
		if low == 'use_http_session' {
			if seen_session {
				return invalid('ClickHouse use_http_session must be specified only once')
			}
			seen_session = true
			value := ascii_lower(&pair.value)
			if value !in ['true', 'false'] {
				return invalid('ClickHouse use_http_session must be true or false')
			}
			use_http_session = value == 'true'
		} else if low == 'http_read_timeout' {
			if seen_timeout {
				return invalid('ClickHouse http_read_timeout must be specified only once')
			}
			seen_timeout = true
			read_timeout = positive_seconds(&pair.value) or { return err }
		} else if reserved_setting(&pair.name) {
			return invalid('ClickHouse HTTP manages the ${pair.name} setting')
		} else {
			settings << pair.clone()
		}
	}
	if !use_http_session && (setup.statements.len > 0 || rust_trim(&source.options.startup_script).len > 0) {
		return invalid('ClickHouse use_http_session=false does not support startup scripts; configure database and settings on the data source for each request')
	}
	secure := source.ssl in [.require, .verify_ca, .verify_full]
	if !secure && (rust_trim(&source.ssl_ca_file).len > 0 || rust_trim(&source.ssl_cert_file).len > 0 || rust_trim(&source.ssl_key_file).len > 0) {
		return invalid('ClickHouse TLS certificate files require an SSL mode of Require, Verify CA, or Verify Full')
	}
	host := rust_trim(&source.host)
	if host.len == 0 || host.contains_any('/@?#') {
		return invalid('ClickHouse host must contain only a hostname or IP address')
	}
	bracketed := if host.contains(':') && !host.starts_with('[') {
		'[${host}]'
	} else {
		host.clone()
	}
	scheme := if secure { 'https' } else { 'http' }
	port := source.port or { if secure { u16(8443) } else { u16(8123) } }
	url := '${scheme}://${bracketed}:${port}/'
	d := services.deps()
	endpoint := d.parse_endpoint(&d.context, &url) or {
		if error_kind(&err) == .unavailable { return err }
		return invalid('invalid ClickHouse HTTP host or port')
	}
	timeout := setup.connect_timeout or { u64(30) }
	ca := rust_trim(&source.ssl_ca_file)
	mut ca_pem := []u8{}
	if ca.len > 0 {
		ca_pem = read_pem(&ca, 'CA certificate', services) or { return err }
		certificates := d.validate_ca(&d.context, &ca_pem) or { return invalid('invalid ClickHouse CA certificate PEM') }
		if certificates == 0 {
			return invalid('ClickHouse CA certificate PEM contains no certificates')
		}
	}
	if source.ssl == .verify_ca && ca.len == 0 {
		return invalid('ClickHouse Verify CA requires a CA certificate file')
	}
	cert := rust_trim(&source.ssl_cert_file)
	key := rust_trim(&source.ssl_key_file)
	if (cert.len == 0) != (key.len == 0) {
		return invalid('ClickHouse client TLS requires both certificate and key files')
	}
	mut identity_pem := []u8{}
	if cert.len > 0 {
		identity_pem = read_pem(&cert, 'client certificate', services) or { return err }
		identity_pem << u8(`\n`)
		identity_pem << read_pem(&key, 'client key', services) or { return err }
		d.validate_identity(&d.context, &identity_pem) or { return invalid('invalid ClickHouse client certificate or key PEM') }
	}
	config := ClientConfig{
		connect_timeout_secs:     timeout
		read_timeout_secs:        read_timeout
		user_agent:               'OpenIDEA/0.1.55'.to_owned()
		ca_pem:                   ca_pem
		identity_pem:             identity_pem
		custom_ca_only:           ca.len > 0
		accept_invalid_hostnames: source.ssl == .verify_ca
	}
	handle := d.client_open(&d.context, &config) or { return http_error(err) }
	client := Client{ owner: arc.new(NativeClient{ services: services.clone(), handle: handle }) }
	clients := chan []Client{cap: 1}
	clients <- [client]
	consoles := chan ConsoleSlots{cap: 1}
	consoles <- ConsoleSlots{}
	schema := rust_trim(&source.options.default_schema)
	database := if schema.len == 0 { rust_trim(&source.database) } else { schema.clone() }
	mut pool := ClickhousePool{
		state: arc.new(State{
			client:             clients
			endpoint:           endpoint
			user:               if source.user.len == 0 {
				'default'.to_owned()
			} else {
				source.user.clone()
			}
			password:           password or { ''.to_owned() }
			database:           database
			settings:           settings
			read_only:          source.read_only
			connect_timeout:    timeout
			read_timeout:       read_timeout
			startup_statements: setup.statements.clone()
			use_http_session:   use_http_session
			session:            new_session_slot()
			console_sessions:   consoles
			closed:             dbconn.new_cancellation_token()
			services:           services.clone()
		})
	}
	cancel := dbconn.new_cancellation_token()
	mut lease := pool.session(&pool.state.get().session, &cancel) or {
		pool.close()
		pool.drop()
		return err
	}
	lease.drop()
	return pool
}

struct SessionLease implements Drop {
	slot SessionSlot
mut:
	value SessionValue
	live  bool = true
}

fn (mut lease SessionLease) drop() {
	if !lease.live { return }
	lease.slot.owner.get().value <- lease.value.clone()
	drop_owned(lease.value)
	lease.live = false
	lease.slot.drop()
}

fn (p &ClickhousePool) session(slot &SessionSlot, cancel &dbconn.CancellationToken) !SessionLease {
	s := p.state.get()
	d := s.services.deps()
	mut lease := SessionLease{ slot: slot.clone(), live: false }
	for {
		if cancel.is_cancelled() { return dbconn.failure(.cancelled, 'cancelled') }
		if s.closed.is_cancelled() { return dbconn.failure(.io, 'ClickHouse connection is closed') }
		select {
			value := <-slot.owner.get().value {
				lease.value = value
				lease.live = true
			}
			else {
				d.pause(&d.context)
			}
		}
		if lease.live { break }
	}
	if !lease.value.present {
		mut fresh := Session{ id: if s.use_http_session {
			d.query_id(&d.context)
		} else {
			''.to_owned()
		} }
		deadline := deadline_after(d.now(&d.context), s.connect_timeout)
		p.initialize(mut fresh, cancel, deadline) or {
			lease.drop()
			if d.now(&d.context) >= deadline {
				return dbconn.failure(.timed_out, 'timed out connecting to ClickHouse HTTP')
			}
			return err
		}
		lease.value = SessionValue{ present: true, value: fresh }
	}
	return lease
}

fn (p &ClickhousePool) initialize(mut session Session, cancel &dbconn.CancellationToken, deadline i64) ! {
	s := p.state.get()
	d := s.services.deps()
	p.execute_request_control(&select_one, 0, 1, cancel, mut session, deadline) or {
		original := err
		setting := rejected_driver_setting(&original) or { return original }
		if session.id.len == 0 {
			if setting == 'readonly' { return original }
			if !s.read_only {
				return dbconn.failure(error_kind(&original), original.msg() + '; enable Read-only for independent queries on a strict read-only server')
			}
			session.strict_read_only = true
			p.execute_request_control(&select_one, 0, 1, cancel, mut session, deadline) or { return err }
		} else {
			session.id = d.query_id(&d.context)
			session.strict_read_only = true
			result := p.execute_request_control(&select_readonly, 0, 1, cancel, mut session, deadline) or { return err }
			if result.rows.len == 0 || result.rows[0].len == 0 || result.rows[0][0].is_null || result.rows[0][0].text != '1' {
				return original
			}
		}
	}
	if session.id.len > 0 && s.database.len > 0 {
		name := dbsql.quote_ident(.clickhouse, s.database.clone())
		statement := 'USE ${name}'
		p.execute_request_control(&statement, 0, 0, cancel, mut session, deadline) or { return err }
	}
	for statement_text in s.startup_statements {
		if transaction_statement(&statement_text) { return transaction_error() }
		p.execute_request_control(&statement_text, 0, 0, cancel, mut session, deadline) or { return err }
	}
}

pub fn (p &ClickhousePool) ping() ! {
	s := p.state.get()
	cancel := dbconn.new_cancellation_token()
	if !s.use_http_session {
		p.execute(&select_one, 1, &cancel) or { return err }
		return
	}
	mut slots := [s.session.clone()]
	consoles := <-s.console_sessions
	for item in consoles.entries { slots << item.slot.clone() }
	s.console_sessions <- consoles
	mut failed := false
	mut message := ''.to_owned()
	mut kind := dbconn.ErrorKind.io
	for slot in slots {
		mut lease := SessionLease{ slot: slot.clone(), live: false }
		select {
			value := <-slot.owner.get().value {
				lease.value = value
				lease.live = true
			}
			else {
			}
		}
		if !lease.live { continue }
		if lease.value.present {
			p.execute_request(&select_one, 0, 1, &cancel, mut lease.value.value) or {
				if !failed {
					failed = true
					message = err.msg()
					kind = error_kind(&err)
				}
				dbconn.QueryResult{}
			}
		}
		lease.drop()
	}
	if failed { return dbconn.failure(kind, message) }
}

fn (p &ClickhousePool) console_slot(console &ConsoleId) SessionSlot {
	s := p.state.get()
	mut state := <-s.console_sessions
	defer { s.console_sessions <- state }
	for entry in state.entries {
		if entry.key.window == console.window && entry.key.path == console.path {
			return entry.slot.clone()
		}
	}
	slot := new_session_slot()
	state.entries << ConsoleSession{ key: console.clone(), slot: slot.clone() }
	return slot
}

pub fn (p &ClickhousePool) release_console(console &ConsoleId) {
	s := p.state.get()
	mut state := <-s.console_sessions
	mut keep := []ConsoleSession{}
	for entry in state.entries {
		if entry.key.window != console.window || entry.key.path != console.path {
			keep << entry.clone()
		}
	}
	state.entries = keep
	s.console_sessions <- state
}

pub fn (p &ClickhousePool) close() {
	s := p.state.get()
	s.closed.cancel()
	consoles := <-s.console_sessions
	drop_owned(consoles)
	s.console_sessions <- ConsoleSlots{}
	clients := <-s.client
	drop_owned(clients)
	s.client <- []Client{}
}

pub fn (p &ClickhousePool) is_closed() bool { return p.state.get().closed.is_cancelled() }

fn (p &ClickhousePool) client() !Client {
	s := p.state.get()
	clients := <-s.client
	defer { s.client <- clients }
	if clients.len == 0 { return dbconn.failure(.io, 'ClickHouse connection is closed') }
	return clients[0].clone()
}

pub fn (p &ClickhousePool) execute(statement_text &string, max_rows u64, cancel &dbconn.CancellationToken) !dbconn.QueryResult {
	return p.execute_from(statement_text, 0, max_rows, cancel) or { return err }
}

pub fn (p &ClickhousePool) execute_from(statement_text &string, skip u64, max_rows u64, cancel &dbconn.CancellationToken) !dbconn.QueryResult {
	return p.execute_in_console(statement_text, skip, max_rows, cancel, none) or { return err }
}

pub fn (p &ClickhousePool) execute_in_console(statement_text &string, skip u64, max_rows u64, cancel &dbconn.CancellationToken, console ?ConsoleId) !dbconn.QueryResult {
	if transaction_statement(statement_text) { return transaction_error() }
	s := p.state.get()
	mut slot := s.session.clone()
	if s.use_http_session {
		if id := console { slot = p.console_slot(&id) }
	}
	mut lease := p.session(&slot, cancel) or { return err }
	defer { lease.drop() }
	if s.use_http_session {
		return p.execute_request(statement_text, skip, max_rows, cancel, mut lease.value.value) or { return err }
	}
	mut snapshot := lease.value.value.clone()
	lease.drop()
	return p.execute_request(statement_text, skip, max_rows, cancel, mut snapshot) or { return err }
}
