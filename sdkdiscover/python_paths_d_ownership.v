module sdkdiscover

import crypto.sha256
import encoding.base64
import os
import strings
import toml

pub fn project_venv_python(root_borrow &string) ?string {
	root := root_borrow.clone()

	for v in project_venvs {
		dir := join(root, v)
		if os.is_file(join(dir, 'pyvenv.cfg'.to_owned())) {
			python := join(join(dir, bin_dir()), exe('python'.to_owned()))
			if os.is_file(python) { return python }
		}
	}
	for env in subdirs(join(root, '.pixi/envs'.to_owned())) {
		for path in [join(env, exe('python'.to_owned())),
			join(join(env, 'bin'.to_owned()), exe('python'.to_owned()))] {
			if os.is_file(path) { return path.clone() }
		}
	}
	if python := pipenv_env_python(root) { return python }
	return hatch_default_python(root)
}

pub fn workon_homes(home_borrow &string, env map[string]string) []string {
	home := home_borrow.clone()

	data := nonempty(&env, 'XDG_DATA_HOME'.to_owned()) or { join(home, '.local/share'.to_owned()) }
	mut defaults := [join(home, '.virtualenvs'.to_owned()), join(data, 'virtualenvs'.to_owned())]
	if current() != .windows { defaults.reverse_in_place() }
	mut out := []string{}
	if selected := nonempty(&env, 'WORKON_HOME'.to_owned()) { out << selected }
	out << defaults
	return out
}

pub fn pipfile_dir(root_borrow &string) ?string {
	root := root_borrow.clone()

	dirs := ancestors(root)
	for i in 0 .. min(dirs.len, pipfile_max_depth) {
		if os.is_file(join(dirs[i], 'Pipfile'.to_owned())) { return dirs[i].clone() }
	}
	return none
}

pub fn pipenv_env_name(dir_borrow &string) string {
	dir := dir_borrow.clone()

	mut name := strings.new_builder(48)
	runes := filename(dir).runes()
	for i in 0 .. min(runes.len, 42) {
		c := runes[i]
		if c in ' &$`!*@"()[]\\\r\n\t'.runes() {
			name.write_string('_')
		} else {
			name.write_rune(c)
		}
	}
	digest := sha256.sum(join(dir, 'Pipfile'.to_owned()).bytes())
	hash := base64.url_encode(digest[..6])
	return name.str() + '-' + hash
}

pub fn pipenv_project(venv_borrow &string) ?string {
	venv := venv_borrow.clone()

	text := os.read_file(join(venv, '.project'.to_owned())) or { return none }
	project := text.trim_space()
	named := filename(venv) == pipenv_env_name(project)
	if os.is_abs_path(project) && os.is_file(join(project, 'Pipfile'.to_owned())) && (named || venv == join(project, '.venv'.to_owned())) {
		return project.clone()
	}
	return none
}

pub fn pipenv_env_python(root_borrow &string) ?string {
	root := root_borrow.clone()

	dir := pipfile_dir(root) or { return none }
	env := project_env(dir)
	mut homes := []string{}
	if home := home_dir() { homes = workon_homes(home, env.clone()) }
	custom := env['PIPENV_CUSTOM_VENV_NAME'] or { '' }
	return pipenv_env_in(dir, homes, custom)
}

fn virtualenv_python(home_borrow &string) ?string {
	home := home_borrow.clone()

	python := join(join(home, bin_dir()), exe('python'.to_owned()))
	if os.is_file(join(home, 'pyvenv.cfg'.to_owned())) && os.is_file(python) { return python }
	return none
}

pub fn pipenv_env_in(dir_borrow &string, homes []string, custom_name_borrow &string) ?string {
	dir := dir_borrow.clone()
	custom_name := custom_name_borrow.clone()

	dot_venv := join(dir, '.venv'.to_owned())
	if os.is_file(dot_venv) {
		text := os.read_file(dot_venv) or { return none }
		pointer := text.trim_space()
		if pointer != '' {
			mut count := 0
			for part in pointer.split(os.path_separator) {
				if part != '.' && part != '' { count++ }
			}
			mut home := ''.to_owned()
			if count > 1 || pointer.ends_with(os.path_separator) || os.is_abs_path(pointer) {
				home = join(dir, pointer)
			} else {
				if homes.len == 0 { return none }
				home = join(homes[0], pointer)
			}
			real := canonical(home) or { return none }
			return virtualenv_python(real)
		}
	}
	if python := virtualenv_python(dot_venv) { return python }
	if custom_name != '' {
		if os.is_abs_path(custom_name) { return virtualenv_python(custom_name) }
		if homes.len == 0 { return none }
		return virtualenv_python(join(homes[0], custom_name))
	}
	mut names := [pipenv_env_name(dir)]
	if real := canonical(dir) {
		name := pipenv_env_name(real)
		if name !in names { names << name }
	}
	for home in homes {
		for name in names { if python := virtualenv_python(join(home, name)) { return python } }
	}
	return none
}

pub fn usable(path_borrow &string) bool {
	path := path_borrow.clone()

	$if macos {
		if starts_path(path, '/usr/bin'.to_owned()) {
			return os.is_dir('/Library/Developer/CommandLineTools/usr/bin') || os.is_dir('/Applications/Xcode.app')
		}
	}
	return true
}

fn digits(text_borrow &string) bool {
	text := text_borrow.clone()
	if text == '' { return false }
	for c in text.bytes() { if c < `0` || c > `9` { return false } }
	return true
}

pub fn is_python_name(name_borrow &string) bool {
	name := name_borrow.clone()

	n := if name.ends_with('.exe') { name[..name.len - 4] } else { name.clone() }
	if !n.starts_with('python') { return false }
	rest := n[6..]
	return rest == '' || rest == '3' || (rest.starts_with('3.') && digits(rest[2..]))
}

pub fn poetry_venv_dirs(host Host, home_borrow &string, env map[string]string) []string {
	home := home_borrow.clone()

	cache := nonempty(&env, 'POETRY_CACHE_DIR'.to_owned()) or {
		match host {
			.windows {
				local := nonempty(&env, 'LOCALAPPDATA'.to_owned()) or { join(home, 'AppData/Local'.to_owned()) }
				join(local, 'pypoetry/Cache'.to_owned())
			}
			.mac { join(home, 'Library/Caches/pypoetry'.to_owned()) }
			.unix {
				xdg := nonempty(&env, 'XDG_CACHE_HOME'.to_owned()) or { join(home, '.cache'.to_owned()) }
				join(xdg, 'pypoetry'.to_owned())
			}
		}
	}
	mut out := []string{}
	if custom := nonempty(&env, 'POETRY_VIRTUALENVS_PATH'.to_owned()) { out << custom }
	out << join(cache, 'virtualenvs'.to_owned())
	return out
}

pub fn hatch_env_dir(host Host, home_borrow &string, env map[string]string) string {
	home := home_borrow.clone()

	data := nonempty(&env, 'HATCH_DATA_DIR'.to_owned()) or {
		match host {
			.windows {
				local := nonempty(&env, 'LOCALAPPDATA'.to_owned()) or { join(home, 'AppData/Local'.to_owned()) }
				join(local, 'hatch'.to_owned())
			}
			.mac { join(home, 'Library/Application Support/hatch'.to_owned()) }
			.unix {
				xdg := nonempty(&env, 'XDG_DATA_HOME'.to_owned()) or { join(home, '.local/share'.to_owned()) }
				join(xdg, 'hatch'.to_owned())
			}
		}
	}
	return join(data, 'env/virtual'.to_owned())
}

pub fn hatch_project_id(host Host, root_borrow &string) string {
	root := root_borrow.clone()

	path := if host == .unix { root.clone() } else { casefold(root) }
	digest := sha256.sum(path.bytes())
	encoded := base64.url_encode(digest)
	return encoded[..8].clone()
}

pub fn casefold(text_borrow &string) string {
	text := text_borrow.clone()

	mut out := strings.new_builder(text.len)
	for c in text.runes() {
		match c {
			`İ` { out.write_string('i\u0307') }
			`ß`, `ẞ` { out.write_string('ss') }
			`ſ` { out.write_string('s') }
			`ς` { out.write_string('σ') }
			`µ` { out.write_string('μ') }
			`ﬀ` { out.write_string('ff') }
			`ﬁ` { out.write_string('fi') }
			`ﬂ` { out.write_string('fl') }
			`ﬃ` { out.write_string('ffi') }
			`ﬄ` { out.write_string('ffl') }
			`ﬅ`, `ﬆ` { out.write_string('st') }
			else { out.write_string(c.str().to_lower()) }
		}
	}
	return out.str()
}

pub fn hatch_env(venv_borrow &string) ?HatchEnv {
	venv := venv_borrow.clone()

	project := grandparent(venv) or { return none }
	storage := parent(project) or { return none }
	if !ends_path(storage, os.join_path('env', 'virtual')) { return none }
	name := filename(venv)
	owner := filename(project)
	if name == owner { return HatchEnv{ project: owner.clone(), name: default_hatch_env } }
	if name.starts_with('hatch-') { return none }
	return HatchEnv{ project: owner.clone(), name: name.clone() }
}

pub fn hatch_project_root(root_borrow &string) ?string {
	root := root_borrow.clone()

	for dir in ancestors(root) {
		if os.is_file(join(dir, 'pyproject.toml'.to_owned())) || os.is_file(join(dir, 'setup.py'.to_owned())) {
			return dir.clone()
		}
	}
	if os.is_file(join(root, 'hatch.toml'.to_owned())) { return root.clone() }
	return none
}

fn read_toml(path_borrow &string) ?toml.Any {
	path := path_borrow.clone()

	if !os.is_file(path) { return none }
	doc := toml.parse_file(path) or { return none }
	return doc.to_any()
}

pub fn hatch_project_config(root_borrow &string) ?HatchConfig {
	root := root_borrow.clone()

	project := hatch_project_root(root) or { return none }
	config := join(project, 'hatch.toml'.to_owned())
	if os.is_file(config) {
		settings := read_toml(config) or { return none }
		return HatchConfig{ project: project.clone(), settings: settings }
	}
	metadata := read_toml(join(project, 'pyproject.toml'.to_owned())) or { return none }
	settings := metadata.value_opt('tool.hatch') or { return none }
	if settings !is map[string]toml.Any { return none }
	return HatchConfig{ project: project.clone(), settings: settings }
}

pub fn hatch_default_python(root_borrow &string) ?string {
	root := root_borrow.clone()

	config := hatch_project_config(root) or { return none }
	env := project_env(config.project)
	mut custom := nonempty(&env, 'HATCH_ENV_TYPE_VIRTUAL_PATH'.to_owned()) or { '' }
	if custom == '' {
		if value := config.settings.value_opt('envs.default.path') {
			if value is string { custom = value.clone() }
		}
	}
	if custom != '' {
		home := if os.is_abs_path(custom) {
			custom.clone()
		} else {
			canonical(join(config.project, custom)) or { return none }
		}
		return virtualenv_python(home)
	}
	for python in stored_hatch_env_pythons(config.project) {
		if home := venv_of(python) {
			if h := hatch_env(home) {
				if h.name == default_hatch_env { return python.clone() }
			}
		}
	}
	return none
}

pub fn stored_hatch_env_pythons(project_borrow &string) []string {
	project := project_borrow.clone()

	home := home_dir() or { return []string{} }
	return hatch_envs_in(project, hatch_env_dir(current(), home, host_env()), current())
}

pub fn hatch_envs_in(root_borrow &string, storage_borrow &string, host Host) []string {
	root := root_borrow.clone()
	storage := storage_borrow.clone()

	mut ids := [hatch_project_id(host, root)]
	if real := canonical(root) {
		id := hatch_project_id(host, real)
		if id !in ids { ids << id }
	}
	mut out := []string{}
	for project in subdirs(storage) {
		for id in ids {
			for env in subdirs(join(project, id)) {
				if _ := hatch_env(env) {
					python := join(join(env, bin_dir()), exe('python'.to_owned()))
					if os.is_file(python) { out << python }
				}
			}
		}
	}
	return out
}

pub fn uv_python_dirs(host Host, home_borrow &string, env map[string]string) []string {
	home := home_borrow.clone()

	mut data := []string{}
	if host == .windows {
		roaming := nonempty(&env, 'APPDATA'.to_owned()) or { join(home, 'AppData/Roaming'.to_owned()) }
		data << join(roaming, 'uv'.to_owned())
		data << join(roaming, 'uv/data'.to_owned())
	} else {
		xdg := nonempty(&env, 'XDG_DATA_HOME'.to_owned()) or { join(home, '.local/share'.to_owned()) }
		data << join(xdg, 'uv'.to_owned())
		if host == .mac { data << join(home, 'Library/Application Support/uv'.to_owned()) }
	}
	mut out := []string{}
	if custom := nonempty(&env, 'UV_PYTHON_INSTALL_DIR'.to_owned()) { out << custom }
	for dir in data { out << join(dir, 'python'.to_owned()) }
	return out
}

pub fn uv_python(install_borrow &string) ?string {
	install := install_borrow.clone()

	for p in [join(install, exe('python'.to_owned())),
		join(join(install, 'bin'.to_owned()), exe('python3'.to_owned()))] {
		if os.is_file(p) { return p.clone() }
	}
	return none
}
