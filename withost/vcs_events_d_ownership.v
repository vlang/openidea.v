module withost

import os
import time

pub fn (s &StoreData) vcs_log(project Handle, path MaybeString, limit u32) ![]CommitInfo {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().vcs_log(&s.host.get().context, &p.project.root, &path, int(min(limit, u32(1000))), &s.cancel) or { return err }
}

pub fn (s &StoreData) vcs_blame(project Handle, path string) ![]BlameLine {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	client := s.client()
	return s.host.get().vcs_blame(&s.host.get().context, &client, &p.project.root, &path) or { return err }
}

pub fn (s &StoreData) vcs_diff(project Handle, path MaybeString, against MaybeString) !MaybeString {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().vcs_diff(&s.host.get().context, &p.project.root, &path, &against, &s.cancel) or { return err }
}

pub fn (s &StoreData) vcs_status(project Handle) !MaybeRepositoryStatus {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().vcs_status(&s.host.get().context, &p.project.root) or { return err }
}

pub fn (s &StoreData) vcs_fetch(project Handle) ! {
	s.require(Capability{ kind: .vcs_write }) or { return err }
	p := s.resource(project, .project) or { return err }
	s.host.get().vcs_fetch(&s.host.get().context, &p.project.root, &s.cancel) or { return err }
}

pub fn (s &StoreData) vcs_remotes(project Handle) ![]Pair {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().vcs_remotes(&s.host.get().context, &p.project.root) or { return err }
}

pub fn (s &StoreData) vcs_roots(project Handle) ![]string {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().vcs_roots(&s.host.get().context, &p.project.root) or { return err }
}

pub fn (s &StoreData) vcs_repository_at(project Handle, path string) !MaybeRepositoryInfo {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().vcs_repository_at(&s.host.get().context, &p.project.root, &path) or { return err }
}

pub fn (s &StoreData) dependencies(project Handle, module_name MaybeString) ![]DependencyNode {
	s.require(Capability{ kind: .build_read }) or { return err }
	p := s.resource(project, .project) or { return err }
	return s.host.get().build_dependencies(&s.host.get().context, &p.project.root, &module_name) or { return err }
}

pub fn commit_draft_to_wit(d CommitDraft) CommitDraft { return d }

pub fn (mut s StoreData) pending_commit() !MaybeCommitDraft {
	s.require(Capability{ kind: .vcs_read }) or { return err }
	s.require_interactive() or { return err }
	client := s.client()
	started := monotonic_now()
	defer { s.pause_budget(started) }
	return s.host.get().pending_commit(&s.host.get().context, &client, &s.cancel) or { return err }
}

pub fn (s &StoreData) set_commit_message(revision u64, message string) ! {
	s.require(Capability{ kind: .vcs_write }) or { return err }
	s.require_interactive() or { return err }
	if message.len > max_commit_message {
		return invalid('a commit message is at most ${max_commit_message} bytes')
	}
	client := s.client()
	s.host.get().set_commit_message(&s.host.get().context, &client, revision, message) or { return err }
}

pub const event_names = ['document-changed', 'websocket-ready', 'file-closed', 'settings-changed',
	'input-mode-changed', 'run-exited', 'terminal-exited', 'content-tab-action', 'extensions-changed',
	'file-opened', 'file-saved', 'files-changed', 'editor-focused', 'caret-moved', 'action-performed',
	'vcs-changed', 'problems-changed', 'project-closed', 'watched-files-changed', 'scheduled']

pub fn (s &StoreData) subscribe(kind string) ! {
	if kind !in event_names { return invalid('no event kind ${kind} in this OpenIDEA') }
	if kind in ['file-closed', 'settings-changed', 'input-mode-changed', 'run-exited', 'terminal-exited',
		'content-tab-action'] {
		s.host.get().require_api(&s.host.get().context, &kind, 4) or { return err }
	}
	if kind == 'extensions-changed' {
		s.host.get().require_api(&s.host.get().context, &kind, 5) or { return err }
	}
	if kind == 'project-closed' {
		s.host.get().require_api(&s.host.get().context, &kind, 18) or { return err }
	}
	if kind == 'document-changed' {
		return invalid('document-changed is delivered only for paths named with subscribe-paths')
	}
	if kind in ['action-performed', 'input-mode-changed'] {
		s.require(Capability{ kind: .input_events }) or { return err }
	} else if kind !in ['scheduled', 'run-exited', 'terminal-exited', 'content-tab-action',
		'extensions-changed'] {
		s.require(Capability{ kind: .events }) or { return err }
	}
	s.host.get().subscribe(&s.host.get().context, &kind) or { return err }
}

pub fn (s &StoreData) subscribe_paths(kind string, globs []string) ! {
	s.require(Capability{ kind: .events }) or { return err }
	if kind == 'document-changed' {
		s.host.get().require_api(&s.host.get().context, &kind, 6) or { return err }
		s.require(Capability{ kind: .project_read }) or { return err }
		s.require(Capability{ kind: .editor_read }) or { return err }
	}
	s.host.get().subscribe_paths(&s.host.get().context, &kind, globs) or { return err }
}

pub fn (s &StoreData) subscribe_paths_with_options(kind string, options SubscriptionOptions) ! {
	s.require(Capability{ kind: .events }) or { return err }
	what := 'subscribe-paths-with-options'
	s.host.get().require_api(&s.host.get().context, &what, 18) or { return err }
	if kind == 'document-changed' {
		s.host.get().require_api(&s.host.get().context, &kind, 6) or { return err }
		s.require(Capability{ kind: .project_read }) or { return err }
		s.require(Capability{ kind: .editor_read }) or { return err }
	}
	s.host.get().subscribe_paths_with_options(&s.host.get().context, &kind, options.globs.clone(), options.debounce_ms) or { return err }
}

pub fn (s &StoreData) unsubscribe(kind string) ! {
	s.host.get().unsubscribe(&s.host.get().context, &kind) or { return err }
}

pub fn (s &StoreData) watch_paths(paths []string) ! {
	s.require(Capability{ kind: .events }) or { return err }
	what := 'watch-paths'
	s.host.get().require_api(&s.host.get().context, &what, 18) or { return err }
	project := s.invocation.workspace_root or { return invalid("watch-paths needs a call that serves a window's project") }
	roots := s.host.get().projects(&s.host.get().context) or { return err }
	if project !in roots || s.invocation.client == none {
		return invalid("watch-paths needs a call that serves a window's project")
	}
	client := s.window() or { return err }
	if paths.len > max_watched_paths {
		return invalid('at most ${max_watched_paths} watched paths')
	}
	real_project := if os.exists(project.clone()) {
		os.real_path(project.clone())
	} else {
		project.clone()
	}
	mut resolved := []string{}
	for path in paths {
		real := s.granted_file(&path) or { return err }
		if path_below(&real, &real_project) {
			return invalid('${path} is inside the project: subscribe to files-changed for it')
		}
		if real !in resolved { resolved << real }
	}
	if resolved.len > 0 {
		kind := 'watched-files-changed'
		s.host.get().subscribe(&s.host.get().context, &kind) or { return err }
	}
	s.host.get().watch_paths(&s.host.get().context, &client, &project, resolved) or { return err }
}

pub fn (mut s StoreData) task_begin(title string, cancellable bool) !Handle {
	client := s.client()
	id := s.host.get().task_begin(&s.host.get().context, &client, clip(title, max_title), cancellable, s.cancel.clone()) or { return err }
	s.open_tasks << id
	s.renew_background(s.call_started)
	return s.push(ResourceSlot{ kind: .task, id: id }) or { return err }
}

pub fn (mut s StoreData) task_report(handle Handle, done u32, total ?u32, message ?string) ! {
	entry := s.resource(handle, .task) or { return err }
	now := monotonic_now()
	s.renew_background(now)
	mut deliver := true
	if last := s.last_report { deliver = now - last >= 100 * time.millisecond }
	if t := total {
		if done >= t { deliver = true }
	}
	if deliver {
		s.last_report = now
		s.host.get().task_report(&s.host.get().context, entry.id, done, total, if m := message {
			clip(m.clone(), 256)
		} else {
			none
		}) or { return err }
	}
}

pub fn (mut s StoreData) task_is_cancelled(handle Handle) !bool {
	entry := s.resource(handle, .task) or { return err }
	s.renew_background(monotonic_now())
	if s.cancel.is_cancelled() { return true }
	return s.host.get().task_cancelled(&s.host.get().context, entry.id) or { return err }
}

pub fn (mut s StoreData) task_drop(handle Handle) ! { s.release(handle, .task) or { return err } }
