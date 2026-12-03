module jdtls

import os
import time
import x.json2

fn decode(raw string) json2.Any { return json2.decode[json2.Any](raw) or { panic(err) } }

fn at(path string, severity int, message string) Diagnostic {
	return Diagnostic{ path: path, severity: severity, message: message }
}

fn error_at(path string) Diagnostic { return at(path, 1, 'boom') }

fn fixture_dir() string {
	root := os.join_path(os.temp_dir(), 'openidea-jdtls-${time.sys_mono_now()}')
	os.mkdir_all(root.clone()) or { panic(err) }
	return root.clone()
}

fn java_config() LanguageServerConfig {
	return LanguageServerConfig{ initialization_options: decode('{"bundles":[],"extendedClientCapabilities":{"classFileContentsSupport":true,"resolveAdditionalTextEditsSupport":true,"moveRefactoringSupport":true},"settings":{"java":{"autobuild":{"enabled":true},"contentProvider":{"preferred":"fernflowerContentProvider"},"maven":{"downloadSources":false,"updateSnapshots":false},"eclipse":{"downloadSources":true},"references":{"includeDecompiledSources":true},"referencesCodeLens":{"enabled":false},"signatureHelp":{"enabled":true},"symbols":{"includeGeneratedCode":true},"configuration":{"updateBuildConfiguration":"automatic"},"project":{"referencedLibraries":["lib/**/*.jar"]},"format":{"insertSpaces":true,"tabSize":4},"completion":{"guessMethodArguments":"off","filteredTypes":["java.awt.List","com.sun.*","sun.*","jdk.*","org.graalvm.*","io.micrometer.shaded.*"]},"import":{"generatesMetadataFilesAtProjectRoot":false,"exclusions":["**/node_modules/**","**/.metadata/**","**/archetype-resources/**","**/META-INF/maven/**"],"maven":{"enabled":true},"gradle":{"enabled":true,"wrapper":{"enabled":true}}}}}}') }
}

fn test_a_module_without_java_configuration_reports_its_build_file_errors() {
	diagnostics := [
		at('/w/pom.xml', 1, 'Non-resolvable import POM'),
		at('/w/app-server/pom.xml', 1, 'Could not calculate build plan: Plugin x:y:9.9.9 could not be resolved:\nFailure to find…'),
		at('/w/app-server/pom.xml', 2, 'Overriding managed version'),
		at('/w/app-server/src/main/java/Main.java', 1, 'Main cannot be resolved'),
		at('/w/app-system/pom.xml', 1, "Another module's error"),
		at('/w/app-server/build.gradle', 1, 'Could not run phased build action'),
	]
	root := '/w'
	module_path := '/w/app-server'
	assert build_file_errors(&diagnostics, &root, &module_path) == [
		'app-server/pom.xml: Could not calculate build plan: Plugin x:y:9.9.9 could not be resolved',
		'app-server/build.gradle: Could not run phased build action',
		'pom.xml: Non-resolvable import POM',
	]
	other := '/w/app-module'
	assert build_file_errors(&diagnostics, &root, &other).len == 1
}

fn test_an_unresolvable_build_plugin_is_explained() {
	diagnostic := at('/w/app/pom.xml', 1, 'CoreException: Could not calculate build plan: Plugin org.apache.maven.plugins:maven-compiler-plugin:3.13.0 or one of its dependencies could not be resolved: Failure to find org.apache.maven.plugins:maven-compiler-plugin:jar:3.13.0 in https://nexus.corp/repository/public')
	info := at('/w/app/pom.xml', 3, 'Plugin execution not covered by lifecycle configuration')
	root := '/w'
	pom := '/w/app/pom.xml'
	diagnostics := [info.clone(), diagnostic.clone()]
	failure := build_plan_failure(&pom, &root, &diagnostics) or { panic('missing failure') }
	assert failure.key == 'Plugin org.apache.maven.plugins:maven-compiler-plugin:3.13.0 or one of its dependencies could not be resolved'
	assert failure.body.starts_with('app/pom.xml: ${failure.key}. Java navigation')
	assert !failure.body.contains('nexus.corp')
	only_info := [info.clone()]
	assert build_plan_failure(&pom, &root, &only_info) == none
	java := '/w/app/src/Main.java'
	assert build_plan_failure(&java, &root, &diagnostics) == none
}

fn test_a_build_plan_failure_only_logged_is_explained() {
	log := 'Nov 11, 2026, 9:29:04 PM Failed to configure some Maven project(s)\norg.eclipse.core.runtime.CoreException: Could not calculate build plan: Plugin org.apache.maven.plugins:maven-resources-plugin:3.4.0 or one of its dependencies could not be resolved:\n\tThe following artifacts could not be resolved: org.apache.maven.plugins:maven-resources-plugin:pom:3.4.0 (absent): Could not transfer artifact from/to central (https://nexus.corp/repository/public)\n\tat org.eclipse.m2e.core.internal.project.registry.MavenProjectFacade.lambda\$5(MavenProjectFacade.java:550)\nCaused by: org.apache.maven.plugin.PluginResolutionException: Could not calculate build plan: elsewhere'
	failure := logged_build_plan_failure(&log) or { panic('missing failure') }
	assert failure.key == 'Plugin org.apache.maven.plugins:maven-resources-plugin:3.4.0 or one of its dependencies could not be resolved'
	assert failure.body.starts_with("${failure.key}. Maven can't build this project")
	assert !failure.body.contains('nexus.corp')
	unrelated := 'Errors occurred during the build.\n\tat x\n\tat y\nCaused by: Could not calculate build plan: z'
	assert logged_build_plan_failure(&unrelated) == none
}

fn test_a_failed_gradle_sync_is_explained_with_its_root_cause() {
	log := "Nov 25, 2026, 2:00:14 PM Synchronize project repro failed due to an error connecting to the Gradle build.\norg.gradle.tooling.BuildActionFailureException: The supplied phased action failed with an exception.\n\tat x\nCaused by: org.gradle.api.plugins.InvalidPluginException: An exception occurred applying plugin request [id: 'war']\n\tat x\nCaused by: java.lang.IllegalArgumentException: Unable to determine constructor argument #2: missing parameter of type IdeArtifactRegistry, or no service of type IdeArtifactRegistry.\n\tat y\n\t... 12 more"
	failure := gradle_sync_failure(&log) or { panic('missing failure') }
	assert failure.key == 'repro'
	assert failure.body == 'Gradle could not sync repro. Java code insight may not work until the build syncs. Fix the build, then reload the Gradle project. Cause: Unable to determine constructor argument #2: missing parameter of type IdeArtifactRegistry, or no service of type IdeArtifactRegistry.'
	fallback := 'Synchronize project app failed due to an error in the referenced Gradle build.\norg.gradle.tooling.BuildException: Could not run build action.\n\tat y'
	assert (gradle_sync_failure(&fallback) or { panic('missing failure') }).body.ends_with(' Cause: Could not run build action.')
	plain := 'Synchronize project app failed due to an error connecting to the Gradle build.\nx\nCaused by: Build failed: see above'
	assert (gradle_sync_failure(&plain) or { panic('missing failure') }).body.ends_with(' Cause: Build failed: see above')
	for other in ['Synchronizing projects\nCaused by: x.Y: z',
		'Failed to configure some Maven project(s)'] {
		assert gradle_sync_failure(&other) == none
	}
}

fn test_source_settings_preserve_java_defaults_and_library_resolution() {
	mut config := java_config()
	configure_source_paths(mut config, ['src/main/java', 'tests'])
	settings := all_settings(&config)
	assert (json_at(&settings, '/java/project/sourcePaths') or { panic('missing paths') }) == decode('["src/main/java","tests"]')
	assert (json_at(&settings, '/java/project/referencedLibraries') or { panic('missing libraries') }) == decode('["lib/**/*.jar"]')
	assert (json_at(&settings, '/java/autobuild/enabled') or { panic('missing autobuild') }) == json2.Any(true)
	assert (json_at(&settings, '/java/contentProvider/preferred') or { panic('missing content provider') }) == json2.Any('fernflowerContentProvider')
	assert get_json(&settings, 'bundles') == none
	assert get_json(&settings, 'settings') == none
}

fn test_unmarked_and_managed_source_models_are_not_overridden() {
	mut config := java_config()
	initial := config.clone()
	configure_source_paths(mut config, none)
	assert config == initial
	settings := all_settings(&config)
	assert json_at(&settings, '/java/project/sourcePaths') == none
	configure_source_paths(mut config, ['custom'])
	assert source_paths_removed(&config, &initial)
	assert !source_paths_removed(&initial, &config)
	mut other := initial.clone()
	other.name = 'other'
	before := other.clone()
	configure_source_paths(mut other, ['custom'])
	assert other == before
}

fn test_explicit_java_protocol_settings_override_defaults_in_either_shape() {
	for wrapped in [false, true] {
		mut config := java_config()
		explicit := decode('{"java":{"project":{"referencedLibraries":["vendor/*.jar"]}}}')
		config.settings = if wrapped {
			object({
				'settings': clone_json(&explicit)
			})
		} else {
			clone_json(&explicit)
		}
		configure_source_paths(mut config, ['custom'])
		settings := all_settings(&config)
		assert (json_at(&settings, '/java/project/referencedLibraries') or { panic('missing libraries') }) == decode('["vendor/*.jar"]')
		assert (json_at(&settings, '/java/project/sourcePaths') or { panic('missing paths') }) == decode('["custom"]')
	}
}

fn test_run_without_an_editor_discovers_a_trigger_inside_its_source_roots() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	os.mkdir_all(os.join_path(root.clone(), 'src/demo/engine')) or { panic(err) }
	file := os.join_path(root.clone(), 'src/demo/engine/Main.java')
	os.write_file(file.clone(), 'package demo.engine; public class Main {}') or { panic(err) }
	paths := [json2.Any('generated'), json2.Any('src')]
	assert source_trigger(&root, &paths) == ?string(file.clone())
	empty := [json2.Any('tests')]
	assert source_trigger(&root, &empty) == none
}

fn cancel_later(token CancellationToken) {
	mut owner := token
	defer { owner.drop() }
	time.sleep(20 * time.millisecond)
	owner.cancel()
}

fn test_cancellation_ends_a_pending_wait() {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	pending := chan bool{cap: 1}
	spawn cancel_later(cancel.clone())
	started := time.sys_mono_now()
	cancellable_wait(&cancel, pending) or {
		assert is_cancelled_error(err)
		assert time.sys_mono_now() - started < i64(time.second)
		return
	}
	assert false, 'pending wait must be cancelled'
}

fn test_launch_errors_are_sorted_and_capped() {
	diagnostics := [
		Diagnostic{ path: '/p/B.java', severity: 1, line: 1, column: 4, message: 'b' },
		Diagnostic{ path: '/p/A.java', severity: 1, line: 9, column: 4, message: 'a2\nmore' },
		Diagnostic{ path: '/p/A.java', severity: 2, line: 2, column: 4, message: 'warning' },
		Diagnostic{ path: '/p/A.java', severity: 1, line: 3, column: 4, message: 'a1' },
	]
	errors, count := compile_errors(diagnostics, 2)
	assert count == 3
	assert errors.len == 2
	assert errors[0].line == 4 && errors[0].column == 5 && errors[0].message == 'a1'
	assert errors[1].line == 10 && errors[1].column == 5 && errors[1].message == 'a2'
}

fn test_compiler_defaults_require_redirected_metadata_and_respect_server_settings() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	file := os.join_path(root.clone(), 'compiler defaults 测试.prefs')
	os.write_file(file.clone(), '${access_options[0]}=warning\n${access_options[1]}=ignore\nother=error\n') or { panic(err) }
	mut config := LanguageServerConfig{
		initialization_options: object({
			'settings': object({
				'java': object({
					'settings': object({
						'url': json2.Any(path_to_uri(&file))
					})
				})
			})
		})
	}
	assert compiler_defaults(&config) == object({})
	expected := object({
		access_options[0]: json2.Any('warning')
		access_options[1]: json2.Any('ignore')
	})
	for prefix in ['', '--jvm-arg='] {
		config.args = ['${prefix}-Djava.import.generatesMetadataFilesAtProjectRoot=false']
		assert compiler_defaults(&config) == expected
	}
	config.initialization_options = object({
		'settings': object({
			'java': object({
				'settings': object({
					'url': json2.Any(file.clone())
				})
			})
		})
	})
	assert compiler_defaults(&config) == expected
	config.args << '--jvm-arg=-Djava.import.generatesMetadataFilesAtProjectRoot=true'
	assert compiler_defaults(&config) == object({})
	config.args.delete_last()
	config.settings = decode('{"java":{"settings":{"url":"https://example.invalid/custom.prefs"}}}')
	assert compiler_defaults(&config) == object({})
}

fn test_project_settings_are_never_updated_on_disk() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	assert !cache_owned_maven_settings(&root)
	os.write_file(os.join_path(root.clone(), 'pom.xml'), '<project/>') or { panic(err) }
	assert cache_owned_maven_settings(&root)
	uri := path_to_uri(&root)
	java_uri := uri.replace_once('file://', 'file:')
	for location in [uri.clone(), java_uri.clone()] {
		path := project_path(&location) or { panic('missing path') }
		assert path == root
		assert cache_owned_maven_settings(&path)
	}
	os.mkdir(os.join_path(root.clone(), '.settings')) or { panic(err) }
	assert !cache_owned_maven_settings(&root)
	prefs := os.join_path(root.clone(), '.settings/org.eclipse.jdt.core.prefs')
	os.write_file(prefs.clone(), '${access_options[0]}=error\n') or { panic(err) }
	assert !cache_owned_maven_settings(&root)
	assert os.read_file(prefs.clone()) or { panic(err) } == '${access_options[0]}=error\n'
}

fn test_a_failed_gradle_sync_keeps_its_cause_on_one_line() {
	marker := "The supplied phased action failed with an exception.\nA problem occurred configuring root project 'app'.\nA problem occurred evaluating root project 'app'.\nmissing generated schema"
	assert launch_message(&marker) == 'The supplied phased action failed with an exception. Cause: missing generated schema'
	first := 'The supplied phased action failed with an exception.'
	assert launch_message(&first) == first
	other := 'x cannot be resolved\nmore detail'
	assert launch_message(&other) == 'x cannot be resolved'
}

fn test_access_warnings_do_not_hide_real_compile_errors() {
	path := 'src/Main.java'
	restriction := "Access restriction: The type 'BASE64Decoder' is not accessible (restriction on required library rt.jar)"
	mut warnings := [at(path.clone(), 2, restriction.clone()),
		at(path.clone(), 2, "The type 'BASE64Encoder' is discouraged")]
	_, warning_count := compile_errors(warnings.clone(), 10)
	assert warning_count == 0
	warnings << at(path.clone(), 1, 'Missing cannot be resolved to a type')
	errors, count := compile_errors(warnings, 10)
	assert count == 1
	assert errors[0].message == 'Missing cannot be resolved to a type'
	_, explicit_count := compile_errors([at(path.clone(), 1, restriction.clone())], 10)
	assert explicit_count == 1
}

fn test_launch_errors_include_dependencies_but_only_the_launched_modules_tests() {
	module_path := '/p/web'
	for output in ['target/classes', 'build/classes/java/main', 'build/classes/kotlin/main'] {
		cp := JavaClasspath{
			class_paths:  ['/p/web/target/classes', '/p/service/${output}', '/m2/lib.jar']
			module_paths: ['/p/api/target/classes']
		}
		paths := ['/p/web/src/main/java/Main.java', '/p/web/src/test/java/MainTest.java',
			'/p/service/src/main/java/Service.java', '/p/service/src/test/java/ServiceTest.java',
			'/p/other/src/main/java/Other.java', '/p/web-other/src/main/java/Other.java',
			'/p/api/src/main/java/Api.java', '/p/web/src/testing/Real.java']
		for test in [false, true] {
			scope := new_launch_scope(&module_path, test, cp.clone())
			mut diagnostics := []Diagnostic{}
			for path in paths { diagnostics << error_at(path.clone()) }
			_, count := launch_compile_errors(&scope, diagnostics)
			assert count == if test { u32(5) } else { u32(4) }
			service := '/p/service/src/main/java/Service.java'
			service_test := '/p/service/src/test/java/ServiceTest.java'
			assert scope.includes(&service)
			assert !scope.includes(&service_test)
		}
	}
}

fn test_unresolved_classpaths_retain_all_errors() {
	module_path := '/p/web'
	classpath_cases := [JavaClasspath{}, JavaClasspath{ class_paths: ['/unknown/output'] },
		JavaClasspath{ class_paths: ['/m2/lib.jar'] },
		JavaClasspath{ class_paths: ['/p/web/target/classes', '/unknown/output'] }]
	for cp in classpath_cases {
		scope := new_launch_scope(&module_path, false, cp.clone())
		diagnostics := [error_at('/p/service/src/main/java/Service.java'),
			error_at('/p/other/src/test/java/Test.java')]
		_, count := launch_compile_errors(&scope, diagnostics)
		assert count == 2
		assert !scope.scoped
	}
	assert !new_launch_scope(&module_path, false, none).scoped
}

fn test_launch_scope_normalizes_windows_drive_letters_and_separators() {
	cp := JavaClasspath{ class_paths: [r'C:\p\web\target\classes'] }
	module_path := r'c:\p\web'
	scope := new_launch_scope(&module_path, false, cp)
	main_path := 'C:/p/web/src/main/java/Main.java'
	test_path := r'C:\p\web\src\test\java\MainTest.java'
	other_path := 'C:/p/web-other/src/main/java/Main.java'
	assert scope.includes(&main_path)
	assert !scope.includes(&test_path)
	assert !scope.includes(&other_path)
}

fn test_launch_scope_resolves_symlinks_and_project_reference_entries() {
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	module_path := os.join_path(root.clone(), 'web')
	dependency := os.join_path(root.clone(), 'service')
	os.mkdir_all(os.join_path(module_path.clone(), 'src/main/java')) or { panic(err) }
	os.mkdir_all(dependency.clone()) or { panic(err) }
	os.write_file(os.join_path(dependency.clone(), '.project'), '') or { panic(err) }
	alias_path := os.join_path(root.clone(), 'alias')
	os.symlink(module_path.clone(), alias_path.clone()) or { panic(err) }
	cp := JavaClasspath{
		class_paths: [
			os.join_path(alias_path.clone(), 'target/classes'),
			path_to_uri(&dependency),
		]
	}
	scope := new_launch_scope(&alias_path, false, cp)
	deleted := os.join_path(os.real_path(module_path.clone()), 'src/main/java/Deleted.java')
	service := os.join_path(dependency.clone(), 'src/main/java/Service.java')
	service_test := os.join_path(dependency.clone(), 'src/test/java/ServiceTest.java')
	assert scope.includes(&deleted)
	assert scope.includes(&service)
	assert !scope.includes(&service_test)
}

fn test_classpaths() {
	value := decode('{"projectRoot":"file:///p/demo","classpaths":["/p/demo/target/classes","/m2/spring-core.jar"],"modulepaths":[]}')
	cp := parse_classpaths(&value)
	assert cp.project_root == ?string('/p/demo')
	assert cp.class_paths == ['/p/demo/target/classes', '/m2/spring-core.jar']
	assert cp.module_paths.len == 0
	null_value := json2.Any(json2.Null{})
	assert parse_classpaths(&null_value) == JavaClasspath{}
	java_style := decode('{"projectRoot":"file:/p/my%20demo"}')
	assert parse_classpaths(&java_style).project_root == ?string('/p/my demo')
}

fn test_missing_outputs_are_project_folders_that_no_longer_exist() {
	directory := fixture_dir()
	defer { os.rmdir_all(directory.clone()) or {} }
	root := os.join_path(directory.clone(), 'demo')
	kept := os.join_path(root.clone(), 'app/target/classes')
	os.mkdir_all(kept.clone()) or { panic(err) }
	deleted := os.join_path(root.clone(), 'core/target/classes')
	api := os.join_path(root.clone(), 'api/target/classes')
	cp := JavaClasspath{
		class_paths:  [kept.clone(), deleted.clone(), os.join_path(root.clone(), 'lib/absent.jar'),
			os.join_path(directory.clone(), 'elsewhere')]
		module_paths: [api.clone()]
	}
	assert missing_outputs(&cp, &root) == [deleted.clone(), api.clone()]
}

fn test_ports_settings_and_status() {
	for pair in [decode('53122'), decode('"4711"')] {
		assert parse_port(&pair) != none
	}
	for invalid in [decode('70000'), decode('null'), decode('-1'), decode('1.5'), decode('"-1"'),
		decode('"65536"')] {
		assert parse_port(&invalid) == none
	}
	settings := decode('{"org.eclipse.jdt.ls.core.vm.location":"/jdk21"}')
	empty := object({})
	assert parse_vm_location(&settings) == ?string('/jdk21')
	assert parse_vm_location(&empty) == none
	assert java_build_status_from_code(1) == .succeeded
	assert java_build_status_from_code(2) == .with_errors
	assert java_build_status_from_code(0) == .failed
	assert java_build_status_from_code(3) == .cancelled
}

fn test_error_classification() {
	assert not_imported(failure(.invalid_input, 'Given URI does not belong to any Java project.'))
	assert missing_bundle(failure(.invalid_input, 'No delegateCommandHandler for vscode.java.startDebugSession'))
	assert !missing_bundle(failure(.invalid_input, 'Given URI does not belong to any Java project.'))
}

fn test_configure_project_structure_sets_output_referenced_libraries_and_web_facets() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	os.mkdir_all(os.join_path(root.clone(), 'lib')) or { panic(err) }
	os.write_file(os.join_path(root.clone(), 'lib/helper.jar'), '') or { panic(err) }
	os.write_file(os.join_path(root.clone(), 'lib/helper-sources.jar'), '') or { panic(err) }
	structure := ProjectStructureSettings{
		compiler_output: 'out/production'
		libraries:       [ProjectLibrary{ classes: ['lib/helper.jar'], sources: ['lib/helper-sources.jar'] }]
		facets:          [FacetConfig{ kind: 'web', module: '.', web_root: 'src/main/webapp' }]
		modules:         {
			'submod': ModuleStructureSettings{ compiler_output: 'submod/classes' }
		}
	}
	mut config := LanguageServerConfig{}
	configure_project_structure(mut config, &root, &root, &structure)
	assert (json_at(&config.settings, '/java/project/outputPath') or { panic('missing output') }) == json2.Any('out/production')
	include := json_at(&config.settings, '/java/project/referencedLibraries/include') or { panic('missing include') }
	entries := json_strings(&include)
	assert entries.any(it.ends_with('lib/helper.jar'))
	assert entries.any(it.ends_with('src/main/webapp/WEB-INF/lib/**/*.jar'))
	sources := json_at(&config.settings, '/java/project/referencedLibraries/sources') or { panic('missing attachments') }
	assert as_object(&sources).len == 1
	sub_root := os.join_path(root.clone(), 'submod')
	mut sub_config := LanguageServerConfig{}
	configure_project_structure(mut sub_config, &root, &sub_root, &structure)
	assert (json_at(&sub_config.settings, '/java/project/outputPath') or { panic('missing sub output') }) == json2.Any('classes')
	sub_include := json_at(&sub_config.settings, '/java/project/referencedLibraries/include') or { panic('missing sub include') }
	sub_entries := json_strings(&sub_include)
	assert sub_entries.any(it.ends_with('lib/helper.jar'))
	assert !sub_entries.any(it.contains('WEB-INF'))
}

fn test_project_libraries_preserve_existing_globs_exclusions_and_source_attachments() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	mut config := LanguageServerConfig{ settings: decode('{"java":{"project":{"referencedLibraries":{"include":["vendor/**/*.jar"],"exclude":["vendor/old.jar"],"sources":{"vendor/base.jar":"vendor/base-sources.jar"}}}}}') }
	structure := ProjectStructureSettings{ libraries: [ProjectLibrary{ classes: ['lib/new.jar'], sources: ['lib/new-sources.jar'] }] }
	configure_project_structure(mut config, &root, &root, &structure)
	libraries := json_at(&config.settings, '/java/project/referencedLibraries') or { panic('missing libraries') }
	include := get_json(&libraries, 'include') or { panic('missing include') }
	assert json_strings(&include)[0] == 'vendor/**/*.jar'
	assert (get_json(&libraries, 'exclude') or { panic('missing exclude') }) == decode('["vendor/old.jar"]')
	sources := get_json(&libraries, 'sources') or { panic('missing sources') }
	assert (get_json(&sources, 'vendor/base.jar') or { panic('missing original source') }) == json2.Any('vendor/base-sources.jar')
	assert as_object(&sources).len == 2
}

fn test_absolute_output_inside_the_module_becomes_relative() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	mut config := LanguageServerConfig{}
	inside := ProjectStructureSettings{ compiler_output: os.join_path(root.clone(), 'out') }
	configure_project_structure(mut config, &root, &root, &inside)
	assert (json_at(&config.settings, '/java/project/outputPath') or { panic('missing output') }) == json2.Any('out')
	outside := ProjectStructureSettings{ compiler_output: os.join_path(os.dir(root.clone()), 'elsewhere') }
	configure_project_structure(mut config, &root, &root, &outside)
	assert (config.launch_error or { '' }).contains('inside its module')
}

fn test_gradle_cause_truncates_at_unicode_character_boundaries() {
	log := 'Synchronize project app failed due to an error.\nCaused by: a.b.Error: ' + '界'.repeat(510)
	failure := gradle_sync_failure(&log) or { panic('missing failure') }
	assert failure.body.ends_with('界'.repeat(500) + '…')
}

fn test_source_trigger_does_not_follow_symlinks_or_exceed_depth_limit() {
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	os.mkdir_all(os.join_path(root.clone(), 'actual')) or { panic(err) }
	os.write_file(os.join_path(root.clone(), 'actual/Main.java'), '') or { panic(err) }
	os.symlink(os.join_path(root.clone(), 'actual'), os.join_path(root.clone(), 'alias')) or { panic(err) }
	alias := [json2.Any('alias')]
	assert source_trigger(&root, &alias) == none
	deep := os.join_path(root.clone(), 'deep', 'd/'.repeat(33))
	os.mkdir_all(deep.clone()) or { panic(err) }
	os.write_file(os.join_path(deep.clone(), 'Deep.java'), '') or { panic(err) }
	paths := [json2.Any('deep')]
	assert source_trigger(&root, &paths) == none
}

fn test_empty_failure_causes_and_dangling_metadata_follow_source_behavior() {
	empty := 'Could not calculate build plan:'
	assert unresolved_build_plugin(&empty) == ?string('')
	log := 'Synchronize project app failed due to an error.\norg.gradle.Error: fallback\nCaused by: '
	failure := gradle_sync_failure(&log) or { panic('missing failure') }
	assert !failure.body.contains('Cause:')
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	os.write_file(os.join_path(root.clone(), 'pom.xml'), '<project/>') or { panic(err) }
	os.symlink(os.join_path(root.clone(), 'absent-settings'), os.join_path(root.clone(), '.settings')) or { panic(err) }
	assert cache_owned_maven_settings(&root)
}
