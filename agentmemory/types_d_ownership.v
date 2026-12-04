module agentmemory

// Typed native counterparts of imported ide-agent protocol records.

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

pub enum McpScope {
	user
	workspace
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

pub struct MemoryPolicy implements IClone {
pub mut:
	user              AgentMemorySettings
	workspace         AgentMemorySettings
	workspace_trusted bool = true
	workspace_roots   []string
}

pub struct Delivery implements IClone {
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
