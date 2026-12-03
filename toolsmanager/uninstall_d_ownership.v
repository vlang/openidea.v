module toolsmanager

import os
import toolregistry

pub fn (t &Tools) uninstall(name &string, languages &[]LanguageConfig) !ToolInfo {
	if spec := toolregistry.find(name.clone()) {
		mut runtime := t.for_method(&spec.method)
		defer { runtime.drop() }
		return runtime.uninstall_for_runtime(name, languages)!
	}
	return t.uninstall_for_runtime(name, languages)!
}

fn (t &Tools) uninstall_for_runtime(name &string, languages &[]LanguageConfig) !ToolInfo {
	spec := toolregistry.find(name.clone()) or { return failure(.not_found, 'unknown tool `${*name}`') }
	if is_installing(name) {
		return failure(.already_exists, '${*name} is already being installed')
	}
	mut guard := acquire_install_guard('uninstall-${*name}'.to_owned())!
	defer { guard.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	sink := QuietSink{}
	method := t.install_method(spec)
	match method {
		toolregistry.Bundled {}
		toolregistry.Rustup {
			program := t.which('rustup'.to_owned()) or { return failure(.unavailable, 'rustup not found') }
			mut c := t.command(&program)
			c.args = ['component', 'remove', method.component.clone()]
			t.streamed(&c, &cancel, sink)!
		}
		toolregistry.PipUser {
			python := t.python() or { return failure(.unavailable, 'python3 not found') }
			c := t.pip_user_command(&python, &method.package, true, false)
			result := t.host().run(&c, 0, .collect, &cancel, sink)!
			if !result.ok {
				mut retried := false
				if result.output.contains('externally-managed-environment') {
					retry := t.pip_user_command(&python, &method.package, true, true)
					second := t.host().run(&retry, 0, .collect, &cancel, sink)!
					retried = second.ok
				}
				if !retried {
					return failure(.io, 'pip uninstall ${method.package} failed (${result.status})')
				}
			}
		}
		toolregistry.Npm {
			if os.exists(os.join_path(t.root_path, 'node_modules')) {
				mut packages := []string{}
				for i in 0 .. method.packages.len {
					package := npm_name(&method.packages[i])
					if i == 0 || !t.npm_dependency_in_use(&spec.name, &package) {
						packages << package.clone()
					}
				}
				manager := t.npm_manager()!
				mut c := t.command(&manager.program)
				c.args = if manager.pnpm {
					['remove', '--dir', t.root_path.clone()]
				} else {
					['uninstall', '--no-fund', '--no-audit', '--prefix', t.root_path.clone()]
				}
				c.args << packages
				c.cwd = t.root_path.clone()
				t.streamed(&c, &cancel, sink)!
			}
		}
		toolregistry.GemActive {
			if gem := t.which('gem'.to_owned()) {
				mut c := t.command_in_project(&gem)
				c.args = ['uninstall', '--all', '--executables', '--ignore-dependencies',
					method.gem.clone()]
				t.streamed(&c, &cancel, sink)!
			}
			dir := os.join_path(t.root_path, spec.name)
			if os.exists(dir) { os.rmdir_all(dir)! }
		}
		else {
			dir := os.join_path(t.root_path, spec.name)
			if os.exists(dir) { os.rmdir_all(dir)! }
		}
	}
	return t.info(name, languages)!
}
