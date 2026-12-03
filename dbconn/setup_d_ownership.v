module dbconn

import os
import strconv

pub const pg_read_only_hint = 'Read-only requires the pooler to track default_transaction_read_only for each client. For PgBouncer, check track_extra_parameters.'
pub const max_connections = 4

pub fn postgres_read_only_hint(read_only bool, code ?string, message &string) ?string {
	if !read_only || (code or { '' }) != '08P01' { return none }
	if *message in [
		'unsupported startup parameter in options: default_transaction_read_only',
		'unsupported startup parameter: default_transaction_read_only',
	] {
		return pg_read_only_hint
	}
	if *message == 'unsupported startup parameter: options' {
		return 'This endpoint rejects PostgreSQL startup options. Use an endpoint that supports and tracks default_transaction_read_only for each client.'
	}
	return none
}

pub fn postgres_connect_error(e IError, read_only bool) IError {
	if e is NativeError {
		if hint := postgres_read_only_hint(read_only, optional_text(e.database_code), &e.message) {
			converted := db_err(NativeError{ kind: e.kind, message: e.message.clone(), database_code: optional_text(e.database_code), rustls_inner: e.rustls_inner })
			return failure(error_kind(&converted), converted.msg() + '. ' + hint)
		}
	}
	return db_err(e)
}

pub fn legacy_eof(e &IError) bool {
	if e is NativeError {
		return e.kind == .protocol && e.message.starts_with('OK_Packet too short')
	}
	return false
}

pub fn tls_failed(e &IError) bool {
	if e is NativeError { return e.kind == .tls || (e.kind == .io && e.rustls_inner) }
	return false
}

fn error_kind(e &IError) ErrorKind {
	if e is DbError { return e.kind }
	return .io
}

pub fn db_err(e IError) IError {
	if e is NativeError {
		match e.kind {
			.database {
				code := e.database_code or { '' }
				auth := code in ['28P01', '28000', '1045']
				return failure(if auth { .permission_denied } else { .invalid_input }, if code != '' {
					'[${code}] ${e.message}'
				} else {
					e.message.clone()
				})
			}
			.pool_timed_out { return failure(.io, 'timed out connecting to the database') }
			.io, .tls { return failure(.io, e.message.clone()) }
			else { return failure(.protocol, e.message.clone()) }
		}
	}
	return e
}

pub fn mssql_err(e IError) IError {
	if e is NativeError {
		if e.kind == .database {
			code := e.database_code or { '' }
			return failure(if code in ['18452', '18456', '18470'] {
				.permission_denied
			} else {
				.invalid_input
			}, '[${code}] ${e.message}')
		}
	}
	return db_err(e)
}

pub fn mssql_pool_err(e IError) IError { return mssql_err(e) }

pub fn apply_sqlserver_ssl(mut config SqlServerConfig, ssl DbSslMode) {
	match ssl {
		.disable { config.encryption_required = false }
		.prefer { config.trust_certificate = true }
		else {}
	}
}

pub fn file_setting(path &string, s &Services) !OptionalString {
	trimmed := path.trim_space()
	if trimmed == '' { return OptionalString{} }
	d := s.deps()
	expanded := d.expand_path(&d.context, &trimmed)!
	return OptionalString{ value: expanded.clone() }
}

pub fn is_identifier(name &string) bool {
	if name.len == 0 || !((*name)[0].is_letter() || (*name)[0] == `_`) { return false }
	for c in name.bytes() {
		if !(c.is_letter() || c.is_digit() || c == `_` || c == `.`) { return false }
	}
	return true
}

pub fn mysql_mode_flags(vendor &string) (bool, bool) {
	return *vendor != 'starrocks', *vendor != 'starrocks'
}

pub fn mysql_value(value &string) string {
	keyword := value.to_upper() in ['ON', 'OFF', 'TRUE', 'FALSE', 'DEFAULT']
	numeric := if _ := strconv.atof64(value.clone()) {
		value.trim_space() == *value && value.len > 0
	} else {
		false
	}
	if keyword || numeric { return value.clone() }
	return "'" + value.replace('\\', '\\\\').replace("'", "''") + "'"
}

fn whole_number(name &string, value &string) !u64 {
	if value.len == 0 {
		return failure(.invalid_input, '${*name} must be a whole number: ${*value}')
	}
	digits := if value.starts_with('+') { (*value)[1..].clone() } else { value.clone() }
	if digits.len == 0 {
		return failure(.invalid_input, '${*name} must be a whole number: ${*value}')
	}
	for c in digits.bytes() {
		if !c.is_digit() {
			return failure(.invalid_input, '${*name} must be a whole number: ${*value}')
		}
	}
	return strconv.parse_uint(digits, 10, 64) or { return failure(.invalid_input, '${*name} must be a whole number: ${*value}') }
}

pub fn setup_of(source &DataSource) !Setup {
	mut s := services(Dependencies{})
	defer { s.drop() }
	return setup_with_services(source, &s)
}

pub fn setup_with_services(source &DataSource, services &Services) !Setup {
	mut s := Setup{}
	o := &source.options
	match source.driver {
		.postgres {
			if source.read_only { s.params << Parameter{'default_transaction_read_only', 'on'} }
			if o.default_schema.trim_space() != '' {
				s.params << Parameter{'search_path', o.default_schema.trim_space()}
			}
			if o.time_zone.trim_space() != '' {
				s.params << Parameter{'TimeZone', o.time_zone.trim_space()}
			}
		}
		.mysql {
			if source.read_only { s.statements << 'SET SESSION TRANSACTION READ ONLY' }
		}
		.oracle {
			schema := o.default_schema.trim_space()
			if schema != '' {
				if !is_identifier(&schema) {
					return failure(.invalid_input, 'invalid schema name: ${schema}')
				}
				s.statements << 'ALTER SESSION SET CURRENT_SCHEMA = ${schema}'
			}
			tz := o.time_zone.trim_space()
			if tz != '' { s.statements << 'ALTER SESSION SET TIME_ZONE = ' + mysql_value(&tz) }
		}
		else {}
	}
	for property in source.properties {
		value := property.value.trim_space()
		name := property.name.trim_space().replace('-', '_')
		if name == '' { continue }
		if !is_identifier(&name) {
			return failure(.invalid_input, 'invalid driver property name: ' + property.name.trim_space())
		}
		low := name.to_lower()
		if low == 'statement_cache_capacity' {
			if source.driver == .clickhouse {
				return failure(.invalid_input, 'ClickHouse HTTP does not support statement caching')
			}
			s.statement_cache = whole_number(&name, &value)!
		} else if low == 'connect_timeout' {
			number := whole_number(&name, &value)!
			if number == 0 {
				return failure(.invalid_input, 'connect_timeout must be greater than zero')
			}
			s.connect_timeout = number
		} else if source.driver == .postgres && low == 'application_name' {
			s.application_name = value.clone()
		} else if source.driver == .mysql && low == 'charset' {
			s.charset = value.clone()
		} else if source.driver == .mysql && low == 'collation' {
			s.collation = value.clone()
		} else if source.driver == .mysql {
			s.statements << 'SET SESSION ${name} = ' + mysql_value(&value)
		} else if source.driver == .oracle {
			s.statements << 'ALTER SESSION SET ${name} = ' + mysql_value(&value)
		} else {
			s.params << Parameter{name.clone(), value.clone()}
		}
	}
	tz := o.time_zone.trim_space()
	if source.driver == .clickhouse && tz != '' {
		s.params << Parameter{'session_timezone', tz.clone()}
	}
	if source.driver == .snowflake && tz != '' { s.params << Parameter{'TIMEZONE', tz.clone()} }
	script := o.startup_script.trim_space()
	if script != '' {
		d := services.deps()
		statements := d.split(&d.context, &script, source.driver)!
		s.statements << statements
	}
	return s.clone()
}

fn connection_options(source &DataSource, password ?string, root ?string, setup &Setup, s &Services) !ConnectOptions {
	default_port := match source.driver {
		.postgres { u16(5432) }
		.mysql { u16(3306) }
		.sql_server { u16(1433) }
		else { u16(0) }
	}
	mut result := ConnectOptions{
		source:           source.clone()
		password:         optional_text(password)
		root:             optional_text(root)
		setup:            setup.clone()
		host:             source.host.clone()
		port:             source.port or { default_port }
		ssl:              source.ssl
		timeout_secs:     setup.connect_timeout or { 30 }
		params:           setup.params.clone()
		init:             setup.statements.clone()
		statement_cache:  setup.statement_cache
		application_name: setup.application_name or { 'OpenIDEA' }
		charset:          optional_text(setup.charset)
		collation:        optional_text(setup.collation)
		read_only:        if source.driver == .postgres && source.read_only {
			.session
		} else {
			.off
		}
	}
	if source.driver in [.postgres, .mysql] {
		ssl_ca_file := file_setting(&source.ssl_ca_file, s)!
		result.ssl_ca_file = optional_text(ssl_ca_file.value)
		ssl_cert_file := file_setting(&source.ssl_cert_file, s)!
		result.ssl_cert_file = optional_text(ssl_cert_file.value)
		ssl_key_file := file_setting(&source.ssl_key_file, s)!
		result.ssl_key_file = optional_text(ssl_key_file.value)
	}
	if source.driver == .sqlite {
		file := source.file or { return failure(.invalid_input, 'no database file') }
		result.file = if r := root {
			if os.is_abs_path(file) { file.clone() } else { os.join_path(r, file) }
		} else {
			file.clone()
		}
	}
	if source.driver == .mysql {
		a, b := mysql_mode_flags(&source.vendor)
		result.pipes_as_concat = a
		result.no_engine_substitution = b
		tz := source.options.time_zone.trim_space()
		if tz != '' { result.time_zone = tz.clone() }
	}
	if source.driver == .sql_server {
		mut config := SqlServerConfig{ host: source.host.clone(), port: source.port or { 1433 }, database: source.database.clone(), user: source.user.clone(), password: password or { '' } }
		apply_sqlserver_ssl(mut config, source.ssl)
		result.sqlserver = config
	}
	return result
}
