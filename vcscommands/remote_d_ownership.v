module vcscommands

pub struct IgnoreOutputErrors {
	inner Output
}

pub fn (o IgnoreOutputErrors) send(text string) ! { o.inner.send(text) or {} }

pub fn vcs_remote(host &Host, window &string, repo ?string, request u64, op RemoteOp, on_output Output, shelf_batch ?string) !Maybe[RemoteOpReport] {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(IgnoreOutputErrors{ inner: on_output })
	recorded := match op {
		RemoteOpPull, RemoteOpPullFrom, RemoteOpUpdateProjectBranch, RemoteOpResetToUpstream {
			?string('Git pull')
		}
		RemoteOpUpdateSubmodule, RemoteOpInitSubmodules { ?string('Git submodule update') }
		RemoteOpSyncSubmodules { ?string('Git submodule sync') }
		RemoteOpPullLfs { ?string('Git LFS pull') }
		else { ?string(none) }
	}
	batch := with_shelf_batch(&p, shelf_batch) or { return err }
	defer { finish_batch_scope(&p, &batch) }
	target := p.at(repo) or { return err }
	p.raw(RepoRequest{ op: .begin_recorded, root: target.root.clone(), recorded: recorded }, &token, &output) or { return err }
	defer { p.primitive(RepoRequest{ op: .end_recorded, root: target.root.clone(), recorded: recorded }) or {} }
	mut q := RepoRequest{ tags_mode: p.config.fetch_tags_mode }
	mut kind := ReportKind.none
	mut suppress_fetch_report := false
	match op {
		RemoteOpFetch {
			if op.background {
				q.op = .fetch_in_background
				q.skip_remotes = op.skip_remotes.clone()
				kind = .fetch
				suppress_fetch_report = !op.report
			} else if op.report {
				q.op = .fetch_report
				kind = .fetch
			} else {
				q.op = .fetch_with_tags
			}
		}
		RemoteOpFetchRemote {
			q.op = if op.report { .fetch_report } else { .fetch_with_tags }
			q.optional_remote = op.remote.clone()
			if op.report { kind = .fetch }
		}
		RemoteOpFetchPushTarget {
			q.op = .fetch_push_target
			q.selection = op.selection.clone()
		}
		RemoteOpUnshallow { q.op = .unshallow_with_tags }
		RemoteOpPull {
			q.op = .pull_checked_branch_with_tags
			q.rebase = op.rebase
			q.optional_branch = op.expected_branch
		}
		RemoteOpUpdateProjectBranch {
			q.op = .pull_for_project_update
			q.rebase = op.rebase
		}
		RemoteOpUpdateSubmodule {
			parent := p.at(op.parent.clone()) or { return err }
			q.op = .update_from_superproject
			q.parent_repo = parent
		}
		RemoteOpPullLfs { q.op = .pull_lfs }
		RemoteOpInitSubmodules { q.op = .init_submodules }
		RemoteOpSyncSubmodules { q.op = .sync_submodules }
		RemoteOpResetToUpstream { q.op = .reset_to_upstream_with_tags }
		RemoteOpPush {
			q.op = .push_with
			q.push_options = PushOptions{ force_with_lease: op.force_with_lease, force: op.force, set_upstream: op.set_upstream, tags: op.tags, no_verify: op.no_verify }
			kind = .push
		}
		RemoteOpPushSelected {
			q.op = .push_selected
			q.selection = op.selection.clone()
			q.inspected = op.inspected
			q.push_options = PushOptions{ force_with_lease: op.force_with_lease, set_upstream: op.set_upstream, tags: op.tags, no_verify: op.no_verify }
			kind = .push
		}
		RemoteOpForcePushRejected {
			q.op = .force_push_rejected
			q.divergence = op.divergence.clone()
			q.tags = op.tags
			q.no_verify = op.no_verify
			kind = .push
		}
		RemoteOpDeleteBranch {
			q.op = .delete_remote_branch
			q.branch = op.branch.clone()
		}
		RemoteOpPushBranch {
			q.op = .push_branch_to
			q.branch = op.branch.clone()
			q.push_branch_options = PushBranchOptions{ revision: op.revision, target: op.target, remote: op.remote, force_with_lease: op.force_with_lease, force: op.force, set_upstream: op.set_upstream, no_verify: op.no_verify }
			kind = .push
		}
		RemoteOpPushTag {
			q.op = .push_tag
			q.tag = op.tag.clone()
			q.remote = op.remote.clone()
			kind = .push
		}
		RemoteOpDeleteRemoteTag {
			q.op = .delete_remote_tag
			q.tag = op.tag.clone()
			q.remote = op.remote.clone()
		}
		RemoteOpDeleteTagOnRemotes {
			q.op = .delete_tag_on_remotes
			q.deleted_tag = op.deleted.clone()
		}
		RemoteOpPullFrom {
			q.op = .pull_from
			q.remote = op.remote.clone()
			q.branches = op.branches.clone()
			q.optional_rebase = op.rebase
			q.merge_options = op.options.clone()
		}
	}
	reply := p.invoke(&target, none, q, &token, &output) or { return err }
	match kind {
		.none { return Maybe[RemoteOpReport]{} }
		.push {
			return some(RemoteOpReport(RemoteOpReportPush{ value: reply.push_report.clone() }))
		}
		.fetch {
			if suppress_fetch_report {
				for result in reply.fetch_report.remotes {
					if e := result.error { return e.clone() }
				}
				return Maybe[RemoteOpReport]{}
			}
			return some(RemoteOpReport(RemoteOpReportFetch{ value: reply.fetch_report.clone() }))
		}
	}
}

enum ReportKind {
	none
	push
	fetch
}

pub fn vcs_operation(host &Host, window &string, repo ?string, request u64, op GitOperation, on_output Output) !Maybe[GitOperationResult] {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_request(request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(IgnoreOutputErrors{ inner: on_output })
	empty_action := host.cell.get().empty_action
	shelf_batch := match op {
		GitOperationCheckoutRebase { op.shelf_batch }
		GitOperationRebaseBranch { op.shelf_batch }
		else { ?string(none) }
	}
	batch := with_shelf_batch(&p, shelf_batch) or { return err }
	defer { finish_batch_scope(&p, &batch) }
	recorded := match op {
		GitOperationCherryPick { ?string('Git cherry-pick') }
		GitOperationRevert { ?string('Git revert') }
		GitOperationReset { ?string('Git reset') }
		GitOperationInteractiveRebase, GitOperationCheckoutRebase, GitOperationRebaseBranch {
			?string('Git rebase')
		}
		GitOperationDropCommitChanges { ?string('Git drop selected changes') }
		else { ?string(none) }
	}
	target := p.at(repo) or { return err }
	p.raw(RepoRequest{ op: .begin_recorded, root: target.root.clone(), recorded: recorded }, &token, &output) or { return err }
	defer { p.primitive(RepoRequest{ op: .end_recorded, root: target.root.clone(), recorded: recorded }) or {} }
	mut q := RepoRequest{ empty_action: empty_action }
	mut result_kind := OperationResultKind.none
	match op {
		GitOperationContinue {
			q.op = .continue_operation_with
			result_kind = .empty_count
		}
		GitOperationStageAndContinue {
			q.op = .continue_operation_with
			q.stage = true
			result_kind = .empty_count
		}
		GitOperationContinueReviewedApply {
			q.op = .continue_reviewed_apply
			q.checkpoint = op.checkpoint.clone()
			q.message = op.message.clone()
			q.apply_commit_options = op.options.clone()
			result_kind = .empty_count
		}
		GitOperationFinishMerge {
			q.op = .finish_merge
			q.optional_branch = op.branch
			q.head = op.head.clone()
			q.target = op.target.clone()
		}
		GitOperationAbort {
			check_rebase_state(&p, &target, op.expected_rebase, &token, &output) or { return err }
			q.op = .abort_expected_operation
			q.expected = op.expected
		}
		GitOperationSkip {
			q.op = .skip_operation_with
			result_kind = .empty_count
		}
		GitOperationCherryPick {
			q.op = .cherry_pick_with_options
			q.commits = op.commits.clone()
			q.cherry_pick_options = CherryPickOptions{ record_origin: op.record_origin, record_origin_for: op.record_origin_for.clone(), empty_action: empty_action }
			result_kind = .empty_count
		}
		GitOperationRevert {
			q.op = .revert
			q.commits = op.commits.clone()
		}
		GitOperationReset {
			q.op = .reset
			q.commit = op.commit.clone()
			q.reset_mode = op.mode
		}
		GitOperationInteractiveRebase {
			q.op = .interactive_rebase
			q.optional_base = op.base
			q.rebase_entries = op.entries.clone()
		}
		GitOperationCheckoutRebase {
			q.op = .checkout_rebase
			q.checkout_rebase_plan = op.plan.clone()
			result_kind = .rebased
		}
		GitOperationRebaseBranch {
			q.op = .rebase_branch
			q.branch_rebase_plan = op.plan.clone()
			result_kind = .rebased
		}
		GitOperationDropCommitChanges {
			q.op = .drop_commit_changes
			q.commit = op.commit.clone()
			q.expected_head = op.expected_head.clone()
			q.paths = op.paths.clone()
			result_kind = .rewritten
		}
	}
	r := p.invoke(&target, none, q, &token, &output) or { return err }
	match result_kind {
		.none { return Maybe[GitOperationResult]{} }
		.empty_count {
			if r.count == 0 { return Maybe[GitOperationResult]{} }
			return some(GitOperationResult(GitOperationResultEmptyCherryPicks{ empty_cherry_picks: r.count, action: empty_action }))
		}
		.rebased {
			return some(GitOperationResult(GitOperationResultRebased{ rebased: r.history_tip.clone() }))
		}
		.rewritten {
			return some(GitOperationResult(GitOperationResultRewritten{ value: r.rewritten_commit.clone() }))
		}
	}
}

enum OperationResultKind {
	none
	empty_count
	rebased
	rewritten
}
