module pluginapi

import sync.arc

struct SecretCell {
	store SecretStore
}

pub struct SecretHandle implements IClone, Drop {
	cell arc.Arc[SecretCell]
}

pub fn secret_store(store SecretStore) SecretHandle {
	return SecretHandle{ cell: arc.new(SecretCell{ store: store }) }
}

pub fn (s &SecretHandle) clone() SecretHandle { return SecretHandle{ cell: s.cell.clone() } }

pub fn (mut s SecretHandle) drop() { s.cell.drop() }

pub fn (s &SecretHandle) get(plugin &string, name &string) ?string {
	return s.cell.get().store.get(plugin, name)
}

pub fn (s &SecretHandle) set(plugin &string, name &string, value &Scope) ! {
	s.cell.get().store.set(plugin, name, value) or { return err }
}

pub fn (s &Shared) secrets() SecretHandle {
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	if store := state.secrets { return store.clone() }
	return secret_store(FileSecretStore{ dir: s.cell.get().data_dir.clone() })
}

pub fn (s &Shared) set_secret_store(store SecretHandle) {
	mut state := <-s.cell.get().state
	state.secrets = store
	s.cell.get().state <- state
}

pub interface CredentialVault {
	available() bool
	get(key &string) ?string
	set(key &string, value &string) !
	delete(key &string) !
}

struct VaultCell {
	vault CredentialVault
}

pub struct VaultHandle implements IClone, Drop {
	cell arc.Arc[VaultCell]
}

pub fn credential_vault(vault CredentialVault) VaultHandle {
	return VaultHandle{ cell: arc.new(VaultCell{ vault: vault }) }
}

pub fn (v &VaultHandle) clone() VaultHandle { return VaultHandle{ cell: v.cell.clone() } }

pub fn (mut v VaultHandle) drop() { v.cell.drop() }

pub fn (v &VaultHandle) get(key &string) ?string { return v.cell.get().vault.get(key) }

pub fn (v &VaultHandle) set(key &string, value &string) ! {
	v.cell.get().vault.set(key, value) or { return err }
}

pub fn (v &VaultHandle) delete(key &string) ! {
	if !v.cell.get().vault.available() { return }
	v.cell.get().vault.delete(key) or { return err }
}

pub fn credential_secret_store_with_store(store VaultHandle, dir string) CredentialSecretStore {
	return CredentialSecretStore{ fallback: FileSecretStore{ dir: dir }, vault: store }
}
