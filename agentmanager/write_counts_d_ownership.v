module agentmanager

import sync.arc

// Rust's cfg(test) FILE_WRITES counter remains test-only. The lazy global owns an
// Arc; its map is protected by the same native shared lock as other manager state.
$if test {
	struct FileWriteCounts {
		state shared FileWriteCountState
	}
	struct FileWriteCountState {
	mut:
		values map[string]u32
	}
	const file_writes = arc.new(FileWriteCounts{ state: FileWriteCountState{} })
	fn record_file_write(path string) {
		counter := file_writes.get()
		lock counter.state {
			counter.state.values[path.clone()] = (counter.state.values[path] or { 0 }) + 1
		}
	}
	fn file_write_count(path string) u32 {
		counter := file_writes.get()
		rlock counter.state {
			return counter.state.values[path] or { 0 }
		}
	}
}
