module dapmanager

import sync.arc
import time
import x.json2

pub struct CancellationToken implements IClone, Drop {
mut:
	flag    arc.Atomic[bool]
	parents []arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ flag: arc.new_atomic(false) }
}

pub fn (t &CancellationToken) clone() CancellationToken {
	mut parents := []arc.Atomic[bool]{}
	for i in 0 .. t.parents.len { parents << t.parents[i].clone() }
	return CancellationToken{ flag: t.flag.clone(), parents: parents }
}

pub fn (t &CancellationToken) cancel() { t.flag.store(true) }

pub fn (t &CancellationToken) is_cancelled() bool {
	if t.flag.load() { return true }
	for i in 0 .. t.parents.len { if t.parents[i].load() { return true } }
	return false
}

pub fn (mut t CancellationToken) drop() {
	t.flag.drop()
	for i in 0 .. t.parents.len { t.parents[i].drop() }
	t.parents = []arc.Atomic[bool]{}
}

fn combine_cancellation(a &CancellationToken, b &CancellationToken) CancellationToken {
	mut parents := []arc.Atomic[bool]{}
	parents << b.flag.clone()
	for i in 0 .. a.parents.len { parents << a.parents[i].clone() }
	for i in 0 .. b.parents.len { parents << b.parents[i].clone() }
	return CancellationToken{ flag: a.flag.clone(), parents: parents }
}

pub struct EnvEntry implements IClone {
pub:
	key   string
	value string
}

pub struct ProgramPin implements IClone {
pub:
	path string
	hash string
}

pub enum Transport {
	stdio
	tcp
}

pub struct AdapterSpec implements IClone {
pub mut:
	adapter                string
	command                string
	args                   []string
	transport              Transport
	install_hint           ?string
	cwd                    string
	env                    []EnvEntry
	server_host            ?string
	connect                ?string
	pinned                 ?ProgramPin
	resolve_lazy_variables bool
}

pub struct SubprocessConnection implements IClone {
pub:
	spec AdapterSpec
	port u16
}

// Handles belong to the installed adapter/connection backend. open_connection
// consumes io; release_io closes an io whose connection could not be created.
pub struct AdapterIo implements IClone {
pub:
	handle                     u64
	port                       ?u16
	child                      ?u32
	launch_after_configuration bool
	program_output             bool
}

pub struct ConnectedAdapter implements IClone {
pub:
	io             AdapterIo
	notebook_cells ?string
}

pub struct DebuggerConfig implements IClone {
pub:
	spec AdapterSpec
}

pub struct CargoBuild implements IClone, Drop {
pub mut:
	cwd     string
	args    []string
	filter  json2.Any
	owner   SessionOwner
	session u64
}

pub struct JdwpTarget implements IClone {
pub:
	host string
	port u16
}

pub struct JdwpLink implements IClone {
pub:
	handle    u64
	port      u16
	inspector BackendHandle
}

pub enum StartupSignal {
	initialized
	launch_answered
	closed
	stopped
	cancelled
	timed_out
}

pub struct StartupWait {
pub:
	reply      u64
	wait_reply bool
	timeout    time.Duration
}

pub enum SessionOperation {
	refresh_mirror
	shorten_java_classpath
	start_kotlin_debuggee
	remember_debuggee
	signal_soft
	signal_force
	wait_debuggee
	wait_debuggee_detach
	unity_wait_threads
	unity_settle
	watch_jdwp
	release_jdwp
	arm_exception_classes
	release_trace_done
}

pub enum DebugEventKind {
	started
	terminated
	initialized
	output
	breakpoints_changed
	flutter_navigate
	js_network_unavailable
	capabilities
	continued
}

pub struct DebugEvent implements IClone {
pub:
	kind                  DebugEventKind
	name                  string
	adapter               string
	parent                ?u64
	category              string
	output                string
	path                  string
	line                  u32
	column                u32
	thread_id             i64
	all_threads_continued bool
}

pub interface SinkContext {
	description() string
}

pub struct EmptySinkContext {}

pub fn (_ EmptySinkContext) description() string { return 'empty event sink' }

struct SinkCell {
	context SinkContext
	emit    fn (&SinkContext, u64, DebugEvent) = ignore_event
}

pub struct EventSink implements IClone, Drop {
mut:
	cells []arc.Arc[SinkCell]
}

pub fn event_sink(context SinkContext, emit fn (&SinkContext, u64, DebugEvent)) EventSink {
	return EventSink{ cells: [arc.new(SinkCell{ context: context, emit: emit })] }
}

pub fn (s &EventSink) clone() EventSink {
	if s.cells.len == 0 { return EventSink{} }
	return EventSink{ cells: [s.cells[0].clone()] }
}

pub fn (mut s EventSink) drop() {
	for i in 0 .. s.cells.len { s.cells[i].drop() }
	s.cells = []arc.Arc[SinkCell]{}
}

fn (s &EventSink) emit(id u64, event DebugEvent) {
	if s.cells.len > 0 { s.cells[0].get().emit(&s.cells[0].get().context, id, event) }
}

pub struct SessionOwner implements IClone {
pub:
	key  string
	sink EventSink
}

pub fn session_owner(key string, sink EventSink) SessionOwner {
	return SessionOwner{ key: key, sink: sink }
}

// Opaque imported JVM/trace owners retain their actual typed native context.
pub interface BackendContext {
	description() string
}

struct BackendCell {
	context BackendContext
}

pub struct BackendHandle implements IClone, Drop {
mut:
	cells []arc.Arc[BackendCell]
}

pub fn backend_handle(context BackendContext) BackendHandle {
	return BackendHandle{ cells: [arc.new(BackendCell{ context: context })] }
}

pub fn (h &BackendHandle) clone() BackendHandle {
	if h.cells.len == 0 { return BackendHandle{} }
	return BackendHandle{ cells: [h.cells[0].clone()] }
}

pub fn (h &BackendHandle) present() bool { return h.cells.len > 0 }

pub fn (h &^a BackendHandle) context[^a]() !&^a BackendContext {
	if h.cells.len == 0 { return failure(.unavailable, 'backend unavailable') }
	return &h.cells[0].get().context
}

pub fn (mut h BackendHandle) drop() {
	for i in 0 .. h.cells.len { h.cells[i].drop() }
	h.cells = []arc.Arc[BackendCell]{}
}

pub struct OptionalThreadsResult {
pub:
	present bool
	result  ?JvmThreadsResult
	error   ?DapError
}

pub struct OptionalAbortState {
pub:
	value ?AbortState
}

pub struct ProgressSink implements IClone, Drop {
pub mut:
	context BackendHandle
	emit    fn (&BackendHandle, TraceProgress) = no_progress
}

fn no_progress(_ &BackendHandle, _ TraceProgress) {}

fn ignore_event(_ &SinkContext, _ u64, _ DebugEvent) {}

fn (link &JdwpLink) resource_id() u64 { return link.handle }

fn (mut build CargoBuild) drop() {
	build.owner.sink.drop()
	build.owner = SessionOwner{}
	build.cwd = ''
	build.args = []string{}
	build.filter = j_null()
}

pub fn (mut sink ProgressSink) drop() { sink.context.drop() }
