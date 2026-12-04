module main

import agentmemory

fn main() {
	assert agentmemory.normalize_provider_id('hermes-work-acp'.to_owned()) == 'hermes'
	assert agentmemory.entry_id(.claude_workspace, '\\rules\\note.md'.to_owned()) == 'claudeWorkspace::rules/note.md'
	policy := agentmemory.default_memory_policy()
	mode, origin := agentmemory.resolve_global_auto_memory(none, &policy)
	assert mode == .inherit && origin == .none
	println('agentmemory native smoke checks passed')
}
