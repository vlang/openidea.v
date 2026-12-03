module javacompile

import maven
import os

pub fn has_non_java_sources(module_dir &string) bool {
	src := os.join_path(*module_dir, 'src')
	return walk_non_java(&src, 12)
}

fn walk_non_java(dir &string, depth u32) bool {
	for entry in os.ls(*dir) or { return false } {
		path := os.join_path(*dir, entry)
		if os.is_dir(path) {
			if depth > 0 && walk_non_java(&path, depth - 1) { return true }
		} else if os.file_ext(path) in ['.kt', '.groovy', '.scala'] {
			return true
		}
	}
	return false
}

fn reactor_projects(model &maven.MavenModel, top int) []int {
	mut projects := []int{}
	mut pending := [top]
	mut seen := map[string]bool{}
	for pending.len > 0 {
		i := pending.pop()
		p := &model.projects[i]
		if p.pom in seen { continue }
		seen[p.pom.clone()] = true
		projects << i
		for j in 0 .. model.projects.len { if model.projects[j].pom in p.modules { pending << j } }
	}
	return projects
}

pub fn maven_build_step(program &string, args &[]string, cwd &string) BuildStep {
	return new_step(program, args, cwd, .maven)
}

pub fn gradle_build_step(program &string, args &[]string, cwd &string) BuildStep {
	return new_step(program, args, cwd, .gradle)
}

// Stable model indices retain Rust's borrowed project identity without a
// returned reference to a temporary Option extraction.
pub fn maven_reactor_dir(model &maven.MavenModel, module_dir &string) ?int {
	return maven_reactor(model, module_dir)
}

pub fn reactor_projects_of(model &maven.MavenModel, top int) []int {
	return reactor_projects(model, top)
}

fn maven_reactor(model &maven.MavenModel, module_dir &string) ?int {
	for i in 0 .. model.projects.len {
		if model.projects[i].aggregated { continue }
		for j in reactor_projects(model, i) { if model.projects[j].dir == *module_dir { return i } }
	}
	return none
}

fn maven_launch_projects(root &string, model &maven.MavenModel, module_dir &string, test bool) []int {
	rel := rel_str(root, module_dir)
	top := maven_reactor(model, &rel) or { return []int{} }
	reactor := reactor_projects(model, top)
	mut start := -1
	for i in reactor {
		if model.projects[i].dir == rel {
			start = i
			break
		}
	}
	if start < 0 { return []int{} }
	mut pending := [start]
	mut seen := map[string]bool{}
	mut projects := []int{}
	for pending.len > 0 {
		i := pending.pop()
		p := &model.projects[i]
		if p.pom in seen { continue }
		seen[p.pom.clone()] = true
		projects << i
		for dep in p.dependencies {
			if !dep.resolved() || (dep.scope == 'test' && (!test || p.pom != model.projects[start].pom)) {
				continue
			}
			for j in reactor {
				upstream := &model.projects[j]
				if upstream.group_id != dep.group_id || upstream.artifact_id != dep.artifact_id {
					continue
				}
				if version := dep.version {
					if version != upstream.version { continue }
				}
				pending << j
				break
			}
		}
	}
	return projects
}

pub fn launch_has_non_java_sources(root &string, model &BuildModel, module_dir &string, test bool) bool {
	if m := model.maven {
		projects := maven_launch_projects(root, &m, module_dir, test)
		if projects.len > 0 {
			for i in projects {
				path := subdir(root, &m.projects[i].dir)
				if has_non_java_sources(&path) { return true }
			}
			return false
		}
	}
	return has_non_java_sources(module_dir)
}

fn launch_plan(root &string, model &BuildModel, module_dir &string, test bool, kind BuildKind, cancel &CancellationToken) !BuildPlan {
	mut value := plan(root, model, kind, module_dir.clone(), []CMakeProfile{}, none, cancel) or { return err }
	if value.system == .maven && !test {
		for mut step in value.steps {
			if step.args.len > 0 { step.args[step.args.len - 1] = 'compile' }
		}
	}
	return value
}

pub fn launch_reactor(root &string, model &BuildModel, module_dir &string) ?string {
	if m := model.maven {
		rel := rel_str(root, module_dir)
		i := maven_reactor(&m, &rel) or { return none }
		return m.projects[i].dir.clone()
	}
	return none
}

fn merged_launch_plan(root &string, model &BuildModel, modules &[]string, test bool, kind BuildKind, cancel &CancellationToken) !BuildPlan {
	if modules.len == 0 { return failure(.invalid, 'launch modules must not be empty') }
	mut value := launch_plan(root, model, modules[0], test, kind, cancel) or { return err }
	if value.system != .maven || modules.len == 1 { return value }
	mut selection := []string{}
	for module_dir in modules {
		one := launch_plan(root, model, module_dir, test, kind, cancel) or { return err }
		if one.steps.len != 1 || value.steps.len == 0 || one.steps[0].cwd != value.steps[0].cwd {
			return failure(.invalid, 'launch modules belong to different Maven reactors')
		}
		i := one.steps[0].args.index('-pl')
		if i < 0 { return one }
		selected := one.steps[0].args[i + 1].clone()
		if selected !in selection { selection << selected }
	}
	selection.sort()
	i := value.steps[0].args.index('-pl')
	if i >= 0 { value.steps[0].args[i + 1] = selection.join(',') }
	return value
}

pub fn build_for_launch(root &string, model &BuildModel, module_dir &string, test bool, kind BuildKind, cancel &CancellationToken, factory &ParserFactory, process_factory &ProcessFactory, mut events EventSink) !LaunchBuild {
	mut built := build_for_launches(root, model, &[module_dir.clone()], test, kind, cancel, factory, process_factory, mut events) or { return err }
	return built.pop()
}

pub fn build_for_launches(root &string, model &BuildModel, modules &[]string, test bool, kind BuildKind, cancel &CancellationToken, factory &ParserFactory, process_factory &ProcessFactory, mut events EventSink) ![]LaunchBuild {
	value := merged_launch_plan(root, model, modules, test, kind, cancel) or { return err }
	result := run(root, &value, cancel, factory, process_factory, mut events) or { return err }
	mut failed := ?string(none)
	if !result.success {
		mut errors := []string{}
		for message in result.messages {
			if message.severity != .error { continue }
			mut text := message.text.clone()
			if p := message.path {
				if r := message.range { text = '${p}:${r.start.line + 1}: ${message.text}' }
			}
			errors << text
			if errors.len == 5 { break }
		}
		failed = 'Build failed:\n${errors.join('\n')}'
	}
	mut built := []LaunchBuild{}
	for module_dir in modules {
		mut dirs := []string{}
		if value.system == .maven {
			if m := model.maven {
				for dir in maven_launch_output_dirs(root, &m, module_dir, test) {
					if os.is_dir(dir) { dirs << dir.clone() }
				}
			} else {
				dirs = launch_class_dirs(value.system, module_dir, test)
			}
		} else {
			dirs = launch_class_dirs(value.system, module_dir, test)
		}
		failure_copy := if f := failed { ?string(f.clone()) } else { ?string(none) }
		built << LaunchBuild{ class_dirs: dirs, failure: failure_copy }
	}
	return built
}

pub fn maven_launch_output_dirs(root &string, model &maven.MavenModel, module_dir &string, test bool) []string {
	mut dirs := []string{}
	for i in maven_launch_projects(root, model, module_dir, test) {
		dir := subdir(root, &model.projects[i].dir)
		dirs << maven_output_dirs(&dir, test && dir == *module_dir)
	}
	return dirs
}

fn has_sources(dir &string, depth u32) bool {
	for entry in os.ls(*dir) or { return false } {
		p := os.join_path(*dir, entry)
		if os.is_dir(p) {
			if depth > 0 && has_sources(&p, depth - 1) { return true }
		} else if os.base(p) != 'package-info.java' && os.file_ext(p) in ['.java', '.kt', '.groovy',
			'.scala'] {
			return true
		}
	}
	return false
}

fn compiles(dir &string, set &string) bool {
	for lang in ['java', 'kotlin', 'groovy', 'scala'] {
		path := os.join_path(*dir, 'src', *set, lang)
		if has_sources(&path, 32) { return true }
	}
	return false
}

pub fn launch_required_class_dirs(root &string, model &BuildModel, module_dir &string, test bool) []string {
	mut dirs := []string{}
	if m := model.maven {
		for i in maven_launch_projects(root, &m, module_dir, test) {
			dir := subdir(root, &m.projects[i].dir)
			if test && dir == *module_dir && compiles(&dir, &test_set) {
				dirs << subdir(&dir, &test_classes)
			}
			if compiles(&dir, &main_set) { dirs << subdir(&dir, &main_classes) }
		}
	}
	return dirs
}

fn maven_output_dirs(module_dir &string, test bool) []string {
	mut dirs := []string{}
	if test { dirs << subdir(module_dir, &test_classes) }
	dirs << subdir(module_dir, &main_classes)
	return dirs
}

pub fn launch_class_dirs(system BuildSystem, module_dir &string, test bool) []string {
	mut dirs := []string{}
	if system == .gradle {
		sets := if test { ['test', 'main'] } else { ['main'] }
		for set in sets {
			for d in ['classes/kotlin', 'classes/groovy', 'classes/scala', 'classes/java', 'resources'] {
				relative := 'build/${d}/${set}'
				dirs << subdir(module_dir, &relative)
			}
		}
	} else if system == .maven {
		dirs = maven_output_dirs(module_dir, test)
	}
	mut existing := []string{}
	for dir in dirs { if os.is_dir(dir) { existing << dir.clone() } }
	return existing
}

const test_set = 'test'

const main_set = 'main'

const test_classes = 'target/test-classes'

const main_classes = 'target/classes'
