module windowmanager

pub const launch_event = 'openidea://launch'
pub const main_label = 'main'
pub const prefix = 'project-'
pub const cascade = 28.0
pub const settings_size = Size{980, 720}
pub const settings_min_size = Size{900, 700}
pub const comparison_size = Size{1100, 720}
pub const comparison_min_size = Size{640, 360}
pub const diff_size = Size{1100, 720}
pub const diff_min_size = Size{640, 360}
pub const editor_size = Size{1100, 720}
pub const editor_min_size = Size{640, 360}
pub const deployment_size = Size{1400, 900}
pub const deployment_min_size = Size{800, 500}
pub const new_project_size = Size{860, 620}
pub const new_project_min_size = Size{720, 480}
pub const clone_size = Size{920, 620}
pub const clone_min_size = Size{640, 420}
pub const connect_size = Size{600, 460}
pub const connect_min_size = Size{520, 380}
pub const aux_state_file = 'auxiliary-windows.json'
pub const fit_on_main_timeout_ms = 2000
pub const titlebar_height = 40.0
pub const compact_height = 32.0
pub const compact_header_height = 30.0
pub const all_aux_kinds = [AuxKind.settings, .comparison, .diff, .editor, .deployment, .new_project,
	.clone, .connect]
pub const parent_actions = ['app.quit', 'file.settings', 'file.projectStructure',
	'file.newProjectsSettings']

pub struct Size {
pub:
	width  f64
	height f64
}

pub struct Point {
pub:
	x f64
	y f64
}

pub struct Bounds {
pub:
	x      f64
	y      f64
	width  f64
	height f64
}

pub struct Color {
pub:
	r u8
	g u8
	b u8
	a u8 = 255
}

pub struct Launch implements IClone {
pub mut:
	project           ?string
	files             []string
	remote            ?RemoteLaunch
	settings_page     ?string
	new_projects      bool
	positions         []FilePosition
	comparison        ?ComparisonLaunch
	diff_window       ?DiffLaunch
	diff              ?DiffFilesLaunch
	diff_before_files bool
	deployment        ?DeploymentLaunch
	editor            ?EditorLaunch
	clone_url         ?string
}

pub struct EditorLaunch implements IClone {
pub mut:
	path       ?string
	input      ?string
	line       ?u32
	column     ?u32
	end_line   ?u32
	end_column ?u32
}

pub struct DeploymentLaunch implements IClone {
pub:
	server string
	paths  []string
}

pub struct ComparisonRevision implements IClone {
pub:
	rev   string
	label string
}

pub struct ComparisonScope implements IClone {
pub:
	paths        []string
	repositories ?[]string
}

pub struct ComparisonLaunch implements IClone {
pub:
	from  ComparisonRevision
	to    ?ComparisonRevision
	scope ?ComparisonScope
	repo  ?string
}

pub enum DiffKind {
	rev
	worktree
	file
	text
	history
}

// The tag determines the source variant. Optional strings preserve None versus Some("").
pub struct DiffSide implements IClone {
pub mut:
	kind         DiffKind
	rev          string
	path         ?string
	label        ?string
	label_detail ?string
	text         string
	id           string
}

pub struct DiffLaunch implements IClone {
pub mut:
	path      string
	left      DiffSide
	middle    ?DiffSide
	right     DiffSide
	line      ?u32
	line_side ?DiffLineSide
	col       ?u32
	chain     ?[]DiffLaunch
}

pub enum DiffLineSide {
	left
	middle
	right
}

pub struct DiffFilesLaunch implements IClone {
pub:
	left  string
	right string
}

pub struct FilePosition implements IClone {
pub:
	path   string
	line   u32
	column u32
}

pub enum RemoteKind {
	ssh
	wsl
	dev_container
}

pub struct RemoteTarget implements IClone {
pub:
	kind   RemoteKind
	name   string
	config string
}

pub struct RemoteLaunch implements IClone {
pub:
	target RemoteTarget
	path   string
}

pub struct AuxGeometry {
pub mut:
	width     f64
	height    f64
	maximized bool
}

pub enum AuxKind {
	settings
	comparison
	diff
	editor
	deployment
	new_project
	clone
	connect
}

pub struct Auxiliary implements IClone {
pub:
	kind   AuxKind
	parent string
}

pub enum MenuDestinationKind {
	own
	parent
	close
}

pub struct MenuDestination implements IClone {
pub:
	kind  MenuDestinationKind
	label string
	raise bool
}

pub enum OpenOutcomeKind {
	focused
	opened
	current
}

pub struct OpenOutcome implements IClone {
pub:
	kind  OpenOutcomeKind
	label string
}

pub enum HoldsKind {
	nothing
	light_edit
	project
	wsl
	other
}

pub struct Holds implements IClone {
pub:
	kind   HoldsKind
	root   string
	distro string
}

pub struct WindowHolds implements IClone {
pub:
	label string
	holds Holds
}

pub enum OpenStepKind {
	focus
	files
	launch
	new_window
	new_remote
}

pub struct OpenStep implements IClone {
pub mut:
	kind    OpenStepKind
	label   string
	files   []string
	project ?string
	launch  Launch
	remote  RemoteLaunch
}

enum ProjectTargetKind {
	window
	step
}

struct ProjectTarget implements IClone {
	kind  ProjectTargetKind
	root  string
	label string
	step  int
}

pub struct PathEntry implements IClone {
pub:
	path   string
	is_dir bool
}

pub struct AuxWindow implements IClone {
pub:
	kind       AuxKind
	title      string
	size       Size
	min_size   Size
	launch     Launch
	background ?string
}

pub struct Appearance implements IClone {
pub mut:
	theme                       string = 'light'
	sync_with_os                bool
	preferred_dark_theme        string = 'dark'
	preferred_light_theme       string = 'light'
	zoom                        int    = 100
	compact_mode                bool
	show_main_toolbar           bool = true
	settings_in_separate_window bool = true
}

pub struct MenuSettingsLaunch implements IClone {
pub:
	parent       string
	page         ?string
	new_projects bool
}

pub struct CliTarget implements IClone {
pub:
	path   string
	line   ?u32
	column ?u32
}

pub struct CliPosition {
pub:
	line   u32
	column u32
}

pub fn (mut launch Launch) add_positions(positions &[]FilePosition) {
	for i in 0 .. positions.len {
		position := &(*positions)[i]
		if position.path !in launch.files { continue }
		mut next := []FilePosition{}
		for j in 0 .. launch.positions.len {
			if launch.positions[j].path != position.path { next << launch.positions[j].clone() }
		}
		next << position.clone()
		launch.positions = next
	}
}

pub fn (l &Launch) project_path() ?string {
	if p := l.project { return p.clone() }
	return none
}

pub fn (l &Launch) remote_launch() ?RemoteLaunch {
	if r := l.remote { return r.clone() }
	return none
}

pub fn (l &Launch) diff_files() ?DiffFilesLaunch {
	if d := l.diff { return d.clone() }
	return none
}

pub fn (l &Launch) window_diff() ?DiffLaunch {
	if d := l.diff_window { return d.clone() }
	return none
}

pub fn (l &Launch) is_empty() bool { return l == Launch{} }

pub fn (step &OpenStep) project_path() ?string {
	if path := step.project { return path.clone() }
	return none
}

pub fn (aux &AuxWindow) background_value() ?string {
	if text := aux.background { return text.clone() }
	return none
}

pub fn (kind AuxKind) name() string {
	return match kind {
		.settings { 'settings' }
		.comparison { 'comparison' }
		.diff { 'diff' }
		.editor { 'editor' }
		.deployment { 'deployment' }
		.new_project { 'new-project' }
		.clone { 'clone' }
		.connect { 'connect' }
	}
}

pub fn (kind AuxKind) multiple() bool { return kind in [.comparison, .diff, .editor] }

pub fn (kind AuxKind) dialog() bool { return kind in [.settings, .new_project, .clone, .connect] }

pub fn (kind AuxKind) shares_documents() bool { return !kind.dialog() }

pub fn (kind AuxKind) runs_menu_in_parent() bool { return kind.dialog() }

pub fn (kind AuxKind) needs_project() bool { return !kind.dialog() }

pub fn (kind AuxKind) min_size() Size {
	return match kind {
		.settings { settings_min_size }
		.comparison { comparison_min_size }
		.diff { diff_min_size }
		.editor { editor_min_size }
		.deployment { deployment_min_size }
		.new_project { new_project_min_size }
		.clone { clone_min_size }
		.connect { connect_min_size }
	}
}

pub fn (kind AuxKind) default_size() Size {
	return match kind {
		.settings { settings_size }
		.comparison { comparison_size }
		.diff { diff_size }
		.editor { editor_size }
		.deployment { deployment_size }
		.new_project { new_project_size }
		.clone { clone_size }
		.connect { connect_size }
	}
}
