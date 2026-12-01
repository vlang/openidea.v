module toolregistry

pub enum ToolKind {
	language_server
	debugger
	plugin
	formatter
	cli
}

pub struct Fixed {
pub:
	version string
	url     string
	sha256  string
}

pub struct GitHub {
pub:
	repo string
}

pub struct GitHubTag {
pub:
	repo string
	tag  string
}

pub struct HashiCorp {
pub:
	product string
}

pub struct EclipseJdtls {}

pub struct OpenVsx {
pub:
	namespace string
	extension string
}

pub struct MavenCentral {
pub:
	group    string
	artifact string
}

pub type ReleaseSource = EclipseJdtls
	| Fixed
	| GitHub
	| GitHubTag
	| HashiCorp
	| MavenCentral
	| OpenVsx

pub struct Bundled {
pub:
	filename string
	version  string
	bytes    []u8
}

pub struct Rustup {
pub:
	component string
}

pub struct Npm {
pub:
	packages []string
}

pub struct Go {
pub:
	module_path string
}

pub struct PipVenv {
pub:
	package string
}

pub struct PipUser {
pub:
	package     string
	module_name string
}

pub struct PipTarget {
pub:
	package     string
	module_name string
}

pub struct Gem {
pub:
	gem string
}

pub struct GemActive {
pub:
	gem string
}

pub struct DotnetTool {
pub:
	package string
}

pub struct Release {
pub:
	source ReleaseSource
	assets []AssetRule
	locate []string
}

pub type Method = Bundled
	| DotnetTool
	| Gem
	| GemActive
	| Go
	| Npm
	| PipTarget
	| PipUser
	| PipVenv
	| Release
	| Rustup

pub fn (method &Method) label() string {
	return match method {
		Bundled { 'Bundled' }
		Rustup { 'rustup' }
		Npm { 'npm' }
		Go { 'go install' }
		Gem { 'gem' }
		GemActive { 'gem (project Ruby)' }
		DotnetTool { 'dotnet tool' }
		PipVenv { 'pip (virtualenv)' }
		PipUser { 'pip --user' }
		PipTarget { 'pip (private copy)' }
		Release {
			match method.source {
				HashiCorp { 'HashiCorp release' }
				EclipseJdtls { 'Eclipse download' }
				OpenVsx { 'Open VSX' }
				MavenCentral { 'Maven Central' }
				Fixed { 'Verified download' }
				else { 'GitHub release' }
			}
		}
	}
}

pub struct VersionQuery {
pub:
	command string
	args    []string
}

pub struct RuntimeRequirement {
pub:
	command string
	reason  string
}

pub struct PluginHost {
pub:
	plugin string
	host   string
}

pub struct ToolSpec {
pub:
	name     string
	display  string
	kind     ToolKind
	commands []string
	method   Method
	fallback ?Method
	version  ?VersionQuery
	homepage string
	needs    []RuntimeRequirement
}

pub fn (spec &ToolSpec) asset_rules() []AssetRule {
	method := &spec.method
	if method is Release {
		return method.assets.clone()
	}
	return []
}
