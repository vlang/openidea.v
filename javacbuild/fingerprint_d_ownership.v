module javacbuild

import crypto.sha256
import x.json2
import maven
import os

// Only a digest of the invocation, environment and input files is persisted.
fn launch_fingerprint(root &string, model &BuildModel, target &SingleFileTarget, local_repo ?string, cancel &CancellationToken) !string {
	if resolved := model.maven {
		return fingerprint_maven_launch(root, &resolved, target, local_repo, cancel)
	}
	return ''
}

fn fingerprint_maven_launch(root &string, model &maven.MavenModel, target &SingleFileTarget, local_repo ?string, cancel &CancellationToken) !string {
	indices := launch_project_indices(root, model, target)
	if indices.len == 0 {
		return ''
	}
	mut projects := []maven.MavenProject{cap: indices.len}
	for i in indices {
		projects << model.projects[i].clone()
	}
	mut inputs := maven.launch_inputs(root, &projects, local_repo) or { return '' }
	cwd := child_path(root, &target.top.dir)
	invocation := launch_environment(&target.top.env)
	program := program_path(&target.top.command, &cwd, &target.top.env)
	collect_launch_inputs(root, &cwd, &program, &target.top.options, &invocation, mut inputs)
	mut digest := sha256.new()
	defer {
		unsafe {
			digest.free()
			free(digest)
		}
	}
	add_stamp(mut digest, 'maven-launch-v1')!
	add_stamp(mut digest, *root)!
	add_stamp(mut digest, target.module)!
	add_stamp(mut digest, target.test.str())!
	add_stamp(mut digest, program)!
	add_stamp(mut digest, json2.encode(target.top.options))!
	add_stamp(mut digest, json2.encode(projects))!
	for key in invocation.keys().sorted() {
		add_stamp(mut digest, key.clone())!
		add_stamp(mut digest, invocation[key].clone())!
	}
	inputs.sort()
	mut previous := ''
	mut ancestors := map[string]bool{}
	for input in inputs {
		if input == previous {
			continue
		}
		if !scan_launch_input(root, &input, mut ancestors, mut digest, cancel)! {
			return ''
		}
		previous = input.clone()
	}
	encoded := digest.sum([]u8{}).hex()
	return encoded
}

fn launch_environment(env &map[string]string) map[string]string {
	mut merged := os.environ()
	for key, value in env {
		merged[key] = value.clone()
	}
	return merged
}

fn collect_launch_inputs(root &string, cwd &string, program &string, options &[]string, env &map[string]string, mut inputs []string) {
	mut dir := cwd.clone()
	for {
		for entry in ['.mvn', 'mvnw', 'mvnw.cmd'] {
			inputs << os.join_path(dir.clone(), entry)
		}
		parent := os.dir(dir.clone())
		if dir == *root || dir == parent || parent == '.' {
			break
		}
		dir = parent.clone()
	}
	inputs << child_path(cwd, program)
	add_maven_config(os.dir(os.dir(os.real_path(*program))), mut inputs)
	add_maven_config(os.join_path(os.dir(os.dir(os.real_path(*program))), 'libexec'), mut inputs)
	for key in ['MAVEN_HOME', 'M2_HOME'] {
		if home := env[key] {
			add_maven_config(home.clone(), mut inputs)
		}
	}
	home := os.home_dir()
	if home != '' {
		inputs << os.join_path(home, '.m2', 'settings.xml')
		inputs << os.join_path(home, '.m2', 'toolchains.xml')
	}
	for i, arg in options {
		if *arg in ['-s', '--settings', '-gs', '--global-settings', '-t', '--toolchains'] && i + 1 < options.len {
			file := options[i + 1].clone()
			inputs << child_path(cwd, &file)
		}
		for prefix in ['-s=', '--settings=', '-gs=', '--global-settings=', '-t=', '--toolchains='] {
			if arg.starts_with(prefix) {
				path := arg[prefix.len..]
				inputs << child_path(cwd, &path)
			}
		}
	}
	java := $if windows { 'java.exe' } $else { 'java' }
	if home_dir := env['JAVA_HOME'] {
		for path in ['release', 'lib/modules', 'lib/tools.jar', 'bin/${java}'] {
			inputs << os.join_path(home_dir, path)
		}
	} else {
		path := program_path(&java, cwd, env)
		inputs << child_path(cwd, &path)
		inputs << os.join_path(os.dir(os.dir(os.real_path(path))), 'release')
	}
}

fn add_maven_config(home string, mut inputs []string) {
	inputs << os.join_path(home, 'conf', 'settings.xml')
	inputs << os.join_path(home, 'conf', 'toolchains.xml')
}

fn add_stamp(mut digest sha256.Digest, value string) ! {
	digest.write('${value.len}:'.bytes())!
	digest.write(value.bytes())!
}

// Directory names detect additions and removals without recording directory mtimes.
fn scan_launch_input(root &string, path &string, mut ancestors map[string]bool, mut digest sha256.Digest, cancel &CancellationToken) !bool {
	check_cancelled(cancel)!
	add_stamp(mut digest, path.clone())!
	info := os.stat(*path) or {
		if err.code() != 2 {
			return false
		}
		add_stamp(mut digest, 'missing')!
		return true
	}
	match info.get_filetype() {
		.directory {
			add_stamp(mut digest, 'directory')!
			return scan_launch_directory(root, path, mut ancestors, mut digest, cancel)
		}
		.regular {
			add_stamp(mut digest, 'file:${info.size}:${info.mtime}:${info.ctime}:${info.inode}')!
			if relative_under(root, path) != none {
				content := hash_input(path, cancel)!
				if content == '' {
					return false
				}
				add_stamp(mut digest, content)!
			}
		}
		else { return false }
	}
	return true
}

fn scan_launch_directory(root &string, path &string, mut ancestors map[string]bool, mut digest sha256.Digest, cancel &CancellationToken) !bool {
	canonical := os.real_path(*path)
	if canonical in ancestors {
		return false
	}
	ancestors[canonical] = true
	defer { ancestors.delete(canonical) }
	children := os.ls(*path) or { return false }
	for entry in children.sorted() {
		child := os.join_path(*path, entry)
		if !scan_launch_input(root, &child, mut ancestors, mut digest, cancel)! {
			return false
		}
	}
	return true
}

fn hash_input(path &string, cancel &CancellationToken) !string {
	mut file := os.open(*path) or { return '' }
	defer { file.close() }
	mut digest := sha256.new()
	defer {
		unsafe {
			digest.free()
			free(digest)
		}
	}
	mut chunk := []u8{len: 64 * 1024}
	for {
		check_cancelled(cancel)!
		count := file.read(mut chunk) or {
			if err is os.Eof {
				break
			}
			return ''
		}
		if count == 0 {
			break
		}
		digest.write(chunk[..count])!
	}
	encoded := digest.sum([]u8{}).hex()
	return encoded
}
