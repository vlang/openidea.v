module dapmanager

import x.json2

fn session_capabilities(s &Session) DebugCapabilities {
	caps := s.caps()
	mut result := capabilities_from(&caps)
	snap := s.snapshot()
	result.hot_code_replace = s.cell.get().adapter in hot_code_replace_adapters
	result.jvm_memory = s.cell.get().adapter in jvm_memory_adapters
	result.jvm_instances = snap.jvm_inspector
	result.jvm_heap = result.jvm_memory
	result.js_page = s.is_page()
	result.live_evaluate = s.cell.get().adapter == 'js-debug'
	result.stream_trace = s.cell.get().adapter == 'java-debug' && snap.stream_tracer
	return result
}

pub fn (m &DebugManager) capabilities(id u64) !DebugCapabilities {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return session_capabilities(&s)
}

fn session_variables(s &Session, reference i64) ![]Variable {
	body := s.request('variables', json2.Any({
		'variablesReference': json2.Any(reference)
	}), request_timeout) or { return err }
	mut result := []Variable{}
	for v in j_list(&body, 'variables') { result << variable_from(&v) }
	return result
}

fn resolve_in(s &Session, variable Variable) !Variable {
	if !variable.lazy || variable.variables_reference <= 0 { return variable }
	inner := session_variables(s, variable.variables_reference) or { return err }
	if inner.len != 1 { return variable }
	v := inner[0].clone()
	return Variable{
		name:                variable.name.clone()
		value:               v.value.clone()
		type_name:           if t := v.type_name {
			?string(t.clone())
		} else {
			variable.type_name
		}
		evaluate_name:       if n := variable.evaluate_name {
			?string(n.clone())
		} else {
			v.evaluate_name
		}
		variables_reference: v.variables_reference
		lazy:                v.lazy
		memory_reference:    if r := v.memory_reference {
			?string(r.clone())
		} else {
			variable.memory_reference
		}
	}
}

fn resolve_lazy(s &Session, variable Variable) Variable {
	if !variable.lazy { return variable }
	return resolve_in(s, variable.clone()) or { variable }
}

fn resolve_lazy_worker(session Session, variable Variable, out chan Variable) {
	mut s := session
	resolved := resolve_lazy(&s, variable)
	s.drop()
	out <- resolved
}

pub fn (m &DebugManager) variables(id u64, reference i64) ![]Variable {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	vars := session_variables(&s, reference) or { return err }
	if !s.cell.get().spec.resolve_lazy_variables { return vars }
	mut results := []chan Variable{}
	for v in vars {
		ch := chan Variable{cap: 1}
		results << ch
		spawn resolve_lazy_worker(s.clone(), v.clone(), ch)
	}
	mut resolved := []Variable{}
	for ch in results { resolved << <-ch }
	return resolved
}

pub fn (m &DebugManager) resolve_variable(id u64, variable Variable) !Variable {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	return resolve_in(&s, variable)
}

pub fn (m &DebugManager) set_variable(id u64, container i64, name string, evaluate_name ?string, frame_id ?i64, value string) !Variable {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	mut body := j_null()
	if container > 0 && s.supports('supportsSetVariable') {
		body = s.request('setVariable', json2.Any({
			'variablesReference': json2.Any(container)
			'name':               json2.Any(name.clone())
			'value':              json2.Any(value.clone())
		}), request_timeout) or { return err }
	} else if evaluate_name != none && s.supports('supportsSetExpression') {
		expr := evaluate_name.clone()
		mut args := json2.Any({
			'expression': json2.Any(expr.clone())
			'value':      json2.Any(value.clone())
		})
		if f := frame_id { j_put(mut args, 'frameId', json2.Any(f)) }
		body = s.request('setExpression', args, request_timeout) or { return err }
	} else {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` cannot change values')
	}
	return Variable{
		name:                name.clone()
		value:               j_text(&body, 'value') or { value.clone() }
		type_name:           j_nonempty(&body, 'type')
		variables_reference: j_integer(&body, 'variablesReference') or { 0 }
		evaluate_name:       if n := evaluate_name {
			?string(n.clone())
		} else {
			?string(name.clone())
		}
		memory_reference:    memory_reference(&body)
	}
}

pub fn (m &DebugManager) threads(id u64) ![]ThreadInfo {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	ticket := s.snapshot().stop_seq
	body := s.request('threads', j_null(), request_timeout) or { return err }
	mut result := []ThreadInfo{}
	for t in j_list(&body, 'threads') {
		result << ThreadInfo{ id: j_integer(&t, 'id') or { 0 }, name: j_text(&t, 'name') or { '' } }
	}
	s.saw_threads(ticket, &result)
	return result
}

fn stack_request(s &Session, thread_id i64, start u64, levels u64) !json2.Any {
	return s.request('stackTrace', json2.Any({
		'threadId':   json2.Any(thread_id)
		'startFrame': json2.Any(start)
		'levels':     json2.Any(levels)
	}), request_timeout)
}

pub fn (m &DebugManager) stack_trace(id u64, thread_id i64) ![]StackFrame {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.check_thread(thread_id) or { return err }
	mut raw := []json2.Any{}
	if body := stack_request(&s, thread_id, 0, max_frames) {
		raw = j_list(&body, 'stackFrames')
	} else {
		first := as_dap_error(err)
		if first.kind != .failed { return first }
		top := stack_request(&s, thread_id, 0, 1) or { return first }
		total_raw := j_unsigned(&top, 'totalFrames') or { max_frames }
		total := if total_raw < max_frames { total_raw } else { max_frames }
		raw = j_list(&top, 'stackFrames')
		for i := u64(1); i < total; i++ {
			if body := stack_request(&s, thread_id, i, 1) { raw << j_list(&body, 'stackFrames') }
		}
	}
	mut result := []StackFrame{}
	for f in raw {
		mut frame := frame_from(&f)
		frame_copy := frame.clone()
		if path := frame_copy.path {
			if client := s.deps().client_path(&s.deps().context, &s, path) {
				frame.path = client.clone()
			}
		}
		if s.cell.get().adapter == 'kotlin-lsp' { frame.name = frame.name.trim_string_left('at ') }
		result << frame
	}
	return result
}

pub fn (m &DebugManager) scopes(id u64, frame_id i64) ![]Scope {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	body := s.request('scopes', json2.Any({
		'frameId': json2.Any(frame_id)
	}), request_timeout) or { return err }
	mut scopes := []Scope{}
	for sc in j_list(&body, 'scopes') {
		scopes << Scope{ name: j_text(&sc, 'name') or { '' }, variables_reference: j_integer(&sc, 'variablesReference') or { 0 }, expensive: j_flag(&sc, 'expensive') }
	}
	return scopes
}

pub fn (m &DebugManager) evaluate(id u64, frame_id ?i64, expression string) !Variable {
	return m.evaluate_in(id, frame_id, expression, none)
}

pub fn (m &DebugManager) evaluate_in(id u64, frame_id ?i64, expression string, context ?string) !Variable {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	mut ctx := context or { 'repl' }
	if ctx == 'hover' && !s.supports('supportsEvaluateForHovers') { ctx = 'watch' }
	mut args := json2.Any({
		'expression': json2.Any(expression.clone())
		'context':    json2.Any(ctx.clone())
	})
	if f := frame_id { j_put(mut args, 'frameId', json2.Any(f)) }
	body := s.request('evaluate', args, request_timeout) or { return err }
	hint := j_get(&body, 'presentationHint') or { j_null() }
	result := Variable{ name: expression.clone(), value: j_text(&body, 'result') or { '' }, type_name: j_nonempty(&body, 'type'), variables_reference: j_integer(&body, 'variablesReference') or { 0 }, evaluate_name: expression.clone(), lazy: j_flag(&hint, 'lazy'), memory_reference: memory_reference(&body) }
	if !s.cell.get().spec.resolve_lazy_variables { return result }
	return resolve_lazy(&s, result)
}

pub fn (m &DebugManager) completions(id u64, frame_id ?i64, text string, line u32, column u32) ![]DebugCompletion {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if !s.supports('supportsCompletionsRequest') { return []DebugCompletion{} }
	mut args := json2.Any({
		'text':   json2.Any(text)
		'line':   json2.Any(line + 1)
		'column': json2.Any(column + 1)
	})
	if f := frame_id { j_put(mut args, 'frameId', json2.Any(f)) }
	body := s.request('completions', args, request_timeout) or { return err }
	mut result := []DebugCompletion{}
	for t in j_list(&body, 'targets') {
		label := j_nonempty(&t, 'label') or { continue }
		result << DebugCompletion{ label: label, text: j_nonempty(&t, 'text'), kind: j_nonempty(&t, 'type'), detail: j_nonempty(&t, 'detail'), sort_text: j_nonempty(&t, 'sortText') }
	}
	return result
}

pub fn (m &DebugManager) resume(id u64, thread_id i64) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.check_thread(thread_id) or { return err }
	s.resume_sent()
	ticket := s.snapshot().stop_seq
	body := s.request('continue', json2.Any({
		'threadId': json2.Any(thread_id)
	}), request_timeout) or { return err }
	raw := j_get(&body, 'allThreadsContinued') or { json2.Any(true) }
	s.finish_resume(ticket, thread_id, j_bool(&raw) or { true })
}

pub fn (m &DebugManager) pause(id u64, thread_id i64) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.request('pause', json2.Any({
		'threadId': json2.Any(thread_id)
	}), request_timeout) or { return err }
}

pub fn (m &DebugManager) send_input(id u64, text string) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.deps().program_input(&s.deps().context, &s, text) or { return err }
}

pub fn (m &DebugManager) hot_reload(id u64, reason HotReloadReason) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.request('hotReload', json2.Any({
		'reason': json2.Any(reason.str())
	}), request_timeout) or { return err }
}

pub fn (m &DebugManager) hot_restart(id u64) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.request('hotRestart', json2.Any({
		'reason': json2.Any('manual')
	}), request_timeout) or { return err }
}

struct SettledRequest {
pub:
	failed bool
	error  DapError
	value  json2.Any
}

fn as_dap_error(e IError) DapError {
	if e is DapError { return DapError{ kind: e.kind, message: e.message.clone() } }
	return DapError{ kind: .internal, message: e.msg() }
}

fn step_settled(s &Session, sent SettledRequest) !json2.Any {
	if sent.failed {
		s.resume_sent()
		return sent.error
	}
	return sent.value
}

fn step_request(s &Session, command string, args json2.Any) ! {
	if body := s.request(command, args, request_timeout) {
		step_settled(s, SettledRequest{ value: body }) or { return err }
	} else {
		step_settled(s, SettledRequest{ failed: true, error: as_dap_error(err) }) or { return err }
	}
}

pub fn (m &DebugManager) step(id u64, thread_id i64, kind StepKind) ! {
	m.step_with(id, thread_id, kind, json2.Any({
		'threadId': json2.Any(thread_id)
	})) or { return err }
}

pub fn (m &DebugManager) step_instruction(id u64, thread_id i64, kind StepKind) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if !s.supports('supportsSteppingGranularity') {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` cannot step by instruction')
	}
	m.step_with(id, thread_id, kind, json2.Any({
		'threadId':    json2.Any(thread_id)
		'granularity': json2.Any('instruction')
	})) or { return err }
}

fn (m &DebugManager) step_with(id u64, thread_id i64, kind StepKind, args json2.Any) ! {
	command := match kind {
		.over { 'next' }
		.into { 'stepIn' }
		.out { 'stepOut' }
	}
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.check_thread(thread_id) or { return err }
	s.step_sent()
	ticket := s.snapshot().stop_seq
	step_request(&s, command, args) or { return err }
	s.finish_resume(ticket, thread_id, false)
}

pub fn (m &DebugManager) step_in_target(id u64, thread_id i64, target_id i64) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	s.check_thread(thread_id) or { return err }
	s.step_sent()
	ticket := s.snapshot().stop_seq
	step_request(&s, 'stepIn', json2.Any({
		'threadId': json2.Any(thread_id)
		'targetId': json2.Any(target_id)
	})) or { return err }
	s.finish_resume(ticket, thread_id, false)
}

pub fn (m &DebugManager) step_in_targets(id u64, frame_id i64) ![]StepInTarget {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if !s.supports('supportsStepInTargetsRequest') {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` does not support Smart Step Into')
	}
	body := s.request('stepInTargets', json2.Any({
		'frameId': json2.Any(frame_id)
	}), request_timeout) or { return err }
	mut targets := []StepInTarget{}
	for t in j_list(&body, 'targets') { targets << step_in_target_from(&t) }
	return targets
}

pub fn (m &DebugManager) restart_frame(id u64, frame_id i64) ! {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if !s.supports('supportsRestartFrame') {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` cannot reset frames')
	}
	s.request('restartFrame', json2.Any({
		'frameId': json2.Any(frame_id)
	}), request_timeout) or { return err }
}

pub fn (m &DebugManager) read_memory(id u64, reference string, offset i64, count u32) !MemoryBlock {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if !s.supports('supportsReadMemoryRequest') {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` cannot read memory')
	}
	n := if count < max_read { count } else { max_read }
	body := s.request('readMemory', json2.Any({
		'memoryReference': json2.Any(reference)
		'offset':          json2.Any(offset)
		'count':           json2.Any(n)
	}), request_timeout) or { return err }
	return s.deps().memory_block(&s.deps().context, &body, n)
}

fn disassemble_request(s &Session, reference string, offset i64, count u32) !json2.Any {
	return s.request('disassemble', json2.Any({
		'memoryReference':   json2.Any(reference)
		'offset':            json2.Any(0)
		'instructionOffset': json2.Any(offset)
		'instructionCount':  json2.Any(count)
		'resolveSymbols':    json2.Any(true)
	}), request_timeout)
}

fn flatten_instructions(slots &[]InstructionSlot) []Instruction {
	mut out := []Instruction{}
	for s in slots { if i := s.value { out << i.clone() } }
	return out
}

pub fn (m &DebugManager) disassemble(id u64, reference string, before u32, count u32) ![]Instruction {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if !s.supports('supportsDisassembleRequest') {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` cannot disassemble')
	}
	n := if count == 0 {
		u32(1)
	} else if count > max_instructions {
		max_instructions
	} else {
		count
	}
	b := if before < n { before } else { n - 1 }
	if b > 0 {
		if body := disassemble_request(&s, reference.clone(), -i64(b), n) {
			slots := s.deps().instructions(&s.deps().context, &body) or { return err }
			if s.deps().instruction_at(&s.deps().context, &slots, reference.clone(), b) or { return err } {
				return flatten_instructions(&slots)
			}
		}
	}
	body := disassemble_request(&s, reference, 0, n - b) or { return err }
	slots := s.deps().instructions(&s.deps().context, &body) or { return err }
	return flatten_instructions(&slots)
}

pub fn (m &DebugManager) redefine_classes(id u64) !HotSwapResult {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if s.cell.get().adapter !in hot_code_replace_adapters {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` cannot reload changed classes')
	}
	body := s.request('redefineClasses', obj(), hot_swap_timeout) or { return err }
	return hot_swap_result(&body)
}

pub fn (m &DebugManager) data_breakpoint_info(id u64, container i64, name string, frame_id ?i64) !DataBreakpointInfo {
	mut s := m.session(id) or { return err }
	defer { s.drop() }
	if !s.supports('supportsDataBreakpoints') {
		return failure(.unavailable, 'debug adapter `${s.cell.get().adapter}` does not support field watchpoints')
	}
	mut args := json2.Any({
		'name': json2.Any(name)
	})
	if container > 0 { j_put(mut args, 'variablesReference', json2.Any(container)) }
	if f := frame_id { j_put(mut args, 'frameId', json2.Any(f)) }
	body := s.request('dataBreakpointInfo', args, request_timeout) or { return err }
	mut access := []string{}
	for a in j_list(&body, 'accessTypes') { if v := j_string(&a) { access << v.clone() } }
	return DataBreakpointInfo{ data_id: j_text(&body, 'dataId'), description: j_text(&body, 'description') or { '' }, access_types: access }
}
