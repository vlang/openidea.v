module vcswrite

import gitcli
import vcsrepo

pub fn merge(r &Repo, branch &string) ! {
	borrowed_literal_1 := 'Local changes saved before merge'

	checked := check_rev(branch)!
	name := unambiguous_branch_name(r, &checked)
	data := ActionData{ args: ['merge', '--no-edit', name] }
	_ = preserve_around(r, &borrowed_literal_1, run_action, &data)!
}

fn run_action(r &Repo, data &ActionData) !ActionResult {
	_ = run(r, data.args.clone(), []u8{})!
	return ActionResult{}
}

pub enum MergeKind {
	done
	conflicts
	already_up_to_date
	squashed
	ready_to_commit
	local_changes
}

pub struct MergeOutcome implements IClone {
pub:
	kind  MergeKind
	files []string
}

pub struct MergeOptions {
pub:
	squash    bool
	no_commit bool
}

pub fn merge_attempt(r &Repo, args &[]string, options &MergeOptions, smart bool) !MergeOutcome {
	borrowed_literal_1 := 'Local changes saved before merge'

	if !smart { return merge_attempt_once(r, args, options) or { return err } }
	preserve_save(r, &borrowed_literal_1)!
	result := merge_attempt_once(r, args, options) or {
		original := err
		preserve_restore(r) or {}
		return original
	}
	if result.kind == .conflicts { return result }
	preserve_restore(r) or {
		original := err
		files := unmerged_paths(r)!
		if files.len > 0 { return MergeOutcome{ kind: .conflicts } }
		return original
	}
	return result
}

fn merge_attempt_once(r &Repo, args &[]string, options &MergeOptions) !MergeOutcome {
	out := raw(r, args.clone(), []u8{})!
	stdout := out.stdout_str()
	stderr := lossy(&out.stderr)
	mut lines := rust_lines(stdout.clone())
	lines << rust_lines(stderr.clone())
	conflicts := lines.any(it.starts_with('CONFLICT (') || it.contains('Applying autostash resulted in conflicts'))
	if conflicts {
		files := unmerged_paths(r)!
		if files.len > 0 { return MergeOutcome{ kind: .conflicts } }
	}
	if out.success() {
		if lines.any(it.trim_right('.') in ['Already up to date', 'Already up-to-date',
			'Already up to date. (nothing to squash)']) {
			return MergeOutcome{ kind: .already_up_to_date }
		}
		if options.squash { return MergeOutcome{ kind: .squashed } }
		if options.no_commit && r.operation()! == 'merge' {
			return MergeOutcome{ kind: .ready_to_commit }
		}
		return MergeOutcome{}
	}
	files := merge_overwritten_files(r, &stderr)!
	if files.values.len > 0 {
		return MergeOutcome{ kind: .local_changes, files: files.values[0].clone() }
	}
	return failure(&out, args.clone())
}

const header = 'local changes to the following files would be overwritten by merge'

fn merge_overwritten_files(r &Repo, stderr &string) !vcsrepo.Maybe[[]string] {
	mut files := listed_files(stderr, &header) or { []string{} }
	lines := rust_lines(stderr.clone())
	mut undelimited := false
	for i := 0; i + 1 < lines.len; i++ {
		if lines[i].contains(header) && lines[i + 1].starts_with('  ') {
			undelimited = true
			break
		}
	}
	if undelimited {
		staged := run(r, ['diff', '--cached', '--name-only', '-z', '--no-renames', '--'], []u8{})!
		files << staged.stdout_str().split('\x00').filter(it != '')
		files = sorted_unique(files.clone())
	}
	if files.len == 0 { return vcsrepo.Maybe[[]string]{} }
	return vcsrepo.some(files)
}

pub fn rebase(r &Repo, onto &string) ! {
	borrowed_literal_1 := 'Local changes saved before rebase'

	checked := check_rev(onto)!
	name := unambiguous_branch_name(r, &checked)
	data := ActionData{ args: ['rebase', name] }
	_ = preserve_around(r, &borrowed_literal_1, run_action, &data)!
}

fn check_branch_rebase(r &Repo, plan &vcsrepo.BranchRebasePlan, cancel gitcli.Cancellation) ! {
	cancelled(cancel)!
	conflicts := unmerged_paths(r)!
	if r.operation()! != '' || conflicts.len > 0 {
		return invalid('finish the Git operation or resolve the conflicts before rebasing')
	}
	current := r.base.head()!
	if current.branch == none || current.branch != plan.head.branch || current.commit != ?string(plan.head.commit.clone()) {
		return invalid('The current branch changed before rebase')
	}
	target := check_rev(&plan.target)!
	tip := resolve(r, &target)!
	if tip != plan.onto { return invalid('The target branch changed before rebase') }
}

pub fn rebase_branch(r &Repo, plan &vcsrepo.BranchRebasePlan, cancel gitcli.Cancellation, out gitcli.TextConsumer) !vcsrepo.HistoryTip {
	borrowed_literal_1 := 'Local changes saved before rebase'

	_ = check_rev(&plan.target)!
	check_branch_rebase(r, plan, cancel)!
	data := ActionData{ rebase: plan.clone(), cancel: cancel, output: out }
	result := preserve_around(r, &borrowed_literal_1, rebase_branch_action, &data)!
	if tip := result.history { return tip.clone() }
	return error('preservation callback omitted the rebase result')
}

fn rebase_branch_action(r &Repo, data &ActionData) !ActionResult {
	plan := data.rebase or { return error('missing rebase plan') }
	check_branch_rebase(r, &plan, data.cancel)!
	target := check_rev(&plan.target)!
	name := unambiguous_branch_name(r, &target)
	stream(r, ['rebase', name], data.cancel, data.output)!
	tip := completed_rebase(r, plan.head.branch)!
	return ActionResult{ history: tip }
}

fn completed_rebase(r &Repo, expected ?string) !vcsrepo.HistoryTip {
	if r.operation()! == 'rebase' { return invalid('Rebase paused') }
	head := r.base.head()!
	if head.branch != expected { return invalid('The current branch changed during rebase') }
	commit_id := head.commit or { return invalid('The current branch changed during rebase') }
	return vcsrepo.HistoryTip{ branch: head.branch, commit: commit_id }
}

pub fn checkout_rebase(r &Repo, plan &vcsrepo.CheckoutRebasePlan, cancel gitcli.Cancellation, out gitcli.TextConsumer) !vcsrepo.HistoryTip {
	borrowed_literal_1 := 'Local changes saved before rebase'

	cancelled(cancel)!
	branch := check_rev(&plan.branch)!
	_ = run(r, ['check-ref-format', 'refs/heads/${branch}'], []u8{})!
	if plan.base.branch == ?string(branch.clone()) {
		return invalid('check out another branch to rebase it onto the current branch')
	}
	conflicts := unmerged_paths(r)!
	if r.operation()! != '' || conflicts.len > 0 {
		return invalid('finish the Git operation or resolve the conflicts before rebasing')
	}
	trees := worktrees(r)!
	for tree in trees {
		if !tree.prunable && tree.branch == ?string(branch.clone()) {
			return invalid("branch '${branch}' is checked out at ${tree.path}")
		}
	}
	check_checkout_rebase_refs(r, plan, &branch)!
	data := ActionData{ checkout_rebase: plan.clone(), branch: branch.clone(), cancel: cancel, output: out }
	result := preserve_around(r, &borrowed_literal_1, checkout_rebase_action, &data)!
	if tip := result.history { return tip.clone() }
	return error('preservation callback omitted the checkout rebase result')
}

fn checkout_rebase_action(r &Repo, data &ActionData) !ActionResult {
	plan := data.checkout_rebase or { return error('missing checkout rebase plan') }
	branch := data.branch or { return error('missing checkout rebase branch') }
	check_checkout_rebase_refs(r, &plan, &branch)!
	mut recreate := false
	if remote := plan.remote { recreate = plan.branch_tip == none || remote.drop_local_commits }
	if recreate {
		remote := plan.remote or { return error('missing checkout rebase remote') }
		create := if plan.branch_tip != none { '-C' } else { '-c' }
		stream(r, ['switch', create, branch.clone(), 'refs/remotes/${remote.name}'], data.cancel, data.output)!
		stream(r, ['rebase', plan.base.commit.clone()], data.cancel, data.output)!
	} else {
		stream(r, ['rebase', plan.base.commit.clone(), branch.clone()], data.cancel, data.output)!
	}
	tip := completed_rebase(r, branch.clone())!
	return ActionResult{ history: tip }
}

fn check_checkout_rebase_refs(r &Repo, plan &vcsrepo.CheckoutRebasePlan, branch &string) ! {
	changed := 'a branch changed since checkout and rebase was requested; try again'
	head := r.base.head()!
	if head.branch != plan.base.branch || head.commit != ?string(plan.base.commit.clone()) {
		return invalid(changed)
	}
	reference := 'refs/heads/${*branch}'
	local := ref_tip(r, &reference)!
	local_tip := if local.values.len > 0 { ?string(local.values[0].clone()) } else { ?string(none) }
	if local_tip != plan.branch_tip { return invalid(changed) }
	if remote := plan.remote {
		tracking := 'refs/remotes/${remote.name}'
		tip := ref_tip(r, &tracking)!
		if tip.values.len == 0 || tip.values[0] != remote.commit { return invalid(changed) }
		if local_tip != none {
			output := run(r, ['for-each-ref', '--format=%(upstream:short)', reference.clone()], []u8{})!
			upstream := rust_trim((output.stdout_str()).clone())
			if upstream != '' && upstream != remote.name {
				return invalid("branch '${*branch}' tracks a different remote branch")
			}
		}
	} else if local_tip == none {
		return invalid(changed)
	}
}
