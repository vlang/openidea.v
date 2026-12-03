module toolsmanager

import childprocess
import os
import sync.arc
import toolregistry

pub fn current_platform() toolregistry.Platform {
	platform_os := $if windows { toolregistry.Os.windows } $else $if macos { toolregistry.Os.mac } $else { toolregistry.Os.linux }
	arch := $if arm64 { toolregistry.Arch.arm64 } $else { toolregistry.Arch.x64 }
	return toolregistry.Platform{ os: platform_os, arch: arch }
}

pub fn npm_name(spec &string) string {
	if spec.len < 2 { return spec.clone() }
	if index := spec[1..].index('@') { return spec[..index + 1].clone() }
	return spec.clone()
}

pub fn tools_dir(app_data &string) string { return os.join_path(*app_data, 'tools') }

pub fn python_lib_dir(root &string, name &string) string {
	return os.join_path(*root, *name, 'lib')
}

pub fn tools_bin_dirs(app_data &string) []string {
	return bin_dirs_in(tools_dir(app_data), current_platform())
}

pub fn bin_dirs_in(root &string, platform toolregistry.Platform) []string {
	mut dirs := [os.join_path(*root, 'node_modules', '.bin')]
	for i in 0 .. toolregistry.tools.len {
		if dir := managed_bin_dir(root, &toolregistry.tools[i], platform) {
			if dir !in dirs { dirs << dir.clone() }
		}
	}
	return dirs
}

pub fn managed_bin_dir(root &string, spec &toolregistry.ToolSpec, platform toolregistry.Platform) ?string {
	if fallback := spec.fallback { return method_bin_dir(root, &spec.name, &fallback, platform) }
	return method_bin_dir(root, &spec.name, &spec.method, platform)
}

fn method_bin_dir(root &string, name &string, method &toolregistry.Method, platform toolregistry.Platform) ?string {
	return match method {
		toolregistry.Npm { os.join_path(*root, 'node_modules', '.bin') }
		toolregistry.Go, toolregistry.Gem, toolregistry.DotnetTool, toolregistry.Release {
			os.join_path(*root, *name, 'bin')
		}
		toolregistry.PipVenv {
			os.join_path(*root, *name, 'venv', if platform.os == .windows {
				'Scripts'
			} else {
				'bin'
			})
		}
		else { none }
	}
}

fn join_paths(dirs &[]string, windows bool) ?string {
	mut escaped := []string{}
	for dir in dirs {
		if windows {
			if dir.contains('"') { return none }
			escaped << if dir.contains(';') { '"${*dir}"' } else { dir.clone() }
		} else {
			if dir.contains(':') { return none }
			escaped << dir.clone()
		}
	}
	return escaped.join(if windows { ';' } else { ':' })
}

pub fn path_with_tools(app_data &string, path &string, host &Host) string {
	extended := host.path_with_shims(path)
	windows := current_platform().os == .windows
	current := if extended == '' {
		[]string{}
	} else {
		childprocess.path_entries(&extended, windows)
	}
	mut dirs := []string{}
	for dir in tools_bin_dirs(app_data) { if dir !in current { dirs << dir.clone() } }
	if dirs.len == 0 { return extended.clone() }
	dirs << current.clone()
	return join_paths(&dirs, windows) or { extended.clone() }
}

// Call at startup, before any worker reads the process environment.
pub fn extend_process_path(app_data &string, host &Host) {
	current := os.getenv('PATH')
	user := childprocess.with_user_path(&current)
	extended := path_with_tools(app_data, &user, host)
	if extended != current { os.setenv('PATH', extended, true) }
}

pub fn new_tools(app_data &string, host Host) Tools {
	path := host.search_path()
	return with_paths(tools_dir(app_data), &path, current_platform(), host)
}

pub fn with_paths(root string, search_path &string, platform toolregistry.Platform, host Host) Tools {
	ours := bin_dirs_in(&root, platform)
	mut system := []string{}
	for path in childprocess.path_entries(search_path, platform.os == .windows) {
		if path !in ours { system << path.clone() }
	}
	mut children := ours.clone()
	children << system.clone()
	return Tools{ root_path: root, system_path: join_paths(&system, platform.os == .windows) or { '' }, child_path: join_paths(&children, platform.os == .windows) or { '' }, platform: platform, services: arc.new(ServiceCell{ host: host }) }
}

pub fn (mut t Tools) with_downloads(downloads DownloadSettings) { t.downloads = downloads }

pub fn (mut t Tools) with_runtime(commands map[string]string, env map[string]string) {
	t.runtime_commands = commands
	t.runtime_env = env
}

pub fn (mut t Tools) with_custom_paths(custom map[string]string) { t.custom = custom }

pub fn (mut t Tools) with_found_paths(found map[string]string) { t.found = found }

pub fn (mut t Tools) with_work_dir(dir ?string) {
	t.work_dir = none
	if path := dir {
		if os.is_dir(path) { t.work_dir = path.clone() }
	}
}

pub fn (t &'a Tools) root['a]() &'a string { return &t.root_path }

fn (t &Tools) for_method(method &toolregistry.Method) Tools {
	names := match method {
		toolregistry.Go { ['go'] }
		toolregistry.Npm { ['node'] }
		toolregistry.Gem, toolregistry.GemActive { ['ruby'] }
		toolregistry.PipVenv, toolregistry.PipUser, toolregistry.PipTarget { ['python'] }
		else { []string{} }
	}
	mut runtime := t.clone()
	for name in runtime.runtime_commands.keys() {
		if name !in names { runtime.runtime_commands.delete(name) }
	}
	for name in runtime.runtime_env.keys() {
		if name != 'GOROOT' || 'go' !in names { runtime.runtime_env.delete(name) }
	}
	mut keys := runtime.runtime_commands.keys()
	keys.sort()
	mut dirs := []string{}
	for key in keys {
		path := runtime.runtime_commands[key].clone()
		dirs << os.dir(path)
	}
	mut system := dirs.clone()
	system << childprocess.path_entries(&t.system_path, t.platform.os == .windows)
	mut children := dirs.clone()
	children << childprocess.path_entries(&t.child_path, t.platform.os == .windows)
	runtime.system_path = join_paths(&system, t.platform.os == .windows) or { t.system_path.clone() }
	runtime.child_path = join_paths(&children, t.platform.os == .windows) or { t.child_path.clone() }
	return runtime
}

fn (t &Tools) which(command &string) ?string {
	if path := t.runtime_commands[*command] {
		if os.is_file(path) { return path.clone() }
		return none
	}
	return t.host().find_command(command, &t.system_path, &t.root_path, t.platform.os == .windows)
}

fn (t &Tools) which_any(commands &[]string) ?string {
	for command in commands { if path := t.which(command) { return path.clone() } }
	return none
}

fn is_app_execution_alias(path &string) bool {
	return os.base(os.dir(*path)).to_lower_ascii() == 'windowsapps'
}

pub fn is_bundle(command &string) bool { return command.ends_with('.jar') }

fn (t &Tools) exe_in(dir &string, command &string) ?string {
	mut names := []string{}
	if t.platform.os == .windows {
		for suffix in ['exe', 'cmd', 'bat'] { names << '${*command}.${suffix}' }
	}
	names << command.clone()
	for name in names {
		path := os.join_path(*dir, name)
		if os.is_file(path) { return path.clone() }
	}
	return none
}
