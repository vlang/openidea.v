module gradlemodel

import os
import rand
import x.json2

fn workspace() !string {
	dir := os.join_path(os.temp_dir(), 'openidea-gradle-' + rand.uuid_v4())
	os.mkdir_all(dir.clone())!
	return os.real_path(dir)
}

fn write(root &string, name string, contents string) ! {
	path := os.join_path(*root, name)
	os.mkdir_all(os.dir(path.clone()))!
	os.write_file(path, contents)!
}

fn build_identities(models &[]GradleModel) []string {
	mut dirs := []string{}
	for model in models {
		dirs << model.dir.clone()
	}
	return dirs
}

fn test_discovered_builds_are_reused_until_forgotten() ! {
	root := workspace()!
	defer {
		forget_build_dirs(&root)
		os.rmdir_all(root) or {}
	}
	write(&root, 'a/settings.gradle', '')!
	a := os.join_path(root, 'a')
	assert cached_build_dirs(&root) == [a.clone()]
	write(&root, 'b/build.gradle', '')!
	b := os.join_path(root, 'b')
	assert cached_build_dirs(&root) == [a.clone()]
	forget_build_dirs(&b)
	assert cached_build_dirs(&root) == [a.clone(), b.clone()]
	write(&root, 'c/build.gradle', '')!
	c := os.join_path(root, 'c')
	assert build_dirs(&root) == [a.clone(), b.clone(), c.clone()]
	assert cached_build_dirs(&root) == [a.clone(), b.clone(), c.clone()]
}

fn test_default_linkage_discovers_all_shallow_builds() ! {
	root := workspace()!
	defer {
		forget_build_dirs(&root)
		os.rmdir_all(root) or {}
	}
	for name in ['Cargo.toml', 'package.json', 'fixtures/kotlin-gradle/settings.gradle.kts',
		'fixtures/kotlin-gradle/build.gradle.kts', 'fixtures/kotlin-gradle/tools/settings.gradle',
		'services/backend/api/settings.gradle', 'standalone/build.gradle', 'ignored/src/settings.gradle',
		'ignored/out/build.gradle', 'node_modules/example/settings.gradle',
		'target/example/build.gradle', 'build/example/build.gradle', 'dist/example/build.gradle',
		'vendor/example/settings.gradle', '.hidden/settings.gradle', 'too/deep/to/find/settings.gradle'] {
		write(&root, name.clone(), '')!
	}
	models := load_linked(&root, none)
	assert build_identities(&models) == ['fixtures/kotlin-gradle', 'ignored/src', 'services/backend/api',
		'standalone']
	write(&root, 'build.gradle.kts', '')!
	single := load_linked(&root, none)
	assert build_identities(&single) == ['']
}

$if !windows {
	fn test_default_linkage_does_not_follow_symlinks() ! {
		root := workspace()!
		defer {
			forget_build_dirs(&root)
			os.rmdir_all(root) or {}
		}
		write(&root, 'real/build.gradle', '')!
		os.symlink(os.join_path(root, 'real'), os.join_path(root, 'alias'))!
		models := load_linked(&root, none)
		assert build_identities(&models) == ['real']
	}

	fn test_linked_directories_deduplicate_symlinks_and_keep_external_builds() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'workspace')
		external := os.join_path(dir, 'external')
		os.mkdir_all(root.clone())!
		write(&external, 'build.gradle', '')!
		os.symlink(external.clone(), os.join_path(root, 'alias'))!
		names := ['alias', '../external']
		assert normalize_linked_projects(&root, &names)! == [external.clone()]
	}
}

fn test_a_path_from_the_ui_finds_the_saved_link() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	root := os.join_path(dir, 'workspace')
	external := os.join_path(dir, 'external')
	write(&root, 'a/settings.gradle', '')!
	write(&external, 'settings.gradle', '')!
	found := ['a']
	inside := normalize_linked_projects(&root, &found)!
	for sent in [os.join_path(root, 'a'), 'a', os.join_path(root, 'a', '..', 'a')] {
		assert linked_project_key(&root, &sent) == inside[0]
	}
	outside := ['../external']
	assert linked_project_key(&root, &external) == normalize_linked_projects(&root, &outside)![0]
	gone := 'gone\\build'
	assert linked_project_key(&root, &gone) == 'gone/build'
}

fn test_explicit_linkage_preserves_default_discovery_and_can_unlink_every_build() ! {
	root := workspace()!
	defer {
		forget_build_dirs(&root)
		os.rmdir_all(root) or {}
	}
	for name in ['a', 'b'] {
		write(&root, name + '/settings.gradle', "rootProject.name = '${name}'")!
	}
	all := load_linked(&root, none)
	assert build_identities(&all) == ['a', 'b']
	linked := load_linked(&root, ?[]string(['b', './b', 'a']))
	assert build_identities(&linked) == ['b', 'a']
	assert load_linked(&root, ?[]string([]string{})).len == 0
	for path in ['missing', ''] {
		names := [path.clone()]
		if _ := normalize_linked_projects(&root, &names) {
			assert false, path
		}
	}
	assert load_build(&root, &root) == none
}

fn test_loads_include_flat_siblings() ! {
	dir := workspace()!
	defer {
		forget_build_dirs(&dir)
		os.rmdir_all(dir) or {}
	}
	root := os.join_path(dir, 'root')
	write(&root, 'settings.gradle', "rootProject.name = 'Root'\nincludeFlat 'svc'")!
	write(&dir, 'svc/build.gradle', "plugins { id 'java' }")!
	model := load(&root) or { return error('missing Gradle build') }
	project := &model.projects[1]
	assert project.path == ':svc'
	external := os.join_path(dir, 'svc')
	assert project.dir == external.replace('\\', '/')
	assert (project.build_file or { '' }) == os.join_path(external, 'build.gradle').replace('\\', '/')
}

fn test_loads_projects_and_default_tasks() ! {
	root := workspace()!
	defer {
		forget_build_dirs(&root)
		os.rmdir_all(root) or {}
	}
	write(&root, 'settings.gradle.kts', 'rootProject.name = "demo"\ninclude("app")')!
	write(&root, 'app/build.gradle.kts', 'plugins { application }')!
	name := $if windows { 'gradlew.bat' } $else { 'gradlew' }
	write(&root, name.clone(), '#!/bin/sh')!
	model := load(&root) or { return error('missing Gradle model') }
	assert model.dir == ''
	assert model.projects.len == 2
	assert model.projects[0].path == ':' && model.projects[0].name == 'demo'
	assert model.projects[0].dir == '' && model.projects[0].build_file == none
	assert model.projects[1].path == ':app' && model.projects[1].dir == 'app'
	assert (model.projects[1].build_file or { '' }) == 'app/build.gradle.kts'
	assert model.projects[0].tasks.any(it.name == 'wrapper')
	assert !model.projects[0].tasks.any(it.name == 'build')
	assert model.projects[1].tasks.any(it.name == 'run' && it.group == 'application')
	assert model.command.ends_with(name)
	assert build_files(&root, &model).len == 2
	assert model.java_version == none
	for script, version in {
		'java { toolchain { languageVersion = JavaLanguageVersion.of(21) } }': u32(21)
		'sourceCompatibility = JavaVersion.VERSION_1_8':                       u32(8)
		'kotlin { jvmToolchain(17) }':                                         u32(17)
		"sourceCompatibility = '11'":                                          u32(11)
	} {
		assert (script_java_version(&script) or { u32(0) }) == version
	}
	empty := os.join_path(root, 'empty')
	os.mkdir_all(empty.clone())!
	assert load(&empty) == none
}

fn test_task_list_output() {
	output := "------------------------------------------------------------
Tasks runnable from root project 'gradle-demo'
------------------------------------------------------------

Application tasks
-----------------
app:run - Runs this project as a JVM application

Build Setup tasks
-----------------
init - Initializes a new Gradle build.
wrapper - Generates Gradle wrapper files.

Other tasks
-----------
app:compileJava - Compiles main Java source.
prepareKotlinBuildScriptModel
libs:core:jar

Rules
-----
Pattern: clean<TaskName>: Cleans the output files of a task.
"
	parsed := parse_tasks(&output)
	assert parsed.len == 6
	assert parsed[0].project == ':app' && parsed[0].task.group == 'application'
	assert parsed[0].task.name == 'run'
	assert (parsed[0].task.description or { '' }) == 'Runs this project as a JVM application'
	assert parsed[1].project == ':' && parsed[1].task.group == 'build setup'
	assert parsed[1].task.name == 'init' && parsed[2].task.name == 'wrapper'
	assert parsed[3].project == ':app' && parsed[3].task.name == 'compileJava'
	assert parsed[4].project == ':' && parsed[4].task.name == 'prepareKotlinBuildScriptModel'
	assert parsed[5].project == ':libs:core' && parsed[5].task.name == 'jar'
	assert parsed[5].task.group == 'other' && parsed[5].task.description == none
}

fn test_merges_included_builds_and_build_src_by_identity_path() ! {
	dir := workspace()!
	defer {
		forget_build_dirs(&dir)
		os.rmdir_all(dir) or {}
	}
	root := os.join_path(dir, 'shop')
	write(&root, 'settings.gradle', "rootProject.name = 'shop'\ninclude 'app'")!
	write(&dir, 'lib/settings.gradle', "include 'core'")!
	lib := os.join_path(dir, 'lib')
	reports := [
		ReportedProject{ path: ':lib', dir: lib.clone(), build: ':lib' },
		ReportedProject{
			path:                      ':lib:core'
			dir:                       os.join_path(lib, 'core')
			build:                     ':lib'
			resolvable_configurations: ?[]string([]string{})
			java:                      u32(21)
		},
		ReportedProject{ path: ':buildSrc', dir: os.join_path(root, 'buildSrc'), build: ':buildSrc' },
		ReportedProject{
			path:                      ':'
			dir:                       root.clone()
			resolvable_configurations: ?[]string(['reviewTools', 'runtimeClasspath'])
			java:                      u32(17)
		},
		ReportedProject{ path: ':app', dir: os.join_path(root, 'app') },
	]
	mut output := 'Gradle log\n' + model_line + '{invalid}\n'
	for report in reports {
		output += model_line + json2.encode(report) + '\n'
	}
	parsed := parse_reported_projects(&output)
	assert parsed.len == 5
	mut model := load(&root) or { return error('missing Gradle model') }
	merge_reported_projects(&root, mut model, &parsed)
	assert model.projects.map(it.path.clone()) == [':', ':app', ':buildSrc', ':lib', ':lib:core']
	assert model.projects.map(it.name.clone()) == ['shop', 'app', 'buildSrc', 'lib', 'core']
	assert model.projects[2].tasks.len == 0
	assert (model.projects[4].build or { '' }) == ':lib'
	assert (model.projects[0].resolvable_configurations or { []string{} }) == [
		'reviewTools',
		'runtimeClasspath',
	]
	assert model.projects[1].resolvable_configurations == none
	assert model.projects[4].resolvable_configurations != none
	assert (model.projects[4].resolvable_configurations or { ['invalid'] }).len == 0
	assert model.projects[4].tasks.len > 0
	assert (model.java_version or { u32(0) }) == 21
	assert os.join_path(dir, 'lib/settings.gradle') in build_files(&root, &model)
}

fn coordinates(script &string, properties &map[string]string) []string {
	mut out := []string{}
	for dep in script_dependencies(script, properties) {
		out << '${dep.group}:${dep.artifact}:${dep.version}'
	}
	return out
}

fn test_script_dependencies_read_string_and_map_notations() {
	script := 'plugins { id \'java\' }
dependencies {
    implementation \'com.google.guava:guava:33.0.0-jre\'
    api("org.slf4j:slf4j-api:2.0.9")
    testImplementation "junit:junit:4.13.2@jar"
    // implementation \'commented:out:1.0\'
    compileOnly group: \'org.projectlombok\', name: \'lombok\', version: \'1.18.30\'
    runtimeOnly(group = "com.h2database", name = "h2", version = "2.2.224")
    implementation "org.x:dyn:\${ver}"
    implementation \'org.x:range:1.+\'
    implementation libs.okhttp
    implementation project(\':core\')
    classpath \'not:a:library\'
}'
	props := map[string]string{}
	assert coordinates(&script, &props) == ['com.google.guava:guava:33.0.0-jre',
		'org.slf4j:slf4j-api:2.0.9', 'junit:junit:4.13.2', 'org.projectlombok:lombok:1.18.30',
		'com.h2database:h2:2.2.224']
}

fn test_applied_scripts_read_groovy_and_kotlin_forms() {
	script := 'apply plugin: \'java\'
apply from: \'gradle/dependencies.gradle\'
apply from: file(\'gradle/extra.gradle\')
apply(from = "gradle/kotlin.gradle.kts")
apply(from = file("gradle/kotlin-file.gradle.kts"))
// apply from: \'commented.gradle\'
reapply from: \'not-a-call.gradle\''
	assert applied_scripts(&script) == ['gradle/dependencies.gradle', 'gradle/extra.gradle',
		'gradle/kotlin.gradle.kts', 'gradle/kotlin-file.gradle.kts']
}

fn test_ext_values_fill_in_dependency_versions() {
	script := 'ext {
    gsonVersion = \'2.8.9\'
    junit = "4.13.2"
}
ext.logback = \'1.4.14\'
dependencies {
    implementation "com.google.code.gson:gson:\${gsonVersion}"
    testImplementation "junit:junit:\$junit"
    implementation "ch.qos.logback:logback-classic:\${ext.logback}"
    implementation \'org.plain:literal:1.0\'
    implementation "org.x:unknown:\${missing}"
}'
	props := script_properties(&script)
	assert coordinates(&script, &props) == ['com.google.code.gson:gson:2.8.9', 'junit:junit:4.13.2',
		'ch.qos.logback:logback-classic:1.4.14', 'org.plain:literal:1.0']
}

fn test_parsers_ignore_apply_and_ext_inside_strings() {
	script := 'println "apply from: \'fake.gradle\'"
println "ext.x = \'bogus\'"
ext.real = \'1\''
	assert applied_scripts(&script).len == 0
	assert script_properties(&script) == {
		'real': '1'
	}
}

fn test_dependency_statements_preserve_interpolation_and_escaped_quotes() {
	script := 'dependencies { implementation "g:a:\${v}"; api(group = "g", name = "b", version = "\${v}-RC1") }; dependencies { runtimeOnly \'g:c:2\' }'
	props := {
		'v': '1.2'
	}
	assert coordinates(&script, &props) == ['g:a:1.2', 'g:b:1.2-RC1', 'g:c:2']
	quoted_line := 'println "escaped\\\"; {still quoted}"; implementation \'g:a:1\''
	assert statements(&quoted_line) == ['println "escaped\\\"; {still quoted}"',
		" implementation 'g:a:1'"]
}

fn test_dependency_versions_skip_unresolved_names_and_expressions() {
	script := 'dependencies {
            implementation "g:missing:\${unknown}"
            implementation "g:expression:\${1 + 2}"
            implementation "g:cyclic:\${cycle}"
            implementation \'g:range:[1,2)\'
            implementation \'g:dynamic:1.+\'
        }'
	props := {
		'cycle': '\${cycle}'
	}
	assert script_dependencies(&script, &props).len == 0
}

fn test_extra_property_references_support_qualified_and_bracket_access() {
	script := 'dependencies {
            implementation "g:a:\${ext.x}"
            implementation "g:b:\${extra.x}"
            implementation "g:c:\${ext[\'x\']}"
            implementation "g:d:\${extra["x"]}"
        }'
	props := {
		'x': '1'
	}
	assert coordinates(&script, &props) == ['g:a:1', 'g:b:1', 'g:c:1', 'g:d:1']
}

fn test_settings_scripts() {
	script := '// include("commented")
rootProject.name = "gradle-demo"
include("app", "lib")
include(":libs:core")
/* include("block") */
includeBuild("plugins")'
	kotlin := parse_settings(&script)
	assert (kotlin.name or { '' }) == 'gradle-demo'
	assert kotlin.includes == [':app', ':lib', ':libs:core']
	assert kotlin.dirs.len == 0
	groovy := "rootProject.name = 'demo'\ninclude 'a',\n 'b'\ninclude ':c'\nprintln 'x'\n"
	project := parse_settings(&groovy)
	assert (project.name or { '' }) == 'demo'
	assert project.includes == [':a', ':b', ':c']
}

fn test_settings_include_flat_and_project_dirs() {
	script := 'includeFlat \'svc-a\'
includeFlat \'svc-b\', \'svc-c\' // trailing comment
[\'x\', \'y\'].each { m -> include ":svc-a:\$m" }
include \':wo\'
project(\':wo\').projectDir = file(\'../svc-a/.worktrees/wo\')
project(":dyn").projectDir = file("\${rootDir}/dyn")
includeFlated \'not-a-call\''
	groovy := parse_settings(&script)
	assert groovy.includes == [':svc-a', ':svc-b', ':svc-c', ':wo']
	assert groovy.dirs == {
		':svc-a': '../svc-a'
		':svc-b': '../svc-b'
		':svc-c': '../svc-c'
		':wo':    '../svc-a/.worktrees/wo'
	}
	kts := 'includeFlat("k")\nproject(":k").projectDir = file("../other")'
	kotlin := parse_settings(&kts)
	assert kotlin.includes == [':k']
	assert kotlin.dirs == {
		':k': '../other'
	}
}

fn test_extra_properties_support_brackets_and_kotlin_delegates() {
	for decl in ["ext.x = '1.2'", "ext { x = '1.2' }", 'ext["x"] = \'1.2\'', 'extra["x"] = "1.2"',
		'val x by extra("1.2")'] {
		script := '${decl}\ndependencies { implementation "g:a:\${x}" }'
		props := script_properties(&script)
		assert coordinates(&script, &props) == ['g:a:1.2'], decl
	}
}

fn script_paths(root &string, scripts &[]Script) []string {
	mut result := []string{}
	for script in scripts {
		result << rel(root, &script.path)
	}
	return result
}

fn read_scripts(root &string, first string) []Script {
	return scripts_of(root, root, root, &first)
}

fn test_applied_scripts_are_read_recursively_and_survive_cycles() ! {
	root := workspace()!
	defer {
		forget_build_dirs(&root)
		os.rmdir_all(root) or {}
	}
	write(&root, 'build.gradle', "apply from: 'gradle/deps.gradle'\n")!
	write(&root, 'gradle/deps.gradle', "apply from: '\$rootDir/gradle/more.gradle'\n")!
	write(&root, 'gradle/more.gradle', "apply from: 'deps.gradle'\n")!
	scripts := read_scripts(&root, 'build.gradle')
	assert script_paths(&root, &scripts) == ['build.gradle', 'gradle/deps.gradle', 'gradle/more.gradle']
	model := load(&root) or { return error('missing Gradle model') }
	assert build_files(&root, &model).len == 3
}

fn test_applied_paths_prefer_the_project_directory() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'build.gradle', "apply from: 'gradle/deps.gradle'")!
	write(&root, 'gradle/deps.gradle', "apply from: 'versions.gradle'")!
	write(&root, 'versions.gradle', 'right')!
	write(&root, 'gradle/versions.gradle', 'wrong')!
	scripts := read_scripts(&root, 'build.gradle')
	assert scripts.len == 3
	assert scripts[2].text == 'right'
}

fn test_nested_applied_paths_are_relative_to_the_project_directory() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'build.gradle', "apply from: 'gradle/a.gradle'")!
	write(&root, 'gradle/a.gradle', "apply from: 'gradle/b.gradle'")!
	write(&root, 'gradle/b.gradle', '')!
	scripts := read_scripts(&root, 'build.gradle')
	assert script_paths(&root, &scripts) == ['build.gradle', 'gradle/a.gradle', 'gradle/b.gradle']
}

fn test_applied_paths_fall_back_to_the_applying_script_directory() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'build.gradle', "apply from: 'gradle/a.gradle'")!
	write(&root, 'gradle/a.gradle', "apply from: 'c.gradle'")!
	write(&root, 'gradle/c.gradle', '')!
	scripts := read_scripts(&root, 'build.gradle')
	assert script_paths(&root, &scripts) == ['build.gradle', 'gradle/a.gradle', 'gradle/c.gradle']
}

fn test_applied_paths_resolve_gradle_directory_variables() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	project := os.join_path(root, 'app')
	script := os.join_path(project, 'gradle', 'deps.gradle')
	write(&root, 'shared.gradle', '')!
	write(&project, 'local.gradle', '')!
	shared := os.join_path(root, 'shared.gradle')
	local := os.join_path(project, 'local.gradle')
	for prefix in ['\$rootDir', '\${rootDir}', '\$rootProject.projectDir', '\${rootProject.projectDir}'] {
		path := prefix + '/shared.gradle'
		assert (resolve_script(&path, &script, &project, &root) or { '' }) == shared
	}
	for prefix in ['\$projectDir', '\${projectDir}'] {
		path := prefix + '/local.gradle'
		assert (resolve_script(&path, &script, &project, &root) or { '' }) == local
	}
	assert (resolve_script(&shared, &script, &project, &root) or { '' }) == shared
}

fn test_applied_scripts_skip_urls_and_missing_files() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	$if !windows {
		write(&root, 'http:/example.com/deps.gradle', "implementation 'g:remote:1'")!
		write(&root, 'https:/example.com/deps.gradle', "implementation 'g:remote:1'")!
	}
	write(&root, 'build.gradle', 'apply from: \'http://example.com/deps.gradle\'
apply(from = "https://example.com/deps.gradle")
apply from: \'missing.gradle\'')!
	assert read_scripts(&root, 'build.gradle').len == 1
}

fn test_applied_scripts_deduplicate_self_application_and_path_aliases() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'build.gradle', "apply from: 'build.gradle'
apply from: 'gradle/../build.gradle'
apply from: 'gradle/a.gradle'")!
	write(&root, 'gradle/a.gradle', "apply from: '../build.gradle'")!
	assert read_scripts(&root, 'build.gradle').len == 2
}

$if !windows {
	fn test_applied_scripts_deduplicate_symlink_cycles() ! {
		root := workspace()!
		defer { os.rmdir_all(root) or {} }
		write(&root, 'build.gradle', "apply from: 'alias/build.gradle'")!
		os.symlink(root.clone(), os.join_path(root, 'alias'))!
		assert read_scripts(&root, 'build.gradle').len == 1
	}
}

fn test_applied_script_traversal_bounds_depth_and_total_files() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	mut calls := []string{cap: 300}
	for i in 0 .. 300 {
		write(&root, '${i}.gradle', "apply from: '${i + 1}.gradle'")!
		calls << "apply from: '${i}.gradle'"
	}
	assert read_scripts(&root, '0.gradle').len == 33
	write(&root, 'build.gradle', calls.join('\n'))!
	assert read_scripts(&root, 'build.gradle').len == 256
}

fn test_applied_scripts_use_their_composite_build_root() ! {
	root := workspace()!
	defer {
		forget_build_dirs(&root)
		os.rmdir_all(root) or {}
	}
	write(&root, 'build.gradle', '')!
	write(&root, 'included/build.gradle', '')!
	write(&root, 'included/app/build.gradle', 'apply from: "\${rootDir}/deps.gradle"')!
	write(&root, 'included/deps.gradle', "implementation 'g:included:1'")!
	mut model := load(&root) or { return error('missing Gradle model') }
	for name, path in {
		':included':     'included'
		':included:app': 'included/app'
	} {
		dir := os.join_path(root, path)
		mut project := project_at(&root, name.clone(), name.clone(), &dir)
		project.build = ':included'
		model.projects << project
	}
	assert os.join_path(root, 'included/deps.gradle') in build_files(&root, &model)
	project := &model.projects[2]
	project_dir := join(&root, &project.dir)
	build_dir := project_build_dir(&root, &model, project)
	file := project.build_file or { return error('missing included build script') }
	scripts := scripts_of(&root, &project_dir, &build_dir, &file)
	props := map[string]string{}
	assert scripts.len == 2
	assert coordinates(&scripts[1].text, &props) == ['g:included:1']
}
