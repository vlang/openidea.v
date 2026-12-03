module toolsmanager

import os
import time
import toolregistry

pub fn (t &Tools) install(name &string, languages &[]LanguageConfig, cancel &CancellationToken, sink &Sink) !ToolInfo {
	if spec := toolregistry.find(name.clone()) {
		mut runtime := t.for_method(&spec.method)
		defer { runtime.drop() }
		return runtime.install_for_runtime(name, languages, cancel, sink)!
	}
	return t.install_for_runtime(name, languages, cancel, sink)!
}

fn (t &Tools) install_for_runtime(name &string, languages &[]LanguageConfig, cancel &CancellationToken, sink &Sink) !ToolInfo {
	spec := toolregistry.find(name.clone()) or {
		usage := usages(languages)
		if u := usage[*name] {
			if hint := u.install_hint {
				return failure(.unavailable, '${*name} cannot be installed automatically. ${hint}')
			}
		}
		return failure(.unavailable, '${*name} cannot be installed automatically')
	}
	if reason := t.unavailable_reason(spec) { return failure(.unavailable, reason.clone()) }
	claim := install_slot(name, cancel)
	mut slot := claim.slot.clone()
	defer { slot.drop() }
	if !claim.owner { return join_install(&slot, cancel, sink)! }
	info := t.perform_install_fan(spec, languages, &slot, sink) or {
		release_install_slot(name, &slot)
		slot.finish(Outcome{ failure: preserve_error(err) })
		return err
	}
	release_install_slot(name, &slot)
	slot.finish(Outcome{ ok: true, info: info.clone() })
	return info
}

fn (t &Tools) perform_install(spec &toolregistry.ToolSpec, languages &[]LanguageConfig, cancel &CancellationToken, sink &Sink) !ToolInfo {
	os.mkdir_all(t.root_path)!
	method := t.install_method(spec)
	line(sink, 'Installing ${spec.display} via ${t.method_label(&method)}…')
	match method {
		toolregistry.Bundled { t.host().bundled_install(&t.root_path, spec)! }
		toolregistry.Rustup {
			program := t.which('rustup'.to_owned()) or { return failure(.unavailable, 'rustup not found') }
			mut c := t.command(&program)
			c.args = ['component', 'add', method.component.clone()]
			t.streamed(&c, cancel, sink)!
		}
		toolregistry.Npm { t.install_npm(&method.packages, cancel, sink)! }
		toolregistry.Go { t.install_go(spec, &method.module_path, cancel, sink)! }
		toolregistry.Gem { t.install_gem(spec, &method.gem, cancel, sink)! }
		toolregistry.GemActive { t.install_gem_active(&method.gem, cancel, sink)! }
		toolregistry.DotnetTool { t.install_dotnet_tool(spec, &method.package, cancel, sink)! }
		toolregistry.PipVenv { t.install_venv(spec, &method.package, cancel, sink)! }
		toolregistry.PipUser { t.install_pip_user(&method.package, cancel, sink)! }
		toolregistry.PipTarget { t.install_pip_target(spec, &method.package, cancel, sink)! }
		toolregistry.Release {
			t.install_release(spec, &method.source, &method.assets, &method.locate, cancel, sink)!
		}
	}
	info := t.info(&spec.name, languages)!
	if info.status == .missing {
		return failure(.io, 'installer finished but `${spec.commands[0]}` was not found afterwards')
	}
	version := info.version or { '' }
	line(sink, '${spec.display} ${version} installed'.replace('  ', ' '))
	return info
}

struct NpmManager {
	program string
	pnpm    bool
}

fn (t &Tools) npm_manager() !NpmManager {
	npm := t.which('npm'.to_owned())
	pnpm := t.which('pnpm'.to_owned())
	use_pnpm := (os.exists(os.join_path(t.root_path, 'pnpm-lock.yaml')) && pnpm != none) || npm == none
	if use_pnpm {
		if program := pnpm { return NpmManager{ program: program.clone(), pnpm: true } }
	} else {
		if program := npm { return NpmManager{ program: program.clone() } }
	}
	return failure(.unavailable, 'npm or pnpm is required: install Node.js (https://nodejs.org)')
}

fn (t &Tools) ensure_package_json() ! {
	path := os.join_path(t.root_path, 'package.json')
	if !os.exists(path) {
		os.write_file(path, '{\n  "name": "openidea-tools",\n  "private": true\n}\n')!
	}
}

fn (t &Tools) install_npm(packages &[]string, cancel &CancellationToken, sink &Sink) ! {
	manager := t.npm_manager()!
	t.ensure_package_json()!
	mut specs := []string{}
	for package in packages {
		specs << if npm_name(package) == *package { '${*package}@latest' } else { package.clone() }
	}
	mut c := t.command(&manager.program)
	c.args = if manager.pnpm {
		['add', '--dir', t.root_path.clone()]
	} else {
		['install', '--no-fund', '--no-audit', '--loglevel=http', '--prefix', t.root_path.clone()]
	}
	c.cwd = t.root_path.clone()
	t.host().npm_install(&c, &specs, manager.pnpm, !t.downloads.configured_registries_only, cancel, sink)!
}

fn (t &Tools) install_go(spec &toolregistry.ToolSpec, module_path &string, cancel &CancellationToken, sink &Sink) ! {
	dir := os.join_path(t.root_path, spec.name)
	bin := os.join_path(dir, 'bin')
	os.rmdir_all(bin) or {}
	os.mkdir_all(bin)!
	go_program := t.which('go'.to_owned()) or { return failure(.unavailable, 'go not found') }
	mut c := t.command(&go_program)
	c.args = ['install', '-v', module_path.clone()]
	c.env['GOBIN'] = bin.clone()
	c.cwd = dir.clone()
	t.streamed(&c, cancel, sink) or {
		os.rmdir_all(dir) or {}
		return err
	}
	mut version := ?string(none)
	if exe := t.exe_in(&bin, &spec.commands[0]) {
		mut query := t.command(&go_program)
		query.args = ['version', '-m', exe.clone()]
		if result := t.quiet(&query, 10 * time.second) {
			for row in result.output.split_into_lines() {
				parts := row.fields()
				if parts.len >= 3 && parts[0] == 'mod' {
					version = parts[2].trim_left('v').clone()
					break
				}
			}
		}
	}
	t.write_manifest(&spec.name, Manifest{ version: version, source: module_path.clone() })!
}

fn (t &Tools) gem_bin_dirs() []string {
	ruby := t.which('ruby'.to_owned()) or { return [] }
	mut c := t.command_in_project(&ruby)
	c.args = ['-e', t.host().ruby_gem_bin_script()]
	if result := t.quiet(&c, 10 * time.second) {
		if result.ok { return t.host().gem_bin_dirs(&result.output) }
	}
	return []
}

fn (t &Tools) gem_executable(command &string) ?string {
	if path := t.which(command) { return path.clone() }
	for dir in t.gem_bin_dirs() { if path := t.exe_in(&dir, command) { return path.clone() } }
	return none
}

fn (t &Tools) install_gem_active(gem &string, cancel &CancellationToken, sink &Sink) ! {
	program := t.which('gem'.to_owned()) or { return failure(.unavailable, 'gem not found') }
	mut c := t.command_in_project(&program)
	c.args = ['install', '--no-document', gem.clone()]
	t.streamed(&c, cancel, sink)!
	for manager in ['mise', 'asdf', 'rbenv'] {
		if path := t.which(&manager) {
			mut rehash := t.command_in_project(&path)
			rehash.args = match manager {
				'mise' { ['reshim'] }
				'asdf' { ['reshim', 'ruby'] }
				else { ['rehash'] }
			}
			_ := t.quiet(&rehash, 30 * time.second)
		}
	}
}

fn (t &Tools) install_gem(spec &toolregistry.ToolSpec, gem &string, cancel &CancellationToken, sink &Sink) ! {
	dir := os.join_path(t.root_path, spec.name)
	os.rmdir_all(dir) or {}
	home := os.join_path(dir, 'gems')
	os.mkdir_all(home)!
	t.install_gem_commands(spec, gem, &dir, &home, cancel, sink) or {
		os.rmdir_all(dir) or {}
		return err
	}
	mut version := ?string(none)
	entries := os.ls(os.join_path(home, 'gems')) or { []string{} }
	prefix := '${*gem}-'
	for name in entries {
		if name.starts_with(prefix) {
			suffix := name[prefix.len..]
			if suffix.len > 0 && suffix[0].is_digit() {
				version = suffix.clone()
				break
			}
		}
	}
	t.write_manifest(&spec.name, Manifest{ version: version, source: 'rubygems:${*gem}' })!
}

fn (t &Tools) install_gem_commands(spec &toolregistry.ToolSpec, gem &string, dir &string, home &string, cancel &CancellationToken, sink &Sink) ! {
	program := t.which('gem'.to_owned()) or { return failure(.unavailable, 'gem not found') }
	mut c := t.command(&program)
	c.args = ['install', '--no-document', '--install-dir', home.clone(), '--bindir',
		os.join_path(*home, 'bin'), gem.clone()]
	t.streamed(&c, cancel, sink)!
	env := {
		'GEM_HOME': home.clone()
		'GEM_PATH': home.clone()
	}
	for command in spec.commands {
		stub := t.exe_in(os.join_path(*home, 'bin'), &command) or { return failure(.io, 'gem ${*gem} did not install `${command}`') }
		t.host().env_wrapper(os.join_path(*dir, 'bin'), &command, &stub, &env)!
	}
}

fn (t &Tools) install_dotnet_tool(spec &toolregistry.ToolSpec, package &string, cancel &CancellationToken, sink &Sink) ! {
	dir := os.join_path(t.root_path, spec.name)
	os.rmdir_all(dir) or {}
	tool := os.join_path(dir, 'tool')
	os.mkdir_all(tool)!
	dotnet := t.which('dotnet'.to_owned()) or { return failure(.unavailable, 'dotnet not found') }
	version := t.dotnet_tool_version(spec, package, &dotnet, cancel, sink)!
	t.install_dotnet_commands(spec, package, &dotnet, &dir, &tool, version.value, cancel, sink) or {
		os.rmdir_all(dir) or {}
		return err
	}
	mut c := t.command(&dotnet)
	c.args = ['tool', 'list', '--tool-path', tool.clone()]
	mut installed := ?string(none)
	if result := t.quiet(&c, 20 * time.second) {
		for row in result.output.split_into_lines() {
			cols := row.fields()
			if cols.len >= 2 && cols[0].to_lower_ascii() == package.to_lower_ascii() {
				installed = cols[1].clone()
				break
			}
		}
	}
	t.write_manifest(&spec.name, Manifest{ version: installed, source: 'nuget:${*package}' })!
}

fn (t &Tools) install_dotnet_commands(spec &toolregistry.ToolSpec, package &string, dotnet &string, dir &string, tool &string, version ?string, cancel &CancellationToken, sink &Sink) ! {
	mut c := t.command(dotnet)
	c.args = ['tool', 'install', package.clone(), '--tool-path', tool.clone(), '--verbosity', 'normal']
	if selected := version { c.args << ['--version', selected.clone()] }
	result := t.host().run(&c, 0, .nuget, cancel, sink)!
	if !result.ok { return failure(.io, 'dotnet tool install failed (${result.status})') }
	root := t.dotnet_root(dotnet)
	for command in spec.commands {
		exe := t.exe_in(tool, &command) or { return failure(.io, '${*package} did not install `${command}`') }
		bin := os.join_path(*dir, 'bin')
		if sdk_root := root {
			env := {
				'DOTNET_ROOT': sdk_root.clone()
			}
			t.host().env_wrapper(&bin, &command, &exe, &env)!
		} else {
			t.host().link_executable(&bin, &command, &exe, none)!
		}
	}
}

fn (t &Tools) dotnet_tool_version(spec &toolregistry.ToolSpec, package &string, dotnet &string, cancel &CancellationToken, sink &Sink) !StringOption {
	mut c := t.command(dotnet)
	c.args = ['--list-sdks']
	result := t.quiet(&c, 20 * time.second) or { return StringOption{} }
	if !result.ok { return StringOption{} }
	sdk := t.host().newest_dotnet_sdk(&result.output) or { return failure(.unavailable, '${spec.display} needs the .NET SDK, but `dotnet --list-sdks` lists none. Install it from https://dotnet.microsoft.com/download') }
	pick := t.pick_dotnet(package, sdk.major, cancel) or {
		if is_kind(err, .cancelled) { return err }
		line(sink, 'Could not check which ${*package} version runs on .NET ${sdk.version}: ${err.msg()}')
		return StringOption{}
	}
	match pick.kind {
		.latest { return StringOption{} }
		.older {
			line(sink, '${*package} ${pick.latest} needs the .NET ${pick.needs} SDK, found ${sdk.version}; installing ${pick.version}, the newest version that runs on it')
			return StringOption{ value: pick.version.clone() }
		}
		.incompatible {
			return failure(.unavailable, '${spec.display} ${pick.latest} requires the .NET ${pick.needs} SDK; found ${sdk.version}. Install it from https://dotnet.microsoft.com/download')
		}
	}
}

fn (t &Tools) pick_dotnet(package &string, major u32, cancel &CancellationToken) !ToolPick {
	http := t.http()!
	return t.host().pick_dotnet_tool_version(&http, package, major, cancel)!
}

fn (t &Tools) dotnet_root(dotnet &string) ?string {
	mut c := t.command(dotnet)
	c.args = ['--list-runtimes']
	result := t.quiet(&c, 20 * time.second) or { return none }
	for row in result.output.split_into_lines() {
		if !row.starts_with('Microsoft.NETCore.App ') { continue }
		index := row.last_index('[') or { return none }
		suffix := row[index + 1..].trim_right(' \t\r\n')
		if !suffix.ends_with(']') { return none }
		shared := suffix[..suffix.len - 1]
		parent := os.dir(shared.clone())
		if parent == '.' || parent == shared { return none }
		root := os.dir(parent.clone())
		if root == '.' || root == parent { return none }
		return root.clone()
	}
	return none
}

fn (t &Tools) perform_install_fan['a](spec &toolregistry.ToolSpec, languages &[]LanguageConfig, slot &'a InstallSlot, sink &'a Sink) !ToolInfo {
	fan := FanSink{ owner: sink, slot: slot }
	return t.perform_install(spec, languages, &slot.cell.get().cancel, fan)!
}
