module workspacesettings

import os
import rand
import encoding.utf8
import time

#include "@VMODROOT/workspacesettings/native.h"

fn C.openidea_workspace_exists(&char) int
fn C.openidea_workspace_temp_write(&char, voidptr, uint, int, int, &int) int
fn C.openidea_workspace_publish(&char, &char, int) int
fn C.openidea_workspace_zip_prefix(&C.OpenideaJavasdkZip, u32, voidptr, u64, int) i64

fn path_exists(path &string) !bool {
	if path.contains('\x00') { return error('path contains NUL') }
	status := C.openidea_workspace_exists(path.str)
	if status < 0 { return error('cannot inspect ${*path}: ${os.get_error_msg(-status)}') }
	return status != 0
}

fn write_atomic(path &string, text &string, no_clobber bool) ! {
	if path.contains('\x00') { return error('path contains NUL') }
	mut target := path.clone()
	if !no_clobber && os.is_link(*path) {
		if !os.exists(*path) {
			return error('cannot canonicalize missing settings symlink ${*path}')
		}
		target = os.real_path(*path)
		if os.is_link(target.clone()) {
			return error('cannot canonicalize settings symlink ${*path}')
		}
	}
	existing := os.stat(target.clone()) or { os.Stat{} }
	has_existing := existing.mode != 0
	if !no_clobber && has_existing && os.is_dir(target.clone()) {
		return invalid('${target} is a directory')
	}
	mode := if no_clobber || has_existing { 0o600 } else { 0o666 }
	temporary := os.join_path(os.dir(target.clone()), '.${os.base(target.clone())}.openidea-tmp-${os.getpid()}-${rand.uuid_v4()}')
	mut created := 0
	status := C.openidea_workspace_temp_write(temporary.str, text.str, uint(text.len), mode, int(!no_clobber), &created)
	defer { if created != 0 { os.rm(temporary) or {} } }
	if status != 0 {
		if !no_clobber && created == 0 && status in [1, 13] && has_existing {
			os.write_file(target.clone(), text.clone())!
			return
		}
		return error('cannot write settings temporary file: ${os.get_error_msg(status)}')
	}
	if !no_clobber && has_existing { os.chmod(temporary.clone(), int(existing.mode & 0o7777))! }
	mut published := 0
	for attempt in 0 .. 10 {
		published = C.openidea_workspace_publish(temporary.str, target.str, int(no_clobber))
		$if windows {
			if !no_clobber && published in [-5, -32, -33] && attempt < 9 {
				time.sleep(100 * time.millisecond)
				continue
			}
		}
		break
	}
	if published < 0 {
		return error('cannot publish settings file ${target}: OS error ${-published}')
	}
}

fn bounded_text(path &string, strict bool) !string {
	mut file := os.open(*path)!
	defer { file.close() }
	mut bytes := []u8{len: jetbrains_max_text}
	mut total := 0
	for total < bytes.len {
		mut chunk := []u8{len: bytes.len - total}
		count := file.read(mut chunk) or {
			if err is os.Eof { break }
			if strict { return err }
			break
		}
		if count == 0 { break }
		for i in 0 .. count { bytes[total + i] = chunk[i] }
		total += count
	}
	bytes.trim(total)
	text := bytes.bytestr()
	if !utf8.validate_str(text) {
		if strict { return error('stream did not contain valid UTF-8') }
		// read_to_string appends none of an invalid read's byte payload.
		return ''.to_owned()
	}
	return text
}

fn (mut archive NativeZip) read_prefix(index int) !string {
	physical := archive.entries[index].physical_index
	size := C.openidea_javasdk_zip_entry_size(archive.handle, physical)
	if size == ~u64(0) { return error('invalid ZIP entry') }
	limit := if size < u64(jetbrains_max_text) { int(size) } else { jetbrains_max_text }
	mut bytes := []u8{len: limit + 1}
	read := C.openidea_workspace_zip_prefix(archive.handle, physical, bytes.data, u64(limit), int(size < u64(jetbrains_max_text)))
	if read < 0 || read != limit { return error('cannot decode ZIP entry') }
	bytes.trim(limit)
	text := bytes.bytestr()
	if !utf8.validate_str(text) { return error('stream did not contain valid UTF-8') }
	return text
}
