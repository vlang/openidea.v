module jdtls

import sync.arc
import time
import x.json2

pub const server_name = 'jdtls'
pub const generated_sources = 'openidea.java.generatedSources'
pub const ready_timeout = 240 * time.second
pub const build_timeout = 20 * 60 * time.second
pub const command_timeout = 120 * time.second
pub const import_wait = 90 * time.second
pub const max_launch_errors = 10
pub const errors_wait = 2 * time.second
pub const gradle_jdk_message_wait = 1500 * time.millisecond
pub const warmup_command = 'openidea.java.configuration.warmup'
pub const update_command = 'openidea.java.updateProjectConfigurations'
pub const access_options = ['org.eclipse.jdt.core.compiler.problem.forbiddenReference',
	'org.eclipse.jdt.core.compiler.problem.discouragedReference']
pub const level_options = ['org.eclipse.jdt.core.compiler.source',
	'org.eclipse.jdt.core.compiler.compliance', 'org.eclipse.jdt.core.compiler.codegen.targetPlatform']
pub const build_files = ['pom.xml', 'build.gradle', 'build.gradle.kts', 'settings.gradle',
	'settings.gradle.kts']
pub const gradle_tooling_failures = [
	'The supplied phased action failed with an exception',
	'Could not run phased build action',
	'Could not run build action',
	'Could not fetch model of type',
]
pub const build_plan_fix = 'make it available in your Maven repository or mirror, or set a version the repository has in pom.xml.'

pub enum ErrorKind {
	cancelled
	unavailable
	protocol
	invalid_input
	not_found
	internal
}

pub struct JavaError implements IClone {
pub:
	kind           ErrorKind
	message        string
	build_problems []string
}

pub fn (e &JavaError) msg() string { return e.message.clone() }

pub fn (e &JavaError) code() int { return int(e.kind) }

fn failure(kind ErrorKind, message string) IError {
	return JavaError{ kind: kind, message: message }
}

fn cancelled() IError { return failure(.cancelled, 'operation cancelled') }

fn is_cancelled_error(err IError) bool {
	if err is JavaError { return err.kind == .cancelled }
	return false
}

fn is_build_problem(err IError) bool {
	if err is JavaError { return err.build_problems.len > 0 }
	return false
}

fn preserve_error(err IError) JavaError {
	if err is JavaError {
		return JavaError{ kind: err.kind, message: err.message.clone(), build_problems: err.build_problems.clone() }
	}
	return JavaError{ kind: .internal, message: err.msg() }
}

pub struct CancellationToken implements IClone, Drop {
	flag arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ flag: arc.new_atomic(false) }
}

pub fn (t &CancellationToken) clone() CancellationToken {
	return CancellationToken{ flag: t.flag.clone() }
}

pub fn (t &CancellationToken) cancel() { t.flag.store(true) }

pub fn (t &CancellationToken) is_cancelled() bool { return t.flag.load() }

pub fn (mut t CancellationToken) drop() { t.flag.drop() }

pub enum JavaBuildStatus {
	failed
	succeeded
	with_errors
	cancelled
}

pub fn java_build_status_from_code(code i64) JavaBuildStatus {
	return match code {
		1 { .succeeded }
		2 { .with_errors }
		3 { .cancelled }
		else { .failed }
	}
}

pub struct JavaClasspath implements IClone {
pub mut:
	project_root ?string
	class_paths  []string
	module_paths []string
}

pub struct JavaCompileError implements IClone {
pub:
	path    string
	line    u32
	column  u32
	message string
}

pub struct JavaLaunchInfo implements IClone {
pub mut:
	build                ?JavaBuildStatus
	project_root         ?string
	class_paths          []string
	module_paths         []string
	path_list_separator  string
	java_home            ?string
	java_exec            ?string
	shorten_command_line ?string
	errors               []JavaCompileError
	error_count          u32
	hints                []string
}

pub struct Diagnostic implements IClone {
pub:
	path     string
	severity int
	line     u32
	column   u32
	message  string
}

pub struct LanguageServerConfig implements IClone {
pub mut:
	name                   string = server_name
	args                   []string
	settings               json2.Any = json2.Any(json2.Null{})
	initialization_options json2.Any = json2.Any(json2.Null{})
	launch_error           ?string
}

pub struct ProjectLibrary implements IClone {
pub:
	classes []string
	sources []string
}

pub struct FacetConfig implements IClone {
pub:
	kind     string
	module   string
	web_root string
}

pub struct ModuleStructureSettings implements IClone {
pub:
	compiler_output string
}

pub struct ProjectStructureSettings implements IClone {
pub:
	compiler_output string
	modules         map[string]ModuleStructureSettings
	libraries       []ProjectLibrary
	facets          []FacetConfig
}

pub enum ServerStatus {
	down
	starting
	ready
	missing
	misconfigured
	crashed
}

pub struct Server implements IClone {
pub:
	id             u64
	generation     u64
	name           string = server_name
	root           string
	status         ServerStatus
	status_message ?string
	running        bool
	starting       bool
	commands       []string
	config         LanguageServerConfig
}

pub struct Document implements IClone {
pub:
	path     string
	uri      string
	language string
	servers  []u64
}

pub struct GeneratedRoot implements IClone {
pub:
	path string
	test bool
}

pub struct GeneratedScan implements IClone {
pub:
	maven bool
	roots []GeneratedRoot
}

pub struct StringOption implements IClone {
pub:
	value ?string
}

pub struct Notification implements IClone {
pub:
	key  string
	body string
}

pub enum EventKind {
	semantic_tokens
	inheritance
	notification
}

pub struct Event implements IClone {
pub:
	kind   EventKind
	server u64
	title  string
	body   string
}

pub struct LaunchScope implements IClone {
pub:
	module string
	roots  []string
	scoped bool
	test   bool
}

pub struct ArchiveEntry implements IClone {
pub:
	jar   string
	entry string
}

struct RunningProject implements IClone {
	server Server
mut:
	paths []string
}

const rpc_execute = 'workspace/executeCommand'
const rpc_configuration = 'workspace/didChangeConfiguration'
const rpc_project_update = 'java/projectConfigurationsUpdate'
const rpc_build = 'java/buildWorkspace'
const command_get_all = 'java.project.getAll'
const command_get_settings = 'java.project.getSettings'
const command_update_settings = 'java.project.updateSettings'
const command_get_classpaths = 'java.project.getClasspaths'
const command_refresh_diagnostics = 'java.project.refreshDiagnostics'
const command_refresh_archives = 'openidea.java.refreshArchives'
const command_start_debug = 'vscode.java.startDebugSession'
const command_debug_settings = 'vscode.java.updateDebugSettings'
