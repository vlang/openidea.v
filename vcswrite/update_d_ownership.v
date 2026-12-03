module vcswrite

import gitcli
import os
import vcsrepo

struct FetchResult {
	remote  string
	failed  bool
	message string
}

pub fn update_branches(r &Repo, branches &[]string, tags vcsrepo.FetchTagsMode, cancel gitcli.Cancellation, out gitcli.TextConsumer) ![]vcsrepo.BranchUpdate {
	mut fetched := []FetchResult{}
	mut updates := []vcsrepo.BranchUpdate{}
	for branch in branches {
		check_local_branch(r, branch)!
		upstream := branch_upstream(r, branch) or {
			updates << vcsrepo.BranchUpdate{ branch: branch.clone(), status: .no_upstream }
			continue
		}
		mut failed := false
		mut failure_message := ''
		mut found := false
		for i in 0 .. fetched.len {
			if fetched[i].remote == upstream.remote {
				failed = fetched[i].failed
				failure_message = fetched[i].message.clone()
				found = true
				break
			}
		}
		if !found {
			fetch_for_update(r, &upstream.remote, tags, cancel, out) or {
				if is_cancelled(&err) { return err }
				failed = true
				failure_message = err.msg()
			}
			fetched << FetchResult{ remote: upstream.remote.clone(), failed: failed, message: failure_message.clone() }
		}
		if failed {
			updates << vcsrepo.BranchUpdate{ branch: branch.clone(), status: .failed, message: failure_message.clone() }
			continue
		}
		result := fast_forward(r, branch, cancel, out) or {
			if is_cancelled(&err) { return err }
			vcsrepo.BranchUpdate{ status: .failed, message: err.msg() }
		}
		updates << vcsrepo.BranchUpdate{ branch: branch.clone(), status: result.status, message: result.message, worktree: result.worktree }
	}
	return updates
}

fn optional_revision(r &Repo, args []string) ?string {
	output := run(r, args, []u8{}) or { return none }
	return rust_trim((output.stdout_str()).clone())
}

fn ancestor(r &Repo, a &string, b &string) bool {
	output := raw(r, ['merge-base', '--is-ancestor', a.clone(), b.clone()], []u8{}) or { return false }
	return output.success()
}

fn fast_forward(r &Repo, branch &string, cancel gitcli.Cancellation, out gitcli.TextConsumer) !vcsrepo.BranchUpdate {
	local := 'refs/heads/${*branch}'
	tracked := optional_revision(r, ['rev-parse', '--symbolic-full-name', '${*branch}@{upstream}']) or { return missing_tracking(branch) }
	if tracked == '' { return missing_tracking(branch) }
	target := optional_revision(r, ['rev-parse', '-q', '--verify', '${tracked}^{commit}']) or { return missing_tracking(branch) }
	tip := optional_revision(r, ['rev-parse', '-q', '--verify', local.clone()]) or { return missing_tracking(branch) }
	if tip == target || ancestor(r, &target, &tip) {
		return vcsrepo.BranchUpdate{ status: .up_to_date }
	}
	if !ancestor(r, &tip, &target) { return vcsrepo.BranchUpdate{ status: .not_fast_forward } }
	trees := worktrees(r)!
	holders := trees.filter(it.branch == ?string(branch.clone()))
	if holders.len > 1 {
		return invalid("Branch '${*branch}' is checked out in more than one worktree")
	}
	mut linked := ?string(none)
	if holders.len > 0 {
		holder := &holders[0]
		if holder.prunable {
			return invalid("Branch '${*branch}' is checked out in a missing worktree at '${holder.path}'. Prune the worktree first.")
		}
		if !os.exists(holder.path) { return error('cannot canonicalize worktree path') }
		canonical := os.real_path(holder.path)
		root := os.real_path(r.root())
		if canonical != root {
			mut scope := r.base.execution_scope()
			defer { scope.drop() }
			original := r.cli()
			cli := gitcli.Repository{ root: holder.path.clone(), execution_allowed: original.execution_allowed, executable: original.executable }
			args := ['rev-parse', '--show-toplevel', '--git-common-dir']
			input := []u8{}
			info := gitcli.run(&cli, &args, &input)!
			folders := rust_lines((info.stdout_str()).clone())
			ours := r.base.metadata_dirs()!
			if folders.len < 2 {
				return invalid("The worktree at '${holder.path}' no longer belongs to this repository")
			}
			common := if os.is_abs_path(folders[1]) {
				folders[1].clone()
			} else {
				os.join_path(holder.path, folders[1])
			}
			if os.real_path(folders[0]) != canonical || os.real_path(common) != os.real_path(ours[1]) {
				return invalid("The worktree at '${holder.path}' no longer belongs to this repository")
			}
			linked = holder.path.clone()
		}
		require_checked_out_branch(r, &holder.path, branch, cancel) or {
			if is_cancelled(&err) { return err }
			return vcsrepo.BranchUpdate{ status: .failed, message: err.msg(), worktree: linked }
		}
		mut scope := r.base.execution_scope()
		defer { scope.drop() }
		original := r.cli()
		cli := gitcli.Repository{ root: holder.path.clone(), execution_allowed: original.execution_allowed, executable: original.executable }
		args := ['merge', '--ff-only', target.clone()]
		gitcli.run_streaming(&cli, &args, cancel, out) or {
			if is_cancelled(&err) { return err }
			return vcsrepo.BranchUpdate{ status: .failed, message: err.msg(), worktree: linked }
		}
	} else {
		stream(r, ['fetch', '.', '${tracked}:${local}'], cancel, out) or {
			if is_cancelled(&err) { return err }
			return vcsrepo.BranchUpdate{ status: .failed, message: err.msg(), worktree: linked }
		}
	}
	return vcsrepo.BranchUpdate{ status: .updated, worktree: linked }
}

fn missing_tracking(branch &string) vcsrepo.BranchUpdate {
	return vcsrepo.BranchUpdate{ status: .failed, message: "the tracked branch of '${*branch}' was not found" }
}

pub fn reset_to_upstream(r &Repo, tags vcsrepo.FetchTagsMode, cancel gitcli.Cancellation, out gitcli.TextConsumer) ! {
	borrowed_literal_1 := 'Local changes saved before reset'

	output := run(r, ['symbolic-ref', '-q', '--short', 'HEAD'], []u8{}) or { return invalid('cannot reset: HEAD is detached') }
	head := rust_trim((output.stdout_str()).clone())
	no_tracking := "no tracked branch configured for branch ${head} or the branch doesn't exist"
	upstream := branch_upstream(r, &head) or { return invalid(no_tracking) }
	fetch_for_update(r, &upstream.remote, tags, cancel, out)!
	tracked := 'refs/remotes/${upstream.remote}/${upstream.branch}'
	_ = run(r, ['rev-parse', '-q', '--verify', '${tracked}^{commit}'], []u8{}) or { return invalid(no_tracking) }
	data := ActionData{ args: ['reset', '-q', '--keep', tracked] }
	_ = preserve_around(r, &borrowed_literal_1, run_action, &data)!
}

fn fetch_for_update(r &Repo, remote &string, tags vcsrepo.FetchTagsMode, cancel gitcli.Cancellation, out gitcli.TextConsumer) ! {
	mut args := ['fetch', '--progress']
	match tags {
		.auto {}
		.sync { args << ['--prune', '--prune-tags'] }
		.always { args << ['--tags', '--no-prune-tags'] }
		.never { args << ['--no-tags', '--no-prune-tags'] }
	}
	args << ['--', remote.clone()]
	stream(r, args, cancel, out)!
}
