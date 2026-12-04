module dbclickhouse

import dbconn

pub fn (p &ClickhousePool) request(query_id &string, max_rows u64, session &Session, workspace_bytes ?u64) Request {
	s := p.state.get()
	mut request := Request{ endpoint: s.endpoint.clone(), user: s.user.clone(), password: s.password.clone(), content_type: 'text/plain; charset=utf-8'.to_owned(), params: [
		dbconn.Parameter{ name: 'query_id'.to_owned(), value: query_id.clone() },
		dbconn.Parameter{ name: 'default_format'.to_owned(), value: format.clone() },
	] }
	workspace := workspace_bytes != none
	for pair in s.settings {
		if workspace && !session.strict_read_only && pair.name in ['read_overflow_mode',
			'timeout_overflow_mode'] {
			continue
		}
		request.params << pair.clone()
	}
	if !session.strict_read_only {
		if bytes := workspace_bytes {
			request.params << [
				dbconn.Parameter{'max_result_rows'.to_owned(), max_rows.str()},
				dbconn.Parameter{'result_overflow_mode'.to_owned(), 'throw'.to_owned()},
				dbconn.Parameter{'read_overflow_mode'.to_owned(), 'throw'.to_owned()},
				dbconn.Parameter{'timeout_overflow_mode'.to_owned(), 'throw'.to_owned()},
			]
			for pair in [dbconn.Parameter{'max_result_bytes'.to_owned(), bytes.str()},
				dbconn.Parameter{'max_execution_time'.to_owned(), '20'.to_owned()},
				dbconn.Parameter{'cancel_http_readonly_queries_on_client_close'.to_owned(), '1'.to_owned()},
				dbconn.Parameter{'max_rows_to_read'.to_owned(), '1000000'.to_owned()},
				dbconn.Parameter{'max_bytes_to_read'.to_owned(), '268435456'.to_owned()}] {
				mut present := false
				for configured in s.settings { if configured.name == pair.name { present = true } }
				if !present { request.params << pair.clone() }
			}
		} else {
			request.params << [
				dbconn.Parameter{'output_format_json_quote_denormals'.to_owned(), '1'.to_owned()},
				dbconn.Parameter{'max_result_rows'.to_owned(), saturated_add(max_rows, 1).str()},
				dbconn.Parameter{'result_overflow_mode'.to_owned(), 'break'.to_owned()},
			]
		}
	}
	if session.id.len > 0 {
		request.params << [
			dbconn.Parameter{'session_id'.to_owned(), session.id.clone()},
			dbconn.Parameter{'session_timeout'.to_owned(), '3600'.to_owned()},
		]
		if session.initialized {
			request.params << dbconn.Parameter{'session_check'.to_owned(), '1'.to_owned()}
		}
	}
	if s.database.len > 0 && (session.id.len == 0 || !session.initialized) {
		request.params << dbconn.Parameter{'database'.to_owned(), s.database.clone()}
	}
	if s.read_only && (session.id.len == 0 || !session.strict_read_only) {
		request.params << dbconn.Parameter{'readonly'.to_owned(), '1'.to_owned()}
	}
	return request.clone()
}

fn (p &ClickhousePool) exchange(client &Client, request &Request, cancel &dbconn.CancellationToken, deadline i64, ignore_closed bool) !Exchange {
	s := p.state.get()
	d := s.services.deps()
	now := d.now(&d.context)
	handle := d.request_open(&d.context, client.owner.get().handle, request) or { return err }
	return Exchange{
		client:          client.clone()
		cancel:          cancel.clone()
		closed:          s.closed.clone()
		handle:          handle
		read_timeout:    s.read_timeout
		connect_timeout: s.connect_timeout
		started:         now
		last_read:       now
		deadline:        deadline
		ignore_closed:   ignore_closed
	}
}

fn next_request_event(mut exchange Exchange, query_id &string, workspace bool) !TransportEvent {
	return exchange.next() or {
		if err is OperationDeadline {
			if exchange.ignore_closed {
				return http_error(HttpFailure{ timed_out: true, message_without_url: 'request timed out' })
			}
			return err
		}
		if err is dbconn.DbError { return err }
		if workspace { return http_error(err) }
		return request_error(err, query_id)
	}
}

const prefix_limit = 16384

fn response_prefix(mut exchange Exchange, query_id &string, workspace bool) ![]u8 {
	mut body := []u8{}
	for body.len < prefix_limit {
		event := next_request_event(mut exchange, query_id, workspace) or { return err }
		if event.kind == .done { break }
		if event.kind != .chunk { return protocol('unexpected ClickHouse HTTP response event') }
		remaining := prefix_limit - body.len
		body << event.bytes[..if event.bytes.len < remaining { event.bytes.len } else { remaining }]
	}
	return body
}

fn (p &ClickhousePool) fetch(client &Client, request &Request, query_id &string, skip u64, max_rows u64, cancel &dbconn.CancellationToken, deadline i64) !dbconn.QueryResult {
	d := p.state.get().services.deps()
	started := d.now(&d.context)
	mut exchange := p.exchange(client, request, cancel, deadline, false) or { return request_error(err, query_id) }
	defer { exchange.drop() }
	head := next_request_event(mut exchange, query_id, false) or { return err }
	if head.kind != .headers { return protocol('missing ClickHouse HTTP response headers') }
	execution_ms := f64(d.now(&d.context) - started) / 1000000.0
	code := header_value(&head.headers, 'X-ClickHouse-Exception-Code')
	actual_format := header_value(&head.headers, 'X-ClickHouse-Format')
	summary := header_value(&head.headers, 'X-ClickHouse-Summary')
	if !successful(head.status) || (code.present && code.value != '0') {
		body := response_prefix(mut exchange, query_id, false) or { return err }
		return p.server_error(head.status, &code, &body)
	}
	mut decoded := DecodedResult{}
	if actual_format.present && actual_format.value != format {
		mut nonempty := false
		for {
			event := next_request_event(mut exchange, query_id, false) or { return err }
			if event.kind == .done { break }
			if event.kind != .chunk { return protocol('unexpected ClickHouse HTTP body event') }
			if event.bytes.any(it !in [u8(` `), `\t`, `\n`, `\r`, `\v`, `\f`]) { nonempty = true }
		}
		if nonempty {
			return invalid("ClickHouse result grids need the default output format; remove the query's FORMAT clause")
		}
	} else {
		mut reader := new_row_reader(skip, max_rows)
		for {
			event := next_request_event(mut exchange, query_id, false) or { return err }
			if event.kind == .done { break }
			if event.kind != .chunk { return protocol('unexpected ClickHouse HTTP body event') }
			reader.push(&event.bytes) or { return err }
		}
		decoded = reader.finish() or { return p.redact_error(err) }
	}
	return dbconn.QueryResult{
		statement:    request.body.clone()
		columns:      decoded.columns.clone()
		rows:         decoded.rows.clone()
		has_more:     decoded.has_more
		affected:     if decoded.columns.len == 0 && summary.present {
			summary_affected(&summary.value)
		} else {
			none
		}
		elapsed_ms:   f64(d.now(&d.context) - started) / 1000000.0
		execution_ms: execution_ms
	}
}

fn (p &ClickhousePool) execute_request(statement_text &string, skip u64, max_rows u64, cancel &dbconn.CancellationToken, mut session Session) !dbconn.QueryResult {
	return p.execute_request_control(statement_text, skip, max_rows, cancel, mut session, 0) or { return err }
}

fn (p &ClickhousePool) execute_request_control(statement_text &string, skip u64, max_rows u64, cancel &dbconn.CancellationToken, mut session Session, deadline i64) !dbconn.QueryResult {
	if cancel.is_cancelled() { return dbconn.failure(.cancelled, 'cancelled') }
	mut client := p.client() or { return err }
	defer { client.drop() }
	if session.id.len == 0 && session_set_statement(statement_text) {
		return invalid('Standalone SET needs a ClickHouse HTTP session. Set use_http_session=true in Advanced or use query-level SETTINGS where applicable.')
	}
	d := p.state.get().services.deps()
	query_id := d.query_id(&d.context)
	mut request := p.request(&query_id, saturated_add(skip, max_rows), &session, none)
	request.body = statement_text.clone()
	result := p.fetch(&client, &request, &query_id, skip, max_rows, cancel, deadline) or {
		if cancel.is_cancelled() || p.is_closed() || (deadline > 0 && d.now(&d.context) >= deadline) {
			p.kill(&client, &query_id, &session) or { return dbconn.failure(.cancelled, 'cancelled locally; ClickHouse server cancellation failed: ${err.msg()}') }
			return dbconn.failure(.cancelled, 'cancelled')
		}
		return err
	}
	if cancel.is_cancelled() || p.is_closed() {
		p.kill(&client, &query_id, &session) or { return dbconn.failure(.cancelled, 'cancelled locally; ClickHouse server cancellation failed: ${err.msg()}') }
		return dbconn.failure(.cancelled, 'cancelled')
	}
	session.initialized = true
	return result
}

pub interface Consumer {
mut:
	consume(chunk &[]u8) !
}

pub fn (p &ClickhousePool) workspace_rows(statement_text &string, max_rows u64, max_bytes u64, cancel &dbconn.CancellationToken, mut consume Consumer) ! {
	s := p.state.get()
	mut lease := p.session(&s.session, cancel) or { return err }
	defer { lease.drop() }
	if s.use_http_session {
		p.workspace_request(statement_text, max_rows, max_bytes, cancel, mut lease.value.value, mut consume) or { return err }
		return
	}
	mut snapshot := lease.value.value.clone()
	lease.drop()
	p.workspace_request(statement_text, max_rows, max_bytes, cancel, mut snapshot, mut consume) or { return err }
}

fn (p &ClickhousePool) workspace_request(statement_text &string, max_rows u64, max_bytes u64, cancel &dbconn.CancellationToken, mut session Session, mut consume Consumer) ! {
	mut client := p.client() or { return err }
	defer { client.drop() }
	d := p.state.get().services.deps()
	query_id := d.query_id(&d.context)
	mut request := p.request(&query_id, max_rows, &session, max_bytes)
	request.body = statement_text.clone()
	deadline := deadline_after(d.now(&d.context), 25)
	p.workspace_fetch(&client, &request, &query_id, max_bytes, cancel, deadline, mut consume) or {
		if err is OperationDeadline {
			p.kill(&client, &query_id, &session) or {}
			return dbconn.failure(.timed_out, 'Workspace ClickHouse source read timed out')
		}
		original := err
		p.kill(&client, &query_id, &session) or {}
		return p.redact_error(original)
	}
	if cancel.is_cancelled() || p.is_closed() {
		p.kill(&client, &query_id, &session) or {}
		return dbconn.failure(.cancelled, 'cancelled')
	}
	session.initialized = true
}

fn (p &ClickhousePool) workspace_fetch(client &Client, request &Request, query_id &string, max_bytes u64, cancel &dbconn.CancellationToken, deadline i64, mut consume Consumer) ! {
	mut exchange := p.exchange(client, request, cancel, deadline, false) or { return http_error(err) }
	defer { exchange.drop() }
	head := next_workspace_event(mut exchange, query_id) or { return err }
	if head.kind != .headers { return protocol('missing ClickHouse HTTP response headers') }
	code := header_value(&head.headers, 'X-ClickHouse-Exception-Code')
	if !successful(head.status) || (code.present && code.value != '0') {
		body := response_prefix(mut exchange, query_id, true) or { return err }
		return p.server_error(head.status, &code, &body)
	}
	actual_format := header_value(&head.headers, 'X-ClickHouse-Format')
	if actual_format.present && actual_format.value != format {
		return invalid('ClickHouse did not return the workspace response format')
	}
	mut received := u64(0)
	for {
		event := next_workspace_event(mut exchange, query_id) or { return err }
		if event.kind == .done { break }
		if event.kind != .chunk { return protocol('unexpected ClickHouse HTTP body event') }
		received = saturated_add(received, u64(event.bytes.len))
		if received > max_bytes { return invalid('Workspace input exceeds the source byte limit') }
		consume.consume(&event.bytes) or { return err }
	}
}

fn next_workspace_event(mut exchange Exchange, query_id &string) !TransportEvent {
	return next_request_event(mut exchange, query_id, true) or {
		return err
	}
}

fn (p &ClickhousePool) kill(client &Client, query_id &string, session &Session) ! {
	s := p.state.get()
	d := s.services.deps()
	mut request := Request{ endpoint: s.endpoint.clone(), user: s.user.clone(), password: s.password.clone(), total_timeout_secs: 3, body: "KILL QUERY WHERE query_id = '${*query_id}' SYNC" }
	if s.read_only && session.id.len == 0 {
		request.params << dbconn.Parameter{'readonly'.to_owned(), '1'.to_owned()}
	}
	cancel := dbconn.new_cancellation_token()
	deadline := deadline_after(d.now(&d.context), 3)
	mut exchange := p.exchange(client, &request, &cancel, deadline, true) or { return http_error(err) }
	defer { exchange.drop() }
	head := next_request_event(mut exchange, query_id, true) or { return err }
	if head.kind != .headers { return protocol('missing ClickHouse cancellation response headers') }
	code := header_value(&head.headers, 'X-ClickHouse-Exception-Code')
	body := response_prefix(mut exchange, query_id, true) or { return err }
	if successful(head.status) && !(code.present && code.value != '0') && !body.clone().bytestr().starts_with('Code:') {
		return
	}
	return p.server_error(head.status, &code, &body)
}

fn (p &ClickhousePool) redact_error(err IError) IError {
	password := &p.state.get().password
	message := if password.len == 0 {
		err.msg()
	} else {
		err.msg().replace(*password, '[redacted]')
	}
	return dbconn.failure(error_kind(&err), message)
}

fn (p &ClickhousePool) server_error(status u16, code &TextOption, body &[]u8) IError {
	text := dbconn.bytes_text(body.clone(), .text)
	exception := exception_text(&text)
	runes := exception.runes()
	message := if runes.len > 16384 { runes[..16384].string() } else { exception.clone() }
	auth := status in [u16(401), 403] || (code.present && code.value in ['193', '194', '195', '516',
		'497'])
	detail := if message.len == 0 { status_reason(status) } else { message.clone() }
	shown := if (code.present && code.value == '372') || session_not_found(&detail) {
		session_lost.clone()
	} else {
		detail.clone()
	}
	return p.redact_error(dbconn.failure(if auth { .permission_denied } else { .invalid_input }, 'ClickHouse HTTP ${status}: ${shown}'))
}
