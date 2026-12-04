module agentmemory

import os

fn lookup_entry_policy(policies &map[string]AgentMemoryEntryPolicy, id &string) ?AgentMemoryEntryPolicy {
	if policy := policies[*id] { return policy.clone() }
	mut keys := policies.keys()
	keys.sort()
	for key in keys {
		if key.to_lower_ascii() == id.to_lower_ascii() {
			if selected := policies[key] { return selected.clone() }
		}
	}
	return none
}

fn lookup_session_entry(policies &map[string]AgentMemoryMode, id &string) ?AgentMemoryMode {
	if policy := policies[*id] { return policy }
	mut keys := policies.keys()
	keys.sort()
	for key in keys { if key.to_lower_ascii() == id.to_lower_ascii() { return policies[key] } }
	return none
}

pub fn resolve_entries(entries []AgentMemoryEntry, session ?&AgentMemoryOverrides, policy &MemoryPolicy) []AgentMemoryState {
	mut out := []AgentMemoryState{cap: entries.len}
	for index in 0 .. entries.len {
		entry := &entries[index]
		if entry.source.is_workspace() && !policy.workspace_trusted {
			out << AgentMemoryState{ entry: entry.clone(), mode: .off, origin: .trust }
			continue
		}
		mut ws := []AgentMemoryEntryPolicy{}
		if selected := lookup_entry_policy(&policy.workspace.entries, &entry.id) {
			if policy.workspace_trusted || selected.mode == .off { ws << selected.clone() }
		}
		mut user := []AgentMemoryEntryPolicy{}
		if selected := lookup_entry_policy(&policy.user.entries, &entry.id) {
			user << selected.clone()
		}
		mut agents := []string{}
		if ws.len > 0 && ws[0].agents.len > 0 {
			agents = ws[0].agents.clone()
		} else if user.len > 0 && user[0].agents.len > 0 {
			agents = user[0].agents.clone()
		}
		mut mode := AgentMemoryMode.auto
		mut origin := AgentMemoryOrigin.none
		if user.len > 0 {
			mode = user[0].mode
			origin = .user
		}
		if ws.len > 0 {
			mode = ws[0].mode
			origin = .workspace
		}
		if overrides := session {
			if selected := lookup_session_entry(&overrides.entries, &entry.id) {
				mode = selected
				origin = .session
			}
		}
		out << AgentMemoryState{ entry: entry.clone(), mode: mode, agents: agents.clone(), origin: origin }
	}
	return out.clone()
}

pub fn resolve_global_auto_memory(session ?&AgentMemoryOverrides, policy &MemoryPolicy) (AutoMemoryMode, AgentMemoryOrigin) {
	if overrides := session {
		if mode := overrides.auto_memory { return mode, .session }
	}
	ws_mode := policy.workspace.auto_memory
	if ws_mode != .inherit && (policy.workspace_trusted || ws_mode == .off) {
		return ws_mode, .workspace
	}
	if policy.user.auto_memory != .inherit { return policy.user.auto_memory, .user }
	return .inherit, .none
}

pub fn resolve_provider_auto_memory(provider &string, session ?&AgentMemoryOverrides, policy &MemoryPolicy) (AutoMemoryMode, AgentMemoryOrigin) {
	if overrides := session {
		if mode := overrides.auto_memory { return mode, .session }
	}
	key := normalize_provider_id(provider)
	if provider_policy := policy.workspace.providers[key] {
		if provider_policy.auto_memory != .inherit && (policy.workspace_trusted || provider_policy.auto_memory == .off) {
			return provider_policy.auto_memory, .workspace
		}
	}
	if policy.workspace.auto_memory != .inherit && (policy.workspace_trusted || policy.workspace.auto_memory == .off) {
		return policy.workspace.auto_memory, .workspace
	}
	if provider_policy := policy.user.providers[key] {
		if provider_policy.auto_memory != .inherit { return provider_policy.auto_memory, .user }
	}
	if policy.user.auto_memory != .inherit { return policy.user.auto_memory, .user }
	return .inherit, .none
}

fn stats_for(states &[]AgentMemoryState, source AgentMemorySource) (u32, u32) {
	mut count := u32(0)
	mut tokens := u32(0)
	for index in 0 .. states.len {
		state := &(*states)[index]
		if state.entry.source == source {
			count++
			if state.mode != .off {
				wide := u64(tokens) + u64(state.entry.approx_tokens)
				tokens = if wide > u64(0xffffffff) { u32(0xffffffff) } else { u32(wide) }
			}
		}
	}
	return count, tokens
}

fn build_provider_statuses(states &[]AgentMemoryState, session ?&AgentMemoryOverrides, policy &MemoryPolicy, home ?&string) []AgentAutoMemoryStatus {
	claude_notes, claude_tokens := stats_for(states, .claude_auto)
	codex_notes, codex_tokens := stats_for(states, .codex_auto)
	hermes_notes, hermes_tokens := stats_for(states, .hermes_auto)
	claude_mode, claude_origin := resolve_provider_auto_memory('claude'.to_owned(), session, policy)
	codex_mode, codex_origin := resolve_provider_auto_memory('codex'.to_owned(), session, policy)
	copilot_mode, copilot_origin := resolve_provider_auto_memory('copilot'.to_owned(), session, policy)
	hermes_initial_mode, hermes_origin := resolve_provider_auto_memory('hermes'.to_owned(), session, policy)
	acp_mode, acp_origin := resolve_provider_auto_memory('acp'.to_owned(), session, policy)
	mut claude_dir := ?string(none)
	mut codex_dir := ?string(none)
	mut copilot_dir := ?string(none)
	mut hermes_dir := ?string(none)
	mut codex_rollouts := u32(0)
	mut hermes_mode := hermes_initial_mode
	if base := home {
		claude_home := os.join_path(base.clone(), '.claude')
		dirs := claude_auto_memory_dirs(&claude_home, base, &policy.workspace_roots)
		if dirs.len > 0 {
			claude_dir = dirs[0].clone()
		} else if policy.workspace_roots.len > 0 {
			claude_dir = os.join_path(claude_home, 'projects', claude_escape(&policy.workspace_roots[0]), 'memory')
		}
		codex_home := os.join_path(base.clone(), '.codex')
		codex_path := active_codex_memory_dir(&codex_home) or { os.join_path(codex_home, 'memories') }
		rollouts := os.join_path(codex_path, 'rollout_summaries')
		codex_rollouts = u32(markdown_files(&rollouts, 1).len)
		codex_dir = codex_path.clone()
		copilot_dir = os.join_path(base.clone(), '.copilot')
	}
	if root := hermes_root(home) {
		hermes_dir = os.join_path(root, 'memories')
		if hermes_mode == .inherit {
			if configured := read_hermes_config_memory_mode(&root) { hermes_mode = configured }
		}
	}
	return [
		AgentAutoMemoryStatus{ provider: 'claude', label: 'Claude Code', mode: claude_mode, origin: claude_origin, note_count: claude_notes, approx_tokens: claude_tokens, storage_path: claude_dir, supports_auto_control: true, supports_file_exclusion: true, supports_reset: true },
		AgentAutoMemoryStatus{ provider: 'codex', label: 'Codex', mode: codex_mode, origin: codex_origin, note_count: codex_notes, rollout_count: codex_rollouts, approx_tokens: codex_tokens, storage_path: codex_dir, supports_auto_control: true, supports_reset: true },
		AgentAutoMemoryStatus{ provider: 'copilot', label: 'GitHub Copilot', mode: copilot_mode, origin: copilot_origin, storage_path: copilot_dir, supports_auto_control: true },
		AgentAutoMemoryStatus{ provider: 'hermes', label: 'Hermes Agent', mode: hermes_mode, origin: hermes_origin, note_count: hermes_notes, approx_tokens: hermes_tokens, storage_path: hermes_dir, supports_auto_control: true, supports_reset: true },
		AgentAutoMemoryStatus{ provider: 'acp', label: 'Cursor / Gemini / ACP', mode: acp_mode, origin: acp_origin },
	]
}

pub fn resolve_catalog(entries []AgentMemoryEntry, session ?&AgentMemoryOverrides, policy &MemoryPolicy, home ?&string) AgentMemoryCatalog {
	resolved := resolve_entries(entries, session, policy)
	auto_memory, origin := resolve_global_auto_memory(session, policy)
	providers := build_provider_statuses(&resolved, session, policy, home)
	return AgentMemoryCatalog{ entries: resolved.clone(), providers: providers.clone(), auto_memory: auto_memory, auto_memory_origin: origin }
}
