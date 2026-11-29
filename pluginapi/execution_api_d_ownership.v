module pluginapi

import time
import crypto.blake3

pub fn (api &PluginApi) database_upsert(root &string, source DatabaseSource) ! {
	workspace := api.shared.workspace() or { return cancelled() }
	mut execution_host := workspace.database_host() or { return cancelled() }
	defer { execution_host.drop() }
	id := source.id.clone()
	converted := api.shared.cell.get().services.database_settings(source) or { return err }
	api.shared.cell.get().services.remember_database_project(api.id(), root, &id) or { return err }
	api.shared.cell.get().services.database_upsert(api.id(), root, converted) or { return err }
	internal := 'plugin-' + blake3.sum256(('${*api.id()}\x00${id}').bytes()).hex()
	for project in workspace.project_snapshots() {
		if project.root == *root {
			api.shared.cell.get().services.database_disconnect(&project.root, &internal, false) or {}
		}
	}
	api.shared.emit(&Scope{}, Event{ kind: .database_changed, path: root.clone() })
}

pub fn (api &PluginApi) database_remove(root &string, id &string) ! {
	workspace := api.shared.workspace() or { return cancelled() }
	mut execution_host := workspace.database_host() or { return cancelled() }
	defer { execution_host.drop() }
	api.shared.cell.get().services.database_remove(api.id(), root, id) or { return err }
	internal := 'plugin-' + blake3.sum256(('${*api.id()}\x00${*id}').bytes()).hex()
	for project in workspace.project_snapshots() {
		if project.root == *root {
			api.shared.cell.get().services.database_disconnect(&project.root, &internal, true) or {}
		}
	}
	api.shared.emit(&Scope{}, Event{ kind: .database_changed, path: root.clone() })
}

pub fn (api &PluginApi) database_sources(root &string) ![]string {
	workspace := api.shared.workspace() or { return cancelled() }
	mut execution_host := workspace.database_host() or { return cancelled() }
	defer { execution_host.drop() }
	return api.shared.cell.get().services.database_sources(api.id(), root)
}

pub fn (api &PluginApi) database_credential(root &string, id &string, password string) ! {
	workspace := api.shared.workspace() or { return cancelled() }
	mut execution_host := workspace.database_host() or { return cancelled() }
	defer { execution_host.drop() }
	source := api.shared.cell.get().services.database_source(api.id(), root, id) or { return err }
	api.shared.cell.get().services.remember_database_project(api.id(), root, id) or { return err }
	for project in workspace.project_snapshots() {
		if project.root == *root {
			api.shared.cell.get().services.database_credential(api.id(), &project.root, &source.id, &password) or { return failed(err.msg()) }
		}
	}
}

pub fn (api &PluginApi) database_connect(root &string, client &string, id &string, cancel &CancellationToken, timeout time.Duration) ! {
	api.shared.cell.get().services.database_connect(api.id(), root, client, id, cancel, timeout) or { return err }
}

pub fn (api &PluginApi) mcp_stdio_command(client &string) ?[]string {
	workspace := api.shared.workspace() or { return none }
	mut execution_host := workspace.database_host() or { return none }
	defer { execution_host.drop() }
	root := workspace.project_of(client) or { return none }
	command := api.shared.cell.get().services.mcp_stdio(client, &root) or { return none }
	if value := command.value {
		mut out := [value.program.clone()]
		out << value.args.clone()
		return out
	}
	return none
}

pub fn (api &PluginApi) extension_contributions(point &string) ![]ExtensionContribution {
	api.require_api(&literal_b5330ea6de, 5) or { return err }
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if *point !in state.point_owners { return not_found('no running plugin declares ${*point}') }
	if state.point_owners[*point] != *api.id() { return denied('extension point ${*point}') }
	mut out := []ExtensionContribution{}
	for c in state.extension_contributions[*point] { out << c.clone() }
	return out
}

pub fn (api &PluginApi) register_run_target(root &string, target RunTargetSpec, generation ?u64) ! {
	api.shared.cell.get().services.register_run_target(api.id(), root, target, generation) or { return err }
}

pub fn (api &PluginApi) unregister_run_target(root &string, id &string) {
	api.shared.cell.get().services.unregister_run_target(api.id(), root, id) or {}
}

fn (api &PluginApi) new_operation(client &string, root &string, kind OperationKind, key &string, configuration &string, program &string) !string {
	id := 'plugin-op-${api.shared.cell.get().next_prompt.add(1)}'
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if state.closed_clients[*client] || state.prompts_blocked[*api.id()] { return cancelled() }
	mut count := 0
	for _, operation in state.operations { if operation.plugin == *api.id() { count++ } }
	if count >= 32 { return invalid('at most 32 active operations') }
	state.operations[id.clone()] = Operation{ id: id.clone(), plugin: api.id().clone(), client: client.clone(), root: root.clone(), kind: kind, key: key.clone(), configuration: configuration.clone(), program: program.clone() }
	return id
}

pub fn (api &PluginApi) start_run(client &string, config &string, args []string, options RunStartOptions, cancel &CancellationToken, timeout time.Duration) !string {
	_ = timeout
	if cancel.is_cancelled() { return cancelled() }
	workspace := api.shared.workspace() or { return cancelled() }
	mut run := workspace.run_configuration(client, api.id(), config) or { return err }
	root := if p := api.shared.project_of(client) { window_scope(p.clone()) } else { Scope{} }
	binary := api.approved_program_in_project(&run.command, &root) or { return err }
	user_override := !run.detected
	debug := options.debug
	if debug && run.debug_adapter == none { return invalid('this configuration has no debugger') }
	program := run.command.clone()
	has_target := if target := run.target { target.len > 0 } else { false }
	if debug && has_target { return invalid('debugging a run target is not supported') }
	if debug && (options.output_mode or { OutputMode.pipes }) == OutputMode.pty {
		return invalid('debugging cannot use pseudo-terminal output')
	}
	if debug {
		run.emulate_terminal = false
		run.command = binary.clone()
	} else {
		if !user_override {
			if output := options.output_mode { run.emulate_terminal = output == .pty }
		}
		if run.emulate_terminal {
			if run.test || run.stdin_file != none || has_target {
				return invalid('pseudo-terminal output does not support tests, input files, or run targets')
			}
		}
	}
	run.args << args
	operation := api.new_operation(client, &root.window, .run, config, &run.id, &program) or { return err }
	run.params['plugin.operation'] = operation.clone()
	api.shared.emit(&Scope{ window: client.clone(), present: true }, Event{ kind: .window_request_run, plugin: api.id().clone(), id: operation.clone(), config: run, flag: debug })
	return operation
}

pub fn (api &PluginApi) open_terminal_session(client &string, terminal PluginTerminal, cancel &CancellationToken, timeout time.Duration) !string {
	validate_label(&terminal.key, &literal_357c1c88c1, 128) or { return err }
	validate_label(&terminal.title, &literal_587fa0cd90, 256) or { return err }
	root := api.shared.project_of(client) or { return not_found('window project closed') }
	workspace := api.shared.workspace() or { return cancelled() }
	if !workspace.trusted(&root) { return denied('project is not trusted') }
	cwd := if relative := terminal.cwd {
		project_subdirectory(&root, &relative) or { return err }
	} else {
		root.clone()
	}
	binary := api.approved_program_in_project(&terminal.command.program, &Scope{ window: root.clone(), present: true }) or { return err }
	inherited := environment_snapshot()
	environment := append_process_env(&inherited, &[]Pair{}, &[]string{}, &terminal.command.env) or { return err }
	_ = environment
	for arg in terminal.command.args {
		if arg.contains('\x00') { return invalid('terminal argument contains NUL') }
	}
	mut state := <-api.shared.cell.get().state
	mut found := ''
	for id, operation in state.operations {
		if operation.plugin == *api.id() && operation.client == *client && operation.kind == .terminal && operation.key == terminal.key {
			found = id.clone()
			break
		}
	}
	api.shared.cell.get().state <- state
	operation := if found.len > 0 {
		found
	} else {
		api.new_operation(client, &root, .terminal, &terminal.key, &literal_6f49cdbd80, &terminal.command.program) or { return err }
	}
	request := Event{ kind: .window_request_terminal, plugin: api.id().clone(), id: operation.clone(), key: terminal.key.clone(), title: terminal.title.clone(), path: cwd, command: ProcessCommand{ program: binary, args: terminal.command.args.clone(), env: clone_array_pair(&terminal.command.env) } }
	api.shared.cell.get().services.window_request(api.id(), client, request, cancel, timeout) or {
		mut latest := <-api.shared.cell.get().state
		latest.operations.delete(operation)
		api.shared.cell.get().state <- latest
		return err
	}
	return operation
}

pub fn (api &PluginApi) write_terminal(client &string, key &string, text &string, cancel &CancellationToken, timeout time.Duration) ! {
	_ = timeout
	root := api.shared.project_of(client) or { return not_found('window project closed') }
	workspace := api.shared.workspace() or { return cancelled() }
	if !workspace.trusted(&root) { return denied('project is not trusted') }
	if cancel.is_cancelled() { return cancelled() }
	mut state := <-api.shared.cell.get().state
	mut handles := []u64{}
	for _, operation in state.operations {
		if operation.plugin == *api.id() && operation.client == *client && operation.root == root && operation.kind == .terminal && operation.key == *key {
			if handle := operation.terminal_handle {
				handles << handle
				break
			}
		}
	}
	api.shared.cell.get().state <- state
	if handles.len == 0 { return not_found('terminal is not open') }
	mut execution_host := workspace.database_host() or { return cancelled() }
	defer { execution_host.drop() }
	api.shared.cell.get().services.terminal_write(handles[0], text) or { return failed(err.msg()) }
}

pub fn (api &PluginApi) open_content_tab(client &string, tab ContentTab, cancel &CancellationToken, timeout time.Duration) ! {
	api.shared.cell.get().services.validate_tab(&tab) or { return err }
	key := compound([api.id().clone(), client.clone(), tab.key.clone()])
	mut state := <-api.shared.cell.get().state
	mut previous := []ContentTab{}
	if old := state.content_tabs[key] {
		previous << old.tab.clone()
	} else {
		mut count := 0
		for _, entry in state.content_tabs {
			if entry.plugin == *api.id() && entry.window == *client { count++ }
		}
		if count >= 32 {
			api.shared.cell.get().state <- state
			return invalid('at most 32 content tabs per plugin window')
		}
	}
	state.content_tabs[key.clone()] = ContentEntry{ plugin: api.id().clone(), window: client.clone(), tab: tab.clone() }
	api.shared.cell.get().state <- state
	api.shared.cell.get().services.window_request(api.id(), client, Event{ kind: .window_request_content, plugin: api.id().clone(), tab: tab }, cancel, timeout) or {
		mut latest := <-api.shared.cell.get().state
		if previous.len > 0 {
			latest.content_tabs[key.clone()] = ContentEntry{ plugin: api.id().clone(), window: client.clone(), tab: previous[0].clone() }
		} else {
			latest.content_tabs.delete(key)
		}
		api.shared.cell.get().state <- latest
		return err
	}
}

pub fn (api &PluginApi) open_diff(client &string, diff FileDiff, file_name &Scope) ! {
	api.shared.cell.get().services.validate_file_diff(&diff) or { return err }
	if file_name.present {
		validate_label(&file_name.window, &literal_97bb363f27, 256) or { return err }
	}
	api.shared.emit(&Scope{ window: client.clone(), present: true }, Event{
		kind:   .open_diff
		plugin: api.id().clone()
		diff:   diff
		text:   if file_name.present {
			file_name.window.clone()
		} else {
			none
		}
	})
}

pub fn (api &PluginApi) reply_content_tab(client &string, request &string, reply ContentReply) ! {
	api.shared.cell.get().services.validate_reply(&reply) or { return err }
	key := compound([api.id().clone(), client.clone(), request.clone()])
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if key !in state.content_requests { return not_found('content request is no longer pending') }
	tab := state.content_requests[key].key.clone()
	state.content_requests.delete(key)
	emit_locked(mut state, &Scope{ window: client.clone(), present: true }, Event{ kind: .content_tab_reply, plugin: api.id().clone(), id: request.clone(), key: tab, reply: reply })
}
