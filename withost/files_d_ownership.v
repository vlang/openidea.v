module withost

import os

pub fn file_kind(t NativeFileType) FileKind {
	return if t.file {
		FileKind.file
	} else if t.directory {
		FileKind.directory
	} else if t.symlink {
		FileKind.symlink
	} else {
		FileKind.other
	}
}

fn native_file_kind(t os.FileType) FileKind {
	return file_kind(NativeFileType{ file: t == .regular, directory: t == .directory, symlink: t == .symbolic_link })
}

pub fn file_stat(real &string, shown &string) !FileStat {
	meta := os.lstat(real.clone()) or {
		if err.code() == 2 {
			return WitError{ kind: .not_found, message: '${*shown}: no such file' }
		}
		return failed(err.msg())
	}
	return FileStat{
		kind:     native_file_kind(meta.get_filetype())
		size:     meta.size
		modified: if meta.mtime >= 0 {
			?u64(u64(meta.mtime))
		} else {
			none
		}
	}
}

pub fn (s &StoreData) plugin_dir() !string {
	dir := s.host.get().plugin_dir(&s.host.get().context) or { return err }
	return ipc_path(&dir)
}

pub fn (s &StoreData) fs_read_file(path string) !string {
	real := s.granted_file(&path) or { return err }
	return s.host.get().read_text_file(&s.host.get().context, &real, max_read_bytes) or { return err }
}

pub fn (s &StoreData) fs_read_bytes(path string) ![]u8 {
	real := s.granted_file(&path) or { return err }
	mut file := os.open(real) or {
		if err.code() == 2 { return WitError{ kind: .not_found, message: '${path}: no such file' } }
		return failed('${path}: ${err.msg()}')
	}
	defer { file.close() }
	mut bytes := []u8{}
	mut buffer := []u8{len: 8192}
	for bytes.len <= max_read_bytes {
		remaining := min(buffer.len, max_read_bytes + 1 - bytes.len)
		mut slice := buffer[..remaining].clone()
		n := file.read(mut slice) or {
			if err is os.Eof { break }
			return failed('${path}: ${err.msg()}')
		}
		if n == 0 { break }
		bytes << slice[..n]
	}
	if bytes.len > max_read_bytes {
		return invalid('${path}: larger than ${max_read_bytes >> 20} MiB')
	}
	return bytes
}

pub fn (s &StoreData) fs_stat(path string) !FileStat {
	real := s.granted_file(&path) or { return err }
	return file_stat(&real, &path) or { return err }
}

pub fn (s &StoreData) fs_read_dir(path string) ![]DirEntry {
	real := s.granted_file(&path) or { return err }
	names := os.ls(real.clone()) or {
		if err.code() == 2 {
			return WitError{ kind: .not_found, message: '${path}: no such directory' }
		}
		if os.is_file(real.clone()) { return invalid('${path}: not a directory') }
		return failed('${path}: ${err.msg()}')
	}
	mut entries := []DirEntry{}
	for name in names[..min(names.len, max_list_entries)] {
		kind := if st := os.lstat(os.join_path(real.clone(), name.clone())) {
			native_file_kind(st.get_filetype())
		} else {
			FileKind.other
		}
		entries << DirEntry{ name: name.clone(), kind: kind }
	}
	entries.sort(a.name < b.name)
	return entries
}

pub fn too_much_to_write(path &string) IError {
	return invalid('${*path}: more than ${max_write_bytes >> 20} MiB to write')
}

pub fn (s &StoreData) fs_write_file(path string, text string) ! {
	if text.len > max_write_bytes { return too_much_to_write(&path) }
	real := s.writable_file(&path) or { return err }
	s.host.get().write_text_file(&s.host.get().context, &real, &text) or { return err }
}

pub fn (s &StoreData) fs_write_bytes(path string, bytes []u8) ! {
	if bytes.len > max_write_bytes { return too_much_to_write(&path) }
	real := s.writable_file(&path) or { return err }
	s.host.get().write_bytes_file(&s.host.get().context, &real, &bytes) or { return err }
}
