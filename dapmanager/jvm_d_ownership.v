module dapmanager

import x.json2

pub fn (m &DebugManager) jvm_memory_classes(id u64) !JvmMemoryResult {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().jvm_classes(&s.deps().context, &s)
}

pub fn (m &DebugManager) jvm_heap_dump(id u64, directory string, cancellation CancellationToken) !JvmHeapOutcome {
	mut cancel := cancellation
	defer { cancel.drop() }
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().jvm_heap(&s.deps().context, &s, directory, &cancel)
}

pub fn (m &DebugManager) jvm_thread_dump(id u64, directory ?string) !JvmThreadsResult {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().jvm_threads(&s.deps().context, &s, directory)
}

pub fn (m &DebugManager) debugged_jvm_thread_dump(run u64, pid u32, directory ?string) OptionalThreadsResult {
	mut s := m.jvm_session_of(run, pid) or { return OptionalThreadsResult{} }
	defer { s.drop() }
	reply := s.deps().debugged_threads(&s.deps().context, &s, pid, directory) or { return OptionalThreadsResult{ present: true, error: as_dap_error(err) } }
	return OptionalThreadsResult{ present: true, result: reply }
}

fn (m &DebugManager) jvm_session_of(run u64, pid u32) ?Session {
	mut sessions := m.live_sessions()
	defer { drop_sessions(mut sessions) }
	mut first_linked := -1
	for i in 0 .. sessions.len {
		mut s := sessions[i].clone()
		defer { s.drop() }
		if s.deps().attached_to_run(&s.deps().context, &s, run, pid) {
			if first_linked < 0 { first_linked = i }
			if s.deps().debugs_jvm(&s.deps().context, &s, pid) { return s.clone() }
		}
	}
	if first_linked >= 0 { return sessions[first_linked].clone() }
	for i in 0 .. sessions.len {
		mut s := sessions[i].clone()
		defer { s.drop() }
		if s.deps().debugs_jvm(&s.deps().context, &s, pid) { return s.clone() }
	}
	return none
}

pub fn (m &DebugManager) set_jvm_inspector(id u64, inspector BackendHandle) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if s.ended() { return no_session(id) }
	mut st := <-s.cell.get().state
	mut previous := st.jvm_inspector.clone()
	st.jvm_inspector = inspector
	s.cell.get().state <- st
	previous.drop()
	s.emit(DebugEvent{ kind: .capabilities })
}

pub fn (m &DebugManager) jvm_memory_instances(id u64, class_name string, limit u32) !JvmInstancesResult {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().jvm_instances(&s.deps().context, &s, class_name, limit)
}

pub fn (m &DebugManager) jvm_memory_fields(id u64, object JvmObjectRef) !JvmFieldsResult {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().jvm_fields(&s.deps().context, &s, object)
}

pub fn (m &DebugManager) jvm_memory_referrers(id u64, object JvmObjectRef, limit u32) !JvmReferrersResult {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().jvm_referrers(&s.deps().context, &s, object, limit)
}

pub fn (m &DebugManager) set_stream_tracer(id u64, tracer BackendHandle) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if s.ended() { return no_session(id) }
	mut st := <-s.cell.get().state
	mut previous := st.stream_tracer.clone()
	st.stream_tracer = tracer
	s.cell.get().state <- st
	previous.drop()
	s.emit(DebugEvent{ kind: .capabilities })
}

pub fn (m &DebugManager) stream_trace(id u64, thread_id i64, plan json2.Any, cancellation CancellationToken, progress ProgressSink) !TraceRun {
	mut cancel := cancellation
	defer { cancel.drop() }
	mut sink := progress
	defer { sink.drop() }
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().trace_run(&s.deps().context, m, &s, thread_id, &plan, &cancel, &sink)
}

pub fn (m &DebugManager) stream_trace_abort(id u64) !OptionalAbortState {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return s.deps().trace_abort(&s.deps().context, &s)
}
