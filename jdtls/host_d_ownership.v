module jdtls

import time
import x.json2

// These services are imported LSP manager/server, JSON-RPC and sibling-module
// dependencies. The selected jdtls.rs algorithms are implemented in this module.
// A host must keep server identities/generations stable and share its build lock
// with every caller. Wait/request methods must honor cancellation and deadlines;
// cancellation of wait_ready must not cancel the shared server's startup.
// server() returns effective configuration, including a false Java autobuild
// setting while suspend_autobuild is active. It must also retain any independent
// configuration edits so JavaExternalBuild restores the current settings.
pub interface Host {
	server_for(path &string) !Server
	servers() ![]Server
	server(id u64) !Server
	ensure_started(server &Server) !
	wait_ready(server &Server, timeout time.Duration, cancel &CancellationToken) !bool
	wait_reconfigure(timeout time.Duration, cancel &CancellationToken) !
	request(server &Server, method &string, params json2.Any, timeout time.Duration, cancel &CancellationToken) !json2.Any
	notify(server &Server, method &string, params json2.Any) !
	acquire_build(server &Server, cancel &CancellationToken) !
	release_build(server &Server)
	suspend_autobuild(server &Server, suspended bool) !
	diagnostics(server &Server) ![]Diagnostic
	wait_diagnostics(server &Server, timeout time.Duration, cancel &CancellationToken) !
	documents() ![]Document
	active() bool
	emit(event Event)
	generated_scan(root &string) !GeneratedScan
	workspace_symbols(query &string, cancel &CancellationToken) ![]string
	pick_class(uris &[]string, jar &string, package &string, name &string, any_archive bool) !StringOption
	import_failure_hint(root &string, message &string, windows bool) !StringOption
	shown_message_containing(server &string, needle &string) bool
}

// Embeddable default adapter. Required operations return unavailable instead of
// manufacturing a running Java server, build outcome or protocol response.
pub struct MissingHost {}

fn missing_host(operation string) IError {
	return failure(.unavailable, 'missing JDTLS dependency: ${operation}')
}

pub fn (_ &MissingHost) server_for(_ &string) !Server {
	return missing_host('LspManager.servers_for')
}

pub fn (_ &MissingHost) servers() ![]Server { return missing_host('LspManager.servers') }

pub fn (_ &MissingHost) server(_ u64) !Server { return missing_host('Server.running_gen') }

pub fn (_ &MissingHost) ensure_started(_ &Server) ! {
	return missing_host('LspManager.ensure_started')
}

pub fn (_ &MissingHost) wait_ready(_ &Server, _ time.Duration, _ &CancellationToken) !bool {
	return missing_host('Server.wait_ready')
}

pub fn (_ &MissingHost) wait_reconfigure(_ time.Duration, _ &CancellationToken) ! {
	return missing_host('LspManager.reconfigure_lock')
}

pub fn (_ &MissingHost) request(_ &Server, _ &string, _ json2.Any, _ time.Duration, _ &CancellationToken) !json2.Any {
	return missing_host('ide_jsonrpc.Peer.request')
}

pub fn (_ &MissingHost) notify(_ &Server, _ &string, _ json2.Any) ! {
	return missing_host('ide_jsonrpc.Peer.notify')
}

pub fn (_ &MissingHost) acquire_build(_ &Server, _ &CancellationToken) ! {
	return missing_host('Server.java_build_lock')
}

pub fn (_ &MissingHost) release_build(_ &Server) {}

pub fn (_ &MissingHost) suspend_autobuild(_ &Server, _ bool) ! {
	return missing_host('Server.java_autobuild_suspended')
}

pub fn (_ &MissingHost) diagnostics(_ &Server) ![]Diagnostic {
	return missing_host('Server.diagnostics_snapshot')
}

pub fn (_ &MissingHost) wait_diagnostics(_ &Server, _ time.Duration, _ &CancellationToken) ! {
	return missing_host('Server.published_notify')
}

pub fn (_ &MissingHost) documents() ![]Document { return missing_host('LspManager.docs') }

pub fn (_ &MissingHost) active() bool { return false }

pub fn (_ &MissingHost) emit(_ Event) {}

pub fn (_ &MissingHost) generated_scan(_ &string) !GeneratedScan {
	return missing_host('jdtls.generated.scan')
}

pub fn (_ &MissingHost) workspace_symbols(_ &string, _ &CancellationToken) ![]string {
	return missing_host('LspManager.workspace_symbols')
}

pub fn (_ &MissingHost) pick_class(_ &[]string, _ &string, _ &string, _ &string, _ bool) !StringOption {
	return missing_host('virtual_doc.pick_class')
}

pub fn (_ &MissingHost) import_failure_hint(_ &string, _ &string, _ bool) !StringOption {
	return missing_host('jdtls.reserved_names.import_failure_hint')
}

pub fn (_ &MissingHost) shown_message_containing(_ &string, _ &string) bool { return false }
