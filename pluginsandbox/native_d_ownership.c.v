module pluginsandbox

import os

$if windows {
	#include <windows.h>
	#include <winioctl.h>
	fn C.CreateFileW(&u16, u32, u32, voidptr, u32, u32, voidptr) voidptr
	fn C.CloseHandle(voidptr) bool
	fn C.GetFinalPathNameByHandleW(voidptr, &u16, u32, u32) u32
	fn C.GetFileAttributesW(&u16) u32
	fn C.GetLastError() u32
	fn C.DeviceIoControl(voidptr, u32, voidptr, u32, voidptr, u32, &u32, voidptr) bool
} $else {
	#include <stdlib.h>
	fn C.realpath(&char, &char) &char
}

fn canonical(path &string) !string {
	if path.contains('\x00') {
		return error('invalid path')
	}
	$if windows {
		handle := open_for_path(path, u32(C.FILE_FLAG_BACKUP_SEMANTICS))!
		defer { C.CloseHandle(handle) }
		mut buffer := []u16{len: 32768}
		count := C.GetFinalPathNameByHandleW(handle, buffer.data, u32(buffer.len), 0)
		if count == 0 {
			return error_with_code('cannot resolve ${*path}', int(C.GetLastError()))
		}
		if count >= u32(buffer.len) {
			return error('cannot resolve ${*path}: path is too long')
		}
		real := unsafe { string_from_wide2(buffer.data, int(count)) }
		return strip_verbatim(&real)
	} $else {
		real := C.realpath(&char(path.str), unsafe { nil })
		if isnil(real) {
			return os.error_posix()
		}
		defer { unsafe { free(real) } }
		return unsafe { cstring_to_vstring(real) }
	}
}

$if windows {
	fn open_for_path(path &string, flags u32) !voidptr {
		wide := path.to_wide()
		defer { unsafe { free(wide) } }
		handle := C.CreateFileW(wide, 0,
			C.FILE_SHARE_READ | C.FILE_SHARE_WRITE | C.FILE_SHARE_DELETE, unsafe { nil },
			C.OPEN_EXISTING, flags, unsafe { nil })
		if handle == voidptr(-1) {
			return error_with_code('cannot open ${*path}', int(C.GetLastError()))
		}
		return handle
	}
}

fn is_link_or_reparse(path &string, meta os.Stat) !bool {
	if meta.get_filetype() == .symbolic_link {
		return true
	}
	$if windows {
		wide := path.to_wide()
		defer { unsafe { free(wide) } }
		attributes := C.GetFileAttributesW(wide)
		if attributes == u32(C.INVALID_FILE_ATTRIBUTES) {
			return error_with_code('cannot inspect ${*path}', int(C.GetLastError()))
		}
		return attributes & C.FILE_ATTRIBUTE_REPARSE_POINT != 0
	}
	return false
}

fn read_link(path &string) !string {
	$if windows {
		handle := open_for_path(path, u32(C.FILE_FLAG_OPEN_REPARSE_POINT | C.FILE_FLAG_BACKUP_SEMANTICS))!
		defer { C.CloseHandle(handle) }
		mut buffer := []u8{len: 16 * 1024}
		mut count := u32(0)
		if !C.DeviceIoControl(handle, C.FSCTL_GET_REPARSE_POINT, unsafe { nil }, 0, buffer.data,
			u32(buffer.len), &count, unsafe { nil }) {
			return error_with_code('cannot read symbolic link ${*path}', int(C.GetLastError()))
		}
		if count < 16 {
			return error('invalid reparse point')
		}
		tag := u32(buffer[0]) | (u32(buffer[1]) << 8) | (u32(buffer[2]) << 16) | (u32(buffer[3]) << 24)
		start := match tag {
			u32(C.IO_REPARSE_TAG_SYMLINK) { 20 }
			u32(C.IO_REPARSE_TAG_MOUNT_POINT) { 16 }
			else { return error('unsupported reparse point') }
		}
		offset := int(buffer[8]) | (int(buffer[9]) << 8)
		length := int(buffer[10]) | (int(buffer[11]) << 8)
		if offset % 2 != 0 || length % 2 != 0 || length == 0 || start + offset + length > int(count) {
			return error('invalid symbolic link target')
		}
		target := unsafe { string_from_wide2(&u16(&buffer[start + offset]), length / 2) }
		if target.starts_with('\\??\\') {
			return '\\\\?\\' + target[4..]
		}
		return target
	} $else {
		return os.readlink(*path)
	}
}
