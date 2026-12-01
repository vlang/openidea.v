module childprocess

import os
import time

$if windows {
	#flag -I @VMODROOT/childprocess
	#include "windows_native.h"
	#flag -ladvapi32

	@[typedef]
	struct C.PROCESSENTRY32W {
	mut:
		dwSize              u32
		th32ProcessID       u32
		th32ParentProcessID u32
	}

	@[typedef]
	struct C.FILETIME {
		dwLowDateTime  u32
		dwHighDateTime u32
	}

	fn C.CreateToolhelp32Snapshot(u32, u32) voidptr
	fn C.Process32FirstW(voidptr, &C.PROCESSENTRY32W) int
	fn C.Process32NextW(voidptr, &C.PROCESSENTRY32W) int
	fn C.OpenProcess(u32, int, u32) voidptr
	fn C.GetProcessTimes(voidptr, &C.FILETIME, &C.FILETIME, &C.FILETIME, &C.FILETIME) int
	fn C.openidea_exit_code(voidptr, &u32) int
	fn C.GetLastError() u32
	fn C.openidea_close_handle(voidptr)
	fn C.openidea_wait_handle(voidptr, u32) u32
	fn C.openidea_terminate_handle(voidptr)
	fn C.CreateJobObjectW(voidptr, voidptr) voidptr
	fn C.AssignProcessToJobObject(voidptr, voidptr) int
	fn C.IsProcessInJob(voidptr, voidptr, &int) int
	fn C.TerminateJobObject(voidptr, u32) int
	fn C.openidea_taskkill(u32)
	fn C.openidea_limit_job(voidptr) int
	fn C.openidea_job_is_running(voidptr) int
	fn C.openidea_keep_path_entry(&u16) int
	fn C.RegGetValueW(voidptr, voidptr, &u16, u32, &u32, voidptr, &u32) int

	const tree_exit_wait = 5 * time.second
	const cmd_env_limit = 8191
	const registry_read_flags = u32(C.RRF_RT_REG_EXPAND_SZ | C.RRF_RT_REG_SZ)

	struct ProcessEntry {
		id     u32
		parent u32
	}

	struct ProcessHandle {
		id     u32
		handle voidptr
	}

	struct Parent {
		id      u32
		started u64
	}

	pub struct ProcessTree implements Drop {
	mut:
		handles []ProcessHandle
	}

	pub fn capture_process_tree(pid u32) ProcessTree {
		root := open_with(pid, C.PROCESS_TERMINATE) or { return ProcessTree{} }
		mut handles := [root]
		handles << descendants_with(pid, C.PROCESS_TERMINATE)
		return ProcessTree{ handles: handles }
	}

	pub fn (tree &ProcessTree) is_running() bool {
		for process in tree.handles {
			if C.openidea_wait_handle(process.handle, 0) == u32(C.WAIT_TIMEOUT) {
				return true
			}
		}
		return false
	}

	pub fn (tree &ProcessTree) terminate() {
		for index := tree.handles.len - 1; index >= 0; index-- {
			C.openidea_terminate_handle(tree.handles[index].handle)
		}
	}

	pub fn (mut tree ProcessTree) drop() {
		close_processes(&tree.handles)
		tree.handles.clear()
	}

	fn close_processes(processes &[]ProcessHandle) {
		for process in processes {
			C.openidea_close_handle(process.handle)
		}
	}

	pub fn process_alive(pid u32) bool {
		if pid == 0 {
			return false
		}
		handle := C.OpenProcess(C.PROCESS_QUERY_LIMITED_INFORMATION, 0, pid)
		if handle == unsafe { nil } {
			return C.GetLastError() == u32(C.ERROR_ACCESS_DENIED)
		}
		defer { C.openidea_close_handle(handle) }
		mut code := u32(0)
		return C.openidea_exit_code(handle, &code) == 0 || code == u32(C.STILL_ACTIVE)
	}

	pub fn descendants(pid u32) []u32 {
		opened := process_descendants(pid)
		defer { close_processes(&opened) }
		return opened.map(it.id)
	}

	fn process_descendants(root u32) []ProcessHandle {
		return descendants_with(root, 0)
	}

	fn descendants_with(root u32, access u32) []ProcessHandle {
		root_handle := open(root) or { return []ProcessHandle{} }
		defer { C.openidea_close_handle(root_handle.handle) }
		root_started := started(&root_handle) or { return []ProcessHandle{} }
		entries := processes()
		mut seen := {
			root: true
		}
		mut stack := [Parent{ id: root, started: root_started }]
		mut found := []ProcessHandle{}
		for stack.len > 0 {
			parent := stack.pop()
			for entry in entries {
				if entry.parent != parent.id || entry.id in seen {
					continue
				}
				seen[entry.id] = true
				child := open_with(entry.id, access) or { continue }
				if birth := started(&child) {
					if birth >= parent.started {
						stack << Parent{ id: child.id, started: birth }
						found << child
						continue
					}
				}
				C.openidea_close_handle(child.handle)
			}
		}
		return found
	}

	fn processes() []ProcessEntry {
		snapshot := C.CreateToolhelp32Snapshot(C.TH32CS_SNAPPROCESS, 0)
		if snapshot == unsafe { nil } || snapshot == voidptr(-1) {
			return []
		}
		defer { C.openidea_close_handle(snapshot) }
		mut entry := C.PROCESSENTRY32W{}
		entry.dwSize = u32(sizeof(C.PROCESSENTRY32W))
		mut more := C.Process32FirstW(snapshot, &entry)
		mut found := []ProcessEntry{}
		for more != 0 {
			found << ProcessEntry{ id: entry.th32ProcessID, parent: entry.th32ParentProcessID }
			more = C.Process32NextW(snapshot, &entry)
		}
		return found
	}

	fn open(pid u32) ?ProcessHandle {
		return open_with(pid, 0)
	}

	fn open_with(pid u32, access u32) ?ProcessHandle {
		handle := C.OpenProcess(C.SYNCHRONIZE | C.PROCESS_QUERY_LIMITED_INFORMATION | access, 0, pid)
		if handle == unsafe { nil } {
			return none
		}
		return ProcessHandle{ id: pid, handle: handle }
	}

	fn started(process &ProcessHandle) ?u64 {
		mut creation := C.FILETIME{}
		mut ended := C.FILETIME{}
		mut kernel := C.FILETIME{}
		mut user := C.FILETIME{}
		if C.GetProcessTimes(process.handle, &creation, &ended, &kernel, &user) == 0 {
			return none
		}
		return u64(creation.dwHighDateTime) << 32 | u64(creation.dwLowDateTime)
	}

	fn wait_all(processes &[]ProcessHandle, within time.Duration) {
		until := i64(time.sys_mono_now()) + i64(within)
		for process in processes {
			left := until - i64(time.sys_mono_now())
			delay := if left > 0 { u32(left / i64(time.millisecond)) } else { u32(0) }
			C.openidea_wait_handle(process.handle, delay)
		}
	}

	fn taskkill_tree_of(pid u32) {
		if pid == 0 {
			return
		}
		children := process_descendants(pid)
		defer { close_processes(&children) }
		if children.len > 0 {
			C.openidea_taskkill(pid)
			wait_all(&children, tree_exit_wait)
		}
	}

	pub struct Job implements Drop {
	mut:
		handle voidptr
	}

	pub fn job_for_child(child &os.Process) ?Job {
		if child.pid <= 0 || child.status !in [.running, .stopped] {
			return none
		}
		return job_for_pid(u32(child.pid))
	}

	pub fn job_for_pid(pid u32) ?Job {
		handle := C.OpenProcess(C.PROCESS_SET_QUOTA | C.PROCESS_TERMINATE, 0, pid)
		if handle == unsafe { nil } {
			return none
		}
		defer { C.openidea_close_handle(handle) }
		return from_handle(handle)
	}

	fn from_handle(process voidptr) ?Job {
		handle := C.CreateJobObjectW(unsafe { nil }, unsafe { nil })
		if handle == unsafe { nil } || handle == voidptr(-1) {
			return none
		}
		if C.openidea_limit_job(handle) == 0 || C.AssignProcessToJobObject(handle, process) == 0 {
			C.openidea_close_handle(handle)
			return none
		}
		return Job{ handle: handle }
	}

	pub fn (mut job Job) drop() {
		if job.handle != unsafe { nil } {
			C.openidea_close_handle(job.handle)
			job.handle = unsafe { nil }
		}
	}

	pub fn (job &Job) assign_pid(pid u32) bool {
		if job.handle == unsafe { nil } {
			return false
		}
		handle := C.OpenProcess(C.PROCESS_SET_QUOTA | C.PROCESS_TERMINATE, 0, pid)
		if handle == unsafe { nil } {
			return false
		}
		defer { C.openidea_close_handle(handle) }
		return C.AssignProcessToJobObject(job.handle, handle) != 0
	}

	pub fn (job &Job) contains_pid(pid u32) bool {
		if job.handle == unsafe { nil } {
			return false
		}
		handle := C.OpenProcess(C.PROCESS_QUERY_LIMITED_INFORMATION, 0, pid)
		if handle == unsafe { nil } {
			return false
		}
		defer { C.openidea_close_handle(handle) }
		mut contained := 0
		return C.IsProcessInJob(handle, job.handle, &contained) != 0 && contained != 0
	}

	pub fn (job &Job) terminate() bool {
		return job.handle != unsafe { nil } && C.TerminateJobObject(job.handle, 1) != 0
	}

	pub fn (job &Job) is_running() bool {
		return job.handle != unsafe { nil } && C.openidea_job_is_running(job.handle) != 0
	}

	fn wide(text &string) []u16 {
		mut units := []u16{cap: text.len + 1}
		for ch in text.runes() {
			if ch <= 0xffff {
				units << u16(ch)
			} else {
				code := u32(ch) - 0x10000
				units << u16(0xd800 + (code >> 10))
				units << u16(0xdc00 + (code & 0x3ff))
			}
		}
		units << u16(0)
		return units
	}

	fn open_env_key() ?voidptr {
		label := 'Environment'
		name := wide(&label)
		mut key := voidptr(unsafe { nil })
		if C.RegOpenKeyExW(voidptr(C.HKEY_CURRENT_USER), name.data, 0, C.KEY_READ, &key) != 0 {
			return none
		}
		return key
	}

	pub fn user_path() ?string {
		key := open_env_key() or { return none }
		defer { C.RegCloseKey(key) }
		label := 'Path'
		text := read_registry_string(key, &label) or { return none }
		if text.trim_space() == '' {
			return none
		}
		return text.clone()
	}

	fn read_registry_string(key voidptr, label &string) ?string {
		name := wide(label)
		mut kind := u32(0)
		mut length := u32(0)
		if C.RegGetValueW(key, unsafe { nil }, name.data, registry_read_flags, &kind, unsafe { nil }, &length) != 0 || length == 0 {
			return none
		}
		for length != 0 {
			mut buffer := []u16{len: int(length / 2) + 1}
			code := C.RegGetValueW(key, unsafe { nil }, name.data, registry_read_flags, &kind, buffer.data, &length)
			if code == 0 {
				mut end := 0
				for end < buffer.len && buffer[end] != 0 {
					end++
				}
				return unsafe { string_from_wide2(buffer.data, end) }
			}
			if code != int(C.ERROR_MORE_DATA) {
				return none
			}
		}
		return none
	}

	fn compact_batch_path(mut cmd os.Process) {
		extension := os.file_ext(cmd.filename).to_lower_ascii()
		if extension !in ['.bat', '.cmd'] {
			return
		}
		for i, entry in cmd.env {
			if entry.all_before('=').to_upper_ascii() == 'PATH' {
				path := entry.all_after('=')
				if compact := compact_path(&path) {
					cmd.env[i] = 'PATH=' + compact
				}
				return
			}
		}
	}

	fn compact_path(path &string) ?string {
		if wide(path).len - 1 <= cmd_env_limit {
			return none
		}
		mut kept := []string{}
		for dir in path_entries(path, true) {
			units := wide(&dir)
			if C.openidea_keep_path_entry(units.data) != 0 {
				kept << dir.clone()
			}
		}
		result := join_path_entries(&kept, true) or { return none }
		if wide(&result).len - 1 <= cmd_env_limit {
			return result.clone()
		}
		return none
	}
}
