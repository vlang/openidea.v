module dapmanager

import x.json2

fn owner_entry(st &ManagerState, owner string) OwnerBreakpoints {
	for k, v in st.breakpoints { if k == owner { return v.clone() } }
	return OwnerBreakpoints{}
}

fn owned_lines(lines &map[string][]Breakpoint, path string) []Breakpoint {
	for k, v in lines { if k == path { return v.clone() } }
	return []Breakpoint{}
}

pub fn (m &DebugManager) set_breakpoints(owner string, path string, breakpoints []Breakpoint) ![]BreakpointState {
	mut st := <-m.cell.get().state
	mut b := owner_entry(&st, owner)
	if breakpoints.len == 0 {
		b.lines.delete(path)
	} else {
		b.lines[path.clone()] = breakpoints.clone()
	}
	st.breakpoints[owner.clone()] = b
	m.cell.get().state <- st
	return m.send_file_breakpoints(owner, path, &breakpoints)
}

struct FileBreakpoints implements IClone {
pub:
	path string
	list []Breakpoint
}

pub fn (m &DebugManager) replace_breakpoints(owner string, files map[string][]Breakpoint) ! {
	mut st := <-m.cell.get().state
	mut b := owner_entry(&st, owner)
	mut next := map[string][]Breakpoint{}
	for p, list in files { if list.len > 0 { next[p.clone()] = list.clone() } }
	mut changed := []FileBreakpoints{}
	mut old_paths := b.lines.keys()
	old_paths.sort()
	for path in old_paths { if path !in next { changed << FileBreakpoints{ path: path.clone() } } }
	mut new_paths := next.keys()
	new_paths.sort()
	for path in new_paths {
		list := owned_lines(&next, path.clone())
		old := owned_lines(&b.lines, path.clone())
		if path !in b.lines || list != old {
			changed << FileBreakpoints{ path: path.clone(), list: list }
		}
	}
	b.lines = next
	st.breakpoints[owner.clone()] = b
	m.cell.get().state <- st
	for change in changed {
		m.send_file_breakpoints(owner.clone(), change.path.clone(), &change.list) or { return err }
	}
}

fn (m &DebugManager) send_file_breakpoints(owner string, path string, breakpoints &[]Breakpoint) ![]BreakpointState {
	mut sessions := m.configured_sessions(owner)
	defer { drop_sessions(mut sessions) }
	mut found := false
	mut states := []BreakpointState{}
	for i in 0 .. sessions.len {
		if !sessions[i].takes(path) { continue }
		if sent := sessions[i].send_breakpoints(path.clone(), breakpoints, none) {
			if !found {
				states = sent.clone()
				found = true
			}
		} else {
			if sessions[i].cell.get().adapter == 'kotlin-debug-adapter' { return err }
		}
	}
	if !found { states = unsent(breakpoints) }
	m.save_states(path, states.clone())
	return states
}

pub fn (m &DebugManager) refresh_source_mirrors(owner string) ! {
	mut sessions := m.live_sessions()
	defer { drop_sessions(mut sessions) }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	for i in 0 .. sessions.len {
		if sessions[i].owner_key() != owner { continue }
		mut st := <-sessions[i].cell.get().state
		present := st.mirror.len > 0
		sessions[i].cell.get().state <- st
		if present { sessions[i].operation(.refresh_mirror, obj(), &cancel) or {} }
	}
}

pub fn (m &DebugManager) update_breakpoint_state(path string, index int, bp &json2.Any) bool {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	mut states := []BreakpointState{}
	for k, v in st.states {
		if k == path {
			states = v.clone()
			break
		}
	}
	if index < 0 || index >= states.len { return false }
	old := states[index].clone()
	next := BreakpointState{
		line:     pos(bp, 'line') or { old.line }
		verified: j_flag(bp, 'verified')
		message:  if v := j_text(bp, 'message') {
			?string(v.clone())
		} else {
			old.message
		}
	}
	changed := old != next
	states[index] = next
	st.states[path.clone()] = states
	return changed
}

fn (m &DebugManager) send_exception_breakpoints(s &Session) ! {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	m.send_exception_breakpoints_with_cancel(s, &cancel) or { return err }
}

fn (m &DebugManager) send_exception_breakpoints_with_cancel(s &Session, cancel &CancellationToken) ! {
	caps := s.caps()
	filters := exception_filters_from(&caps)
	mut st := <-m.cell.get().state
	choices := st.exception_choices.clone()
	m.cell.get().state <- st
	enabled := enabled_filters(&filters, &choices, s.adapter())
	s.deps().request(&s.deps().context, s, 'setExceptionBreakpoints', json2.Any({
		'filters': j_values_strings(&enabled)
	}), request_timeout, cancel) or { return err }
}

fn (m &DebugManager) arm_exception_classes(s &Session, force bool) {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	m.arm_exception_classes_with_cancel(s, force, &cancel)
}

fn (m &DebugManager) arm_exception_classes_with_cancel(s &Session, force bool, cancel &CancellationToken) {
	mut st := <-m.cell.get().state
	classes := st.exception_classes.clone()
	m.cell.get().state <- st
	s.deps().arm_exception_classes(&s.deps().context, s, &classes, force, cancel) or {}
}

pub fn (m &DebugManager) exception_filters(owner ?string) []SessionExceptionFilters {
	mut sessions := m.live_sessions()
	defer { drop_sessions(mut sessions) }
	mut result := []SessionExceptionFilters{}
	for i in 0 .. sessions.len {
		mut session := sessions[i].clone()
		defer { session.drop() }
		if key := owner {
			if sessions[i].owner_key() != key { continue }
		}
		caps := sessions[i].caps()
		result << SessionExceptionFilters{ session: sessions[i].id(), adapter: sessions[i].adapter(), filters: exception_filters_from(&caps), classes: sessions[i].deps().exception_support(&sessions[i].deps().context, &session) }
	}
	return result
}

pub fn (m &DebugManager) set_exception_breakpoints(choices map[string]bool) ! {
	mut st := <-m.cell.get().state
	st.exception_choices = choices
	m.cell.get().state <- st
	mut sessions := m.live_sessions()
	defer { drop_sessions(mut sessions) }
	for i in 0 .. sessions.len {
		mut session := sessions[i].clone()
		defer { session.drop() }
		snap := sessions[i].snapshot()
		if !snap.configured || snap.closed { continue }
		caps := sessions[i].caps()
		if exception_filters_from(&caps).len == 0 { continue }
		_ = <-sessions[i].cell.get().exception_gate
		m.send_exception_breakpoints(&session) or {}
		m.arm_exception_classes(&session, false)
		sessions[i].cell.get().exception_gate <- true
	}
}

pub fn (m &DebugManager) set_function_breakpoints(owner string, list []FunctionBreakpoint) ![]BreakpointState {
	mut st := <-m.cell.get().state
	mut b := owner_entry(&st, owner)
	b.functions = list.clone()
	st.breakpoints[owner.clone()] = b
	m.cell.get().state <- st
	mut sessions := m.configured_sessions(owner)
	defer { drop_sessions(mut sessions) }
	mut result := []BreakpointState{}
	mut found := false
	for i in 0 .. sessions.len {
		if !sessions[i].supports('supportsFunctionBreakpoints') { continue }
		if states := sessions[i].send_function_breakpoints(&list) {
			if !found {
				result = states.clone()
				found = true
			}
		}
	}
	if !found {
		mut enabled := []bool{}
		for item in list { enabled << item.enabled }
		return unverified(&enabled)
	}
	return result
}

pub fn (m &DebugManager) set_data_breakpoints(owner string, list []DataBreakpoint) ![]BreakpointState {
	mut st := <-m.cell.get().state
	mut b := owner_entry(&st, owner)
	b.data = list.clone()
	st.breakpoints[owner.clone()] = b
	m.cell.get().state <- st
	mut sessions := m.configured_sessions(owner)
	defer { drop_sessions(mut sessions) }
	mut result := []BreakpointState{}
	mut found := false
	for i in 0 .. sessions.len {
		if !sessions[i].supports('supportsDataBreakpoints') { continue }
		if states := sessions[i].send_data_breakpoints(&list) {
			if !found {
				result = states.clone()
				found = true
			}
		}
	}
	if !found {
		mut enabled := []bool{}
		for item in list { enabled << item.enabled }
		return unverified(&enabled)
	}
	return result
}

struct BreakpointReply {
pub:
	states  []BreakpointState
	failed  bool
	problem DapError
}

fn breakpoint_worker(session Session, path string, list []Breakpoint, temp_line ?u32, cancellation CancellationToken, out chan BreakpointReply) {
	mut s := session
	mut cancel := cancellation
	mut reply := BreakpointReply{}
	if states := s.deps().send_breakpoints(&s.deps().context, &s, path, &list, temp_line, &cancel) {
		reply = BreakpointReply{ states: states }
	} else {
		reply = BreakpointReply{ failed: true, problem: as_dap_error(err) }
	}
	cancel.drop()
	s.drop()
	out <- reply
}

fn parallel_breakpoints(s &Session, files &[]FileBreakpoints) []BreakpointReply {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return parallel_breakpoints_with_cancel(s, files, &cancel)
}

fn parallel_breakpoints_with_cancel(s &Session, files &[]FileBreakpoints, cancel &CancellationToken) []BreakpointReply {
	mut channels := []chan BreakpointReply{}
	for f in files {
		ch := chan BreakpointReply{cap: 1}
		channels << ch
		spawn breakpoint_worker(s.clone(), f.path.clone(), f.list.clone(), none, cancel.clone(), ch)
	}
	mut replies := []BreakpointReply{}
	for ch in channels { replies << <-ch }
	return replies
}

fn (s &Session) restore_file(path string) {
	mut restore_state := <-s.cell.get().state
	if path !in restore_state.pending_restore.files { restore_state.pending_restore.files << path }
	s.cell.get().state <- restore_state
}

pub fn (m &DebugManager) run_to(id u64, thread_id i64, path string, line u32, force bool) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.check_thread(thread_id) or { return err }
	if force { m.suspend_breakpoints(&s, path.clone()) or { return err } }
	mut stored := m.stored_breakpoints(s.owner_key(), path.clone())
	if force {
		for i in 0 .. stored.len { stored[i].enabled = false }
	}
	s.send_breakpoints(path.clone(), &stored, line) or { return err }
	s.restore_file(path)
	m.resume(id, thread_id) or { return err }
}

fn (m &DebugManager) suspend_breakpoints(s &Session, except ?string) ! {
	lines, _, _ := m.breakpoints(s.owner_key())
	mut files := []FileBreakpoints{}
	mut paths := lines.keys()
	paths.sort()
	for path in paths {
		if e := except {
			if path == e { continue }
		}
		list := owned_lines(&lines, path.clone())
		if list.any(it.enabled) { files << FileBreakpoints{ path: path.clone() } }
	}
	replies := parallel_breakpoints(s, &files)
	mut failed := false
	mut problem := DapError{}
	for i, r in replies {
		if r.failed {
			if !failed {
				problem = r.problem.clone()
				failed = true
			}
		} else {
			s.restore_file(files[i].path.clone())
		}
	}
	if failed { return problem }
	if m.function_breakpoints(s.owner_key()).len > 0 && s.supports('supportsFunctionBreakpoints') {
		s.send_function_breakpoints(&[]FunctionBreakpoint{}) or { return err }
		mut st := <-s.cell.get().state
		st.pending_restore.functions = true
		s.cell.get().state <- st
	}
	if m.data_breakpoints(s.owner_key()).len > 0 && s.supports('supportsDataBreakpoints') {
		s.send_data_breakpoints(&[]DataBreakpoint{}) or { return err }
		mut st := <-s.cell.get().state
		st.pending_restore.data = true
		s.cell.get().state <- st
	}
}

pub fn (m &DebugManager) restore_breakpoints(s &Session) {
	mut st := <-s.cell.get().state
	pending := st.pending_restore.clone()
	st.pending_restore = PendingRestore{}
	s.cell.get().state <- st
	mut paths := pending.files.clone()
	paths.sort()
	mut files := []FileBreakpoints{}
	for path in paths {
		files << FileBreakpoints{ path: path.clone(), list: m.stored_breakpoints(s.owner_key(), path.clone()) }
	}
	_ = parallel_breakpoints(s, &files)
	if pending.functions {
		list := m.function_breakpoints(s.owner_key())
		s.send_function_breakpoints(&list) or {}
	}
	if pending.data {
		list := m.data_breakpoints(s.owner_key())
		s.send_data_breakpoints(&list) or {}
	}
}

pub fn (m &DebugManager) force_step_over(id u64, thread_id i64) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.check_thread(thread_id) or { return err }
	m.suspend_breakpoints(&s, none) or { return err }
	m.step(id, thread_id, .over) or { return err }
}
