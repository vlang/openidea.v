module vfswatch

import os
import sync.arc
import time

// Deliberately scoped fixture for the unselected rules.rs engine. It supports
// only the literal, suffix and directory patterns used by this source's tests;
// production never selects it as a replacement for the real glob/cache engine.
struct FixtureContext implements Drop {
mut:
	root  string
	cache chan map[string]string
}

fn (ctx &FixtureContext) description() string { return 'rank 21 test rule fixture' }

fn (mut ctx FixtureContext) drop() {
	mut cache := <-ctx.cache
	cache.clear()
	ctx.cache.close()
	ctx.root = ''
}

fn fixture_dependencies(root &string) Dependencies {
	cache := chan map[string]string{cap: 1}
	cache <- map[string]string{}
	return Dependencies{ context: FixtureContext{ root: root.clone(), cache: cache }, match_exclude: fixture_excluded, is_ignored: fixture_ignored, invalidate: fixture_invalidate, reload_repo_level: fixture_reload, repo_root: fixture_repo_root, is_atomic_temp: fixture_atomic, read_dir: fixture_read_dir }
}

fn fixture_filter(root &string, excludes []string) EventFilter {
	return new_event_filter(root.clone(), excludes, fixture_dependencies(root))
}

fn fixture_pattern(pattern &string, rel &string) bool {
	trimmed := pattern.trim_space().trim_right('/').clone()
	anchored := trimmed.starts_with('/')
	unanchored := trimmed.trim_left('/').clone()
	p := if unanchored.starts_with('**/') { unanchored[3..].clone() } else { unanchored.clone() }
	name := os.base(rel.clone())
	if !p.contains('/') && !anchored {
		if p.starts_with('*') { return name.ends_with(p[1..]) }
		return name == p
	}
	if p.starts_with('*') { return rel.ends_with(p[1..]) }
	return *rel == p
}

fn fixture_excluded(_ &DependencyContext, patterns &[]string, rel &string, ancestors bool) bool {
	mut candidate := rel.clone()
	for {
		for pattern in patterns { if fixture_pattern(pattern, &candidate) { return true } }
		if !ancestors || candidate.len == 0 || candidate == '.' { break }
		parent := os.dir(candidate.clone())
		if parent == candidate { break }
		candidate = parent.clone()
	}
	return false
}

fn fixture_read(ctx &FixtureContext, path &string) string {
	mut cache := <-ctx.cache
	if *path !in cache { cache[path.clone()] = os.read_file(*path) or { ''.to_owned() } }
	text := cache[*path].clone()
	ctx.cache <- cache
	return text
}

fn fixture_ignored(context &DependencyContext, path &string, is_dir bool, self_only bool) bool {
	if context is FixtureContext { return fixture_match(context, path, is_dir, self_only) }
	panic('wrong test context')
}

fn fixture_match(ctx &FixtureContext, path &string, is_dir bool, self_only bool) bool {
	mut directories := []string{}
	mut at := os.dir(path.clone())
	for below(&at, &ctx.root) {
		directories << at.clone()
		if at == ctx.root { break }
		at = os.dir(at.clone())
	}
	directories.reverse_in_place()
	mut ignored := false
	mut rule_files := []string{}
	rule_files << os.join_path(ctx.root, '.git', 'info', 'exclude')
	for dir in directories {
		rule_files << os.join_path(dir, '.gitignore')
		rule_files << os.join_path(dir, '.ignore')
	}
	for file in rule_files {
		base := if info_exclude(&file) { ctx.root.clone() } else { os.dir(file.clone()) }
		rel := relative_path(path, &base) or { continue }
		text := fixture_read(ctx, &file)
		for line in text.split_into_lines() {
			if line.len == 0 || line.starts_with('#') { continue }
			negative := line.starts_with('!')
			pattern := if negative { line[1..].clone() } else { line.clone() }
			mut candidate := rel.clone()
			mut candidate_dir := is_dir
			for {
				if (!pattern.ends_with('/') || candidate_dir) && fixture_pattern(&pattern, &candidate) {
					ignored = !negative
					break
				}
				if self_only || candidate == '.' || candidate.len == 0 { break }
				parent := os.dir(candidate.clone())
				if parent == candidate { break }
				candidate = parent.clone()
				candidate_dir = true
			}
		}
	}
	return ignored
}

fn fixture_invalidate(context &DependencyContext, dir &string, tree bool) {
	if context is FixtureContext {
		mut cache := <-context.cache
		for key in cache.keys() {
			parent := os.dir(key.clone())
			if (tree && below(&key, dir)) || (!tree && parent == *dir) { cache.delete(key) }
		}
		context.cache <- cache
	}
}

fn fixture_reload(context &DependencyContext) {
	if context is FixtureContext {
		mut cache := <-context.cache
		for key in cache.keys() { if info_exclude(&key) { cache.delete(key) } }
		context.cache <- cache
	}
}

fn fixture_repo_root(context &DependencyContext) ?string {
	if context is FixtureContext {
		if os.exists(os.join_path(context.root, '.git')) { return context.root.clone() }
	}
	return none
}

fn fixture_atomic(_ &DependencyContext, path &string) bool {
	name := os.base(path.clone())
	return name.starts_with('.') && name.contains('.openidea-tmp-')
}

fn fixture_read_dir(_ &DependencyContext, dir &string, _ &[]string, _ bool) ![]FileEntry {
	mut entries := []FileEntry{}
	for name in os.ls(*dir)! {
		path := os.join_path(*dir, name)
		entries << FileEntry{
			name: name.clone()
			path: path.clone()
			kind: if real_dir(&path) {
				EntryKind.dir
			} else {
				EntryKind.file
			}
		}
	}
	return entries
}

struct BatchCell implements Drop {
	gate chan []FsBatch
}

fn (mut c BatchCell) drop() {
	mut batches := <-c.gate
	batches.clear()
	c.gate.close()
}

struct BatchSink implements IClone, Drop {
	cell arc.Arc[BatchCell]
}

fn batch_sink() BatchSink {
	gate := chan []FsBatch{cap: 1}
	gate <- []FsBatch{}
	return BatchSink{ cell: arc.new(BatchCell{ gate: gate }) }
}

fn (s &BatchSink) clone() BatchSink { return BatchSink{ cell: s.cell.clone() } }

fn (mut s BatchSink) drop() { s.cell.drop() }

fn (_ &BatchSink) description() string { return 'test batch recorder' }

fn (s &BatchSink) snapshot() []FsBatch {
	data := <-s.cell.get().gate
	result := data.clone()
	s.cell.get().gate <- data
	return result
}

fn record_batch(context &EmitContext, batch &FsBatch) {
	if context is BatchSink {
		mut data := <-context.cell.get().gate
		data << batch.clone()
		context.cell.get().gate <- data
	}
}

fn output(sink &BatchSink) Emit { return Emit{ context: sink.clone(), on_change: record_batch } }

fn temp_root() string {
	root := os.join_path(os.temp_dir(), 'vfswatch_${time.sys_mono_now()}')
	os.mkdir_all(root) or { panic(err) }
	return os.real_path(root)
}

fn dirs(root &string, names []string) {
	for name in names { os.mkdir_all(os.join_path(*root, name)) or { panic(err) } }
}

fn write(root &string, rel string, text string) {
	path := os.join_path(*root, rel)
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path, text) or { panic(err) }
}

fn join(root &string, rel string) string { return os.join_path(*root, rel) }

fn ev(kind EventKind, paths []string) Event { return Event{ kind: kind, paths: paths } }

fn push_event(mut pending PendingEvents, filter &EventFilter, event &Event) {
	mut changes := QueuedChanges{}
	queue_changes(filter, event, mut changes)
	pending.add(changes, time.sys_mono_now())
}

fn assert_same_batch(left &FsBatch, right &FsBatch) {
	assert left.created == right.created
	assert left.modified == right.modified
	assert left.removed == right.removed
	assert left.vcs == right.vcs
	assert left.ignored == right.ignored
	assert left.excluded_dirs == right.excluded_dirs
	assert left.ignore_rules == right.ignore_rules
}

fn all_paths(batches &[]FsBatch) []string {
	mut paths := []string{}
	for b in batches {
		paths << b.created.clone()
		paths << b.modified.clone()
		paths << b.removed.clone()
	}
	return sorted_unique(&paths)
}

fn wait_for(sink &BatchSink, paths &[]string, vcs bool) bool {
	until := time.sys_mono_now() + 10 * i64(time.second)
	for time.sys_mono_now() < until {
		batches := sink.snapshot()
		mut present := all_paths(&batches)
		if vcs {
			for b in batches { present << b.vcs.clone() }
		}
		mut ok := true
		for path in paths { if *path !in present { ok = false } }
		if ok { return true }
		time.sleep(20 * time.millisecond)
	}
	return false
}

fn test_pending_modifications_keep_the_original_debounce_window() {
	mut p := PendingEvents{}
	assert p.deadline() == none
	for n in 0 .. 10000 {
		mut changes := QueuedChanges{}
		changes.push('file.rs'.to_owned(), PathChange{ change: .modified })
		p.add(changes, i64(n) * 95000)
	}
	assert p.received == 10000 && p.changes.len == 1
	assert p.first or { -1 } == 0
	assert p.last or { -1 } == 9999 * 95000
	assert p.deadline() or { -1 } == i64(max_delay)
	old := p
	p = PendingEvents{}
	assert old.into_events().len == 1 && p.is_empty()
	assert p.deadline() == none
	mut changes := QueuedChanges{}
	changes.push('file.rs'.to_owned(), PathChange{ change: .modified })
	p.add(changes, i64(max_delay))
	assert p.received == 1 && p.deadline() or { -1 } == i64(max_delay + debounce)
}

fn test_pending_coalesces_a_storm_into_one_change_per_path() {
	root := '/proj'.to_owned()
	filter := fixture_filter(&root, []string{})
	mut p := PendingEvents{}
	for kind in [EventKind.create, .modify, .modify] {
		event := ev(kind, [join(&root, 'a.zig')])
		push_event(mut p, &filter, &event)
	}
	assert p.changes[join(&root, 'a.zig')] == [PathChange{ change: .created },
		PathChange{ change: .modified }]
	removed := ev(.remove, [join(&root, 'a.zig')])
	push_event(mut p, &filter, &removed)
	created := ev(.create, [join(&root, 'b.zig')])
	push_event(mut p, &filter, &created)
	assert p.changes.len == 2 && p.received == 5
}

fn test_storm_coalescing_numbers() {
	root := '/proj'.to_owned()
	filter := fixture_filter(&root, []string{})
	mut p := PendingEvents{}
	for n in 0 .. 100000 {
		event := ev(.modify, [join(&root, 'src/${n % 1000}.zig')])
		push_event(mut p, &filter, &event)
	}
	assert p.changes.len == 1000
	for _, values in p.changes {
		assert values.len == 1
	}
}

fn test_pending_keeps_different_spellings_of_the_same_path() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	write(&root, 'src/a.rs', 'x')
	paths := [root + '/src/a.rs', root + '/src/./a.rs', root + '/src//a.rs']
	filter := fixture_filter(&root, []string{})
	mut p := PendingEvents{}
	mut events := []Event{}
	for path in paths {
		event := ev(.modify, [path.clone()])
		events << event.clone()
		push_event(mut p, &filter, &event)
	}
	assert p.changes.len == 1
	compacted := p.into_events()
	plain := filter.batch(&events)
	compact := filter.batch(&compacted)
	assert_same_batch(&plain, &compact)
}

fn test_pending_compaction_matches_uncompressed_change_sequences() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['.git', 'excluded'])
	write(&root, '.gitignore', '*.ignored\n')
	kinds := [EventKind.create, .remove, .modify, .rename_from, .rename_to, .rename_any, .rename_other,
		.any, .other, .rename_both]
	for rel in ['source.rs', 'file.ignored', 'excluded/source.rs', '.git/HEAD'] {
		path := join(&root, rel)
		for exists in [false, true] {
			if exists { os.write_file(path.clone(), 'x') or { panic(err) } }
			for code in 0 .. kinds.len * kinds.len * kinds.len {
				mut value := code
				mut events := []Event{}
				mut p := PendingEvents{}
				filter := fixture_filter(&root, ['excluded'.to_owned()])
				for _ in 0 .. 3 {
					event := ev(kinds[value % kinds.len], [path.clone()])
					value /= kinds.len
					for _ in 0 .. 2 {
						events << event.clone()
						push_event(mut p, &filter, &event)
					}
				}
				compacted := p.into_events()
				plain := filter.batch(&events)
				compact := filter.batch(&compacted)
				assert_same_batch(&plain, &compact)
			}
		}
	}
}

fn test_pending_compaction_keeps_rule_reload_and_rename_endpoints() {
	for rule in ['.gitignore', '.ignore', '.git/info/exclude'] {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		dirs(&root, ['.git/info', 'excluded'])
		write(&root, rule.clone(), '')
		write(&root, 'file.ignored', 'x')
		filter := fixture_filter(&root, ['excluded'.to_owned()])
		touch := ev(.modify, [join(&root, 'file.ignored')])
		assert filter.batch(&[touch.clone()]).modified.len == 1
		write(&root, rule.clone(), '*.ignored\n')
		write(&root, 'new.rs', 'x')
		events := [touch.clone(), touch.clone(), ev(.modify, [join(&root, rule.clone())]), ev(.rename_both, [
			join(&root, 'excluded/old.rs'),
			join(&root, 'new.rs'),
		])]
		mut p := PendingEvents{}
		for event in events { push_event(mut p, &filter, &event) }
		expected := filter.batch(&events)
		compacted := p.into_events()
		compact := filter.batch(&compacted)
		assert expected.ignore_rules == [root.clone()] && expected.ignored == [join(&root, 'file.ignored')]
		assert_same_batch(&expected, &compact)
	}
}

const transient_paths = ['fresh.txt', 'src/fresh.rs', 'src/tasks/fresh.py']

struct TransientWatcher {
mut:
	pending []Event
}

fn new_transient(_ bool) !Backend { return TransientWatcher{} }

fn (_ TransientWatcher) kind() BackendKind { return .injected }

fn (_ TransientWatcher) drain_incomplete() bool { return false }

fn (mut w TransientWatcher) watch(root &string, _ bool) ! {
	for rel in transient_paths {
		for kind in [EventKind.create, .modify, .remove] {
			w.pending << ev(kind, [join(root, rel.clone())])
		}
	}
	for kind in [EventKind.create, .remove] { w.pending << ev(kind, [join(root, 'new')]) }
	for kind in [EventKind.create, .rename_from] { w.pending << ev(kind, [join(root, 'from.py')]) }
	for kind in [EventKind.rename_to, .remove] { w.pending << ev(kind, [join(root, 'to.py')]) }
	for kind in [EventKind.remove, .create] { w.pending << ev(kind, [join(root, 'kept.py')]) }
}

fn (mut _ TransientWatcher) unwatch(_ &string) ! {}

fn (mut w TransientWatcher) events() []Event {
	result := w.pending.clone()
	w.pending.clear()
	return result
}

fn (mut w TransientWatcher) close() { w.pending.clear() }

fn test_debounce_preserves_transient_removals_and_atomic_replacements() {
	for mode in [WatchMode.recursive, .flat, .per_directory] {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		write(&root, 'kept.py', 'class Kept: pass\n')
		sink := batch_sink()
		mut inner := start_queued(&root, fixture_filter(&root, []string{}), arc.new(output(&sink)), mode, false, new_transient) or { panic(err) }
		mut paths := []string{}
		for rel in transient_paths { paths << join(&root, rel.clone()) }
		for rel in ['new', 'from.py', 'to.py'] { paths << join(&root, rel) }
		assert wait_for(&sink, &paths, false)
		inner.drop()
		batches := sink.snapshot()
		assert batches.len == 1
		expected := sorted_unique(&paths)
		assert batches[0].removed == expected && batches[0].modified == [join(&root, 'kept.py')] && batches[0].created.len == 0
	}
}

fn test_coalesces_and_filters() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['.git/refs/heads', 'node_modules'])
	write(&root, '.gitignore', '*.log\n')
	for p in ['a.txt', 'kept.txt', 'debug.log'] { write(&root, p.clone(), 'x') }
	filter := fixture_filter(&root, ['**/node_modules'.to_owned()])
	mut events := []Event{}
	for p in ['a.txt', 'gone.txt'] { events << ev(.create, [join(&root, p)]) }
	events << ev(.remove, [join(&root, 'gone.txt')])
	events << ev(.remove, [join(&root, 'kept.txt')])
	events << ev(.create, [join(&root, 'kept.txt')])
	for p in ['a.txt', 'debug.log', 'node_modules/x.js', '.git/objects/ab/cdef', '.git/index.lock',
		'.git/HEAD'] {
		events << ev(.modify, [join(&root, p)])
	}
	for p in ['.git/refs/heads/feature', 'old.txt'] { events << ev(.remove, [join(&root, p)]) }
	events << ev(.rename_both, [join(&root, 'from.txt'), join(&root, 'a.txt')])
	b := filter.batch(&events)
	assert b.created == [join(&root, 'a.txt')] && b.modified == [join(&root, 'kept.txt')]
	assert b.removed == [join(&root, 'from.txt'), join(&root, 'gone.txt'), join(&root, 'old.txt')]
	assert b.vcs == [join(&root, '.git/HEAD'), join(&root, '.git/refs/heads/feature')] && b.ignored == [join(&root, 'debug.log')]
}

fn test_fsevents_deletion_with_history_flags_is_a_removal() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	filter := fixture_filter(&root, []string{})
	path := join(&root, 'src/Fresh.java')
	events := [ev(.create, [path.clone()]), ev(.remove, [path.clone()]), ev(.modify, [path.clone()]),
		ev(.modify, [path.clone()])]
	b := filter.batch(&events)
	assert b.removed == [path.clone()] && b.created.len == 0 && b.modified.len == 0
}

fn test_atomic_save_temp_files_are_not_reported() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	write(&root, '.a.py.openidea-tmp-42-0', 'x')
	write(&root, 'a.py', 'x')
	filter := fixture_filter(&root, []string{})
	temp := join(&root, '.a.py.openidea-tmp-42-0')
	assert filter.batch(&[ev(.create, [temp.clone()])]).is_empty()
	b := filter.batch(&[ev(.rename_both, [temp.clone(), join(&root, 'a.py')])])
	assert b.created == [join(&root, 'a.py')] && b.removed.len == 0
}

fn test_excluded_directories_are_pruned_and_ignored_contents_are_index_only() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['.git', 'target/debug', 'dist/assets', 'src'])
	write(&root, '.gitignore', 'dist\n*.log\n')
	for p in ['target/debug/out.o', 'dist/app.js', 'src/main.rs', 'debug.log'] {
		write(&root, p, 'x')
	}
	filter := fixture_filter(&root, ['**/target'.to_owned()])
	directories := filter.batch(&[ev(.create, [join(&root, 'target')]),
		ev(.create, [join(&root, 'dist')])])
	assert directories.created == [join(&root, 'dist'), join(&root, 'target')]
	files := filter.batch(&[ev(.create, [join(&root, 'target/debug/out.o')]),
		ev(.create, [join(&root, 'dist/app.js')]), ev(.create, [join(&root, 'debug.log')])])
	assert files.created.len + files.modified.len + files.removed.len == 0
	assert files.excluded_dirs == [root.clone(), join(&root, 'dist'), join(&root, 'target/debug')]
	assert files.ignored == [join(&root, 'debug.log'), join(&root, 'dist/app.js')]
	modified := filter.batch(&[ev(.modify, [join(&root, 'debug.log')])])
	assert modified.ignored == [join(&root, 'debug.log')] && modified.excluded_dirs.len == 0
	os.rm(join(&root, 'debug.log')) or { panic(err) }
	os.rm(join(&root, 'dist/app.js')) or { panic(err) }
	removed := filter.batch(&[ev(.remove, [join(&root, 'debug.log')]),
		ev(.remove, [join(&root, 'dist/app.js')])])
	assert removed.removed == [join(&root, 'debug.log')] && removed.ignored.len == 2
	assert filter.batch(&[ev(.create, [join(&root, 'src/main.rs')])]).created == [join(&root, 'src/main.rs')]
	os.rmdir_all(join(&root, 'target')) or { panic(err) }
	assert filter.batch(&[ev(.remove, [join(&root, 'target')])]).removed == [join(&root, 'target')]
}

fn test_git_internal_paths() {
	outside := 'src/main.rs'.to_owned()
	assert git_internal(&outside) == none
	for path in ['.git/HEAD', '.git/index', '.git/config', '.git/config.worktree',
		'.git/refs/heads/main', '.git', 'wt/.git', '.git/worktrees/wt/HEAD', '.git/refs',
		'.git/worktrees', '.git/info'] {
		assert git_internal(&path) or { false }
	}
	for path in ['.git/config.lock', '.git/refs/heads/main.lock', '.git/objects/aa/bb',
		'.git/worktrees/wt/index.lock', '.git/objects'] {
		assert !(git_internal(&path) or { true })
	}
	for part in ['index', 'config.worktree', 'gitdir', 'commondir', 'locked', 'refs', 'refs/bisect/bad'] {
		path := '.git/worktrees/wt/${part}'
		assert git_internal(&path) or { false }
	}
	for part in ['openidea-index-1-2', 'openidea-partial-index', 'logs/HEAD', 'ORIG_HEAD',
		'rebase-merge/done'] {
		path := '.git/worktrees/wt/${part}'
		assert !(git_internal(&path) or { true })
	}
}

fn test_fsmonitor_queries_in_linked_worktrees_do_not_refresh_vcs() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	filter := fixture_filter(&root, []string{})
	git := join(&root, 'repo/.git')
	tree := join(&git, 'worktrees/topic')
	daemon := join(&tree, 'fsmonitor--daemon')
	head := join(&tree, 'HEAD')
	mut pending := PendingEvents{}
	for event in [ev(.create, [daemon.clone()]), ev(.create, [join(&daemon, 'cookies/123-1')]),
		ev(.remove, [join(&daemon, 'cookies/123-1')]),
		ev(.rename_any, [join(&tree, 'fsmonitor--daemon.ipc')]), ev(.modify, [head.clone()])] {
		push_event(mut pending, &filter, &event)
	}
	events := pending.into_events()
	batch := filter.batch(&events)
	assert batch.vcs == [head.clone()] && batch.created.len + batch.modified.len + batch.removed.len == 0
	assert !filter.should_watch_dir(&daemon) && !filter.should_watch_dir(join(&daemon, 'cookies'))
	assert filter.should_watch_dir(join(&git, 'worktrees/fsmonitor--daemon'))
}

fn test_git_metadata_directory_touches_do_not_refresh_vcs() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	filter := fixture_filter(&root, []string{})
	for rel in ['.git', '.git/refs/heads', '.git/worktrees/wt'] {
		dir := join(&root, rel)
		os.mkdir_all(dir.clone()) or { panic(err) }
		lock_path := join(&dir, 'index.lock')
		assert filter.batch(&[ev(.create, [lock_path.clone()]), ev(.remove, [lock_path.clone()]),
			ev(.modify, [dir.clone()])]).is_empty()
		for kind in [EventKind.create, .remove] {
			assert filter.batch(&[ev(kind, [dir.clone()])]).vcs == [dir.clone()]
		}
	}
	for rel in ['wt/.git', '.git/index', '.git/refs/heads/main'] {
		write(&root, rel.clone(), 'data')
		path := join(&root, rel)
		assert filter.batch(&[ev(.modify, [path.clone()])]).vcs == [path.clone()]
	}
}

fn test_nested_gitignore_and_rule_changes_in_one_batch() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['.git', 'pkg/gen'])
	write(&root, 'pkg/.gitignore', 'gen/\n*.tmp\n')
	for rel in ['pkg/a.tmp', 'pkg/gen/x.rs', 'pkg/keep.rs', 'b.tmp'] { write(&root, rel, 'x') }
	filter := fixture_filter(&root, []string{})
	mut events := []Event{}
	for p in ['pkg/a.tmp', 'pkg/gen/x.rs', 'pkg/keep.rs', 'b.tmp'] {
		events << ev(.modify, [join(&root, p)])
	}
	before := filter.batch(&events)
	assert before.modified == [join(&root, 'b.tmp'), join(&root, 'pkg/keep.rs')] && before.ignored == [
		join(&root, 'pkg/a.tmp'),
		join(&root, 'pkg/gen/x.rs'),
	] && before.ignore_rules.len == 0
	assert filter.should_watch_dir(join(&root, 'pkg/gen'))
	write(&root, 'pkg/.gitignore', '*.rs\n')
	write(&root, 'pkg/-x.tmp', 'x')
	events.clear()
	for p in ['pkg/-x.tmp', 'pkg/.gitignore', 'pkg/keep.rs', 'pkg/a.tmp'] {
		events << ev(.modify, [join(&root, p)])
	}
	changed := filter.batch(&events)
	assert changed.modified == [join(&root, 'pkg/-x.tmp'), join(&root, 'pkg/.gitignore'),
		join(&root, 'pkg/a.tmp')] && changed.ignore_rules == [join(&root, 'pkg')]
	write(&root, '.git/info/exclude', 'b.tmp\n')
	after := filter.batch(&[ev(.modify, [join(&root, '.git/info/exclude')]),
		ev(.modify, [join(&root, 'b.tmp')])])
	assert after.modified.len + after.vcs.len == 0 && after.ignored == [join(&root, 'b.tmp')] && after.ignore_rules == [root.clone()]
}

fn test_only_rule_file_mutations_invalidate_subtrees() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['.git/info', 'pkg'])
	filter := fixture_filter(&root, []string{})
	for rel in ['.git/info/exclude', 'pkg/.gitignore', 'pkg/.ignore'] {
		write(&root, rel.clone(), '')
		path := join(&root, rel.clone())
		dir := if rel.starts_with('.git/') { root.clone() } else { join(&root, 'pkg') }
		for kind in [EventKind.any, .other] {
			assert filter.batch(&[ev(kind, [path.clone()])]).ignore_rules.len == 0
		}
		for kind in [EventKind.create, .modify, .remove, .rename_both] {
			paths := if kind == .rename_both {
				[path.clone(), path + '.bak']
			} else {
				[path.clone()]
			}
			batch := filter.batch(&[ev(kind, paths)])
			assert batch.ignore_rules == [dir.clone()] && !batch.is_empty()
		}
	}
}

fn test_access_events_do_not_reload_rules_or_report_changes() {
	for rel in ['.git/info/exclude', '.gitignore', '.ignore', '.git/HEAD', 'a.txt'] {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		dirs(&root, ['.git/info', 'generated'])
		write(&root, rel.clone(), '')
		filter := fixture_filter(&root, []string{})
		generated := join(&root, 'generated')
		assert !filter.ignored(&generated, true, false)
		write(&root, rel.clone(), 'generated/\n')
		path := join(&root, rel.clone())
		batch := filter.batch(&[ev(.access, [path.clone()])])
		assert batch.is_empty() && !filter.ignored(&generated, true, false)
		changed := filter.batch(&[ev(.modify, [path.clone()])])
		if rel in ['.git/info/exclude', '.gitignore', '.ignore'] {
			assert changed.ignore_rules == [root.clone()] && filter.ignored(&generated, true, false)
		} else if rel == '.git/HEAD' {
			assert changed.vcs == [path.clone()] && changed.ignore_rules.len == 0
		} else {
			assert changed.modified == [path.clone()] && changed.ignore_rules.len == 0
		}
	}
}

fn test_watch_dir_selection() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	write(&root, '.gitignore', '/build\n')
	dirs(&root, ['.git'])
	filter := fixture_filter(&root, ['**/node_modules'.to_owned()])
	assert filter.should_watch_dir(&root)
	for rel in ['src', 'src/deep', 'build', 'src/build', '.git', '.git/refs', '.git/refs/heads',
		'.git/info', '.git/worktrees', '.git/worktrees/wt', '.git/worktrees/wt/refs/bisect'] {
		assert filter.should_watch_dir(join(&root, rel))
	}
	for rel in ['node_modules', 'a/node_modules/b', '.git/objects', '.git/objects/ab', '.git/logs',
		'.git/worktrees/wt/rebase-merge', '.git/worktrees/wt/logs'] {
		assert !filter.should_watch_dir(join(&root, rel))
	}
	other := '/elsewhere'.to_owned()
	assert !filter.should_watch_dir(&other)
	filter.set_excludes(['gen'.to_owned()])
	assert filter.should_watch_dir(join(&root, 'node_modules')) && !filter.should_watch_dir(join(&root, 'src/gen'))
}

fn watcher_state(w &Watcher) DirState { return w.inner.state.clone() }

fn native_watcher(root &string, excludes []string, sink &BatchSink, mode WatchMode) Watcher {
	return start_with(root, excludes, fixture_dependencies(root), output(sink), mode) or { panic(err) }
}

fn await_count(state &DirState, expected int) bool {
	until := time.sys_mono_now() + 10 * i64(time.second)
	for time.sys_mono_now() < until {
		if state.watch_count() == expected { return true }
		time.sleep(20 * time.millisecond)
	}
	return false
}

fn test_per_directory_mode_skips_excluded_dirs_and_follows_new_ones() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['src/a', 'node_modules/x/y', 'target/debug', '.git/refs/heads', '.git/objects/aa',
		'lib/out'])
	write(&root, 'lib/.gitignore', 'out/\n')
	sink := batch_sink()
	mut watcher := native_watcher(&root, ['**/node_modules'.to_owned(), 'target'.to_owned()], &sink, .per_directory)
	assert watcher.watch_count() == 8
	write(&root, 'src/new/inner/f.rs', 'x')
	assert wait_for(&sink, &[join(&root, 'src/new/inner/f.rs')], false)
	write(&root, 'src/new/inner/g.rs', 'x')
	assert wait_for(&sink, &[join(&root, 'src/new/inner/g.rs')], false)
	write(&root, 'node_modules/x/y/z.js', 'x')
	write(&root, 'lib/out/o.txt', 'x')
	write(&root, 'src/a/after.rs', 'x')
	assert wait_for(&sink, &[join(&root, 'src/a/after.rs')], false)
	batches := sink.snapshot()
	paths := all_paths(&batches)
	assert join(&root, 'node_modules/x/y/z.js') !in paths && join(&root, 'lib/out/o.txt') !in paths
	before := watcher.watch_count()
	write(&root, 'lib/.gitignore', '*.log\n')
	assert wait_for(&sink, &[join(&root, 'lib/.gitignore')], false)
	assert watcher.watch_count() == before
	write(&root, 'lib/out/now.txt', 'x')
	assert wait_for(&sink, &[join(&root, 'lib/out/now.txt')], false)
	os.rmdir_all(join(&root, 'src/new')) or { panic(err) }
	assert wait_for(&sink, &[join(&root, 'src/new')], false)
	state := watcher_state(&watcher)
	assert await_count(&state, before - 2)
	watcher.drop()
	count := sink.snapshot().len
	write(&root, 'src/after-drop.txt', 'x')
	time.sleep(200 * time.millisecond)
	assert sink.snapshot().len == count
}

fn test_per_directory_mode_watches_the_rest_of_a_large_tree_after_start() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	count := sync_watch_budget + 40
	for i in 0 .. count { dirs(&root, ['d${i:03}']) }
	dirs(&root, ['node_modules/x'])
	sink := batch_sink()
	mut watcher := native_watcher(&root, ['**/node_modules'.to_owned()], &sink, .per_directory)
	state := watcher_state(&watcher)
	assert await_count(&state, count + 1)
	for i in [0, count - 1] {
		rel := 'd${i:03}/f.rs'
		write(&root, rel.clone(), 'x')
		assert wait_for(&sink, &[join(&root, rel)], false)
	}
	watcher.drop()
}

fn test_per_directory_mode_follows_worktree_registrations() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['wt', '.git/refs/heads'])
	write(&root, 'wt/.git', 'gitdir: ../.git/worktrees/wt\n')
	sink := batch_sink()
	mut watcher := native_watcher(&root, []string{}, &sink, .per_directory)
	dirs(&root, ['.git/worktrees/wt'])
	assert wait_for(&sink, &[join(&root, '.git/worktrees')], true)
	time.sleep(200 * time.millisecond)
	write(&root, '.git/worktrees/wt/HEAD', 'ref: refs/heads/topic\n')
	assert wait_for(&sink, &[join(&root, '.git/worktrees/wt/HEAD')], true)
	watcher.drop()
}

fn test_flat_mode_reports_the_roots_own_entries_only() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['sub'])
	sink := batch_sink()
	mut watcher := native_watcher(&root, []string{}, &sink, .flat)
	assert watcher.watch_count() == 1
	write(&root, 'sub/deep.txt', 'x')
	write(&root, 'a.txt', 'x')
	assert wait_for(&sink, &[join(&root, 'a.txt')], false)
	watcher.drop()
	batches := sink.snapshot()
	assert join(&root, 'sub/deep.txt') !in all_paths(&batches)
}

struct LimitedWatcher {
mut:
	watched int
	allowed int
}

fn new_limited(allowed int) LimitedWatcher { return LimitedWatcher{ allowed: allowed } }

fn (_ LimitedWatcher) kind() BackendKind { return .native }

fn (_ LimitedWatcher) drain_incomplete() bool { return false }

fn (mut w LimitedWatcher) watch(path &string, _ bool) ! {
	if os.base(path.clone()) == 'locked' {
		return WatchError{ kind: .io, os_code: 13, message: 'permission denied' }
	}
	if w.watched == w.allowed {
		return WatchError{ kind: .max_files_watch, message: 'maximum watched files' }
	}
	w.watched++
}

fn (mut _ LimitedWatcher) unwatch(_ &string) ! {}

fn (mut _ LimitedWatcher) events() []Event { return []Event{} }

fn (mut _ LimitedWatcher) close() {}

fn quiet_directory_state(root &string, polled bool) DirectoryData {
	mut backends := []Backend{}
	if polled { backends << PollBackend{} } else { backends << new_limited(1000000) }
	return DirectoryData{ filter: fixture_filter(root, ['deps'.to_owned()]), mode: .per_directory, backends: backends, polled: polled, stop_signal: chan bool{cap: 1} }
}

fn close_data(mut data DirectoryData) {
	for data.backends.len > 0 {
		mut backend := data.backends.pop()
		backend.close()
	}
	for data.retiring.len > 0 {
		mut backend := data.retiring.pop()
		backend.close()
	}
	data.stop_signal.close()
}

fn test_per_directory_and_polling_register_ignored_but_not_excluded_directories() {
	for polled in [false, true] {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		dirs(&root, ['.git/info', '.git/objects/aa', 'local/deep', 'pkg/gen/deep', 'deps/dep'])
		write(&root, '.git/info/exclude', 'local/\n')
		write(&root, 'pkg/.gitignore', 'gen/\n')
		mut state := quiet_directory_state(&root, polled)
		defer { close_data(mut state) }
		deferred := state.watch_tree_bounded(&root, 2)
		assert deferred.len > 0
		mut found := FsBatch{}
		state.watch_stack(deferred, false, mut found, none)
		assert found.is_empty()
		mut expected := []string{}
		for rel in ['', '.git', '.git/info', 'local', 'local/deep', 'pkg', 'pkg/gen', 'pkg/gen/deep'] {
			expected << path_key(join(&root, rel))
		}
		expected.sort()
		mut actual := state.watched.keys()
		actual.sort()
		assert actual == expected
		for rule in ['.git/info/exclude', 'pkg/.gitignore'] {
			filtered, rule_dirs := state.filter.batch_detailed(&[ev(.modify, [join(&root, rule)])])
			mut batch := filtered
			state.update_watches(mut batch, &rule_dirs)
			mut watched := state.watched.keys()
			watched.sort()
			assert watched == expected
		}
	}
}

fn test_ignored_subtree_arrivals_and_removals_are_index_only() {
	for polled in [false, true] {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		dirs(&root, ['.git/info', 'local', 'pkg/gen'])
		write(&root, '.git/info/exclude', 'local/\n')
		write(&root, 'pkg/.gitignore', 'gen/\n')
		mut state := quiet_directory_state(&root, polled)
		defer { close_data(mut state) }
		mut initial := FsBatch{}
		state.watch_tree(&root, false, mut initial)
		for dir in ['local/new', 'pkg/gen/new'] {
			subtree := join(&root, dir)
			inner := join(&subtree, 'inner')
			file := join(&inner, 'Widget.rs')
			os.mkdir_all(inner.clone()) or { panic(err) }
			os.write_file(file.clone(), 'struct Widget;') or { panic(err) }
			filtered, rule_dirs := state.filter.batch_detailed(&[ev(.create, [subtree.clone()])])
			mut batch := filtered
			state.update_watches(mut batch, &rule_dirs)
			assert batch.ignored == [subtree.clone(), inner.clone(), file.clone()] && batch.created.len + batch.modified.len + batch.removed.len == 0 && path_key(&inner) in state.watched
			later := join(&inner, 'Later.rs')
			os.write_file(later.clone(), 'x') or { panic(err) }
			assert state.filter.batch(&[ev(.create, [later.clone()])]).ignored == [later.clone()]
			os.rm(later.clone()) or { panic(err) }
			assert state.filter.batch(&[ev(.remove, [later.clone()])]).ignored == [later.clone()]
			os.rmdir_all(subtree.clone()) or { panic(err) }
			removed, removal_dirs := state.filter.batch_detailed(&[ev(.remove, [subtree.clone()])])
			mut deletion := removed
			state.update_watches(mut deletion, &removal_dirs)
			assert deletion.ignored == [subtree.clone()] && deletion.created.len + deletion.modified.len + deletion.removed.len == 0
			for path in state.watched.values() {
				assert !below(&path, &subtree)
			}
		}
		os.rmdir_all(join(&root, 'local')) or { panic(err) }
		removed, rule_dirs := state.filter.batch_detailed(&[ev(.remove, [join(&root, 'local')])])
		mut batch := removed
		state.update_watches(mut batch, &rule_dirs)
		assert batch.ignored == [join(&root, 'local')] && path_key(join(&root, 'local')) !in state.watched
	}
}

fn test_new_directory_scan_keeps_nested_ignored_files_out_of_worktree_events() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	mut state := quiet_directory_state(&root, false)
	defer { close_data(mut state) }
	mut initial := FsBatch{}
	state.watch_tree(&root, false, mut initial)
	write(&root, 'incoming/.gitignore', 'gen/\n')
	for path in ['incoming/gen/deep/Widget.rs', 'incoming/deps/dep/Hidden.rs', 'incoming/Visible.rs'] {
		write(&root, path, 'x')
	}
	filtered, rule_dirs := state.filter.batch_detailed(&[ev(.create, [join(&root, 'incoming')])])
	mut batch := filtered
	state.update_watches(mut batch, &rule_dirs)
	assert batch.created == [join(&root, 'incoming'), join(&root, 'incoming/.gitignore'),
		join(&root, 'incoming/Visible.rs')]
	assert batch.ignored == [join(&root, 'incoming/gen'), join(&root, 'incoming/gen/deep'),
		join(&root, 'incoming/gen/deep/Widget.rs')]
	assert path_key(join(&root, 'incoming/gen/deep')) in state.watched
	for path in state.watched.values() {
		assert !below(&path, join(&root, 'incoming/deps'))
	}
}

fn start_limited(root &string, sink &BatchSink, allowed int) !Inner {
	factory := fn [allowed] (_ bool) !Backend { return new_limited(allowed) }
	return start_queued(root, fixture_filter(root, []string{}), arc.new(output(sink)), .per_directory, false, factory)!
}

fn test_a_watch_refused_for_the_limit_fails_the_start_with_a_hint() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['a/b', 'c'])
	sink := batch_sink()
	for allowed in [3, 0] {
		mut inner := start_limited(&root, &sink, allowed) or {
			assert err.msg().starts_with('cannot watch ') && err.msg().contains('fs.inotify.max_user_watches')
			continue
		}
		inner.drop()
		assert false, 'started with part of the tree unwatched'
	}
}

fn test_other_watch_errors_skip_only_that_directory() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['a/locked/x', 'c'])
	sink := batch_sink()
	mut inner := start_limited(&root, &sink, 1000000) or { panic(err) }
	assert inner.state.watch_count() == 3
	inner.drop()
}

fn test_a_watch_refused_for_the_limit_after_start_polls_the_whole_tree() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	count := sync_watch_budget + 40
	for i in 0 .. count { dirs(&root, ['d${i:03}']) }
	sink := batch_sink()
	mut inner := start_limited(&root, &sink, sync_watch_budget + 10) or { panic(err) }
	assert await_count(&inner.state, count + 1)
	for i in [0, count - 1] {
		rel := 'd${i:03}/f.rs'
		write(&root, rel.clone(), 'x')
		assert wait_for(&sink, &[join(&root, rel)], false)
	}
	inner.drop()
}

fn test_a_new_directory_refused_for_the_limit_still_reports_its_contents() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['a', 'c'])
	sink := batch_sink()
	mut inner := start_limited(&root, &sink, 3) or { panic(err) }
	write(&root, 'new/inner/g.rs', 'x')
	inner.state.enqueue(ev(.create, [join(&root, 'new')]))
	assert wait_for(&sink, &[join(&root, 'new/inner/g.rs')], false)
	assert inner.state.watch_count() == 5
	inner.drop()
}

fn polling_watcher(root &string, excludes []string, sink &BatchSink) Watcher {
	filter := fixture_filter(root, excludes)
	inner := start_polling(root, filter.clone(), arc.new(output(sink)), default_watch_mode()) or { panic(err) }
	return Watcher{ root_path: root.clone(), inner: inner, filter: filter, polling_reason: 'cannot start file watcher'.to_owned() }
}

fn test_polling_skips_excluded_dirs_and_follows_new_ones() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['src/a', 'node_modules/x'])
	sink := batch_sink()
	mut watcher := polling_watcher(&root, ['**/node_modules'.to_owned()], &sink)
	assert watcher.watch_count() == 3
	write(&root, 'node_modules/x/z.js', 'x')
	write(&root, 'src/a/f.rs', 'x')
	write(&root, 'src/new/inner/g.rs', 'x')
	assert wait_for(&sink, &[join(&root, 'src/a/f.rs'), join(&root, 'src/new/inner/g.rs')], false)
	batches := sink.snapshot()
	paths := all_paths(&batches)
	assert join(&root, 'node_modules/x/z.js') !in paths && join(&root, 'src') !in paths && join(&root, 'src/a') !in paths && watcher.watch_count() == 5
	write(&root, 'src/new/inner/h.rs', 'x')
	assert wait_for(&sink, &[join(&root, 'src/new/inner/h.rs')], false)
	watcher.drop()
}

fn test_ordinary_watcher_errors_keep_the_bare_message() {
	what := 'cannot start file watcher'.to_owned()
	err := WatchError{ kind: .io, message: 'no space left' }
	assert watcher_error(&what, &err).msg() == 'cannot start file watcher: no space left'
}

fn test_inotify_limits_get_a_sysctl_hint() {
	$if linux {
		what := 'cannot watch /proj'.to_owned()
		emfile := WatchError{ kind: .io, os_code: 24, message: 'os error 24' }
		msg := watcher_error(&what, &emfile).msg()
		assert msg.contains('os error 24') && msg.contains('max_user_instances')
		for err in [WatchError{ kind: .io, os_code: 28 }, WatchError{ kind: .max_files_watch }] {
			assert watcher_error(&what, &err).msg().contains('max_user_watches')
		}
		other := WatchError{ kind: .io, os_code: 13 }
		assert !watcher_error(&what, &other).msg().contains('inotify')
	}
}

fn test_unwatched_reason_reports_the_watch_limit() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	for i in 0 .. sync_watch_budget + 4 { dirs(&root, ['d${i:03}']) }
	sink := batch_sink()
	inner := start_limited(&root, &sink, sync_watch_budget + 2) or { panic(err) }
	mut watcher := Watcher{ root_path: root.clone(), filter: fixture_filter(&root, []string{}), inner: inner }
	assert watcher.polling() == none
	until := time.sys_mono_now() + 10 * i64(time.second)
	mut reason := ''.to_owned()
	for time.sys_mono_now() < until {
		if text := watcher.unwatched_reason() {
			reason = text.clone()
			break
		}
		time.sleep(20 * time.millisecond)
	}
	assert reason.contains('max_user_watches') && reason.contains('cannot watch')
	watcher.drop()
}

fn quick_removal_case() {
	for mode in [WatchMode.recursive, .flat, .per_directory] {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		dirs(&root, ['src/tasks'])
		sink := batch_sink()
		mut watcher := native_watcher(&root, []string{}, &sink, mode)
		assert watcher.polling() == none
		assert watcher.watch_count() == if mode == .per_directory { 3 } else { 1 }
		mut paths := []string{}
		for rel in transient_paths {
			if mode != .flat || !rel.contains('/') { paths << join(&root, rel.clone()) }
		}
		for path in paths {
			os.write_file(path.clone(), 'class FreshWidget:\n pass\n') or { panic(err) }
			os.rm(path.clone()) or { panic(err) }
		}
		assert wait_for(&sink, &paths, false)
		watcher.drop()
		count := sink.snapshot().len
		write(&root, 'after-drop.txt', 'x')
		time.sleep(2 * debounce)
		assert sink.snapshot().len == count
	}
}

fn test_native_watch_reports_quickly_removed_files() {
	// Retains the original Windows gate. A Windows notification provider is an
	// explicit integration requirement; its absence makes this assertion fail.
	$if windows {
		quick_removal_case()
	}
}

fn test_linux_native_watch_reports_quickly_removed_files() {
	$if linux {
		quick_removal_case()
	}
}

fn test_callback_owner_released_after_join() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	sink := batch_sink()
	assert sink.cell.strong_count() == 1
	mut watcher := native_watcher(&root, []string{}, &sink, .flat)
	assert sink.cell.strong_count() == 2
	watcher.drop()
	assert sink.cell.strong_count() == 1
}

fn record_fs(context &EmitContext, _ &FsBatch) {
	if context is BatchSink {
		mut data := <-context.cell.get().gate
		data << FsBatch{ created: ['fs'.to_owned()] }
		context.cell.get().gate <- data
	}
}

fn record_excluded(context &EmitContext, _ &FsBatch) {
	if context is BatchSink {
		mut data := <-context.cell.get().gate
		data << FsBatch{ created: ['excluded'.to_owned()] }
		context.cell.get().gate <- data
	}
}

fn test_emission_routes_vcs_and_excluded_batches_without_feedback() {
	sink := batch_sink()
	emission := Emit{ context: sink.clone(), fs_changed: record_fs, excluded_dirs_changed: record_excluded, on_change: record_batch }
	vcs := FsBatch{ vcs: ['.git/index'.to_owned()] }
	emission.send(&vcs)
	first := sink.snapshot()
	assert first.len == 1 && first[0].vcs == vcs.vcs
	excluded := FsBatch{ excluded_dirs: ['node_modules'.to_owned()] }
	emission.send(&excluded)
	second := sink.snapshot()
	assert second.len == 3 && second[1].created == ['excluded'] && second[2].excluded_dirs == excluded.excluded_dirs
	rules := FsBatch{ ignore_rules: ['root'.to_owned()] }
	emission.send(&rules)
	third := sink.snapshot()
	assert third.len == 5 && third[3].created == ['fs'] && third[4].ignore_rules == rules.ignore_rules
}

fn test_component_order_and_first_path_spelling_are_preserved() {
	mut queued := QueuedChanges{}
	queued.push('/root/a/./x'.to_owned(), PathChange{ change: .modified })
	queued.push('/root/a/x'.to_owned(), PathChange{ change: .modified })
	queued.push('/root/a.b'.to_owned(), PathChange{ change: .modified })
	mut pending := PendingEvents{}
	pending.add(queued, 0)
	events := pending.into_events()
	assert events.len == 2 && events[0].paths == ['/root/a/./x'] && events[1].paths == ['/root/a.b']
	mut relative := QueuedChanges{}
	relative.push('./file'.to_owned(), PathChange{ change: .modified })
	relative.push('file'.to_owned(), PathChange{ change: .modified })
	assert relative.paths.len == 2
}

fn rejected_backend(_ bool) !Backend {
	return WatchError{ kind: .io, os_code: 24, message: 'descriptor limit'.to_owned() }
}

fn test_failed_backend_start_releases_callback_owner() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	sink := batch_sink()
	mut unexpected := start_queued(&root, fixture_filter(&root, []string{}), arc.new(output(&sink)), .flat, false, rejected_backend) or {
		assert err.msg().starts_with('cannot start file watcher: descriptor limit')
		$if linux {
			assert err.msg().contains('max_user_instances')
		}
		assert sink.cell.strong_count() == 1
		return
	}
	unexpected.drop()
	assert false, 'rejected backend must fail startup'
}

struct HandoffBacklog {
	paths  []string
	closed chan bool
mut:
	phase int
}

fn (_ HandoffBacklog) kind() BackendKind { return .native }

fn (backend &HandoffBacklog) drain_incomplete() bool { return backend.phase < 3 }

fn (mut _ HandoffBacklog) watch(_ &string, _ bool) ! {}

fn (mut _ HandoffBacklog) unwatch(_ &string) ! {}

fn (mut backend HandoffBacklog) events() []Event {
	backend.phase++
	// A native read can consume only ignored kernel records and still hit its
	// budget. The empty first batch must not be mistaken for an empty backlog.
	if backend.phase == 1 { return []Event{} }
	if backend.phase == 2 { return [ev(.rename_to, [backend.paths[0].clone()])] }
	if backend.phase == 3 { return [ev(.create, [backend.paths[1].clone()])] }
	return []Event{}
}

fn (mut backend HandoffBacklog) close() { backend.closed <- true }

fn test_polling_handoff_retains_empty_bounded_drains_and_native_directory_events() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	dirs(&root, ['arrived'])
	write(&root, 'last.rs', 'x')
	closed := chan bool{cap: 1}
	defer { closed.close() }
	mut state := DirectoryData{
		filter:      fixture_filter(&root, []string{})
		mode:        .per_directory
		backends:    [Backend(HandoffBacklog{ paths: [join(&root, 'arrived'), join(&root, 'last.rs')], closed: closed })]
		stop_signal: chan bool{cap: 1}
		exhausted:   ['injected watch limit'.to_owned()]
	}
	defer { close_data(mut state) }
	mut found := FsBatch{}
	assert state.poll_if_exhausted(mut found, &[]string{}, false)
	assert state.polled && state.backends[0].kind() == .polling
	assert state.retiring.len == 1 && state.queue.is_empty()
	state.drain_retiring()
	assert state.retiring.len == 1 && state.queue.changes.len == 1
	state.drain_retiring()
	assert state.retiring.len == 0 && state.queue.changes.len == 2
	select {
		value := <-closed {
			assert value
		}
		time.second {
			assert false, 'retired backend was not closed after its final batch'
		}
	}
	pending := state.queue.clone()
	events := pending.into_events()
	batch := state.filter.batch(&events)
	assert batch.created == [join(&root, 'arrived'), join(&root, 'last.rs')]
}

fn test_native_polling_handoff_preserves_a_backlog_larger_than_one_read_budget() {
	$if linux {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		mut backend := open_native_backend() or { panic(err) }
		backend.watch(&root, false) or { panic(err) }
		count := 1200
		for i in 0 .. count {
			// These names make the real kernel backlog exceed four 64-KiB
			// reads without approaching the usual inotify event-count limit.
			name := 'f${i:04}_' + 'x'.repeat(220) + '.rs'
			write(&root, name, 'x')
		}
		mut state := DirectoryData{
			filter:      fixture_filter(&root, []string{})
			mode:        .per_directory
			backends:    [backend]
			stop_signal: chan bool{cap: 1}
			exhausted:   ['injected watch limit'.to_owned()]
		}
		defer { close_data(mut state) }
		mut found := FsBatch{}
		assert state.poll_if_exhausted(mut found, &[]string{}, false)
		assert state.polled && state.backends[0].kind() == .polling
		assert state.retiring.len == 1 && state.queue.changes.len < count
		for _ in 0 .. 16 {
			if state.retiring.len == 0 { break }
			state.drain_retiring()
		}
		assert state.retiring.len == 0 && state.queue.changes.len == count
		pending := state.queue.clone()
		events := pending.into_events()
		batch := state.filter.batch(&events)
		assert batch.created.len == count && batch.modified.len == 0 && batch.removed.len == 0
	}
}
