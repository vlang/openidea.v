module agenthost

import agentmanager
import agentmemory
import coresettings
import os
import x.json2

fn workspace_skill_roots(host &Host, root &string) []string {
	mut roots := [(*root).clone()]
	members := host.cell.get().services.cell.get().value.workspace(root) or { return roots }
	for member in members {
		mut found := false
		for existing in roots {
			if path_equal(&existing, &member) {
				found = true
				break
			}
		}
		if os.exists(member) && !found { roots << member.clone() }
	}
	return roots
}

fn skill_policies(value &map[string]coresettings.AgentSkillPolicy) map[string]agentmanager.AgentSkillPolicy {
	mut out := map[string]agentmanager.AgentSkillPolicy{}
	for k, v in value {
		out[k.clone()] = agentmanager.AgentSkillPolicy{ mode: agentmanager.AgentSkillMode(v.mode) }
	}
	return out
}

fn memory_settings(value &coresettings.AgentMemorySettings) agentmemory.AgentMemorySettings {
	mut providers := map[string]agentmemory.AgentProviderMemoryPolicy{}
	mut entries := map[string]agentmemory.AgentMemoryEntryPolicy{}
	for k, v in value.providers {
		providers[k.clone()] = agentmemory.AgentProviderMemoryPolicy{ auto_memory: agentmemory.AutoMemoryMode(v.auto_memory) }
	}
	for k, v in value.entries {
		entries[k.clone()] = agentmemory.AgentMemoryEntryPolicy{ mode: agentmemory.AgentMemoryMode(v.mode), agents: v.agents.clone() }
	}
	return agentmemory.AgentMemorySettings{ auto_memory: agentmemory.AutoMemoryMode(value.auto_memory), providers: providers, entries: entries }
}

fn host_skills_policy(host &Host, project &[]Project) agentmanager.SkillsPolicy {
	if project.len > 0 {
		p := &(*project)[0]
		root := p.root()
		global := p.cell.get().settings.layer(.global)
		workspace := p.cell.get().settings.layer(.project)
		trusted := p.trusted()
		return agentmanager.SkillsPolicy{ user: skill_policies(&global.agents.skills), workspace: skill_policies(&workspace.agents.skills), workspace_trusted: trusted, workspace_roots: workspace_skill_roots(host, &root), plugin_dirs: host.cell.get().services.cell.get().value.plugin_skill_dirs(root.clone(), trusted) }
	}
	global := host.cell.get().settings.effective()
	return agentmanager.SkillsPolicy{ user: skill_policies(&global.agents.skills), workspace_trusted: true, plugin_dirs: host.cell.get().services.cell.get().value.plugin_skill_dirs(none, true) }
}

fn host_memory_policy(host &Host, project &[]Project) agentmemory.MemoryPolicy {
	if project.len > 0 {
		p := &(*project)[0]
		root := p.root()
		global := p.cell.get().settings.layer(.global)
		workspace := p.cell.get().settings.layer(.project)
		return agentmemory.MemoryPolicy{ user: memory_settings(&global.agents.memory), workspace: memory_settings(&workspace.agents.memory), workspace_trusted: p.trusted(), workspace_roots: workspace_skill_roots(host, &root) }
	}
	global := host.cell.get().settings.effective()
	return agentmemory.MemoryPolicy{ user: memory_settings(&global.agents.memory), workspace_trusted: true }
}

fn skills_maps(host &Host, project &[]Project) (map[string]coresettings.AgentSkillPolicy, []map[string]coresettings.AgentSkillPolicy) {
	global := host.cell.get().settings.effective()
	mut workspace := []map[string]coresettings.AgentSkillPolicy{}
	if project.len > 0 {
		layer := (*project)[0].cell.get().settings.layer(.project)
		workspace << layer.agents.skills.clone()
	}
	return global.agents.skills.clone(), workspace
}

fn memory_settings_layers(host &Host, project &[]Project) (coresettings.AgentMemorySettings, []coresettings.AgentMemorySettings) {
	global := host.cell.get().settings.effective()
	mut workspace := []coresettings.AgentMemorySettings{}
	if project.len > 0 {
		layer := (*project)[0].cell.get().settings.layer(.project)
		workspace << layer.agents.memory.clone()
	}
	return global.agents.memory.clone(), workspace
}

fn persist_settings(host &Host, project &[]Project, scope McpScope, key &string, value json2.Any, missing &string) ! {
	event := HostEvent{ kind: .settings_changed, key: (*key).clone() }
	if scope == .user {
		host.cell.get().settings.set(.global, key, value) or { return err }
		mut projects := host.projects()
		defer { drop_owned(projects) }
		for p in projects {
			p.cell.get().settings.reload()
			p.cell.get().manager.get().notify_mcp_servers_changed()
			host.cell.get().services.cell.get().value.emit(&p.cell.get().config.window, &event)
		}
	} else {
		if project.len == 0 { return failure(.invalid_input, (*missing).clone()) }
		p := &(*project)[0]
		p.cell.get().settings.set(.project, key, value) or { return err }
		p.cell.get().manager.get().notify_mcp_servers_changed()
		host.cell.get().services.cell.get().value.emit(&p.cell.get().config.window, &event)
	}
}

fn persist_skills_map(host &Host, project &[]Project, scope McpScope, value &map[string]coresettings.AgentSkillPolicy) ! {
	mut payload := null_json()
	if value.len > 0 {
		mut object := map[string]json2.Any{}
		for key, policy in value {
			object[key.clone()] = coresettings.encode_agent_skill_policy(policy)
		}
		payload = json2.Any(object)
	}
	persist_settings(host, project, scope, 'agents.skills'.to_owned(), payload, 'Open a project to configure workspace skills'.to_owned()) or { return err }
}

fn is_default_memory_settings(settings &coresettings.AgentMemorySettings) bool {
	return settings.auto_memory == .inherit && settings.providers.len == 0 && settings.entries.len == 0
}

fn persist_memory_settings(host &Host, project &[]Project, scope McpScope, settings &coresettings.AgentMemorySettings) ! {
	value := if is_default_memory_settings(settings) {
		null_json()
	} else {
		coresettings.encode_agent_memory_settings(settings)
	}
	persist_settings(host, project, scope, 'agents.memory'.to_owned(), value, 'Open a project to configure workspace memory'.to_owned()) or { return err }
}

fn resolved_skills(host &Host, project &[]Project) []agentmanager.AgentSkillState {
	policy := host_skills_policy(host, project)
	entries := agentmanager.discover_skills_with_plugins(&policy.workspace_roots, host.cell.get().config.system_home_copy(), &policy.plugin_dirs)
	return agentmanager.resolve_skills(entries, &map[string]agentmanager.AgentSkillMode{}, &policy.workspace, &policy.user, policy.workspace_trusted)
}

fn current_memory_catalog(host &Host, project &[]Project) !agentmemory.AgentMemoryCatalog {
	policy := host_memory_policy(host, project)
	home := host.cell.get().config.home_copy()
	entries := discover_memory_entries(&policy.workspace_roots, home)
	return resolve_memory_catalog(entries, &policy, host.cell.get().config.home_copy())
}

fn notify_all(host &Host, key &string) {
	event := HostEvent{ kind: .settings_changed, key: (*key).clone() }
	mut projects := host.projects()
	defer { drop_owned(projects) }
	for p in projects {
		p.cell.get().manager.get().notify_mcp_servers_changed()
		host.cell.get().services.cell.get().value.emit(&p.cell.get().config.window, &event)
	}
}

pub fn agent_skills_list(host &Host, window &string) ![]agentmanager.AgentSkillState {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	return resolved_skills(host, &project)
}

fn change_skill_policy(mut policies map[string]coresettings.AgentSkillPolicy, name &string, mode coresettings.AgentSkillMode) bool {
	if mode == .auto {
		changed := *name in policies
		policies.delete(*name)
		return changed
	}
	changed := *name !in policies || policies[*name].mode != mode
	policies[(*name).clone()] = coresettings.AgentSkillPolicy{ mode: mode }
	return changed
}

pub fn agent_skills_set_mode(host &Host, window &string, name string, scope McpScope, mode coresettings.AgentSkillMode) ![]agentmanager.AgentSkillState {
	clean := rust_trim(name.clone())
	if clean.len == 0 { return failure(.invalid_input, 'a skill needs a name'.to_owned()) }
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	mut user, mut workspace := skills_maps(host, &project)
	if scope == .user {
		if change_skill_policy(mut user, &clean, mode) {
			persist_skills_map(host, &[]Project{}, scope, &user) or { return err }
		}
	} else {
		if workspace.len == 0 {
			return failure(.invalid_input, 'Open a project to configure workspace skills'.to_owned())
		}
		if change_skill_policy(mut workspace[0], &clean, mode) {
			updated := workspace[0].clone()
			persist_skills_map(host, &project, scope, &updated) or { return err }
		}
	}
	return resolved_skills(host, &project)
}

pub fn agent_skills_browse(host &Host, source string, request u64) !RemoteSkillBrowseResult {
	cancel := host.begin_request(request)
	query := RemoteSkillRequest{ op: .browse, search_path: host.cell.get().config.search_path.clone(), source: source }
	result := host.cell.get().services.cell.get().value.remote_skill(&query, &cancel) or {
		host.end_request(request)
		return err
	}
	host.end_request(request)
	return result.browse.clone()
}

pub fn agent_skills_preview(host &Host, window &string, owner string, repo string, git_ref string, subpath string, request u64) !RemoteSkillPreview {
	cancel := host.begin_request(request)
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	query := RemoteSkillRequest{ op: .preview, search_path: host.cell.get().config.search_path.clone(), owner: owner, repo: repo, git_ref: git_ref, subpath: subpath, home: host.cell.get().config.system_home_copy(), workspace: project_root(&project) }
	result := host.cell.get().services.cell.get().value.remote_skill(&query, &cancel) or {
		host.end_request(request)
		return err
	}
	host.end_request(request)
	return result.preview.clone()
}

pub fn agent_skills_install(host &Host, window &string, input InstallRemoteSkillRequest, request u64) ![]agentmanager.AgentSkillState {
	mut project := host.optional_project(window)
	defer { drop_owned(project) }
	if input.scope == .workspace { host.require_trust(window) or { return err } }
	query := RemoteSkillRequest{ op: .install, search_path: host.cell.get().config.search_path.clone(), home: host.cell.get().config.system_home_copy(), workspace: project_root(&project), input: input }
	cancel := host.begin_request(request)
	host.cell.get().services.cell.get().value.remote_skill(&query, &cancel) or {
		host.end_request(request)
		return err
	}
	host.end_request(request)
	notify_all(host, 'agents.skills'.to_owned())
	return resolved_skills(host, &project)
}
