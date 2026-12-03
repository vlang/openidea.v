module sdkdiscover

import os
import x.json2

// Native adapter for python::hatch_env_paths. Existing environments are queried;
// no environment is created and custom paths are read from Hatch's own output.
fn hatch_env_paths(root_borrow &string, hatch_borrow &string) ?[]Candidate {
	root := root_borrow.clone()
	hatch := hatch_borrow.clone()

	output := query_in(hatch, ['--no-color', '--no-interactive', 'env', 'show', '--json'], root, map[string]string{}, version_timeout) or { return none }
	mut json := '{}'.to_owned()
	for line in output.split_into_lines() {
		if line.trim_left(' \t').starts_with('{') {
			json = line.clone()
			break
		}
	}
	decoded := json2.decode[json2.Any](json) or { return none }
	if decoded !is map[string]json2.Any { return none }
	mut names := decoded.keys().filter(!it.starts_with('hatch-'))
	names.sort()
	idx := names.index('default')
	if idx >= 0 {
		names.delete(idx)
		names.prepend('default')
	}
	mut out := []Candidate{}
	for name in names {
		text := query_in(hatch, ['--no-color', '--no-interactive', 'env', 'find', '--', name.clone()], root, map[string]string{}, version_timeout) or { continue }
		mut lines := text.split_into_lines()
		lines.reverse_in_place()
		for line in lines {
			home := line.trim_space()
			if !os.is_abs_path(home) || !os.is_file(join(home, 'pyvenv.cfg'.to_owned())) {
				continue
			}
			python := join(join(home, bin_dir()), exe('python'.to_owned()))
			if os.is_file(python) { out << Candidate{ path: python, source: name.clone() } }
			break
		}
	}
	return out
}

fn python_in_install(dir &string) ?string {
	candidates := if current() == .windows {
		[join(dir, 'python.exe'.to_owned())]
	} else {
		[join(dir, 'bin/python3'.to_owned()), join(dir, 'bin/python'.to_owned())]
	}
	for path in candidates { if os.is_file(path) { return path.clone() } }
	return none
}

fn conda_python(prefix_borrow &string) ?string {
	prefix := prefix_borrow.clone()

	for path in [join(prefix, exe('python'.to_owned())),
		join(join(prefix, bin_dir()), exe('python'.to_owned())),
		join(join(prefix, 'bin'.to_owned()), exe('python'.to_owned()))] {
		if os.is_file(path) { return path.clone() }
	}
	return none
}

pub fn (d &Discovery) python(root_borrow &string, hatch_override_borrow &string) []Sdk {
	root := root_borrow.clone()
	hatch_override := hatch_override_borrow.clone()

	mut found := []Candidate{}
	mut hatch_project := ''.to_owned()
	if root != '' {
		if config := hatch_project_config(root) { hatch_project = config.project.clone() }
	}
	mut hatch_names := map[string]string{}
	if root != '' {
		if hatch_project != '' {
			hatch := if hatch_override != '' {
				hatch_override.clone()
			} else {
				which('hatch'.to_owned()) or { '' }
			}
			mut queried := false
			if hatch != '' {
				if envs := hatch_env_paths(hatch_project, hatch) {
					queried = true
					for item in envs {
						if item.path !in hatch_names {
							hatch_names[item.path.clone()] = item.source.clone()
						}
						found << Candidate{ path: item.path.clone(), source: 'venv' }
					}
				}
			}
			if !queried {
				for p in stored_hatch_env_pythons(hatch_project) {
					found << Candidate{ path: p.clone(), source: 'venv' }
				}
			}
		}
		for v in project_venvs {
			dir := join(root, v)
			if os.is_file(join(dir, 'pyvenv.cfg'.to_owned())) {
				found << Candidate{ path: join(join(dir, bin_dir()), exe('python'.to_owned())), source: 'venv' }
			}
		}
		for env in subdirs(join(root, '.pixi/envs'.to_owned())) {
			for path in [join(env, exe('python'.to_owned())),
				join(join(env, 'bin'.to_owned()), exe('python'.to_owned()))] {
				if os.is_file(path) {
					found << Candidate{ path: path.clone(), source: 'pixi' }
					break
				}
			}
		}
		if python := pipenv_env_python(root) {
			mut existing := false
			for i in 0 .. found.len {
				if found[i].path == python {
					found[i].source = 'pipenv'
					existing = true
					break
				}
			}
			if !existing { found << Candidate{ path: python, source: 'pipenv' } }
		}
	}
	if venv := os.getenv_opt('VIRTUAL_ENV') {
		found << Candidate{ path: join(join(venv, bin_dir()), exe('python'.to_owned())), source: 'venv' }
	}
	if home := home_dir() {
		env := host_env()
		mut venv_dirs := workon_homes(home, env.clone())
		venv_dirs << poetry_venv_dirs(current(), home, env.clone())
		for dir in venv_dirs {
			for venv in subdirs(dir) {
				found << Candidate{ path: join(join(venv, bin_dir()), exe('python'.to_owned())), source: 'venv' }
			}
		}
		pyenv := os.getenv_opt('PYENV_ROOT') or { join(home, '.pyenv'.to_owned()) }
		for v in subdirs(join(pyenv, 'versions'.to_owned())) {
			found << Candidate{ path: join(join(v, bin_dir()), exe('python'.to_owned())), source: 'pyenv' }
		}
		for project in subdirs(hatch_env_dir(current(), home, env.clone())) {
			for id in subdirs(project) {
				for venv in subdirs(id) {
					if _ := hatch_env(venv) {
						found << Candidate{ path: join(join(venv, bin_dir()), exe('python'.to_owned())), source: 'venv' }
					}
				}
			}
		}
		for dir in uv_python_dirs(current(), home, env.clone()) {
			for v in subdirs(dir) {
				if p := uv_python(v) { found << Candidate{ path: p, source: 'uv' } }
			}
		}
		for install in d.services.installs(.python) {
			if p := python_in_install(install.path) {
				found << Candidate{ path: p, source: install.source.clone() }
			}
		}
		mut conda_roots := conda_install_guesses(home, env.clone())
		if prefix := os.getenv_opt('CONDA_PREFIX') { conda_roots << prefix }
		if text := os.read_file(join(home, '.conda/environments.txt'.to_owned())) {
			conda_roots << conda_environments_txt_prefixes(text)
		}
		if conda := conda_exe() {
			if base := grandparent(conda) { conda_roots << base }
			if list := query_in(conda, ['env', 'list'], ''.to_owned(), conda_run_env(conda), conda_env_list_timeout) {
				conda_roots << conda_env_list_prefixes(list)
			}
		}
		mut seen_roots := map[string]bool{}
		for base in conda_roots {
			if base in seen_roots { continue }
			seen_roots[base.clone()] = true
			if p := conda_python(base) { found << Candidate{ path: p, source: 'conda' } }
			for venv in subdirs(join(base, 'envs'.to_owned())) {
				if p := conda_python(venv) { found << Candidate{ path: p, source: 'conda' } }
			}
		}
	}
	for dir in split_path(search_path()) {
		if ends_path(dir, os.join_path('.pyenv', 'shims')) || d.services.is_shims_dir(dir) {
			continue
		}
		mut names := (os.ls(dir) or { []string{} }).filter(is_python_name(it))
		names.sort()
		for name in names { found << Candidate{ path: join(dir, name), source: 'system' } }
	}
	mut seen_venv := map[string]bool{}
	mut seen_real := map[string]bool{}
	mut jobs := []Probe{}
	for item in found {
		if !os.is_file(item.path) || !usable(item.path) { continue }
		venv := venv_of(item.path)
		has_venv := venv != none
		if item.source == 'venv' || has_venv {
			home := venv or { item.path.clone() }
			real := real_or_path(home)
			if real in seen_venv { continue }
			seen_venv[real] = true
		} else {
			real := real_or_path(item.path)
			if real in seen_real { continue }
			seen_real[real] = true
		}
		source := if has_venv && item.source !in ['conda', 'pipenv'] {
			'venv'.to_owned()
		} else {
			item.source.clone()
		}
		name := if source == 'venv' { hatch_names[item.path] or { '' } } else { ''.to_owned() }
		jobs << Probe{ kind: .python, path: item.path.clone(), source: source, root: root.clone(), hatch_project: hatch_project.clone(), hatch_name: name.clone() }
	}
	return par_map(&jobs)
}
