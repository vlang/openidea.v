module sdkdiscover

import os

pub fn conda_env_list_prefixes(output_borrow &string) []string {
	output := output_borrow.clone()

	mut out := []string{}
	for raw in output.split_into_lines() {
		line := raw.trim_left('#* ').trim_right(' \t\r\n')
		if line == '' || line.starts_with('#') { continue }
		mut start := line.len
		for i, c in line.bytes() {
			if c in [`/`, `~`] { start = min(start, i) }
			if c == `\\` && i + 1 < line.len && line[i + 1] == `\\` { start = min(start, i) }
			if i + 2 < line.len && ((c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`)) && line[i + 1] == `:` && line[i + 2] in [
				`\\`,
				`/`,
			] {
				start = min(start, i)
			}
		}
		if start < line.len { out << line[start..].trim_space() }
	}
	return out
}

pub fn conda_environments_txt_prefixes(output_borrow &string) []string {
	output := output_borrow.clone()

	mut out := []string{}
	for raw in output.split_into_lines() {
		line := raw.trim_space()
		if line != '' && !line.starts_with('#') { out << line.clone() }
	}
	return out
}

pub fn conda_install_guesses(home_borrow &string, env map[string]string) []string {
	home := home_borrow.clone()

	mut roots := []string{}
	for name in conda_names { roots << join(home, name) }
	roots << join(home, 'opt/miniconda3'.to_owned())
	roots << '/opt/homebrew/Caskroom/miniconda/base'
	roots << '/opt/miniconda3'
	roots << '/opt/anaconda3'
	if data := nonempty(&env, 'ProgramData'.to_owned()) {
		for name in conda_names { roots << join(data, name) }
	}
	return roots
}

pub fn conda_of_install(root_borrow &string) ?string {
	root := root_borrow.clone()

	conda := if current() == .windows {
		join(root, 'Scripts/conda.exe'.to_owned())
	} else {
		join(root, 'bin/conda'.to_owned())
	}
	if os.is_file(conda) { return conda }
	return none
}

pub fn conda_install_of(python_borrow &string) ?string {
	python := python_borrow.clone()

	env := conda_env_home(python) or { return none }
	if os.is_dir(join(env, 'condabin'.to_owned())) { return env.clone() }
	p := parent(env) or { return none }
	if filename(p) == 'envs' { return parent(p) }
	return none
}

pub fn conda_exe_for(base_borrow &string) ?string {
	base := base_borrow.clone()

	parts := base.split('.')
	mut bare := parts.len >= 1 && parts.len <= 3
	for part in parts { if !digits(part) { bare = false } }
	if bare { return conda_exe() }
	if root := conda_install_of(base) {
		if conda := conda_of_install(root) { return conda }
	}
	return conda_exe()
}

pub fn conda_exe() ?string {
	if conda := which('conda'.to_owned()) { return conda }
	home := home_dir() or { return none }
	env := host_env()
	return conda_exe_off_path(home, env.clone(), conda_install_guesses(home, env.clone()))
}

pub fn conda_exe_off_path(home_borrow &string, env map[string]string, guesses []string) ?string {
	home := home_borrow.clone()

	if conda := env['CONDA_EXE'] {
		if os.is_file(conda) { return conda.clone() }
	}
	mut roots := guesses.clone()
	text := os.read_file(join(home, '.conda/environments.txt'.to_owned())) or { '' }
	for prefix in conda_environments_txt_prefixes(text) {
		roots << prefix.clone()
		if p := parent(prefix) {
			if ends_path(p, 'envs'.to_owned()) {
				if install := parent(p) { roots << install }
			}
		}
	}
	for root in roots { if conda := conda_of_install(root) { return conda } }
	return none
}

pub fn conda_run_env(conda_borrow &string) map[string]string {
	conda := conda_borrow.clone()

	mut out := map[string]string{}
	$if windows {
		key := 'PATH'
		current_path := host_env()[key] or { '' }
		if path := conda_windows_path(conda, current_path) { out['PATH'] = path }
	}
	return out
}

pub fn conda_windows_path(conda_borrow &string, current_path_borrow &string) ?string {
	conda := conda_borrow.clone()
	current_path := current_path_borrow.clone()

	root := grandparent(conda) or { return none }
	mut dirs := [root.clone(), join(root, 'Library/mingw-w64/bin'.to_owned()),
		join(root, 'Library/usr/bin'.to_owned()), join(root, 'Library/bin'.to_owned()),
		join(root, 'Scripts'.to_owned()), join(root, 'bin'.to_owned())]
	dirs << split_path(current_path)
	sep := if current() == .windows { ';' } else { ':' }
	for dir in dirs { if dir.contains(sep) { return none } }
	return dirs.join(sep)
}

pub fn conda_env_home(python_borrow &string) ?string {
	python := python_borrow.clone()

	dir := parent(python) or { return none }
	bin := filename(dir)
	if bin == 'bin' || bin.to_lower() == 'scripts' { return parent(dir) }
	return dir.clone()
}

pub fn conda_env_name(python_borrow &string) ?string {
	python := python_borrow.clone()

	home := conda_env_home(python) or { return none }
	if os.is_dir(join(home, 'condabin'.to_owned())) { return 'base' }
	name := filename(home)
	if name == '' { return none }
	return name
}

pub fn pixi_env_home(python_borrow &string) ?string {
	python := python_borrow.clone()

	dir := parent(python) or { return none }
	env := if filename(dir) == 'bin' { parent(dir) or { return none } } else { dir.clone() }
	p := parent(env) or { return none }
	p2 := parent(p) or { return none }
	if filename(p) == 'envs' && filename(p2) == '.pixi' { return env.clone() }
	return none
}

pub fn pixi_env_name(python_borrow &string) ?string {
	python := python_borrow.clone()

	home := pixi_env_home(python) or { return none }
	return filename(home)
}

pub fn pyvenv_version(python_borrow &string) ?string {
	python := python_borrow.clone()

	home := venv_of(python) or { return none }
	cfg := os.read_file(join(home, 'pyvenv.cfg'.to_owned())) or { return none }
	for line in cfg.split_into_lines() {
		idx := line.index('=') or { continue }
		if line[..idx].trim_space() in ['version', 'version_info'] {
			return line[idx + 1..].trim_space()
		}
	}
	return none
}
