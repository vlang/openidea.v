module projecthost

import os

pub fn detect_repositories(root &string, settings &Settings, build_cache &string, trusted bool, services &Services) ![]Repo {
	mut roots := [root.clone()]
	roots << content_roots(settings, root, build_cache, trusted, services)
	// The discovery adapter receives ignored-name settings and must also skip
	// Unity-generated directories only when their parent is a Unity project.
	return services.discover_repos(&roots, settings) or { return err }
}

pub fn discover_repositories(root &string, settings &Settings, build_cache &string, trusted bool, services &Services) ![]Repo {
	if !settings.git_enabled { return []Repo{} }
	found := detect_repositories(root, settings, build_cache, trusted, services) or { return err }
	mut repos := []Repo{}
	for index in 0 .. found.len {
		repo := &found[index]
		mut excluded := false
		for path in settings.vcs_excluded {
			directory := resolve(root, &path)
			if within(&repo.root, &directory) {
				excluded = true
				break
			}
		}
		if !excluded { repos << repo.clone() }
	}
	for path in settings.vcs_added {
		directory := resolve(root, &path)
		repo := services.discover_repo(&directory) or { return err }
		mut known := false
		for i in 0 .. repos.len {
			if repos[i].root == repo.root {
				known = true
				break
			}
		}
		if !known { repos << repo.clone() }
	}
	return repos.clone()
}

pub fn (p &Project) detected_repository_roots() ![]string {
	settings := p.settings()
	cache := p.build_cache_dir()
	repos := detect_repositories(&p.cell.get().root, &settings, &cache, p.is_trusted(), &p.cell.get().services) or { return err }
	mut roots := []string{}
	for repo in repos { roots << repo.root.clone() }
	return roots.clone()
}

pub fn scan_repositories(project &Project) {
	settings := project.settings()
	cache := project.build_cache_dir()
	found := discover_repositories(&project.cell.get().root, &settings, &cache, project.is_trusted(), &project.cell.get().services) or {
		project.warning('looking for git repositories: ${err.msg()}')
		return
	}
	mut new_roots := []string{}
	for repo in found { new_roots << repo.root.clone() }
	mut state := <-project.cell.get().state
	mut old_roots := []string{}
	for repo in state.repos { old_roots << repo.root.clone() }
	changed := old_roots != new_roots
	metadata := state.metadata_watch.clone()
	if changed { state.repos = found.clone() }
	project.cell.get().state <- state
	if changed {
		if metadata.len > 0 {
			project.ignored(EngineRequest{ op: .metadata_set_repos, root: project.root(), window: project.window(), paths: new_roots, number: metadata[0] })
		}
		project.emit(.vcs_changed, project.root())
	}
}

pub fn (p &Project) refresh_repositories() { scan_repositories(p) }

pub fn (p &Project) git_enabled() bool { return p.settings().git_enabled }

pub fn (p &Project) git_executable() ?string {
	settings := p.settings()
	git := settings.git_executable.trim_space()
	if p.is_trusted() && git != '' { return git.clone() }
	return none
}

pub fn (p &Project) repos() []Repo {
	state := <-p.cell.get().state
	mut repos := state.repos.clone()
	p.cell.get().state <- state
	mut git := []string{}
	if executable := p.git_executable() { git << executable.clone() }
	for index in 0 .. repos.len {
		repos[index].execution_allowed = p.is_trusted()
		repos[index].git_executable = git.clone()
	}
	return repos.clone()
}

pub fn (p &Project) with_repo_at[T](at &[]string, operation fn (&Repo) !T) !T {
	repos := p.repos()
	if at.len > 0 {
		for index in 0 .. repos.len {
			if repos[index].root == at[0] {
				return p.run_in[T](&repos[index], operation) or { return err }
			}
		}
		return unavailable('${at[0]} is not a git repository of the project')
	}
	if repos.len == 0 { return unavailable('project is not a git repository') }
	return p.run_in[T](&repos[0], operation) or { return err }
}

pub fn (p &Project) with_repo_of[T](path &string, operation fn (&Repo) !T) !T {
	repos := p.repos()
	mut selected := -1
	mut longest := -1
	for index in 0 .. repos.len {
		if within(path, &repos[index].root) && repos[index].root.len > longest {
			selected = index
			longest = repos[index].root.len
		}
	}
	if selected < 0 { return unavailable('${*path} is not in a git repository') }
	return p.run_in[T](&repos[selected], operation) or { return err }
}

fn (p &Project) run_in[T](repo &Repo, operation fn (&Repo) !T) !T {
	settings := p.settings()
	mut configured := repo.clone()
	configured.ignored_names = settings.ignored_names.clone()
	configured.cli_status = settings.git_cli_status
	configured.automatic_shelf = if settings.git_shelve {
		[os.join_path(p.root(), '.openidea', 'shelf')]
	} else {
		[]string{}
	}
	configured.shelf_root = if !settings.git_staging_area { [p.root()] } else { []string{} }
	return operation(&configured) or { return err }
}

pub fn (p &Project) with_repo[T](operation fn (&Repo) !T) !T {
	return p.with_repo_at[T](&[]string{}, operation) or { return err }
}

pub fn (p &Project) with_backend_of[T](path &string, operation fn (&Repo) !T) !T {
	return p.with_repo_of[T](path, operation) or { return err }
}

pub fn (p &Project) with_backend_at[T](at &[]string, operation fn (&Repo) !T) !T {
	return p.with_repo_at[T](at, operation) or { return err }
}

pub fn (p &Project) with_log_backend_at[T](at &[]string, operation fn (&Repo) !T) !T {
	return p.with_log_repo_at[T](at, operation) or { return err }
}

pub fn (p &Project) with_log_backend_of[T](path &string, operation fn (&Repo) !T) !T {
	return p.with_log_repo_of[T](path, operation) or { return err }
}

pub fn (p &Project) with_backend_recorded[T](at &[]string, name &[]string, operation fn (&Repo) !T) !T {
	return p.with_repo_recorded[T](at, name, operation) or { return err }
}

pub fn (p &Project) open_external_log(path &string) !string {
	canonical_root := canonical(path) or { return err }
	mut repo := p.cell.get().services.discover_repo(&canonical_root) or { return err }
	repo.execution_allowed = false
	root := repo.root.clone()
	mut state := <-p.cell.get().state
	mut exists := false
	for index in 0 .. state.external_log_repos.len {
		if state.external_log_repos[index].root == root {
			exists = true
			break
		}
	}
	if !exists { state.external_log_repos << repo.clone() }
	p.cell.get().state <- state
	return root
}

pub fn (p &Project) with_log_repo_at[T](at &[]string, operation fn (&Repo) !T) !T {
	if at.len == 0 { return p.with_repo_at[T](at, operation) or { return err } }
	repos := p.repos()
	for index in 0 .. repos.len {
		if repos[index].root == at[0] { return p.with_repo_at[T](at, operation) or { return err } }
	}
	state := <-p.cell.get().state
	mut selected := []Repo{}
	for index in 0 .. state.external_log_repos.len {
		if state.external_log_repos[index].root == at[0] {
			selected << state.external_log_repos[index].clone()
			break
		}
	}
	p.cell.get().state <- state
	if selected.len == 0 { return unavailable('external Git log is not open') }
	repo := selected[0].clone()
	return operation(&repo) or { return err }
}

pub fn (p &Project) with_log_repo_of[T](path &string, operation fn (&Repo) !T) !T {
	repos := p.repos()
	for index in 0 .. repos.len {
		if within(path, &repos[index].root) {
			return p.with_repo_of[T](path, operation) or { return err }
		}
	}
	state := <-p.cell.get().state
	mut selected := -1
	mut longest := -1
	for index in 0 .. state.external_log_repos.len {
		if within(path, &state.external_log_repos[index].root) && state.external_log_repos[index].root.len > longest {
			selected = index
			longest = state.external_log_repos[index].root.len
		}
	}
	if selected < 0 {
		p.cell.get().state <- state
		return unavailable('path is not in an open Git log')
	}
	repo := state.external_log_repos[selected].clone()
	p.cell.get().state <- state
	return operation(&repo) or { return err }
}

pub fn (p &Project) with_disk_sync[T](operation fn () !T) !T {
	result := operation() or {
		p.ignored(EngineRequest{ op: .sync_after_disk_change, root: p.root(), window: p.window() })
		return err
	}
	p.ignored(EngineRequest{ op: .sync_after_disk_change, root: p.root(), window: p.window() })
	return result
}

pub fn (p &Project) with_repo_recorded[T](at &[]string, operation_name &[]string, operation fn (&Repo) !T) !T {
	if operation_name.len > 0 {
		label := 'Before ${operation_name[0]}'
		p.history_label(&label)
		status := p.with_repo_at[EngineReply](at, fn [p] (repo &Repo) !EngineReply {
			return p.operation(EngineRequest{ op: .repo_status, root: p.root(), window: p.window(), repo: repo.clone() }) or { return err }
		}) or { EngineReply{} }
		for index in 0 .. int_min(status.paths.len, history_batch_limit) {
			p.ignored(EngineRequest{ op: .history_record_file, root: p.root(), window: p.window(), path: status.paths[index].clone(), name: label.clone() })
		}
	}
	result := p.with_repo_at[T](at, operation) or {
		p.ignored(EngineRequest{ op: .sync_after_disk_change, root: p.root(), window: p.window() })
		if operation_name.len > 0 {
			label := 'After ${operation_name[0]}'
			p.history_label(&label)
		}
		return err
	}
	p.ignored(EngineRequest{ op: .sync_after_disk_change, root: p.root(), window: p.window() })
	if operation_name.len > 0 {
		label := 'After ${operation_name[0]}'
		p.history_label(&label)
	}
	return result
}

fn int_min(a int, b int) int { return if a < b { a } else { b } }

fn (p &Project) history_label(label &string) {
	p.ignored(EngineRequest{ op: .history_label, root: p.root(), window: p.window(), name: label.clone() })
}

pub fn (p &Project) record_before_refactoring(paths &[]string, name &string) {
	label := 'Before refactoring: ${*name}'
	for path in paths {
		if document := p.document_for(path) {
			p.ignored(EngineRequest{ op: .history_record_event, root: p.root(), window: p.window(), path: path.clone(), text: document.text.clone(), name: label.clone() })
		} else {
			p.ignored(EngineRequest{ op: .history_record_file, root: p.root(), window: p.window(), path: path.clone(), name: label.clone(), flag: true })
		}
	}
}

pub fn (p &Project) text_of(path &string) !string {
	if document := p.document_for(path) { return document.text.clone() }
	loaded := p.operation(EngineRequest{ op: .load_file, root: p.root(), window: p.window(), path: path.clone() }) or { return err }
	return loaded.text.replace('\r\n', '\n').replace('\r', '\n')
}

pub fn (p &Project) vcs_encoding(path &string, revision &[]string) !TextEncoding {
	charset := p.file_encoding(path, revision) or { return err }
	return p.vcs_text_encoding(path, &charset) or { return err }
}

pub fn (p &Project) staged_file_encoding(path &string, bytes &[]u8) !TextEncoding {
	result := p.operation(EngineRequest{ op: .detect_encoding, root: p.root(), window: p.window(), path: path.clone(), bytes: bytes.clone() }) or { return err }
	return p.vcs_text_encoding(path, &result.text) or { return err }
}

fn (p &Project) vcs_text_encoding(path &string, charset &string) !TextEncoding {
	conversion := p.operation(EngineRequest{ op: .native_to_ascii, root: p.root(), window: p.window(), path: path.clone() }) or { return err }
	return TextEncoding{ charset: charset.clone(), native_to_ascii: conversion.flag }
}

fn (p &Project) file_encoding(path &string, revision &[]string) !string {
	if document := p.document_for(path) {
		if document.encoding == '' { return error('unknown document encoding') }
		return document.encoding.clone()
	}
	if os.is_file(path.clone()) {
		loaded := p.operation(EngineRequest{ op: .load_file, root: p.root(), window: p.window(), path: path.clone() }) or { return err }
		if loaded.paths.len == 0 || loaded.paths[0] == '' { return error('unknown file encoding') }
		return loaded.paths[0].clone()
	}
	bytes := p.with_log_repo_of[EngineReply](path, fn [p, path, revision] (repo &Repo) !EngineReply {
		return p.operation(EngineRequest{ op: .repo_file_bytes, root: p.root(), window: p.window(), repo: repo.clone(), path: path.clone(), paths: revision.clone() }) or { return err }
	}) or { return err }
	detected := p.operation(EngineRequest{ op: .detect_encoding, root: p.root(), window: p.window(), path: path.clone(), bytes: bytes.bytes.clone() }) or { return err }
	return detected.text.clone()
}
