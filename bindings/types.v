// Translated from l0ng-ai/openidea src/bindings.ts at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Modified for native V; regenerate with npm run generate. Do not hand-edit.
// Copyright 2026 OpenIDEA contributors. Apache-2.0; see LICENSE and NOTICE.
// Translated from OpenIDEA src/bindings.ts; regenerate with scripts/generate_bindings.cjs.
// Modified from the original TypeScript: native V types and owned JSON codecs.
module bindings

import json2

// /* Types */
pub type AbortState = AbortStateInterrupted
	| AbortStateStopped
	| AbortStateStuck
	| AbortStateCancelled
	| AbortStateFinished

// /**  What importing one entry of a JetBrains `acp.json` file did. */
pub struct AcpImportOutcome {
pub:
	// /**  The `agent_servers` key the entry was imported from. */
	name string
	// /**  The id its agent file would get (also when skipped). */
	id    string
	saved bool
	// /**  Why the entry was skipped; empty when it was saved. */
	reason OptionalString
}

pub struct ActionPerformed {
pub:
	action   string
	title    string
	source   ActionSource
	shortcut NullableString
}

// /**  How the user started an action. */
pub enum ActionSource {
	keyboard
	menu
	toolbar
	context_menu
	search
	other
}

// /**  Tools › Actions on Save (Reformat code is `editor.formatOnSave`). */
pub struct ActionsOnSaveSettings {
pub:
	optimize_imports OptionalBool
	// /**  Run code cleanup (`source.fixAll`). */
	cleanup OptionalBool
}

pub struct ActiveTheme {
pub:
	plugin_id string
	theme     ThemeDef
}

// /**  What accepting a worktree task's changes copied into the local checkout. */
pub struct AgentAcceptOutcome {
pub:
	// /**  Relative paths copied into the checkout (uncommitted), including ones already identical. */
	accepted []string
	// /**  Files left alone because the checkout has its own edits to them. */
	skipped []AgentAcceptSkipped
}

// /**  A file accept left alone, with why. */
pub struct AgentAcceptSkipped {
pub:
	path   string
	reason string
}

// /**  Why a task needs the user's attention (native / in-app notify). */
pub enum AgentAttentionReason {
	finished
	input
	failed
}

// /**  Live auto-memory status and capability summary for one agent family. */
pub type AgentAutoMemoryStatus = AgentAutoMemoryStatusSerialize | AgentAutoMemoryStatusDeserialize

// /**  Live auto-memory status and capability summary for one agent family. */
pub struct AgentAutoMemoryStatusDeserialize {
pub:
	provider                string
	label                   string
	mode                    AutoMemoryMode
	origin                  AgentMemoryOrigin
	note_count              f64
	rollout_count           f64
	approx_tokens           f64
	storage_path            OptionalNullableString
	supports_auto_control   bool
	supports_file_exclusion bool
	supports_reset          bool
}

// /**  Live auto-memory status and capability summary for one agent family. */
pub struct AgentAutoMemoryStatusSerialize {
pub:
	provider                string
	label                   string
	mode                    AutoMemoryMode
	origin                  AgentMemoryOrigin
	note_count              f64
	rollout_count           f64
	approx_tokens           f64
	storage_path            OptionalNullableString
	supports_auto_control   bool
	supports_file_exclusion bool
	supports_reset          bool
}

// /**  A task the agent runs in the background while the conversation goes on. */
pub struct AgentBackgroundTask {
pub:
	id string
	// /**  What it is, as the agent names it (`local_bash`, `local_agent`, `monitor`…). */
	kind        string
	description string
	// /**  When the client first saw it (ms since the epoch). */
	started_ms NullableF64
}

// /**
//  *  What a task's agent can do beyond a plain conversation, as it reported when its
//  *  session started.
//  */
pub struct AgentCapabilities {
pub:
	// /**  Images in messages. */
	images OptionalBool
	// /**  The conversation can be copied into a new task (`session/fork`). */
	fork OptionalBool
	// /**  Its latest turns can be dropped. */
	rollback OptionalBool
	// /**  A message can join the running turn instead of waiting for it. */
	steer OptionalBool
	// /**  It reports its background tasks and stops them one by one. */
	background_tasks OptionalBool
	// /**  The connected agent can report a breakdown of its context window. */
	context_usage OptionalBool
}

// /**
//  *  A file the task changed: against [`AgentTask::base_commit`], or against `HEAD` in the
//  *  grouped view.
//  */
pub struct AgentChange {
pub:
	path     IpcPath
	rel_path string
	kind     ChangeKind
	added    f64
	removed  f64
	// /**  Path before a rename; the left side of its diff reads this path. */
	old_path NullableString
	// /**  The repository the file is in, when the task's project holds nested repositories. */
	repo NullableString
}

// /**  A task's uncommitted files and the commits made since it started. */
pub struct AgentChanges {
pub:
	// /**  Files changed against `HEAD`, less those changed before the task started and untouched since. */
	uncommitted []AgentChange
	// /**
	// 	 *  Commits from the task's start (exclusive) to `HEAD` (inclusive), newest first. Empty
	// 	 *  for tasks working in the project's own checkout.
	// 	 */
	commits []AgentCommit
}

// /**  Which comparison a rollback of the task's changes uses. */
pub enum AgentChangesView {
	since_start
	group
	last_turn
}

pub struct AgentCliOffer {
pub:
	current string
	latest  string
	prefix  string
}

pub type AgentCliUpdateResult = AgentCliUpdateResultAvailable
	| AgentCliUpdateResultPermission
	| AgentCliUpdateResultCurrent
	| AgentCliUpdateResultChannel
	| AgentCliUpdateResultUpdated
	| AgentCliUpdateResultUnmanaged
	| AgentCliUpdateResultError

pub struct AgentCommand {
pub:
	// /**  Without the leading `/`. */
	name        string
	description string
	// /**  What to type after the command, when it takes input. */
	hint   NullableString
	source OptionalAgentCommandSource
	// /**  Fixed subcommand/argument choices advertised by the agent (e.g. `list`, `info` for `/skills`). */
	choices OptionalArrayAgentCommandChoice
}

pub struct AgentCommandChoice {
pub:
	name        string
	description OptionalString
}

// /**  Why the executable cannot be changed in built-in agent settings. */
pub enum AgentCommandReadOnlyReason {
	package_runner
	registry
	custom_agent
}

pub enum AgentCommandSource {
	command
	skill
}

// /**  A commit made while the task ran, with the files it changed against its first parent. */
pub struct AgentCommit {
pub:
	id       string
	short_id string
	summary  string
	message  string
	time_ms  NullableF64
	// /**  First parent, or `None` for a root commit. */
	parent NullableString
	files  []AgentChange
}

// /**  A setting chosen for a new task, by [`AgentConfigOption::id`]. */
pub struct AgentConfigChoice {
pub:
	id    string
	value string
}

// /**  A session setting: an ACP select config option, or the older `modes` / `models`. */
pub struct AgentConfigOption {
pub:
	id          string
	name        string
	description NullableString
	// /**  ACP category: `model`, `mode`, `thought_level`, or agent-specific. */
	category NullableString
	current  NullableString
	// /**  Initial default value reported by the agent, preserved across session updates for Reset. */
	default_value OptionalNullableString
	values        []AgentConfigValue
	via           AgentConfigVia
}

// /**  One value of a select-type session setting. */
pub struct AgentConfigValue {
pub:
	value       string
	name        string
	description NullableString
	// /**  Relative cost category from ACP `_meta` (`copilotPriceCategory`, e.g. `low`, `medium`, `high`, `very_high`). */
	cost_category OptionalNullableString
	// /**  Usage multiplier from ACP `_meta` (`copilotUsage`, e.g. `1x`, `0x`, `3x`). */
	usage_multiplier OptionalNullableString
	// /**  Detailed per-tier token pricing from `_meta.pricing` when available. */
	pricing OptionalNullableAgentModelPricing
}

// /**  How a setting is changed. */
pub enum AgentConfigVia {
	option
	mode
	model
}

pub struct AgentContextCategory {
pub:
	name   string
	tokens f64
	kind   NullableString
	// /**  Visual section group (e.g. `"System"`, `"User Context"`). */
	group OptionalNullableString
}

pub struct AgentContextUsage {
pub:
	categories              []AgentContextCategory
	total_tokens            f64
	max_tokens              f64
	model                   string
	is_auto_compact_enabled NullableBool
	auto_compact_threshold  NullableF64
	// /**  Tokens reserved for model response / output buffer, when the agent reports it. */
	reserved_tokens OptionalNullableF64
}

pub struct AgentCost {
pub:
	amount NullableF64
	// /**  ISO 4217 code (e.g. `USD`), or `"credits"` for AI-credit billing. */
	currency string
}

// /**  One item of a task's conversation. */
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

// /**  Streamed to the window that subscribed (`AgentManager::subscribe_as`). */
pub type AgentEvent = AgentEventSerialize | AgentEventDeserialize

// /**  Streamed to the window that subscribed (`AgentManager::subscribe_as`). */
pub type AgentEventDeserialize = AgentEventDeserializeTask
	| AgentEventDeserializeRemoved
	| AgentEventDeserializeTruncated
	| AgentEventDeserializeEntry
	| AgentEventDeserializeAppend
	| AgentEventDeserializeToolOutput
	| AgentEventDeserializeLimits
	| AgentEventDeserializeModelCatalog
	| AgentEventDeserializeProviders
	| AgentEventDeserializeAttention

// /**  Streamed to the window that subscribed (`AgentManager::subscribe_as`). */
pub type AgentEventSerialize = AgentEventSerializeTask
	| AgentEventSerializeRemoved
	| AgentEventSerializeTruncated
	| AgentEventSerializeEntry
	| AgentEventSerializeAppend
	| AgentEventSerializeToolOutput
	| AgentEventSerializeLimits
	| AgentEventSerializeModelCatalog
	| AgentEventSerializeProviders
	| AgentEventSerializeAttention

// /**  A form the agent asks the user to fill in (ACP `elicitation/create`, form mode). */
pub struct AgentForm {
pub:
	fields []AgentFormField
}

pub struct AgentFormField {
pub:
	// /**  The property name the answer is keyed by. */
	name        string
	title       string
	description OptionalString
	required    OptionalBool
	kind        AgentFormFieldKind
	// /**  The choices of a `choice` or `choices` field. */
	options OptionalArrayAgentFormOption
	// /**  The initial answer: option values, a text, a number, or `true` / `false`. */
	default OptionalArrayString
	// /**  Bounds: the number of a `number` / `integer`, the length of a `text`, the count of `choices`. */
	min OptionalNullableF64
	max OptionalNullableF64
}

pub enum AgentFormFieldKind {
	text
	number
	integer
	boolean
	choice
	choices
}

pub struct AgentFormOption {
pub:
	value       string
	label       string
	description OptionalString
}

pub struct AgentImage {
pub:
	mime_type string
	// /**  Base64, without a `data:` prefix. */
	data string
	name NullableString
}

// /**  Recovery metadata recorded when an active turn was interrupted before finishing. */
pub type AgentInterrupted = AgentInterruptedSerialize | AgentInterruptedDeserialize

// /**  Recovery metadata recorded when an active turn was interrupted before finishing. */
pub struct AgentInterruptedDeserialize {
pub:
	reason                InterruptionReason
	at_ms                 NullableF64
	was_waiting_for_input OptionalBool
	approval_mode         OptionalNullableString
	auto_resume_once      OptionalBool
}

// /**  Recovery metadata recorded when an active turn was interrupted before finishing. */
pub struct AgentInterruptedSerialize {
pub:
	reason                InterruptionReason
	at_ms                 NullableF64
	was_waiting_for_input OptionalBool
	approval_mode         OptionalNullableString
	auto_resume_once      OptionalBool
}

// /**  One usage-limit window of an agent's account. */
pub struct AgentLimit {
pub:
	// /**  The window as the agent names it: `five_hour`, `seven_day`, `seven_day_opus`… */
	window string
	// /**  Share of the window used, 0–100. */
	used_percent NullableF64
	// /**  When the window resets (ms since the epoch), if the agent said. */
	resets_ms NullableF64
}

// /**  Output and completion of an interactive sign-in PTY started by the IDE. */
pub type AgentLoginEvent = AgentLoginEventOutput | AgentLoginEventExited

// /**  An MCP server passed to coding agents in `session/new`, `session/load` and `session/fork`. */
pub type AgentMcpServer = AgentMcpServerSerialize | AgentMcpServerDeserialize

// /**  An MCP server passed to coding agents in `session/new`, `session/load` and `session/fork`. */
pub struct AgentMcpServerDeserialize {
pub:
	transport OptionalMcpTransport
	enabled   OptionalBool
	command   OptionalNullableString
	args      OptionalArrayString
	env       OptionalMapString
	url       OptionalNullableString
	headers   OptionalMapString
	// /**
	// 	 *  Agent provider ids this server is enabled for (e.g. `["claude", "codex"]`);
	// 	 *  empty means enabled for all agents.
	// 	 */
	agents OptionalArrayString
}

// /**  An MCP server passed to coding agents in `session/new`, `session/load` and `session/fork`. */
pub struct AgentMcpServerSerialize {
pub:
	transport McpTransport
	enabled   bool
	command   OptionalNullableString
	args      OptionalArrayString
	env       OptionalMapString
	url       OptionalNullableString
	headers   OptionalMapString
	// /**
	// 	 *  Agent provider ids this server is enabled for (e.g. `["claude", "codex"]`);
	// 	 *  empty means enabled for all agents.
	// 	 */
	agents OptionalArrayString
}

// /**  Full catalog returned to Settings › Agents › Memory and the Composer `MemoryPicker`. */
pub type AgentMemoryCatalog = AgentMemoryCatalogSerialize | AgentMemoryCatalogDeserialize

// /**  Full catalog returned to Settings › Agents › Memory and the Composer `MemoryPicker`. */
pub struct AgentMemoryCatalogDeserialize {
pub:
	entries            []AgentMemoryStateDeserialize
	providers          []AgentAutoMemoryStatusDeserialize
	auto_memory        AutoMemoryMode
	auto_memory_origin AgentMemoryOrigin
}

// /**  Full catalog returned to Settings › Agents › Memory and the Composer `MemoryPicker`. */
pub struct AgentMemoryCatalogSerialize {
pub:
	entries            []AgentMemoryStateSerialize
	providers          []AgentAutoMemoryStatusSerialize
	auto_memory        AutoMemoryMode
	auto_memory_origin AgentMemoryOrigin
}

// /**  Target format when creating a new memory or instruction file from Settings › Agents › Memory. */
pub enum AgentMemoryCreateTarget {
	agents_md
	claude_rule
	copilot_instruction
	cursor_rule
}

// /**  One discovered instruction file, rule file, or learned auto-memory note. */
pub type AgentMemoryEntry = AgentMemoryEntrySerialize | AgentMemoryEntryDeserialize

// /**  One memory or instruction entry's policy in Settings › Agents › Memory. */
pub type AgentMemoryEntryPolicy = AgentMemoryEntryPolicySerialize
	| AgentMemoryEntryPolicyDeserialize

// /**  One memory or instruction entry's policy in Settings › Agents › Memory. */
pub struct AgentMemoryEntryPolicyDeserialize {
pub:
	mode OptionalAgentMemoryMode
	// /**  Agent provider ids this entry applies to; empty means all agents. */
	agents OptionalArrayString
}

// /**  One memory or instruction entry's policy in Settings › Agents › Memory. */
pub struct AgentMemoryEntryPolicySerialize {
pub:
	mode AgentMemoryMode
	// /**  Agent provider ids this entry applies to; empty means all agents. */
	agents OptionalArrayString
}

// /**  One discovered instruction file, rule file, or learned auto-memory note. */
pub struct AgentMemoryEntryDeserialize {
pub:
	// /**  Stable identifier (`"<source>::<rel_key>"`). */
	id          string
	title       string
	description string
	kind        AgentMemoryKind
	source      AgentMemorySource
	// /**  Secondary sources whose symlink or `@AGENTS.md` import resolved to this same canonical file. */
	also_in OptionalArrayAgentMemorySource
	// /**  Canonical file path on disk. */
	path IpcPath
	// /**  Normalized path-scoping globs (`paths:` in Claude, `applyTo:` in Copilot, `globs:` in Cursor). */
	paths OptionalArrayString
	// /**  Optional memory category (`user`, `feedback`, `project`, `reference`, `profile`). */
	category OptionalNullableString
	// /**  Approximate prompt token cost (~4 chars/token). */
	approx_tokens f64
	line_count    f64
	byte_len      f64
	modified_ms   OptionalNullableF64
	// /**  True when OpenIDEA allows deleting or promoting-and-removing this file (auto-memory notes). */
	writable bool
	valid    bool
	warnings OptionalArrayString
}

// /**  One discovered instruction file, rule file, or learned auto-memory note. */
pub struct AgentMemoryEntrySerialize {
pub:
	// /**  Stable identifier (`"<source>::<rel_key>"`). */
	id          string
	title       string
	description string
	kind        AgentMemoryKind
	source      AgentMemorySource
	// /**  Secondary sources whose symlink or `@AGENTS.md` import resolved to this same canonical file. */
	also_in OptionalArrayAgentMemorySource
	// /**  Canonical file path on disk. */
	path IpcPath
	// /**  Normalized path-scoping globs (`paths:` in Claude, `applyTo:` in Copilot, `globs:` in Cursor). */
	paths OptionalArrayString
	// /**  Optional memory category (`user`, `feedback`, `project`, `reference`, `profile`). */
	category OptionalNullableString
	// /**  Approximate prompt token cost (~4 chars/token). */
	approx_tokens f64
	line_count    f64
	byte_len      f64
	modified_ms   OptionalNullableF64
	// /**  True when OpenIDEA allows deleting or promoting-and-removing this file (auto-memory notes). */
	writable bool
	valid    bool
	warnings OptionalArrayString
}

// /**  Kind of discovered agent memory entry. */
pub enum AgentMemoryKind {
	instruction
	rule
	auto_note
}

// /**  How an agent instruction, rule, or memory entry may load (`[agents.memory.entries.<id>] mode = …`). */
pub enum AgentMemoryMode {
	auto
	always
	off
}

// /**  Which layer decided an [`AgentMemoryState::mode`] or [`AutoMemoryMode`]. */
pub enum AgentMemoryOrigin {
	field_none
	session
	workspace
	user
	trust
}

// /**  Per-session memory overrides stored on an [`AgentTask`]. */
pub type AgentMemoryOverrides = AgentMemoryOverridesSerialize | AgentMemoryOverridesDeserialize

// /**  Per-session memory overrides stored on an [`AgentTask`]. */
pub struct AgentMemoryOverridesDeserialize {
pub:
	auto_memory OptionalNullableAutoMemoryMode
	entries     OptionalMapAgentMemoryMode
}

// /**  Per-session memory overrides stored on an [`AgentTask`]. */
pub struct AgentMemoryOverridesSerialize {
pub:
	auto_memory OptionalNullableAutoMemoryMode
	entries     OptionalMapAgentMemoryMode
}

// /**  Agent memory settings (`[agents.memory]`). */
pub type AgentMemorySettings = AgentMemorySettingsSerialize | AgentMemorySettingsDeserialize

// /**  Agent memory settings (`[agents.memory]`). */
pub struct AgentMemorySettingsDeserialize {
pub:
	// /**  Default cross-session auto-memory policy across agents. */
	auto_memory OptionalAutoMemoryMode
	// /**  Optional per-provider auto-memory overrides (`[agents.memory.providers.<provider>]`). */
	providers OptionalMapAgentProviderMemoryPolicyDeserialize
	// /**  Per-entry modes (`[agents.memory.entries.<id>]`). */
	entries OptionalMapAgentMemoryEntryPolicyDeserialize
}

// /**  Agent memory settings (`[agents.memory]`). */
pub struct AgentMemorySettingsSerialize {
pub:
	// /**  Default cross-session auto-memory policy across agents. */
	auto_memory AutoMemoryMode
	// /**  Optional per-provider auto-memory overrides (`[agents.memory.providers.<provider>]`). */
	providers OptionalMapAgentProviderMemoryPolicySerialize
	// /**  Per-entry modes (`[agents.memory.entries.<id>]`). */
	entries OptionalMapAgentMemoryEntryPolicySerialize
}

// /**  Which workspace, user, or CLI store a memory entry was discovered in. */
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

// /**  A discovered memory entry paired with its resolved [`AgentMemoryMode`] and origin. */
pub type AgentMemoryState = AgentMemoryStateSerialize | AgentMemoryStateDeserialize

// /**  A discovered memory entry paired with its resolved [`AgentMemoryMode`] and origin. */
pub struct AgentMemoryStateDeserialize {
pub:
	entry AgentMemoryEntryDeserialize
	mode  AgentMemoryMode
	// /**  Optional provider filter from `[agents.memory.entries.<id>]`; empty means all agents. */
	agents OptionalArrayString
	origin AgentMemoryOrigin
}

// /**  A discovered memory entry paired with its resolved [`AgentMemoryMode`] and origin. */
pub struct AgentMemoryStateSerialize {
pub:
	entry AgentMemoryEntrySerialize
	mode  AgentMemoryMode
	// /**  Optional provider filter from `[agents.memory.entries.<id>]`; empty means all agents. */
	agents OptionalArrayString
	origin AgentMemoryOrigin
}

// /**  Authoritative choices for new tasks, independent of any running session's settings. */
pub struct AgentModelCatalog {
pub:
	provider        string
	config          []AgentConfigOption
	thought_levels  map[string][]AgentConfigOption
	refreshing      bool
	refreshed_at_ms NullableF64
	retry_at_ms     NullableF64
	error           NullableString
}

// /**  Pricing and context-tier metadata attached to a model [`AgentConfigValue`]. */
pub struct AgentModelPricing {
pub:
	// /**  `"low"`, `"medium"`, `"high"`, or `"very_high"`. */
	cost_tier OptionalNullableString
	// /**  Request-based billing multiplier (e.g. `1.0`, `0.33`, `3.0`), when applicable. */
	multiplier OptionalNullableF64
	// /**  Token pricing keyed by context tier (`"default"`, `"long_context"`). */
	tiers OptionalMapAgentTokenPricing
}

pub struct AgentPermissionOption {
pub:
	id   string
	name string
	// /**  `allow_once`, `allow_always`, `reject_once` or `reject_always`. */
	kind string
}

pub struct AgentPlanItem {
pub:
	content string
	// /**  `pending`, `in_progress` or `completed`. */
	status string
}

// /**
//  *  What an agent says about itself when it starts (`initialize` only: no session, so no
//  *  MCP servers, hooks or sign-in run).
//  */
pub struct AgentProbe {
pub:
	provider string
	// /**  The agent's own name and version, when it reports them. */
	name    NullableString
	version NullableString
	// /**  How it is driven: `ACP v1`, `ACP v2` or `native`. */
	protocol     string
	capabilities AgentCapabilities
	// /**  Ways to sign in it offers. */
	auth_methods []string
	// /**  Why it could not be started. */
	error NullableString
}

// /**  A message to the agent: text, plus files to look at and images. */
pub struct AgentPrompt {
pub:
	text   string
	files  []IpcPath
	images []AgentImage
}

pub type AgentProvider = AgentProviderSerialize | AgentProviderDeserialize

// /**  Per-provider auto-memory policy (`[agents.memory.providers.<id>]`). */
pub type AgentProviderMemoryPolicy = AgentProviderMemoryPolicySerialize
	| AgentProviderMemoryPolicyDeserialize

// /**  Per-provider auto-memory policy (`[agents.memory.providers.<id>]`). */
pub struct AgentProviderMemoryPolicyDeserialize {
pub:
	auto_memory OptionalAutoMemoryMode
}

// /**  Per-provider auto-memory policy (`[agents.memory.providers.<id>]`). */
pub struct AgentProviderMemoryPolicySerialize {
pub:
	auto_memory AutoMemoryMode
}

pub struct AgentProviderDeserialize {
pub:
	id   string
	name string
	// /**  The command line that starts its ACP server. */
	command string
	// /**  Executable and arguments actually launched, without flattening paths containing spaces. */
	program string
	args    []string
	// /**  Settings-managed suffix of `args`; absent for launches that cannot be edited. */
	additional_args          OptionalNullableArrayString
	default_program          NullableString
	default_args             []string
	login_hint               NullableString
	command_overridden       bool
	command_editable         bool
	command_read_only_reason NullableAgentCommandReadOnlyReason
	// /**  Whether the command was found (on `PATH`). */
	installed bool
	// /**  Whether OpenIDEA can run this agent's sign-in flow directly in an embedded terminal. */
	can_sign_in OptionalBool
	// /**  The built-in command can be owned by a global npm package. */
	can_check_cli_update OptionalBool
	// /**  Environment variables it starts with (from its agent file). */
	env map[string]string
	// /**  Settings (models, modes…) the agent offered last time it ran; empty before its first session. */
	config []AgentConfigOption
	// /**  Thinking-level options by model value; absent models have not reported their levels. */
	thought_levels OptionalMapArrayAgentConfigOption
	// /**  Slash commands it offered last time. */
	commands []AgentCommand
	source   AgentSource
}

pub struct AgentProviderSerialize {
pub:
	id   string
	name string
	// /**  The command line that starts its ACP server. */
	command string
	// /**  Executable and arguments actually launched, without flattening paths containing spaces. */
	program string
	args    []string
	// /**  Settings-managed suffix of `args`; absent for launches that cannot be edited. */
	additional_args          OptionalNullableArrayString
	default_program          NullableString
	default_args             []string
	login_hint               NullableString
	command_overridden       bool
	command_editable         bool
	command_read_only_reason NullableAgentCommandReadOnlyReason
	// /**  Whether the command was found (on `PATH`). */
	installed bool
	// /**  Whether OpenIDEA can run this agent's sign-in flow directly in an embedded terminal. */
	can_sign_in bool
	// /**  The built-in command can be owned by a global npm package. */
	can_check_cli_update bool
	// /**  Environment variables it starts with (from its agent file). */
	env map[string]string
	// /**  Settings (models, modes…) the agent offered last time it ran; empty before its first session. */
	config []AgentConfigOption
	// /**  Thinking-level options by model value; absent models have not reported their levels. */
	thought_levels map[string][]AgentConfigOption
	// /**  Slash commands it offered last time. */
	commands []AgentCommand
	source   AgentSource
}

// /**  A question the agent asks with `AskUserQuestion`, answered by picking options or typing. */
pub struct AgentQuestion {
pub:
	// /**  Stable answer identity when the provider supplies question ids. */
	answer_key   OptionalNullableString
	header       OptionalString
	question     string
	multi_select OptionalBool
	options      []AgentQuestionOption
}

pub struct AgentQuestionOption {
pub:
	label       string
	description OptionalString
	preview     OptionalNullableString
}

pub struct AgentQueued {
pub:
	id     string
	prompt AgentPrompt
}

// /**  Summary returned when reconciling interrupted tasks for a connected project window. */
pub struct AgentRecoveryReport {
pub:
	// /**  Unique identifier of this `AgentManager` process incarnation. */
	instance_id string
	// /**  `true` on the first reconciliation of this `AgentManager` incarnation. */
	first_reconcile bool
	// /**  Task IDs automatically resumed during this reconciliation. */
	auto_resumed []string
	// /**  Task IDs remaining in `Interrupted` (`Ask to resume`). */
	interrupted []string
}

pub struct AgentRegistry {
pub:
	agents []RegistryAgent
	// /**  Set when the registry could not be reached and the copy saved earlier is shown. */
	warning NullableString
}

// /**  An API request the agent is about to retry. */
pub type AgentRetry = AgentRetrySerialize | AgentRetryDeserialize

// /**  An API request the agent is about to retry. */
pub struct AgentRetryDeserialize {
pub:
	attempt     f64
	max_retries NullableF64
	// /**  When the next attempt starts (ms since the epoch). */
	retry_at_ms NullableF64
	error       NullableString
	// /**  Set when OpenIDEA holds an active turn in `Waiting for network` until `deadline_ms`. */
	deadline_ms OptionalNullableF64
}

// /**  An API request the agent is about to retry. */
pub struct AgentRetrySerialize {
pub:
	attempt     f64
	max_retries NullableF64
	// /**  When the next attempt starts (ms since the epoch). */
	retry_at_ms NullableF64
	error       NullableString
	// /**  Set when OpenIDEA holds an active turn in `Waiting for network` until `deadline_ms`. */
	deadline_ms OptionalNullableF64
}

// /**  Tools › Agents: Command Execution Policy (whitelist and blacklist patterns). */
pub struct AgentSecuritySettings {
pub:
	// /**  Commands or patterns (`git status*`, `pwd`) automatically approved without prompting. */
	allowed_commands OptionalArrayString
	// /**  Commands or patterns (`rm -rf *`, `mkfs*`) automatically rejected. */
	blocked_commands OptionalArrayString
}

pub struct AgentSessionStats {
pub:
	// /**  The last turn's tokens (`session/prompt` result `usage`). */
	tokens OptionalNullableAgentTokens
	// /**  How many times the agent compressed the conversation (Hermes `compressionDepth`). */
	compressions OptionalF64
}

// /**  Settings › Agents: what the conversation shows and how messages are sent. */
pub type AgentSettings = AgentSettingsSerialize | AgentSettingsDeserialize

// /**  Settings › Agents: what the conversation shows and how messages are sent. */
pub struct AgentSettingsDeserialize {
pub:
	// /**  Context window use. */
	show_context_usage OptionalBool
	// /**  Time the agent spent on the task. */
	show_work_time OptionalBool
	// /**  The account's usage-limit windows (Claude's 5-hour and weekly limits). */
	show_usage_limits OptionalBool
	// /**  What the session has cost so far, as the agent reports it. */
	show_cost OptionalBool
	// /**  Streaming text is revealed at a steady pace rather than chunk by chunk. */
	smooth_text OptionalBool
	// /**  Conversations and the composer expand to the full width of the pane instead of staying in a centred column. */
	fit_window_width OptionalBool
	// /**  Chat text follows the interface font (Appearance › Use custom font). */
	chat_use_ui_font OptionalBool
	// /**  Chat text family when it does not follow the interface font. */
	chat_font_family OptionalString
	// /**  Covers characters the chat font lacks. */
	chat_font_fallback OptionalString
	chat_font_size     OptionalF64
	// /**  Code in chat follows the built-in code font. */
	code_use_default_font OptionalBool
	// /**  Code family when it does not follow the built-in code font. */
	code_font_family OptionalString
	// /**  Covers characters the code font lacks. */
	code_font_fallback OptionalString
	code_font_size     OptionalF64
	thinking           OptionalThinkingDisplay
	tool_calls         OptionalToolCallDisplay
	// /**  A tool call's output (a command's, a diff) is shown without opening it. */
	expand_tool_output OptionalBool
	send_with          OptionalSendKey
	// /**
	// 	 *  What sending does while the agent works: queue the message for after the turn, or
	// 	 *  send it into the turn.
	// 	 */
	while_running OptionalWhileRunning
	// /**
	// 	 *  Whether new tasks start in the agent's mode that approves everything (Claude Code's
	// 	 *  bypass permissions, Codex's full access) or in one that asks. User settings only.
	// 	 */
	new_task_approvals OptionalNewTaskApprovals
	// /**
	// 	 *  How long an in-flight turn hit by a transient network outage waits and probes for
	// 	 *  connectivity before degrading to a manual Resume prompt.
	// 	 */
	network_retry_window OptionalNetworkRetryWindow
	// /**
	// 	 *  What opening a project does with tasks interrupted when OpenIDEA closed or restarted.
	// 	 *  User settings only.
	// 	 */
	resume_interrupted OptionalResumeInterruptedPolicy
	// /**
	// 	 *  Warn before closing a local window whose project still has running agent tasks.
	// 	 *  User settings only.
	// 	 */
	confirm_terminate_on_close OptionalBool
	// /**  Settings new tasks of an agent start with: agent id → option id → value. */
	defaults OptionalMapMapString
	// /**
	// 	 *  MCP servers passed to coding agents in `session/new`, `session/load` and `session/fork`,
	// 	 *  keyed by server name (`[agents.mcpServers.<name>]`).
	// 	 */
	mcp_servers OptionalMapAgentMcpServerDeserialize
	// /**
	// 	 *  How agent skills may run, keyed by skill name (`[agents.skills.<name>]`); `SKILL.md`
	// 	 *  files on disk are never modified.
	// 	 */
	skills OptionalMapAgentSkillPolicyDeserialize
	// /**
	// 	 *  Agent memory policies (`[agents.memory]`): cross-session auto-memory mode, built-in
	// 	 *  MCP memory bridge, and per-entry modes; tracked files on disk are never modified.
	// 	 */
	memory OptionalAgentMemorySettingsDeserialize
}

// /**  Settings › Agents: what the conversation shows and how messages are sent. */
pub struct AgentSettingsSerialize {
pub:
	// /**  Context window use. */
	show_context_usage bool
	// /**  Time the agent spent on the task. */
	show_work_time bool
	// /**  The account's usage-limit windows (Claude's 5-hour and weekly limits). */
	show_usage_limits bool
	// /**  What the session has cost so far, as the agent reports it. */
	show_cost bool
	// /**  Streaming text is revealed at a steady pace rather than chunk by chunk. */
	smooth_text bool
	// /**  Conversations and the composer expand to the full width of the pane instead of staying in a centred column. */
	fit_window_width bool
	// /**  Chat text follows the interface font (Appearance › Use custom font). */
	chat_use_ui_font bool
	// /**  Chat text family when it does not follow the interface font. */
	chat_font_family string
	// /**  Covers characters the chat font lacks. */
	chat_font_fallback string
	chat_font_size     f64
	// /**  Code in chat follows the built-in code font. */
	code_use_default_font bool
	// /**  Code family when it does not follow the built-in code font. */
	code_font_family string
	// /**  Covers characters the code font lacks. */
	code_font_fallback string
	code_font_size     f64
	thinking           ThinkingDisplay
	tool_calls         ToolCallDisplay
	// /**  A tool call's output (a command's, a diff) is shown without opening it. */
	expand_tool_output bool
	send_with          SendKey
	// /**
	// 	 *  What sending does while the agent works: queue the message for after the turn, or
	// 	 *  send it into the turn.
	// 	 */
	while_running WhileRunning
	// /**
	// 	 *  Whether new tasks start in the agent's mode that approves everything (Claude Code's
	// 	 *  bypass permissions, Codex's full access) or in one that asks. User settings only.
	// 	 */
	new_task_approvals NewTaskApprovals
	// /**
	// 	 *  How long an in-flight turn hit by a transient network outage waits and probes for
	// 	 *  connectivity before degrading to a manual Resume prompt.
	// 	 */
	network_retry_window NetworkRetryWindow
	// /**
	// 	 *  What opening a project does with tasks interrupted when OpenIDEA closed or restarted.
	// 	 *  User settings only.
	// 	 */
	resume_interrupted ResumeInterruptedPolicy
	// /**
	// 	 *  Warn before closing a local window whose project still has running agent tasks.
	// 	 *  User settings only.
	// 	 */
	confirm_terminate_on_close bool
	// /**  Settings new tasks of an agent start with: agent id → option id → value. */
	defaults map[string]map[string]string
	// /**
	// 	 *  MCP servers passed to coding agents in `session/new`, `session/load` and `session/fork`,
	// 	 *  keyed by server name (`[agents.mcpServers.<name>]`).
	// 	 */
	mcp_servers map[string]AgentMcpServerSerialize
	// /**
	// 	 *  How agent skills may run, keyed by skill name (`[agents.skills.<name>]`); `SKILL.md`
	// 	 *  files on disk are never modified.
	// 	 */
	skills map[string]AgentSkillPolicySerialize
	// /**
	// 	 *  Agent memory policies (`[agents.memory]`): cross-session auto-memory mode, built-in
	// 	 *  MCP memory bridge, and per-entry modes; tracked files on disk are never modified.
	// 	 */
	memory AgentMemorySettingsSerialize
}

// /**  One discovered skill: a folder with a `SKILL.md`. */
pub type AgentSkill = AgentSkillSerialize | AgentSkillDeserialize

// /**  How an agent skill may run (`[agents.skills.<name>] mode = …`). */
pub enum AgentSkillMode {
	auto
	slash_only
	off
}

// /**  Which layer decided a skill's [`AgentSkillState::mode`]. */
pub enum AgentSkillOrigin {
	field_none
	session
	workspace
	user
	trust
}

// /**  A skill's policy in Settings › Agents › Skills, stored without touching its `SKILL.md`. */
pub type AgentSkillPolicy = AgentSkillPolicySerialize | AgentSkillPolicyDeserialize

// /**  A skill's policy in Settings › Agents › Skills, stored without touching its `SKILL.md`. */
pub struct AgentSkillPolicyDeserialize {
pub:
	mode OptionalAgentSkillMode
}

// /**  A skill's policy in Settings › Agents › Skills, stored without touching its `SKILL.md`. */
pub struct AgentSkillPolicySerialize {
pub:
	mode AgentSkillMode
}

// /**  Which CLI's own folders a skill was discovered in (Settings › Agents › Skills groups by it). */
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

// /**
//  *  A skill as Settings › Agents › Skills shows it: discovery plus the effective mode and
//  *  which layer decided it.
//  */
pub type AgentSkillState = AgentSkillStateSerialize | AgentSkillStateDeserialize

// /**
//  *  A skill as Settings › Agents › Skills shows it: discovery plus the effective mode and
//  *  which layer decided it.
//  */
pub struct AgentSkillStateDeserialize {
pub:
	skill AgentSkillDeserialize
	mode  AgentSkillMode
	// /**
	// 	 *  What set `mode`: a session override, the workspace, the user's settings, workspace
	// 	 *  trust, or nothing (the default `auto`).
	// 	 */
	origin AgentSkillOrigin
}

// /**
//  *  A skill as Settings › Agents › Skills shows it: discovery plus the effective mode and
//  *  which layer decided it.
//  */
pub struct AgentSkillStateSerialize {
pub:
	skill AgentSkillSerialize
	mode  AgentSkillMode
	// /**
	// 	 *  What set `mode`: a session override, the workspace, the user's settings, workspace
	// 	 *  trust, or nothing (the default `auto`).
	// 	 */
	origin AgentSkillOrigin
}

// /**  One discovered skill: a folder with a `SKILL.md`. */
pub struct AgentSkillDeserialize {
pub:
	// /**  The frontmatter `name`, else the folder's name. */
	name        string
	description string
	// /**  Optional `argument-hint` from frontmatter, completed in the `/` menu. */
	hint OptionalNullableString
	// /**  Canonical folder holding `SKILL.md` (symlinks resolved, so duplicates collapse). */
	path   IpcPath
	source AgentSkillSource
	// /**  Other skill roots whose symlinked entry resolved to this same canonical `path`. */
	also_in OptionalArrayAgentSkillSource
	// /**  False when frontmatter sets `user-invocable: false` (omitted from `/` completion). */
	user_invocable OptionalBool
	// /**  True when frontmatter sets `disable-model-invocation: true` (defaults to `slashOnly`). */
	disable_model_invocation OptionalBool
	// /**  True when frontmatter sets `context: fork` (passed through natively to supporting CLIs). */
	context_fork OptionalBool
	// /**  Optional `paths` / `globs` patterns from frontmatter (passed through natively to supporting CLIs). */
	paths OptionalArrayString
	// /**  The `SKILL.md` passes validation (`name` matches its folder, `description` present). */
	valid bool
	// /**  What validation found (`name` mismatch, missing or over-long description…). */
	warnings []string
}

// /**  One discovered skill: a folder with a `SKILL.md`. */
pub struct AgentSkillSerialize {
pub:
	// /**  The frontmatter `name`, else the folder's name. */
	name        string
	description string
	// /**  Optional `argument-hint` from frontmatter, completed in the `/` menu. */
	hint OptionalNullableString
	// /**  Canonical folder holding `SKILL.md` (symlinks resolved, so duplicates collapse). */
	path   IpcPath
	source AgentSkillSource
	// /**  Other skill roots whose symlinked entry resolved to this same canonical `path`. */
	also_in OptionalArrayAgentSkillSource
	// /**  False when frontmatter sets `user-invocable: false` (omitted from `/` completion). */
	user_invocable bool
	// /**  True when frontmatter sets `disable-model-invocation: true` (defaults to `slashOnly`). */
	disable_model_invocation bool
	// /**  True when frontmatter sets `context: fork` (passed through natively to supporting CLIs). */
	context_fork bool
	// /**  Optional `paths` / `globs` patterns from frontmatter (passed through natively to supporting CLIs). */
	paths OptionalArrayString
	// /**  The `SKILL.md` passes validation (`name` matches its folder, `description` present). */
	valid bool
	// /**  What validation found (`name` mismatch, missing or over-long description…). */
	warnings []string
}

// /**  Where an agent comes from. */
pub type AgentSource = AgentSourceBuiltin | AgentSourceCustom | AgentSourceRegistry

pub enum AgentStatus {
	starting
	running
	needs_input
	ready
	failed
	limited
	archived
}

// /**  What a subagent is doing, as its parent reports it. */
pub enum AgentSubagentStatus {
	running
	needs_input
	done
	cancelled
	failed
}

pub type AgentTask = AgentTaskSerialize | AgentTaskDeserialize

pub struct AgentTaskDeserialize {
pub:
	// /**  Original project folder; absent in tasks saved before per-task roots. */
	project_root OptionalNullableString
	id           string
	title        string
	// /**  [`AgentProvider::id`]. */
	provider string
	// /**  Model the task runs on (its `model` setting), when known. */
	model     NullableString
	status    AgentStatus
	isolation Isolation
	// /**  Directory the agent works in (the worktree, or the project root). */
	cwd IpcPath
	// /**  Branch of the task's worktree. */
	branch NullableString
	// /**  Branch (or revision) the worktree was created from. */
	base NullableString
	// /**  Commit the task's changes are compared against (worktree tasks; local ones use `HEAD`). */
	base_commit NullableString
	// /**  Why the task failed, when it did. */
	error      NullableString
	created_ms NullableF64
	updated_ms NullableF64
	// /**
	// 	 *  The session's settings (model, mode, thinking effort…) as last reported, with the
	// 	 *  user's choices applied.
	// 	 */
	config []AgentConfigOption
	// /**  Slash commands the agent offers. */
	commands []AgentCommand
	// /**  Context window use, when the agent reports it. */
	usage NullableAgentUsage
	// /**  Messages waiting for the current turn to end, oldest first. */
	queue        []AgentQueued
	capabilities OptionalAgentCapabilities
	// /**  When a [`AgentStatus::Limited`] task's limit resets (ms since the epoch), if the agent said. */
	resets_ms OptionalNullableF64
	// /**
	// 	 *  The agent is retrying a failed API request (connection lost, overloaded…); cleared
	// 	 *  by its next output or any status change.
	// 	 */
	retry OptionalNullableAgentRetryDeserialize
	// /**  What the agent runs in the background (shells, subagents, monitors), oldest first. */
	background OptionalArrayAgentBackgroundTask
	// /**  Per-session MCP server enable/disable overrides (`server_name` -> `enabled`), including `"openidea"`. */
	mcp_overrides OptionalMapBool
	// /**  Per-session skill modes (`skill name` -> mode), on top of the settings' policies. */
	skill_overrides OptionalMapAgentSkillMode
	// /**  Per-session memory overrides (auto-memory mode and per-entry modes), boxed to keep `AgentEvent::Task` small. */
	memory_overrides OptionalNullableAgentMemoryOverridesDeserialize
	// /**  Token counts of the last turn and context compressions, when the agent reports them. */
	stats OptionalAgentSessionStats
	// /**
	// 	 *  Set when the task's last active turn was interrupted (window close, restart, crash, or
	// 	 *  expired network retry window) and has not been resumed or dismissed yet.
	// 	 */
	interrupted OptionalNullableAgentInterruptedDeserialize
	// /**  Persisted unseen reply / input / failure state across window closes and remote reattaches. */
	unread OptionalBool
	// /**  Per-session recovery / network auto-retry window override in minutes (`0` = Off; `None` = inherit global). */
	recovery_window_mins OptionalNullableF64
}

pub struct AgentTaskSerialize {
pub:
	// /**  Original project folder; absent in tasks saved before per-task roots. */
	project_root NullableString
	id           string
	title        string
	// /**  [`AgentProvider::id`]. */
	provider string
	// /**  Model the task runs on (its `model` setting), when known. */
	model     NullableString
	status    AgentStatus
	isolation Isolation
	// /**  Directory the agent works in (the worktree, or the project root). */
	cwd IpcPath
	// /**  Branch of the task's worktree. */
	branch NullableString
	// /**  Branch (or revision) the worktree was created from. */
	base NullableString
	// /**  Commit the task's changes are compared against (worktree tasks; local ones use `HEAD`). */
	base_commit NullableString
	// /**  Why the task failed, when it did. */
	error      NullableString
	created_ms NullableF64
	updated_ms NullableF64
	// /**
	// 	 *  The session's settings (model, mode, thinking effort…) as last reported, with the
	// 	 *  user's choices applied.
	// 	 */
	config []AgentConfigOption
	// /**  Slash commands the agent offers. */
	commands []AgentCommand
	// /**  Context window use, when the agent reports it. */
	usage NullableAgentUsage
	// /**  Messages waiting for the current turn to end, oldest first. */
	queue        []AgentQueued
	capabilities AgentCapabilities
	// /**  When a [`AgentStatus::Limited`] task's limit resets (ms since the epoch), if the agent said. */
	resets_ms NullableF64
	// /**
	// 	 *  The agent is retrying a failed API request (connection lost, overloaded…); cleared
	// 	 *  by its next output or any status change.
	// 	 */
	retry NullableAgentRetrySerialize
	// /**  What the agent runs in the background (shells, subagents, monitors), oldest first. */
	background []AgentBackgroundTask
	// /**  Per-session MCP server enable/disable overrides (`server_name` -> `enabled`), including `"openidea"`. */
	mcp_overrides OptionalMapBool
	// /**  Per-session skill modes (`skill name` -> mode), on top of the settings' policies. */
	skill_overrides OptionalMapAgentSkillMode
	// /**  Per-session memory overrides (auto-memory mode and per-entry modes), boxed to keep `AgentEvent::Task` small. */
	memory_overrides OptionalNullableAgentMemoryOverridesSerialize
	// /**  Token counts of the last turn and context compressions, when the agent reports them. */
	stats AgentSessionStats
	// /**
	// 	 *  Set when the task's last active turn was interrupted (window close, restart, crash, or
	// 	 *  expired network retry window) and has not been resumed or dismissed yet.
	// 	 */
	interrupted OptionalNullableAgentInterruptedSerialize
	// /**  Persisted unseen reply / input / failure state across window closes and remote reattaches. */
	unread OptionalBool
	// /**  Per-session recovery / network auto-retry window override in minutes (`0` = Off; `None` = inherit global). */
	recovery_window_mins OptionalNullableF64
}

// /**  Token pricing (Credits per 1M tokens) and context window capacity for one tier. */
pub struct AgentTokenPricing {
pub:
	input          NullableF64
	output         NullableF64
	cache_read     OptionalNullableF64
	cache_write    OptionalNullableF64
	context_tokens OptionalNullableF64
}

pub struct AgentTokens {
pub:
	input  f64
	cached f64
	output f64
}

pub struct AgentToolDiff {
pub:
	path    IpcPath
	added   f64
	removed f64
}

pub enum AgentToolStatus {
	pending
	running
	completed
	failed
}

pub struct AgentUsage {
pub:
	// /**  Tokens in the context window. */
	used f64
	// /**  Size of the context window. */
	size f64
	// /**  What the session has cost so far (ACP `usage_update.cost`), when the agent reports it. */
	cost OptionalNullableAgentCost
}

pub struct AmendTarget {
pub:
	commit string
	head   HistoryTip
	// /**  Remote-tracking branch names protected from history rewrites. */
	protected_branches OptionalArrayString
}

// /**  One entry of `adb devices -l`. */
pub struct AndroidDevice {
pub:
	// /**  `adb -s` value: a USB serial number, `emulator-5554`, or `host:port`. */
	serial string
	// /**  `device` (usable), `offline`, `unauthorized` or `no permissions`. */
	state   string
	model   NullableString
	product NullableString
	// /**  The device's own name from the build (`ro.product.device`). */
	device       NullableString
	transport_id NullableString
}

pub struct AppInfo {
pub:
	version              string
	platform             string
	windows_build_number NullableF64
	config_dir           IpcPath
	// /**  User data (plugins, scratches, Local History); follows `OPENIDEA_DATA_DIR`. */
	data_dir IpcPath
	// /**  Linux on a Wayland display: GTK draws the frameless windows' shadow and resize edges. */
	wayland bool
	// /**  Caption buttons of the frameless title bar: the desktop's layout on Linux. */
	window_buttons WindowButtonLayout
}

pub struct AppMetrics {
pub:
	// /**  Resident memory of the backend process (the WebView runs in its own processes). */
	rss_bytes NullableF64
	// /**
	// 	 *  Bytes allocated through malloc in the backend process (macOS only; there
	// 	 *  is no garbage-collected heap).
	// 	 */
	heap_bytes NullableF64
	// /**  Physical memory of the machine. */
	total_memory_bytes NullableF64
	uptime_ms          NullableF64
	startup            StartupMetrics
	// /**  Open projects (windows with a project). */
	projects       f64
	open_documents f64
	index_files    f64
	index_symbols  f64
	indexing       bool
	// /**  Language server processes that are starting or running. */
	language_servers f64
	syntax           SyntaxCacheStats
	// /**
	// 	 *  Footprint per process group: the backend and its WebView processes,
	// 	 *  each language server (with its child processes), debug adapters, Run
	// 	 *  processes and terminals.
	// 	 */
	memory []ProcessMemory
}

pub type AppearanceSettings = AppearanceSettingsSerialize | AppearanceSettingsDeserialize

pub struct AppearanceSettingsDeserialize {
pub:
	// /**
	// 	 *  A built-in theme id (`light`, `dark`, `dark-hc`, …), `system` (legacy
	// 	 *  "Sync with OS"), or a plugin's theme: `plugin:<plugin-id>/<theme-id>`.
	// 	 */
	theme        OptionalString
	accent       OptionalString
	ui_font_size OptionalNullableF64
	locale       OptionalString
	// /**  Follow the OS light/dark mode with the preferred themes below. */
	sync_with_os          OptionalBool
	preferred_light_theme OptionalString
	preferred_dark_theme  OptionalString
	// /**  A plugin's file icon theme (`<plugin-id>/<theme-id>`); empty = the built-in icons. */
	file_icon_theme         OptionalString
	file_icon_theme_options OptionalMapFileIconThemeOptions
	// /**  IDE zoom in percent (50–300). */
	zoom OptionalF64
	// /**  Apply `ui_font_family` / `ui_font_size` (otherwise the theme's). */
	use_custom_font OptionalBool
	ui_font_family  OptionalString
	// /**  Font tried when `ui_font_family` lacks a glyph; empty = none. */
	ui_font_fallback    OptionalString
	contrast_scrollbars OptionalBool
	// /**  Adjust colours for red-green vision deficiency. */
	red_green_vision OptionalBool
	// /**  Turn off animations and transitions (also on when the OS asks for reduced motion). */
	reduce_motion                    OptionalBool
	different_tool_window_background OptionalBool
	compact_mode                     OptionalBool
	// /**  IDEA "Use smaller indents in trees": tool window trees indent less per level. */
	small_tree_indents OptionalBool
	// /**  Linux: WebKit animates each mouse wheel step */
	smooth_scrolling          OptionalBool
	full_path_in_title        OptionalBool
	project_colors_in_toolbar OptionalBool
	// /**  Strength of the project colour tint in the window header, in percent (10–70). */
	project_color_strength OptionalF64
	dnd_with_alt_only      OptionalBool
	menu_icons             OptionalBool
	// /**  `hamburger` | `merged` | `toolbar` (a separate row): main menu presentation in the frameless title bar. */
	main_menu_style OptionalString
	// /**  A lone Alt press focuses or opens the main menu (IDEA `ide.windows.main.menu.focus.on.alt`). */
	main_menu_alt OptionalBool
	// /**
	// 	 *  Settings open in a native window of their own (IDEA parity); off opens them
	// 	 *  as a dialog inside the project window, which needs no new webview.
	// 	 */
	settings_in_separate_window OptionalBool
	// /**  `subpixel` | `greyscale` | `none` */
	ide_antialiasing        OptionalString
	editor_antialiasing     OptionalString
	show_tool_window_bars   OptionalBool
	show_tool_window_names  OptionalBool
	show_tool_window_badges OptionalBool
	widescreen_tool_windows OptionalBool
	// /**  Each tool window keeps its own size; off, the windows of a side share one. */
	remember_tool_window_sizes OptionalBool
	// /**  Tool window shortcuts hide an open unfocused window right away instead of focusing it first. */
	toggle_tool_windows_on_shortcut OptionalBool
	// /**  View › Appearance › Toolbar; hidden leaves IDEA's compact window header. */
	show_main_toolbar OptionalBool
	show_status_bar   OptionalBool
	// /**
	// 	 *  View › Appearance › Navigation Bar: the file path breadcrumbs, shown in
	// 	 *  the status bar by default, above the editor, or not at all.
	// 	 */
	navigation_bar OptionalNavigationBarPosition
	// /**
	// 	 *  Status bar widgets shown (`true`) or hidden (`false`) by the user
	// 	 *  (status bar context menu); widgets not listed use their default.
	// 	 */
	status_bar_widgets OptionalMapBool
	// /**  Customize Main Toolbar; `None` = the default toolbar. */
	main_toolbar OptionalNullableMainToolbarSettings
	// /**  Appearance › Background Image: an image shown through the IDE window. */
	background_image OptionalBackgroundImageSettings
	// /**  Appearance › Presentation Assistant: the name and shortcut of each action run. */
	presentation_assistant OptionalPresentationAssistantSettings
}

pub struct AppearanceSettingsSerialize {
pub:
	// /**
	// 	 *  A built-in theme id (`light`, `dark`, `dark-hc`, …), `system` (legacy
	// 	 *  "Sync with OS"), or a plugin's theme: `plugin:<plugin-id>/<theme-id>`.
	// 	 */
	theme        string
	accent       string
	ui_font_size NullableF64
	locale       string
	// /**  Follow the OS light/dark mode with the preferred themes below. */
	sync_with_os          bool
	preferred_light_theme string
	preferred_dark_theme  string
	// /**  A plugin's file icon theme (`<plugin-id>/<theme-id>`); empty = the built-in icons. */
	file_icon_theme         string
	file_icon_theme_options map[string]FileIconThemeOptions
	// /**  IDE zoom in percent (50–300). */
	zoom f64
	// /**  Apply `ui_font_family` / `ui_font_size` (otherwise the theme's). */
	use_custom_font bool
	ui_font_family  string
	// /**  Font tried when `ui_font_family` lacks a glyph; empty = none. */
	ui_font_fallback    string
	contrast_scrollbars bool
	// /**  Adjust colours for red-green vision deficiency. */
	red_green_vision bool
	// /**  Turn off animations and transitions (also on when the OS asks for reduced motion). */
	reduce_motion                    bool
	different_tool_window_background bool
	compact_mode                     bool
	// /**  IDEA "Use smaller indents in trees": tool window trees indent less per level. */
	small_tree_indents bool
	// /**  Linux: WebKit animates each mouse wheel step */
	smooth_scrolling          bool
	full_path_in_title        bool
	project_colors_in_toolbar bool
	// /**  Strength of the project colour tint in the window header, in percent (10–70). */
	project_color_strength f64
	dnd_with_alt_only      bool
	menu_icons             bool
	// /**  `hamburger` | `merged` | `toolbar` (a separate row): main menu presentation in the frameless title bar. */
	main_menu_style string
	// /**  A lone Alt press focuses or opens the main menu (IDEA `ide.windows.main.menu.focus.on.alt`). */
	main_menu_alt bool
	// /**
	// 	 *  Settings open in a native window of their own (IDEA parity); off opens them
	// 	 *  as a dialog inside the project window, which needs no new webview.
	// 	 */
	settings_in_separate_window bool
	// /**  `subpixel` | `greyscale` | `none` */
	ide_antialiasing        string
	editor_antialiasing     string
	show_tool_window_bars   bool
	show_tool_window_names  bool
	show_tool_window_badges bool
	widescreen_tool_windows bool
	// /**  Each tool window keeps its own size; off, the windows of a side share one. */
	remember_tool_window_sizes bool
	// /**  Tool window shortcuts hide an open unfocused window right away instead of focusing it first. */
	toggle_tool_windows_on_shortcut bool
	// /**  View › Appearance › Toolbar; hidden leaves IDEA's compact window header. */
	show_main_toolbar bool
	show_status_bar   bool
	// /**
	// 	 *  View › Appearance › Navigation Bar: the file path breadcrumbs, shown in
	// 	 *  the status bar by default, above the editor, or not at all.
	// 	 */
	navigation_bar NavigationBarPosition
	// /**
	// 	 *  Status bar widgets shown (`true`) or hidden (`false`) by the user
	// 	 *  (status bar context menu); widgets not listed use their default.
	// 	 */
	status_bar_widgets map[string]bool
	// /**  Customize Main Toolbar; `None` = the default toolbar. */
	main_toolbar NullableMainToolbarSettings
	// /**  Appearance › Background Image: an image shown through the IDE window. */
	background_image BackgroundImageSettings
	// /**  Appearance › Presentation Assistant: the name and shortcut of each action run. */
	presentation_assistant PresentationAssistantSettings
}

pub struct ApplyCommitOptions {
pub:
	author      OptionalNullableString
	author_date OptionalNullableString
	sign_off    OptionalBool
	run_hooks   OptionalBool
}

pub struct ApplyCommitReview {
pub:
	kind        CommitApplyKind
	checkpoint  string
	message     string
	paths       []IpcPath
	author      OptionalNullableString
	author_date OptionalNullableString
}

pub struct ApplyOutcome {
pub:
	// /**  Repository-relative paths changed without conflicts. */
	applied []string
	// /**  Repository-relative paths left with conflicts (index stages for the merge UI). */
	conflicts []string
}

// /**  Arduino tool discovery paths and default board FQBN, configured in `settings.toml`. */
pub struct ArduinoSettings {
pub:
	cli             OptionalString
	clangd          OptionalString
	language_server OptionalString
	cli_config      OptionalString
	fqbn            OptionalString
}

// /**  A literal argument value. Ints stay ints: the server rejects `1.0` for an `int` parameter. */
// Null or one owned payload; a set box contains exactly one value.
pub struct ArgumentValue {
pub:
	is_null bool = true
	value   []ArgumentValueValue
}

pub fn make_argument_value(value ArgumentValueValue) ArgumentValue {
	return ArgumentValue{ is_null: false, value: [value] }
}

// /**  Packaging artifact definition (Project Structure › Artifacts). */
pub struct ArtifactConfig {
pub:
	name OptionalString
	kind OptionalArtifactKind
	// /**  Module relative path (`"."` for root module). */
	field_module OptionalString
	// /**  Output directory (relative to project root or absolute). */
	output_directory OptionalString
	// /**  Main class for executable JAR artifacts. */
	main_class OptionalString
	// /**  Project library names included in the packaged artifact (`WEB-INF/lib` or JAR manifest). */
	include_libraries OptionalArrayString
}

// /**  `groupId:artifactId` of a dependency. */
pub struct ArtifactKey {
pub:
	group_id    string
	artifact_id string
}

// /**  Packaging type of a Project Structure artifact. */
pub enum ArtifactKind {
	jar
	war
	war_exploded
}

// /**  What an askpass prompt asks for. */
pub enum AskpassKind {
	secret
	text
	confirm
}

pub enum AttachKind {
	unity
	java
	node
	python
	dotnet
	field_go
	native
}

pub struct AttachableProcess {
pub:
	pid f64
	// /**  Executable name. */
	name         string
	command_line string
	kind         AttachKind
	// /**  Debug adapter that attaches to it. */
	adapter string
	// /**  Debug port the process listens on (JDWP, `--inspect`, `debugpy --listen`). */
	host NullableString
	port NullableF64
}

// /**  Editor › General › Auto Import (LSP code actions). */
pub struct AutoImportSettings {
pub:
	add_unambiguous     OptionalBool
	optimize_on_the_fly OptionalBool
	imports_on_paste    OptionalImportsOnPaste
}

// /**  How an agent's automatic cross-session memory runs (`[agents.memory] autoMemory = …`). */
pub enum AutoMemoryMode {
	inherit
	read_write
	read_only
	off
}

// /**  When local changes are uploaded to the default deployment server. */
pub enum AutoUpload {
	never
	on_explicit_save
	always
}

// /**  Appearance › Background Image. An empty `path` shows no image. */
pub struct BackgroundImageSettings {
pub:
	path OptionalString
	// /**  Percent, 0–100. */
	opacity OptionalF64
	// /**  `scale` (cover the window) | `plain` (original size) | `tile`. */
	fill OptionalString
	// /**
	// 	 *  Where the image is anchored: `center`, `top-left`, `top`, `top-right`, `left`, `right`,
	// 	 *  `bottom-left`, `bottom`, `bottom-right`.
	// 	 */
	anchor OptionalString
}

// /**  A step run before a configuration launches; a failing step aborts the launch. */
pub struct BeforeLaunchTask {
pub:
	// /**
	// 	 *  `run` (another configuration id) | `build` (project, or `target` = CMake build id) |
	// 	 *  `tool` (external tool id) |
	// 	 *  `command` (a shell command line) | `toolWindow` (tool window id).
	// 	 */
	kind   string
	target OptionalString
}

pub type BlameLine = BlameLineSerialize | BlameLineDeserialize

pub struct BlameLineDeserialize {
pub:
	commit  string
	author  string
	time_ms NullableF64
	summary string
	// /**  The file blamed for this line when it had another path in the attributed commit. */
	origin_path OptionalNullableString
}

pub struct BlameLineSerialize {
pub:
	commit  string
	author  string
	time_ms NullableF64
	summary string
	// /**  The file blamed for this line when it had another path in the attributed commit. */
	origin_path OptionalNullableString
}

// /**  History for Selection: the commits that changed a block of lines, newest first. */
pub struct BlockHistory {
pub:
	// /**  The selected lines in HEAD (0-based, inclusive); None when none of them is committed. */
	head_lines NullableBlockHistoryHeadLinesValue
	// /**  Those lines as HEAD has them, each ending with `\n`; None from servers that predate it. */
	head      OptionalNullableString
	revisions []BlockRevision
}

// /**  The commit and line range used by every query in one selection history tab. */
pub struct BlockHistoryAnchor {
pub:
	commit string
	lines  BlockHistoryAnchorLines
}

// /**
//  *  The revision list and its eagerly loaded diffs. `diffs` holds the first revisions
//  *  (all of them for small selections or short histories); `rest` holds the headers of
//  *  any remaining revisions, whose diffs load on navigation.
//  */
pub struct BlockHistorySummary {
pub:
	anchor NullableBlockHistoryAnchor
	// /**  The selected lines as HEAD has them, each ending with `\n`. */
	head  OptionalNullableString
	diffs []BlockRevision
	rest  []BlockRevisionSummary
}

// /**  A commit that changed the block, with the block in its first parent and in it. */
pub struct BlockRevision {
pub:
	id       string
	short_id string
	author   string
	email    string
	time_ms  NullableF64
	summary  string
	// /**  Repository-relative path of the file in this commit (before a later rename). */
	path string
	// /**  The block before the commit; empty when the commit added it. */
	before string
	after  string
	// /**  0-based first line of the block before and after the commit. */
	before_line f64
	after_line  f64
}

// /**
//  *  Where a selection history row's diff comes from: the line ranges `git log -L` followed
//  *  in that commit, so its diff can be read starting there instead of walking down from the
//  *  anchor.
//  */
pub struct BlockRevisionSpot {
pub:
	id string
	// /**
	// 	 *  The ranges in this commit; empty when Git shows the commit without a diff (a merge).
	// 	 *  None when they cannot be passed back to Git (a path that is not UTF-8).
	// 	 */
	ranges NullableArrayBlockSpotRange
}

pub struct BlockRevisionSummary {
pub:
	id       string
	short_id string
	author   string
	email    string
	time_ms  NullableF64
	summary  string
	// /**
	// 	 *  Line ranges `git log -L` followed in this commit, so its diff can be read starting
	// 	 *  here instead of re-walking from the anchor; empty for diff-less commits (merges),
	// 	 *  None when the path cannot be passed back to Git (not UTF-8).
	// 	 */
	ranges NullableArrayBlockSpotRange
}

// /**  Lines `start..=end` (1-based) of `path` (repository-relative) in a commit. */
pub struct BlockSpotRange {
pub:
	path  string
	start f64
	end   f64
}

// /**  A booted simulator, as `simctl list devices booted -j` reports it. */
pub struct BootedSimulator {
pub:
	udid string
	name string
	// /**  e.g. `iOS 27.0`. */
	runtime string
}

pub struct Branch {
pub:
	name           string
	remote         bool
	current        bool
	upstream       NullableString
	tracked_tip    OptionalNullableTrackedTip
	ahead          f64
	behind         f64
	outgoing       OptionalNullableOutgoingCommits
	last_commit_ms NullableF64
	// /**  Tip commit id. */
	commit OptionalString
}

// /**  The branch tip before and after creation, used to roll back a partially successful operation. */
pub struct BranchCreation {
pub:
	tip          string
	previous_tip NullableString
}

pub struct BranchCreationOutcome {
pub:
	checkout CheckoutOutcome
	// /**  Present once the branch was created, even if restoring local changes needs attention. */
	created NullableBranchCreation
}

pub type BranchInfo = BranchInfoSerialize | BranchInfoDeserialize

pub struct BranchInfoDeserialize {
pub:
	// /**  `None` when HEAD is detached. */
	head        NullableString
	head_commit NullableString
	upstream    NullableString
	// /**  The upstream as configured on the current branch, even before its tracking ref is fetched. */
	upstream_tracking OptionalNullableUpstreamTracking
	tracked_tip       OptionalNullableTrackedTip
	ahead             f64
	behind            f64
	// /**  Outgoing commits to the default Push destination, when it has a local tracking ref. */
	outgoing OptionalNullableOutgoingCommits
	// /**  Merge / rebase / cherry-pick in progress. */
	operation NullableString
	rebase    OptionalNullableRebaseState
}

pub struct BranchInfoSerialize {
pub:
	// /**  `None` when HEAD is detached. */
	head        NullableString
	head_commit NullableString
	upstream    NullableString
	// /**  The upstream as configured on the current branch, even before its tracking ref is fetched. */
	upstream_tracking OptionalNullableUpstreamTracking
	tracked_tip       OptionalNullableTrackedTip
	ahead             f64
	behind            f64
	// /**  Outgoing commits to the default Push destination, when it has a local tracking ref. */
	outgoing OptionalNullableOutgoingCommits
	// /**  Merge / rebase / cherry-pick in progress. */
	operation NullableString
	rebase    OptionalNullableRebaseState
}

pub struct BranchRebasePlan {
pub:
	head   HistoryTip
	target string
	onto   string
}

pub type BranchUpdate = BranchUpdateSerialize | BranchUpdateDeserialize

// /**  What Update Selected did to one local branch. */
pub enum BranchUpdateStatus {
	updated
	up_to_date
	not_fast_forward
	no_upstream
	failed
}

pub struct BranchUpdateDeserialize {
pub:
	branch string
	status BranchUpdateStatus
	// /**  Why it failed. */
	message NullableString
	// /**  Linked worktree where the update was attempted. */
	worktree OptionalNullableString
}

pub struct BranchUpdateSerialize {
pub:
	branch string
	status BranchUpdateStatus
	// /**  Why it failed. */
	message NullableString
	// /**  Linked worktree where the update was attempted. */
	worktree OptionalNullableString
}

// /**  Editor › General › Breadcrumbs. */
pub struct BreadcrumbsSettings {
pub:
	show OptionalBool
	// /**  `top` | `bottom` of the editor. */
	placement OptionalString
	// /**  Language ids breadcrumbs are turned off for. */
	disabled_languages OptionalArrayString
}

pub struct Breakpoint {
pub:
	line          f64
	condition     NullableString
	hit_condition NullableString
	// /**  Logpoint message; when set the breakpoint logs instead of suspending. */
	log_message NullableString
	enabled     bool
}

pub struct BreakpointState {
pub:
	line     f64
	verified bool
	message  NullableString
}

// /**  An installed browser. */
pub struct Browser {
pub:
	// /**  `chrome`, `firefox`, `safari`, `edge`, `brave`, `chromium`. */
	id   string
	name string
}

pub type BuildEvent = BuildEventStarted
	| BuildEventStep
	| BuildEventOutput
	| BuildEventMessage
	| BuildEventProgress

pub struct BuildInfo {
pub:
	version string
	// /**  Build id from CI (`OPENIDEA_BUILD` at compile time), else `dev`. */
	build   string
	profile string
	os      string
	arch    string
	tauri   string
	// /**  An update endpoint is configured ("Check for Updates…" is offered). */
	updates bool
}

pub enum BuildKind {
	build
	rebuild
	artifacts
}

// /**  A compiler message in IDE coordinates (0-based line, UTF-16 column). */
pub struct BuildMessage {
pub:
	severity Severity
	text     string
	// /**  Absolute path; `None` for messages about the build itself. */
	path  NullableString
	range NullableRange
	code  NullableString
}

// /**  The build systems of a project; `None` when the project does not use one. */
pub struct BuildModel {
pub:
	maven  NullableMavenModel
	gradle OptionalArrayGradleModel
	// /**  sbt builds, read from their `build.sbt` (sbt is not started). */
	sbt OptionalArraySbtBuild
}

// /**  How a Java launch builds the project before starting (IDEA's Before launch › Build). */
pub enum BuildPolicy {
	automatic
	make
	rebuild
	no_build
	make_and_continue_on_errors
}

pub struct BuildResult {
pub:
	system      BuildSystem
	title       string
	success     bool
	errors      f64
	warnings    f64
	duration_ms NullableF64
	messages    []BuildMessage
}

// /**  Build, Execution, Deployment › Compiler (Build tool window behaviour). */
pub struct BuildSettings {
pub:
	// /**  When to open the Build tool window: `always` | `onError` | `never`. */
	open_tool_window OptionalString
	// /**  When to focus the Build tool window: `always` | `onError` | `never`. */
	focus_tool_window OptionalString
}

pub enum BuildSystem {
	maven
	gradle
	cargo
	field_go
	typescript
	cmake
	dotnet
	javac
}

pub enum BuildTool {
	maven
	gradle
}

// /**  A slice of a file: `data` is base64; `total` is the file size. */
pub struct ByteRange {
pub:
	offset f64
	data   string
	total  f64
}

pub struct CMakeProfile {
pub:
	name       OptionalString
	build_type OptionalString
	generator  OptionalString
	cmake_args OptionalArrayString
	// /**  Empty uses cmake-build-<lowercase build type>. */
	build_dir  OptionalString
	build_args OptionalArrayString
	env        OptionalMapString
}

// /**  Absent profiles retain automatic discovery for existing projects. */
pub type CMakeSettings = CMakeSettingsSerialize | CMakeSettingsDeserialize

// /**  Absent profiles retain automatic discovery for existing projects. */
pub struct CMakeSettingsDeserialize {
pub:
	profiles OptionalNullableArrayCMakeProfile
}

// /**  Absent profiles retain automatic discovery for existing projects. */
pub struct CMakeSettingsSerialize {
pub:
	profiles OptionalNullableArrayCMakeProfile
}

// /**
//  *  What one function spent when called from another, as a call-graph profiler (cProfile)
//  *  records it. Sampling profilers leave [`Profile::calls`] empty; their callers and callees
//  *  come from the call tree.
//  */
pub struct CallEdge {
pub:
	// /**  Index into [`Profile::frames`]. */
	caller f64
	callee f64
	// /**  Weight spent in the callee itself on these calls. */
	self_weight NullableF64
	// /**  Weight of these calls, including what the callee called. */
	total           NullableF64
	calls           NullableF64
	primitive_calls NullableF64
}

pub struct CallHierarchy {
pub:
	// /**  The symbol the hierarchy is for: the first item the server prepared at the position. */
	root       OptionalNullableHierarchyItem
	items      []HierarchyItem
	incomplete NullableReferencesIncomplete
}

// /**  A capability as the UI shows it. */
pub struct CapabilityInfo {
pub:
	// /**  `project.read`, `net:crates.io`, … */
	id          string
	risk        Risk
	description string
	// /**  Declared under `optional`: the plugin runs without it. */
	optional bool
	// /**  Currently granted. */
	granted bool
	// /**  The plugin's own explanation (`[capabilities.reasons]`), shown below `description`. */
	reason OptionalNullableString
	// /**  `reason` translated by the plugin's `locales/<tag>.json`, by language tag. */
	reason_locales OptionalMapString
}

// /**
//  *  The caret moved in the focused editor. Positions are 0-based; `col` counts
//  *  UTF-16 code units, as everywhere in the plugin API.
//  */
pub struct CaretMoved {
pub:
	path string
	line f64
	col  f64
	// /**  The caret came to rest at this position; plugins may load what a hover needs. */
	settled OptionalBool
}

// /**
//  *  A plugin package available for installation from a local catalog
//  *  directory (the samples shipped with the IDE). Not installed by listing it.
//  */
pub struct CatalogPlugin {
pub:
	id                   string
	name                 string
	version              string
	description          string
	description_locales  OptionalMapString
	authors              []string
	homepage             NullableString
	change_notes         NullableString
	change_notes_locales OptionalMapString
	icon                 NullablePluginIcon
	// /**  Package directory; install with `install_from_dir(path)`. */
	path          IpcPath
	has_code      bool
	capabilities  []CapabilityInfo
	contributions []ContributionCount
	// /**  Why the package cannot be installed as is (e.g. its WASM is not built). */
	problem NullableString
}

pub type ChainUnavailable = ChainUnavailableNotTopFrame
	| ChainUnavailableNotAtChainStart
	| ChainUnavailableInsideChainLambda
	| ChainUnavailableNotJavaStreamRoot
	| ChainUnavailableLazyTerminal
	| ChainUnavailableNoTerminal
	| ChainUnavailableUnknownOperation
	| ChainUnavailableSyntaxError
	| ChainUnavailableNoBackend

pub enum ChangeKind {
	added
	modified
	deleted
	renamed
	untracked
	ignored
	conflicted
}

// /**
//  *  Ordered, non-overlapping changes, all expressed in the coordinates of the
//  *  original document (CodeMirror `ChangeSet` semantics).
//  */
pub struct ChangeSet {
pub:
	changes []TextChange
}

pub struct ChangedFile {
pub:
	path     string
	kind     ChangeKind
	old_path NullableString
	// /**  Set when the entry is a symbolic link (git mode `120000`); only revision diffs fill it. */
	link OptionalNullableLinkTarget
}

pub struct Changelist {
pub:
	id             string
	name           string
	comment        OptionalString
	applied_commit OptionalNullableCommitApplySource
}

// /**  User change lists of a project and which list each changed file belongs to. */
pub struct ChangelistState {
pub:
	lists []Changelist
	// /**  Id of the active list (receives new changes). */
	active string
	// /**  Project-relative path → list id. Files not listed belong to the active list. */
	files OptionalMapString
}

// /**  A value for one streaming argument of a remote command (`data`: JSON text). */
pub struct ChannelFrame {
pub:
	id   f64
	data string
}

pub enum CheckStatus {
	pending
	success
	failure
	cancelled
	skipped
	neutral
}

// /**
//  *  How Checkout treats local changes that the switch would overwrite (IDEA's Smart
//  *  Checkout dialog).
//  */
pub enum CheckoutMode {
	normal
	smart
	force
}

pub struct CheckoutOptions {
pub:
	mode OptionalCheckoutMode
	// /**  Required when checking out a remote branch whose local namesake is ahead of it. */
	diverged OptionalNullableDivergedLocal
	// /**  Check the branch out even though another worktree has it checked out. */
	ignore_other_worktrees OptionalBool
}

// /**  Result of [`Repo::checkout_with`]. */
pub type CheckoutOutcome = CheckoutOutcomeDone
	| CheckoutOutcomeLocalChanges
	| CheckoutOutcomeUntrackedFiles
	| CheckoutOutcomeLocalBranchAhead
	| CheckoutOutcomeConflicts
	| CheckoutOutcomeRestoreFailed
	| CheckoutOutcomeCheckedOutInWorktree

// /**  The refs shown before checking out and rebasing a branch onto the current branch. */
pub struct CheckoutRebasePlan {
pub:
	base       HistoryTip
	branch     string
	branch_tip NullableString
	remote     NullableCheckoutRebaseRemote
}

pub struct CheckoutRebaseRemote {
pub:
	name               string
	commit             string
	drop_local_commits bool
}

pub struct ChoiceOption {
pub:
	value string
	label string
}

// /**
//  *  A Python class definition and the base names written in its source. The UI builds a
//  *  name → locations index from every class in the project (attached dependency roots
//  *  included) to compute ↑ overrides / ↓ overridden gutter markers without a language
//  *  server's type-hierarchy provider.
//  */
pub struct ClassInheritance {
pub:
	// /**  Start of the class definition's selection range (0-based line, UTF-16 column). */
	path IpcPath
	line f64
	col  f64
	name string
	// /**
	// 	 *  Base names as written in source (bare name, e.g. `AllToAllTokenDispatcher`; a
	// 	 *  qualified name keeps only its last segment).
	// 	 */
	bases []string
}

pub struct ClassifiedReference {
pub:
	// /**  Optional for older Java extensions; missing means unclassified. */
	access   OptionalNullableReferenceAccess
	location Location
	kind     ReferenceKind
	// /**  The usage's line, when the server has it at hand (a library class's). */
	text OptionalNullableString
}

pub struct ClearCachesResult {
pub:
	// /**  Syntax trees dropped (they are rebuilt on demand). */
	syntax_trees     f64
	rss_before_bytes NullableF64
	rss_after_bytes  NullableF64
}

pub struct CliInstallation {
pub:
	path           IpcPath
	path_directory NullableString
}

// /**  A window's answer to `ClipboardRequested`: its machine's clipboard. */
pub type ClipboardAnswer = ClipboardAnswerContent | ClipboardAnswerRefused | ClipboardAnswerFailed

pub struct CloseContext {
pub:
	// /**  Quit is in progress (exit was already confirmed). */
	quitting bool
	// /**  Number of open project windows (settings windows excluded), including the caller. */
	windows f64
	// /**  Whether this window currently has auxiliary document windows that must settle first. */
	has_document_windows bool
	// /**  Whether this close runs alongside other windows or on a background tab (prompts serialize and raise). */
	batch bool
}

pub struct CodeAction {
pub:
	title string
	// /**  Diagnostics this action fixes, in IDE coordinates. */
	diagnostics OptionalArrayDiagnostic
	// /**  Original server diagnostics, including encoding and data, for codeAction/resolve. */
	original_diagnostics OptionalNullableString
	// /**  LSP kind, e.g. `quickfix`, `refactor.extract`, `source.organizeImports`. */
	kind            NullableString
	is_preferred    bool
	disabled_reason NullableString
	edit            NullableWorkspaceEdit
	command         NullableCommand
	data            NullableString
	server          ServerId
}

// /**
//  *  Code actions at a range plus the kinds the servers advertise
//  *  (`codeActionProvider.codeActionKinds`), so the UI can tell "not available
//  *  here" from "not supported by the server".
//  */
pub struct CodeActionQuery {
pub:
	actions []CodeAction
	// /**  Union of the advertised kinds; `None` when a server does not list them. */
	advertised_kinds NullableArrayString
}

// /**  Editor › Code Editing. */
pub struct CodeEditingSettings {
pub:
	// /**  Highlight usages of element at caret. */
	highlight_usages OptionalBool
	highlight_braces OptionalBool
	// /**  Highlight other occurrences of the selected text. */
	highlight_selection OptionalBool
	quick_doc_on_hover  OptionalBool
	quick_doc_delay     OptionalF64
	// /**  Next / previous error goes to errors only (skips warnings). */
	next_error_errors_only          OptionalBool
	sticky_lines_max                OptionalF64
	sticky_lines_disabled_languages OptionalArrayString
}

pub struct CodeLens {
pub:
	range   Range
	command NullableCommand
}

// /**  Editor › Code Style (General tab + per-language overrides). */
pub type CodeStyleSettings = CodeStyleSettingsSerialize | CodeStyleSettingsDeserialize

// /**  Editor › Code Style (General tab + per-language overrides). */
pub struct CodeStyleSettingsDeserialize {
pub:
	// /**  Line separator for new files: `system` | `lf` | `crlf` | `cr`. */
	line_separator OptionalString
	hard_wrap_at   OptionalF64
	visual_guides  OptionalArrayF64
	// /**  Detect and use existing file indents for editing. */
	detect_indents OptionalBool
	// /**  Enable EditorConfig support. */
	editorconfig OptionalBool
	languages    OptionalMapLanguageCodeStyleDeserialize
	// /**  Formatter › Do not format: globs (`*.min.js`, `generated/**`) Reformat Code skips. */
	do_not_format OptionalArrayString
	// /**  Formatter › Turn formatter on/off with markers in code comments. */
	formatter_tags_enabled OptionalBool
	formatter_off_tag      OptionalString
	formatter_on_tag       OptionalString
	// /**  The markers are regular expressions. */
	formatter_tags_regexp OptionalBool
}

// /**  Editor › Code Style (General tab + per-language overrides). */
pub struct CodeStyleSettingsSerialize {
pub:
	// /**  Line separator for new files: `system` | `lf` | `crlf` | `cr`. */
	line_separator string
	hard_wrap_at   f64
	visual_guides  []f64
	// /**  Detect and use existing file indents for editing. */
	detect_indents bool
	// /**  Enable EditorConfig support. */
	editorconfig bool
	languages    map[string]LanguageCodeStyleSerialize
	// /**  Formatter › Do not format: globs (`*.min.js`, `generated/**`) Reformat Code skips. */
	do_not_format []string
	// /**  Formatter › Turn formatter on/off with markers in code comments. */
	formatter_tags_enabled bool
	formatter_off_tag      string
	formatter_on_tag       string
	// /**  The markers are regular expressions. */
	formatter_tags_regexp bool
}

// /**  Editor › Inlay Hints › Code Vision position (IDEA's "Default position for metrics"). */
pub enum CodeVisionPosition {
	top
	right
}

// /**  ColorInfo data. */
pub struct ColorInfo {
pub:
	range Range
	red   NullableF64
	green NullableF64
	blue  NullableF64
	alpha NullableF64
}

// /**
//  *  One way to write a picked color (`textDocument/colorPresentation`): `edits` replace the
//  *  color's range (with `label` unless the server gave its own edit), then any extra edits.
//  */
pub struct ColorPresentation {
pub:
	label string
	edits []TextEdit
}

pub struct Command {
pub:
	title     string
	command   string
	arguments []string
}

// /**  The invoking window's response to a command request. */
pub type CommandAnswer = CommandAnswerValue | CommandAnswerNotFound | CommandAnswerFailed

pub struct CommandForm {
pub:
	command      Command
	form_fields  []FormField
	form_answers []FormAnswer
}

pub type Commit = CommitSerialize | CommitDeserialize

// /**  A window's answer to a [`CommitRequest`]. */
pub type CommitAnswer = CommitAnswerSerialize | CommitAnswerDeserialize

// /**  A window's answer to a [`CommitRequest`]. */
pub type CommitAnswerDeserialize = CommitAnswerDeserializeNoRepository
	| CommitAnswerDeserializeSelection
	| CommitAnswerDeserializeDone
	| CommitAnswerDeserializeStale

// /**  A window's answer to a [`CommitRequest`]. */
pub type CommitAnswerSerialize = CommitAnswerSerializeNoRepository
	| CommitAnswerSerializeSelection
	| CommitAnswerSerializeDone
	| CommitAnswerSerializeStale

pub enum CommitApplyKind {
	cherry_pick
	revert
}

pub struct CommitApplySource {
pub:
	kind        OptionalCommitApplyKind
	repo        IpcPath
	commit      string
	base        string
	author      NullableString
	author_date NullableString
}

pub struct CommitMessages {
pub:
	template      NullableString
	prepared      NullableString
	pending_apply OptionalNullablePendingCommitApply
}

// /**  Commit Options (IDEA's commit options popup). */
pub type CommitOptions = CommitOptionsSerialize | CommitOptionsDeserialize

// /**  Commit Options (IDEA's commit options popup). */
pub struct CommitOptionsDeserialize {
pub:
	amend bool
	// /**  Amend this older commit instead of HEAD, with the history snapshot selected in the UI. */
	amend_target OptionalNullableAmendTarget
	sign_off     bool
	// /**  `--author`, e.g. `Name <mail@example.com>`; `None` or blank uses the configured user. */
	author NullableString
	// /**  Explicit Git author date, e.g. an ISO 8601 timestamp with a time zone. */
	author_date OptionalNullableString
	// /**  False skips the pre-commit and commit-msg hooks (`--no-verify`). */
	run_hooks bool
	// /**
	// 	 *  Files committed with only some of their changes (IDEA's partial commit). They are
	// 	 *  committed through a temporary index, so neither the working tree nor the other
	// 	 *  entries of the index change; afterwards their index entries match the new commit.
	// 	 */
	partial OptionalArrayPartialCommitFileDeserialize
	// /**  Files committed with their working-tree content, staged or not. */
	stage OptionalArrayString
	// /**  Staged files left out of the commit; they stay staged afterwards. */
	exclude OptionalArrayString
}

// /**  Commit Options (IDEA's commit options popup). */
pub struct CommitOptionsSerialize {
pub:
	amend bool
	// /**  Amend this older commit instead of HEAD, with the history snapshot selected in the UI. */
	amend_target NullableAmendTarget
	sign_off     bool
	// /**  `--author`, e.g. `Name <mail@example.com>`; `None` or blank uses the configured user. */
	author NullableString
	// /**  Explicit Git author date, e.g. an ISO 8601 timestamp with a time zone. */
	author_date NullableString
	// /**  False skips the pre-commit and commit-msg hooks (`--no-verify`). */
	run_hooks bool
	// /**
	// 	 *  Files committed with only some of their changes (IDEA's partial commit). They are
	// 	 *  committed through a temporary index, so neither the working tree nor the other
	// 	 *  entries of the index change; afterwards their index entries match the new commit.
	// 	 */
	partial []PartialCommitFileSerialize
	// /**  Files committed with their working-tree content, staged or not. */
	stage []IpcPath
	// /**  Staged files left out of the commit; they stay staged afterwards. */
	exclude []IpcPath
}

// /**  A problem a plugin's before-commit check reported (WIT `commit-checker.commit-problem`). */
pub struct CommitProblem {
pub:
	message string
	// /**  Absolute path of the file it is in, if any (IPC form). */
	path  NullableString
	range NullableRange
}

pub struct CommitPushTarget {
pub:
	branch      NullableString
	destination NullableDefaultPushTarget
}

// /**  What a plugin asks of a window's Commit view. */
pub type CommitRequest = CommitRequestSelection | CommitRequestSetMessage

// /**
//  *  What a window's Commit view would commit: per repository, the options
//  *  `vcs_commit` would get.
//  */
pub type CommitSelection = CommitSelectionSerialize | CommitSelectionDeserialize

pub type CommitSelectionRepo = CommitSelectionRepoSerialize | CommitSelectionRepoDeserialize

pub struct CommitSelectionRepoDeserialize {
pub:
	root    IpcPath
	options CommitOptionsDeserialize
}

pub struct CommitSelectionRepoSerialize {
pub:
	root    IpcPath
	options CommitOptionsSerialize
}

// /**
//  *  What a window's Commit view would commit: per repository, the options
//  *  `vcs_commit` would get.
//  */
pub struct CommitSelectionDeserialize {
pub:
	// /**  Changes whenever the message, the included changes or Amend do. */
	revision     f64
	message      string
	amend        bool
	repositories []CommitSelectionRepoDeserialize
}

// /**
//  *  What a window's Commit view would commit: per repository, the options
//  *  `vcs_commit` would get.
//  */
pub struct CommitSelectionSerialize {
pub:
	// /**  Changes whenever the message, the included changes or Amend do. */
	revision     f64
	message      string
	amend        bool
	repositories []CommitSelectionRepoSerialize
}

// /**  Version Control › Commit: commit checks and commit-message inspections. */
pub struct CommitSettings {
pub:
	// /**
	// 	 *  Commit from the Commit tool window; off = Local Changes in the Git tool
	// 	 *  window and a Commit dialog.
	// 	 */
	non_modal                      OptionalBool
	include_changes_by_default     OptionalBool
	commit_all_when_nothing_staged OptionalBool
	// /**  Start with an empty message instead of the last one / the changelist's. */
	clear_initial_message OptionalBool
	analyze_code          OptionalBool
	postpone_slow_checks  OptionalBool
	check_todo            OptionalBool
	reformat              OptionalBool
	optimize_imports      OptionalBool
	cleanup               OptionalBool
	// /**  Apply Ruff's safe lint fixes before composing the commit, independently of formatting. */
	fix_on_commit            OptionalBool
	blank_line_after_subject OptionalBool
	limit_subject            OptionalBool
	subject_limit            OptionalF64
	limit_body               OptionalBool
	body_limit               OptionalF64
	show_right_margin        OptionalBool
	wrap_at_margin           OptionalBool
	// /**  Plugin before-commit checks turned off (`<plugin id>/<check id>`); the rest run. */
	disabled_plugin_checks OptionalArrayString
	// /**
	// 	 *  Double-click / Enter in the changes view: `None` follows the interface (the
	// 	 *  Commit tool window opens the diff, Local Changes the source file).
	// 	 *
	// 	 *  No `skip_serializing_if`: an unset value must still appear in
	// 	 *  `Settings::default()`, or `SettingsStore::set` rejects the key as unknown.
	// 	 */
	double_click_opens_diff OptionalNullableBool
	// /**  Team conventions for Generate Commit Message with Agent, added to its prompt. */
	agent_instructions OptionalString
	// /**  The coding agent Generate Commit Message with Agent uses; empty follows the latest task's agent. */
	agent OptionalString
	// /**  That agent's model for commit messages; empty keeps the model the agent would use. */
	agent_model OptionalString
	// /**  That model's thinking level for commit messages; empty keeps the agent's. */
	agent_effort OptionalString
	// /**  Show the Generate Commit Message with Agent button above the commit message. */
	agent_button OptionalBool
}

pub struct CommitDeserialize {
pub:
	id       string
	short_id string
	parents  []string
	// /**  Connections in the filtered graph; never use these as revision/diff parents. */
	graph_parents OptionalNullableArrayString
	graph_dashed  OptionalArrayBool
	// /**  Repository-relative filename at this revision in rename-following history. */
	history_path OptionalNullableString
	log_position OptionalNullableF64
	log_total    OptionalNullableF64
	// /**  Newest committer time at or after this row if newer than the row's commit. */
	log_merge_time_ms      OptionalNullableF64
	graph_boundary_parents OptionalArrayString
	// /**  Reachability from HEAD, computed independently of the visible filters. */
	on_current_branch OptionalNullableBool
	author            string
	email             string
	committer         OptionalString
	committer_email   OptionalString
	time_ms           NullableF64
	summary           string
	message           string
	message_truncated OptionalBool
	refs              []string
	// /**  Committer time (Log › View Options › Commit Timestamp). */
	commit_time_ms OptionalNullableF64
	// /**  Legacy alias of `graph_dashed`, indexed by displayed parents. */
	dashed OptionalArrayBool
}

pub struct CommitSerialize {
pub:
	id       string
	short_id string
	parents  []string
	// /**  Connections in the filtered graph; never use these as revision/diff parents. */
	graph_parents OptionalNullableArrayString
	graph_dashed  OptionalArrayBool
	// /**  Repository-relative filename at this revision in rename-following history. */
	history_path OptionalNullableString
	log_position OptionalNullableF64
	log_total    OptionalNullableF64
	// /**  Newest committer time at or after this row if newer than the row's commit. */
	log_merge_time_ms      OptionalNullableF64
	graph_boundary_parents OptionalArrayString
	// /**  Reachability from HEAD, computed independently of the visible filters. */
	on_current_branch OptionalNullableBool
	author            string
	email             string
	committer         string
	committer_email   string
	time_ms           NullableF64
	summary           string
	message           string
	message_truncated bool
	refs              []string
	// /**  Committer time (Log › View Options › Commit Timestamp). */
	commit_time_ms NullableF64
	// /**  Legacy alias of `graph_dashed`, indexed by displayed parents. */
	dashed OptionalArrayBool
}

pub struct CompareResult {
pub:
	repositories  []RepositoryComparison
	skipped_paths []IpcPath
}

pub struct CompareScope {
pub:
	repositories []IpcPath
	// /**  Selected content outside registered repositories; workspace parents expand to their skipped children. */
	skipped_paths []IpcPath
	single_file   bool
}

// /**  Files that differ between `from` and `to` (the working tree when `None`). */
pub struct ComparisonLaunch {
pub:
	from  ComparisonRevision
	to    NullableComparisonRevision
	scope NullableComparisonScope
	repo  NullableString
}

// /**  A Git revision and how the comparison window names it. */
pub struct ComparisonRevision {
pub:
	rev   string
	label string
}

// /**  Limits a comparison to some paths (Compare with Branch on a selection). */
pub struct ComparisonScope {
pub:
	paths        []IpcPath
	repositories NullableArrayString
}

pub struct CompletionItem {
pub:
	label string
	// /**  e.g. `(req: CreateOrderRequest)` shown right after the label. */
	label_detail NullableString
	// /**
	// 	 *  `labelDetails.description`: a return type or module path, shown right-aligned. Servers
	// 	 *  such as JDT.LS also send the whole signature as `detail`, which would repeat the label.
	// 	 */
	label_description NullableString
	// /**
	// 	 *  The signature or type when the server sent no `label_description`; the documentation panel
	// 	 *  shows it either way.
	// 	 */
	detail        NullableString
	kind          NullableCompletionKind
	documentation NullableMarkup
	sort_text     NullableString
	filter_text   NullableString
	preselect     bool
	deprecated    bool
	// /**  Text to insert; snippet syntax when `is_snippet`. */
	insert_text string
	is_snippet  bool
	// /**  Range replaced on accept; `None` = word at cursor. */
	replace_range NullableRange
	// /**  IDEA "Replace" (⇥) range when it differs from insert range. */
	replace_range_tab NullableRange
	additional_edits  []TextEdit
	commit_characters []string
	command           NullableCommand
	// /**  Opaque server data for `completionItem/resolve`. */
	data   NullableString
	server ServerId
}

pub enum CompletionKind {
	text
	method
	function
	constructor
	field
	variable
	class
	field_interface
	field_module
	property
	unit
	value
	field_enum
	keyword
	snippet
	color
	file
	reference
	folder
	enum_member
	constant
	field_struct
	event
	operator
	type_parameter
}

pub struct CompletionList {
pub:
	is_incomplete bool
	items         []CompletionItem
}

// /**  Editor › General › Code Completion. */
pub struct CompletionSettings {
pub:
	match_case OptionalBool
	// /**  `first` letter only | `all` letters. */
	case_sensitivity OptionalString
	// /**  Show suggestions as you type. */
	auto_popup OptionalBool
	// /**  Insert the selected suggestion by pressing space, dot, or other context-dependent keys. */
	insert_on_special_keys OptionalBool
	// /**  Insert a sole suggestion of explicit (⌃Space) completion right away. */
	auto_insert_single OptionalBool
	// /**  Sort suggestions by name instead of relevance. */
	sort_alphabetically OptionalBool
	// /**  Add `()` after function and method suggestions. */
	insert_parentheses   OptionalBool
	show_documentation   OptionalBool
	documentation_delay  OptionalF64
	parameter_info       OptionalBool
	parameter_info_delay OptionalF64
}

pub enum ComposeFileOverride {
	kept
	excluded
}

pub enum ComposeOp {
	start
	stop
	restart
	down
}

// /**  Why `composer install` is due in a Composer project. */
pub enum ComposerInstall {
	missing
	outdated
}

// /**  The Composer project `path` belongs to, when its dependencies need `composer install`. */
pub struct ComposerInstallState {
pub:
	root   IpcPath
	reason ComposerInstall
}

// /**  Which version the user accepts, relative to the merge editor's labels. */
pub enum ConflictSide {
	ours
	theirs
}

// /**  The user's answer on an install or consent page. */
pub struct Consent {
pub:
	// /**
	// 	 *  Optional capabilities the user accepted (`net:crates.io`, …). Required
	// 	 *  ones are implied by consenting at all.
	// 	 */
	optional []string
	// /**
	// 	 *  The user accepted a package signed by another key than the installed
	// 	 *  copy ([`InstallPreview::signer_changed`]).
	// 	 */
	signer_change OptionalBool
}

// /**  A plugin's highlight rule for Run and Debug console output (API 1.12, `ui.set-console-rules`). */
pub struct ConsoleRule {
pub:
	pattern     string
	ignore_case bool
	// /**  A console palette colour (`red`, `bright-blue`); `None` keeps the text's own. */
	foreground NullableString
	background NullableString
	// /**  `bold`, `italic`, `underline`, `strikethrough`, `dim`. */
	styles []string
	// /**  The whole line, or only the matched text. */
	whole_line bool
	enabled    bool
}

// /**  Build, Execution, Deployment › Console. */
pub struct ConsoleSettings {
pub:
	soft_wrap       OptionalBool
	override_buffer OptionalBool
	buffer_kb       OptionalF64
	// /**  Encoding of process output (`UTF-8`, `windows-1252`, `GBK`…). */
	encoding OptionalString
	// /**  Consecutive lines containing any of these are folded. */
	fold_patterns OptionalArrayString
	// /**  Log lines take the colour of their level (Run/Debug consoles). */
	log_colors OptionalLogLevelColors
}

pub enum ContainerOp {
	start
	stop
	restart
	pause
	unpause
	kill
}

// /**  The project interpreter when it is a run target's. */
pub struct ContainerPython {
pub:
	// /**  The run target's id. */
	target string
	// /**  Its name; empty when no run target has the id. */
	name string
	// /**  The Python version of the snapshot in use; `None`: no snapshot yet. */
	version NullableString
	// /**  The image the snapshot was copied from. */
	image NullableString
	// /**  The copied library folders on this machine. */
	folders []IpcPath
	// /**  Packages of the snapshot (read-only). */
	packages []PythonPackage
	// /**  A snapshot is being taken. */
	updating bool
}

// /**  ContentAction data exchanged with the IDE. */
pub struct ContentAction {
pub:
	id      string
	label   string
	icon    NullableString
	primary bool
	save    bool
}

// /**  ContentDiff data exchanged with the IDE. */
pub struct ContentDiff {
pub:
	left        string
	right       string
	left_label  NullableString
	right_label NullableString
	title       NullableString
}

// /**  ContentTab data exchanged with the IDE. */
pub struct ContentTab {
pub:
	key       string
	title     string
	file_name NullableString
	language  NullableString
	content   string
	read_only bool
	actions   []ContentAction
}

// /**  ContentTabAction data exchanged with the IDE. */
pub struct ContentTabAction {
pub:
	request_id string
	key        string
	action     string
	content    string
}

// /**  ContentTabReply data exchanged with the IDE. */
pub struct ContentTabReply {
pub:
	content   NullableString
	saved     NullableBool
	read_only NullableBool
	status    NullableString
	error     NullableString
	diff      NullableContentDiff
}

// /**  Number of declarations of one extension point. */
pub struct ContributionCount {
pub:
	point string
	count f64
}

// /**  A contribution as the plugin details page lists it. */
pub struct ContributionInfo {
pub:
	point string
	label string
}

// /**  GitHub Copilot's default sign-in status alongside the accounts available through `gh`. */
pub struct CopilotAuthStatus {
pub:
	authenticated  bool
	login          NullableString
	auth_type      NullableString
	status_message NullableString
	gh_installed   bool
	gh_accounts    []GhAuthAccount
}

pub type CoveragePrepared = CoveragePreparedSerialize | CoveragePreparedDeserialize

pub type CoveragePreparedDeserialize = CoveragePreparedDeserializeReady
	| CoveragePreparedDeserializeMissingTool
	| CoveragePreparedDeserializeUnsupported

pub type CoveragePreparedSerialize = CoveragePreparedSerializeReady
	| CoveragePreparedSerializeMissingTool
	| CoveragePreparedSerializeUnsupported

// /**  Where the report of a prepared run will be, and how to read it. */
pub type CoverageReportSpec = CoverageReportSpecLcov
	| CoverageReportSpecGoProfile
	| CoverageReportSpecSimpleCov
	| CoverageReportSpecJacoco
	| CoverageReportSpecExported

// /**  One coverage run's report. */
pub struct CoverageSuite {
pub:
	// /**  Tool that produced it, e.g. `cargo-llvm-cov`, `JaCoCo`. */
	runner string
	// /**  Whether branch counts are meaningful (lcov `BRDA`, JaCoCo); Go profiles only have blocks. */
	has_branches bool
	// /**  Sorted by path. */
	files []FileCoverage
}

// /**  Payload for creating a new instruction or rule file. */
pub struct CreateAgentMemoryInput {
pub:
	scope       McpScope
	target      AgentMemoryCreateTarget
	name        OptionalString
	description OptionalNullableString
	paths       OptionalArrayString
	content     string
}

pub struct CreatePullRequest {
pub:
	title string
	body  string
	base  string
	draft bool
	// /**  Push the current branch (setting its upstream) before creating. */
	push bool
}

pub struct CreateRequest {
pub:
	generator string
	// /**  The parent directory; the project is `<location>/<name>`. */
	location IpcPath
	name     string
	git      bool
	values   map[string]string
}

// /**  A custom property declaration (`--accent: #3b82f6`), for `var(--…)` completion and hover. */
pub struct CssVariable {
pub:
	name string
	// /**  The declared value, whitespace collapsed. */
	value    NullableString
	location Location
}

// /**
//  *  Payload for creating a custom ACP agent (always the ACP driver); the id
//  *  becomes the `<config>/agents/<id>.toml` file name.
//  */
pub struct CustomAgentInput {
pub:
	id      string
	name    string
	command string
	args    OptionalArrayString
	env     OptionalMapString
}

// /**  Imported editor colour scheme on top of a built-in base. */
pub type CustomColorScheme = CustomColorSchemeSerialize | CustomColorSchemeDeserialize

// /**  Imported editor colour scheme on top of a built-in base. */
pub struct CustomColorSchemeDeserialize {
pub:
	name       string
	parent     string
	attributes map[string]TextAttributesOverrideDeserialize
}

// /**  Imported editor colour scheme on top of a built-in base. */
pub struct CustomColorSchemeSerialize {
pub:
	name       string
	parent     string
	attributes map[string]TextAttributesOverrideSerialize
}

// /**  A named profile made with Copy. */
pub struct CustomInspectionProfile {
pub:
	name      OptionalString
	overrides OptionalMapInspectionOverride
}

pub struct CustomKeymap {
pub:
	name OptionalString
	// /**  Bundled preset the keymap derives from, e.g. `intellij-macos`. */
	parent OptionalString
	// /**  Action id → bindings on top of `parent`; an empty list unbinds. */
	overrides OptionalMapArrayString
}

// /**
//  *  A field watchpoint (DAP data breakpoint) on a `dataId` from [`DebugManager::data_breakpoint_info`]
//  *  (java-debug ids, `Class#field`, stay valid across sessions).
//  */
pub struct DataBreakpoint {
pub:
	data_id string
	// /**  `read`, `write` or `readWrite` (adapter default when unset). */
	access_type   NullableString
	condition     NullableString
	hit_condition NullableString
	enabled       bool
}

// /**  Answer of `dataBreakpointInfo`: `data_id` is `None` when the value cannot be watched. */
pub struct DataBreakpointInfo {
pub:
	data_id      NullableString
	description  string
	access_types []string
}

pub type DataSource = DataSourceSerialize | DataSourceDeserialize

pub struct DataSourceDeserialize {
pub:
	id     OptionalString
	name   OptionalString
	driver OptionalDbDriver
	// /**  An app-wide driver profile id; classpaths never come from a project. */
	jdbc_driver OptionalString
	host        OptionalString
	port        OptionalNullableF64
	database    OptionalString
	user        OptionalString
	// /**  SQLite database file (absolute, or relative to the project root). */
	file OptionalNullableString
	ssl  OptionalDbSslMode
	// /**  Keep the password in the saved passwords. */
	save_password OptionalBool
	// /**  Refuse statements other than queries (enforced by the database session where possible). */
	read_only OptionalBool
	// /**  SSH tunnel settings (`None`: never configured; kept but unused when not `enabled`). */
	ssh             OptionalNullableDbSsh
	external_tunnel OptionalNullableDbExternalTunnel
	// /**  Wire-compatible product preset (`cockroachdb`, `tidb`…; empty: the driver itself). */
	vendor  OptionalString
	color   OptionalNullableDbColor
	comment OptionalString
	// /**  Connect with [`DataSource::url`] instead of the host / port / database fields. */
	url_only OptionalBool
	url      OptionalString
	// /**  PEM files; `~/` is the home directory. */
	ssl_ca_file   OptionalString
	ssl_cert_file OptionalString
	ssl_key_file  OptionalString
	options       OptionalDbOptions
	introspection OptionalDbIntrospectionDeserialize
	properties    OptionalArrayDbProperty
	// /**  Snowflake settings (`None`: not a Snowflake data source, or all defaults). */
	snowflake OptionalNullableDbSnowflake
	duck_lake OptionalNullableDbDuckLakeDeserialize
	// /**
	// 	 *  Stored app-wide and listed in every project. Implied by the file it is read from,
	// 	 *  so not written to it.
	// 	 */
	global OptionalBool
	// /**  Plugin id owning this source; absent for user-managed sources. */
	plugin_owner OptionalNullableString
	// /**  Id private to the owner, never used as a connection target. */
	plugin_source_id OptionalNullableString
}

pub struct DataSourceSerialize {
pub:
	id     string
	name   string
	driver DbDriver
	// /**  An app-wide driver profile id; classpaths never come from a project. */
	jdbc_driver OptionalString
	host        string
	port        NullableF64
	database    string
	user        string
	// /**  SQLite database file (absolute, or relative to the project root). */
	file NullableString
	ssl  DbSslMode
	// /**  Keep the password in the saved passwords. */
	save_password bool
	// /**  Refuse statements other than queries (enforced by the database session where possible). */
	read_only bool
	// /**  SSH tunnel settings (`None`: never configured; kept but unused when not `enabled`). */
	ssh             NullableDbSsh
	external_tunnel OptionalNullableDbExternalTunnel
	// /**  Wire-compatible product preset (`cockroachdb`, `tidb`…; empty: the driver itself). */
	vendor  string
	color   NullableDbColor
	comment string
	// /**  Connect with [`DataSource::url`] instead of the host / port / database fields. */
	url_only bool
	url      string
	// /**  PEM files; `~/` is the home directory. */
	ssl_ca_file   string
	ssl_cert_file string
	ssl_key_file  string
	options       DbOptions
	introspection DbIntrospectionSerialize
	properties    []DbProperty
	// /**  Snowflake settings (`None`: not a Snowflake data source, or all defaults). */
	snowflake NullableDbSnowflake
	duck_lake OptionalNullableDbDuckLakeSerialize
	// /**
	// 	 *  Stored app-wide and listed in every project. Implied by the file it is read from,
	// 	 *  so not written to it.
	// 	 */
	global bool
	// /**  Plugin id owning this source; absent for user-managed sources. */
	plugin_owner OptionalNullableString
	// /**  Id private to the owner, never used as a connection target. */
	plugin_source_id OptionalNullableString
}

// /**  Database › Query Output: where SQL results open. */
pub enum DatabaseOutputDestination {
	database_output
	services
}

// /**  Database settings: Query Execution and SQL Resolution Scopes. */
pub struct DatabaseSettings {
pub:
	// /**
	// 	 *  A console's result sets show under the statements that produced them, in the editor,
	// 	 *  instead of in the output window's result tabs.
	// 	 */
	in_editor_results OptionalBool
	// /**  The tool window that receives SQL query output and plans. */
	output_destination OptionalDatabaseOutputDestination
	// /**
	// 	 *  Languages & Frameworks › SQL Resolution Scopes: the data source SQL in a file or folder
	// 	 *  resolves against (completion, inspections, navigation), most specific path first.
	// 	 */
	resolution_scopes OptionalArraySqlResolutionScope
}

// /**  System Settings › Date Formats (Git log, Local History, blame). */
pub struct DateFormatSettings {
pub:
	// /**  Use `pattern` / `use24_hour` instead of the system locale's format. */
	override_system OptionalBool
	// /**  `dd`, `MM`, `MMM`, `yy`, `yyyy` placeholders. */
	pattern    OptionalString
	use24_hour OptionalBool
	// /**  "Today", "Yesterday", "5 min ago". */
	pretty OptionalBool
}

pub struct DbCatalogDatabase {
pub:
	name string
	// /**  When this database was read, in milliseconds since the Unix epoch. */
	read_at NullableF64
	schemas []DbCatalogSchema
}

// /**  A schema of a database and its tables and views. */
pub struct DbCatalogSchema {
pub:
	name   string
	tables []DbTableInfo
}

pub struct DbCellValue {
pub:
	column string
	// /**  `None` is SQL NULL. */
	value NullableString
}

// /**  IDEA's data source colours (tree node and console tab tint), e.g. red for production. */
pub enum DbColor {
	red
	orange
	yellow
	green
	blue
	violet
}

pub struct DbColumnInfo {
pub:
	name        string
	data_type   string
	nullable    bool
	default     NullableString
	primary_key bool
	// /**  `None` when it has none, or the engine keeps no comments. */
	comment OptionalNullableString
}

// /**  The schema model SQL completion and resolution work from. */
pub struct DbCompletion {
pub:
	// /**  Schema unqualified names resolve to. */
	default_schema string
	tables         []DbCompletionTable
	foreign_keys   []DbForeignKey
}

pub struct DbCompletionColumn {
pub:
	name        string
	data_type   string
	nullable    bool
	primary_key bool
	// /**  Has a default (or is generated): optional in INSERT. */
	has_default bool
	// /**  The column's comment; `None` when it has none, or the engine keeps no comments. */
	comment OptionalNullableString
}

pub struct DbCompletionTable {
pub:
	schema  string
	name    string
	kind    DbTableKind
	columns []DbCompletionColumn
}

pub struct DbDatabases {
pub:
	// /**  The database the data source connects to (its setting, or the server default). */
	current string
	names   []string
}

pub enum DbDriver {
	sqlite
	postgres
	mysql
	sql_server
	clickhouse
	oracle
	snowflake
	jdbc
}

// /**  How to open an existing DuckLake catalog read-only through DuckDB. */
pub type DbDuckLake = DbDuckLakeSerialize | DbDuckLakeDeserialize

pub enum DbDuckLakeKind {
	file
	secret
}

// /**  How to open an existing DuckLake catalog read-only through DuckDB. */
pub struct DbDuckLakeDeserialize {
pub:
	kind DbDuckLakeKind
	// /**  A local catalog file or an existing DuckDB secret name. */
	value string
	// /**  An existing local data directory overriding the catalog's data path. */
	data_path OptionalNullableString
}

// /**  How to open an existing DuckLake catalog read-only through DuckDB. */
pub struct DbDuckLakeSerialize {
pub:
	kind DbDuckLakeKind
	// /**  A local catalog file or an existing DuckDB secret name. */
	value string
	// /**  An existing local data directory overriding the catalog's data path. */
	data_path OptionalNullableString
}

pub enum DbDumpContent {
	all
	schema_only
	data_only
}

pub enum DbDumpFormat {
	plain
	custom
	directory
	tar
}

// /**  What a restore needs to know about a dump before it runs. */
pub struct DbDumpInfo {
pub:
	kind DbDumpKind
	// /**
	// 	 *  An SQL dump that runs `CREATE DATABASE` itself: `mysqldump --databases` / `--all-databases`,
	// 	 *  or `pg_dump --create`. Archives say `false`; `pg_restore --create` decides for them.
	// 	 */
	creates_database bool
}

// /**  What made a dump, read from its first bytes (a directory: its `toc.dat`). */
pub enum DbDumpKind {
	postgres_archive
	postgres_sql
	mysql_sql
	unknown
}

pub enum DbDumpStatements {
	copy
	inserts
	column_inserts
}

// /**  A foreground program that forwards an IDE-assigned loopback port to the database. */
pub struct DbExternalTunnel {
pub:
	executable string
	arguments  []string
}

// /**  `schema.table (columns) REFERENCES ref_schema.ref_table (ref_columns)`. */
pub struct DbForeignKey {
pub:
	schema      string
	table       string
	columns     []string
	ref_schema  string
	ref_table   string
	ref_columns []string
}

pub struct DbHistoryEntry {
pub:
	text string
	// /**  Milliseconds since the Unix epoch. */
	time NullableF64
}

pub struct DbIndexInfo {
pub:
	name    string
	unique  bool
	columns []string
	// /**
	// 	 *  The key this index enforces; such an index is dropped with its constraint, not `drop index`.
	// 	 *  `None` for a plain index, and on engines that don't tell.
	// 	 */
	key OptionalNullableDbKeyKind
}

// /**  Schemas tab: the databases / schemas the tree shows. Names may use `*` and `?`. */
pub type DbIntrospection = DbIntrospectionSerialize | DbIntrospectionDeserialize

// /**  Schemas tab: the databases / schemas the tree shows. Names may use `*` and `?`. */
pub struct DbIntrospectionDeserialize {
pub:
	all_databases OptionalBool
	databases     OptionalArrayString
	all_schemas   OptionalBool
	schemas       OptionalArrayString
	// /**  A database can replace the source's schema rules with all schemas or a list of exact names. */
	schemas_by_database OptionalMapDbSchemaSelection
	// /**  `pg_catalog`, `information_schema`, `mysql`…, and service databases (`rdsadmin`…). */
	show_system OptionalBool
	// /**  PostgreSQL template databases (`template0`, `template1`). */
	show_templates OptionalBool
	// /**
	// 	 *  Object filter: the tree lists only tables, views, routines and sequences matching
	// 	 *  one of these patterns (`*`, `?`; separated by commas or spaces). Empty: all.
	// 	 */
	object_filter OptionalString
}

// /**  Schemas tab: the databases / schemas the tree shows. Names may use `*` and `?`. */
pub struct DbIntrospectionSerialize {
pub:
	all_databases bool
	databases     []string
	all_schemas   bool
	schemas       []string
	// /**  A database can replace the source's schema rules with all schemas or a list of exact names. */
	schemas_by_database OptionalMapDbSchemaSelection
	// /**  `pg_catalog`, `information_schema`, `mysql`…, and service databases (`rdsadmin`…). */
	show_system bool
	// /**  PostgreSQL template databases (`template0`, `template1`). */
	show_templates bool
	// /**
	// 	 *  Object filter: the tree lists only tables, views, routines and sequences matching
	// 	 *  one of these patterns (`*`, `?`; separated by commas or spaces). Empty: all.
	// 	 */
	object_filter string
}

pub type DbJdbcDriver = DbJdbcDriverSerialize | DbJdbcDriverDeserialize

pub struct DbJdbcDriverDeserialize {
pub:
	id   string
	name string
	// /**  Data source preset id; absent for a generic JDBC profile. */
	vendor       OptionalNullableString
	jars         []string
	class_name   string
	url_template string
}

pub struct DbJdbcDriverSerialize {
pub:
	id   string
	name string
	// /**  Data source preset id; absent for a generic JDBC profile. */
	vendor       OptionalNullableString
	jars         []string
	class_name   string
	url_template string
}

// /**  A table key backed by an index. */
pub enum DbKeyKind {
	primary
	unique
}

pub struct DbMysqlOptions {
pub:
	// /**  Empty: the databases the dump names. */
	database string
	// /**  Runs the remaining statements after an error. */
	force bool
}

// /**  Switches that `mysqldump` turns on by default (`--opt`) only take a flag when turned off. */
pub struct DbMysqldumpOptions {
pub:
	// /**  Empty: every database. */
	databases []string
	// /**  Only with exactly one database. */
	tables           []string
	add_drop_table   bool
	disable_keys     bool
	add_locks        bool
	add_drop_trigger bool
	no_data          bool
	complete_insert  bool
	create_options   bool
	routines         bool
	events           bool
	// /**  A consistent InnoDB snapshot without locks; needs no RELOAD privilege. */
	single_transaction bool
	// /**  Wins over `single_transaction`. */
	lock_all_tables bool
	// /**  `None`: the client has no `--masking-policies`. */
	masking_policies NullableBool
}

// /**  Schema objects other than tables and columns (Go to DDL, Drop). */
pub enum DbObjectKind {
	function
	procedure
	package
	trigger
	sequence
}

// /**  Options tab: session settings applied to every connection. */
pub struct DbOptions {
pub:
	transaction OptionalDbTxMode
	// /**  PostgreSQL `search_path` (unqualified names resolve there). */
	default_schema OptionalString
	// /**  Session time zone (`TimeZone` / `time_zone`); empty keeps the default. */
	time_zone OptionalString
	// /**  Statements run on every new connection. */
	startup_script OptionalString
	// /**  Run `SELECT 1` this often while connected. */
	keep_alive_secs OptionalNullableF64
	// /**  Disconnect after this long without statements (enforced by the UI, which sees the activity). */
	auto_disconnect_secs OptionalNullableF64
	// /**  PostgreSQL: show only the configured database, its schemas right under the data source. */
	single_database OptionalBool
}

// /**  An Oracle package (its procedures and functions are not listed separately). */
pub struct DbPackageInfo {
pub:
	name string
}

// /**  Whether a table's changes are written to the write-ahead log, and whether it outlives the session. */
pub enum DbPersistence {
	permanent
	unlogged
	temporary
}

// /**  Name lists hold `pg_dump` patterns (`*`, `?`, quoted names). */
pub struct DbPgDumpOptions {
pub:
	format         DbDumpFormat
	statements     DbDumpStatements
	content        DbDumpContent
	schemas        []string
	tables         []string
	exclude_tables []string
	// /**  Plain format only: archives get DROP / CREATE at restore. */
	clean         bool
	if_exists     bool
	create        bool
	no_owner      bool
	no_privileges bool
	// /**  Directory format only. */
	jobs f64
}

pub struct DbPgRestoreOptions {
pub:
	content DbDumpContent
	schemas []string
	// /**  Creates the database the archive names; the target is only connected to. */
	create             bool
	clean              bool
	if_exists          bool
	no_owner           bool
	no_privileges      bool
	single_transaction bool
	exit_on_error      bool
	// /**  Ignored with a single transaction, which `pg_restore` cannot split. */
	jobs f64
}

// /**  One operation of a plan; `parent` indexes the plan's node list (roots: `None`). */
pub struct DbPlanNode {
pub:
	parent NullableF64
	// /**  `Full Scan`, `Index Scan`, `Hash Join`… */
	operation string
	// /**  The object it works on and its key details (`table: o;`). */
	params     string
	properties []DbPlanProperty
}

pub struct DbPlanProperty {
pub:
	name  string
	value string
}

// /**
//  *  Advanced tab: a driver property. PostgreSQL: run-time parameters (and
//  *  `application_name`); MySQL: session variables (and `charset`, `collation`);
//  *  SQLite: pragmas. See [`crate::conn`].
//  */
pub struct DbProperty {
pub:
	name  OptionalString
	value OptionalString
}

pub struct DbPsqlOptions {
pub:
	single_transaction bool
	stop_on_error      bool
}

pub struct DbQueryResult {
pub:
	statement string
	columns   []DbResultColumn
	// /**  Cell text; `None` is SQL NULL. Binary values are `0x…` hex. */
	rows [][]NullableString
	// /**  Rows changed by a DML statement (`None` for queries). */
	affected NullableF64
	// /**  More rows exist beyond the limit. */
	has_more   bool
	elapsed_ms NullableF64
	// /**  Until the server's first answer; the rest of `elapsed_ms` is fetching. */
	execution_ms NullableF64
	// /**  Cells of `rows` cut short by [`QueryResult::cap_cells`], in row order. */
	truncated []DbTruncatedCell
}

pub struct DbResultColumn {
pub:
	name      string
	type_name string
}

pub struct DbRoutineInfo {
pub:
	name string
	// /**  `Function` or `Procedure`. */
	kind      DbObjectKind
	arguments string
	// /**  Result type of a function. */
	returns NullableString
}

// /**
//  *  A pending change of the table editor. `key` identifies the row: its primary
//  *  key columns with their original values.
//  */
pub type DbRowEdit = DbRowEditUpdate | DbRowEditInsert | DbRowEditDelete

// /**  A schema object the tree lists by name under a folder of its kind. */
pub struct DbSchemaObject {
pub:
	// /**  `stage`, `stream`, `task`, `pipe`, `fileFormat`. */
	kind string
	name string
	// /**  What the list says about it (a stage's type, a stream's table, a task's schedule). */
	detail string
}

// /**  A schema's routines (procedures and functions), packages and sequences. */
pub struct DbSchemaObjects {
pub:
	routines  []DbRoutineInfo
	packages  []DbPackageInfo
	sequences []DbSequenceInfo
	// /**  Objects of kinds only some databases have (Snowflake stages, streams, tasks…). */
	others OptionalArrayDbSchemaObject
}

pub struct DbSchemaSelection {
pub:
	all   OptionalBool
	names OptionalArrayString
}

pub struct DbSequenceInfo {
pub:
	name      string
	data_type string
}

// /**  What a Snowflake session computes with and acts as, and what it may switch to. */
pub struct DbSessionContext {
pub:
	// /**  Empty: no warehouse is in use. */
	warehouse  string
	role       string
	warehouses []string
	roles      []string
}

// /**
//  *  Snowflake connection settings beyond the shared ones: the account identifier is
//  *  [`DataSource::host`], the schema [`DbOptions::default_schema`].
//  */
pub struct DbSnowflake {
pub:
	warehouse OptionalString
	role      OptionalString
	auth      OptionalDbSnowflakeAuth
	// /**
	// 	 *  PEM private key of [`DbSnowflakeAuth::KeyPair`]; `~/` is the home directory. Only the
	// 	 *  path is stored: the key is read from the file at each login.
	// 	 */
	private_key_file OptionalString
}

// /**
//  *  How a Snowflake data source signs in. The data source's one saved secret is what the
//  *  method needs: the private key's passphrase, the password, or the token.
//  */
pub enum DbSnowflakeAuth {
	key_pair
	password
	token
	o_auth
	browser
}

pub struct DbSortKey {
pub:
	column     string
	descending bool
}

// /**  What introspection has read of a data source. */
pub struct DbSourceCatalog {
pub:
	databases OptionalArrayDbCatalogDatabase
}

// /**  A user folder grouping data sources in one project's Database tree. */
pub type DbSourceFolder = DbSourceFolderSerialize | DbSourceFolderDeserialize

// /**  A user folder grouping data sources in one project's Database tree. */
pub struct DbSourceFolderDeserialize {
pub:
	id   string
	name string
	// /**  Reserved for nested folders; the first UI version only creates root folders. */
	parent  OptionalNullableString
	order   f64
	sources []string
}

// /**  A user folder grouping data sources in one project's Database tree. */
pub struct DbSourceFolderSerialize {
pub:
	id   string
	name string
	// /**  Reserved for nested folders; the first UI version only creates root folders. */
	parent  OptionalNullableString
	order   f64
	sources []string
}

// /**  Connect through an SSH tunnel: the database host and port are reached from `host`. */
pub struct DbSsh {
pub:
	enabled OptionalBool
	// /**  A Settings › SSH Configurations id to connect with; empty = the fields below. */
	config OptionalString
	// /**  Host name, or a `Host` alias of `~/.ssh/config` with [`DbSshAuth::OpenSsh`]. */
	host OptionalString
	port OptionalNullableF64
	user OptionalString
	auth OptionalSshAuth
	// /**  Private key for [`DbSshAuth::KeyPair`]; `~/` is the home directory. */
	key_file OptionalString
	// /**  Keep the SSH password / key passphrase in the saved passwords. */
	save_secret OptionalBool
}

pub enum DbSslMode {
	disable
	prefer
	require
	verify_ca
	verify_full
}

// /**  One statement of a console run. */
pub struct DbStatementOutcome {
pub:
	statement SqlStatement
	result    NullableDbQueryResult
	error     NullableString
}

pub struct DbTableDetails {
pub:
	// /**  The table's comment; `None` when it has none, or the engine keeps no comments. */
	comment      OptionalNullableString
	columns      []DbColumnInfo
	indexes      []DbIndexInfo
	foreign_keys []DbForeignKey
	triggers     []DbTriggerInfo
	// /**  The role owning the table (PostgreSQL); `None` where the schema owns its tables. */
	owner OptionalNullableString
	// /**  The table's tablespace, the database's default one when it names none (PostgreSQL). */
	tablespace OptionalNullableString
	// /**
	// 	 *  The table access method (PostgreSQL's `heap`, …); `None` for a partitioned table, and on
	// 	 *  the engines without one.
	// 	 */
	access_method OptionalNullableString
	// /**
	// 	 *  The storage parameters set on the table, as `(name, value)`: PostgreSQL's reloptions,
	// 	 *  its TOAST table's prefixed `toast.`. `None` on the engines without any.
	// 	 */
	storage_options OptionalNullableArrayDbTableDetailsStorageOptionsValueItem
	// /**  The partition key (`RANGE (created)`); `None` when the table isn't partitioned. */
	partitioning OptionalNullableString
	// /**  Whether the table is logged, unlogged or temporary (PostgreSQL). */
	persistence OptionalNullableDbPersistence
}

// /**
//  *  One object privilege on a table: `grantee` may run `privilege` (`SELECT`, …), granted
//  *  by `grantor` (unknown on MySQL), and may grant it on when `grantable`.
//  */
pub struct DbTableGrant {
pub:
	grantee   string
	grantor   NullableString
	privilege string
	grantable bool
}

pub struct DbTableInfo {
pub:
	name string
	kind DbTableKind
	// /**  The table's or view's comment; `None` when it has none, or the engine keeps no comments. */
	comment OptionalNullableString
}

pub enum DbTableKind {
	table
	view
	materialized_view
}

pub struct DbTablePage {
pub:
	result  DbQueryResult
	details DbTableDetails
	offset  NullableF64
}

pub enum DbTool {
	pg_dump
	pg_restore
	psql
	mysqldump
	mysql
}

// /**  An installed copy of a tool. */
pub struct DbToolInstall {
pub:
	path string
	// /**  First line of `--version`, e.g. `pg_dump (PostgreSQL) 17.2`. */
	version string
}

// /**  A run of a client tool: which one, the file it writes or reads, and its options. */
pub type DbToolJob = DbToolJobVariant1
	| DbToolJobVariant2
	| DbToolJobVariant3
	| DbToolJobVariant4
	| DbToolJobVariant5

// /**  A line the tool wrote. */
pub struct DbToolLine {
pub:
	stderr bool
	text   string
}

pub struct DbTriggerInfo {
pub:
	name string
	// /**  `before`, `after`, `instead of`. */
	timing string
	// /**  `insert`, `update or delete`… */
	events string
}

// /**  A cell of a [`QueryResult`] whose text was cut to a prefix. */
pub struct DbTruncatedCell {
pub:
	row    f64
	column f64
	// /**  Length of the whole value in UTF-16 code units (what a JavaScript string counts). */
	length f64
	// /**
	// 	 *  FNV-1a (32 bits) of the whole value's UTF-16 code units, each taken as one 16-bit step,
	// 	 *  so a client that reads the value again can tell whether it is the one that was cut.
	// 	 */
	hash f64
}

// /**  Transaction control of the data source's consoles. */
pub enum DbTxMode {
	auto
	manual
}

pub type DbVisibilityChange = DbVisibilityChangeDatabases
	| DbVisibilityChangeSchemas
	| DbVisibilityChangeDatabaseSchemas

pub struct DbWorkspaceJoinColumn {
pub:
	relation f64
	column   string
}

pub struct DbWorkspaceJoinCondition {
pub:
	// /**  The right relation is the next table in the chain. */
	left         DbWorkspaceJoinColumn
	right_column string
}

pub struct DbWorkspaceJoinPlan {
pub:
	tables []DbWorkspaceJoinRelation
	joins  []DbWorkspaceJoinCondition
	// /**  None expands all relations in FROM/JOIN order. */
	projection NullableArrayDbWorkspaceJoinProjection
}

pub struct DbWorkspaceJoinProjection {
pub:
	relation f64
	// /**  None expands this relation's columns in source order. */
	column NullableString
}

pub struct DbWorkspaceJoinRelation {
pub:
	source_id string
	database  string
	schema    string
	table     string
}

// /**  What a session's adapter supports, for enabling actions. */
pub struct DebugCapabilities {
pub:
	restart_frame        bool
	step_in_targets      bool
	function_breakpoints bool
	data_breakpoints     bool
	// /**  `setVariable` or `setExpression`. */
	set_value                   bool
	conditional_breakpoints     bool
	hit_conditional_breakpoints bool
	log_points                  bool
	// /**  HotSwap ("Reload Changed Classes"): java-debug's `redefineClasses` request. */
	hot_code_replace bool
	// /**
	// 	 *  The session debugs a JVM, so it has a Memory view; [`DebugManager::jvm_memory_classes`]
	// 	 *  says why when it has no data (platform, remote JVM, ...).
	// 	 */
	jvm_memory bool
	// /**
	// 	 *  The session has a JVM inspector: instances, fields and referrers while suspended. Can
	// 	 *  change during the session ([`ide_core::event::DebugEvent::Capabilities`]).
	// 	 */
	jvm_instances bool
	// /**  The session can be asked for a heap dump ([`DebugManager::jvm_heap_dump`]). */
	jvm_heap bool
	// /**
	// 	 *  The session debugs a page in a browser: js-debug's requests for pages apply
	// 	 *  ([`DebugManager::js_set_custom_breakpoints`]).
	// 	 */
	js_page bool
	// /**  The adapter evaluates expressions while the program runs, without a stack frame. */
	live_evaluate bool
	// /**
	// 	 *  A stream chain can be traced while the program runs it ([`DebugManager::stream_trace`]).
	// 	 *  Can change during the session, like `jvm_instances`.
	// 	 */
	stream_trace bool
	// /**  The program's raw memory can be read ([`DebugManager::read_memory`]): the Memory View. */
	read_memory bool
	// /**  The program's machine code can be disassembled ([`DebugManager::disassemble`]): the Disassembly view. */
	disassemble bool
	// /**  Steps can move by one instruction ([`DebugManager::step_instruction`]). */
	instruction_stepping bool
}

// /**  A completion the adapter offers for an expression (DAP `completions`). */
pub struct DebugCompletion {
pub:
	label string
	// /**  What to insert, when it differs from `label`. */
	text NullableString
	// /**  DAP item type: `method`, `field`, `variable`, `class`, `keyword`, … */
	kind      NullableString
	detail    NullableString
	sort_text NullableString
}

pub type DebugEvent = DebugEventStarted
	| DebugEventInitialized
	| DebugEventStopped
	| DebugEventContinued
	| DebugEventOutput
	| DebugEventThread
	| DebugEventProgramInput
	| DebugEventBreakpointsChanged
	| DebugEventTerminated
	| DebugEventExited
	| DebugEventHotCodeReplace
	| DebugEventFlutterAppStarted
	| DebugEventFlutterVmService
	| DebugEventFlutterNavigate
	| DebugEventCapabilities
	| DebugEventInvalidated
	| DebugEventJvmBackend
	| DebugEventJsNetwork
	| DebugEventJsNetworkUnavailable

// /**  A debug adapter session. */
pub type DebugSessionId = f64

// /**  Build, Execution, Deployment › Debugger (+ Data Views, Stepping, Python Debugger). */
pub struct DebuggerSettings {
pub:
	show_on_breakpoint      OptionalBool
	focus_app_on_breakpoint OptionalBool
	hide_on_termination     OptionalBool
	// /**  A breakpoint or exception hit brings the Debug tool window's Threads & Variables tab to the front. */
	variables_on_breakpoint OptionalBool
	breakpoints_any_file    OptionalBool
	// /**  While suspended, hovering the start of a line shows a Run to Cursor button. */
	run_to_cursor_inlay OptionalBool
	inline_values       OptionalBool
	// /**  Data Views: list variables by name instead of the adapter's order. */
	sort_values OptionalBool
	// /**  Data Views: evaluate watches while the program runs, where the debugger can (JavaScript). */
	live_watches  OptionalBool
	value_tooltip OptionalBool
	// /**  While suspended, selecting an expression shows its value. */
	value_tooltip_on_selection OptionalBool
	value_tooltip_delay        OptionalF64
	// /**  Stepping: do not step into library code (debugpy `justMyCode`, js-debug `skipFiles`). */
	skip_library_code OptionalBool
	// /**  JavaScript: debugging a dev server (`vite`, `next dev`) also opens its page in a browser session. */
	debug_server_page OptionalBool
	// /**  Flutter: saving a Dart file of a running debug session hot reloads the app. */
	flutter_hot_reload_on_save OptionalBool
	// /**  Java: whether to reload changed classes into running debug sessions after compilation. */
	hot_swap_after_compile OptionalHotSwapPolicy
	python                 OptionalPythonDebuggerSettings
}

// /**  An editor decoration. */
pub struct Decoration {
pub:
	range Range
	style string
	hover NullableString
	after NullableString
	// /**
	// 	 *  Markdown rendered in the editor's hover card (API 1.16); `hover` is the
	// 	 *  plain-text fallback shown when this is absent.
	// 	 */
	markdown_hover NullableString
	// /**  The item's own colors (API 1.17 `set-styled`), validated `#rrggbb` / `#rrggbbaa`. */
	colors OptionalNullableDecorationColors
}

// /**  Colors of a styled editor decoration (API 1.17). */
pub struct DecorationColors {
pub:
	foreground NullableString
	background NullableString
}

// /**  A plugin-owned editor or project-tree decoration set for one file. */
pub struct DecorationSet {
pub:
	root   IpcPath
	path   IpcPath
	set_id string
	tree   bool
	items  []Decoration
	file   NullableFileDecoration
}

pub struct DefaultPushTarget {
pub:
	selection    PushSelection
	set_upstream bool
}

// /**  A deleted local branch, enough to restore it (IDEA's "Restore" notification action). */
pub type DeletedBranch = DeletedBranchSerialize | DeletedBranchDeserialize

// /**  A deleted local branch, enough to restore it (IDEA's "Restore" notification action). */
pub struct DeletedBranchDeserialize {
pub:
	name string
	// /**  The commit the branch pointed at. */
	tip string
	// /**  Its upstream (`origin/x`), restored with it. */
	upstream NullableString
	// /**  Configured remote and source branch, if the upstream is remote. */
	remote_upstream OptionalNullableUpstreamTracking
	// /**  Tip that Git compared the deleted branch with when deciding it was unmerged. */
	unmerged_base OptionalNullableString
	// /**  Git required a force delete because the branch was not fully merged. */
	unmerged bool
}

// /**  A deleted local branch, enough to restore it (IDEA's "Restore" notification action). */
pub struct DeletedBranchSerialize {
pub:
	name string
	// /**  The commit the branch pointed at. */
	tip string
	// /**  Its upstream (`origin/x`), restored with it. */
	upstream NullableString
	// /**  Configured remote and source branch, if the upstream is remote. */
	remote_upstream OptionalNullableUpstreamTracking
	// /**  Tip that Git compared the deleted branch with when deciding it was unmerged. */
	unmerged_base OptionalNullableString
	// /**  Git required a force delete because the branch was not fully merged. */
	unmerged bool
}

pub struct DeletedFile {
pub:
	path IpcPath
	id   string
}

// /**  A deleted tag, enough to restore it (Restore in the tag-deleted notification). */
pub struct DeletedTag {
pub:
	name string
	// /**  What the tag pointed at: its tag object (annotated tags) or commit. */
	target string
}

// /**
//  *  Paths and contents captured for one delete operation. Directory history is
//  *  intentionally broader and can contain paths deleted in an earlier operation.
//  */
pub struct DeletionUndo {
pub:
	directories []IpcPath
	files       []DeletedFile
	skipped     []IpcPath
}

pub struct Dependency {
pub:
	id          string
	name        string
	description string
}

pub struct DependencyGroup {
pub:
	name  string
	items []Dependency
}

// /**  A plugin another one requires. */
pub struct DependencyInfo {
pub:
	id string
	// /**  The installed plugin's name, when it is installed. */
	name NullableString
	// /**  The requirement as written (`^0.2`). */
	version  NullableString
	optional bool
	state    DependencyState
}

// /**  Dependency scope for a module dependency or project library (IDEA's Modules › Dependencies). */
pub enum DependencyScope {
	compile
	test
	runtime
	provided
}

// /**  How one dependency stands right now, for the plugin details page. */
pub enum DependencyState {
	satisfied
	missing
	disabled
	version
	blocked
}

pub struct DependencyUpdate {
pub:
	latest      string
	replacement string
}

pub struct DependencyVersions {
pub:
	dependency ManifestDependency
	versions   []string
	update     NullableDependencyUpdate
}

// /**  A plugin that needs another one. */
pub struct DependentInfo {
pub:
	id   string
	name string
	// /**  Switched off by the user: disabling the plugin it needs changes nothing for it. */
	enabled bool
}

// /**  Where a local file is deployed. */
pub struct DeployedPath {
pub:
	server      string
	remote_path string
	web_url     NullableString
}

// /**
//  *  Mapping eligibility uses a common synthetic server root: mapping and exclusion
//  *  paths are both relative to that root, so checking never opens a connection.
//  */
pub struct DeploymentCoverage {
pub:
	server  string
	paths   []string
	skipped []TransferError
}

// /**  Named set of deployment servers that files are uploaded to together. */
pub struct DeploymentGroup {
pub:
	id   OptionalString
	name OptionalString
	// /**  [`DeploymentServer::id`]s, in upload order. */
	servers OptionalArrayString
}

// /**  Local files to compare with a deployment server (Sync with Deployed). */
pub struct DeploymentLaunch {
pub:
	// /**  Deployment server id. */
	server string
	paths  []IpcPath
}

pub struct DeploymentMapping {
pub:
	// /**  Project-relative folder, or absolute inside the project; empty = the project root. */
	local OptionalString
	// /**  Remote folder, relative to the server root (a leading `/` is the root too). */
	deployment OptionalString
	// /**  Web path, relative to the server's URL. */
	web OptionalString
}

// /**  Resolved root and project mappings of the Remote Host browser. */
pub struct DeploymentRoot {
pub:
	root     string
	mappings []ResolvedMapping
}

// /**  A deployment filesystem and how project folders map onto it. */
pub struct DeploymentServer {
pub:
	kind OptionalDeploymentType
	id   OptionalString
	name OptionalString
	// /**  [`SshConfiguration::id`]. */
	ssh_config OptionalString
	// /**  FTP / FTPS servers. */
	ftp OptionalFtpConnection
	// /**  Absolute remote folder the mappings are relative to; empty = the login directory. */
	root_path OptionalString
	// /**  Web server URL of the root (Open in Browser on the deployed file). */
	web_url  OptionalString
	mappings OptionalArrayDeploymentMapping
	// /**  Remote paths (relative to the root) never touched. */
	excluded_paths OptionalArrayString
}

// /**  Build, Execution, Deployment › Deployment (and its Options page). */
pub struct DeploymentSettings {
pub:
	servers OptionalArrayDeploymentServer
	// /**  Server groups: Upload to… on a group uploads to each of its servers. */
	groups OptionalArrayDeploymentGroup
	// /**  Server used by Upload / Download / Sync and automatic upload; empty = none. */
	default_server OptionalString
	auto_upload    OptionalAutoUpload
	// /**  Delete remote files when their local file is deleted (automatic upload). */
	delete_remote OptionalBool
	// /**  Keep local modification times on uploaded files. */
	preserve_timestamps OptionalBool
	// /**  File names never uploaded or downloaded (`*` and `?` wildcards; `;`-separated in the UI). */
	exclude OptionalArrayString
}

pub enum DeploymentType {
	sftp
	ftp
	ftps
	local
}

pub struct Diagnostic {
pub:
	range    Range
	severity Severity
	message  string
	// /**  Producer, e.g. `rust-analyzer`, `eslint`. */
	source      NullableString
	code        NullableString
	unnecessary OptionalBool
	deprecated  OptionalBool
	// /**
	// 	 *  Language server (or tool) that reported it, e.g. `basedpyright`; `source`
	// 	 *  is what the producer calls itself. Inspection profiles key on this.
	// 	 */
	server OptionalNullableString
}

pub struct DiffEntry {
pub:
	mode string
	// /**  The recorded commit for a gitlink, independent of the parent's object database. */
	gitlink NullableString
}

pub struct DiffEntryRequest {
pub:
	path IpcPath
	rev  string
}

// /**  The two files of a command-line diff (`openidea diff a.txt b.txt`), both sides editable. */
pub struct DiffFilesLaunch {
pub:
	left  IpcPath
	right IpcPath
}

// /**  The diff a diff window shows (IDEA's "Show Diff in New Window"), from the UI's `DiffData`. */
pub type DiffLaunch = DiffLaunchSerialize | DiffLaunchDeserialize

// /**  The diff a diff window shows (IDEA's "Show Diff in New Window"), from the UI's `DiffData`. */
pub struct DiffLaunchDeserialize {
pub:
	// /**  Absolute path of the file (the right side's path). */
	path   string
	left   DiffSideDeserialize
	middle OptionalNullableDiffSideDeserialize
	right  DiffSideDeserialize
	// /**  0-based line to reveal. */
	line      OptionalNullableF64
	line_side OptionalNullableDiffLineSide
	col       OptionalNullableF64
	chain     OptionalNullableArrayDiffLaunchDeserialize
}

// /**  The diff a diff window shows (IDEA's "Show Diff in New Window"), from the UI's `DiffData`. */
pub struct DiffLaunchSerialize {
pub:
	// /**  Absolute path of the file (the right side's path). */
	path   string
	left   DiffSideSerialize
	middle OptionalNullableDiffSideSerialize
	right  DiffSideSerialize
	// /**  0-based line to reveal. */
	line      OptionalNullableF64
	line_side OptionalNullableDiffLineSide
	col       OptionalNullableF64
	chain     OptionalNullableArrayDiffLaunchSerialize
}

pub enum DiffLineSide {
	left
	middle
	right
}

// /**  One side of a diff window's comparison (the UI's `DiffSide`, `diffInput.ts`). */
pub type DiffSide = DiffSideSerialize | DiffSideDeserialize

// /**  One side of a diff window's comparison (the UI's `DiffSide`, `diffInput.ts`). */
pub type DiffSideDeserialize = DiffSideDeserializeRev
	| DiffSideDeserializeWorktree
	| DiffSideDeserializeFile
	| DiffSideDeserializeText
	| DiffSideDeserializeHistory

// /**  One side of a diff window's comparison (the UI's `DiffSide`, `diffInput.ts`). */
pub type DiffSideSerialize = DiffSideSerializeRev
	| DiffSideSerializeWorktree
	| DiffSideSerializeFile
	| DiffSideSerializeText
	| DiffSideSerializeHistory

pub struct DirectoryCompareEntry {
pub:
	path       string
	status     DirectoryCompareStatus
	left_kind  NullableEntryKind
	right_kind NullableEntryKind
	left_link  OptionalNullableString
	right_link OptionalNullableString
	// /**  File sizes in bytes; directories and symlinks have none. */
	left_size  OptionalNullableF64
	right_size OptionalNullableF64
	// /**  Last modification, milliseconds since the Unix epoch. */
	left_modified  OptionalNullableF64
	right_modified OptionalNullableF64
}

// /**  What makes two files equal (IDEA's "Compare by"). */
pub enum DirectoryCompareMode {
	content
	text
	size
	size_and_timestamp
}

pub struct DirectoryCompareProgress {
pub:
	scanned    f64
	compared   f64
	total      NullableF64
	bytes_read NullableF64
	path       string
}

pub enum DirectoryCompareStatus {
	left_only
	right_only
	different
	equal
}

// /**  Changes under a folder (Show History on a directory). */
pub type DirectoryHistory = DirectoryHistorySerialize | DirectoryHistoryDeserialize

// /**  Changes under a folder (Show History on a directory). */
pub struct DirectoryHistoryDeserialize {
pub:
	// /**  Snapshots of files under the folder and labels, newest first. */
	entries []HistoryEntryDeserialize
	// /**  Files with history that no longer exist on disk. */
	deleted []IpcPath
}

// /**  Changes under a folder (Show History on a directory). */
pub struct DirectoryHistorySerialize {
pub:
	// /**  Snapshots of files under the folder and labels, newest first. */
	entries []HistoryEntrySerialize
	// /**  Files with history that no longer exist on disk. */
	deleted []IpcPath
}

// /**  One row's synchronisation, applied by [`DirectorySyncOperation`] batches. */
pub enum DirectorySyncAction {
	copy_to_left
	copy_to_right
	delete_left
	delete_right
}

pub struct DirectorySyncFailure {
pub:
	path    string
	action  DirectorySyncAction
	message string
}

pub struct DirectorySyncOperation {
pub:
	// /**  Relative to both comparison roots. */
	path   string
	action DirectorySyncAction
	// /**  A copy may replace what is already at the destination (confirmed by the user). */
	overwrite bool
}

pub struct DirectorySyncProgress {
pub:
	done  f64
	total f64
	path  string
}

// /**  See [`IdeEvent::Direnv`]. */
pub type DirenvStatus = DirenvStatusNotInstalled
	| DirenvStatusBlocked
	| DirenvStatusFailed
	| DirenvStatusChanged

pub struct DiscoveredProject {
pub:
	path          IpcPath
	root          IpcPath
	relative_path string
}

// /**  Checking out remote `origin/x` while local `x` has commits `origin/x` lacks. */
pub enum DivergedLocal {
	rebase
	reset
}

// /**  An open document buffer. */
pub type DocId = f64

// /**  Whether docker can be used, and why not. */
pub type DockerAvailability = DockerAvailabilityReady
	| DockerAvailabilityNotInstalled
	| DockerAvailabilityDaemonDown

pub struct DockerConnection {
pub:
	id       string
	name     string
	endpoint DockerEndpoint
	// /**  Whether the user explicitly disconnected this connection in Services. */
	disconnected OptionalBool
}

pub struct DockerContainer {
pub:
	id      string
	name    string
	image   string
	command string
	// /**  `running`, `exited`, `paused`, `created`, `restarting`, `removing`, `dead`. */
	state string
	// /**  Human status, e.g. `Up 2 hours (healthy)`. */
	status     string
	ports      string
	created_at string
	// /**  `com.docker.compose.project` label. */
	compose_project NullableString
	compose_service NullableString
	// /**  `com.docker.compose.project.working_dir` label. */
	compose_working_dir NullableString
	// /**  `com.docker.compose.project.config_files` label (comma-separated in docker). */
	compose_files []string
	// /**  Mounted volume names or host paths reported by `docker ps` (`Mounts`). */
	mounts OptionalArrayString
	// /**  Connected network names reported by `docker ps` (`Networks`). */
	networks OptionalArrayString
	// /**  User and tool labels assigned to the container. */
	labels OptionalMapString
}

// /**  Live resource metrics returned by `docker stats --no-stream --no-trunc --format '{{json .}}'`. */
pub struct DockerContainerStats {
pub:
	cpu_perc  string
	mem_usage string
	mem_perc  string
	net_io    string
	block_io  string
	pids      string
}

// /**  Which daemon a docker command talks to. */
pub type DockerEndpoint = DockerEndpointDefault
	| DockerEndpointSocket
	| DockerEndpointTcp
	| DockerEndpointContext
	| DockerEndpointSsh

// /**  One relevant `docker events` entry. */
pub struct DockerEvent {
pub:
	// /**  `container`, `image`, `volume`, `network`. */
	object string
	action string
	id     string
	name   NullableString
}

pub struct DockerImage {
pub:
	id string
	// /**  `<none>` for dangling images. */
	repository    string
	tag           string
	size          string
	created_since string
}

// /**  One layer in `docker image history --no-trunc --format '{{json .}}'`. */
pub struct DockerImageLayer {
pub:
	id            string
	created_by    string
	size          string
	created_since string
	created_at    string
	comment       string
}

// /**  A line of `docker logs` output. */
pub struct DockerLogLine {
pub:
	stderr bool
	text   string
}

pub struct DockerNetwork {
pub:
	id              string
	name            string
	driver          string
	scope           string
	compose_project NullableString
	created_at      OptionalString
	ipv6            OptionalBool
	internal        OptionalBool
	labels          OptionalMapString
}

pub enum DockerObject {
	container
	image
	volume
	network
}

// /**  Process table returned by `docker top <container>`. */
pub struct DockerProcessList {
pub:
	titles    []string
	processes [][]string
}

// /**  A registry to log in to (Docker Hub, GHCR, a private one). The password is stored separately. */
pub struct DockerRegistry {
pub:
	id   string
	name string
	// /**  `docker.io`, `ghcr.io`, `registry.example.com:5000`. */
	address  string
	username OptionalString
}

pub struct DockerSettings {
pub:
	connections OptionalArrayDockerConnection
	registries  OptionalArrayDockerRegistry
}

// /**  Everything the Services tree shows, fetched in one go. */
pub struct DockerSnapshot {
pub:
	availability DockerAvailability
	// /**  The docker executable in use, e.g. for `docker exec -it` in a terminal. */
	executable NullableString
	containers []DockerContainer
	images     []DockerImage
	volumes    []DockerVolume
	networks   []DockerNetwork
	// /**  Lists that failed although the daemon answered (shown, not fatal). */
	errors []string
	// /**  Global CLI options selecting the connection's daemon (for `docker exec` in a terminal). */
	global_args OptionalArrayString
}

pub struct DockerVolume {
pub:
	name            string
	driver          string
	mountpoint      string
	compose_project NullableString
	scope           OptionalString
	labels          OptionalMapString
}

// /**  Local changes accepted by the editor's shared document model. */
pub struct DocumentChanged {
pub:
	path string
	// /**
	// 	 *  The open project `path` is relative to, set when the event is handed to a plugin
	// 	 *  (the editor posts the absolute path and `null`).
	// 	 */
	project      NullableString
	base_version f64
	version      f64
	changes      []DocumentTextChange
}

// /**  A color a server found in a document (`textDocument/documentColor`); components are 0–1. */
pub struct DocumentColor {
pub:
	range  Range
	red    NullableF64
	green  NullableF64
	blue   NullableF64
	alpha  NullableF64
	server ServerId
}

// /**  Encoding and BOM currently applied to an open document. */
pub struct DocumentEncoding {
pub:
	encoding string
	has_bom  bool
}

// /**  What the UI needs to show an opened document. */
pub struct DocumentInfo {
pub:
	id          DocId
	path        IpcPath
	text        string
	version     f64
	language    LanguageId
	encoding    string
	has_bom     bool
	line_ending LineEnding
	read_only   bool
	dirty       bool
	// /**
	// 	 *  Whether "Reload with Encoding" can re-decode this document's source
	// 	 *  bytes: true for files and virtual documents the backend can re-read
	// 	 *  (archive entries, JDT sources with an editable attachment encoding,
	// 	 *  Git revisions); false for server-generated content (decompiled code).
	// 	 */
	can_reload_encoding bool
	// /**
	// 	 *  Marks files above `ide_vfs::LARGE_FILE_THRESHOLD` for reduced editor
	// 	 *  features such as disabling language servers and folding.
	// 	 */
	large OptionalBool
	// /**  Effective `.editorconfig` properties, when any section applies. */
	editorconfig OptionalNullableEditorConfigProps
	// /**
	// 	 *  Set for read-only virtual documents (library classes a language server
	// 	 *  provides, e.g. `jdt://…`); `path` then holds the same URI.
	// 	 */
	uri OptionalNullableString
	// /**
	// 	 *  CodeMirror mode replacing the language's own one (an Angular project's
	// 	 *  HTML templates).
	// 	 */
	ui_mode OptionalNullableString
}

// /**  The language and CodeMirror mode a file is shown with, like `DocumentInfo`. */
pub struct DocumentLanguage {
pub:
	language LanguageId
	// /**  CodeMirror mode replacing the language's own one (`DocumentInfo::ui_mode`). */
	ui_mode OptionalNullableString
}

// /**
//  *  A link in a document (`textDocument/documentLink`): an HTML `href`, a
//  *  Markdown link, an `#include`, a JSON `$schema`…
//  */
pub struct DocumentLink {
pub:
	range Range
	// /**  A `file:` target. */
	path NullableString
	// /**  The `#fragment` of a `file:` target (`L12`, `L12,5`, a heading or element id). */
	fragment NullableString
	// /**  Any other target (`https:`, …). */
	url     NullableString
	tooltip NullableString
}

// /**  One UTF-16 replacement in a locally edited editor document. */
pub struct DocumentTextChange {
pub:
	from   f64
	to     f64
	insert string
}

// /**  One file of a [`remote_download_local`] transfer starting: `done` of `total` files are finished. */
pub struct DownloadProgress {
pub:
	path  string
	done  f64
	total f64
}

pub struct DuplicateGroup {
pub:
	tokens f64
	// /**  Lines of the first fragment. */
	lines     f64
	language  LanguageId
	fragments []Fragment
}

pub struct DuplicateOptions {
pub:
	// /**  Shortest duplicate reported, in tokens. */
	min_tokens f64
	// /**  Treat all identifiers as equal (finds copies with renamed variables). */
	anonymize_identifiers bool
	// /**  Treat all literals as equal. */
	anonymize_literals bool
}

pub struct DuplicatesReport {
pub:
	groups []DuplicateGroup
	// /**  Files tokenised (files without a grammar are skipped). */
	files  f64
	tokens f64
	// /**  More groups were found than reported. */
	truncated  bool
	cancelled  bool
	elapsed_ms f64
}

// /**  An item of a frontend-listed menu slot. */
pub struct DynamicItem {
pub:
	action string
	arg    NullableString
	label  string
	// /**  Drawn with a check mark in this state; `None` for a plain item. */
	checked OptionalNullableBool
}

pub struct EditableArgument {
pub:
	name          string
	documentation NullableString
	// /**  How to edit it: `string`, `int`, `double`, `bool` or `enum`. */
	field_type string
	// /**  The literal value in the code (only while `has_argument`); an expression has `display_value`. */
	value               NullableNullableArgumentValueValue
	has_argument        OptionalBool
	default_value       NullableNullableArgumentValueValue
	display_value       NullableString
	is_required         OptionalBool
	is_nullable         OptionalBool
	is_deprecated       OptionalBool
	is_editable         OptionalBool
	not_editable_reason NullableString
	// /**  An enum's values, as `EnumName.value`. */
	options NullableArrayString
}

// /**
//  *  The arguments the Flutter Property Editor edits: those of the widget (or other) call at a
//  *  position, as the Dart server's `dart/textDocument/editableArguments` reports them.
//  */
pub struct EditableArguments {
pub:
	// /**  The widget's (or callee's) name. */
	name          NullableString
	documentation NullableString
	arguments     []EditableArgument
}

// /**  Editor › General › Appearance. */
pub struct EditorAppearanceSettings {
pub:
	caret_blinking OptionalBool
	// /**  Blink period in ms. */
	caret_blink_period OptionalF64
	// /**  Fade the caret in and out instead of toggling it; rounds its corners. */
	smooth_caret_blinking OptionalBool
	block_caret           OptionalBool
	// /**  Animate the caret between positions when it is moved. */
	smooth_caret_movement OptionalBool
	// /**  Smooth caret movement curve: `snappy` | `gliding`. */
	caret_movement_style OptionalString
	line_numbers         OptionalBool
	// /**  Gutter numbering: `absolute` | `relative` | `hybrid` (absolute on the caret line, distances elsewhere). */
	line_number_mode  OptionalString
	method_separators OptionalBool
	// /**  Sub-options of `editor.showWhitespace`. */
	whitespace_leading  OptionalBool
	whitespace_inner    OptionalBool
	whitespace_trailing OptionalBool
	indent_guides       OptionalBool
	// /**  Colour indent guides by depth (`--syn-rainbow-*`), while `indent_guides` is on. */
	rainbow_indent_guides OptionalBool
	// /**  Right margin and visual guides from Code Style. */
	hard_wrap_guides OptionalBool
	intention_bulb   OptionalBool
	// /**
	// 	 *  Draw doc comments (Javadoc, KDoc, JSDoc, rustdoc) as rendered documentation
	// 	 *  instead of their source, as IDEA's option of the same name. View › Active
	// 	 *  Editor › Render Documentation Comments overrides this for one editor.
	// 	 */
	render_doc_comments OptionalBool
	// /**  Distraction Free Mode: width of the centred text column, in characters. */
	distraction_free_width OptionalF64
}

// /**
//  *  Effective EditorConfig properties of one file. `None` = not specified
//  *  (or `unset`), so the IDE setting applies.
//  */
pub struct EditorConfigProps {
pub:
	indent_style NullableIndentStyle
	// /**  Columns per indentation level (`indent_size = tab` resolves to `tab_width`). */
	indent_size NullableF64
	tab_width   NullableF64
	end_of_line NullableLineEnding
	// /**
	// 	 *  `utf-8`, `utf-8-bom`, `utf-16le`, `utf-16be`, `latin1` or an encoding
	// 	 *  Settings › Editor › File Encodings lists (`iso-8859-15`, `windows-1252`, `gbk`, …).
	// 	 */
	charset                  NullableString
	trim_trailing_whitespace NullableBool
	insert_final_newline     NullableBool
	max_line_length          NullableF64
}

// /**  Editor › General (mouse, scrolling, soft wraps, virtual space, saving). */
pub struct EditorGeneralSettings {
pub:
	// /**  Change font size with ⌘ + mouse wheel. */
	wheel_zoom OptionalBool
	// /**  Scope of ⌘ + mouse wheel font zoom: `active` editor | `all` editors. */
	wheel_zoom_scope            OptionalString
	markdown_image_folder       OptionalString
	markdown_image_name_pattern OptionalString
	// /**  Drag-and-drop of selected text inside the editor. */
	drag_and_drop OptionalBool
	// /**  When the caret moves out of view: `minimize` scrolling | `center` the caret line. */
	caret_scroll OptionalString
	// /**  Glob patterns (`;`-separated) of files soft-wrapped when `editor.softWrap` is on. */
	soft_wrap_files OptionalString
	// /**  Wrapped parts keep the original line's indent. */
	soft_wrap_indent OptionalBool
	// /**  Show virtual space at the file bottom. */
	scroll_past_end OptionalBool
	// /**  Remove trailing spaces on save from: `modified` lines | `all` lines. */
	strip_trailing_scope OptionalString
	// /**  Keep trailing spaces on the caret line when stripping. */
	keep_trailing_on_caret_line OptionalBool
	remove_trailing_blank_lines OptionalBool
	// /**  Copy as rich text (HTML with syntax colours) by default. */
	rich_text_copy OptionalBool
	// /**  Gutter › Highlight modified lines in the gutter: the VCS change bars next to the line numbers. */
	highlight_modified_lines OptionalBool
	// /**  Gutter › Highlight modified lines in error stripe on the scrollbar (with `highlight_modified_lines`). */
	highlight_modified_lines_in_scrollbar OptionalBool
}

// /**
//  *  What a lightweight editor window shows: a file, with optional caret / selection (0-based), or
//  *  the tab of another editor kind.
//  */
pub type EditorLaunch = EditorLaunchSerialize | EditorLaunchDeserialize

// /**
//  *  What a lightweight editor window shows: a file, with optional caret / selection (0-based), or
//  *  the tab of another editor kind.
//  */
pub struct EditorLaunchDeserialize {
pub:
	path OptionalNullableString
	// /**  The tab's editor input, as JSON. */
	input      OptionalNullableString
	line       OptionalNullableF64
	column     OptionalNullableF64
	end_line   OptionalNullableF64
	end_column OptionalNullableF64
}

// /**
//  *  What a lightweight editor window shows: a file, with optional caret / selection (0-based), or
//  *  the tab of another editor kind.
//  */
pub struct EditorLaunchSerialize {
pub:
	path OptionalNullableString
	// /**  The tab's editor input, as JSON. */
	input      OptionalNullableString
	line       OptionalNullableF64
	column     OptionalNullableF64
	end_line   OptionalNullableF64
	end_column OptionalNullableF64
}

pub type EditorSettings = EditorSettingsSerialize | EditorSettingsDeserialize

pub struct EditorSettingsDeserialize {
pub:
	font_family     OptionalString
	font_size       OptionalNullableF64
	line_height     OptionalNullableF64
	tab_size        OptionalF64
	insert_spaces   OptionalBool
	soft_wrap       OptionalBool
	show_whitespace OptionalBool
	inlay_hints     OptionalBool
	sticky_scroll   OptionalBool
	format_on_save  OptionalBool
	// /**  Editor colour scheme id; `theme-default` follows the IDE theme. */
	color_scheme OptionalString
	// /**  Imported editor schemes, stored in user settings. */
	custom_schemes OptionalMapCustomColorSchemeDeserialize
	// /**  Color Scheme edits: scheme id → attribute id → override. */
	color_overrides OptionalMapMapTextAttributesOverrideDeserialize
	// /**
	// 	 *  Color Scheme › Language Defaults › Semantic highlighting: local variables and
	// 	 *  parameters get a colour derived from their name (IDEA's rainbow identifiers).
	// 	 */
	semantic_highlighting OptionalBool
	// /**
	// 	 *  Docstring markup format whose tags and keywords the Python editor highlights
	// 	 *  (`plain`, `rest`, `epytext`, `google`, `numpy`).
	// 	 */
	docstring_format OptionalString
	// /**  Color Scheme › Language Defaults › Rainbow brackets: `()`, `[]`, `{}` coloured by depth. */
	rainbow_brackets OptionalBool
	// /**  The bracket kinds rainbow brackets colour. */
	rainbow_bracket_kinds OptionalRainbowBracketKinds
	// /**  Colours the rainbow bracket depth cycles through (2–5). */
	rainbow_bracket_colors OptionalF64
	ligatures              OptionalBool
	// /**  Editor › Font and Tools › Terminal › Font: the font pickers list only monospaced fonts. */
	only_monospaced_fonts OptionalBool
	// /**  Fallback font for glyphs the main font lacks; empty = none. */
	fallback_font OptionalString
	// /**  Typography Settings › Main font weight (CSS 100–900), as IDEA. */
	font_weight OptionalF64
	// /**  Typography Settings › Bold font weight: wherever the editor renders bold. */
	bold_font_weight  OptionalF64
	general           OptionalEditorGeneralSettings
	appearance        OptionalEditorAppearanceSettings
	breadcrumbs       OptionalBreadcrumbsSettings
	completion        OptionalCompletionSettings
	auto_import       OptionalAutoImportSettings
	folding           OptionalFoldingSettings
	tabs              OptionalEditorTabsSettings
	smart_keys        OptionalSmartKeysSettings
	code_editing      OptionalCodeEditingSettings
	inlay             OptionalInlayHintsSettings
	inline_completion OptionalInlineCompletionSettings
	// /**  Gutter icon groups turned off (`run`, `breakpoints`, `bookmarks`, `vcs`, `blame`). */
	gutter_icons_disabled OptionalArrayString
	show_gutter_icons     OptionalBool
	code_style            OptionalCodeStyleSettingsDeserialize
	encodings             OptionalEncodingSettingsDeserialize
}

pub struct EditorSettingsSerialize {
pub:
	font_family     string
	font_size       NullableF64
	line_height     NullableF64
	tab_size        f64
	insert_spaces   bool
	soft_wrap       bool
	show_whitespace bool
	inlay_hints     bool
	sticky_scroll   bool
	format_on_save  bool
	// /**  Editor colour scheme id; `theme-default` follows the IDE theme. */
	color_scheme string
	// /**  Imported editor schemes, stored in user settings. */
	custom_schemes map[string]CustomColorSchemeSerialize
	// /**  Color Scheme edits: scheme id → attribute id → override. */
	color_overrides map[string]map[string]TextAttributesOverrideSerialize
	// /**
	// 	 *  Color Scheme › Language Defaults › Semantic highlighting: local variables and
	// 	 *  parameters get a colour derived from their name (IDEA's rainbow identifiers).
	// 	 */
	semantic_highlighting bool
	// /**
	// 	 *  Docstring markup format whose tags and keywords the Python editor highlights
	// 	 *  (`plain`, `rest`, `epytext`, `google`, `numpy`).
	// 	 */
	docstring_format string
	// /**  Color Scheme › Language Defaults › Rainbow brackets: `()`, `[]`, `{}` coloured by depth. */
	rainbow_brackets bool
	// /**  The bracket kinds rainbow brackets colour. */
	rainbow_bracket_kinds RainbowBracketKinds
	// /**  Colours the rainbow bracket depth cycles through (2–5). */
	rainbow_bracket_colors f64
	ligatures              bool
	// /**  Editor › Font and Tools › Terminal › Font: the font pickers list only monospaced fonts. */
	only_monospaced_fonts bool
	// /**  Fallback font for glyphs the main font lacks; empty = none. */
	fallback_font string
	// /**  Typography Settings › Main font weight (CSS 100–900), as IDEA. */
	font_weight f64
	// /**  Typography Settings › Bold font weight: wherever the editor renders bold. */
	bold_font_weight  f64
	general           EditorGeneralSettings
	appearance        EditorAppearanceSettings
	breadcrumbs       BreadcrumbsSettings
	completion        CompletionSettings
	auto_import       AutoImportSettings
	folding           FoldingSettings
	tabs              EditorTabsSettings
	smart_keys        SmartKeysSettings
	code_editing      CodeEditingSettings
	inlay             InlayHintsSettings
	inline_completion InlineCompletionSettings
	// /**  Gutter icon groups turned off (`run`, `breakpoints`, `bookmarks`, `vcs`, `blame`). */
	gutter_icons_disabled []string
	show_gutter_icons     bool
	code_style            CodeStyleSettingsSerialize
	encodings             EncodingSettingsSerialize
}

// /**  Editor › General › Editor Tabs. */
pub struct EditorTabsSettings {
pub:
	// /**  `top` | `bottom` | `none`. */
	placement     OptionalString
	multiple_rows OptionalBool
	// /**  One row that doesn't fit: `scroll` the tabs panel | `squeeze` the tabs. */
	one_row_overflow              OptionalString
	pinned_separate_row           OptionalBool
	show_file_icon                OptionalBool
	show_extension                OptionalBool
	show_directory_for_non_unique OptionalBool
	// /**  Mark modified tabs with an asterisk. */
	mark_modified           OptionalBool
	show_full_path_on_hover OptionalBool
	show_close_button       OptionalBool
	// /**  `right` | `left` (with `show_close_button`). */
	close_button_position OptionalString
	sort_alphabetically   OptionalBool
	preview_tab           OptionalBool
	open_at_end           OptionalBool
	tab_limit             OptionalF64
	// /**  When the limit is reached close `unchanged` (non-modified) tabs first, or the `lru` one. */
	closing_policy OptionalString
	// /**  When the current tab is closed activate the `left` | `right` | `mru` tab. */
	activate_on_close OptionalString
}

pub enum EmptyCherryPickAction {
	skip
	create_empty
}

// /**  Editor › File Encodings. */
pub type EncodingSettings = EncodingSettingsSerialize | EncodingSettingsDeserialize

// /**  Editor › File Encodings. */
pub struct EncodingSettingsDeserialize {
pub:
	// /**  Fallback for files outside the project that are not valid UTF-8 (WHATWG label). */
	global OptionalString
	// /**  Encoding of new files and fallback for project files that are not valid UTF-8. */
	project OptionalString
	// /**  Fallback for `.properties` files. */
	properties OptionalString
	// /**  Display properties Unicode escapes as characters and save non-ASCII as escapes. */
	native_to_ascii OptionalBool
	// /**  Create UTF-8 files: `never` (no BOM) | `always` (with BOM) | `windows` (with BOM on Windows). */
	utf8_bom OptionalString
	// /**
	// 	 *  Encoding (WHATWG label) of a file or of the files in a folder, by its path
	// 	 *  relative to the project with `/` separators. The status bar's choice is kept here.
	// 	 */
	mappings OptionalMapString
}

// /**  Editor › File Encodings. */
pub struct EncodingSettingsSerialize {
pub:
	// /**  Fallback for files outside the project that are not valid UTF-8 (WHATWG label). */
	global string
	// /**  Encoding of new files and fallback for project files that are not valid UTF-8. */
	project string
	// /**  Fallback for `.properties` files. */
	properties string
	// /**  Display properties Unicode escapes as characters and save non-ASCII as escapes. */
	native_to_ascii bool
	// /**  Create UTF-8 files: `never` (no BOM) | `always` (with BOM) | `windows` (with BOM on Windows). */
	utf8_bom string
	// /**
	// 	 *  Encoding (WHATWG label) of a file or of the files in a folder, by its path
	// 	 *  relative to the project with `/` separators. The status bar's choice is kept here.
	// 	 */
	mappings map[string]string
}

pub enum EntryKind {
	file
	dir
	symlink
}

// /**  What Reload Environment changed. */
pub struct EnvReloaded {
pub:
	// /**  Names of the variables new child processes now get differently (added, changed or removed). */
	changed []string
	// /**  The `devcontainer.json` whose `remoteEnv` applies, if any. */
	devcontainer NullableString
	// /**  Whether the login shell was read (it isn't on Windows). */
	shell_read bool
}

pub type ErrorData = ErrorDataTool
	| ErrorDataPushRejected
	| ErrorDataPushPartiallyApplied
	| ErrorDataAmendConflict
	| ErrorDataJavaBuildProblems
	| ErrorDataRemoteBackendBusy

pub enum ErrorKind {
	not_found
	already_exists
	permission_denied
	invalid_input
	out_of_sync
	cancelled
	timed_out
	unavailable
	io
	protocol
	internal
}

// /**  Kinds of workbench events a plugin can subscribe to (`on-event:<kind>`). */
pub enum EventKind {
	document_changed
	websocket_ready
	file_closed
	settings_changed
	input_mode_changed
	run_exited
	terminal_exited
	content_tab_action
	extensions_changed
	file_opened
	file_saved
	files_changed
	editor_focused
	caret_moved
	action_performed
	vcs_changed
	problems_changed
	project_closed
	watched_files_changed
	scheduled
}

pub struct ExceptionClassBreakpoint {
pub:
	id string
	// /**  Fully qualified binary name (`com.acme.Outer$Inner`); its subclasses stop too. */
	class_name string
	caught     bool
	uncaught   bool
	enabled    bool
	// /**  Patterns (`com.acme.*`, `*Test`, a full name) for the class whose code throws. */
	class_filters           []string
	class_exclusion_filters []string
}

// /**  The exception class a caret names: a reference to it, its declaration, or a throw of it. */
pub struct ExceptionClassRef {
pub:
	// /**  The binary name (`app.Outer$Failure`), as exception breakpoints take it. */
	qualified_name string
	// /**  The simple name (`Failure`). */
	display_name string
}

// /**  What a session's exception class breakpoints can do. */
pub struct ExceptionClassSupport {
pub:
	// /**  Whose class names the session takes: `java`. */
	family        string
	condition     bool
	class_filters bool
	// /**  Filters on the class whose code catches the exception. */
	catch_filters bool
}

// /**  An exception breakpoint filter offered by an adapter (`exceptionBreakpointFilters`). */
pub struct ExceptionFilter {
pub:
	filter      string
	label       string
	description NullableString
	// /**  Enabled unless the user chose otherwise. */
	default            bool
	supports_condition bool
}

pub type ExecutionEvent = ExecutionEventStarted | ExecutionEventCompleted | ExecutionEventDone

// /**  Result of `expression_at` (Extract Variable / Introduce … fallback). */
pub struct ExpressionAt {
pub:
	// /**
	// 	 *  The expression exactly matching the (whitespace-trimmed) selection, else
	// 	 *  the smallest expression enclosing it; for an empty selection the
	// 	 *  innermost expression at the caret. `None` when the selection is not
	// 	 *  inside an expression.
	// 	 */
	expression NullableSyntaxNode
	// /**  `expression` spans exactly the trimmed selection. */
	exact bool
	// /**
	// 	 *  Expressions from `expression` outwards up to the statement, innermost
	// 	 *  first (IDEA's "choose expression" popup for a caret selection).
	// 	 */
	candidates []SyntaxNode
	// /**  The statement (direct child of a block / statement list) containing the expression. */
	statement NullableSyntaxNode
	// /**  The block / statement list that contains `statement`. */
	block NullableSyntaxNode
	// /**
	// 	 *  Innermost lambda / nested function between the expression and the
	// 	 *  statement: inserting a declaration before `statement` would move the
	// 	 *  expression out of that function, so callers must not do it blindly.
	// 	 */
	function_boundary NullableSyntaxNode
	// /**  The statement (or the expression when there is none) contains syntax errors. */
	has_error bool
}

// /**  How many indexed files share an extension (lower case, without the dot). */
pub struct ExtensionCount {
pub:
	extension string
	files     f64
}

// /**  An extension point a plugin declared. */
pub struct ExtensionPointInfo {
pub:
	id          string
	description string
	// /**  Plugin ids contributing to it now. */
	contributors []string
}

// /**  Tools › Diff & Merge › External Diff Tools: a program that shows two files' differences. */
pub struct ExternalDiffSettings {
pub:
	// /**  Offer Show Diff in External Tool in diff viewers. */
	enabled OptionalBool
	// /**  The program to start. */
	path OptionalString
	// /**  Its arguments: `%1` the left file, `%2` the right file, `%3` the diff's title. */
	parameters OptionalString
}

// /**  One side of the diff: a file on disk, or text written to a temporary file. */
pub struct ExternalDiffSide {
pub:
	// /**  A saved file, passed to the tool as it is. */
	path NullableString
	// /**  Content without a file of its own (a revision, a text), written to a temporary file. */
	text NullableString
	// /**  The temporary file's name; its extension lets the tool pick a syntax. */
	name string
}

// /**  A formatter that runs outside the language servers, with its own settings group. */
pub enum ExternalFormatter {
	prettier
	oxfmt
	biome
	dprint
	ruff
	black
}

// /**  An external formatter (Prettier, oxfmt, Biome, dprint, Ruff, Black) and the languages it formats. */
pub struct ExternalFormatterSettings {
pub:
	// /**  Empty path: project node_modules (Prettier/oxfmt/Biome/dprint), managed installation, then PATH. */
	path OptionalString
	// /**  Ruff only: directory containing its configuration, or a configuration file. */
	configuration_directory OptionalString
	languages               OptionalArrayString
	// /**  Prefer this formatter even when a language server offers formatting. */
	prefer      OptionalBool
	run_on_save OptionalBool
	// /**  Ruff only: apply safe lint fixes (`ruff check --fix-only`) on save, independently of formatting. */
	fix_on_save OptionalBool
}

// /**  A session on this machine that no task holds yet. */
pub struct ExternalSession {
pub:
	// /**  The [`crate::AgentProvider`] id that owns it (`claude`, `codex`). */
	provider string
	// /**  The id resuming it names (`--resume`, `thread/resume`). */
	session_id string
	title      string
	// /**  Where it ran, when the transcript names one. */
	cwd NullableString
	// /**  File modification time, ms since the epoch. */
	updated_ms NullableF64
}

// /**  Tools › External Tools entry. */
pub struct ExternalTool {
pub:
	id          OptionalString
	name        OptionalString
	description OptionalString
	group       OptionalString
	enabled     OptionalBool
	program     OptionalString
	// /**  Arguments with macros (`$FilePath$`, `$ProjectFileDir$`…), shell-quoted. */
	arguments         OptionalString
	working_directory OptionalString
	synchronize_after OptionalBool
	open_console      OptionalBool
}

// /**
//  *  What Extract Interface starts from: the file's class, the members the interface can declare and
//  *  the packages it can go to (as JSON, passed back unchanged).
//  */
pub struct ExtractInterfaceInfo {
pub:
	class_name string
	members    []InterfaceMember
	packages   []string
}

// /**  Framework facet attached to a module (Project Structure › Facets). */
pub struct FacetConfig {
pub:
	// /**  `"web"` | `"spring"` | `"jpa"`. */
	kind OptionalString
	// /**  Module relative path (`"."` for root module). */
	field_module OptionalString
	// /**  Deployment descriptor path (e.g. `src/main/webapp/WEB-INF/web.xml`, `src/main/resources/META-INF/persistence.xml`). */
	descriptor OptionalString
	// /**  Web resource root directory for Web facets (e.g. `src/main/webapp`). */
	web_root OptionalString
}

pub struct FetchRemoteResult {
pub:
	remote string
	pruned []string
	error  NullableIdeError
}

pub struct FetchReport {
pub:
	remotes []FetchRemoteResult
}

pub enum FetchTagsMode {
	auto
	sync
	always
	never
}

pub struct Field {
pub:
	id    string
	label string
	kind  FieldKind
	// /**
	// 	 *  A template over the fields before it: `{{id}}`, `{{id|filter}}` (filters:
	// 	 *  `path`, `ident`, `kebab`, `snake`, `pascal`, `lower`, `json`).
	// 	 */
	default string
	// /**  Shown only while each listed field has one of its values. */
	visible map[string][]string
	hint    string
}

pub type FieldKind = FieldKindText
	| FieldKindChoice
	| FieldKindCheckbox
	| FieldKindSdk
	| FieldKindDependencies

pub type FieldValue = FieldValueLabel
	| FieldValueReadonlyText
	| FieldValueText
	| FieldValueMultiline
	| FieldValueCheckbox
	| FieldValueChoice

pub struct FileColor {
pub:
	// /**
	// 	 *  A built-in scope (`Tests`, `Production`, `Project Files`, `Non-Project Files`) or a
	// 	 *  `scopes` entry, by name.
	// 	 */
	scope OptionalString
	// /**  A palette name (`blue`, `green`, `orange`, `rose`, `violet`, `yellow`, `gray`) or `#rrggbb`. */
	color OptionalString
}

pub struct FileColorSettings {
pub:
	enabled      OptionalBool
	editor_tabs  OptionalBool
	project_view OptionalBool
	// /**  Scope → colour; the first scope that holds a file gives its colour. */
	colors OptionalArrayFileColor
}

pub struct FileCoverage {
pub:
	path IpcPath
	// /**  Sorted by line. */
	lines            []LineCoverage
	lines_total      f64
	lines_covered    f64
	branches_total   f64
	branches_covered f64
}

// /**  A tree decoration. */
pub struct FileDecoration {
pub:
	badge   NullableString
	style   string
	tooltip NullableString
	// /**  Text shown after the name (API 1.7 `set-file-note`). */
	note OptionalNullableString
	// /**  `[[contributes.fileIcons]]` id for this file or folder (API 1.8 `set-file-icon`). */
	icon OptionalNullableString
}

// /**  A diff opened by a plugin (API 1.10): `None` is a side where the file doesn't exist. */
pub struct FileDiff {
pub:
	left        NullableString
	right       NullableString
	left_label  NullableString
	right_label NullableString
	title       NullableString
}

pub type FileEdit = FileEditEdit | FileEditCreate | FileEditRename | FileEditDelete

pub struct FileEntry {
pub:
	name string
	path IpcPath
	kind EntryKind
	size f64
	// /**  Milliseconds since the Unix epoch. */
	mtime_ms NullableF64
	// /**  Matched by .gitignore or the exclude settings. */
	ignored bool
	// /**  Matched by the exclude settings (IDEA's "excluded": dimmed, excluded-folder icon). */
	excluded bool
	hidden   bool
	// /**
	// 	 *  For symlinks: what the link points to (`None` when dangling); `None`
	// 	 *  for other entries.
	// 	 */
	target_kind OptionalNullableEntryKind
}

// /**
//  *  Main toolbar entries per side, in order: title widget ids (`project`,
//  *  `vcs.branch`…) or `action:<id>`. Widgets in neither list nor `hidden`
//  *  (registered later) keep their default place.
//  */
pub struct FileIconThemeOptions {
pub:
	groups         OptionalMapBool
	choices        OptionalMapString
	hide_files     OptionalBool
	hide_folders   OptionalBool
	hollow_folders OptionalBool
	hide_ui_icons  OptionalBool
	hide_psi_icons OptionalBool
	monochrome     OptionalNullableString
	saturation     OptionalNullableF64
	opacity        OptionalNullableF64
	icon_size      OptionalNullableF64
	row_height     OptionalNullableF64
	accent         OptionalNullableString
}

// /**  Identifier occurrences in one file (`identifiers_in_files`). */
pub struct FileIdentifiers {
pub:
	path        IpcPath
	occurrences []IdentifierOccurrence
}

// /**
//  *  Added and deleted lines of one file between two revisions (`git diff --numstat`).
//  *  A rename keeps the counts of the content change; a pure rename is `0`/`0`.
//  */
pub struct FileLineStats {
pub:
	// /**  Path after the change (the only path, when the file was not renamed). */
	path     string
	old_path NullableString
	added    f64
	removed  f64
}

// /**  The resolved gutter markers of one file. */
pub struct FileMarkers {
pub:
	path    string
	version NullableF64
	markers []IndexedMarker
}

pub struct FileMatch {
pub:
	path IpcPath
	// /**  Path relative to the project root, as displayed. */
	rel_path string
	score    f64
	// /**  Matched char indices within `rel_path`. */
	indices []f64
}

// /**  All matches in one file; streamed to the UI as they are found. */
pub struct FileMatches {
pub:
	path     IpcPath
	rel_path string
	matches  []LineMatch
}

// /**  One file or folder move. */
pub struct FileMove {
pub:
	from IpcPath
	to   IpcPath
}

// /**  A caret position for a file opened from the command line: 0-based line and column. */
pub struct FilePosition {
pub:
	path   IpcPath
	line   f64
	column f64
}

// /**  What the editor needs to know before choosing a viewer for a file. */
pub struct FileProbe {
pub:
	size f64
	// /**  Content looks binary (same heuristic as text loading). */
	binary bool
	// /**  Above the read-only threshold: the text editor would open it read-only. */
	too_large bool
}

pub struct FileProblems {
pub:
	path  IpcPath
	items []Diagnostic
}

// /**  A path written in a document: an HTML URL attribute, a CSS `url()` / `@import`. */
pub struct FileReference {
pub:
	range Range
	value string
}

// /**  Reference updates for a file / folder move (`workspace/willRenameFiles`). */
pub struct FileRenameEdits {
pub:
	// /**  Edits of every server that took part, in terms of the paths before the move. */
	edit WorkspaceEdit
	// /**  Servers asked (their filters matched one of the moved paths). */
	servers []string
	// /**  Servers that failed; their references are not updated. */
	errors []string
}

pub struct FileSettings {
pub:
	// /**  Save on focus loss / tab switch, like IDEA. */
	auto_save OptionalBool
	// /**  Re-check open files against disk when the IDE window gains focus. */
	sync_on_focus OptionalBool
	exclude       OptionalArrayString
	// /**  Ignored Files and Folders: name patterns hidden everywhere; see [`crate::ignored`]. */
	ignored_names            OptionalArrayString
	trim_trailing_whitespace OptionalBool
	ensure_final_newline     OptionalBool
	// /**  Local History keeps changes from this many working days (days with changes), like IDEA. */
	local_history_days OptionalF64
	// /**  Upper bound for a project's Local History in MB; the oldest revisions go first. */
	local_history_max_mb OptionalF64
	// /**  File Types › Recognized File Types: the user's changes, by language id. */
	file_types OptionalMapFileTypeAssociation
	// /**  Override File Type: file (project-relative and `/`-separated, or absolute) → language id. */
	file_type_overrides OptionalMapString
	// /**
	// 	 *  File Types › Files opened in associated applications: file-name patterns
	// 	 *  (`*.xlsx`) opened with the system application instead of an editor.
	// 	 */
	associated_applications OptionalArrayString
	// /**  Compose detection choices, keyed by project-relative file path. */
	compose_file_overrides OptionalMapComposeFileOverride
}

pub struct FileStamp {
pub:
	size  f64
	mtime NullableF64
}

pub struct FileStatus {
pub:
	path     IpcPath
	rel_path string
	// /**  Staged change, if any. */
	staged NullableChangeKind
	// /**  Unstaged (working tree) change, if any. */
	unstaged     NullableChangeKind
	renamed_from NullableString
}

// /**  One language's file name and hashbang patterns on top of its definition. */
pub struct FileTypeAssociation {
pub:
	// /**  Added file name patterns: `*.foo`, `Jenkinsfile`, `Dockerfile.*` (`*` and `?` wildcards). */
	patterns OptionalArrayString
	// /**  Patterns of the definition (`*.ext`, file names) the user removed. */
	removed_patterns OptionalArrayString
	// /**  Interpreters run by a `#!` first line, e.g. `node` for `#!/usr/bin/env node`. */
	hashbangs OptionalArrayString
}

// /**  Debounced worktree changes. Paths use the same absolute form as `file-saved`. */
pub struct FilesChanged {
pub:
	// /**  Canonical absolute root of the project where changes occurred (API 1.18). */
	project OptionalNullableString
	// /**  Project state generation at the time this batch was emitted (API 1.18). */
	generation OptionalNullableF64
	created    []string
	modified   []string
	removed    []string
}

// /**  See [`FlutterDeviceList`]. */
pub type FlutterDaemonStatus = FlutterDaemonStatusStopped
	| FlutterDaemonStatusStarting
	| FlutterDaemonStatusReady
	| FlutterDaemonStatusNotInstalled
	| FlutterDaemonStatusFailed

// /**  A target `flutter run -d <id>` can name, or an Android device adb sees but Flutter can't use yet. */
pub struct FlutterDevice {
pub:
	id   string
	name string
	// /**  `android`, `ios`, `macos`, `web`, … */
	platform_type NullableString
	// /**  `mobile`, `desktop` or `web`. */
	category NullableString
	emulator bool
	// /**  The adb state keeping it from being used (`unauthorized`, `offline`, …). */
	unavailable NullableString
	// /**  The [`FlutterEmulator`] it runs on: an AVD name, or `apple_ios_simulator`. */
	emulator_id OptionalNullableString
}

// /**  The project's Flutter devices, best default first. */
pub struct FlutterDeviceList {
pub:
	status  FlutterDaemonStatus
	devices []FlutterDevice
	// /**  The emulators that no listed device runs on. */
	emulators OptionalArrayFlutterEmulator
}

// /**  An Android emulator (AVD) or the iOS Simulator that `flutter emulators --launch` can start. */
pub struct FlutterEmulator {
pub:
	id   string
	name string
	// /**  `android` or `ios`. */
	platform_type NullableString
}

// /**  The Flutter plugin's "Flutter SDK path". */
pub struct FlutterSettings {
pub:
	// /**
	// 	 *  Flutter SDK root (holding `bin/flutter`); its `flutter` and Dart replace the ones on
	// 	 *  `PATH`. Empty = `PATH`.
	// 	 */
	sdk OptionalString
}

// /**  What `flutter --version --machine` reports of an SDK. */
pub struct FlutterVersion {
pub:
	// /**  SDK root (not part of Flutter's answer). */
	root              OptionalString
	framework_version OptionalString
	channel           OptionalNullableString
	dart_sdk_version  OptionalNullableString
}

pub struct FocusedEditor {
pub:
	path IpcPath
	// /**  Zero-based lines and UTF-16 columns, end exclusive. */
	selection     Range
	selected_text string
}

pub enum FoldKind {
	region
	comment
	imports
	compact
}

pub struct FoldRange {
pub:
	start_line f64
	end_line   f64
	kind       FoldKind
}

pub enum FoldingOutlineVisibility {
	hover
	always
}

// /**  Editor › General › Code Folding. */
pub struct FoldingSettings {
pub:
	show_outline       OptionalBool
	outline_visibility OptionalFoldingOutlineVisibility
	file_header        OptionalBool
	imports            OptionalBool
	doc_comments       OptionalBool
	go_short_blocks    OptionalBool
}

// /**
//  *  One installed family. `monospaced` is the font system's own flag (fixed
//  *  pitch; on Linux also fontconfig's dual-width CJK monospace).
//  */
pub struct FontFamily {
pub:
	name       string
	monospaced bool
}

// /**  The string form supported by gopls's experimental interactive command protocol. */
pub struct FormAnswer {
pub:
	id    string
	value string
}

pub struct FormField {
pub:
	id          string
	description string
	required    bool
	default     OptionalNullableString
	error       OptionalNullableString
}

pub struct FormatOptions {
pub:
	tab_size      f64
	insert_spaces bool
	on_save       OptionalBool
	// /**  External formatter to run whatever the settings select. */
	tool OptionalNullableExternalFormatter
}

pub struct FormatterChoice {
pub:
	id        string
	name      string
	languages []string
}

// /**  A port of the remote host reachable on this machine at `localhost:local_port`. */
pub struct ForwardedPort {
pub:
	remote_port f64
	local_port  f64
	// /**
	// 	 *  The host the port belongs to, as a dev container reaches it (a Compose service from
	// 	 *  `forwardPorts`); `None` for the remote host itself.
	// 	 */
	host NullableString
}

// /**  One occurrence of a duplicated code fragment. */
pub struct Fragment {
pub:
	path     IpcPath
	rel_path string
	range    Range
	// /**  The fragment's source, from the start of its first line (capped). */
	text string
}

pub type FsConnection = FsConnectionSftp | FsConnectionFtp | FsConnectionLocal

// /**
//  *  Host and login of an FTP / FTPS deployment server. The password is kept with
//  *  the saved passwords, under the server's id.
//  */
pub struct FtpConnection {
pub:
	host OptionalString
	// /**  `None`: 21. */
	port OptionalNullableF64
	// /**  Empty: anonymous login. */
	user OptionalString
	// /**  Passive mode (the client opens data connections); off: active mode. */
	passive OptionalBool
}

// /**
//  *  A method breakpoint (DAP function breakpoint). `name` uses the adapter's syntax:
//  *  `pkg.Class#method` for java-debug, `pkg.Func` / `pkg.(*T).Method` for Delve, a plain
//  *  function name for debugpy and LLDB.
//  */
pub struct FunctionBreakpoint {
pub:
	name          string
	condition     NullableString
	hit_condition NullableString
	enabled       bool
}

pub struct GeneralSettings {
pub:
	reopen_last_project OptionalBool
	confirm_exit        OptionalBool
	// /**  When on, the last window closes instead of showing the Welcome screen. */
	close_without_welcome OptionalBool
	// /**  When on, closing a window drops its saved editor tabs, so they are not restored next time. */
	close_tabs_with_window OptionalBool
	// /**  Where Open… puts a project while one is open: `ask` | `new` | `same` | `attach`. */
	open_project_in OptionalString
	// /**  Initial folder of the Open / Clone dialogs; empty = the OS default. */
	default_project_directory OptionalString
	// /**  Save all files after `idle_seconds` without input. */
	save_on_idle OptionalBool
	idle_seconds OptionalF64
	date_format  OptionalDateFormatSettings
	// /**
	// 	 *  File › Power Save Mode: no automatic popups (completion, parameter info,
	// 	 *  quick documentation) or background highlighting (usages, code vision).
	// 	 */
	power_save_mode OptionalBool
	// /**  File › Rename Project… (project layer): the name shown for the project; empty = its folder name. */
	project_name OptionalString
	// /**  Where updates come from: `auto` (the CNB mirror for the Chinese UI, else GitHub) | `github` | `cnb`. */
	update_source      OptionalString
	auto_check_updates OptionalBool
	// /**  System Settings › Updates: open the What's New page after the app starts a new version. */
	show_whats_new_after_update OptionalBool
	// /**  The version the app last started with, so the first start after an update is recognisable. */
	last_run_version OptionalString
}

// /**  One entry of File › New Project. */
pub struct GeneratorInfo {
pub:
	id          string
	name        string
	group       string
	icon        string
	order       f64
	description string
	// /**  Offer "Create Git repository". */
	git    bool
	fields []Field
	// /**
	// 	 *  The project folder's name when it isn't the project name: a template over the fields
	// 	 *  shown (a hidden field has its default), like [`Field::default`]; empty renders the name.
	// 	 */
	directory NullableString
	// /**  More fields come from `scaffold_options` (a project service's metadata). */
	dynamic bool
}

// /**  A repository of the signed-in account (owned, collaborator, or organization member). */
pub struct GhAccountRepo {
pub:
	// /**  `owner/name`. */
	name_with_owner string
	description     NullableString
	private         bool
	fork            bool
	archived        bool
	// /**  What `git clone` takes: HTTPS, or SSH when gh's `git_protocol` is `ssh`. */
	clone_url string
}

// /**  The account's repositories, or why they can't be listed. */
pub type GhAccountRepos = GhAccountReposReady
	| GhAccountReposNotInstalled
	| GhAccountReposNotLoggedIn
	| GhAccountReposError

// /**
//  *  A GitHub API call through `gh api`: GraphQL (`endpoint` `graphql`, `body`
//  *  `{"query", "variables"}`) or REST (`repos/{owner}/{repo}/…`, gh fills in the
//  *  placeholders from the project's remote).
//  */
pub struct GhApiRequest {
pub:
	// /**  `GET`, `POST`, `PATCH`, `PUT`, `DELETE`. */
	method   string
	endpoint string
	// /**  JSON request body, sent on stdin. */
	body NullableString
	// /**  Follow REST `Link` pages; the result is the array of all pages (`--slurp`). */
	paginate bool
	// /**
	// 	 *  The repository's GitHub host (`ghe.example.com`); none: gh's default host. `gh api`
	// 	 *  doesn't take the host from the remote as `gh pr` does.
	// 	 */
	host OptionalNullableString
}

// /**  An authenticated `github.com` account stored in GitHub CLI (`gh`). */
pub struct GhAuthAccount {
pub:
	login  string
	active bool
}

// /**  Whether pull requests can be shown for the project, and why not. */
pub type GhAvailability = GhAvailabilityReady
	| GhAvailabilityNotInstalled
	| GhAvailabilityNotLoggedIn
	| GhAvailabilityNotGitHub
	| GhAvailabilityError

// /**  GitHub CLI accounts available on this machine and which one applies to the project. */
pub struct GhProjectAccountStatus {
pub:
	gh_installed bool
	accounts     []GhAuthAccount
	// /**  Value of `vcs.github.account` (`""` = Automatic). */
	configured_account string
	// /**  Account login currently used (`configured_account` if signed in, else `gh`'s active account). */
	effective_account NullableString
	// /**  Non-active `gh` account with access to this project's GitHub remote when `configured_account` is empty. */
	suggested_account NullableString
}

pub struct GhRepo {
pub:
	// /**  `owner/name`. */
	name_with_owner string
	url             string
	default_branch  NullableString
	// /**  Merge methods the repository allows (all of them when gh does not say). */
	merge_commit_allowed bool
	squash_merge_allowed bool
	rebase_merge_allowed bool
	// /**  The signed-in user's permission: `ADMIN`, `MAINTAIN`, `WRITE`, `TRIAGE`, `READ`; empty when unknown. */
	viewer_permission string
}

pub enum GitAnnotateMovement {
	field_none
	within_file
	across_files
}

pub struct GitAnnotateSettings {
pub:
	ignore_whitespace OptionalBool
	movement          OptionalGitAnnotateMovement
}

pub struct GitExecutableInfo {
pub:
	// /**  `git version …` output. */
	version string
	// /**  The executable that was run. */
	path string
}

pub type GitOperation = GitOperationSerialize | GitOperationDeserialize

pub type GitOperationResult = RewrittenCommit
	| GitOperationResultVariant2
	| GitOperationResultVariant3

pub type GitOperationDeserialize = GitOperationDeserializeVariant1
	| GitOperationDeserializeVariant2
	| GitOperationDeserializeVariant3
	| GitOperationDeserializeVariant4
	| GitOperationDeserializeVariant5
	| GitOperationDeserializeVariant6
	| GitOperationDeserializeVariant7
	| GitOperationDeserializeVariant8
	| GitOperationDeserializeVariant9
	| GitOperationDeserializeVariant10
	| GitOperationDeserializeVariant11
	| GitOperationDeserializeVariant12
	| GitOperationDeserializeVariant13

pub type GitOperationSerialize = GitOperationSerializeVariant1
	| GitOperationSerializeVariant2
	| GitOperationSerializeVariant3
	| GitOperationSerializeVariant4
	| GitOperationSerializeVariant5
	| GitOperationSerializeVariant6
	| GitOperationSerializeVariant7
	| GitOperationSerializeVariant8
	| GitOperationSerializeVariant9
	| GitOperationSerializeVariant10
	| GitOperationSerializeVariant11
	| GitOperationSerializeVariant12
	| GitOperationSerializeVariant13

pub enum GitSaveChangesPolicy {
	shelve
	stash
}

pub struct GitSettings {
pub:
	// /**
	// 	 *  Git integration on: off, the IDE finds no repositories and runs no git at all
	// 	 *  (no status, log, blame, fetch, clone or agent worktrees), and hides its Git UI.
	// 	 */
	enabled  OptionalBool
	annotate OptionalGitAnnotateSettings
	// /**  Show blame after the current editor line. */
	inline_blame OptionalBool
	// /**
	// 	 *  A click (or Enter / Space) on the inline blame label opens its commit; off, the
	// 	 *  label is plain text and a click on it places the caret as past the line end.
	// 	 */
	inline_blame_clickable      OptionalBool
	show_branch_in_project_view OptionalBool
	// /**  Branch operations from the branches popup act on every repository of the project. */
	sync_branch_operations OptionalBool
	// /**  Path to the git executable; empty = auto-detect. */
	executable OptionalString
	// /**  Clone all submodules along with the root repository. */
	clone_submodules OptionalBool
	// /**  Default of Update Project: `merge` | `rebase`. */
	update_method OptionalString
	// /**  Where Git operations keep local changes temporarily. */
	save_changes_policy OptionalGitSaveChangesPolicy
	// /**  Push rejected (non-fast-forward): update the branch and push again. */
	auto_update_on_push_rejected OptionalBool
	warn_crlf                    OptionalBool
	warn_detached_head           OptionalBool
	// /**  Background check for incoming commits: `auto` | `always` | `check` | `never`. */
	incoming_check OptionalString
	// /**  Minutes between background checks for incoming commits. */
	incoming_check_interval OptionalF64
	// /**  How an explicit fetch or project update handles remote tags. */
	fetch_tags_mode OptionalFetchTagsMode
	// /**  Branch name globs, `;`/`,`-separated; force push to them is prohibited. */
	protected_branches OptionalString
	// /**  Initial state of Commit Options › Sign-off Commit. */
	sign_off OptionalBool
	// /**  Add Git's origin line when cherry-picking commits from protected remote branches. */
	add_cherry_pick_origin OptionalBool
	empty_cherry_pick      OptionalEmptyCherryPickAction
	// /**  Ask before committing files larger than `large_file_mb`. */
	warn_large_files OptionalBool
	large_file_mb    OptionalF64
	// /**  Ask before committing names that are invalid on Windows or differ only in case. */
	warn_bad_file_names OptionalBool
	// /**  Commit and Push opens the Push dialog; otherwise it pushes right away. */
	show_push_dialog OptionalBool
	// /**  With `show_push_dialog`: only for commits to protected branches. */
	push_dialog_only_protected OptionalBool
	// /**  Stashes and shelves share one tab. */
	combine_stash_and_shelf OptionalBool
	// /**  What the stash browser compares its saved files against. */
	stash_diff_target OptionalStashDiffTarget
	// /**
	// 	 *  The non-modal Commit tool window works on the index: Staged / Unstaged groups,
	// 	 *  stage and unstage instead of inclusion checkboxes, and no change lists.
	// 	 */
	staging_area OptionalBool
	// /**
	// 	 *  Scan the working tree with `git status` (for file systems whose metadata only
	// 	 *  the system git reads correctly) instead of in process.
	// 	 */
	cli_status OptionalBool
}

pub struct GitSigningConfig {
pub:
	format  string
	enabled bool
	key     NullableString
}

pub struct GitSigningEdit {
pub:
	enabled NullableBool
	key     NullableString
	// /**  `openpgp` or `ssh`. */
	format NullableString
}

// /**  Settings › Version Control › GitHub (`vcs.github`). */
pub struct GithubSettings {
pub:
	// /**
	// 	 *  GitHub CLI (`gh`) account login on `github.com` explicitly chosen for this project.
	// 	 *  Empty means automatic (`gh`'s own active account, with no `GH_TOKEN` injected).
	// 	 */
	account OptionalString
}

pub struct GoBuildTags {
pub:
	// /**  Empty values inherit the selected toolchain's defaults. */
	os       OptionalString
	arch     OptionalString
	version  OptionalString
	compiler OptionalString
	// /**  Empty = automatic, "1" = enabled, "0" = disabled. */
	cgo         OptionalString
	custom      OptionalString
	experiments OptionalString
}

pub struct GoModules {
pub:
	env         OptionalMapString
	auto_vendor OptionalBool
}

pub struct GoSettings {
pub:
	// /**  Empty = the `go` on `PATH`. */
	goroot OptionalString
	// /**  Empty = `go env GOPATH`. */
	gopath OptionalString
	// /**  Format with gofumpt, a stricter gofmt (gopls `gofumpt`). */
	gofumpt    OptionalBool
	build_tags OptionalGoBuildTags
	modules    OptionalGoModules
}

pub enum GotoKind {
	definition
	declaration
	type_definition
	implementation
}

pub struct GpgSigningKey {
pub:
	fingerprint string
	user_id     NullableString
}

// /**  One line of the report: an occurrence of a dependency where it is requested. */
pub struct GradleDependency {
pub:
	// /**  `group`, empty for a project dependency. */
	group string
	// /**  Artifact name, or the project path (`:core`) of a project dependency. */
	name string
	// /**  The version asked for here; `None` when a platform or constraint supplies it. */
	requested NullableString
	// /**  The version Gradle selected (`-> 1.2`), when it differs from the request. */
	selected NullableString
	// /**  A project of the build (`project :core`, or a module substituted by one). */
	project bool
	// /**  `(*)`: listed with its dependencies earlier in the tree. */
	repeated bool
	// /**  `(c)`: a dependency constraint rather than a dependency. */
	constraint bool
	// /**  `(n)` / `FAILED`: not resolved. */
	unresolved bool
	children   []GradleDependency
}

pub enum GradleDistribution {
	wrapper
	local
}

pub struct GradleModel {
pub:
	// /**  Project-relative directory of the build (where `settings.gradle` is); `""` = project root. */
	dir string
	// /**  The root project first, then subprojects in `include` order. */
	projects     []GradleProject
	java_version NullableF64
	// /**  `gradlew` of the build (absolute), else `gradle`. */
	command string
	// /**  Environment for runs (`JAVA_HOME`); filled in by the shell. */
	env map[string]string
	// /**  When the task list was last read from Gradle (Unix ms); `None` = static defaults. */
	synced_at  NullableF64
	stale      bool
	sync_error NullableString
}

pub struct GradleProject {
pub:
	// /**
	// 	 *  Gradle path: `:` for the root project, `:app`, `:libs:core`; for a project of a
	// 	 *  nested build its identity path (`:lib:core`), which addresses its tasks from the root.
	// 	 */
	path string
	name string
	// /**  Project-relative directory. */
	dir string
	// /**  Project-relative build script, if any. */
	build_file NullableString
	tasks      []GradleTask
	// /**  Configurations Gradle can resolve, or null before Gradle reports the project. */
	resolvable_configurations OptionalNullableArrayString
	// /**
	// 	 *  Identity path of the nested build holding the project (`:lib` for `includeBuild`,
	// 	 *  `:buildSrc`); null for the opened build.
	// 	 */
	build OptionalNullableString
}

// /**  IDEA's "Build and run using" for Gradle builds; IDEA defaults to Gradle. */
pub enum GradleRunUsing {
	gradle
	ide
}

// /**  Build Tools › Gradle. */
pub struct GradleSettings {
pub:
	// /**  Linked build directories; absent preserves automatic discovery, empty unlinks all builds. */
	linked_projects OptionalNullableArrayString
	// /**  Empty = Project JDK; otherwise a JDK home. */
	jvm          OptionalString
	distribution OptionalGradleDistribution
	// /**  Used only for the local distribution. */
	home OptionalString
	// /**  Empty = Gradle's default user home. */
	user_home OptionalString
	// /**  IDEA's "Build and run using": who builds and launches an Application main. */
	run_using OptionalGradleRunUsing
}

pub struct GradleTask {
pub:
	name string
	// /**  Lower-case group (`build`, `build setup`, `other`). */
	group       string
	description NullableString
}

pub struct GtkFilter {
pub:
	name       string
	extensions []string
}

pub struct GtkPickOptions {
pub:
	title        NullableString
	default_path NullableString
	directory    bool
	multiple     bool
	// /**  A save dialog: one path, with overwrite confirmation. */
	save    bool
	filters []GtkFilter
}

// /**  GutterAction data. */
pub struct GutterAction {
pub:
	line     f64
	icon     NullableString
	tooltip  string
	command  string
	argument NullableString
}

// /**  HEAD before and after a history rewrite, for its Undo. */
pub struct HeadChange {
pub:
	before string
	after  string
}

pub type HeapCaptureResult = HeapCaptureResultReady
	| HeapCaptureResultUnavailable
	| HeapCaptureResultCancelled

// /**  One class name in two snapshots; a side without the name has zeros. */
pub struct HeapClassDiff {
pub:
	name          string
	base_count    f64
	count         f64
	base_shallow  f64
	shallow       f64
	base_retained f64
	retained      f64
	// /**
	// 	 *  Several classes have this name on one side or both, so the sides cannot be matched: each
	// 	 *  side shows the sum over its classes, and there is no difference to show.
	// 	 */
	ambiguous bool
}

pub struct HeapClassRow {
pub:
	// /**  Type slot, as `classIndex` in [`crate::HeapIndex::dominated`]. */
	class_index       f64
	name              string
	count             f64
	shallow           f64
	retained          f64
	unreachable_count f64
	// /**
	// 	 *  Another class has the same name (several class loaders): nothing joined by name, such as a
	// 	 *  second snapshot, can tell them apart.
	// 	 */
	ambiguous bool
}

// /**  How an object is held by the next step of a path to a GC root. */
pub type HeapEdge = HeapEdgeField
	| HeapEdgeElement
	| HeapEdgeStatic
	| HeapEdgeClassOf
	| HeapEdgeSuperClass
	| HeapEdgeClassLoader
	| HeapEdgeRoot

pub struct HeapObjectPage {
pub:
	rows []HeapObjectRow
	// /**  Rows of every page together. */
	total f64
}

// /**
//  *  An object of one snapshot: its index in the [`crate::HeapIndex`] columns. Any value may
//  *  arrive over IPC; queries answer an index that names no object with nothing.
//  */
pub type HeapObjectRef = f64

pub struct HeapObjectRow {
pub:
	object     HeapObjectRef
	class_name string
	// /**  The object's hprof id in hex, `0x1300`. */
	address  string
	shallow  f64
	retained f64
	// /**  Has children in the dominator tree. */
	has_children bool
	// /**  The text of a `java.lang.String`, or the name of the class a class object stands for. */
	preview NullableString
}

pub type HeapOpenResult = HeapOpenResultReady
	| HeapOpenResultNotEnoughDiskSpace
	| HeapOpenResultCancelled

pub type HeapOrigin = HeapOriginCaptured | HeapOriginFile

pub struct HeapPathStep {
pub:
	object HeapObjectRow
	// /**  How the next step holds this object; on the last step, the root. */
	via HeapEdge
}

pub enum HeapPhase {
	reading
	linking
	dominators
	retained
	paths
	saving
}

pub type HeapProgress = HeapProgressDumping | HeapProgressAnalyzing

pub enum HeapRootKind {
	unknown
	jni_global
	jni_local
	java_frame
	native_stack
	sticky_class
	thread_block
	monitor_used
	thread_object
}

// /**  A path from an object up to its GC root. A long one keeps only the steps nearest each end. */
pub struct HeapRootPath {
pub:
	steps []HeapPathStep
	// /**  Steps left out between `steps[omitted_after - 1]` and `steps[omitted_after]`; 0 for none. */
	omitted       f64
	omitted_after f64
}

pub type HeapSnapshotId = f64

pub struct HeapSnapshotInfo {
pub:
	id      HeapSnapshotId
	label   string
	origin  HeapOrigin
	summary HeapSummary
	// /**  Unix time in milliseconds when the snapshot was opened. */
	created_ms f64
}

// /**  Counts over instances and arrays; class objects (class dumps) are left out. */
pub struct HeapSummary {
pub:
	// /**  `reachable_objects + unreachable_objects`. */
	objects             f64
	reachable_objects   f64
	reachable_bytes     f64
	unreachable_objects f64
	unreachable_bytes   f64
	// /**  Class dumps in the dump. */
	classes            f64
	weak_edges_skipped f64
	size_source        SizeSource
	analysis_ms        f64
}

// /**  A profile and the name Hermes shows for it (`hermes profile list`). */
pub struct HermesProfile {
pub:
	// /**  What `hermes -p` takes; `default` is the Hermes home itself. */
	name string
	// /**  `display_name` from the profile's `profile.yaml`, else the name. */
	label string
}

pub struct HierarchyChoice {
pub:
	id            string
	make_abstract bool
}

pub struct HierarchyClass {
pub:
	// /**  Server-owned identity, passed back as the pull-up destination. */
	id              string
	name            string
	qualified_name  string
	field_interface bool
}

pub enum HierarchyDirection {
	incoming
	outgoing
}

pub struct HierarchyItem {
pub:
	name   string
	kind   SymbolKind
	detail NullableString
	// /**  File path, or the URI of a virtual document (see `uri`). */
	path IpcPath
	// /**  Set for non-`file:` items (library classes). */
	uri             OptionalNullableString
	range           Range
	selection_range Range
	// /**  Call sites, for call hierarchy. */
	from_ranges []Range
	// /**
	// 	 *  The file of `from_ranges` when it is not the item's own: for an outgoing call, the
	// 	 *  file of the prepared item that makes it (a path, or the URI of a virtual document).
	// 	 */
	from_path OptionalNullableString
}

pub struct HierarchyMember {
pub:
	id string
	// /**  `name(Params) : Type`, as the server renders it. */
	label string
	kind  HierarchyMemberKind
	// /**  The member at the caret. */
	selected bool
	// /**  Can be declared abstract in the destination (pull up) or kept abstract (push down). */
	abstractable bool
}

pub enum HierarchyMemberKind {
	field
	method
	field_type
}

// /**
//  *  The class at a position and what can move: pull-up destinations, or the subclasses
//  *  members are pushed into.
//  */
pub struct HierarchyMembers {
pub:
	class_name string
	targets    []HierarchyClass
	members    []HierarchyMember
}

// /**  A checked refactoring: what the server found, and the edit unless a problem is fatal. */
pub struct HierarchyRefactored {
pub:
	problems []RefactoringProblem
	edit     NullableWorkspaceEdit
}

// /**  IDEA's class-hierarchy refactorings. */
pub enum HierarchyRefactoring {
	pull_up
	push_down
}

pub struct Highlight {
pub:
	range Range
	kind  HighlightKind
}

pub enum HighlightKind {
	text
	read
	write
}

pub type HistoryEntry = HistoryEntrySerialize | HistoryEntryDeserialize

pub struct HistoryEntryDeserialize {
pub:
	// /**  Content hash (blake3 hex); identifies the stored blob. Empty for labels. */
	id           string
	path         IpcPath
	timestamp_ms NullableF64
	// /**  e.g. "Saved", "External change", "Deleted", "Before refactoring: Move". */
	label string
	size  f64
	kind  OptionalHistoryKind
}

pub struct HistoryEntrySerialize {
pub:
	// /**  Content hash (blake3 hex); identifies the stored blob. Empty for labels. */
	id           string
	path         IpcPath
	timestamp_ms NullableF64
	// /**  e.g. "Saved", "External change", "Deleted", "Before refactoring: Move". */
	label string
	size  f64
	kind  HistoryKind
}

pub enum HistoryKind {
	snapshot
	label
}

// /**  Branch and tip confirmed in the UI before editing history. */
pub struct HistoryTip {
pub:
	branch NullableString
	commit string
}

// /**  Snapshot of host-wide CPU, memory, network, disk and process usage. */
pub struct HostMetrics {
pub:
	// /**  Overall CPU utilization across all logical cores (`0..=100`); `null` on the first sample. */
	cpu_percent NullableF64
	// /**  Logical CPU cores available to this host or container. */
	cpu_cores f64
	// /**  Unix 1m, 5m, 15m load averages; `null` on Windows. */
	load_average NullableHostMetricsLoadAverageValue
	// /**  Host or container memory in use, in bytes. */
	memory_used_bytes NullableF64
	// /**  Total physical (or container limit) memory, in bytes. */
	memory_total_bytes NullableF64
	// /**  Bytes/s received across non-loopback network interfaces; `null` on the first sample or unsupported OS. */
	net_rx_bytes_per_sec NullableF64
	// /**  Bytes/s sent across non-loopback network interfaces; `null` on the first sample or unsupported OS. */
	net_tx_bytes_per_sec NullableF64
	// /**  Bytes/s read from block storage; `null` on the first sample or unsupported OS. */
	disk_read_bytes_per_sec NullableF64
	// /**  Bytes/s written to block storage; `null` on the first sample or unsupported OS. */
	disk_write_bytes_per_sec NullableF64
	// /**  Free bytes available to the user on the project volume (or `$HOME` fallback). */
	disk_available_bytes NullableF64
	// /**  Total capacity in bytes of the project volume (or `$HOME` fallback). */
	disk_total_bytes NullableF64
	// /**  Uptime of the backend process in milliseconds. */
	uptime_ms NullableF64
	// /**  OpenIDEA backend, language servers, runs, terminals, debug adapters and agents (`includeProcesses = true`). */
	processes []ProcessMemory
	// /**  Highest-usage processes on the host outside OpenIDEA's own process tree (`includeProcesses = true`). */
	external_processes []HostProcess
}

// /**  One process outside OpenIDEA's own process tree on the host (read-only in the UI). */
pub struct HostProcess {
pub:
	pid          f64
	name         string
	cpu_percent  NullableF64
	memory_bytes NullableF64
}

// /**  What triggered a hot reload; `flutter debug_adapter` takes it as `reason`. */
pub enum HotReloadReason {
	manual
	save
}

// /**  Whether compiled classes are reloaded into running Java debug sessions after compilation. */
pub enum HotSwapPolicy {
	ask
	always
	never
}

// /**  Result of [`DebugManager::redefine_classes`]. */
pub struct HotSwapResult {
pub:
	// /**  Fully qualified names of the classes reloaded (empty: nothing had changed). */
	changed_classes []string
	error_message   NullableString
}

pub struct Hover {
pub:
	contents Markup
	range    NullableRange
}

// /**  An action rendered at the left edge of a line and revealed by hover. */
pub struct HoverAction {
pub:
	// /**  The line the button is drawn on; normally the declaration line. */
	line f64
	// /**  First line whose leftmost strip reveals this action, inclusive. */
	start_line f64
	// /**  Last line whose leftmost strip reveals this action, inclusive. */
	end_line f64
	icon     NullableString
	label    string
	tooltip  NullableString
	command  string
	argument NullableString
}

// /**  One request with its outcome. */
pub struct HttpExchange {
pub:
	entry    HttpHistoryEntry
	request  PreparedRequest
	response NullableHttpResponse
}

pub struct HttpHistoryEntry {
pub:
	id string
	// /**  Unix epoch, ms. */
	time_ms NullableF64
	name    NullableString
	method  string
	url     string
	// /**  `None` when the request failed. */
	status   NullableF64
	total_ms NullableF64
	// /**  The `.http` file the request came from. */
	file  NullableString
	error NullableString
}

// /**  One request of a file, as shown by the gutter and the Run All list. */
pub struct HttpRequestBlock {
pub:
	// /**  0-based index among the file's requests. */
	index  f64
	name   NullableString
	method string
	// /**  URL as written (variables not substituted). */
	url string
	// /**  0-based line of the request line. */
	line f64
	// /**  First and last line (0-based, inclusive) of the block, separator excluded. */
	start_line f64
	end_line   f64
}

pub struct HttpResponse {
pub:
	status       f64
	status_text  string
	version      string
	headers      []HttpResponseHeadersItem
	content_type NullableString
	// /**  Followed redirects, first hop first; empty when not redirected. */
	redirects OptionalArrayRedirectHop
	// /**  Body as text (lossy UTF-8); `None` for binary bodies. */
	body NullableString
	// /**  Size in bytes as received (after decompression). */
	size      NullableF64
	truncated bool
	// /**  Request start → response headers. */
	ttfb_ms NullableF64
	// /**  Request start → body fully read. */
	total_ms NullableF64
}

pub enum HunkKind {
	added
	modified
	deleted
}

// /**  A hunk identified by its line ranges (0-based), see [`LineHunk`]. */
pub struct HunkRange {
pub:
	start     f64
	lines     f64
	old_start f64
	old_lines f64
}

// /**
//  *  The single error type that crosses the IPC boundary.
//  *
//  *  Crates keep rich internal errors and convert at their public edge; the UI
//  *  switches on `kind` and shows `message`.
//  */
pub struct IdeError {
pub:
	kind    ErrorKind
	message string
	// /**  Structured detail for errors the UI acts on; `null` for plain errors. */
	data OptionalNullableErrorData
}

pub type IdeEvent = IdeEventDbSourcesChanged
	| IdeEventPlotAdded
	| IdeEventMcpRequest
	| IdeEventMcpRequestClosed
	| IdeEventWindowGroupsChanged
	| IdeEventMcpBackgroundProjectsChanged
	| IdeEventWindowFullscreenChanged
	| IdeEventRemoteConnectionLost
	| IdeEventProjectTrustChanged
	| IdeEventDirenv
	| IdeEventFlutterDevices
	| IdeEventFsChanged
	| IdeEventExcludedDirsChanged
	| IdeEventDocPatched
	| IdeEventDocDirty
	| IdeEventDocDiskConflict
	| IdeEventWorkspaceEditApplied
	| IdeEventDocLanguage
	| IdeEventDiagnostics
	| IdeEventTask
	| IdeEventIndexState
	| IdeEventVcsChanged
	| IdeEventLanguageServer
	| IdeEventLanguageServerWarning
	| IdeEventLanguageServerRemoved
	| IdeEventLspRefresh
	| IdeEventLspMessageRequest
	| IdeEventLspShowDocument
	| IdeEventLspMessageRequestDone
	| IdeEventTerminalExited
	| IdeEventRunExited
	| IdeEventDebug
	| IdeEventNotify
	| IdeEventSettingsChanged
	| IdeEventUpdateStatusChanged
	| IdeEventUpdateAvailable
	| IdeEventProjectRootsChanged
	| IdeEventAskpass
	| IdeEventAskpassDone
	| IdeEventNotebookKernel

// /**  An identifier-like token whose text equals the searched name. */
pub struct IdentifierOccurrence {
pub:
	range Range
	// /**  Node kind, e.g. `identifier`, `type_identifier`, `property_identifier`. */
	kind string
	// /**
	// 	 *  Member / label position (`obj.name`, `name: value` labels): refers to
	// 	 *  a member, not to a variable in scope.
	// 	 */
	qualified bool
}

pub enum IgnoreDestination {
	gitignore
	local_exclude
}

pub type ImportedRunConfig = ImportedRunConfigSerialize | ImportedRunConfigDeserialize

pub struct ImportedRunConfigDeserialize {
pub:
	config RunConfigDeserialize
	// /**  Keys of the source entry with no equivalent here (`preLaunchTask`, `justMyCode`…). */
	ignored []string
}

pub struct ImportedRunConfigSerialize {
pub:
	config RunConfigSerialize
	// /**  Keys of the source entry with no equivalent here (`preLaunchTask`, `justMyCode`…). */
	ignored []string
}

pub enum ImportsOnPaste {
	ask
	always
	never
}

pub struct IncomingRefsReport {
pub:
	branches []UnfetchedBranch
	errors   []IncomingRemoteError
}

pub struct IncomingRemoteError {
pub:
	remote string
	error  IdeError
}

pub type IndentConfig = IndentConfigSerialize | IndentConfigDeserialize

pub struct IndentConfigDeserialize {
pub:
	tab_size      f64
	insert_spaces bool
}

pub struct IndentConfigSerialize {
pub:
	tab_size      f64
	insert_spaces bool
}

pub enum IndentStyle {
	space
	tab
}

// /**  A published plugin version. */
pub type IndexEntry = IndexEntrySerialize | IndexEntryDeserialize

// /**  A published plugin version. */
pub struct IndexEntryDeserialize {
pub:
	id          string
	name        string
	version     string
	description OptionalString
	// /**  Localized descriptions keyed by BCP 47 language tag (e.g. `zh-CN`). */
	description_locales OptionalMapString
	authors             OptionalArrayString
	publisher           string
	// /**  The package, relative to the index (or an absolute URL). */
	download string
	// /**  [`package_digest`] of its contents. */
	digest       string
	capabilities OptionalArrayString
	// /**
	// 	 *  The plugin API versions it loads in (a semver requirement): its
	// 	 *  manifest's `engines.openidea` and the API its component was built for.
	// 	 *  Required: an entry without one is offered to no IDE.
	// 	 */
	engine OptionalString
	// /**  Marketplace categories (`CATEGORIES`); an IDE ignores those it doesn't know. */
	categories OptionalArrayString
	// /**
	// 	 *  The manifest's icon, sanitised by whoever wrote the index and again by
	// 	 *  the IDE before showing it.
	// 	 */
	icon OptionalNullablePluginIcon
	// /**  Where to read more: the manifest's homepage, else the registry's source repository. */
	homepage OptionalNullableString
	// /**  This version's release notes (the manifest's `change-notes`). */
	notes OptionalNullableString
	// /**  Localized release notes keyed by BCP 47 language tag (e.g. `zh-CN`). */
	notes_locales OptionalMapString
	// /**  Downloads of the plugin's packages, as counted by whoever serves them. */
	downloads OptionalNullableF64
	// /**  Picked by the marketplace's maintainers. */
	featured OptionalBool
	// /**
	// 	 *  Project-relative paths whose presence makes the plugin worth suggesting
	// 	 *  (`pom.xml`, `config/routes.rb`).
	// 	 */
	suggest OptionalArrayString
}

// /**  A published plugin version. */
pub struct IndexEntrySerialize {
pub:
	id          string
	name        string
	version     string
	description string
	// /**  Localized descriptions keyed by BCP 47 language tag (e.g. `zh-CN`). */
	description_locales OptionalMapString
	authors             []string
	publisher           string
	// /**  The package, relative to the index (or an absolute URL). */
	download string
	// /**  [`package_digest`] of its contents. */
	digest       string
	capabilities []string
	// /**
	// 	 *  The plugin API versions it loads in (a semver requirement): its
	// 	 *  manifest's `engines.openidea` and the API its component was built for.
	// 	 *  Required: an entry without one is offered to no IDE.
	// 	 */
	engine string
	// /**  Marketplace categories (`CATEGORIES`); an IDE ignores those it doesn't know. */
	categories []string
	// /**
	// 	 *  The manifest's icon, sanitised by whoever wrote the index and again by
	// 	 *  the IDE before showing it.
	// 	 */
	icon NullablePluginIcon
	// /**  Where to read more: the manifest's homepage, else the registry's source repository. */
	homepage NullableString
	// /**  This version's release notes (the manifest's `change-notes`). */
	notes NullableString
	// /**  Localized release notes keyed by BCP 47 language tag (e.g. `zh-CN`). */
	notes_locales OptionalMapString
	// /**  Downloads of the plugin's packages, as counted by whoever serves them. */
	downloads NullableF64
	// /**  Picked by the marketplace's maintainers. */
	featured bool
	// /**
	// 	 *  Project-relative paths whose presence makes the plugin worth suggesting
	// 	 *  (`pom.xml`, `config/routes.rb`).
	// 	 */
	suggest []string
}

pub struct IndexStatus {
pub:
	indexing bool
	files    f64
	symbols  f64
}

pub struct IndexedMarker {
pub:
	range     Range
	targets   []Location
	plugin_id string
	// /**  The `[[contributes.markerIcons]]` id whose `markers` prefix matches the marker's key. */
	icon NullableString
}

// /**  Injection data. */
pub struct Injection {
pub:
	range    Range
	language string
}

pub struct InlayHint {
pub:
	position      Pos
	label         string
	kind          InlayKind
	padding_left  bool
	padding_right bool
	tooltip       NullableString
	// /**
	// 	 *  The label's parts when the server split it (empty for a plain label);
	// 	 *  their values concatenate to `label`.
	// 	 */
	parts []InlayLabelPart
	// /**  The edits that turn the hint into code (an annotation and any import it needs). */
	text_edits []TextEdit
}

// /**  Editor › Inlay Hints. */
pub struct InlayHintsSettings {
pub:
	types      OptionalBool
	parameters OptionalBool
	// /**  Hints of other kinds (chaining, closing labels…). */
	other OptionalBool
	// /**  The Dart server's closing labels (`// Column` after a widget's closing bracket). */
	closing_labels     OptionalBool
	disabled_languages OptionalArrayString
	// /**  Code vision as a whole (usages, author and language-server lenses); the switches below apply while it is on. */
	code_vision OptionalBool
	// /**  Code vision: usages above declarations. */
	code_vision_usages OptionalBool
	// /**  Code vision: last author of a declaration (VCS blame) beside its usages. */
	code_vision_author OptionalBool
	// /**  Code vision: "no usages" on declarations nothing uses (IDEA shows it; clicking searches everywhere). */
	code_vision_no_usages OptionalBool
	// /**  Code vision: where the usages go, above the declaration or at the end of its line. */
	code_vision_usages_position OptionalCodeVisionPosition
	// /**  Code vision: where the author goes, above the declaration or at the end of its line. */
	code_vision_author_position OptionalCodeVisionPosition
}

pub enum InlayKind {
	field_type
	parameter
	other
	closing_label
}

// /**  One part of an inlay hint label, e.g. a type name that navigates to its declaration. */
pub struct InlayLabelPart {
pub:
	value   string
	tooltip NullableString
	// /**  Declaration the part stands for (⌘-click navigates there). */
	location NullableLocation
}

// /**  One `textDocument/inlineCompletion` suggestion (ghost text at the caret). */
pub struct InlineCompletionItem {
pub:
	// /**  Text that replaces `range`; snippets arrive as their plain text. */
	insert_text string
	// /**  Replaced range; `None` inserts at the caret. */
	range NullableRange
	// /**  What the typed text is matched against while the suggestion stays shown (default: `insert_text`). */
	filter_text NullableString
	// /**  Run after the suggestion is accepted. */
	command NullableCommand
	server  ServerId
}

// /**
//  *  Editor › General › Inline Completion: ghost text from language servers that
//  *  support `textDocument/inlineCompletion` (LSP 3.18).
//  */
pub struct InlineCompletionSettings {
pub:
	enabled OptionalBool
	// /**  Ask only once typing has paused for `pause_ms`, instead of right after each change. */
	only_on_pause      OptionalBool
	pause_ms           OptionalF64
	disabled_languages OptionalArrayString
}

// /**  The focused editor's input mode and optional visual sub-mode. */
pub struct InputMode {
pub:
	path string
	mode string
	sub  NullableString
}

pub type InspectEvent = InspectEventStarted | InspectEventFile | InspectEventDone

pub struct InspectSummary {
pub:
	// /**  Files inspected by a language server. */
	files    f64
	problems f64
	// /**  Files in scope no language server serves. */
	skipped f64
	// /**  Files whose server failed or never became ready. */
	failed     f64
	cancelled  bool
	elapsed_ms f64
}

pub struct InspectedFile {
pub:
	path        IpcPath
	rel_path    string
	diagnostics []Diagnostic
}

// /**  IDEA's highlighting levels. */
pub enum InspectionLevel {
	error
	warning
	weak_warning
	server_problem
	typo
	field_none
}

// /**  Changes to one inspection; absent fields keep the inspection's defaults. */
pub struct InspectionOverride {
pub:
	enabled  OptionalNullableBool
	severity OptionalNullableInspectionLevel
	// /**
	// 	 *  The inspection's own options (Typo: `processCode`, `processLiterals`,
	// 	 *  `processComments`); absent ones keep their defaults.
	// 	 */
	options OptionalNullableMapBool
}

pub struct InspectionSettings {
pub:
	// /**
	// 	 *  Profile in effect for the project: `default`, `project`, or a copy
	// 	 *  as `ide:<key>` / `project:<key>`.
	// 	 */
	profile OptionalString
	// /**  The `Default` profile (IDE level): inspection id → override. */
	default OptionalMapInspectionOverride
	// /**  The `Project Default` profile (stored with the project). */
	project OptionalMapInspectionOverride
	// /**  Profiles copied at IDE level (global settings), by key. */
	ide_profiles OptionalMapCustomInspectionProfile
	// /**  Profiles copied at project level (project settings), by key. */
	project_profiles OptionalMapCustomInspectionProfile
}

// /**  A command line that installs a missing tool (run in the Run tool window). */
pub struct InstallCommand {
pub:
	command string
	args    []string
	cwd     NullableString
}

// /**  Streamed install progress. */
pub type InstallEvent = InstallEventLine | InstallEventProgress

// /**  What the install page shows before anything is copied. */
pub struct InstallPreview {
pub:
	id            string
	name          string
	version       string
	description   string
	authors       []string
	has_code      bool
	capabilities  []CapabilityInfo
	contributions []ContributionCount
	warnings      []string
	// /**  Version currently installed under the same id. */
	replaces NullableString
	// /**  Not signed by a publisher the marketplace index trusts: warn the user. */
	unsigned bool
	// /**  The verified publisher. */
	publisher NullableString
	// /**
	// 	 *  Replaces an installed copy signed with another key, which didn't
	// 	 *  endorse this package's (or this one is unsigned): the user confirms it
	// 	 *  ([`Consent::signer_change`]).
	// 	 */
	signer_changed bool
	// /**
	// 	 *  Something to confirm: a first install, an unsigned package, another
	// 	 *  signer, or capabilities the installed version wasn't granted or
	// 	 *  refused. Without, an update installs with the grants it has.
	// 	 */
	needs_consent bool
}

pub struct InstallRemoteSkillRequest {
pub:
	owner   string
	repo    string
	git_ref string
	// /**
	// 	 *  Root tree SHA returned by the preview. The install reads exactly this tree, so commits pushed
	// 	 *  to `git_ref` after the user reviewed the preview are never installed.
	// 	 */
	tree_sha string
	subpath  string
	scope    McpScope
	// /**  Must be `true` when the static security scan produces any warnings. */
	confirm_warnings OptionalBool
	// /**  Must be `true` to replace an existing folder of the same name in `scope`. */
	overwrite OptionalBool
}

// /**  The settings folder of a JetBrains IDE (or Android Studio) of this user. */
pub struct InstalledIdeSettings {
pub:
	// /**  The IDE and its version: `IntelliJ IDEA 2025.2`. */
	ide string
	// /**  What Import Settings reads. */
	path IpcPath
}

// /**  A theme of a plugin installed in a JetBrains IDE. */
pub struct InstalledIntellijTheme {
pub:
	// /**  The IDE and its version: `IntelliJ IDEA 2025.2`. */
	ide string
	// /**  The plugin's name. */
	plugin string
	// /**  What to import: the plugin's folder or jar. */
	path       IpcPath
	theme_id   string
	theme_name string
	dark       bool
	// /**  The IDE is set to this theme. */
	active bool
}

// /**  One disassembled instruction. */
pub type Instruction = InstructionSerialize | InstructionDeserialize

// /**  One disassembled instruction. */
pub struct InstructionDeserialize {
pub:
	// /**  Address as the adapter writes it (`0x5555…`); also a memory reference for the next request. */
	address string
	// /**  The instruction in the adapter's syntax (`mov    -0x28(%rbp),%rax`). */
	instruction string
	// /**  Its machine code as hex (`488b45d8`), when the adapter sends it. */
	bytes OptionalNullableString
	// /**  The function it belongs to, when the adapter names it (often on the first instruction only). */
	symbol OptionalNullableString
}

// /**  One disassembled instruction. */
pub struct InstructionSerialize {
pub:
	// /**  Address as the adapter writes it (`0x5555…`); also a memory reference for the next request. */
	address string
	// /**  The instruction in the adapter's syntax (`mov    -0x28(%rbp),%rax`). */
	instruction string
	// /**  Its machine code as hex (`488b45d8`), when the adapter sends it. */
	bytes OptionalNullableString
	// /**  The function it belongs to, when the adapter names it (often on the first instruction only). */
	symbol OptionalNullableString
}

pub struct IntellijThemeFile {
pub:
	// /**  The `themeProvider` id (what `laf.xml` names), or the file name without `.theme.json`. */
	id string
	// /**  The `.theme.json`, comments removed. */
	theme string
	// /**  The editor scheme (`.icls` XML) its `editorScheme` names, when the plugin has it. */
	editor_scheme NullableString
}

// /**  A theme plugin's themes, as read from its files. */
pub struct IntellijThemeSource {
pub:
	// /**  The plugin's `<name>`, or the theme's for a loose file. */
	name      string
	plugin_id NullableString
	version   NullableString
	vendor    NullableString
	themes    []IntellijThemeFile
}

// /**  A member Extract Interface can declare in the new interface. */
pub struct InterfaceMember {
pub:
	name string
	// /**  The method's return type or the field's type. */
	type_name string
	// /**  The method's parameter types; `None` for a field. */
	parameters NullableArrayString
	// /**  The server's handle of the member, passed back unchanged. */
	handle_identifier string
}

// /**  Why an in-flight turn stopped before completing. */
pub enum InterruptionReason {
	window_close
	quit
	restart
	backend_upgrade
	backend_stop
	unexpected_exit
	network_timeout
}

// /**  Optional parts of the invalidation; the symbol index is always rebuilt. */
pub struct InvalidateCachesOptions {
pub:
	// /**  Local History of every project. */
	local_history OptionalBool
	// /**  Language server workspaces (jdtls `-data`, …): servers re-import the project. */
	language_servers OptionalBool
	// /**  Build tool sync results (Maven / Gradle) and other per-project caches. */
	build_caches OptionalBool
}

// /**  One simulator `simctl list devices available` reports. */
pub struct IosSimulator {
pub:
	udid string
	name string
	// /**  The runtime, as Xcode shows it: `iOS 27.0`. */
	runtime string
	// /**  `Booted`, `Shutdown`, `Booting`, `Shutting Down`. */
	state string
}

// /**  A binary argument or result of an IPC command. */
pub type IpcBytes = string

// /**  A path field of an IPC type. */
pub type IpcPath = string

pub enum Isolation {
	worktree
	local
}

pub struct IssueLink {
pub:
	// /**  Regular expression matched in commit messages. */
	pattern OptionalString
	// /**  Link with `$0` (whole match) / `$1`… (groups) placeholders. */
	link OptionalString
}

// /**  Result of `java/buildWorkspace` (jdtls `BuildWorkspaceStatus`). */
pub enum JavaBuildStatus {
	failed
	succeeded
	with_errors
	cancelled
}

// /**  One error diagnostic; `line` / `column` are 1-based for display. */
pub struct JavaCompileError {
pub:
	path    IpcPath
	line    f64
	column  f64
	message string
}

// /**  Everything needed to launch a class of a module: build outcome, classpath and JDK. */
pub struct JavaLaunchInfo {
pub:
	// /**  `None` when no build was requested. */
	build        NullableJavaBuildStatus
	project_root NullableString
	class_paths  []string
	module_paths []string
	// /**  Path list separator of the host that runs the JVM. */
	path_list_separator string
	// /**  JDK home jdtls compiles the project against. */
	java_home NullableString
	// /**  The `java` launcher to use (filled in by the caller from the installed JDKs). */
	java_exec NullableString
	// /**
	// 	 *  How a launcher that builds the command line itself must shorten it (java-debug's
	// 	 *  `shortenCommandLine`: `none` | `jarmanifest` | `argfile`; filled in by the caller).
	// 	 */
	shorten_command_line NullableString
	// /**  First compile errors of the workspace when the build had errors. */
	errors []JavaCompileError
	// /**  All compile errors (`errors` is capped). */
	error_count f64
	// /**  Likely causes of the errors worth telling the user (e.g. a missing Lombok agent). */
	hints []string
}

pub struct JavaSettings {
pub:
	// /**
	// 	 *  Project JDK home; empty = per module, the installed JDK matching the
	// 	 *  Java version it targets.
	// 	 */
	jdk OptionalString
	// /**  Project Java language level (`8`, `11`, `17`, `21`, `25`); empty = SDK default. */
	language_level OptionalString
	// /**
	// 	 *  JDK home the Java language server (jdtls) runs on, apart from the project
	// 	 *  JDK (IDEA's "JDK for importer"); empty = the project JDK when new enough,
	// 	 *  else the first installed one that is.
	// 	 */
	jdtls_jdk OptionalString
	// /**
	// 	 *  Extra JVM options for the Java language server (jdtls), space-separated
	// 	 *  (VS Code's `java.jdt.ls.vmargs`).
	// 	 */
	jdtls_vm_args OptionalString
	// /**  Share one JDT LS across builds in an ordinary project window; other windows remain separate. */
	jdtls_shared OptionalBool
	// /**
	// 	 *  JDK homes added by hand (Platform Settings › SDKs › Add JDK from Disk…), listed with the
	// 	 *  detected ones.
	// 	 */
	added_jdks OptionalArrayString
	// /**  Build Tools › Maven. */
	maven OptionalMavenSettings
	// /**  Build Tools › Gradle. */
	gradle OptionalGradleSettings
}

// /**  Java versions a vendor publishes. */
pub struct JdkReleases {
pub:
	// /**  Feature versions, newest first. */
	versions []f64
	// /**  The long-term-support ones among them. */
	lts []f64
	// /**  The version offered first (the newest LTS). */
	recommended f64
}

// /**  A JDK distribution the IDE can download. */
pub struct JdkVendor {
pub:
	id   string
	name string
}

// /**
//  *  A JetBrains IDE's settings folder or exported archive: every
//  *  entry name, and the text of the entries OpenIDEA maps (the frontend does the mapping).
//  */
pub struct JetBrainsSettings {
pub:
	entries []string
	// /**
	// 	 *  Entry name → text, for the files OpenIDEA reads: `colors/*.icls`, `keymaps/*.xml`,
	// 	 *  `codestyles/*.xml`, `templates/*.xml`, `inspection/*.xml`, some of `options/`, and the plugin lists
	// 	 *  `installed.txt` and `disabled_plugins.txt` (plugin ids, one per line).
	// 	 */
	files map[string]string
}

// /**  The script frame that made a request, where the browser ran it (0-based line and column). */
pub struct JsInitiator {
pub:
	function string
	url      string
	line     f64
	column   f64
}

// /**
//  *  What a debugged page's browser reports about a request, reduced to what the Network view
//  *  shows. Events of one request share `request_id`; each kind fills its own fields.
//  */
pub struct JsNetworkEvent {
pub:
	kind       JsNetworkKind
	request_id string
	// /**  The browser's monotonic clock, comparable between the events of a page. */
	timestamp_ms f64
	// /**  Request and response. */
	url    NullableString
	method NullableString
	// /**  `Fetch`, `XHR`, `Script`, `Document`, … */
	resource_type NullableString
	status        NullableF64
	mime_type     NullableString
	// /**  The request's headers, or the response's. */
	headers map[string]string
	// /**  Bytes received over the network, once finished. */
	encoded_length NullableF64
	error_text     NullableString
	initiator      NullableJsInitiator
}

// /**  Which step of a request a [`JsNetworkEvent`] reports. */
pub enum JsNetworkKind {
	request
	response
	finished
	failed
}

// /**  The body of a response, as text or as the browser's base64 for binary content. */
pub struct JsResponseBody {
pub:
	body           string
	base64_encoded bool
	// /**  The body was longer than [`RESPONSE_BODY_LIMIT`] and is cut there. */
	truncated bool
}

// /**  A response given in place of the server's to every request whose URL contains `url_contains`. */
pub struct JsResponseRule {
pub:
	url_contains string
	status       f64
	content_type string
	body         string
}

// /**  A schema for the JSON and YAML files matching `files`; wins over a built-in SchemaStore mapping. */
pub struct JsonSchemaMapping {
pub:
	name OptionalString
	// /**  A URL, or a file path relative to the project. */
	schema OptionalString
	// /**  Project-relative paths or glob patterns (`config/*.json`, `**\/*.app.yaml`). */
	files OptionalArrayString
}

// /**  The test JVM of OpenIDEA's JUnit runner. */
pub struct JunitLaunch {
pub:
	class_paths []string
	// /**  Surefire's `argLine`, then its system properties as `-Dkey=value`. */
	vm_args           []string
	env               map[string]string
	working_directory NullableString
	// /**  The Surefire settings that were applied (`argLine`, `systemPropertyVariables`…), for the console. */
	surefire []string
}

// /**  A Jupyter server notebooks can run on. */
pub struct JupyterServer {
pub:
	// /**  Base URL, ending in `/`. */
	url     string
	kernels []KernelSpec
}

// /**  The backend that reads a debugged JVM's objects (instances, fields, referrers). */
pub type JvmBackendState = JvmBackendStateReady
	| JvmBackendStateUnsupported
	| JvmBackendStateDegraded
	| JvmBackendStateClosed

pub struct JvmClassRow {
pub:
	name         string
	field_module NullableString
	instances    f64
	bytes        f64
	// /**  Change since the previous snapshot; `None` on the first one and for ambiguous rows. */
	delta_instances NullableF64
	delta_bytes     NullableF64
	// /**  Several classes share this name (different class loaders), so it has no delta. */
	ambiguous bool
}

// /**  For arrays `name` is `"[i]"`. */
pub struct JvmField {
pub:
	name  string
	value JvmValue
}

pub type JvmFieldsResult = JvmFieldsResultReady | JvmFieldsResultUnavailable

pub struct JvmFilePresentation {
pub:
	path         string
	presentation JvmPresentation
}

pub type JvmHeapUnavailable = JvmHeapUnavailableMemory
	| JvmHeapUnavailableNotEnoughDiskSpace
	| JvmHeapUnavailableDumpFailed
	| JvmHeapUnavailableDumpTimedOut

pub type JvmInspectUnavailable = JvmInspectUnavailableNoBackend
	| JvmInspectUnavailableUnsupported
	| JvmInspectUnavailableNotSuspended
	| JvmInspectUnavailableStale
	| JvmInspectUnavailableCollected
	| JvmInspectUnavailableClassNotLoaded
	| JvmInspectUnavailableVmNotFound
	| JvmInspectUnavailableTimedOut
	| JvmInspectUnavailableBackendClosed

pub type JvmInstancesResult = JvmInstancesResultReady | JvmInstancesResultUnavailable

pub type JvmMemoryResult = JvmMemoryResultReady | JvmMemoryResultUnavailable

pub struct JvmMemorySnapshot {
pub:
	// /**  Largest `bytes` first. */
	rows            []JvmClassRow
	total_instances f64
	total_bytes     f64
	// /**  Empty when unknown. */
	java_version          string
	taken_while_suspended bool
	// /**  A previous snapshot from the same source exists; deltas are against it. */
	has_baseline bool
	// /**  Wall time of the histogram or count request. */
	elapsed_ms f64
	source     JvmMemorySource
}

pub enum JvmMemorySource {
	histogram
	debugger
}

pub type JvmMemoryUnavailable = JvmMemoryUnavailableAttachedJvmNotFound
	| JvmMemoryUnavailableListenModeNotSupported
	| JvmMemoryUnavailableUnsupportedPlatform
	| JvmMemoryUnavailableNoJvmProcess
	| JvmMemoryUnavailableListenerNotRunning
	| JvmMemoryUnavailableUnsafeWhileSuspended
	| JvmMemoryUnavailableProgramExited
	| JvmMemoryUnavailableTimedOut

pub struct JvmObjectRef {
pub:
	// /**  The `generation` of the [`JvmInstancesResult`] the object came from. */
	generation f64
	id         f64
}

pub struct JvmPresentation {
pub:
	kind        NullableJvmTypeKind
	spring_boot bool
	runnable    bool
	// /**  `@Deprecated`, or a Java `@deprecated` Javadoc tag. */
	deprecated bool
}

pub struct JvmReferrer {
pub:
	value JvmValue
	// /**  Field names, or `"[i]"` for array slots, through which `value` points at the object. */
	via []string
}

pub type JvmReferrersResult = JvmReferrersResultReady | JvmReferrersResultUnavailable

pub struct JvmThreadDump {
pub:
	text string
	pid  f64
	// /**  Empty when unknown. */
	java_version          string
	taken_while_suspended bool
	// /**  Wall time of the `Thread.print` request. */
	elapsed_ms f64
	// /**  `Thread.dump_to_file -format=json`, which also lists virtual threads; JDK 21+ only. */
	virtual_json NullableString
	// /**  Why `virtual_json` is missing from a JDK 21+ dump; none below 21. */
	virtual_note NullableVirtualThreadsNote
}

pub type JvmThreadsResult = JvmThreadsResultReady | JvmThreadsResultUnavailable

pub type JvmThreadsUnavailable = JvmThreadsUnavailableJvm
	| JvmThreadsUnavailableListenerDidNotStart
	| JvmThreadsUnavailableRemoteRun
	| JvmThreadsUnavailableFailed

pub enum JvmTypeKind {
	class
	abstract_class
	field_interface
	field_enum
	record
	annotation
	exception
	object
}

pub type JvmValue = JvmValueNull
	| JvmValuePrimitive
	| JvmValueString
	| JvmValueBoxed
	| JvmValueObject
	| JvmValueArray

// /**  A kernel spec a Jupyter server offers. */
pub struct KernelSpec {
pub:
	name         string
	display_name string
}

// /**  Editor › Code Style › <Language> › Tabs and Indents (unset fields inherit). */
pub type LanguageCodeStyle = LanguageCodeStyleSerialize | LanguageCodeStyleDeserialize

// /**  Editor › Code Style › <Language> › Tabs and Indents (unset fields inherit). */
pub struct LanguageCodeStyleDeserialize {
pub:
	// /**  Java formatter: `default` | `intellij` | `custom` (other languages ignore it). */
	formatter OptionalNullableString
	// /**  Eclipse formatter XML; relative paths start at the project root. */
	formatter_path OptionalNullableString
	use_tab        OptionalNullableBool
	tab_size       OptionalNullableF64
	indent         OptionalNullableF64
	hard_wrap_at   OptionalNullableF64
	// /**  Comment Code › Line comment at first column. */
	line_comment_at_first_column OptionalNullableBool
	// /**  Comment Code › Add a space at line comment start. */
	line_comment_add_space OptionalNullableBool
	// /**  PHP: align `=>` in multi-line arrays after formatting (other languages ignore it). */
	align_key_value_pairs OptionalNullableBool
	// /**  PHP: align `=` of consecutive assignment statements after formatting. */
	align_consecutive_assignments OptionalNullableBool
	// /**  SQL › Case › Keywords: `upper` | `lower` | `keep` (other languages ignore it). */
	keyword_case OptionalNullableString
	// /**  SQL › Case › Identifiers (unquoted names): `upper` | `lower` | `keep`. */
	identifier_case OptionalNullableString
	// /**
	// 	 *  Java: organize imports switches to a wildcard import once this many
	// 	 *  classes of one package are used (jdtls `starThreshold`; IDEA's default
	// 	 *  5; unset keeps the language server's default).
	// 	 */
	class_count_to_use_import_with_star OptionalNullableF64
	// /**
	// 	 *  Java: organize imports switches to a wildcard static import once this
	// 	 *  many statically imported names are used (jdtls `staticStarThreshold`;
	// 	 *  IDEA's default 3; unset keeps the language server's default).
	// 	 */
	names_count_to_use_static_import_with_star OptionalNullableF64
	// /**  JavaScript / TypeScript › Punctuation › Semicolons: `ignore` | `insert` | `remove`. */
	semicolons OptionalNullableString
	// /**  JavaScript / TypeScript › Punctuation › Quotes: `auto` | `single` | `double`. */
	quotes OptionalNullableString
	// /**  JavaScript / TypeScript › Spaces, by tsserver format option (`insertSpaceAfterCommaDelimiter`). */
	spaces OptionalMapBool
	// /**
	// 	 *  JavaScript / TypeScript › Imports › Import paths:
	// 	 *  `shortest` | `relative` | `non-relative` | `project-relative`.
	// 	 */
	import_module_specifier OptionalNullableString
	// /**  JavaScript / TypeScript › Imports › Import path ending: `auto` | `minimal` | `index` | `js`. */
	import_module_specifier_ending OptionalNullableString
	// /**  JavaScript / TypeScript › Imports › Do not auto-import from (globs). */
	auto_import_file_exclude_patterns OptionalArrayString
	// /**  JavaScript / TypeScript › Imports › Do not auto-import specifiers matching (regexes). */
	auto_import_specifier_exclude_regexes OptionalArrayString
}

// /**  Editor › Code Style › <Language> › Tabs and Indents (unset fields inherit). */
pub struct LanguageCodeStyleSerialize {
pub:
	// /**  Java formatter: `default` | `intellij` | `custom` (other languages ignore it). */
	formatter OptionalNullableString
	// /**  Eclipse formatter XML; relative paths start at the project root. */
	formatter_path OptionalNullableString
	use_tab        OptionalNullableBool
	tab_size       OptionalNullableF64
	indent         OptionalNullableF64
	hard_wrap_at   OptionalNullableF64
	// /**  Comment Code › Line comment at first column. */
	line_comment_at_first_column OptionalNullableBool
	// /**  Comment Code › Add a space at line comment start. */
	line_comment_add_space OptionalNullableBool
	// /**  PHP: align `=>` in multi-line arrays after formatting (other languages ignore it). */
	align_key_value_pairs OptionalNullableBool
	// /**  PHP: align `=` of consecutive assignment statements after formatting. */
	align_consecutive_assignments OptionalNullableBool
	// /**  SQL › Case › Keywords: `upper` | `lower` | `keep` (other languages ignore it). */
	keyword_case OptionalNullableString
	// /**  SQL › Case › Identifiers (unquoted names): `upper` | `lower` | `keep`. */
	identifier_case OptionalNullableString
	// /**
	// 	 *  Java: organize imports switches to a wildcard import once this many
	// 	 *  classes of one package are used (jdtls `starThreshold`; IDEA's default
	// 	 *  5; unset keeps the language server's default).
	// 	 */
	class_count_to_use_import_with_star OptionalNullableF64
	// /**
	// 	 *  Java: organize imports switches to a wildcard static import once this
	// 	 *  many statically imported names are used (jdtls `staticStarThreshold`;
	// 	 *  IDEA's default 3; unset keeps the language server's default).
	// 	 */
	names_count_to_use_static_import_with_star OptionalNullableF64
	// /**  JavaScript / TypeScript › Punctuation › Semicolons: `ignore` | `insert` | `remove`. */
	semicolons OptionalNullableString
	// /**  JavaScript / TypeScript › Punctuation › Quotes: `auto` | `single` | `double`. */
	quotes OptionalNullableString
	// /**  JavaScript / TypeScript › Spaces, by tsserver format option (`insertSpaceAfterCommaDelimiter`). */
	spaces OptionalMapBool
	// /**
	// 	 *  JavaScript / TypeScript › Imports › Import paths:
	// 	 *  `shortest` | `relative` | `non-relative` | `project-relative`.
	// 	 */
	import_module_specifier OptionalNullableString
	// /**  JavaScript / TypeScript › Imports › Import path ending: `auto` | `minimal` | `index` | `js`. */
	import_module_specifier_ending OptionalNullableString
	// /**  JavaScript / TypeScript › Imports › Do not auto-import from (globs). */
	auto_import_file_exclude_patterns OptionalArrayString
	// /**  JavaScript / TypeScript › Imports › Do not auto-import specifiers matching (regexes). */
	auto_import_specifier_exclude_regexes OptionalArrayString
}

// /**  Language identifier, e.g. `rust`, `typescript`, `kotlin`. Matches LSP `languageId`. */
pub type LanguageId = string

// /**  The UI-facing view of a language. */
pub type LanguageInfo = LanguageInfoSerialize | LanguageInfoDeserialize

// /**  The UI-facing view of a language. */
pub struct LanguageInfoDeserialize {
pub:
	id            LanguageId
	name          string
	extensions    []string
	ui_mode       NullableString
	line_comment  NullableString
	block_comment NullableLanguageInfoDeserializeBlockCommentValue
	indent        NullableIndentConfigDeserialize
	// /**  A debug adapter is configured (breakpoints make sense in these files). */
	debuggable OptionalBool
	// /**  Names of the configured language servers (Settings › Inspections). */
	language_servers OptionalArrayString
	// /**  Exact file names and file-name patterns of the definition (Settings › File Types). */
	filenames OptionalArrayString
	// /**  First-line regex of the definition (shebangs, `<?php`). */
	first_line OptionalNullableString
	// /**  Content of a new scratch file; `$END$` marks where the caret goes. */
	scratch_template OptionalNullableString
	// /**  Syntax nodes whose `<` `>` rainbow brackets colour (Color Scheme › Rainbow brackets). */
	rainbow_brackets OptionalRainbowBracketNodes
}

// /**  The UI-facing view of a language. */
pub struct LanguageInfoSerialize {
pub:
	id            LanguageId
	name          string
	extensions    []string
	ui_mode       NullableString
	line_comment  NullableString
	block_comment NullableLanguageInfoSerializeBlockCommentValue
	indent        NullableIndentConfigSerialize
	// /**  A debug adapter is configured (breakpoints make sense in these files). */
	debuggable OptionalBool
	// /**  Names of the configured language servers (Settings › Inspections). */
	language_servers OptionalArrayString
	// /**  Exact file names and file-name patterns of the definition (Settings › File Types). */
	filenames OptionalArrayString
	// /**  First-line regex of the definition (shebangs, `<?php`). */
	first_line OptionalNullableString
	// /**  Content of a new scratch file; `$END$` marks where the caret goes. */
	scratch_template OptionalNullableString
	// /**  Syntax nodes whose `<` `>` rainbow brackets colour (Color Scheme › Rainbow brackets). */
	rainbow_brackets OptionalRainbowBracketNodes
}

pub type LanguageServerSettings = LanguageServerSettingsSerialize
	| LanguageServerSettingsDeserialize

pub struct LanguageServerSettingsDeserialize {
pub:
	// /**  `false` keeps the server from starting for any language. */
	enabled OptionalBool
	// /**
	// 	 *  Executable to launch instead of the definition's; required for a server
	// 	 *  defined here (one with `languages`).
	// 	 */
	command OptionalString
	// /**  Replaces the definition's arguments. */
	args OptionalNullableArrayString
	// /**  Added to the server's environment. */
	env OptionalMapString
	// /**  Merged over the definition's `initializationOptions` (sent once at startup). */
	initialization_options OptionalNullableJson2Any
	// /**
	// 	 *  Answers the server's `workspace/configuration` requests; changes are pushed
	// 	 *  with `workspace/didChangeConfiguration` without a restart.
	// 	 */
	settings OptionalNullableJson2Any
	// /**
	// 	 *  Language ids a server defined here serves (`python`); empty for the servers
	// 	 *  of the language definitions.
	// 	 */
	languages OptionalArrayString
	// /**  Files marking a workspace root for a server defined here (`pyproject.toml`). */
	root_markers OptionalArrayString
	// /**
	// 	 *  Replaces the definition's `features`: what the server is used for
	// 	 *  (`code-action`, `hover`, …); an empty list means everything.
	// 	 */
	features OptionalNullableArrayString
	// /**
	// 	 *  Replaces the definition's `code-action-kinds` (`refactor`); an empty
	// 	 *  list keeps every kind.
	// 	 */
	code_action_kinds OptionalNullableArrayString
}

pub struct LanguageServerSettingsSerialize {
pub:
	// /**  `false` keeps the server from starting for any language. */
	enabled bool
	// /**
	// 	 *  Executable to launch instead of the definition's; required for a server
	// 	 *  defined here (one with `languages`).
	// 	 */
	command string
	// /**  Replaces the definition's arguments. */
	args OptionalNullableArrayString
	// /**  Added to the server's environment. */
	env map[string]string
	// /**  Merged over the definition's `initializationOptions` (sent once at startup). */
	initialization_options OptionalNullableJson2Any
	// /**
	// 	 *  Answers the server's `workspace/configuration` requests; changes are pushed
	// 	 *  with `workspace/didChangeConfiguration` without a restart.
	// 	 */
	settings OptionalNullableJson2Any
	// /**
	// 	 *  Language ids a server defined here serves (`python`); empty for the servers
	// 	 *  of the language definitions.
	// 	 */
	languages []string
	// /**  Files marking a workspace root for a server defined here (`pyproject.toml`). */
	root_markers []string
	// /**
	// 	 *  Replaces the definition's `features`: what the server is used for
	// 	 *  (`code-action`, `hover`, …); an empty list means everything.
	// 	 */
	features OptionalNullableArrayString
	// /**
	// 	 *  Replaces the definition's `code-action-kinds` (`refactor`); an empty
	// 	 *  list keeps every kind.
	// 	 */
	code_action_kinds OptionalNullableArrayString
}

pub struct LanguagesSettings {
pub:
	// /**  Explicit plugin formatter, by language id. Empty entries use the normal formatter policy. */
	plugin_formatters OptionalMapString
	python            OptionalPythonSettings
	node              OptionalNodeSettings
	php               OptionalPhpSettings
	rust              OptionalRustSettings
	field_go          OptionalGoSettings
	typescript        OptionalTypeScriptSettings
	prettier          OptionalExternalFormatterSettings
	oxfmt             OptionalExternalFormatterSettings
	biome             OptionalExternalFormatterSettings
	// /**  dprint formats every file its configuration covers: `languages` is unused. */
	dprint   OptionalExternalFormatterSettings
	ruff     OptionalExternalFormatterSettings
	black    OptionalExternalFormatterSettings
	java     OptionalJavaSettings
	ruby     OptionalRubySettings
	markdown OptionalMarkdownSettings
	arduino  OptionalArduinoSettings
	zig      OptionalZigSettings
	flutter  OptionalFlutterSettings
}

pub struct LargeCommitFile {
pub:
	path IpcPath
	size f64
}

// /**  What a freshly opened window should do once its frontend is up. */
pub type Launch = LaunchSerialize | LaunchDeserialize

pub struct LaunchConfig {
pub:
	name string
	// /**  DAP adapter name from `languages/*.toml` (or a built-in: codelldb, debugpy, js-debug, delve, netcoredbg). */
	adapter string
	// /**  `launch` or `attach`. */
	request string
	program NullableString
	args    []string
	cwd     NullableString
	env     map[string]string
	// /**
	// 	 *  Adapter specific extra arguments as JSON text, merged into the launch request.
	// 	 *  A `"cargo": {"args": [...], "filter": {"name", "kind"}}` entry builds with cargo
	// 	 *  and launches the produced executable; `"debugServer": <port>` connects to an
	// 	 *  adapter already listening on that local port (e.g. java-debug inside jdtls)
	// 	 *  instead of starting one, `"debugServer": "host:port"` to one on another machine
	// 	 *  (`dlv --headless`, `debugpy --listen`).
	// 	 */
	extra_json NullableString
}

// /**  What a freshly opened window should do once its frontend is up. */
pub struct LaunchDeserialize {
pub:
	// /**  Project folder to open. */
	project NullableString
	// /**
	// 	 *  Files to open in the editor: in `project` once it is open, else in this
	// 	 *  window's project or (without one) in LightEdit.
	// 	 */
	files []IpcPath
	// /**  Remote project to open (Remote Development). */
	remote NullableRemoteLaunch
	// /**  Settings windows: the page to show. */
	settings_page NullableString
	// /**  Settings windows: edit the global layer only ("Settings for New Projects"). */
	new_projects bool
	// /**  Where to place the caret in some of `files` (`openidea --line 12 --column 5 <file>`). */
	positions OptionalArrayFilePosition
	// /**  Comparison windows: the revisions to compare (boxed: most launches have none). */
	comparison OptionalNullableComparisonLaunch
	// /**  Diff windows: the diff to show (boxed: most launches have none). */
	diff_window OptionalNullableDiffLaunchDeserialize
	// /**  `openidea diff a.txt b.txt`: the two files to open in the diff viewer (boxed: most launches have none). */
	diff OptionalNullableDiffFilesLaunch
	// /**  Files requested after the pending diff take focus after it opens. */
	diff_before_files OptionalBool
	// /**  Deployment windows: the server and local selection to compare. */
	deployment OptionalNullableDeploymentLaunch
	// /**  Editor windows: the file to show (Open in New Window → lightweight aux editor). */
	editor OptionalNullableEditorLaunchDeserialize
	// /**  Get from VCS windows: the repository URL to fill in. */
	clone_url OptionalNullableString
}

// /**  What a freshly opened window should do once its frontend is up. */
pub struct LaunchSerialize {
pub:
	// /**  Project folder to open. */
	project NullableString
	// /**
	// 	 *  Files to open in the editor: in `project` once it is open, else in this
	// 	 *  window's project or (without one) in LightEdit.
	// 	 */
	files []IpcPath
	// /**  Remote project to open (Remote Development). */
	remote NullableRemoteLaunch
	// /**  Settings windows: the page to show. */
	settings_page NullableString
	// /**  Settings windows: edit the global layer only ("Settings for New Projects"). */
	new_projects bool
	// /**  Where to place the caret in some of `files` (`openidea --line 12 --column 5 <file>`). */
	positions []FilePosition
	// /**  Comparison windows: the revisions to compare (boxed: most launches have none). */
	comparison NullableComparisonLaunch
	// /**  Diff windows: the diff to show (boxed: most launches have none). */
	diff_window NullableDiffLaunchSerialize
	// /**  `openidea diff a.txt b.txt`: the two files to open in the diff viewer (boxed: most launches have none). */
	diff NullableDiffFilesLaunch
	// /**  Files requested after the pending diff take focus after it opens. */
	diff_before_files bool
	// /**  Deployment windows: the server and local selection to compare. */
	deployment NullableDeploymentLaunch
	// /**  Editor windows: the file to show (Open in New Window → lightweight aux editor). */
	editor NullableEditorLaunchSerialize
	// /**  Get from VCS windows: the repository URL to fill in. */
	clone_url NullableString
}

pub enum LegacyPasswordAction {
	check
	retry
	remove_plaintext
}

pub struct LfsStatus {
pub:
	// /**  `git lfs` runs. */
	installed bool
	// /**  LFS-tracked files (repository-relative) whose checkout is still a pointer file. */
	pointers []string
}

// /**  One SDK or library with its source folders (`< Python 3.12 (.venv) >`). */
pub struct LibraryGroup {
pub:
	// /**  Display name, e.g. `Python 3.12 (.venv)`. */
	name string
	// /**  `python` | `jdk` | `nodeModules` | `nodeCore` | `rust` | `cargo` | `go` | `goModules` | `maven` | `gradle` | `classpath` | `zig` | `zigPackages`. */
	kind  string
	roots []LibraryRoot
}

pub struct LibraryRoot {
pub:
	// /**
	// 	 *  Folder name, e.g. `python3.12` or `site-packages`, the package (`serde 1.0.200`)
	// 	 *  or the archive (`src.zip`, `guava-33.0.0-jre-sources.jar`).
	// 	 */
	name string
	// /**  A folder, or an archive's root (`<archive>!`). */
	path IpcPath
}

// /**  Coverage of one source line. */
pub struct LineCoverage {
pub:
	// /**  0-based. */
	line f64
	// /**  Execution count (JaCoCo: covered instructions); 0 = not covered. */
	hits             f64
	branches_total   f64
	branches_covered f64
}

pub enum LineEnding {
	lf
	cr_lf
	cr
}

// /**  Line-level change against HEAD for editor gutter markers (0-based lines). */
pub struct LineHunk {
pub:
	kind  HunkKind
	start f64
	// /**  Lines in the current text (0 for pure deletions). */
	lines     f64
	old_start f64
	old_lines f64
	// /**  Original text of the hunk, for the inline diff popup / rollback. */
	old_text string
}

// /**  A gutter marker from a plugin's `line-markers` provider. */
pub struct LineMarkerInfo {
pub:
	plugin_id string
	// /**  0-based. */
	line f64
	// /**  `navigate` (default), `implemented`, `implementing`, `run`. */
	icon    NullableString
	tooltip string
	// /**  Opened on click. */
	target NullableLocation
}

pub struct LineMatch {
pub:
	// /**  0-based line. */
	line f64
	// /**
	// 	 *  Line text, truncated around the matches for very long lines: such a line comes as one
	// 	 *  `LineMatch` per window, so the same `line` can repeat.
	// 	 */
	text string
	// /**  UTF-16 column ranges within `text`. */
	ranges []LineMatchRangesItem
	// /**  Column offset of `text` in the real line (non-zero when truncated). */
	text_offset f64
}

// /**  Link from an output element to the input element it came from. */
pub struct Link {
pub:
	parent    NullableF64
	ambiguous bool
}

// /**  What a symbolic link in a revision points to, resolved inside that revision's tree. */
pub enum LinkTarget {
	dir
	file
	unresolved
}

// /**  Settings › System Settings › Caches: where the local data lives. */
pub struct LocalDataInfo {
pub:
	// /**  The directory in use by this run. */
	current string
	// /**  The OS default (what clearing the custom directory returns to). */
	default_dir string
	// /**  The custom root stored by Settings, if any (`current` is `<root>/<identifier>`). */
	custom_root NullableString
	// /**  `OPENIDEA_LOCAL_DATA_DIR` is set and wins over everything Settings stores. */
	env_override bool
}

// /**  What a local definition declares (nvim-treesitter `@local.definition.<kind>`). */
pub enum LocalKind {
	var
	parameter
	function
	field_type
	field_import
	macro
	label
	other
}

// /**  A variable / parameter / nested function defined in a function-level scope. */
pub struct LocalSymbol {
pub:
	name string
	kind LocalKind
	// /**  The declaring identifier. */
	definition Range
	// /**  The scope the definition belongs to (block, function, lambda, loop…). */
	scope Range
	// /**
	// 	 *  Every other occurrence that resolves to this symbol (reads, writes and,
	// 	 *  in languages where assignment declares — Python, Ruby, PHP, Bash —
	// 	 *  re-assignments), document order, excluding `definition`.
	// 	 */
	references []Range
	// /**
	// 	 *  The resolution is unambiguous. `false` when the scope declares the name
	// 	 *  more than once in a language where that is not plain shadowing (JS `var`
	// 	 *  re-declaration, broken Java…): references were split by position and
	// 	 *  callers should confirm before renaming.
	// 	 */
	certain bool
	// /**  The other declarations of the same name in `scope` (empty when `certain`). */
	conflicts []Range
}

// /**  Result of `locals(pos)`. */
pub type Locals = LocalsNoIdentifier | LocalsNotLocal | LocalsLocal

// /**  One looked-up executable. */
pub struct LocatedTool {
pub:
	name string
	// /**  Absolute path, `None` when not found. */
	path NullableString
	// /**  `22.6.0`, `1.85.0-nightly`; only for tools whose version matters. */
	version NullableString
}

// /**  Executables found for "run this file", and where single files are compiled to. */
pub struct LocatedTools {
pub:
	tools       []LocatedTool
	compile_dir IpcPath
}

// /**
//  *  A range inside a specific file, or inside a virtual document (library
//  *  class contents, decompiled code…) that only a language server can provide.
//  */
pub struct Location {
pub:
	// /**
	// 	 *  File path; for virtual targets the URI itself (equal to `uri`), which
	// 	 *  the UI opens as a read-only virtual document.
	// 	 */
	path  IpcPath
	range Range
	// /**  Set for non-`file:` targets, e.g. `jdt://contents/…`. */
	uri OptionalNullableString
}

pub struct LogDetails {
pub:
	message             string
	containing_branches []string
	// /**  Git's verification code: G/U good, B bad, E error, N unsigned, X/Y expired, R revoked. */
	signature   string
	signer      string
	key         string
	fingerprint string
}

pub enum LogLevel {
	debug
	info
	warn
	error
}

// /**
//  *  Per-level colours for console log lines: a line whose level is detected
//  *  (`ERROR`, `WARN`, …) takes the level's colour; ANSI colours the program
//  *  prints itself win over it. Values are CSS colours, usually scheme tokens.
//  */
pub struct LogLevelColors {
pub:
	enabled OptionalBool
	error   OptionalString
	warn    OptionalString
	info    OptionalString
	debug   OptionalString
	trace   OptionalString
}

pub struct LogLocation {
pub:
	dir IpcPath
	// /**  Current log file, if one was written yet. */
	file NullableString
}

// /**  Order of the Git Log (Graph Options › Sort). */
pub enum LogOrder {
	topo
	date
	standard
}

pub struct LogQuery {
pub:
	speed_search  OptionalNullableString
	search_fields OptionalArrayString
	// /**  Jump directly to an indexed window containing this commit (50 rows of context). */
	seek         OptionalNullableString
	retain_until OptionalNullableString
	branch       NullableString
	path         NullableString
	paths        OptionalArrayString
	// /**  File history follows renames; structure filters retain fixed paths. */
	follow OptionalBool
	author NullableString
	text   NullableString
	skip   f64
	limit  f64
	// /**
	// 	 *  A revision range such as `@{u}..HEAD` (commits reachable from the right side but
	// 	 *  not the left). Takes precedence over `branch`.
	// 	 */
	range OptionalNullableString
	// /**  Additional ranges unioned with each other and with selected branches. */
	ranges OptionalArrayString
	// /**  `text` is a regular expression (Log filter `.*`). */
	text_regex OptionalBool
	// /**  `text` matches case-sensitively (Log filter `Cc`). */
	text_match_case OptionalBool
	// /**  More starting revisions next to `branch` (Log Branch filter with several branches). */
	branches OptionalArrayString
	// /**  More author needles next to `author`; a commit matches any of them (Log User filter). */
	authors       OptionalArrayString
	authors_exact OptionalBool
	order         OptionalLogOrder
	// /**  Follow only the first parent of merges (`--first-parent`). */
	first_parent OptionalBool
	// /**  Leave out merge commits (`--no-merges`); their children link to their parents. */
	no_merges OptionalBool
	// /**
	// 	 *  Committer time bounds (epoch ms; `since` inclusive, `until` exclusive). Parents
	// 	 *  outside the range are rewritten to their nearest shown ancestors (or dropped when
	// 	 *  older), so the graph stays connected.
	// 	 */
	since_ms     OptionalNullableF64
	until_ms     OptionalNullableF64
	request      OptionalNullableF64
	summary_only OptionalBool
	// /**  Inclusive refresh boundary. Clients join only verified linear prefixes. */
	stop_at OptionalNullableString
}

// /**  The single-letter logcat priority, in increasing severity. */
pub enum LogcatLevel {
	verbose
	debug
	info
	warn
	error
	fatal
	unknown
}

// /**  One [`LogcatLevel`]-tagged line of `adb logcat -v threadtime`. */
pub struct LogcatLine {
pub:
	// /**  `MM-DD HH:MM:SS.mmm`, as logcat prints it (no year, device time zone). */
	time    string
	pid     f64
	tid     f64
	level   LogcatLevel
	tag     string
	message string
}

pub enum LspRefreshKind {
	inlay_hints
	semantic_tokens
	code_lens
	inheritance
	flutter_outline
}

pub struct MainToolbarSettings {
pub:
	left OptionalArrayString
	// /**  Centred in the toolbar (between the other two groups when they leave too little room). */
	center OptionalArrayString
	right  OptionalArrayString
	// /**  Widgets the user removed. */
	hidden OptionalArrayString
}

pub struct ManifestDependency {
pub:
	package     string
	requirement string
	// /**  UTF-16 offsets of the string's contents (quotes excluded). */
	from f64
	to   f64
}

pub enum MarkdownCommandDirectory {
	project
	file
}

pub enum MarkdownPreviewLayout {
	side_by_side
	stacked
}

// /**  Languages & Frameworks › Markdown. Like IDEA's, it is application-level only. */
pub struct MarkdownSettings {
pub:
	preview_layout OptionalMarkdownPreviewLayout
	// /**  Preview (and notebook Markdown cell) font size in px; unset follows the editor font size. */
	preview_font_size OptionalNullableF64
	// /**
	// 	 *  "Detect commands that can be run right from Markdown files": gutter run icons on
	// 	 *  shell code blocks and on command lines in code blocks.
	// 	 */
	run_commands OptionalBool
	// /**  Where those commands run; unset asks when the project and the file's folder differ. */
	command_directory OptionalNullableMarkdownCommandDirectory
}

// /**  A marketplace entry with what is installed. */
pub type MarketPlugin = MarketPluginSerialize | MarketPluginDeserialize

// /**  A marketplace entry with what is installed. */
pub struct MarketPluginDeserialize {
pub:
	// /**  Installed version, if any. */
	installed NullableString
	// /**  Whether this IDE can load `entry` (the newest version it can, else the newest). */
	compatible bool
	// /**  The publisher's display name, as the index lists it. */
	publisher_name OptionalNullableString
	id             string
	name           string
	version        string
	description    OptionalString
	// /**  Localized descriptions keyed by BCP 47 language tag (e.g. `zh-CN`). */
	description_locales OptionalMapString
	authors             OptionalArrayString
	publisher           string
	// /**  The package, relative to the index (or an absolute URL). */
	download string
	// /**  [`package_digest`] of its contents. */
	digest       string
	capabilities OptionalArrayString
	// /**
	// 	 *  The plugin API versions it loads in (a semver requirement): its
	// 	 *  manifest's `engines.openidea` and the API its component was built for.
	// 	 *  Required: an entry without one is offered to no IDE.
	// 	 */
	engine OptionalString
	// /**  Marketplace categories (`CATEGORIES`); an IDE ignores those it doesn't know. */
	categories OptionalArrayString
	// /**
	// 	 *  The manifest's icon, sanitised by whoever wrote the index and again by
	// 	 *  the IDE before showing it.
	// 	 */
	icon OptionalNullablePluginIcon
	// /**  Where to read more: the manifest's homepage, else the registry's source repository. */
	homepage OptionalNullableString
	// /**  This version's release notes (the manifest's `change-notes`). */
	notes OptionalNullableString
	// /**  Localized release notes keyed by BCP 47 language tag (e.g. `zh-CN`). */
	notes_locales OptionalMapString
	// /**  Downloads of the plugin's packages, as counted by whoever serves them. */
	downloads OptionalNullableF64
	// /**  Picked by the marketplace's maintainers. */
	featured OptionalBool
	// /**
	// 	 *  Project-relative paths whose presence makes the plugin worth suggesting
	// 	 *  (`pom.xml`, `config/routes.rb`).
	// 	 */
	suggest OptionalArrayString
}

// /**  A marketplace entry with what is installed. */
pub struct MarketPluginSerialize {
pub:
	// /**  Installed version, if any. */
	installed NullableString
	// /**  Whether this IDE can load `entry` (the newest version it can, else the newest). */
	compatible bool
	// /**  The publisher's display name, as the index lists it. */
	publisher_name NullableString
	id             string
	name           string
	version        string
	description    string
	// /**  Localized descriptions keyed by BCP 47 language tag (e.g. `zh-CN`). */
	description_locales OptionalMapString
	authors             []string
	publisher           string
	// /**  The package, relative to the index (or an absolute URL). */
	download string
	// /**  [`package_digest`] of its contents. */
	digest       string
	capabilities []string
	// /**
	// 	 *  The plugin API versions it loads in (a semver requirement): its
	// 	 *  manifest's `engines.openidea` and the API its component was built for.
	// 	 *  Required: an entry without one is offered to no IDE.
	// 	 */
	engine string
	// /**  Marketplace categories (`CATEGORIES`); an IDE ignores those it doesn't know. */
	categories []string
	// /**
	// 	 *  The manifest's icon, sanitised by whoever wrote the index and again by
	// 	 *  the IDE before showing it.
	// 	 */
	icon NullablePluginIcon
	// /**  Where to read more: the manifest's homepage, else the registry's source repository. */
	homepage NullableString
	// /**  This version's release notes (the manifest's `change-notes`). */
	notes NullableString
	// /**  Localized release notes keyed by BCP 47 language tag (e.g. `zh-CN`). */
	notes_locales OptionalMapString
	// /**  Downloads of the plugin's packages, as counted by whoever serves them. */
	downloads NullableF64
	// /**  Picked by the marketplace's maintainers. */
	featured bool
	// /**
	// 	 *  Project-relative paths whose presence makes the plugin worth suggesting
	// 	 *  (`pom.xml`, `config/routes.rb`).
	// 	 */
	suggest []string
}

pub struct Markup {
pub:
	// /**  `markdown` or `plaintext`. */
	kind  string
	value string
}

pub struct MavenDependency {
pub:
	group_id    string
	artifact_id string
	version     NullableString
	// /**  `jar`, `pom`, `test-jar`… */
	field_type string
	classifier NullableString
	scope      string
	optional   bool
	// /**  Transitive dependencies (only after a sync). */
	children []MavenDependency
	// /**  Why Maven left this occurrence out of the resolved graph (`dependency:tree -Dverbose`). */
	omitted OptionalNullableOmission
	// /**  The version that won when `omitted` is `Conflict`. */
	conflict_with OptionalNullableString
	// /**  The version requested before `<dependencyManagement>` replaced it. */
	managed_from OptionalNullableString
}

pub struct MavenModel {
pub:
	// /**  Pre-order: every aggregator comes before its modules. */
	projects []MavenProject
	// /**  Profiles declared by any project, first declaration wins. */
	profiles []MavenProfile
	// /**  When the effective build was last read (Unix ms); `None` = only the static POM parse. */
	synced_at NullableF64
	// /**  Build files changed since that sync. */
	stale      bool
	sync_error NullableString
}

pub struct MavenPlugin {
pub:
	group_id    string
	artifact_id string
	version     NullableString
	// /**  Goal prefix (`clean`, `spring-boot`): goals run as `<prefix>:<goal>`. */
	prefix string
	// /**  Sorted goal names. */
	goals []string
}

pub struct MavenProfile {
pub:
	// /**  Owning project folder when displayed in a workspace. */
	project_root      OptionalNullableString
	id                string
	active_by_default bool
}

pub struct MavenProject {
pub:
	// /**  Owning project folder when displayed in a workspace. */
	project_root OptionalNullableString
	// /**  Project-relative, `/`-separated (`pom.xml`, `core/pom.xml`). */
	pom string
	// /**  Project-relative directory; `""` = the project root. */
	dir         string
	group_id    string
	artifact_id string
	version     string
	packaging   string
	// /**  `<name>` (resolved), else the artifactId. */
	display_name string
	// /**  `groupId:artifactId:version` of the parent POM. */
	parent NullableString
	// /**  `pom` paths of this aggregator's modules. */
	modules []string
	// /**  Listed as a module of another project here. */
	aggregated   bool
	plugins      []MavenPlugin
	dependencies []MavenDependency
	// /**  Profile ids declared in this POM. */
	profiles []string
	// /**  Java feature version the project compiles for (`maven.compiler.release`, `java.version`…). */
	java_version NullableF64
	// /**
	// 	 *  Maven launcher: the nearest `mvnw` (absolute), else `mvn`. Inside the opened
	// 	 *  project the search stops at its root; outside it, the search stops before
	// 	 *  that root so a linked project keeps its own wrapper.
	// 	 */
	command string
	// /**  Options before the goals (`-s`, `-Dmaven.repo.local=`); filled in by the shell from settings. */
	options []string
	// /**  Environment for runs (`JAVA_HOME` of the matching JDK); filled in by the shell. */
	env map[string]string
}

// /**
//  *  Build Tools › Maven › Run tests using. IDEA runs a Maven project's tests itself unless its build
//  *  and run actions are delegated to Maven.
//  */
pub enum MavenRunTestsUsing {
	ide
	maven
}

// /**  Build Tools › Maven. */
pub struct MavenSettings {
pub:
	// /**  JDK home used to run Maven; empty = Project JDK, else the POM's Java version. */
	runner_jre OptionalString
	// /**  Project-relative root POMs removed from the Maven project model. */
	unlinked_projects OptionalArrayString
	// /**
	// 	 *  POMs added as independent top-level projects. Inside the opened project the path is
	// 	 *  project-relative (`tools/pom.xml`); outside it, the canonical absolute path. Linking
	// 	 *  does not edit either POM.
	// 	 */
	linked_projects OptionalArrayString
	// /**  Maven home (or its `mvn` executable); empty = the project's `mvnw`, else `mvn` on `PATH`. */
	home OptionalString
	// /**  User `settings.xml` (`-s`); empty = `~/.m2/settings.xml`. */
	user_settings OptionalString
	// /**  Toolchains file (`-t`); empty = `~/.m2/toolchains.xml`. */
	toolchains OptionalString
	// /**  Local repository (`-Dmaven.repo.local`); empty = from `settings.xml`. */
	local_repository OptionalString
	// /**
	// 	 *  Run Maven through the Maven Daemon (`mvnd`) for faster builds. mvnd embeds
	// 	 *  its own Maven, so `home` and the project's `mvnw` are bypassed when it is on.
	// 	 */
	daemon OptionalBool
	// /**
	// 	 *  Maven Daemon home (or its `mvnd` executable); empty = `$MVND_HOME`, else
	// 	 *  `mvnd` on `PATH` / common install dirs. Only used when `daemon` is on.
	// 	 */
	mvnd_home OptionalString
	// /**
	// 	 *  Thread count of Maven builds (`-T`): a number of threads (`4`) or a core
	// 	 *  multiplier (`2C`, `2.5C`); empty = Maven's default (one thread per module).
	// 	 */
	threads OptionalString
	// /**  Active Maven profiles (`-P`), comma-separated; empty leaves profiles to the POM/settings. */
	active_profiles OptionalString
	// /**  Delegate IDE build/run actions to Maven: launches build with Maven (`javac`) instead of jdtls (ECJ). */
	delegate_build OptionalBool
	// /**
	// 	 *  Download `-sources.jar` of dependencies when the Java language server imports the
	// 	 *  project (jdtls `java.maven.downloadSources`). Off: sources are fetched on demand
	// 	 *  from a library class's Download Sources banner.
	// 	 */
	download_sources OptionalBool
	// /**
	// 	 *  Always update snapshots (`-U`): Maven checks remote repositories for newer SNAPSHOT
	// 	 *  dependencies on every sync, build and run, and jdtls on import (`java.maven.updateSnapshots`).
	// 	 */
	update_snapshots OptionalBool
	// /**  Who runs the JUnit 5 tests of the gutter's Run / Debug. */
	run_tests_using OptionalMavenRunTestsUsing
}

// /**  What keeps an idle background project loaded. */
pub type McpBackgroundHold = McpBackgroundHoldRequest | McpBackgroundHoldRun

// /**  A project served without a window, as the IDE lists it. */
pub type McpBackgroundProject = McpBackgroundProjectSerialize | McpBackgroundProjectDeserialize

// /**  A project served without a window, as the IDE lists it. */
pub struct McpBackgroundProjectDeserialize {
pub:
	root IpcPath
	// /**  Seconds since its last tool call began or ended. */
	idle_seconds f64
	// /**
	// 	 *  Seconds until it is unloaded for being idle. Absent while something keeps it open
	// 	 *  and when idle projects are never unloaded.
	// 	 */
	unloads_in_seconds OptionalNullableF64
	kept_open_by       OptionalNullableMcpBackgroundHold
}

// /**  A project served without a window, as the IDE lists it. */
pub struct McpBackgroundProjectSerialize {
pub:
	root IpcPath
	// /**  Seconds since its last tool call began or ended. */
	idle_seconds f64
	// /**
	// 	 *  Seconds until it is unloaded for being idle. Absent while something keeps it open
	// 	 *  and when idle projects are never unloaded.
	// 	 */
	unloads_in_seconds OptionalNullableF64
	kept_open_by       OptionalNullableMcpBackgroundHold
}

// /**  Which folders without an open window the MCP server still serves tools for. */
pub enum McpBackgroundProjects {
	off
	trusted
	listed
}

// /**  A line breakpoint in an MCP request, with a 1-based line like every other MCP tool. */
pub struct McpBreakpoint {
pub:
	line          f64
	enabled       bool
	condition     NullableString
	hit_condition NullableString
	log_message   NullableString
}

// /**  Summary of one server discovered inside an external MCP configuration file. */
pub struct McpDiscoveredServer {
pub:
	name      string
	transport McpTransport
	enabled   bool
	command   NullableString
	args      []string
	url       NullableString
	// /**  Environment variable names declared on this server (values stay on the host). */
	env_keys []string
	// /**  HTTP header names declared on this server (values stay on the host). */
	header_keys []string
}

// /**  An external MCP configuration file discovered on disk (user CLI config or workspace file). */
pub struct McpExternalSource {
pub:
	// /**  Stable source identifier (e.g. `"copilot-cli"`, `"jetbrains-air"`, `"claude-code"`, `"cursor"`, `"workspace-mcp"`, `"vscode-mcp"`). */
	id string
	// /**  Human-readable source label (e.g. `"GitHub Copilot CLI"`). */
	label string
	// /**  Absolute path of the discovered configuration file. */
	path IpcPath
	// /**  Suggested target scope when importing this source into OpenIDEA settings. */
	suggested_scope McpScope
	// /**  Agent provider ID this external CLI reads natively (`Some("copilot")`, `Some("claude")`, `Some("cursor")`, or `None`). */
	native_provider NullableString
	// /**  Servers found inside this external configuration file (values omitted for safety; imported directly on the host). */
	servers []McpDiscoveredServer
}

// /**  Selection of one server from an external MCP configuration source to import. */
pub struct McpImportSelection {
pub:
	source_id string
	name      string
}

// /**  A named environment variable or HTTP header for an MCP server. */
pub struct McpKeyValue {
pub:
	name  string
	value string
}

// /**  Result of testing/probing an MCP server (`initialize` + `tools/list`). */
pub struct McpProbeResult {
pub:
	ok               bool
	server_name      NullableString
	server_version   NullableString
	protocol_version NullableString
	tools            []McpToolSummary
	duration_ms      f64
	error            NullableString
}

// /**  Where an MCP server configuration is stored (`settings.toml` vs `.openidea/settings.toml`). */
pub enum McpScope {
	user
	workspace
}

// /**  One configured Model Context Protocol (MCP) server. */
pub struct McpServer {
pub:
	id        string
	name      string
	scope     McpScope
	transport McpTransport
	enabled   bool
	command   NullableString
	args      []string
	env       []McpKeyValue
	url       NullableString
	headers   []McpKeyValue
	// /**  Agent provider ids this server is enabled for; empty means enabled for all agents. */
	agents OptionalArrayString
	// /**  True when this Workspace server was added outside OpenIDEA and has not been approved yet. */
	unapproved OptionalBool
}

// /**  Payload for creating or updating a user or workspace MCP server. */
pub struct McpServerInput {
pub:
	id        OptionalNullableString
	name      string
	scope     McpScope
	transport McpTransport
	enabled   OptionalBool
	command   OptionalNullableString
	args      OptionalArrayString
	env       OptionalArrayMcpKeyValue
	url       OptionalNullableString
	headers   OptionalArrayMcpKeyValue
	// /**  Agent provider ids this server is enabled for; empty means enabled for all agents. */
	agents OptionalArrayString
}

// /**  Agents › MCP Server: agents use the IDE's built-in tools. */
pub type McpServerSettings = McpServerSettingsSerialize | McpServerSettingsDeserialize

// /**  Agents › MCP Server: agents use the IDE's built-in tools. */
pub struct McpServerSettingsDeserialize {
pub:
	// /**  Serve the tools on [`Self::address`] while the IDE runs. */
	enabled OptionalBool
	// /**
	// 	 *  Run the tools that change the project or start processes without asking first
	// 	 *  (IDEA's brave mode). Read from the IDE's own settings only, never a project's.
	// 	 */
	run_without_confirmation OptionalBool
	// /**  Finished agent tabs (`run_command`) the Run tool window shows; older ones are archived. */
	agent_tab_limit OptionalF64
	// /**  Archived agent tabs kept; older ones are closed. */
	agent_archive_limit OptionalF64
	// /**
	// 	 *  The IP address to listen on: `127.0.0.1` (this computer only, the default), another
	// 	 *  address of this computer, or `0.0.0.0` / `::` for every address.
	// 	 */
	address OptionalString
	// /**
	// 	 *  Listen on [`Self::port`] in every run, rather than a free port each time, so HTTP clients and
	// 	 *  port forwards keep working after a restart.
	// 	 */
	fixed_port OptionalBool
	// /**  The port of [`Self::fixed_port`]. */
	port OptionalF64
	// /**
	// 	 *  Keep the bearer token across runs (in the app data, readable by this user only) rather than
	// 	 *  make a new one each run.
	// 	 */
	fixed_token OptionalBool
	// /**
	// 	 *  Serve tools for folders that have no open window (see [`McpBackgroundProjects`]); the
	// 	 *  project loads when an agent first asks for it.
	// 	 */
	background_projects OptionalMcpBackgroundProjects
	// /**
	// 	 *  The folders [`McpBackgroundProjects::Listed`] serves, and the ones `Trusted` serves even
	// 	 *  when untrusted.
	// 	 */
	background_project_paths OptionalArrayString
	// /**
	// 	 *  Minutes a background project may go without a tool call before it is unloaded, at most
	// 	 *  1440; 0 keeps it until the IDE quits.
	// 	 */
	background_idle_minutes OptionalF64
	// /**  Background projects loaded at once, 1 to 32; the least recently used one makes room. */
	background_project_limit OptionalF64
}

// /**  Agents › MCP Server: agents use the IDE's built-in tools. */
pub struct McpServerSettingsSerialize {
pub:
	// /**  Serve the tools on [`Self::address`] while the IDE runs. */
	enabled bool
	// /**
	// 	 *  Run the tools that change the project or start processes without asking first
	// 	 *  (IDEA's brave mode). Read from the IDE's own settings only, never a project's.
	// 	 */
	run_without_confirmation bool
	// /**  Finished agent tabs (`run_command`) the Run tool window shows; older ones are archived. */
	agent_tab_limit f64
	// /**  Archived agent tabs kept; older ones are closed. */
	agent_archive_limit f64
	// /**
	// 	 *  The IP address to listen on: `127.0.0.1` (this computer only, the default), another
	// 	 *  address of this computer, or `0.0.0.0` / `::` for every address.
	// 	 */
	address string
	// /**
	// 	 *  Listen on [`Self::port`] in every run, rather than a free port each time, so HTTP clients and
	// 	 *  port forwards keep working after a restart.
	// 	 */
	fixed_port bool
	// /**  The port of [`Self::fixed_port`]. */
	port f64
	// /**
	// 	 *  Keep the bearer token across runs (in the app data, readable by this user only) rather than
	// 	 *  make a new one each run.
	// 	 */
	fixed_token bool
	// /**
	// 	 *  Serve tools for folders that have no open window (see [`McpBackgroundProjects`]); the
	// 	 *  project loads when an agent first asks for it.
	// 	 */
	background_projects McpBackgroundProjects
	// /**
	// 	 *  The folders [`McpBackgroundProjects::Listed`] serves, and the ones `Trusted` serves even
	// 	 *  when untrusted.
	// 	 */
	background_project_paths []string
	// /**
	// 	 *  Minutes a background project may go without a tool call before it is unloaded, at most
	// 	 *  1440; 0 keeps it until the IDE quits.
	// 	 */
	background_idle_minutes f64
	// /**  Background projects loaded at once, 1 to 32; the least recently used one makes room. */
	background_project_limit f64
}

// /**  What Settings › Agents › IDE MCP Server shows. */
pub struct McpServerStatus {
pub:
	running bool
	// /**  Why it isn't running though turned on. */
	error NullableString
	// /**  The address listened on (`0.0.0.0` / `::`: every address). */
	address NullableString
	port    NullableF64
	// /**
	// 	 *  Why the fixed port (`mcpServer.port`) isn't the one listened on: it was in use or
	// 	 *  reserved, so a free port was taken for this run.
	// 	 */
	port_unavailable NullableString
	// /**  The window's project, which the URL and command below are for. */
	project NullableString
	// /**  `http://<address>:<port>/mcp?project=<root>`, with loopback for every address. */
	url NullableString
	// /**  Bearer token of `url` (changes with every run unless `mcpServer.fixedToken` is on). */
	token NullableString
	// /**  The stdio bridge: this host's executable and its arguments. */
	stdio_command []string
}

// /**  One tool advertised by an MCP server during `tools/list`. */
pub struct McpToolSummary {
pub:
	name        string
	description NullableString
}

// /**  Transport of an MCP server configured in Settings › Agents › MCP Servers. */
pub enum McpTransport {
	stdio
	http
	sse
}

// /**
//  *  What a built-in MCP tool asks the project window for. `AgentRun` runs `command` (a shell
//  *  line) in the Run tool window's agent tab `name`, on pipes, answered once the process
//  *  started or failed to. `RunConfiguration` starts a run configuration (a serialized
//  *  `RunConfig`, its before launch tasks already done) in the Run tool window as the user's
//  *  Run would, answered the same way. `DebugConfiguration` does the same in Debug mode, so
//  *  the window's own Debug action builds the launch. `Breakpoints` replaces the window's
//  *  breakpoints, which the editor owns, persists and mirrors to the backend.
//  */
pub type McpUiRequest = McpUiRequestConfirm
	| McpUiRequestOpenFile
	| McpUiRequestAgentRun
	| McpUiRequestRunConfiguration
	| McpUiRequestDebugConfiguration
	| McpUiRequestSetBreakpoint
	| McpUiRequestRemoveBreakpoints
	| McpUiRequestFlushBreakpoints

// /**  Answer of `readMemory`: `data` starts at `address`; the `unreadable_bytes` after it could not be read. */
pub struct MemoryBlock {
pub:
	// /**  Address of the first byte, as the adapter writes it (`0x7ffd…`; may be wider than 53 bits). */
	address          string
	data             []f64
	unreadable_bytes f64
}

pub enum MemoryCategory {
	app
	language_server
	process
}

// /**  Localised labels and keymap accelerators, pushed by the frontend. */
pub struct MenuConfig {
pub:
	locale string
	// /**  `menu.<id>` → label (ids of submenus, actions and `native.*` roles). */
	labels map[string]string
	// /**
	// 	 *  Action id → native accelerator of its first keymap binding, e.g. `Shift+Meta+O`.
	// 	 *  Absent when that binding has no native form (chord, double modifier).
	// 	 */
	accelerators map[string]string
	// /**  [`Entry::Dynamic`] slot → its items, already localised. */
	dynamic OptionalMapArrayDynamicItem
	// /**  Ids of the toggle actions currently on. */
	checked OptionalArrayString
	// /**  Ids of submenus and actions left out of the menu (the Git menu while Git integration is off). */
	hidden OptionalArrayString
}

// /**
//  *  A menu entry for a menu bar drawn by the frontend (Windows title bar).
//  *  Labels are the English defaults; the frontend localises them like the native menu.
//  */
pub type MenuNode = MenuNodeSerialize | MenuNodeDeserialize

// /**
//  *  A menu entry for a menu bar drawn by the frontend (Windows title bar).
//  *  Labels are the English defaults; the frontend localises them like the native menu.
//  */
pub type MenuNodeDeserialize = MenuNodeDeserializeSubmenu
	| MenuNodeDeserializeAction
	| MenuNodeDeserializePlaceholder
	| MenuNodeDeserializeSeparator

// /**
//  *  A menu entry for a menu bar drawn by the frontend (Windows title bar).
//  *  Labels are the English defaults; the frontend localises them like the native menu.
//  */
pub type MenuNodeSerialize = MenuNodeSerializeSubmenu
	| MenuNodeSerializeAction
	| MenuNodeSerializePlaceholder
	| MenuNodeSerializeSeparator

// /**  Merge dialog › Modify options (shared by the Pull dialog). */
pub struct MergeOptions {
pub:
	no_ff     OptionalBool
	ff_only   OptionalBool
	squash    OptionalBool
	no_commit OptionalBool
	no_verify OptionalBool
	// /**  Merge histories whose commits have no common ancestor. */
	allow_unrelated_histories OptionalBool
	// /**  `-m`: message of the merge commit (Merge dialog only). */
	message OptionalNullableString
}

pub type MergeOutcome = MergeOutcomeDone
	| MergeOutcomeLocalChanges
	| MergeOutcomeConflicts
	| MergeOutcomeAlreadyUpToDate
	| MergeOutcomeReadyToCommit
	| MergeOutcomeSquashed

// /**
//  *  Who stands on each side of the conflicts of the operation in progress (merge editor
//  *  titles, as IDEA labels them).
//  */
pub struct MergeSides {
pub:
	// /**  `merge`, `rebase`, `cherry-pick`, `revert`…; `None` outside an operation. */
	operation NullableString
	// /**
	// 	 *  Git's "ours" is not the user's work: during a rebase stage 2 holds the commits
	// 	 *  rebased onto and stage 3 the user's commit being replayed. [`MergeVersions`] is
	// 	 *  already swapped; conflict markers in the file are not.
	// 	 */
	reversed bool
	// /**  The current branch (for a rebase: the branch being rebased). */
	branch NullableString
	// /**
	// 	 *  Short id of the commit being applied (REBASE_HEAD, CHERRY_PICK_HEAD, REVERT_HEAD)
	// 	 *  or merged (MERGE_HEAD).
	// 	 */
	commit NullableString
	// /**  The other branch: the one being merged, or the one rebased onto. */
	other_branch NullableString
}

// /**  The versions of a conflicted file as the merge editor shows them. */
pub struct MergeVersions {
pub:
	// /**  Binary versions are available for whole-file acceptance, without decoding their data. */
	binary OptionalBool
	base   NullableString
	// /**  The user's side ("Accept Yours"): git's stage 2, or stage 3 when `sides.reversed`. */
	ours   NullableString
	theirs NullableString
	sides  MergeSides
	// /**
	// 	 *  Three-way merge of the versions above: non-conflicting changes merged, each
	// 	 *  conflict left as a diff3 block (yours / base / theirs). `None` when a side is
	// 	 *  missing (deleted on one side).
	// 	 */
	merged NullableString
}

// /**  What a method body does, for the shapes a check can decide without guessing. */
pub type MethodBody = MethodBodyEmpty | MethodBodySuperCall | MethodBodyOther

// /**  The signature of the method at a position, as Change Signature edits it. */
pub struct MethodSignature {
pub:
	// /**  The server's handle of the method, passed back unchanged. */
	method_identifier string
	// /**  `public`, `protected`, `private`, or empty for package-private. */
	modifier    string
	return_type string
	method_name string
	parameters  []SignatureParameter
	exceptions  []SignatureException
}

// /**  Per-function totals (a recursive function's samples count once in `total`). */
pub struct MethodStat {
pub:
	frame       f64
	self_weight NullableF64
	total       NullableF64
	// /**  Calls, when the profiler counts them (cProfile); sampling profilers don't. */
	calls NullableF64
	// /**  Calls that were not recursive (`pstats`' primitive calls). */
	primitive_calls NullableF64
}

// /**  Dependency entry of a module (Project Structure › Modules › Dependencies). */
pub struct ModuleDependency {
pub:
	// /**  `"library"` (references a `ProjectLibrary` by name or path) or `"module"` (references another module). */
	kind     OptionalString
	target   OptionalString
	scope    OptionalDependencyScope
	exported OptionalBool
}

// /**  Per-module Project Structure overrides (SDK, language level, output paths, dependencies). */
pub struct ModuleStructureSettings {
pub:
	// /**  Module SDK home override; empty = inherit Project SDK. */
	jdk OptionalString
	// /**  Module language level override; empty = inherit Project language level. */
	language_level OptionalString
	// /**  Module compiler output directory override; empty = inherit Project compiler output. */
	compiler_output OptionalString
	// /**  Module test compiler output directory override; empty = default. */
	test_compiler_output OptionalString
	// /**  Additional module dependencies. */
	dependencies OptionalArrayModuleDependency
}

// /**
//  *  A named set of files: `file:src//*.ts && !file:*.test.ts` (project-relative path patterns
//  *  joined with `||`, `&&`, `!` and parentheses).
//  */
pub struct NamedScope {
pub:
	name    OptionalString
	pattern OptionalString
}

// /**
//  *  Where the Navigation Bar (the file path breadcrumbs) is shown. Mirrors
//  *  IDEA's `View | Appearance | Navigation Bar` (Top / Status Bar / Don't show).
//  */
pub enum NavigationBarPosition {
	top
	status_bar
	hidden
}

pub struct NavigationFiles {
pub:
	paths      []IpcPath
	indexing   bool
	extensions []string
}

pub struct NavigationResult {
pub:
	range   Range
	targets []Location
}

// /**  Default auto-retry window for transient network outages during an active agent turn. */
pub enum NetworkRetryWindow {
	off
	field_15m
	field_1h
	field_4h
	field_24h
}

pub type NewAgentTask = NewAgentTaskSerialize | NewAgentTaskDeserialize

pub struct NewAgentTaskDeserialize {
pub:
	// /**  Validated by the host; defaults to the window project root. */
	project_root OptionalNullableString
	prompt       AgentPrompt
	provider     string
	// /**  Settings for the new session (model, mode…). */
	config    []AgentConfigChoice
	isolation Isolation
	// /**  Branch to start the worktree from; the current branch when `None`. */
	base NullableString
	// /**  Per-session MCP server enable/disable overrides (`server_name` -> `enabled`). */
	mcp_overrides OptionalMapBool
	// /**  Per-session skill modes (`skill name` -> mode). */
	skill_overrides OptionalMapAgentSkillMode
	// /**  Per-session memory overrides (auto-memory mode and per-entry modes). */
	memory_overrides OptionalNullableAgentMemoryOverridesDeserialize
	// /**
	// 	 *  Creates the task without sending `prompt` (it only names the task): the composer's
	// 	 *  `!` command runs in it first.
	// 	 */
	idle OptionalBool
	// /**
	// 	 *  A throwaway task (Generate Commit Message): it isn't saved, so it doesn't outlive a
	// 	 *  restart, and the agent keeps no session history of its own for it.
	// 	 */
	ephemeral OptionalBool
}

pub struct NewAgentTaskSerialize {
pub:
	// /**  Validated by the host; defaults to the window project root. */
	project_root NullableString
	prompt       AgentPrompt
	provider     string
	// /**  Settings for the new session (model, mode…). */
	config    []AgentConfigChoice
	isolation Isolation
	// /**  Branch to start the worktree from; the current branch when `None`. */
	base NullableString
	// /**  Per-session MCP server enable/disable overrides (`server_name` -> `enabled`). */
	mcp_overrides map[string]bool
	// /**  Per-session skill modes (`skill name` -> mode). */
	skill_overrides map[string]AgentSkillMode
	// /**  Per-session memory overrides (auto-memory mode and per-entry modes). */
	memory_overrides OptionalNullableAgentMemoryOverridesSerialize
	// /**
	// 	 *  Creates the task without sending `prompt` (it only names the task): the composer's
	// 	 *  `!` command runs in it first.
	// 	 */
	idle bool
	// /**
	// 	 *  A throwaway task (Generate Commit Message): it isn't saved, so it doesn't outlive a
	// 	 *  restart, and the agent keeps no session history of its own for it.
	// 	 */
	ephemeral bool
}

// /**  The approvals new agent tasks start with. */
pub enum NewTaskApprovals {
	bypass
	ask
}

// /**  Result of `node_at`: the smallest named node covering a range, with its ancestors. */
pub struct NodeAt {
pub:
	node SyntaxNode
	// /**  Parent first, the root last. */
	ancestors []SyntaxNode
}

pub struct NodeSettings {
pub:
	// /**  `node` executable; empty = the one on `PATH`. */
	interpreter OptionalString
	// /**  Run PHP/Composer or Node/package-manager commands in this target; empty = project default, `local` = local. */
	run_target OptionalString
	// /**  `npm` | `pnpm` | `yarn`; empty = detect from the lock file / `packageManager`. */
	package_manager OptionalString
	// /**
	// 	 *  Runtime for running JavaScript / TypeScript files: `node` | `bun` | `deno`; empty = from the
	// 	 *  project (`deno.json` → Deno, `bun.lock` → Bun, else Node.js).
	// 	 */
	runtime OptionalString
}

// /**  Why an identifier is not treated as a local. */
pub enum NotLocalReason {
	member
	top_level
	unresolved
}

pub struct NotebookCell {
pub:
	id              string
	cell_type       string
	source          string
	metadata        json2.Any
	outputs         []json2.Any
	execution_count NullableF64
	attachments     json2.Any
}

// /**  The document the language servers know a code cell by. */
pub struct NotebookCellDoc {
pub:
	cell string
	doc  DocId
	// /**  Also the `path` of the cell's diagnostics and of locations in it. */
	uri string
}

pub type NotebookEdit = NotebookEditSetSource
	| NotebookEditInsertCell
	| NotebookEditDeleteCell
	| NotebookEditMoveCell
	| NotebookEditSetCellType
	| NotebookEditSetOutputs

pub struct NotebookOutputEvent {
pub:
	id            string
	path          IpcPath
	cell          string
	msg_id        string
	kind          string
	content       json2.Any
	version       f64
	dirty         bool
	changed_cells []string
}

pub struct NotebookSnapshot {
pub:
	id             string
	path           IpcPath
	version        f64
	dirty          bool
	can_undo       bool
	can_redo       bool
	nbformat       f64
	nbformat_minor f64
	metadata       json2.Any
	cells          []NotebookCell
}

// /**  One row of the Jupyter Variables tool window. */
pub struct NotebookVariable {
pub:
	name       string
	field_type string
	value      string
}

// /**  A notification button that runs one of the publishing plugin's commands. */
pub struct NotificationAction {
pub:
	label    string
	command  string
	argument NullableString
}

pub struct NotificationGroupSettings {
pub:
	// /**  `balloon` | `sticky` | `none` */
	display OptionalString
	// /**  Also list it in the Notifications tool window. */
	log OptionalBool
}

pub enum NotificationLevel {
	info
	warning
	error
}

// /**  Notifications page: global switches and the per-group display type. */
pub struct NotificationSettings {
pub:
	balloons OptionalBool
	sound    OptionalBool
	// /**  Mirror balloon notifications to the OS when no OpenIDEA window is focused. */
	system_notifications OptionalBool
	// /**  Terminal command completions (#3712): `off` | `longRunning` | `all`. */
	terminal_completion OptionalString
	// /**  `longRunning`: the run time a finished command must reach, in seconds. */
	terminal_threshold_seconds OptionalF64
	// /**  Group id → display; groups not listed use their default. */
	groups OptionalMapNotificationGroupSettings
}

pub enum NotifyLevel {
	info
	warning
	error
}

// /**  Why a dependency occurrence is not part of the resolved graph. */
pub enum Omission {
	duplicate
	conflict
	cycle
}

// /**  How `open_project_window` satisfied the request. */
pub type OpenOutcome = OpenOutcomeFocused | OpenOutcomeOpened | OpenOutcomeCurrent

pub struct OpenProject {
pub:
	name string
	root string
	// /**  Open in the calling window. */
	current bool
	// /**  Where the project lives when the window is connected to a remote host (`root` is then a path there). */
	remote NullableRemoteTarget
}

pub struct OutgoingCommits {
pub:
	remote string
	branch string
	// /**  Full local tracking ref, which may use a custom fetch refspec. */
	reference string
	count     f64
}

// /**  A node of a document outline (Structure tool window, breadcrumbs). */
pub struct OutlineItem {
pub:
	name   string
	detail NullableString
	kind   SymbolKind
	// /**  Whole extent of the symbol. */
	range Range
	// /**  The identifier itself; where navigation lands. */
	selection_range Range
	children        []OutlineItem
	// /**  Unknown (`None`) for language-server symbols and languages without the notion. */
	visibility OptionalNullableVisibility
}

pub type OutputChunk = OutputChunkStdout | OutputChunkStderr | OutputChunkSystem

// /**  A text file of a package the UI generated, at its `/`-separated path in the package. */
pub struct PackageFile {
pub:
	path string
	text string
}

// /**  A file of a partial commit: which of its changes against HEAD to commit. */
pub type PartialCommitFile = PartialCommitFileSerialize | PartialCommitFileDeserialize

// /**  A file of a partial commit: which of its changes against HEAD to commit. */
pub struct PartialCommitFileDeserialize {
pub:
	path IpcPath
	// /**  The hunks to commit, as [`diff_hunks`] of the HEAD and on-disk texts reports them. */
	hunks []HunkRange
	// /**  Hunks whose added and removed lines have individual inclusion. */
	line_hunks OptionalArrayPartialCommitHunk
	// /**  Before-commit edits against the exact text selected by these hunks. */
	prepared OptionalNullablePreparedPartialCommit
}

// /**  A file of a partial commit: which of its changes against HEAD to commit. */
pub struct PartialCommitFileSerialize {
pub:
	path IpcPath
	// /**  The hunks to commit, as [`diff_hunks`] of the HEAD and on-disk texts reports them. */
	hunks []HunkRange
	// /**  Hunks whose added and removed lines have individual inclusion. */
	line_hunks OptionalArrayPartialCommitHunk
	// /**  Before-commit edits against the exact text selected by these hunks. */
	prepared OptionalNullablePreparedPartialCommit
}

pub struct PartialCommitHunk {
pub:
	range HunkRange
	// /**  The normalised texts that the user selected from, used to detect stale selections. */
	old_text string
	new_text string
	// /**  Included deletions and additions, 0-based offsets within their respective sides. */
	deletions []f64
	additions []f64
}

pub type PatchDiffContent = PatchDiffContentText
	| PatchDiffContentConflict
	| PatchDiffContentRaw
	| PatchDiffContentBinary

pub struct PatchDirectoryCandidate {
pub:
	directory IpcPath
	source    IpcPath
	strip     f64
	applies   NullableBool
}

pub struct PatchDirectoryMatches {
pub:
	path       string
	candidates []PatchDirectoryCandidate
}

// /**  One file of a patch (Apply Patch preview). */
pub struct PatchFile {
pub:
	// /**  Path relative to the repository root (after the change). */
	path     string
	old_path NullableString
	kind     ChangeKind
	added    f64
	removed  f64
	binary   bool
	// /**  Applies cleanly to the working tree (otherwise a 3-way merge is attempted). */
	applies      bool
	missing_base OptionalBool
}

pub struct PatchFileDiff {
pub:
	path     IpcPath
	old_path NullableString
	content  PatchDiffContent
}

pub struct PatchPathMapping {
pub:
	path      string
	directory NullableString
	strip     f64
	file      NullableString
}

pub struct PatchPlacement {
pub:
	path   string
	target NullableString
	error  NullableString
}

pub struct PatchPreview {
pub:
	files              []PatchFile
	base               NullableString
	placements         NullableArrayPatchPlacement
	directory_matches  []PatchDirectoryMatches
	automatic_mappings []PatchPathMapping
}

pub type PatchSource = PatchSourceVariant1
	| PatchSourceVariant2
	| PatchSourceVariant3
	| PatchSourceVariant4

pub enum PatchTarget {
	project
	repository
}

// /**  An entry offered when completing a path. */
pub struct PathCompletion {
pub:
	name string
	dir  bool
}

pub struct PendingCommitApply {
pub:
	source CommitApplySource
	paths  []IpcPath
}

// /**  A PHP version and where it comes from. */
pub struct PhpLanguageLevel {
pub:
	// /**  `X.Y.Z`. */
	version string
	source  PhpLevelSource
}

// /**
//  *  The PHP language level of the project `path` belongs to (a workspace member, by path, as
//  *  the language server configuration picks it).
//  */
pub struct PhpLanguageLevels {
pub:
	// /**  The one Intelephense checks against; `None`: its default. */
	effective NullablePhpLanguageLevel
	// /**  The one Auto picks, from `composer.json`. */
	auto NullablePhpLanguageLevel
	// /**
	// 	 *  The workspace member `path` belongs to: its own settings choose the level, not the
	// 	 *  workspace's. `None`: the opened project.
	// 	 */
	member NullableString
}

pub enum PhpLevelSource {
	settings
	platform
	require
}

pub struct PhpSettings {
pub:
	// /**  `php` CLI executable; empty = the one on `PATH`. */
	interpreter OptionalString
	// /**  Run PHP/Composer or Node/package-manager commands in this target; empty = project default, `local` = local. */
	run_target OptionalString
	// /**
	// 	 *  PHP version the language server checks the code against (`7.4`); empty = from
	// 	 *  `composer.json` (`config.platform.php`, else the lowest version `require.php` allows).
	// 	 */
	language_level OptionalString
	// /**
	// 	 *  Folders outside the project whose code the language server indexes too (a platform a
	// 	 *  module extends); absolute, `~/`, or relative to the project.
	// 	 */
	include_paths OptionalArrayString
	// /**
	// 	 *  Intelephense stub sets loaded on top of its defaults and the `ext-*` entries of
	// 	 *  `composer.json` (`wordpress`).
	// 	 */
	stubs OptionalArrayString
	// /**
	// 	 *  PHPStan configuration file for checking saved files; empty = the `phpstan.neon`,
	// 	 *  `phpstan.neon.dist` or `phpstan.dist.neon` PHPStan finds in the project root. Absolute,
	// 	 *  `~/`, or relative to the project.
	// 	 */
	phpstan_config OptionalString
}

// /**  A PHP interpreter's version and the Xdebug it loads. */
pub struct PhpXdebug {
pub:
	php IpcPath
	// /**  `PHP_VERSION`. */
	php_version string
	// /**  The Xdebug version; `None`: not loaded, so PHP ignores the `xdebug.*` options a debug session sets. */
	xdebug NullableString
}

// /**  An entry of a plugin's `pick` or `pick-many`. */
pub struct PickItem {
pub:
	key         string
	label       string
	description NullableString
}

// /**  Per-command argv prefix and optional replacement working-directory arguments. */
pub struct PluginCommandOverride {
pub:
	name string
	args []string
	// /**  None inherits the target's list; Some([]) suppresses it. */
	workdir_args OptionalNullableArrayString
}

// /**  A plugin's before-commit check to run (`[[contributes.commitChecks]]`). */
pub struct PluginCommitCheckRef {
pub:
	plugin_id string
	check     string
}

// /**  What a plugin's before-commit check found. */
pub struct PluginCommitCheckResult {
pub:
	plugin_id string
	check     string
	// /**  The check's declared title. */
	title    string
	problems []CommitProblem
	// /**  The check could not run (the plugin failed, timed out or lacks `vcs.read`). */
	error NullableString
}

// /**  A plugin's context key for `when` clauses (`value` is JSON text). */
pub struct PluginContextKey {
pub:
	plugin_id string
	key       string
	value     string
}

// /**  The focused editor when a plugin command is invoked. */
pub struct PluginEditor {
pub:
	path       string
	language   string
	selections []Range
}

// /**  A route as the UI gets it. */
pub struct PluginEndpoint {
pub:
	// /**  `None` accepts any method. */
	method NullableString
	// /**  Path parameters in braces: `/photos/{id}`. */
	path      string
	framework string
	// /**  Display name, e.g. `PhotosController#show`. */
	handler NullableString
	// /**  Where the route is declared. */
	location Location
}

// /**  Backend → UI notifications (Tauri event `ide://plugin`). */
pub type PluginEvent = PluginEventSerialize | PluginEventDeserialize

// /**  Backend → UI notifications (Tauri event `ide://plugin`). */
pub type PluginEventDeserialize = PluginEventDeserializeRunTargetsChanged
	| PluginEventDeserializeWindowRequest
	| PluginEventDeserializeContentTabReply
	| PluginEventDeserializeOpenDiff
	| PluginEventDeserializeCommandsChanged
	| PluginEventDeserializeDecorationsChanged
	| PluginEventDeserializeConsoleRulesChanged
	| PluginEventDeserializeEditorOpen
	| PluginEventDeserializeEditorRanges
	| PluginEventDeserializeOutputChanged
	| PluginEventDeserializeRevealOutput
	| PluginEventDeserializeExecuteCommand
	| PluginEventDeserializeDocumentIndexesChanged
	| PluginEventDeserializeEndpointsChanged
	| PluginEventDeserializeUpdatesAvailable
	| PluginEventDeserializeNotification
	| PluginEventDeserializeStatusItemChanged
	| PluginEventDeserializeWindowStatusItemChanged
	| PluginEventDeserializeContextChanged
	| PluginEventDeserializeTaskStarted
	| PluginEventDeserializeTaskProgress
	| PluginEventDeserializeTaskEnded
	| PluginEventDeserializeSubscriptionsChanged
	| PluginEventDeserializeWebsocketReady
	| PluginEventDeserializeThemeChanged
	| PluginEventDeserializeConsentRequested
	| PluginEventDeserializeViewChanged
	| PluginEventDeserializeViewMessage
	| PluginEventDeserializeOpenTerminal
	| PluginEventDeserializeOpenLocation
	| PluginEventDeserializeOpenLogTab
	| PluginEventDeserializeLanguagesChanged
	| PluginEventDeserializeCopyToClipboard
	| PluginEventDeserializeOpenUrl
	| PluginEventDeserializeOpenProject
	| PluginEventDeserializePromptRequested
	| PluginEventDeserializePromptClosed
	| PluginEventDeserializePromptWaiting
	| PluginEventDeserializeRevealView
	| PluginEventDeserializeOpenSettings
	| PluginEventDeserializeCommitRequested
	| PluginEventDeserializeClipboardRequested

// /**  Backend → UI notifications (Tauri event `ide://plugin`). */
pub type PluginEventSerialize = PluginEventSerializeRunTargetsChanged
	| PluginEventSerializeWindowRequest
	| PluginEventSerializeContentTabReply
	| PluginEventSerializeOpenDiff
	| PluginEventSerializeCommandsChanged
	| PluginEventSerializeDecorationsChanged
	| PluginEventSerializeConsoleRulesChanged
	| PluginEventSerializeEditorOpen
	| PluginEventSerializeEditorRanges
	| PluginEventSerializeOutputChanged
	| PluginEventSerializeRevealOutput
	| PluginEventSerializeExecuteCommand
	| PluginEventSerializeDocumentIndexesChanged
	| PluginEventSerializeEndpointsChanged
	| PluginEventSerializeUpdatesAvailable
	| PluginEventSerializeNotification
	| PluginEventSerializeStatusItemChanged
	| PluginEventSerializeWindowStatusItemChanged
	| PluginEventSerializeContextChanged
	| PluginEventSerializeTaskStarted
	| PluginEventSerializeTaskProgress
	| PluginEventSerializeTaskEnded
	| PluginEventSerializeSubscriptionsChanged
	| PluginEventSerializeWebsocketReady
	| PluginEventSerializeThemeChanged
	| PluginEventSerializeConsentRequested
	| PluginEventSerializeViewChanged
	| PluginEventSerializeViewMessage
	| PluginEventSerializeOpenTerminal
	| PluginEventSerializeOpenLocation
	| PluginEventSerializeOpenLogTab
	| PluginEventSerializeLanguagesChanged
	| PluginEventSerializeCopyToClipboard
	| PluginEventSerializeOpenUrl
	| PluginEventSerializeOpenProject
	| PluginEventSerializePromptRequested
	| PluginEventSerializePromptClosed
	| PluginEventSerializePromptWaiting
	| PluginEventSerializeRevealView
	| PluginEventSerializeOpenSettings
	| PluginEventSerializeCommitRequested
	| PluginEventSerializeClipboardRequested

// /**  A group of file extensions in a plugin's native chooser. */
pub struct PluginFileFilter {
pub:
	name       string
	extensions []string
}

// /**  A plugin's own icon (`icon`, `icon-dark` of its manifest): sanitised SVG markup. */
pub struct PluginIcon {
pub:
	light string
	dark  NullableString
}

pub struct PluginInfo {
pub:
	id                   string
	name                 string
	version              string
	description          string
	description_locales  OptionalMapString
	authors              []string
	homepage             NullableString
	change_notes         NullableString
	change_notes_locales OptionalMapString
	icon                 NullablePluginIcon
	// /**  The Java agent this plugin declares, and whether it is still approved. */
	java_agent NullablePluginJavaAgent
	source     PluginSource
	// /**  Package directory. */
	path     IpcPath
	enabled  bool
	status   PluginStatus
	error    NullableString
	has_code bool
	// /**  Declared capabilities with risk and grant state. */
	capabilities []CapabilityInfo
	// /**
	// 	 *  HTTPS hosts the user allowed through `net:ask` ("always allow"),
	// 	 *  none of them declared by the manifest; each can be revoked.
	// 	 */
	net_hosts []string
	// /**  Setting-derived hosts (`net:setting:`), approved in Settings, listed next to the `net:ask` ones. */
	net_settings []PluginNetSetting
	// /**  What it contributes while live (point + label). */
	contributions []ContributionInfo
	// /**  `activation` events of the manifest. */
	activation []string
	// /**  Non-fatal problems (unsupported contribution points). */
	warnings []string
	// /**  Statistics of this session. */
	stats PluginStats
	// /**  The marketplace publisher whose signature the package carries (none: unsigned or untrusted). */
	publisher NullableString
	// /**  The version an update replaced, to roll back to. */
	previous_version NullableString
	// /**  `[[depends]]`, each with how it stands now. */
	depends []DependencyInfo
	// /**  Plugins that need this one, directly or through others. */
	dependents []DependentInfo
	// /**  `[[extension-points]]` this plugin declares while it is live. */
	extension_points []ExtensionPointInfo
}

// /**  The Java agent a plugin contributes, for Settings › Plugins. */
pub struct PluginJavaAgent {
pub:
	// /**  The jar's file name. */
	file_name string
	// /**  The optional argument passed after `=`. */
	args NullableString
	// /**  Extra JVM flags from `vmOptions` (API 1.14). */
	vm_options []string
	// /**  When `Some("jetbrains")`, those VM options apply only on JetBrains Runtime. */
	jdk NullableString
	// /**  The jar still has the hash recorded when `java.agent` was granted. */
	approved bool
	// /**
	// 	 *  The title of the executor the agent is bound to (API 1.18): "Run with <title>" and
	// 	 *  "Debug with <title>" launch with it; other launches leave it out.
	// 	 */
	executor OptionalNullableString
}

// /**
//  *  Commands of this module the remote server answers.
//  *  Versioned plugin visuals, refreshed after the editor synchronizes its buffer.
//  */
pub struct PluginLanguageVisuals {
pub:
	version        f64
	injections     []Injection
	colors         []PluginLanguageVisualsColorsItem
	gutter_actions []PluginLanguageVisualsGutterActionsItem
	hover_actions  []PluginLanguageVisualsHoverActionsItem
}

pub struct PluginLocation {
pub:
	path  string
	range Range
}

// /**  A `net:setting:` grant's host for Settings › Plugins: the approved one while the setting holds it, else the pending one. */
pub struct PluginNetSetting {
pub:
	// /**  The setting key the host comes from (`server` of `net:setting:server`). */
	setting string
	// /**  Plain HTTP (`net.http:setting:`) instead of HTTPS (and loopback HTTP). */
	http bool
	// /**  The approved host, while the setting still holds it. */
	host NullableString
	// /**  The host the setting holds now when it is not the approved one. */
	pending NullableString
}

// /**  A line a view's `process` body printed. */
pub struct PluginOutputLine {
pub:
	stderr bool
	text   string
}

// /**  A plugin-owned argv wrapper for project runs (API 1.4). */
pub struct PluginRunTarget {
pub:
	id             string
	name           string
	program        string
	args           []string
	workdir_args   []string
	container_root NullableString
	commands       []PluginCommandOverride
}

pub struct PluginSearchItem {
pub:
	id          string
	title       string
	description NullableString
	target      PluginSearchTarget
}

pub struct PluginSearchPage {
pub:
	items    []PluginSearchItem
	has_more bool
}

pub type PluginSearchTarget = PluginSearchTargetLocation | PluginSearchTargetCommand

// /**  A secret a plugin declares, and whether the user stored it. */
pub struct PluginSecretState {
pub:
	name string
	set  bool
}

pub enum PluginSource {
	installed
	dev
	linked
}

pub struct PluginStats {
pub:
	activations f64
	// /**  Last activation (instantiate + `activate`), ms. */
	activation_ms NullableF64
	calls         f64
	errors        f64
	// /**  Slowest call, ms. */
	max_call_ms NullableF64
	// /**  95th percentile of the recent calls, ms. */
	p95_call_ms NullableF64
	// /**  Edit-path calls whose result came too late and was dropped. */
	slow_calls f64
	// /**  Traps (panics, budgets, permission violations); each drops the instance. */
	crashes f64
	// /**  Instances reclaimed after being idle. */
	reclaims f64
}

pub enum PluginStatus {
	active
	inactive
	field_static
	disabled
	needs_consent
	failed
	blocked
}

// /**  A plugin's status bar item. */
pub type PluginStatusItem = PluginStatusItemSerialize | PluginStatusItemDeserialize

// /**  A plugin's status bar item. */
pub struct PluginStatusItemDeserialize {
pub:
	// /**  Whether this item overrides the global item in the requesting window. */
	window    bool
	plugin_id string
	id        string
	item      StatusItemDeserialize
}

// /**  A plugin's status bar item. */
pub struct PluginStatusItemSerialize {
pub:
	// /**  Whether this item overrides the global item in the requesting window. */
	window    bool
	plugin_id string
	id        string
	item      StatusItemSerialize
}

// /**  A test update, carried by the optional test-results export. */
pub type PluginTestEvent = PluginTestEventSuiteStarted
	| PluginTestEventTestStarted
	| PluginTestEventPassed
	| PluginTestEventFailed
	| PluginTestEventSkipped
	| PluginTestEventOutput
	| PluginTestEventOther

// /**  A newer version of an installed plugin in the marketplace. */
pub struct PluginUpdate {
pub:
	id      string
	name    string
	version string
}

pub struct PluginsSnapshot {
pub:
	plugins      []PluginInfo
	active_theme NullableActiveTheme
	// /**  UI contributions of live plugins, projected by the client. */
	ui []UiContribution
}

// /**
//  *  The completion offered at a caret of a POM: the replaced value span (UTF-16
//  *  offsets) and the suggestions, local ones first.
//  */
pub struct PomCompletion {
pub:
	// /**  UTF-16 offset where the completed text starts: the value's first character. */
	from f64
	// /**
	// 	 *  UTF-16 offset where the replaced value ends: past the caret when the caret
	// 	 *  sits inside an existing value, which is then replaced whole.
	// 	 */
	to f64
	// /**  Which coordinate element the caret is in. */
	kind PomCompletionKind
	// /**  The suggestions, local repository first. */
	options []PomCompletionOption
}

// /**  The coordinate element a POM completion fills. */
pub enum PomCompletionKind {
	group_id
	artifact_id
	version
}

// /**
//  *  One suggestion: the coordinate as inserted, and an optional note shown in
//  *  the lookup (the owning group of an artifactId, its newest installed version).
//  */
pub struct PomCompletionOption {
pub:
	// /**  The text the completion inserts (`org.example.lib`, `example-lib`, `1.2.0`). */
	label  string
	detail NullableString
}

// /**  What a go-to-declaration in a POM found, and where. */
pub struct PomGoto {
pub:
	// /**
	// 	 *  Absolute path of the file with the declaration: the POM itself, or a parent
	// 	 *  POM of the local repository when the definition is inherited from one.
	// 	 */
	path  string
	range Range
	// /**  What was found. */
	kind PomGotoKind
	// /**  The declaration as named for the user (`example.version`, `com.example:example-lib`). */
	label string
}

// /**  The kind of declaration a POM go-to-declaration found. */
pub enum PomGotoKind {
	property
	managed_dependency
	managed_plugin
	artifact_pom
}

// /**  A dependency or plugin whose version comes from a management declaration. */
pub struct PomManagedDeclaration {
pub:
	// /**  0-based line of the `<dependency>` or `<plugin>` declaration. */
	line f64
	// /**  The interpolated version the management entry provides, when it has one. */
	version NullableString
	// /**  The management entry, possibly in a parent POM or an imported BOM. */
	target PomGoto
}

// /**  A 0-based line / UTF-16 column position. */
pub struct Pos {
pub:
	line f64
	col  f64
}

pub struct PrCheck {
pub:
	name string
	// /**  Workflow of a check run (GitHub Actions), if any. */
	workflow NullableString
	status   CheckStatus
	url      NullableString
}

pub struct PrCommit {
pub:
	oid      string
	headline string
	body     string
	author   string
	date     string
}

// /**  Revisions to diff a pull request's files with, present in the local repository. */
pub struct PrDiffRevisions {
pub:
	// /**  Merge base of base and head (what GitHub's "Files changed" compares with). */
	base string
	head string
	// /**  Changed files with rename information. */
	files []ChangedFile
	// /**  Worktree root the file paths are relative to. */
	root IpcPath
}

pub struct PrFile {
pub:
	path      string
	additions f64
	deletions f64
	// /**  `ADDED`, `MODIFIED`, `DELETED`, `RENAMED`, `COPIED`, `CHANGED`. */
	change_type string
}

pub struct PrLabel {
pub:
	name string
	// /**  Hex colour without `#`, as GitHub stores it. */
	color string
}

pub struct PrListQuery {
pub:
	state            PrStateFilter
	author_me        bool
	review_requested bool
	assignee_me      bool
	// /**  Free text / GitHub search qualifiers. */
	search string
	limit  f64
}

// /**  An inline review comment on a diff line. */
pub struct PrReviewComment {
pub:
	id          f64
	in_reply_to NullableF64
	path        string
	// /**  1-based line in the current diff; `None` when the comment is outdated. */
	line          NullableF64
	original_line NullableF64
	// /**  `LEFT` (base) or `RIGHT` (head). */
	side       string
	body       string
	author     string
	created_at string
	url        string
	diff_hunk  string
}

pub struct PrReviewer {
pub:
	login string
	// /**  `APPROVED`, `CHANGES_REQUESTED`, `COMMENTED`, `DISMISSED`, or `REQUESTED` (no review yet). */
	state string
}

pub enum PrState {
	open
	closed
	merged
}

pub enum PrStateFilter {
	open
	closed
	merged
	all
}

// /**  A conversation comment or a submitted review (the timeline). */
pub struct PrTimelineItem {
pub:
	author     string
	body       string
	created_at string
	// /**  `None` for comments; the review state for reviews. */
	review_state NullableString
	url          NullableString
}

pub struct PreparedPartialCommit {
pub:
	// /**  LF version of the selected text before running the language server. */
	before string
	text   string
}

// /**  A request ready to send: variables substituted, includes read. */
pub struct PreparedRequest {
pub:
	name    NullableString
	method  string
	url     string
	headers []PreparedRequestHeadersItem
	body    NullableString
}

// /**  Appearance › Presentation Assistant: shows the name and shortcut of each action the user runs. */
pub struct PresentationAssistantSettings {
pub:
	enabled OptionalBool
	// /**  `small` | `medium` | `large`. */
	size OptionalString
	// /**  How long each popup stays, in seconds. */
	duration_seconds OptionalF64
	// /**  `top-left`, `top`, `top-right`, `bottom-left`, `bottom` or `bottom-right` of the window. */
	position OptionalString
	// /**  Also show the shortcut of the other platform's keymap (macOS ⇄ Windows/Linux). */
	alternate_keymap OptionalBool
}

pub enum ProblemSeverity {
	info
	warning
	error
	fatal
}

// /**  Memory of one row of the breakdown. */
pub struct ProcessMemory {
pub:
	category MemoryCategory
	label    string
	// /**  Project, run kind or similar. */
	detail NullableString
	// /**  The row's top process (the language server, run or terminal shell). */
	pid f64
	// /**  Number of processes counted in this row. */
	processes f64
	bytes     NullableF64
	// /**
	// 	 *  CPU use since the previous measurement, in percent of one core (Activity
	// 	 *  Monitor's "% CPU"); `None` on the first measurement of every process.
	// 	 */
	cpu_percent NullableF64
}

pub struct Profile {
pub:
	// /**  `node --cpu-prof`, `py-spy`, `async-profiler`, `perf`. */
	profiler string
	// /**  `ms` (time-weighted), `samples` (sample or live-object counts) or `bytes` (allocated). */
	unit   string
	mode   ProfileMode
	total  NullableF64
	frames []ProfileFrame
	// /**  Depth-first; `nodes[0]` is the root. */
	nodes []ProfileNode
	// /**  Sorted by self weight, heaviest first. */
	methods []MethodStat
	// /**
	// 	 *  Exact caller → callee totals of a call-graph profile; its call tree is then rebuilt
	// 	 *  from them, so below the first level it is an estimate. Empty for sampled profiles.
	// 	 */
	calls []CallEdge
}

pub struct ProfileFrame {
pub:
	name string
	file NullableString
	// /**  0-based. */
	line NullableF64
	kind ProfileFrameKind
}

pub enum ProfileFrameKind {
	code
	allocated_type
}

// /**  What a profile measures. */
pub enum ProfileMode {
	cpu
	allocations
	live_objects
}

// /**  A call-tree node; node 0 is the synthetic root (`all`). */
pub struct ProfileNode {
pub:
	// /**  Index into [`Profile::frames`]. */
	frame f64
	// /**  Weight of this node and everything it called. */
	total NullableF64
	// /**  Weight sampled in this node itself. */
	self_weight NullableF64
	// /**  Indices into [`Profile::nodes`], heaviest first. */
	children []f64
}

pub type ProfilePrepared = ProfilePreparedSerialize | ProfilePreparedDeserialize

pub type ProfilePreparedDeserialize = ProfilePreparedDeserializeReady
	| ProfilePreparedDeserializeMissingTool
	| ProfilePreparedDeserializeUnsupported

pub type ProfilePreparedSerialize = ProfilePreparedSerializeReady
	| ProfilePreparedSerializeMissingTool
	| ProfilePreparedSerializeUnsupported

// /**  Where a prepared run's profile will be, and how to read it. */
pub type ProfileSpec = ProfileSpecCpuProfiles
	| ProfileSpecSnapshotFile
	| ProfileSpecPythonRun
	| ProfileSpecFolded
	| ProfileSpecPerf

// /**  A command line that installs a missing profiler. */
pub struct ProfilerInstall {
pub:
	command string
	args    []string
	cwd     NullableString
}

pub struct ProjectDiscovery {
pub:
	// /**  Selected projects and folders with no discovered projects retain the direct-add behaviour. */
	direct    []IpcPath
	projects  []DiscoveredProject
	truncated bool
}

pub enum ProjectFileSet {
	all
	production
	test
}

pub type ProjectInfo = ProjectInfoSerialize | ProjectInfoDeserialize

pub struct ProjectInfoDeserialize {
pub:
	trusted      bool
	root         IpcPath
	name         string
	display_name OptionalString
	is_git       bool
	settings     SettingsDeserialize
	workspace    OptionalNullableWorkspaceDeserialize
	unity        OptionalNullableUnityProjectInfo
	unreal       OptionalNullableUnrealProjectInfo
}

pub struct ProjectInfoSerialize {
pub:
	trusted      bool
	root         IpcPath
	name         string
	display_name string
	is_git       bool
	settings     SettingsSerialize
	workspace    OptionalNullableWorkspaceSerialize
	unity        OptionalNullableUnityProjectInfo
	unreal       OptionalNullableUnrealProjectInfo
}

// /**  An interpreter another project uses: the project root and the SDK itself. */
pub struct ProjectInterpreter {
pub:
	project IpcPath
	sdk     Sdk
}

// /**  A project-level library (Project Structure › Libraries). */
pub struct ProjectLibrary {
pub:
	name OptionalString
	// /**  Class archives (`.jar`) or class directories. */
	classes OptionalArrayString
	// /**  Source archives (`-sources.jar`, `.zip`) or source directories. */
	sources OptionalArrayString
	// /**  Documentation archives (`-javadoc.jar`) or directories. */
	javadocs OptionalArrayString
	scope    OptionalDependencyScope
}

pub struct ProjectPatchFailure {
pub:
	root  IpcPath
	error IdeError
}

pub struct ProjectPatchOutcome {
pub:
	outcome                 ApplyOutcome
	conflicted_repositories []IpcPath
	failures                []ProjectPatchFailure
}

pub struct ProjectRoots {
pub:
	// /**  Effective roots, sorted by path. */
	roots []SourceFolder
	// /**  Every auto-detected root, including ones the user overrode or unmarked. */
	detected []SourceFolder
}

pub struct ProjectStructureSettings {
pub:
	// /**  Project-relative folders, `/`-separated. */
	source_roots        OptionalArrayString
	test_roots          OptionalArrayString
	resource_roots      OptionalArrayString
	test_resource_roots OptionalArrayString
	// /**  Excluded from the project tree, search and indexing. */
	excluded OptionalArrayString
	// /**  Auto-detected roots (from `pom.xml`, `build.gradle`, `Cargo.toml`, …) the user unmarked. */
	unmarked OptionalArrayString
	// /**  Content roots besides the project folder (absolute paths), shown and searched with it. */
	content_roots OptionalArrayString
	// /**  Other projects (absolute paths) this project depends on; indexed and navigable like content roots. */
	dependencies OptionalArrayString
	// /**
	// 	 *  Per-workspace-member dependencies: member root (IPC path) → the roots it depends on.
	// 	 *  A member not listed here (or with an empty list) navigates only into itself.
	// 	 */
	member_dependencies OptionalMapArrayString
	// /**  "Exclude files": `;`-separated name patterns (`*.log;tmp*`) excluded at any depth. */
	exclude_files OptionalString
	// /**  Project compiler output directory (relative to project root or absolute; empty = default). */
	compiler_output OptionalString
	// /**  Per-module SDK, language level, output paths and dependency overrides, keyed by module relative path (`"."` for root). */
	modules OptionalMapModuleStructureSettings
	// /**  Project-level libraries (`JAR`s / class folders / source archives). */
	libraries OptionalArrayProjectLibrary
	// /**  Module framework facets (`web`, `spring`, `jpa`). */
	facets OptionalArrayFacetConfig
	// /**  Packaging artifacts (`jar`, `war`, `warExploded`). */
	artifacts OptionalArrayArtifactConfig
}

pub struct ProjectUpdateTarget {
pub:
	root               IpcPath
	parent             NullableString
	detached_submodule bool
}

// /**  Payload for promoting an auto-memory note into `AGENTS.md`. */
pub struct PromoteAgentMemoryInput {
pub:
	source_id     string
	heading       OptionalNullableString
	remove_source OptionalBool
}

// /**
//  *  What a plugin asks the user (`ui.pick`, `ui.pick-many`, `ui.input`,
//  *  `ui.input-multiline`, `ui.confirm`).
//  */
pub type Prompt = PromptQuickPick
	| PromptInput
	| PromptConfirm
	| PromptPickDirectory
	| PromptPickFile
	| PromptNetPermission

pub enum ProxyKind {
	http
	socks
}

pub enum ProxyMode {
	field_none
	auto
	manual
}

pub struct ProxySettings {
pub:
	mode OptionalProxyMode
	kind OptionalProxyKind
	host OptionalString
	port OptionalF64
	// /**  Hosts reached directly, comma-separated; `*` matches any characters (`*.example.com`, `192.168.*`). */
	no_proxy OptionalString
	// /**  Send `login` / `password` to the proxy. */
	authenticate OptionalBool
	login        OptionalString
	// /**  Kept in the saved passwords rather than `settings.toml`; filled in when settings are read. */
	password OptionalString
}

pub enum PruneTarget {
	containers
	images
	all_images
	volumes
	networks
	system
}

pub struct PullRequestDetails {
pub:
	summary  PullRequestSummary
	body     string
	head_oid string
	base_oid string
	// /**  `MERGEABLE`, `CONFLICTING`, `UNKNOWN`. */
	mergeable string
	// /**  GitHub's merge box state: `CLEAN`, `UNSTABLE`, `HAS_HOOKS`, `BLOCKED`, `BEHIND`, `DIRTY`, `DRAFT`, `UNKNOWN`. */
	merge_state_status  string
	is_cross_repository bool
	merged_at           NullableString
	closed_at           NullableString
	checks              []PrCheck
	reviewers           []PrReviewer
	assignees           []string
	commits             []PrCommit
	files               []PrFile
	// /**  Comments and reviews, oldest first. */
	timeline []PrTimelineItem
}

pub struct PullRequestSummary {
pub:
	number     f64
	title      string
	author     string
	state      PrState
	is_draft   bool
	head_ref   string
	base_ref   string
	created_at string
	updated_at string
	labels     []PrLabel
	// /**  `APPROVED`, `CHANGES_REQUESTED`, `REVIEW_REQUIRED`, or `None`. */
	review_decision NullableString
	url             string
	additions       f64
	deletions       f64
}

// /**
//  *  The two tips shown in the rejected-push dialog. A retry must use this lease
//  *  even if a fetch advances the remote-tracking branch while the dialog is open.
//  */
pub struct PushDivergence {
pub:
	source         string
	remote         string
	target         string
	local_tip      string
	remote_tip     string
	remote_commits f64
}

pub struct PushInspection {
pub:
	state     PushTargetState
	local_tip string
	// /**  An empty value expects the branch to be absent. Null means no tip was available. */
	remote_tip     NullableString
	remote_commits f64
	remote_checked bool
}

pub struct PushRefResult {
pub:
	reference string
	status    PushRefStatus
	// /**  The number of commits between the tips Git reports for a fast-forward. */
	commits NullableF64
}

pub enum PushRefStatus {
	fast_forward
	forced
	created
	up_to_date
	deleted
}

// /**
//  *  Git's reported result for each destination ref. A remote with several push URLs can
//  *  report more than one result for the same ref.
//  */
pub struct PushReport {
pub:
	remote NullableString
	refs   []PushRefResult
}

pub struct PushSelection {
pub:
	// /**  A local branch. A detached source has no branch and requires a commit ID. */
	branch   NullableString
	revision NullableString
	remote   string
	target   string
	// /**  A configured non-branch destination, for example a Gerrit review ref. */
	special_ref OptionalBool
}

// /**  Push dialog › Push tags: every tag, or only annotated tags on the pushed commits. */
pub enum PushTags {
	all
	current_branch
}

pub struct PushTargetChoices {
pub:
	branch       NullableString
	destination  NullableDefaultPushTarget
	destinations []DefaultPushTarget
}

pub enum PushTargetState {
	ready
	diverged
	fetch_required
}

pub struct PypiLink {
pub:
	label string
	url   string
}

pub struct PypiPackage {
pub:
	// /**  The name as PyPI spells it. */
	name    string
	summary string
	// /**  The newest release that is not a pre-release; empty when every release is yanked. */
	latest string
	// /**  Releases with files to install, most recently uploaded first; yanked ones left out. */
	versions []string
	// /**  The project's long description (usually its README). */
	description string
	// /**  Whether `description` is Markdown; otherwise reStructuredText or plain text. */
	markdown bool
	// /**  The project's web links (Homepage, Documentation, Source, …); `http(s)` only. */
	links []PypiLink
}

pub struct PytestFixtureAt {
pub:
	// /**  The fixture name at the position, and the definition pytest uses for it. */
	reference NullablePytestFixtureReference
	// /**
	// 	 *  At a place a fixture name goes (a test's parameters, a `usefixtures` string): the
	// 	 *  fixtures visible there, nearest first.
	// 	 */
	completions NullableArrayPytestFixtureItem
}

pub struct PytestFixtureItem {
pub:
	name string
	// /**  The file defining it. */
	path IpcPath
}

pub struct PytestFixtureReference {
pub:
	name  string
	range Range
	// /**  None when no visible module defines it (`request`, a fixture from a hook). */
	definition NullableLocation
}

pub struct PytestFixtureRename {
pub:
	edit WorkspaceEdit
	// /**
	// 	 *  A parameter or fixture that already has the new name, which the rename would clash with
	// 	 *  (the edit is empty then).
	// 	 */
	clash NullableLocation
}

// /**
//  *  The pytest fixture at a position, found without searching the project (for Rename to
//  *  decide what it renames before asking for the new name).
//  */
pub struct PytestFixtureTarget {
pub:
	name string
	// /**
	// 	 *  The name at the position: a definition, a place asking for the fixture, or a read of
	// 	 *  such a parameter in a function body.
	// 	 */
	range      Range
	definition Location
	// /**  Defined in the project (not by a plugin or pytest): it may be renamed. */
	in_project bool
	// /**  Named by its function (no `name=`): Python code may refer to the function too. */
	function_name bool
}

pub struct PytestFixtureUsages {
pub:
	name       string
	definition Location
	// /**  Every place that gets this fixture: parameters, `usefixtures` and `getfixturevalue` strings. */
	usages []Location
}

// /**  A class definition and the methods it declares. */
pub struct PythonClassFacts {
pub:
	name string
	// /**  The class name identifier (selection range). */
	selection Range
	// /**  First line of the definition, its decorators included. */
	definition_line f64
	// /**  Base names as written, a qualified name reduced to its last segment. */
	bases   []string
	methods []PythonMethodFacts
}

// /**  Python Debugger (debugpy launch options). */
pub struct PythonDebuggerSettings {
pub:
	attach_subprocess OptionalBool
	gevent            OptionalBool
}

// /**  One Python module's classes, in source order. */
pub struct PythonFacts {
pub:
	classes []PythonClassFacts
	// /**  `# noinspection` comments, in source order. */
	suppressions []PythonSuppression
}

// /**  An import that binds a name: `from module import name`, or `import module` without `name`. */
pub struct PythonImportCandidate {
pub:
	field_module string
	name         NullableString
}

// /**  A method definition the inspections can reason about. */
pub struct PythonMethodFacts {
pub:
	name string
	// /**  The method name identifier (selection range). */
	selection Range
	// /**  First line of the definition, its decorators included. */
	definition_line f64
	// /**
	// 	 *  Parameter names in order; `None` for a form whose forwarding cannot be compared
	// 	 *  (`*args`, `**kwargs`, keyword-only, positional-only).
	// 	 */
	params NullableArrayString
	// /**  Decorated with `abstractmethod` (`abc.abstractmethod` included). */
	abstract_method bool
	// /**  Decorated with `override` from `typing` / `typing_extensions`. */
	override_decorated bool
	body               MethodBody
	// /**
	// 	 *  For 'Method may be static': the receiver parameter up to the next parameter (what
	// 	 *  Make method static deletes), when the method is undecorated and not a dunder, and its
	// 	 *  body does more than `pass`, `...`, a docstring or one `raise` without ever naming the
	// 	 *  receiver, `super` or `__class__`.
	// 	 */
	unused_receiver NullableRange
}

pub struct PythonPackage {
pub:
	name    string
	version string
	// /**  The newest release the interpreter can install; only [`list_packages`] with `outdated` sets it. */
	latest_version OptionalNullableString
}

pub struct PythonRequirements {
pub:
	// /**  The interpreter checked, which installs go to. */
	python      IpcPath
	unsatisfied []UnsatisfiedRequirement
}

pub struct PythonSettings {
pub:
	// /**
	// 	 *  Project interpreter executable; empty = auto-detect (project venv, else `python3`);
	// 	 *  `target:<run-target-id>` = the Python of a Docker or Compose run target.
	// 	 */
	interpreter OptionalString
	// /**  Activate the interpreter's virtualenv in new terminal sessions. */
	activate_virtualenv OptionalBool
	// /**
	// 	 *  Interpreters the user added to Settings › Python › All Interpreters (executable paths).
	// 	 *  Detection contributes the rest; `hidden_interpreters` removes some of them.
	// 	 */
	interpreters OptionalArrayString
	// /**
	// 	 *  Interpreters the user removed from that list, as executable paths: detection does
	// 	 *  not list them again.
	// 	 */
	hidden_interpreters OptionalArrayString
	// /**  Hide interpreters that belong to another project (a virtualenv inside its folder). */
	hide_other_project_interpreters OptionalBool
	// /**  Show each interpreter's path under its name on the interpreters page. */
	show_interpreter_paths OptionalBool
	// /**
	// 	 *  Folders the user added to an interpreter's `sys.path` (All Interpreters › Show Paths),
	// 	 *  by interpreter executable; absolute or `~/`.
	// 	 */
	interpreter_paths OptionalMapArrayString
	// /**
	// 	 *  Default test runner (Settings › Python › Testing): `auto` (pytest when the project uses
	// 	 *  it, else unittest), `pytest` or `unittest`.
	// 	 */
	test_runner OptionalString
	// /**
	// 	 *  What Profile runs Python under (Settings › Python › Profiler): `auto` (py-spy where it
	// 	 *  is installed and samples without root, else cProfile), `cprofile` or `py-spy`.
	// 	 */
	profiler OptionalString
	// /**
	// 	 *  Show matplotlib figures of Python runs in the Plots tool window (the IDE sets `MPLBACKEND`
	// 	 *  unless the run sets it); off: matplotlib's own window.
	// 	 */
	show_plots_in_tool_window OptionalBool
}

pub struct PythonStubLinks {
pub:
	// /**  The stub of a `.py` document, the implementation of a `.pyi` one. */
	counterpart NullableString
	links       []StubLink
	// /**  Every place the counterpart was looked for: a change to one of them may change the answer. */
	candidates []IpcPath
}

// /**
//  *  A `# noinspection Id1,Id2` comment (PyCharm's) and the code it covers: the statement
//  *  right below it (a whole `def` / `class` with its decorators), or the whole file when it
//  *  sits among the file's leading comments, followed by a blank line.
//  */
pub struct PythonSuppression {
pub:
	ids   []string
	range Range
}

// /**  Color Scheme › Language Defaults › Rainbow brackets: which delimiters are coloured. */
pub struct RainbowBracketKinds {
pub:
	round  OptionalBool
	square OptionalBool
	curly  OptionalBool
	// /**  Type argument / parameter delimiters and markup tags, where the syntax tree marks them. */
	angle OptionalBool
}

// /**
//  *  `[rainbow-brackets]` of a language definition: node names of its editor (Lezer)
//  *  grammar, so angle brackets are coloured only where the syntax tree says they
//  *  delimit something, never in comparisons or shifts.
//  */
pub struct RainbowBracketNodes {
pub:
	// /**  Nodes spanning `<` … `>` whose delimiters pair up: type argument and parameter lists. */
	angle OptionalArrayString
	// /**  Markup tags (`<a>`, `</a>`, `<a/>`); an element's start and end tags pair up. */
	tags OptionalArrayString
}

// /**  Half-open range `[start, end)`. */
pub struct Range {
pub:
	start Pos
	end   Pos
}

// /**  What an interactive rebase does with one commit. */
pub enum RebaseAction {
	pick
	reword
	edit
	squash
	fixup
	drop
}

pub type RebaseEdit = RebaseEditSerialize | RebaseEditDeserialize

pub enum RebaseEditKind {
	plan
	message
}

pub struct RebaseEditDeserialize {
pub:
	kind RebaseEditKind
	text string
	plan NullableArrayRebaseTodoRowDeserialize
}

pub struct RebaseEditSerialize {
pub:
	kind RebaseEditKind
	text string
	plan NullableArrayRebaseTodoRowSerialize
}

pub type RebaseEditorOperation = RebaseEditorOperationStart
	| RebaseEditorOperationContinue
	| RebaseEditorOperationSkip

pub type RebaseEditorPrompt = RebaseEditorPromptSerialize | RebaseEditorPromptDeserialize

pub struct RebaseEditorPromptDeserialize {
pub:
	index f64
	edit  RebaseEditDeserialize
}

pub struct RebaseEditorPromptSerialize {
pub:
	index f64
	edit  RebaseEditSerialize
}

pub struct RebaseEditorReply {
pub:
	text    string
	rewords OptionalMapString
}

// /**  One line of an interactive rebase plan. */
pub struct RebaseEntry {
pub:
	commit string
	action RebaseAction
	// /**  New message for a reword, or for the result of a squash group (set on its last line). */
	message OptionalNullableString
}

pub enum RebaseFixupMessage {
	replace
	edit
}

// /**  Rebase dialog options. */
pub struct RebaseOptions {
pub:
	// /**  Replay the selected commits onto this revision instead. */
	onto OptionalNullableString
	// /**  Switch to this local branch before rebasing it. */
	branch        OptionalNullableString
	rebase_merges OptionalBool
	keep_empty    OptionalBool
	update_refs   OptionalBool
	autosquash    OptionalNullableBool
}

pub struct RebaseState {
pub:
	original HistoryTip
	onto     string
}

pub type RebaseTodoRow = RebaseTodoRowSerialize | RebaseTodoRowDeserialize

pub type RebaseTodoRowDeserialize = RebaseTodoRowDeserializeCommit
	| RebaseTodoRowDeserializeUpdateRef

pub type RebaseTodoRowSerialize = RebaseTodoRowSerializeCommit | RebaseTodoRowSerializeUpdateRef

pub struct RecentProject {
pub:
	path         IpcPath
	name         string
	opened_at_ms NullableF64
	// /**
	// 	 *  Git branch shown on the welcome screen. Persisted as of last open; [`RecentProjects::list_live`]
	// 	 *  refreshes it from `.git/HEAD` when the list is shown.
	// 	 */
	branch NullableString
	// /**
	// 	 *  The local folder no longer exists (set by [`with_live_branches`] when the list is shown): the
	// 	 *  welcome screen shows the entry as unavailable.
	// 	 */
	missing OptionalBool
}

// /**  A named group of recent projects on the welcome screen (New Project Group…, Move to Group). */
pub struct RecentProjectGroup {
pub:
	name string
	// /**  Its projects, in the order they were added. */
	paths    []IpcPath
	expanded OptionalBool
}

// /**  One followed redirect: the response and the `Location` it pointed to. */
pub struct RedirectHop {
pub:
	status      f64
	status_text string
	location    string
}

pub struct RefactoringProblem {
pub:
	severity ProblemSeverity
	message  string
}

pub enum ReferenceAccess {
	read
	write
	read_write
	unknown
}

pub enum ReferenceKind {
	getter
	setter
	field
	unknown
}

pub struct References {
pub:
	// /**  Semantic classifications supplied by a language extension. Missing entries are unknown. */
	classified OptionalArrayClassifiedReference
	locations  []Location
	incomplete NullableReferencesIncomplete
	// /**  The dependencies and the JDK were not searched (asked for without `libraries`). */
	libraries_skipped OptionalBool
}

// /**  Why a references search may have missed usages. */
pub enum ReferencesIncomplete {
	indexing
	too_many_files
	files_skipped
	server_failed
}

pub struct RegisteredRunTarget {
pub:
	// /**  Opaque selector id, namespaced by the host. */
	id          string
	plugin_id   string
	plugin_name string
	target      PluginRunTarget
	prompt      bool
}

// /**  A registry agent this machine can run (or has installed). */
pub struct RegistryAgent {
pub:
	id   string
	name string
	// /**  The registry's current version. */
	version     string
	description string
	repository  NullableString
	website     NullableString
	authors     []string
	license     NullableString
	// /**
	// 	 *  How it installs here; `None` when it no longer can (an installed agent whose
	// 	 *  runtime went away).
	// 	 */
	distribution NullableRegistryDistribution
	// /**
	// 	 *  The release archive comes without a SHA-256, so the download cannot be checked.
	// 	 *  npm and uv packages are checked by those tools.
	// 	 */
	no_checksum bool
	// /**  The installed version. */
	installed NullableString
	// /**  Whether [`Self::version`] is newer than the installed one. */
	update bool
	// /**  An install of it is running (it goes on after the Settings page that started it closes). */
	installing bool
}

pub enum RegistryDistribution {
	binary
	npx
	uvx
}

pub struct Remote {
pub:
	name string
	// /**  Fetch URL. */
	url string
	// /**  Fetch URL with any `~/.ssh/config` host alias resolved, when different from `url`. */
	resolved_url OptionalNullableString
}

// /**  Tools › Remote Development. This is a user setting on the remote host. */
pub struct RemoteDevelopmentSettings {
pub:
	// /**  Zero disables idle shutdown. Positive values from older configurations keep their meaning. */
	idle_timeout_minutes OptionalF64
}

// /**  Manage Remotes edits. */
pub type RemoteEdit = RemoteEditVariant1 | RemoteEditVariant2 | RemoteEditVariant3

// /**  A remote directory entry. */
pub struct RemoteEntry {
pub:
	name string
	// /**  Absolute remote path. */
	path       string
	is_dir     bool
	is_symlink bool
	size       f64
	// /**  Seconds since the Unix epoch. */
	mtime NullableF64
	// /**  `rwxr-xr-x`. */
	permissions string
}

// /**  Advertised only by a persistent backend with an editable idle timeout. */
pub struct RemoteIdlePolicy {
pub:
	override_seconds NullableF64
}

// /**  A project folder on an SSH host, in a WSL distribution or in a dev container. */
pub struct RemoteLaunch {
pub:
	target RemoteTarget
	path   string
}

pub type RemoteOp = RemoteOpVariant1
	| RemoteOpVariant2
	| RemoteOpVariant3
	| RemoteOpVariant4
	| RemoteOpVariant5
	| RemoteOpVariant6
	| RemoteOpVariant7
	| RemoteOpVariant8
	| RemoteOpVariant9
	| RemoteOpVariant10
	| RemoteOpVariant11
	| RemoteOpVariant12
	| RemoteOpVariant13
	| RemoteOpVariant14
	| RemoteOpVariant15
	| RemoteOpVariant16
	| RemoteOpVariant17
	| RemoteOpVariant18
	| RemoteOpVariant19
	| RemoteOpVariant20

pub type RemoteOpReport = PushReport | FetchReport

pub struct RemoteProgress {
pub:
	stage    RemoteStage
	fraction NullableF64
}

pub type RemoteProject = RemoteProjectSerialize | RemoteProjectDeserialize

pub struct RemoteProjectDeserialize {
pub:
	target RemoteTarget
	root   string
	// /**  `user@host:port` of the SSH configuration; the distribution name for WSL. */
	host           string
	server_version string
	os             string
	idle_policy    OptionalNullableRemoteIdlePolicy
	// /**  Commands routed to the server (the rest run locally). */
	commands []string
	project  ProjectInfoDeserialize
}

pub struct RemoteProjectSerialize {
pub:
	target RemoteTarget
	root   string
	// /**  `user@host:port` of the SSH configuration; the distribution name for WSL. */
	host           string
	server_version string
	os             string
	idle_policy    OptionalNullableRemoteIdlePolicy
	// /**  Commands routed to the server (the rest run locally). */
	commands []string
	project  ProjectInfoSerialize
}

// /**
//  *  A recent Remote Development project (SSH, WSL, Dev Container), kept by the frontend: Open
//  *  Recent lists it among the local projects, as Manage Projects does.
//  */
pub struct RemoteRecent {
pub:
	// /**  `ssh://host/path`, `wsl://Ubuntu/path`…: what `file.openRecentProject` gets back. */
	location string
	name     string
	// /**  Where it lives, as shown after the name (`me@host:/srv/app`). */
	detail       string
	opened_at_ms NullableF64
}

pub type RemoteSession = RemoteSessionSerialize | RemoteSessionDeserialize

pub struct RemoteSessionDeserialize {
pub:
	target RemoteTarget
	root   string
	host   string
	// /**  `linux`, `macos` or `windows`: the OS the project's commands run on. */
	os          string
	commands    []string
	idle_policy OptionalNullableRemoteIdlePolicy
	taken_over  OptionalBool
}

pub struct RemoteSessionSerialize {
pub:
	target RemoteTarget
	root   string
	host   string
	// /**  `linux`, `macos` or `windows`: the OS the project's commands run on. */
	os          string
	commands    []string
	idle_policy OptionalNullableRemoteIdlePolicy
	taken_over  OptionalBool
}

pub struct RemoteSkillBrowseResult {
pub:
	owner     string
	repo      string
	git_ref   string
	tree_sha  string
	truncated bool
	skills    []RemoteSkillCandidate
}

pub struct RemoteSkillCandidate {
pub:
	// /**  Target folder name (`<name>` under `.agents/skills/<name>`). */
	folder_name string
	// /**  Repository-relative directory holding `SKILL.md` (`""` when at repository root). */
	subpath     string
	file_count  f64
	total_bytes f64
}

pub struct RemoteSkillFile {
pub:
	// /**  Path relative to the skill folder (e.g. `"SKILL.md"`, `"scripts/check.sh"`). */
	path       string
	size       f64
	executable bool
	symlink    bool
}

pub struct RemoteSkillPreview {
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

// /**  Where [`remote_connect`] is (`fraction`: 0..1 of a download / upload). */
pub enum RemoteStage {
	connecting
	container
	checking
	downloading
	uploading
	starting
	opening
}

// /**  Where a remote project lives and how the server there is reached. */
pub type RemoteTarget = RemoteTargetSsh | RemoteTargetWsl | RemoteTargetDevContainer

pub struct Renamed {
pub:
	// /**  Indexed names always require preview, including a single-file rename. */
	preview    OptionalBool
	edit       WorkspaceEdit
	incomplete NullableReferencesIncomplete
}

pub type ReplaceEvent = ReplaceEventFile | ReplaceEventFailed | ReplaceEventDone

// /**  Before / after text of one file for the Replace preview. */
pub struct ReplacePreview {
pub:
	before string
	after  string
	edits  []TextEdit
}

pub struct ReplaceSummary {
pub:
	// /**  Files actually changed. */
	files        f64
	replacements f64
	failed       f64
	cancelled    bool
	elapsed_ms   f64
}

// /**  One file to replace in. */
pub struct ReplaceTarget {
pub:
	path IpcPath
	// /**
	// 	 *  Start positions (0-based line, UTF-16 column) of the matches to replace,
	// 	 *  as reported by the search; `None` replaces every match in the file.
	// 	 *  Positions where no match starts any more are skipped.
	// 	 */
	only OptionalNullableArrayPos
	// /**
	// 	 *  Start positions of matches to leave as they are (excluded or already
	// 	 *  replaced usages) when every other match in the file is replaced.
	// 	 */
	skip OptionalNullableArrayPos
}

pub struct RepositoryComparison {
pub:
	root IpcPath
	// /**  Resolved commit, so opening a diff later uses the same left side as the listing. */
	revision NullableString
	files    []WorkingTreeChange
	error    NullableString
	// /**  The requested revision does not resolve to a commit in this repository. */
	missing_revision OptionalBool
}

// /**  A cancellable, streaming backend request issued by the UI. */
pub type RequestId = f64

// /**  A program a generator needs, and whether this machine has it. */
pub struct Requirement {
pub:
	program string
	min     NullableString
	// /**  The version found; `None` when the program is missing or reports none. */
	found     NullableString
	satisfied bool
	hint      string
}

// /**  `git reset` modes offered by Reset Current Branch to Here. */
pub enum ResetMode {
	soft
	mixed
	hard
	keep
}

// /**  A mapping resolved by the backend for the Remote Host browser. */
pub struct ResolvedMapping {
pub:
	local      IpcPath
	deployment string
}

// /**  How interrupted agent tasks are handled when a project reopens. */
pub enum ResumeInterruptedPolicy {
	ask
	restart
	window
	off
}

pub enum ReviewEvent {
	approve
	request_changes
	comment
}

// /**  A file changed across several commits: its content at `before` ↔ at `after`. */
pub struct RevisionChange {
pub:
	// /**  Repository-relative path after the change (before it, for a deletion). */
	path string
	kind ChangeKind
	// /**  Path at `before`, for a rename. */
	old_path NullableString
	// /**  Commit holding the old content; `None` when the file was added. */
	before NullableString
	// /**  Commit holding the new content; `None` when the file was deleted. */
	after NullableString
	// /**  Set when the entry is a symbolic link, resolved at `after` (`before`, for a deletion). */
	link OptionalNullableLinkTarget
}

pub struct RewrittenCommit {
pub:
	head   HeadChange
	commit string
}

// /**  How a grant is presented (plan 4.2). */
pub enum Risk {
	low
	medium
	high
}

pub enum RootKind {
	source
	test
	resources
	test_resources
	excluded
}

pub struct RouteSource {
pub:
	path IpcPath
	text string
}

pub struct RubySettings {
pub:
	// /**  Project interpreter executable; empty = auto-detect (`.ruby-version`, mise / asdf, else `ruby` on PATH). */
	interpreter OptionalString
}

// /**  A Run Anything entry from a plugin's `run-anything-provider` export (API 1.18). */
pub struct RunAnythingItem {
pub:
	label  string
	detail NullableString
	// /**  The line Tab completes and Enter runs; `label` when absent. */
	line NullableString
}

// /**  Snapshot and live output binding returned when reattaching to a running process. */
pub type RunAttach = RunAttachSerialize | RunAttachDeserialize

// /**  Snapshot and live output binding returned when reattaching to a running process. */
pub struct RunAttachDeserialize {
pub:
	info     RunInfo
	config   RunConfigDeserialize
	buffered []OutputChunk
}

// /**  Snapshot and live output binding returned when reattaching to a running process. */
pub struct RunAttachSerialize {
pub:
	info     RunInfo
	config   RunConfigSerialize
	buffered []OutputChunk
}

pub type RunConfig = RunConfigSerialize | RunConfigDeserialize

// /**  A completion for a field of a plugin's own run configuration (API 1.18). */
pub struct RunConfigCompletion {
pub:
	label  string
	detail NullableString
	// /**  Replaces the UTF-16 range `[replace_start, replace_end)` of the field's text. */
	insert        string
	replace_start f64
	replace_end   f64
}

pub struct RunConfigDeserialize {
pub:
	// /**  Stable id, e.g. `npm:dev`, `cargo:run:app`, or a uuid for user-defined. */
	id   string
	name string
	// /**  `npm` | `cargo` | `gradle` | `maven` | `go` | `python` | `pytest` | `make` | `shell` … */
	kind    string
	command string
	args    []string
	cwd     NullableString
	env     map[string]string
	// /**  Detected configs are regenerated; user configs persist in `.openidea/run.toml`. */
	detected bool
	// /**  Test runner configs render results in the test tree. */
	is_test bool
	// /**  DAP adapter that can debug this config, if any. */
	debug_adapter NullableString
	// /**  "Allow multiple instances": Run on a running config starts another one instead of restarting it. */
	allow_parallel OptionalBool
	// /**
	// 	 *  Owning module, independent of the working directory; also supplies a JVM application's classpath.
	// 	 *  Empty means the project root.
	// 	 */
	field_module OptionalNullableString
	// /**  Values of the configuration type's own form fields (the command line derives from them). */
	params OptionalMapString
	// /**  Folder in the Run/Debug Configurations tree. */
	folder OptionalNullableString
	// /**  Stored in the workspace (`.openidea/run.local.toml`, not shared) instead of `run.toml`. */
	local OptionalBool
	// /**  Off: the process gets only the configured variables. */
	include_system_env OptionalBool
	// /**  `.env` files (relative to the project root) loaded before `env`, in order. */
	env_files OptionalArrayString
	// /**  "Redirect input from": the process reads this file as stdin. */
	stdin_file OptionalNullableString
	// /**  "Save console output to file" (overwritten on each run). */
	output_file   OptionalNullableString
	before_launch OptionalArrayBeforeLaunchTask
	// /**  Before launch build for JVM launches; unset keeps the project's default (incremental). */
	build_policy OptionalNullableBuildPolicy
	// /**  Compound configurations: ids of the configurations started together. */
	compound       OptionalArrayString
	show_on_stdout OptionalBool
	show_on_stderr OptionalBool
	// /**  Overrides Settings › Run › "Show the Run tool window when a process starts". */
	open_tool_window  OptionalNullableBool
	focus_tool_window OptionalBool
	// /**
	// 	 *  "Emulate terminal in output console": the process runs on a pseudo-terminal
	// 	 *  (colours, line editing, full-screen programs); the console renders it as a terminal.
	// 	 */
	emulate_terminal OptionalBool
	// /**
	// 	 *  Shell command line run on Stop before the process is signalled (e.g. `docker stop <name>`),
	// 	 *  with the run's working directory and environment.
	// 	 */
	stop_command OptionalNullableString
	// /**  Settings › Run Targets id the process runs on (over SSH); `None` = this machine. */
	target OptionalNullableString
	// /**
	// 	 *  The test framework a test configuration runs when detection recognised one that the
	// 	 *  command line doesn't name (a `package.json` script running `playwright test`): picks the
	// 	 *  test output parser and how a single test is selected.
	// 	 */
	test_runner OptionalNullableString
	// /**  Jest / Vitest "Watch for changes": the run stays alive and reruns the tests after each edit. */
	watch OptionalBool
	// /**
	// 	 *  The plugin executor a launch goes through ("Run with <title>"): the plugin's id. Set
	// 	 *  on the launched copy, not saved; the plugin's executor-bound Java agent loads only then.
	// 	 */
	executor OptionalNullableString
}

pub struct RunConfigSerialize {
pub:
	// /**  Stable id, e.g. `npm:dev`, `cargo:run:app`, or a uuid for user-defined. */
	id   string
	name string
	// /**  `npm` | `cargo` | `gradle` | `maven` | `go` | `python` | `pytest` | `make` | `shell` … */
	kind    string
	command string
	args    []string
	cwd     NullableString
	env     map[string]string
	// /**  Detected configs are regenerated; user configs persist in `.openidea/run.toml`. */
	detected bool
	// /**  Test runner configs render results in the test tree. */
	is_test bool
	// /**  DAP adapter that can debug this config, if any. */
	debug_adapter NullableString
	// /**  "Allow multiple instances": Run on a running config starts another one instead of restarting it. */
	allow_parallel OptionalBool
	// /**
	// 	 *  Owning module, independent of the working directory; also supplies a JVM application's classpath.
	// 	 *  Empty means the project root.
	// 	 */
	field_module OptionalNullableString
	// /**  Values of the configuration type's own form fields (the command line derives from them). */
	params OptionalMapString
	// /**  Folder in the Run/Debug Configurations tree. */
	folder OptionalNullableString
	// /**  Stored in the workspace (`.openidea/run.local.toml`, not shared) instead of `run.toml`. */
	local OptionalBool
	// /**  Off: the process gets only the configured variables. */
	include_system_env OptionalBool
	// /**  `.env` files (relative to the project root) loaded before `env`, in order. */
	env_files OptionalArrayString
	// /**  "Redirect input from": the process reads this file as stdin. */
	stdin_file OptionalNullableString
	// /**  "Save console output to file" (overwritten on each run). */
	output_file   OptionalNullableString
	before_launch OptionalArrayBeforeLaunchTask
	// /**  Before launch build for JVM launches; unset keeps the project's default (incremental). */
	build_policy OptionalNullableBuildPolicy
	// /**  Compound configurations: ids of the configurations started together. */
	compound       OptionalArrayString
	show_on_stdout OptionalBool
	show_on_stderr OptionalBool
	// /**  Overrides Settings › Run › "Show the Run tool window when a process starts". */
	open_tool_window  OptionalNullableBool
	focus_tool_window OptionalBool
	// /**
	// 	 *  "Emulate terminal in output console": the process runs on a pseudo-terminal
	// 	 *  (colours, line editing, full-screen programs); the console renders it as a terminal.
	// 	 */
	emulate_terminal OptionalBool
	// /**
	// 	 *  Shell command line run on Stop before the process is signalled (e.g. `docker stop <name>`),
	// 	 *  with the run's working directory and environment.
	// 	 */
	stop_command OptionalNullableString
	// /**  Settings › Run Targets id the process runs on (over SSH); `None` = this machine. */
	target OptionalNullableString
	// /**
	// 	 *  The test framework a test configuration runs when detection recognised one that the
	// 	 *  command line doesn't name (a `package.json` script running `playwright test`): picks the
	// 	 *  test output parser and how a single test is selected.
	// 	 */
	test_runner OptionalNullableString
	// /**  Jest / Vitest "Watch for changes": the run stays alive and reruns the tests after each edit. */
	watch OptionalBool
	// /**
	// 	 *  The plugin executor a launch goes through ("Run with <title>"): the plugin's id. Set
	// 	 *  on the launched copy, not saved; the plugin's executor-bound Java agent loads only then.
	// 	 */
	executor OptionalNullableString
}

// /**  RunExited data exchanged with the IDE. */
pub struct RunExited {
pub:
	id     string
	config string
	status NullableF64
	killed bool
}

pub type RunExtras = RunExtrasSerialize | RunExtrasDeserialize

pub struct RunExtrasDeserialize {
pub:
	// /**
	// 	 *  Owning module, independent of the working directory; also supplies a JVM application's classpath.
	// 	 *  Empty means the project root.
	// 	 */
	field_module OptionalNullableString
	// /**  Values of the configuration type's own form fields (the command line derives from them). */
	params OptionalMapString
	// /**  Folder in the Run/Debug Configurations tree. */
	folder OptionalNullableString
	// /**  Stored in the workspace (`.openidea/run.local.toml`, not shared) instead of `run.toml`. */
	local OptionalBool
	// /**  Off: the process gets only the configured variables. */
	include_system_env OptionalBool
	// /**  `.env` files (relative to the project root) loaded before `env`, in order. */
	env_files OptionalArrayString
	// /**  "Redirect input from": the process reads this file as stdin. */
	stdin_file OptionalNullableString
	// /**  "Save console output to file" (overwritten on each run). */
	output_file   OptionalNullableString
	before_launch OptionalArrayBeforeLaunchTask
	// /**  Before launch build for JVM launches; unset keeps the project's default (incremental). */
	build_policy OptionalNullableBuildPolicy
	// /**  Compound configurations: ids of the configurations started together. */
	compound       OptionalArrayString
	show_on_stdout OptionalBool
	show_on_stderr OptionalBool
	// /**  Overrides Settings › Run › "Show the Run tool window when a process starts". */
	open_tool_window  OptionalNullableBool
	focus_tool_window OptionalBool
	// /**
	// 	 *  "Emulate terminal in output console": the process runs on a pseudo-terminal
	// 	 *  (colours, line editing, full-screen programs); the console renders it as a terminal.
	// 	 */
	emulate_terminal OptionalBool
	// /**
	// 	 *  Shell command line run on Stop before the process is signalled (e.g. `docker stop <name>`),
	// 	 *  with the run's working directory and environment.
	// 	 */
	stop_command OptionalNullableString
	// /**  Settings › Run Targets id the process runs on (over SSH); `None` = this machine. */
	target OptionalNullableString
	// /**
	// 	 *  The test framework a test configuration runs when detection recognised one that the
	// 	 *  command line doesn't name (a `package.json` script running `playwright test`): picks the
	// 	 *  test output parser and how a single test is selected.
	// 	 */
	test_runner OptionalNullableString
	// /**  Jest / Vitest "Watch for changes": the run stays alive and reruns the tests after each edit. */
	watch OptionalBool
	// /**
	// 	 *  The plugin executor a launch goes through ("Run with <title>"): the plugin's id. Set
	// 	 *  on the launched copy, not saved; the plugin's executor-bound Java agent loads only then.
	// 	 */
	executor OptionalNullableString
}

pub struct RunExtrasSerialize {
pub:
	// /**
	// 	 *  Owning module, independent of the working directory; also supplies a JVM application's classpath.
	// 	 *  Empty means the project root.
	// 	 */
	field_module OptionalNullableString
	// /**  Values of the configuration type's own form fields (the command line derives from them). */
	params OptionalMapString
	// /**  Folder in the Run/Debug Configurations tree. */
	folder OptionalNullableString
	// /**  Stored in the workspace (`.openidea/run.local.toml`, not shared) instead of `run.toml`. */
	local OptionalBool
	// /**  Off: the process gets only the configured variables. */
	include_system_env OptionalBool
	// /**  `.env` files (relative to the project root) loaded before `env`, in order. */
	env_files OptionalArrayString
	// /**  "Redirect input from": the process reads this file as stdin. */
	stdin_file OptionalNullableString
	// /**  "Save console output to file" (overwritten on each run). */
	output_file   OptionalNullableString
	before_launch OptionalArrayBeforeLaunchTask
	// /**  Before launch build for JVM launches; unset keeps the project's default (incremental). */
	build_policy OptionalNullableBuildPolicy
	// /**  Compound configurations: ids of the configurations started together. */
	compound       OptionalArrayString
	show_on_stdout OptionalBool
	show_on_stderr OptionalBool
	// /**  Overrides Settings › Run › "Show the Run tool window when a process starts". */
	open_tool_window  OptionalNullableBool
	focus_tool_window OptionalBool
	// /**
	// 	 *  "Emulate terminal in output console": the process runs on a pseudo-terminal
	// 	 *  (colours, line editing, full-screen programs); the console renders it as a terminal.
	// 	 */
	emulate_terminal OptionalBool
	// /**
	// 	 *  Shell command line run on Stop before the process is signalled (e.g. `docker stop <name>`),
	// 	 *  with the run's working directory and environment.
	// 	 */
	stop_command OptionalNullableString
	// /**  Settings › Run Targets id the process runs on (over SSH); `None` = this machine. */
	target OptionalNullableString
	// /**
	// 	 *  The test framework a test configuration runs when detection recognised one that the
	// 	 *  command line doesn't name (a `package.json` script running `playwright test`): picks the
	// 	 *  test output parser and how a single test is selected.
	// 	 */
	test_runner OptionalNullableString
	// /**  Jest / Vitest "Watch for changes": the run stays alive and reruns the tests after each edit. */
	watch OptionalBool
	// /**
	// 	 *  The plugin executor a launch goes through ("Run with <title>"): the plugin's id. Set
	// 	 *  on the launched copy, not saved; the plugin's executor-bound Java agent loads only then.
	// 	 */
	executor OptionalNullableString
}

// /**  A process started from a run configuration. */
pub type RunId = f64

// /**  What an import found: configurations to add and entries left out, with the reason. */
pub type RunImport = RunImportSerialize | RunImportDeserialize

// /**  Project files run configurations can be imported from. */
pub enum RunImportSource {
	vscode
	jetbrains
}

// /**  What an import found: configurations to add and entries left out, with the reason. */
pub struct RunImportDeserialize {
pub:
	source RunImportSource
	// /**  The file read, relative to the project root. */
	file     string
	imported []ImportedRunConfigDeserialize
	skipped  []SkippedRunConfig
}

// /**  What an import found: configurations to add and entries left out, with the reason. */
pub struct RunImportSerialize {
pub:
	source RunImportSource
	// /**  The file read, relative to the project root. */
	file     string
	imported []ImportedRunConfigSerialize
	skipped  []SkippedRunConfig
}

pub struct RunInfo {
pub:
	id        RunId
	config_id string
	name      string
	pid       NullableF64
	running   bool
	// /**  Runs on a pseudo-terminal: output is raw terminal data, input goes in keystroke by keystroke. */
	pty bool
}

// /**  Run/Debug configuration behaviour. */
pub struct RunSettings {
pub:
	// /**  Target for configurations without an explicit target. Empty = local. */
	default_target OptionalString
	confirm_rerun  OptionalBool
	// /**  Ask before closing a Run tab whose process is still running. */
	confirm_terminate OptionalBool
	show_on_start     OptionalBool
	// /**  New Run/Debug tabs start pinned: a later run doesn't take their place once finished. */
	pin_tabs OptionalBool
	// /**  Grace period between interrupt and kill when stopping a process. */
	termination_timeout_ms OptionalF64
}

// /**
//  *  Build, Execution, Deployment › Run Targets: run configurations on another machine
//  *  or in a container.
//  */
pub struct RunTarget {
pub:
	kind OptionalRunTargetKind
	id   OptionalString
	name OptionalString
	// /**  [`SshConfiguration::id`] (SSH). */
	ssh_config OptionalString
	// /**  Remote folder the project is synchronised to and run from (SSH). */
	project_root OptionalString
	// /**  Upload changed project files before each run (SSH). */
	sync_before_run OptionalBool
	// /**  Interpreters on the target; empty = the one on the remote `PATH`. */
	python OptionalString
	node   OptionalString
	java   OptionalString
	// /**
	// 	 *  Id of a Docker connection of the Services tool window (Docker, Compose);
	// 	 *  empty = the CLI's own daemon.
	// 	 */
	docker_connection OptionalString
	// /**  Image to run (Docker). */
	image OptionalString
	// /**  Compose files, relative to the project; empty = the project's default one (Compose). */
	compose_files OptionalArrayString
	// /**  Service to run (Compose). */
	service OptionalString
	// /**
	// 	 *  Where the project is in the container; empty = `/workspaces/<folder>` (Docker),
	// 	 *  the service's bind mount of the project (Compose).
	// 	 */
	container_root OptionalString
	// /**  Published ports, as `docker run --publish` takes them (`8000:8000`). */
	ports OptionalArrayString
	// /**  More options for `docker run` / `docker compose run`, shell-like quoted. */
	run_options OptionalString
	// /**  Run as the image's user instead of the project folder's owner (Linux). */
	image_user OptionalBool
}

// /**  Where a run target runs configurations. */
pub enum RunTargetKind {
	ssh
	docker
	compose
}

pub struct RustSettings {
pub:
	// /**  Directory holding `cargo` / `rustc`; empty = `PATH` / rustup default. */
	toolchain OptionalString
	// /**  Standard library sources (`RUST_SRC_PATH`); empty = from the toolchain. */
	stdlib OptionalString
	// /**  Run the external linter on save (rust-analyzer `checkOnSave`). */
	check_on_save OptionalBool
	// /**  `check` | `clippy` (rust-analyzer `check.command`). */
	check_command OptionalString
	// /**  Extra arguments for rustfmt (rust-analyzer `rustfmt.extraArgs`), space-separated. */
	rustfmt_args OptionalString
}

pub struct SbtBuild {
pub:
	// /**  Folder of `build.sbt`, relative to the project root (`""` for the root itself). */
	dir string
	// /**  The launcher: a `sbt` / `sbtx` script in the build folder, else `sbt` on `PATH`. */
	command string
	// /**  `sbt.version` of `project/build.properties`. */
	version NullableString
	// /**  The root project first, then the declared projects in source order. */
	projects []SbtProject
}

pub struct SbtProject {
pub:
	// /**  The project id tasks are scoped with (`core/compile`). */
	id string
	// /**  Base folder relative to the build folder (`""` for the build's own). */
	dir string
	// /**  The build's root project: its tasks run unscoped (and aggregate when sbt does). */
	root bool
}

// /**  Progress of `scaffold_create`. */
pub type ScaffoldEvent = ScaffoldEventStep | ScaffoldEventLine

pub struct Scope {
pub:
	name                string
	variables_reference f64
	expensive           bool
}

// /**  The files of a custom scope (`file:src//*.ts`), for the Project view's scope panes. */
pub struct ScopeFiles {
pub:
	paths []IpcPath
	// /**  More files than `limit` matched; `paths` holds the first ones. */
	truncated bool
}

// /**  One installed interpreter / toolchain. */
pub struct Sdk {
pub:
	// /**
	// 	 *  Executable (`python`, `node`, `pnpm`) or directory (Rust toolchain bin
	// 	 *  dir, GOROOT, TypeScript `lib` dir) that the setting stores.
	// 	 */
	path IpcPath
	// /**  Display name, e.g. `Python 3.12 (.venv)` or `stable-aarch64-apple-darwin`. */
	name    string
	version NullableString
	// /**
	// 	 *  Where it was found: `venv` | `system` | `pyenv` | `conda` | `uv` | `nvm` |
	// 	 *  `rustup` | `bundled` | `workspace` | `path` …
	// 	 */
	source string
	// /**  Environment / toolchain root (virtualenv dir, rustup toolchain dir, GOROOT). */
	home NullableString
	// /**  Rust standard library sources, Go default GOPATH. */
	extra NullableString
}

// /**  What [`detect`] looks for. */
pub enum SdkKind {
	python
	node
	php
	package_manager
	rust
	field_go
	type_script
	jdk
	maven
	ruby
	zig
	dotnet
	flutter
}

// /**
//  *  IDEA's search context: matches anywhere, only in, or outside comments and
//  *  string literals. Files whose language has no syntax tree contain neither.
//  */
pub enum SearchContext {
	any
	in_comments
	in_string_literals
	except_comments
	except_string_literals
	except_comments_and_string_literals
}

pub type SearchEvent = SearchEventFile | SearchEventDone

pub struct SearchQuery {
pub:
	pattern        string
	is_regex       bool
	case_sensitive bool
	whole_word     bool
	// /**
	// 	 *  File masks, e.g. `*.kt`, `src/**\/*.ts`; an entry may also be a
	// 	 *  comma-separated list where `!mask` excludes. Empty = all files.
	// 	 */
	include []string
	exclude []string
	scope   SearchScope
	// /**  Stop after this many matches overall (0 = 10 000). */
	max_matches f64
	// /**  Where in the code a match may lie (IDEA's search context filter). */
	context OptionalSearchContext
	// /**
	// 	 *  Also search what `.gitignore` / `.ignore` / `info/exclude` leave out (the caller then
	// 	 *  adds none of the project's exclusions either).
	// 	 */
	include_excluded OptionalBool
	// /**
	// 	 *  Leave out files over [`MAX_CODE_INSIGHT_FILE_BYTES`], as IDEA's TODO and word indexes do:
	// 	 *  a background scan never reads a log or a database dump.
	// 	 */
	skip_large_files OptionalBool
}

pub type SearchScope = SearchScopeProject
	| SearchScopeDirectory
	| SearchScopeFiles
	| SearchScopeFileSet
	| SearchScopePattern

pub struct SearchSummary {
pub:
	files      f64
	matches    f64
	limit_hit  bool
	cancelled  bool
	elapsed_ms f64
}

// /**  Decoded semantic tokens (absolute positions) with the server legend applied. */
pub struct SemanticTokens {
pub:
	// /**  Flattened `[line, col, len, typeIdx, modifierBits]` quintuples (absolute). */
	data            []f64
	token_types     []string
	token_modifiers []string
}

// /**  The key that sends a message; the other one starts a new line. */
pub enum SendKey {
	enter
	mod_enter
}

// /**  A running language server instance. */
pub type ServerId = f64

pub struct ServerInfo {
pub:
	id        ServerId
	name      string
	root      IpcPath
	languages []LanguageId
	status    ServerStatus
	// /**  OS process of the running instance (for memory attribution). */
	pid NullableF64
	// /**  What the user sees as the server when another program serves in its place. */
	label OptionalNullableString
}

// /**
//  *  A refactoring checked by the server (Change Signature, Move, Extract Interface): problems to show, the edit when
//  *  none is fatal, and the token that confirms going on despite warnings.
//  */
pub struct ServerRefactored {
pub:
	problems     []RefactoringProblem
	edit         NullableWorkspaceEdit
	confirmation NullableString
}

pub enum ServerStatus {
	starting
	ready
	busy
	crashed
	stopped
	missing
	misconfigured
}

pub struct ServiceLog {
pub:
	program string
	args    []string
	toggles []ServiceLogToggle
}

// /**  A switch above the log; when on, `args` are appended and the program restarts. */
pub struct ServiceLogToggle {
pub:
	id    string
	label string
	args  []string
}

pub type ServicePane = ServicePaneMessage | ServicePaneText | ServicePaneLog

// /**  A tab of the Services pane of a plugin's node (`detail-provider.detail`). */
pub struct ServiceTab {
pub:
	id    string
	label string
	body  ServicePane
}

// /**  Exception filters of one session (see [`DebugManager::exception_filters`]). */
pub struct SessionExceptionFilters {
pub:
	session DebugSessionId
	adapter string
	filters []ExceptionFilter
	// /**  Set when the session takes exception breakpoints on a chosen class. */
	classes NullableExceptionClassSupport
}

// /**  A live session, as listed by [`DebugManager::sessions`]. */
pub struct SessionInfo {
pub:
	id      DebugSessionId
	name    string
	adapter string
	// /**  Set for child sessions started by the adapter (`startDebugging`). */
	parent NullableF64
}

pub type Settings = SettingsSerialize | SettingsDeserialize

pub type SettingsImport = SettingsImportSerialize | SettingsImportDeserialize

pub struct SettingsImportDeserialize {
pub:
	// /**  Effective settings of the calling window after the import. */
	settings SettingsDeserialize
	// /**  IDE state the frontend keeps (written back to its storage). */
	storage map[string]string
}

pub struct SettingsImportSerialize {
pub:
	// /**  Effective settings of the calling window after the import. */
	settings SettingsSerialize
	// /**  IDE state the frontend keeps (written back to its storage). */
	storage map[string]string
}

pub enum SettingsScope {
	global
	project
}

// /**  How the first sync with a repository that already holds settings treats them. */
pub enum SettingsSyncMode {
	merge
	replace_local
	replace_remote
}

pub type SettingsSyncOutcome = SettingsSyncOutcomeSerialize | SettingsSyncOutcomeDeserialize

pub struct SettingsSyncOutcomeDeserialize {
pub:
	result SettingsSyncResult
	// /**  Effective settings of the calling window when the sync changed them. */
	settings NullableSettingsDeserialize
}

pub struct SettingsSyncOutcomeSerialize {
pub:
	result SettingsSyncResult
	// /**  Effective settings of the calling window when the sync changed them. */
	settings NullableSettingsSerialize
}

pub struct SettingsSyncResult {
pub:
	// /**  The repository holds settings this machine never synced with: sync again with a mode. */
	needs_choice bool
	// /**  Settings both sides changed, where this machine's value replaced the repository's. */
	overwritten []string
	// /**  This machine's global settings changed. */
	settings_changed bool
	// /**  Frontend storage categories that changed here: category → all its entries now. */
	storage map[string]map[string]string
	// /**  Plugins other computers have and this one does not: id → name. */
	plugins_elsewhere map[string]string
}

// /**  Settings › Settings Sync: the Git repository the IDE settings sync through, and what syncs. */
pub struct SettingsSyncSettings {
pub:
	// /**
	// 	 *  Clone URL (a secret GitHub Gist's works too, though anyone with its link can read it);
	// 	 *  empty = sync off.
	// 	 */
	repository OptionalString
	// /**  Sync on startup and after the settings change, besides Sync Now. */
	auto       OptionalBool
	appearance OptionalBool
	// /**  Editor settings, color schemes, code style, inspections and spelling. */
	editor  OptionalBool
	keymaps OptionalBool
	// /**  Every other setting that is not machine-specific. */
	other OptionalBool
	// /**  Live, file and postfix templates. */
	templates OptionalBool
	macros    OptionalBool
	// /**  Tool window layouts and view options. */
	ui OptionalBool
	// /**  The list of installed plugins: missing ones are offered, never installed or removed. */
	plugins OptionalBool
}

pub type SettingsWindowInit = SettingsWindowInitSerialize | SettingsWindowInitDeserialize

pub struct SettingsWindowInitDeserialize {
pub:
	launch          NullableLaunchDeserialize
	remote          NullableRemoteSessionDeserialize
	project         NullableProjectInfoDeserialize
	global_settings SettingsDeserialize
	updates         bool
}

pub struct SettingsWindowInitSerialize {
pub:
	launch          NullableLaunchSerialize
	remote          NullableRemoteSessionSerialize
	project         NullableProjectInfoSerialize
	global_settings SettingsSerialize
	updates         bool
}

pub struct SettingsDeserialize {
pub:
	general    OptionalGeneralSettings
	appearance OptionalAppearanceSettingsDeserialize
	editor     OptionalEditorSettingsDeserialize
	keymap     OptionalString
	files      OptionalFileSettings
	// /**
	// 	 *  Per-action keybinding overrides on top of the `keymap` preset: action id →
	// 	 *  bindings (`Meta+Shift+O`, chords space-separated). An empty list unbinds.
	// 	 */
	keymap_overrides OptionalMapArrayString
	// /**
	// 	 *  User keymaps (Keymap › Duplicate…): id → name, parent preset and the
	// 	 *  keymap's own overrides. `keymap` may name one of these ids.
	// 	 */
	custom_keymaps OptionalMapCustomKeymap
	notifications  OptionalNotificationSettings
	// /**  System Settings › HTTP Proxy (global only). */
	proxy OptionalProxySettings
	// /**  Interpreters / toolchains per language (Python, Node.js, Rust, Go, TypeScript). */
	languages OptionalLanguagesSettings
	// /**  Project Structure: source / test / resource / excluded folders (project-relative). */
	project_structure OptionalProjectStructureSettings
	// /**  Version Control (Git, Commit, Confirmation, Issue Navigation). */
	vcs OptionalVcsSettings
	// /**  Build, Execution, Deployment › Compiler (Build tool window). */
	build OptionalBuildSettings
	// /**  Build, Execution, Deployment › Console. */
	console  OptionalConsoleSettings
	debugger OptionalDebuggerSettings
	run      OptionalRunSettings
	// /**  Tools › Terminal. */
	terminal        OptionalTerminalSettings
	actions_on_save OptionalActionsOnSaveSettings
	external_tools  OptionalArrayExternalTool
	// /**  Tools › Diff & Merge › External Diff Tools. */
	external_diff OptionalExternalDiffSettings
	// /**
	// 	 *  Language servers / debug adapters at a user-chosen location, by the
	// 	 *  command the language definition launches (`elixir-ls`, `codelldb`).
	// 	 */
	tools OptionalMapToolSettings
	// /**
	// 	 *  Per language server, by name (`rust-analyzer`): launch and protocol
	// 	 *  options on top of the language definition, or a server defined here.
	// 	 */
	language_servers OptionalMapLanguageServerSettingsDeserialize
	// /**  Languages & Frameworks › JSON Schema Mappings: schemas for JSON and YAML files. */
	json_schemas OptionalArrayJsonSchemaMapping
	// /**  Tools › Download sources: a mirror prefix for the release archives the installer fetches. */
	tool_downloads OptionalToolDownloadSettings
	// /**  Editor › Inspections profiles. */
	inspections OptionalInspectionSettings
	// /**  Editor › Natural Languages › Spelling. */
	spelling OptionalSpellingSettings
	// /**  Tools › SSH Configurations. */
	ssh                OptionalSshSettings
	remote_development OptionalRemoteDevelopmentSettings
	// /**  Build, Execution, Deployment › Deployment. */
	deployment OptionalDeploymentSettings
	// /**  Build, Execution, Deployment › Run Targets. */
	run_targets OptionalArrayRunTarget
	cmake       OptionalCMakeSettingsDeserialize
	// /**  Settings › Agents. */
	agents OptionalAgentSettingsDeserialize
	// /**  Agents › MCP Server (global only). */
	mcp_server OptionalMcpServerSettingsDeserialize
	// /**  Tools › Agents: Command Execution Policy. */
	agent_security OptionalAgentSecuritySettings
	// /**  Appearance & Behavior › Scopes: named file sets other settings refer to. */
	scopes OptionalArrayNamedScope
	// /**  Appearance & Behavior › File Colors. */
	file_colors OptionalFileColorSettings
	// /**  Database › Query Execution, Languages & Frameworks › SQL Resolution Scopes. */
	database OptionalDatabaseSettings
	// /**  Settings › Settings Sync (global only, never synced itself). */
	settings_sync OptionalSettingsSyncSettings
	// /**  Plugin settings (`[contributes.settings]`): plugin id → its values by key. */
	plugins OptionalMapMapJson2Any
}

pub struct SettingsSerialize {
pub:
	general    GeneralSettings
	appearance AppearanceSettingsSerialize
	editor     EditorSettingsSerialize
	keymap     string
	files      FileSettings
	// /**
	// 	 *  Per-action keybinding overrides on top of the `keymap` preset: action id →
	// 	 *  bindings (`Meta+Shift+O`, chords space-separated). An empty list unbinds.
	// 	 */
	keymap_overrides map[string][]string
	// /**
	// 	 *  User keymaps (Keymap › Duplicate…): id → name, parent preset and the
	// 	 *  keymap's own overrides. `keymap` may name one of these ids.
	// 	 */
	custom_keymaps map[string]CustomKeymap
	notifications  NotificationSettings
	// /**  System Settings › HTTP Proxy (global only). */
	proxy ProxySettings
	// /**  Interpreters / toolchains per language (Python, Node.js, Rust, Go, TypeScript). */
	languages LanguagesSettings
	// /**  Project Structure: source / test / resource / excluded folders (project-relative). */
	project_structure ProjectStructureSettings
	// /**  Version Control (Git, Commit, Confirmation, Issue Navigation). */
	vcs VcsSettings
	// /**  Build, Execution, Deployment › Compiler (Build tool window). */
	build BuildSettings
	// /**  Build, Execution, Deployment › Console. */
	console  ConsoleSettings
	debugger DebuggerSettings
	run      RunSettings
	// /**  Tools › Terminal. */
	terminal        TerminalSettings
	actions_on_save ActionsOnSaveSettings
	external_tools  []ExternalTool
	// /**  Tools › Diff & Merge › External Diff Tools. */
	external_diff ExternalDiffSettings
	// /**
	// 	 *  Language servers / debug adapters at a user-chosen location, by the
	// 	 *  command the language definition launches (`elixir-ls`, `codelldb`).
	// 	 */
	tools map[string]ToolSettings
	// /**
	// 	 *  Per language server, by name (`rust-analyzer`): launch and protocol
	// 	 *  options on top of the language definition, or a server defined here.
	// 	 */
	language_servers map[string]LanguageServerSettingsSerialize
	// /**  Languages & Frameworks › JSON Schema Mappings: schemas for JSON and YAML files. */
	json_schemas []JsonSchemaMapping
	// /**  Tools › Download sources: a mirror prefix for the release archives the installer fetches. */
	tool_downloads ToolDownloadSettings
	// /**  Editor › Inspections profiles. */
	inspections InspectionSettings
	// /**  Editor › Natural Languages › Spelling. */
	spelling SpellingSettings
	// /**  Tools › SSH Configurations. */
	ssh                SshSettings
	remote_development RemoteDevelopmentSettings
	// /**  Build, Execution, Deployment › Deployment. */
	deployment DeploymentSettings
	// /**  Build, Execution, Deployment › Run Targets. */
	run_targets []RunTarget
	cmake       CMakeSettingsSerialize
	// /**  Settings › Agents. */
	agents AgentSettingsSerialize
	// /**  Agents › MCP Server (global only). */
	mcp_server McpServerSettingsSerialize
	// /**  Tools › Agents: Command Execution Policy. */
	agent_security AgentSecuritySettings
	// /**  Appearance & Behavior › Scopes: named file sets other settings refer to. */
	scopes []NamedScope
	// /**  Appearance & Behavior › File Colors. */
	file_colors FileColorSettings
	// /**  Database › Query Execution, Languages & Frameworks › SQL Resolution Scopes. */
	database DatabaseSettings
	// /**  Settings › Settings Sync (global only, never synced itself). */
	settings_sync SettingsSyncSettings
	// /**  Plugin settings (`[contributes.settings]`): plugin id → its values by key. */
	plugins map[string]map[string]json2.Any
}

pub enum Severity {
	error
	warning
	info
	hint
}

pub struct ShelfDiffFile {
pub:
	path   string
	patch  string
	before NullableString
	after  NullableString
}

// /**  Version Control › Shelf. */
pub struct ShelfSettings {
pub:
	// /**  Initial state of Unshelve's "Remove successfully applied files from the shelf". */
	remove_applied OptionalBool
}

// /**  A change list on the shelf. */
pub struct ShelvedChangeList {
pub:
	// /**  Folder name under the shelf directory. */
	id      string
	name    string
	time_ms NullableF64
	// /**  Branch checked out when the changes were shelved. */
	branch NullableString
	// /**  Path base of the patch: the owning repository or a common directory for multiple repositories. */
	repo OptionalNullableString
	// /**  Paths relative to the patch base. */
	files []ChangedFile
}

pub struct Signature {
pub:
	label         string
	documentation NullableMarkup
	// /**  UTF-16 ranges of each parameter within `label`. */
	parameters []SignatureParametersItem
}

// /**  A declared exception (`throws`), with the server's handle of its type. */
pub struct SignatureException {
pub:
	field_type             string
	type_handle_identifier string
}

pub struct SignatureHelp {
pub:
	signatures       []Signature
	active_signature f64
	active_parameter f64
}

// /**
//  *  A parameter in Change Signature: its type, name, the value passed at existing calls when it is
//  *  added, and its index in the current signature (-1 for an added one).
//  */
pub struct SignatureParameter {
pub:
	field_type     string
	name           string
	default_value  string
	original_index f64
}

// /**
//  *  Where the sizes of instances came from.
//  *
//  *  Class objects (mirrors) are approximate in every case: HotSpot leaves the fields it injects
//  *  into `java.lang.Class` out of the dump, so their layout size is short by a fixed amount per
//  *  mirror. With a histogram that amount is fitted to its `java.lang.Class` row; otherwise (or when
//  *  the fit is rejected) it comes from a table measured per JDK and reference size, within a few
//  *  bytes per mirror, or is 32 when the JDK is unknown.
//  */
pub enum SizeSource {
	jvm
	address_gaps
	layout
}

pub struct SkillScanWarning {
pub:
	kind    SkillScanWarningKind
	file    string
	message string
}

pub enum SkillScanWarningKind {
	hidden_unicode
	out_of_root_symlink
	executable_script
	allowed_tools_shell
}

pub type SkipReason = SkipReasonNameTaken
	| SkipReasonSameAs
	| SkipReasonUnsupportedType
	| SkipReasonUnsupportedRequest
	| SkipReasonUnsupportedAttach
	| SkipReasonVariable
	| SkipReasonNothingToRun
	| SkipReasonPathVariable
	| SkipReasonSeveralModules
	| SkipReasonMissingFile
	| SkipReasonInvalidFile
	| SkipReasonMissingMember
	| SkipReasonInvalid

pub struct SkippedRunConfig {
pub:
	name   string
	reason SkipReason
}

// /**  Editor › General › Smart Keys. */
pub struct SmartKeysSettings {
pub:
	// /**  Home moves caret to first non-whitespace character. */
	smart_home OptionalBool
	// /**  Use "CamelHumps" words. */
	camel_humps        OptionalBool
	pair_brackets      OptionalBool
	pair_quotes        OptionalBool
	surround_selection OptionalBool
	tab_out_of_pair    OptionalBool
	// /**  A `;` typed before the closing `)` of a statement goes to the end of the statement. */
	semicolon_at_statement_end OptionalBool
	// /**  Simultaneous `<tag></tag>` editing: renaming a tag renames its matching tag. */
	simultaneous_tag_editing OptionalBool
	// /**  Reformat on paste: `none` | `indentBlock` | `indentEachLine`. */
	reformat_on_paste OptionalString
	// /**  Advanced Settings: Copy/Cut without a selection copies the whole caret lines. */
	copy_line_when_no_selection OptionalBool
	// /**  Advanced Settings: Copy selects the lines copied without a selection. */
	select_copied_line OptionalBool
	// /**  Advanced Settings: linewise paste `above` the caret | `caret` | `trim` at mid-line. */
	line_paste_mode OptionalString
	escape_on_paste OptionalBool
	smart_indent    OptionalBool
	// /**  Enter › Insert documentation comment stub: Enter after `/**` closes the comment. */
	insert_doc_stub OptionalBool
	// /**  Backspace › Unindent: `autoindent` (proper indent position) | `nearest` indent position | `none`. */
	backspace_unindent OptionalString
}

pub struct SourceFolder {
pub:
	// /**  Project-relative, `/`-separated; `""` = the project root. */
	path string
	kind RootKind
	// /**
	// 	 *  Build file the root was detected from (`"pom.xml"`, `"app/build.gradle.kts"`);
	// 	 *  `None` for a folder the user marked.
	// 	 */
	detected_from NullableString
}

// /**
//  *  The Typo inspection's options (IDEA's "Process code / literals / comments");
//  *  plain text and Markdown are always checked.
//  */
pub struct SpellScope {
pub:
	code     OptionalBool
	literals OptionalBool
	comments OptionalBool
}

// /**  Editor › Natural Languages › Spelling. */
pub struct SpellingSettings {
pub:
	// /**  Application-level dictionary: accepted words (IDE settings). */
	ide_words OptionalArrayString
	// /**  Project-level dictionary: accepted words (project settings). */
	project_words OptionalArrayString
	// /**  Custom dictionaries: plain word lists or Hunspell `.dic` files. */
	custom_dictionaries OptionalArrayString
	// /**
	// 	 *  Where "Save '…' to dictionary" writes: `project`, `application`, or a
	// 	 *  `spelling.customDictionaries` entry verbatim; empty (the default) is
	// 	 *  project when one is open, application otherwise.
	// 	 */
	default_dictionary OptionalNullableString
}

// /**  One row of SQL Resolution Scopes. */
pub struct SqlResolutionScope {
pub:
	// /**  Project-relative file or folder, `/`-separated; empty for the whole project. */
	path OptionalString
	// /**  Data source id. */
	data_source OptionalString
	// /**  Schema unqualified names resolve in; empty for the data source's default. */
	schema OptionalString
}

pub struct SqlStatement {
pub:
	// /**
	// 	 *  UTF-16 offsets of the statement text (whitespace trimmed, `;` excluded except
	// 	 *  after an Oracle PL/SQL block, whose `END;` needs it).
	// 	 */
	from f64
	to   f64
	text string
}

// /**  How an SSH connection authenticates. */
pub enum SshAuth {
	password
	key_pair
	open_ssh
}

// /**  A named SSH host, shared by terminals, deployment, run targets and data sources. */
pub struct SshConfiguration {
pub:
	id   OptionalString
	name OptionalString
	// /**  Host name, or a `Host` alias of `~/.ssh/config` with [`SshAuth::OpenSsh`]. */
	host OptionalString
	port OptionalNullableF64
	user OptionalString
	auth OptionalSshAuth
	// /**  Private key for [`SshAuth::KeyPair`]; `~/` is the home directory. */
	key_file OptionalString
	// /**  Keep the password / key passphrase in the saved passwords. */
	save_secret OptionalBool
}

// /**  Tools › SSH Configurations. */
pub struct SshSettings {
pub:
	configs OptionalArraySshConfiguration
}

pub struct SshSigningKey {
pub:
	// /**  The `user.signingkey` value: a public key file path, or `key::` and the key itself. */
	key     string
	comment NullableString
	// /**  ssh-agent holds this key, so signing with it needs no passphrase prompt. */
	in_agent bool
}

pub type StackFrame = StackFrameSerialize | StackFrameDeserialize

pub struct StackFrameDeserialize {
pub:
	id     f64
	name   string
	path   NullableString
	line   f64
	column f64
	// /**  `subtle` frames (library/generated) are collapsed in the UI. */
	presentation_hint NullableString
	// /**  The frame's program counter, for [`DebugManager::disassemble`] (DAP `instructionPointerReference`). */
	instruction_pointer_reference OptionalNullableString
}

pub struct StackFrameSerialize {
pub:
	id     f64
	name   string
	path   NullableString
	line   f64
	column f64
	// /**  `subtle` frames (library/generated) are collapsed in the UI. */
	presentation_hint NullableString
	// /**  The frame's program counter, for [`DebugManager::disassemble`] (DAP `instructionPointerReference`). */
	instruction_pointer_reference OptionalNullableString
}

pub struct StagedText {
pub:
	text string
	// /**  Identifies the index entry, including its mode, when this text was read. */
	version string
}

pub struct StagedTextEdit {
pub:
	path    IpcPath
	version string
	text    string
}

pub struct StagingLineHunk {
pub:
	kind        HunkKind
	start       f64
	lines       f64
	head_start  f64
	head_lines  f64
	head_text   string
	index_start f64
	index_lines f64
	index_text  string
	staged      bool
	unstaged    bool
}

pub struct StagingLineHunks {
pub:
	index_version string
	hunks         []StagingLineHunk
}

pub struct StagingPatchEntry {
pub:
	path         IpcPath
	renamed_from NullableString
	side         StagingPatchSide
}

pub enum StagingPatchSide {
	staged
	unstaged
	both
}

pub struct StartupMetrics {
pub:
	// /**
	// 	 *  Process start → `main`: exec, code-signature scan (seconds for a freshly
	// 	 *  linked debug binary on macOS) and dynamic loading; `null` when unknown.
	// 	 */
	process_to_main_ms NullableF64
	// /**  Process start → backend set-up (Tauri / WebView boot); `null` when unknown. */
	process_to_setup_ms NullableF64
	// /**  Backend set-up (`AppState::new`). */
	setup_ms NullableF64
	// /**  Process start → first IPC call from the UI. */
	first_ipc_ms NullableF64
}

pub type Stash = StashSerialize | StashDeserialize

// /**  Applying or popping a stash can leave the working tree with conflicts. */
pub type StashApplyOutcome = StashApplyOutcomeDone | StashApplyOutcomeConflicts

pub struct StashApplyResult {
pub:
	// /**  The entry's position when the operation started. */
	index   f64
	outcome StashApplyOutcome
}

pub enum StashDiffTarget {
	local
	parent
}

pub struct StashDeserialize {
pub:
	index   f64
	message string
	time_ms NullableF64
	// /**  The stash commit; its changes are those against `base`. */
	id string
	// /**  The commit the stash was made on (the stash commit's first parent). */
	base NullableString
	// /**  The stash's third parent, when untracked files were included. */
	untracked OptionalNullableString
}

pub struct StashSerialize {
pub:
	index   f64
	message string
	time_ms NullableF64
	// /**  The stash commit; its changes are those against `base`. */
	id string
	// /**  The commit the stash was made on (the stash commit's first parent). */
	base NullableString
	// /**  The stash's third parent, when untracked files were included. */
	untracked OptionalNullableString
}

// /**  A plugin's status bar item. */
pub type StatusItem = StatusItemSerialize | StatusItemDeserialize

// /**  A plugin's status bar item. */
pub struct StatusItemDeserialize {
pub:
	text    string
	tooltip NullableString
	// /**  One of the plugin's commands, run on click. */
	command NullableString
	// /**  Opened on click instead of running `command` when not empty (API 1.14). */
	menu OptionalArrayStatusMenuEntry
}

// /**  A plugin's status bar item. */
pub struct StatusItemSerialize {
pub:
	text    string
	tooltip NullableString
	// /**  One of the plugin's commands, run on click. */
	command NullableString
	// /**  Opened on click instead of running `command` when not empty (API 1.14). */
	menu OptionalArrayStatusMenuEntry
}

// /**  An entry of a plugin status bar item's menu (API 1.14, `ui.set-status-item-menu`). */
pub type StatusMenuEntry = StatusMenuEntryAction | StatusMenuEntrySeparator | StatusMenuEntryHeader

// /**  A call on the current line that Smart Step Into can enter (`stepInTargets`). */
pub struct StepInTarget {
pub:
	id    f64
	label string
	// /**  0-based, when the adapter reports where the call is. */
	line       NullableF64
	column     NullableF64
	end_column NullableF64
}

pub enum StepKind {
	over
	into
	out
}

pub struct StepSource {
pub:
	path IpcPath
	text string
	// /**  A Gherkin `.feature` file; otherwise a script defining steps. */
	feature bool
}

pub type StreamChainInfo = StreamChainInfoSerialize | StreamChainInfoDeserialize

pub struct StreamChainInfoDeserialize {
pub:
	// /**  The `chain_index` [`debug_stream_trace`] takes for the same frame. */
	index f64
	range Range
	text  string
	// /**
	// 	 *  Intermediate operations in call order, modifiers included. Empty, like `terminal`, for a
	// 	 *  chain the search rejected.
	// 	 */
	steps     []string
	terminal  string
	available bool
	// /**  Set exactly when `available` is false. */
	reason OptionalNullableChainUnavailable
}

pub struct StreamChainInfoSerialize {
pub:
	// /**  The `chain_index` [`debug_stream_trace`] takes for the same frame. */
	index f64
	range Range
	text  string
	// /**
	// 	 *  Intermediate operations in call order, modifiers included. Empty, like `terminal`, for a
	// 	 *  chain the search rejected.
	// 	 */
	steps     []string
	terminal  string
	available bool
	// /**  Set exactly when `available` is false. */
	reason OptionalNullableChainUnavailable
}

pub type StreamTraceResult = StreamTraceResultSerialize | StreamTraceResultDeserialize

pub type StreamTraceResultDeserialize = StreamTraceResultDeserializeReady
	| StreamTraceResultDeserializeUnavailable
	| StreamTraceResultDeserializeFailed
	| StreamTraceResultDeserializeCancelled

pub type StreamTraceResultSerialize = StreamTraceResultSerializeReady
	| StreamTraceResultSerializeUnavailable
	| StreamTraceResultSerializeFailed
	| StreamTraceResultSerializeCancelled

pub type StructuralEvent = StructuralEventFile | StructuralEventDone

// /**  All matches in one file; streamed as files complete. */
pub struct StructuralFile {
pub:
	path     IpcPath
	rel_path string
	matches  []StructuralMatch
}

pub struct StructuralLanguage {
pub:
	id   LanguageId
	name string
}

pub struct StructuralMatch {
pub:
	range Range
	// /**  The matched code (capped). */
	text string
	// /**  The first line of the match, for result rows. */
	line_text   string
	replacement NullableString
}

pub struct StructuralQuery {
pub:
	pattern string
	// /**  Only files of this language are searched. */
	language LanguageId
	// /**  Replacement template; matches then carry their replacement text. */
	replacement NullableString
	// /**  Stop after this many matches (0 = 5 000). */
	max_matches f64
}

// /**  Structural ranges around a position (selection, move / complete statement). */
pub struct StructuralRanges {
pub:
	// /**  Extend Selection chain, innermost first (shrink = walk it backwards). */
	selection []Range
	// /**  Innermost statement (child of a block / statement list) at the position. */
	statement      NullableSyntaxNode
	prev_statement NullableSyntaxNode
	next_statement NullableSyntaxNode
	// /**  The block / statement list containing `statement`. */
	block NullableSyntaxNode
	// /**  Innermost declaration that is a direct member of a class body or of the file. */
	declaration      NullableSyntaxNode
	prev_declaration NullableSyntaxNode
	next_declaration NullableSyntaxNode
}

pub struct StructuralSummary {
pub:
	files      f64
	matches    f64
	limit_hit  bool
	cancelled  bool
	elapsed_ms f64
}

// /**  What the structure service can do for a language. */
pub struct StructureSupport {
pub:
	// /**  A tree-sitter grammar is bundled: every query but `locals` works. */
	tree bool
	// /**  A `locals.scm` query is bundled. */
	locals bool
}

// /**  A declaration of the document and its counterpart in the other file. */
pub struct StubLink {
pub:
	// /**  Qualified name, `Class.method`. */
	name string
	// /**  The declaration's identifier in the document. */
	range Range
	// /**  The declaration's whole extent in the document. */
	extent Range
	// /**  The counterpart's identifier in `PythonStubLinks::counterpart`. */
	target Range
}

pub enum SubmoduleRollbackSource {
	head
	index
}

pub enum SymbolFilter {
	all
	types
}

// /**  Symbol kinds, a stable subset of LSP `SymbolKind`. */
pub enum SymbolKind {
	file
	field_module
	namespace
	package
	class
	field_interface
	field_struct
	field_enum
	enum_member
	trait
	function
	method
	constructor
	field
	property
	variable
	constant
	type_parameter
	type_alias
	macro
	event
	operator
	key
	widget
	unknown
}

pub struct SymbolMatch {
pub:
	name      string
	kind      SymbolKind
	container NullableString
	path      IpcPath
	rel_path  string
	range     Range
	score     f64
	// /**  Matched char indices within `name`. */
	indices []f64
}

pub enum SyncAction {
	upload
	download
	delete_remote
	delete_local
}

// /**  One file of Sync with Deployed. */
pub struct SyncEntry {
pub:
	// /**  Project-relative, `/`-separated. */
	path        string
	remote_path string
	local       NullableFileStamp
	remote      NullableFileStamp
	status      SyncStatus
}

pub struct SyncProgress {
pub:
	message string
	// /**  0..1, or `None` when indeterminate. */
	fraction NullableF64
}

pub enum SyncStatus {
	local_only
	remote_only
	local_newer
	remote_newer
	different
	same
}

pub struct SyncStep {
pub:
	// /**  Project-relative, `/`-separated. */
	path   string
	action SyncAction
}

// /**  Counters for diagnostics (`app_metrics`). */
pub struct SyntaxCacheStats {
pub:
	// /**  Documents tracked (open and observed). */
	documents f64
	// /**  Documents with a cached tree. */
	trees f64
	// /**  Total text size of the documents with a cached tree. */
	tree_text_bytes f64
	// /**  Queries answered from an up-to-date tree. */
	hits f64
	// /**  Queries that re-parsed incrementally from an edited tree. */
	incremental_parses f64
	// /**  Queries that parsed from scratch. */
	full_parses f64
}

pub struct SyntaxError {
pub:
	kind  SyntaxErrorKind
	range Range
	// /**  For `missing`: the expected node kind or token text, e.g. `;`, `)`, `identifier`. */
	expected NullableString
	// /**  Short human message: ``missing `;` ``, ``unexpected `foo` ``. */
	message string
}

pub enum SyntaxErrorKind {
	unexpected
	missing
}

pub struct SyntaxErrors {
pub:
	// /**  In document order. */
	errors []SyntaxError
	// /**  More errors exist than were returned (see `MAX_SYNTAX_ERRORS`). */
	truncated bool
}

// /**  Highlight classes sent to the UI, which maps each onto a Lezer tag. */
pub enum SyntaxHighlightKind {
	keyword
	field_string
	string_special
	escape
	regexp
	atom
	number
	constant
	comment
	doc_comment
	function
	function_call
	builtin
	field_type
	namespace
	variable
	self_variable
	property
	attribute
	macro
	label
	tag
	operator
	punctuation
	parameter
	command
}

// /**  Highlighted ranges of a whole document, packed like LSP semantic tokens. */
pub struct SyntaxHighlights {
pub:
	// /**  Legend: `data` kind `i` is `kinds[i]`. */
	kinds []SyntaxHighlightKind
	// /**  `[from, to, kind]` triples: sorted, non-overlapping UTF-16 offsets. */
	data []f64
}

// /**  One tree-sitter node. */
pub struct SyntaxNode {
pub:
	// /**  Grammar node kind, e.g. `method_invocation`, `identifier`, `;`. */
	kind  string
	range Range
	// /**  Field name of this node in its parent (`name`, `body`, `condition`…). */
	field NullableString
	// /**  Named node (anonymous tokens such as `;` or `(` are not named). */
	named bool
	// /**  The node is an `ERROR` node. */
	error bool
	// /**  The parser inserted the node to recover (e.g. a missing `;`); its range is empty. */
	missing bool
	// /**  The node or a descendant is an error / missing node. */
	has_error bool
}

// /**  A sortable table's order: the column and the direction. */
pub struct TableSort {
pub:
	column     f64
	descending bool
}

// /**  A long-running background task shown in the status bar. */
pub type TaskId = f64

// /**  Snapshot and live binding returned when reattaching to an existing session. */
pub struct TerminalAttach {
pub:
	session  TerminalSessionInfo
	buffered string
}

// /**  TerminalExited data exchanged with the IDE. */
pub struct TerminalExited {
pub:
	id     string
	key    string
	status NullableF64
	closed bool
}

// /**  An integrated terminal session. */
pub type TerminalId = f64

pub struct TerminalInfo {
pub:
	id    TerminalId
	title string
	pid   NullableF64
}

pub struct TerminalOptions {
pub:
	cwd IpcPath
	// /**  Defaults to the user's login shell (passwd entry, then `$SHELL`; PowerShell or `COMSPEC` on Windows). */
	shell NullableString
	args  []string
	env   map[string]string
	cols  f64
	rows  f64
	// /**  Make zsh / bash / fish report their working directory (OSC 7) at every prompt. */
	shell_integration OptionalBool
}

// /**  Live terminal session state for reattaching across window reconnects. */
pub struct TerminalSessionInfo {
pub:
	id              TerminalId
	title           string
	pid             NullableF64
	cwd             string
	app_title       NullableString
	command_running bool
}

// /**  Tools › Terminal. */
pub struct TerminalSettings {
pub:
	// /**  Empty = project root; relative paths resolve against it. */
	start_directory OptionalString
	env             OptionalMapString
	// /**  Shell command line; empty = the login shell. */
	shell_path OptionalString
	tab_name   OptionalString
	// /**
	// 	 *  Title a program sets (OSC 0/2) as the tab's name: `running` (while a command runs),
	// 	 *  `always`, or `off`.
	// 	 */
	app_title_as_tab_name OptionalString
	audible_bell          OptionalBool
	close_on_exit         OptionalBool
	mouse_reporting       OptionalBool
	copy_on_selection     OptionalBool
	paste_on_middle_click OptionalBool
	// /**  Right-click pastes instead of opening the context menu (Ctrl or Shift + right-click still opens it). */
	right_click_paste      OptionalBool
	override_ide_shortcuts OptionalBool
	shell_integration      OptionalBool
	highlight_hyperlinks   OptionalBool
	highlight_selection    OptionalBool
	// /**  Highlights typed commands the IDE recognises; Run Highlighted Command runs them with it. */
	run_commands_using_ide OptionalBool
	option_as_meta         OptionalBool
	// /**  Escape moves focus to the editor instead of reaching the shell. */
	escape_to_editor OptionalBool
	// /**  `block` | `underline` | `bar`. */
	cursor_shape OptionalString
	cursor_blink OptionalBool
	// /**  Cap PTY→xterm paint rate: `unlimited` | `60` | `30` | `15` | `10`. */
	max_fps         OptionalString
	use_editor_font OptionalBool
	font_family     OptionalString
	font_size       OptionalNullableF64
	// /**  Multiple of the cell height. */
	line_height OptionalNullableF64
	// /**  Font tried for glyphs the main font lacks; empty = none. */
	fallback_font_family OptionalString
	// /**  Multiple of the cell width. */
	column_width OptionalNullableF64
}

pub type TerminalView = TerminalViewValue | TerminalViewVoid | TerminalViewThrew

pub struct TestCaseReport {
pub:
	// /**  Fully qualified class (`com.acme.OrderTest`, nested: `com.acme.OrderTest$Nested`). */
	class_name string
	// /**  Method name without `()`. */
	name        string
	status      TestCaseStatus
	duration_ms NullableF64
	// /**  Failure / error / skip message. */
	message NullableString
	// /**  Failure / error stack trace. */
	output NullableString
	// /**  What the test printed (`<system-out>`, `<system-err>`). */
	stdout NullableString
}

pub enum TestCaseStatus {
	passed
	failed
	skipped
}

// /**  Incremental test tree data. */
pub struct TestFailed {
pub:
	id          string
	duration_ms NullableF64
	message     string
	expected    NullableString
	actual      NullableString
	location    NullablePluginLocation
}

// /**  Incremental test tree data. */
pub struct TestOutput {
pub:
	id   string
	text string
}

// /**  Incremental test tree data. */
pub struct TestPassed {
pub:
	id          string
	duration_ms NullableF64
}

// /**  Incremental test tree data. */
pub struct TestSkipped {
pub:
	id     string
	reason NullableString
}

// /**  Incremental test tree data. */
pub struct TestStart {
pub:
	id       string
	parent   NullableString
	name     string
	location NullablePluginLocation
}

// /**  Editor › Color Scheme override of one text attribute. */
pub type TextAttributesOverride = TextAttributesOverrideSerialize
	| TextAttributesOverrideDeserialize

// /**  Editor › Color Scheme override of one text attribute. */
pub struct TextAttributesOverrideDeserialize {
pub:
	foreground OptionalNullableString
	background OptionalNullableString
	bold       OptionalNullableBool
	italic     OptionalNullableBool
	// /**  `underline` | `wave` | `strikeout` | `none`. */
	effect       OptionalNullableString
	effect_color OptionalNullableString
	// /**  IDEA's `ERROR_STRIPE_COLOR`: the diff overview-lane marker of a change type. */
	error_stripe_color OptionalNullableString
}

// /**  Editor › Color Scheme override of one text attribute. */
pub struct TextAttributesOverrideSerialize {
pub:
	foreground OptionalNullableString
	background OptionalNullableString
	bold       OptionalNullableBool
	italic     OptionalNullableBool
	// /**  `underline` | `wave` | `strikeout` | `none`. */
	effect       OptionalNullableString
	effect_color OptionalNullableString
	// /**  IDEA's `ERROR_STRIPE_COLOR`: the diff overview-lane marker of a change type. */
	error_stripe_color OptionalNullableString
}

// /**
//  *  Replace the text in `[from, to)` (UTF-16 offsets into the document *before*
//  *  the change set is applied) with `insert`.
//  */
pub struct TextChange {
pub:
	from   f64
	to     f64
	insert string
}

// /**  An edit expressed in line/column coordinates (LSP `TextEdit`). */
pub struct TextEdit {
pub:
	range    Range
	new_text string
}

// /**  `{"id", "name", "kind", "tokens": {"--bg-app": "#002b36", ...}}`. */
pub struct ThemeDef {
pub:
	id     string
	name   string
	kind   ThemeKind
	tokens map[string]string
}

pub enum ThemeKind {
	dark
	light
}

// /**  How the agent's reasoning shows. */
pub enum ThinkingDisplay {
	auto
	expanded
	collapsed
}

pub struct ThreadInfo {
pub:
	id   f64
	name string
}

pub type TomcatHome = TomcatHomeSerialize | TomcatHomeDeserialize

pub struct TomcatHomeDeserialize {
pub:
	version       string
	libraries     OptionalArrayString
	tomee         OptionalBool
	http_port     OptionalNullableF64
	https_port    OptionalNullableF64
	ajp_port      OptionalNullableF64
	shutdown_port OptionalNullableF64
}

pub struct TomcatHomeSerialize {
pub:
	version       string
	libraries     []string
	tomee         bool
	http_port     OptionalNullableF64
	https_port    OptionalNullableF64
	ajp_port      OptionalNullableF64
	shutdown_port OptionalNullableF64
}

pub type TomcatInstallation = TomcatInstallationSerialize | TomcatInstallationDeserialize

pub struct TomcatInstallationDeserialize {
pub:
	path      string
	version   string
	libraries OptionalArrayString
	name      OptionalNullableString
	base      OptionalNullableString
	tomee     OptionalBool
}

pub struct TomcatInstallationSerialize {
pub:
	path      string
	version   string
	libraries []string
	name      OptionalNullableString
	base      OptionalNullableString
	tomee     bool
}

// /**  How tool calls between messages show. */
pub enum ToolCallDisplay {
	grouped
	each
}

// /**
//  *  Tools › Download sources: mirrors the installer tries, in order, when `github.com` is slow
//  *  or unreachable.
//  *
//  *  A mirror is a proxy prefix: the official URL is appended to it unchanged
//  *  (`https://mirror.example/https://github.com/o/r/releases/download/…`), which is what the
//  *  public GitHub proxies speak. Only `github.com` downloads are affected — those proxies
//  *  hard-code that host, so Eclipse JDT LS and Open VSX keep their official addresses. Empty by
//  *  default, so every download stays on its official host until the user opts in.
//  */
pub struct ToolDownloadSettings {
pub:
	// /**
	// 	 *  Proxy prefixes prepended to `https://github.com/…` archive addresses only, separated by
	// 	 *  commas or whitespace and tried in order before the official host; empty keeps every
	// 	 *  download on its official host.
	// 	 */
	github_mirror OptionalString
	// /**
	// 	 *  Package registries only as configured (a company Nexus or Artifactory): npm and pnpm
	// 	 *  installs and update checks never retry against the public npm registry, and the IDE
	// 	 *  fetches nothing from public package registries itself (the JUnit Platform launcher from
	// 	 *  Maven Central, dependency version completion from Maven Central, npm, PyPI and
	// 	 *  crates.io). Off by default.
	// 	 */
	configured_registries_only OptionalBool
}

// /**  UI-facing state of one tool. */
pub struct ToolInfo {
pub:
	// /**  Server / adapter name from `languages/*.toml`. */
	name         string
	display_name string
	kind         ToolKind
	// /**  The executable the IDE launches. */
	command string
	// /**  Names of the languages using this tool. */
	languages []string
	status    ToolStatus
	path      NullableString
	version   NullableString
	// /**  How it gets installed, e.g. `npm`, `GitHub release`; `None` when not installable. */
	install_method NullableString
	can_install    bool
	// /**  Why install is impossible right now (missing npm, no build for this platform, …). */
	unavailable_reason NullableString
	can_uninstall      bool
	// /**  Manual install instructions from the language definition. */
	install_hint NullableString
	homepage     NullableString
	// /**  Why the executable chosen in settings cannot be used (status is then `Missing`). */
	custom_error NullableString
	// /**  A language server's arguments from its language definition. */
	default_args []string
	// /**  A language server's `initializationOptions` from its language definition, as JSON text. */
	default_initialization_options NullableString
	// /**
	// 	 *  The interchangeable servers this one belongs to, in preference order: a
	// 	 *  server and the `fallback` ones after it. Empty when it has none.
	// 	 */
	alternatives []string
	// /**
	// 	 *  A language server used for part of what its languages need (`features` in its
	// 	 *  definition: pylsp-rope's refactorings next to basedpyright). Not offered for install
	// 	 *  when missing; the Language Servers page lists it.
	// 	 */
	companion bool
}

pub enum ToolKind {
	language_server
	debugger
	plugin
	formatter
	cli
}

pub struct ToolSettings {
pub:
	// /**  Executable to launch instead of the managed / `PATH` one; empty = auto-detect. */
	path OptionalString
}

pub enum ToolStatus {
	installed
	on_path
	custom
	missing
}

// /**  A newer version of a tool the IDE installed, as its install source offers it now. */
pub struct ToolUpdate {
pub:
	name string
	// /**  The installed version. */
	current string
	// /**  The version installing the tool again would get. */
	latest string
}

// /**  Something the user must know to read the trace correctly. */
pub type TraceBanner = TraceBannerTruncated
	| TraceBannerCountFromSize
	| TraceBannerSortedPassThrough
	| TraceBannerSequentialized
	| TraceBannerBreakpointsSkipped
	| TraceBannerBreakpointsResumed
	| TraceBannerThrew

pub enum TracePhase {
	arming
	running
	recording_stopped
	aborting
	collecting
}

pub struct TraceProgress {
pub:
	phase   TracePhase
	records f64
	dropped f64
	// /**  Since the program started running the chain, as the bundle measures it. */
	elapsed_ms f64
}

pub struct TraceRecordView {
pub:
	step  f64
	value JvmValue
}

pub type TraceUnavailable = TraceUnavailableNoBackend
	| TraceUnavailableNotSuspended
	| TraceUnavailableNotAtChainStart
	| TraceUnavailableBusy
	| TraceUnavailableNoSession
	| TraceUnavailableUnsupported

pub struct TrackedTip {
pub:
	tracking UpstreamTracking
	commit   string
}

pub struct TransferError {
pub:
	path    string
	message string
}

pub struct TransferReport {
pub:
	files f64
	// /**  Files left alone: excluded, or outside every mapping. */
	skipped f64
	errors  []TransferError
}

pub struct TrustDecisions {
pub:
	projects   []string
	locations  []string
	restricted []string
}

pub struct TrustStatus {
pub:
	root    IpcPath
	trusted bool
	decided bool
}

pub struct TypeScriptSettings {
pub:
	// /**
	// 	 *  `bundled` (the server's own TypeScript), `workspace` (`node_modules/typescript`),
	// 	 *  or a path to a TypeScript `lib` directory.
	// 	 */
	version OptionalString
	// /**
	// 	 *  tsserver heap limit in MB. `0` = automatic: 8192 when vtsls hosts the Vue
	// 	 *  plugin (hybrid mode; a Vue project's program alone needs ~3 GiB, and the
	// 	 *  vtsls default 3072 dies in a GC death spiral), else unset (vtsls default).
	// 	 */
	tsserver_max_memory OptionalF64
	// /**
	// 	 *  Problems › TypeScript project errors: the project's own `tsc --watch` per root
	// 	 *  `tsconfig.json` reports the errors of files that are not open.
	// 	 */
	watch_problems OptionalBool
}

// /**  A misspelt word. */
pub struct Typo {
pub:
	// /**  UTF-16 range of the word. */
	range   Range
	word    string
	context TypoContext
}

// /**
//  *  What a typo is part of: correcting one in `Code` (a declared name) must
//  *  rename the symbol; the others may replace the word in place.
//  */
pub enum TypoContext {
	code
	literal
	comment
	prose
}

// /**  One projected declaration. */
pub struct UiContribution {
pub:
	plugin_id string
	// /**  Extension point id (`commands`, `iconThemes`, …). */
	point string
	// /**  Stable within (plugin, point): the client keys its registrations on it. */
	key string
	// /**  The validated declaration, shaped by the point. */
	decl json2.Any
}

// /**  What [`FileMoves::undo`] did. */
pub struct UndoOutcome {
pub:
	// /**  Moves reverted (each `from` is the original location again). */
	moves []FileMove
	// /**  Edited files changed since the refactoring, so their edits were kept. */
	conflicts []IpcPath
}

pub struct UnfetchedBranch {
pub:
	branch            string
	tracked_tip       TrackedTip
	advertised_commit string
}

pub struct UnityProjectInfo {
pub:
	editor_version NullableString
	// /**  File names relative to the Unity root, in stable order. */
	solutions []string
	projects  []string
}

// /**  A located engine, shown so a project without run configurations says why. */
pub struct UnrealEngine {
pub:
	// /**  `5.8` for a launcher install, or the registry key a source build registered under. */
	id string
	// /**  Absolute engine root. */
	root string
}

pub struct UnrealProjectInfo {
pub:
	// /**
	// 	 *  The engine the project builds against. `None` means none could be located, which is the
	// 	 *  only reason such a project offers no run configuration at all.
	// 	 */
	engine NullableUnrealEngine
}

// /**  A requirement the project's interpreter does not satisfy. */
pub struct UnsatisfiedRequirement {
pub:
	dependency ManifestDependency
	// /**  The installed version that misses the specifier; `None` when not installed. */
	installed NullableString
}

pub struct UpdateCheck {
pub:
	enabled bool
	update  NullableUpdateInfo
}

pub struct UpdateInfo {
pub:
	version         string
	current_version string
	notes           NullableString
	date            NullableString
}

// /**  Progress of [`app_install_update`], streamed to the UI's background task. */
pub type UpdateProgress = UpdateProgressDownloading | UpdateProgressInstalling

pub enum UpdateSource {
	github
	cnb
}

pub struct UpdateStatus {
pub:
	// /**  Unix milliseconds of the last successful check in this process. */
	last_checked NullableF64
	checking     bool
}

pub struct UpstreamTracking {
pub:
	remote string
	branch string
}

// /**  Why a folder added to an interpreter's paths stays off the import path. */
pub enum UserPathProblem {
	missing
	invalid
}

pub type Variable = VariableSerialize | VariableDeserialize

pub struct VariableDeserialize {
pub:
	name      string
	value     string
	type_name NullableString
	// /**  > 0 when expandable. */
	variables_reference f64
	evaluate_name       NullableString
	// /**
	// 	 *  `value` is not computed yet (DAP `presentationHint.lazy`): the single variable that
	// 	 *  `variables` returns for `variables_reference` holds the value and its children.
	// 	 */
	lazy OptionalBool
	// /**  Where the value points to or is stored, for [`DebugManager::read_memory`] (DAP `memoryReference`). */
	memory_reference OptionalNullableString
}

pub struct VariableSerialize {
pub:
	name      string
	value     string
	type_name NullableString
	// /**  > 0 when expandable. */
	variables_reference f64
	evaluate_name       NullableString
	// /**
	// 	 *  `value` is not computed yet (DAP `presentationHint.lazy`): the single variable that
	// 	 *  `variables` returns for `variables_reference` holds the value and its children.
	// 	 */
	lazy OptionalBool
	// /**  Where the value points to or is stored, for [`DebugManager::read_memory`] (DAP `memoryReference`). */
	memory_reference OptionalNullableString
}

// /**  Version Control › Confirmation. */
pub struct VcsConfirmationSettings {
pub:
	// /**  `ask` | `silently` | `never`. */
	on_create OptionalString
	on_delete OptionalString
	// /**  Update Project opens its options dialog first. */
	show_update_options  OptionalBool
	confirm_drop_commits OptionalBool
	// /**  After a patch is saved: `ask` | `no` | `reveal` (show it in the file manager). */
	on_patch_created OptionalString
}

// /**
//  *  Directory Mappings on top of repository detection. Paths are relative to the project
//  *  root (`.` for the root itself) or absolute outside it.
//  */
pub struct VcsMappings {
pub:
	// /**  Detected repositories the IDE leaves alone: no Git or Commit integration, files stay. */
	excluded OptionalArrayString
	// /**  Repository roots detection does not reach (outside the project, or deeper). */
	added OptionalArrayString
}

// /**  A repository of the project (IDEA's VCS root). */
pub struct VcsRoot {
pub:
	// /**  Worktree root. */
	root IpcPath
	// /**  Root representing all mapped worktrees of the same Git repository in branch lists. */
	branch_root IpcPath
	// /**  Merge / rebase / cherry-pick / revert in progress. */
	operation NullableString
	// /**  The current rebase uses Git's interactive mode. */
	interactive_rebase OptionalBool
	// /**  Current branch; `None` when HEAD is detached (or unreadable). */
	head NullableString
	// /**  HEAD commit; `None` before the first commit. */
	head_commit NullableString
	// /**  The history ends at a shallow boundary rather than at the initial commit. */
	shallow OptionalBool
	// /**  The root `.gitattributes` tracks files with Git LFS. */
	lfs OptionalBool
	// /**  Submodules (repository-relative) whose checkout was never initialized. */
	uninitialized_submodules OptionalArrayString
	// /**  Remote availability is unknown in Restricted Mode or when config cannot be read. */
	has_remotes OptionalNullableBool
	// /**  Conflicts staged during the current operation that can be reopened. */
	resolved_conflicts OptionalArrayString
}

// /**  Version Control (main page) and its sub-pages. */
pub struct VcsSettings {
pub:
	// /**  Colour folders that contain changed files (project tree, tabs). */
	show_dirty_directories           OptionalBool
	create_changelists_automatically OptionalBool
	// /**  Diffs the user opens show in an editor tab; off, in a separate window. */
	diff_as_editor_tab OptionalBool
	// /**  Stop file history (Show History) after `history_limit` commits. */
	limit_history OptionalBool
	history_limit OptionalF64
	git           OptionalGitSettings
	commit        OptionalCommitSettings
	confirmation  OptionalVcsConfirmationSettings
	shelf         OptionalShelfSettings
	// /**  Issue Navigation: commit-message patterns turned into links. */
	issue_navigation OptionalArrayIssueLink
	// /**  Directory Mappings: repository roots added to or excluded from the detected ones. */
	mappings OptionalVcsMappings
	// /**  Settings › Version Control › GitHub: per-project GitHub CLI account selection. */
	github OptionalGithubSettings
}

// /**  The tool that creates a new Python environment in "Add Python Interpreter". */
pub enum VenvTool {
	venv
	uv
	poetry
	conda
	pipenv
	hatch
}

// /**  What a view or custom editor shows. */
pub struct View {
pub:
	toolbar []ViewButton
	body    ViewBody
	status  NullableString
}

pub type ViewBody = ViewBodyMessage
	| ViewBodyTree
	| ViewBodyList
	| ViewBodyForm
	| ViewBodyTable
	| ViewBodyHtml

pub struct ViewButton {
pub:
	id      string
	label   string
	icon    NullableString
	enabled bool
}

// /**  A user action in a view. */
pub type ViewEvent = ViewEventButton
	| ViewEventActivate
	| ViewEventSelect
	| ViewEventExpand
	| ViewEventCollapse
	| ViewEventField
	| ViewEventCell
	| ViewEventInsertRow
	| ViewEventDeleteRows
	| ViewEventMessage
	| ViewEventSort
	| ViewEventTableSelect
	| ViewEventTableActivate
	| ViewEventClosed

pub struct ViewField {
pub:
	key   string
	label string
	value FieldValue
}

pub struct ViewListItem {
pub:
	key    string
	label  string
	icon   NullableString
	detail NullableString
}

pub struct ViewTable {
pub:
	columns    []string
	total_rows f64
	first_row  f64
	rows       [][]string
	editable   bool
	// /**  The plugin opted its headers in to click-to-sort (a `table` body through `other`). */
	sortable bool
	// /**  The sort the plugin orders by (none: no arrow yet). */
	sort NullableTableSort
}

pub struct ViewTreeItem {
pub:
	key        string
	parent     NullableString
	label      string
	icon       NullableString
	detail     NullableString
	expandable bool
	expanded   bool
}

// /**  The table rows the UI shows. */
pub struct Viewport {
pub:
	first_row f64
	rows      f64
}

// /**
//  *  Read-only contents a language server provides for a non-`file:` URI
//  *  (library class source or decompiled code from `jdt://`, …).
//  */
pub struct VirtualDocument {
pub:
	uri         string
	text        string
	language_id LanguageId
	// /**  Tab title, e.g. `SpringApplication.class` (decompiled) or `SpringApplication.java`. */
	title string
	// /**  Origin shown in the tooltip / banner, e.g. the jar path. */
	description NullableString
	// /**  Generated Java from a decompiler, rather than real source or a disassembler stub. */
	decompiled bool
	// /**
	// 	 *  Charset the content was decoded with (a WHATWG label, e.g. `gbk`);
	// 	 *  `utf-8` for text the server decoded itself.
	// 	 */
	encoding string
	has_bom  bool
	// /**
	// 	 *  "Reload with Encoding" can re-decode the origin's bytes (archive
	// 	 *  entries, JDT sources with an editable attachment encoding); false for
	// 	 *  server-generated content such as decompiled code.
	// 	 */
	can_reload_encoding bool
}

pub enum VirtualThreadsNote {
	while_suspended
	too_large
	failed
}

// /**  Declared (or conventional) visibility of an outline symbol. */
pub enum Visibility {
	public
	protected
	package
	private
}

pub struct WebArtifact {
pub:
	id           string
	name         string
	field_module string
	tool         string
}

// /**
//  *  A web reference no language server resolves and where it points: `class="card"` →
//  *  `.card` selectors, `id` → `#id` selectors, `href="#top"` → the element, `var(--x)` →
//  *  `--x:` declarations.
//  */
pub struct WebGoto {
pub:
	reference WebReference
	targets   []Location
}

// /**  The page of a web view, for the client to load in its frame. */
pub struct WebPage {
pub:
	// /**
	// 	 *  `<plugin id>/<revision>/<entry>` under the `openidea-plugin` scheme. The
	// 	 *  revision changes with the installed package, so a cached file is never
	// 	 *  stale; relative URLs in the page resolve to the package's files.
	// 	 */
	path string
}

// /**  A web frame's API 1.3 PTY request. The frame never supplies an executable path or cwd. */
pub struct WebPtyCommand {
pub:
	program string
	args    []string
	env     map[string]string
	cols    f64
	rows    f64
}

pub struct WebReference {
pub:
	kind WebReferenceKind
	// /**  Without sigil: `card`, `main`, `--accent`. */
	name  string
	range Range
}

pub enum WebReferenceKind {
	class
	id
	anchor
	css_variable
}

pub struct WebsocketReady {
pub:
	plugin_id  string
	connection f64
}

pub enum WhileRunning {
	queue
	steer
}

// /**  A caption button of a frameless window's title bar. */
pub enum WindowButton {
	minimize
	maximize
	close
}

// /**  Which caption buttons the title bar shows on each side, in order from left to right. */
pub struct WindowButtonLayout {
pub:
	left  []WindowButton
	right []WindowButton
}

// /**  A request that the invoking window acknowledges through plugin_answer_command. */
pub type WindowRequest = WindowRequestSerialize | WindowRequestDeserialize

// /**  A request that the invoking window acknowledges through plugin_answer_command. */
pub type WindowRequestDeserialize = WindowRequestDeserializeDatabaseConnect
	| WindowRequestDeserializeContentTab
	| WindowRequestDeserializeRun
	| WindowRequestDeserializeTerminal

// /**  A request that the invoking window acknowledges through plugin_answer_command. */
pub type WindowRequestSerialize = WindowRequestSerializeDatabaseConnect
	| WindowRequestSerializeContentTab
	| WindowRequestSerializeRun
	| WindowRequestSerializeTerminal

pub type WindowTab = WindowTabSerialize | WindowTabDeserialize

pub struct WindowTabDeserialize {
pub:
	label       string
	name        string
	root        NullableString
	current     bool
	remote_host OptionalNullableString
}

pub struct WindowTabSerialize {
pub:
	label       string
	name        string
	root        NullableString
	current     bool
	remote_host OptionalNullableString
}

// /**  A workbench event delivered to plugins. */
pub type WorkbenchEvent = WorkbenchEventDocumentChanged
	| WorkbenchEventWebsocketReady
	| WorkbenchEventRunExited
	| WorkbenchEventTerminalExited
	| WorkbenchEventContentTabAction
	| WorkbenchEventFileClosed
	| WorkbenchEventSettingsChanged
	| WorkbenchEventExtensionsChanged
	| WorkbenchEventInputModeChanged
	| WorkbenchEventFileOpened
	| WorkbenchEventFileSaved
	| WorkbenchEventFilesChanged
	| WorkbenchEventEditorFocused
	| WorkbenchEventCaretMoved
	| WorkbenchEventActionPerformed
	| WorkbenchEventVcsChanged
	| WorkbenchEventProblemsChanged
	| WorkbenchEventProjectClosed
	| WorkbenchEventWatchedFilesChanged
	| WorkbenchEventScheduled

pub struct WorkingTreeChange {
pub:
	path     string
	kind     ChangeKind
	old_path NullableString
	added    f64
	removed  f64
}

pub type Workspace = WorkspaceSerialize | WorkspaceDeserialize

// /**  Edits to many files, applied atomically from the user's point of view. */
pub struct WorkspaceEdit {
pub:
	files []FileEdit
	// /**  Content fingerprints captured before presenting an edit for confirmation. */
	preconditions OptionalArrayWorkspaceEditPrecondition
}

pub struct WorkspaceEditPrecondition {
pub:
	path IpcPath
	hash string
}

// /**  A project attached to the window's project, with its own Project Structure. */
pub struct WorkspaceMember {
pub:
	root IpcPath
	// /**  Its project settings' Project Structure (not merged with the user settings). */
	structure ProjectStructureSettings
	// /**  Roots detected from its build files. */
	detected []SourceFolder
}

pub struct WorkspaceSymbol {
pub:
	name      string
	kind      SymbolKind
	container NullableString
	location  Location
}

pub struct WorkspaceDeserialize {
pub:
	version  f64
	name     string
	projects []string
}

pub struct WorkspaceSerialize {
pub:
	version  f64
	name     string
	projects []string
}

pub struct Worktree {
pub:
	path IpcPath
	// /**  Checked-out commit; `None` for a bare main repository. */
	head NullableString
	// /**  Short branch name; `None` when HEAD is detached. */
	branch NullableString
	// /**  The main working tree (cannot be removed). */
	main     bool
	locked   bool
	prunable bool
	// /**  This worktree belongs to a repository checked out as a submodule. */
	submodule OptionalBool
}

pub struct WorktreeCreation {
pub:
	copy_warning  NullableString
	setup_warning NullableString
}

pub struct WorktreeInclude {
pub:
	path   IpcPath
	exists bool
}

pub struct WorktreeSetup {
pub:
	script  string
	request RequestId
}

// /**  An Xcode project without a BSP config, at the project root. */
pub struct XcodeBspSetup {
pub:
	// /**  The `.xcworkspace` (preferred) or `.xcodeproj` the config is generated for. */
	container string
	// /**  The generator found on `PATH`; `None`: neither is installed. */
	tool NullableString
}

pub struct ZigSettings {
pub:
	// /**  Directory holding the `zig` executable; empty = the one on `PATH`. */
	zig OptionalString
}

pub struct AbortStateInterrupted {
pub:
	kind AbortStateInterruptedKind
}

pub enum AbortStateInterruptedKind {
	interrupted
}

pub struct AbortStateStopped {
pub:
	kind AbortStateStoppedKind
}

pub enum AbortStateStoppedKind {
	stopped
}

pub struct AbortStateStuck {
pub:
	kind    AbortStateStuckKind
	holders []AbortStateStuckHoldersItem
}

pub enum AbortStateStuckKind {
	stuck
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct AbortStateStuckHoldersItem {
pub:
	item0 f64
	item1 string
}

pub struct AbortStateCancelled {
pub:
	kind AbortStateCancelledKind
}

pub enum AbortStateCancelledKind {
	cancelled
}

pub struct AbortStateFinished {
pub:
	kind AbortStateFinishedKind
}

pub enum AbortStateFinishedKind {
	finished
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalString {
pub:
	is_set bool
	value  []string
}

pub fn make_optional_string(value string) OptionalString {
	return OptionalString{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableString {
pub:
	is_null bool = true
	value   []string
}

pub fn make_nullable_string(value string) NullableString {
	return NullableString{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalBool {
pub:
	is_set bool
	value  []bool
}

pub fn make_optional_bool(value bool) OptionalBool {
	return OptionalBool{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableString {
pub:
	is_set bool
	value  []NullableString
}

pub fn make_optional_nullable_string(value NullableString) OptionalNullableString {
	return OptionalNullableString{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableF64 {
pub:
	is_null bool = true
	value   []f64
}

pub fn make_nullable_f64(value f64) NullableF64 {
	return NullableF64{ is_null: false, value: [value] }
}

pub struct AgentCliUpdateResultAvailable {
pub:
	status  AgentCliUpdateResultAvailableStatus
	current string
	latest  string
	prefix  string
}

pub enum AgentCliUpdateResultAvailableStatus {
	available
}

pub struct AgentCliUpdateResultPermission {
pub:
	status  AgentCliUpdateResultPermissionStatus
	current string
	latest  string
	prefix  string
}

pub enum AgentCliUpdateResultPermissionStatus {
	permission
}

pub struct AgentCliUpdateResultCurrent {
pub:
	status  AgentCliUpdateResultCurrentStatus
	current string
}

pub enum AgentCliUpdateResultCurrentStatus {
	current
}

pub struct AgentCliUpdateResultChannel {
pub:
	status  AgentCliUpdateResultChannelStatus
	current string
}

pub enum AgentCliUpdateResultChannelStatus {
	channel
}

pub struct AgentCliUpdateResultUpdated {
pub:
	status  AgentCliUpdateResultUpdatedStatus
	current string
}

pub enum AgentCliUpdateResultUpdatedStatus {
	updated
}

pub struct AgentCliUpdateResultUnmanaged {
pub:
	status AgentCliUpdateResultUnmanagedStatus
}

pub enum AgentCliUpdateResultUnmanagedStatus {
	unmanaged
}

pub struct AgentCliUpdateResultError {
pub:
	status AgentCliUpdateResultErrorStatus
	code   string
}

pub enum AgentCliUpdateResultErrorStatus {
	error
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentCommandSource {
pub:
	is_set bool
	value  []AgentCommandSource
}

pub fn make_optional_agent_command_source(value AgentCommandSource) OptionalAgentCommandSource {
	return OptionalAgentCommandSource{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayAgentCommandChoice {
pub:
	is_set bool
	value  [][]AgentCommandChoice
}

pub fn make_optional_array_agent_command_choice(value []AgentCommandChoice) OptionalArrayAgentCommandChoice {
	return OptionalArrayAgentCommandChoice{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentModelPricing {
pub:
	is_null bool = true
	value   []AgentModelPricing
}

pub fn make_nullable_agent_model_pricing(value AgentModelPricing) NullableAgentModelPricing {
	return NullableAgentModelPricing{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentModelPricing {
pub:
	is_set bool
	value  []NullableAgentModelPricing
}

pub fn make_optional_nullable_agent_model_pricing(value NullableAgentModelPricing) OptionalNullableAgentModelPricing {
	return OptionalNullableAgentModelPricing{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableBool {
pub:
	is_null bool = true
	value   []bool
}

pub fn make_nullable_bool(value bool) NullableBool {
	return NullableBool{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableF64 {
pub:
	is_set bool
	value  []NullableF64
}

pub fn make_optional_nullable_f64(value NullableF64) OptionalNullableF64 {
	return OptionalNullableF64{ is_set: true, value: [value] }
}

pub struct AgentEntryUser {
pub:
	field_type AgentEntryUserType
	text       string
	// /**  Names of the files and images sent with it. */
	attachments []string
	// /**  The images sent with it, shown in the conversation. */
	images OptionalArrayAgentImage
	// /**  When it was sent (ms since the epoch); `None` in tasks saved before this was kept. */
	sent_ms OptionalNullableF64
	// /**  When the turn it started ended; `None` while it runs or when it was cut off. */
	done_ms OptionalNullableF64
	// /**  Sent into a running turn rather than starting one. */
	steered OptionalBool
	// /**  Set when this turn was started automatically or via 1-click Resume to recover an interrupted turn. */
	recovery OptionalNullableInterruptionReason
}

pub enum AgentEntryUserType {
	user
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayAgentImage {
pub:
	is_set bool
	value  [][]AgentImage
}

pub fn make_optional_array_agent_image(value []AgentImage) OptionalArrayAgentImage {
	return OptionalArrayAgentImage{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableInterruptionReason {
pub:
	is_null bool = true
	value   []InterruptionReason
}

pub fn make_nullable_interruption_reason(value InterruptionReason) NullableInterruptionReason {
	return NullableInterruptionReason{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableInterruptionReason {
pub:
	is_set bool
	value  []NullableInterruptionReason
}

pub fn make_optional_nullable_interruption_reason(value NullableInterruptionReason) OptionalNullableInterruptionReason {
	return OptionalNullableInterruptionReason{ is_set: true, value: [value] }
}

pub struct AgentEntryAgent {
pub:
	field_type AgentEntryAgentType
	text       string
}

pub enum AgentEntryAgentType {
	agent
}

pub struct AgentEntryQuestion {
pub:
	field_type AgentEntryQuestionType
	id         string
	title      string
	questions  []AgentQuestion
	// /**  The submitted answers, or `Skipped`; `None` while unanswered. */
	chosen NullableString
}

pub enum AgentEntryQuestionType {
	question
}

pub struct AgentEntryThought {
pub:
	field_type AgentEntryThoughtType
	text       string
	// /**  When the reasoning started (ms since the epoch); `None` in tasks saved before. */
	started_ms OptionalNullableF64
}

pub enum AgentEntryThoughtType {
	thought
}

pub struct AgentEntryTool {
pub:
	field_type AgentEntryToolType
	id         string
	title      string
	// /**  ACP tool kind: `read`, `edit`, `execute`, `search`, `fetch`, `think`… */
	kind      string
	status    AgentToolStatus
	locations []IpcPath
	// /**  Images returned by the tool, kept separately from its truncated text. */
	images OptionalArrayAgentImage
	// /**  Text the tool reported (command output…), truncated. */
	output NullableString
	diffs  []AgentToolDiff
	// /**  When the call started and ended (ms since the epoch); `None` in tasks saved before. */
	started_ms OptionalNullableF64
	ended_ms   OptionalNullableF64
	// /**  The command an `execute` call runs, from its structured input; `None` when the agent gave none. */
	command OptionalNullableString
}

pub enum AgentEntryToolType {
	tool
}

pub struct AgentEntryPlan {
pub:
	field_type AgentEntryPlanType
	items      []AgentPlanItem
}

pub enum AgentEntryPlanType {
	plan
}

pub struct AgentEntrySubagent {
pub:
	field_type AgentEntrySubagentType
	// /**  The subagent's session id. */
	id          string
	title       NullableString
	description NullableString
	status      AgentSubagentStatus
	error       NullableString
	// /**  What it was asked to do, last. */
	prompt NullableString
	// /**  Its answer. */
	reply NullableString
	// /**  Tool calls it made. */
	tools f64
	// /**  Title of its latest tool call. */
	activity   NullableString
	started_ms NullableF64
	// /**  When it last stopped working; `None` while it works. */
	ended_ms NullableF64
	// /**  Whether it can be stopped on its own. */
	cancellable bool
}

pub enum AgentEntrySubagentType {
	subagent
}

pub struct AgentEntryMessage {
pub:
	field_type AgentEntryMessageType
	incoming   bool
	text       string
}

pub enum AgentEntryMessageType {
	message
}

pub struct AgentEntryPermission {
pub:
	field_type AgentCliUpdateResultPermissionStatus
	id         f64
	title      string
	// /**
	//  *  The shell command the request asks to run, from its structured input; `None` for
	//  *  any other request, whatever its title says.
	//  */
	command OptionalNullableString
	options []AgentPermissionOption
	// /**
	//  *  Set when the request asks `AskUserQuestion`'s questions; answered with a JSON object
	//  *  of question to answer instead of an option.
	//  */
	questions OptionalArrayAgentQuestion
	// /**
	//  *  Set when the agent asks for a form (ACP elicitation); answered with a JSON object of
	//  *  field name to its values, `decline`, or nothing to cancel.
	//  */
	form OptionalNullableAgentForm
	// /**  Name of the chosen option, or `None` while pending. Cancelled requests read "Cancelled". */
	chosen NullableString
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayAgentQuestion {
pub:
	is_set bool
	value  [][]AgentQuestion
}

pub fn make_optional_array_agent_question(value []AgentQuestion) OptionalArrayAgentQuestion {
	return OptionalArrayAgentQuestion{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentForm {
pub:
	is_null bool = true
	value   []AgentForm
}

pub fn make_nullable_agent_form(value AgentForm) NullableAgentForm {
	return NullableAgentForm{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentForm {
pub:
	is_set bool
	value  []NullableAgentForm
}

pub fn make_optional_nullable_agent_form(value NullableAgentForm) OptionalNullableAgentForm {
	return OptionalNullableAgentForm{ is_set: true, value: [value] }
}

pub struct AgentEntryError {
pub:
	field_type AgentCliUpdateResultErrorStatus
	message    string
}

pub struct AgentEventDeserializeTask {
pub:
	field_type AgentEventDeserializeTaskType
	task       AgentTaskDeserialize
}

pub enum AgentEventDeserializeTaskType {
	task
}

pub struct AgentEventDeserializeRemoved {
pub:
	field_type AgentEventDeserializeRemovedType
	id         string
}

pub enum AgentEventDeserializeRemovedType {
	removed
}

pub struct AgentEventDeserializeTruncated {
pub:
	field_type AgentEventDeserializeTruncatedType
	task       string
	length     f64
}

pub enum AgentEventDeserializeTruncatedType {
	truncated
}

pub struct AgentEventDeserializeEntry {
pub:
	field_type AgentEventDeserializeEntryType
	task       string
	subagent   NullableString
	index      f64
	entry      AgentEntry
}

pub enum AgentEventDeserializeEntryType {
	entry
}

pub struct AgentEventDeserializeAppend {
pub:
	field_type AgentEventDeserializeAppendType
	task       string
	subagent   NullableString
	index      f64
	from       f64
	text       string
}

pub enum AgentEventDeserializeAppendType {
	append
}

pub struct AgentEventDeserializeToolOutput {
pub:
	field_type AgentEventDeserializeToolOutputType
	task       string
	subagent   NullableString
	index      f64
	from       f64
	text       string
}

pub enum AgentEventDeserializeToolOutputType {
	tool_output
}

pub struct AgentEventDeserializeLimits {
pub:
	field_type AgentEventDeserializeLimitsType
	provider   string
	limits     []AgentLimit
}

pub enum AgentEventDeserializeLimitsType {
	limits
}

pub struct AgentEventDeserializeModelCatalog {
pub:
	field_type AgentEventDeserializeModelCatalogType
	catalog    AgentModelCatalog
}

pub enum AgentEventDeserializeModelCatalogType {
	model_catalog
}

pub struct AgentEventDeserializeProviders {
pub:
	field_type AgentEventDeserializeProvidersType
}

pub enum AgentEventDeserializeProvidersType {
	providers
}

pub struct AgentEventDeserializeAttention {
pub:
	field_type AgentEventDeserializeAttentionType
	task       string
	event_id   string
	reason     AgentAttentionReason
}

pub enum AgentEventDeserializeAttentionType {
	attention
}

pub struct AgentEventSerializeTask {
pub:
	field_type AgentEventDeserializeTaskType
	task       AgentTaskSerialize
}

pub struct AgentEventSerializeRemoved {
pub:
	field_type AgentEventDeserializeRemovedType
	id         string
}

pub struct AgentEventSerializeTruncated {
pub:
	field_type AgentEventDeserializeTruncatedType
	task       string
	length     f64
}

pub struct AgentEventSerializeEntry {
pub:
	field_type AgentEventDeserializeEntryType
	task       string
	subagent   NullableString
	index      f64
	entry      AgentEntry
}

pub struct AgentEventSerializeAppend {
pub:
	field_type AgentEventDeserializeAppendType
	task       string
	subagent   NullableString
	index      f64
	from       f64
	text       string
}

pub struct AgentEventSerializeToolOutput {
pub:
	field_type AgentEventDeserializeToolOutputType
	task       string
	subagent   NullableString
	index      f64
	from       f64
	text       string
}

pub struct AgentEventSerializeLimits {
pub:
	field_type AgentEventDeserializeLimitsType
	provider   string
	limits     []AgentLimit
}

pub struct AgentEventSerializeModelCatalog {
pub:
	field_type AgentEventDeserializeModelCatalogType
	catalog    AgentModelCatalog
}

pub struct AgentEventSerializeProviders {
pub:
	field_type AgentEventDeserializeProvidersType
}

pub struct AgentEventSerializeAttention {
pub:
	field_type AgentEventDeserializeAttentionType
	task       string
	event_id   string
	reason     AgentAttentionReason
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayAgentFormOption {
pub:
	is_set bool
	value  [][]AgentFormOption
}

pub fn make_optional_array_agent_form_option(value []AgentFormOption) OptionalArrayAgentFormOption {
	return OptionalArrayAgentFormOption{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayString {
pub:
	is_set bool
	value  [][]string
}

pub fn make_optional_array_string(value []string) OptionalArrayString {
	return OptionalArrayString{ is_set: true, value: [value] }
}

pub struct AgentLoginEventOutput {
pub:
	field_type AgentLoginEventOutputType
	data       string
}

pub enum AgentLoginEventOutputType {
	output
}

pub struct AgentLoginEventExited {
pub:
	field_type AgentLoginEventExitedType
	code       NullableF64
}

pub enum AgentLoginEventExitedType {
	exited
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMcpTransport {
pub:
	is_set bool
	value  []McpTransport
}

pub fn make_optional_mcp_transport(value McpTransport) OptionalMcpTransport {
	return OptionalMcpTransport{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapString {
pub:
	is_set bool
	value  []map[string]string
}

pub fn make_optional_map_string(value map[string]string) OptionalMapString {
	return OptionalMapString{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentMemoryMode {
pub:
	is_set bool
	value  []AgentMemoryMode
}

pub fn make_optional_agent_memory_mode(value AgentMemoryMode) OptionalAgentMemoryMode {
	return OptionalAgentMemoryMode{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayAgentMemorySource {
pub:
	is_set bool
	value  [][]AgentMemorySource
}

pub fn make_optional_array_agent_memory_source(value []AgentMemorySource) OptionalArrayAgentMemorySource {
	return OptionalArrayAgentMemorySource{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAutoMemoryMode {
pub:
	is_null bool = true
	value   []AutoMemoryMode
}

pub fn make_nullable_auto_memory_mode(value AutoMemoryMode) NullableAutoMemoryMode {
	return NullableAutoMemoryMode{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAutoMemoryMode {
pub:
	is_set bool
	value  []NullableAutoMemoryMode
}

pub fn make_optional_nullable_auto_memory_mode(value NullableAutoMemoryMode) OptionalNullableAutoMemoryMode {
	return OptionalNullableAutoMemoryMode{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentMemoryMode {
pub:
	is_set bool
	value  []map[string]AgentMemoryMode
}

pub fn make_optional_map_agent_memory_mode(value map[string]AgentMemoryMode) OptionalMapAgentMemoryMode {
	return OptionalMapAgentMemoryMode{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAutoMemoryMode {
pub:
	is_set bool
	value  []AutoMemoryMode
}

pub fn make_optional_auto_memory_mode(value AutoMemoryMode) OptionalAutoMemoryMode {
	return OptionalAutoMemoryMode{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentProviderMemoryPolicyDeserialize {
pub:
	is_set bool
	value  []map[string]AgentProviderMemoryPolicyDeserialize
}

pub fn make_optional_map_agent_provider_memory_policy_deserialize(value map[string]AgentProviderMemoryPolicyDeserialize) OptionalMapAgentProviderMemoryPolicyDeserialize {
	return OptionalMapAgentProviderMemoryPolicyDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentMemoryEntryPolicyDeserialize {
pub:
	is_set bool
	value  []map[string]AgentMemoryEntryPolicyDeserialize
}

pub fn make_optional_map_agent_memory_entry_policy_deserialize(value map[string]AgentMemoryEntryPolicyDeserialize) OptionalMapAgentMemoryEntryPolicyDeserialize {
	return OptionalMapAgentMemoryEntryPolicyDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentProviderMemoryPolicySerialize {
pub:
	is_set bool
	value  []map[string]AgentProviderMemoryPolicySerialize
}

pub fn make_optional_map_agent_provider_memory_policy_serialize(value map[string]AgentProviderMemoryPolicySerialize) OptionalMapAgentProviderMemoryPolicySerialize {
	return OptionalMapAgentProviderMemoryPolicySerialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentMemoryEntryPolicySerialize {
pub:
	is_set bool
	value  []map[string]AgentMemoryEntryPolicySerialize
}

pub fn make_optional_map_agent_memory_entry_policy_serialize(value map[string]AgentMemoryEntryPolicySerialize) OptionalMapAgentMemoryEntryPolicySerialize {
	return OptionalMapAgentMemoryEntryPolicySerialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentTokenPricing {
pub:
	is_set bool
	value  []map[string]AgentTokenPricing
}

pub fn make_optional_map_agent_token_pricing(value map[string]AgentTokenPricing) OptionalMapAgentTokenPricing {
	return OptionalMapAgentTokenPricing{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayString {
pub:
	is_null bool = true
	value   [][]string
}

pub fn make_nullable_array_string(value []string) NullableArrayString {
	return NullableArrayString{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableArrayString {
pub:
	is_set bool
	value  []NullableArrayString
}

pub fn make_optional_nullable_array_string(value NullableArrayString) OptionalNullableArrayString {
	return OptionalNullableArrayString{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentCommandReadOnlyReason {
pub:
	is_null bool = true
	value   []AgentCommandReadOnlyReason
}

pub fn make_nullable_agent_command_read_only_reason(value AgentCommandReadOnlyReason) NullableAgentCommandReadOnlyReason {
	return NullableAgentCommandReadOnlyReason{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapArrayAgentConfigOption {
pub:
	is_set bool
	value  []map[string][]AgentConfigOption
}

pub fn make_optional_map_array_agent_config_option(value map[string][]AgentConfigOption) OptionalMapArrayAgentConfigOption {
	return OptionalMapArrayAgentConfigOption{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentTokens {
pub:
	is_null bool = true
	value   []AgentTokens
}

pub fn make_nullable_agent_tokens(value AgentTokens) NullableAgentTokens {
	return NullableAgentTokens{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentTokens {
pub:
	is_set bool
	value  []NullableAgentTokens
}

pub fn make_optional_nullable_agent_tokens(value NullableAgentTokens) OptionalNullableAgentTokens {
	return OptionalNullableAgentTokens{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalF64 {
pub:
	is_set bool
	value  []f64
}

pub fn make_optional_f64(value f64) OptionalF64 {
	return OptionalF64{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalThinkingDisplay {
pub:
	is_set bool
	value  []ThinkingDisplay
}

pub fn make_optional_thinking_display(value ThinkingDisplay) OptionalThinkingDisplay {
	return OptionalThinkingDisplay{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalToolCallDisplay {
pub:
	is_set bool
	value  []ToolCallDisplay
}

pub fn make_optional_tool_call_display(value ToolCallDisplay) OptionalToolCallDisplay {
	return OptionalToolCallDisplay{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalSendKey {
pub:
	is_set bool
	value  []SendKey
}

pub fn make_optional_send_key(value SendKey) OptionalSendKey {
	return OptionalSendKey{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalWhileRunning {
pub:
	is_set bool
	value  []WhileRunning
}

pub fn make_optional_while_running(value WhileRunning) OptionalWhileRunning {
	return OptionalWhileRunning{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNewTaskApprovals {
pub:
	is_set bool
	value  []NewTaskApprovals
}

pub fn make_optional_new_task_approvals(value NewTaskApprovals) OptionalNewTaskApprovals {
	return OptionalNewTaskApprovals{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNetworkRetryWindow {
pub:
	is_set bool
	value  []NetworkRetryWindow
}

pub fn make_optional_network_retry_window(value NetworkRetryWindow) OptionalNetworkRetryWindow {
	return OptionalNetworkRetryWindow{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalResumeInterruptedPolicy {
pub:
	is_set bool
	value  []ResumeInterruptedPolicy
}

pub fn make_optional_resume_interrupted_policy(value ResumeInterruptedPolicy) OptionalResumeInterruptedPolicy {
	return OptionalResumeInterruptedPolicy{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapMapString {
pub:
	is_set bool
	value  []map[string]map[string]string
}

pub fn make_optional_map_map_string(value map[string]map[string]string) OptionalMapMapString {
	return OptionalMapMapString{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentMcpServerDeserialize {
pub:
	is_set bool
	value  []map[string]AgentMcpServerDeserialize
}

pub fn make_optional_map_agent_mcp_server_deserialize(value map[string]AgentMcpServerDeserialize) OptionalMapAgentMcpServerDeserialize {
	return OptionalMapAgentMcpServerDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentSkillPolicyDeserialize {
pub:
	is_set bool
	value  []map[string]AgentSkillPolicyDeserialize
}

pub fn make_optional_map_agent_skill_policy_deserialize(value map[string]AgentSkillPolicyDeserialize) OptionalMapAgentSkillPolicyDeserialize {
	return OptionalMapAgentSkillPolicyDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentMemorySettingsDeserialize {
pub:
	is_set bool
	value  []AgentMemorySettingsDeserialize
}

pub fn make_optional_agent_memory_settings_deserialize(value AgentMemorySettingsDeserialize) OptionalAgentMemorySettingsDeserialize {
	return OptionalAgentMemorySettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentSkillMode {
pub:
	is_set bool
	value  []AgentSkillMode
}

pub fn make_optional_agent_skill_mode(value AgentSkillMode) OptionalAgentSkillMode {
	return OptionalAgentSkillMode{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayAgentSkillSource {
pub:
	is_set bool
	value  [][]AgentSkillSource
}

pub fn make_optional_array_agent_skill_source(value []AgentSkillSource) OptionalArrayAgentSkillSource {
	return OptionalArrayAgentSkillSource{ is_set: true, value: [value] }
}

pub struct AgentSourceBuiltin {
pub:
	kind AgentSourceBuiltinKind
}

pub enum AgentSourceBuiltinKind {
	builtin
}

pub struct AgentSourceCustom {
pub:
	kind AgentSourceCustomKind
}

pub enum AgentSourceCustomKind {
	custom
}

pub struct AgentSourceRegistry {
pub:
	kind    AgentSourceRegistryKind
	version string
	// /**  A newer version the registry offers. */
	update NullableString
}

pub enum AgentSourceRegistryKind {
	registry
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentUsage {
pub:
	is_null bool = true
	value   []AgentUsage
}

pub fn make_nullable_agent_usage(value AgentUsage) NullableAgentUsage {
	return NullableAgentUsage{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentCapabilities {
pub:
	is_set bool
	value  []AgentCapabilities
}

pub fn make_optional_agent_capabilities(value AgentCapabilities) OptionalAgentCapabilities {
	return OptionalAgentCapabilities{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentRetryDeserialize {
pub:
	is_null bool = true
	value   []AgentRetryDeserialize
}

pub fn make_nullable_agent_retry_deserialize(value AgentRetryDeserialize) NullableAgentRetryDeserialize {
	return NullableAgentRetryDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentRetryDeserialize {
pub:
	is_set bool
	value  []NullableAgentRetryDeserialize
}

pub fn make_optional_nullable_agent_retry_deserialize(value NullableAgentRetryDeserialize) OptionalNullableAgentRetryDeserialize {
	return OptionalNullableAgentRetryDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayAgentBackgroundTask {
pub:
	is_set bool
	value  [][]AgentBackgroundTask
}

pub fn make_optional_array_agent_background_task(value []AgentBackgroundTask) OptionalArrayAgentBackgroundTask {
	return OptionalArrayAgentBackgroundTask{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapBool {
pub:
	is_set bool
	value  []map[string]bool
}

pub fn make_optional_map_bool(value map[string]bool) OptionalMapBool {
	return OptionalMapBool{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapAgentSkillMode {
pub:
	is_set bool
	value  []map[string]AgentSkillMode
}

pub fn make_optional_map_agent_skill_mode(value map[string]AgentSkillMode) OptionalMapAgentSkillMode {
	return OptionalMapAgentSkillMode{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentMemoryOverridesDeserialize {
pub:
	is_null bool = true
	value   []AgentMemoryOverridesDeserialize
}

pub fn make_nullable_agent_memory_overrides_deserialize(value AgentMemoryOverridesDeserialize) NullableAgentMemoryOverridesDeserialize {
	return NullableAgentMemoryOverridesDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentMemoryOverridesDeserialize {
pub:
	is_set bool
	value  []NullableAgentMemoryOverridesDeserialize
}

pub fn make_optional_nullable_agent_memory_overrides_deserialize(value NullableAgentMemoryOverridesDeserialize) OptionalNullableAgentMemoryOverridesDeserialize {
	return OptionalNullableAgentMemoryOverridesDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentSessionStats {
pub:
	is_set bool
	value  []AgentSessionStats
}

pub fn make_optional_agent_session_stats(value AgentSessionStats) OptionalAgentSessionStats {
	return OptionalAgentSessionStats{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentInterruptedDeserialize {
pub:
	is_null bool = true
	value   []AgentInterruptedDeserialize
}

pub fn make_nullable_agent_interrupted_deserialize(value AgentInterruptedDeserialize) NullableAgentInterruptedDeserialize {
	return NullableAgentInterruptedDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentInterruptedDeserialize {
pub:
	is_set bool
	value  []NullableAgentInterruptedDeserialize
}

pub fn make_optional_nullable_agent_interrupted_deserialize(value NullableAgentInterruptedDeserialize) OptionalNullableAgentInterruptedDeserialize {
	return OptionalNullableAgentInterruptedDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentRetrySerialize {
pub:
	is_null bool = true
	value   []AgentRetrySerialize
}

pub fn make_nullable_agent_retry_serialize(value AgentRetrySerialize) NullableAgentRetrySerialize {
	return NullableAgentRetrySerialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentMemoryOverridesSerialize {
pub:
	is_null bool = true
	value   []AgentMemoryOverridesSerialize
}

pub fn make_nullable_agent_memory_overrides_serialize(value AgentMemoryOverridesSerialize) NullableAgentMemoryOverridesSerialize {
	return NullableAgentMemoryOverridesSerialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentMemoryOverridesSerialize {
pub:
	is_set bool
	value  []NullableAgentMemoryOverridesSerialize
}

pub fn make_optional_nullable_agent_memory_overrides_serialize(value NullableAgentMemoryOverridesSerialize) OptionalNullableAgentMemoryOverridesSerialize {
	return OptionalNullableAgentMemoryOverridesSerialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentInterruptedSerialize {
pub:
	is_null bool = true
	value   []AgentInterruptedSerialize
}

pub fn make_nullable_agent_interrupted_serialize(value AgentInterruptedSerialize) NullableAgentInterruptedSerialize {
	return NullableAgentInterruptedSerialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentInterruptedSerialize {
pub:
	is_set bool
	value  []NullableAgentInterruptedSerialize
}

pub fn make_optional_nullable_agent_interrupted_serialize(value NullableAgentInterruptedSerialize) OptionalNullableAgentInterruptedSerialize {
	return OptionalNullableAgentInterruptedSerialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentCost {
pub:
	is_null bool = true
	value   []AgentCost
}

pub fn make_nullable_agent_cost(value AgentCost) NullableAgentCost {
	return NullableAgentCost{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAgentCost {
pub:
	is_set bool
	value  []NullableAgentCost
}

pub fn make_optional_nullable_agent_cost(value NullableAgentCost) OptionalNullableAgentCost {
	return OptionalNullableAgentCost{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapFileIconThemeOptions {
pub:
	is_set bool
	value  []map[string]FileIconThemeOptions
}

pub fn make_optional_map_file_icon_theme_options(value map[string]FileIconThemeOptions) OptionalMapFileIconThemeOptions {
	return OptionalMapFileIconThemeOptions{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNavigationBarPosition {
pub:
	is_set bool
	value  []NavigationBarPosition
}

pub fn make_optional_navigation_bar_position(value NavigationBarPosition) OptionalNavigationBarPosition {
	return OptionalNavigationBarPosition{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMainToolbarSettings {
pub:
	is_null bool = true
	value   []MainToolbarSettings
}

pub fn make_nullable_main_toolbar_settings(value MainToolbarSettings) NullableMainToolbarSettings {
	return NullableMainToolbarSettings{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableMainToolbarSettings {
pub:
	is_set bool
	value  []NullableMainToolbarSettings
}

pub fn make_optional_nullable_main_toolbar_settings(value NullableMainToolbarSettings) OptionalNullableMainToolbarSettings {
	return OptionalNullableMainToolbarSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalBackgroundImageSettings {
pub:
	is_set bool
	value  []BackgroundImageSettings
}

pub fn make_optional_background_image_settings(value BackgroundImageSettings) OptionalBackgroundImageSettings {
	return OptionalBackgroundImageSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalPresentationAssistantSettings {
pub:
	is_set bool
	value  []PresentationAssistantSettings
}

pub fn make_optional_presentation_assistant_settings(value PresentationAssistantSettings) OptionalPresentationAssistantSettings {
	return OptionalPresentationAssistantSettings{ is_set: true, value: [value] }
}

pub type ArgumentValueValue = bool | f64 | string

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArtifactKind {
pub:
	is_set bool
	value  []ArtifactKind
}

pub fn make_optional_artifact_kind(value ArtifactKind) OptionalArtifactKind {
	return OptionalArtifactKind{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalImportsOnPaste {
pub:
	is_set bool
	value  []ImportsOnPaste
}

pub fn make_optional_imports_on_paste(value ImportsOnPaste) OptionalImportsOnPaste {
	return OptionalImportsOnPaste{ is_set: true, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct BlockHistoryHeadLinesValue {
pub:
	item0 f64
	item1 f64
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableBlockHistoryHeadLinesValue {
pub:
	is_null bool = true
	value   []BlockHistoryHeadLinesValue
}

pub fn make_nullable_block_history_head_lines_value(value BlockHistoryHeadLinesValue) NullableBlockHistoryHeadLinesValue {
	return NullableBlockHistoryHeadLinesValue{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct BlockHistoryAnchorLines {
pub:
	item0 f64
	item1 f64
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableBlockHistoryAnchor {
pub:
	is_null bool = true
	value   []BlockHistoryAnchor
}

pub fn make_nullable_block_history_anchor(value BlockHistoryAnchor) NullableBlockHistoryAnchor {
	return NullableBlockHistoryAnchor{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayBlockSpotRange {
pub:
	is_null bool = true
	value   [][]BlockSpotRange
}

pub fn make_nullable_array_block_spot_range(value []BlockSpotRange) NullableArrayBlockSpotRange {
	return NullableArrayBlockSpotRange{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableTrackedTip {
pub:
	is_null bool = true
	value   []TrackedTip
}

pub fn make_nullable_tracked_tip(value TrackedTip) NullableTrackedTip {
	return NullableTrackedTip{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableTrackedTip {
pub:
	is_set bool
	value  []NullableTrackedTip
}

pub fn make_optional_nullable_tracked_tip(value NullableTrackedTip) OptionalNullableTrackedTip {
	return OptionalNullableTrackedTip{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableOutgoingCommits {
pub:
	is_null bool = true
	value   []OutgoingCommits
}

pub fn make_nullable_outgoing_commits(value OutgoingCommits) NullableOutgoingCommits {
	return NullableOutgoingCommits{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableOutgoingCommits {
pub:
	is_set bool
	value  []NullableOutgoingCommits
}

pub fn make_optional_nullable_outgoing_commits(value NullableOutgoingCommits) OptionalNullableOutgoingCommits {
	return OptionalNullableOutgoingCommits{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableBranchCreation {
pub:
	is_null bool = true
	value   []BranchCreation
}

pub fn make_nullable_branch_creation(value BranchCreation) NullableBranchCreation {
	return NullableBranchCreation{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableUpstreamTracking {
pub:
	is_null bool = true
	value   []UpstreamTracking
}

pub fn make_nullable_upstream_tracking(value UpstreamTracking) NullableUpstreamTracking {
	return NullableUpstreamTracking{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableUpstreamTracking {
pub:
	is_set bool
	value  []NullableUpstreamTracking
}

pub fn make_optional_nullable_upstream_tracking(value NullableUpstreamTracking) OptionalNullableUpstreamTracking {
	return OptionalNullableUpstreamTracking{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRebaseState {
pub:
	is_null bool = true
	value   []RebaseState
}

pub fn make_nullable_rebase_state(value RebaseState) NullableRebaseState {
	return NullableRebaseState{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableRebaseState {
pub:
	is_set bool
	value  []NullableRebaseState
}

pub fn make_optional_nullable_rebase_state(value NullableRebaseState) OptionalNullableRebaseState {
	return OptionalNullableRebaseState{ is_set: true, value: [value] }
}

pub struct BuildEventStarted {
pub:
	kind   BuildEventStartedKind
	system BuildSystem
	title  string
}

pub enum BuildEventStartedKind {
	started
}

pub struct BuildEventStep {
pub:
	kind    BuildEventStepKind
	command string
	cwd     IpcPath
}

pub enum BuildEventStepKind {
	step
}

pub struct BuildEventOutput {
pub:
	kind   AgentLoginEventOutputType
	text   string
	stderr bool
}

pub struct BuildEventMessage {
pub:
	kind    AgentEntryMessageType
	message BuildMessage
}

pub struct BuildEventProgress {
pub:
	kind     BuildEventProgressKind
	message  string
	fraction NullableF64
}

pub enum BuildEventProgressKind {
	progress
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRange {
pub:
	is_null bool = true
	value   []Range
}

pub fn make_nullable_range(value Range) NullableRange {
	return NullableRange{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMavenModel {
pub:
	is_null bool = true
	value   []MavenModel
}

pub fn make_nullable_maven_model(value MavenModel) NullableMavenModel {
	return NullableMavenModel{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayGradleModel {
pub:
	is_set bool
	value  [][]GradleModel
}

pub fn make_optional_array_gradle_model(value []GradleModel) OptionalArrayGradleModel {
	return OptionalArrayGradleModel{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArraySbtBuild {
pub:
	is_set bool
	value  [][]SbtBuild
}

pub fn make_optional_array_sbt_build(value []SbtBuild) OptionalArraySbtBuild {
	return OptionalArraySbtBuild{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayCMakeProfile {
pub:
	is_null bool = true
	value   [][]CMakeProfile
}

pub fn make_nullable_array_c_make_profile(value []CMakeProfile) NullableArrayCMakeProfile {
	return NullableArrayCMakeProfile{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableArrayCMakeProfile {
pub:
	is_set bool
	value  []NullableArrayCMakeProfile
}

pub fn make_optional_nullable_array_c_make_profile(value NullableArrayCMakeProfile) OptionalNullableArrayCMakeProfile {
	return OptionalNullableArrayCMakeProfile{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableHierarchyItem {
pub:
	is_null bool = true
	value   []HierarchyItem
}

pub fn make_nullable_hierarchy_item(value HierarchyItem) NullableHierarchyItem {
	return NullableHierarchyItem{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableHierarchyItem {
pub:
	is_set bool
	value  []NullableHierarchyItem
}

pub fn make_optional_nullable_hierarchy_item(value NullableHierarchyItem) OptionalNullableHierarchyItem {
	return OptionalNullableHierarchyItem{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableReferencesIncomplete {
pub:
	is_null bool = true
	value   []ReferencesIncomplete
}

pub fn make_nullable_references_incomplete(value ReferencesIncomplete) NullableReferencesIncomplete {
	return NullableReferencesIncomplete{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginIcon {
pub:
	is_null bool = true
	value   []PluginIcon
}

pub fn make_nullable_plugin_icon(value PluginIcon) NullablePluginIcon {
	return NullablePluginIcon{ is_null: false, value: [value] }
}

pub struct ChainUnavailableNotTopFrame {
pub:
	kind ChainUnavailableNotTopFrameKind
}

pub enum ChainUnavailableNotTopFrameKind {
	not_top_frame
}

pub struct ChainUnavailableNotAtChainStart {
pub:
	kind ChainUnavailableNotAtChainStartKind
}

pub enum ChainUnavailableNotAtChainStartKind {
	not_at_chain_start
}

pub struct ChainUnavailableInsideChainLambda {
pub:
	kind ChainUnavailableInsideChainLambdaKind
}

pub enum ChainUnavailableInsideChainLambdaKind {
	inside_chain_lambda
}

pub struct ChainUnavailableNotJavaStreamRoot {
pub:
	kind ChainUnavailableNotJavaStreamRootKind
	root string
}

pub enum ChainUnavailableNotJavaStreamRootKind {
	not_java_stream_root
}

pub struct ChainUnavailableLazyTerminal {
pub:
	kind ChainUnavailableLazyTerminalKind
	op   string
}

pub enum ChainUnavailableLazyTerminalKind {
	lazy_terminal
}

pub struct ChainUnavailableNoTerminal {
pub:
	kind ChainUnavailableNoTerminalKind
}

pub enum ChainUnavailableNoTerminalKind {
	no_terminal
}

pub struct ChainUnavailableUnknownOperation {
pub:
	kind ChainUnavailableUnknownOperationKind
	op   string
}

pub enum ChainUnavailableUnknownOperationKind {
	unknown_operation
}

pub struct ChainUnavailableSyntaxError {
pub:
	kind ChainUnavailableSyntaxErrorKind
}

pub enum ChainUnavailableSyntaxErrorKind {
	syntax_error
}

pub struct ChainUnavailableNoBackend {
pub:
	kind ChainUnavailableNoBackendKind
}

pub enum ChainUnavailableNoBackendKind {
	no_backend
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLinkTarget {
pub:
	is_null bool = true
	value   []LinkTarget
}

pub fn make_nullable_link_target(value LinkTarget) NullableLinkTarget {
	return NullableLinkTarget{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableLinkTarget {
pub:
	is_set bool
	value  []NullableLinkTarget
}

pub fn make_optional_nullable_link_target(value NullableLinkTarget) OptionalNullableLinkTarget {
	return OptionalNullableLinkTarget{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableCommitApplySource {
pub:
	is_null bool = true
	value   []CommitApplySource
}

pub fn make_nullable_commit_apply_source(value CommitApplySource) NullableCommitApplySource {
	return NullableCommitApplySource{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableCommitApplySource {
pub:
	is_set bool
	value  []NullableCommitApplySource
}

pub fn make_optional_nullable_commit_apply_source(value NullableCommitApplySource) OptionalNullableCommitApplySource {
	return OptionalNullableCommitApplySource{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCheckoutMode {
pub:
	is_set bool
	value  []CheckoutMode
}

pub fn make_optional_checkout_mode(value CheckoutMode) OptionalCheckoutMode {
	return OptionalCheckoutMode{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDivergedLocal {
pub:
	is_null bool = true
	value   []DivergedLocal
}

pub fn make_nullable_diverged_local(value DivergedLocal) NullableDivergedLocal {
	return NullableDivergedLocal{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDivergedLocal {
pub:
	is_set bool
	value  []NullableDivergedLocal
}

pub fn make_optional_nullable_diverged_local(value NullableDivergedLocal) OptionalNullableDivergedLocal {
	return OptionalNullableDivergedLocal{ is_set: true, value: [value] }
}

pub struct CheckoutOutcomeDone {
pub:
	kind CheckoutOutcomeDoneKind
}

pub enum CheckoutOutcomeDoneKind {
	done
}

pub struct CheckoutOutcomeLocalChanges {
pub:
	kind  CheckoutOutcomeLocalChangesKind
	files []string
}

pub enum CheckoutOutcomeLocalChangesKind {
	local_changes
}

pub struct CheckoutOutcomeUntrackedFiles {
pub:
	kind    CheckoutOutcomeUntrackedFilesKind
	files   []string
	removed bool
}

pub enum CheckoutOutcomeUntrackedFilesKind {
	untracked_files
}

pub struct CheckoutOutcomeLocalBranchAhead {
pub:
	kind   CheckoutOutcomeLocalBranchAheadKind
	local  string
	remote string
}

pub enum CheckoutOutcomeLocalBranchAheadKind {
	local_branch_ahead
}

pub struct CheckoutOutcomeConflicts {
pub:
	kind  CheckoutOutcomeConflictsKind
	files []string
}

pub enum CheckoutOutcomeConflictsKind {
	conflicts
}

pub struct CheckoutOutcomeRestoreFailed {
pub:
	kind    CheckoutOutcomeRestoreFailedKind
	message string
}

pub enum CheckoutOutcomeRestoreFailedKind {
	restore_failed
}

pub struct CheckoutOutcomeCheckedOutInWorktree {
pub:
	kind   CheckoutOutcomeCheckedOutInWorktreeKind
	branch string
	path   string
}

pub enum CheckoutOutcomeCheckedOutInWorktreeKind {
	checked_out_in_worktree
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableCheckoutRebaseRemote {
pub:
	is_null bool = true
	value   []CheckoutRebaseRemote
}

pub fn make_nullable_checkout_rebase_remote(value CheckoutRebaseRemote) NullableCheckoutRebaseRemote {
	return NullableCheckoutRebaseRemote{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableReferenceAccess {
pub:
	is_null bool = true
	value   []ReferenceAccess
}

pub fn make_nullable_reference_access(value ReferenceAccess) NullableReferenceAccess {
	return NullableReferenceAccess{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableReferenceAccess {
pub:
	is_set bool
	value  []NullableReferenceAccess
}

pub fn make_optional_nullable_reference_access(value NullableReferenceAccess) OptionalNullableReferenceAccess {
	return OptionalNullableReferenceAccess{ is_set: true, value: [value] }
}

pub struct ClipboardAnswerContent {
pub:
	kind ClipboardAnswerContentKind
	text NullableString
	png  NullableString
}

pub enum ClipboardAnswerContentKind {
	content
}

pub struct ClipboardAnswerRefused {
pub:
	kind ClipboardAnswerRefusedKind
}

pub enum ClipboardAnswerRefusedKind {
	refused
}

pub struct ClipboardAnswerFailed {
pub:
	kind    ClipboardAnswerFailedKind
	message string
}

pub enum ClipboardAnswerFailedKind {
	failed
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDiagnostic {
pub:
	is_set bool
	value  [][]Diagnostic
}

pub fn make_optional_array_diagnostic(value []Diagnostic) OptionalArrayDiagnostic {
	return OptionalArrayDiagnostic{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableWorkspaceEdit {
pub:
	is_null bool = true
	value   []WorkspaceEdit
}

pub fn make_nullable_workspace_edit(value WorkspaceEdit) NullableWorkspaceEdit {
	return NullableWorkspaceEdit{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableCommand {
pub:
	is_null bool = true
	value   []Command
}

pub fn make_nullable_command(value Command) NullableCommand {
	return NullableCommand{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayF64 {
pub:
	is_set bool
	value  [][]f64
}

pub fn make_optional_array_f64(value []f64) OptionalArrayF64 {
	return OptionalArrayF64{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapLanguageCodeStyleDeserialize {
pub:
	is_set bool
	value  []map[string]LanguageCodeStyleDeserialize
}

pub fn make_optional_map_language_code_style_deserialize(value map[string]LanguageCodeStyleDeserialize) OptionalMapLanguageCodeStyleDeserialize {
	return OptionalMapLanguageCodeStyleDeserialize{ is_set: true, value: [value] }
}

pub struct CommandAnswerValue {
pub:
	kind  CommandAnswerValueKind
	value NullableString
}

pub enum CommandAnswerValueKind {
	value
}

pub struct CommandAnswerNotFound {
pub:
	kind CommandAnswerNotFoundKind
}

pub enum CommandAnswerNotFoundKind {
	not_found
}

pub struct CommandAnswerFailed {
pub:
	kind  ClipboardAnswerFailedKind
	value string
}

pub struct CommitAnswerDeserializeNoRepository {
pub:
	kind CommitAnswerDeserializeNoRepositoryKind
}

pub enum CommitAnswerDeserializeNoRepositoryKind {
	no_repository
}

pub struct CommitAnswerDeserializeSelection {
pub:
	kind      CommitAnswerDeserializeSelectionKind
	selection CommitSelectionDeserialize
}

pub enum CommitAnswerDeserializeSelectionKind {
	selection
}

pub struct CommitAnswerDeserializeDone {
pub:
	kind CheckoutOutcomeDoneKind
}

pub struct CommitAnswerDeserializeStale {
pub:
	kind CommitAnswerDeserializeStaleKind
}

pub enum CommitAnswerDeserializeStaleKind {
	stale
}

pub struct CommitAnswerSerializeNoRepository {
pub:
	kind CommitAnswerDeserializeNoRepositoryKind
}

pub struct CommitAnswerSerializeSelection {
pub:
	kind      CommitAnswerDeserializeSelectionKind
	selection CommitSelectionSerialize
}

pub struct CommitAnswerSerializeDone {
pub:
	kind CheckoutOutcomeDoneKind
}

pub struct CommitAnswerSerializeStale {
pub:
	kind CommitAnswerDeserializeStaleKind
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCommitApplyKind {
pub:
	is_set bool
	value  []CommitApplyKind
}

pub fn make_optional_commit_apply_kind(value CommitApplyKind) OptionalCommitApplyKind {
	return OptionalCommitApplyKind{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePendingCommitApply {
pub:
	is_null bool = true
	value   []PendingCommitApply
}

pub fn make_nullable_pending_commit_apply(value PendingCommitApply) NullablePendingCommitApply {
	return NullablePendingCommitApply{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullablePendingCommitApply {
pub:
	is_set bool
	value  []NullablePendingCommitApply
}

pub fn make_optional_nullable_pending_commit_apply(value NullablePendingCommitApply) OptionalNullablePendingCommitApply {
	return OptionalNullablePendingCommitApply{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAmendTarget {
pub:
	is_null bool = true
	value   []AmendTarget
}

pub fn make_nullable_amend_target(value AmendTarget) NullableAmendTarget {
	return NullableAmendTarget{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableAmendTarget {
pub:
	is_set bool
	value  []NullableAmendTarget
}

pub fn make_optional_nullable_amend_target(value NullableAmendTarget) OptionalNullableAmendTarget {
	return OptionalNullableAmendTarget{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayPartialCommitFileDeserialize {
pub:
	is_set bool
	value  [][]PartialCommitFileDeserialize
}

pub fn make_optional_array_partial_commit_file_deserialize(value []PartialCommitFileDeserialize) OptionalArrayPartialCommitFileDeserialize {
	return OptionalArrayPartialCommitFileDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDefaultPushTarget {
pub:
	is_null bool = true
	value   []DefaultPushTarget
}

pub fn make_nullable_default_push_target(value DefaultPushTarget) NullableDefaultPushTarget {
	return NullableDefaultPushTarget{ is_null: false, value: [value] }
}

pub struct CommitRequestSelection {
pub:
	kind CommitAnswerDeserializeSelectionKind
}

pub struct CommitRequestSetMessage {
pub:
	kind     CommitRequestSetMessageKind
	revision f64
	message  string
}

pub enum CommitRequestSetMessageKind {
	set_message
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableBool {
pub:
	is_set bool
	value  []NullableBool
}

pub fn make_optional_nullable_bool(value NullableBool) OptionalNullableBool {
	return OptionalNullableBool{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayBool {
pub:
	is_set bool
	value  [][]bool
}

pub fn make_optional_array_bool(value []bool) OptionalArrayBool {
	return OptionalArrayBool{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableComparisonRevision {
pub:
	is_null bool = true
	value   []ComparisonRevision
}

pub fn make_nullable_comparison_revision(value ComparisonRevision) NullableComparisonRevision {
	return NullableComparisonRevision{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableComparisonScope {
pub:
	is_null bool = true
	value   []ComparisonScope
}

pub fn make_nullable_comparison_scope(value ComparisonScope) NullableComparisonScope {
	return NullableComparisonScope{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableCompletionKind {
pub:
	is_null bool = true
	value   []CompletionKind
}

pub fn make_nullable_completion_kind(value CompletionKind) NullableCompletionKind {
	return NullableCompletionKind{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMarkup {
pub:
	is_null bool = true
	value   []Markup
}

pub fn make_nullable_markup(value Markup) NullableMarkup {
	return NullableMarkup{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalLogLevelColors {
pub:
	is_set bool
	value  []LogLevelColors
}

pub fn make_optional_log_level_colors(value LogLevelColors) OptionalLogLevelColors {
	return OptionalLogLevelColors{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableContentDiff {
pub:
	is_null bool = true
	value   []ContentDiff
}

pub fn make_nullable_content_diff(value ContentDiff) NullableContentDiff {
	return NullableContentDiff{ is_null: false, value: [value] }
}

pub struct CoveragePreparedDeserializeReady {
pub:
	status CoveragePreparedDeserializeReadyStatus
	runner string
	// /**  What to launch instead of the configuration. */
	launch RunConfigDeserialize
	report CoverageReportSpec
}

pub enum CoveragePreparedDeserializeReadyStatus {
	ready
}

pub struct CoveragePreparedDeserializeMissingTool {
pub:
	status  CoveragePreparedDeserializeMissingToolStatus
	tool    string
	message string
	install NullableInstallCommand
}

pub enum CoveragePreparedDeserializeMissingToolStatus {
	missing_tool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableInstallCommand {
pub:
	is_null bool = true
	value   []InstallCommand
}

pub fn make_nullable_install_command(value InstallCommand) NullableInstallCommand {
	return NullableInstallCommand{ is_null: false, value: [value] }
}

pub struct CoveragePreparedDeserializeUnsupported {
pub:
	status CoveragePreparedDeserializeUnsupportedStatus
	reason string
}

pub enum CoveragePreparedDeserializeUnsupportedStatus {
	unsupported
}

pub struct CoveragePreparedSerializeReady {
pub:
	status CoveragePreparedDeserializeReadyStatus
	runner string
	// /**  What to launch instead of the configuration. */
	launch RunConfigSerialize
	report CoverageReportSpec
}

pub struct CoveragePreparedSerializeMissingTool {
pub:
	status  CoveragePreparedDeserializeMissingToolStatus
	tool    string
	message string
	install NullableInstallCommand
}

pub struct CoveragePreparedSerializeUnsupported {
pub:
	status CoveragePreparedDeserializeUnsupportedStatus
	reason string
}

pub struct CoverageReportSpecLcov {
pub:
	kind   CoverageReportSpecLcovKind
	runner string
	path   IpcPath
	base   IpcPath
}

pub enum CoverageReportSpecLcovKind {
	lcov
}

pub struct CoverageReportSpecGoProfile {
pub:
	kind         CoverageReportSpecGoProfileKind
	path         IpcPath
	field_module string
	module_dir   IpcPath
}

pub enum CoverageReportSpecGoProfileKind {
	go_profile
}

pub struct CoverageReportSpecSimpleCov {
pub:
	kind CoverageReportSpecSimpleCovKind
	path IpcPath
	base IpcPath
}

pub enum CoverageReportSpecSimpleCovKind {
	simple_cov
}

pub struct CoverageReportSpecJacoco {
pub:
	kind CoverageReportSpecJacocoKind
	dir  IpcPath
}

pub enum CoverageReportSpecJacocoKind {
	jacoco
}

pub struct CoverageReportSpecExported {
pub:
	kind   CoverageReportSpecExportedKind
	runner string
	argv   []string
	cwd    IpcPath
	env    map[string]string
	lcov   IpcPath
}

pub enum CoverageReportSpecExportedKind {
	exported
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapInspectionOverride {
pub:
	is_set bool
	value  []map[string]InspectionOverride
}

pub fn make_optional_map_inspection_override(value map[string]InspectionOverride) OptionalMapInspectionOverride {
	return OptionalMapInspectionOverride{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapArrayString {
pub:
	is_set bool
	value  []map[string][]string
}

pub fn make_optional_map_array_string(value map[string][]string) OptionalMapArrayString {
	return OptionalMapArrayString{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDbDriver {
pub:
	is_set bool
	value  []DbDriver
}

pub fn make_optional_db_driver(value DbDriver) OptionalDbDriver {
	return OptionalDbDriver{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDbSslMode {
pub:
	is_set bool
	value  []DbSslMode
}

pub fn make_optional_db_ssl_mode(value DbSslMode) OptionalDbSslMode {
	return OptionalDbSslMode{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbSsh {
pub:
	is_null bool = true
	value   []DbSsh
}

pub fn make_nullable_db_ssh(value DbSsh) NullableDbSsh {
	return NullableDbSsh{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbSsh {
pub:
	is_set bool
	value  []NullableDbSsh
}

pub fn make_optional_nullable_db_ssh(value NullableDbSsh) OptionalNullableDbSsh {
	return OptionalNullableDbSsh{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbExternalTunnel {
pub:
	is_null bool = true
	value   []DbExternalTunnel
}

pub fn make_nullable_db_external_tunnel(value DbExternalTunnel) NullableDbExternalTunnel {
	return NullableDbExternalTunnel{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbExternalTunnel {
pub:
	is_set bool
	value  []NullableDbExternalTunnel
}

pub fn make_optional_nullable_db_external_tunnel(value NullableDbExternalTunnel) OptionalNullableDbExternalTunnel {
	return OptionalNullableDbExternalTunnel{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbColor {
pub:
	is_null bool = true
	value   []DbColor
}

pub fn make_nullable_db_color(value DbColor) NullableDbColor {
	return NullableDbColor{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbColor {
pub:
	is_set bool
	value  []NullableDbColor
}

pub fn make_optional_nullable_db_color(value NullableDbColor) OptionalNullableDbColor {
	return OptionalNullableDbColor{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDbOptions {
pub:
	is_set bool
	value  []DbOptions
}

pub fn make_optional_db_options(value DbOptions) OptionalDbOptions {
	return OptionalDbOptions{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDbIntrospectionDeserialize {
pub:
	is_set bool
	value  []DbIntrospectionDeserialize
}

pub fn make_optional_db_introspection_deserialize(value DbIntrospectionDeserialize) OptionalDbIntrospectionDeserialize {
	return OptionalDbIntrospectionDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDbProperty {
pub:
	is_set bool
	value  [][]DbProperty
}

pub fn make_optional_array_db_property(value []DbProperty) OptionalArrayDbProperty {
	return OptionalArrayDbProperty{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbSnowflake {
pub:
	is_null bool = true
	value   []DbSnowflake
}

pub fn make_nullable_db_snowflake(value DbSnowflake) NullableDbSnowflake {
	return NullableDbSnowflake{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbSnowflake {
pub:
	is_set bool
	value  []NullableDbSnowflake
}

pub fn make_optional_nullable_db_snowflake(value NullableDbSnowflake) OptionalNullableDbSnowflake {
	return OptionalNullableDbSnowflake{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbDuckLakeDeserialize {
pub:
	is_null bool = true
	value   []DbDuckLakeDeserialize
}

pub fn make_nullable_db_duck_lake_deserialize(value DbDuckLakeDeserialize) NullableDbDuckLakeDeserialize {
	return NullableDbDuckLakeDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbDuckLakeDeserialize {
pub:
	is_set bool
	value  []NullableDbDuckLakeDeserialize
}

pub fn make_optional_nullable_db_duck_lake_deserialize(value NullableDbDuckLakeDeserialize) OptionalNullableDbDuckLakeDeserialize {
	return OptionalNullableDbDuckLakeDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbDuckLakeSerialize {
pub:
	is_null bool = true
	value   []DbDuckLakeSerialize
}

pub fn make_nullable_db_duck_lake_serialize(value DbDuckLakeSerialize) NullableDbDuckLakeSerialize {
	return NullableDbDuckLakeSerialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbDuckLakeSerialize {
pub:
	is_set bool
	value  []NullableDbDuckLakeSerialize
}

pub fn make_optional_nullable_db_duck_lake_serialize(value NullableDbDuckLakeSerialize) OptionalNullableDbDuckLakeSerialize {
	return OptionalNullableDbDuckLakeSerialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDatabaseOutputDestination {
pub:
	is_set bool
	value  []DatabaseOutputDestination
}

pub fn make_optional_database_output_destination(value DatabaseOutputDestination) OptionalDatabaseOutputDestination {
	return OptionalDatabaseOutputDestination{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArraySqlResolutionScope {
pub:
	is_set bool
	value  [][]SqlResolutionScope
}

pub fn make_optional_array_sql_resolution_scope(value []SqlResolutionScope) OptionalArraySqlResolutionScope {
	return OptionalArraySqlResolutionScope{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbKeyKind {
pub:
	is_null bool = true
	value   []DbKeyKind
}

pub fn make_nullable_db_key_kind(value DbKeyKind) NullableDbKeyKind {
	return NullableDbKeyKind{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbKeyKind {
pub:
	is_set bool
	value  []NullableDbKeyKind
}

pub fn make_optional_nullable_db_key_kind(value NullableDbKeyKind) OptionalNullableDbKeyKind {
	return OptionalNullableDbKeyKind{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapDbSchemaSelection {
pub:
	is_set bool
	value  []map[string]DbSchemaSelection
}

pub fn make_optional_map_db_schema_selection(value map[string]DbSchemaSelection) OptionalMapDbSchemaSelection {
	return OptionalMapDbSchemaSelection{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDbTxMode {
pub:
	is_set bool
	value  []DbTxMode
}

pub fn make_optional_db_tx_mode(value DbTxMode) OptionalDbTxMode {
	return OptionalDbTxMode{ is_set: true, value: [value] }
}

pub struct DbRowEditUpdate {
pub:
	kind   DbRowEditUpdateKind
	key    []DbCellValue
	values []DbCellValue
}

pub enum DbRowEditUpdateKind {
	update
}

pub struct DbRowEditInsert {
pub:
	kind   DbRowEditInsertKind
	values []DbCellValue
}

pub enum DbRowEditInsertKind {
	insert
}

pub struct DbRowEditDelete {
pub:
	kind DbRowEditDeleteKind
	key  []DbCellValue
}

pub enum DbRowEditDeleteKind {
	delete
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDbSchemaObject {
pub:
	is_set bool
	value  [][]DbSchemaObject
}

pub fn make_optional_array_db_schema_object(value []DbSchemaObject) OptionalArrayDbSchemaObject {
	return OptionalArrayDbSchemaObject{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDbSnowflakeAuth {
pub:
	is_set bool
	value  []DbSnowflakeAuth
}

pub fn make_optional_db_snowflake_auth(value DbSnowflakeAuth) OptionalDbSnowflakeAuth {
	return OptionalDbSnowflakeAuth{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDbCatalogDatabase {
pub:
	is_set bool
	value  [][]DbCatalogDatabase
}

pub fn make_optional_array_db_catalog_database(value []DbCatalogDatabase) OptionalArrayDbCatalogDatabase {
	return OptionalArrayDbCatalogDatabase{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalSshAuth {
pub:
	is_set bool
	value  []SshAuth
}

pub fn make_optional_ssh_auth(value SshAuth) OptionalSshAuth {
	return OptionalSshAuth{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbQueryResult {
pub:
	is_null bool = true
	value   []DbQueryResult
}

pub fn make_nullable_db_query_result(value DbQueryResult) NullableDbQueryResult {
	return NullableDbQueryResult{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct DbTableDetailsStorageOptionsValueItem {
pub:
	item0 string
	item1 string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayDbTableDetailsStorageOptionsValueItem {
pub:
	is_null bool = true
	value   [][]DbTableDetailsStorageOptionsValueItem
}

pub fn make_nullable_array_db_table_details_storage_options_value_item(value []DbTableDetailsStorageOptionsValueItem) NullableArrayDbTableDetailsStorageOptionsValueItem {
	return NullableArrayDbTableDetailsStorageOptionsValueItem{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableArrayDbTableDetailsStorageOptionsValueItem {
pub:
	is_set bool
	value  []NullableArrayDbTableDetailsStorageOptionsValueItem
}

pub fn make_optional_nullable_array_db_table_details_storage_options_value_item(value NullableArrayDbTableDetailsStorageOptionsValueItem) OptionalNullableArrayDbTableDetailsStorageOptionsValueItem {
	return OptionalNullableArrayDbTableDetailsStorageOptionsValueItem{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbPersistence {
pub:
	is_null bool = true
	value   []DbPersistence
}

pub fn make_nullable_db_persistence(value DbPersistence) NullableDbPersistence {
	return NullableDbPersistence{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDbPersistence {
pub:
	is_set bool
	value  []NullableDbPersistence
}

pub fn make_optional_nullable_db_persistence(value NullableDbPersistence) OptionalNullableDbPersistence {
	return OptionalNullableDbPersistence{ is_set: true, value: [value] }
}

pub struct DbToolJobVariant1 {
pub:
	tool    DbToolJobVariant1Tool
	file    string
	options DbPgDumpOptions
}

pub enum DbToolJobVariant1Tool {
	pg_dump
}

pub struct DbToolJobVariant2 {
pub:
	tool    DbToolJobVariant2Tool
	file    string
	options DbPgRestoreOptions
}

pub enum DbToolJobVariant2Tool {
	pg_restore
}

pub struct DbToolJobVariant3 {
pub:
	tool    DbToolJobVariant3Tool
	file    string
	options DbPsqlOptions
}

pub enum DbToolJobVariant3Tool {
	psql
}

pub struct DbToolJobVariant4 {
pub:
	tool    DbToolJobVariant4Tool
	file    string
	options DbMysqldumpOptions
}

pub enum DbToolJobVariant4Tool {
	mysqldump
}

pub struct DbToolJobVariant5 {
pub:
	tool    DbToolJobVariant5Tool
	file    string
	options DbMysqlOptions
}

pub enum DbToolJobVariant5Tool {
	mysql
}

pub struct DbVisibilityChangeDatabases {
pub:
	kind      DbVisibilityChangeDatabasesKind
	selection DbSchemaSelection
}

pub enum DbVisibilityChangeDatabasesKind {
	databases
}

pub struct DbVisibilityChangeSchemas {
pub:
	kind      DbVisibilityChangeSchemasKind
	selection DbSchemaSelection
}

pub enum DbVisibilityChangeSchemasKind {
	schemas
}

pub struct DbVisibilityChangeDatabaseSchemas {
pub:
	kind      DbVisibilityChangeDatabaseSchemasKind
	database  string
	selection NullableDbSchemaSelection
}

pub enum DbVisibilityChangeDatabaseSchemasKind {
	database_schemas
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbSchemaSelection {
pub:
	is_null bool = true
	value   []DbSchemaSelection
}

pub fn make_nullable_db_schema_selection(value DbSchemaSelection) NullableDbSchemaSelection {
	return NullableDbSchemaSelection{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayDbWorkspaceJoinProjection {
pub:
	is_null bool = true
	value   [][]DbWorkspaceJoinProjection
}

pub fn make_nullable_array_db_workspace_join_projection(value []DbWorkspaceJoinProjection) NullableArrayDbWorkspaceJoinProjection {
	return NullableArrayDbWorkspaceJoinProjection{ is_null: false, value: [value] }
}

pub struct DebugEventStarted {
pub:
	kind    BuildEventStartedKind
	name    string
	adapter string
	parent  NullableF64
}

pub struct DebugEventInitialized {
pub:
	kind DebugEventInitializedKind
}

pub enum DebugEventInitializedKind {
	initialized
}

pub struct DebugEventStopped {
pub:
	kind                AbortStateStoppedKind
	thread_id           f64
	reason              string
	description         NullableString
	all_threads_stopped bool
}

pub struct DebugEventContinued {
pub:
	kind                  DebugEventContinuedKind
	thread_id             f64
	all_threads_continued bool
}

pub enum DebugEventContinuedKind {
	continued
}

pub struct DebugEventOutput {
pub:
	kind     AgentLoginEventOutputType
	category string
	output   string
}

pub struct DebugEventThread {
pub:
	kind      DebugEventThreadKind
	thread_id f64
	started   bool
}

pub enum DebugEventThreadKind {
	thread
}

pub struct DebugEventProgramInput {
pub:
	kind DebugEventProgramInputKind
}

pub enum DebugEventProgramInputKind {
	program_input
}

pub struct DebugEventBreakpointsChanged {
pub:
	kind DebugEventBreakpointsChangedKind
	path IpcPath
}

pub enum DebugEventBreakpointsChangedKind {
	breakpoints_changed
}

pub struct DebugEventTerminated {
pub:
	kind DebugEventTerminatedKind
}

pub enum DebugEventTerminatedKind {
	terminated
}

pub struct DebugEventExited {
pub:
	kind AgentLoginEventExitedType
	code f64
}

pub struct DebugEventHotCodeReplace {
pub:
	kind        DebugEventHotCodeReplaceKind
	change_type string
	message     string
}

pub enum DebugEventHotCodeReplaceKind {
	hot_code_replace
}

pub struct DebugEventFlutterAppStarted {
pub:
	kind DebugEventFlutterAppStartedKind
}

pub enum DebugEventFlutterAppStartedKind {
	flutter_app_started
}

pub struct DebugEventFlutterVmService {
pub:
	kind DebugEventFlutterVmServiceKind
	uri  string
	// /**  The Flutter device the app runs on. */
	device NullableString
}

pub enum DebugEventFlutterVmServiceKind {
	flutter_vm_service
}

pub struct DebugEventFlutterNavigate {
pub:
	kind   DebugEventFlutterNavigateKind
	path   IpcPath
	line   f64
	column f64
}

pub enum DebugEventFlutterNavigateKind {
	flutter_navigate
}

pub struct DebugEventCapabilities {
pub:
	kind DebugEventCapabilitiesKind
}

pub enum DebugEventCapabilitiesKind {
	capabilities
}

pub struct DebugEventInvalidated {
pub:
	kind  DebugEventInvalidatedKind
	areas []string
}

pub enum DebugEventInvalidatedKind {
	invalidated
}

pub struct DebugEventJvmBackend {
pub:
	kind  DebugEventJvmBackendKind
	state JvmBackendState
}

pub enum DebugEventJvmBackendKind {
	jvm_backend
}

pub struct DebugEventJsNetwork {
pub:
	kind  DebugEventJsNetworkKind
	event JsNetworkEvent
}

pub enum DebugEventJsNetworkKind {
	js_network
}

pub struct DebugEventJsNetworkUnavailable {
pub:
	kind DebugEventJsNetworkUnavailableKind
}

pub enum DebugEventJsNetworkUnavailableKind {
	js_network_unavailable
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalHotSwapPolicy {
pub:
	is_set bool
	value  []HotSwapPolicy
}

pub fn make_optional_hot_swap_policy(value HotSwapPolicy) OptionalHotSwapPolicy {
	return OptionalHotSwapPolicy{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalPythonDebuggerSettings {
pub:
	is_set bool
	value  []PythonDebuggerSettings
}

pub fn make_optional_python_debugger_settings(value PythonDebuggerSettings) OptionalPythonDebuggerSettings {
	return OptionalPythonDebuggerSettings{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDecorationColors {
pub:
	is_null bool = true
	value   []DecorationColors
}

pub fn make_nullable_decoration_colors(value DecorationColors) NullableDecorationColors {
	return NullableDecorationColors{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDecorationColors {
pub:
	is_set bool
	value  []NullableDecorationColors
}

pub fn make_optional_nullable_decoration_colors(value NullableDecorationColors) OptionalNullableDecorationColors {
	return OptionalNullableDecorationColors{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableFileDecoration {
pub:
	is_null bool = true
	value   []FileDecoration
}

pub fn make_nullable_file_decoration(value FileDecoration) NullableFileDecoration {
	return NullableFileDecoration{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDependencyUpdate {
pub:
	is_null bool = true
	value   []DependencyUpdate
}

pub fn make_nullable_dependency_update(value DependencyUpdate) NullableDependencyUpdate {
	return NullableDependencyUpdate{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDeploymentType {
pub:
	is_set bool
	value  []DeploymentType
}

pub fn make_optional_deployment_type(value DeploymentType) OptionalDeploymentType {
	return OptionalDeploymentType{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalFtpConnection {
pub:
	is_set bool
	value  []FtpConnection
}

pub fn make_optional_ftp_connection(value FtpConnection) OptionalFtpConnection {
	return OptionalFtpConnection{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDeploymentMapping {
pub:
	is_set bool
	value  [][]DeploymentMapping
}

pub fn make_optional_array_deployment_mapping(value []DeploymentMapping) OptionalArrayDeploymentMapping {
	return OptionalArrayDeploymentMapping{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDeploymentServer {
pub:
	is_set bool
	value  [][]DeploymentServer
}

pub fn make_optional_array_deployment_server(value []DeploymentServer) OptionalArrayDeploymentServer {
	return OptionalArrayDeploymentServer{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDeploymentGroup {
pub:
	is_set bool
	value  [][]DeploymentGroup
}

pub fn make_optional_array_deployment_group(value []DeploymentGroup) OptionalArrayDeploymentGroup {
	return OptionalArrayDeploymentGroup{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAutoUpload {
pub:
	is_set bool
	value  []AutoUpload
}

pub fn make_optional_auto_upload(value AutoUpload) OptionalAutoUpload {
	return OptionalAutoUpload{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDiffSideDeserialize {
pub:
	is_null bool = true
	value   []DiffSideDeserialize
}

pub fn make_nullable_diff_side_deserialize(value DiffSideDeserialize) NullableDiffSideDeserialize {
	return NullableDiffSideDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDiffSideDeserialize {
pub:
	is_set bool
	value  []NullableDiffSideDeserialize
}

pub fn make_optional_nullable_diff_side_deserialize(value NullableDiffSideDeserialize) OptionalNullableDiffSideDeserialize {
	return OptionalNullableDiffSideDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDiffLineSide {
pub:
	is_null bool = true
	value   []DiffLineSide
}

pub fn make_nullable_diff_line_side(value DiffLineSide) NullableDiffLineSide {
	return NullableDiffLineSide{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDiffLineSide {
pub:
	is_set bool
	value  []NullableDiffLineSide
}

pub fn make_optional_nullable_diff_line_side(value NullableDiffLineSide) OptionalNullableDiffLineSide {
	return OptionalNullableDiffLineSide{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayDiffLaunchDeserialize {
pub:
	is_null bool = true
	value   [][]DiffLaunchDeserialize
}

pub fn make_nullable_array_diff_launch_deserialize(value []DiffLaunchDeserialize) NullableArrayDiffLaunchDeserialize {
	return NullableArrayDiffLaunchDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableArrayDiffLaunchDeserialize {
pub:
	is_set bool
	value  []NullableArrayDiffLaunchDeserialize
}

pub fn make_optional_nullable_array_diff_launch_deserialize(value NullableArrayDiffLaunchDeserialize) OptionalNullableArrayDiffLaunchDeserialize {
	return OptionalNullableArrayDiffLaunchDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDiffSideSerialize {
pub:
	is_null bool = true
	value   []DiffSideSerialize
}

pub fn make_nullable_diff_side_serialize(value DiffSideSerialize) NullableDiffSideSerialize {
	return NullableDiffSideSerialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDiffSideSerialize {
pub:
	is_set bool
	value  []NullableDiffSideSerialize
}

pub fn make_optional_nullable_diff_side_serialize(value NullableDiffSideSerialize) OptionalNullableDiffSideSerialize {
	return OptionalNullableDiffSideSerialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayDiffLaunchSerialize {
pub:
	is_null bool = true
	value   [][]DiffLaunchSerialize
}

pub fn make_nullable_array_diff_launch_serialize(value []DiffLaunchSerialize) NullableArrayDiffLaunchSerialize {
	return NullableArrayDiffLaunchSerialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableArrayDiffLaunchSerialize {
pub:
	is_set bool
	value  []NullableArrayDiffLaunchSerialize
}

pub fn make_optional_nullable_array_diff_launch_serialize(value NullableArrayDiffLaunchSerialize) OptionalNullableArrayDiffLaunchSerialize {
	return OptionalNullableArrayDiffLaunchSerialize{ is_set: true, value: [value] }
}

pub struct DiffSideDeserializeRev {
pub:
	field_type DiffSideDeserializeRevType
	rev        string
	path       OptionalNullableString
	label      OptionalNullableString
}

pub enum DiffSideDeserializeRevType {
	rev
}

pub struct DiffSideDeserializeWorktree {
pub:
	field_type   DiffSideDeserializeWorktreeType
	label        OptionalNullableString
	label_detail OptionalNullableString
}

pub enum DiffSideDeserializeWorktreeType {
	worktree
}

pub struct DiffSideDeserializeFile {
pub:
	field_type DiffSideDeserializeFileType
	path       string
	label      OptionalNullableString
}

pub enum DiffSideDeserializeFileType {
	file
}

pub struct DiffSideDeserializeText {
pub:
	field_type   DiffSideDeserializeTextType
	text         string
	label        string
	label_detail OptionalNullableString
}

pub enum DiffSideDeserializeTextType {
	text
}

pub struct DiffSideDeserializeHistory {
pub:
	field_type DiffSideDeserializeHistoryType
	id         string
	label      string
}

pub enum DiffSideDeserializeHistoryType {
	history
}

pub struct DiffSideSerializeRev {
pub:
	field_type DiffSideDeserializeRevType
	rev        string
	path       OptionalNullableString
	label      OptionalNullableString
}

pub struct DiffSideSerializeWorktree {
pub:
	field_type   DiffSideDeserializeWorktreeType
	label        OptionalNullableString
	label_detail OptionalNullableString
}

pub struct DiffSideSerializeFile {
pub:
	field_type DiffSideDeserializeFileType
	path       string
	label      OptionalNullableString
}

pub struct DiffSideSerializeText {
pub:
	field_type   DiffSideDeserializeTextType
	text         string
	label        string
	label_detail OptionalNullableString
}

pub struct DiffSideSerializeHistory {
pub:
	field_type DiffSideDeserializeHistoryType
	id         string
	label      string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableEntryKind {
pub:
	is_null bool = true
	value   []EntryKind
}

pub fn make_nullable_entry_kind(value EntryKind) NullableEntryKind {
	return NullableEntryKind{ is_null: false, value: [value] }
}

pub struct DirenvStatusNotInstalled {
pub:
	kind DirenvStatusNotInstalledKind
}

pub enum DirenvStatusNotInstalledKind {
	not_installed
}

pub struct DirenvStatusBlocked {
pub:
	kind DirenvStatusBlockedKind
}

pub enum DirenvStatusBlockedKind {
	blocked
}

pub struct DirenvStatusFailed {
pub:
	kind    ClipboardAnswerFailedKind
	message string
}

pub struct DirenvStatusChanged {
pub:
	kind DirenvStatusChangedKind
	file string
}

pub enum DirenvStatusChangedKind {
	changed
}

pub struct DockerAvailabilityReady {
pub:
	kind           CoveragePreparedDeserializeReadyStatus
	client_version string
	server_version string
	// /**  Active docker context (`default`, `orbstack`, `desktop-linux`…). */
	context NullableString
}

pub struct DockerAvailabilityNotInstalled {
pub:
	kind DirenvStatusNotInstalledKind
}

pub struct DockerAvailabilityDaemonDown {
pub:
	kind    DockerAvailabilityDaemonDownKind
	message string
	context NullableString
}

pub enum DockerAvailabilityDaemonDownKind {
	daemon_down
}

pub struct DockerEndpointDefault {
pub:
	kind DockerEndpointDefaultKind
}

pub enum DockerEndpointDefaultKind {
	default
}

pub struct DockerEndpointSocket {
pub:
	kind DockerEndpointSocketKind
	path string
}

pub enum DockerEndpointSocketKind {
	socket
}

pub struct DockerEndpointTcp {
pub:
	kind         DockerEndpointTcpKind
	host         string
	tls_cert_dir NullableString
}

pub enum DockerEndpointTcpKind {
	tcp
}

pub struct DockerEndpointContext {
pub:
	kind DockerEndpointContextKind
	name string
}

pub enum DockerEndpointContextKind {
	context
}

pub struct DockerEndpointSsh {
pub:
	kind   DockerEndpointSshKind
	config string
}

pub enum DockerEndpointSshKind {
	ssh
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDockerConnection {
pub:
	is_set bool
	value  [][]DockerConnection
}

pub fn make_optional_array_docker_connection(value []DockerConnection) OptionalArrayDockerConnection {
	return OptionalArrayDockerConnection{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayDockerRegistry {
pub:
	is_set bool
	value  [][]DockerRegistry
}

pub fn make_optional_array_docker_registry(value []DockerRegistry) OptionalArrayDockerRegistry {
	return OptionalArrayDockerRegistry{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableEditorConfigProps {
pub:
	is_null bool = true
	value   []EditorConfigProps
}

pub fn make_nullable_editor_config_props(value EditorConfigProps) NullableEditorConfigProps {
	return NullableEditorConfigProps{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableEditorConfigProps {
pub:
	is_set bool
	value  []NullableEditorConfigProps
}

pub fn make_optional_nullable_editor_config_props(value NullableEditorConfigProps) OptionalNullableEditorConfigProps {
	return OptionalNullableEditorConfigProps{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArgumentValueValue {
pub:
	is_null bool = true
	value   []ArgumentValueValue
}

pub fn make_nullable_argument_value_value(value ArgumentValueValue) NullableArgumentValueValue {
	return NullableArgumentValueValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableNullableArgumentValueValue {
pub:
	is_null bool = true
	value   []NullableArgumentValueValue
}

pub fn make_nullable_nullable_argument_value_value(value NullableArgumentValueValue) NullableNullableArgumentValueValue {
	return NullableNullableArgumentValueValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableIndentStyle {
pub:
	is_null bool = true
	value   []IndentStyle
}

pub fn make_nullable_indent_style(value IndentStyle) NullableIndentStyle {
	return NullableIndentStyle{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLineEnding {
pub:
	is_null bool = true
	value   []LineEnding
}

pub fn make_nullable_line_ending(value LineEnding) NullableLineEnding {
	return NullableLineEnding{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapCustomColorSchemeDeserialize {
pub:
	is_set bool
	value  []map[string]CustomColorSchemeDeserialize
}

pub fn make_optional_map_custom_color_scheme_deserialize(value map[string]CustomColorSchemeDeserialize) OptionalMapCustomColorSchemeDeserialize {
	return OptionalMapCustomColorSchemeDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapMapTextAttributesOverrideDeserialize {
pub:
	is_set bool
	value  []map[string]map[string]TextAttributesOverrideDeserialize
}

pub fn make_optional_map_map_text_attributes_override_deserialize(value map[string]map[string]TextAttributesOverrideDeserialize) OptionalMapMapTextAttributesOverrideDeserialize {
	return OptionalMapMapTextAttributesOverrideDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalRainbowBracketKinds {
pub:
	is_set bool
	value  []RainbowBracketKinds
}

pub fn make_optional_rainbow_bracket_kinds(value RainbowBracketKinds) OptionalRainbowBracketKinds {
	return OptionalRainbowBracketKinds{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalEditorGeneralSettings {
pub:
	is_set bool
	value  []EditorGeneralSettings
}

pub fn make_optional_editor_general_settings(value EditorGeneralSettings) OptionalEditorGeneralSettings {
	return OptionalEditorGeneralSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalEditorAppearanceSettings {
pub:
	is_set bool
	value  []EditorAppearanceSettings
}

pub fn make_optional_editor_appearance_settings(value EditorAppearanceSettings) OptionalEditorAppearanceSettings {
	return OptionalEditorAppearanceSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalBreadcrumbsSettings {
pub:
	is_set bool
	value  []BreadcrumbsSettings
}

pub fn make_optional_breadcrumbs_settings(value BreadcrumbsSettings) OptionalBreadcrumbsSettings {
	return OptionalBreadcrumbsSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCompletionSettings {
pub:
	is_set bool
	value  []CompletionSettings
}

pub fn make_optional_completion_settings(value CompletionSettings) OptionalCompletionSettings {
	return OptionalCompletionSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAutoImportSettings {
pub:
	is_set bool
	value  []AutoImportSettings
}

pub fn make_optional_auto_import_settings(value AutoImportSettings) OptionalAutoImportSettings {
	return OptionalAutoImportSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalFoldingSettings {
pub:
	is_set bool
	value  []FoldingSettings
}

pub fn make_optional_folding_settings(value FoldingSettings) OptionalFoldingSettings {
	return OptionalFoldingSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalEditorTabsSettings {
pub:
	is_set bool
	value  []EditorTabsSettings
}

pub fn make_optional_editor_tabs_settings(value EditorTabsSettings) OptionalEditorTabsSettings {
	return OptionalEditorTabsSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalSmartKeysSettings {
pub:
	is_set bool
	value  []SmartKeysSettings
}

pub fn make_optional_smart_keys_settings(value SmartKeysSettings) OptionalSmartKeysSettings {
	return OptionalSmartKeysSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCodeEditingSettings {
pub:
	is_set bool
	value  []CodeEditingSettings
}

pub fn make_optional_code_editing_settings(value CodeEditingSettings) OptionalCodeEditingSettings {
	return OptionalCodeEditingSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalInlayHintsSettings {
pub:
	is_set bool
	value  []InlayHintsSettings
}

pub fn make_optional_inlay_hints_settings(value InlayHintsSettings) OptionalInlayHintsSettings {
	return OptionalInlayHintsSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalInlineCompletionSettings {
pub:
	is_set bool
	value  []InlineCompletionSettings
}

pub fn make_optional_inline_completion_settings(value InlineCompletionSettings) OptionalInlineCompletionSettings {
	return OptionalInlineCompletionSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCodeStyleSettingsDeserialize {
pub:
	is_set bool
	value  []CodeStyleSettingsDeserialize
}

pub fn make_optional_code_style_settings_deserialize(value CodeStyleSettingsDeserialize) OptionalCodeStyleSettingsDeserialize {
	return OptionalCodeStyleSettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalEncodingSettingsDeserialize {
pub:
	is_set bool
	value  []EncodingSettingsDeserialize
}

pub fn make_optional_encoding_settings_deserialize(value EncodingSettingsDeserialize) OptionalEncodingSettingsDeserialize {
	return OptionalEncodingSettingsDeserialize{ is_set: true, value: [value] }
}

pub struct ErrorDataTool {
pub:
	field_type AgentEntryToolType
	tool       string
	missing    bool
}

pub struct ErrorDataPushRejected {
pub:
	field_type ErrorDataPushRejectedType
	source     string
	upstream   string
	divergence NullablePushDivergence
	// /**  Other refs may already have been published in the same push. */
	report OptionalNullablePushReport
}

pub enum ErrorDataPushRejectedType {
	push_rejected
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePushDivergence {
pub:
	is_null bool = true
	value   []PushDivergence
}

pub fn make_nullable_push_divergence(value PushDivergence) NullablePushDivergence {
	return NullablePushDivergence{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePushReport {
pub:
	is_null bool = true
	value   []PushReport
}

pub fn make_nullable_push_report(value PushReport) NullablePushReport {
	return NullablePushReport{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullablePushReport {
pub:
	is_set bool
	value  []NullablePushReport
}

pub fn make_optional_nullable_push_report(value NullablePushReport) OptionalNullablePushReport {
	return OptionalNullablePushReport{ is_set: true, value: [value] }
}

pub struct ErrorDataPushPartiallyApplied {
pub:
	field_type ErrorDataPushPartiallyAppliedType
	report     PushReport
}

pub enum ErrorDataPushPartiallyAppliedType {
	push_partially_applied
}

pub struct ErrorDataAmendConflict {
pub:
	field_type ErrorDataAmendConflictType
	commit     string
}

pub enum ErrorDataAmendConflictType {
	amend_conflict
}

pub struct ErrorDataJavaBuildProblems {
pub:
	field_type ErrorDataJavaBuildProblemsType
	problems   []string
}

pub enum ErrorDataJavaBuildProblemsType {
	java_build_problems
}

pub struct ErrorDataRemoteBackendBusy {
pub:
	field_type ErrorDataRemoteBackendBusyType
}

pub enum ErrorDataRemoteBackendBusyType {
	remote_backend_busy
}

pub struct ExecutionEventStarted {
pub:
	field_type BuildEventStartedKind
	index      f64
}

pub struct ExecutionEventCompleted {
pub:
	field_type ExecutionEventCompletedType
	index      f64
	outcome    DbStatementOutcome
}

pub enum ExecutionEventCompletedType {
	completed
}

pub struct ExecutionEventDone {
pub:
	field_type CheckoutOutcomeDoneKind
	error      NullableIdeError
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableIdeError {
pub:
	is_null bool = true
	value   []IdeError
}

pub fn make_nullable_ide_error(value IdeError) NullableIdeError {
	return NullableIdeError{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSyntaxNode {
pub:
	is_null bool = true
	value   []SyntaxNode
}

pub fn make_nullable_syntax_node(value SyntaxNode) NullableSyntaxNode {
	return NullableSyntaxNode{ is_null: false, value: [value] }
}

pub struct FieldKindText {
pub:
	field_type  DiffSideDeserializeTextType
	pattern     NullableString
	placeholder string
}

pub struct FieldKindChoice {
pub:
	field_type FieldKindChoiceType
	options    []ChoiceOption
	segmented  bool
}

pub enum FieldKindChoiceType {
	choice
}

pub struct FieldKindCheckbox {
pub:
	field_type FieldKindCheckboxType
}

pub enum FieldKindCheckboxType {
	checkbox
}

pub struct FieldKindSdk {
pub:
	field_type FieldKindSdkType
	sdk        string
	version    bool
	min        NullableString
}

pub enum FieldKindSdkType {
	sdk
}

pub struct FieldKindDependencies {
pub:
	field_type FieldKindDependenciesType
	groups     []DependencyGroup
}

pub enum FieldKindDependenciesType {
	dependencies
}

pub struct FieldValueLabel {
pub:
	kind  FieldValueLabelKind
	value string
}

pub enum FieldValueLabelKind {
	label
}

pub struct FieldValueReadonlyText {
pub:
	kind  FieldValueReadonlyTextKind
	value FieldValueReadonlyTextValue
}

pub enum FieldValueReadonlyTextKind {
	readonly_text
}

pub struct FieldValueReadonlyTextValue {
pub:
	text      string
	multiline bool
}

pub struct FieldValueText {
pub:
	kind  DiffSideDeserializeTextType
	value string
}

pub struct FieldValueMultiline {
pub:
	kind  FieldValueMultilineKind
	value string
}

pub enum FieldValueMultilineKind {
	multiline
}

pub struct FieldValueCheckbox {
pub:
	kind  FieldKindCheckboxType
	value bool
}

pub struct FieldValueChoice {
pub:
	kind  FieldKindChoiceType
	value FieldValueChoiceValue
}

pub struct FieldValueChoiceValue {
pub:
	options  []string
	selected string
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayFileColor {
pub:
	is_set bool
	value  [][]FileColor
}

pub fn make_optional_array_file_color(value []FileColor) OptionalArrayFileColor {
	return OptionalArrayFileColor{ is_set: true, value: [value] }
}

pub struct FileEditEdit {
pub:
	kind  FileEditEditKind
	path  IpcPath
	edits []TextEdit
	// /**  LSP TextDocumentEdit version; null/unversioned edits use content preconditions. */
	version OptionalNullableF64
}

pub enum FileEditEditKind {
	edit
}

pub struct FileEditCreate {
pub:
	kind      FileEditCreateKind
	path      IpcPath
	overwrite bool
}

pub enum FileEditCreateKind {
	create
}

pub struct FileEditRename {
pub:
	kind FileEditRenameKind
	from IpcPath
	to   IpcPath
}

pub enum FileEditRenameKind {
	rename
}

pub struct FileEditDelete {
pub:
	kind      DbRowEditDeleteKind
	path      IpcPath
	recursive bool
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableEntryKind {
pub:
	is_set bool
	value  []NullableEntryKind
}

pub fn make_optional_nullable_entry_kind(value NullableEntryKind) OptionalNullableEntryKind {
	return OptionalNullableEntryKind{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapFileTypeAssociation {
pub:
	is_set bool
	value  []map[string]FileTypeAssociation
}

pub fn make_optional_map_file_type_association(value map[string]FileTypeAssociation) OptionalMapFileTypeAssociation {
	return OptionalMapFileTypeAssociation{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapComposeFileOverride {
pub:
	is_set bool
	value  []map[string]ComposeFileOverride
}

pub fn make_optional_map_compose_file_override(value map[string]ComposeFileOverride) OptionalMapComposeFileOverride {
	return OptionalMapComposeFileOverride{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableChangeKind {
pub:
	is_null bool = true
	value   []ChangeKind
}

pub fn make_nullable_change_kind(value ChangeKind) NullableChangeKind {
	return NullableChangeKind{ is_null: false, value: [value] }
}

pub struct FlutterDaemonStatusStopped {
pub:
	kind AbortStateStoppedKind
}

pub struct FlutterDaemonStatusStarting {
pub:
	kind FlutterDaemonStatusStartingKind
}

pub enum FlutterDaemonStatusStartingKind {
	starting
}

pub struct FlutterDaemonStatusReady {
pub:
	kind CoveragePreparedDeserializeReadyStatus
}

pub struct FlutterDaemonStatusNotInstalled {
pub:
	kind DirenvStatusNotInstalledKind
}

pub struct FlutterDaemonStatusFailed {
pub:
	kind    ClipboardAnswerFailedKind
	message string
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayFlutterEmulator {
pub:
	is_set bool
	value  [][]FlutterEmulator
}

pub fn make_optional_array_flutter_emulator(value []FlutterEmulator) OptionalArrayFlutterEmulator {
	return OptionalArrayFlutterEmulator{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalFoldingOutlineVisibility {
pub:
	is_set bool
	value  []FoldingOutlineVisibility
}

pub fn make_optional_folding_outline_visibility(value FoldingOutlineVisibility) OptionalFoldingOutlineVisibility {
	return OptionalFoldingOutlineVisibility{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableExternalFormatter {
pub:
	is_null bool = true
	value   []ExternalFormatter
}

pub fn make_nullable_external_formatter(value ExternalFormatter) NullableExternalFormatter {
	return NullableExternalFormatter{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableExternalFormatter {
pub:
	is_set bool
	value  []NullableExternalFormatter
}

pub fn make_optional_nullable_external_formatter(value NullableExternalFormatter) OptionalNullableExternalFormatter {
	return OptionalNullableExternalFormatter{ is_set: true, value: [value] }
}

pub struct FsConnectionSftp {
pub:
	kind FsConnectionSftpKind
	ssh  string
}

pub enum FsConnectionSftpKind {
	sftp
}

pub struct FsConnectionFtp {
pub:
	kind   FsConnectionFtpKind
	server string
	secure bool
	ftp    FtpConnection
}

pub enum FsConnectionFtpKind {
	ftp
}

pub struct FsConnectionLocal {
pub:
	kind FsConnectionLocalKind
}

pub enum FsConnectionLocalKind {
	local
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDateFormatSettings {
pub:
	is_set bool
	value  []DateFormatSettings
}

pub fn make_optional_date_format_settings(value DateFormatSettings) OptionalDateFormatSettings {
	return OptionalDateFormatSettings{ is_set: true, value: [value] }
}

pub struct GhAccountReposReady {
pub:
	kind  CoveragePreparedDeserializeReadyStatus
	login string
	repos []GhAccountRepo
}

pub struct GhAccountReposNotInstalled {
pub:
	kind DirenvStatusNotInstalledKind
}

pub struct GhAccountReposNotLoggedIn {
pub:
	kind    GhAccountReposNotLoggedInKind
	message string
}

pub enum GhAccountReposNotLoggedInKind {
	not_logged_in
}

pub struct GhAccountReposError {
pub:
	kind    AgentCliUpdateResultErrorStatus
	message string
}

pub struct GhAvailabilityReady {
pub:
	kind CoveragePreparedDeserializeReadyStatus
	repo GhRepo
	// /**  The signed-in user. */
	login NullableString
}

pub struct GhAvailabilityNotInstalled {
pub:
	kind DirenvStatusNotInstalledKind
}

pub struct GhAvailabilityNotLoggedIn {
pub:
	kind    GhAccountReposNotLoggedInKind
	message string
}

pub struct GhAvailabilityNotGitHub {
pub:
	kind    GhAvailabilityNotGitHubKind
	message string
}

pub enum GhAvailabilityNotGitHubKind {
	not_git_hub
}

pub struct GhAvailabilityError {
pub:
	kind    AgentCliUpdateResultErrorStatus
	message string
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGitAnnotateMovement {
pub:
	is_set bool
	value  []GitAnnotateMovement
}

pub fn make_optional_git_annotate_movement(value GitAnnotateMovement) OptionalGitAnnotateMovement {
	return OptionalGitAnnotateMovement{ is_set: true, value: [value] }
}

pub struct GitOperationResultVariant2 {
pub:
	rebased HistoryTip
}

pub struct GitOperationResultVariant3 {
pub:
	empty_cherry_picks f64
	action             EmptyCherryPickAction
}

pub struct GitOperationDeserializeVariant1 {
pub:
	op GitOperationDeserializeVariant1Op
}

pub enum GitOperationDeserializeVariant1Op {
	field_continue
}

pub struct GitOperationDeserializeVariant2 {
pub:
	op         GitOperationDeserializeVariant2Op
	checkpoint string
	message    string
	options    OptionalApplyCommitOptions
}

pub enum GitOperationDeserializeVariant2Op {
	continue_reviewed_apply
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalApplyCommitOptions {
pub:
	is_set bool
	value  []ApplyCommitOptions
}

pub fn make_optional_apply_commit_options(value ApplyCommitOptions) OptionalApplyCommitOptions {
	return OptionalApplyCommitOptions{ is_set: true, value: [value] }
}

pub struct GitOperationDeserializeVariant3 {
pub:
	op     GitOperationDeserializeVariant3Op
	branch NullableString
	head   string
	target string
}

pub enum GitOperationDeserializeVariant3Op {
	finish_merge
}

pub struct GitOperationDeserializeVariant4 {
pub:
	op GitOperationDeserializeVariant4Op
}

pub enum GitOperationDeserializeVariant4Op {
	stage_and_continue
}

pub struct GitOperationDeserializeVariant5 {
pub:
	op              GitOperationDeserializeVariant5Op
	expected        OptionalNullableString
	expected_rebase OptionalNullableRebaseState
}

pub enum GitOperationDeserializeVariant5Op {
	abort
}

pub struct GitOperationDeserializeVariant6 {
pub:
	op GitOperationDeserializeVariant6Op
}

pub enum GitOperationDeserializeVariant6Op {
	skip
}

pub struct GitOperationDeserializeVariant7 {
pub:
	op                GitOperationDeserializeVariant7Op
	commits           []string
	record_origin     OptionalBool
	record_origin_for OptionalArrayString
}

pub enum GitOperationDeserializeVariant7Op {
	cherry_pick
}

pub struct GitOperationDeserializeVariant8 {
pub:
	op      GitOperationDeserializeVariant8Op
	commits []string
}

pub enum GitOperationDeserializeVariant8Op {
	revert
}

pub struct GitOperationDeserializeVariant9 {
pub:
	op     GitOperationDeserializeVariant9Op
	commit string
	mode   ResetMode
}

pub enum GitOperationDeserializeVariant9Op {
	reset
}

pub struct GitOperationDeserializeVariant10 {
pub:
	op      GitOperationDeserializeVariant10Op
	base    NullableString
	entries []RebaseEntry
}

pub enum GitOperationDeserializeVariant10Op {
	interactive_rebase
}

pub struct GitOperationDeserializeVariant11 {
pub:
	op          GitOperationDeserializeVariant11Op
	plan        CheckoutRebasePlan
	shelf_batch NullableString
}

pub enum GitOperationDeserializeVariant11Op {
	checkout_rebase
}

pub struct GitOperationDeserializeVariant12 {
pub:
	op          GitOperationDeserializeVariant12Op
	plan        BranchRebasePlan
	shelf_batch NullableString
}

pub enum GitOperationDeserializeVariant12Op {
	rebase_branch
}

pub struct GitOperationDeserializeVariant13 {
pub:
	op            GitOperationDeserializeVariant13Op
	commit        string
	expected_head HistoryTip
	paths         []string
}

pub enum GitOperationDeserializeVariant13Op {
	drop_commit_changes
}

pub struct GitOperationSerializeVariant1 {
pub:
	op GitOperationDeserializeVariant1Op
}

pub struct GitOperationSerializeVariant2 {
pub:
	op         GitOperationDeserializeVariant2Op
	checkpoint string
	message    string
	options    ApplyCommitOptions
}

pub struct GitOperationSerializeVariant3 {
pub:
	op     GitOperationDeserializeVariant3Op
	branch NullableString
	head   string
	target string
}

pub struct GitOperationSerializeVariant4 {
pub:
	op GitOperationDeserializeVariant4Op
}

pub struct GitOperationSerializeVariant5 {
pub:
	op              GitOperationDeserializeVariant5Op
	expected        NullableString
	expected_rebase OptionalNullableRebaseState
}

pub struct GitOperationSerializeVariant6 {
pub:
	op GitOperationDeserializeVariant6Op
}

pub struct GitOperationSerializeVariant7 {
pub:
	op                GitOperationDeserializeVariant7Op
	commits           []string
	record_origin     bool
	record_origin_for []string
}

pub struct GitOperationSerializeVariant8 {
pub:
	op      GitOperationDeserializeVariant8Op
	commits []string
}

pub struct GitOperationSerializeVariant9 {
pub:
	op     GitOperationDeserializeVariant9Op
	commit string
	mode   ResetMode
}

pub struct GitOperationSerializeVariant10 {
pub:
	op      GitOperationDeserializeVariant10Op
	base    NullableString
	entries []RebaseEntry
}

pub struct GitOperationSerializeVariant11 {
pub:
	op          GitOperationDeserializeVariant11Op
	plan        CheckoutRebasePlan
	shelf_batch NullableString
}

pub struct GitOperationSerializeVariant12 {
pub:
	op          GitOperationDeserializeVariant12Op
	plan        BranchRebasePlan
	shelf_batch NullableString
}

pub struct GitOperationSerializeVariant13 {
pub:
	op            GitOperationDeserializeVariant13Op
	commit        string
	expected_head HistoryTip
	paths         []string
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGitAnnotateSettings {
pub:
	is_set bool
	value  []GitAnnotateSettings
}

pub fn make_optional_git_annotate_settings(value GitAnnotateSettings) OptionalGitAnnotateSettings {
	return OptionalGitAnnotateSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGitSaveChangesPolicy {
pub:
	is_set bool
	value  []GitSaveChangesPolicy
}

pub fn make_optional_git_save_changes_policy(value GitSaveChangesPolicy) OptionalGitSaveChangesPolicy {
	return OptionalGitSaveChangesPolicy{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalFetchTagsMode {
pub:
	is_set bool
	value  []FetchTagsMode
}

pub fn make_optional_fetch_tags_mode(value FetchTagsMode) OptionalFetchTagsMode {
	return OptionalFetchTagsMode{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalEmptyCherryPickAction {
pub:
	is_set bool
	value  []EmptyCherryPickAction
}

pub fn make_optional_empty_cherry_pick_action(value EmptyCherryPickAction) OptionalEmptyCherryPickAction {
	return OptionalEmptyCherryPickAction{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalStashDiffTarget {
pub:
	is_set bool
	value  []StashDiffTarget
}

pub fn make_optional_stash_diff_target(value StashDiffTarget) OptionalStashDiffTarget {
	return OptionalStashDiffTarget{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGoBuildTags {
pub:
	is_set bool
	value  []GoBuildTags
}

pub fn make_optional_go_build_tags(value GoBuildTags) OptionalGoBuildTags {
	return OptionalGoBuildTags{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGoModules {
pub:
	is_set bool
	value  []GoModules
}

pub fn make_optional_go_modules(value GoModules) OptionalGoModules {
	return OptionalGoModules{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGradleDistribution {
pub:
	is_set bool
	value  []GradleDistribution
}

pub fn make_optional_gradle_distribution(value GradleDistribution) OptionalGradleDistribution {
	return OptionalGradleDistribution{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGradleRunUsing {
pub:
	is_set bool
	value  []GradleRunUsing
}

pub fn make_optional_gradle_run_using(value GradleRunUsing) OptionalGradleRunUsing {
	return OptionalGradleRunUsing{ is_set: true, value: [value] }
}

pub struct HeapCaptureResultReady {
pub:
	status   CoveragePreparedDeserializeReadyStatus
	snapshot HeapSnapshotInfo
}

pub struct HeapCaptureResultUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason JvmHeapUnavailable
}

pub enum HeapCaptureResultUnavailableStatus {
	unavailable
}

pub struct HeapCaptureResultCancelled {
pub:
	status AbortStateCancelledKind
}

pub struct HeapEdgeField {
pub:
	kind HeapEdgeFieldKind
	name string
}

pub enum HeapEdgeFieldKind {
	field
}

pub struct HeapEdgeElement {
pub:
	kind  HeapEdgeElementKind
	index f64
}

pub enum HeapEdgeElementKind {
	element
}

pub struct HeapEdgeStatic {
pub:
	kind HeapEdgeStaticKind
	name string
}

pub enum HeapEdgeStaticKind {
	field_static
}

pub struct HeapEdgeClassOf {
pub:
	kind HeapEdgeClassOfKind
}

pub enum HeapEdgeClassOfKind {
	class_of
}

pub struct HeapEdgeSuperClass {
pub:
	kind HeapEdgeSuperClassKind
}

pub enum HeapEdgeSuperClassKind {
	super_class
}

pub struct HeapEdgeClassLoader {
pub:
	kind HeapEdgeClassLoaderKind
}

pub enum HeapEdgeClassLoaderKind {
	class_loader
}

pub struct HeapEdgeRoot {
pub:
	kind   HeapEdgeRootKind
	root   HeapRootKind
	thread NullableString
}

pub enum HeapEdgeRootKind {
	root
}

pub struct HeapOpenResultReady {
pub:
	status   CoveragePreparedDeserializeReadyStatus
	snapshot HeapSnapshotInfo
}

pub struct HeapOpenResultNotEnoughDiskSpace {
pub:
	status    HeapOpenResultNotEnoughDiskSpaceStatus
	needed    f64
	available f64
}

pub enum HeapOpenResultNotEnoughDiskSpaceStatus {
	not_enough_disk_space
}

pub struct HeapOpenResultCancelled {
pub:
	status AbortStateCancelledKind
}

pub struct HeapOriginCaptured {
pub:
	kind                  HeapOriginCapturedKind
	session               DebugSessionId
	pid                   f64
	java_version          string
	taken_while_suspended bool
	dump_ms               f64
}

pub enum HeapOriginCapturedKind {
	captured
}

pub struct HeapOriginFile {
pub:
	kind DiffSideDeserializeFileType
	path IpcPath
}

pub struct HeapProgressDumping {
pub:
	field_type HeapProgressDumpingType
}

pub enum HeapProgressDumpingType {
	dumping
}

pub struct HeapProgressAnalyzing {
pub:
	field_type HeapProgressAnalyzingType
	phase      HeapPhase
	done       f64
	total      f64
}

pub enum HeapProgressAnalyzingType {
	analyzing
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalHistoryKind {
pub:
	is_set bool
	value  []HistoryKind
}

pub fn make_optional_history_kind(value HistoryKind) OptionalHistoryKind {
	return OptionalHistoryKind{ is_set: true, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (3 elements).
pub struct HostMetricsLoadAverageValue {
pub:
	item0 NullableF64
	item1 NullableF64
	item2 NullableF64
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableHostMetricsLoadAverageValue {
pub:
	is_null bool = true
	value   []HostMetricsLoadAverageValue
}

pub fn make_nullable_host_metrics_load_average_value(value HostMetricsLoadAverageValue) NullableHostMetricsLoadAverageValue {
	return NullableHostMetricsLoadAverageValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableHttpResponse {
pub:
	is_null bool = true
	value   []HttpResponse
}

pub fn make_nullable_http_response(value HttpResponse) NullableHttpResponse {
	return NullableHttpResponse{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct HttpResponseHeadersItem {
pub:
	item0 string
	item1 string
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayRedirectHop {
pub:
	is_set bool
	value  [][]RedirectHop
}

pub fn make_optional_array_redirect_hop(value []RedirectHop) OptionalArrayRedirectHop {
	return OptionalArrayRedirectHop{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableErrorData {
pub:
	is_null bool = true
	value   []ErrorData
}

pub fn make_nullable_error_data(value ErrorData) NullableErrorData {
	return NullableErrorData{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableErrorData {
pub:
	is_set bool
	value  []NullableErrorData
}

pub fn make_optional_nullable_error_data(value NullableErrorData) OptionalNullableErrorData {
	return OptionalNullableErrorData{ is_set: true, value: [value] }
}

pub struct IdeEventDbSourcesChanged {
pub:
	field_type IdeEventDbSourcesChangedType
}

pub enum IdeEventDbSourcesChangedType {
	db_sources_changed
}

pub struct IdeEventPlotAdded {
pub:
	field_type IdeEventPlotAddedType
	path       string
}

pub enum IdeEventPlotAddedType {
	plot_added
}

pub struct IdeEventMcpRequest {
pub:
	field_type IdeEventMcpRequestType
	id         f64
	request    McpUiRequest
}

pub enum IdeEventMcpRequestType {
	mcp_request
}

pub struct IdeEventMcpRequestClosed {
pub:
	field_type IdeEventMcpRequestClosedType
	id         f64
}

pub enum IdeEventMcpRequestClosedType {
	mcp_request_closed
}

pub struct IdeEventWindowGroupsChanged {
pub:
	field_type IdeEventWindowGroupsChangedType
}

pub enum IdeEventWindowGroupsChangedType {
	window_groups_changed
}

pub struct IdeEventMcpBackgroundProjectsChanged {
pub:
	field_type IdeEventMcpBackgroundProjectsChangedType
}

pub enum IdeEventMcpBackgroundProjectsChangedType {
	mcp_background_projects_changed
}

pub struct IdeEventWindowFullscreenChanged {
pub:
	field_type IdeEventWindowFullscreenChangedType
}

pub enum IdeEventWindowFullscreenChangedType {
	window_fullscreen_changed
}

pub struct IdeEventRemoteConnectionLost {
pub:
	field_type IdeEventRemoteConnectionLostType
	host       string
	taken_over OptionalBool
}

pub enum IdeEventRemoteConnectionLostType {
	remote_connection_lost
}

pub struct IdeEventProjectTrustChanged {
pub:
	field_type IdeEventProjectTrustChangedType
	root       IpcPath
	trusted    bool
}

pub enum IdeEventProjectTrustChangedType {
	project_trust_changed
}

pub struct IdeEventDirenv {
pub:
	field_type IdeEventDirenvType
	root       IpcPath
	status     DirenvStatus
}

pub enum IdeEventDirenvType {
	direnv
}

pub struct IdeEventFlutterDevices {
pub:
	field_type IdeEventFlutterDevicesType
	list       FlutterDeviceList
}

pub enum IdeEventFlutterDevicesType {
	flutter_devices
}

pub struct IdeEventFsChanged {
pub:
	field_type IdeEventFsChangedType
	created    []IpcPath
	modified   []IpcPath
	removed    []IpcPath
	// /**  Subtrees whose ignore rules changed, after the matchers were rebuilt. */
	ignore_rules OptionalArrayString
}

pub enum IdeEventFsChangedType {
	fs_changed
}

pub struct IdeEventExcludedDirsChanged {
pub:
	field_type IdeEventExcludedDirsChangedType
	dirs       []IpcPath
}

pub enum IdeEventExcludedDirsChangedType {
	excluded_dirs_changed
}

pub struct IdeEventDocPatched {
pub:
	field_type   IdeEventDocPatchedType
	doc          DocId
	base_version f64
	version      f64
	changes      []TextChange
	// /**  Part of a grouped transaction; the editor must not record a file-local undo. */
	workspace_edit OptionalBool
}

pub enum IdeEventDocPatchedType {
	doc_patched
}

pub struct IdeEventDocDirty {
pub:
	field_type IdeEventDocDirtyType
	doc        DocId
	dirty      bool
	// /**  Text version when this transition occurred, including when it was saved. */
	version f64
}

pub enum IdeEventDocDirtyType {
	doc_dirty
}

pub struct IdeEventDocDiskConflict {
pub:
	field_type IdeEventDocDiskConflictType
	doc        DocId
	path       string
}

pub enum IdeEventDocDiskConflictType {
	doc_disk_conflict
}

pub struct IdeEventWorkspaceEditApplied {
pub:
	field_type IdeEventWorkspaceEditAppliedType
	id         f64
	paths      []IpcPath
	// /**  Files the edit renamed, as the edit named them: editors open on them follow. */
	moves []FileMove
	// /**
	//  *  Made by an agent through the MCP server's tools: undoable like a refactoring, but
	//  *  not announced as one.
	//  */
	by_agent bool
}

pub enum IdeEventWorkspaceEditAppliedType {
	workspace_edit_applied
}

pub struct IdeEventDocLanguage {
pub:
	field_type IdeEventDocLanguageType
	doc        DocId
	language   LanguageId
	// /**  See `DocumentInfo::ui_mode`. */
	ui_mode NullableString
}

pub enum IdeEventDocLanguageType {
	doc_language
}

pub struct IdeEventDiagnostics {
pub:
	field_type IdeEventDiagnosticsType
	path       IpcPath
	source     string
	items      []Diagnostic
}

pub enum IdeEventDiagnosticsType {
	diagnostics
}

pub struct IdeEventTask {
pub:
	field_type AgentEventDeserializeTaskType
	id         TaskId
	title      string
	message    NullableString
	fraction   NullableF64
	done       bool
	// /**  The UI may stop it with `cancel_task(id)` (see [`crate::task`]). */
	cancellable bool
}

pub struct IdeEventIndexState {
pub:
	field_type IdeEventIndexStateType
	indexing   bool
	files      f64
	symbols    f64
}

pub enum IdeEventIndexStateType {
	index_state
}

pub struct IdeEventVcsChanged {
pub:
	field_type IdeEventVcsChangedType
	root       IpcPath
}

pub enum IdeEventVcsChangedType {
	vcs_changed
}

pub struct IdeEventLanguageServer {
pub:
	field_type IdeEventLanguageServerType
	server     ServerId
	name       string
	// /**  What the user sees as the server when another program serves in its place. */
	label   OptionalNullableString
	status  ServerStatus
	message NullableString
}

pub enum IdeEventLanguageServerType {
	language_server
}

pub struct IdeEventLanguageServerWarning {
pub:
	field_type   IdeEventLanguageServerWarningType
	name         string
	message      string
	install_tool string
}

pub enum IdeEventLanguageServerWarningType {
	language_server_warning
}

pub struct IdeEventLanguageServerRemoved {
pub:
	field_type IdeEventLanguageServerRemovedType
	server     ServerId
}

pub enum IdeEventLanguageServerRemovedType {
	language_server_removed
}

pub struct IdeEventLspRefresh {
pub:
	field_type IdeEventLspRefreshType
	server     ServerId
	kind       LspRefreshKind
}

pub enum IdeEventLspRefreshType {
	lsp_refresh
}

pub struct IdeEventLspMessageRequest {
pub:
	field_type IdeEventLspMessageRequestType
	id         f64
	server     string
	message    string
	actions    []string
}

pub enum IdeEventLspMessageRequestType {
	lsp_message_request
}

pub struct IdeEventLspShowDocument {
pub:
	field_type IdeEventLspShowDocumentType
	uri        string
	path       NullableString
	selection  NullableRange
	take_focus bool
}

pub enum IdeEventLspShowDocumentType {
	lsp_show_document
}

pub struct IdeEventLspMessageRequestDone {
pub:
	field_type IdeEventLspMessageRequestDoneType
	id         f64
}

pub enum IdeEventLspMessageRequestDoneType {
	lsp_message_request_done
}

pub struct IdeEventTerminalExited {
pub:
	field_type IdeEventTerminalExitedType
	terminal   TerminalId
	code       NullableF64
}

pub enum IdeEventTerminalExitedType {
	terminal_exited
}

pub struct IdeEventRunExited {
pub:
	field_type IdeEventRunExitedType
	run        RunId
	code       NullableF64
}

pub enum IdeEventRunExitedType {
	run_exited
}

pub struct IdeEventDebug {
pub:
	field_type IdeEventDebugType
	session    DebugSessionId
	event      DebugEvent
}

pub enum IdeEventDebugType {
	debug
}

pub struct IdeEventNotify {
pub:
	field_type IdeEventNotifyType
	level      NotifyLevel
	title      string
	body       NullableString
}

pub enum IdeEventNotifyType {
	notify
}

pub struct IdeEventSettingsChanged {
pub:
	field_type IdeEventSettingsChangedType
	key        string
}

pub enum IdeEventSettingsChangedType {
	settings_changed
}

pub struct IdeEventUpdateStatusChanged {
pub:
	field_type IdeEventUpdateStatusChangedType
	status     UpdateStatus
}

pub enum IdeEventUpdateStatusChangedType {
	update_status_changed
}

pub struct IdeEventUpdateAvailable {
pub:
	field_type IdeEventUpdateAvailableType
	update     UpdateInfo
}

pub enum IdeEventUpdateAvailableType {
	update_available
}

pub struct IdeEventProjectRootsChanged {
pub:
	field_type IdeEventProjectRootsChangedType
	root       IpcPath
}

pub enum IdeEventProjectRootsChangedType {
	project_roots_changed
}

pub struct IdeEventAskpass {
pub:
	field_type IdeEventAskpassType
	id         f64
	prompt     string
	kind       AskpassKind
	// /**  The dialog offers "Remember" for the answer (git HTTPS passwords). */
	remember bool
}

pub enum IdeEventAskpassType {
	askpass
}

pub struct IdeEventAskpassDone {
pub:
	field_type IdeEventAskpassDoneType
	id         f64
}

pub enum IdeEventAskpassDoneType {
	askpass_done
}

pub struct IdeEventNotebookKernel {
pub:
	field_type IdeEventNotebookKernelType
	// /**  Backend document incarnation; stale queued events cannot target a reopen. */
	id      string
	path    IpcPath
	state   string
	message NullableString
}

pub enum IdeEventNotebookKernelType {
	notebook_kernel
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullablePluginIcon {
pub:
	is_set bool
	value  []NullablePluginIcon
}

pub fn make_optional_nullable_plugin_icon(value NullablePluginIcon) OptionalNullablePluginIcon {
	return OptionalNullablePluginIcon{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCodeVisionPosition {
pub:
	is_set bool
	value  []CodeVisionPosition
}

pub fn make_optional_code_vision_position(value CodeVisionPosition) OptionalCodeVisionPosition {
	return OptionalCodeVisionPosition{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLocation {
pub:
	is_null bool = true
	value   []Location
}

pub fn make_nullable_location(value Location) NullableLocation {
	return NullableLocation{ is_null: false, value: [value] }
}

pub struct InspectEventStarted {
pub:
	field_type BuildEventStartedKind
	total      f64
}

pub struct InspectEventFile {
pub:
	field_type DiffSideDeserializeFileType
	file       InspectedFile
	done       f64
}

pub struct InspectEventDone {
pub:
	field_type CheckoutOutcomeDoneKind
	summary    InspectSummary
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableInspectionLevel {
pub:
	is_null bool = true
	value   []InspectionLevel
}

pub fn make_nullable_inspection_level(value InspectionLevel) NullableInspectionLevel {
	return NullableInspectionLevel{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableInspectionLevel {
pub:
	is_set bool
	value  []NullableInspectionLevel
}

pub fn make_optional_nullable_inspection_level(value NullableInspectionLevel) OptionalNullableInspectionLevel {
	return OptionalNullableInspectionLevel{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMapBool {
pub:
	is_null bool = true
	value   []map[string]bool
}

pub fn make_nullable_map_bool(value map[string]bool) NullableMapBool {
	return NullableMapBool{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableMapBool {
pub:
	is_set bool
	value  []NullableMapBool
}

pub fn make_optional_nullable_map_bool(value NullableMapBool) OptionalNullableMapBool {
	return OptionalNullableMapBool{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapCustomInspectionProfile {
pub:
	is_set bool
	value  []map[string]CustomInspectionProfile
}

pub fn make_optional_map_custom_inspection_profile(value map[string]CustomInspectionProfile) OptionalMapCustomInspectionProfile {
	return OptionalMapCustomInspectionProfile{ is_set: true, value: [value] }
}

pub struct InstallEventLine {
pub:
	field_type InstallEventLineType
	text       string
}

pub enum InstallEventLineType {
	line
}

pub struct InstallEventProgress {
pub:
	field_type BuildEventProgressKind
	fraction   NullableF64
	message    string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableJavaBuildStatus {
pub:
	is_null bool = true
	value   []JavaBuildStatus
}

pub fn make_nullable_java_build_status(value JavaBuildStatus) NullableJavaBuildStatus {
	return NullableJavaBuildStatus{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMavenSettings {
pub:
	is_set bool
	value  []MavenSettings
}

pub fn make_optional_maven_settings(value MavenSettings) OptionalMavenSettings {
	return OptionalMavenSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGradleSettings {
pub:
	is_set bool
	value  []GradleSettings
}

pub fn make_optional_gradle_settings(value GradleSettings) OptionalGradleSettings {
	return OptionalGradleSettings{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableJsInitiator {
pub:
	is_null bool = true
	value   []JsInitiator
}

pub fn make_nullable_js_initiator(value JsInitiator) NullableJsInitiator {
	return NullableJsInitiator{ is_null: false, value: [value] }
}

pub struct JvmBackendStateReady {
pub:
	kind CoveragePreparedDeserializeReadyStatus
}

pub struct JvmBackendStateUnsupported {
pub:
	kind   CoveragePreparedDeserializeUnsupportedStatus
	detail string
}

pub struct JvmBackendStateDegraded {
pub:
	kind   JvmBackendStateDegradedKind
	detail string
}

pub enum JvmBackendStateDegradedKind {
	degraded
}

pub struct JvmBackendStateClosed {
pub:
	kind JvmBackendStateClosedKind
}

pub enum JvmBackendStateClosedKind {
	closed
}

pub struct JvmFieldsResultReady {
pub:
	status CoveragePreparedDeserializeReadyStatus
	fields []JvmField
}

pub struct JvmFieldsResultUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason JvmInspectUnavailable
}

pub struct JvmHeapUnavailableMemory {
pub:
	kind   JvmHeapUnavailableMemoryKind
	reason JvmMemoryUnavailable
}

pub enum JvmHeapUnavailableMemoryKind {
	memory
}

pub struct JvmHeapUnavailableNotEnoughDiskSpace {
pub:
	kind      HeapOpenResultNotEnoughDiskSpaceStatus
	needed    f64
	available f64
}

pub struct JvmHeapUnavailableDumpFailed {
pub:
	kind    JvmHeapUnavailableDumpFailedKind
	message string
}

pub enum JvmHeapUnavailableDumpFailedKind {
	dump_failed
}

pub struct JvmHeapUnavailableDumpTimedOut {
pub:
	kind    JvmHeapUnavailableDumpTimedOutKind
	seconds f64
}

pub enum JvmHeapUnavailableDumpTimedOutKind {
	dump_timed_out
}

pub struct JvmInspectUnavailableNoBackend {
pub:
	kind ChainUnavailableNoBackendKind
}

pub struct JvmInspectUnavailableUnsupported {
pub:
	kind   CoveragePreparedDeserializeUnsupportedStatus
	detail string
}

pub struct JvmInspectUnavailableNotSuspended {
pub:
	kind JvmInspectUnavailableNotSuspendedKind
}

pub enum JvmInspectUnavailableNotSuspendedKind {
	not_suspended
}

pub struct JvmInspectUnavailableStale {
pub:
	kind CommitAnswerDeserializeStaleKind
}

pub struct JvmInspectUnavailableCollected {
pub:
	kind JvmInspectUnavailableCollectedKind
}

pub enum JvmInspectUnavailableCollectedKind {
	collected
}

pub struct JvmInspectUnavailableClassNotLoaded {
pub:
	kind JvmInspectUnavailableClassNotLoadedKind
}

pub enum JvmInspectUnavailableClassNotLoadedKind {
	class_not_loaded
}

pub struct JvmInspectUnavailableVmNotFound {
pub:
	kind JvmInspectUnavailableVmNotFoundKind
}

pub enum JvmInspectUnavailableVmNotFoundKind {
	vm_not_found
}

pub struct JvmInspectUnavailableTimedOut {
pub:
	kind JvmInspectUnavailableTimedOutKind
}

pub enum JvmInspectUnavailableTimedOutKind {
	timed_out
}

pub struct JvmInspectUnavailableBackendClosed {
pub:
	kind JvmInspectUnavailableBackendClosedKind
}

pub enum JvmInspectUnavailableBackendClosedKind {
	backend_closed
}

pub struct JvmInstancesResultReady {
pub:
	status CoveragePreparedDeserializeReadyStatus
	// /**  Goes into the [`JvmObjectRef`] of each instance. */
	generation f64
	instances  []JvmValue
	// /**  The limit was reached; there may be more. */
	truncated bool
}

pub struct JvmInstancesResultUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason JvmInspectUnavailable
}

pub struct JvmMemoryResultReady {
pub:
	status   CoveragePreparedDeserializeReadyStatus
	snapshot JvmMemorySnapshot
}

pub struct JvmMemoryResultUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason JvmMemoryUnavailable
	// /**  The debugger could count the classes if the program were paused. */
	can_count_when_paused bool
}

pub struct JvmMemoryUnavailableAttachedJvmNotFound {
pub:
	kind JvmMemoryUnavailableAttachedJvmNotFoundKind
}

pub enum JvmMemoryUnavailableAttachedJvmNotFoundKind {
	attached_jvm_not_found
}

pub struct JvmMemoryUnavailableListenModeNotSupported {
pub:
	kind JvmMemoryUnavailableListenModeNotSupportedKind
}

pub enum JvmMemoryUnavailableListenModeNotSupportedKind {
	listen_mode_not_supported
}

pub struct JvmMemoryUnavailableUnsupportedPlatform {
pub:
	kind JvmMemoryUnavailableUnsupportedPlatformKind
}

pub enum JvmMemoryUnavailableUnsupportedPlatformKind {
	unsupported_platform
}

pub struct JvmMemoryUnavailableNoJvmProcess {
pub:
	kind JvmMemoryUnavailableNoJvmProcessKind
}

pub enum JvmMemoryUnavailableNoJvmProcessKind {
	no_jvm_process
}

pub struct JvmMemoryUnavailableListenerNotRunning {
pub:
	kind JvmMemoryUnavailableListenerNotRunningKind
}

pub enum JvmMemoryUnavailableListenerNotRunningKind {
	listener_not_running
}

pub struct JvmMemoryUnavailableUnsafeWhileSuspended {
pub:
	kind       JvmMemoryUnavailableUnsafeWhileSuspendedKind
	java_major f64
}

pub enum JvmMemoryUnavailableUnsafeWhileSuspendedKind {
	unsafe_while_suspended
}

pub struct JvmMemoryUnavailableProgramExited {
pub:
	kind JvmMemoryUnavailableProgramExitedKind
}

pub enum JvmMemoryUnavailableProgramExitedKind {
	program_exited
}

pub struct JvmMemoryUnavailableTimedOut {
pub:
	kind JvmInspectUnavailableTimedOutKind
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableJvmTypeKind {
pub:
	is_null bool = true
	value   []JvmTypeKind
}

pub fn make_nullable_jvm_type_kind(value JvmTypeKind) NullableJvmTypeKind {
	return NullableJvmTypeKind{ is_null: false, value: [value] }
}

pub struct JvmReferrersResultReady {
pub:
	status    CoveragePreparedDeserializeReadyStatus
	referrers []JvmReferrer
	truncated bool
}

pub struct JvmReferrersResultUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason JvmInspectUnavailable
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVirtualThreadsNote {
pub:
	is_null bool = true
	value   []VirtualThreadsNote
}

pub fn make_nullable_virtual_threads_note(value VirtualThreadsNote) NullableVirtualThreadsNote {
	return NullableVirtualThreadsNote{ is_null: false, value: [value] }
}

pub struct JvmThreadsResultReady {
pub:
	status CoveragePreparedDeserializeReadyStatus
	dump   JvmThreadDump
}

pub struct JvmThreadsResultUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason JvmThreadsUnavailable
}

pub struct JvmThreadsUnavailableJvm {
pub:
	kind   JvmThreadsUnavailableJvmKind
	reason JvmMemoryUnavailable
}

pub enum JvmThreadsUnavailableJvmKind {
	jvm
}

pub struct JvmThreadsUnavailableListenerDidNotStart {
pub:
	kind JvmThreadsUnavailableListenerDidNotStartKind
}

pub enum JvmThreadsUnavailableListenerDidNotStartKind {
	listener_did_not_start
}

pub struct JvmThreadsUnavailableRemoteRun {
pub:
	kind JvmThreadsUnavailableRemoteRunKind
}

pub enum JvmThreadsUnavailableRemoteRunKind {
	remote_run
}

pub struct JvmThreadsUnavailableFailed {
pub:
	kind    ClipboardAnswerFailedKind
	message string
}

pub struct JvmValueNull {
pub:
	kind JvmValueNullKind
}

pub enum JvmValueNullKind {
	null
}

pub struct JvmValuePrimitive {
pub:
	kind      JvmValuePrimitiveKind
	type_name string
	text      string
}

pub enum JvmValuePrimitiveKind {
	primitive
}

pub struct JvmValueString {
pub:
	kind   JvmValueStringKind
	id     f64
	text   NullableString
	length f64
}

pub enum JvmValueStringKind {
	field_string
}

pub struct JvmValueBoxed {
pub:
	kind      JvmValueBoxedKind
	id        f64
	type_name string
	text      string
}

pub enum JvmValueBoxedKind {
	boxed
}

pub struct JvmValueObject {
pub:
	kind      JvmValueObjectKind
	id        f64
	type_name string
}

pub enum JvmValueObjectKind {
	object
}

pub struct JvmValueArray {
pub:
	kind      JvmValueArrayKind
	id        f64
	type_name string
	length    f64
}

pub enum JvmValueArrayKind {
	array
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct LanguageInfoDeserializeBlockCommentValue {
pub:
	item0 string
	item1 string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLanguageInfoDeserializeBlockCommentValue {
pub:
	is_null bool = true
	value   []LanguageInfoDeserializeBlockCommentValue
}

pub fn make_nullable_language_info_deserialize_block_comment_value(value LanguageInfoDeserializeBlockCommentValue) NullableLanguageInfoDeserializeBlockCommentValue {
	return NullableLanguageInfoDeserializeBlockCommentValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableIndentConfigDeserialize {
pub:
	is_null bool = true
	value   []IndentConfigDeserialize
}

pub fn make_nullable_indent_config_deserialize(value IndentConfigDeserialize) NullableIndentConfigDeserialize {
	return NullableIndentConfigDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalRainbowBracketNodes {
pub:
	is_set bool
	value  []RainbowBracketNodes
}

pub fn make_optional_rainbow_bracket_nodes(value RainbowBracketNodes) OptionalRainbowBracketNodes {
	return OptionalRainbowBracketNodes{ is_set: true, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct LanguageInfoSerializeBlockCommentValue {
pub:
	item0 string
	item1 string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLanguageInfoSerializeBlockCommentValue {
pub:
	is_null bool = true
	value   []LanguageInfoSerializeBlockCommentValue
}

pub fn make_nullable_language_info_serialize_block_comment_value(value LanguageInfoSerializeBlockCommentValue) NullableLanguageInfoSerializeBlockCommentValue {
	return NullableLanguageInfoSerializeBlockCommentValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableIndentConfigSerialize {
pub:
	is_null bool = true
	value   []IndentConfigSerialize
}

pub fn make_nullable_indent_config_serialize(value IndentConfigSerialize) NullableIndentConfigSerialize {
	return NullableIndentConfigSerialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableJson2Any {
pub:
	is_null bool = true
	value   []json2.Any
}

pub fn make_nullable_json2_any(value json2.Any) NullableJson2Any {
	return NullableJson2Any{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableJson2Any {
pub:
	is_set bool
	value  []NullableJson2Any
}

pub fn make_optional_nullable_json2_any(value NullableJson2Any) OptionalNullableJson2Any {
	return OptionalNullableJson2Any{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalPythonSettings {
pub:
	is_set bool
	value  []PythonSettings
}

pub fn make_optional_python_settings(value PythonSettings) OptionalPythonSettings {
	return OptionalPythonSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNodeSettings {
pub:
	is_set bool
	value  []NodeSettings
}

pub fn make_optional_node_settings(value NodeSettings) OptionalNodeSettings {
	return OptionalNodeSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalPhpSettings {
pub:
	is_set bool
	value  []PhpSettings
}

pub fn make_optional_php_settings(value PhpSettings) OptionalPhpSettings {
	return OptionalPhpSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalRustSettings {
pub:
	is_set bool
	value  []RustSettings
}

pub fn make_optional_rust_settings(value RustSettings) OptionalRustSettings {
	return OptionalRustSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGoSettings {
pub:
	is_set bool
	value  []GoSettings
}

pub fn make_optional_go_settings(value GoSettings) OptionalGoSettings {
	return OptionalGoSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalTypeScriptSettings {
pub:
	is_set bool
	value  []TypeScriptSettings
}

pub fn make_optional_type_script_settings(value TypeScriptSettings) OptionalTypeScriptSettings {
	return OptionalTypeScriptSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalExternalFormatterSettings {
pub:
	is_set bool
	value  []ExternalFormatterSettings
}

pub fn make_optional_external_formatter_settings(value ExternalFormatterSettings) OptionalExternalFormatterSettings {
	return OptionalExternalFormatterSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalJavaSettings {
pub:
	is_set bool
	value  []JavaSettings
}

pub fn make_optional_java_settings(value JavaSettings) OptionalJavaSettings {
	return OptionalJavaSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalRubySettings {
pub:
	is_set bool
	value  []RubySettings
}

pub fn make_optional_ruby_settings(value RubySettings) OptionalRubySettings {
	return OptionalRubySettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMarkdownSettings {
pub:
	is_set bool
	value  []MarkdownSettings
}

pub fn make_optional_markdown_settings(value MarkdownSettings) OptionalMarkdownSettings {
	return OptionalMarkdownSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArduinoSettings {
pub:
	is_set bool
	value  []ArduinoSettings
}

pub fn make_optional_arduino_settings(value ArduinoSettings) OptionalArduinoSettings {
	return OptionalArduinoSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalZigSettings {
pub:
	is_set bool
	value  []ZigSettings
}

pub fn make_optional_zig_settings(value ZigSettings) OptionalZigSettings {
	return OptionalZigSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalFlutterSettings {
pub:
	is_set bool
	value  []FlutterSettings
}

pub fn make_optional_flutter_settings(value FlutterSettings) OptionalFlutterSettings {
	return OptionalFlutterSettings{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRemoteLaunch {
pub:
	is_null bool = true
	value   []RemoteLaunch
}

pub fn make_nullable_remote_launch(value RemoteLaunch) NullableRemoteLaunch {
	return NullableRemoteLaunch{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayFilePosition {
pub:
	is_set bool
	value  [][]FilePosition
}

pub fn make_optional_array_file_position(value []FilePosition) OptionalArrayFilePosition {
	return OptionalArrayFilePosition{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableComparisonLaunch {
pub:
	is_null bool = true
	value   []ComparisonLaunch
}

pub fn make_nullable_comparison_launch(value ComparisonLaunch) NullableComparisonLaunch {
	return NullableComparisonLaunch{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableComparisonLaunch {
pub:
	is_set bool
	value  []NullableComparisonLaunch
}

pub fn make_optional_nullable_comparison_launch(value NullableComparisonLaunch) OptionalNullableComparisonLaunch {
	return OptionalNullableComparisonLaunch{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDiffLaunchDeserialize {
pub:
	is_null bool = true
	value   []DiffLaunchDeserialize
}

pub fn make_nullable_diff_launch_deserialize(value DiffLaunchDeserialize) NullableDiffLaunchDeserialize {
	return NullableDiffLaunchDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDiffLaunchDeserialize {
pub:
	is_set bool
	value  []NullableDiffLaunchDeserialize
}

pub fn make_optional_nullable_diff_launch_deserialize(value NullableDiffLaunchDeserialize) OptionalNullableDiffLaunchDeserialize {
	return OptionalNullableDiffLaunchDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDiffFilesLaunch {
pub:
	is_null bool = true
	value   []DiffFilesLaunch
}

pub fn make_nullable_diff_files_launch(value DiffFilesLaunch) NullableDiffFilesLaunch {
	return NullableDiffFilesLaunch{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDiffFilesLaunch {
pub:
	is_set bool
	value  []NullableDiffFilesLaunch
}

pub fn make_optional_nullable_diff_files_launch(value NullableDiffFilesLaunch) OptionalNullableDiffFilesLaunch {
	return OptionalNullableDiffFilesLaunch{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDeploymentLaunch {
pub:
	is_null bool = true
	value   []DeploymentLaunch
}

pub fn make_nullable_deployment_launch(value DeploymentLaunch) NullableDeploymentLaunch {
	return NullableDeploymentLaunch{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableDeploymentLaunch {
pub:
	is_set bool
	value  []NullableDeploymentLaunch
}

pub fn make_optional_nullable_deployment_launch(value NullableDeploymentLaunch) OptionalNullableDeploymentLaunch {
	return OptionalNullableDeploymentLaunch{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableEditorLaunchDeserialize {
pub:
	is_null bool = true
	value   []EditorLaunchDeserialize
}

pub fn make_nullable_editor_launch_deserialize(value EditorLaunchDeserialize) NullableEditorLaunchDeserialize {
	return NullableEditorLaunchDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableEditorLaunchDeserialize {
pub:
	is_set bool
	value  []NullableEditorLaunchDeserialize
}

pub fn make_optional_nullable_editor_launch_deserialize(value NullableEditorLaunchDeserialize) OptionalNullableEditorLaunchDeserialize {
	return OptionalNullableEditorLaunchDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDiffLaunchSerialize {
pub:
	is_null bool = true
	value   []DiffLaunchSerialize
}

pub fn make_nullable_diff_launch_serialize(value DiffLaunchSerialize) NullableDiffLaunchSerialize {
	return NullableDiffLaunchSerialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableEditorLaunchSerialize {
pub:
	is_null bool = true
	value   []EditorLaunchSerialize
}

pub fn make_nullable_editor_launch_serialize(value EditorLaunchSerialize) NullableEditorLaunchSerialize {
	return NullableEditorLaunchSerialize{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct LineMatchRangesItem {
pub:
	item0 f64
	item1 f64
}

pub struct LocalsNoIdentifier {
pub:
	status LocalsNoIdentifierStatus
}

pub enum LocalsNoIdentifierStatus {
	no_identifier
}

pub struct LocalsNotLocal {
pub:
	status LocalsNotLocalStatus
	name   string
	range  Range
	reason NotLocalReason
}

pub enum LocalsNotLocalStatus {
	not_local
}

pub struct LocalsLocal {
pub:
	status FsConnectionLocalKind
	symbol LocalSymbol
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalLogOrder {
pub:
	is_set bool
	value  []LogOrder
}

pub fn make_optional_log_order(value LogOrder) OptionalLogOrder {
	return OptionalLogOrder{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMarkdownPreviewLayout {
pub:
	is_set bool
	value  []MarkdownPreviewLayout
}

pub fn make_optional_markdown_preview_layout(value MarkdownPreviewLayout) OptionalMarkdownPreviewLayout {
	return OptionalMarkdownPreviewLayout{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMarkdownCommandDirectory {
pub:
	is_null bool = true
	value   []MarkdownCommandDirectory
}

pub fn make_nullable_markdown_command_directory(value MarkdownCommandDirectory) NullableMarkdownCommandDirectory {
	return NullableMarkdownCommandDirectory{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableMarkdownCommandDirectory {
pub:
	is_set bool
	value  []NullableMarkdownCommandDirectory
}

pub fn make_optional_nullable_markdown_command_directory(value NullableMarkdownCommandDirectory) OptionalNullableMarkdownCommandDirectory {
	return OptionalNullableMarkdownCommandDirectory{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableOmission {
pub:
	is_null bool = true
	value   []Omission
}

pub fn make_nullable_omission(value Omission) NullableOmission {
	return NullableOmission{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableOmission {
pub:
	is_set bool
	value  []NullableOmission
}

pub fn make_optional_nullable_omission(value NullableOmission) OptionalNullableOmission {
	return OptionalNullableOmission{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMavenRunTestsUsing {
pub:
	is_set bool
	value  []MavenRunTestsUsing
}

pub fn make_optional_maven_run_tests_using(value MavenRunTestsUsing) OptionalMavenRunTestsUsing {
	return OptionalMavenRunTestsUsing{ is_set: true, value: [value] }
}

pub struct McpBackgroundHoldRequest {
pub:
	kind McpBackgroundHoldRequestKind
}

pub enum McpBackgroundHoldRequestKind {
	request
}

pub struct McpBackgroundHoldRun {
pub:
	kind McpBackgroundHoldRunKind
	name string
}

pub enum McpBackgroundHoldRunKind {
	run
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMcpBackgroundHold {
pub:
	is_null bool = true
	value   []McpBackgroundHold
}

pub fn make_nullable_mcp_background_hold(value McpBackgroundHold) NullableMcpBackgroundHold {
	return NullableMcpBackgroundHold{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableMcpBackgroundHold {
pub:
	is_set bool
	value  []NullableMcpBackgroundHold
}

pub fn make_optional_nullable_mcp_background_hold(value NullableMcpBackgroundHold) OptionalNullableMcpBackgroundHold {
	return OptionalNullableMcpBackgroundHold{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayMcpKeyValue {
pub:
	is_set bool
	value  [][]McpKeyValue
}

pub fn make_optional_array_mcp_key_value(value []McpKeyValue) OptionalArrayMcpKeyValue {
	return OptionalArrayMcpKeyValue{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMcpBackgroundProjects {
pub:
	is_set bool
	value  []McpBackgroundProjects
}

pub fn make_optional_mcp_background_projects(value McpBackgroundProjects) OptionalMcpBackgroundProjects {
	return OptionalMcpBackgroundProjects{ is_set: true, value: [value] }
}

pub struct McpUiRequestConfirm {
pub:
	field_type McpUiRequestConfirmType
	client     string
	tool       string
	subject    string
	project    string
	detail     NullableString
}

pub enum McpUiRequestConfirmType {
	confirm
}

pub struct McpUiRequestOpenFile {
pub:
	field_type McpUiRequestOpenFileType
	path       IpcPath
	line       NullableF64
	column     NullableF64
}

pub enum McpUiRequestOpenFileType {
	open_file
}

pub struct McpUiRequestAgentRun {
pub:
	field_type McpUiRequestAgentRunType
	name       string
	command    string
	cwd        IpcPath
	env        map[string]string
}

pub enum McpUiRequestAgentRunType {
	agent_run
}

pub struct McpUiRequestRunConfiguration {
pub:
	field_type McpUiRequestRunConfigurationType
	config     json2.Any
}

pub enum McpUiRequestRunConfigurationType {
	run_configuration
}

pub struct McpUiRequestDebugConfiguration {
pub:
	field_type McpUiRequestDebugConfigurationType
	config     json2.Any
}

pub enum McpUiRequestDebugConfigurationType {
	debug_configuration
}

pub struct McpUiRequestSetBreakpoint {
pub:
	field_type McpUiRequestSetBreakpointType
	path       string
	breakpoint McpBreakpoint
}

pub enum McpUiRequestSetBreakpointType {
	set_breakpoint
}

pub struct McpUiRequestRemoveBreakpoints {
pub:
	field_type McpUiRequestRemoveBreakpointsType
	path       NullableString
	line       NullableF64
}

pub enum McpUiRequestRemoveBreakpointsType {
	remove_breakpoints
}

pub struct McpUiRequestFlushBreakpoints {
pub:
	field_type McpUiRequestFlushBreakpointsType
}

pub enum McpUiRequestFlushBreakpointsType {
	flush_breakpoints
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapArrayDynamicItem {
pub:
	is_set bool
	value  []map[string][]DynamicItem
}

pub fn make_optional_map_array_dynamic_item(value map[string][]DynamicItem) OptionalMapArrayDynamicItem {
	return OptionalMapArrayDynamicItem{ is_set: true, value: [value] }
}

pub struct MenuNodeDeserializeSubmenu {
pub:
	kind  MenuNodeDeserializeSubmenuKind
	id    string
	label string
	// /**  Saved layout selection, unset for ordinary submenus. */
	current  NullableBool
	children []MenuNodeDeserialize
}

pub enum MenuNodeDeserializeSubmenuKind {
	submenu
}

pub struct MenuNodeDeserializeAction {
pub:
	kind    MenuNodeDeserializeActionKind
	id      string
	label   string
	hint    NullableString
	arg     NullableString
	checked NullableBool
}

pub enum MenuNodeDeserializeActionKind {
	action
}

pub struct MenuNodeDeserializePlaceholder {
pub:
	kind  MenuNodeDeserializePlaceholderKind
	id    string
	label string
}

pub enum MenuNodeDeserializePlaceholderKind {
	placeholder
}

pub struct MenuNodeDeserializeSeparator {
pub:
	kind MenuNodeDeserializeSeparatorKind
}

pub enum MenuNodeDeserializeSeparatorKind {
	separator
}

pub struct MenuNodeSerializeSubmenu {
pub:
	kind  MenuNodeDeserializeSubmenuKind
	id    string
	label string
	// /**  Saved layout selection, unset for ordinary submenus. */
	current  OptionalNullableBool
	children []MenuNodeSerialize
}

pub struct MenuNodeSerializeAction {
pub:
	kind    MenuNodeDeserializeActionKind
	id      string
	label   string
	hint    NullableString
	arg     NullableString
	checked NullableBool
}

pub struct MenuNodeSerializePlaceholder {
pub:
	kind  MenuNodeDeserializePlaceholderKind
	id    string
	label string
}

pub struct MenuNodeSerializeSeparator {
pub:
	kind MenuNodeDeserializeSeparatorKind
}

pub struct MergeOutcomeDone {
pub:
	kind CheckoutOutcomeDoneKind
}

pub struct MergeOutcomeLocalChanges {
pub:
	kind  CheckoutOutcomeLocalChangesKind
	files []string
}

pub struct MergeOutcomeConflicts {
pub:
	kind CheckoutOutcomeConflictsKind
}

pub struct MergeOutcomeAlreadyUpToDate {
pub:
	kind MergeOutcomeAlreadyUpToDateKind
}

pub enum MergeOutcomeAlreadyUpToDateKind {
	already_up_to_date
}

pub struct MergeOutcomeReadyToCommit {
pub:
	kind MergeOutcomeReadyToCommitKind
}

pub enum MergeOutcomeReadyToCommitKind {
	ready_to_commit
}

pub struct MergeOutcomeSquashed {
pub:
	kind MergeOutcomeSquashedKind
}

pub enum MergeOutcomeSquashedKind {
	squashed
}

pub struct MethodBodyEmpty {
pub:
	kind MethodBodyEmptyKind
}

pub enum MethodBodyEmptyKind {
	empty
}

pub struct MethodBodySuperCall {
pub:
	kind    MethodBodySuperCallKind
	returns bool
	target  string
	args    []string
}

pub enum MethodBodySuperCallKind {
	super_call
}

pub struct MethodBodyOther {
pub:
	kind MethodBodyOtherKind
}

pub enum MethodBodyOtherKind {
	other
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDependencyScope {
pub:
	is_set bool
	value  []DependencyScope
}

pub fn make_optional_dependency_scope(value DependencyScope) OptionalDependencyScope {
	return OptionalDependencyScope{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayModuleDependency {
pub:
	is_set bool
	value  [][]ModuleDependency
}

pub fn make_optional_array_module_dependency(value []ModuleDependency) OptionalArrayModuleDependency {
	return OptionalArrayModuleDependency{ is_set: true, value: [value] }
}

pub struct NotebookEditSetSource {
pub:
	field_type NotebookEditSetSourceType
	cell       string
	source     string
}

pub enum NotebookEditSetSourceType {
	set_source
}

pub struct NotebookEditInsertCell {
pub:
	field_type NotebookEditInsertCellType
	after      NullableString
	cell_type  string
}

pub enum NotebookEditInsertCellType {
	insert_cell
}

pub struct NotebookEditDeleteCell {
pub:
	field_type NotebookEditDeleteCellType
	cell       string
}

pub enum NotebookEditDeleteCellType {
	delete_cell
}

pub struct NotebookEditMoveCell {
pub:
	field_type NotebookEditMoveCellType
	cell       string
	before     NullableString
}

pub enum NotebookEditMoveCellType {
	move_cell
}

pub struct NotebookEditSetCellType {
pub:
	field_type NotebookEditSetCellTypeType
	cell       string
	cell_type  string
}

pub enum NotebookEditSetCellTypeType {
	set_cell_type
}

pub struct NotebookEditSetOutputs {
pub:
	field_type      NotebookEditSetOutputsType
	cell            string
	outputs         []json2.Any
	execution_count NullableF64
}

pub enum NotebookEditSetOutputsType {
	set_outputs
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapNotificationGroupSettings {
pub:
	is_set bool
	value  []map[string]NotificationGroupSettings
}

pub fn make_optional_map_notification_group_settings(value map[string]NotificationGroupSettings) OptionalMapNotificationGroupSettings {
	return OptionalMapNotificationGroupSettings{ is_set: true, value: [value] }
}

pub struct OpenOutcomeFocused {
pub:
	kind  OpenOutcomeFocusedKind
	label string
}

pub enum OpenOutcomeFocusedKind {
	focused
}

pub struct OpenOutcomeOpened {
pub:
	kind  OpenOutcomeOpenedKind
	label string
}

pub enum OpenOutcomeOpenedKind {
	opened
}

pub struct OpenOutcomeCurrent {
pub:
	kind AgentCliUpdateResultCurrentStatus
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRemoteTarget {
pub:
	is_null bool = true
	value   []RemoteTarget
}

pub fn make_nullable_remote_target(value RemoteTarget) NullableRemoteTarget {
	return NullableRemoteTarget{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVisibility {
pub:
	is_null bool = true
	value   []Visibility
}

pub fn make_nullable_visibility(value Visibility) NullableVisibility {
	return NullableVisibility{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableVisibility {
pub:
	is_set bool
	value  []NullableVisibility
}

pub fn make_optional_nullable_visibility(value NullableVisibility) OptionalNullableVisibility {
	return OptionalNullableVisibility{ is_set: true, value: [value] }
}

pub struct OutputChunkStdout {
pub:
	kind OutputChunkStdoutKind
	text string
}

pub enum OutputChunkStdoutKind {
	stdout
}

pub struct OutputChunkStderr {
pub:
	kind OutputChunkStderrKind
	text string
}

pub enum OutputChunkStderrKind {
	stderr
}

pub struct OutputChunkSystem {
pub:
	kind OutputChunkSystemKind
	text string
}

pub enum OutputChunkSystemKind {
	system
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayPartialCommitHunk {
pub:
	is_set bool
	value  [][]PartialCommitHunk
}

pub fn make_optional_array_partial_commit_hunk(value []PartialCommitHunk) OptionalArrayPartialCommitHunk {
	return OptionalArrayPartialCommitHunk{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePreparedPartialCommit {
pub:
	is_null bool = true
	value   []PreparedPartialCommit
}

pub fn make_nullable_prepared_partial_commit(value PreparedPartialCommit) NullablePreparedPartialCommit {
	return NullablePreparedPartialCommit{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullablePreparedPartialCommit {
pub:
	is_set bool
	value  []NullablePreparedPartialCommit
}

pub fn make_optional_nullable_prepared_partial_commit(value NullablePreparedPartialCommit) OptionalNullablePreparedPartialCommit {
	return OptionalNullablePreparedPartialCommit{ is_set: true, value: [value] }
}

pub struct PatchDiffContentText {
pub:
	kind   DiffSideDeserializeTextType
	before NullableString
	after  NullableString
}

pub struct PatchDiffContentConflict {
pub:
	kind    PatchDiffContentConflictKind
	local   NullableString
	base    NullableString
	patched NullableString
}

pub enum PatchDiffContentConflictKind {
	conflict
}

pub struct PatchDiffContentRaw {
pub:
	kind    PatchDiffContentRawKind
	local   NullableString
	patch   string
	applies bool
}

pub enum PatchDiffContentRawKind {
	raw
}

pub struct PatchDiffContentBinary {
pub:
	kind PatchDiffContentBinaryKind
}

pub enum PatchDiffContentBinaryKind {
	binary
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayPatchPlacement {
pub:
	is_null bool = true
	value   [][]PatchPlacement
}

pub fn make_nullable_array_patch_placement(value []PatchPlacement) NullableArrayPatchPlacement {
	return NullableArrayPatchPlacement{ is_null: false, value: [value] }
}

pub struct PatchSourceVariant1 {
pub:
	from    PatchSourceVariant1From
	paths   []IpcPath
	reverse bool
}

pub enum PatchSourceVariant1From {
	changes
}

pub struct PatchSourceVariant2 {
pub:
	from    PatchSourceVariant2From
	entries []StagingPatchEntry
	reverse bool
}

pub enum PatchSourceVariant2From {
	staging
}

pub struct PatchSourceVariant3 {
pub:
	from    PatchSourceVariant3From
	commits []string
	reverse bool
}

pub enum PatchSourceVariant3From {
	commits
}

pub struct PatchSourceVariant4 {
pub:
	from   PatchSourceVariant4From
	before string
	after  string
	paths  []string
}

pub enum PatchSourceVariant4From {
	revisions
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePhpLanguageLevel {
pub:
	is_null bool = true
	value   []PhpLanguageLevel
}

pub fn make_nullable_php_language_level(value PhpLanguageLevel) NullablePhpLanguageLevel {
	return NullablePhpLanguageLevel{ is_null: false, value: [value] }
}

pub struct PluginEventDeserializeRunTargetsChanged {
pub:
	field_type PluginEventDeserializeRunTargetsChangedType
}

pub enum PluginEventDeserializeRunTargetsChangedType {
	run_targets_changed
}

pub struct PluginEventDeserializeWindowRequest {
pub:
	field_type PluginEventDeserializeWindowRequestType
	plugin_id  string
	request_id string
	request    WindowRequestDeserialize
}

pub enum PluginEventDeserializeWindowRequestType {
	window_request
}

pub struct PluginEventDeserializeContentTabReply {
pub:
	field_type PluginEventDeserializeContentTabReplyType
	plugin_id  string
	request_id string
	reply      ContentTabReply
}

pub enum PluginEventDeserializeContentTabReplyType {
	content_tab_reply
}

pub struct PluginEventDeserializeOpenDiff {
pub:
	field_type PluginEventDeserializeOpenDiffType
	plugin_id  string
	diff       FileDiff
	file_name  NullableString
}

pub enum PluginEventDeserializeOpenDiffType {
	open_diff
}

pub struct PluginEventDeserializeCommandsChanged {
pub:
	field_type PluginEventDeserializeCommandsChangedType
}

pub enum PluginEventDeserializeCommandsChangedType {
	commands_changed
}

pub struct PluginEventDeserializeDecorationsChanged {
pub:
	field_type PluginEventDeserializeDecorationsChangedType
	plugin_id  string
	sets       []DecorationSet
}

pub enum PluginEventDeserializeDecorationsChangedType {
	decorations_changed
}

pub struct PluginEventDeserializeConsoleRulesChanged {
pub:
	field_type PluginEventDeserializeConsoleRulesChangedType
	plugin_id  string
	rules      []ConsoleRule
}

pub enum PluginEventDeserializeConsoleRulesChangedType {
	console_rules_changed
}

pub struct PluginEventDeserializeEditorOpen {
pub:
	field_type PluginEventDeserializeEditorOpenType
	path       IpcPath
	selection  NullableRange
}

pub enum PluginEventDeserializeEditorOpenType {
	editor_open
}

pub struct PluginEventDeserializeEditorRanges {
pub:
	field_type PluginEventDeserializeEditorRangesType
	path       IpcPath
	ranges     []Range
	reveal     bool
}

pub enum PluginEventDeserializeEditorRangesType {
	editor_ranges
}

pub struct PluginEventDeserializeOutputChanged {
pub:
	field_type PluginEventDeserializeOutputChangedType
	plugin_id  string
	channel    string
	text       NullableString
}

pub enum PluginEventDeserializeOutputChangedType {
	output_changed
}

pub struct PluginEventDeserializeRevealOutput {
pub:
	field_type PluginEventDeserializeRevealOutputType
	plugin_id  string
	channel    string
	text       string
}

pub enum PluginEventDeserializeRevealOutputType {
	reveal_output
}

pub struct PluginEventDeserializeExecuteCommand {
pub:
	field_type PluginEventDeserializeExecuteCommandType
	request_id string
	id         string
	arg        NullableString
	chain      []string
}

pub enum PluginEventDeserializeExecuteCommandType {
	execute_command
}

pub struct PluginEventDeserializeDocumentIndexesChanged {
pub:
	field_type PluginEventDeserializeDocumentIndexesChangedType
}

pub enum PluginEventDeserializeDocumentIndexesChangedType {
	document_indexes_changed
}

pub struct PluginEventDeserializeEndpointsChanged {
pub:
	field_type PluginEventDeserializeEndpointsChangedType
	plugin_id  string
	root       IpcPath
}

pub enum PluginEventDeserializeEndpointsChangedType {
	endpoints_changed
}

pub struct PluginEventDeserializeUpdatesAvailable {
pub:
	field_type PluginEventDeserializeUpdatesAvailableType
	updates    []PluginUpdate
}

pub enum PluginEventDeserializeUpdatesAvailableType {
	updates_available
}

pub struct PluginEventDeserializeNotification {
pub:
	field_type PluginEventDeserializeNotificationType
	plugin_id  string
	level      NotificationLevel
	title      string
	body       string
	// /**  Buttons running the plugin's own commands (`ui.notify`). */
	actions []NotificationAction
}

pub enum PluginEventDeserializeNotificationType {
	notification
}

pub struct PluginEventDeserializeStatusItemChanged {
pub:
	field_type PluginEventDeserializeStatusItemChangedType
	plugin_id  string
	id         string
	item       NullableStatusItemDeserialize
}

pub enum PluginEventDeserializeStatusItemChangedType {
	status_item_changed
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableStatusItemDeserialize {
pub:
	is_null bool = true
	value   []StatusItemDeserialize
}

pub fn make_nullable_status_item_deserialize(value StatusItemDeserialize) NullableStatusItemDeserialize {
	return NullableStatusItemDeserialize{ is_null: false, value: [value] }
}

pub struct PluginEventDeserializeWindowStatusItemChanged {
pub:
	field_type PluginEventDeserializeWindowStatusItemChangedType
	plugin_id  string
	id         string
	item       NullableStatusItemDeserialize
}

pub enum PluginEventDeserializeWindowStatusItemChangedType {
	window_status_item_changed
}

pub struct PluginEventDeserializeContextChanged {
pub:
	field_type PluginEventDeserializeContextChangedType
	plugin_id  string
	key        string
	value      NullableString
}

pub enum PluginEventDeserializeContextChangedType {
	context_changed
}

pub struct PluginEventDeserializeTaskStarted {
pub:
	field_type  PluginEventDeserializeTaskStartedType
	plugin_id   string
	task_id     string
	title       string
	cancellable bool
}

pub enum PluginEventDeserializeTaskStartedType {
	task_started
}

pub struct PluginEventDeserializeTaskProgress {
pub:
	field_type PluginEventDeserializeTaskProgressType
	plugin_id  string
	task_id    string
	done       f64
	total      NullableF64
	message    NullableString
}

pub enum PluginEventDeserializeTaskProgressType {
	task_progress
}

pub struct PluginEventDeserializeTaskEnded {
pub:
	field_type PluginEventDeserializeTaskEndedType
	plugin_id  string
	task_id    string
}

pub enum PluginEventDeserializeTaskEndedType {
	task_ended
}

pub struct PluginEventDeserializeSubscriptionsChanged {
pub:
	field_type PluginEventDeserializeSubscriptionsChangedType
}

pub enum PluginEventDeserializeSubscriptionsChangedType {
	subscriptions_changed
}

pub struct PluginEventDeserializeWebsocketReady {
pub:
	field_type PluginEventDeserializeWebsocketReadyType
	plugin_id  string
	connection f64
}

pub enum PluginEventDeserializeWebsocketReadyType {
	websocket_ready
}

pub struct PluginEventDeserializeThemeChanged {
pub:
	field_type PluginEventDeserializeThemeChangedType
	theme      NullableActiveTheme
}

pub enum PluginEventDeserializeThemeChangedType {
	theme_changed
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableActiveTheme {
pub:
	is_null bool = true
	value   []ActiveTheme
}

pub fn make_nullable_active_theme(value ActiveTheme) NullableActiveTheme {
	return NullableActiveTheme{ is_null: false, value: [value] }
}

pub struct PluginEventDeserializeConsentRequested {
pub:
	field_type   PluginEventDeserializeConsentRequestedType
	plugin_id    string
	capabilities []CapabilityInfo
}

pub enum PluginEventDeserializeConsentRequestedType {
	consent_requested
}

pub struct PluginEventDeserializeViewChanged {
pub:
	field_type PluginEventDeserializeViewChangedType
	plugin_id  string
	view       string
}

pub enum PluginEventDeserializeViewChangedType {
	view_changed
}

pub struct PluginEventDeserializeViewMessage {
pub:
	field_type PluginEventDeserializeViewMessageType
	plugin_id  string
	view       string
	message    string
}

pub enum PluginEventDeserializeViewMessageType {
	view_message
}

pub struct PluginEventDeserializeOpenTerminal {
pub:
	field_type PluginEventDeserializeOpenTerminalType
	plugin_id  string
	title      string
	program    IpcPath
	args       []string
	cwd        IpcPath
}

pub enum PluginEventDeserializeOpenTerminalType {
	open_terminal
}

pub struct PluginEventDeserializeOpenLocation {
pub:
	field_type PluginEventDeserializeOpenLocationType
	plugin_id  string
	path       IpcPath
	line       f64
	column     f64
}

pub enum PluginEventDeserializeOpenLocationType {
	open_location
}

pub struct PluginEventDeserializeOpenLogTab {
pub:
	field_type PluginEventDeserializeOpenLogTabType
	plugin_id  string
	key        string
	title      string
	log        ServiceLog
}

pub enum PluginEventDeserializeOpenLogTabType {
	open_log_tab
}

pub struct PluginEventDeserializeLanguagesChanged {
pub:
	field_type PluginEventDeserializeLanguagesChangedType
}

pub enum PluginEventDeserializeLanguagesChangedType {
	languages_changed
}

pub struct PluginEventDeserializeCopyToClipboard {
pub:
	field_type PluginEventDeserializeCopyToClipboardType
	plugin_id  string
	text       string
}

pub enum PluginEventDeserializeCopyToClipboardType {
	copy_to_clipboard
}

pub struct PluginEventDeserializeOpenUrl {
pub:
	field_type PluginEventDeserializeOpenUrlType
	plugin_id  string
	url        string
}

pub enum PluginEventDeserializeOpenUrlType {
	open_url
}

pub struct PluginEventDeserializeOpenProject {
pub:
	field_type PluginEventDeserializeOpenProjectType
	plugin_id  string
	path       string
	new_window bool
}

pub enum PluginEventDeserializeOpenProjectType {
	open_project
}

pub struct PluginEventDeserializePromptRequested {
pub:
	field_type PluginEventDeserializePromptRequestedType
	plugin_id  string
	prompt_id  string
	prompt     Prompt
}

pub enum PluginEventDeserializePromptRequestedType {
	prompt_requested
}

pub struct PluginEventDeserializePromptClosed {
pub:
	field_type PluginEventDeserializePromptClosedType
	prompt_id  string
}

pub enum PluginEventDeserializePromptClosedType {
	prompt_closed
}

pub struct PluginEventDeserializePromptWaiting {
pub:
	field_type PluginEventDeserializePromptWaitingType
	plugin_id  string
}

pub enum PluginEventDeserializePromptWaitingType {
	prompt_waiting
}

pub struct PluginEventDeserializeRevealView {
pub:
	field_type PluginEventDeserializeRevealViewType
	plugin_id  string
	view       string
}

pub enum PluginEventDeserializeRevealViewType {
	reveal_view
}

pub struct PluginEventDeserializeOpenSettings {
pub:
	field_type  PluginEventDeserializeOpenSettingsType
	plugin_id   string
	page        NullableString
	permissions bool
}

pub enum PluginEventDeserializeOpenSettingsType {
	open_settings
}

pub struct PluginEventDeserializeCommitRequested {
pub:
	field_type PluginEventDeserializeCommitRequestedType
	plugin_id  string
	request_id string
	request    CommitRequest
}

pub enum PluginEventDeserializeCommitRequestedType {
	commit_requested
}

pub struct PluginEventDeserializeClipboardRequested {
pub:
	field_type PluginEventDeserializeClipboardRequestedType
	plugin_id  string
	request_id string
}

pub enum PluginEventDeserializeClipboardRequestedType {
	clipboard_requested
}

pub struct PluginEventSerializeRunTargetsChanged {
pub:
	field_type PluginEventDeserializeRunTargetsChangedType
}

pub struct PluginEventSerializeWindowRequest {
pub:
	field_type PluginEventDeserializeWindowRequestType
	plugin_id  string
	request_id string
	request    WindowRequestSerialize
}

pub struct PluginEventSerializeContentTabReply {
pub:
	field_type PluginEventDeserializeContentTabReplyType
	plugin_id  string
	request_id string
	reply      ContentTabReply
}

pub struct PluginEventSerializeOpenDiff {
pub:
	field_type PluginEventDeserializeOpenDiffType
	plugin_id  string
	diff       FileDiff
	file_name  NullableString
}

pub struct PluginEventSerializeCommandsChanged {
pub:
	field_type PluginEventDeserializeCommandsChangedType
}

pub struct PluginEventSerializeDecorationsChanged {
pub:
	field_type PluginEventDeserializeDecorationsChangedType
	plugin_id  string
	sets       []DecorationSet
}

pub struct PluginEventSerializeConsoleRulesChanged {
pub:
	field_type PluginEventDeserializeConsoleRulesChangedType
	plugin_id  string
	rules      []ConsoleRule
}

pub struct PluginEventSerializeEditorOpen {
pub:
	field_type PluginEventDeserializeEditorOpenType
	path       IpcPath
	selection  NullableRange
}

pub struct PluginEventSerializeEditorRanges {
pub:
	field_type PluginEventDeserializeEditorRangesType
	path       IpcPath
	ranges     []Range
	reveal     bool
}

pub struct PluginEventSerializeOutputChanged {
pub:
	field_type PluginEventDeserializeOutputChangedType
	plugin_id  string
	channel    string
	text       NullableString
}

pub struct PluginEventSerializeRevealOutput {
pub:
	field_type PluginEventDeserializeRevealOutputType
	plugin_id  string
	channel    string
	text       string
}

pub struct PluginEventSerializeExecuteCommand {
pub:
	field_type PluginEventDeserializeExecuteCommandType
	request_id string
	id         string
	arg        NullableString
	chain      []string
}

pub struct PluginEventSerializeDocumentIndexesChanged {
pub:
	field_type PluginEventDeserializeDocumentIndexesChangedType
}

pub struct PluginEventSerializeEndpointsChanged {
pub:
	field_type PluginEventDeserializeEndpointsChangedType
	plugin_id  string
	root       IpcPath
}

pub struct PluginEventSerializeUpdatesAvailable {
pub:
	field_type PluginEventDeserializeUpdatesAvailableType
	updates    []PluginUpdate
}

pub struct PluginEventSerializeNotification {
pub:
	field_type PluginEventDeserializeNotificationType
	plugin_id  string
	level      NotificationLevel
	title      string
	body       string
	// /**  Buttons running the plugin's own commands (`ui.notify`). */
	actions []NotificationAction
}

pub struct PluginEventSerializeStatusItemChanged {
pub:
	field_type PluginEventDeserializeStatusItemChangedType
	plugin_id  string
	id         string
	item       NullableStatusItemSerialize
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableStatusItemSerialize {
pub:
	is_null bool = true
	value   []StatusItemSerialize
}

pub fn make_nullable_status_item_serialize(value StatusItemSerialize) NullableStatusItemSerialize {
	return NullableStatusItemSerialize{ is_null: false, value: [value] }
}

pub struct PluginEventSerializeWindowStatusItemChanged {
pub:
	field_type PluginEventDeserializeWindowStatusItemChangedType
	plugin_id  string
	id         string
	item       NullableStatusItemSerialize
}

pub struct PluginEventSerializeContextChanged {
pub:
	field_type PluginEventDeserializeContextChangedType
	plugin_id  string
	key        string
	value      NullableString
}

pub struct PluginEventSerializeTaskStarted {
pub:
	field_type  PluginEventDeserializeTaskStartedType
	plugin_id   string
	task_id     string
	title       string
	cancellable bool
}

pub struct PluginEventSerializeTaskProgress {
pub:
	field_type PluginEventDeserializeTaskProgressType
	plugin_id  string
	task_id    string
	done       f64
	total      NullableF64
	message    NullableString
}

pub struct PluginEventSerializeTaskEnded {
pub:
	field_type PluginEventDeserializeTaskEndedType
	plugin_id  string
	task_id    string
}

pub struct PluginEventSerializeSubscriptionsChanged {
pub:
	field_type PluginEventDeserializeSubscriptionsChangedType
}

pub struct PluginEventSerializeWebsocketReady {
pub:
	field_type PluginEventDeserializeWebsocketReadyType
	plugin_id  string
	connection f64
}

pub struct PluginEventSerializeThemeChanged {
pub:
	field_type PluginEventDeserializeThemeChangedType
	theme      NullableActiveTheme
}

pub struct PluginEventSerializeConsentRequested {
pub:
	field_type   PluginEventDeserializeConsentRequestedType
	plugin_id    string
	capabilities []CapabilityInfo
}

pub struct PluginEventSerializeViewChanged {
pub:
	field_type PluginEventDeserializeViewChangedType
	plugin_id  string
	view       string
}

pub struct PluginEventSerializeViewMessage {
pub:
	field_type PluginEventDeserializeViewMessageType
	plugin_id  string
	view       string
	message    string
}

pub struct PluginEventSerializeOpenTerminal {
pub:
	field_type PluginEventDeserializeOpenTerminalType
	plugin_id  string
	title      string
	program    IpcPath
	args       []string
	cwd        IpcPath
}

pub struct PluginEventSerializeOpenLocation {
pub:
	field_type PluginEventDeserializeOpenLocationType
	plugin_id  string
	path       IpcPath
	line       f64
	column     f64
}

pub struct PluginEventSerializeOpenLogTab {
pub:
	field_type PluginEventDeserializeOpenLogTabType
	plugin_id  string
	key        string
	title      string
	log        ServiceLog
}

pub struct PluginEventSerializeLanguagesChanged {
pub:
	field_type PluginEventDeserializeLanguagesChangedType
}

pub struct PluginEventSerializeCopyToClipboard {
pub:
	field_type PluginEventDeserializeCopyToClipboardType
	plugin_id  string
	text       string
}

pub struct PluginEventSerializeOpenUrl {
pub:
	field_type PluginEventDeserializeOpenUrlType
	plugin_id  string
	url        string
}

pub struct PluginEventSerializeOpenProject {
pub:
	field_type PluginEventDeserializeOpenProjectType
	plugin_id  string
	path       string
	new_window bool
}

pub struct PluginEventSerializePromptRequested {
pub:
	field_type PluginEventDeserializePromptRequestedType
	plugin_id  string
	prompt_id  string
	prompt     Prompt
}

pub struct PluginEventSerializePromptClosed {
pub:
	field_type PluginEventDeserializePromptClosedType
	prompt_id  string
}

pub struct PluginEventSerializePromptWaiting {
pub:
	field_type PluginEventDeserializePromptWaitingType
	plugin_id  string
}

pub struct PluginEventSerializeRevealView {
pub:
	field_type PluginEventDeserializeRevealViewType
	plugin_id  string
	view       string
}

pub struct PluginEventSerializeOpenSettings {
pub:
	field_type  PluginEventDeserializeOpenSettingsType
	plugin_id   string
	page        NullableString
	permissions bool
}

pub struct PluginEventSerializeCommitRequested {
pub:
	field_type PluginEventDeserializeCommitRequestedType
	plugin_id  string
	request_id string
	request    CommitRequest
}

pub struct PluginEventSerializeClipboardRequested {
pub:
	field_type PluginEventDeserializeClipboardRequestedType
	plugin_id  string
	request_id string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginJavaAgent {
pub:
	is_null bool = true
	value   []PluginJavaAgent
}

pub fn make_nullable_plugin_java_agent(value PluginJavaAgent) NullablePluginJavaAgent {
	return NullablePluginJavaAgent{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct PluginLanguageVisualsColorsItem {
pub:
	item0 string
	item1 ColorInfo
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct PluginLanguageVisualsGutterActionsItem {
pub:
	item0 string
	item1 GutterAction
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct PluginLanguageVisualsHoverActionsItem {
pub:
	item0 string
	item1 HoverAction
}

pub struct PluginSearchTargetLocation {
pub:
	kind  PluginSearchTargetLocationKind
	value Location
}

pub enum PluginSearchTargetLocationKind {
	location
}

pub struct PluginSearchTargetCommand {
pub:
	kind  PluginSearchTargetCommandKind
	value PluginSearchTargetCommandValue
}

pub enum PluginSearchTargetCommandKind {
	command
}

pub struct PluginSearchTargetCommandValue {
pub:
	id  string
	arg NullableString
}

pub struct PluginTestEventSuiteStarted {
pub:
	field_type PluginTestEventSuiteStartedType
	id         string
	parent     NullableString
	name       string
	location   NullablePluginLocation
}

pub enum PluginTestEventSuiteStartedType {
	suite_started
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginLocation {
pub:
	is_null bool = true
	value   []PluginLocation
}

pub fn make_nullable_plugin_location(value PluginLocation) NullablePluginLocation {
	return NullablePluginLocation{ is_null: false, value: [value] }
}

pub struct PluginTestEventTestStarted {
pub:
	field_type PluginTestEventTestStartedType
	id         string
	parent     NullableString
	name       string
	location   NullablePluginLocation
}

pub enum PluginTestEventTestStartedType {
	test_started
}

pub struct PluginTestEventPassed {
pub:
	field_type  PluginTestEventPassedType
	id          string
	duration_ms NullableF64
}

pub enum PluginTestEventPassedType {
	passed
}

pub struct PluginTestEventFailed {
pub:
	field_type  ClipboardAnswerFailedKind
	id          string
	duration_ms NullableF64
	message     string
	expected    NullableString
	actual      NullableString
	location    NullablePluginLocation
}

pub struct PluginTestEventSkipped {
pub:
	field_type PluginTestEventSkippedType
	id         string
	reason     NullableString
}

pub enum PluginTestEventSkippedType {
	skipped
}

pub struct PluginTestEventOutput {
pub:
	field_type AgentLoginEventOutputType
	id         string
	text       string
}

pub struct PluginTestEventOther {
pub:
	field_type MethodBodyOtherKind
	kind       string
	data       string
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct PreparedRequestHeadersItem {
pub:
	item0 string
	item1 string
}

pub struct ProfilePreparedDeserializeReady {
pub:
	status   CoveragePreparedDeserializeReadyStatus
	profiler string
	launch   RunConfigDeserialize
	spec     ProfileSpec
}

pub struct ProfilePreparedDeserializeMissingTool {
pub:
	status   CoveragePreparedDeserializeMissingToolStatus
	tool     string
	message  string
	install  NullableProfilerInstall
	homepage NullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableProfilerInstall {
pub:
	is_null bool = true
	value   []ProfilerInstall
}

pub fn make_nullable_profiler_install(value ProfilerInstall) NullableProfilerInstall {
	return NullableProfilerInstall{ is_null: false, value: [value] }
}

pub struct ProfilePreparedDeserializeUnsupported {
pub:
	status CoveragePreparedDeserializeUnsupportedStatus
	reason string
}

pub struct ProfilePreparedSerializeReady {
pub:
	status   CoveragePreparedDeserializeReadyStatus
	profiler string
	launch   RunConfigSerialize
	spec     ProfileSpec
}

pub struct ProfilePreparedSerializeMissingTool {
pub:
	status   CoveragePreparedDeserializeMissingToolStatus
	tool     string
	message  string
	install  NullableProfilerInstall
	homepage NullableString
}

pub struct ProfilePreparedSerializeUnsupported {
pub:
	status CoveragePreparedDeserializeUnsupportedStatus
	reason string
}

pub struct ProfileSpecCpuProfiles {
pub:
	kind ProfileSpecCpuProfilesKind
	dir  IpcPath
	root IpcPath
}

pub enum ProfileSpecCpuProfilesKind {
	cpu_profiles
}

pub struct ProfileSpecSnapshotFile {
pub:
	kind ProfileSpecSnapshotFileKind
	path IpcPath
	root NullableString
}

pub enum ProfileSpecSnapshotFileKind {
	snapshot_file
}

pub struct ProfileSpecPythonRun {
pub:
	kind     ProfileSpecPythonRunKind
	profiler string
	dir      IpcPath
	root     IpcPath
}

pub enum ProfileSpecPythonRunKind {
	python_run
}

pub struct ProfileSpecFolded {
pub:
	kind     ProfileSpecFoldedKind
	profiler string
	dir      IpcPath
	ext      string
	base     IpcPath
	jvm_root NullableString
	mode     ProfileMode
}

pub enum ProfileSpecFoldedKind {
	folded
}

pub struct ProfileSpecPerf {
pub:
	kind ProfileSpecPerfKind
	perf string
	data IpcPath
	cwd  IpcPath
	env  map[string]string
}

pub enum ProfileSpecPerfKind {
	perf
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableWorkspaceDeserialize {
pub:
	is_null bool = true
	value   []WorkspaceDeserialize
}

pub fn make_nullable_workspace_deserialize(value WorkspaceDeserialize) NullableWorkspaceDeserialize {
	return NullableWorkspaceDeserialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableWorkspaceDeserialize {
pub:
	is_set bool
	value  []NullableWorkspaceDeserialize
}

pub fn make_optional_nullable_workspace_deserialize(value NullableWorkspaceDeserialize) OptionalNullableWorkspaceDeserialize {
	return OptionalNullableWorkspaceDeserialize{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableUnityProjectInfo {
pub:
	is_null bool = true
	value   []UnityProjectInfo
}

pub fn make_nullable_unity_project_info(value UnityProjectInfo) NullableUnityProjectInfo {
	return NullableUnityProjectInfo{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableUnityProjectInfo {
pub:
	is_set bool
	value  []NullableUnityProjectInfo
}

pub fn make_optional_nullable_unity_project_info(value NullableUnityProjectInfo) OptionalNullableUnityProjectInfo {
	return OptionalNullableUnityProjectInfo{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableUnrealProjectInfo {
pub:
	is_null bool = true
	value   []UnrealProjectInfo
}

pub fn make_nullable_unreal_project_info(value UnrealProjectInfo) NullableUnrealProjectInfo {
	return NullableUnrealProjectInfo{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableUnrealProjectInfo {
pub:
	is_set bool
	value  []NullableUnrealProjectInfo
}

pub fn make_optional_nullable_unreal_project_info(value NullableUnrealProjectInfo) OptionalNullableUnrealProjectInfo {
	return OptionalNullableUnrealProjectInfo{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableWorkspaceSerialize {
pub:
	is_null bool = true
	value   []WorkspaceSerialize
}

pub fn make_nullable_workspace_serialize(value WorkspaceSerialize) NullableWorkspaceSerialize {
	return NullableWorkspaceSerialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableWorkspaceSerialize {
pub:
	is_set bool
	value  []NullableWorkspaceSerialize
}

pub fn make_optional_nullable_workspace_serialize(value NullableWorkspaceSerialize) OptionalNullableWorkspaceSerialize {
	return OptionalNullableWorkspaceSerialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapModuleStructureSettings {
pub:
	is_set bool
	value  []map[string]ModuleStructureSettings
}

pub fn make_optional_map_module_structure_settings(value map[string]ModuleStructureSettings) OptionalMapModuleStructureSettings {
	return OptionalMapModuleStructureSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayProjectLibrary {
pub:
	is_set bool
	value  [][]ProjectLibrary
}

pub fn make_optional_array_project_library(value []ProjectLibrary) OptionalArrayProjectLibrary {
	return OptionalArrayProjectLibrary{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayFacetConfig {
pub:
	is_set bool
	value  [][]FacetConfig
}

pub fn make_optional_array_facet_config(value []FacetConfig) OptionalArrayFacetConfig {
	return OptionalArrayFacetConfig{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayArtifactConfig {
pub:
	is_set bool
	value  [][]ArtifactConfig
}

pub fn make_optional_array_artifact_config(value []ArtifactConfig) OptionalArrayArtifactConfig {
	return OptionalArrayArtifactConfig{ is_set: true, value: [value] }
}

pub struct PromptQuickPick {
pub:
	kind     PromptQuickPickKind
	title    string
	items    []PickItem
	multiple bool
}

pub enum PromptQuickPickKind {
	quick_pick
}

pub struct PromptInput {
pub:
	kind      PromptInputKind
	prompt    string
	value     NullableString
	multiline bool
}

pub enum PromptInputKind {
	input
}

pub struct PromptConfirm {
pub:
	kind    McpUiRequestConfirmType
	title   string
	message string
}

pub struct PromptPickDirectory {
pub:
	kind    PromptPickDirectoryKind
	title   string
	initial NullableString
}

pub enum PromptPickDirectoryKind {
	pick_directory
}

pub struct PromptPickFile {
pub:
	kind    PromptPickFileKind
	title   string
	save    bool
	name    NullableString
	filters []PluginFileFilter
}

pub enum PromptPickFileKind {
	pick_file
}

pub struct PromptNetPermission {
pub:
	kind         PromptNetPermissionKind
	host         string
	session_only bool
}

pub enum PromptNetPermissionKind {
	net_permission
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalProxyMode {
pub:
	is_set bool
	value  []ProxyMode
}

pub fn make_optional_proxy_mode(value ProxyMode) OptionalProxyMode {
	return OptionalProxyMode{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalProxyKind {
pub:
	is_set bool
	value  []ProxyKind
}

pub fn make_optional_proxy_kind(value ProxyKind) OptionalProxyKind {
	return OptionalProxyKind{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePytestFixtureReference {
pub:
	is_null bool = true
	value   []PytestFixtureReference
}

pub fn make_nullable_pytest_fixture_reference(value PytestFixtureReference) NullablePytestFixtureReference {
	return NullablePytestFixtureReference{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayPytestFixtureItem {
pub:
	is_null bool = true
	value   [][]PytestFixtureItem
}

pub fn make_nullable_array_pytest_fixture_item(value []PytestFixtureItem) NullableArrayPytestFixtureItem {
	return NullableArrayPytestFixtureItem{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayRebaseTodoRowDeserialize {
pub:
	is_null bool = true
	value   [][]RebaseTodoRowDeserialize
}

pub fn make_nullable_array_rebase_todo_row_deserialize(value []RebaseTodoRowDeserialize) NullableArrayRebaseTodoRowDeserialize {
	return NullableArrayRebaseTodoRowDeserialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayRebaseTodoRowSerialize {
pub:
	is_null bool = true
	value   [][]RebaseTodoRowSerialize
}

pub fn make_nullable_array_rebase_todo_row_serialize(value []RebaseTodoRowSerialize) NullableArrayRebaseTodoRowSerialize {
	return NullableArrayRebaseTodoRowSerialize{ is_null: false, value: [value] }
}

pub struct RebaseEditorOperationStart {
pub:
	kind     RebaseEditorOperationStartKind
	upstream NullableString
	options  RebaseOptions
}

pub enum RebaseEditorOperationStartKind {
	start
}

pub struct RebaseEditorOperationContinue {
pub:
	kind  GitOperationDeserializeVariant1Op
	stage bool
}

pub struct RebaseEditorOperationSkip {
pub:
	kind GitOperationDeserializeVariant6Op
}

pub struct RebaseTodoRowDeserializeCommit {
pub:
	kind          RebaseTodoRowDeserializeCommitKind
	line          f64
	action        RebaseAction
	fixup_message NullableRebaseFixupMessage
	id            string
	revision      string
	author        string
	summary       string
	message       string
}

pub enum RebaseTodoRowDeserializeCommitKind {
	commit
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRebaseFixupMessage {
pub:
	is_null bool = true
	value   []RebaseFixupMessage
}

pub fn make_nullable_rebase_fixup_message(value RebaseFixupMessage) NullableRebaseFixupMessage {
	return NullableRebaseFixupMessage{ is_null: false, value: [value] }
}

pub struct RebaseTodoRowDeserializeUpdateRef {
pub:
	kind      RebaseTodoRowDeserializeUpdateRefKind
	line      f64
	reference string
}

pub enum RebaseTodoRowDeserializeUpdateRefKind {
	update_ref
}

pub struct RebaseTodoRowSerializeCommit {
pub:
	kind          RebaseTodoRowDeserializeCommitKind
	line          f64
	action        RebaseAction
	fixup_message OptionalNullableRebaseFixupMessage
	id            string
	revision      string
	author        string
	summary       string
	message       string
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableRebaseFixupMessage {
pub:
	is_set bool
	value  []NullableRebaseFixupMessage
}

pub fn make_optional_nullable_rebase_fixup_message(value NullableRebaseFixupMessage) OptionalNullableRebaseFixupMessage {
	return OptionalNullableRebaseFixupMessage{ is_set: true, value: [value] }
}

pub struct RebaseTodoRowSerializeUpdateRef {
pub:
	kind      RebaseTodoRowDeserializeUpdateRefKind
	line      f64
	reference string
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayClassifiedReference {
pub:
	is_set bool
	value  [][]ClassifiedReference
}

pub fn make_optional_array_classified_reference(value []ClassifiedReference) OptionalArrayClassifiedReference {
	return OptionalArrayClassifiedReference{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRegistryDistribution {
pub:
	is_null bool = true
	value   []RegistryDistribution
}

pub fn make_nullable_registry_distribution(value RegistryDistribution) NullableRegistryDistribution {
	return NullableRegistryDistribution{ is_null: false, value: [value] }
}

pub struct RemoteEditVariant1 {
pub:
	op   RemoteEditVariant1Op
	name string
	url  string
}

pub enum RemoteEditVariant1Op {
	add
}

pub struct RemoteEditVariant2 {
pub:
	op   RemoteEditVariant2Op
	name string
}

pub enum RemoteEditVariant2Op {
	remove
}

pub struct RemoteEditVariant3 {
pub:
	op       FileEditEditKind
	name     string
	new_name string
	url      string
}

pub struct RemoteOpVariant1 {
pub:
	op RemoteOpVariant1Op
	// /**  The incoming-commit poll keeps Git's tag handling and uses saved credentials only. */
	background   OptionalBool
	report       OptionalBool
	skip_remotes OptionalArrayString
}

pub enum RemoteOpVariant1Op {
	fetch
}

pub struct RemoteOpVariant2 {
pub:
	op     RemoteOpVariant2Op
	remote string
	report OptionalBool
}

pub enum RemoteOpVariant2Op {
	fetch_remote
}

pub struct RemoteOpVariant3 {
pub:
	op        RemoteOpVariant3Op
	selection PushSelection
}

pub enum RemoteOpVariant3Op {
	fetch_push_target
}

pub struct RemoteOpVariant4 {
pub:
	op RemoteOpVariant4Op
}

pub enum RemoteOpVariant4Op {
	unshallow
}

pub struct RemoteOpVariant5 {
pub:
	op              RemoteOpVariant5Op
	rebase          bool
	expected_branch OptionalNullableString
}

pub enum RemoteOpVariant5Op {
	pull
}

pub struct RemoteOpVariant6 {
pub:
	op     RemoteOpVariant6Op
	rebase bool
}

pub enum RemoteOpVariant6Op {
	update_project_branch
}

pub struct RemoteOpVariant7 {
pub:
	op     RemoteOpVariant7Op
	parent string
}

pub enum RemoteOpVariant7Op {
	update_submodule
}

pub struct RemoteOpVariant8 {
pub:
	op RemoteOpVariant8Op
}

pub enum RemoteOpVariant8Op {
	pull_lfs
}

pub struct RemoteOpVariant9 {
pub:
	op RemoteOpVariant9Op
}

pub enum RemoteOpVariant9Op {
	init_submodules
}

pub struct RemoteOpVariant10 {
pub:
	op RemoteOpVariant10Op
}

pub enum RemoteOpVariant10Op {
	sync_submodules
}

pub struct RemoteOpVariant11 {
pub:
	op RemoteOpVariant11Op
}

pub enum RemoteOpVariant11Op {
	reset_to_upstream
}

pub struct RemoteOpVariant12 {
pub:
	op               RemoteOpVariant12Op
	force_with_lease bool
	set_upstream     bool
	// /**  Push dialog › Push tags. */
	tags OptionalNullablePushTags
	// /**  Plain `--force` (Force push anyway). */
	force OptionalBool
	// /**  Push dialog › Run Git hooks unchecked (`--no-verify`). */
	no_verify OptionalBool
}

pub enum RemoteOpVariant12Op {
	push
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePushTags {
pub:
	is_null bool = true
	value   []PushTags
}

pub fn make_nullable_push_tags(value PushTags) NullablePushTags {
	return NullablePushTags{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullablePushTags {
pub:
	is_set bool
	value  []NullablePushTags
}

pub fn make_optional_nullable_push_tags(value NullablePushTags) OptionalNullablePushTags {
	return OptionalNullablePushTags{ is_set: true, value: [value] }
}

pub struct RemoteOpVariant13 {
pub:
	op               RemoteOpVariant13Op
	selection        PushSelection
	force_with_lease bool
	set_upstream     bool
	tags             NullablePushTags
	no_verify        bool
	inspected        OptionalNullablePushInspection
}

pub enum RemoteOpVariant13Op {
	push_selected
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePushInspection {
pub:
	is_null bool = true
	value   []PushInspection
}

pub fn make_nullable_push_inspection(value PushInspection) NullablePushInspection {
	return NullablePushInspection{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullablePushInspection {
pub:
	is_set bool
	value  []NullablePushInspection
}

pub fn make_optional_nullable_push_inspection(value NullablePushInspection) OptionalNullablePushInspection {
	return OptionalNullablePushInspection{ is_set: true, value: [value] }
}

pub struct RemoteOpVariant14 {
pub:
	op         RemoteOpVariant14Op
	divergence PushDivergence
	tags       NullablePushTags
	no_verify  bool
}

pub enum RemoteOpVariant14Op {
	force_push_rejected
}

pub struct RemoteOpVariant15 {
pub:
	op     RemoteOpVariant15Op
	branch string
}

pub enum RemoteOpVariant15Op {
	delete_branch
}

pub struct RemoteOpVariant16 {
pub:
	op               RemoteOpVariant16Op
	branch           string
	revision         NullableString
	force_with_lease bool
	target           OptionalNullableString
	remote           OptionalNullableString
	force            OptionalBool
	// /**  Record the target as upstream (Push dialog › Set upstream). */
	set_upstream OptionalBool
	no_verify    OptionalBool
}

pub enum RemoteOpVariant16Op {
	push_branch
}

pub struct RemoteOpVariant17 {
pub:
	op     RemoteOpVariant17Op
	tag    string
	remote string
}

pub enum RemoteOpVariant17Op {
	push_tag
}

pub struct RemoteOpVariant18 {
pub:
	op     RemoteOpVariant18Op
	tag    string
	remote string
}

pub enum RemoteOpVariant18Op {
	delete_remote_tag
}

pub struct RemoteOpVariant19 {
pub:
	op      RemoteOpVariant19Op
	deleted DeletedTag
}

pub enum RemoteOpVariant19Op {
	delete_tag_on_remotes
}

pub struct RemoteOpVariant20 {
pub:
	op       RemoteOpVariant20Op
	remote   string
	branches []string
	// /**  Explicit rebase or merge. Null uses Git's configured pull behavior. */
	rebase  NullableBool
	options MergeOptions
}

pub enum RemoteOpVariant20Op {
	pull_from
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRemoteIdlePolicy {
pub:
	is_null bool = true
	value   []RemoteIdlePolicy
}

pub fn make_nullable_remote_idle_policy(value RemoteIdlePolicy) NullableRemoteIdlePolicy {
	return NullableRemoteIdlePolicy{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableRemoteIdlePolicy {
pub:
	is_set bool
	value  []NullableRemoteIdlePolicy
}

pub fn make_optional_nullable_remote_idle_policy(value NullableRemoteIdlePolicy) OptionalNullableRemoteIdlePolicy {
	return OptionalNullableRemoteIdlePolicy{ is_set: true, value: [value] }
}

pub struct RemoteTargetSsh {
pub:
	kind   DockerEndpointSshKind
	config string
}

pub struct RemoteTargetWsl {
pub:
	kind   RemoteTargetWslKind
	distro string
}

pub enum RemoteTargetWslKind {
	wsl
}

pub struct RemoteTargetDevContainer {
pub:
	kind   RemoteTargetDevContainerKind
	folder string
	config string
}

pub enum RemoteTargetDevContainerKind {
	dev_container
}

pub struct ReplaceEventFile {
pub:
	field_type   DiffSideDeserializeFileType
	path         IpcPath
	replacements f64
	done         f64
	total        f64
}

pub struct ReplaceEventFailed {
pub:
	field_type ClipboardAnswerFailedKind
	path       IpcPath
	message    string
	done       f64
	total      f64
}

pub struct ReplaceEventDone {
pub:
	field_type CheckoutOutcomeDoneKind
	summary    ReplaceSummary
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayPos {
pub:
	is_null bool = true
	value   [][]Pos
}

pub fn make_nullable_array_pos(value []Pos) NullableArrayPos {
	return NullableArrayPos{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableArrayPos {
pub:
	is_set bool
	value  []NullableArrayPos
}

pub fn make_optional_nullable_array_pos(value NullableArrayPos) OptionalNullableArrayPos {
	return OptionalNullableArrayPos{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayBeforeLaunchTask {
pub:
	is_set bool
	value  [][]BeforeLaunchTask
}

pub fn make_optional_array_before_launch_task(value []BeforeLaunchTask) OptionalArrayBeforeLaunchTask {
	return OptionalArrayBeforeLaunchTask{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableBuildPolicy {
pub:
	is_null bool = true
	value   []BuildPolicy
}

pub fn make_nullable_build_policy(value BuildPolicy) NullableBuildPolicy {
	return NullableBuildPolicy{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableBuildPolicy {
pub:
	is_set bool
	value  []NullableBuildPolicy
}

pub fn make_optional_nullable_build_policy(value NullableBuildPolicy) OptionalNullableBuildPolicy {
	return OptionalNullableBuildPolicy{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalRunTargetKind {
pub:
	is_set bool
	value  []RunTargetKind
}

pub fn make_optional_run_target_kind(value RunTargetKind) OptionalRunTargetKind {
	return OptionalRunTargetKind{ is_set: true, value: [value] }
}

pub struct ScaffoldEventStep {
pub:
	field_type BuildEventStepKind
	text       string
}

pub struct ScaffoldEventLine {
pub:
	field_type InstallEventLineType
	text       string
}

pub struct SearchEventFile {
pub:
	field_type DiffSideDeserializeFileType
	file       FileMatches
}

pub struct SearchEventDone {
pub:
	field_type CheckoutOutcomeDoneKind
	summary    SearchSummary
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalSearchContext {
pub:
	is_set bool
	value  []SearchContext
}

pub fn make_optional_search_context(value SearchContext) OptionalSearchContext {
	return OptionalSearchContext{ is_set: true, value: [value] }
}

pub struct SearchScopeProject {
pub:
	kind SearchScopeProjectKind
}

pub enum SearchScopeProjectKind {
	project
}

pub struct SearchScopeDirectory {
pub:
	kind SearchScopeDirectoryKind
	path IpcPath
}

pub enum SearchScopeDirectoryKind {
	directory
}

pub struct SearchScopeFiles {
pub:
	kind  SearchScopeFilesKind
	paths []IpcPath
}

pub enum SearchScopeFilesKind {
	files
}

pub struct SearchScopeFileSet {
pub:
	kind SearchScopeFileSetKind
	set  ProjectFileSet
}

pub enum SearchScopeFileSetKind {
	file_set
}

pub struct SearchScopePattern {
pub:
	kind    SearchScopePatternKind
	pattern string
}

pub enum SearchScopePatternKind {
	pattern
}

pub struct ServicePaneMessage {
pub:
	kind  AgentEntryMessageType
	value string
}

pub struct ServicePaneText {
pub:
	kind  DiffSideDeserializeTextType
	value string
}

pub struct ServicePaneLog {
pub:
	kind  ServicePaneLogKind
	value ServiceLog
}

pub enum ServicePaneLogKind {
	log
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableExceptionClassSupport {
pub:
	is_null bool = true
	value   []ExceptionClassSupport
}

pub fn make_nullable_exception_class_support(value ExceptionClassSupport) NullableExceptionClassSupport {
	return NullableExceptionClassSupport{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSettingsDeserialize {
pub:
	is_null bool = true
	value   []SettingsDeserialize
}

pub fn make_nullable_settings_deserialize(value SettingsDeserialize) NullableSettingsDeserialize {
	return NullableSettingsDeserialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSettingsSerialize {
pub:
	is_null bool = true
	value   []SettingsSerialize
}

pub fn make_nullable_settings_serialize(value SettingsSerialize) NullableSettingsSerialize {
	return NullableSettingsSerialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLaunchDeserialize {
pub:
	is_null bool = true
	value   []LaunchDeserialize
}

pub fn make_nullable_launch_deserialize(value LaunchDeserialize) NullableLaunchDeserialize {
	return NullableLaunchDeserialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRemoteSessionDeserialize {
pub:
	is_null bool = true
	value   []RemoteSessionDeserialize
}

pub fn make_nullable_remote_session_deserialize(value RemoteSessionDeserialize) NullableRemoteSessionDeserialize {
	return NullableRemoteSessionDeserialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableProjectInfoDeserialize {
pub:
	is_null bool = true
	value   []ProjectInfoDeserialize
}

pub fn make_nullable_project_info_deserialize(value ProjectInfoDeserialize) NullableProjectInfoDeserialize {
	return NullableProjectInfoDeserialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLaunchSerialize {
pub:
	is_null bool = true
	value   []LaunchSerialize
}

pub fn make_nullable_launch_serialize(value LaunchSerialize) NullableLaunchSerialize {
	return NullableLaunchSerialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRemoteSessionSerialize {
pub:
	is_null bool = true
	value   []RemoteSessionSerialize
}

pub fn make_nullable_remote_session_serialize(value RemoteSessionSerialize) NullableRemoteSessionSerialize {
	return NullableRemoteSessionSerialize{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableProjectInfoSerialize {
pub:
	is_null bool = true
	value   []ProjectInfoSerialize
}

pub fn make_nullable_project_info_serialize(value ProjectInfoSerialize) NullableProjectInfoSerialize {
	return NullableProjectInfoSerialize{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGeneralSettings {
pub:
	is_set bool
	value  []GeneralSettings
}

pub fn make_optional_general_settings(value GeneralSettings) OptionalGeneralSettings {
	return OptionalGeneralSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAppearanceSettingsDeserialize {
pub:
	is_set bool
	value  []AppearanceSettingsDeserialize
}

pub fn make_optional_appearance_settings_deserialize(value AppearanceSettingsDeserialize) OptionalAppearanceSettingsDeserialize {
	return OptionalAppearanceSettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalEditorSettingsDeserialize {
pub:
	is_set bool
	value  []EditorSettingsDeserialize
}

pub fn make_optional_editor_settings_deserialize(value EditorSettingsDeserialize) OptionalEditorSettingsDeserialize {
	return OptionalEditorSettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalFileSettings {
pub:
	is_set bool
	value  []FileSettings
}

pub fn make_optional_file_settings(value FileSettings) OptionalFileSettings {
	return OptionalFileSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapCustomKeymap {
pub:
	is_set bool
	value  []map[string]CustomKeymap
}

pub fn make_optional_map_custom_keymap(value map[string]CustomKeymap) OptionalMapCustomKeymap {
	return OptionalMapCustomKeymap{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNotificationSettings {
pub:
	is_set bool
	value  []NotificationSettings
}

pub fn make_optional_notification_settings(value NotificationSettings) OptionalNotificationSettings {
	return OptionalNotificationSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalProxySettings {
pub:
	is_set bool
	value  []ProxySettings
}

pub fn make_optional_proxy_settings(value ProxySettings) OptionalProxySettings {
	return OptionalProxySettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalLanguagesSettings {
pub:
	is_set bool
	value  []LanguagesSettings
}

pub fn make_optional_languages_settings(value LanguagesSettings) OptionalLanguagesSettings {
	return OptionalLanguagesSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalProjectStructureSettings {
pub:
	is_set bool
	value  []ProjectStructureSettings
}

pub fn make_optional_project_structure_settings(value ProjectStructureSettings) OptionalProjectStructureSettings {
	return OptionalProjectStructureSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalVcsSettings {
pub:
	is_set bool
	value  []VcsSettings
}

pub fn make_optional_vcs_settings(value VcsSettings) OptionalVcsSettings {
	return OptionalVcsSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalBuildSettings {
pub:
	is_set bool
	value  []BuildSettings
}

pub fn make_optional_build_settings(value BuildSettings) OptionalBuildSettings {
	return OptionalBuildSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalConsoleSettings {
pub:
	is_set bool
	value  []ConsoleSettings
}

pub fn make_optional_console_settings(value ConsoleSettings) OptionalConsoleSettings {
	return OptionalConsoleSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDebuggerSettings {
pub:
	is_set bool
	value  []DebuggerSettings
}

pub fn make_optional_debugger_settings(value DebuggerSettings) OptionalDebuggerSettings {
	return OptionalDebuggerSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalRunSettings {
pub:
	is_set bool
	value  []RunSettings
}

pub fn make_optional_run_settings(value RunSettings) OptionalRunSettings {
	return OptionalRunSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalTerminalSettings {
pub:
	is_set bool
	value  []TerminalSettings
}

pub fn make_optional_terminal_settings(value TerminalSettings) OptionalTerminalSettings {
	return OptionalTerminalSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalActionsOnSaveSettings {
pub:
	is_set bool
	value  []ActionsOnSaveSettings
}

pub fn make_optional_actions_on_save_settings(value ActionsOnSaveSettings) OptionalActionsOnSaveSettings {
	return OptionalActionsOnSaveSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayExternalTool {
pub:
	is_set bool
	value  [][]ExternalTool
}

pub fn make_optional_array_external_tool(value []ExternalTool) OptionalArrayExternalTool {
	return OptionalArrayExternalTool{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalExternalDiffSettings {
pub:
	is_set bool
	value  []ExternalDiffSettings
}

pub fn make_optional_external_diff_settings(value ExternalDiffSettings) OptionalExternalDiffSettings {
	return OptionalExternalDiffSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapToolSettings {
pub:
	is_set bool
	value  []map[string]ToolSettings
}

pub fn make_optional_map_tool_settings(value map[string]ToolSettings) OptionalMapToolSettings {
	return OptionalMapToolSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapLanguageServerSettingsDeserialize {
pub:
	is_set bool
	value  []map[string]LanguageServerSettingsDeserialize
}

pub fn make_optional_map_language_server_settings_deserialize(value map[string]LanguageServerSettingsDeserialize) OptionalMapLanguageServerSettingsDeserialize {
	return OptionalMapLanguageServerSettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayJsonSchemaMapping {
pub:
	is_set bool
	value  [][]JsonSchemaMapping
}

pub fn make_optional_array_json_schema_mapping(value []JsonSchemaMapping) OptionalArrayJsonSchemaMapping {
	return OptionalArrayJsonSchemaMapping{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalToolDownloadSettings {
pub:
	is_set bool
	value  []ToolDownloadSettings
}

pub fn make_optional_tool_download_settings(value ToolDownloadSettings) OptionalToolDownloadSettings {
	return OptionalToolDownloadSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalInspectionSettings {
pub:
	is_set bool
	value  []InspectionSettings
}

pub fn make_optional_inspection_settings(value InspectionSettings) OptionalInspectionSettings {
	return OptionalInspectionSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalSpellingSettings {
pub:
	is_set bool
	value  []SpellingSettings
}

pub fn make_optional_spelling_settings(value SpellingSettings) OptionalSpellingSettings {
	return OptionalSpellingSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalSshSettings {
pub:
	is_set bool
	value  []SshSettings
}

pub fn make_optional_ssh_settings(value SshSettings) OptionalSshSettings {
	return OptionalSshSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalRemoteDevelopmentSettings {
pub:
	is_set bool
	value  []RemoteDevelopmentSettings
}

pub fn make_optional_remote_development_settings(value RemoteDevelopmentSettings) OptionalRemoteDevelopmentSettings {
	return OptionalRemoteDevelopmentSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDeploymentSettings {
pub:
	is_set bool
	value  []DeploymentSettings
}

pub fn make_optional_deployment_settings(value DeploymentSettings) OptionalDeploymentSettings {
	return OptionalDeploymentSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayRunTarget {
pub:
	is_set bool
	value  [][]RunTarget
}

pub fn make_optional_array_run_target(value []RunTarget) OptionalArrayRunTarget {
	return OptionalArrayRunTarget{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCMakeSettingsDeserialize {
pub:
	is_set bool
	value  []CMakeSettingsDeserialize
}

pub fn make_optional_c_make_settings_deserialize(value CMakeSettingsDeserialize) OptionalCMakeSettingsDeserialize {
	return OptionalCMakeSettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentSettingsDeserialize {
pub:
	is_set bool
	value  []AgentSettingsDeserialize
}

pub fn make_optional_agent_settings_deserialize(value AgentSettingsDeserialize) OptionalAgentSettingsDeserialize {
	return OptionalAgentSettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMcpServerSettingsDeserialize {
pub:
	is_set bool
	value  []McpServerSettingsDeserialize
}

pub fn make_optional_mcp_server_settings_deserialize(value McpServerSettingsDeserialize) OptionalMcpServerSettingsDeserialize {
	return OptionalMcpServerSettingsDeserialize{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalAgentSecuritySettings {
pub:
	is_set bool
	value  []AgentSecuritySettings
}

pub fn make_optional_agent_security_settings(value AgentSecuritySettings) OptionalAgentSecuritySettings {
	return OptionalAgentSecuritySettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayNamedScope {
pub:
	is_set bool
	value  [][]NamedScope
}

pub fn make_optional_array_named_scope(value []NamedScope) OptionalArrayNamedScope {
	return OptionalArrayNamedScope{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalFileColorSettings {
pub:
	is_set bool
	value  []FileColorSettings
}

pub fn make_optional_file_color_settings(value FileColorSettings) OptionalFileColorSettings {
	return OptionalFileColorSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalDatabaseSettings {
pub:
	is_set bool
	value  []DatabaseSettings
}

pub fn make_optional_database_settings(value DatabaseSettings) OptionalDatabaseSettings {
	return OptionalDatabaseSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalSettingsSyncSettings {
pub:
	is_set bool
	value  []SettingsSyncSettings
}

pub fn make_optional_settings_sync_settings(value SettingsSyncSettings) OptionalSettingsSyncSettings {
	return OptionalSettingsSyncSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalMapMapJson2Any {
pub:
	is_set bool
	value  []map[string]map[string]json2.Any
}

pub fn make_optional_map_map_json2_any(value map[string]map[string]json2.Any) OptionalMapMapJson2Any {
	return OptionalMapMapJson2Any{ is_set: true, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct SignatureParametersItem {
pub:
	item0 f64
	item1 f64
}

pub struct SkipReasonNameTaken {
pub:
	kind SkipReasonNameTakenKind
}

pub enum SkipReasonNameTakenKind {
	name_taken
}

pub struct SkipReasonSameAs {
pub:
	kind     SkipReasonSameAsKind
	existing string
}

pub enum SkipReasonSameAsKind {
	same_as
}

pub struct SkipReasonUnsupportedType {
pub:
	kind       SkipReasonUnsupportedTypeKind
	field_type string
}

pub enum SkipReasonUnsupportedTypeKind {
	unsupported_type
}

pub struct SkipReasonUnsupportedRequest {
pub:
	kind    SkipReasonUnsupportedRequestKind
	request string
}

pub enum SkipReasonUnsupportedRequestKind {
	unsupported_request
}

pub struct SkipReasonUnsupportedAttach {
pub:
	kind SkipReasonUnsupportedAttachKind
}

pub enum SkipReasonUnsupportedAttachKind {
	unsupported_attach
}

pub struct SkipReasonVariable {
pub:
	kind     SkipReasonVariableKind
	variable string
}

pub enum SkipReasonVariableKind {
	variable
}

pub struct SkipReasonNothingToRun {
pub:
	kind SkipReasonNothingToRunKind
}

pub enum SkipReasonNothingToRunKind {
	nothing_to_run
}

pub struct SkipReasonPathVariable {
pub:
	kind     SkipReasonPathVariableKind
	variable string
}

pub enum SkipReasonPathVariableKind {
	path_variable
}

pub struct SkipReasonSeveralModules {
pub:
	kind     SkipReasonSeveralModulesKind
	variable string
}

pub enum SkipReasonSeveralModulesKind {
	several_modules
}

pub struct SkipReasonMissingFile {
pub:
	kind SkipReasonMissingFileKind
	file string
}

pub enum SkipReasonMissingFileKind {
	missing_file
}

pub struct SkipReasonInvalidFile {
pub:
	kind   SkipReasonInvalidFileKind
	detail string
}

pub enum SkipReasonInvalidFileKind {
	invalid_file
}

pub struct SkipReasonMissingMember {
pub:
	kind   SkipReasonMissingMemberKind
	member string
}

pub enum SkipReasonMissingMemberKind {
	missing_member
}

pub struct SkipReasonInvalid {
pub:
	kind SkipReasonInvalidKind
}

pub enum SkipReasonInvalidKind {
	invalid
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArraySshConfiguration {
pub:
	is_set bool
	value  [][]SshConfiguration
}

pub fn make_optional_array_ssh_configuration(value []SshConfiguration) OptionalArraySshConfiguration {
	return OptionalArraySshConfiguration{ is_set: true, value: [value] }
}

pub struct StashApplyOutcomeDone {
pub:
	kind CheckoutOutcomeDoneKind
}

pub struct StashApplyOutcomeConflicts {
pub:
	kind       CheckoutOutcomeConflictsKind
	repository IpcPath
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayStatusMenuEntry {
pub:
	is_set bool
	value  [][]StatusMenuEntry
}

pub fn make_optional_array_status_menu_entry(value []StatusMenuEntry) OptionalArrayStatusMenuEntry {
	return OptionalArrayStatusMenuEntry{ is_set: true, value: [value] }
}

pub struct StatusMenuEntryAction {
pub:
	kind        MenuNodeDeserializeActionKind
	label       string
	description NullableString
	command     string
	argument    NullableString
}

pub struct StatusMenuEntrySeparator {
pub:
	kind MenuNodeDeserializeSeparatorKind
}

pub struct StatusMenuEntryHeader {
pub:
	kind  StatusMenuEntryHeaderKind
	label string
}

pub enum StatusMenuEntryHeaderKind {
	header
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableChainUnavailable {
pub:
	is_null bool = true
	value   []ChainUnavailable
}

pub fn make_nullable_chain_unavailable(value ChainUnavailable) NullableChainUnavailable {
	return NullableChainUnavailable{ is_null: false, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalNullableChainUnavailable {
pub:
	is_set bool
	value  []NullableChainUnavailable
}

pub fn make_optional_nullable_chain_unavailable(value NullableChainUnavailable) OptionalNullableChainUnavailable {
	return OptionalNullableChainUnavailable{ is_set: true, value: [value] }
}

pub struct StreamTraceResultDeserializeReady {
pub:
	status CoveragePreparedDeserializeReadyStatus
	chain  StreamChainInfoDeserialize
	// /**
	//  *  Column titles by recorded step: `steps[0]` is the root call's name (empty for a stream
	//  *  held in a local), then each operation that records, modifiers left out.
	//  */
	steps []string
	// /**  In recording order. */
	records []TraceRecordView
	// /**  Parallel to `records`. */
	links    []Link
	terminal TerminalView
	banners  []TraceBanner
	// /**  The stop the values belong to, for `debug_jvm_memory_fields`. */
	generation f64
}

pub struct StreamTraceResultDeserializeUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason TraceUnavailable
}

pub struct StreamTraceResultDeserializeFailed {
pub:
	status ClipboardAnswerFailedKind
	detail string
}

pub struct StreamTraceResultDeserializeCancelled {
pub:
	status AbortStateCancelledKind
	detail string
}

pub struct StreamTraceResultSerializeReady {
pub:
	status CoveragePreparedDeserializeReadyStatus
	chain  StreamChainInfoSerialize
	// /**
	//  *  Column titles by recorded step: `steps[0]` is the root call's name (empty for a stream
	//  *  held in a local), then each operation that records, modifiers left out.
	//  */
	steps []string
	// /**  In recording order. */
	records []TraceRecordView
	// /**  Parallel to `records`. */
	links    []Link
	terminal TerminalView
	banners  []TraceBanner
	// /**  The stop the values belong to, for `debug_jvm_memory_fields`. */
	generation f64
}

pub struct StreamTraceResultSerializeUnavailable {
pub:
	status HeapCaptureResultUnavailableStatus
	reason TraceUnavailable
}

pub struct StreamTraceResultSerializeFailed {
pub:
	status ClipboardAnswerFailedKind
	detail string
}

pub struct StreamTraceResultSerializeCancelled {
pub:
	status AbortStateCancelledKind
	detail string
}

pub struct StructuralEventFile {
pub:
	field_type DiffSideDeserializeFileType
	file       StructuralFile
}

pub struct StructuralEventDone {
pub:
	field_type CheckoutOutcomeDoneKind
	summary    StructuralSummary
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableFileStamp {
pub:
	is_null bool = true
	value   []FileStamp
}

pub fn make_nullable_file_stamp(value FileStamp) NullableFileStamp {
	return NullableFileStamp{ is_null: false, value: [value] }
}

pub struct TerminalViewValue {
pub:
	kind  CommandAnswerValueKind
	value JvmValue
}

pub struct TerminalViewVoid {
pub:
	kind TerminalViewVoidKind
}

pub enum TerminalViewVoidKind {
	void
}

pub struct TerminalViewThrew {
pub:
	kind      TerminalViewThrewKind
	exception JvmValue
}

pub enum TerminalViewThrewKind {
	threw
}

pub struct TraceBannerTruncated {
pub:
	kind    AgentEventDeserializeTruncatedType
	dropped f64
}

pub struct TraceBannerCountFromSize {
pub:
	kind TraceBannerCountFromSizeKind
}

pub enum TraceBannerCountFromSizeKind {
	count_from_size
}

pub struct TraceBannerSortedPassThrough {
pub:
	kind TraceBannerSortedPassThroughKind
	step f64
}

pub enum TraceBannerSortedPassThroughKind {
	sorted_pass_through
}

pub struct TraceBannerSequentialized {
pub:
	kind TraceBannerSequentializedKind
}

pub enum TraceBannerSequentializedKind {
	sequentialized
}

pub struct TraceBannerBreakpointsSkipped {
pub:
	kind  TraceBannerBreakpointsSkippedKind
	count f64
}

pub enum TraceBannerBreakpointsSkippedKind {
	breakpoints_skipped
}

pub struct TraceBannerBreakpointsResumed {
pub:
	kind  TraceBannerBreakpointsResumedKind
	count f64
}

pub enum TraceBannerBreakpointsResumedKind {
	breakpoints_resumed
}

pub struct TraceBannerThrew {
pub:
	kind TerminalViewThrewKind
}

pub struct TraceUnavailableNoBackend {
pub:
	kind ChainUnavailableNoBackendKind
}

pub struct TraceUnavailableNotSuspended {
pub:
	kind JvmInspectUnavailableNotSuspendedKind
}

pub struct TraceUnavailableNotAtChainStart {
pub:
	kind   ChainUnavailableNotAtChainStartKind
	detail string
}

pub struct TraceUnavailableBusy {
pub:
	kind TraceUnavailableBusyKind
}

pub enum TraceUnavailableBusyKind {
	busy
}

pub struct TraceUnavailableNoSession {
pub:
	kind TraceUnavailableNoSessionKind
}

pub enum TraceUnavailableNoSessionKind {
	no_session
}

pub struct TraceUnavailableUnsupported {
pub:
	kind   CoveragePreparedDeserializeUnsupportedStatus
	detail string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableUnrealEngine {
pub:
	is_null bool = true
	value   []UnrealEngine
}

pub fn make_nullable_unreal_engine(value UnrealEngine) NullableUnrealEngine {
	return NullableUnrealEngine{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableUpdateInfo {
pub:
	is_null bool = true
	value   []UpdateInfo
}

pub fn make_nullable_update_info(value UpdateInfo) NullableUpdateInfo {
	return NullableUpdateInfo{ is_null: false, value: [value] }
}

pub struct UpdateProgressDownloading {
pub:
	field_type UpdateProgressDownloadingType
	downloaded NullableF64
	total      NullableF64
}

pub enum UpdateProgressDownloadingType {
	downloading
}

pub struct UpdateProgressInstalling {
pub:
	field_type UpdateProgressInstallingType
}

pub enum UpdateProgressInstallingType {
	installing
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGitSettings {
pub:
	is_set bool
	value  []GitSettings
}

pub fn make_optional_git_settings(value GitSettings) OptionalGitSettings {
	return OptionalGitSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalCommitSettings {
pub:
	is_set bool
	value  []CommitSettings
}

pub fn make_optional_commit_settings(value CommitSettings) OptionalCommitSettings {
	return OptionalCommitSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalVcsConfirmationSettings {
pub:
	is_set bool
	value  []VcsConfirmationSettings
}

pub fn make_optional_vcs_confirmation_settings(value VcsConfirmationSettings) OptionalVcsConfirmationSettings {
	return OptionalVcsConfirmationSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalShelfSettings {
pub:
	is_set bool
	value  []ShelfSettings
}

pub fn make_optional_shelf_settings(value ShelfSettings) OptionalShelfSettings {
	return OptionalShelfSettings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayIssueLink {
pub:
	is_set bool
	value  [][]IssueLink
}

pub fn make_optional_array_issue_link(value []IssueLink) OptionalArrayIssueLink {
	return OptionalArrayIssueLink{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalVcsMappings {
pub:
	is_set bool
	value  []VcsMappings
}

pub fn make_optional_vcs_mappings(value VcsMappings) OptionalVcsMappings {
	return OptionalVcsMappings{ is_set: true, value: [value] }
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalGithubSettings {
pub:
	is_set bool
	value  []GithubSettings
}

pub fn make_optional_github_settings(value GithubSettings) OptionalGithubSettings {
	return OptionalGithubSettings{ is_set: true, value: [value] }
}

pub struct ViewBodyMessage {
pub:
	kind  AgentEntryMessageType
	value string
}

pub struct ViewBodyTree {
pub:
	kind  ViewBodyTreeKind
	value []ViewTreeItem
}

pub enum ViewBodyTreeKind {
	tree
}

pub struct ViewBodyList {
pub:
	kind  ViewBodyListKind
	value []ViewListItem
}

pub enum ViewBodyListKind {
	list
}

pub struct ViewBodyForm {
pub:
	kind  ViewBodyFormKind
	value []ViewField
}

pub enum ViewBodyFormKind {
	form
}

pub struct ViewBodyTable {
pub:
	kind  ViewBodyTableKind
	value ViewTable
}

pub enum ViewBodyTableKind {
	table
}

pub struct ViewBodyHtml {
pub:
	kind  ViewBodyHtmlKind
	value string
}

pub enum ViewBodyHtmlKind {
	html
}

pub struct ViewEventButton {
pub:
	kind ViewEventButtonKind
	id   string
}

pub enum ViewEventButtonKind {
	button
}

pub struct ViewEventActivate {
pub:
	kind ViewEventActivateKind
	key  string
}

pub enum ViewEventActivateKind {
	activate
}

pub struct ViewEventSelect {
pub:
	kind ViewEventSelectKind
	key  string
}

pub enum ViewEventSelectKind {
	field_select
}

pub struct ViewEventExpand {
pub:
	kind ViewEventExpandKind
	key  string
}

pub enum ViewEventExpandKind {
	expand
}

pub struct ViewEventCollapse {
pub:
	kind ViewEventCollapseKind
	key  string
}

pub enum ViewEventCollapseKind {
	collapse
}

pub struct ViewEventField {
pub:
	kind  HeapEdgeFieldKind
	key   string
	value string
}

pub struct ViewEventCell {
pub:
	kind   ViewEventCellKind
	row    f64
	column f64
	value  string
}

pub enum ViewEventCellKind {
	cell
}

pub struct ViewEventInsertRow {
pub:
	kind   ViewEventInsertRowKind
	before f64
}

pub enum ViewEventInsertRowKind {
	insert_row
}

pub struct ViewEventDeleteRows {
pub:
	kind ViewEventDeleteRowsKind
	rows []f64
}

pub enum ViewEventDeleteRowsKind {
	delete_rows
}

pub struct ViewEventMessage {
pub:
	kind AgentEntryMessageType
	text string
}

pub struct ViewEventSort {
pub:
	kind       ViewEventSortKind
	column     f64
	descending bool
}

pub enum ViewEventSortKind {
	sort
}

pub struct ViewEventTableSelect {
pub:
	kind ViewEventTableSelectKind
	row  f64
}

pub enum ViewEventTableSelectKind {
	table_select
}

pub struct ViewEventTableActivate {
pub:
	kind ViewEventTableActivateKind
	row  f64
}

pub enum ViewEventTableActivateKind {
	table_activate
}

pub struct ViewEventClosed {
pub:
	kind JvmBackendStateClosedKind
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableTableSort {
pub:
	is_null bool = true
	value   []TableSort
}

pub fn make_nullable_table_sort(value TableSort) NullableTableSort {
	return NullableTableSort{ is_null: false, value: [value] }
}

pub struct WindowRequestDeserializeDatabaseConnect {
pub:
	kind WindowRequestDeserializeDatabaseConnectKind
	id   string
}

pub enum WindowRequestDeserializeDatabaseConnectKind {
	database_connect
}

pub struct WindowRequestDeserializeContentTab {
pub:
	kind WindowRequestDeserializeContentTabKind
	tab  ContentTab
}

pub enum WindowRequestDeserializeContentTabKind {
	content_tab
}

pub struct WindowRequestDeserializeRun {
pub:
	kind      McpBackgroundHoldRunKind
	operation string
	config    RunConfigDeserialize
	debug     bool
}

pub struct WindowRequestDeserializeTerminal {
pub:
	kind      WindowRequestDeserializeTerminalKind
	operation string
	key       string
	title     string
	program   IpcPath
	args      []string
	env       map[string]string
	cwd       IpcPath
}

pub enum WindowRequestDeserializeTerminalKind {
	terminal
}

pub struct WindowRequestSerializeDatabaseConnect {
pub:
	kind WindowRequestDeserializeDatabaseConnectKind
	id   string
}

pub struct WindowRequestSerializeContentTab {
pub:
	kind WindowRequestDeserializeContentTabKind
	tab  ContentTab
}

pub struct WindowRequestSerializeRun {
pub:
	kind      McpBackgroundHoldRunKind
	operation string
	config    RunConfigSerialize
	debug     bool
}

pub struct WindowRequestSerializeTerminal {
pub:
	kind      WindowRequestDeserializeTerminalKind
	operation string
	key       string
	title     string
	program   IpcPath
	args      []string
	env       map[string]string
	cwd       IpcPath
}

pub struct WorkbenchEventDocumentChanged {
pub:
	kind  WorkbenchEventDocumentChangedKind
	value DocumentChanged
}

pub enum WorkbenchEventDocumentChangedKind {
	document_changed
}

pub struct WorkbenchEventWebsocketReady {
pub:
	kind  PluginEventDeserializeWebsocketReadyType
	value WebsocketReady
}

pub struct WorkbenchEventRunExited {
pub:
	kind  IdeEventRunExitedType
	value RunExited
}

pub struct WorkbenchEventTerminalExited {
pub:
	kind  IdeEventTerminalExitedType
	value TerminalExited
}

pub struct WorkbenchEventContentTabAction {
pub:
	kind  WorkbenchEventContentTabActionKind
	value ContentTabAction
}

pub enum WorkbenchEventContentTabActionKind {
	content_tab_action
}

pub struct WorkbenchEventFileClosed {
pub:
	kind  WorkbenchEventFileClosedKind
	value string
}

pub enum WorkbenchEventFileClosedKind {
	file_closed
}

pub struct WorkbenchEventSettingsChanged {
pub:
	kind  IdeEventSettingsChangedType
	value []string
}

pub struct WorkbenchEventExtensionsChanged {
pub:
	kind  WorkbenchEventExtensionsChangedKind
	value []string
}

pub enum WorkbenchEventExtensionsChangedKind {
	extensions_changed
}

pub struct WorkbenchEventInputModeChanged {
pub:
	kind  WorkbenchEventInputModeChangedKind
	value InputMode
}

pub enum WorkbenchEventInputModeChangedKind {
	input_mode_changed
}

pub struct WorkbenchEventFileOpened {
pub:
	kind  WorkbenchEventFileOpenedKind
	value string
}

pub enum WorkbenchEventFileOpenedKind {
	file_opened
}

pub struct WorkbenchEventFileSaved {
pub:
	kind  WorkbenchEventFileSavedKind
	value string
}

pub enum WorkbenchEventFileSavedKind {
	file_saved
}

pub struct WorkbenchEventFilesChanged {
pub:
	kind  WorkbenchEventFilesChangedKind
	value FilesChanged
}

pub enum WorkbenchEventFilesChangedKind {
	files_changed
}

pub struct WorkbenchEventEditorFocused {
pub:
	kind  WorkbenchEventEditorFocusedKind
	value NullableString
}

pub enum WorkbenchEventEditorFocusedKind {
	editor_focused
}

pub struct WorkbenchEventCaretMoved {
pub:
	kind  WorkbenchEventCaretMovedKind
	value CaretMoved
}

pub enum WorkbenchEventCaretMovedKind {
	caret_moved
}

pub struct WorkbenchEventActionPerformed {
pub:
	kind  WorkbenchEventActionPerformedKind
	value ActionPerformed
}

pub enum WorkbenchEventActionPerformedKind {
	action_performed
}

pub struct WorkbenchEventVcsChanged {
pub:
	kind  IdeEventVcsChangedType
	value string
}

pub struct WorkbenchEventProblemsChanged {
pub:
	kind WorkbenchEventProblemsChangedKind
}

pub enum WorkbenchEventProblemsChangedKind {
	problems_changed
}

pub struct WorkbenchEventProjectClosed {
pub:
	kind  WorkbenchEventProjectClosedKind
	value string
}

pub enum WorkbenchEventProjectClosedKind {
	project_closed
}

pub struct WorkbenchEventWatchedFilesChanged {
pub:
	kind  WorkbenchEventWatchedFilesChangedKind
	value FilesChanged
}

pub enum WorkbenchEventWatchedFilesChangedKind {
	watched_files_changed
}

pub struct WorkbenchEventScheduled {
pub:
	kind WorkbenchEventScheduledKind
}

pub enum WorkbenchEventScheduledKind {
	scheduled
}

// Absent or one owned payload; a set box contains exactly one value.
pub struct OptionalArrayWorkspaceEditPrecondition {
pub:
	is_set bool
	value  [][]WorkspaceEditPrecondition
}

pub fn make_optional_array_workspace_edit_precondition(value []WorkspaceEditPrecondition) OptionalArrayWorkspaceEditPrecondition {
	return OptionalArrayWorkspaceEditPrecondition{ is_set: true, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct AgentBaseTextView {
pub:
	is_null bool = true
	value   []AgentBaseTextViewValue
}

pub fn make_agent_base_text_view(value AgentBaseTextViewValue) AgentBaseTextView {
	return AgentBaseTextView{ is_null: false, value: [value] }
}

pub enum AgentBaseTextViewValue {
	since_start
	group
	last_turn
}

// Null or one owned payload; a set box contains exactly one value.
pub struct AgentChangesView2 {
pub:
	is_null bool = true
	value   []AgentChangesViewValue
}

pub fn make_agent_changes_view2(value AgentChangesViewValue) AgentChangesView2 {
	return AgentChangesView2{ is_null: false, value: [value] }
}

pub enum AgentChangesViewValue {
	since_start
	group
	last_turn
}

pub struct AgentRollbackResultValue {
pub:
	text   string
	files  []IpcPath
	images []AgentImage
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableAgentRollbackResultValue {
pub:
	is_null bool = true
	value   []AgentRollbackResultValue
}

pub fn make_nullable_agent_rollback_result_value(value AgentRollbackResultValue) NullableAgentRollbackResultValue {
	return NullableAgentRollbackResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct AgentRollbackChangesView {
pub:
	is_null bool = true
	value   []AgentRollbackChangesViewValue
}

pub fn make_agent_rollback_changes_view(value AgentRollbackChangesViewValue) AgentRollbackChangesView {
	return AgentRollbackChangesView{ is_null: false, value: [value] }
}

pub enum AgentRollbackChangesViewValue {
	since_start
	group
	last_turn
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMapString {
pub:
	is_null bool = true
	value   []map[string]string
}

pub fn make_nullable_map_string(value map[string]string) NullableMapString {
	return NullableMapString{ is_null: false, value: [value] }
}

pub struct CachesScheduleInvalidationOptionsValue {
pub:
	// /**  Local History of every project. */
	local_history OptionalBool
	// /**  Language server workspaces (jdtls `-data`, …): servers re-import the project. */
	language_servers OptionalBool
	// /**  Build tool sync results (Maven / Gradle) and other per-project caches. */
	build_caches OptionalBool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableCachesScheduleInvalidationOptionsValue {
pub:
	is_null bool = true
	value   []CachesScheduleInvalidationOptionsValue
}

pub fn make_nullable_caches_schedule_invalidation_options_value(value CachesScheduleInvalidationOptionsValue) NullableCachesScheduleInvalidationOptionsValue {
	return NullableCachesScheduleInvalidationOptionsValue{ is_null: false, value: [value] }
}

pub struct DbSavedCatalogResultValue {
pub:
	databases OptionalArrayDbCatalogDatabase
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDbSavedCatalogResultValue {
pub:
	is_null bool = true
	value   []DbSavedCatalogResultValue
}

pub fn make_nullable_db_saved_catalog_result_value(value DbSavedCatalogResultValue) NullableDbSavedCatalogResultValue {
	return NullableDbSavedCatalogResultValue{ is_null: false, value: [value] }
}

pub struct DebugHeapPathResultValue {
pub:
	steps []HeapPathStep
	// /**  Steps left out between `steps[omitted_after - 1]` and `steps[omitted_after]`; 0 for none. */
	omitted       f64
	omitted_after f64
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDebugHeapPathResultValue {
pub:
	is_null bool = true
	value   []DebugHeapPathResultValue
}

pub fn make_nullable_debug_heap_path_result_value(value DebugHeapPathResultValue) NullableDebugHeapPathResultValue {
	return NullableDebugHeapPathResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct DebugStreamTraceAbortResult {
pub:
	is_null bool = true
	value   []DebugStreamTraceAbortResultValue
}

pub fn make_debug_stream_trace_abort_result(value DebugStreamTraceAbortResultValue) DebugStreamTraceAbortResult {
	return DebugStreamTraceAbortResult{ is_null: false, value: [value] }
}

pub type DebugStreamTraceAbortResultValue = DebugStreamTraceAbortResultValueInterrupted
	| DebugStreamTraceAbortResultValueStopped
	| DebugStreamTraceAbortResultValueStuck
	| DebugStreamTraceAbortResultValueCancelled
	| DebugStreamTraceAbortResultValueFinished

pub struct DebugStreamTraceAbortResultValueInterrupted {
pub:
	kind AbortStateInterruptedKind
}

pub struct DebugStreamTraceAbortResultValueStopped {
pub:
	kind AbortStateStoppedKind
}

pub struct DebugStreamTraceAbortResultValueStuck {
pub:
	kind    AbortStateStuckKind
	holders []DebugStreamTraceAbortResultValueStuckHoldersItem
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct DebugStreamTraceAbortResultValueStuckHoldersItem {
pub:
	item0 f64
	item1 string
}

pub struct DebugStreamTraceAbortResultValueCancelled {
pub:
	kind AbortStateCancelledKind
}

pub struct DebugStreamTraceAbortResultValueFinished {
pub:
	kind AbortStateFinishedKind
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDebugStreamTraceAbortResultValue {
pub:
	is_null bool = true
	value   []DebugStreamTraceAbortResultValue
}

pub fn make_nullable_debug_stream_trace_abort_result_value(value DebugStreamTraceAbortResultValue) NullableDebugStreamTraceAbortResultValue {
	return NullableDebugStreamTraceAbortResultValue{ is_null: false, value: [value] }
}

pub struct DeployInfoResultValue {
pub:
	server      string
	remote_path string
	web_url     NullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDeployInfoResultValue {
pub:
	is_null bool = true
	value   []DeployInfoResultValue
}

pub fn make_nullable_deploy_info_result_value(value DeployInfoResultValue) NullableDeployInfoResultValue {
	return NullableDeployInfoResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayOutlineItem {
pub:
	is_null bool = true
	value   [][]OutlineItem
}

pub fn make_nullable_array_outline_item(value []OutlineItem) NullableArrayOutlineItem {
	return NullableArrayOutlineItem{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayIosSimulator {
pub:
	is_null bool = true
	value   [][]IosSimulator
}

pub fn make_nullable_array_ios_simulator(value []IosSimulator) NullableArrayIosSimulator {
	return NullableArrayIosSimulator{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct LspEditArgumentValue {
pub:
	is_null bool = true
	value   []LspEditArgumentValueValue
}

pub fn make_lsp_edit_argument_value(value LspEditArgumentValueValue) LspEditArgumentValue {
	return LspEditArgumentValue{ is_null: false, value: [value] }
}

pub type LspEditArgumentValueValue = bool | f64 | string

pub struct LspEditableArgumentsResultValue {
pub:
	// /**  The widget's (or callee's) name. */
	name          NullableString
	documentation NullableString
	arguments     []EditableArgument
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspEditableArgumentsResultValue {
pub:
	is_null bool = true
	value   []LspEditableArgumentsResultValue
}

pub fn make_nullable_lsp_editable_arguments_result_value(value LspEditableArgumentsResultValue) NullableLspEditableArgumentsResultValue {
	return NullableLspEditableArgumentsResultValue{ is_null: false, value: [value] }
}

pub struct LspExceptionClassAtResultValue {
pub:
	// /**  The binary name (`app.Outer$Failure`), as exception breakpoints take it. */
	qualified_name string
	// /**  The simple name (`Failure`). */
	display_name string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspExceptionClassAtResultValue {
pub:
	is_null bool = true
	value   []LspExceptionClassAtResultValue
}

pub fn make_nullable_lsp_exception_class_at_result_value(value LspExceptionClassAtResultValue) NullableLspExceptionClassAtResultValue {
	return NullableLspExceptionClassAtResultValue{ is_null: false, value: [value] }
}

pub struct LspFormatRangeValue {
pub:
	start Pos
	end   Pos
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspFormatRangeValue {
pub:
	is_null bool = true
	value   []LspFormatRangeValue
}

pub fn make_nullable_lsp_format_range_value(value LspFormatRangeValue) NullableLspFormatRangeValue {
	return NullableLspFormatRangeValue{ is_null: false, value: [value] }
}

pub struct LspHoverResultValue {
pub:
	contents Markup
	range    NullableRange
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspHoverResultValue {
pub:
	is_null bool = true
	value   []LspHoverResultValue
}

pub fn make_nullable_lsp_hover_result_value(value LspHoverResultValue) NullableLspHoverResultValue {
	return NullableLspHoverResultValue{ is_null: false, value: [value] }
}

pub struct LspLibrarySourcesResultValue {
pub:
	// /**
	// 	 *  File path; for virtual targets the URI itself (equal to `uri`), which
	// 	 *  the UI opens as a read-only virtual document.
	// 	 */
	path  IpcPath
	range Range
	// /**  Set for non-`file:` targets, e.g. `jdt://contents/…`. */
	uri OptionalNullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspLibrarySourcesResultValue {
pub:
	is_null bool = true
	value   []LspLibrarySourcesResultValue
}

pub fn make_nullable_lsp_library_sources_result_value(value LspLibrarySourcesResultValue) NullableLspLibrarySourcesResultValue {
	return NullableLspLibrarySourcesResultValue{ is_null: false, value: [value] }
}

pub struct LspPrepareRenameResultValue {
pub:
	start Pos
	end   Pos
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspPrepareRenameResultValue {
pub:
	is_null bool = true
	value   []LspPrepareRenameResultValue
}

pub fn make_nullable_lsp_prepare_rename_result_value(value LspPrepareRenameResultValue) NullableLspPrepareRenameResultValue {
	return NullableLspPrepareRenameResultValue{ is_null: false, value: [value] }
}

pub struct LspPrepareTypeHierarchyResultValue {
pub:
	name   string
	kind   SymbolKind
	detail NullableString
	// /**  File path, or the URI of a virtual document (see `uri`). */
	path IpcPath
	// /**  Set for non-`file:` items (library classes). */
	uri             OptionalNullableString
	range           Range
	selection_range Range
	// /**  Call sites, for call hierarchy. */
	from_ranges []Range
	// /**
	// 	 *  The file of `from_ranges` when it is not the item's own: for an outgoing call, the
	// 	 *  file of the prepared item that makes it (a path, or the URI of a virtual document).
	// 	 */
	from_path OptionalNullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspPrepareTypeHierarchyResultValue {
pub:
	is_null bool = true
	value   []LspPrepareTypeHierarchyResultValue
}

pub fn make_nullable_lsp_prepare_type_hierarchy_result_value(value LspPrepareTypeHierarchyResultValue) NullableLspPrepareTypeHierarchyResultValue {
	return NullableLspPrepareTypeHierarchyResultValue{ is_null: false, value: [value] }
}

pub struct LspResolveCommandResultValue {
pub:
	command      Command
	form_fields  []FormField
	form_answers []FormAnswer
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspResolveCommandResultValue {
pub:
	is_null bool = true
	value   []LspResolveCommandResultValue
}

pub fn make_nullable_lsp_resolve_command_result_value(value LspResolveCommandResultValue) NullableLspResolveCommandResultValue {
	return NullableLspResolveCommandResultValue{ is_null: false, value: [value] }
}

pub struct LspSemanticTokensResultValue {
pub:
	// /**  Flattened `[line, col, len, typeIdx, modifierBits]` quintuples (absolute). */
	data            []f64
	token_types     []string
	token_modifiers []string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspSemanticTokensResultValue {
pub:
	is_null bool = true
	value   []LspSemanticTokensResultValue
}

pub fn make_nullable_lsp_semantic_tokens_result_value(value LspSemanticTokensResultValue) NullableLspSemanticTokensResultValue {
	return NullableLspSemanticTokensResultValue{ is_null: false, value: [value] }
}

pub struct LspSignatureHelpResultValue {
pub:
	signatures       []Signature
	active_signature f64
	active_parameter f64
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableLspSignatureHelpResultValue {
pub:
	is_null bool = true
	value   []LspSignatureHelpResultValue
}

pub fn make_nullable_lsp_signature_help_result_value(value LspSignatureHelpResultValue) NullableLspSignatureHelpResultValue {
	return NullableLspSignatureHelpResultValue{ is_null: false, value: [value] }
}

pub struct MavenDependencyCompletionResultValue {
pub:
	// /**  UTF-16 offset where the completed text starts: the value's first character. */
	from f64
	// /**
	// 	 *  UTF-16 offset where the replaced value ends: past the caret when the caret
	// 	 *  sits inside an existing value, which is then replaced whole.
	// 	 */
	to f64
	// /**  Which coordinate element the caret is in. */
	kind PomCompletionKind
	// /**  The suggestions, local repository first. */
	options []PomCompletionOption
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMavenDependencyCompletionResultValue {
pub:
	is_null bool = true
	value   []MavenDependencyCompletionResultValue
}

pub fn make_nullable_maven_dependency_completion_result_value(value MavenDependencyCompletionResultValue) NullableMavenDependencyCompletionResultValue {
	return NullableMavenDependencyCompletionResultValue{ is_null: false, value: [value] }
}

pub struct MavenGotoDeclarationResultValue {
pub:
	// /**
	// 	 *  Absolute path of the file with the declaration: the POM itself, or a parent
	// 	 *  POM of the local repository when the definition is inherited from one.
	// 	 */
	path  string
	range Range
	// /**  What was found. */
	kind PomGotoKind
	// /**  The declaration as named for the user (`example.version`, `com.example:example-lib`). */
	label string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMavenGotoDeclarationResultValue {
pub:
	is_null bool = true
	value   []MavenGotoDeclarationResultValue
}

pub fn make_nullable_maven_goto_declaration_result_value(value MavenGotoDeclarationResultValue) NullableMavenGotoDeclarationResultValue {
	return NullableMavenGotoDeclarationResultValue{ is_null: false, value: [value] }
}

pub struct McpSetFocusedEditorEditorValue {
pub:
	path IpcPath
	// /**  Zero-based lines and UTF-16 columns, end exclusive. */
	selection     Range
	selected_text string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableMcpSetFocusedEditorEditorValue {
pub:
	is_null bool = true
	value   []McpSetFocusedEditorEditorValue
}

pub fn make_nullable_mcp_set_focused_editor_editor_value(value McpSetFocusedEditorEditorValue) NullableMcpSetFocusedEditorEditorValue {
	return NullableMcpSetFocusedEditorEditorValue{ is_null: false, value: [value] }
}

pub struct NavPytestFixtureTargetResultValue {
pub:
	name string
	// /**
	// 	 *  The name at the position: a definition, a place asking for the fixture, or a read of
	// 	 *  such a parameter in a function body.
	// 	 */
	range      Range
	definition Location
	// /**  Defined in the project (not by a plugin or pytest): it may be renamed. */
	in_project bool
	// /**  Named by its function (no `name=`): Python code may refer to the function too. */
	function_name bool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableNavPytestFixtureTargetResultValue {
pub:
	is_null bool = true
	value   []NavPytestFixtureTargetResultValue
}

pub fn make_nullable_nav_pytest_fixture_target_result_value(value NavPytestFixtureTargetResultValue) NullableNavPytestFixtureTargetResultValue {
	return NullableNavPytestFixtureTargetResultValue{ is_null: false, value: [value] }
}

pub struct NavPytestFixtureUsagesResultValue {
pub:
	name       string
	definition Location
	// /**  Every place that gets this fixture: parameters, `usefixtures` and `getfixturevalue` strings. */
	usages []Location
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableNavPytestFixtureUsagesResultValue {
pub:
	is_null bool = true
	value   []NavPytestFixtureUsagesResultValue
}

pub fn make_nullable_nav_pytest_fixture_usages_result_value(value NavPytestFixtureUsagesResultValue) NullableNavPytestFixtureUsagesResultValue {
	return NullableNavPytestFixtureUsagesResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayNotebookVariable {
pub:
	is_null bool = true
	value   [][]NotebookVariable
}

pub fn make_nullable_array_notebook_variable(value []NotebookVariable) NullableArrayNotebookVariable {
	return NullableArrayNotebookVariable{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct PluginAssetsResultItem {
pub:
	item0 string
	item1 string
}

pub struct PluginNavigationGotoResultValue {
pub:
	range   Range
	targets []Location
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginNavigationGotoResultValue {
pub:
	is_null bool = true
	value   []PluginNavigationGotoResultValue
}

pub fn make_nullable_plugin_navigation_goto_result_value(value PluginNavigationGotoResultValue) NullablePluginNavigationGotoResultValue {
	return NullablePluginNavigationGotoResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayPluginTestEvent {
pub:
	is_null bool = true
	value   [][]PluginTestEvent
}

pub fn make_nullable_array_plugin_test_event(value []PluginTestEvent) NullableArrayPluginTestEvent {
	return NullableArrayPluginTestEvent{ is_null: false, value: [value] }
}

pub struct PluginPostEventsEditorValue {
pub:
	path       string
	language   string
	selections []Range
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginPostEventsEditorValue {
pub:
	is_null bool = true
	value   []PluginPostEventsEditorValue
}

pub fn make_nullable_plugin_post_events_editor_value(value PluginPostEventsEditorValue) NullablePluginPostEventsEditorValue {
	return NullablePluginPostEventsEditorValue{ is_null: false, value: [value] }
}

pub struct PluginRunCommandEditorValue {
pub:
	path       string
	language   string
	selections []Range
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginRunCommandEditorValue {
pub:
	is_null bool = true
	value   []PluginRunCommandEditorValue
}

pub fn make_nullable_plugin_run_command_editor_value(value PluginRunCommandEditorValue) NullablePluginRunCommandEditorValue {
	return NullablePluginRunCommandEditorValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct PluginRunCommandSettingsScope {
pub:
	is_null bool = true
	value   []PluginRunCommandSettingsScopeValue
}

pub fn make_plugin_run_command_settings_scope(value PluginRunCommandSettingsScopeValue) PluginRunCommandSettingsScope {
	return PluginRunCommandSettingsScope{ is_null: false, value: [value] }
}

pub enum PluginRunCommandSettingsScopeValue {
	global
	project
}

pub struct PluginSetActiveFileEditorValue {
pub:
	path       string
	language   string
	selections []Range
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginSetActiveFileEditorValue {
pub:
	is_null bool = true
	value   []PluginSetActiveFileEditorValue
}

pub fn make_nullable_plugin_set_active_file_editor_value(value PluginSetActiveFileEditorValue) NullablePluginSetActiveFileEditorValue {
	return NullablePluginSetActiveFileEditorValue{ is_null: false, value: [value] }
}

pub struct PluginSetThemeResultValue {
pub:
	plugin_id string
	theme     ThemeDef
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginSetThemeResultValue {
pub:
	is_null bool = true
	value   []PluginSetThemeResultValue
}

pub fn make_nullable_plugin_set_theme_result_value(value PluginSetThemeResultValue) NullablePluginSetThemeResultValue {
	return NullablePluginSetThemeResultValue{ is_null: false, value: [value] }
}

pub struct PluginViewEventEditorValue {
pub:
	path       string
	language   string
	selections []Range
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginViewEventEditorValue {
pub:
	is_null bool = true
	value   []PluginViewEventEditorValue
}

pub fn make_nullable_plugin_view_event_editor_value(value PluginViewEventEditorValue) NullablePluginViewEventEditorValue {
	return NullablePluginViewEventEditorValue{ is_null: false, value: [value] }
}

pub struct PluginViewRenderViewportValue {
pub:
	first_row f64
	rows      f64
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginViewRenderViewportValue {
pub:
	is_null bool = true
	value   []PluginViewRenderViewportValue
}

pub fn make_nullable_plugin_view_render_viewport_value(value PluginViewRenderViewportValue) NullablePluginViewRenderViewportValue {
	return NullablePluginViewRenderViewportValue{ is_null: false, value: [value] }
}

pub struct PluginViewRenderEditorValue {
pub:
	path       string
	language   string
	selections []Range
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePluginViewRenderEditorValue {
pub:
	is_null bool = true
	value   []PluginViewRenderEditorValue
}

pub fn make_nullable_plugin_view_render_editor_value(value PluginViewRenderEditorValue) NullablePluginViewRenderEditorValue {
	return NullablePluginViewRenderEditorValue{ is_null: false, value: [value] }
}

pub struct ProjectCurrentResultValue {
pub:
	trusted      bool
	root         IpcPath
	name         string
	display_name string
	is_git       bool
	settings     SettingsSerialize
	workspace    OptionalNullableWorkspaceSerialize
	unity        OptionalNullableUnityProjectInfo
	unreal       OptionalNullableUnrealProjectInfo
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableProjectCurrentResultValue {
pub:
	is_null bool = true
	value   []ProjectCurrentResultValue
}

pub fn make_nullable_project_current_result_value(value ProjectCurrentResultValue) NullableProjectCurrentResultValue {
	return NullableProjectCurrentResultValue{ is_null: false, value: [value] }
}

pub struct PypiPackageResultValue {
pub:
	// /**  The name as PyPI spells it. */
	name    string
	summary string
	// /**  The newest release that is not a pre-release; empty when every release is yanked. */
	latest string
	// /**  Releases with files to install, most recently uploaded first; yanked ones left out. */
	versions []string
	// /**  The project's long description (usually its README). */
	description string
	// /**  Whether `description` is Markdown; otherwise reStructuredText or plain text. */
	markdown bool
	// /**  The project's web links (Homepage, Documentation, Source, …); `http(s)` only. */
	links []PypiLink
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePypiPackageResultValue {
pub:
	is_null bool = true
	value   []PypiPackageResultValue
}

pub fn make_nullable_pypi_package_result_value(value PypiPackageResultValue) NullablePypiPackageResultValue {
	return NullablePypiPackageResultValue{ is_null: false, value: [value] }
}

pub struct PythonRequirementsResultValue {
pub:
	// /**  The interpreter checked, which installs go to. */
	python      IpcPath
	unsatisfied []UnsatisfiedRequirement
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullablePythonRequirementsResultValue {
pub:
	is_null bool = true
	value   []PythonRequirementsResultValue
}

pub fn make_nullable_python_requirements_result_value(value PythonRequirementsResultValue) NullablePythonRequirementsResultValue {
	return NullablePythonRequirementsResultValue{ is_null: false, value: [value] }
}

pub struct RemoteCurrentResultValue {
pub:
	target RemoteTarget
	root   string
	host   string
	// /**  `linux`, `macos` or `windows`: the OS the project's commands run on. */
	os          string
	commands    []string
	idle_policy OptionalNullableRemoteIdlePolicy
	taken_over  OptionalBool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRemoteCurrentResultValue {
pub:
	is_null bool = true
	value   []RemoteCurrentResultValue
}

pub fn make_nullable_remote_current_result_value(value RemoteCurrentResultValue) NullableRemoteCurrentResultValue {
	return NullableRemoteCurrentResultValue{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct RemoteOfResultValue {
pub:
	item0 FsConnection
	item1 string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRemoteOfResultValue {
pub:
	is_null bool = true
	value   []RemoteOfResultValue
}

pub fn make_nullable_remote_of_result_value(value RemoteOfResultValue) NullableRemoteOfResultValue {
	return NullableRemoteOfResultValue{ is_null: false, value: [value] }
}

pub struct RunTomcatBuildResultValue {
pub:
	// /**  Stable id, e.g. `npm:dev`, `cargo:run:app`, or a uuid for user-defined. */
	id   string
	name string
	// /**  `npm` | `cargo` | `gradle` | `maven` | `go` | `python` | `pytest` | `make` | `shell` … */
	kind    string
	command string
	args    []string
	cwd     NullableString
	env     map[string]string
	// /**  Detected configs are regenerated; user configs persist in `.openidea/run.toml`. */
	detected bool
	// /**  Test runner configs render results in the test tree. */
	is_test bool
	// /**  DAP adapter that can debug this config, if any. */
	debug_adapter NullableString
	// /**  "Allow multiple instances": Run on a running config starts another one instead of restarting it. */
	allow_parallel OptionalBool
	// /**
	// 	 *  Owning module, independent of the working directory; also supplies a JVM application's classpath.
	// 	 *  Empty means the project root.
	// 	 */
	field_module OptionalNullableString
	// /**  Values of the configuration type's own form fields (the command line derives from them). */
	params OptionalMapString
	// /**  Folder in the Run/Debug Configurations tree. */
	folder OptionalNullableString
	// /**  Stored in the workspace (`.openidea/run.local.toml`, not shared) instead of `run.toml`. */
	local OptionalBool
	// /**  Off: the process gets only the configured variables. */
	include_system_env OptionalBool
	// /**  `.env` files (relative to the project root) loaded before `env`, in order. */
	env_files OptionalArrayString
	// /**  "Redirect input from": the process reads this file as stdin. */
	stdin_file OptionalNullableString
	// /**  "Save console output to file" (overwritten on each run). */
	output_file   OptionalNullableString
	before_launch OptionalArrayBeforeLaunchTask
	// /**  Before launch build for JVM launches; unset keeps the project's default (incremental). */
	build_policy OptionalNullableBuildPolicy
	// /**  Compound configurations: ids of the configurations started together. */
	compound       OptionalArrayString
	show_on_stdout OptionalBool
	show_on_stderr OptionalBool
	// /**  Overrides Settings › Run › "Show the Run tool window when a process starts". */
	open_tool_window  OptionalNullableBool
	focus_tool_window OptionalBool
	// /**
	// 	 *  "Emulate terminal in output console": the process runs on a pseudo-terminal
	// 	 *  (colours, line editing, full-screen programs); the console renders it as a terminal.
	// 	 */
	emulate_terminal OptionalBool
	// /**
	// 	 *  Shell command line run on Stop before the process is signalled (e.g. `docker stop <name>`),
	// 	 *  with the run's working directory and environment.
	// 	 */
	stop_command OptionalNullableString
	// /**  Settings › Run Targets id the process runs on (over SSH); `None` = this machine. */
	target OptionalNullableString
	// /**
	// 	 *  The test framework a test configuration runs when detection recognised one that the
	// 	 *  command line doesn't name (a `package.json` script running `playwright test`): picks the
	// 	 *  test output parser and how a single test is selected.
	// 	 */
	test_runner OptionalNullableString
	// /**  Jest / Vitest "Watch for changes": the run stays alive and reruns the tests after each edit. */
	watch OptionalBool
	// /**
	// 	 *  The plugin executor a launch goes through ("Run with <title>"): the plugin's id. Set
	// 	 *  on the launched copy, not saved; the plugin's executor-bound Java agent loads only then.
	// 	 */
	executor OptionalNullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableRunTomcatBuildResultValue {
pub:
	is_null bool = true
	value   []RunTomcatBuildResultValue
}

pub fn make_nullable_run_tomcat_build_result_value(value RunTomcatBuildResultValue) NullableRunTomcatBuildResultValue {
	return NullableRunTomcatBuildResultValue{ is_null: false, value: [value] }
}

pub struct SdkContainerPythonResultValue {
pub:
	// /**  The run target's id. */
	target string
	// /**  Its name; empty when no run target has the id. */
	name string
	// /**  The Python version of the snapshot in use; `None`: no snapshot yet. */
	version NullableString
	// /**  The image the snapshot was copied from. */
	image NullableString
	// /**  The copied library folders on this machine. */
	folders []IpcPath
	// /**  Packages of the snapshot (read-only). */
	packages []PythonPackage
	// /**  A snapshot is being taken. */
	updating bool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSdkContainerPythonResultValue {
pub:
	is_null bool = true
	value   []SdkContainerPythonResultValue
}

pub fn make_nullable_sdk_container_python_result_value(value SdkContainerPythonResultValue) NullableSdkContainerPythonResultValue {
	return NullableSdkContainerPythonResultValue{ is_null: false, value: [value] }
}

pub struct SdkContainerPythonRefreshResultValue {
pub:
	// /**  The run target's id. */
	target string
	// /**  Its name; empty when no run target has the id. */
	name string
	// /**  The Python version of the snapshot in use; `None`: no snapshot yet. */
	version NullableString
	// /**  The image the snapshot was copied from. */
	image NullableString
	// /**  The copied library folders on this machine. */
	folders []IpcPath
	// /**  Packages of the snapshot (read-only). */
	packages []PythonPackage
	// /**  A snapshot is being taken. */
	updating bool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSdkContainerPythonRefreshResultValue {
pub:
	is_null bool = true
	value   []SdkContainerPythonRefreshResultValue
}

pub fn make_nullable_sdk_container_python_refresh_result_value(value SdkContainerPythonRefreshResultValue) NullableSdkContainerPythonRefreshResultValue {
	return NullableSdkContainerPythonRefreshResultValue{ is_null: false, value: [value] }
}

pub struct SdkFlutterAtResultValue {
pub:
	// /**  SDK root (not part of Flutter's answer). */
	root              OptionalString
	framework_version OptionalString
	channel           OptionalNullableString
	dart_sdk_version  OptionalNullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSdkFlutterAtResultValue {
pub:
	is_null bool = true
	value   []SdkFlutterAtResultValue
}

pub fn make_nullable_sdk_flutter_at_result_value(value SdkFlutterAtResultValue) NullableSdkFlutterAtResultValue {
	return NullableSdkFlutterAtResultValue{ is_null: false, value: [value] }
}

pub struct SdkJdkAtResultValue {
pub:
	// /**
	// 	 *  Executable (`python`, `node`, `pnpm`) or directory (Rust toolchain bin
	// 	 *  dir, GOROOT, TypeScript `lib` dir) that the setting stores.
	// 	 */
	path IpcPath
	// /**  Display name, e.g. `Python 3.12 (.venv)` or `stable-aarch64-apple-darwin`. */
	name    string
	version NullableString
	// /**
	// 	 *  Where it was found: `venv` | `system` | `pyenv` | `conda` | `uv` | `nvm` |
	// 	 *  `rustup` | `bundled` | `workspace` | `path` …
	// 	 */
	source string
	// /**  Environment / toolchain root (virtualenv dir, rustup toolchain dir, GOROOT). */
	home NullableString
	// /**  Rust standard library sources, Go default GOPATH. */
	extra NullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSdkJdkAtResultValue {
pub:
	is_null bool = true
	value   []SdkJdkAtResultValue
}

pub fn make_nullable_sdk_jdk_at_result_value(value SdkJdkAtResultValue) NullableSdkJdkAtResultValue {
	return NullableSdkJdkAtResultValue{ is_null: false, value: [value] }
}

pub struct SdkPhpComposerInstallResultValue {
pub:
	root   IpcPath
	reason ComposerInstall
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSdkPhpComposerInstallResultValue {
pub:
	is_null bool = true
	value   []SdkPhpComposerInstallResultValue
}

pub fn make_nullable_sdk_php_composer_install_result_value(value SdkPhpComposerInstallResultValue) NullableSdkPhpComposerInstallResultValue {
	return NullableSdkPhpComposerInstallResultValue{ is_null: false, value: [value] }
}

pub struct SdkPythonInterpreterResultValue {
pub:
	// /**
	// 	 *  Executable (`python`, `node`, `pnpm`) or directory (Rust toolchain bin
	// 	 *  dir, GOROOT, TypeScript `lib` dir) that the setting stores.
	// 	 */
	path IpcPath
	// /**  Display name, e.g. `Python 3.12 (.venv)` or `stable-aarch64-apple-darwin`. */
	name    string
	version NullableString
	// /**
	// 	 *  Where it was found: `venv` | `system` | `pyenv` | `conda` | `uv` | `nvm` |
	// 	 *  `rustup` | `bundled` | `workspace` | `path` …
	// 	 */
	source string
	// /**  Environment / toolchain root (virtualenv dir, rustup toolchain dir, GOROOT). */
	home NullableString
	// /**  Rust standard library sources, Go default GOPATH. */
	extra NullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSdkPythonInterpreterResultValue {
pub:
	is_null bool = true
	value   []SdkPythonInterpreterResultValue
}

pub fn make_nullable_sdk_python_interpreter_result_value(value SdkPythonInterpreterResultValue) NullableSdkPythonInterpreterResultValue {
	return NullableSdkPythonInterpreterResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableUserPathProblem {
pub:
	is_null bool = true
	value   []UserPathProblem
}

pub fn make_nullable_user_path_problem(value UserPathProblem) NullableUserPathProblem {
	return NullableUserPathProblem{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct SettingsSyncNowMode {
pub:
	is_null bool = true
	value   []SettingsSyncNowModeValue
}

pub fn make_settings_sync_now_mode(value SettingsSyncNowModeValue) SettingsSyncNowMode {
	return SettingsSyncNowMode{ is_null: false, value: [value] }
}

pub enum SettingsSyncNowModeValue {
	merge
	replace_local
	replace_remote
}

pub struct SyntaxNodeAtResultValue {
pub:
	node SyntaxNode
	// /**  Parent first, the root last. */
	ancestors []SyntaxNode
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableSyntaxNodeAtResultValue {
pub:
	is_null bool = true
	value   []SyntaxNodeAtResultValue
}

pub fn make_nullable_syntax_node_at_result_value(value SyntaxNodeAtResultValue) NullableSyntaxNodeAtResultValue {
	return NullableSyntaxNodeAtResultValue{ is_null: false, value: [value] }
}

pub struct VcsAddWorktreeSetupValue {
pub:
	script  string
	request RequestId
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsAddWorktreeSetupValue {
pub:
	is_null bool = true
	value   []VcsAddWorktreeSetupValue
}

pub fn make_nullable_vcs_add_worktree_setup_value(value VcsAddWorktreeSetupValue) NullableVcsAddWorktreeSetupValue {
	return NullableVcsAddWorktreeSetupValue{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct VcsBlockHistoryLines {
pub:
	item0 f64
	item1 f64
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct VcsBlockHistorySummaryLines {
pub:
	item0 f64
	item1 f64
}

pub struct VcsCheckoutOptionsValue {
pub:
	mode OptionalCheckoutMode
	// /**  Required when checking out a remote branch whose local namesake is ahead of it. */
	diverged OptionalNullableDivergedLocal
	// /**  Check the branch out even though another worktree has it checked out. */
	ignore_other_worktrees OptionalBool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsCheckoutOptionsValue {
pub:
	is_null bool = true
	value   []VcsCheckoutOptionsValue
}

pub fn make_nullable_vcs_checkout_options_value(value VcsCheckoutOptionsValue) NullableVcsCheckoutOptionsValue {
	return NullableVcsCheckoutOptionsValue{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct VcsCheckoutAffectedFilesResultItem {
pub:
	item0 IpcPath
	item1 []string
}

pub struct VcsCreateBranchOptionsValue {
pub:
	mode OptionalCheckoutMode
	// /**  Required when checking out a remote branch whose local namesake is ahead of it. */
	diverged OptionalNullableDivergedLocal
	// /**  Check the branch out even though another worktree has it checked out. */
	ignore_other_worktrees OptionalBool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsCreateBranchOptionsValue {
pub:
	is_null bool = true
	value   []VcsCreateBranchOptionsValue
}

pub fn make_nullable_vcs_create_branch_options_value(value VcsCreateBranchOptionsValue) NullableVcsCreateBranchOptionsValue {
	return NullableVcsCreateBranchOptionsValue{ is_null: false, value: [value] }
}

pub struct VcsDefaultPushTargetResultValue {
pub:
	selection    PushSelection
	set_upstream bool
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsDefaultPushTargetResultValue {
pub:
	is_null bool = true
	value   []VcsDefaultPushTargetResultValue
}

pub fn make_nullable_vcs_default_push_target_result_value(value VcsDefaultPushTargetResultValue) NullableVcsDefaultPushTargetResultValue {
	return NullableVcsDefaultPushTargetResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableDiffEntry {
pub:
	is_null bool = true
	value   []DiffEntry
}

pub fn make_nullable_diff_entry(value DiffEntry) NullableDiffEntry {
	return NullableDiffEntry{ is_null: false, value: [value] }
}

// Fixed-length heterogeneous JSON tuple (2 elements).
pub struct VcsMergeAffectedFilesResultItem {
pub:
	item0 IpcPath
	item1 []string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct VcsOperationResult {
pub:
	is_null bool = true
	value   []VcsOperationResultValue
}

pub fn make_vcs_operation_result(value VcsOperationResultValue) VcsOperationResult {
	return VcsOperationResult{ is_null: false, value: [value] }
}

pub type VcsOperationResultValue = RewrittenCommit
	| VcsOperationResultValueVariant2
	| VcsOperationResultValueVariant3

pub struct VcsOperationResultValueVariant2 {
pub:
	rebased HistoryTip
}

pub struct VcsOperationResultValueVariant3 {
pub:
	empty_cherry_picks f64
	action             EmptyCherryPickAction
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsOperationResultValue {
pub:
	is_null bool = true
	value   []VcsOperationResultValue
}

pub fn make_nullable_vcs_operation_result_value(value VcsOperationResultValue) NullableVcsOperationResultValue {
	return NullableVcsOperationResultValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableArrayPatchPathMapping {
pub:
	is_null bool = true
	value   [][]PatchPathMapping
}

pub fn make_nullable_array_patch_path_mapping(value []PatchPathMapping) NullableArrayPatchPathMapping {
	return NullableArrayPatchPathMapping{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct VcsPatchPreviewTarget {
pub:
	is_null bool = true
	value   []VcsPatchPreviewTargetValue
}

pub fn make_vcs_patch_preview_target(value VcsPatchPreviewTargetValue) VcsPatchPreviewTarget {
	return VcsPatchPreviewTarget{ is_null: false, value: [value] }
}

pub enum VcsPatchPreviewTargetValue {
	project
	repository
}

pub struct VcsRebaseEditorReplyReplyValue {
pub:
	text    string
	rewords OptionalMapString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsRebaseEditorReplyReplyValue {
pub:
	is_null bool = true
	value   []VcsRebaseEditorReplyReplyValue
}

pub fn make_nullable_vcs_rebase_editor_reply_reply_value(value VcsRebaseEditorReplyReplyValue) NullableVcsRebaseEditorReplyReplyValue {
	return NullableVcsRebaseEditorReplyReplyValue{ is_null: false, value: [value] }
}

pub struct VcsRebaseWithEditorResultValue {
pub:
	branch NullableString
	commit string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsRebaseWithEditorResultValue {
pub:
	is_null bool = true
	value   []VcsRebaseWithEditorResultValue
}

pub fn make_nullable_vcs_rebase_with_editor_result_value(value VcsRebaseWithEditorResultValue) NullableVcsRebaseWithEditorResultValue {
	return NullableVcsRebaseWithEditorResultValue{ is_null: false, value: [value] }
}

pub struct VcsRebaseWithEditorExpectedRebaseValue {
pub:
	original HistoryTip
	onto     string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsRebaseWithEditorExpectedRebaseValue {
pub:
	is_null bool = true
	value   []VcsRebaseWithEditorExpectedRebaseValue
}

pub fn make_nullable_vcs_rebase_with_editor_expected_rebase_value(value VcsRebaseWithEditorExpectedRebaseValue) NullableVcsRebaseWithEditorExpectedRebaseValue {
	return NullableVcsRebaseWithEditorExpectedRebaseValue{ is_null: false, value: [value] }
}

// Null or one owned payload; a set box contains exactly one value.
pub struct VcsRemoteResult {
pub:
	is_null bool = true
	value   []VcsRemoteResultValue
}

pub fn make_vcs_remote_result(value VcsRemoteResultValue) VcsRemoteResult {
	return VcsRemoteResult{ is_null: false, value: [value] }
}

pub type VcsRemoteResultValue = PushReport | FetchReport

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsRemoteResultValue {
pub:
	is_null bool = true
	value   []VcsRemoteResultValue
}

pub fn make_nullable_vcs_remote_result_value(value VcsRemoteResultValue) NullableVcsRemoteResultValue {
	return NullableVcsRemoteResultValue{ is_null: false, value: [value] }
}

pub struct VcsRestoreHeadCheckoutValue {
pub:
	branch NullableString
	commit string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsRestoreHeadCheckoutValue {
pub:
	is_null bool = true
	value   []VcsRestoreHeadCheckoutValue
}

pub fn make_nullable_vcs_restore_head_checkout_value(value VcsRestoreHeadCheckoutValue) NullableVcsRestoreHeadCheckoutValue {
	return NullableVcsRestoreHeadCheckoutValue{ is_null: false, value: [value] }
}

pub struct VcsReviewApplyCommitResultValue {
pub:
	kind        CommitApplyKind
	checkpoint  string
	message     string
	paths       []IpcPath
	author      OptionalNullableString
	author_date OptionalNullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsReviewApplyCommitResultValue {
pub:
	is_null bool = true
	value   []VcsReviewApplyCommitResultValue
}

pub fn make_nullable_vcs_review_apply_commit_result_value(value VcsReviewApplyCommitResultValue) NullableVcsReviewApplyCommitResultValue {
	return NullableVcsReviewApplyCommitResultValue{ is_null: false, value: [value] }
}

pub struct VcsStagedTextResultValue {
pub:
	text string
	// /**  Identifies the index entry, including its mode, when this text was read. */
	version string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsStagedTextResultValue {
pub:
	is_null bool = true
	value   []VcsStagedTextResultValue
}

pub fn make_nullable_vcs_staged_text_result_value(value VcsStagedTextResultValue) NullableVcsStagedTextResultValue {
	return NullableVcsStagedTextResultValue{ is_null: false, value: [value] }
}

pub struct VcsStagingLineHunksResultValue {
pub:
	index_version string
	hunks         []StagingLineHunk
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsStagingLineHunksResultValue {
pub:
	is_null bool = true
	value   []VcsStagingLineHunksResultValue
}

pub fn make_nullable_vcs_staging_line_hunks_result_value(value VcsStagingLineHunksResultValue) NullableVcsStagingLineHunksResultValue {
	return NullableVcsStagingLineHunksResultValue{ is_null: false, value: [value] }
}

pub struct VcsUndoBranchCreationPreviousHeadValue {
pub:
	branch NullableString
	commit string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableVcsUndoBranchCreationPreviousHeadValue {
pub:
	is_null bool = true
	value   []VcsUndoBranchCreationPreviousHeadValue
}

pub fn make_nullable_vcs_undo_branch_creation_previous_head_value(value VcsUndoBranchCreationPreviousHeadValue) NullableVcsUndoBranchCreationPreviousHeadValue {
	return NullableVcsUndoBranchCreationPreviousHeadValue{ is_null: false, value: [value] }
}

pub struct WebGotoResultValue {
pub:
	reference WebReference
	targets   []Location
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableWebGotoResultValue {
pub:
	is_null bool = true
	value   []WebGotoResultValue
}

pub fn make_nullable_web_goto_result_value(value WebGotoResultValue) NullableWebGotoResultValue {
	return NullableWebGotoResultValue{ is_null: false, value: [value] }
}

pub struct WindowTakeLaunchResultValue {
pub:
	// /**  Project folder to open. */
	project NullableString
	// /**
	// 	 *  Files to open in the editor: in `project` once it is open, else in this
	// 	 *  window's project or (without one) in LightEdit.
	// 	 */
	files []IpcPath
	// /**  Remote project to open (Remote Development). */
	remote NullableRemoteLaunch
	// /**  Settings windows: the page to show. */
	settings_page NullableString
	// /**  Settings windows: edit the global layer only ("Settings for New Projects"). */
	new_projects bool
	// /**  Where to place the caret in some of `files` (`openidea --line 12 --column 5 <file>`). */
	positions []FilePosition
	// /**  Comparison windows: the revisions to compare (boxed: most launches have none). */
	comparison NullableComparisonLaunch
	// /**  Diff windows: the diff to show (boxed: most launches have none). */
	diff_window NullableDiffLaunchSerialize
	// /**  `openidea diff a.txt b.txt`: the two files to open in the diff viewer (boxed: most launches have none). */
	diff NullableDiffFilesLaunch
	// /**  Files requested after the pending diff take focus after it opens. */
	diff_before_files bool
	// /**  Deployment windows: the server and local selection to compare. */
	deployment NullableDeploymentLaunch
	// /**  Editor windows: the file to show (Open in New Window → lightweight aux editor). */
	editor NullableEditorLaunchSerialize
	// /**  Get from VCS windows: the repository URL to fill in. */
	clone_url NullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableWindowTakeLaunchResultValue {
pub:
	is_null bool = true
	value   []WindowTakeLaunchResultValue
}

pub fn make_nullable_window_take_launch_result_value(value WindowTakeLaunchResultValue) NullableWindowTakeLaunchResultValue {
	return NullableWindowTakeLaunchResultValue{ is_null: false, value: [value] }
}

pub struct WslResolveResultValue {
pub:
	target RemoteTarget
	path   string
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableWslResolveResultValue {
pub:
	is_null bool = true
	value   []WslResolveResultValue
}

pub fn make_nullable_wsl_resolve_result_value(value WslResolveResultValue) NullableWslResolveResultValue {
	return NullableWslResolveResultValue{ is_null: false, value: [value] }
}

pub struct XcodeBspSetupResultValue {
pub:
	// /**  The `.xcworkspace` (preferred) or `.xcodeproj` the config is generated for. */
	container string
	// /**  The generator found on `PATH`; `None`: neither is installed. */
	tool NullableString
}

// Null or one owned payload; a set box contains exactly one value.
pub struct NullableXcodeBspSetupResultValue {
pub:
	is_null bool = true
	value   []XcodeBspSetupResultValue
}

pub fn make_nullable_xcode_bsp_setup_result_value(value XcodeBspSetupResultValue) NullableXcodeBspSetupResultValue {
	return NullableXcodeBspSetupResultValue{ is_null: false, value: [value] }
}
