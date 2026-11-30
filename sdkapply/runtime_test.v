module sdkapply

import os
import rand
import x.json2

fn fixture_directory() string {
	path := os.join_path(os.temp_dir(), 'openidea-sdkapply-' + rand.uuid_v4())
	os.mkdir_all(path) or { panic(err) }
	return path
}

fn touch(path string) {
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path, '') or { panic(err) }
}

fn venv(dir string) string {
	python := join(dir.clone(), '.venv/' + bin_dir() + '/' + exe('python'))
	touch(python.clone())
	touch(join(dir, '.venv/pyvenv.cfg'))
	return python
}

fn text(path string) string { return path.clone() }

fn options(cfg &LanguageServerConfig) json2.Any { return j_clone(&cfg.initialization_options) }

fn prefs_path(value &json2.Any) string {
	url := j_path(value, 'settings.java.settings.url') or { panic('missing preferences URL') }
	uri := j_string(&url) or { panic('preferences URL is not text') }
	assert uri.starts_with('file://')
	encoded := uri['file://'.len..]
	mut bytes := []u8{}
	mut i := 0
	for i < encoded.len {
		if encoded[i] == `%` && i + 2 < encoded.len {
			bytes << u8(encoded[i + 1..i + 3].parse_uint(16, 8) or { panic(err) })
			i += 3
		} else {
			bytes << encoded[i]
			i++
		}
	}
	return bytes.bytestr()
}

fn expect_text(value &json2.Any, path string, expected string) {
	actual := j_path(value, path) or { panic('missing ${path}') }
	assert (j_string(&actual) or { panic('not text') }) == expected
}

fn expect_int(value &json2.Any, path string, expected int) {
	actual := j_path(value, path) or { panic('missing ${path}') }
	assert actual.int() == expected
}

fn expect_bool(value &json2.Any, path string, expected bool) {
	actual := j_path(value, path) or { panic('missing ${path}') }
	assert actual is bool
	if actual is bool {
		assert actual == expected
	}
}

fn expect_strings(value &json2.Any, path string, expected &[]string) {
	actual := j_path(value, path) or { panic('missing ${path}') }
	assert j_strings(&actual) == *expected
}

fn server(name string) LanguageServerConfig {
	return LanguageServerConfig{ name: name.clone(), command: name.clone() }
}

fn test_user_paths_follow_the_interpreter_and_skip_what_cannot_be_imported() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	lib := join(root.clone(), 'shared')
	other := join(root.clone(), 'other')
	os.mkdir_all(lib) or { panic(err) }
	os.mkdir_all(other) or { panic(err) }
	python := venv(root.clone())
	other_python := join(root.clone(), 'other-python')
	mut paths := map[string]json2.Any{}
	j_insert(mut paths, python.clone(), json_strings([lib.clone(), join(root.clone(), 'gone'),
		lib.clone(), 'relative', python.clone()]))
	j_insert(mut paths, other_python.clone(), json_strings([other.clone()]))
	mut s := Settings{}
	s.set('languages.python.interpreterPaths', json2.Any(paths))
	assert interpreter_user_paths(python.clone(), &s) == [lib]
	assert interpreter_user_paths(other_python.clone(), &s) == [other]
	assert interpreter_user_paths(join(root.clone(), 'unknown-python'), &s).len == 0
}

fn test_a_folder_that_stays_off_the_import_path_says_why() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	assert user_path(text(root.clone()))! == root
	for invalid in ['relative/dir', ' ', root + path_separator() + 'odd'] {
		if _ := user_path(invalid) {
			assert false
		} else {
			assert err.msg() == 'invalid'
		}
	}
	if _ := user_path(join(root.clone(), 'gone')) {
		assert false
	} else {
		assert err.msg() == 'missing'
	}
}

fn test_a_language_server_takes_the_interpreter_of_its_own_folder() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	sub := join(root.clone(), 'services/api')
	python := venv(root.clone())
	sub_python := venv(sub.clone())
	mut s := Settings{}
	assert python_server_interpreter(root.clone(), root.clone(), &s)? == python
	assert python_server_interpreter(root.clone(), sub.clone(), &s)? == sub_python
	s.set_text('languages.python.interpreter', python.clone())
	assert python_server_interpreter(root.clone(), sub.clone(), &s)? == python
	s.set_text('languages.python.interpreter', 'target:docker')
	assert python_server_interpreter(root.clone(), root.clone(), &s) == none
}

fn test_serial_version_inspection_sets_the_compiler_option() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	mut cfg := server('jdtls')
	configure_java_compiler(mut cfg, root.clone(), &InspectionSettings{})
	off := prefs_path(options(&cfg))
	assert !(os.read_file(off.clone())!).contains('missingSerialVersion')
	for severity in [InspectionLevel.warning, .error, .weak_warning] {
		profile := InspectionSettings{ active: {
			serial_version_inspection: InspectionOverride{ enabled: true, severity: severity }
		} }
		mut selected := server('jdtls')
		configure_java_compiler(mut selected, root.clone(), &profile)
		path := prefs_path(options(&selected))
		assert path != off
		level := match severity {
			.error { 'error' }
			.warning { 'warning' }
			else { 'info' }
		}
		assert (os.read_file(path)!).ends_with('missingSerialVersion=${level}\n')
	}
	severity_only := InspectionSettings{ active: {
		serial_version_inspection: InspectionOverride{ severity: .error }
	} }
	mut selected := server('jdtls')
	configure_java_compiler(mut selected, root.clone(), &severity_only)
	assert prefs_path(options(&selected)) == off
}

fn test_compiler_defaults_live_in_the_cache_and_preserve_other_options() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	cache := join(root.clone(), 'cache with spaces 测试')
	mut cfg := server('jdtls')
	set_init(mut cfg, 'settings.java.format.tabSize', json2.Any(4))
	configure_java_compiler(mut cfg, cache.clone(), &InspectionSettings{})
	first := options(&cfg)
	url := j_path(&first, 'settings.java.settings.url')?
	assert !(j_string(&url)?).contains(' ')
	path := prefs_path(&first)
	assert path.starts_with(cache)
	content := os.read_file(path.clone())!
	assert content == defaults
	expect_int(&first, 'settings.java.format.tabSize', 4)
	modified := os.file_last_mod_unix(path.clone())
	configure_java_compiler(mut cfg, cache.clone(), &InspectionSettings{})
	assert os.file_last_mod_unix(path) == modified
	assert options(&cfg) == first
}

fn test_explicit_compiler_settings_keep_priority() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	mut cfg := server('jdtls')
	set_init(mut cfg, 'settings.java.settings.url', json2.Any('own.prefs'))
	configure_java_compiler(mut cfg, root.clone(), &InspectionSettings{})
	expect_text(&cfg.initialization_options, 'settings.java.settings.url', 'own.prefs')
	for path in ['java.settings.url', 'settings.java.settings.url'] {
		cfg.settings = json2.Any(json2.Null{})
		mut s := Settings{}
		value := layer(path.clone(), json2.Any('custom.prefs'))
		s.set('languageServers.jdtls.settings', j_clone(&value))
		server_protocol_overrides(mut cfg, &s)
		assert cfg.settings == value
	}
	mut s := Settings{}
	s.set_text('languageServers.jdtls.initializationOptions.settings.java.settings.url', 'user.prefs')
	server_protocol_overrides(mut cfg, &s)
	expect_text(&cfg.initialization_options, 'settings.java.settings.url', 'user.prefs')
}

fn fixture_jdks() []Jdk {
	return [Jdk{'/jdks/25', 25}, Jdk{'/jdks/21', 21}, Jdk{'/jdks/17', 17}, Jdk{'/jdks/11', 11},
		Jdk{'/jdks/8', 8}]
}

fn test_gradle_runs_use_the_builds_toolchain_without_overriding_user_choices() {
	installed := fixture_jdks()
	cases := [[9, 0, 8, 17], [8, 4, 21, 17], [8, 5, 21, 21], [7, 2, 21, 11], [9, 0, 25, 21],
		[9, 1, 25, 25]]
	for row in cases {
		picked := gradle_run_jdk(u32(row[2]), none, installed, Version{u32(row[0]), u32(row[1])})?
		assert picked.major == u32(row[3])
		forced := gradle_run_jdk(u32(row[2]), installed[0].clone(), installed, Version{u32(row[0]), u32(row[1])})?
		assert forced.major == 25
	}
	assert (gradle_run_jdk(u32(21), none, installed, none)?).major == 21
	assert (gradle_run_jdk(u32(19), none, installed, none)?).major == 21
	assert gradle_run_jdk(none, none, installed, none) == none
	assert (newest_gradle_jdk(Version{8, 4}, installed)?).major == 17
	assert (newest_gradle_jdk(Version{7, 2}, installed)?).major == 11
	assert (newest_gradle_jdk(Version{9, 1}, installed)?).major == 25
	assert newest_gradle_jdk(Version{9, 0}, installed[4..]) == none
	mut s := Settings{}
	s.set_text('languages.java.gradle.jvm', 'custom-gradle-jdk')
	assert gradle_env('/project', &s, {
		'JAVA_HOME': '/fallback'
	})['JAVA_HOME'] == '/project/custom-gradle-jdk'
}

fn test_reads_wrapper_and_local_gradle_versions_without_running_them() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	properties := join(root.clone(), 'gradle/wrapper/gradle-wrapper.properties')
	touch(properties.clone())
	os.write_file(properties, 'distributionUrl=https\\://services.gradle.org/distributions/gradle-8.4.0-bin.zip\n')!
	for command in ['./gradlew', 'gradlew.bat'] {
		assert gradle_distribution_version(root.clone(), command)? == Version{8, 4}
	}
	for layout in ['lib', 'libexec/lib'] {
		home := join(root.clone(), layout.replace('/', '-'))
		command := join(home.clone(), 'bin/gradle')
		touch(command.clone())
		touch(join(home.clone(), layout + '/gradle-launcher-9.0.0.jar'))
		assert gradle_distribution_version(root.clone(), command)? == Version{9, 0}
	}
}

fn fixture_vue_package(command string, _ string) ?string {
	if !command.contains('/tools/') { return none }
	return join(parent_dir(parent_dir(command)), '@vue/language-server')
}

fn fixture_native_typescript(package string) ?string {
	path := join(package, 'native-tsc')
	if os.is_file(path) { return path }
	return none
}

fn vue_settings(root string) Settings {
	mut s := Settings{ services: Services{ vue_package: fixture_vue_package, native_typescript: fixture_native_typescript } }
	s.set_text('tools.vue-language-server.path', join(root, 'tools/node_modules/.bin/vue-language-server'))
	return s
}

fn test_hybrid_vtsls_gets_one_server_a_full_heap_and_no_type_acquisition() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	touch(join(root.clone(), 'tsconfig.json'))
	mut s := vue_settings(root.clone())
	mut cfg := server('vtsls')
	configure_server(mut cfg, root.clone(), root.clone(), &s)
	expect_text(&cfg.initialization_options, 'typescript.tsserver.useSyntaxServer', 'never')
	expect_int(&cfg.initialization_options, 'typescript.tsserver.maxTsServerMemory', 8192)
	expect_bool(&cfg.initialization_options, 'typescript.disableAutomaticTypeAcquisition', true)
	s.set('languages.typescript.tsserverMaxMemory', json2.Any(6144))
	mut custom := server('vtsls')
	configure_server(mut custom, root.clone(), root.clone(), &s)
	expect_int(&custom.initialization_options, 'typescript.tsserver.maxTsServerMemory', 6144)
}

fn fixture_declared_plugins(root string) map[string]string {
	mut result := map[string]string{}
	content := os.read_file(join(root.clone(), 'tsconfig.json')) or { return result }
	value := json2.decode[json2.Any](content) or { return result }
	plugins := j_path(&value, 'compilerOptions.plugins') or { return result }
	for plugin in j_array(&plugins) {
		name := j_text(&plugin, 'name')
		if name != '' { result[name.clone()] = join(root.clone(), 'node_modules/' + name) }
	}
	return result
}

fn fixture_plugin_probe(data string, _ string, packages map[string]string) ?string {
	if packages.len == 0 { return none }
	location := join(data, 'probe')
	for name, _ in packages { touch(join(location.clone(), 'node_modules/' + name + '/index.js')) }
	return location
}

fn test_vtsls_probes_the_tsconfig_plugins_but_not_its_global_ones() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	data := join(root.clone(), 'data')
	mut cfg := server('vtsls')
	cfg.tsserver_project = true
	cfg.services = Services{ declared_plugins: fixture_declared_plugins, plugin_probe: fixture_plugin_probe }
	push_global_plugin(mut cfg, layer('name', json2.Any('@vue/typescript-plugin')))
	os.write_file(join(root.clone(), 'tsconfig.json'), '{"compilerOptions":{"strict":true}}')!
	assert !configure_tsconfig_plugins(mut cfg, root.clone(), data.clone())
	os.write_file(join(root.clone(), 'tsconfig.json'), '{"compilerOptions":{"plugins":[{"name":"next"},{"name":"@vue/typescript-plugin"}]}}')!
	assert configure_tsconfig_plugins(mut cfg, root.clone(), data.clone())
	assert os.is_file(join(data.clone(), 'probe/node_modules/next/index.js'))
	assert !os.exists(join(data.clone(), 'probe/node_modules/@vue/typescript-plugin'))
	cfg.tsserver_project = false
	assert !configure_tsconfig_plugins(mut cfg, root.clone(), data.clone())
}

fn test_typescript_7_keeps_vtsls_when_the_vue_server_is_installed() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	os.write_file(join(root.clone(), 'package.json'), '{"dependencies":{"vue":"^3.0.0"}}')!
	native := join(root.clone(), 'node_modules/typescript/native-tsc')
	touch(native.clone())
	mut s := vue_settings(root.clone())
	s.set_text('languages.typescript.version', 'workspace')
	mut cfg := server('vtsls')
	cfg.tsserver_project = true
	configure_server(mut cfg, root.clone(), root.clone(), &s)
	assert cfg.command == 'vtsls'
	assert cfg.tsserver_project_extras.extensions == ['vue']
	plugins := j_path(&cfg.initialization_options, 'vtsls.tsserver.globalPlugins')?
	assert plugin_name_at(j_array(&plugins), 0) == '@vue/typescript-plugin'
	mut other := server('typescript-language-server')
	configure_server(mut other, root.clone(), root.clone(), &s)
	assert other.command == native
	assert other.args == ['--lsp', '--stdio']
	assert !other.tsserver_project
}

fn test_hybrid_without_a_config_keeps_type_acquisition_and_plain_vtsls_stays_default() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	mut s := vue_settings(root.clone())
	mut cfg := server('vtsls')
	configure_server(mut cfg, root.clone(), root.clone(), &s)
	assert j_path(&cfg.initialization_options, 'typescript.disableAutomaticTypeAcquisition') == none
	expect_int(&cfg.initialization_options, 'typescript.tsserver.maxTsServerMemory', 8192)
	s.set_text('tools.vue-language-server.path', 'bare-vue-language-server')
	mut plain := server('vtsls')
	configure_server(mut plain, root.clone(), root.clone(), &s)
	assert j_path(&plain.initialization_options, 'typescript.tsserver.useSyntaxServer') == none
	assert j_path(&plain.initialization_options, 'typescript.tsserver.maxTsServerMemory') == none
	s.set('languages.typescript.tsserverMaxMemory', json2.Any(12288))
	configure_server(mut plain, root.clone(), root.clone(), &s)
	expect_int(&plain.initialization_options, 'typescript.tsserver.maxTsServerMemory', 12288)
}

fn test_default_maven_repository_reads_the_user_settings() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	assert default_maven_repository_in(root.clone())? == join(root.clone(), '.m2/repository')
	file := join(root.clone(), '.m2/settings.xml')
	touch(file.clone())
	os.write_file(file.clone(), '<settings><!-- <localRepository>/old</localRepository> --><localRepository>/repo</localRepository></settings>')!
	assert default_maven_repository_in(root.clone())? == '/repo'
	os.write_file(file.clone(), '<settings><localRepository>\${user.home}/local</localRepository></settings>')!
	assert default_maven_repository_in(root.clone())? == join(root.clone(), 'local')
	os.write_file(file, '<settings><localRepository>\${unknown}/local</localRepository></settings>')!
	assert default_maven_repository_in(root.clone())? == join(root.clone(), '.m2/repository')
}

fn test_maven_sources_download_follows_the_setting() {
	mut s := Settings{}
	mut cfg := server('jdtls')
	set_settings(mut cfg, 'java.maven.downloadSources', json2.Any(true))
	configure_maven_sources(mut cfg, &s)
	expect_bool(&cfg.settings, 'java.maven.downloadSources', false)
	expect_bool(&cfg.settings, 'java.maven.updateSnapshots', false)
	s.set('languages.java.maven.downloadSources', json2.Any(true))
	s.set('languages.java.maven.updateSnapshots', json2.Any(true))
	configure_maven_sources(mut cfg, &s)
	expect_bool(&cfg.settings, 'java.maven.downloadSources', true)
	expect_bool(&cfg.settings, 'java.maven.updateSnapshots', true)
	mut other := server('kotlin')
	configure_maven_sources(mut other, &s)
	assert other.settings is json2.Null
}

fn test_gradle_import_runs_the_gradle_the_ide_builds_with() {
	mut s := Settings{}
	mut cfg := server('jdtls')
	set_settings(mut cfg, 'java.import.gradle.enabled', json2.Any(true))
	initial := cfg.clone()
	configure_gradle_runtime(mut cfg, '/p', '/p', &s)
	assert cfg.settings == initial.settings
	s.set_text('languages.java.gradle.distribution', 'local')
	s.set_text('languages.java.gradle.home', 'tools/gradle-5.2.1')
	s.set_text('languages.java.gradle.userHome', '/caches/gradle')
	s.set_text('languages.java.gradle.jvm', '/jdk/8')
	configure_gradle_runtime(mut cfg, '/p', '/p', &s)
	expect_bool(&cfg.settings, 'java.import.gradle.enabled', true)
	expect_text(&cfg.settings, 'java.import.gradle.home', '/p/tools/gradle-5.2.1')
	expect_bool(&cfg.settings, 'java.import.gradle.wrapper.enabled', false)
	expect_text(&cfg.settings, 'java.import.gradle.user.home', '/caches/gradle')
	expect_text(&cfg.settings, 'java.import.gradle.java.home', '/jdk/8')
	mut wrapper := initial.clone()
	s.set_text('languages.java.gradle.distribution', 'wrapper')
	configure_gradle_runtime(mut wrapper, '/p', '/p', &s)
	assert j_path(&wrapper.settings, 'java.import.gradle.home') == none
	assert j_path(&wrapper.settings, 'java.import.gradle.wrapper') == none
}

fn test_gradle_import_adds_the_projects_a_source_set_compiles_against() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	spaced := join(root.clone(), 'Application Support/gradle')
	plain := join(root.clone(), 'cache/gradle')
	mut cfg := server('jdtls')
	set_settings(mut cfg, 'java.import.gradle.enabled', json2.Any(true))
	configure_gradle_classpath(mut cfg, [spaced.clone(), plain.clone()])
	expect_bool(&cfg.settings, 'java.import.gradle.enabled', true)
	value := j_path(&cfg.settings, 'java.import.gradle.arguments')?
	args := j_strings(&value)
	assert args[0] == '--init-script'
	assert parent_dir(args[1]) == plain
	assert !os.exists(spaced)
	assert os.read_file(args[1])! == script
	mut other := server('pyright')
	configure_gradle_classpath(mut other, [plain.clone()])
	assert other.settings is json2.Null
	mut nowhere := server('jdtls')
	configure_gradle_classpath(mut nowhere, [spaced.clone()])
	assert nowhere.settings is json2.Null
}

fn test_gradle_classpath_script_applies_plugins_to_the_project() {
	for line in script.split_into_lines() {
		assert !line.trim_left(' \t').starts_with('apply ')
	}
	assert script.contains("project.apply plugin: 'eclipse'")
}

fn fixture_jdk(root string, major u32) string {
	home := join(root, 'jdk${major}')
	touch(join(home.clone(), 'bin/' + exe('java')))
	touch(join(home.clone(), 'bin/' + exe('javac')))
	os.write_file(join(home.clone(), 'release'), 'JAVA_VERSION="${major}.0.2"\n') or { panic(err) }
	return home
}

fn test_gradle_import_of_a_gradle_build_runs_on_the_project_jdk_like_the_ides_builds() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	os.write_file(join(root.clone(), 'build.gradle'), "plugins { id 'java' }")!
	jdk := fixture_jdk(root.clone(), 11)
	mut s := Settings{}
	s.set_text('languages.java.jdk', jdk.clone())
	mut cfg := server('jdtls')
	configure_gradle_runtime(mut cfg, root.clone(), root.clone(), &s)
	expect_text(&cfg.settings, 'java.import.gradle.java.home', jdk.clone())
	assert j_path(&cfg.settings, 'java.import.gradle.wrapper') == none
	s.set_text('languages.java.gradle.jvm', '/gradle-jdk')
	configure_gradle_runtime(mut cfg, root.clone(), root.clone(), &s)
	expect_text(&cfg.settings, 'java.import.gradle.java.home', '/gradle-jdk')
}

fn test_explicit_gradle_links_scope_jdt_import_and_unlink_all_disables_gradle() {
	mut cfg := server('jdtls')
	cfg.args = ['-data', '/cache/jdtls']
	files := ['file:///p/a/settings.gradle', 'file:///p/maven/pom.xml']
	configure_gradle_import(mut cfg, ['a'], files.clone())
	expect_strings(&cfg.initialization_options, 'projectConfigurations', files)
	expect_bool(&cfg.initialization_options, 'settings.java.import.gradle.enabled', true)
	linked_cache := cfg.args[1].clone()
	assert linked_cache.starts_with('/cache/jdtls-gradle-')
	cfg.args[1] = '/cache/jdtls'
	configure_gradle_import(mut cfg, []string{}, files[1..].clone())
	expect_strings(&cfg.initialization_options, 'projectConfigurations', files[1..])
	expect_bool(&cfg.initialization_options, 'settings.java.import.gradle.enabled', false)
	assert cfg.args[1] != linked_cache
}

fn test_import_excludes_unlinked_modules_and_changes_persistent_workspace() {
	mut cfg := server('jdtls')
	cfg.args = ['-data', '/cache/jdtls']
	set_init(mut cfg, 'settings.java.import.exclusions', json_strings(['**/custom']))
	configure_maven_import(mut cfg, '/p', ['a/child/pom.xml', 'a/pom.xml'], []string{}, none)
	value := j_path(&cfg.initialization_options, 'settings.java.import.exclusions')?
	paths := j_strings(&value)
	assert '**/custom' in paths && '/p/a' in paths && '/p/a/child' in paths
	assert cfg.args[1].starts_with('/cache/jdtls-maven-')
	assert j_get(&cfg.initialization_options, 'projectConfigurations') == none
}

fn test_import_excludes_the_projects_excluded_folders_and_changes_persistent_workspace() {
	mut cfg := server('jdtls')
	cfg.args = ['-data', '/cache/jdtls']
	configure_maven_import(mut cfg, '/p', []string{}, ['.worktrees', 'out/[old]'], none)
	value := j_path(&cfg.initialization_options, 'settings.java.import.exclusions')?
	paths := j_strings(&value)
	for expected in ['/p/.worktrees', '/p/.worktrees/**', '/p/out/\\[old\\]/**', '**/node_modules/**'] {
		assert expected in paths
	}
	first := cfg.args[1].clone()
	cfg.args[1] = '/cache/jdtls'
	configure_maven_import(mut cfg, '/p', []string{}, ['.other'], none)
	assert cfg.args[1] != first
	cfg.args[1] = '/cache/jdtls'
	configure_maven_import(mut cfg, '/p', []string{}, []string{}, none)
	assert cfg.args[1] == '/cache/jdtls'
}

fn test_import_lists_the_build_files_when_given() {
	mut cfg := server('jdtls')
	files := ['file:///p/r/x/pom.xml', 'file:///p/build.gradle']
	configure_maven_import(mut cfg, '/p', ['r/y/pom.xml'], []string{}, files.clone())
	expect_strings(&cfg.initialization_options, 'projectConfigurations', files)
	mut automatic := server('jdtls')
	configure_maven_import(mut automatic, '/p', []string{}, []string{}, files.clone())
	assert j_get(&automatic.initialization_options, 'projectConfigurations') == none
}

fn test_compose_file_overrides_populate_yaml_schemas_and_typed_exclusions() {
	mut s := Settings{}
	s.set('files.composeFileOverrides', json2.Any({
		'custom-stack.yml':                    json2.Any('kept')
		'/work/docker/playground-compose.yml': json2.Any('excluded')
	}))
	mut cfg := server('yaml-language-server')
	set_settings(mut cfg, 'yaml.schemas', json2.Any({
		compose_schema_url: json_strings(['compose.yml', '*-compose.yml'])
	}))
	configure_server(mut cfg, '/work', '/work', &s)
	schemas := j_path(&cfg.settings, 'yaml.schemas')?
	value := j_get(&schemas, compose_schema_url)?
	paths := j_strings(&value)
	assert 'compose.yml' in paths
	assert '/work/custom-stack.yml' in paths
	assert '!/work/docker/playground-compose.yml' in paths
	assert j_path(&cfg.settings, 'yaml.disableSchemaDetection') == none
}

fn fixture_gem_bins(_ string, root string) []string {
	mut dirs := []string{}
	for path in [join(root, 'gems/bin'), '/nonexistent/user/bin'] {
		if os.is_dir(path) { dirs << path.clone() }
	}
	return dirs
}

fn test_ruby_lsp_is_found_in_the_rubys_gem_bindir_when_that_is_off_path() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	bindir := join(root.clone(), 'gems/bin')
	os.mkdir_all(bindir)!
	mut s := Settings{ services: Services{ ruby_gem_bins: fixture_gem_bins } }
	s.set_text('languages.ruby.interpreter', join(root.clone(), 'ruby'))
	mut cfg := server('ruby-lsp')
	configure_server(mut cfg, root.clone(), root.clone(), &s)
	paths := cfg.env['PATH'].split(path_separator())
	assert bindir in paths
	assert !paths.any(it.starts_with('/nonexistent'))
}

fn test_maps_every_java_language_level_to_jdt_compliance() {
	for pair in [['6', '1.6'], ['1.7', '1.7'], ['8', '1.8'], [' 1.8 ', '1.8'], ['14', '14'],
		['25', '25']] {
		assert (java_compliance(pair[0])?).value == pair[1]
	}
	for invalid in ['1.14', '4', '', 'latest'] {
		assert java_compliance(invalid) == none
	}
}

fn prefix(dir string) string {
	os.mkdir_all(join(dir.clone(), 'conda-meta')) or { panic(err) }
	mut python := join(dir.clone(), 'bin/python')
	$if windows {
		python = join(dir.clone(), 'python.exe')
	}
	touch(python.clone())
	return python
}

fn test_conda_envs_activate_through_the_installations_shell_hooks() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	base := join(root.clone(), 'miniconda3')
	base_python := prefix(base.clone())
	os.mkdir_all(join(base.clone(), 'condabin'))!
	conda := join(base.clone(), bin_dir() + '/' + exe('conda'))
	touch(conda.clone())
	bat := join(base.clone(), 'condabin/conda.bat')
	touch(bat.clone())
	hook := join(base.clone(), 'shell/condabin/conda-hook.ps1')
	touch(hook.clone())
	env := join(base.clone(), 'envs/agent-gateway')
	python := prefix(env.clone())
	assert conda_activation(python.clone(), 'zsh', none, none)? == 'eval "\$(' + sh_quote(conda.clone()) + ' shell.zsh hook)" && conda activate ' + sh_quote(env.clone())
	assert conda_activation(python.clone(), 'cmd', none, none)? == 'call "${bat}" activate "${env}"'
	assert conda_activation(python.clone(), 'powershell', none, none)? == "& '${hook}'; conda activate '${env}'"
	assert conda_activation(python.clone(), 'fish', none, none)? == sh_quote(conda.clone()) + ' shell.fish hook | source; and conda activate ' + sh_quote(env.clone())
	assert conda_activation(python.clone(), 'nu', none, none) == none
	assert (conda_activation(base_python.clone(), 'bash', none, none)?).ends_with(sh_quote(base.clone()))
	elsewhere := join(root.clone(), 'project/.conda')
	other := prefix(elsewhere.clone())
	assert conda_activation(other.clone(), 'bash', none, none) == none
	assert (conda_activation(other.clone(), 'bash', conda.clone(), none)?).ends_with('conda activate ' + sh_quote(elsewhere.clone()))
	assert conda_activation(other.clone(), 'cmd', none, bat.clone()) != none
	assert conda_activation(join(root.clone(), 'plain/bin/python'), 'bash', conda.clone(), none) == none
}

fn binary(dir string) string {
	path := join(dir, command_script('biome'))
	touch(path.clone())
	$if !windows {
		os.chmod(path, 0o755) or { panic(err) }
	}
	return path
}

fn test_biome_runs_the_projects_own_biome_unless_an_executable_is_set() {
	root := fixture_directory()
	defer { os.rmdir_all(root) or {} }
	project := join(root.clone(), 'project')
	web := join(project.clone(), 'apps/web')
	workspace := binary(join(project.clone(), 'node_modules/.bin'))
	mut cfg := server('biome')
	configure_server(mut cfg, project.clone(), web.clone(), &Settings{})
	assert cfg.command == workspace
	member := binary(join(web.clone(), 'node_modules/.bin'))
	mut local := server('biome')
	configure_server(mut local, project.clone(), web.clone(), &Settings{})
	assert local.command == member
	_ := binary(join(root.clone(), 'node_modules/.bin'))
	mut outside := server('biome')
	configure_server(mut outside, project.clone(), join(root.clone(), 'other'), &Settings{})
	assert outside.command == 'biome'
	custom := binary(join(root.clone(), 'custom'))
	mut s := Settings{}
	s.set_text('tools.biome.path', custom.clone())
	mut explicit := server('biome')
	configure_server(mut explicit, project.clone(), web.clone(), &s)
	assert explicit.command == custom
}
