module workspacesettings

// Only the ZIP codec/resource is foreign, replacing the Rust zip crate.
// Effective names, duplicate precedence and selected manifest validation are V.
#flag -I @VEXEROOT/thirdparty/zip
#flag -I @VMODROOT/javasdk
#include "@VMODROOT/workspacesettings/native.h"

struct C.OpenideaJavasdkZip {}

fn C.openidea_javasdk_zip_open(&char, &int) &C.OpenideaJavasdkZip
fn C.openidea_javasdk_zip_close(&C.OpenideaJavasdkZip)
fn C.openidea_javasdk_zip_total(&C.OpenideaJavasdkZip) u64
fn C.openidea_javasdk_zip_entry_size(&C.OpenideaJavasdkZip, u32) u64
fn C.openidea_javasdk_zip_name_length(&C.OpenideaJavasdkZip, u32) u64
fn C.openidea_javasdk_zip_name(&C.OpenideaJavasdkZip, u32) &u8
fn C.openidea_javasdk_zip_extra_length(&C.OpenideaJavasdkZip, u32) u64
fn C.openidea_javasdk_zip_extra(&C.OpenideaJavasdkZip, u32) &u8
fn C.openidea_javasdk_zip_read_all(&C.OpenideaJavasdkZip, u32, voidptr, u64) i64

struct ZipNameEntry {
	physical_index u32
	raw_name       string
	decoded_name   string
}

struct NativeZip implements Drop {
mut:
	handle  &C.OpenideaJavasdkZip = unsafe { nil }
	entries []ZipNameEntry
	current int = -1
}

fn open_zip(path &string) !NativeZip {
	if path.contains('\x00') { return error('ZIP path contains NUL') }
	mut status := 0
	handle := C.openidea_javasdk_zip_open(path.str, &status)
	if isnil(handle) { return error('cannot open ZIP archive (${status})') }
	mut archive := NativeZip{ handle: handle }
	archive.load_names() or {
		archive.drop()
		return err
	}
	return archive
}

fn (mut archive NativeZip) drop() {
	if !isnil(archive.handle) {
		C.openidea_javasdk_zip_close(archive.handle)
		archive.handle = unsafe { nil }
	}
	archive.entries = []ZipNameEntry{}
	archive.current = -1
}

fn (mut archive NativeZip) load_names() ! {
	count := C.openidea_javasdk_zip_total(archive.handle)
	if count >= u64(max_int) { return error('ZIP archive exceeds native array capacity') }
	mut positions := map[string]int{}
	for index in 0 .. int(count) {
		name_size := int(C.openidea_javasdk_zip_name_length(archive.handle, u32(index)))
		mut raw := []u8{len: name_size}
		if name_size > 0 {
			unsafe { vmemcpy(raw.data, C.openidea_javasdk_zip_name(archive.handle, u32(index)), name_size) }
		}
		extra_size := int(C.openidea_javasdk_zip_extra_length(archive.handle, u32(index)))
		mut extra := []u8{len: extra_size}
		if extra_size > 0 {
			unsafe { vmemcpy(extra.data, C.openidea_javasdk_zip_extra(archive.handle, u32(index)), extra_size) }
		}
		effective := zip_effective_name(&raw, &extra)!
		key := effective.clone().bytestr()
		entry := ZipNameEntry{ physical_index: u32(index), raw_name: key.clone(), decoded_name: zip_decode_name(&effective) }
		if position := positions[key] {
			archive.entries[position] = entry
		} else {
			positions[key.clone()] = archive.entries.len
			archive.entries << entry
		}
	}
}

fn (mut archive NativeZip) open_entry(name &string) ! {
	for index in 0 .. archive.entries.len {
		if archive.entries[index].raw_name == *name {
			archive.current = index
			return
		}
	}
	for index in 0 .. archive.entries.len {
		if archive.entries[index].decoded_name == *name {
			archive.current = index
			return
		}
	}
	return error('ZIP entry not found: ${*name}')
}

fn (mut archive NativeZip) read_entry_bytes() ![]u8 {
	if archive.current < 0 || archive.current >= archive.entries.len {
		return error('ZIP entry is not open')
	}
	index := archive.entries[archive.current].physical_index
	size := C.openidea_javasdk_zip_entry_size(archive.handle, index)
	if size >= u64(max_int) { return error('ZIP entry exceeds native array capacity') }
	mut bytes := []u8{len: int(size) + 1}
	read := C.openidea_javasdk_zip_read_all(archive.handle, index, bytes.data, size)
	if read < 0 || u64(read) != size { return error('cannot decode ZIP entry') }
	bytes.trim(int(size))
	return bytes
}
