module javacbuild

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
	mut search := os.getenv('PATH')
	for key, value in env {
		if key.to_upper_ascii() == 'PATH' {
			search = value.clone()
			break
		}
	}
	for dir in search.split(classpath_separator()) {
		base := child_path(cwd, &dir)
		path := os.join_path(base, *program)
		if os.is_file(path) && os.is_executable(path) {
			return path.clone()
		}
	}
	return program.clone()
}

fn new_probe_process(program &string, args &[]string, cwd &string, env &map[string]string) &os.Process {
	path := program_path(program, cwd, env)
	mut process := os.new_process(path.clone())
	process.set_args(args.clone())
	$if !windows {
		if os.is_file(path) && !os.is_executable(path) {
			process.filename = '/bin/sh'
			mut shell_args := [path.clone()]
			shell_args << args.clone()
			process.set_args(shell_args)
		}
	}
	mut environment := os.environ()
	for key, value in env {
		$if windows {
			for old in environment.keys() {
				if old != key && old.to_upper_ascii() == key.to_upper_ascii() {
					environment.delete(old)
				}
			}
		}
		environment[key] = value.clone()
	}
	process.set_environment(environment)
	process.set_work_folder(cwd.clone())
	$if windows {
		process.set_stdin_path('NUL')
	} $else {
		process.set_stdin_path('/dev/null')
	}
	process.set_redirect_stdio_merged()
	process.use_pgroup = true
	process.create_no_window = true
	return process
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
				process.signal_pgkill()
				process.wait()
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
