module windowmanager

import os
import strconv
import net.urllib
import encoding.utf8

pub fn wsl_launch(path &string) ?RemoteLaunch {
	mut normalized := path.replace('\\', '/')
	if normalized.starts_with('//?/UNC/') { normalized = '//' + normalized[8..] }
	lower := normalized.to_lower()
	start := if lower.starts_with('//wsl.localhost/') {
		16
	} else if lower.starts_with('//wsl$/') {
		7
	} else {
		return none
	}
	rest := normalized[start..]
	if rest.len == 0 { return none }
	slash := rest.index('/') or { return RemoteLaunch{ target: RemoteTarget{ kind: .wsl, name: rest.clone() }, path: '/' } }
	if slash == 0 { return none }
	return RemoteLaunch{ target: RemoteTarget{ kind: .wsl, name: rest[..slash].clone() }, path: '/' + rest[slash + 1..].trim_right('/') }
}

pub fn saved_remote(path &string) ?RemoteLaunch {
	for scheme in ['ssh', 'wsl', 'devcontainer'] {
		marker := scheme + '://'
		if !path.starts_with(marker) { continue }
		rest := (*path)[marker.len..]
		slash := rest.index('/') or { return none }
		if slash == 0 { return none }
		authority := rest[..slash]
		mut name := authority.clone()
		mut config := ''
		if scheme == 'devcontainer' {
			if at := authority.index(':') {
				name = authority[..at].clone()
				config = authority[at + 1..].clone()
			}
		}
		decoded_name := urllib.path_unescape(name) or { return none }
		decoded_config := urllib.path_unescape(config) or { return none }
		if decoded_name.len == 0 || !utf8.validate_str(decoded_name) || !utf8.validate_str(decoded_config) {
			return none
		}
		return RemoteLaunch{
			target: RemoteTarget{
				kind:   match scheme {
					'ssh' { .ssh }
					'wsl' { .wsl }
					else { .dev_container }
				}
				name:   decoded_name
				config: decoded_config
			}
			path:   rest[slash..].clone()
		}
	}
	return wsl_launch(path)
}

pub fn saved_project_launch(path &string) ?Launch {
	if remote := saved_remote(path) { return Launch{ remote: remote } }
	if os.is_dir(*path) { return Launch{ project: path.clone() } }
	return none
}

pub fn same_saved_project(a &string, b &string) bool {
	if *a == *b { return true }
	left := saved_remote(a) or { return false }
	right := saved_remote(b) or { return false }
	return left.target == right.target && left.path.trim_right('/') == right.path.trim_right('/')
}

pub fn remote_location(remote &RemoteLaunch) string {
	scheme := match remote.target.kind {
		.ssh { 'ssh' }
		.wsl { 'wsl' }
		.dev_container { 'devcontainer' }
	}
	name := uri_component(remote.target.name)
	config := if remote.target.kind == .dev_container && remote.target.config != '' {
		':' + uri_component(remote.target.config)
	} else {
		''
	}
	path := if remote.path.starts_with('/') { remote.path.clone() } else { '/' + remote.path }
	return '${scheme}://${name}${config}${path}'
}

fn uri_component(value &string) string {
	mut result := ''
	for b in value.bytes() {
		if (b >= `a` && b <= `z`) || (b >= `A` && b <= `Z`) || (b >= `0` && b <= `9`) || b in [
			`-`,
			`_`,
			`.`,
			`!`,
			`~`,
			`*`,
			`'`,
			`(`,
			`)`,
		] {
			result += b.ascii_str()
		} else {
			result += '%${b:02X}'
		}
	}
	return result
}

pub fn auxiliary(label &string) ?Auxiliary {
	for kind in all_aux_kinds {
		start := kind.name() + '-'
		if !label.starts_with(start) { continue }
		rest := (*label)[start.len..]
		mut parent := rest.clone()
		if kind.multiple() {
			at := rest.last_index('-') or { continue }
			number := rest[at + 1..]
			if number.len == 0 { continue }
			_ = strconv.parse_uint(number, 10, 64) or { continue }
			parent = rest[..at].clone()
		}
		if parent.len > 0 { return Auxiliary{ kind: kind, parent: parent } }
	}
	return none
}

pub fn auxiliary_parent(label &string) ?string {
	if aux := auxiliary(label) { return aux.parent.clone() }
	return none
}

pub fn settings_label(parent &string) string { return 'settings-${*parent}' }

pub fn menu_destination(label &string, action &string) MenuDestination {
	aux := auxiliary(label) or { return MenuDestination{ kind: .own } }
	if *action in parent_actions {
		return MenuDestination{ kind: .parent, label: aux.parent.clone(), raise: false }
	}
	if aux.kind.runs_menu_in_parent() {
		return MenuDestination{ kind: .parent, label: aux.parent.clone(), raise: true }
	}
	if *action == 'editor.closeTab' { return MenuDestination{ kind: .close } }
	return MenuDestination{ kind: .own }
}

pub fn keeps_window_state(label &string) bool {
	if auxiliary_parent(label) != none { return false }
	for kind in all_aux_kinds { if kind.name() == *label { return false } }
	return true
}

pub fn state_key(label &string) string {
	if aux := auxiliary(label) { return aux.kind.name() }
	return label.clone()
}

struct OrderKey implements IClone {
	group  int
	number u64
	text   string
}

fn order_key(label &string) OrderKey {
	if *label == main_label { return OrderKey{ group: 0 } }
	if label.starts_with(prefix) {
		if n := strconv.parse_uint((*label)[prefix.len..], 10, 64) {
			return OrderKey{ group: 1, number: n }
		}
	}
	return OrderKey{ group: 2, text: label.clone() }
}

fn label_before(left &string, right &string) bool {
	a := order_key(left)
	b := order_key(right)
	if a.group != b.group { return a.group < b.group }
	if a.number != b.number { return a.number < b.number }
	return a.text < b.text
}

pub fn sorted_labels(labels &[]string) []string {
	mut result := labels.clone()
	// Stable insertion sorting preserves order among equivalent numeric labels.
	for i in 1 .. result.len {
		mut j := i
		for j > 0 && label_before(result[j], result[j - 1]) {
			previous := result[j - 1].clone()
			result[j - 1] = result[j].clone()
			result[j] = previous
			j--
		}
	}
	return result
}

pub fn next_label(existing &[]string) string {
	mut n := u64(1)
	for {
		label := '${prefix}${n}'
		if label !in *existing { return label }
		n++
	}
	return ''
}

pub fn cycle_target(sorted &[]string, current &string, forward bool) ?string {
	if sorted.len < 2 { return none }
	mut i := sorted.index(*current)
	if i < 0 { i = 0 }
	n := sorted.len
	j := if forward { (i + 1) % n } else { (i + n - 1) % n }
	return (*sorted)[j].clone()
}

pub fn holds_of_remote(remote &RemoteLaunch) Holds {
	if remote.target.kind == .wsl {
		return Holds{ kind: .wsl, distro: remote.target.name.clone(), root: remote.path.clone() }
	}
	return Holds{ kind: .other }
}

pub fn (h &Holds) is_wsl_folder(remote &RemoteLaunch) bool {
	return h.kind == .wsl && remote.target.kind == .wsl && h.distro.to_lower() == remote.target.name.to_lower() && h.root.trim_right('/') == remote.path.trim_right('/')
}

pub fn pending_holds(launch &Launch) Holds {
	if root := launch.project { return Holds{ kind: .project, root: root.clone() } }
	if remote := launch.remote { return holds_of_remote(remote) }
	if launch.files.len > 0 || launch.diff != none { return Holds{ kind: .light_edit } }
	return Holds{}
}

fn under_path(path &string, root &string) bool {
	if *path == *root { return true }
	separator := if root.contains('\\') { '\\' } else { '/' }
	normalized := root.trim_right('/\\') + separator
	return path.starts_with(normalized)
}

fn path_depth(path &string) int { return path.replace('\\', '/').split('/').filter(it.len > 0).len }

pub fn plan_open(paths []PathEntry, windows &[]WindowHolds) []OpenStep {
	mut available := []string{}
	mut roots := []ProjectTarget{}
	for i in 0 .. windows.len {
		window := &(*windows)[i]
		if window.holds.kind == .nothing { available << window.label.clone() }
		if window.holds.kind == .project {
			roots << ProjectTarget{ kind: .window, root: window.holds.root.clone(), label: window.label.clone() }
		}
	}
	mut free_index := 0
	mut dirs := []string{}
	mut files := []string{}
	for i in 0 .. paths.len {
		if paths[i].is_dir {
			if paths[i].path !in dirs { dirs << paths[i].path.clone() }
		} else if paths[i].path !in files {
			files << paths[i].path.clone()
		}
	}
	mut steps := []OpenStep{}
	for i in 0 .. dirs.len {
		dir := dirs[i].clone()
		if remote := wsl_launch(dir) {
			mut existing := -1
			for j in 0 .. windows.len {
				if (*windows)[j].holds.is_wsl_folder(remote) {
					existing = j
					break
				}
			}
			if existing >= 0 {
				steps << OpenStep{ kind: .focus, label: (*windows)[existing].label.clone() }
			} else if free_index < available.len {
				steps << OpenStep{ kind: .launch, label: available[free_index].clone(), launch: Launch{ remote: remote.clone() } }
				free_index++
			} else {
				steps << OpenStep{ kind: .new_remote, remote: remote.clone() }
			}
			continue
		}
		mut existing := -1
		for j in 0 .. windows.len {
			if (*windows)[j].holds.kind == .project && (*windows)[j].holds.root == dir {
				existing = j
				break
			}
		}
		if existing >= 0 {
			steps << OpenStep{ kind: .focus, label: (*windows)[existing].label.clone() }
			continue
		}
		roots << ProjectTarget{ kind: .step, root: dir.clone(), step: steps.len }
		if free_index < available.len {
			steps << OpenStep{ kind: .launch, label: available[free_index].clone(), launch: path_launch_of(dir.clone(), []string{}) }
			free_index++
		} else {
			steps << OpenStep{ kind: .new_window, project: dir.clone() }
		}
	}
	mut in_windows := []OpenStep{}
	mut loose := []string{}
	for i in 0 .. files.len {
		file := files[i].clone()
		mut deepest := -1
		mut depth := -1
		for j in 0 .. roots.len {
			if under_path(file, roots[j].root) && path_depth(roots[j].root) >= depth {
				deepest = j
				depth = path_depth(roots[j].root)
			}
		}
		if deepest < 0 {
			loose << file.clone()
			continue
		}
		target := roots[deepest].clone()
		if target.kind == .step {
			if steps[target.step].kind == .launch {
				steps[target.step].launch.files << file.clone()
			} else {
				steps[target.step].files << file.clone()
			}
		} else {
			append_window_file(mut in_windows, target.label, file)
		}
	}
	mut preferred := -1
	if windows.len > 0 && (*windows)[0].holds.kind in [.project, .light_edit] { preferred = 0 }
	if preferred < 0 {
		for j in 0 .. windows.len {
			if (*windows)[j].holds.kind == .light_edit {
				preferred = j
				break
			}
		}
	}
	if preferred >= 0 && loose.len > 0 {
		for i in 0 .. loose.len {
			append_window_file(mut in_windows, (*windows)[preferred].label, loose[i])
		}
		loose = []string{}
	}
	for i in 0 .. in_windows.len { steps << in_windows[i].clone() }
	if loose.len > 0 {
		if free_index < available.len {
			steps << OpenStep{ kind: .launch, label: available[free_index].clone(), launch: path_launch_of(none, loose.clone()) }
		} else {
			steps << OpenStep{ kind: .new_window, files: loose.clone() }
		}
	}
	return steps.clone()
}

fn append_window_file(mut windows []OpenStep, label &string, file &string) {
	for i in 0 .. windows.len {
		if windows[i].label == *label {
			windows[i].files << file.clone()
			return
		}
	}
	windows << OpenStep{ kind: .files, label: label.clone(), files: [file.clone()] }
}

pub fn path_launch_of(project ?string, files []string) Launch {
	return Launch{ project: project, files: files }
}

pub fn plan_open_files(caller &string, files []string, windows &[]WindowHolds) ([]OpenStep, []string) {
	mut eligible := []WindowHolds{}
	for i in 0 .. windows.len {
		if (*windows)[i].label == *caller || (*windows)[i].holds.kind != .nothing {
			eligible << (*windows)[i].clone()
		}
	}
	mut paths := []PathEntry{}
	for i in 0 .. files.len { paths << PathEntry{ path: files[i].clone() } }
	planned := plan_open(paths, eligible)
	mut steps := []OpenStep{}
	mut here := []string{}
	for i in 0 .. planned.len {
		step := &planned[i]
		if step.label == *caller && step.kind == .files {
			here << step.files.clone()
		} else if step.label == *caller && step.kind == .launch {
			here << step.launch.files.clone()
		} else {
			steps << step.clone()
		}
	}
	return steps, here
}

pub fn plan_cli_launch(launch Launch, windows &[]WindowHolds) []OpenStep {
	if project := launch.project_path() {
		mut steps := plan_open([PathEntry{ path: project.clone(), is_dir: true }], windows)
		for i in 0 .. steps.len {
			if steps[i].kind == .focus && launch.files.len > 0 {
				steps[i].kind = .files
				steps[i].files = launch.files.clone()
			} else if steps[i].kind == .launch {
				steps[i].launch.files << launch.files.clone()
			} else if steps[i].kind == .new_window {
				steps[i].files = launch.files.clone()
			}
		}
		return steps
	}
	if remote := launch.remote_launch() {
		for i in 0 .. windows.len {
			if (*windows)[i].holds.is_wsl_folder(remote) {
				return [OpenStep{ kind: .focus, label: (*windows)[i].label.clone() }]
			}
		}
		for i in 0 .. windows.len {
			if (*windows)[i].holds.kind == .nothing {
				return [OpenStep{ kind: .launch, label: (*windows)[i].label.clone(), launch: Launch{ remote: remote.clone() } }]
			}
		}
		return [OpenStep{ kind: .new_remote, remote: remote.clone() }]
	}
	mut paths := []PathEntry{}
	for i in 0 .. launch.files.len { paths << PathEntry{ path: launch.files[i].clone() } }
	return plan_open(paths, windows)
}

pub fn path_launch(path string) Launch {
	is_dir := os.is_dir(path)
	return launch_for(path, is_dir)
}

pub fn launch_for(path string, is_dir bool) Launch {
	if !is_dir { return Launch{ files: [path] } }
	if remote := wsl_launch(path) { return Launch{ remote: remote } }
	return Launch{ project: path }
}

pub fn menu_settings_launch(target_label &string, has_pending_launch bool, separate_window bool, action &string, arg ?string) ?MenuSettingsLaunch {
	if has_pending_launch || !separate_window { return none }
	parent := auxiliary_parent(target_label) or { target_label.clone() }
	if *action == 'file.settings' { return MenuSettingsLaunch{ parent: parent, page: arg } }
	if *action == 'file.newProjectsSettings' {
		return MenuSettingsLaunch{ parent: parent, page: arg or { 'languages.java' }, new_projects: true }
	}
	return none
}
