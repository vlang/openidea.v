module agentmanager

import os
import sync.arc
import x.json2

// These declarations are the explicit native boundaries of imported Rust modules.
// They do not stand in for any algorithm declared in the selected lib.rs file.
// A host installs the actual provider/catalog/VCS/transport implementations here.
pub enum Driver {
	acp
	codex
	claude
	copilot
}

pub struct ProviderSpec implements IClone {
pub mut:
	id                  string
	name                string
	driver              Driver
	command             string
	args                []string
	additional_args_len int
	env                 []KeyValue
	login_hint          string
	source              AgentSource = AgentSourceBuiltin{}
}

pub struct LoginLaunch implements IClone {
pub mut:
	program string
	args    []string
	env     []KeyValue
	cwd     string
}

pub struct GhAccounts implements IClone {
pub mut:
	installed bool
	accounts  []GhAuthAccount
}

pub struct ExternalSession implements IClone {
pub mut:
	provider   string
	session_id string
	title      string
	cwd        ?string
	updated_ms f64
}

pub struct ClientCallbacks {
pub:
	notification fn (string, json2.Any)                  = external_ignore_notification
	request      fn (string, json2.Any) !json2.Any       = external_unhandled_request
	request_raw  fn (string, json2.Any, []u8) !json2.Any = external_unhandled_request_raw
	closed       fn () = external_ignore_closed
}

fn external_ignore_notification(_ string, _ json2.Any) {}

fn external_ignore_closed() {}

fn external_unhandled_request_raw(method string, params json2.Any, _ []u8) !json2.Any {
	return external_unhandled_request(method, params)
}

fn external_unhandled_request(method string, _ json2.Any) !json2.Any {
	return RpcError{ code: -32601, message: 'unsupported client request: ${method}' }
}

pub struct PeerHooks {
pub:
	request fn (string, json2.Any, u64) !json2.Any = external_unavailable_request
	notify  fn (string, json2.Any) !               = external_unavailable_notify
	kill    fn ()         = external_ignore_closed
	exited  fn (u64) bool = external_exited
}

fn external_unavailable_request(_ string, _ json2.Any, _ u64) !json2.Any {
	return RpcError{ kind: .transport, message: 'external ACP/native transport is not installed' }
}

fn external_unavailable_notify(_ string, _ json2.Any) ! {
	return error('external ACP/native transport is not installed')
}

fn external_exited(_ u64) bool { return true }

struct PeerData {
	hooks  PeerHooks
	closed shared PeerClosed
}

struct PeerClosed {
mut:
	value bool
}

pub struct Peer implements IClone {
	inner arc.Arc[PeerData]
}

pub fn new_peer(hooks PeerHooks) Peer {
	return Peer{ inner: arc.new(PeerData{ hooks: hooks, closed: PeerClosed{} }) }
}

pub fn (p &Peer) request(method string, params json2.Any, timeout_ms u64) !json2.Any {
	d := p.inner.get()
	rlock d.closed {
		if d.closed.value {
			return RpcError{ kind: .closed, message: 'agent connection is closed' }
		}
	}
	return d.hooks.request(method, params, timeout_ms)
}

pub fn (p &Peer) notify(method string, params json2.Any) ! {
	d := p.inner.get()
	return d.hooks.notify(method, params)
}

pub fn (p &Peer) is_closed() bool {
	d := p.inner.get()
	rlock d.closed {
		return d.closed.value
	}
}

pub fn (p &Peer) kill() {
	d := p.inner.get()
	mut changed := false
	lock d.closed {
		changed = !d.closed.value
		d.closed.value = true
	}
	if changed { d.hooks.kill() }
}

pub fn (p &Peer) exited(timeout_ms u64) bool {
	d := p.inner.get()
	return d.hooks.exited(timeout_ms)
}

pub type Connector = fn (&ProviderSpec, string, ClientCallbacks, fn (string)) !Peer

fn missing_connector(spec &ProviderSpec, _ string, _ ClientCallbacks, _ fn (string)) !Peer {
	return error('external ${spec.driver} transport for ${spec.name} is not installed')
}

struct CancelState {
	value shared CancelValue
}

struct CancelValue {
mut:
	cancelled bool
}

pub struct CancellationToken implements IClone {
	state arc.Arc[CancelState]
}

pub fn cancellation_token() CancellationToken {
	return CancellationToken{ state: arc.new(CancelState{ value: CancelValue{} }) }
}

pub fn (c &CancellationToken) cancel() {
	d := c.state.get()
	lock d.value {
		d.value.cancelled = true
	}
}

pub fn (c &CancellationToken) is_cancelled() bool {
	d := c.state.get()
	rlock d.value {
		return d.value.cancelled
	}
}

pub struct ShellOutcome implements IClone {
pub mut:
	code   ?int
	output string
}

fn (r &ShellOutcome) shown() string {
	if code := r.code { return '${r.output}\n[exit ${code}]' }
	return r.output.clone()
}

fn (r &ShellOutcome) context(command string) string { return '! ${command}\n${r.shown()}' }

// Imported ide_vcs thread-local executable scope. The host restores its previous
// executable in leave; the manager always calls it on the same worker thread.
pub struct GitScope {
pub:
	leave fn () = external_ignore_closed
}

fn external_git_scope(_ ?string) GitScope { return GitScope{} }

pub struct ExternalPorts {
pub:
	session                  SessionPorts
	git_scope                fn (?string) GitScope = external_git_scope
	provider_load            fn (?string, ?arc.Arc[SecretsBox]) []ProviderSpec              = external_provider_load
	provider_describe        fn (&ProviderSpec, string) AgentProvider                       = external_provider_describe
	provider_login           fn (&ProviderSpec, string, ?[]string) ?LoginLaunch             = external_provider_login
	provider_set_command     fn (string, ?arc.Arc[SecretsBox], string, ?string) !           = external_set_command
	provider_set_args        fn (string, ?arc.Arc[SecretsBox], string, []string) !          = external_set_args
	provider_set_env         fn (string, string, map[string]string, ?arc.Arc[SecretsBox]) ! = external_set_env
	provider_save_custom     fn (string, CustomAgentInput, ?arc.Arc[SecretsBox]) !          = external_save_custom
	provider_remove_custom   fn (string, string, ?arc.Arc[SecretsBox]) !                    = external_remove_custom
	provider_import_acp      fn (string, string, ?arc.Arc[SecretsBox]) ![]AcpImportOutcome  = external_import_acp
	copilot_probe            fn (&ProviderSpec, string) ?CopilotAuthStatus                  = external_copilot_probe
	gh_accounts              fn () GhAccounts                           = external_gh_accounts
	provider_unlisted        fn (&ProviderSpec) bool                    = external_provider_unlisted
	provider_can_sign_in     fn (&ProviderSpec, string, ?[]string) bool = external_can_sign_in
	catalog_subscribe        fn (AgentSink)                           = external_catalog_subscribe
	claude_config_dir        fn (&[]KeyValue) ?string                 = external_claude_config_dir
	claude_sessions          fn (string, string) []ExternalSession    = external_claude_sessions
	codex_sessions           fn (string, string) []ExternalSession    = external_codex_sessions
	catalog_cached           fn (string, string) SavedCatalog         = external_catalog_cached
	catalog_levels           fn (string, string) ![]AgentConfigOption = external_catalog_levels
	catalog_listed_model     fn (string, string) ?AgentConfigValue    = external_catalog_listed_model
	catalog_request          fn (&ProviderSpec) !                     = external_catalog_request
	catalog_learn            fn (string, string, []AgentConfigOption) = external_catalog_learn
	catalog_evict            fn (string)                         = external_catalog_evict
	catalog_clear_failed     fn (string)                         = external_catalog_evict
	discover_hermes_commands fn (&ProviderSpec) []AgentCommand   = external_hermes_commands
	discover_claude_commands fn (string, ?string) []AgentCommand = external_claude_commands
	codex_builtin_commands   fn () []AgentCommand                = external_codex_commands
	resolve_skills           fn ([]string, ?string, SkillsPolicy, ?map[string]AgentSkillMode) []AgentSkillState        = external_resolve_skills
	stage_skills             fn (string, string, []AgentSkillState, string, ?string) !SkillsDelivery                   = external_stage_skills
	stage_memory             fn (string, string, MemoryPolicy, ?AgentMemoryOverrides, string, ?string) !MemoryDelivery = external_stage_memory
	menu_commands            fn ([]AgentCommand, []AgentSkillState) []AgentCommand               = external_menu_commands
	mcp_servers              fn ([]McpServer, string, &Negotiated, &map[string]bool) []json2.Any = external_mcp_servers
	mcp_off                  fn ([]McpServer, string, &map[string]bool) []string                 = external_mcp_off
	stdio_command            fn (string, string) []string = external_stdio_command
	repo_exists              fn (string) !bool            = external_repo_exists
	worktree_create          fn (string, string, string, ?string) !WorktreeCreated = external_worktree_create
	head                     fn (string) !Head                                              = external_head
	snapshot                 fn (string) !Snapshot                                          = external_snapshot
	save_before              fn (string, Snapshot, string) !bool                            = external_save_before
	start_turn               fn (string, string) !TurnStart                                 = external_start_turn
	prune_turns              fn (string, []TurnStart)                                       = external_prune_turns
	changed_in_turn          fn (string, &TurnStart) !(StringSet, StringSet)                = external_changed_in_turn
	changes                  fn (&TaskBase, &Snapshot, ?StringSet) ![]AgentChange           = external_changes
	grouped_changes          fn (&TaskBase, &Snapshot) !AgentChanges                        = external_grouped_changes
	turn_changes             fn (string, &TurnStart, string, &StringSet) ![]AgentChange     = external_turn_changes
	turn_text                fn (string, string, &TurnStart, string) !OptionalValue[string] = external_turn_text
	revision                 fn (&TaskBase, bool) !OptionalValue[string]                    = external_revision
	file_at                  fn (string, string, string) !OptionalValue[string]             = external_file_at
	plan_restore             fn (&TaskBase, &Snapshot, ?string, ?StringSet) ![]PutBack      = external_plan_restore
	rewind                   fn (string, &TurnStart, string, &StringSet) ![]PutBack         = external_rewind
	put_back                 fn ([]PutBack, &Snapshot, ?string) ![]Restamp                  = external_put_back
	rename_sources           fn (string, string) !map[string]AgentChange                    = external_rename_sources
	restore_file             fn (string, ?string, &AgentChange, &Snapshot, ?string) !       = external_restore_file
	restore_turn             fn (string, &TurnStart, string, &AgentChange) !                = external_restore_turn
	stamp                    fn (string) Stamp         = external_stamp
	saved_copy               fn (string, string) ?[]u8 = external_saved_copy
	accept                   fn (string, string, string, []AgentChange) !AgentAcceptOutcome = external_accept
	remove_worktree          fn (string, string, string) !                        = external_remove_worktree
	shell_run                fn (string, string, &CancellationToken) ShellOutcome = external_shell_run
	answer_question          fn ([]AgentQuestion, string) !(string, string)       = external_answer_question
}

fn external_provider_load(_ ?string, _ ?arc.Arc[SecretsBox]) []ProviderSpec {
	return []ProviderSpec{}
}

fn external_provider_describe(spec &ProviderSpec, _ string) AgentProvider {
	return AgentProvider{ id: spec.id.clone(), name: spec.name.clone(), command: spec.command.clone(), program: spec.command.clone(), args: spec.args.clone(), login_hint: spec.login_hint.clone(), source: spec.source.clone() }
}

fn external_provider_login(_ &ProviderSpec, _ string, _ ?[]string) ?LoginLaunch { return none }

fn external_set_command(_ string, _ ?arc.Arc[SecretsBox], _ string, _ ?string) ! {
	return error('external provider configuration is not installed')
}

fn external_set_args(_ string, _ ?arc.Arc[SecretsBox], _ string, _ []string) ! {
	return error('external provider configuration is not installed')
}

fn external_set_env(_ string, _ string, _ map[string]string, _ ?arc.Arc[SecretsBox]) ! {
	return error('external provider configuration is not installed')
}

fn external_save_custom(_ string, _ CustomAgentInput, _ ?arc.Arc[SecretsBox]) ! {
	return error('external provider configuration is not installed')
}

fn external_remove_custom(_ string, _ string, _ ?arc.Arc[SecretsBox]) ! {
	return error('external provider configuration is not installed')
}

fn external_import_acp(_ string, _ string, _ ?arc.Arc[SecretsBox]) ![]AcpImportOutcome {
	return error('external ACP import is not installed')
}

fn external_copilot_probe(_ &ProviderSpec, _ string) ?CopilotAuthStatus { return none }

fn external_gh_accounts() GhAccounts { return GhAccounts{} }

fn external_provider_unlisted(_ &ProviderSpec) bool { return false }

fn external_can_sign_in(_ &ProviderSpec, _ string, _ ?[]string) bool { return false }

fn external_catalog_subscribe(_ AgentSink) {}

fn external_claude_config_dir(_ &[]KeyValue) ?string { return none }

fn external_claude_sessions(_ string, _ string) []ExternalSession { return []ExternalSession{} }

fn external_codex_sessions(_ string, _ string) []ExternalSession { return []ExternalSession{} }

fn external_catalog_cached(_ string, _ string) SavedCatalog { return SavedCatalog{} }

fn external_catalog_levels(_ string, _ string) ![]AgentConfigOption {
	return error('external model catalog lookup is not installed')
}

fn external_catalog_listed_model(_ string, _ string) ?AgentConfigValue { return none }

fn external_catalog_request(_ &ProviderSpec) ! {
	return error('external model catalog refresh is not installed')
}

fn external_catalog_learn(_ string, _ string, _ []AgentConfigOption) {}

fn external_catalog_evict(_ string) {}

fn external_hermes_commands(_ &ProviderSpec) []AgentCommand { return []AgentCommand{} }

fn external_claude_commands(_ string, _ ?string) []AgentCommand { return []AgentCommand{} }

fn external_codex_commands() []AgentCommand { return []AgentCommand{} }

fn external_resolve_skills(_ []string, _ ?string, _ SkillsPolicy, _ ?map[string]AgentSkillMode) []AgentSkillState {
	return []AgentSkillState{}
}

fn external_stage_skills(_ string, _ string, _ []AgentSkillState, _ string, _ ?string) !SkillsDelivery {
	return error('external skill farm is not installed')
}

fn external_stage_memory(_ string, _ string, _ MemoryPolicy, _ ?AgentMemoryOverrides, _ string, _ ?string) !MemoryDelivery {
	return error('external memory farm is not installed')
}

fn external_menu_commands(commands []AgentCommand, _ []AgentSkillState) []AgentCommand {
	return commands
}

fn external_mcp_servers(_ []McpServer, _ string, _ &Negotiated, _ &map[string]bool) []json2.Any {
	return []json2.Any{}
}

fn external_mcp_off(_ []McpServer, _ string, _ &map[string]bool) []string { return []string{} }

fn external_stdio_command(executable string, root string) []string {
	return [executable, 'mcp', '--project', root]
}

fn external_repo_exists(_ string) !bool {
	return error('external Git repository discovery is not installed')
}

fn external_worktree_create(_ string, _ string, _ string, _ ?string) !WorktreeCreated {
	return error('external Git worktree creation is not installed')
}

fn external_head(_ string) !Head { return error('external Git HEAD lookup is not installed') }

fn external_snapshot(_ string) !Snapshot { return error('external Git snapshot is not installed') }

fn external_save_before(_ string, _ Snapshot, _ string) !bool {
	return error('external Git pre-task copies are not installed')
}

fn external_start_turn(_ string, _ string) !TurnStart {
	return error('external Git turn snapshots are not installed')
}

fn external_prune_turns(_ string, _ []TurnStart) {}

fn external_changed_in_turn(_ string, _ &TurnStart) !(StringSet, StringSet) {
	return error('external Git turn comparison is not installed')
}

fn external_changes(_ &TaskBase, _ &Snapshot, _ ?StringSet) ![]AgentChange {
	return error('external Git changes are not installed')
}

fn external_grouped_changes(_ &TaskBase, _ &Snapshot) !AgentChanges {
	return error('external Git grouped changes are not installed')
}

fn external_turn_changes(_ string, _ &TurnStart, _ string, _ &StringSet) ![]AgentChange {
	return error('external Git turn changes are not installed')
}

fn external_turn_text(_ string, _ string, _ &TurnStart, _ string) !OptionalValue[string] {
	return error('external Git turn file reads are not installed')
}

fn external_revision(_ &TaskBase, _ bool) !OptionalValue[string] {
	return error('external Git revisions are not installed')
}

fn external_file_at(_ string, _ string, _ string) !OptionalValue[string] {
	return error('external Git file reads are not installed')
}

fn external_plan_restore(_ &TaskBase, _ &Snapshot, _ ?string, _ ?StringSet) ![]PutBack {
	return error('external Git restore planning is not installed')
}

fn external_rewind(_ string, _ &TurnStart, _ string, _ &StringSet) ![]PutBack {
	return error('external Git rewind planning is not installed')
}

fn external_put_back(_ []PutBack, _ &Snapshot, _ ?string) ![]Restamp {
	return error('external Git restore writes are not installed')
}

fn external_rename_sources(_ string, _ string) !map[string]AgentChange {
	return error('external Git rename detection is not installed')
}

fn external_restore_file(_ string, _ ?string, _ &AgentChange, _ &Snapshot, _ ?string) ! {
	return error('external Git restore is not installed')
}

fn external_restore_turn(_ string, _ &TurnStart, _ string, _ &AgentChange) ! {
	return error('external Git turn restore is not installed')
}

fn external_stamp(_ string) Stamp { return Stamp{} }

fn external_saved_copy(_ string, _ string) ?[]u8 { return none }

fn external_accept(_ string, _ string, _ string, _ []AgentChange) !AgentAcceptOutcome {
	return error('external Git accept is not installed')
}

fn external_remove_worktree(_ string, _ string, _ string) ! {
	return error('external Git worktree removal is not installed')
}

fn external_shell_run(_ string, _ string, _ &CancellationToken) ShellOutcome {
	return ShellOutcome{ output: 'external native shell runner is not installed' }
}

fn external_answer_question(_ []AgentQuestion, _ string) !(string, string) {
	return error('external structured question formatting is not installed')
}

// AgentManager::new retains the source driver dispatch. Actual subprocess and
// native shim transports are explicit imported-module boundaries.
fn default_connector(spec &ProviderSpec, cwd string, callbacks ClientCallbacks, stderr fn (string)) !Peer {
	return match spec.driver {
		.acp { external_acp_connect(spec, cwd, callbacks, stderr) }
		.codex { external_codex_connect(spec, cwd, callbacks, stderr) }
		.claude { external_claude_connect(spec, cwd, callbacks, stderr) }
		.copilot { external_copilot_connect(spec, cwd, callbacks, stderr) }
	}
}

fn external_acp_connect(spec &ProviderSpec, cwd string, callbacks ClientCallbacks, stderr fn (string)) !Peer {
	return missing_connector(spec, cwd, callbacks, stderr)
}

fn external_codex_connect(spec &ProviderSpec, cwd string, callbacks ClientCallbacks, stderr fn (string)) !Peer {
	return missing_connector(spec, cwd, callbacks, stderr)
}

fn external_claude_connect(spec &ProviderSpec, cwd string, callbacks ClientCallbacks, stderr fn (string)) !Peer {
	return missing_connector(spec, cwd, callbacks, stderr)
}

fn external_copilot_connect(spec &ProviderSpec, cwd string, callbacks ClientCallbacks, stderr fn (string)) !Peer {
	return missing_connector(spec, cwd, callbacks, stderr)
}

// Exact small path adapters from the imported skills and memory modules.
fn session_skills_farm(store string, id string) string {
	mut safe := []u8{}
	for ch in id.bytes() {
		if (ch >= `a` && ch <= `z`) || (ch >= `A` && ch <= `Z`) || (ch >= `0` && ch <= `9`) || ch == `-` {
			safe << ch
		}
	}
	return os.join_path(store, 'session-skills', safe.bytestr())
}

fn session_memory_farm(store string, id string) string {
	return os.join_path(store, 'session-memory', id)
}
