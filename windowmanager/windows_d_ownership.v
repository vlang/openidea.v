module windowmanager

import os

pub fn create_main_window(app &App) !WindowSnapshot {
	return build_project_window(app, window_config(app)!)
}

pub fn create_window(app &App, project ?string) !WindowSnapshot {
	return create_window_with(app, project, []string{}, false)
}

pub fn create_window_with(app &App, project ?string, files []string, restoring bool) !WindowSnapshot {
	mut titles := []string{}
	if root := project {
		titles << os.base(root)
	} else if files.len > 0 {
		titles << os.base(files[0])
	}
	return create_window_for(app, first_string(titles), path_launch_of(project, files), restoring)
}

pub fn create_restored_window(app &App, project string) !WindowSnapshot {
	return create_window_with(app, project, []string{}, true)
}

pub fn create_window_for(app &App, title ?string, launch Launch, restoring bool) !WindowSnapshot {
	mut targets := []string{}
	if app.cell.get().platform == .macos && !restoring {
		targets = app.cell.get().services.new_project_tab_target(&app.cell.get().services.context, launch)!
	}
	// Hold the creation gate until the native registry includes the new window.
	_ := <-app.cell.get().creating
	mut labels := []string{}
	current := app.cell.get().services.windows(&app.cell.get().services.context)
	for i in 0 .. current.len { labels << current[i].label.clone() }
	label := next_label(labels)
	mut config := window_config(app) or {
		app.cell.get().creating <- true
		return err
	}
	config.label = label.clone()
	if text := title { config.title = text.clone() }
	if anchor := target_window(app) {
		if anchor.scale > 0 {
			config.x = anchor.outer.x / anchor.scale + cascade
			config.y = anchor.outer.y / anchor.scale + cascade
			config.center = false
		}
	}
	app.cell.get().state.set_launch(label, launch)
	if targets.len > 0 {
		mut data := <-app.cell.get().state.cell.get().data
		data.joining_group << label.clone()
		app.cell.get().state.cell.get().data <- data
		config.visible = false
	}
	result := build_project_window(app, config) or {
		app.cell.get().creating <- true
		forget_joining(app, label)
		return err
	}
	app.cell.get().creating <- true
	forget_joining(app, label)
	if targets.len > 0 {
		app.cell.get().services.join_group(&app.cell.get().services.context, targets[0], result.label)!
	} else {
		focus(app, result)
	}
	return result
}

fn forget_joining(app &App, label &string) {
	mut data := <-app.cell.get().state.cell.get().data
	mut next := []string{}
	for i in 0 .. data.joining_group.len {
		if data.joining_group[i] != *label { next << data.joining_group[i].clone() }
	}
	data.joining_group = next
	app.cell.get().state.cell.get().data <- data
}

pub fn (s &WindowsState) keeps_window_state(label &string) bool {
	data := <-s.cell.get().data
	joining := *label in data.joining_group
	s.cell.get().data <- data
	return !joining && keeps_window_state(label)
}

pub fn spawn_window(app &App, project ?string) { spawn_window_with(app, project, []string{}) }

pub fn spawn_window_with(app &App, project ?string, files []string) {
	mut titles := []string{}
	if root := project {
		titles << os.base(root)
	} else if files.len > 0 {
		titles << os.base(files[0])
	}
	open_launch_window(app, first_string(titles), path_launch_of(project, files), false) or { app.warn(err.msg()) }
}

pub fn open_launch_window(app &App, title ?string, launch Launch, wait bool) ! {
	if wait {
		_ = create_window_for(app, title, launch, false)!
		return
	}
	spawn create_window_worker(app.clone(), title, launch)
}

fn create_window_worker(app App, title ?string, launch Launch) {
	_ = create_window_for(app, title, launch, false) or {
		app.warn('cannot open window: ${err.msg()}')
		return
	}
}

pub fn reopen_saved_window(app &App, path &string) ![]WindowSnapshot {
	launch := saved_project_launch(path) or { return []WindowSnapshot{} }
	if remote := launch.remote_launch() {
		if existing := find_remote_window(app, remote.target, remote.path) { return [existing] }
		return [create_window_for(app, remote_title(remote.path), launch.clone(), true)!]
	}
	if existing := find_project_window(app, path) { return [existing] }
	return [create_restored_window(app, path.clone())!]
}

fn remote_title(path &string) ?string {
	trimmed := path.trim_right('/')
	name := trimmed.all_after_last('/')
	if name.len == 0 || name == '~' { return none }
	return name.clone()
}

fn find_remote_window(app &App, target &RemoteTarget, path &string) ?WindowSnapshot {
	windows := app.cell.get().services.windows(&app.cell.get().services.context)
	for i in 0 .. windows.len {
		if remote := app.cell.get().services.remote(&app.cell.get().services.context, windows[i].label) {
			if remote.target == *target && remote.path.trim_right('/') == path.trim_right('/') {
				return windows[i].clone()
			}
		}
	}
	return none
}

pub fn send_files(app &App, window &WindowSnapshot, files []string) {
	send_files_at(app, window, files, []FilePosition{})
}

pub fn send_files_at(app &App, window &WindowSnapshot, files []string, positions &[]FilePosition) {
	app.cell.get().state.add_files_at(window.label, files, positions)
	app.launch_event(window.label)
	focus(app, window)
}

pub fn open_project_window(app &App, path &string, new_window bool, files []string) !OpenOutcome {
	if remote := wsl_launch(path) {
		return open_remote_window(app, remote.target, remote.path, new_window)
	}
	root := canonical_path(path)!
	if window := find_project_window(app, root) {
		if files.len == 0 { focus(app, window) } else { send_files(app, window, files) }
		return OpenOutcome{ kind: .focused, label: window.label.clone() }
	}
	if !new_window { return OpenOutcome{ kind: .current } }
	window := create_window_with(app, root, files, false)!
	return OpenOutcome{ kind: .opened, label: window.label.clone() }
}

pub fn open_file_in_new_window(app &App, project ?string, file string) !OpenOutcome {
	window := create_window_with(app, project, [file], false)!
	return OpenOutcome{ kind: .opened, label: window.label.clone() }
}

pub fn open_files_window(app &App, caller &string, files []string) []string {
	mut canonical := []string{}
	for i in 0 .. files.len { canonical << canonical_path(files[i]) or { files[i].clone() } }
	steps, here := plan_open_files(caller, canonical, window_holds(app, caller.clone()))
	run_open(app, steps)
	return here
}

pub fn open_remote_window(app &App, target &RemoteTarget, path &string, new_window bool) !OpenOutcome {
	if window := find_remote_window(app, target, path) {
		focus(app, window)
		return OpenOutcome{ kind: .focused, label: window.label.clone() }
	}
	if !new_window { return OpenOutcome{ kind: .current } }
	window := create_window_for(app, remote_title(path), Launch{ remote: RemoteLaunch{ target: target.clone(), path: path.clone() } }, false)!
	return OpenOutcome{ kind: .opened, label: window.label.clone() }
}

pub fn run_open(app &App, steps []OpenStep) {
	run_open_at(app, steps, []FilePosition{}, false) or { app.warn('cannot open window: ${err.msg()}') }
}

pub fn run_open_at(app &App, steps []OpenStep, positions &[]FilePosition, wait_for_window bool) ! {
	for i in 0 .. steps.len {
		step := steps[i].clone()
		match step.kind {
			.focus {
				if window := app.window(step.label) { focus(app, window) }
			}
			.files {
				if window := app.window(step.label) {
					send_files_at(app, window, step.files.clone(), positions)
				} else {
					app.cell.get().state.add_files_at(step.label, step.files.clone(), positions)
				}
			}
			.launch {
				mut launch := step.launch.clone()
				launch.add_positions(positions)
				app.cell.get().state.set_launch(step.label, launch)
				if window := app.window(step.label) {
					app.launch_event(step.label)
					focus(app, window)
				}
			}
			.new_window {
				mut title := []string{}
				if project := step.project_path() {
					title << os.base(project)
				} else if step.files.len > 0 {
					title << os.base(step.files[0])
				}
				mut launch := path_launch_of(step.project_path(), step.files.clone())
				launch.add_positions(positions)
				open_launch_window(app, first_string(title), launch, wait_for_window)!
			}
			.new_remote {
				name := step.remote.path.trim_right('/').all_after_last('/')
				open_launch_window(app, name, Launch{ remote: step.remote.clone() }, wait_for_window)!
			}
		}
	}
}

pub fn open_paths(app &App, paths []string) { open_paths_at(app, paths, []FilePosition{}) }

pub fn open_paths_at(app &App, paths []string, positions &[]FilePosition) {
	mut existing := []string{}
	mut missing := []string{}
	for i in 0 .. paths.len {
		if os.exists(paths[i]) { existing << paths[i].clone() } else { missing << paths[i].clone() }
	}
	if missing.len > 0 {
		app.cell.get().services.emit(&app.cell.get().services.context, NativeEvent{ kind: .warning, title: 'Cannot open path', body: 'The path does not exist:\n' + missing.join('\n') }) or {}
	}
	mut preferred := []string{}
	if window := target_window(app) { preferred << window.label.clone() }
	steps := plan_open(resolve(existing), window_holds(app, first_string(preferred)))
	run_open_at(app, steps, positions, false) or { app.warn('cannot open window: ${err.msg()}') }
}

pub fn open_paths_at_launch(app &App, paths []string) {
	main := main_label
	launch := app.cell.get().state.pending(main) or { Launch{} }
	run_open(app, plan_open(resolve(paths), [WindowHolds{ label: main_label, holds: pending_holds(launch) }]))
}

pub fn report_cli_error(app &App, message string) {
	app.cell.get().services.emit(&app.cell.get().services.context, NativeEvent{ kind: .error, title: 'OpenIDEA', body: message }) or { eprintln(err.msg()) }
}

pub fn on_second_instance(app &App, args []string, cwd string) {
	if app.cell.get().state.queue_cli(args, cwd) { drain_cli(app) }
}

pub fn ready_for_cli(app &App) { if app.cell.get().state.cli_ready() { drain_cli(app) } }

pub fn drain_cli(app &App) { spawn drain_cli_worker(app.clone()) }

fn drain_cli_worker(app App) {
	for {
		request := app.cell.get().state.next_cli() or { break }
		dispatch_cli(app, request.args.clone(), request.cwd.clone())
	}
}

pub fn dispatch_cli(app &App, args []string, cwd string) {
	if '--open-recent' in args {
		if path := cli_path(args, cwd) {
			if os.exists(path) {
				mut targets := []WindowSnapshot{}
				if window := target_window(app) {
					if auxiliary_parent(window.label) == none { targets << window.clone() }
				}
				if targets.len == 0 {
					labels := project_window_labels(app)
					for i in 0 .. labels.len {
						if window := app.window(labels[i]) {
							targets << window
							break
						}
					}
				}
				if targets.len > 0 {
					app.cell.get().services.emit(&app.cell.get().services.context, NativeEvent{ kind: .menu, label: targets[0].label.clone(), name: 'openidea://menu', action: 'file.openRecentProject', argument: path.clone() }) or {}
					focus(app, targets[0])
					return
				}
			}
		}
	}
	launches := cli_launch(args, cwd) or {
		report_cli_error(app, err.msg())
		return
	}
	if launches.len == 0 {
		focus_any(app)
		return
	}
	launch := launches[0].clone()
	if diff := launch.diff_files() {
		open_diff_files_at(app, diff.clone(), true) or { report_cli_error(app, err.msg()) }
		return
	}
	mut preferred := []string{}
	if window := target_window(app) { preferred << window.label.clone() }
	plan := plan_cli_launch(launch.clone(), window_holds(app, first_string(preferred)))
	run_open_at(app, plan.clone(), launch.positions, true) or { report_cli_error(app, err.msg()) }
}

pub fn open_targets(app &App, targets []CliTarget) {
	if targets.len == 0 {
		focus_any(app)
		return
	}
	positions := target_positions(targets)
	mut paths := []string{}
	for i in 0 .. targets.len { paths << targets[i].path.clone() }
	open_paths_at(app, paths, positions)
}

pub fn open_diff_files(app &App, diff DiffFilesLaunch) {
	open_diff_files_at(app, diff.clone(), false) or { app.warn('cannot open window: ${err.msg()}') }
}

fn local_window(app &App, window &WindowSnapshot) bool {
	return auxiliary_parent(window.label) == none && holds(app, window.label).kind in [
		.nothing,
		.project,
		.light_edit,
	]
}

pub fn open_diff_files_at(app &App, diff DiffFilesLaunch, wait_for_window bool) ! {
	mut targets := []WindowSnapshot{}
	if window := target_window(app) {
		if local_window(app, window) { targets << window.clone() }
	}
	if targets.len == 0 {
		labels := project_window_labels(app)
		for i in 0 .. labels.len {
			if window := app.window(labels[i]) {
				if local_window(app, window) {
					targets << window
					break
				}
			}
		}
	}
	if targets.len > 0 {
		app.cell.get().state.add_diff(targets[0].label, diff.clone())
		app.launch_event(targets[0].label)
		focus(app, targets[0])
		return
	}
	open_launch_window(app, none, Launch{ diff: diff.clone() }, wait_for_window)!
}
