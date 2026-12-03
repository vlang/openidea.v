module toolsmanager

import sync.arc
import time
import toolregistry

pub const manifest_name = '.openidea-tool.json'

pub enum ToolStatus {
	installed
	on_path
	custom
	missing
}

pub enum ErrorKind {
	cancelled
	unavailable
	protocol
	io
	not_found
	already_exists
	internal
}

pub struct ToolError implements IClone {
pub:
	kind    ErrorKind
	message string
}

pub fn (e &ToolError) msg() string { return e.message.clone() }

pub fn (e &ToolError) code() int { return int(e.kind) }

pub fn (e &ToolError) clone() ToolError {
	return ToolError{ kind: e.kind, message: e.message.clone() }
}

fn failure(kind ErrorKind, message string) IError {
	return ToolError{ kind: kind, message: message }
}

fn cancelled() IError { return failure(.cancelled, 'operation cancelled') }

fn is_kind(e IError, kind ErrorKind) bool {
	if e is ToolError { return e.kind == kind }
	return false
}

fn preserve_error(e IError) ToolError {
	if e is ToolError { return e.clone() }
	return ToolError{ kind: .io, message: e.msg() }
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

pub struct ToolInfo implements IClone {
pub mut:
	name                           string
	display_name                   string
	kind                           toolregistry.ToolKind
	command                        string
	languages                      []string
	status                         ToolStatus = .missing
	path                           ?string
	version                        ?string
	install_method                 ?string
	can_install                    bool
	unavailable_reason             ?string
	can_uninstall                  bool
	install_hint                   ?string
	homepage                       ?string
	custom_error                   ?string
	default_args                   []string
	default_initialization_options ?string
	alternatives                   []string
	companion                      bool
}

pub fn (t &ToolInfo) clone() ToolInfo {
	return ToolInfo{ name: t.name.clone(), display_name: t.display_name.clone(), kind: t.kind, command: t.command.clone(), languages: t.languages.clone(), status: t.status, path: (if t.path != none {
		?string(t.path.clone())
	} else {
		?string(none)
	}), version: (if t.version != none { ?string(t.version.clone()) } else { ?string(none) }), install_method: (if t.install_method != none {
		?string(t.install_method.clone())
	} else {
		?string(none)
	}), can_install: t.can_install, unavailable_reason: (if t.unavailable_reason != none {
		?string(t.unavailable_reason.clone())
	} else {
		?string(none)
	}), can_uninstall: t.can_uninstall, install_hint: (if t.install_hint != none {
		?string(t.install_hint.clone())
	} else {
		?string(none)
	}), homepage: (if t.homepage != none { ?string(t.homepage.clone()) } else { ?string(none) }), custom_error: (if t.custom_error != none {
		?string(t.custom_error.clone())
	} else {
		?string(none)
	}), default_args: t.default_args.clone(), default_initialization_options: (if t.default_initialization_options != none {
		?string(t.default_initialization_options.clone())
	} else {
		?string(none)
	}), alternatives: t.alternatives.clone(), companion: t.companion }
}

pub enum EventKind {
	line
	progress
}

pub struct InstallEvent implements IClone {
pub:
	kind     EventKind
	text     string
	fraction ?f64
	message  string
}

pub fn (e &InstallEvent) clone() InstallEvent {
	return InstallEvent{ kind: e.kind, text: e.text.clone(), fraction: e.fraction, message: e.message.clone() }
}

pub interface Sink {
	emit(event &InstallEvent)
}

pub struct QuietSink {}

pub fn (_ &QuietSink) emit(_ &InstallEvent) {}

fn line(sink &Sink, text string) { sink.emit(InstallEvent{ text: text }) }

pub struct ToolUpdate implements IClone {
pub:
	name    string
	current string
	latest  string
}

pub fn (u &ToolUpdate) clone() ToolUpdate {
	return ToolUpdate{ name: u.name.clone(), current: u.current.clone(), latest: u.latest.clone() }
}

pub struct Manifest {
pub:
	version ?string
	source  ?string
}

pub struct LanguageServer implements IClone {
pub:
	name                   string
	command                string
	install_hint           ?string
	args                   []string
	initialization_options ?string
	fallback               bool
	features               []string
}

pub fn (s &LanguageServer) clone() LanguageServer {
	return LanguageServer{ name: s.name.clone(), command: s.command.clone(), install_hint: (if s.install_hint != none {
		?string(s.install_hint.clone())
	} else {
		?string(none)
	}), args: s.args.clone(), initialization_options: (if s.initialization_options != none {
		?string(s.initialization_options.clone())
	} else {
		?string(none)
	}), fallback: s.fallback, features: s.features.clone() }
}

pub struct Debugger implements IClone {
pub:
	adapter      string
	command      string
	install_hint ?string
}

pub fn (d &Debugger) clone() Debugger {
	return Debugger{ adapter: d.adapter.clone(), command: d.command.clone(), install_hint: (if d.install_hint != none {
		?string(d.install_hint.clone())
	} else {
		?string(none)
	}) }
}

pub struct LanguageConfig implements IClone {
pub:
	name             string
	formatter        ?string
	language_servers []LanguageServer
	debugger         ?Debugger
}

pub fn (l &LanguageConfig) clone() LanguageConfig {
	mut debugger := ?Debugger(none)
	if d := l.debugger { debugger = d.clone() }
	return LanguageConfig{ name: l.name.clone(), formatter: (if l.formatter != none {
		?string(l.formatter.clone())
	} else {
		?string(none)
	}), language_servers: l.language_servers.clone(), debugger: debugger }
}

struct Usage implements IClone {
mut:
	languages              []string
	command                ?string
	kind                   ?toolregistry.ToolKind
	install_hint           ?string
	args                   []string
	initialization_options ?string
	alternatives           []string
	companion              bool
}

fn (u &Usage) clone() Usage {
	return Usage{ languages: u.languages.clone(), command: (if u.command != none {
		?string(u.command.clone())
	} else {
		?string(none)
	}), kind: u.kind, install_hint: (if u.install_hint != none {
		?string(u.install_hint.clone())
	} else {
		?string(none)
	}), args: u.args.clone(), initialization_options: (if u.initialization_options != none {
		?string(u.initialization_options.clone())
	} else {
		?string(none)
	}), alternatives: u.alternatives.clone(), companion: u.companion }
}

pub struct DownloadSettings implements IClone {
pub:
	github_mirror              string
	configured_registries_only bool
}

pub fn (s &DownloadSettings) clone() DownloadSettings {
	return DownloadSettings{ github_mirror: s.github_mirror.clone(), configured_registries_only: s.configured_registries_only }
}

pub struct Command implements IClone {
pub mut:
	program string
	args    []string
	env     map[string]string
	cwd     string
}

pub fn (c &Command) clone() Command {
	return Command{ program: c.program.clone(), args: c.args.clone(), env: c.env.clone(), cwd: c.cwd.clone() }
}

pub struct RunResult {
pub:
	ok     bool
	output string
	status string
}

pub enum RunMode {
	quiet
	streamed
	collect
	nuget
}

pub struct Http {
pub:
	system_path string
	child_path  string
}

pub struct Download {
pub:
	version      string
	name         string
	url          string
	size         ?u64
	sha256       ?string
	checksum_url ?string
}

pub struct Candidate {
pub:
	url         string
	mirror      ?string
	description string
}

pub enum SourceKind {
	github
	github_web
	hashicorp
	jdtls
	openvsx
	maven
}

pub struct SourceRequest {
pub:
	kind     SourceKind
	first    string
	second   string
	text     string
	notes    ?string
	assets   []toolregistry.AssetRule
	platform toolregistry.Platform
}

pub struct StringOption {
pub:
	value ?string
}

pub struct DotnetSdk {
pub:
	major   u32
	version string
}

pub enum PickKind {
	latest
	older
	incompatible
}

pub struct ToolPick {
pub:
	kind    PickKind
	version string
	latest  string
	needs   u32
}

pub enum ArchiveKind {
	zip
	tar_gz
	tar_xz
	tar_bz2
	gz
	raw
}

struct ServiceCell {
	host Host
}

pub struct Tools implements IClone, Drop {
mut:
	root_path        string
	system_path      string
	child_path       string
	platform         toolregistry.Platform
	custom           map[string]string
	found            map[string]string
	runtime_commands map[string]string
	runtime_env      map[string]string
	version_timeout  time.Duration = 4 * time.second
	work_dir         ?string
	downloads        DownloadSettings
	services         arc.Arc[ServiceCell]
}

pub fn (t &Tools) clone() Tools {
	return Tools{ root_path: t.root_path.clone(), system_path: t.system_path.clone(), child_path: t.child_path.clone(), platform: t.platform, custom: t.custom.clone(), found: t.found.clone(), runtime_commands: t.runtime_commands.clone(), runtime_env: t.runtime_env.clone(), version_timeout: t.version_timeout, work_dir: (if t.work_dir != none {
		?string(t.work_dir.clone())
	} else {
		?string(none)
	}), downloads: t.downloads.clone(), services: t.services.clone() }
}

pub fn (mut t Tools) drop() {
	t.services.drop()
	t.root_path = ''.to_owned()
	t.system_path = ''.to_owned()
	t.child_path = ''.to_owned()
	t.custom = map[string]string{}
	t.found = map[string]string{}
	t.runtime_commands = map[string]string{}
	t.runtime_env = map[string]string{}
	t.work_dir = none
	t.downloads = DownloadSettings{}
}
