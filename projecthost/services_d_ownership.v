module projecthost

import os
import lspmanager
import sdkapply

pub struct Services implements IClone {
pub:
	is_background   fn (&string) bool = not_background
	lsp             lspmanager.Services
	languages       []lspmanager.LanguageDefinition
	bind_hooks      fn (ProjectHooks) !                                   = missing_bind_hooks
	workspace       fn (&string) !Workspace                               = missing_workspace
	settings        fn (&string, &string) Settings                        = default_settings
	trusted         fn (&string) !bool                                    = restricted_trust
	detect_roots    fn (&string) []SourceFolder                           = missing_detect_roots
	gradle_roots    fn (&string, &string, &GradleSettings) []ReportedRoot = missing_gradle_roots
	gradle_external fn (&string, &string, &GradleSettings) []string       = missing_gradle_external
	gradle_projects fn (&string, &GradleSettings) []string                = native_gradle_projects
	walk_skips      fn (&string, &string) bool        = missing_walk_skips
	discover_repos  fn (&[]string, &Settings) ![]Repo = missing_discover_repos
	discover_repo   fn (&string) !Repo                = missing_discover_repo
	own_index_write fn (&string) bool                 = no_own_index_write
	engine          fn (&EngineRequest) !EngineReply  = missing_engine
	// Imported search receives a borrowed project for current buffer text and
	// the live cancellation token. The selected query still carries its language
	// filter, requested directory and limit, separately from the containing root.
	search_candidates         fn (&Project, &string, &CandidateQuery, &[]string, &lspmanager.CancellationToken) !CandidateFiles = missing_search_candidates
	start_watch               fn (&string, &[]string, bool, WatchCallback) !Watcher = missing_start_watch
	stop_watch                fn (u64)                         = no_watch_to_stop
	set_watch_excludes        fn (u64, &[]string)              = no_watch_to_configure
	watch_reason              fn (u64) []string                = no_watch_reason
	metadata_watch            fn (&string, WatchCallback) !u64 = missing_metadata_watch
	db_watch                  fn (&string, ProjectHooks) !u64  = missing_db_watch
	server_step               fn (ServerStep, mut ServerConfiguration, &ServerContext) !            = native_server_step
	language_servers          fn (&string, &[]ServerConfiguration, &Settings) []ServerConfiguration = native_language_servers
	css_modules_available     fn (&string) bool     = no_css_modules
	css_modules_path          fn (&string) []string = no_css_modules_path
	prepare_java              fn (mut ServerConfiguration, &ServerContext, &lspmanager.CancellationToken) ! = missing_prepare_java
	java_bundles              fn (&string, &string) []string   = missing_java_bundles
	jdtls_min_java            fn (&ServerConfiguration) !u32   = missing_jdtls_min_java
	java_jdks                 fn (u32, &string) []sdkapply.Jdk = missing_java_jdks
	lombok                    fn (&ServerConfiguration, &ServerContext) !LombokSelection = missing_lombok
	python_server_interpreter fn (&string, &string, &Settings) []string                  = native_python_interpreter
	interpreter_paths         fn (&string, &Settings) []string                         = native_interpreter_paths
	configured_jdtls_invalid  fn (&string, &Settings) bool                             = native_jdtls_invalid
	deployment                fn (bool, &string, &[]string, &Settings) !TransferReport = missing_deployment
	secret_get                fn (&string) ?string        = missing_secret_get
	secret_set                fn (&string, &string) !bool = missing_secret_set
	secret_delete             fn (&string)                = missing_secret_delete
	secret_keys               fn (&string) []string       = missing_secret_keys
	trusted_attachments       fn (&string) []string       = missing_trusted_attachments
	workspace_skill_roots     fn (&string) []string       = own_skill_root
	plugin_skill_dirs         fn (&string, bool) []string = missing_plugin_skill_dirs
	emit                      fn (&Event)                 = discard_event
}

fn missing_workspace(_ &string) !Workspace {
	return unavailable('workspace manifest reader is not installed')
}

fn not_background(_ &string) bool { return false }

fn missing_bind_hooks(_ ProjectHooks) ! {
	return unavailable('project-service hook binding is not installed')
}

fn default_settings(_ &string, _ &string) Settings { return Settings{} }

fn restricted_trust(_ &string) !bool { return false }

fn missing_detect_roots(_ &string) []SourceFolder { return []SourceFolder{} }

fn missing_gradle_roots(_ &string, _ &string, _ &GradleSettings) []ReportedRoot {
	return []ReportedRoot{}
}

fn missing_gradle_external(_ &string, _ &string, _ &GradleSettings) []string { return []string{} }

fn missing_walk_skips(_ &string, _ &string) bool { return false }

fn missing_discover_repos(_ &[]string, _ &Settings) ![]Repo {
	return unavailable('VCS repository discovery is not installed')
}

fn missing_discover_repo(_ &string) !Repo {
	return unavailable('VCS repository discovery is not installed')
}

fn no_own_index_write(_ &string) bool { return false }

fn missing_engine(request &EngineRequest) !EngineReply {
	return unavailable('project dependency ${request.op} is not installed')
}

fn missing_search_candidates(_ &Project, _ &string, _ &CandidateQuery, _ &[]string, _ &lspmanager.CancellationToken) !CandidateFiles {
	return unavailable('reference candidate search is not installed')
}

fn missing_start_watch(_ &string, _ &[]string, _ bool, _ WatchCallback) !Watcher {
	return unavailable('native filesystem watcher is not installed')
}

fn no_watch_to_stop(_ u64) {}

fn no_watch_reason(_ u64) []string { return []string{} }

fn no_watch_to_configure(_ u64, _ &[]string) {}

fn missing_metadata_watch(_ &string, _ WatchCallback) !u64 {
	return unavailable('Git metadata watcher is not installed')
}

fn missing_db_watch(_ &string, _ ProjectHooks) !u64 {
	return unavailable('database source watcher is not installed')
}

fn missing_server_step(step ServerStep, mut _ ServerConfiguration, _ &ServerContext) ! {
	return unavailable('server configuration adapter ${step} is not installed')
}

fn no_css_modules(_ &string) bool { return false }

fn no_css_modules_path(_ &string) []string { return []string{} }

fn missing_prepare_java(mut _ ServerConfiguration, _ &ServerContext, _ &lspmanager.CancellationToken) ! {
	return unavailable('managed Java runtime preparation is not installed')
}

fn missing_java_bundles(_ &string, _ &string) []string { return []string{} }

fn missing_jdtls_min_java(_ &ServerConfiguration) !u32 {
	return unavailable('JDTLS Java-version detector is not installed')
}

fn missing_java_jdks(_ u32, _ &string) []sdkapply.Jdk { return []sdkapply.Jdk{} }

fn missing_lombok(_ &ServerConfiguration, _ &ServerContext) !LombokSelection {
	return unavailable('Lombok agent resolution is not installed')
}

fn missing_deployment(_ bool, _ &string, _ &[]string, _ &Settings) !TransferReport {
	return unavailable('deployment engine is not installed')
}

fn missing_secret_get(_ &string) ?string { return none }

fn missing_secret_set(_ &string, _ &string) !bool {
	return unavailable('agent secret store is not installed')
}

fn missing_secret_delete(_ &string) {}

fn missing_secret_keys(_ &string) []string { return []string{} }

fn missing_trusted_attachments(_ &string) []string { return []string{} }

fn own_skill_root(root &string) []string { return [root.clone()] }

fn missing_plugin_skill_dirs(_ &string, _ bool) []string { return []string{} }

fn discard_event(_ &Event) {}

// The imported Gradle discovery can be supplied in full. This native adapter
// supports explicit links and the opened root without launching Gradle.
fn native_gradle_projects(root &string, settings &GradleSettings) []string {
	if settings.explicit_links { return settings.linked_projects.clone() }
	for name in ['settings.gradle', 'settings.gradle.kts', 'build.gradle', 'build.gradle.kts'] {
		if os.is_file(os.join_path(root.clone(), name)) { return [''] }
	}
	return []string{}
}

fn emit_warning(services &Services, window &string, root &string, message string) {
	services.emit(&Event{ kind: .notify, window: window.clone(), root: root.clone(), level: .warning, title: 'Project service unavailable', body: [message] })
}

fn call_ignored(services &Services, request EngineRequest) {
	services.engine(&request) or { emit_warning(services, &request.window, &request.root, err.msg()) }
}
