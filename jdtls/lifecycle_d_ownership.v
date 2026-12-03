module jdtls

import os
import sync.arc
import time
import x.json2

pub fn (m &Manager) prewarm_java_configuration() {
	spawn prewarm_worker(m.cell.downgrade())
}

fn prewarm_worker(weak_owner arc.Weak[ManagerCell]) {
	mut weak := weak_owner
	defer { weak.drop() }
	time.sleep(2 * time.second)
	mut cell := weak.upgrade() or { return }
	defer { cell.drop() }
	if !cell.get().host.active() { return }
	mut java_project := false
	for marker in ['pom.xml', 'build.gradle', 'build.gradle.kts', '.classpath'] {
		path := path_join(&cell.get().root, &marker)
		if os.is_file(path) {
			java_project = true
			break
		}
	}
	if !java_project { return }
	server := cell.get().host.server_for(&cell.get().root) or { return }
	if server.name == server_name { cell.get().host.ensure_started(&server) or {} }
}

pub fn (m &Manager) java_import_ready(server Server, generation u64) {
	spawn import_ready_worker(m.clone(), server, generation)
}

fn import_ready_worker(manager_owner Manager, server Server, generation u64) {
	mut manager := manager_owner
	defer { manager.drop() }
	current := manager.cell.get().host.server(server.id) or { return }
	if !current.running || current.generation != generation { return }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	manager.java_configure_compiler(&current, &cancel) or {}
	latest := manager.cell.get().host.server(server.id) or { return }
	if !latest.running || latest.generation != generation || warmup_command !in current.commands {
		return
	}
	documents := manager.cell.get().host.documents() or { return }
	mut preferred := []string{}
	for document in documents {
		if document.language in ['yaml', 'properties'] { preferred << document.uri.clone() }
	}
	manager.command_on_server(&current, &warmup_command, [json2.Any('start'), strings_json(&preferred)], 5 * time.second, &cancel) or {}
}

pub fn (m &Manager) java_projects_updated(server Server, generation u64) {
	documents := m.cell.get().host.documents() or { return }
	mut uris := []string{}
	for document in documents {
		if document.language == 'java' && is_absolute(&document.path) && server.id in document.servers {
			uris << path_to_uri(&document.path)
		}
	}
	spawn projects_updated_worker(m.clone(), server, generation, uris)
}

fn projects_updated_worker(manager_owner Manager, server Server, generation u64, uris []string) {
	mut manager := manager_owner
	defer { manager.drop() }
	current := manager.cell.get().host.server(server.id) or { return }
	if !current.running || current.generation != generation { return }
	manager.sync_generated_sources(&current)
	manager.cell.get().host.emit(Event{ kind: .semantic_tokens, server: server.id })
	manager.cell.get().host.emit(Event{ kind: .inheritance, server: server.id })
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	for uri in uris {
		manager.command_on_server(&current, &command_refresh_diagnostics, [
			json2.Any(uri.clone()),
			json2.Any('thisFile'),
			json2.Any(false),
		], command_timeout, &cancel) or {}
	}
}

pub fn (m &Manager) sync_maven_generated_sources(root &string) {
	servers := m.cell.get().host.servers() or { return }
	for server in servers {
		if server.name != server_name || !server.running { continue }
		if strip_path_prefix(root, &server.root) == none && strip_path_prefix(&server.root, root) == none {
			continue
		}
		current := m.cell.get().host.server(server.id) or { continue }
		if current.running { m.sync_generated_sources(&current) }
	}
}

pub fn (m &Manager) sync_generated_sources(server &Server) {
	if generated_sources !in server.commands { return }
	scan := m.cell.get().host.generated_scan(&server.root) or { return }
	if !scan.maven { return }
	mut command_args := []json2.Any{}
	for root in scan.roots {
		command_args << object({
			'path': json2.Any(root.path.clone())
			'test': json2.Any(root.test)
		})
	}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	m.command_on_server(server, &generated_sources, command_args, command_timeout, &cancel) or {}
}

fn (m &Manager) running_java_projects(files &[]string) []RunningProject {
	mut projects := []RunningProject{}
	for file in files {
		server := m.cell.get().host.server_for(file) or { continue }
		if server.name != server_name || !server.running { continue }
		mut found := false
		for i in 0 .. projects.len {
			if projects[i].server.id == server.id {
				projects[i].paths << file.clone()
				found = true
				break
			}
		}
		if !found { projects << RunningProject{ server: server.clone(), paths: [file.clone()] } }
	}
	return projects
}

pub fn (m &Manager) java_update_project_configs(files &[]string, wait ?CancellationToken) ! {
	mut first_error := []JavaError{}
	for project in m.running_java_projects(files) {
		mut uris := []string{}
		for path in project.paths { uris << path_to_uri(&path) }
		if cancel := wait {
			if update_command in project.server.commands {
				m.jdtls_request(&project.paths[0], &rpc_execute, object({
					'command':   json2.Any(update_command)
					'arguments': strings_json(&uris)
				}), build_timeout, &cancel) or {
					if first_error.len == 0 { first_error << preserve_error(err) }
					continue
				}
				continue
			}
		}
		mut identifiers := []json2.Any{}
		for uri in uris {
			identifiers << object({
				'uri': json2.Any(uri.clone())
			})
		}
		m.cell.get().host.notify(&project.server, &rpc_project_update, object({
			'identifiers': json2.Any(identifiers)
		})) or {
			if first_error.len == 0 { first_error << preserve_error(err) }
			continue
		}
	}
	if first_error.len > 0 { return first_error[0].clone() }
}

pub fn (m &Manager) java_refresh_archives(files &[]string, archives &[]string) ! {
	mut ordered := []string{}
	for archive in archives { if archive !in ordered { ordered << archive.clone() } }
	ordered.sort()
	mut first_error := []JavaError{}
	for project in m.running_java_projects(files) {
		command_args := strings_json(&ordered)
		m.jdtls_command(&project.paths[0], &command_refresh_archives, as_array(&command_args)) or {
			if first_error.len == 0 { first_error << preserve_error(err) }
			continue
		}
	}
	if first_error.len > 0 { return first_error[0].clone() }
}

pub fn (m &Manager) report_gradle_sync_failure(notification Notification) {
	spawn gradle_failure_worker(m.cell.downgrade(), notification)
}

fn gradle_failure_worker(weak_owner arc.Weak[ManagerCell], notification Notification) {
	mut weak := weak_owner
	defer { weak.drop() }
	time.sleep(gradle_jdk_message_wait)
	mut cell := weak.upgrade() or { return }
	defer { cell.drop() }
	needle := ' to import Gradle project ${notification.key}'
	if cell.get().host.shown_message_containing(&server_name, &needle) { return }
	mut manager := Manager{ cell: cell.clone() }
	defer { manager.drop() }
	if manager.first_message(&notification.body) {
		cell.get().host.emit(Event{ kind: .notification, title: 'Gradle project sync failed', body: notification.body.clone() })
	}
}

pub fn (m &Manager) report_import_failure(root string, message string) {
	spawn import_failure_worker(m.cell.downgrade(), root, message)
}

fn import_failure_worker(weak_owner arc.Weak[ManagerCell], root string, message string) {
	mut weak := weak_owner
	defer { weak.drop() }
	mut cell := weak.upgrade() or { return }
	defer { cell.drop() }
	mut windows := false
	$if windows {
		windows = true
	}
	result := cell.get().host.import_failure_hint(&root, &message, windows) or { return }
	if body := result.value {
		mut manager := Manager{ cell: cell.clone() }
		defer { manager.drop() }
		if manager.first_message(&body) {
			cell.get().host.emit(Event{ kind: .notification, title: 'Java project import failed', body: body.clone() })
		}
	}
}

fn (m &Manager) first_message(body &string) bool {
	mut state := <-m.cell.get().state
	first := *body !in state.shown_messages
	if first { state.shown_messages << body.clone() }
	m.cell.get().state <- state
	return first
}
