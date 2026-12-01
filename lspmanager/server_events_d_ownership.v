module lspmanager

import time
import x.json2

struct ServerEvents implements IClone {
mut:
	pending    []Event
	publishing bool
}

fn (mut state ManagerState) queue_event(event Event) {
	id := event.server
	mut events := (state.server_events[id] or { ServerEvents{} }).clone()
	events.pending << event
	state.server_events[id] = events
}

fn (mut state ManagerState) queue_status(mut s Server, status ServerStatus, message string) {
	if s.status == status && s.start_error == message {
		return
	}
	s.status = status
	s.start_error = message.clone()
	label := if name := s.display_name() { json2.Any(name.clone()) } else { j_null() }
	state.queue_event(Event{
		kind:   'language-server-status'
		server: s.id
		source: s.name.clone()
		value:  obj({
			'status':  json2.Any(status.str())
			'message': if message == '' { j_null() } else { json2.Any(message.clone()) }
			'label':   label
		})
	})
}

fn (mut state ManagerState) queue_cleanup(mut s Server) {
	s.initialized = none
	for task in s.take_progress() {
		state.queue_event(s.progress_event(&task, true))
	}
	s.progress_ended()
	for path in s.take_diagnostic_paths() {
		state.queue_event(s.diagnostics_event(&path, []json2.Any{}))
	}
}

fn (m &LspManager) emit_server(event Event) {
	id := event.server
	mut state := <-m.cell.get().state
	state.queue_event(event)
	m.cell.get().state <- state
	m.publish_server(id)
}

// Only one drainer per server invokes the sink. Reentrant callbacks enqueue
// behind any events that were committed before they ran.
fn (m &LspManager) publish_server(id u64) {
	mut state := <-m.cell.get().state
	mut queue := (state.server_events[id] or { ServerEvents{} }).clone()
	if queue.publishing || queue.pending.len == 0 {
		m.cell.get().state <- state
		return
	}
	queue.publishing = true
	state.server_events[id] = queue.clone()
	m.cell.get().state <- state
	for {
		mut locked := <-m.cell.get().state
		mut next := (locked.server_events[id] or { ServerEvents{} }).clone()
		if next.pending.len == 0 {
			locked.server_events.delete(id)
			m.cell.get().state <- locked
			return
		}
		event := next.pending.pop_left()
		locked.server_events[id] = next
		m.cell.get().state <- locked
		m.emit(event)
	}
}

fn publish_server_worker(manager LspManager, id u64) {
	manager.publish_server(id)
}

pub fn (s &Server) status_value() ServerStatus {
	return s.status
}

fn (mut state ManagerState) starting_status(mut s Server, generation u64) ?CancellationToken {
	if s.generation != generation || !s.is_starting() {
		return none
	}
	state.queue_status(mut s, .starting, '')
	return s.start_cancel_token()
}

fn (mut state ManagerState) refresh_busy_status(mut s Server) {
	s.indexing = s.is_indexing()
	if s.running() {
		status := if s.is_busy() { ServerStatus.busy } else { ServerStatus.ready }
		state.queue_status(mut s, status, '')
	}
}

pub fn (s &Server) is_busy() bool {
	for _, task in s.progress {
		if !task.stalled { return true }
	}
	return s.loading
}

pub fn (s &Server) is_loading() bool {
	return s.loading
}

fn (mut s Server) set_loading(loading bool) bool {
	if s.loading == loading { return false }
	s.loading = loading
	s.phase_ended()
	return true
}

pub fn (s &Server) is_indexing() bool {
	return s.is_busy() && (s.name != 'jdtls' || !s.java_ready)
}

fn (mut s Server) set_java_ready() {
	s.java_ready = true
	s.phase_ended()
}

pub fn (s &Server) has_progress(token &string) bool {
	return *token in s.progress
}

pub fn (s &Server) progress_silent(token &string, stale time.Duration) bool {
	if p := s.progress[*token] {
		return p.silent(stale)
	}
	return false
}

fn (mut s Server) progress_ended() {
	s.phase_ended()
}

fn (mut s Server) phase_ended() {
	s.phase_epoch++
}

pub fn (s &Server) phase_notification() u64 {
	return s.phase_epoch
}

pub fn (m &LspManager) wait_phase(id u64, phase u64, timeout time.Duration, cancel &CancellationToken) bool {
	started := time.sys_mono_now()
	for !cancel.is_cancelled() {
		server := m.server(id) or { return false }
		if server.phase_notification() != phase { return true }
		if elapsed_since(time.sys_mono_now(), started) >= timeout { return false }
		wait_server_tick(started, timeout)
	}
	return false
}

pub fn (m &LspManager) wait_indexed(id u64, timeout time.Duration, cancel &CancellationToken) bool {
	return m.wait_quiescent(id, timeout, cancel, true)
}

pub fn (m &LspManager) wait_idle(id u64, timeout time.Duration, cancel &CancellationToken) bool {
	return m.wait_quiescent(id, timeout, cancel, false)
}

fn (m &LspManager) wait_quiescent(id u64, timeout time.Duration, cancel &CancellationToken, indexing_only bool) bool {
	started := time.sys_mono_now()
	for {
		server := m.server(id) or { return false }
		busy := if indexing_only { server.is_indexing() } else { server.is_busy() }
		if !busy || !server.running() || elapsed_since(time.sys_mono_now(), started) >= timeout {
			return !busy
		}
		if cancel.is_cancelled() { return false }
		wait_server_tick(started, timeout)
	}
	return false
}

fn wait_server_tick(started u64, timeout time.Duration) {
	left := timeout - elapsed_since(time.sys_mono_now(), started)
	if left > 0 {
		time.sleep(if left < 5 * time.millisecond { left } else { 5 * time.millisecond })
	}
}

fn (mut s Server) take_progress() []Progress {
	mut tasks := []Progress{}
	for _, task in s.progress {
		tasks << task.clone()
	}
	s.progress.clear()
	s.loading = false
	s.indexing = false
	s.external_loading = 0
	s.java_ready = false
	return tasks
}

fn (s &Server) progress_event(task &Progress, done bool) Event {
	return Event{
		kind:   'task'
		server: s.id
		value:  obj({
			'id':          json2.Any(task.task)
			'title':       json2.Any(task.title.clone())
			'message':     if !done {
				if message := task.message { json2.Any(message.clone()) } else { j_null() }
			} else {
				j_null()
			}
			'fraction':    if !done {
				if fraction := task.fraction { json2.Any(fraction) } else { j_null() }
			} else {
				j_null()
			}
			'done':        json2.Any(done)
			'cancellable': json2.Any(!done && task.cancel != none)
		})
	}
}

pub fn (m &LspManager) set_server_loading(id u64, generation u64, loading bool) {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if s.is_live(generation) && s.set_loading(loading) {
		state.refresh_busy_status(mut s)
		state.servers[id] = s
	}
	m.cell.get().state <- state
	m.publish_server(id)
}

pub fn (m &LspManager) mark_java_ready(id u64, generation u64) {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if s.is_live(generation) {
		s.set_java_ready()
		s.indexing = s.is_indexing()
		state.servers[id] = s
	}
	m.cell.get().state <- state
}

pub fn (m &LspManager) report_progress(id u64, generation u64, token string, progress Progress) {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if s.is_live(generation) {
		state.queue_event(s.progress_event(&progress, false))
		s.progress[token] = progress
		state.refresh_busy_status(mut s)
		state.servers[id] = s
	}
	m.cell.get().state <- state
	m.publish_server(id)
}

pub fn (m &LspManager) finish_progress(id u64, generation u64, token string) {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if s.is_live(generation) {
		if progress := s.progress[token] {
			state.queue_event(s.progress_event(&progress, true))
			s.progress.delete(token)
			s.progress_ended()
			state.refresh_busy_status(mut s)
			state.servers[id] = s
		}
	}
	m.cell.get().state <- state
	m.publish_server(id)
}
