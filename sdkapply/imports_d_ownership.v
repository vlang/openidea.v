module sdkapply

import os
import x.json2

pub fn configure_maven_import(mut cfg LanguageServerConfig, root string, excluded_poms &[]string, excluded_folders &[]string, build_files ?[]string) {
	if cfg.name != 'jdtls' { return }
	mut options := j_clone(&cfg.initialization_options)
	if cfg.settings !is json2.Null { merge(mut options, j_clone(&cfg.settings)) }
	mut exclusions := []json2.Any{}
	mut provided := false
	if selected := j_path(&options, 'java.import.exclusions') {
		if j_is_array(&selected) {
			exclusions = j_array(&selected)
			provided = true
		}
	} else if selected := j_path(&options, 'settings.java.import.exclusions') {
		if j_is_array(&selected) {
			exclusions = j_array(&selected)
			provided = true
		}
	}
	if !provided {
		for pattern in ['**/node_modules/**', '**/.metadata/**', '**/archetype-resources/**',
			'**/META-INF/maven/**'] {
			exclusions << json2.Any(pattern.clone())
		}
	}
	for pom in excluded_poms { exclusions << json2.Any(glob_literal(parent_dir(join(root, pom)))) }
	for raw in excluded_folders {
		folder := raw.trim('/')
		if folder == '' { continue }
		path := glob_literal(join(root, folder))
		exclusions << json2.Any(path + '/**')
		exclusions << json2.Any(path.clone())
	}
	if excluded_poms.len == 0 && excluded_folders.len == 0 { return }
	set_init(mut cfg, 'settings.java.import.exclusions', json2.Any(exclusions.clone()))
	if files := build_files { set_init(mut cfg, 'projectConfigurations', json_strings(files)) }
	if cfg.settings !is json2.Null {
		set_settings(mut cfg, 'java.import.exclusions', json2.Any(exclusions.clone()))
		set_settings(mut cfg, 'settings.java.import.exclusions', json2.Any(exclusions.clone()))
	}
	mut hash := u64(0xcbf29ce484222325)
	for pom in excluded_poms {
		hash = fnv_hash(pom.bytes(), hash)
		hash = fnv_hash([u8(0)], hash)
	}
	for folder in excluded_folders {
		hash = fnv_hash(('folder:' + folder.clone()).bytes(), hash)
		hash = fnv_hash([u8(0)], hash)
	}
	suffix_workspace(mut cfg, '-maven-${hash:016x}')
}

fn glob_literal(path string) string {
	mut out := ''.to_owned()
	for byte in path.replace('\\', '/').bytes() {
		if byte in [`*`, `?`, `[`, `]`, `{`, `}`, `\\`] { out += '\\' }
		out += byte.ascii_str()
	}
	return out
}

fn suffix_workspace(mut cfg LanguageServerConfig, suffix string) {
	for i in 0 .. cfg.args.len {
		if cfg.args[i] == '-data' && i + 1 < cfg.args.len {
			cfg.args[i + 1] = cfg.args[i + 1] + suffix
			break
		}
	}
}

pub fn configure_gradle_import(mut cfg LanguageServerConfig, linked ?[]string, build_files ?[]string) {
	if cfg.name != 'jdtls' { return }
	links := linked or { return }
	set_init(mut cfg, 'settings.java.import.gradle.enabled', json2.Any(links.len > 0))
	files := build_files or { []string{} }
	set_init(mut cfg, 'projectConfigurations', json_strings(files))
	if cfg.settings !is json2.Null {
		set_settings(mut cfg, 'java.import.gradle.enabled', json2.Any(links.len > 0))
	}
	mut hash := u64(0xcbf29ce484222325)
	for dir in links {
		hash = fnv_hash(dir.bytes(), hash)
		hash = fnv_hash([u8(0)], hash)
	}
	suffix_workspace(mut cfg, '-gradle-${hash:016x}')
}

fn python_analysis_section(name string) ?string {
	return match name {
		'basedpyright' { 'basedpyright' }
		'pyright' { 'python' }
		else { none }
	}
}

pub fn configure_python_extra_paths(mut cfg LanguageServerConfig, roots &[]string) {
	section := python_analysis_section(cfg.name) or { return }
	if roots.len == 0 { return }
	path := 'settings.' + section + '.analysis.extraPaths'
	existing := j_path(&cfg.initialization_options, path) or { json2.Any([]json2.Any{}) }
	mut paths := j_strings(&existing)
	for root in roots {
		normalized := root.replace('\\', '/')
		if normalized !in paths { paths << normalized }
	}
	set_init(mut cfg, path, json_strings(paths))
}

pub fn language_servers(language string, defined &[]LanguageServerConfig, s &Settings) []LanguageServerConfig {
	mut out := []LanguageServerConfig{}
	for i in 0 .. defined.len {
		if ls := s.server_settings(defined[i].name) {
			if !ls.enabled { continue }
		}
		out << defined[i].clone()
	}
	servers := j_path(&s.values, 'languageServers') or { json2.Any(map[string]json2.Any{}) }
	for name, value in j_object(&servers) {
		ls := decode_server_settings(&value)
		if !ls.enabled || language !in ls.languages { continue }
		mut found := false
		for i in 0 .. out.len {
			if out[i].name == name {
				found = true
				break
			}
		}
		if !found { out << custom_server(name, &ls) }
	}
	if s.text('languages.ruff.configurationDirectory').trim_space() != '' {
		for i in 0 .. out.len { if out[i].name == 'ruff' { out[i].require_root_marker = false } }
	}
	return out
}

pub fn server_command_paths(servers &[]LanguageServerConfig, root string, s &Settings) []CommandPath {
	mut out := []CommandPath{}
	for i in 0 .. servers.len {
		ls := s.server_settings(servers[i].name) or { continue }
		command := ls.command.trim_space()
		if !command.contains('/') && !command.contains('\\') { continue }
		path := setting_path(root, command) or { continue }
		out << CommandPath{ command: servers[i].command.clone(), path: path }
	}
	return out
}

pub fn with_custom_servers(mut langs []LanguageConfig, s &Settings) {
	servers := j_path(&s.values, 'languageServers') or { return }
	for name, value in j_object(&servers) {
		ls := decode_server_settings(&value)
		if ls.languages.len == 0 { continue }
		for i in 0 .. langs.len {
			if langs[i].id !in ls.languages { continue }
			mut found := false
			for j in 0 .. langs[i].language_servers.len {
				if langs[i].language_servers[j].name == name {
					found = true
					break
				}
			}
			if !found { langs[i].language_servers << custom_server(name, &ls) }
		}
	}
}

fn custom_server(name string, ls &LanguageServerSettings) LanguageServerConfig {
	command := ls.command.trim_space()
	hint := if command == '' {
		'Set the command of `${name}` in Settings › Language Servers'
	} else {
		'`${command}` was not found: install it, or set its path in Settings › Language Servers'
	}
	return LanguageServerConfig{ name: name.clone(), command: command.clone(), root_markers: ls.root_markers.clone(), install_hint: hint }
}

pub fn server_launch_overrides(mut cfg LanguageServerConfig, s &Settings) {
	ls := s.server_settings(cfg.name) or { return }
	if command := non_empty(ls.command) {
		cfg.command = command
		cfg.pinned = none
	}
	if args := ls.args { cfg.args = args.clone() }
	if os.file_ext(cfg.command).to_lower() == '.jar' {
		jar := cfg.command.clone()
		cfg.command = 'java'
		mut args := ['-jar', jar]
		args << cfg.args.clone()
		cfg.args = args
	}
}

pub fn server_protocol_overrides(mut cfg LanguageServerConfig, s &Settings) {
	ls := s.server_settings(cfg.name) or { return }
	for key, value in ls.env { cfg.env[key.clone()] = value.clone() }
	if features := ls.features { cfg.features = features.clone() }
	if kinds := ls.code_action_kinds { cfg.code_action_kinds = kinds.clone() }
	if ls.initialization_options !is json2.Null {
		mut astro_tsdk := []string{}
		if cfg.name == 'astro-ls' {
			if value := j_path(&cfg.initialization_options, 'typescript.tsdk') {
				if text := j_string(&value) { astro_tsdk << text }
			}
		}
		merge_init_options(mut cfg, j_clone(&ls.initialization_options))
		if astro_tsdk.len > 0 {
			set_init(mut cfg, 'typescript.tsdk', json2.Any(astro_tsdk[0].clone()))
		}
	}
	if ls.settings !is json2.Null {
		mut current := json2.Any(j_object(&cfg.settings))
		merge(mut current, j_clone(&ls.settings))
		cfg.settings = current
	}
}

pub fn configure_vue_module_resolution(mut cfg LanguageServerConfig, data_dir string) bool {
	current := j_path(&cfg.initialization_options, 'vtsls.tsserver.globalPlugins') or { return false }
	mut plugins := j_array(&current)
	mut vue_at := -1
	for i in 0 .. plugins.len {
		if plugin_name_at(plugins, i) == '@vue/typescript-plugin' {
			vue_at = i
			break
		}
	}
	if vue_at < 0 { return false }
	plugin := cfg.services.vue_resolution_plugin(data_dir) or { return false }
	name := j_text(&plugin, 'name')
	mut existing := -1
	for i in 0 .. plugins.len {
		if plugin_name_at(plugins, i) == name {
			existing = i
			break
		}
	}
	if existing >= 0 {
		plugins[existing] = j_clone(&plugin)
	} else {
		plugins.insert(vue_at + 1, j_clone(&plugin))
	}
	set_init(mut cfg, 'vtsls.tsserver.globalPlugins', json2.Any(plugins))
	return true
}

pub fn configure_path_aliases(mut cfg LanguageServerConfig, server_root string, data_dir string) bool {
	if cfg.name != 'vtsls' || !cfg.tsserver_project { return false }
	packages := cfg.services.alias_packages(server_root)
	if packages.len == 0 { return false }
	plugin := cfg.services.alias_plugin(data_dir, server_root, packages) or { return false }
	push_global_plugin(mut cfg, plugin)
	return true
}

pub fn configure_css_modules(mut cfg LanguageServerConfig, server_root string, location ?string) bool {
	if cfg.name != 'vtsls' || !cfg.tsserver_project || !cfg.services.css_enabled(server_root) {
		return false
	}
	path := location or { return false }
	mut plugin := json2.Any(map[string]json2.Any{})
	j_set_path(mut plugin, 'name', json2.Any('@css-modules-kit/ts-plugin'))
	j_set_path(mut plugin, 'location', json2.Any(path.clone()))
	j_set_path(mut plugin, 'languages', json_strings(['css']))
	j_set_path(mut plugin, 'enableForWorkspaceTypeScriptVersions', json2.Any(true))
	before := if cfg.services.vue_project(server_root) {
		?string(none)
	} else {
		?string('@vue/typescript-plugin')
	}
	insert_global_plugin(mut cfg, plugin, before)
	return true
}

fn push_global_plugin(mut cfg LanguageServerConfig, plugin json2.Any) {
	insert_global_plugin(mut cfg, plugin, none)
}

fn insert_global_plugin(mut cfg LanguageServerConfig, plugin json2.Any, before ?string) {
	current := j_path(&cfg.initialization_options, 'vtsls.tsserver.globalPlugins') or { json2.Any([]json2.Any{}) }
	name := j_get(&plugin, 'name') or { json2.Any(json2.Null{}) }
	mut plugins := []json2.Any{}
	for old in j_array(&current) {
		old_name := j_get(&old, 'name') or { json2.Any(json2.Null{}) }
		if old_name == name { continue }
		plugins << j_clone(&old)
	}
	mut at := plugins.len
	if wanted := before {
		for i in 0 .. plugins.len {
			if plugin_name_at(plugins, i) == wanted {
				at = i
				break
			}
		}
	}
	plugins.insert(at, plugin)
	set_init(mut cfg, 'vtsls.tsserver.globalPlugins', json2.Any(plugins))
}

pub fn drop_css_modules_route(mut servers []LanguageServerConfig) {
	mut kept := []LanguageServerConfig{}
	for i in 0 .. servers.len {
		if servers[i].name == 'vtsls' && 'tsconfig.json#cmkOptions.enabled' in servers[i].root_markers {
			continue
		}
		kept << servers[i].clone()
	}
	servers = kept.clone()
}

fn plugin_name_at(plugins &[]json2.Any, index int) string {
	for i, plugin in plugins { if i == index { return j_text(plugin, 'name') } }
	return ''
}

pub fn configure_tsconfig_plugins(mut cfg LanguageServerConfig, server_root string, data_dir string) bool {
	if cfg.name != 'vtsls' || !cfg.tsserver_project { return false }
	current := j_path(&cfg.initialization_options, 'vtsls.tsserver.globalPlugins') or { json2.Any([]json2.Any{}) }
	mut global_names := []string{}
	for plugin in j_array(&current) {
		if name := j_get(&plugin, 'name') {
			if text := j_string(&name) { global_names << text }
		}
	}
	mut declared := cfg.services.declared_plugins(server_root)
	for name in global_names { declared.delete(name) }
	location := cfg.services.plugin_probe(data_dir, server_root, declared) or { return false }
	set_init(mut cfg, 'typescript.tsserver.pluginPaths', json_strings([location]))
	return true
}
