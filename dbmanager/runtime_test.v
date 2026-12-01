module dbmanager

import os
import sync.arc
import time
import crypto.sha256
import x.json2
import dbsql

struct FixtureState {
mut:
	sources             map[string][]DataSource
	secrets             map[string]string
	folders             []DbSourceFolder
	calls               []string
	queries             []QueryRequest
	histories           map[string][]HistoryEntry
	responses           map[string][][]Cell
	errors              map[string]string
	approvals           map[string]string
	protected           bool
	keeps_cursors       bool
	fail_load           bool
	fail_secret         bool
	cancel_context      bool
	cancel_query        bool
	query_error         ?ErrorKind
	resume_available    bool
	console_manual      bool
	next_session        u64 = 100
	closed              bool
	ping_count          int
	block_connections   bool
	connection_started  chan bool = chan bool{cap: 1}
	connection_continue chan bool = chan bool{cap: 1}
}

struct FixtureCell implements Drop {
mut:
	state chan FixtureState
}

fn (mut c FixtureCell) drop() {
	_ := <-c.state
	c.state.close()
}

struct Fixture implements IClone, Drop {
	cell arc.Arc[FixtureCell]
}

fn fixture() Fixture {
	state := chan FixtureState{cap: 1}
	state <- FixtureState{}
	return Fixture{ cell: arc.new(FixtureCell{ state: state }) }
}

fn (f &Fixture) clone() Fixture { return Fixture{ cell: f.cell.clone() } }

fn (mut f Fixture) drop() { f.cell.drop() }

struct FixtureContext implements Drop {
mut:
	fixture Fixture
}

fn (c &FixtureContext) description() string {
	return 'deterministic imported database primitive fixture'
}

fn (mut c FixtureContext) drop() { c.fixture.drop() }

fn fixture_cell(ctx &BackendContext) &FixtureCell {
	if ctx is FixtureContext { return ctx.fixture.cell.get() }
	panic('wrong fixture context')
}

fn (f &Fixture) calls() []string {
	mut s := <-f.cell.get().state
	defer { f.cell.get().state <- s }
	return s.calls.clone()
}

fn (f &Fixture) requests() []QueryRequest {
	mut s := <-f.cell.get().state
	defer { f.cell.get().state <- s }
	return s.queries.clone()
}

fn (f &Fixture) clear() {
	mut s := <-f.cell.get().state
	s.calls = []
	s.queries = []
	f.cell.get().state <- s
}

fn fixture_record(ctx &BackendContext, name string) {
	c := fixture_cell(ctx)
	mut s := <-c.state
	s.calls << name
	c.state <- s
}

fn fixture_scope(scope &StoreScope) string { return scope.root.clone() }

fn fixture_load(ctx &BackendContext, scope &StoreScope) ![]DataSource {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	if s.fail_load { return failure(.invalid_input, 'malformed sources') }
	key := fixture_scope(scope)
	if key !in s.sources { return []DataSource{} }
	mut found := s.sources[key].clone()
	for i in 0 .. found.len { found[i].global = scope.global }
	return found.clone()
}

fn fixture_save(ctx &BackendContext, scope &StoreScope, sources &[]DataSource) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	key := fixture_scope(scope)
	s.calls << 'save:${key}'
	s.sources[key] = sources.clone()
}

fn fixture_folders(ctx &BackendContext, _ &string) ![]DbSourceFolder {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	return s.folders.clone()
}

fn fixture_save_folders(ctx &BackendContext, _ &string, folders &[]DbSourceFolder) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	s.folders = folders.clone()
	c.state <- s
}

fn fixture_resolve(_ &BackendContext, source &DataSource) !DataSource {
	mut out := source.clone()
	if source.driver == .snowflake && source.url_only {
		out.snowflake = DbSnowflake{
			auth: if source.url.to_lower_ascii().contains('authenticator=snowflake_jwt') {
				.key_pair
			} else {
				.password
			}
		}
	}
	return out.clone()
}

fn fixture_validate(_ &BackendContext, source &DataSource) ! {
	if source.duck_lake != none && source.driver != .jdbc {
		return failure(.invalid_input, 'DuckLake requires JDBC')
	}
}

fn fixture_visibility(_ &BackendContext, value &DbIntrospection, _ &[]string, change &DbVisibilityChange) !DbIntrospection {
	mut out := value.clone()
	if selection := change.selection {
		if change.kind == .schemas {
			out.all_schemas = selection.all
			out.schemas = selection.names.clone()
		}
		if change.kind == .databases {
			out.all_databases = selection.all
			out.databases = selection.names.clone()
		}
	}
	return out.clone()
}

fn fixture_secret_get(ctx &BackendContext, scope &StoreScope, key &string) ?string {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	// SecretStore is outside lib.rs. Its fixture imports every legacy scope once,
	// then removes the plaintext file, matching the imported store contract.
	if os.is_file(scope.path) {
		text := os.read_file(scope.path) or { '' }
		if value := json2.decode[json2.Any](text) {
			projects := value.as_map()
			for root, values in projects {
				entries := values.as_map()
				for id, password in entries { s.secrets['${root}|${id}'] = password.str() }
			}
			os.rm(scope.path) or {}
		}
	}
	full := '${scope.root}|${*key}'
	if full in s.secrets { return s.secrets[full].clone() }
	return none
}

fn fixture_secret_set(ctx &BackendContext, scope &StoreScope, key &string, value &string) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	if s.fail_secret { return failure(.io, 'keychain locked') }
	s.secrets['${scope.root}|${*key}'] = value.clone()
}

fn fixture_secret_delete(ctx &BackendContext, scope &StoreScope, key &string) {
	c := fixture_cell(ctx)
	mut s := <-c.state
	s.secrets.delete('${scope.root}|${*key}')
	c.state <- s
}

fn fixture_history_add(ctx &BackendContext, scope &StoreScope, source &string, entry &HistoryEntry) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	key := '${scope.root}|${*source}'
	mut entries := s.histories[key].clone()
	entries.prepend(entry.clone())
	s.histories[key] = entries
	s.calls << 'history:${*source}:${entry.text}'
}

fn fixture_history_list(ctx &BackendContext, scope &StoreScope, source &string) ![]HistoryEntry {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	key := '${scope.root}|${*source}'
	return s.histories[key].clone()
}

fn fixture_history_remove(ctx &BackendContext, scope &StoreScope, source &string, texts &TextSelection) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	key := '${scope.root}|${*source}'
	mut entries := []HistoryEntry{}
	if !texts.all {
		before := s.histories[key].clone()
		for entry in before { if entry.text !in texts.texts { entries << entry.clone() } }
	}
	s.histories[key] = entries
}

fn fixture_connection(ctx &BackendContext, target &string, source &DataSource, _ ?string) !PoolSpec {
	c := fixture_cell(ctx)
	mut s := <-c.state
	s.calls << 'connect:${*target}'
	spec := PoolSpec{
		handle:                1
		driver:                source.driver
		target:                source.clone()
		transaction_read_only: s.protected
		keeps_cursors:         s.keeps_cursors
		version:               if source.vendor == 'duckdb' {
			'DuckDB fixture'
		} else {
			'fixture'
		}
	}
	block := s.block_connections
	started := s.connection_started
	resume := s.connection_continue
	c.state <- s
	if block {
		started <- true
		_ := <-resume
	}
	return spec.clone()
}

fn fixture_open(ctx &BackendContext, source &DataSource, password ?string, _ bool) !PoolSpec {
	return fixture_connection(ctx, &source.id, source, password)
}

fn fixture_disconnect(ctx &BackendContext, target &string, whole bool) {
	fixture_record(ctx, 'disconnect:${*target}:${whole}')
}

fn fixture_pool_release(ctx &BackendContext, _ u64) { fixture_record(ctx, 'pool_release') }

fn fixture_pool_close(ctx &BackendContext, _ u64) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	s.calls << 'pool_close'
	s.closed = true
	c.state <- s
}

fn fixture_pool_closed(ctx &BackendContext, _ u64) bool {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	return s.closed
}

fn fixture_ping(ctx &BackendContext, _ u64) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	s.ping_count++
	s.calls << 'ping'
	c.state <- s
}

fn fixture_rows(ctx &BackendContext, _ u64, statement &string, cap u64) ![][]Cell {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	s.calls << 'rows:${cap}:${*statement}'
	if *statement in s.errors { return failure(.io, s.errors[*statement].clone()) }
	if *statement in s.responses { return s.responses[*statement].clone() }
	return [][]Cell{}
}

fn fixture_metadata(ctx &BackendContext, _ u64, args &[]string) ![][]Cell {
	query := args.join('|')
	return fixture_rows(ctx, 1, &query, max_meta_rows)
}

fn fixture_query(ctx &BackendContext, _ u64, request &QueryRequest, cancel &CancellationToken) !QueryResult {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	s.calls << 'query:${request.kind}:${request.statement}'
	s.queries << request.clone()
	if s.cancel_query { cancel.cancel() }
	if kind := s.query_error { return failure(kind, 'query failed') }
	rows := if request.statement in s.responses {
		s.responses[request.statement].clone()
	} else {
		[][]Cell{}
	}
	return QueryResult{ rows: rows, affected: f64(1) }
}

fn fixture_resume(ctx &BackendContext, _ u64, _ &string, request &QueryRequest, _ &CancellationToken) !OptionalQuery {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	s.calls << 'resume:${request.skip}'
	return OptionalQuery{ available: s.resume_available, result: QueryResult{ affected: f64(2) } }
}

fn fixture_cursor(ctx &BackendContext, request &CursorRequest) {
	fixture_record(ctx, 'cursor:${request.kind}:${request.target}')
}

fn fixture_acquire(ctx &BackendContext, _ u64) !u64 {
	fixture_record(ctx, 'acquire')
	return 9
}

fn fixture_context_apply(ctx &BackendContext, _ u64, schema ?string) ! {
	fixture_record(ctx, 'context:${schema or { '' }}')
}

fn fixture_held_release(ctx &BackendContext, _ u64, discard bool) {
	fixture_record(ctx, 'held_release:${discard}')
}

fn fixture_session(ctx &BackendContext, request &SessionRequest) !SessionReply {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	s.calls << 'session:${request.kind}:${request.commit}'
	match request.kind {
		.create {
			s.next_session++
			return SessionReply{ session: s.next_session, present: true, created: true }
		}
		.enable_console {
			created := !s.console_manual
			s.console_manual = true
			return SessionReply{ session: 99, present: true, created: created }
		}
		.release_console {
			s.console_manual = false
			return SessionReply{}
		}
		.get_console { return SessionReply{ session: 99, present: s.console_manual } }
		else { return SessionReply{} }
	}
}

fn fixture_cursor_statement(_ &BackendContext, statement &string) bool {
	return statement.trim_space().to_upper_ascii().starts_with('SELECT')
}

fn fixture_validate_readonly(_ &BackendContext, statement &string) ! {
	if statement.to_upper_ascii().starts_with('COMMIT') {
		return failure(.invalid_input, 'transaction control is forbidden')
	}
}

fn fixture_transaction(ctx &BackendContext, _ u64, statements &[]EditStatement) !u64 {
	fixture_record(ctx, 'transaction:${statements.len}')
	return u64(statements.len)
}

fn fixture_endpoint(ctx &BackendContext, source &DataSource, _ ?string, purpose RouteUse) !Endpoint {
	fixture_record(ctx, 'endpoint:${purpose}')
	return Endpoint{ target: source.clone(), route: 1 }
}

fn fixture_endpoint_release(ctx &BackendContext, _ u64) { fixture_record(ctx, 'endpoint_release') }

fn fixture_connection_error(_ &BackendContext, e &DbError, _ &DataSource) DbError {
	return DbError{ kind: e.kind, message: e.message.clone() }
}

fn fixture_external_config(_ &BackendContext, source &DataSource, local bool) ! {
	if !local { return failure(.permission_denied, 'external tunnels require a local desktop') }
	if source.external_tunnel == none || source.driver != .postgres || source.url_only || source.plugin_owner != none || source.ssl == .verify_full {
		return failure(.invalid_input, 'incompatible external tunnel')
	}
	if ssh := source.ssh {
		if ssh.enabled { return failure(.invalid_input, 'incompatible SSH tunnel') }
	}
}

fn fixture_approval(ctx &BackendContext, scope &StoreScope, source &DataSource, approve bool) ! {
	tunnel := source.external_tunnel or { return failure(.invalid_input, 'no external tunnel') }
	bytes := os.read_bytes(tunnel.executable)!
	fingerprint := '${source.host}|${source.user}|${source.ssl}|${tunnel.arguments.join('|')}|${sha256.hexhash(bytes.bytestr())}'
	key := '${scope.root}|${source.id}'
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	if approve {
		s.approvals[key] = fingerprint.clone()
		return
	}
	if s.approvals[key] != fingerprint {
		return failure(.permission_denied, 'external tunnel needs approval')
	}
}

fn fixture_jdbc_approval(ctx &BackendContext, scope &StoreScope, source &DataSource, approve bool) ! {
	c := fixture_cell(ctx)
	mut s := <-c.state
	defer { c.state <- s }
	key := '${scope.root}|jdbc|${source.id}'
	if approve {
		s.approvals[key] = source.url.clone()
		return
	}
	if s.approvals[key] != source.url {
		return failure(.permission_denied, 'Review this project JDBC URL and properties')
	}
}

fn fixture_watch(_ &BackendContext, _ &StoreScope, _ &StoreScope, _ ChangeSink) !u64 { return 1 }

fn fixture_deps(f &Fixture) Dependencies {
	return Dependencies{
		context:               FixtureContext{ fixture: f.clone() }
		load_sources:          fixture_load
		save_sources:          fixture_save
		load_folders:          fixture_folders
		save_folders:          fixture_save_folders
		resolve_source:        fixture_resolve
		validate_source:       fixture_validate
		visibility:            fixture_visibility
		secret_get:            fixture_secret_get
		secret_set:            fixture_secret_set
		secret_delete:         fixture_secret_delete
		history_add:           fixture_history_add
		history_list:          fixture_history_list
		history_remove:        fixture_history_remove
		connection:            fixture_connection
		open_pool:             fixture_open
		disconnect:            fixture_disconnect
		pool_release:          fixture_pool_release
		pool_close:            fixture_pool_close
		pool_closed:           fixture_pool_closed
		pool_ping:             fixture_ping
		rows:                  fixture_rows
		metadata:              fixture_metadata
		query:                 fixture_query
		resume:                fixture_resume
		cursor:                fixture_cursor
		acquire:               fixture_acquire
		apply_context:         fixture_context_apply
		held_release:          fixture_held_release
		session:               fixture_session
		cursor_statement:      fixture_cursor_statement
		validate_pg_read_only: fixture_validate_readonly
		transaction:           fixture_transaction
		endpoint:              fixture_endpoint
		endpoint_release:      fixture_endpoint_release
		connection_error:      fixture_connection_error
		external_config:       fixture_external_config
		external_approval:     fixture_approval
		jdbc_approval:         fixture_jdbc_approval
		watch_start:           fixture_watch
	}
}

fn manager(f &Fixture, root string) DbManager {
	return with_dependencies(root.clone(), os.join_path(root.clone(), 'data/db-passwords.json'), os.join_path(root, 'data/db-history.json'), fixture_deps(f))
}

fn fixture_source(id string, driver DbDriver) DataSource {
	return DataSource{ id: id.clone(), name: id, driver: driver, save_password: true }
}

fn response(f &Fixture, statement string, rows [][]Cell) {
	mut s := <-f.cell.get().state
	s.responses[statement] = rows
	f.cell.get().state <- s
}

fn fixture_values(input []string) []Cell {
	mut out := []Cell{}
	for value in input { out << cell(value.clone()) }
	return out.clone()
}

fn test_target_catalog_flags_and_properties() {
	target := 'source:database:part'.to_owned()
	id, database := split_target(&target)
	assert id == 'source' && database == ?string('database:part')
	assert table_kind_from_catalog('materialized view') == .materialized_view
	assert key_kind_from_catalog('u') == ?DbKeyKind(.unique)
	yes := cell('YES')
	assert flag(&yes)
	lower := cell('yes')
	assert !flag(&lower)
	mut details := TableDetails{}
	row := fixture_values(['alice', 'fast', 'heap',
		'fillfactor=70\ntoast.autovacuum_enabled=false\nno-value', 'RANGE (created)', 'u'])
	read_table_properties(mut details, &row)
	assert details.owner == ?string('alice')
	assert details.persistence == ?DbPersistence(.unlogged)
	options := details.storage_options or { panic('missing storage options') }
	assert options.len == 2 && options[1].name == 'toast.autovacuum_enabled'
}

fn test_external_tunnel_approval_binds_the_command_destination_and_local_scope() {
	root := os.join_path(os.temp_dir(), 'dbmanager-approval-${time.now().unix_nano()}')
	os.mkdir_all(root) or { panic(err) }
	defer { os.rmdir_all(root) or {} }
	program := os.join_path(root.clone(), 'forward')
	os.write_file(program, 'fixture version 1') or { panic(err) }
	mut f := fixture()
	defer { f.drop() }
	mut base := manager(&f, os.join_path(root.clone(), 'one'))
	defer { base.drop() }
	mut app := base.with_global_sources(os.join_path(root.clone(), 'app'))
	defer { app.drop() }
	mut db := app.with_local_external_tunnels(true)
	defer { db.drop() }
	mut other_base := manager(&f, os.join_path(root.clone(), 'other'))
	defer { other_base.drop() }
	mut other_app := other_base.with_global_sources(os.join_path(root.clone(), 'app'))
	defer { other_app.drop() }
	mut other := other_app.with_local_external_tunnels(true)
	defer { other.drop() }
	mut input := DataSource{
		id:              'pg'
		name:            'Example'
		driver:          .postgres
		host:            'db.example'
		external_tunnel: DbExternalTunnel{
			executable: program.clone()
			arguments:  [
				'--listen={localPort}',
				'{host}:{port}',
			]
		}
	}
	mut rejected_1 := false
	db.check_external_approval(&input) or {
		rejected_1 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_1
	db.approve_external_tunnel(&input) or { panic(err) }
	db.save_sources([input.clone()]) or { panic(err) }
	db.check_external_approval(&input) or { panic(err) }
	mut rejected_2 := false
	other.check_external_approval(&input) or {
		rejected_2 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_2
	mut changed := input.clone()
	changed.host = 'other.example'
	mut rejected_3 := false
	db.check_external_approval(&changed) or {
		rejected_3 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_3
	changed = input.clone()
	changed.user = 'other'
	mut rejected_4 := false
	db.check_external_approval(&changed) or {
		rejected_4 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_4
	changed = input.clone()
	changed.ssl = .require
	mut rejected_5 := false
	db.check_external_approval(&changed) or {
		rejected_5 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_5
	input.global = true
	mut rejected_6 := false
	db.check_external_approval(&input) or {
		rejected_6 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_6
	db.approve_external_tunnel(&input) or { panic(err) }
	db.save_sources([input.clone()]) or { panic(err) }
	other.check_external_approval(&input) or { panic(err) }
	os.write_file(program, 'fixture version 2') or { panic(err) }
	mut rejected_7 := false
	db.check_external_approval(&input) or {
		rejected_7 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_7
}

fn test_external_tunnel_rejects_incompatible_modes_and_implicit_test() {
	mut f := fixture()
	defer { f.drop() }
	mut remote := manager(&f, 'remote'.to_owned())
	defer { remote.drop() }
	input := DataSource{ id: 'pg', name: 'pg', driver: .postgres, external_tunnel: DbExternalTunnel{ executable: 'forward', arguments: ['{localPort}'] } }
	mut rejected_8 := false
	remote.test_external_tunnel(&input, none) or {
		rejected_8 = true
		assert error_kind(err) == .permission_denied
	}
	assert rejected_8
	mut db := remote.with_local_external_tunnels(true)
	defer { db.drop() }
	mut rejected_9 := false
	db.test(&input, none, none) or {
		rejected_9 = true
		assert err.msg().contains('Review the external tunnel')
	}
	assert rejected_9
	mut changed := input.clone()
	changed.ssl = .verify_full
	mut rejected_10 := false
	db.approve_external_tunnel(&changed) or {
		rejected_10 = true
		assert error_kind(err) == .invalid_input
	}
	assert rejected_10
	changed = input.clone()
	changed.url_only = true
	mut rejected_11 := false
	db.approve_external_tunnel(&changed) or {
		rejected_11 = true
		assert error_kind(err) == .invalid_input
	}
	assert rejected_11
	changed = input.clone()
	changed.plugin_owner = 'sample'
	mut rejected_12 := false
	db.approve_external_tunnel(&changed) or {
		rejected_12 = true
		assert error_kind(err) == .invalid_input
	}
	assert rejected_12
	changed = input.clone()
	changed.driver = .jdbc
	mut rejected_13 := false
	db.approve_external_tunnel(&changed) or {
		rejected_13 = true
		assert error_kind(err) == .invalid_input
	}
	assert rejected_13
	changed = input.clone()
	changed.ssh = DbSsh{ enabled: true }
	mut rejected_14 := false
	db.approve_external_tunnel(&changed) or {
		rejected_14 = true
		assert error_kind(err) == .invalid_input
	}
	assert rejected_14
	assert !f.calls().any(it.starts_with('connect:'))
}

fn test_saved_passwords_stay_off_disk() {
	root := os.join_path(os.temp_dir(), 'dbmanager-secrets-${time.now().unix_nano()}')
	os.mkdir_all(root) or { panic(err) }
	defer { os.rmdir_all(root) or {} }
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, root.clone())
	defer { db.drop() }
	id := 's1'.to_owned()
	db.set_password(&id, 'hunter2-db', true) or { panic(err) }
	db.set_ssh_secret(&id, 'hunter2-tunnel', true) or { panic(err) }
	assert !os.exists(os.join_path(root.clone(), 'data/db-passwords.json'))
	mut reopened := manager(&f, root.clone())
	defer { reopened.drop() }
	assert reopened.secret(&DataSource{}, id.clone(), true) == ?string('hunter2-db')
	assert reopened.secret(&DataSource{}, ssh_key(&id), true) == ?string('hunter2-tunnel')
}

fn test_switching_from_snowflake_key_pair_keeps_the_jdbc_password_separate() {
	mut f := fixture()
	defer { f.drop() }
	mut base := manager(&f, 'keypair'.to_owned())
	defer { base.drop() }
	mut db := base.with_global_sources('global'.to_owned())
	defer { db.drop() }
	native := DataSource{ id: 'snowflake', name: 'Snowflake', driver: .snowflake, save_password: true, url_only: true, url: 'jdbc:snowflake://example.invalid/?authenticator=SNOWFLAKE_JWT' }
	db.save_sources([native.clone()]) or { panic(err) }
	db.set_password(&native.id, 'native-passphrase', true) or { panic(err) }
	mut jdbc := native.clone()
	jdbc.driver = .jdbc
	jdbc.url = 'jdbc:fixture:'
	assert db.password(&jdbc) == none
	assert db.password(&native) == ?string('native-passphrase')
	db.approve_jdbc_source(&jdbc) or { panic(err) }
	db.save_sources([jdbc.clone()]) or { panic(err) }
	saved := db.source(&jdbc.id) or { panic(err) }
	assert db.password(&saved) == none
	db.set_password(&jdbc.id, 'jdbc-password', true) or { panic(err) }
	mut again_base := manager(&f, 'keypair'.to_owned())
	defer { again_base.drop() }
	mut again := again_base.with_global_sources('global'.to_owned())
	defer { again.drop() }
	mut restored := again.source(&jdbc.id) or { panic(err) }
	assert again.password(&restored) == ?string('jdbc-password')
	restored.global = true
	again.save_sources([restored.clone()]) or { panic(err) }
	assert again.password(&restored) == ?string('jdbc-password')
	mut global_native := native.clone()
	global_native.global = true
	again.save_sources([global_native.clone()]) or { panic(err) }
	assert again.password(&global_native) == ?string('native-passphrase')
	again.save_sources([]) or { panic(err) }
	assert again.password(&global_native) == none
	assert again.password(&restored) == none
}

fn test_switching_from_snowflake_password_keeps_the_password() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'snowflake-password'.to_owned())
	defer { db.drop() }
	native := DataSource{ id: 'snowflake', name: 'Snowflake', driver: .snowflake, save_password: true, url_only: true, url: 'jdbc:snowflake://example.invalid/?authenticator=snowflake' }
	db.save_sources([native.clone()]) or { panic(err) }
	db.set_password(&native.id, 'existing-password', true) or { panic(err) }
	mut jdbc := native.clone()
	jdbc.driver = .jdbc
	jdbc.url = 'jdbc:fixture:'
	assert db.password(&jdbc) == ?string('existing-password')
	db.save_sources([jdbc.clone()]) or { panic(err) }
	mut reopened := manager(&f, 'snowflake-password'.to_owned())
	defer { reopened.drop() }
	saved := reopened.source(&jdbc.id) or { panic(err) }
	assert reopened.password(&saved) == ?string('existing-password')
}

fn test_moves_plaintext_passwords_of_older_versions_off_disk() {
	root := os.join_path(os.temp_dir(), 'dbmanager-legacy-${time.now().unix_nano()}')
	os.mkdir_all(os.join_path(root.clone(), 'data')) or { panic(err) }
	defer { os.rmdir_all(root) or {} }
	path := os.join_path(root.clone(), 'data/db-passwords.json')
	document := json2.Any({
		root.clone(): json2.Any({
			's1': json2.Any('old-db-pw')
		})
		'/other':     json2.Any({
			's2': json2.Any('other-pw')
		})
	})
	os.write_file(path, document.str()) or { panic(err) }
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, root.clone())
	defer { db.drop() }
	assert db.secret(&DataSource{}, 's1'.to_owned(), true) == ?string('old-db-pw')
	assert !os.exists(path)
	scope := StoreScope{ path: path.clone(), root: '/other' }
	key := 's2'.to_owned()
	assert fixture_secret_get(&db.deps().context, &scope, &key) == ?string('other-pw')
}

fn test_global_data_sources_are_shared_by_projects_with_their_passwords() {
	mut f := fixture()
	defer { f.drop() }
	mut one := manager(&f, 'one'.to_owned())
	defer { one.drop() }
	mut two := manager(&f, 'two'.to_owned())
	defer { two.drop() }
	mut a := one.with_global_sources('global'.to_owned())
	defer { a.drop() }
	mut b := two.with_global_sources('global'.to_owned())
	defer { b.drop() }
	local := fixture_source('local'.to_owned(), .postgres)
	mut shared := fixture_source('shared'.to_owned(), .postgres)
	a.save_sources([local.clone(), shared.clone()]) or { panic(err) }
	a.set_password(&shared.id, 'pw', true) or { panic(err) }
	shared.global = true
	a.save_sources([local.clone(), shared.clone()]) or { panic(err) }
	a_sources := a.sources() or { panic(err) }
	b_sources := b.sources() or { panic(err) }
	assert a_sources.len == 2 && b_sources.len == 1
	assert b_sources[0].id == 'shared' && b_sources[0].global
	remote := b.source(&shared.id) or { panic(err) }
	assert b.password(&remote) == ?string('pw')
	shared.global = false
	a.save_sources([local.clone(), shared.clone()]) or { panic(err) }
	assert (b.sources() or { panic(err) }).len == 0
	assert a.password(&shared) == ?string('pw')
}

fn test_clickhouse_rejects_manual_transactions_and_table_edits_without_connecting() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'clickhouse'.to_owned())
	defer { db.drop() }
	input := fixture_source('clickhouse'.to_owned(), .clickhouse)
	db.save_sources([input.clone()]) or { panic(err) }
	mut failed := false
	db.set_manual_commit(&input.id, true) or {
		failed = true
		assert err.msg().contains('manual transactions are unsupported')
	}
	assert failed
	for commit in [false, true] {
		failed = false
		db.finish_transaction(&input.id, commit) or {
			failed = true
			assert err.msg().contains('manual transactions are unsupported')
		}
		assert failed
	}
	schema := 'default'.to_owned()
	table := 'events'.to_owned()
	failed = false
	db.apply_edits(&input.id, &schema, &table, &[]DbRowEdit{}) or {
		failed = true
		assert err.msg().contains('table editing is unsupported')
	}
	assert failed
	assert !db.is_connected(&input.id)
	db.set_manual_commit(&input.id, false) or { panic(err) }
	assert !f.calls().any(it.starts_with('connect:'))
}

fn test_visibility_reconcile_and_folder_cleanup_preserve_or_close_pools() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'visibility'.to_owned())
	defer { db.drop() }
	mut input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	mut pool := db.pool(&input.id) or { panic(err) }
	defer { pool.drop() }
	f.clear()
	input.introspection.all_schemas = false
	input.introspection.schemas = ['public']
	db.save_sources([input.clone()]) or { panic(err) }
	assert db.is_connected(&input.id)
	assert !f.calls().any(it.starts_with('disconnect:'))
	assert db.reconcile_sources()
	assert !db.reconcile_sources()
	mut st := <-f.cell.get().state
	st.folders = [DbSourceFolder{ id: 'folder', sources: ['pg', 'removed'] }]
	f.cell.get().state <- st
	input.host = 'changed'
	db.save_sources([input.clone()]) or { panic(err) }
	assert !db.is_connected(&input.id)
	assert f.calls().contains('disconnect:pg:true')
	mut updated := <-f.cell.get().state
	assert updated.folders[0].sources == ['pg']
	updated.fail_load = true
	f.cell.get().state <- updated
	assert db.reconcile_sources()
}

fn test_session_secret_survives_keychain_failure_and_ducklake_rejects_passwords() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'keychain'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	mut st := <-f.cell.get().state
	st.fail_secret = true
	f.cell.get().state <- st
	db.set_password(&input.id, 'session-only', true) or { panic(err) }
	assert db.password(&input) == ?string('session-only')
	mut lake := fixture_source('lake'.to_owned(), .jdbc)
	lake.duck_lake = DbDuckLake{ kind: .file, value: 'catalog.ducklake' }
	db.save_sources([lake.clone()]) or { panic(err) }
	mut failed := false
	db.set_password(&lake.id, 'forbidden', true) or {
		failed = true
		assert err.msg().contains('DuckLake')
	}
	assert failed
	db.set_password(&lake.id, none, true) or { panic(err) }
	assert db.password(&lake) == none
}

fn test_expected_manual_mode_is_checked_before_driver_dispatch() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'manual-mode'.to_owned())
	defer { db.drop() }
	input := fixture_source('jdbc'.to_owned(), .jdbc)
	db.save_sources([input.clone()]) or { panic(err) }
	console := ConsoleId{ window: 'w', path: 'query.sql', expected_manual: false }
	statement := 'SELECT 1'.to_owned()
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	mut failed := false
	db.execute_in_console(&input.id, &statement, 0, 10, &cancel, none, console) or {
		failed = true
		assert error_kind(err) == .out_of_sync
	}
	assert failed && f.requests().len == 0
}

fn test_postgres_console_owns_its_manual_session_and_detects_stale_mode() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'console'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	console := ConsoleId{ window: 'w', path: 'query.sql' }
	assert db.set_postgres_console_manual(&input.id, &console, true) or { panic(err) }
	assert !(db.set_postgres_console_manual(&input.id, &console, true) or { panic(err) })
	statement := 'SELECT 1'.to_owned()
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	mut failed := false
	db.execute_in_console(&input.id, &statement, 0, 10, &cancel, none, console.expecting_manual(false)) or {
		failed = true
		assert error_kind(err) == .out_of_sync
	}
	assert failed
	db.execute_in_console(&input.id, &statement, 0, 10, &cancel, none, console.expecting_manual(true)) or { panic(err) }
	requests := f.requests()
	assert requests.len == 1 && requests[0].kind == .manual && requests[0].session == 99
	db.finish_postgres_console_transaction(&input.id, &console, true) or { panic(err) }
	assert !(db.set_postgres_console_manual(&input.id, &console, false) or { panic(err) })
	failed = false
	db.finish_postgres_console_transaction(&input.id, &console, false) or {
		failed = true
		assert error_kind(err) == .out_of_sync
	}
	assert failed
}

fn test_readonly_cursor_stale_page_and_first_page_release_order() {
	mut f := fixture()
	defer { f.drop() }
	mut state := <-f.cell.get().state
	state.protected = true
	state.keeps_cursors = true
	f.cell.get().state <- state
	mut db := manager(&f, 'cursor'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	statement := 'SELECT * FROM sample'.to_owned()
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	mut failed := false
	db.execute_from(&input.id, &statement, 20, 10, &cancel, none) or {
		failed = true
		assert err.msg().contains('no longer open')
	}
	assert failed && !f.calls().contains('acquire')
	f.clear()
	db.execute_from(&input.id, &statement, 0, 10, &cancel, 'public') or { panic(err) }
	calls := f.calls()
	assert calls.index('cursor:release_target:pg') < calls.index('resume:0')
	assert calls.index('resume:0') < calls.index('acquire')
	assert calls.index('acquire') < calls.index('context:public')
	requests := f.requests()
	assert requests.len == 1 && requests[0].kind == .cursor_start && requests[0].held == 9
	mut resumed := <-f.cell.get().state
	resumed.resume_available = true
	f.cell.get().state <- resumed
	f.clear()
	result := db.execute_from(&input.id, &statement, 10, 10, &cancel, none) or { panic(err) }
	assert result.affected == ?f64(2) && !f.calls().contains('acquire')
}

fn test_cancelled_held_connection_is_discarded_and_not_recorded() {
	mut f := fixture()
	defer { f.drop() }
	mut state := <-f.cell.get().state
	state.cancel_query = true
	f.cell.get().state <- state
	mut db := manager(&f, 'cancelled'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	statement := 'SELECT 1'.to_owned()
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	mut failed := false
	db.execute_from(&input.id, &statement, 0, 10, &cancel, 'schema') or {
		failed = true
		assert error_kind(err) == .cancelled
	}
	assert failed
	calls := f.calls()
	assert calls.contains('context:schema') && calls.contains('held_release:true')
	assert !calls.any(it.starts_with('history:'))
}

fn test_database_creation_and_drop_reject_before_mutating_connections() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'databases'.to_owned())
	defer { db.drop() }
	mut input := fixture_source('pg'.to_owned(), .postgres)
	input.read_only = true
	db.save_sources([input.clone()]) or { panic(err) }
	template := 'template'.to_owned()
	statement := 'CREATE DATABASE test'.to_owned()
	mut failed := false
	db.create_database(&input.id, &template, &statement) or {
		failed = true
		assert error_kind(err) == .permission_denied
	}
	assert failed && !f.calls().any(it.starts_with('connect:'))
	input.read_only = false
	db.save_sources([input.clone()]) or { panic(err) }
	response(&f, 'SELECT current_database()'.to_owned(), [fixture_values(['current'])])
	response(&f, dbsql.databases(false), [fixture_values(['other']), fixture_values(['rdsadmin'])])
	current := 'current'.to_owned()
	f.clear()
	failed = false
	db.drop_database(&input.id, &current, &statement) or {
		failed = true
		assert err.msg().contains('cannot drop it')
	}
	assert failed && !f.calls().any(it.starts_with('disconnect:'))
	names := db.databases(&input.id) or { panic(err) }
	assert names.names[0] == 'current' && 'rdsadmin' !in names.names
	f.clear()
	db.create_database(&input.id, &template, &statement) or { panic(err) }
	calls := f.calls()
	assert calls.index('disconnect:pg:template:false') < calls.index('query:execute:CREATE DATABASE test')
}

fn test_completion_reads_default_schema_without_shared_cap_and_resolves_implicit_keys() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'completion'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	current := dbsql.current_schema(.postgres) or { panic('query missing') }
	response(&f, current, [fixture_values(['public'])])
	only := dbsql.CompletionScope(dbsql.Only{ schema: 'public' })
	except := dbsql.CompletionScope(dbsql.Except{ schema: 'public' })
	default_query := dbsql.completion_columns(.postgres, &only)
	rest_query := dbsql.completion_columns(.postgres, &except)
	response(&f, default_query.clone(), [
		fixture_values(['public', 'parent', 'table', 'id', 'integer', '0', '1', '0', 'primary']),
		fixture_values(['public', 'child', 'table', 'parent_id', 'integer', '1', '0', '1', '']),
	])
	response(&f, rest_query.clone(), [])
	response(&f, dbsql.foreign_keys(.postgres), [[cell('public'), cell('child'), cell('fk'),
		cell('parent_id'), null_cell(), cell('parent'), null_cell()]])
	model := db.completion(&input.id) or { panic(err) }
	assert model.default_schema == 'public' && model.tables.len == 2
	assert model.foreign_keys.len == 1 && model.foreign_keys[0].ref_columns == ['id']
	assert f.calls().contains('rows:1000000:${default_query}')
	assert f.calls().contains('rows:100000:${rest_query}')
}

fn test_postgres_legacy_retry_and_original_error_preservation() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'legacy'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	mut pool := db.pool(&input.id) or { panic(err) }
	defer { pool.drop() }
	query := dbsql.table_properties(.postgres, 'public', 'test') or { panic('query missing') }
	legacy := dbsql.postgres_legacy(query.clone()) or { panic('legacy query missing') }
	mut state := <-f.cell.get().state
	state.errors[query.clone()] = 'original missing column'
	f.cell.get().state <- state
	response(&f, legacy.clone(), [fixture_values(['owner'])])
	rows := catalog_rows(&pool, &query) or { panic(err) }
	assert rows.len == 1
	mut retry := <-f.cell.get().state
	retry.errors[legacy.clone()] = 'second error'
	f.cell.get().state <- retry
	mut failed := false
	catalog_rows(&pool, &query) or {
		failed = true
		assert err.msg() == 'original missing column'
	}
	assert failed
}

fn test_failed_test_connection_closes_pool_and_releases_route() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'test-connect'.to_owned())
	defer { db.drop() }
	input := fixture_source('clickhouse'.to_owned(), .clickhouse)
	mut state := <-f.cell.get().state
	state.errors['SELECT version()'] = 'query error'
	f.cell.get().state <- state
	mut failed := false
	db.test(&input, none, none) or {
		failed = true
		assert err.msg() == 'query error'
	}
	assert failed
	calls := f.calls()
	assert calls.contains('pool_close') && calls.contains('pool_release') && calls.contains('endpoint_release')
	assert calls.index('pool_close') < calls.index('endpoint_release')
}

fn test_history_is_ordered_scoped_and_final_drop_releases_callback_owner() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'history-project'.to_owned())
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	first := 'SELECT 1'.to_owned()
	second := 'SELECT 2'.to_owned()
	db.execute(&input.id, &first, 10, &cancel) or { panic(err) }
	db.execute(&input.id, &second, 10, &cancel) or { panic(err) }
	db.drop()
	assert f.cell.strong_count() == 1
	calls := f.calls()
	assert calls.index('history:pg:SELECT 1') < calls.index('history:pg:SELECT 2')
	mut reopened := manager(&f, 'history-project'.to_owned())
	defer { reopened.drop() }
	entries := reopened.history(&input.id) or { panic(err) }
	assert entries.len == 2 && entries[0].text == 'SELECT 2'
	mut other := manager(&f, 'different-project'.to_owned())
	defer { other.drop() }
	assert (other.history(&input.id) or { panic(err) }).len == 0
}

fn test_keep_alive_deadlines_preserve_cadence_and_delay_missed_ticks() {
	period := 5 * time.second
	first := keep_alive_next_deadline(0, 0, period)
	assert first == u64(5 * time.second)
	second := keep_alive_next_deadline(first, first, period)
	assert second == u64(10 * time.second)
	// A one-second ping leaves four seconds until the next five-second tick.
	ping_finished := first + u64(time.second)
	assert second - ping_finished == u64(4 * time.second)
	assert keep_alive_next_deadline(second, second, period) == u64(15 * time.second)
	// Tokio applies missed-tick behavior only beyond its five-millisecond grace.
	at_grace := second + u64(5 * time.millisecond)
	assert keep_alive_next_deadline(second, at_grace, period) == u64(15 * time.second)
	after_grace := at_grace + 1
	assert keep_alive_next_deadline(second, after_grace, period) == u64(15 * time.second + 5 * time.millisecond + time.nanosecond)
	// A slow ping consumes the overdue tick immediately, then establishes a new cadence.
	rescheduled := keep_alive_next_deadline(second, u64(12 * time.second), period)
	assert rescheduled == u64(17 * time.second)
	assert keep_alive_next_deadline(rescheduled, rescheduled, period) == u64(22 * time.second)
	assert keep_alive_next_deadline(second, u64(42 * time.second), period) == u64(47 * time.second)
}

fn test_keep_alive_releases_each_upgrade_and_stops_after_pool_close() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'keepalive'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	mut pool := db.pool(&input.id) or { panic(err) }
	defer { pool.drop() }
	keep_alive(&pool, 5 * time.millisecond)
	mut observed := false
	for _ in 0 .. 100 {
		if f.calls().contains('ping') {
			observed = true
			break
		}
		time.sleep(2 * time.millisecond)
	}
	assert observed
	pool.close()
	time.sleep(15 * time.millisecond)
	before := f.calls().filter(it == 'ping').len
	time.sleep(15 * time.millisecond)
	assert f.calls().filter(it == 'ping').len == before
	assert pool.cell.strong_count() == 2
}

fn test_sqlite_table_page_retains_column_metadata_for_empty_result() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'table-page'.to_owned())
	defer { db.drop() }
	input := fixture_source('sqlite'.to_owned(), .sqlite)
	db.save_sources([input.clone()]) or { panic(err) }
	schema := 'main'.to_owned()
	table := 'entries'.to_owned()
	response(&f, dbsql.columns(.sqlite, schema.clone(), table.clone()), [fixture_values([
		'id',
		'INTEGER',
		'0',
		'',
		'1',
		'',
	])])
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	page := db.table_page(&input.id, &schema, &table, none, &[]SortKey{}, 10, 20, &cancel) or { panic(err) }
	assert page.offset == 10
	assert page.result.columns.len == 1 && page.result.columns[0].name == 'id'
	assert page.result.columns[0].type_name == 'INTEGER'
	requests := f.requests()
	assert requests.len == 1 && requests[0].statement == 'SELECT * FROM "main"."entries" LIMIT 21 OFFSET 10'
	assert requests[0].max_rows == 20
}

fn test_postgres_table_ddl_preserves_columns_owner_comments_and_grants() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'ddl'.to_owned())
	defer { db.drop() }
	input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	schema := 'public'.to_owned()
	name := 'entries'.to_owned()
	response(&f, dbsql.postgres_relation(schema.clone(), name.clone()), [fixture_values([
		'42',
		'r',
		'owner',
		'table comment',
	])])
	response(&f, dbsql.postgres_ddl_columns(42), [[cell('id'), cell('integer'), cell('t'), null_cell(),
		cell('identifier')]])
	response(&f, dbsql.postgres_ddl_constraints(42), [fixture_values(['entries_pkey', 'PRIMARY KEY (id)'])])
	response(&f, dbsql.postgres_ddl_indexes(42), [])
	response(&f, dbsql.postgres_ddl_grants(42), [fixture_values(['reader', 'SELECT', '1'])])
	response(&f, dbsql.postgres_ddl_triggers(42), [])
	definition := db.ddl(&input.id, &schema, &name) or { panic(err) }
	assert definition.contains('"id" integer not null')
	assert definition.contains('PRIMARY KEY (id)')
	assert definition.contains('owner to "owner"')
	assert definition.contains("is 'table comment'") && definition.contains("is 'identifier'")
	assert definition.contains('grant SELECT') && definition.contains('with grant option')
}

fn test_duckdb_database_catalog_retains_empty_schemas_and_sorts_names() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'duckdb'.to_owned())
	defer { db.drop() }
	mut input := fixture_source('duck'.to_owned(), .jdbc)
	input.vendor = 'duckdb'
	db.save_sources([input.clone()]) or { panic(err) }
	response(&f, 'catalogs'.to_owned(), [fixture_values(['system', '0']),
		fixture_values(['attached', '0']), fixture_values(['current', '1'])])
	databases := db.databases(&input.id) or { panic(err) }
	assert databases.current == 'current' && databases.names == ['current', 'attached']
	database := 'attached'.to_owned()
	query := "SELECT schema_name AS schema, NULL::VARCHAR AS name, NULL::VARCHAR AS kind, NULL::VARCHAR AS comment FROM system.main.duckdb_schemas() WHERE database_name = 'attached' UNION ALL SELECT table_schema, table_name, lower(table_type), table_comment FROM system.information_schema.tables WHERE table_catalog = 'attached' ORDER BY name NULLS FIRST, schema LIMIT 20000"
	response(&f, query, [[cell('z_empty'), null_cell(), null_cell(), null_cell()],
		fixture_values(['a_schema', 'view_name', 'view', 'helpful'])])
	catalog := db.database_catalog(&input.id, &database) or { panic(err) }
	assert catalog.len == 2 && catalog[0].name == 'a_schema' && catalog[1].name == 'z_empty'
	assert catalog[1].tables.len == 0 && catalog[0].tables[0].kind == .view
}

fn test_guarded_script_rolls_back_before_rejecting_transaction_control() {
	mut f := fixture()
	defer { f.drop() }
	mut state := <-f.cell.get().state
	state.protected = true
	f.cell.get().state <- state
	mut db := manager(&f, 'guarded-script'.to_owned())
	defer { db.drop() }
	mut input := fixture_source('pg'.to_owned(), .postgres)
	input.read_only = true
	db.save_sources([input.clone()]) or { panic(err) }
	db.set_manual_commit(&input.id, true) or { panic(err) }
	statements := [SqlStatement{ text: 'SELECT 1' }, SqlStatement{ text: 'COMMIT' }]
	mut failed := false
	db.validate_script(&input.id, &statements) or {
		failed = true
		assert err.msg() == 'transaction control is forbidden'
	}
	assert failed && f.calls().contains('session:finish:false') && f.requests().len == 0
}

fn opening_worker(owner DbManager, id string, done chan string) {
	mut db := owner
	defer { db.drop() }
	mut pool := db.pool(&id) or {
		done <- err.msg()
		return
	}
	pool.drop()
	done <- 'connected'
}

fn test_source_change_cannot_publish_a_connection_opened_for_old_settings() {
	mut f := fixture()
	defer { f.drop() }
	mut db := manager(&f, 'opening'.to_owned())
	defer { db.drop() }
	mut input := fixture_source('pg'.to_owned(), .postgres)
	db.save_sources([input.clone()]) or { panic(err) }
	mut state := <-f.cell.get().state
	state.block_connections = true
	started := state.connection_started
	resume := state.connection_continue
	f.cell.get().state <- state
	done := chan string{cap: 1}
	spawn opening_worker(db.clone(), input.id.clone(), done)
	_ := <-started
	input.host = 'new-host'
	db.save_sources([input.clone()]) or { panic(err) }
	resume <- true
	result := <-done
	assert result.contains('invalidated while opening')
	assert !db.is_connected(&input.id)
	assert f.calls().contains('pool_close')
}
