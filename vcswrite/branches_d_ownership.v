module vcswrite

import childprocess
import os
import strconv
import vcsrepo

pub fn checkout(r &Repo, branch &string, create bool) ! {
	name := rust_trim(branch.clone())
	if name == '' { return invalid('branch name is empty') }
	if create {
		_ = run(r, ['switch', '-c', name.clone()], []u8{})!
		return
	}
	local := 'refs/heads/${name}'
	if exists_ref(r, &local)! {
		_ = run(r, ['switch', name.clone()], []u8{})!
		return
	}
	remote := 'refs/remotes/${name}'
	if exists_ref(r, &remote)! {
		if slash := name.index('/') {
			short := name[slash + 1..]
			local_short := 'refs/heads/${short}'
			if exists_ref(r, &local_short)! {
				_ = run(r, ['switch', short.clone()], []u8{})!
				return
			}
			_ = run(r, ['switch', '-c', short.clone(), '--track', name.clone()], []u8{})!
			return
		}
	}
	_ = resolve(r, &name)!
	_ = run(r, ['switch', '--detach', name.clone()], []u8{})!
}

enum SwitchKind {
	switch_
	rebase
	ahead
}

struct SwitchPlan {
	kind   SwitchKind
	args   []string
	target string
	local  string
	remote string
}

fn switch_plan(r &Repo, branch &string, create bool, diverged ?vcsrepo.DivergedLocal) !SwitchPlan {
	if create { return SwitchPlan{ args: ['switch', '-c', branch.clone()], target: 'HEAD' } }
	candidate := 'refs/heads/${*branch}'
	valid := raw(r, ['check-ref-format', candidate], []u8{})!
	if !valid.success() { return detached_plan(r, branch) or { return err } }
	qualified := branch.starts_with('refs/')
	if branch.starts_with('refs/heads/') || !qualified {
		name := if branch.starts_with('refs/heads/') {
			branch[11..].clone()
		} else {
			branch.clone()
		}
		local := 'refs/heads/${name}'
		if exists_ref(r, &local)! {
			checked := check_rev(&name)!
			return SwitchPlan{ args: ['switch', '--no-guess', checked], target: local.clone() }
		}
		if qualified { return invalid('unknown revision ${*branch}') }
	}
	if branch.starts_with('refs/remotes/') || !qualified {
		remote := if branch.starts_with('refs/remotes/') {
			branch[13..].clone()
		} else {
			branch.clone()
		}
		remote_ref := 'refs/remotes/${remote}'
		if exists_ref(r, &remote_ref)! {
			names := remote_names(r)!
			if name := remote_branch_name(&names, &remote) {
				local := 'refs/heads/${name}'
				if !exists_ref(r, &local)! {
					return SwitchPlan{
						args:   ['switch', '-c', name.clone(), '--track', remote_ref.clone()]
						target: remote_ref.clone()
					}
				}
				range := '${remote_ref}..refs/heads/${name}'
				ahead := run(r, ['rev-list', '--count', range], []u8{})!
				if rust_trim((ahead.stdout_str()).clone()) != '0' {
					if diverged == none {
						return SwitchPlan{ kind: .ahead, local: name.clone(), remote: remote.clone() }
					}
					if diverged == ?vcsrepo.DivergedLocal(.rebase) {
						return SwitchPlan{ kind: .rebase, local: name.clone(), remote: unambiguous_branch_name(r, &remote_ref) }
					}
				}
				return SwitchPlan{ args: ['switch', '-C', name.clone(), '--track', remote_ref.clone()], target: remote_ref.clone() }
			}
		}
		if qualified { return invalid('unknown revision ${*branch}') }
	}
	return detached_plan(r, branch) or { return err }
}

fn detached_plan(r &Repo, branch &string) !SwitchPlan {
	target := resolve(r, branch)!
	return SwitchPlan{ args: ['switch', '--detach', branch.clone()], target: target }
}

fn remote_branch_name(names &[]string, remote_ref &string) ?string {
	mut result := ''
	mut matched := false
	for remote in names {
		prefix := *remote + '/'
		if remote_ref.starts_with(prefix) {
			name := remote_ref[prefix.len..]
			if !matched || name.len < result.len {
				result = name.clone()
				matched = true
			}
		}
	}
	if matched { return result.clone() }
	if slash := remote_ref.index('/') { return remote_ref[slash + 1..].clone() }
	return none
}

pub fn checkout_affected_files(r &Repo, branch &string) ![]string {
	borrowed_literal_1 := 'HEAD'

	checked := check_rev(branch)!
	plan := switch_plan(r, &checked, false, none)!
	if plan.kind != .switch_ { return []string{} }
	if !r.has_head()! || r.operation()! != '' { return []string{} }
	dry := raw(r, ['read-tree', '--dry-run', '-m', '-u', 'HEAD', plan.target.clone()], []u8{})!
	if dry.success() { return []string{} }
	return affected_tree_files(r, &borrowed_literal_1, &plan.target, false) or { return err }
}

pub fn merge_affected_files(r &Repo, branch &string) ![]string {
	if r.operation()! != '' { return []string{} }
	checked := check_rev(branch)!
	head := r.base.head()!
	current := head.commit or { return []string{} }
	target := resolve(r, &checked)!
	output := raw(r, ['merge-base', current.clone(), target.clone()], []u8{})!
	if !output.success() {
		if output.code == ?int(1) { return []string{} }
		return failure(&output, ['merge-base'])
	}
	base := rust_trim((output.stdout_str()).clone())
	if base == target { return []string{} }
	return affected_tree_files(r, &base, &target, base != current) or { return err }
}

fn affected_tree_files(r &Repo, base &string, target &string, include_staged bool) ![]string {
	changed_out := run(r, ['diff', '--name-only', '-z', '--no-renames', base.clone(), target.clone(),
		'--'], []u8{})!
	changed := changed_out.stdout_str().split('\x00').filter(it != '')
	dirty := run(r, ['--no-optional-locks', 'status', '--porcelain=v1', '-z', '--untracked-files=no',
		'--no-renames'], []u8{})!
	mut result := []string{}
	for entry in dirty.stdout_str().split('\x00') {
		if entry.len < 3 { continue }
		path := entry[3..]
		if include_staged && !entry.starts_with(' ') {
			result << path.clone()
			continue
		}
		mut incoming := path in changed
		for other in changed {
			if path.starts_with(other + '/') || other.starts_with(path + '/') {
				incoming = true
				break
			}
		}
		if incoming { result << path.clone() }
	}
	return result
}

fn overwritten_files(stderr &string) ?[]string {
	borrowed_literal_1 := 'local changes to the following files would be overwritten'
	return listed_files(stderr, &borrowed_literal_1)
}

struct RefusedUntracked {
	files   []string
	removed bool
}

fn refused_untracked(stderr &string) ?RefusedUntracked {
	borrowed_literal_1 := 'untracked working tree files would be removed'
	borrowed_literal_2 := 'untracked working tree files would be'

	if files := listed_files(stderr, &borrowed_literal_1) {
		return RefusedUntracked{ files: files, removed: true }
	}
	files := listed_files(stderr, &borrowed_literal_2) or { return none }
	return RefusedUntracked{ files: files }
}

const markers = ["' is already used by worktree at '", "' used by worktree at '",
	"' is already checked out at '"]

struct HeldBranch {
	branch string
	path   string
}

fn branch_of_other_worktree(stderr &string) ?HeldBranch {
	// Keep owned slices outside nested early-return scopes for the pinned compiler.
	mut before := ''
	mut tail := ''
	mut branch := ''
	mut path := ''
	for line in rust_lines(stderr.clone()) {
		for marker in markers {
			if at := line.index(marker) {
				before = line[..at].clone()
				tail = line[at + marker.len..].clone()
				branch = before.all_after_last("'")
				path = if tail.ends_with("'") { tail[..tail.len - 1].clone() } else { tail.clone() }
				return HeldBranch{ branch: branch.clone(), path: path.clone() }
			}
		}
	}
	return none
}

fn listed_files(stderr &string, header &string) ?[]string {
	mut files := []string{}
	mut in_list := false
	for line in rust_lines(stderr.clone()) {
		if line.starts_with('\t') {
			if in_list { files << line[1..].clone() }
		} else {
			in_list = line.contains(*header)
		}
	}
	if files.len == 0 { return none }
	return sorted_unique(files)
}

pub fn checkout_with(r &Repo, branch &string, create bool, options &vcsrepo.CheckoutOptions) !vcsrepo.CheckoutOutcome {
	borrowed_literal_1 := 'Local changes saved before checkout'

	checked := check_rev(branch)!
	plan := switch_plan(r, &checked, create, options.diverged)!
	match plan.kind {
		.ahead {
			return vcsrepo.CheckoutOutcomeLocalBranchAhead{ local: plan.local.clone(), remote: plan.remote.clone() }
		}
		.rebase {
			preserve_save(r, &borrowed_literal_1)!
			out := raw(r, ['rebase', plan.remote.clone(), plan.local.clone()], []u8{})!
			preserve_restore(r)!
			if out.success() { return vcsrepo.CheckoutOutcomeDone{} }
			files := unmerged_paths(r)!
			if files.len == 0 { return failure(&out, ['rebase']) }
			return vcsrepo.CheckoutOutcomeConflicts{ files: files }
		}
		.switch_ { return switch_with(r, &checked, plan.args.clone(), options) or { return err } }
	}
}

fn switch_with(r &Repo, branch &string, argv []string, options &vcsrepo.CheckoutOptions) !vcsrepo.CheckoutOutcome {
	mut args := argv.clone()
	if options.mode == .force { args << '--discard-changes' }
	if options.ignore_other_worktrees { args << '--ignore-other-worktrees' }
	out := raw(r, args.clone(), []u8{})!
	if out.success() { return vcsrepo.CheckoutOutcomeDone{} }
	stderr := lossy(&out.stderr)
	if held := branch_of_other_worktree(&stderr) {
		return vcsrepo.CheckoutOutcomeCheckedOutInWorktree{ branch: held.branch.clone(), path: held.path.clone() }
	}
	if refused := refused_untracked(&stderr) {
		return vcsrepo.CheckoutOutcomeUntrackedFiles{ files: refused.files.clone(), removed: refused.removed }
	}
	files := overwritten_files(&stderr) or { return failure(&out, args.clone()) }
	if options.mode != .smart { return vcsrepo.CheckoutOutcomeLocalChanges{ files: files } }
	s := r.services.get()
	message := 'Uncommitted changes before checkout of ${*branch}'
	restored := s.preserve_checkout(&s.context, r, &message, checkout_action, &args)!
	failed_restore := restored.error_message != none
	error_message := restored.error_message or { ''.to_owned() }
	if failed_restore { return vcsrepo.CheckoutOutcomeRestoreFailed{ message: error_message } }
	if restored.files.len > 0 {
		return vcsrepo.CheckoutOutcomeConflicts{ files: restored.files.clone() }
	}
	return vcsrepo.CheckoutOutcomeDone{}
}

fn checkout_action(r &Repo, args &[]string) ! { _ = run(r, args.clone(), []u8{})! }

pub fn create_branch(r &Repo, name &string, start ?string, checkout_options ?vcsrepo.CheckoutOptions, overwrite bool, expected_tip ?string) !vcsrepo.BranchCreationOutcome {
	branch := rust_trim(name.clone())
	if branch == '' || branch.starts_with('-') || branch == 'HEAD' {
		return invalid("'${branch}' is not a valid branch name")
	}
	valid := raw(r, ['check-ref-format', '--branch', branch.clone()], []u8{})!
	if !valid.success() { return invalid("'${branch}' is not a valid branch name") }
	start_text := if value := start { rust_trim(value.clone()) } else { ''.to_owned() }
	rev := if start_text != '' { start_text.clone() } else { 'HEAD'.to_owned() }
	revision := check_rev(&rev)!
	tip := resolve(r, &revision)!
	reference := 'refs/heads/${branch}'
	mut previous := ?string(none)
	if overwrite {
		out := raw(r, ['rev-parse', '--verify', '-q', reference.clone()], []u8{})!
		if out.success() { previous = rust_trim((out.stdout_str()).clone()) }
	}
	if expected_tip != none && previous != expected_tip { return branch_creation_changed(&branch) }
	mut no_track := previous != none
	if start_text != '' && renamed_remote_start(r, &branch, &start_text) { no_track = true }
	mut args := if checkout_options != none {
		['switch', if overwrite { '-C' } else { '-c' }, branch.clone()]
	} else {
		if overwrite { ['branch', '--force'] } else { ['branch'] }
	}
	if no_track { args << '--no-track' }
	if checkout_options == none { args << ['--', branch.clone()] }
	if start_text != '' { args << start_text.clone() }
	outcome := if options := checkout_options {
		switch_with(r, &branch, args.clone(), &options)!
	} else {
		_ = run(r, args.clone(), []u8{})!
		vcsrepo.CheckoutOutcome(vcsrepo.CheckoutOutcomeDone{})
	}
	created := if outcome.switched() {
		?vcsrepo.BranchCreation(vcsrepo.BranchCreation{ tip: tip, previous_tip: previous })
	} else {
		?vcsrepo.BranchCreation(none)
	}
	return vcsrepo.BranchCreationOutcome{ checkout: outcome, created: created }
}

fn branch_creation_changed(name &string) IError {
	return invalid("Branch '${*name}' changed during branch creation")
}

pub fn undo_branch_creation(r &Repo, name &string, created &vcsrepo.BranchCreation, previous_head ?vcsrepo.HistoryTip) ! {
	check_local_branch(r, name)!
	reference := 'refs/heads/${*name}'
	tip := ref_tip(r, &reference)!
	if tip.values.len == 0 || tip.values[0] != created.tip { return branch_creation_changed(name) }
	if before := previous_head {
		current := r.base.head()!
		if current.branch != ?string(name.clone()) || current.commit != ?string(created.tip.clone()) || r.operation()! != '' {
			return branch_creation_changed(name)
		}
		if before.branch == ?string(name.clone()) {
			if created.previous_tip != ?string(before.commit.clone()) {
				return branch_creation_changed(name)
			}
			restore_head(r, &before.commit, &created.tip, before.branch)!
			return
		}
		rev_text := before.branch or { before.commit.clone() }
		rev := check_rev(&rev_text)!
		if branch := before.branch { check_local_branch(r, &branch)! }
		outcome := checkout_with(r, &rev, false, &vcsrepo.CheckoutOptions{ mode: .smart })!
		if outcome !is vcsrepo.CheckoutOutcomeDone {
			return invalid('Could not check out the previous branch')
		}
	}
	if previous := created.previous_tip {
		trees := worktrees(r)!
		if trees.any(it.branch == ?string(name.clone())) { return branch_creation_changed(name) }
		before := check_rev(&previous)!
		expected := check_rev(&created.tip)!
		_ = run(r, ['update-ref', '-m', 'undo branch creation', reference.clone(), before, expected], []u8{})!
	} else {
		now := ref_tip(r, &reference)!
		if now.values.len == 0 || now.values[0] != created.tip {
			return branch_creation_changed(name)
		}
		delete_branch(r, name, true)!
	}
}

pub fn renamed_remote_start(r &Repo, name &string, start &string) bool {
	out := raw(r, ['rev-parse', '--verify', '--quiet', '--symbolic-full-name', start.clone()], []u8{}) or { return false }
	full := rust_trim((out.stdout_str()).clone())
	if !out.success() || !full.starts_with('refs/remotes/') { return false }
	names := remote_names(r) or { return false }
	rest := full[13..]
	branch := remote_branch_name(&names, &rest) or { return false }
	return branch != *name
}

fn check_restore_head(r &Repo, before &ActionData) ! {
	if r.operation()! != '' {
		return invalid('cannot undo while a merge, rebase or cherry-pick is in progress')
	}
	current := r.base.head()!
	if current.commit != ?string(before.after.clone()) {
		return invalid('the branch has changed since; undo is no longer possible')
	}
	if branch := before.branch {
		if current.branch != ?string(branch.clone()) {
			return invalid('the branch has changed since; undo is no longer possible')
		}
	}
}

pub fn restore_head(r &Repo, before &string, after &string, branch ?string) ! {
	borrowed_literal_1 := 'Local changes saved before undo'

	data := ActionData{ before: before.clone(), after: after.clone(), branch: branch }
	check_restore_head(r, &data)!
	revision := check_rev(before)!
	old_tree := run(r, ['rev-parse', '${revision}^{tree}'], []u8{})!
	new_tree := run(r, ['rev-parse', '${*after}^{tree}'], []u8{})!
	if old_tree.stdout_str() == new_tree.stdout_str() {
		reference := if name := branch { 'refs/heads/${name}' } else { 'HEAD'.to_owned() }
		_ = run(r, ['update-ref', '-m', 'undo', reference, revision.clone(), after.clone()], []u8{})!
	} else {
		_ = preserve_around(r, &borrowed_literal_1, restore_head_action, &data)!
	}
}

fn restore_head_action(r &Repo, data &ActionData) !ActionResult {
	check_restore_head(r, data)!
	before := check_rev(&data.before)!
	_ = run(r, ['reset', '-q', '--keep', before, '--'], []u8{})!
	return ActionResult{}
}

pub fn restore_rebase_checkout(r &Repo, before &string, after &string, branch &string, checkout_tip &vcsrepo.HistoryTip) ! {
	borrowed_literal_1 := 'Local changes saved before undo'

	checked_before := check_rev(before)!
	checked_after := check_rev(after)!
	check_local_branch(r, branch)!
	commit := check_rev(&checkout_tip.commit)!
	mut args := []string{}
	if name := checkout_tip.branch {
		check_local_branch(r, &name)!
		if name == *branch { return invalid('Cannot restore the checkout to the rebased branch') }
		args = ['switch', '--no-guess', name.clone()]
	} else {
		args = ['switch', '--detach', commit]
	}
	data := ActionData{ before: checked_before, after: checked_after, branch: branch.clone(), checkout: checkout_tip.clone(), args: args }
	check_restore_checkout(r, &data)!
	_ = preserve_around(r, &borrowed_literal_1, restore_checkout_action, &data)!
}

fn check_restore_checkout(r &Repo, data &ActionData) ! {
	current := r.base.head()!
	if r.operation()! != '' || current.branch != data.branch || current.commit != ?string(data.after.clone()) {
		return invalid('the branch has changed since; undo is no longer possible')
	}
	if checkout_tip := data.checkout {
		if branch := checkout_tip.branch {
			reference := 'refs/heads/${branch}'
			tip := resolve(r, &reference)!
			if tip != checkout_tip.commit {
				return invalid('The previous branch has changed since the rebase')
			}
		}
	}
}

fn restore_checkout_action(r &Repo, data &ActionData) !ActionResult {
	check_restore_checkout(r, data)!
	_ = run(r, data.args.clone(), []u8{})!
	branch := data.branch or { return invalid('missing rebase branch') }
	if data.before != data.after {
		trees := worktrees(r)!
		if trees.any(!it.prunable && it.branch == data.branch) {
			return invalid('The rebased branch is now checked out')
		}
		_ = run(r, ['update-ref', '-m', 'undo checkout and rebase', 'refs/heads/${branch}',
			data.before.clone(), data.after.clone()], []u8{})!
	}
	return ActionResult{}
}

pub fn undo_commit(r &Repo, commit &string) !string {
	if r.operation()! != '' {
		return invalid('cannot undo a commit while a merge, rebase or cherry-pick is in progress')
	}
	head := r.base.head()!
	head_id := head.commit or { return invalid('there is no commit to undo') }
	target := resolve(r, commit)!
	if target != head_id {
		return invalid('only the latest commit of the current branch can be undone')
	}
	object := run(r, ['cat-file', 'commit', head_id.clone()], []u8{})!
	raw_text := object.stdout_str()
	separator := raw_text.index('\n\n') or { raw_text.len }
	message := if separator < raw_text.len {
		rust_trim_end(raw_text[separator + 2..].clone())
	} else {
		''.to_owned()
	}
	parents := raw_text[..separator].split('\n').filter(it.starts_with('parent ')).len
	match parents {
		0 {
			if head.branch == none {
				return invalid('cannot undo the initial commit on a detached HEAD')
			}
			_ = run(r, ['update-ref', '-d', 'HEAD'], []u8{})!
		}
		1 { _ = run(r, ['reset', '-q', '--soft', 'HEAD~1', '--'], []u8{})! }
		else {
			return invalid('cannot undo a merge commit; use Reset Current Branch to Here on its first parent instead')
		}
	}
	return message
}

pub fn delete_branch(r &Repo, branch &string, force bool) ! {
	_ = run(r, ['branch', if force { '-D' } else { '-d' }, '--', branch.clone()], []u8{})!
}

struct DeletionReceipt {
	deleted      vcsrepo.DeletedBranch
	upstream_ref ?string
}

fn branch_deletion_receipt(r &Repo, branch &string) !DeletionReceipt {
	check_local_branch(r, branch)!
	reference := 'refs/heads/${*branch}'
	tip := resolve(r, &reference)!
	out := run(r, ['for-each-ref',
		'--format=%(upstream:short)%09%(upstream)%09%(upstream:remotename)%09%(upstream:remoteref)',
		reference.clone()], []u8{})!
	fields := out.stdout_str().trim_right('\r\n').split('\t')
	upstream := optional_field(&fields, 0)
	full := optional_field(&fields, 1)
	remote := optional_field(&fields, 2)
	merge := optional_field(&fields, 3)
	mut tracking := ?vcsrepo.UpstreamTracking(none)
	if name := remote {
		if name != '.' {
			if value := merge {
				if value.starts_with('refs/heads/') {
					tracking = vcsrepo.UpstreamTracking{ remote: name.clone(), branch: value[11..].clone() }
				}
			}
		}
	}
	return DeletionReceipt{ deleted: vcsrepo.DeletedBranch{ name: branch.clone(), tip: tip, upstream: upstream, remote_upstream: tracking }, upstream_ref: full }
}

fn optional_field(fields &[]string, index int) ?string {
	if index >= fields.len || fields[index] == '' { return none }
	return fields[index].clone()
}

pub fn delete_branch_restorable(r &Repo, branch &string, expected ?vcsrepo.TrackingExpectation) !vcsrepo.DeletedBranch {
	receipt := branch_deletion_receipt(r, branch)!
	mut deleted := receipt.deleted.clone()
	if want := expected {
		comparison := deleted.clone()
		tracking := comparison.remote_upstream or { return invalid("Tracking branch '${*branch}' changed before it could be deleted") }
		upstream := '${tracking.remote}/${tracking.branch}'
		if deleted.tip != want.tip || upstream != want.upstream {
			return invalid("Tracking branch '${*branch}' changed before it could be deleted")
		}
	}
	out := raw(r, ['branch', '-d', '--', branch.clone()], []u8{})!
	if out.success() {
		deleted.unmerged = false
	} else if lossy(&out.stderr).contains('not fully merged') {
		mut base := ?string(none)
		if reference := receipt.upstream_ref {
			if id := resolve(r, &reference) { base = id.clone() }
		}
		if base == none {
			if head := r.base.head() { base = head.commit }
		}
		deleted.unmerged_base = base
		_ = run(r, ['branch', '-D', '--', branch.clone()], []u8{})!
		deleted.unmerged = true
	} else {
		return failure(&out, ['branch'])
	}
	return deleted
}

pub fn delete_merged_branch(r &Repo, branch &string, expected_tip &string) !vcsrepo.DeletedBranch {
	receipt := branch_deletion_receipt(r, branch)!
	if receipt.deleted.tip != *expected_tip {
		return invalid("Branch '${*branch}' changed since the merge")
	}
	count_value := os.getenv('GIT_CONFIG_COUNT')
	index := u32(strconv.parse_uint(count_value, 10, 32) or { u64(0) })
	count := if index == u32(0xffffffff) { index } else { index + 1 }
	env := [childprocess.Change{ name: 'GIT_CONFIG_COUNT', value: count.str() },
		childprocess.Change{ name: 'GIT_CONFIG_KEY_${index}', value: 'branch.${*branch}.remote' },
		childprocess.Change{ name: 'GIT_CONFIG_VALUE_${index}', value: ':' }]
	_ = run_env(r, ['branch', '-d', '--', branch.clone()], []u8{}, &env)!
	return receipt.deleted.clone()
}

pub fn restore_branch(r &Repo, deleted &vcsrepo.DeletedBranch) ! {
	tip := check_rev(&deleted.tip)!
	_ = run(r, ['branch', '--', deleted.name.clone(), tip], []u8{})!
	if tracking := deleted.remote_upstream {
		_ = run(r, ['config', '--local', '--replace-all', '--', 'branch.${deleted.name}.remote',
			tracking.remote.clone()], []u8{})!
		_ = run(r, ['config', '--local', '--replace-all', '--', 'branch.${deleted.name}.merge',
			'refs/heads/${tracking.branch}'], []u8{})!
	} else if upstream := deleted.upstream {
		_ = run(r, ['branch', '--set-upstream-to=${upstream}', '--', deleted.name.clone()], []u8{})!
	}
}

pub fn rename_branch(r &Repo, from &string, to &string, unset_upstream bool) ! {
	name := rust_trim(to.clone())
	if name == '' { return invalid('branch name is empty') }
	if *from == name {
		check_local_branch(r, from)!
	} else {
		_ = run(r, ['branch', '-m', '--', from.clone(), name.clone()], []u8{})!
	}
	if unset_upstream {
		args := ['branch', '--unset-upstream', '--', name.clone()]
		out := raw(r, args.clone(), []u8{})!
		expected := "fatal: branch '${name}' has no upstream information"
		if !out.success() && expected !in rust_lines((lossy(&out.stderr)).clone()) {
			err := failure(&out, args.clone())
			if *from != name {
				return error("Renamed branch '${*from}' to '${name}', but could not unset its upstream: ${err.msg()}")
			}
			return err
		}
	}
}

fn check_rev(rev &string) !string {
	value := rust_trim(rev.clone())
	if value == '' || value.starts_with('-') { return invalid("invalid revision '${value}'") }
	return value
}

pub fn unambiguous_branch_name(r &Repo, rev &string) string {
	mut short := ''
	if rev.starts_with('refs/heads/') {
		short = rev[11..].clone()
	} else if rev.starts_with('refs/remotes/') {
		short = rev[13..].clone()
	} else {
		return rev.clone()
	}
	out := raw(r, ['rev-parse', '--verify', '-q', '--symbolic-full-name', short.clone()], []u8{}) or { return rev.clone() }
	if out.success() && rust_trim((out.stdout_str()).clone()) == *rev { return short }
	return rev.clone()
}

fn check_local_branch(r &Repo, branch &string) ! {
	name := check_rev(branch)!
	_ = run(r, ['show-ref', '--verify', '--quiet', 'refs/heads/${name}'], []u8{}) or { return invalid("'${name}' is not a local branch") }
}
