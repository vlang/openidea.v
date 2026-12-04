module agenthost

import agentmemory
import coresettings

pub fn agent_memory_list(host &Host, window &string) !agentmemory.AgentMemoryCatalog {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	return current_memory_catalog(host, &project) or { return err }
}

fn apply_memory_mode(mut layer coresettings.AgentMemorySettings, id &string, mode coresettings.AgentMemoryMode, agents &[]string) bool {
	if mode == .auto && agents.len == 0 {
		changed := *id in layer.entries
		layer.entries.delete(*id)
		return changed
	}
	next := coresettings.AgentMemoryEntryPolicy{ mode: mode, agents: (*agents).clone() }
	changed := *id !in layer.entries || layer.entries[*id] != next
	layer.entries[(*id).clone()] = next
	return changed
}

pub fn agent_memory_set_mode(host &Host, window &string, id string, scope McpScope, mode coresettings.AgentMemoryMode, agents []string) !agentmemory.AgentMemoryCatalog {
	clean := rust_trim(id.clone())
	if clean.len == 0 { return failure(.invalid_input, 'a memory entry needs an id'.to_owned()) }
	mut clean_agents := []string{}
	for agent in agents {
		name := rust_trim(agent.clone())
		if name.len > 0 { clean_agents << name }
	}
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	mut user, mut workspace := memory_settings_layers(host, &project)
	if scope == .user {
		if apply_memory_mode(mut user, &clean, mode, &clean_agents) {
			persist_memory_settings(host, &[]Project{}, scope, &user) or { return err }
		}
	} else {
		if workspace.len == 0 {
			return failure(.invalid_input, 'Open a project to configure workspace memory'.to_owned())
		}
		if apply_memory_mode(mut workspace[0], &clean, mode, &clean_agents) {
			updated := workspace[0].clone()
			persist_memory_settings(host, &project, scope, &updated) or { return err }
		}
	}
	return current_memory_catalog(host, &project) or { return err }
}

fn apply_memory_auto(mut layer coresettings.AgentMemorySettings, provider &[]string, mode coresettings.AutoMemoryMode) bool {
	if provider.len == 0 {
		changed := layer.auto_memory != mode
		layer.auto_memory = mode
		return changed
	}
	key := (*provider)[0]
	if mode == .inherit {
		changed := key in layer.providers
		layer.providers.delete(key)
		return changed
	}
	next := coresettings.AgentProviderMemoryPolicy{ auto_memory: mode }
	changed := key !in layer.providers || layer.providers[key] != next
	layer.providers[key.clone()] = next
	return changed
}

pub fn agent_memory_set_auto(host &Host, window &string, scope McpScope, provider ?string, mode coresettings.AutoMemoryMode) !agentmemory.AgentMemoryCatalog {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	mut user, mut workspace := memory_settings_layers(host, &project)
	mut key := []string{}
	if value := provider {
		trimmed := rust_trim(value.clone())
		if trimmed.len > 0 { key << agentmemory.normalize_provider_id(&trimmed) }
	}
	if scope == .user {
		if apply_memory_auto(mut user, &key, mode) {
			persist_memory_settings(host, &[]Project{}, scope, &user) or { return err }
		}
	} else {
		if workspace.len == 0 {
			return failure(.invalid_input, 'Open a project to configure workspace memory'.to_owned())
		}
		if apply_memory_auto(mut workspace[0], &key, mode) {
			updated := workspace[0].clone()
			persist_memory_settings(host, &project, scope, &updated) or { return err }
		}
	}
	return current_memory_catalog(host, &project) or { return err }
}

pub fn agent_memory_create(host &Host, window &string, input agentmemory.CreateAgentMemoryInput) !agentmemory.AgentMemoryCatalog {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	if input.scope == .workspace { host.require_trust(window) or { return err } }
	root := project_root(&project)
	home := host.cell.get().config.home_copy()
	create_memory_file(&input, root, home) or { return failure(.invalid_input, err.msg()) }
	notify_all(host, 'agents.memory'.to_owned())
	return current_memory_catalog(host, &project) or { return err }
}

pub fn agent_memory_promote(host &Host, window &string, input agentmemory.PromoteAgentMemoryInput) !agentmemory.AgentMemoryCatalog {
	host.require_trust(window) or { return err }
	mut project := [host.project(window) or { return err }]
	defer { drop_owned(project) }
	root := project[0].root()
	roots := workspace_skill_roots(host, &root)
	home := host.cell.get().config.home_copy()
	entries := discover_memory_entries(&roots, home)
	agentmemory.promote_memory(&input, &entries, &root) or { return failure(.invalid_input, err.msg()) }
	notify_all(host, 'agents.memory'.to_owned())
	return current_memory_catalog(host, &project) or { return err }
}

pub fn agent_memory_delete(host &Host, window &string, id string) !agentmemory.AgentMemoryCatalog {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	if id.starts_with('workspace::'.to_owned()) { host.require_trust(window) or { return err } }
	roots := if project.len > 0 {
		workspace_skill_roots(host, &project[0].cell.get().config.root)
	} else {
		[]string{}
	}
	home := host.cell.get().config.home_copy()
	entries := discover_memory_entries(&roots, home)
	agentmemory.delete_memory(&id, &entries) or { return failure(.invalid_input, err.msg()) }
	notify_all(host, 'agents.memory'.to_owned())
	return current_memory_catalog(host, &project) or { return err }
}

pub fn agent_memory_reset_provider(host &Host, window &string, provider string) !agentmemory.AgentMemoryCatalog {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	roots := if project.len > 0 {
		workspace_skill_roots(host, &project[0].cell.get().config.root)
	} else {
		[]string{}
	}
	home := host.cell.get().config.home_copy()
	reset_memory_files(&provider, &roots, home) or { return failure(.invalid_input, err.msg()) }
	notify_all(host, 'agents.memory'.to_owned())
	return current_memory_catalog(host, &project) or { return err }
}

fn discover_memory_entries(roots &[]string, home ?string) []agentmemory.AgentMemoryEntry {
	if path := home { return agentmemory.discover_memories(roots, &path) }
	return agentmemory.discover_memories(roots, none)
}

fn resolve_memory_catalog(entries []agentmemory.AgentMemoryEntry, policy &agentmemory.MemoryPolicy, home ?string) agentmemory.AgentMemoryCatalog {
	if path := home { return agentmemory.resolve_catalog(entries, none, policy, &path) }
	return agentmemory.resolve_catalog(entries, none, policy, none)
}

fn reset_memory_files(provider &string, roots &[]string, home ?string) !u32 {
	if path := home {
		return agentmemory.reset_provider_memory(provider, roots, &path) or { return err }
	}
	return agentmemory.reset_provider_memory(provider, roots, none) or { return err }
}

fn create_memory_file(input &agentmemory.CreateAgentMemoryInput, root ?string, home ?string) !string {
	if path := root { return create_memory_in(input, &path, home) or { return err } }
	return create_memory_in(input, none, home) or { return err }
}

fn create_memory_in(input &agentmemory.CreateAgentMemoryInput, root ?&string, home ?string) !string {
	if path := home { return agentmemory.create_memory(input, root, &path) or { return err } }
	return agentmemory.create_memory(input, root, none) or { return err }
}
