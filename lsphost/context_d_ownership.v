module lsphost

import sync.arc

// An application that retains an owned service environment uses this interface
// instead of closure captures. Calls borrow the environment held by Services.
pub interface ServiceContext {
	document(request &DocumentRequest, token &CancellationToken) !DocumentReply
	server(project &Project, request &ServerRequest, token &CancellationToken) !ServerReply
	providers(kind ProviderKind) bool
	plugin_host() bool
	plugin(request &PluginRequest, token &CancellationToken) !PluginReply
	external(project &Project, request &ExternalRequest, token &CancellationToken) !ExternalReply
	snapshot_hash(text &string) string
	answer_message(id u32, choice ?string) !
	warning(message &string)
}

struct ServiceCell {
	context ServiceContext
}

struct ServiceHandle implements IClone, Drop {
mut:
	cells []arc.Arc[ServiceCell]
}

fn new_service_handle(context ServiceContext) ServiceHandle {
	return ServiceHandle{ cells: [arc.new(ServiceCell{ context: context })] }
}

fn (h &ServiceHandle) clone() ServiceHandle {
	if h.cells.len == 0 { return ServiceHandle{} }
	return ServiceHandle{ cells: [h.cells[0].clone()] }
}

fn (mut h ServiceHandle) drop() {
	for i in 0 .. h.cells.len { h.cells[i].drop() }
	h.cells = []arc.Arc[ServiceCell]{}
}

fn (h &ServiceHandle) present() bool { return h.cells.len > 0 }

// new_services transfers an application context into an explicitly shared,
// owned native handle. Clones of Services share its lifetime.
pub fn new_services(context ServiceContext) Services {
	return Services{ context: new_service_handle(context) }
}

pub fn (s &Services) clone() Services {
	return Services{ context: s.context.clone(), document: s.document, server: s.server, providers: s.providers, plugin_host: s.plugin_host, plugin: s.plugin, external: s.external, snapshot_hash: s.snapshot_hash, answer_message: s.answer_message, warning: s.warning }
}

pub fn (mut s Services) drop() { s.context.drop() }

fn (s &Services) call_document(q &DocumentRequest, token &CancellationToken) !DocumentReply {
	if s.context.present() {
		return s.context.cells[0].get().context.document(q, token) or { return err }
	}
	return s.document(q, token) or { return err }
}

fn (s &Services) call_server(p &Project, q &ServerRequest, token &CancellationToken) !ServerReply {
	if s.context.present() {
		return s.context.cells[0].get().context.server(p, q, token) or { return err }
	}
	return s.server(p, q, token) or { return err }
}

fn (s &Services) has_provider(kind ProviderKind) bool {
	if s.context.present() { return s.context.cells[0].get().context.providers(kind) }
	return s.providers(kind)
}

fn (s &Services) has_plugin_host() bool {
	if s.context.present() { return s.context.cells[0].get().context.plugin_host() }
	return s.plugin_host()
}

fn (s &Services) call_plugin(q &PluginRequest, token &CancellationToken) !PluginReply {
	if s.context.present() {
		return s.context.cells[0].get().context.plugin(q, token) or { return err }
	}
	return s.plugin(q, token) or { return err }
}

fn (s &Services) call_external(p &Project, q &ExternalRequest, token &CancellationToken) !ExternalReply {
	if s.context.present() {
		return s.context.cells[0].get().context.external(p, q, token) or { return err }
	}
	return s.external(p, q, token) or { return err }
}

fn (s &Services) hash_snapshot(text &string) string {
	if s.context.present() { return s.context.cells[0].get().context.snapshot_hash(text) }
	return s.snapshot_hash(text)
}

fn (s &Services) answer(id u32, choice ?string) ! {
	if s.context.present() {
		s.context.cells[0].get().context.answer_message(id, choice) or { return err }
		return
	}
	s.answer_message(id, choice) or { return err }
}

fn (s &Services) warn(message &string) {
	if s.context.present() {
		s.context.cells[0].get().context.warning(message)
		return
	}
	s.warning(message)
}
