module pluginapi

import os
import sync.arc
import time
import crypto.blake3

pub enum StreamMode {
	tail
	lossless
}

pub enum Stream {
	out
	err
}

struct Pipe implements Drop {
mut:
	fd int = -1
}

fn (mut p Pipe) drop() {
	if p.fd >= 0 {
		os.fd_close(p.fd)
		p.fd = -1
	}
}

fn take_pipe(mut p Pipe) Pipe {
	fd := p.fd
	p.fd = -1
	return Pipe{ fd: fd }
}

struct ProcState {
mut:
	child        &os.Process
	stdin        Pipe
	stdout       []u8
	stderr       []u8
	status       ?int
	readers      int
	waiters      int
	mode         StreamMode
	buffer_limit int
	max_total    u64
	total_stdout u64
	total_stderr u64
	overflow_err ?string
	stopped      bool
}

struct ProcCell implements Drop {
	state  chan ProcState
	resume chan bool
	client Scope
}

pub struct Proc implements IClone, Drop {
	cell arc.Arc[ProcCell]
}

pub fn (p &Proc) clone() Proc { return Proc{ cell: p.cell.clone() } }

pub fn (mut p Proc) drop() { p.cell.drop() }

fn (p &Proc) client_matches(client &string) bool {
	return p.cell.get().client.present && p.cell.get().client.window == *client
}

fn (p &Proc) wake() {
	select {
		p.cell.get().resume <- true {
		}
		else {
		}
	}
}

fn stop_overflowed(mut state ProcState) {
	state.stdin.drop()
	kill_tree(mut state.child)
	if state.status == none {
		state.status = (try_wait_process(mut state.child) or { MaybeInt{ value: -1 } }).value
	}
}

fn (p &Proc) read(pipe Pipe, stream Stream) {
	mut state := <-p.cell.get().state
	state.readers++
	p.cell.get().state <- state
	spawn process_reader(p.clone(), pipe, stream)
}

fn process_reader(proc Proc, pipe Pipe, stream Stream) {
	for {
		mut state := <-proc.cell.get().state
		buffered := if stream == .out { state.stdout.len } else { state.stderr.len }
		limit := if state.waiters > 0 { state.max_total } else { u64(state.buffer_limit) }
		stopped := state.stopped || state.overflow_err != none
		blocked := state.mode == .lossless && u64(buffered) >= limit
		proc.cell.get().state <- state
		if stopped { break }
		if blocked {
			select {
				_ := <-proc.cell.get().resume {
				}
				5 * time.millisecond {
				}
			}
			continue
		}
		data, n := os.fd_read(pipe.fd, 8192)
		if n <= 0 { break }
		mut next := <-proc.cell.get().state
		if next.stopped || next.overflow_err != none {
			proc.cell.get().state <- next
			break
		}
		if next.mode == .lossless {
			if stream == .out {
				next.total_stdout = saturating_add(next.total_stdout, u64(n))
			} else {
				next.total_stderr = saturating_add(next.total_stderr, u64(n))
			}
			total := if stream == .out { next.total_stdout } else { next.total_stderr }
			if total > next.max_total {
				label := if stream == .out { 'stdout' } else { 'stderr' }
				next.overflow_err = 'process ${label} exceeded ${(next.max_total + (1 << 20) - 1) >> 20} MiB limit'
				stop_overflowed(mut next)
				proc.cell.get().state <- next
				proc.wake()
				break
			}
		}
		if stream == .out {
			next.stdout << data.bytes()
			if next.mode == .tail { trim_tail(mut next.stdout) }
		} else {
			next.stderr << data.bytes()
			if next.mode == .tail { trim_tail(mut next.stderr) }
		}
		proc.cell.get().state <- next
	}
	mut state := <-proc.cell.get().state
	state.readers--
	proc.cell.get().state <- state
	proc.wake()
}

fn trim_tail(mut bytes []u8) {
	if bytes.len > max_pending {
		bytes.delete_many(0, bytes.len - max_pending)
		for bytes.len > 0 && (bytes[0] & 0xc0) == 0x80 { bytes.delete(0) }
	}
}

fn (p &Proc) reap() ! {
	mut state := <-p.cell.get().state
	defer { p.cell.get().state <- state }
	if state.status == none {
		status := try_wait_process(mut state.child) or { return failed(err.msg()) }
		if code := status.value {
			state.status = code
			state.stdin.drop()
		}
	}
}

pub fn (p &Proc) kill() {
	mut state := <-p.cell.get().state
	state.stopped = true
	state.stdin.drop()
	if state.status == none {
		kill_tree(mut state.child)
		state.child.wait()
		state.status = state.child.code
	}
	p.cell.get().state <- state
	p.wake()
}

pub fn (p &Proc) chunk(max int) !ProcessChunk {
	mut state := <-p.cell.get().state
	defer {
		p.cell.get().state <- state
		p.wake()
	}
	if message := state.overflow_err { return failed(message.clone()) }
	eof := state.readers == 0
	stdout := take_text(mut state.stdout, max, eof)
	stderr := take_text(mut state.stderr, max, eof)
	drained := eof && state.stdout.len == 0 && state.stderr.len == 0
	return ProcessChunk{
		stdout: stdout
		stderr: stderr
		status: if drained {
			state.status
		} else {
			none
		}
	}
}

fn kill_tree(mut child os.Process) {
	child.signal_pgkill()
	child.signal_kill()
}

fn kill_group(mut child os.Process) {
	child.signal_pgkill()
	time.sleep(50 * time.millisecond)
	kill_tree(mut child)
}

pub fn env_name_eq(a &string, b &string) bool {
	$if windows {
		return a.to_upper() == b.to_upper()
	} $else {
		return *a == *b
	}
}

pub fn append_process_env(inherited &map[string]string, prepared &[]Pair, removed &[]string, add &[]Pair) !map[string]string {
	if add.len > 64 { return invalid('at most 64 environment variables may be added') }
	mut combined := clone_map_string(inherited)
	for key in *removed {
		for name, _ in combined { if env_name_eq(&name, &key) { combined.delete(name) } }
	}
	for pair in *prepared {
		for name, _ in combined { if env_name_eq(&name, &pair.key) { combined.delete(name) } }
		combined[pair.key.clone()] = pair.value.clone()
	}
	for pair in *add {
		if pair.key.len == 0 || pair.key.len > 256 || pair.key.contains_any('=\x00') {
			return invalid('invalid environment variable name ${pair.key}')
		}
		if pair.value.len > 4096 || pair.value.contains('\x00') {
			return invalid('invalid value for environment variable ${pair.key}')
		}
		for name, _ in combined {
			if env_name_eq(&name, &pair.key) {
				return invalid('environment variable ${pair.key} is already inherited and cannot be overridden')
			}
		}
		combined[pair.key.clone()] = pair.value.clone()
	}
	return combined
}

pub fn approve_program(path &string) !ProgramPin {
	canonical_path := canonical(path) or { return err }
	bytes := os.read_bytes(canonical_path.clone()) or { return failed(err.msg()) }
	return ProgramPin{ path: canonical_path, hash: blake3.sum256(bytes).hex() }
}

fn (pin &ProgramPin) verify() !string {
	bytes := os.read_bytes(pin.path.clone()) or { return failed('approved program is unavailable: ${err}') }
	if blake3.sum256(bytes).hex() != pin.hash { return failed('changed since it was approved') }
	return pin.path.clone()
}

pub fn (api &PluginApi) approved_program(program &string) !string {
	return api.approved_program_in_project(program, &Scope{})
}

pub fn (api &PluginApi) approved_program_in_project(program &string, root &Scope) !string {
	cap := 'process:${*program}'
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if root.present {
		key := compound([api.id().clone(), cap.clone(), root.window.clone()])
		if pin := state.project_pins[key] {
			return pin.verify() or { return denied('${cap}: ${err}') }
		}
	}
	key := compound([api.id().clone(), cap.clone()])
	if key !in state.pins {
		return failed('${*program} was not found on PATH when this permission was allowed; clear ${cap} in Settings › Plugins and select it again')
	}
	pin := state.pins[key].clone()
	return pin.verify() or { return denied('${cap}: ${err}') }
}

fn (api &PluginApi) spawn_dir(cwd &Scope) string {
	path := if cwd.present {
		cwd.window.clone()
	} else {
		os.join_path(api.shared.cell.get().data_dir.clone(), api.id().clone())
	}
	os.mkdir_all(path.clone()) or {}
	return path
}

fn launch_process(binary &string, cmd &ProcessCommand, cwd &string, stdin bool) !&os.Process {
	$if windows {
		missing_windows_stdio() or { return err }
	}
	os.signal_ignore(.pipe)
	mut process := os.new_process(binary.clone())
	process.set_args(cmd.args.clone())
	process.set_work_folder(cwd.clone())
	inherited := os.environ()
	environment := append_process_env(&inherited, &[]Pair{}, &[]string{}, &cmd.env) or { return err }
	process.set_environment(environment)
	process.set_redirect_stdio()
	process.use_pgroup = true
	process.run()
	if process.pid <= 0 || process.err.len > 0 { return failed('${*binary}: ${process.err}') }
	if !stdin {
		os.fd_close(process.stdio_fd[0])
		process.stdio_fd[0] = -1
	}
	return process
}

fn (api &PluginApi) process(id u64) !Proc {
	key := compound([api.id().clone(), id.str()])
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if p := state.processes[key] { return p.clone() }
	return not_found('process ${id} is closed or belongs to another plugin')
}

pub fn (api &PluginApi) start_process(cmd ProcessCommand, cwd &Scope, client &Scope) !u64 {
	return api.start_process_stream(cmd, cwd, client, none)
}

pub fn (api &PluginApi) start_process_stream(cmd ProcessCommand, cwd &Scope, client &Scope, options ?ProcessOptions) !u64 {
	approval := if cwd.present {
		cwd.clone()
	} else {
		process_approval_scope(&cmd)
	}
	binary := api.approved_program_in_project(&cmd.program, &approval) or { return err }
	directory := api.spawn_dir(cwd)
	if client.present && api.shared.client_closed(&client.window) { return cancelled() }
	mut shared := <-api.shared.cell.get().state
	mut count := 0
	for key, _ in shared.processes {
		if key.starts_with('${api.id().len}:${*api.id()}') { count++ }
	}
	api.shared.cell.get().state <- shared
	if count >= max_processes {
		return invalid('at most ${max_processes} processes may run at once: release one first')
	}
	mut child := launch_process(&binary, &cmd, &directory, true) or { return err }
	stdout := Pipe{ fd: child.stdio_fd[1] }
	stderr := Pipe{ fd: child.stdio_fd[2] }
	input := Pipe{ fd: child.stdio_fd[0] }
	child.stdio_fd = [-1, -1, -1]!
	mode := if options != none { StreamMode.lossless } else { StreamMode.tail }
	mut buffer_limit := max_pending
	mut max_total := ~u64(0)
	if opts := options {
		buffer_limit = if b := opts.buffer_bytes {
			clamp_int(int(b), 4 << 10, 4 << 20)
		} else {
			default_stream_buffer
		}
		max_total = u64(if b := opts.max_output_bytes {
			clamp_int(int(b), 1 << 20, max_allowed_output)
		} else {
			default_stream_max_total
		})
	}
	state := chan ProcState{cap: 1}
	state <- ProcState{ child: child, stdin: input, mode: mode, buffer_limit: buffer_limit, max_total: max_total }
	proc := Proc{ cell: arc.new(ProcCell{ state: state, resume: chan bool{cap: 1}, client: client.clone() }) }
	proc.read(stdout, .out)
	proc.read(stderr, .err)
	mut all := <-api.shared.cell.get().state
	if client.present && all.closed_clients[client.window] {
		api.shared.cell.get().state <- all
		proc.kill()
		return cancelled()
	}
	id := api.shared.cell.get().next_process.add(1)
	all.processes[compound([api.id().clone(), id.str()])] = proc
	api.shared.cell.get().state <- all
	return id
}

pub fn (api &PluginApi) poll_process(id u64, max int) !ProcessChunk {
	proc := api.process(id) or { return err }
	proc.reap() or { return err }
	return proc.chunk(max)
}

pub fn (api &PluginApi) release_process(id u64) {
	key := compound([api.id().clone(), id.str()])
	mut all := <-api.shared.cell.get().state
	mut found := []Proc{}
	if proc := all.processes[key] {
		found << proc.clone()
		all.processes.delete(key)
	}
	api.shared.cell.get().state <- all
	for p in found { p.kill() }
}

pub fn (api &PluginApi) kill_process(id u64) ! {
	proc := api.process(id) or { return err }
	proc.kill()
}

pub fn (api &PluginApi) close_process_stdin(id u64) ! {
	proc := api.process(id) or { return err }
	proc.reap() or { return err }
	mut state := <-proc.cell.get().state
	defer { proc.cell.get().state <- state }
	if state.status != none { return failed('the process already ended') }
	state.stdin.drop()
}

struct WriteAnswer {
	error_message ?string
}

fn process_writer(proc Proc, pipe Pipe, text string, tx chan WriteAnswer) {
	mut input := pipe
	result := write_pipe(input.fd, &text)
	mut state := <-proc.cell.get().state
	if state.status == none && !state.stopped { state.stdin = take_pipe(mut input) }
	proc.cell.get().state <- state
	tx <- result
}

pub fn (api &PluginApi) write_process(id u64, text &string, cancel &CancellationToken, timeout time.Duration) ! {
	proc := api.process(id) or { return err }
	proc.reap() or { return err }
	mut state := <-proc.cell.get().state
	if state.status != none {
		proc.cell.get().state <- state
		return failed('the process already ended')
	}
	if state.stdin.fd < 0 {
		proc.cell.get().state <- state
		return failed('its stdin is closed')
	}
	pipe := take_pipe(mut state.stdin)
	proc.cell.get().state <- state
	tx := chan WriteAnswer{cap: 1}
	spawn process_writer(proc.clone(), pipe, text.clone(), tx)
	until := deadline(timeout)
	for {
		if cancel.is_cancelled() || now() >= until {
			proc.kill()
			if cancel.is_cancelled() { return cancelled() }
			return failed('stdin write timed out')
		}
		select {
			answer := <-tx {
				if message := answer.error_message { return failed('stdin: ${message}') }
				return
			}
			10 * time.millisecond {
			}
		}
	}
}

pub fn (api &PluginApi) wait_process(id u64, max int, timeout time.Duration, cancel &CancellationToken) !ProcessChunk {
	proc := api.process(id) or { return err }
	mut state := <-proc.cell.get().state
	state.waiters++
	proc.cell.get().state <- state
	proc.wake()
	defer {
		mut ending := <-proc.cell.get().state
		if ending.waiters > 0 { ending.waiters-- }
		proc.cell.get().state <- ending
		proc.wake()
	}
	until := deadline(timeout)
	for {
		proc.reap() or { return err }
		mut current := <-proc.cell.get().state
		ended := current.status != none
		readers := current.readers
		overflow := if e := current.overflow_err { e.clone() } else { '' }
		proc.cell.get().state <- current
		if overflow.len > 0 { return failed(overflow) }
		if ended && readers == 0 { break }
		if cancel.is_cancelled() { return cancelled() }
		if now() >= until { break }
		time.sleep(10 * time.millisecond)
	}
	return proc.chunk(max)
}

struct CapturedOutput {
	text     string
	overflow bool
}

fn capture_pipe(pipe Pipe, max int) CapturedOutput {
	mut out := []u8{}
	mut overflow := false
	for {
		data, n := os.fd_read(pipe.fd, 8192)
		if n <= 0 { break }
		if out.len < max + 1 {
			take := if max + 1 - out.len < n { max + 1 - out.len } else { n }
			out << data.bytes()[..take]
		}
		if out.len > max { overflow = true }
	}
	if out.len > max { out.trim(max) }
	text := lossy_utf8(&out)
	mut end := if text.len < max { text.len } else { max }
	for !string_boundary(&text, end) { end-- }
	return CapturedOutput{ text: text[..end].clone(), overflow: overflow }
}

fn write_initial_stdin(pipe Pipe, text string) { _ = write_pipe(pipe.fd, &text) }

pub fn (api &PluginApi) run_process(cmd ProcessCommand, cwd &Scope, stdin &Scope, cancel &CancellationToken, timeout time.Duration) !ProcessOutput {
	return api.run_process_with_options(cmd, cwd, stdin, cancel, timeout, none)
}

fn process_approval_scope(cmd &ProcessCommand) Scope {
	if root := cmd.approval_root { return window_scope(root.clone()) }
	return Scope{}
}

pub fn (api &PluginApi) run_process_with_options(cmd ProcessCommand, cwd &Scope, stdin &Scope, cancel &CancellationToken, timeout time.Duration, options ?ProcessOptions) !ProcessOutput {
	max := if opts := options {
		if b := opts.max_output_bytes {
			clamp_int(int(b), 1 << 10, max_allowed_output)
		} else {
			max_output
		}
	} else {
		max_output
	}
	approval := if cwd.present {
		cwd.clone()
	} else {
		process_approval_scope(&cmd)
	}
	binary := api.approved_program_in_project(&cmd.program, &approval) or { return err }
	directory := api.spawn_dir(cwd)
	mut child := launch_process(&binary, &cmd, &directory, stdin.present) or { return err }
	defer { child.close() }
	stdout := Pipe{ fd: child.stdio_fd[1] }
	stderr := Pipe{ fd: child.stdio_fd[2] }
	child.stdio_fd[1] = -1
	child.stdio_fd[2] = -1
	if stdin.present {
		pipe := Pipe{ fd: child.stdio_fd[0] }
		child.stdio_fd[0] = -1
		spawn write_initial_stdin(pipe, stdin.window.clone())
	}
	out_worker := spawn capture_pipe(stdout, max)
	err_worker := spawn capture_pipe(stderr, max)
	until := deadline(timeout)
	mut status := ?int(none)
	for {
		status = (try_wait_process(mut child) or { return failed(err.msg()) }).value
		if status != none { break }
		if cancel.is_cancelled() || now() >= until {
			kill_tree(mut child)
			child.wait()
			_ = out_worker.wait()
			_ = err_worker.wait()
			if cancel.is_cancelled() { return cancelled() }
			return failed('${cmd.program} timed out after ${timeout}')
		}
		time.sleep(10 * time.millisecond)
	}
	out := out_worker.wait()
	err := err_worker.wait()
	if options != none && (out.overflow || err.overflow) {
		stream := if out.overflow && err.overflow {
			'stdout and stderr'
		} else if out.overflow {
			'stdout'
		} else {
			'stderr'
		}
		return failed('${cmd.program} ${stream} exceeded ${(max + (1 << 20) - 1) >> 20} MiB limit')
	}
	if options == none && out.overflow {
		return failed('${cmd.program} stdout exceeded 16 MiB limit')
	}
	return ProcessOutput{ status: status, stdout: out.text.clone(), stderr: err.text.clone() }
}

fn read_lines(pipe Pipe, max int, stderr bool, tx chan OutputLine, done chan bool) {
	mut line := []u8{}
	mut discarding := false
	for {
		data, n := os.fd_read(pipe.fd, 8192)
		if n <= 0 { break }
		for b in data.bytes() {
			if b == `\n` {
				if line.len > 0 && line.last() == `\r` { line.delete_last() }
				tx <- OutputLine{ stderr: stderr, text: lossy_utf8(&line) }
				line.clear()
				discarding = false
			} else if !discarding {
				if line.len < max { line << b } else { discarding = true }
			}
		}
	}
	if line.len > 0 {
		if line.last() == `\r` { line.delete_last() }
		tx <- OutputLine{ stderr: stderr, text: lossy_utf8(&line) }
	}
	done <- true
}

pub fn (api &PluginApi) stream_process(program &string, args &[]string, cwd &Scope, cancel &CancellationToken, line fn (OutputLine)) !MaybeInt {
	binary := api.approved_program_in_project(program, cwd) or { return err }
	directory := api.spawn_dir(cwd)
	cmd := ProcessCommand{ program: program.clone(), args: args.clone() }
	mut child := launch_process(&binary, &cmd, &directory, false) or { return err }
	defer { child.close() }
	tx := chan OutputLine{cap: 1024}
	done := chan bool{cap: 2}
	out := Pipe{ fd: child.stdio_fd[1] }
	error_pipe := Pipe{ fd: child.stdio_fd[2] }
	child.stdio_fd[1] = -1
	child.stdio_fd[2] = -1
	spawn read_lines(out, max_output_line, false, tx, done)
	spawn read_lines(error_pipe, max_output_line, true, tx, done)
	mut finished := 0
	pin := compound([api.id().clone(), 'process:${*program}'])
	for {
		if cancel.is_cancelled() {
			kill_group(mut child)
			return cancelled()
		}
		mut state := <-api.shared.cell.get().state
		approved := pin in state.pins
		api.shared.cell.get().state <- state
		if !approved {
			kill_group(mut child)
			return denied('process:${*program}')
		}
		select {
			event := <-tx {
				line(event)
			}
			_ := <-done {
				finished++
			}
			50 * time.millisecond {
			}
		}
		if finished == 2 && tx.len == 0 { break }
	}
	for {
		maybe_status := try_wait_process(mut child) or { return err }
		if status := maybe_status.value { return MaybeInt{ value: status } }
		if cancel.is_cancelled() {
			kill_group(mut child)
			return cancelled()
		}
		mut state := <-api.shared.cell.get().state
		approved := pin in state.pins
		api.shared.cell.get().state <- state
		if !approved {
			kill_group(mut child)
			return denied('process:${*program}')
		}
		time.sleep(50 * time.millisecond)
	}
	return MaybeInt{}
}

fn (mut cell ProcCell) drop() {
	mut value := <-cell.state
	value.stdin.drop()
	value.child.close()
	cell.state.close()
}
