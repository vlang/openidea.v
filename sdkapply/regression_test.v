module sdkapply

import os
import rand
import x.json2

fn regression_directory() string {
	path := os.join_path(os.temp_dir(), 'openidea-sdk-regression-' + rand.uuid_v4())
	os.mkdir_all(path) or { panic(err) }
	return path
}

fn regression_touch(path string) {
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path, '') or { panic(err) }
}

fn regression_venv(root string) string {
	python := join(root.clone(), '.venv/' + bin_dir() + '/' + exe('python'))
	regression_touch(python.clone())
	regression_touch(join(root, '.venv/pyvenv.cfg'))
	return python
}

fn regression_server(name string) LanguageServerConfig {
	return LanguageServerConfig{ name: name.clone(), command: name.clone() }
}

fn test_owned_settings_and_configuration_snapshots_are_independent() {
	mut s := Settings{}
	s.set_text('languages.node.interpreter', '/node/original')
	retained := s.clone()
	s.set_text('languages.node.interpreter', '/node/replaced')
	assert retained.text('languages.node.interpreter') == '/node/original'
	mut cfg := regression_server('vtsls')
	set_init(mut cfg, 'typescript.tsserver.pluginPaths', json_strings(['/one']))
	mut cloned := cfg.clone()
	set_init(mut cloned, 'typescript.tsserver.pluginPaths', json_strings(['/two']))
	original := j_path(&cfg.initialization_options, 'typescript.tsserver.pluginPaths')?
	assert j_strings(&original) == ['/one']
	assert cloned.initialization_options != cfg.initialization_options
}

fn test_ruff_configuration_priority_and_invalid_toml() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	assert (ruff_configuration(root.clone(), '')!).value == none
	pyproject := join(root.clone(), 'pyproject.toml')
	os.write_file(pyproject.clone(), '[tool.ruff]\nline-length = 100\n')!
	assert (ruff_configuration(root.clone(), '.')!).value? == pyproject
	regression_touch(join(root.clone(), '.ruff.toml'))
	assert ((ruff_configuration(root.clone(), '.')!).value?).ends_with('/.ruff.toml')
	regression_touch(join(root.clone(), 'ruff.toml'))
	assert ((ruff_configuration(root.clone(), '.')!).value?).ends_with('/ruff.toml')
	os.rm(join(root.clone(), 'ruff.toml'))!
	os.rm(join(root.clone(), '.ruff.toml'))!
	os.write_file(pyproject, '[tool.ruff\n')!
	if _ := ruff_configuration(root.clone(), '.') {
		assert false
	} else {
		assert err.msg().contains('no ruff.toml')
	}
	mut cfg := regression_server('ruff')
	mut s := Settings{}
	s.set_text('languages.ruff.configurationDirectory', 'gone')
	configure_server(mut cfg, root.clone(), root.clone(), &s)
	assert (cfg.launch_error?).contains('does not exist')
}

fn test_maven_options_respect_explicit_long_attached_and_property_forms() {
	mut s := Settings{}
	s.set_text('languages.java.maven.userSettings', 'settings.xml')
	s.set_text('languages.java.maven.toolchains', 'toolchains.xml')
	s.set_text('languages.java.maven.localRepository', 'repository')
	s.set_text('languages.java.maven.threads', '2.5C')
	s.set_text('languages.java.maven.activeProfiles', 'settings-profile')
	s.set('languages.java.maven.updateSnapshots', json2.Any(true))
	options := maven_options('/p', &s)
	assert options == ['-s', '/p/settings.xml', '-t', '/p/toolchains.xml',
		'-Dmaven.repo.local=/p/repository', '-T', '2.5C', '-P', 'settings-profile', '-U']
	mut args := ['--settings=mine.xml', '--toolchains', 'mine-tools.xml', '-D', 'maven.repo.local=/mine',
		'-T8', '--activate-profiles=user', '--update-snapshots', 'test']
	original := args.clone()
	add_maven_options(mut args, options, false)
	assert args == original
	s.set_text('languages.java.maven.threads', '-2C')
	assert '-T' !in maven_options('/p', &s)
	for invalid in ['0', '2e3', '1..2', 'NaN', '.5', '1.'] {
		assert maven_thread_count(invalid) == none
	}
}

fn test_generated_maven_profiles_are_additive_only_before_original_goals() {
	mut s := Settings{}
	s.set_text('languages.java.maven.activeProfiles', 'settings')
	mut configs := [RunConfig{ id: 'maven:goal:pom.xml:verify', kind: 'maven', command: 'mvn', args: [
		'-P',
		'checkbox',
		'verify',
	] }]
	apply_to_run_configs(mut configs, '/p', &s)
	assert configs[0].args == ['-P', 'settings', '-P', 'checkbox', 'verify']
	apply_to_run_configs(mut configs, '/p', &s)
	assert configs[0].args == ['-P', 'settings', '-P', 'checkbox', 'verify']
	mut explicit := [RunConfig{ id: 'maven:goal:pom.xml:verify -P typed', kind: 'maven', command: 'mvn', args: [
		'verify',
		'-P',
		'typed',
	] }]
	apply_to_run_configs(mut explicit, '/p', &s)
	assert explicit[0].args == ['verify', '-P', 'typed']
	snapshot := configs[0].clone()
	saved := without_derived(&snapshot, '/p', &s)
	assert saved.args == ['-P', 'checkbox', 'verify']
}

fn test_preparing_a_generated_maven_goal_removes_stale_settings_and_finds_wrapper() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	wrapper := join(root.clone(), command_script('mvnw'))
	regression_touch(wrapper.clone())
	mut s := Settings{}
	s.set_text('languages.java.maven.userSettings', 'new.xml')
	mut cfg := RunConfig{ id: 'maven:goal:pom.xml:test', kind: 'maven', command: '/old/maven/bin/mvn', args: [
		'-s',
		'old.xml',
		'-T',
		'8',
		'test',
	], cwd: 'module', detected: true }
	prepare_maven_run(mut cfg, root.clone(), &s)
	assert cfg.command == wrapper
	assert cfg.args == ['-s', join(root.clone(), 'new.xml'), 'test']
	assert cfg.detected
}

fn test_generated_java_home_is_replaced_or_removed_and_user_choice_survives() {
	mut s := Settings{}
	s.set_text('languages.java.gradle.jvm', '/new-gradle-jdk')
	mut configs := [
		RunConfig{ id: 'gradle:task:build', kind: 'gradle', command: 'gradle', env: {
			'JAVA_HOME': '/old-jdk'
		} },
		RunConfig{ id: 'user', kind: 'gradle', command: 'gradle', env: {
			'JAVA_HOME': '/mine'
		} },
	]
	apply_to_run_configs(mut configs, '/p', &s)
	assert configs[0].env['JAVA_HOME'] == '/new-gradle-jdk'
	assert configs[1].env['JAVA_HOME'] == '/mine'
	s.set_text('languages.java.gradle.jvm', '')
	apply_to_run_configs(mut configs, '/p', &s)
	assert 'JAVA_HOME' !in configs[0].env
	assert configs[1].env['JAVA_HOME'] == '/mine'
	mut maven := [RunConfig{ id: 'maven:goal:pom.xml:test', kind: 'maven', command: 'mvn', env: {
		'JAVA_HOME': '/stale'
	} }]
	apply_to_run_configs(mut maven, '/p', &s)
	assert 'JAVA_HOME' !in maven[0].env
	stale := RunConfig{ id: 'gradle:task:test', kind: 'gradle', command: 'gradle', env: {
		'JAVA_HOME': '/stale'
	} }
	assert 'JAVA_HOME' !in without_derived(&stale, '/p', &s).env
}

fn test_python_runs_preserve_runner_options_and_explicit_interpreters() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	python := regression_venv(root.clone())
	s := Settings{}
	mut configs := [
		RunConfig{ kind: 'python', command: 'uv', args: ['run', '--with', 'rich', 'python', 'main.py'], detected: true },
		RunConfig{ kind: 'python', command: 'uv', args: ['run', 'python', 'main.py'], detected: true },
		RunConfig{ kind: 'pytest', command: 'uv', args: ['run', 'pytest', '-q'], detected: true },
		RunConfig{ kind: 'python', command: 'custom/python', args: ['main.py'] },
	]
	apply_to_run_configs(mut configs, root.clone(), &s)
	assert configs[0].command == 'uv'
	assert configs[0].args == ['run', '--with', 'rich', 'python', 'main.py']
	assert configs[1].command == python
	assert configs[1].args == ['main.py']
	assert configs[2].command == python
	assert configs[2].args == ['-m', 'pytest', '-q']
	assert configs[3].command == 'custom/python'
	assert configs[0].env['VIRTUAL_ENV'] == join(root.clone(), '.venv')
}

fn test_without_derived_removes_environment_to_a_fixed_point() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	python := regression_venv(root.clone())
	s := Settings{}
	mut configs := [RunConfig{ kind: 'python', command: 'python', args: ['main.py'], detected: true, env: {
		'USER_FLAG': 'keep'
	} }]
	apply_to_run_configs(mut configs, root.clone(), &s)
	assert configs[0].command == python
	assert 'PATH' in configs[0].env && 'VIRTUAL_ENV' in configs[0].env
	snapshot := configs[0].clone()
	saved := without_derived(&snapshot, root.clone(), &s)
	assert saved.command == 'python'
	assert saved.env == {
		'USER_FLAG': 'keep'
	}
	mut reapplied_configs := [saved.clone()]
	apply_to_run_configs(mut reapplied_configs, root.clone(), &s)
	assert reapplied_configs[0].command == configs[0].command
	assert reapplied_configs[0].env == configs[0].env
}

fn test_member_python_inherits_only_when_it_has_no_local_interpreter() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	primary := join(root.clone(), 'primary')
	member := join(root.clone(), 'member')
	os.mkdir_all(member)!
	main_python := regression_venv(primary.clone())
	s := Settings{}
	mut configs := [RunConfig{ kind: 'python', command: 'python', detected: true }]
	apply_to_run_configs_in(mut configs, member.clone(), primary.clone(), &s)
	assert configs[0].command == main_python
	snapshot := configs[0].clone()
	saved := without_derived_in(&snapshot, member.clone(), primary.clone(), &s)
	assert saved.command == 'python' && saved.env.len == 0
	local_python := regression_venv(member.clone())
	mut local := [RunConfig{ kind: 'python', command: 'python', detected: true }]
	apply_to_run_configs_in(mut local, member.clone(), primary.clone(), &s)
	assert local[0].command == local_python
}

fn test_run_targets_preserve_explicit_local_and_skip_plugin_toolchains() {
	mut s := Settings{}
	s.set_text('run.defaultTarget', 'remote')
	s.set_text('languages.node.runTarget', 'local')
	s.set_text('languages.node.interpreter', '/selected/node')
	s.set_text('languages.node.packageManager', 'pnpm')
	mut configs := [RunConfig{ kind: 'npm', command: 'npm', detected: true },
		RunConfig{ kind: 'node', command: 'node', extras: RunExtras{ target: 'plugin-target:x' } }]
	apply_to_run_configs(mut configs, '/p', &s)
	assert configs[0].extras.target? == ''
	assert configs[0].command == 'pnpm'
	assert 'PATH' in configs[0].env
	assert configs[1].extras.target? == 'plugin-target:x'
	assert configs[1].command == 'node' && configs[1].env.len == 0
	s.set_text('languages.python.interpreter', 'target:docker')
	assert run_target(&RunConfig{ kind: 'python', command: 'python' }, &s)? == 'docker'
}

fn test_custom_server_launch_protocol_and_jar_ordering() {
	mut s := Settings{}
	s.set_text('languageServers.custom.command', ' server.JAR ')
	s.set('languageServers.custom.args', json_strings(['--option']))
	s.set_text('languageServers.custom.env.MODE', 'user')
	s.set('languageServers.custom.features', json_strings([]string{}))
	s.set('languageServers.custom.initializationOptions.custom.nested', json2.Any(true))
	mut cfg := LanguageServerConfig{ name: 'custom', command: 'old', args: ['old'], pinned: 'approved', features: ['completion'] }
	server_launch_overrides(mut cfg, &s)
	assert cfg.command == 'java' && cfg.args == ['-jar', 'server.JAR', '--option']
	assert cfg.pinned == none
	server_protocol_overrides(mut cfg, &s)
	assert cfg.env['MODE'] == 'user'
	assert cfg.features.len == 0
	assert j_path(&cfg.initialization_options, 'custom.nested')? == json2.Any(true)
}

fn test_server_selection_disabled_custom_and_ruff_explicit_root() {
	mut s := Settings{}
	s.set('languageServers.old.enabled', json2.Any(false))
	s.set('languageServers.custom.languages', json_strings(['python']))
	s.set_text('languageServers.custom.command', ' my-server ')
	s.set_text('languages.ruff.configurationDirectory', 'ruff.toml')
	defined := [LanguageServerConfig{ name: 'old' },
		LanguageServerConfig{ name: 'ruff', require_root_marker: true }]
	result := language_servers('python', defined, &s)
	assert result.len == 2 && result[0].name == 'ruff' && !result[0].require_root_marker
	assert result[1].command == 'my-server'
	mut langs := [LanguageConfig{ id: 'python' }]
	with_custom_servers(mut langs, &s)
	with_custom_servers(mut langs, &s)
	assert langs[0].language_servers.len == 1
}

fn test_m2e_derived_repository_preserves_settings_and_escapes_xml() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	file := join(root.clone(), 'settings.xml')
	os.write_file(file.clone(), '<settings><!-- <localRepository>/bad</localRepository> --><mirrors><mirror>keep</mirror></mirrors></settings>')!
	mut s := Settings{}
	s.set_text('languages.java.maven.userSettings', 'settings.xml')
	s.set_text('languages.java.maven.localRepository', 'repo&<one>')
	derived := maven_user_settings_for_m2e_in(root.clone(), &s, root.clone())?
	assert derived != file
	content := os.read_file(derived.clone())!
	assert content.contains('<mirrors><mirror>keep</mirror></mirrors>')
	assert content.contains('repo&amp;&lt;one&gt;')
	assert settings_local_repository(derived, root.clone())? == join(root.clone(), 'repo&<one>')
	selfclosing := '<settings><localRepository /></settings>'
	assert with_local_repository(&selfclosing, '/new')? == '<settings><localRepository>/new</localRepository></settings>'
}

fn test_unpacked_gradle_distribution_requires_completion_marker() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	properties := join(root.clone(), 'gradle/wrapper/gradle-wrapper.properties')
	regression_touch(properties.clone())
	os.write_file(properties, 'distributionUrl=https\\://services.gradle.org/distributions/gradle-8.4-bin.zip\n')!
	wrapper := join(root.clone(), gradle_script('gradlew'))
	regression_touch(wrapper.clone())
	user_home := join(root.clone(), 'gradle-cache')
	dist := join(user_home.clone(), 'wrapper/dists/gradle-8.4-bin/hash')
	command := join(dist.clone(), 'gradle-8.4/bin/' + gradle_script('gradle'))
	regression_touch(command.clone())
	mut s := Settings{}
	s.set_text('languages.java.gradle.userHome', user_home.clone())
	assert gradle_command(root.clone(), root.clone(), &s) == wrapper
	regression_touch(join(dist, 'gradle-8.4-bin.zip.ok'))
	assert gradle_command(root.clone(), root.clone(), &s) == command
}

fn test_terminal_activation_checks_shell_script_and_existing_environment() {
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	_ := regression_venv(root.clone())
	s := Settings{}
	assert terminal_activation(root.clone(), &s, '/bin/bash') == none
	activate := join(root.clone(), '.venv/' + bin_dir() + '/activate')
	regression_touch(activate.clone())
	assert terminal_activation(root.clone(), &s, '/bin/bash')? == 'source ' + sh_quote(activate)
	assert terminal_activation(root.clone(), &s, 'docker') == none
	regression_touch(join(root.clone(), '.venv/' + bin_dir() + '/Activate.ps1'))
	assert (terminal_activation(root.clone(), &s, 'powershell.exe')?).starts_with("& '")
}

fn test_json_merge_replaces_arrays_and_rejects_non_toml_initialization() {
	mut cfg := regression_server('example')
	set_init(mut cfg, 'nested.values', json_strings(['old']))
	set_init(mut cfg, 'nested.keep', json2.Any(true))
	set_init(mut cfg, 'nested.values', json_strings(['new']))
	value := j_path(&cfg.initialization_options, 'nested.values')?
	assert j_strings(&value) == ['new']
	assert j_path(&cfg.initialization_options, 'nested.keep')? == json2.Any(true)
	before := j_clone(&cfg.initialization_options)
	set_init(mut cfg, 'bad', json2.Any(json2.Null{}))
	assert cfg.initialization_options == before
}

fn test_rust_version_parsing_rejects_overflow_and_uses_first_wrapper_url() {
	assert parse_version('+8.+14.2')? == Version{8, 14}
	assert parse_version('4294967296.1') == none
	assert parse_version('8.4294967296') == none
	assert parse_version('8.1_4') == none
	assert parse_version('8. 14') == none
	assert java_compliance('+17')? == JavaCompliance{'17', '17'}
	assert java_compliance('1.+8')? == JavaCompliance{'8', '1.8'}
	assert java_compliance('4294967313') == none
	root := regression_directory()
	defer { os.rmdir_all(root) or {} }
	properties := join(root.clone(), 'gradle/wrapper/gradle-wrapper.properties')
	regression_touch(properties.clone())
	os.write_file(properties.clone(), 'distributionUrl=https://example.test/other.zip\ndistributionUrl=https://example.test/gradle-8.14-bin.zip\n')!
	assert gradle_distribution_version(root.clone(), 'gradlew.bat') == none
	os.write_file(properties, 'distributionUrl=https://example.test/gradle-8.14-bin.zip\n')!
	assert gradle_distribution_version(root.clone(), 'gradlew.bat')? == Version{8, 14}
}
