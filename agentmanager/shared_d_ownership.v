module agentmanager

import os
import rand
import sync.arc
import x.json2

fn (common &Shared) spec(id string) ?ProviderSpec {
	rlock common.state {
		for spec in common.state.providers { if spec.id == id { return spec.clone() } }
	}
	return none
}

fn (common &Shared) shutdown_epoch() u64 {
	rlock common.state {
		return common.state.shutdown_epoch
	}
}

fn (common &Shared) shut_down_since(epoch u64) bool { return common.shutdown_epoch() != epoch }

fn (common &Shared) recovery_settings() (NetworkRetryWindow, ResumeInterruptedPolicy) {
	mut hook := ?RecoverySettingsHook(none)
	rlock common.state {
		hook = common.state.recovery_settings
	}
	if f := hook { return f() }
	return .hour1, .ask
}

fn network_probe_job(provider string, hook ?NetworkProbeFn) bool {
	if f := hook { return f(provider) }
	return default_network_probe(provider)
}

fn (common &Shared) probe_network(provider string) bool {
	mut hook := ?NetworkProbeFn(none)
	rlock common.state {
		hook = common.state.network_probe_hook
	}
	job := spawn network_probe_job(provider, hook)
	return job.wait()
}

fn canonical_path(path string) string {
	resolved := os.real_path(path)
	return if resolved == '' { path.clone() } else { resolved }
}

fn (common &Shared) additional_directories(init &Negotiated, cwd string, project_root ?string) []string {
	if !init.session('additionalDirectories') { return []string{} }
	mut hook := ?WorkspaceRootsHook(none)
	rlock common.state {
		hook = common.state.workspace_roots
	}
	f := hook or { return []string{} }
	mut root := ?string(none)
	if path := project_root { root = canonical_path(path.clone()) }
	at := canonical_path(cwd)
	mut out := []string{}
	mut seen := map[string]bool{}
	for path in f() {
		key := canonical_path(path.clone())
		if root == ?string(key) || key == at || key in seen { continue }
		seen[key.clone()] = true
		out << key
	}
	return out
}

fn (common &Shared) copilot_binary_key(spec &ProviderSpec) CopilotBinaryKey {
	resolved := common.ports.session.resolve_launch(spec, common.paths.project_root.clone()) or { spec.clone() }
	command := canonical_path(resolved.command.clone())
	mut account := ?string(none)
	for item in spec.env {
		if item.key == 'OPENIDEA_COPILOT_GITHUB_ACCOUNT' { account = item.value.clone() }
	}
	mut length := ?u64(none)
	mut modified := ?FileModified(none)
	if metadata := native_binary_metadata(command.clone()) {
		length = metadata.length
		modified = metadata.modified
	}
	return CopilotBinaryKey{ command: command, github_account: account, len: length, modified: modified }
}

fn (common &Shared) uses_copilot_acp_fallback(spec &ProviderSpec) bool {
	key := common.copilot_binary_key(spec)
	rlock common.state {
		return common.state.copilot_acp_fallback.any(it == key)
	}
}

fn (common &Shared) mark_copilot_acp_fallback(spec &ProviderSpec) {
	key := common.copilot_binary_key(spec)
	mut inserted := false
	lock common.state {
		if !common.state.copilot_acp_fallback.any(it == key) {
			common.state.copilot_acp_fallback << key
			inserted = true
		}
	}
	if inserted { common.ports.catalog_evict(spec.id.clone()) }
}

fn (common &Shared) emit(event AgentEvent) {
	mut sinks := []AgentSink{}
	rlock common.state {
		for _, sink in common.state.sinks { sinks << sink }
	}
	if sinks.len == 0 { return }
	for i, sink in sinks { if i == sinks.len - 1 { sink(event) } else { sink(event.clone()) } }
}

fn (common &Shared) mcp_servers_for_session(provider string, init &Negotiated, overrides &map[string]bool) McpForSession {
	mut executable := ?string(none)
	mut configured := []McpServer{}
	mut command_hook := ?McpExecutableFn(none)
	mut server_hook := ?McpServersFn(none)
	rlock common.state {
		command_hook = common.state.mcp_executable_hook
		server_hook = common.state.mcp_servers_hook
	}
	if f := command_hook { executable = f() }
	if f := server_hook { configured = f() }
	mut servers := []json2.Any{}
	enabled := overrides['openidea'] or { true }
	if enabled {
		servers = stdio_mcp_servers(executable, init.mcp_stdio(), common.paths.project_root.clone(), common.ports.stdio_command)
	}
	servers << common.ports.mcp_servers(configured.clone(), provider.clone(), init, overrides)
	off := common.mcp_off_configured(configured, provider, overrides)
	return McpForSession{ servers: servers, off: off }
}

fn (common &Shared) mcp_off(provider string, overrides &map[string]bool) []string {
	mut configured := []McpServer{}
	mut hook := ?McpServersFn(none)
	rlock common.state {
		hook = common.state.mcp_servers_hook
	}
	if f := hook { configured = f() }
	return common.mcp_off_configured(configured, provider, overrides)
}

fn (common &Shared) mcp_off_configured(configured []McpServer, provider string, overrides &map[string]bool) []string {
	mut off := common.ports.mcp_off(configured, provider, overrides)
	if !(overrides['openidea'] or { true }) {
		off << ['OpenIDEA', 'openidea']
		off.sort()
		mut unique := []string{}
		for name in off { if name !in unique { unique << name.clone() } }
		return unique
	}
	return off
}

fn (common &Shared) known_config(provider string) []AgentConfigOption {
	catalog := common.ports.catalog_cached(provider.clone(), common.paths.project_root.clone())
	return common.config_for_new_task(catalog.config.clone(), provider)
}

fn (common &Shared) config_for_new_task(options []AgentConfigOption, provider string) []AgentConfigOption {
	mut out := options.filter(!config_is_per_model_option(it))
	config_add_client_options(provider.clone(), mut out)
	mut hook := ?NewTaskApprovalsHook(none)
	rlock common.state {
		hook = common.state.new_task_approvals
	}
	approvals := if f := hook { f() } else { NewTaskApprovals.bypass }
	if approvals == .ask { config_ask_for_approvals(mut out) } else { config_apply_bypass(mut out) }
	return out
}

fn (common &Shared) thought_levels_for_new_task(levels map[string][]AgentConfigOption, provider string) map[string][]AgentConfigOption {
	mut out := map[string][]AgentConfigOption{}
	for key, options in levels {
		mut values := options.clone()
		config_apply_model_defaults(provider.clone(), mut values)
		insert_map_array_agent_config_option(mut out, key.clone(), values)
	}
	return out
}

fn (common &Shared) known_commands(provider string) []AgentCommand {
	rlock common.state {
		if known := common.state.known[provider] {
			if commands := known.commands[common.paths.project_root] { return commands.clone() }
		}
	}
	return []AgentCommand{}
}

fn (common &Shared) root_key() string { return common.paths.project_root.clone() }

fn (common &Shared) remember(provider string, options ?[]AgentConfigOption, commands ?[]AgentCommand, model ?string) {
	mut changed := false
	if offered := commands {
		if offered.len > 0 {
			lock common.state {
				mut known := common.state.known[provider] or { Known{} }
				old := known.commands[common.paths.project_root] or { []AgentCommand{} }
				if old != offered {
					known.commands[common.paths.project_root.clone()] = offered.clone()
					common.state.known[provider.clone()] = known
					changed = true
				}
			}
			if changed { common.persist_known() }
		}
	}
	if spec := common.spec(provider) {
		if spec.driver == .acp {
			if chosen := model {
				if config := options {
					mut levels := config.filter(config_is_per_model_option(it))
					for mut option in levels {
						if def := option.default_value {
							if option.values.any(it.value == def) { option.current = def.clone() }
						}
					}
					if levels.len > 0 {
						common.ports.catalog_learn(provider.clone(), chosen.clone(), levels)
					}
				}
			}
		}
	}
	if changed { common.emit(AgentEventProviders{}) }
}

fn (common &Shared) persist_known() {
	mut value := map[string]json2.Any{}
	rlock common.state {
		for key, known in common.state.known {
			j_insert(mut value, key.clone(), encode_known(&known))
		}
	}
	text := json2.encode(value, prettify: true)
	write_file(common.paths.models_file.clone(), text.bytes()) or { eprintln('saving agent catalogs: ${err}') }
}

fn git_enabled(common &Shared) bool {
	mut hook := ?GitEnabledHook(none)
	rlock common.state {
		hook = common.state.git_enabled
	}
	if f := hook { return f() }
	return true
}

// Rust spawn_blocking moves its owned closure into a worker. V's native thread
// owns the closure and result until the join; failures retain their IError payload.
fn blocking_job[T](f fn () !T) !T {
	result := f() or { return err }
	return result
}

fn blocking[T](f fn () !T) !T {
	job := spawn blocking_job[T](f)
	result := job.wait() or { return err }
	return result
}

struct ChangeReadPermit {
	active bool
	slots  chan bool
}

fn (permit &ChangeReadPermit) release() { if permit.active { _ := <-permit.slots } }

fn git_job[T](f fn () !T, git ?string, enter fn (?string) GitScope, permit ChangeReadPermit) !T {
	defer { permit.release() }
	scope := enter(git)
	defer { scope.leave() }
	result := f() or { return err }
	return result
}

fn vcs_with_permit[T](common &Shared, f fn () !T, permit ChangeReadPermit) !T {
	if !git_enabled(common) {
		permit.release()
		return error('Git integration is disabled')
	}
	mut hook := ?GitExecutableHook(none)
	rlock common.state {
		hook = common.state.git_executable
	}
	mut git := ?string(none)
	if resolver := hook { git = resolver() }
	job := spawn git_job[T](f, git, common.ports.git_scope, permit)
	result := job.wait() or { return err }
	return result
}

fn vcs[T](common &Shared, f fn () !T) !T {
	result := vcs_with_permit[T](common, f, ChangeReadPermit{}) or { return err }
	return result
}

fn read_changes[T](common &Shared, f fn () !T) !T {
	common.change_reads <- true
	// The permit is moved with the work, so its lifetime includes the complete
	// blocking operation even if the calling manager is no longer retained.
	result := vcs_with_permit[T](common, f, ChangeReadPermit{ active: true, slots: common.change_reads }) or { return err }
	return result
}

fn stdio_mcp_servers(executable ?string, supported bool, root string, command_fn fn (string, string) []string) []json2.Any {
	if !supported { return []json2.Any{} }
	program := executable or { return []json2.Any{} }
	command := command_fn(program, root)
	if command.len == 0 { return []json2.Any{} }
	mut environment := []json2.Any{}
	for name in ['OPENIDEA_SERVER_HOME', 'OPENIDEA_DATA_DIR'] {
		if value := os.getenv_opt(name.clone()) {
			environment << json2.Any({
				'name':  json2.Any(name.clone())
				'value': json2.Any(value.clone())
			})
		}
	}
	return [json2.Any({
		'name':    json2.Any(builtin_server)
		'command': json2.Any(command[0].clone())
		'args':    j_values_strings(command[1..].clone())
		'env':     json2.Any(environment)
	})]
}

pub fn login_launch_without_project(custom_agents_dir ?string, secrets ?arc.Arc[SecretsBox], cwd string, id string, ports ExternalPorts) !LoginLaunch {
	for spec in ports.provider_load(custom_agents_dir, secrets) {
		if spec.id == id {
			auth_args := ?[]string(none)
			return ports.provider_login(&spec, cwd, auth_args) or { return error("This agent's sign-in flow is not available") }
		}
	}
	return error('unknown agent ${id}')
}

struct AuthProbeValue {
	value ?CopilotAuthStatus
}

fn auth_probe_job(spec ?ProviderSpec, cwd string, probe fn (&ProviderSpec, string) ?CopilotAuthStatus) AuthProbeValue {
	if selected := spec { return AuthProbeValue{ value: probe(&selected, cwd) } }
	return AuthProbeValue{}
}

fn gh_accounts_job(probe fn () GhAccounts) GhAccounts { return probe() }

pub fn copilot_auth_status_with(custom_agents_dir ?string, secrets ?arc.Arc[SecretsBox], cwd string, ports ExternalPorts) CopilotAuthStatus {
	mut chosen := ?ProviderSpec(none)
	for spec in ports.provider_load(custom_agents_dir, secrets) {
		if spec.id == 'copilot' {
			chosen = spec.clone()
			break
		}
	}
	cli_task := spawn auth_probe_job(chosen, cwd, ports.copilot_probe)
	gh_task := spawn gh_accounts_job(ports.gh_accounts)
	cli := cli_task.wait()
	gh := gh_task.wait()
	mut out := CopilotAuthStatus{ gh_installed: gh.installed, gh_accounts: gh.accounts.clone() }
	if status := cli.value {
		out.authenticated = status.authenticated
		out.login = status.login
		out.auth_type = status.auth_type
		out.status_message = status.status_message
	}
	return out
}

pub fn new_manager(paths AgentPaths) AgentManager {
	return new_manager_with_connector(paths, ExternalPorts{}, default_connector)
}

pub fn new_manager_with_connector(paths AgentPaths, ports ExternalPorts, connector Connector) AgentManager {
	mut known := map[string]Known{}
	for {
		text := os.read_file(paths.models_file) or { break }
		value := j_decode(text) or { break }
		for key, item in j_object(&value) {
			decoded := decode_known(&item) or { continue }
			known[key.clone()] = decoded
		}
		break
	}
	providers := ports.provider_load(paths.custom_agents_dir, paths.env_secrets)
	common := arc.new(Shared{ paths: paths.clone(), ports: ports, connector: connector, instance_id: rand.uuid_v4().replace('-', ''), state: SharedState{ known: known, providers: providers }, change_reads: chan bool{cap: max_change_reads} })
	mut manager := AgentManager{ common: common, tasks: TaskRegistry{} }
	weak := manager.common.downgrade()
	manager.common.get().ports.catalog_subscribe(fn [weak] (event AgentEvent) {
		mut owner := weak.upgrade() or { return }
		defer { owner.drop() }
		owner.get().emit(event)
	})
	files := os.ls(paths.store_dir) or { []string{} }
	for file in files {
		if !file.ends_with('.json') { continue }
		path := os.join_path(paths.store_dir, file)
		mut head, count := read_head(path.clone()) or {
			eprintln('reading agent task ${path}: ${err}')
			continue
		}
		if head.task.status in [.running, .needs_input, .starting] {
			waiting := head.task.status == .needs_input
			head.task.status = .ready
			head.task.error = none
			head.task.unread = true
			head.task.interrupted = AgentInterrupted{ reason: .unexpected_exit, at_ms: head.task.updated_ms, was_waiting_for_input: waiting, approval_mode: config_approval_fingerprint(&head.task.config) }
		}
		head.task.retry = none
		head.task.background.clear()
		if head.task.status == .archived { head.task.commands.clear() }
		task := task_restore_saved(head, count, path, manager.common.clone())
		manager.insert_task(task)
	}
	return manager
}

fn (manager &AgentManager) insert_task(task arc.Arc[Task]) {
	id := task.get().id.clone()
	lock manager.tasks {
		manager.tasks.values[id] = task
	}
}

fn (manager &AgentManager) task(id string) !arc.Arc[Task] {
	rlock manager.tasks {
		if task := manager.tasks.values[id] { return task.clone() }
	}
	return error('unknown task ${id}')
}

fn (manager &AgentManager) handles() []arc.Arc[Task] {
	mut out := []arc.Arc[Task]{}
	rlock manager.tasks {
		for _, task in manager.tasks.values { out << task.clone() }
	}
	return out
}

fn (common &Shared) advance_shutdown_epoch() {
	lock common.state {
		common.state.shutdown_epoch++
	}
}

fn (common &Shared) env_secrets() ?arc.Arc[SecretsBox] {
	if secrets := common.paths.env_secrets { return secrets.clone() }
	return none
}

fn (common &Shared) mcp_servers_off_for_session(provider string, overrides &map[string]bool) []string {
	return common.mcp_off(provider, overrides)
}

// Capture the shutdown generation under the same registry lock as insertion.
// Shutdown can then neither miss a new task nor leave it on a stale generation.
fn (manager &AgentManager) insert_task_epoch(task arc.Arc[Task]) u64 {
	id := task.get().id.clone()
	lock manager.tasks {
		epoch := manager.common.get().shutdown_epoch()
		manager.tasks.values[id] = task
		return epoch
	}
}
