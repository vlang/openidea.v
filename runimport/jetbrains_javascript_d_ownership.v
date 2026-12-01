module runimport

import os

fn (mut cx Cx) node_interpreter(c &El) !Field {
	raw := c.value_opt('node-interpreter') or { c.attribute('node-interpreter') }
	interpreter := raw.trim(import_whitespace)
	if interpreter == '' || interpreter == 'project' {
		return Field{}
	}
	return cx.path(interpreter)!
}

fn (mut cx Cx) node_interpreter_ignored(c &El, mut ignored []string) ! {
	interpreter := cx.node_interpreter(c)!
	if interpreter.present {
		ignored << 'node-interpreter'
	}
}

fn (mut cx Cx) npm(name &string, c &El, mut ignored []string) !RunConfig {
	package_json := cx.path(c.value('package-json'))!
	mut dir := cx.root.clone()
	if package_json.present {
		path := project_path(&cx.root, &package_json.value)
		parent := os.parent_dir(path.clone())
		if parent != '' {
			dir = parent.clone()
		} else if !os.is_abs_path(path) {
			dir = '.'
		}
	}
	pm := cx.path(c.value('package-manager'))!
	exe := command_name(&pm.value)
	manager := if exe in ['npm', 'pnpm', 'yarn', 'bun'] {
		exe.clone()
	} else {
		package_manager(&dir)
	}
	raw_command := cx.text(c.value('command'))!
	command := if raw_command.present { raw_command.value.clone() } else { 'run' }
	mut scripts := []string{}
	if list := c.child('scripts') {
		for s in list.children_named('script') {
			if value := s.attr('value') {
				scripts << value
			}
		}
	}
	mut args := [command.clone()]
	mut test := command == 'test'
	mut script := ''
	if command == 'run' {
		if scripts.len == 0 {
			return SkipReason{ kind: .nothing_to_run }
		}
		script = scripts[0].clone()
		test = script in ['test', 'vitest', 'jest'] || script.starts_with('test:')
		args << script.clone()
		if scripts.len > 1 {
			ignored << 'scripts'
		}
	}
	program_args := cx.words(c.value('arguments'))!
	args << program_args.clone()
	interpreter := cx.node_interpreter(c)!
	_, package_dir := working_dir(&cx.root, &dir)
	mut rc := config(name, 'npm', manager.clone(), args, 'js-debug')
	if interpreter.present {
		params := {
			'packageManager':  manager.clone()
			'command':         command.clone()
			'script':          script.clone()
			'arguments':       format_args(&program_args)
			'packageDir':      package_dir or { '' }
			'nodeInterpreter': interpreter.value.clone()
		}
		rc.extras.params = nonempty_params(&params)
	}
	rc.cwd = package_dir
	rc.is_test = test
	envs(c, mut rc)
	return rc
}

fn (mut cx Cx) js_tests(name &string, c &El, vitest bool, mut ignored []string) !RunConfig {
	dir, cwd := cx.cwd(c.value('working-dir'))!
	mut args := if vitest { ['vitest', 'run'] } else { ['jest'] }
	if !vitest {
		config_file := cx.path(c.value('config-file'))!
		if config_file.present {
			args << ['--config', path_from(&cx.root, config_file.value.clone(), &dir)]
		}
	}
	args << cx.args(c.value(if vitest { 'vitest-options' } else { 'jest-options' }), &dir)!
	scope := c.value('scope-kind')
	match scope {
		'DIRECTORY' {
			path := cx.path(c.value('test-directory'))!
			if path.present {
				args << path_from(&cx.root, path.value.clone(), &dir)
			}
		}
		'TEST_FILE', 'SUITE', 'TEST' {
			path := cx.path(c.value('test-file'))!
			if path.present {
				args << path_from(&cx.root, path.value.clone(), &dir)
			}
			mut names := []string{}
			if list := c.child('test-names') {
				for test in list.children_named('test-name') {
					if value := test.attr('value') {
						names << regex_escape(&value)
					}
				}
			}
			if names.len > 0 {
				pattern := names.join(' ')
				anchor := if scope == 'TEST' { '^${pattern}\$' } else { '^${pattern}' }
				args << ['-t', anchor]
			}
		}
		else {}
	}
	cx.node_interpreter_ignored(c, mut ignored)!
	mut rc := config(name, 'node', 'npx', args.clone(), 'js-debug')
	rc.cwd = cwd
	rc.is_test = true
	envs(c, mut rc)
	return rc
}

fn (mut cx Cx) node(name &string, c &El, mut ignored []string) !RunConfig {
	dir, cwd := cx.cwd(c.attribute('working-dir'))!
	file := cx.path(c.attribute('path-to-js-file'))!.required()!
	mut args := cx.words(c.attribute('node-parameters'))!
	args << path_from(&cx.root, file, &dir)
	args << cx.args(c.attribute('application-parameters'), &dir)!
	cx.node_interpreter_ignored(c, mut ignored)!
	mut rc := config(name, 'node', 'node', args, 'js-debug')
	rc.cwd = cwd
	envs(c, mut rc)
	rc.extras.include_system_env = c.attribute('pass-parent-envs') != 'false'
	return rc
}
