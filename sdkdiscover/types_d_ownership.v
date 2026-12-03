module sdkdiscover

import time
import toml

pub const version_timeout = 4 * time.second
pub const conda_env_list_timeout = 12 * time.second
pub const project_venvs = ['.venv', 'venv', 'env', '.env']
pub const pipfile_max_depth = 10
pub const default_hatch_env = 'default'
pub const conda_names = ['miniconda3', 'anaconda3', 'miniforge3', 'mambaforge', 'micromamba']
pub const node_managers = [Candidate{ path: '.nvm/versions/node', source: 'nvm' },
	Candidate{ path: '.volta/tools/image/node', source: 'volta' },
	Candidate{ path: '.local/share/fnm/node-versions', source: 'fnm' }]

pub enum SdkKind {
	python
	node
	php
	package_manager
	rust
	go
	typescript
	jdk
	maven
	ruby
	zig
	dotnet
	flutter
}

pub enum Tool {
	python
	node
	go
	java
	maven
	ruby
	zig
}

pub enum Host {
	windows
	mac
	unix
}

pub fn current() Host {
	$if windows {
		return .windows
	} $else $if macos {
		return .mac
	} $else {
		return .unix
	}
}

pub struct Sdk implements IClone {
pub mut:
	path    string
	name    string
	version ?string
	source  string
	home    ?string
	extra   ?string
}

pub fn (s &Sdk) clone() Sdk {
	return Sdk{ path: s.path.clone(), name: s.name.clone(), version: clone_optional(s.version), source: s.source.clone(), home: clone_optional(s.home), extra: clone_optional(s.extra) }
}

fn clone_optional(value ?string) ?string {
	if text := value { return text.clone() }
	return none
}

pub struct Candidate implements IClone {
pub mut:
	path   string
	source string
}

pub fn (c &Candidate) clone() Candidate {
	return Candidate{ path: c.path.clone(), source: c.source.clone() }
}

pub struct HatchEnv implements IClone {
pub:
	project string
	name    string
}

pub fn (h &HatchEnv) clone() HatchEnv {
	return HatchEnv{ project: h.project.clone(), name: h.name.clone() }
}

pub struct HatchConfig {
pub:
	project  string
	settings toml.Any
}

pub struct Jdk implements IClone {
pub:
	home  string
	major u32
}

pub fn (j &Jdk) clone() Jdk { return Jdk{ home: j.home.clone(), major: j.major } }

// These callbacks are the imports owned by other, not-yet-ported Rust files.
// Native filesystem/process discovery stays in this module; callers install the
// complete version-manager, Ruby, Flutter and Java registries at this boundary.
pub struct Services {
pub:
	pinned_install    fn (&string, Tool) ?string = missing_pin
	installs          fn (Tool) []Candidate      = missing_installs
	manager_of        fn (&string) ?string       = missing_manager
	is_shims_dir      fn (&string) bool          = native_is_shims_dir
	rescan_jdks       fn () []Jdk                = missing_jdks
	is_downloaded_jdk fn (&string) bool          = missing_jdk_source
	is_added_jdk      fn (&string) bool          = missing_jdk_source
	ruby_detect       fn (&string) []Sdk         = missing_ruby
	flutter_detect    fn () []Sdk                = missing_flutter
	native_typescript fn (&string) bool          = missing_native_typescript
}

pub struct Discovery {
pub:
	services Services
}

fn missing_pin(_ &string, _ Tool) ?string {
	panic('sdkdiscover: pinned::pinned_install adapter is not installed')
}

fn missing_installs(_ Tool) []Candidate {
	panic('sdkdiscover: version_managers::installs adapter is not installed')
}

fn missing_manager(_ &string) ?string {
	panic('sdkdiscover: version_managers::manager_of adapter is not installed')
}

fn missing_jdks() []Jdk { panic('sdkdiscover: java::rescan_jdks adapter is not installed') }

fn missing_jdk_source(_ &string) bool {
	panic('sdkdiscover: Java installed/downloaded registry adapter is not installed')
}

fn missing_ruby(_ &string) []Sdk { panic('sdkdiscover: ruby::detect adapter is not installed') }

fn missing_flutter() []Sdk { panic('sdkdiscover: flutter::detect adapter is not installed') }

fn missing_native_typescript(_ &string) bool {
	panic('sdkdiscover: npm::native_typescript adapter is not installed')
}

pub fn tool_of(kind SdkKind) ?Tool {
	return match kind {
		.python { Tool.python }
		.node { Tool.node }
		.go { Tool.go }
		.jdk { Tool.java }
		.maven { Tool.maven }
		.ruby { Tool.ruby }
		.zig { Tool.zig }
		else { none }
	}
}

// An empty root denotes no project, matching the upstream optional argument.
pub fn detect(kind SdkKind, root_borrow &string) []Sdk {
	root := root_borrow.clone()
	return Discovery{}.detect(kind, root)
}

pub fn (d &Discovery) detect(kind SdkKind, root_borrow &string) []Sdk {
	root := root_borrow.clone()

	mut out := match kind {
		.python { d.python(root, ''.to_owned()) }
		.node { d.node() }
		.php { d.php() }
		.package_manager { package_managers() }
		.rust { rust() }
		.go { d.go() }
		.typescript { d.typescript(root) }
		.jdk { d.jdk() }
		.maven { d.maven() }
		.ruby { d.services.ruby_detect(root) }
		.zig { d.zig() }
		.dotnet { dotnet() }
		.flutter { d.services.flutter_detect() }
	}
	if root != '' { d.pinned_first(mut out, kind, root) }
	return out
}

pub fn (d &Discovery) pinned_first(mut sdks []Sdk, kind SdkKind, root_borrow &string) {
	root := root_borrow.clone()

	tool := tool_of(kind) or { return }
	dir := d.services.pinned_install(root, tool) or { return }
	mut found := -1
	for i in 0 .. sdks.len {
		if starts_path(sdks[i].path, dir) {
			found = i
			break
		}
	}
	if found < 0 { return }
	mut at := 0
	for at < found && sdks[at].source in ['venv', 'pipenv', 'hatch'] { at++ }
	item := sdks[found].clone()
	sdks.delete(found)
	sdks.insert(at, item)
}
