module sdkdiscover

import childprocess
import os

const system_dirs = ['/opt/homebrew/bin', '/usr/local/go/bin', '/usr/local/bin', '/usr/bin', '/bin']
const user_dirs = ['.cargo/bin', '.local/bin', 'go/bin', '.dotnet/tools', '.bun/bin', '.deno/bin',
	'.npm-global/bin', '.volta/bin', '.local/share/fnm/aliases/default/bin',
	'Library/Application Support/fnm/aliases/default/bin', '.fnm/aliases/default/bin',
	'.local/share/pnpm/bin', '.local/share/pnpm', 'Library/pnpm/bin', 'Library/pnpm']

// Concrete import adapter for tool_path's shared search path. Host and login
// environment access is delegated to the already translated childprocess module.
fn manager_directories() []Candidate {
	mut vars := host_env()
	if shell := childprocess.login_env() {
		for variable in shell {
			if variable.name !in vars { vars[variable.name.clone()] = variable.value.clone() }
		}
	}
	home := home_dir() or { '' }
	mut mise := nonempty(&vars, 'MISE_DATA_DIR'.to_owned()) or { '' }
	if mise == '' {
		if xdg := nonempty(&vars, 'XDG_DATA_HOME'.to_owned()) {
			mise = join(xdg, 'mise'.to_owned())
		}
	}
	if mise == '' && current() == .windows {
		if local := nonempty(&vars, 'LOCALAPPDATA'.to_owned()) {
			mise = join(local, 'mise'.to_owned())
		}
	}
	if mise == '' && home != '' { mise = join(home, '.local/share/mise'.to_owned()) }
	mut asdf := nonempty(&vars, 'ASDF_DATA_DIR'.to_owned()) or { '' }
	if asdf == '' && home != '' { asdf = join(home, '.asdf'.to_owned()) }
	mut out := []Candidate{}
	if mise != '' && os.is_dir(mise) { out << Candidate{ path: mise.clone(), source: 'mise' } }
	if asdf != '' && os.is_dir(asdf) { out << Candidate{ path: asdf.clone(), source: 'asdf' } }
	return out
}

fn search_path_in(root &string) string {
	key := 'PATH'
	process_path := if *root == '' {
		childprocess.host_var_os(&key) or { '' }
	} else {
		childprocess.host_var_os_in(root, &key) or { '' }
	}
	mut dirs := split_path(process_path)
	if shell := childprocess.login_env() {
		for variable in shell {
			if variable.name == 'PATH' {
				dirs << split_path(variable.value)
				break
			}
		}
	}
	if user := childprocess.user_path() { dirs << split_path(user) }
	if home := home_dir() {
		for dir in user_dirs { dirs << join(home, dir) }
		dirs << nvm_bins(join(home, '.nvm/versions/node'.to_owned()))
		dirs << join(home, '.pyenv/shims'.to_owned())
	}
	for manager in manager_directories() { dirs << join(manager.path, 'shims'.to_owned()) }
	for dir in system_dirs { dirs << dir.clone() }
	sep := if current() == .windows { ';' } else { ':' }
	mut seen := map[string]bool{}
	mut out := []string{}
	for dir in dirs {
		if !os.is_abs_path(dir) || dir.contains(sep) || dir in seen { continue }
		seen[dir.clone()] = true
		out << dir.clone()
	}
	return out.join(sep)
}

fn nvm_bins(dir &string) []string {
	mut names := os.ls(*dir) or { return []string{} }
	names.sort()
	names.reverse_in_place()
	mut ordered := []Sdk{}
	for name in names {
		ordered << Sdk{ path: join(join(dir, name), 'bin'.to_owned()), version: name.clone() }
	}
	newest_first(mut ordered)
	mut out := []string{}
	for item in ordered { out << item.path.clone() }
	return out
}
