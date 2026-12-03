module vfswatch

import os
import sync.arc
import time

struct WatchEntry implements IClone {
	dir       string
	parent_ok bool
}

struct DirectoryData {
mut:
	filter      EventFilter
	mode        WatchMode
	backends    []Backend
	retiring    []Backend
	watched     map[string]string
	queue       PendingEvents
	stop        bool
	stop_signal chan bool
	exhausted   []string
	polled      bool
}

struct DirCell implements Drop {
	gate        chan DirectoryData
	wake        chan bool
	stop_signal chan bool
}

pub struct DirState implements IClone, Drop {
	cell arc.Arc[DirCell]
}

pub fn (state &DirState) clone() DirState { return DirState{ cell: state.cell.clone() } }

pub fn (mut state DirState) drop() { state.cell.drop() }

fn (mut cell DirCell) drop() {
	mut data := <-cell.gate
	for data.backends.len > 0 {
		mut backend := data.backends.pop()
		backend.close()
	}
	for data.retiring.len > 0 {
		mut backend := data.retiring.pop()
		backend.close()
	}
	data.filter.drop()
	data.watched.clear()
	data.queue = PendingEvents{}
	data.exhausted.clear()
	cell.gate.close()
	cell.wake.close()
	cell.stop_signal.close()
}

fn new_dir_state(data DirectoryData) DirState {
	gate := chan DirectoryData{cap: 1}
	signal := data.stop_signal
	gate <- data
	return DirState{ cell: arc.new(DirCell{ gate: gate, wake: chan bool{cap: 1}, stop_signal: signal }) }
}

struct Inner implements Drop {
mut:
	state  DirState
	worker thread
	active bool
}

fn (mut inner Inner) drop() {
	if !inner.active { return }
	inner.active = false
	inner.state.stop_worker()
	inner.worker.wait()
	inner.state.drop()
}

pub struct Watcher implements Drop {
mut:
	root_path      string
	inner          Inner
	filter         EventFilter
	polling_reason ?string
}

pub fn (mut watcher Watcher) drop() {
	watcher.inner.drop()
	watcher.filter.drop()
	watcher.root_path = ''
	watcher.polling_reason = none
}

pub fn start(root &string, excludes []string, dependencies Dependencies, emit Emit) !Watcher {
	return start_with(root, excludes, dependencies, emit, default_watch_mode())!
}

pub fn start_with(root &string, excludes []string, dependencies Dependencies, emit Emit, mode WatchMode) !Watcher {
	if !os.is_dir(*root) { return io_error('cannot watch ${*root}: directory does not exist') }
	canonical := os.real_path(*root)
	filter := new_event_filter(canonical.clone(), excludes, dependencies)
	emission := arc.new(emit)
	mut reason := ?string(none)
	inner := start_native(&canonical, filter.clone(), emission.clone(), mode) or {
		reason = err.msg()
		start_polling(&canonical, filter.clone(), emission.clone(), mode) or { return err }
	}
	return Watcher{ root_path: canonical.clone(), inner: inner, filter: filter, polling_reason: reason }
}

pub fn (watcher &Watcher) polling() ?string {
	if reason := watcher.polling_reason { return reason.clone() }
	return none
}

pub fn (watcher &Watcher) unwatched_reason() ?string {
	return watcher.inner.state.unwatched_reason()
}

pub fn (watcher &Watcher) set_excludes(excludes []string) { watcher.filter.set_excludes(excludes) }

pub fn (watcher &Watcher) root() string { return watcher.root_path.clone() }

pub fn (watcher &Watcher) repo_root() ?string {
	d := &watcher.filter.cell.get().dependencies
	return d.repo_root(&d.context)
}

pub fn (watcher &Watcher) reload_ignore_rules() {
	watcher.filter.reload_repo_level()
	mut top := watcher.root_path.clone()
	for {
		parent := os.dir(top.clone())
		if parent == top { break }
		top = parent.clone()
	}
	root := watcher.repo_root() or { top.clone() }
	watcher.filter.invalidate(&root, true)
}

pub fn (watcher &Watcher) read_dir(dir &string, excludes &[]string) ![]FileEntry {
	d := &watcher.filter.cell.get().dependencies
	return d.read_dir(&d.context, dir, excludes, below(dir, &watcher.root_path))!
}

pub fn (watcher &Watcher) watch_count() int { return watcher.inner.state.watch_count() }

fn start_native(root &string, filter EventFilter, emit arc.Arc[Emit], mode WatchMode) !Inner {
	return start_queued(root, filter, emit, mode, false, native_backend)!
}

fn start_polling(root &string, filter EventFilter, emit arc.Arc[Emit], mode WatchMode) !Inner {
	poll_mode := if mode == .flat { WatchMode.flat } else { WatchMode.per_directory }
	return start_queued(root, filter, emit, poll_mode, true, native_backend)!
}

fn start_queued(root &string, filter EventFilter, emit arc.Arc[Emit], mode WatchMode, polled bool, factory BackendFactory) !Inner {
	what := 'cannot start file watcher'.to_owned()
	backend := factory(polled) or {
		if err is WatchError {
			return watcher_error(&what, &err)
		}
		return io_error('cannot start file watcher: ${err.msg()}')
	}
	mut data := DirectoryData{ filter: filter, mode: mode, backends: [backend], polled: polled, stop_signal: chan bool{cap: 1} }
	mut deferred := []WatchEntry{}
	if mode == .per_directory {
		deferred = data.watch_tree_bounded(root, sync_watch_budget)
	} else {
		data.add_watch(root)
	}
	if !polled && data.exhausted.len > 0 {
		for data.backends.len > 0 {
			mut w := data.backends.pop()
			w.close()
		}
		data.stop_signal.close()
		return io_error(data.exhausted[0].clone())
	}
	if data.watched.len == 0 {
		for data.backends.len > 0 {
			mut w := data.backends.pop()
			w.close()
		}
		data.stop_signal.close()
		return io_error('cannot watch ${*root}')
	}
	state := new_dir_state(data)
	worker := spawn state.clone().run(deferred, emit)
	return Inner{ state: state, worker: worker, active: true }
}

fn signaled(signal chan bool) bool {
	select {
		value := <-signal {
			signal <- value
			return true
		}
		else {
			return false
		}
	}
	return false
}

pub fn (state &DirState) stopped() bool { return signaled(state.cell.get().stop_signal) }

fn (state &DirState) stop_worker() {
	select {
		state.cell.get().stop_signal <- true {
		}
		else {
		}
	}
	state.notify()
}

fn (mut data DirectoryData) stopping() bool {
	if data.stop { return true }
	if signaled(data.stop_signal) { data.stop = true }
	return data.stop
}

fn (state &DirState) notify() {
	select {
		state.cell.get().wake <- true {
		}
		else {
		}
	}
}

pub fn (state &DirState) watch_count() int {
	data := <-state.cell.get().gate
	count := data.watched.len
	state.cell.get().gate <- data
	return count
}

pub fn (state &DirState) unwatched_reason() ?string {
	data := <-state.cell.get().gate
	reason := if data.exhausted.len > 0 {
		?string(data.exhausted[0].clone())
	} else {
		?string(none)
	}
	state.cell.get().gate <- data
	return reason
}

pub fn (state &DirState) enqueue(event Event) {
	mut data := <-state.cell.get().gate
	data.enqueue(&event)
	state.cell.get().gate <- data
	state.notify()
}

fn (mut data DirectoryData) enqueue(event &Event) {
	mut changes := QueuedChanges{}
	queue_changes(&data.filter, event, mut changes)
	if changes.paths.len > 0 { data.queue.add(changes, time.sys_mono_now()) }
}

fn event_handler(mut data DirectoryData, event &Event, polled bool) {
	if !is_change_event(event) || (polled && is_dir_touch(event)) { return }
	data.enqueue(event)
}

fn (state DirState) run(deferred []WatchEntry, emit arc.Arc[Emit]) {
	mut worker := state
	mut emission := emit
	defer {
		emission.drop()
		worker.drop()
	}
	if deferred.len > 0 {
		mut startup := <-worker.cell.get().gate
		mut ignored := FsBatch{}
		startup.watch_stack(deferred, false, mut ignored, none)
		startup.poll_if_exhausted(mut ignored, &[]string{}, false)
		worker.cell.get().gate <- startup
	}
	for {
		mut data := <-worker.cell.get().gate
		if data.stopping() {
			worker.cell.get().gate <- data
			return
		}
		if data.backends.len > 0 {
			mut backend := data.backends.pop()
			events := backend.events()
			data.backends << backend
			for event in events { event_handler(mut data, &event, data.polled) }
		}
		data.drain_retiring()
		mut batch := FsBatch{}
		if deadline := data.queue.deadline() {
			if time.sys_mono_now() >= deadline && !data.queue.is_empty() {
				pending := data.queue.clone()
				data.queue = PendingEvents{}
				events := pending.into_events()
				filtered, rule_dirs := data.filter.batch_detailed(&events)
				batch = filtered
				if data.mode == .per_directory {
					data.update_watches(mut batch, &rule_dirs)
					data.poll_if_exhausted(mut batch, &rule_dirs, true)
				}
			}
		}
		worker.cell.get().gate <- data
		if !batch.is_empty() && !worker.stopped() { emission.get().send(&batch) }
		// A bounded nonblocking OS read above replaces notify's callback thread.
		// A wake token interrupts this wait for enqueue and shutdown; queue times
		// use nanosecond monotonic deadlines, retaining the source's max delay.
		select {
			_ := <-worker.cell.get().wake {
			}
			5 * time.millisecond {
			}
		}
	}
}

fn (mut data DirectoryData) add_watch(dir &string) bool {
	key := path_key(dir)
	if key in data.watched { return true }
	if data.backends.len == 0 { return false }
	mut backend := data.backends.pop()
	mut ok := true
	backend.watch(dir, data.mode == .recursive) or {
		ok = false
		if err is WatchError {
			if hint := watch_limit_hint(&err) {
				data.exhausted = ['cannot watch ${*dir}: ${err.msg()}; ${hint}']
			}
		}
	}
	data.backends << backend
	if ok { data.watched[key.clone()] = dir.clone() }
	return ok
}

fn (mut data DirectoryData) remove_watch(dir &string) {
	key := path_key(dir)
	if key !in data.watched { return }
	data.watched.delete(key)
	if data.backends.len > 0 {
		mut backend := data.backends.pop()
		backend.unwatch(dir) or {}
		data.backends << backend
	}
}

fn (mut data DirectoryData) watch_tree(dir &string, report bool, mut found FsBatch) {
	data.watch_stack([WatchEntry{ dir: dir.clone() }], report, mut found, none)
}

fn (mut data DirectoryData) watch_tree_bounded(dir &string, budget int) []WatchEntry {
	mut found := FsBatch{}
	return data.watch_stack([WatchEntry{ dir: dir.clone() }], false, mut found, budget)
}

fn (mut data DirectoryData) watch_stack(entries []WatchEntry, report bool, mut found FsBatch, budget ?int) []WatchEntry {
	mut stack := entries.clone()
	mut watched_now := 0
	for stack.len > 0 {
		entry := stack.pop().clone()
		if data.stopping() { break }
		allowed := if entry.parent_ok {
			data.filter.should_watch_child_dir(&entry.dir)
		} else {
			data.filter.should_watch_dir(&entry.dir)
		}
		if !allowed || !data.add_watch(&entry.dir) { continue }
		watched_now++
		names := os.ls(entry.dir) or { continue }
		for name in names {
			path := os.join_path(entry.dir, name)
			is_dir := real_dir(&path)
			if report { data.filter.report_discovered(&path, is_dir, mut found) }
			if is_dir { stack << WatchEntry{ dir: path.clone(), parent_ok: true } }
		}
		if maximum := budget {
			if watched_now >= maximum { break }
		}
	}
	return stack
}

fn (mut data DirectoryData) unwatch_tree(dir &string) {
	paths := data.watched.values()
	for path in paths { if below(&path, dir) { data.remove_watch(&path) } }
}

fn (mut data DirectoryData) resync(dir &string) {
	paths := data.watched.values()
	for path in paths {
		if below(&path, dir) && path_key(&path) != path_key(dir) && !data.filter.should_watch_dir(&path) {
			data.unwatch_tree(&path)
		}
	}
	mut found := FsBatch{}
	data.watch_tree(dir, false, mut found)
}

fn (mut data DirectoryData) update_watches(mut batch FsBatch, rule_dirs &[]string) {
	mut discovered := FsBatch{}
	for path in batch.created {
		if real_dir(&path) { data.watch_tree(&path, true, mut discovered) }
	}
	for path in batch.modified {
		if path_key(&path) !in data.watched && real_dir(&path) {
			data.watch_tree(&path, true, mut discovered)
		}
	}
	for path in batch.ignored {
		if real_dir(&path) {
			if path_key(&path) !in data.watched { data.watch_tree(&path, true, mut discovered) }
		} else if !symlink_exists(&path) && path_key(&path) in data.watched {
			data.unwatch_tree(&path)
		}
	}
	for path in batch.vcs {
		if path_key(&path) !in data.watched && real_dir(&path) {
			data.filter.invalidate(&path, true)
			data.watch_tree(&path, false, mut discovered)
		}
	}
	for path in batch.removed { data.unwatch_tree(&path) }
	for dir in rule_dirs { data.resync(dir) }
	if discovered.created.len > 0 {
		mut known := map[string]bool{}
		for p in batch.created { known[path_key(&p)] = true }
		for p in batch.modified { known[path_key(&p)] = true }
		for p in discovered.created { if path_key(&p) !in known { batch.created << p.clone() } }
		batch.created = sorted_unique(&batch.created)
	}
	if discovered.ignored.len > 0 {
		batch.ignored << discovered.ignored.clone()
		batch.ignored = sorted_unique(&batch.ignored)
	}
}

fn (mut data DirectoryData) poll_if_exhausted(mut batch FsBatch, rule_dirs &[]string, rewatch bool) bool {
	if data.polled || data.exhausted.len == 0 { return false }
	mut poller := native_backend(true) or {
		eprintln(err)
		data.polled = true
		return true
	}
	if data.backends.len == 0 {
		poller.close()
		return true
	}
	// Keep the OS descriptor alive through complete poll registration so a
	// change during transition is not lost between the two backends.
	mut old := data.backends.pop()
	data.backends << poller
	data.watched.clear()
	data.polled = true
	if rewatch { data.update_watches(mut batch, rule_dirs) }
	root := data.filter.cell.get().root_path.clone()
	mut ignored := FsBatch{}
	data.watch_tree(&root, false, mut ignored)
	// Retain the old reporting backend until its complete backlog is consumed.
	// The worker drains one bounded batch per iteration so continuous native
	// producers cannot starve the debounce deadline or shutdown checks.
	data.retiring << old
	data.drain_retiring()
	return true
}

// There is at most one retiring native backend: the active backend has already
// switched to polling, and subsequent watch-limit checks do not switch again.
fn (mut data DirectoryData) drain_retiring() {
	if data.retiring.len == 0 || data.stopping() { return }
	mut old := data.retiring.pop()
	for event in old.events() { event_handler(mut data, &event, false) }
	if old.drain_incomplete() {
		data.retiring << old
	} else {
		old.close()
	}
}
