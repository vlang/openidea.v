module projecthost

import os
import sync.arc
import lspmanager

pub struct HostConfig implements IClone {
pub:
	config_dir     string
	data_dir       string
	local_data_dir string
	home_dir       string
	services       Services
}

struct OpenGate implements IClone, Drop {
	cell arc.Arc[GateCell]
}

struct GateCell implements Drop {
	gate chan bool
}

fn new_gate() OpenGate {
	gate := chan bool{cap: 1}
	gate <- true
	return OpenGate{ cell: arc.new(GateCell{ gate: gate }) }
}

fn (g &OpenGate) clone() OpenGate { return OpenGate{ cell: g.cell.clone() } }

fn (mut g OpenGate) drop() { g.cell.drop() }

fn (mut g GateCell) drop() { g.gate.close() }

struct HostState {
mut:
	projects map[string]Project
	opening  map[string]OpenGate
}

struct HostCell implements Drop {
mut:
	config HostConfig
	state  chan HostState
}

pub struct Host implements IClone, Drop {
	cell arc.Arc[HostCell]
}

pub fn new_host(config HostConfig) Host {
	state := chan HostState{cap: 1}
	state <- HostState{}
	return Host{ cell: arc.new(HostCell{ config: config, state: state }) }
}

pub fn (h &Host) clone() Host { return Host{ cell: h.cell.clone() } }

pub fn (mut h Host) drop() { h.cell.drop() }

fn (mut c HostCell) drop() {
	mut state := <-c.state
	for key in state.projects.keys() { state.projects[key].begin_close() }
	state.projects = map[string]Project{}
	state.opening = map[string]OpenGate{}
	drop_owned(state)
	c.state.close()
	c.config = HostConfig{}
}

fn (h &Host) opening(window &string) OpenGate {
	mut state := <-h.cell.get().state
	if *window !in state.opening { state.opening[window.clone()] = new_gate() }
	gate := state.opening[*window].clone()
	h.cell.get().state <- state
	return gate
}

pub fn (h &Host) project(window &string) ?Project {
	state := <-h.cell.get().state
	if *window !in state.projects {
		h.cell.get().state <- state
		return none
	}
	project := state.projects[*window].clone()
	h.cell.get().state <- state
	return project
}

fn (h &Host) insert_project(window &string, project Project) {
	mut state := <-h.cell.get().state
	state.projects[window.clone()] = project
	h.cell.get().state <- state
}

pub fn (h &Host) close_project(window &string) {
	mut state := <-h.cell.get().state
	if *window !in state.projects {
		h.cell.get().state <- state
		return
	}
	mut project := state.projects[*window].clone()
	defer { project.drop() }
	// begin_close only changes atomic flags; external close work runs after the gate.
	project.begin_close()
	state.projects.delete(*window)
	h.cell.get().state <- state
	call_ignored(&h.cell.get().config.services, EngineRequest{ op: .close_detached, root: project.root(), window: window.clone(), incarnation: project.identity() })
}

pub fn (h &Host) open_project(window &string, requested_root &string) !Project {
	root := canonical(requested_root) or { return err }
	mut gate := h.opening(window)
	_ = <-gate.cell.get().gate
	defer {
		gate.cell.get().gate <- true
		gate.drop()
	}
	mut carried := []DocumentInfo{}
	if mut previous := h.project(window) {
		carried = previous.untitled_buffers()
		previous.drop()
	}
	// A malformed workspace is rejected before the currently open project is replaced.
	workspace := h.cell.get().config.services.workspace(&root) or { return err }
	if mut current := h.project(window) {
		if current.cell.get().root == root && !current.is_light() {
			state := <-current.cell.get().state
			status := Event{ kind: .index_state, root: root.clone(), window: window.clone(), indexing: state.indexing, files: state.indexed_files, symbols: state.indexed_symbols }
			current.cell.get().state <- state
			if status.indexing { h.cell.get().config.services.emit(&status) }
			retained := current.clone()
			current.drop()
			return retained
		}
		current.drop()
	}
	services := &h.cell.get().config.services
	claim := if !services.is_background(window) {
		services.engine(&EngineRequest{ op: .claim_background, root: root.clone(), window: window.clone() }) or { return err }
	} else {
		EngineReply{}
	}
	defer {
		if !services.is_background(window) {
			call_ignored(services, EngineRequest{ op: .release_background, root: root.clone(), window: window.clone(), number: claim.number })
		}
	}
	h.close_project(window)
	services.engine(&EngineRequest{ op: .wait_detached, root: root.clone(), window: window.clone() }) or { return err }
	trusted := services.trusted(&root) or { return err }
	mut post_start := []string{}
	if trusted {
		opened := services.engine(&EngineRequest{ op: .environment_opened, root: root.clone(), window: window.clone() }) or { return err }
		post_start = opened.paths.clone()
		call_ignored(services, EngineRequest{ op: .direnv_opened, root: root.clone(), window: window.clone() })
	}
	settings := services.settings(&h.cell.get().config.config_dir, &root)
	key := project_key(&root)
	cache := os.join_path(h.cell.get().config.local_data_dir.clone(), 'cache', key.clone())
	mut project := new_project(root.clone(), window.clone(), cache, h.cell.get().config.config_dir.clone(), h.cell.get().config.local_data_dir.clone(), false, trusted, settings.clone(), services.clone())
	defer { project.drop() }
	forget_gradle_discovery(&root)
	project.ignored(EngineRequest{ op: .forget_gradle, root: root.clone(), window: window.clone() })
	detected := services.detect_roots(&root)
	members := member_excludes(&settings, &root, &h.cell.get().config.config_dir, services)
	excludes := exclude_globs(&root, &settings, &detected, &members)
	build_cache := project.build_cache_dir()
	extra_roots := content_roots(&settings, &root, &build_cache, trusted, services)
	mut state := <-project.cell.get().state
	state.detected_roots = detected.clone()
	state.member_excludes = members.clone()
	project.cell.get().state <- state
	documents(&project, false) or { return err }
	project.operation(EngineRequest{ op: .load_history, root: root.clone(), window: window.clone(), path: os.join_path(h.cell.get().config.data_dir.clone(), 'history') }) or { return err }
	spawn prune_history(project.clone(), history_retention(&settings))
	index := index_roots(&root, extra_roots.clone(), &settings, &members, services)
	project.operation(EngineRequest{ op: .open_index, root: root.clone(), window: window.clone(), path: os.join_path(h.cell.get().config.local_data_dir.clone(), 'index', key.clone()), index_roots: index, paths: excludes.clone() }) or { return err }
	project.ignored(EngineRequest{ op: .configure_injections, root: root.clone(), window: window.clone() })
	project.cell.get().lsp.set_content_roots(language_server_roots(&root, extra_roots.clone(), services))
	project.cell.get().lsp.set_jdtls_import_roots(maven_external_roots(&root, &build_cache, &settings, trusted))
	install_lsp_hooks(&project, workspace.present)
	project.operation(EngineRequest{
		op:     .register_observers
		root:   root.clone()
		window: window.clone()
		paths:  [
			'syntax',
			'lsp',
			'history',
			'deploy',
		]
		hooks:  [project.hooks()]
	}) or { return err }
	for op in [EngineOp.create_kotlin, .create_phpstan, .create_tsc] {
		project.operation(EngineRequest{ op: op, root: root.clone(), window: window.clone(), settings: settings.clone() }) or { return err }
	}
	mut initial_repos := []Repo{}
	if settings.git_enabled {
		if enclosing := services.discover_repo(&root) {
			mut repo := enclosing.clone()
			repo.execution_allowed = trusted
			initial_repos << repo
		}
	}
	mut initial := <-project.cell.get().state
	initial.repos = initial_repos.clone()
	project.cell.get().state <- initial
	git_metadata_watch(&project)
	watcher := services.start_watch(&root, &excludes, false, WatchCallback{ hooks: project.hooks(), kind: .project, root: root.clone() }) or { return err }
	mut watched := <-project.cell.get().state
	watched.main_watcher = [watcher.clone()]
	project.cell.get().state <- watched
	project.report_watcher_start(&watcher)
	scratch := os.join_path(h.cell.get().config.data_dir.clone(), 'scratches')
	os.mkdir_all(scratch.clone()) or { project.warning('scratches watcher: ${err.msg()}') }
	if os.is_dir(scratch.clone()) {
		if scratch_watcher := services.start_watch(&scratch, &[]string{}, false, WatchCallback{ hooks: project.hooks(), kind: .scratch, root: scratch.clone() }) {
			mut scratch_state := <-project.cell.get().state
			scratch_state.scratch_watcher = [scratch_watcher.clone()]
			project.cell.get().state <- scratch_state
		} else {
			project.warning('scratches watcher: ${err.msg()}')
		}
	}
	for dir in extra_roots {
		own := root_globs(&settings, &members, &dir) or { excludes.clone() }
		if watch := content_root_watcher(&project, &dir, &own) {
			mut next := <-project.cell.get().state
			next.content_watchers << watch.clone()
			project.cell.get().state <- next
		}
	}
	spawn scan_repositories_owned(project.clone())
	paths := h.project_services(&root, &key, &settings, window)
	project.operation(EngineRequest{ op: .create_services, root: root.clone(), window: window.clone(), paths: service_paths(&paths), settings: settings.clone(), hooks: [project.hooks()] }) or { return err }
	db_sources_watch(&project)
	for op in [EngineOp.create_notebooks, .maintain_agent_registry, .create_diagnostics] {
		project.operation(EngineRequest{ op: op, root: root.clone(), window: window.clone(), hooks: [project.hooks()] }) or { return err }
	}
	services.bind_hooks(project.hooks()) or { project.warning(err.msg()) }
	h.insert_project(window, project.clone())
	for index_in_carried in 0 .. carried.len {
		info := carried[index_in_carried].clone()
		project.ignored(EngineRequest{ op: .restore_untitled, root: root.clone(), window: window.clone(), document: info.clone() })
		project.put_document(info)
	}
	for op in [EngineOp.prewarm_java, .start_kotlin, .start_phpstan, .apply_tsc] {
		project.ignored(EngineRequest{ op: op, root: root.clone(), window: window.clone() })
	}
	if post_start.len > 0 {
		project.ignored(EngineRequest{ op: .post_start, root: root.clone(), window: window.clone(), paths: post_start })
	}
	if trusted { spawn github_auth(project.clone()) }
	project.ignored(EngineRequest{ op: .ensure_container_python, root: root.clone(), window: window.clone() })
	return project.clone()
}

fn service_paths(paths &ProjectServicePaths) []string {
	return [paths.db_passwords.clone(), paths.db_history.clone(), paths.db_global_sources.clone(),
		paths.http_history.clone(), paths.agent_store.clone(), paths.worktrees.clone(),
		paths.models_file.clone(), paths.custom_agents.clone(), paths.home.clone()]
}

fn prune_history(project Project, retention Retention) {
	project.ignored(EngineRequest{ op: .history_retention, root: project.root(), window: project.window(), retention: retention })
}

fn scan_repositories_owned(project Project) { scan_repositories(&project) }

fn github_auth(project Project) {
	if !project.is_closed() {
		project.ignored(EngineRequest{ op: .apply_github_auth, root: project.root(), window: project.window() })
	}
}

pub fn (h &Host) project_services(root &string, key &string, _ &Settings, _ &string) ProjectServicePaths {
	config := &h.cell.get().config
	home := if config.home_dir != '' { config.home_dir.clone() } else { os.home_dir() }
	fallback_root := if home != '' { home.clone() } else { config.data_dir.clone() }
	fallback := os.join_path(fallback_root, '.openidea', 'worktrees', key.clone())
	worktrees := agent_worktrees_dir(root, fn [fallback] () string { return fallback.clone() })
	return ProjectServicePaths{ root: root.clone(), db_passwords: os.join_path(config.data_dir.clone(), 'db-passwords.json'), db_history: os.join_path(config.data_dir.clone(), 'db-history.json'), db_global_sources: config.data_dir.clone(), http_history: os.join_path(config.data_dir.clone(), 'http-history', key.clone()), agent_store: os.join_path(config.data_dir.clone(), 'agents', key.clone()), worktrees: worktrees, models_file: os.join_path(config.data_dir.clone(), 'agents', 'models.json'), custom_agents: os.join_path(config.config_dir.clone(), 'agents'), home: home }
}

pub fn (h &Host) open_light(window &string, file &string) !Project {
	canonical_file := canonical(file) or { return err }
	if os.is_dir(canonical_file.clone()) { return error('${canonical_file} is a folder') }
	dir := os.dir(canonical_file.clone())
	if dir == canonical_file { return error('no parent folder') }
	return h.open_light_in(window, dir.clone(), &[dir]) or { return err }
}

pub fn (h &Host) open_light_empty(window &string) !Project {
	home := if h.cell.get().config.home_dir != '' {
		h.cell.get().config.home_dir.clone()
	} else {
		os.home_dir()
	}
	dir := if home != '' { home.clone() } else { os.temp_dir() }
	return h.open_light_in(window, dir, &[]string{}) or { return err }
}

fn (h &Host) open_light_in(window &string, dir string, watch_dir &[]string) !Project {
	mut gate := h.opening(window)
	_ = <-gate.cell.get().gate
	defer {
		gate.cell.get().gate <- true
		gate.drop()
	}
	mut carried := []DocumentInfo{}
	if mut previous := h.project(window) {
		carried = previous.untitled_buffers()
		previous.drop()
	}
	if mut current := h.project(window) {
		if current.is_light() {
			if watch_dir.len > 0 {
				directory := watch_dir[0].clone()
				current.watch_light_dir(&directory)
			}
			retained := current.clone()
			current.drop()
			return retained
		}
		current.drop()
	}
	h.close_project(window)
	services := &h.cell.get().config.services
	if watch_dir.len > 0 {
		services.engine(&EngineRequest{ op: .wait_detached, root: watch_dir[0].clone(), window: window.clone() }) or { return err }
	}
	global_root := ''
	settings := services.settings(&h.cell.get().config.config_dir, &global_root)
	key := project_key(&dir)
	cache := os.join_path(h.cell.get().config.local_data_dir.clone(), 'cache', key.clone())
	mut project := new_project(dir.clone(), window.clone(), cache, h.cell.get().config.config_dir.clone(), h.cell.get().config.local_data_dir.clone(), true, false, settings.clone(), services.clone())
	defer { project.drop() }
	documents(&project, true) or { return err }
	project.operation(EngineRequest{ op: .load_history, root: dir.clone(), window: window.clone(), path: os.join_path(h.cell.get().config.data_dir.clone(), 'history') }) or { return err }
	project.operation(EngineRequest{ op: .unindexed_index, root: dir.clone(), window: window.clone() }) or { return err }
	project.cell.get().lsp.set_servers_hook(fn (_ string, _ []lspmanager.LanguageServerConfig) []lspmanager.LanguageServerConfig {
		return []lspmanager.LanguageServerConfig{}
	})
	project.operation(EngineRequest{
		op:     .register_observers
		root:   dir.clone()
		window: window.clone()
		paths:  [
			'syntax',
			'history',
		]
		hooks:  [project.hooks()]
	}) or { return err }
	mut watch_root := dir.clone()
	if watch_dir.len == 0 {
		watch_root = os.join_path(h.cell.get().config.local_data_dir.clone(), 'light-edit')
		os.mkdir_all(watch_root.clone()) or { return err }
	} else {
		watch_root = watch_dir[0].clone()
	}
	watcher := light_watcher(&project, &watch_root) or { return err }
	mut state := <-project.cell.get().state
	state.main_watcher = [watcher]
	project.cell.get().state <- state
	paths := h.project_services(&dir, &key, &settings, window)
	project.operation(EngineRequest{ op: .create_services, root: dir.clone(), window: window.clone(), paths: service_paths(&paths), settings: settings.clone(), hooks: [project.hooks()] }) or { return err }
	for op in [EngineOp.create_notebooks, .create_diagnostics] {
		project.operation(EngineRequest{ op: op, root: dir.clone(), window: window.clone(), hooks: [project.hooks()] }) or { return err }
	}
	services.bind_hooks(project.hooks()) or { project.warning(err.msg()) }
	h.insert_project(window, project.clone())
	for index in 0 .. carried.len {
		info := carried[index].clone()
		project.ignored(EngineRequest{ op: .restore_untitled, root: dir.clone(), window: window.clone(), document: info.clone() })
		project.put_document(info)
	}
	return project.clone()
}

fn documents(project &Project, light bool) ! {
	settings := project.settings()
	project.operation(EngineRequest{
		op:       .configure_file_types
		root:     if light {
			''
		} else {
			project.root()
		}
		window:   project.window()
		settings: settings.clone()
		flag:     light
	}) or { return err }
	project.operation(EngineRequest{
		op:       .configure_file_defaults
		root:     if light {
			''
		} else {
			project.root()
		}
		window:   project.window()
		settings: settings
		flag:     light
	}) or { return err }
}
