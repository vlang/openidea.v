module gitcli

import childprocess
import encoding.utf8
import time

pub const windows_limit = 32000
pub const unix_limit = 120000
const command_line_slack = 512
const index_write_blocked = 'fatal: Could not write new index file.'

pub fn command_line_limit() int {
	return $if windows { windows_limit } $else { unix_limit }
}

pub fn base_command_line_len(base &[]string) int {
	mut size := command_line_slack
	for arg in base {
		size += arg.len + 3
	}
	return size
}

pub struct PathBatch {
pub:
	start int
	end   int
}

pub fn batch_paths(base_len int, paths &[]string, limit int) []PathBatch {
	mut batches := []PathBatch{}
	mut start := 0
	for start < paths.len {
		mut size := base_len
		mut end := start
		for end < paths.len {
			cost := paths[end].len + 3
			if end > start && (size > limit || cost > limit - size) {
				break
			}
			size = if cost > max_int - size { max_int } else { size + cost }
			end++
		}
		batches << PathBatch{ start: start, end: end }
		start = end
	}
	return batches
}

pub fn run_paths_env(repo &Repository, args &[]string, paths &[]string, stdin &[]u8, env &[]childprocess.Change) !Output {
	mut result := Output{ code: 0 }
	for batch in batch_paths(base_command_line_len(args), paths, command_line_limit()) {
		mut full := args.clone()
		full << paths[batch.start..batch.end].clone()
		result = run_env(repo, &full, stdin, env)!
	}
	return result
}

pub fn run_paths(repo &Repository, args &[]string, paths &[]string) !Output {
	input := []u8{}
	env := []childprocess.Change{}
	return run_paths_env(repo, args, paths, &input, &env)
}

pub fn run(repo &Repository, args &[]string, stdin &[]u8) !Output {
	return check_output(run_raw(repo, args, stdin)!, args)
}

pub fn run_env(repo &Repository, args &[]string, stdin &[]u8, env &[]childprocess.Change) !Output {
	return check_output(run_raw_env(repo, args, stdin, env)!, args)
}

fn check_output(out Output, args &[]string) !Output {
	if !out.success() {
		return failure(args, &out.stderr, &out.stdout, out.code)
	}
	return out
}

pub fn run_raw(repo &Repository, args &[]string, stdin &[]u8) !Output {
	env := []childprocess.Change{}
	return run_raw_env(repo, args, stdin, &env)
}

pub fn run_raw_env(repo &Repository, args &[]string, stdin &[]u8, env &[]childprocess.Change) !Output {
	first := run_raw_env_once(repo, args, stdin, env)!
	if !retryable_index_conflict(args, &first) {
		return first
	}
	mut timer := time.new_stopwatch()
	for timer.elapsed() < 2 * time.second {
		left := 2 * time.second - timer.elapsed()
		if left <= 0 {
			break
		}
		time.sleep(if left < 50 * time.millisecond { left } else { 50 * time.millisecond })
		if timer.elapsed() >= 2 * time.second {
			break
		}
		next := run_raw_env_once(repo, args, stdin, env)!
		if !retryable_index_conflict(args, &next) {
			return next
		}
	}
	return first
}

fn retryable_index_conflict(args &[]string, output &Output) bool {
	if args.len == 0 || output.code != ?int(128) || output.stdout.len != 0 {
		return false
	}
	start := if args[0] == '--literal-pathspecs' { 1 } else { 0 }
	if start == args.len || args[start] !in ['switch', 'add', 'rm', 'reset'] {
		return false
	}
	for option in args[start + 1..] {
		if option == '--' {
			break
		}
		if option in ['-p', '--patch', '-i', '--interactive', '-e', '--edit', '--soft'] {
			return false
		}
	}
	first := lossy_text(&output.stderr).all_before('\n').trim_right('\r')
	prefix := "fatal: Unable to create '"
	suffix := "': File exists."
	if first.starts_with(prefix) && first.ends_with(suffix) && first.len >= prefix.len + suffix.len {
		return is_index_lock_path(&first, prefix.len, suffix.len)
	}
	return first == index_write_blocked && args[start] != 'switch'
		&& (args[start] != 'rm' || '--cached' in args[start + 1..])
}

fn is_index_lock_path(message &string, prefix int, suffix int) bool {
	path := message[prefix..message.len - suffix]
	return path.ends_with('/index.lock') || path.ends_with('\\index.lock')
}

fn run_raw_env_once(repo &Repository, args &[]string, stdin &[]u8, env &[]childprocess.Change) !Output {
	return run_capture(repo, args, stdin, never_cancel, max_int, .interactive, env)
}

pub fn run_cancellable(repo &Repository, args &[]string, cancel Cancellation) !Output {
	return check_output(run_cancellable_raw(repo, args, cancel)!, args)
}

pub fn run_cancellable_raw(repo &Repository, args &[]string, cancel Cancellation) !Output {
	input := []u8{}
	return run_cancellable_raw_stdin(repo, args, &input, cancel)
}

pub fn run_cancellable_stdin(repo &Repository, args &[]string, stdin &[]u8, cancel Cancellation) !Output {
	return check_output(run_cancellable_raw_stdin(repo, args, stdin, cancel)!, args)
}

fn run_cancellable_raw_stdin(repo &Repository, args &[]string, stdin &[]u8, cancel Cancellation) !Output {
	env := []childprocess.Change{}
	return run_capture(repo, args, stdin, cancel, max_int, .interactive, &env)
}

pub fn submodule_guards(repo &Repository) []string {
	return if repo.execution_allowed {
		[]string{}
	} else {
		['--ignore-submodules=dirty', '--submodule=short']
	}
}

pub fn filter_overrides(repo &Repository, cancel Cancellation) ![]string {
	if repo.execution_allowed {
		return []string{}
	}
	args := ['config', '--null', '--list']
	output := run_bounded(repo, &args, cancel, 4 << 20)!
	return filter_overrides_from(&output.stdout)
}

pub fn filter_overrides_from(config &[]u8) ![]string {
	mut overrides := []string{}
	for record in config.bytestr().split('\x00') {
		key := record.all_before('\n')
		required := key.ends_with('.required')
		if !key.starts_with('filter.') || !(key.ends_with('.clean') || key.ends_with('.process') || required) {
			continue
		}
		if key.contains('=') || !utf8.validate_str(key.clone()) {
			return problem(.invalid_input, 'git cannot be told to skip the filter setting `${key}`')
		}
		value := if required { 'false' } else { '' }
		overrides << ['-c', '${key}=${value}']
	}
	return overrides
}

pub fn run_bounded(repo &Repository, args &[]string, cancel Cancellation, max int) !Output {
	env := []childprocess.Change{}
	return run_bounded_env(repo, args, cancel, max, &env)
}

pub fn run_bounded_env(repo &Repository, args &[]string, cancel Cancellation, max int, env &[]childprocess.Change) !Output {
	input := []u8{}
	return check_output(run_capture(repo, args, &input, cancel, max, .interactive, env)!, args)
}

pub fn run_with_saved_credentials(repo &Repository, args &[]string, cancel Cancellation) !Output {
	return check_output(run_with_saved_credentials_raw(repo, args, cancel)!, args)
}

pub fn run_with_saved_credentials_raw(repo &Repository, args &[]string, cancel Cancellation) !Output {
	input := []u8{}
	env := []childprocess.Change{}
	return run_capture(repo, args, &input, cancel, 1 << 20, .saved, &env)
}

enum Credentials {
	interactive
	saved
}

fn run_capture(repo &Repository, args &[]string, stdin &[]u8, cancel Cancellation, max int, credentials Credentials, env &[]childprocess.Change) !Output {
	if cancel() {
		return problem(.cancelled, 'cancelled')
	}
	mut cmd := command(repo)!
	if credentials == .saved {
		suppress_credential_prompts(mut cmd)
	}
	cmd.args << args.clone()
	cmd.env << env.clone()
	refresh := index_refresh_before(repo, args, env)
	mut session := start_session(mut cmd)
	defer { session.drop() }
	program := 'git'
	out := capture_command(cmd, stdin, cancel, max, &program)!
	stderr := lossy_text(&out.stderr)
	session.finish(out.success(), &stderr)
	refresh.after()
	return out
}
