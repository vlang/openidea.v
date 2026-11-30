module windowmanager

import os
import math
import time
import x.json2

pub fn open_auxiliary_window(app &App, caller &WindowSnapshot, aux AuxWindow) ! {
	parent_label := auxiliary_parent(caller.label) or { caller.label.clone() }
	if aux.kind.needs_project() && app.cell.get().services.project(&app.cell.get().services.context, parent_label) == none && app.cell.get().services.remote(&app.cell.get().services.context, parent_label) == none {
		return error('no project is open')
	}
	mut label := ''
	if diff := aux.launch.window_diff() {
		label = 'diff-${parent_label}-${diff_window_id(diff)}'
	} else if aux.kind.multiple() {
		label = '${aux.kind.name()}-${parent_label}-${app.cell.get().state.next_aux_serial()}'
	} else {
		label = '${aux.kind.name()}-${parent_label}'
	}
	if existing := app.window(label) {
		if !aux.launch.is_empty() {
			app.cell.get().state.set_launch(label, aux.launch.clone())
			app.launch_event(label)
		}
		focus(app, existing)
		return
	}
	parent := app.window(parent_label) or { return error('no parent window') }
	mut config := window_config(app)!
	config.label = label.clone()
	config.title = aux.title.clone()
	geometry := if app.cell.get().platform == .macos {
		aux_geometry_for(app, app.cell.get().state, aux.kind, aux.size, aux.min_size)
	} else {
		AuxGeometry{ width: aux.size.width, height: aux.size.height }
	}
	config.width = geometry.width
	config.height = geometry.height
	config.min_width = aux.min_size.width
	config.min_height = aux.min_size.height
	config.center = false
	config.visible = false
	config.maximized = false
	config.fullscreen = false
	config.drag_drop_enabled = false
	mut background := []Color{}
	if hex := aux.background_value() {
		if color := hex_color(hex) { background << color }
	}
	config.background_color = if background.len > 0 {
		background[0]
	} else {
		default_aux_frame_color(app, parent, parent_label)
	}
	app.cell.get().state.set_launch(label, aux.launch.clone())
	if app.cell.get().platform == .linux {
		prepared := app.cell.get().services.linux_prepare(&app.cell.get().services.context, config)
		config = prepared.config.clone()
		config.parent = parent_label.clone()
	}
	window := app.cell.get().services.create(&app.cell.get().services.context, config) or {
		app.cell.get().state.forget(label)
		return error('cannot create ${aux.kind.name()} window: ${err.msg()}')
	}
	decorate_csd(app, window)
	apply_zoom(app, window)
	if app.cell.get().platform == .macos {
		align_titlebar(app, window, false)
		fit_over_parent(app, window, parent, Size{geometry.width, geometry.height}, aux.min_size, geometry.maximized) or { app.warn('cannot fit ${aux.kind.name()} window: ${err.msg()}') }
		track_auxiliary_geometry(app, window, aux.kind, aux.size, aux.min_size)
	} else {
		place_over_parent(app, window, parent) or { app.warn('cannot place ${aux.kind.name()} window: ${err.msg()}') }
	}
	focus(app, window)
}

pub fn open_settings_from_menu(app &App, target &WindowSnapshot, action &string, arg ?string) bool {
	parent_label := auxiliary_parent(target.label) or { target.label.clone() }
	pending := app.cell.get().state.pending(parent_label) != none
	launch := menu_settings_launch(target.label, pending, settings_in_separate_window(app, parent_label), action, arg) or { return false }
	parent := app.window(launch.parent) or { return false }
	open_settings_window(app, parent, launch.page, launch.new_projects, none) or {
		app.warn('settings window unavailable from menu: ${err.msg()}')
		return false
	}
	return true
}

pub fn open_settings_window(app &App, parent &WindowSnapshot, page ?string, new_projects bool, background ?string) ! {
	open_auxiliary_window(app, parent, AuxWindow{ kind: .settings, title: 'Settings', size: settings_size, min_size: settings_min_size, launch: Launch{ settings_page: page, new_projects: new_projects }, background: background })!
}

pub fn open_comparison_window(app &App, parent &WindowSnapshot, comparison ComparisonLaunch, background ?string) ! {
	open_auxiliary_window(app, parent, AuxWindow{ kind: .comparison, title: 'Compare', size: comparison_size, min_size: comparison_min_size, launch: Launch{ comparison: comparison }, background: background })!
}

pub fn open_diff_window(app &App, parent &WindowSnapshot, diff DiffLaunch, background ?string) ! {
	open_auxiliary_window(app, parent, AuxWindow{ kind: .diff, title: 'Diff', size: diff_size, min_size: diff_min_size, launch: Launch{ diff_window: diff }, background: background })!
}

pub fn open_editor_window(app &App, parent &WindowSnapshot, editor EditorLaunch, background ?string) ! {
	open_auxiliary_window(app, parent, AuxWindow{ kind: .editor, title: 'Editor', size: editor_size, min_size: editor_min_size, launch: Launch{ editor: editor }, background: background })!
}

pub fn open_deployment_window(app &App, parent &WindowSnapshot, server string, paths []string, background ?string) ! {
	open_auxiliary_window(app, parent, AuxWindow{ kind: .deployment, title: 'Sync with Deployed', size: deployment_size, min_size: deployment_min_size, launch: Launch{ deployment: DeploymentLaunch{ server: server, paths: paths } }, background: background })!
}

pub fn open_new_project_window(app &App, parent &WindowSnapshot, background ?string) ! {
	open_auxiliary_window(app, parent, AuxWindow{ kind: .new_project, title: 'New Project', size: new_project_size, min_size: new_project_min_size, background: background })!
}

pub fn open_clone_window(app &App, parent &WindowSnapshot, url ?string, background ?string) ! {
	mut launch := Launch{}
	if text := url {
		if text.trim_space().len > 0 { launch.clone_url = text.clone() }
	}
	open_auxiliary_window(app, parent, AuxWindow{ kind: .clone, title: 'Get from Version Control', size: clone_size, min_size: clone_min_size, launch: launch, background: background })!
}

pub fn open_connect_window(app &App, parent &WindowSnapshot, background ?string) ! {
	open_auxiliary_window(app, parent, AuxWindow{ kind: .connect, title: 'Remote Development', size: connect_size, min_size: connect_min_size, background: background })!
}

pub fn aux_state_path(app &App) ?string {
	if app.cell.get().config_dir.len == 0 { return none }
	return os.join_path(app.cell.get().config_dir, aux_state_file)
}

pub fn load_aux_geometry_map(path &string) map[string]AuxGeometry {
	text := os.read_file(*path) or { return map[string]AuxGeometry{} }
	value := json2.decode[json2.Any](text) or { return map[string]AuxGeometry{} }
	if value !is map[string]json2.Any { return map[string]AuxGeometry{} }
	object := value.as_map()
	mut result := map[string]AuxGeometry{}
	for key, item in object {
		if item !is map[string]json2.Any { return map[string]AuxGeometry{} }
		fields := item.as_map()
		if 'width' !in fields || 'height' !in fields { return map[string]AuxGeometry{} }
		width := fields['width'] or { json2.Any(json2.Null{}) }
		height := fields['height'] or { json2.Any(json2.Null{}) }
		if !json_number(width) || !json_number(height) { return map[string]AuxGeometry{} }
		mut maximized := false
		if state := fields['maximized'] {
			if state !is bool { return map[string]AuxGeometry{} }
			maximized = state.bool()
		}
		result[key.clone()] = AuxGeometry{ width: width.f64(), height: height.f64(), maximized: maximized }
	}
	return result
}

fn json_number(value &json2.Any) bool {
	return value is f64 || value is f32 || value is int || value is i64 || value is u64 || value is u32
}

pub fn aux_geometry_for(app &App, windows &WindowsState, kind AuxKind, default_size Size, min_size Size) AuxGeometry {
	mut data := <-windows.cell.get().data
	if !data.aux_geometry_loaded {
		if path := aux_state_path(app) { data.aux_geometry = load_aux_geometry_map(path) }
		data.aux_geometry_loaded = true
	}
	key := kind.name()
	saved := if key in data.aux_geometry { data.aux_geometry[key] } else { none }
	result := resolve_aux_geometry(saved, default_size, min_size)
	windows.cell.get().data <- data
	return result
}

pub fn flush_auxiliary_geometry(app &App) {
	path := aux_state_path(app) or { return }
	data := <-app.cell.get().state.cell.get().data
	loaded := data.aux_geometry_loaded
	snapshot := data.aux_geometry.clone()
	app.cell.get().state.cell.get().data <- data
	if !loaded { return }
	mut object := map[string]json2.Any{}
	for key, geometry in snapshot {
		object[key.clone()] = json2.Any(map[string]json2.Any{
			'width':     json2.Any(geometry.width)
			'height':    json2.Any(geometry.height)
			'maximized': json2.Any(geometry.maximized)
		})
	}
	text := json2.Any(object).str()
	os.mkdir_all(os.dir(path)) or { return }
	temporary := '${path}.tmp-${time.now().unix_nano()}'
	os.write_file(temporary, text) or { return }
	os.mv(temporary, path) or {
		os.rm(temporary) or {}
		return
	}
}

pub fn track_auxiliary_geometry(app &App, window &WindowSnapshot, kind AuxKind, default_size Size, min_size Size) {
	// The native host calls record_auxiliary_geometry on resize and flushes on close.
	app.perform(NativeOperation{ kind: .track_geometry, label: window.label.clone(), aux_kind: kind, size: default_size, minimum: min_size }) or { app.warn(err.msg()) }
}

pub fn record_auxiliary_geometry(app &App, window &WindowSnapshot, kind AuxKind, default_size Size, min_size Size, on_main_thread bool) {
	if !on_main_thread || !window.visible || window.minimized || window.fullscreen { return }
	_ = aux_geometry_for(app, app.cell.get().state, kind, default_size, min_size)
	maximized := if monitor := window.monitor {
		same_cocoa_frame(window.outer, monitor.work)
	} else {
		false
	}
	mut data := <-app.cell.get().state.cell.get().data
	key := kind.name()
	mut geometry := data.aux_geometry[key] or { AuxGeometry{ width: math.max(default_size.width, min_size.width), height: math.max(default_size.height, min_size.height) } }
	geometry.maximized = maximized
	if !maximized && window.inner.width >= min_size.width && window.inner.height >= min_size.height {
		geometry.width = window.inner.width
		geometry.height = window.inner.height
	}
	data.aux_geometry[key.clone()] = geometry
	app.cell.get().state.cell.get().data <- data
}

pub fn fit_over_parent(app &App, window &WindowSnapshot, parent &WindowSnapshot, desired_size Size, min_size Size, maximized bool) ! {
	monitor := parent.monitor or { app.cell.get().services.primary_monitor(&app.cell.get().services.context) or { return } }
	frame := Size{math.max(window.outer.width - window.inner.width, 0), math.max(window.outer.height - window.inner.height, 0)}
	bounds := if maximized {
		monitor.work
	} else {
		cocoa_fit_bounds(parent.outer, Size{desired_size.width + frame.width, desired_size.height + frame.height}, Size{min_size.width + frame.width, min_size.height + frame.height}, monitor.work)
	}
	minimum := Size{math.min(min_size.width, math.max(monitor.work.width - frame.width, 1)), math.min(min_size.height, math.max(monitor.work.height - frame.height, 1))}
	app.perform(NativeOperation{ kind: .fit_bounds, label: window.label.clone(), bounds: bounds, minimum: minimum, timeout_ms: fit_on_main_timeout_ms })!
}

pub fn place_over_parent(app &App, window &WindowSnapshot, parent &WindowSnapshot) ! {
	if window.fullscreen { return }
	monitor := parent.monitor or { app.cell.get().services.primary_monitor(&app.cell.get().services.context) or { return } }
	if monitor.scale <= 0 || window.scale <= 0 { return error('invalid native monitor scale') }
	if window.maximized {
		app.perform(NativeOperation{ kind: .unmaximize, label: window.label.clone() })!
	}
	scale := monitor.scale
	own := Size{window.outer.width / window.scale, window.outer.height / window.scale}
	inner := Size{window.inner.width / window.scale, window.inner.height / window.scale}
	frame := Size{own.width - inner.width, own.height - inner.height}
	minimum := if aux := auxiliary(window.label) { aux.kind.min_size() } else { settings_min_size }
	bounds := fit_bounds(Bounds{parent.outer.x / scale, parent.outer.y / scale, parent.outer.width / scale, parent.outer.height / scale}, own, Size{minimum.width + frame.width, minimum.height + frame.height}, Bounds{monitor.work.x / scale, monitor.work.y / scale, monitor.work.width / scale, monitor.work.height / scale})
	app.perform(NativeOperation{ kind: .position, label: window.label.clone(), point: Point{math.round(bounds.x * scale), math.round(bounds.y * scale)} })!
	if bounds.width != own.width || bounds.height != own.height {
		size := Size{math.max(bounds.width - frame.width, 1), math.max(bounds.height - frame.height, 1)}
		app.perform(NativeOperation{ kind: .minimum_size, label: window.label.clone(), size: Size{math.min(minimum.width, size.width), math.min(minimum.height, size.height)} })!
		app.perform(NativeOperation{ kind: .size, label: window.label.clone(), size: size })!
	}
	if window.maximized {
		app.perform(NativeOperation{ kind: .maximize, label: window.label.clone() })!
	}
}
