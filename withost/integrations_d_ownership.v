module withost

import time

pub fn content_action_from(value ContentAction) ContentAction { return value }

pub fn content_tab_from(value ContentTab) ContentTab { return value }

pub fn content_diff_from(value ContentDiff) ContentDiff { return value }

pub fn file_diff_from(value FileDiff) FileDiff { return value }

pub fn content_reply_from(value ContentReply) ContentReply { return value }

pub fn (s &StoreData) open_keyed_terminal(key string, title string, cmd ProcessCommand, cwd MaybeString) !string {
	s.require_window() or { return err }
	command := s.command(cmd) or { return err }
	client := s.window() or { return err }
	return s.host.get().open_terminal_session(&s.host.get().context, &client, key, title, command, &cwd, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) open_terminal_session(key string, title string, cmd ProcessCommand) !string {
	return s.open_keyed_terminal(key, title, cmd, MaybeString{}) or { return err }
}

pub fn (s &StoreData) open_terminal_session_in(key string, title string, cmd ProcessCommand, cwd string) !string {
	what := 'views.open-terminal-session-in'
	s.host.get().require_api(&s.host.get().context, &what, 18) or { return err }
	return s.open_keyed_terminal(key, title, cmd, some(cwd)) or { return err }
}

pub fn (s &StoreData) write_terminal(key string, text string) ! {
	s.require_window() or { return err }
	if text.len > max_stdin_bytes { return invalid('terminal write too large') }
	client := s.window() or { return err }
	s.host.get().write_terminal(&s.host.get().context, &client, &key, text, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) open_content_tab(tab ContentTab) ! {
	s.require_window() or { return err }
	client := s.window() or { return err }
	s.host.get().open_content_tab(&s.host.get().context, &client, content_tab_from(tab), &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) open_diff(diff ContentDiff, file_name MaybeString) ! {
	s.require_window() or { return err }
	client := s.window() or { return err }
	value := content_diff_from(diff)
	converted := FileDiff{
		left:        value.left.clone()
		right:       value.right.clone()
		left_label:  if x := value.left_label {
			x.clone()
		} else {
			none
		}
		right_label: if x := value.right_label { x.clone() } else { none }
		title:       if x := value.title {
			x.clone()
		} else {
			none
		}
	}
	s.host.get().open_diff(&s.host.get().context, &client, converted, &file_name) or { return err }
}

pub fn (s &StoreData) open_file_diff(diff FileDiff, file_name MaybeString) ! {
	s.require_window() or { return err }
	client := s.window() or { return err }
	s.host.get().open_diff(&s.host.get().context, &client, file_diff_from(diff), &file_name) or { return err }
}

pub fn (s &StoreData) reply_content_tab(request_id string, reply ContentReply) ! {
	s.require_window() or { return err }
	client := s.window() or { return err }
	s.host.get().reply_content_tab(&s.host.get().context, &client, &request_id, content_reply_from(reply)) or { return err }
}

pub fn (s &StoreData) view_refresh(view string) ! {
	id := clip(view, 64)
	s.host.get().refresh_view(&s.host.get().context, &id) or { return err }
}

pub fn (s &StoreData) view_reveal(view string) ! {
	s.require_interactive() or { return err }
	id := clip(view, 64)
	client := s.client()
	s.host.get().reveal_view(&s.host.get().context, &client, &id) or { return err }
}

pub fn (s &StoreData) view_post_message(view string, message string) ! {
	if message.len > max_view_message {
		return invalid('messages are limited to ${max_view_message} bytes')
	}
	id := clip(view, 64)
	s.host.get().post_view_message(&s.host.get().context, &id, message) or { return err }
}

pub fn (s &StoreData) open_terminal(title string, program string, args []string) ! {
	s.require(Capability{ kind: .process, value: program.clone() }) or { return err }
	if args.len > 256 { return invalid('too many or too long arguments') }
	for arg in args { if arg.len > 4096 { return invalid('too many or too long arguments') } }
	cwd := MaybeString{ value: if root := s.invocation.workspace_root { root.clone() } else { none } }
	client := s.client()
	s.host.get().open_terminal(&s.host.get().context, &client, clip(title, max_title), &program, args, &cwd) or { return err }
}

fn log_line(s &string, max_chars int) bool {
	return s.len > 0 && s.runes().len <= max_chars && !s.contains('\x00') && !s.contains('\r') && !s.contains('\n')
}

fn log_args(args &[]string) bool {
	for a in *args { if a.len > 4096 || a.contains('\x00') { return false } }
	return true
}

pub fn check_log_tab(key &string, title &string, log &ServiceLog) ! {
	if !log_line(key, 128) || !log_line(title, 256) {
		return invalid("a log tab's key (at most 128 characters) and title (256) are one nonempty line")
	}
	if !log_line(&log.program, 256) || log.program.trim_space() != log.program {
		return invalid('${log.program} is not a program name')
	}
	if log.toggles.len > 32 {
		return invalid('at most 32 toggles, with unique ids (at most 64 characters) and labels (128)')
	}
	mut ids := map[string]bool{}
	mut total := log.args.len
	for toggle in log.toggles {
		if !log_line(&toggle.id, 64) || !log_line(&toggle.label, 128) || toggle.id in ids {
			return invalid('at most 32 toggles, with unique ids (at most 64 characters) and labels (128)')
		}
		ids[toggle.id] = true
		total += toggle.args.len
	}
	if total > 256 || !log_args(&log.args) {
		return invalid('at most 256 arguments in all, of at most 4096 bytes each')
	}
	for toggle in log.toggles {
		if !log_args(&toggle.args) {
			return invalid('at most 256 arguments in all, of at most 4096 bytes each')
		}
	}
}

pub fn (s &StoreData) open_log_tab(key string, title string, log ServiceLog) ! {
	s.require_interactive() or { return err }
	s.require(Capability{ kind: .process, value: log.program.clone() }) or { return err }
	check_log_tab(&key, &title, &log) or { return err }
	client := s.invocation.client or { return invalid('a log tab opens from a command or event of a window') }
	s.host.get().open_log_tab(&s.host.get().context, &client, key, title, log) or { return err }
}

pub fn (s &StoreData) open_location(path string, line u32, column u32) ! {
	builtin := s.builtin_read_roots()
	client := s.client()
	if real := s.sandbox.resolve(&s.sandbox.context, .granted, &[]string{}, &builtin, &path) {
		s.require_interactive() or { return err }
		s.host.get().open_location(&s.host.get().context, &client, &real, line, column) or { return err }
		return
	}
	s.require(Capability{ kind: .project_read }) or { return err }
	root := s.invocation.workspace_root or { return invalid('no project is open in this window') }
	real := s.sandbox.resolve(&s.sandbox.context, .read_root, &[root.clone()], &[]Capability{}, &path) or { return invalid(err.msg()) }
	s.host.get().open_location(&s.host.get().context, &client, &real, line, column) or { return err }
}

pub fn (s &StoreData) settings_get(key string) !MaybeString {
	root := if s.invocation.global_settings {
		MaybeString{}
	} else {
		MaybeString{ value: if r := s.invocation.workspace_root { r.clone() } else { none } }
	}
	id := clip(key, 128)
	return s.host.get().setting(&s.host.get().context, &root, &id) or { return err }
}

pub fn (s &StoreData) settings_open(page ?string) ! {
	s.open_settings(SettingsTarget{ page: if p := page { clip(p.clone(), 128) } else { none } }) or { return err }
}

pub fn (s &StoreData) settings_open_permissions() ! {
	s.open_settings(SettingsTarget{ permissions: true }) or { return err }
}

pub fn (s &StoreData) open_settings(target SettingsTarget) ! {
	s.require_interactive() or { return err }
	client := s.client()
	s.host.get().open_settings(&s.host.get().context, &client, target) or { return err }
}

pub fn (s &StoreData) register_plugin_run_target(project Handle, target RunTarget) ! {
	s.require(Capability{ kind: .process, value: target.program.clone() }) or { return err }
	p := s.resource(project, .project) or { return err }
	what := 'project.generation'
	mut generation := ?u64(none)
	if _ := s.host.get().require_api(&s.host.get().context, &what, 18) {
		generation = p.project.generation
	}
	s.host.get().register_run_target(&s.host.get().context, &p.project.root, target, generation) or { return err }
}

pub fn (s &StoreData) run_target_register(project Handle, target RunTarget) ! {
	mut converted := target
	for mut command in converted.commands { command.workdir_args = none }
	s.register_plugin_run_target(project, converted) or { return err }
}

pub fn (s &StoreData) run_target_register_with_overrides(project Handle, target RunTarget) ! {
	s.register_plugin_run_target(project, target) or { return err }
}

pub fn (s &StoreData) run_target_unregister(project Handle, id string) ! {
	p := s.resource(project, .project) or { return err }
	s.host.get().unregister_run_target(&s.host.get().context, &p.project.root, &id) or { return err }
}

pub fn (s &StoreData) run_start(config string, args []string, debug bool) !string {
	return s.run_start_with_options(config, args, RunStartOptions{ debug: debug }) or { return err }
}

pub fn (s &StoreData) run_start_with_options(config string, args []string, options RunStartOptions) !string {
	s.require_window() or { return err }
	if args.len > max_args { return invalid('invalid run arguments') }
	for arg in args {
		if arg.len > max_arg_bytes || arg.contains('\x00') {
			return invalid('invalid run arguments')
		}
	}
	client := s.window() or { return err }
	return s.host.get().start_run(&s.host.get().context, &client, &config, args, options, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) output_append(channel string, text string) ! {
	value := some(text)
	s.host.get().output_write(&s.host.get().context, &channel, &value) or { return err }
}

pub fn (s &StoreData) output_clear(channel string) ! {
	s.host.get().output_write(&s.host.get().context, &channel, &MaybeString{}) or { return err }
}

pub fn (s &StoreData) output_reveal(channel string) ! {
	s.require_window() or { return err }
	client := s.window() or { return err }
	s.host.get().output_reveal(&s.host.get().context, &client, &channel) or { return err }
}

pub fn diagnostics_from_wit(items []Diagnostic, source &string) []CoreDiagnostic {
	mut result := []CoreDiagnostic{}
	for d in items[..min(items.len, max_diagnostics)] {
		result << CoreDiagnostic{
			range:       core_range(d.range)
			severity:    d.severity
			message:     clip(d.message.clone(), 4096)
			source:      if x := d.source {
				clip(x.clone(), 128)
			} else {
				source.clone()
			}
			code:        if x := d.code { clip(x.clone(), 128) } else { none }
			unnecessary: 'unnecessary' in d.tags
			deprecated:  'deprecated' in d.tags
			server:      source.clone()
		}
	}
	return result
}

pub fn diagnostic_to_wit(d CoreDiagnostic) Diagnostic {
	mut tags := []string{}
	if d.unnecessary { tags << 'unnecessary' }
	if d.deprecated { tags << 'deprecated' }
	return Diagnostic{
		range:    range_to_wit(&d.range)
		severity: d.severity
		message:  d.message.clone()
		code:     if x := d.code {
			x.clone()
		} else {
			none
		}
		source:   if x := d.source { x.clone() } else { none }
		tags:     tags
		related:  []
	}
}

pub fn (s &StoreData) diagnostics_problems(path MaybeString) ![]WitFileProblems {
	s.require(Capability{ kind: .project_read }) or { return err }
	client := s.window() or { return err }
	mut real := MaybeString{}
	if p := path.value {
		root := s.invocation.workspace_root or { return invalid('no project in this window') }
		resolved := s.sandbox.resolve(&s.sandbox.context, .new_root, &[root.clone()], &[]Capability{}, &p) or { return invalid(err.msg()) }
		real = some(resolved)
	}
	values := s.host.get().problems(&s.host.get().context, &client, &real) or { return err }
	mut result := []WitFileProblems{}
	for f in values {
		mut diagnostics := []Diagnostic{}
		for d in f.diagnostics { diagnostics << diagnostic_to_wit(d.clone()) }
		result << WitFileProblems{ path: f.path.clone(), source: f.source.clone(), diagnostics: diagnostics }
	}
	return result
}

pub fn (s &StoreData) diagnostics_publish(path string, items []Diagnostic) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	s.host.get().publish_diagnostics(&s.host.get().context, &path, diagnostics_from_wit(items, &s.plugin_id)) or { return err }
}

pub fn (s &StoreData) replace_decorations(path string, set_id string, items []Decoration) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	if items.len > 10000 { return invalid('at most 10000 decorations per file') }
	real := some(s.decoration_path(&path) or { return err })
	s.host.get().decorations(&s.host.get().context, &real, &set_id, items) or { return err }
}

pub fn (s &StoreData) decorations_set(path string, set_id string, items []Decoration) ! {
	mut converted := items.clone()
	for mut d in converted {
		d.markdown_hover = none
		d.colors = none
	}
	s.replace_decorations(path, set_id, converted) or { return err }
}

pub fn (s &StoreData) decorations_set_markdown(path string, set_id string, items []Decoration) ! {
	mut converted := items.clone()
	for mut d in converted { d.colors = none }
	s.replace_decorations(path, set_id, converted) or { return err }
}

pub fn (s &StoreData) decorations_set_styled(path string, set_id string, items []Decoration) ! {
	s.replace_decorations(path, set_id, items) or { return err }
}

pub fn (s &StoreData) decorations_clear(set_id string) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	s.host.get().decorations(&s.host.get().context, &MaybeString{}, &set_id, []) or { return err }
}

pub fn (s &StoreData) decorations_set_file(path string, set_id string, item FileDecoration) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	real := some(s.decoration_path(&path) or { return err })
	mut checked := item
	checked.note = none
	checked.icon = none
	s.host.get().file_decorations(&s.host.get().context, &real, &set_id, checked) or { return err }
}

pub fn (s &StoreData) decorations_clear_file(set_id string) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	s.host.get().file_decorations(&s.host.get().context, &MaybeString{}, &set_id, none) or { return err }
}

pub fn (s &StoreData) decorations_set_file_note(path string, set_id string, note string, tooltip ?string) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	real := some(s.decoration_path(&path) or { return err })
	s.host.get().file_decorations(&s.host.get().context, &real, &set_id, FileDecoration{ note: note, tooltip: tooltip }) or { return err }
}

pub fn (s &StoreData) decorations_set_file_icon(path string, set_id string, icon string, tooltip ?string) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	real := some(s.decoration_path(&path) or { return err })
	s.host.get().file_decorations(&s.host.get().context, &real, &set_id, FileDecoration{ icon: icon, tooltip: tooltip }) or { return err }
}

pub fn (s &StoreData) decorations_set_file_icons(set_id string, items []FileIcon) ! {
	s.require(Capability{ kind: .project_read }) or { return err }
	if items.len > 10000 { return invalid('at most 10000 file icons per set') }
	mut resolved := []FileIcon{}
	for pair in items {
		real := s.decoration_path(&pair.path) or { return err }
		resolved << FileIcon{ path: real, icon: pair.icon.clone() }
	}
	s.host.get().file_icon_decorations(&s.host.get().context, &set_id, resolved) or { return err }
}

pub fn (s &StoreData) database_upsert_source(project Handle, source DataSource) ! {
	s.require(Capability{ kind: .database_sources }) or { return err }
	p := s.resource(project, .project) or { return err }
	s.host.get().database_upsert(&s.host.get().context, &p.project.root, source) or { return err }
}

pub fn (s &StoreData) database_remove_source(project Handle, id string) ! {
	s.require(Capability{ kind: .database_sources }) or { return err }
	p := s.resource(project, .project) or { return err }
	s.host.get().database_remove(&s.host.get().context, &p.project.root, &id) or { return err }
}

pub fn (s &StoreData) database_sources(project Handle) ![]string {
	s.require(Capability{ kind: .database_sources }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().database_sources(&s.host.get().context, &p.project.root) or { return err }
}

pub fn (s &StoreData) database_set_credential(project Handle, id string, password string) ! {
	s.require(Capability{ kind: .database_sources }) or { return err }
	if password.len > 64 << 10 { return invalid('credential exceeds 64 KiB') }
	p := s.resource(project, .project) or { return err }
	s.host.get().database_credential(&s.host.get().context, &p.project.root, &id, password) or { return err }
}

pub fn (mut s StoreData) database_connect(project Handle, id string) ! {
	s.require(Capability{ kind: .database_sources }) or { return err }
	s.require_window() or { return err }
	p := s.resource(project, .project) or { return err }
	client := s.window() or { return err }
	started := monotonic_now()
	defer { s.pause_budget(started) }
	s.host.get().database_connect(&s.host.get().context, &p.project.root, &client, &id, &s.cancel, 180 * time.second) or { return err }
}

pub fn (mut s StoreData) lsp_call(project Handle, server string, method string, params MaybeString, notify bool) !string {
	s.require(Capability{ kind: .lsp, value: server.clone() }) or { return err }
	if method.len > max_lsp_method {
		return invalid('method exceeds 256 bytes or params exceed 1 MiB')
	}
	if p := params.value {
		if p.len > max_lsp_params {
			return invalid('method exceeds 256 bytes or params exceed 1 MiB')
		}
	}
	p := s.resource(project, .project) or { return err }
	return s.host.get().lsp_request(&s.host.get().context, &p.project.root, &server, &method, &params, notify, &s.cancel, s.io_timeout()) or {
		s.grant_io_error_grace()
		return err
	}
}

pub fn (mut s StoreData) lsp_request(project Handle, server string, method string, params MaybeString) !string {
	return s.lsp_call(project, server, method, params, false) or { return err }
}

pub fn (mut s StoreData) lsp_notify(project Handle, server string, method string, params MaybeString) ! {
	s.lsp_call(project, server, method, params, true) or { return err }
}

pub fn (s &StoreData) contributions(point string) ![]Contribution {
	key := clip(point, 128)
	return s.host.get().extension_contributions(&s.host.get().context, &key) or { return err }
}

pub fn (s &StoreData) stdio_command() !MaybeStrings {
	if client := s.invocation.client {
		return s.host.get().mcp_stdio_command(&s.host.get().context, &client) or { return err }
	}
	return MaybeStrings{}
}

pub fn (s &StoreData) fork_session(agent string, session_id string, cwd string) !string {
	s.require(Capability{ kind: .agents }) or { return err }
	s.require_window() or { return err }
	client := s.window() or { return err }
	return s.host.get().fork_agent_session(&s.host.get().context, &client, &agent, &session_id, &cwd) or { return err }
}
