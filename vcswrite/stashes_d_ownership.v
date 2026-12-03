module vcswrite

import os
import os.filelock
import vcsrepo

pub fn stash_push(r &Repo, message ?string, include_untracked bool, keep_index bool, paths &[]string) ! {
	rel := r.rel_paths(paths)!
	mut args := []string{}
	if rel.len > 0 { args << '--literal-pathspecs' }
	args << ['stash', 'push', '-q']
	if include_untracked { args << '--include-untracked' }
	if keep_index { args << '--keep-index' }
	if text := message {
		if rust_trim(text.clone()) != '' { args << ['-m', text.clone()] }
	}
	if rel.len > 0 {
		args << '--'
		args << rel.clone()
	}
	_ = run(r, args, []u8{})!
}

pub fn stash_apply(r &Repo, spec &string, pop bool, reinstate_index bool) !vcsrepo.StashApplyOutcome {
	mut args := ['stash', if pop { 'pop' } else { 'apply' }, '-q']
	if reinstate_index { args << '--index' }
	args << spec.clone()
	s := r.services.get()
	return s.manual_unstash(&s.context, r, &args) or { return err }
}

pub fn stash_branch(r &Repo, spec &string, branch &string) !vcsrepo.StashApplyOutcome {
	name := rust_trim(branch.clone())
	if name == '' || name.starts_with('-') {
		return invalid("'${name}' is not a valid branch name")
	}
	check := raw(r, ['check-ref-format', '--branch', name.clone()], []u8{})!
	if !check.success() { return invalid("'${name}' is not a valid branch name") }
	args := ['stash', 'branch', name.clone(), spec.clone()]
	s := r.services.get()
	return s.manual_unstash(&s.context, r, &args) or { return err }
}

pub fn stash_drop(r &Repo, index u32) ! {
	_ = run(r, ['stash', 'drop', '-q', 'stash@{${index}}'], []u8{})!
}

pub struct StashGuard implements Drop {
mut:
	file      os.File
	file_lock filelock.FileLock
	active    bool
}

pub fn lock_stashes(r &Repo) !StashGuard {
	folders := r.base.metadata_dirs()!
	path := os.join_path(folders[1], 'openidea-stash.lock')
	mut file := os.open_file(path, 'a+', 0o644)!
	$if windows {
		file.close()
		mut file_lock := filelock.new_file(path.clone(), filelock.LockOptions{})
		file_lock.acquire()!
		return StashGuard{ file_lock: file_lock, active: true }
	} $else {
		lock_stash_file(&file) or {
			file.close()
			return err
		}
		return StashGuard{ file: file, active: true }
	}
}

pub fn (mut guard StashGuard) drop() {
	if !guard.active { return }
	$if windows {
		guard.file_lock.release()
	} $else {
		unlock_stash_file(&guard.file)
		guard.file.close()
	}
	guard.active = false
}

pub fn selected_stash_index(r &Repo, selected &vcsrepo.Stash) !vcsrepo.Maybe[u32] {
	s := r.services.get()
	entries := s.stashes(&s.context, r)!
	mut found := []u32{}
	for entry in entries { if entry.same_entry(selected) { found << entry.index } }
	if found.len > 1 {
		return invalid('The selected stash is ambiguous because the stash list changed')
	}
	if found.len == 0 { return vcsrepo.Maybe[u32]{} }
	return vcsrepo.some(found[0])
}

fn require_stash_index(r &Repo, stash &vcsrepo.Stash) !u32 {
	selected := selected_stash_index(r, stash)!
	if selected.values.len == 0 { return invalid('The selected stash is no longer available') }
	return selected.values[0]
}

pub fn drop_selected_stash(r &Repo, stash &vcsrepo.Stash) !u32 {
	mut guard := lock_stashes(r)!
	defer { guard.drop() }
	index := require_stash_index(r, stash)!
	stash_drop(r, index)!
	return index
}

pub fn drop_restored_stash(r &Repo, stash &vcsrepo.Stash) ! {
	selected := selected_stash_index(r, stash) or { return invalid('Stash changes were restored, but the stash entry could not be dropped: ${err.msg()}') }
	if selected.values.len > 0 {
		stash_drop(r, selected.values[0]) or { return invalid('Stash changes were restored, but the stash entry could not be dropped: ${err.msg()}') }
	}
}

pub fn unstash_selected(r &Repo, stash &vcsrepo.Stash, pop bool, reinstate_index bool, branch ?string) !vcsrepo.StashApplyResult {
	mut guard := lock_stashes(r)!
	defer { guard.drop() }
	index := require_stash_index(r, stash)!
	outcome := if name := branch {
		stash_branch(r, &stash.id, &name)!
	} else {
		stash_apply(r, &stash.id, false, reinstate_index)!
	}
	if outcome is vcsrepo.StashApplyOutcomeDone && (pop || branch != none) {
		drop_restored_stash(r, stash)!
	}
	return vcsrepo.StashApplyResult{ index: index, outcome: outcome }
}
