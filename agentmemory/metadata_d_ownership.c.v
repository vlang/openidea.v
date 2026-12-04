module agentmemory

#include <sys/stat.h>

$if windows {
	#include <windows.h>
}

#include "@VMODROOT/agentmemory/native_metadata.h"

fn C.openidea_memory_modified_ms(&char) f64

fn modified_millis(path &string) ?f64 {
	if path.contains('\x00') { return none }
	value := unsafe { C.openidea_memory_modified_ms(&char(path.str)) }
	if value < 0 { return none }
	return value
}

fn C.openidea_memory_remove_file(&char) int

// Returns false only for Rust ErrorKind::NotFound; directories are never removed.
fn unlink_file(path &string) !bool {
	if path.contains('\x00') {
		return error_with_code('path contains an interior NUL', int(C.EINVAL))
	}
	code := unsafe { C.openidea_memory_remove_file(&char(path.str)) }
	if code == 0 { return true }
	if code == int(C.ENOENT) { return false }
	return error_with_code('cannot remove file ${*path}: OS error ${code}', code)
}

fn is_missing_error(code int) bool { return code == int(C.ENOENT) }

fn C.openidea_memory_canonical(&char, &char, int) int

fn canonical_result(path &string) !string {
	if path.contains('\x00') {
		return error_with_code('path contains an interior NUL', int(C.EINVAL))
	}
	mut buffer := []u8{len: 131072}
	count := unsafe { C.openidea_memory_canonical(&char(path.str), &char(buffer.data), buffer.len) }
	if count < 0 { return error_with_code('cannot canonicalize ${*path}', -count) }
	resolved := buffer[..count].bytestr()
	$if windows {
		return simplify_windows_canonical(&resolved)
	}
	return resolved.clone()
}
