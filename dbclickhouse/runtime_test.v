module dbclickhouse

import dbconn
import sync.arc
import time
import net.urllib
import encoding.base64

const one = '["1"]\n["UInt8"]\n[1]\n'

struct Plan implements IClone {
	events        []TransportEvent
	block_after   int = -1
	release_after int
	advance_ns    i64
}

struct StreamFixture implements IClone {
	plan Plan
mut:
	at int
}

struct FixtureState {
mut:
	plans            []Plan
	requests         []Request
	client_ids       []u64
	configs          []ClientConfig
	streams          map[u64]StreamFixture
	closed_requests  []u64
	closed_clients   []u64
	contexts_dropped int
	now              i64 = 1
	uuid             int
	advance          bool
}

struct FixtureCell implements Drop {
	state   chan FixtureState
	started chan bool
}

fn (mut f FixtureCell) drop() {
	_ := <-f.state
	f.state.close()
	f.started.close()
}

struct Fixture implements IClone, Drop {
	owner arc.Arc[FixtureCell]
}

fn (f &Fixture) clone() Fixture { return Fixture{ owner: f.owner.clone() } }

fn (mut f Fixture) drop() { f.owner.drop() }

struct FixtureContext implements Drop {
mut:
	fixture Fixture
}

fn (_ &FixtureContext) description() string {
	return 'deterministic reqwest primitive fixture; no network transport'
}

fn (mut c FixtureContext) drop() {
	cell := c.fixture.owner.get()
	mut state := <-cell.state
	state.contexts_dropped++
	cell.state <- state
	c.fixture.drop()
}

fn fixture_cell(ctx &TransportContext) &FixtureCell {
	if ctx is FixtureContext { return ctx.fixture.owner.get() }
	panic('incorrect transport fixture')
}

fn server(plans []Plan) Fixture {
	state := chan FixtureState{cap: 1}
	state <- FixtureState{ plans: plans.clone() }
	return Fixture{ owner: arc.new(FixtureCell{ state: state, started: chan bool{cap: 1} }) }
}

fn reply(status u16, headers []Header, body string) Plan {
	return Plan{ events: [TransportEvent{ kind: .connected },
		TransportEvent{ kind: .headers, status: status, headers: headers },
		TransportEvent{ kind: .chunk, bytes: body.bytes() }, TransportEvent{ kind: .done }] }
}

fn ok(body string) Plan { return reply(200, []Header{}, body) }

fn (f &Fixture) services() Services {
	return services(Dependencies{
		context:           FixtureContext{ fixture: f.clone() }
		parse_endpoint:    fixture_endpoint
		validate_ca:       fixture_ca
		validate_identity: fixture_identity
		expand_path:       fixture_expand
		client_open:       fixture_open
		client_close:      fixture_client_close
		request_open:      fixture_request
		request_poll:      fixture_poll
		request_close:     fixture_request_close
		now:               fixture_now
		pause:             fixture_pause
		query_id:          fixture_uuid
	})
}

fn fixture_endpoint(_ &TransportContext, text &string) !string {
	url := urllib.parse(text.clone()) or { return err }
	if url.host.len == 0 { return error('missing host') }
	return text.clone()
}

fn fixture_ca(_ &TransportContext, bytes &[]u8) !int {
	text := bytes.bytestr()
	if text == 'invalid' { return error('bad PEM') }
	return text.count('BEGIN CERTIFICATE')
}

fn fixture_identity(_ &TransportContext, bytes &[]u8) ! {
	if !bytes.bytestr().contains('PRIVATE KEY') { return error('bad identity') }
}

fn fixture_expand(_ &TransportContext, path &string) !string { return path.clone() }

fn fixture_open(ctx &TransportContext, config &ClientConfig) !u64 {
	f := fixture_cell(ctx)
	mut s := <-f.state
	s.configs << config.clone()
	f.state <- s
	return 7
}

fn fixture_client_close(ctx &TransportContext, id u64) {
	f := fixture_cell(ctx)
	mut s := <-f.state
	assert id !in s.closed_clients
	s.closed_clients << id
	f.state <- s
}

fn fixture_request(ctx &TransportContext, client u64, request &Request) !u64 {
	f := fixture_cell(ctx)
	mut s := <-f.state
	defer { f.state <- s }
	index := s.requests.len
	s.requests << request.clone()
	s.client_ids << client
	if index >= s.plans.len {
		return HttpFailure{ message_without_url: 'fixture has no response for ${request.body}' }
	}
	id := u64(index + 100)
	s.streams[id] = StreamFixture{ plan: s.plans[index].clone() }
	return id
}

fn fixture_poll(ctx &TransportContext, id u64) !TransportEvent {
	f := fixture_cell(ctx)
	mut s := <-f.state
	defer { f.state <- s }
	mut stream := fixture_stream(&s.streams, id) or { return err }
	if stream.plan.block_after >= 0 && stream.at >= stream.plan.block_after && (stream.plan.release_after == 0 || s.requests.len < stream.plan.release_after) {
		select {
			f.started <- true {
			}
			else {
			}
		}
		s.now += stream.plan.advance_ns
		return TransportEvent{ kind: .pending }
	}
	if stream.at >= stream.plan.events.len { return TransportEvent{ kind: .done } }
	event := stream.plan.events[stream.at].clone()
	stream.at++
	if event.kind == .pending { s.now += stream.plan.advance_ns }
	s.streams[id] = stream
	return event
}

fn fixture_request_close(ctx &TransportContext, id u64) {
	f := fixture_cell(ctx)
	mut s := <-f.state
	assert id !in s.closed_requests
	s.closed_requests << id
	s.streams.delete(id)
	f.state <- s
}

fn fixture_now(ctx &TransportContext) i64 {
	f := fixture_cell(ctx)
	s := <-f.state
	now := s.now
	f.state <- s
	return now
}

fn fixture_pause(_ &TransportContext) { time.sleep(time.millisecond) }

fn fixture_uuid(ctx &TransportContext) string {
	f := fixture_cell(ctx)
	mut s := <-f.state
	s.uuid++
	id := s.uuid
	f.state <- s
	return '00000000-0000-4000-8000-${id:012}'
}

fn (f &Fixture) requests() []Request {
	s := <-f.owner.get().state
	defer { f.owner.get().state <- s }
	return s.requests.clone()
}

fn read_request(f &Fixture, index int) Request {
	requests := f.requests()
	assert index >= 0 && index < requests.len
	return requests[index].clone()
}

fn source(port u16) dbconn.DataSource {
	return dbconn.DataSource{ driver: .clickhouse, host: '127.0.0.1'.to_owned(), port: port }
}

fn property(name string, value string) dbconn.DbProperty {
	return dbconn.DbProperty{ name: name, value: value }
}

fn request_url(request &Request) string {
	mut parts := []string{}
	for pair in request.params {
		parts << urllib.query_escape(pair.name) + '=' + urllib.query_escape(pair.value)
	}
	return request.endpoint + '?' + parts.join('&')
}

fn query_value(url &string, key string) ?string {
	parsed := urllib.parse(url.clone()) or { panic(err) }
	pairs := urllib.parse_query(parsed.raw_query) or { panic(err) }
	value := pairs.get(key) or { return none }
	if value.len == 0 { return none }
	return value.clone()
}

fn q(request &Request, key string) string {
	url := request_url(request)
	return query_value(&url, key) or { ''.to_owned() }
}

fn connect_fixture(f &Fixture, source &dbconn.DataSource, password ?string) !ClickhousePool {
	mut base := source.clone()
	base.options.startup_script = ''.to_owned()
	mut setup := dbconn.setup_of(&base) or { return err }
	if rust_trim(&source.options.startup_script).len > 0 {
		setup.statements = [source.options.startup_script.clone()]
	}
	mut svc := f.services()
	defer { svc.drop() }
	return connect_with_services(source, password, setup, &svc) or { return err }
}

fn decode(body &[]u8, max_rows u64, chunk int) !DecodedResult {
	return decode_from(body, 0, max_rows, chunk) or { return err }
}

fn decode_from(body &[]u8, skip u64, max_rows u64, chunk int) !DecodedResult {
	mut reader := new_row_reader(skip, max_rows)
	mut i := 0
	for i < body.len {
		end := if i + chunk < body.len { i + chunk } else { body.len }
		reader.push(&(*body)[i..end]) or { return err }
		i = end
	}
	return reader.finish() or { return err }
}

fn rejected_connect(f &Fixture, source &dbconn.DataSource, expected string) {
	if pool := connect_fixture(f, source, none) {
		assert false, 'accepted invalid source: ${pool.is_closed()}'
	} else {
		assert err.msg().contains(expected), err.msg()
	}
}

fn row_text(result &dbconn.QueryResult) string { return result.rows[0][0].text.clone() }

struct Collector {
mut:
	bytes []u8
	fail  string
}

fn (mut c Collector) consume(chunk &[]u8) ! {
	if c.fail.len > 0 { return invalid(c.fail.clone()) }
	c.bytes << chunk.clone()
}

fn connect_default(f &Fixture) !ClickhousePool {
	src := source(8123)
	return connect_fixture(f, &src, none) or { return err }
}

fn test_rows_preserve_precision_nulls_and_strings_across_chunks() {
	body := '["n", "d", "v", "v", "v"]\n["UInt64", "Decimal(38, 9)", "Nullable(String)", "Nullable(String)", "Nullable(String)"]\n[18446744073709551615, 12345678901234567890.123456789, null, "null", "ᴺᵁᴸᴸ"]'.bytes()
	for chunk in [1, 7, body.len] {
		result := decode(&body, 1, chunk) or { panic(err) }
		assert result.columns.len == 5
		assert result.columns[1].type_name == 'Decimal(38, 9)'
		assert result.rows[0].map(it.text) == ['18446744073709551615', '12345678901234567890.123456789',
			'', 'null', 'ᴺᵁᴸᴸ']
		assert result.rows[0][2].is_null && !result.rows[0][3].is_null
		assert !result.has_more
	}
	result := decode('["x"]\n["String"]\n'.bytes(), 0, 64) or { panic(err) }
	assert result.columns[0].name == 'x' && result.rows.len == 0 && !result.has_more
	empty := decode(&[]u8{}, 5, 64) or { panic(err) }
	assert empty.columns.len == 0
	if _ := decode('["x"]\n["UInt8"]\n[1,2]\n'.bytes(), 1, 64) {
		assert false
	}
}

fn test_a_later_page_skips_rows_without_keeping_them() {
	body := '["n"]\n["UInt8"]\n[1]\n[2]\n[3]\n[4]\n[5]\n'.bytes()
	first := decode_from(&body, 2, 2, 3) or { panic(err) }
	assert first.rows.map(it[0].text) == ['3', '4'] && first.has_more
	last := decode_from(&body, 4, 2, 3) or { panic(err) }
	assert last.rows.map(it[0].text) == ['5'] && !last.has_more
	empty := decode_from(&body, 9, 2, 3) or { panic(err) }
	assert empty.rows.len == 0 && !empty.has_more
}

fn test_rows_past_the_limit_are_skipped_but_a_later_exception_still_fails() {
	mut text := '["n"]\n["UInt64"]\n'.to_owned()
	for i in 0 .. 1000 { text += '[${i}]\n' }
	result := decode(text.bytes(), 2, 4096) or { panic(err) }
	assert result.rows.map(it[0].text) == ['0', '1'] && result.has_more
	text += "\n__exception__\nabcdefgh\nCode: 395. DB::Exception: Value passed to 'throwIf' is non-zero\n62 abcdefgh\n__exception__\n"
	if _ := decode(text.bytes(), 2, 4096) {
		assert false
	} else {
		assert err.msg() == "ClickHouse: Code: 395. DB::Exception: Value passed to 'throwIf' is non-zero"
	}
	multi := 'Code: 62. DB::Exception: Syntax error\nat line 2'.to_owned()
	assert exception_text(&multi) == multi
}

fn test_http_requests_use_auth_settings_limits_and_a_shared_session() {
	mut f := server([ok(one), ok(''), ok(''), ok('["n"]\n["UInt64"]\n["1"]\n["2"]\n["3"]\n')])
	defer { f.drop() }
	mut src := source(8123)
	src.user = 'reader'.to_owned()
	src.read_only = true
	src.options.default_schema = 'analytics'.to_owned()
	src.options.time_zone = 'UTC'.to_owned()
	src.properties = [property('max_threads', '2'), property('use_http_session', 'true')]
	mut pool := connect_fixture(&f, &src, 'mock-password') or { panic(err) }
	defer { pool.drop() }
	cancel := dbconn.new_cancellation_token()
	execute_text(&pool, 'USE other', 0, &cancel) or { panic(err) }
	result := execute_text(&pool, 'SELECT number FROM numbers(3)', 1, &cancel) or { panic(err) }
	assert row_text(&result) == '1' && result.has_more && result.affected == none
	requests := f.requests()
	assert q(&requests[0], 'database') == 'analytics'
	assert q(&requests[1], 'database') == '' && q(&requests[1], 'session_check') == '1'
	assert q(&requests[0], 'session_id') == q(&requests[2], 'session_id')
	assert q(&requests[0], 'query_id') != q(&requests[2], 'query_id')
	assert q(&requests[3], 'max_result_rows') == '2'
	for request in requests {
		assert base64.encode_str('${request.user}:${request.password}') == 'cmVhZGVyOm1vY2stcGFzc3dvcmQ='
		assert !request_url(&request).contains('mock-password')
		assert q(&request, 'readonly') == '1' && q(&request, 'session_timezone') == 'UTC'
		assert q(&request, 'max_threads') == '2' && q(&request, 'use_http_session') == ''
		assert request.content_type == 'text/plain; charset=utf-8'
	}
	assert requests[0].body == 'SELECT 1' && requests[1].body == 'USE `analytics`'
	stopped := dbconn.new_cancellation_token()
	stopped.cancel()
	if _ := execute_text(&pool, 'SELECT 1', 1, &stopped) {
		assert false
	} else {
		assert error_kind(&err) == .cancelled
	}
	pool.close()
	assert pool.is_closed()
	if _ := execute_text(&pool, 'SELECT 1', 1, &cancel) {
		assert false
	}
}

fn test_an_unset_database_uses_the_accounts_default_in_both_modes() {
	for mode in ['true', 'false'] {
		mut f := server([ok(one), ok(one)])
		mut src := source(8123)
		src.properties = [property('use_http_session', mode.clone())]
		mut p := connect_fixture(&f, &src, none) or { panic(err) }
		cancel := dbconn.new_cancellation_token()
		execute_text(&p, 'SELECT 1', 1, &cancel) or { panic(err) }
		for request in f.requests() {
			assert q(&request, 'database') == ''
		}
		p.drop()
		f.drop()
	}
}

fn test_stateless_session_settings_are_refused_before_sending() {
	mut f := server([ok(one), ok(one), ok('')])
	defer { f.drop() }
	mut src := source(8123)
	src.properties = [property('use_http_session', 'false')]
	mut p := connect_fixture(&f, &src, none) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	for statement_text in ["SET log_comment='openidea-test'",
		"-- leading\n/* outer /* nested */ tail */ SeT `log_comment`='a;b', max_threads=1",
		'# leading\nSET ROLE NONE', "SET profile='test'", "SET TIME ZONE 'UTC'"] {
		if _ := p.execute(&statement_text, 1, &cancel) {
			assert false
		} else {
			assert error_kind(&err) == .invalid_input
			assert err.msg().contains('use_http_session=true') && err.msg().contains('query-level SETTINGS')
		}
	}
	stopped := dbconn.new_cancellation_token()
	stopped.cancel()
	if _ := execute_text(&p, "SET log_comment='not sent'", 1, &stopped) {
		assert false
	} else {
		assert error_kind(&err) == .cancelled
	}
	select_sql := "SELECT 'SET;' LIMIT 1 SETTINGS log_comment='local' FORMAT JSONCompactEachRowWithNamesAndTypes".to_owned()
	default_role := 'SET /* persistent */ DEFAULT # on login\n ROLE NONE TO fixture_user'.to_owned()
	p.execute(&select_sql, 1, &cancel) or { panic(err) }
	p.execute(&default_role, 0, &cancel) or { panic(err) }
	requests := f.requests()
	assert requests.len == 3 && requests[1].body == select_sql && requests[2].body == default_role
	for request in requests {
		assert q(&request, 'session_id') == ''
	}
}

// The source opt-in live fixture is executed here against explicit transport
// primitives. This validates session orchestration, not a deployed server.
fn test_clickhouse_live_http_session_settings() {
	for mode in ['false', 'true'] {
		expected := if mode == 'true' { '[openidea-test]' } else { '[]' }
		mut f := server([ok(one),
			ok(if mode == 'true' { '' } else { '["v"]\n["String"]\n["[one-query]"]\n' }),
			ok('["v"]\n["String"]\n["${expected}"]\n')])
		mut src := source(8123)
		src.user = 'set_fixture'.to_owned()
		src.properties = [property('use_http_session', mode.clone())]
		mut p := connect_fixture(&f, &src, none) or { panic(err) }
		cancel := dbconn.new_cancellation_token()
		if mode == 'true' {
			execute_text(&p, "SET log_comment='openidea-test'", 1, &cancel) or { panic(err) }
		} else {
			if _ := execute_text(&p, "SET log_comment='openidea-test'", 1, &cancel) {
				assert false
			} else {
				assert err.msg().contains('use_http_session=true')
			}
			local := execute_text(&p, "SELECT concat('[', getSetting('log_comment'), ']') LIMIT 1 SETTINGS log_comment='one-query'", 1, &cancel) or { panic(err) }
			assert row_text(&local) == '[one-query]'
		}
		result := execute_text(&p, "SELECT concat('[', getSetting('log_comment'), ']') LIMIT 1", 1, &cancel) or { panic(err) }
		assert row_text(&result) == expected
		p.drop()
		f.drop()
	}
}

fn test_stateless_requests_keep_database_settings_readonly_and_limits() {
	mut f := server([ok(one), ok(one), ok(one)])
	defer { f.drop() }
	mut src := source(8123)
	src.database = 'configured_database'.to_owned()
	src.read_only = true
	src.options.default_schema = 'analytics'.to_owned()
	src.options.time_zone = 'UTC'.to_owned()
	src.properties = [property('use_http_session', 'false'), property('max_threads', '2')]
	mut p := connect_fixture(&f, &src, none) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	execute_text(&p, 'SELECT 2', 2, &cancel) or { panic(err) }
	execute_text(&p, 'SELECT 3', 3, &cancel) or { panic(err) }
	mut ids := []string{}
	for i, request in f.requests() {
		for key in ['session_id', 'session_check', 'session_timeout', 'use_http_session'] {
			assert q(&request, key.clone()) == ''
		}
		assert q(&request, 'database') == 'analytics' && q(&request, 'session_timezone') == 'UTC' && q(&request, 'max_threads') == '2'
		assert q(&request, 'readonly') == '1' && q(&request, 'max_result_rows') == (i + 2).str()
		assert q(&request, 'result_overflow_mode') == 'break' && q(&request, 'output_format_json_quote_denormals') == '1'
		assert q(&request, 'default_format') == format
		id := q(&request, 'query_id')
		assert id !in ids
		ids << id
	}
}

fn test_default_session_expiry_never_recreates_the_session_or_replays_sql() {
	for failure in [
		reply(500, [Header{'X-ClickHouse-Exception-Code', '372'}], 'session unavailable'),
		reply(500, []Header{}, 'Code: 372. DB::Exception: Session not found. (SESSION_NOT_FOUND)'),
		ok('Code: 372. DB::Exception: Session not found. (SESSION_NOT_FOUND)'),
	] {
		mut f := server([ok(one), failure.clone(), ok(one)])
		mut p := connect_default(&f) or { panic(err) }
		cancel := dbconn.new_cancellation_token()
		if _ := execute_text(&p, 'INSERT INTO events VALUES (1)', 0, &cancel) {
			assert false
		} else {
			for detail in ['372', 'one node or session affinity', 'Reconnect', 'use_http_session=false'] {
				assert err.msg().contains(detail)
			}
		}
		execute_text(&p, 'SELECT 1', 1, &cancel) or { panic(err) }
		requests := f.requests()
		assert requests.len == 3
		for request in requests[1..] {
			assert q(&request, 'session_id') == q(&requests[0], 'session_id')
			assert q(&request, 'session_check') == '1'
		}
		p.drop()
		f.drop()
	}
}

fn test_stalled_http_response_reports_unknown_outcome_with_query_id() {
	for stage in [1, 2, 3] {
		plan := Plan{ events: [TransportEvent{ kind: .connected },
			TransportEvent{ kind: .headers, status: if stage == 3 { u16(500) } else { u16(200) } },
			TransportEvent{ kind: .chunk, bytes: 'Code:'.bytes() }], block_after: stage, advance_ns: 500000000 }
		mut f := server([ok(one), plan])
		mut src := source(8123)
		src.properties = [property('http_read_timeout', '1')]
		mut p := connect_fixture(&f, &src, none) or { panic(err) }
		cancel := dbconn.new_cancellation_token()
		if _ := execute_text(&p, 'DELETE FROM fixture WHERE id = 1', 0, &cancel) {
			assert false
		} else {
			assert error_kind(&err) == .timed_out && err.msg().contains('outcome is unknown')
			request := read_request(&f, 1)
			assert err.msg().contains('query_id=' + q(&request, 'query_id'))
			assert q(&request, 'http_read_timeout') == ''
		}
		p.drop()
		f.drop()
	}
}

fn test_read_timeout_resets_while_response_keeps_arriving() {
	plan := Plan{ advance_ns: 1100000000, events: [TransportEvent{ kind: .connected },
		TransportEvent{ kind: .headers }, TransportEvent{ kind: .pending },
		TransportEvent{ kind: .chunk, bytes: one[..6].bytes() }, TransportEvent{ kind: .pending },
		TransportEvent{ kind: .chunk, bytes: one[6..].bytes() }, TransportEvent{ kind: .done }] }
	mut f := server([ok(one), plan])
	defer { f.drop() }
	mut src := source(8123)
	src.properties = [property('http_read_timeout', '2')]
	mut p := connect_fixture(&f, &src, none) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	result := execute_text(&p, 'SELECT 1', 1, &cancel) or { panic(err) }
	assert row_text(&result) == '1'
}

fn test_http_read_timeout_rejects_invalid_or_duplicate_values() {
	for properties in [[property('http_read_timeout', '0')], [property('http_read_timeout', '1.5')],
		[property('http_read_timeout', '4294967296')],
		[property('http_read_timeout', '1'), property('HTTP-READ-TIMEOUT', '2')]] {
		mut f := server([]Plan{})
		mut src := source(0)
		src.properties = properties.clone()
		rejected_connect(&f, &src, 'http_read_timeout')
		assert f.requests().len == 0
		f.drop()
	}
}

fn test_sequential_queries_reuse_the_http_connection() {
	mut f := server([ok(one), ok(one)])
	defer { f.drop() }
	mut p := connect_default(&f) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	result := execute_text(&p, 'SELECT 1', 1, &cancel) or { panic(err) }
	assert row_text(&result) == '1'
	state := <-f.owner.get().state
	assert state.configs.len == 1 && state.client_ids == [u64(7), 7]
	assert state.configs[0].max_idle_per_host == 4 && !state.configs[0].follow_redirects
	f.owner.get().state <- state
}

fn readonly_denied(setting string) Plan {
	return reply(500, [Header{'X-ClickHouse-Exception-Code', '164'}], "Code: 164. DB::Exception: Cannot modify '${setting}' setting in readonly mode. (READONLY)")
}

fn test_connects_when_server_forbids_settings_in_readonly_mode() {
	mut f := server([readonly_denied('output_format_json_quote_denormals'), ok(one), ok(''),
		ok('["n"]\n["UInt64"]\n[1]\n[2]\n')])
	defer { f.drop() }
	mut src := source(8123)
	src.database = 'system'.to_owned()
	src.read_only = true
	src.properties = [property('max_threads', '2')]
	mut p := connect_fixture(&f, &src, none) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	result := execute_text(&p, 'SELECT number FROM numbers(2)', 1, &cancel) or { panic(err) }
	assert row_text(&result) == '1' && result.has_more
	requests := f.requests()
	assert requests[0].body == 'SELECT 1' && q(&requests[0], 'output_format_json_quote_denormals') == '1'
	assert requests[1].body == "SELECT getSetting('readonly')" && q(&requests[1], 'session_check') == '' && q(&requests[1], 'database') == 'system'
	assert q(&requests[2], 'session_check') == '1'
	assert q(&requests[0], 'session_id') != q(&requests[1], 'session_id')
	for request in requests[1..] {
		assert q(&request, 'session_id') == q(&requests[1], 'session_id') && q(&request, 'max_threads') == '2'
		assert q(&request, 'default_format') == format
		for setting in ['output_format_json_quote_denormals', 'max_result_rows', 'result_overflow_mode',
			'readonly'] {
			assert q(&request, setting.clone()) == ''
		}
	}
}

fn test_strict_stateless_connections_keep_readonly_on_every_request() {
	mut f := server([readonly_denied('max_result_rows'), ok(one),
		reply(500, [Header{'X-ClickHouse-Exception-Code', '164'}], 'Code: 164. DB::Exception: Cannot execute query in readonly mode. (READONLY)'),
		ok('["n"]\n["UInt64"]\n[0]\n[1]\n[2]\n')])
	defer { f.drop() }
	mut src := source(8123)
	src.database = 'fixture_database'.to_owned()
	src.read_only = true
	src.properties = [property('use_http_session', 'false'), property('max_threads', '2')]
	mut p := connect_fixture(&f, &src, none) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	if _ := execute_text(&p, 'CREATE TABLE fixture_table (n UInt8) ENGINE=Memory', 1, &cancel) {
		assert false
	} else {
		assert err.msg().contains('Code: 164')
	}
	result := execute_text(&p, 'SELECT number AS n FROM numbers(3) LIMIT 3', 1, &cancel) or { panic(err) }
	assert row_text(&result) == '0' && result.has_more
	for i, request in f.requests() {
		assert q(&request, 'session_id') == '' && q(&request, 'readonly') == '1' && q(&request, 'database') == 'fixture_database' && q(&request, 'max_threads') == '2'
		assert q(&request, 'max_result_rows') == if i == 0 { '2' } else { '' }
		assert q(&request, 'result_overflow_mode') == if i == 0 { 'break' } else { '' }
	}
}

fn test_stateless_connections_require_readonly_and_only_relax_driver_result_settings() {
	for i, setting in ['max_result_rows', 'readonly', 'max_threads'] {
		mut f := server([readonly_denied(setting.clone())])
		mut src := source(8123)
		src.read_only = i > 0
		src.properties = [property('use_http_session', 'false')]
		rejected_connect(&f, &src, if i == 0 {
			'enable Read-only'
		} else {
			"Cannot modify '${setting}'"
		})
		request := read_request(&f, 0)
		assert f.requests().len == 1 && q(&request, 'max_result_rows') == '2' && q(&request, 'session_id') == ''
		assert q(&request, 'readonly') == if i > 0 { '1' } else { '' }
		f.drop()
	}
}

fn test_incompatible_stateless_options_are_rejected_before_connecting() {
	mut f := server([]Plan{})
	defer { f.drop() }
	mut src := source(1)
	src.properties = [property('use_http_session', 'false')]
	src.options.startup_script = 'SET max_threads = 2'.to_owned()
	rejected_connect(&f, &src, 'does not support startup scripts')
	src.options.startup_script = ''.to_owned()
	src.properties = [property('use_http_session', 'invalid')]
	rejected_connect(&f, &src, 'must be true or false')
	src.properties = [property('use_http_session', 'false'), property('USE_HTTP_SESSION', 'true')]
	rejected_connect(&f, &src, 'must be specified only once')
	for key in ['session_id', 'session_check', 'session_timeout'] {
		src.properties = [property('use_http_session', 'false'), property(key.clone(), 'custom')]
		rejected_connect(&f, &src, 'manages the ${key}')
	}
	assert f.requests().len == 0
}

fn test_readonly_probe_does_not_disable_settings_on_a_writable_session() {
	mut f := server([readonly_denied('max_result_rows'), ok('["readonly"]\n["UInt64"]\n[0]\n')])
	defer { f.drop() }
	mut src := source(8123)
	src.read_only = true
	rejected_connect(&f, &src, "Cannot modify 'max_result_rows'")
	request := read_request(&f, 1)
	assert request.body == "SELECT getSetting('readonly')"
}

fn test_readonly_probe_matches_only_the_driver_settings() {
	for setting in ['max_result_rows', 'result_overflow_mode', 'readonly', 'max_threads'] {
		for code in [164, 516] {
			err := invalid("ClickHouse HTTP 500: Code: ${code}. DB::Exception: Cannot modify '${setting}' setting in readonly mode. (READONLY)")
			assert (rejected_driver_setting(&err) != none) == (code == 164 && setting != 'max_threads')
		}
	}
}

fn test_server_errors_keep_details_and_hide_passwords() {
	mut f := server([reply(403, [Header{'X-ClickHouse-Exception-Code', '516'}], 'Code: 516. DB::Exception: bad mock-password')])
	defer { f.drop() }
	src := source(8123)
	if _ := connect_fixture(&f, &src, 'mock-password') {
		assert false
	} else {
		assert error_kind(&err) == .permission_denied && err.msg().contains('516') && err.msg().contains('[redacted]') && !err.msg().contains('mock-password')
	}
	mut late := server([ok('Code: 241. DB::Exception: memory limit')])
	defer { late.drop() }
	rejected_connect(&late, &src, 'memory limit')
	mut partial := server([reply(500, [Header{'X-ClickHouse-Exception-Code', '395'}], '["1"]\n["UInt8"]\n[1]\n\n__exception__\ntag\nCode: 395. DB::Exception: thrown\n32 tag\n__exception__\n')])
	defer { partial.drop() }
	if _ := connect_fixture(&partial, &src, none) {
		assert false
	} else {
		assert err.msg() == 'ClickHouse HTTP 500: Code: 395. DB::Exception: thrown'
	}
}

fn test_console_sessions_have_distinct_http_ids() {
	mut plans := []Plan{}
	for _ in 0 .. 8 { plans << ok(one) }
	mut f := server(plans)
	defer { f.drop() }
	mut p := connect_default(&f) or { panic(err) }
	defer { p.drop() }
	first := ConsoleId{'main'.to_owned(), 'console.sql'.to_owned()}
	second := ConsoleId{'main'.to_owned(), 'console_1.sql'.to_owned()}
	cancel := dbconn.new_cancellation_token()
	query := 'SELECT 2'.to_owned()
	for console in [first.clone(), second.clone(), first.clone()] {
		p.execute_in_console(&query, 0, 1, &cancel, console.clone()) or { panic(err) }
	}
	p.release_console(&second)
	p.ping() or { panic(err) }
	requests := f.requests()
	mut ids := []string{}
	for request in requests { ids << q(&request, 'session_id') }
	assert ids.len == 8 && ids[0] != ids[1] && ids[1] != ids[3] && ids[1] == ids[2] && ids[3] == ids[4] && ids[1] == ids[5] && ids[0] == ids[6] && ids[1] == ids[7]
}

fn run_read(pool ClickhousePool, cancel dbconn.CancellationToken, workspace bool, done chan string) {
	mut p := pool
	mut token := cancel
	defer {
		p.drop()
		token.drop()
	}
	if workspace {
		mut consumer := Collector{}
		workspace_text(&p, 'SELECT 1', 1, 1024, &token, mut consumer) or {
			done <- err.msg()
			return
		}
	} else {
		execute_text(&p, 'SELECT 1', 1, &token) or {
			done <- err.msg()
			return
		}
	}
	done <- ''.to_owned()
}

fn assert_stateless_requests_overlap(workspace bool) {
	base := ok(one)
	blocked := Plan{ events: base.events.clone(), block_after: 1, release_after: 3 }
	mut f := server([ok(one), blocked, ok(one)])
	defer { f.drop() }
	mut src := source(8123)
	src.properties = [property('use_http_session', 'false')]
	mut p := connect_fixture(&f, &src, none) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	done := chan string{cap: 1}
	spawn run_read(p.clone(), cancel.clone(), workspace, done)
	select {
		_ := <-f.owner.get().started {
		}
		2 * time.second {
			panic('first request did not start')
		}
	}
	result := execute_text(&p, 'SELECT 2', 1, &cancel) or { panic(err) }
	assert row_text(&result) == '1'
	select {
		result := <-done {
			assert result == ''
		}
		2 * time.second {
			panic('stateless requests did not overlap')
		}
	}
	for request in f.requests() {
		assert q(&request, 'session_id') == ''
	}
}

fn test_stateless_queries_do_not_wait_for_a_shared_session() {
	assert_stateless_requests_overlap(false)
}

fn test_stateless_workspace_reads_do_not_block_queries() { assert_stateless_requests_overlap(true) }

fn test_cancellation_sends_kill_outside_the_busy_session() {
	for mode in ['false', 'true'] {
		base := ok(one)
		blocked := Plan{ events: base.events.clone(), block_after: 1 }
		mut f := server([ok(one), blocked, ok('')])
		mut src := source(8123)
		src.read_only = true
		src.properties = [property('use_http_session', mode.clone())]
		mut p := connect_fixture(&f, &src, none) or { panic(err) }
		cancel := dbconn.new_cancellation_token()
		done := chan string{cap: 1}
		spawn run_read(p.clone(), cancel.clone(), false, done)
		select {
			_ := <-f.owner.get().started {
			}
			2 * time.second {
				panic('query did not start')
			}
		}
		cancel.cancel()
		select {
			message := <-done {
				assert message == 'cancelled'
			}
			2 * time.second {
				panic('query did not cancel')
			}
		}
		requests := f.requests()
		assert requests.len == 3
		assert requests[2].body == "KILL QUERY WHERE query_id = '${q(&requests[1], 'query_id')}' SYNC"
		assert q(&requests[2], 'session_id') == '' && q(&requests[2], 'readonly') == if mode == 'false' {
			'1'
		} else {
			''
		}
		p.drop()
		f.drop()
	}
}

fn test_unsupported_settings_and_transactions_fail_before_connecting() {
	for statement in ['BEGIN', '-- comment\n COMMIT', '/* comment */ ROLLBACK', 'START TRANSACTION',
		'SAVEPOINT s'] {
		assert transaction_statement(&statement)
	}
	assert !is_transaction("SELECT 'BEGIN'")
	mut f := server([]Plan{})
	defer { f.drop() }
	mut src := source(1)
	src.options.transaction = .manual
	rejected_connect(&f, &src, 'does not support SQL transactions')
	src.options.transaction = .auto
	for pair in [property('statement_cache_capacity', '4'), property('password', 'x')] {
		src.properties = [pair.clone()]
		rejected_connect(&f, &src, 'ClickHouse')
	}
	src.properties = []dbconn.DbProperty{}
	src.ssl_ca_file = 'unused.pem'.to_owned()
	rejected_connect(&f, &src, 'TLS certificate files require')
	src.ssl_ca_file = ''.to_owned()
	src.ssl = .verify_ca
	rejected_connect(&f, &src, 'Verify CA requires')
	src.ssl = .require
	src.ssl_cert_file = 'unused.pem'.to_owned()
	rejected_connect(&f, &src, 'both certificate and key')
	assert f.requests().len == 0
}

// The source cloud fixture's SQL and result expectations are retained using the
// transport adapter. Actual Cloud authentication/TLS must be integration-tested.
fn test_clickhouse_cloud_transport() {
	mut f := server([ok(one), ok(''),
		ok('["a","b","c"]\n["UInt64","UInt64","String"]\n[2,50,"UTC"]\n'),
		ok('["n","missing","text","lines"]\n["UInt64","Nullable(String)","Nullable(String)","String"]\n[18446744073709551615,null,"ᴺᵁᴸᴸ","a\\nb"]\n'),
		ok('["n"]\n["UInt64"]\n[0]\n[1]\n[2]\n'),
		Plan{ events: [TransportEvent{ kind: .connected }, TransportEvent{ kind: .headers }], block_after: 1 },
		ok(''), ok('["count()"]\n["UInt64"]\n[0]\n'), ok(''), ok(''), ok('["n"]\n["UInt8"]\n[7]\n'),
		ok('')])
	defer { f.drop() }
	mut src := source(8443)
	src.host = 'cloud.example'.to_owned()
	src.ssl = .require
	src.user = 'cloud_user'.to_owned()
	src.options.time_zone = 'UTC'.to_owned()
	src.options.startup_script = 'SET max_threads = 2'.to_owned()
	src.properties = [property('max_block_size', '50')]
	mut p := connect_fixture(&f, &src, 'cloud_secret') or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	settings := execute_text(&p, "SELECT getSetting('max_threads'), getSetting('max_block_size'), timezone()", 1, &cancel) or { panic(err) }
	assert settings.rows[0].map(it.text) == ['2', '50', 'UTC']
	result := execute_text(&p, "SELECT toUInt64('18446744073709551615') AS n, CAST(NULL AS Nullable(String)) AS missing, CAST('ᴺᵁᴸᴸ' AS Nullable(String)) AS text, 'a\\nb' AS lines", 1, &cancel) or { panic(err) }
	assert result.rows[0].map(it.text) == ['18446744073709551615', '', 'ᴺᵁᴸᴸ', 'a\nb'] && result.rows[0][1].is_null && result.columns[1].type_name == 'Nullable(String)'
	limited := execute_text(&p, 'SELECT number FROM numbers(100)', 2, &cancel) or { panic(err) }
	assert limited.rows.len == 2 && limited.has_more

	stop := dbconn.new_cancellation_token()
	done := chan string{cap: 1}
	marker := 'transport_cancel_fixture'.to_owned()
	query := 'SELECT sleepEachRow(0.05) FROM numbers(50) /* ${marker} */'
	spawn run_query(p.clone(), stop.clone(), query, done)
	select {
		_ := <-f.owner.get().started {
		}
		2 * time.second {
			panic('cloud fixture query did not start')
		}
	}
	stop.cancel()
	select {
		message := <-done {
			assert message == 'cancelled'
		}
		2 * time.second {
			panic('cloud fixture cancellation stalled')
		}
	}
	active_sql := "SELECT count() FROM system.processes WHERE position(query, '${marker}') > 0 AND query_id != currentQueryID()"
	active := p.execute(&active_sql, 1, &cancel) or { panic(err) }
	assert row_text(&active) == '0'
	execute_text(&p, 'CREATE TEMPORARY TABLE transport_test (n UInt8)', 0, &cancel) or { panic(err) }
	execute_text(&p, 'INSERT INTO transport_test VALUES (7)', 0, &cancel) or { panic(err) }
	continuity := execute_text(&p, 'SELECT n FROM transport_test', 1, &cancel) or { panic(err) }
	assert row_text(&continuity) == '7'
	execute_text(&p, 'DROP TEMPORARY TABLE transport_test', 0, &cancel) or { panic(err) }
	requests := f.requests()
	for request in requests {
		assert request.endpoint.starts_with('https://') && request.password == 'cloud_secret'
		if !request.body.starts_with('KILL QUERY') {
			assert q(&request, 'session_id') == q(&requests[0], 'session_id')
		}
	}
	p.close()
	assert p.is_closed()
}

fn execute_text(pool &ClickhousePool, text string, max_rows u64, cancel &dbconn.CancellationToken) !dbconn.QueryResult {
	return pool.execute(&text, max_rows, cancel) or { return err }
}

fn workspace_text(pool &ClickhousePool, text string, max_rows u64, max_bytes u64, cancel &dbconn.CancellationToken, mut consumer Consumer) ! {
	pool.workspace_rows(&text, max_rows, max_bytes, cancel, mut consumer) or { return err }
}

fn is_transaction(text string) bool { return transaction_statement(&text) }

fn test_raw_cells_preserve_lexemes_and_unbounded_nesting() {
	deep := '['.repeat(256) + '1' + ']'.repeat(256)
	payload := '["a","b","c","d"]\n["Float64","Object","Array","String"]\n[1e99999, { "raw" : "\\uD800" }, ${deep}, "\\uD83D\\uDE00"]\n'
	bytes := payload.bytes()
	result := decode(&bytes, 1, 7) or { panic(err) }
	assert result.rows[0].map(it.text) == ['1e99999', '{ "raw" : "\\uD800" }', deep, '😀']
	bad := '["s"]\n["String"]\n["\\uD800"]\n'.bytes()
	if _ := decode(&bad, 1, 3) {
		assert false
	} else {
		assert error_kind(&err) == .protocol
	}
	unparsed := '["s"]\n["String"]\n[malformed skipped row\n[1]\n[malformed overflow row\n'.bytes()
	page := decode_from(&unparsed, 1, 1, 11) or { panic(err) }
	assert page.rows[0][0].text == '1' && page.has_more
}

fn test_workspace_request_limits_and_failure_cleanup() {
	mut f := server([ok(one), ok('abc'), ok(''), ok('oversize'), ok(''), reply(418, []Header{}, ''),
		ok('')])
	defer { f.drop() }
	mut src := source(8123)
	src.read_only = true
	src.properties = [property('read_overflow_mode', 'break'),
		property('timeout_overflow_mode', 'break'), property('READ_OVERFLOW_MODE', 'keep'),
		property('max_result_bytes', '7'), property('max_execution_time', '9')]
	mut p := connect_fixture(&f, &src, 'secret') or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	mut consumer := Collector{ fail: 'consumer secret failure'.to_owned() }
	if _ := workspace_text(&p, 'SELECT 1', 2, 7, &cancel, mut consumer) {
		assert false
	} else {
		assert err.msg() == 'consumer [redacted] failure'
	}
	consumer.fail = ''.to_owned()
	if _ := workspace_text(&p, 'SELECT 2', 2, 3, &cancel, mut consumer) {
		assert false
	} else {
		assert err.msg() == 'Workspace input exceeds the source byte limit'
	}
	if _ := workspace_text(&p, 'SELECT 3', 2, 7, &cancel, mut consumer) {
		assert false
	} else {
		assert err.msg() == "ClickHouse HTTP 418: I'm a teapot"
	}
	requests := f.requests()
	assert requests.len == 7
	for i in [1, 3, 5] {
		request := &requests[i]
		assert q(request, 'max_result_rows') == '2' && q(request, 'result_overflow_mode') == 'throw'
		assert q(request, 'read_overflow_mode') == 'throw' && q(request, 'timeout_overflow_mode') == 'throw'
		assert q(request, 'READ_OVERFLOW_MODE') == 'keep' && q(request, 'max_result_bytes') == '7' && q(request, 'max_execution_time') == '9'
		assert q(request, 'max_rows_to_read') == '1000000' && q(request, 'max_bytes_to_read') == '268435456'
		assert requests[i + 1].body.starts_with('KILL QUERY') && q(&requests[i + 1], 'session_id') == ''
	}
}

fn test_workspace_deadline_is_distinct_from_http_timeout() {
	for read_timeout in ['1', '600'] {
		base := ok(one)
		blocked := Plan{ events: base.events.clone(), block_after: 1, advance_ns: 1000000000 }
		mut f := server([ok(one), blocked, ok('')])
		mut src := source(8123)
		src.properties = [property('http_read_timeout', read_timeout.clone())]
		mut p := connect_fixture(&f, &src, none) or { panic(err) }
		cancel := dbconn.new_cancellation_token()
		mut consumer := Collector{}
		if _ := workspace_text(&p, 'SELECT 1', 1, 1024, &cancel, mut consumer) {
			assert false
		} else {
			assert error_kind(&err) == .timed_out
			assert err.msg() == if read_timeout == '1' {
				'ClickHouse HTTP: response timed out'
			} else {
				'Workspace ClickHouse source read timed out'
			}
		}
		assert f.requests().len == 3
		p.drop()
		f.drop()
	}
}

fn test_headers_prefix_and_http_causes() {
	key := 'X-ClickHouse-Format'.to_owned()
	assert !header_value(&[Header{key.clone(), 'réponse'.to_owned()}], key.clone()).present
	assert !header_value(&[Header{key.clone(), 'bad\x7f'.to_owned()}], key.clone()).present
	assert header_value(&[Header{key.clone(), '\tvalid'.to_owned()}], key.clone()).present
	assert status_reason(402) == 'Payment Required' && status_reason(409) == 'Conflict' && status_reason(501) == 'Not Implemented' && status_reason(599) == 'request failed'
	cause := http_error(HttpFailure{ timed_out: true, message_without_url: 'operation timed out'.to_owned(), sources: [
		'socket failure'.to_owned(),
		'socket failure'.to_owned(),
	] })
	assert error_kind(&cause) == .timed_out && cause.msg() == 'ClickHouse HTTP: operation timed out: socket failure'
	body := 'x'.repeat(16383) + '😀' + 'private tail'
	mut f := server([ok(one), reply(500, []Header{}, body)])
	defer { f.drop() }
	mut p := connect_default(&f) or { panic(err) }
	defer { p.drop() }
	cancel := dbconn.new_cancellation_token()
	if _ := execute_text(&p, 'SELECT 1', 1, &cancel) {
		assert false
	} else {
		assert err.msg().ends_with('�') && !err.msg().contains('private tail')
	}
}

fn test_shared_client_owner_releases_exactly_once() {
	mut f := server([ok(one), ok(one)])
	mut p := connect_default(&f) or { panic(err) }
	mut clone := p.clone()
	p.drop()
	cancel := dbconn.new_cancellation_token()
	execute_text(&clone, 'SELECT 1', 1, &cancel) or { panic(err) }
	clone.close()
	clone.close()
	clone.drop()
	state := <-f.owner.get().state
	assert state.closed_clients == [u64(7)] && state.closed_requests == [u64(100), 101] && state.contexts_dropped == 1
	f.owner.get().state <- state
	f.drop()
}

fn fixture_stream(streams &map[u64]StreamFixture, id u64) !StreamFixture {
	for key, stream in *streams { if key == id { return stream.clone() } }
	return error('unknown fixture stream')
}

fn run_query(pool ClickhousePool, cancel dbconn.CancellationToken, query string, done chan string) {
	mut p := pool
	mut token := cancel
	defer {
		p.drop()
		token.drop()
	}
	p.execute(&query, 1, &token) or {
		done <- err.msg()
		return
	}
	done <- ''.to_owned()
}
