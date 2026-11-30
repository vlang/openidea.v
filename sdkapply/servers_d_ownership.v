module sdkapply

import os
import x.json2

const compose_schema_url = 'https://raw.githubusercontent.com/compose-spec/compose-go/v2.16.2/schema/compose-spec.json'

pub fn configure_server(mut cfg LanguageServerConfig, root string, server_root string, s &Settings) {
	cfg.services = s.services
	mut path_dirs := []string{}
	if custom := tool_command(root, s, cfg.command) {
		parent := parent_dir(custom)
		if os.is_file(join(parent.clone(), exe('node'))) { path_dirs << parent }
		cfg.command = custom
	}
	if cfg.command == 'java' {
		if jdk := project_jdk(root, s) {
			java := join(jdk.home, 'bin/' + exe('java'))
			if os.is_file(java) { cfg.command = java }
		}
	}
	name := cfg.name.clone()
	if name in python_servers {
		if python := python_server_interpreter(root, server_root, s) {
			match name {
				'basedpyright', 'pyright' {
					set_init(mut cfg, 'python.pythonPath', json2.Any(python.clone()))
				}
				'pylsp' {
					set_init(mut cfg, 'pylsp.plugins.jedi.environment', json2.Any(python.clone()))
				}
				'jedi-language-server' {
					set_init(mut cfg, 'workspace.environmentPath', json2.Any(python.clone()))
				}
				'djlsp' {
					if env := environment_of(python) {
						set_init(mut cfg, 'env_directories', json_strings([env]))
					}
				}
				else {}
			}
			if venv := venv_of(python) {
				cfg.env['VIRTUAL_ENV'] = venv.clone()
				path_dirs << join(venv, bin_dir())
			}
		}
	}
	if name == 'ruff' {
		selected := ruff_configuration(root, s.text('languages.ruff.configurationDirectory')) or {
			cfg.launch_error = err.msg()
			OptionalPath{}
		}
		if path := selected.value {
			set_settings(mut cfg, 'configuration', json2.Any(path.clone()))
		}
	}
	if name == 'yaml-language-server' { configure_compose_overrides(mut cfg, root, s) }
	if name == 'rust-analyzer' {
		if !s.flag('languages.rust.checkOnSave', true) {
			set_init(mut cfg, 'checkOnSave', json2.Any(false))
		}
		if command := non_empty(s.text('languages.rust.checkCommand')) {
			if command != 'check' { set_init(mut cfg, 'check.command', json2.Any(command)) }
		}
		args := s.text('languages.rust.rustfmtArgs').fields()
		if args.len > 0 { set_init(mut cfg, 'rustfmt.extraArgs', json_strings(args)) }
		if rust := rust_bin(root, s) {
			path_dirs << rust.bin.clone()
			if toolchain := rust.toolchain { cfg.env['RUSTUP_TOOLCHAIN'] = toolchain.clone() }
		}
		if source := setting_path(root, s.text('languages.rust.stdlib')) {
			cfg.env['RUST_SRC_PATH'] = source
		}
	}
	if name == 'gopls' {
		mut build := s.services.go_build(s)
		for key, value in s.services.go_modules(server_root, s) {
			j_set_path(mut build, 'env.' + key, json2.Any(value.clone()))
		}
		if s.flag('languages.go.gofumpt', false) {
			j_set_path(mut build, 'gofumpt', json2.Any(true))
		}
		mut settings := json2.Any(j_object(&cfg.settings))
		mut user_init := json2.Any(json2.Null{})
		if ls := s.server_settings(name.clone()) { user_init = j_clone(&ls.initialization_options) }
		for key in ['buildFlags', 'env', 'gofumpt'] {
			if _ := j_get(&settings, key.clone()) { continue }
			mut default_value := json2.Any(false)
			if key == 'buildFlags' { default_value = json2.Any([]json2.Any{}) }
			if key == 'env' { default_value = json2.Any(map[string]json2.Any{}) }
			if value := j_get(&user_init, key.clone()) {
				default_value = j_clone(&value)
			} else if value := j_get(&cfg.initialization_options, key.clone()) {
				default_value = j_clone(&value)
			}
			j_set_path(mut settings, key, default_value)
		}
		merge(mut settings, build)
		cfg.settings = settings
		if go_home := goroot(root, s) {
			path_dirs << join(go_home, 'bin')
			cfg.env['GOROOT'] = go_home.clone()
		}
		if go_path := setting_path(root, s.text('languages.go.gopath')) {
			cfg.env['GOPATH'] = go_path
		}
	}
	if name == 'jdtls' {
		for arg in s.text('languages.java.jdtlsVmArgs').fields() { cfg.args << '--jvm-arg=' + arg }
		file := maven_user_settings_for_m2e(root, s) or { setting_path(root, s.text('languages.java.maven.userSettings')) or { '' } }
		if file != '' {
			set_init(mut cfg, 'settings.java.configuration.maven.userSettings', json2.Any(file))
		}
		if global_settings := maven_global_settings(root, s) {
			set_init(mut cfg, 'settings.java.configuration.maven.globalSettings', json2.Any(global_settings))
		}
		if repo := maven_local_repository(root, s) {
			mut taken := false
			for i in 0 .. cfg.args.len {
				arg := cfg.args[i]
				if arg.starts_with('--jvm-arg=') {
					if arg.all_after('=').all_before('=') == '-Dmaven.repo.local' { taken = true }
				} else if i > 0 && cfg.args[i - 1] == '--jvm-arg' && arg.all_before('=') == '-Dmaven.repo.local' {
					taken = true
				}
			}
			if !taken { cfg.args << '--jvm-arg=-Dmaven.repo.local=' + repo }
		}
	}
	if name == 'java-analyzer' {
		if jdk := project_jdk(root, s) { set_init(mut cfg, 'jdkHome', json2.Any(jdk.home.clone())) }
		if repo := maven_local_repository(root, s) {
			set_init(mut cfg, 'maven.localRepository', json2.Any(repo))
		}
	}
	if lib := selected_tsdk(root, server_root, s) {
		match name {
			'vtsls' { set_init(mut cfg, 'typescript.tsdk', json2.Any(lib.clone())) }
			'typescript-language-server' {
				set_init(mut cfg, 'tsserver.path', json2.Any(join(lib, 'tsserver.js')))
			}
			else {}
		}
	}
	vue_command := setting_path(root, tool_path(s, 'vue-language-server')) or { 'vue-language-server' }
	mut vue_packages := []string{}
	if package := s.services.vue_package(vue_command, os.getenv('PATH')) { vue_packages << package }
	keep_vue := name == 'vtsls' && vue_packages.len > 0 && (s.services.vue_project(server_root) || s.services.vue_project(root))
	if name in ['vtsls', 'typescript-language-server'] && !keep_vue {
		if native := selected_native_tsdk(root, server_root, s) {
			cfg.command = native
			cfg.args = ['--lsp', '--stdio']
			cfg.display_name = 'TypeScript 7'
			cfg.initialization_options = json2.Any(json2.Null{})
			set_init(mut cfg, 'typescript.preferences.jsxAttributeCompletionStyle', json2.Any('auto'))
			set_init(mut cfg, 'javascript.preferences.jsxAttributeCompletionStyle', json2.Any('auto'))
			cfg.tsserver_project = false
			return
		}
	}
	if name == 'vtsls' && vue_packages.len > 0 {
		mut plugin := json2.Any(map[string]json2.Any{})
		j_set_path(mut plugin, 'name', json2.Any('@vue/typescript-plugin'))
		j_set_path(mut plugin, 'location', json2.Any(vue_packages[0].clone()))
		j_set_path(mut plugin, 'languages', json_strings(['vue']))
		j_set_path(mut plugin, 'enableForWorkspaceTypeScriptVersions', json2.Any(true))
		set_init(mut cfg, 'vtsls.tsserver.globalPlugins', json2.Any([plugin]))
		cfg.tsserver_project_extras.extensions = ['vue']
		set_init(mut cfg, 'typescript.tsserver.useSyntaxServer', json2.Any('never'))
		set_init(mut cfg, 'typescript.tsserver.maxTsServerMemory', json2.Any(8192))
		if has_ts_config_ancestor(server_root) {
			set_init(mut cfg, 'typescript.disableAutomaticTypeAcquisition', json2.Any(true))
		}
	}
	memory := s.number('languages.typescript.tsserverMaxMemory')
	if name == 'vtsls' && memory > 0 {
		set_init(mut cfg, 'typescript.tsserver.maxTsServerMemory', json2.Any(memory))
	}
	if name == 'vtsls' && cfg.tsserver_project && !has_ts_config_ancestor(server_root) {
		mut nodes := []string{}
		if dir := node_dir(root, s) {
			node := join(dir, exe('node'))
			if os.is_file(node) { nodes << node }
		}
		if nodes.len == 0 {
			if node := which('node') { nodes << node }
		}
		node := if nodes.len > 0 { ?string(nodes[0].clone()) } else { ?string(none) }
		mut paths := s.services.vue_cli_paths(server_root, node)
		for key, values in s.services.path_aliases(server_root) {
			paths[key.clone()] = values.clone()
		}
		cfg.tsserver_project_extras.paths = paths
	}
	if name == 'vue-language-server' { configure_vue_typescript(mut cfg, root, server_root, s) }
	if name == 'intelephense' {
		if level := s.services.php_level(root, s) {
			set_init(mut cfg, 'environment.phpVersion', json2.Any(level))
		}
		if stubs := s.services.php_stubs(root, s) {
			set_init(mut cfg, 'stubs', json_strings(stubs))
		}
		paths := s.services.php_includes(root, s)
		if paths.len > 0 { set_init(mut cfg, 'environment.includePaths', json_strings(paths)) }
	}
	if dir := node_dir(root, s) { path_dirs << dir }
	if dir := php_dir(root, s) { path_dirs << dir }
	if name == 'ruby-lsp' {
		if ruby := ruby_interpreter(root, s) {
			path_dirs << s.services.ruby_gem_bins(ruby, server_root)
		}
	}
	if path_dirs.len > 0 { cfg.env['PATH'] = path_with(path_dirs) }
	if name == 'ngserver' { configure_angular(mut cfg, root, server_root, s) }
	if name in ['astro-ls', 'mdx-language-server', 'arduino-language-server'] {
		s.services.configure_extra(mut cfg, root, server_root, s)
	}
	if name == 'biome' && cfg.command == 'biome' {
		if bin := project_bin('biome', root, server_root) { cfg.command = bin }
	}
}

fn has_ts_config_ancestor(root string) bool {
	for dir in ancestors(root) {
		if os.is_file(join(dir.clone(), 'tsconfig.json')) || os.is_file(join(dir, 'jsconfig.json')) {
			return true
		}
	}
	return false
}

fn selected_tsdk(root string, server_root string, s &Settings) ?string {
	if lib := tsdk(server_root, s) { return lib }
	return tsdk(root, s)
}

fn selected_native_tsdk(root string, server_root string, s &Settings) ?string {
	if lib := native_tsdk(server_root, s) { return lib }
	return native_tsdk(root, s)
}

fn configure_compose_overrides(mut cfg LanguageServerConfig, root string, s &Settings) {
	value := j_path(&s.values, 'files.composeFileOverrides') or { return }
	overrides := j_object(&value)
	if overrides.len == 0 { return }
	mut settings := json2.Any(j_object(&cfg.settings))
	mut yaml := object_entry(&settings, 'yaml')
	mut schemas := object_entry(&yaml, 'schemas')
	existing := j_get(&schemas, compose_schema_url) or { json2.Any([]json2.Any{}) }
	if !j_is_array(&existing) && existing !is string { return }
	mut entries := j_array(&existing)
	if single := j_string(&existing) { entries << json2.Any(single) }
	for path, status in overrides {
		normalized := join(root, path).replace('\\', '/')
		status_text := j_string(&status) or { continue }
		item := if status_text == 'excluded' {
			'!' + normalized
		} else if status_text == 'kept' {
			normalized.clone()
		} else {
			continue
		}
		if !json_array_contains_text(entries, item.clone()) { entries << json2.Any(item) }
	}
	mut schema_object := j_object(&schemas)
	// Transfer an explicit owned array copy into the schema's JSON payload.
	j_insert(mut schema_object, compose_schema_url, json2.Any(entries.clone()))
	schemas = json2.Any(schema_object)
	j_set_path(mut yaml, 'schemas', schemas)
	j_set_path(mut settings, 'yaml', yaml)
	cfg.settings = settings
}

fn json_array_contains_text(values &[]json2.Any, wanted string) bool {
	for value in values {
		if text := j_string(value) {
			if text == wanted { return true }
		}
	}
	return false
}

fn configure_vue_typescript(mut cfg LanguageServerConfig, root string, server_root string, s &Settings) {
	mut selected := []string{}
	if lib := selected_tsdk(root, server_root, s) {
		if s.services.has_ts_api(lib) { selected << lib }
	}
	mut packages := []string{}
	if package := s.services.vue_package(cfg.command, os.getenv('PATH')) { packages << package }
	mut own := false
	if packages.len > 0 {
		if _ := s.services.own_typescript(packages[0]) { own = true }
	}
	if selected.len == 0 && !own {
		lib := s.services.workspace_typescript(server_root) or { s.services.workspace_typescript(root) or { '' } }
		if lib != '' && s.services.has_ts_api(lib) { selected << lib }
	}
	if selected.len > 0 {
		cfg.args << '--tsdk=' + selected[0]
	} else if !own && packages.len > 0 {
		cfg.launch_error = 'Vue language server requires a TypeScript language-service library; install TypeScript or select a compatible TypeScript version'
	}
}

fn configure_angular(mut cfg LanguageServerConfig, root string, server_root string, s &Settings) {
	path := cfg.env['PATH'] or { os.getenv('PATH') }
	bin := find_command(cfg.command, path.clone(), server_root) or { return }
	package := s.services.angular_package(bin, path, server_root, cfg.env.clone()) or {
		cfg.launch_error = 'Angular language server package was not found for ${bin}'
		return
	}
	if package.contains(',') {
		cfg.launch_error = 'Angular language server package path contains a comma: ${package}'
		return
	}
	cfg.command = bin.clone()
	probes := if server_root.contains(',') { package.clone() } else { package + ',' + server_root }
	cfg.args << ['--ngProbeLocations', probes.clone(), '--tsProbeLocations', probes.clone()]
	if lib := selected_tsdk(root, server_root, s) { cfg.args << ['--tsdk', lib] }
	if version := s.services.angular_core_version(server_root) {
		cfg.args << s.services.angular_version_args(version)
	}
}
