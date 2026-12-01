module vcsrepo

import gitcli

pub interface DependencyContext {
	description() string
}

pub struct EmptyContext {}

pub fn (_ EmptyContext) description() string { return 'default native VCS context' }

pub type ResumeOperation = fn (&Repo, &[]string, EmptyCherryPickAction, gitcli.Cancellation, gitcli.TextConsumer) !u32

pub struct Dependencies {
pub:
	context                     DependencyContext                            = EmptyContext{}
	finish_shelf_batch          fn (&DependencyContext, &Repo, &string) !    = missing_finish_shelf_batch
	status                      fn (&DependencyContext, &Repo) ![]FileStatus = missing_status
	ignored_files               fn (&DependencyContext, &Repo) ![]FileStatus = missing_ignored_files
	branch_info                 fn (&DependencyContext, &Repo) !BranchInfo   = missing_branch_info
	stage_hunks                 fn (&DependencyContext, &Repo, &string, &string, &[]int, &TextEncoding) ! = missing_stage_hunks
	blame_with_options          fn (&DependencyContext, &Repo, &string, ?string, ?string, &TextEncoding, &GitAnnotateSettings) ![]BlameLine = missing_blame_with_options
	ignore_blame_revision       fn (&DependencyContext, &Repo, &string) ! = missing_ignore_blame_revision
	block_history               fn (&DependencyContext, &Repo, &string, ?string, LineRange, &TextEncoding, gitcli.Cancellation) !BlockHistory                     = missing_block_history
	block_history_summary       fn (&DependencyContext, &Repo, &string, ?string, LineRange, &TextEncoding, gitcli.Cancellation) !BlockHistorySummary              = missing_block_history_summary
	block_history_revisions     fn (&DependencyContext, &Repo, &string, &BlockHistoryAnchor, u32, &[]string, &TextEncoding, gitcli.Cancellation) ![]BlockRevision = missing_block_history_revisions
	block_history_revisions_at  fn (&DependencyContext, &Repo, &[]BlockRevisionSpot, &TextEncoding, gitcli.Cancellation) ![]BlockRevision                         = missing_block_history_revisions_at
	not_cherry_picked           fn (&DependencyContext, &Repo, &string, &string, gitcli.Cancellation) !Maybe[[]string] = missing_not_cherry_picked
	commit_files                fn (&DependencyContext, &Repo, &string) ![]ChangedFile                           = missing_commit_files
	commits_changes             fn (&DependencyContext, &Repo, &[]string) ![]RevisionChange                      = missing_commits_changes
	commit_selection_changes    fn (&DependencyContext, &Repo, &[]string, gitcli.Cancellation) ![]RevisionChange = missing_commit_selection_changes
	stashes                     fn (&DependencyContext, &Repo) ![]Stash = missing_stashes
	diff_text                   fn (&DependencyContext, &Repo, &string, bool, &TextEncoding) !string = missing_diff_text
	stage                       fn (&DependencyContext, &Repo, &[]string) !                                       = missing_stage
	stage_without_content       fn (&DependencyContext, &Repo, &[]string) !                                       = missing_stage_without_content
	unstage                     fn (&DependencyContext, &Repo, &[]string) !                                       = missing_unstage
	restore_unstaged            fn (&DependencyContext, &Repo, &[]string) !                                       = missing_restore_unstaged
	stage_patch                 fn (&DependencyContext, &Repo, &string, EncodingResolver) !                       = missing_stage_patch
	discard                     fn (&DependencyContext, &Repo, &[]string) !                                       = missing_discard
	commit_with                 fn (&DependencyContext, &Repo, &string, &CommitOptions, EncodingResolver) !string = missing_commit_with
	keep_amend_commit           fn (&DependencyContext, &Repo, &string) !string = missing_keep_amend_commit
	commit_crlf_paths           fn (&DependencyContext, &Repo, &[]string, &CommitOptions, EncodingResolver, gitcli.Cancellation) ![]string               = missing_commit_crlf_paths
	commit_large_files          fn (&DependencyContext, &Repo, &[]string, &CommitOptions, u64, EncodingResolver, gitcli.Cancellation) ![]LargeCommitFile = missing_commit_large_files
	pending_changes             fn (&DependencyContext, &Repo, &CommitOptions, int, EncodingResolver) ![]PendingChange = missing_pending_changes
	checkout                    fn (&DependencyContext, &Repo, &string, bool) ! = missing_checkout
	checkout_with               fn (&DependencyContext, &Repo, &string, bool, &CheckoutOptions) !CheckoutOutcome = missing_checkout_with
	checkout_affected_files     fn (&DependencyContext, &Repo, &string) ![]string = missing_checkout_affected_files
	create_branch_with          fn (&DependencyContext, &Repo, &string, ?string, ?CheckoutOptions, bool, ?string) !BranchCreationOutcome = missing_create_branch_with
	undo_branch_creation        fn (&DependencyContext, &Repo, &string, &BranchCreation, ?HistoryTip) !                   = missing_undo_branch_creation
	undo_commit                 fn (&DependencyContext, &Repo, &string) !string                                           = missing_undo_commit
	reword                      fn (&DependencyContext, &Repo, &string, &string) !HeadChange                              = missing_reword
	extract_commit_changes      fn (&DependencyContext, &Repo, &string, &HistoryTip, &[]string, &string) !RewrittenCommit = missing_extract_commit_changes
	drop_commit_changes         fn (&DependencyContext, &Repo, &string, &HistoryTip, &[]string, gitcli.Cancellation, gitcli.TextConsumer) !RewrittenCommit = missing_drop_commit_changes
	restore_head_on_branch      fn (&DependencyContext, &Repo, &string, &string, ?string) !              = missing_restore_head_on_branch
	restore_rebase_checkout     fn (&DependencyContext, &Repo, &string, &string, &string, &HistoryTip) ! = missing_restore_rebase_checkout
	delete_branch               fn (&DependencyContext, &Repo, &string, bool) !                 = missing_delete_branch
	delete_merged_branch        fn (&DependencyContext, &Repo, &string, &string) !DeletedBranch = missing_delete_merged_branch
	restore_branch              fn (&DependencyContext, &Repo, &DeletedBranch) !                = missing_restore_branch
	rename_branch               fn (&DependencyContext, &Repo, &string, &string, bool) !        = missing_rename_branch
	merge                       fn (&DependencyContext, &Repo, &string) !                       = missing_merge
	rebase                      fn (&DependencyContext, &Repo, &string) !                       = missing_rebase
	rebase_branch               fn (&DependencyContext, &Repo, &BranchRebasePlan, gitcli.Cancellation, gitcli.TextConsumer) !HistoryTip   = missing_rebase_branch
	checkout_rebase             fn (&DependencyContext, &Repo, &CheckoutRebasePlan, gitcli.Cancellation, gitcli.TextConsumer) !HistoryTip = missing_checkout_rebase
	unstash_selected            fn (&DependencyContext, &Repo, &Stash, bool, bool, ?string) !StashApplyResult = missing_unstash_selected
	drop_selected_stash         fn (&DependencyContext, &Repo, &Stash) !u32 = missing_drop_selected_stash
	delete_remote_branch        fn (&DependencyContext, &Repo, &string, gitcli.Cancellation, gitcli.TextConsumer) !                = missing_delete_remote_branch
	push_with                   fn (&DependencyContext, &Repo, &PushOptions, gitcli.Cancellation, gitcli.TextConsumer) !PushReport = missing_push_with
	push_selected               fn (&DependencyContext, &Repo, &PushSelection, ?PushInspection, &PushOptions, gitcli.Cancellation, gitcli.TextConsumer) !PushReport = missing_push_selected
	force_push_rejected         fn (&DependencyContext, &Repo, &PushDivergence, ?PushTags, bool, gitcli.Cancellation, gitcli.TextConsumer) !PushReport              = missing_force_push_rejected
	has_hook                    fn (&DependencyContext, &Repo, &string) !bool = missing_has_hook
	push_branch_to              fn (&DependencyContext, &Repo, &string, &PushBranchOptions, gitcli.Cancellation, gitcli.TextConsumer) !PushReport  = missing_push_branch_to
	reset_to_upstream_with_tags fn (&DependencyContext, &Repo, FetchTagsMode, gitcli.Cancellation, gitcli.TextConsumer) !                          = missing_reset_to_upstream_with_tags
	update_branches_with_tags   fn (&DependencyContext, &Repo, &[]string, FetchTagsMode, gitcli.Cancellation, gitcli.TextConsumer) ![]BranchUpdate = missing_update_branches_with_tags
	finish_merge                fn (&DependencyContext, &Repo, ?string, &string, &string, gitcli.Cancellation, gitcli.TextConsumer) !              = missing_finish_merge
	abort_expected_operation    fn (&DependencyContext, &Repo, ?string, gitcli.Cancellation, gitcli.TextConsumer) ! = missing_abort_expected_operation
	cherry_pick_with_options    fn (&DependencyContext, &Repo, &[]string, &CherryPickOptions, gitcli.Cancellation, gitcli.TextConsumer) !u32 = missing_cherry_pick_with_options
	revert                      fn (&DependencyContext, &Repo, &[]string, gitcli.Cancellation, gitcli.TextConsumer) !                        = missing_revert
	interactive_rebase          fn (&DependencyContext, &Repo, ?string, &[]RebaseEntry, gitcli.Cancellation, gitcli.TextConsumer) !          = missing_interactive_rebase
	reset                       fn (&DependencyContext, &Repo, &string, ResetMode, gitcli.Cancellation, gitcli.TextConsumer) !               = missing_reset
	create_tag                  fn (&DependencyContext, &Repo, &string, &string, ?string, bool) !                       = missing_create_tag
	delete_tag                  fn (&DependencyContext, &Repo, &string) !DeletedTag                                     = missing_delete_tag
	restore_tag                 fn (&DependencyContext, &Repo, &DeletedTag) !                                           = missing_restore_tag
	delete_tag_on_remotes       fn (&DependencyContext, &Repo, &DeletedTag, gitcli.Cancellation, gitcli.TextConsumer) ! = missing_delete_tag_on_remotes
	tags                        fn (&DependencyContext, &Repo) ![]string                                     = missing_tags
	diff_revisions              fn (&DependencyContext, &Repo, &string, &string) ![]ChangedFile              = missing_diff_revisions
	diff_numstat                fn (&DependencyContext, &Repo, &string, &string, &[]string) ![]FileLineStats = missing_diff_numstat
	diff_with_worktree          fn (&DependencyContext, &Repo, &string) ![]ChangedFile                       = missing_diff_with_worktree
	create_staging_patch        fn (&DependencyContext, &Repo, &[]StagingPatchEntry, bool, &string) !string  = missing_create_staging_patch
	create_commits_patch        fn (&DependencyContext, &Repo, &[]string, bool) !string                      = missing_create_commits_patch
	create_revisions_patch      fn (&DependencyContext, &Repo, &string, &string, &[]string) !string          = missing_create_revisions_patch
	patch_preview               fn (&DependencyContext, &Repo, &string) ![]PatchFile                         = missing_patch_preview
	apply_selected_patch        fn (&DependencyContext, &Repo, &string, &[]string) !ApplyOutcome             = missing_apply_selected_patch
	unshelve                    fn (&DependencyContext, &Repo, &string, &string, bool) !ApplyOutcome         = missing_unshelve
	merge_sides                 fn (&DependencyContext, &Repo) !MergeSides                = missing_merge_sides
	resolved_conflicts          fn (&DependencyContext, &Repo) ![]string                  = missing_resolved_conflicts
	revert_resolved_conflicts   fn (&DependencyContext, &Repo, &[]string) !               = missing_revert_resolved_conflicts
	accept_conflict_side        fn (&DependencyContext, &Repo, &[]string, ConflictSide) ! = missing_accept_conflict_side
	preview_partial_commit      fn (&DependencyContext, &Repo, &string, &PartialCommitFile, &TextEncoding) !PartialText = missing_preview_partial_commit
	status_paths                fn (&DependencyContext, &Repo, &[]string) ![]FileStatus                      = missing_status_paths
	log                         fn (&DependencyContext, &Repo, &LogQuery, gitcli.Cancellation) ![]Commit     = missing_log
	delete_branch_restorable    fn (&DependencyContext, &Repo, &string, ?TrackingExpectation) !DeletedBranch = missing_delete_branch_restorable
	stash_push                  fn (&DependencyContext, &Repo, ?string, bool, bool, &[]string) !             = missing_stash_push
	stash_apply                 fn (&DependencyContext, &Repo, &string, bool, bool) !StashApplyOutcome       = missing_stash_apply
	stash_branch                fn (&DependencyContext, &Repo, &string, &string) !StashApplyOutcome          = missing_stash_branch
	stash_drop                  fn (&DependencyContext, &Repo, u32) ! = missing_stash_drop
	fetch_with_tags             fn (&DependencyContext, &Repo, ?string, FetchTagsMode, gitcli.Cancellation, gitcli.TextConsumer) ! = missing_fetch_with_tags
	pull_tag_config             fn (&DependencyContext, &Repo, FetchTagsMode) ![]string        = native_pull_tag_config
	preserve_begin              fn (&DependencyContext, &Repo, &string) !Preservation          = missing_preserve_begin
	preserve_end                fn (&DependencyContext, &Repo, &Preservation, bool) !          = missing_preserve_end
	require_checked_out_branch  fn (&DependencyContext, &Repo, &string, gitcli.Cancellation) ! = native_require_checked_out_branch
	continue_op                 fn (&DependencyContext, &Repo, bool, EmptyCherryPickAction, gitcli.Cancellation, gitcli.TextConsumer, ResumeOperation) !u32 = missing_continue_op
	skip_op                     fn (&DependencyContext, &Repo, EmptyCherryPickAction, gitcli.Cancellation, gitcli.TextConsumer, ResumeOperation) !u32       = missing_skip_op
	resume                      fn (&DependencyContext, &Repo, &[]string, EmptyCherryPickAction, gitcli.Cancellation, gitcli.TextConsumer) !u32             = missing_resume
	push_tag                    fn (&DependencyContext, &Repo, &string, &string, bool, gitcli.Cancellation, gitcli.TextConsumer) !PushReport                = missing_push_tag
	numstat_with_worktree       fn (&DependencyContext, &Repo, &string) ![]NumstatEntry                                    = missing_numstat_with_worktree
	working_patch               fn (&DependencyContext, &Repo, &[]string, bool, bool) !WorkingPatch                        = missing_working_patch
	patch_file_diff             fn (&DependencyContext, &Repo, &string, &string, &string, EncodingDetector) !PatchFileDiff = missing_patch_file_diff
	apply_patch                 fn (&DependencyContext, &Repo, &string, &string) !ApplyOutcome                 = missing_apply_patch
	shelve                      fn (&DependencyContext, &Repo, &string, &string, &[]string) !ShelvedChangeList = missing_shelve
	resolve                     fn (&DependencyContext, &Repo, &string) !string                                         = native_resolve
	blob                        fn (&DependencyContext, &Repo, &string, &string) !Maybe[[]u8]                           = native_blob
	mode_at                     fn (&DependencyContext, &Repo, &string, &string) !Maybe[string]                         = native_mode_at
	worktree_mode               fn (&DependencyContext, &Repo, &string) !Maybe[string]                                  = native_worktree_mode
	is_ignored                  fn (&DependencyContext, &Repo, &string) !bool                                           = native_is_ignored
	commit_object               fn (&DependencyContext, &Repo, &string) !CommitObject                                   = native_commit_object
	shallow_commits             fn (&DependencyContext, &Repo) ![]string                                                = native_shallow_commits
	message                     fn (&DependencyContext, &Repo, &CommitObject) !string                                   = native_message
	signatures                  fn (&DependencyContext, &Repo, &[]string, gitcli.Cancellation) !map[string]LogSignature = native_signatures
	containing_branches         fn (&DependencyContext, &Repo, &[]string, &[]string, gitcli.Cancellation) ![][]string   = native_containing_branches
	flush_index                 fn (&DependencyContext, &Repo)                                           = native_flush_index
	open_index                  fn (&DependencyContext, &Repo, &string)                                  = native_open_index
	ref_decorations             fn (&DependencyContext, &Repo) !map[string][]string                      = native_ref_decorations
	branches                    fn (&DependencyContext, &Repo) ![]Branch                                 = missing_branches
	head                        fn (&DependencyContext, &Repo) !HeadState                                = native_head
	operation                   fn (&DependencyContext, &Repo) !Maybe[string]                            = native_operation
	merge_file                  fn (&DependencyContext, &Repo, &string, &string, &string) !string        = native_merge_file
	line_diff                   fn (&DependencyContext, &Repo, &string, &string) []LineHunk              = missing_line_diff
	partial_patch               fn (&DependencyContext, &Repo, &string, &string, &string, &[]int) string = missing_partial_patch
}

fn missing_finish_shelf_batch(_ &DependencyContext, _ &Repo, _ &string) ! {
	return error('native VCS imported dependency preserve::finish_batch is unavailable')
}

fn missing_status(_ &DependencyContext, _ &Repo) ![]FileStatus {
	return error('native VCS imported dependency status::status is unavailable')
}

fn missing_ignored_files(_ &DependencyContext, _ &Repo) ![]FileStatus {
	return error('native VCS imported dependency status::ignored_files is unavailable')
}

fn missing_branch_info(_ &DependencyContext, _ &Repo) !BranchInfo {
	return error('native VCS imported dependency refs::branch_info is unavailable')
}

fn missing_stage_hunks(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ &[]int, _ &TextEncoding) ! {
	return error('native VCS imported dependency write::stage_hunks is unavailable')
}

fn missing_blame_with_options(_ &DependencyContext, _ &Repo, _ &string, _ ?string, _ ?string, _ &TextEncoding, _ &GitAnnotateSettings) ![]BlameLine {
	return error('native VCS imported dependency write::blame is unavailable')
}

fn missing_ignore_blame_revision(_ &DependencyContext, _ &Repo, _ &string) ! {
	return error('native VCS imported dependency write::ignore_blame_revision is unavailable')
}

fn missing_block_history(_ &DependencyContext, _ &Repo, _ &string, _ ?string, _ LineRange, _ &TextEncoding, _ gitcli.Cancellation) !BlockHistory {
	return error('native VCS imported dependency block_history::block_history is unavailable')
}

fn missing_block_history_summary(_ &DependencyContext, _ &Repo, _ &string, _ ?string, _ LineRange, _ &TextEncoding, _ gitcli.Cancellation) !BlockHistorySummary {
	return error('native VCS imported dependency block_history::summary is unavailable')
}

fn missing_block_history_revisions(_ &DependencyContext, _ &Repo, _ &string, _ &BlockHistoryAnchor, _ u32, _ &[]string, _ &TextEncoding, _ gitcli.Cancellation) ![]BlockRevision {
	return error('native VCS imported dependency block_history::revisions is unavailable')
}

fn missing_block_history_revisions_at(_ &DependencyContext, _ &Repo, _ &[]BlockRevisionSpot, _ &TextEncoding, _ gitcli.Cancellation) ![]BlockRevision {
	return error('native VCS imported dependency block_history::revisions_at is unavailable')
}

fn missing_not_cherry_picked(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ gitcli.Cancellation) !Maybe[[]string] {
	return error('native VCS imported dependency history::not_cherry_picked is unavailable')
}

fn missing_commit_files(_ &DependencyContext, _ &Repo, _ &string) ![]ChangedFile {
	return error('native VCS imported dependency history::commit_files is unavailable')
}

fn missing_commits_changes(_ &DependencyContext, _ &Repo, _ &[]string) ![]RevisionChange {
	return error('native VCS imported dependency history::commits_changes is unavailable')
}

fn missing_commit_selection_changes(_ &DependencyContext, _ &Repo, _ &[]string, _ gitcli.Cancellation) ![]RevisionChange {
	return error('native VCS imported dependency history::commit_selection_changes is unavailable')
}

fn missing_stashes(_ &DependencyContext, _ &Repo) ![]Stash {
	return error('native VCS imported dependency refs::stashes is unavailable')
}

fn missing_diff_text(_ &DependencyContext, _ &Repo, _ &string, _ bool, _ &TextEncoding) !string {
	return error('native VCS imported dependency write::diff_text is unavailable')
}

fn missing_stage(_ &DependencyContext, _ &Repo, _ &[]string) ! {
	return error('native VCS imported dependency write::stage is unavailable')
}

fn missing_stage_without_content(_ &DependencyContext, _ &Repo, _ &[]string) ! {
	return error('native VCS imported dependency write::stage_without_content is unavailable')
}

fn missing_unstage(_ &DependencyContext, _ &Repo, _ &[]string) ! {
	return error('native VCS imported dependency write::unstage is unavailable')
}

fn missing_restore_unstaged(_ &DependencyContext, _ &Repo, _ &[]string) ! {
	return error('native VCS imported dependency write::restore_unstaged is unavailable')
}

fn missing_stage_patch(_ &DependencyContext, _ &Repo, _ &string, _ EncodingResolver) ! {
	return error('native VCS imported dependency write::stage_patch is unavailable')
}

fn missing_discard(_ &DependencyContext, _ &Repo, _ &[]string) ! {
	return error('native VCS imported dependency write::discard is unavailable')
}

fn missing_commit_with(_ &DependencyContext, _ &Repo, _ &string, _ &CommitOptions, _ EncodingResolver) !string {
	return error('native VCS imported dependency write::commit is unavailable')
}

fn missing_keep_amend_commit(_ &DependencyContext, _ &Repo, _ &string) !string {
	return error('native VCS imported dependency commit_rewrite::keep_amend is unavailable')
}

fn missing_commit_crlf_paths(_ &DependencyContext, _ &Repo, _ &[]string, _ &CommitOptions, _ EncodingResolver, _ gitcli.Cancellation) ![]string {
	return error('native VCS imported dependency write::commit_crlf_paths is unavailable')
}

fn missing_commit_large_files(_ &DependencyContext, _ &Repo, _ &[]string, _ &CommitOptions, _ u64, _ EncodingResolver, _ gitcli.Cancellation) ![]LargeCommitFile {
	return error('native VCS imported dependency write::commit_large_files is unavailable')
}

fn missing_pending_changes(_ &DependencyContext, _ &Repo, _ &CommitOptions, _ int, _ EncodingResolver) ![]PendingChange {
	return error('native VCS imported dependency write::pending_changes is unavailable')
}

fn missing_checkout(_ &DependencyContext, _ &Repo, _ &string, _ bool) ! {
	return error('native VCS imported dependency write::checkout is unavailable')
}

fn missing_checkout_with(_ &DependencyContext, _ &Repo, _ &string, _ bool, _ &CheckoutOptions) !CheckoutOutcome {
	return error('native VCS imported dependency write::checkout_with is unavailable')
}

fn missing_checkout_affected_files(_ &DependencyContext, _ &Repo, _ &string) ![]string {
	return error('native VCS imported dependency write::checkout_affected_files is unavailable')
}

fn missing_create_branch_with(_ &DependencyContext, _ &Repo, _ &string, _ ?string, _ ?CheckoutOptions, _ bool, _ ?string) !BranchCreationOutcome {
	return error('native VCS imported dependency write::create_branch is unavailable')
}

fn missing_undo_branch_creation(_ &DependencyContext, _ &Repo, _ &string, _ &BranchCreation, _ ?HistoryTip) ! {
	return error('native VCS imported dependency write::undo_branch_creation is unavailable')
}

fn missing_undo_commit(_ &DependencyContext, _ &Repo, _ &string) !string {
	return error('native VCS imported dependency write::undo_commit is unavailable')
}

fn missing_reword(_ &DependencyContext, _ &Repo, _ &string, _ &string) !HeadChange {
	return error('native VCS imported dependency commit_rewrite::reword is unavailable')
}

fn missing_extract_commit_changes(_ &DependencyContext, _ &Repo, _ &string, _ &HistoryTip, _ &[]string, _ &string) !RewrittenCommit {
	return error('native VCS imported dependency commit_rewrite::extract is unavailable')
}

fn missing_drop_commit_changes(_ &DependencyContext, _ &Repo, _ &string, _ &HistoryTip, _ &[]string, _ gitcli.Cancellation, _ gitcli.TextConsumer) !RewrittenCommit {
	return error('native VCS imported dependency commit_rewrite::drop_changes is unavailable')
}

fn missing_restore_head_on_branch(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ ?string) ! {
	return error('native VCS imported dependency write::restore_head is unavailable')
}

fn missing_restore_rebase_checkout(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ &string, _ &HistoryTip) ! {
	return error('native VCS imported dependency write::restore_rebase_checkout is unavailable')
}

fn missing_delete_branch(_ &DependencyContext, _ &Repo, _ &string, _ bool) ! {
	return error('native VCS imported dependency write::delete_branch is unavailable')
}

fn missing_delete_merged_branch(_ &DependencyContext, _ &Repo, _ &string, _ &string) !DeletedBranch {
	return error('native VCS imported dependency write::delete_merged_branch is unavailable')
}

fn missing_restore_branch(_ &DependencyContext, _ &Repo, _ &DeletedBranch) ! {
	return error('native VCS imported dependency write::restore_branch is unavailable')
}

fn missing_rename_branch(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ bool) ! {
	return error('native VCS imported dependency write::rename_branch is unavailable')
}

fn missing_merge(_ &DependencyContext, _ &Repo, _ &string) ! {
	return error('native VCS imported dependency write::merge is unavailable')
}

fn missing_rebase(_ &DependencyContext, _ &Repo, _ &string) ! {
	return error('native VCS imported dependency write::rebase is unavailable')
}

fn missing_rebase_branch(_ &DependencyContext, _ &Repo, _ &BranchRebasePlan, _ gitcli.Cancellation, _ gitcli.TextConsumer) !HistoryTip {
	return error('native VCS imported dependency write::rebase_branch is unavailable')
}

fn missing_checkout_rebase(_ &DependencyContext, _ &Repo, _ &CheckoutRebasePlan, _ gitcli.Cancellation, _ gitcli.TextConsumer) !HistoryTip {
	return error('native VCS imported dependency write::checkout_rebase is unavailable')
}

fn missing_unstash_selected(_ &DependencyContext, _ &Repo, _ &Stash, _ bool, _ bool, _ ?string) !StashApplyResult {
	return error('native VCS imported dependency write::unstash_selected is unavailable')
}

fn missing_drop_selected_stash(_ &DependencyContext, _ &Repo, _ &Stash) !u32 {
	return error('native VCS imported dependency write::drop_selected_stash is unavailable')
}

fn missing_delete_remote_branch(_ &DependencyContext, _ &Repo, _ &string, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency write::delete_remote_branch is unavailable')
}

fn missing_push_with(_ &DependencyContext, _ &Repo, _ &PushOptions, _ gitcli.Cancellation, _ gitcli.TextConsumer) !PushReport {
	return error('native VCS imported dependency write::push is unavailable')
}

fn missing_push_selected(_ &DependencyContext, _ &Repo, _ &PushSelection, _ ?PushInspection, _ &PushOptions, _ gitcli.Cancellation, _ gitcli.TextConsumer) !PushReport {
	return error('native VCS imported dependency write::push_selected is unavailable')
}

fn missing_force_push_rejected(_ &DependencyContext, _ &Repo, _ &PushDivergence, _ ?PushTags, _ bool, _ gitcli.Cancellation, _ gitcli.TextConsumer) !PushReport {
	return error('native VCS imported dependency write::force_push_rejected is unavailable')
}

fn missing_has_hook(_ &DependencyContext, _ &Repo, _ &string) !bool {
	return error('native VCS imported dependency write::has_hook is unavailable')
}

fn missing_push_branch_to(_ &DependencyContext, _ &Repo, _ &string, _ &PushBranchOptions, _ gitcli.Cancellation, _ gitcli.TextConsumer) !PushReport {
	return error('native VCS imported dependency write::push_branch is unavailable')
}

fn missing_reset_to_upstream_with_tags(_ &DependencyContext, _ &Repo, _ FetchTagsMode, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency write::reset_to_upstream is unavailable')
}

fn missing_update_branches_with_tags(_ &DependencyContext, _ &Repo, _ &[]string, _ FetchTagsMode, _ gitcli.Cancellation, _ gitcli.TextConsumer) ![]BranchUpdate {
	return error('native VCS imported dependency write::update_branches is unavailable')
}

fn missing_finish_merge(_ &DependencyContext, _ &Repo, _ ?string, _ &string, _ &string, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency ops::finish_merge is unavailable')
}

fn missing_abort_expected_operation(_ &DependencyContext, _ &Repo, _ ?string, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency ops::abort_op is unavailable')
}

fn missing_cherry_pick_with_options(_ &DependencyContext, _ &Repo, _ &[]string, _ &CherryPickOptions, _ gitcli.Cancellation, _ gitcli.TextConsumer) !u32 {
	return error('native VCS imported dependency cherry_pick_plan::start is unavailable')
}

fn missing_revert(_ &DependencyContext, _ &Repo, _ &[]string, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency ops::revert is unavailable')
}

fn missing_interactive_rebase(_ &DependencyContext, _ &Repo, _ ?string, _ &[]RebaseEntry, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency ops::interactive_rebase is unavailable')
}

fn missing_reset(_ &DependencyContext, _ &Repo, _ &string, _ ResetMode, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency ops::reset is unavailable')
}

fn missing_create_tag(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ ?string, _ bool) ! {
	return error('native VCS imported dependency ops::create_tag is unavailable')
}

fn missing_delete_tag(_ &DependencyContext, _ &Repo, _ &string) !DeletedTag {
	return error('native VCS imported dependency ops::delete_tag is unavailable')
}

fn missing_restore_tag(_ &DependencyContext, _ &Repo, _ &DeletedTag) ! {
	return error('native VCS imported dependency ops::restore_tag is unavailable')
}

fn missing_delete_tag_on_remotes(_ &DependencyContext, _ &Repo, _ &DeletedTag, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency ops::delete_tag_on_remotes is unavailable')
}

fn missing_tags(_ &DependencyContext, _ &Repo) ![]string {
	return error('native VCS imported dependency ops::tags is unavailable')
}

fn missing_diff_revisions(_ &DependencyContext, _ &Repo, _ &string, _ &string) ![]ChangedFile {
	return error('native VCS imported dependency ops::diff_revisions is unavailable')
}

fn missing_diff_numstat(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ &[]string) ![]FileLineStats {
	return error('native VCS imported dependency ops::diff_numstat is unavailable')
}

fn missing_diff_with_worktree(_ &DependencyContext, _ &Repo, _ &string) ![]ChangedFile {
	return error('native VCS imported dependency ops::diff_with_worktree is unavailable')
}

fn missing_create_staging_patch(_ &DependencyContext, _ &Repo, _ &[]StagingPatchEntry, _ bool, _ &string) !string {
	return error('native VCS imported dependency patch::staging_patch is unavailable')
}

fn missing_create_commits_patch(_ &DependencyContext, _ &Repo, _ &[]string, _ bool) !string {
	return error('native VCS imported dependency patch::commits_patch is unavailable')
}

fn missing_create_revisions_patch(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ &[]string) !string {
	return error('native VCS imported dependency patch::revisions_patch is unavailable')
}

fn missing_patch_preview(_ &DependencyContext, _ &Repo, _ &string) ![]PatchFile {
	return error('native VCS imported dependency patch::preview is unavailable')
}

fn missing_apply_selected_patch(_ &DependencyContext, _ &Repo, _ &string, _ &[]string) !ApplyOutcome {
	return error('native VCS imported dependency patch::apply_selected is unavailable')
}

fn missing_unshelve(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ bool) !ApplyOutcome {
	return error('native VCS imported dependency shelf::unshelve is unavailable')
}

fn missing_merge_sides(_ &DependencyContext, _ &Repo) !MergeSides {
	return error('native VCS imported dependency ops::merge_sides is unavailable')
}

fn missing_resolved_conflicts(_ &DependencyContext, _ &Repo) ![]string {
	return error('native VCS imported dependency conflict_resolution::resolved_paths is unavailable')
}

fn missing_revert_resolved_conflicts(_ &DependencyContext, _ &Repo, _ &[]string) ! {
	return error('native VCS imported dependency conflict_resolution::revert_resolved is unavailable')
}

fn missing_accept_conflict_side(_ &DependencyContext, _ &Repo, _ &[]string, _ ConflictSide) ! {
	return error('native VCS imported dependency conflict_resolution::accept_side is unavailable')
}

fn missing_preview_partial_commit(_ &DependencyContext, _ &Repo, _ &string, _ &PartialCommitFile, _ &TextEncoding) !PartialText {
	return error('native VCS imported dependency write::partial_commit_text is unavailable')
}

fn missing_status_paths(_ &DependencyContext, _ &Repo, _ &[]string) ![]FileStatus {
	return error('native VCS imported dependency status::status_paths is unavailable')
}

fn missing_log(_ &DependencyContext, _ &Repo, _ &LogQuery, _ gitcli.Cancellation) ![]Commit {
	return error('native VCS imported dependency history::log is unavailable')
}

fn missing_delete_branch_restorable(_ &DependencyContext, _ &Repo, _ &string, _ ?TrackingExpectation) !DeletedBranch {
	return error('native VCS imported dependency write::delete_branch_restorable is unavailable')
}

fn missing_stash_push(_ &DependencyContext, _ &Repo, _ ?string, _ bool, _ bool, _ &[]string) ! {
	return error('native VCS imported dependency write::stash_push is unavailable')
}

fn missing_stash_apply(_ &DependencyContext, _ &Repo, _ &string, _ bool, _ bool) !StashApplyOutcome {
	return error('native VCS imported dependency write::stash_apply is unavailable')
}

fn missing_stash_branch(_ &DependencyContext, _ &Repo, _ &string, _ &string) !StashApplyOutcome {
	return error('native VCS imported dependency write::stash_branch is unavailable')
}

fn missing_stash_drop(_ &DependencyContext, _ &Repo, _ u32) ! {
	return error('native VCS imported dependency write::stash_drop is unavailable')
}

fn missing_fetch_with_tags(_ &DependencyContext, _ &Repo, _ ?string, _ FetchTagsMode, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('native VCS imported dependency remotes::fetch_with_tags is unavailable')
}

fn missing_preserve_begin(_ &DependencyContext, _ &Repo, _ &string) !Preservation {
	return error('native VCS imported dependency preserve::around acquisition is unavailable')
}

fn missing_preserve_end(_ &DependencyContext, _ &Repo, _ &Preservation, _ bool) ! {
	return error('native VCS imported dependency preserve::around restoration is unavailable')
}

fn missing_continue_op(_ &DependencyContext, _ &Repo, _ bool, _ EmptyCherryPickAction, _ gitcli.Cancellation, _ gitcli.TextConsumer, _ ResumeOperation) !u32 {
	return error('native VCS imported dependency ops::continue_op is unavailable')
}

fn missing_skip_op(_ &DependencyContext, _ &Repo, _ EmptyCherryPickAction, _ gitcli.Cancellation, _ gitcli.TextConsumer, _ ResumeOperation) !u32 {
	return error('native VCS imported dependency ops::skip_op is unavailable')
}

fn missing_resume(_ &DependencyContext, _ &Repo, _ &[]string, _ EmptyCherryPickAction, _ gitcli.Cancellation, _ gitcli.TextConsumer) !u32 {
	return error('native VCS imported dependency cherry_pick_plan::resume is unavailable')
}

fn missing_push_tag(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ bool, _ gitcli.Cancellation, _ gitcli.TextConsumer) !PushReport {
	return error('native VCS imported dependency ops::push_tag is unavailable')
}

fn missing_numstat_with_worktree(_ &DependencyContext, _ &Repo, _ &string) ![]NumstatEntry {
	return error('native VCS imported dependency ops::numstat_with_worktree is unavailable')
}

fn missing_working_patch(_ &DependencyContext, _ &Repo, _ &[]string, _ bool, _ bool) !WorkingPatch {
	return error('native VCS imported dependency patch::working_patch is unavailable')
}

fn missing_patch_file_diff(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ &string, _ EncodingDetector) !PatchFileDiff {
	return error('native VCS imported dependency patch::file_diff::generate is unavailable')
}

fn missing_apply_patch(_ &DependencyContext, _ &Repo, _ &string, _ &string) !ApplyOutcome {
	return error('native VCS imported dependency patch::apply_for_review is unavailable')
}

fn missing_shelve(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ &[]string) !ShelvedChangeList {
	return error('native VCS imported dependency shelf::shelve is unavailable')
}

fn missing_branches(_ &DependencyContext, _ &Repo) ![]Branch {
	return error('native VCS imported dependency Repo::cached_branches is unavailable')
}

fn missing_line_diff(_ &DependencyContext, _ &Repo, _ &string, _ &string) []LineHunk {
	panic('native VCS imported dependency diff::line_hunks is unavailable')
}

fn missing_partial_patch(_ &DependencyContext, _ &Repo, _ &string, _ &string, _ &string, _ &[]int) string {
	panic('native VCS imported dependency diff::build_partial_patch is unavailable')
}
