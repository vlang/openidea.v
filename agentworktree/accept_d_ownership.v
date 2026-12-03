module agentworktree

import os

fn (work &Worktrees) accept_target(repository &Repository, local_root &string, base &string, rel &string) !Existing {
	in_task := path_join(repository.root, *rel)
	current := read_content(&in_task)
	local_path := path_join(*local_root, *rel)
	local_bytes := existing(&local_path)
	if !local_bytes.readable { return Existing{} }
	if equal_content(&local_bytes.content, &current) {
		return Existing{ readable: true, content: current.clone() }
	}
	s := &work.services
	base_bytes := s.file_bytes(&s.context, repository, &in_task, base)!
	mut unchanged := equal_content(&local_bytes.content, &base_bytes)
	if local_bytes.content.present && base_bytes.present {
		unchanged = unchanged || crlf_to_lf(&local_bytes.content.bytes) == base_bytes.bytes
	}
	if unchanged { return Existing{ readable: true, content: current.clone() } }
	return Existing{}
}

fn accept_write(local_root &string, rel &string, bytes &Content) ! {
	path := path_join(*local_root, *rel)
	current := read_content(&path)
	if equal_content(&current, bytes) { return }
	put(&path, bytes)!
}

fn (work &Worktrees) accept_apply(repository &Repository, local_root &string, base &string, rel &string) !bool {
	result := work.accept_target(repository, local_root, base, rel)!
	if !result.readable { return false }
	accept_write(local_root, rel, &result.content)!
	return true
}

fn skip(path &string) AgentAcceptSkipped {
	return AgentAcceptSkipped{ path: path.clone(), reason: 'the checkout has changes of its own to it; accept it by hand' }
}

fn refuse(path &string) AgentAcceptSkipped {
	return AgentAcceptSkipped{ path: path.clone(), reason: "it leads into git's own files or through a link, so it is not copied" }
}

pub fn (work &Worktrees) accept(root &string, cwd &string, base &string, changes &[]AgentChange) !AgentAcceptOutcome {
	repository := work.repo_at(cwd)!
	checkout_repos := work.discover(root)!
	local_root := if checkout_repos.len == 0 {
		root.clone()
	} else {
		checkout_repos[0].root.clone()
	}
	task_side := new_confined(&repository.root, &[repository.clone()])!
	checkout_side := new_confined(&local_root, &checkout_repos)!
	s := &work.services
	mut renamed_from := map[string]string{}
	for file in s.diff_worktree(&s.context, &repository, base)! {
		if old := file.old_path { renamed_from[file.path.clone()] = old.clone() }
	}
	mut accepted := []string{cap: changes.len}
	mut skipped := []AgentAcceptSkipped{}
	for change in changes {
		rel := &change.rel_path
		old := renamed_from[*rel] or { '' }
		if !task_side.allows(rel) || !checkout_side.allows(rel) {
			skipped << refuse(rel)
			continue
		}
		if old != '' && (!task_side.allows(&old) || !checkout_side.allows(&old)) {
			skipped << refuse(&old)
			continue
		}
		case_only := old != '' && old != *rel && unicode_lower(&old) == unicode_lower(rel)
		if case_only {
			old_path := path_join(local_root, old)
			new_path := path_join(local_root, *rel)
			if same_file(&old_path, &new_path) {
				os.rename(old_path, new_path)!
			} else {
				old_target := work.accept_target(&repository, &local_root, base, &old)!
				if !old_target.readable {
					skipped << skip(&old)
					continue
				}
				task_path := path_join(repository.root, *rel)
				task_bytes := read_content(&task_path)
				at_new := existing(&new_path)
				if !at_new.readable || (at_new.content.present && !equal_content(&at_new.content, &task_bytes)) {
					skipped << skip(rel)
					continue
				}
				accept_write(&local_root, rel, &task_bytes)!
				accept_write(&local_root, &old, &old_target.content)!
				accepted << rel.clone()
				continue
			}
		}
		if !work.accept_apply(&repository, &local_root, base, rel)! {
			skipped << skip(rel)
			continue
		}
		accepted << rel.clone()
		if !case_only && old != '' && !work.accept_apply(&repository, &local_root, base, &old)! {
			skipped << skip(&old)
		}
	}
	return AgentAcceptOutcome{ accepted: accepted, skipped: skipped }
}

fn put(path &string, value &Content) ! {
	if value.present {
		parent := os.dir(*path)
		if parent != '' { os.mkdir_all(parent)! }
		os.write_file_array(*path, value.bytes)!
	} else {
		os.rm(*path) or { if err.code() != 2 { return err } }
	}
}
