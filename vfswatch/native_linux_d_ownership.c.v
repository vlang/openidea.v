module vfswatch

import os
import encoding.binary

$if linux {
	#include <sys/inotify.h>
	#include <errno.h>
	#include "@VMODROOT/vfswatch/native_stat.h"
	fn C.inotify_init1(int) int
	fn C.inotify_add_watch(int, &char, u32) int
	fn C.inotify_rm_watch(int, int) int
	fn C.openidea_vfs_mtime_ns(&char) i64

	fn native_mtime_ns(path &string) i64 { return C.openidea_vfs_mtime_ns(&char(path.str)) }

	struct NativeBackend {
	mut:
		fd              int = -1
		directories     map[int]string
		recursive_roots []string
		drain_limited   bool
	}

	fn open_native_backend() !Backend {
		fd := C.inotify_init1(C.IN_NONBLOCK | C.IN_CLOEXEC)
		if fd < 0 { return native_watch_error('cannot initialize inotify'.to_owned()) }
		return NativeBackend{ fd: fd }
	}

	fn native_watch_error(message string) WatchError {
		code := C.errno
		return WatchError{ kind: .io, os_code: code, message: '${message}: ${os.get_error_msg(code)} (os error ${code})' }
	}

	fn (_ NativeBackend) kind() BackendKind { return .native }

	fn (b &NativeBackend) drain_incomplete() bool { return b.drain_limited }

	fn (mut b NativeBackend) register(dir &string) ! {
		wd := C.inotify_add_watch(b.fd, &char(dir.str), u32(C.IN_CREATE | C.IN_DELETE | C.IN_MODIFY | C.IN_ATTRIB | C.IN_MOVED_FROM | C.IN_MOVED_TO | C.IN_DELETE_SELF | C.IN_MOVE_SELF | C.IN_ONLYDIR))
		if wd < 0 { return native_watch_error('cannot watch ${*dir}') }
		b.directories[wd] = dir.clone()
	}

	fn (mut b NativeBackend) recursive_register(root &string) ! {
		mut stack := [root.clone()]
		for stack.len > 0 {
			dir := stack.pop()
			b.register(&dir)!
			entries := os.ls(dir) or { continue }
			for entry in entries {
				path := os.join_path(dir, entry)
				if real_dir(&path) { stack << path.clone() }
			}
		}
	}

	fn (mut b NativeBackend) watch(dir &string, recursive bool) ! {
		if recursive {
			b.recursive_register(dir)!
			b.recursive_roots << dir.clone()
		} else {
			b.register(dir)!
		}
	}

	fn (mut b NativeBackend) unwatch(dir &string) ! {
		for wd, path in b.directories.clone() {
			if below(&path, dir) {
				C.inotify_rm_watch(b.fd, wd)
				b.directories.delete(wd)
			}
		}
	}

	fn (mut b NativeBackend) events() []Event {
		mut events := []Event{}
		b.drain_limited = true
		// Bound each drain so a continuous producer cannot starve queue deadlines
		// or shutdown. The next worker iteration reads any remaining notifications.
		for _ in 0 .. 4 {
			data, count := os.fd_read(b.fd, 65536)
			if count <= 0 {
				b.drain_limited = false
				break
			}
			bytes := data.bytes()
			mut at := 0
			for at + 16 <= bytes.len {
				wd := int(binary.little_endian_u32(bytes[at..at + 4]))
				mask := binary.little_endian_u32(bytes[at + 4..at + 8])
				length := int(binary.little_endian_u32(bytes[at + 12..at + 16]))
				if length < 0 || at + 16 + length > bytes.len { break }
				if mask & u32(C.IN_IGNORED) != 0 {
					b.directories.delete(wd)
					at += 16 + length
					continue
				}
				if wd !in b.directories {
					at += 16 + length
					continue
				}
				root := b.directories[wd].clone()
				mut end := at + 16
				for end < at + 16 + length && bytes[end] != 0 { end++ }
				name := bytes[at + 16..end].bytestr()
				path := if name.len == 0 { root.clone() } else { os.join_path(root, name) }
				kind := if mask & u32(C.IN_MOVED_FROM) != 0 {
					EventKind.rename_from
				} else if mask & u32(C.IN_MOVED_TO) != 0 {
					EventKind.rename_to
				} else if mask & u32(C.IN_CREATE) != 0 {
					EventKind.create
				} else if mask & u32(C.IN_DELETE | C.IN_DELETE_SELF) != 0 {
					EventKind.remove
				} else if mask & u32(C.IN_MOVE_SELF) != 0 {
					EventKind.rename_any
				} else {
					EventKind.modify
				}
				events << Event{ kind: kind, paths: [path.clone()] }
				if kind in [.create, .rename_to] && real_dir(&path) {
					for recursive in b.recursive_roots {
						if below(&path, &recursive) {
							b.recursive_register(&path) or { eprintln(err) }
							break
						}
					}
				}
				at += 16 + length
			}
		}
		return events
	}

	fn (mut b NativeBackend) close() {
		if b.fd >= 0 {
			os.fd_close(b.fd)
			b.fd = -1
		}
		b.directories.clear()
		b.recursive_roots.clear()
		b.drain_limited = false
	}
}
