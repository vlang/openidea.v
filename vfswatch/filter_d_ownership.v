module vfswatch

import os

// Rust Path equality removes repeated separators and interior `.` components,
// but preserves `..` instead of resolving it through possible symlinks.
fn path_key(path &string) string {
	mut text := path.clone()
	$if windows {
		text = text.replace('\\', '/')
	}
	mut parts := []string{}
	for p in text.split('/') {
		if p.len > 0 && p != '.' { parts << p.clone() }
	}
	joined := parts.join('/')
	if text.starts_with('/') { return '/' + joined }
	if text == '.' || text.starts_with('./') {
		return if joined.len == 0 { '.'.to_owned() } else { './' + joined }
	}
	return joined.clone()
}

fn compare_paths(a &string, b &string) int {
	left := path_key(a).split('/')
	right := path_key(b).split('/')
	count := if left.len < right.len { left.len } else { right.len }
	for i in 0 .. count {
		if left[i] < right[i] { return -1 }
		if left[i] > right[i] { return 1 }
	}
	return if left.len < right.len {
		-1
	} else if left.len > right.len {
		1
	} else {
		0
	}
}

fn relative_path(path &string, root &string) ?string {
	p := path_key(path)
	r := path_key(root)
	if p == r { return ''.to_owned() }
	prefix := if r.ends_with('/') { r.clone() } else { r + '/' }
	if p.starts_with(prefix) { return p[prefix.len..].clone() }
	return none
}

fn below(path &string, root &string) bool {
	if _ := relative_path(path, root) { return true }
	return false
}

fn normal_parts(path &string) []string {
	return path_key(path).split('/').filter(it.len > 0 && it != '..' && it != '.')
}

fn symlink_exists(path &string) bool {
	os.lstat(*path) or { return false }
	return true
}

fn real_dir(path &string) bool {
	info := os.lstat(*path) or { return false }
	return info.get_filetype() == .directory
}

fn info_exclude(path &string) bool {
	p := path_key(path)
	return p == '.git/info/exclude' || p.ends_with('/.git/info/exclude')
}

fn sorted_unique(values &[]string) []string {
	mut seen := map[string]string{}
	for v in values {
		key := path_key(v)
		if key !in seen { seen[key] = v.clone() }
	}
	mut keys := seen.keys()
	keys.sort_with_compare(compare_paths)
	mut out := []string{}
	for key in keys { out << seen[key].clone() }
	return out
}

pub fn worktree_metadata(parts &[]string) bool {
	if parts.len <= 1 { return true }
	if parts.len == 2 {
		return parts[1] in ['HEAD', 'index', 'config.worktree', 'gitdir', 'commondir', 'locked',
			'refs']
	}
	return parts[1] == 'refs'
}

pub fn watch_worktree_dir(parts &[]string) bool { return parts.len <= 1 || parts[1] == 'refs' }

pub fn git_internal(rel &string) ?bool {
	parts := normal_parts(rel)
	idx := parts.index('.git')
	if idx < 0 { return none }
	rest := parts[idx + 1..]
	if rest.len == 0 { return true }
	if rest.len == 1 {
		return rest[0] in ['HEAD', 'index', 'config', 'config.worktree', 'packed-refs', 'refs',
			'worktrees', 'info']
	}
	metadata := rest[0] == 'refs' || (rest[0] == 'worktrees' && worktree_metadata(&rest[1..]))
	return metadata && !rest.last().ends_with('.lock')
}

fn (f &EventFilter) match_exclude(rel &string, ancestors bool) bool {
	cell := f.cell.get()
	patterns := <-cell.excludes.cell.get().gate
	result := cell.dependencies.match_exclude(&cell.dependencies.context, &patterns, rel, ancestors)
	cell.excludes.cell.get().gate <- patterns
	return result
}

pub fn (f &EventFilter) set_excludes(excludes []string) {
	gate := f.cell.get().excludes.cell.get().gate
	mut old := <-gate
	old.clear()
	gate <- excludes
}

pub fn (f &EventFilter) should_watch_dir(dir &string) bool {
	return f.should_watch_dir_inner(dir, false)
}

pub fn (f &EventFilter) should_watch_child_dir(dir &string) bool {
	return f.should_watch_dir_inner(dir, true)
}

fn (f &EventFilter) should_watch_dir_inner(dir &string, parent_ok bool) bool {
	rel := relative_path(dir, &f.cell.get().root_path) or { return false }
	if rel.len == 0 { return true }
	parts := path_key(&rel).split('/')
	idx := parts.index('.git')
	if idx >= 0 {
		rest := parts[idx + 1..]
		if rest.len == 0 { return true }
		if rest[0] == 'refs' { return true }
		if rest[0] == 'worktrees' { return watch_worktree_dir(&rest[1..]) }
		return rest.len == 1 && rest[0] == 'info'
	}
	return !f.match_exclude(&rel, !parent_ok)
}

fn (f &EventFilter) ignored(path &string, is_dir bool, self_only bool) bool {
	d := &f.cell.get().dependencies
	return d.is_ignored(&d.context, path, is_dir, self_only)
}

fn (f &EventFilter) atomic_temp(path &string) bool {
	d := &f.cell.get().dependencies
	return d.is_atomic_temp(&d.context, path)
}

fn (f &EventFilter) invalidate(dir &string, tree bool) {
	d := &f.cell.get().dependencies
	d.invalidate(&d.context, dir, tree)
}

fn (f &EventFilter) reload_repo_level() {
	d := &f.cell.get().dependencies
	d.reload_repo_level(&d.context)
}

pub fn (f &EventFilter) report_discovered(path &string, is_dir bool, mut found FsBatch) {
	rel := relative_path(path, &f.cell.get().root_path) or { return }
	if _ := git_internal(&rel) { return }
	if f.match_exclude(&rel, true) || f.atomic_temp(path) { return }
	if f.ignored(path, is_dir, false) {
		found.ignored << path.clone()
	} else {
		found.created << path.clone()
	}
}

pub fn merge(prev ?Change, next Change) Change {
	p := prev or { return next }
	if p == .vcs || next == .vcs { return .vcs }
	if p == .transient && next == .modified { return .transient }
	if p in [.created, .transient] && next in [.modified, .created] { return .created }
	if p in [.created, .transient] && next == .removed { return .transient }
	if p in [.removed, .modified] && next in [.created, .modified] { return .modified }
	if next == .removed { return .removed }
	return p
}

struct Changes {
mut:
	kinds map[string]Change
	names map[string]string
}

fn (f &EventFilter) classify(path &string, incoming Change, mut out Changes) {
	mut change := incoming
	if rel := relative_path(path, &f.cell.get().root_path) {
		if rel.len == 0 { return }
		if metadata := git_internal(&rel) {
			if !metadata || (change == .modified && os.is_dir(*path)) { return }
			change = .vcs
		} else if f.atomic_temp(path) {
			return
		}
	} else if f.atomic_temp(path) {
		return
	}
	key := path_key(path)
	previous := if key in out.kinds { ?Change(out.kinds[key]) } else { ?Change(none) }
	out.kinds[key.clone()] = merge(previous, change)
	if key !in out.names { out.names[key.clone()] = path.clone() }
}

pub fn is_change_event(event &Event) bool { return event.kind != .access }

pub fn is_dir_touch(event &Event) bool {
	if event.kind !in [.modify, .rename_both, .rename_from, .rename_to, .rename_any, .rename_other] {
		return false
	}
	for path in event.paths { if !os.is_dir(path) { return false } }
	return true
}

fn classify_event(f &EventFilter, event &Event, mut changes Changes) {
	if event.kind == .access { return }
	if event.kind == .rename_both && event.paths.len == 2 {
		f.classify(&event.paths[0], .removed, mut changes)
		f.classify(&event.paths[1], .created, mut changes)
		return
	}
	for path in event.paths {
		change := match event.kind {
			.create, .rename_to { Change.created }
			.remove, .rename_from { Change.removed }
			.rename_any, .rename_other, .rename_both {
				if symlink_exists(&path) { Change.created } else { Change.removed }
			}
			else { Change.modified }
		}
		f.classify(&path, change, mut changes)
	}
}

pub fn (f &EventFilter) batch(events &[]Event) FsBatch {
	batch, _ := f.batch_detailed(events)
	return batch
}

pub fn (f &EventFilter) batch_detailed(events &[]Event) (FsBatch, []string) {
	mut changes := Changes{}
	for event in events { if is_change_event(event) { classify_event(f, event, mut changes) } }
	mut rule_dirs := []string{}
	mut repo_reload := false
	for event in events {
		if event.kind in [.access, .any, .other] { continue }
		for path in event.paths {
			if os.base(path.clone()) in ['.gitignore', '.ignore'] {
				dir := os.dir(path.clone())
				f.invalidate(&dir, false)
				rule_dirs << dir.clone()
			}
			if info_exclude(&path) { repo_reload = true }
		}
	}
	if repo_reload {
		f.reload_repo_level()
		rule_dirs << f.cell.get().root_path.clone()
	}
	mut keys := changes.kinds.keys()
	keys.sort_with_compare(compare_paths)
	for key in keys {
		if changes.kinds[key] !in [.modified, .vcs] {
			name := changes.names[key].clone()
			f.invalidate(&name, true)
		}
	}
	mut batch := FsBatch{}
	mut excluded_dirs := []string{}
	for key in keys {
		path := changes.names[key].clone()
		mut change := changes.kinds[key]
		if change == .vcs {
			batch.vcs << path.clone()
			continue
		}
		exists := symlink_exists(&path)
		if change == .created && !exists { continue }
		if change == .transient { change = if exists { Change.created } else { Change.removed } }
		if change == .modified && !exists { change = .removed }
		if change == .removed && exists { change = .modified }
		if rel := relative_path(&path, &f.cell.get().root_path) {
			is_dir := real_dir(&path)
			excluded := f.match_exclude(&rel, true)
			ignored := !excluded && f.ignored(&path, is_dir || change == .removed, false)
			self_excluded := (is_dir || change == .removed) && (f.match_exclude(&rel, false) || f.ignored(&path, true, true))
			if !self_excluded && (excluded || ignored) {
				if change != .modified { excluded_dirs << os.dir(path.clone()) }
				if ignored { batch.ignored << path.clone() }
				continue
			}
			if ignored { batch.ignored << path.clone() }
		}
		match change {
			.created { batch.created << path.clone() }
			.removed { batch.removed << path.clone() }
			else { batch.modified << path.clone() }
		}
	}
	batch.excluded_dirs = sorted_unique(&excluded_dirs)
	batch.ignore_rules = sorted_unique(&rule_dirs)
	return batch.clone(), batch.ignore_rules.clone()
}
