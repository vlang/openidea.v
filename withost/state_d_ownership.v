module withost

import os
import sync.arc
import time

pub const max_title = 256
pub const max_text = 1 << 20
pub const max_clipboard_bytes = 16 << 20
pub const max_edits = 10_000
pub const max_diagnostics = 5_000
pub const max_request_body = 8 << 20
pub const websocket_handshake_timeout = 10 * time.second
pub const max_find = u32(10_000)
pub const max_status_text = 128
pub const max_pick_items = 5000
pub const max_pick_key = 256
pub const max_file_filters = 32
pub const max_args = 256
pub const max_arg_bytes = 4096
pub const max_env = 64
pub const max_env_name = 256
pub const max_env_value = 4096
pub const max_chunk = 1 << 20
pub const max_stdin_bytes = 1 << 20
pub const max_entries = 64
pub const max_actions = 3
pub const max_commit_message = 64 << 10
pub const max_watched_paths = 32
pub const host_io_unwind_grace = 250 * time.millisecond
pub const max_view_message = 8 << 20
pub const max_lsp_method = 256
pub const max_lsp_params = 1 << 20
pub const max_read_bytes = 16 << 20
pub const max_write_bytes = 16 << 20
pub const max_list_entries = 4096

pub enum ErrorKind {
	denied
	stale
	not_found
	invalid
	cancelled
	failed
}

pub struct WitError implements IError, IClone {
pub:
	kind    ErrorKind
	message string
}

pub fn (e &WitError) msg() string { return '${e.kind}: ${e.message}' }

pub fn (e &WitError) code() int { return int(e.kind) }

pub struct TrapError implements IError, IClone {
pub:
	message string
}

pub fn (e &TrapError) msg() string { return e.message.clone() }

pub fn (e &TrapError) code() int { return 100 }

// Native !T keeps recoverable WIT errors distinct from ABI/resource traps.
pub type Fallible = TrapError | WitError

fn invalid(message string) IError { return WitError{ kind: .invalid, message: message } }

fn failed(message string) IError { return WitError{ kind: .failed, message: message } }

fn denied(message string) IError { return WitError{ kind: .denied, message: message } }

fn missing(operation string) IError {
	return failed('native dependency ${operation} is unavailable')
}

pub fn to_wit(e WitError) WitError { return e }

pub fn guest_error_from(e WitError) WitError {
	return WitError{ kind: e.kind, message: clip(e.message.clone(), max_title * 16) }
}

pub fn refusal_from(refusal Refusal) WitError {
	return WitError{ kind: if refusal.denied { ErrorKind.denied } else { ErrorKind.invalid }, message: refusal.message.clone() }
}

pub fn notification_level(level NotificationLevel) NotificationLevel { return level }

pub fn pos(p Position) Position { return p }

pub fn range_to_wit(r &Range) Range { return r.clone() }

pub fn core_range(r Range) Range { return r }

pub fn clip(s string, max int) string {
	if s.len <= max { return s }
	mut end := max
	for end > 0 && (s[end] & 0xc0) == 0x80 { end-- }
	return s[..end].clone()
}

fn some(s string) MaybeString { return MaybeString{ value: s } }

fn first(answer &MaybeStrings) MaybeString {
	if values := answer.value {
		if values.len > 0 { return some(values[0].clone()) }
	}
	return MaybeString{}
}

fn monotonic_now() i64 { return i64(time.sys_mono_now()) }

pub struct CancelToken implements IClone, Drop {
	state arc.Atomic[bool]
	soft  arc.Atomic[bool]
}

pub fn new_cancel_token() CancelToken {
	return CancelToken{ state: arc.new_atomic(false), soft: arc.new_atomic(false) }
}

pub fn (c &CancelToken) clone() CancelToken {
	return CancelToken{ state: c.state.clone(), soft: c.soft.clone() }
}

pub fn (mut c CancelToken) drop() {
	c.state.drop()
	c.soft.drop()
}

pub fn (c &CancelToken) cancel() { c.state.store(true) }

pub fn (c &CancelToken) is_cancelled() bool { return c.state.load() || c.soft.load() }

pub fn (c &CancelToken) cancel_soft() { c.soft.store(true) }

pub fn (c &CancelToken) is_set() bool { return c.state.load() }

pub struct SandboxServices {
pub:
	context        HostContext = EmptyHostContext{}
	resolve        fn (&HostContext, ResolveKind, &[]string, &[]Capability, &string) !string = missing_resolve
	inside         fn (&HostContext, &[]string, &string) !bool  = missing_inside
	read_text      fn (&HostContext, &string) !string           = missing_read_text
	read_bytes     fn (&HostContext, &string) ![]u8             = missing_read_bytes
	net_capability fn (&HostContext, &string, bool) !Capability = missing_net_capability
	validate_ipc   fn (&HostContext, &string, bool) !           = adapter_validate_ipc
	expand_ipc     fn (&HostContext, &string) !string           = adapter_expand_ipc
}

fn missing_resolve(_ &HostContext, _ ResolveKind, _ &[]string, _ &[]Capability, _ &string) !string {
	return missing('sandbox.resolve')
}

fn missing_inside(_ &HostContext, _ &[]string, _ &string) !bool {
	return missing('sandbox.inside_root')
}

fn missing_read_text(_ &HostContext, _ &string) !string { return missing('sandbox.read_text') }

fn missing_read_bytes(_ &HostContext, _ &string) ![]u8 { return missing('sandbox.read_bytes') }

fn missing_net_capability(_ &HostContext, _ &string, _ bool) !Capability {
	return missing('types.net_capability')
}

fn adapter_validate_ipc(_ &HostContext, name &string, pattern bool) ! {
	native_validate_ipc(name, pattern) or { return err }
}

fn adapter_expand_ipc(_ &HostContext, name &string) !string {
	return native_expand_ipc(name) or { return err }
}

pub struct Handle {
pub:
	id   u32
	kind ResourceKind
}

struct ResourceSlot implements IClone {
	kind    ResourceKind
	id      u64
	project ProjectRes
	editor  EditorRes
	uri     string
	status  u16
	headers []Pair
}

pub struct StoreData implements Drop {
	host arc.Arc[HostApi]
pub mut:
	plugin_id            string
	granted              []Capability
	subject              string
	invocation           Invocation
	interactive          bool
	user_invoked         bool
	action_prompt_client ?string
	cancel               CancelToken
	limits               Limits
	deadline             i64
	timeout              time.Duration
	call_started         i64
	last_report          ?i64
	host_io_grace_used   bool
	active_fuel          u64
	open_tasks           []u64
	sandbox              SandboxServices
mut:
	table         map[u32]ResourceSlot
	next_resource u32 = 1
	closed        bool
}

pub fn new_store(plugin_id string, host HostApi, sandbox SandboxServices, grants []Capability, limits Limits) StoreData {
	now := monotonic_now()
	return StoreData{ plugin_id: plugin_id, host: arc.new(host), sandbox: sandbox, granted: grants, cancel: new_cancel_token(), limits: limits, deadline: now + limits.timeout, timeout: limits.timeout, call_started: now, active_fuel: limits.fuel }
}

fn (s &StoreData) client() MaybeString {
	return MaybeString{ value: if v := s.invocation.client { v.clone() } else { none } }
}

fn (mut s StoreData) push(value ResourceSlot) !Handle {
	if s.next_resource == 0 {
		s.release_transport(&value)
		return TrapError{ message: 'resource table exhausted' }
	}
	id := s.next_resource
	s.next_resource++
	kind := value.kind
	s.table[id] = value
	return Handle{ id: id, kind: kind }
}

fn (s &StoreData) resource(handle Handle, kind ResourceKind) !ResourceSlot {
	if handle.kind != kind { return TrapError{ message: 'resource has wrong type' } }
	entry := s.table[handle.id] or { return TrapError{ message: 'unknown or released resource' } }
	if entry.kind != kind { return TrapError{ message: 'resource has wrong type' } }
	return entry.clone()
}

fn (mut s StoreData) release(handle Handle, kind ResourceKind) ! {
	entry := s.resource(handle, kind) or { return err }
	s.table.delete(handle.id)
	if kind == .task {
		s.open_tasks = s.open_tasks.filter(it != entry.id)
		s.host.get().task_end(&s.host.get().context, entry.id) or { return err }
	} else {
		s.release_transport(&entry)
	}
}

pub fn (mut s StoreData) drop() {
	if s.closed { return }
	s.closed = true
	s.finish_call()
	for id in s.table.keys() {
		kind := s.table[id].kind
		if kind == .task {
			s.table.delete(id)
			continue
		}
		s.release(Handle{ id: id, kind: kind }, kind) or { eprintln(err.msg()) }
	}
	s.cancel.drop()
	s.host.drop()
	s.sandbox = SandboxServices{}
}

pub fn (mut s StoreData) new_invocation() !Handle {
	return s.push(ResourceSlot{ kind: .invocation }) or { return err }
}

pub fn (mut s StoreData) drop_invocation(handle Handle) { s.release(handle, .invocation) or {} }

pub fn (s &StoreData) require(cap Capability) ! {
	for granted in s.granted { if capability_covers(&granted, &cap) { return } }
	return denied(capability_name(&cap))
}

pub fn (s &StoreData) require_interactive() ! {
	if !s.interactive { return invalid('can only ask the user from a command or event') }
}

pub fn (s &StoreData) require_window() ! {
	s.require_interactive() or { return err }
	if s.invocation.client == none { return invalid('requires an invoking window') }
}

fn (s &StoreData) window() !string {
	if client := s.invocation.client { return client.clone() }
	return invalid('requires an invoking window')
}

fn (mut s StoreData) pause_budget(started i64) {
	waited := monotonic_now() - started
	s.deadline += waited
	s.call_started += waited
}

pub fn (mut s StoreData) renew_background(from i64) {
	extended := from + s.limits.background
	if extended > s.deadline {
		s.deadline = extended
		s.timeout = s.limits.background
	}
	scale := u64(max(i64(1), s.limits.background.milliseconds() / max(i64(1), s.limits.timeout.milliseconds())))
	s.active_fuel = if s.limits.fuel > u64(0xffffffffffffffff) / scale {
		u64(0xffffffffffffffff)
	} else {
		s.limits.fuel * scale
	}
}

pub fn (s &StoreData) remaining() time.Duration {
	return time.Duration(max(i64(0), s.deadline - monotonic_now()))
}

pub fn (s &StoreData) io_timeout() time.Duration {
	rem := s.remaining()
	return if !s.host_io_grace_used && rem > host_io_unwind_grace * 2 {
		rem - host_io_unwind_grace
	} else {
		rem
	}
}

pub fn (mut s StoreData) grant_io_error_grace() {
	if s.host_io_grace_used || s.cancel.is_set() { return }
	minimum := monotonic_now() + host_io_unwind_grace
	if minimum > s.deadline {
		s.deadline = minimum
		s.host_io_grace_used = true
	}
}

pub fn (s &StoreData) log(level LogLevel, message string) {
	eprintln('[${s.plugin_id}][${level}] ${clip(message, max_text)}')
}

fn capability_name(c &Capability) string {
	name := match c.kind {
		.project_read { 'project.read' }
		.project_write { 'project.write' }
		.editor_read { 'editor.read' }
		.editor_write { 'editor.write' }
		.vcs_read { 'vcs.read' }
		.vcs_write { 'vcs.write' }
		.build_read { 'build.read' }
		.clipboard_read { 'clipboard.read' }
		.input_events { 'events.input' }
		.net_http { 'net.http' }
		.net_ask { 'net:ask' }
		.fs_read { 'fs.read' }
		.fs_write { 'fs.write' }
		.ide_commands { 'ide.commands' }
		.database_sources { 'database.sources' }
		else { c.kind.str() }
	}
	return if c.kind in [.process, .fs_read, .fs_write, .net, .net_http, .lsp, .ipc] {
		'${name}:${c.value}'
	} else {
		name
	}
}

fn path_below(path &string, root &string) bool {
	return *path == *root || path.starts_with(root.trim_right('/\\') + os.path_separator)
}

fn capability_covers(g &Capability, wanted &Capability) bool {
	if g.kind != wanted.kind { return false }
	if g.value == wanted.value { return true }
	match g.kind {
		.net, .net_http {
			host := wanted.value.trim_right('.').to_lower()
			pattern := g.value.to_lower()
			return if pattern.starts_with('*.') {
				host.len > pattern.len - 1 && host.ends_with(pattern[1..])
			} else {
				host == pattern
			}
		}
		.fs_read, .fs_write { return path_below(&wanted.value, &g.value) }
		.ipc { return ipc_matches(&g.value, &wanted.value) }
		else { return false }
	}
}

fn native_validate_ipc(name &string, pattern bool) ! {
	pipe := name.starts_with('\\\\.\\pipe\\')
	unix := name.starts_with('/') || name.starts_with('~/') || name.starts_with('$TMPDIR/') || name.starts_with('$XDG_RUNTIME_DIR/')
	parts := if pipe { name[9..].split('\\') } else { name.split('/') }
	if (!pipe && !unix) || name.contains('\x00') || name.contains('?') || name.len > 4096 || parts.len == 0 || parts.last() == '' || (!pattern && name.contains('*')) {
		return invalid('ipc: use an absolute socket path or named pipe; only the last grant segment may contain a wildcard')
	}
	for i, p in parts {
		if p in ['.', '..'] || (i + 1 < parts.len && p.contains('*')) {
			return invalid('invalid IPC path segment')
		}
	}
}

fn native_expand_ipc(name &string) !string {
	native_validate_ipc(name, true) or { return err }
	for pair in [Pair{ key: '~/', value: 'HOME' }, Pair{ key: '$TMPDIR/', value: 'TMPDIR' },
		Pair{ key: '$XDG_RUNTIME_DIR/', value: 'XDG_RUNTIME_DIR' }] {
		if name.starts_with(pair.key) {
			base := os.getenv_opt(pair.value.clone()) or { return invalid('${pair.value} is not set') }
			expanded := base.trim_right('/') + '/' + name[pair.key.len..]
			native_validate_ipc(&expanded, true) or { return err }
			return expanded
		}
	}
	return name.clone()
}

fn ipc_matches(pattern &string, name &string) bool {
	p := native_expand_ipc(pattern) or { return false }
	n := native_expand_ipc(name) or { return false }
	native_validate_ipc(&n, false) or { return false }
	sep := if p.starts_with('\\\\.\\pipe\\') { '\\' } else { '/' }
	if p.all_before_last(sep) != n.all_before_last(sep) { return false }
	parts := p.all_after_last(sep).split('*')
	leaf := n.all_after_last(sep)
	if !leaf.starts_with(parts[0]) { return false }
	mut rest := leaf[parts[0].len..].clone()
	if parts.len == 1 { return rest.len == 0 }
	for i, piece in parts[1..] {
		if i + 2 == parts.len { return rest.ends_with(piece) }
		at := rest.index(piece) or { return false }
		rest = rest[at + piece.len..].clone()
	}
	return true
}

fn min[T](a T, b T) T {
	if a < b { return a }
	return b
}

fn max[T](a T, b T) T {
	if a > b { return a }
	return b
}

fn (s &StoreData) release_transport(entry &ResourceSlot) {
	match entry.kind {
		.child {
			mut r := ChildRes{ id: entry.id, host: s.host.clone() }
			r.drop()
		}
		.websocket {
			mut r := WebSocketRes{ id: entry.id, host: s.host.clone() }
			r.drop()
		}
		.response_stream {
			mut r := ResponseStreamRes{ id: entry.id, status: entry.status, headers: entry.headers.clone(), host: s.host.clone() }
			r.drop()
		}
		.connection {
			mut r := ConnectionRes{ id: entry.id, host: s.host.clone() }
			r.drop()
		}
		.loopback {
			mut r := LoopbackRes{ id: entry.id, uri: entry.uri.clone(), host: s.host.clone() }
			r.drop()
		}
		else {}
	}
}

// Reset call-owned context without deleting still-live guest resource handles.
// Task termination is idempotent at the imported host boundary.
pub fn (mut s StoreData) finish_call() {
	ids := s.open_tasks.clone()
	s.open_tasks.clear()
	for id in ids { s.host.get().task_end(&s.host.get().context, id) or { eprintln(err.msg()) } }
	s.invocation = Invocation{}
	s.interactive = false
	s.user_invoked = false
	s.action_prompt_client = none
}

pub fn (c &Capability) name() string { return capability_name(c) }
