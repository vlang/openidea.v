module gitcli

import childprocess
import os
import rand
import time

const capture_test_size = 6000000

struct EventForTest {
	id   u64
	ok   bool
	text string
}

fn test_command_ids_reach_children_and_completion_is_once_per_session() {
	events := chan EventForTest{cap: 4}
	set_git_command_observer('OPENIDEA_TEST_COMMAND_ID', fn [events] (id u64, ok bool, stderr &string) {
		events <- EventForTest{ id: id, ok: ok, text: stderr.clone() }
	})
	defer { clear_git_command_observer() }
	mut a := Command{ program: 'git' }
	mut b := Command{ program: 'git' }
	mut first := start_session(mut a)
	mut second := start_session(mut b)
	assert first.id != second.id
	assert a.env == [env_value('OPENIDEA_TEST_COMMAND_ID', first.id.str())]
	assert b.env == [env_value('OPENIDEA_TEST_COMMAND_ID', second.id.str())]
	second.drop()
	done := 'done'
	first.finish(true, &done)
	first.drop()
	assert <-events == EventForTest{ id: second.id }
	assert <-events == EventForTest{ id: first.id, ok: true, text: 'done' }
	assert events.len == 0
}

fn test_restrict_names_a_verifier_git_opens_directly_and_cannot_find() {
	mut cmd := Command{ program: 'git' }
	restrict(mut cmd)
	mut checked := 0
	for arg in cmd.args {
		if arg.contains('.program=') {
			program := arg.all_after('.program=')
			assert os.is_abs_path(program)
			assert !os.exists(program)
			checked++
		}
	}
	assert checked == 4
	assert 'core.fsmonitor=false' in cmd.args
	assert cmd.env.any(it.name == 'GIT_NO_LAZY_FETCH' && it.value == ?string('1'))
	assert cmd.env.any(it.name == 'GIT_EXTERNAL_DIFF' && it.value == none)
}

fn numbered_paths(count int, length int) []string {
	mut out := []string{cap: count}
	for index in 0 .. count {
		name := 'src/file-${index}.rs'
		repeated := name.repeat(length / name.len + 1)
		out << repeated[..length]
	}
	return out
}

fn len_of(base int, paths &[]string, batch PathBatch) int {
	mut length := base
	for index in batch.start .. batch.end {
		length += paths[index].len + 3
	}
	return length
}

fn test_empty_input_yields_no_batches() {
	paths := []string{}
	assert batch_paths(10, &paths, 100).len == 0
}

fn test_every_path_is_batched_exactly_once_and_in_order() {
	paths := numbered_paths(100, 12)
	batches := batch_paths(50, &paths, 200)
	assert batches.len > 1
	mut joined := []string{}
	for batch in batches {
		joined << paths[batch.start..batch.end].clone()
	}
	assert joined == paths
}

fn test_batches_stay_within_the_limit() {
	paths := numbered_paths(5000, 40)
	for batch in batch_paths(40, &paths, 1000) {
		assert len_of(40, &paths, batch) <= 1000 || batch.end - batch.start == 1
	}
	assert len_of(40, &paths, PathBatch{ end: paths.len }) > 1000
}

fn test_paths_with_spaces_fit_the_windows_limit_including_quotes() {
	paths := []string{len: 5000, init: 'directory with spaces/' + 'x'.repeat(15) + '.rs'}
	assert paths[0].len == 40
	args := ['--literal-pathspecs', 'add', '-A', '--']
	base := base_command_line_len(&args)
	batches := batch_paths(base, &paths, windows_limit)
	assert batches.len > 1
	for batch in batches {
		assert len_of(base, &paths, batch) <= windows_limit
	}
}

fn test_an_oversized_path_gets_its_own_batch() {
	paths := ['a', 'x'.repeat(10000), 'b']
	assert batch_paths(0, &paths, 100) == [PathBatch{ end: 1 }, PathBatch{ start: 1, end: 2 },
		PathBatch{ start: 2, end: 3 }]
}

fn test_the_platform_limit_is_a_positive_budget() {
	assert command_line_limit() > 1000
}

fn workspace() !string {
	root := os.join_path(os.temp_dir(), 'openidea-gitcli-' + rand.uuid_v4())
	os.mkdir(root.clone())!
	return os.real_path(root)
}

fn repo() !Repository {
	root := workspace()!
	repository := Repository{ root: root.clone(), execution_allowed: false }
	setup_repo(&repository) or {
		os.rmdir_all(root) or {}
		return err
	}
	return repository
}

fn setup_repo(repo &Repository) ! {
	input := []u8{}
	init := ['init', '-q', '-b', 'main']
	run(repo, &init, &input)!
	os.write_file(os.join_path(repo.root, 'file'), 'main\n')!
	add := ['add', 'file']
	run(repo, &add, &input)!
	commit := ['-c', 'user.name=Test', '-c', 'user.email=test@example.com', '-c', 'commit.gpgsign=false',
		'commit', '-qm', 'initial']
	run(repo, &commit, &input)!
	branch := ['branch', 'other']
	run(repo, &branch, &input)!
}

fn branch_name(repo &Repository) !string {
	args := ['branch', '--show-current']
	input := []u8{}
	return run(repo, &args, &input)!.stdout_str().trim_space()
}

fn release_lock(path string) ! {
	time.sleep(300 * time.millisecond)
	os.rm(path)!
}

fn test_switch_retries_until_index_lock_is_released() ! {
	r := repo()!
	defer { os.rmdir_all(r.root) or {} }
	lockfile := os.join_path(r.root, '.git', 'index.lock')
	os.write_file(lockfile.clone(), 'held')!
	timer := time.new_stopwatch()
	release := spawn release_lock(lockfile)
	input := []u8{}
	args := ['switch', 'other']
	defer { release.wait() or {} }
	run(&r, &args, &input)!
	assert timer.elapsed() >= 300 * time.millisecond
	assert branch_name(&r)! == 'other'
}

fn test_persistent_index_lock_returns_original_error_without_removing_lock() ! {
	r := repo()!
	defer { os.rmdir_all(r.root) or {} }
	lockfile := os.join_path(r.root, '.git', 'index.lock')
	os.write_file(lockfile.clone(), 'held by someone else')!
	args := ['switch', 'other']
	env := []childprocess.Change{}
	input := []u8{}
	first := run_raw_env_once(&r, &args, &input, &env)!
	original := failure(&args, &first.stderr, &first.stdout, first.code).msg()
	timer := time.new_stopwatch()
	if _ := run(&r, &args, &input) {
		assert false, 'switch must fail with an index lock present'
	} else {
		assert err.msg() == original
	}
	assert timer.elapsed() >= 2 * time.second
	assert timer.elapsed() < 5 * time.second
	assert os.read_file(lockfile)! == 'held by someone else'
	assert branch_name(&r)! == 'main'
}

fn test_retry_requires_a_safe_command_and_the_exact_lock_failure() {
	out := Output{ code: 128, stderr: "fatal: Unable to create '/repo/.git/index.lock': File exists.\n\nAnother git process".bytes() }
	for args in [['switch', 'other'], ['--literal-pathspecs', 'add', '-A', '--'], ['rm'], ['reset']] {
		assert retryable_index_conflict(&args, &out)
	}
	for name in ['merge', 'rebase', 'stash', 'commit', 'update-index', 'checkout', 'restore', 'pull',
		'status'] {
		args := [name.clone()]
		assert !retryable_index_conflict(&args, &out)
	}
	patch := ['add', '--patch']
	soft := ['reset', '--soft']
	switch_args := ['switch']
	assert !retryable_index_conflict(&patch, &out)
	assert !retryable_index_conflict(&soft, &out)
	assert !retryable_index_conflict(&switch_args, &Output{ code: 1, stderr: out.stderr.clone() })
	for msg in ["fatal: Unable to create '/repo/.git/HEAD.lock': File exists.",
		"fatal: Unable to create '/repo/.git/index.lock': Permission denied",
		'error: index.lock: File exists',
		"warning: partial work\nfatal: Unable to create '/repo/.git/index.lock': File exists."] {
		assert !retryable_index_conflict(&switch_args, &Output{ code: 128, stderr: msg.bytes() })
	}
}

fn test_retries_an_index_the_worktree_scan_keeps_open_on_windows() {
	out := Output{ code: 128, stderr: index_write_blocked.bytes() }
	for args in [['--literal-pathspecs', 'reset', '-q', 'HEAD', '--', 'a.md'],
		['--literal-pathspecs', 'add', '-A', '--'],
		['--literal-pathspecs', 'rm', '--cached', '-r', '-q', '--ignore-unmatch', '--']] {
		assert retryable_index_conflict(&args, &out)
	}
	for name in ['switch', 'rm', 'commit', 'merge', 'rebase', 'update-index', 'restore'] {
		args := [name.clone()]
		assert !retryable_index_conflict(&args, &out)
	}
	reset := ['reset']
	assert !retryable_index_conflict(&reset, &Output{ code: 128, stdout: 'partial'.bytes(), stderr: out.stderr.clone() })
	assert !retryable_index_conflict(&reset, &Output{ code: 1, stderr: out.stderr.clone() })
}

fn test_index_refresh_is_recognized_until_another_write() ! {
	root := workspace()!
	defer { os.rmdir_all(root) or {} }
	git := os.join_path(root, 'metadata')
	os.mkdir(git.clone())!
	os.write_file(os.join_path(root, '.git'), 'gitdir: metadata\n')!
	path := os.join_path(git, 'index')
	os.write_file(path.clone(), 'before')!
	args := ['diff']
	env := []childprocess.Change{}
	r := Repository{ root: root.clone() }
	refresh := index_refresh_before(&r, &args, &env)
	assert refresh.path == path
	os.write_file(path.clone(), 'after refresh')!
	refresh.after()
	assert is_own_index_write(&path)
	assert is_own_index_write(&path)
	os.write_file(path.clone(), 'external')!
	assert !is_own_index_write(&path)
}

fn test_filter_settings_are_neutralized_without_splitting_literal_keys() ! {
	config := 'filter.format.clean\nformatter\x00filter.format.process\nprocess\x00filter.format.required\ntrue\x00core.quotepath\nfalse\x00'.bytes()
	assert filter_overrides_from(&config)! == ['-c', 'filter.format.clean=', '-c',
		'filter.format.process=', '-c', 'filter.format.required=false']
	invalid := 'filter.invalid=key.clean\ncommand\x00'.bytes()
	if _ := filter_overrides_from(&invalid) {
		assert false, 'cannot override a key containing an equals sign'
	}
}

$if !windows {
	fn sh(script string) Command {
		return Command{ program: '/bin/sh', args: ['-c', script] }
	}

	fn test_switch_does_not_repeat_a_failed_post_checkout_hook() ! {
		r := repo()!
		defer { os.rmdir_all(r.root) or {} }
		hook := os.join_path(r.root, '.git', 'hooks', 'post-checkout')
		os.write_file(hook.clone(), '#!/bin/sh\necho ran >> hook-runs\necho "fatal: Unable to create \'$PWD/.git/index.lock\': File exists." >&2\nexit 128\n')!
		os.chmod(hook, 0o755)!
		trusted := Repository{ root: r.root.clone(), execution_allowed: true }
		input := []u8{}
		args := ['switch', '-q', 'other']
		out := run_raw(&trusted, &args, &input)!
		assert out.code == ?int(1)
		assert os.read_file(os.join_path(r.root, 'hook-runs'))! == 'ran\n'
		assert branch_name(&r)! == 'other'
	}

	fn test_a_cancelled_capture_kills_a_long_running_child() ! {
		start := time.new_stopwatch()
		input := []u8{}
		label := 'sh'
		if _ := capture_command(sh('sleep 60'), &input, fn [start] () bool {
			return start.elapsed() >= 100 * time.millisecond
		}, max_int, &label) {
			assert false, 'capture should have been cancelled'
		} else {
			assert err.msg() == 'cancelled'
		}
		assert start.elapsed() < 5 * time.second
	}

	fn test_cancelling_before_the_start_spawns_nothing() ! {
		root := workspace()!
		defer { os.rmdir_all(root) or {} }
		marker := os.join_path(root, 'ran')
		mut cmd := sh(r'touch "$1"')
		cmd.args << ['sh', marker.clone()]
		input := []u8{}
		label := 'sh'
		if _ := capture_command(cmd, &input, fn () bool { return true }, max_int, &label) {
			assert false, 'cancelled command started'
		}
		assert !os.exists(marker)
	}

	fn test_megabytes_on_both_streams_are_captured_whole() ! {
		size := capture_test_size
		script := '(yes e | head -c ${size} >&2) & yes o | head -c ${size}; wait; exit 3'
		input := []u8{}
		label := 'sh'
		out := capture_command(sh(script), &input, never_cancel, max_int, &label)!
		assert out.stdout.len == size && out.stderr.len == size
		assert out.stdout[0] == `o` && out.stderr[0] == `e`
		assert out.code == ?int(3)
	}

	fn test_exit_status_and_both_streams_are_preserved() ! {
		empty := []u8{}
		label := 'sh'
		out := capture_command(sh('echo out; echo err >&2; exit 7'), &empty, never_cancel, 1 << 20, &label)!
		assert out.stdout == 'out\n'.bytes() && out.stderr == 'err\n'.bytes()
		assert out.code == ?int(7)
	}

	fn test_stdin_reaches_the_child() ! {
		data := [u8(0), 255, 65, 13, 10, 0]
		label := 'sh'
		out := capture_command(sh('cat'), &data, never_cancel, 1 << 20, &label)!
		assert out.stdout == data
		assert out.success()
	}

	fn test_output_over_the_limit_stops_the_child() {
		start := time.new_stopwatch()
		input := []u8{}
		label := 'sh'
		if _ := capture_command(sh('yes'), &input, never_cancel, 1000, &label) {
			assert false, 'unbounded output exceeded the cap'
		} else {
			assert err.msg().contains('exceeds 1000 bytes')
		}
		assert start.elapsed() < 5 * time.second
	}

	fn test_a_child_that_closes_its_pipes_but_keeps_running_is_still_cancellable() {
		start := time.new_stopwatch()
		input := []u8{}
		label := 'sh'
		if _ := capture_command(sh('exec >&- 2>&-; sleep 60'), &input, fn [start] () bool {
			return start.elapsed() >= 200 * time.millisecond
		}, max_int, &label) {
			assert false, 'cancelled command unexpectedly succeeded'
		} else {
			assert err.msg() == 'cancelled'
		}
		assert start.elapsed() < 5 * time.second
	}

	fn test_streaming_delivers_progress_and_retains_actionable_failure() ! {
		root := workspace()!
		defer { os.rmdir_all(root) or {} }
		program := os.join_path(root, 'git fixture')
		os.write_file(program.clone(), '#!/bin/sh\nprintf "machine\\nfinal"\nprintf "Counting objects: 25%%\\ractual failure\\n" >&2\nexit 2\n')!
		os.chmod(program.clone(), 0o755)!
		r := Repository{ root: root.clone(), executable: program, execution_allowed: true }
		args := ['push']
		lines := chan string{cap: 8}
		stdout := chan string{cap: 4}
		if _ := run_streaming_stdout(&r, &args, never_cancel, fn [lines] (line &string) {
			lines <- line.clone()
		}, fn [stdout] (line &string) {
			stdout <- line.clone()
		}) {
			assert false, 'expected the command to report a failure'
		} else {
			assert err.msg() == 'actual failure'
		}
		assert <-stdout == 'machine'
		assert <-stdout == 'final'
		assert lines.len == 4
	}
}

$if windows {
	fn test_windows_batched_version_argument_and_spaced_path() ! {
		root := workspace()!
		defer { os.rmdir_all(root) or {} }
		script := os.join_path(root, 'git fixture.cmd')
		os.write_file(script.clone(), '@echo off\r\nif not "%1"=="--version" exit /b 17\r\necho git version fixture\r\n')!
		assert git_version(script)! == 'git version fixture'
	}

	fn test_windows_invalid_executable_returns_to_the_caller() ! {
		root := workspace()!
		defer { os.rmdir_all(root) or {} }
		exe := os.join_path(root, 'invalid.exe')
		os.write_file(exe.clone(), 'not an executable')!
		if _ := git_version(exe) {
			assert false, 'invalid executable accepted'
		} else {
			assert err.msg().contains('cannot run')
		}
	}
}
