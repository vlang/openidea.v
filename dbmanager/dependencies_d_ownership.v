module dbmanager

pub interface BackendContext {
	description() string
}

pub struct MissingBackendContext {}

pub fn (_ MissingBackendContext) description() string { return 'untranslated database engines' }

pub struct StoreScope implements IClone {
pub:
	path   string
	root   string
	global bool
}

pub struct TextSelection implements IClone {
pub:
	all   bool
	texts []string
}

pub struct ToolExit {
pub:
	code ?int
}

pub struct Dependencies {
pub:
	context               BackendContext = MissingBackendContext{}
	load_sources          fn (&BackendContext, &StoreScope) ![]DataSource    = missing_load_sources
	save_sources          fn (&BackendContext, &StoreScope, &[]DataSource) ! = missing_save_sources
	load_folders          fn (&BackendContext, &string) ![]DbSourceFolder    = missing_load_folders
	save_folders          fn (&BackendContext, &string, &[]DbSourceFolder) ! = missing_save_folders
	resolve_source        fn (&BackendContext, &DataSource) !DataSource      = missing_resolve_source
	validate_source       fn (&BackendContext, &DataSource) !                = missing_validate_source
	url_password          fn (&BackendContext, &DataSource) ?string          = missing_url_password
	visibility            fn (&BackendContext, &DbIntrospection, &[]string, &DbVisibilityChange) !DbIntrospection = missing_visibility
	secret_get            fn (&BackendContext, &StoreScope, &string) ?string                      = missing_secret_get
	secret_set            fn (&BackendContext, &StoreScope, &string, &string) !                   = missing_secret_set
	secret_delete         fn (&BackendContext, &StoreScope, &string)                              = missing_secret_delete
	history_add           fn (&BackendContext, &StoreScope, &string, &HistoryEntry) !             = missing_history_add
	history_list          fn (&BackendContext, &StoreScope, &string) ![]HistoryEntry              = missing_history_list
	history_remove        fn (&BackendContext, &StoreScope, &string, &TextSelection) !            = missing_history_remove
	catalog_put           fn (&BackendContext, &StoreScope, &string, &string, &[]CatalogSchema) ! = missing_catalog_put
	catalog_load          fn (&BackendContext, &StoreScope, &string) !OptionalCatalog             = missing_catalog_load
	catalog_retain        fn (&BackendContext, &StoreScope, &string, &[]string) !                 = missing_catalog_retain
	catalog_forget        fn (&BackendContext, &StoreScope, &string)                      = missing_catalog_forget
	external_approval     fn (&BackendContext, &StoreScope, &DataSource, bool) !          = missing_external_approval
	jdbc_approval         fn (&BackendContext, &StoreScope, &DataSource, bool) !          = missing_jdbc_approval
	watch_start           fn (&BackendContext, &StoreScope, &StoreScope, ChangeSink) !u64 = missing_watch_start
	watch_stop            fn (&BackendContext, u64) = missing_watch_stop
	connection            fn (&BackendContext, &string, &DataSource, ?string) !PoolSpec = missing_connection
	open_pool             fn (&BackendContext, &DataSource, ?string, bool) !PoolSpec    = missing_open_pool
	disconnect            fn (&BackendContext, &string, bool)                                                  = missing_disconnect
	pool_release          fn (&BackendContext, u64)                                                            = missing_pool_release
	pool_close            fn (&BackendContext, u64) !                                                          = missing_pool_close
	pool_closed           fn (&BackendContext, u64) bool                                                       = missing_pool_closed
	pool_ping             fn (&BackendContext, u64) !                                                          = missing_pool_ping
	rows                  fn (&BackendContext, u64, &string, u64) ![][]Cell                                    = missing_rows
	metadata              fn (&BackendContext, u64, &[]string) ![][]Cell                                       = missing_metadata
	query                 fn (&BackendContext, u64, &QueryRequest, &CancellationToken) !QueryResult            = missing_query
	resume                fn (&BackendContext, u64, &string, &QueryRequest, &CancellationToken) !OptionalQuery = missing_resume
	cursor                fn (&BackendContext, &CursorRequest)                           = missing_cursor
	acquire               fn (&BackendContext, u64) !u64                                 = missing_acquire
	apply_context         fn (&BackendContext, u64, ?string) !                           = missing_apply_context
	held_release          fn (&BackendContext, u64, bool)                                = missing_held_release
	transaction           fn (&BackendContext, u64, &[]EditStatement) !u64               = missing_transaction
	session               fn (&BackendContext, &SessionRequest) !SessionReply            = missing_session
	validate_pg_read_only fn (&BackendContext, &string) !                                = missing_validate_pg_read_only
	cursor_statement      fn (&BackendContext, &string) bool                             = missing_cursor_statement
	endpoint              fn (&BackendContext, &DataSource, ?string, RouteUse) !Endpoint = missing_endpoint
	endpoint_release      fn (&BackendContext, u64)                                  = missing_endpoint_release
	external_config       fn (&BackendContext, &DataSource, bool) !                  = missing_external_config
	connection_error      fn (&BackendContext, &DbError, &DataSource) DbError        = missing_connection_error
	ssh_config            fn (&BackendContext, &string) !SshConfig                   = missing_ssh_config
	ssh_set_secret        fn (&BackendContext, &string, ?string, bool) !             = missing_ssh_set_secret
	ssh_trust             fn (&BackendContext, &string) !                            = missing_ssh_trust
	ssh_connect           fn (&BackendContext, &string, &DbSsh, ?string) !SshSession = missing_ssh_connect
	ssh_session           fn (&BackendContext, &string) !SshSession                  = missing_ssh_session
	ssh_release           fn (&BackendContext, u64)                 = missing_ssh_release
	tunnel_test           fn (&BackendContext, u64, &string, u16) ! = missing_tunnel_test
	sso_key               fn (&BackendContext, &DataSource) ?string = missing_sso_key
	sso_token             fn (&BackendContext, &string) ?string     = missing_sso_token
	sso_seed              fn (&BackendContext, &string, &string)    = missing_sso_seed
	tool_prepare          fn (&BackendContext, &DbToolJob, &string, &DataSource, ?string) !PreparedTool           = missing_tool_prepare
	tool_run              fn (&BackendContext, &string, &PreparedTool, &CancellationToken, &OutputSink) !ToolExit = missing_tool_run
	tool_command_line     fn (&BackendContext, &string, &PreparedTool, &DbToolJob) !string                        = missing_tool_command_line
	snowflake_catalog     fn (&BackendContext, u64, &string) ![]CatalogSchema                 = missing_snowflake_catalog
	snowflake_session     fn (&BackendContext, u64) !SessionContext                           = missing_snowflake_session
	snowflake_schemas     fn (&BackendContext, u64, bool) ![]string                           = missing_snowflake_schemas
	snowflake_tables      fn (&BackendContext, u64, &string) ![]TableInfo                     = missing_snowflake_tables
	snowflake_details     fn (&BackendContext, u64, &string, &string) !TableDetails           = missing_snowflake_details
	snowflake_objects     fn (&BackendContext, u64, &string) !SchemaObjects                   = missing_snowflake_objects
	snowflake_ddl         fn (&BackendContext, u64, &string, DbObjectKind, &string) ![]string = missing_snowflake_ddl
	snowflake_completion  fn (&BackendContext, u64) ![]CompletionTable                        = missing_snowflake_completion
	jdbc_completion       fn (&BackendContext, u64, &string) !CompletionModel                 = missing_jdbc_completion
	plan_explain          fn (&BackendContext, DbDriver, &string) !string                     = missing_plan_explain
	plan_parse            fn (&BackendContext, DbDriver, &QueryResult, bool) ![]PlanNode      = missing_plan_parse
	oracle_plan_query     fn (&BackendContext, &string, bool) !string                         = missing_oracle_plan_query
}

struct DependencyCell {
	value Dependencies
}

fn missing_load_sources(_ &BackendContext, _ &StoreScope) ![]DataSource {
	return failure(.unavailable, 'native database dependency load_sources is not translated yet')
}

fn missing_save_sources(_ &BackendContext, _ &StoreScope, _ &[]DataSource) ! {
	return failure(.unavailable, 'native database dependency save_sources is not translated yet')
}

fn missing_load_folders(_ &BackendContext, _ &string) ![]DbSourceFolder {
	return failure(.unavailable, 'native database dependency load_folders is not translated yet')
}

fn missing_save_folders(_ &BackendContext, _ &string, _ &[]DbSourceFolder) ! {
	return failure(.unavailable, 'native database dependency save_folders is not translated yet')
}

fn missing_resolve_source(_ &BackendContext, _ &DataSource) !DataSource {
	return failure(.unavailable, 'native database dependency resolve_source is not translated yet')
}

fn missing_validate_source(_ &BackendContext, _ &DataSource) ! {
	return failure(.unavailable, 'native database dependency validate_source is not translated yet')
}

fn missing_url_password(_ &BackendContext, _ &DataSource) ?string {
	return none
}

fn missing_visibility(_ &BackendContext, _ &DbIntrospection, _ &[]string, _ &DbVisibilityChange) !DbIntrospection {
	return failure(.unavailable, 'native database dependency visibility is not translated yet')
}

fn missing_secret_get(_ &BackendContext, _ &StoreScope, _ &string) ?string {
	return none
}

fn missing_secret_set(_ &BackendContext, _ &StoreScope, _ &string, _ &string) ! {
	return failure(.unavailable, 'native database dependency secret_set is not translated yet')
}

fn missing_secret_delete(_ &BackendContext, _ &StoreScope, _ &string) {
}

fn missing_history_add(_ &BackendContext, _ &StoreScope, _ &string, _ &HistoryEntry) ! {
	return failure(.unavailable, 'native database dependency history_add is not translated yet')
}

fn missing_history_list(_ &BackendContext, _ &StoreScope, _ &string) ![]HistoryEntry {
	return failure(.unavailable, 'native database dependency history_list is not translated yet')
}

fn missing_history_remove(_ &BackendContext, _ &StoreScope, _ &string, _ &TextSelection) ! {
	return failure(.unavailable, 'native database dependency history_remove is not translated yet')
}

fn missing_catalog_put(_ &BackendContext, _ &StoreScope, _ &string, _ &string, _ &[]CatalogSchema) ! {
	return failure(.unavailable, 'native database dependency catalog_put is not translated yet')
}

fn missing_catalog_load(_ &BackendContext, _ &StoreScope, _ &string) !OptionalCatalog {
	return failure(.unavailable, 'native database dependency catalog_load is not translated yet')
}

fn missing_catalog_retain(_ &BackendContext, _ &StoreScope, _ &string, _ &[]string) ! {
	return failure(.unavailable, 'native database dependency catalog_retain is not translated yet')
}

fn missing_catalog_forget(_ &BackendContext, _ &StoreScope, _ &string) {
}

fn missing_external_approval(_ &BackendContext, _ &StoreScope, _ &DataSource, _ bool) ! {
	return failure(.unavailable, 'native database dependency external_approval is not translated yet')
}

fn missing_jdbc_approval(_ &BackendContext, _ &StoreScope, _ &DataSource, _ bool) ! {
	return failure(.unavailable, 'native database dependency jdbc_approval is not translated yet')
}

fn missing_watch_start(_ &BackendContext, _ &StoreScope, _ &StoreScope, _ ChangeSink) !u64 {
	return failure(.unavailable, 'native database dependency watch_start is not translated yet')
}

fn missing_watch_stop(_ &BackendContext, _ u64) {
}

fn missing_connection(_ &BackendContext, _ &string, _ &DataSource, _ ?string) !PoolSpec {
	return failure(.unavailable, 'native database dependency connection is not translated yet')
}

fn missing_open_pool(_ &BackendContext, _ &DataSource, _ ?string, _ bool) !PoolSpec {
	return failure(.unavailable, 'native database dependency open_pool is not translated yet')
}

fn missing_disconnect(_ &BackendContext, _ &string, _ bool) {
}

fn missing_pool_release(_ &BackendContext, _ u64) {
}

fn missing_pool_close(_ &BackendContext, _ u64) ! {
	return failure(.unavailable, 'native database dependency pool_close is not translated yet')
}

fn missing_pool_closed(_ &BackendContext, _ u64) bool {
	return true
}

fn missing_pool_ping(_ &BackendContext, _ u64) ! {
	return failure(.unavailable, 'native database dependency pool_ping is not translated yet')
}

fn missing_rows(_ &BackendContext, _ u64, _ &string, _ u64) ![][]Cell {
	return failure(.unavailable, 'native database dependency rows is not translated yet')
}

fn missing_metadata(_ &BackendContext, _ u64, _ &[]string) ![][]Cell {
	return failure(.unavailable, 'native database dependency metadata is not translated yet')
}

fn missing_query(_ &BackendContext, _ u64, _ &QueryRequest, _ &CancellationToken) !QueryResult {
	return failure(.unavailable, 'native database dependency query is not translated yet')
}

fn missing_resume(_ &BackendContext, _ u64, _ &string, _ &QueryRequest, _ &CancellationToken) !OptionalQuery {
	return failure(.unavailable, 'native database dependency resume is not translated yet')
}

fn missing_cursor(_ &BackendContext, _ &CursorRequest) {
}

fn missing_acquire(_ &BackendContext, _ u64) !u64 {
	return failure(.unavailable, 'native database dependency acquire is not translated yet')
}

fn missing_apply_context(_ &BackendContext, _ u64, _ ?string) ! {
	return failure(.unavailable, 'native database dependency apply_context is not translated yet')
}

fn missing_held_release(_ &BackendContext, _ u64, _ bool) {
}

fn missing_transaction(_ &BackendContext, _ u64, _ &[]EditStatement) !u64 {
	return failure(.unavailable, 'native database dependency transaction is not translated yet')
}

fn missing_session(_ &BackendContext, _ &SessionRequest) !SessionReply {
	return failure(.unavailable, 'native database dependency session is not translated yet')
}

fn missing_validate_pg_read_only(_ &BackendContext, _ &string) ! {
	return failure(.unavailable, 'native database dependency validate_pg_read_only is not translated yet')
}

fn missing_cursor_statement(_ &BackendContext, _ &string) bool {
	return false
}

fn missing_endpoint(_ &BackendContext, _ &DataSource, _ ?string, _ RouteUse) !Endpoint {
	return failure(.unavailable, 'native database dependency endpoint is not translated yet')
}

fn missing_endpoint_release(_ &BackendContext, _ u64) {
}

fn missing_external_config(_ &BackendContext, _ &DataSource, _ bool) ! {
	return failure(.unavailable, 'native database dependency external_config is not translated yet')
}

fn missing_connection_error(_ &BackendContext, _ &DbError, _ &DataSource) DbError {
	return DbError{ kind: .unavailable, message: 'database route error converter is unavailable' }
}

fn missing_ssh_config(_ &BackendContext, _ &string) !SshConfig {
	return failure(.unavailable, 'native database dependency ssh_config is not translated yet')
}

fn missing_ssh_set_secret(_ &BackendContext, _ &string, _ ?string, _ bool) ! {
	return failure(.unavailable, 'native database dependency ssh_set_secret is not translated yet')
}

fn missing_ssh_trust(_ &BackendContext, _ &string) ! {
	return failure(.unavailable, 'native database dependency ssh_trust is not translated yet')
}

fn missing_ssh_connect(_ &BackendContext, _ &string, _ &DbSsh, _ ?string) !SshSession {
	return failure(.unavailable, 'native database dependency ssh_connect is not translated yet')
}

fn missing_ssh_session(_ &BackendContext, _ &string) !SshSession {
	return failure(.unavailable, 'native database dependency ssh_session is not translated yet')
}

fn missing_ssh_release(_ &BackendContext, _ u64) {
}

fn missing_tunnel_test(_ &BackendContext, _ u64, _ &string, _ u16) ! {
	return failure(.unavailable, 'native database dependency tunnel_test is not translated yet')
}

fn missing_sso_key(_ &BackendContext, _ &DataSource) ?string {
	return none
}

fn missing_sso_token(_ &BackendContext, _ &string) ?string {
	return none
}

fn missing_sso_seed(_ &BackendContext, _ &string, _ &string) {
}

fn missing_tool_prepare(_ &BackendContext, _ &DbToolJob, _ &string, _ &DataSource, _ ?string) !PreparedTool {
	return failure(.unavailable, 'native database dependency tool_prepare is not translated yet')
}

fn missing_tool_run(_ &BackendContext, _ &string, _ &PreparedTool, _ &CancellationToken, _ &OutputSink) !ToolExit {
	return failure(.unavailable, 'native database dependency tool_run is not translated yet')
}

fn missing_tool_command_line(_ &BackendContext, _ &string, _ &PreparedTool, _ &DbToolJob) !string {
	return failure(.unavailable, 'native database dependency tool_command_line is not translated yet')
}

fn missing_snowflake_catalog(_ &BackendContext, _ u64, _ &string) ![]CatalogSchema {
	return failure(.unavailable, 'native database dependency snowflake_catalog is not translated yet')
}

fn missing_snowflake_session(_ &BackendContext, _ u64) !SessionContext {
	return failure(.unavailable, 'native database dependency snowflake_session is not translated yet')
}

fn missing_snowflake_schemas(_ &BackendContext, _ u64, _ bool) ![]string {
	return failure(.unavailable, 'native database dependency snowflake_schemas is not translated yet')
}

fn missing_snowflake_tables(_ &BackendContext, _ u64, _ &string) ![]TableInfo {
	return failure(.unavailable, 'native database dependency snowflake_tables is not translated yet')
}

fn missing_snowflake_details(_ &BackendContext, _ u64, _ &string, _ &string) !TableDetails {
	return failure(.unavailable, 'native database dependency snowflake_details is not translated yet')
}

fn missing_snowflake_objects(_ &BackendContext, _ u64, _ &string) !SchemaObjects {
	return failure(.unavailable, 'native database dependency snowflake_objects is not translated yet')
}

fn missing_snowflake_ddl(_ &BackendContext, _ u64, _ &string, _ DbObjectKind, _ &string) ![]string {
	return failure(.unavailable, 'native database dependency snowflake_ddl is not translated yet')
}

fn missing_snowflake_completion(_ &BackendContext, _ u64) ![]CompletionTable {
	return failure(.unavailable, 'native database dependency snowflake_completion is not translated yet')
}

fn missing_jdbc_completion(_ &BackendContext, _ u64, _ &string) !CompletionModel {
	return failure(.unavailable, 'native database dependency jdbc_completion is not translated yet')
}

fn missing_plan_explain(_ &BackendContext, _ DbDriver, _ &string) !string {
	return failure(.unavailable, 'native database dependency plan_explain is not translated yet')
}

fn missing_plan_parse(_ &BackendContext, _ DbDriver, _ &QueryResult, _ bool) ![]PlanNode {
	return failure(.unavailable, 'native database dependency plan_parse is not translated yet')
}

fn missing_oracle_plan_query(_ &BackendContext, _ &string, _ bool) !string {
	return failure(.unavailable, 'native database dependency oracle_plan_query is not translated yet')
}
