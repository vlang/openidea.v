module vcsrepo

import gitcli
import os
import rand

pub fn clone_args(url &string, dest &string, depth ?u32, recurse_submodules bool) ![]string {
	if depth == ?u32(0) { return error('clone depth must be greater than zero') }
	mut args := ['-c', 'core.hooksPath=', 'clone', '--progress']
	if recurse_submodules { args << '--recurse-submodules' }
	if value := depth { args << ['--depth', value.str()] }
	args << ['--', url.clone(), dest.clone()]
	return args
}

pub fn clone(url &string, dest &string, depth ?u32, recurse_submodules bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	parent := os.dir(*dest)
	os.mkdir_all(if parent == '' { '.' } else { parent })!
	absolute := os.abs_path(*dest)
	cwd := os.join_path(os.temp_dir(), 'openidea-vcs-clone-' + rand.uuid_v4())
	os.mkdir(cwd)!
	defer { os.rmdir_all(cwd) or {} }
	mut scope := enter(true)
	defer { scope.drop() }
	args := clone_args(url, &absolute, depth, recurse_submodules)!
	cli := gitcli.Repository{ root: cwd.clone(), execution_allowed: execution_allowed(), executable: scoped_git_executable() }
	gitcli.run_streaming(&cli, &args, cancel, on_output)!
}

pub fn init(dir &string) ! {
	mut scope := enter_with(true, opening_git_executable())
	defer { scope.drop() }
	cli := gitcli.Repository{ root: dir.clone(), execution_allowed: execution_allowed(), executable: scoped_git_executable() }
	args := ['init', '-q']
	input := []u8{}
	_ = gitcli.run(&cli, &args, &input)!
}

pub fn discover(path &string) !Maybe[Repo] {
	start := if os.is_file(*path) { os.dir(*path) } else { path.clone() }
	cli := gitcli.Repository{ root: start }
	input := []u8{}
	probe_args := ['rev-parse', '--show-toplevel']
	probe := gitcli.run_raw(&cli, &probe_args, &input)!
	if !probe.success() {
		text := probe.stderr.bytestr()
		if text.contains('not a git repository') || text.contains('must be run in a work tree') {
			return Maybe[Repo]{}
		}
		return error(command_failure(&probe, 'rev-parse'))
	}
	root := os.abs_path(probe.stdout_str().trim_space())
	args := ['rev-parse', '--absolute-git-dir', '--git-common-dir']
	metadata := gitcli.run(&cli, &args, &input)!
	lines := metadata.stdout_str().split_into_lines()
	if lines.len < 2 { return error('git did not report repository metadata directories') }
	git_dir := os.norm_path(lines[0].clone())
	common_dir := os.norm_path(if os.is_abs_path(lines[1]) {
		lines[1].clone()
	} else {
		os.join_path(cli.root, lines[1])
	})
	return some(new_repository(root, git_dir, common_dir, Dependencies{}))
}

pub fn (repo &Repo) commit(message &string, amend bool, sign_off bool) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	options := CommitOptions{ amend: amend, sign_off: sign_off, run_hooks: true }
	return repo.commit_with(message, &options, utf8_encoding) or { return err }
}

pub fn (repo &Repo) create_branch(name &string, start ?string, checkout bool) ! {
	repo.create_branch_with_overwrite(name, start, checkout, false)!
}

pub fn (repo &Repo) create_branch_with_overwrite(name &string, start ?string, checkout bool, overwrite bool) ! {
	_ = repo.create_branch_recorded(name, start, checkout, overwrite, none)!
}

pub fn (repo &Repo) create_branch_recorded(name &string, start ?string, checkout bool, overwrite bool, expected_tip ?string) !BranchCreation {
	options := if checkout { ?CheckoutOptions(CheckoutOptions{}) } else { ?CheckoutOptions(none) }
	result := repo.create_branch_with(name, start, options, overwrite, expected_tip)!
	if created := result.created { return created.clone() }
	outcome := &result.checkout
	if outcome is CheckoutOutcomeCheckedOutInWorktree {
		return error("branch '${outcome.branch}' is already checked out in worktree at '${outcome.path}'")
	}
	return error('Could not check out the new branch')
}

pub fn (repo &Repo) restore_head(before &string, after &string) ! {
	repo.restore_head_on_branch(before, after, none)!
}

pub fn (repo &Repo) delete_branch_restorable(branch &string) !DeletedBranch {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	expected := ?TrackingExpectation(none)
	return d.delete_branch_restorable(&d.context, repo, branch, expected) or { return err }
}

pub fn (repo &Repo) delete_tracking_branch(branch &string, tip &string, upstream &string) !DeletedBranch {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.delete_branch_restorable(&d.context, repo, branch, TrackingExpectation{ tip: tip.clone(), upstream: upstream.clone() }) or { return err }
}

pub fn (repo &Repo) stash_push(message ?string, include_untracked bool, keep_index bool, paths &[]string) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	mut guard := repo.lock_stashes()!
	defer { guard.drop() }
	d := &repo.cell.get().dependencies
	d.stash_push(&d.context, repo, message, include_untracked, keep_index, paths)!
}

pub fn (repo &Repo) stash_apply(index u32, pop bool, reinstate_index bool) !StashApplyOutcome {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	mut guard := repo.lock_stashes()!
	defer { guard.drop() }
	d := &repo.cell.get().dependencies
	reference := 'stash@{${index}}'
	return d.stash_apply(&d.context, repo, &reference, pop, reinstate_index) or { return err }
}

pub fn (repo &Repo) stash_branch(index u32, branch &string) !StashApplyOutcome {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	mut guard := repo.lock_stashes()!
	defer { guard.drop() }
	d := &repo.cell.get().dependencies
	reference := 'stash@{${index}}'
	return d.stash_branch(&d.context, repo, &reference, branch) or { return err }
}

pub fn (repo &Repo) stash_drop(index u32) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	mut guard := repo.lock_stashes()!
	defer { guard.drop() }
	d := &repo.cell.get().dependencies
	d.stash_drop(&d.context, repo, index)!
}

pub fn (repo &Repo) stash_clear() ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	mut guard := repo.lock_stashes()!
	defer { guard.drop() }
	args := ['stash', 'clear']
	_ = repo.command(&args)!
}

pub fn (repo &Repo) fetch(cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.fetch_with_tags(none, .auto, cancel, on_output)!
}

pub fn (repo &Repo) fetch_with_tags(remote ?string, tags FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	d.fetch_with_tags(&d.context, repo, remote, tags, cancel, on_output)!
}

pub fn (repo &Repo) is_shallow() !bool {
	d := &repo.cell.get().dependencies
	return d.shallow_commits(&d.context, repo)!.len != 0
}

pub fn (repo &Repo) unshallow(cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.unshallow_with_tags(.auto, cancel, on_output)!
}

pub fn (repo &Repo) unshallow_with_tags(tags FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	if !repo.is_shallow()! { return }
	mut args := ['fetch', '--progress', '--unshallow']
	args << fetch_tag_args(tags, false)
	cli := repo.cli_repository()
	gitcli.run_streaming(&cli, &args, cancel, on_output)!
	if repo.is_shallow()! { return error('The remote did not provide the full history') }
}

pub fn (repo &Repo) pull(rebase bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.pull_checked_branch(rebase, none, cancel, on_output)!
}

pub fn (repo &Repo) pull_checked_branch(rebase bool, expected_branch ?string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.pull_checked_branch_with_tags(rebase, expected_branch, .auto, cancel, on_output)!
}

pub fn (repo &Repo) pull_checked_branch_with_tags(rebase bool, expected_branch ?string, tags FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.pull_with_options(rebase, expected_branch, tags, false, cancel, on_output)!
}

pub fn (repo &Repo) pull_for_project_update(rebase bool, tags FetchTagsMode, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.pull_with_options(rebase, none, tags, true, cancel, on_output)!
}

fn (repo &Repo) pull_with_options(rebase bool, expected_branch ?string, tags FetchTagsMode, update_project bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	config := d.pull_tag_config(&d.context, repo, tags)!
	mut args := []string{}
	for entry in config { args << ['-c', entry.clone()] }
	if update_project { args << ['-c', 'submodule.recurse=false'] }
	args << ['pull', '--progress']
	if update_project { args << '--no-recurse-submodules' }
	args << if rebase { ['--rebase'] } else { ['--no-rebase', '--ff'] }
	match tags {
		.auto {}
		.sync { args << '--prune' }
		.always { args << '--tags' }
		.never { args << '--no-tags' }
	}
	if branch := expected_branch {
		d.require_checked_out_branch(&d.context, repo, &branch, cancel)!
	}
	message := 'Local changes saved before update'
	preserved := d.preserve_begin(&d.context, repo, &message)!
	mut operation_errors := []IError{}
	if branch := expected_branch {
		d.require_checked_out_branch(&d.context, repo, &branch, cancel) or { operation_errors << err }
	}
	if operation_errors.len == 0 {
		cli := repo.cli_repository()
		gitcli.run_streaming(&cli, &args, cancel, on_output) or { operation_errors << err }
	}
	// Preserve both typed errors until restoration finishes; operation failure wins.
	mut restore_errors := []IError{}
	d.preserve_end(&d.context, repo, &preserved, operation_errors.len == 0) or { restore_errors << err }
	if operation_errors.len > 0 { return operation_errors[0] }
	if restore_errors.len > 0 { return restore_errors[0] }
}

pub fn (repo &Repo) push(force_with_lease bool, set_upstream bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	options := PushOptions{ force_with_lease: force_with_lease, set_upstream: set_upstream }
	_ = repo.push_with(&options, cancel, on_output)!
}

pub fn (repo &Repo) push_with_tags(force_with_lease bool, set_upstream bool, tags ?PushTags, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	options := PushOptions{ force_with_lease: force_with_lease, set_upstream: set_upstream, tags: tags }
	_ = repo.push_with(&options, cancel, on_output)!
}

pub fn (repo &Repo) push_branch(branch &string, revision ?string, force_with_lease bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	options := PushBranchOptions{ revision: revision, force_with_lease: force_with_lease }
	_ = repo.push_branch_to(branch, &options, cancel, on_output)!
}

pub fn (repo &Repo) reset_to_upstream(cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.reset_to_upstream_with_tags(.auto, cancel, on_output)!
}

pub fn (repo &Repo) update_branches(branches &[]string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ![]BranchUpdate {
	return repo.update_branches_with_tags(branches, .auto, cancel, on_output) or { return err }
}

pub fn (repo &Repo) continue_operation(cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	_ = repo.continue_operation_with(false, .skip, cancel, on_output)!
}

pub fn (repo &Repo) stage_and_continue(cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	_ = repo.continue_operation_with(true, .skip, cancel, on_output)!
}

pub fn (repo &Repo) continue_operation_with(stage bool, empty_action EmptyCherryPickAction, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !u32 {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.continue_op(&d.context, repo, stage, empty_action, cancel, on_output, resume_operation) or { return err }
}

pub fn (repo &Repo) abort_operation(cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.abort_expected_operation(none, cancel, on_output)!
}

pub fn (repo &Repo) skip_operation(cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	_ = repo.skip_operation_with(.skip, cancel, on_output)!
}

pub fn (repo &Repo) skip_operation_with(empty_action EmptyCherryPickAction, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !u32 {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.skip_op(&d.context, repo, empty_action, cancel, on_output, resume_operation) or { return err }
}

pub fn (repo &Repo) cherry_pick(commits &[]string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	repo.cherry_pick_with(commits, false, cancel, on_output)!
}

pub fn (repo &Repo) cherry_pick_with(commits &[]string, record_origin bool, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	options := CherryPickOptions{ record_origin: record_origin }
	_ = repo.cherry_pick_with_options(commits, &options, cancel, on_output)!
}

pub fn (repo &Repo) cherry_pick_with_origins(commits &[]string, origins &[]string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	options := CherryPickOptions{ record_origin_for: origins.clone() }
	_ = repo.cherry_pick_with_options(commits, &options, cancel, on_output)!
}

pub fn (repo &Repo) push_tag(tag &string, remote &string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) !PushReport {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.push_tag(&d.context, repo, tag, remote, false, cancel, on_output) or { return err }
}

pub fn (repo &Repo) delete_remote_tag(tag &string, remote &string, cancel gitcli.Cancellation, on_output gitcli.TextConsumer) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	_ = d.push_tag(&d.context, repo, tag, remote, true, cancel, on_output)!
}

pub fn (repo &Repo) numstat_with_worktree(rev &string) ![]NumstatEntry {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.numstat_with_worktree(&d.context, repo, rev) or { return err }
}

fn resume_operation(repo &Repo, args &[]string, empty_action EmptyCherryPickAction, cancel gitcli.Cancellation, output gitcli.TextConsumer) !u32 {
	d := &repo.cell.get().dependencies
	return d.resume(&d.context, repo, args, empty_action, cancel, output) or { return err }
}
