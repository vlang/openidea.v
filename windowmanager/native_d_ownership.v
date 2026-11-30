module windowmanager

import sync.arc
import net.urllib

pub enum Platform {
	linux
	macos
	windows
	other
}

pub fn native_platform() Platform {
	$if windows {
		return .windows
	} $else $if macos {
		return .macos
	} $else $if linux {
		return .linux
	} $else {
		return .other
	}
}

pub struct Monitor {
pub:
	work  Bounds
	scale f64 = 1
}

pub struct WindowConfig implements IClone {
pub mut:
	label             string = 'main'
	title             string = 'OpenIDEA'
	width             f64    = 1440
	height            f64    = 900
	min_width         f64    = 400
	min_height        f64    = 500
	x                 ?f64
	y                 ?f64
	center            bool = true
	visible           bool = true
	focus             bool = true
	maximized         bool
	fullscreen        bool
	drag_drop_enabled bool = true
	background_color  ?Color
	parent            ?string
}

pub struct WindowSnapshot implements IClone {
pub:
	label      string
	outer      Bounds
	inner      Size
	scale      f64 = 1
	monitor    ?Monitor
	focused    bool
	visible    bool = true
	minimized  bool
	maximized  bool
	fullscreen bool
	os_dark    bool
}

pub struct ProjectInfo implements IClone {
pub:
	root  string
	light bool
}

pub enum NativeOperationKind {
	unminimize
	show
	hide
	focus
	close
	destroy
	exit_app
	background
	zoom
	titlebar_height
	decorations
	position
	minimum_size
	size
	maximize
	unmaximize
	fit_bounds
	track_geometry
}

pub struct NativeOperation implements IClone {
pub:
	kind       NativeOperationKind
	label      string
	color      Color
	value      f64
	enabled    bool
	point      Point
	size       Size
	bounds     Bounds
	minimum    Size
	timeout_ms int
	aux_kind   AuxKind
}

pub enum NativeEventKind {
	launch
	menu
	warning
	error
}

pub struct NativeEvent implements IClone {
pub:
	kind     NativeEventKind
	label    string
	name     string
	action   string
	argument ?string
	title    string
	body     string
}

pub struct PreparedWindow implements IClone {
pub:
	config           WindowConfig
	show_after_build bool
}

// Native ui2 application-host contracts. The pinned ui2 module has a main-window
// API (run_window_with_options, set_window_title, window chrome and maximize),
// not a labeled multi-window registry. The application host supplies that registry
// and dispatches these owned requests to ui2's UI thread. Defaults fail explicitly.
// Context is an owned interface so callback backing state has a real destructor.
// Callbacks borrow it; they must not hide owning captures in plain function fields.
pub interface NativeContext {
	name() string
}

struct EmptyNativeContext {}

fn (_ &EmptyNativeContext) name() string { return 'unconfigured ui2 host' }

pub struct Services {
pub:
	context                NativeContext                                      = EmptyNativeContext{}
	windows                fn (&NativeContext) []WindowSnapshot               = no_windows
	create                 fn (&NativeContext, &WindowConfig) !WindowSnapshot = unavailable_create
	operation              fn (&NativeContext, NativeOperation) !             = unavailable_operation
	emit                   fn (&NativeContext, NativeEvent) !                 = unavailable_emit
	project                fn (&NativeContext, &string) ?ProjectInfo          = no_project
	remote                 fn (&NativeContext, &string) ?RemoteLaunch         = no_remote
	appearance             fn (&NativeContext, &string) Appearance            = default_appearance
	plugin_frame           fn (&NativeContext) ?string                        = no_plugin_frame
	reopen_client          fn (&NativeContext, &string)                       = no_client_resources
	primary_monitor        fn (&NativeContext) ?Monitor                       = no_monitor
	linux_prepare          fn (&NativeContext, &WindowConfig) PreparedWindow  = unchanged_linux_geometry
	wayland                fn (&NativeContext) bool                = not_wayland
	group_select           fn (&NativeContext, &string) !          = unavailable_group_select
	new_project_tab_target fn (&NativeContext, &Launch) ![]string  = no_tab_target
	join_group             fn (&NativeContext, &string, &string) ! = unavailable_join_group
	external_url           fn (&NativeContext, &string) !          = unavailable_external_url
}

fn no_windows(_ &NativeContext) []WindowSnapshot { return []WindowSnapshot{} }

fn unavailable_create(_ &NativeContext, _ &WindowConfig) !WindowSnapshot {
	return error('native ui2 multi-window creation adapter is unavailable')
}

fn unavailable_operation(_ &NativeContext, request NativeOperation) ! {
	return error('native ui2 operation ${request.kind} for ${request.label} is unavailable')
}

fn unavailable_emit(_ &NativeContext, event NativeEvent) ! {
	return error('native ui2 event ${event.kind} for ${event.label} is unavailable')
}

fn no_project(_ &NativeContext, _ &string) ?ProjectInfo { return none }

fn no_remote(_ &NativeContext, _ &string) ?RemoteLaunch { return none }

fn default_appearance(_ &NativeContext, _ &string) Appearance { return Appearance{} }

fn no_plugin_frame(_ &NativeContext) ?string { return none }

fn no_client_resources(_ &NativeContext, _ &string) {}

fn no_monitor(_ &NativeContext) ?Monitor { return none }

fn unchanged_linux_geometry(_ &NativeContext, config &WindowConfig) PreparedWindow {
	return PreparedWindow{ config: config.clone() }
}

fn not_wayland(_ &NativeContext) bool { return false }

fn unavailable_group_select(_ &NativeContext, _ &string) ! {
	return error('native window-group selection adapter is unavailable')
}

fn no_tab_target(_ &NativeContext, _ &Launch) ![]string { return []string{} }

fn unavailable_join_group(_ &NativeContext, _ &string, _ &string) ! {
	return error('native window-group joining adapter is unavailable')
}

fn unavailable_external_url(_ &NativeContext, _ &string) ! {
	return error('native external URL opener is unavailable')
}

struct AppCell implements Drop {
mut:
	state      WindowsState
	services   Services
	configs    []WindowConfig
	config_dir string
	platform   Platform
	creating   chan bool
}

pub struct App implements IClone, Drop {
	cell arc.Arc[AppCell]
}

pub fn new_app(configs []WindowConfig, config_dir string, services Services) App {
	return new_app_for(configs, config_dir, services, native_platform())
}

pub fn new_app_for(configs []WindowConfig, config_dir string, services Services, platform Platform) App {
	gate := chan bool{cap: 1}
	gate <- true
	return App{ cell: arc.new(AppCell{ state: new_windows_state(), services: services, configs: configs, config_dir: config_dir, platform: platform, creating: gate }) }
}

pub fn (a &App) clone() App { return App{ cell: a.cell.clone() } }

pub fn (mut a App) drop() { a.cell.drop() }

fn (mut a AppCell) drop() {
	a.state.drop()
	a.creating.close()
	a.configs = []WindowConfig{}
	a.config_dir = ''
	a.services = Services{}
}

pub fn (a &App) windows_state() WindowsState { return a.cell.get().state.clone() }

fn (a &App) window(label &string) ?WindowSnapshot {
	windows := a.cell.get().services.windows(&a.cell.get().services.context)
	for i in 0 .. windows.len { if windows[i].label == *label { return windows[i].clone() } }
	return none
}

fn (a &App) perform(operation NativeOperation) ! {
	a.cell.get().services.operation(&a.cell.get().services.context, operation)!
}

fn (a &App) warn(message string) {
	a.cell.get().services.emit(&a.cell.get().services.context, NativeEvent{ kind: .warning, title: 'OpenIDEA', body: message }) or { eprintln(err.msg()) }
}

fn (a &App) launch_event(label &string) {
	a.cell.get().services.emit(&a.cell.get().services.context, NativeEvent{ kind: .launch, label: label.clone(), name: launch_event }) or {}
}

pub fn window_project_path(app &App, label &string) ?string {
	if remote := app.cell.get().services.remote(&app.cell.get().services.context, label) {
		return remote_location(remote)
	}
	if project := app.cell.get().services.project(&app.cell.get().services.context, label) {
		if !project.light { return project.root.clone() }
	}
	return none
}

pub fn holds(app &App, label &string) Holds {
	if project := app.cell.get().services.project(&app.cell.get().services.context, label) {
		if project.light { return Holds{ kind: .light_edit } }
		return Holds{ kind: .project, root: project.root.clone() }
	}
	if remote := app.cell.get().services.remote(&app.cell.get().services.context, label) {
		return holds_of_remote(remote)
	}
	if pending := app.cell.get().state.pending(label) { return pending_holds(pending) }
	return Holds{}
}

pub fn project_window_labels(app &App) []string {
	windows := app.cell.get().services.windows(&app.cell.get().services.context)
	mut labels := []string{}
	for i in 0 .. windows.len {
		if auxiliary_parent(windows[i].label) == none { labels << windows[i].label.clone() }
	}
	return sorted_labels(labels)
}

pub fn window_holds(app &App, preferred ?string) []WindowHolds {
	mut labels := project_window_labels(app)
	if label := preferred {
		i := labels.index(label)
		if i >= 0 {
			first := labels[i].clone()
			labels.delete(i)
			labels.insert(0, first)
		}
	}
	mut result := []WindowHolds{}
	for i in 0 .. labels.len {
		result << WindowHolds{ label: labels[i].clone(), holds: holds(app, labels[i]) }
	}
	return result
}

pub fn document_windows(app &App, parent &string) []string {
	windows := app.cell.get().services.windows(&app.cell.get().services.context)
	mut result := []string{}
	for i in 0 .. windows.len {
		if aux := auxiliary(windows[i].label) {
			if aux.parent == *parent && aux.kind.shares_documents() {
				result << windows[i].label.clone()
			}
		}
	}
	return result
}

pub fn close_auxiliary_windows(app &App, parent &string) {
	windows := app.cell.get().services.windows(&app.cell.get().services.context)
	for i in 0 .. windows.len {
		if aux := auxiliary(windows[i].label) {
			if aux.parent == *parent {
				app.perform(NativeOperation{
					kind:  if aux.kind.shares_documents() {
						.destroy
					} else {
						.close
					}
					label: windows[i].label.clone()
				}) or {}
			}
		}
	}
}

pub fn target_window(app &App) ?WindowSnapshot {
	windows := app.cell.get().services.windows(&app.cell.get().services.context)
	for i in 0 .. windows.len { if windows[i].focused { return windows[i].clone() } }
	if last := app.cell.get().state.last_focused() {
		for i in 0 .. windows.len { if windows[i].label == last { return windows[i].clone() } }
	}
	mut labels := []string{}
	for i in 0 .. windows.len { labels << windows[i].label.clone() }
	sorted := sorted_labels(labels)
	if sorted.len > 0 {
		for i in 0 .. windows.len { if windows[i].label == sorted[0] { return windows[i].clone() } }
	}
	return none
}

pub fn find_project_window(app &App, root &string) ?WindowSnapshot {
	windows := app.cell.get().services.windows(&app.cell.get().services.context)
	for i in 0 .. windows.len {
		if auxiliary_parent(windows[i].label) != none { continue }
		if project := app.cell.get().services.project(&app.cell.get().services.context, windows[i].label) {
			if !project.light && project.root == *root { return windows[i].clone() }
		}
	}
	return none
}

pub fn focus(app &App, window &WindowSnapshot) {
	app.cell.get().services.group_select(&app.cell.get().services.context, window.label) or {
		for kind in [NativeOperationKind.unminimize, .show, .focus] {
			app.perform(NativeOperation{ kind: kind, label: window.label.clone() }) or {}
		}
		return
	}
}

pub fn hide_windows(app &App, windows []WindowSnapshot) {
	for i in 0 .. windows.len {
		app.perform(NativeOperation{ kind: .hide, label: windows[i].label.clone() }) or {}
	}
}

pub fn start_quit(app &App) {
	labels := project_window_labels(app)
	if labels.len == 0 {
		app.perform(NativeOperation{ kind: .exit_app }) or {}
		return
	}
	for i in 0 .. labels.len { app.cell.get().state.close_requested(labels[i]) }
	mut any_sent := false
	for i in 0 .. labels.len {
		if window := app.window(labels[i]) {
			app.perform(NativeOperation{ kind: .close, label: window.label.clone() }) or {
				app.cell.get().state.close_settled(labels[i])
				continue
			}
			any_sent = true
		} else {
			app.cell.get().state.close_settled(labels[i])
		}
	}
	if !any_sent {
		if project_window_labels(app).len == 0 {
			app.perform(NativeOperation{ kind: .exit_app }) or {}
		} else {
			app.cell.get().state.set_quitting(false)
		}
	}
}

pub fn continue_quit(app &App, closed ?string) {
	if !app.cell.get().state.quitting() { return }
	labels := project_window_labels(app)
	mut remaining := []string{}
	for i in 0 .. labels.len {
		if label := closed {
			if labels[i] == label { continue }
		}
		remaining << labels[i].clone()
	}
	if remaining.len == 0 {
		app.perform(NativeOperation{ kind: .exit_app }) or {}
		return
	}
	for i in 0 .. remaining.len {
		if app.cell.get().state.is_closing(remaining[i]) { continue }
		if window := app.window(remaining[i]) {
			app.cell.get().state.close_requested(remaining[i])
			app.perform(NativeOperation{ kind: .close, label: window.label.clone() }) or { app.cell.get().state.close_settled(remaining[i]) }
		}
	}
}

pub fn cycle(app &App, current &string, forward bool) {
	if target := cycle_target(project_window_labels(app), current, forward) {
		if window := app.window(target) { focus(app, window) }
	}
}

pub fn focus_any(app &App) {
	if window := target_window(app) { focus(app, window) } else { spawn_window(app, none) }
}

pub fn effective_appearance(app &App, parent_label &string) Appearance {
	if app.cell.get().services.remote(&app.cell.get().services.context, parent_label) != none {
		return global_appearance(app)
	}
	return app.cell.get().services.appearance(&app.cell.get().services.context, parent_label)
}

pub fn default_aux_frame_color(app &App, parent &WindowSnapshot, parent_label &string) Color {
	if hex := app.cell.get().services.plugin_frame(&app.cell.get().services.context) {
		if color := hex_color(hex) { return color }
	}
	appearance := effective_appearance(app, parent_label)
	os_dark := (appearance.sync_with_os || appearance.theme == 'system') && parent.os_dark
	return frame_color(appearance, os_dark)
}

pub fn settings_in_separate_window(app &App, parent_label &string) bool {
	return effective_appearance(app, parent_label).settings_in_separate_window
}

pub fn window_config(app &App) !WindowConfig {
	for i in 0 .. app.cell.get().configs.len {
		if app.cell.get().configs[i].label == main_label {
			return app.cell.get().configs[i].clone()
		}
	}
	if app.cell.get().configs.len > 0 { return app.cell.get().configs[0].clone() }
	return error('no window configuration')
}

pub fn decorate_csd(app &App, window &WindowSnapshot) {
	if app.cell.get().platform == .linux && app.cell.get().services.wayland(&app.cell.get().services.context) {
		app.perform(NativeOperation{ kind: .decorations, label: window.label.clone(), enabled: true }) or {}
	}
}

pub fn apply_zoom(app &App, window &WindowSnapshot) {
	appearance := global_appearance(app)
	if appearance.zoom != 100 {
		app.perform(NativeOperation{ kind: .zoom, label: window.label.clone(), value: f64(appearance.zoom) / 100 }) or {}
	}
}

pub fn align_titlebar(app &App, window &WindowSnapshot, opens_project bool) {
	appearance := global_appearance(app)
	app.perform(NativeOperation{ kind: .titlebar_height, label: window.label.clone(), value: initial_titlebar_height(appearance, opens_project) }) or {}
}

pub fn build_project_window(app &App, source WindowConfig) !WindowSnapshot {
	mut config := source
	visible := app.cell.get().platform == .macos && config.visible
	focused := config.focus
	if visible { config.visible = false }
	app.cell.get().services.reopen_client(&app.cell.get().services.context, config.label)
	appearance := global_appearance(app)
	mut plugin_frame := []Color{}
	if hex := app.cell.get().services.plugin_frame(&app.cell.get().services.context) {
		if color := hex_color(hex) { plugin_frame << color }
	}
	config.background_color = if plugin_frame.len > 0 {
		plugin_frame[0]
	} else {
		frame_color(appearance, false)
	}
	mut show_after_build := false
	if app.cell.get().platform == .linux {
		prepared := app.cell.get().services.linux_prepare(&app.cell.get().services.context, config)
		config = prepared.config.clone()
		show_after_build = prepared.show_after_build
	}
	if app.cell.get().platform == .windows {
		if monitor := app.cell.get().services.primary_monitor(&app.cell.get().services.context) {
			size, minimum := fit_new_window(Size{config.width, config.height}, Size{config.min_width, config.min_height}, Size{monitor.work.width / monitor.scale, monitor.work.height / monitor.scale})
			config.width = size.width
			config.height = size.height
			config.min_width = minimum.width
			config.min_height = minimum.height
		}
	}
	window := app.cell.get().services.create(&app.cell.get().services.context, config) or { return error('cannot create window: ${err.msg()}') }
	decorate_csd(app, window)
	apply_zoom(app, window)
	if app.cell.get().platform == .macos {
		align_titlebar(app, window, app.cell.get().state.opens_project(window.label))
	}
	if plugin_frame.len == 0 && (appearance.sync_with_os || appearance.theme == 'system') && window.os_dark {
		app.perform(NativeOperation{ kind: .background, label: window.label.clone(), color: frame_color(appearance, true) }) or {}
	}
	if show_after_build || visible {
		app.perform(NativeOperation{ kind: .show, label: window.label.clone() })!
	}
	if visible && focused {
		app.perform(NativeOperation{ kind: .focus, label: window.label.clone() }) or {}
	}
	return window
}

pub fn open_popup_in_browser(app &App, url &string) bool {
	parsed := urllib.parse(*url) or { return false }
	scheme := parsed.scheme.to_lower()
	if scheme == 'http' || scheme == 'https' {
		app.cell.get().services.external_url(&app.cell.get().services.context, url) or { app.warn('cannot open ${*url}: ${err.msg()}') }
	}
	// Native ui2 never creates an embedded browser window.
	return false
}

fn global_appearance(app &App) Appearance {
	label := ''
	return app.cell.get().services.appearance(&app.cell.get().services.context, label)
}
