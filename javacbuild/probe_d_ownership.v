module javacbuild

import childprocess
import os
import strings
import time

const gradle_report_prefix = '@openidea-compile-cp\t'
const max_probe_line = 1024 * 1024

struct ProbeOutput {
mut:
	diagnostics []string
	reported    ?string
}

fn (mut out ProbeOutput) record(line &string) {
	if line.starts_with(gradle_report_prefix) {
		out.reported = line[gradle_report_prefix.len..].trim_right('\r')
	}
	if line.trim_space() != '' {
		if out.diagnostics.len == 5 {
			out.diagnostics.delete(0)
		}
		out.diagnostics << line.trim_right('\r')
	}
}

fn program_path(program &string, cwd &string, env &map[string]string) string {
	if os.is_abs_path(*program) {
		return program.clone()
	}
	if program.contains('/') || program.contains('\\') {
		return os.join_path(*cwd, *program)
	}
	path_key := 'PATH'
	mut search := childprocess.host_var_os_in(cwd, &path_key) or { '' }
	pathext_key := 'PATHEXT'
	mut pathext := childprocess.host_var_os_in(cwd, &pathext_key)
	windows := $if windows { true } $else { false }
	for key, value in env {
		if key == 'PATH' || (windows && key.to_upper_ascii() == 'PATH') {
			search = value.clone()
		}
		if windows && key.to_upper_ascii() == 'PATHEXT' {
			pathext = value.clone()
		}
	}
	names := childprocess.executable_names(program, windows, pathext)
	for dir in childprocess.path_entries(&search, windows) {
		base := child_path(cwd, &dir)
		for name in names {
			candidate := os.join_path(base, name)
			if os.is_file(candidate) && (windows || os.is_executable(candidate)) {
				return candidate.clone()
			}
		}
	}
	return program.clone()
}

fn new_probe_process(program &string, args &[]string, cwd &string, env &map[string]string) &os.Process {
	path := program_path(program, cwd, env)
	mut process := os.new_process(path.clone())
	process.set_args(args.clone())
	if childprocess.needs_sh(&path) {
		process.filename = '/bin/sh'
		mut shell_args := [path.clone()]
		shell_args << args.clone()
		process.set_args(shell_args)
	}
	explicit := probe_environment(env)
	process.set_work_folder(cwd.clone())
	childprocess.prepare(mut process, &explicit)
	$if windows {
		process.set_stdin_path('NUL')
	} $else {
		process.set_stdin_path('/dev/null')
	}
	process.set_redirect_stdio_merged()
	childprocess.own_group(mut process)
	return process
}

fn probe_environment(env &map[string]string) []childprocess.Change {
	mut explicit := []childprocess.Change{cap: env.len}
	for key, value in env {
		explicit << childprocess.Change{ name: key.clone(), value: ?string(value.clone()) }
	}
	return explicit
}

fn feed_probe_output(chunk &string, mut pending strings.Builder, mut output ProbeOutput) {
	mut start := 0
	for i in 0 .. chunk.len {
		if (*chunk)[i] == `\n` {
			pending.write_string(chunk[start..i])
			line := pending.str()
			output.record(&line)
			pending.clear()
			start = i + 1
		} else if pending.len + i - start == max_probe_line {
			pending.write_string(chunk[start..i])
			line := pending.str()
			output.record(&line)
			pending.clear()
			start = i
		}
	}
	pending.write_string(chunk[start..])
}

fn run_probe(program &string, args &[]string, cwd &string, env &map[string]string, cancel &CancellationToken) !ProbeOutput {
	check_cancelled(cancel)!
	mut process := new_probe_process(program, args, cwd, env)
	defer {
		process.close()
	}
	process.run()
	if process.pid <= 0 || process.err != '' {
		return problem(.internal, 'cannot resolve the compile classpath: cannot start ${*program}: ${process.err}')
	}
	mut output := ProbeOutput{}
	mut pending := strings.new_builder(4096)
	mut exited := false
	mut quiet := time.new_stopwatch()
	for {
		if cancel.is_cancelled() {
			if !exited {
				childprocess.kill_tree(mut process)
			}
			return problem(.cancelled, 'cancelled')
		}
		if !exited && !process.is_alive() {
			process.wait()
			exited = true
			quiet.restart()
		}
		if chunk := process.pipe_read(.stdout) {
			feed_probe_output(&chunk, mut pending, mut output)
			if exited {
				quiet.restart()
			}
		} else {
			if exited && quiet.elapsed() >= 100 * time.millisecond {
				break
			}
			time.sleep(10 * time.millisecond)
		}
	}
	if pending.len != 0 {
		line := pending.str()
		output.record(&line)
	}
	if process.code != 0 {
		return problem(.internal, 'cannot resolve the compile classpath:\n${output.diagnostics.join('\n')}')
	}
	return output
}
