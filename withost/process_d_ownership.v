module withost

import pluginapi
import time

pub fn (s &StoreData) command(cmd pluginapi.ProcessCommand) !pluginapi.ProcessCommand {
	s.require_program(&cmd.program) or { return err }
	if cmd.args.len > max_args {
		return invalid('at most ${max_args} arguments of at most ${max_arg_bytes} bytes')
	}
	for arg in cmd.args {
		if arg.len > max_arg_bytes {
			return invalid('at most ${max_args} arguments of at most ${max_arg_bytes} bytes')
		}
	}
	if cmd.env.len > max_env { return invalid('at most ${max_env} environment variables') }
	for env in cmd.env {
		if env.key.len == 0 || env.key.len > max_env_name || env.key.contains('=') || env.key.contains('\x00') {
			return invalid('${env.key} is not an environment variable name')
		}
		if env.value.len > max_env_value || env.value.contains('\x00') {
			return invalid('the value of ${env.key} is too long or holds a NUL')
		}
	}
	return pluginapi.ProcessCommand{
		program:       cmd.program
		args:          cmd.args
		env:           cmd.env
		approval_root: if s.invocation.workspace_root.present {
			s.invocation.workspace_root.window.clone()
		} else {
			none
		}
	}
}

pub fn (s &StoreData) cwd_of(cwd ?Resource) !pluginapi.Scope {
	if project := cwd {
		root := s.project_root(project) or { return err }
		return pluginapi.Scope{ present: true, window: root }
	}
	return pluginapi.Scope{}
}

pub fn to_chunk(chunk pluginapi.ProcessChunk) pluginapi.ProcessChunk { return chunk }

pub fn to_output(output pluginapi.ProcessOutput) pluginapi.ProcessOutput { return output }

pub fn to_process_options(options pluginapi.ProcessOptions) pluginapi.ProcessOptions {
	return pluginapi.ProcessOptions{ max_output_bytes: options.max_output_bytes, buffer_bytes: options.buffer_bytes }
}

pub fn (mut s StoreData) process_run(program string, args []string, cwd ?Resource, stdin ?string) !pluginapi.ProcessOutput {
	return s.process_run_command(pluginapi.ProcessCommand{ program: program, args: args }, cwd, stdin) or { return err }
}

pub fn (mut s StoreData) process_run_command(command pluginapi.ProcessCommand, cwd ?Resource, stdin ?string) !pluginapi.ProcessOutput {
	cmd := s.command(command) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	input := opt_scope(stdin)
	result := s.host().run_process(cmd, &directory, &input, &s.cancel, s.io_timeout()) or {
		s.grant_io_error_grace()
		return err
	}
	return to_output(result)
}

pub fn (mut s StoreData) process_start(command pluginapi.ProcessCommand, cwd ?Resource) !Resource {
	cmd := s.command(command) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	id := s.host().start_process(cmd, &directory, &s.invocation.client) or { return err }
	return s.push(ChildRes{ id: id }) or {
		s.host().release_process(id)
		return err
	}
}

pub fn (mut s StoreData) process_run_captured(command pluginapi.ProcessCommand, cwd ?Resource, stdin ?string, options ?pluginapi.ProcessOptions) !pluginapi.ProcessOutput {
	cmd := s.command(command) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	input := opt_scope(stdin)
	result := s.host().run_process_with_options(cmd, &directory, &input, &s.cancel, s.io_timeout(), options) or {
		s.grant_io_error_grace()
		return err
	}
	return to_output(result)
}

pub fn (mut s StoreData) process_start_stream(command pluginapi.ProcessCommand, cwd ?Resource, options ?pluginapi.ProcessOptions) !Resource {
	cmd := s.command(command) or { return err }
	directory := s.cwd_of(cwd) or { return err }
	id := s.host().start_process_stream(cmd, &directory, &s.invocation.client, options) or { return err }
	return s.push(ChildRes{ id: id }) or {
		s.host().release_process(id)
		return err
	}
}

pub fn (s &StoreData) child_poll(child Resource, max_bytes u32) !pluginapi.ProcessChunk {
	id := s.resource_id(child, .child) or { return err }
	result := s.host().poll_process(id, int(min(max_bytes, u32(max_chunk)))) or { return err }
	return to_chunk(result)
}

pub fn (s &StoreData) child_wait(child Resource, timeout_ms u32) !pluginapi.ProcessChunk {
	id := s.resource_id(child, .child) or { return err }
	timeout := min(time.Duration(timeout_ms) * time.millisecond, s.remaining())
	result := s.host().wait_process(id, max_chunk, timeout, &s.cancel) or { return err }
	return to_chunk(result)
}

pub fn (s &StoreData) child_write(child Resource, text string) ! {
	if text.len > max_stdin_bytes { return invalid('at most ${max_stdin_bytes} bytes at a time') }
	id := s.resource_id(child, .child) or { return err }
	s.host().write_process(id, &text, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) child_close_stdin(child Resource) ! {
	id := s.resource_id(child, .child) or { return err }
	s.host().close_process_stdin(id) or { return err }
}

pub fn (s &StoreData) child_kill(child Resource) ! {
	id := s.resource_id(child, .child) or { return err }
	s.host().kill_process(id) or { return err }
}

pub fn (mut s StoreData) child_drop(child Resource) ! {
	s.check_resource(child, .child) or { return err }
	s.delete_resource(child) or { return err }
}
