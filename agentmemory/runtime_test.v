module agentmemory

import os
import time

fn temp_root(label string) string {
	root := os.join_path(os.temp_dir(), 'agentmemory_${label}_${os.getpid()}_${time.now().unix_nano()}')
	os.mkdir_all(root) or { panic(err) }
	return root
}

fn write(path string, content string) {
	os.mkdir_all(os.dir(path)) or { panic(err) }
	os.write_file(path, content) or { panic(err) }
}

fn find_entry(entries &[]AgentMemoryEntry, id string) AgentMemoryEntry {
	for index in 0 .. entries.len { if entries[index].id == id { return entries[index].clone() } }
	panic('missing entry ${id}')
}

fn find_state(states &[]AgentMemoryState, id string) AgentMemoryState {
	for index in 0 .. states.len {
		if states[index].entry.id == id { return states[index].clone() }
	}
	panic('missing state ${id}')
}

fn test_discovers_multi_agent_memories_normalizes_globs_and_deduplicates_imports_and_symlinks() {
	tmp := temp_root('discovery')
	defer { os.rmdir_all(tmp) or {} }
	ws := os.join_path(tmp, 'repo')
	home := os.join_path(tmp, 'home')
	write(os.join_path(ws, 'AGENTS.md'), '# Repo Rules\nAlways run targeted tests first.\n')
	write(os.join_path(ws, 'CLAUDE.md'), '@AGENTS.md\n')
	write(os.join_path(ws, '.claude/rules/api.md'), '---\npaths:\n  - "crates/**/*.rs"\n---\nValidate all RPC arguments.\n')
	write(os.join_path(ws, '.github/instructions/ts.instructions.md'), '---\ndescription: "TypeScript UI standards"\napplyTo: "src/**/*.ts, src/**/*.tsx"\n---\nUse CSS modules.\n')
	write(os.join_path(ws, '.cursor/rules/react.mdc'), '---\ndescription: React conventions\nglobs: src/features/**/*.tsx\nalwaysApply: false\n---\nPrefer named exports.\n')
	write(os.join_path(ws, 'GEMINI.md'), 'Use concise summaries.\n')
	write(os.join_path(ws, 'packages/sub/AGENTS.md'), 'Subpackage build note.\n')
	canonical_ws := canonical(&ws)
	escaped := claude_escape(&canonical_ws)
	claude_mem := os.join_path(home, '.claude/projects', escaped, 'memory')
	mut index_lines := []string{}
	for i in 0 .. 205 { index_lines << '- item ${i}' }
	write(os.join_path(claude_mem, 'MEMORY.md'), index_lines.join('\n'))
	write(os.join_path(claude_mem, 'feedback_tests.md'), '---\ntype: feedback\ndescription: Run targeted vitest first\n---\nAvoid running full suite on single-file edits.\n')
	write(os.join_path(home, '.codex/memories/MEMORY.md'), 'Codex consolidated index\n')
	write(os.join_path(home, '.codex/memories/rollout_summaries/r1.md'), 'Rollout 1 summary\n')
	write(os.join_path(home, '.hermes/profile.yaml'), 'display_name: default\n')
	write(os.join_path(home, '.hermes/memories/MEMORY.md'), 'Hermes agent note\n')
	write(os.join_path(home, '.hermes/memories/USER.md'), 'Hermes user profile\n')
	write(os.join_path(home, '.gemini/GEMINI.md'), '\x1b[31mPrefer dark mode mocks\x1b[0m\n')
	roots := [ws.clone()]
	found := discover_memories(&roots, &home)
	agents := find_entry(&found, 'workspace::AGENTS.md')
	assert AgentMemorySource.claude_workspace in agents.also_in
	assert found.filter(it.id == 'claudeWorkspace::CLAUDE.md').len == 0
	claude_rule := find_entry(&found, 'claudeWorkspace::.claude/rules/api.md')
	assert claude_rule.kind == .rule
	assert claude_rule.paths == ['crates/**/*.rs']
	copilot := find_entry(&found, 'githubWorkspace::.github/instructions/ts.instructions.md')
	assert copilot.paths == ['src/**/*.ts', 'src/**/*.tsx']
	assert copilot.description == 'TypeScript UI standards'
	cursor := find_entry(&found, 'cursorWorkspace::.cursor/rules/react.mdc')
	assert cursor.kind == .rule && cursor.paths == ['src/features/**/*.tsx']
	assert find_entry(&found, 'workspace::packages/sub/AGENTS.md').description == 'Subpackage build note.'
	index := find_entry(&found, 'claudeAuto::MEMORY.md')
	assert !index.valid && index.warnings.any(it.contains("exceeds Claude Code's startup limit"))
	feedback := find_entry(&found, 'claudeAuto::feedback_tests.md')
	assert feedback.category == ?string('feedback') && feedback.writable
	assert find_entry(&found, 'geminiUser::GEMINI.md').description == 'Prefer dark mode mocks'
	assert find_entry(&found, 'codexAuto::MEMORY.md').writable
	assert find_entry(&found, 'hermesAuto::USER.md').category == ?string('profile')
}

fn test_broken_imports_ignore_markdown_code_fences_and_inline_spans() {
	ws := temp_root('imports')
	defer { os.rmdir_all(ws) or {} }
	write(os.join_path(ws, 'docs/real.md'), 'Real doc\n')
	write(os.join_path(ws, 'CLAUDE.md'), 'See @docs/real.md and `@docs/inline-ignored.md`.\n```md\n@docs/fence-ignored.md\n```\nAlso @docs/missing.md\n')
	roots := [ws.clone()]
	found := discover_memories(&roots, none)
	entry := find_entry(&found, 'claudeWorkspace::CLAUDE.md')
	assert entry.warnings == ['Unresolved `@docs/missing.md` import']
}

fn test_policy_resolution_enforces_workspace_trust_and_precedence() {
	tmp := temp_root('policy')
	defer { os.rmdir_all(tmp) or {} }
	ws := os.join_path(tmp, 'ws')
	home := os.join_path(tmp, 'home')
	write(os.join_path(ws, 'AGENTS.md'), 'Workspace instructions\n')
	write(os.join_path(home, '.claude/CLAUDE.md'), 'User memory\n')
	roots := [ws.clone()]
	entries := discover_memories(&roots, &home)
	mut workspace := AgentMemorySettings{ auto_memory: .read_write }
	workspace.entries['claudeUser::CLAUDE.md'] = AgentMemoryEntryPolicy{ mode: .always }
	untrusted := MemoryPolicy{ workspace: workspace.clone(), workspace_trusted: false, workspace_roots: roots.clone() }
	catalog := resolve_catalog(entries.clone(), none, &untrusted, &home)
	ws_state := find_state(&catalog.entries, 'workspace::AGENTS.md')
	assert ws_state.mode == .off && ws_state.origin == .trust
	user_state := find_state(&catalog.entries, 'claudeUser::CLAUDE.md')
	assert user_state.mode == .auto && user_state.origin == .none
	assert catalog.auto_memory == .inherit
	mut trusted := untrusted.clone()
	trusted.workspace_trusted = true
	session := AgentMemoryOverrides{ auto_memory: AutoMemoryMode.read_only, entries: {
		'workspace::AGENTS.md': AgentMemoryMode.off
	} }
	catalog2 := resolve_catalog(entries, &session, &trusted, &home)
	assert catalog2.auto_memory == .read_only && catalog2.auto_memory_origin == .session
	state2 := find_state(&catalog2.entries, 'workspace::AGENTS.md')
	assert state2.mode == .off && state2.origin == .session
}

fn test_stages_per_driver_delivery_for_claude_codex_copilot_and_hermes() {
	tmp := temp_root('delivery')
	defer { os.rmdir_all(tmp) or {} }
	ws := os.join_path(tmp, 'ws')
	home := os.join_path(tmp, 'home')
	farm := os.join_path(tmp, 'farm')
	write(os.join_path(ws, 'AGENTS.md'), 'Shared workspace rule\n')
	write(os.join_path(ws, 'CLAUDE.md'), 'Claude-specific rule\n')
	write(os.join_path(ws, 'CLAUDE.local.md'), 'Noisy local note\n')
	write(os.join_path(ws, '.github/instructions/ipc.instructions.md'), '---\napplyTo: "crates/**/*.rs"\n---\nUse async IPC for disk ops.\n')
	write(os.join_path(home, '.gemini/GEMINI.md'), 'Keep PRs focused.\n')
	write(os.join_path(home, '.hermes/profile.yaml'), 'display_name: default\n')
	roots := [ws.clone()]
	entries := discover_memories(&roots, &home)
	session := AgentMemoryOverrides{
		auto_memory: AutoMemoryMode.read_only
		entries:     {
			'claudeWorkspace::CLAUDE.local.md':                          AgentMemoryMode.off
			'githubWorkspace::.github/instructions/ipc.instructions.md': AgentMemoryMode.always
			'geminiUser::GEMINI.md':                                     AgentMemoryMode.always
		}
	}
	policy := MemoryPolicy{ workspace_roots: roots.clone() }
	catalog := resolve_catalog(entries, &session, &policy, &home)
	claude := stage(&farm, 'claude'.to_owned(), &catalog.entries, .read_only, &ws, &home) or { panic(err) }
	assert claude.claude_auto_memory == ?bool(false)
	assert claude.claude_instruction_files == ?string('claude-md-and-agents-md')
	assert claude.claude_md_excludes.any(it.ends_with('CLAUDE.local.md'))
	assert claude.claude_add_dir != none && claude.claude_additional_dirs_claude_md
	assert os.read_file(os.join_path(farm, '.claude/rules/githubworkspace-github-instructions-ipc-instructions-md.md')) or { panic(err) } == 'Use async IPC for disk ops.\n'
	assert os.is_file(os.join_path(farm, '.claude/rules/geminiuser-gemini-md.md'))
	codex := stage(&farm, 'codex'.to_owned(), &catalog.entries, .read_only, &ws, &home) or { panic(err) }
	assert codex.codex_use_memories == ?bool(true) && codex.codex_generate_memories == ?bool(false)
	codex_text := codex.codex_developer_instructions or { panic('missing codex text') }
	assert codex_text.contains('Keep PRs focused.')
	copilot := stage(&farm, 'copilot'.to_owned(), &catalog.entries, .read_only, &ws, &home) or { panic(err) }
	assert copilot.copilot_enable_memory == ?bool(true) && copilot.copilot_exclude_store_memory
	copilot_text := copilot.copilot_system_message or { panic('missing copilot text') }
	assert copilot_text.contains('Keep PRs focused.') && !copilot_text.contains('Use async IPC')
	stage(&farm, 'hermes'.to_owned(), &catalog.entries, .off, &ws, &home) or { panic(err) }
	assert read_hermes_config_memory_mode(os.join_path(home, '.hermes')) == ?AutoMemoryMode(.off)
}

fn test_create_promote_delete_and_reset_roundtrip() {
	tmp := temp_root('operations')
	defer { os.rmdir_all(tmp) or {} }
	ws := os.join_path(tmp, 'ws')
	home := os.join_path(tmp, 'home')
	os.mkdir_all(ws) or { panic(err) }
	bad := CreateAgentMemoryInput{ scope: .workspace, target: .claude_rule, name: '../evil', content: 'bad' }
	if _ := create_memory(&bad, &ws, &home) {
		assert false
	}
	canonical_ws := canonical(&ws)
	escaped := claude_escape(&canonical_ws)
	note := os.join_path(home, '.claude/projects', escaped, 'memory/feedback_lint.md')
	write(note.clone(), '---\ntype: feedback\n---\nRun `pnpm lint` before pushing.\n')
	roots := [ws.clone()]
	found := discover_memories(&roots, &home)
	input := PromoteAgentMemoryInput{ source_id: 'claudeAuto::feedback_lint.md', heading: 'Verification', remove_source: true }
	promoted := promote_memory(&input, &found, &ws) or { panic(err) }
	assert promoted == os.join_path(ws, 'AGENTS.md')
	assert !os.exists(note)
	agents := os.read_file(promoted) or { panic(err) }
	assert agents.contains('## Verification\n\nRun `pnpm lint` before pushing.')
	found2 := discover_memories(&roots, &home)
	if _ := delete_memory('workspace::AGENTS.md'.to_owned(), &found2) {
		assert false
	}
	write(os.join_path(home, '.codex/memories/MEMORY.md'), 'stale\n')
	assert reset_provider_memory('codex'.to_owned(), &roots, &home) or { panic(err) } == 1
	assert !os.exists(os.join_path(home, '.codex/memories/MEMORY.md'))
}

fn test_sorted_multi_root_discovery_preserves_source_order_depth_and_symlink_identity() {
	tmp := temp_root('identity')
	defer { os.rmdir_all(tmp) or {} }
	a := os.join_path(tmp, 'a')
	b := os.join_path(tmp, 'b')
	write(os.join_path(a, 'AGENTS.md'), 'a\n')
	write(os.join_path(b, 'AGENTS.md'), 'b\n')
	write(os.join_path(a, 'CLAUDE.md'), '@./AGENTS.md\n')
	write(os.join_path(a, 'packages/z/AGENTS.md'), 'z\n')
	write(os.join_path(a, 'packages/a/AGENTS.md'), 'nested a\n')
	write(os.join_path(a, 'packages/deep/beyond/AGENTS.md'), 'excluded\n')
	write(os.join_path(a, 'node_modules/no/AGENTS.md'), 'excluded\n')
	write(os.join_path(a, '.hidden/AGENTS.md'), 'excluded\n')
	mut roots := [a.clone(), b.clone(), a.clone()]
	$if !windows {
		alias := os.join_path(tmp, 'alias')
		os.symlink(a, alias) or { panic(err) }
		roots << alias
		os.symlink(os.join_path(a, 'AGENTS.md'), os.join_path(a, 'GEMINI.md')) or { panic(err) }
		os.symlink(os.join_path(a, 'packages/a'), os.join_path(a, 'linked')) or { panic(err) }
	}
	found := discover_memories(&roots, none)
	ids := found.map(it.id)
	assert ids == ['workspace::a/AGENTS.md', 'workspace::b/AGENTS.md', 'workspace::packages/a/AGENTS.md',
		'workspace::packages/z/AGENTS.md']
	assert found[0].also_in[0] == .claude_workspace
	$if !windows {
		assert found[0].also_in == [AgentMemorySource.claude_workspace, .gemini_workspace]
	}
	assert found[0].path == canonical(os.join_path(a, 'AGENTS.md'))
}

fn test_frontmatter_unicode_and_line_boundaries() {
	text := '\ufeff---\r\nName: \x1b[31mNamed\x1b[0m\r\ndescription: >\r\n  first\r\n  second\r\npaths:\r\n- "src/**"\r\n- tests/**\r\n---\r\n# Body\r\n'
	meta := parse_frontmatter(&text)
	assert meta.get('name'.to_owned()) == ?string('\x1b[31mNamed\x1b[0m')
	assert meta.description(&text) == 'first second'
	assert parse_globs(&meta) == ['src/**', 'tests/**']
	assert meta.body_text(&text) == '# Body\r\n'
	assert count_lines(''.to_owned()) == 0
	assert count_lines('a\n'.to_owned()) == 1
	assert count_lines('a\n\n'.to_owned()) == 2
	assert rust_lines('a\rb\r'.to_owned()) == ['a\rb\r']
	assert estimate_tokens('é中🙂xZ'.to_owned()) == 2
	assert trim('\u00a0\u2009abc\u3000'.to_owned()) == 'abc'
	assert truncate(('é'.repeat(201))) == 'é'.repeat(200) + '…'
	bad := '\ufeff---\nname: ignored\nno closer'
	broken := parse_frontmatter(&bad)
	assert broken.body == 3 && broken.get('name'.to_owned()) == none
	assert broken.body_text(&bad) == '---\nname: ignored\nno closer'
	fallback := '<!-- comment -->\n\n## ** Title\n'
	fallback_meta := parse_frontmatter(&fallback)
	assert fallback_meta.description(&fallback) == '** Title'
}

fn test_provider_policy_precedence_filters_and_independent_snapshots() {
	entry := AgentMemoryEntry{ id: 'claudeUser::CLAUDE.md', source: .claude_user, paths: ['source/**'], valid: true }
	mut policy := MemoryPolicy{ workspace_trusted: false }
	policy.user.entries['CLAUDEUSER::CLAUDE.MD'] = AgentMemoryEntryPolicy{ mode: .always, agents: ['codex'] }
	policy.workspace.entries[entry.id.clone()] = AgentMemoryEntryPolicy{ mode: .off, agents: []string{} }
	policy.user.auto_memory = .read_only
	policy.user.providers['claude'] = AgentProviderMemoryPolicy{ auto_memory: .read_write }
	policy.workspace.providers['claude'] = AgentProviderMemoryPolicy{ auto_memory: .read_write }
	entries := [entry.clone()]
	resolved := resolve_entries(entries.clone(), none, &policy)
	assert resolved[0].mode == .off && resolved[0].origin == .workspace && resolved[0].agents == ['codex']
	mode, origin := resolve_provider_auto_memory('claude-acp'.to_owned(), none, &policy)
	assert mode == .read_write && origin == .user
	policy.workspace.providers['claude'] = AgentProviderMemoryPolicy{ auto_memory: .off }
	mode2, origin2 := resolve_provider_auto_memory('claude-acp'.to_owned(), none, &policy)
	assert mode2 == .off && origin2 == .workspace
	session := AgentMemoryOverrides{ auto_memory: AutoMemoryMode.inherit, entries: {
		entry.id.clone(): AgentMemoryMode.auto
	} }
	mode3, origin3 := resolve_provider_auto_memory('claude'.to_owned(), &session, &policy)
	assert mode3 == .inherit && origin3 == .session
	resolved2 := resolve_entries(entries.clone(), &session, &policy)
	assert resolved2[0].mode == .auto && resolved2[0].origin == .session && resolved2[0].agents == ['codex']
	mut copied := resolved2.clone()
	copied[0].entry.paths << 'changed/**'
	copied[0].agents << 'hermes'
	assert resolved2[0].entry.paths == ['source/**'] && entries[0].paths == ['source/**']
	assert resolved2[0].agents == ['codex']
	filters := [' hermes-team-acp ', 'CODEX']
	assert matches_agent_filter(&filters, 'hermes-other'.to_owned())
	assert matches_agent_filter(&filters, 'codex-acp'.to_owned())
	assert !matches_agent_filter(&filters, 'claude'.to_owned())
	for _ in 0 .. 12 {
		check := lookup_entry_policy(&policy.user.entries, &entry.id) or { panic('missing') }
		assert check.agents == ['codex']
	}
}

fn test_staging_cap_readonly_scope_cleanups_and_disabled_native_instructions() {
	tmp := temp_root('stage_cap')
	defer { os.rmdir_all(tmp) or {} }
	farm := os.join_path(tmp, 'farm')
	index_path := os.join_path(tmp, 'MEMORY.md')
	write(index_path.clone(), '---\npaths:\n  - "src/**"\n---\nRead only note\n')
	note := AgentMemoryEntry{ id: 'claudeAuto::MEMORY.md', source: .claude_auto, path: index_path.clone(), title: 'index', paths: ['src/**'] }
	states := [AgentMemoryState{ entry: note.clone() }]
	out := stage(&farm, 'claude'.to_owned(), &states, .read_only, &tmp, none) or { panic(err) }
	assert out.claude_auto_memory == ?bool(false)
	rule_path := os.join_path(farm, '.claude/rules/claudeauto-memory-md.md')
	rule := os.read_file(rule_path) or { panic(err) }
	assert rule == '---\npaths:\n  - "src/**"\n---\n\nRead only note\n'
	stage(&farm, 'unknown'.to_owned(), &states, .inherit, &tmp, none) or { panic(err) }
	assert !os.exists(os.join_path(farm, '.claude/rules'))
	big := os.join_path(tmp, 'big.md')
	small := os.join_path(tmp, 'small.md')
	write(big.clone(), 'é'.repeat(17000))
	write(small.clone(), 'small')
	bounded := [
		AgentMemoryState{ mode: .always, entry: AgentMemoryEntry{ title: 'big', source: .gemini_user, path: big.clone() } },
		AgentMemoryState{ mode: .always, entry: AgentMemoryEntry{ title: 'small', source: .gemini_user, path: small.clone() } },
	]
	limited := stage(&farm, 'codex'.to_owned(), &bounded, .off, &tmp, none) or { panic(err) }
	assert limited.codex_use_memories == ?bool(false) && limited.codex_generate_memories == ?bool(false)
	assert limited.codex_developer_instructions == none
	disabled := [AgentMemoryState{ mode: .off, entry: AgentMemoryEntry{ source: .workspace, path: small.clone() } }]
	copilot := stage(&farm, 'copilot'.to_owned(), &disabled, .off, &tmp, none) or { panic(err) }
	assert copilot.copilot_disable_custom_instructions && copilot.copilot_enable_memory == ?bool(false)
}

fn test_create_targets_yaml_preservation_and_utf8_rejection() {
	tmp := temp_root('create_formats')
	defer { os.rmdir_all(tmp) or {} }
	ws := os.join_path(tmp, 'workspace')
	home := os.join_path(tmp, 'home')
	claude := CreateAgentMemoryInput{ scope: .workspace, target: .claude_rule, name: 'api.md', description: ' API "rules" ', paths: [
		' src/** ',
		'',
	], content: ' Check inputs. ' }
	claude_path := create_memory(&claude, &ws, &home) or { panic(err) }
	assert claude_path == os.join_path(ws, '.claude/rules/api.md')
	assert os.read_file(claude_path) or { panic(err) } == '---\ndescription: "API \\"rules\\""\npaths:\n  - "src/**"\n---\n\nCheck inputs.\n'
	copilot := CreateAgentMemoryInput{ scope: .user, target: .copilot_instruction, name: 'general.instructions.md', content: 'User instructions' }
	copilot_path := create_memory(&copilot, &ws, &home) or { panic(err) }
	assert os.read_file(copilot_path) or { panic(err) } == '---\napplyTo: "**"\n---\n\nUser instructions\n'
	cursor := CreateAgentMemoryInput{ scope: .workspace, target: .cursor_rule, name: 'all.mdc', content: 'Apply always' }
	cursor_path := create_memory(&cursor, &ws, &home) or { panic(err) }
	cursor_text := os.read_file(cursor_path) or { panic(err) }
	assert cursor_text == '---\nalwaysApply: true\n---\n\nApply always\n'
	input := CreateAgentMemoryInput{ scope: .user, target: .agents_md, name: '../ignored-for-agents', content: 'Append me' }
	first := create_memory(&input, &ws, &home) or { panic(err) }
	create_memory(&input, &ws, &home) or { panic(err) }
	assert os.read_file(first) or { panic(err) } == 'Append me\n\nAppend me\n'
	cfg := 'model: keep\n# top\nmemory:\n  memory_enabled: true # old\n  custom: unchanged\nnetwork:\n  timeout: 5\n'
	patched := upsert_hermes_memory_block(&cfg, false)
	assert patched == 'model: keep\n# top\nmemory:\n  memory_enabled: false\n  custom: unchanged\n  user_profile_enabled: false\nnetwork:\n  timeout: 5\n'
	profile := os.join_path(home, '.hermes')
	write(os.join_path(profile, 'config.yaml'), cfg.clone())
	write_hermes_config_memory_mode(&profile, .read_only) or { panic(err) }
	assert read_hermes_config_memory_mode(&profile) == ?AutoMemoryMode(.read_write)
	bad := os.join_path(ws, 'AGENTS.md')
	os.write_file_array(bad, [u8(0xff), 0xfe]) or { panic(err) }
	assert parse_entry(&bad, 'AGENTS.md'.to_owned(), .workspace, none, false, none) == none
}

fn test_delivery_wire_defaults_omissions_and_type_errors() {
	default := Delivery{}
	assert default.to_json() == '{"autoMemory":"inherit"}'
	decoded := delivery_from_json('{"unknown":1}'.to_owned()) or { panic(err) }
	assert decoded.to_json() == default.to_json()
	input := Delivery{ auto_memory: .read_only, claude_auto_memory: false, claude_md_excludes: [
		'a\\b.md',
		'é.md',
	], claude_instruction_files: '', claude_add_dir: '/farm', claude_additional_dirs_claude_md: true, codex_use_memories: true, codex_generate_memories: false, codex_developer_instructions: 'line\n"quoted"', copilot_exclude_store_memory: true, copilot_enable_memory: false, copilot_disable_custom_instructions: true, copilot_system_message: 'rules' }
	wire := input.to_json()
	roundtrip := delivery_from_json(&wire) or { panic(err) }
	assert roundtrip.to_json() == wire
	assert input.codex_developer_instructions == ?string('line\n"quoted"')
	for text in ['[]', '{"autoMemory":null}', '{"autoMemory":"bad"}', '{"claudeAutoMemory":1}',
		'{"claudeMdExcludes":null}', '{"claudeMdExcludes":[1]}',
		'{"copilotDisableCustomInstructions":null}'] {
		if _ := delivery_from_json(&text) {
			assert false, text
		}
	}
}

fn test_unlink_refuses_directories_and_parent_file_errors_and_stage_does_not_follow_root_link() {
	tmp := temp_root('unlink')
	defer { os.rmdir_all(tmp) or {} }
	missing := os.join_path(tmp, 'missing.md')
	missing_entries := [AgentMemoryEntry{ id: 'missing', path: missing.clone(), writable: true }]
	delete_memory('missing'.to_owned(), &missing_entries) or { panic(err) }
	parent := os.join_path(tmp, 'parent')
	write(parent.clone(), 'file')
	bad_entries := [AgentMemoryEntry{ id: 'bad', path: os.join_path(parent, 'child.md'), writable: true }]
	if _ := delete_memory('bad'.to_owned(), &bad_entries) {
		assert false
	}
	dir := os.join_path(tmp, 'directory.md')
	os.mkdir_all(dir) or { panic(err) }
	dir_entries := [AgentMemoryEntry{ id: 'dir', path: dir.clone(), writable: true }]
	if _ := delete_memory('dir'.to_owned(), &dir_entries) {
		assert false
	}
	assert os.is_dir(dir)
	assert rel_from('/tmp/./ws//'.to_owned(), '/tmp/ws/./rule.md'.to_owned()) == 'rule.md'
	$if !windows {
		farm := os.join_path(tmp, 'farm')
		target := os.join_path(tmp, 'target')
		write(os.join_path(target, 'keep.md'), 'retained')
		os.mkdir_all(os.join_path(farm, '.claude')) or { panic(err) }
		os.symlink(target, os.join_path(farm, '.claude/rules')) or { panic(err) }
		empty := []AgentMemoryState{}
		stage(&farm, 'unknown'.to_owned(), &empty, .inherit, &tmp, none) or { panic(err) }
		assert os.read_file(os.join_path(target, 'keep.md')) or { panic(err) } == 'retained'
		assert !os.is_link(os.join_path(farm, '.claude/rules'))
	}
}

fn test_windows_canonical_rules_preserve_verbatim_special_names() {
	assert simplify_windows_canonical('\\\\?\\C:\\repo\\AGENTS.md'.to_owned()) == 'C:\\repo\\AGENTS.md'
	assert simplify_windows_canonical('\\\\?\\UNC\\server\\share\\AGENTS.md'.to_owned()) == '\\\\?\\UNC\\server\\share\\AGENTS.md'
	assert simplify_windows_canonical('\\\\?\\C:\\repo\\NUL.txt'.to_owned()) == '\\\\?\\C:\\repo\\NUL.txt'
	assert simplify_windows_canonical('\\\\?\\C:\\repo\\trailing.\\AGENTS.md'.to_owned()) == '\\\\?\\C:\\repo\\trailing.\\AGENTS.md'
	assert file_name('/tmp/workspace/.'.to_owned()) == ?string('workspace')
	assert file_name('/'.to_owned()) == none
	assert file_name('.'.to_owned()) == none
}
