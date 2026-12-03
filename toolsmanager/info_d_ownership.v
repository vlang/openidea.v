module toolsmanager

import os
import time
import toolregistry

struct Detection {
	status  ToolStatus = .missing
	path    ?string
	version ?string
}

fn (t &Tools) detect(spec &toolregistry.ToolSpec) Detection {
	method := &spec.method
	if method is toolregistry.Bundled {
		path := t.host().bundled_install(&t.root_path, spec) or { return Detection{} }
		return Detection{ status: .installed, path: path, version: method.version.clone() }
	}
	if spec.kind == .plugin && method is toolregistry.Npm {
		installed := npm_plugin_version(&t.root_path, spec) or { return Detection{} }
		if !installed.pinned { return Detection{} }
		return Detection{ status: .installed, path: os.join_path(t.root_path, 'node_modules', npm_name(&method.packages[0])), version: installed.version.clone() }
	}
	main := &spec.commands[0]
	if dir := managed_bin_dir(&t.root_path, spec, t.platform) {
		if path := t.exe_in(&dir, main) {
			mut version := ?string(none)
			if method is toolregistry.Npm {
				version = t.npm_package_version(npm_name(&method.packages[0]))
			} else {
				if manifest := t.manifest(&spec.name) {
					version = (if manifest.version != none {
						?string(manifest.version.clone())
					} else {
						?string(none)
					})
				}
			}
			if version == none { version = t.query_version(spec, &path) }
			return Detection{ status: .installed, path: path.clone(), version: version }
		}
	}
	actual := t.install_method(spec)
	match actual {
		toolregistry.Rustup {
			path := t.which(main) or { return Detection{} }
			mut c := t.command(&path)
			c.args = ['--version']
			result := t.quiet(&c, 5 * time.second) or { return Detection{} }
			if result.ok {
				return Detection{ status: .installed, path: path.clone(), version: parse_version(&result.output) }
			}
		}
		toolregistry.PipTarget {
			lib := python_lib_dir(&t.root_path, &spec.name)
			if os.is_file(os.join_path(lib, actual.module_name, '__init__.py')) {
				mut version := ?string(none)
				if manifest := t.manifest(&spec.name) {
					version = (if manifest.version != none {
						?string(manifest.version.clone())
					} else {
						?string(none)
					})
				}
				return Detection{ status: .installed, path: lib.clone(), version: version }
			}
			return t.detect_python_module(&actual.module_name, .on_path)
		}
		toolregistry.PipUser { return t.detect_python_module(&actual.module_name, .installed) }
		toolregistry.GemActive {
			program := t.which('gem'.to_owned()) or { return Detection{} }
			mut c := t.command_in_project(&program)
			c.args = ['list', '--exact', actual.gem.clone()]
			result := t.quiet(&c, 10 * time.second) or { return Detection{} }
			if result.ok && result.output.contains('${actual.gem} (') {
				if path := t.gem_executable(main) {
					return Detection{ status: .on_path, path: path.clone(), version: parse_version(&result.output) }
				}
			}
		}
		else {
			path := t.which(main) or {
				if found := t.found[*main] {
					found.clone()
				} else {
					return Detection{}
				}
			}
			return Detection{ status: .on_path, path: path.clone(), version: t.query_version(spec, &path) }
		}
	}
	return Detection{}
}

fn (t &Tools) detect_python_module(module_name &string, status ToolStatus) Detection {
	python := t.python() or { return Detection{} }
	mut c := t.python_command(&python)
	c.args = ['-c', 'import ${*module_name}; print(${*module_name}.__version__)']
	result := t.quiet(&c, 5 * time.second) or { return Detection{} }
	if result.ok {
		return Detection{ status: status, path: python.clone(), version: parse_version(&result.output) }
	}
	return Detection{}
}

fn (t &Tools) info_for(name &string, usage &Usage, has_usage bool) ?ToolInfo {
	if spec := toolregistry.find(name.clone()) {
		mut runtime := t.for_method(&spec.method)
		defer { runtime.drop() }
		return runtime.info_for_runtime(name, usage, has_usage)
	}
	return t.info_for_runtime(name, usage, has_usage)
}

fn (t &Tools) info_for_runtime(name &string, usage &Usage, has_usage bool) ?ToolInfo {
	spec := toolregistry.find(name.clone()) or {
		if !has_usage { return none }
		command := usage.command or { return none }
		mut path := t.which(&command)
		if path == none {
			if found := t.found[command] { path = found.clone() }
		}
		return t.apply_custom(ToolInfo{
			name:                           name.clone()
			display_name:                   name.clone()
			kind:                           usage.kind or { toolregistry.ToolKind.language_server }
			command:                        command.clone()
			languages:                      usage.languages.clone()
			status:                         if path != none {
				.on_path
			} else {
				.missing
			}
			path:                           path
			install_hint:                   (if usage.install_hint != none {
				?string(usage.install_hint.clone())
			} else {
				?string(none)
			})
			default_args:                   usage.args.clone()
			default_initialization_options: (if usage.initialization_options != none {
				?string(usage.initialization_options.clone())
			} else {
				?string(none)
			})
			alternatives:                   usage.alternatives.clone()
			companion:                      usage.companion
		}, none)
	}
	detected := t.detect(spec)
	reason := t.unavailable_reason(spec)
	bundled := spec.method is toolregistry.Bundled
	method := t.install_method(spec)
	command := usage.command or { spec.commands[0].clone() }
	return t.apply_custom(ToolInfo{ name: spec.name.clone(), display_name: spec.display.clone(), kind: spec.kind, command: command.clone(), languages: usage.languages.clone(), status: detected.status, path: (if detected.path != none {
		?string(detected.path.clone())
	} else {
		?string(none)
	}), version: (if detected.version != none {
		?string(detected.version.clone())
	} else {
		?string(none)
	}), install_method: t.method_label(&method), can_install: reason == none && !bundled, unavailable_reason: (if reason != none {
		?string(reason.clone())
	} else {
		?string(none)
	}), can_uninstall: detected.status == .installed && !bundled, install_hint: (if usage.install_hint != none {
		?string(usage.install_hint.clone())
	} else {
		?string(none)
	}), homepage: spec.homepage.clone(), default_args: usage.args.clone(), default_initialization_options: (if usage.initialization_options != none {
		?string(usage.initialization_options.clone())
	} else {
		?string(none)
	}), alternatives: usage.alternatives.clone(), companion: usage.companion }, spec)
}

fn (t &Tools) apply_custom(info ToolInfo, spec ?&toolregistry.ToolSpec) ToolInfo {
	mut result := info
	path := t.custom[result.command] or { return result }
	if !os.is_file(path) {
		result.status = .missing
		result.custom_error = '${path} does not exist'
		result.path = none
		result.version = none
		return result
	}
	result.version = none
	if tool := spec {
		if query := tool.version {
			mut program := ?string(none)
			if query.command == tool.commands[0] {
				program = path.clone()
			} else {
				program = t.exe_in(os.dir(path.clone()), &query.command)
			}
			if executable := program {
				mut c := t.command(&executable)
				c.args = query.args.clone()
				if output := t.quiet(&c, t.version_timeout) {
					if output.ok { result.version = parse_version(&output.output) }
				}
			}
		}
	}
	result.status = .custom
	result.path = path.clone()
	return result
}

pub fn (t &Tools) info(name &string, languages &[]LanguageConfig) !ToolInfo {
	usage := usages(languages)
	u := usage_copy(&usage, name)
	return t.info_for(name, &u, *name in usage) or { return failure(.not_found, 'unknown tool `${*name}`') }
}

struct InfoTask implements IClone {
	name      string
	usage     Usage
	has_usage bool
}

fn (t &InfoTask) clone() InfoTask {
	return InfoTask{ name: t.name.clone(), usage: t.usage.clone(), has_usage: t.has_usage }
}

struct InfoResult {
	items []ToolInfo
}

pub fn (t &Tools) list(languages &[]LanguageConfig) []ToolInfo {
	usage := usages(languages)
	mut names := []string{}
	for spec in toolregistry.tools { names << spec.name.clone() }
	mut other := usage.keys()
	other.sort()
	for name in other { if name !in names { names << name.clone() } }
	mut tasks := []InfoTask{}
	for name in names {
		u := usage_copy(&usage, &name)
		tasks << InfoTask{ name: name.clone(), usage: u, has_usage: name in usage }
	}
	mut replies := []chan InfoResult{}
	for i in 0 .. 8 {
		reply := chan InfoResult{cap: 1}
		replies << reply
		spawn info_worker(t.clone(), tasks.clone(), i, reply)
	}
	mut out := []ToolInfo{}
	for reply in replies {
		result := <-reply
		for i in 0 .. result.items.len { out << result.items[i].clone() }
	}
	out.sort_with_compare(fn (a &ToolInfo, b &ToolInfo) int {
		an := a.display_name.to_lower()
		bn := b.display_name.to_lower()
		return if an < bn {
			-1
		} else if an > bn {
			1
		} else {
			0
		}
	})
	return out
}

fn info_worker(tools Tools, tasks []InfoTask, first int, reply chan InfoResult) {
	mut t := tools
	defer { t.drop() }
	mut out := []ToolInfo{}
	for i := first; i < tasks.len; i += 8 {
		if info := t.info_for(&tasks[i].name, &tasks[i].usage, tasks[i].has_usage) { out << info }
	}
	reply <- InfoResult{ items: out }
}
