module withost

import pluginapi

pub fn content_action_from_wit(action pluginapi.ContentAction) pluginapi.ContentAction {
	return action
}

pub fn content_tab_from_wit(tab pluginapi.ContentTab) pluginapi.ContentTab { return tab }

pub fn content_diff_from_wit(diff ContentDiff) ContentDiff { return diff }

pub fn file_diff_from_wit(diff pluginapi.FileDiff) pluginapi.FileDiff { return diff }

pub fn content_reply_from_wit(reply ContentReply) pluginapi.ContentReply {
	mut converted_diff := ?pluginapi.FileDiff(none)
	if diff := reply.diff { converted_diff = content_to_file_diff(diff) }
	return pluginapi.ContentReply{
		content:   reply.content
		saved:     reply.saved
		read_only: reply.read_only
		status:    reply.status
		error:     reply.error
		diff:      converted_diff
	}
}

fn content_to_file_diff(diff ContentDiff) pluginapi.FileDiff {
	return pluginapi.FileDiff{ left: diff.left, right: diff.right, left_label: diff.left_label, right_label: diff.right_label, title: diff.title }
}

pub fn (s &StoreData) open_keyed_terminal(key string, title string, command pluginapi.ProcessCommand, cwd ?string) !string {
	s.require_window() or { return err }
	cmd := s.command(command) or { return err }
	return s.host().open_terminal_session(&s.invocation.client.window, pluginapi.PluginTerminal{ key: key, title: title, command: cmd, cwd: cwd }, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) open_terminal_session(key string, title string, cmd pluginapi.ProcessCommand) !string {
	return s.open_keyed_terminal(key, title, cmd, none) or { return err }
}

pub fn (s &StoreData) open_terminal_session_in(key string, title string, cmd pluginapi.ProcessCommand, cwd string) !string {
	s.require_api('views.open-terminal-session-in', 18) or { return err }
	return s.open_keyed_terminal(key, title, cmd, cwd) or { return err }
}

pub fn (s &StoreData) write_terminal(key string, text string) ! {
	s.require_window() or { return err }
	if text.len > max_stdin_bytes { return invalid('terminal write too large') }
	s.host().write_terminal(&s.invocation.client.window, &key, &text, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) open_content_tab(tab pluginapi.ContentTab) ! {
	s.require_window() or { return err }
	s.host().open_content_tab(&s.invocation.client.window, content_tab_from_wit(tab), &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) open_diff(diff ContentDiff, file_name ?string) ! {
	s.require_window() or { return err }
	name := opt_scope(file_name)
	s.host().open_diff(&s.invocation.client.window, content_to_file_diff(content_diff_from_wit(diff)), &name) or { return err }
}

pub fn (s &StoreData) open_file_diff(diff pluginapi.FileDiff, file_name ?string) ! {
	s.require_window() or { return err }
	name := opt_scope(file_name)
	s.host().open_diff(&s.invocation.client.window, file_diff_from_wit(diff), &name) or { return err }
}

pub fn (s &StoreData) reply_content_tab(request_id string, reply ContentReply) ! {
	s.require_window() or { return err }
	s.host().reply_content_tab(&s.invocation.client.window, &request_id, content_reply_from_wit(reply)) or { return err }
}

pub fn (s &StoreData) refresh_view(view string) {
	name := clip(&view, 64)
	s.host().refresh_view(&name)
}

pub fn (s &StoreData) reveal_view(view string) ! {
	s.require_interactive() or { return err }
	name := clip(&view, 64)
	s.host().reveal_view(&s.invocation.client, &name) or { return err }
}

pub fn (s &StoreData) post_message(view string, message string) ! {
	if message.len > max_view_message {
		return invalid('messages are limited to ${max_view_message} bytes')
	}
	name := clip(&view, 64)
	s.host().post_view_message(&name, message) or { return err }
}

pub fn (s &StoreData) open_terminal(title string, program string, args []string) ! {
	s.require_program(&program) or { return err }
	if args.len > 256 { return invalid('too many or too long arguments') }
	for arg in args { if arg.len > 4096 { return invalid('too many or too long arguments') } }
	s.host().open_terminal(&s.invocation.client, clip(&title, max_title), &program, args, &s.invocation.workspace_root) or { return err }
}

fn log_line(value &string, limit int) bool {
	return value.len > 0 && value.runes().len <= limit && !value.contains('\x00') && !value.contains('\r') && !value.contains('\n')
}

fn log_args(args &[]string) bool {
	for arg in args { if arg.len > 4096 || arg.contains('\x00') { return false } }
	return true
}

pub fn check_log_tab(key &string, title &string, log &pluginapi.ServiceLog) ! {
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
	mut count := log.args.len
	for toggle in log.toggles {
		if !log_line(&toggle.id, 64) || !log_line(&toggle.label, 128) || toggle.id in ids {
			return invalid('at most 32 toggles, with unique ids (at most 64 characters) and labels (128)')
		}
		ids[toggle.id.clone()] = true
		count += toggle.args.len
		if !log_args(&toggle.args) {
			return invalid('at most 256 arguments in all, of at most 4096 bytes each')
		}
	}
	if count > 256 || !log_args(&log.args) {
		return invalid('at most 256 arguments in all, of at most 4096 bytes each')
	}
}

pub fn (s &StoreData) open_log_tab(key string, title string, log pluginapi.ServiceLog) ! {
	s.require_interactive() or { return err }
	s.require_program(&log.program) or { return err }
	check_log_tab(&key, &title, &log) or { return err }
	if !s.invocation.client.present {
		return invalid('a log tab opens from a command or event of a window')
	}
	s.host().open_log_tab(&s.invocation.client.window, key, title, log) or { return err }
}

pub fn (s &StoreData) open_location(path string, line u32, column u32) ! {
	if real := s.builtin_openable(&path) {
		s.require_interactive() or { return err }
		s.host().open_location(&s.invocation.client, &real, line, column) or { return err }
		return
	}
	s.require_named('project.read') or { return err }
	if !s.invocation.workspace_root.present { return invalid('no project is open in this window') }
	request := SandboxRequest{ mode: .read, roots: [s.invocation.workspace_root.window.clone()], path: path }
	real := s.services.resolve(&request) or { return invalid(err.msg()) }
	s.host().open_location(&s.invocation.client, &real, line, column) or { return err }
}

pub fn (s &StoreData) setting_get(key string) ?string {
	root := if s.invocation.global_settings {
		pluginapi.Scope{}
	} else {
		s.invocation.workspace_root.clone()
	}
	name := clip(&key, 128)
	return s.host().setting(&root, &name)
}

pub fn (s &StoreData) settings_open(page ?string) ! {
	s.open_settings(pluginapi.OpenSettings{ page: opt_clip(page, 128) }) or { return err }
}

pub fn (s &StoreData) settings_open_permissions() ! {
	s.open_settings(pluginapi.OpenSettings{ permissions: true }) or { return err }
}

pub fn (s &StoreData) open_settings(target pluginapi.OpenSettings) ! {
	s.require_interactive() or { return err }
	s.host().open_settings(&s.invocation.client, target) or { return err }
}

pub fn (s &StoreData) execute_command(id string, arg ?string) !pluginapi.MaybeString {
	s.require_window() or { return err }
	if !s.host().owns_command(&id) { s.require_named('ide.commands') or { return err } }
	if id.len > 256 { return invalid('command id or argument too long') }
	argument := opt_scope(arg)
	if argument.window.len > 64 << 10 { return invalid('command id or argument too long') }
	invocation := pluginapi.Invocation{ scope: s.invocation.client.clone(), chain: s.invocation.command_chain.clone() }
	return s.host().execute_command(&invocation, &id, &argument, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) output_append(channel string, text string) ! {
	scope := pluginapi.Scope{ present: true, window: text }
	s.host().output_write(&channel, &scope) or { return err }
}

pub fn (s &StoreData) output_clear(channel string) ! {
	scope := pluginapi.Scope{}
	s.host().output_write(&channel, &scope) or { return err }
}

pub fn (s &StoreData) output_reveal(channel string) ! {
	s.require_window() or { return err }
	s.host().output_reveal(&s.invocation.client.window, &channel) or { return err }
}
