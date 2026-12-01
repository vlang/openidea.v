module agentmanager

pub fn (source AgentSkillSource) discovered() bool {
	return source !in [.workspace, .user, .plugin]
}

fn lookup_skill_mode(modes &map[string]AgentSkillMode, name &string) ?AgentSkillMode {
	if exact := (*modes)[*name] {
		return exact
	}
	lower := name.to_lower_ascii()
	for key in modes.keys().sorted() {
		if key.to_lower_ascii() == lower {
			return (*modes)[key]
		}
	}
	return none
}

fn lookup_skill_policy(policies &map[string]AgentSkillPolicy, name &string) ?AgentSkillMode {
	if exact := (*policies)[*name] {
		return exact.mode
	}
	lower := name.to_lower_ascii()
	for key in policies.keys().sorted() {
		if key.to_lower_ascii() == lower {
			return (*policies)[key].mode
		}
	}
	return none
}

pub fn resolve_skills(skills []AgentSkill, session &map[string]AgentSkillMode, workspace &map[string]AgentSkillPolicy, user &map[string]AgentSkillPolicy, trusted bool) []AgentSkillState {
	mut out := []AgentSkillState{cap: skills.len}
	for skill in skills {
		mode, origin := effective_skill_mode(&skill, session, workspace, user, trusted)
		out << AgentSkillState{ skill: skill.clone(), mode: mode, origin: origin }
	}
	return out
}

fn effective_skill_mode(skill &AgentSkill, session &map[string]AgentSkillMode, workspace &map[string]AgentSkillPolicy, user &map[string]AgentSkillPolicy, trusted bool) (AgentSkillMode, AgentSkillOrigin) {
	if !trusted && skill.source in [.workspace, .claude_workspace, .github_workspace, .codex_workspace,
		.cursor_workspace] {
		return .off, .trust
	}
	if mode := lookup_skill_mode(session, &skill.name) {
		return mode, .session
	}
	if mode := lookup_skill_policy(workspace, &skill.name) {
		if trusted || mode == .off {
			return mode, .workspace
		}
	}
	if mode := lookup_skill_policy(user, &skill.name) {
		return mode, .user
	}
	return if skill.disable_model_invocation {
		AgentSkillMode.slash_only
	} else {
		AgentSkillMode.auto
	}, .none
}

fn discover_and_resolve_skills(roots []string, home ?string, policy SkillsPolicy, overrides ?map[string]AgentSkillMode) []AgentSkillState {
	session := (overrides or { map[string]AgentSkillMode{} }).clone()
	found := discover_skills_with_plugins(&roots, home, &policy.plugin_dirs)
	return resolve_skills(found, &session, &policy.workspace, &policy.user, policy.workspace_trusted)
}

fn bare_skill_name(name &string) string {
	return name.trim_left('$').to_lower_ascii()
}

fn misplaced_skill(skill &AgentSkill) bool {
	return !skill.valid && (skill_file_name(&skill.path) or { '' }) == 'skills'
}

fn skill_menu_commands(offered []AgentCommand, states []AgentSkillState) []AgentCommand {
	return collect_skill_menu(&offered, &states)
}

fn collect_skill_menu(offered &[]AgentCommand, states &[]AgentSkillState) []AgentCommand {
	mut blocked := map[string]bool{}
	mut active := map[string]int{}
	for index, state in states {
		key := bare_skill_name(&state.skill.name)
		if state.mode == .off || !state.skill.user_invocable {
			blocked[key] = true
		} else if !misplaced_skill(&state.skill) && key !in active {
			active[key] = index
		}
	}
	mut out := []AgentCommand{}
	mut seen := map[string]bool{}
	for command in offered {
		key := bare_skill_name(&command.name)
		if key in blocked {
			continue
		}
		mut entry := command.clone()
		if key !in seen {
			if index := active[key] {
				apply_skill_menu_metadata(mut entry, &states[index].skill)
			}
			seen[key] = true
		}
		out << entry
	}
	for index, state in states {
		key := bare_skill_name(&state.skill.name)
		position := active[key] or { continue }
		if position == index && key !in seen {
			mut entry := AgentCommand{ name: state.skill.name.clone() }
			apply_skill_menu_metadata(mut entry, &state.skill)
			out << entry
		}
	}
	return out.clone()
}

fn apply_skill_menu_metadata(mut command AgentCommand, skill &AgentSkill) {
	command.source = .skill
	if command.hint == none {
		if hint := skill.hint {
			command.hint = hint.clone()
		}
	}
	if command.description == '' {
		command.description = skill.description.clone()
	}
}

fn skill_command_index(commands &[]AgentCommand, name &string) int {
	for index, command in commands {
		if command.name == *name {
			return index
		}
	}
	return -1
}
