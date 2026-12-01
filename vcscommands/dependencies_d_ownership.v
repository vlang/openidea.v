// Explicit typed interfaces for modules imported by the selected Rust file.
module vcscommands

pub enum RepoOp {
	abort_expected_operation
	accept_conflict_side
	add_to_ignore
	add_worktree
	apply_patch
	apply_selected_patch
	begin_disk_sync
	begin_recorded
	begin_shelf_batch
	blame
	blame_with_options
	block_history
	block_history_revisions
	block_history_revisions_at
	block_history_summary
	branch_info
	branches
	changelists_load
	changelists_save
	check_incoming_refs
	check_worktree_away_from_project
	checkout_affected_files
	checkout_rebase
	checkout_with
	cherry_pick_with_options
	clone_repo
	commit
	commit_crlf_paths
	commit_files
	commit_large_files
	commit_messages
	commit_push_target
	commit_selection_changes
	commits_changes
	compare_paths
	compare_scope
	config_get
	config_get_bool
	continue_operation_with
	continue_reviewed_apply
	copy_worktree_config
	create_branch_with
	create_commits_patch
	create_patch
	create_revisions_patch
	create_staging_patch
	create_tag
	default_push_target
	delete_branch_restorable
	delete_merged_branch
	delete_remote_branch
	delete_remote_tag
	delete_tag
	delete_tag_on_remotes
	delete_tracking_branch
	detect_language
	detected_repository_roots
	diff_entry_at
	diff_hunks
	diff_numstat
	diff_revisions
	diff_text
	diff_with_worktree
	discard
	discover
	discover_patch_directories
	document_snapshot
	document_text
	drop_commit_changes
	drop_selected_stash
	edit_remote
	edit_signing
	editor_register
	editor_reply
	editor_wait
	emit_vcs_changed
	enable_log_index
	encode
	end_disk_sync
	end_recorded
	end_shelf_batch
	ensure_ignored
	extract_commit_changes
	fetch_in_background
	fetch_push_target
	fetch_report
	fetch_with_tags
	file_at
	file_bytes_at
	file_bytes_at_bounded
	file_mode_at
	finish_merge
	finish_shelf_batch
	force_push_rejected
	format_reviewed_apply
	gpg_signing_keys
	has_commit
	has_hook
	has_remotes
	head
	ignore_blame_revision
	image_mime
	init
	init_submodules
	inspect_push
	interactive_rebase
	invalidate_log_signatures
	is_interactive_rebase
	is_shallow
	keep_amend_commit
	lfs_status
	line_hunks
	load_file
	load_file_as
	load_text
	log
	log_details
	log_details_batch_cancellable
	log_refs
	log_users
	mapped_patch_new
	merge_affected_files
	merge_attempt
	merge_base
	merge_versions
	metadata_dirs
	move_worktree
	not_cherry_picked
	on_local_drive
	open_external_log
	operation
	patch_file_diff
	patch_group_apply
	patch_group_file_diff
	patch_group_preview
	patch_preview
	pending_changes
	preview_partial_commit
	project_patch_at_base
	project_patch_discover
	project_update_plan
	prune_worktrees
	pull_checked_branch_with_tags
	pull_for_project_update
	pull_from
	pull_lfs
	push_branch_to
	push_selected
	push_tag
	push_target_choices
	push_with
	rebase
	rebase_branch
	rebase_editor_answer
	rebase_editor_finish
	rebase_editor_poll
	rebase_editor_start
	rebase_patch
	rebase_with
	refresh_repositories
	reload_ignore_rules
	remotes
	remove_worktree
	rename_branch
	reset
	reset_to_upstream_with_tags
	resolve_encoding
	resolve_ssh_remote_url
	resolved_conflicts
	restore_branch
	restore_head_on_branch
	restore_rebase_checkout
	restore_tag
	restore_unstaged
	revert
	revert_resolved_conflicts
	review_apply_commit
	revision_children
	revision_files
	reword
	rollback_submodule
	same_share
	save_staged_text
	set_execution_allowed
	set_user_identity
	set_worktree_locked
	shelf_capture
	shelf_capture_revert
	shelf_delete_path
	shelf_delete_paths
	shelf_import_patch
	shelf_list
	shelf_rename
	shelf_save_combined
	shelf_selected_patch
	shelf_selection_apply
	shelf_selection_diff_files
	shelf_selection_export
	shelf_selections
	shelve
	signing_config
	skip_operation_with
	ssh_signing_keys
	stage
	stage_formatted_text
	stage_hunks
	stage_patch
	stage_without_content
	staged_text
	staging_line_hunks
	stash_clear
	stash_push
	stashes
	sync_submodules
	tags
	text_of
	undo_branch_creation
	undo_commit
	uninitialized_submodules
	unshallow_with_tags
	unstage
	unstash_selected
	update_branches_with_tags
	update_from_superproject
	uses_lfs
	vcs_encoding
	watch_close
	watch_commit_messages
	worktree_include
	worktree_setup
	worktrees
	write_atomic_strict
}

pub enum EncodingPolicy {
	none
	current
	revision
	index
	staged_bytes
}

pub struct RepoRequest implements IClone {
pub mut:
	op                          RepoOp
	a                           string
	after                       string
	anchor                      BlockHistoryAnchor
	annotate                    GitAnnotateSettings
	apply_commit_options        ApplyCommitOptions
	at                          ?string
	automatic                   bool
	b                           string
	background                  bool
	base                        string
	batch                       string
	batch_base                  string
	before                      string
	branch                      string
	branch_rebase_plan          BranchRebasePlan
	branches                    []string
	byte_limit                  u64
	bytes                       []u8
	cancel_scope                RequestScope
	changelists                 ChangelistState
	checkout                    bool
	checkout_options_option     ?CheckoutOptions
	checkout_rebase_plan        CheckoutRebasePlan
	checkpoint                  string
	cherry_pick_options         CherryPickOptions
	commit                      string
	commit_messages             CommitMessages
	commit_options              CommitOptions
	commitish                   string
	commits                     []string
	common_base                 string
	copy_config                 ?bool
	create                      bool
	created                     BranchCreation
	deleted_branch              DeletedBranch
	deleted_tag                 DeletedTag
	dest                        string
	destination                 IgnoreDestination
	diff_entry_request          []DiffEntryRequest
	dir                         string
	directory                   string
	divergence                  PushDivergence
	editor_index                u32
	editor_reply                ?RebaseEditorReply
	edits                       []StagedTextEdit
	email                       string
	empty_action                EmptyCherryPickAction
	enabled                     bool
	encoding                    string
	encoding_policy             EncodingPolicy
	expected                    ?string
	expected_head               HistoryTip
	expected_rebase             ?RebaseState
	expected_tip                ?string
	expected_upstream           string
	force                       bool
	force_with_lease            bool
	from                        string
	git                         ?string
	git_signing_edit            GitSigningEdit
	global_                     bool
	handle                      u64
	head                        string
	head_path                   ?string
	history_tip_checkout        ?HistoryTip
	hunks                       []u32
	id                          string
	include_untracked           bool
	index                       u32
	inspected                   ?PushInspection
	keep_index                  bool
	key                         string
	limit                       u64
	lines                       LineRange
	live                        bool
	locked                      bool
	mapped                      bool
	mappings                    ?[]PatchPathMapping
	match_revision              ?string
	maybestring_repositories    []Maybe[string]
	merge_options               MergeOptions
	message                     string
	name                        string
	new_branch                  ?string
	new_text                    string
	no_verify                   bool
	old_text                    string
	only_repository             bool
	onto                        string
	operation                   RebaseEditorOperation
	optional_base               ?string
	optional_branch             ?string
	optional_depth              ?u32
	optional_encoding           ?string
	optional_message            ?string
	optional_path               ?string
	optional_paths              ?[]string
	optional_rebase             ?bool
	optional_remote             ?string
	optional_revision           ?string
	optional_roots              ?[]string
	optional_target             ?PatchTarget
	optional_text               ?string
	overwrite                   ?bool
	parent_repo                 Repo
	partial_commit_file         PartialCommitFile
	patch                       string
	patch_files                 []PatchFile
	patch_group                 PatchGroup
	patch_groups                []PatchGroup
	patch_path_mapping_mappings []PatchPathMapping
	patch_source                PatchSource
	path                        string
	paths                       []string
	pending_limit               int
	placements                  []PatchPlacement
	pop                         bool
	prefix                      string
	previous_head               ?HistoryTip
	project_root                string
	push_branch_options         PushBranchOptions
	push_options                PushOptions
	query                       LogQuery
	read_only                   bool
	rebase                      bool
	rebase_editor_reply_option  ?RebaseEditorReply
	rebase_entries              []RebaseEntry
	rebase_options              RebaseOptions
	recorded                    ?string
	recording                   bool
	recurse_submodules          bool
	reinstate_index             bool
	remote                      string
	remote_edit                 RemoteEdit
	remove                      bool
	report                      bool
	repositories                []string
	reset_mode                  ResetMode
	restore_checkout            bool
	rev                         ?string
	reverse                     bool
	revision                    string
	revisions                   []string
	root                        string
	root_options                []Maybe[string]
	roots                       []Maybe[string]
	selected                    []int
	selection                   PushSelection
	set_upstream                bool
	setup                       ?WorktreeSetup
	shelf                       string
	shelf_batch                 ?string
	shelf_capture               ShelfCapture
	shelf_captures              []ShelfCapture
	shelf_selection             ShelfSelection
	side                        ConflictSide
	skip_remotes                []string
	smart                       bool
	source_text                 string
	spots                       []BlockRevisionSpot
	stage                       bool
	staged                      bool
	staging_entries             []StagingPatchEntry
	start                       ?string
	stash                       Stash
	string_expected_tip         string
	string_repositories         ?[]string
	string_rev                  string
	submodule_rollback_source   SubmoduleRollbackSource
	tag                         string
	tags                        ?PushTags
	tags_mode                   FetchTagsMode
	target                      string
	text                        string
	to                          string
	token_id                    u64
	unset_upstream              bool
	upstream                    ?string
	url                         string
	use_git                     bool
	version                     string
	watch_id                    u64
	watch_signal                WatchSignal
	window                      string
	with_bom                    bool
}

pub struct RepoReply implements IClone {
pub mut:
	apply_commit_review        ApplyCommitReview
	apply_outcome              ApplyOutcome
	automatic_mappings         []PatchPathMapping
	blame_line_list            []BlameLine
	block_history              BlockHistory
	block_history_summary      BlockHistorySummary
	block_revision_list        []BlockRevision
	branch_creation_outcome    BranchCreationOutcome
	branch_info                BranchInfo
	branch_list                []Branch
	branch_update_list         []BranchUpdate
	bytes                      []u8
	changed_file_list          []ChangedFile
	changelist_state           ChangelistState
	charset                    string
	checkout_outcome           CheckoutOutcome
	commit_list                []Commit
	commit_messages            CommitMessages
	commit_push_target         CommitPushTarget
	compare_result             CompareResult
	compare_scope              CompareScope
	copy_warning               ?string
	count                      u32
	deleted_branch             DeletedBranch
	deleted_tag                DeletedTag
	diffs                      []RevisionChange
	directory_matches          []PatchDirectoryMatches
	dirty                      bool
	editor_reply               ?RebaseEditorReply
	fetch_report               FetchReport
	file_line_stats_list       []FileLineStats
	flag                       bool
	found                      bool
	git                        ?string
	git_executable_info        GitExecutableInfo
	git_signing_config         GitSigningConfig
	gpg_signing_key_list       []GpgSigningKey
	handle                     u64
	has_bom                    bool
	head                       ?string
	head_change                HeadChange
	head_commit                ?string
	history_tip                HistoryTip
	incoming_refs_report       IncomingRefsReport
	language                   string
	large_commit_file_list     []LargeCommitFile
	lfs_status                 LfsStatus
	line_hunk_list             []LineHunk
	log_details                LogDetails
	log_details_list           []LogDetails
	mapped_patch               MappedPatch
	maybe_apply_commit_review  Maybe[ApplyCommitReview]
	maybe_default_push_target  Maybe[DefaultPushTarget]
	maybe_diff_entry           Maybe[DiffEntry]
	maybe_diff_entry_list      []Maybe[DiffEntry]
	maybe_flag                 Maybe[bool]
	maybe_git_operation_result Maybe[GitOperationResult]
	maybe_history_tip          Maybe[HistoryTip]
	maybe_remote_op_report     Maybe[RemoteOpReport]
	maybe_staged_text          Maybe[StagedText]
	maybe_staging_line_hunks   Maybe[StagingLineHunks]
	maybe_text                 Maybe[string]
	maybe_texts                Maybe[[]string]
	merge_outcome              MergeOutcome
	merge_versions             MergeVersions
	metadata                   ?MetadataDirs
	operation                  ?string
	optional_bool              ?bool
	optional_text              ?string
	patch_file_diff            PatchFileDiff
	patch_files                []PatchFile
	patch_plan                 ?PatchPlan
	patch_preview              PatchPreview
	pending_changes            []PendingChange
	project_patch_outcome      ProjectPatchOutcome
	project_update_target_list []ProjectUpdateTarget
	push_inspection            PushInspection
	push_report                PushReport
	push_target_choices        PushTargetChoices
	rebase_edit                RebaseEdit
	references                 map[string]string
	remote_list                []Remote
	repo                       Maybe[Repo]
	repo_files_list            []RepoFiles
	revision_change_list       []RevisionChange
	rewritten_commit           RewrittenCommit
	root_info                  VcsRoot
	setup_warning              ?string
	shelf_capture              ShelfCapture
	shelf_diff_file_list       []ShelfDiffFile
	shelf_selections           []ShelfSelection
	shelved_change_list        ShelvedChangeList
	shelved_change_list_list   []ShelvedChangeList
	ssh_signing_key_list       []SshSigningKey
	stash_apply_result         StashApplyResult
	stash_list                 []Stash
	text                       string
	texts                      []string
	vcs_root_list              []VcsRoot
	wait_finished              bool
	watch_id                   u64
	worktree_creation          WorktreeCreation
	worktree_include           WorktreeInclude
	worktree_list              []Worktree
}
