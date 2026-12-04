module agentmemory

import os

pub fn farm_dir(store_dir &string, task_id &string) string {
	return os.join_path(store_dir.clone(), 'session-memory', task_id.clone())
}

pub fn remove_farm(store_dir &string, task_id &string) {
	remove_directory(farm_dir(store_dir, task_id)) or {}
}

fn stage_claude_rule(rules_dir &string, state &AgentMemoryState) ! {
	raw := read_utf8(&state.entry.path) or { return }
	os.mkdir_all(rules_dir.clone()) or { return err }
	fm := parse_frontmatter(&raw)
	body_raw := fm.body_text(&raw)
	body := trim(&body_raw)
	if body.len == 0 { return }
	slug := sanitize_slug(&state.entry.id)
	mut text := ''
	if state.mode != .always && state.entry.paths.len > 0 {
		text = '---\npaths:\n'
		for path in state.entry.paths { text += '  - "${path.replace('"', '\\"')}"\n' }
		text += '---\n\n${body}\n'
	} else {
		text = '${body}\n'
	}
	os.write_file(os.join_path(rules_dir.clone(), '${slug}.md'), text) or { return err }
}

fn collect_staged_text(states &[]AgentMemoryState, provider &string, _cwd &string, _home ?&string, include fn (&AgentMemoryState) bool) string {
	mut buf := ''
	for index in 0 .. states.len {
		state := &(*states)[index]
		if state.mode == .off || !matches_agent_filter(&state.agents, provider) || !include(state) {
			continue
		}
		if state.mode != .always && state.entry.paths.len > 0 { continue }
		raw := read_utf8(&state.entry.path) or { continue }
		fm := parse_frontmatter(&raw)
		body_raw := fm.body_text(&raw)
		body := trim(&body_raw)
		if body.len == 0 { continue }
		chunk := '## Memory (${state.entry.title})\n${body}\n\n'
		if buf.len + chunk.len > max_staged_system_bytes { break }
		buf += chunk
	}
	return trim(&buf)
}

fn include_codex(state &AgentMemoryState) bool {
	return state.mode == .always && state.entry.source !in [.codex_user, .codex_auto]
}

fn include_copilot(state &AgentMemoryState) bool {
	return state.mode == .always && state.entry.source !in [.github_workspace, .copilot_user]
}

pub fn stage(farm &string, provider &string, states &[]AgentMemoryState, auto_memory AutoMemoryMode, cwd &string, home ?&string) !Delivery {
	norm := normalize_provider_id(provider)
	mut out := Delivery{ auto_memory: auto_memory }
	rules_dir := os.join_path(farm.clone(), '.claude/rules')
	remove_directory(&rules_dir) or { return err }

	match norm {
		'claude' {
			if auto_memory != .inherit { out.claude_auto_memory = auto_memory == .read_write }
			mut agents_active := false
			mut agents_off := false
			mut claude_active := false
			for index in 0 .. states.len {
				state := &(*states)[index]
				effective_on := state.mode != .off && matches_agent_filter(&state.agents, provider)
				path := &state.entry.path
				fname := file_name(path) or { '' }
				if state.entry.source == .workspace && fname == 'AGENTS.md' {
					if effective_on { agents_active = true } else { agents_off = true }
				}
				if state.entry.source == .claude_workspace && fname in ['CLAUDE.md', 'CLAUDE.local.md'] && effective_on {
					claude_active = true
				}
				if !effective_on {
					if !state.entry.source.is_auto() {
						out.claude_md_excludes << path.replace('\\', '/')
					}
					continue
				}
				stage_into_claude := (auto_memory == .read_only && state.entry.source == .claude_auto && fname == 'MEMORY.md') || (state.mode == .always && state.entry.source !in [
					.claude_workspace,
					.claude_user,
				])
				if stage_into_claude { stage_claude_rule(&rules_dir, state) or { return err } }
			}
			if agents_active && claude_active {
				out.claude_instruction_files = 'claude-md-and-agents-md'
			} else if agents_off {
				out.claude_instruction_files = 'claude-md'
			}
			if os.exists(rules_dir) {
				out.claude_add_dir = farm.clone()
				out.claude_additional_dirs_claude_md = true
			}
		}
		'codex' {
			if auto_memory != .inherit {
				out.codex_use_memories = auto_memory != .off
				out.codex_generate_memories = auto_memory == .read_write
			}
			extra := collect_staged_text(states, provider, cwd, home, include_codex)
			if extra.len > 0 { out.codex_developer_instructions = extra.clone() }
		}
		'copilot' {
			if auto_memory != .inherit {
				out.copilot_enable_memory = auto_memory != .off
				out.copilot_exclude_store_memory = auto_memory != .read_write
			}
			mut natives := 0
			mut disabled := 0
			for index in 0 .. states.len {
				state := &(*states)[index]
				if state.entry.source in [.workspace, .claude_workspace, .github_workspace,
					.copilot_user] {
					natives++
					if state.mode == .off || !matches_agent_filter(&state.agents, provider) {
						disabled++
					}
				}
			}
			out.copilot_disable_custom_instructions = natives > 0 && disabled == natives
			extra := collect_staged_text(states, provider, cwd, home, include_copilot)
			if extra.len > 0 { out.copilot_system_message = extra.clone() }
		}
		'hermes' {
			if auto_memory != .inherit {
				if root := hermes_root(home) {
					if profile := hermes_profile_home(&root, provider) {
						write_hermes_config_memory_mode(&profile, auto_memory) or {}
					}
				}
			}
		}
		else {}
	}
	return out.clone()
}

fn parse_yaml_bool(raw &string) ?bool {
	before_comment := raw.all_before('#')
	value := trim(&before_comment).trim('"\'')
	match value.to_lower_ascii() {
		'true', 'yes' { return true }
		'false', 'no' { return false }
		else { return none }
	}
}

fn read_hermes_config_memory_mode(profile_home &string) ?AutoMemoryMode {
	path := os.join_path(profile_home.clone(), 'config.yaml')
	text := read_utf8(&path) or { return none }
	mut in_memory := false
	mut mem_enabled := ?bool(none)
	mut prof_enabled := ?bool(none)
	for line in rust_lines(&text) {
		clean := trim(&line)
		if clean.len == 0 || clean.starts_with('#') { continue }
		if !line.starts_with(' ') && !line.starts_with('\t') {
			in_memory = clean == 'memory:'
			continue
		}
		if !in_memory { continue }
		if clean.starts_with('memory_enabled:') {
			mem_enabled = parse_yaml_bool(&clean['memory_enabled:'.len..])
		} else if clean.starts_with('user_profile_enabled:') {
			prof_enabled = parse_yaml_bool(&clean['user_profile_enabled:'.len..])
		}
	}
	if mem_enabled == ?bool(false) && (prof_enabled == ?bool(false) || prof_enabled == none) {
		return .off
	}
	if mem_enabled == ?bool(true) || prof_enabled == ?bool(true) { return .read_write }
	return none
}

fn upsert_hermes_memory_block(existing &string, enabled bool) string {
	mut out := []string{}
	mut in_memory := false
	mut saw_section := false
	mut wrote_mem := false
	mut wrote_prof := false
	for line in rust_lines(existing) {
		clean := trim(&line)
		if !line.starts_with(' ') && !line.starts_with('\t') && clean.len > 0 && !clean.starts_with('#') {
			if in_memory {
				if !wrote_mem { out << '  memory_enabled: ${enabled}' }
				if !wrote_prof { out << '  user_profile_enabled: ${enabled}' }
			}
			in_memory = clean == 'memory:'
			if in_memory { saw_section = true }
			out << line.clone()
			continue
		}
		if in_memory {
			if clean.starts_with('memory_enabled:') {
				out << '  memory_enabled: ${enabled}'
				wrote_mem = true
				continue
			}
			if clean.starts_with('user_profile_enabled:') {
				out << '  user_profile_enabled: ${enabled}'
				wrote_prof = true
				continue
			}
		}
		out << line.clone()
	}
	if in_memory {
		if !wrote_mem { out << '  memory_enabled: ${enabled}' }
		if !wrote_prof { out << '  user_profile_enabled: ${enabled}' }
	} else if !saw_section {
		if out.len > 0 && out[out.len - 1].len > 0 { out << '' }
		out << ['memory:', '  memory_enabled: ${enabled}', '  user_profile_enabled: ${enabled}']
	}
	return out.join('\n') + '\n'
}

fn write_hermes_config_memory_mode(profile_home &string, mode AutoMemoryMode) ! {
	if mode == .inherit { return }
	enabled := mode != .off
	os.mkdir_all(profile_home.clone()) or { return err }
	path := os.join_path(profile_home.clone(), 'config.yaml')
	existing := read_utf8(&path) or { '' }
	updated := upsert_hermes_memory_block(&existing, enabled)
	os.write_file(path, updated) or { return err }
}

// std::fs::remove_dir_all removes a root symlink itself, never its target.
fn remove_directory(path &string) ! {
	stat := os.lstat(path.clone()) or {
		if is_missing_error(err.code()) { return }
		return err
	}
	if os.is_link(path.clone()) {
		$if windows {
			if os.is_dir(path.clone()) {
				os.rmdir(path.clone()) or { return err }
				return
			}
		}
		unlink_file(path) or { return err }
		return
	}
	if stat.mode & u32(0xf000) != u32(0x4000) { return error('not a directory: ${*path}') }
	os.rmdir_all(path.clone()) or {
		if is_missing_error(err.code()) { return }
		return err
	}
}
