// vtest vflags: -ownership -no-skip-unused
module lspmanager

import sync.arc
import x.json2

struct TrackedHookContext implements Drop {
	calls              chan string
	clear_on_configure bool
	reenter_on_drop    bool
mut:
	marker  arc.Arc[int]
	manager []arc.Weak[ManagerCell]
}

fn (mut c TrackedHookContext) drop() {
	if c.reenter_on_drop && c.manager.len > 0 {
		if strong := c.manager[0].upgrade() {
			mut manager := LspManager{ cell: strong }
			assert manager.all_servers().len == 0
			c.calls <- 'drop'
			manager.drop()
		}
	}
	c.marker.drop()
	c.manager = []arc.Weak[ManagerCell]{}
}

fn (c &TrackedHookContext) configure(mut config LanguageServerConfig, _ string) {
	c.calls <- 'configure'
	assert *c.marker.get() == 31
	if c.clear_on_configure {
		strong := c.manager[0].upgrade() or { panic('manager disappeared during callback') }
		mut manager := LspManager{ cell: strong }
		manager.clear_hook_context()
		assert *c.marker.get() == 31
		assert c.marker.strong_count() == 2
		manager.drop()
	}
	config.display_name = 'Configured by owned context'
}

fn (c &TrackedHookContext) prepare(_ &LanguageServerConfig, _ string, cancel &CancellationToken) {
	assert !cancel.is_cancelled()
	c.calls <- 'prepare'
}

fn (c &TrackedHookContext) servers(_ string, defined []LanguageServerConfig) []LanguageServerConfig {
	c.calls <- 'servers'
	mut result := defined.clone()
	result << LanguageServerConfig{ name: 'context-server', command: 'context-server' }
	return result
}

fn (c &TrackedHookContext) apply_edit(edit json2.Any) bool {
	c.calls <- 'edit'
	return j_has(&edit, 'files')
}

fn (c &TrackedHookContext) shared_workspace() bool {
	c.calls <- 'shared'
	return true
}

fn (c &TrackedHookContext) watch_roots(_ []string) { c.calls <- 'watch' }

fn (c &TrackedHookContext) candidates(query &CandidateQuery, cancel &CancellationToken) CandidateFiles {
	assert !cancel.is_cancelled()
	c.calls <- 'candidates'
	return CandidateFiles{ files: [query.root + '/candidate.v'], limit_hit: query.limit == 1 }
}

fn (c &TrackedHookContext) project_excludes() []string {
	c.calls <- 'excludes'
	return ['build/**']
}

fn test_owned_hook_context_dispatch_snapshots_replacement_and_final_release() {
	owner := arc.new(31)
	replacement := arc.new(31)
	calls := chan string{cap: 64}
	mut manager := new('/workspace'.to_owned(), []LanguageDefinition{})
	manager.set_hook_context(TrackedHookContext{
		marker:          owner.clone()
		calls:           calls
		reenter_on_drop: true
		manager:         [manager.cell.downgrade()]
	})
	assert owner.strong_count() == 2
	config := LanguageServerConfig{ name: 'gopls', command: 'gopls' }
	server := Server{ config: config.clone(), root: '/workspace' }
	configured := manager.configured(&server)
	assert configured.display_name == ?string('Configured by owned context')
	selected := manager.language_servers('go')
	assert selected.len == 1 && selected[0].name == 'context-server'
	assert manager.apply_edit(1, obj({
		'files': arr([]json2.Any{})
	}))
	shared_workspace, roots := manager.desired_jdtls_workspace()
	assert shared_workspace && roots == ['/workspace']
	manager.file_watch_roots_changed()
	cancel := new_cancellation_token()
	candidates := manager.candidates(&CandidateQuery{ root: '/workspace', word: 'owner', limit: 1 }, &cancel)
	assert candidates.files == ['/workspace/candidate.v'] && candidates.limit_hit
	assert manager.project_excludes() == ['build/**']
	assert owner.strong_count() == 2
	mut state := <-manager.cell.get().state
	mut snapshot := state.hook_context.clone()
	manager.cell.get().state <- state
	manager.clear_hook_context()
	assert owner.strong_count() == 2
	assert manager.candidates(&CandidateQuery{}, &cancel).files.len == 0
	assert manager.project_excludes().len == 0
	snapshot.prepare(&config, '/workspace', &cancel)
	snapshot.drop()
	assert owner.strong_count() == 1
	manager.set_hook_context(TrackedHookContext{
		marker:          owner.clone()
		calls:           calls
		reenter_on_drop: true
		manager:         [manager.cell.downgrade()]
	})
	manager.set_hook_context(TrackedHookContext{ marker: replacement.clone(), calls: calls })
	assert owner.strong_count() == 1
	assert replacement.strong_count() == 2
	manager.drop()
	assert replacement.strong_count() == 1
	mut observed := []string{}
	for calls.len > 0 { observed << <-calls }
	for name in ['watch', 'configure', 'servers', 'edit', 'shared', 'prepare', 'candidates', 'excludes',
		'drop'] {
		assert name in observed
	}
}

fn test_owned_hook_context_can_clear_itself_without_deadlock_or_early_release() {
	owner := arc.new(31)
	calls := chan string{cap: 8}
	mut manager := new('/workspace'.to_owned(), []LanguageDefinition{})
	manager.set_hook_context(TrackedHookContext{
		marker:             owner.clone()
		calls:              calls
		clear_on_configure: true
		manager:            [manager.cell.downgrade()]
	})
	configured := manager.configured(&Server{
		config: LanguageServerConfig{ name: 'gopls', command: 'gopls' }
		root:   '/workspace'
	})
	assert configured.display_name == ?string('Configured by owned context')
	assert owner.strong_count() == 1
	manager.drop()
}
