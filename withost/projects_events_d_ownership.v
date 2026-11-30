module withost

import pluginapi
import os
import time

pub fn (s &StoreData) vcs_log(project Resource, path ?string, limit u32) ![]pluginapi.CommitInfo {
	s.require_named('vcs.read') or { return err }
	root := s.project_root(project) or { return err }
	scope := opt_scope(path)
	return s.host().vcs_log(&root, &scope, int(min(limit, u32(1000))), &s.cancel) or { return err }
}

pub fn (s &StoreData) vcs_blame(project Resource, path string) ![]pluginapi.BlameLine {
	s.require_named('vcs.read') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().vcs_blame(&s.invocation.client, &root, &path) or { return err }
}

pub fn (s &StoreData) vcs_diff(project Resource, path ?string, against ?string) !pluginapi.MaybeString {
	s.require_named('vcs.read') or { return err }
	root := s.project_root(project) or { return err }
	file := opt_scope(path)
	base := opt_scope(against)
	return s.host().vcs_diff(&root, &file, &base, &s.cancel) or { return err }
}

pub fn (s &StoreData) vcs_status(project Resource) ![]pluginapi.RepositoryStatus {
	s.require_named('vcs.read') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().vcs_status(&root) or { return err }
}

pub fn (s &StoreData) vcs_fetch(project Resource) ! {
	s.require_named('vcs.write') or { return err }
	root := s.project_root(project) or { return err }
	s.host().vcs_fetch(&root, &s.cancel) or { return err }
}

pub fn (s &StoreData) vcs_remotes(project Resource) ![]pluginapi.Pair {
	s.require_named('vcs.read') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().vcs_remotes(&root) or { return err }
}

pub fn (s &StoreData) vcs_roots(project Resource) ![]string {
	s.require_named('vcs.read') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().vcs_roots(&root) or { return err }
}

pub fn (s &StoreData) vcs_repository_at(project Resource, path string) ![]pluginapi.RepositoryInfo {
	s.require_named('vcs.read') or { return err }
	root := s.project_root(project) or { return err }
	return s.host().vcs_repository_at(&root, &path) or { return err }
}

pub fn (s &StoreData) build_dependencies(project Resource, module_name ?string) ![]DependencyNode {
	s.require_named('build.read') or { return err }
	root := s.project_root(project) or { return err }
	scope := opt_scope(module_name)
	return s.services.build_dependencies(&root, &scope) or { return err }
}

pub fn (mut s StoreData) pending_commit() ![]pluginapi.CommitDraft {
	s.require_named('vcs.read') or { return err }
	s.require_interactive() or { return err }
	started := time.sys_mono_now()
	defer { s.exclude_wait(started) }
	return s.host().pending_commit(&s.invocation.client, &s.cancel) or { return err }
}

pub fn (s &StoreData) set_commit_message(revision u64, message string) ! {
	s.require_named('vcs.write') or { return err }
	s.require_interactive() or { return err }
	if message.len > max_commit_message {
		return invalid('a commit message is at most ${max_commit_message} bytes')
	}
	s.host().set_commit_message(&s.invocation.client, revision, message) or { return err }
}

pub fn commit_draft_to_wit(draft pluginapi.CommitDraft) pluginapi.CommitDraft { return draft }

fn parse_event(kind &string) ?pluginapi.EventKind {
	return match *kind {
		'document-changed' { .document_changed }
		'websocket-ready' { .websocket_ready }
		'file-closed' { .file_closed }
		'settings-changed' { .settings_changed }
		'input-mode-changed' { .input_mode_changed }
		'run-exited' { .run_exited }
		'terminal-exited' { .terminal_exited }
		'content-tab-action' { .content_tab_action }
		'extensions-changed' { .extensions_changed }
		'file-opened' { .file_opened }
		'file-saved' { .file_saved }
		'files-changed' { .files_changed }
		'editor-focused' { .editor_focused }
		'caret-moved' { .caret_moved }
		'action-performed' { .action_performed }
		'vcs-changed' { .vcs_changed }
		'problems-changed' { .problems_changed }
		'project-closed' { .project_closed }
		'watched-files-changed' { .watched_files_changed }
		'scheduled' { .scheduled }
		else { return none }
	}
}

pub fn (s &StoreData) subscribe(kind string) ! {
	event := parse_event(&kind) or { return invalid('no event kind ${kind} in this OpenIDEA') }
	if event in [.file_closed, .settings_changed, .input_mode_changed, .run_exited, .terminal_exited,
		.content_tab_action] {
		s.require_api(kind.clone(), 4) or { return err }
	}
	if event == .extensions_changed { s.require_api(kind.clone(), 5) or { return err } }
	if event == .project_closed { s.require_api(kind.clone(), 18) or { return err } }
	if event == .document_changed {
		return invalid('document-changed is delivered only for paths named with subscribe-paths')
	}
	if event in [.action_performed, .input_mode_changed] {
		s.require_named('events.input') or { return err }
	} else if event !in [.scheduled, .run_exited, .terminal_exited, .content_tab_action,
		.extensions_changed] {
		s.require_named('events') or { return err }
	}
	s.host().subscribe(event)
}

fn (s &StoreData) check_path_subscription(kind &string) ! {
	s.require_named('events') or { return err }
	if *kind == 'document-changed' {
		s.require_api(kind.clone(), 6) or { return err }
		s.require_named('project.read') or { return err }
		s.require_named('editor.read') or { return err }
	}
}

pub fn (s &StoreData) subscribe_paths(kind string, globs []string) ! {
	s.check_path_subscription(&kind) or { return err }
	s.host().subscribe_paths(&kind, globs) or { return err }
}

pub fn (s &StoreData) subscribe_paths_with_options(kind string, globs []string, debounce_ms ?u32) ! {
	s.require_named('events') or { return err }
	s.require_api('subscribe-paths-with-options', 18) or { return err }
	s.check_path_subscription(&kind) or { return err }
	s.host().subscribe_paths_with_options(&kind, globs, debounce_ms) or { return err }
}

pub fn (s &StoreData) unsubscribe(kind string) { s.host().unsubscribe(&kind) }

// Path::starts_with compares native path components, without resolving parent
// components or following links. Repeated separators and interior dots disappear.
fn path_prefix(path &string, root &string) bool {
	path_parts := native_path_parts(path)
	root_parts := native_path_parts(root)
	if root_parts.len > path_parts.len { return false }
	for i, component in root_parts {
		if path_parts[i] != component { return false }
	}
	return true
}

fn native_path_parts(path &string) []string {
	mut raw := path.clone()
	mut parts := []string{}
	mut verbatim := false
	$if windows {
		raw = raw.replace('\\', '/')
		if raw.starts_with('//?/') {
			verbatim = true
			if raw.starts_with('//?/UNC/') {
				names := raw[8..].split('/')
				if names.len >= 2 {
					prefix := '//?/UNC/' + names[0] + '/' + names[1]
					parts << prefix.clone()
					raw = raw[prefix.len..].clone()
				}
			} else if raw.len >= 6 && raw[5] == `:` {
				parts << '//?/' + raw[4..5].to_upper() + ':'
				raw = raw[6..].clone()
			} else {
				tail := raw[4..]
				first := tail.all_before('/')
				parts << '//?/' + first
				raw = tail[first.len..].clone()
			}
		} else if raw.starts_with('//') {
			names := raw[2..].split('/')
			if names.len >= 2 && names[0].len > 0 && names[1].len > 0 {
				prefix := '//' + names[0] + '/' + names[1]
				parts << prefix.clone()
				raw = raw[prefix.len..].clone()
			}
		} else if raw.len >= 2 && raw[1] == `:` {
			parts << raw[..1].to_upper() + ':'
			raw = raw[2..].clone()
		}
	}
	if raw.starts_with('/') {
		parts << '/'.to_owned()
	} else if raw == '.' || raw.starts_with('./') {
		parts << '.'.to_owned()
	}
	for segment in raw.split('/') {
		if segment.len == 0 || (!verbatim && segment == '.') { continue }
		parts << segment.clone()
	}
	return parts
}

pub fn (s &StoreData) watch_paths(paths []string) ! {
	s.require_named('events') or { return err }
	s.require_api('watch-paths', 18) or { return err }
	if !s.invocation.client.present || !s.invocation.workspace_root.present || s.invocation.workspace_root.window !in s.host().projects() {
		return invalid("watch-paths needs a call that serves a window's project")
	}
	if paths.len > max_watched_paths {
		return invalid('at most ${max_watched_paths} watched paths')
	}
	root := s.invocation.workspace_root.window.clone()
	real_project := if os.exists(root.clone()) { os.real_path(root.clone()) } else { root.clone() }
	mut resolved := []string{}
	for path in paths {
		real := s.granted_file(&path) or { return err }
		if path_prefix(&real, &real_project) {
			return invalid('${path} is inside the project: subscribe to files-changed for it')
		}
		if real !in resolved { resolved << real }
	}
	if resolved.len > 0 { s.host().subscribe(.watched_files_changed) }
	s.host().watch_paths(&s.invocation.client.window, &root, resolved) or { return err }
}

pub fn (mut s StoreData) task_begin(title string, cancellable bool) !Resource {
	id := s.host().task_begin(&s.invocation.client, clip(&title, max_title), cancellable, s.cancel.clone())
	s.open_tasks << id
	s.renew_background(s.call_started)
	return s.push(TaskRes{ id: id }) or { return err }
}

pub fn (mut s StoreData) task_report(task Resource, done u32, total ?u32, message ?string) ! {
	id := s.resource_id(task, .task) or { return err }
	now := time.sys_mono_now()
	s.renew_background(now)
	mut complete := false
	if t := total { complete = done >= t }
	if s.last_report == 0 || now - s.last_report >= i64(100 * time.millisecond) || complete {
		s.last_report = now
		s.host().task_report(id, done, total, opt_clip(message, 256))
	}
}

pub fn (mut s StoreData) task_is_cancelled(task Resource) !bool {
	id := s.resource_id(task, .task) or { return err }
	s.renew_background(time.sys_mono_now())
	return s.cancel.is_cancelled() || s.host().task_cancelled(id)
}

pub fn (mut s StoreData) task_drop(task Resource) ! {
	s.check_resource(task, .task) or { return err }
	s.delete_resource(task) or { return err }
}

pub fn diagnostic_to_wit(d CoreDiagnostic) Diagnostic {
	mut tags := []string{}
	if d.unnecessary { tags << 'unnecessary'.to_owned() }
	if d.deprecated { tags << 'deprecated'.to_owned() }
	return Diagnostic{ range: range_to_wit(&d.range), severity: d.severity, message: d.message, code: d.code, source: d.source, tags: tags }
}

pub fn diagnostics_from_wit(items []Diagnostic, source &string) []CoreDiagnostic {
	mut out := []CoreDiagnostic{}
	for i, d in items {
		if i >= max_diagnostics { break }
		origin := if text := d.source { clip(&text, 128) } else { source.clone() }
		out << CoreDiagnostic{ range: core_range(d.range), severity: d.severity, message: clip(&d.message, 4096), code: opt_clip(d.code, 128), source: origin, unnecessary: 'unnecessary' in d.tags, deprecated: 'deprecated' in d.tags, server: source.clone() }
	}
	return out
}

pub fn (s &StoreData) problems(path ?string) ![]WitFileProblems {
	s.require_named('project.read') or { return err }
	if !s.invocation.client.present { return invalid('requires an invoking window') }
	mut real := pluginapi.Scope{}
	if value := path {
		if !s.invocation.workspace_root.present { return invalid('no project in this window') }
		request := SandboxRequest{ mode: .new_path, roots: [s.invocation.workspace_root.window.clone()], path: value.clone() }
		resolved := s.services.resolve(&request) or { return invalid(err.msg()) }
		real = pluginapi.Scope{ present: true, window: resolved }
	}
	result := s.services.problems(&s.invocation.client.window, &real) or { return err }
	mut out := []WitFileProblems{}
	for f in result {
		mut diagnostics := []Diagnostic{}
		for d in f.diagnostics { diagnostics << diagnostic_to_wit(d) }
		out << WitFileProblems{ path: f.path.clone(), source: f.source.clone(), diagnostics: diagnostics }
	}
	return out
}

pub fn (s &StoreData) publish(path string, items []Diagnostic) ! {
	s.require_named('project.read') or { return err }
	s.services.publish_diagnostics(&path, diagnostics_from_wit(items, &s.plugin_id)) or { return err }
}
