module projecthost

import os
import sdkapply
import lspmanager
import x.json2

fn clone_optional_text(value ?string) ?string {
	if text := value { return text.clone() }
	return none
}

fn clone_path_map(paths &map[string][]string) map[string][]string {
	mut result := map[string][]string{}
	for key in paths.keys() { result[key.clone()] = paths[key].clone() }
	return result.clone()
}

pub fn server_from_lsp(config &lspmanager.LanguageServerConfig, services sdkapply.Services) ServerConfiguration {
	return ServerConfiguration(sdkapply.LanguageServerConfig{
		name:                    config.name.clone()
		command:                 config.command.clone()
		args:                    config.args.clone()
		env:                     config.env.clone()
		requires_env:            config.requires_env.clone()
		root_markers:            config.root_markers.clone()
		require_root_marker:     config.require_root_marker
		initialization_options:  sdkapply.j_clone(&config.initialization_options)
		settings:                sdkapply.j_clone(&config.settings)
		install_hint:            clone_optional_text(config.install_hint)
		connect:                 clone_optional_text(config.connect)
		fallback:                config.fallback
		replaces:                config.replaces.clone()
		features:                config.features.clone()
		code_action_kinds:       config.code_action_kinds.clone()
		max_java:                config.max_java
		launch_error:            clone_optional_text(config.launch_error)
		tsserver_project:        config.tsserver_project
		tsserver_project_extras: sdkapply.ProjectExtras{ extensions: config.tsserver_project_extras.extensions.clone(), paths: clone_path_map(&config.tsserver_project_extras.paths) }
		resync_on_configuration: config.resync_on_configuration
		display_name:            clone_optional_text(config.display_name)
		pinned:                  clone_optional_text(config.pinned)
		services:                services
	})
}

pub fn server_to_lsp(config &ServerConfiguration) lspmanager.LanguageServerConfig {
	return lspmanager.LanguageServerConfig{
		name:                    config.name.clone()
		command:                 config.command.clone()
		args:                    config.args.clone()
		env:                     config.env.clone()
		requires_env:            config.requires_env.clone()
		root_markers:            config.root_markers.clone()
		require_root_marker:     config.require_root_marker
		initialization_options:  sdkapply.j_clone(&config.initialization_options)
		settings:                sdkapply.j_clone(&config.settings)
		install_hint:            clone_optional_text(config.install_hint)
		connect:                 clone_optional_text(config.connect)
		fallback:                config.fallback
		replaces:                config.replaces.clone()
		features:                config.features.clone()
		code_action_kinds:       config.code_action_kinds.clone()
		max_java:                config.max_java
		launch_error:            clone_optional_text(config.launch_error)
		tsserver_project:        config.tsserver_project
		tsserver_project_extras: lspmanager.ProjectExtras{ extensions: config.tsserver_project_extras.extensions.clone(), paths: clone_path_map(&config.tsserver_project_extras.paths) }
		resync_on_configuration: config.resync_on_configuration
		display_name:            clone_optional_text(config.display_name)
		pinned:                  clone_optional_text(config.pinned)
	}
}

fn native_server_step(step ServerStep, mut config ServerConfiguration, context &ServerContext) ! {
	mut native := sdkapply.LanguageServerConfig(config).clone()
	settings := &context.settings.sdk
	match step {
		.launch_overrides { sdkapply.server_launch_overrides(mut native, settings) }
		.configure_server {
			sdkapply.configure_server(mut native, context.root.clone(), context.server_root.clone(), settings)
		}
		.vue_resolution {
			sdkapply.configure_vue_module_resolution(mut native, context.data_dir.clone())
		}
		.path_aliases {
			sdkapply.configure_path_aliases(mut native, context.server_root.clone(), context.data_dir.clone())
		}
		.css_modules {
			location := if context.paths.len > 0 {
				?string(context.paths[0].clone())
			} else {
				?string(none)
			}
			sdkapply.configure_css_modules(mut native, context.server_root.clone(), location)
		}
		.tsconfig_plugins {
			sdkapply.configure_tsconfig_plugins(mut native, context.server_root.clone(), context.data_dir.clone())
		}
		.python_extra_paths { sdkapply.configure_python_extra_paths(mut native, &context.paths) }
		.java_compiler {
			level := sdkapply.effective_java_language_level(context.root.clone(), context.server_root.clone(), settings)
			sdkapply.configure_java_compiler_with_level(mut native, context.data_dir.clone(), &context.settings.inspections, level)
		}
		.gradle_runtime {
			sdkapply.configure_gradle_runtime(mut native, context.root.clone(), context.server_root.clone(), settings)
		}
		.gradle_classpath { sdkapply.configure_gradle_classpath(mut native, &context.paths) }
		.maven_sources { sdkapply.configure_maven_sources(mut native, settings) }
		.protocol_overrides { sdkapply.server_protocol_overrides(mut native, settings) }
		.maven_import {
			files := if context.imports.explicit_files {
				?[]string(context.imports.build_files.clone())
			} else {
				?[]string(none)
			}
			sdkapply.configure_maven_import(mut native, context.root.clone(), &context.imports.excluded, &context.settings.excluded, files)
		}
		.gradle_import {
			linked := if context.settings.gradle.explicit_links {
				?[]string(context.settings.gradle.linked_projects.clone())
			} else {
				?[]string(none)
			}
			files := if context.imports.explicit_files {
				?[]string(context.imports.build_files.clone())
			} else {
				?[]string(none)
			}
			sdkapply.configure_gradle_import(mut native, linked, files)
		}
		else { return missing_server_step(step, mut config, context) }
	}
	config = ServerConfiguration(native)
}

fn native_python_interpreter(root &string, server_root &string, settings &Settings) []string {
	if python := sdkapply.python_server_interpreter(root.clone(), server_root.clone(), &settings.sdk) {
		return [python.clone()]
	}
	return []string{}
}

fn native_interpreter_paths(python &string, settings &Settings) []string {
	return sdkapply.interpreter_user_paths(python.clone(), &settings.sdk)
}

fn native_jdtls_invalid(root &string, settings &Settings) bool {
	sdkapply.jdtls_jdk(root.clone(), &settings.sdk) or { return true }
	return false
}

fn native_language_servers(language &string, defined &[]ServerConfiguration, settings &Settings) []ServerConfiguration {
	mut native := []sdkapply.LanguageServerConfig{}
	for index in 0 .. defined.len {
		owned := defined[index].clone()
		native << sdkapply.LanguageServerConfig(owned)
	}
	selected := sdkapply.language_servers(language.clone(), &native, &settings.sdk)
	mut result := []ServerConfiguration{}
	for config in selected { result << ServerConfiguration(config.clone()) }
	return result.clone()
}

fn install_lsp_hooks(project &Project, is_workspace bool) {
	project.cell.get().lsp.set_hook_context(ProjectHooks{ weak: project.cell.downgrade(), is_workspace: is_workspace })
}

pub fn (hooks &ProjectHooks) shared_workspace() bool {
	mut project := hooks.upgrade() or { return false }
	defer { project.drop() }
	return !hooks.is_workspace && project.settings().jdtls_shared
}

pub fn (hooks &ProjectHooks) configure(mut config lspmanager.LanguageServerConfig, server_root string) {
	mut project := hooks.upgrade() or { return }
	defer { project.drop() }
	settings := project.settings()
	mut native := server_from_lsp(&config, settings.sdk.services)
	project.configure_server_hook(mut native, &server_root)
	config = server_to_lsp(&native)
}

pub fn (hooks &ProjectHooks) prepare(config &lspmanager.LanguageServerConfig, server_root string, cancelled &lspmanager.CancellationToken) {
	mut project := hooks.upgrade() or { return }
	defer { project.drop() }
	settings := project.settings()
	mut native := server_from_lsp(config, settings.sdk.services)
	project.prepare_server_hook(mut native, &server_root, cancelled)
}

pub fn (hooks &ProjectHooks) servers(language string, defined []lspmanager.LanguageServerConfig) []lspmanager.LanguageServerConfig {
	mut project := hooks.upgrade() or { return []lspmanager.LanguageServerConfig{} }
	defer { project.drop() }
	settings := project.settings()
	mut native := []ServerConfiguration{}
	for config in defined { native << server_from_lsp(&config, settings.sdk.services) }
	mut selected := project.cell.get().services.language_servers(&language, &native, &settings)
	if language == 'css' && !project.cell.get().services.css_modules_available(&project.cell.get().data_dir) {
		mut clean := []sdkapply.LanguageServerConfig{}
		for config in selected { clean << sdkapply.LanguageServerConfig(config).clone() }
		sdkapply.drop_css_modules_route(mut clean)
		selected = []ServerConfiguration{}
		for config in clean { selected << ServerConfiguration(config.clone()) }
	}
	mut result := []lspmanager.LanguageServerConfig{}
	for config in selected { result << server_to_lsp(&config) }
	return result.clone()
}

pub fn (hooks &ProjectHooks) apply_edit(value json2.Any) bool {
	mut project := hooks.upgrade() or { return false }
	defer { project.drop() }
	project.operation(EngineRequest{ op: .document_apply_edit, root: project.root(), window: project.window(), text: value.str() }) or { return false }
	return true
}

pub fn (hooks &ProjectHooks) watch_roots(roots []string) {
	mut project := hooks.upgrade() or { return }
	defer { project.drop() }
	project.watch_for_language_servers(roots)
}

pub fn (hooks &ProjectHooks) candidates(query &lspmanager.CandidateQuery, cancelled &lspmanager.CancellationToken) lspmanager.CandidateFiles {
	mut project := hooks.upgrade() or { return lspmanager.CandidateFiles{} }
	defer { project.drop() }
	native := CandidateQuery{ root: query.root.clone(), word: query.word.clone(), languages: query.languages.clone(), skip: query.skip.clone(), limit: query.limit }
	found := project.reference_candidates(&native, cancelled)
	return lspmanager.CandidateFiles{ files: found.files.clone(), limit_hit: found.limit_hit }
}

pub fn (hooks &ProjectHooks) project_excludes() []string {
	mut project := hooks.upgrade() or { return []string{} }
	defer { project.drop() }
	return project.exclude_globs()
}

fn (p &Project) apply_server_step(step ServerStep, mut config ServerConfiguration, context &ServerContext) {
	p.cell.get().services.server_step(step, mut config, context) or {
		config.launch_error = err.msg()
		p.warning(err.msg())
	}
}

pub fn (p &Project) configure_server_hook(mut config ServerConfiguration, server_root &string) {
	workspace := p.cell.get().services.workspace(&p.cell.get().root) or { Workspace{} }
	mut member := []string{}
	mut deepest := -1
	if workspace.present {
		for root in workspace.projects {
			if within(server_root, &root) {
				depth := root.replace('\\', '/').split('/').len
				if depth > deepest {
					member = [root.clone()]
					deepest = depth
				}
			}
		}
	}
	root := if member.len > 0 { member[0].clone() } else { p.root() }
	settings := if member.len > 0 {
		p.cell.get().services.settings(&p.cell.get().config_dir, &root)
	} else {
		p.settings()
	}
	base_cache := p.build_cache_dir()
	cache := if member.len > 0 && root != p.cell.get().root {
		os.join_path(base_cache, project_key(&root))
	} else {
		base_cache.clone()
	}
	mut context := ServerContext{ root: root.clone(), server_root: server_root.clone(), window_root: p.root(), data_dir: p.cell.get().data_dir.clone(), cache_dir: cache, settings: settings.clone() }
	for step in [ServerStep.launch_overrides, .configure_server, .json_schemas, .ts_code_style,
		.vue_resolution, .path_aliases] {
		p.apply_server_step(step, mut config, &context)
	}
	context.paths = p.cell.get().services.css_modules_path(&p.cell.get().data_dir)
	p.apply_server_step(.css_modules, mut config, &context)
	context.paths = []string{}
	// Global plugins retain the IDE-managed copies before workspace tsconfig plugins are merged.
	p.apply_server_step(.tsconfig_plugins, mut config, &context)
	p.apply_server_step(.container_python, mut config, &context)
	if !settings.python_container {
		mut paths := python_dependency_roots(&settings, &root, &p.cell.get().services)
		python := p.cell.get().services.python_server_interpreter(&root, server_root, &settings)
		if python.len > 0 {
			paths << p.cell.get().services.interpreter_paths(&python[0], &settings)
		}
		context.paths = paths.clone()
		p.apply_server_step(.python_extra_paths, mut config, &context)
		context.paths = []string{}
	}
	if config.name == 'jdtls' {
		for step in [ServerStep.jdtls_skip_wrappers, .maven_profiles, .maven_offline] {
			p.apply_server_step(step, mut config, &context)
		}
	}
	p.apply_server_step(.cap_java_home, mut config, &context)
	if config.name == 'jdtls' {
		mut problem := []string{}
		p.cell.get().services.server_step(.formatter, mut config, &context) or { problem << err.msg() }
		mut state := <-p.cell.get().state
		changed := problem != state.formatter_problem
		state.formatter_problem = problem.clone()
		p.cell.get().state <- state
		if changed && problem.len > 0 {
			p.cell.get().services.emit(&Event{ kind: .notify, root: p.root(), window: p.window(), level: .warning, title: 'Java formatter configuration unavailable', body: [problem[0].clone()] })
		}
		for step in [ServerStep.java_source_paths, .project_structure] {
			p.apply_server_step(step, mut config, &context)
		}
		mut bundles := []string{}
		for kind in ['java-debug', 'usages', 'jvm-inspect', 'kotlin-bridge'] {
			bundles << p.cell.get().services.java_bundles(&p.cell.get().data_dir, &kind)
		}
		context.bundles = bundles.clone()
		context.min_java = p.cell.get().services.jdtls_min_java(&config) or {
			config.launch_error = err.msg()
			u32(0)
		}
		context.jdks = p.cell.get().services.java_jdks(context.min_java, &p.cell.get().data_dir)
		lombok := p.cell.get().services.lombok(&config, &context) or {
			p.warning(err.msg())
			LombokSelection{}
		}
		context.lombok = lombok.jar.clone()
		for message in lombok.problem { p.warning(message.clone()) }
		selected := sdkapply.jdtls_jdk(root.clone(), &settings.sdk) or {
			config.launch_error = err.msg()
			sdkapply.OptionalJdk{}
		}
		if jdk := selected.value { context.server_jdk = [jdk.clone()] }
		if jdk := sdkapply.module_jdk(root.clone(), server_root.clone(), &settings.sdk) {
			context.module_jdk = [jdk.clone()]
		}
		if level := sdkapply.effective_java_language_level(root.clone(), server_root.clone(), &settings.sdk) {
			context.language_level = [level.clone()]
		}
		for step in [ServerStep.java_compiler, .configure_jdtls, .gradle_runtime] {
			p.apply_server_step(step, mut config, &context)
		}
		mut dirs := [os.join_path(p.cell.get().data_dir.clone(), 'gradle')]
		cache_home := os.getenv('XDG_CACHE_HOME')
		if cache_home != '' {
			dirs << os.join_path(cache_home, 'openidea', 'gradle')
		} else if os.home_dir() != '' {
			dirs << os.join_path(os.home_dir(), '.cache', 'openidea', 'gradle')
		}
		context.paths = dirs.clone()
		p.apply_server_step(.gradle_classpath, mut config, &context)
		context.paths = []string{}
		p.apply_server_step(.maven_sources, mut config, &context)
		p.apply_server_step(.jdtls_launch_directly, mut config, &context)
	}
	p.apply_server_step(.protocol_overrides, mut config, &context)
	// User protocol overrides may set the PHP version that selects Intelephense storage.
	p.apply_server_step(.intelephense_storage, mut config, &context)
	if config.name == 'jdtls' {
		context.imports = jdtls_maven_import(&root, &settings, &p.cell.get().services)
		p.apply_server_step(.maven_import, mut config, &context)
		p.apply_server_step(.gradle_import, mut config, &context)
		p.apply_server_step(.own_temp, mut config, &context)
	}
}

pub fn (p &Project) prepare_server_hook(mut config ServerConfiguration, server_root &string, cancelled &lspmanager.CancellationToken) {
	if config.name != 'jdtls' || cancelled.is_cancelled() || p.is_closed() || !p.is_trusted() {
		return
	}
	settings := p.settings()
	context := ServerContext{ root: p.root(), server_root: server_root.clone(), window_root: p.root(), data_dir: p.cell.get().data_dir.clone(), cache_dir: p.build_cache_dir(), settings: settings.clone(), flag: settings.jdtls_jdk.trim_space() != '' || p.cell.get().services.configured_jdtls_invalid(&p.cell.get().root, &settings) }
	p.apply_server_step(.mark_jdtls_used, mut config, &context)
	if cancelled.is_cancelled() || p.is_closed() { return }
	p.cell.get().services.prepare_java(mut config, &context, cancelled) or {
		config.launch_error = err.msg()
		p.warning(err.msg())
	}
}

pub fn flutter_tool(project &Project, command &string) ?string {
	settings := project.settings()
	return sdkapply.tool_command(project.root(), &settings.sdk, command.clone())
}
