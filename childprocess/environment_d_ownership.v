@[has_globals]
module childprocess

import encoding.utf8
import os
import sync

pub const askpass_port_env = 'OPENIDEA_ASKPASS_PORT'
pub const askpass_silent_env = 'OPENIDEA_ASKPASS_SILENT'
pub const create_no_window = u32(0x08000000)
const appimage_launch_vars = ['APPDIR', 'APPIMAGE', 'ARGV0', 'OWD']

pub struct Variable implements IClone {
pub:
	name  string
	value string
}

pub struct Change implements IClone {
pub:
	name  string
	value ?string
}

pub fn (v &Variable) clone() Variable {
	return Variable{ name: v.name.clone(), value: v.value.clone() }
}

pub fn (change &Change) clone() Change {
	return Change{ name: change.name.clone(), value: copy_value(change) }
}

fn copy_value(change &Change) ?string {
	if value := change.value {
		return value.clone()
	}
	return none
}

struct Environment {
mut:
	mutex     &sync.Mutex = unsafe { nil }
	shell     []Variable
	has_shell bool
	overlay   []Change
	proxy     []Change
	projects  map[string][]Change
}

__global environment = &Environment{ mutex: sync.new_mutex() }

pub fn set_shell_env(vars []Variable) {
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	state.shell = vars
	state.has_shell = true
}

pub fn login_env() ?[]Variable {
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	if state.has_shell {
		return state.shell.clone()
	}
	return none
}

pub fn set_env_overlay(changes []Change) {
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	state.overlay = changes
}

pub fn env_overlay() []Change {
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	return state.overlay.clone()
}

// Proxy settings and direnv publish the variable changes they have resolved.
pub fn set_proxy_env(changes []Change) {
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	state.proxy = changes
}

pub fn set_project_env(root &string, changes []Change) {
	key := project_path(root)
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	if changes.len == 0 {
		state.projects.delete(key)
	} else {
		state.projects[key] = changes
	}
}

fn project_path(path &string) string {
	normalized := os.norm_path(*path)
	return $if windows {
		normalized.replace('\\', '/').to_lower_ascii().trim_right('/')
	} $else {
		normalized.trim_right('/')
	}
}

fn project_changes(state &Environment, dir ?string) []Change {
	path := dir or { return []Change{} }
	normalized := project_path(&path)
	mut best := ''
	mut depth := -1
	for root, _ in state.projects {
		if root.len > depth && (normalized == root || normalized.starts_with(root + '/')) {
			best = root.clone()
			depth = root.len
		}
	}
	if depth == -1 {
		return []Change{}
	}
	return state.projects[best].clone()
}

fn native_variables() []Variable {
	mut vars := []Variable{}
	for name, value in os.environ() {
		vars << Variable{ name: name.clone(), value: value.clone() }
	}
	return vars
}

fn name_key(name &string) string {
	return $if windows { name.to_upper_ascii() } $else { name.clone() }
}

fn variables_map(vars &[]Variable) map[string]string {
	mut values := map[string]string{}
	for variable in vars {
		values[name_key(&variable.name)] = variable.value.clone()
	}
	return values
}

fn apply_changes(vars []Variable, changes &[]Change) []Variable {
	mut updated := vars
	update_variables(mut updated, changes)
	return updated
}

fn update_variables(mut updated []Variable, changes &[]Change) {
	for change in changes {
		at := variable_index(&updated, &change.name)
		if value := change.value {
			entry := Variable{ name: change.name.clone(), value: value.clone() }
			if at < 0 {
				updated << entry
			} else {
				updated[at] = entry
			}
		} else if at >= 0 {
			updated.delete(at)
		}
	}
}

fn variable_index(vars &[]Variable, name &string) int {
	key := name_key(name)
	for i, variable in vars {
		if name_key(&variable.name) == key {
			return i
		}
	}
	return -1
}

fn change_names(changes &[]Change) map[string]bool {
	mut names := map[string]bool{}
	for change in changes {
		names[name_key(&change.name)] = true
	}
	return names
}

fn join_changes(early []Change, late &[]Change) []Change {
	replaced := change_names(late)
	mut combined := []Change{cap: early.len + late.len}
	for change in early {
		if name_key(&change.name) !in replaced {
			combined << change.clone()
		}
	}
	for change in late {
		combined << change.clone()
	}
	return combined
}

fn child_env_changes(dir ?string) []Change {
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	project := project_changes(state, dir)
	shell_overlay := join_changes(appimage_fixes(), &state.overlay)
	with_proxy := join_changes(shell_overlay, &state.proxy)
	return join_changes(with_proxy, &project)
}

pub fn host_env_fixes() []Change {
	return child_env_changes(none)
}

pub fn host_env_fixes_in(dir &string) []Change {
	return child_env_changes(dir.clone())
}

pub fn host_vars() []Variable {
	fixes := host_env_fixes()
	return apply_changes(native_variables(), &fixes)
}

pub fn host_vars_in(dir &string) []Variable {
	fixes := host_env_fixes_in(dir)
	return apply_changes(native_variables(), &fixes)
}

pub fn shell_env() []Variable {
	return shell_env_for(none)
}

pub fn shell_env_in(dir &string) []Variable {
	return shell_env_for(dir.clone())
}

fn shell_env_for(dir ?string) []Variable {
	mut state := environment
	state.mutex.lock()
	defer { state.mutex.unlock() }
	project := project_changes(state, dir)
	native := native_variables()
	known := variables_map(&native)
	overlay := change_names(&state.overlay)
	project_names := change_names(&project)
	mut lacking := []Variable{}
	for variable in state.shell {
		key := name_key(&variable.name)
		if key !in known && key !in overlay && key !in project_names {
			lacking << variable.clone()
		}
	}
	return lacking
}

pub fn host_var_os(key &string) ?string {
	return host_var_os_for(none, key)
}

pub fn host_var_os_in(dir &string, key &string) ?string {
	return host_var_os_for(dir.clone(), key)
}

fn host_var_os_for(dir ?string, key &string) ?string {
	cwd := dir or { '' }
	fixes := if cwd == '' { host_env_fixes() } else { host_env_fixes_in(&cwd) }
	name := name_key(key)
	for change in fixes {
		if name_key(&change.name) == name {
			return copy_value(&change)
		}
	}
	vars := native_variables()
	at := variable_index(&vars, key)
	if at >= 0 {
		return vars[at].value.clone()
	}
	login := if cwd == '' { shell_env() } else { shell_env_in(&cwd) }
	shell_at := variable_index(&login, key)
	if shell_at >= 0 {
		return login[shell_at].value.clone()
	}
	return none
}

// Existing command assignments take precedence over inherited values. Pass removals
// and further call-site changes in explicit before starting the command.
pub fn host_env(mut cmd os.Process, explicit &[]Change) {
	if cmd.status != .not_started {
		return
	}
	dir := cmd.work_folder.clone()
	mut assigned := []Change{}
	for entry in cmd.env {
		if !entry.contains('=') {
			continue
		}
		assigned << Change{ name: entry.all_before('='), value: ?string(entry.all_after('=')) }
	}
	changes := join_changes(assigned, explicit)
	cmd.set_environment(prepared_environment(&dir, &changes))
}

pub fn prepared_environment(dir &string, explicit &[]Change) map[string]string {
	fixes := if *dir == '' { host_env_fixes() } else { host_env_fixes_in(dir) }
	login := if *dir == '' { shell_env() } else { shell_env_in(dir) }
	mut result := native_variables()
	update_variables(mut result, &fixes)
	login_changes := login.map(Change{ name: it.name.clone(), value: ?string(it.value.clone()) })
	update_variables(mut result, &login_changes)
	update_variables(mut result, explicit)
	return variables_map(&result)
}

pub fn prepare(mut cmd os.Process, explicit &[]Change) {
	$if windows {
		cmd.create_no_window = true
	}
	host_env(mut cmd, explicit)
	$if windows {
		compact_batch_path(mut cmd)
	}
}

fn appimage_fixes() []Change {
	$if linux {
		vars := native_variables()
		return appimage_env_fixes(&vars)
	}
	return []Change{}
}

fn appimage_env_fixes(vars &[]Variable) []Change {
	values := variables_map(vars)
	dir := (values['APPDIR'] or { '' }).trim_right('/')
	if dir == '' || !utf8.validate_str(dir.clone()) {
		return []Change{}
	}
	mut fixes := []Change{}
	for variable in vars {
		if !utf8.validate_str(variable.name.clone()) || !utf8.validate_str(variable.value.clone()) {
			continue
		}
		if variable.name in appimage_launch_vars || (variable.name == 'GTK_THEME' && variable.value == '') {
			fixes << Change{ name: variable.name.clone() }
			continue
		}
		mut keep := []string{}
		mut removed := false
		for entry in variable.value.split(':') {
			if entry == dir || entry.starts_with(dir + '/') || entry.starts_with('/tmp/.mount_') {
				removed = true
			} else if entry != '' {
				keep << entry.clone()
			}
		}
		if removed {
			val := values[variable.name + '_ORIG'] or { keep.join(':') }
			fixes << Change{
				name:  variable.name.clone()
				value: if val == '' { ?string(none) } else { ?string(val.clone()) }
			}
		}
	}
	return fixes
}
