module javacompile

import encoding.utf8
import os

#include <stdlib.h>

// os.real_path deliberately falls back to the input on failure. Go workspace
// planning requires Rust canonicalize's fallible contract, so use the native
// filesystem primitive and copy its result into an ordinary owned V string.
fn canonical_path(path &string) !string {
	if path.contains('\x00') { return failure(.invalid, 'path contains a NUL byte') }
	$if windows {
		wide := path.to_wide()
		defer { unsafe { free(wide) } }
		handle := C.CreateFileW(wide, 0, 7, unsafe { nil }, 3, 0x02000000, unsafe { nil })
		if handle == voidptr(-1) { return failure(.internal, 'cannot canonicalize ${*path}') }
		defer { C.CloseHandle(handle) }
		needed := C.GetFinalPathNameByHandleW(handle, unsafe { nil }, 0, 0)
		if needed == 0 { return failure(.internal, 'cannot canonicalize ${*path}') }
		mut buffer := []u16{len: int(needed) + 1}
		length := C.GetFinalPathNameByHandleW(handle, unsafe { &buffer[0] }, u32(buffer.len), 0)
		if length == 0 || length >= u32(buffer.len) {
			return failure(.internal, 'cannot canonicalize ${*path}')
		}
		text := unsafe { string_from_wide2(&buffer[0], int(length)) }
		return simplify_windows_canonical(&text)
	} $else {
		result := unsafe { C.realpath(&char(path.str), nil) }
		if result == unsafe { nil } {
			return failure(.internal, 'cannot canonicalize ${*path}: ${os.last_error()}')
		}
		defer { unsafe { C.free(result) } }
		return unsafe { tos_clone(&u8(result)) }
	}
}

// dunce 1.0.5 strips only a safe VerbatimDisk prefix. Other prefixes and names
// with different legacy Win32 interpretations retain their exact spelling.
// Source: https://docs.rs/dunce/1.0.5/src/dunce/lib.rs.html
fn simplify_windows_canonical(path &string) string {
	if !path.starts_with('\\\\?\\') || path.len < 7 { return path.clone() }
	drive := (*path)[4]
	if !((drive >= `a` && drive <= `z`) || (drive >= `A` && drive <= `Z`)) || (*path)[5] != `:` || (*path)[6] != `\\` {
		return path.clone()
	}
	if !utf8.validate_str(path.clone()) || windows_utf16_units(path) > 260 { return path.clone() }
	for component in path[7..].split('\\') {
		if component == '' { continue }
		if !windows_filename_regular(component) || windows_reserved_stem(component) {
			return path.clone()
		}
	}
	return path[4..].clone()
}

fn windows_utf16_units(text &string) int {
	mut count := 0
	for character in text.runes() { count += if character > 0xffff { 2 } else { 1 } }
	return count
}

fn windows_filename_regular(name &string) bool {
	if name.len == 0 || windows_utf16_units(name) > 255 || name.ends_with('.') || name.ends_with(' ') {
		return false
	}
	for byte in name.bytes() {
		if byte <= 31 || byte in [`<`, `>`, `:`, `"`, `/`, `\\`, `|`, `?`, `*`] { return false }
	}
	return true
}

fn windows_reserved_stem(name &string) bool {
	last_dot := name.last_index('.') or { -1 }
	stem := if last_dot > 0 { name[..last_dot].clone() } else { name.clone() }
	trimmed := stem.trim_right('. ').to_upper_ascii()
	return trimmed in ['AUX', 'NUL', 'PRN', 'CON', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6',
		'COM7', 'COM8', 'COM9', 'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8',
		'LPT9']
}
