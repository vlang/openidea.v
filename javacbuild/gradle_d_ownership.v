module javacbuild

import os
import x.json2

const gradle_compile_cp_init_script = $embed_file('assets/gradle-compile-cp.init.gradle').to_string()

struct GradleTarget {
	build  int
	module int
	dir    string
}

struct GradleCompileCp {
	out_dir   ?string @[json: 'outDir']
	classpath []string
	src_dirs  []string @[json: 'srcDirs']
	release   ?u32
}

fn path_depth(path &string) int {
	mut count := 0
	for part in path.split(os.path_separator) {
		if part != '' {
			count++
		}
	}
	return count
}

fn gradle_for_file(root &string, model &BuildModel, file &string) ?GradleTarget {
	absolute := os.norm_path(*file)
	mut best := GradleTarget{ build: -1 }
	mut module_depth := -1
	mut build_depth := -1
	for i in 0 .. model.gradle.len {
		build := &model.gradle[i]
		build_dir := os.norm_path(child_path(root, &build.dir))
		build_size := path_depth(&build_dir)
		for j in 0 .. build.projects.len {
			dir := os.norm_path(child_path(root, &build.projects[j].dir))
			if relative_under(&dir, &absolute) == none {
				continue
			}
			size := path_depth(&dir)
			if size > module_depth || (size == module_depth && build_size >= build_depth) {
				best = GradleTarget{ build: i, module: j, dir: dir.clone() }
				module_depth = size
				build_depth = build_size
			}
		}
	}
	if best.build < 0 {
		return none
	}
	return best
}

pub fn has_gradle_file_target(root &string, model &BuildModel, file &string) bool {
	return gradle_for_file(root, model, file) != none
}

pub fn gradle_compile_file_plan(root &string, model &BuildModel, file &string, cache &string, cancel &CancellationToken) !BuildPlan {
	name := is_java_file(file)!
	target := gradle_for_file(root, model, file) or {
		return problem(.not_found, 'no linked Gradle project found for file')
	}
	gradle := &model.gradle[target.build]
	project := &gradle.projects[target.module]
	relative := rel_str(&target.dir, file)
	test := is_test_source(&relative)
	scope := if test { 'test' } else { 'main' }
	script := os.join_path(*cache, 'gradle-compile-cp.init.gradle')
	write_atomic(&script, &gradle_compile_cp_init_script)!
	args := ['--console=plain', '-q', '-Dorg.gradle.configuration-cache=false', '--init-script',
		script.clone(), '-Popenidea.target=${project.path}', '-Popenidea.scope=${scope}', 'help']
	cwd := child_path(root, &gradle.dir)
	report := run_probe(&gradle.command, &args, &cwd, &gradle.env, cancel)!
	payload := report.reported or {
		return problem(.internal, "cannot resolve the compile classpath: Gradle did not report source set '${scope}' for ${project.path}")
	}
	cp := json2.decode[GradleCompileCp](payload) or {
		return problem(.internal, 'cannot parse Gradle compile classpath: ${err}')
	}
	reported_output := cp.out_dir or { '' }
	output := if reported_output.trim_space() == '' {
		os.join_path(target.dir, 'build/classes/java', scope)
	} else {
		reported_output.clone()
	}
	class_path := gradle_classpath(root, gradle, &target.dir, &output, &cp.classpath, test)
	sources := gradle_sources(&target.dir, &cp.src_dirs, test)
	javac := find_javac(&gradle.env)
	level := if release := cp.release { ?u32(release) } else { gradle.java_version }
	release := release_args(level, java_home_major(&gradle.env))
	step := build_javac_step(&javac, &target.dir, &output, &class_path, &sources, release, file, &gradle.env)!
	return BuildPlan{ system: .gradle, title: 'Compile ${name}', steps: [step] }
}

fn gradle_classpath(root &string, gradle &GradleModel, module_path &string, output &string, dependencies &[]string, test bool) string {
	mut entries := []string{}
	if os.is_dir(*output) {
		entries << output.clone()
	}
	if test {
		append_directory(module_path, 'build/classes/java/main', mut entries)
	}
	for sibling in gradle.projects {
		dir := child_path(root, &sibling.dir)
		if dir != *module_path {
			append_directory(&dir, 'build/classes/java/main', mut entries)
		}
	}
	entries << dependencies.clone()
	return join_classpath(&entries)
}

fn gradle_sources(module_path &string, reported &[]string, test bool) []string {
	mut sources := []string{}
	for path in reported {
		if os.is_dir(*path) {
			sources << path.clone()
		}
	}
	if sources.len == 0 {
		if test {
			append_directory(module_path, 'src/test/java', mut sources)
		}
		append_directory(module_path, 'src/main/java', mut sources)
	}
	return sources
}
