module javacompile

import gradlemodel
import maven
import os
import rand
import strconv
import sync.arc
import time
import x.json2

fn workspace() !string {
	root := os.join_path(os.temp_dir(), 'javacompile-${rand.ulid()}')
	os.mkdir_all(root)!
	return root
}

fn write(root &string, rel string, text string) {
	path := subdir(root, &rel)
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path, text) or { panic(err) }
}

fn planned(root &string, model &BuildModel, kind BuildKind, file ?string) !BuildPlan {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return plan(root, model, kind, file, []CMakeProfile{}, none, &cancel)
}

fn loaded(root &string) BuildModel {
	return BuildModel{ maven: maven.load(root), gradle: gradlemodel.load_linked(root, none) }
}

struct Events {
mut:
	values []BuildEvent
}

fn (mut events Events) push(event BuildEvent) { events.values << event }

fn (mut events Events) emit(event BuildEvent) { events.push(event) }

fn (events &Events) kinds() []string {
	mut kinds := []string{}
	for event in events.values { kinds << event.kind.str() }
	return kinds
}

// This fixture supplies the unselected OutputParser dependency. The tested
// module owns path/range conversion, event sequencing, flushing and deduplication.
struct FixtureFactory {}

fn (_ &FixtureFactory) new_parser(format Format) !OutputParser {
	return FixtureParser{ format: format }
}

struct FixtureParser {
	format Format
mut:
	pending []RawMessage
}

fn fixture_message(line &string, format Format) ?RawMessage {
	if line.starts_with('[ERROR]') {
		return RawMessage{ severity: .error, text: line[7..].trim_space() }
	}
	if line.contains('ld: warning:') {
		return RawMessage{ severity: .warning, text: line.all_after('ld: warning:').trim_space() }
	}
	parts := line.split(':')
	for i := 1; i + 2 < parts.len; i++ {
		ln := strconv.parse_uint(parts[i].trim_space(), 10, 32) or { continue }
		col := strconv.parse_uint(parts[i + 1].trim_space(), 10, 32) or { continue }
		path := parts[..i].join(':')
		body := parts[i + 2..].join(':').trim_space()
		severity := if body.starts_with('warning:') { Severity.warning } else { Severity.error }
		text := if body.starts_with('warning:') {
			body[8..].trim_space()
		} else if body.starts_with('error:') {
			body[6..].trim_space()
		} else {
			body.clone()
		}
		return RawMessage{
			severity: severity
			text:     text
			path:     path
			line:     u32(ln)
			col:      u32(col)
			unit:     if format == .go {
				.byte
			} else {
				.char
			}
		}
	}
	return none
}

fn (mut parser FixtureParser) feed(line &string) ParsedLine {
	if line.starts_with('  ') && parser.pending.len > 0 && parser.pending[0].text.starts_with('Undefined symbols') {
		old := parser.pending[0].clone()
		parser.pending[0] = RawMessage{ ...old, text: old.text + '\n' + line.trim_space() }
		return ParsedLine{}
	}
	mut messages := parser.pending.clone()
	parser.pending = []RawMessage{}
	if line.starts_with('Undefined symbols for architecture ') {
		parser.pending << RawMessage{ severity: .error, text: 'Undefined symbols' }
	} else if raw := fixture_message(line, parser.format) {
		parser.pending << raw
	}
	return ParsedLine{ messages: messages }
}

fn (mut parser FixtureParser) finish() []RawMessage {
	out := parser.pending.clone()
	parser.pending = []RawMessage{}
	return out
}

fn test_go_workspace_build_commands_compile_members_with_local_dependencies() ! {
	go_executable := os.find_abs_path_of_executable('go') or { return }
	version := os.exec([go_executable.clone(), 'version'])
	if version.exit_code != 0 || !version.output.starts_with('go version go') { return }
	base := workspace()!
	defer { os.rmdir_all(base) or {} }
	root := os.join_path(base, 'workspace')
	write(&root, 'go.work', 'go 1.22\nuse (\n ./app\n ./lib\n ../external\n)\n')
	write(&root, 'lib/go.mod', 'module example.com/lib\ngo 1.22\n')
	write(&root, 'lib/lib.go', 'package lib\nfunc Value() int { return 1 }\n')
	for name in ['app', '../external'] {
		write(&root, '${name}/go.mod', 'module example.com/${if name == 'app' {
			'app'
		} else {
			'external'
		}}\ngo 1.22\nrequire example.com/lib v0.0.0\n')
		write(&root, '${name}/main.go', 'package main\nimport "example.com/lib"\nfunc main(){_ = lib.Value()}\n')
	}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	factory := NativeProcessFactory{}
	for current in [root.clone(), os.real_path(root.clone())] {
		mut value := planned(&current, &BuildModel{}, .build, none)!
		for mut step in value.steps {
			step.program = go_executable.clone()
			step.env['GOPROXY'] = 'off'
			mut process := factory.start(&step, &cancel)!
			for {
				item := process.next(&cancel)!
				if !item.present { break }
			}
			output := process.finish(&cancel)!
			process.close()
			assert output.success, output.text
		}
	}
}

fn test_go_workspace_builds_every_use_module() ! {
	base := workspace()!
	defer { os.rmdir_all(base) or {} }
	root := os.join_path(base, 'workspace')
	write(&root, 'go.work', 'go 1.22\nuse (\n ./api\n "./lib with spaces"\n ../shared\n)\n')
	for module_dir in ['api', 'lib with spaces', '../shared'] {
		write(&root, '${module_dir}/go.mod', 'module example.com/p\ngo 1.22\n')
	}
	for current in [root.clone(), os.real_path(root.clone()), os.join_path(root, '..', 'workspace')] {
		for kind in [BuildKind.build, .rebuild, .artifacts] {
			value := planned(&current, &BuildModel{}, kind, none)!
			assert value.system == .go
			assert value.steps.len == 3
			for i, name in ['api', 'lib with spaces', '../shared'] {
				assert value.steps[i].cwd == os.real_path(os.join_path(current, name))
				assert value.steps[i].env['GOWORK'] == os.real_path(os.join_path(current, 'go.work'))
				assert value.steps[i].args == if kind == .rebuild {
					['build', '-a', './...']
				} else {
					['build', './...']
				}
			}
		}
	}
	member := planned(&root, &BuildModel{}, .build, os.join_path(root, 'api/pkg/a.go'))!
	assert member.steps.len == 1
	assert member.steps[0].cwd == os.join_path(root, 'api')
	assert member.steps[0].args == ['build', './pkg/...']
	write(&root, 'go.work', 'use ./missing\n')
	if _ := planned(&root, &BuildModel{}, .build, none) {
		assert false
	} else {
		assert err.msg().contains('go.mod')
	}
	write(&root, 'go.work', 'go 1.22\n')
	if _ := planned(&root, &BuildModel{}, .build, none) {
		assert false
	}
}

fn test_independent_gradle_builds_keep_their_launchers_and_task_paths() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	wrapper := $if windows { 'gradlew.bat' } $else { 'gradlew' }
	for dir in ['a', 'b'] {
		write(&root, '${dir}/settings.gradle', "include 'app'")
		write(&root, '${dir}/app/build.gradle', "plugins { id 'java' }")
		write(&root, '${dir}/${wrapper}', '')
	}
	mut model := BuildModel{ gradle: gradlemodel.load_linked(&root, ['a', 'b']) }
	model.gradle[0].env['JAVA_HOME'] = '/jdk-a'
	model.gradle[1].env['JAVA_HOME'] = '/jdk-b'
	all := planned(&root, &model, .build, none)!
	assert all.steps.len == 2
	assert all.steps[0].cwd == os.join_path(root, 'a')
	module_plan := planned(&root, &model, .rebuild, os.join_path(root, 'b/app'))!
	assert module_plan.steps[0].program == os.join_path(root, 'b', wrapper)
	assert module_plan.steps[0].env['JAVA_HOME'] == '/jdk-b'
	assert module_plan.steps[0].args == ['--console=plain', ':app:clean', ':app:classes',
		':app:testClasses']
	model.gradle[0].projects << gradlemodel.GradleProject{ path: ':b:app', dir: 'b/app' }
	nested := planned(&root, &model, .build, os.join_path(root, 'b/app'))!
	assert nested.steps[0].program == os.join_path(root, 'b', wrapper)
	assert nested.steps[0].args == ['--console=plain', ':app:classes', ':app:testClasses']
	model.gradle = []gradlemodel.GradleModel{}
	if _ := planned(&root, &model, .build, os.join_path(root, 'b/app')) {
		assert false
	}
}

fn test_absolute_linked_roots_build_the_project_and_external_source_module() ! {
	base := workspace()!
	defer { os.rmdir_all(base) or {} }
	root := os.join_path(base, 'workspace')
	external := os.join_path(base, 'external')
	os.mkdir_all(root)!
	write(&external, 'settings.gradle', "include 'app'")
	write(&external, 'app/src/main/java/App.java', 'class App {}')
	wrapper := $if windows { 'gradlew.bat' } $else { 'gradlew' }
	write(&external, wrapper, '')
	mut model := BuildModel{ gradle: gradlemodel.load_linked(&root, [external.clone()]) }
	model.gradle[0].env['JAVA_HOME'] = '/external-jdk'
	all := planned(&root, &model, .build, none)!
	assert all.steps[0].cwd == external
	module_plan := planned(&root, &model, .rebuild, os.join_path(external, 'app/src/main/java/App.java'))!
	assert module_plan.steps[0].cwd == external
	assert module_plan.steps[0].env['JAVA_HOME'] == '/external-jdk'
	assert module_plan.steps[0].args == ['--console=plain', ':app:clean', ':app:classes',
		':app:testClasses']
	other := os.join_path(base, 'unlinked')
	write(&other, 'build.gradle', '')
	if _ := planned(&root, &model, .build, other.clone()) {
		assert false
	}
}

fn test_xcodebuild_messages_once_per_build() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'Warn.swift', 'func f() -> Int {\n    var count = 1\n    return count\n}\n')
	file := os.join_path(root, 'Warn.swift')
	mut x := new_xcodebuild_messages(&root, &root, &FixtureFactory{})!
	warning := "${file}:2:9: warning: variable 'count' was never mutated"
	mut out := []BuildMessage{}
	for line in [warning.clone(), 'SwiftCompile normal arm64 Compiling\\ Warn.swift', warning.clone(),
		'Undefined symbols for architecture x86_64:', '  "_sym", referenced from:',
		'ld: symbol(s) not found for architecture x86_64', 'Undefined symbols for architecture arm64:',
		'  "_sym", referenced from:'] {
		out << x.feed(&line)
	}
	out << x.finish()
	assert out.len == 2
	assert out[0].path == ?string(file.clone())
	assert out[0].range == ?Range(Range{ start: Pos{ line: 1, col: 8 }, end: Pos{ line: 1, col: 13 } })
	assert out[1].path == none
	assert out[1].text == 'Undefined symbols\n"_sym", referenced from:'
}

fn test_xcodebuild_messages_stop_at_the_build_result() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	mut x := new_xcodebuild_messages(&root, &root, &FixtureFactory{})!
	mut out := []BuildMessage{}
	for line in [
		"/p/Demo/Demo.xcodeproj: Demo: ld: warning: Could not find or use auto-linked framework 'UIUtilities'",
		'** BUILD SUCCEEDED **',
		'error: request failed',
		'warning: low memory',
		'Demo/ContentView.swift:12: Fatal error: unexpectedly nil',
	] {
		out << x.feed(&line)
	}
	out << x.finish()
	assert out.len == 1
	assert out[0].text == "Could not find or use auto-linked framework 'UIUtilities'"
}

fn test_xcodebuild_paths_through_a_symlink_map_to_the_project() ! {
	$if windows {
		return
	}
	base := workspace()!
	defer { os.rmdir_all(base) or {} }
	root := os.join_path(base, 'Demo')
	write(&root, 'A.swift', 'let x = y\n')
	link := os.join_path(base, 'link')
	os.symlink(root, link)!
	mut x := new_xcodebuild_messages(&root, &root, &FixtureFactory{})!
	line := "${link}/A.swift:1:9: error: cannot find 'y' in scope"
	_ := x.feed(&line)
	out := x.finish()
	assert out[0].path == ?string(os.join_path(root, 'A.swift'))
}

fn test_launch_dirs_use_one_separator() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	rel := 'parent/app'
	module_dir := subdir(&root, &rel)
	for dir in ['target/classes', 'target/test-classes', 'build/classes/java/main',
		'build/resources/test'] {
		os.mkdir_all(subdir(&module_dir, &dir))!
	}
	mut dirs := launch_class_dirs(.maven, &module_dir, true)
	dirs << launch_class_dirs(.gradle, &module_dir, true)
	assert dirs.len == 4
	foreign := $if windows { '/' } $else { '\\' }
	for dir in dirs {
		assert !dir[root.len..].contains(foreign)
	}
	empty := ''
	redundant := 'a//b/'
	assert subdir(&root, &empty) == root
	assert subdir(&root, &redundant) == os.join_path(root, 'a', 'b')
}

fn test_maven_compile_steps_skip_jacoco_but_artifacts_do_not() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'pom.xml', '<project><artifactId>demo</artifactId></project>')
	model := loaded(&root)
	for kind in [BuildKind.build, .rebuild, .artifacts] {
		value := planned(&root, &model, kind, none)!
		assert ('-Djacoco.skip=true' in value.steps[0].args) == (kind != .artifacts)
	}
}

fn test_plans_per_build_system() ! {
	base := workspace()!
	defer { os.rmdir_all(base) or {} }
	root := os.join_path(base, 'demo')
	write(&root, 'pom.xml', '<project><artifactId>demo</artifactId><modules><module>core</module></modules></project>')
	write(&root, 'core/pom.xml', '<project><artifactId>core</artifactId></project>')
	write(&root, 'core/src/main/java/A.java', 'class A {}')
	model := loaded(&root)
	whole := planned(&root, &model, .build, none)!
	assert whole.title == 'demo'
	assert whole.steps[0].args == ['-B', '-Dstyle.color=never', maven.local_repo_tracking_arg,
		'-Djacoco.skip=true', 'test-compile']
	module_plan := planned(&root, &model, .rebuild, os.join_path(root, 'core/src/main/java/A.java'))!
	assert module_plan.title == "demo: build module 'core'"
	assert module_plan.steps[0].args == ['-B', '-Dstyle.color=never', maven.local_repo_tracking_arg,
		'-Djacoco.skip=true', '-pl', 'core', '-am', 'clean', 'test-compile']
	cargo := os.join_path(base, 'cargo')
	write(&cargo, 'Cargo.toml', '[package]\nname="c"')
	rebuilt := planned(&cargo, &BuildModel{}, .rebuild, none)!
	assert rebuilt.system == .cargo && rebuilt.steps.len == 2
	assert rebuilt.steps[0].args == ['clean', '--manifest-path', 'Cargo.toml']
	artifacts := planned(&cargo, &BuildModel{}, .artifacts, none)!
	assert artifacts.steps[0].args == ['build', '--release', '--message-format=json', '--manifest-path',
		'Cargo.toml']
	ts := os.join_path(base, 'ts')
	write(&ts, 'package.json', '{"scripts":{"build":"vite build"}}')
	write(&ts, 'tsconfig.json', '{}')
	write(&ts, 'pnpm-lock.yaml', '')
	typecheck := planned(&ts, &BuildModel{}, .build, none)!
	assert typecheck.steps[0].args == ['--noEmit', '--pretty', 'false', '-p', '.']
	bundle := planned(&ts, &BuildModel{}, .artifacts, none)!
	assert bundle.steps[0].program == 'pnpm'
	net := os.join_path(base, 'net')
	write(&net, 'App.sln', '')
	write(&net, 'src/Api/Api.csproj', '<Project/>')
	write(&net, 'src/Api/package.json', '{}')
	write(&net, 'src/Api/Program.cs', '')
	solution := planned(&net, &BuildModel{}, .build, none)!
	assert solution.system == .dotnet
	assert solution.steps[0].args == ['build', 'App.sln', '-nologo', '-clp:NoSummary']
	assert solution.steps[0].env['MSBUILDTERMINALLOGGER'] == 'off'
	api := planned(&net, &BuildModel{}, .rebuild, os.join_path(net, 'src/Api/Program.cs'))!
	assert api.steps[0].args == ['build', 'Api.csproj', '-nologo', '-clp:NoSummary', '--no-incremental']
	published := planned(&net, &BuildModel{}, .artifacts, none)!
	assert published.steps[0].args[0] == 'publish'
	cm := os.join_path(base, 'cm')
	write(&cm, 'CMakeLists.txt', 'project(app)')
	cmake := planned(&cm, &BuildModel{}, .build, none)!
	assert cmake.system == .cmake
	assert cmake.steps.len == 2
	assert cmake.steps[0].args == ['-S', '.', '-B', 'build', '-DCMAKE_BUILD_TYPE=Debug',
		'-DCMAKE_EXPORT_COMPILE_COMMANDS=ON']
	write(&cm, 'cmake-build-release/CMakeCache.txt', '')
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	configured := plan(&cm, &BuildModel{}, .rebuild, none, [CMakeProfile{
		build_type: 'Release'
		build_args: [
			'-j',
			'8',
		]
	}], none, &cancel)!
	assert configured.steps.len == 1
	assert configured.steps[0].args == ['--build', 'cmake-build-release', '--config', 'Release',
		'--clean-first', '-j', '8']
	debug := plan(&cm, &BuildModel{}, .build, none, [CMakeProfile{}], none, &cancel)!
	assert debug.steps[0].args[..4] == ['-S', '.', '-B', 'cmake-build-debug']
	none_root := os.join_path(base, 'none')
	os.mkdir(none_root)!
	if _ := planned(&none_root, &BuildModel{}, .build, none) {
		assert false
	}
}

fn test_columns_become_utf16() {
	assert utf16_col('a😀b', 3, .char) == 3
	assert utf16_col('a😀b', 6, .byte) == 3
	assert utf16_col('a😀b', 4, .utf16) == 3
	assert utf16_col(none, 5, .char) == 4
	assert utf16_col('ab', 5, .char) == 4
	emoji := 'x 😀ab_1 c'
	accented := 'x é_1 c'
	assert identifier_len(&emoji, 2) == 0
	assert identifier_len(&accented, 2) == 3
}

fn test_resolves_a_member_build_s_workspace_relative_paths() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'client/src/main.rs', 'fn main() {}\n')
	write(&root, 'client/src/lib.rs', '\n')
	write(&root, 'src/lib.rs', '\n')
	paths := PathMap{ root: root.clone() }
	member := os.join_path(root, 'client')
	main := 'client/src/main.rs'
	lib := 'src/lib.rs'
	assert paths.resolve(&main, &member, member.clone()) == os.join_path(root, 'client/src/main.rs')
	assert paths.resolve(&lib, &member, member.clone()) == os.join_path(member, 'src/lib.rs')
}

fn test_resolves_paths_against_cwd_and_canonical_root() ! {
	$if windows {
		return
	}
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'src/a.ts', "let é = 1;\nlet x: number = 'a';\n")
	paths := PathMap{ root: root.clone(), canonical: '/canon/p' }
	canonical := '/canon/p/src/a.ts'
	relative := './src/../src/a.ts'
	assert paths.resolve(&canonical, &root, none) == os.join_path(root, 'src/a.ts')
	assert paths.resolve(&relative, &root, none) == os.join_path(root, 'src/a.ts')
	mut lines := Lines{}
	message := resolve(RawMessage{ severity: .error, text: 'bad', path: 'src/a.ts', line: 2, col: 5, unit: .utf16, code: 'TS2322' }, &root, &paths, mut lines)
	assert message.range == ?Range(Range{ start: Pos{ line: 1, col: 4 }, end: Pos{ line: 1, col: 5 } })
	diagnostics := diagnostics(&[message])
	assert diagnostics[os.join_path(root, 'src/a.ts')][0].source == ?string('build')
}

fn test_runs_a_failing_build_and_reports_messages() ! {
	$if windows {
		return
	}
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'main.go', 'package main\n')
	program := 'sh'
	script := "echo '# demo'; echo './main.go:1:9: undefined: x' >&2; exit 1"
	mut step := new_step(&program, &['-c', script], &root, .go)
	step.env['A'] = '1'
	value := BuildPlan{ system: .go, title: 'p', steps: [step] }
	mut events := Events{}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	result := run(&root, &value, &cancel, &FixtureFactory{}, &NativeProcessFactory{}, mut events)!
	assert !result.success && result.errors == 1 && result.warnings == 0
	assert result.messages[0].path == ?string(os.join_path(root, 'main.go'))
	assert result.messages[0].range == ?Range(Range{ start: Pos{ line: 0, col: 8 }, end: Pos{ line: 0, col: 12 } })
	kinds := events.kinds()
	assert kinds[0] == 'started'
	assert 'message' in kinds && 'output' in kinds
	cancel.cancel()
	slow := BuildPlan{ system: .go, title: 'p', steps: [new_step(&program, &['-c', 'sleep 5'], &root, .go)] }
	if _ := run(&root, &slow, &cancel, &FixtureFactory{}, &NativeProcessFactory{}, mut events) {
		assert false
	} else {
		assert cancelled_error(err)
	}
}

fn reactor_project(dir string, deps []string) maven.MavenProject {
	mut dependencies := []maven.MavenDependency{}
	for dep in deps {
		dependencies << maven.MavenDependency{ group_id: 'probe', artifact_id: dep.clone(), version: '1', scope: 'compile' }
	}
	return maven.MavenProject{ pom: '${dir}/pom.xml', dir: dir.clone(), group_id: 'probe', artifact_id: dir.clone(), version: '1', aggregated: true, dependencies: dependencies }
}

fn reactor_model() BuildModel {
	mut projects := [reactor_project('app', ['middle']), reactor_project('middle', ['lib']),
		reactor_project('lib', ['app']), reactor_project('unrelated', []string{})]
	mut modules := []string{}
	for p in projects { modules << p.pom.clone() }
	projects.insert(0, maven.MavenProject{
		pom:         'pom.xml'
		artifact_id: 'reactor'
		command:     'mvnw'
		modules:     modules.clone()
		options:     [
			'-s',
			'settings.xml',
		]
		env:         {
			'JAVA_HOME': '/jdk'
		}
	})
	return BuildModel{ maven: maven.MavenModel{ projects: projects } }
}

fn test_mixed_launch_detection_follows_only_reactor_dependencies() ! {
	for extension in ['kt', 'groovy', 'scala'] {
		root := workspace()!
		defer { os.rmdir_all(root) or {} }
		initial := reactor_model()
		mut m := maven_from_model(&initial)
		app := os.join_path(root, 'app')
		write(&root, 'app/src/main/java/Application.java', 'class Application {}')
		write(&root, 'unrelated/src/main/java/Other.${extension}', '')
		assert !launch_has_non_java_sources(&root, &BuildModel{ maven: m.clone() }, &app, false)
		write(&root, 'lib/src/main/java/Channel.${extension}', '')
		assert launch_has_non_java_sources(&root, &BuildModel{ maven: m.clone() }, &app, false)
		assert maven_launch_projects(&root, &m, &app, false).len == 3
		m.projects[2].dependencies[0].scope = 'test'
		assert !launch_has_non_java_sources(&root, &BuildModel{ maven: m.clone() }, &app, true)
		m.projects[1].dependencies[0].scope = 'test'
		m.projects[2].dependencies[0].scope = 'compile'
		assert !launch_has_non_java_sources(&root, &BuildModel{ maven: m.clone() }, &app, false)
		assert launch_has_non_java_sources(&root, &BuildModel{ maven: m.clone() }, &app, true)
		m.projects[2].dependencies[0].version = 'external'
		assert !launch_has_non_java_sources(&root, &BuildModel{ maven: m.clone() }, &app, true)
		m.projects[2].dependencies[0].version = '1'
		m.projects[3].aggregated = false
		m.projects[0].modules = m.projects[0].modules.filter(it != 'lib/pom.xml')
		assert !launch_has_non_java_sources(&root, &BuildModel{ maven: m.clone() }, &app, true)
	}
}

fn test_maven_launch_steps_use_reactor_settings_and_launch_scope() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'app/pom.xml', '<project/>')
	model := reactor_model()
	app := os.join_path(root, 'app')
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	for test in [false, true] {
		goal := if test { 'test-compile' } else { 'compile' }
		value := launch_plan(&root, &model, &app, test, .build, &cancel)!
		assert value.steps[0].cwd == root
		assert value.steps[0].program == 'mvnw'
		assert value.steps[0].env['JAVA_HOME'] == '/jdk'
		assert value.steps[0].args == ['-B', '-Dstyle.color=never', maven.local_repo_tracking_arg,
			'-s', 'settings.xml', '-Djacoco.skip=true', '-pl', 'app', '-am', goal.clone()]
		rebuilt := launch_plan(&root, &model, &app, test, .rebuild, &cancel)!
		assert rebuilt.steps[0].args == ['-B', '-Dstyle.color=never', maven.local_repo_tracking_arg,
			'-s', 'settings.xml', '-Djacoco.skip=true', '-pl', 'app', '-am', 'clean', goal.clone()]
	}
}

fn test_launches_of_one_reactor_merge_into_one_module_selection() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	for dir in ['app', 'lib', 'unrelated'] { write(&root, '${dir}/pom.xml', '<project/>') }
	model := reactor_model()
	mut m := maven_from_model(&model)
	app := os.join_path(root, 'app')
	lib := os.join_path(root, 'lib')
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	assert launch_reactor(&root, &BuildModel{ maven: m.clone() }, &lib) == ?string('')
	merged := merged_launch_plan(&root, &BuildModel{ maven: m.clone() }, &[
		lib.clone(),
		app.clone(),
		lib.clone(),
	], false, .build, &cancel)!
	assert merged.steps.len == 1
	assert merged.steps[0].args.last() == 'compile'
	index := merged.steps[0].args.index('-pl')
	assert merged.steps[0].args[index + 1] == 'app,lib'
	assert merged.steps[0].args[index + 2] == '-am'
	assert merged.steps[0].args.len == 10
	single := merged_launch_plan(&root, &BuildModel{ maven: m.clone() }, &[app.clone()], true, .rebuild, &cancel)!
	expected := launch_plan(&root, &BuildModel{ maven: m.clone() }, &app, true, .rebuild, &cancel)!
	assert single.steps[0].args == expected.steps[0].args
	m.projects[0].packaging = 'jar'
	whole := merged_launch_plan(&root, &BuildModel{ maven: m.clone() }, &[app.clone(), root.clone()], false, .build, &cancel)!
	assert '-pl' !in whole.steps[0].args
	m.projects[4].aggregated = false
	m.projects[4].command = 'other'
	m.projects[0].modules = m.projects[0].modules.filter(it != 'unrelated/pom.xml')
	unrelated := os.join_path(root, 'unrelated')
	assert launch_reactor(&root, &BuildModel{ maven: m.clone() }, &unrelated) == ?string('unrelated')
	if _ := merged_launch_plan(&root, &BuildModel{ maven: m.clone() }, &[app.clone(),
		unrelated.clone()], false, .build, &cancel) {
		assert false
	}
}

fn test_external_launch_returns_upstream_outputs_and_blocks_failure_or_cancellation() ! {
	$if windows {
		return
	}
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'app/pom.xml', '<project/>')
	write(&root, 'mvnw', '#!/bin/sh\nmkdir -p app/target/classes middle/target/classes lib/target/classes app/target/test-classes\n')
	wrapper := os.join_path(root, 'mvnw')
	os.chmod(wrapper, 0o755)!
	model := reactor_model()
	mut m := maven_from_model(&model)
	m.projects[0].command = wrapper.clone()
	app := os.join_path(root, 'app')
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	mut events := Events{}
	built := build_for_launch(&root, &BuildModel{ maven: m.clone() }, &app, true, .build, &cancel, &FixtureFactory{}, &NativeProcessFactory{}, mut events)!
	assert built.class_dirs == [os.join_path(root, 'app/target/test-classes'),
		os.join_path(root, 'app/target/classes'), os.join_path(root, 'middle/target/classes'),
		os.join_path(root, 'lib/target/classes')]
	write(&root, 'mvnw', '#!/bin/sh\necho "[ERROR] Kotlin compilation failed: unresolved reference broken" >&2\nexit 1\n')
	failed := build_for_launch(&root, &BuildModel{ maven: m.clone() }, &app, false, .build, &cancel, &FixtureFactory{}, &NativeProcessFactory{}, mut events)!
	assert (failed.failure or { '' }).contains('Kotlin compilation failed')
	cancel.cancel()
	if _ := build_for_launch(&root, &BuildModel{ maven: m.clone() }, &app, false, .build, &cancel, &FixtureFactory{}, &NativeProcessFactory{}, mut events) {
		assert false
	} else {
		assert cancelled_error(err)
	}
}

fn test_non_java_launch_class_dirs() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	assert !has_non_java_sources(&root)
	write(&root, 'src/main/java/A.java', 'class A {}')
	assert !has_non_java_sources(&root)
	write(&root, 'src/main/kotlin/a/App.kt', 'fun main() {}')
	assert has_non_java_sources(&root)
	other := os.join_path(root, 'g')
	write(&other, 'src/test/groovy/ASpec.groovy', 'class ASpec {}')
	assert has_non_java_sources(&other)
	for dir in ['build/classes/kotlin/main', 'build/classes/kotlin/test', 'build/resources/main',
		'target/classes'] {
		os.mkdir_all(os.join_path(root, dir))!
	}
	assert launch_class_dirs(.gradle, &root, false) == [
		os.join_path(root, 'build/classes/kotlin/main'),
		os.join_path(root, 'build/resources/main'),
	]
	assert launch_class_dirs(.gradle, &root, true)[0] == os.join_path(root, 'build/classes/kotlin/test')
	assert launch_class_dirs(.maven, &root, true) == [os.join_path(root, 'target/classes')]
}

fn test_polyglot_root_targets_selected_subproject_or_combines_sibling_builds() ! {
	base := workspace()!
	defer { os.rmdir_all(base) or {} }
	root := os.join_path(base, 'polyglot')
	write(&root, 'Cargo.toml', '[package]\nname="root"\nversion="0.1.0"\n')
	write(&root, 'fixtures/java-app/pom.xml', '<project><modelVersion>4.0.0</modelVersion><groupId>t</groupId><artifactId>app</artifactId><version>1</version></project>')
	write(&root, 'fixtures/kotlin-gradle/build.gradle.kts', 'plugins { kotlin("jvm") }\n')
	model := loaded(&root)
	java := planned(&root, &model, .build, os.join_path(root, 'fixtures/java-app'))!
	assert java.system == .maven
	assert java.steps[0].cwd == os.join_path(root, 'fixtures/java-app')
	kotlin := planned(&root, &model, .build, os.join_path(root, 'fixtures/kotlin-gradle'))!
	assert kotlin.system == .gradle
	assert kotlin.steps[0].cwd == os.join_path(root, 'fixtures/kotlin-gradle')
	cargo := planned(&root, &model, .build, root.clone())!
	assert cargo.system == .cargo
	mixed := os.join_path(base, 'mixed')
	write(&mixed, 'gradle-app/build.gradle.kts', 'plugins { java }\n')
	write(&mixed, 'maven-app/pom.xml', '<project><artifactId>m</artifactId></project>')
	mixed_model := loaded(&mixed)
	all := planned(&mixed, &mixed_model, .build, none)!
	assert all.steps.len == 2
	assert all.steps[0].cwd == os.join_path(mixed, 'gradle-app')
	assert all.steps[1].cwd == os.join_path(mixed, 'maven-app')
}

fn test_go_directory_target_builds_that_package_without_stepping_to_parent() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'go.mod', 'module example.com/app\n\ngo 1.22\n')
	write(&root, 'cmd/server/main.go', 'package main\nfunc main() {}\n')
	package := planned(&root, &BuildModel{}, .build, os.join_path(root, 'cmd/server'))!
	assert package.system == .go
	assert package.steps[0].cwd == root
	assert package.steps[0].args == ['build', './cmd/server/...']
	whole := planned(&root, &BuildModel{}, .build, root.clone())!
	assert whole.steps[0].args == ['build', './...']
}

fn maven_from_model(model &BuildModel) maven.MavenModel {
	if m := model.maven { return m.clone() }
	panic('missing test Maven model')
}

fn exact_json(value json2.Any, expected string) ! {
	parsed := json2.decode[json2.Any](expected) or { return err }
	assert value.json_str() == parsed.json_str()
}

fn test_wire_variants_and_owned_roundtrips() ! {
	for system in [BuildSystem.maven, .gradle, .cargo, .go, .typescript, .cmake, .dotnet, .javac] {
		raw := build_system_json(system)
		assert decode_build_system(&raw)! == system
	}
	for kind in [BuildKind.build, .rebuild, .artifacts] {
		raw := build_kind_json(kind)
		assert decode_build_kind(&raw)! == kind
	}
	for text in ['"typeScript"', '"cMake"', '7', 'null'] {
		raw := json2.decode[json2.Any](text)!
		if _ := decode_build_system(&raw) {
			assert false
		}
	}
	message := BuildMessage{ severity: .info, text: 'text😀'.to_owned(), path: '/p/a'.to_owned(), range: Range{ start: Pos{ line: 3, col: 4 }, end: Pos{ line: 3, col: 9 } }, code: 'code'.to_owned() }
	raw := message_json(&message)
	exact_json(json_clone(&raw), '{"severity":"info","text":"text😀","path":"/p/a","range":{"start":{"line":3,"col":4},"end":{"line":3,"col":9}},"code":"code"}')!
	for _ in 0 .. 3 {
		assert message_json(&message).json_str() == json_clone(&raw).json_str()
	}
	assert message.path == ?string('/p/a') && message.code == ?string('code')
	decoded := decode_message(&raw) or { return err }
	assert decoded == message
	absent := message_json(&BuildMessage{ severity: .warning, text: 'plain' })
	for key in ['path', 'range', 'code'] {
		value := json_field(&absent, key.clone()) or { panic('missing field') }
		assert value is json2.Null
	}
	events := [BuildEvent{ kind: .started, system: .typescript, title: 'p' },
		BuildEvent{ kind: .step, command: 'go build', cwd: '/p' },
		BuildEvent{ kind: .output, text: 'line\n', stderr: true },
		BuildEvent{ kind: .message, message: message.clone() },
		BuildEvent{ kind: .progress, progress_message: 'half', fraction: 0.5 },
		BuildEvent{ kind: .progress, progress_message: 'unknown' }]
	for event in events {
		wire := event_json(&event)
		for _ in 0 .. 3 {
			assert event_json(&event).json_str() == json_clone(&wire).json_str()
		}
		native := decode_event(&wire) or { return err }
		assert event_json(&native).json_str() == json_clone(&wire).json_str()
		keys := wire.as_map().keys()
		assert keys.len == if event.kind in [.message] { 2 } else { 3 }
	}
	progress := BuildEvent{ kind: .progress, progress_message: 'Building app'.to_owned(), fraction: 0.5 }
	exact_json(event_json(&progress), '{"kind":"progress","message":"Building app","fraction":0.5}')!
	exact_json(event_json(&BuildEvent{ kind: .progress, progress_message: 'Starting'.to_owned() }), '{"kind":"progress","message":"Starting","fraction":null}')!
	result := BuildResult{ system: .go, title: 'app', success: false, errors: 1, warnings: 2, duration_ms: 1.25, messages: [message.clone()] }
	result_wire := result_json(&result)
	exact_json(json_clone(&result_wire), '{"system":"go","title":"app","success":false,"errors":1,"warnings":2,"durationMs":1.25,"messages":[{"severity":"info","text":"text😀","path":"/p/a","range":{"start":{"line":3,"col":4},"end":{"line":3,"col":9}},"code":"code"}]}')!
	for _ in 0 .. 3 {
		assert result_json(&result).json_str() == json_clone(&result_wire).json_str()
	}
	assert result.messages[0].path == ?string('/p/a') && result.messages[0].code == ?string('code')
	restored := decode_result(&result_wire) or { return err }
	assert restored == result
	assert json_field(&result_wire, 'durationMs') != none
	assert json_field(&result_wire, 'duration_ms') == none
	invalid := json2.decode[json2.Any]('{"system":"go","title":"p","success":true,"errors":1.5,"warnings":0,"durationMs":1,"messages":[] }')!
	if _ := decode_result(&invalid) {
		assert false
	}
}

fn test_lines_preserve_final_bare_cr_and_rust_lossy_utf8() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	path := os.join_path(root, 'lines')
	write(&root, 'lines', 'one\r\ntwo\r')
	mut lines := Lines{}
	assert lines.line(&path, 0) == ?string('one')
	assert lines.line(&path, 1) == ?string('two\r')
	assert lines.line(&path, 2) == none
	incomplete := [u8(0xe2), 0x82].bytestr()
	interrupted := [u8(0xf0), 0x9f, `A`].bytestr()
	assert lossy_utf8(&incomplete) == '�'
	assert lossy_utf8(&interrupted) == '�A'
}

fn test_go_workspace_rejects_invalid_utf8_and_preserves_quoted_paths() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	invalid := [u8(0xff)].bytestr()
	write(&root, 'go.work', invalid)
	if _ := planned(&root, &BuildModel{}, .build, none) {
		assert false
	} else {
		assert err.msg().contains('UTF-8')
	}
	missing := os.join_path(root, 'does-not-exist')
	if _ := canonical_path(&missing) {
		assert false
	} else {
		assert err.msg().contains('cannot canonicalize')
	}
	source := 'use (\n "./a\\x20b"\n `./raw path` // ignored\n "./\\u00e9"\n)\nuse ./a\\x20b\nuse ./a\\x20b\n'
	assert work_modules(&source) == ['./a b', './raw path', './é', './a\\x20b']
	broken := 'use "./unterminated'
	assert work_modules(&broken).len == 0
}

struct NarrowingFixture {
	selections []string
}

fn (fixture &NarrowingFixture) narrowed_maven_steps(_ &string, _ &string, model &maven.MavenModel, recipe &MavenRecipe, cancel &CancellationToken) !OptionalSteps {
	check_cancelled(cancel)!
	return OptionalSteps{ present: true, steps: [recipe.step(&model.projects[0], &fixture.selections)] }
}

fn test_maven_narrowing_uses_native_recipe_and_propagates_missing_service() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'pom.xml', '<project><artifactId>p</artifactId></project>')
	model := loaded(&root)
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	cache := os.join_path(root, 'cache')
	if _ := plan(&root, &model, .build, none, []CMakeProfile{}, cache.clone(), &cancel) {
		assert false
	} else {
		assert err.msg().contains('narrowed_maven_steps')
	}
	narrowed := plan_with(&root, &model, .build, none, &[]CMakeProfile{}, cache.clone(), &cancel, &NarrowingFixture{
		selections: [
			'-pl',
			'a',
			'-am',
		]
	})!
	assert narrowed.steps[0].args == ['-B', '-Dstyle.color=never', maven.local_repo_tracking_arg,
		'-Djacoco.skip=true', '-pl', 'a', '-am', 'test-compile']
}

struct ActionFixture {
	text      string
	failed    bool
	cancelled bool
}

fn (_ &ActionFixture) display(_ &string) string { return 'native action' }

fn (action &ActionFixture) run(cancel &CancellationToken) !string {
	if action.cancelled || cancel.is_cancelled() { return failure(.cancelled, 'cancelled') }
	if action.failed { return failure(.internal, action.text.clone()) }
	return action.text.clone()
}

fn test_native_action_error_order_and_cancellation() ! {
	root := 'root'
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	mut events := Events{}
	plan := BuildPlan{
		steps: [
			action_step(ActionFixture{ text: 'failed', failed: true }, &root),
			action_step(ActionFixture{ text: 'must not run' }, &root),
		]
	}
	result := run(&root, &plan, &cancel, &MissingParser{}, &NativeProcessFactory{}, mut events)!
	assert !result.success && result.errors == 1
	assert events.kinds() == ['started', 'step', 'progress', 'output', 'message']
	assert events.values[3].stderr
	assert events.values[3].text == 'failed\n'
	cancelled := BuildPlan{ steps: [action_step(ActionFixture{ cancelled: true }, &root)] }
	if _ := run(&root, &cancelled, &cancel, &MissingParser{}, &NativeProcessFactory{}, mut events) {
		assert false
	} else {
		assert cancelled_error(err)
	}
	empty := BuildPlan{ steps: [action_step(ActionFixture{}, &root)] }
	mut quiet := Events{}
	assert run(&root, &empty, &cancel, &MissingParser{}, &NativeProcessFactory{}, mut quiet)!.success
	assert quiet.kinds() == ['started', 'step', 'progress']
}

struct ScriptedParserFactory {
	finish_messages []RawMessage
}

fn (factory &ScriptedParserFactory) new_parser(_ Format) !OutputParser {
	return ScriptedParser{ finish_messages: factory.finish_messages.clone() }
}

struct ScriptedParser {
mut:
	finish_messages []RawMessage
	index           int
}

fn (mut parser ScriptedParser) feed(_ &string) ParsedLine {
	parser.index++
	if parser.index == 1 { return ParsedLine{ console: '' } }
	if parser.index == 2 { return ParsedLine{ console: 'rewritten\n' } }
	return ParsedLine{ messages: [RawMessage{ severity: .warning, text: 'duplicate', path: 'a.go', line: 1, col: 1, code: 'first' }] }
}

fn (mut parser ScriptedParser) finish() []RawMessage {
	messages := parser.finish_messages.clone()
	parser.finish_messages = []RawMessage{}
	return messages
}

fn test_run_flushes_before_footer_dedupes_without_severity_and_uses_fallback_error() ! {
	$if windows {
		return
	}
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	write(&root, 'a.go', 'identifier\n')
	program := 'sh'
	script := 'printf "hidden\nfiltered\n> Task task\n"; exit 1'
	plan := BuildPlan{ system: .go, steps: [new_step(&program, &['-c', script], &root, .go)] }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	mut events := Events{}
	parser := ScriptedParserFactory{ finish_messages: [RawMessage{ severity: .error, text: 'duplicate', path: 'a.go', line: 1, col: 1, code: 'changed' }] }
	result := run(&root, &plan, &cancel, &parser, &NativeProcessFactory{}, mut events)!
	assert !result.success && result.warnings == 1 && result.errors == 1
	assert result.messages.len == 2
	assert result.messages[0].severity == .warning
	assert result.messages[0].code == ?string('first')
	assert result.messages[1].path == none
	mut output := []string{}
	mut progress := []string{}
	for event in events.values {
		if event.kind == .output { output << event.text.clone() }
		if event.kind == .progress { progress << event.progress_message.clone() }
	}
	assert 'hidden\n' !in output
	assert 'filtered\n' !in output
	assert 'rewritten\n' in output
	assert 'Running task' in progress
	assert output.last() == '\nProcess finished with exit code non-zero\n'
	assert events.kinds().last() == 'message'
}

fn cancel_after(token CancellationToken) {
	time.sleep(50 * time.millisecond)
	token.cancel()
}

fn test_native_process_cancellation_stops_active_child_and_closes_once() ! {
	$if windows {
		return
	}
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	program := 'sh'
	step := new_step(&program, &['-c', 'printf "ready\n"; sleep 20'], &root, .go)
	mut token := new_cancellation_token()
	defer { token.drop() }
	factory := NativeProcessFactory{}
	mut process := factory.start(&step, &token)!
	ready := process.next(&token)!
	assert ready.text == 'ready'
	worker := spawn cancel_after(token.clone())
	elapsed := time.new_stopwatch()
	if _ := process.next(&token) {
		assert false
	} else {
		assert cancelled_error(err)
	}
	assert elapsed.elapsed() < 3 * time.second
	process.close()
	process.close()
	worker.wait()
}

struct OwnedAction implements Drop {
	flag arc.Atomic[int]
}

fn (_ &OwnedAction) display(_ &string) string { return 'retained' }

fn (_ &OwnedAction) run(_ &CancellationToken) !string { return '' }

fn (mut action OwnedAction) drop() {
	action.flag.store(action.flag.load() + 1)
	action.flag.drop()
}

fn consume_plan(value BuildPlan) {
	assert value.steps.len == 1
}

fn clone_and_consume_plan(value BuildPlan, released &arc.Atomic[int]) {
	consume_plan(value.clone())
	assert released.load() == 0
	assert value.steps[0].display() == 'retained'
}

fn test_action_owners_survive_plan_clones_and_release_after_last_owner() {
	mut released := arc.new_atomic(0)
	defer { released.drop() }
	root := 'root'
	clone_and_consume_plan(BuildPlan{ steps: [action_step(OwnedAction{ flag: released.clone() }, &root)] }, &released)
	assert released.load() == 1
}

fn test_path_components_preserve_roots_prefixes_and_relative_dots() {
	current := './project/./src//file'
	assert path_components(&current, false, false) == './project/src/file'
	assert path_components(&current, true, false) == 'project/src/file'
	unc := '\\\\server\\share\\dir\\..\\file'
	assert path_components(&unc, true, true) == '\\\\server\\share\\file'
	unc_root := '\\\\server\\share\\..\\file'
	assert path_components(&unc_root, true, true) == '\\\\server\\share\\..\\file'
	verbatim := '\\\\?\\UNC\\server\\share\\dir\\..\\file'
	assert path_components(&verbatim, true, true) == '\\\\?\\UNC\\server\\share\\file'
	drive := 'C:\\dir\\..\\file'
	assert path_components(&drive, true, true) == 'C:\\file'
	parent := '..'
	root := os.path_separator
	assert path_file_name(&parent) == ''
	assert path_file_name(&root) == ''
}

fn test_windows_canonicalization_matches_dunce_1_0_5() {
	prefix := '\\\\?\\C:\\'
	safe := prefix + 'build\\file😀.txt'
	assert simplify_windows_canonical(&safe) == 'C:\\build\\file😀.txt'
	for suffix in ['NUL', 'con.txt', 'con.. .txt', 'COM9.txt', 'LPT1', 'name.', 'name ', 'a\\.\\b',
		'a\\..\\b', 'a/b', 'a:b', 'a?b', 'a\x1fb'] {
		path := prefix + suffix
		assert simplify_windows_canonical(&path) == path
	}
	for suffix in ['COM0', 'COM10', '.CON', 'not.CON', 'safe\\file'] {
		path := prefix + suffix
		assert simplify_windows_canonical(&path) == 'C:\\' + suffix
	}
	for path in ['\\\\?\\UNC\\server\\share\\file', '\\\\.\\C:\\file', '\\\\?\\GLOBALROOT\\Device\\file',
		'\\\\?\\C:relative'] {
		assert simplify_windows_canonical(&path) == path
	}
	unicode := prefix + '®'.repeat(160)
	assert simplify_windows_canonical(&unicode) == 'C:\\' + '®'.repeat(160)
	at_limit := prefix + 'a'.repeat(253)
	over_limit := prefix + 'a'.repeat(254)
	assert simplify_windows_canonical(&at_limit) == 'C:\\' + 'a'.repeat(253)
	assert simplify_windows_canonical(&over_limit) == over_limit
	invalid := prefix + [u8(0xff)].bytestr()
	assert simplify_windows_canonical(&invalid) == invalid
	filename_limit := '😀'.repeat(127) + 'a'
	filename_over := '😀'.repeat(128)
	assert windows_filename_regular(&filename_limit)
	assert !windows_filename_regular(&filename_over)
}
