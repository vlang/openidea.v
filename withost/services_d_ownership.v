module withost

import pluginapi

// Imported engines remain typed, unavailable dependencies until connected.
pub struct Services {
pub:
	editor_open         fn (client &string, path &string, selection ?pluginapi.Range) ! = missing_editor_open
	resolve             fn (request &SandboxRequest) !string                              = missing_resolver
	sandbox_read_text   fn (path &string) !string                                         = missing_read_text
	sandbox_read_bytes  fn (path &string) ![]u8                                           = missing_read_bytes
	inside              fn (request &SandboxRequest) !bool                                = missing_inside
	project_of          fn (path &string) ![]string                                       = missing_project_of
	problems            fn (client &string, path &pluginapi.Scope) ![]FileProblems        = missing_problems
	publish_diagnostics fn (path &string, diagnostics []CoreDiagnostic) !                 = missing_publish
	build_dependencies  fn (root &string, module_name &pluginapi.Scope) ![]DependencyNode = missing_dependencies
	register_run_target fn (root &string, target RunTarget, generation ?u64) !            = missing_register_target
	database_upsert     fn (root &string, source DataSource) !               = missing_database_upsert
	ipc_name            fn (name &string, expand bool) !string               = native_ipc_name
	log                 fn (plugin &string, level LogLevel, message &string) = native_log
	max_read_bytes      int = 16 << 20
	max_write_bytes     int = 16 << 20
	max_list_entries    int = 4096
}

fn unavailable(operation string) IError {
	return pluginapi.HostError{ kind: .missing_dependency, message: 'unported imported dependency: ' + operation }
}

fn missing_resolver(request &SandboxRequest) !string {
	_ = request
	return unavailable('ide_plugin::sandbox::resolve')
}

fn missing_read_text(path &string) !string {
	_ = path
	return unavailable('ide_plugin::sandbox::read_text')
}

fn missing_read_bytes(path &string) ![]u8 {
	_ = path
	return unavailable('ide_plugin::sandbox::read_bytes')
}

fn missing_inside(request &SandboxRequest) !bool {
	_ = request
	return unavailable('ide_plugin::sandbox::inside')
}

fn missing_project_of(path &string) ![]string {
	_ = path
	return unavailable('HostApi::project_of')
}

fn missing_problems(client &string, path &pluginapi.Scope) ![]FileProblems {
	_ = client
	_ = path
	return unavailable('HostApi::problems (complete diagnostics)')
}

fn missing_publish(path &string, diagnostics []CoreDiagnostic) ! {
	_ = path
	_ = diagnostics
	return unavailable('HostApi::publish_diagnostics (complete diagnostics)')
}

fn missing_dependencies(root &string, module_name &pluginapi.Scope) ![]DependencyNode {
	_ = root
	_ = module_name
	return unavailable('HostApi::build_dependencies (complete dependency fields)')
}

fn missing_register_target(root &string, target RunTarget, generation ?u64) ! {
	_ = root
	_ = target
	_ = generation
	return unavailable('HostApi::register_run_target (command overrides)')
}

fn missing_database_upsert(root &string, source DataSource) ! {
	_ = root
	_ = source
	return unavailable('HostApi::database_upsert (complete connection fields)')
}

fn native_log(plugin &string, level LogLevel, message &string) {
	eprintln('[${level}] ${*plugin}: ${*message}')
}

fn missing_editor_open(client &string, path &string, selection ?pluginapi.Range) ! {
	_ = client
	_ = path
	_ = selection
	return unavailable('HostApi::editor_open (optional selection)')
}
