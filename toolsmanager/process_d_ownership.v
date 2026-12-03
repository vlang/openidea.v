module toolsmanager

import childprocess
import os
import strings
import time

pub fn (_ &NativeHost) run(command &Command, timeout time.Duration, mode RunMode, cancel &CancellationToken, sink &Sink) !RunResult {
	if mode == .nuget {
		return unavailable('dotnet::nuget_errors (provide Host.run for NuGet diagnostic selection)')
	}
	if cancel.is_cancelled() { return cancelled() }
	mut process := os.new_process(command.program.clone())
	defer { process.close() }
	process.set_args(command.args.clone())
	if childprocess.needs_sh(&command.program) {
		process.filename = '/bin/sh'
		mut args := [command.program.clone()]
		args << command.args.clone()
		process.set_args(args)
	}
	if command.cwd != '' { process.set_work_folder(command.cwd.clone()) }
	mut changes := []childprocess.Change{}
	for key, value in command.env {
		changes << childprocess.Change{ name: key.clone(), value: value.clone() }
	}
	childprocess.prepare(mut process, &changes)
	$if windows {
		process.set_stdin_path('NUL')
	} $else {
		process.set_stdin_path('/dev/null')
	}
	process.set_redirect_stdio()
	childprocess.own_group(mut process)
	process.run()
	if process.pid <= 0 || process.err != '' {
		return failure(.io, 'could not start ${command.program}: ${process.err}')
	}
	mut output := strings.new_builder(512)
	mut stdout_pending := ''
	mut stderr_pending := ''
	mut clock := time.new_stopwatch()
	mut exited := false
	mut exit_at := time.Duration(0)
	mut out_closed := false
	mut err_closed := false
	for {
		if cancel.is_cancelled() {
			childprocess.kill_tree(mut process)
			process.wait()
			return cancelled()
		}
		if !out_closed && process.is_pending(.stdout) {
			if chunk := process.pipe_read(.stdout) {
				output.write_string(chunk)
				if mode != .quiet { stdout_pending = forward_lines(stdout_pending, &chunk, sink) }
			} else {
				out_closed = true
			}
		}
		if !err_closed && process.is_pending(.stderr) {
			if chunk := process.pipe_read(.stderr) {
				output.write_string(chunk)
				if mode != .quiet { stderr_pending = forward_lines(stderr_pending, &chunk, sink) }
			} else {
				err_closed = true
			}
		}
		if !exited && !process.is_alive() {
			process.wait()
			exited = true
			exit_at = clock.elapsed()
		}
		if !exited && timeout > 0 && clock.elapsed() >= timeout {
			childprocess.kill_tree(mut process)
			process.wait()
			return failure(.unavailable, '${command.program} timed out')
		}
		if exited && ((out_closed && err_closed) || clock.elapsed() >= exit_at + time.second) {
			break
		}
		time.sleep(5 * time.millisecond)
	}
	if mode != .quiet {
		if stdout_pending != '' { line(sink, stdout_pending.clone()) }
		if stderr_pending != '' { line(sink, stderr_pending.clone()) }
	}
	return RunResult{ ok: process.code == 0, output: output.str(), status: process.code.str() }
}

fn forward_lines(previous string, chunk &string, sink &Sink) string {
	mut pending := previous + *chunk
	for {
		index := pending.index('\n') or { break }
		end := if index > 0 && pending[index - 1] == `\r` { index - 1 } else { index }
		line(sink, pending[..end].clone())
		pending = pending[index + 1..].clone()
	}
	return pending
}
