module dbconn

import sync.arc

pub interface BackendContext {
	description() string
}

pub struct MissingBackendContext {}

pub fn (_ MissingBackendContext) description() string {
	return 'unconfigured native database drivers'
}

// Driver callbacks operate on retained numeric resource identities. The owning
// context is explicit and lives as long as every pool, held connection and
// stream. A callback must honor its cancellation token and timeout; blocking
// driver calls belong on the integration's worker/executor.
pub struct Dependencies {
pub:
	context            BackendContext = MissingBackendContext{}
	connect            fn (&BackendContext, &ConnectOptions, &CancellationToken) !u64 = missing_connect
	disconnect         fn (&BackendContext, u64)                                               = missing_disconnect
	ping               fn (&BackendContext, u64, &CancellationToken) !                         = missing_ping
	command            fn (&BackendContext, u64, &string, u64, &CancellationToken) !u64        = missing_command
	stream_open        fn (&BackendContext, u64, &string, &CancellationToken, u64) !StreamOpen = missing_stream_open
	stream_next        fn (&BackendContext, u64, &CancellationToken, u64) !StreamItem          = missing_stream_next
	stream_close       fn (&BackendContext, u64) = missing_stream_close
	prepare            fn (&BackendContext, u64, &string) ![]ResultColumn                = missing_prepare
	engine_acquire     fn (&BackendContext, DbDriver, u64, &CancellationToken) !Acquired = missing_engine_acquire
	engine_release     fn (&BackendContext, DbDriver, u64, u64, bool)                    = missing_engine_release
	engine_execute     fn (&BackendContext, DbDriver, u64, ?string, &string, u64, u64, Cells, &CancellationToken) !Fetched = missing_engine_execute
	engine_close       fn (&BackendContext, DbDriver, u64)                        = missing_engine_close
	engine_closed      fn (&BackendContext, DbDriver, u64) bool                   = missing_engine_closed
	engine_transaction fn (&BackendContext, DbDriver, u64, &[]EditStatement) !u64 = missing_engine_transaction
	split              fn (&BackendContext, &string, DbDriver) ![]string          = missing_split
	expand_path        fn (&BackendContext, &string) !string                      = missing_expand_path
	pg_startup         fn (&BackendContext, &[]string) !Startup                   = missing_pg_startup
	pg_validate        fn (&BackendContext, &string) !      = missing_pg_validate
	pg_check_single    fn (&BackendContext, u64, &string) ! = missing_pg_check_single
	pg_start           fn (&BackendContext, u64, &[]string, ?string, &CancellationToken) ! = missing_pg_start
	pg_end             fn (&BackendContext, u64, bool) !    = missing_pg_end
	pg_select_path     fn (&BackendContext, u64, ?string) ! = missing_pg_select_path
	workspace_read     fn (&BackendContext, u64, &WorkspaceInputRequest, ?[]string, &CancellationToken, u64) !WorkspaceInput = missing_workspace_read
}

struct DependencyCell {
	value Dependencies
}

pub struct Services implements IClone, Drop {
	owner arc.Arc[DependencyCell]
}

pub fn services(dependencies Dependencies) Services {
	return Services{ owner: arc.new(DependencyCell{ value: dependencies }) }
}

pub fn (s &Services) clone() Services { return Services{ owner: s.owner.clone() } }

pub fn (mut s Services) drop() { s.owner.drop() }

fn (s &Services) deps() &Dependencies { return &s.owner.get().value }

fn missing_connect(_ &BackendContext, _ &ConnectOptions, _ &CancellationToken) !u64 {
	return failure(.unavailable, 'native database driver connect is unavailable')
}

fn missing_disconnect(_ &BackendContext, _ u64) {}

fn missing_ping(_ &BackendContext, _ u64, _ &CancellationToken) ! {
	return failure(.unavailable, 'native database driver ping is unavailable')
}

fn missing_command(_ &BackendContext, _ u64, _ &string, _ u64, _ &CancellationToken) !u64 {
	return failure(.unavailable, 'native database driver command is unavailable')
}

fn missing_stream_open(_ &BackendContext, _ u64, _ &string, _ &CancellationToken, _ u64) !StreamOpen {
	return failure(.unavailable, 'native database driver stream_open is unavailable')
}

fn missing_stream_next(_ &BackendContext, _ u64, _ &CancellationToken, _ u64) !StreamItem {
	return failure(.unavailable, 'native database driver stream_next is unavailable')
}

fn missing_stream_close(_ &BackendContext, _ u64) {}

fn missing_prepare(_ &BackendContext, _ u64, _ &string) ![]ResultColumn {
	return failure(.unavailable, 'native database driver prepare is unavailable')
}

fn missing_engine_execute(_ &BackendContext, _ DbDriver, _ u64, _ ?string, _ &string, _ u64, _ u64, _ Cells, _ &CancellationToken) !Fetched {
	return failure(.unavailable, 'native sibling database engine execute is unavailable')
}

fn missing_engine_close(_ &BackendContext, _ DbDriver, _ u64) {}

fn missing_engine_closed(_ &BackendContext, _ DbDriver, _ u64) bool { return true }

fn missing_engine_transaction(_ &BackendContext, _ DbDriver, _ u64, _ &[]EditStatement) !u64 {
	return failure(.unavailable, 'native sibling database engine transaction is unavailable')
}

fn missing_split(_ &BackendContext, _ &string, _ DbDriver) ![]string {
	return failure(.unavailable, 'database startup-script splitter is unavailable')
}

fn missing_expand_path(_ &BackendContext, _ &string) !string {
	return failure(.unavailable, 'SSH path expansion is unavailable')
}

fn missing_pg_startup(_ &BackendContext, _ &[]string) !Startup {
	return failure(.unavailable, 'PostgreSQL read-only startup policy is unavailable')
}

fn missing_pg_check_single(_ &BackendContext, _ u64, _ &string) ! {
	return failure(.unavailable, 'PostgreSQL protected-statement policy is unavailable')
}

fn missing_pg_start(_ &BackendContext, _ u64, _ &[]string, _ ?string, _ &CancellationToken) ! {
	return failure(.unavailable, 'PostgreSQL protected transaction start is unavailable')
}

fn missing_pg_end(_ &BackendContext, _ u64, _ bool) ! {
	return failure(.unavailable, 'PostgreSQL protected transaction finish is unavailable')
}

fn missing_pg_select_path(_ &BackendContext, _ u64, _ ?string) ! {
	return failure(.unavailable, 'PostgreSQL protected search path selection is unavailable')
}

fn missing_workspace_read(_ &BackendContext, _ u64, _ &WorkspaceInputRequest, _ ?[]string, _ &CancellationToken, _ u64) !WorkspaceInput {
	return failure(.unavailable, 'PostgreSQL workspace reader is unavailable')
}

fn missing_engine_acquire(_ &BackendContext, _ DbDriver, _ u64, _ &CancellationToken) !Acquired {
	return failure(.unavailable, 'native sibling database engine acquire is unavailable')
}

fn missing_engine_release(_ &BackendContext, _ DbDriver, _ u64, _ u64, _ bool) {}

fn missing_pg_validate(_ &BackendContext, _ &string) ! {
	return failure(.unavailable, 'PostgreSQL read-only statement validator is unavailable')
}
