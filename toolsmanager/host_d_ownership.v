module toolsmanager

import os
import time
import toolregistry

// These are primitive operations imported by the selected Rust file. Hosts
// retain their context in Tools.services. Calls borrow it and may not retain
// cancellation tokens, sinks or request arguments beyond the call.
pub interface Host {
	search_path() string
	path_with_shims(path &string) string
	find_command(command &string, search &string, root &string, windows bool) ?string
	run(command &Command, timeout time.Duration, mode RunMode, cancel &CancellationToken, sink &Sink) !RunResult
	http_get(http &Http, url &string, cancel &CancellationToken) !string
	http_effective_url(http &Http, url &string, cancel &CancellationToken) !string
	http_download(http &Http, url &string, path &string, size ?u64, cancel &CancellationToken, sink &Sink) !
	source_pick(request &SourceRequest) !Download
	openvsx_platform_url(text &string, assets &[]toolregistry.AssetRule, platform toolregistry.Platform) !StringOption
	jdtls_latest_milestone(text &string) ?string
	github_tag_from_url(url &string) ?string
	parse_checksum(text &string, name &string) ?string
	mirror_candidates(url &string, settings &DownloadSettings) []Candidate
	mirror_report(mirror &string, succeeded bool)
	bundled_install(root &string, spec &toolregistry.ToolSpec) !string
	extract(archive &string, kind ArchiveKind, destination &string, exe &string, cancel &CancellationToken) !
	archive_kind(name &string) ArchiveKind
	env_wrapper(bin &string, command &string, target &string, env &map[string]string) !
	link_executable(bin &string, command &string, target &string, runtime ?string) !
	newest_dotnet_sdk(text &string) ?DotnetSdk
	pick_dotnet_tool_version(http &Http, package &string, major u32, cancel &CancellationToken) !ToolPick
	ruby_gem_bin_script() string
	gem_bin_dirs(text &string) []string
	npm_registry_miss(text &string) bool
	npm_public_registry_args(packages &[]string, pnpm bool) []string
	npm_install(command &Command, packages &[]string, pnpm bool, allow_public_fallback bool, cancel &CancellationToken, sink &Sink) !
}

pub struct MissingHost {}

fn unavailable(operation string) IError {
	return failure(.unavailable, 'toolsmanager: missing imported dependency ${operation}')
}

pub fn (_ &MissingHost) search_path() string {
	panic('toolsmanager: tool_path::search_path adapter is not installed')
}

pub fn (_ &MissingHost) path_with_shims(_ &string) string {
	panic('toolsmanager: version_managers::path_with_shims adapter is not installed')
}

pub fn (_ &MissingHost) find_command(_ &string, _ &string, _ &string, _ bool) ?string {
	panic('toolsmanager: tool_path::find_command adapter is not installed')
}

pub fn (_ &MissingHost) run(_ &Command, _ time.Duration, _ RunMode, _ &CancellationToken, _ &Sink) !RunResult {
	return unavailable('process::run_*')
}

pub fn (_ &MissingHost) http_get(_ &Http, _ &string, _ &CancellationToken) !string {
	return unavailable('process::Http::get_text')
}

pub fn (_ &MissingHost) http_effective_url(_ &Http, _ &string, _ &CancellationToken) !string {
	return unavailable('process::Http::effective_url')
}

pub fn (_ &MissingHost) http_download(_ &Http, _ &string, _ &string, _ ?u64, _ &CancellationToken, _ &Sink) ! {
	return unavailable('process::Http::download')
}

pub fn (_ &MissingHost) source_pick(_ &SourceRequest) !Download {
	return unavailable('sources release selection')
}

pub fn (_ &MissingHost) openvsx_platform_url(_ &string, _ &[]toolregistry.AssetRule, _ toolregistry.Platform) !StringOption {
	return unavailable('sources::openvsx_platform_url')
}

pub fn (_ &MissingHost) jdtls_latest_milestone(_ &string) ?string {
	panic('toolsmanager: sources::jdtls_latest_milestone adapter is not installed')
}

pub fn (_ &MissingHost) github_tag_from_url(_ &string) ?string {
	panic('toolsmanager: sources::github_tag_from_url adapter is not installed')
}

pub fn (_ &MissingHost) parse_checksum(_ &string, _ &string) ?string {
	panic('toolsmanager: sources::parse_checksum adapter is not installed')
}

pub fn (_ &MissingHost) mirror_candidates(_ &string, _ &DownloadSettings) []Candidate {
	panic('toolsmanager: mirror::candidates adapter is not installed')
}

pub fn (_ &MissingHost) mirror_report(_ &string, _ bool) {
	panic('toolsmanager: mirror::report adapter is not installed')
}

pub fn (_ &MissingHost) bundled_install(_ &string, _ &toolregistry.ToolSpec) !string {
	return unavailable('bundled::install')
}

pub fn (_ &MissingHost) extract(_ &string, _ ArchiveKind, _ &string, _ &string, _ &CancellationToken) ! {
	return unavailable('archive::extract')
}

pub fn (_ &MissingHost) archive_kind(_ &string) ArchiveKind {
	panic('toolsmanager: archive::ArchiveKind::from_name adapter is not installed')
}

pub fn (_ &MissingHost) env_wrapper(_ &string, _ &string, _ &string, _ &map[string]string) ! {
	return unavailable('archive::env_wrapper')
}

pub fn (_ &MissingHost) link_executable(_ &string, _ &string, _ &string, _ ?string) ! {
	return unavailable('archive::link_executable_with_runtime')
}

pub fn (_ &MissingHost) newest_dotnet_sdk(_ &string) ?DotnetSdk {
	panic('toolsmanager: dotnet::newest_sdk adapter is not installed')
}

pub fn (_ &MissingHost) pick_dotnet_tool_version(_ &Http, _ &string, _ u32, _ &CancellationToken) !ToolPick {
	return unavailable('dotnet::pick_tool_version')
}

pub fn (_ &MissingHost) ruby_gem_bin_script() string {
	panic('toolsmanager: tool_path::RUBY_GEM_BIN_SCRIPT adapter is not installed')
}

pub fn (_ &MissingHost) gem_bin_dirs(_ &string) []string {
	panic('toolsmanager: tool_path::gem_bin_dirs adapter is not installed')
}

pub fn (_ &MissingHost) npm_registry_miss(_ &string) bool {
	panic('toolsmanager: process::is_npm_registry_miss adapter is not installed')
}

pub fn (_ &MissingHost) npm_public_registry_args(_ &[]string, _ bool) []string {
	panic('toolsmanager: process::npm_public_registry_args adapter is not installed')
}

pub fn (_ &MissingHost) npm_install(_ &Command, _ &[]string, _ bool, _ bool, _ &CancellationToken, _ &Sink) ! {
	return unavailable('process::run_npm_with_public_fallback')
}

// Native argv execution is available without implementing imported network or
// registry policy. Unprovided dependencies retain their explicit unavailable
// defaults; no synthetic release or install success is manufactured.
pub struct NativeHost {
	MissingHost
}

fn (t &Tools) host() &Host { return &t.services.get().host }

fn (t &Tools) quiet(c &Command, timeout time.Duration) ?RunResult {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	return t.host().run(c, timeout, .quiet, &cancel, QuietSink{}) or { return none }
}

fn (t &Tools) streamed(c &Command, cancel &CancellationToken, sink &Sink) ! {
	result := t.host().run(c, 0, .streamed, cancel, sink)!
	if !result.ok { return failure(.io, '${c.program} failed (${result.status})') }
}

pub fn (t &Tools) http() !Http {
	t.which('curl'.to_owned()) or { return failure(.unavailable, 'curl is required to download tools') }
	return Http{ system_path: t.system_path.clone(), child_path: t.child_path.clone() }
}

fn (t &Tools) command(program &string) Command {
	mut env := t.runtime_env.clone()
	env['PATH'] = t.child_path.clone()
	return Command{ program: program.clone(), env: env }
}

fn (t &Tools) command_in_project(program &string) Command {
	mut c := t.command(program)
	if dir := t.work_dir { c.cwd = dir.clone() }
	return c
}

fn (t &Tools) python_command(python &string) Command {
	mut c := t.command(python)
	dir := os.join_path(t.root_path, '.python-cwd')
	os.mkdir_all(dir) or { return c }
	c.cwd = dir.clone()
	return c
}
