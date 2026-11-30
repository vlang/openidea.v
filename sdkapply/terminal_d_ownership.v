module sdkapply

import os

fn sh_quote(text string) string { return "'" + text.replace("'", "'\\''") + "'" }

pub fn terminal_activation(root string, s &Settings, shell string) ?string {
	if !s.flag('languages.python.activateVirtualenv', true) { return none }
	python := python_interpreter(root, s) or { return none }
	name := file_stem(base_name(shell.replace('\\', '/'))).to_lower()
	venv := venv_of(python) or {
		return conda_activation(python, name, os.getenv_opt('CONDA_EXE'), which('conda'))
	}
	if current := os.getenv_opt('VIRTUAL_ENV') {
		if current == venv { return none }
	}
	target := match name {
		'fish' { 'activate.fish' }
		'csh', 'tcsh' { 'activate.csh' }
		'nu' { 'activate.nu' }
		'pwsh', 'powershell' { 'Activate.ps1' }
		'cmd' { 'activate.bat' }
		'sh', 'bash', 'zsh', 'dash', 'ksh', 'mksh', 'ash' { 'activate' }
		else { return none }
	}
	file := join(join(venv, bin_dir()), target)
	if !os.is_file(file) { return none }
	return match name {
		'nu' { 'overlay use ' + sh_quote(file) }
		'pwsh', 'powershell' { "& '" + file.replace("'", "''") + "'" }
		'cmd' { '"' + file + '"' }
		else { 'source ' + sh_quote(file) }
	}
}

pub fn conda_env_prefix(python string) ?string {
	bin := parent_dir(python)
	env := if base_name(bin.clone()) in ['bin', 'Scripts'] { parent_dir(bin) } else { bin.clone() }
	if os.is_dir(join(env.clone(), 'conda-meta')) { return env }
	return none
}

fn conda_activation(python string, name string, conda_exe ?string, on_path ?string) ?string {
	env := conda_env_prefix(python) or { return none }
	if current := os.getenv_opt('CONDA_PREFIX') {
		if current == env { return none }
	}
	mut candidates := [env.clone()]
	parent := parent_dir(env.clone())
	if base_name(parent.clone()) == 'envs' { candidates << parent_dir(parent) }
	if executable := conda_exe { candidates << parent_dir(parent_dir(executable)) }
	if executable := on_path { candidates << parent_dir(parent_dir(executable)) }
	mut bases := []string{}
	for candidate in candidates {
		if os.is_dir(join(candidate.clone(), 'condabin')) {
			bases << candidate.clone()
			break
		}
	}
	if bases.len == 0 { return none }
	base := bases[0].clone()
	conda := join(base.clone(), bin_dir() + '/' + exe('conda'))
	match name {
		'cmd' {
			bat := join(base, 'condabin/conda.bat')
			if os.is_file(bat) { return 'call "${bat}" activate "${env}"' }
		}
		'pwsh', 'powershell' {
			hook := join(base, 'shell/condabin/conda-hook.ps1')
			if os.is_file(hook) {
				return "& '" + hook.replace("'", "''") + "'; conda activate '" + env.replace("'", "''") + "'"
			}
		}
		'bash', 'zsh', 'sh', 'dash', 'ksh', 'mksh', 'ash' {
			hook := if name in ['bash', 'zsh'] { name.clone() } else { 'posix' }
			if os.is_file(conda) {
				return 'eval "\$(' + sh_quote(conda) + ' shell.' + hook + ' hook)" && conda activate ' + sh_quote(env)
			}
		}
		'fish' {
			if os.is_file(conda) {
				return sh_quote(conda) + ' shell.fish hook | source; and conda activate ' + sh_quote(env)
			}
		}
		else {}
	}
	return none
}
