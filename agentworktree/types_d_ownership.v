module agentworktree

pub enum ErrorKind {
	unavailable
	not_found
	invalid
	internal
}

pub struct WorktreeError implements IError {
pub:
	kind    ErrorKind
	message string
}

pub fn (failure WorktreeError) msg() string { return failure.message.clone() }

pub fn (failure WorktreeError) code() int { return 1000 + int(failure.kind) }

fn worktree_error(kind ErrorKind, message string) WorktreeError {
	return WorktreeError{ kind: kind, message: message }
}

// Native owned records corresponding to the imported agent/VCS model records.
pub enum ChangeKind {
	added
	modified
	deleted
	renamed
	untracked
	ignored
	conflicted
}

pub struct Created implements IClone {
pub:
	path        string
	branch      string
	base        string
	base_commit string
}

pub struct AgentChange implements IClone {
pub mut:
	path     string
	rel_path string
	kind     ChangeKind
	added    u32
	removed  u32
	old_path ?string
	repo     ?string
}

pub struct AgentCommit implements IClone {
pub:
	id       string
	short_id string
	summary  string
	message  string
	time_ms  f64
	parent   ?string
	files    []AgentChange
}

pub struct AgentChanges implements IClone {
pub:
	uncommitted []AgentChange
	commits     []AgentCommit
}

pub struct AgentAcceptSkipped implements IClone {
pub:
	path   string
	reason string
}

pub struct AgentAcceptOutcome implements IClone {
pub:
	accepted []string
	skipped  []AgentAcceptSkipped
}

// A scalar representation of Option<(u64, u128)>. The timestamp retains all
// 128 bits so persisted copy names use exactly the Rust little-endian bytes.
pub struct Stamp {
pub:
	present       bool
	length        u64
	modified_low  u64
	modified_high u64
}

pub struct Content implements IClone {
pub:
	present bool
	bytes   []u8
}

pub struct MaybeString implements IClone {
pub:
	present bool
	value   string
}

pub fn some_text(value string) MaybeString { return MaybeString{ present: true, value: value } }

pub fn content(bytes []u8) Content { return Content{ present: true, bytes: bytes } }

struct Existing {
	readable bool
	content  Content
}

pub struct Touched implements IClone {
pub:
	present bool
	paths   map[string]bool
}

pub fn touched(paths []string) Touched {
	mut set := map[string]bool{}
	for path in paths { set[path.clone()] = true }
	return Touched{ present: true, paths: set }
}

pub enum TaskKind {
	local
	worktree
}

pub struct TaskBase implements IClone {
pub:
	kind      TaskKind
	directory string
	start     ?string
}

pub fn worktree(cwd string, base string) TaskBase {
	return TaskBase{ kind: .worktree, directory: cwd, start: base }
}

pub fn local(cwd string, start ?string) TaskBase {
	return TaskBase{ kind: .local, directory: cwd, start: start }
}

pub fn (base &TaskBase) cwd() string { return base.directory.clone() }

pub struct TurnStart implements IClone {
pub mut:
	head    ?string
	heads   map[string]string
	before  map[string]Stamp
	saved   map[string]bool
	changed Touched
	stamped bool
}

pub struct PutBack implements IClone {
pub:
	rel     string
	path    string
	content Content
}

pub struct Restamped implements IClone {
pub:
	rel   string
	stamp Stamp
}

pub struct TurnChanges implements IClone {
pub:
	worktree []string
	all      map[string]bool
}

pub struct Repository implements IClone {
pub:
	root       string
	metadata   []string
	executable ?string
pub mut:
	execution_allowed bool
}

pub struct Head implements IClone {
pub:
	branch ?string
	commit ?string
}

pub struct FileStatus implements IClone {
pub:
	path         string
	rel_path     string
	staged       ?ChangeKind
	unstaged     ?ChangeKind
	renamed_from ?string
}

pub struct ChangedFile implements IClone {
pub:
	path     string
	kind     ChangeKind
	old_path ?string
}

pub struct Numstat implements IClone {
pub:
	path    string
	added   u32
	removed u32
}

pub struct Commit implements IClone {
pub:
	id       string
	short_id string
	summary  string
	message  string
	time_ms  f64
	parents  []string
}

pub struct LineHunk {
pub:
	lines     u32
	old_lines u32
}

pub struct Worktrees {
	services Services
}

pub fn new_worktrees(services Services) Worktrees { return Worktrees{ services: services } }

struct TurnRepos {
	base   string
	repos  []Repository
	nested bool
}

struct Confined {
	root     string
	metadata []string
}
