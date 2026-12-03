module toolsmanager

import os
import time
import toolregistry

fn (t &Tools) install_venv(spec &toolregistry.ToolSpec, package &string, cancel &CancellationToken, sink &Sink) ! {
	dir := os.join_path(t.root_path, spec.name)
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir)!
	venv := os.join_path(dir, 'venv')
	python := os.join_path(venv, if t.platform.os == .windows { 'Scripts' } else { 'bin' }, if t.platform.os == .windows {
		'python.exe'
	} else {
		'python'
	})
	t.venv_commands(&venv, &python, package, cancel, sink) or {
		os.rmdir_all(dir) or {}
		return err
	}
	mut version := ?string(none)
	if exe := t.exe_in(os.join_path(venv, if t.platform.os == .windows { 'Scripts' } else { 'bin' }), &spec.commands[0]) {
		version = t.query_version(spec, &exe)
	}
	t.write_manifest(&spec.name, Manifest{ version: version, source: 'pypi:${*package}' })!
}

fn (t &Tools) venv_commands(venv &string, python &string, package &string, cancel &CancellationToken, sink &Sink) ! {
	if uv := t.which('uv'.to_owned()) {
		mut create := t.command(&uv)
		create.args = ['venv', venv.clone()]
		if selected := t.runtime_commands['python'] {
			create.args << ['--python', selected.clone()]
		}
		t.streamed(&create, cancel, sink)!
		mut install := t.command(&uv)
		install.args = ['pip', 'install', '--python', python.clone(), package.clone()]
		t.streamed(&install, cancel, sink)!
	} else {
		system := t.python() or { return failure(.unavailable, 'python not found') }
		mut create := t.python_command(&system)
		create.args = ['-m', 'venv', venv.clone()]
		t.streamed(&create, cancel, sink)!
		mut install := t.python_command(python)
		install.args = ['-m', 'pip', 'install', '--upgrade', '--disable-pip-version-check',
			package.clone()]
		t.streamed(&install, cancel, sink)!
	}
}

fn (t &Tools) pip_user_command(python &string, package &string, uninstall bool, extra bool) Command {
	mut c := t.python_command(python)
	c.args = if uninstall {
		['-m', 'pip', 'uninstall', '-y', '--disable-pip-version-check']
	} else {
		['-m', 'pip', 'install', '--user', '--upgrade', '--disable-pip-version-check']
	}
	if extra { c.args << '--break-system-packages' }
	c.args << package.clone()
	return c
}

fn (t &Tools) install_pip_user(package &string, cancel &CancellationToken, sink &Sink) ! {
	python := t.python() or { return failure(.unavailable, 'python not found') }
	c := t.pip_user_command(&python, package, false, false)
	result := t.host().run(&c, 0, .collect, cancel, sink)!
	if result.ok { return }
	if result.output.contains('externally-managed-environment') {
		line(sink, 'This Python is externally managed; installing into the user site with --break-system-packages')
		retry := t.pip_user_command(&python, package, false, true)
		retried := t.host().run(&retry, 0, .collect, cancel, sink)!
		if retried.ok { return }
		return failure(.io, 'pip install ${*package} failed (${retried.status})')
	}
	return failure(.io, 'pip install ${*package} failed (${result.status})')
}

fn (t &Tools) has_pip(python &string) bool {
	mut c := t.python_command(python)
	c.args = ['-m', 'pip', '--version']
	if result := t.quiet(&c, 20 * time.second) { return result.ok }
	return false
}

fn (t &Tools) pip_module(python &string) Command {
	mut c := t.python_command(python)
	c.args = ['-m', 'pip']
	return c
}

fn (t &Tools) pip_command(python string, sink &Sink) Command {
	if t.has_pip(&python) { return t.pip_module(&python) }
	note := '${python} has no pip'
	if uv := t.which('uv'.to_owned()) {
		line(sink, '${note}; running pip with uv')
		mut c := t.python_command(&uv)
		c.args = ['tool', 'run', 'pip']
		return c
	}
	for name in ['python3', 'python'] {
		if other := t.host().find_command(&name, &t.system_path, &t.root_path, t.platform.os == .windows) {
			if other != python && t.has_pip(&other) {
				line(sink, '${note}; using ${other}')
				return t.pip_module(&other)
			}
		}
	}
	return t.pip_module(&python)
}

fn (t &Tools) install_pip_target(spec &toolregistry.ToolSpec, package &string, cancel &CancellationToken, sink &Sink) ! {
	dir := os.join_path(t.root_path, spec.name)
	os.rmdir_all(dir) or {}
	lib := python_lib_dir(&t.root_path, &spec.name)
	os.mkdir_all(lib)!
	python := t.python() or { return failure(.unavailable, 'python not found') }
	mut c := t.pip_command(python.clone(), sink)
	c.args << ['install', '--disable-pip-version-check', '--no-deps', '--upgrade', '--target',
		lib.clone(), '--only-binary=:all:', '--platform', 'any', '--implementation', 'py',
		package.clone()]
	t.streamed(&c, cancel, sink) or {
		os.rmdir_all(dir) or {}
		return err
	}
	mut version := ?string(none)
	entries := os.ls(lib) or { []string{} }
	prefix := '${*package}-'
	for name in entries {
		if name.ends_with('.dist-info') && name.starts_with(prefix) {
			version = name[prefix.len..name.len - 10].clone()
			break
		}
	}
	t.write_manifest(&spec.name, Manifest{ version: version, source: 'pypi:${*package}' })!
}
