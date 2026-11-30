module sdkapply

import x.json2

// Settings is an owned snapshot of the settings module's JSON-compatible data.
// The settings parser and its version-manager discovery belong to other files.
// Public getters borrow this snapshot; returned strings/trees are independent.
pub struct Settings {
pub mut:
	values   json2.Any = json2.Any(map[string]json2.Any{})
	services Services
}

pub struct LanguageServerConfig {
pub mut:
	name                    string
	command                 string
	args                    []string
	env                     map[string]string
	requires_env            []string
	root_markers            []string
	require_root_marker     bool
	initialization_options  json2.Any = json2.Any(json2.Null{})
	settings                json2.Any = json2.Any(json2.Null{})
	install_hint            ?string
	connect                 ?string
	fallback                bool
	replaces                []string
	features                []string
	code_action_kinds       []string
	max_java                ?u32
	launch_error            ?string
	tsserver_project        bool
	tsserver_project_extras ProjectExtras
	resync_on_configuration bool
	display_name            ?string
	pinned                  ?string
	services                Services
}

pub struct ProjectExtras {
pub mut:
	extensions []string
	paths      map[string][]string
}

pub struct LanguageConfig {
pub mut:
	id               string
	language_servers []LanguageServerConfig
}

pub struct LanguageServerSettings {
pub mut:
	command                string
	enabled                bool = true
	languages              []string
	root_markers           []string
	args                   ?[]string
	env                    map[string]string
	features               ?[]string
	code_action_kinds      ?[]string
	initialization_options json2.Any = json2.Any(json2.Null{})
	settings               json2.Any = json2.Any(json2.Null{})
}

pub struct RunConfig {
pub mut:
	id       string
	kind     string
	command  string
	args     []string
	cwd      ?string
	env      map[string]string
	detected bool
	extras   RunExtras
}

pub struct RunExtras {
pub mut:
	target ?string
	params map[string]string
}

pub struct Jdk {
pub mut:
	home  string
	major u32
}

pub struct Version {
pub:
	major u32
	minor u32
}

pub struct RustBin {
pub:
	bin       string
	toolchain ?string
}

pub struct ToolInstallEnvironment {
pub mut:
	commands map[string]string
	env      map[string]string
}

pub enum UserPathProblem {
	missing
	invalid
}

pub struct UserPathError {
pub:
	problem UserPathProblem
}

pub fn (e UserPathError) msg() string { return e.problem.str() }

pub fn (e UserPathError) code() int { return int(e.problem) }

pub struct OptionalPath {
pub:
	value ?string
}

pub struct OptionalJdk {
pub:
	value ?Jdk
}

pub struct JdkSetting {
pub:
	path string
	jdk  ?Jdk
}

pub struct SettingsText {
pub:
	file ?string
	text string
}

pub struct JavaCompliance {
pub:
	tag   string
	value string
}

pub struct CommandPath {
pub:
	command string
	path    string
}

pub enum InspectionLevel {
	error
	warning
	weak_warning
	information
	hint
}

pub struct InspectionOverride {
pub:
	enabled  ?bool
	severity ?InspectionLevel
}

pub struct InspectionSettings {
pub mut:
	active map[string]InspectionOverride
}

pub const python_servers = ['basedpyright', 'pyright', 'ty', 'pyrefly', 'pylsp', 'jedi-language-server',
	'ruff', 'djlsp']
pub const py_runners = ['uv', 'poetry', 'pdm']
pub const serial_version_inspection = 'java:missing-serial-version'
const defaults = 'org.eclipse.jdt.core.compiler.problem.forbiddenReference=warning\norg.eclipse.jdt.core.compiler.problem.discouragedReference=warning\n'

pub fn (s &Settings) clone() Settings {
	return Settings{ values: j_clone(&s.values), services: s.services }
}

pub fn (s &Settings) text(path string) string {
	v := j_path(&s.values, path) or { return '' }
	return j_string(&v) or { '' }
}

pub fn (s &Settings) flag(path string, fallback bool) bool {
	v := j_path(&s.values, path) or { return fallback }
	if v is bool { return v }
	return fallback
}

pub fn (s &Settings) number(path string) int {
	v := j_path(&s.values, path) or { return 0 }
	return v.int()
}

pub fn (s &Settings) strings(path string) []string {
	v := j_path(&s.values, path) or { return []string{} }
	return j_strings(&v)
}

pub fn (mut s Settings) set(path string, value json2.Any) { j_set_path(mut s.values, path, value) }

pub fn (mut s Settings) set_text(path string, value string) { s.set(path, json2.Any(value)) }

pub fn (s &Settings) server_settings(name string) ?LanguageServerSettings {
	servers := j_path(&s.values, 'languageServers') or { return none }
	value := j_get(&servers, name) or { return none }
	return decode_server_settings(&value)
}

pub fn (c &LanguageServerConfig) clone() LanguageServerConfig {
	return LanguageServerConfig{
		name:                    c.name.clone()
		command:                 c.command.clone()
		args:                    c.args.clone()
		env:                     c.env.clone()
		requires_env:            c.requires_env.clone()
		root_markers:            c.root_markers.clone()
		require_root_marker:     c.require_root_marker
		initialization_options:  j_clone(&c.initialization_options)
		settings:                j_clone(&c.settings)
		install_hint:            clone_optional_string(c.install_hint)
		connect:                 clone_optional_string(c.connect)
		fallback:                c.fallback
		replaces:                c.replaces.clone()
		features:                c.features.clone()
		code_action_kinds:       c.code_action_kinds.clone()
		max_java:                c.max_java
		launch_error:            clone_optional_string(c.launch_error)
		tsserver_project:        c.tsserver_project
		tsserver_project_extras: c.tsserver_project_extras.clone()
		resync_on_configuration: c.resync_on_configuration
		display_name:            clone_optional_string(c.display_name)
		pinned:                  clone_optional_string(c.pinned)
		services:                c.services
	}
}

pub fn (p &ProjectExtras) clone() ProjectExtras {
	mut paths := map[string][]string{}
	for key, value in p.paths { paths[key.clone()] = value.clone() }
	return ProjectExtras{ extensions: p.extensions.clone(), paths: paths }
}

pub fn (c &RunConfig) clone() RunConfig {
	return RunConfig{
		id:       c.id.clone()
		kind:     c.kind.clone()
		command:  c.command.clone()
		args:     c.args.clone()
		cwd:      clone_optional_string(c.cwd)
		env:      c.env.clone()
		detected: c.detected
		extras:   RunExtras{ target: clone_optional_string(c.extras.target), params: c.extras.params.clone() }
	}
}

pub fn (j &Jdk) clone() Jdk { return Jdk{ home: j.home.clone(), major: j.major } }

fn clone_optional_string(value ?string) ?string {
	if text := value { return text.clone() }
	return none
}

fn decode_server_settings(value &json2.Any) LanguageServerSettings {
	mut out := LanguageServerSettings{
		command:      j_text(value, 'command')
		enabled:      j_flag(value, 'enabled', true)
		languages:    j_string_list(value, 'languages')
		root_markers: j_string_list(value, 'rootMarkers')
	}
	if args := j_get(value, 'args') {
		if j_is_array(&args) { out.args = j_strings(&args) }
	}
	if features := j_get(value, 'features') {
		if j_is_array(&features) { out.features = j_strings(&features) }
	}
	if kinds := j_get(value, 'codeActionKinds') {
		if j_is_array(&kinds) { out.code_action_kinds = j_strings(&kinds) }
	}
	if env := j_get(value, 'env') { out.env = j_string_map(&env) }
	if init := j_get(value, 'initializationOptions') { out.initialization_options = j_clone(&init) }
	if settings := j_get(value, 'settings') { out.settings = j_clone(&settings) }
	return out
}
