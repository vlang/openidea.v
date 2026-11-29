// Native domain DTOs used by the lib.rs translation.
// Shapes come from sibling model.rs/settings.rs; these are explicit typed module boundaries.
module agentmanager

pub enum AgentAttentionReason {
	finished
	input
	failed
}

pub enum AgentStatus {
	starting
	running
	needs_input
	ready
	failed
	limited
	archived
}

pub struct AgentCapabilities implements IClone {
pub mut:
	images           bool
	fork             bool
	rollback         bool
	steer            bool
	background_tasks bool
	context_usage    bool
}

pub enum AgentShutdownReason {
	window_close
	quit
	restart
	backend_upgrade
	backend_stop
}

pub enum InterruptionReason {
	window_close
	quit
	restart
	backend_upgrade
	backend_stop
	unexpected_exit
	network_timeout
}

pub struct AgentInterrupted implements IClone {
pub mut:
	reason                InterruptionReason
	at_ms                 f64
	was_waiting_for_input bool
	approval_mode         ?string
	auto_resume_once      bool
}

pub struct AgentRecoveryReport implements IClone {
pub mut:
	instance_id     string
	first_reconcile bool
	auto_resumed    []string
	interrupted     []string
}

pub enum Isolation {
	worktree
	local
}

pub struct AgentTask implements IClone {
pub mut:
	project_root         ?string
	id                   string
	title                string
	provider             string
	model                ?string
	status               AgentStatus
	isolation            Isolation
	cwd                  string
	branch               ?string
	base                 ?string
	base_commit          ?string
	error                ?string
	created_ms           f64
	updated_ms           f64
	config               []AgentConfigOption
	commands             []AgentCommand
	usage                ?AgentUsage
	queue                []AgentQueued
	capabilities         AgentCapabilities
	resets_ms            ?f64
	retry                ?AgentRetry
	background           []AgentBackgroundTask
	mcp_overrides        map[string]bool
	skill_overrides      map[string]AgentSkillMode
	memory_overrides     ?AgentMemoryOverrides
	stats                AgentSessionStats
	interrupted          ?AgentInterrupted
	unread               bool
	recovery_window_mins ?u32
}

pub struct AgentSessionStats implements IClone {
pub mut:
	tokens       ?AgentTokens
	compressions u32
}

pub struct AgentTokens implements IClone {
pub mut:
	input  u32
	cached u32
	output u32
}

pub struct AgentBackgroundTask implements IClone {
pub mut:
	id          string
	kind        string
	description string
	started_ms  f64
}

pub struct AgentRetry implements IClone {
pub mut:
	attempt     u32
	max_retries ?u32
	retry_at_ms f64
	error       ?string
	deadline_ms ?f64
}

pub struct AgentTokenPricing implements IClone {
pub mut:
	input          f64
	output         f64
	cache_read     ?f64
	cache_write    ?f64
	context_tokens ?u32
}

pub struct AgentModelPricing implements IClone {
pub mut:
	cost_tier  ?string
	multiplier ?f64
	tiers      map[string]AgentTokenPricing
}

pub struct AgentConfigValue implements IClone {
pub mut:
	value            string
	name             string
	description      ?string
	cost_category    ?string
	usage_multiplier ?string
	pricing          ?AgentModelPricing
}

pub enum AgentConfigVia {
	option
	mode
	model
}

pub struct AgentConfigOption implements IClone {
pub mut:
	id            string
	name          string
	description   ?string
	category      ?string
	current       ?string
	default_value ?string
	values        []AgentConfigValue
	via           AgentConfigVia
}

pub enum AgentCommandSource {
	command
	skill
}

pub struct AgentCommandChoice implements IClone {
pub mut:
	name        string
	description string
}

pub struct AgentCommand implements IClone {
pub mut:
	name        string
	description string
	hint        ?string
	source      AgentCommandSource
	choices     []AgentCommandChoice
}

pub struct AgentUsage implements IClone {
pub mut:
	used u32
	size u32
	cost ?AgentCost
}

pub struct AgentContextUsage implements IClone {
pub mut:
	categories              []AgentContextCategory
	total_tokens            u32
	max_tokens              u32
	model                   string
	is_auto_compact_enabled ?bool
	auto_compact_threshold  ?u32
	reserved_tokens         ?u32
}

pub struct AgentContextCategory implements IClone {
pub mut:
	name   string
	tokens u32
	kind   ?string
	group  ?string
}

pub struct AgentCost implements IClone {
pub mut:
	amount   f64
	currency string
}

pub struct AgentLimit implements IClone {
pub mut:
	window       string
	used_percent f64
	resets_ms    ?f64
}

pub struct AgentImage implements IClone {
pub mut:
	mime_type string
	data      string
	name      ?string
}

pub struct AgentPrompt implements IClone {
pub mut:
	text   string
	files  []string
	images []AgentImage
}

pub struct AgentQueued implements IClone {
pub mut:
	id     string
	prompt AgentPrompt
}

pub struct AgentConfigChoice implements IClone {
pub mut:
	id    string
	value string
}

pub enum AgentToolStatus {
	pending
	running
	completed
	failed
}

pub struct AgentToolDiff implements IClone {
pub mut:
	path    string
	added   u32
	removed u32
}

pub enum AgentSubagentStatus {
	running
	needs_input
	done
	cancelled
	failed
}

pub struct AgentPlanItem implements IClone {
pub mut:
	content string
	status  string
}

pub struct AgentPermissionOption implements IClone {
pub mut:
	id   string
	name string
	kind string
}

pub struct AgentQuestion implements IClone {
pub mut:
	answer_key   ?string
	header       string
	question     string
	multi_select bool
	options      []AgentQuestionOption
}

pub struct AgentQuestionOption implements IClone {
pub mut:
	label       string
	description string
	preview     ?string
}

pub struct AgentForm implements IClone {
pub mut:
	fields []AgentFormField
}

pub struct AgentFormField implements IClone {
pub mut:
	name        string
	title       string
	description string
	required    bool
	kind        AgentFormFieldKind
	options     []AgentFormOption
	default     []string
	min         ?f64
	max         ?f64
}

pub enum AgentFormFieldKind {
	text
	number
	integer
	boolean
	choice
	choices
}

pub struct AgentFormOption implements IClone {
pub mut:
	value       string
	label       string
	description string
}

pub struct AgentEntryUser implements IClone {
pub mut:
	text        string
	attachments []string
	images      []AgentImage
	sent_ms     ?f64
	done_ms     ?f64
	steered     bool
	recovery    ?InterruptionReason
}

pub struct AgentEntryAgent implements IClone {
pub mut:
	text string
}

pub struct AgentEntryQuestion implements IClone {
pub mut:
	id        string
	title     string
	questions []AgentQuestion
	chosen    ?string
}

pub struct AgentEntryThought implements IClone {
pub mut:
	text       string
	started_ms ?f64
}

pub struct AgentEntryTool implements IClone {
pub mut:
	id         string
	title      string
	kind       string
	status     AgentToolStatus
	locations  []string
	images     []AgentImage
	output     ?string
	diffs      []AgentToolDiff
	started_ms ?f64
	ended_ms   ?f64
	command    ?string
}

pub struct AgentEntryPlan implements IClone {
pub mut:
	items []AgentPlanItem
}

pub struct AgentEntrySubagent implements IClone {
pub mut:
	id          string
	title       ?string
	description ?string
	status      AgentSubagentStatus
	error       ?string
	prompt      ?string
	reply       ?string
	tools       u32
	activity    ?string
	started_ms  f64
	ended_ms    ?f64
	cancellable bool
}

pub struct AgentEntryMessage implements IClone {
pub mut:
	incoming bool
	text     string
}

pub struct AgentEntryPermission implements IClone {
pub mut:
	id        u32
	title     string
	command   ?string
	options   []AgentPermissionOption
	questions []AgentQuestion
	form      ?AgentForm
	chosen    ?string
}

pub struct AgentEntryError implements IClone {
pub mut:
	message string
}

pub type AgentEntry = AgentEntryUser
	| AgentEntryAgent
	| AgentEntryQuestion
	| AgentEntryThought
	| AgentEntryTool
	| AgentEntryPlan
	| AgentEntrySubagent
	| AgentEntryMessage
	| AgentEntryPermission
	| AgentEntryError

pub fn (value &AgentEntry) clone() AgentEntry {
	return match value {
		AgentEntryUser { AgentEntry(clone_variant_agent_entry_user(value)) }
		AgentEntryAgent { AgentEntry(clone_variant_agent_entry_agent(value)) }
		AgentEntryQuestion { AgentEntry(clone_variant_agent_entry_question(value)) }
		AgentEntryThought { AgentEntry(clone_variant_agent_entry_thought(value)) }
		AgentEntryTool { AgentEntry(clone_variant_agent_entry_tool(value)) }
		AgentEntryPlan { AgentEntry(clone_variant_agent_entry_plan(value)) }
		AgentEntrySubagent { AgentEntry(clone_variant_agent_entry_subagent(value)) }
		AgentEntryMessage { AgentEntry(clone_variant_agent_entry_message(value)) }
		AgentEntryPermission { AgentEntry(clone_variant_agent_entry_permission(value)) }
		AgentEntryError { AgentEntry(clone_variant_agent_entry_error(value)) }
	}
}

pub struct AgentProvider implements IClone {
pub mut:
	id                       string
	name                     string
	command                  string
	program                  string
	args                     []string
	additional_args          ?[]string
	default_program          ?string
	default_args             []string
	login_hint               ?string
	command_overridden       bool
	command_editable         bool
	command_read_only_reason ?AgentCommandReadOnlyReason
	installed                bool
	can_sign_in              bool
	can_check_cli_update     bool
	env                      map[string]string
	config                   []AgentConfigOption
	thought_levels           map[string][]AgentConfigOption
	commands                 []AgentCommand
	source                   AgentSource
}

pub enum AgentCommandReadOnlyReason {
	package_runner
	registry
	custom_agent
}

pub struct GhAuthAccount implements IClone {
pub mut:
	login  string
	active bool
}

pub struct CopilotAuthStatus implements IClone {
pub mut:
	authenticated  bool
	login          ?string
	auth_type      ?string
	status_message ?string
	gh_installed   bool
	gh_accounts    []GhAuthAccount
}

pub struct AgentLoginEventOutput implements IClone {
pub mut:
	data string
}

pub struct AgentLoginEventExited implements IClone {
pub mut:
	code ?int
}

pub type AgentLoginEvent = AgentLoginEventOutput | AgentLoginEventExited

pub fn (value &AgentLoginEvent) clone() AgentLoginEvent {
	return match value {
		AgentLoginEventOutput { AgentLoginEvent(clone_variant_agent_login_event_output(value)) }
		AgentLoginEventExited { AgentLoginEvent(clone_variant_agent_login_event_exited(value)) }
	}
}

pub struct AgentSourceBuiltin implements IClone {
}

pub struct AgentSourceCustom implements IClone {
}

pub struct AgentSourceRegistry implements IClone {
pub mut:
	version string
	update  ?string
}

pub type AgentSource = AgentSourceBuiltin | AgentSourceCustom | AgentSourceRegistry

pub fn (value &AgentSource) clone() AgentSource {
	return match value {
		AgentSourceBuiltin { AgentSource(clone_variant_agent_source_builtin(value)) }
		AgentSourceCustom { AgentSource(clone_variant_agent_source_custom(value)) }
		AgentSourceRegistry { AgentSource(clone_variant_agent_source_registry(value)) }
	}
}

pub struct AgentProbe implements IClone {
pub mut:
	provider     string
	name         ?string
	version      ?string
	protocol     string
	capabilities AgentCapabilities
	auth_methods []string
	error        ?string
}

pub struct NewAgentTask implements IClone {
pub mut:
	project_root     ?string
	prompt           AgentPrompt
	provider         string
	config           []AgentConfigChoice
	isolation        Isolation = .local
	base             ?string
	mcp_overrides    map[string]bool
	skill_overrides  map[string]AgentSkillMode
	memory_overrides ?AgentMemoryOverrides
	idle             bool
	ephemeral        bool
}

pub struct AgentChange implements IClone {
pub mut:
	path     string
	rel_path string
	kind     ChangeKind
	added    u32
	removed  u32
	old_path ?string
	repo     ?string
}

pub struct AgentCommit implements IClone {
pub mut:
	id       string
	short_id string
	summary  string
	message  string
	time_ms  f64
	parent   ?string
	files    []AgentChange
}

pub enum AgentChangesView {
	since_start
	group
	last_turn
}

pub struct AgentChanges implements IClone {
pub mut:
	uncommitted []AgentChange
	commits     []AgentCommit
}

pub struct AgentModelCatalog implements IClone {
pub mut:
	provider        string
	config          []AgentConfigOption
	thought_levels  map[string][]AgentConfigOption
	refreshing      bool
	refreshed_at_ms ?f64
	retry_at_ms     ?f64
	error           ?string
}

pub struct AgentEventTask implements IClone {
pub mut:
	task AgentTask
}

pub struct AgentEventRemoved implements IClone {
pub mut:
	id string
}

pub struct AgentEventTruncated implements IClone {
pub mut:
	task   string
	length u32
}

pub struct AgentEventEntry implements IClone {
pub mut:
	task     string
	subagent ?string
	index    u32
	entry    AgentEntry
}

pub struct AgentEventAppend implements IClone {
pub mut:
	task     string
	subagent ?string
	index    u32
	from     u32
	text     string
}

pub struct AgentEventToolOutput implements IClone {
pub mut:
	task     string
	subagent ?string
	index    u32
	from     u32
	text     string
}

pub struct AgentEventLimits implements IClone {
pub mut:
	provider string
	limits   []AgentLimit
}

pub struct AgentEventModelCatalog implements IClone {
pub mut:
	catalog AgentModelCatalog
}

pub struct AgentEventProviders implements IClone {
}

pub struct AgentEventAttention implements IClone {
pub mut:
	task     string
	event_id string
	reason   AgentAttentionReason
}

pub type AgentEvent = AgentEventTask
	| AgentEventRemoved
	| AgentEventTruncated
	| AgentEventEntry
	| AgentEventAppend
	| AgentEventToolOutput
	| AgentEventLimits
	| AgentEventModelCatalog
	| AgentEventProviders
	| AgentEventAttention

pub fn (value &AgentEvent) clone() AgentEvent {
	return match value {
		AgentEventTask { AgentEvent(clone_variant_agent_event_task(value)) }
		AgentEventRemoved { AgentEvent(clone_variant_agent_event_removed(value)) }
		AgentEventTruncated { AgentEvent(clone_variant_agent_event_truncated(value)) }
		AgentEventEntry { AgentEvent(clone_variant_agent_event_entry(value)) }
		AgentEventAppend { AgentEvent(clone_variant_agent_event_append(value)) }
		AgentEventToolOutput { AgentEvent(clone_variant_agent_event_tool_output(value)) }
		AgentEventLimits { AgentEvent(clone_variant_agent_event_limits(value)) }
		AgentEventModelCatalog { AgentEvent(clone_variant_agent_event_model_catalog(value)) }
		AgentEventProviders { AgentEvent(clone_variant_agent_event_providers(value)) }
		AgentEventAttention { AgentEvent(clone_variant_agent_event_attention(value)) }
	}
}

pub enum McpScope {
	user
	workspace
}

pub struct McpKeyValue implements IClone {
pub mut:
	name  string
	value string
}

pub struct McpServer implements IClone {
pub mut:
	id         string
	name       string
	scope      McpScope
	transport  McpTransport
	enabled    bool
	command    ?string
	args       []string
	env        []McpKeyValue
	url        ?string
	headers    []McpKeyValue
	agents     []string
	unapproved bool
}

pub struct McpServerInput implements IClone {
pub mut:
	id        ?string
	name      string
	scope     McpScope
	transport McpTransport
	enabled   bool = true
	command   ?string
	args      []string
	env       []McpKeyValue
	url       ?string
	headers   []McpKeyValue
	agents    []string
}

pub enum AgentMemoryKind {
	instruction
	rule
	auto_note
}

pub enum AgentMemorySource {
	workspace
	claude_workspace
	claude_user
	claude_auto
	github_workspace
	copilot_user
	codex_user
	codex_auto
	cursor_workspace
	gemini_workspace
	gemini_user
	hermes_auto
}

pub enum AgentMemoryOrigin {
	none
	session
	workspace
	user
	trust
}

pub struct AgentMemoryEntry implements IClone {
pub mut:
	id            string
	title         string
	description   string
	kind          AgentMemoryKind
	source        AgentMemorySource
	also_in       []AgentMemorySource
	path          string
	paths         []string
	category      ?string
	approx_tokens u32
	line_count    u32
	byte_len      u64
	modified_ms   ?f64
	writable      bool
	valid         bool
	warnings      []string
}

pub struct AgentMemoryState implements IClone {
pub mut:
	entry  AgentMemoryEntry
	mode   AgentMemoryMode
	agents []string
	origin AgentMemoryOrigin
}

pub struct AgentAutoMemoryStatus implements IClone {
pub mut:
	provider                string
	label                   string
	mode                    AutoMemoryMode
	origin                  AgentMemoryOrigin
	note_count              u32
	rollout_count           u32
	approx_tokens           u32
	storage_path            ?string
	supports_auto_control   bool
	supports_file_exclusion bool
	supports_reset          bool
}

pub struct AgentMemoryCatalog implements IClone {
pub mut:
	entries            []AgentMemoryState
	providers          []AgentAutoMemoryStatus
	auto_memory        AutoMemoryMode
	auto_memory_origin AgentMemoryOrigin
}

pub struct AgentMemoryOverrides implements IClone {
pub mut:
	auto_memory ?AutoMemoryMode
	entries     map[string]AgentMemoryMode
}

pub enum AgentMemoryCreateTarget {
	agents_md
	claude_rule
	copilot_instruction
	cursor_rule
}

pub struct CreateAgentMemoryInput implements IClone {
pub mut:
	scope       McpScope
	target      AgentMemoryCreateTarget
	name        string
	description ?string
	paths       []string
	content     string
}

pub struct PromoteAgentMemoryInput implements IClone {
pub mut:
	source_id     string
	heading       ?string
	remove_source bool
}

pub enum AgentSkillSource {
	workspace
	user
	plugin
	claude_workspace
	claude_user
	github_workspace
	copilot_user
	codex_workspace
	codex_user
	cursor_workspace
	cursor_user
}

pub struct AgentSkill implements IClone {
pub mut:
	name                     string
	description              string
	hint                     ?string
	path                     string
	source                   AgentSkillSource
	also_in                  []AgentSkillSource
	user_invocable           bool = true
	disable_model_invocation bool
	context_fork             bool
	paths                    []string
	valid                    bool
	warnings                 []string
}

pub struct AgentSkillState implements IClone {
pub mut:
	skill  AgentSkill
	mode   AgentSkillMode
	origin AgentSkillOrigin
}

pub enum AgentSkillOrigin {
	none
	session
	workspace
	user
	trust
}

pub struct McpExternalSource implements IClone {
pub mut:
	id              string
	label           string
	path            string
	suggested_scope McpScope
	native_provider ?string
	servers         []McpDiscoveredServer
}

pub struct McpDiscoveredServer implements IClone {
pub mut:
	name        string
	transport   McpTransport
	enabled     bool
	command     ?string
	args        []string
	url         ?string
	env_keys    []string
	header_keys []string
}

pub struct McpImportSelection implements IClone {
pub mut:
	source_id string
	name      string
}

pub struct McpToolSummary implements IClone {
pub mut:
	name        string
	description ?string
}

pub struct McpProbeResult implements IClone {
pub mut:
	ok               bool
	server_name      ?string
	server_version   ?string
	protocol_version ?string
	tools            []McpToolSummary
	duration_ms      u32
	error            ?string
}

pub struct CustomAgentInput implements IClone {
pub mut:
	id      string
	name    string
	command string
	args    []string
	env     map[string]string
}

pub struct AcpImportOutcome implements IClone {
pub mut:
	name   string
	id     string
	saved  bool
	reason string
}

pub struct AgentAcceptOutcome implements IClone {
pub mut:
	accepted []string
	skipped  []AgentAcceptSkipped
}

pub struct AgentAcceptSkipped implements IClone {
pub mut:
	path   string
	reason string
}

pub enum McpTransport {
	stdio
	http
	sse
}

pub struct AgentMcpServer implements IClone {
pub mut:
	transport McpTransport
	enabled   bool = true
	command   ?string
	args      []string
	env       map[string]string
	url       ?string
	headers   map[string]string
	agents    []string
}

pub enum AgentSkillMode {
	auto
	slash_only
	off
}

pub struct AgentSkillPolicy implements IClone {
pub mut:
	mode AgentSkillMode
}

pub enum AgentMemoryMode {
	auto
	always
	off
}

pub enum AutoMemoryMode {
	inherit
	read_write
	read_only
	off
}

pub struct AgentMemoryEntryPolicy implements IClone {
pub mut:
	mode   AgentMemoryMode
	agents []string
}

pub struct AgentProviderMemoryPolicy implements IClone {
pub mut:
	auto_memory AutoMemoryMode
}

pub struct AgentMemorySettings implements IClone {
pub mut:
	auto_memory AutoMemoryMode
	providers   map[string]AgentProviderMemoryPolicy
	entries     map[string]AgentMemoryEntryPolicy
}

pub enum NewTaskApprovals {
	bypass
	ask
}

pub enum NetworkRetryWindow {
	off
	minutes15
	hour1
	hours4
	hours24
}

pub enum ResumeInterruptedPolicy {
	ask
	restart
	window
	off
}

pub enum ChangeKind {
	added
	modified
	deleted
	renamed
	copied
	untracked
	conflicted
}

// Explicit variant types make IClone dispatch independent of sum narrowing.
fn clone_variant_agent_entry_user(value &AgentEntryUser) AgentEntryUser { return value.clone() }

fn clone_variant_agent_entry_agent(value &AgentEntryAgent) AgentEntryAgent { return value.clone() }

fn clone_variant_agent_entry_question(value &AgentEntryQuestion) AgentEntryQuestion {
	return value.clone()
}

fn clone_variant_agent_entry_thought(value &AgentEntryThought) AgentEntryThought {
	return value.clone()
}

fn clone_variant_agent_entry_tool(value &AgentEntryTool) AgentEntryTool { return value.clone() }

fn clone_variant_agent_entry_plan(value &AgentEntryPlan) AgentEntryPlan { return value.clone() }

fn clone_variant_agent_entry_subagent(value &AgentEntrySubagent) AgentEntrySubagent {
	return value.clone()
}

fn clone_variant_agent_entry_message(value &AgentEntryMessage) AgentEntryMessage {
	return value.clone()
}

fn clone_variant_agent_entry_permission(value &AgentEntryPermission) AgentEntryPermission {
	return value.clone()
}

fn clone_variant_agent_entry_error(value &AgentEntryError) AgentEntryError { return value.clone() }

fn clone_variant_agent_login_event_output(value &AgentLoginEventOutput) AgentLoginEventOutput {
	return value.clone()
}

fn clone_variant_agent_login_event_exited(value &AgentLoginEventExited) AgentLoginEventExited {
	return value.clone()
}

fn clone_variant_agent_source_builtin(value &AgentSourceBuiltin) AgentSourceBuiltin {
	return value.clone()
}

fn clone_variant_agent_source_custom(value &AgentSourceCustom) AgentSourceCustom {
	return value.clone()
}

fn clone_variant_agent_source_registry(value &AgentSourceRegistry) AgentSourceRegistry {
	return value.clone()
}

fn clone_variant_agent_event_task(value &AgentEventTask) AgentEventTask { return value.clone() }

fn clone_variant_agent_event_removed(value &AgentEventRemoved) AgentEventRemoved {
	return value.clone()
}

fn clone_variant_agent_event_truncated(value &AgentEventTruncated) AgentEventTruncated {
	return value.clone()
}

fn clone_variant_agent_event_entry(value &AgentEventEntry) AgentEventEntry { return value.clone() }

fn clone_variant_agent_event_append(value &AgentEventAppend) AgentEventAppend {
	return value.clone()
}

fn clone_variant_agent_event_tool_output(value &AgentEventToolOutput) AgentEventToolOutput {
	return value.clone()
}

fn clone_variant_agent_event_limits(value &AgentEventLimits) AgentEventLimits {
	return value.clone()
}

fn clone_variant_agent_event_model_catalog(value &AgentEventModelCatalog) AgentEventModelCatalog {
	return value.clone()
}

fn clone_variant_agent_event_providers(value &AgentEventProviders) AgentEventProviders {
	return value.clone()
}

fn clone_variant_agent_event_attention(value &AgentEventAttention) AgentEventAttention {
	return value.clone()
}
