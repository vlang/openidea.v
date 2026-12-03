module vcswrite

import gitcli
import sync.arc
import vcsrepo

struct WriterContext implements Drop {
mut:
	services arc.Arc[Services]
}

fn (_ WriterContext) description() string { return 'native rank 22 writer services' }

fn (mut context WriterContext) drop() { context.services.drop() }

// Installs native non-encoding writes; use new_writer for the complete codec contract.
pub fn dependencies(services Services) vcsrepo.Dependencies {
	return vcsrepo.Dependencies{
		context:                     WriterContext{ services: arc.new(services) }
		ignore_blame_revision:       bridge_ignore_blame_revision
		stage:                       bridge_stage
		stage_without_content:       bridge_stage_without_content
		unstage:                     bridge_unstage
		restore_unstaged:            bridge_restore_unstaged
		discard:                     bridge_discard
		checkout:                    bridge_checkout
		checkout_with:               bridge_checkout_with
		checkout_affected_files:     bridge_checkout_affected_files
		create_branch_with:          bridge_create_branch_with
		undo_branch_creation:        bridge_undo_branch_creation
		undo_commit:                 bridge_undo_commit
		restore_head_on_branch:      bridge_restore_head_on_branch
		restore_rebase_checkout:     bridge_restore_rebase_checkout
		delete_branch:               bridge_delete_branch
		delete_merged_branch:        bridge_delete_merged_branch
		restore_branch:              bridge_restore_branch
		rename_branch:               bridge_rename_branch
		merge:                       bridge_merge
		rebase:                      bridge_rebase
		rebase_branch:               bridge_rebase_branch
		checkout_rebase:             bridge_checkout_rebase
		unstash_selected:            bridge_unstash_selected
		drop_selected_stash:         bridge_drop_selected_stash
		delete_remote_branch:        bridge_delete_remote_branch
		push_with:                   bridge_push_with
		push_selected:               bridge_push_selected
		force_push_rejected:         bridge_force_push_rejected
		has_hook:                    bridge_has_hook
		push_branch_to:              bridge_push_branch_to
		reset_to_upstream_with_tags: bridge_reset_to_upstream_with_tags
		update_branches_with_tags:   bridge_update_branches_with_tags
		delete_branch_restorable:    bridge_delete_branch_restorable
		stash_push:                  bridge_stash_push
		stash_apply:                 bridge_stash_apply
		stash_branch:                bridge_stash_branch
		stash_drop:                  bridge_stash_drop
	}
}

fn writer_from(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo) !Repo {
	if context is WriterContext {
		return Repo{ base: repository.clone(), services: context.services.clone() }
	}
	return error('writer services are not installed in this repository')
}

fn bridge_ignore_blame_revision(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, commit &string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	ignore_blame_revision(&writer, commit)!
}

fn bridge_stage(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, paths &[]string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	stage(&writer, paths)!
}

fn bridge_stage_without_content(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, paths &[]string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	stage_without_content(&writer, paths)!
}

fn bridge_unstage(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, paths &[]string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	unstage(&writer, paths)!
}

fn bridge_restore_unstaged(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, paths &[]string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	restore_unstaged(&writer, paths)!
}

fn bridge_discard(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, paths &[]string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	discard(&writer, paths)!
}

fn bridge_checkout(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string, create bool) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	checkout(&writer, branch, create)!
}

fn bridge_checkout_with(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string, create bool, options &vcsrepo.CheckoutOptions) !vcsrepo.CheckoutOutcome {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return checkout_with(&writer, branch, create, options) or { return err }
}

fn bridge_checkout_affected_files(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string) ![]string {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return checkout_affected_files(&writer, branch) or { return err }
}

fn bridge_create_branch_with(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, name &string, start ?string, checkout ?vcsrepo.CheckoutOptions, overwrite bool, expected_tip ?string) !vcsrepo.BranchCreationOutcome {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return create_branch(&writer, name, start, checkout, overwrite, expected_tip) or { return err }
}

fn bridge_undo_branch_creation(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, name &string, created &vcsrepo.BranchCreation, previous_head ?vcsrepo.HistoryTip) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	undo_branch_creation(&writer, name, created, previous_head)!
}

fn bridge_undo_commit(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, commit &string) !string {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return undo_commit(&writer, commit) or { return err }
}

fn bridge_restore_head_on_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, before &string, after &string, branch ?string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	restore_head(&writer, before, after, branch)!
}

fn bridge_restore_rebase_checkout(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, before &string, after &string, branch &string, checkout &vcsrepo.HistoryTip) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	restore_rebase_checkout(&writer, before, after, branch, checkout)!
}

fn bridge_delete_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string, force bool) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	delete_branch(&writer, branch, force)!
}

fn bridge_delete_merged_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string, expected_tip &string) !vcsrepo.DeletedBranch {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return delete_merged_branch(&writer, branch, expected_tip) or { return err }
}

fn bridge_restore_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, deleted &vcsrepo.DeletedBranch) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	restore_branch(&writer, deleted)!
}

fn bridge_rename_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, from_ &string, to &string, unset_upstream bool) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	rename_branch(&writer, from_, to, unset_upstream)!
}

fn bridge_merge(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	merge(&writer, branch)!
}

fn bridge_rebase(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, onto &string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	rebase(&writer, onto)!
}

fn bridge_rebase_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, plan &vcsrepo.BranchRebasePlan, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !vcsrepo.HistoryTip {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return rebase_branch(&writer, plan, cancel, on_output) or { return err }
}

fn bridge_checkout_rebase(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, plan &vcsrepo.CheckoutRebasePlan, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !vcsrepo.HistoryTip {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return checkout_rebase(&writer, plan, cancel, on_output) or { return err }
}

fn bridge_unstash_selected(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, stash &vcsrepo.Stash, pop bool, reinstate_index bool, branch ?string) !vcsrepo.StashApplyResult {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return unstash_selected(&writer, stash, pop, reinstate_index, branch) or { return err }
}

fn bridge_drop_selected_stash(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, stash &vcsrepo.Stash) !u32 {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return drop_selected_stash(&writer, stash) or { return err }
}

fn bridge_delete_remote_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	delete_remote_branch(&writer, branch, cancel, on_output)!
}

fn bridge_push_with(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, options &vcsrepo.PushOptions, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !vcsrepo.PushReport {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return push(&writer, options, cancel, on_output) or { return err }
}

fn bridge_push_selected(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, selection &vcsrepo.PushSelection, inspected ?vcsrepo.PushInspection, options &vcsrepo.PushOptions, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !vcsrepo.PushReport {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return push_selected(&writer, selection, inspected, options, cancel, on_output) or { return err }
}

fn bridge_force_push_rejected(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, divergence &vcsrepo.PushDivergence, tags ?vcsrepo.PushTags, no_verify bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !vcsrepo.PushReport {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return force_push_rejected(&writer, divergence, tags, no_verify, cancel, on_output) or { return err }
}

fn bridge_has_hook(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, name &string) !bool {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return has_hook(&writer, name) or { return err }
}

fn bridge_push_branch_to(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string, options &vcsrepo.PushBranchOptions, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !vcsrepo.PushReport {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return push_branch(&writer, branch, options, cancel, on_output) or { return err }
}

fn bridge_reset_to_upstream_with_tags(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, tags vcsrepo.FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	reset_to_upstream(&writer, tags, cancel, on_output)!
}

fn bridge_update_branches_with_tags(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branches &[]string, tags vcsrepo.FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ![]vcsrepo.BranchUpdate {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return update_branches(&writer, branches, tags, cancel, on_output) or { return err }
}

fn bridge_delete_branch_restorable(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, branch &string, expected ?vcsrepo.TrackingExpectation) !vcsrepo.DeletedBranch {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return delete_branch_restorable(&writer, branch, expected) or { return err }
}

fn bridge_stash_push(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, message ?string, include_untracked bool, keep_index bool, paths &[]string) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	stash_push(&writer, message, include_untracked, keep_index, paths)!
}

fn bridge_stash_apply(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, reference &string, pop bool, reinstate_index bool) !vcsrepo.StashApplyOutcome {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return stash_apply(&writer, reference, pop, reinstate_index) or { return err }
}

fn bridge_stash_branch(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, reference &string, branch &string) !vcsrepo.StashApplyOutcome {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	return stash_branch(&writer, reference, branch) or { return err }
}

fn bridge_stash_drop(context &vcsrepo.DependencyContext, repository &vcsrepo.Repo, index u32) ! {
	mut writer := writer_from(context, repository)!
	defer { writer.drop() }
	stash_drop(&writer, index)!
}
