module agentmanager

import os

// Rust SystemTime's identity includes nanoseconds. Keep both components in the
// Copilot fallback key: replacing a binary twice in one second must invalidate it.
struct FileModified implements IClone {
	seconds i64
	nanos   u32
}

struct BinaryMetadata {
	length   u64
	modified ?FileModified
}

$if linux {
	#include <sys/stat.h>
	#include <fcntl.h>
	struct C.statx_timestamp {
		tv_sec  i64
		tv_nsec u32
	}
	struct C.statx {
		stx_mask  u32
		stx_size  u64
		stx_mtime C.statx_timestamp
	}
	fn C.statx(int, &char, int, u32, &C.statx) int
}

fn native_binary_metadata(path string) ?BinaryMetadata {
	$if linux {
		mut raw := C.statx{}
		if C.statx(C.AT_FDCWD, path.str, 0, u32(C.STATX_SIZE | C.STATX_MTIME), &raw) != 0 {
			return none
		}
		mut modified := ?FileModified(none)
		if raw.stx_mask & u32(C.STATX_MTIME) != 0 {
			modified = FileModified{ seconds: raw.stx_mtime.tv_sec, nanos: raw.stx_mtime.tv_nsec }
		}
		return BinaryMetadata{ length: raw.stx_size, modified: modified }
	} $else {
		// The portable V stat API exposes whole seconds only. See README.md
		// for the non-Linux metadata precision limit and required extension.
		info := os.stat(path) or { return none }
		return BinaryMetadata{ length: info.size, modified: FileModified{ seconds: info.mtime } }
	}
}
