@[has_globals]
module vcsrepo

import sync

struct Grant implements IClone {
	allowed bool
	git     ?string
}

struct OpeningGit implements IClone {
	path string
}

struct ThreadScopes {
mut:
	mutex       &sync.Mutex = unsafe { nil }
	execution   map[u64]Grant
	opening_git map[u64]OpeningGit
}

__global execution = &ThreadScopes{ mutex: sync.new_mutex() }

pub struct ExecutionScope implements Drop {
mut:
	previous  []Grant
	thread_id u64
	active    bool
}

fn enter(allowed bool) ExecutionScope { return enter_with(allowed, none) }

fn enter_with(allowed bool, git ?string) ExecutionScope {
	id := sync.thread_id()
	execution.mutex.lock()
	defer { execution.mutex.unlock() }
	mut previous := []Grant{}
	mut next := Grant{ allowed: allowed, git: git }
	if outer := execution.execution[id] {
		previous << outer.clone()
		next = Grant{ allowed: allowed && outer.allowed, git: clone_optional_string(outer.git) }
	}
	execution.execution[id] = next
	return ExecutionScope{ previous: previous, thread_id: id, active: true }
}

pub fn (mut scope ExecutionScope) drop() {
	if !scope.active { return }
	execution.mutex.lock()
	defer { execution.mutex.unlock() }
	if scope.previous.len == 0 {
		execution.execution.delete(scope.thread_id)
	} else {
		execution.execution[scope.thread_id] = scope.previous[0].clone()
	}
	scope.previous.clear()
	scope.active = false
}

pub fn execution_allowed() bool {
	execution.mutex.lock()
	defer { execution.mutex.unlock() }
	if value := execution.execution[sync.thread_id()] { return value.allowed }
	return false
}

pub fn scoped_git_executable() ?string {
	execution.mutex.lock()
	defer { execution.mutex.unlock() }
	if value := execution.execution[sync.thread_id()] {
		if value.allowed { return clone_optional_string(value.git) }
	}
	return none
}

struct Restore implements Drop {
mut:
	previous  ?string
	thread_id u64
	active    bool
}

fn (mut restore Restore) drop() {
	if !restore.active { return }
	execution.mutex.lock()
	defer { execution.mutex.unlock() }
	if value := restore.previous {
		execution.opening_git[restore.thread_id] = OpeningGit{ path: value.clone() }
	} else {
		execution.opening_git.delete(restore.thread_id)
	}
	restore.previous = none
	restore.active = false
}

pub fn with_git_executable[T](git ?string, action fn () T) T {
	mut restore := enter_opening(git)
	defer { restore.drop() }
	return action()
}

// Rust's generic callback can itself return a Result; V spells that case separately.
pub fn with_git_executable_result[T](git ?string, action fn () !T) !T {
	mut restore := enter_opening(git)
	defer { restore.drop() }
	return action() or { return err }
}

fn enter_opening(git ?string) Restore {
	id := sync.thread_id()
	execution.mutex.lock()
	previous := if id in execution.opening_git {
		?string(execution.opening_git[id].path.clone())
	} else {
		?string(none)
	}
	if value := clean_optional_path(git) {
		execution.opening_git[id] = OpeningGit{ path: value.clone() }
	} else {
		execution.opening_git.delete(id)
	}
	execution.mutex.unlock()
	return Restore{ previous: previous, thread_id: id, active: true }
}

pub fn opening_git_executable() ?string {
	execution.mutex.lock()
	defer { execution.mutex.unlock() }
	id := sync.thread_id()
	if id !in execution.opening_git { return none }
	// Clone the map entry before returning: the result owns its path snapshot.
	value := execution.opening_git[id].path.clone()
	return value
}

fn clone_optional_string(value ?string) ?string {
	if text := value { return text.clone() }
	return none
}

fn clean_optional_path(path ?string) ?string {
	if value := path {
		if value != '' { return value.clone() }
	}
	return none
}

pub fn (repo &Repo) execution_scope() ExecutionScope {
	cell := repo.cell.get()
	state := <-cell.state
	allowed := state.execution_allowed
	path := clone_optional_string(state.git_executable)
	cell.state <- state
	return enter_with(allowed, path)
}
