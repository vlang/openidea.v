module jdtls

import os
import sync.arc
import time
import x.json2

struct ManagerState {
mut:
	absent_outputs map[u64][]string
	debug_servers  map[u16]string
	shown_messages []string
}

struct ManagerCell implements Drop {
mut:
	root  string
	host  Host
	state chan ManagerState
}

pub struct Manager implements IClone, Drop {
	cell arc.Arc[ManagerCell]
}

pub fn new_manager(root string, host Host) Manager {
	state := chan ManagerState{cap: 1}
	state <- ManagerState{}
	return Manager{ cell: arc.new(ManagerCell{ root: root, host: host, state: state }) }
}

pub fn (m &Manager) clone() Manager { return Manager{ cell: m.cell.clone() } }

pub fn (mut m Manager) drop() { m.cell.drop() }

fn (mut cell ManagerCell) drop() {
	_ := <-cell.state
	cell.state.close()
	cell.root = ''
	cell.host = MissingHost{}
}

// The bounded channel receives a worker's owned result. Cancellation interrupts
// only this waiting caller; it does not abort shared startup/import work.
pub fn cancellable_wait[T](cancel &CancellationToken, pending chan T) !T {
	for {
		if cancel.is_cancelled() { return cancelled() }
		select {
			result := <-pending {
				if cancel.is_cancelled() { return cancelled() }
				return result
			}
			10 * time.millisecond {
			}
		}
	}
}

fn cancellable_sleep(cancel &CancellationToken, duration time.Duration) ! {
	deadline := time.sys_mono_now() + i64(duration)
	for time.sys_mono_now() < deadline {
		if cancel.is_cancelled() { return cancelled() }
		remaining := deadline - time.sys_mono_now()
		if remaining <= 0 { break }
		time.sleep(time.Duration(if remaining < i64(10 * time.millisecond) {
			remaining
		} else {
			i64(10 * time.millisecond)
		}))
	}
	if cancel.is_cancelled() { return cancelled() }
}

pub fn (m &Manager) jdtls(path &string, cancel &CancellationToken) !Server {
	deadline := time.sys_mono_now() + i64(ready_timeout)
	for {
		if cancel.is_cancelled() { return cancelled() }
		server := m.cell.get().host.server_for(path) or { return err }
		if server.name != server_name {
			return failure(.unavailable, 'no Java language server (jdtls) is configured')
		}
		m.cell.get().host.ensure_started(&server) or { return err }
		remaining := time.Duration(if deadline > time.sys_mono_now() {
			deadline - time.sys_mono_now()
		} else {
			i64(0)
		})
		ready := m.cell.get().host.wait_ready(&server, remaining, cancel) or { return err }
		if cancel.is_cancelled() { return cancelled() }
		if ready {
			current := m.cell.get().host.server(server.id) or { return err }
			if current.running { return current }
		}
		current := m.cell.get().host.server(server.id) or { server.clone() }
		if current.status !in [.missing, .misconfigured, .crashed] && time.sys_mono_now() < deadline {
			m.cell.get().host.wait_reconfigure(time.Duration(deadline - time.sys_mono_now()), cancel) or {
				if is_cancelled_error(err) { return err }
				return readiness_error(&current)
			}
			if cancel.is_cancelled() { return cancelled() }
			successor := m.cell.get().host.server_for(path) or { return err }
			if os.is_dir(successor.root) && (successor.id != server.id || successor.starting || successor.running) {
				continue
			}
		}
		latest := m.cell.get().host.server(server.id) or { current.clone() }
		return readiness_error(&latest)
	}
	return failure(.unavailable, 'jdtls is not ready')
}

fn readiness_error(server &Server) IError {
	message := match server.status {
		.missing {
			'jdtls is not installed (Settings › Languages & Frameworks › Language Servers)'
		}
		.misconfigured, .crashed { server.status_message or { 'jdtls cannot start' } }
		else { 'jdtls is not ready (${server.status})' }
	}
	return failure(.unavailable, message)
}

pub fn (m &Manager) jdtls_request(path &string, method &string, params json2.Any, timeout time.Duration, cancel &CancellationToken) !json2.Any {
	server := m.jdtls(path, cancel) or { return err }
	if cancel.is_cancelled() { return cancelled() }
	return m.cell.get().host.request(&server, method, params, timeout, cancel) or { return err }
}

pub fn (m &Manager) jdtls_command(path &string, command &string, arguments []json2.Any) !json2.Any {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return m.jdtls_command_cancellable(path, command, arguments, &cancel) or { return err }
}

pub fn (m &Manager) jdtls_command_cancellable(path &string, command &string, arguments []json2.Any, cancel &CancellationToken) !json2.Any {
	params := object({
		'command':   json2.Any(command.clone())
		'arguments': json2.Any(arguments)
	})
	return m.jdtls_request(path, &rpc_execute, params, command_timeout, cancel) or { return err }
}

pub fn (m &Manager) jdtls_project_command(path &string, command &string, arguments []json2.Any, cancel &CancellationToken) !json2.Any {
	deadline := time.sys_mono_now() + i64(import_wait)
	for {
		response := m.jdtls_command_cancellable(path, command, clone_values(&arguments), cancel) or {
			if not_imported(err) && time.sys_mono_now() < deadline {
				problem := m.unconfigured_module(path, cancel) or { return err }
				if value := problem.value { return value }
				cancellable_sleep(cancel, 1500 * time.millisecond) or { return err }
				continue
			}
			return err
		}
		return response
	}
	return failure(.unavailable, 'jdtls project import did not finish')
}

pub struct MaybeProblem {
pub:
	value ?JavaError
}

pub fn (m &Manager) unconfigured_module(path &string, cancel &CancellationToken) !MaybeProblem {
	server := m.jdtls(path, cancel) or { return err }
	diagnostics := m.cell.get().host.diagnostics(&server) or { return err }
	problems := build_file_errors(&diagnostics, &m.cell.get().root, path)
	if problems.len == 0 { return MaybeProblem{} }
	return MaybeProblem{ value: JavaError{ kind: .invalid_input, message: '${server_name}: ${*path} is not a Java project: ${problems.clone().join('; ')}', build_problems: problems } }
}

pub fn (m &Manager) java_configure_compiler(server &Server, cancel &CancellationToken) !bool {
	options := compiler_defaults(&server.config)
	keys := as_object(&options).keys()
	if keys.len == 0 { return false }
	projects := m.command_on_server(server, &command_get_all, []json2.Any{}, command_timeout, cancel) or { return err }
	mut changed := false
	for uri in json_strings(&projects) {
		root := project_path(&uri) or { continue }
		if !cache_owned_maven_settings(&root) { continue }
		current := m.command_on_server(server, &command_get_settings, [
			json2.Any(uri.clone()),
			strings_json(&keys),
		], command_timeout, cancel) or { return err }
		mut equal := true
		for key, value in as_object(&options) {
			old := get_json(&current, key) or {
				equal = false
				break
			}
			if old != value {
				equal = false
				break
			}
		}
		if equal { continue }
		m.command_on_server(server, &command_update_settings, [json2.Any(uri.clone()),
			clone_json(&options)], command_timeout, cancel) or { return err }
		changed = true
	}
	return changed
}

fn (m &Manager) command_on_server(server &Server, command &string, arguments []json2.Any, timeout time.Duration, cancel &CancellationToken) !json2.Any {
	if cancel.is_cancelled() { return cancelled() }
	params := object({
		'command':   json2.Any(command.clone())
		'arguments': json2.Any(arguments)
	})
	return m.cell.get().host.request(server, &rpc_execute, params, timeout, cancel) or { return err }
}
