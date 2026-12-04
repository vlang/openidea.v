module agenthost

import agentmanager
import os

const remote_session_env_vars = ['SSH_CONNECTION', 'SSH_CLIENT', 'SSH_TTY', 'CODESPACES',
	'REMOTE_CONTAINERS']

fn optional_string(value ?&string) ?string {
	if s := value { return s.clone() }
	return none
}

fn nonempty_env(env &map[string]string, host_values &map[string]string, key &string) bool {
	return (*env)[*key].len > 0 || (*host_values)[*key].len > 0
}

pub fn prepare_login_launch_env(is_remote bool, target_is_gh bool, mut env map[string]string, host_values &map[string]string) {
	if target_is_gh && !nonempty_env(env, host_values, 'GLAMOUR_STYLE'.to_owned()) {
		env['GLAMOUR_STYLE'] = 'notty'
	}
	if !is_remote { return }
	mut remote := false
	for key in remote_session_env_vars {
		if nonempty_env(env, host_values, &key) {
			remote = true
			break
		}
	}
	if !remote { env['REMOTE_CONTAINERS'] = '1' }
	if target_is_gh && !nonempty_env(env, host_values, 'GH_BROWSER'.to_owned()) && !nonempty_env(env, host_values, 'BROWSER'.to_owned()) {
		env['GH_BROWSER'] = 'true'
	}
}

fn apply_remote_login_env(host &Host, cwd &string, target_is_gh bool, mut launch agentmanager.LoginLaunch) {
	root := if os.is_dir(*cwd) { (*cwd).clone() } else { fallback_cwd(host) }
	mut values := map[string]string{}
	for key in ['SSH_CONNECTION', 'SSH_CLIENT', 'SSH_TTY', 'CODESPACES', 'REMOTE_CONTAINERS',
		'GLAMOUR_STYLE', 'GH_BROWSER', 'BROWSER'] {
		values[key.clone()] = host.cell.get().services.cell.get().value.host_var(&root, &key)
	}
	mut env := map[string]string{}
	for pair in launch.env { env[pair.key.clone()] = pair.value.clone() }
	prepare_login_launch_env(host.cell.get().config.is_remote, target_is_gh, mut env, &values)
	launch.env = []agentmanager.KeyValue{}
	mut keys := env.keys()
	keys.sort()
	for key in keys {
		launch.env << agentmanager.KeyValue{ key: key.clone(), value: env[key].clone() }
	}
}

fn spawn_login_pty(host &Host, window &string, cwd string, launch agentmanager.LoginLaunch, cols u16, rows u16, on_event LoginChannel) !TerminalInfo {
	host.cell.get().services.cell.get().value.apply_output_rate(window)
	root := if os.is_dir(cwd) { cwd.clone() } else { fallback_cwd(host) }
	mut env := map[string]string{}
	for pair in launch.env { env[pair.key.clone()] = pair.value.clone() }
	options := TerminalOptions{
		cwd:               root
		shell:             launch.program.clone()
		args:              launch.args.clone()
		env:               env
		cols:              if cols == 0 {
			80
		} else {
			cols
		}
		rows:              if rows == 0 { 20 } else { rows }
		shell_integration: false
	}
	group := 'agent-login:${*window}'
	return host.cell.get().services.cell.get().value.terminal_spawn(&options, &group, window, LoginReporter{ on_event: on_event }) or { return err }
}

pub fn agent_login_spawn(host &Host, window &string, id string, cols u16, rows u16, on_event LoginChannel) !TerminalInfo {
	host.require_trust_if_project(window) or { return err }
	mut roots := []string{}
	mut launches := []agentmanager.LoginLaunch{}
	if mut p := host.project(window) {
		roots << p.root()
		launches << p.cell.get().manager.get().login_launch(id) or {
			p.drop()
			return err
		}
		p.drop()
	} else {
		cwd := fallback_cwd(host)
		launches << agentmanager.login_launch_without_project(os.join_path(host.cell.get().config.config_dir, 'agents'.to_owned()), none, cwd.clone(), id, host.cell.get().config.ports) or { return err }
		roots << cwd
	}
	mut launch := launches[0].clone()
	cwd := roots[0].clone()
	apply_remote_login_env(host, &cwd, false, mut launch)
	return spawn_login_pty(host, window, roots[0].clone(), launch, cols, rows, on_event) or { return err }
}

pub fn agent_gh_login_spawn(host &Host, window &string, cols u16, rows u16, on_event LoginChannel) !TerminalInfo {
	host.require_trust_if_project(window) or { return err }
	mut cwd := fallback_cwd(host)
	if mut p := host.project(window) {
		cwd = p.root()
		p.drop()
	}
	mut launch := host.cell.get().services.cell.get().value.gh_login_launch() or { return err }
	apply_remote_login_env(host, &cwd, true, mut launch)
	return spawn_login_pty(host, window, cwd, launch, cols, rows, on_event) or { return err }
}

pub fn agent_copilot_auth_status(host &Host, window &string) !agentmanager.CopilotAuthStatus {
	host.require_trust_if_project(window) or { return err }
	if mut p := host.project(window) {
		result := p.cell.get().manager.get().copilot_auth_status()
		p.drop()
		return result
	}
	return agentmanager.copilot_auth_status_with(os.join_path(host.cell.get().config.config_dir, 'agents'.to_owned()), none, fallback_cwd(host), host.cell.get().config.ports)
}

pub fn agent_providers(host &Host, window &string) ![]agentmanager.AgentProvider {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	paths := registry_paths(host)
	return host.cell.get().services.cell.get().value.mark_updates(&paths, p.cell.get().manager.get().providers())
}

pub fn agent_hermes_profiles(host &Host, window &string) ![]HermesProfile {
	host.require_trust(window) or { return err }
	if root := host.cell.get().services.cell.get().value.hermes_root(host.cell.get().config.system_home_copy()) {
		return host.cell.get().services.cell.get().value.hermes_labeled_profiles(&root)
	}
	return []HermesProfile{}
}

pub fn agent_refresh_models(host &Host, window &string, provider string, force bool, model ?string) !agentmanager.AgentModelCatalog {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return host.cell.get().services.cell.get().value.refresh_models(p.cell.get().manager.get(), &provider, force, model) or { return err }
}

pub fn agent_preview_copilot_models(host &Host, window &string, account string, model ?string) !agentmanager.AgentModelCatalog {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return host.cell.get().services.cell.get().value.preview_copilot_models(p.cell.get().manager.get(), &account, model) or { return err }
}

pub fn registry_paths(host &Host) RegistryPaths {
	return RegistryPaths{ agents_dir: os.join_path(host.cell.get().config.config_dir, 'agents'.to_owned()), tools_dir: os.join_path(host.cell.get().config.local_data_dir, 'agents'.to_owned(), 'tools'.to_owned()), cache_file: os.join_path(host.cell.get().config.local_data_dir, 'agents'.to_owned(), 'registry.json'.to_owned()) }
}
