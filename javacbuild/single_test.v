module javacbuild

import childprocess
import gradlemodel
import maven
import os
import rand
import x.json2

const main_source = 'app/src/main/java/demo/Main.java'
const test_source = 'app/src/test/java/demo/MainTest.java'

fn temp_workspace() !string {
	root := os.join_path(os.temp_dir(), 'openidea-single-java-' + rand.uuid_v4())
	os.mkdir_all(root.clone())!
	return os.real_path(root)
}

fn write(root &string, relative string, value string) ! {
	path := os.join_path(*root, relative)
	os.mkdir_all(os.dir(path.clone()))!
	os.write_file(path, value)!
}

fn fixture(root &string) !BuildModel {
	write(root, 'pom.xml', '<project><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version>
		<packaging>pom</packaging><modules><module>shared</module><module>lib</module><module>app</module></modules></project>')!
	parent := '<parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version></parent>'
	write(root, 'lib/pom.xml', '<project>${parent}<artifactId>lib</artifactId><dependencies>
		<dependency><groupId>demo</groupId><artifactId>shared</artifactId><version>1</version></dependency>
		</dependencies></project>')!
	write(root, 'shared/pom.xml', '<project>${parent}<artifactId>shared</artifactId></project>')!
	write(root, 'app/pom.xml', '<project>${parent}<artifactId>app</artifactId><dependencies>
		<dependency><groupId>demo</groupId><artifactId>lib</artifactId><version>1</version></dependency>
		</dependencies></project>')!
	write(root, main_source, 'class Main {}')!
	write(root, test_source, 'class MainTest {}')!
	write(root, 'lib/target/classes/Lib.class', 'built')!
	write(root, 'shared/target/classes/Shared.class', 'built')!
	return load_fixture(root)
}

fn load_fixture(root &string) BuildModel {
	return BuildModel{ maven: maven.load_with_repo(root, none) }
}

fn test_target_finds_the_owning_module_and_the_test_scope() ! {
	root := temp_workspace()!
	defer { os.rmdir_all(root) or {} }
	model := fixture(&root)!
	file := os.join_path(root, main_source)
	main := single_file_target(&root, &model, &file)!
	assert main.module == os.join_path(root, 'app')
	assert !main.test
	assert main.out_dir == os.join_path(root, 'app', 'target', 'classes')
	tests := os.join_path(root, test_source)
	target := single_file_target(&root, &model, &tests)!
	assert target.test
	assert target.out_dir == os.join_path(root, 'app', 'target', 'test-classes')
}

fn test_target_rejects_non_java_missing_and_unlinked_files() ! {
	root := temp_workspace()!
	defer { os.rmdir_all(root) or {} }
	model := fixture(&root)!
	write(&root, 'other/Main.java', 'class Main {}')!
	for name in ['app/pom.xml', 'app/src/main/java/demo/Missing.java', 'other/Main.java'] {
		file := os.join_path(root, name)
		single_file_target(&root, &model, &file) or { continue }
		assert false, file
	}
}

fn test_javac_prefers_the_module_jdk_and_scopes_test_sources() ! {
	root := temp_workspace()!
	defer { os.rmdir_all(root) or {} }
	model := fixture(&root)!
	file := os.join_path(root, test_source)
	mut target := single_file_target(&root, &model, &file)!
	exe := $if windows { 'javac.exe' } $else { 'javac' }
	write(&root, 'jdk/bin/${exe}', 'fake')!
	jdk := os.join_path(root, 'jdk')
	target.top.env['JAVA_HOME'] = jdk.clone()
	javac := find_javac(&target.top.env)
	cp := '/repo/a.jar'
	step := javac_step(&target, &file, &cp, &javac)!
	assert step.program == os.join_path(jdk, 'bin', exe)
	assert os.is_dir(target.out_dir.clone())
	assert argument(&step, '-encoding') == 'UTF-8'
	assert argument(&step, '-d') == target.out_dir
	assert argument(&step, '-cp') == cp
	assert step.args.last() == file
	roots := argument(&step, '-sourcepath').split(classpath_separator())
	assert roots == [os.join_path(root, 'app', 'src', 'test', 'java'),
		os.join_path(root, 'app', 'src', 'main', 'java')]
	assert '-implicit:none' in step.args
	env := map[string]string{}
	assert find_javac(&env) == exe
}

fn argument(step &BuildStep, flag string) string {
	index := step.args.index(flag)
	assert index >= 0 && index + 1 < step.args.len
	return step.args[index + 1].clone()
}

fn test_javac_step_omits_empty_classpath_and_uses_source_target_on_jdk_8() ! {
	root := temp_workspace()!
	defer { os.rmdir_all(root) or {} }
	model := fixture(&root)!
	file := os.join_path(root, main_source)
	target := single_file_target(&root, &model, &file)!
	write(&root, 'jdk/release', 'JAVA_VERSION="1.8.0_402"\n')!
	write(&root, 'app/target/generated-sources/annotations/Generated.java', 'class Generated {}')!
	mut top := target.top.clone()
	top.env['JAVA_HOME'] = os.join_path(root, 'jdk')
	with_jdk := SingleFileTarget{ ...target, top: top, java_version: u32(8) }
	cp := ''
	javac := find_javac(&with_jdk.top.env)
	step := javac_step(&with_jdk, &file, &cp, &javac)!
	assert '-cp' !in step.args
	assert argument(&step, '-source') == '1.8'
	assert argument(&step, '-target') == '1.8'
	assert '--release' !in step.args
	assert argument(&step, '-sourcepath').contains('generated-sources')
}

$if !windows {
	const maven_wrapper_prefix = r'#!/bin/sh
pl=.
for arg do
  if [ "${select_next:-}" = yes ]; then
    pl="$arg"
    select_next=
  fi
  case "$arg" in
    -pl) select_next=yes ;;
    -Dmdep.outputFile=*) probe="${arg#*=}" ;;
  esac
done
'

	fn maven_wrapper(root &string, script string) !BuildModel {
		write(root, 'mvnw', maven_wrapper_prefix + script)!
		os.chmod(os.join_path(*root, 'mvnw'), 0o755)!
		return load_fixture(root)
	}

	fn mark_app_packaging_pom(root &string) ! {
		pom := read(root, 'app/pom.xml')!
		write(root, 'app/pom.xml', pom.replace('<artifactId>app</artifactId>',
			'<artifactId>app</artifactId><packaging>pom</packaging>'))!
	}

	fn read(root &string, file string) !string {
		return os.read_file(os.join_path(*root, file))
	}

	fn test_pom_launch_resolves_dependencies_without_compiling_for_no_build() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		mark_app_packaging_pom(&root)!
		model := maven_wrapper(&root, r'
printf "%s\n" "$@" > args.txt
mkdir -p app/target
printf "%s" /repo/runtime.jar > "app/$probe"
')!
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		app := os.join_path(root, 'app')
		cache := os.join_path(root, 'cache')
		cp := module_classpath_without_build(&root, &model, &app, false, &cache, &cancel)!
		assert cp.split(':') == [os.join_path(root, 'lib/target/classes'),
			os.join_path(root, 'shared/target/classes'), '/repo/runtime.jar']
		args := read(&root, 'args.txt')!.split_into_lines()
		assert 'compile' !in args && 'test-compile' !in args && 'package' !in args
		assert '-Dmdep.includeScope=runtime' in args
		assert !os.exists(cache.clone())
		module_classpath(&root, &model, &app, false, none, &cache, &cancel)!
		assert 'compile' in read(&root, 'args.txt')!.split_into_lines()
	}

	fn test_no_build_keeps_the_last_launch_classpath_after_a_pom_change() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		mark_app_packaging_pom(&root)!
		model := maven_wrapper(&root, r'
echo called >> calls.txt
mkdir -p app/target repo
touch repo/runtime.jar repo/runtime-v2.jar
if grep -q changed app/pom.xml; then
  printf "%s" "$PWD/repo/runtime-v2.jar" > "app/$probe"
else
  printf "%s" "$PWD/repo/runtime.jar" > "app/$probe"
fi
')!
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		app := os.join_path(root, 'app')
		cache := os.join_path(root, 'cache')
		first := module_classpath(&root, &model, &app, false, none, &cache, &cancel)!
		assert first.ends_with('repo/runtime.jar')
		pom := read(&root, 'app/pom.xml')!
		write(&root, 'app/pom.xml', pom.replace('</project>', '<description>changed</description></project>'))!
		assert module_classpath_without_build(&root, &model, &app, false, &cache, &cancel)! == first
		assert read(&root, 'calls.txt')!.split_into_lines().len == 1
		assert module_classpath(&root, &model, &app, false, none, &cache, &cancel)!.ends_with('repo/runtime-v2.jar')
	}

	fn test_maven_probe_and_cache_use_the_project_environment() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		mark_app_packaging_pom(&root)!
		model := maven_wrapper(&root, r'
set -u
printf x >> calls.txt
mkdir -p app/target repo
jar="$PWD/repo/$OPENIDEA_PROBE_CLASSPATH.jar"
: > "$jar"
printf "%s" "$jar" > "app/$probe"
')!
		defer { childprocess.set_project_env(&root, []childprocess.Change{}) }
		app := os.join_path(root, 'app')
		cache := os.join_path(root, 'cache')
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		for value in ['before', 'after'] {
			childprocess.set_project_env(&root, [childprocess.Change{
				name: 'OPENIDEA_PROBE_CLASSPATH'
				value: ?string(value.clone())
			}])
			cp := module_classpath(&root, &model, &app, false, none, &cache, &cancel)!
			assert cp.ends_with('/repo/${value}.jar')
			assert module_classpath(&root, &model, &app, false, none, &cache, &cancel)! == cp
		}
		assert read(&root, 'calls.txt')! == 'xx'
	}

	fn test_classpath_probe_writes_one_file_per_module_and_reads_the_compiled_one() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		model := maven_wrapper(&root, r'
printf "%s\n" "$@" > args.txt
mkdir -p "$pl/target"
printf "%s" /repo/a.jar:/repo/b.jar > "$pl/$probe"
')!
		file := os.join_path(root, main_source)
		target := single_file_target(&root, &model, &file)!
		assert target.top.command.ends_with('mvnw')
		assert target.pl == 'app'
		os.mkdir_all(os.join_path(root, 'lib/target/test-classes'))!
		first := single_file_classpath(&root, &model, &target)!
		lib := os.join_path(root, 'lib/target/classes')
		lib_tests := os.join_path(root, 'lib/target/test-classes')
		assert first.starts_with(lib)
		assert lib_tests !in first.split(':')
		app := os.join_path(root, 'app/target/classes')
		os.mkdir_all(app.clone())!
		next := single_file_classpath(&root, &model, &target)!
		assert next.starts_with('${app}:${lib}:')
		assert next.ends_with('/repo/a.jar:/repo/b.jar')
		args := read(&root, 'args.txt')!.split_into_lines()
		assert 'compile' !in args && 'package' !in args
		assert '-Dmdep.includeScope=compile' in args
		assert ['-pl', 'app', '-am'].all(it in args)
		test_file := os.join_path(root, test_source)
		test_target := single_file_target(&root, &model, &test_file)!
		os.mkdir_all(test_target.out_dir.clone())!
		paths := single_file_classpath(&root, &model, &test_target)!.split(':')
		assert paths[0] == test_target.out_dir
		assert paths[1] == app
		assert lib_tests !in paths
		assert '-Dmdep.includeScope=test' in read(&root, 'args.txt')!.split_into_lines()
		plan := compile_file_plan(&root, &model, &file)!
		assert plan.system == .maven
		assert plan.title == 'Compile Main.java'
		assert argument(&plan.steps[0], '-cp') == next
	}

	fn probe_source(root string, model BuildModel, relative string) string {
		file := os.join_path(root, relative)
		target := single_file_target(&root, &model, &file) or { panic(err) }
		return single_file_classpath(&root, &model, &target) or { panic(err) }
	}

	fn test_overlapping_probes_capture_only_their_own_scope() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		model := maven_wrapper(&root, r'
for arg do
  case "$arg" in -Dmdep.includeScope=*) scope="${arg#*=}" ;; esac
done
mkdir -p "$pl/target"
printf "/repo/%s.jar" "$scope" > "$pl/$probe"
touch "ready-$scope"
attempt=0
while [ ! -f ready-compile ] || [ ! -f ready-test ]; do
  [ "$attempt" -lt 100 ] || exit 1
  attempt=$((attempt + 1))
  sleep 0.02
done
')!
		other := load_fixture(&root)
		main := spawn probe_source(root.clone(), model, main_source)
		tests := spawn probe_source(root.clone(), other, test_source)
		assert main.wait().ends_with('/repo/compile.jar')
		assert tests.wait().ends_with('/repo/test.jar')
		for entry in os.ls(os.join_path(root, 'app/target'))! {
			assert !entry.starts_with('ide-compile-cp.txt.')
		}
	}

	fn test_launch_module_classpath_uses_the_matching_dependency_scope() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		model := maven_wrapper(&root, r'
printf "%s\n" "$@" > args.txt
mkdir -p "$pl/target"
printf "%s" /repo/runtime.jar:/repo/fixture-tests.jar:/repo/fixture/target/test-classes > "$pl/$probe"
')!
		for dir in ['app/target/classes', 'app/target/test-classes', 'lib/target/test-classes',
			'shared/target/test-classes'] {
			os.mkdir_all(os.join_path(root, dir))!
		}
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		app := os.join_path(root, 'app')
		cache := os.join_path(root, 'cache')
		runtime := module_classpath(&root, &model, &app, false, none, &cache, &cancel)!.split(':')
		args := read(&root, 'args.txt')!.split_into_lines()
		assert 'compile' in args && 'package' !in args && '-Dmdep.includeScope=runtime' in args
		tests := module_classpath(&root, &model, &app, true, none, &cache, &cancel)!.split(':')
		assert '-Dmdep.includeScope=test' in read(&root, 'args.txt')!.split_into_lines()
		assert tests[0] == os.join_path(root, 'app/target/test-classes')
		assert tests[1..] == runtime
		assert runtime == [os.join_path(root, 'app/target/classes'),
			os.join_path(root, 'lib/target/classes'), os.join_path(root, 'shared/target/classes'),
			'/repo/runtime.jar', '/repo/fixture-tests.jar', '/repo/fixture/target/test-classes']
	}

	fn test_launch_modules_share_one_classpath_probe() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		write(&root, 'lib/src/main/java/demo/Lib.java', 'class Lib {}')!
		model := maven_wrapper(&root, r'
echo "$@" >> calls.txt
case "$pl" in *lib*) if [ -f lib/broken ]; then echo "library probe failed"; exit 1; fi ;; esac
for m in $(echo "$pl" | tr "," " "); do
  mkdir -p "$m/target" repo
  touch "repo/$m.jar"
  printf "%s" "$PWD/repo/$m.jar" > "$m/$probe"
done
')!
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		cache := os.join_path(root, 'cache')
		app := os.join_path(root, 'app')
		lib := os.join_path(root, 'lib')
		modules := [app.clone(), lib.clone(), app.clone()]
		first := module_classpaths(&root, &model, &modules, false, none, &cache, &cancel)!
		assert first.ends_with('/repo/app.jar') && !first.contains('/repo/lib.jar')
		calls := read(&root, 'calls.txt')!
		assert calls.split_into_lines().len == 1
		assert calls.contains('-pl app,lib -am compile')
		assert module_classpath(&root, &model, &lib, false, none, &cache, &cancel)!.ends_with('/repo/lib.jar')
		assert read(&root, 'calls.txt')! == calls
		write(&root, 'lib/src/main/java/demo/Lib.java', 'class Lib { int changed; }')!
		write(&root, 'lib/broken', '')!
		assert module_classpaths(&root, &model, &modules, false, none, &cache, &cancel)! == first
		assert read(&root, 'calls.txt')!.split_into_lines().len == 3
		module_classpath(&root, &model, &lib, false, none, &cache, &cancel) or {
			assert err.msg().contains('library probe failed')
			return
		}
		assert false, 'expected the primary probe to fail'
	}

	fn fixture_jdk(model &BuildModel, home &string) !BuildModel {
		mut resolved := model.maven or { return error('missing Maven model') }
		resolved = resolved.clone()
		for mut project in resolved.projects {
			project.env['JAVA_HOME'] = home.clone()
		}
		return BuildModel{ maven: resolved }
	}

	fn test_launch_classpath_cache_follows_the_runner_jdk_and_format() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		fixture(&root)!
		model := maven_wrapper(&root, r'
printf x >> calls.txt
mkdir -p "$pl/target/classes" "$JAVA_HOME/classpath"
: > "$JAVA_HOME/classpath/jdk.jar"
printf "%s/classpath/jdk.jar:%s/%s/target/classes:%s/empty/target/classes" "$JAVA_HOME" "$PWD" "$pl" "$PWD" > "$pl/$probe"
')!
		for version in ['21', '8'] {
			write(&root, 'jdk${version}/release', 'JAVA_VERSION="${version}"\n')!
			write(&root, 'jdk${version}/bin/java', '')!
		}
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		cache := os.join_path(root, 'classpath-cache')
		app := os.join_path(root, 'app')
		jdk21 := os.join_path(root, 'jdk21')
		modern := fixture_jdk(&model, &jdk21)!
		first := module_classpath(&root, &modern, &app, false, none, &cache, &cancel)!
		assert first.contains('/jdk21/classpath/jdk.jar') && !first.contains('/jdk8/')
		assert module_classpath(&root, &modern, &app, false, none, &cache, &cancel)! == first
		assert read(&root, 'calls.txt')! == 'x'
		path := classpath_cache_path(&root, &cache, &app, false) or { return error('missing cache path') }
		payload := os.read_file(path.clone())!
		record := json2.decode[CachedClasspath](payload)!
		assert record.digest != ''
		test_output := os.join_path(root, 'lib/target/test-classes')
		os.mkdir_all(test_output.clone())!
		polluted := first + ':' + test_output
		mut calls := 'x'
		for version in ['', '0', '4294967295'] {
			field := if version == '' { '' } else { '"version":${version},' }
			stale := '{${field}"digest":${json2.encode(record.digest)},"classpath":${json2.encode(polluted)}}'
			os.write_file(path.clone(), stale)!
			assert module_classpath(&root, &modern, &app, false, none, &cache, &cancel)! == first
			calls += 'x'
			assert read(&root, 'calls.txt')! == calls
			assert module_classpath(&root, &modern, &app, false, none, &cache, &cancel)! == first
			assert read(&root, 'calls.txt')! == calls
		}
		jdk8 := os.join_path(root, 'jdk8')
		legacy := fixture_jdk(&model, &jdk8)!
		switched := module_classpath(&root, &legacy, &app, false, none, &cache, &cancel)!
		assert switched.contains('/jdk8/classpath/jdk.jar') && !switched.contains('/jdk21/')
		assert read(&root, 'calls.txt')! == calls + 'x'
	}

	fn test_gradle_single_file_compiles_with_source_set_classpath_and_siblings() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		write(&root, 'settings.gradle', "include ':lib', ':app'")!
		write(&root, 'lib/build.gradle', "plugins { id 'java' }")!
		write(&root, 'app/build.gradle', "plugins { id 'java' }")!
		write(&root, main_source, 'package demo; class Main {}')!
		write(&root, test_source, 'package demo; class MainTest {}')!
		os.mkdir_all(os.join_path(root, 'lib/build/classes/java/main'))!
		os.mkdir_all(os.join_path(root, 'app/build/classes/java/main'))!
		write(&root, 'gradlew', r'#!/bin/sh
printf "%s\n" "$@" > gradle_args.txt
scope=main
for arg do
  case "$arg" in -Popenidea.scope=*) scope="${arg#*=}" ;; esac
done
printf "@openidea-compile-cp\t{\"outDir\":\"%s/app/build/classes/java/%s\",\"classpath\":[\"%s/deps/guava.jar\"],\"srcDirs\":[\"%s/app/src/%s/java\"],\"release\":17}\n" "$PWD" "$scope" "$PWD" "$PWD" "$scope"
')!
		wrapper := os.join_path(root, 'gradlew')
		os.chmod(wrapper.clone(), 0o755)!
		mut resolved := gradlemodel.load(&root) or { return error('missing Gradle build') }
		defer { gradlemodel.forget_build_dirs(&root) }
		resolved.java_version = u32(11)
		model := BuildModel{ gradle: [GradleModel(resolved)] }
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		cache := os.join_path(root, 'cache')
		main := os.join_path(root, main_source)
		assert has_gradle_file_target(&root, &model, &main)
		main_plan := gradle_compile_file_plan(&root, &model, &main, &cache, &cancel)!
		assert main_plan.system == .gradle
		assert main_plan.title == 'Compile Main.java'
		step := &main_plan.steps[0]
		args := read(&root, 'gradle_args.txt')!.split_into_lines()
		assert '-Popenidea.target=:app' in args && '-Popenidea.scope=main' in args
		assert argument(step, '-cp').split(':') == [
			os.join_path(root, 'app/build/classes/java/main'),
			os.join_path(root, 'lib/build/classes/java/main'),
			os.join_path(root, 'deps/guava.jar'),
		]
		assert argument(step, '--release') == '17'
		assert '-implicit:none' in step.args
		tests := os.join_path(root, test_source)
		test_plan := gradle_compile_file_plan(&root, &model, &tests, &cache, &cancel)!
		assert test_plan.title == 'Compile MainTest.java'
		assert '-Popenidea.scope=test' in read(&root, 'gradle_args.txt')!.split_into_lines()
		assert argument(&test_plan.steps[0], '-d') == os.join_path(root, 'app/build/classes/java/test')
	}
}
