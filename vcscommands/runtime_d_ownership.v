module vcscommands

import sync.arc
import os
import time

pub const read_only_threshold = u64(50 * 1024 * 1024)
pub const max_image_size = u64(64 * 1024 * 1024)
pub const max_patch = 1 << 20
pub const private_entries = ['/shelf/', '/changelists.json']

pub struct IdeError implements IError, IClone {
pub:
	kind    ErrorKind
	message string
	data    ?ErrorData
}

pub fn (e IdeError) msg() string { return e.message.clone() }

pub fn (e IdeError) code() int { return int(e.kind) }

fn failure(kind ErrorKind, message string) IError {
	return IdeError{ kind: kind, message: message }
}

fn error_record(e IError) IdeError {
	if e is IdeError {
		return IdeError{
			kind:    e.kind
			message: e.message.clone()
			data:    if data := e.data { ?ErrorData(data.clone()) } else { ?ErrorData(none) }
		}
	}
	return IdeError{ kind: .internal, message: e.msg() }
}

// A fallible optional answer is Result<Maybe<T>>; the owned zero/one-element
// container preserves absence separately from an empty string/array/map.
pub struct Maybe[T] implements IClone {
pub:
	values []T
}

pub fn some[T](value T) Maybe[T] { return Maybe[T]{ values: [value] } }

pub fn (m &Maybe[T]) is_some() bool { return m.values.len > 0 }

pub struct CancellationToken implements IClone, Drop {
	flag arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ flag: arc.new_atomic(false) }
}

pub fn (t &CancellationToken) clone() CancellationToken {
	return CancellationToken{ flag: t.flag.clone() }
}

pub fn (t &CancellationToken) cancel() { t.flag.store(true) }

pub fn (t &CancellationToken) is_cancelled() bool { return t.flag.load() }

pub fn (mut t CancellationToken) drop() { t.flag.drop() }

pub interface Output {
	send(text string) !
}

pub struct DiscardOutput {}

pub fn (_ DiscardOutput) send(_ string) ! {}

pub interface MessageSink {
	send(message CommitMessages) !
}

pub interface EditorSink {
	send(prompt RebaseEditorPrompt) !
}

// The dependency owner is explicit. Requests borrow it; there are no owning
// callback captures whose lifetime depends on compiler closure cleanup.
pub interface ServiceContext {
	call(request &RepoRequest, cancel &CancellationToken, output &Output) !RepoReply
}

struct ServiceCell {
	context ServiceContext
}

pub struct Services implements IClone, Drop {
mut:
	cells []arc.Arc[ServiceCell]
}

pub fn new_services(context ServiceContext) Services {
	return Services{ cells: [arc.new(ServiceCell{ context: context })] }
}

pub fn (s &Services) clone() Services {
	if s.cells.len == 0 { return Services{} }
	return Services{ cells: [s.cells[0].clone()] }
}

pub fn (mut s Services) drop() {
	for i in 0 .. s.cells.len { s.cells[i].drop() }
	s.cells = []arc.Arc[ServiceCell]{}
}

fn missing_dependency(request &RepoRequest) !RepoReply {
	return failure(.unavailable, 'native VCS dependency ${request.op} is unavailable')
}

fn (s &Services) call(request &RepoRequest, cancel &CancellationToken, output &Output) !RepoReply {
	if s.cells.len == 0 { return missing_dependency(request) or { return err } }
	return s.cells[0].get().context.call(request, cancel, output) or { return err }
}

pub struct MetadataDirs implements IClone {
pub:
	git_dir    string
	common_dir string
}

pub struct Repo implements IClone {
pub:
	root   string
	handle u64
	is_git bool = true
}

pub struct ProjectConfig implements IClone {
pub:
	root            string
	window          string
	repositories    []Repo
	primary         ?string
	trusted         bool
	git_enabled     bool = true
	git_executable  ?string
	fetch_tags_mode FetchTagsMode
	annotate        GitAnnotateSettings
	indexing        bool
}

pub struct Project implements IClone, Drop {
pub mut:
	config ProjectConfig
mut:
	services Services
}

pub fn (p &Project) clone() Project {
	return Project{ config: p.config.clone(), services: p.services.clone() }
}

pub fn (mut p Project) drop() {
	p.services.drop()
	p.config = ProjectConfig{}
}

fn (p &Project) root() string { return p.config.root.clone() }

fn (p &Project) raw(request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	mut q := request.clone()
	q.project_root = p.config.root.clone()
	q.window = p.config.window.clone()
	return p.services.call(&q, token, output) or { return err }
}

fn (p &Project) primitive(request RepoRequest) !RepoReply {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	return p.raw(request, &token, &output) or { return err }
}

fn (p &Project) at(root ?string) !Repo {
	if value := root {
		for repo in p.config.repositories {
			if path_components(&repo.root) == path_components(&value) { return repo.clone() }
		}
		if os.exists(value) {
			canonical := os.real_path(value.clone())
			for repo in p.config.repositories {
				if os.exists(repo.root) && os.real_path(repo.root.clone()) == canonical {
					return repo.clone()
				}
			}
		}
	} else {
		if primary := p.config.primary {
			for repo in p.config.repositories {
				if path_components(&repo.root) == path_components(&primary) { return repo.clone() }
			}
		}
		if p.config.repositories.len > 0 { return p.config.repositories[0].clone() }
	}
	return failure(.unavailable, 'Git repository is not in the project')
}

fn path_components(path &string) []string {
	mut value := path.clone()
	$if windows {
		value = value.replace('\\', '/')
	}
	mut parts := []string{}
	if value.starts_with('/') { parts << '/' }
	for part in value.split('/') { if part.len > 0 && part != '.' { parts << part.clone() } }
	return parts
}

fn path_contains(root &string, path &string) bool {
	roots := path_components(root)
	parts := path_components(path)
	if roots.len > parts.len { return false }
	for i in 0 .. roots.len { if roots[i] != parts[i] { return false } }
	return true
}

fn repository_index(repos &[]Repo, path &string, canonical bool) int {
	for strict in [true, false] {
		mut best := -1
		mut length := -1
		for i, repo in repos {
			root := if canonical && os.exists(repo.root) {
				os.real_path(repo.root.clone())
			} else {
				repo.root.clone()
			}
			if path_contains(&root, path) && !(strict && path_components(&root) == path_components(path)) && root.len >= length {
				best = i
				length = root.len
			}
		}
		if best >= 0 { return best }
	}
	return -1
}

fn (p &Project) for_path(path &string) !Repo {
	index := repository_index(&p.config.repositories, path, false)
	if index >= 0 { return p.config.repositories[index].clone() }
	if os.exists(*path) {
		canonical := os.real_path(*path)
		other := repository_index(&p.config.repositories, &canonical, true)
		if other >= 0 { return p.config.repositories[other].clone() }
	}
	return failure(.unavailable, 'no Git repository for ${path}')
}

fn (p &Project) invoke(repo &Repo, recorded ?string, request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	mut q := request.clone()
	q.root = repo.root.clone()
	q.handle = repo.handle
	q.use_git = repo.is_git
	q.recorded = recorded
	if recorded != none || request.recording {
		p.raw(RepoRequest{ op: .begin_recorded, root: repo.root.clone(), recorded: recorded }, token, output) or { return err }
		defer { p.primitive(RepoRequest{ op: .end_recorded, root: repo.root.clone(), recorded: recorded }) or {} }
		return p.raw(q, token, output) or { return err }
	}
	return p.raw(q, token, output) or { return err }
}

fn (p &Project) call_at(at ?string, recorded ?string, request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	repo := p.at(at) or { return err }
	return p.invoke(&repo, recorded, request, token, output) or { return err }
}

fn (p &Project) call_of(path &string, request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	repo := p.for_path(path) or { return err }
	return p.invoke(&repo, none, request, token, output) or { return err }
}

fn (p &Project) refresh() { p.primitive(RepoRequest{ op: .refresh_repositories }) or {} }

fn (p &Project) changed() { p.primitive(RepoRequest{ op: .emit_vcs_changed }) or {} }

fn (p &Project) begin_disk() ! {
	p.primitive(RepoRequest{ op: .begin_disk_sync }) or { return err }
}

fn (p &Project) end_disk() { p.primitive(RepoRequest{ op: .end_disk_sync }) or {} }

struct EarlyCancellation {
	id u64
	at i64
}

struct HostState {
mut:
	projects        map[string]ProjectConfig
	owners          map[string]string
	external        map[string][]Repo
	requests        map[u64]CancellationToken
	early           []EarlyCancellation
	request_windows map[u64]string
	request_scopes  map[u64]RequestScope
}

struct HostCell implements Drop {
mut:
	services         Services
	state            chan HostState
	local_data_dir   string
	git_enabled      bool
	clone_submodules bool
	empty_action     EmptyCherryPickAction
}

pub struct Host implements IClone, Drop {
	cell arc.Arc[HostCell]
}

pub struct HostConfig {
pub:
	services         Services
	local_data_dir   string
	git_enabled      bool = true
	clone_submodules bool
	empty_action     EmptyCherryPickAction
}

pub fn new(config HostConfig) Host {
	gate := chan HostState{cap: 1}
	gate <- HostState{}
	return Host{ cell: arc.new(HostCell{ services: config.services.clone(), state: gate, local_data_dir: config.local_data_dir.clone(), git_enabled: config.git_enabled, clone_submodules: config.clone_submodules, empty_action: config.empty_action }) }
}

pub fn (h &Host) clone() Host { return Host{ cell: h.cell.clone() } }

pub fn (mut h Host) drop() { h.cell.drop() }

fn (mut c HostCell) drop() {
	mut state := <-c.state
	for _, mut token in state.requests {
		token.cancel()
		token.drop()
	}
	state.requests = map[u64]CancellationToken{}
	c.state.close()
	c.services.drop()
	c.local_data_dir = ''.to_owned()
}

pub fn (h &Host) add_project(config ProjectConfig) {
	mut state := <-h.cell.get().state
	state.projects[config.window.clone()] = config
	h.cell.get().state <- state
}

pub fn (h &Host) set_owner(window string, owner string) {
	mut state := <-h.cell.get().state
	state.owners[window] = owner
	h.cell.get().state <- state
}

pub fn (h &Host) project(window &string) !Project {
	state := <-h.cell.get().state
	owner := if *window in state.owners { state.owners[*window].clone() } else { window.clone() }
	mut found := []ProjectConfig{}
	if owner in state.projects { found << state.projects[owner].clone() }
	h.cell.get().state <- state
	if found.len == 0 { return failure(.unavailable, 'window has no open project') }
	return Project{ config: found[0].clone(), services: h.cell.get().services.clone() }
}

pub fn (h &Host) require_trust(window &string) ! {
	mut p := h.project(window) or { return err }
	defer { p.drop() }
	if !p.config.trusted {
		return failure(.unavailable, 'Project is in Restricted Mode. Trust the project to enable execution.')
	}
}

fn (h &Host) ensure_git_enabled(window &string) ! {
	mut enabled := h.cell.get().git_enabled
	if mut p := h.project(window) {
		enabled = p.config.git_enabled
		p.drop()
	}
	if !enabled {
		return failure(.unavailable, 'Git integration is disabled in Settings › Version Control › Git')
	}
}

fn prune_early(mut state HostState, now i64) {
	for state.early.len > 0 && (now - state.early[0].at > 120 * time.second || state.early.len > 1024) {
		state.early.delete(0)
	}
}

pub fn (h &Host) begin_request(id u64) CancellationToken {
	token := new_cancellation_token()
	mut state := <-h.cell.get().state
	prune_early(mut state, i64(time.sys_mono_now()))
	for i, early in state.early {
		if early.id == id {
			state.early.delete(i)
			token.cancel()
			h.cell.get().state <- state
			return token
		}
	}
	if id in state.requests {
		state.requests[id].cancel()
		state.requests[id].drop()
	}
	state.requests[id] = token.clone()
	h.cell.get().state <- state
	return token
}

pub fn (h &Host) end_request(id u64) {
	mut state := <-h.cell.get().state
	if id in state.requests {
		state.requests[id].drop()
		state.requests.delete(id)
	}
	state.request_windows.delete(id)
	state.request_scopes.delete(id)
	h.cell.get().state <- state
}

pub fn (h &Host) cancel_request(id u64) {
	mut state := <-h.cell.get().state
	if id in state.requests {
		state.requests[id].cancel()
		state.requests[id].drop()
		state.requests.delete(id)
	} else {
		now := i64(time.sys_mono_now())
		state.early << EarlyCancellation{ id: id, at: now }
		prune_early(mut state, now)
	}
	h.cell.get().state <- state
}

pub fn (h &Host) active_requests() int {
	state := <-h.cell.get().state
	n := state.requests.len
	h.cell.get().state <- state
	return n
}

fn (h &Host) external_repos(window &string) []Repo {
	state := <-h.cell.get().state
	owner := if *window in state.owners { state.owners[*window].clone() } else { window.clone() }
	repos := if owner in state.external { state.external[owner].clone() } else { []Repo{} }
	h.cell.get().state <- state
	return repos
}

pub fn (h &Host) add_external_repo(window &string, repo Repo) {
	mut state := <-h.cell.get().state
	owner := if *window in state.owners { state.owners[*window].clone() } else { window.clone() }
	mut roots := if owner in state.external { state.external[owner].clone() } else { []Repo{} }
	if roots.all(it.root != repo.root) { roots << repo }
	state.external[owner] = roots
	h.cell.get().state <- state
}

fn (h &Host) raw(request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	return h.cell.get().services.call(&request, token, output) or { return err }
}

fn (h &Host) primitive(request RepoRequest) !RepoReply {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	return h.raw(request, &token, &output) or { return err }
}

pub struct PatchEntry implements IClone {
pub:
	index int
	path  string
}

pub struct PatchGroup implements IClone {
pub:
	root    string
	prefix  string
	patch   string
	entries []PatchEntry
}

pub struct PatchPlan implements IClone {
pub:
	base   string
	groups []PatchGroup
}

pub struct MappedPatch implements IClone {
pub mut:
	files      []PatchFile
	placements []PatchPlacement
	groups     []PatchGroup
}

pub struct ShelfSelection implements IClone {
pub:
	repo   ?string
	prefix string
	patch  string
}

pub struct ShelfCapture implements IClone {
pub:
	repository string
	prefix     string
	patch      string
	files      []ChangedFile
}

fn external_log_of(host &Host, window &string, path &string) ?Repo {
	mut found := []Repo{}
	for repo in host.external_repos(window) {
		if path_contains(&repo.root, path) && (found.len == 0 || path_components(&repo.root).len >= path_components(&found[0].root).len) {
			found = [repo.clone()]
		}
	}
	if found.len > 0 { return found[0].clone() }
	return none
}

struct LogAccess implements Drop {
mut:
	project  []Project
	external []Repo
	cache    string
	services Services
}

fn new_log_access(host &Host, window &string, at ?string) LogAccess {
	mut projects := []Project{}
	if p := host.project(window) { projects << p }
	mut external := []Repo{}
	roots := if value := at { [value] } else { []string{} }
	for repo in host.external_repos(window) {
		if roots.len > 0 {
			root := &roots[0]
			if path_components(&repo.root) == path_components(root) && (projects.len == 0 || projects[0].at(repo.root.clone()) == none) {
				external << repo.clone()
				break
			}
		}
	}
	return LogAccess{ project: projects, external: external, cache: os.join_path(host.cell.get().local_data_dir, 'cache', 'git-log'), services: host.cell.get().services.clone() }
}

fn (mut a LogAccess) drop() {
	for i in 0 .. a.project.len { a.project[i].drop() }
	a.project = []Project{}
	a.external = []Repo{}
	a.cache = ''.to_owned()
	a.services.drop()
}

fn (a &LogAccess) with_log_repo_at(at ?string, request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	if a.external.len > 0 {
		repo := a.external[0].clone()
		a.services.call(&RepoRequest{ op: .enable_log_index, root: repo.root.clone(), path: a.cache.clone() }, token, output) or { return err }
		mut q := request.clone()
		q.root = repo.root.clone()
		q.handle = repo.handle
		return a.services.call(&q, token, output) or { return err }
	}
	if a.project.len == 0 { return failure(.unavailable, 'external Git log is not open') }
	return a.project[0].call_at(at, none, request, token, output) or { return err }
}

fn (a &LogAccess) with_log_backend_at(at ?string, request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	return a.with_log_repo_at(at, request, token, output) or { return err }
}

fn pause_cancelled(token &CancellationToken, ms i64) bool {
	end := time.now().unix_milli() + ms
	for time.now().unix_milli() < end {
		if token.is_cancelled() { return true }
		time.sleep(5 * time.millisecond)
	}
	return token.is_cancelled()
}

pub enum RequestScope {
	plain
	project_read
	project_execution
}

fn (h &Host) begin_scoped_request(window &string, id u64, scope RequestScope) CancellationToken {
	token := h.begin_request(id)
	mut state := <-h.cell.get().state
	owner := if *window in state.owners { state.owners[*window].clone() } else { window.clone() }
	state.request_windows[id] = owner.clone()
	state.request_scopes[id] = scope
	if scope == .project_execution && owner in state.projects && !state.projects[owner].trusted {
		token.cancel()
	}
	h.cell.get().state <- state
	return token
}

pub fn (h &Host) begin_project_request(window &string, id u64) CancellationToken {
	return h.begin_scoped_request(window, id, .project_execution)
}

pub fn (h &Host) begin_project_read_request(window &string, id u64) CancellationToken {
	return h.begin_scoped_request(window, id, .project_read)
}

pub fn (h &Host) close_project(window &string) {
	mut state := <-h.cell.get().state
	state.projects.delete(*window)
	for id, owner in state.request_windows {
		if owner == *window && id in state.requests { state.requests[id].cancel() }
	}
	h.cell.get().state <- state
}
