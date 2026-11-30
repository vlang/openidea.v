module sdkapply

import os
import x.json2

pub enum Tool {
	python
	node
	ruby
	go
	java
	maven
	gradle
}

// Dependency functions are defined in other Rust modules. They are injectable
// native services, separate from every translated apply.rs policy decision.
pub struct Services {
pub:
	project_python          fn (string) ?string                                    = native_project_python
	pinned_install          fn (string, Tool) ?string                              = unavailable_pin
	project_ruby            fn (string) ?string                                    = native_project_ruby
	jdk_at                  fn (string) ?Jdk                                       = native_jdk_at
	installed_jdks          fn () []Jdk                                            = native_installed_jdks
	project_java_version    fn (string) ?u32                                       = unavailable_java_version
	validate_server_jdk     fn (Jdk) !                                             = native_validate_server_jdk
	workspace_typescript    fn (string) ?string                                    = native_workspace_typescript
	native_typescript       fn (string) ?string                                    = unavailable_native_typescript
	has_ts_api              fn (string) bool                                       = native_has_ts_api
	own_typescript          fn (string) ?string                                    = native_own_typescript
	vue_package             fn (string, string) ?string                            = unavailable_server_package
	vue_project             fn (string) bool                                       = native_vue_project
	vue_cli_paths           fn (string, ?string) map[string][]string               = unavailable_cli_paths
	path_aliases            fn (string) map[string][]string                        = unavailable_aliases
	vue_resolution_plugin   fn (string) ?json2.Any                                 = unavailable_resolution_plugin
	alias_packages          fn (string) []string                                   = unavailable_packages
	alias_plugin            fn (string, string, []string) ?json2.Any               = unavailable_alias_plugin
	css_enabled             fn (string) bool                                       = unavailable_css_enabled
	declared_plugins        fn (string) map[string]string                          = unavailable_declared_plugins
	plugin_probe            fn (string, string, map[string]string) ?string         = unavailable_plugin_probe
	angular_package         fn (string, string, string, map[string]string) ?string = unavailable_angular_package
	angular_core_version    fn (string) ?string                                      = unavailable_version
	angular_version_args    fn (string) []string                                     = unavailable_version_args
	ruby_gem_bins           fn (string, string) []string                             = native_ruby_gem_bins
	go_build                fn (&Settings) json2.Any                                 = native_go_build
	go_modules              fn (string, &Settings) map[string]string                 = native_go_modules
	php_level               fn (string, &Settings) ?string                           = native_php_level
	php_stubs               fn (string, &Settings) ?[]string                         = native_php_stubs
	php_includes            fn (string, &Settings) []string                          = native_php_includes
	configure_extra         fn (mut LanguageServerConfig, string, string, &Settings) = unavailable_extra_server
	user_run_configs        fn (string) []RunConfig    = unavailable_runs
	detected_run_configs    fn (string) []RunConfig    = unavailable_runs
	project_cache_path      fn (string, string) string = native_project_cache_path
	gradle_classpath_script fn () ?string              = native_gradle_script
}

fn unavailable_pin(_ string, _ Tool) ?string { return none }

fn unavailable_java_version(_ string) ?u32 { return none }

fn unavailable_native_typescript(_ string) ?string { return none }

fn unavailable_server_package(_ string, _ string) ?string { return none }

fn unavailable_cli_paths(_ string, _ ?string) map[string][]string { return map[string][]string{} }

fn unavailable_aliases(_ string) map[string][]string { return map[string][]string{} }

fn unavailable_resolution_plugin(_ string) ?json2.Any { return none }

fn unavailable_packages(_ string) []string { return []string{} }

fn unavailable_alias_plugin(_ string, _ string, _ []string) ?json2.Any { return none }

fn unavailable_css_enabled(_ string) bool { return false }

fn unavailable_declared_plugins(_ string) map[string]string { return map[string]string{} }

fn unavailable_plugin_probe(_ string, _ string, _ map[string]string) ?string { return none }

fn unavailable_angular_package(_ string, _ string, _ string, _ map[string]string) ?string {
	return none
}

fn unavailable_version(_ string) ?string { return none }

fn unavailable_version_args(_ string) []string { return []string{} }

fn unavailable_runs(_ string) []RunConfig { return []RunConfig{} }

fn native_gradle_script() ?string { return script.clone() }

fn unavailable_extra_server(mut cfg LanguageServerConfig, _ string, _ string, _ &Settings) {
	cfg.launch_error = '${cfg.name}: native configuration adapter is not installed'
}

fn native_project_cache_path(root string, file string) string {
	return join(root, '.openidea/' + file)
}

fn native_project_python(root string) ?string {
	for name in ['.venv', 'venv', '.env', 'env'] {
		path := join(join(root, name), bin_dir() + '/' + exe('python'))
		if os.is_file(path) { return path }
	}
	return none
}

fn native_project_ruby(_ string) ?string { return which('ruby') }

fn native_jdk_at(path string) ?Jdk {
	if !os.is_file(join(path, 'bin/' + exe('java'))) || !os.is_file(join(path, 'bin/' + exe('javac'))) {
		return none
	}
	release := os.read_file(join(path, 'release')) or { return none }
	for line in release.split_into_lines() {
		if line.starts_with('JAVA_VERSION=') {
			version := line.all_after('=').trim('" \r\n')
			parts := version.split('.')
			major := if parts.len > 1 && parts[0] == '1' {
				parts[1].all_before('_').u32()
			} else {
				parts[0].all_before('-').u32()
			}
			if major > 0 { return Jdk{ home: path.clone(), major: major } }
		}
	}
	return none
}

fn native_installed_jdks() []Jdk {
	mut out := []Jdk{}
	home := os.getenv('JAVA_HOME')
	if home != '' {
		if jdk := native_jdk_at(home) { out << jdk }
	}
	return out
}

fn native_validate_server_jdk(jdk Jdk) ! {
	java := join(jdk.home, 'bin/' + exe('java'))
	if !os.is_file(java) { return error('The language server JDK has no Java executable: ${java}') }
	if !os.is_dir(join(jdk.home, 'jmods')) && !os.is_file(join(jdk.home, 'lib/modules')) {
		return error('The language server JDK ${jdk.home} is incomplete; Java bundles require a full modular JDK')
	}
	$if !windows {
		if !os.is_executable(java) { return error('Java is not executable: ${java}') }
	}
}

fn native_workspace_typescript(root string) ?string {
	for dir in ancestors(root) {
		lib := join(dir, 'node_modules/typescript/lib')
		if native_has_ts_api(lib) { return lib }
	}
	return none
}

fn native_has_ts_api(lib string) bool { return os.is_file(join(lib, 'typescript.js')) }

fn native_own_typescript(package string) ?string {
	lib := join(package, 'node_modules/typescript/lib')
	if native_has_ts_api(lib) { return lib }
	return none
}

fn native_vue_project(root string) bool {
	text := os.read_file(join(root, 'package.json')) or { return false }
	value := json2.decode[json2.Any](text) or { return false }
	for field in ['dependencies', 'devDependencies', 'peerDependencies'] {
		deps := j_get(&value, field) or { continue }
		if _ := j_get(&deps, 'vue') { return true }
		if _ := j_get(&deps, '@vue/cli-service') { return true }
	}
	return false
}

fn native_ruby_gem_bins(ruby string, _ string) []string { return [parent_dir(ruby)] }

fn native_go_build(s &Settings) json2.Any {
	mut out := json2.Any(map[string]json2.Any{})
	mut tags := s.text('languages.go.buildTags.custom').replace(',', ' ').fields()
	if version := non_empty(s.text('languages.go.buildTags.version')) { tags << version }
	mut flags := []string{}
	if tags.len > 0 { flags << '-tags=' + tags.join(',') }
	if compiler := non_empty(s.text('languages.go.buildTags.compiler')) {
		flags << '-compiler=' + compiler
	}
	if flags.len > 0 { j_set_path(mut out, 'buildFlags', json_strings(flags)) }
	for pair in [['GOOS', 'os'], ['GOARCH', 'arch'], ['CGO_ENABLED', 'cgo']] {
		value := s.text('languages.go.buildTags.' + pair[1]).trim_space()
		if value != '' { j_set_path(mut out, 'env.' + pair[0], json2.Any(value.clone())) }
	}
	mut experiments := []string{}
	for item in s.text('languages.go.buildTags.experiments').split(',') {
		if value := non_empty(item) { experiments << value }
	}
	if experiments.len > 0 {
		j_set_path(mut out, 'env.GOEXPERIMENT', json2.Any(experiments.join(',')))
	}
	return out
}

fn native_go_modules(_ string, s &Settings) map[string]string {
	value := j_path(&s.values, 'languages.go.modules.env') or { return map[string]string{} }
	return j_string_map(&value)
}

fn native_php_level(_ string, s &Settings) ?string {
	return non_empty(s.text('languages.php.languageLevel'))
}

fn native_php_stubs(_ string, s &Settings) ?[]string {
	value := j_path(&s.values, 'languages.php.stubs') or { return none }
	return j_strings(&value)
}

fn native_php_includes(root string, s &Settings) []string {
	mut out := []string{}
	for value in s.strings('languages.php.includePaths') {
		if path := setting_path(root, value) { out << path }
	}
	return out
}

fn exe(name string) string {
	$if windows {
		return name + '.exe'
	}
	return name.clone()
}

fn bin_dir() string {
	$if windows {
		return 'Scripts'
	}
	return 'bin'
}

fn command_script(name string) string {
	$if windows {
		return name + '.cmd'
	}
	return name.clone()
}

fn path_separator() string {
	$if windows {
		return ';'
	}
	return ':'
}

fn join(root string, path string) string {
	if os.is_abs_path(path) { return path.clone() }
	if root == '' { return path.clone() }
	if path == '' { return root.clone() }
	return os.join_path(root.clone(), path.clone())
}

fn ancestors(path string) []string {
	mut out := []string{}
	mut current := path.clone()
	for {
		out << current.clone()
		parent := parent_dir(current.clone())
		if parent == current || current == '' || parent == '.' { break }
		current = parent
	}
	return out
}

fn is_within(path string, root string) bool {
	if path == root { return true }
	sep := if root.ends_with('/') || root.ends_with('\\') { '' } else { os.path_separator }
	return path.starts_with(root + sep)
}

fn which(command string) ?string { return os.find_abs_path_of_executable(command) or { none } }

fn find_command(command string, search string, cwd string) ?string {
	if command.contains('/') || command.contains('\\') {
		path := join(cwd, command)
		if os.is_file(path) { return path }
		return none
	}
	for dir in search.split(path_separator()) {
		for name in [command.clone(), exe(command), command_script(command)] {
			candidate := join(dir, name)
			if os.is_file(candidate) { return candidate }
		}
	}
	return none
}

fn path_with(dirs &[]string) string {
	mut out := []string{}
	for dir in dirs { if dir !in out { out << dir.clone() } }
	for dir in os.getenv('PATH').split(path_separator()) { if dir !in out { out << dir.clone() } }
	return out.join(path_separator())
}

fn venv_of(python string) ?string {
	parent := parent_dir(python)
	if base_name(parent.clone()) !in ['bin', 'Scripts'] { return none }
	env := parent_dir(parent)
	if os.is_file(join(env.clone(), 'pyvenv.cfg')) { return env }
	return none
}

fn project_bin(name string, root string, near string) ?string {
	for dir in ancestors(near) {
		if !is_within(dir.clone(), root) { break }
		bin := join(dir, 'node_modules/.bin/' + command_script(name))
		if os.is_file(bin) { return bin }
	}
	return none
}

fn warn(message string) { eprintln('sdkapply: ' + message) }

fn parent_dir(path string) string { return os.dir(path.clone()) }

fn base_name(path string) string { return os.base(path.clone()) }

fn file_stem(path string) string {
	name := base_name(path)
	if name in ['.', '..'] { return name }
	if at := name.last_index('.') {
		if at > 0 { return name[..at].clone() }
	}
	return name
}
