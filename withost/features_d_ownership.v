module withost

import pluginapi
import time

pub fn (s &StoreData) replace_decorations(path string, set_id string, items []pluginapi.Decoration) ! {
	s.require_named('project.read') or { return err }
	if items.len > 10000 { return invalid('at most 10000 decorations per file') }
	real := s.decoration_path(&path) or { return err }
	scope := pluginapi.Scope{ present: true, window: real }
	s.host().decorations(&scope, &set_id, items) or { return err }
}

pub fn (s &StoreData) decorations_set(path string, set_id string, items []pluginapi.Decoration) ! {
	mut out := []pluginapi.Decoration{}
	for d in items {
		out << pluginapi.Decoration{ range: core_range(d.range), style: d.style.clone(), hover: opt_clip(d.hover, 2147483647), after: opt_clip(d.after, 2147483647) }
	}
	s.replace_decorations(path, set_id, out) or { return err }
}

pub fn (s &StoreData) decorations_set_markdown(path string, set_id string, items []pluginapi.Decoration) ! {
	mut out := []pluginapi.Decoration{}
	for d in items {
		mut converted := d.clone()
		converted.colors = none
		out << converted
	}
	s.replace_decorations(path, set_id, out) or { return err }
}

pub fn (s &StoreData) decorations_set_styled(path string, set_id string, items []pluginapi.Decoration) ! {
	s.replace_decorations(path, set_id, items) or { return err }
}

pub fn (s &StoreData) decorations_clear(set_id string) ! {
	s.require_named('project.read') or { return err }
	scope := pluginapi.Scope{}
	s.host().decorations(&scope, &set_id, []pluginapi.Decoration{}) or { return err }
}

pub fn (s &StoreData) decorations_set_file(path string, set_id string, item pluginapi.FileDecoration) ! {
	s.require_named('project.read') or { return err }
	real := s.decoration_path(&path) or { return err }
	scope := pluginapi.Scope{ present: true, window: real }
	converted := pluginapi.FileDecoration{ badge: item.badge, style: item.style, tooltip: item.tooltip }
	s.host().file_decorations(&scope, &set_id, converted) or { return err }
}

pub fn (s &StoreData) decorations_clear_file(set_id string) ! {
	s.require_named('project.read') or { return err }
	scope := pluginapi.Scope{}
	s.host().file_decorations(&scope, &set_id, none) or { return err }
}

pub fn (s &StoreData) decorations_set_file_note(path string, set_id string, note string, tooltip ?string) ! {
	s.require_named('project.read') or { return err }
	real := s.decoration_path(&path) or { return err }
	scope := pluginapi.Scope{ present: true, window: real }
	s.host().file_decorations(&scope, &set_id, pluginapi.FileDecoration{ note: note, tooltip: tooltip }) or { return err }
}

pub fn (s &StoreData) decorations_set_file_icon(path string, set_id string, icon string, tooltip ?string) ! {
	s.require_named('project.read') or { return err }
	real := s.decoration_path(&path) or { return err }
	scope := pluginapi.Scope{ present: true, window: real }
	s.host().file_decorations(&scope, &set_id, pluginapi.FileDecoration{ icon: icon, tooltip: tooltip }) or { return err }
}

pub fn (s &StoreData) decorations_set_file_icons(set_id string, items []pluginapi.FileIcon) ! {
	s.require_named('project.read') or { return err }
	if items.len > 10000 { return invalid('at most 10000 file icons per set') }
	mut out := []pluginapi.FileIcon{}
	for item in items {
		real := s.decoration_path(&item.path) or { return err }
		out << pluginapi.FileIcon{ path: real, icon: item.icon.clone() }
	}
	s.host().file_icon_decorations(&set_id, out) or { return err }
}

pub fn (s &StoreData) register_plugin_run_target(project Resource, target RunTarget) ! {
	s.require_program(&target.program) or { return err }
	root := s.project_root(project) or { return err }
	generation := if s.host().pkg.manifest.api_minor >= 18 {
		?u64(s.projects_table[project.id].generation)
	} else {
		none
	}
	s.services.register_run_target(&root, target, generation) or { return err }
}

pub fn (s &StoreData) run_target_register(project Resource, target LegacyRunTarget) ! {
	mut commands := []RunCommandOverride{}
	for c in target.commands {
		commands << RunCommandOverride{ name: c.name.clone(), args: c.args.clone(), workdir_args: none }
	}
	s.register_plugin_run_target(project, RunTarget{ id: target.id, name: target.name, program: target.program, args: target.args, workdir_args: target.workdir_args, container_root: target.container_root, commands: commands }) or { return err }
}

pub fn (s &StoreData) run_target_register_with_overrides(project Resource, target RunTarget) ! {
	s.register_plugin_run_target(project, target) or { return err }
}

pub fn (s &StoreData) run_target_unregister(project Resource, id string) ! {
	root := s.project_root(project) or { return err }
	s.host().unregister_run_target(&root, &id)
}

pub fn (s &StoreData) run_start(config string, args []string, debug bool) !string {
	return s.run_start_with_options(config, args, pluginapi.RunStartOptions{ debug: debug }) or { return err }
}

pub fn (s &StoreData) run_start_with_options(config string, args []string, options pluginapi.RunStartOptions) !string {
	s.require_window() or { return err }
	if args.len > max_args { return invalid('invalid run arguments') }
	for arg in args {
		if arg.len > max_arg_bytes || arg.contains('\x00') {
			return invalid('invalid run arguments')
		}
	}
	return s.host().start_run(&s.invocation.client.window, &config, args, options, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) database_upsert_source(project Resource, source DataSource) ! {
	s.require_named('database.sources') or { return err }
	root := s.project_root(project) or { return err }
	s.services.database_upsert(&root, source) or { return err }
}

pub fn (s &StoreData) database_remove_source(project Resource, id string) ! {
	s.require_named('database.sources') or { return err }
	root := s.project_root(project) or { return err }
	s.host().database_remove(&root, &id) or { return err }
}

pub fn (s &StoreData) database_sources(project Resource) ![]string {
	s.require_named('database.sources') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().database_sources(&root) or { return err }
}

pub fn (s &StoreData) database_set_credential(project Resource, id string, password string) ! {
	s.require_named('database.sources') or { return err }
	if password.len > 64 << 10 { return invalid('credential exceeds 64 KiB') }
	root := s.project_root(project) or { return err }
	s.host().database_credential(&root, &id, password) or { return err }
}

pub fn (mut s StoreData) database_connect(project Resource, id string) ! {
	s.require_named('database.sources') or { return err }
	s.require_window() or { return err }
	root := s.project_root(project) or { return err }
	started := time.sys_mono_now()
	defer { s.exclude_wait(started) }
	s.host().database_connect(&root, &s.invocation.client.window, &id, &s.cancel, 180 * time.second) or { return err }
}

pub fn (mut s StoreData) lsp_call(project Resource, server string, method string, params ?string, notify bool) !string {
	s.require_named('lsp:${server}') or { return err }
	if method.len > max_lsp_method {
		return invalid('method exceeds 256 bytes or params exceed 1 MiB')
	}
	scope := opt_scope(params)
	if scope.window.len > max_lsp_params {
		return invalid('method exceeds 256 bytes or params exceed 1 MiB')
	}
	root := s.project_root(project) or { return err }
	return s.host().lsp_request(&root, &server, &method, &scope, notify, &s.cancel, s.io_timeout()) or {
		s.grant_io_error_grace()
		return err
	}
}

pub fn (mut s StoreData) lsp_request(project Resource, server string, method string, params ?string) !string {
	return s.lsp_call(project, server, method, params, false) or { return err }
}

pub fn (mut s StoreData) lsp_notify(project Resource, server string, method string, params ?string) ! {
	s.lsp_call(project, server, method, params, true) or { return err }
}

pub fn (s &StoreData) contributions(point string) ![]pluginapi.ExtensionContribution {
	name := clip(&point, 128)
	return s.host().extension_contributions(&name) or { return err }
}

pub fn (s &StoreData) stdio_command() ?[]string {
	if !s.invocation.client.present { return none }
	return s.host().mcp_stdio_command(&s.invocation.client.window)
}

pub fn (s &StoreData) fork_session(agent string, session_id string, cwd string) !string {
	s.require_named('agents') or { return err }
	s.require_window() or { return err }
	return s.host().fork_agent_session(&s.invocation.client.window, &agent, &session_id, &cwd) or { return err }
}
