module dapmanager

// Native supporting state for the selected manager's imported Session methods.
// These are the exact ticket/release rules in pinned session::Suspension/Stops
// and kotlin_lsp::Quirks; no adapter I/O or event-loop implementation is hidden
// here. The event-loop dependency records stops through the public methods.
struct ThreadStop implements IClone {
	id     i64
	ticket u64
}

struct StopState {
mut:
	ticket        u64
	threads       []ThreadStop
	all           ?u64
	known_ticket  u64
	known_threads []i64
	step_pending  bool
}

fn (stop_state &StopState) latest() ?u64 {
	mut latest := stop_state.all
	if stop_state.threads.len > 0 {
		t := stop_state.threads.last().ticket
		if current := latest {
			if t > current { latest = t }
		} else {
			latest = t
		}
	}
	return latest
}

fn (stop_state &StopState) suspended() bool {
	return stop_state.all != none || stop_state.threads.len > 0
}

fn (stop_state &StopState) stopped_thread() ?i64 {
	latest := stop_state.latest() or { return none }
	for stop in stop_state.threads { if stop.ticket == latest { return stop.id } }
	return none
}

fn (mut stop_state StopState) release(thread_id ?i64, every bool, upto u64) bool {
	before_latest := stop_state.latest()
	before_all := stop_state.all
	before_count := stop_state.threads.len
	mut clear := every || thread_id == none
	if all := stop_state.all {
		if all <= upto { clear = true }
	}
	if clear {
		if all := stop_state.all {
			if all <= upto { stop_state.all = none }
		}
		stop_state.threads = stop_state.threads.filter(it.ticket > upto)
	} else if id := thread_id {
		stop_state.threads = stop_state.threads.filter(it.id != id || it.ticket > upto)
	}
	changed := stop_state.all != before_all || stop_state.threads.len != before_count
	now := stop_state.latest()
	if now != none && now != before_latest { stop_state.ticket++ }
	return changed
}

fn (stop_state &StopState) superseded(thread_id i64, every bool, after u64) bool {
	if all := stop_state.all {
		if all > after { return true }
	}
	for stop in stop_state.threads {
		if stop.ticket > after && (every || stop.id == thread_id) { return true }
	}
	return false
}

fn (mut stop_state StopState) see_threads(ticket u64, ids &[]i64) {
	if ticket > stop_state.known_ticket {
		stop_state.known_ticket = ticket
		stop_state.known_threads = []i64{}
	}
	if ticket == stop_state.known_ticket {
		for id in ids { if id !in stop_state.known_threads { stop_state.known_threads << id } }
	}
}

pub fn (s &Session) record_stop(thread_id ?i64, all_threads bool) {
	mut stop_state := <-s.cell.get().stops
	stop_state.ticket++
	if id := thread_id {
		if all_threads {
			stop_state.all = stop_state.ticket
		} else {
			stop_state.threads = stop_state.threads.filter(it.id != id)
			stop_state.threads << ThreadStop{ id: id, ticket: stop_state.ticket }
		}
	} else {
		stop_state.all = stop_state.ticket
	}
	if s.cell.get().adapter == 'kotlin-lsp' {
		mut ids := []i64{}
		if id := thread_id { ids << id }
		stop_state.see_threads(stop_state.ticket, &ids)
	}
	s.cell.get().stops <- stop_state
}

// The imported event loop calls this for a DAP continued event. Like Rust's
// Suspension, state removal and notification share the stop gate.
pub fn (s &Session) record_continued(thread_id ?i64, all_threads bool) {
	mut stop_state := <-s.cell.get().stops
	stop_state.release(thread_id, all_threads, ~u64(0))
	s.emit(DebugEvent{ kind: .continued, thread_id: thread_id or { i64(0) }, all_threads_continued: all_threads })
	s.cell.get().stops <- stop_state
	s.release_trace_done()
}

pub fn (s &Session) check_thread(thread_id i64) ! {
	if s.cell.get().adapter != 'kotlin-lsp' { return }
	mut stop_state := <-s.cell.get().stops
	defer { s.cell.get().stops <- stop_state }
	if stop_state.suspended() && stop_state.known_ticket == stop_state.ticket && stop_state.known_threads.len > 0 && thread_id !in stop_state.known_threads {
		return failure(.invalid, 'thread_id ${thread_id} belongs to an earlier stop')
	}
}

fn (s &Session) finish_resume(ticket u64, thread_id i64, all bool) {
	mut stop_state := <-s.cell.get().stops
	superseded := stop_state.superseded(thread_id, all, ticket)
	released := stop_state.release(thread_id, all, ticket)
	if released && !superseded {
		s.emit(DebugEvent{ kind: .continued, thread_id: thread_id, all_threads_continued: all })
	}
	s.cell.get().stops <- stop_state
	s.release_trace_done()
}

fn (s &Session) release_trace_done() {
	mut cancel := s.cell.get().ended.clone()
	defer { cancel.drop() }
	s.operation(.release_trace_done, obj(), &cancel) or {}
}

fn (s &Session) step_sent() {
	if s.cell.get().adapter == 'kotlin-lsp' {
		mut stop_state := <-s.cell.get().stops
		stop_state.step_pending = true
		s.cell.get().stops <- stop_state
	}
}

fn (s &Session) resume_sent() {
	if s.cell.get().adapter == 'kotlin-lsp' {
		mut stop_state := <-s.cell.get().stops
		stop_state.step_pending = false
		s.cell.get().stops <- stop_state
	}
}

pub fn (s &Session) stop_reason(reason string) string {
	if s.cell.get().adapter != 'kotlin-lsp' { return reason }
	mut stop_state := <-s.cell.get().stops
	stepped := stop_state.step_pending
	stop_state.step_pending = false
	s.cell.get().stops <- stop_state
	return if stepped && reason == 'breakpoint' { 'step' } else { reason }
}

fn (s &Session) saw_threads(ticket u64, threads &[]ThreadInfo) {
	if s.cell.get().adapter == 'kotlin-lsp' {
		mut stop_state := <-s.cell.get().stops
		mut ids := []i64{}
		for t in threads { ids << t.id }
		stop_state.see_threads(ticket, &ids)
		s.cell.get().stops <- stop_state
	}
}
