@[has_globals]
module agentmanager

import x.json2
import os
import rand
import sync

__global skill_farm_mutex = sync.new_mutex()

struct SkillLink {
	name   string
	target string
}

pub fn stage_skills(farm string, provider string, states []AgentSkillState, cwd string, home ?string) !SkillsDelivery {
	if provider !in ['claude', 'copilot', 'codex'] {
		return SkillsDelivery{}
	}
	skill_farm_mutex.lock()
	defer { skill_farm_mutex.unlock() }
	working_dir := canonical_path(cwd)
	location := match provider {
		'claude' { os.join_path(farm, '.claude', 'skills') }
		else { os.join_path(farm, provider) }
	}
	subdir := os.dir(location.clone())
	if os.is_link(farm.clone()) || os.is_link(subdir.clone()) {
		return error('cannot stage skills through a symbolic link at ${subdir}')
	}
	mut out := SkillsDelivery{}
	mut links := []SkillLink{}
	mut disabled := map[string]string{}
	for state in states {
		skill := &state.skill
		if state.mode == .off || (state.mode == .slash_only && !skill.user_invocable) {
			disabled[skill.name.clone()] = 'off'
		} else if state.mode == .slash_only {
			disabled[skill.name.clone()] = 'user-invocable-only'
		}
		if misplaced_skill(skill) {
			continue
		}
		if state.mode == .off || (state.mode == .slash_only && native_codex_skill(skill, &working_dir, home)) {
			out.codex_off << KeyValue{ key: skill.name.clone(), value: codex_skill_md_path(&skill.path) }
		}
		if should_link_skill(&provider, &state, &working_dir, home) {
			if !safe_staged_skill_name(&skill.name) {
				continue
			}
			links << SkillLink{ name: skill.name.clone(), target: skill.path.clone() }
		}
	}
	published := publish_skill_tree(&location, &links)!
	if published {
		match provider {
			'claude' { out.claude_add_dir = farm.clone() }
			'copilot' { out.copilot_skill_directories << location.clone() }
			else { out.codex_extra_roots << location.clone() }
		}
	}
	if disabled.len != 0 {
		out.claude_settings = json2.encode({
			'skillOverrides': disabled.clone()
		})
		out.copilot_disabled_skills = disabled.keys().sorted()
	}
	return out
}

fn should_link_skill(provider &string, state &AgentSkillState, cwd &string, home ?string) bool {
	if state.mode == .off {
		return false
	}
	if *provider == 'claude' {
		return (state.mode == .auto || state.skill.user_invocable)
			&& !native_claude_skill(&state.skill, cwd, home)
	}
	return state.mode == .auto && (*provider == 'copilot' || !native_codex_skill(&state.skill, cwd, home))
}

fn safe_staged_skill_name(name &string) bool {
	return *name !in ['', '.', '..'] && !name.contains_any('/\\:\x00')
}

fn publish_skill_tree(tree &string, links &[]SkillLink) !bool {
	if links.len == 0 {
		remove_skill_tree(tree)!
		return false
	}
	parent := os.dir(*tree)
	os.mkdir_all(parent.clone())!
	scratch := os.join_path(parent, '.skills-' + rand.uuid_v4())
	os.mkdir(scratch.clone())!
	mut preserve_scratch := false
	defer {
		if !preserve_scratch {
			remove_skill_tree(&scratch) or {}
		}
	}
	next := os.join_path(scratch, 'next')
	os.mkdir(next.clone())!
	for link in links {
		dest := os.join_path(next, link.name)
		link_skill(&dest, &link.target)!
	}
	previous := os.join_path(scratch, 'previous')
	had_previous := os.exists(*tree) || os.is_link(*tree)
	if had_previous {
		os.rename_dir(*tree, previous.clone())!
	}
	os.rename_dir(next.clone(), *tree) or {
		if had_previous {
			os.rename_dir(previous.clone(), *tree) or {
				preserve_scratch = true
				return error('failed to restore previous staged skills from ${previous}: ${err.msg()}')
			}
		}
		return err
	}
	return true
}

fn codex_skill_md_path(skill_dir &string) string {
	path := os.join_path(*skill_dir, 'SKILL.md')
	if os.exists(path.clone()) {
		return canonical_path(path.clone())
	}
	return os.join_path(canonical_path(skill_dir.clone()), 'SKILL.md')
}

fn direct_skill_link_matches(root &string, name &string, target &string) bool {
	candidate := os.join_path(*root, *name)
	return candidate == *target || canonical_path(candidate.clone()) == *target
}

fn native_claude_skill(skill &AgentSkill, cwd &string, home ?string) bool {
	home_path := canonical_skill_home(home)
	for ancestor in skill_ancestors(cwd) {
		if home_path == ancestor {
			break
		}
		root := os.join_path(ancestor, '.claude', 'skills')
		if direct_skill_link_matches(&root, &skill.name, &skill.path) {
			return true
		}
	}
	if home_path != '' {
		root := os.join_path(home_path, '.claude', 'skills')
		if direct_skill_link_matches(&root, &skill.name, &skill.path) {
			return true
		}
	}
	parent := os.dir(skill.path.clone())
	return match skill.source {
		.claude_workspace { parent == os.join_path(*cwd, '.claude', 'skills') }
		.claude_user { home_path != '' && parent == os.join_path(home_path, '.claude', 'skills') }
		else { false }
	}
}

fn canonical_skill_home(home ?string) string {
	dir := home or { return '' }
	return canonical_path(dir.clone())
}

fn native_codex_skill(skill &AgentSkill, cwd &string, home ?string) bool {
	if skill_under_codex_root(skill, cwd) {
		return true
	}
	home_path := canonical_skill_home(home)
	return home_path != '' && skill_under_codex_root(skill, &home_path)
}

fn skill_under_codex_root(skill &AgentSkill, base &string) bool {
	for relative in ['.codex/skills', '.agents/skills'] {
		root := os.join_path(*base, relative)
		if skill_is_under(&skill.path, &root) || direct_skill_link_matches(&root, &skill.name, &skill.path) {
			return true
		}
	}
	return false
}

fn skill_is_under(path &string, root &string) bool {
	return *path == *root || path.starts_with(*root + os.path_separator)
}

fn link_skill(link &string, target &string) ! {
	// These destinations are in the fresh staging directory. A duplicate name
	// is an error and the previously published tree remains usable.
	$if windows {
		mut copying := map[string]bool{}
		copy_skill_dir(target, link, mut copying)!
	} $else {
		os.symlink(*target, *link)!
	}
}

$if windows {
	fn copy_skill_dir(from &string, to &string, mut copying map[string]bool) ! {
		key := canonical_path(from.clone())
		if key in copying {
			return error('recursive directory link in skill ${*from}')
		}
		copying[key] = true
		defer { copying.delete(key) }
		os.mkdir(*to)!
		for entry in os.ls(*from)! {
			source := os.join_path(*from, entry)
			target := os.join_path(*to, entry)
			if os.is_dir(source) {
				copy_skill_dir(&source, &target, mut copying)!
			} else {
				os.cp(source.clone(), target.clone())!
			}
		}
	}
}

fn remove_skill_tree(path &string) ! {
	if os.is_link(*path) {
		$if windows {
			if os.is_dir(*path) {
				os.rmdir(*path)!
				return
			}
		}
		os.rm(*path)!
	} else if os.exists(*path) {
		os.rmdir_all(*path)!
	}
}

fn remove_skill_farm(store &string, task &string) {
	if sanitized_skill_task(task) == '' {
		return
	}
	farm := session_skills_farm(*store, *task)
	skill_farm_mutex.lock()
	defer { skill_farm_mutex.unlock() }
	remove_skill_tree(&farm) or {
		eprintln('removing the session skills folder ${farm}: ${err.msg()}')
	}
}

fn session_skills_farm(store string, id string) string {
	return os.join_path(store, 'session-skills', sanitized_skill_task(&id))
}

fn sanitized_skill_task(id &string) string {
	mut safe := []u8{}
	for ch in id.bytes() {
		if skill_ascii_alphanumeric(ch) || ch == `-` {
			safe << ch
		}
	}
	return safe.bytestr()
}
