module projecthost

import maven
import sdkapply
import sync.arc
import time

pub const history_batch_limit = 500
const navigation_ttl = time.second
const navigation_capacity = 256

pub enum RootKind {
	source
	test
	resources
	test_resources
	excluded
}

pub struct SourceFolder implements IClone {
pub:
	path string
	kind RootKind
	// Zero or one owned item preserves None versus Some("") without borrowed option temporaries.
	detected_from []string
}

pub struct ProjectRoots implements IClone {
pub:
	roots []SourceFolder
}

pub struct GradleSettings implements IClone {
pub:
	explicit_links  bool
	linked_projects []string
}

// The settings fields read by the selected source. The settings-file engine is an
// imported dependency; adapters provide the effective per-project snapshot.
pub struct Settings implements IClone {
pub:
	sdk                   sdkapply.Settings
	inspections           sdkapply.InspectionSettings
	file_excludes         []string
	ignored_names         []string
	exclude_file_patterns []string
	excluded              []string
	marked_roots          []SourceFolder
	content_roots         []string
	dependencies          []string
	member_dependencies   map[string][]string
	local_history_days    u32  = 5
	local_history_max_mb  u32  = 1000
	git_enabled           bool = true
	git_executable        string
	git_cli_status        bool
	git_shelve            bool
	git_staging_area      bool
	vcs_excluded          []string
	vcs_added             []string
	maven                 maven.MavenSettings
	gradle                GradleSettings
	file_types            map[string]string
	jdtls_shared          bool
	python_container      bool
	jdtls_jdk             string
	new_task_approvals    string
	network_retry_window  u64
	resume_interrupted    bool
	agent_security        string
	global_skill_policy   string
	project_skill_policy  string
	global_memory_policy  string
	project_memory_policy string
}

pub struct Workspace implements IClone {
pub:
	present   bool
	container bool
	projects  []string
}

pub type MemberExcludes = map[string][]string
pub type NavigationRootsCache = map[string]NavigationEntry

pub struct NavigationEntry implements IClone {
pub:
	at    i64
	roots []string
}

pub struct IndexRoots implements IClone {
pub:
	include_root bool = true
	folders      []string
	excludes     map[string][]string
}

pub struct Retention {
pub:
	working_days u32
	max_bytes    u64
}

pub struct ReportedRoot implements IClone {
pub:
	directory string
	kind      RootKind
	project   string
}

pub struct Repo implements IClone {
pub mut:
	root              string
	execution_allowed bool
	git_executable    []string
	ignored_names     []string
	cli_status        bool
	automatic_shelf   []string
	shelf_root        []string
}

pub struct DocumentInfo implements IClone {
pub:
	id       u64
	path     string
	uri      []string
	language string
	version  u32
	text     string
	encoding string = 'UTF-8'
	large    bool
	dirty    bool
	untitled bool
}

pub struct ByteEdit implements IClone {
pub:
	start u64
	end   u64
	text  string
}

pub struct AppliedChange implements IClone {
pub:
	start_line   u32
	start_column u32
	end_line     u32
	end_column   u32
	text         string
}

pub struct NotebookCell implements IClone {
pub:
	id        string
	cell_type string
	source    string
}

pub struct FsBatch implements IClone {
pub:
	created       []string
	modified      []string
	removed       []string
	ignored       []string
	ignore_rules  []string
	vcs           []string
	excluded_dirs []string
}

pub struct CandidateQuery implements IClone {
pub:
	root      string
	word      string
	languages []string
	skip      []string
	limit     int
}

pub struct CandidateFiles implements IClone {
pub:
	files     []string
	limit_hit bool
}

pub struct TextEncoding implements IClone {
pub:
	charset         string
	native_to_ascii bool
}

pub struct ImportSelection implements IClone {
pub:
	excluded       []string
	explicit_files bool
	build_files    []string
}

pub struct Watcher implements IClone {
pub:
	id       u64
	root     string
	excludes []string
	flat     bool
	// Native external engines own their actual watch handles, keyed by id.
	polling_reason   []string
	unwatched_reason []string
}

pub enum EventKind {
	notify
	vcs_changed
	roots_changed
	index_state
	db_sources_changed
	direnv
}

pub enum Level {
	debug
	warning
	error
}

pub struct Event implements IClone {
pub:
	kind     EventKind
	window   string
	root     string
	level    Level
	title    string
	body     []string
	indexing bool
	files    u64
	symbols  u64
}

pub struct TransferError implements IClone {
pub:
	path    string
	message string
}

pub struct TransferReport implements IClone {
pub:
	applicable bool
	errors     []TransferError
}

pub type ServerConfiguration = sdkapply.LanguageServerConfig

pub enum ServerStep {
	launch_overrides
	configure_server
	json_schemas
	ts_code_style
	vue_resolution
	path_aliases
	css_modules
	tsconfig_plugins
	container_python
	python_extra_paths
	jdtls_skip_wrappers
	maven_profiles
	maven_offline
	cap_java_home
	formatter
	java_source_paths
	project_structure
	java_compiler
	configure_jdtls
	gradle_runtime
	gradle_classpath
	maven_sources
	jdtls_launch_directly
	protocol_overrides
	intelephense_storage
	maven_import
	gradle_import
	own_temp
	mark_jdtls_used
	prepare_java
}

pub struct ServerContext implements IClone {
pub mut:
	root           string
	server_root    string
	window_root    string
	data_dir       string
	cache_dir      string
	settings       Settings
	paths          []string
	imports        ImportSelection
	flag           bool
	bundles        []string
	jdks           []sdkapply.Jdk
	module_jdk     []sdkapply.Jdk
	server_jdk     []sdkapply.Jdk
	min_java       u32
	lombok         []string
	language_level []string
}

pub struct LombokSelection implements IClone {
pub:
	jar     []string
	problem []string
}

// Imported engines expose explicit operations. Requests contain owned snapshots;
// callbacks borrow them for the call and clone anything retained asynchronously.
pub enum EngineOp {
	claim_background
	release_background
	close_detached
	wait_detached
	environment_opened
	direnv_opened
	forget_gradle
	load_history
	history_retention
	open_index
	unindexed_index
	configure_file_defaults
	configure_file_types
	create_lsp
	configure_injections
	execution_allowed
	lsp_content_roots
	lsp_import_roots
	register_observers
	create_kotlin
	create_phpstan
	create_tsc
	metadata_set_repos
	history_record_file
	history_removed
	history_label
	history_record_event
	history_original
	history_record
	index_ignore_rules
	index_update
	kotlin_files
	phpstan_removed
	lsp_project_files
	lsp_watched_files
	lsp_reconfigure
	disk_changed
	plugin_invalidate
	plugin_files
	framework_redetect
	environment_loading
	direnv_reload_offer
	framework_marker
	affects_roots
	index_set_scope
	language_changed
	create_services
	create_notebooks
	create_diagnostics
	maintain_agent_registry
	prewarm_java
	start_kotlin
	start_phpstan
	apply_tsc
	post_start
	apply_github_auth
	ensure_container_python
	restore_untitled
	bind_project_hooks
	reconcile_db_sources
	document_apply_edit
	lsp_did_open
	lsp_did_open_virtual
	lsp_did_change
	lsp_did_save
	lsp_did_close
	lsp_notebook_sync
	lsp_notebook_close
	syntax_open
	syntax_edit
	syntax_close
	sync_after_disk_change
	repo_status
	repo_file_bytes
	load_file
	detect_encoding
	native_to_ascii
	search_candidates
	tool_command
	release_project
	session_mcp_servers
	mcp_executable
}

pub struct EngineRequest implements IClone {
pub mut:
	op            EngineOp
	incarnation   string
	root          string
	window        string
	path          string
	paths         []string
	removed       []string
	ignore_rules  []string
	excluded_dirs []string
	text          string
	name          string
	flag          bool
	number        u64
	second_number u64
	settings      Settings
	document      DocumentInfo
	changes       []AppliedChange
	edits         []ByteEdit
	cells         []NotebookCell
	index_roots   IndexRoots
	retention     Retention
	query         CandidateQuery
	bytes         []u8
	repo          Repo
	hooks         []ProjectHooks
}

pub struct EngineReply implements IClone {
pub:
	text          string
	paths         []string
	bytes         []u8
	flag          bool
	number        u64
	second_number u64
	documents     []DocumentInfo
}

pub struct ProjectServicePaths implements IClone {
pub:
	root              string
	db_passwords      string
	db_history        string
	db_global_sources string
	http_history      string
	agent_store       string
	worktrees         string
	models_file       string
	custom_agents     string
	home              string
}

pub struct SkillsPolicy implements IClone {
pub:
	user              string
	workspace         string
	workspace_trusted bool
	workspace_roots   []string
	plugin_dirs       []string
}

pub struct MemoryPolicy implements IClone {
pub:
	user              string
	workspace         string
	workspace_trusted bool
	workspace_roots   []string
}

pub struct ProjectError implements IClone {
pub:
	message string
}

pub fn (e &ProjectError) msg() string { return e.message.clone() }

pub fn (e &ProjectError) code() int { return 1 }

fn unavailable(message string) IError { return ProjectError{ message: message } }

pub struct AgentEnvSecrets implements IClone, Drop {
mut:
	services Services
	window   string
	told     arc.Atomic[bool]
}
