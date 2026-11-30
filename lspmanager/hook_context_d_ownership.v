module lspmanager

import sync.arc
import x.json2

// An explicitly owned environment for callbacks. Native application contexts
// are borrowed for each invocation instead of being hidden in closure captures,
// whose destructors the pinned compiler does not reliably release.
pub interface HookContext {
	configure(mut config LanguageServerConfig, root string)
	prepare(config &LanguageServerConfig, root string, cancel &CancellationToken)
	servers(language string, defined []LanguageServerConfig) []LanguageServerConfig
	apply_edit(edit json2.Any) bool
	shared_workspace() bool
	watch_roots(roots []string)
	candidates(query &CandidateQuery, cancel &CancellationToken) CandidateFiles
	project_excludes() []string
}

struct HookCell {
	context HookContext
}

// Zero or one shared context. A call keeps a snapshot while the manager state
// gate is released, so a callback can re-enter or replace its own registration.
struct HookHandle implements IClone, Drop {
mut:
	cells []arc.Arc[HookCell]
}

fn new_hook_handle(context HookContext) HookHandle {
	return HookHandle{ cells: [arc.new(HookCell{ context: context })] }
}

fn (h &HookHandle) clone() HookHandle {
	if h.cells.len == 0 { return HookHandle{} }
	return HookHandle{ cells: [h.cells[0].clone()] }
}

fn (mut h HookHandle) drop() {
	// Instantiate and release the concrete generic Arc destructor explicitly.
	// The pinned generator otherwise frees this array's storage without dropping
	// its Arc elements when their payload contains an interface.
	for i in 0 .. h.cells.len { h.cells[i].drop() }
	h.cells = []arc.Arc[HookCell]{}
}

fn (h &HookHandle) present() bool { return h.cells.len != 0 }

fn (h &HookHandle) configure(mut config LanguageServerConfig, root string) {
	h.cells[0].get().context.configure(mut config, root)
}

fn (h &HookHandle) prepare(config &LanguageServerConfig, root string, cancel &CancellationToken) {
	h.cells[0].get().context.prepare(config, root, cancel)
}

fn (h &HookHandle) servers(language string, defined []LanguageServerConfig) []LanguageServerConfig {
	return h.cells[0].get().context.servers(language, defined)
}

fn (h &HookHandle) apply_edit(edit json2.Any) bool {
	return h.cells[0].get().context.apply_edit(edit)
}

fn (h &HookHandle) shared_workspace() bool { return h.cells[0].get().context.shared_workspace() }

fn (h &HookHandle) watch_roots(roots []string) { h.cells[0].get().context.watch_roots(roots) }

fn (h &HookHandle) candidates(query &CandidateQuery, cancel &CancellationToken) CandidateFiles {
	return h.cells[0].get().context.candidates(query, cancel)
}

fn (h &HookHandle) project_excludes() []string {
	return h.cells[0].get().context.project_excludes()
}

// These typed entry points connect the imported scope/external-project engines
// to the project's native weak-owner hooks. Those engines retain responsibility
// for scope filtering and transient document IO; an absent project has no files.
pub fn (m &LspManager) candidates(query &CandidateQuery, cancel &CancellationToken) CandidateFiles {
	mut state := <-m.cell.get().state
	mut context := state.hook_context.clone()
	defer { context.drop() }
	m.cell.get().state <- state
	if !context.present() || cancel.is_cancelled() { return CandidateFiles{} }
	return context.candidates(query, cancel)
}

pub fn (m &LspManager) project_excludes() []string {
	mut state := <-m.cell.get().state
	mut context := state.hook_context.clone()
	defer { context.drop() }
	m.cell.get().state <- state
	if !context.present() { return []string{} }
	return context.project_excludes()
}

// set_hook_context transfers the context to the manager. It takes precedence
// over legacy function callbacks until cleared; callers retain data by explicit
// Arc/Weak ownership in their context rather than implicit closure environments.
pub fn (m &LspManager) set_hook_context(context HookContext) {
	mut state := <-m.cell.get().state
	// Keep an explicit owner until the gate is returned: context destructors
	// may upgrade a weak manager and re-enter its state APIs.
	mut previous := state.hook_context.clone()
	state.hook_context = new_hook_handle(context)
	m.cell.get().state <- state
	previous.drop()
	m.file_watch_roots_changed()
}

pub fn (m &LspManager) clear_hook_context() {
	mut state := <-m.cell.get().state
	mut previous := state.hook_context.clone()
	state.hook_context = HookHandle{}
	m.cell.get().state <- state
	previous.drop()
	m.file_watch_roots_changed()
}
