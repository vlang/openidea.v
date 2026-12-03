module dbconn

import dbsql
import sync.arc
import time

pub type DbDriver = dbsql.DbDriver

pub enum DbSslMode {
	disable
	prefer
	require
	verify_ca
	verify_full
}

pub enum DbTxMode {
	auto
	manual
}

pub enum DbColor {
	red
	orange
	yellow
	green
	blue
	violet
}

pub enum DbSnowflakeAuth {
	key_pair
	password
	token
	oauth
	browser
}

pub enum DbSshAuth {
	password
	key_pair
	open_ssh
}

pub enum DbDuckLakeKind {
	file
	secret
}

pub enum PgReadOnly {
	off
	session
	transaction
}

pub enum Cells {
	display
	text
}

pub enum ErrorKind {
	invalid_input
	permission_denied
	io
	protocol
	cancelled
	internal
	timed_out
	unavailable
}

pub struct DbError implements IError {
pub:
	kind    ErrorKind
	message string
}

pub fn (e DbError) msg() string { return e.message.clone() }

pub fn (e DbError) code() int { return int(e.kind) }

pub fn failure(kind ErrorKind, message string) IError {
	return DbError{ kind: kind, message: message }
}

pub enum NativeErrorKind {
	database
	pool_timed_out
	io
	tls
	protocol
	routing
	other
}

pub struct NativeError implements IError {
pub:
	kind          NativeErrorKind
	message       string
	database_code ?string
	rustls_inner  bool
	redirect_host string
	redirect_port u16
}

pub fn (e NativeError) msg() string { return e.message.clone() }

pub fn (e NativeError) code() int { return int(e.kind) }

pub struct DbOptions implements IClone {
pub mut:
	transaction          DbTxMode
	keep_alive_secs      ?u32
	auto_disconnect_secs ?u32
	single_database      bool
	default_schema       string
	time_zone            string
	startup_script       string
}

pub struct DbProperty implements IClone {
pub:
	name  string
	value string
}

pub struct DataSource implements IClone {
pub mut:
	driver           DbDriver
	host             string = 'localhost'
	port             ?u16
	database         string
	user             string
	file             ?string
	ssl              DbSslMode = .prefer
	read_only        bool
	save_password    bool
	ssh              ?DbSsh
	external_tunnel  ?DbExternalTunnel
	color            ?DbColor
	comment          string
	global           bool
	plugin_owner     ?string
	plugin_source_id ?string
	introspection    DbIntrospection
	vendor           string
	ssl_ca_file      string
	ssl_cert_file    string
	ssl_key_file     string
	options          DbOptions
	properties       []DbProperty
	id               string
	name             string
	jdbc_driver      string
	url              string
	url_only         bool
	snowflake        ?SnowflakeConfig
	duck_lake        ?DuckLakeConfig
}

pub struct ResultColumn implements IClone {
pub:
	name      string
	type_name string
}

pub struct Cell implements IClone {
pub mut:
	text    string
	is_null bool = true
}

pub fn text_cell(text string) Cell { return Cell{ text: text, is_null: false } }

pub fn null_cell() Cell { return Cell{} }

pub struct QueryResult implements IClone {
pub mut:
	statement    string
	columns      []ResultColumn
	rows         [][]Cell
	affected     ?f64
	has_more     bool
	elapsed_ms   f64
	execution_ms f64
	truncated    []TruncatedCell
}

pub struct TruncatedCell {
pub:
	row    u32
	column u32
	length u32
	hash   u32
}

pub struct Context implements IClone {
pub mut:
	default_value ?string
	current       ?string
	known         bool = true
}

pub fn new_context(default_value ?string) Context {
	return Context{ default_value: optional_text(default_value), current: default_value }
}

pub fn (mut c Context) set_current(current ?string) { c.current = current }

pub fn (c &Context) wanted(driver DbDriver, schema ?string) ?string {
	if s := schema {
		if s != '' {
			if statement := dbsql.use_schema(driver, s.clone()) { return statement.clone() }
		}
	}
	return optional_text(c.default_value)
}

pub struct CancellationToken implements IClone, Drop {
	flag arc.Atomic[bool]
pub:
	deadline_ns i64
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ flag: arc.new_atomic(false) }
}

pub fn (c &CancellationToken) clone() CancellationToken {
	return CancellationToken{ flag: c.flag.clone(), deadline_ns: c.deadline_ns }
}

pub fn (c &CancellationToken) is_cancelled() bool { return c.flag.load() }

pub fn (c &CancellationToken) cancel() { c.flag.store(true) }

pub fn (mut c CancellationToken) drop() { c.flag.drop() }

pub struct Parameter implements IClone {
pub:
	name  string
	value string
}

pub struct Setup implements IClone {
pub mut:
	params           []Parameter
	statements       []string
	application_name ?string
	charset          ?string
	collation        ?string
	statement_cache  ?u64
	connect_timeout  ?u64
}

pub struct SqlServerConfig implements IClone {
pub mut:
	host                string
	port                u16 = 1433
	database            string
	user                string
	password            string
	encryption_required bool = true
	trust_certificate   bool
}

pub struct ConnectOptions implements IClone {
pub mut:
	source                 DataSource
	password               ?string
	root                   ?string
	setup                  Setup
	host                   string
	port                   u16
	file                   string
	ssl                    DbSslMode
	ssl_ca_file            ?string
	ssl_cert_file          ?string
	ssl_key_file           ?string
	application_name       string = 'OpenIDEA'
	charset                ?string
	collation              ?string
	statement_cache        ?u64
	timeout_secs           u64 = 30
	params                 []Parameter
	init                   []string
	read_only              PgReadOnly
	local_settings         []string
	pipes_as_concat        bool = true
	no_engine_substitution bool = true
	deprecate_eof          bool = true
	time_zone              ?string
	create_if_missing      bool
	sqlserver              SqlServerConfig
}

pub struct RawCell implements IClone {
pub:
	is_null         bool
	type_name       string
	text_compatible bool
	text_value      ?string
	bytes           []u8
	bytes_valid     bool
	inaccessible    bool
	// SQL Server's typed values are decoded at the native boundary and formatted
	// by tiberius_cell, preserving exact decimal digits and temporal precision.
	tds []TdsCell
}

pub struct RawRow implements IClone {
pub:
	columns []ResultColumn
	cells   []RawCell
}

pub enum StreamItemKind {
	end
	row
	done
}

pub struct StreamItem implements IClone {
pub:
	kind     StreamItemKind
	row      RawRow
	affected u64
}

pub struct StreamOpen implements IClone {
pub:
	handle  u64
	columns []ResultColumn
}

pub struct Reader {
pub mut:
	columns     []ResultColumn
	carry       []RawRow
	rows_pulled u64
}

pub fn new_reader() Reader { return Reader{} }

pub struct Fetched implements IClone {
pub mut:
	columns  []ResultColumn
	rows     [][]Cell
	affected ?u64
	has_more bool
	first_ns ?i64
}

pub enum TdsKind {
	u8_value
	i16_value
	i32_value
	i64_value
	f32_value
	f64_value
	bit
	text
	guid
	binary
	numeric
	xml
	date
	time
	datetime
	small_datetime
	datetime2
	datetime_offset
}

pub struct TdsCell implements IClone {
pub:
	kind           TdsKind
	is_null        bool
	integer        i64
	float          f64
	boolean        bool
	text           string
	bytes          []u8
	scale          u8
	days           i64
	increments     u64
	offset_minutes i16
	money          bool
}

pub struct EditStatement implements IClone {
pub:
	statement  string
	expect_one bool
}

pub struct WorkspaceInputRequest implements IClone {
pub:
	payload string
}

pub struct WorkspaceInput implements IClone {
pub:
	payload string
}

pub struct Startup implements IClone {
pub:
	statements []string
	settings   []string
}

pub struct SnowflakeConfig implements IClone {
pub:
	warehouse        string
	role             string
	auth             DbSnowflakeAuth
	private_key_file string
}

pub struct DuckLakeConfig implements IClone {
pub:
	kind      DbDuckLakeKind
	value     string
	data_path ?string
}

pub struct OptionalString implements IClone {
pub:
	value ?string
}

fn optional_text(value ?string) ?string {
	if v := value { return v.clone() }
	return none
}

struct BackendIdentity {
mut:
	value ?string
}

pub fn (c &CancellationToken) with_deadline(deadline_ns i64) CancellationToken {
	return CancellationToken{
		flag:        c.flag.clone()
		deadline_ns: if c.deadline_ns > 0 && c.deadline_ns < deadline_ns {
			c.deadline_ns
		} else {
			deadline_ns
		}
	}
}

pub fn (c &CancellationToken) is_expired() bool {
	return c.deadline_ns > 0 && time.sys_mono_now() >= c.deadline_ns
}

pub fn (c &CancellationToken) check() ! {
	if c.is_cancelled() { return failure(.cancelled, 'cancelled') }
	if c.is_expired() { return failure(.timed_out, 'Workspace PostgreSQL source read timed out') }
}

pub fn (c &CancellationToken) remaining_ns(max_seconds u64) i64 {
	maximum := i64(max_seconds) * 1000000000
	if c.deadline_ns == 0 { return maximum }
	remaining := c.deadline_ns - time.sys_mono_now()
	return if remaining <= 0 {
		i64(0)
	} else if remaining < maximum {
		remaining
	} else {
		maximum
	}
}

pub struct Acquired implements IClone {
pub:
	handle  u64
	context Context
}

fn new_deadline_token(seconds u64) CancellationToken {
	mut base := new_cancellation_token()
	result := base.with_deadline(time.sys_mono_now() + i64(seconds) * 1000000000)
	base.drop()
	return result
}

pub struct DbSsh implements IClone {
pub:
	enabled     bool
	config      string
	host        string
	port        ?u16
	user        string
	auth        DbSshAuth = .open_ssh
	key_file    string
	save_secret bool
}

pub struct DbExternalTunnel implements IClone {
pub:
	executable string
	arguments  []string
}

pub struct DbSchemaSelection implements IClone {
pub:
	all   bool
	names []string
}

pub struct DbIntrospection implements IClone {
pub:
	all_databases       bool = true
	databases           []string
	all_schemas         bool = true
	schemas             []string
	schemas_by_database map[string]DbSchemaSelection
	show_system         bool
	show_templates      bool
	object_filter       string
}
