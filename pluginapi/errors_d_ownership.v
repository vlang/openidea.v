module pluginapi

pub enum ErrorKind {
	denied
	stale
	not_found
	invalid
	cancelled
	failed
	missing_dependency
}

pub struct HostError {
	Error
pub:
	kind    ErrorKind
	message string
}

pub fn (e HostError) msg() string {
	return match e.kind {
		.denied { 'permission denied: ${e.message} is not granted' }
		.stale { 'the document changed' }
		.not_found { 'not found: ${e.message}' }
		.invalid { 'invalid: ${e.message}' }
		.cancelled { 'cancelled' }
		else { e.message.clone() }
	}
}

pub fn (e HostError) code() int { return int(e.kind) }

fn invalid(message string) IError { return HostError{ kind: .invalid, message: message } }

fn failed(message string) IError { return HostError{ kind: .failed, message: message } }

fn denied(message string) IError { return HostError{ kind: .denied, message: message } }

fn not_found(message string) IError { return HostError{ kind: .not_found, message: message } }

fn cancelled() IError { return HostError{ kind: .cancelled } }

fn stale() IError { return HostError{ kind: .stale } }

fn missing(module_name string, operation string) IError {
	return HostError{ kind: .missing_dependency, message: 'unported external dependency ${module_name}::${operation}' }
}

pub fn background() Scope { return Scope{} }

pub fn window_scope(window string) Scope { return Scope{ window: window, present: true } }

// Rust from_window<'a> returns the input borrow, preserving its explicit lifetime.
pub fn from_window[^a](scope &^a Scope, what &string) !&^a string {
	if !scope.present { return invalid('can only ${*what} from a command the user invoked') }
	return &scope.window
}

pub const max_storage = 64 << 20
pub const max_key = 256
pub const max_status_items = 8
pub const max_context_keys = 100
pub const max_commit_diff = 1 << 20
pub const max_response = 16 << 20
pub const max_output = 16 << 20
pub const max_allowed_output = 128 << 20
pub const default_stream_buffer = 256 << 10
pub const default_stream_max_total = 32 << 20
pub const max_processes = 8
pub const max_pending = 1 << 20
pub const max_walk = 200000
pub const max_log_tabs = 32
pub const max_output_line = 16 << 10
