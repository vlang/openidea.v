module toolsmanager

import childprocess
import json2
import os
import time
import toolregistry

fn add_usage(mut usage map[string]Usage, name &string, command &string, kind toolregistry.ToolKind, hint ?string, lang &string) {
	mut u := usage_copy(&usage, name)
	if *lang !in u.languages { u.languages << lang.clone() }
	if u.command == none { u.command = command.clone() }
	if u.kind == none { u.kind = kind }
	if u.install_hint == none {
		u.install_hint = (if hint != none { ?string(hint.clone()) } else { ?string(none) })
	}
	usage[name.clone()] = u
}

fn usages(languages &[]LanguageConfig) map[string]Usage {
	mut usage := map[string]Usage{}
	mut server_names := map[string]bool{}
	for lang in languages {
		if formatter := lang.formatter {
			add_usage(mut usage, &formatter, &formatter, .formatter, none, &lang.name)
		}
		for server in lang.language_servers {
			add_usage(mut usage, &server.name, &server.command, .language_server, server.install_hint, &lang.name)
			server_names[server.name.clone()] = true
		}
	}
	for lang in languages {
		if debugger := lang.debugger {
			name := if debugger.adapter in server_names && debugger.command != debugger.adapter {
				debugger.command.clone()
			} else {
				debugger.adapter.clone()
			}
			add_usage(mut usage, &name, &debugger.command, .debugger, debugger.install_hint, &lang.name)
		}
	}
	for lang in languages {
		for server in lang.language_servers {
			if server.features.len > 0 {
				mut u := usage[server.name].clone()
				u.companion = true
				usage[server.name.clone()] = u
			}
		}
	}
	for plugin in toolregistry.plugin_hosts {
		host_usage := usage_copy(&usage, &plugin.host)
		languages_for_host := host_usage.languages.clone()
		mut u := usage_copy(&usage, &plugin.plugin)
		u.languages = languages_for_host
		usage[plugin.plugin.clone()] = u
	}
	for li := languages.len - 1; li >= 0; li-- {
		lang := languages[li].clone()
		for si := lang.language_servers.len - 1; si >= 0; si-- {
			server := lang.language_servers[si].clone()
			mut u := usage[server.name].clone()
			u.args = server.args.clone()
			u.initialization_options = (if server.initialization_options != none {
				?string(server.initialization_options.clone())
			} else {
				?string(none)
			})
			usage[server.name.clone()] = u
		}
	}
	for lang in languages {
		for i in 0 .. lang.language_servers.len {
			if lang.language_servers[i].fallback { continue }
			mut chain := [lang.language_servers[i].name.clone()]
			for j := i + 1; j < lang.language_servers.len && lang.language_servers[j].fallback; j++ {
				chain << lang.language_servers[j].name.clone()
			}
			if chain.len < 2 { continue }
			for name in chain {
				if name in usage {
					if usage[name].alternatives.len == 0 {
						mut u := usage[name].clone()
						u.alternatives = chain.clone()
						usage[name.clone()] = u
					}
				}
			}
		}
	}
	return usage.clone()
}

fn version_separator(c rune) bool {
	return c in [` `, `\t`, `\r`, `\n`, `\v`, `\f`, `,`, `(`, `)`, `"`, `'`, `;`, rune(0x85),
		rune(0xa0), rune(0x1680), rune(0x2028), rune(0x2029), rune(0x202f), rune(0x205f), rune(0x3000)] || (c >= 0x2000 && c <= 0x200a)
}

pub fn parse_version(text &string) ?string {
	mut token := ''
	mut tokens := []string{}
	for c in text.runes() {
		if version_separator(c) {
			tokens << token.clone()
			token = ''.to_owned()
		} else {
			token += c.str()
		}
	}
	tokens << token.clone()
	for raw in tokens {
		mut t := raw.trim_left('vV').trim_right('.:').clone()
		if t.starts_with('version') { t = t[7..].clone() }
		if t.len == 0 || !t[0].is_digit() || (!t.contains('.') && !t.contains('-')) { continue }
		mut valid := true
		mut digits := 0
		for c in t.bytes() {
			if c.is_digit() { digits++ }
			if !c.is_alnum() && c !in [`.`, `-`, `+`, `_`] { valid = false }
		}
		if valid && digits >= 2 { return t.clone() }
	}
	return none
}

pub fn managed_bundle(app_data &string, name &string, host &Host) ?string {
	spec := toolregistry.find(name.clone()) or { return none }
	root := tools_dir(app_data)
	if spec.method is toolregistry.Bundled {
		return host.bundled_install(&root, spec) or { return none }
	}
	if spec.commands.len == 0 || !is_bundle(&spec.commands[0]) { return none }
	path := os.join_path(root, spec.name, spec.commands[0])
	full := os.join_path(root, spec.name, 'bin', spec.commands[0])
	_ = path
	if os.is_file(full) { return full.clone() }
	return none
}

pub fn managed_npm_plugin(app_data &string, name &string) ?string {
	spec := toolregistry.find(name.clone()) or { return none }
	root := tools_dir(app_data)
	version := npm_plugin_version(&root, spec) or { return none }
	if version.pinned { return root.clone() }
	return none
}

struct PluginVersion {
	version string
	pinned  bool
}

fn npm_plugin_version(root &string, spec &toolregistry.ToolSpec) ?PluginVersion {
	if spec.kind != .plugin { return none }
	method := &spec.method
	if method is toolregistry.Npm {
		if method.packages.len == 0 { return none }
		package := npm_name(&method.packages[0])
		version := read_package_version(root, &package) or { return none }
		pinned := if method.packages[0].len > package.len {
			method.packages[0][package.len + 1..] == version
		} else {
			true
		}
		return PluginVersion{ version: version, pinned: pinned }
	}
	return none
}

fn read_package_version(root &string, package &string) ?string {
	text := os.read_file(os.join_path(*root, 'node_modules', *package, 'package.json')) or { return none }
	value := json2.decode[map[string]json2.Any](text) or { return none }
	if version := value['version'] {
		if version is string { return version.clone() }
	}
	return none
}

fn (t &Tools) manifest(name &string) ?Manifest {
	text := os.read_file(os.join_path(t.root_path, *name, manifest_name)) or { return none }
	return read_manifest(&text)
}

fn (t &Tools) write_manifest(name &string, manifest &Manifest) ! {
	dir := os.join_path(t.root_path, *name)
	os.mkdir_all(dir)!
	os.write_file(os.join_path(dir, manifest_name), manifest_to_json(manifest))!
}

fn (t &Tools) npm_package_version(package &string) ?string {
	return read_package_version(&t.root_path, package)
}

fn (t &Tools) npm_dependency_in_use(tool &string, package &string) bool {
	for i in 0 .. toolregistry.tools.len {
		spec := &toolregistry.tools[i]
		if spec.name == *tool { continue }
		method := &spec.method
		if method is toolregistry.Npm {
			if method.packages.len == 0 { continue }
			for j in 1 .. method.packages.len {
				if npm_name(&method.packages[j]) == *package && t.npm_package_version(npm_name(&method.packages[0])) != none {
					return true
				}
			}
		}
	}
	return false
}

fn (t &Tools) python() ?string {
	if 'python' in t.runtime_commands { return t.which('python'.to_owned()) }
	if t.platform.os != .windows { return t.which_any(['python3', 'python']) }
	for command in ['python', 'py', 'python3'] {
		for dir in childprocess.path_entries(&t.system_path, true) {
			if dir == '' { continue }
			search := join_paths([dir.clone()], true) or { continue }
			path := t.host().find_command(&command, &search, &t.root_path, true) or { continue }
			if !is_app_execution_alias(&path) { return path.clone() }
			mut c := t.python_command(&path)
			c.args = ['--version']
			if result := t.quiet(&c, 5 * time.second) {
				if result.ok { return path.clone() }
			}
		}
	}
	return none
}

fn (t &Tools) query_version(spec &toolregistry.ToolSpec, found &string) ?string {
	query := spec.version or { return none }
	program := t.exe_in(os.dir(*found), &query.command) or { t.which(&query.command) or { return none } }
	mut c := t.command(&program)
	c.args = query.args.clone()
	result := t.quiet(&c, t.version_timeout) or { return none }
	if !result.ok { return none }
	return parse_version(&result.output)
}

fn clone_source(source &toolregistry.ReleaseSource) toolregistry.ReleaseSource {
	return match source {
		toolregistry.Fixed {
			toolregistry.Fixed{ version: source.version.clone(), url: source.url.clone(), sha256: source.sha256.clone() }
		}
		toolregistry.GitHub { toolregistry.GitHub{ repo: source.repo.clone() } }
		toolregistry.GitHubTag {
			toolregistry.GitHubTag{ repo: source.repo.clone(), tag: source.tag.clone() }
		}
		toolregistry.HashiCorp { toolregistry.HashiCorp{ product: source.product.clone() } }
		toolregistry.EclipseJdtls { toolregistry.EclipseJdtls{} }
		toolregistry.OpenVsx {
			toolregistry.OpenVsx{ namespace: source.namespace.clone(), extension: source.extension.clone() }
		}
		toolregistry.MavenCentral {
			toolregistry.MavenCentral{ group: source.group.clone(), artifact: source.artifact.clone() }
		}
	}
}

fn clone_method(method &toolregistry.Method) toolregistry.Method {
	return match method {
		toolregistry.Bundled {
			toolregistry.Bundled{ filename: method.filename.clone(), version: method.version.clone(), bytes: method.bytes.clone() }
		}
		toolregistry.Rustup { toolregistry.Rustup{ component: method.component.clone() } }
		toolregistry.Npm { toolregistry.Npm{ packages: method.packages.clone() } }
		toolregistry.Go { toolregistry.Go{ module_path: method.module_path.clone() } }
		toolregistry.Gem { toolregistry.Gem{ gem: method.gem.clone() } }
		toolregistry.GemActive { toolregistry.GemActive{ gem: method.gem.clone() } }
		toolregistry.DotnetTool { toolregistry.DotnetTool{ package: method.package.clone() } }
		toolregistry.PipVenv { toolregistry.PipVenv{ package: method.package.clone() } }
		toolregistry.PipUser {
			toolregistry.PipUser{ package: method.package.clone(), module_name: method.module_name.clone() }
		}
		toolregistry.PipTarget {
			toolregistry.PipTarget{ package: method.package.clone(), module_name: method.module_name.clone() }
		}
		toolregistry.Release {
			toolregistry.Release{ source: clone_source(&method.source), assets: method.assets.clone(), locate: method.locate.clone() }
		}
	}
}

fn (t &Tools) install_method(spec &toolregistry.ToolSpec) toolregistry.Method {
	if fallback := spec.fallback {
		mut managed := false
		if dir := managed_bin_dir(&t.root_path, spec, t.platform) {
			managed = t.exe_in(&dir, &spec.commands[0]) != none
		}
		if managed || t.method_missing(&spec.method) != none { return clone_method(&fallback) }
	}
	return clone_method(&spec.method)
}

fn (t &Tools) method_label(method &toolregistry.Method) string {
	if method is toolregistry.PipVenv && t.which('uv'.to_owned()) != none {
		return 'uv (virtualenv)'
	}
	return method.label()
}

fn (t &Tools) unavailable_reason(spec &toolregistry.ToolSpec) ?string {
	method := t.install_method(spec)
	if reason := t.method_missing(&method) { return reason.clone() }
	for need in spec.needs { if t.which(&need.command) == none { return need.reason.clone() } }
	return none
}

fn (t &Tools) method_missing(method &toolregistry.Method) ?string {
	match method {
		toolregistry.Bundled { return none }
		toolregistry.Rustup {
			if t.which('rustup'.to_owned()) == none {
				return 'rustup is required (https://rustup.rs)'
			}
		}
		toolregistry.Npm {
			if t.which_any(['npm', 'pnpm']) == none {
				return 'npm or pnpm is required: install Node.js (https://nodejs.org)'
			}
		}
		toolregistry.Go {
			if t.which('go'.to_owned()) == none { return 'Go is required (https://go.dev/dl)' }
		}
		toolregistry.Gem, toolregistry.GemActive {
			if t.which('gem'.to_owned()) == none {
				return 'Ruby is required (https://www.ruby-lang.org)'
			}
		}
		toolregistry.DotnetTool {
			if t.which('dotnet'.to_owned()) == none {
				return '.NET SDK is required (https://dotnet.microsoft.com/download)'
			}
		}
		toolregistry.PipVenv {
			if t.which('uv'.to_owned()) == none && t.python() == none {
				return 'Python 3 or uv is required (https://www.python.org)'
			}
		}
		toolregistry.PipUser, toolregistry.PipTarget {
			if t.python() == none { return 'Python 3 is required (https://www.python.org)' }
		}
		toolregistry.Release {
			mut has_rule := false
			for rule in method.assets {
				if rule.os != t.platform.os { continue }
				if arch := rule.arch {
					if arch == t.platform.arch || t.platform.os == .mac { has_rule = true }
				} else {
					has_rule = true
				}
			}
			if !has_rule { return 'No prebuilt release for ${t.platform.os} ${t.platform.arch}' }
			if t.which('curl'.to_owned()) == none { return 'curl is required to download tools' }
		}
	}
	return none
}

fn usage_copy(usage &map[string]Usage, name &string) Usage {
	if *name in usage { return usage[*name].clone() }
	return Usage{}
}
