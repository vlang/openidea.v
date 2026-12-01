module lspmanager

import time

struct StopTransition implements IClone {
	run      ?Running
	starting bool
}

fn (mut state ManagerState) begin_stop(mut s Server, final_stop bool) StopTransition {
	if final_stop { s.restarting = false }
	match s.connection() {
		.ready {
			run := s.running_snapshot()
			s.conn = .stopping
			s.restarting = !final_stop
			s.phase = if s.restarting { .starting } else { .down }
			s.phase_ended()
			return StopTransition{ run: run }
		}
		.starting {
			run := if s.peer != 0 { ?Running(s.running_snapshot()) } else { none }
			s.generation++
			s.start_token.cancel()
			s.conn = .idle
			s.peer = 0
			s.pid = none
			state.queue_cleanup(mut s)
			state.queue_status(mut s, .stopped, '')
			s.restarting = !final_stop
			s.phase = if s.restarting { .starting } else { .down }
			s.phase_ended()
			return StopTransition{ run: run, starting: true }
		}
		else {
			if final_stop {
				state.queue_status(mut s, .stopped, '')
				s.phase = .down
				s.phase_ended()
			}
			return StopTransition{}
		}
	}
}

fn (mut state ManagerState) end_stop(mut s Server, generation u64) bool {
	if s.generation != generation || s.connection() != .stopping { return false }
	s.peer = 0
	s.pid = none
	state.queue_cleanup(mut s)
	state.queue_status(mut s, .stopped, '')
	s.conn = .idle
	s.phase = if s.restarting { .starting } else { .down }
	s.phase_ended()
	return true
}

fn (mut state ManagerState) on_closed(mut s Server, generation u64, code ?int, override ?ClosedDecision) ?ClosedDecision {
	if !s.is_live(generation) { return none }
	decision := if custom := override { custom.clone() } else { s.crash_decision(code) }
	if !decision.active { return none }
	s.start_token.cancel()
	s.peer = 0
	s.pid = none
	state.queue_cleanup(mut s)
	state.queue_status(mut s, decision.status, decision.message.clone())
	s.conn = if decision.retry_after != none { Conn.idle } else { Conn.failed }
	s.phase = .down
	s.phase_ended()
	return decision
}

fn (mut s Server) crash_decision(code ?int) ClosedDecision {
	config := s.effective_config()
	mut message := if s.launch_error_generation == ?u64(s.generation) {
		'${s.name} failed to start: ${s.launch_error}'
	} else if exit := code {
		'${s.name} exited with code ${exit}'
	} else if address := config.connect {
		'${s.name}: the connection to the server (${address}) closed'
	} else {
		'${s.name} terminated unexpectedly'
	}
	s.launch_error = ''
	s.launch_error_generation = none
	tail := s.stderr_tail(5)
	if tail != '' { message += ':\n${tail}' }
	expired := s.reported_expired_build()
	delay := if expired { ?time.Duration(none) } else { s.record_crash() }
	message += if expired {
		'\nThis build has expired; update it to start it again.'
	} else if delay != none {
		'\nRestarting…'
	} else {
		'\nCrashed repeatedly; restart it manually.'
	}
	return ClosedDecision{ retry_after: delay, message: message }
}

fn (m &LspManager) stop_state(id u64, final_stop bool) (StopTransition, bool) {
	mut state := <-m.cell.get().state
	mut server := (state.servers[id] or {
		m.cell.get().state <- state
		return StopTransition{}, false
	}).clone()
	transition := state.begin_stop(mut server, final_stop)
	state.servers[id] = server
	m.cell.get().state <- state
	return transition, true
}

fn (m &LspManager) finish_stop(id u64, generation u64) {
	mut state := <-m.cell.get().state
	mut server := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if state.end_stop(mut server, generation) { state.servers[id] = server }
	m.cell.get().state <- state
}
