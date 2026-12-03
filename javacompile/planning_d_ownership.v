module javacompile

import encoding.utf8
import gradlemodel
import maven
import os
import runtime
import x.json2

fn has(dir &string, names []string) bool {
	for name in names { if os.is_file(os.join_path(*dir, name)) { return true } }
	return false
}

// Native equivalent of the imported BuildModel::gradle_for_module. A directly
// linked, deeper build wins over a composite which also reports the module.
fn gradle_for_module(root &string, model &BuildModel, module_dir &string) ?int {
	module_path := subdir(root, module_dir)
	mut best := -1
	mut depth := -1
	for i in 0 .. model.gradle.len {
		g := &model.gradle[i]
		mut found := false
		for p in g.projects {
			if subdir(root, &p.dir) == module_path {
				found = true
				break
			}
		}
		if !found { continue }
		dir := subdir(root, &g.dir)
		d := if path_under(&module_path, &dir) { path_depth(&dir) } else { 0 }
		if d > depth {
			best = i
			depth = d
		}
	}
	if best < 0 { return none }
	return best
}

fn detect_dir(dir &string, model &BuildModel, root &string) ?BuildSystem {
	rel := rel_str(root, dir)
	if m := model.maven {
		for p in m.projects { if p.dir == rel { return .maven } }
	}
	if has(dir, ['pom.xml']) { return .maven }
	if gradle_for_module(root, model, dir) != none || has(dir, ['build.gradle', 'build.gradle.kts',
		'settings.gradle', 'settings.gradle.kts']) {
		return .gradle
	}
	if dotnet_target(dir) != none { return .dotnet }
	if has(dir, ['Cargo.toml']) { return .cargo }
	if has(dir, ['go.mod', 'go.work']) { return .go }
	if has(dir, ['tsconfig.json', 'package.json']) { return .typescript }
	if has(dir, ['CMakeLists.txt']) { return .cmake }
	return none
}

pub fn plan(root &string, model &BuildModel, kind BuildKind, file ?string, cmake []CMakeProfile, cache ?string, cancel &CancellationToken) !BuildPlan {
	imports := MissingMavenNarrowing{}
	return plan_with(root, model, kind, file, &cmake, cache, cancel, &imports)
}

pub fn plan_with(root &string, model &BuildModel, kind BuildKind, file ?string, cmake &[]CMakeProfile, cache ?string, cancel &CancellationToken, narrowing &MavenNarrowing) !BuildPlan {
	root_name := path_file_name(root)
	project_name := if root_name == '' { 'project' } else { root_name.clone() }
	has_file := file != none
	file_path := file or { '' }
	mut has_module := false
	mut dir := root.clone()
	if has_file {
		f := file_path.clone()
		mut scope := root.clone()
		mut depth := -1
		if m := model.maven {
			for p in m.projects {
				linked := normalize_path(subdir(root, &p.dir))
				d := path_depth(&linked)
				if path_under(&f, &linked) && d > depth {
					scope = linked.clone()
					depth = d
				}
			}
		}
		for g in model.gradle {
			mut dirs := [subdir(root, &g.dir)]
			for p in g.projects { dirs << subdir(root, &p.dir) }
			for original in dirs {
				linked := normalize(&original)
				d := path_depth(&linked)
				if path_under(&f, &linked) && d > depth {
					scope = linked.clone()
					depth = d
				}
			}
		}
		for d in ancestors_within(&scope, &f) {
			if detect_dir(&d, model, root) != none {
				dir = d.clone()
				has_module = true
				break
			}
		}
		if !has_module { return failure(.not_found, '${f} is not in a module') }
	}
	direct := detect_dir(&dir, model, root)
	has_gradle := model.gradle.len > 0
	has_maven := if m := model.maven { m.projects.len > 0 } else { false }
	system := direct or {
		if has_gradle {
			BuildSystem.gradle
		} else if has_maven {
			BuildSystem.maven
		} else {
			return failure(.not_found, 'no supported build system (Maven, Gradle, .NET, Cargo, Go, TypeScript, CMake) found')
		}
	}
	title := if has_module && dir != *root {
		"${project_name}: build module '${path_file_name(&dir)}'"
	} else {
		project_name.clone()
	}
	go_dir := if system == .go && has_file {
		if os.is_dir(file_path) { file_path.clone() } else { parent_path(&file_path) }
	} else {
		dir.clone()
	}
	mut steps := []BuildStep{}
	if !has_module && direct == none && has_gradle && has_maven {
		steps = gradle_steps(root, model, kind, none) or { return err }
		steps << maven_steps(root, model, kind, none, cache, cancel, narrowing) or { return err }
	} else {
		match system {
			.maven {
				steps = maven_steps(root, model, kind, if has_module {
					?string(dir.clone())
				} else {
					?string(none)
				}, cache, cancel, narrowing) or { return err }
			}
			.gradle {
				steps = gradle_steps(root, model, kind, if has_module {
					?string(dir.clone())
				} else {
					?string(none)
				}) or { return err }
			}
			.cargo { steps = cargo_steps(&dir, kind) }
			.go { steps = go_steps(&go_dir, kind) or { return err } }
			.typescript { steps = ts_steps(&dir, kind) }
			.cmake { steps = cmake_steps(&dir, kind, cmake) }
			.dotnet { steps = dotnet_steps(&dir, kind) or { return err } }
			.javac { return failure(.invalid, 'no build tool to run') }
		}
	}
	return BuildPlan{ system: system, title: title, steps: steps }
}

pub fn (recipe &MavenRecipe) step(p &maven.MavenProject, extra &[]string) BuildStep {
	mut s := BuildStep{ program: p.command.clone(), cwd: subdir(&recipe.root, &p.dir), format: .maven, env: p.env.clone() }
	s.args = ['-B', '-Dstyle.color=never', maven.local_repo_tracking_arg]
	s.args << p.options.clone()
	// Compile builds skip new offline JaCoCo instrumentation; only clean can
	// remove bytecode already instrumented by a previous build.
	if recipe.kind in [.build, .rebuild] { s.args << '-Djacoco.skip=true' }
	s.args << extra.clone()
	s.args << match recipe.kind {
		.build { ['test-compile'] }
		.rebuild { ['clean', 'test-compile'] }
		.artifacts { ['package', '-DskipTests'] }
	}
	return s
}

pub fn maven_steps(root &string, model &BuildModel, kind BuildKind, module_dir ?string, cache ?string, cancel &CancellationToken, narrowing &MavenNarrowing) ![]BuildStep {
	m := if v := model.maven { v.clone() } else { maven.load(root) }
	recipe := MavenRecipe{ root: root.clone(), kind: kind }
	mut tops := []int{}
	for i in 0 .. m.projects.len { if !m.projects[i].aggregated { tops << i } }
	if tops.len == 0 { return failure(.not_found, 'no Maven project found') }
	if module_dir == none {
		if kind == .build {
			if cache_dir := cache {
				narrowed := narrowing.narrowed_maven_steps(&cache_dir, root, &m, &recipe, cancel) or { return err }
				if narrowed.present { return narrowed.steps.clone() }
			}
		}
		mut out := []BuildStep{}
		for i in tops { out << recipe.step(&m.projects[i], &[]string{}) }
		return out
	}
	target := module_dir.clone()
	rel := rel_str(root, &target)
	mut found := false
	for p in m.projects {
		if p.dir == rel {
			found = true
			break
		}
	}
	if !found { return failure(.not_found, 'no linked Maven project found for module') }
	top_index := maven_reactor(&m, &rel) or { return failure(.not_found, 'no linked Maven project found for module') }
	top := &m.projects[top_index]
	top_dir := subdir(root, &top.dir)
	if target == top_dir { return [recipe.step(top, &[]string{})] }
	pl := relative_under(&target, &top_dir) or { rel.clone() }
	return [recipe.step(top, &['-pl', pl.replace('\\', '/'), '-am'])]
}

fn gradle_steps(root &string, model &BuildModel, kind BuildKind, module_dir ?string) ![]BuildStep {
	if module_dir == none && model.gradle.len > 0 {
		mut out := []BuildStep{}
		for g in model.gradle { out << gradle_step(root, &g, kind, none) }
		return out
	}
	dir := module_dir or { return failure(.not_found, 'module does not belong to a linked Gradle build') }
	index := gradle_for_module(root, model, &dir) or { return failure(.not_found, 'module does not belong to a linked Gradle build') }
	return gradle_step(root, &model.gradle[index], kind, dir)
}

fn gradle_step(root &string, g &gradlemodel.GradleModel, kind BuildKind, module_dir ?string) []BuildStep {
	mut prefix := ''
	if d := module_dir {
		rel := rel_str(root, &d)
		for p in g.projects {
			if p.dir == rel {
				if p.path != ':' { prefix = '${p.path}:' }
				break
			}
		}
	}
	mut s := BuildStep{ program: g.command.clone(), args: ['--console=plain'], cwd: subdir(root, &g.dir), env: g.env.clone(), format: .gradle }
	s.args << match kind {
		.build { ['${prefix}classes', '${prefix}testClasses'] }
		.rebuild { ['${prefix}clean', '${prefix}classes', '${prefix}testClasses'] }
		.artifacts { ['${prefix}assemble'] }
	}
	return [s]
}

fn cargo_steps(dir &string, kind BuildKind) []BuildStep {
	mut steps := []BuildStep{}
	if kind == .rebuild {
		steps << new_step(&cargo_program, &['clean', '--manifest-path', 'Cargo.toml'], dir, .cargo)
	}
	mut args := if kind == .artifacts {
		['build', '--release', '--message-format=json']
	} else {
		['build', '--all-targets', '--message-format=json']
	}
	args << ['--manifest-path', 'Cargo.toml']
	steps << new_step(&cargo_program, &args, dir, .cargo)
	return steps
}

fn cmake_steps(dir &string, kind BuildKind, profiles &[]CMakeProfile) []BuildStep {
	mut build_dir := ''
	profile := if profiles.len > 0 { profiles[0].clone() } else { CMakeProfile{} }
	if profiles.len > 0 {
		build_dir = if profile.build_dir.trim_space() != '' {
			profile.build_dir.trim_space()
		} else {
			'cmake-build-${profile.build_type.to_lower()}'
		}
	} else {
		mut configured := []string{}
		for entry in os.ls(*dir) or { []string{} } {
			if os.is_file(os.join_path(*dir, entry, 'CMakeCache.txt')) {
				configured << entry.clone()
			}
		}
		configured.sort()
		build_dir = if configured.len > 0 { configured[0].clone() } else { 'build' }
	}
	mut steps := []BuildStep{}
	if !os.is_file(os.join_path(subdir(dir, &build_dir), 'CMakeCache.txt')) {
		mut s := new_step(&cmake_program, &['-S', '.', '-B', build_dir.clone()], dir, .gcc)
		if profile.generator.trim_space() != '' { s.args << ['-G', profile.generator.clone()] }
		s.args << ['-DCMAKE_BUILD_TYPE=${profile.build_type}', '-DCMAKE_EXPORT_COMPILE_COMMANDS=ON']
		s.args << profile.cmake_args.clone()
		s.env = profile.env.clone()
		steps << s
	}
	mut build := new_step(&cmake_program, &['--build', build_dir.clone(), '--config',
		profile.build_type.clone()], dir, .gcc)
	if kind == .rebuild { build.args << '--clean-first' }
	build.args << profile.build_args.clone()
	append_default_jobs(mut build.args, runtime.nr_cpus())
	build.env = profile.env.clone()
	steps << build
	return steps.clone()
}

fn go_steps(dir &string, kind BuildKind) ![]BuildStep {
	work := os.join_path(*dir, 'go.work')
	if !os.is_file(work) { return go_module_steps(dir, kind) }
	work_file := canonical_path(&work) or { return err }
	modules := read_work_modules(&work) or { return err }
	if modules.len == 0 { return failure(.invalid, 'The Go workspace contains no modules') }
	mut steps := []BuildStep{}
	for name in modules {
		candidate := subdir(dir, &name)
		if !os.is_file(os.join_path(candidate, 'go.mod')) {
			return failure(.not_found, 'Go workspace module has no go.mod: ${candidate}')
		}
		module_dir := canonical_path(&candidate) or { return err }
		mut local := go_module_steps(&module_dir, kind)
		for mut step in local { step.env['GOWORK'] = work_file.clone() }
		steps << local
	}
	return steps
}

// Keep the decoded file in one owning scope: the caller retains only the
// parsed module paths, as in Rust's read_to_string followed by work_modules.
fn read_work_modules(work &string) ![]string {
	text := os.read_file(*work) or { return err }
	if !utf8.validate_str(text.clone()) { return failure(.internal, 'go.work is not valid UTF-8') }
	return work_modules(&text)
}

fn go_module_steps(dir &string, kind BuildKind) []BuildStep {
	mut root := dir.clone()
	for ancestor in ancestors(dir) {
		if os.is_file(os.join_path(ancestor, 'go.mod')) {
			root = ancestor.clone()
			break
		}
	}
	target := if root == *dir { './...' } else { './${rel_str(&root, dir)}/...' }
	mut args := ['build']
	if kind == .rebuild { args << '-a' }
	args << target
	return [new_step(&go_program, &args, &root, .go)]
}

fn has_build_script(dir &string) bool {
	text := os.read_file(os.join_path(*dir, 'package.json')) or { return false }
	value := json2.decode[json2.Any](text) or { return false }
	if scripts := value.as_map()['scripts'] {
		if build := scripts.as_map()['build'] { return build is string }
	}
	return false
}

fn dotnet_target(dir &string) ?string {
	mut files := []string{}
	for entry in os.ls(*dir) or { return none } {
		full := os.join_path(*dir, entry)
		if os.is_file(full) { files << full.clone() }
	}
	files.sort()
	for file in files {
		if os.file_ext(file).to_lower_ascii() in ['.sln', '.slnx'] { return file.clone() }
	}
	for file in files {
		if os.file_ext(file).to_lower_ascii() in ['.csproj', '.fsproj', '.vbproj'] {
			return file.clone()
		}
	}
	return none
}

fn dotnet_steps(dir &string, kind BuildKind) ![]BuildStep {
	file := dotnet_target(dir) or { return failure(.not_found, 'no .NET solution or project found') }
	verb := if kind == .artifacts { 'publish' } else { 'build' }
	mut step := new_step(&dotnet_program, &[verb, os.base(file.clone()), '-nologo', '-clp:NoSummary'], dir, .msbuild)
	if kind == .rebuild { step.args << '--no-incremental' }
	step.env['MSBUILDTERMINALLOGGER'] = 'off'
	return [step]
}

fn ts_steps(dir &string, kind BuildKind) []BuildStep {
	if has_build_script(dir) && (kind == .artifacts || !os.is_file(os.join_path(*dir, 'tsconfig.json'))) {
		program := package_manager(dir)
		return [new_step(&program, &['run', 'build'], dir, .tsc)]
	}
	mut program := 'tsc'
	for ancestor in ancestors(dir) {
		local := os.join_path(ancestor, 'node_modules', '.bin', 'tsc')
		if os.is_file(local) {
			program = local.clone()
			break
		}
	}
	return [new_step(&program, &['--noEmit', '--pretty', 'false', '-p', '.'], dir, .tsc)]
}

const cargo_program = 'cargo'

const cmake_program = 'cmake'

const go_program = 'go'

const dotnet_program = 'dotnet'
