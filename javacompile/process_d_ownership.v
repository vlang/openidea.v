module javacompile

import childprocess
import os
import time

pub struct ProcessOutput implements IClone {
pub:
	success   bool
	text      string
	truncated bool
}

pub struct ProcessLine implements IClone {
pub:
	present bool
	text    string
	stderr  bool
}

// A live imported process owns its pipes and process group. next delivers each
// line, finish returns bounded capture, and close must kill/reap abandoned work.
pub interface BuildProcess {
mut:
	next(cancel &CancellationToken) !ProcessLine
	finish(cancel &CancellationToken) !ProcessOutput
	close()
}

pub interface ProcessFactory {
	start(step &BuildStep, cancel &CancellationToken) !BuildProcess
}

pub struct NativeProcessFactory {}

struct NativeProcess implements Drop {
mut:
	process        &os.Process
	pending_stdout string
	pending_stderr string
	queued         []ProcessLine
	capture        string
	truncated      bool
	exited         bool
	ended          bool
	closed         bool
	after_exit     time.StopWatch
}

const max_line_bytes = 1024 * 1024
const max_text_bytes = 32 * 1024 * 1024

pub fn (_ &NativeProcessFactory) start(step &BuildStep, cancel &CancellationToken) !BuildProcess {
	check_cancelled(cancel) or { return err }
	$if windows {
		return failure(.unavailable, 'Windows build execution requires a ProcessFactory with system-code-page output decoding')
	}
	program := program_path(&step.program, &step.env, &step.cwd)
	mut process := os.new_process(program.clone())
	process.set_args(step.args.clone())
	if childprocess.needs_sh(&program) {
		process.filename = '/bin/sh'
		mut args := [program.clone()]
		args << step.args.clone()
		process.set_args(args)
	}
	process.set_work_folder(step.cwd.clone())
	mut changes := []childprocess.Change{}
	for key, value in step.env {
		changes << childprocess.Change{ name: key.clone(), value: value.clone() }
	}
	childprocess.prepare(mut process, &changes)
	process.set_redirect_stdio()
	$if windows {
		process.set_stdin_path('NUL')
	} $else {
		process.set_stdin_path('/dev/null')
	}
	childprocess.own_group(mut process)
	process.run()
	if process.pid <= 0 || process.err != '' {
		detail := process.err.clone()
		process.close()
		return failure(.internal, 'cannot start ${step.program}: ${detail}')
	}
	return NativeProcess{ process: process, after_exit: time.new_stopwatch() }
}

fn program_path(program &string, env &map[string]string, cwd &string) string {
	if os.is_abs_path(*program) { return program.clone() }
	if program.contains('/') || program.contains('\\') { return subdir(cwd, program) }
	mut search := childprocess.host_var_os_in(cwd, &path_key) or { '' }
	for key, value in env {
		if key.to_upper_ascii() == 'PATH' {
			search = value.clone()
			break
		}
	}
	return childprocess.find_executable(program, &search) or { program.clone() }
}

fn (mut process NativeProcess) enqueue(text &string, stderr bool, terminated bool) {
	decoded := lossy_utf8(text)
	line := if terminated { decoded.trim_right('\r\n') } else { decoded.clone() }
	process.queued << ProcessLine{ present: true, text: line.clone(), stderr: stderr }
	if process.capture.len < max_text_bytes {
		full := line + '\n'
		available := max_text_bytes - process.capture.len
		mut at := if full.len < available { full.len } else { available }
		for at > 0 && at < full.len && full[at] & 0xc0 == 0x80 { at-- }
		process.capture += full[..at]
		if at < full.len { process.truncated = true }
	} else {
		process.truncated = true
	}
}

fn (mut process NativeProcess) feed(chunk &string, stderr bool) {
	mut pending := if stderr {
		process.pending_stderr.clone()
	} else {
		process.pending_stdout.clone()
	}
	pending += *chunk
	for {
		if at := pending.index('\n') {
			line := pending[..at + 1].clone()
			process.enqueue(&line, stderr, true)
			pending = pending[at + 1..].clone()
			continue
		}
		if pending.len > max_line_bytes {
			mut at := max_line_bytes
			for at > 0 && pending[at] & 0xc0 == 0x80 { at-- }
			if at == 0 { at = max_line_bytes }
			line := pending[..at].clone()
			process.enqueue(&line, stderr, false)
			pending = pending[at..].clone()
			continue
		}
		break
	}
	if stderr { process.pending_stderr = pending } else { process.pending_stdout = pending }
}

fn (mut process NativeProcess) next(cancel &CancellationToken) !ProcessLine {
	for {
		if cancel.is_cancelled() {
			process.close()
			return failure(.cancelled, 'cancelled')
		}
		if process.queued.len > 0 {
			value := process.queued[0].clone()
			process.queued.delete(0)
			return value
		}
		if process.ended { return ProcessLine{} }
		if !process.exited && !process.process.is_alive() {
			process.process.wait()
			process.exited = true
			process.after_exit.restart()
		}
		mut read := false
		if chunk := process.process.pipe_read(.stdout) {
			process.feed(&chunk, false)
			read = chunk.len > 0
		}
		if chunk := process.process.pipe_read(.stderr) {
			process.feed(&chunk, true)
			read = read || chunk.len > 0
		}
		if process.exited && process.after_exit.elapsed() >= time.second {
			a := process.pending_stdout.clone()
			b := process.pending_stderr.clone()
			if a != '' { process.enqueue(&a, false, true) }
			if b != '' { process.enqueue(&b, true, true) }
			process.pending_stdout = ''
			process.pending_stderr = ''
			process.ended = true
		}
		if !read && !process.ended { time.sleep(5 * time.millisecond) }
	}
	return ProcessLine{}
}

fn (mut process NativeProcess) finish(cancel &CancellationToken) !ProcessOutput {
	check_cancelled(cancel) or {
		process.close()
		return err
	}
	if !process.ended { return failure(.internal, 'process output must be drained before finish') }
	return ProcessOutput{ success: process.process.code == 0, text: process.capture.clone(), truncated: process.truncated }
}

fn (mut process NativeProcess) close() {
	if process.closed { return }
	process.closed = true
	if !process.exited {
		childprocess.kill_tree(mut process.process)
		process.process.wait()
		process.exited = true
	}
	process.process.close()
}

fn (mut process NativeProcess) drop() { process.close() }

const path_key = 'PATH'
