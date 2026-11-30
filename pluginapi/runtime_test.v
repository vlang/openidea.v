// vtest vflags: -ownership
module pluginapi

import os
import time
import rand
import encoding.base64

fn fixture_dir() string {
	path := os.join_path(os.temp_dir(), 'openidea-pluginapi-${rand.uuid_v4()}')
	os.mkdir_all(path.clone()) or { panic(err) }
	return os.real_path(path)
}

fn fixture_api(dir &string) PluginApi {
	return new_api(Package{ manifest: Manifest{ id: 'acme.lint', api_minor: 18 }, dir: dir.clone() }, shared_with_services(os.join_path(dir.clone(), '.data'), fixture_services()))
}

fn fixture_services() Services {
	return Services{ vfs_load_text: fixture_load_text, vfs_encode: fixture_encode, vfs_save_text: fixture_save_text, vfs_write_atomic: fixture_write_atomic, walk_open: fixture_walk_open, glob_compile: fixture_glob_compile, vfs_load_text_bounded: fixture_load_bounded, find_symbols_until: fixture_find_symbols, detect_language: fixture_language, normalize_console_rules: fixture_rules, validate_tab: fixture_tab, validate_reply: fixture_reply, validate_file_diff: fixture_diff, http_send: fixture_http_send, repo_discover: fixture_repo_discover, repo_branch_info: fixture_branch, repo_status: fixture_repo_status, repo_remotes: fixture_remotes, repo_log: fixture_repo_log, repo_blame: fixture_blame, repo_patch: fixture_patch }
}

fn fixture_load_text(path &string) !LoadedText {
	text := os.read_file(path.clone()) or { return not_found(err.msg()) }
	return LoadedText{ text: text, binary: false, encoding: 'utf-8' }
}

fn fixture_encode(text &string, encoding &string, bom bool) ![]u8 {
	_ = encoding
	_ = bom
	return text.bytes()
}

fn fixture_save_text(path &string, text &string, encoding &string, bom bool) ! {
	_ = encoding
	_ = bom
	bytes := text.bytes()
	replace_entry(path, &bytes) or { return err }
}

fn fixture_language(project &Project, path &string, first &Scope) !string {
	_ = project
	_ = path
	_ = first
	return 'text'
}

fn fixture_rules(rules []ConsoleRule) ![]ConsoleRule {
	mut out := []ConsoleRule{}
	for rule in rules {
		if rule.pattern == '(a+)+b' { return invalid('nested repetition') }
		mut r := rule.clone()
		if color := r.background {
			if color == 'navy' { r.background = none }
		}
		out << r
	}
	return out
}

fn fixture_tab(tab &ContentTab) ! {
	validate_label(&tab.key, &literal_357c1c88c1, 128) or { return err }
}

fn fixture_reply(reply &ContentReply) ! { _ = reply }

fn fixture_diff(diff &FileDiff) ! { _ = diff }

fn fixture_repo_discover(root &string) ![]Repository { return [Repository{ root: root.clone() }] }

fn fixture_branch(repo &Repository) !BranchInfo {
	_ = repo
	return BranchInfo{ head: 'main', head_commit: 'abc123' }
}

fn fixture_repo_status(repo &Repository) ![]string {
	if repo.execution_allowed {
		os.write_file(os.join_path(repo.root.clone(), 'HELPER-RAN'), 'yes') or { return err }
	}
	return ['a.txt', 'b.txt']
}

fn fixture_remotes(repo &Repository) ![]Pair {
	_ = repo
	return [Pair{ key: 'origin', value: 'https://secret:token@example.com/r' }]
}

fn fixture_repo_log(repo &Repository, path &Scope, limit int, cancel &CancellationToken) ![]RepoCommit {
	_ = path
	_ = limit
	_ = cancel
	if repo.execution_allowed { return failed('read tried to execute repository helper') }
	return [RepoCommit{ id: 'abc123', short_id: 'abc', author: 'Test', author_email: 'a@example.com', time_ms: 1700000000000, summary: 'Subject', message: 'Subject\n\nBody', parents: ['parent'] }]
}

fn fixture_blame(repo &Repository, path &string, text &Scope, encoding &string) ![]RepoBlame {
	_ = path
	_ = encoding
	if repo.execution_allowed { return failed('read tried to execute repository helper') }
	if !text.present || !text.window.starts_with('unsaved') {
		return failed('dirty buffer was not provided')
	}
	return [RepoBlame{ commit: '000000', author: 'Test', time_ms: 1700000000000, summary: 'uncommitted' }]
}

fn fixture_patch(repo &Repository, path &Scope, against &Scope, max int, cancel &CancellationToken) !string {
	_ = path
	_ = max
	_ = cancel
	if repo.execution_allowed { return failed('read tried to execute repository helper') }
	if against.present && against.window.starts_with('-') { return invalid('invalid revision') }
	return '+disk\n'
}

fn attach_workspace(api &PluginApi, root &string, trusted bool, text &Scope, indexed []string, members []string) Host {
	host := new_host(fixture_services())
	mut documents := map[string]Document{}
	if text.present {
		documents[os.join_path(root.clone(), 'a.txt')] = Document{ version: 1, text: text.window.clone(), dirty: true }
	}
	host.add_project(Project{ root: root.clone(), members: members, trusted: trusted, git_enabled: true, documents: documents, indexed: indexed.len > 0, indexed_files: indexed, repositories: [Repository{ root: root.clone() }] })
	host.add_window(Window{ id: 'main', root: root.clone(), editors: [os.join_path(root.clone(), 'a.txt')], active: os.join_path(root.clone(), 'a.txt') })
	api.shared.set_workspace(host.workspace())
	return host
}

fn shell_api(dir &string) PluginApi {
	api := fixture_api(dir)
	program := 'sh'
	path := '/bin/sh'
	pin := approve_program(&path) or { panic(err) }
	api.shared.approve_program(api.id(), &program, pin, &Scope{})
	return api
}

fn shell(script string) ProcessCommand {
	return ProcessCommand{ program: 'sh', args: ['-c', script] }
}

fn test_arc_weak_owned_state_and_borrowed_window() {
	scope := window_scope('main'.to_owned())
	what := 'test'
	borrow := from_window(&scope, &what) or { panic(err) }
	assert *borrow == 'main'
	host := new_host(fixture_services())
	workspace := host.workspace()
	copy := host.clone()
	assert workspace.projects().len == 0
	_ = copy
	api := new_shared()
	clone := api.clone()
	api.put('key'.to_owned(), 'value'.to_owned())
	key := 'key'
	assert clone.value(&key) or { panic('missing') } == 'value'
	mut temporary_owner := new_host(fixture_services())
	temporary_owner.add_project(Project{ root: '/workspace', trusted: true })
	weak_after_reads := temporary_owner.workspace()
	for _ in 0 .. 10 {
		assert weak_after_reads.projects() == ['/workspace']
	}
	assert temporary_owner.cell.strong_count() == 1
	temporary_owner.drop()
	assert weak_after_reads.projects().len == 0
	expired := expired_workspace()
	assert expired.projects().len == 0
	assert expired.database_host() == none
}

fn expired_workspace() HostWorkspace {
	host := new_host(fixture_services())
	return host.workspace()
}

fn test_terminal_directories_stay_inside_the_project() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	root := os.join_path(base.clone(), 'project')
	os.mkdir_all(os.join_path(root.clone(), 'sub/deeper')) or { panic(err) }
	os.write_file(os.join_path(root.clone(), 'file.txt'), '') or { panic(err) }
	outside := os.join_path(base.clone(), 'outside')
	os.mkdir(outside.clone()) or { panic(err) }
	empty := ''
	sub := 'sub/deeper'
	assert project_subdirectory(&root, &empty) or { panic(err) } == root
	assert project_subdirectory(&root, &sub) or { panic(err) } == os.join_path(root.clone(), 'sub/deeper')
	for bad in ['/tmp', '../outside', 'sub/../../outside', 'missing', 'file.txt', 'a\x00b'] {
		if _ := project_subdirectory(&root, &bad) {
			assert false
		}
	}
	$if !windows {
		link := os.join_path(root.clone(), 'escape')
		os.symlink(outside.clone(), link) or { panic(err) }
		escape := 'escape'
		if _ := project_subdirectory(&root, &escape) {
			assert false
		}
	}
}

fn test_writes_recheck_approved_paths_after_symlink_substitution() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	root := os.join_path(base.clone(), 'project')
	nested := os.join_path(root.clone(), 'nested')
	os.mkdir_all(nested.clone()) or { panic(err) }
	path := os.join_path(nested.clone(), 'file.txt')
	outside := os.join_path(base.clone(), 'outside.txt')
	os.write_file(outside.clone(), 'unchanged') or { panic(err) }
	os.symlink(outside.clone(), path.clone()) or { panic(err) }
	text := 'text'
	bytes := 'bytes'.bytes()
	if _ := api.write_text_file(&path, &text) {
		assert false
	}
	if _ := api.write_bytes_file(&path, &bytes) {
		assert false
	}
	assert os.read_file(outside.clone()) or { panic(err) } == 'unchanged'
	os.rm(path.clone()) or { panic(err) }
	os.rmdir(nested.clone()) or { panic(err) }
	os.symlink(base.clone(), nested) or { panic(err) }
	if _ := api.write_bytes_file(&path, &bytes) {
		assert false
	}
	assert !os.exists(os.join_path(base.clone(), 'file.txt'))
}

fn test_storage_and_secrets_do_not_write_through_temporary_symlinks() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	outside := os.join_path(base.clone(), 'outside.txt')
	os.write_file(outside.clone(), 'unchanged') or { panic(err) }
	dir := api.storage() or { panic(err) }
	key := 'key'
	entry := os.join_path(dir, entry_name(&key))
	os.symlink(outside.clone(), entry.clone()) or { panic(err) }
	api.storage_set(&key, &Scope{ window: 'value', present: true }) or { panic(err) }
	stored := api.storage_get(&key) or { panic(err) }
	assert stored.value or { panic('missing') } == 'value'
	assert os.read_file(outside.clone()) or { panic(err) } == 'unchanged'
	secrets := FileSecretStore{ dir: os.join_path(base.clone(), 'secrets') }
	secrets.set(api.id(), &key, &Scope{ window: 'before', present: true }) or { panic(err) }
	file := secrets.file(api.id())
	os.symlink(outside.clone(), file + '.tmp') or { panic(err) }
	secrets.set(api.id(), &key, &Scope{ window: 'after', present: true }) or { panic(err) }
	assert secrets.get(api.id(), &key) or { panic('missing') } == 'after'
	assert os.read_file(outside.clone()) or { panic(err) } == 'unchanged'
}

fn test_plugin_secrets_without_a_credential_store_stay_in_the_file() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	store := new_credential_secret_store(os.join_path(base.clone(), 'plugins'), Services{})
	plugin := 'acme.lint'
	name := 'token'
	store.set(&plugin, &name, &Scope{ window: 'value-7c1e', present: true }) or { panic(err) }
	assert store.get(&plugin, &name) or { panic('missing') } == 'value-7c1e'
	file := store.fallback.file(&plugin)
	assert os.read_file(file) or { panic(err) }.contains('value-7c1e')
}

fn test_storage_and_secrets_refuse_symlinked_private_directories() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	dir := api.storage() or { panic(err) }
	os.rmdir(dir.clone()) or { panic(err) }
	outside := os.join_path(base.clone(), 'outside')
	os.mkdir(outside.clone()) or { panic(err) }
	os.symlink(outside.clone(), dir) or { panic(err) }
	key := 'key'
	if _ := api.storage_set(&key, &Scope{ window: 'value', present: true }) {
		assert false
	}
	assert (os.ls(outside) or { panic(err) }).len == 0
}

fn test_private_directory_matches_resolved_write_paths() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	dir := api.plugin_dir() or { panic(err) }
	name := 'state.txt'
	path := resolve_new_in_root(&dir, &name) or { panic(err) }
	assert has_path_prefix(&path, &dir)
	text := 'text'
	api.write_text_file(&path, &text) or { panic(err) }
	bytes := 'bytes'.bytes()
	api.write_bytes_file(&path, &bytes) or { panic(err) }
	assert os.read_file(path) or { panic(err) } == 'bytes'
}

fn test_install_dir_is_the_canonical_package_directory() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	assert api.install_dir() or { panic(err) } == base
	assert api.plugin_dir() or { panic(err) } != base
}

fn test_storage_moves_an_older_storage_json_to_one_file_per_key() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	legacy := os.join_path(base.clone(), '.data/acme.lint/storage.json')
	os.mkdir_all(os.dir(legacy.clone())) or { panic(err) }
	os.write_file(legacy.clone(), '{"a":"1","b/c":"two"}') or { panic(err) }
	empty := ''
	assert api.storage_keys(&empty) or { panic(err) } == ['a', 'b/c']
	assert !os.exists(legacy)
	key := 'b/c'
	value := api.storage_get(&key) or { panic(err) }
	assert value.value or { panic('missing') } == 'two'
	api.storage_set(&key, &Scope{}) or { panic(err) }
	assert api.storage_keys(&empty) or { panic(err) } == ['a']
	bad := [u8(1), 0, 0xff]
	assert decode_entry(&bad) == none
}

fn test_storage_keeps_multimegabyte_indexes_after_host_recreation() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	key := 'index'
	value := 'é'.repeat(1 << 20)
	{
		api := fixture_api(&base)
		api.storage_set(&key, &Scope{ window: value.clone(), present: true }) or { panic(err) }
	}
	api := fixture_api(&base)
	stored := api.storage_get(&key) or { panic(err) }
	assert stored.value or { panic('missing') } == value
	api.storage_set(&key, &Scope{}) or { panic(err) }
	missing := api.storage_get(&key) or { panic(err) }
	assert missing.value == none
}

fn test_storage_quota_counts_utf8_keys_and_values_and_preserves_data_on_failure() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	key := 'index'
	value := 'é'.repeat((max_storage - key.len) / 2) + 'x'
	api.storage_set(&key, &Scope{ window: value.clone(), present: true }) or { panic(err) }
	other := 'x'
	if _ := api.storage_set(&other, &Scope{ window: '', present: true }) {
		assert false
	}
	if _ := api.storage_set(&key, &Scope{ window: value + 'x', present: true }) {
		assert false
	}
	api.storage_set(&key, &Scope{ window: 'small', present: true }) or { panic(err) }
	api.storage_set(&other, &Scope{ window: 'ok', present: true }) or { panic(err) }
}

fn test_notification_actions_run_the_plugins_own_commands() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	api.shared.add_ui(UiContribution{ plugin: api.id().clone(), point: 'commands', key: 'run' })
	api.notify(&Scope{ window: 'main', present: true }, .info, 'Done', '', [NotificationAction{ label: 'Run', command: 'run', argument: 'a\nb' }]) or { panic(err) }
	if _ := api.notify(&Scope{}, .info, 'Done', '', [NotificationAction{ label: 'Bad', command: 'other.command' }]) {
		assert false
	}
	assert api.shared.drain_events().len == 1
}

fn test_find_files_uses_the_project_index_when_there_is_one() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	host := attach_workspace(&api, &base, true, &Scope{}, ['src/b/UserMapper.xml',
		'src/a/OrderMapper.xml', '.idea/workspace.xml', '.git/index.xml', 'pom.xml'], []string{})
	_ = host
	glob := '**/*Mapper.xml'
	out := api.find_files(&base, &glob, 10) or { panic(err) }
	assert out == [os.join_path(base.clone(), 'src/a/OrderMapper.xml'),
		os.join_path(base.clone(), 'src/b/UserMapper.xml')]
	all := '**/*.xml'
	assert (api.find_files(&base, &all, 10) or { panic(err) }).len == 4
	assert (api.find_files(&base, &all, 1) or { panic(err) }).len == 1
}

fn test_find_files_cover_workspace_members() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	root := os.join_path(base.clone(), 'workspace')
	member := os.join_path(base.clone(), 'member')
	os.mkdir_all(root.clone()) or { panic(err) }
	os.mkdir_all(os.join_path(member.clone(), 'src')) or { panic(err) }
	file := os.join_path(member.clone(), 'src/UserMapper.xml')
	os.write_file(file.clone(), '<mapper/>') or { panic(err) }
	api := fixture_api(&base)
	host := attach_workspace(&api, &root, true, &Scope{}, []string{}, [member.clone()])
	_ = host
	glob := '**/*Mapper.xml'
	assert api.find_files(&root, &glob, 10) or { panic(err) } == [file.clone()]
	assert api.find_files(&member, &glob, 10) or { panic(err) } == [file]
}

fn test_repository_and_search_paths_match_ipc_events() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	path := os.join_path(base.clone(), 'Example.java')
	os.write_file(path.clone(), 'class Example{}') or { panic(err) }
	glob := '**/*.java'
	assert api.find_files(&base, &glob, 8) or { panic(err) } == [path]
	status := api.vcs_status(&base) or { panic(err) }
	assert status[0].root == base
}

fn test_process_environment_only_adds_variables() {
	inherited := {
		'PATH': 'original'
		'HOME': 'home'
	}
	for key in ['PATH', 'HOME'] {
		if _ := append_process_env(&inherited, &[]Pair{}, &[]string{}, &[Pair{ key: key.clone(), value: 'replacement' }]) {
			assert false
		}
	}
}

fn test_process_environment_uses_prepared_values_and_windows_key_rules() {
	inherited := {
		'PATH': 'original'
	}
	prepared := [Pair{ key: 'OPENIDEA_PREPARED_ENV', value: 'login-shell' }]
	if _ := append_process_env(&inherited, &prepared, &[]string{}, &[Pair{ key: 'OPENIDEA_PREPARED_ENV', value: 'override' }]) {
		assert false
	}
	for key in ['', 'BAD=KEY', 'BAD\x00KEY'] {
		if _ := append_process_env(&inherited, &[]Pair{}, &[]string{}, &[Pair{ key: key.clone(), value: 'value' }]) {
			assert false
		}
	}
	if _ := append_process_env(&inherited, &[]Pair{}, &[]string{}, &[
		Pair{ key: 'NEW', value: 'a' },
		Pair{ key: 'NEW', value: 'b' },
	]) {
		assert false
	}
	env := append_process_env(&inherited, &[]Pair{}, &['PATH'], &[Pair{ key: 'PATH', value: 'new' }]) or { panic(err) }
	assert env['PATH'] == 'new'
	a := 'PATH'
	b := 'Path'
	$if windows {
		assert env_name_eq(&a, &b)
	} $else {
		assert !env_name_eq(&a, &b)
	}
}

fn test_process_output_preserves_partial_utf8_and_bounds_replacement_text() {
	mut bytes := [u8(0xe4), 0xb8]
	assert take_text(mut bytes, 1, false) == ''
	bytes << [u8(0xad), `x`]
	assert take_text(mut bytes, 1, false) == '中'
	assert take_text(mut bytes, 0, false) == 'x'
	mut bad := []u8{len: max_pending, init: 0xff}
	text := take_text(mut bad, max_pending, true)
	assert text.len <= max_pending
	assert bad.len > 0
	mut partial := [u8(0xe4), 0xb8]
	assert take_text(mut partial, 8, true) == '�'
}

fn test_programs_run_only_as_approved() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	program := 'lint'
	path := os.join_path(base.clone(), 'lint')
	os.write_file(path.clone(), '#!/bin/sh\n') or { panic(err) }
	if _ := api.approved_program(&program) {
		assert false
	} else {
		assert err.msg().contains('was not found on PATH when this permission was allowed')
	}
	pin := approve_program(&path) or { panic(err) }
	api.shared.approve_program(api.id(), &program, pin, &Scope{})
	assert api.approved_program(&program) or { panic(err) } == path
	os.write_file(path, '#!/bin/sh\necho replaced\n') or { panic(err) }
	if _ := api.approved_program(&program) {
		assert false
	} else {
		assert err.msg().contains('changed since it was approved')
	}
}

fn test_process_parent_exit_closes_descendant_pipes() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	cancel := new_cancellation_token()
	before := now()
	out := api.run_process(shell('sleep 60 & echo done'), &Scope{}, &Scope{}, &cancel, 300 * time.millisecond) or { panic(err) }
	assert out.status or { -99 } == 0
	assert out.stdout.trim_space() == 'done'
	assert now() - before < i64(5 * time.second)
	id := api.start_process(shell('sleep 60 & echo done'), &Scope{}, &Scope{}) or { panic(err) }
	chunk := api.wait_process(id, max_pending, 500 * time.millisecond, &cancel) or { panic(err) }
	assert chunk.status or { -99 } == 0
	assert chunk.stdout.trim_space() == 'done'
	api.release_process(id)
}

fn test_process_handles_are_bounded_scoped_and_released() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	mut ids := []u64{}
	for _ in 0 .. max_processes {
		ids << api.start_process(shell('exec cat'), &Scope{}, &Scope{ window: 'main', present: true }) or { panic(err) }
	}
	if _ := api.start_process(shell('exec cat'), &Scope{}, &Scope{}) {
		assert false
	}
	api.release_process(ids[0])
	other := api.start_process(shell('exec cat'), &Scope{}, &Scope{ window: 'other', present: true }) or { panic(err) }
	client := 'main'
	api.shared.forget_client(&client)
	api.shared.finish_process_shutdowns()
	if _ := api.process(ids[1]) {
		assert false
	}
	_ = api.process(other) or { panic(err) }
	if _ := api.start_process(shell('exec cat'), &Scope{}, &Scope{ window: 'main', present: true }) {
		assert false
	}
	api.shared.kill_processes(api.id())
}

fn test_process_stdin_timeout_and_stop_do_not_deadlock() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	id := api.start_process(shell('exec sleep 60'), &Scope{}, &Scope{}) or { panic(err) }
	cancel := new_cancellation_token()
	text := 'x'.repeat(1 << 20)
	if _ := api.write_process(id, &text, &cancel, 150 * time.millisecond) {
		assert false
	}
	proc := api.process(id) or { panic(err) }
	mut state := <-proc.cell.get().state
	assert state.status != none
	proc.cell.get().state <- state
	api.release_process(id)
}

fn test_the_status_comes_with_the_last_of_the_output() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	cancel := new_cancellation_token()
	id := api.start_process(shell("printf 'abcdefghij'; printf 'xyz' >&2"), &Scope{}, &Scope{}) or { panic(err) }
	first := api.wait_process(id, 4, 5 * time.second, &cancel) or { panic(err) }
	assert first.stdout == 'abcd'
	assert first.stderr == 'xyz'
	assert first.status == none
	mut output := first.stdout.clone()
	mut status := -99
	for _ in 0 .. 20 {
		chunk := api.poll_process(id, 4) or { panic(err) }
		output += chunk.stdout
		if code := chunk.status {
			status = code
			break
		}
	}
	assert output == 'abcdefghij'
	assert status == 0
	api.release_process(id)
}

fn stream_fixture(script string, wait bool, max_total u32) (string, string) {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	cancel := new_cancellation_token()
	id := api.start_process_stream(shell(script), &Scope{}, &Scope{}, ProcessOptions{ buffer_bytes: 4096, max_output_bytes: max_total }) or { panic(err) }
	defer { api.release_process(id) }
	mut stdout := ''
	mut stderr := ''
	until := deadline(10 * time.second)
	for {
		chunk := if wait {
			api.wait_process(id, 100000, 5 * time.second, &cancel) or { panic(err) }
		} else {
			api.poll_process(id, 1024) or { panic(err) }
		}
		stdout += chunk.stdout
		stderr += chunk.stderr
		if chunk.status != none { break }
		assert now() < until
		time.sleep(2 * time.millisecond)
	}
	return stdout, stderr
}

fn test_start_stream_lossless_backpressure_fast_producer() {
	$if windows {
		return
	}
	out, err := stream_fixture("head -c 65536 /dev/zero | tr '\\0' A", false, 1 << 20)
	assert out.len == 65536
	assert err.len == 0
	assert out == 'A'.repeat(65536)
}

fn test_start_stream_dual_stream_concurrency() {
	$if windows {
		return
	}
	out, err := stream_fixture("head -c 10000 /dev/zero | tr '\\0' O; head -c 10000 /dev/zero | tr '\\0' E >&2", false, 1 << 20)
	assert out == 'O'.repeat(10000)
	assert err == 'E'.repeat(10000)
}

fn test_start_stream_wait_drains_producer_larger_than_buffer() {
	$if windows {
		return
	}
	out, err := stream_fixture("head -c 65536 /dev/zero | tr '\\0' W", true, 1 << 20)
	assert out == 'W'.repeat(65536)
	assert err.len == 0
}

fn test_start_stream_total_limit_overflow() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	cancel := new_cancellation_token()
	id := api.start_process_stream(shell('head -c 2097152 /dev/zero'), &Scope{}, &Scope{}, ProcessOptions{ buffer_bytes: 4096, max_output_bytes: 1 << 20 }) or { panic(err) }
	defer { api.release_process(id) }
	_ = cancel
	until := deadline(5 * time.second)
	mut overflow := false
	for now() < until {
		api.poll_process(id, 65536) or {
			assert err.msg().contains('exceeded 1 MiB limit')
			overflow = true
			break
		}
		time.sleep(time.millisecond)
	}
	assert overflow
}

fn test_start_stream_cancellation_terminates_child() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	id := api.start_process(shell('sleep 60'), &Scope{}, &Scope{}) or { panic(err) }
	api.kill_process(id) or { panic(err) }
	api.release_process(id)
	if _ := api.process(id) {
		assert false
	}
}

fn test_run_captured_configurable_limits() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	cancel := new_cancellation_token()
	out := api.run_process_with_options(shell('head -c 2097152 /dev/zero'), &Scope{}, &Scope{}, &cancel, 5 * time.second, ProcessOptions{ max_output_bytes: 4 << 20 }) or { panic(err) }
	assert out.stdout.len == 2097152
	for script in ['head -c 2097152 /dev/zero', 'head -c 2097152 /dev/zero >&2'] {
		if _ := api.run_process_with_options(shell(script.clone()), &Scope{}, &Scope{}, &cancel, 5 * time.second, ProcessOptions{ max_output_bytes: 1 << 20 }) {
			assert false
		} else {
			assert err.msg().contains('exceeded 1 MiB limit')
		}
	}
}

fn test_process_output_is_drained_and_retention_is_bounded() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := shell_api(&base)
	cancel := new_cancellation_token()
	out := api.run_process(shell('head -c 5242880 /dev/zero; head -c 17825792 /dev/zero >&2'), &Scope{}, &Scope{}, &cancel, 10 * time.second) or { panic(err) }
	assert out.stdout.len == 5 << 20
	assert out.stderr.len == max_output
	id := api.start_process(shell('head -c 5242880 /dev/zero; head -c 17825792 /dev/zero >&2'), &Scope{}, &Scope{}) or { panic(err) }
	chunk := api.wait_process(id, max_pending, 10 * time.second, &cancel) or { panic(err) }
	assert chunk.stdout.len == max_pending
	assert chunk.stderr.len == max_pending
	assert chunk.status or { -99 } == 0
	api.release_process(id)
}

fn test_redirects_check_grants_before_connecting_and_downgrades_require_http() {
	from := 'https://localhost/start'
	to := 'http://localhost/end'
	cap := redirect_capability(&from, &to) or { panic(err) }
	assert cap.kind == .net_http
	request := HttpRequest{ grants: [Capability{ kind: .net, host: 'localhost' }] }
	previous := ['http://localhost/start']
	target := 'http://127.0.0.1/end'
	if _ := request.check_redirect(&previous, &target) {
		assert false
	} else {
		assert err.msg().contains('net:127.0.0.1')
	}
}

fn fixture_http_send(request HttpRequest, cancel &CancellationToken, headers_only bool) !NetworkResponse {
	_ = headers_only
	chunks := chan NetworkChunk{cap: 1}
	size := request.url.all_after_last('/').int()
	spawn fixture_serve_bytes(size, chunks, cancel.clone())
	return NetworkResponse{ status: 200, headers: [Pair{ key: 'content-type', value: 'application/octet-stream' }], chunks: chunks }
}

fn fixture_serve_bytes(total int, chunks chan NetworkChunk, cancel CancellationToken) {
	mut sent := 0
	for sent < total {
		if cancel.is_cancelled() { return }
		n := if total - sent < 65536 { total - sent } else { 65536 }
		select {
			chunks <- NetworkChunk{ bytes: []u8{len: n, init: `x`}, eof: sent + n == total } {
				sent += n
			}
			time.millisecond {
			}
		}
	}
}

fn test_fetch_accepts_responses_up_to_16_mib_and_rejects_larger_bodies() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	cancel := new_cancellation_token()
	response := api.fetch(HttpRequest{ method: 'GET', url: 'https://example.com/${10 << 20}', timeout: 5 * time.second }, &cancel) or { panic(err) }
	assert response.status == 200
	assert response.body.len == 10 << 20
	if _ := api.fetch(HttpRequest{ method: 'GET', url: 'https://example.com/${max_response + (1 << 20)}', timeout: 5 * time.second }, &cancel) {
		assert false
	} else {
		assert err.msg().contains('response larger than 16 MiB')
	}
}

fn test_output_ring_keeps_utf8_and_is_withdrawn_on_stop() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	channel := 'build'
	api.output_write(&channel, &Scope{ window: '😀'.repeat(300000), present: true }) or { panic(err) }
	events := api.shared.drain_events()
	assert (events[0].text or { panic('missing') }).len == max_pending
	api.output_write(&channel, &Scope{ window: 'x', present: true }) or { panic(err) }
	next := api.shared.drain_events()
	text := next[0].text or { panic('missing') }
	assert text.len <= max_pending && text.ends_with('x')
	api.shared.clear_plugin(api.id(), true)
	ending := api.shared.drain_events()
	assert ending.any(it.kind == .output_changed && it.text == none)
}

fn test_remote_urls_lose_their_credentials() {
	for pair in [
		Pair{ key: 'https://user:ghp_token@github.com/o/r.git', value: 'https://github.com/o/r.git' },
		Pair{ key: 'ssh://git@host:2222/o/r.git', value: 'ssh://host:2222/o/r.git' },
		Pair{ key: 'https://github.com/o/r@v1', value: 'https://github.com/o/r@v1' },
		Pair{ key: 'git@github.com:o/r.git', value: 'git@github.com:o/r.git' },
	] {
		assert without_credentials(&pair.key) == pair.value
	}
	what := 'open a URL'
	if _ := from_window(&Scope{}, &what) {
		assert false
	}
}

fn test_command_exemption_requires_a_declared_unambiguous_owner() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	api.shared.add_ui(UiContribution{ plugin: api.id().clone(), point: 'commands', key: 'other.run' })
	id := 'plugin.acme.lint.other.run'
	assert api.owns_command(&id)
	api.shared.add_ui(UiContribution{ plugin: 'acme.lint.other', point: 'commands', key: 'run' })
	assert !api.owns_command(&id)
}

fn test_selections_validate_window_and_utf16_without_requiring_a_grant() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	host := attach_workspace(&api, &base, true, &Scope{ window: '😀abc', present: true }, []string{}, []string{})
	_ = host
	path := os.join_path(base.clone(), 'a.txt')
	client := 'main'
	api.editor_ranges(&client, &path, [Range{ start: Position{ character: 2 }, end: Position{ character: 2 } }], false) or { panic(err) }
	if _ := api.editor_ranges(&client, &path, [Range{ start: Position{ character: 1 }, end: Position{ character: 1 } }], true) {
		assert false
	}
	other := 'other'
	if _ := api.editor_ranges(&other, &path, []Range{}, false) {
		assert false
	}
}

fn test_decoration_sets_validate_paths_limits_and_cleanup() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	path := os.join_path(base.clone(), 'a.txt')
	set := 'set'
	api.decorations(&Scope{ window: path.clone(), present: true }, &set, [
		Decoration{ style: 'highlight' },
		Decoration{ style: 'unknown' },
	]) or { panic(err) }
	snap := api.shared.decoration_sets()
	assert snap[*api.id()][0].items.len == 1
	styled := 'styled'
	api.decorations(&Scope{ window: path.clone(), present: true }, &styled, [
		Decoration{ colors: DecorationColors{ foreground: '#1A1A1A', background: '#FFEB3BFF' } },
		Decoration{ style: '' },
	]) or { panic(err) }
	after := api.shared.decoration_sets()
	assert after[*api.id()][1].items.len == 1
	colors := after[*api.id()][1].items[0].colors or { panic('missing') }
	assert colors.foreground or { '' } == '#1a1a1a'
	for bad in ['red', '#fff', '#12345g', 'rgb(0,0,0)'] {
		if _ := api.decorations(&Scope{ window: path.clone(), present: true }, &styled, [Decoration{ colors: DecorationColors{ foreground: bad.clone() } }]) {
			assert false
		}
	}
	api.decorations(&Scope{}, &styled, []Decoration{}) or { panic(err) }
	for bad in ['', 'two\nlines', 'x'.repeat(201)] {
		if _ := api.file_decorations(&Scope{ window: path.clone(), present: true }, &set, FileDecoration{ note: bad.clone() }) {
			assert false
		}
	}
	api.file_icon_decorations(&set, [FileIcon{ path: path.clone(), icon: 'helm-chart' }]) or { panic(err) }
	api.shared.clear_plugin(api.id(), true)
	assert api.shared.decoration_sets().len == 0
	for i in 0 .. 50 {
		name := 's${i}'
		api.decorations(&Scope{ window: path.clone(), present: true }, &name, []Decoration{}) or { panic(err) }
	}
	overflow := 'overflow'
	if _ := api.decorations(&Scope{ window: path.clone(), present: true }, &overflow, []Decoration{}) {
		assert false
	}
	s0 := 's0'
	mut many := []Decoration{}
	for _ in 0 .. 10000 { many << Decoration{ style: 'info' } }
	api.decorations(&Scope{ window: path.clone(), present: true }, &s0, many) or { panic(err) }
	s1 := 's1'
	if _ := api.decorations(&Scope{ window: path.clone(), present: true }, &s1, [Decoration{ style: 'info' }]) {
		assert false
	}
	if _ := api.file_decorations(&Scope{ window: path.clone(), present: true }, &set, FileDecoration{ badge: 'abc', style: 'info' }) {
		assert false
	}
	if _ := api.file_icon_decorations(&set, [FileIcon{ path: path.clone(), icon: 'BAD ID' }]) {
		assert false
	}
	api.shared.clear_plugin(api.id(), true)
	assert api.shared.decoration_sets().len == 0
}

fn test_console_rules_replace_keep_the_last_valid_list_and_go_with_the_plugin() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	api.console_rules([
		ConsoleRule{ pattern: 'AUDIT', foreground: 'bright-yellow', background: 'navy', enabled: true },
		ConsoleRule{ pattern: 'JOB-\\d+', enabled: true },
	]) or { panic(err) }
	first := api.shared.console_rule_snapshot()
	assert first[*api.id()].len == 2
	assert first[*api.id()][0].background == none
	if _ := api.console_rules([ConsoleRule{ pattern: '(a+)+b' }]) {
		assert false
	}
	assert api.shared.console_rule_snapshot()[*api.id()].len == 2
	api.console_rules([]ConsoleRule{}) or { panic(err) }
	assert api.shared.console_rule_snapshot().len == 0
}

fn test_decoration_styles_keep_the_severity_palette_the_editor_renders() {
	for style in ['highlight', 'search', 'added', 'modified', 'removed', 'warning', 'error', 'info',
		'typo', 'weak', 'underline', 'strikethrough', 'muted'] {
		assert decoration_style(&style)
	}
	unknown := 'unknown'
	assert !decoration_style(&unknown)
}

fn test_vcs_reads_reuse_history_and_dirty_blame_and_require_trust() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	host := attach_workspace(&api, &base, true, &Scope{ window: 'unsaved\nsecond\n', present: true }, []string{}, []string{})
	_ = host
	cancel := new_cancellation_token()
	history := api.vcs_log(&base, &Scope{ window: 'a.txt', present: true }, 10, &cancel) or { panic(err) }
	assert history.len == 1 && history[0].subject == 'Subject' && history[0].body == 'Body'
	path := 'a.txt'
	lines := api.vcs_blame(&Scope{}, &base, &path) or { panic(err) }
	assert lines[0].commit == '000000'
	patch := api.vcs_diff(&base, &Scope{}, &Scope{}, &cancel) or { panic(err) }
	assert (patch.value or { '' }).contains('+disk')
	if _ := api.vcs_log(&base, &Scope{ window: '../outside', present: true }, 10, &cancel) {
		assert false
	}
	restricted := fixture_api(&base)
	other_host := attach_workspace(&restricted, &base, false, &Scope{}, []string{}, []string{})
	_ = other_host
	if _ := restricted.vcs_log(&base, &Scope{}, 1, &cancel) {
		assert false
	}
}

fn test_vcs_status_runs_no_repository_program_in_restricted_mode() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	host := attach_workspace(&api, &base, false, &Scope{}, []string{}, []string{})
	_ = host
	status := api.vcs_status(&base) or { panic(err) }
	assert status[0].changed_files == 2
	marker := os.join_path(base.clone(), 'HELPER-RAN')
	assert !os.exists(marker.clone())
	trusted := fixture_api(&base)
	trusted_host := attach_workspace(&trusted, &base, true, &Scope{}, []string{}, []string{})
	_ = trusted_host
	_ = trusted.vcs_status(&base) or { panic(err) }
	assert os.exists(marker)
}

fn test_vcs_reads_never_run_repository_configured_helpers() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	host := attach_workspace(&api, &base, true, &Scope{ window: 'unsaved\n', present: true }, []string{}, []string{})
	_ = host
	cancel := new_cancellation_token()
	_ = api.vcs_log(&base, &Scope{}, 10, &cancel) or { panic(err) }
	path := 'a.txt'
	_ = api.vcs_blame(&Scope{}, &base, &path) or { panic(err) }
	_ = api.vcs_diff(&base, &Scope{}, &Scope{}, &cancel) or { panic(err) }
	assert !os.exists(os.join_path(base.clone(), 'HELPER-RAN'))
}

fn ask_net_worker(api PluginApi, cancel CancellationToken, tx chan MaybeBool) {
	subject := 'installed:acme.lint'
	host := '::1'
	answer := api.net_ask(&subject, &Scope{ window: 'main', present: true }, &host, &cancel) or {
		tx <- MaybeBool{}
		return
	}
	tx <- answer
}

fn test_net_questions_are_exclusive_throttled_and_cancelled() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	shared := shared_with_services(os.join_path(base.clone(), '.data'), fixture_services())
	api := new_api(Package{ manifest: Manifest{ id: 'acme.lint', api_minor: 18, capabilities: [Capability{ kind: .net_ask }] }, dir: base.clone() }, shared)
	subject := 'installed:acme.lint'
	api.shared.set_grant(Grant{ subject: subject.clone(), confirmed: true, capabilities: [Capability{ kind: .net_ask }] })
	cancel := new_cancellation_token()
	tx := chan MaybeBool{cap: 1}
	worker := spawn ask_net_worker(api.clone(), cancel.clone(), tx)
	until := deadline(5 * time.second)
	mut id := u64(0)
	for id == 0 {
		for event in api.shared.drain_events() {
			if event.kind == .prompt_requested { id = event.id.u64() }
		}
		assert now() < until
		time.sleep(time.millisecond)
	}
	other := 'other.example'
	pending := api.net_ask(&subject, &Scope{ window: 'other', present: true }, &other, &cancel) or { panic(err) }
	assert pending.value == none
	assert api.shared.answer_prompt(id, PromptAnswer{ keys: ['always', 'once'] })
	answer := <-tx
	assert answer.value == none
	worker.wait()
	denial := api.net_ask(&subject, &Scope{ window: 'main', present: true }, &other, &cancel) or { panic(err) }
	assert denial.value == none
}

fn test_clipboard_limits_and_optional_kinds() {
	png := base64.encode([u8(1), 2, 3])
	content := clipboard_content(ClipboardAnswer{ kind: .content, text: '', png: png }) or { panic(err) }
	assert content.text == none
	assert content.image or { []u8{} } == [u8(1), 2, 3]
	if _ := clipboard_content(ClipboardAnswer{ kind: .refused }) {
		assert false
	}
	if _ := clipboard_content(ClipboardAnswer{ kind: .content, png: 'invalid!' }) {
		assert false
	}
}

struct MemoryVaultCell implements Drop {
	state chan map[string]string
}

fn (mut c MemoryVaultCell) drop() {
	_ = <-c.state
	c.state.close()
}

struct MemoryVault implements IClone, Drop {
	shared Shared
}

fn memory_vault() MemoryVault { return MemoryVault{ shared: new_shared() } }

fn (v &MemoryVault) clone() MemoryVault { return MemoryVault{ shared: v.shared.clone() } }

fn (mut v MemoryVault) drop() { v.shared.drop() }

fn (v &MemoryVault) available() bool { return true }

fn (v &MemoryVault) get(key &string) ?string { return v.shared.value(key) }

fn (v &MemoryVault) set(key &string, value &string) ! { v.shared.put(key.clone(), value.clone()) }

fn (v &MemoryVault) delete(key &string) ! {
	mut state := <-v.shared.cell.get().state
	state.values.delete(*key)
	v.shared.cell.get().state <- state
}

struct NoStore {}

fn (v &NoStore) available() bool { return false }

fn (v &NoStore) get(key &string) ?string {
	_ = key
	return none
}

fn (v &NoStore) set(key &string, value &string) ! {
	_ = key
	_ = value
	return failed('no default credential store')
}

fn (v &NoStore) delete(key &string) ! {
	_ = key
	return failed('no default credential store')
}

fn test_plugin_secrets_go_to_the_credential_store() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	dir := os.join_path(base.clone(), 'plugins')
	plugin := 'acme.lint'
	old := 'old'
	token := 'token'
	fallback := FileSecretStore{ dir: dir.clone() }
	fallback.set(&plugin, &old, &Scope{ window: 'legacy-3f9a', present: true }) or { panic(err) }
	vault := credential_vault(memory_vault())
	secrets := credential_secret_store_with_store(vault.clone(), dir.clone())
	assert secrets.get(&plugin, &old) or { panic('missing') } == 'legacy-3f9a'
	secrets.set(&plugin, &token, &Scope{ window: 'value-7c1e', present: true }) or { panic(err) }
	secrets.set(&plugin, &old, &Scope{ window: 'moved-5d2b', present: true }) or { panic(err) }
	disk := os.read_file(fallback.file(&plugin)) or { panic(err) }
	assert !disk.contains('legacy-3f9a') && !disk.contains('value-7c1e')
	again := credential_secret_store_with_store(vault, dir)
	assert again.get(&plugin, &token) or { panic('missing') } == 'value-7c1e'
	again.set(&plugin, &token, &Scope{}) or { panic(err) }
	assert again.get(&plugin, &token) == none
}

fn test_no_store_deletion_removes_fallback() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	vault := credential_vault(NoStore{})
	secrets := credential_secret_store_with_store(vault, os.join_path(base.clone(), 'plugins'))
	plugin := 'acme.lint'
	name := 'key'
	secrets.set(&plugin, &name, &Scope{ window: 'secret', present: true }) or { panic(err) }
	assert secrets.get(&plugin, &name) or { panic('missing') } == 'secret'
	secrets.set(&plugin, &name, &Scope{}) or { panic(err) }
	assert secrets.get(&plugin, &name) == none
}

struct FixtureIndexed {
	root  string
	files []string
}

fn (w &FixtureIndexed) projects() []string { return [w.root.clone()] }

fn (w &FixtureIndexed) buffer_text(path &string) ?string {
	_ = path
	return none
}

fn (w &FixtureIndexed) document(path &string) ?Document {
	_ = path
	return none
}

fn (w &FixtureIndexed) apply_edits(path &string, version u64, edits &[]TextEdit, background bool) !u64 {
	_ = path
	_ = version
	_ = edits
	_ = background
	return stale()
}

fn (w &FixtureIndexed) trusted(root &string) bool {
	_ = root
	return true
}

fn (w &FixtureIndexed) project_of(client &string) ?string {
	_ = client
	return none
}

fn (w &FixtureIndexed) publish_diagnostics(source &string, path &string, items []Diagnostic) ! {
	_ = source
	_ = path
	_ = items
}

fn (w &FixtureIndexed) indexed_files(root &string, matches fn (&string) bool, limit int) ?[]string {
	if *root != w.root { return none }
	mut out := []string{}
	for path in w.files {
		if out.len >= limit { break }
		if matches(&path) { out << os.join_path(root.clone(), path.clone()) }
	}
	return out
}

struct FixtureMembers {
	root    string
	members []string
}

fn (w &FixtureMembers) projects() []string { return [w.root.clone()] }

fn (w &FixtureMembers) member_roots(root &string) []string {
	return if *root == w.root { w.members.clone() } else { []string{} }
}

fn (w &FixtureMembers) buffer_text(path &string) ?string {
	_ = path
	return none
}

fn (w &FixtureMembers) document(path &string) ?Document {
	_ = path
	return none
}

fn (w &FixtureMembers) apply_edits(path &string, version u64, edits &[]TextEdit, background bool) !u64 {
	_ = path
	_ = version
	_ = edits
	_ = background
	return stale()
}

fn (w &FixtureMembers) trusted(root &string) bool {
	_ = root
	return true
}

fn (w &FixtureMembers) project_of(client &string) ?string {
	_ = client
	return none
}

fn (w &FixtureMembers) publish_diagnostics(source &string, path &string, items []Diagnostic) ! {
	_ = source
	_ = path
	_ = items
}

struct FixtureWorkspace {
	root  string
	trust bool
	text  ?string
}

fn (w &FixtureWorkspace) projects() []string { return [w.root.clone()] }

fn (w &FixtureWorkspace) buffer_text(path &string) ?string {
	_ = path
	if text := w.text { return text.clone() }
	return none
}

fn (w &FixtureWorkspace) document(path &string) ?Document {
	_ = path
	if text := w.text { return Document{ version: 1, text: text.clone() } }
	return none
}

fn (w &FixtureWorkspace) apply_edits(path &string, version u64, edits &[]TextEdit, background bool) !u64 {
	_ = path
	_ = version
	_ = edits
	_ = background
	return stale()
}

fn (w &FixtureWorkspace) trusted(root &string) bool {
	_ = root
	return w.trust
}

fn (w &FixtureWorkspace) project_of(client &string) ?string {
	_ = client
	return w.root.clone()
}

fn (w &FixtureWorkspace) publish_diagnostics(source &string, path &string, items []Diagnostic) ! {
	_ = source
	_ = path
	_ = items
}

fn (w &FixtureWorkspace) open_editors(client &string) ![]OpenEditor {
	return if *client == 'main' {
		[OpenEditor{ path: os.join_path(w.root.clone(), 'a.txt'), language: 'text', active: true, dirty: true }]
	} else {
		[]OpenEditor{}
	}
}

struct ProcessFixture {
	program string
}

fn fixture_proc_api(dir &string) (PluginApi, ProcessFixture) {
	api := fixture_api(dir)
	$if windows {
		sysroot := os.getenv('SystemRoot')
		path := os.join_path(if sysroot.len > 0 { sysroot } else { 'C:\\Windows' }, 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe')
		program := 'powershell'
		pin := approve_program(&path) or { panic(err) }
		api.shared.approve_program(api.id(), &program, pin, &Scope{})
		return api, ProcessFixture{ program: program }
	} $else {
		path := '/bin/sh'
		program := 'sh'
		pin := approve_program(&path) or { panic(err) }
		api.shared.approve_program(api.id(), &program, pin, &Scope{})
		return api, ProcessFixture{ program: program }
	}
}

fn (p &ProcessFixture) command(unix_script &string, windows_script &string) ProcessCommand {
	$if windows {
		_ = unix_script
		return ProcessCommand{
			program: p.program.clone()
			args:    ['-NoProfile', '-Command', windows_script.clone()]
		}
	} $else {
		_ = windows_script
		return ProcessCommand{ program: p.program.clone(), args: ['-c', unix_script.clone()] }
	}
}

fn fixture_git(root &string, args &[]string) {
	mut process := os.new_process('git')
	process.set_args(args.clone())
	process.set_work_folder(root.clone())
	process.set_redirect_stdio()
	process.run()
	process.wait()
	stderr := process.stderr_slurp()
	code := process.code
	process.close()
	assert code == 0, stderr
}

fn fixture_path_matches(path &string) bool { return path.ends_with('.xml') }

fn test_fixture_adapters_match_source_defaults() {
	root := '/project'
	path := '/project/a.txt'
	client := 'main'
	indexed := FixtureIndexed{ root: root.clone(), files: ['a.xml', 'b.txt'] }
	assert indexed.projects() == [root.clone()]
	assert indexed.buffer_text(&path) == none
	assert indexed.document(&path) == none
	assert indexed.trusted(&root)
	assert indexed.project_of(&client) == none
	assert indexed.indexed_files(&root, fixture_path_matches, 10) or { panic('missing') } == ['/project/a.xml']
	members := FixtureMembers{ root: root.clone(), members: ['/member'] }
	assert members.member_roots(&root) == ['/member']
	assert members.buffer_text(&path) == none
	workspace := FixtureWorkspace{ root: root.clone(), trust: true, text: 'text' }
	assert workspace.trusted(&root)
	assert workspace.buffer_text(&path) or { '' } == 'text'
	assert (workspace.document(&path) or { panic('missing') }).version == 1
	assert (workspace.open_editors(&client) or { panic(err) }).len == 1
	other := 'other'
	assert (workspace.open_editors(&other) or { panic(err) }).len == 0
	for version in [u64(1), 2] {
		if _ := workspace.apply_edits(&path, version, &[]TextEdit{}, false) {
			assert false
		}
	}
}

fn fixture_write_atomic(path &string, bytes &[]u8) ! {
	replace_entry(path, bytes) or { return err }
}

// Test-only filesystem iterator: fixtures contain no ignore files; production requires ignore::WalkBuilder.
struct FixtureWalker {
mut:
	queue  []string
	closed bool
}

fn fixture_walk_open(root &string, options WalkOptions) !FileWalker {
	assert !options.hidden && !options.follow_links && options.git_ignore && options.skip_directories == ['.git']
	return FixtureWalker{ queue: [root.clone()] }
}

fn (mut w FixtureWalker) next() ?WalkEntry {
	if w.closed || w.queue.len == 0 { return none }
	current := w.queue.pop()
	if os.is_dir(current.clone()) && !os.is_link(current.clone()) {
		names := os.ls(current.clone()) or { []string{} }
		for name in names {
			if name != '.git' { w.queue << os.join_path(current.clone(), name.clone()) }
		}
	}
	return WalkEntry{ path: current.clone(), file: os.is_file(current.clone()) && !os.is_link(current.clone()) }
}

fn (mut w FixtureWalker) close() {
	w.closed = true
	w.queue = []string{}
}

fn fixture_load_bounded(path &string, max int) !LoadedText {
	if os.file_size(path.clone()) > u64(max) { return LoadedText{ too_large: true } }
	return fixture_load_text(path)
}

fn fixture_find_symbols(project &Project, query &string, roots &[]string, limit int, cancel &CancellationToken, until i64) ![]SymbolInfo {
	mut out := []SymbolInfo{}
	for symbol in project.symbols {
		if cancel.is_cancelled() { return cancelled() }
		if now() >= until { return failed('symbol search timed out') }
		if out.len >= limit { break }
		mut in_scope := false
		for root in *roots { if has_path_prefix(&symbol.location.path, &root) { in_scope = true } }
		if in_scope && symbol.name.to_lower().contains(query.to_lower()) { out << symbol.clone() }
	}
	return out
}

fn fixture_mark_when_cancelled(marker string, cancel CancellationToken) {
	for !cancel.is_cancelled() { time.sleep(time.millisecond) }
	os.write_file(marker, 'cancelled') or { panic(err) }
}

fn fixture_cancellable_http(request HttpRequest, cancel &CancellationToken, headers_only bool) !NetworkResponse {
	_ = headers_only
	marker := request.url.all_after('https://cancel.example')
	if request.method == 'WAIT' {
		for !cancel.is_cancelled() { time.sleep(time.millisecond) }
		os.write_file(marker, 'cancelled') or { panic(err) }
		return cancelled()
	}
	chunks := chan NetworkChunk{cap: 1}
	if request.method == 'OVERFLOW' {
		chunks <- NetworkChunk{ bytes: []u8{len: max_response + 1}, eof: false }
	}
	spawn fixture_mark_when_cancelled(marker, cancel.clone())
	return NetworkResponse{ status: 200, chunks: chunks }
}

fn wait_for_marker(path &string) {
	until := deadline(time.second)
	// Creation precedes the worker's write; wait for its completed payload so
	// a reader scheduled between open() and write() does not fail spuriously.
	for now() < until {
		if os.read_file(path.clone()) or { '' } == 'cancelled' { return }
		time.sleep(time.millisecond)
	}
	assert os.read_file(path.clone()) or { '' } == 'cancelled', *path
}

fn test_http_request_ownership_cancels_timeouts_and_oversized_bodies() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := new_api(Package{ manifest: Manifest{ id: 'acme.http' }, dir: base.clone() }, shared_with_services(base.clone(), Services{ http_send: fixture_cancellable_http }))
	caller := new_cancellation_token()
	for method in ['WAIT', 'GET', 'OVERFLOW'] {
		marker := os.join_path(base.clone(), method.clone())
		if _ := api.fetch(HttpRequest{ method: method.clone(), url: 'https://cancel.example${marker}', timeout: 100 * time.millisecond }, &caller) {
			assert false
		} else {
			assert err.msg().contains(if method == 'OVERFLOW' {
				'response larger than 16 MiB'
			} else {
				'timed out'
			})
		}
		wait_for_marker(&marker)
		assert !caller.is_cancelled()
	}
}

fn fixture_redirect_http(request HttpRequest, cancel &CancellationToken, headers_only bool) !NetworkResponse {
	_ = cancel
	_ = headers_only
	marker := request.url.all_after('?marker=')
	chunks := chan NetworkChunk{cap: 1}
	if request.url.contains('/start?') {
		return NetworkResponse{ status: 302, headers: [Pair{ key: 'location', value: 'http://127.0.0.1/end?marker=${marker}' }], chunks: chunks }
	}
	assert request.method == 'GET'
	assert request.body == none
	for header in request.headers {
		assert header.key.to_lower() != 'authorization'
	}
	os.write_file(marker, 'reached') or { return err }
	chunks <- NetworkChunk{ bytes: 'done'.bytes(), eof: true }
	return NetworkResponse{ status: 200, chunks: chunks }
}

fn test_redirect_loop_checks_grants_before_opening_the_next_hop() {
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := new_api(Package{ manifest: Manifest{ id: 'acme.http' }, dir: base.clone() }, shared_with_services(base.clone(), Services{ http_send: fixture_redirect_http }))
	cancel := new_cancellation_token()
	for scheme in ['http', 'https'] {
		marker := os.join_path(base.clone(), scheme.clone())
		denied_request := HttpRequest{ method: 'POST', url: '${scheme}://localhost/start?marker=${marker}', body: 'payload'.bytes(), headers: [Pair{ key: 'Authorization', value: 'secret' }], timeout: time.second, grants: [Capability{ kind: .net, host: 'localhost' }] }
		if _ := api.fetch(denied_request, &cancel) {
			assert false
		} else {
			assert err is HostError
			assert err.msg().contains('127.0.0.1')
		}
		assert !os.exists(marker.clone())
		allowed_request := HttpRequest{
			method:  'POST'
			url:     '${scheme}://localhost/start?marker=${marker}'
			body:    'payload'.bytes()
			headers: [Pair{ key: 'Authorization', value: 'secret' }]
			timeout: time.second
			grants:  [Capability{
				kind: if scheme == 'https' {
					CapabilityKind.net_http
				} else {
					CapabilityKind.net
				}
				host: '127.0.0.1'
			}]
		}
		response := api.fetch(allowed_request, &cancel) or { panic(err) }
		assert response.body.bytestr() == 'done'
		assert os.read_file(marker.clone()) or { '' } == 'reached'
	}
}

fn test_storage_tuple_borrows_the_source_bytes() {
	bytes := [u8(3), 0, `k`, `e`, `y`, `v`, `a`, `l`, `u`, `e`]
	entry := decode_entry(&bytes) or { panic('entry') }
	assert storage_entry_key(entry) == 'key'
	assert storage_entry_value(entry) == 'value'
	assert bytes.len == 10
	invalid := [u8(3), 0, `k`]
	if _ := decode_entry(&invalid) {
		assert false
	}
	bad_utf8 := [u8(1), 0, 0xff]
	if _ := decode_entry(&bad_utf8) {
		assert false
	}
}

fn test_foreground_edits_keep_one_undo_step_and_background_edits_do_not() {
	host := new_host(fixture_services())
	path := '/project/a.txt'
	host.add_project(Project{
		root:      '/project'
		documents: {
			path.clone(): Document{ version: 1, text: 'hello world' }
		}
	})
	w := host.workspace()
	first := [TextEdit{ range: Range{ start: Position{ line: 0, character: 6 }, end: Position{ line: 0, character: 11 } }, text: 'V' }]
	assert w.apply_edits(&path, 1, &first, false) or { panic(err) } == 2
	after := w.document(&path) or { panic('missing') }
	assert after.text == 'hello V'
	assert after.undo == ['hello world']
	assert after.local_changes == 1
	assert !after.last_background
	second := [TextEdit{ range: Range{ start: Position{ line: 0, character: 0 }, end: Position{ line: 0, character: 5 } }, text: 'hi' }]
	assert w.apply_edits(&path, 2, &second, true) or { panic(err) } == 3
	background := w.document(&path) or { panic('missing') }
	assert background.text == 'hi V'
	assert background.undo == ['hello world']
	assert background.local_changes == 1
	assert background.last_background
	assert w.apply_edits(&path, 3, &[]TextEdit{}, false) or { panic(err) } == 3
	if _ := w.apply_edits(&path, 2, &second, false) {
		assert false
	} else {
		assert err is HostError
		assert err.msg().contains('changed')
	}
}

// The test adapter implements only fixture patterns; full globset semantics are an explicit host dependency.
struct FixtureGlob {
	pattern string
}

fn fixture_glob_compile(pattern &string, literal_separator bool) !GlobMatcher {
	assert literal_separator
	fixture_glob_valid(pattern) or { return err }
	return FixtureGlob{ pattern: pattern.clone() }
}

fn (g &FixtureGlob) is_match(path &string) bool { return fixture_glob_matches(&g.pattern, path) }

fn fixture_glob_valid(pattern &string) ! {
	mut opened := false
	mut escaped := false
	for c in pattern.bytes() {
		if escaped {
			escaped = false
			continue
		}
		if c == `\\` {
			escaped = true
		} else if c == `[` {
			if opened { return invalid('invalid glob ${*pattern}') }
			opened = true
		} else if c == `]` {
			if !opened { return invalid('invalid glob ${*pattern}') }
			opened = false
		}
	}
	if opened || escaped { return invalid('invalid glob ${*pattern}') }
}

fn fixture_glob_matches(pattern &string, path &string) bool {
	return fixture_glob_at(pattern.bytes(), 0, path.replace('\\', '/').bytes(), 0)
}

fn fixture_glob_at(pattern []u8, pi int, path []u8, si int) bool {
	mut p := pi
	mut s := si
	for p < pattern.len {
		c := pattern[p]
		if c == `*` {
			double := p + 1 < pattern.len && pattern[p + 1] == `*`
			mut next := p + if double { 2 } else { 1 }
			if double && next < pattern.len && pattern[next] == `/` {
				if fixture_glob_at(pattern.clone(), next + 1, path.clone(), s) { return true }
			}
			for i := s; i <= path.len; i++ {
				if fixture_glob_at(pattern.clone(), next, path.clone(), i) { return true }
				if i < path.len && !double && path[i] == `/` { break }
			}
			return false
		}
		if s >= path.len { return false }
		if c == `?` {
			if path[s] == `/` { return false }
			p++
			s++
			continue
		}
		if c == `[` {
			mut end := p + 1
			for end < pattern.len && pattern[end] != `]` { end++ }
			if end == pattern.len || path[s] == `/` { return false }
			mut start := p + 1
			negated := start < end && pattern[start] in [`!`, `^`]
			if negated { start++ }
			mut matched := false
			for i := start; i < end; i++ {
				if i + 2 < end && pattern[i + 1] == `-` {
					if path[s] >= pattern[i] && path[s] <= pattern[i + 2] { matched = true }
					i += 2
				} else if path[s] == pattern[i] {
					matched = true
				}
			}
			if matched == negated { return false }
			p = end + 1
			s++
			continue
		}
		if c == `\\` && p + 1 < pattern.len {
			p++
			if pattern[p] != path[s] { return false }
		} else if c != path[s] {
			return false
		}
		p++
		s++
	}
	return s == path.len
}

struct FixtureBracedGlob {}

fn (g &FixtureBracedGlob) is_match(path &string) bool {
	return path.ends_with('.rs') || path.ends_with('.ts')
}

fn fixture_braced_glob(pattern &string, literal_separator bool) !GlobMatcher {
	assert *pattern == '**/*.{rs,ts}'
	assert literal_separator
	return FixtureBracedGlob{}
}

fn test_compiled_glob_adapter_is_shared_by_index_and_disk_walk() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	for path in ['a.rs', 'b.ts', 'c.txt', '.git/private.rs'] {
		full := os.join_path(root.clone(), path.clone())
		os.mkdir_all(os.dir(full.clone())) or { panic(err) }
		os.write_file(full, 'text') or { panic(err) }
	}
	api := new_api(Package{ manifest: Manifest{ id: 'acme.glob' }, dir: root.clone() }, shared_with_services(os.join_path(root.clone(), '.data'), Services{ glob_compile: fixture_braced_glob, walk_open: fixture_walk_open }))
	pattern := '**/*.{rs,ts}'
	disk := api.find_files(&root, &pattern, 100) or { panic(err) }
	assert disk == [os.join_path(root.clone(), 'a.rs'), os.join_path(root.clone(), 'b.ts')]
	host := attach_workspace(&api, &root, true, &Scope{}, ['a.rs', 'b.ts', 'c.txt', '.git/private.rs'], []string{})
	index := api.find_files(&root, &pattern, 100) or { panic(err) }
	assert index == disk
	_ = host
}

fn test_run_process_preserves_command_after_project_approval_selection() {
	$if windows {
		return
	}
	base := fixture_dir()
	defer { os.rmdir_all(base.clone()) or {} }
	api := fixture_api(&base)
	program := 'sh'
	binary := '/bin/sh'
	pin := approve_program(&binary) or { panic(err) }
	approval := window_scope(base.clone())
	api.shared.approve_program(api.id(), &program, pin, &approval)
	cancel := new_cancellation_token()
	command := ProcessCommand{
		program:       'sh'
		args:          ['-c', 'printf scoped']
		approval_root: base.clone()
	}
	out := api.run_process_with_options(command, &Scope{}, &Scope{}, &cancel, 5 * time.second, none) or { panic(err) }
	assert out.status or { -1 } == 0
	assert out.stdout == 'scoped'
	assert out.stderr.len == 0
}
