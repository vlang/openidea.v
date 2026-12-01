@[has_globals]
module vcsrepo

import gitcli
import os
import rand
import time

struct Fixture {
	events     chan string
	base       bool
	binary     bool
	ignored    bool
	reversed   bool
	invalidate bool
}

fn (_ Fixture) description() string { return 'VCS contract fixture' }

fn record(context &DependencyContext, message string) {
	if context is Fixture { context.events <- message }
}

fn fixture(events chan string) Repo {
	return new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events } })
}

fn test_builds_full_and_shallow_clone_commands() {
	url := 'https://example.test/repo.git'
	dest := '/tmp/repo'
	assert clone_args(&url, &dest, none, false)! == ['-c', 'core.hooksPath=', 'clone', '--progress',
		'--', url, dest]
	assert clone_args(&url, &dest, u32(3), true)! == ['-c', 'core.hooksPath=', 'clone', '--progress',
		'--recurse-submodules', '--depth', '3', '--', url, dest]
	if _ := clone_args(&url, &dest, u32(0), true) {
		assert false
	} else {
		assert err.msg() == 'clone depth must be greater than zero'
	}
}

fn test_stash_identity_ignores_display_index_and_parent_fields() {
	a := Stash{ index: 0, id: 'object', message: 'message', time_ms: 100 }
	b := Stash{ index: 9, id: 'object', message: 'message', time_ms: 100, base: 'different' }
	assert a.same_entry(&b)
	assert !a.same_entry(&Stash{ id: 'object', message: 'other', time_ms: 100 })
}

fn test_checkout_switched_classification() {
	for item in [CheckoutOutcome(CheckoutOutcomeDone{}), CheckoutOutcome(CheckoutOutcomeConflicts{}),
		CheckoutOutcome(CheckoutOutcomeRestoreFailed{})] {
		assert item.switched()
	}
	for item in [CheckoutOutcome(CheckoutOutcomeLocalChanges{}),
		CheckoutOutcome(CheckoutOutcomeLocalBranchAhead{}),
		CheckoutOutcome(CheckoutOutcomeUntrackedFiles{}),
		CheckoutOutcome(CheckoutOutcomeCheckedOutInWorktree{})] {
		assert !item.switched()
	}
}

fn test_scopes_preserve_outer_executable_and_only_restrict() {
	assert !execution_allowed()
	mut outer := enter_with(true, '/outer/git')
	assert execution_allowed()
	assert scoped_git_executable() == ?string('/outer/git')
	mut inner := enter_with(true, '/inner/git')
	assert execution_allowed()
	assert scoped_git_executable() == ?string('/outer/git')
	mut restricted := enter(false)
	assert !execution_allowed()
	assert scoped_git_executable() == none
	restricted.drop()
	assert execution_allowed()
	inner.drop()
	assert scoped_git_executable() == ?string('/outer/git')
	outer.drop()
	outer.drop()
	assert !execution_allowed()
	assert scoped_git_executable() == none
	mut denied := enter(false)
	mut nested := enter(true)
	assert !execution_allowed()
	nested.drop()
	denied.drop()
}

fn scope_worker() bool {
	assert !execution_allowed()
	mut scope := enter_with(true, '/worker/git')
	defer { scope.drop() }
	return execution_allowed() && scoped_git_executable() == ?string('/worker/git')
}

fn test_execution_scopes_are_thread_local() {
	mut scope := enter(false)
	defer { scope.drop() }
	worker := spawn scope_worker()
	assert worker.wait()
	assert !execution_allowed()
}

fn test_opening_executable_scope_is_not_a_trust_grant() {
	assert opening_git_executable() == none
	result := with_git_executable[string]('/settings/git', fn () string {
		assert opening_git_executable() == ?string('/settings/git')
		assert !execution_allowed()
		inner := with_git_executable[string]('', fn () string {
			assert opening_git_executable() == none
			return 'value'
		})
		assert opening_git_executable() == ?string('/settings/git')
		return inner
	})
	assert result == 'value'
	assert opening_git_executable() == none
}

fn test_opening_executable_restores_after_nested_fallible_callbacks() {
	if _ := with_git_executable_result[string]('/outer/git', fn () !string {
		assert opening_git_executable() == ?string('/outer/git')
		if _ := with_git_executable_result[string]('/inner/git', fn () !string {
			assert opening_git_executable() == ?string('/inner/git')
			assert !execution_allowed()
			return error_with_code('inner failed', 41)
		}) {
			assert false
		} else {
			assert err.msg() == 'inner failed' && err.code() == 41
		}
		assert opening_git_executable() == ?string('/outer/git')
		return error_with_code('outer failed', 42)
	}) {
		assert false
	} else {
		assert err.msg() == 'outer failed' && err.code() == 42
	}
	assert opening_git_executable() == none
	assert !execution_allowed()
}

fn test_repository_shared_settings_and_automatic_shelf_snapshots() {
	events := chan string{cap: 20}
	mut repo := fixture(events)
	defer { repo.drop() }
	mut shared_repo := repo.clone()
	defer { shared_repo.drop() }
	repo.set_execution_allowed(true)
	repo.set_git_executable('tools/git')
	mut scope := shared_repo.execution_scope()
	assert execution_allowed()
	cli := shared_repo.cli_repository()
	assert cli.executable == ?string('/repo/tools/git')
	scope.drop()
	repo.set_automatic_shelf('/shelf', '/project')
	snapshot := shared_repo.automatic_shelf() or { panic('missing shelf') }
	repo.set_automatic_shelf(none, none)
	assert snapshot.directory == '/shelf'
	assert snapshot.changelist_root == ?string('/project')
	assert shared_repo.automatic_shelf() == none
}

fn status_fixture(context &DependencyContext, _ &Repo, paths &[]string) ![]FileStatus {
	record(context, paths.join('|'))
	return [FileStatus{ path: 'status', rel_path: 'status' }]
}

fn test_status_paths_normalizes_and_skips_all_outside_paths() {
	events := chan string{cap: 20}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, status_paths: status_fixture })
	defer { repo.drop() }
	assert repo.status_paths(&['/elsewhere/file', '../../outside'])!.len == 0
	assert events.len == 0
	assert repo.status_paths(&[]string{})!.len == 1
	assert <-events == ''
	assert repo.status_paths(&['/repo/a/../b', '/elsewhere/file'])!.len == 1
	assert <-events == 'b'
}

fn blob_fixture(context &DependencyContext, _ &Repo, path &string, revision &string) !Maybe[[]u8] {
	record(context, 'blob:${*path}:${*revision}')
	if context is Fixture {
		if context.base {
			return some(if context.binary { [u8(0), 65] } else { 'old\r\n'.bytes() })
		}
	}
	return Maybe[[]u8]{}
}

fn ignored_fixture(context &DependencyContext, _ &Repo, _ &string) !bool {
	record(context, 'ignored')
	if context is Fixture { return context.ignored }
	return false
}

fn line_diff_fixture(context &DependencyContext, _ &Repo, before &string, after &string) []LineHunk {
	record(context, 'diff:${*before}:${*after}')
	return [LineHunk{ kind: .modified, lines: 1, old_lines: 1, old_text: before.clone() }]
}

fn test_line_hunks_preserves_path_binary_and_ignored_guards() {
	borrowed_1 := '/outside'
	borrowed_2 := '/repo/.git/config'
	path := '/repo/file'
	text := 'new\r\nother\r'
	encoding := TextEncoding{}
	events := chan string{cap: 40}
	mut absent := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, blob: blob_fixture, is_ignored: ignored_fixture, line_diff: line_diff_fixture })
	defer { absent.drop() }
	assert absent.line_hunks(&borrowed_1, &text, false, &encoding)!.len == 0
	assert absent.line_hunks(&borrowed_2, &text, false, &encoding)!.len == 0
	assert events.len == 0
	hunks := absent.line_hunks(&path, &text, false, &encoding)!
	assert hunks == [LineHunk{ kind: .added, lines: 2 }]
	assert <-events == 'blob:file:HEAD'
	assert <-events == 'ignored'
	mut binary := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events, base: true, binary: true }, blob: blob_fixture, is_ignored: ignored_fixture, line_diff: line_diff_fixture })
	defer { binary.drop() }
	assert binary.line_hunks(&path, &text, true, &encoding)!.len == 0
	assert <-events == 'blob:file::0'
	assert events.len == 0
	mut ignored := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events, ignored: true }, blob: blob_fixture, is_ignored: ignored_fixture, line_diff: line_diff_fixture })
	defer { ignored.drop() }
	assert ignored.line_hunks(&path, &text, false, &encoding)!.len == 0
}

fn test_diff_hunks_requires_and_preserves_the_histogram_provider() {
	before := 'old'
	after := 'new'
	result := diff_hunks(&before, &after, fn (a &string, b &string) []LineHunk {
		assert *a == 'old' && *b == 'new'
		return [LineHunk{ kind: .modified, lines: 1, old_lines: 1, old_text: a.clone() }]
	})
	assert result.len == 1 && result[0].old_text == before
}

fn shallow_fixture(context &DependencyContext, _ &Repo) ![]string {
	record(context, 'shallow')
	return ['boundary']
}

fn object_fixture(context &DependencyContext, _ &Repo, revision &string) !CommitObject {
	record(context, 'object:' + *revision)
	header := if *revision == 'plain' {
		''
	} else if *revision == 'sha256' {
		'\ngpgsig-sha256 signature'
	} else {
		'\ngpgsig signature'
	}
	return CommitObject{ id: revision.clone(), data: ('tree object' + header + '\n\nmessage ' + *revision).bytes() }
}

fn message_fixture(context &DependencyContext, _ &Repo, object &CommitObject) !string {
	record(context, 'message:' + object.id)
	return 'message ' + object.id
}

fn signatures_fixture(context &DependencyContext, repo &Repo, commits &[]string, _ gitcli.Cancellation) !map[string]LogSignature {
	mut ordered := commits.clone()
	ordered.sort()
	record(context, 'verify:' + ordered.join(','))
	if context is Fixture {
		if context.invalidate { repo.invalidate_log_signatures() }
	}
	mut result := map[string]LogSignature{}
	for id in commits {
		result[id.clone()] = LogSignature{ code: 'G', signer: 'signer ' + *id, key: 'key', fingerprint: 'fingerprint' }
	}
	return result
}

fn containing_fixture(context &DependencyContext, _ &Repo, commits &[]string, shallow &[]string, _ gitcli.Cancellation) ![][]string {
	assert *shallow == ['boundary']
	record(context, 'branches:' + commits.join(','))
	mut result := [][]string{}
	for id in commits { result << ['branch ' + *id] }
	return result
}

fn flush_fixture(context &DependencyContext, _ &Repo) { record(context, 'flush') }

fn log_fixture(events chan string, invalidate bool) Repo {
	return new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events, invalidate: invalidate }, shallow_commits: shallow_fixture, commit_object: object_fixture, message: message_fixture, signatures: signatures_fixture, containing_branches: containing_fixture, flush_index: flush_fixture })
}

fn drain(events chan string) []string {
	mut result := []string{}
	for events.len > 0 { result << <-events }
	return result
}

fn test_log_details_batch_signature_policy_deduplication_and_order() {
	events := chan string{cap: 100}
	mut repo := log_fixture(events, false)
	defer { repo.drop() }
	revisions := ['signed', 'plain', 'sha256', 'signed']
	restricted := repo.log_details_batch_cancellable(&revisions, no_cancel)!
	assert restricted.map(it.signature) == ['E', 'N', 'E', 'E']
	assert restricted[0].message == 'message signed'
	assert restricted[2].containing_branches == ['branch sha256']
	seen := drain(events)
	assert 'verify:' in seen
	assert seen.last() == 'flush'
	repo.set_execution_allowed(true)
	verified := repo.log_details_batch_cancellable(&revisions, no_cancel)!
	assert verified.map(it.signature) == ['G', 'N', 'G', 'G']
	assert verified[3].signer == 'signer signed'
	assert 'verify:sha256,signed' in drain(events)
	_ = repo.log_details_batch_cancellable(&revisions, no_cancel)!
	assert 'verify:' in drain(events)
	repo.invalidate_log_signatures()
	_ = repo.log_details_batch_cancellable(&revisions, no_cancel)!
	assert 'verify:sha256,signed' in drain(events)
	assert !execution_allowed()
}

fn test_signature_cache_does_not_republish_after_invalidation() {
	events := chan string{cap: 100}
	mut repo := log_fixture(events, true)
	defer { repo.drop() }
	repo.set_execution_allowed(true)
	for _ in 0 .. 2 {
		result := repo.log_details_batch_cancellable(&['signed'], no_cancel)!
		assert result[0].signature == 'G'
		assert 'verify:signed' in drain(events)
	}
}

fn always_cancel() bool { return true }

fn test_log_details_checks_cancellation_before_each_object() {
	events := chan string{cap: 100}
	mut repo := log_fixture(events, false)
	defer { repo.drop() }
	if _ := repo.log_details_batch_cancellable(&['signed'], always_cancel) {
		assert false
	} else {
		assert err.msg() == 'cancelled'
	}
	assert drain(events) == ['shallow']
	assert !execution_allowed()
}

fn failing_branches(_ &DependencyContext, _ &Repo, _ &[]string, _ &[]string, _ gitcli.Cancellation) ![][]string {
	return error('branch query failed')
}

fn test_log_details_does_not_flush_after_failed_branch_query() {
	events := chan string{cap: 100}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, shallow_commits: shallow_fixture, commit_object: object_fixture, message: message_fixture, signatures: signatures_fixture, containing_branches: failing_branches, flush_index: flush_fixture })
	defer { repo.drop() }
	if _ := repo.log_details_batch_cancellable(&['plain'], no_cancel) {
		assert false
	} else {
		assert err.msg() == 'branch query failed'
	}
	assert 'flush' !in drain(events)
	assert !execution_allowed()
}

fn commit_fixture(context &DependencyContext, _ &Repo, message &string, options &CommitOptions, encoding EncodingResolver) !string {
	borrowed_3 := '/repo/file'
	assert *message == 'message'
	assert options.amend && options.sign_off && options.run_hooks
	assert options.author == none && options.amend_target == none
	assert options.partial.len == 0 && options.stage.len == 0 && options.exclude.len == 0
	codec := encoding(&borrowed_3)!
	assert codec.decode('text'.bytes()) == 'text'
	record(context, 'commit')
	return 'id'
}

fn test_commit_default_options_and_utf8_resolver_are_preserved() {
	borrowed_4 := 'message'
	events := chan string{cap: 10}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, commit_with: commit_fixture })
	defer { repo.drop() }
	assert repo.commit(&borrowed_4, true, true)! == 'id'
	assert <-events == 'commit'
}

fn create_branch_fixture(_ &DependencyContext, _ &Repo, name &string, start ?string, checkout ?CheckoutOptions, overwrite bool, expected_tip ?string) !BranchCreationOutcome {
	assert *name == 'feature' && start == ?string('origin/main') && overwrite && expected_tip == ?string('old')
	assert checkout != none
	return BranchCreationOutcome{ checkout: CheckoutOutcomeConflicts{ files: ['conflicted'] }, created: BranchCreation{ tip: 'new', previous_tip: 'old' } }
}

fn test_branch_creation_returns_recorded_creation_even_with_restore_conflicts() {
	borrowed_5 := 'feature'
	events := chan string{cap: 10}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, create_branch_with: create_branch_fixture })
	defer { repo.drop() }
	result := repo.create_branch_recorded(&borrowed_5, 'origin/main', true, true, 'old')!
	assert result.tip == 'new' && result.previous_tip == ?string('old')
}

fn partial_fixture(context &DependencyContext, _ &Repo, relative &string, _ &PartialCommitFile, _ &TextEncoding) !PartialText {
	record(context, relative.clone())
	return PartialText{ text: 'selected', bom: true }
}

fn test_partial_preview_converts_path_and_projects_only_text() {
	events := chan string{cap: 10}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, preview_partial_commit: partial_fixture })
	defer { repo.drop() }
	assert repo.preview_partial_commit(&PartialCommitFile{ path: '/repo/source.txt' }, &TextEncoding{})! == 'selected'
	assert <-events == 'source.txt'
	if _ := repo.preview_partial_commit(&PartialCommitFile{ path: '/outside' }, &TextEncoding{}) {
		assert false
	}
	assert events.len == 0
}

fn test_missing_imported_engines_fail_explicitly_and_restore_scope() {
	events := chan string{cap: 10}
	mut repo := fixture(events)
	defer { repo.drop() }
	repo.set_execution_allowed(true)
	if _ := repo.status() {
		assert false
	} else {
		assert err.msg().contains('status::status is unavailable')
	}
	assert !execution_allowed()
}

fn tmp_repo() !string {
	root := os.join_path(os.temp_dir(), 'openidea-vcsrepo-' + rand.uuid_v4())
	os.mkdir(root)!
	init(&root)!
	return root
}

fn git_at(path &string, args []string) !string {
	cli := gitcli.Repository{ root: path.clone(), execution_allowed: true }
	input := []u8{}
	output := gitcli.run(&cli, &args, &input)!
	return output.stdout_str()
}

fn test_native_repository_queries_and_binary_index_content() {
	borrowed_6 := 'Tester'
	borrowed_7 := 'tester@example.test'
	borrowed_8 := 'test.boolean'
	borrowed_9 := 'test.absent'
	borrowed_10 := 'test.absent'
	borrowed_11 := 'missing'
	borrowed_12 := 'HEAD'
	borrowed_13 := ''
	borrowed_14 := 'HEAD'
	borrowed_15 := 'directory'
	borrowed_16 := 'HEAD'
	borrowed_17 := 'HEAD'
	root := tmp_repo()!
	defer { os.rmdir_all(root) or {} }
	mut found := discover(&root)!
	assert found.values.len == 1
	mut repo := found.values[0].clone()
	defer {
		repo.drop()
		found.values[0].drop()
	}
	repo.set_user_identity(&borrowed_6, &borrowed_7, false)!
	_ = git_at(&root, ['config', 'test.boolean', 'yes'])!
	assert repo.config_get_bool(&borrowed_8)!.values == [true]
	assert repo.config_get_bool(&borrowed_9)!.values.len == 0
	assert repo.config_get(&borrowed_10)!.values.len == 0
	file := os.join_path(root, 'binary.bin')
	os.write_file_array(file, [u8(0), 1, 2, 255])!
	os.mkdir(os.join_path(root, 'directory'))!
	os.write_file(os.join_path(root, 'directory', 'text.txt'), 'hello\n')!
	_ = git_at(&root, ['add', '.'])!
	_ = git_at(&root, ['commit', '-m', 'initial'])!
	assert repo.file_bytes_at(&file, none)!.values == [[u8(0), 1, 2, 255]]
	assert repo.file_bytes_at(&file, ':0')!.values == [[u8(0), 1, 2, 255]]
	assert repo.file_bytes_at(&borrowed_11, none)!.values.len == 0
	assert repo.file_mode_at(&file, none)!.values == ['100644']
	assert repo.file_mode_at(&file, 'WT')!.values == ['100644']
	children := repo.revision_children(&borrowed_12, &borrowed_13)!
	assert 'directory/' in children && 'binary.bin' in children
	assert repo.revision_children(&borrowed_14, &borrowed_15)! == ['directory/text.txt']
	assert repo.revision_files(&borrowed_16)! == ['binary.bin', 'directory/text.txt']
	assert repo.log_users()! == ['Tester <tester@example.test>']
	assert repo.log_details(&borrowed_17)!.signature == 'N'
	assert !repo.is_shallow()!
	assert repo.metadata_dirs()!.len == 2
	assert repo.root() == root
	assert !repo.is_stale()
	assert !execution_allowed()
}

fn test_boolean_config_errors_are_not_reported_as_absence() {
	borrowed_18 := 'test.boolean'
	root := tmp_repo()!
	defer { os.rmdir_all(root) or {} }
	mut repo := new_repository(root.clone(), os.join_path(root, '.git'), os.join_path(root, '.git'), Dependencies{})
	defer { repo.drop() }
	_ = git_at(&root, ['config', 'test.boolean', 'garbage'])!
	if _ := repo.config_get_bool(&borrowed_18) {
		assert false
	} else {
		assert err.msg().contains('bad boolean')
	}
	assert !execution_allowed()
}

fn test_working_tree_patch_rejects_invalid_revision_before_git_execution() {
	events := chan string{cap: 10}
	mut repo := fixture(events)
	defer { repo.drop() }
	for revision in ['', '--ext-diff', 'bad\x00revision'] {
		if _ := repo.working_tree_patch(none, revision, 1000, no_cancel) {
			assert false
		} else {
			assert err.msg() == 'invalid revision'
		}
	}
	assert !execution_allowed()
}

fn test_signature_cache_expiry_and_generation() {
	borrowed_19 := 'id'
	borrowed_20 := 'id'
	borrowed_21 := 'id'
	events := chan string{cap: 10}
	mut repo := fixture(events)
	defer { repo.drop() }
	now := time.sys_mono_now()
	signatures := {
		'id': LogSignature{ code: 'G' }
	}
	repo.store_signatures(0, now, &signatures)
	assert repo.cached_signature(&borrowed_19, now) != none
	assert repo.cached_signature(&borrowed_20, now + u64(60 * time.second)) == none
	repo.invalidate_log_signatures()
	repo.store_signatures(0, now, &signatures)
	assert repo.cached_signature(&borrowed_21, now) == none
}

fn partial_patch_fixture(context &DependencyContext, _ &Repo, path &string, before &string, after &string, selected &[]int) string {
	assert *path == 'file' && *before == 'old\r\n' && *after == 'new\n'
	assert *selected == [0]
	record(context, 'partial')
	return 'patch'
}

fn stage_patch_fixture(context &DependencyContext, _ &Repo, patch &string, encoding EncodingResolver) ! {
	borrowed_22 := 'file'
	assert *patch == 'patch'
	codec := encoding(&borrowed_22)!
	assert codec.decode('text'.bytes()) == 'text'
	record(context, 'stage')
}

fn test_formatted_staging_preserves_stale_guard_normalization_and_selection() {
	borrowed_23 := '/repo/file'
	borrowed_24 := 'old\n'
	borrowed_25 := 'new\n'
	borrowed_26 := '/repo/file'
	borrowed_27 := 'stale'
	borrowed_28 := 'new\n'
	events := chan string{cap: 30}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events, base: true }, blob: blob_fixture, line_diff: line_diff_fixture, partial_patch: partial_patch_fixture, stage_patch: stage_patch_fixture })
	defer { repo.drop() }
	repo.stage_formatted_text(&borrowed_23, &borrowed_24, &borrowed_25, &TextEncoding{})!
	assert drain(events) == ['blob:file::0', 'diff:old\r\n:new\n', 'partial', 'stage']
	if _ := repo.stage_formatted_text(&borrowed_26, &borrowed_27, &borrowed_28, &TextEncoding{}) {
		assert false
	} else {
		assert err.msg() == 'The selected index text changed'
	}
	assert drain(events) == ['blob:file::0']
}

fn sides_fixture(context &DependencyContext, _ &Repo) !MergeSides {
	if context is Fixture {
		return MergeSides{ operation: 'rebase', reversed: context.reversed, branch: 'feature' }
	}
	return MergeSides{}
}

fn conflict_blob_fixture(context &DependencyContext, _ &Repo, path &string, revision &string) !Maybe[[]u8] {
	assert *path == 'file'
	if context is Fixture {
		if context.binary && *revision == ':2' { return some([u8(0), 10]) }
		if !context.base && *revision == ':3' { return Maybe[[]u8]{} }
	}
	return some(match *revision {
		':1' { 'base'.bytes() }
		':2' { 'ours'.bytes() }
		':3' { 'theirs'.bytes() }
		else { panic('unexpected revision') }
	})
}

fn merge_file_fixture(context &DependencyContext, _ &Repo, ours &string, base &string, theirs &string) !string {
	record(context, 'merge:${*ours}:${*base}:${*theirs}')
	return 'merged'
}

fn test_merge_versions_reverses_rebase_sides_and_distinguishes_binary_absence() {
	borrowed_29 := '/repo/file'
	borrowed_30 := '/repo/file'
	borrowed_31 := '/repo/file'
	events := chan string{cap: 30}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events, base: true, reversed: true }, merge_sides: sides_fixture, blob: conflict_blob_fixture, merge_file: merge_file_fixture })
	defer { repo.drop() }
	versions := repo.merge_versions(&borrowed_29, &TextEncoding{})!
	assert versions.ours == ?string('theirs') && versions.theirs == ?string('ours')
	assert versions.base == ?string('base') && versions.merged == ?string('merged')
	assert <-events == 'merge:theirs:base:ours'
	mut binary := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events, base: true, binary: true }, merge_sides: sides_fixture, blob: conflict_blob_fixture, merge_file: merge_file_fixture })
	defer { binary.drop() }
	b := binary.merge_versions(&borrowed_30, &TextEncoding{})!
	assert b.binary && b.ours == none && b.base == none && b.theirs == none && b.merged == none
	assert events.len == 0
	mut absent := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, merge_sides: sides_fixture, blob: conflict_blob_fixture, merge_file: merge_file_fixture })
	defer { absent.drop() }
	a := absent.merge_versions(&borrowed_31, &TextEncoding{})!
	assert !a.binary && a.theirs == none && a.ours == ?string('ours') && a.merged == none
	assert events.len == 0
}

fn tag_config_fixture(context &DependencyContext, _ &Repo, tags FetchTagsMode) ![]string {
	record(context, 'tag:' + tags.str())
	return ['test.policy=source']
}

fn preserve_begin_fixture(context &DependencyContext, _ &Repo, message &string) !Preservation {
	assert *message == 'Local changes saved before update'
	record(context, 'save')
	return Preservation{ id: 'saved' }
}

fn preserve_end_fixture(context &DependencyContext, _ &Repo, preservation &Preservation, success bool) ! {
	assert preservation.id == 'saved'
	record(context, 'restore:' + success.str())
	if context is Fixture {
		if context.invalidate { return error('restore failed') }
	}
}

fn checked_branch_fixture(context &DependencyContext, _ &Repo, branch &string, _ gitcli.Cancellation) ! {
	assert *branch == 'main'
	record(context, 'checked')
	if context is Fixture {
		if context.events.len >= 4 { return error_with_code('branch changed after saving', 47) }
	}
}

fn test_pull_rechecks_branch_and_restores_with_primary_error_precedence() {
	events := chan string{cap: 30}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events, invalidate: true }, pull_tag_config: tag_config_fixture, preserve_begin: preserve_begin_fixture, preserve_end: preserve_end_fixture, require_checked_out_branch: checked_branch_fixture })
	defer { repo.drop() }
	if _ := repo.pull_checked_branch_with_tags(false, 'main', .sync, no_cancel, no_output) {
		assert false
	} else {
		assert err.msg() == 'branch changed after saving'
		assert err.code() == 47
	}
	assert drain(events) == ['tag:sync', 'checked', 'save', 'checked', 'restore:false']
	assert !execution_allowed()
}

fn test_pull_project_update_command_options_and_tag_policy() {
	$if windows {
		return
	}
	root := tmp_repo()!
	defer { os.rmdir_all(root) or {} }
	capture := os.join_path(root, 'args.txt')
	script := os.join_path(root, 'git-fixture')
	os.write_file(script, '#!/bin/sh\nprintf "%s\\n" "$@" > "' + capture + '"\nexit 0\n')!
	os.chmod(script, 0o755)!
	events := chan string{cap: 30}
	mut repo := new_repository(root.clone(), os.join_path(root, '.git'), os.join_path(root, '.git'), Dependencies{ context: Fixture{ events: events }, pull_tag_config: tag_config_fixture, preserve_begin: preserve_begin_fixture, preserve_end: preserve_end_fixture })
	defer { repo.drop() }
	repo.set_execution_allowed(true)
	repo.set_git_executable(script)
	repo.pull_for_project_update(false, .sync, no_cancel, no_output)!
	args := os.read_file(capture)!.split_into_lines()
	assert 'test.policy=source' in args && 'submodule.recurse=false' in args
	assert '--no-recurse-submodules' in args && '--no-rebase' in args && '--ff' in args && '--prune' in args
	assert '--tags' !in args && '--rebase' !in args
	assert drain(events) == ['tag:sync', 'save', 'restore:true']
	assert !execution_allowed()
}

fn test_revision_directory_names_decode_invalid_utf8_lossily() {
	$if windows {
		return
	}
	root := tmp_repo()!
	defer { os.rmdir_all(root) or {} }
	invalid := os.join_path(root, 'bad-' + [u8(0xff)].bytestr())
	unicode := os.join_path(root, 'normal-Юникод.txt')
	os.write_file(invalid, 'invalid filename')!
	os.write_file(unicode, 'Unicode filename')!
	_ = git_at(&root, ['-c', 'user.name=Tester', '-c', 'user.email=tester@example.test', 'add',
		'.'])!
	_ = git_at(&root, ['-c', 'user.name=Tester', '-c', 'user.email=tester@example.test', 'commit',
		'-m', 'filenames'])!
	mut repo := new_repository(root.clone(), os.join_path(root, '.git'), os.join_path(root, '.git'), Dependencies{})
	defer { repo.drop() }
	head := 'HEAD'
	directory := ''
	assert repo.revision_files(&head)! == ['bad-�', 'normal-Юникод.txt']
	assert repo.revision_children(&head, &directory)! == ['bad-�', 'normal-Юникод.txt']
}

fn resume_fixture(context &DependencyContext, _ &Repo, args &[]string, action EmptyCherryPickAction, cancel gitcli.Cancellation, _ gitcli.TextConsumer) !u32 {
	assert action == .skip
	assert !cancel()
	record(context, 'resume:' + args.join(' '))
	return 3
}

fn continue_fixture(context &DependencyContext, repo &Repo, stage bool, action EmptyCherryPickAction, cancel gitcli.Cancellation, output gitcli.TextConsumer, resume ResumeOperation) !u32 {
	record(context, 'continue:' + stage.str())
	args := ['cherry-pick', '--continue']
	value := resume(repo, &args, action, cancel, output)!
	record(context, 'continued')
	return value
}

fn skip_fixture(context &DependencyContext, repo &Repo, action EmptyCherryPickAction, cancel gitcli.Cancellation, output gitcli.TextConsumer, resume ResumeOperation) !u32 {
	record(context, 'skip')
	args := ['cherry-pick', '--skip']
	value := resume(repo, &args, action, cancel, output)!
	record(context, 'skipped')
	return value
}

fn test_continue_and_skip_retain_imported_callback_lifecycle_and_defaults() {
	events := chan string{cap: 30}
	mut repo := new_repository('/repo', '/repo/.git', '/repo/.git', Dependencies{ context: Fixture{ events: events }, continue_op: continue_fixture, skip_op: skip_fixture, resume: resume_fixture })
	defer { repo.drop() }
	repo.continue_operation(no_cancel, no_output)!
	repo.stage_and_continue(no_cancel, no_output)!
	repo.skip_operation(no_cancel, no_output)!
	assert drain(events) == ['continue:false', 'resume:cherry-pick --continue', 'continued',
		'continue:true', 'resume:cherry-pick --continue', 'continued', 'skip',
		'resume:cherry-pick --skip', 'skipped']
}

fn test_stash_guard_serializes_linked_worktrees_and_retains_lock_file() {
	$if windows {
		return
	}
	root := tmp_repo()!
	defer { os.rmdir_all(root) or {} }
	_ = git_at(&root, ['-c', 'user.name=Tester', '-c', 'user.email=tester@example.test', 'commit',
		'--allow-empty', '-m', 'initial'])!
	linked := os.join_path(root, 'linked')
	_ = git_at(&root, ['worktree', 'add', '-q', '-b', 'linked', linked])!
	mut found := discover(&linked)!
	assert found.values.len == 1
	mut repo := found.values[0].clone()
	defer {
		repo.drop()
		found.values[0].drop()
	}
	folders := repo.metadata_dirs()!
	assert folders[0] != folders[1]
	assert folders[1] == os.join_path(root, '.git')
	lock_path := os.join_path(folders[1], 'openidea-stash.lock')
	mut guard := repo.lock_stashes()!
	assert os.is_file(lock_path)
	mut contender := os.open_file(lock_path, 'a+', 0o644)!
	defer { contender.close() }
	$if !windows {
		assert C.flock(contender.fd, C.LOCK_EX | C.LOCK_NB) != 0
	}
	guard.drop()
	guard.drop()
	assert os.is_file(lock_path)
	$if !windows {
		assert C.flock(contender.fd, C.LOCK_EX | C.LOCK_NB) == 0
		assert C.flock(contender.fd, C.LOCK_UN) == 0
	}
}

fn test_native_branch_identity_ignores_same_named_tags_and_rejects_detached_head() {
	root := tmp_repo()!
	defer { os.rmdir_all(root) or {} }
	_ = git_at(&root, ['-c', 'user.name=Tester', '-c', 'user.email=tester@example.test', 'commit',
		'--allow-empty', '-m', 'initial'])!
	_ = git_at(&root, ['branch', '-M', 'main'])!
	_ = git_at(&root, ['tag', 'main'])!
	_ = git_at(&root, ['config', 'branch.main.remote', 'origin'])!
	mut repo := new_repository(root.clone(), os.join_path(root, '.git'), os.join_path(root, '.git'), Dependencies{})
	defer { repo.drop() }
	branch := 'main'
	assert repo.head()!.branch == ?string('main')
	native_require_checked_out_branch(&EmptyContext{}, &repo, &branch, no_cancel)!
	assert native_pull_tag_config(&EmptyContext{}, &repo, .sync)! == [
		'fetch.pruneTags=true',
		'remote.origin.pruneTags=true',
	]
	_ = git_at(&root, ['checkout', '-q', '--detach', 'HEAD'])!
	assert repo.head()!.branch == none
	if _ := native_require_checked_out_branch(&EmptyContext{}, &repo, &branch, no_cancel) {
		assert false
	} else {
		assert err.msg() == "Branch 'main' is no longer checked out"
	}
	assert !execution_allowed()
}
