module agentworktree

import os
import time

pub const remove_attempts = u32(10)
pub const remove_pause = 300 * time.millisecond
pub const saved_max = u64(8 * 1024 * 1024)

fn (work &Worktrees) discover(path &string) ![]Repository {
	s := &work.services
	mut repositories := s.discover(&s.context, path)!
	for mut repository in repositories { repository.execution_allowed = true }
	return repositories
}

fn (work &Worktrees) nested_repos(cwd &string) !TurnRepos {
	directory := canonical(cwd) or { return TurnRepos{} }
	s := &work.services
	found := s.repositories(&s.context, &directory)!
	mut nested := false
	for root in found {
		if !component_prefix(root, &directory) {
			nested = true
			break
		}
	}
	if !nested { return TurnRepos{} }
	mut base := directory.clone()
	mut ancestor := ''
	for root in found {
		if component_prefix(root, &directory) && (ancestor == '' || root > ancestor) {
			ancestor = root.clone()
		}
	}
	if ancestor != '' { base = ancestor.clone() }
	mut repositories := []Repository{}
	for root in found {
		opened := work.discover(root)!
		for repository in opened { repositories << repository.clone() }
	}
	return TurnRepos{ base: base, repos: repositories, nested: true }
}

pub fn (work &Worktrees) spans_repos(cwd &string) bool {
	nested := work.nested_repos(cwd) or { return false }
	return nested.nested
}

fn (work &Worktrees) turn_repos(cwd &string) !TurnRepos {
	nested := work.nested_repos(cwd)!
	if nested.nested { return nested }
	repositories := work.discover(cwd)!
	if repositories.len == 0 { return TurnRepos{} }
	return TurnRepos{ base: repositories[0].root.clone(), repos: repositories }
}

fn owning_repo(repositories &[]Repository, path &string) int {
	mut index := -1
	mut length := 0
	for i, repository in repositories {
		if component_prefix(&repository.root, path) && repository.root.len >= length {
			index = i
			length = repository.root.len
		}
	}
	return index
}

fn (at &TurnRepos) owner(path &string) int { return owning_repo(&at.repos, path) }

fn (at &TurnRepos) head_then(start &TurnStart, repo &Repository) ?string {
	if at.nested {
		key := root_key(&repo.root)
		if key !in start.heads { return none }
		return start.heads[key].clone()
	}
	if head := start.head { return head.clone() }
	return none
}

fn nested_rel(base &string, repository &Repository, roots &[]string, path &string) ?string {
	rel := relative(base, path) or { return none }
	if os.is_dir(*path) { return none }
	for root in roots {
		if *root != repository.root && component_prefix(&repository.root, root) && component_prefix(root, path) {
			return none
		}
	}
	raw := rel.bytes()
	return lossy_utf8(&raw).replace('\\', '/')
}

fn (work &Worktrees) nested_changes(base &string, repositories &[]Repository, touched &Touched) ![]AgentChange {
	mut roots := []string{}
	for repository in repositories { roots << repository.root.clone() }
	mut owners := map[string]bool{}
	mut restrict := touched.present
	for root in roots {
		rel := relative(base, root) or {
			restrict = false
			break
		}
		raw := rel.bytes()
		if path_join(*base, lossy_utf8(&raw).replace('\\', '/')) != root {
			restrict = false
			break
		}
	}
	if restrict {
		for rel, _ in touched.paths {
			path := path_join(*base, rel)
			index := owning_repo(repositories, &path)
			if index >= 0 { owners[repositories[index].root.clone()] = true }
		}
	}
	s := &work.services
	mut output := []AgentChange{}
	mut seen := map[string]bool{}
	for repository in repositories {
		if restrict && repository.root !in owners { continue }
		head := s.head(&s.context, repository)!
		mut listed := []AgentChange{}
		if revision := head.commit {
			listed = work.changes(&repository.root, &revision)!
		} else {
			for status in s.status(&s.context, repository)! {
				if os.is_file(status.path) {
					listed << added(status.path.clone(), status.rel_path.clone())
				}
			}
		}
		for change in listed {
			rel := nested_rel(base, repository, &roots, &change.path) or { continue }
			if change.path in seen { continue }
			seen[change.path.clone()] = true
			mut item := change.clone()
			item.rel_path = rel.clone()
			item.old_path = none
			item.repo = repository.root.clone()
			output << item
		}
	}
	output.sort(a.rel_path < b.rel_path)
	return output
}

fn (work &Worktrees) repo_at(path &string) !Repository {
	repositories := work.discover(path)!
	if repositories.len == 0 {
		return worktree_error(.unavailable, '${*path} is not in a git repository')
	}
	return repositories[0].clone()
}

pub fn (work &Worktrees) head_of(path &string) !(string, string) {
	repository := work.repo_at(path)!
	s := &work.services
	info := s.branch_info(&s.context, &repository)!
	commit := info.commit or { return worktree_error(.unavailable, 'the repository has no commits yet') }
	branch := info.branch or { commit.clone() }
	return branch.clone(), commit.clone()
}

pub fn (work &Worktrees) head_commit(cwd &string) !MaybeString {
	if work.spans_repos(cwd) { return some_text('HEAD'.to_owned()) }
	repositories := work.discover(cwd)!
	if repositories.len == 0 { return MaybeString{} }
	s := &work.services
	head := s.head(&s.context, &repositories[0])!
	if commit := head.commit { return some_text(commit.clone()) }
	return MaybeString{}
}

pub fn (work &Worktrees) create(project_root &string, worktrees_dir &string, title &string, requested_base ?string) !Created {
	repository := work.repo_at(project_root)!
	s := &work.services
	mut base := ''
	mut base_commit := ''
	if requested := requested_base { base = requested.trim_space() }
	if base != '' {
		resolved := s.merge_base(&s.context, &repository, &base, &base)!
		if !resolved.present { return worktree_error(.not_found, 'no branch or revision ${base}') }
		base_commit = resolved.bytes.bytestr()
	} else {
		branch, commit := work.head_of(project_root)!
		base = branch.clone()
		base_commit = commit.clone()
	}
	os.mkdir_all(*worktrees_dir) or { return worktree_error(.internal, err.msg()) }
	initial := slugify(title)
	mut slug := initial.clone()
	mut number := u64(2)
	for {
		path := path_join(*worktrees_dir, slug)
		reference := 'refs/heads/agent/${slug}'
		resolved := s.merge_base(&s.context, &repository, &reference, &reference) or { Content{} }
		if !os.exists(path) && !resolved.present { break }
		slug = '${initial}-${number}'
		number++
	}
	path := path_join(*worktrees_dir, slug)
	branch := 'agent/${slug}'
	s.add_worktree(&s.context, &repository, &path, &base_commit, &branch)!
	return Created{ path: path, branch: branch, base: base, base_commit: base_commit }
}

pub interface RetryOperation {
mut:
	run() !
}

pub fn retrying(attempts u32, pause time.Duration, mut operation RetryOperation) ! {
	for attempt := u32(1); attempt < attempts; attempt++ {
		operation.run() or {
			if err.code() == 2 { return }
			time.sleep(pause)
			continue
		}
		return
	}
	operation.run() or { if err.code() != 2 { return err } }
}

struct RemoveDirectory {
	path string
}

fn (mut operation RemoveDirectory) run() ! {
	if !os.exists(operation.path) { return error_with_code('folder no longer exists', 2) }
	os.rmdir_all(operation.path)!
}

pub fn (work &Worktrees) remove(project_root &string, worktrees_dir &string, path &string) ! {
	repository := work.repo_at(project_root)!
	s := &work.services
	s.remove_worktree(&s.context, &repository, path, true) or {
		if !os.exists(*path) { return }
		if !component_prefix(worktrees_dir, path) || *path == *worktrees_dir { return err }
		mut operation := RemoveDirectory{ path: path.clone() }
		retrying(remove_attempts, remove_pause, mut operation) or { return worktree_error(.internal, '${*path}: ${err.msg()}') }
		return
	}
}

pub fn (work &Worktrees) changes(cwd &string, base &string) ![]AgentChange {
	repositories := work.discover(cwd)!
	if repositories.len == 0 { return []AgentChange{} }
	repository := &repositories[0]
	s := &work.services
	mut stats := map[string]Numstat{}
	for entry in s.numstat_worktree(&s.context, repository, base)! {
		stats[entry.path.clone()] = entry.clone()
	}
	mut output := []AgentChange{}
	mut tracked := map[string]bool{}
	for file in s.diff_worktree(&s.context, repository, base)! {
		statistic := stats[file.path] or { Numstat{} }
		output << AgentChange{ path: path_join(&repository.root, &file.path), rel_path: file.path.clone(), kind: file.kind, added: statistic.added, removed: statistic.removed, old_path: file.old_path }
		tracked[file.path.clone()] = true
	}
	for status in s.status(&s.context, repository)! {
		if status.unstaged == ?ChangeKind(.untracked) && status.rel_path !in tracked {
			output << added(status.path.clone(), status.rel_path.clone())
		}
	}
	output.sort(a.rel_path < b.rel_path)
	return output
}

pub fn (work &Worktrees) rename_sources(cwd &string, rev &string) !map[string]AgentChange {
	mut result := map[string]AgentChange{}
	if work.spans_repos(cwd) { return result.clone() }
	repositories := work.discover(cwd)!
	if repositories.len == 0 { return result.clone() }
	s := &work.services
	repository := &repositories[0]
	for file in s.diff_worktree(&s.context, repository, rev)! {
		old := file.old_path or { continue }
		if old == file.path { continue }
		result[file.path.clone()] = AgentChange{ path: path_join(&repository.root, &old), rel_path: old.clone(), kind: .deleted }
	}
	return result.clone()
}

pub fn (work &Worktrees) commits(cwd &string, base &string, head &string) ![]AgentCommit {
	if *base == *head { return []AgentCommit{} }
	repositories := work.discover(cwd)!
	if repositories.len == 0 { return []AgentCommit{} }
	repository := &repositories[0]
	s := &work.services
	range_ := '${*base}..${*head}'
	mut output := []AgentCommit{}
	for commit in s.log(&s.context, repository, &range_)! {
		parent := if commit.parents.len != 0 {
			?string(commit.parents[0].clone())
		} else {
			?string(none)
		}
		mut stats := map[string]Numstat{}
		if previous := parent {
			for item in s.diff_numstat(&s.context, repository, &previous, &commit.id)! {
				stats[item.path.clone()] = item.clone()
			}
		}
		mut files := []AgentChange{}
		for file in s.commit_files(&s.context, repository, &commit.id)! {
			statistic := stats[file.path] or { Numstat{} }
			files << AgentChange{ path: path_join(&repository.root, &file.path), rel_path: file.path.clone(), kind: file.kind, added: statistic.added, removed: statistic.removed, old_path: file.old_path }
		}
		files.sort(a.rel_path < b.rel_path)
		output << AgentCommit{ id: commit.id.clone(), short_id: commit.short_id.clone(), summary: commit.summary.clone(), message: commit.message.clone(), time_ms: commit.time_ms, parent: parent, files: files }
	}
	return output
}

pub fn (base &TaskBase) changes(work &Worktrees, before &map[string]Stamp, touched &Touched) ![]AgentChange {
	if touched.present && touched.paths.len == 0 { return []AgentChange{} }
	listed := base.read_changes(work, before, touched)!
	return made_by_task(listed, touched)
}

fn (base &TaskBase) read_changes(work &Worktrees, before &map[string]Stamp, touched &Touched) ![]AgentChange {
	cwd := &base.directory
	if base.kind == .worktree {
		rev := base.start or { return error('worktree task is missing its base revision') }
		return without_untouched(work.changes(cwd, &rev)!, before)
	}
	nested := work.nested_repos(cwd)!
	if nested.nested {
		return without_untouched(work.nested_changes(&nested.base, &nested.repos, touched)!, before)
	}
	repositories := work.discover(cwd)!
	if repositories.len == 0 { return []AgentChange{} }
	repository := &repositories[0]
	s := &work.services
	info := s.branch_info(&s.context, repository)!
	mut listed := []AgentChange{}
	if head := info.commit {
		listed = work.changes(cwd, &head)!
	} else {
		for status in s.status(&s.context, repository)! {
			if os.is_file(status.path) {
				listed << added(status.path.clone(), status.rel_path.clone())
			}
		}
		listed.sort(a.rel_path < b.rel_path)
	}
	filtered := without_untouched(listed, before)
	start := base.start or { return filtered.clone() }
	if info.commit == ?string(start) { return filtered.clone() }
	mut since_start := map[string]bool{}
	for file in s.diff_worktree(&s.context, repository, &start)! {
		since_start[file.path.clone()] = true
		if old := file.old_path { since_start[old.clone()] = true }
	}
	mut untracked := map[string]bool{}
	for status in s.status(&s.context, repository)! {
		if status.unstaged == ?ChangeKind(.untracked) { untracked[status.rel_path.clone()] = true }
	}
	mut output := []AgentChange{}
	for change in filtered {
		if change.rel_path in before {
			output << change.clone()
			continue
		}
		at_start := s.file_bytes(&s.context, repository, &change.path, &start) or {
			output << change.clone()
			continue
		}
		if !at_start.present {
			output << change.clone()
			continue
		}
		if change.rel_path !in untracked {
			if change.rel_path in since_start { output << change.clone() }
			continue
		}
		current := read_content(&change.path)
		if !current.present || (current.bytes != at_start.bytes && crlf_to_lf(&current.bytes) != at_start.bytes) {
			output << change.clone()
		}
	}
	return output
}

pub fn (base &TaskBase) grouped_changes(work &Worktrees, before &map[string]Stamp) !AgentChanges {
	cwd := &base.directory
	if work.spans_repos(cwd) {
		return AgentChanges{ uncommitted: base.changes(work, before, &Touched{})! }
	}
	repositories := work.discover(cwd)!
	if repositories.len == 0 { return AgentChanges{} }
	s := &work.services
	info := s.head(&s.context, &repositories[0])!
	mut listed := []AgentChange{}
	if head := info.commit {
		listed = work.changes(cwd, &head)!
	} else {
		for status in s.status(&s.context, &repositories[0])! {
			if os.is_file(status.path) {
				listed << added(status.path.clone(), status.rel_path.clone())
			}
		}
		listed.sort(a.rel_path < b.rel_path)
	}
	mut history := []AgentCommit{}
	if base.kind == .worktree {
		if head := info.commit {
			previous := base.start or { return error('worktree task is missing its base revision') }
			history = work.commits(cwd, &previous, &head)!
		}
	}
	return AgentChanges{ uncommitted: without_untouched(listed, before), commits: history }
}

pub fn (base &TaskBase) rev(work &Worktrees) !MaybeString {
	if base.kind == .worktree {
		if start := base.start { return some_text(start.clone()) }
		return error('worktree task is missing its base revision')
	}
	if work.spans_repos(&base.directory) { return some_text('HEAD'.to_owned()) }
	repositories := work.discover(&base.directory)!
	if repositories.len == 0 { return MaybeString{} }
	repository := &repositories[0]
	s := &work.services
	info := s.branch_info(&s.context, repository)!
	mut valid_start := ''
	if start := base.start {
		resolved := s.merge_base(&s.context, repository, &start, &start) or { Content{} }
		if resolved.present { valid_start = start.clone() }
	}
	if head := info.commit {
		if valid_start != '' && valid_start != head {
			ancestor := s.merge_base(&s.context, repository, &valid_start, &head)!
			if !ancestor.present || ancestor.bytes.bytestr() != valid_start {
				return some_text(valid_start.clone())
			}
		}
		return some_text(head.clone())
	}
	if valid_start != '' { return some_text(valid_start.clone()) }
	return MaybeString{}
}
