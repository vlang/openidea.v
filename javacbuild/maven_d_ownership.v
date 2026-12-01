module javacbuild

import maven
import os
import rand

const cp_file = 'target/ide-compile-cp.txt'

pub fn single_file_classpath(root &string, model &BuildModel, target &SingleFileTarget) !string {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return single_file_classpath_cancellable(root, model, target, &cancel)
}

fn single_file_classpath_cancellable(root &string, model &BuildModel, target &SingleFileTarget, cancel &CancellationToken) !string {
	return classpath(root, model, target, if target.test { 'test' } else { 'compile' }, false, cancel)
}

pub fn compile_file_plan(root &string, model &BuildModel, file &string) !BuildPlan {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return compile_file_plan_cancellable(root, model, file, &cancel)
}

pub fn compile_file_plan_cancellable(root &string, model &BuildModel, file &string, cancel &CancellationToken) !BuildPlan {
	target := single_file_target(root, model, file)!
	cp := single_file_classpath_cancellable(root, model, &target, cancel)!
	javac := find_javac(&target.top.env)
	step := javac_step(&target, file, &cp, &javac)!
	return BuildPlan{
		system: .maven
		title:  'Compile ${os.base(*file)}'
		steps:  [step]
	}
}

fn classpath(root &string, model &BuildModel, target &SingleFileTarget, scope &string, compile_first bool, cancel &CancellationToken) !string {
	targets := [target]
	paths := classpaths(root, model, &targets, scope, compile_first, cancel)!
	return paths[0].clone()
}

fn maven_probe_args(top &maven.MavenProject, selectors &[]string, output &string, scope &string, compile_first bool) []string {
	mut args := ['-B', '-Dstyle.color=never', maven.local_repo_tracking_arg]
	args << top.options.clone()
	if '' !in *selectors {
		mut unique := []string{}
		for selection in selectors.sorted() {
			if unique.len == 0 || unique.last() != *selection {
				unique << selection.clone()
			}
		}
		args << ['-pl', unique.join(','), '-am']
	}
	if compile_first {
		args << 'compile'
	}
	goal_name := 'dependency:build-classpath'
	goal := maven.plugin_goal(&goal_name, maven.local_repository_for(&top.options))
	args << [goal, '-Dmdep.outputFile=${*output}', '-Dmdep.includeScope=${*scope}', '-q']
	return args
}

// A relative output name makes Maven write one file per module. A unique name
// keeps parallel probes from reading each other's results.
fn remove_probe_files(root &string, model &BuildModel, top &maven.MavenProject, output &string) {
	if resolved := model.maven {
		if index := reactor_root(&resolved, &top.dir) {
			for member in reactor_projects(&resolved, index) {
				dir := child_path(root, &resolved.projects[member].dir)
				os.rm(os.join_path(dir, *output)) or {}
			}
		}
	}
}

fn classpaths(root &string, model &BuildModel, targets &[]&SingleFileTarget, scope &string, compile_first bool, cancel &CancellationToken) ![]string {
	check_cancelled(cancel)!
	if targets.len == 0 {
		return problem(.invalid, 'no Maven launch module selected')
	}
	top := &targets[0].top
	cwd := child_path(root, &top.dir)
	mut selectors := []string{cap: targets.len}
	for target in targets {
		selectors << target.pl.clone()
	}
	output := cp_file + '.' + rand.uuid_v4()
	args := maven_probe_args(top, &selectors, &output, scope, compile_first)
	defer { remove_probe_files(root, model, top, &output) }
	run_probe(&top.command, &args, &cwd, &top.env, cancel)!
	mut paths := []string{cap: targets.len}
	for target in targets {
		check_cancelled(cancel)!
		path := target_classpath(root, model, target, &output)!
		paths << path
	}
	return paths
}

fn target_classpath(root &string, model &BuildModel, target &SingleFileTarget, output &string) !string {
	mut entries := []string{}
	if target.test {
		append_directory(&target.module, 'target/test-classes', mut entries)
	}
	append_directory(&target.module, 'target/classes', mut entries)
	if resolved := model.maven {
		for index in launch_project_indices(root, &resolved, target) {
			dir := child_path(root, &resolved.projects[index].dir)
			if dir != target.module {
				append_directory(&dir, 'target/classes', mut entries)
			}
		}
	}
	path := os.join_path(target.module, *output)
	content := os.read_file(path.clone()) or {
		return problem(.internal, 'cannot resolve the compile classpath: ${path} (${err})')
	}
	for entry in content.split_any(classpath_separator() + '\r\n') {
		entries << entry.trim_space()
	}
	return join_classpath(&entries)
}

fn append_directory(root &string, relative string, mut entries []string) {
	path := os.join_path(*root, relative)
	if os.is_dir(path) {
		entries << path.clone()
	}
}
