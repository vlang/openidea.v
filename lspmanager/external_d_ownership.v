module lspmanager

import time
import sync.arc
import x.json2

// These are boundaries of modules imported by the Rust file, never replacements
// for a selected-file implementation. Missing integrations fail explicitly.
pub struct LaunchResult {
pub:
	peer u64
	pid  ?int
}

pub struct ClosedDecision {
pub:
	active      bool         = true
	retry_after ?time.Duration
	status      ServerStatus = .crashed
	message     string
}

pub struct LaunchContext implements IClone, Drop {
	manager arc.Weak[ManagerCell]
pub:
	server     u64
	generation u64
}

pub fn (c &LaunchContext) clone() LaunchContext {
	return LaunchContext{ manager: c.manager.clone(), server: c.server, generation: c.generation }
}

pub fn (mut c LaunchContext) drop() { c.manager.drop() }

pub fn (c &LaunchContext) request(method string, params json2.Any) !json2.Any {
	mut cell := c.manager.upgrade() or { return cancelled() }
	defer { cell.drop() }
	m := LspManager{ cell: cell.clone() }
	current := m.server(c.server) or { return cancelled() }
	if current.generation != c.generation { return cancelled() }
	if method == 'workspace/applyEdit' {
		edit := field(&params, 'edit')
		return obj({
			'applied': json2.Any(m.apply_edit(c.server, edit))
		})
	}
	return m.external('handler::ClientHandler::request', obj({
		'server':     json2.Any(c.server)
		'generation': json2.Any(c.generation)
		'method':     json2.Any(method)
		'params':     params
	})) or { return err }
}

pub fn (c &LaunchContext) notify(method string, params json2.Any) ! {
	mut cell := c.manager.upgrade() or { return cancelled() }
	defer { cell.drop() }
	m := LspManager{ cell: cell.clone() }
	current := m.server(c.server) or { return cancelled() }
	if current.generation != c.generation { return cancelled() }
	m.external('handler::ClientHandler::notification', obj({
		'server':     json2.Any(c.server)
		'generation': json2.Any(c.generation)
		'method':     json2.Any(method)
		'params':     params
	})) or { return err }
}

pub fn (c &LaunchContext) stderr(line string) {
	mut cell := c.manager.upgrade() or { return }
	defer { cell.drop() }
	m := LspManager{ cell: cell.clone() }
	mut current := m.server(c.server) or { return }
	if current.generation != c.generation { return }
	current.stderr << line.clone()
	if current.stderr.len > 200 { current.stderr.delete(0) }
	m.save_server(current)
	m.emit(Event{ kind: 'language-server-stderr', server: c.server, value: json2.Any(line) })
}

pub struct Services {
pub:
	launch    fn (&LanguageServerConfig, string, &CancellationToken, LaunchContext) !LaunchResult = missing_launch
	available fn (&LanguageServerConfig, string) bool = unavailable_launcher
	request   fn (u64, string, json2.Any, &CancellationToken, time.Duration) !json2.Any = missing_request
	notify    fn (u64, string, json2.Any) !           = missing_notify
	kill      fn (u64, bool) !                        = missing_kill
	closed    fn (u64, time.Duration) !int            = missing_closed
	on_closed fn (&Server, u64, ?int) !ClosedDecision = missing_on_closed
	// Calls unported sibling modules by their exact Rust symbol. Returned values
	// retain their original serde JSON shape at this explicit FFI-like boundary.
	external fn (string, json2.Any) !json2.Any = missing_external
	event    fn (Event)                        = ignore_event
}

fn missing_launch(_ &LanguageServerConfig, _ string, _ &CancellationToken, _ LaunchContext) !LaunchResult {
	return failure(.unavailable, 'missing dependency: ide_lsp::launch::Launcher')
}

fn missing_on_closed(_ &Server, _ u64, _ ?int) !ClosedDecision {
	return failure(.unavailable, 'missing dependency: ide_lsp::server::Server::on_closed')
}

fn unavailable_launcher(_ &LanguageServerConfig, _ string) bool { return false }

fn missing_request(_ u64, _ string, _ json2.Any, _ &CancellationToken, _ time.Duration) !json2.Any {
	return failure(.unavailable, 'missing dependency: ide_jsonrpc::Peer::request')
}

fn missing_notify(_ u64, _ string, _ json2.Any) ! {
	return failure(.unavailable, 'missing dependency: ide_jsonrpc::Peer::notify')
}

fn missing_kill(_ u64, _ bool) ! {
	return failure(.unavailable, 'missing dependency: ide_jsonrpc::Peer::kill')
}

fn missing_closed(_ u64, _ time.Duration) !int {
	return failure(.unavailable, 'missing dependency: ide_jsonrpc::Peer::closed')
}

fn missing_external(symbol string, _ json2.Any) !json2.Any {
	return failure(.unavailable, 'missing dependency: ${symbol}')
}

fn ignore_event(_ Event) {}

fn (m &LspManager) external(symbol string, value json2.Any) !json2.Any {
	return m.cell.get().services.external(symbol, value) or { return err }
}

fn (m &LspManager) side_effect(symbol string, value json2.Any) {
	m.external(symbol, value) or { m.emit(Event{ kind: 'dependency', value: json2.Any(err.msg()) }) }
}

fn (m &LspManager) convert(kind string, snap &DocSnap, t &Target, value json2.Any) !json2.Any {
	return m.external('convert::${kind}', obj({
		'path':     json2.Any(snap.path.clone())
		'text':     json2.Any(snap.text.clone())
		'encoding': json2.Any(t.enc().str())
		'server':   json2.Any(t.server.id)
		'value':    value
	})) or { return err }
}

// Native transport adapters must honor the supplied deadline and cancellation
// token. The manager also checks the document generation on both sides of IO.
fn (m &LspManager) notify(t &Target, method string, params json2.Any) {
	m.cell.get().services.notify(t.server.peer, method, params) or { m.emit(Event{ kind: 'protocol', server: t.server.id, value: json2.Any(err.msg()) }) }
}
