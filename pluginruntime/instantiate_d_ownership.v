module pluginruntime

import withost

// The two orders are intentional and copied from the selected source. A probe
// failure means an optional interface is unavailable; failure loading a probed
// interface is fatal and releases all resources created so far.
const optional_probe_order = ['syntax-provider', 'document-indexer', 'file-actions', 'providers',
	'view-provider', 'semantic-tokens-provider', 'detail-provider', 'diagnostics-provider',
	'hover-provider', 'commit-checker', 'inlay-hints-provider', 'endpoints-provider', 'search-provider',
	'hover-actions', 'completion-list-provider', 'run-configurations', 'launch-configurations',
	'execution-configurations', 'test-results', 'run-target-validation', 'run-anything-provider',
	'run-configuration-completion', 'language-features', 'injections', 'mcp-provider']

const optional_load_before_plugin = ['mcp-provider', 'run-configurations', 'launch-configurations',
	'execution-configurations', 'test-results', 'language-features', 'injections',
	'run-target-validation', 'run-anything-provider', 'run-configuration-completion']

const optional_load_after_plugin = ['syntax-provider', 'providers', 'document-indexer', 'file-actions',
	'view-provider', 'semantic-tokens-provider', 'detail-provider', 'diagnostics-provider',
	'hover-provider', 'commit-checker', 'inlay-hints-provider', 'search-provider', 'hover-actions',
	'completion-list-provider', 'endpoints-provider']

pub fn instantiate(engine &PluginEngine, component &Component, setup RuntimeSetup) !Runtime {
	mut owned := setup
	services := &engine.cell.get().services
	config := StoreConfig{ memory_bytes: owned.limits.memory_bytes, initial_fuel: owned.limits.fuel }
	host_limits := withost.Limits{ fuel: owned.limits.fuel, timeout: owned.limits.timeout, background: owned.limits.background }
	plugin_id := owned.plugin_id.clone()
	mut host_callbacks := withost.HostApi{}
	exchange_owned(mut host_callbacks, mut owned.host)
	mut sandbox := withost.SandboxServices{}
	exchange_owned(mut sandbox, mut owned.sandbox)
	granted := owned.granted.clone()
	mut host := withost.new_store(plugin_id, host_callbacks, sandbox, granted, host_limits)
	subject := owned.subject.clone()
	host.subject = subject
	mut data := StoreData{ host: host, config: config.clone(), engine: engine.clone() }
	store_id := services.create_store(&services.context, engine.engine(), &config, mut data) or {
		data.drop()
		return err
	}
	data.instance = store_id
	mut success := false
	defer {
		if !success {
			services.release_store(&services.context, store_id)
		}
	}
	// This must precede preparation and actual instantiation: a component start
	// function is subject to fuel, cancellation and wall-clock limits too.
	arm(mut data, &owned.limits, owned.limits.timeout, services) or { return err }
	prepared := services.prepare(&services.context, engine.engine(), component.cell.get().info.handle) or { return error(api_hint(err, &owned.limits)) }
	defer { services.release_prepared(&services.context, prepared) }
	plugin_name := 'plugin'
	plugin := services.probe(&services.context, prepared, &plugin_name) or { return error(api_hint(err, &owned.limits)) }
	mut indices := map[string]u64{}
	for name in optional_probe_order {
		if index := services.probe(&services.context, prepared, &name) {
			indices[name.clone()] = index
		}
	}
	instance_id := services.instantiate(&services.context, prepared, store_id, mut data) or { return error(api_hint(err, &owned.limits)) }
	defer { if !success { services.release_instance(&services.context, instance_id) } }
	mut handles := map[string]u64{}
	for name in optional_load_before_plugin {
		if index := indices[name] {
			handles[name.clone()] = services.load(&services.context, index, store_id, instance_id) or { return error(api_hint(err, &owned.limits)) }
		}
	}
	handles['plugin'] = services.load(&services.context, plugin, store_id, instance_id) or { return error(api_hint(err, &owned.limits)) }
	for name in optional_load_after_plugin {
		if index := indices[name] {
			handles[name.clone()] = services.load(&services.context, index, store_id, instance_id) or { return error(api_hint(err, &owned.limits)) }
		}
	}
	success = true
	version := owned.version.clone()
	return Runtime{ store: data, exports: Exports{ handles: handles }, engine: engine.clone(), limits: owned.limits, version: version, handle: instance_id }
}

// A generic borrowed exchange transfers the full owner without a partially
// moved aggregate. The pinned compiler emits a plain swap and leaves valid
// empty host/sandbox owners for RuntimeSetup's error-path cleanup.
fn exchange_owned[T](mut left T, mut right T) { left, right = right, left }

pub struct BackendError implements IError, IClone {
pub:
	trap Trap
}

pub fn (e &BackendError) msg() string { return e.trap.message.clone() }

pub fn (e &BackendError) code() int { return 1000 + int(e.trap.kind) }

fn api_hint(e IError, limits &Limits) string {
	trap := if e is BackendError { e.trap.clone() } else { Trap{ message: e.msg() } }
	message := describe_trap(&trap, limits, limits.fuel)
	return if message.contains(plugin_package_prefix) { link_error(&message) } else { message }
}

fn (kind CallKind) interface_name() string {
	return match kind {
		.activate, .deactivate, .run_command, .handle_events { 'plugin' }
		.render_view, .view_event { 'view-provider' }
		.search { 'search-provider' }
		.endpoints { 'endpoints-provider' }
		.service_detail { 'detail-provider' }
		.commit_check { 'commit-checker' }
		.run_anything_suggest, .run_anything_run { 'run-anything-provider' }
		.run_configuration_complete { 'run-configuration-completion' }
		.validate_run_target { 'run-target-validation' }
		.execution_configurations { 'execution-configurations' }
		.launch_configurations { 'launch-configurations' }
		.run_configurations { 'run-configurations' }
		.select_tests, .parse_test_results { 'test-results' }
		.syntax_highlights, .syntax_outline, .syntax_folding { 'syntax-provider' }
		.index_document { 'document-indexer' }
		.completion_list { 'completion-list-provider' }
		.completion, .inline_completion, .code_actions, .resolve_code_action, .definition,
		.line_markers {
			'providers'
		}
		.file_actions, .resolve_file_action { 'file-actions' }
		.semantic_tokens { 'semantic-tokens-provider' }
		.diagnostics { 'diagnostics-provider' }
		.hover { 'hover-provider' }
		.inlay_hints { 'inlay-hints-provider' }
		.language_format, .language_signature_help, .language_document_highlights,
		.language_document_links,
		.language_code_lenses, .language_selection_ranges, .language_folding, .language_colors,
		.language_color_presentations, .language_document_symbols, .language_implementation,
		.language_type_definition, .language_gutter_actions {
			'language-features'
		}
		.language_hover_actions { 'hover-actions' }
		.injections { 'injections' }
		.mcp_call { 'mcp-provider' }
	}
}
