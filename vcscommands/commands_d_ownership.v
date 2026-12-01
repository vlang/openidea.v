module vcscommands

pub fn vcs_branch_info(host &Host, window &string, repo ?string) !BranchInfo {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .branch_info }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.branch_info.clone()
}

pub fn vcs_check_incoming(host &Host, window &string, repo string, request u64) !IncomingRefsReport {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .check_incoming_refs, cancel_scope: .project_execution, token_id: request }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.incoming_refs_report.clone()
}

pub fn vcs_line_hunks(host &Host, window &string, path string) ![]LineHunk {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	current := p.primitive(RepoRequest{ op: .text_of, path: path.clone() }) or { return err }
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: none }) or { return err }
	q := RepoRequest{ op: .line_hunks, path: path.clone(), text: current.text.clone(), encoding: enc.charset.clone(), staged: false }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.line_hunk_list.clone()
}

pub fn vcs_staging_line_hunks(host &Host, window &string, path string, head_path ?string) !Maybe[StagingLineHunks] {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	current := p.primitive(RepoRequest{ op: .text_of, path: path.clone() }) or { return err }
	q := RepoRequest{
		op:              .staging_line_hunks
		path:            path.clone()
		head_path:       if v := head_path {
			?string(v.clone())
		} else {
			?string(none)
		}
		encoding_policy: .staged_bytes
		byte_limit:      read_only_threshold
		text:            current.text.clone()
	}
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.maybe_staging_line_hunks.clone()
}

pub fn vcs_block_history(host &Host, window &string, request u64, path string, text ?string, lines LineRange) !BlockHistory {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_request(request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	mut current := text
	if current == none {
		r := p.primitive(RepoRequest{ op: .document_text, path: path.clone() }) or { return err }
		current = r.optional_text
	}
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: none }) or { return err }
	q := RepoRequest{ op: .block_history, path: path.clone(), lines: lines.clone(), optional_text: current, encoding: enc.charset.clone(), cancel_scope: .plain, token_id: request }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.block_history.clone()
}

pub fn vcs_block_history_summary(host &Host, window &string, request u64, path string, text ?string, lines LineRange) !BlockHistorySummary {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	mut current := text
	if current == none {
		r := p.primitive(RepoRequest{ op: .document_text, path: path.clone() }) or { return err }
		current = r.optional_text
	}
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: none }) or { return err }
	q := RepoRequest{ op: .block_history_summary, path: path.clone(), lines: lines.clone(), optional_text: current, encoding: enc.charset.clone(), cancel_scope: .project_read, token_id: request }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.block_history_summary.clone()
}

pub fn vcs_block_history_revisions(host &Host, window &string, request u64, path string, anchor BlockHistoryAnchor, index u32, commits []string) ![]BlockRevision {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: none }) or { return err }
	q := RepoRequest{ op: .block_history_revisions, path: path.clone(), anchor: anchor.clone(), index: index, commits: commits.clone(), encoding: enc.charset.clone(), cancel_scope: .project_read, token_id: request }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.block_revision_list.clone()
}

pub fn vcs_block_history_revisions_at(host &Host, window &string, request u64, path string, spots []BlockRevisionSpot) ![]BlockRevision {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: none }) or { return err }
	q := RepoRequest{ op: .block_history_revisions_at, path: path.clone(), spots: spots.clone(), encoding: enc.charset.clone(), cancel_scope: .project_read, token_id: request }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.block_revision_list.clone()
}

pub fn vcs_not_cherry_picked(host &Host, window &string, repo ?string, source string, target string, request u64) !Maybe[[]string] {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .not_cherry_picked, source_text: source.clone(), target: target.clone(), cancel_scope: .project_read, token_id: request }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.maybe_texts.clone()
}

pub fn vcs_log_refs(host &Host, window &string, repo ?string) !map[string]string {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .log_refs }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.references.clone()
}

pub fn vcs_log_users(host &Host, window &string, repo ?string) ![]string {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .log_users }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.texts.clone()
}

pub fn vcs_log_details(host &Host, window &string, repo ?string, revision string) !LogDetails {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .log_details, revision: revision.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.log_details.clone()
}

pub fn vcs_log_details_batch(host &Host, window &string, repo ?string, revisions []string, request u64) ![]LogDetails {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .log_details_batch_cancellable, revisions: revisions.clone(), cancel_scope: .project_read, token_id: request }
	p.with_log_repo_at(repo, RepoRequest{ op: .enable_log_index, path: p.cache.clone() }, &token, &output) or { return err }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.log_details_list.clone()
}

pub fn vcs_invalidate_log_signatures(host &Host, window &string, repo string) ! {
	mut p := new_log_access(host, window, ?string(repo.clone()))
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .invalidate_log_signatures }
	p.with_log_repo_at(?string(repo.clone()), q, &token, &output) or { return err }
}

pub fn vcs_revision_children(host &Host, window &string, repo ?string, revision string, directory string) ![]string {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .revision_children, revision: revision.clone(), directory: directory.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.texts.clone()
}

pub fn vcs_revision_files(host &Host, window &string, repo ?string, revision string) ![]string {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .revision_files, revision: revision.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.texts.clone()
}

pub fn vcs_commit_files(host &Host, window &string, repo ?string, commit string) ![]ChangedFile {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .commit_files, commit: commit.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.changed_file_list.clone()
}

pub fn vcs_preview_partial_commit(host &Host, window &string, file PartialCommitFile) !string {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: file.path.clone(), rev: none }) or { return err }
	q := RepoRequest{ op: .preview_partial_commit, partial_commit_file: file.clone(), encoding: enc.charset.clone() }
	reply := p.call_of(&file.path, q, &token, &output) or { return err }
	return reply.text.clone()
}

pub fn vcs_commit_crlf_paths(host &Host, window &string, repo string, paths []string, options CommitOptions, request u64) ![]string {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .commit_crlf_paths, paths: paths.clone(), commit_options: options.clone(), encoding_policy: .current, cancel_scope: .project_read, token_id: request }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.texts.clone()
}

pub fn vcs_commit_large_files(host &Host, window &string, repo string, paths []string, options CommitOptions, limit u64, request u64) ![]LargeCommitFile {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .commit_large_files, paths: paths.clone(), commit_options: options.clone(), limit: limit, encoding_policy: .current, cancel_scope: .project_read, token_id: request }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.large_commit_file_list.clone()
}

pub fn vcs_commits_changes(host &Host, window &string, repo ?string, commits []string) ![]RevisionChange {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .commits_changes, commits: commits.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.revision_change_list.clone()
}

pub fn vcs_commit_selection_changes(host &Host, window &string, repo ?string, commits []string, request u64) ![]RevisionChange {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .commit_selection_changes, commits: commits.clone(), cancel_scope: .project_read, token_id: request }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.revision_change_list.clone()
}

pub fn vcs_branches(host &Host, window &string, repo ?string) ![]Branch {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .branches }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.branch_list.clone()
}

pub fn vcs_stashes(host &Host, window &string, repo ?string) ![]Stash {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .stashes }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.stash_list.clone()
}

pub fn vcs_stage(host &Host, window &string, paths []string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .stage }
	per_backend(&p, &paths, none, q, &token, &output) or { return err }
}

pub fn vcs_stage_without_content(host &Host, window &string, paths []string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .stage_without_content }
	per_repo(&p, &paths, none, q, &token, &output) or { return err }
}

pub fn vcs_unstage(host &Host, window &string, paths []string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .unstage }
	per_backend(&p, &paths, none, q, &token, &output) or { return err }
}

pub fn vcs_stage_patch(host &Host, window &string, patch string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .stage_patch, patch: patch.clone(), encoding_policy: .index }
	p.call_at(none, none, q, &token, &output) or { return err }
}

pub fn vcs_stage_formatted_text(host &Host, window &string, path string, before string, after string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: ?string(':0') }) or { return err }
	q := RepoRequest{ op: .stage_formatted_text, path: path.clone(), before: before.clone(), after: after.clone(), encoding: enc.charset.clone() }
	p.call_of(&path, q, &token, &output) or { return err }
}

pub fn vcs_staged_text(host &Host, window &string, path string) !Maybe[StagedText] {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .staged_text, path: path.clone(), encoding_policy: .staged_bytes, byte_limit: read_only_threshold }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.maybe_staged_text.clone()
}

pub fn vcs_save_staged_text(host &Host, window &string, path string, version string, text string) !string {
	if u64(text.len) > read_only_threshold { return failure(.invalid_input, 'File is too large') }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .save_staged_text, path: path.clone(), version: version.clone(), text: text.clone(), encoding_policy: .staged_bytes }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.text.clone()
}

pub fn vcs_discard(host &Host, window &string, paths []string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .discard }
	per_backend(&p, &paths, ?string('Rollback'), q, &token, &output) or { return err }
}

pub fn vcs_restore_unstaged(host &Host, window &string, paths []string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .restore_unstaged }
	per_repo(&p, &paths, ?string('Rollback'), q, &token, &output) or { return err }
}

pub fn vcs_commit(host &Host, window &string, repo ?string, message string, options CommitOptions) !string {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .commit, message: message.clone(), commit_options: options.clone(), recording: true, encoding_policy: .current }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.text.clone()
}

pub fn vcs_keep_amend_commit(host &Host, window &string, repo string, commit string) !string {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .keep_amend_commit, commit: commit.clone(), recording: true }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.text.clone()
}

pub fn vcs_checkout(host &Host, window &string, repo ?string, branch string, create bool, options ?CheckoutOptions, shelf_batch ?string) !CheckoutOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	batch := with_shelf_batch(&p, shelf_batch) or { return err }
	defer { finish_batch_scope(&p, &batch) }
	q := RepoRequest{ op: .checkout_with, branch: branch.clone(), create: create, checkout_options_option: options or { CheckoutOptions{} }, recording: true }
	reply := p.call_at(repo, ?string('Git checkout'), q, &token, &output) or { return err }
	return reply.checkout_outcome.clone()
}

pub fn vcs_undo_branch_creation(host &Host, window &string, repo ?string, name string, created BranchCreation, previous_head ?HistoryTip) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	recorded := if previous_head != none { ?string('Git rollback') } else { ?string(none) }
	q := RepoRequest{
		op:            .undo_branch_creation
		name:          name.clone()
		created:       created.clone()
		previous_head: if v := previous_head {
			?HistoryTip(v.clone())
		} else {
			?HistoryTip(none)
		}
		recording:     true
	}
	p.call_at(repo, recorded, q, &token, &output) or { return err }
}

pub fn vcs_undo_commit(host &Host, window &string, repo ?string, commit string) !string {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .undo_commit, commit: commit.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.text.clone()
}

pub fn vcs_reword(host &Host, window &string, repo ?string, commit string, message string) !HeadChange {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .reword, commit: commit.clone(), message: message.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.head_change.clone()
}

pub fn vcs_extract_commit_changes(host &Host, window &string, repo ?string, commit string, expected_head HistoryTip, paths []string, message string) !RewrittenCommit {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .extract_commit_changes, commit: commit.clone(), expected_head: expected_head.clone(), paths: paths.clone(), message: message.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.rewritten_commit.clone()
}

pub fn vcs_delete_branch(host &Host, window &string, repo ?string, branch string) !DeletedBranch {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .delete_branch_restorable, branch: branch.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.deleted_branch.clone()
}

pub fn vcs_delete_tracking_branch(host &Host, window &string, repo ?string, branch string, expected_tip string, expected_upstream string) !DeletedBranch {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .delete_tracking_branch, branch: branch.clone(), string_expected_tip: expected_tip.clone(), expected_upstream: expected_upstream.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.deleted_branch.clone()
}

pub fn vcs_delete_merged_branch(host &Host, window &string, repo string, branch string, expected_tip string) !DeletedBranch {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .delete_merged_branch, branch: branch.clone(), string_expected_tip: expected_tip.clone() }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.deleted_branch.clone()
}

pub fn vcs_delete_tag(host &Host, window &string, repo ?string, name string) !DeletedTag {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .delete_tag, name: name.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.deleted_tag.clone()
}

pub fn vcs_restore_tag(host &Host, window &string, repo ?string, deleted DeletedTag) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .restore_tag, deleted_tag: deleted.clone() }
	p.call_at(repo, none, q, &token, &output) or { return err }
}

pub fn vcs_restore_branch(host &Host, window &string, repo ?string, deleted DeletedBranch) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .restore_branch, deleted_branch: deleted.clone() }
	p.call_at(repo, none, q, &token, &output) or { return err }
}

pub fn vcs_rename_branch(host &Host, window &string, repo ?string, from string, to string, unset_upstream bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .rename_branch, from: from.clone(), to: to.clone(), unset_upstream: unset_upstream }
	p.call_at(repo, none, q, &token, &output) or { return err }
}

pub fn vcs_rebase(host &Host, window &string, repo ?string, onto string, shelf_batch ?string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	batch := with_shelf_batch(&p, shelf_batch) or { return err }
	defer { finish_batch_scope(&p, &batch) }
	q := RepoRequest{ op: .rebase, onto: onto.clone(), recording: true }
	p.call_at(repo, ?string('Git rebase'), q, &token, &output) or { return err }
}

pub fn vcs_stash_apply(host &Host, window &string, repo ?string, stash Stash, pop bool, reinstate_index bool, branch ?string) !StashApplyResult {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{
		op:              .unstash_selected
		stash:           stash.clone()
		pop:             pop
		reinstate_index: reinstate_index
		optional_branch: if v := branch {
			?string(v.clone())
		} else {
			?string(none)
		}
		recording:       true
	}
	reply := p.call_at(repo, ?string('Git unstash'), q, &token, &output) or { return err }
	return reply.stash_apply_result.clone()
}

pub fn vcs_stash_drop(host &Host, window &string, repo ?string, stash Stash) !u32 {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .drop_selected_stash, stash: stash.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.count
}

pub fn vcs_stash_clear(host &Host, window &string, repo ?string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .stash_clear }
	p.call_at(repo, none, q, &token, &output) or { return err }
}

pub fn vcs_default_push_target(host &Host, window &string, repo ?string, branch ?string) !Maybe[DefaultPushTarget] {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{
		op:              .default_push_target
		optional_branch: if v := branch {
			?string(v.clone())
		} else {
			?string(none)
		}
	}
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.maybe_default_push_target.clone()
}

pub fn vcs_commit_push_target(host &Host, window &string, repo ?string, request u64, revision string) !CommitPushTarget {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .commit_push_target, revision: revision.clone(), cancel_scope: .project_read, token_id: request }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.commit_push_target.clone()
}

pub fn vcs_push_target_choices(host &Host, window &string, repo ?string, request u64, branch ?string, revision ?string) !PushTargetChoices {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{
		op:                .push_target_choices
		optional_branch:   if v := branch {
			?string(v.clone())
		} else {
			?string(none)
		}
		optional_revision: if v := revision { ?string(v.clone()) } else { ?string(none) }
		cancel_scope:      .project_read
		token_id:          request
	}
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.push_target_choices.clone()
}

pub fn vcs_inspect_push(host &Host, window &string, repo ?string, request u64, selection PushSelection, live bool) !PushInspection {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .inspect_push, selection: selection.clone(), live: live, cancel_scope: .project_execution, token_id: request }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.push_inspection.clone()
}

pub fn vcs_conflict_versions(host &Host, window &string, path string) !MergeVersions {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: ?string(':2') }) or { return err }
	q := RepoRequest{ op: .merge_versions, path: path.clone(), encoding: enc.charset.clone() }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.merge_versions.clone()
}

pub fn vcs_accept_conflict_side(host &Host, window &string, paths []string, side ConflictSide) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .accept_conflict_side, side: side }
	recorded := if side == .ours { ?string('Accept yours') } else { ?string('Accept theirs') }
	per_repo(&p, &paths, recorded, q, &token, &output) or { return err }
}

pub fn vcs_revert_resolved(host &Host, window &string, paths []string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .revert_resolved_conflicts }
	per_repo(&p, &paths, ?string('Revert resolved conflicts'), q, &token, &output) or { return err }
}

pub fn vcs_diff_text(host &Host, window &string, path string, staged bool) !string {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: none }) or { return err }
	q := RepoRequest{ op: .diff_text, path: path.clone(), staged: staged, encoding: enc.charset.clone() }
	reply := p.call_of(&path, q, &token, &output) or { return err }
	return reply.text.clone()
}

pub fn vcs_stage_hunks(host &Host, window &string, path string, hunks []u32) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: ?string(':0') }) or { return err }
	current := p.primitive(RepoRequest{ op: .load_file_as, path: path.clone(), encoding: enc.charset.clone() }) or { return err }
	selected := hunks.map(int(it))
	q := RepoRequest{ op: .stage_hunks, path: path.clone(), encoding: enc.charset.clone(), text: current.text.clone(), selected: selected }
	p.call_of(&path, q, &token, &output) or { return err }
}

pub fn vcs_config_get(host &Host, window &string, repo ?string, key string) !Maybe[string] {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .config_get, key: key.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.maybe_text.clone()
}

pub fn vcs_config_get_bool(host &Host, window &string, repo ?string, key string) !Maybe[bool] {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .config_get_bool, key: key.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.maybe_flag.clone()
}

pub fn vcs_signing_config(host &Host, window &string, repo string) !GitSigningConfig {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .signing_config }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.git_signing_config.clone()
}

pub fn vcs_gpg_signing_keys(host &Host, window &string, repo string, request u64) ![]GpgSigningKey {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .gpg_signing_keys, cancel_scope: .project_execution, token_id: request }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.gpg_signing_key_list.clone()
}

pub fn vcs_ssh_signing_keys(host &Host, window &string, repo string, request u64) ![]SshSigningKey {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .ssh_signing_keys, cancel_scope: .project_execution, token_id: request }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.ssh_signing_key_list.clone()
}

pub fn vcs_lfs_status(host &Host, window &string, repo string, request u64) !LfsStatus {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .lfs_status, cancel_scope: .project_execution, token_id: request }
	reply := p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	return reply.lfs_status.clone()
}

pub fn vcs_edit_signing(host &Host, window &string, repo string, edit GitSigningEdit) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .edit_signing, git_signing_edit: edit.clone() }
	p.call_at(?string(repo.clone()), none, q, &token, &output) or { return err }
	p.changed()
}

pub fn vcs_set_user_identity(host &Host, window &string, repo ?string, name string, email string, global_ bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .set_user_identity, name: name.clone(), email: email.clone(), global_: global_ }
	p.call_at(repo, none, q, &token, &output) or { return err }
}

pub fn vcs_review_apply_commit(host &Host, window &string, repo ?string, request u64) !Maybe[ApplyCommitReview] {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .review_apply_commit, cancel_scope: .project_read, token_id: request }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.maybe_apply_commit_review.clone()
}

pub fn vcs_format_apply_commit(host &Host, window &string, repo ?string, checkpoint string, edits []StagedTextEdit, request u64) !ApplyCommitReview {
	for edit in edits {
		if u64(edit.text.len) > read_only_threshold {
			return failure(.invalid_input, 'File is too large')
		}
	}
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .format_reviewed_apply, checkpoint: checkpoint.clone(), edits: edits.clone(), encoding_policy: .staged_bytes, cancel_scope: .project_read, token_id: request }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.apply_commit_review.clone()
}

pub fn vcs_create_tag(host &Host, window &string, repo ?string, name string, commit string, message ?string, force bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{
		op:               .create_tag
		name:             name.clone()
		commit:           commit.clone()
		optional_message: if v := message {
			?string(v.clone())
		} else {
			?string(none)
		}
		force:            force
	}
	p.call_at(repo, none, q, &token, &output) or { return err }
}

pub fn vcs_tags(host &Host, window &string, repo ?string) ![]string {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .tags }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.texts.clone()
}

pub fn vcs_merge_with(host &Host, window &string, repo ?string, branches []string, options MergeOptions) !MergeOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .merge_attempt, branches: branches.clone(), merge_options: options.clone(), recording: true }
	reply := p.call_at(repo, ?string('Git merge'), q, &token, &output) or { return err }
	return reply.merge_outcome.clone()
}

pub fn vcs_rebase_with(host &Host, window &string, repo ?string, upstream ?string, options RebaseOptions) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{
		op:             .rebase_with
		upstream:       if v := upstream {
			?string(v.clone())
		} else {
			?string(none)
		}
		rebase_options: options.clone()
		recording:      true
	}
	p.call_at(repo, ?string('Git rebase'), q, &token, &output) or { return err }
}

pub fn vcs_has_commit(host &Host, window &string, repo ?string, revision string) !bool {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .has_commit, revision: revision.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.flag
}

pub fn vcs_edit_remote(host &Host, window &string, repo ?string, edit RemoteEdit) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .edit_remote, remote_edit: edit.clone() }
	p.call_at(repo, none, q, &token, &output) or { return err }
	p.changed()
}

pub fn vcs_worktrees(host &Host, window &string, repo ?string) ![]Worktree {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .worktrees }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.worktree_list.clone()
}

pub fn vcs_worktree_include(host &Host, window &string, repo ?string) !WorktreeInclude {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .worktree_include }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.worktree_include.clone()
}

pub fn vcs_set_worktree_locked(host &Host, window &string, repo ?string, path string, locked bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .set_worktree_locked, path: path.clone(), locked: locked, recording: true }
	p.call_at(repo, none, q, &token, &output) or { return err }
}

pub fn vcs_diff_with_worktree(host &Host, window &string, repo ?string, rev string) ![]ChangedFile {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .diff_with_worktree, string_rev: rev.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.changed_file_list.clone()
}

pub fn vcs_diff_revisions(host &Host, window &string, repo ?string, from string, to string) ![]ChangedFile {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .diff_revisions, from: from.clone(), to: to.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.changed_file_list.clone()
}

pub fn vcs_diff_numstat(host &Host, window &string, repo ?string, from string, to string, paths []string) ![]FileLineStats {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .diff_numstat, from: from.clone(), to: to.clone(), paths: paths.clone() }
	reply := p.with_log_repo_at(repo, q, &token, &output) or { return err }
	return reply.file_line_stats_list.clone()
}

pub fn vcs_has_hook(host &Host, window &string, repo ?string, name string) !bool {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .has_hook, name: name.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.flag
}

pub fn vcs_merge_base(host &Host, window &string, repo ?string, a string, b string) !Maybe[string] {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .merge_base, a: a.clone(), b: b.clone() }
	reply := p.call_at(repo, none, q, &token, &output) or { return err }
	return reply.maybe_text.clone()
}
