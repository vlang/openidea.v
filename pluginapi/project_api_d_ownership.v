module pluginapi

import os
import time
import json2

pub fn (api &PluginApi) projects() []string {
	if workspace := api.shared.workspace() { return workspace.projects() }
	return []string{}
}

pub fn (api &PluginApi) member_roots(root &string) []string {
	if workspace := api.shared.workspace() { return workspace.member_roots(root) }
	return []string{}
}

pub fn (api &PluginApi) buffer_text(path &string) ?string {
	workspace := api.shared.workspace() or { return none }
	return workspace.buffer_text(path)
}

pub fn (api &PluginApi) document(path &string) ?Document {
	workspace := api.shared.workspace() or { return none }
	return workspace.document(path)
}

pub fn (api &PluginApi) apply_edits(scope &Scope, path &string, version u64, edits &[]TextEdit) !u64 {
	workspace := api.shared.workspace() or { return not_found('no project is open') }
	return workspace.apply_edits(path, version, edits, !scope.present)
}

pub fn (api &PluginApi) open_editors(client &string) ![]OpenEditor {
	workspace := api.shared.workspace() or { return not_found('window project closed') }
	return workspace.open_editors(client)
}

pub fn (api &PluginApi) editor_open(client &string, path &string, preview bool) ! {
	api.shared.emit(&Scope{ window: client.clone(), present: true }, Event{ kind: .editor_open, plugin: api.id().clone(), path: path.clone(), flag: preview })
}

pub fn (api &PluginApi) editor_ranges(client &string, path &string, ranges []Range, reveal bool) ! {
	workspace := api.shared.workspace() or { return not_found('window project closed') }
	editors := workspace.open_editors(client) or { return err }
	mut found := false
	for editor in editors { if editor.path == *path { found = true } }
	if !found { return invalid('the file is not open in the invoking window') }
	document := workspace.document_in(client, path) or { return not_found('the document closed') }
	for range in ranges {
		if !valid_range(&document, range) {
			return invalid('range is outside the document or splits a UTF-16 character')
		}
	}
	api.shared.emit(&Scope{ window: client.clone(), present: true }, Event{ kind: .editor_ranges, plugin: api.id().clone(), path: path.clone(), ranges: ranges, flag: reveal })
}

fn search_timer(done chan bool, cancel CancellationToken, until i64) {
	remaining := until - now()
	if remaining <= 0 {
		cancel.cancel()
		return
	}
	select {
		_ := <-done {
		}
		time.Duration(remaining) {
			cancel.cancel()
		}
	}
}

pub fn (api &PluginApi) search_text(scope &Scope, root &string, query TextQuery, limit u32, cancel &CancellationToken, until i64) !TextSearch {
	workspace := api.shared.workspace() or { return not_found('project closed') }
	if query.pattern.len > 16384 || query.include.len + query.exclude.len > 256 {
		return invalid('search query exceeds its limits')
	}
	child := cancel.child_token()
	done := chan bool{cap: 1}
	timer := spawn search_timer(done, child.clone(), until)
	result := workspace.search_text(scope, root, query, if limit < 10000 { limit } else { 10000 }, &child) or {
		done <- true
		timer.wait()
		if cancel.is_cancelled() { return cancelled() }
		if now() >= until { return failed('search timed out') }
		return err
	}
	done <- true
	timer.wait()
	if cancel.is_cancelled() { return cancelled() }
	if now() >= until { return failed('search timed out') }
	return result
}

pub fn (api &PluginApi) problems(client &string, path &Scope) ![]FileProblems {
	workspace := api.shared.workspace() or { return not_found('window project closed') }
	return workspace.problems(client, path)
}

pub fn (api &PluginApi) fork_agent_session(client &string, agent &string, session &string, cwd &string) !string {
	workspace := api.shared.workspace() or { return not_found('window project closed') }
	return workspace.fork_agent_session(client, agent, session, cwd)
}

pub fn (api &PluginApi) symbols(root &string, query &string, limit int, cancel &CancellationToken, until i64) ![]SymbolInfo {
	if query.len > 256 { return invalid('symbol query exceeds 256 UTF-8 bytes') }
	workspace := api.shared.workspace() or { return not_found('no project index is available') }
	return workspace.symbols(root, query, clamp_int(limit, 0, 1000), cancel, until)
}

pub fn (api &PluginApi) lsp_request(root &string, server &string, method &string, params &Scope, notify bool, cancel &CancellationToken, timeout time.Duration) !string {
	api.require_api(&literal_2428ad9eba, 9) or { return err }
	allowed := api.shared.cell.get().services.lsp_method_allowed(method) or { return err }
	if !allowed { return invalid("`${*method}` is not one of the server's own methods") }
	workspace := api.shared.workspace() or { return not_found('no language server `${*server}` is running for this project') }
	if !workspace.trusted(root) { return denied('project is not trusted') }
	if params.present {
		_ = json2.decode[json2.Any](params.window.clone()) or { return invalid('params are not JSON: ${err}') }
	}
	return workspace.lsp_request(root, server, method, params, notify, cancel, timeout)
}

pub fn (api &PluginApi) build_dependencies(root &string, module_name &Scope) ![]DependencyNode {
	api.require_api(&literal_1aacae32b8, 10) or { return err }
	workspace := api.shared.workspace() or { return not_found('no project is open') }
	if !workspace.trusted(root) { return denied('project is not trusted') }
	graph := workspace.build_graph(root) or { return err }
	return api.shared.cell.get().services.dependency_nodes(&graph, module_name)
}

fn visible_path(path &string) bool { return '.git' !in path.replace('\\', '/').split('/') }

// globset is external. Keep one compiled native interface for both the project index and disk walk.
pub interface GlobMatcher {
	is_match(path &string) bool
}

pub struct WalkEntry {
pub:
	path string
	file bool
}

pub struct WalkOptions {
pub:
	hidden           bool
	follow_links     bool
	git_ignore       bool     = true
	skip_directories []string = ['.git']
}

// The ignore crate is an external dependency. The owned iterator permits native limits to stop IO.
pub interface FileWalker {
mut:
	next() ?WalkEntry
	close()
}

pub fn (api &PluginApi) find_files(root &string, glob &string, limit int) ![]string {
	matcher := api.shared.cell.get().services.glob_compile(glob, true) or { return err }
	if limit <= 0 { return []string{} }
	if workspace := api.shared.workspace() {
		if files := workspace.indexed_files(root, &matcher, limit) {
			mut out := files.clone()
			out.sort()
			return out
		}
	}
	mut roots := [root.clone()]
	roots << api.member_roots(root)
	mut out := []string{}
	mut stopped := false
	for current in roots {
		mut walker := api.shared.cell.get().services.walk_open(&current, WalkOptions{}) or { return err }
		defer { walker.close() }
		mut n := 0
		for {
			entry := walker.next() or { break }
			if n >= max_walk || out.len >= limit {
				stopped = true
				break
			}
			n++
			if !entry.file { continue }
			if !has_path_prefix(&entry.path, &current) { continue }
			rel := entry.path[current.len..].trim_left('/\\')
			if matcher.is_match(&rel) { out << entry.path.clone() }
		}
		if stopped { break }
	}
	out.sort()
	return out
}

pub fn (api &PluginApi) publish_diagnostics(path &string, items []Diagnostic) ! {
	api.shared.publish_diagnostics(api.id(), path, items) or { return err }
}

pub fn (api &PluginApi) subscribe(kind EventKind) {
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	key := compound([api.id().clone(), kind.str().replace('_', '-')])
	mut changed := key in state.path_subscriptions
	state.path_subscriptions.delete(key)
	mut kinds := state.subscriptions[*api.id()].clone()
	if kind !in kinds {
		kinds << kind
		state.subscriptions[api.id().clone()] = kinds
		changed = true
	}
	if changed { emit_locked(mut state, &Scope{}, Event{ kind: .subscriptions_changed }) }
}

fn path_event_kind(kind &string) ?EventKind {
	return match *kind {
		'file-opened' { EventKind.file_opened }
		'file-saved' { EventKind.file_saved }
		'files-changed' { EventKind.files_changed }
		'document-changed' { EventKind.document_changed }
		else { none }
	}
}

pub fn (api &PluginApi) subscribe_paths_with_options(kind &string, globs []string, debounce_ms ?u32) ! {
	if ms := debounce_ms {
		if ms > 60000 { return invalid('debounce must not exceed 60000 ms') }
	}
	debounce := if ms := debounce_ms {
		?time.Duration(time.Duration(ms) * time.millisecond)
	} else {
		none
	}
	api.shared.cell.get().services.validate_path_filter(kind, &globs, debounce) or { return err }
	key := compound([api.id().clone(), kind.clone()])
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	mut added := false
	if event := path_event_kind(kind) {
		mut kinds := state.subscriptions[*api.id()].clone()
		if event !in kinds {
			kinds << event
			state.subscriptions[api.id().clone()] = kinds
			added = true
		}
	}
	if old := state.path_subscriptions[key] {
		if old.globs == globs && old.debounce == debounce && !added { return }
	}
	state.path_subscriptions[key] = PathSubscription{ plugin: api.id().clone(), kind: kind.clone(), globs: globs, debounce: debounce }
	emit_locked(mut state, &Scope{}, Event{ kind: .subscriptions_changed })
}

pub fn (api &PluginApi) subscribe_paths(kind &string, globs []string) ! {
	api.subscribe_paths_with_options(kind, globs, none) or { return err }
}

pub fn (api &PluginApi) project_generation(root &string) !u64 {
	return api.shared.project_generation(root)
}

pub fn (api &PluginApi) watch_paths(client &string, project &string, paths []string) ! {
	api.shared.cell.get().services.watch_paths(api.id(), client, project, paths) or { return err }
}

pub fn (api &PluginApi) unsubscribe(kind &string) {
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	key := compound([api.id().clone(), kind.clone()])
	mut changed := key in state.path_subscriptions
	state.path_subscriptions.delete(key)
	mut kinds := []EventKind{}
	for event in state.subscriptions[*api.id()] {
		if event.str().replace('_', '-') == *kind { changed = true } else { kinds << event }
	}
	state.subscriptions[api.id().clone()] = kinds
	if changed { emit_locked(mut state, &Scope{}, Event{ kind: .subscriptions_changed }) }
}

fn (api &PluginApi) repo(root &string) ![]Repository {
	if w := api.shared.workspace() {
		if !w.git_enabled(root) { return []Repository{} }
	}
	mut found := api.shared.cell.get().services.repo_discover(root) or { return err }
	if found.len > 0 {
		if w := api.shared.workspace() {
			if w.trusted(root) {
				found[0].execution_allowed = true
				found[0].git_executable = w.git_executable(root)
			}
		}
	}
	return found
}

fn (api &PluginApi) read_repo(root &string) ![]Repository {
	workspace := api.shared.workspace() or { return failed('the project is in Restricted Mode: git does not run there') }
	if !workspace.trusted(root) {
		return failed('the project is in Restricted Mode: git does not run there')
	}
	if !workspace.git_enabled(root) { return []Repository{} }
	mut found := api.shared.cell.get().services.repo_discover(root) or { return err }
	if found.len > 0 { found[0].execution_allowed = false }
	return found
}

fn plugin_remotes(services &Services, repo &Repository) ![]Pair {
	remotes := services.repo_remotes(repo) or { return err }
	mut out := []Pair{}
	for remote in remotes {
		out << Pair{ key: remote.key.clone(), value: without_credentials(&remote.value) }
	}
	return out
}

pub fn (api &PluginApi) vcs_status(root &string) ![]RepositoryStatus {
	found := api.repo(root) or { return err }
	if found.len == 0 { return []RepositoryStatus{} }
	repo := found[0].clone()
	info := api.shared.cell.get().services.repo_branch_info(&repo) or { return err }
	changed := api.shared.cell.get().services.repo_status(&repo) or { return err }
	return [RepositoryStatus{
		root:          repo.root.clone()
		branch:        if v := info.head {
			v.clone()
		} else {
			none
		}
		commit:        if v := info.head_commit { v.clone() } else { none }
		upstream:      if v := info.upstream {
			v.clone()
		} else {
			none
		}
		ahead:         info.ahead
		behind:        info.behind
		operation:     if v := info.operation {
			v.clone()
		} else {
			none
		}
		changed_files: u32(changed.len)
	}]
}

pub fn (api &PluginApi) vcs_remotes(root &string) ![]Pair {
	if w := api.shared.workspace() {
		if !w.git_enabled(root) { return []Pair{} }
	}
	found := api.shared.cell.get().services.repo_discover(root) or { return err }
	if found.len == 0 { return []Pair{} }
	return plugin_remotes(&api.shared.cell.get().services, &found[0])
}

pub fn (api &PluginApi) vcs_roots(root &string) ![]string {
	workspace := api.shared.workspace() or { return cancelled() }
	repos := workspace.repositories(root) or { return err }
	mut out := []string{}
	for repo in repos {
		if has_path_prefix(&repo.root, root) || has_path_prefix(root, &repo.root) {
			out << repo.root.clone()
		}
	}
	return out
}

pub fn (api &PluginApi) vcs_repository_at(root &string, path &string) ![]RepositoryInfo {
	workspace := api.shared.workspace() or { return cancelled() }
	if !workspace.trusted(root) {
		return failed('the project is in Restricted Mode: git does not run there')
	}
	real := resolve_new_in_root(root, path) or { return err }
	if !os.exists(real.clone()) { return invalid('no such path') }
	repos := workspace.repositories(root) or { return err }
	mut selected := []Repository{}
	for repo in repos {
		if repo.root == real {
			selected = [repo.clone()]
			break
		}
	}
	if selected.len == 0 {
		mut best := -1
		for i, repo in repos {
			if has_path_prefix(&real, &repo.root) && (best < 0 || repo.root.len > repos[best].root.len) {
				best = i
			}
		}
		if best >= 0 { selected << repos[best].clone() }
	}
	if selected.len == 0 { return []RepositoryInfo{} }
	repo := selected[0].clone()
	info := api.shared.cell.get().services.repo_branch_info(&repo) or { return err }
	return [RepositoryInfo{
		root:          repo.root.clone()
		relative_path: real[repo.root.len..].trim_left('/\\')
		branch:        if v := info.head {
			v.clone()
		} else {
			none
		}
		commit:        if v := info.head_commit { v.clone() } else { none }
		upstream:      if v := info.upstream {
			v.clone()
		} else {
			none
		}
		ahead:         info.ahead
		remotes:       plugin_remotes(&api.shared.cell.get().services, &repo) or { return err }
	}]
}

pub fn (api &PluginApi) vcs_fetch(root &string, cancel &CancellationToken) ! {
	workspace := api.shared.workspace() or { return failed('the project is in Restricted Mode: git does not run there') }
	if !workspace.trusted(root) {
		return failed('the project is in Restricted Mode: git does not run there')
	}
	found := api.repo(root) or { return err }
	if found.len == 0 { return not_found('the project is not in a git repository') }
	api.shared.cell.get().services.repo_fetch(&found[0], cancel) or {
		if cancel.is_cancelled() { return cancelled() }
		return failed(err.msg())
	}
}

pub fn (api &PluginApi) vcs_log(root &string, path &Scope, limit int, cancel &CancellationToken) ![]CommitInfo {
	found := api.read_repo(root) or { return err }
	real := if path.present {
		window_scope(resolve_new_in_root(root, &path.window) or { return err })
	} else {
		Scope{}
	}
	if found.len == 0 || limit == 0 { return []CommitInfo{} }
	commits := api.shared.cell.get().services.repo_log(&found[0], &real, clamp_int(limit, 0, 1000), cancel) or { return err }
	mut out := []CommitInfo{}
	for c in commits {
		out << CommitInfo{
			id:           c.id.clone()
			short_id:     c.short_id.clone()
			author:       c.author.clone()
			author_email: c.author_email.clone()
			date:         i64(c.time_ms / 1000.0)
			subject:      c.summary.clone()
			body:         if i := c.message.index('\n') {
				c.message[i + 1..].trim_left('\n')
			} else {
				''
			}
			parents:      c.parents.clone()
		}
	}
	return out
}

pub fn (api &PluginApi) vcs_blame(scope &Scope, root &string, path &string) ![]BlameLine {
	found := api.read_repo(root) or { return err }
	real := resolve_new_in_root(root, path) or { return err }
	if found.len == 0 { return []BlameLine{} }
	workspace := api.shared.workspace() or { return cancelled() }
	text := if t := workspace.buffer_text_in(scope, &real) {
		window_scope(t.clone())
	} else {
		Scope{}
	}
	encoding := workspace.vcs_encoding(&real)
	lines := api.shared.cell.get().services.repo_blame(&found[0], &real, &text, &encoding) or { return err }
	mut out := []BlameLine{}
	for i, line in lines {
		out << BlameLine{ line: u32(i), commit: line.commit.clone(), author: line.author.clone(), date: i64(line.time_ms / 1000.0), summary: line.summary.clone() }
	}
	return out
}

pub fn (api &PluginApi) vcs_diff(root &string, path &Scope, against &Scope, cancel &CancellationToken) !MaybeString {
	found := api.read_repo(root) or { return err }
	real := if path.present {
		window_scope(resolve_new_in_root(root, &path.window) or { return err })
	} else {
		Scope{}
	}
	if found.len == 0 { return MaybeString{} }
	patch := api.shared.cell.get().services.repo_patch(&found[0], &real, against, 4 << 20, cancel) or { return err }
	return MaybeString{ value: patch }
}

fn commit_draft(workspace &WorkspaceHandle, services &Services, selection CommitSelection, cancel &CancellationToken) !CommitDraft {
	mut budget := max_commit_diff
	mut changes := []CommitChange{}
	for chosen in selection.repositories {
		if cancel.is_cancelled() { return cancelled() }
		if !workspace.git_enabled(&chosen.root) {
			return failed('git is disabled for this project')
		}
		found := services.repo_discover(&chosen.root) or { return err }
		if found.len == 0 { return not_found('no repository at ${chosen.root}') }
		mut repo := found[0].clone()
		repo.execution_allowed = true
		repo.git_executable = workspace.git_executable(&chosen.root)
		pending := services.repo_pending_changes(&repo, &chosen.options, budget, workspace) or { return err }
		for change in pending {
			if diff := change.diff { budget -= if diff.len < budget { diff.len } else { budget } }
			mut item := change.clone()
			item.repository = repo.root.clone()
			changes << item
		}
	}
	return CommitDraft{ revision: selection.revision, message: selection.message.clone(), amend: selection.amend, changes: changes }
}

pub fn (api &PluginApi) pending_commit(scope &Scope, cancel &CancellationToken) ![]CommitDraft {
	client := from_window(scope, &literal_2ac2280eb6) or { return err }
	workspace := api.shared.workspace() or { return cancelled() }
	root := workspace.project_of(client) or { return not_found('window project closed') }
	if !workspace.trusted(&root) {
		return invalid('the project is in Restricted Mode: git does not run there')
	}
	answer := api.ask_commit(client, CommitRequest{ kind: .selection }, cancel, commit_selection_timeout) or { return err }
	match answer.kind {
		.no_repository { return []CommitDraft{} }
		.selection {
			return [commit_draft(&workspace, &api.shared.cell.get().services, answer.selection.clone(), cancel) or { return err }]
		}
		.done, .stale { return failed('unexpected answer to commit selection') }
	}
}

pub fn (api &PluginApi) set_commit_message(scope &Scope, revision u64, message string) ! {
	client := from_window(scope, &literal_eda2db4e36) or { return err }
	cancel := new_cancellation_token()
	answer := api.ask_commit(client, CommitRequest{ kind: .set_message, revision: revision, message: message }, &cancel, commit_message_timeout) or { return err }
	match answer.kind {
		.done { return }
		.stale { return stale() }
		.no_repository { return invalid('the project has no repository') }
		.selection { return failed('unexpected answer to setting the commit message') }
	}
}
