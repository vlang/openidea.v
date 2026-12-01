module dbmanager

import sync.arc

// Wire records belonging to the imported source/conn/catalog/plan engines.
// They carry owned snapshots across the typed dependency boundary.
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

pub struct DbOptions implements IClone {
pub mut:
	transaction          DbTxMode
	default_schema       string
	time_zone            string
	startup_script       string
	keep_alive_secs      ?u32
	auto_disconnect_secs ?u32
	single_database      bool
}

pub struct DbSchemaSelection implements IClone {
pub mut:
	all   bool
	names []string
}

pub struct DbIntrospection implements IClone {
pub mut:
	all_databases       bool = true
	databases           []string
	all_schemas         bool = true
	schemas             []string
	schemas_by_database map[string]DbSchemaSelection
	show_system         bool
	show_templates      bool
	object_filter       string
}

pub struct DbProperty implements IClone {
pub:
	name  string
	value string
}

pub struct DbSnowflake implements IClone {
pub mut:
	warehouse        string
	role             string
	auth             DbSnowflakeAuth
	private_key_file string
}

pub struct DbSsh implements IClone {
pub mut:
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
pub mut:
	executable string
	arguments  []string
}

pub struct DbDuckLake implements IClone {
pub:
	kind      DbDuckLakeKind
	value     string
	data_path ?string
}

pub struct DataSource implements IClone {
pub mut:
	id               string
	name             string
	driver           DbDriver
	jdbc_driver      string
	host             string = 'localhost'
	port             ?u16
	database         string
	user             string
	file             ?string
	ssl              DbSslMode = .prefer
	save_password    bool
	read_only        bool
	ssh              ?DbSsh
	external_tunnel  ?DbExternalTunnel
	vendor           string
	color            ?DbColor
	comment          string
	url_only         bool
	url              string
	ssl_ca_file      string
	ssl_cert_file    string
	ssl_key_file     string
	options          DbOptions
	introspection    DbIntrospection
	properties       []DbProperty
	snowflake        ?DbSnowflake
	duck_lake        ?DbDuckLake
	global           bool
	plugin_owner     ?string
	plugin_source_id ?string
}

pub struct DbSourceFolder implements IClone {
pub mut:
	id      string
	name    string
	parent  ?string
	order   int
	sources []string
}

pub enum VisibilityKind {
	databases
	schemas
	database_schemas
}

pub struct DbVisibilityChange implements IClone {
pub:
	kind      VisibilityKind
	database  string
	selection ?DbSchemaSelection
}

pub struct Cell implements IClone {
pub:
	text    string
	is_null bool = true
}

pub fn cell(text string) Cell { return Cell{ text: text, is_null: false } }

pub fn null_cell() Cell { return Cell{} }

pub struct ResultColumn implements IClone {
pub:
	name      string
	type_name string
}

pub struct TruncatedCell {
pub:
	row    u32
	column u32
	length u32
	hash   u32
}

pub struct QueryResult implements IClone {
pub mut:
	statement    string
	columns      []ResultColumn
	rows         [][]Cell
	affected     ?f64
	elapsed_ms   f64
	execution_ms f64
	has_more     bool
	truncated    []TruncatedCell
}

pub struct CatalogSchema implements IClone {
pub:
	name   string
	tables []TableInfo
}

pub struct CatalogDatabase implements IClone {
pub:
	name    string
	read_at f64
	schemas []CatalogSchema
}

pub struct SourceCatalog implements IClone {
pub:
	databases []CatalogDatabase
}

pub struct OptionalCatalog implements IClone {
pub:
	value ?SourceCatalog
}

pub struct HistoryEntry implements IClone {
pub:
	text string
	time f64
}

pub struct PlanProperty implements IClone {
pub:
	name  string
	value string
}

pub struct PlanNode implements IClone {
pub:
	parent     ?u32
	operation  string
	params     string
	properties []PlanProperty
}

pub struct SqlStatement implements IClone {
pub:
	text string
}

pub struct ConsoleId implements IClone {
pub:
	window          string
	path            string
	expected_manual ?bool
}

// Source ConsoleId borrows two strings. The native boundary borrows its inputs
// and snapshots them, so worker/cursor retention never extends a borrowed view.
pub fn new_console(window &string, path &string) ConsoleId {
	return ConsoleId{ window: window.clone(), path: path.clone() }
}

pub fn (c &ConsoleId) expecting_manual(manual ?bool) ConsoleId {
	return ConsoleId{ window: c.window.clone(), path: c.path.clone(), expected_manual: manual }
}

pub struct CancellationToken implements IClone, Drop {
	flag arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ flag: arc.new_atomic(false) }
}

pub fn (c &CancellationToken) clone() CancellationToken {
	return CancellationToken{ flag: c.flag.clone() }
}

pub fn (c &CancellationToken) is_cancelled() bool { return c.flag.load() }

pub fn (c &CancellationToken) cancel() { c.flag.store(true) }

pub fn (mut c CancellationToken) drop() { c.flag.drop() }

pub enum ErrorKind {
	invalid_input
	not_found
	permission_denied
	cancelled
	io
	internal
	unavailable
	out_of_sync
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

fn error_kind(e IError) ErrorKind {
	if e is DbError { return e.kind }
	return .io
}

pub enum RouteUse {
	normal
	test
	reviewed_external_test
}

pub struct PoolSpec implements IClone {
pub:
	handle                u64
	driver                DbDriver
	version               string
	identifier_quote      string = '"'
	database_ident        ?string
	transaction_read_only bool
	keeps_cursors         bool
	target                DataSource
}

pub enum QueryKind {
	rows
	execute
	jdbc_console
	clickhouse_console
	held
	cursor_start
	cursor_resume
	manual
	jdbc_page
	snowflake_session
}

pub struct QueryRequest implements IClone {
pub:
	kind      QueryKind
	statement string
	skip      u64
	max_rows  u64
	schema    ?string
	console   ?ConsoleId
	session   u64
	held      u64
	protected bool
}

pub struct OptionalQuery implements IClone {
pub:
	available bool
	result    QueryResult
}

pub struct EditStatement implements IClone {
pub:
	sql         string
	exactly_one bool
}

pub enum CursorOperation {
	release
	release_target
}

pub struct CursorRequest implements IClone {
pub:
	kind      CursorOperation
	target    string
	statement string
	schema    ?string
	console   ?ConsoleId
}

pub enum SessionOperation {
	create
	rollback_release
	finish
	enable_console
	release_console
	get_console
}

pub struct SessionRequest implements IClone {
pub:
	kind    SessionOperation
	target  string
	session u64
	pool    u64
	console ?ConsoleId
	commit  bool
}

pub struct SessionReply {
pub:
	session u64
	present bool
	created bool
}

pub struct SshConfig implements IClone {
pub:
	label       string
	save_secret bool
}

pub struct SshSession implements IClone {
pub:
	handle u64
	label  string
}

pub struct Endpoint implements IClone {
pub:
	target DataSource
	route  u64
}

pub struct DbToolJob implements IClone {
pub:
	program string
	driver  DbDriver
	input   ?string
	payload string
}

pub struct ToolLine implements IClone {
pub:
	text   string
	stderr bool
}

pub struct PreparedTool implements IClone {
pub mut:
	args  []string
	env   []DbProperty
	input ?string
}

pub interface OutputSink {
	output(lines []ToolLine)
}

pub struct SourcesWatch implements Drop {
	services arc.Arc[DependencyCell]
	handle   u64
}

pub fn (mut w SourcesWatch) drop() {
	w.services.get().value.watch_stop(&w.services.get().value.context, w.handle)
	w.services.drop()
}

pub interface ChangeSink {
	changed()
}
