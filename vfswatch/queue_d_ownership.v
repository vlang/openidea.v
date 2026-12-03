module vfswatch

pub fn (mut q QueuedChanges) push(path string, change PathChange) {
	key := path_key(&path)
	mut changes := q.paths[key].clone()
	if changes.len == 0 || changes.last() != change { changes << change }
	q.paths[key.clone()] = changes
	if key !in q.names { q.names[key.clone()] = path.clone() }
}

fn queue_one(filter &EventFilter, path &string, change Change, mut out QueuedChanges) {
	if info_exclude(path) {
		out.push(path.clone(), PathChange{ change: change })
		return
	}
	mut one := Changes{}
	filter.classify(path, change, mut one)
	for _, merged in one.kinds { out.push(path.clone(), PathChange{ change: merged }) }
}

pub fn queue_changes(filter &EventFilter, event &Event, mut out QueuedChanges) {
	if event.kind == .access { return }
	if event.kind == .rename_both && event.paths.len == 2 {
		queue_one(filter, &event.paths[0], .removed, mut out)
		queue_one(filter, &event.paths[1], .created, mut out)
		return
	}
	for path in event.paths {
		if event.kind in [.rename_any, .rename_other] {
			out.push(path.clone(), PathChange{ rename: true })
			continue
		}
		change := match event.kind {
			.create, .rename_to { Change.created }
			.remove, .rename_from { Change.removed }
			.rename_both {
				if symlink_exists(&path) { Change.created } else { Change.removed }
			}
			else { Change.modified }
		}
		queue_one(filter, &path, change, mut out)
	}
}

pub fn (p &PendingEvents) is_empty() bool { return p.changes.len == 0 }

pub fn (mut p PendingEvents) add(changes QueuedChanges, now i64) {
	if p.first == none { p.first = now }
	p.last = now
	p.received++
	for path, kinds in changes.paths {
		mut queued := p.changes[path].clone()
		for kind in kinds { if queued.len == 0 || queued.last() != kind { queued << kind } }
		p.changes[path.clone()] = queued
		if path !in p.names { p.names[path.clone()] = changes.names[path].clone() }
	}
}

pub fn (p &PendingEvents) deadline() ?i64 {
	first := p.first or { return none }
	last := p.last or { return none }
	quiet := last + i64(debounce)
	maximum := first + i64(max_delay)
	return if quiet < maximum { quiet } else { maximum }
}

pub fn (p PendingEvents) into_events() []Event {
	mut paths := p.changes.keys()
	paths.sort_with_compare(compare_paths)
	mut events := []Event{}
	for key in paths {
		path := p.names[key].clone()
		for change in p.changes[key] {
			if change.rename {
				events << Event{ kind: .rename_any, paths: [path.clone()] }
				continue
			}
			if change.change == .transient {
				events << Event{ kind: .create, paths: [path.clone()] }
				events << Event{ kind: .remove, paths: [path.clone()] }
				continue
			}
			kind := match change.change {
				.created, .vcs { EventKind.create }
				.removed { EventKind.remove }
				else { EventKind.modify }
			}
			events << Event{ kind: kind, paths: [path.clone()] }
		}
	}
	return events
}
