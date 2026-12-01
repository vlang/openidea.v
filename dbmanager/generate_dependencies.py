from pathlib import Path
# Typed primitives defined in sibling Rust files, outside rank 20.
# Each missing implementation has one named, observable failure boundary.
specs = [
('load_sources','scope &StoreScope','![]DataSource'),('save_sources','scope &StoreScope, sources &[]DataSource','!'),
('load_folders','root &string','![]DbSourceFolder'),('save_folders','root &string, folders &[]DbSourceFolder','!'),
('resolve_source','source &DataSource','!DataSource'),('validate_source','source &DataSource','!'),
('url_password','source &DataSource','?string'),('visibility','value &DbIntrospection, available &[]string, change &DbVisibilityChange','!DbIntrospection'),
('secret_get','scope &StoreScope, key &string','?string'),('secret_set','scope &StoreScope, key &string, value &string','!'),('secret_delete','scope &StoreScope, key &string',''),
('history_add','scope &StoreScope, source &string, entry &HistoryEntry','!'),('history_list','scope &StoreScope, source &string','![]HistoryEntry'),('history_remove','scope &StoreScope, source &string, texts &TextSelection','!'),
('catalog_put','scope &StoreScope, source &string, database &string, schemas &[]CatalogSchema','!'),('catalog_load','scope &StoreScope, source &string','!OptionalCatalog'),('catalog_retain','scope &StoreScope, source &string, databases &[]string','!'),('catalog_forget','scope &StoreScope, source &string',''),
('external_approval','scope &StoreScope, source &DataSource, approve bool','!'),('jdbc_approval','scope &StoreScope, source &DataSource, approve bool','!'),
('watch_start','project &StoreScope, global &StoreScope, sink ChangeSink','!u64'),('watch_stop','handle u64',''),
('connection','target &string, source &DataSource, password ?string','!PoolSpec'),('open_pool','source &DataSource, password ?string, testing bool','!PoolSpec'),('disconnect','target &string, whole_source bool',''),
('pool_release','handle u64',''),('pool_close','handle u64','!'),('pool_closed','handle u64','bool'),('pool_ping','handle u64','!'),
('rows','pool u64, sql &string, max_rows u64','![][]Cell'),('metadata','pool u64, arguments &[]string','![][]Cell'),('query','pool u64, request &QueryRequest, cancel &CancellationToken','!QueryResult'),
('resume','pool u64, target &string, request &QueryRequest, cancel &CancellationToken','!OptionalQuery'),('cursor','request &CursorRequest',''),
('acquire','pool u64','!u64'),('apply_context','held u64, schema ?string','!'),('held_release','held u64, discard bool',''),('transaction','pool u64, statements &[]EditStatement','!u64'),('session','request &SessionRequest','!SessionReply'),
('validate_pg_read_only','statement &string','!'),('cursor_statement','statement &string','bool'),
('endpoint','source &DataSource, ssh_secret ?string, purpose RouteUse','!Endpoint'),('endpoint_release','route u64',''),('external_config','source &DataSource, local bool','!'),('connection_error','message &DbError, source &DataSource','DbError'),
('ssh_config','id &string','!SshConfig'),('ssh_set_secret','id &string, secret ?string, save bool','!'),('ssh_trust','id &string','!'),('ssh_connect','key &string, ssh &DbSsh, secret ?string','!SshSession'),('ssh_session','id &string','!SshSession'),('ssh_release','handle u64',''),('tunnel_test','session u64, host &string, port u16','!'),
('sso_key','source &DataSource','?string'),('sso_token','key &string','?string'),('sso_seed','key &string, token &string',''),
('tool_prepare','job &DbToolJob, executable &string, source &DataSource, password ?string','!PreparedTool'),('tool_run','executable &string, prepared &PreparedTool, cancel &CancellationToken, sink &OutputSink','!?int'),('tool_command_line','executable &string, prepared &PreparedTool, job &DbToolJob','!string'),
('snowflake_catalog','pool u64, database &string','![]CatalogSchema'),('snowflake_session','pool u64','!SessionContext'),('snowflake_schemas','pool u64, system bool','![]string'),('snowflake_tables','pool u64, schema &string','![]TableInfo'),('snowflake_details','pool u64, schema &string, table &string','!TableDetails'),('snowflake_objects','pool u64, schema &string','!SchemaObjects'),('snowflake_ddl','pool u64, schema &string, kind DbObjectKind, name &string','![]string'),('snowflake_completion','pool u64','![]CompletionTable'),('jdbc_completion','pool u64, target &string','!CompletionModel'),
('plan_explain','driver DbDriver, statement &string','!string'),('plan_parse','driver DbDriver, result &QueryResult, duckdb bool','![]PlanNode'),('oracle_plan_query','id &string, cleanup bool','!string'),
]
# V represents Result<Option<int>> with an explicit optional payload record.
specs=[(n,a,'!ToolExit' if r=='!?int' else r) for n,a,r in specs]
text='''module dbmanager

pub interface BackendContext { description() string }
pub struct MissingBackendContext {}
pub fn (_ MissingBackendContext) description() string { return 'untranslated database engines' }
pub struct StoreScope implements IClone {
pub:
 path string
 root string
 global bool
}
pub struct TextSelection implements IClone {
pub:
 all bool
 texts []string
}
pub struct ToolExit {
pub:
 code ?int
}
pub struct Dependencies {
pub:
 context BackendContext = MissingBackendContext{}
'''
for n,a,r in specs:text+=f' {n} fn (&BackendContext, '+', '.join(x.split(' ',1)[1] for x in a.split(', '))+f') {r} = missing_{n}\n'
text+='}\n\nstruct DependencyCell { value Dependencies }\n\n'
for n,a,r in specs:
 text+=f'fn missing_{n}(_ &BackendContext, '+', '.join('_ '+x.split(' ',1)[1] for x in a.split(', '))+f') {r} {{\n'
 if r.startswith('!'):text+=f" return failure(.unavailable, 'native database dependency {n} is not translated yet')\n"
 elif r.startswith('?'):text+=' return none\n'
 elif r=='bool':text+=f" return {'true' if n=='pool_closed' else 'false'}\n"
 elif r=='DbError':text+=" return DbError{ kind: .unavailable, message: 'database route error converter is unavailable' }\n"
 text+='}\n\n'
Path('dbmanager/dependencies_d_ownership.v').write_text(text)
