module withost

// Names of the selected Wasmtime bindgen declarations. The component ABI
// adapter links these worlds to the native StoreData methods; no Rust runtime
// is embedded and these descriptors do not pretend to instantiate Wasm.
pub struct BindingWorld implements IClone {
pub:
	module_name string
	world       string
	trappable   bool
}

pub fn binding_worlds() []BindingWorld {
	return [
		BindingWorld{ module_name: 'bindings', world: 'plugin', trappable: true },
		BindingWorld{ module_name: 'syntax_bindings', world: 'plugin-syntax', trappable: true },
		BindingWorld{ module_name: 'hover_actions_bindings', world: 'plugin-hover-actions', trappable: true },
		BindingWorld{ module_name: 'completion_list_bindings', world: 'plugin-completion-list', trappable: true },
		BindingWorld{ module_name: 'providers_bindings', world: 'plugin-providers', trappable: true },
		BindingWorld{ module_name: 'views_bindings', world: 'plugin-views', trappable: true },
		BindingWorld{ module_name: 'indexing_bindings', world: 'indexing', trappable: false },
		BindingWorld{ module_name: 'details_bindings', world: 'details', trappable: false },
		BindingWorld{ module_name: 'commit_checks_bindings', world: 'commit-checks', trappable: false },
		BindingWorld{ module_name: 'semantic_bindings', world: 'semantic-tokens', trappable: false },
		BindingWorld{ module_name: 'hover_bindings', world: 'hover', trappable: false },
		BindingWorld{ module_name: 'inlay_bindings', world: 'inlay-hints', trappable: false },
		BindingWorld{ module_name: 'endpoints_bindings', world: 'endpoints', trappable: false },
		BindingWorld{ module_name: 'search_bindings', world: 'search', trappable: false },
		BindingWorld{ module_name: 'file_actions_bindings', world: 'file-actions-provider', trappable: false },
		BindingWorld{ module_name: 'run_configurations_bindings', world: 'configurations-provider', trappable: false },
		BindingWorld{ module_name: 'launch_configurations_bindings', world: 'launch-configurations-provider', trappable: false },
		BindingWorld{ module_name: 'execution_configurations_bindings', world: 'execution-configurations-provider', trappable: false },
		BindingWorld{ module_name: 'test_results_bindings', world: 'test-results-provider', trappable: false },
		BindingWorld{ module_name: 'diagnostics_bindings', world: 'editor-diagnostics', trappable: false },
		BindingWorld{ module_name: 'language_features_bindings', world: 'editor-language-features', trappable: false },
		BindingWorld{ module_name: 'injections_bindings', world: 'language-injections', trappable: false },
		BindingWorld{ module_name: 'mcp_bindings', world: 'mcp-tools', trappable: false },
		BindingWorld{ module_name: 'run_anything_bindings', world: 'run-anything-exports', trappable: false },
		BindingWorld{ module_name: 'run_config_completion_bindings', world: 'run-configuration-completion-exports', trappable: false },
		BindingWorld{ module_name: 'run_target_validation_bindings', world: 'run-target-validator', trappable: false },
	]
}
