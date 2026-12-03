module dbconn

import sync.arc
import time
import net

struct FixtureState {
mut:
	calls            []string
	options          []ConnectOptions
	connect_errors   []NativeError
	connects         int
	next_handle      u64 = 1
	next_stream      u64 = 1000
	streams          map[u64][]StreamItem
	stream_offsets   map[u64]int
	responses        map[string][]StreamItem
	command_counts   map[string]u64
	command_errors   map[string]NativeError
	open_errors      map[string]NativeError
	prepare_columns  []ResultColumn
	default_database ?string = 'main'
	pg_setting       string  = 'on'
	cancel_on        string
	redirect         bool
	engine_closed    bool
	oracle_default   string = 'ALTER SESSION SET CURRENT_SCHEMA = ORIGINAL'
	deadlines        []i64
}

struct FixtureCell implements Drop {
	state chan FixtureState
}

fn (mut c FixtureCell) drop() {
	_ := <-c.state
	c.state.close()
}

struct Fixture implements IClone, Drop {
	owner arc.Arc[FixtureCell]
}

fn fixture() Fixture {
	state := chan FixtureState{cap: 1}
	state <- FixtureState{}
	return Fixture{ owner: arc.new(FixtureCell{ state: state }) }
}

fn (f &Fixture) clone() Fixture { return Fixture{ owner: f.owner.clone() } }

fn (mut f Fixture) drop() { f.owner.drop() }

struct FixtureContext implements Drop {
mut:
	fixture Fixture
}

fn (c &FixtureContext) description() string {
	return 'deterministic native driver primitive fixture'
}

fn (mut c FixtureContext) drop() { c.fixture.drop() }

fn fixture_cell(ctx &BackendContext) &FixtureCell {
	if ctx is FixtureContext { return ctx.fixture.owner.get() }
	panic('wrong fixture context')
}

fn (f &Fixture) calls() []string {
	c := f.owner.get()
	mut state := <-c.state
	defer { c.state <- state }
	return state.calls.clone()
}

fn (f &Fixture) options() []ConnectOptions {
	c := f.owner.get()
	mut state := <-c.state
	defer { c.state <- state }
	return state.options.clone()
}

fn (f &Fixture) clear() {
	c := f.owner.get()
	mut state := <-c.state
	state.calls = []string{}
	state.deadlines = []i64{}
	c.state <- state
}

fn fixture_record(ctx &BackendContext, text string) {
	c := fixture_cell(ctx)
	mut state := <-c.state
	state.calls << text
	c.state <- state
}

fn fixture_connect(ctx &BackendContext, options &ConnectOptions, cancel &CancellationToken) !u64 {
	cancel.check()!
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	state.calls << 'connect:${options.source.driver}:${options.ssl}:${options.read_only}'
	state.options << options.clone()
	state.connects++
	if state.connect_errors.len > 0 {
		e := state.connect_errors[0]
		state.connect_errors.delete(0)
		return e
	}
	handle := state.next_handle
	state.next_handle++
	return handle
}

fn fixture_disconnect(ctx &BackendContext, handle u64) {
	fixture_record(ctx, 'disconnect:${handle}')
}

fn fixture_ping(ctx &BackendContext, handle u64, cancel &CancellationToken) ! {
	cancel.check()!
	fixture_record(ctx, 'ping:${handle}')
}

fn fixture_command(ctx &BackendContext, handle u64, statement &string, _ u64, cancel &CancellationToken) !u64 {
	cancel.check()!
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	state.calls << 'command:${handle}:${*statement}'
	state.deadlines << cancel.deadline_ns
	if *statement in state.command_errors { return state.command_errors[*statement] }
	return state.command_counts[*statement] or { u64(0) }
}

fn row_item(values []RawCell) StreamItem {
	return StreamItem{ kind: .row, row: RawRow{ columns: [ResultColumn{'value', 'TEXT'}], cells: values } }
}

fn raw_text(text string) RawCell {
	return RawCell{ text_value: text, text_compatible: true, type_name: 'TEXT' }
}

fn fixture_open(ctx &BackendContext, handle u64, statement &string, cancel &CancellationToken, _ u64) !StreamOpen {
	cancel.check()!
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	state.calls << 'query:${handle}:${*statement}'
	state.deadlines << cancel.deadline_ns
	if *statement in state.open_errors { return state.open_errors[*statement] }
	if state.cancel_on == *statement {
		cancel.cancel()
		return failure(.cancelled, 'cancelled')
	}
	mut items := []StreamItem{}
	if *statement in state.responses {
		items = state.responses[*statement].clone()
	} else if *statement in ['SHOW default_transaction_read_only', 'SHOW transaction_read_only'] {
		items = [row_item([raw_text(state.pg_setting.clone())])]
	} else if *statement == 'SHOW search_path' {
		items = [row_item([raw_text('public')])]
	} else if *statement == 'SELECT DATABASE()' {
		items = [row_item([if value := state.default_database {
			raw_text(value.clone())
		} else {
			RawCell{ is_null: true }
		}])]
	} else if *statement == 'SELECT DB_NAME()' {
		items = [row_item([raw_text('main')])]
	} else if *statement in ['SELECT pg_backend_pid()', 'SELECT CONNECTION_ID()'] {
		items = [row_item([raw_text('42')])]
	} else if statement.starts_with('SELECT pg_catalog.pg_backend_pid()') {
		items = [row_item([raw_text('42'), raw_text('t')])]
	}
	stream := state.next_stream
	state.next_stream++
	state.streams[stream] = items
	state.stream_offsets[stream] = 0
	return StreamOpen{ handle: stream, columns: [ResultColumn{'value', 'TEXT'}] }
}

fn fixture_next(ctx &BackendContext, stream u64, cancel &CancellationToken, _ u64) !StreamItem {
	cancel.check()!
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	offset := state.stream_offsets[stream]
	if offset >= state.streams[stream].len { return StreamItem{} }
	item := state.streams[stream][offset].clone()
	state.stream_offsets[stream] = offset + 1
	return item
}

fn fixture_stream_close(ctx &BackendContext, stream u64) {
	c := fixture_cell(ctx)
	mut state := <-c.state
	state.streams.delete(stream)
	state.stream_offsets.delete(stream)
	c.state <- state
}

fn fixture_prepare(ctx &BackendContext, _ u64, statement &string) ![]ResultColumn {
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	state.calls << 'prepare:${*statement}'
	return state.prepare_columns.clone()
}

fn fixture_split(_ &BackendContext, script &string, _ DbDriver) ![]string {
	mut out := []string{}
	for part in script.split(';') { if part.trim_space() != '' { out << part.trim_space() } }
	return out.clone()
}

fn fixture_expand(_ &BackendContext, path &string) !string { return path.clone() }

fn fixture_pg_startup(ctx &BackendContext, statements &[]string) !Startup {
	fixture_record(ctx, 'pg-startup')
	return Startup{ statements: statements.clone(), settings: ['SET LOCAL work_mem = 1'] }
}

fn fixture_pg_check(ctx &BackendContext, handle u64, statement &string) ! {
	fixture_record(ctx, 'check:${handle}:${*statement}')
	if control_statement(statement) in ['COMMIT', 'ROLLBACK'] {
		return failure(.invalid_input, 'protected transaction control')
	}
}

fn fixture_pg_start(ctx &BackendContext, handle u64, _ &[]string, _ ?string, cancel &CancellationToken) ! {
	cancel.check()!
	fixture_record(ctx, 'pg-start:${handle}')
}

fn fixture_pg_end(ctx &BackendContext, handle u64, commit bool) ! {
	fixture_record(ctx, 'pg-end:${handle}:${commit}')
}

fn fixture_pg_path(ctx &BackendContext, handle u64, path ?string) ! {
	fixture_record(ctx, 'pg-path:${handle}:${path or { '' }}')
}

fn fixture_engine_closed(ctx &BackendContext, driver DbDriver, handle u64) bool {
	fixture_record(ctx, 'engine-closed:${driver}:${handle}')
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	return state.engine_closed
}

fn fixture_engine_close(ctx &BackendContext, driver DbDriver, handle u64) {
	fixture_record(ctx, 'engine-close:${driver}:${handle}')
}

fn fixture_engine_acquire(ctx &BackendContext, driver DbDriver, handle u64, cancel &CancellationToken) !Acquired {
	cancel.check()!
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	state.calls << 'engine-acquire:${driver}:${handle}'
	return Acquired{ handle: 900, context: new_context(state.oracle_default.clone()) }
}

fn fixture_engine_release(ctx &BackendContext, driver DbDriver, pool u64, handle u64, discard bool) {
	fixture_record(ctx, 'engine-release:${driver}:${pool}:${handle}:${discard}')
}

fn fixture_engine_execute(ctx &BackendContext, driver DbDriver, handle u64, _ ?string, statement &string, _ u64, _ u64, _ Cells, cancel &CancellationToken) !Fetched {
	cancel.check()!
	fixture_record(ctx, 'engine-query:${driver}:${handle}:${*statement}')
	return Fetched{}
}

fn fixture_workspace(ctx &BackendContext, handle u64, request &WorkspaceInputRequest, _ ?[]string, cancel &CancellationToken, _ u64) !WorkspaceInput {
	cancel.check()!
	c := fixture_cell(ctx)
	mut state := <-c.state
	defer { c.state <- state }
	state.calls << 'workspace:${handle}'
	state.deadlines << cancel.deadline_ns
	return WorkspaceInput{ payload: request.payload.clone() }
}

fn (f &Fixture) services() Services {
	return services(Dependencies{
		context:         FixtureContext{ fixture: f.clone() }
		connect:         fixture_connect
		disconnect:      fixture_disconnect
		ping:            fixture_ping
		command:         fixture_command
		stream_open:     fixture_open
		stream_next:     fixture_next
		stream_close:    fixture_stream_close
		prepare:         fixture_prepare
		split:           fixture_split
		expand_path:     fixture_expand
		pg_startup:      fixture_pg_startup
		pg_validate:     fixture_pg_validate
		pg_check_single: fixture_pg_check
		pg_start:        fixture_pg_start
		pg_end:          fixture_pg_end
		pg_select_path:  fixture_pg_path
		engine_closed:   fixture_engine_closed
		engine_close:    fixture_engine_close
		engine_acquire:  fixture_engine_acquire
		engine_release:  fixture_engine_release
		engine_execute:  fixture_engine_execute
		workspace_read:  fixture_workspace
	})
}

fn open_fixture(f &Fixture, driver DbDriver) !Pool {
	mut s := f.services()
	defer { s.drop() }
	source := DataSource{ driver: driver, file: 'test.sqlite' }
	return connect_with_services(&source, none, none, &s)
}

fn rows(cells [][]Cell) QueryResult {
	statement := 'select'
	return query_result(&statement, Fetched{ rows: cells }, time.sys_mono_now())
}

fn prop(name string, value string) DbProperty { return DbProperty{ name: name, value: value } }

fn test_capping_cells_bounds_a_page_and_reports_the_whole_length() {
	wide := 'x'.repeat(1000000)
	mut r := rows([[text_cell('short'), text_cell(wide.clone()), null_cell()],
		[text_cell(wide.clone()), null_cell(), null_cell()]])
	r.cap_cells(100)
	assert r.rows[0][0].text.len + r.rows[0][1].text.len + r.rows[1][0].text.len == 205
	hash := fnv1a_utf16(&wide)
	assert r.truncated == [
		TruncatedCell{ row: 0, column: 1, length: 1000000, hash: hash },
		TruncatedCell{ row: 1, column: 0, length: 1000000, hash: hash },
	]
	assert r.rows[0][0].text == 'short'
	assert r.rows[0][2].is_null
}

fn test_a_cut_cell_is_hashed_by_its_utf16_units() {
	cases := ['', 'a', 'a😀b', '日本語日本語']
	expected := [u32(2166136261), 3826002220, 2412414209, 2778669755]
	for i in 0 .. cases.len {
		assert fnv1a_utf16(&cases[i]) == expected[i]
	}
	a := 'x'.repeat(100)
	b := 'x'.repeat(99) + 'y'
	assert fnv1a_utf16(&a) != fnv1a_utf16(&b)
	mut r := rows([[text_cell('a😀b')]])
	r.cap_cells(2)
	assert r.truncated[0].hash == u32(2412414209)
}

fn test_capping_cells_keeps_values_at_or_under_the_limit_whole() {
	mut r := rows([[text_cell('abcd'), text_cell('😀😀'), text_cell('ééé')]])
	r.cap_cells(4)
	assert r.truncated.len == 0
	assert r.rows[0][1].text == '😀😀'
	r.cap_cells(3)
	a := 'abcd'
	b := '😀😀'
	assert r.truncated == [
		TruncatedCell{ row: 0, column: 0, length: 4, hash: fnv1a_utf16(&a) },
		TruncatedCell{ row: 0, column: 1, length: 4, hash: fnv1a_utf16(&b) },
	]
	assert r.rows[0][2].text == 'ééé'
}

fn test_capping_cells_never_splits_a_character_or_a_surrogate_pair() {
	mut r := rows([[text_cell('a😀b'), text_cell('日本語日本語')]])
	r.cap_cells(2)
	assert r.rows[0][0].text == 'a'
	assert r.rows[0][1].text == '日本'
	assert r.truncated[0].length == 4
	assert r.truncated[1].length == 6
}

fn test_postgres_read_only_guidance_identifies_what_the_pooler_rejected() {
	a := 'unsupported startup parameter in options: default_transaction_read_only'
	b := 'unsupported startup parameter: default_transaction_read_only'
	c := 'unsupported startup parameter: options'
	d := 'unsupported startup parameter: extra_float_digits'
	assert postgres_read_only_hint(true, '08P01', &a) or { '' } == pg_read_only_hint
	assert postgres_read_only_hint(true, '08P01', &b) or { '' } == pg_read_only_hint
	hint := postgres_read_only_hint(true, '08P01', &c) or { panic('missing guidance') }
	assert hint.contains('rejects PostgreSQL startup options')
	assert postgres_read_only_hint(false, '08P01', &a) == none
	assert postgres_read_only_hint(true, '28P01', &a) == none
	assert postgres_read_only_hint(true, '08P01', &d) == none
}

fn test_prefer_retries_without_tls_only_after_a_failed_handshake() {
	yes := [NativeError{ kind: .io, rustls_inner: true }, NativeError{ kind: .tls }]
	no := [NativeError{ kind: .io }, NativeError{ kind: .io, message: 'eof' },
		NativeError{ kind: .protocol, message: 'OK_Packet too short' }]
	for item in yes {
		err := IError(item)
		assert tls_failed(&err)
	}
	for item in no {
		err := IError(item)
		assert !tls_failed(&err)
	}
}

fn sqlserver_debug(ssl DbSslMode) string {
	mut config := SqlServerConfig{}
	apply_sqlserver_ssl(mut config, ssl)
	return 'encryption: ${if config.encryption_required { 'Required' } else { 'NotSupported' }}, bypass: ${config.trust_certificate}'
}

fn test_sqlserver_disable_does_not_require_tls() {
	debug := sqlserver_debug(.disable)
	assert debug.contains('encryption: NotSupported')
	assert debug.contains('bypass: false')
}

fn test_sqlserver_prefer_trusts_the_server_certificate() {
	debug := sqlserver_debug(.prefer)
	assert debug.contains('encryption: Required')
	assert debug.contains('bypass: true')
}

fn test_sqlserver_require_keeps_validated_tls() {
	debug := sqlserver_debug(.require)
	assert debug.contains('encryption: Required')
	assert debug.contains('bypass: false')
}

fn test_discarded_sqlserver_connections_are_broken() {
	m := MssqlConnectionManager{}
	connection := Physical{ live: false }
	assert m.has_broken(&connection)
}

fn io_connect(_ &BackendContext, options &ConnectOptions, _ &CancellationToken) !u64 {
	mut socket := net.dial_tcp('${options.host}:${options.port}') or { return NativeError{ kind: .io, message: err.msg() } }
	socket.close() or {}
	return failure(.protocol, 'fixture unexpectedly reached an open listener')
}

fn test_sqlserver_connect_reports_io_errors() {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0') or { panic(err) }
	address := listener.addr() or { panic(err) }
	port := address.port() or { panic(err) }
	listener.close() or { panic(err) }
	mut s := services(Dependencies{ connect: io_connect })
	defer { s.drop() }
	manager := MssqlConnectionManager{ options: ConnectOptions{ host: '127.0.0.1', port: u16(port) } }
	manager.connect(&s) or {
		assert err is NativeError
		if err is NativeError {
			assert err.kind == .io
		}
		return
	}
	assert false
}

fn test_sqlserver_cells_preserve_values_and_nulls() {
	cases := [TdsCell{ kind: .u8_value, integer: 255 }, TdsCell{ kind: .i16_value, integer: -123 },
		TdsCell{ kind: .i32_value, integer: -456 },
		TdsCell{ kind: .i64_value, integer: 9223372036854775807 },
		TdsCell{ kind: .f32_value, float: 1.25 }, TdsCell{ kind: .f64_value, float: 1.25 },
		TdsCell{ kind: .bit, boolean: true }, TdsCell{ kind: .text, text: 'hello' },
		TdsCell{ kind: .binary, bytes: [u8(0), 0xab, 0xff] },
		TdsCell{ kind: .guid, text: 'ABCDEF01-2345-6789-ABCD-EF0123456789' },
		TdsCell{ kind: .numeric, text: '-123', scale: 5 },
		TdsCell{ kind: .numeric, text: '12300', scale: 4 },
		TdsCell{ kind: .numeric, text: '99999999999999999999999999999999999999' },
		TdsCell{ kind: .xml, text: '<a/>' }, TdsCell{ kind: .date, days: 0 },
		TdsCell{ kind: .date, days: 3652058 },
		TdsCell{ kind: .time, increments: 452961234567, scale: 7 },
		TdsCell{ kind: .datetime, days: -1, increments: 1 },
		TdsCell{ kind: .datetime, days: 0, increments: 2 },
		TdsCell{ kind: .small_datetime, increments: 754 },
		TdsCell{ kind: .datetime2, days: 693595, increments: 1234567, scale: 7 },
		TdsCell{ kind: .datetime_offset, days: 693595, increments: 1234567, scale: 7, offset_minutes: -60 },
		TdsCell{ kind: .datetime_offset, days: 693595, increments: 1234567, scale: 7, offset_minutes: 330 }]
	expected := ['255', '-123', '-456', '9223372036854775807', '1.25', '1.25', 'true', 'hello',
		'0x00ABFF', 'abcdef01-2345-6789-abcd-ef0123456789', '-0.00123', '1.2300',
		'99999999999999999999999999999999999999', '<a/>', '0001-01-01', '9999-12-31', '12:34:56.1234567',
		'1899-12-31 00:00:00.003', '1900-01-01 00:00:00.007', '1900-01-01 12:34:00',
		'1900-01-01 00:00:00.1234567', '1899-12-31 23:00:00.1234567-01:00',
		'1900-01-01 05:30:00.1234567+05:30']
	for i in 0 .. cases.len {
		assert tiberius_cell(&cases[i]).text == expected[i]
		n := TdsCell{ kind: cases[i].kind, is_null: true }
		assert tiberius_cell(&n).is_null
	}
	values := [0.0, 1.2, -123.4567, 214748.3647]
	money := ['0.0000', '1.2000', '-123.4567', '214748.3647']
	for i in 0 .. values.len {
		c := TdsCell{ kind: .f64_value, float: values[i], money: true }
		assert tiberius_cell(&c).text == money[i]
	}
}

fn test_postgres_options_become_runtime_parameters() {
	mut f := fixture()
	defer { f.drop() }
	mut services := f.services()
	defer { services.drop() }
	source := DataSource{
		driver:     .postgres
		read_only:  true
		options:    DbOptions{ default_schema: 'app, public', time_zone: 'Europe/Paris', startup_script: "SET work_mem = '64MB'; select 1;" }
		properties: [
			prop('statement_timeout', '5s'),
			prop('application_name', 'me'),
			prop('', 'x'),
		]
	}
	setup := setup_with_services(&source, &services) or { panic(err) }
	assert setup.params.map(it.name) == ['default_transaction_read_only', 'search_path', 'TimeZone',
		'statement_timeout']
	assert setup.application_name or { '' } == 'me'
	assert setup.statements == ["SET work_mem = '64MB'", 'select 1']
}

fn test_mysql_properties_become_session_variables() {
	source := DataSource{
		driver:     .mysql
		read_only:  true
		properties: [
			prop('sql_mode', 'ANSI_QUOTES'),
			prop('max_execution_time', '1000'),
			prop('charset', 'utf8mb4'),
			prop('connect-timeout', '5'),
		]
	}
	setup := setup_of(&source) or { panic(err) }
	assert setup.statements == ['SET SESSION TRANSACTION READ ONLY',
		"SET SESSION sql_mode = 'ANSI_QUOTES'", 'SET SESSION max_execution_time = 1000']
	assert setup.charset or { '' } == 'utf8mb4'
	assert setup.connect_timeout or { u64(0) } == 5
	for property in [prop('a; drop', '1'), prop('connect_timeout', '0'),
		prop('connect_timeout', 'soon')] {
		bad := DataSource{ driver: .mysql, properties: [property] }
		if _ := setup_of(&bad) {
			assert false
		}
	}
}

fn test_starrocks_disables_the_non_constant_sql_mode_handshake() {
	for vendor in ['', 'mysql', 'mariadb', 'tidb'] {
		a, b := mysql_mode_flags(&vendor)
		assert a && b
	}
	vendor := 'starrocks'
	a, b := mysql_mode_flags(&vendor)
	assert !a && !b
}

fn test_sqlite_properties_become_pragmas() {
	source := DataSource{ properties: [prop('cache_size', '-2000')] }
	setup := setup_of(&source) or { panic(err) }
	assert setup.params == [Parameter{'cache_size', '-2000'}]
}

fn test_only_bytes_typed_values_are_binary() {
	names := ['VARBINARY', 'BLOB', 'LONGBLOB', 'BINARY', 'VARBINARY', 'BLOB', 'VARCHAR', 'TEXT',
		'BYTEA', 'INT']
	texts := [false, false, false, false, true, true, true, true, false, false]
	for i in 0 .. names.len {
		assert binary_type(&names[i], texts[i]) == (i < 4)
	}
}

fn test_catalog_bytes_are_names_and_grid_bytes_are_hex() {
	name := 'oi_数据'
	assert bytes_text(name.bytes(), .text) == 'oi_数据'
	assert bytes_text(name.bytes(), .display) == 'oi_数据'
	assert bytes_text([u8(0xca), 0xfe], .display) == '0xCAFE'
	assert bytes_text([u8(`a`), 0xff], .text) == 'a�'
	assert bytes_text([u8(0xe2), 0x82], .text) == '�'
}

fn test_stream_paging_skips_without_decoding_and_retains_one_lookahead() {
	mut f := fixture()
	defer { f.drop() }
	mut s := f.services()
	defer { s.drop() }
	c := f.owner.get()
	mut state := <-c.state
	mut items := [StreamItem{ kind: .done, affected: 2 }]
	for i in 0 .. 6 { items << row_item([raw_text(i.str())]) }
	items << StreamItem{ kind: .done, affected: 3 }
	state.responses['page'] = items
	c.state <- state
	cancel := new_cancellation_token()
	text := 'page'
	opened := fixture_open(&s.deps().context, 1, &text, &cancel, 30) or { panic(err) }
	mut reader := new_reader()
	first := drain(&s, opened.handle, mut reader, 2, 2, .display, &cancel, 30) or { panic(err) }
	assert first.rows.map(it[0].text) == ['2', '3']
	assert first.has_more
	assert first.affected or { u64(0) } == 2
	assert reader.rows_pulled == 5
	second := drain(&s, opened.handle, mut reader, 0, 2, .display, &cancel, 30) or { panic(err) }
	assert second.rows.map(it[0].text) == ['4', '5']
	assert !second.has_more
	assert second.affected or { u64(0) } == 3
	assert reader.rows_pulled == 6
}

fn test_mysql_context_reopens_only_after_the_transaction_finishes() {
	mut f := fixture()
	defer { f.drop() }
	c := f.owner.get()
	mut state := <-c.state
	state.default_database = none
	c.state <- state
	mut pool := open_fixture(&f, .mysql) or { panic(err) }
	defer { pool.drop() }
	mut held := acquire(&pool) or { panic(err) }
	defer { held.drop() }
	held.apply_context('other') or { panic(err) }
	begin := 'BEGIN'
	held.run_command(&begin) or { panic(err) }
	assert held.slots[0].in_transaction
	if _ := held.apply_context(none) {
		assert false
	}
	assert f.options().len == 1
	rollback := 'ROLLBACK'
	held.run_command(&rollback) or { panic(err) }
	assert !held.slots[0].in_transaction
	held.apply_context(none) or { panic(err) }
	assert f.options().len == 2
	assert 'disconnect:1' in f.calls()
	assert held.slots[0].context.known
	assert held.slots[0].context.current == none
}

fn test_failed_mysql_commit_preserves_the_transaction_flag() {
	mut f := fixture()
	defer { f.drop() }
	mut pool := open_fixture(&f, .mysql) or { panic(err) }
	defer { pool.drop() }
	mut held := acquire(&pool) or { panic(err) }
	defer { held.drop() }
	begin := 'START TRANSACTION'
	held.run_command(&begin) or { panic(err) }
	c := f.owner.get()
	mut state := <-c.state
	state.command_errors['COMMIT'] = NativeError{ kind: .io, message: 'lost response' }
	c.state <- state
	commit := 'COMMIT'
	if _ := held.run_command(&commit) {
		assert false
	}
	assert held.slots[0].in_transaction
}

fn test_postgres_login_retries_preserve_user_options_and_disable_prepared_cache() {
	mut f := fixture()
	defer { f.drop() }
	c := f.owner.get()
	mut state := <-c.state
	state.connect_errors = [NativeError{ kind: .tls, message: 'old TLS' },
		NativeError{ kind: .database, database_code: '08P01', message: 'unsupported startup parameter: options' }]
	c.state <- state
	mut s := f.services()
	defer { s.drop() }
	source := DataSource{ driver: .postgres, ssl: .prefer, read_only: true, properties: [prop('work_mem', '64MB')] }
	mut pool := connect_with_services(&source, none, none, &s) or { panic(err) }
	defer { pool.drop() }
	opts := f.options()
	assert opts.len == 3
	assert opts[0].ssl == .prefer
	assert opts[1].ssl == .disable
	assert opts[2].ssl == .disable
	assert opts[2].read_only == .transaction
	assert opts[2].statement_cache or { u64(9) } == 0
	assert opts[2].params == [Parameter{'work_mem', '64MB'}]
	assert pool.transaction_read_only()
}

fn test_read_only_verification_failure_is_not_retried_as_login() {
	mut f := fixture()
	defer { f.drop() }
	c := f.owner.get()
	mut state := <-c.state
	state.pg_setting = 'off'
	c.state <- state
	mut s := f.services()
	defer { s.drop() }
	source := DataSource{ driver: .postgres, read_only: true }
	connect_with_services(&source, none, none, &s) or {
		assert err.msg().contains('did not enable')
		assert f.options().len == 1
		assert 'disconnect:1' in f.calls()
		return
	}
	assert false
}

fn test_postgres_cancel_signals_before_discard_without_finishing_the_target() {
	mut f := fixture()
	defer { f.drop() }
	c := f.owner.get()
	mut state := <-c.state
	state.connect_errors = [NativeError{ kind: .database, database_code: '08P01', message: 'unsupported startup parameter: options' }]
	state.cancel_on = 'SELECT value'
	c.state <- state
	mut s := f.services()
	defer { s.drop() }
	source := DataSource{ driver: .postgres, read_only: true }
	mut pool := connect_with_services(&source, none, none, &s) or { panic(err) }
	defer { pool.drop() }
	f.clear()
	cancel := new_cancellation_token()
	statement := 'SELECT value'
	if _ := pool.execute(&statement, 10, &cancel) {
		assert false
	}
	calls := f.calls()
	assert 'command:2:SELECT pg_cancel_backend(42); ROLLBACK' in calls
	assert 'disconnect:1' in calls
	for call in calls {
		assert !call.starts_with('pg-end:1:')
	}
	assert calls.index('command:2:SELECT pg_cancel_backend(42); ROLLBACK') < calls.index('disconnect:1')
}

fn test_mysql_tls_and_legacy_eof_retries_are_bounded_and_ordered() {
	mut f := fixture()
	defer { f.drop() }
	c := f.owner.get()
	mut state := <-c.state
	state.connect_errors = [NativeError{ kind: .tls },
		NativeError{ kind: .protocol, message: 'OK_Packet too short: 4' }]
	c.state <- state
	mut pool := open_fixture(&f, .mysql) or { panic(err) }
	defer { pool.drop() }
	opts := f.options()
	assert opts.len == 3
	assert opts[0].ssl == .prefer
	assert opts[1].ssl == .disable
	assert opts[2].ssl == .disable
	assert !opts[2].deprecate_eof
}

fn test_transaction_expect_one_rolls_back_and_discards_failed_rollback() {
	mut f := fixture()
	defer { f.drop() }
	c := f.owner.get()
	mut state := <-c.state
	state.command_counts['UPDATE t'] = 2
	state.command_errors['IF @@TRANCOUNT > 0 ROLLBACK TRAN'] = NativeError{ kind: .io, message: 'lost rollback' }
	c.state <- state
	mut pool := open_fixture(&f, .sql_server) or { panic(err) }
	defer { pool.drop() }
	f.clear()
	edits := [EditStatement{ statement: 'UPDATE t', expect_one: true }]
	pool.transaction(&edits) or {
		assert err.msg().contains('expected to change 1 row, changed 2')
		assert 'disconnect:1' in f.calls()
		assert 'command:1:COMMIT TRAN' !in f.calls()
		return
	}
	assert false
}

fn test_mysql_zero_affected_edit_is_allowed_but_sqlite_is_not() {
	edits := [EditStatement{ statement: 'UPDATE same', expect_one: true }]
	mut f := fixture()
	defer { f.drop() }
	mut mysql := open_fixture(&f, .mysql) or { panic(err) }
	defer { mysql.drop() }
	assert mysql.transaction(&edits) or { panic(err) } == 0
	mut sqlite := open_fixture(&f, .sqlite) or { panic(err) }
	defer { sqlite.drop() }
	if _ := sqlite.transaction(&edits) {
		assert false
	}
	assert 'command:2:ROLLBACK' in f.calls()
}

fn test_oracle_context_and_release_use_the_engine_owned_pool() {
	mut f := fixture()
	defer { f.drop() }
	mut pool := open_fixture(&f, .oracle) or { panic(err) }
	defer { pool.drop() }
	assert !pool.is_closed()
	assert 'engine-closed:oracle:1' in f.calls()
	mut held := acquire(&pool) or { panic(err) }
	held.apply_context('APP') or { panic(err) }
	held.restore_default() or { panic(err) }
	context := held.context() or { panic('missing Oracle context') }
	assert context.current or { '' } == 'ALTER SESSION SET CURRENT_SCHEMA = ORIGINAL'
	held.drop()
	assert 'engine-query:oracle:900:ALTER SESSION SET CURRENT_SCHEMA = ORIGINAL' in f.calls()
	assert 'engine-release:oracle:1:900:false' in f.calls()
}

fn test_workspace_read_reuses_one_absolute_budget_and_never_cancels_after_success() {
	mut f := fixture()
	defer { f.drop() }
	mut pool := open_fixture(&f, .postgres) or { panic(err) }
	defer { pool.drop() }
	f.clear()
	cancel := new_cancellation_token()
	request := WorkspaceInputRequest{ payload: 'workspace' }
	result := pool.read_workspace_postgres(&request, none, &cancel) or { panic(err) }
	assert result.payload == 'workspace'
	c := f.owner.get()
	mut state := <-c.state
	deadlines := state.deadlines.clone()
	c.state <- state
	mut active := []i64{}
	for value in deadlines { if value > 0 { active << value } }
	assert active.len >= 4
	assert active[0] == active[1]
	assert active[1] == active[2]
	assert active[3] < active[2]
	for call in f.calls() {
		assert !call.contains('pg_cancel_backend')
	}
}

fn test_cancelled_checkout_does_not_wait_for_a_busy_pool() {
	mut f := fixture()
	defer { f.drop() }
	mut pool := open_fixture(&f, .sqlite) or { panic(err) }
	defer { pool.drop() }
	mut a := acquire(&pool) or { panic(err) }
	defer { a.drop() }
	mut b := acquire(&pool) or { panic(err) }
	defer { b.drop() }
	mut c := acquire(&pool) or { panic(err) }
	defer { c.drop() }
	mut d := acquire(&pool) or { panic(err) }
	defer { d.drop() }
	cancel := new_cancellation_token()
	cancel.cancel()
	started := time.sys_mono_now()
	if _ := acquire_with_cancel(&pool, &cancel) {
		assert false
	}
	assert time.sys_mono_now() - started < i64(100) * time.millisecond
}

fn test_empty_result_columns_and_closed_pool_semantics() {
	mut f := fixture()
	defer { f.drop() }
	c := f.owner.get()
	mut state := <-c.state
	state.prepare_columns = [ResultColumn{'id', 'INTEGER'}]
	c.state <- state
	mut pool := open_fixture(&f, .sqlite) or { panic(err) }
	defer { pool.drop() }
	cancel := new_cancellation_token()
	statement := 'SELECT id FROM empty'
	result := pool.execute(&statement, 10, &cancel) or { panic(err) }
	assert result.columns == [ResultColumn{'id', 'INTEGER'}]
	assert result.affected == none
	pool.close()
	assert pool.is_closed()
	if _ := acquire(&pool) {
		assert false
	}
	assert 'disconnect:1' in f.calls()
}

fn test_unconfigured_backends_report_named_errors_without_opening_resources() {
	source := DataSource{ driver: .postgres }
	connect(&source, none, none) or {
		assert error_kind(&err) == .unavailable
		assert err.msg().contains('connect')
		return
	}
	assert false
}

fn fixture_pg_validate(_ &BackendContext, statement &string) ! {
	if control_statement(statement) in ['COMMIT', 'ROLLBACK'] {
		return failure(.invalid_input, 'protected transaction control')
	}
}
