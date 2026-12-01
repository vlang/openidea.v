module agentmanager

import os
import rand
import x.json2

fn skill_test_root() !string {
	root := os.join_path(os.temp_dir(), 'openidea-skills-test-' + rand.uuid_v4())
	os.mkdir_all(root.clone())!
	return os.real_path(root)
}

fn skill_test_write(root &string, relative string, text string) ! {
	path := os.join_path(*root, relative)
	os.mkdir_all(os.dir(path.clone()))!
	os.write_file(path, text)!
}

fn skill_test_names(commands &[]AgentCommand) []string {
	return commands.map(it.name.clone())
}

fn skill_test_command(name string, description string) AgentCommand {
	return AgentCommand{ name: name, description: description, source: .command }
}

fn skill_test_find(skills &[]AgentSkill, name string) !AgentSkill {
	for skill in skills {
		if skill.name == name {
			return skill.clone()
		}
	}
	return error('missing skill ${name}')
}

fn skill_test_fixture(name string, source AgentSkillSource, root &string) AgentSkill {
	return AgentSkill{ name: name.clone(), description: '${name} does things', path: os.join_path(*root, name), source: source, valid: true }
}

fn skill_test_policy(mode AgentSkillMode) AgentSkillPolicy {
	return AgentSkillPolicy{ mode: mode }
}

fn skill_test_listed(dir string) ![]string {
	entries := os.ls(dir)!
	return entries.sorted()
}

fn test_project_and_user_skills_and_commands() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'work', 'idea')
	skill_test_write(&repo, '.claude/skills/triage/SKILL.md', '---\nname: triage\ndescription: One pass over open issues and PRs\n---\n# Triage\n')!
	skill_test_write(&repo, '.claude/skills/issue-fix/SKILL.md', '---\nname: issue-fix\ndescription: "Fix an issue"\n---\n')!
	skill_test_write(&repo, '.claude/skills/verify/SKILL.md', '---\ndescription: >\n  Build and\n  drive the app\n---\n')!
	skill_test_write(&repo, '.claude/skills/hidden/SKILL.md', '---\nname: hidden\nuser-invocable: false\n---\n')!
	skill_test_write(&repo, '.claude/skills/no-skill-file/README.md', 'nothing')!
	skill_test_write(&repo, '.claude/commands/review.md', '---\nargument-hint: <pr>\n---\nReview a pull request\n')!
	skill_test_write(&repo, '.claude/commands/git/commit.md', '# Commit the staged changes\n')!
	skill_test_write(&root, 'work/.claude/commands/parent.md', '---\ndescription: from above\n---\n')!
	skill_test_write(&root, '.claude/skills/triage/SKILL.md', '---\nname: triage\ndescription: user triage\n---\n')!
	skill_test_write(&root, '.claude/skills/lint/SKILL.md', '---\nname: lint\ndescription: user lint\n---\n')!
	skill_test_write(&root, '.claude/commands/brooks-review.md', '---\ndescription: Review\n---\n')!
	found := discover_claude_skills(repo, root.clone())
	assert skill_test_names(&found) == ['issue-fix', 'triage', 'verify', 'git:commit', 'review',
		'parent', 'lint', 'brooks-review']
	assert found.map(it.source) == [AgentCommandSource.skill, .skill, .skill, .command, .command,
		.command, .skill, .command]
	assert found[0].description == 'Fix an issue'
	assert found[1].description == 'One pass over open issues and PRs'
	assert found[2].description == 'Build and drive the app'
	assert found[3].description == 'Commit the staged changes'
	assert found[4].description == 'Review a pull request'
	assert found[4].hint == ?string('<pr>')
}

fn test_hermes_skills_flat_and_in_categories() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	assert hermes_skills(&root).len == 0
	for path in ['skills/plan', 'skills/dev/review', 'skills/dev/plan'] {
		skill_test_write(&root, path + '/SKILL.md', '---\ndescription: d\n---\n')!
	}
	os.mkdir_all(os.join_path(root, 'skills', 'empty'))!
	found := hermes_skills(&root)
	assert skill_test_names(&found) == ['plan', 'review']
	assert found.all(it.source == .skill)
}

fn test_nothing_without_claude_dirs() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	home := os.join_path(root, 'home')
	repo := os.join_path(home, 'plain')
	os.mkdir_all(repo.clone())!
	assert discover_claude_skills(repo, home).len == 0
}

fn test_walking_up_stops_at_home() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	skill_test_write(&root, '.claude/commands/outside.md', 'x\n')!
	skill_test_write(&root, 'home/.claude/commands/mine.md', 'x\n')!
	home := os.join_path(root, 'home')
	repo := os.join_path(home, 'src', 'app')
	os.mkdir_all(repo.clone())!
	found := discover_claude_skills(repo, home)
	assert skill_test_names(&found) == ['mine']
}

fn test_the_agents_entries_win() {
	disk := AgentCommand{ name: 'triage', description: 'from disk', source: .skill }
	merged := merge_skill_commands([skill_test_command('triage', 'from the agent'),
		skill_test_command('compact', 'Compact')], [disk, skill_test_command('verify', 'Verify')])
	assert skill_test_names(&merged) == ['triage', 'compact', 'verify']
	assert merged[0].description == 'from the agent'
	assert merged[0].source == .skill
}

fn test_frontmatter_edge_cases() {
	plain := 'no fence\n'
	open := '---\nname: x\nunterminated\n'
	windows_text := "\ufeff---\r\nname: 'quoted'\r\n---\r\nbody\r\n"
	assert parse_skill_frontmatter(&plain).fields.len == 0
	assert parse_skill_frontmatter(&open).get('name') == none
	meta := parse_skill_frontmatter(&windows_text)
	assert meta.get('name') == ?string('quoted')
	assert meta.command('quoted', &windows_text, .skill).description == 'body'
	wide := 'é'.repeat(max_skill_menu_description + 5)
	assert truncate_skill_text(&wide).runes().len == max_skill_menu_description + 1
}

fn test_hub_discovery_scans_every_root_and_collapses_symlinks() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	home := os.join_path(root, 'home')
	repo := os.join_path(root, 'work', 'app')
	skill_test_write(&repo, '.agents/skills/dep/SKILL.md', '---\nname: dep\ndescription: From the standard root\n---\n')!
	skill_test_write(&repo, '.openidea/skills/local/SKILL.md', '---\nname: local\ndescription: OpenIDEA\n---\n')!
	skill_test_write(&repo, '.claude/skills/claudey/SKILL.md', '---\nname: claudey\ndescription: Claude\n---\n')!
	skill_test_write(&repo, '.github/skills/gh/SKILL.md', '---\nname: gh\ndescription: Copilot\n---\n')!
	skill_test_write(&home, '.agents/skills/shared/SKILL.md', '---\nname: shared\ndescription: From npx skills add\n---\n')!
	skill_test_write(&home, '.codex/skills/codexy/SKILL.md', '---\nname: codexy\ndescription: Codex\n---\n')!
	skill_test_write(&home, '.cursor/skills/cursory/SKILL.md', '---\nname: cursory\ndescription: Cursor\n---\n')!
	skill_test_write(&repo, '.agents/skills/.stash/SKILL.md', '---\nname: hidden\ndescription: hidden\n---\n')!
	skill_test_write(&repo, '.agents/skills/loose.txt', 'not a folder')!
	skill_test_write(&home, '.cursor/skills/local/SKILL.md', '---\nname: local\ndescription: from cursor\n---\n')!
	$if !windows {
		os.mkdir_all(os.join_path(home, '.claude', 'skills'))!
		os.symlink(os.join_path(repo, '.agents', 'skills', 'dep'), os.join_path(home, '.claude', 'skills', 'dep'))!
	}
	found := discover_skills(&repo, home.clone())
	assert found.map(it.name.clone()) == ['dep', 'local', 'claudey', 'gh', 'shared', 'codexy',
		'cursory']
	assert found.map(it.source) == [AgentSkillSource.workspace, .workspace, .claude_workspace,
		.github_workspace, .user, .codex_user, .cursor_user]
	assert found.all(it.valid)
	$if !windows {
		assert found[0].also_in == [AgentSkillSource.claude_user]
	}
}

fn test_hub_discovery_validates_and_reports() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	skill_test_write(&root, '.agents/skills/bad-name/SKILL.md', '---\nname: Bad_Name\ndescription: x\n---\n')!
	skill_test_write(&root, '.agents/skills/no-desc/SKILL.md', '---\nname: no-desc\n---\n')!
	wide := 'x'.repeat(max_skill_description + 1)
	skill_test_write(&root, '.agents/skills/verbose/SKILL.md', '---\nname: verbose\ndescription: ${wide}\n---\n')!
	found := discover_skills(&root, none)
	bad := skill_test_find(&found, 'Bad_Name')!
	absent := skill_test_find(&found, 'no-desc')!
	verbose := skill_test_find(&found, 'verbose')!
	assert !bad.valid && bad.warnings.len > 0
	assert !absent.valid && absent.warnings.len == 1
	assert !verbose.valid
}

fn test_hub_resolution_precedence_and_trust() {
	root := '/r'
	ws := skill_test_fixture('tdd', .workspace, &root)
	user := skill_test_fixture('lint', .user, &root)
	claude := skill_test_fixture('claudey', .claude_workspace, &root)
	session := {
		'TDD': AgentSkillMode.off
	}
	workspace := {
		'tdd':  skill_test_policy(.slash_only)
		'lint': skill_test_policy(.off)
	}
	user_policies := {
		'lint':    skill_test_policy(.slash_only)
		'claudey': skill_test_policy(.auto)
	}
	blank := map[string]AgentSkillPolicy{}
	trusted := resolve_skills([ws.clone(), user.clone()], &session, &workspace, &user_policies, true)
	assert trusted[0].mode == .off && trusted[0].origin == .session
	assert trusted[1].mode == .off && trusted[1].origin == .workspace
	fallback := resolve_skills([user.clone()], &session, &blank, &user_policies, true)
	assert fallback[0].mode == .slash_only && fallback[0].origin == .user
	untrusted := resolve_skills([ws, user, claude], &session, &workspace, &user_policies, false)
	assert untrusted.map(it.mode) == [AgentSkillMode.off, .off, .off]
	assert untrusted.map(it.origin) == [AgentSkillOrigin.trust, .workspace, .trust]
}

fn test_hub_staging_hands_each_cli_its_own_tree() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	home := os.join_path(root, 'home')
	repo := os.join_path(root, 'app')
	store := os.join_path(root, 'store')
	wd := os.join_path(repo, '.agents', 'skills')
	gh := os.join_path(repo, '.github', 'skills')
	user := os.join_path(home, '.agents', 'skills')
	cdx := os.join_path(home, '.codex', 'skills')
	ide := os.join_path(repo, '.openidea', 'skills')
	plugin := os.join_path(home, '.copilot', 'installed-plugins', '_direct', 'azure', 'skills')
	entries := [skill_test_fixture('tdd', .workspace, &wd),
		skill_test_fixture('gh', .github_workspace, &gh), skill_test_fixture('lint', .user, &user),
		skill_test_fixture('codexy', .codex_user, &cdx), skill_test_fixture('muted', .user, &user),
		skill_test_fixture('off', .workspace, &wd), skill_test_fixture('ideonly', .workspace, &ide),
		skill_test_fixture('azure-ai', .copilot_user, &plugin)]
	for skill in entries {
		os.mkdir_all(skill.path.clone())!
	}
	no_overrides := map[string]AgentSkillMode{}
	workspace := {
		'muted': skill_test_policy(.slash_only)
	}
	user_policies := {
		'off': skill_test_policy(.off)
	}
	states := resolve_skills(entries.clone(), &no_overrides, &workspace, &user_policies, true)
	farm := session_skills_farm(store.clone(), 'task-1')
	claude_tree := os.join_path(farm, '.claude', 'skills')
	copilot_tree := os.join_path(farm, 'copilot')
	claude := stage_skills(farm.clone(), 'claude', states.clone(), repo.clone(), home.clone())!
	assert claude.claude_add_dir == ?string(farm.clone())
	assert skill_test_listed(claude_tree.clone())! == ['azure-ai', 'codexy', 'gh', 'ideonly', 'lint',
		'muted', 'tdd']
	copilot := stage_skills(farm.clone(), 'copilot', states.clone(), repo.clone(), home.clone())!
	assert copilot.copilot_skill_directories == [copilot_tree.clone()]
	assert copilot.copilot_disabled_skills == ['muted', 'off']
	assert skill_test_listed(copilot_tree.clone())! == ['azure-ai', 'codexy', 'gh', 'ideonly',
		'lint', 'tdd']
	assert copilot.codex_off.map(it.key.clone()) == ['muted', 'off']
	assert copilot.codex_off[0].value == os.join_path(user, 'muted', 'SKILL.md')
	assert copilot.codex_off[1].value == os.join_path(wd, 'off', 'SKILL.md')

	worktree := os.join_path(root, 'wt')
	os.mkdir_all(worktree.clone())!
	stage_skills(farm.clone(), 'copilot', states.clone(), worktree, home.clone())!
	assert skill_test_listed(copilot_tree.clone())! == ['azure-ai', 'codexy', 'gh', 'ideonly',
		'lint', 'tdd']

	settings := json2.decode[json2.Any](claude.claude_settings or { return error('missing Claude settings') })!
	overrides := j_get(&settings, 'skillOverrides') or { return error('missing skill overrides') }
	assert j_text(&overrides, 'muted') == ?string('user-invocable-only')
	assert j_text(&overrides, 'off') == ?string('off')

	session := {
		'lint': AgentSkillMode.off
	}
	restated := resolve_skills(entries, &session, &workspace, &user_policies, true)
	stage_skills(farm.clone(), 'claude', restated.clone(), repo.clone(), home.clone())!
	assert skill_test_listed(claude_tree.clone())! == ['azure-ai', 'codexy', 'gh', 'ideonly', 'muted',
		'tdd']
	assert os.is_dir(os.join_path(user, 'lint'))
	assert os.is_dir(copilot_tree.clone())
	updated := stage_skills(farm.clone(), 'copilot', restated, repo.clone(), home.clone())!
	assert updated.copilot_disabled_skills == ['lint', 'muted', 'off']
	assert skill_test_listed(copilot_tree.clone())! == ['azure-ai', 'codexy', 'gh', 'ideonly',
		'tdd']
	assert stage_skills(farm.clone(), 'cursor-acp', states, repo, home)! == SkillsDelivery{}
	task_id := 'task-1'
	remove_skill_farm(&store, &task_id)
	assert !os.exists(farm)
}

fn test_hub_menu_filters_off_and_keeps_the_agents_own() {
	root := '/r'
	mut hidden := skill_test_fixture('bg-only', .workspace, &root)
	hidden.user_invocable = false
	mut with_hint := skill_test_fixture('verify', .workspace, &root)
	with_hint.hint = '[flow]'
	overrides := {
		'lint': AgentSkillMode.off
	}
	empty := map[string]AgentSkillPolicy{}
	states := resolve_skills([skill_test_fixture('tdd', .workspace, &root),
		skill_test_fixture('lint', .user, &root), hidden, with_hint], &overrides, &empty, &empty, true)
	menu := skill_menu_commands([skill_test_command(r'$tdd', 'from codex itself'),
		AgentCommand{ name: 'lint', description: 'offered before turning off', source: .skill },
		skill_test_command(r'$lint', 'codex offered before turning off'),
		AgentCommand{ name: 'bg-only', description: 'model only', source: .skill },
		skill_test_command('compact', 'Compact context')], states)
	assert skill_test_names(&menu) == [r'$tdd', 'compact', 'verify']
	assert menu[0].description == 'from codex itself'
	assert menu[0].source == .skill
	assert menu[2].hint == ?string('[flow]')
}

fn test_hub_discovers_copilot_two_level_plugins_categories_monorepos_and_frontmatter_flags() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	home := os.join_path(root, 'home')
	ws_a := os.join_path(root, 'ws-a')
	ws_b := os.join_path(root, 'ws-b')
	skill_test_write(&ws_a, '.agents/skills/testing/coverage/SKILL.md', '---\nname: coverage\ndescription: Coverage workflow\nargument-hint: "[pkg]"\ndisable-model-invocation: true\n---\n')!
	skill_test_write(&ws_a, 'apps/web/.agents/skills/web-e2e/SKILL.md', '---\nname: web-e2e\ndescription: Web e2e\n---\n')!
	skill_test_write(&ws_b, '.agents/skills/deploy/SKILL.md', '---\nname: deploy\ndescription: Deploy\n---\n')!
	skill_test_write(&ws_a, '.claude/skills/SKILL.md', '---\nname: misplaced\ndescription: Wrong level\n---\n')!
	skill_test_write(&home, '.copilot/installed-plugins/awesome-copilot/db-tools/skills/pg-tune/SKILL.md', '---\nname: pg-tune\ndescription: Tune Postgres\n---\n')!
	skill_test_write(&home, '.copilot/installed-plugins/_direct/muted-plug/skills/secret-op/SKILL.md', '---\nname: secret-op\ndescription: Disabled plugin skill\n---\n')!
	skill_test_write(&home, '.copilot/config.json', '// Managed by Copilot CLI\n{"installedPlugins":[{"enabled":false,"cache_path":"installed-plugins/_direct/muted-plug",},]}\n')!
	$if !windows {
		os.symlink(os.join_path(ws_a, '.agents', 'skills', 'testing', 'coverage'), os.join_path(ws_a, '.claude', 'skills', 'coverage'))!
	}
	workspaces := [ws_a.clone(), ws_b]
	found := discover_skills_in(&workspaces, home.clone())
	coverage := skill_test_find(&found, 'coverage')!
	assert coverage.hint == ?string('[pkg]')
	assert coverage.disable_model_invocation
	$if !windows {
		assert coverage.also_in == [AgentSkillSource.claude_workspace]
	}
	assert found.any(it.name == 'web-e2e')
	assert found.any(it.name == 'deploy')
	assert found.any(it.name == 'pg-tune')
	assert !found.any(it.name == 'secret-op')
	misplaced := skill_test_find(&found, 'misplaced')!
	assert !misplaced.valid && misplaced.warnings[0].contains('subfolder')
	empty := map[string]AgentSkillPolicy{}
	session := map[string]AgentSkillMode{}
	states := resolve_skills(found, &session, &empty, &empty, true)
	assert states.any(it.skill.name == 'coverage' && it.mode == .slash_only)
	$if !windows {
		farm := session_skills_farm(os.join_path(root, 'store'), 'task-symlink')
		stage_skills(farm.clone(), 'claude', states, ws_a, home)!
		staged := skill_test_listed(os.join_path(farm, '.claude', 'skills'))!
		assert 'coverage' !in staged
		assert 'misplaced' !in staged
	}
}

fn test_plugin_skills_yield_to_workspace_and_user_and_stage_to_all_clis() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	ws := os.join_path(root, 'ws')
	home := os.join_path(root, 'home')
	plugin := os.join_path(root, 'plugins', 'acme.tools', '1.0.0')
	skill_test_write(&ws, '.agents/skills/clash-ws/SKILL.md', '---\nname: clash-ws\ndescription: workspace copy\n---\n')!
	skill_test_write(&home, '.agents/skills/clash-user/SKILL.md', '---\nname: clash-user\ndescription: user copy\n---\n')!
	skill_test_write(&plugin, 'skills/clash-ws/SKILL.md', '---\nname: clash-ws\ndescription: plugin copy\n---\n')!
	skill_test_write(&plugin, 'skills/clash-user/SKILL.md', '---\nname: clash-user\ndescription: plugin copy\n---\n')!
	constant := '---\nname: release-notes\ndescription: draft release notes\n---\n'
	skill_test_write(&plugin, 'skills/release-notes/SKILL.md', constant.clone())!
	release := os.join_path(plugin, 'skills', 'release-notes')
	folder := 'release-notes'
	assert validate_plugin_skill(&release, &folder, &constant)!.valid
	bad_folder := 'Bad_Skill'
	if _ := validate_plugin_skill(&release, &bad_folder, &constant) {
		assert false, 'invalid plugin folder accepted'
	}
	dirs := [os.join_path(plugin, 'skills', 'clash-ws'), os.join_path(plugin, 'skills', 'clash-user'),
		release.clone()]
	roots := [ws.clone()]
	found := discover_skills_with_plugins(&roots, home.clone(), &dirs)
	assert found.map(it.name.clone()) == ['clash-ws', 'clash-user', 'release-notes']
	assert found.map(it.source) == [AgentSkillSource.workspace, .user, .plugin]
	assert !found[2].source.discovered()
	assert found.map(it.description.clone()) == ['workspace copy', 'user copy', 'draft release notes']
	empty := map[string]AgentSkillPolicy{}
	session := map[string]AgentSkillMode{}
	states := resolve_skills(found.clone(), &session, &empty, &empty, true)
	store := os.join_path(root, 'store')
	for provider in ['claude', 'copilot', 'codex'] {
		farm := session_skills_farm(store.clone(), 'plugin-${provider}')
		stage_skills(farm.clone(), provider.clone(), states.clone(), ws.clone(), home.clone())!
		tree := if provider == 'claude' { '.claude/skills' } else { provider.clone() }
		assert os.is_file(os.join_path(farm, tree, 'release-notes', 'SKILL.md'))
	}
	off := {
		'release-notes': skill_test_policy(.off)
	}
	disabled := resolve_skills(found, &session, &empty, &off, true)
	farm := session_skills_farm(store, 'plugin-disabled')
	stage_skills(farm.clone(), 'claude', disabled, ws, home)!
	assert !os.exists(os.join_path(farm, '.claude', 'skills', 'release-notes'))
}

fn test_parses_context_fork_and_paths_frontmatter_and_preserves_file_on_stage() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	ws := os.join_path(root, 'ws')
	raw_md := '---\nname: verify-ux\ndescription: Verify UX layouts in an isolated subagent\ncontext: fork\npaths:\n  - "src/**/*.tsx"\n  - crates/ide-agent/**/*.rs\n---\n\nRun visual checks.\n'
	skill_test_write(&ws, '.openidea/skills/verify-ux/SKILL.md', raw_md.clone())!
	skill_test_write(&ws, '.agents/skills/inline-globs/SKILL.md', '---\nname: inline-globs\ndescription: Scoped by globs\nglobs: ["e2e/*.spec.ts", "src/ui/*.tsx"]\n---\n')!
	found := discover_skills(&ws, none)
	verify := skill_test_find(&found, 'verify-ux')!
	assert verify.context_fork
	assert verify.paths == ['src/**/*.tsx', 'crates/ide-agent/**/*.rs']
	inline := skill_test_find(&found, 'inline-globs')!
	assert !inline.context_fork
	assert inline.paths == ['e2e/*.spec.ts', 'src/ui/*.tsx']
	empty := map[string]AgentSkillPolicy{}
	session := map[string]AgentSkillMode{}
	states := resolve_skills(found, &session, &empty, &empty, true)
	farm := session_skills_farm(os.join_path(root, 'store'), 'fork-passthrough')
	stage_skills(farm.clone(), 'copilot', states, ws, none)!
	assert os.read_file(os.join_path(farm, 'copilot', 'verify-ux', 'SKILL.md'))! == raw_md
}

fn test_default_agent_manager_commands_use_skill_policy() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	ws := os.join_path(root, 'project')
	home := os.join_path(root, 'home')
	skill_test_write(&ws, '.agents/skills/enabled/SKILL.md', '---\nname: enabled\ndescription: from hub\n---\n')!
	skill_test_write(&ws, '.claude/skills/disabled/SKILL.md', '---\nname: disabled\ndescription: from Claude\n---\n')!
	skill_test_write(&ws, '.claude/commands/review.md', '# Review\n')!
	manager := new_manager_with_connector(AgentPaths{ project_root: ws.clone(), home_dir: home }, ExternalPorts{}, missing_connector)
	manager.set_skills_policy_hook(fn () SkillsPolicy {
		return SkillsPolicy{ workspace: {
			'disabled': AgentSkillPolicy{ mode: .off }
		} }
	})
	items := manager.commands('claude', none)!
	assert items.any(it.name == 'enabled' && it.source == .skill && it.description == 'from hub')
	assert items.any(it.name == 'review' && it.source == .command)
	assert !items.any(it.name == 'disabled')
}

fn test_failed_skill_restage_retains_the_last_published_tree() ! {
	root := skill_test_root()!
	defer { os.rmdir_all(root) or {} }
	skill_test_write(&root, 'ready/SKILL.md', 'previous')!
	skill_test_write(&root, 'new/SKILL.md', 'new')!
	farm := session_skills_farm(os.join_path(root, 'store'), 'one')
	original := skill_test_fixture('ready', .user, &root)
	replacement := skill_test_fixture('new', .user, &root)
	stage_skills(farm.clone(), 'copilot', [AgentSkillState{ skill: original }], root.clone(), none)!
	duplicates := [AgentSkillState{ skill: replacement.clone() }, AgentSkillState{ skill: replacement }]
	if _ := stage_skills(farm.clone(), 'copilot', duplicates, root.clone(), none) {
		assert false, 'duplicate staged path accepted'
	}
	assert skill_test_listed(os.join_path(farm, 'copilot'))! == ['ready']
	assert os.read_file(os.join_path(farm, 'copilot', 'ready', 'SKILL.md'))! == 'previous'
}
