module vfswatch

import os
import time

pub enum BackendKind {
	native
	polling
	injected
}

// The backend owns its descriptors/snapshots. It reports raw events; all
// debounce, ignore, registration and fallback policy remains in native V.
pub interface Backend {
	kind() BackendKind
	// True when the previous events() call hit its read budget. An empty
	// surfaced batch can still leave unread records (for example IN_IGNORED).
	drain_incomplete() bool
mut:
	watch(dir &string, recursive bool) !
	unwatch(dir &string) !
	events() []Event
	close()
}

pub type BackendFactory = fn (bool) !Backend

pub fn native_backend(polled bool) !Backend {
	if polled { return PollBackend{} }
	return open_native_backend()!
}

struct Stamp {
	mtime i64
	size  u64
	mode  u32
}

struct PollDirectory {
	path      string
	recursive bool
mut:
	entries map[string]Stamp
}

pub struct PollBackend {
mut:
	directories map[string]PollDirectory
	last_scan   i64
}

pub fn (_ PollBackend) kind() BackendKind { return .polling }

pub fn (_ PollBackend) drain_incomplete() bool { return false }

fn poll_entries(root &string, recursive bool) map[string]Stamp {
	mut entries := map[string]Stamp{}
	mut pending := [root.clone()]
	for pending.len > 0 {
		dir := pending.pop()
		names := os.ls(dir) or { continue }
		for name in names {
			path := os.join_path(dir, name)
			info := os.lstat(path) or { continue }
			entries[path.clone()] = Stamp{ mtime: native_mtime_ns(&path), size: info.size, mode: info.mode }
			if recursive && info.get_filetype() == .directory { pending << path.clone() }
		}
	}
	return entries
}

pub fn (mut b PollBackend) watch(dir &string, recursive bool) ! {
	if !os.is_dir(*dir) {
		return WatchError{ kind: .io, os_code: 2, message: 'cannot read directory ${*dir}' }
	}
	b.directories[path_key(dir)] = PollDirectory{ path: dir.clone(), recursive: recursive, entries: poll_entries(dir, recursive) }
	if b.last_scan == 0 { b.last_scan = time.sys_mono_now() }
}

pub fn (mut b PollBackend) unwatch(dir &string) ! { b.directories.delete(path_key(dir)) }

pub fn (mut b PollBackend) events() []Event {
	if time.sys_mono_now() - b.last_scan < i64(poll_interval) { return []Event{} }
	b.last_scan = time.sys_mono_now()
	return b.scan_now()
}

fn (mut b PollBackend) scan_now() []Event {
	mut events := []Event{}
	for key in b.directories.keys() {
		previous := b.directories[key].entries.clone()
		path := b.directories[key].path.clone()
		recursive := b.directories[key].recursive
		next := poll_entries(&path, recursive)
		for p, stamp in next {
			if p !in previous {
				events << Event{ kind: .create, paths: [p.clone()] }
			} else if stamp != previous[p] {
				events << Event{ kind: .modify, paths: [p.clone()] }
			}
		}
		for p in previous.keys() {
			if p !in next { events << Event{ kind: .remove, paths: [p.clone()] } }
		}
		b.directories[key].entries = next.clone()
	}
	return events
}

pub fn (mut b PollBackend) close() { b.directories.clear() }
