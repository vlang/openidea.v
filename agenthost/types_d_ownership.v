module agenthost

import agentmanager
import coresettings
import sync.arc
import workspacesettings
import x.json2
import time

pub type McpScope = agentmanager.McpScope
pub type McpServerMap = map[string]coresettings.AgentMcpServer

pub struct CancellationToken implements IClone {
	inner agentmanager.CancellationToken
}

pub fn (t &CancellationToken) clone() CancellationToken {
	return CancellationToken{ inner: t.inner.clone() }
}

pub fn (t &CancellationToken) cancel() { t.inner.cancel() }

pub fn (t &CancellationToken) is_cancelled() bool { return t.inner.is_cancelled() }

pub enum ErrorKind {
	invalid_input
	not_found
	already_exists
	unavailable
	io
}

pub struct HostError implements IError {
pub:
	kind    ErrorKind
	message string
}

pub fn (e &HostError) msg() string { return e.message.clone() }

pub fn (e &HostError) code() int { return 100 + int(e.kind) }

fn failure(kind ErrorKind, message string) IError {
	return HostError{ kind: kind, message: message }
}

pub enum Kept {
	store
	local_file
}

pub enum HostEventKind {
	settings_changed
	task
	kept_locally
}

pub struct HostEvent implements IClone {
pub:
	kind        HostEventKind
	key         string
	task        u64
	title       string
	message     ?string
	fraction    ?f32
	done        bool
	cancellable bool
}

pub struct RegistryPaths implements IClone {
pub:
	agents_dir string
	tools_dir  string
	cache_file string
}

pub enum RegistryDistribution {
	binary
	npx
	uvx
}

pub struct RegistryAgent implements IClone {
pub mut:
	id           string
	name         string
	version      string
	description  string
	repository   ?string
	website      ?string
	authors      []string
	license      ?string
	distribution ?RegistryDistribution
	no_checksum  bool
	installed    ?string
	update       bool
	installing   bool
}

pub struct AgentRegistry implements IClone {
pub mut:
	agents  []RegistryAgent
	warning ?string
}

pub enum InstallEventKind {
	line
	progress
}

pub struct InstallEvent implements IClone {
pub:
	kind     InstallEventKind
	text     string
	fraction ?f64
	message  string
}

pub type InstallChannel = fn (InstallEvent) !
pub type AgentChannel = fn (agentmanager.AgentEvent) !
pub type LoginChannel = fn (agentmanager.AgentLoginEvent) !

pub struct TerminalOptions implements IClone {
pub:
	cwd               string
	shell             string
	args              []string
	env               map[string]string
	cols              u16
	rows              u16
	shell_integration bool
}

pub struct TerminalInfo implements IClone {
pub:
	id    u64
	title string
	pid   ?u32
}

pub struct HermesProfile implements IClone {
pub:
	name  string
	label string
}

pub struct AgentCliOffer implements IClone {
pub:
	current string
	latest  string
	prefix  string
}

pub enum AgentCliStatus {
	available
	permission
	current
	channel
	updated
	unmanaged
	error
}

pub struct AgentCliUpdateResult implements IClone {
pub:
	status  AgentCliStatus
	offer   AgentCliOffer
	current string
	code    string
}

pub struct RemoteSkillCandidate implements IClone {
pub:
	folder_name string
	subpath     string
	file_count  u32
	total_bytes u64
}

pub struct RemoteSkillBrowseResult implements IClone {
pub:
	owner     string
	repo      string
	git_ref   string
	tree_sha  string
	truncated bool
	skills    []RemoteSkillCandidate
}

pub struct RemoteSkillFile implements IClone {
pub:
	path       string
	size       u64
	executable bool
	symlink    bool
}

pub enum SkillScanWarningKind {
	hidden_unicode
	out_of_root_symlink
	executable_script
	allowed_tools_shell
}

pub struct SkillScanWarning implements IClone {
pub:
	kind    SkillScanWarningKind
	file    string
	message string
}

pub struct RemoteSkillPreview implements IClone {
pub:
	owner                       string
	repo                        string
	git_ref                     string
	tree_sha                    string
	subpath                     string
	skill_name                  string
	description                 string
	skill_markdown              string
	files                       []RemoteSkillFile
	scan_warnings               []SkillScanWarning
	already_installed_user      bool
	already_installed_workspace bool
}

pub struct InstallRemoteSkillRequest implements IClone {
pub:
	owner            string
	repo             string
	git_ref          string
	tree_sha         string
	subpath          string
	scope            McpScope
	confirm_warnings bool
	overwrite        bool
}

pub enum RemoteSkillOp {
	browse
	preview
	install
}

pub struct RemoteSkillRequest implements IClone {
pub:
	op          RemoteSkillOp
	search_path string
	source      string
	owner       string
	repo        string
	git_ref     string
	subpath     string
	home        ?string
	workspace   ?string
	input       InstallRemoteSkillRequest
}

pub struct RemoteSkillReply implements IClone {
pub:
	browse  RemoteSkillBrowseResult
	preview RemoteSkillPreview
}

pub enum McpEditKind {
	save
	save_json
	set_enabled
	remove
	import_workspace
	import_selected
}

pub struct McpEdit implements IClone {
pub:
	kind          McpEditKind
	input         agentmanager.McpServerInput
	scope         McpScope
	raw_json      string
	fallback_name ?string
	agents        []string
	id            string
	enabled       bool
	selections    []agentmanager.McpImportSelection
	overwrite     bool
	home          ?string
}

pub struct HttpRequest implements IClone {
pub:
	read_body bool = true
	url       string
	headers   map[string]string
	body      string
}

pub struct HttpResponse implements IClone {
pub:
	status     int
	headers    map[string]string
	text       string
	read_error ?string
}

// post returns after response headers when read_body is false. Transport errors
// must use ide_http::client::describe(without_url); post_rpc adds the URL once.
pub interface HttpClient {
	post(request &HttpRequest) !HttpResponse
}

// The selected source imports these implementations from sibling modules. The
// host retains the entire concrete context through Arc; calls only borrow it.
pub interface Imports {
	registry_list(paths &RegistryPaths, cancel &CancellationToken) !AgentRegistry
	registry_install(paths &RegistryPaths, id &string, public_npm_fallback bool, cancel &CancellationToken, report &InstallReporter) !
	registry_remove(paths &RegistryPaths, id &string) !
	mark_updates(paths &RegistryPaths, providers []agentmanager.AgentProvider) []agentmanager.AgentProvider
	hermes_root(home ?string) ?string
	hermes_labeled_profiles(root &string) []HermesProfile
	refresh_models(manager &agentmanager.AgentManager, provider &string, force bool, model ?string) !agentmanager.AgentModelCatalog
	preview_copilot_models(manager &agentmanager.AgentManager, account &string, model ?string) !agentmanager.AgentModelCatalog
	cli_update(manager &agentmanager.AgentManager, provider &string, offer &[]AgentCliOffer, cancel &CancellationToken) !AgentCliUpdateResult
	gh_login_launch() !agentmanager.LoginLaunch
	apply_output_rate(window &string)
	terminal_spawn(options &TerminalOptions, group &string, window &string, reporter LoginReporter) !TerminalInfo
	host_var(cwd &string, key &string) string
	workspace(root &string) ![]string
	plugin_skill_dirs(root ?string, trusted bool) []string
	secret_get(key &string) ?string
	secret_set(key &string, value &string) !Kept
	secret_delete(key &string)
	secret_keys(prefix &string) []string
	approved(root &string, name &string, server &coresettings.AgentMcpServer) bool
	approve(root &string, name &string, server &coresettings.AgentMcpServer) !
	mcp_edit(edit &McpEdit, root ?string, mut user McpServerMap, mut workspace McpServerMap) ![]string
	mcp_discover(home ?string, root ?string) []agentmanager.McpExternalSource
	mcp_stdio(server &coresettings.AgentMcpServer, cwd &string) agentmanager.McpProbeResult
	http_client(headers &map[string]string, timeout_ms u64) !HttpClient
	remote_skill(request &RemoteSkillRequest, cancel &CancellationToken) !RemoteSkillReply
	emit(window &string, event &HostEvent)
	warning(message &string)
}

struct ImportCell {
	value Imports
}

pub struct Services implements IClone, Drop {
mut:
	cell arc.Arc[ImportCell]
}

pub fn new_services(value Imports) Services {
	return Services{ cell: arc.new(ImportCell{ value: value }) }
}

pub fn (s &Services) clone() Services { return Services{ cell: s.cell.clone() } }

pub fn (mut s Services) drop() { s.cell.drop() }

pub struct HostConfig implements IClone {
pub:
	config_dir                 string
	local_data_dir             string
	system_home                ?string
	home_dir                   ?string
	temporary_dir              string
	search_path                string
	package_version            string = '0.1.55'
	is_remote                  bool
	configured_registries_only bool
	ports                      agentmanager.ExternalPorts
}

pub struct ProjectConfig implements IClone {
pub:
	window  string
	root    string
	light   bool
	trusted bool = true
}

pub struct Project implements IClone, Drop {
	cell arc.Arc[ProjectCell]
}

struct ProjectCell implements Drop {
mut:
	config   ProjectConfig
	trust    chan bool
	manager  arc.Arc[agentmanager.AgentManager]
	settings workspacesettings.SettingsStore
}

pub fn new_project(config ProjectConfig, manager agentmanager.AgentManager, settings workspacesettings.SettingsStore) Project {
	trust := chan bool{cap: 1}
	trust <- config.trusted
	return Project{ cell: arc.new(ProjectCell{ config: config, trust: trust, manager: arc.new(manager), settings: settings }) }
}

pub fn (p &Project) clone() Project { return Project{ cell: p.cell.clone() } }

pub fn (mut p Project) drop() { p.cell.drop() }

fn (mut p ProjectCell) drop() {
	_ := <-p.trust
	p.trust.close()
	p.manager.drop()
	p.settings.drop()
	p.config = ProjectConfig{}
}

pub fn (p &Project) root() string { return p.cell.get().config.root.clone() }

pub fn (p &Project) window() string { return p.cell.get().config.window.clone() }

pub fn (p &Project) trusted() bool {
	value := <-p.cell.get().trust
	p.cell.get().trust <- value
	return value
}

pub fn (p &Project) set_trusted(value bool) {
	_ := <-p.cell.get().trust
	p.cell.get().trust <- value
}

pub fn (p &Project) settings() workspacesettings.SettingsStore {
	return p.cell.get().settings.clone()
}

struct EarlyCancellation {
	id u64
	at i64
}

struct HostState {
mut:
	projects        map[string]Project
	early           []EarlyCancellation
	owners          map[string]string
	request_windows map[u64]string
	requests        map[u64]CancellationToken
	task_requests   map[u64]CancellationToken
}

struct HostCell implements Drop {
mut:
	config   HostConfig
	services Services
	settings workspacesettings.SettingsStore
	state    chan HostState
}

pub struct Host implements IClone, Drop {
	cell arc.Arc[HostCell]
}

pub fn new_host(config HostConfig, settings workspacesettings.SettingsStore, services Services) Host {
	state := chan HostState{cap: 1}
	state <- HostState{}
	return Host{ cell: arc.new(HostCell{ config: config, services: services, settings: settings, state: state }) }
}

pub fn (h &Host) clone() Host { return Host{ cell: h.cell.clone() } }

pub fn (mut h Host) drop() { h.cell.drop() }

fn (mut h HostCell) drop() {
 state:=<-h.state
 for _,token in state.requests{token.cancel();drop_owned(token)}
 for _,token in state.task_requests{token.cancel();drop_owned(token)}
 drop_owned(state)
 h.state.close();h.services.drop();h.settings.drop();h.config=HostConfig{}
}

pub fn (h &Host) add_project(p Project) {
	key := p.window()
	mut s := <-h.cell.get().state
	s.projects[key] = p
	h.cell.get().state <- s
}

pub fn (h &Host) project(window &string) !Project {
	s := <-h.cell.get().state
	owner := if *window in s.owners { s.owners[*window].clone() } else { window.clone() }
	if owner !in s.projects {
		h.cell.get().state <- s
		return failure(.unavailable, 'window has no open project')
	}
	p := s.projects[owner].clone()
	h.cell.get().state <- s
	return p
}

pub fn (h &Host) bind_window(window string, owner string) {
	mut s := <-h.cell.get().state
	s.owners[window] = owner
	h.cell.get().state <- s
}

fn (h &Host) optional_project(window &string) []Project {
	mut p := h.project(window) or { return []Project{} }
	defer { p.drop() }
	if p.cell.get().config.light { return []Project{} }
	return [p.clone()]
}

pub fn (h &Host) projects() []Project {
	s := <-h.cell.get().state
	mut ps := []Project{}
	for _, p in s.projects { ps << p.clone() }
	h.cell.get().state <- s
	return ps
}

pub fn (h &Host) require_trust(window &string) ! {
	mut p := h.project(window) or { return err }
	defer { p.drop() }
	if !p.trusted() {
		return failure(.unavailable, 'Project is in Restricted Mode. Trust the project to enable execution.'.to_owned())
	}
}

pub fn (h &Host) require_trust_if_project(window &string) ! {
	mut p := h.project(window) or { return }
	defer { p.drop() }
	if !p.trusted() {
		return failure(.unavailable, 'Project is in Restricted Mode. Trust the project to enable execution.'.to_owned())
	}
}

fn prune_early(mut state HostState, now i64) {
	for state.early.len > 0 && (now - state.early[0].at > 120 * time.second || state.early.len > 1024) {
		state.early.delete(0)
	}
}

pub fn (h &Host) begin_request(id u64) CancellationToken {
	token := CancellationToken{ inner: agentmanager.cancellation_token() }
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
	if id in state.requests { state.requests[id].cancel() }
	state.requests[id] = token.clone()
	h.cell.get().state <- state
	return token
}

pub fn (h &Host) end_request(id u64) {
	mut state := <-h.cell.get().state
	state.requests.delete(id)
	state.request_windows.delete(id)
	h.cell.get().state <- state
}

pub fn (h &Host) cancel_request(id u64) {
	mut state := <-h.cell.get().state
	if id in state.requests {
		state.requests[id].cancel()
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

pub fn (h &Host) cancel_task(id u64) {
	state := <-h.cell.get().state
	if id in state.task_requests { state.task_requests[id].cancel() }
	h.cell.get().state <- state
}

fn (h &Host) register_task(cancel &CancellationToken) u64 {
	mut state := <-h.cell.get().state
	id := next_task_id()
	state.task_requests[id] = cancel.clone()
	h.cell.get().state <- state
	return id
}

fn (h &Host) unregister_task(id u64) {
	mut state := <-h.cell.get().state
	state.task_requests.delete(id)
	h.cell.get().state <- state
}

fn project_root(projects &[]Project) ?string {
	if projects.len == 0 { return none }
	return (*projects)[0].root()
}

fn fallback_cwd(h &Host) string {
	return h.cell.get().config.system_home_copy() or { h.cell.get().config.temporary_dir.clone() }
}

fn null_json() json2.Any { return json2.Any(json2.Null{}) }

pub fn (h &Host) begin_project_request(window &string, id u64) CancellationToken {
	token := h.begin_request(id)
	mut state := <-h.cell.get().state
	owner := if *window in state.owners { state.owners[*window].clone() } else { window.clone() }
	state.request_windows[id] = owner.clone()
	if owner in state.projects && !state.projects[owner].trusted() { token.cancel() }
	h.cell.get().state <- state
	return token
}

pub fn (h &Host) close_project(window &string) {
	mut state := <-h.cell.get().state
	owner := if *window in state.owners { state.owners[*window].clone() } else { window.clone() }
	if owner in state.projects {
		state.projects[owner].drop()
		state.projects.delete(owner.clone())
	}
	for id, win in state.request_windows {
		if win == owner && id in state.requests { state.requests[id].cancel() }
	}
	h.cell.get().state <- state
}

pub fn (h &Host) set_project_trusted(window &string, trusted bool) ! {
	mut p := h.project(window) or { return err }
	defer { p.drop() }
	p.set_trusted(trusted)
	if trusted { return }
	owner := p.window()
	state := <-h.cell.get().state
	for id, win in state.request_windows {
		if win == owner && id in state.requests { state.requests[id].cancel() }
	}
	h.cell.get().state <- state
}

pub struct LoginReporter implements IClone {
pub:
	on_event LoginChannel = discard_login_event
}

fn discard_login_event(_ agentmanager.AgentLoginEvent) ! {}

pub fn (r &LoginReporter) output(data string) {
	r.on_event(agentmanager.AgentLoginEvent(agentmanager.AgentLoginEventOutput{ data: data })) or {}
}

pub fn (r &LoginReporter) exited(code ?int) {
	r.on_event(agentmanager.AgentLoginEvent(agentmanager.AgentLoginEventExited{ code: code })) or {}
}
