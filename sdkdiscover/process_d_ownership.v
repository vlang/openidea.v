module sdkdiscover

import childprocess
import os
import strings
import time

// Concrete adapter for exec::query: native argv, project environment, separate
// pipes, a bounded wait, and stdout preference over stderr. No shell interpolation.
pub fn query(program_borrow &string, args []string, timeout time.Duration) ?string {
	program := program_borrow.clone()

	return query_in(program, args, ''.to_owned(), map[string]string{}, timeout)
}

pub fn query_in(program_borrow &string, args []string, cwd_borrow &string, env map[string]string, timeout time.Duration) ?string {
	program := program_borrow.clone()
	cwd := cwd_borrow.clone()

	mut child := os.new_process(program.clone())
	defer { child.close() }
	child.set_args(args.clone())
	if childprocess.needs_sh(&program) {
		child.filename = '/bin/sh'
		mut shell_args := [program.clone()]
		shell_args << args.clone()
		child.set_args(shell_args)
	}
	if cwd != '' { child.set_work_folder(cwd.clone()) }
	mut changes := []childprocess.Change{}
	for key, value in env {
		changes << childprocess.Change{ name: key.clone(), value: ?string(value.clone()) }
	}
	mut has_path := false
	for key, _ in env {
		if key == 'PATH' || (current() == .windows && key.to_upper_ascii() == 'PATH') {
			has_path = true
		}
	}
	if !has_path { changes << childprocess.Change{ name: 'PATH', value: search_path_in(&cwd) } }
	childprocess.prepare(mut child, &changes)
	$if windows {
		child.set_stdin_path('NUL')
	} $else {
		child.set_stdin_path('/dev/null')
	}
	child.set_redirect_stdio()
	childprocess.own_group(mut child)
	child.run()
	if child.pid <= 0 || child.err != '' { return none }
	mut out := strings.new_builder(512)
	mut errout := strings.new_builder(128)
	mut clock := time.new_stopwatch()
	mut exited := false
	mut elapsed_at_exit := time.Duration(0)
	mut stdout_closed := false
	mut stderr_closed := false
	for {
		if !stdout_closed && child.is_pending(.stdout) {
			if chunk := child.pipe_read(.stdout) {
				out.write_string(chunk)
			} else {
				stdout_closed = true
			}
		}
		if !stdout_closed { stdout_closed = query_pipe_closed(child, .stdout) }
		if !stderr_closed && child.is_pending(.stderr) {
			if chunk := child.pipe_read(.stderr) {
				errout.write_string(chunk)
			} else {
				stderr_closed = true
			}
		}
		if !stderr_closed { stderr_closed = query_pipe_closed(child, .stderr) }
		if !exited && !child.is_alive() {
			child.wait()
			exited = true
			elapsed_at_exit = clock.elapsed()
			if child.code != 0 { return none }
		}
		if !exited && clock.elapsed() >= timeout {
			childprocess.kill_tree(mut child)
			child.wait()
			return none
		}
		if exited {
			if stdout_closed && stderr_closed { break }
			if clock.elapsed() >= timeout && clock.elapsed() >= elapsed_at_exit + 100 * time.millisecond {
				break
			}
		}
		time.sleep(5 * time.millisecond)
	}
	stdout := out.str().trim_space()
	stderr := errout.str().trim_space()
	return if stdout != '' { stdout.clone() } else { stderr.clone() }
}

struct Probe implements IClone {
	kind          SdkKind
	path          string
	source        string
	root          string
	name          string
	extra         string
	hatch_project string
	hatch_name    string
}

fn (p &Probe) clone() Probe {
	return Probe{ kind: p.kind, path: p.path.clone(), source: p.source.clone(), root: p.root.clone(), name: p.name.clone(), extra: p.extra.clone(), hatch_project: p.hatch_project.clone(), hatch_name: p.hatch_name.clone() }
}

struct ProbeResult {
	values []Sdk
}

// A concrete specialization of scoped par_map: workers own jobs and transfer
// optional results through one bounded channel each; receiving follows input order.
fn par_map(items &[]Probe) []Sdk {
	mut replies := []chan ProbeResult{cap: items.len}
	for i in 0 .. items.len {
		reply := chan ProbeResult{cap: 1}
		replies << reply
		spawn probe_worker(items[i].clone(), reply)
	}
	mut out := []Sdk{}
	for reply in replies {
		result := <-reply
		for i in 0 .. result.values.len { out << result.values[i].clone() }
	}
	return out
}

fn probe_worker(item Probe, reply chan ProbeResult) {
	mut values := []Sdk{}
	if sdk := probe(&item) { values << sdk }
	reply <- ProbeResult{ values: values }
}

fn probe(p &Probe) ?Sdk {
	match p.kind {
		.python {
			if p.hatch_project != '' && p.hatch_name != '' {
				return hatch_sdk(p.path, p.hatch_project, p.hatch_name)
			}
			return python_sdk(p.path, p.source, p.root)
		}
		.node { return probe_node(p) }
		.php { return probe_php(p) }
		.package_manager {
			return Sdk{ path: p.path.clone(), name: p.name.clone(), version: query(p.path, ['--version'], version_timeout), source: 'path' }
		}
		.rust {
			return rust_sdk(join(p.path, 'bin'.to_owned()), p.name, 'rustup'.to_owned(), p.path)
		}
		.go { return probe_go(p) }
		.zig { return probe_zig(p) }
		else { return none }
	}
}

// Separate function scopes keep each owning version local distinct in the
// pinned compiler's cleanup lowering for early returns inside match arms.
fn probe_node(p &Probe) ?Sdk {
	text := query(p.path, ['--version'], version_timeout) or { return none }
	version := text.trim_left('v')
	return Sdk{ path: p.path.clone(), name: 'Node.js ${version}', version: version.clone(), source: p.source.clone(), home: grandparent(p.path) }
}

fn probe_php(p &Probe) ?Sdk {
	text := query(p.path, ['-r', 'echo PHP_VERSION;'], version_timeout) or { return none }
	version := text.trim_space()
	if version == '' { return none }
	return Sdk{ path: p.path.clone(), name: 'PHP ${version}', version: version.clone(), source: p.source.clone(), home: grandparent(p.path) }
}

fn probe_go(p &Probe) ?Sdk {
	version := go_version(p.path)
	present := version != none
	label := version or { '' }
	return Sdk{
		path:    p.path.clone()
		name:    'Go ${label}'.trim_space()
		version: if present {
			?string(label.clone())
		} else {
			none
		}
		source:  p.source.clone()
		home:    p.path.clone()
		extra:   if p.extra == '' {
			none
		} else {
			?string(p.extra.clone())
		}
	}
}

fn probe_zig(p &Probe) ?Sdk {
	version := query(join(p.path, exe('zig'.to_owned())), ['version'], version_timeout)
	present := version != none
	label := version or { '' }
	return Sdk{
		path:    p.path.clone()
		name:    'Zig ${label}'.trim_space()
		version: if present {
			?string(label.clone())
		} else {
			none
		}
		source:  p.source.clone()
		home:    p.path.clone()
	}
}
