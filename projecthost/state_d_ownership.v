module projecthost

import os
import sync.arc
import time
import lspmanager
import rand

struct ProjectState {
mut:
	settings                 Settings
	documents                map[u64]DocumentInfo
	repos                    []Repo
	external_log_repos       []Repo
	detected_roots           []SourceFolder
	member_excludes          MemberExcludes
	content_watchers         []Watcher
	lsp_watchers             []Watcher
	main_watcher             []Watcher
	scratch_watcher          []Watcher
	metadata_watch           []u64
	db_watch                 []u64
	watch_limit_warned       bool
	indexing                 bool
	indexed_files            u64
	indexed_symbols          u64
	navigation_cache         NavigationRootsCache
	navigation_cache_enabled bool
	formatter_problem        []string
	agent_env_secrets        []AgentEnvSecrets
}

struct ProjectCell implements Drop {
mut:
	identity            string
	root                string
	window              string
	cache_dir           string
	config_dir          string
	data_dir            string
	light               bool
	services            Services
	lsp                 lspmanager.LspManager
	trusted             arc.Atomic[bool]
	files_events_active arc.Atomic[bool]
	closed              arc.Atomic[bool]
	state               chan ProjectState
}

pub struct Project implements IClone, Drop {
	cell arc.Arc[ProjectCell]
}

pub struct ProjectHooks implements IClone, Drop {
	weak         arc.Weak[ProjectCell]
	is_workspace bool
}

pub fn (p &Project) clone() Project { return Project{ cell: p.cell.clone() } }

pub fn (mut p Project) drop() { p.cell.drop() }

pub fn (p &Project) strong_count() u64 { return p.cell.strong_count() }

pub fn (p &Project) hooks() ProjectHooks { return ProjectHooks{ weak: p.cell.downgrade() } }

pub fn (h &ProjectHooks) clone() ProjectHooks {
	return ProjectHooks{ weak: h.weak.clone(), is_workspace: h.is_workspace }
}

pub fn (mut h ProjectHooks) drop() { h.weak.drop() }

// The upgrade is an owned strong handle. Native callback scopes release it
// explicitly: the pinned compiler does not always emit Drop after destructuring
// an owned optional result, even though the Arc increment is real.
pub fn (h &ProjectHooks) upgrade() ?Project {
	owner := h.weak.upgrade() or { return none }
	return Project{ cell: owner }
}

fn new_project(root string, window string, cache_dir string, config_dir string, data_dir string, light bool, trusted bool, settings Settings, services Services) Project {
	state := chan ProjectState{cap: 1}
	state <- ProjectState{ settings: settings, agent_env_secrets: [new_agent_env_secrets(services.clone(), window.clone())] }
	lsp := lspmanager.with_launcher(root.clone(), services.languages.clone(), services.lsp)
	lsp.set_execution_allowed(trusted)
	return Project{ cell: arc.new(ProjectCell{ identity: rand.uuid_v4(), root: root, window: window, cache_dir: cache_dir, config_dir: config_dir, data_dir: data_dir, light: light, services: services, lsp: lsp, trusted: arc.new_atomic(trusted), files_events_active: arc.new_atomic(!light), closed: arc.new_atomic(false), state: state }) }
}

fn (mut c ProjectCell) drop() {
	c.closed.store(true)
	c.files_events_active.store(false)
	state := <-c.state
	for watcher in state.main_watcher { c.services.stop_watch(watcher.id) }
	for watcher in state.content_watchers { c.services.stop_watch(watcher.id) }
	for watcher in state.lsp_watchers { c.services.stop_watch(watcher.id) }
	for watcher in state.scratch_watcher { c.services.stop_watch(watcher.id) }
	for id in state.metadata_watch { c.services.stop_watch(id) }
	for id in state.db_watch { c.services.stop_watch(id) }
	call_ignored(&c.services, EngineRequest{ op: .release_project, root: c.root.clone(), window: c.window.clone(), incarnation: c.identity.clone() })
	drop_owned(state)
	c.state.close()
	c.trusted.drop()
	c.files_events_active.drop()
	c.closed.drop()
	c.lsp.shutdown_all()
	c.lsp.drop()
	c.root = ''.to_owned()
	c.window = ''.to_owned()
	c.cache_dir = ''.to_owned()
	c.config_dir = ''.to_owned()
	c.data_dir = ''.to_owned()
	c.services = Services{}
	c.identity = ''.to_owned()
}

pub fn (p &Project) root() string { return p.cell.get().root.clone() }

pub fn (p &Project) identity() string { return p.cell.get().identity.clone() }

pub fn (p &Project) window() string { return p.cell.get().window.clone() }

pub fn (p &Project) is_light() bool { return p.cell.get().light }

pub fn (p &Project) is_trusted() bool { return p.cell.get().trusted.load() }

pub fn (p &Project) is_closed() bool { return p.cell.get().closed.load() }

pub fn (p &Project) begin_close() {
	p.cell.get().closed.store(true)
	p.cell.get().files_events_active.store(false)
}

pub fn (p &Project) set_trusted(trusted bool) { p.cell.get().trusted.store(trusted) }

pub fn (p &Project) require_trust() ! {
	if !p.is_trusted() {
		return unavailable('Project is in Restricted Mode. Trust the project to enable execution.')
	}
}

pub fn (p &Project) settings() Settings {
	state := <-p.cell.get().state
	settings := state.settings.clone()
	p.cell.get().state <- state
	return settings
}

pub fn (p &Project) replace_settings(settings Settings) {
	mut state := <-p.cell.get().state
	state.settings = settings
	state.navigation_cache = NavigationRootsCache{}
	p.cell.get().state <- state
}

pub fn (p &Project) put_document(document DocumentInfo) {
	mut state := <-p.cell.get().state
	state.documents[document.id] = document
	p.cell.get().state <- state
}

pub fn (p &Project) document_snapshot(id u64) ?DocumentInfo {
	state := <-p.cell.get().state
	if id !in state.documents {
		p.cell.get().state <- state
		return none
	}
	info := state.documents[id].clone()
	p.cell.get().state <- state
	return info
}

fn (p &Project) document_for(path &string) ?DocumentInfo {
	state := <-p.cell.get().state
	mut found := []DocumentInfo{}
	for id in state.documents.keys() {
		if state.documents[id].path == *path {
			found << state.documents[id].clone()
			break
		}
	}
	p.cell.get().state <- state
	if found.len > 0 { return found[0].clone() }
	return none
}

pub fn (p &Project) untitled_buffers() []DocumentInfo {
	state := <-p.cell.get().state
	mut out := []DocumentInfo{}
	for id in state.documents.keys() {
		if state.documents[id].untitled { out << state.documents[id].clone() }
	}
	p.cell.get().state <- state
	return out.clone()
}

pub fn (p &Project) set_index_status(indexing bool, files u64, symbols u64) {
	mut state := <-p.cell.get().state
	state.indexing = indexing
	state.indexed_files = files
	state.indexed_symbols = symbols
	p.cell.get().state <- state
}

fn (p &Project) operation(request EngineRequest) !EngineReply {
	mut forwarded := request.clone()
	forwarded.incarnation = p.identity()
	return p.cell.get().services.engine(&forwarded) or { return err }
}

fn (p &Project) ignored(request EngineRequest) { p.operation(request) or { p.warning(err.msg()) } }

fn (p &Project) warning(message string) {
	emit_warning(&p.cell.get().services, &p.cell.get().window, &p.cell.get().root, message)
}

fn (p &Project) emit(kind EventKind, root string) {
	p.cell.get().services.emit(&Event{ kind: kind, window: p.window(), root: root })
}

pub fn (p &Project) build_cache_dir() string {
	return os.join_path(p.cell.get().cache_dir.clone(), 'build')
}

pub fn (p &Project) roots() ProjectRoots {
	state := <-p.cell.get().state
	settings := state.settings.clone()
	detected := state.detected_roots.clone()
	p.cell.get().state <- state
	cache := p.build_cache_dir()
	with_gradle := with_gradle_roots(&p.cell.get().root, &cache, &settings.gradle, &detected, &p.cell.get().services)
	return linked_roots(&p.cell.get().root, &settings, &with_gradle)
}

pub fn (p &Project) content_roots() []string {
	settings := p.settings()
	cache := p.build_cache_dir()
	return content_roots(&settings, &p.cell.get().root, &cache, p.is_trusted(), &p.cell.get().services)
}

pub fn (p &Project) attached_roots() []string {
	state := <-p.cell.get().state
	mut keys := state.member_excludes.keys()
	p.cell.get().state <- state
	keys.sort()
	mut out := []string{}
	for root in keys { if !within(&root, &p.cell.get().root) { out << root.clone() } }
	return out.clone()
}

pub fn (p &Project) root_of(path &string) string {
	state := <-p.cell.get().state
	keys := state.member_excludes.keys()
	p.cell.get().state <- state
	mut root := p.root()
	mut depth := -1
	for member in keys {
		if !within(&member, &p.cell.get().root) && within(path, &member) {
			count := member.replace('\\', '/').split('/').len
			if count > depth {
				root = member.clone()
				depth = count
			}
		}
	}
	return root
}

pub fn (p &Project) exclude_globs() []string {
	state := <-p.cell.get().state
	settings := state.settings.clone()
	detected := state.detected_roots.clone()
	members := state.member_excludes.clone()
	p.cell.get().state <- state
	return exclude_globs(&p.cell.get().root, &settings, &detected, &members)
}

pub fn (p &Project) exclude_globs_in(dir &string) []string {
	state := <-p.cell.get().state
	settings := state.settings.clone()
	members := state.member_excludes.clone()
	p.cell.get().state <- state
	return root_globs(&settings, &members, dir) or { p.exclude_globs() }
}

fn (p &Project) search_masks(folders &[]string) []string {
	mut out := []string{}
	for folder in folders { out << folder.trim_left('/') + '/**' }
	settings := p.settings()
	mut names := settings.ignored_names.clone()
	names << settings.exclude_file_patterns.clone()
	for raw in names {
		name := raw.trim_space()
		if name != '' && !name.contains('/') && !name.contains(',') {
			out << name.clone()
			out << '**/${name}/**'
		}
	}
	return out.clone()
}

pub fn (p &Project) search_excludes() []string {
	mut folders := p.roots().excluded_globs()
	state := <-p.cell.get().state
	members := state.member_excludes.clone()
	p.cell.get().state <- state
	folders << nested_member_globs(&p.cell.get().root, &members)
	return p.search_masks(&folders)
}

pub fn (p &Project) search_excludes_in(dir &string) []string {
	state := <-p.cell.get().state
	has := *dir in state.member_excludes
	own := state.member_excludes[*dir].clone()
	p.cell.get().state <- state
	if has { return p.search_masks(&own) }
	return p.search_excludes()
}

pub fn navigation_roots(project &Project, from &string) []string {
	key := '${project.cell.get().root.len}:${project.cell.get().root}${from.len}:${*from}'
	now := time.sys_mono_now()
	mut state := <-project.cell.get().state
	if state.navigation_cache_enabled && key in state.navigation_cache && now - state.navigation_cache[key].at < i64(navigation_ttl) {
		roots := state.navigation_cache[key].roots.clone()
		project.cell.get().state <- state
		return roots
	}
	project.cell.get().state <- state
	roots := navigation_roots_uncached(project, from)
	mut next := <-project.cell.get().state
	if next.navigation_cache_enabled && next.navigation_cache.len >= navigation_capacity {
		for cached_key in next.navigation_cache.keys() {
			if now - next.navigation_cache[cached_key].at >= i64(navigation_ttl) {
				next.navigation_cache.delete(cached_key)
			}
		}
	}
	if next.navigation_cache_enabled {
		next.navigation_cache[key] = NavigationEntry{ at: time.sys_mono_now(), roots: roots.clone() }
	}
	project.cell.get().state <- next
	return roots
}

fn navigation_roots_uncached(project &Project, from &string) []string {
	settings := project.settings()
	workspace := project.cell.get().services.workspace(&project.cell.get().root) or { Workspace{} }
	mut own := project.root()
	mut depth := -1
	if workspace.present {
		for member in workspace.projects {
			if within(from, &member) {
				count := member.replace('\\', '/').split('/').len
				if count > depth {
					own = member.clone()
					depth = count
				}
			}
		}
	}
	mut roots := [own.clone()]
	key := ipc_path(&own)
	if dependencies := member_dependencies_for(&settings.member_dependencies, &key) {
		for item in dependencies {
			dep := item.trim_space()
			if os.is_abs_path(dep.clone()) && os.is_dir(dep.clone()) && dep !in roots {
				roots << dep.clone()
			}
		}
	}
	if !workspace.present {
		for root in project.content_roots() { if root !in roots { roots << root.clone() } }
	}
	return roots.clone()
}

pub fn (p &Project) reference_candidates(query &CandidateQuery, cancelled &lspmanager.CancellationToken) CandidateFiles {
	if cancelled.is_cancelled() || p.is_closed() { return CandidateFiles{} }
	mut possible := p.content_roots()
	possible << p.root()
	mut selected := []string{}
	mut depth := -1
	for root in possible {
		if within(&query.root, &root) {
			count := root.replace('\\', '/').split('/').len
			if count > depth {
				selected = [root.clone()]
				depth = count
			}
		}
	}
	if selected.len == 0 { return CandidateFiles{} }
	root := selected[0].clone()
	mut excludes := p.search_excludes_in(&root)
	for skip in query.skip {
		if rel := relative_to(&skip, &root) {
			mut special := false
			for c in '*?[]{}!,' {
				if rel.contains(c.ascii_str()) {
					special = true
					break
				}
			}
			if rel != '' && !special { excludes << rel + '/**' }
		}
	}
	answer := p.cell.get().services.search_candidates(p, &root, query, &excludes, cancelled) or {
		p.warning(err.msg())
		return CandidateFiles{}
	}
	if cancelled.is_cancelled() { return CandidateFiles{} }
	return answer
}

pub fn (p &Project) apply_file_types(settings &Settings) {
	before := p.settings()
	if before.file_types == settings.file_types { return }
	p.ignored(EngineRequest{ op: .configure_file_types, root: p.root(), window: p.window(), settings: settings.clone() })
	p.ignored(EngineRequest{ op: .framework_redetect, root: p.root(), window: p.window() })
	p.ignored(EngineRequest{ op: .language_changed, root: p.root(), window: p.window(), settings: before })
}
