module vcswrite

import gitcli
import os
import rand
import sync.arc
import vcsrepo

fn fixture(services Services) !Repo {
	root := os.join_path(os.temp_dir(), 'vcswrite-' + rand.uuid_v4())
	os.mkdir_all(root.clone())!
	gitdir := os.join_path(root, '.git')
	base := vcsrepo.new_repository(root.clone(), gitdir.clone(), gitdir.clone(), vcsrepo.Dependencies{})
	mut writer := new_writer(base, services)
	writer.set_execution_allowed(true)
	_ = run(&writer, ['init', '-q', '--initial-branch=main'], []u8{})!
	_ = run(&writer, ['config', 'user.name', 'Native Port Tests'], []u8{})!
	_ = run(&writer, ['config', 'user.email', 'native-port@example.invalid'], []u8{})!
	_ = run(&writer, ['config', 'commit.gpgsign', 'false'], []u8{})!
	return writer
}

fn cleanup(mut r Repo) {
	root := r.root()
	r.drop()
	os.rmdir_all(root) or {}
}

fn seed(r &Repo) !string {
	root := r.root()
	path := os.join_path(root, 'alpha.txt')
	os.write_file(path.clone(), 'old\nkeep\n')!
	files := ['alpha.txt']
	stage(r, &files)!
	message := 'initial'
	options := vcsrepo.CommitOptions{ run_hooks: false }
	return commit(r, &message, &options, utf8_encoding) or { return err }
}

fn git_text(r &Repo, args []string) !string {
	result := run(r, args, []u8{})!
	return rust_trim((result.stdout_str()).clone())
}

fn test_the_worktree_holding_a_branch_is_read_from_each_git_wording() {
	messages := ["fatal: 'topic' is already used by worktree at '/w/t'\n",
		"fatal: cannot force update the branch 'topic' used by worktree at '/w/t'",
		"fatal: 'a/b' is already checked out at '/w/t'"]
	for i, text in messages {
		held := branch_of_other_worktree(&text) or { panic('missing worktree') }
		assert held.branch == if i == 2 { 'a/b' } else { 'topic' }
		assert held.path == '/w/t'
	}
	bad := 'fatal: invalid reference: x'
	assert branch_of_other_worktree(&bad) == none
}

fn test_a_revision_is_appended_once_keeping_the_list() {
	a := 'a'.repeat(40)
	b := 'b'.repeat(40)
	empty := ''
	assert append_revision(&empty, &b) == '${b}\n'
	cases := ['${a}\n# comment\n', a.clone(), '${a}\r\n']
	expected := ['${a}\n# comment\n${b}\n', '${a}\n${b}\n', '${a}\r\n${b}\r\n']
	for i, text in cases {
		assert append_revision(&text, &b) == expected[i]
	}
	listed := '# reformat\n  ${b}  \n${a}\n'
	assert append_revision(&listed, &b) == listed
}

fn test_parser_preserves_rename_paths_binary_sections_and_line_budget_boundaries() {
	names := 'R100\x00old name\x00new name\x00A\x00added\x00D\x00gone\x00'.bytes()
	root := '/repo'
	changes := parse_name_status(&names, &root)
	assert changes.len == 3
	assert changes[0].path == '/repo/new name'
	assert changes[0].old_path == ?string('/repo/old name')
	assert changes[0].status == 'renamed'
	assert changes[2].status == 'deleted'
	bytes := 'leading\ndiff --git a/a b/a\nBinary files a/a and b/a differ\ndiff --git a/b b/b\n@@ -1 +1 @@\n+Binary files text\n'.bytes()
	sections := split_patch(&bytes)
	assert sections.len == 2
	assert patch_is_binary(&sections[0])
	assert !patch_is_binary(&sections[1])
}

fn test_stage_unstage_unborn_index_and_restore_rejects_intent_to_add() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	file := 'literal[?].txt'
	path := r.abs_path(&file)
	os.write_file(path.clone(), 'hello\n')!
	files := [file.clone()]
	stage_without_content(&r, &files)!
	restore_unstaged(&r, &files) or {
		assert err.msg().contains('No staged version')
		stage(&r, &files)!
		unstage(&r, &files)!
		assert git_text(&r, ['ls-files'])! == ''
		return
	}
	assert false, 'intent-to-add must not restore an empty blob'
}

fn test_stage_and_restore_use_literal_pathspecs() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	literal := '[a].txt'
	other := 'a.txt'
	os.write_file(r.abs_path(&literal), 'kept')!
	os.write_file(r.abs_path(&other), 'other')!
	files := [literal.clone()]
	stage(&r, &files)!
	assert git_text(&r, ['ls-files', '--error-unmatch', '--', literal.clone()])! == literal
	output := raw(&r, ['--literal-pathspecs', 'ls-files', '--error-unmatch', '--', other.clone()], []u8{})!
	assert !output.success()
	alpha := 'alpha.txt'
	os.write_file(r.abs_path(&alpha), 'changed')!
	tracked := [alpha.clone()]
	restore_unstaged(&r, &tracked)!
	assert os.read_file(r.abs_path(&alpha))! == 'old\nkeep\n'
}

fn test_relative_paths_follow_case_preserve_revision_spelling_and_reject_escape() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	file := 'Case.txt'
	os.write_file(r.abs_path(&file), 'original')!
	files := [file.clone()]
	stage(&r, &files)!
	_ = run(&r, ['config', 'core.ignorecase', 'true'], []u8{})!
	lower := 'case.txt'
	assert r.rel_path(&lower)! == 'Case.txt'
	nested := 'child/../Case.txt'
	assert r.rel_path(&nested)! == 'Case.txt'
	escaping := '../outside'
	r.rel_path(&escaping) or {
		assert err.msg().contains('outside')
		return
	}
	assert false
}

fn test_discard_removes_selected_ignored_file_but_preserves_other_ignored_files() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	ignore := '.gitignore'
	os.write_file(r.abs_path(&ignore), '*.cache\n')!
	named := 'chosen.cache'
	other := 'other.cache'
	os.write_file(r.abs_path(&named), 'one')!
	os.write_file(r.abs_path(&other), 'two')!
	paths := [named.clone()]
	discard(&r, &paths)!
	assert !os.exists(r.abs_path(&named))
	assert os.exists(r.abs_path(&other))
}

fn test_commit_selected_preserves_unselected_index_and_cleans_temporary_file() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	alpha := 'alpha.txt'
	beta := 'beta.txt'
	os.write_file(r.abs_path(&alpha), 'changed\n')!
	os.write_file(r.abs_path(&beta), 'staged\n')!
	staged := [beta.clone()]
	stage(&r, &staged)!
	options := vcsrepo.CommitOptions{ run_hooks: false, stage: [alpha.clone()], exclude: [beta.clone()] }
	message := 'selected'
	_ = commit(&r, &message, &options, utf8_encoding)!
	assert git_text(&r, ['show', 'HEAD:alpha.txt'])! == 'changed'
	out := raw(&r, ['show', 'HEAD:beta.txt'], []u8{})!
	assert !out.success()
	assert git_text(&r, ['diff', '--cached', '--name-only'])! == 'beta.txt'
	folders := r.base.metadata_dirs()!
	assert !os.exists(os.join_path(folders[0], 'openidea-partial-index'))
}

fn test_pending_changes_preserves_index_and_applies_shared_budget() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	alpha := 'alpha.txt'
	beta := 'binary.bin'
	os.write_file(r.abs_path(&alpha), 'new\nkeep\n')!
	os.write_file(r.abs_path(&beta), '\x00a')!
	files := [beta.clone()]
	stage(&r, &files)!
	before := git_text(&r, ['write-tree'])!
	options := vcsrepo.CommitOptions{ stage: [alpha.clone()] }
	changes := pending_changes(&r, &options, 35, utf8_encoding)!
	after := git_text(&r, ['write-tree'])!
	assert before == after
	assert changes.len == 2
	mut budget := 0
	for change in changes {
		if text := change.diff {
			budget += text.len
			assert text == '' || text.ends_with('\n')
		}
		if change.path.ends_with('binary.bin') {
			assert change.diff == none
		}
	}
	assert budget <= 35
	assert changes.any(it.truncated)
}

fn test_initial_commit_undo_keeps_index_and_returns_message() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	tip := seed(&r)!
	message := undo_commit(&r, &tip)!
	assert message == 'initial'
	assert !r.has_head()!
	assert git_text(&r, ['ls-files'])! == 'alpha.txt'
}

fn test_branch_creation_receipt_enforces_expected_tip_and_undo() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	initial := seed(&r)!
	name := 'topic'
	created := create_branch(&r, &name, none, none, false, none)!
	receipt := created.created or { panic('missing creation receipt') }
	assert receipt.tip == initial
	undo_branch_creation(&r, &name, &receipt, none)!
	reference := 'refs/heads/topic'
	assert !exists_ref(&r, &reference)!
	create_branch(&r, &name, none, none, true, ?string('stale')) or {
		assert err.msg().contains('changed during')
		return
	}
	assert false
}

fn test_remote_branch_names_use_longest_remote_and_renamed_start_has_no_upstream() ! {
	names := ['origin', 'team/origin']
	remote := 'team/origin/main'
	assert remote_branch_name(&names, &remote)? == 'main'
	reversed := ['team/origin', 'team']
	assert remote_branch_name(&reversed, &remote)? == 'main'
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	tip := seed(&r)!
	_ = run(&r, ['remote', 'add', 'origin', '/unused/local/remote'], []u8{})!
	_ = run(&r, ['update-ref', 'refs/remotes/origin/main', tip.clone()], []u8{})!
	name := 'feature'
	start := 'origin/main'
	created := create_branch(&r, &name, start.clone(), none, false, none)!
	assert created.created != none
	assert branch_upstream(&r, &name) == none
}

fn test_unambiguous_branch_name_keeps_full_ref_when_tag_shares_name() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	_ = run(&r, ['tag', 'main'], []u8{})!
	reference := 'refs/heads/main'
	assert unambiguous_branch_name(&r, &reference) == reference
	_ = run(&r, ['tag', '-d', 'main'], []u8{})!
	assert unambiguous_branch_name(&r, &reference) == 'main'
}

fn test_branch_deletion_restore_keeps_pruned_remote_tracking_configuration() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	name := 'topic'
	_ = create_branch(&r, &name, none, none, false, none)!
	_ = run(&r, ['config', 'branch.topic.remote', 'origin'], []u8{})!
	_ = run(&r, ['config', 'branch.topic.merge', 'refs/heads/pruned'], []u8{})!
	// Source receives tracking metadata only when Git resolves it; restore retains a supplied receipt even when pruned.
	receipt := vcsrepo.DeletedBranch{
		name:            name.clone()
		tip:             git_text(&r, [
			'rev-parse',
			'topic',
		])!
		remote_upstream: vcsrepo.UpstreamTracking{ remote: 'origin', branch: 'pruned' }
	}
	delete_branch(&r, &name, true)!
	restore_branch(&r, &receipt)!
	upstream := branch_upstream(&r, &name) or { panic('missing restored tracking') }
	assert upstream.remote == 'origin'
	assert upstream.branch == 'pruned'
}

fn test_ignore_blame_revision_preserves_configured_location_and_newline_style() ! {
	mut r := fixture(Services{
		context:         TestContext{
			snapshot_values: {
				'blame.ignoreRevsFile': 'metadata/ignored'
			}
		}
		snapshot_config: fixture_snapshot
	})!
	defer { cleanup(mut r) }
	name := 'metadata/ignored'
	path := r.abs_path(&name)
	os.mkdir_all(os.dir(path.clone()))!
	os.write_file(path.clone(), 'first\r\n')!
	_ = run(&r, ['config', 'blame.ignoreRevsFile', name.clone()], []u8{})!
	commit_id := 'second'
	ignore_blame_revision(&r, &commit_id)!
	ignore_blame_revision(&r, &commit_id)!
	assert os.read_file(path)! == 'first\r\nsecond\r\n'
	args := ignore_revs_args(&r)
	assert args[0] == '--ignore-revs-file'
}

fn test_utf8_bom_raw_decode_and_diff_headers_use_separate_codec_paths() ! {
	encoding := TextEncoding{}
	bytes := [u8(0xef), 0xbb, 0xbf, `x`, `\n`]
	assert encoding.decode_raw(&bytes) == 'x\n'
	assert encoding.has_bom(&bytes)
	text := 'x\n'
	assert encoding.encode(&text, true)! == bytes
	diff := 'diff --git a/é b/é\n--- a/é\n+++ b/é\n@@ -1 +1 @@\n+x\n'.bytes()
	charset := TextEncoding{ decode_raw: mark_raw }
	decoded := decode_diff(&diff, &charset)
	assert decoded.starts_with('diff --git a/é b/é\n')
	assert decoded.contains('RAW:@@')
	assert decoded.contains('RAW:+x')
}

fn mark_raw(bytes &[]u8) string { return 'RAW:' + lossy(bytes) }

struct TestContext {
	commands        chan []string
	hunks           []vcsrepo.LineHunk
	selected_text   string
	selection       SelectedRefs
	urls            []string
	stashes         []vcsrepo.Stash
	blame           []vcsrepo.BlameLine
	snapshot_values map[string]string
}

fn fixture_snapshot(context &ServiceContext, _ &Repo, key &string) ?string {
	assert *key == 'blame.ignoreRevsFile'
	if context is TestContext {
		if *key in context.snapshot_values { return context.snapshot_values[*key].clone() }
	}
	return none
}

fn test_ignore_revision_snapshot_resolution_starts_no_git_process() ! {
	$if windows {
		return
	}
	mut r := fixture(Services{
		context:         TestContext{
			snapshot_values: {
				'blame.ignoreRevsFile': '  metadata/snapshot  '
			}
		}
		snapshot_config: fixture_snapshot
	})!
	defer { cleanup(mut r) }
	marker := os.join_path(r.root(), 'git-was-started')
	script := os.join_path(r.root(), 'record-git')
	os.write_file(script.clone(), '#!/bin/sh\n: > "' + marker + '"\nexit 99\n')!
	os.chmod(script.clone(), 0o755)!
	r.base.set_git_executable(script.clone())
	expected := os.join_path(r.root(), 'metadata/snapshot')
	assert configured_ignore_revs(&r)? == expected
	assert ignore_revs_args(&r) == ['--no-ignore-revs-file']
	assert !os.exists(marker)
}

fn (_ TestContext) description() string { return 'deterministic imported engine fixture' }

fn fixture_hunks(context &ServiceContext, _ &string, _ &string) []vcsrepo.LineHunk {
	if context is TestContext { return context.hunks.clone() }
	panic('missing fixture')
}

fn fixture_selected(context &ServiceContext, _ &string, _ &string, selected &[]int) string {
	if context is TestContext {
		context.commands <- ['select', selected.str()]
		return context.selected_text.clone()
	}
	panic('missing fixture')
}

fn fixture_replace(_ &ServiceContext, _ &string, new &string) string { return new.clone() }

fn fixture_selected_lines(context &ServiceContext, _ &string, _ &string, _ &[]int, lines &map[int]vcsrepo.PartialCommitHunk) string {
	if context is TestContext {
		context.commands <- ['lines', lines.len.str()]
		return context.selected_text.clone()
	}
	panic('missing fixture')
}

fn fixture_selection(context &ServiceContext, _ &Repo, _ &vcsrepo.PushSelection, _ gitcli.Cancellation) !SelectedRefs {
	if context is TestContext { return context.selection.clone() }
	return error('missing fixture')
}

fn fixture_urls(context &ServiceContext, _ &Repo, _ &string, _ gitcli.Cancellation) ![]string {
	if context is TestContext { return context.urls.clone() }
	return error('missing fixture')
}

fn fixture_report(context &ServiceContext, mut _ vcsrepo.PushReport, _ &Repo, args &[]string, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	if context is TestContext {
		context.commands <- args.clone()
		return
	}
	return error('missing fixture')
}

fn fixture_stashes(context &ServiceContext, _ &Repo) ![]vcsrepo.Stash {
	if context is TestContext { return context.stashes.clone() }
	return error('missing fixture')
}

fn fixture_save(context &ServiceContext, _ &Repo, message &string) ! {
	if context is TestContext {
		context.commands <- ['save', message.clone()]
		return
	}
	return error('missing fixture')
}

fn fixture_restore(context &ServiceContext, _ &Repo) ! {
	if context is TestContext {
		context.commands <- ['restore']
		return
	}
	return error('missing fixture')
}

fn fixture_around(context &ServiceContext, r &Repo, message &string, action AroundAction, data &ActionData) !ActionResult {
	fixture_save(context, r, message)!
	result := action(r, data) or {
		original := err
		fixture_restore(context, r) or {}
		return original
	}
	fixture_restore(context, r)!
	return result
}

fn fixture_blame(context &ServiceContext, raw_text &string, _ &string, path &string) []vcsrepo.BlameLine {
	if context is TestContext {
		assert raw_text.contains('\nauthor ')
		context.commands <- ['parse', path.clone()]
		return context.blame.clone()
	}
	panic('missing fixture')
}

fn fixture_blame_hunks(context &ServiceContext, old &string, current &string) []vcsrepo.LineHunk {
	if context is TestContext {
		context.commands <- ['hunks', old.clone(), current.clone()]
		return context.hunks.clone()
	}
	panic('missing fixture')
}

fn ascii_display(text &string) string { return text.replace('\\n', '\n') }

fn ascii_decode(bytes &[]u8) string {
	raw_text := decode_utf8(bytes)
	return ascii_display(&raw_text)
}

fn test_converted_blame_expands_physical_lines_before_projecting_edited_lines() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	first := vcsrepo.BlameLine{ commit: 'a'.repeat(40), author: 'first', summary: 'physical one' }
	second := vcsrepo.BlameLine{ commit: 'b'.repeat(40), author: 'second', summary: 'physical two' }
	services := Services{ context: TestContext{ commands: commands, blame: [first, second], hunks: [vcsrepo.LineHunk{ start: 2, lines: 1, old_start: 2, old_lines: 1 }] }, parse_blame: fixture_blame, line_hunks: fixture_blame_hunks, snapshot_config: fixture_snapshot }
	mut r := fixture(services)!
	defer { cleanup(mut r) }
	path := 'encoded.txt'
	physical := 'one\\ntwo\nthree\n'
	utf8_codec := TextEncoding{}
	os.write_file_array(r.abs_path(&path), utf8_codec.encode(&physical, true)!)!
	files := [path.clone()]
	stage(&r, &files)!
	message := 'encoded'
	_ = commit(&r, &message, &vcsrepo.CommitOptions{ run_hooks: false }, utf8_encoding)!
	encoding := TextEncoding{ ascii_conversion: true, decode: ascii_decode, display_text: ascii_display }
	current := 'one\ntwo\nchanged\n'
	lines := blame(&r, &path, current.clone(), none, &encoding, &vcsrepo.GitAnnotateSettings{})!
	assert lines.len == 3
	assert lines[0].author == 'first'
	assert lines[1].author == 'first'
	assert lines[2].author == uncommitted_author
	assert lines[2].commit == '0'.repeat(40)
	assert <-commands == ['parse', path.clone()]
	assert <-commands == ['hunks', 'one\ntwo\nthree\n', current.clone()]
}

fn test_partial_push_errors_keep_cancellation_and_up_to_date_reports() {
	unchanged := vcsrepo.PushReport{ refs: [vcsrepo.PushRefResult{ reference: 'refs/heads/main', status: .up_to_date }] }
	changed := vcsrepo.PushReport{ refs: [vcsrepo.PushRefResult{ reference: 'refs/heads/main', status: .created }] }
	cancellation := with_partial(gitcli.GitError{ kind: .cancelled, message: 'cancelled' }, &changed)
	assert is_cancelled(&cancellation)
	plain := with_partial(gitcli.GitError{ kind: .invalid_input, message: 'failed' }, &unchanged)
	assert plain is gitcli.GitError
	partial := with_partial(gitcli.GitError{ kind: .invalid_input, message: 'failed' }, &changed)
	if partial is WriteError {
		assert partial.kind == .invalid_input
		assert partial.data_kind == .partially_applied
		assert partial.partial_report != none
	} else {
		assert false
	}
}

struct ServiceOwner {
	token arc.Arc[int]
}

fn (_ &ServiceOwner) description() string { return 'observable service owner' }

fn test_facade_retains_services_until_the_last_repository_owner_is_released() ! {
	mut token := arc.new(1)
	defer { token.drop() }
	mut fixture_repo := fixture(Services{})!
	defer { cleanup(mut fixture_repo) }
	folders := fixture_repo.base.metadata_dirs()!
	services := Services{ context: ServiceOwner{ token: token.clone() } }
	mut facade := vcsrepo.new_repository(fixture_repo.root(), folders[0].clone(), folders[1].clone(), dependencies(services))
	facade.set_execution_allowed(true)
	mut retained := facade.clone()
	hook := 'pre-commit'
	assert !facade.has_hook(&hook)!
	assert token.strong_count() == 2
	facade.drop()
	assert token.strong_count() == 2
	assert !retained.has_hook(&hook)!
	retained.drop()
	assert token.strong_count() == 1
}

fn test_expected_tracking_deletion_rejects_a_branch_without_an_upstream() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	tip := seed(&r)!
	branch := 'topic'
	_ = create_branch(&r, &branch, none, none, false, none)!
	expected := vcsrepo.TrackingExpectation{ tip: tip.clone(), upstream: '' }
	if _ := delete_branch_restorable(&r, &branch, expected) {
		assert false
	} else {
		assert err.msg().contains('changed before it could be deleted')
		reference := 'refs/heads/topic'
		assert exists_ref(&r, &reference)!
	}
	_ = run(&r, ['remote', 'add', 'origin', r.root()], []u8{})!
	_ = run(&r, ['update-ref', 'refs/remotes/origin/main', tip.clone()], []u8{})!
	_ = run(&r, ['branch', '--set-upstream-to=origin/main', branch.clone()], []u8{})!
	confirmed := vcsrepo.TrackingExpectation{ tip: tip.clone(), upstream: 'origin/main' }
	receipt := delete_branch_restorable(&r, &branch, confirmed)!
	tracking := receipt.remote_upstream or { panic('tracking receipt was consumed during validation') }
	assert tracking.remote == 'origin'
	assert tracking.branch == 'main'
}

fn test_commit_preflight_short_circuits_disabled_checks_and_propagates_config_read_errors() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	invalid_program := os.join_path(r.root(), 'invalid\x00git')
	r.base.set_git_executable(invalid_program.clone())
	empty := []string{}
	outside := ['../outside']
	options := vcsrepo.CommitOptions{}
	assert commit_crlf_paths(&r, &empty, &options, utf8_encoding, no_cancel)!.len == 0
	assert commit_large_files(&r, &outside, &options, 0, utf8_encoding, no_cancel)!.len == 0
	commit_crlf_paths(&r, &outside, &options, utf8_encoding, no_cancel) or {
		assert !err.msg().contains('outside the repository')
		assert err.msg().contains('NUL')
		return
	}
	assert false
}

fn test_branch_updates_reuse_an_owned_fetch_error_for_every_branch_of_the_remote() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	other := 'topic'
	_ = create_branch(&r, &other, none, none, false, none)!
	missing := os.join_path(r.root(), 'absent-remote')
	_ = run(&r, ['remote', 'add', 'origin', missing.clone()], []u8{})!
	branches := ['main', 'topic']
	for branch in branches {
		_ = run(&r, ['config', 'branch.${branch}.remote', 'origin'], []u8{})!
		_ = run(&r, ['config', 'branch.${branch}.merge', 'refs/heads/${branch}'], []u8{})!
	}
	updates := update_branches(&r, &branches, .auto, no_cancel, no_output)!
	assert updates.len == 2
	assert updates[0].status == .failed
	assert updates[1].status == .failed
	first := updates[0].clone()
	second := updates[1].clone()
	first_message := first.message or { panic('missing first fetch error') }
	second_message := second.message or { panic('missing cached fetch error') }
	assert first_message != ''
	assert first_message == second_message
}

fn test_ignore_revisions_rejects_invalid_utf8_without_rewriting_the_file() ! {
	mut r := fixture(Services{ snapshot_config: fixture_snapshot })!
	defer { cleanup(mut r) }
	path := os.join_path(r.root(), blame_ignore_revs_file)
	bytes := [u8(0xff)]
	os.write_file_array(path.clone(), bytes.clone())!
	revision := 'a'.repeat(40)
	ignore_blame_revision(&r, &revision) or {
		assert err.msg().contains('UTF-8')
		assert os.read_bytes(path.clone())! == bytes
		return
	}
	assert false
}

fn fixture_checkout_restore_failure(context &ServiceContext, r &Repo, message &string, action CheckoutAction, args &[]string) !RestoreResult {
	if context is TestContext { context.commands <- ['checkout', message.clone()] }
	_ = run(r, ['reset', '--hard', 'HEAD'], []u8{})!
	action(r, args)!
	return RestoreResult{ error_message: 'fixture restoration failed'.to_owned() }
}

fn test_owned_branch_results_and_checkout_restore_errors_survive_cleanup() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	mut r := fixture(Services{ context: TestContext{ commands: commands }, preserve_checkout: fixture_checkout_restore_failure })!
	defer { cleanup(mut r) }
	initial := seed(&r)!
	main := 'main'
	other := 'topic'
	path := 'alpha.txt'
	checkout(&r, &other, true)!
	os.write_file(r.abs_path(&path), 'other\n')!
	paths := [path.clone()]
	stage(&r, &paths)!
	message := 'other'
	_ = commit(&r, &message, &vcsrepo.CommitOptions{ run_hooks: false }, utf8_encoding)!
	checkout(&r, &main, false)!
	os.write_file(r.abs_path(&path), 'uncommitted\n')!
	assert merge_affected_files(&r, &other)! == [path.clone()]
	completed := completed_rebase(&r, main.clone())!
	assert completed.commit == initial
	assert completed.branch == ?string('main')
	_ = run(&r, ['config', 'branch.main.remote', 'origin'], []u8{})!
	_ = run(&r, ['config', 'branch.main.merge', 'refs/heads/different'], []u8{})!
	renamed := renamed_upstream(&r)!
	assert renamed.values.len == 1
	assert renamed.values[0].branch == 'refs/heads/different'
	outcome := checkout_with(&r, &other, false, &vcsrepo.CheckoutOptions{ mode: .smart })!
	if outcome is vcsrepo.CheckoutOutcomeRestoreFailed {
		assert outcome.message == 'fixture restoration failed'
	} else {
		assert false
	}
	assert git_text(&r, ['symbolic-ref', '--short', 'HEAD'])! == 'topic'
	assert (<-commands)[0] == 'checkout'
}

fn test_partial_commit_validates_stale_hunks_and_preserves_head_bom() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	hunk := vcsrepo.LineHunk{ start: 0, lines: 1, old_start: 0, old_lines: 1, old_text: 'old\n' }
	services := Services{ context: TestContext{ commands: commands, hunks: [hunk], selected_text: 'new\nkeep\n' }, line_hunks: fixture_hunks, selected_text: fixture_selected, selected_lines_text: fixture_selected_lines, replace_text: fixture_replace }
	mut r := fixture(services)!
	defer { cleanup(mut r) }
	path := 'alpha.txt'
	encoding := TextEncoding{}
	text := 'old\nkeep\n'
	bytes := encoding.encode(&text, true)!
	os.write_file_array(r.abs_path(&path), bytes)!
	files := [path.clone()]
	stage(&r, &files)!
	message := 'bom'
	_ = commit(&r, &message, &vcsrepo.CommitOptions{ run_hooks: false }, utf8_encoding)!
	os.write_file(r.abs_path(&path), 'new\nkeep\n')!
	selection := vcsrepo.PartialCommitFile{ path: path.clone(), hunks: [vcsrepo.HunkRange{ start: 0, lines: 1, old_start: 0, old_lines: 1 }] }
	selected := partial_commit_text(&r, &path, &selection, &encoding)!
	assert selected.bom
	assert selected.text == 'new\nkeep\n'
	assert (<-commands)[0] == 'select'
	stale := vcsrepo.PartialCommitFile{ path: path.clone(), hunks: [vcsrepo.HunkRange{ start: 3, lines: 1, old_start: 0, old_lines: 1 }] }
	partial_commit_text(&r, &path, &stale, &encoding) or {
		assert err.msg().contains('changed on disk')
		return
	}
	assert false
}

fn test_partial_commit_prepared_text_rejects_binary_and_line_overlap() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	hunk := vcsrepo.LineHunk{ start: 0, lines: 1, old_start: 0, old_lines: 1, old_text: 'old\n' }
	mut r := fixture(Services{ context: TestContext{ commands: commands, hunks: [hunk], selected_text: 'new\nkeep\n' }, line_hunks: fixture_hunks, selected_text: fixture_selected, selected_lines_text: fixture_selected_lines, replace_text: fixture_replace })!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	path := 'alpha.txt'
	os.write_file(r.abs_path(&path), 'new\nkeep\n')!
	file := vcsrepo.PartialCommitFile{ path: path.clone(), prepared: vcsrepo.PreparedPartialCommit{ before: 'new\nkeep\n', text: 'bad\x00' } }
	encoding := TextEncoding{}
	partial_commit_text(&r, &path, &file, &encoding) or {
		assert err.msg().contains('binary files')
		return
	}
	assert false
}

fn test_push_selection_pins_reviewed_lease_and_scopes_force_to_destination() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	tip := 'a'.repeat(40)
	remote_tip := 'b'.repeat(40)
	services := Services{ context: TestContext{ commands: commands, selection: SelectedRefs{ source_ref: 'refs/heads/main', target: 'refs/heads/reviewed', tip: tip.clone() }, urls: ['local'] }, selection_refs: fixture_selection, remote_push_urls: fixture_urls, push_report: fixture_report }
	mut r := fixture(services)!
	defer { cleanup(mut r) }
	selection := vcsrepo.PushSelection{ remote: 'origin', branch: 'main', target: 'reviewed' }
	review := vcsrepo.PushInspection{ local_tip: tip.clone(), remote_tip: remote_tip.clone(), remote_checked: true }
	_ = push_selected(&r, &selection, review.clone(), &vcsrepo.PushOptions{ force: true, force_with_lease: true, tags: .all }, no_cancel, no_output)!
	args := <-commands
	assert '--force-with-lease=refs/heads/reviewed:${remote_tip}' in args
	assert '--force' !in args
	assert args.last() == '${tip}:refs/heads/reviewed'
	assert '--tags' in args
}

fn test_push_selection_rejects_changed_review_before_pushing() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	tip := 'a'.repeat(40)
	mut r := fixture(Services{ context: TestContext{ commands: commands, selection: SelectedRefs{ source_ref: 'refs/heads/main', target: 'refs/heads/main', tip: tip.clone() }, urls: ['local'] }, selection_refs: fixture_selection, remote_push_urls: fixture_urls, push_report: fixture_report })!
	defer { cleanup(mut r) }
	selection := vcsrepo.PushSelection{ remote: 'origin' }
	review := vcsrepo.PushInspection{ local_tip: 'stale' }
	push_selected(&r, &selection, review, &vcsrepo.PushOptions{}, no_cancel, no_output) or {
		assert err.msg().contains('changed')
		assert commands.len == 0
		return
	}
	assert false
}

fn test_push_new_detached_destination_uses_empty_lease() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	tip := 'a'.repeat(40)
	mut r := fixture(Services{ context: TestContext{ commands: commands, selection: SelectedRefs{ target: 'refs/heads/new', tip: tip.clone() }, urls: ['local'] }, selection_refs: fixture_selection, remote_push_urls: fixture_urls, push_report: fixture_report })!
	defer { cleanup(mut r) }
	selection := vcsrepo.PushSelection{ remote: 'origin' }
	review := vcsrepo.PushInspection{ local_tip: tip.clone(), remote_tip: '', remote_checked: true }
	_ = push_selected(&r, &selection, review, &vcsrepo.PushOptions{}, no_cancel, no_output)!
	args := <-commands
	assert '--force-with-lease=refs/heads/new:' in args
	assert args.last() == '${tip}:refs/heads/new'
}

fn test_stash_identity_ambiguity_is_not_confused_with_display_index() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	selected := vcsrepo.Stash{ id: 'a', message: 'saved', time_ms: 10, index: 9 }
	records := [vcsrepo.Stash{ id: 'a', message: 'saved', time_ms: 10, index: 2 },
		vcsrepo.Stash{ id: 'a', message: 'saved', time_ms: 10, index: 3 }]
	mut r := fixture(Services{ context: TestContext{ commands: commands, stashes: records }, stashes: fixture_stashes })!
	defer { cleanup(mut r) }
	selected_stash_index(&r, &selected) or {
		assert err.msg().contains('ambiguous')
		return
	}
	assert false
}

fn test_merge_without_preservation_provider_fails_before_mutation() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	tip := seed(&r)!
	branch := 'main'
	merge(&r, &branch) or {
		assert err.msg().contains('unavailable')
		assert git_text(&r, ['rev-parse', 'HEAD'])! == tip
		return
	}
	assert false
}

fn test_merge_attempt_restores_after_success_and_reports_already_current() ! {
	commands := chan []string{cap: 16}
	defer { commands.close() }
	mut r := fixture(Services{ context: TestContext{ commands: commands }, preserve_save: fixture_save, preserve_restore: fixture_restore, preserve_around: fixture_around })!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	_ = <-commands // commit's source-local final restoration
	args := ['merge', '--no-edit', 'main']
	result := merge_attempt(&r, &args, &MergeOptions{}, true)!
	assert result.kind == .already_up_to_date
	assert (<-commands)[0] == 'save'
	assert (<-commands)[0] == 'restore'
}

fn test_facade_factory_routes_native_stage_and_branch_calls() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	folders := r.base.metadata_dirs()!
	root := r.root()
	mut facade := vcsrepo.new_repository(root.clone(), folders[0].clone(), folders[1].clone(), dependencies(Services{}))
	defer { facade.drop() }
	facade.set_execution_allowed(true)
	name := 'through-facade'
	facade.create_branch(&name, none, false)!
	reference := 'refs/heads/through-facade'
	assert exists_ref(&r, &reference)!
	path := 'alpha.txt'
	os.write_file(r.abs_path(&path), 'via facade\n')!
	paths := [path.clone()]
	facade.stage(&paths)!
	assert git_text(&r, ['show', ':alpha.txt'])! == 'via facade'
}

fn test_cancelled_checks_and_hook_permissions() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	folders := r.base.metadata_dirs()!
	path := os.join_path(folders[0], 'hooks', 'pre-commit')
	os.write_file(path.clone(), '#!/bin/sh\nexit 0\n')!
	name := 'pre-commit'
	$if !windows {
		os.chmod(path.clone(), 0o644)!
		assert !has_hook(&r, &name)!
		os.chmod(path.clone(), 0o755)!
	}
	assert has_hook(&r, &name)!
	paths := ['alpha.txt']
	commit_large_files(&r, &paths, &vcsrepo.CommitOptions{}, 1, utf8_encoding, always_cancel) or {
		assert is_cancelled(&err)
		return
	}
	assert false
}

fn always_cancel() bool { return true }

fn test_detached_head_push_remote_ignores_named_branch_push_default() ! {
	mut r := fixture(Services{})!
	defer { cleanup(mut r) }
	_ = seed(&r)!
	_ = run(&r, ['remote', 'add', 'origin', '/local/origin'], []u8{})!
	_ = run(&r, ['remote', 'add', 'other', '/local/other'], []u8{})!
	_ = run(&r, ['config', 'remote.pushDefault', 'other'], []u8{})!
	assert push_remote(&r)! == 'other'
	_ = run(&r, ['switch', '--detach', 'HEAD'], []u8{})!
	assert push_remote(&r)! == 'origin'
}

fn test_rust_text_boundaries_keep_lone_cr_and_unicode_whitespace() {
	existing := 'a\rb'
	commit_id := '\u00a0c\u2003'
	assert append_revision(&existing, &commit_id) == 'a\rb\nc\n'
	revision := '\u2003main\u3000'
	assert check_rev(&revision) or { panic(err) } == 'main'
}
