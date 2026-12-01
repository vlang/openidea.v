module agentmanager

import os
import rand
import sync.arc

pub fn (manager &AgentManager) subscribe_as(subscriber string, sink AgentSink) []AgentTask {
	common := manager.common.get()
	lock common.state {
		common.state.sinks[subscriber] = sink
	}
	mut tasks := []AgentTask{}
	for owner in manager.handles() {
		task := owner.get()
		rlock task.state {
			tasks << task.state.snapshot()
		}
	}
	tasks.sort(a.updated_ms > b.updated_ms)
	return tasks
}

pub fn (manager &AgentManager) unsubscribe(subscriber string) {
	common := manager.common.get()
	lock common.state {
		common.state.sinks.delete(subscriber)
	}
}

pub fn (manager &AgentManager) has_live_work() bool {
	for owner in manager.handles() {
		task := owner.get()
		rlock task.state {
			if task.state.busy || task.state.background_tasks.len > 0 || task.state.task.status in [
				.starting,
				.running,
				.needs_input,
			] {
				return true
			}
		}
	}
	return false
}

pub fn (manager &AgentManager) instance_id() string {
	return manager.common.get().instance_id.clone()
}

pub fn (manager &AgentManager) worktrees_dir() string {
	return manager.common.get().paths.worktrees_dir.clone()
}

pub fn (manager &AgentManager) providers() []AgentProvider {
	common := manager.common.get()
	fresh := common.ports.provider_load(common.paths.custom_agents_dir, common.paths.env_secrets)
	mut in_use := map[string]bool{}
	for owner in manager.handles() {
		task := owner.get()
		rlock task.state {
			in_use[task.state.task.provider.clone()] = true
		}
	}
	mut result := []AgentProvider{}
	for spec in fresh {
		if common.ports.provider_unlisted(&spec) && spec.id !in in_use { continue }
		mut p := common.ports.provider_describe(&spec, common.paths.project_root.clone())
		mut auth := ?[]string(none)
		rlock common.state {
			if args := common.state.terminal_auth_args[spec.id] { auth = args.clone() }
		}
		p.can_sign_in = common.ports.provider_can_sign_in(&spec, common.paths.project_root.clone(), auth)
		catalog := common.ports.catalog_cached(spec.id.clone(), common.paths.project_root.clone())
		p.config = common.config_for_new_task(catalog.config.clone(), spec.id.clone())
		p.thought_levels = common.thought_levels_for_new_task(catalog.thought_levels.clone(), spec.id.clone())
		p.commands = common.known_commands(spec.id.clone())
		result << p
	}
	lock common.state {
		mut remove := []string{}
		for key, _ in common.state.probes {
			mut old := ?ProviderSpec(none)
			mut next := ?ProviderSpec(none)
			for spec in common.state.providers { if spec.id == key { old = spec.clone() } }
			for spec in fresh { if spec.id == key { next = spec.clone() } }
			mut same := false
			if a := old {
				if b := next { same = a.command == b.command && a.args == b.args && a.env == b.env }
			}
			if !same { remove << key.clone() }
		}
		for key in remove { common.state.probes.delete(key) }
		common.state.providers = fresh.clone()
	}
	return result
}

pub fn (manager &AgentManager) login_launch(id string) !LoginLaunch {
	common := manager.common.get()
	spec := common.spec(id.clone()) or { return error('unknown agent ${id}') }
	mut args := ?[]string(none)
	rlock common.state {
		if configured := common.state.terminal_auth_args[id] { args = configured.clone() }
	}
	launch := common.ports.provider_login(&spec, common.paths.project_root.clone(), args) or { return error("This agent's sign-in flow is not available") }
	common.ports.catalog_clear_failed(id)
	return launch
}

pub fn (manager &AgentManager) copilot_auth_status() CopilotAuthStatus {
	common := manager.common.get()
	status := copilot_auth_status_with(common.paths.custom_agents_dir, common.paths.env_secrets, common.paths.project_root.clone(), common.ports)
	if status.authenticated || status.gh_accounts.len > 0 {
		common.ports.catalog_clear_failed('copilot')
	}
	return status
}

fn (manager &AgentManager) custom_dir() !string {
	return manager.common.get().paths.custom_agents_dir or { return error('custom agent configuration is unavailable') }
}

pub fn (manager &AgentManager) set_builtin_command(id string, command ?string) ! {
	common := manager.common.get()
	set_command := common.ports.provider_set_command
	dir := manager.custom_dir() or { return err }
	set_command(dir.clone(), common.env_secrets(), id, command) or { return err }
	return
}

pub fn (manager &AgentManager) set_builtin_additional_args(id string, args []string) ! {
	common := manager.common.get()
	set_args := common.ports.provider_set_args
	dir := manager.custom_dir() or { return err }
	set_args(dir.clone(), common.env_secrets(), id, args) or { return err }
	return
}

pub fn (manager &AgentManager) set_builtin_env(id string, environment map[string]string) ! {
	common := manager.common.get()
	set_environment := common.ports.provider_set_env
	dir := manager.custom_dir() or { return err }
	set_environment(dir.clone(), id.clone(), environment, common.env_secrets()) or { return err }
	common.ports.catalog_evict(id)
}

pub fn (manager &AgentManager) save_custom_agent(custom_agent CustomAgentInput) ! {
	common := manager.common.get()
	save_provider := common.ports.provider_save_custom
	dir := manager.custom_dir() or { return err }
	save_provider(dir.clone(), custom_agent, common.env_secrets()) or { return err }
	return
}

pub fn (manager &AgentManager) remove_custom_agent(id string) ! {
	common := manager.common.get()
	remove_provider := common.ports.provider_remove_custom
	dir := manager.custom_dir() or { return err }
	remove_provider(dir.clone(), id, common.env_secrets()) or { return err }
	return
}

pub fn (manager &AgentManager) import_acp_agents(text string) ![]AcpImportOutcome {
	common := manager.common.get()
	import_agents := common.ports.provider_import_acp
	dir := manager.custom_dir() or { return err }
	result := import_agents(dir.clone(), text.clone(), common.env_secrets()) or { return err }
	return result
}

pub fn (manager &AgentManager) reload_providers() {
	common := manager.common.get()
	fresh := common.ports.provider_load(common.paths.custom_agents_dir, common.env_secrets())
	lock common.state {
		common.state.providers = fresh
		common.state.probes.clear()
		common.state.copilot_acp_fallback.clear()
	}
	common.emit(AgentEventProviders{})
}

fn (manager &AgentManager) task_for_commands(provider string, id ?string) ?arc.Arc[Task] {
	key := id or { return none }
	owner := manager.task(key) or { return none }
	task := owner.get()
	rlock task.state {
		if task.state.task.provider != provider { return none }
	}
	return owner
}

pub fn (manager &AgentManager) commands(provider string, id ?string) ![]AgentCommand {
	common := manager.common.get()
	mut actual := provider.clone()
	mut cwd := common.paths.project_root.clone()
	mut offered := []AgentCommand{}
	if key := id {
		owner := manager.task(key.clone()) or { return err }
		task := owner.get()
		rlock task.state {
			actual = task.state.task.provider.clone()
			cwd = task.state.task.cwd.clone()
			offered = task.state.task.commands.clone()
		}
		if offered.len == 0 { offered = common.known_commands(actual.clone()) }
	} else {
		offered = common.known_commands(provider.clone())
		if spec := common.spec(provider.clone()) {
			common.ports.catalog_request(&spec) or {}
			offered = common.known_commands(provider.clone())
		}
	}
	for command in builtin_commands(actual.clone(), common) {
		if !offered.any(it.name == command.name) { offered << command.clone() }
	}
	if actual == 'hermes' || actual.starts_with('hermes-') {
		found := if spec := common.spec(actual.clone()) {
			common.ports.discover_hermes_commands(&spec)
		} else {
			hermes_skills_for_provider(&actual, common.paths.home_dir)
		}
		offered = merge_skill_commands(offered, found)
	} else if actual in ['claude', 'claude-acp'] {
		found := common.ports.discover_claude_commands(cwd, common.paths.home_dir)
		offered = merge_skill_commands(offered, found)
	}
	mut states := []AgentSkillState{}
	if owner := manager.task_for_commands(actual.clone(), id) {
		states = owner.get().skill_states()
	} else {
		mut hook := ?SkillsPolicyFn(none)
		rlock common.state {
			hook = common.state.skills_policy_hook
		}
		policy := if f := hook { f() } else { SkillsPolicy{} }
		mut roots := policy.workspace_roots.clone()
		if roots.len == 0 { roots << common.paths.project_root.clone() }
		states = common.ports.resolve_skills(roots, common.paths.home_dir, policy, none)
	}
	return common.ports.menu_commands(offered, states)
}

pub fn (manager &AgentManager) entries(id string, subagent ?string) ![]AgentEntry {
	owner := manager.task(id) or { return err }
	task := owner.get()
	lock task.state {
		task.state.history.ensure()
		return task.state.history.value.conversation.entries(subagent) or { return error('unknown subagent') }
	}
}

fn (manager &AgentManager) imported_session_ids() map[string]bool {
	mut ids := map[string]bool{}
	for owner in manager.handles() {
		task := owner.get()
		rlock task.state {
			if id := task.state.session_id { ids[id.clone()] = true }
		}
	}
	return ids
}

pub fn (manager &AgentManager) external_sessions() []ExternalSession {
	common := manager.common.get()
	root := common.paths.project_root.clone()
	mut out := []ExternalSession{}
	if spec := common.spec('claude') {
		if dir := common.ports.claude_config_dir(&spec.env) {
			out << common.ports.claude_sessions(dir, root.clone())
		}
	}
	mut home := ?string(none)
	if configured := common.paths.home_dir { home = configured.clone() } else { home = home_dir() }
	if dir := home { out << common.ports.codex_sessions(os.join_path(dir, '.codex'), root.clone()) }
	imported := manager.imported_session_ids()
	out = out.filter(it.session_id !in imported)
	out.sort(a.updated_ms > b.updated_ms)
	if out.len > 50 { out = out[..50].clone() }
	return out
}

// Import and recorded-session fork share initialization, while fork retains its
// extra UUID/directory checks and immediate history-replay worker.
fn (manager &AgentManager) imported_task(provider string, session_id string, cwd ?string, forked bool) !AgentTask {
	if provider !in ['claude', 'codex'] {
		return error('cannot ${if forked { 'fork' } else { 'import' }} ${provider} sessions')
	}
	if forked && !canonical_uuid(session_id) {
		return error('the recorded session has no canonical id')
	}
	common := manager.common.get()
	spec := common.spec(provider.clone()) or { return error('unknown agent ${provider}') }
	if session_id in manager.imported_session_ids() {
		return error('that session is already a task')
	}
	mut found := ?ExternalSession(none)
	for item in manager.external_sessions() {
		if item.provider == provider && item.session_id == session_id {
			found = item.clone()
			break
		}
	}
	recorded := found or { return error('unknown ${provider} session ${session_id}') }
	root := common.paths.project_root.clone()
	mut directory := root.clone()
	if path := recorded.cwd {
		if os.is_abs_path(path) {
			directory = path.clone()
		} else if forked {
			return error('the recorded session has no working directory')
		}
	} else if forked {
		return error('the recorded session has no working directory')
	}
	if forked {
		target_cwd := cwd or { return error('the recorded session has no working directory') }
		if canonical_path(target_cwd) != canonical_path(directory.clone()) {
			return error('the session was recorded in another directory')
		}
	}
	config := common.known_config(spec.id.clone())
	now := now_ms()
	mut capabilities := AgentCapabilities{}
	rlock common.state {
		if p := common.state.probes[spec.id] { capabilities = p.capabilities }
	}
	task := AgentTask{ project_root: root, id: rand.uuid_v4().replace('-', ''), title: recorded.title.clone(), provider: spec.id.clone(), model: config_model_of(&config), status: .ready, isolation: .local, cwd: directory, created_ms: now, updated_ms: now, config: config, commands: common.known_commands(spec.id.clone()), capabilities: capabilities }
	mut target := ?string(session_id.clone())
	mut fork_start := ?ForkStart(none)
	if forked {
		// Claude accepts the host's new session UUID; Codex assigns its own.
		target = if provider == 'claude' { ?string(rand.uuid_v4()) } else { ?string(none) }
		fork_start = ForkStart{ source: session_id.clone(), target: target }
	}
	mut file := TaskFile{ task: task.clone(), session_id: target, touched: StringSet{}, title_renamed: true, pending_native_fork: fork_start }
	owner := task_restore(mut file, manager.common.clone())
	epoch := manager.insert_task_epoch(owner.clone())
	handle := owner.get()
	handle.emit_task()
	handle.persist()
	// A fork replays its recording now, before its first user prompt is sent.
	if forked { spawn load_imported(owner, epoch) }
	return task
}

fn load_imported(owner arc.Arc[Task], epoch u64) {
	task := owner.get()
	task.ensure_session(epoch) or {
		eprintln('agent task ${task.id}: loading imported session failed: ${err}')
		return
	}
	task.release_when_idle()
}

pub fn (manager &AgentManager) import_session(provider string, session_id string) !AgentTask {
	return manager.imported_task(provider, session_id, none, false)
}

pub fn (manager &AgentManager) fork_session(provider string, session_id string, cwd string) !AgentTask {
	return manager.imported_task(provider, session_id, cwd, true)
}

struct CheckoutInfo {
	head   ?Head
	before Snapshot
}

pub fn (manager &AgentManager) create(req NewAgentTask) !AgentTask {
	common := manager.common.get()
	spec := common.spec(req.provider.clone()) or { return error('unknown agent ${req.provider}') }
	prompt := clean(req.prompt.clone()) or { return error('describe the task first') }
	title := title_of(&prompt)
	root := req.project_root or { common.paths.project_root.clone() }
	mut cwd := root.clone()
	mut branch := ?string(none)
	mut base := ?string(none)
	mut commit := ?string(none)
	mut before := Snapshot{}
	if req.isolation == .worktree {
		if !git_enabled(common) {
			return error('worktrees need Git, which is disabled: run the task in the local checkout')
		}
		exists := common.ports.repo_exists(root.clone()) or { return err }
		if !exists {
			return error('worktrees need a git repository: run the task in the local checkout')
		}
		shared_owner := manager.common.clone()
		worktrees := common.paths.worktrees_dir.clone()
		wanted_base := req.base
		checkout_root := root.clone()
		checkout_title := title.clone()
		created := vcs[WorktreeCreated](common, fn [shared_owner, checkout_root, worktrees, checkout_title, wanted_base] () !WorktreeCreated {
			return shared_owner.get().ports.worktree_create(checkout_root.clone(), worktrees.clone(), checkout_title.clone(), wanted_base)
		}) or { return err }
		cwd = created.path.clone()
		branch = created.branch.clone()
		base = created.base.clone()
		commit = created.base_commit.clone()
	} else if git_enabled(common) {
		shared_owner := manager.common.clone()
		checkout_root := root.clone()
		snapshot := vcs[CheckoutInfo](common, fn [shared_owner, checkout_root] () !CheckoutInfo {
			mut head := ?Head(none)
			for {
				found := shared_owner.get().ports.head(checkout_root.clone()) or { break }
				head = found
				break
			}
			return CheckoutInfo{ head: head, before: shared_owner.get().ports.snapshot(checkout_root.clone()) or { Snapshot{} } }
		}) or { return err }
		if head := snapshot.head {
			base = head.branch.clone()
			commit = head.commit.clone()
		}
		before = snapshot.before
	}
	catalog := common.ports.catalog_cached(spec.id.clone(), root.clone())
	mut levels := common.thought_levels_for_new_task(catalog.thought_levels.clone(), spec.id.clone())
	mut config := common.config_for_new_task(catalog.config.clone(), spec.id.clone())
	config_apply_choices(mut config, req.config.clone())
	if model := config_model_of(&config) {
		if options := levels[model] {
			mut chosen := options.clone()
			for mut option in chosen {
				for choice in req.config {
					if option.id == choice.id && option.values.any(it.value == choice.value) {
						option.current = choice.value.clone()
					}
				}
			}
			config << chosen
		}
	}
	now := now_ms()
	id := rand.uuid_v4().replace('-', '')
	mut saved := ?string(none)
	if before.files.len > 0 {
		for {
			name := '${id}.before'
			shared_owner := manager.common.clone()
			saved_dir := os.join_path(common.paths.store_dir, name)
			at := cwd.clone()
			files := before.clone()
			did_save := vcs[bool](common, fn [shared_owner, at, files, saved_dir] () !bool {
				return shared_owner.get().ports.save_before(at.clone(), files.clone(), saved_dir.clone())
			}) or {
				eprintln('saving changed files of agent task ${id}: ${err}')
				break
			}
			if did_save { saved = name }
			break
		}
	}
	mut capabilities := AgentCapabilities{}
	rlock common.state {
		if probe := common.state.probes[spec.id] { capabilities = probe.capabilities }
	}
	memory := normalized_task_memory(&req)
	task := AgentTask{
		project_root:     root
		id:               id
		title:            title
		provider:         spec.id.clone()
		model:            config_model_of(&config)
		status:           if req.idle {
			.ready
		} else {
			.starting
		}
		isolation:        req.isolation
		cwd:              cwd
		branch:           branch
		base:             base
		base_commit:      commit
		created_ms:       now
		updated_ms:       now
		config:           config
		commands:         common.known_commands(spec.id.clone())
		capabilities:     capabilities
		mcp_overrides:    req.mcp_overrides.clone()
		skill_overrides:  req.skill_overrides.clone()
		memory_overrides: memory
	}
	mut touched := ?StringSet(none)
	if req.isolation == .local { touched = StringSet{} }
	mut file := TaskFile{ task: task.clone(), wanted: req.config.clone(), before: before.files.clone(), saved: saved, touched: touched, ephemeral: req.ephemeral }
	owner := task_restore(mut file, manager.common.clone())
	handle := owner.get()
	lock handle.state {
		handle.state.busy = !req.idle
		if !req.idle { handle.state.pending_prompt = prompt.clone() }
	}
	epoch := manager.insert_task_epoch(owner.clone())
	handle.emit_task()
	handle.persist()
	if !req.idle { spawn spawn_task_run(owner, prompt, none, epoch) }
	return task
}

pub fn (manager &AgentManager) prompt(id string, message AgentPrompt, now bool) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	mut prompt := clean(message) or { return error('empty message') }
	if now {
		if returned := task.steer(prompt.clone()) { prompt = returned.clone() } else { return }
	}
	mut start := false
	mut epoch := u64(0)
	lock task.state {
		if task.state.task.status == .archived { return error('the task is archived') }
		if task.state.discovering_model != none { return error('Model settings are still loading') }
		if task.state.busy {
			item := AgentQueued{ id: rand.uuid_v4().replace('-', ''), prompt: prompt.clone() }
			if now { task.state.task.queue.insert(0, item) } else { task.state.task.queue << item }
		} else {
			epoch = manager.common.get().shutdown_epoch()
			task.state.busy = true
			task.state.pending_prompt = prompt.clone()
			start = true
		}
	}
	if start {
		spawn spawn_task_run(owner, prompt, none, epoch)
	} else {
		task.persist()
		task.emit_task()
		if now {
			task.set_flag(.send_now, true)
			task.cancel()
		}
	}
}

pub fn (manager &AgentManager) run_shell(id string, command string, cancel &CancellationToken) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	cleaned := command.trim_space()
	if cleaned == '' { return error('empty command') }
	mut cwd := ''
	rlock task.state {
		if task.state.task.status == .archived { return error('the task is archived') }
		cwd = task.state.task.cwd.clone()
	}
	task.shell(cleaned, cwd, cancel)
}

pub fn (manager &AgentManager) unqueue(id string, queued string) !AgentQueued {
	owner := manager.task(id) or { return err }
	item, _, _ := owner.get().take_queued(queued, false) or { return err }
	return item
}

pub fn (manager &AgentManager) send_queued_now(id string, queued string) ! {
	owner := manager.task(id) or { return err }
	task := owner.get()
	item, busy, epoch := task.take_queued(queued, true) or { return err }
	if !busy {
		spawn spawn_task_run(owner, item.prompt.clone(), none, epoch)
		return
	}
	prompt := task.steer(item.prompt.clone()) or { return }
	mut start := false
	mut next_epoch := u64(0)
	lock task.state {
		if task.state.busy {
			task.state.task.queue.insert(0, AgentQueued{ id: item.id.clone(), prompt: prompt.clone() })
		} else {
			next_epoch = manager.common.get().shutdown_epoch()
			task.state.busy = true
			start = true
		}
	}
	if start {
		spawn spawn_task_run(owner, prompt, none, next_epoch)
	} else {
		task.persist()
		task.emit_task()
		task.set_flag(.send_now, true)
		task.cancel()
	}
}

pub fn (manager &AgentManager) set_security_hook(hook SecurityHook) {
	common := manager.common.get()
	lock common.state {
		common.state.security = hook
	}
}

pub fn (manager &AgentManager) set_new_task_approvals_hook(hook NewTaskApprovalsHook) {
	common := manager.common.get()
	lock common.state {
		common.state.new_task_approvals = hook
	}
}

pub fn (manager &AgentManager) set_recovery_settings_hook(hook RecoverySettingsHook) {
	common := manager.common.get()
	lock common.state {
		common.state.recovery_settings = hook
	}
}

pub fn (manager &AgentManager) set_workspace_roots_hook(hook WorkspaceRootsHook) {
	common := manager.common.get()
	lock common.state {
		common.state.workspace_roots = hook
	}
}

pub fn (manager &AgentManager) set_git_executable_hook(hook GitExecutableHook) {
	common := manager.common.get()
	lock common.state {
		common.state.git_executable = hook
	}
}

pub fn (manager &AgentManager) set_git_enabled_hook(hook GitEnabledHook) {
	common := manager.common.get()
	lock common.state {
		common.state.git_enabled = hook
	}
}

pub fn (manager &AgentManager) set_mcp_servers_hook(hook McpServersFn) {
	common := manager.common.get()
	lock common.state {
		common.state.mcp_servers_hook = hook
	}
}

pub fn (manager &AgentManager) set_mcp_executable_hook(hook McpExecutableFn) {
	common := manager.common.get()
	lock common.state {
		common.state.mcp_executable_hook = hook
	}
}

pub fn (manager &AgentManager) set_skills_policy_hook(hook SkillsPolicyFn) {
	common := manager.common.get()
	lock common.state {
		common.state.skills_policy_hook = hook
	}
}

pub fn (manager &AgentManager) set_memory_policy_hook(hook MemoryPolicyFn) {
	common := manager.common.get()
	lock common.state {
		common.state.memory_policy_hook = hook
	}
}

pub fn (manager &AgentManager) set_idle_release(delay u64) {
	common := manager.common.get()
	lock common.state {
		common.state.idle_release_ms = delay
	}
}

pub fn (manager &AgentManager) set_network_probe(hook NetworkProbeFn) {
	common := manager.common.get()
	lock common.state {
		common.state.network_probe_hook = hook
	}
}

pub fn (manager &AgentManager) set_probe_delays(initial u64, maximum u64) {
	common := manager.common.get()
	lock common.state {
		common.state.network_probe_initial_ms = initial
		common.state.network_probe_max_ms = maximum
	}
}

fn normalized_task_memory(request &NewAgentTask) ?AgentMemoryOverrides {
	if value := request.memory_overrides {
		if !value.is_empty() { return value.clone() }
	}
	return none
}
