module pluginapi

import os
import rand
import json2
import crypto.blake3

pub interface SecretStore {
	get(plugin &string, name &string) ?string
	set(plugin &string, name &string, value &Scope) !
}

pub struct FileSecretStore {
pub:
	dir string
}

pub fn (s &FileSecretStore) file(plugin &string) string {
	return os.join_path(s.dir.clone(), plugin.clone(), 'secrets.json')
}

fn (s &FileSecretStore) load(plugin &string) map[string]string {
	path := s.file(plugin)
	text := os.read_file(path) or { return map[string]string{} }
	return json2.decode[map[string]string](text) or { return map[string]string{} }
}

pub fn (s &FileSecretStore) get(plugin &string, name &string) ?string {
	all := s.load(plugin)
	if *name in all { return all[*name].clone() }
	return none
}

pub fn (s &FileSecretStore) set(plugin &string, name &string, value &Scope) ! {
	mut all := s.load(plugin)
	if value.present { all[name.clone()] = value.window.clone() } else { all.delete(*name) }
	os.mkdir_all(s.dir.clone()) or { return failed(err.msg()) }
	path := s.file(plugin)
	parent := os.dir(path.clone())
	private_dir(&parent) or { return err }
	bytes := json2.encode(clone_map_string(&all)).bytes()
	replace_entry(&path, &bytes) or { return err }
}

pub struct CredentialSecretStore {
	fallback FileSecretStore
	services Services
	vault    ?VaultHandle
}

pub fn new_credential_secret_store(dir string, services Services) CredentialSecretStore {
	return CredentialSecretStore{ fallback: FileSecretStore{ dir: dir }, services: services }
}

fn credential_key(plugin &string, name &string) string { return '${*plugin}/${*name}' }

fn (s &CredentialSecretStore) forget_fallback(plugin &string, name &string) ! {
	if s.fallback.get(plugin, name) == none { return }
	s.fallback.set(plugin, name, &Scope{}) or { return err }
}

pub fn (s &CredentialSecretStore) get(plugin &string, name &string) ?string {
	key := credential_key(plugin, name)
	if vault := s.vault {
		if value := vault.get(&key) { return value.clone() }
	} else {
		if value := s.services.credential_get(&key) { return value.clone() }
	}
	return s.fallback.get(plugin, name)
}

pub fn (s &CredentialSecretStore) set(plugin &string, name &string, value &Scope) ! {
	key := credential_key(plugin, name)
	if value.present {
		s.write_credential(&key, &value.window) or {
			s.fallback.set(plugin, name, value) or { return err }
			return
		}
		s.forget_fallback(plugin, name) or { return err }
	} else {
		s.delete_credential(&key) or {}
		s.forget_fallback(plugin, name) or { return err }
	}
}

fn private_dir(path &string) ! {
	if os.is_link(path.clone()) { return failed('${*path}: private directory is a symbolic link') }
	if !os.exists(path.clone()) {
		os.mkdir(path.clone()) or { if !os.is_dir(path.clone()) { return failed(err.msg()) } }
	}
	if !os.is_dir(path.clone()) || os.is_link(path.clone()) {
		return failed('${*path}: not a private directory')
	}
	os.chmod(path.clone(), 0o700) or { return failed(err.msg()) }
}

fn storage_io(message string) IError { return failed('storage: ${message}') }

// A unique owner-only temporary directory provides exclusive creation without following a symlink.
// The completed file is renamed over the destination atomically, including an existing symlink.
fn replace_entry(path &string, bytes &[]u8) ! {
	parent := os.dir(path.clone())
	mut temporary := ''
	for _ in 0 .. 32 {
		candidate := os.join_path(parent.clone(), '.entry-${rand.uuid_v4()}.tmp')
		os.mkdir(candidate.clone()) or { continue }
		temporary = candidate
		break
	}
	if temporary.len == 0 { return storage_io('cannot create exclusive temporary entry') }
	defer { os.rmdir_all(temporary.clone()) or {} }
	os.chmod(temporary.clone(), 0o700) or { return storage_io(err.msg()) }
	file := os.join_path(temporary.clone(), 'value')
	mut out := os.open_file(file.clone(), 'wb', 0o600) or { return storage_io(err.msg()) }
	mut written := 0
	for written < bytes.len {
		n := out.write(bytes[written..].clone()) or {
			out.close()
			return storage_io(err.msg())
		}
		if n == 0 {
			out.close()
			return storage_io('short write')
		}
		written += n
	}
	out.flush()
	out.close()
	os.rename(file, path.clone()) or { return storage_io(err.msg()) }
}

pub fn entry_name(key &string) string { return blake3.sum256(key.bytes()).hex() }

// A direct lifetime-bound borrow retains the Rust (&str, &str) views without cloning payloads.
// The validated length prefix identifies the two string slices; only API outputs allocate strings.
pub fn storage_entry_key(entry &[]u8) string {
	n := int(entry[0]) | (int(entry[1]) << 8)
	return entry[2..n + 2].bytestr()
}

pub fn storage_entry_value(entry &[]u8) string {
	n := int(entry[0]) | (int(entry[1]) << 8)
	return entry[n + 2..].bytestr()
}

pub fn decode_entry[^a](bytes &^a []u8) ?&^a []u8 {
	if bytes.len < 2 { return none }
	n := int(bytes[0]) | (int(bytes[1]) << 8)
	if n > bytes.len - 2 { return none }
	key := bytes[2..n + 2]
	value := bytes[n + 2..]
	if !valid_utf8(&key) || !valid_utf8(&value) { return none }
	return bytes
}

fn write_entry(dir &string, key &string, value &string) ! {
	os.mkdir_all(dir.clone()) or { return storage_io(err.msg()) }
	if key.len > 65535 { return invalid('storage key cannot fit its length prefix') }
	mut bytes := [u8(key.len & 255), u8((key.len >> 8) & 255)]
	bytes << key.bytes()
	bytes << value.bytes()
	path := os.join_path(dir.clone(), entry_name(key))
	replace_entry(&path, &bytes) or { return err }
}

struct EntrySize {
	path string
	size u64
}

fn entries(dir &string) ![]EntrySize {
	if !os.exists(dir.clone()) { return []EntrySize{} }
	names := os.ls(dir.clone()) or { return storage_io(err.msg()) }
	mut out := []EntrySize{}
	for name in names {
		if os.file_ext(name.clone()) != '' { continue }
		path := os.join_path(dir.clone(), name.clone())
		size := os.file_size(path.clone())
		out << EntrySize{ path: path, size: if size > 2 { size - 2 } else { 0 } }
	}
	return out
}

pub fn (api &PluginApi) storage() !string {
	dir := api.shared.storage_dir(api.id())
	data := api.shared.cell.get().data_dir.clone()
	os.mkdir_all(data.clone()) or { return storage_io(err.msg()) }
	parent := os.dir(dir.clone())
	private_dir(&parent) or { return err }
	private_dir(&dir) or { return err }
	legacy := os.join_path(data, api.id().clone(), 'storage.json')
	if os.exists(legacy.clone()) {
		text := os.read_file(legacy.clone()) or { return storage_io(err.msg()) }
		values := json2.decode[map[string]string](text) or { return storage_io(err.msg()) }
		for key, value in values { write_entry(&dir, &key, &value) or { return err } }
		os.rm(legacy) or { return storage_io(err.msg()) }
	}
	return dir
}

pub fn (api &PluginApi) storage_get(key &string) !MaybeString {
	dir := api.storage() or { return err }
	file := os.join_path(dir, entry_name(key))
	bytes := os.read_bytes(file.clone()) or {
		if !os.exists(file) { return MaybeString{} }
		return storage_io(err.msg())
	}
	if entry := decode_entry(&bytes) {
		if storage_entry_key(entry) == *key {
			return MaybeString{ value: storage_entry_value(entry) }
		}
	}
	return MaybeString{}
}

pub fn (api &PluginApi) storage_set(key &string, value &Scope) ! {
	if key.len == 0 || key.len > max_key { return invalid('keys are 1–${max_key} bytes') }
	dir := api.storage() or { return err }
	file := os.join_path(dir.clone(), entry_name(key))
	if !value.present {
		os.rm(file.clone()) or { if os.exists(file) { return storage_io(err.msg()) } }
		return
	}
	all := entries(&dir) or { return err }
	mut others := u64(0)
	for e in all { if e.path != file { others = saturating_add(others, e.size) } }
	if others + u64(key.len) + u64(value.window.len) > u64(max_storage) {
		return invalid('storage is limited to 64 MiB (UTF-8 keys and values)')
	}
	write_entry(&dir, key, &value.window) or { return err }
}

pub fn (api &PluginApi) storage_keys(prefix &string) ![]string {
	dir := api.storage() or { return err }
	all := entries(&dir) or { return err }
	mut keys := []string{}
	for e in all {
		bytes := os.read_bytes(e.path.clone()) or { return storage_io(err.msg()) }
		if entry := decode_entry(&bytes) {
			decoded_key := storage_entry_key(entry)
			if decoded_key.starts_with(*prefix) { keys << decoded_key }
		}
	}
	keys.sort()
	return keys
}

pub fn (api &PluginApi) plugin_dir() !string {
	validate_id(api.id(), &literal_fe38c677a8) or { return err }
	os.mkdir_all(api.shared.cell.get().data_dir.clone()) or { return failed(err.msg()) }
	data := os.join_path(api.shared.cell.get().data_dir.clone(), api.id().clone())
	private_dir(&data) or { return err }
	files := os.join_path(data, 'files')
	private_dir(&files) or { return err }
	return canonical(&files)
}

pub fn (api &PluginApi) install_dir() !string { return canonical(&api.pkg.dir) }

fn check_unsaved(workspace ?WorkspaceHandle, path &string) ! {
	if w := workspace {
		if w.buffer_dirty(path) {
			return invalid('${*path}: the editor has unsaved changes for it; save them first')
		}
	}
}

fn too_large(path &string, max int) IError {
	return invalid('${*path}: file is larger than ${max >> 20} MiB')
}

fn not_a_file(path &string, e IError) IError {
	if !os.exists(path.clone()) { return not_found('${*path}: no such file') }
	if e.code() == 13 { return denied('${*path}: not readable') }
	return failed(e.msg())
}

fn not_writable(path &string, e IError) IError {
	if e is HostError { return HostError{ kind: e.kind, message: '${*path}: ${e.message}' } }
	return failed('${*path}: ${e.msg()}')
}

pub fn (api &PluginApi) read_text_file(real &string, max int) !string {
	if w := api.shared.workspace() {
		if text := w.buffer_text(real) { return text.clone() }
	}
	if !os.exists(real.clone()) { return not_found('${*real}: no such file') }
	if !os.is_file(real.clone()) { return invalid('${*real}: not a file') }
	if os.file_size(real.clone()) > u64(max) { return too_large(real, max) }
	loaded := api.shared.cell.get().services.vfs_load_text(real) or { return not_a_file(real, err) }
	if loaded.binary { return invalid('${*real}: not text; read it as bytes') }
	return loaded.text.clone()
}

pub fn (api &PluginApi) write_text_file(real &string, text &string) ! {
	check_unsaved(api.shared.workspace(), real) or { return err }
	mut encoding := 'utf-8'
	mut bom := false
	loaded := api.shared.cell.get().services.vfs_load_text(real) or {
		if os.exists(real.clone()) { return not_writable(real, err) }
		LoadedText{ encoding: 'utf-8' }
	}
	if loaded.binary { return invalid('${*real}: not text; write it as bytes') }
	encoding = loaded.encoding.clone()
	bom = loaded.has_bom
	private := api.plugin_dir() or { '' }
	is_private := private.len > 0 && has_path_prefix(real, &private)
	check_write_path(real) or { return err }
	if is_private {
		bytes := api.shared.cell.get().services.vfs_encode(text, &encoding, bom) or { return not_writable(real, err) }
		replace_entry(real, &bytes) or { return not_writable(real, err) }
	} else {
		api.shared.cell.get().services.vfs_save_text(real, text, &encoding, bom) or { return not_writable(real, err) }
	}
}

pub fn (api &PluginApi) write_bytes_file(real &string, bytes &[]u8) ! {
	check_unsaved(api.shared.workspace(), real) or { return err }
	private := api.plugin_dir() or { '' }
	is_private := private.len > 0 && has_path_prefix(real, &private)
	check_write_path(real) or { return err }
	if is_private {
		replace_entry(real, bytes) or { return not_writable(real, err) }
	} else {
		api.shared.cell.get().services.vfs_write_atomic(real, bytes) or { return not_writable(real, err) }
	}
}

fn (s &CredentialSecretStore) write_credential(key &string, value &string) ! {
	if vault := s.vault {
		vault.set(key, value) or { return err }
		return
	}
	s.services.credential_set(key, value) or { return err }
}

fn (s &CredentialSecretStore) delete_credential(key &string) ! {
	if vault := s.vault {
		vault.delete(key) or { return err }
		return
	}
	s.services.credential_delete(key) or { return err }
}
