module agenthost

import agentmanager
import coresettings
import os

// Explicit disconnected adapters for unselected imports; applications replace
// this context with their registry, secrets, approvals, PTY and network services.
pub struct UnconnectedImports {}

pub fn (_ &UnconnectedImports) registry_list(paths &RegistryPaths, cancel &CancellationToken) !AgentRegistry {
	return failure(.unavailable, 'agenthost imported service registry_list is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) registry_install(paths &RegistryPaths, id &string, public_npm_fallback bool, cancel &CancellationToken, report &InstallReporter) ! {
	return failure(.unavailable, 'agenthost imported service registry_install is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) registry_remove(paths &RegistryPaths, id &string) ! {
	return failure(.unavailable, 'agenthost imported service registry_remove is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) mark_updates(paths &RegistryPaths, providers []agentmanager.AgentProvider) []agentmanager.AgentProvider {
	return providers
}

pub fn (_ &UnconnectedImports) hermes_root(home ?string) ?string { return none }

pub fn (_ &UnconnectedImports) hermes_labeled_profiles(root &string) []HermesProfile {
	return []HermesProfile{}
}

pub fn (_ &UnconnectedImports) refresh_models(manager &agentmanager.AgentManager, provider &string, force bool, model ?string) !agentmanager.AgentModelCatalog {
	return failure(.unavailable, 'agenthost imported service refresh_models is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) preview_copilot_models(manager &agentmanager.AgentManager, account &string, model ?string) !agentmanager.AgentModelCatalog {
	return failure(.unavailable, 'agenthost imported service preview_copilot_models is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) cli_update(manager &agentmanager.AgentManager, provider &string, offer &[]AgentCliOffer, cancel &CancellationToken) !AgentCliUpdateResult {
	return failure(.unavailable, 'agenthost imported service cli_update is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) gh_login_launch() !agentmanager.LoginLaunch {
	return failure(.unavailable, 'agenthost imported service gh_login_launch is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) apply_output_rate(window &string) {}

pub fn (_ &UnconnectedImports) terminal_spawn(options &TerminalOptions, group &string, window &string, reporter LoginReporter) !TerminalInfo {
	return failure(.unavailable, 'agenthost imported service terminal_spawn is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) host_var(cwd &string, key &string) string { return os.getenv(*key) }

pub fn (_ &UnconnectedImports) workspace(root &string) ![]string {
	return failure(.unavailable, 'agenthost imported service workspace is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) plugin_skill_dirs(root ?string, trusted bool) []string {
	return []string{}
}

pub fn (_ &UnconnectedImports) secret_get(key &string) ?string { return none }

pub fn (_ &UnconnectedImports) secret_set(key &string, value &string) !Kept {
	return failure(.unavailable, 'agenthost imported service secret_set is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) secret_delete(key &string) {}

pub fn (_ &UnconnectedImports) secret_keys(prefix &string) []string { return []string{} }

pub fn (_ &UnconnectedImports) approved(root &string, name &string, server &coresettings.AgentMcpServer) bool {
	return false
}

pub fn (_ &UnconnectedImports) approve(root &string, name &string, server &coresettings.AgentMcpServer) ! {
	return failure(.unavailable, 'agenthost imported service approve is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) mcp_edit(edit &McpEdit, root ?string, mut user McpServerMap, mut workspace McpServerMap) ![]string {
	return failure(.unavailable, 'agenthost imported service mcp_edit is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) mcp_discover(home ?string, root ?string) []agentmanager.McpExternalSource {
	return []agentmanager.McpExternalSource{}
}

pub fn (_ &UnconnectedImports) mcp_stdio(server &coresettings.AgentMcpServer, cwd &string) agentmanager.McpProbeResult {
	return agentmanager.McpProbeResult{ error: 'MCP stdio probe import is not connected' }
}

pub fn (_ &UnconnectedImports) http_client(headers &map[string]string, timeout_ms u64) !HttpClient {
	return failure(.unavailable, 'agenthost imported service http_client is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) remote_skill(request &RemoteSkillRequest, cancel &CancellationToken) !RemoteSkillReply {
	return failure(.unavailable, 'agenthost imported service remote_skill is not connected'.to_owned())
}

pub fn (_ &UnconnectedImports) emit(window &string, event &HostEvent) {}

pub fn (_ &UnconnectedImports) warning(message &string) { eprintln(*message) }
