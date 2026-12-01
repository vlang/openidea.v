module vcscommands

import sync.arc
import encoding.hex
import os
import time

struct TraceState {
mut:
	calls           []RepoRequest
	replies         map[string]RepoReply
	errors          map[string]IdeError
	messages        []CommitMessages
	signals         []WatchSignal
	output_lines    []string
	sequences       map[string][]RepoReply
	cancelled_calls []RepoOp
	cancel_on       []RepoOp
	block_on        []RepoOp
	prompts         []RebaseEditorPrompt
}

struct Trace implements Drop {
	gate chan TraceState
}

fn (mut t Trace) drop() {
	state := <-t.gate
	consume_trace(state)
	t.gate.close()
}

fn consume_trace(state TraceState) { _ = state.calls.len }

struct TestContext implements Drop {
mut:
	trace arc.Arc[Trace]
}

fn (mut c TestContext) drop() { c.trace.drop() }

fn (c &TestContext) call(q &RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	mut state := <-c.trace.get().gate
	state.calls << q.clone()
	key := '${q.op}|${q.root}'
	selected := if key in state.replies || key in state.errors || key in state.sequences {
		key.clone()
	} else {
		q.op.str()
	}
	if token.is_cancelled() { state.cancelled_calls << q.op }
	cancel_now := q.op in state.cancel_on
	block_now := q.op in state.block_on
	mut failures := []IdeError{}
	if selected in state.errors { failures << state.errors[selected].clone() }
	mut replies := []RepoReply{}
	if selected in state.sequences && state.sequences[selected].len > 0 {
		replies << state.sequences[selected][0].clone()
		state.sequences[selected] = state.sequences[selected][1..].clone()
	} else if selected in state.replies {
		replies << state.replies[selected].clone()
	}
	if q.op == .watch_commit_messages { state.signals << q.watch_signal }
	c.trace.get().gate <- state
	if cancel_now { token.cancel() }
	if block_now {
		for !token.is_cancelled() { time.sleep(time.millisecond) }
	}
	if failures.len > 0 { return failures[0].clone() }
	if q.op in [.begin_recorded, .end_recorded, .begin_disk_sync, .end_disk_sync, .begin_shelf_batch,
		.end_shelf_batch, .refresh_repositories, .emit_vcs_changed, .reload_ignore_rules,
		.ensure_ignored, .watch_close, .enable_log_index, .set_execution_allowed, .editor_register,
		.editor_reply, .rebase_editor_answer, .rebase_editor_finish] {
		return RepoReply{}
	}
	if replies.len == 0 { return failure(.unavailable, 'fixture has no ${q.op} answer'.to_owned()) }
	if q.op in [.push_with, .fetch_in_background, .clone_repo] {
		output.send('progress'.to_owned()) or { return err }
	}
	if token.is_cancelled() { return failure(.cancelled, 'fixture cancelled'.to_owned()) }
	return replies[0].clone()
}

fn fixture(repositories []Repo) (Host, arc.Arc[Trace]) {
	gate := chan TraceState{cap: 1}
	gate <- TraceState{}
	owner := arc.new(Trace{ gate: gate })
	services := new_services(TestContext{ trace: owner.clone() })
	host := new(HostConfig{ services: services, local_data_dir: '/data'.to_owned() })
	host.add_project(ProjectConfig{ root: '/project'.to_owned(), window: 'main'.to_owned(), trusted: true, repositories: repositories, primary: '/project' })
	return host, owner
}

fn reply(owner &arc.Arc[Trace], key string, value RepoReply) {
	mut state := <-owner.get().gate
	state.replies[key] = value
	owner.get().gate <- state
}

fn fail(owner &arc.Arc[Trace], key string, message string) {
	mut state := <-owner.get().gate
	state.errors[key] = IdeError{ kind: .invalid_input, message: message }
	owner.get().gate <- state
}

fn calls(owner &arc.Arc[Trace]) []RepoRequest {
	state := <-owner.get().gate
	copy := state.calls.clone()
	owner.get().gate <- state
	return copy
}

fn clear_calls(owner &arc.Arc[Trace]) {
	mut state := <-owner.get().gate
	state.calls = []RepoRequest{}
	owner.get().gate <- state
}

fn roots() []Repo {
	return [Repo{ root: '/project'.to_owned() }, Repo{ root: '/project/nested'.to_owned() }]
}

fn kinds(owner &arc.Arc[Trace]) []RepoOp { return calls(owner).map(it.op) }

fn test_uri_validation_and_suffix() {
	target := '{"repo":"/repo","revision":"HEAD~2","path":"src/é.v"}'.to_owned()
	uri := 'git-revision:${hex.encode(target.bytes())}/display/ignored'
	parsed := parse_revision_target(&uri) or { panic(err) }
	assert parsed.repo == '/repo' && parsed.path == 'src/é.v' && parsed.revision == 'HEAD~2'
	for invalid in ['http:1234', 'git-revision:a'.to_owned(), 'git-revision:gg'.to_owned(),
		'git-revision:'.to_owned(), 'git-revision:'.to_owned() + 'a'.repeat(32770),
		'git-revision:'.to_owned() + hex.encode('{"repo":4,"revision":"a","path":"b"}'.bytes()),
		'git-revision:'.to_owned() + hex.encode([u8(255)])] {
		if result := parse_revision_target(&invalid) {
			assert false, 'accepted invalid target ${result}'.to_owned()
		}
	}
}

fn test_revision_document_encoding_absence_and_bom() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'resolve_encoding'.to_owned(), RepoReply{ found: true, charset: 'UTF-8' })
	reply(&owner, 'file_bytes_at'.to_owned(), RepoReply{
		found: true
		bytes: [
			u8(0xef),
			0xbb,
			0xbf,
			`x`,
		]
	})
	reply(&owner, 'file_at'.to_owned(), RepoReply{ maybe_text: some('x'.to_owned()) })
	reply(&owner, 'detect_language'.to_owned(), RepoReply{ language: 'v' })
	target := '{"repo":"/project","revision":"HEAD","path":"x.v"}'
	uri := 'git-revision:${hex.encode(target.bytes())}/x.v'
	doc := revision_virtual_document(&h, 'main'.to_owned(), &uri, 'utf8'.to_owned()) or { panic(err) }
	assert doc.text == 'x' && doc.title == 'x.v' && doc.has_bom && doc.encoding == 'utf-8' && doc.can_reload_encoding
	assert doc.description or { '' } == '/project · HEAD'
	reply(&owner, 'file_bytes_at'.to_owned(), RepoReply{ found: false })
	if _ := revision_virtual_document(&h, 'main'.to_owned(), &uri, 'utf8'.to_owned()) {
		assert false
	}
}

fn test_external_log_path_components_and_exact_root_access() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	h.add_external_repo('log'.to_owned(), Repo{ root: '/repo'.to_owned() })
	h.add_external_repo('log'.to_owned(), Repo{ root: '/repo/nested'.to_owned() })
	chosen := external_log_of(&h, 'log'.to_owned(), '/repo//./nested/x'.to_owned()) or { panic('missing'.to_owned()) }
	assert chosen.root == '/repo/nested'
	assert external_log_of(&h, 'log'.to_owned(), '/repo-other/x'.to_owned()) == none
	mut direct := new_log_access(&h, 'log'.to_owned(), '/repo/./nested/'.to_owned())
	defer { direct.drop() }
	assert direct.external.len == 1
	mut prefix := new_log_access(&h, 'log'.to_owned(), '/repo/nested/x'.to_owned())
	defer { prefix.drop() }
	assert prefix.external.len == 0
	h.add_external_repo('main'.to_owned(), Repo{ root: '/project'.to_owned() })
	mut project := new_log_access(&h, 'main'.to_owned(), '/project'.to_owned())
	defer { project.drop() }
	assert project.external.len == 0 && project.project.len == 1
}

fn test_grouping_nested_root_belongs_to_parent_and_preserves_first_selection() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	mut p := h.project('main'.to_owned()) or { panic(err) }
	defer { p.drop() }
	paths := ['/project/nested/a'.to_owned(), '/project/b'.to_owned(), '/project/nested'.to_owned(),
		'/outside'.to_owned()]
	groups := group_paths(&p, &paths)
	assert groups.len == 2 && groups[0].repo.root == '/project/nested' && groups[1].repo.root == '/project'
	assert groups[1].paths == ['/project/b', '/project/nested'.to_owned()]
	reply(&owner, 'stage'.to_owned(), RepoReply{})
	vcs_stage(&h, 'main'.to_owned(), paths.clone()) or { panic(err) }
	selected := calls(&owner).filter(it.op == .stage)
	assert selected.len == 2 && selected[0].paths == ['/project/nested/a']
	assert kinds(&owner) == [.begin_recorded, .stage, .end_recorded, .begin_recorded, .stage,
		.end_recorded]
}

fn test_trust_domain_and_request_scopes() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	assert command_descriptors().len == 141
	h.add_project(ProjectConfig{ root: '/project', window: 'restricted', repositories: roots() })
	authorize_command(&h, 'restricted'.to_owned(), 'vcs_roots'.to_owned()) or { panic(err) }
	if _ := authorize_command(&h, 'restricted'.to_owned(), 'vcs_save_staged_text'.to_owned()) {
		assert false
	}
	mut a := h.begin_project_request('main'.to_owned(), 1)
	defer { a.drop() }
	mut b := h.begin_project_read_request('main'.to_owned(), 2)
	defer { b.drop() }
	mut c := h.begin_request(3)
	defer { c.drop() }
	h.close_project('main'.to_owned())
	assert a.is_cancelled() && b.is_cancelled() && !c.is_cancelled()
	h.end_request(1)
	h.end_request(2)
	h.end_request(3)
	assert h.active_requests() == 0
}

fn test_request_cleanup_on_backend_failure_and_owned_arguments() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	fail(&owner, 'check_incoming_refs'.to_owned(), 'network'.to_owned())
	if _ := vcs_check_incoming(&h, 'main'.to_owned(), '/project'.to_owned(), u64(1) << 55) {
		assert false
	}
	assert h.active_requests() == 0
	seen := calls(&owner).last()
	assert seen.cancel_scope == .project_execution && seen.token_id == u64(1) << 55
}

fn test_patch_mapping_ancestor_base_and_explicit_empty_override() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	mut p := h.project('main'.to_owned()) or { panic(err) }
	defer { p.drop() }
	reply(&owner, 'mapped_patch_new'.to_owned(), RepoReply{ mapped_patch: MappedPatch{} })
	empty := []PatchPathMapping{}
	mapped_patch(&p, none, '/'.to_owned(), 'patch'.to_owned(), none, &empty) or { panic(err) }
	for bad in ['relative', '/elsewhere'.to_owned()] {
		if _ := mapped_patch(&p, none, bad, 'patch'.to_owned(), none, &empty) {
			assert false
		}
	}
	reply(&owner, 'project_patch_discover'.to_owned(), RepoReply{})
	reply(&owner, 'discover_patch_directories'.to_owned(), RepoReply{})
	reply(&owner, 'patch_preview'.to_owned(), RepoReply{ patch_files: [PatchFile{ path: 'raw' }] })
	clear_calls(&owner)
	explicit := vcs_patch_preview(&h, 'main'.to_owned(), none, 'patch'.to_owned(), none, ?[]PatchPathMapping([]PatchPathMapping{})) or { panic(err) }
	assert explicit.placements != none && RepoOp.mapped_patch_new in kinds(&owner) && RepoOp.patch_preview !in kinds(&owner)
	clear_calls(&owner)
	absent := vcs_patch_preview(&h, 'main'.to_owned(), none, 'patch'.to_owned(), none, none) or { panic(err) }
	assert absent.files[0].path == 'raw' && absent.placements == none && RepoOp.patch_preview in kinds(&owner)
}

fn test_mapped_patch_rejects_invalid_destinations_before_apply() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'mapped_patch_new'.to_owned(), RepoReply{ mapped_patch: MappedPatch{ placements: [PatchPlacement{ path: 'a', error: 'bad target' }] } })
	if _ := vcs_apply_mapped_patch(&h, 'main'.to_owned(), none, none, 'p'.to_owned(), none, []PatchPathMapping{}) {
		assert false
	}
	assert RepoOp.patch_group_apply !in kinds(&owner)
}

fn test_patch_groups_continue_and_keep_one_disk_scope() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	mut p := h.project('main'.to_owned()) or { panic(err) }
	defer { p.drop() }
	reply(&owner, 'patch_group_apply|/project'.to_owned(), RepoReply{ apply_outcome: ApplyOutcome{ applied: ['a'], conflicts: ['c'] } })
	fail(&owner, 'patch_group_apply|/project/nested'.to_owned(), 'failed group'.to_owned())
	outcome := apply_patch_groups(&p, [PatchGroup{ root: '/project' },
		PatchGroup{ root: '/project/nested' }, PatchGroup{ root: '/project' }], false) or { panic(err) }
	assert outcome.outcome.applied == ['a', 'a'.to_owned()] && outcome.outcome.conflicts == [
		'c',
		'c'.to_owned(),
	]
	assert outcome.failures.len == 1 && outcome.failures[0].root == '/project/nested'
	assert outcome.conflicted_repositories == ['/project', '/project'.to_owned()]
	assert kinds(&owner) == [.begin_disk_sync, .patch_group_apply, .patch_group_apply,
		.patch_group_apply, .end_disk_sync]
}

fn test_shelf_batch_uuid_normalization_and_invalid_noop() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	mut p := h.project('main'.to_owned()) or { panic(err) }
	defer { p.drop() }
	none_batch := with_shelf_batch(&p, 'bad'.to_owned()) or { panic(err) }
	assert !none_batch.is_some() && calls(&owner).len == 0
	batch := with_shelf_batch(&p, 'urn:uuid:ABCDEF00-1234-5678-9ABC-DEF012345678'.to_owned()) or { panic(err) }
	assert batch.values[0] == 'abcdef00-1234-5678-9abc-def012345678'
	finish_batch_scope(&p, &batch)
	seen := calls(&owner)
	assert seen[0].batch_base == '/project' && seen[1].op == .end_shelf_batch
}

fn test_background_fetch_errors_and_report_policy() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	report := FetchReport{
		remotes: [FetchRemoteResult{ remote: 'a' },
			FetchRemoteResult{ remote: 'b', error: IdeError{ kind: .io, message: 'fetch failed' } }]
	}
	reply(&owner, 'fetch_in_background'.to_owned(), RepoReply{ fetch_report: report.clone() })
	out := Output(DiscardOutput{})
	if _ := vcs_remote(&h, 'main'.to_owned(), none, 7, RemoteOpFetch{ background: true, skip_remotes: ['skip'] }, out, none) {
		assert false
	}
	assert h.active_requests() == 0
	result := vcs_remote(&h, 'main'.to_owned(), none, 8, RemoteOpFetch{ background: true, report: true }, DiscardOutput{}, none) or { panic(err) }
	assert result.is_some()
	value := result.values[0]
	assert value is RemoteOpReportFetch
	if value is RemoteOpReportFetch {
		assert value.value.remotes.len == 2
	}
}

struct RejectOutput {}

fn (_ RejectOutput) send(_ string) ! { return error('closed UI'.to_owned()) }

fn test_remote_progress_receiver_failure_is_ignored() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'push_with'.to_owned(), RepoReply{ push_report: PushReport{ remote: 'origin' } })
	r := vcs_remote(&h, 'main'.to_owned(), none, 5, RemoteOpPush{ force: true, no_verify: true }, RejectOutput{}, none) or { panic(err) }
	assert r.is_some() && h.active_requests() == 0
	reply(&owner, 'clone_repo'.to_owned(), RepoReply{})
	vcs_clone(&h, 6, 'url'.to_owned(), '/destination'.to_owned(), none, RejectOutput{}) or { panic(err) }
	assert h.active_requests() == 0
	seen := calls(&owner).filter(it.op == .push_with)[0]
	assert seen.push_options.force && seen.push_options.no_verify
}

fn test_operation_result_counts_and_stale_rebase_guard() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'continue_operation_with'.to_owned(), RepoReply{ count: 2 })
	r := vcs_operation(&h, 'main'.to_owned(), none, 1, GitOperationStageAndContinue{}, DiscardOutput{}) or { panic(err) }
	result := r.values[0]
	assert result is GitOperationResultEmptyCherryPicks
	if result is GitOperationResultEmptyCherryPicks {
		assert result.empty_cherry_picks == 2 && result.action == .skip
	}
	reply(&owner, 'branch_info'.to_owned(), RepoReply{ branch_info: BranchInfo{} })
	clear_calls(&owner)
	if _ := vcs_operation(&h, 'main'.to_owned(), none, 2, GitOperationAbort{ expected_rebase: RebaseState{} }, DiscardOutput{}) {
		assert false
	}
	assert kinds(&owner) == [.begin_recorded, .branch_info, .end_recorded] && h.active_requests() == 0
}

fn test_root_metadata_main_worktree_wins_and_restricted_remotes_stay_unknown() {
	repo_list := [Repo{ root: '/project/linked' }, Repo{ root: '/project' }]
	mut h, mut owner := fixture(repo_list)
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'metadata_dirs|/project'.to_owned(), RepoReply{ metadata: MetadataDirs{ git_dir: '/git', common_dir: '/git' } })
	reply(&owner, 'metadata_dirs|/project/linked'.to_owned(), RepoReply{ metadata: MetadataDirs{ git_dir: '/git/worktrees/linked', common_dir: '/git' } })
	reply(&owner, 'head'.to_owned(), RepoReply{ head: 'main', head_commit: 'abc' })
	reply(&owner, 'operation'.to_owned(), RepoReply{})
	reply(&owner, 'is_shallow'.to_owned(), RepoReply{ flag: true })
	reply(&owner, 'uses_lfs'.to_owned(), RepoReply{ flag: true })
	reply(&owner, 'uninitialized_submodules'.to_owned(), RepoReply{ texts: ['sub'] })
	reply(&owner, 'has_remotes'.to_owned(), RepoReply{ flag: true })
	got := vcs_roots(&h, 'main'.to_owned()) or { panic(err) }
	assert got.len == 2 && got[0].root == '/project' && got[1].branch_root == '/project'
	h.add_project(ProjectConfig{ root: '/project', window: 'main', repositories: roots(), trusted: false })
	clear_calls(&owner)
	restricted := vcs_roots(&h, 'main'.to_owned()) or { panic(err) }
	assert restricted[0].has_remotes == none && RepoOp.has_remotes !in kinds(&owner)
}

fn test_unshelve_prevalidates_every_repository_and_keeps_conflicted_paths() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'shelf_selections'.to_owned(), RepoReply{
		shelf_selections: [
			ShelfSelection{ repo: '/project' },
			ShelfSelection{ repo: '/outside' },
		]
	})
	if _ := vcs_unshelve(&h, 'main'.to_owned(), 'id'.to_owned(), true, none) {
		assert false
	}
	assert RepoOp.shelf_selection_apply !in kinds(&owner)
	reply(&owner, 'shelf_selections'.to_owned(), RepoReply{ shelf_selections: [ShelfSelection{ repo: '/project' }] })
	reply(&owner, 'shelf_selection_apply'.to_owned(), RepoReply{ apply_outcome: ApplyOutcome{ applied: ['a'], conflicts: ['b'] } })
	got := vcs_unshelve(&h, 'main'.to_owned(), 'id'.to_owned(), true, none) or { panic(err) }
	assert got.conflicts == ['b'] && RepoOp.shelf_delete_paths !in kinds(&owner)
}

fn test_ignore_refresh_runs_on_failure_after_disk_scope() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	fail(&owner, 'add_to_ignore'.to_owned(), 'write denied'.to_owned())
	if _ := vcs_add_to_ignore(&h, 'main'.to_owned(), ['/project/a'], .gitignore) {
		assert false
	}
	assert kinds(&owner) == [.begin_disk_sync, .add_to_ignore, .end_disk_sync, .reload_ignore_rules,
		.emit_vcs_changed]
}

fn test_worktree_warnings_do_not_repeat_successful_checkout() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	script := os.join_path(os.vtmp_dir(), 'openidea_vcs_setup_${os.getpid()}.sh'.to_owned())
	os.write_file(script, 'exit 0'.to_owned()) or { panic(err) }
	defer { os.rm(script) or {} }
	reply(&owner, 'add_worktree'.to_owned(), RepoReply{})
	fail(&owner, 'copy_worktree_config'.to_owned(), 'copy failed'.to_owned())
	reply(&owner, 'worktree_setup'.to_owned(), RepoReply{ setup_warning: 'setup warned' })
	got := vcs_add_worktree(&h, 'main'.to_owned(), none, '../new'.to_owned(), 'HEAD'.to_owned(), none, true, WorktreeSetup{ script: script.clone(), request: 19 }) or { panic(err) }
	assert got.copy_warning or { '' } == 'copy failed' && got.setup_warning or { '' } == 'setup warned'
	seen := kinds(&owner)
	assert seen.filter(it == .add_worktree).len == 1 && seen.last() == .refresh_repositories
	assert h.active_requests() == 0
}

fn test_staged_text_byte_limit_precedes_project_lookup() {
	mut h := new(HostConfig{})
	defer { h.drop() }
	text := 'x'.repeat(int(read_only_threshold) + 1)
	if _ := vcs_save_staged_text(&h, 'absent'.to_owned(), '/a'.to_owned(), 'v'.to_owned(), text) {
		assert false
	} else {
		assert err is IdeError
		if err is IdeError {
			assert err.kind == .invalid_input
		}
	}
}

fn test_pending_patch_joins_present_diffs_in_source_order() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'pending_changes'.to_owned(), RepoReply{
		pending_changes: [
			PendingChange{ diff: 'a' },
			PendingChange{},
			PendingChange{ diff: 'b' },
		]
	})
	result := vcs_pending_patch(&h, 'main'.to_owned(), none, CommitOptions{}) or { panic(err) }
	assert result == 'ab'
	seen := calls(&owner).last()
	assert seen.pending_limit == 1 << 20 && seen.encoding_policy == .current
}

fn test_missing_imports_fail_and_context_owner_expires() {
	mut h, mut owner := fixture(roots())
	weak := owner.downgrade()
	if _ := vcs_branches(&h, 'main'.to_owned(), none) {
		assert false
	}
	h.drop()
	assert owner.strong_count() == 1
	owner.drop()
	assert weak.upgrade() == none
	services := Services{}
	if _ := vcs_diff_hunks(&services, 'old'.to_owned(), 'new'.to_owned()) {
		assert false
	}
}

fn test_early_cancellation_is_consumed_once_bounded_and_expires() {
	mut h := new(HostConfig{})
	defer { h.drop() }
	h.cancel_request(7)
	mut first := h.begin_request(7)
	defer { first.drop() }
	assert first.is_cancelled() && h.active_requests() == 0
	mut second := h.begin_request(7)
	defer { second.drop() }
	assert !second.is_cancelled()
	h.end_request(7)
	for id in 0 .. 1034 { h.cancel_request(u64(id)) }
	mut old := h.begin_request(0)
	defer { old.drop() }
	assert !old.is_cancelled()
	h.end_request(0)
	mut recent := h.begin_request(1033)
	defer { recent.drop() }
	assert recent.is_cancelled()
	mut state := <-h.cell.get().state
	state.early = [EarlyCancellation{ id: 2000, at: i64(time.sys_mono_now()) - 121 * time.second }]
	h.cell.get().state <- state
	mut expired := h.begin_request(2000)
	defer { expired.drop() }
	assert !expired.is_cancelled()
	h.end_request(2000)
	h.cancel_request(3000)
	mut finished := h.begin_request(3001)
	defer { finished.drop() }
	h.end_request(3001)
	h.cancel_request(3001)
	assert !finished.is_cancelled()
}

fn test_scoped_requests_follow_auxiliary_owner_and_trust() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	h.set_owner('aux'.to_owned(), 'main'.to_owned())
	mut execution := h.begin_project_request('aux'.to_owned(), 30)
	defer { execution.drop() }
	mut read := h.begin_project_read_request('aux'.to_owned(), 31)
	defer { read.drop() }
	h.close_project('main'.to_owned())
	assert execution.is_cancelled() && read.is_cancelled()
	h.end_request(30)
	h.end_request(31)
	h.add_project(ProjectConfig{ root: '/project', window: 'main', trusted: false, repositories: roots() })
	mut restricted := h.begin_project_request('aux'.to_owned(), 32)
	defer { restricted.drop() }
	mut allowed := h.begin_project_read_request('aux'.to_owned(), 33)
	defer { allowed.drop() }
	assert restricted.is_cancelled() && !allowed.is_cancelled()
	mut p := h.project('aux'.to_owned()) or { panic(err) }
	defer { p.drop() }
	mut again := h.project('aux'.to_owned()) or { panic(err) }
	defer { again.drop() }
	assert p.config.root == '/project' && again.config.window == 'main'
	h.end_request(32)
	h.end_request(33)
}

fn test_recording_cleanup_uses_an_uncancelled_token() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'update_branches_with_tags'.to_owned(), RepoReply{})
	mut state := <-owner.get().gate
	state.cancel_on = [.update_branches_with_tags]
	owner.get().gate <- state
	if _ := vcs_update_branches(&h, 'main'.to_owned(), none, 40, ['main'], DiscardOutput{}, none) {
		assert false
	}
	seen := calls(&owner)
	assert seen.map(it.op) == [.begin_recorded, .update_branches_with_tags, .end_recorded]
	checked := <-owner.get().gate
	assert RepoOp.end_recorded !in checked.cancelled_calls
	owner.get().gate <- checked
	assert h.active_requests() == 0
}

fn wait_for_calls(owner &arc.Arc[Trace], op RepoOp, count int) {
	deadline := time.now().unix_milli() + 2000
	for calls(owner).filter(it.op == op).len < count {
		assert time.now().unix_milli() < deadline, 'timed out waiting for ${op}'
		time.sleep(2 * time.millisecond)
	}
}

fn receive_done(done chan string) string {
	select {
		value := <-done {
			return value
		}
		2 * time.second {
			panic('worker did not stop'.to_owned())
		}
	}
	return ''.to_owned()
}

fn incoming_worker(host Host, done chan string) {
	mut h := host
	defer { h.drop() }
	vcs_check_incoming(&h, 'main'.to_owned(), '/project'.to_owned(), 41) or {
		done <- err.msg()
		return
	}
	done <- ''.to_owned()
}

fn test_live_cancellation_reaches_blocked_imported_work() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'check_incoming_refs'.to_owned(), RepoReply{})
	mut state := <-owner.get().gate
	state.block_on = [.check_incoming_refs]
	owner.get().gate <- state
	done := chan string{cap: 1}
	spawn incoming_worker(h.clone(), done)
	wait_for_calls(&owner, .check_incoming_refs, 1)
	h.cancel_request(41)
	result := receive_done(done)
	assert result == 'fixture cancelled' && h.active_requests() == 0
	done.close()
}

struct RecordingMessages implements Drop {
mut:
	trace arc.Arc[Trace]
}

fn (mut s RecordingMessages) drop() { s.trace.drop() }

fn (s &RecordingMessages) send(message CommitMessages) ! {
	mut state := <-s.trace.get().gate
	state.messages << message
	s.trace.get().gate <- state
}

fn watch_worker(host Host, owner arc.Arc[Trace], done chan string) {
	mut h := host
	defer { h.drop() }
	vcs_watch_commit_messages(&h, 'main'.to_owned(), none, 42, RecordingMessages{ trace: owner }) or {
		done <- err.msg()
		return
	}
	done <- ''.to_owned()
}

fn messages(owner &arc.Arc[Trace]) []CommitMessages {
	state := <-owner.get().gate
	result := state.messages.clone()
	owner.get().gate <- state
	return result
}

fn notify_watch(owner &arc.Arc[Trace]) {
	state := <-owner.get().gate
	signals := state.signals.clone()
	owner.get().gate <- state
	for signal in signals { signal.notify() }
}

fn test_commit_message_watcher_deduplicates_debounces_and_cancels() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	reply(&owner, 'watch_commit_messages'.to_owned(), RepoReply{ watch_id: 7 })
	reply(&owner, 'commit_messages'.to_owned(), RepoReply{ commit_messages: CommitMessages{ template: 'one' } })
	done := chan string{cap: 1}
	spawn watch_worker(h.clone(), owner.clone(), done)
	wait_for_calls(&owner, .commit_messages, 1)
	deadline := time.now().unix_milli() + 2000
	for messages(&owner).len < 1 {
		assert time.now().unix_milli() < deadline
		time.sleep(2 * time.millisecond)
	}
	notify_watch(&owner)
	notify_watch(&owner)
	notify_watch(&owner)
	wait_for_calls(&owner, .commit_messages, 2)
	assert messages(&owner).len == 1
	reply(&owner, 'commit_messages'.to_owned(), RepoReply{ commit_messages: CommitMessages{ template: 'one', prepared: 'changed' } })
	notify_watch(&owner)
	for messages(&owner).len < 2 {
		assert time.now().unix_milli() < deadline
		time.sleep(2 * time.millisecond)
	}
	h.cancel_request(42)
	assert receive_done(done) == '' && h.active_requests() == 0
	assert calls(&owner).filter(it.op == .watch_close).len == 1
	assert messages(&owner)[1].prepared or { '' } == 'changed'
	done.close()
}

struct ImmediateEditor implements Drop {
mut:
	host  Host
	trace arc.Arc[Trace]
}

fn (mut s ImmediateEditor) drop() {
	s.host.drop()
	s.trace.drop()
}

fn (s &ImmediateEditor) send(prompt RebaseEditorPrompt) ! {
	mut state := <-s.trace.get().gate
	last := state.calls.last()
	assert last.op == .editor_register && last.editor_index == prompt.index
	state.prompts << prompt.clone()
	s.trace.get().gate <- state
	vcs_rebase_editor_reply(&s.host, 'main'.to_owned(), 43, prompt.index, RebaseEditorReply{ text: 'edited' }) or { return err }
}

fn test_rebase_editor_registers_before_prompt_and_preserves_final_head() {
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	expected := RebaseState{ original: HistoryTip{ branch: 'main', commit: 'before' }, onto: 'base' }
	reply(&owner, 'branch_info'.to_owned(), RepoReply{ branch_info: BranchInfo{ rebase: expected.clone() } })
	reply(&owner, 'rebase_editor_start'.to_owned(), RepoReply{ handle: 9 })
	reply(&owner, 'editor_wait'.to_owned(), RepoReply{ editor_reply: RebaseEditorReply{ text: 'edited' } })
	reply(&owner, 'operation'.to_owned(), RepoReply{})
	reply(&owner, 'head'.to_owned(), RepoReply{ head: 'main', head_commit: 'after' })
	mut state := <-owner.get().gate
	state.sequences['rebase_editor_poll'] = [
		RepoReply{ found: true, rebase_edit: RebaseEdit{ kind: .plan, text: 'pick a' } },
		RepoReply{ found: true, rebase_edit: RebaseEdit{ kind: .message, text: 'message' } },
		RepoReply{ wait_finished: true },
	]
	owner.get().gate <- state
	result := vcs_rebase_with_editor(&h, 'main'.to_owned(), none, RebaseEditorOperationContinue{ stage: true }, 43, DiscardOutput{}, ImmediateEditor{ host: h.clone(), trace: owner.clone() }, expected) or { panic(err) }
	assert result.values[0].commit == 'after' && h.active_requests() == 0
	got := calls(&owner)
	assert got.map(it.op) == [.begin_recorded, .branch_info, .rebase_editor_start, .rebase_editor_poll,
		.editor_register, .editor_reply, .editor_wait, .rebase_editor_answer, .rebase_editor_poll,
		.editor_register, .editor_reply, .editor_wait, .rebase_editor_answer, .rebase_editor_poll,
		.operation, .head, .rebase_editor_finish, .end_recorded]
	prompts := <-owner.get().gate
	assert prompts.prompts.len == 2 && prompts.prompts[0].index == 1 && prompts.prompts[1].index == 2
	owner.get().gate <- prompts
}

fn test_typed_variant_clone_is_deep_and_preserves_optional_payloads() {
	original := RemoteOp(RemoteOpPushBranch{ branch: 'feature', revision: 'abc', remote: 'origin', target: 'refs/heads/main', force: true })
	mut cloned := original.clone()
	if mut cloned is RemoteOpPushBranch {
		cloned.branch = 'changed'
		cloned.remote = 'elsewhere'
	}
	if original is RemoteOpPushBranch {
		assert original.branch == 'feature' && original.remote or { '' } == 'origin' && original.force
	}
	input := RebaseEditorOperation(RebaseEditorOperationStart{ upstream: 'base', options: RebaseOptions{ onto: 'other' } })
	copied := input.clone()
	if copied is RebaseEditorOperationStart {
		assert copied.upstream or { '' } == 'base' && copied.options.onto or { '' } == 'other'
	}
}

fn test_git_version_validates_real_executable_and_cached_discovery() {
	$if windows {
		return
	}
	mut h, mut owner := fixture(roots())
	defer {
		h.drop()
		owner.drop()
	}
	script := os.join_path(os.vtmp_dir(), 'openidea_git_fixture_${os.getpid()}.sh')
	defer { os.rm(script) or {} }
	os.write_file(script, '#!/bin/sh\nif read line; then exit 2; fi\ntest "\$LC_ALL" = C || exit 3\nprintf "git version fixture\\n"\n') or { panic(err) }
	os.chmod(script, 0o700) or { panic(err) }
	previous := os.getenv_opt('OPENIDEA_GIT')
	defer {
		if value := previous {
			os.setenv('OPENIDEA_GIT', value, true)
		} else {
			os.unsetenv('OPENIDEA_GIT')
		}
	}
	os.setenv('OPENIDEA_GIT', script.clone(), true)
	first := vcs_detected_git() or { panic('missing fixture'.to_owned()) }
	assert first == script
	os.setenv('OPENIDEA_GIT', '/missing/changed', true)
	second := vcs_detected_git() or { panic('cache lost'.to_owned()) }
	assert second == script
	info := vcs_git_version(&h, 'main'.to_owned(), '  ${script}  ') or { panic(err) }
	assert info.version == 'git version fixture' && info.path == script
	os.write_file(script, '#!/bin/sh\nprintf "not-git\\n"\n') or { panic(err) }
	if _ := vcs_git_version(&h, 'main'.to_owned(), script.clone()) {
		assert false
	} else {
		assert err is IdeError
		if err is IdeError {
			assert err.kind == .invalid_input && err.message.contains('is not a git executable')
		}
	}
}
