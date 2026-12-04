@[has_globals]
module agenthost

import sync

struct InstallingState {
mut:
	mutex     &sync.Mutex = unsafe { nil }
	names     map[string]bool
	next_task u64
}

__global installing_state = &InstallingState{ mutex: sync.new_mutex() }

pub struct Installing implements Drop {
mut:
	id     string
	active bool
}

pub fn begin_installing(id &string) !Installing {
	mut state := installing_state
	state.mutex.lock()
	defer { state.mutex.unlock() }
	if *id in state.names {
		return failure(.already_exists, '${*id} is already being installed'.to_owned())
	}
	state.names[(*id).clone()] = true
	return Installing{ id: (*id).clone(), active: true }
}

pub fn (mut guard Installing) drop() {
	if !guard.active { return }
	mut state := installing_state
	state.mutex.lock()
	state.names.delete(guard.id)
	state.mutex.unlock()
	guard.active = false
	guard.id = ''.to_owned()
}

pub fn installing() []string {
	mut state := installing_state
	state.mutex.lock()
	defer { state.mutex.unlock() }
	return state.names.keys()
}

fn next_task_id() u64 {
	mut s := installing_state
	s.mutex.lock()
	defer { s.mutex.unlock() }
	s.next_task++
	return s.next_task
}

pub struct InstallReporter {
	services Services
	windows  []string
	task     u64
	title    string
	on_event InstallChannel = discard_install_event
}

fn (r &InstallReporter) report(message ?string, fraction ?f32, done bool) {
	event := HostEvent{ kind: .task, task: r.task, title: r.title.clone(), message: message, fraction: fraction, done: done, cancellable: !done }
	for window in r.windows { r.services.cell.get().value.emit(&window, &event) }
}

pub fn (r &InstallReporter) emit(event InstallEvent) {
	match event.kind {
		.line { r.report(event.text.clone(), none, false) }
		.progress {
			mut fraction := ?f32(none)
			if n := event.fraction { fraction = f32(n) }
			r.report(event.message.clone(), fraction, false)
		}
	}
	r.on_event(event) or {}
}

pub fn agent_registry_list(host &Host, request u64) !AgentRegistry {
	paths := registry_paths(host)
	cancel := host.begin_request(request)
	mut result := host.cell.get().services.cell.get().value.registry_list(&paths, &cancel) or {
		host.end_request(request)
		return err
	}
	host.end_request(request)
	names := installing()
	for mut agent in result.agents { agent.installing = agent.id in names }
	return result
}

fn install_with_guard(host &Host, paths &RegistryPaths, id &string, fallback bool, cancel &CancellationToken, report &InstallReporter, guard Installing) ! {
	mut owned_guard := guard
	defer { owned_guard.drop() }
	defer { host.unregister_task(report.task) }
	report.report(none, none, false)
	host.cell.get().services.cell.get().value.registry_install(paths, id, fallback, cancel, report) or {
		report.report(none, f32(1.0), true)
		return err
	}
	report.report(none, f32(1.0), true)
}

pub fn agent_registry_install(host &Host, id string, request u64, on_event InstallChannel) ! {
	paths := registry_paths(host)
	fallback := !host.cell.get().config.configured_registries_only
	guard := begin_installing(&id) or { return err }
	cancel := host.begin_request(request)
	task := host.register_task(&cancel)
	mut projects := host.projects()
	defer { drop_owned(projects) }
	mut windows := []string{}
	for p in projects { windows << p.window() }
	report := InstallReporter{ services: host.cell.get().services.clone(), windows: windows, task: task, title: 'Installing ${id}', on_event: on_event }
	install_with_guard(host, &paths, &id, fallback, &cancel, &report, guard) or {
		host.end_request(request)
		return err
	}
	host.end_request(request)
	mut current := host.projects()
	defer { drop_owned(current) }
	for p in current { p.cell.get().manager.get().reload_providers() }
}

pub fn agent_registry_remove(host &Host, id string) ! {
	paths := registry_paths(host)
	host.cell.get().services.cell.get().value.registry_remove(&paths, &id) or { return err }
	mut projects := host.projects()
	defer { drop_owned(projects) }
	for p in projects { p.cell.get().manager.get().reload_providers() }
}

pub fn agent_cli_update_check(host &Host, window &string, provider string, request u64) !AgentCliUpdateResult {
	return cli_update(host, window, provider, []AgentCliOffer{}, request) or { return err }
}

pub fn agent_cli_update(host &Host, window &string, provider string, offer AgentCliOffer, request u64) !AgentCliUpdateResult {
	return cli_update(host, window, provider, [offer], request) or { return err }
}

fn cli_update(host &Host, window &string, provider string, offer []AgentCliOffer, request u64) !AgentCliUpdateResult {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut guards := []Installing{}
	if offer.len > 0 { guards << begin_installing(&provider) or { return err } }
	cancel := host.begin_project_request(window, request)
	result := run_cli_update(host, &p, &provider, &offer, &cancel, guards) or {
		host.end_request(request)
		return err
	}
	host.end_request(request)
	return result
}

fn run_cli_update(host &Host, p &Project, provider &string, offer &[]AgentCliOffer, cancel &CancellationToken, guards []Installing) !AgentCliUpdateResult {
	defer { drop_owned(guards) }
	return host.cell.get().services.cell.get().value.cli_update(p.cell.get().manager.get(), provider, offer, cancel) or { return err }
}

fn discard_install_event(_ InstallEvent)!{}
