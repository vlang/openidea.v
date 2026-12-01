module gitcli

import childprocess
import os
import rand
import time

pub type Cancellation = fn () bool
pub type LineConsumer = fn (&[]u8)

const kill_grace = 20 * time.millisecond
const poll_interval = 20 * time.millisecond
const capture_stderr_max = 1 << 20

fn never_cancel() bool {
	return false
}

fn discard_line(_ &[]u8) {}

pub fn capture_command(cmd Command, stdin &[]u8, cancel Cancellation, max int, program &string) !Output {
	return capture_with_stdout(&cmd, stdin, cancel, StdoutSink{ max: max }, max, true, program)
}

struct StdoutSink {
	max     int
	lines   bool
	consume LineConsumer = discard_line
}

struct PipeState {
mut:
	content []u8
}

@[heap]
struct Capture {
mut:
	stdout PipeState
	stderr PipeState
}

fn capture_with_stdout(cmd &Command, stdin &[]u8, cancel Cancellation, sink StdoutSink, stderr_max int, fail_on_stderr_overflow bool, program &string) !Output {
	mut capture := &Capture{}
	code := pump_child(cmd, stdin, cancel, program, fn [capture, sink, stderr_max, fail_on_stderr_overflow, program] (stream Stream, chunk &[]u8) ! {
		mut current := capture
		if stream == .stdout {
			if sink.lines {
				for line in current.stdout.feed(chunk, false, false) {
					sink.consume(&line)
				}
			} else {
				current.stdout.append_limited(chunk, sink.max, true, program)!
			}
		} else {
			current.stderr.append_limited(chunk, stderr_max, fail_on_stderr_overflow, program)!
		}
	})!
	if sink.lines {
		if capture.stdout.content.len > 0 {
			sink.consume(&capture.stdout.content)
		}
		capture.stdout.content.clear()
	}
	return Output{ stdout: capture.stdout.content.clone(), stderr: capture.stderr.content.clone(), code: code.value }
}

fn (mut pipe PipeState) append_limited(chunk &[]u8, max int, fail_on_overflow bool, program &string) ! {
	remaining := max - pipe.content.len
	if chunk.len > remaining {
		if fail_on_overflow {
			return problem(.invalid_input, '${*program} output exceeds ${max} bytes')
		}
		if remaining > 0 {
			pipe.content << chunk[..remaining]
		}
	} else {
		pipe.content << *chunk
	}
}

fn (mut pipe PipeState) feed(chunk &[]u8, progress bool, eof bool) [][]u8 {
	mut lines := [][]u8{}
	mut start := 0
	for index, byte in *chunk {
		if byte == `\n` || (progress && byte == `\r`) {
			end := index + if progress { 0 } else { 1 }
			pipe.content << chunk[start..end]
			if pipe.content.len > 0 {
				lines << pipe.content.clone()
				pipe.content.clear()
			}
			start = index + 1
		}
	}
	pipe.content << chunk[start..]
	if eof && pipe.content.len > 0 {
		lines << pipe.content.clone()
		pipe.content.clear()
	}
	return lines
}

struct ExitStatus {
	value ?int
}

type ChunkConsumer = fn (Stream, &[]u8) !

fn pump_child(cmd &Command, stdin &[]u8, cancel Cancellation, program &string, consume ChunkConsumer) !ExitStatus {
	if cancel() {
		return problem(.cancelled, 'cancelled')
	}
	if cmd.program.contains('\x00') || cmd.cwd.contains('\x00') || cmd.args.any(it.contains('\x00')) {
		return problem(.invalid_input, 'a process argument or path contains a NUL byte')
	}
	input_path := make_child_input(stdin, cancel)!
	defer {
		if input_path != os.path_devnull {
			os.rmdir_all(os.dir(input_path.clone())) or {}
		}
	}
	mut child := spawn_child(cmd, &input_path) or { return spawn_error(err, program) }
	defer { child.close() }
	mut out_closed := false
	mut err_closed := false
	mut paused := time.Duration(100 * time.microsecond)
	mut data := []u8{len: 8192}
	for {
		if cancel() {
			child.terminate()
			return problem(.cancelled, 'cancelled')
		}
		if out_closed && err_closed {
			if !child.running() {
				return ExitStatus{ value: child.wait() }
			}
			time.sleep(paused)
			paused = if paused >= poll_interval / 2 { poll_interval } else { paused * 2 }
			continue
		}
		mut progress := false
		for stream in [Stream.stdout, .stderr] {
			if (stream == .stdout && out_closed) || (stream == .stderr && err_closed) {
				continue
			}
			count := child.read_pipe(stream, mut data)
			if count == -1 {
				if stream == .stdout { out_closed = true } else { err_closed = true }
				progress = true
			} else if count < -1 {
				child.terminate()
				return problem(.io, 'could not read ${*program} ${stream}')
			} else if count != 0 {
				chunk := data[..count].clone()
				consume(stream, &chunk) or {
					child.terminate()
					return err
				}
				progress = true
			}
		}
		if !progress {
			time.sleep(poll_interval)
		}
	}
	return ExitStatus{}
}

fn spawn_error(err IError, program &string) IError {
	if err.code() in [2, 3] {
		return problem(.unavailable, 'could not run ${*program}: ${err.msg()}')
	}
	return problem(.io, 'could not run ${*program}: ${err.msg()}')
}

fn make_child_input(bytes &[]u8, cancel Cancellation) !string {
	if bytes.len == 0 {
		return os.path_devnull
	}
	directory := os.join_path(os.temp_dir(), 'openidea-git-input-' + rand.uuid_v4())
	os.mkdir(directory.clone(), mode: 0o700)!
	path := os.join_path(directory, 'stdin')
	write_child_input(&path, bytes, cancel) or {
		os.rmdir_all(directory) or {}
		return err
	}
	return path
}

fn write_child_input(path &string, bytes &[]u8, cancel Cancellation) ! {
	mut file := os.open_file(*path, 'wb', 0o600)!
	defer { file.close() }
	for start := 0; start < bytes.len; start += 65536 {
		if cancel() {
			return problem(.cancelled, 'cancelled')
		}
		end := if bytes.len - start < 65536 { bytes.len } else { start + 65536 }
		count := file.write(bytes[start..end])!
		if count != end - start {
			return problem(.io, 'cannot stage git input')
		}
	}
}

fn prepare_child(cmd &Command, input &string) &os.Process {
	mut child := os.new_process(cmd.program.clone())
	child.set_args(cmd.args.clone())
	if cmd.cwd != '' {
		child.set_work_folder(cmd.cwd.clone())
	}
	child.set_stdin_path(input.clone())
	child.set_redirect_stdio()
	childprocess.prepare(mut child, &cmd.env)
	childprocess.own_group(mut child)
	return child
}
