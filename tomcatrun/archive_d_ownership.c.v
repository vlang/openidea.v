module tomcatrun

// Only the archive codec/resource is foreign; names, enclosure checks,
// synchronization, deployment and launch policy remain ownership-checked V.
#flag -I @VEXEROOT/thirdparty/zip
#flag -I @VMODROOT/tomcatrun
#include "zip_native.h"

struct C.zip_t {}

fn C.zip_openwitherror(path &char, level int, mode u8, status &int) &C.zip_t
fn C.zip_close(handle &C.zip_t)
fn C.zip_entry_openbyindex(handle &C.zip_t, index u64) int
fn C.zip_entry_name(handle &C.zip_t) &char
fn C.openidea_tomcat_zip_name_length(handle &C.zip_t) u64
fn C.openidea_tomcat_zip_extra_length(handle &C.zip_t) u64
fn C.openidea_tomcat_zip_extra(handle &C.zip_t) &u8
fn C.zip_entry_size(handle &C.zip_t) u64
fn C.zip_entry_noallocread(handle &C.zip_t, data voidptr, size u64) i64
fn C.zip_entries_total(handle &C.zip_t) i64
fn C.zip_strerror(status int) &char

struct ZipNameEntry {
	physical_index int
	raw_name       string
	decoded_name   string
}

struct NativeZip implements Drop {
mut:
	handle  &C.zip_t = unsafe { nil }
	entries []ZipNameEntry
	current int = -1
}

fn archive_error(status int) IError {
	message := unsafe { cstring_to_vstring(C.zip_strerror(status)) }
	return invalid('Cannot read ZIP archive: ${message}')
}

fn open_zip(path &string) !NativeZip {
	mut status := 0
	handle := C.zip_openwitherror(path.str, 0, `r`, &status)
	if isnil(handle) { return archive_error(status) }
	mut archive := NativeZip{ handle: handle }
	archive.load_names() or {
		archive.drop()
		return err
	}
	return archive
}

fn (mut archive NativeZip) drop() {
	if !isnil(archive.handle) {
		C.zip_close(archive.handle)
		archive.handle = unsafe { nil }
	}
	archive.entries = []ZipNameEntry{}
	archive.current = -1
}

// ZipArchive stores metadata in an insertion-ordered map keyed by the raw name
// after valid UnicodePath overrides. A later duplicate replaces its metadata
// while retaining the first position; by-name lookup tries raw bytes first.
fn (mut archive NativeZip) load_names() ! {
	count := C.zip_entries_total(archive.handle)
	if count < 0 { return archive_error(int(count)) }
	if count > max_int { return invalid('ZIP archive has too many entries') }
	mut positions := map[string]int{}
	for index in 0 .. int(count) {
		status := C.zip_entry_openbyindex(archive.handle, u64(index))
		if status < 0 { return archive_error(status) }
		name_size := int(C.openidea_tomcat_zip_name_length(archive.handle))
		mut raw := []u8{len: name_size}
		if name_size > 0 {
			unsafe { vmemcpy(raw.data, C.zip_entry_name(archive.handle), name_size) }
		}
		extra_size := int(C.openidea_tomcat_zip_extra_length(archive.handle))
		mut extra := []u8{len: extra_size}
		if extra_size > 0 {
			unsafe { vmemcpy(extra.data, C.openidea_tomcat_zip_extra(archive.handle), extra_size) }
		}
		effective := zip_effective_name(&raw, &extra)!
		key := effective.clone().bytestr()
		entry := ZipNameEntry{ physical_index: index, raw_name: key.clone(), decoded_name: zip_decode_name(&effective) }
		if position := positions[key] {
			archive.entries[position] = entry
		} else {
			positions[key.clone()] = archive.entries.len
			archive.entries << entry
		}
	}
}

fn (mut archive NativeZip) open_entry_by_index(index int) ! {
	if index < 0 || index >= archive.entries.len { return invalid('ZIP entry index out of range') }
	status := C.zip_entry_openbyindex(archive.handle, u64(archive.entries[index].physical_index))
	if status < 0 { return archive_error(status) }
	archive.current = index
}

fn (mut archive NativeZip) open_entry(name &string) ! {
	for index in 0 .. archive.entries.len {
		if archive.entries[index].raw_name == *name { return archive.open_entry_by_index(index) }
	}
	for index in 0 .. archive.entries.len {
		if archive.entries[index].decoded_name == *name {
			return archive.open_entry_by_index(index)
		}
	}
	return invalid('Cannot read ZIP archive: entry not found: ${*name}')
}

fn (archive &NativeZip) total() !int { return archive.entries.len }

fn (archive &NativeZip) name() string {
	if archive.current < 0 || archive.current >= archive.entries.len { return '' }
	return archive.entries[archive.current].decoded_name.clone()
}

fn (archive &NativeZip) is_dir() !bool {
	if archive.current < 0 || archive.current >= archive.entries.len {
		return invalid('ZIP entry is not open')
	}
	name := &archive.entries[archive.current].raw_name
	// Rust ZipFile::is_dir accepts either separator at the end of the effective raw name.
	return name.ends_with('/') || name.ends_with('\\')
}

fn (mut archive NativeZip) read_entry_bytes() ![]u8 {
	size := C.zip_entry_size(archive.handle)
	if size >= u64(max_int) { return invalid('ZIP entry exceeds native array capacity') }
	// One extra byte keeps the borrowed C destination non-null for an empty entry.
	mut bytes := []u8{len: int(size) + 1}
	read := C.zip_entry_noallocread(archive.handle, bytes.data, u64(size))
	if read < 0 { return archive_error(int(read)) }
	if u64(read) != size { return invalid('ZIP entry length mismatch') }
	bytes.trim(int(size))
	return bytes
}
