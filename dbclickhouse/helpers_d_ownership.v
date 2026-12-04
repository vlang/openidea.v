module dbclickhouse

import dbconn
import os
import strconv

fn rust_trim(text &string) string {
	return text.trim(' \t\n\v\f\r\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000')
}

fn rust_trim_start(text &string, bom bool) string {
	chars := ' \t\n\v\f\r\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000' + if bom {
		'\ufeff'
	} else {
		''
	}
	return text.trim_left(chars)
}

fn ascii_lower(text &string) string {
	mut bytes := text.bytes()
	for i in 0 .. bytes.len { if bytes[i] >= `A` && bytes[i] <= `Z` { bytes[i] += 32 } }
	return bytes.bytestr()
}

fn ascii_word(c u8) bool {
	return (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || (c >= `0` && c <= `9`) || c == `_`
}

pub fn session_not_found(detail &string) bool {
	return detail.starts_with('Code: 372.') || detail.starts_with('Session not found') || detail.starts_with('SESSION_NOT_FOUND')
}

pub fn exception_text(body &string) string {
	at := body.index('Code:') or { return rust_trim(body) }
	text := (*body)[at..].clone()
	end := text.index('\n__exception__') or { return rust_trim(&text) }
	prefix := rust_trim(&text[..end])
	last := prefix.last_index('\n') or { return prefix.clone() }
	return rust_trim(&prefix[..last])
}

pub fn http_error(err IError) IError {
	mut timed_out := false
	mut message := err.msg()
	if err is HttpFailure {
		timed_out = err.timed_out
		message = err.message_without_url.clone()
		for detail in err.sources { if !message.contains(detail) { message += ': ' + detail } }
	}
	return dbconn.failure(if timed_out { .timed_out } else { .io }, 'ClickHouse HTTP: ' + message)
}

fn request_error(err IError, query_id &string) IError {
	if err is HttpFailure {
		if err.timed_out && !err.connect {
			return dbconn.failure(.timed_out, 'ClickHouse HTTP response timed out. The query outcome is unknown (query_id=${*query_id}).')
		}
	}
	return http_error(err)
}

fn read_pem(path &string, label string, services &Services) ![]u8 {
	d := services.deps()
	expanded := d.expand_path(&d.context, path) or { return dbconn.failure(.io, 'cannot read ClickHouse ${label}: ${err.msg()}') }
	return os.read_bytes(expanded) or { return dbconn.failure(.io, 'cannot read ClickHouse ${label}: ${err.msg()}') }
}

pub fn rejected_driver_setting(err &IError) ?string {
	message := err.msg()
	at := message.index(': ') or { return none }
	detail := message[at + 2..]
	prefix := "Code: 164. DB::Exception: Cannot modify '"
	if !detail.starts_with(prefix) { return none }
	rest := detail[prefix.len..]
	end := rest.index("' setting in readonly mode") or { return none }
	setting := rest[..end]
	if setting in ['output_format_json_quote_denormals', 'max_result_rows', 'result_overflow_mode',
		'readonly'] {
		return setting.clone()
	}
	return none
}

pub fn reserved_setting(name &string) bool {
	low := ascii_lower(name)
	return low.starts_with('output_format_json_') || low in ['user', 'password', 'query', 'database',
		'session_id', 'session_check', 'session_timeout', 'query_id', 'default_format',
		'max_result_rows', 'result_overflow_mode', 'readonly']
}

// Native sibling split::clickhouse_keyword support: nested block comments are
// skipped, while quoted identifiers/literals are never interpreted as keywords.
fn clickhouse_keyword(statement_text &string) (string, string) {
	mut text := statement_text.clone()
	for {
		text = rust_trim_start(&text, true)
		if text.starts_with('#') || text.starts_with('--') {
			at := text.index('\n') or { return ''.to_owned(), ''.to_owned() }
			text = text[at + 1..].clone()
		} else if text.starts_with('/*') {
			mut depth := 1
			mut i := 2
			for i < text.len && depth > 0 {
				if i + 1 < text.len && text[i..i + 2] == '/*' {
					depth++
					i += 2
				} else if i + 1 < text.len && text[i..i + 2] == '*/' {
					depth--
					i += 2
				} else {
					i++
				}
			}
			text = if depth == 0 { text[i..].clone() } else { ''.to_owned() }
		} else {
			break
		}
	}
	mut end := 0
	for end < text.len && ascii_word(text[end]) { end++ }
	if end == 0 { return ''.to_owned(), text.clone() }
	return text[..end].clone(), text[end..].clone()
}

pub fn session_set_statement(statement_text &string) bool {
	first, rest := clickhouse_keyword(statement_text)
	if ascii_lower(&first) != 'set' { return false }
	second, tail := clickhouse_keyword(&rest)
	if ascii_lower(&second) != 'default' { return true }
	third, _ := clickhouse_keyword(&tail)
	return ascii_lower(&third) != 'role'
}

pub fn transaction_statement(statement_text &string) bool {
	mut text := rust_trim_start(statement_text, false)
	for {
		if text.starts_with('--') || text.starts_with('#') {
			at := text.index('\n') or { return false }
			text = rust_trim_start(&text[at + 1..], false)
		} else if text.starts_with('/*') {
			at := text.index('*/') or { return false }
			text = rust_trim_start(&text[at + 2..], false)
		} else {
			break
		}
	}
	mut words := []string{}
	mut i := 0
	for i < text.len && words.len < 2 {
		for i < text.len && !ascii_word(text[i]) { i++ }
		start := i
		for i < text.len && ascii_word(text[i]) { i++ }
		if i > start { words << ascii_lower(&text[start..i]) }
	}
	if words.len == 0 { return false }
	return words[0] in ['begin', 'commit', 'rollback', 'savepoint', 'release'] || (words[0] == 'start' && words.len > 1 && words[1] == 'transaction')
}

fn positive_seconds(value &string) !u64 {
	text := if value.starts_with('+') { (*value)[1..] } else { value.clone() }
	if text.len == 0 || text.bytes().any(it < `0` || it > `9`) {
		return invalid('ClickHouse http_read_timeout must be a positive whole number of seconds')
	}
	seconds := strconv.parse_uint(text, 10, 32) or { return invalid('ClickHouse http_read_timeout must be a positive whole number of seconds') }
	if seconds == 0 {
		return invalid('ClickHouse http_read_timeout must be a positive whole number of seconds')
	}
	return seconds
}

fn header_value(headers &[]Header, key string) TextOption {
	for entry in headers {
		if ascii_lower(&entry.name) == ascii_lower(&key) {
			if entry.value.bytes().any((it < 32 && it != 9) || it >= 127) { return TextOption{} }
			return TextOption{ present: true, value: entry.value.clone() }
		}
	}
	return TextOption{}
}

fn saturated_add(a u64, b u64) u64 { return if b > max_u64 - a { max_u64 } else { a + b } }

fn successful(status u16) bool { return status >= 200 && status < 300 }

fn status_reason(status u16) string {
	return match status {
		100 { 'Continue' }
		101 { 'Switching Protocols' }
		102 { 'Processing' }
		103 { 'Early Hints' }
		200 { 'OK' }
		201 { 'Created' }
		202 { 'Accepted' }
		203 { 'Non Authoritative Information' }
		204 { 'No Content' }
		205 { 'Reset Content' }
		206 { 'Partial Content' }
		207 { 'Multi-Status' }
		208 { 'Already Reported' }
		226 { 'IM Used' }
		300 { 'Multiple Choices' }
		301 { 'Moved Permanently' }
		302 { 'Found' }
		303 { 'See Other' }
		304 { 'Not Modified' }
		305 { 'Use Proxy' }
		307 { 'Temporary Redirect' }
		308 { 'Permanent Redirect' }
		400 { 'Bad Request' }
		401 { 'Unauthorized' }
		402 { 'Payment Required' }
		403 { 'Forbidden' }
		404 { 'Not Found' }
		405 { 'Method Not Allowed' }
		406 { 'Not Acceptable' }
		407 { 'Proxy Authentication Required' }
		408 { 'Request Timeout' }
		409 { 'Conflict' }
		410 { 'Gone' }
		411 { 'Length Required' }
		412 { 'Precondition Failed' }
		413 { 'Payload Too Large' }
		414 { 'URI Too Long' }
		415 { 'Unsupported Media Type' }
		416 { 'Range Not Satisfiable' }
		417 { 'Expectation Failed' }
		418 { "I'm a teapot" }
		421 { 'Misdirected Request' }
		422 { 'Unprocessable Entity' }
		423 { 'Locked' }
		424 { 'Failed Dependency' }
		425 { 'Too Early' }
		426 { 'Upgrade Required' }
		428 { 'Precondition Required' }
		429 { 'Too Many Requests' }
		431 { 'Request Header Fields Too Large' }
		451 { 'Unavailable For Legal Reasons' }
		500 { 'Internal Server Error' }
		501 { 'Not Implemented' }
		502 { 'Bad Gateway' }
		503 { 'Service Unavailable' }
		504 { 'Gateway Timeout' }
		505 { 'HTTP Version Not Supported' }
		506 { 'Variant Also Negotiates' }
		507 { 'Insufficient Storage' }
		508 { 'Loop Detected' }
		510 { 'Not Extended' }
		511 { 'Network Authentication Required' }
		else { 'request failed' }
	}
}
