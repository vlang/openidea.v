module main

import vfswatch

fn main() {
	assert vfswatch.merge(none, .created) == .created
	path := '.git/HEAD'.to_owned()
	assert vfswatch.git_internal(&path) or { false }
	mut queued := vfswatch.QueuedChanges{}
	queued.push('file.rs'.to_owned(), vfswatch.PathChange{ change: .modified })
	queued.push('file.rs'.to_owned(), vfswatch.PathChange{ change: .modified })
	mut pending := vfswatch.PendingEvents{}
	pending.add(queued, 0)
	assert pending.deadline() or { -1 } == i64(vfswatch.debounce)
	events := pending.into_events()
	assert events.len == 1 && events[0].paths == ['file.rs']
}
