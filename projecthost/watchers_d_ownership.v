module projecthost

import os
import maven
import json2 as native_json

pub enum WatchKind {
	project
	content
	light
	scratch
	language_server
	metadata
}

pub struct WatchCallback implements IClone {
pub:
	hooks ProjectHooks
	kind  WatchKind
	root  string
}

pub fn (callback &WatchCallback) changed(batch &FsBatch) {
	mut project := callback.hooks.upgrade() or { return }
	defer { project.drop() }
	if project.is_closed() { return }
	match callback.kind {
		.project { project.project_files_changed(batch) }
		.content { project.content_files_changed(&callback.root, batch) }
		.light { project.light_files_changed(batch) }
		.scratch {
			project.ignored(EngineRequest{ op: .disk_changed, root: project.root(), window: project.window(), paths: changed_paths(batch) })
		}
		.language_server {
			project.cell.get().lsp.watched_files_changed(&batch.created, &batch.modified, &batch.removed, &batch.excluded_dirs)
		}
		.metadata {
			for path in batch.vcs {
				if vcs_path_changed(&path, &project.cell.get().services) {
					project.emit(.vcs_changed, project.root())
					break
				}
			}
		}
	}
}

fn changed_paths(batch &FsBatch) []string {
	mut paths := batch.created.clone()
	paths << batch.modified.clone()
	return paths.clone()
}

pub fn ignored_changes(batch &FsBatch) ([]string, []string) {
	mut existing := []string{}
	mut removed := []string{}
	for path in batch.ignored {
		if os.exists(path.clone()) || os.is_link(path.clone()) {
			existing << path.clone()
		} else {
			removed << path.clone()
		}
	}
	return existing.clone(), removed.clone()
}

fn record_external_changes(project &Project, changed &[]string, removed &[]string) {
	for index in 0 .. int_min(changed.len, history_batch_limit) {
		project.ignored(EngineRequest{ op: .history_record_file, root: project.root(), window: project.window(), path: changed[index].clone(), name: 'External change' })
	}
	if removed.len > 0 {
		project.ignored(EngineRequest{ op: .history_removed, root: project.root(), window: project.window(), paths: removed.clone() })
	}
}

fn (p &Project) light_files_changed(batch &FsBatch) {
	changed := changed_paths(batch)
	p.ignored(EngineRequest{ op: .disk_changed, root: p.root(), window: p.window(), paths: changed.clone() })
	record_external_changes(p, &changed, &batch.removed)
}

fn (p &Project) content_files_changed(root &string, batch &FsBatch) {
	changed := changed_paths(batch)
	ignored, gone := ignored_changes(batch)
	mut updated := changed.clone()
	updated << ignored.clone()
	mut removed := batch.removed.clone()
	removed << gone.clone()
	p.ignored(EngineRequest{ op: .index_ignore_rules, root: p.root(), window: p.window(), paths: batch.ignore_rules.clone() })
	p.ignored(EngineRequest{ op: .index_update, root: p.root(), window: p.window(), paths: updated.clone(), removed: removed })
	mut all := changed.clone()
	all << batch.removed.clone()
	if composer_changed(root, &all) || ts_config_changed(&all) {
		p.cell.get().lsp.reconfigure_soon()
	}
	if !p.is_light() {
		p.ignored(EngineRequest{ op: .kotlin_files, root: p.root(), window: p.window(), paths: all })
		p.ignored(EngineRequest{ op: .phpstan_removed, root: p.root(), window: p.window(), paths: batch.removed.clone() })
	}
	p.ignored(EngineRequest{ op: .disk_changed, root: p.root(), window: p.window(), paths: updated })
	record_external_changes(p, &changed, &batch.removed)
	for path in batch.vcs {
		if vcs_path_changed(&path, &p.cell.get().services) {
			p.emit(.vcs_changed, root.clone())
			break
		}
	}
}

pub fn (p &Project) project_files_changed(batch &FsBatch) {
	if p.is_closed() { return }
	changed := changed_paths(batch)
	ignored, gone := ignored_changes(batch)
	mut updated := changed.clone()
	updated << ignored.clone()
	mut removed := batch.removed.clone()
	removed << gone.clone()
	mut touched := changed.clone()
	touched << batch.removed.clone()
	p.ignored(EngineRequest{ op: .index_ignore_rules, root: p.root(), window: p.window(), paths: batch.ignore_rules.clone() })
	p.ignored(EngineRequest{ op: .index_update, root: p.root(), window: p.window(), paths: updated.clone(), removed: removed })
	p.ignored(EngineRequest{ op: .kotlin_files, root: p.root(), window: p.window(), paths: touched.clone() })
	p.ignored(EngineRequest{ op: .phpstan_removed, root: p.root(), window: p.window(), paths: batch.removed.clone() })
	mut created_removed := batch.created.clone()
	created_removed << batch.removed.clone()
	p.ignored(EngineRequest{ op: .lsp_project_files, root: p.root(), window: p.window(), paths: created_removed.clone() })
	p.cell.get().lsp.watched_files_changed(&batch.created, &batch.modified, &batch.removed, &batch.excluded_dirs)
	if composer_changed(&p.cell.get().root, &touched) || ts_config_changed(&touched) {
		p.cell.get().lsp.reconfigure_soon()
	}
	if p.is_trusted() {
		loading := p.operation(EngineRequest{ op: .environment_loading, root: p.root(), window: p.window() }) or { EngineReply{ flag: true } }
		if !loading.flag {
			offer := p.operation(EngineRequest{ op: .direnv_reload_offer, root: p.root(), window: p.window(), paths: touched.clone() }) or { EngineReply{} }
			if offer.paths.len > 0 {
				p.cell.get().services.emit(&Event{ kind: .direnv, root: p.root(), window: p.window(), body: [offer.paths[0].clone()] })
			}
		}
	}
	p.ignored(EngineRequest{ op: .disk_changed, root: p.root(), window: p.window(), paths: updated })
	p.ignored(EngineRequest{ op: .plugin_invalidate, root: p.root(), window: p.window(), paths: touched.clone() })
	if p.cell.get().files_events_active.load() {
		p.ignored(EngineRequest{ op: .plugin_files, root: p.root(), window: p.window(), paths: batch.created.clone(), removed: batch.removed.clone(), ignore_rules: batch.modified.clone(), excluded_dirs: batch.excluded_dirs.clone() })
	}
	for path in created_removed {
		marker := p.operation(EngineRequest{ op: .framework_marker, root: p.root(), window: p.window(), path: path.clone() }) or { EngineReply{} }
		if marker.flag {
			p.ignored(EngineRequest{ op: .framework_redetect, root: p.root(), window: p.window() })
			break
		}
	}
	record_external_changes(p, &changed, &batch.removed)
	if p.is_trusted() && batch.removed.len > 0 { delete_deployed(p.clone(), batch.removed.clone()) }
	mut affects := false
	for path in touched {
		if rel := relative_to(&path, &p.cell.get().root) {
			answer := p.operation(EngineRequest{ op: .affects_roots, root: p.root(), window: p.window(), path: rel.clone() }) or { EngineReply{} }
			if answer.flag {
				affects = true
				break
			}
		}
	}
	if affects {
		forget_gradle_discovery(&p.cell.get().root)
		p.ignored(EngineRequest{ op: .forget_gradle, root: p.root(), window: p.window() })
		fresh := p.cell.get().services.detect_roots(&p.cell.get().root)
		mut state := <-p.cell.get().state
		changed_roots := fresh != state.detected_roots
		settings := state.settings.clone()
		members := state.member_excludes.clone()
		if changed_roots { state.detected_roots = fresh.clone() }
		p.cell.get().state <- state
		if changed_roots {
			cache := p.build_cache_dir()
			roots := content_roots(&settings, &p.cell.get().root, &cache, p.is_trusted(), &p.cell.get().services)
			index := index_roots(&p.cell.get().root, roots, &settings, &members, &p.cell.get().services)
			p.ignored(EngineRequest{ op: .index_set_scope, root: p.root(), window: p.window(), index_roots: index, paths: exclude_globs(&p.cell.get().root, &settings, &fresh, &members) })
			p.emit(.roots_changed, p.root())
		}
	}
	state := <-p.cell.get().state
	mut known := []string{}
	for repo in state.repos { known << repo.root.clone() }
	p.cell.get().state <- state
	mut git_paths := changed.clone()
	git_paths << batch.removed.clone()
	git_paths << batch.vcs.clone()
	mut git_dirs := false
	for path in git_paths {
		text := path.replace('\\', '/')
		mut dir := []string{}
		if text.ends_with('/.git/HEAD') {
			dir << os.dir(os.dir(path.clone()))
		} else if text.ends_with('/.git') {
			dir << os.dir(path.clone())
		}
		if dir.len > 0 && ((dir[0] in known) != os.exists(path.clone())) {
			git_dirs = true
			break
		}
	}
	for path in batch.vcs {
		parts := path.replace('\\', '/').split('/')
		at := parts.index('.git')
		if at >= 0 && at + 1 < parts.len && parts[at + 1] == 'worktrees' && parts.len - at - 1 <= 2 {
			git_dirs = true
		}
	}
	for path in batch.created {
		if os.exists(os.join_path(path.clone(), '.git')) {
			git_dirs = true
			break
		}
	}
	if git_dirs { scan_repositories(p) }
	mut vcs_moved := false
	for path in batch.vcs {
		if vcs_path_changed(&path, &p.cell.get().services) {
			vcs_moved = true
			break
		}
	}
	if git_dirs || vcs_moved { p.emit(.vcs_changed, p.root()) }
	p.report_watch_limit()
}

fn light_watcher(project &Project, dir &string) !Watcher {
	return project.cell.get().services.start_watch(dir, &[]string{}, true, WatchCallback{ hooks: project.hooks(), kind: .light, root: dir.clone() }) or { return err }
}

fn content_root_watcher(project &Project, dir &string, excludes &[]string) ?Watcher {
	watcher := project.cell.get().services.start_watch(dir, excludes, false, WatchCallback{ hooks: project.hooks(), kind: .content, root: dir.clone() }) or {
		project.warning('content root watcher ${*dir}: ${err.msg()}')
		return none
	}
	return watcher
}

pub fn (p &Project) watch_light_dir(dir &string) {
	if !p.is_light() { return }
	canonical_dir := canonical(dir) or { dir.clone() }
	state := <-p.cell.get().state
	mut present := canonical_dir == p.cell.get().root
	for watcher in state.content_watchers {
		if watcher.root == canonical_dir {
			present = true
			break
		}
	}
	p.cell.get().state <- state
	if present { return }
	watcher := light_watcher(p, &canonical_dir) or {
		p.warning('watching ${canonical_dir}: ${err.msg()}')
		return
	}
	mut next := <-p.cell.get().state
	next.content_watchers << watcher
	p.cell.get().state <- next
}

pub fn (p &Project) watch_for_language_servers(roots []string) {
	mut state := <-p.cell.get().state
	mut retained := []Watcher{}
	mut removed := []u64{}
	for watcher in state.lsp_watchers {
		if watcher.root in roots { retained << watcher.clone() } else { removed << watcher.id }
	}
	state.lsp_watchers = retained.clone()
	p.cell.get().state <- state
	for id in removed { p.cell.get().services.stop_watch(id) }
	mut present := []string{}
	for watcher in retained { present << watcher.root.clone() }
	for root in roots {
		if root in present || !os.is_dir(root.clone()) { continue }
		watcher := p.cell.get().services.start_watch(&root, &[]string{}, false, WatchCallback{ hooks: p.hooks(), kind: .language_server, root: root.clone() }) or {
			p.warning('language server watcher ${root}: ${err.msg()}')
			continue
		}
		mut next := <-p.cell.get().state
		next.lsp_watchers << watcher
		p.cell.get().state <- next
	}
}

fn maven_external_roots(root &string, cache &string, settings &Settings, trusted bool) []string {
	mut out := maven.external_pom_dirs(root, &settings.maven.linked_projects)
	if trusted {
		profiles := synced_maven_profiles(cache, &settings.maven)
		for path in maven.reactor_external_dirs(root, &profiles, &settings.maven.unlinked_projects) {
			if path !in out { out << path.clone() }
		}
	}
	mut sorted := out.clone()
	sorted.sort()
	mut outer := []string{}
	for path in sorted {
		if within(&path, root) { continue }
		mut nested := false
		for prior in outer {
			if within(&path, &prior) {
				nested = true
				break
			}
		}
		if !nested { outer << path.clone() }
	}
	return outer.clone()
}

pub fn synced_maven_profiles(cache &string, settings &maven.MavenSettings) []string {
	file := os.join_path(cache.clone(), 'maven-profiles.json')
	text := os.read_file(file) or { '[]' }
	choices := native_json.decode[[]string](text) or { []string{} }
	mut candidates := settings.active_profiles.split(',')
	candidates << choices.clone()
	mut profiles := []string{}
	mut disabled := []string{}
	for item in candidates {
		name := item.trim_space()
		if name == '' || name in profiles { continue }
		profiles << name.clone()
		if name.starts_with('!') || name.starts_with('-') { disabled << name[1..] }
	}
	mut out := []string{}
	for name in profiles { if name !in disabled { out << name.clone() } }
	return out.clone()
}

pub fn (p &Project) refresh_index_scope() {
	if p.is_light() { return }
	settings := p.settings()
	members := member_excludes(&settings, &p.cell.get().root, &p.cell.get().config_dir, &p.cell.get().services)
	mut state := <-p.cell.get().state
	state.member_excludes = members.clone()
	p.cell.get().state <- state
	roots := p.content_roots()
	excludes := p.exclude_globs()
	p.cell.get().lsp.set_content_roots(language_server_roots(&p.cell.get().root, roots.clone(), &p.cell.get().services))
	cache := p.build_cache_dir()
	p.cell.get().lsp.set_jdtls_import_roots(maven_external_roots(&p.cell.get().root, &cache, &settings, p.is_trusted()))
	index := index_roots(&p.cell.get().root, roots.clone(), &settings, &members, &p.cell.get().services)
	p.ignored(EngineRequest{ op: .index_set_scope, root: p.root(), window: p.window(), index_roots: index, paths: excludes.clone() })
	mut old := <-p.cell.get().state
	main := old.main_watcher.clone()
	mut retained := []Watcher{}
	mut removed := []u64{}
	for watcher in old.content_watchers {
		if watcher.root in roots { retained << watcher.clone() } else { removed << watcher.id }
	}
	old.content_watchers = retained.clone()
	p.cell.get().state <- old
	for id in removed { p.cell.get().services.stop_watch(id) }
	for watcher in main { p.cell.get().services.set_watch_excludes(watcher.id, &excludes) }
	mut known := []string{}
	for watcher in retained {
		own := p.exclude_globs_in(&watcher.root)
		p.cell.get().services.set_watch_excludes(watcher.id, &own)
		known << watcher.root.clone()
	}
	for root in roots {
		if root in known { continue }
		own := p.exclude_globs_in(&root)
		if watcher := content_root_watcher(p, &root, &own) {
			mut next := <-p.cell.get().state
			next.content_watchers << watcher.clone()
			p.cell.get().state <- next
		}
	}
}

fn (p &Project) report_watcher_start(watcher &Watcher) {
	if watcher.polling_reason.len > 0 { p.watch_warning(watcher.polling_reason[0].clone()) }
	if watcher.unwatched_reason.len > 0 {
		p.watch_warning(watcher.unwatched_reason[0].clone())
		mut state := <-p.cell.get().state
		state.watch_limit_warned = true
		p.cell.get().state <- state
	}
}

fn (p &Project) watch_warning(message string) {
	p.cell.get().services.emit(&Event{ kind: .notify, root: p.root(), window: p.window(), level: .warning, title: 'External file changes sync may be slow', body: [message] })
}

fn (p &Project) report_watch_limit() {
	mut state := <-p.cell.get().state
	if state.watch_limit_warned {
		p.cell.get().state <- state
		return
	}
	main := state.main_watcher.clone()
	p.cell.get().state <- state
	if main.len == 0 { return }
	reasons := p.cell.get().services.watch_reason(main[0].id)
	if reasons.len == 0 { return }
	mut next := <-p.cell.get().state
	already := next.watch_limit_warned
	next.watch_limit_warned = true
	p.cell.get().state <- next
	if !already { p.watch_warning(reasons[0].clone()) }
}

fn git_metadata_watch(project &Project) {
	id := project.cell.get().services.metadata_watch(&project.cell.get().root, WatchCallback{ hooks: project.hooks(), kind: .metadata, root: project.root() }) or {
		project.warning(err.msg())
		return
	}
	mut state := <-project.cell.get().state
	state.metadata_watch = [id]
	mut roots := []string{}
	for repo in state.repos { roots << repo.root.clone() }
	project.cell.get().state <- state
	project.ignored(EngineRequest{ op: .metadata_set_repos, root: project.root(), window: project.window(), paths: roots, number: id })
}

fn db_sources_watch(project &Project) {
	id := project.cell.get().services.db_watch(&project.cell.get().root, project.hooks()) or {
		project.warning(err.msg())
		return
	}
	mut state := <-project.cell.get().state
	state.db_watch = [id]
	project.cell.get().state <- state
}

pub fn (hooks &ProjectHooks) db_sources_changed() {
	mut project := hooks.upgrade() or { return }
	defer { project.drop() }
	spawn reconcile_db(project.clone())
}

fn reconcile_db(project Project) {
	project.ignored(EngineRequest{ op: .reconcile_db_sources, root: project.root(), window: project.window() })
	project.emit(.db_sources_changed, project.root())
}
