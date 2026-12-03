module sdkhost

import sync.arc

pub type InvocationRef = u64

pub type ProjectRes = u64

pub type EditorRes = u64

pub type TaskRes = u64

pub type ConnectionRes = u64

pub type ResponseStreamRes = u64

pub type WebSocketRes = u64

pub type LoopbackRes = u64

pub type ChildRes = u64

pub enum ResourceKind {
	project
	editor
	task
	connection
	response_stream
	websocket
	loopback
	child
}

@[heap]
pub struct Client implements IClone, Drop {
	host arc.Arc[HostApi]
}

pub fn new_client(api HostApi) Client { return Client{ host: arc.new(api) } }

pub fn (h &Client) clone() Client { return Client{ host: h.host.clone() } }

pub fn (mut h Client) drop() { h.host.drop() }

fn (h &Client) check_project(project &Project) ! {
	if !arc.ptr_eq(&h.host, &project.client.host) {
		return Error{ kind: .invalid, message: 'project belongs to a different SDK host' }
	}
}

// The invocation borrows its call's client and invocation token. It never releases
// the host-owned invocation; both borrowed owners must outlive the view.
pub struct Invocation['a] {
	client &'a Client
	inner  &'a InvocationRef
}

pub fn new_invocation['a](client &'a Client, inner &'a InvocationRef) Invocation['a] {
	return Invocation['a]{ client: client, inner: inner }
}

pub fn (s &Invocation) project() ?Project {
	inner := s.client.imp_invocation_project(*s.inner) or { return none }
	return Project{ client: s.client.clone(), inner: inner }
}

pub fn (s &Invocation) editor() ?TextEditor {
	inner := s.client.imp_invocation_editor(*s.inner) or { return none }
	return TextEditor{ client: s.client.clone(), inner: inner }
}

pub fn (s &Invocation) selected_paths() []string {
	return s.client.imp_invocation_selected_paths(*s.inner)
}

pub struct Project implements Drop {
	client Client
	inner  ProjectRes
mut:
	released bool
}

pub fn (mut r Project) drop() {
	if r.released { return }
	r.released = true
	r.client.host.get().release_resource(&r.client.host.get().context, .project, u64(r.inner))
	r.client.drop()
}

pub struct TextEditor implements Drop {
	client Client
	inner  EditorRes
mut:
	released bool
}

pub fn (mut r TextEditor) drop() {
	if r.released { return }
	r.released = true
	r.client.host.get().release_resource(&r.client.host.get().context, .editor, u64(r.inner))
	r.client.drop()
}

pub struct Task implements Drop {
	client Client
	inner  TaskRes
mut:
	released bool
}

pub fn (mut r Task) drop() {
	if r.released { return }
	r.released = true
	r.client.host.get().release_resource(&r.client.host.get().context, .task, u64(r.inner))
	r.client.drop()
}

pub struct Connection implements Drop {
	client Client
	inner  ConnectionRes
mut:
	released bool
}

pub fn (mut r Connection) drop() {
	if r.released { return }
	r.released = true
	r.client.host.get().release_resource(&r.client.host.get().context, .connection, u64(r.inner))
	r.client.drop()
}

pub struct ResponseStream implements Drop {
	client Client
	inner  ResponseStreamRes
mut:
	released bool
}

pub fn (mut r ResponseStream) drop() {
	if r.released { return }
	r.released = true
	r.client.host.get().release_resource(&r.client.host.get().context, .response_stream, u64(r.inner))
	r.client.drop()
}

pub struct WebSocket implements Drop {
	client Client
	inner  WebSocketRes
mut:
	released bool
}

pub fn (mut r WebSocket) drop() {
	if r.released { return }
	r.released = true
	r.client.imp_websocket_close(r.inner) or {}
	r.client.host.get().release_resource(&r.client.host.get().context, .websocket, u64(r.inner))
	r.client.drop()
}

pub struct Loopback implements Drop {
	client Client
	inner  LoopbackRes
mut:
	released bool
}

pub fn (mut r Loopback) drop() {
	if r.released { return }
	r.released = true
	r.client.host.get().release_resource(&r.client.host.get().context, .loopback, u64(r.inner))
	r.client.drop()
}

pub struct Child implements Drop {
	client Client
	inner  ChildRes
mut:
	released bool
}

pub fn (mut r Child) drop() {
	if r.released { return }
	r.released = true
	r.client.host.get().release_resource(&r.client.host.get().context, .child, u64(r.inner))
	r.client.drop()
}

pub fn (h &Client) fetch_stream(request &HttpRequest) !ResponseStream {
	inner := h.imp_fetch_stream(request) or { return err }
	return ResponseStream{ client: h.clone(), inner: inner }
}

pub fn (s &ResponseStream) read(max_bytes u32, timeout_ms u32) !BodyChunk {
	return s.client.imp_response_stream_read(s.inner, max_bytes, timeout_ms) or { return err }
}

pub fn websocket_connect(project &Project, request &WebSocketRequest) !WebSocket {
	inner := project.client.imp_websocket_connect(project.inner, request) or { return err }
	return WebSocket{ client: project.client.clone(), inner: inner }
}

pub fn (h &Client) start_stream(cmd &Command, project ?&Project, options ?ProcessOptions) !Child {
	if p := project { h.check_project(p) or { return err } }
	project_id := if p := project { ?ProjectRes(p.inner) } else { ?ProjectRes(none) }
	inner := h.imp_start_stream(cmd, project_id, options) or { return err }
	return Child{ client: h.clone(), inner: inner }
}

pub fn (h &Client) start(cmd &Command, project ?&Project) !Child {
	if p := project { h.check_project(p) or { return err } }
	project_id := if p := project { ?ProjectRes(p.inner) } else { ?ProjectRes(none) }
	inner := h.imp_start(cmd, project_id) or { return err }
	return Child{ client: h.clone(), inner: inner }
}

pub fn (h &Client) projects() ![]Project {
	ids := h.imp_projects() or { return err }
	mut result := []Project{}
	for id in ids { result << Project{ client: h.clone(), inner: id } }
	return result
}

pub fn (h &Client) project_of(path &string) ?Project {
	inner := h.imp_project_of(path) or { return none }
	return Project{ client: h.clone(), inner: inner }
}

pub fn (h &Client) invoking_project() ?Project {
	inner := h.imp_invoking_project() or { return none }
	return Project{ client: h.clone(), inner: inner }
}

pub fn (h &Client) begin_task(title &string, cancellable bool) Task {
	return Task{ client: h.clone(), inner: h.imp_begin_task(title, cancellable) }
}

pub fn (h &Client) ipc_connect(name &string) !Connection {
	inner := h.imp_ipc_connect(name) or { return err }
	return Connection{ client: h.clone(), inner: inner }
}

pub fn (h &Client) begin_loopback(path &string) !Loopback {
	inner := h.imp_begin_loopback(path) or { return err }
	return Loopback{ client: h.clone(), inner: inner }
}
