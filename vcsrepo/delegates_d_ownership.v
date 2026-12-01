// Facades for direct delegations in the selected Rust file.
// Missing implementations are restricted to the imported sibling modules.
module vcsrepo

import gitcli

// L1165:finish_shelf_batch: preserve::finish_batch
pub fn (repo &Repo) finish_shelf_batch(batch &string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.finish_shelf_batch(&dependencies.context, repo, batch) or { return err }
}

// L1202:status: status::status
pub fn (repo &Repo) status() ![]FileStatus {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.status(&dependencies.context, repo) or { return err }
}

// L1206:ignored_files: status::ignored_files
pub fn (repo &Repo) ignored_files() ![]FileStatus {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.ignored_files(&dependencies.context, repo) or { return err }
}

// L1226:branch_info: refs::branch_info
pub fn (repo &Repo) branch_info() !BranchInfo {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.branch_info(&dependencies.context, repo) or { return err }
}

// L1274:stage_hunks: write::stage_hunks
pub fn (repo &Repo) stage_hunks(path &string, current &string, selected &[]int, encoding &TextEncoding) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.stage_hunks(&dependencies.context, repo, path, current, selected, encoding) or { return err }
}

// L1337:blame_with_options: write::blame
pub fn (repo &Repo) blame_with_options(path &string, current_text ?string, revision ?string, encoding &TextEncoding, options &GitAnnotateSettings) ![]BlameLine {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.blame_with_options(&dependencies.context, repo, path, current_text, revision, encoding, options) or { return err }
}

// L1350:ignore_blame_revision: write::ignore_blame_revision
pub fn (repo &Repo) ignore_blame_revision(commit &string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.ignore_blame_revision(&dependencies.context, repo, commit) or { return err }
}

// L1356:block_history: block_history::block_history
pub fn (repo &Repo) block_history(path &string, current_text ?string, lines LineRange, encoding &TextEncoding, cancel gitcli.Cancellation) !BlockHistory {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.block_history(&dependencies.context, repo, path, current_text, lines, encoding, cancel) or { return err }
}

// L1371:block_history_summary: block_history::summary
pub fn (repo &Repo) block_history_summary(path &string, current_text ?string, lines LineRange, encoding &TextEncoding, cancel gitcli.Cancellation) !BlockHistorySummary {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.block_history_summary(&dependencies.context, repo, path, current_text, lines, encoding, cancel) or { return err }
}

// L1383:block_history_revisions: block_history::revisions
pub fn (repo &Repo) block_history_revisions(path &string, anchor &BlockHistoryAnchor, index u32, commits &[]string, encoding &TextEncoding, cancel gitcli.Cancellation) ![]BlockRevision {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.block_history_revisions(&dependencies.context, repo, path, anchor, index, commits, encoding, cancel) or { return err }
}

// L1397:block_history_revisions_at: block_history::revisions_at
pub fn (repo &Repo) block_history_revisions_at(spots &[]BlockRevisionSpot, encoding &TextEncoding, cancel gitcli.Cancellation) ![]BlockRevision {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.block_history_revisions_at(&dependencies.context, repo, spots, encoding, cancel) or { return err }
}

// L1422:not_cherry_picked: history::not_cherry_picked
pub fn (repo &Repo) not_cherry_picked(source &string, target &string, cancel gitcli.Cancellation) !Maybe[[]string] {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.not_cherry_picked(&dependencies.context, repo, source, target, cancel) or { return err }
}

// L1582:commit_files: history::commit_files
pub fn (repo &Repo) commit_files(commit &string) ![]ChangedFile {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.commit_files(&dependencies.context, repo, commit) or { return err }
}

// L1588:commits_changes: history::commits_changes
pub fn (repo &Repo) commits_changes(commits &[]string) ![]RevisionChange {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.commits_changes(&dependencies.context, repo, commits) or { return err }
}

// L1593:commit_selection_changes: history::commit_selection_changes
pub fn (repo &Repo) commit_selection_changes(commits &[]string, cancel gitcli.Cancellation) ![]RevisionChange {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.commit_selection_changes(&dependencies.context, repo, commits, cancel) or { return err }
}

// L1608:stashes: refs::stashes
pub fn (repo &Repo) stashes() ![]Stash {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.stashes(&dependencies.context, repo) or { return err }
}

// L1640:diff_text: write::diff_text
pub fn (repo &Repo) diff_text(path &string, staged bool, encoding &TextEncoding) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.diff_text(&dependencies.context, repo, path, staged, encoding) or { return err }
}

// L1681:stage: write::stage
pub fn (repo &Repo) stage(paths &[]string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.stage(&dependencies.context, repo, paths) or { return err }
}

// L1685:stage_without_content: write::stage_without_content
pub fn (repo &Repo) stage_without_content(paths &[]string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.stage_without_content(&dependencies.context, repo, paths) or { return err }
}

// L1689:unstage: write::unstage
pub fn (repo &Repo) unstage(paths &[]string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.unstage(&dependencies.context, repo, paths) or { return err }
}

// L1694:restore_unstaged: write::restore_unstaged
pub fn (repo &Repo) restore_unstaged(paths &[]string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.restore_unstaged(&dependencies.context, repo, paths) or { return err }
}

// L1700:stage_patch: write::stage_patch
pub fn (repo &Repo) stage_patch(patch &string, encoding EncodingResolver) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.stage_patch(&dependencies.context, repo, patch, encoding) or { return err }
}

// L1735:discard: write::discard
pub fn (repo &Repo) discard(paths &[]string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.discard(&dependencies.context, repo, paths) or { return err }
}

// L1747:commit_with: write::commit
pub fn (repo &Repo) commit_with(message &string, options &CommitOptions, encoding EncodingResolver) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.commit_with(&dependencies.context, repo, message, options, encoding) or { return err }
}

// L1757:keep_amend_commit: commit_rewrite::keep_amend
pub fn (repo &Repo) keep_amend_commit(commit &string) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.keep_amend_commit(&dependencies.context, repo, commit) or { return err }
}

// L1772:commit_crlf_paths: write::commit_crlf_paths
pub fn (repo &Repo) commit_crlf_paths(paths &[]string, options &CommitOptions, encoding EncodingResolver, cancel gitcli.Cancellation) ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.commit_crlf_paths(&dependencies.context, repo, paths, options, encoding, cancel) or { return err }
}

// L1783:commit_large_files: write::commit_large_files
pub fn (repo &Repo) commit_large_files(paths &[]string, options &CommitOptions, limit u64, encoding EncodingResolver, cancel gitcli.Cancellation) ![]LargeCommitFile {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.commit_large_files(&dependencies.context, repo, paths, options, limit, encoding, cancel) or { return err }
}

// L1796:pending_changes: write::pending_changes
pub fn (repo &Repo) pending_changes(options &CommitOptions, max_bytes int, encoding EncodingResolver) ![]PendingChange {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.pending_changes(&dependencies.context, repo, options, max_bytes, encoding) or { return err }
}

// L1808:checkout: write::checkout
pub fn (repo &Repo) checkout(branch &string, create bool) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.checkout(&dependencies.context, repo, branch, create) or { return err }
}

// L1816:checkout_with: write::checkout_with
pub fn (repo &Repo) checkout_with(branch &string, create bool, options &CheckoutOptions) !CheckoutOutcome {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.checkout_with(&dependencies.context, repo, branch, create, options) or { return err }
}

// L1822:checkout_affected_files: write::checkout_affected_files
pub fn (repo &Repo) checkout_affected_files(branch &string) ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.checkout_affected_files(&dependencies.context, repo, branch) or { return err }
}

// L1862:create_branch_with: write::create_branch
pub fn (repo &Repo) create_branch_with(name &string, start ?string, checkout ?CheckoutOptions, overwrite bool, expected_tip ?string) !BranchCreationOutcome {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.create_branch_with(&dependencies.context, repo, name, start, checkout, overwrite, expected_tip) or { return err }
}

// L1874:undo_branch_creation: write::undo_branch_creation
pub fn (repo &Repo) undo_branch_creation(name &string, created &BranchCreation, previous_head ?HistoryTip) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.undo_branch_creation(&dependencies.context, repo, name, created, previous_head) or { return err }
}

// L1886:undo_commit: write::undo_commit
pub fn (repo &Repo) undo_commit(commit &string) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.undo_commit(&dependencies.context, repo, commit) or { return err }
}

// L1892:reword: commit_rewrite::reword
pub fn (repo &Repo) reword(commit &string, message &string) !HeadChange {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.reword(&dependencies.context, repo, commit, message) or { return err }
}

// L1898:extract_commit_changes: commit_rewrite::extract
pub fn (repo &Repo) extract_commit_changes(commit &string, expected_head &HistoryTip, paths &[]string, message &string) !RewrittenCommit {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.extract_commit_changes(&dependencies.context, repo, commit, expected_head, paths, message) or { return err }
}

// L1910:drop_commit_changes: commit_rewrite::drop_changes
pub fn (repo &Repo) drop_commit_changes(commit &string, expected_head &HistoryTip, paths &[]string, cancel gitcli.Cancellation, out gitcli.TextConsumer) !RewrittenCommit {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.drop_commit_changes(&dependencies.context, repo, commit, expected_head, paths, cancel, out) or { return err }
}

// L1927:restore_head_on_branch: write::restore_head
pub fn (repo &Repo) restore_head_on_branch(before &string, after &string, branch ?string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.restore_head_on_branch(&dependencies.context, repo, before, after, branch) or { return err }
}

// L1932:restore_rebase_checkout: write::restore_rebase_checkout
pub fn (repo &Repo) restore_rebase_checkout(before &string, after &string, branch &string, checkout &HistoryTip) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.restore_rebase_checkout(&dependencies.context, repo, before, after, branch, checkout) or { return err }
}

// L1944:delete_branch: write::delete_branch
pub fn (repo &Repo) delete_branch(branch &string, force bool) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.delete_branch(&dependencies.context, repo, branch, force) or { return err }
}

// L1961:delete_merged_branch: write::delete_merged_branch
pub fn (repo &Repo) delete_merged_branch(branch &string, expected_tip &string) !DeletedBranch {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.delete_merged_branch(&dependencies.context, repo, branch, expected_tip) or { return err }
}

// L1966:restore_branch: write::restore_branch
pub fn (repo &Repo) restore_branch(deleted &DeletedBranch) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.restore_branch(&dependencies.context, repo, deleted) or { return err }
}

// L1972:rename_branch: write::rename_branch
pub fn (repo &Repo) rename_branch(from_ &string, to &string, unset_upstream bool) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.rename_branch(&dependencies.context, repo, from_, to, unset_upstream) or { return err }
}

// L1979:merge: write::merge
pub fn (repo &Repo) merge(branch &string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.merge(&dependencies.context, repo, branch) or { return err }
}

// L1984:rebase: write::rebase
pub fn (repo &Repo) rebase(onto &string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.rebase(&dependencies.context, repo, onto) or { return err }
}

// L1989:rebase_branch: write::rebase_branch
pub fn (repo &Repo) rebase_branch(plan &BranchRebasePlan, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !HistoryTip {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.rebase_branch(&dependencies.context, repo, plan, cancel, on_output) or { return err }
}

// L1999:checkout_rebase: write::checkout_rebase
pub fn (repo &Repo) checkout_rebase(plan &CheckoutRebasePlan, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !HistoryTip {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.checkout_rebase(&dependencies.context, repo, plan, cancel, on_output) or { return err }
}

// L2035:unstash_selected: write::unstash_selected
pub fn (repo &Repo) unstash_selected(stash &Stash, pop bool, reinstate_index bool, branch ?string) !StashApplyResult {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.unstash_selected(&dependencies.context, repo, stash, pop, reinstate_index, branch) or { return err }
}

// L2052:drop_selected_stash: write::drop_selected_stash
pub fn (repo &Repo) drop_selected_stash(stash &Stash) !u32 {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.drop_selected_stash(&dependencies.context, repo, stash) or { return err }
}

// L2064:delete_remote_branch: write::delete_remote_branch
pub fn (repo &Repo) delete_remote_branch(branch &string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.delete_remote_branch(&dependencies.context, repo, branch, cancel, on_output) or { return err }
}

// L2203:push_with: write::push
pub fn (repo &Repo) push_with(options &PushOptions, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !PushReport {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.push_with(&dependencies.context, repo, options, cancel, on_output) or { return err }
}

// L2213:push_selected: write::push_selected
pub fn (repo &Repo) push_selected(selection &PushSelection, inspected ?PushInspection, options &PushOptions, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !PushReport {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.push_selected(&dependencies.context, repo, selection, inspected, options, cancel, on_output) or { return err }
}

// L2225:force_push_rejected: write::force_push_rejected
pub fn (repo &Repo) force_push_rejected(divergence &PushDivergence, tags ?PushTags, no_verify bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !PushReport {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.force_push_rejected(&dependencies.context, repo, divergence, tags, no_verify, cancel, on_output) or { return err }
}

// L2238:has_hook: write::has_hook
pub fn (repo &Repo) has_hook(name &string) !bool {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.has_hook(&dependencies.context, repo, name) or { return err }
}

// L2265:push_branch_to: write::push_branch
pub fn (repo &Repo) push_branch_to(branch &string, options &PushBranchOptions, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !PushReport {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.push_branch_to(&dependencies.context, repo, branch, options, cancel, on_output) or { return err }
}

// L2281:reset_to_upstream_with_tags: write::reset_to_upstream
pub fn (repo &Repo) reset_to_upstream_with_tags(tags FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.reset_to_upstream_with_tags(&dependencies.context, repo, tags, cancel, on_output) or { return err }
}

// L2301:update_branches_with_tags: write::update_branches
pub fn (repo &Repo) update_branches_with_tags(branches &[]string, tags FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ![]BranchUpdate {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.update_branches_with_tags(&dependencies.context, repo, branches, tags, cancel, on_output) or { return err }
}

// L2336:finish_merge: ops::finish_merge
pub fn (repo &Repo) finish_merge(branch ?string, head &string, target &string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.finish_merge(&dependencies.context, repo, branch, head, target, cancel, on_output) or { return err }
}

// L2351:abort_expected_operation: ops::abort_op
pub fn (repo &Repo) abort_expected_operation(expected ?string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.abort_expected_operation(&dependencies.context, repo, expected, cancel, on_output) or { return err }
}

// L2406:cherry_pick_with_options: cherry_pick_plan::start
pub fn (repo &Repo) cherry_pick_with_options(commits &[]string, options &CherryPickOptions, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !u32 {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.cherry_pick_with_options(&dependencies.context, repo, commits, options, cancel, on_output) or { return err }
}

// L2417:revert: ops::revert
pub fn (repo &Repo) revert(commits &[]string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.revert(&dependencies.context, repo, commits, cancel, on_output) or { return err }
}

// L2424:interactive_rebase: ops::interactive_rebase
pub fn (repo &Repo) interactive_rebase(base ?string, entries &[]RebaseEntry, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.interactive_rebase(&dependencies.context, repo, base, entries, cancel, on_output) or { return err }
}

// L2435:reset: ops::reset
pub fn (repo &Repo) reset(commit &string, mode ResetMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.reset(&dependencies.context, repo, commit, mode, cancel, on_output) or { return err }
}

// L2446:create_tag: ops::create_tag
pub fn (repo &Repo) create_tag(name &string, commit &string, message ?string, force bool) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.create_tag(&dependencies.context, repo, name, commit, message, force) or { return err }
}

// L2451:delete_tag: ops::delete_tag
pub fn (repo &Repo) delete_tag(name &string) !DeletedTag {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.delete_tag(&dependencies.context, repo, name) or { return err }
}

// L2456:restore_tag: ops::restore_tag
pub fn (repo &Repo) restore_tag(deleted &DeletedTag) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.restore_tag(&dependencies.context, repo, deleted) or { return err }
}

// L2483:delete_tag_on_remotes: ops::delete_tag_on_remotes
pub fn (repo &Repo) delete_tag_on_remotes(deleted &DeletedTag, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.delete_tag_on_remotes(&dependencies.context, repo, deleted, cancel, on_output) or { return err }
}

// L2492:tags: ops::tags
pub fn (repo &Repo) tags() ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.tags(&dependencies.context, repo) or { return err }
}

// L2497:diff_revisions: ops::diff_revisions
pub fn (repo &Repo) diff_revisions(from_ &string, to &string) ![]ChangedFile {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.diff_revisions(&dependencies.context, repo, from_, to) or { return err }
}

// L2503:diff_numstat: ops::diff_numstat
pub fn (repo &Repo) diff_numstat(from_ &string, to &string, paths &[]string) ![]FileLineStats {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.diff_numstat(&dependencies.context, repo, from_, to, paths) or { return err }
}

// L2508:diff_with_worktree: ops::diff_with_worktree
pub fn (repo &Repo) diff_with_worktree(rev &string) ![]ChangedFile {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.diff_with_worktree(&dependencies.context, repo, rev) or { return err }
}

// L2528:create_staging_patch: patch::staging_patch
pub fn (repo &Repo) create_staging_patch(entries &[]StagingPatchEntry, reverse bool, prefix &string) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.create_staging_patch(&dependencies.context, repo, entries, reverse, prefix) or { return err }
}

// L2538:create_commits_patch: patch::commits_patch
pub fn (repo &Repo) create_commits_patch(commits &[]string, reverse bool) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.create_commits_patch(&dependencies.context, repo, commits, reverse) or { return err }
}

// L2543:create_revisions_patch: patch::revisions_patch
pub fn (repo &Repo) create_revisions_patch(before &string, after &string, paths &[]string) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.create_revisions_patch(&dependencies.context, repo, before, after, paths) or { return err }
}

// L2547:patch_preview: patch::preview
pub fn (repo &Repo) patch_preview(patch &string) ![]PatchFile {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.patch_preview(&dependencies.context, repo, patch) or { return err }
}

// L2566:apply_selected_patch: patch::apply_selected
pub fn (repo &Repo) apply_selected_patch(patch &string, paths &[]string) !ApplyOutcome {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.apply_selected_patch(&dependencies.context, repo, patch, paths) or { return err }
}

// L2576:unshelve: shelf::unshelve
pub fn (repo &Repo) unshelve(shelf_dir &string, id &string, remove bool) !ApplyOutcome {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.unshelve(&dependencies.context, repo, shelf_dir, id, remove) or { return err }
}

// L2582:merge_sides: ops::merge_sides
pub fn (repo &Repo) merge_sides() !MergeSides {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.merge_sides(&dependencies.context, repo) or { return err }
}

// L2588:resolved_conflicts: conflict_resolution::resolved_paths
pub fn (repo &Repo) resolved_conflicts() ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	return dependencies.resolved_conflicts(&dependencies.context, repo) or { return err }
}

// L2594:revert_resolved_conflicts: conflict_resolution::revert_resolved
pub fn (repo &Repo) revert_resolved_conflicts(paths &[]string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.revert_resolved_conflicts(&dependencies.context, repo, paths) or { return err }
}

// L2599:accept_conflict_side: conflict_resolution::accept_side
pub fn (repo &Repo) accept_conflict_side(paths &[]string, side ConflictSide) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	dependencies.accept_conflict_side(&dependencies.context, repo, paths, side) or { return err }
}
