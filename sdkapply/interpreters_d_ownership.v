module sdkapply

import os
import toml

fn non_empty(value string) ?string {
	trimmed := value.trim_space()
	if trimmed == '' { return none }
	return trimmed.clone()
}

pub fn setting_path(root string, value string) ?string {
	text := non_empty(value) or { return none }
	mut path := text.clone()
	if text.starts_with('~/') {
		home := os.home_dir()
		if home == '' { return none }
		path = join(home, text[2..])
	}
	return join(root, path)
}

pub fn toml_has_table(file string, table string) bool {
	doc := toml.parse_file(file) or { return false }
	value := doc.value_opt(table) or { return false }
	return value is map[string]toml.Any
}

pub fn ruff_configuration(root string, configured string) !OptionalPath {
	path := setting_path(root, configured) or { return OptionalPath{} }
	if os.is_file(path) { return OptionalPath{ value: path } }
	if !os.is_dir(path) { return error('Ruff configuration path does not exist: ${path}') }
	for name in ['ruff.toml', '.ruff.toml'] {
		file := join(path, name)
		if os.is_file(file) { return OptionalPath{ value: file } }
	}
	pyproject := join(path, 'pyproject.toml')
	if toml_has_table(pyproject, 'tool.ruff') { return OptionalPath{ value: pyproject } }
	return error('Ruff configuration directory has no ruff.toml, .ruff.toml, or pyproject.toml with [tool.ruff]: ${path}')
}

pub fn python_interpreter(root string, s &Settings) ?string {
	if python_target(s) != '' { return none }
	if path := setting_path(root, s.text('languages.python.interpreter')) {
		if os.is_file(path) { return path }
	}
	if path := s.services.project_python(root) { return path }
	return pinned_python(root, s)
}

fn python_target(s &Settings) string {
	interpreter := s.text('languages.python.interpreter').trim_space()
	if !interpreter.starts_with('target:') { return '' }
	return interpreter['target:'.len..].trim_space().clone()
}

fn pinned_python(root string, s &Settings) ?string {
	dir := s.services.pinned_install(root, .python) or { return none }
	for path in [join(dir, 'bin/' + exe('python')), join(dir, exe('python'))] {
		if os.is_file(path) { return path.clone() }
	}
	return none
}

pub fn absolute_setting_path(value string) ?string {
	path := setting_path('', value) or { return none }
	if os.is_abs_path(path) { return path }
	return none
}

pub fn user_path(value string) !string {
	path := absolute_setting_path(value) or { return UserPathError{ problem: .invalid } }
	if path.contains(path_separator()) { return UserPathError{ problem: .invalid } }
	$if windows {
		if path.contains('"') { return UserPathError{ problem: .invalid } }
	}
	if !os.is_dir(path) { return UserPathError{ problem: .missing } }
	return path
}

fn names_interpreter(key string, python string) bool {
	path := absolute_setting_path(key) or { return false }
	$if windows {
		return path.replace('\\', '/').to_lower() == python.replace('\\', '/').to_lower()
	}
	return path == python
}

pub fn interpreter_user_paths(python string, s &Settings) []string {
	mut out := []string{}
	value := j_path(&s.values, 'languages.python.interpreterPaths') or { return out }
	for interpreter, paths in j_object(&value) {
		if !names_interpreter(interpreter, python) { continue }
		for text in j_strings(&paths) {
			path := user_path(text) or { continue }
			if path !in out { out << path }
		}
	}
	return out
}

pub fn python_server_interpreter(root string, server_root string, s &Settings) ?string {
	if s.text('languages.python.interpreter').trim_space() == '' {
		if python := s.services.project_python(server_root) { return python }
	}
	return python_interpreter(root, s)
}

pub fn python_interpreter_near(root string, near ?string, s &Settings) ?string {
	if python_target(s) != '' { return none }
	if python := setting_path(root, s.text('languages.python.interpreter')) {
		if os.is_file(python) { return python }
	}
	mut closest := root.clone()
	if dir := near {
		if is_within(dir, root) { closest = dir.clone() }
	}
	for dir in ancestors(closest.clone()) {
		if !is_within(dir.clone(), root) { break }
		if python := s.services.project_python(dir) { return python }
	}
	return pinned_python(closest, s)
}

pub fn ruby_interpreter(root string, s &Settings) ?string {
	if ruby := setting_path(root, s.text('languages.ruby.interpreter')) { return ruby }
	return s.services.project_ruby(root)
}

pub fn node_dir(root string, s &Settings) ?string {
	if node := setting_path(root, s.text('languages.node.interpreter')) { return parent_dir(node) }
	dir := s.services.pinned_install(root, .node) or { return none }
	bin := join(dir, 'bin')
	if os.is_file(join(bin, exe('node'))) { return bin }
	return none
}

pub fn php_dir(root string, s &Settings) ?string {
	php := setting_path(root, s.text('languages.php.interpreter')) or { return none }
	return parent_dir(php)
}

pub fn rust_bin(root string, s &Settings) ?RustBin {
	dir := setting_path(root, s.text('languages.rust.toolchain')) or { return none }
	bin := if os.is_file(join(dir, 'bin/' + exe('rustc'))) || os.is_file(join(dir, 'bin/' + exe('cargo'))) {
		join(dir, 'bin')
	} else {
		dir.clone()
	}
	home := parent_dir(bin.clone())
	mut toolchain := ?string(none)
	if base_name(parent_dir(home.clone())) == 'toolchains' { toolchain = base_name(home) }
	return RustBin{ bin: bin, toolchain: toolchain }
}

pub fn goroot(root string, s &Settings) ?string {
	if dir := setting_path(root, s.text('languages.go.goroot')) { return dir }
	install := s.services.pinned_install(root, .go) or { return none }
	for dir in [install.clone(), join(install, 'go')] {
		if os.is_file(join(dir.clone(), 'bin/' + exe('go'))) { return dir.clone() }
	}
	return none
}

pub fn zig_bin(root string, s &Settings) ?string {
	path := setting_path(root, s.text('languages.zig.zig')) or { return none }
	if os.is_file(path) { return parent_dir(path) }
	return path
}

pub fn tool_install_environment(root string, s &Settings) ToolInstallEnvironment {
	mut runtime := ToolInstallEnvironment{}
	if go_home := goroot(root, s) {
		runtime.commands['go'] = join(go_home, 'bin/' + exe('go'))
		runtime.env['GOROOT'] = go_home.clone()
	}
	if node := node_dir(root, s) {
		runtime.commands['node'] = setting_path(root, s.text('languages.node.interpreter')) or { join(node, exe('node')) }
	}
	if ruby := ruby_interpreter(root, s) { runtime.commands['ruby'] = ruby }
	if python := python_interpreter(root, s) { runtime.commands['python'] = python }
	return runtime
}

pub fn tool_command(root string, s &Settings, command string) ?string {
	custom := setting_path(root, tool_path(s, command))
	if command == 'godot' {
		if path := custom {
			if os.is_file(path) { return path.clone() }
			return none
		}
		return which(command)
	}
	if path := custom { return path.clone() }
	return flutter_sdk_tool(root, s, command)
}

fn tool_path(s &Settings, command string) string {
	tools := j_path(&s.values, 'tools') or { return '' }
	value := j_get(&tools, command) or { return '' }
	if value is string { return value.clone() }
	return j_text(&value, 'path')
}

pub fn flutter_sdk_tool(root string, s &Settings, command string) ?string {
	sdk := setting_path(root, s.text('languages.flutter.sdk')) or { return none }
	bin := join(sdk, 'bin')
	if command !in ['flutter', 'dart'] { return none }
	if command == 'dart' {
		native := join(bin, 'cache/dart-sdk/bin/' + exe('dart'))
		if os.is_file(native) { return native }
	}
	$if windows {
		return join(bin, command + '.bat')
	}
	return join(bin, command)
}

pub fn resolve_run_command(mut config RunConfig, root string, s &Settings) {
	if config.command in ['godot', 'flutter', 'dart'] {
		if path := tool_command(root, s, config.command) { config.command = path }
	}
}

fn environment_of(python string) ?string {
	if env := venv_of(python) { return env }
	bin := parent_dir(python)
	if base_name(bin.clone()) in ['bin', 'Scripts'] { return parent_dir(bin) }
	return none
}

pub fn tsdk(root string, s &Settings) ?string {
	version := s.text('languages.typescript.version').trim_space()
	if version in ['', 'bundled'] { return none }
	if version == 'workspace' { return s.services.workspace_typescript(root) }
	path := setting_path(root, version) or { return none }
	if os.file_ext(path) == '.js' { return parent_dir(path) }
	return path
}

pub fn native_tsdk(root string, s &Settings) ?string {
	version := s.text('languages.typescript.version').trim_space()
	if version in ['', 'bundled'] { return none }
	if version == 'workspace' {
		return s.services.native_typescript(join(root, 'node_modules/typescript'))
	}
	path := setting_path(root, version) or { return none }
	return s.services.native_typescript(path)
}
