module vfswatch

import sync.arc
import time

pub const debounce = 100 * time.millisecond
pub const max_delay = 1000 * time.millisecond
pub const poll_interval = 2 * time.second
pub const sync_watch_budget = 256

pub enum WatchMode {
	recursive
	per_directory
	flat
}

pub fn default_watch_mode() WatchMode {
	$if linux {
		return .per_directory
	}
	return .recursive
}

// Notify's irrelevant payload variants share an event kind, while every branch
// distinguished by watch.rs has a separate native variant.
pub enum EventKind {
	create
	remove
	modify
	rename_both
	rename_from
	rename_to
	rename_any
	rename_other
	any
	other
	access
}

pub struct Event implements IClone {
pub:
	kind  EventKind
	paths []string
}

pub struct FsBatch implements IClone {
pub mut:
	created       []string
	modified      []string
	removed       []string
	vcs           []string
	ignored       []string
	excluded_dirs []string
	ignore_rules  []string
}

pub fn (b &FsBatch) is_empty() bool {
	return b.created.len + b.modified.len + b.removed.len + b.vcs.len + b.ignored.len + b.excluded_dirs.len + b.ignore_rules.len == 0
}

pub enum Change {
	created
	modified
	removed
	transient
	vcs
}

pub struct PathChange {
pub:
	rename bool
	change Change
}

pub struct QueuedChanges {
pub mut:
	paths map[string][]PathChange
	names map[string]string
}

pub struct PendingEvents implements IClone {
pub mut:
	changes  map[string][]PathChange
	names    map[string]string
	first    ?i64
	last     ?i64
	received u64
}

// Imported rule engines own their context. Calls borrow it; caches must support
// concurrent access as Rust's GitignoreStack does. No closure captures are used.
pub interface DependencyContext {
	description() string
}

pub struct EmptyContext {}

pub fn (_ EmptyContext) description() string { return 'unavailable VFS sibling engines' }

pub enum EntryKind {
	file
	dir
	symlink
}

pub struct FileEntry implements IClone {
pub:
	name        string
	path        string
	kind        EntryKind
	size        u64
	mtime_ms    f64
	hidden      bool
	target_kind ?EntryKind
	excluded    bool
	ignored     bool
}

pub struct Dependencies {
pub:
	context           DependencyContext = EmptyContext{}
	match_exclude     fn (&DependencyContext, &[]string, &string, bool) bool = missing_match_exclude
	is_ignored        fn (&DependencyContext, &string, bool, bool) bool      = missing_is_ignored
	invalidate        fn (&DependencyContext, &string, bool)                 = missing_invalidate
	reload_repo_level fn (&DependencyContext)               = missing_reload_repo_level
	repo_root         fn (&DependencyContext) ?string       = missing_repo_root
	is_atomic_temp    fn (&DependencyContext, &string) bool = missing_is_atomic_temp
	read_dir          fn (&DependencyContext, &string, &[]string, bool) ![]FileEntry = missing_read_dir
}

fn missing_match_exclude(_ &DependencyContext, _ &[]string, _ &string, _ bool) bool {
	panic('vfswatch imported rules::ExcludeMatcher is unavailable')
}

fn missing_is_ignored(_ &DependencyContext, _ &string, _ bool, _ bool) bool {
	panic('vfswatch imported rules::GitignoreStack matching is unavailable')
}

fn missing_invalidate(_ &DependencyContext, _ &string, _ bool) {
	panic('vfswatch imported rules::GitignoreStack invalidation is unavailable')
}

fn missing_reload_repo_level(_ &DependencyContext) {
	panic('vfswatch imported rules::GitignoreStack reload is unavailable')
}

fn missing_repo_root(_ &DependencyContext) ?string {
	panic('vfswatch imported rules::GitignoreStack repository identity is unavailable')
}

fn missing_is_atomic_temp(_ &DependencyContext, _ &string) bool {
	panic('vfswatch imported encoding::is_atomic_temp is unavailable')
}

fn missing_read_dir(_ &DependencyContext, _ &string, _ &[]string, _ bool) ![]FileEntry {
	return error('vfswatch imported read_dir_with is unavailable')
}

struct ExcludeCell implements Drop {
	gate chan []string
}

pub struct SharedExcludes implements IClone, Drop {
	cell arc.Arc[ExcludeCell]
}

fn new_excludes(patterns []string) SharedExcludes {
	gate := chan []string{cap: 1}
	gate <- patterns
	return SharedExcludes{ cell: arc.new(ExcludeCell{ gate: gate }) }
}

pub fn (s &SharedExcludes) clone() SharedExcludes { return SharedExcludes{ cell: s.cell.clone() } }

pub fn (mut s SharedExcludes) drop() { s.cell.drop() }

fn (mut cell ExcludeCell) drop() {
	mut patterns := <-cell.gate
	patterns.clear()
	cell.gate.close()
}

struct FilterCell implements Drop {
mut:
	root_path    string
	excludes     SharedExcludes
	dependencies Dependencies
}

pub struct EventFilter implements IClone, Drop {
	cell arc.Arc[FilterCell]
}

pub fn new_event_filter(root string, excludes []string, dependencies Dependencies) EventFilter {
	return EventFilter{ cell: arc.new(FilterCell{ root_path: root, excludes: new_excludes(excludes), dependencies: dependencies }) }
}

pub fn (filter &EventFilter) clone() EventFilter { return EventFilter{ cell: filter.cell.clone() } }

pub fn (mut filter EventFilter) drop() { filter.cell.drop() }

fn (mut cell FilterCell) drop() {
	cell.excludes.drop()
	cell.dependencies = Dependencies{}
	cell.root_path = ''
}

pub interface EmitContext {
	description() string
}

pub struct NullEmitContext {}

pub fn (_ NullEmitContext) description() string { return 'no event subscribers' }

pub type OnChange = fn (&EmitContext, &FsBatch)

pub struct Emit {
pub:
	context               EmitContext = NullEmitContext{}
	fs_changed            OnChange    = no_event
	excluded_dirs_changed OnChange    = no_event
	on_change             OnChange    = no_event
}

fn no_event(_ &EmitContext, _ &FsBatch) {}

fn (emit &Emit) send(batch &FsBatch) {
	if batch.created.len + batch.modified.len + batch.removed.len + batch.ignore_rules.len > 0 {
		emit.fs_changed(&emit.context, batch)
	}
	if batch.excluded_dirs.len > 0 { emit.excluded_dirs_changed(&emit.context, batch) }
	emit.on_change(&emit.context, batch)
}

pub enum WatchErrorKind {
	other
	io
	max_files_watch
}

pub struct WatchError implements IError, IClone {
pub:
	kind    WatchErrorKind
	os_code int
	message string
}

pub fn (e WatchError) msg() string { return e.message.clone() }

pub fn (e WatchError) code() int { return e.os_code }

pub const max_watches_hint = 'the inotify watch limit is exhausted (fs.inotify.max_user_watches); raise it, e.g. `sudo sysctl -w fs.inotify.max_user_watches=524288`'

pub fn watch_limit_hint(e &WatchError) ?string {
	if e.kind == .max_files_watch { return max_watches_hint.to_owned() }
	$if linux {
		if e.kind == .io && e.os_code == 24 {
			return 'the inotify instance limit is exhausted (fs.inotify.max_user_instances); raise it, e.g. `sudo sysctl -w fs.inotify.max_user_instances=1024`'.to_owned()
		}
		if e.kind == .io && e.os_code == 28 { return max_watches_hint.to_owned() }
	}
	return none
}

pub fn io_error(message string) IError { return WatchError{ kind: .io, message: message } }

pub fn watcher_error(what &string, e &WatchError) IError {
	if hint := watch_limit_hint(e) { return io_error('${*what}: ${e.message}; ${hint}') }
	return io_error('${*what}: ${e.message}')
}
