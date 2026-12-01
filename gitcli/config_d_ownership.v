@[has_globals]
module gitcli

import childprocess
import os
import sync

pub struct Repository {
pub:
	root              string
	executable        ?string
	execution_allowed bool
}

pub struct Command {
pub mut:
	program string
	cwd     string
	args    []string
	env     []childprocess.Change
}

pub type GitCommandObserver = fn (u64, bool, &string)

struct Observer {
	name     string
	callback GitCommandObserver @[required]
}

struct GitSettings {
mut:
	mutex         &sync.Mutex = unsafe { nil }
	detected      bool
	detected_path ?string
	default_path  string
	askpass       []childprocess.Change
	observer      ?Observer
	index_seq     u64
	command_id    u64
}

__global settings = &GitSettings{ mutex: sync.new_mutex() }

pub fn set_default_git_executable(path ?string) {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	settings.default_path = path or { '' }
}

pub fn set_askpass_env(env []childprocess.Change) {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	settings.askpass = env
}

pub fn set_git_command_observer(env_name string, callback GitCommandObserver) {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	settings.observer = Observer{ name: env_name, callback: callback }
}

pub fn clear_git_command_observer() {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	settings.observer = none
}

struct CommandSession implements Drop {
	id u64
mut:
	callback ?GitCommandObserver
}

fn start_session(mut cmd Command) CommandSession {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	settings.command_id++
	id := settings.command_id
	if observer := observer_snapshot(settings) {
		cmd.env << env_value(observer.name.clone(), id.str())
		return CommandSession{ id: id, callback: observer.callback }
	}
	return CommandSession{ id: id }
}

fn observer_snapshot(state &GitSettings) ?Observer {
	if observer := state.observer {
		return Observer{ name: observer.name.clone(), callback: observer.callback }
	}
	return none
}

fn (mut session CommandSession) finish(success bool, stderr &string) {
	if cb := session.callback {
		session.callback = none
		cb(session.id, success, stderr)
	}
}

fn (mut session CommandSession) drop() {
	empty := ''
	session.finish(false, &empty)
}

fn detected_git() ?string {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	if !settings.detected {
		settings.detected_path = probe_git()
		settings.detected = true
	}
	return detected_snapshot(settings)
}

fn detected_snapshot(state &GitSettings) ?string {
	if value := state.detected_path {
		return value.clone()
	}
	return none
}

fn probe_git() ?string {
	if explicit := os.getenv_opt('OPENIDEA_GIT') {
		if os.is_file(explicit) {
			return os.abs_path(explicit)
		}
	}
	if path := os.find_abs_path_of_executable('git') {
		return path.clone()
	}
	candidates := $if windows {
		[r'C:\Program Files\Git\cmd\git.exe', r'C:\Program Files (x86)\Git\cmd\git.exe']
	} $else {
		['/opt/homebrew/bin/git', '/usr/local/bin/git', '/usr/bin/git', '/bin/git']
	}
	for path in candidates {
		if os.is_file(path) {
			return path.clone()
		}
	}
	return none
}

pub fn detected_git_executable() ?string {
	return detected_git()
}

fn default_binary() string {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	return settings.default_path.clone()
}

fn git_binary(repo &Repository) !string {
	if path := repo.executable {
		if path != '' {
			return path.clone()
		}
	}
	configured := default_binary()
	if configured != '' {
		return configured.clone()
	}
	return detected_git() or {
		return problem(.unavailable, 'git executable not found; install git and make sure it is on PATH')
	}
}

pub fn git_version(executable ?string) !string {
	exe := executable or { '' }
	chosen := if exe == '' {
		git_binary(&Repository{})!
	} else {
		exe.clone()
	}
	program := os.find_abs_path_of_executable(chosen.clone()) or {
		return problem(.unavailable, 'cannot run ${chosen}: ${err.msg()}')
	}
	cmd := Command{ program: program, args: ['--version'], env: [env_value('LC_ALL', 'C')] }
	stdin := []u8{}
	out := capture_command(cmd, &stdin, never_cancel, max_int, &chosen) or {
		return problem(.unavailable, 'cannot run ${chosen}: ${err.msg()}')
	}
	result := out.stdout_str().trim_space()
	if !out.success() || !result.starts_with('git version') {
		detail := lossy_text(&out.stderr).trim_space()
		suffix := if detail == '' { '' } else { ': ${detail}' }
		return problem(.invalid_input, '${chosen} is not a git executable${suffix}')
	}
	return result
}

const restricted_config = ['core.fsmonitor=false', 'core.hooksPath=', 'diff.autoRefreshIndex=false',
	'hook.post-index-change.enabled=false', 'diff.external=', 'core.attributesFile=',
	'submodule.recurse=false', 'log.showSignature=false']
const verifier_keys = ['gpg.program', 'gpg.openpgp.program', 'gpg.ssh.program', 'gpg.x509.program']

fn no_program() string {
	return os.join_path(os.executable(), 'no-program')
}

pub fn restrict(mut cmd Command) {
	for item in restricted_config {
		cmd.args << ['-c', item.clone()]
	}
	unavailable := no_program()
	for key in verifier_keys {
		cmd.args << ['-c', '${key}=${unavailable}']
	}
	cmd.env << [
		childprocess.Change{ name: 'GIT_EXTERNAL_DIFF' },
		env_value('GIT_NO_LAZY_FETCH', '1'),
	]
}

pub fn command(repo &Repository) !Command {
	binary := if repo.execution_allowed {
		git_binary(repo)!
	} else {
		detected_git() or { return problem(.unavailable, 'git executable not found') }
	}
	mut cmd := Command{ program: binary, cwd: repo.root.clone() }
	if !repo.execution_allowed {
		restrict(mut cmd)
	}
	cmd.args << ['-c', 'core.quotepath=off', '-c', 'color.ui=false']
	if repo.root != '' {
		cmd.args << ['-C', os.abs_path(repo.root.clone())]
	}
	cmd.env << [
		env_value('GIT_TERMINAL_PROMPT', '0'),
		env_value('LC_ALL', 'C'),
		env_value('LANG', 'C'),
		env_value('GIT_PAGER', 'cat'),
		env_value('GIT_EDITOR', 'true'),
		env_value('GIT_SEQUENCE_EDITOR', 'true'),
		childprocess.Change{ name: childprocess.askpass_silent_env },
		childprocess.Change{ name: 'GIT_DIR' },
		childprocess.Change{ name: 'GIT_WORK_TREE' },
		childprocess.Change{ name: 'GIT_INDEX_FILE' },
	]
	cmd.env << askpass_snapshot()
	return cmd
}

fn askpass_snapshot() []childprocess.Change {
	settings.mutex.lock()
	defer { settings.mutex.unlock() }
	return settings.askpass.clone()
}

fn env_value(name string, value string) childprocess.Change {
	return childprocess.Change{ name: name, value: ?string(value) }
}

fn suppress_credential_prompts(mut cmd Command) {
	cmd.env << env_value('GCM_INTERACTIVE', 'never')
	inherited := childprocess.prepared_environment(&cmd.cwd, &cmd.env)
	if childprocess.askpass_port_env in inherited {
		cmd.env << env_value(childprocess.askpass_silent_env, '1')
	} else {
		cmd.args << ['-c', 'credential.interactive=false']
		cmd.env << [
			env_value('GIT_ASKPASS', no_program()),
			env_value('SSH_ASKPASS', no_program()),
			env_value('SSH_ASKPASS_REQUIRE', 'never'),
		]
	}
}

pub struct TempIndex implements Drop {
mut:
	filename string
}

pub fn new_temp_index(git_dir &string) TempIndex {
	settings.mutex.lock()
	settings.index_seq++
	seq := settings.index_seq
	settings.mutex.unlock()
	return TempIndex{ filename: os.join_path(*git_dir, 'openidea-index-${os.getpid()}-${seq}') }
}

pub fn (index &TempIndex) env() []childprocess.Change {
	return [env_value('GIT_INDEX_FILE', index.filename.clone())]
}

pub fn (index &TempIndex) path() string {
	return index.filename.clone()
}

pub fn (mut index TempIndex) drop() {
	if index.filename != '' {
		os.rm(index.filename.clone()) or {}
		os.rm(index.filename + '.lock') or {}
		index.filename = ''
	}
}
