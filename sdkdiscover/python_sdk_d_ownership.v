module sdkdiscover

import os

pub fn python_interpreter_sdk(path_borrow &string, root_borrow &string) ?Sdk {
	path := path_borrow.clone()
	root := root_borrow.clone()

	python := if os.is_dir(path) && os.is_file(join(path, 'pyvenv.cfg'.to_owned())) {
		join(join(path, bin_dir()), exe('python'.to_owned()))
	} else {
		path.clone()
	}
	if !os.is_file(python) || !usable(python) { return none }
	version := query(python, ['-I', '-c', "import sys; print('.'.join(map(str, sys.version_info[:3])))"], version_timeout) or { return none }
	parts := version.split('.')
	if parts.len != 3 { return none }
	for part in parts { if !digits(part) { return none } }
	mut source := 'system'.to_owned()
	if home := venv_of(python) {
		source = 'venv'
		if root != '' {
			if selected := pipenv_env_python(root) {
				if selected_home := venv_of(selected) {
					if actual := canonical(selected_home) {
						if target := canonical(home) {
							if actual == target { source = 'pipenv' }
						}
					}
				}
			}
		}
	}
	return python_sdk_with_version(python, source, root, version, none)
}

pub fn python_sdk(path_borrow &string, source_borrow &string, root_borrow &string) ?Sdk {
	path := path_borrow.clone()
	source := source_borrow.clone()
	root := root_borrow.clone()

	version := python_version(path) or { return none }
	return python_sdk_with_version(path, source, root, version, none)
}

pub fn hatch_sdk(path_borrow &string, project_borrow &string, name_borrow &string) ?Sdk {
	path := path_borrow.clone()
	project := project_borrow.clone()
	name := name_borrow.clone()

	mut owner := filename(project)
	if home := venv_of(path) {
		if h := hatch_env(home) { owner = h.project.clone() }
	}
	version := python_version(path) or { return none }
	return python_sdk_with_version(path, 'venv'.to_owned(), project, version, HatchEnv{ project: owner, name: name.clone() })
}

pub fn python_version(path_borrow &string) ?string {
	path := path_borrow.clone()

	if text := query(path, ['--version'], version_timeout) {
		if text.starts_with('Python ') { return text[7..].clone() }
	}
	return pyvenv_version(path)
}

pub fn python_sdk_with_version(path_borrow &string, source_borrow &string, root_borrow &string, version_borrow &string, selected_hatch ?HatchEnv) Sdk {
	path := path_borrow.clone()
	source := source_borrow.clone()
	root := root_borrow.clone()
	version := version_borrow.clone()

	parts := version.split('.')
	short := parts[..min(parts.len, 2)].join('.'.to_owned())
	venv := venv_of(path)
	has_venv := venv != none
	venv_home := venv or { '' }
	mut pipenv := ''.to_owned()
	if source == 'pipenv' && root != '' {
		pipenv = pipfile_dir(root) or { '' }
	} else if source == 'venv' && selected_hatch == none {
		if has_venv { pipenv = pipenv_project(venv_home) or { '' } }
	}
	mut origin := if pipenv != '' { 'pipenv'.to_owned() } else { source.clone() }
	mut hatch := []HatchEnv{}
	if h := selected_hatch { hatch << h.clone() }
	if hatch.len == 0 && origin == 'venv' {
		if has_venv {
			if h := hatch_env(venv_home) { hatch << h }
		}
	}
	if hatch.len > 0 { origin = 'hatch' }
	mut label := 'Python ${short}'
	if origin == 'hatch' {
		if hatch.len == 0 {
			label += ' (Hatch)'
		} else if hatch[0].name != default_hatch_env {
			label += ' (Hatch: ${hatch[0].project}:${hatch[0].name})'
		} else {
			label += ' (Hatch: ${hatch[0].project})'
		}
	} else if origin == 'pipenv' {
		label += ' (Pipenv: ${filename(pipenv)})'
	} else if has_venv {
		home := venv_home.clone()
		dir := filename(home)
		owner_dir := parent(home) or { '' }
		owner := filename(owner_dir)
		if (dir.starts_with('.') || dir in ['venv', 'env']) && owner != '' && root != '' && starts_path(home, root) {
			label += ' (${owner})'
		} else {
			label += ' (${dir})'
		}
	} else {
		match origin {
			'conda' {
				name := conda_env_name(path) or { '' }
				label += ' (conda: ${name})'
			}
			'pixi' {
				name := pixi_env_name(path) or { '' }
				label += ' (pixi: ${name})'
			}
			'pyenv' { label += ' (pyenv)' }
			'uv', 'mise', 'asdf' { label += ' (${origin})' }
			else {}
		}
	}
	mut home := if has_venv { ?string(venv_home.clone()) } else { ?string(none) }
	if home == none && origin == 'pixi' { home = pixi_env_home(path) }
	if home == none && origin == 'conda' { home = conda_env_home(path) }
	if home == none { home = grandparent(path) }
	return Sdk{ path: path.clone(), name: label, version: version.clone(), source: origin, home: home }
}
