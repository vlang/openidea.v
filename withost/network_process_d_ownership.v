module withost

import time

pub fn (mut s StoreData) net_request(req Request) !HttpRequest {
	capability := s.sandbox.net_capability(&s.sandbox.context, &req.url, false) or { return invalid(err.msg()) }
	mut grants := s.granted.clone()
	s.require(capability.clone()) or {
		refusal := err
		mut askable := false
		if capability.kind == .net {
			for g in s.granted {
				if capability_covers(&g, &Capability{ kind: .net_ask }) { askable = true }
			}
		}
		mut allowed := false
		if askable {
			answer := s.ask_net(&capability.value) or { return err }
			allowed = answer.value != none
		}
		if !allowed { return refusal }
		grants << capability.clone()
	}
	for header in req.headers {
		if header.value.contains('{{secret:') {
			s.require(Capability{ kind: .secrets }) or { return err }
			break
		}
	}
	if body := req.body {
		if body.len > max_request_body { return invalid('request body larger than 8 MiB') }
	}
	wanted := time.Duration(req.timeout_ms or { u32(30000) }) * time.millisecond
	return HttpRequest{
		method:  req.method.clone()
		url:     req.url.clone()
		headers: req.headers.clone()
		body:    if body := req.body {
			body.clone()
		} else {
			none
		}
		timeout: min(wanted, s.io_timeout())
		grants:  grants
	}
}

pub fn (mut s StoreData) net_fetch(req Request) !HttpResponse {
	request := s.net_request(req) or { return err }
	return s.host.get().fetch(&s.host.get().context, request, &s.cancel) or {
		s.grant_io_error_grace()
		return err
	}
}

pub fn (mut s StoreData) net_fetch_stream(req Request) !Handle {
	request := s.net_request(req) or { return err }
	head := s.host.get().fetch_stream(&s.host.get().context, request, &s.cancel) or {
		s.grant_io_error_grace()
		return err
	}
	return s.push(ResourceSlot{ kind: .response_stream, id: head.id, status: head.status, headers: head.headers.clone() }) or { return err }
}

pub fn (mut s StoreData) websocket_connect(project Handle, req WebSocketRequest) !Handle {
	capability := s.sandbox.net_capability(&s.sandbox.context, &req.url, true) or { return invalid(err.msg()) }
	s.require(capability) or { return err }
	for header in req.headers {
		if header.value.contains('{{secret:') {
			s.require(Capability{ kind: .secrets }) or { return err }
			break
		}
	}
	p := s.resource(project, .project) or { return err }
	id := s.host.get().websocket_connect(&s.host.get().context, &p.project.root, req, min(websocket_handshake_timeout, s.io_timeout())) or {
		s.grant_io_error_grace()
		return err
	}
	return s.push(ResourceSlot{ kind: .websocket, id: id }) or { return err }
}

pub fn (s &StoreData) websocket_id(handle Handle) !u64 {
	entry := s.resource(handle, .websocket) or { return err }
	return entry.id
}

pub fn (s &StoreData) websocket_send(handle Handle, bytes []u8) ! {
	entry := s.resource(handle, .websocket) or { return err }
	s.host.get().websocket_send(&s.host.get().context, entry.id, bytes) or { return err }
}

pub fn (s &StoreData) websocket_drain(handle Handle, limit u32) !WebSocketBatch {
	entry := s.resource(handle, .websocket) or { return err }
	return s.host.get().websocket_drain(&s.host.get().context, entry.id, int(limit)) or { return err }
}

pub fn (s &StoreData) websocket_close(handle Handle) ! {
	entry := s.resource(handle, .websocket) or { return err }
	s.host.get().websocket_close(&s.host.get().context, entry.id) or { return err }
}

pub fn (mut s StoreData) websocket_drop(handle Handle) ! {
	s.release(handle, .websocket) or { return err }
}

pub fn (s &StoreData) response_status(handle Handle) !u16 {
	entry := s.resource(handle, .response_stream) or { return err }
	return entry.status
}

pub fn (s &StoreData) response_headers(handle Handle) ![]Pair {
	entry := s.resource(handle, .response_stream) or { return err }
	return entry.headers.clone()
}

pub fn (mut s StoreData) response_read(handle Handle, max_bytes u32, timeout_ms u32) !BodyChunk {
	entry := s.resource(handle, .response_stream) or { return err }
	timeout := min(time.Duration(timeout_ms) * time.millisecond, s.io_timeout())
	return s.host.get().http_stream_read(&s.host.get().context, entry.id, int(min(max_bytes, u32(1 << 20))), timeout, &s.cancel) or {
		s.grant_io_error_grace()
		return err
	}
}

pub fn (s &StoreData) response_close(handle Handle) ! {
	entry := s.resource(handle, .response_stream) or { return err }
	s.host.get().http_stream_close(&s.host.get().context, entry.id) or { return err }
}

pub fn (mut s StoreData) response_drop(handle Handle) ! {
	s.release(handle, .response_stream) or { return err }
}

pub fn (s &StoreData) secret_set(name string, value string) ! {
	s.require(Capability{ kind: .secrets }) or { return err }
	if name.len > 128 || value.len > 64 << 10 { return invalid('secret name or value too long') }
	v := some(value)
	s.host.get().secret_set(&s.host.get().context, &name, &v) or { return err }
}

pub fn (s &StoreData) secret_delete(name string) ! {
	s.require(Capability{ kind: .secrets }) or { return err }
	s.host.get().secret_set(&s.host.get().context, &name, &MaybeString{}) or { return err }
}

pub fn (s &StoreData) secret_is_set(name string) !bool {
	s.require(Capability{ kind: .secrets }) or { return false }
	return s.host.get().secret_is_set(&s.host.get().context, &name) or { return err }
}

pub fn (s &StoreData) command(cmd ProcessCommand) !ProcessCommand {
	s.require(Capability{ kind: .process, value: cmd.program.clone() }) or { return err }
	if cmd.args.len > max_args {
		return invalid('at most ${max_args} arguments of at most ${max_arg_bytes} bytes')
	}
	for arg in cmd.args {
		if arg.len > max_arg_bytes {
			return invalid('at most ${max_args} arguments of at most ${max_arg_bytes} bytes')
		}
	}
	if cmd.env.len > max_env { return invalid('at most ${max_env} environment variables') }
	for pair in cmd.env {
		if pair.key == '' || pair.key.len > max_env_name || pair.key.contains('=') || pair.key.contains('\x00') {
			return invalid('${pair.key} is not an environment variable name')
		}
		if pair.value.len > max_env_value || pair.value.contains('\x00') {
			return invalid('the value of ${pair.key} is too long or holds a NUL')
		}
	}
	return ProcessCommand{
		program:       cmd.program.clone()
		args:          cmd.args.clone()
		env:           cmd.env.clone()
		approval_root: if root := s.invocation.workspace_root {
			root.clone()
		} else {
			none
		}
	}
}

pub fn (s &StoreData) cwd_of(cwd ?Handle) !MaybeString {
	if handle := cwd {
		p := s.resource(handle, .project) or { return err }
		return some(p.project.root.clone())
	}
	return MaybeString{}
}

pub fn to_chunk(chunk ProcessChunk) ProcessChunk { return chunk }

pub fn to_output(output ProcessOutput) ProcessOutput { return output }

pub fn to_process_options(options ProcessOptions) ProcessOptions { return options }

pub fn (mut s StoreData) process_run(program string, args []string, cwd ?Handle, stdin MaybeString) !ProcessOutput {
	return s.process_run_command(ProcessCommand{ program: program, args: args }, cwd, stdin) or { return err }
}

pub fn (mut s StoreData) process_run_command(cmd ProcessCommand, cwd ?Handle, stdin MaybeString) !ProcessOutput {
	checked := s.command(cmd) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	result := s.host.get().run_process(&s.host.get().context, checked, &directory, &stdin, &s.cancel, s.io_timeout()) or {
		s.grant_io_error_grace()
		return err
	}
	return to_output(result)
}

pub fn (mut s StoreData) process_start(cmd ProcessCommand, cwd ?Handle) !Handle {
	checked := s.command(cmd) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	client := s.client()
	id := s.host.get().start_process(&s.host.get().context, checked, &directory, &client) or { return err }
	return s.push(ResourceSlot{ kind: .child, id: id }) or { return err }
}

pub fn (mut s StoreData) process_run_captured(cmd ProcessCommand, cwd ?Handle, stdin MaybeString, options ?ProcessOptions) !ProcessOutput {
	checked := s.command(cmd) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	result := s.host.get().run_process_with_options(&s.host.get().context, checked, &directory, &stdin, &s.cancel, s.io_timeout(), options) or {
		s.grant_io_error_grace()
		return err
	}
	return to_output(result)
}

pub fn (mut s StoreData) process_start_stream(cmd ProcessCommand, cwd ?Handle, options ?ProcessOptions) !Handle {
	checked := s.command(cmd) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	client := s.client()
	id := s.host.get().start_process_stream(&s.host.get().context, checked, &directory, &client, options) or { return err }
	return s.push(ResourceSlot{ kind: .child, id: id }) or { return err }
}

pub fn (s &StoreData) child_poll(handle Handle, max_bytes u32) !ProcessChunk {
	entry := s.resource(handle, .child) or { return err }
	result := s.host.get().poll_process(&s.host.get().context, entry.id, int(min(max_bytes, u32(max_chunk)))) or { return err }
	return to_chunk(result)
}

pub fn (s &StoreData) child_wait(handle Handle, timeout_ms u32) !ProcessChunk {
	entry := s.resource(handle, .child) or { return err }
	result := s.host.get().wait_process(&s.host.get().context, entry.id, max_chunk, min(time.Duration(timeout_ms) * time.millisecond, s.remaining()), &s.cancel) or { return err }
	return to_chunk(result)
}

pub fn (s &StoreData) child_write(handle Handle, text string) ! {
	if text.len > max_stdin_bytes { return invalid('at most ${max_stdin_bytes} bytes at a time') }
	entry := s.resource(handle, .child) or { return err }
	s.host.get().write_process(&s.host.get().context, entry.id, &text, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) child_close_stdin(handle Handle) ! {
	entry := s.resource(handle, .child) or { return err }
	s.host.get().close_process_stdin(&s.host.get().context, entry.id) or { return err }
}

pub fn (s &StoreData) child_kill(handle Handle) ! {
	entry := s.resource(handle, .child) or { return err }
	s.host.get().kill_process(&s.host.get().context, entry.id) or { return err }
}

pub fn (mut s StoreData) child_drop(handle Handle) ! { s.release(handle, .child) or { return err } }

pub fn (mut s StoreData) ipc_connect(name string) !Handle {
	s.sandbox.validate_ipc(&s.sandbox.context, &name, false) or { return invalid(err.msg()) }
	s.require(Capability{ kind: .ipc, value: name.clone() }) or { return err }
	expanded := s.sandbox.expand_ipc(&s.sandbox.context, &name) or { return invalid(err.msg()) }
	id := s.host.get().ipc_connect(&s.host.get().context, &expanded, &s.cancel, s.remaining()) or { return err }
	return s.push(ResourceSlot{ kind: .connection, id: id }) or { return err }
}

pub fn (s &StoreData) ipc_write(handle Handle, bytes []u8) ! {
	if bytes.len > 1 << 20 { return invalid('at most 1 MiB per write') }
	entry := s.resource(handle, .connection) or { return err }
	s.host.get().ipc_write(&s.host.get().context, entry.id, bytes, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) ipc_read(handle Handle, max_bytes u32, timeout_ms u32) ![]u8 {
	entry := s.resource(handle, .connection) or { return err }
	return s.host.get().ipc_read(&s.host.get().context, entry.id, int(min(max_bytes, u32(1 << 20))), min(time.Duration(timeout_ms) * time.millisecond, s.remaining()), &s.cancel) or { return err }
}

pub fn (s &StoreData) ipc_close(handle Handle) ! {
	entry := s.resource(handle, .connection) or { return err }
	s.host.get().ipc_close(&s.host.get().context, entry.id) or { return err }
}

pub fn (mut s StoreData) ipc_drop(handle Handle) ! {
	s.release(handle, .connection) or { return err }
}

pub fn (s &StoreData) execute(id string, arg MaybeString) !MaybeString {
	s.require_window() or { return err }
	owned := s.host.get().owns_command(&s.host.get().context, &id) or { return err }
	if !owned { s.require(Capability{ kind: .ide_commands }) or { return err } }
	if id.len > 256 { return invalid('command id or argument too long') }
	if value := arg.value {
		if value.len > 64 << 10 { return invalid('command id or argument too long') }
	}
	return s.host.get().execute_command(&s.host.get().context, &s.invocation, &id, &arg, &s.cancel, s.remaining()) or { return err }
}

pub fn (mut s StoreData) begin_loopback(path string) !Handle {
	s.require_window() or { return err }
	client := s.window() or { return err }
	result := s.host.get().begin_loopback(&s.host.get().context, &client, &path) or { return err }
	return s.push(ResourceSlot{ kind: .loopback, id: result.id, uri: result.uri.clone() }) or { return err }
}

pub fn (s &StoreData) loopback_redirect_uri(handle Handle) !string {
	entry := s.resource(handle, .loopback) or { return err }
	return entry.uri.clone()
}

pub fn (mut s StoreData) loopback_wait(handle Handle, timeout_ms u32) !MaybeString {
	s.require_window() or { return err }
	entry := s.resource(handle, .loopback) or { return err }
	started := monotonic_now()
	defer { s.pause_budget(started) }
	return s.host.get().wait_loopback(&s.host.get().context, entry.id, time.Duration(timeout_ms) * time.millisecond, &s.cancel) or { return err }
}

pub fn (mut s StoreData) loopback_drop(handle Handle) ! {
	s.release(handle, .loopback) or { return err }
}
