module dbconn

import time

pub fn drain(s &Services, stream u64, mut reader Reader, skip u64, max u64, mode Cells, cancel &CancellationToken, timeout_secs u64) !Fetched {
	d := s.deps()
	mut result := Fetched{}
	mut to_skip := skip
	for {
		cancel.check()!
		mut item := StreamItem{}
		if reader.carry.len > 0 {
			row := reader.carry[0].clone()
			reader.carry = []RawRow{}
			item = StreamItem{ kind: .row, row: row }
		} else {
			item = d.stream_next(&d.context, stream, cancel, timeout_secs) or { return db_err(err) }
			if item.kind == .end { break }
			if item.kind == .row { reader.rows_pulled++ }
		}
		if result.first_ns == none { result.first_ns = time.sys_mono_now() }
		if item.kind == .done {
			result.affected = (result.affected or { u64(0) }) + item.affected
			continue
		}
		if item.kind != .row { continue }
		if reader.columns.len == 0 { reader.columns = result_columns(&item.row) }
		if to_skip > 0 {
			to_skip--
			continue
		}
		if u64(result.rows.len) >= max {
			reader.carry << item.row.clone()
			result.has_more = true
			break
		}
		mut row := []Cell{cap: item.row.cells.len}
		for i in 0 .. item.row.cells.len { row << cell(&item.row, i, mode) }
		result.rows << row
	}
	result.columns = reader.columns.clone()
	return result.clone()
}

fn fetch(s &Services, handle u64, statement &string, skip u64, max u64, mode Cells, cancel &CancellationToken, timeout_secs u64) !Fetched {
	cancel.check()!
	d := s.deps()
	stream := d.stream_open(&d.context, handle, statement, cancel, timeout_secs) or { return db_err(err) }
	defer { d.stream_close(&d.context, stream.handle) }
	mut reader := new_reader()
	return drain(s, stream.handle, mut reader, skip, max, mode, cancel, timeout_secs)
}

pub fn mssql_command(s &Services, handle u64, statement &string, timeout_secs u64, cancel &CancellationToken) ! {
	d := s.deps()
	d.command(&d.context, handle, statement, timeout_secs, cancel) or { return mssql_err(err) }
}

pub fn mssql_fetch(s &Services, handle u64, statement &string, skip u64, max u64, cancel &CancellationToken, timeout_secs u64) !Fetched {
	cancel.check()!
	d := s.deps()
	stream := d.stream_open(&d.context, handle, statement, cancel, timeout_secs) or { return mssql_err(err) }
	defer { d.stream_close(&d.context, stream.handle) }
	mut result := Fetched{ columns: stream.columns.clone(), first_ns: time.sys_mono_now() }
	mut to_skip := skip
	for {
		cancel.check()!
		item := d.stream_next(&d.context, stream.handle, cancel, timeout_secs) or { return mssql_err(err) }
		if item.kind == .end { break }
		if item.kind != .row { continue }
		if to_skip > 0 {
			to_skip--
			continue
		}
		if u64(result.rows.len) >= max {
			result.has_more = true
			break
		}
		mut row := []Cell{cap: item.row.cells.len}
		for i in 0 .. item.row.cells.len { row << cell(&item.row, i, .display) }
		result.rows << row
	}
	return result.clone()
}

fn backend_id(s &Services, handle u64, statement &string, cancel &CancellationToken, timeout_secs u64) ?string {
	fetched := fetch(s, handle, statement, 0, 1, .text, cancel, timeout_secs) or { return none }
	if fetched.rows.len == 0 || fetched.rows[0].len == 0 || fetched.rows[0][0].is_null {
		return none
	}
	text := fetched.rows[0][0].text.clone()
	for c in text.bytes() { if !c.is_digit() { return none } }
	return text
}

pub fn query_result(statement &string, fetched Fetched, started i64) QueryResult {
	elapsed := f64(time.sys_mono_now() - started) / 1000000.0
	return QueryResult{
		statement:    statement.clone()
		affected:     if fetched.columns.len == 0 {
			?f64(fetched.affected or { u64(0) })
		} else {
			none
		}
		columns:      fetched.columns
		rows:         fetched.rows
		has_more:     fetched.has_more
		elapsed_ms:   elapsed
		execution_ms: if first := fetched.first_ns {
			f64(first - started) / 1000000.0
		} else {
			elapsed
		}
	}
}

pub fn context_may_change(statement &string) bool {
	text := statement.trim_space().trim_right(';')
	words := text.fields()
	return text.contains(';') || text.to_lower().contains('set_config') || words.len == 0 || !(words[0].to_upper() in [
		'SELECT',
		'INSERT',
		'UPDATE',
		'DELETE',
		'CREATE',
		'DROP',
		'TRUNCATE',
		'SHOW',
		'EXPLAIN',
	])
}

pub fn looks_like_query(statement &string) bool {
	mut first := ''
	for line in statement.split_into_lines() {
		trimmed := line.trim_space()
		if trimmed == '' || trimmed.starts_with('--') { continue }
		words := trimmed.fields()
		if words.len > 0 { first = words[0].to_upper() }
		break
	}
	return first in ['SELECT', 'WITH', 'VALUES', 'TABLE', 'SHOW', 'PRAGMA', 'EXPLAIN', 'DESCRIBE',
		'DESC']
}

pub fn cursor_statement(statement &string) bool {
	return looks_like_query(statement) && !context_may_change(statement)
}

pub fn begin_statement(driver DbDriver) string {
	return match driver {
		.mysql { 'START TRANSACTION' }
		.sql_server { 'BEGIN TRAN' }
		.oracle { '' }
		else { 'BEGIN' }
	}
}
