module dapmanager

import sync.arc
import net
import time
import x.json2

struct OwnerBreakpoints implements IClone {
mut:
	lines     map[string][]Breakpoint
	functions []FunctionBreakpoint
	data      []DataBreakpoint
}

struct ManagerState {
mut:
	sessions          []Session
	order             []u64
	breakpoints       map[string]OwnerBreakpoints
	states            map[string][]BreakpointState
	exception_choices map[string]bool
	exception_classes []ExceptionClassBreakpoint
	stopping          []Session
	jvm_finder        BackendHandle
}

struct DependencyCell {
	services Dependencies
}

struct ManagerCell implements Drop {
mut:
	state    chan ManagerState
	services arc.Arc[DependencyCell]
}

pub struct DebugManager implements IClone, Drop {
	cell arc.Arc[ManagerCell]
}

pub struct WeakDebugManager implements IClone, Drop {
	cell arc.Weak[ManagerCell]
}

pub fn new() DebugManager { return with_launcher(Dependencies{}) }

pub fn with_launcher(services Dependencies) DebugManager {
	state := chan ManagerState{cap: 1}
	state <- ManagerState{}
	return DebugManager{ cell: arc.new(ManagerCell{ state: state, services: arc.new(DependencyCell{ services: services }) }) }
}

pub fn (m &DebugManager) clone() DebugManager { return DebugManager{ cell: m.cell.clone() } }

pub fn (m &DebugManager) downgrade() WeakDebugManager {
	return WeakDebugManager{ cell: m.cell.downgrade() }
}

pub fn (m &WeakDebugManager) clone() WeakDebugManager {
	return WeakDebugManager{ cell: m.cell.clone() }
}

pub fn (m &WeakDebugManager) upgrade() ?DebugManager {
	h := m.cell.upgrade() or { return none }
	return DebugManager{ cell: h }
}

pub fn (mut m WeakDebugManager) drop() { m.cell.drop() }

pub fn (mut m DebugManager) drop() { m.cell.drop() }

fn (mut c ManagerCell) drop() {
	mut st := <-c.state
	for i in 0 .. st.sessions.len {
		st.sessions[i].cell.get().ended.cancel()
		st.sessions[i].drop()
	}
	for i in 0 .. st.stopping.len { st.stopping[i].drop() }
	st.sessions = []Session{}
	st.stopping = []Session{}
	st.jvm_finder.drop()
	c.state.close()
	c.services.drop()
}

fn (m &DebugManager) deps() &Dependencies { return &m.cell.get().services.get().services }

pub fn (m &DebugManager) set_jvm_finder(finder BackendHandle) {
	mut st := <-m.cell.get().state
	mut old := st.jvm_finder.clone()
	st.jvm_finder = finder
	m.cell.get().state <- st
	old.drop()
}

const debug_session_ids = arc.new_atomic(u64(1))

fn (m &DebugManager) next_id() u64 { return debug_session_ids.add(1) }

pub fn (m &DebugManager) session(id u64) !Session {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	for i in 0 .. st.sessions.len { if st.sessions[i].id() == id { return st.sessions[i].clone() } }
	return no_session(id)
}

fn (m &DebugManager) live_sessions() []Session {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	mut result := []Session{}
	for id in st.order {
		for i in 0 .. st.sessions.len {
			if st.sessions[i].id() == id {
				result << st.sessions[i].clone()
				break
			}
		}
	}
	return result
}

fn drop_sessions(mut sessions []Session) {
	for i in 0 .. sessions.len { sessions[i].drop() }
	sessions.clear()
}

fn (m &DebugManager) configured_sessions(owner string) []Session {
	mut live := m.live_sessions()
	defer { drop_sessions(mut live) }
	mut result := []Session{}
	for i in 0 .. live.len {
		if live[i].owner_key() == owner {
			snap := live[i].snapshot()
			if snap.configured && !snap.closed { result << live[i].clone() }
		}
	}
	return result
}

pub fn (m &DebugManager) sessions(owner ?string) []SessionInfo {
	mut live := m.live_sessions()
	defer { drop_sessions(mut live) }
	mut result := []SessionInfo{}
	for i in 0 .. live.len {
		if key := owner {
			if key != live[i].owner_key() { continue }
		}
		result << SessionInfo{ id: live[i].id(), name: live[i].cell.get().name.clone(), adapter: live[i].adapter(), parent: live[i].cell.get().parent }
	}
	return result
}

pub fn (m &DebugManager) session_suspended(id u64) ?bool {
	mut s := m.session(id) or { return none }
	defer { s.drop() }
	return s.snapshot().suspended
}

pub fn (m &DebugManager) stopped_thread(id u64) ?i64 {
	mut s := m.session(id) or { return none }
	defer { s.drop() }
	return s.snapshot().stopped_thread
}

pub fn (m &DebugManager) stored_breakpoints(owner string, path string) []Breakpoint {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	b := owner_entry(&st, owner)
	return owned_lines(&b.lines, path)
}

fn (m &DebugManager) function_breakpoints(owner string) []FunctionBreakpoint {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	b := owner_entry(&st, owner)
	return b.functions.clone()
}

fn (m &DebugManager) data_breakpoints(owner string) []DataBreakpoint {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	b := owner_entry(&st, owner)
	return b.data.clone()
}

pub fn (m &DebugManager) breakpoints(owner string) (map[string][]Breakpoint, []FunctionBreakpoint, []DataBreakpoint) {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	b := owner_entry(&st, owner)
	return b.lines.clone(), b.functions.clone(), b.data.clone()
}

pub fn (m &DebugManager) forget_breakpoints(owner string) {
	mut st := <-m.cell.get().state
	st.breakpoints.delete(owner)
	m.cell.get().state <- st
}

pub fn (m &DebugManager) breakpoint_states(path string) []BreakpointState {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	for key, list in st.states { if key == path { return list.clone() } }
	return []BreakpointState{}
}

fn (m &DebugManager) save_states(path string, states []BreakpointState) {
	mut st := <-m.cell.get().state
	st.states[path] = states
	m.cell.get().state <- st
}

struct PendingRestore implements IClone {
mut:
	files     []string
	functions bool
	data      bool
}

struct SessionState {
mut:
	caps                      json2.Any = json2.Any(map[string]json2.Any{})
	configured                bool
	closed                    bool
	terminated                bool
	launched                  bool
	initialized               bool
	output_drained            bool = true
	debugpy_version_unchecked bool
	debuggee_pid              i64
	stop_force                bool
	jvm_inspector             BackendHandle
	stream_tracer             BackendHandle
	exception_classes         BackendHandle
	mirror                    []SourceMirror
	jdwp_link                 []JdwpLink
	run                       ?u64
	launch_type               ?string
	attach_target             ?JdwpTarget
	listen_relay              bool
	jvm_located               bool
	pending_restore           PendingRestore
}

pub struct SessionSnapshot implements IClone {
pub:
	configured     bool
	closed         bool
	terminated     bool
	launched       bool
	initialized    bool
	suspended      bool
	stopped_thread ?i64
	stop_seq       u64
	debuggee_pid   i64
	stop_force     bool
	jvm_inspector  bool
	stream_tracer  bool
	launch_type    ?string
	run            ?u64
	listen_relay   bool
}

struct SessionCell implements Drop {
mut:
	id             u64
	owner          SessionOwner
	name           string
	adapter        string
	parent         ?u64
	request        string
	spec           AdapterSpec
	port           ?u16
	notebook_cells ?string
	connection     u64
	state          chan SessionState
	stops          chan StopState
	exception_gate chan bool
	services       arc.Arc[DependencyCell]
	startup_cancel CancellationToken
	ended          CancellationToken
}

pub struct Session implements IClone, Drop {
	cell arc.Arc[SessionCell]
}

pub fn (s &Session) clone() Session { return Session{ cell: s.cell.clone() } }

pub fn (mut s Session) drop() { s.cell.drop() }

fn (mut c SessionCell) drop() {
	c.ended.cancel()
	c.startup_cancel.cancel()
	mut st := <-c.state
	mut mirrors := []u64{}
	for mirror in st.mirror { mirrors << mirror.handle }
	mut links := []u64{}
	for i in 0 .. st.jdwp_link.len { links << st.jdwp_link[i].resource_id() }
	c.services.get().services.release_resources(&c.services.get().services.context, SessionResources{ connection: c.connection, mirrors: mirrors, jdwp_links: links })
	st.jvm_inspector.drop()
	st.stream_tracer.drop()
	st.exception_classes.drop()
	for i in 0 .. st.jdwp_link.len { st.jdwp_link[i].inspector.drop() }
	st.jdwp_link = []JdwpLink{}
	c.state.close()
	_ = <-c.stops
	c.stops.close()
	c.exception_gate.close()
	c.owner.sink.drop()
	c.owner = SessionOwner{}
	c.services.drop()
	c.startup_cancel.drop()
	c.ended.drop()
	c.name = ''
	c.adapter = ''
	c.request = ''
	c.spec = AdapterSpec{}
	c.notebook_cells = none
}

fn (s &Session) deps() &Dependencies { return &s.cell.get().services.get().services }

pub fn (s &Session) id() u64 { return s.cell.get().id }

pub fn (s &Session) connection() u64 { return s.cell.get().connection }

pub fn (s &Session) adapter() string { return s.cell.get().adapter.clone() }

pub fn (s &Session) owner_key() string { return s.cell.get().owner.key.clone() }

pub fn (s &Session) snapshot() SessionSnapshot {
	mut stops := <-s.cell.get().stops
	suspended := stops.suspended()
	stopped_thread := stops.stopped_thread()
	stop_seq := stops.ticket
	s.cell.get().stops <- stops
	mut st := <-s.cell.get().state
	defer { s.cell.get().state <- st }
	return SessionSnapshot{ configured: st.configured, closed: st.closed, terminated: st.terminated, launched: st.launched, initialized: st.initialized, suspended: suspended, stopped_thread: stopped_thread, stop_seq: stop_seq, debuggee_pid: st.debuggee_pid, stop_force: st.stop_force, jvm_inspector: st.jvm_inspector.present(), stream_tracer: st.stream_tracer.present(), launch_type: st.launch_type, run: st.run, listen_relay: st.listen_relay }
}

pub fn (s &Session) startup_cancelled() bool { return s.cell.get().startup_cancel.is_cancelled() }

pub fn (s &Session) ended() bool { return s.cell.get().ended.is_cancelled() }

pub fn (s &Session) mark_closed() {
	mut st := <-s.cell.get().state
	st.closed = true
	s.cell.get().state <- st
	s.cell.get().ended.cancel()
}

pub fn (s &Session) mark_terminated() {
	mut st := <-s.cell.get().state
	st.terminated = true
	s.cell.get().state <- st
}

pub fn (s &Session) mark_initialized() {
	mut st := <-s.cell.get().state
	st.initialized = true
	s.cell.get().state <- st
}

pub fn (s &Session) set_debuggee_pid(pid i64) {
	mut st := <-s.cell.get().state
	st.debuggee_pid = pid
	s.cell.get().state <- st
}

pub fn (s &Session) set_caps(caps json2.Any) {
	mut st := <-s.cell.get().state
	st.caps = caps
	s.cell.get().state <- st
}

pub fn (s &Session) caps() json2.Any {
	mut st := <-s.cell.get().state
	defer { s.cell.get().state <- st }
	return j_clone(&st.caps)
}

pub fn (s &Session) supports(cap string) bool {
	caps := s.caps()
	return j_flag(&caps, cap)
}

fn (s &Session) takes(path string) bool {
	return !path.starts_with(notebook_cell_scheme) || if prefix := s.cell.get().notebook_cells {
		path.starts_with(prefix)
	} else {
		false
	}
}

pub fn (s &Session) emit(event DebugEvent) { s.cell.get().owner.sink.emit(s.id(), event) }

fn (s &Session) request(command string, arguments json2.Any, timeout time.Duration) !json2.Any {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return s.deps().request(&s.deps().context, s, command, arguments, timeout, &cancel)
}

fn (s &Session) send(command string, arguments json2.Any, cancel &CancellationToken) !u64 {
	return s.deps().send_request(&s.deps().context, s, command, arguments, cancel)
}

fn (s &Session) wait(ticket u64, cancel &CancellationToken) !json2.Any {
	return s.deps().wait_reply(&s.deps().context, s, ticket, cancel) or {
		if as_dap_error(err).kind == .reply_dropped {
			return failure(.closed, 'debug adapter connection closed')
		}
		return err
	}
}

fn (s &Session) operation(operation SessionOperation, arguments json2.Any, cancel &CancellationToken) !json2.Any {
	return s.deps().session_operation(&s.deps().context, s, operation, arguments, cancel)
}

fn (s &Session) send_breakpoints(path string, breakpoints &[]Breakpoint, temp_line ?u32) ![]BreakpointState {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return s.deps().send_breakpoints(&s.deps().context, s, path, breakpoints, temp_line, &cancel)
}

fn (s &Session) send_function_breakpoints(list &[]FunctionBreakpoint) ![]BreakpointState {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return s.deps().send_function_breakpoints(&s.deps().context, s, list, &cancel)
}

fn (s &Session) send_data_breakpoints(list &[]DataBreakpoint) ![]BreakpointState {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return s.deps().send_data_breakpoints(&s.deps().context, s, list, &cancel)
}

fn (s &Session) is_page() bool {
	snap := s.snapshot()
	return s.cell.get().adapter == 'js-debug' && s.cell.get().parent != none && (snap.launch_type or { '' }) in [
		'pwa-chrome',
		'pwa-msedge',
	]
}

fn native_free_port() !u16 {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0') or { return err }
	defer { listener.close() or {} }
	address := listener.addr() or { return err }
	return address.port() or { return err }
}

pub fn (s &Session) inspector() BackendHandle {
	mut st := <-s.cell.get().state
	defer { s.cell.get().state <- st }
	return st.jvm_inspector.clone()
}

pub fn (s &Session) tracer() BackendHandle {
	mut st := <-s.cell.get().state
	defer { s.cell.get().state <- st }
	return st.stream_tracer.clone()
}

pub fn (s &Session) exception_backend() BackendHandle {
	mut st := <-s.cell.get().state
	defer { s.cell.get().state <- st }
	return st.exception_classes.clone()
}

// Mirrors the local owner side of imported Session::kill_processes. A caller
// may still retain a Session after it closes; JVM owners must end at close.
pub fn (s &Session) kill_processes() {
	s.cell.get().ended.cancel()
	mut st := <-s.cell.get().state
	mut inspector := st.jvm_inspector.clone()
	st.jvm_inspector.drop()
	st.jvm_inspector = BackendHandle{}
	mut links := []JdwpLink{}
	for i in 0 .. st.jdwp_link.len {
		links << st.jdwp_link[i].clone()
		st.jdwp_link[i].inspector.drop()
	}
	st.jdwp_link = []JdwpLink{}
	s.cell.get().state <- st
	inspector.drop()
	mut handles := []u64{}
	for i in 0 .. links.len {
		handles << links[i].resource_id()
		links[i].inspector.drop()
	}
	if handles.len > 0 {
		s.deps().release_resources(&s.deps().context, SessionResources{ jdwp_links: handles })
	}
	s.deps().kill_processes(&s.deps().context, s) or {}
}
