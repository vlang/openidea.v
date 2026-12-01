module runimport

import os
import rand

fn test_parses_elements_attributes_and_escapes() {
	raw := '<?xml version="1.0"?>\n<project><component name="RunManager"><configuration name="a &amp; b"><option name="SCRIPT_TEXT" value="echo 1&#10;echo 2" /></configuration></component></project>'
	doc := parse(&raw)!
	assert doc.name == 'project'
	c := doc.children[0].children[0].clone()
	assert c.attribute('name') == 'a & b'
	assert c.option('SCRIPT_TEXT') == 'echo 1\necho 2'
	bad := '<a><b></a>'
	if _ := parse(&bad) {
		assert false
	}
}

fn test_xml_preserves_character_references_and_last_root() {
	raw := '<!-- ignored --><old/><?instruction test?><project raw="a\r\nb\tc" encoded="a&#10;b&#9;c"><![CDATA[ignored <text>]]></project>'
	doc := parse(&raw)!
	assert doc.name == 'project'
	assert doc.attribute('raw') == 'a b c'
	assert doc.attribute('encoded') == 'a\nb\tc'
	invalid := '<!DOCTYPE root [<!ENTITY user "value">]><root a="&user;"/>'
	parse(&invalid) or { return }
	assert false
}

fn test_file_urls_become_paths_whatever_the_drive_letter_looks_like() {
	url := 'file://C:/p'
	assert file_url_path(&url) == 'C:/p'
	backslash := r'file://C:\p'
	assert file_url_path(&backslash) == r'C:\p'
	drive := 'file:///C:/p'
	assert file_url_path(&drive) == 'C:/p'
	posix := 'file:///p/a'
	assert file_url_path(&posix) == '/p/a'
	unc := 'file://server/share'
	assert file_url_path(&unc) == '//server/share'
	bare := r'C:\p'
	assert file_url_path(&bare) == r'C:\p'
	plain := '/p/a'
	assert file_url_path(&plain) == plain
	empty := ''
	assert file_url_path(&empty) == ''
}

fn test_file_urls_preserve_paths_and_treat_localhost_as_local() {
	for url, path in {
		'file:///p/100%20':          '/p/100%20'
		'file:///p/a%E4':            '/p/a%E4'
		'file:///p/a b/中.py':       '/p/a b/中.py'
		'file://C:/a b/é':           'C:/a b/é'
		'file:///C:/a%20b':          'C:/a%20b'
		'file://localhost/p/a%20b':  '/p/a%20b'
		'file://localhost/C:/a%20b': 'C:/a%20b'
		'file://LOCALHOST/p':        '/p'
		'file://server/share/a%20b': '//server/share/a%20b'
		'file:///p/%2520':           '/p/%2520'
		'/p/a%20b':                  '/p/a%20b'
		'relative%20path':           'relative%20path'
		'https://localhost/a%20b':   'https://localhost/a%20b'
	} {
		assert file_url_path(&url) == path
	}
}

fn test_file_urls_name_absolute_paths() {
	urls := $if windows {
		['file://C:/p', 'file:///C:/p', r'file://C:\p', 'file://server/share']
	} $else {
		['file:///p/a', 'file://server/share']
	}
	for url in urls {
		assert os.is_abs_path(file_url_path(&url))
	}
}

fn test_env_files_split_on_the_path_separator() {
	posix := r'$PROJECT_DIR$/.env:$PROJECT_DIR$/.env.local'
	assert split_env_files(&posix, `:`) == [r'$PROJECT_DIR$/.env', r'$PROJECT_DIR$/.env.local']
	windows := r'C:\p\.env;C:\p\.env.local'
	assert split_env_files(&windows, `;`) == [r'C:\p\.env', r'C:\p\.env.local']
	urls := r'file://$PROJECT_DIR$/.env:file://localhost/p/a%20b:.env.local'
	assert split_env_files(&urls, `:`) == [r'file://$PROJECT_DIR$/.env', 'file://localhost/p/a%20b',
		'.env.local']
	drives := 'file://C:/p/.env:file:///D:/p/.env:file://localhost/E:/p/.env%3Adev'
	assert split_env_files(&drives, `:`) == ['file://C:/p/.env', 'file:///D:/p/.env',
		'file://localhost/E:/p/.env%3Adev']
	semicolons := 'file://C:/p/.env;file://localhost/C:/p/.env.local'
	assert split_env_files(&semicolons, `;`) == ['file://C:/p/.env', 'file://localhost/C:/p/.env.local']
	empty := ''
	assert split_env_files(&empty, `:`).len == 0
	$if windows {
		assert path_separator == `;`
	} $else {
		assert path_separator == `:`
	}
}

fn test_parameters_split_like_idea() {
	windows := r'--out C:\p\out \\srv\share'
	assert parse_params(&windows, .double) == ['--out', r'C:\p\out', r'\\srv\share']
	quoted := r' a "b c" "" d\"e "f\"g" '
	assert parse_params(&quoted, .double) == ['a', 'b c', '', 'd"e', 'f"g']
	single := "'a b'"
	assert parse_params(&single, .double) == ["'a", "b'"]
	mixed := '-k \'a b\' "c d"'
	assert parse_params(&mixed, .single) == ['-k', 'a b', 'c d']
	unterminated := '"trailing whitespace   '
	assert parse_params(&unterminated, .double) == ['trailing whitespace']
	empty := '   '
	assert parse_params(&empty, .double).len == 0
}

fn test_macros_and_settings_modules() {
	root := $if windows { r'C:\p' } $else { '/p' }
	mut cx := Cx{ root: root.clone(), home: '/home/me', modules: 1 }
	line := r'$PROJECT_DIR$/src $5 a$b'
	assert cx.expand(&line)! == '${root}/src \$5 a\$b'
	script := r'cd $PROJECT_DIR$ && $PATH$'
	assert cx.expand_with(&script, .keep)! == 'cd ${root} && \$PATH\$'
	assert !cx.machine_values
	assert dot_slash('run.sh') == './run.sh'
	assert dot_slash('../run.sh') == '../run.sh'
	assert dot_slash('/opt/run.sh') == '/opt/run.sh'
	home := r'$USER_HOME$/.venvs'
	assert cx.expand(&home)! == '/home/me/.venvs'
	assert cx.machine_values
	bad := r'$MAVEN_REPOSITORY$/x'
	cx.expand(&bad) or {
		assert err.code() == int(SkipKind.path_variable)
		assert err.msg() == r'$MAVEN_REPOSITORY$'
	}
	mut several := Cx{ root: root.clone(), modules: 2 }
	module := r'$MODULE_DIR$/x'
	several.expand(&module) or {
		assert err.code() == int(SkipKind.several_modules)
		assert err.msg() == r'$MODULE_DIR$'
	}
	project := r'$PROJECT_DIR$/x'
	assert cx.expand(&project)! == '${root}/x'
	src := os.join_path(root, 'src')
	settings := 'src/mysite/settings/dev.py'
	assert settings_module(&settings, &root, &src) == 'mysite.settings.dev'
	dotted := 'mysite.settings.dev'
	assert settings_module(&dotted, &root, &root) == dotted
	raw := '"tests"'
	assert json_string(&raw) == 'tests'
	double := '"not slow"'
	assert strip_quotes(&double) == 'not slow'
	single := "'a or b'"
	assert strip_quotes(&single) == 'a or b'
	plain := 'plain'
	assert strip_quotes(&plain) == plain
	regex := 'adds 1+1 (sum)'
	assert regex_escape(&regex) == r'adds 1\+1 \(sum\)'
}

fn fixture_dir() string {
	return os.join_path(os.temp_dir(), 'openidea-jetbrains-${rand.uuid_v4()}')
}

fn fixture_file(root &string, relative string, content string) ! {
	path := os.join_path(*root, relative)
	os.mkdir_all(os.dir(path.clone()))!
	os.write_file(path, content)!
}

fn fixture_entry(entries &[]Entry, name string) Entry {
	for entry in *entries {
		if entry.name == name {
			return entry.clone()
		}
	}
	panic('missing fixture entry ${name}')
}

fn fixture_found(entries &[]Entry, name string) Found {
	entry := fixture_entry(entries, name)
	if entry.result is Found {
		return entry.result.clone()
	}
	panic('fixture skipped: ${entry.name}')
}

fn fixture_skipped(entries &[]Entry, name string, kind SkipKind, detail string) {
	entry := fixture_entry(entries, name)
	if entry.result is SkipReason {
		assert entry.result.kind == kind
		if detail != '' {
			assert entry.result.detail == detail
		}
	} else {
		assert false
	}
}

fn test_project_files_in_precedence_order() {
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	fixture_file(&root, '.run/b.run.xml', '<component name="ProjectRunConfigurationManager"><configuration name="third" type="CompoundRunConfigurationType"><toRun name="first"/><toRun name="second"/></configuration></component>')!
	fixture_file(&root, '.run/a.run.xml', '<component name="ProjectRunConfigurationManager"><configuration name=" first " type="ShConfigurationType" singleton="false" folderName=" scripts "><option name="SCRIPT_PATH" value="launch.sh"/><method><option name="Make"/></method></configuration></component>')!
	fixture_file(&root, '.run/other.xml', '<ignore/>')!
	fixture_file(&root, '.idea/runConfigurations/a.xml', '<component name="ProjectRunConfigurationManager"><configuration name="fourth" type="unknown"/></component>')!
	fixture_file(&root, '.idea/runConfigurations/b.xml', '<broken>')!
	fixture_file(&root, '.idea/workspace.xml', '<project><component name="RunManager"><configuration name="ignore" temporary="true"/><configuration name="template" default="true"/><configuration name="second" type="NodeJSConfigurationType" path-to-js-file="server.js"/></component></project>')!
	files := jetbrains_files(&root)
	assert files.map(it.label.clone()) == ['.run/a.run.xml', '.run/b.run.xml',
		'.idea/runConfigurations/a.xml', '.idea/runConfigurations/b.xml', '.idea/workspace.xml']
	entries := jetbrains_entries(&root, &map[string]string{})
	assert entries.len == 5
	assert entries.map(it.name.clone()) == ['first', 'third', 'fourth', '.idea/runConfigurations/b.xml',
		'second']
	first := fixture_found(&entries, 'first')
	assert first.config.command == './launch.sh'
	assert first.config.allow_parallel
	assert first.config.extras.folder == ?string('scripts')
	assert first.ignored == ['before launch']
	third := fixture_found(&entries, 'third')
	assert third.members == ['first', 'second']
	assert third.config.id == ''
	fixture_skipped(&entries, 'fourth', .unsupported_type, 'unknown')
	fixture_skipped(&entries, '.idea/runConfigurations/b.xml', .invalid_file, '')
	fixture_file(&root, '.idea/workspace.xml', '<project><component name="RunManager"><configuration default="true"/></component></project>')!
	assert jetbrains_files(&root).len == 4
}

fn test_converts_python_django_and_test_configurations() {
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	fixture_file(&root, 'poetry.lock', '')!
	fixture_file(&root, 'pkg/manage.py', '')!
	fixture_file(&root, 'pkg/test_money.py', '')!
	fixture_file(&root, '.run/python.run.xml', r'<component name="ProjectRunConfigurationManager">
		<configuration name="Python" type="PythonConfigurationType">
			<option name="SDK_HOME" value="$USER_HOME$/bin/python"/>
			<option name="WORKING_DIRECTORY" value="file://$PROJECT_DIR$/pkg"/>
			<option name="SCRIPT_NAME" value="file://$PROJECT_DIR$/pkg/test_money.py"/>
			<option name="INTERPRETER_OPTIONS" value="-u"/>
			<option name="PARAMETERS" value="&quot;two words&quot;"/>
			<option name="PARENT_ENVS" value="false"/>
			<option name="ENV_FILES" value="$PROJECT_DIR$/.env"/>
			<option name="RUN_TOOL" value="true"/>
			<envs><env name="RAW" value="$HOME$"/></envs>
			<extension name="net.ashald.envfile"><option name="IS_ENABLED" value="true"/><ENTRIES><ENTRY PATH="more.env"/><ENTRY PATH="script.env" IS_EXECUTABLE="true"/></ENTRIES></extension>
		</configuration>
		<configuration name="Server" type="Python.DjangoServer">
			<option name="host" value="localhost"/><option name="runNoReload" value="true"/>
		</configuration>
		<configuration name="Django tests" type="DjangoTestsConfigurationType">
			<option name="WORKING_DIRECTORY" value="$PROJECT_DIR$/pkg"/><option name="CUSTOM_SETTINGS" value="true"/>
			<option name="SETTINGS_FILE" value="pkg/mysite/settings.py"/>
		</configuration>
		<configuration name="Pytest" type="tests" factoryName="py.test">
			<option name="_new_targetType" value="&quot;PYTHON&quot;"/><option name="_new_target" value="pkg.test_money.Round"/>
			<option name="_new_parameters" value="case1"/><option name="_new_keywords" value="&quot;not slow&quot;"/>
		</configuration>
		<configuration name="Unit" type="tests" factoryName="Unittests">
			<option name="_new_target" value="pkg"/><option name="_new_pattern" value="test_*.py"/>
		</configuration>
		<configuration name="Doc" type="tests" factoryName="Doctests">
			<option name="_new_targetType" value="PYTHON"/><option name="_new_target" value="pkg.test_money.Round.test"/>
		</configuration>
		<configuration name="Bad" type="tests" factoryName="unknown"/>
	</component>')!
	home := $if windows { 'C:/home' } $else { '/home' }
	environment := {
		'HOME': home.clone()
	}
	entries := jetbrains_entries(&root, &environment)
	python_entry := fixture_found(&entries, 'Python')
	assert python_entry.config.command == '${home}/bin/python'
	assert python_entry.config.cwd == ?string('pkg')
	assert python_entry.config.args == ['-u', 'test_money.py', 'two words']
	assert python_entry.config.env['RAW'] == r'$HOME$'
	assert python_entry.config.extras.env_files == ['.env', 'more.env']
	assert !python_entry.config.extras.include_system_env
	assert python_entry.config.extras.local
	assert python_entry.ignored == ['EnvFile script.env', 'RUN_TOOL']
	server := fixture_found(&entries, 'Server').config
	assert server.command == 'poetry'
	assert server.args == ['run', 'python', 'pkg/manage.py', 'runserver', 'localhost:8000', '--noreload']
	assert !server.extras.local
	django := fixture_found(&entries, 'Django tests').config
	assert django.kind == 'django-test'
	assert django.is_test
	assert django.args == ['run', 'python', 'manage.py', 'test', '--settings', 'mysite.settings']
	assert fixture_found(&entries, 'Pytest').config.args == ['run', 'python', '-m', 'pytest',
		'pkg/test_money.py::Round[case1]', '-k', 'not slow']
	assert fixture_found(&entries, 'Unit').config.args == ['run', 'python', '-m', 'unittest', 'discover',
		'-s', 'pkg', '-p', 'test_*.py']
	assert fixture_found(&entries, 'Doc').config.args == ['run', 'python', '-m', 'doctest',
		'pkg/test_money.py::Round.test']
	fixture_skipped(&entries, 'Bad', .unsupported_type, 'tests (unknown)')
}

fn test_converts_javascript_jvm_and_shell_configurations() {
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	fixture_file(&root, 'pnpm-lock.yaml', '')!
	fixture_file(&root, 'app/package.json', '{"packageManager":"yarn@4"}')!
	fixture_file(&root, 'app/pom.xml', '<project><parent><artifactId>base</artifactId></parent><artifactId>server</artifactId></project>')!
	fixture_file(&root, '.run/launch.run.xml', r'<component name="ProjectRunConfigurationManager">
		<configuration name="Npm" type="js.build_tools.npm">
			<package-json value="$PROJECT_DIR$/app/package.json"/><scripts><script value="test:ci"/><script value="other"/></scripts>
			<arguments value="&quot;two words&quot;"/><node-interpreter value="file://$PROJECT_DIR$/node"/>
		</configuration>
		<configuration name="Jest" type="JavaScriptTestRunnerJest">
			<working-dir value="$PROJECT_DIR$/app"/><config-file value="$PROJECT_DIR$/app/jest.conf.js"/>
			<scope-kind value="TEST"/><test-file value="$PROJECT_DIR$/app/main.test.js"/>
			<test-names><test-name value="adds 1+1 (sum)"/></test-names>
		</configuration>
		<configuration name="Vitest" type="JavaScriptTestRunnerVitest">
			<scope-kind value="DIRECTORY"/><test-directory value="$PROJECT_DIR$/app"/><vitest-options value="--silent"/>
		</configuration>
		<configuration name="Node" type="NodeJSConfigurationType" node-interpreter="custom" pass-parent-envs="false" path-to-js-file="$PROJECT_DIR$/app/main.js" node-parameters="--trace"/>
		<configuration name="Java" type="Application">
			<module name="server"/><option name="MAIN_CLASS_NAME" value="com.example.Main"/>
			<option name="INCLUDE_PROVIDED_SCOPE" value="true"/>
		</configuration>
		<configuration name="Jar" type="JarApplication">
			<option name="JAR_PATH" value="app/main.jar"/><option name="VM_PARAMETERS" value="-Xmx1g"/>
			<option name="ALTERNATIVE_JRE_PATH_ENABLED" value="true"/><option name="ALTERNATIVE_JRE_PATH" value="$PROJECT_DIR$/jdk"/>
		</configuration>
		<configuration name="Spring" type="SpringBootApplicationConfigurationType">
			<option name="SPRING_BOOT_MAIN_CLASS" value="com.example.Main"/><option name="ACTIVE_PROFILES" value="local"/>
			<option name="HIDE_BANNER" value="true"/><additionalParameters><option value="x"/></additionalParameters>
		</configuration>
		<configuration name="Script" type="ShConfigurationType">
			<option name="EXECUTE_SCRIPT_FILE" value="false"/><option name="SCRIPT_TEXT" value="cd $PROJECT_DIR$ &amp;&amp; echo $ENV$"/>
		</configuration>
	</component>')!
	entries := jetbrains_entries(&root, &map[string]string{})
	npm_entry := fixture_found(&entries, 'Npm')
	assert npm_entry.config.command == 'yarn'
	assert npm_entry.config.cwd == ?string('app')
	assert npm_entry.config.args == ['run', 'test:ci', 'two words']
	assert npm_entry.config.is_test
	assert npm_entry.config.extras.params['arguments'] == "'two words'"
	assert npm_entry.ignored == ['scripts']
	assert fixture_found(&entries, 'Jest').config.args == ['jest', '--config', 'jest.conf.js',
		'main.test.js', '-t', r'^adds 1\+1 \(sum\)$']
	assert fixture_found(&entries, 'Vitest').config.args == ['vitest', 'run', '--silent', 'app']
	node_entry := fixture_found(&entries, 'Node')
	assert node_entry.config.args == ['--trace', 'app/main.js']
	assert node_entry.ignored == ['node-interpreter']
	assert !node_entry.config.extras.include_system_env
	java := fixture_found(&entries, 'Java')
	assert java.config.args == ['-cp', r'${classpath}', 'com.example.Main']
	assert java.config.extras.module == ?string('app')
	assert java.ignored == ['provided scope']
	jar := fixture_found(&entries, 'Jar')
	assert jar.config.args == ['-Xmx1g', '-jar', 'app/main.jar']
	assert jar.config.command.contains('/jdk/bin/java')
	spring := fixture_found(&entries, 'Spring')
	assert spring.config.args == ['-cp', r'${classpath}', 'com.example.Main',
		'--spring.profiles.active=local']
	assert spring.ignored == ['hide banner', 'override configuration properties']
	script := fixture_found(&entries, 'Script')
	assert script.config.command == 'cd ${root} && echo \$ENV\$'
	assert script.config.extras.emulate_terminal
}

fn test_converts_go_flutter_docker_and_reports_missing_inputs() {
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	fixture_file(&root, 'app/pubspec.yaml', 'dependencies:\n  flutter:\n    sdk: flutter')!
	fixture_file(&root, '.idea/modules.xml', '<project><component name="ProjectModuleManager"><modules><module/><module/></modules></component></project>')!
	fixture_file(&root, '.run/launch.run.xml', r'<component name="ProjectRunConfigurationManager">
		<configuration name="Go" type="GoApplicationRunConfiguration">
			<working_directory value="$PROJECT_DIR$/app"/><kind value="DIRECTORY"/><directory value="$PROJECT_DIR$/app"/>
			<output_directory value="$PROJECT_DIR$/out"/><option name="run" value="false"/><parameters value="-v"/>
		</configuration>
		<configuration name="Go test" type="GoTestRunConfiguration">
			<kind value="FILE"/><filePath value="a_test.go| b_test.go"/><go_parameters value="-count=1"/>
			<parameters value="&quot;two words&quot;"/><pattern value="TestFoo"/>
		</configuration>
		<configuration name="Flutter" type="FlutterRunConfigurationType">
			<option name="filePath" value="$PROJECT_DIR$/app/lib/main.dart"/><option name="buildFlavor" value="dev"/>
			<option name="additionalArgs" value="--debug"/><option name="attachArgs" value="--verbose"/>
			<option name="envs"><map><entry key="MODE" value="dev"/></map></option>
		</configuration>
		<configuration name="Docker" type="docker-deploy" server-name=" Local ">
			<deployment type="dockerfile"><settings><option name="sourceFilePath" value="$PROJECT_DIR$/app/Dockerfile"/>
			<option name="imageTag" value="dev"/><option name="other" value="ignored"/></settings></deployment>
		</configuration>
		<configuration name="Wrong Docker" type="docker-deploy"><deployment type="compose"/></configuration>
		<configuration name="Missing Dart" type="FlutterRunConfigurationType"><option name="filePath" value="lib/main.dart"/></configuration>
		<configuration name="Missing script" type="ShConfigurationType"/>
		<configuration name="Variable" type="ShConfigurationType"><option name="SCRIPT_PATH" value="$UNKNOWN$/run.sh"/></configuration>
		<configuration name="Django" type="Python.DjangoServer"/>
		<configuration name="Modules" type="Application"><option name="MAIN_CLASS_NAME" value="$MODULE_DIR$/src"/></configuration>
		<configuration type="Application"/>
	</component>')!
	entries := jetbrains_entries(&root, &map[string]string{})
	go_entry := fixture_found(&entries, 'Go').config
	assert go_entry.args == ['build', '.']
	assert go_entry.cwd == ?string('app')
	assert go_entry.extras.params['outputDir'] == 'out'
	assert go_entry.extras.params['runAfterBuild'] == 'false'
	go_test_entry := fixture_found(&entries, 'Go test').config
	assert go_test_entry.args == ['test', '-count=1', '-run', 'TestFoo', 'a_test.go', 'b_test.go',
		'-args', 'two words']
	assert go_test_entry.extras.params['programArgv'] == '["two words"]'
	flutter_entry := fixture_found(&entries, 'Flutter').config
	assert flutter_entry.args == ['run', '-t', 'lib/main.dart', '--flavor=dev', '--debug']
	assert flutter_entry.cwd == ?string('app')
	assert flutter_entry.env['MODE'] == 'dev'
	assert flutter_entry.extras.params['attachArgs'] == '--verbose'
	docker_entry := fixture_found(&entries, 'Docker')
	assert docker_entry.config.extras.params['dockerfile'] == 'app/Dockerfile'
	assert docker_entry.config.extras.params['serverName'] == 'Local'
	assert docker_entry.config.extras.local
	assert docker_entry.ignored == ['other']
	fixture_skipped(&entries, 'Wrong Docker', .unsupported_type, 'docker-deploy (compose)')
	fixture_skipped(&entries, 'Missing Dart', .missing_file, 'pubspec.yaml')
	fixture_skipped(&entries, 'Missing script', .nothing_to_run, '')
	fixture_skipped(&entries, 'Variable', .path_variable, r'$UNKNOWN$')
	fixture_skipped(&entries, 'Django', .missing_file, 'manage.py')
	fixture_skipped(&entries, 'Modules', .several_modules, r'$MODULE_DIR$')
	fixture_skipped(&entries, '', .invalid, '')
}
