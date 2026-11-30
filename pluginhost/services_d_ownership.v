module pluginhost

import os
import crypto.blake3
import pluginapi
import time

// Each service is a dependency imported by the selected Rust file. None replaces
// a function body from plugins/mod.rs. Missing integrations fail explicitly.
pub struct Services {
pub:
	migrate_ledger          fn (&[]GrantRequest, &map[string]Grant) !map[string]Grant = missing_migrate_ledger
	load_manifest           fn (&string) !Manifest               = missing_manifest
	prepare                 fn (&Package) !PreparedSet           = missing_prepare
	docs                    fn (&Package) !PluginDocs            = manifest_docs
	icon                    fn (&Package) !pluginapi.MaybeString = manifest_icon
	commit                  fn (&Package, &PreparedSet) !        = missing_commit
	dispose                 fn (&string)                         = dependency_dispose
	compile                 fn (&string, &string) !              = missing_compile
	precompile              fn (&string, &string) !string        = missing_precompile
	prune_index             fn (&[]string)                       = dependency_prune_index
	activate                fn (&Package, &[]string, &Limits, pluginapi.PluginApi) !RuntimeInstance        = missing_activate
	runtime_call            fn (u64, &CallRequest, &pluginapi.CancellationToken, time.Duration) ActorReply = missing_runtime_call
	runtime_stop            fn (u64, bool) = dependency_runtime_stop
	signature               fn (&string, &string, &string) Signature = missing_signature
	package_hash            fn (&string, &[]string) !string          = missing_package_hash
	install_version         fn (&string, &string, &string, &[]string, &string) !pluginapi.MaybeString = missing_install_version
	activate_version        fn (&string, &string) !                = missing_activate_version
	copy_signature          fn (&string, &string) !                = missing_copy_signature
	prune_versions          fn (&string) !                         = missing_prune_versions
	recover                 fn (&string) !                         = missing_recover
	remove_database_sources fn (&string) !                         = missing_database_cleanup
	dependencies            fn (&string, &[]PluginInfo) !Relations = missing_relations
	event_filter            fn (&string, &Invocation, &[]WorkbenchEvent, &pluginapi.Shared) ![]WorkbenchEvent = dependency_event_filter
	relative_events         fn (&Invocation, []WorkbenchEvent) []WorkbenchEvent = dependency_relative_events
	changed_settings        fn (&string, &Invocation) []string                  = dependency_changed_settings
	take_watches            fn () []WatchChange     = dependency_take_watches
	cleanup                 fn (&string, &string) ! = missing_cleanup
	notify_skills           fn () !                 = missing_notify_skills
	commit_draft            fn (&string, &pluginapi.CancellationToken) !string = missing_commit_draft
	run_configurations      fn (&string) ![]RunConfiguration                   = missing_run_configurations
	shared                  pluginapi.Services
}

pub struct Relations implements IClone {
pub:
	blocked          ?string
	depends          []string
	dependents       []string
	extension_points []string
}

pub struct RunConfiguration implements IClone {
pub:
	id   string
	kind string
}

pub struct Signature implements IClone {
pub:
	problem        ?string
	publisher      ?string
	signer_changed bool
	revoked        ?string
}

pub struct RuntimeInstance {
pub:
	handle                    u64
	has_syntax                bool
	has_run_target_validation bool
}

pub struct EditorSnapshot implements IClone {
pub:
	path      string
	line      u32
	character u32
	version   u64
}

pub enum CallKind {
	command
	run_anything_suggest
	run_anything_run
	run_configuration_complete
	render_view
	view_event
	service_detail
	commit_check
	events
	syntax_highlights
	syntax_outline
	syntax_folding
}

pub struct CallRequest implements IClone {
pub:
	kind       CallKind
	invocation Invocation
	name       string
	text       string
	value      ?string
	field      string
	caret      u32
	events     []WorkbenchEvent
}

pub struct NativeToken implements IClone {
pub:
	start u32
	end   u32
	kind  string
}

pub struct NativeSymbol implements IClone {
pub:
	name       string
	detail     string
	kind       string
	start      u32
	end        u32
	name_start u32
	name_end   u32
	parent     ?u32
}

pub struct NativeFold implements IClone {
pub:
	start_line u32
	end_line   u32
	kind       string
}

pub struct ServiceTab implements IClone {
pub:
	id             string
	title          string
	log            ?pluginapi.ServiceLog
	native_content string
}

pub struct RunAnythingItem implements IClone {
pub:
	text        string
	description string
}

pub struct RunConfigCompletion implements IClone {
pub:
	text  string
	start u32
	end   u32
}

pub struct CallValue implements IClone {
pub:
	text        ?string
	claimed     bool
	items       []RunAnythingItem
	completions []RunConfigCompletion
	tabs        []ServiceTab
	problems    []string
	tokens      []NativeToken
	symbols     []NativeSymbol
	folds       []NativeFold
	native_view string
}

pub enum ActorError {
	none
	guest
	trap
	stopped
	soft_timeout
	cancelled
}

pub struct ActorReply implements IClone {
pub:
	failure       ActorError
	message       string
	guest_failure bool = true
	value         CallValue
}

pub type SyntaxFn = CallKind

fn missing_manifest(_ &string) !Manifest {
	return error('ide_extension::Manifest::load is not translated yet')
}

fn missing_prepare(_ &Package) !PreparedSet {
	return error('ide_extension::ExtensionRegistry::prepare is not translated yet')
}

fn missing_commit(_ &Package, _ &PreparedSet) ! {
	return error('ide_extension::ExtensionRegistry::commit is not translated yet')
}

fn missing_compile(_ &string, _ &string) ! {
	return error('ide_plugin::PluginEngine::compile_cached/check_component is not translated yet')
}

fn missing_precompile(_ &string, _ &string) !string {
	return error('ide_plugin::PluginEngine::precompile is not translated yet')
}

fn missing_activate(_ &Package, _ &[]string, _ &Limits, _ pluginapi.PluginApi) !RuntimeInstance {
	return error('ide_plugin::Runtime::instantiate/activate is not translated yet')
}

fn missing_runtime_call(_ u64, _ &CallRequest, _ &pluginapi.CancellationToken, _ time.Duration) ActorReply {
	return ActorReply{ failure: .guest, message: 'ide_plugin::Runtime exports are not translated yet' }
}

fn missing_signature(_ &string, _ &string, _ &string) Signature {
	return Signature{ problem: 'plugins::market signature verification is not translated yet' }
}

fn missing_package_hash(_ &string, _ &[]string) !string {
	return error('ide_extension::ledger::package_hash is not translated yet')
}

fn missing_install_version(_ &string, _ &string, _ &string, _ &[]string, _ &string) !pluginapi.MaybeString {
	return error('plugins::install::install_version is not translated yet')
}

fn missing_activate_version(_ &string, _ &string) ! {
	return error('plugins::install::activate_version is not translated yet')
}

fn missing_copy_signature(_ &string, _ &string) ! {
	return error('plugins::market::copy_signature is not translated yet')
}

fn missing_prune_versions(_ &string) ! {
	return error('plugins::install::prune is not translated yet')
}

fn missing_recover(_ &string) ! { return error('plugins::install::recover is not translated yet') }

fn missing_database_cleanup(_ &string) ! {
	return error('plugins::database::remove_database_sources is not translated yet')
}

fn missing_relations(_ &string, _ &[]PluginInfo) !Relations {
	return error('plugins::dependencies is not translated yet')
}

fn missing_cleanup(_ &string, _ &string) ! {
	return error('unported plugin subsystem cleanup is not installed')
}

fn missing_notify_skills() ! {
	return error('workspace skill notification integration is not installed')
}

fn missing_commit_draft(_ &string, _ &pluginapi.CancellationToken) !string {
	return error('plugins::api::commit_draft integration is not installed')
}

fn missing_run_configurations(_ &string) ![]RunConfiguration {
	return error('plugins::run_detectors is not translated yet')
}

// These no-result hooks default to no registrations/resources, with no fabricated
// return value. A configured runtime must install its matching release callback.
fn dependency_dispose(_ &string) {}

fn dependency_prune_index(_ &[]string) {}

fn dependency_runtime_stop(_ u64, _ bool) {}

fn dependency_event_filter(id &string, _ &Invocation, events &[]WorkbenchEvent, shared &pluginapi.Shared) ![]WorkbenchEvent {
	for filter in shared.path_filters() {
		if filter.plugin != *id { continue }
		for event in *events {
			if event_name(event.kind) == filter.kind {
				return error('plugins::event_paths glob filtering is not translated yet')
			}
		}
	}
	return events.clone()
}

fn dependency_relative_events(_ &Invocation, events []WorkbenchEvent) []WorkbenchEvent {
	return events
}

fn dependency_changed_settings(_ &string, _ &Invocation) []string { return []string{} }

fn dependency_take_watches() []WatchChange { return []WatchChange{} }

fn manifest_docs(pkg &Package) !PluginDocs {
	return PluginDocs{ description: pkg.manifest.description.clone(), change_notes: pkg.manifest.clone().change_notes }
}

fn manifest_icon(pkg &Package) !pluginapi.MaybeString {
	if icon := pkg.manifest.icon { return pluginapi.MaybeString{ value: icon.clone() } }
	return pluginapi.MaybeString{}
}

fn file_hash(path &string) !string {
	bytes := os.read_bytes(path.clone()) or { return err }
	return blake3.sum256(bytes).hex()
}

fn approve_binary(path &string) !BinaryGrant {
	if !os.is_abs_path(path.clone()) || !os.is_file(path.clone()) || !os.is_executable(path.clone()) {
		return error('choose an absolute executable file')
	}
	resolved := os.join_path(os.real_path(os.dir(path.clone())), os.base(path.clone()))
	hash := file_hash(&resolved) or { return err }
	return BinaryGrant{ path: resolved, hash: hash }
}

fn active_dir(root &string) ?string {
	if os.is_file(os.join_path(root.clone(), 'plugin.toml')) { return root.clone() }
	version := os.read_file(os.join_path(root.clone(), 'active')) or { return none }
	value := version.trim_space()
	if value.len == 0 || value.contains('/') || value.contains('\\') || value in ['.', '..'] {
		return none
	}
	path := os.join_path(root.clone(), value)
	if os.is_file(os.join_path(path.clone(), 'plugin.toml')) { return path }
	return none
}

fn previous_version(root &string) ?string {
	previous := os.read_file(os.join_path(root.clone(), 'previous')) or { return none }
	value := previous.trim_space()
	if value.len == 0 || value.contains('/') || value.contains('\\') || value in ['.', '..'] {
		return none
	}
	return value.clone()
}

fn missing_migrate_ledger(_ &[]GrantRequest, _ &map[string]Grant) !map[string]Grant {
	return error('ide_extension::ledger::Ledger::migrate is not translated yet')
}
