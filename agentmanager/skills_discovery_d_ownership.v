module agentmanager

import encoding.utf8
import jsonc
import os
import x.json2

const max_skill_command_depth = 4
const skip_skill_monorepo_dirs = ['node_modules', 'target', 'dist', 'build', 'out', 'vendor', 'coverage',
	'.git', '.openidea', '.idea']

struct SkillRoot {
	path   string
	source AgentSkillSource
}

const workspace_skill_roots = [
	SkillRoot{ path: '.agents/skills', source: .workspace },
	SkillRoot{ path: '.openidea/skills', source: .workspace },
	SkillRoot{ path: '.claude/skills', source: .claude_workspace },
	SkillRoot{ path: '.github/skills', source: .github_workspace },
	SkillRoot{ path: '.codex/skills', source: .codex_workspace },
	SkillRoot{ path: '.cursor/skills', source: .cursor_workspace },
]

const home_skill_roots = [
	SkillRoot{ path: '.agents/skills', source: .user },
	SkillRoot{ path: '.claude/skills', source: .claude_user },
	SkillRoot{ path: '.copilot/skills', source: .copilot_user },
	SkillRoot{ path: '.codex/skills', source: .codex_user },
	SkillRoot{ path: '.cursor/skills', source: .cursor_user },
]

fn skill_file_name(path &string) ?string {
	name := file_name(path)
	if name == '' || name == *path && (name.contains('/') || name in ['.', '..']) || !utf8.validate_str(name.clone()) {
		return none
	}
	return name
}

fn sorted_skill_paths(dir &string) []string {
	names := os.ls(*dir) or { return []string{} }
	mut paths := []string{}
	for name in names.sorted() {
		if !name.starts_with('.') && utf8.validate_str(name.clone()) {
			paths << os.join_path(*dir, name)
		}
	}
	return paths
}

fn skill_ancestors(root &string) []string {
	mut out := []string{}
	mut current := os.norm_path(*root)
	for current != '' {
		out << current.clone()
		parent := os.dir(current.clone())
		if parent == current || current == '.' {
			break
		}
		current = parent
	}
	return out
}

fn read_skill_text(path string) !string {
	text := os.read_file(path)!
	if !utf8.validate_str(text.clone()) {
		return error('skill text is not UTF-8')
	}
	return text
}

fn discover_claude_skills(cwd string, home ?string) []AgentCommand {
	base := home or { '' }
	mut out := []AgentCommand{}
	mut seen := map[string]bool{}
	for directory in skill_ancestors(&cwd) {
		if directory == base {
			break
		}
		root := os.join_path(directory, '.claude')
		found := claude_skill_commands(&root)
		append_new_skill_commands(mut out, mut seen, &found)
	}
	if base != '' {
		root := os.join_path(base, '.claude')
		found := claude_skill_commands(&root)
		append_new_skill_commands(mut out, mut seen, &found)
	}
	return out
}

fn hermes_skills(profile &string) []AgentCommand {
	root := os.join_path(*profile, 'skills')
	mut out := []AgentCommand{}
	mut seen := map[string]bool{}
	found := skill_commands(&root)
	append_new_skill_commands(mut out, mut seen, &found)
	for category in sorted_skill_paths(&root) {
		if !os.exists(os.join_path(category, 'SKILL.md')) {
			nested := skill_commands(&category)
			append_new_skill_commands(mut out, mut seen, &nested)
		}
	}
	return out
}

fn append_new_skill_commands(mut out []AgentCommand, mut seen map[string]bool, found &[]AgentCommand) {
	for command in found {
		if command.name !in seen {
			seen[command.name.clone()] = true
			out << command.clone()
		}
	}
}

fn merge_skill_commands(first []AgentCommand, more []AgentCommand) []AgentCommand {
	mut out := first.clone()
	for command in more {
		index := skill_command_index(&out, &command.name)
		if index >= 0 {
			out[index].source = command.source
		} else {
			out << command.clone()
		}
	}
	return out
}

fn claude_skill_commands(claude &string) []AgentCommand {
	if !os.is_dir(*claude) {
		return []
	}
	dir := os.join_path(*claude, 'skills')
	mut out := skill_commands(&dir)
	commands := os.join_path(*claude, 'commands')
	collect_command_files(&commands, '', 0, mut out)
	return out
}

fn skill_commands(dir &string) []AgentCommand {
	mut out := []AgentCommand{}
	for path in sorted_skill_paths(dir) {
		text := read_skill_text(os.join_path(path, 'SKILL.md')) or { continue }
		meta := parse_skill_frontmatter(&text)
		if skill_meta_is(&meta, 'user-invocable', 'false') {
			continue
		}
		mut name := meta.get('name') or { '' }
		if name == '' {
			name = skill_file_name(&path) or { continue }
		}
		out << meta.command(name, &text, .skill)
	}
	out.sort(a.name < b.name)
	return out
}

fn collect_command_files(dir &string, prefix string, depth int, mut out []AgentCommand) {
	if depth > max_skill_command_depth {
		return
	}
	for path in sorted_skill_paths(dir) {
		name := skill_file_name(&path) or { continue }
		if os.is_dir(path) {
			collect_command_files(&path, '${prefix}${name}:', depth + 1, mut out)
		} else if name.ends_with('.md') {
			text := read_skill_text(path.clone()) or { continue }
			meta := parse_skill_frontmatter(&text)
			out << meta.command(prefix + name[..name.len - 3], &text, .command)
		}
	}
}

pub fn discover_skills(workspace &string, home ?string) []AgentSkill {
	workspaces := [workspace.clone()]
	return discover_skills_in(&workspaces, home)
}

pub fn discover_skills_in(workspaces &[]string, home ?string) []AgentSkill {
	plugins := []string{}
	return discover_skills_with_plugins(workspaces, home, &plugins)
}

pub fn discover_skills_with_plugins(workspaces &[]string, home ?string, plugin_skill_dirs &[]string) []AgentSkill {
	mut index := SkillDiscovery{}
	for root in discovery_skill_roots(workspaces, home) {
		for skill in skills_of(&root.path, root.source) {
			index.add_skill(skill.clone())
		}
	}
	for dir in plugin_skill_dirs {
		folder := skill_file_name(dir) or { continue }
		if !os.is_dir(dir) {
			continue
		}
		text := read_skill_text(os.join_path(dir, 'SKILL.md')) or { continue }
		index.add_skill(parse_skill_file(dir, &folder, &text, .plugin))
	}
	if base := home {
		copilot_dir := os.join_path(base, '.copilot')
		for root in copilot_installed_plugin_roots(&copilot_dir) {
			for skill in skills_of(&root.path, root.source) {
				index.add_skill(skill.clone())
			}
		}
	}
	return index.skills.clone()
}

struct SkillDiscovery {
mut:
	skills []AgentSkill
	paths  map[string]int
	names  map[string]bool
}

fn (mut index SkillDiscovery) add_skill(skill AgentSkill) {
	path := canonical_path(skill.path.clone())
	if position := index.paths[path] {
		if position >= 0 && index.skills[position].source != skill.source && skill.source !in index.skills[position].also_in {
			index.skills[position].also_in << skill.source
		}
		return
	}
	folded := skill.name.to_lower_ascii()
	if folded in index.names {
		index.paths[path] = -1
		return
	}
	index.paths[path] = index.skills.len
	index.names[folded] = true
	index.skills << AgentSkill{ ...skill, path: path.clone() }
}

fn discovery_skill_roots(workspaces &[]string, home ?string) []SkillRoot {
	mut roots := []SkillRoot{}
	mut unique := []string{}
	mut seen := map[string]bool{}
	for workspace in workspaces {
		path := canonical_path(workspace.clone())
		if path !in seen {
			seen[path] = true
			unique << workspace.clone()
			add_skill_roots(mut roots, workspace, &workspace_skill_roots)
		}
	}
	for workspace in unique {
		for subdir in skill_monorepo_subdirs(&workspace, 2) {
			path := canonical_path(subdir.clone())
			if path !in seen {
				seen[path] = true
				add_skill_roots(mut roots, &subdir, &workspace_skill_roots)
			}
		}
	}
	if base := home {
		add_skill_roots(mut roots, &base, &home_skill_roots)
	}
	return roots
}

fn add_skill_roots(mut roots []SkillRoot, parent &string, locations &[]SkillRoot) {
	for location in locations {
		roots << SkillRoot{ path: os.join_path(*parent, location.path.clone()), source: location.source }
	}
}

pub fn validate_plugin_skill(dir &string, folder &string, text &string) !AgentSkill {
	if !valid_skill_name(folder) {
		return error('skill folder `${*folder}` must be 1-64 lowercase letters, digits or hyphens')
	}
	skill := parse_skill_file(dir, folder, text, .plugin)
	if !skill.valid {
		return error(skill.warnings.join('; '))
	}
	return skill
}

fn skill_monorepo_subdirs(root &string, depth int) []string {
	if depth == 0 {
		return []
	}
	mut out := []string{}
	for dir in sorted_skill_paths(root) {
		name := skill_file_name(&dir) or { continue }
		if name in skip_skill_monorepo_dirs || os.is_link(dir.clone()) || !os.is_dir(dir.clone()) {
			continue
		}
		if workspace_skill_roots.any(os.is_dir(os.join_path(dir, it.path))) {
			out << dir.clone()
		}
		if depth > 1 {
			out << skill_monorepo_subdirs(&dir, depth - 1)
		}
	}
	return out
}

fn copilot_installed_plugin_roots(copilot_dir &string) []SkillRoot {
	mut disabled := map[string]bool{}
	mut seen := map[string]bool{}
	mut enabled := []string{}
	config := os.join_path(*copilot_dir, 'config.json')
	for entry in configured_copilot_plugins(&config) {
		raw := j_text(&entry, 'cache_path') or { continue }
		path := raw.trim_space()
		if path == '' {
			continue
		}
		dir := if os.is_abs_path(path) {
			path.clone()
		} else {
			os.join_path(*copilot_dir, path.clone())
		}
		value := j_get(&entry, 'enabled') or { json2.Any(true) }
		if !(j_bool(&value) or { true }) {
			disabled[canonical_path(dir.clone())] = true
		} else {
			enabled << dir.clone()
		}
	}
	plugins := os.join_path(*copilot_dir, 'installed-plugins')
	for entry in sorted_skill_paths(&plugins) {
		if !os.is_dir(entry) {
			continue
		}
		if looks_like_skill_plugin(&entry) {
			enabled << entry.clone()
		} else {
			enabled << sorted_skill_paths(&entry)
		}
	}
	mut roots := []SkillRoot{}
	for plugin in enabled {
		if !os.is_dir(plugin) {
			continue
		}
		path := canonical_path(plugin.clone())
		if path !in disabled && path !in seen {
			seen[path] = true
			sub := os.join_path(plugin, 'skills')
			root := if os.is_dir(sub) { sub.clone() } else { plugin.clone() }
			roots << SkillRoot{ path: root, source: .copilot_user }
		}
	}
	return roots
}

fn configured_copilot_plugins(config &string) []json2.Any {
	text := read_skill_text(config.clone()) or { return []json2.Any{} }
	document := json2.decode[json2.Any](jsonc.strip(&text)) or { return []json2.Any{} }
	installed := j_get(&document, 'installedPlugins') or { return []json2.Any{} }
	return j_array(&installed)
}

fn looks_like_skill_plugin(dir &string) bool {
	return os.is_dir(os.join_path(*dir, 'skills')) || os.is_file(os.join_path(*dir, 'plugin.json'))
		|| os.is_dir(os.join_path(*dir, '.plugin')) || os.is_dir(os.join_path(*dir, '.claude-plugin'))
		|| os.is_dir(os.join_path(*dir, '.cursor-plugin')) || os.is_file(os.join_path(*dir, 'SKILL.md'))
}

fn skills_of(root &string, source AgentSkillSource) []AgentSkill {
	mut out := []AgentSkill{}
	if (skill_file_name(root) or { '' }) == 'skills' {
		if mut misplaced := skill_from_dir(root, source) {
			misplaced.valid = false
			misplaced.warnings.insert(0, 'SKILL.md is directly inside `skills/`: move it into a `<name>/SKILL.md` subfolder')
			out << misplaced
		}
	}
	for dir in sorted_skill_paths(root) {
		if !os.is_dir(dir) {
			continue
		}
		if skill := skill_from_dir(&dir, source) {
			out << skill
			continue
		}
		for nested in sorted_skill_paths(&dir) {
			if os.is_dir(nested) {
				if skill := skill_from_dir(&nested, source) {
					out << skill
				}
			}
		}
	}
	out.sort(a.name < b.name)
	return out
}

fn skill_from_dir(dir &string, source AgentSkillSource) ?AgentSkill {
	folder := skill_file_name(dir) or { return none }
	text := read_skill_text(os.join_path(*dir, 'SKILL.md')) or { return none }
	return parse_skill_file(dir, &folder, &text, source)
}

// The manager's Hermes port accepts a provider spec. Read the profile on disk
// using the same identity files and slug rules as Hermes provider discovery.
fn discover_hermes_skills(spec &ProviderSpec) []AgentCommand {
	return hermes_skills_for_provider(&spec.id, home_dir())
}

fn hermes_skills_for_provider(provider &string, home ?string) []AgentCommand {
	root := skill_hermes_root(home) or { return []AgentCommand{} }
	if *provider in ['hermes', 'hermes-default'] {
		return hermes_skills(&root)
	}
	if !provider.starts_with('hermes-') {
		return []
	}
	slug := provider['hermes-'.len..]
	profiles := os.join_path(root, 'profiles')
	for path in sorted_skill_paths(&profiles) {
		name := skill_file_name(&path) or { continue }
		if name != 'default' && skill_profile_slug(&name) == slug && skill_profile_exists(&path) {
			return hermes_skills(&path)
		}
	}
	return []
}

fn skill_hermes_root(home ?string) ?string {
	$if windows {
		if local := os.getenv_opt('LOCALAPPDATA') {
			return os.join_path(local, 'hermes')
		}
	}
	base := home or { return none }
	return os.join_path(base, '.hermes')
}

fn skill_profile_exists(path &string) bool {
	for label in ['config.yaml', '.env', 'SOUL.md', 'profile.yaml', 'auth.json', 'state.db'] {
		if os.exists(os.join_path(*path, label)) {
			return true
		}
	}
	return false
}

fn skill_ascii_alphanumeric(ch u8) bool {
	return (ch >= `a` && ch <= `z`) || (ch >= `A` && ch <= `Z`) || (ch >= `0` && ch <= `9`)
}

fn skill_profile_slug(name &string) string {
	mut slug := []u8{}
	for ch in name.to_lower_ascii().bytes() {
		if skill_ascii_alphanumeric(ch) {
			slug << ch
		} else if slug.len > 0 && slug.last() != `-` {
			slug << `-`
		}
	}
	return slug.bytestr().trim_right('-')
}
