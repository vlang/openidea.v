module vcsrepo

import gitcli
import os
import sync.arc
import time

pub struct Maybe[T] implements IClone {
pub:
	values []T
}

pub fn some[T](value T) Maybe[T] { return Maybe[T]{ values: [value] } }

pub fn (value &Maybe[T]) is_some() bool { return value.values.len != 0 }

pub struct FileStatus implements IClone {
pub mut:
	path         string
	rel_path     string
	staged       ?ChangeKind
	unstaged     ?ChangeKind
	renamed_from ?string
}

pub struct AutomaticShelf implements IClone {
pub:
	directory       string
	changelist_root ?string
}

pub struct TrackingExpectation implements IClone {
pub:
	tip      string
	upstream string
}

pub struct Preservation implements IClone {
pub:
	id string
}

pub struct NumstatEntry implements IClone {
pub:
	path    string
	added   u32
	removed u32
}

pub struct WorkingPatch implements IClone {
pub:
	text  string
	files []string
}

pub struct HeadState implements IClone {
pub:
	branch ?string
	commit ?string
}

pub struct CommitObject implements IClone {
pub:
	id   string
	data []u8
}

pub struct LogSignature implements IClone {
pub:
	code        string
	signer      string
	key         string
	fingerprint string
}

fn (signature &LogSignature) apply(mut details LogDetails) {
	details.signature = signature.code.clone()
	details.signer = signature.signer.clone()
	details.key = signature.key.clone()
	details.fingerprint = signature.fingerprint.clone()
}

struct CachedSignature implements IClone {
	checked_at u64
	signature  LogSignature
}

struct RepoState {
mut:
	execution_allowed    bool
	git_executable       ?string
	ignored_names        []string
	cli_status           bool
	stale                bool
	automatic_shelf      ?AutomaticShelf
	signature_generation u64
	signatures           map[string]CachedSignature
}

struct RepoCell implements Drop {
mut:
	root_path        string
	git_directory    string
	common_directory string
	dependencies     Dependencies
	state            chan RepoState
}

pub struct Repo implements IClone, Drop {
	cell arc.Arc[RepoCell]
}

pub fn new_repository(root string, git_dir string, common_dir string, dependencies Dependencies) Repo {
	gate := chan RepoState{cap: 1}
	gate <- RepoState{ git_executable: opening_git_executable() }
	return Repo{ cell: arc.new(RepoCell{ root_path: root, git_directory: git_dir, common_directory: common_dir, dependencies: dependencies, state: gate }) }
}

pub fn (repo &Repo) clone() Repo { return Repo{ cell: repo.cell.clone() } }

pub fn (mut repo Repo) drop() { repo.cell.drop() }

fn (mut cell RepoCell) drop() {
	mut state := <-cell.state
	state.ignored_names.clear()
	state.signatures.clear()
	state.git_executable = none
	state.automatic_shelf = none
	cell.state.close()
	cell.dependencies = Dependencies{}
	cell.root_path = ''
	cell.git_directory = ''
	cell.common_directory = ''
}

pub fn (repo &Repo) root() string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	return repo.cell.get().root_path.clone()
}

pub fn (repo &Repo) is_stale() bool {
	cell := repo.cell.get()
	state := <-cell.state
	value := state.stale
	cell.state <- state
	return value
}

pub fn (repo &Repo) set_automatic_shelf(directory ?string, changelist_root ?string) {
	cell := repo.cell.get()
	mut state := <-cell.state
	state.automatic_shelf = if value := directory {
		?AutomaticShelf(AutomaticShelf{ directory: value.clone(), changelist_root: changelist_root })
	} else {
		?AutomaticShelf(none)
	}
	cell.state <- state
}

pub fn (repo &Repo) automatic_shelf() ?AutomaticShelf {
	cell := repo.cell.get()
	state := <-cell.state
	result := if value := state.automatic_shelf {
		?AutomaticShelf(value.clone())
	} else {
		?AutomaticShelf(none)
	}
	cell.state <- state
	return result
}

pub fn (repo &Repo) set_ignored_names(names []string) {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	cell := repo.cell.get()
	mut state := <-cell.state
	state.ignored_names = names
	cell.state <- state
}

pub fn (repo &Repo) set_cli_status(on bool) {
	cell := repo.cell.get()
	mut state := <-cell.state
	state.cli_status = on
	cell.state <- state
}

pub fn (repo &Repo) set_execution_allowed(allowed bool) {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	cell := repo.cell.get()
	mut state := <-cell.state
	state.execution_allowed = allowed
	cell.state <- state
}

pub fn (repo &Repo) set_git_executable(path ?string) {
	cell := repo.cell.get()
	mut state := <-cell.state
	state.git_executable = clean_optional_path(path)
	cell.state <- state
}

pub fn (repo &Repo) metadata_dirs() ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	repo.require_live()!
	return [repo.cell.get().git_directory.clone(), repo.cell.get().common_directory.clone()]
}

fn (repo &Repo) require_live() ! {
	cell := repo.cell.get()
	if !os.is_dir(cell.root_path) || !os.is_dir(cell.git_directory) {
		mut state := <-cell.state
		state.stale = true
		cell.state <- state
		return error('git repository worktree or metadata directory is no longer available')
	}
}

pub fn (repo &Repo) cli_repository() gitcli.Repository {
	path := scoped_git_executable()
	chosen := if value := path {
		if os.is_abs_path(value) {
			?string(value.clone())
		} else {
			?string(os.join_path(repo.cell.get().root_path, value))
		}
	} else {
		?string(none)
	}
	return gitcli.Repository{ root: repo.cell.get().root_path.clone(), executable: chosen, execution_allowed: execution_allowed() }
}

fn (repo &Repo) rel_path(path &string) !string {
	root := os.norm_path(repo.cell.get().root_path)
	absolute := os.norm_path(if os.is_abs_path(*path) {
		path.clone()
	} else {
		os.join_path(root, *path)
	})
	if absolute == root { return '' }
	prefix := root.trim_right(os.path_separator) + os.path_separator
	if !absolute.starts_with(prefix) { return error('path is outside the repository') }
	return absolute[prefix.len..].replace(os.path_separator, '/')
}

fn (repo &Repo) rel_paths(paths &[]string) ![]string {
	mut result := []string{cap: paths.len}
	for path in paths { result << repo.rel_path(path)! }
	return result
}

fn (repo &Repo) command(args &[]string) !gitcli.Output {
	cli := repo.cli_repository()
	input := []u8{}
	return gitcli.run(&cli, args, &input) or { return err }
}

fn (repo &Repo) raw_command(args &[]string) !gitcli.Output {
	cli := repo.cli_repository()
	input := []u8{}
	return gitcli.run_raw(&cli, args, &input) or { return err }
}

fn no_cancel() bool { return false }

fn no_output(_ &string) {}

fn cancelled(cancel gitcli.Cancellation) ! {
	if cancel() { return error('cancelled') }
}

pub fn (stash &Stash) same_entry(other &Stash) bool {
	return stash.id == other.id && stash.message == other.message && stash.time_ms == other.time_ms
}

pub fn (outcome &CheckoutOutcome) switched() bool {
	return outcome is CheckoutOutcomeDone || outcome is CheckoutOutcomeConflicts || outcome is CheckoutOutcomeRestoreFailed
}

pub fn (repo &Repo) invalidate_log_signatures() {
	cell := repo.cell.get()
	mut state := <-cell.state
	state.signature_generation++
	state.signatures.clear()
	cell.state <- state
}

fn (repo &Repo) cached_signature(id &string, now u64) ?LogSignature {
	cell := repo.cell.get()
	state := <-cell.state
	mut result := ?LogSignature(none)
	if saved := state.signatures[*id] {
		elapsed := if now >= saved.checked_at { now - saved.checked_at } else { u64(0) }
		if elapsed < u64(60 * time.second) { result = saved.signature.clone() }
	}
	cell.state <- state
	return result
}

fn (repo &Repo) store_signatures(generation u64, checked_at u64, signatures &map[string]LogSignature) {
	cell := repo.cell.get()
	mut state := <-cell.state
	defer { cell.state <- state }
	if generation != state.signature_generation || signatures.len == 0 { return }
	for id, saved in state.signatures {
		if checked_at >= saved.checked_at && checked_at - saved.checked_at >= u64(60 * time.second) {
			state.signatures.delete(id)
		}
	}
	for id, signature in signatures {
		if existing := state.signatures[id] {
			if existing.checked_at > checked_at { continue }
		}
		state.signatures[id.clone()] = CachedSignature{ checked_at: checked_at, signature: signature.clone() }
	}
	for state.signatures.len > 1000 {
		mut oldest := ''
		mut stamp := ~u64(0)
		for id, saved in state.signatures {
			if saved.checked_at < stamp || (saved.checked_at == stamp && id < oldest) {
				oldest = id.clone()
				stamp = saved.checked_at
			}
		}
		state.signatures.delete(oldest)
	}
}
