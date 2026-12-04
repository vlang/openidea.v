module pluginuipoints

pub const services_location = 'services'
pub const menus = 'menus'
pub const keymaps = 'keymaps'
pub const status_bar = 'statusBar'
pub const settings_point = 'settings'
pub const views = 'views'
pub const custom_editors = 'customEditors'
pub const editor_panels = 'editorPanels'
pub const overlays = 'overlays'
pub const dialogs = 'dialogs'
pub const run_anything_point = 'runAnything'
pub const web_points = [views, custom_editors, editor_panels, overlays, dialogs]
pub const file_icons = 'fileIcons'
pub const marker_icons = 'markerIcons'
pub const file_templates = 'fileTemplates'
pub const commit_checks = 'commitChecks'
pub const server_commands = 'serverCommands'
const view_item_menu = 'viewItem.context'
const commit_message_menu = 'commit.message'
const services_menus = ['services.context', 'services.toolbar']
const menu_ids = ['editor.context', 'projectView.context', 'editorTab.context', 'tools',
	view_item_menu, commit_message_menu, 'editor.title', 'mainToolbar', 'problems.context',
	'searchResults.context', 'services.context', 'services.toolbar']
const max_title = 256
const max_settings = 200
const max_patterns = 16
const escape = 'Escape'
const modifiers = ['Meta', 'Ctrl', 'Alt', 'Shift']
const named_keys = ['Enter', 'Escape', 'Tab', 'Space', 'Backspace', 'Delete', 'Insert', 'Home',
	'End', 'PageUp', 'PageDown', 'Up', 'Down', 'Left', 'Right', 'Minus', 'Equal', 'Comma', 'Period',
	'Slash', 'Semicolon', 'Quote']
const max_frames = 16
const editor_panel_width = [u32(40), 400]
pub const overlay_anchors = ['top-left', 'top-center', 'top-right', 'middle-left', 'center',
	'middle-right', 'bottom-left', 'bottom-center', 'bottom-right']
const overlay_size = [u32(40), 800]
const dialog_width = [u32(320), 1600]
const dialog_height = [u32(200), 1200]
const max_template = 256 << 10
const max_catalog_entries = 20000

// This boundary contains the exact data queried from the validated ide_extension
// manifest. admitted_api_minors records whether 1.m.u64::MAX satisfies its engine
// requirement; it is not inferred from an approximate semver minimum.
pub struct Package implements IClone {
pub mut:
	name                string
	dir                 string
	legacy              bool
	admitted_api_minors []u64 = [u64(0)]
	wasm                ?string
	command_ids         []string
	declared_views      []DeclaredView
	capabilities        []string
	services            Services
}

pub struct DeclaredView implements IClone {
pub:
	id      string
	has_web bool
}

// json is the source's intentionally dynamic JSON value, serialized as UTF-8.
// No executable page or browser transport is installed by these declarations.
pub struct UiDecl implements IClone {
pub mut:
	key    string
	label  string
	json   string
	files  []string
	assets []Asset
}

pub struct Asset implements IClone {
pub:
	id   string
	text string
}

pub struct MenuDecl implements IClone {
pub:
	menu    string @[required]
	command string @[required]
	when    ?string
	view    ?string
	submenu ?string
}

pub struct KeymapDecl implements IClone {
pub:
	command string @[required]
	key     string @[required]
	mac     ?string
	when    ?string
}

pub struct StatusDecl implements IClone {
pub:
	id       string @[required]
	text     string @[required]
	tooltip  ?string
	command  ?string
	align    string = 'right'
	priority u32
}

pub struct SettingsDecl implements IClone {
pub:
	title  ?string
	schema ?string
	pages  []SettingsPage
}

pub struct SettingsPage implements IClone {
pub:
	id      string @[required]
	title   string @[required]
	schema  string @[required]
	actions []SettingsAction
}

pub struct SettingsAction implements IClone {
pub:
	title   string @[required]
	command string @[required]
}

pub struct SettingExample implements IClone {
pub:
	text  string @[required]
	style string @[required]
}

pub struct SettingSchema implements IClone {
pub:
	key           string
	kind          string
	title         string
	description   ?string
	default_value string = 'null'
	options       ?[]string
	multiline     bool
	group         ?string
	example       ?SettingExample
	items         []SettingSchema
	properties    []SettingSchema
}

struct RawProperty implements IClone {
	key string
	raw string
}

struct SchemaFile implements IClone {
	properties []RawProperty
}

struct Properties implements IClone {
	fields []RawProperty
}

type PropertyValues = []RawProperty

struct ArraySchema implements IClone {
	items string
}

pub struct ViewDecl implements IClone {
pub:
	id        string @[required]
	title     string @[required]
	icon      ?string
	location  string = 'right'
	secondary ?bool
	group     ?string
	when      ?string
	detail    bool @[omitempty]
	header    ?string
	web       ?string
pub mut:
	frames []string @[omitempty]
}

pub struct CustomEditorDecl implements IClone {
pub:
	id       string   @[required]
	title    string   @[required]
	patterns []string @[required]
	priority string = 'default'
	layout   string = 'tab'
	web      ?string
	binary   ?bool
pub mut:
	frames []string @[omitempty]
}

pub struct EditorPanelDecl implements IClone {
pub:
	id    string @[required]
	web   string @[required]
	width u32    @[required]
	when  ?string
pub mut:
	frames []string @[omitempty]
}

pub struct OverlayDecl implements IClone {
pub:
	id          string @[required]
	web         string @[required]
	width       u32    @[required]
	height      u32    @[required]
	anchor      string = 'bottom-right'
	when        ?string
	interactive bool = true
}

pub struct DialogDecl implements IClone {
pub:
	id     string @[required]
	title  string @[required]
	web    string @[required]
	width  u32    @[required]
	height u32    @[required]
}

pub struct FileIconDecl implements IClone {
pub:
	id        string @[required]
	patterns  []string
	icon      string  @[required]
	icon_dark ?string @[json: 'iconDark']
}

pub struct MarkerIconDecl implements IClone {
pub:
	id        string  @[required]
	icon      string  @[required]
	icon_dark ?string @[json: 'iconDark']
	markers   []string
	tooltip   ?string
}

pub struct FileTemplateDecl implements IClone {
pub:
	id        string @[required]
	name      string @[required]
	extension string
	file_name ?string @[json: 'fileName']
	variables ?[]FileTemplateVariable
	path      string @[required]
}

pub struct FileTemplateVariable implements IClone {
pub:
	name   string @[required]
	prompt string @[required]
}

pub struct CommitCheckDecl implements IClone {
pub:
	id    string @[required]
	title string @[required]
}

pub struct RunAnythingDecl implements IClone {
pub:
	prefix string @[required]
	title  ?string
}

pub struct ServerCommandDecl implements IClone {
pub:
	server  string @[required]
	command string @[required]
	run     string @[required]
}
