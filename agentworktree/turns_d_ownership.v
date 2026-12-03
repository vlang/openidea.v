module agentworktree

import os

fn sorted_keys[T](values &map[string]T) []string {
	mut keys := values.keys()
	keys.sort()
	return keys
}

pub fn (work &Worktrees) snapshot(cwd &string) !map[string]Stamp {
	s := &work.services
	mut output := map[string]Stamp{}
	nested := work.nested_repos(cwd)!
	if nested.nested {
		mut roots := []string{}
		for repository in nested.repos { roots << repository.root.clone() }
		for repository in nested.repos {
			for status in s.status(&s.context, repository)! {
				if rel := nested_rel(&nested.base, repository, &roots, &status.path) {
					output[rel.clone()] = stamp(&status.path)
				}
				if old := status.renamed_from {
					path := path_join(repository.root, old)
					if rel := nested_rel(&nested.base, repository, &roots, &path) {
						if rel !in output { output[rel.clone()] = Stamp{} }
					}
				}
			}
		}
		return output.clone()
	}
	repositories := s.discover(&s.context, cwd)!
	if repositories.len == 0 { return map[string]Stamp{} }
	for status in s.status(&s.context, &repositories[0])! {
		output[status.rel_path.clone()] = stamp(&status.path)
		if old := status.renamed_from {
			if old !in output { output[old.clone()] = Stamp{} }
		}
	}
	return output
}

pub fn changed_between(start &map[string]Stamp, end &map[string]Stamp) []string {
	mut changed := []string{}
	for path in sorted_keys(end) {
		if path !in start || start[path] != end[path] { changed << path.clone() }
	}
	for path in sorted_keys(start) { if path !in end { changed << path.clone() } }
	return changed
}

pub fn made_by_task(changes []AgentChange, touched &Touched) []AgentChange {
	if !touched.present { return changes.clone() }
	mut result := []AgentChange{}
	for change in changes {
		mut keep := change.rel_path in touched.paths
		if old := change.old_path { keep = keep || old in touched.paths }
		if keep { result << change.clone() }
	}
	return result
}

pub fn without_untouched(changes []AgentChange, before &map[string]Stamp) []AgentChange {
	mut output := []AgentChange{}
	for change in changes {
		if change.rel_path !in before || before[change.rel_path] != stamp(&change.path) {
			output << change.clone()
		}
	}
	return output
}

pub fn (work &Worktrees) save_before(cwd &string, before &map[string]Stamp, dir &string) !bool {
	nested := work.nested_repos(cwd)!
	mut root := nested.base.clone()
	if !nested.nested {
		s := &work.services
		repositories := s.discover(&s.context, cwd)!
		if repositories.len == 0 { return false }
		root = repositories[0].root.clone()
	}
	mut saved := false
	for rel in sorted_keys(before) {
		path := path_join(root, rel)
		if !before[rel].present { continue }
		metadata := os.stat(path.clone()) or { continue }
		if metadata.get_filetype() != .regular || metadata.size > saved_max { continue }
		os.mkdir_all(*dir)!
		os.cp(path, path_join(*dir, saved_name(&rel)))!
		saved = true
	}
	return saved
}

fn (work &Worktrees) restore_content(cwd &string, rev &MaybeString, change &AgentChange, before &map[string]Stamp, saved &MaybeString) !Content {
	if change.rel_path in before {
		if !before[change.rel_path].present { return Content{} }
		if saved.present {
			path := path_join(saved.value, saved_name(&change.rel_path))
			if os.is_file(path) { return content(os.read_bytes(path)!) }
		}
		return worktree_error(.invalid, "${change.rel_path} had changes of yours when the task started that weren't saved; roll it back in Git instead")
	}
	if !rev.present { return Content{} }
	at := change.repo or { cwd.clone() }
	s := &work.services
	repositories := s.discover(&s.context, &at)!
	if repositories.len == 0 { return worktree_error(.invalid, 'not in a git repository') }
	return s.file_bytes(&s.context, &repositories[0], &change.path, &rev.value) or { return err }
}

pub fn (work &Worktrees) restore(cwd &string, rev &MaybeString, change &AgentChange, before &map[string]Stamp, saved &MaybeString) ! {
	bytes := work.restore_content(cwd, rev, change, before, saved)!
	put(&change.path, &bytes)!
}

pub fn (work &Worktrees) plan_restore(at &TaskBase, before &map[string]Stamp, saved &MaybeString, touched &Touched) ![]PutBack {
	changes := made_by_task(at.changes(work, before, &Touched{})!, touched)
	rev := at.rev(work)!
	mut sources := map[string]AgentChange{}
	if rev.present { sources = work.rename_sources(&at.directory, &rev.value)! }
	mut seen := map[string]bool{}
	mut result := []PutBack{}
	for change in changes {
		mut candidates := [change.clone()]
		if change.rel_path in sources {
			source := sources[change.rel_path] or { AgentChange{} }
			candidates << source.clone()
		}
		for candidate in candidates {
			if candidate.rel_path in seen { continue }
			seen[candidate.rel_path.clone()] = true
			bytes := work.restore_content(&at.directory, &rev, candidate, before, saved)!
			result << PutBack{ rel: candidate.rel_path.clone(), path: candidate.path.clone(), content: bytes }
		}
	}
	return result
}

pub fn saved_copy(dir &string, rel &string) Content {
	path := path_join(*dir, saved_name(rel))
	return read_content(&path)
}

pub fn (work &Worktrees) start_turn(cwd &string, dir &string) !TurnStart {
	at := work.turn_repos(cwd)!
	if at.repos.len == 0 { return TurnStart{ stamped: true } }
	s := &work.services
	mut heads := map[string]string{}
	mut head := ?string(none)
	if at.nested {
		for repository in at.repos {
			info := s.head(&s.context, repository)!
			if revision := info.commit { heads[root_key(&repository.root)] = revision.clone() }
		}
	} else {
		info := s.head(&s.context, &at.repos[0])!
		if revision := info.commit { head = revision.clone() }
	}
	before := work.snapshot(cwd)!
	mut saved := map[string]bool{}
	for rel in sorted_keys(&before) {
		path := path_join(at.base, rel)
		value := before[rel]
		if !value.present { continue }
		metadata := os.stat(path.clone()) or { continue }
		if metadata.get_filetype() != .regular || metadata.size > saved_max { continue }
		copy := path_join(*dir, turn_copy_name(&rel, &value))
		if os.is_file(copy) {
			saved[rel.clone()] = true
			continue
		}
		os.mkdir_all(*dir)!
		os.cp(path, copy) or { continue }
		saved[rel.clone()] = true
	}
	return TurnStart{ head: head, heads: heads, before: before, saved: saved, stamped: true }
}

pub fn prune_turn_copies(dir &string, turns &[]TurnStart) {
	mut used := map[string]bool{}
	for turn in turns {
		for rel in sorted_keys(&turn.saved) {
			if name := turn.copy_name(&rel) { used[name.clone()] = true }
		}
	}
	entries := os.ls(*dir) or { return }
	for entry in entries { if entry !in used { os.rm(path_join(*dir, entry)) or {} } }
}

pub fn (work &Worktrees) rewind(cwd &string, start &TurnStart, dir &string, rels &map[string]bool) ![]PutBack {
	at := work.turn_repos(cwd)!
	if at.repos.len == 0 { return []PutBack{} }
	mut lower_counts := map[string]int{}
	for rel, _ in rels { lower_counts[unicode_lower(&rel)]++ }
	mut output := []PutBack{}
	for rel in sorted_keys(rels) {
		path := path_join(at.base, rel)
		if os.is_dir(path) { continue }
		then := work.at_turn_start(&at, &rel, start, dir)!
		case_collision := lower_counts[unicode_lower(&rel)] > 1
		current := existing(&path)
		if !case_collision && current.readable && equal_content(&current.content, &then) {
			continue
		}
		output << PutBack{ rel: rel.clone(), path: path, content: then }
	}
	return output
}

pub fn put_back(planned []PutBack, before &map[string]Stamp, saved &MaybeString) ![]Restamped {
	mut restamped := []Restamped{}
	// Stable removals-first partition retains the source order within each group.
	for present in [false, true] {
		for file in planned {
			if file.content.present != present { continue }
			mut should_restamp := false
			if file.rel in before && before[file.rel].present && file.content.present && saved.present {
				copy := saved_copy(&saved.value, &file.rel)
				should_restamp = copy.present && copy.bytes == file.content.bytes
			}
			put(&file.path, &file.content)!
			if should_restamp {
				restamped << Restamped{ rel: file.rel.clone(), stamp: stamp(&file.path) }
			}
		}
	}
	return restamped
}

pub fn (work &Worktrees) changed_in_turn(cwd &string, start &TurnStart) !TurnChanges {
	end := work.snapshot(cwd)!
	working := changed_between(&start.before, &end)
	mut all := map[string]bool{}
	for rel in working { all[rel.clone()] = true }
	at := work.turn_repos(cwd)!
	s := &work.services
	for repository in at.repos {
		from := at.head_then(start, repository) or { continue }
		info := s.head(&s.context, repository)!
		to := info.commit or { continue }
		if from == to { continue }
		prefix := rel_in(&at.base, &repository.root)!
		for file in s.diff_revisions(&s.context, repository, &from, &to)! {
			if old := file.old_path {
				all[if prefix == '' { old.clone() } else { '${prefix}/${old}' }] = true
			}
			all[if prefix == '' { file.path.clone() } else { '${prefix}/${file.path}' }] = true
		}
	}
	return TurnChanges{ worktree: working, all: all }
}

fn (work &Worktrees) at_turn_start(at &TurnRepos, rel &string, start &TurnStart, dir &string) !Content {
	if *rel in start.before {
		if !start.before[*rel].present { return Content{} }
		if *rel in start.saved {
			if name := start.copy_name(rel) {
				path := path_join(*dir, name)
				copy := read_content(&path)
				if copy.present { return copy.clone() }
			}
		}
		return worktree_error(.invalid, "${*rel} had changes when the turn started that weren't saved; roll it back in Git instead")
	}
	path := path_join(at.base, *rel)
	index := at.owner(&path)
	if index < 0 { return Content{} }
	repository := &at.repos[index]
	head := at.head_then(start, repository) or { return Content{} }
	s := &work.services
	return s.file_bytes(&s.context, repository, &path, &head) or { return err }
}

fn (work &Worktrees) line_stats(old &Content, current &Content) (u32, u32) {
	if (old.present && u8(0) in old.bytes) || (current.present && u8(0) in current.bytes) {
		return 0, 0
	}
	old_text := if old.present { lossy_utf8(&old.bytes) } else { ''.to_owned() }
	new_text := if current.present { lossy_utf8(&current.bytes) } else { ''.to_owned() }
	s := &work.services
	mut added := u32(0)
	mut removed := u32(0)
	for hunk in s.line_diff(&s.context, &old_text, &new_text) {
		added += hunk.lines
		removed += hunk.old_lines
	}
	return added, removed
}

pub fn (work &Worktrees) turn_changes(cwd &string, start &TurnStart, dir &string, changed &map[string]bool) ![]AgentChange {
	at := work.turn_repos(cwd)!
	if at.repos.len == 0 { return []AgentChange{} }
	mut output := []AgentChange{}
	for rel in sorted_keys(changed) {
		path := path_join(at.base, rel)
		now := existing(&path)
		if !now.readable { continue }
		mut kind := ChangeKind.modified
		mut added := u32(0)
		mut removed := u32(0)
		if then := work.at_turn_start(&at, &rel, start, dir) {
			if equal_content(&then, &now.content) { continue }
			kind = if !then.present {
				ChangeKind.added
			} else if !now.content.present {
				ChangeKind.deleted
			} else {
				ChangeKind.modified
			}
			added_lines, removed_lines := work.line_stats(&then, &now.content)
			added = added_lines
			removed = removed_lines
		}
		mut repo := ?string(none)
		if at.nested {
			index := at.owner(&path)
			if index >= 0 { repo = at.repos[index].root.clone() }
		}
		output << AgentChange{ rel_path: rel.clone(), kind: kind, added: added, removed: removed, repo: repo, path: path }
	}
	return output
}

fn (work &Worktrees) selected_encoding(path &string, bytes &[]u8) string {
	s := &work.services
	if loaded := s.load_encoding(&s.context, path) {
		return s.encoding_for_label(&s.context, &loaded) or { 'utf-8'.to_owned() }
	}
	return s.detect_encoding(&s.context, bytes)
}

pub fn (work &Worktrees) turn_text(cwd &string, path &string, start &TurnStart, dir &string) !MaybeString {
	at := work.turn_repos(cwd)!
	if at.repos.len == 0 { return MaybeString{} }
	rel := rel_in(&at.base, path)!
	if rel !in start.before {
		full_path := path_join(at.base, rel)
		index := at.owner(&full_path)
		if index >= 0 {
			if head := at.head_then(start, &at.repos[index]) {
				return work.file_at(cwd, path, &head) or { return err }
			}
		}
	}
	bytes := work.at_turn_start(&at, &rel, start, dir)!
	if !bytes.present { return MaybeString{} }
	encoding := work.selected_encoding(path, &bytes.bytes)
	s := &work.services
	return some_text(s.decode(&s.context, &encoding, &bytes.bytes))
}

pub fn (work &Worktrees) restore_turn(cwd &string, start &TurnStart, dir &string, change &AgentChange) ! {
	at := work.turn_repos(cwd)!
	if at.repos.len == 0 {
		return worktree_error(.unavailable, '${*cwd} is not in a git repository')
	}
	bytes := work.at_turn_start(&at, &change.rel_path, start, dir)!
	put(&change.path, &bytes)!
}

pub fn (work &Worktrees) file_at(cwd &string, path &string, rev &string) !MaybeString {
	at := if work.spans_repos(cwd) { os.dir(*path) } else { cwd.clone() }
	repositories := work.discover(&at)!
	if repositories.len == 0 { return MaybeString{} }
	s := &work.services
	repository := &repositories[0]
	mut encoding := ''
	if loaded := s.load_encoding(&s.context, path) {
		encoding = s.encoding_for_label(&s.context, &loaded) or { 'utf-8'.to_owned() }
	} else {
		bytes := s.file_bytes(&s.context, repository, path, rev)!
		encoding = s.detect_encoding(&s.context, &bytes.bytes)
	}
	bytes := s.file_bytes(&s.context, repository, path, rev)!
	if !bytes.present { return MaybeString{} }
	return some_text(s.decode_raw(&s.context, &encoding, &bytes.bytes))
}
