module runimport

import os

fn (mut cx Cx) interpreter(c &El, mut ignored []string) !(string, []string, string, ?string) {
	dir, cwd := cx.cwd(c.option('WORKING_DIRECTORY'))!
	sdk := if c.flag('IS_MODULE_SDK') { Field{} } else { cx.path(c.option('SDK_HOME'))! }
	exe, mut args := if sdk.present {
		path_from(&cx.root, sdk.value.clone(), &dir), []string{}
	} else {
		project_python(&cx.root, &dir)
	}
	args << cx.words(c.option('INTERPRETER_OPTIONS'))!
	if c.flag('RUN_TOOL') {
		ignored << 'RUN_TOOL'
	}
	return exe, args, dir, cwd
}

fn project_python(root &string, dir &string) (string, []string) {
	exe := $if windows { 'python.exe' } $else { 'python' }
	bin := $if windows { 'Scripts' } $else { 'bin' }
	for venv in ['.venv', 'venv'] {
		path := os.join_path(*root, venv, bin, exe)
		if os.is_file(path) {
			return path_from(root, path.clone(), dir), []string{}
		}
	}
	pixi := os.join_path(*root, '.pixi/envs')
	mut environments := os.ls(pixi) or { []string{} }
	environments.sort()
	for env in environments {
		folder := os.join_path(pixi, env)
		direct := os.join_path(folder, exe)
		nested := os.join_path(folder, 'bin', exe)
		if os.is_dir(folder) && (os.is_file(direct) || os.is_file(nested)) {
			path := $if windows { direct.clone() } $else { nested.clone() }
			return path_from(root, path, dir), []string{}
		}
	}
	for runner in ['uv', 'poetry', 'pdm'] {
		if os.is_file(os.join_path(*root, '${runner}.lock')) {
			return runner.clone(), ['run', 'python']
		}
	}
	fallback := $if windows { 'python' } $else { 'python3' }
	return fallback, []string{}
}

fn (mut cx Cx) python_env(c &El, mut rc RunConfig, mut ignored []string) ! {
	envs(c, mut rc)
	rc.extras.include_system_env = c.option('PARENT_ENVS') != 'false'
	raw := c.option('ENV_FILES')
	for file in split_env_files(&raw, path_separator) {
		field := cx.path(file.clone())!
		if field.present {
			rc.extras.env_files << path_from(&cx.root, field.value.clone(), &cx.root)
		}
	}
	cx.envfile_plugin(c, mut rc, mut ignored)!
}

fn envs(c &El, mut rc RunConfig) {
	env := c.child('envs') or { return }
	for e in env.children_named('env') {
		key := e.attribute('name')
		if key != '' {
			rc.env[key] = e.attribute('value')
		}
	}
}

fn (mut cx Cx) envfile_plugin(c &El, mut rc RunConfig, mut ignored []string) ! {
	for ext in c.children_named('extension') {
		if ext.attribute('name') != 'net.ashald.envfile' {
			continue
		}
		if !ext.flag('IS_ENABLED') {
			return
		}
		files := ext.child('ENTRIES') or { return }
		for entry in files.children_named('ENTRY') {
			path := entry.attribute('PATH')
			if entry.attribute('IS_ENABLED') == 'false' || path == '' {
				continue
			}
			parser := entry.attr('PARSER') or { 'env' }
			if parser != 'env' || entry.attribute('IS_EXECUTABLE') == 'true' {
				ignored << 'EnvFile ${path}'
				continue
			}
			field := cx.path(path.clone())!
			if field.present {
				rc.extras.env_files << path_from(&cx.root, field.value.clone(), &cx.root)
			}
		}
		return
	}
}

fn (mut cx Cx) python(name &string, c &El, mut ignored []string) !RunConfig {
	exe, mut args, dir, cwd := cx.interpreter(c, mut ignored)!
	script := cx.text(c.option('SCRIPT_NAME'))!.required()!
	if c.flag('MODULE_MODE') {
		args << ['-m', script.clone()]
	} else {
		args << path_from(&cx.root, file_url_path(&script), &dir)
	}
	args << cx.args(c.option('PARAMETERS'), &dir)!
	mut rc := config(name, 'python', exe, args, 'debugpy')
	rc.cwd = cwd
	rc.extras.emulate_terminal = c.flag('EMULATE_TERMINAL')
	if c.flag('REDIRECT_INPUT') {
		ignored << 'REDIRECT_INPUT'
	}
	cx.python_env(c, mut rc, mut ignored)!
	return rc
}

fn (cx &Cx) manage_py(dir &string) !string {
	mut candidates := [os.join_path(*dir, 'manage.py'), os.join_path(cx.root, 'manage.py')]
	names := os.ls(cx.root) or { []string{} }
	mut nested := []string{}
	for name in names {
		path := os.join_path(cx.root, name, 'manage.py')
		if os.is_file(path) {
			nested << path.clone()
		}
	}
	if nested.len == 1 {
		candidates << nested
	}
	for path in candidates {
		if os.is_file(path) {
			normal := normalize(&path)
			return relative_to(&normal, dir) or { path.clone() }
		}
	}
	return SkipReason{ kind: .missing_file, detail: 'manage.py' }
}

fn (mut cx Cx) django_server(name &string, c &El, mut ignored []string) !RunConfig {
	exe, mut args, dir, cwd := cx.interpreter(c, mut ignored)!
	args << cx.manage_py(&dir)!
	custom := if c.flag('useCustomRunCommand') {
		cx.text(c.option('customRunCommand'))!
	} else {
		Field{}
	}
	args << if custom.present { custom.value.clone() } else { 'runserver' }
	port := cx.text(c.option('port'))!
	host := cx.text(c.option('host'))!
	if host.present {
		number := if port.present { port.value.clone() } else { '8000' }
		args << '${host.value}:${number}'
	} else if port.present {
		args << port.value.clone()
	}
	if c.flag('runNoReload') {
		args << '--noreload'
	}
	args << cx.words(c.option('additionalOptions'))!
	for key in ['browserUrl', 'launchJavascriptDebuger', 'runTestServer'] {
		value := c.option(key.clone())
		if value != '' && value != 'false' {
			ignored << key.clone()
		}
	}
	mut rc := config(name, 'python', exe, args, 'debugpy')
	rc.cwd = cwd
	cx.python_env(c, mut rc, mut ignored)!
	return rc
}

fn (mut cx Cx) django_tests(name &string, c &El, mut ignored []string) !RunConfig {
	exe, mut args, dir, cwd := cx.interpreter(c, mut ignored)!
	manage := cx.manage_py(&dir)!
	kind := if manage == 'manage.py' { 'django-test' } else { 'python' }
	args << [manage, 'test']
	args << cx.words(c.option('TARGET'))!
	if c.flag('CUSTOM_SETTINGS') {
		settings := cx.path(c.option('SETTINGS_FILE'))!
		if settings.present {
			args << ['--settings', settings_module(&settings.value, &cx.root, &dir)]
		}
	}
	if c.flag('USE_OPTIONS') {
		args << cx.words(c.option('OPTIONS'))!
	}
	mut rc := config(name, kind, exe, args, 'debugpy')
	rc.cwd = cwd
	rc.is_test = true
	cx.python_env(c, mut rc, mut ignored)!
	return rc
}

fn test_field(c &El, key string) string {
	value := c.option(key)
	parsed := json_string(&value)
	return if parsed.trim(import_whitespace) == '' { '' } else { parsed.clone() }
}

fn (mut cx Cx) pytest(name &string, c &El, mut ignored []string) !RunConfig {
	exe, mut args, dir, cwd := cx.interpreter(c, mut ignored)!
	args << ['-m', 'pytest']
	target_kind := test_field(c, '_new_targetType')
	field := test_field(c, '_new_target')
	if field != '' {
		target := cx.expand(&field)!
		match target_kind {
			'PYTHON' {
				raw_params := test_field(c, '_new_parameters')
				params := if raw_params == '' { '' } else { '[${raw_params}]' }
				if node_id := cx.python_target(&target, &dir) {
					args << '${node_id}${params}'
				} else {
					args << ['--pyargs', target.clone()]
					if params != '' {
						ignored << '_new_parameters'
					}
				}
			}
			'CUSTOM' {}
			else { args << path_from(&cx.root, file_url_path(&target), &dir) }
		}
	}
	if target_kind != 'CUSTOM' {
		raw_keywords := test_field(c, '_new_keywords')
		keywords := strip_quotes(&raw_keywords)
		if keywords != '' {
			args << ['-k', keywords.clone()]
		}
	}
	args << cx.args_quoted(test_field(c, '_new_additionalArguments'), .single, &dir)!
	mut rc := config(name, 'pytest', exe, args, 'debugpy')
	rc.cwd = cwd
	rc.is_test = true
	cx.python_env(c, mut rc, mut ignored)!
	return rc
}

fn (mut cx Cx) unittest(name &string, c &El, mut ignored []string) !RunConfig {
	exe, mut args, dir, cwd := cx.interpreter(c, mut ignored)!
	args << ['-m', 'unittest']
	field := test_field(c, '_new_target')
	if field != '' {
		target := cx.expand(&field)!
		match test_field(c, '_new_targetType') {
			'PYTHON' { args << target.clone() }
			'CUSTOM' {}
			else {
				path := path_from(&cx.root, file_url_path(&target), &dir)
				if path.ends_with('.py') {
					args << path.clone()
				} else {
					args << ['discover', '-s', path.clone()]
					pattern := test_field(c, '_new_pattern')
					if pattern != '' {
						args << ['-p', strip_quotes(&pattern)]
					}
				}
			}
		}
	}
	args << cx.args_quoted(test_field(c, '_new_additionalArguments'), .single, &dir)!
	mut rc := config(name, 'unittest', exe, args, 'debugpy')
	rc.cwd = cwd
	rc.is_test = true
	cx.python_env(c, mut rc, mut ignored)!
	return rc
}

fn (mut cx Cx) doctest(name &string, c &El, mut ignored []string) !RunConfig {
	exe, mut args, dir, cwd := cx.interpreter(c, mut ignored)!
	args << ['-m', 'doctest']
	args << cx.args_quoted(test_field(c, '_new_additionalArguments'), .single, &dir)!
	field := test_field(c, '_new_target')
	if field != '' {
		target := cx.expand(&field)!
		match test_field(c, '_new_targetType') {
			'PYTHON' {
				if node_id := cx.python_target(&target, &dir) {
					if at := node_id.index('::') {
						remainder := node_id[at + 2..].replace('::', '.')
						args << '${node_id[..at]}::${remainder}'
					} else {
						args << node_id.clone()
					}
				} else {
					ignored << '_new_target'
				}
			}
			'CUSTOM' {}
			else { args << path_from(&cx.root, file_url_path(&target), &dir) }
		}
	}
	mut rc := config(name, 'doctest', exe, args, 'debugpy')
	rc.cwd = cwd
	rc.is_test = true
	cx.python_env(c, mut rc, mut ignored)!
	return rc
}

fn (cx &Cx) python_target(dotted &string, dir &string) ?string {
	parts := dotted.split('.')
	if '' in parts {
		return none
	}
	for base in [dir.clone(), cx.root.clone()] {
		for n := parts.len; n > 0; n-- {
			mod := parts[..n].join('/')
			mut node_id := '${mod}.py'
			mut path := os.join_path(base, node_id)
			if !os.is_file(path) {
				path = os.join_path(base, mod)
				if !os.is_file(os.join_path(path, '__init__.py')) {
					continue
				}
				node_id = mod.clone()
			}
			prefix := if base == *dir {
				node_id.clone()
			} else {
				path_from(&cx.root, path.clone(), dir)
			}
			if n == parts.len {
				return prefix
			}
			return '${prefix}::${parts[n..].join('::')}'
		}
	}
	return none
}
