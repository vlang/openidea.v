module runimport

import json2
import os

fn nonempty_params(params &map[string]string) map[string]string {
	mut out := map[string]string{}
	for key, value in *params {
		if value != '' {
			out[key] = value.clone()
		}
	}
	return out
}

fn (mut cx Cx) dockerfile(name &string, c &El, mut ignored []string) !RunConfig {
	deployment := c.child('deployment') or { return SkipReason{ kind: .nothing_to_run } }
	kind := deployment.attribute('type')
	if kind != 'dockerfile' {
		return SkipReason{ kind: .unsupported_type, detail: '${docker} (${kind})' }
	}
	settings := deployment.child('settings') or { return SkipReason{ kind: .nothing_to_run } }
	file := cx.path(settings.option('sourceFilePath'))!.required()!
	mut rc := config(name, 'docker-dockerfile', '', []string{}, none)
	rc.extras.params = {
		'dockerfile': path_from(&cx.root, file, &cx.root)
		'runImage':   'true'
		'serverName': c.attribute('server-name').trim(import_whitespace)
	}
	for from, to in {
		'imageTag':      'tag'
		'containerName': 'containerName'
	} {
		field := cx.text(settings.option(from))!
		if field.present {
			rc.extras.params[to] = field.value.clone()
		}
	}
	for option in settings.children_named('option') {
		if key := option.attr('name') {
			if key !in ['sourceFilePath', 'imageTag', 'containerName'] {
				ignored << key.clone()
			}
		}
	}
	cx.machine_values = true
	return rc
}

fn (mut cx Cx) go_config(name &string, c &El, test bool) !RunConfig {
	dir, cwd := cx.cwd(c.value('working_directory'))!
	scope := match c.value('kind') {
		'FILE' { 'file' }
		'DIRECTORY' { 'directory' }
		else { 'package' }
	}
	mut target := '.'
	match scope {
		'file' {
			path := cx.path(c.value('filePath'))!
			// The fallback is expanded even when the file path is present.
			package := cx.text(c.value('package'))!
			relative := if path.present {
				path_from(&cx.root, path.value.clone(), &dir)
			} else {
				''
			}
			target = if relative != '' { relative.clone() } else { package.value.clone() }
			if target == '' {
				target = '.'
			}
		}
		'directory' {
			path := cx.path(c.value('directory'))!
			if path.present {
				relative := path_from(&cx.root, path.value.clone(), &dir)
				if relative != '' {
					target = relative.clone()
				}
			}
		}
		else {
			package := cx.text(c.value('package'))!
			if package.value != '' {
				target = package.value.clone()
			}
		}
	}
	tool := cx.text(c.value('go_parameters'))!
	raw_program := cx.text(c.value('parameters'))!
	program_args := parse_params(&raw_program.value, .double)
	pattern := cx.text(c.value('pattern'))!
	path := cx.path(c.value('output_directory'))!
	output_dir := if path.present { path_from(&cx.root, path.value.clone(), &cx.root) } else { '' }
	module_path := (cwd or { '' }).replace('\\', '/')
	run_after_build := c.option('run') != 'false'
	action := if test { 'test' } else { 'build' }
	mut args := [action.clone()]
	args << parse_params(&tool.value, .double)
	if test && pattern.value != '' {
		args << ['-run', pattern.value.clone()]
	}
	if scope == 'file' {
		for item in target.split('|') {
			part := item.trim(import_whitespace)
			if part != '' {
				args << part.clone()
			}
		}
	} else {
		args << target.clone()
	}
	if test && program_args.len > 0 {
		args << '-args'
		args << program_args.clone()
	}
	mut rc := config(name, 'go', 'go', args, 'delve')
	rc.cwd = cwd
	rc.is_test = test
	mut params := {
		'goKind':      action.clone()
		'scope':       scope.clone()
		'target':      target.clone()
		'toolArgs':    tool.value.clone()
		'programArgs': raw_program.value.clone()
		'module':      module_path
	}
	if test {
		params['pattern'] = pattern.value.clone()
	} else {
		params['outputDir'] = output_dir.clone()
		params['runAfterBuild'] = run_after_build.str()
	}
	if program_args.len > 0 {
		params['programArgv'] = json2.encode(program_args.clone())
	}
	rc.extras.params = nonempty_params(&params)
	envs(c, mut rc)
	return rc
}

fn (mut cx Cx) flutter(name &string, c &El) !RunConfig {
	path := cx.path(c.option('filePath'))!.required()!
	entry := project_path(&cx.root, &path)
	package := dart_package(&cx.root, &entry) or {
		return SkipReason{ kind: .missing_file, detail: 'pubspec.yaml' }
	}
	relative := relative_to(&entry, &package) or { entry.clone() }
	flavor := cx.text(c.option('buildFlavor'))!
	mut extra := []string{}
	if flavor.present {
		extra << '--flavor=${flavor.value}'
	}
	extra << cx.words(c.option('additionalArgs'))!
	mut rc := flutter_run(name, &cx.root, &package, &relative, extra)
	attach := cx.text(c.option('attachArgs'))!
	if attach.present {
		rc.extras.params['entry'] = relative.clone()
		rc.extras.params['attachArgs'] = attach.value.clone()
		if flavor.present {
			rc.extras.params['flavor'] = flavor.value.clone()
		}
		additional := cx.text(c.option('additionalArgs'))!
		if additional.present {
			rc.extras.params['arguments'] = additional.value.clone()
		}
	}
	for option in c.children_named('option') {
		if option.attribute('name') != 'envs' {
			continue
		}
		for m in option.children {
			for e in m.children_named('entry') {
				key := e.attribute('key')
				if key != '' {
					rc.env[key] = e.attribute('value')
				}
			}
		}
	}
	return rc
}

fn dart_package(root &string, file &string) ?string {
	parent_dir := os.parent_dir(*file)
	mut dir := if parent_dir == '' && !os.is_abs_path(*file) { '.' } else { parent_dir.clone() }
	for dir != '' && path_within(&dir, root) {
		if os.is_file(os.join_path(dir, 'pubspec.yaml')) {
			return dir.clone()
		}
		parent := os.parent_dir(dir.clone())
		if dir == parent {
			break
		}
		dir = parent
	}
	return none
}

fn flutter_run(name &string, root &string, package &string, entry &string, extra []string) RunConfig {
	mut args := ['run', '-t', entry.clone()]
	args << extra
	mut rc := config(name, 'flutter', 'flutter', args, 'dart')
	_, cwd := working_dir(root, package)
	rc.cwd = cwd
	return rc
}

fn (mut cx Cx) jar_app(name &string, c &El, mut ignored []string) !RunConfig {
	raw_jar := cx.path(c.option('JAR_PATH'))!.required()!
	dir, cwd := cx.cwd(c.option('WORKING_DIRECTORY'))!
	jar := path_from(&cx.root, raw_jar, &dir)
	mut vm := cx.words(c.option('VM_PARAMETERS'))!
	program := cx.words(c.option('PROGRAM_PARAMETERS'))!
	mut params := {
		'jarPath':     jar.clone()
		'vmOptions':   format_args(&vm)
		'programArgs': format_args(&program)
	}
	mut command := 'java'
	if c.flag('ALTERNATIVE_JRE_PATH_ENABLED') {
		jre := cx.path(c.option('ALTERNATIVE_JRE_PATH'))!
		if jre.present {
			if jre.value.contains('/') || jre.value.contains('\\') {
				path := jre.value.replace('\\', '/')
				executable := $if windows { 'java.exe' } $else { 'java' }
				command = if path.ends_with('/bin/java') || path.to_lower().ends_with('/bin/java.exe') {
					path.clone()
				} else {
					'${path.trim_right('/')}/bin/${executable}'
				}
				params['jre'] = path.clone()
			} else {
				ignored << 'JRE ${jre.value}'
			}
		}
	}
	vm << ['-jar', jar]
	vm << program
	mut rc := config(name, 'jar-application', command, vm, 'java-debug')
	rc.cwd = cwd
	rc.extras.params = params
	rc.extras.include_system_env = c.option('PASS_PARENT_ENVS') != 'false'
	envs(c, mut rc)
	return rc
}

fn (mut cx Cx) java_app(name &string, c &El, spring bool, mut ignored []string) !RunConfig {
	field := if spring { 'SPRING_BOOT_MAIN_CLASS' } else { 'MAIN_CLASS_NAME' }
	main := cx.text(c.option(field))!.required()!
	_, cwd := cx.cwd(c.option('WORKING_DIRECTORY'))!
	mut args := cx.words(c.option('VM_PARAMETERS'))!
	args << ['-cp', r'${classpath}', main]
	if spring {
		profiles := cx.text(c.option('ACTIVE_PROFILES'))!
		if profiles.present {
			args << '--spring.profiles.active=${profiles.value}'
		}
	}
	args << cx.words(c.option('PROGRAM_PARAMETERS'))!
	kind := if spring { 'spring-boot' } else { 'application' }
	mut rc := config(name, kind, 'java', args, 'java-debug')
	rc.cwd = cwd
	envs(c, mut rc)
	if module_entry := c.child('module') {
		module_name := module_entry.attribute('name')
		if module_name != '' {
			if dir := module_dir(&cx.root, &module_name) {
				rc.extras.module = dir
			} else {
				ignored << 'module ${module_name}'
			}
		}
	}
	if c.flag('ALTERNATIVE_JRE_PATH_ENABLED') {
		ignored << 'JRE'
	}
	if c.flag('INCLUDE_PROVIDED_SCOPE') {
		ignored << 'provided scope'
	}
	if c.has_children('classpathModifications') {
		ignored << 'classpath modifications'
	}
	if spring {
		if c.flag('HIDE_BANNER') {
			ignored << 'hide banner'
		}
		if c.flag('DEBUG_MODE') {
			ignored << 'debug output'
		}
		if c.has_children('additionalParameters') {
			ignored << 'override configuration properties'
		}
	}
	return rc
}

fn (mut cx Cx) shell(name &string, c &El) !RunConfig {
	dir, cwd := cx.cwd(c.option('SCRIPT_WORKING_DIRECTORY'))!
	mut rc := if c.option('EXECUTE_SCRIPT_FILE') != 'false' {
		raw := cx.path(c.option('SCRIPT_PATH'))!.required()!
		path := path_from(&cx.root, raw, &dir)
		options := cx.text(c.option('SCRIPT_OPTIONS'))!
		raw_interpreter := cx.path(c.option('INTERPRETER_PATH'))!
		interpreter := if raw_interpreter.present {
			path_from(&cx.root, raw_interpreter.value.clone(), &dir)
		} else {
			''
		}
		interpreter_options := cx.text(c.option('INTERPRETER_OPTIONS'))!
		script := if interpreter == '' { dot_slash(path.clone()) } else { path.clone() }
		command := if interpreter == '' { script.clone() } else { interpreter.clone() }
		mut args := []string{}
		if interpreter != '' {
			args << parse_params(&interpreter_options.value, .double)
			args << script.clone()
		}
		args << parse_params(&options.value, .double)
		params := {
			'mode':               'file'
			'path':               script.clone()
			'options':            options.value.clone()
			'interpreter':        interpreter.clone()
			'interpreterOptions': interpreter_options.value.clone()
		}
		mut file := config(name, 'shell', command, args, none)
		file.extras.params = nonempty_params(&params)
		file
	} else {
		raw := c.option('SCRIPT_TEXT').trim(import_whitespace)
		script := cx.expand_with(&raw, .keep)!
		if script == '' {
			return SkipReason{ kind: .nothing_to_run }
		}
		mut script_config := config(name, 'shell', script.clone(), []string{}, none)
		script_config.extras.params = {
			'mode':   'text'
			'script': script.clone()
		}
		script_config
	}
	rc.cwd = cwd
	rc.extras.emulate_terminal = c.option('EXECUTE_IN_TERMINAL') != 'false'
	envs(c, mut rc)
	return rc
}
