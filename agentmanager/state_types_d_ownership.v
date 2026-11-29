module agentmanager

import sync
import sync.arc
import x.json2

const network_probe_initial_ms = u64(5000)
const network_probe_max_ms = u64(60000)
const max_network_resumes_per_turn = u32(2)
const max_auto_resumes_per_window = 3
const auto_resume_sliding_window_ms = 300000.0
const max_concurrent_auto_resumes = 3
const flush_delay_ms = 40
const save_delay_ms = 250
const replay_grace_ms = 300
const turn_grace_ms = 100
const stderr_lines = 20
const idle_release_ms = u64(300000)
const probe_timeout_ms = u64(30000)
const exit_wait_ms = u64(5000)
const max_change_reads = 4
const max_embed = 256 * 1024
const session_state = ['session_info_update', 'config_option_update', 'current_mode_update',
	'available_commands_update', 'usage_update']
const retry_update = 'openidea_retry'
const limits_update = 'openidea_limits'
const background_tasks_update = 'openidea_background_tasks'
const warning_notification = '_openidea/warning'
const builtin_server = 'OpenIDEA'

pub type AgentSink = fn (AgentEvent)
pub type SecurityHook = fn () AgentSecuritySettings
pub type NewTaskApprovalsHook = fn () NewTaskApprovals
pub type WorkspaceRootsHook = fn () []string
pub type GitExecutableHook = fn () ?string
pub type GitEnabledHook = fn () bool
pub type RecoverySettingsHook = fn () (NetworkRetryWindow, ResumeInterruptedPolicy)
pub type NetworkProbeFn = fn (string) bool
pub type McpServersFn = fn () []McpServer
pub type McpExecutableFn = fn () ?string
pub type SkillsPolicyFn = fn () SkillsPolicy
pub type MemoryPolicyFn = fn () MemoryPolicy

pub interface EnvSecrets {
	get(string) ?string
	set(string, string) !
	delete(string)
	keys(string) []string
}

pub struct SecretsBox {
pub:
	value EnvSecrets
}

pub fn new_secret_store(value EnvSecrets) arc.Arc[SecretsBox] {
	return arc.new(SecretsBox{ value: value })
}

pub struct AgentPaths implements IClone {
pub mut:
	project_root      string
	store_dir         string
	worktrees_dir     string
	models_file       string
	custom_agents_dir ?string
	home_dir          ?string
	env_secrets       ?arc.Arc[SecretsBox]
}

pub struct AgentManager {
	common arc.Arc[Shared]
	tasks  shared TaskRegistry
}

struct TaskRegistry {
mut:
	values map[string]arc.Arc[Task]
}

pub struct SkillsPolicy implements IClone {
pub mut:
	user              map[string]AgentSkillPolicy
	workspace         map[string]AgentSkillPolicy
	workspace_trusted bool = true
	workspace_roots   []string
	plugin_dirs       []string
}

pub struct MemoryPolicy implements IClone {
pub mut:
	user              AgentMemorySettings
	workspace         AgentMemorySettings
	workspace_trusted bool = true
	workspace_roots   []string
}

pub struct AgentSecuritySettings implements IClone {
pub mut:
	allowed_commands []string
	blocked_commands []string = ['rm -rf *', 'rm -rf /', 'mkfs*', 'dd *', ':(){ :|:& };:', 'shutdown*',
		'reboot*']
}

pub struct SkillsDelivery implements IClone {
pub mut:
	claude_add_dir            ?string
	claude_settings           ?string
	copilot_skill_directories []string
	copilot_disabled_skills   []string
	codex_extra_roots         []string
	codex_off                 []KeyValue
}

pub struct MemoryDelivery implements IClone {
pub mut:
	auto_memory                         AutoMemoryMode
	claude_auto_memory                  ?bool
	claude_md_excludes                  []string
	claude_instruction_files            ?string
	claude_add_dir                      ?string
	claude_additional_dirs_claude_md    bool
	codex_use_memories                  ?bool
	codex_generate_memories             ?bool
	codex_developer_instructions        ?string
	copilot_exclude_store_memory        bool
	copilot_enable_memory               ?bool
	copilot_disable_custom_instructions bool
	copilot_system_message              ?string
}

pub struct KeyValue implements IClone {
pub mut:
	key   string
	value string
}

struct CopilotBinaryKey implements IClone {
	command        string
	github_account ?string
	modified       ?FileModified
	len            ?u64
}

struct Shared {
	paths        AgentPaths
	ports        ExternalPorts
	connector    Connector
	instance_id  string
	state        shared SharedState
	change_reads chan bool
}

struct SharedState {
mut:
	sinks                    map[string]AgentSink
	security                 ?SecurityHook
	new_task_approvals       ?NewTaskApprovalsHook
	recovery_settings        ?RecoverySettingsHook
	network_probe_hook       ?NetworkProbeFn
	network_probe_initial_ms u64 = network_probe_initial_ms
	network_probe_max_ms     u64 = network_probe_max_ms
	reconciled               bool
	workspace_roots          ?WorkspaceRootsHook
	git_executable           ?GitExecutableHook
	git_enabled              ?GitEnabledHook
	known                    map[string]Known
	providers                []ProviderSpec
	probes                   map[string]AgentProbe
	terminal_auth_args       map[string][]string
	copilot_acp_fallback     []CopilotBinaryKey
	idle_release_ms          u64 = idle_release_ms
	mcp_servers_hook         ?McpServersFn
	mcp_executable_hook      ?McpExecutableFn
	skills_policy_hook       ?SkillsPolicyFn
	memory_policy_hook       ?MemoryPolicyFn
	attention_seq            u64
	shutdown_epoch           u64
}

struct Known implements IClone {
mut:
	commands map[string][]AgentCommand
	catalogs map[string]SavedCatalog
}

pub struct SavedCatalog implements IClone {
pub mut:
	fingerprint     string
	schema          u8
	config          []AgentConfigOption
	thought_levels  map[string][]AgentConfigOption
	refreshed_at_ms ?f64
}

pub struct Stamp implements IClone {
pub mut:
	exists      bool
	len         u64
	modified_ns u64
	// Rust's u128 timestamp is retained without narrowing at the boundary.
	modified_hi u64
}

pub struct Snapshot implements IClone {
pub mut:
	files map[string]Stamp
}

pub struct StringSet implements IClone {
pub mut:
	values map[string]bool
}

pub struct TurnStart implements IClone {
pub mut:
	head    ?string
	heads   map[string]string
	before  map[string]Stamp
	saved   StringSet
	changed ?StringSet
	stamped bool
}

pub struct PutBack implements IClone {
pub mut:
	rel     string
	path    string
	content ?[]u8
}

pub struct TaskBase implements IClone {
pub mut:
	cwd       string
	isolation Isolation
	start     ?string
}

pub struct Restamp implements IClone {
pub mut:
	path  string
	stamp Stamp
}

pub struct WorktreeCreated implements IClone {
pub mut:
	path        string
	branch      string
	base        string
	base_commit string
}

pub struct Head implements IClone {
pub mut:
	branch string
	commit string
}

struct TaskFile implements IClone {
mut:
	task                AgentTask
	session_id          ?string
	entries             []AgentEntry
	wanted              []AgentConfigChoice
	pending_model       ?string
	pending_switch      ?PendingModel
	before              map[string]Stamp
	saved               ?string
	touched             ?StringSet
	turn                ?TurnStart
	turns               []?TurnStart
	subagents           []SavedSubagent
	pending_rollback    u32
	title_renamed       bool
	ephemeral           bool
	pending_native_fork ?ForkStart
}

struct ForkStart implements IClone {
mut:
	source string
	target ?string
}

struct PendingModel implements IClone {
mut:
	retained_service_tier ?AgentConfigChoice
	model                 AgentConfigChoice
	candidate             ?AgentConfigValue
	options               []AgentConfigOption
	choices               []AgentConfigChoice
}

struct History {
mut:
	conversation Conversation
	turns        []?arc.Arc[TurnStart]
	unreadable   bool
}

struct StoredHistory {
mut:
	file   ?string
	loaded bool
	value  History
}

struct TaskState {
mut:
	task                AgentTask
	session_id          ?string
	history             StoredHistory
	wanted              []AgentConfigChoice
	pending_model       ?PendingModel
	model_choice        u64
	discovering_model   ?u64
	before              arc.Arc[Snapshot]
	saved               ?string
	touched             ?arc.Arc[StringSet]
	pending_rollback    u32
	title_renamed       bool
	ephemeral           bool
	pending_native_fork ?ForkStart
	busy                bool
	pending_prompt      ?AgentPrompt
	background_tasks    []json2.Any
	shell_context       []string
}

struct Live implements IClone {
mut:
	provider        string
	driver          Driver
	sign_in_message string
	peer            Peer
	session         string
	capabilities    AgentCapabilities
	embedded        bool
	resumable       bool
	init            Negotiated
}

@[heap]
struct Task {
	id                  string
	common              arc.Arc[Shared]
	state               shared TaskState
	live                shared TaskLive
	control             shared TaskControl
	pending             shared PermissionState
	streaming           shared StreamingState
	file                shared SavedFile
	self_ref            shared TaskWeak
	connecting          &sync.Mutex = sync.new_mutex()
	answering_questions &sync.Mutex = sync.new_mutex()
	network_poke        chan bool
}

struct TaskWeak {
mut:
	value ?arc.Weak[Task]
}

struct TaskLive {
mut:
	value           ?Live
	connecting_peer ?Peer
}

struct TaskControl {
mut:
	next_permission       u32 = 1
	replaying             bool
	adopting_replay       bool
	start_fresh           bool
	send_now              bool
	cancel_pending        bool
	explicit_stop         bool
	auto_resume_on_close  bool
	force_resume_now      bool
	turn_started          bool
	mcp_reload_pending    bool
	skills_reload_pending bool
	memory_reload_pending bool
	flush_scheduled       bool
	save_scheduled        bool
	turns                 u64
	idle_epoch            u64
	saves_asked           u64
	auto_resume_times     []f64
	config_sent           map[string]bool
	stderr                []string
}

struct PermissionAnswer {
mut:
	value ?string
}

struct PermissionState {
mut:
	values map[u32]chan PermissionAnswer
}

struct DirtyIndex implements IClone {
mut:
	session ?string
	index   int
}

struct StreamingState {
mut:
	dirty    []DirtyIndex
	streamed Streamed
}

struct SavedFile {
mut:
	deleted bool
	saved   u64
	writes  u64
}

enum TaskFlag {
	replaying
	adopting_replay
	start_fresh
	send_now
	cancel_pending
	explicit_stop
	auto_resume_on_close
	force_resume_now
	turn_started
	mcp_reload_pending
	skills_reload_pending
	memory_reload_pending
	flush_scheduled
	save_scheduled
}

enum TaskCount {
	turns
	idle_epoch
	saves_asked
}

fn (task &Task) owner() ?arc.Arc[Task] {
	rlock task.self_ref {
		if weak := task.self_ref.value { return weak.upgrade() }
	}
	return none
}

fn (task &Task) weak() ?arc.Weak[Task] {
	rlock task.self_ref {
		if weak := task.self_ref.value { return weak.clone() }
	}
	return none
}

fn (task &Task) live_copy() ?Live {
	rlock task.live {
		if value := task.live.value { return value.clone() }
	}
	return none
}

fn (task &Task) take_live() ?Live {
	lock task.live {
		if value := task.live.value {
			out := value.clone()
			task.live.value = none
			return out
		}
	}
	return none
}

fn (task &Task) pending_permissions() bool {
	rlock task.pending {
		return task.pending.values.len > 0
	}
}

fn (task &Task) wake_network() {
	select {
		task.network_poke <- true {
		}
		else {
		}
	}
}

fn (task &Task) counter(which TaskCount) u64 {
	rlock task.control {
		return match which {
			.turns { task.control.turns }
			.idle_epoch { task.control.idle_epoch }
			.saves_asked { task.control.saves_asked }
		}
	}
}

fn (task &Task) increment(which TaskCount) u64 {
	lock task.control {
		match which {
			.turns {
				n := task.control.turns
				task.control.turns++
				return n
			}
			.idle_epoch {
				n := task.control.idle_epoch
				task.control.idle_epoch++
				return n
			}
			.saves_asked {
				n := task.control.saves_asked
				task.control.saves_asked++
				return n
			}
		}
	}
}

fn (window NetworkRetryWindow) minutes() u32 {
	return match window {
		.off { 0 }
		.minutes15 { 15 }
		.hour1 { 60 }
		.hours4 { 240 }
		.hours24 { 1440 }
	}
}

fn (reason AgentShutdownReason) interruption() InterruptionReason {
	return match reason {
		.window_close { .window_close }
		.quit { .quit }
		.restart { .restart }
		.backend_upgrade { .backend_upgrade }
		.backend_stop { .backend_stop }
	}
}

fn (m &AgentMemoryOverrides) is_empty() bool { return m.auto_memory == none && m.entries.len == 0 }

fn (task &Task) flag(which TaskFlag) bool {
	rlock task.control {
		return match which {
			.replaying { task.control.replaying }
			.adopting_replay { task.control.adopting_replay }
			.start_fresh { task.control.start_fresh }
			.send_now { task.control.send_now }
			.cancel_pending { task.control.cancel_pending }
			.explicit_stop { task.control.explicit_stop }
			.auto_resume_on_close { task.control.auto_resume_on_close }
			.force_resume_now { task.control.force_resume_now }
			.turn_started { task.control.turn_started }
			.mcp_reload_pending { task.control.mcp_reload_pending }
			.skills_reload_pending { task.control.skills_reload_pending }
			.memory_reload_pending { task.control.memory_reload_pending }
			.flush_scheduled { task.control.flush_scheduled }
			.save_scheduled { task.control.save_scheduled }
		}
	}
}

fn (task &Task) set_flag(which TaskFlag, value bool) {
	lock task.control {
		match which {
			.replaying { task.control.replaying = value }
			.adopting_replay { task.control.adopting_replay = value }
			.start_fresh { task.control.start_fresh = value }
			.send_now { task.control.send_now = value }
			.cancel_pending { task.control.cancel_pending = value }
			.explicit_stop { task.control.explicit_stop = value }
			.auto_resume_on_close { task.control.auto_resume_on_close = value }
			.force_resume_now { task.control.force_resume_now = value }
			.turn_started { task.control.turn_started = value }
			.mcp_reload_pending { task.control.mcp_reload_pending = value }
			.skills_reload_pending { task.control.skills_reload_pending = value }
			.memory_reload_pending { task.control.memory_reload_pending = value }
			.flush_scheduled { task.control.flush_scheduled = value }
			.save_scheduled { task.control.save_scheduled = value }
		}
	}
}

fn (task &Task) swap_flag(which TaskFlag, value bool) bool {
	lock task.control {
		match which {
			.replaying {
				old := task.control.replaying
				task.control.replaying = value
				return old
			}
			.adopting_replay {
				old := task.control.adopting_replay
				task.control.adopting_replay = value
				return old
			}
			.start_fresh {
				old := task.control.start_fresh
				task.control.start_fresh = value
				return old
			}
			.send_now {
				old := task.control.send_now
				task.control.send_now = value
				return old
			}
			.cancel_pending {
				old := task.control.cancel_pending
				task.control.cancel_pending = value
				return old
			}
			.explicit_stop {
				old := task.control.explicit_stop
				task.control.explicit_stop = value
				return old
			}
			.auto_resume_on_close {
				old := task.control.auto_resume_on_close
				task.control.auto_resume_on_close = value
				return old
			}
			.force_resume_now {
				old := task.control.force_resume_now
				task.control.force_resume_now = value
				return old
			}
			.turn_started {
				old := task.control.turn_started
				task.control.turn_started = value
				return old
			}
			.mcp_reload_pending {
				old := task.control.mcp_reload_pending
				task.control.mcp_reload_pending = value
				return old
			}
			.skills_reload_pending {
				old := task.control.skills_reload_pending
				task.control.skills_reload_pending = value
				return old
			}
			.memory_reload_pending {
				old := task.control.memory_reload_pending
				task.control.memory_reload_pending = value
				return old
			}
			.flush_scheduled {
				old := task.control.flush_scheduled
				task.control.flush_scheduled = value
				return old
			}
			.save_scheduled {
				old := task.control.save_scheduled
				task.control.save_scheduled = value
				return old
			}
		}
	}
}

fn clone_secrets(value ?&arc.Arc[SecretsBox]) ?arc.Arc[SecretsBox] {
	if secret := value { return secret.clone() }
	return none
}
