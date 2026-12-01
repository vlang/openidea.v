module vcscommands

pub fn vcs_detected_roots(host &Host, window &string) ![]string {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	reply := p.primitive(RepoRequest{ op: .detected_repository_roots }) or { return err }
	return reply.texts.clone()
}

pub fn vcs_roots(host &Host, window &string) ![]VcsRoot {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut repos := p.config.repositories.clone()
	if primary := p.config.primary {
		for i, r in repos {
			if r.root == primary {
				chosen := repos[i].clone()
				repos.delete(i)
				repos.prepend(chosen)
				break
			}
		}
	}
	mut metadata := []Maybe[MetadataDirs]{}
	mut branch_roots := map[string]string{}
	for repo in repos {
		reply := p.invoke(&repo, none, RepoRequest{ op: .metadata_dirs }, &token, &output) or {
			metadata << Maybe[MetadataDirs]{}
			continue
		}
		if dirs := reply.metadata {
			metadata << some(dirs.clone())
			if dirs.common_dir !in branch_roots || dirs.git_dir == dirs.common_dir {
				branch_roots[dirs.common_dir.clone()] = repo.root.clone()
			}
		} else {
			metadata << Maybe[MetadataDirs]{}
		}
	}
	mut result := []VcsRoot{}
	for i, repo in repos {
		mut item := VcsRoot{ root: repo.root.clone(), branch_root: repo.root.clone() }
		if metadata[i].values.len > 0 {
			key := metadata[i].values[0].common_dir.clone()
			item.branch_root = if key in branch_roots {
				branch_roots[key].clone()
			} else {
				repo.root.clone()
			}
		}
		if h := p.invoke(&repo, none, RepoRequest{ op: .head }, &token, &output) {
			item.head = h.head
			item.head_commit = h.head_commit
		}
		if op := p.invoke(&repo, none, RepoRequest{ op: .operation }, &token, &output) {
			item.operation = op.operation
		}
		if operation := item.operation {
			if operation == 'rebase' {
				r := p.invoke(&repo, none, RepoRequest{ op: .is_interactive_rebase }, &token, &output) or { return err }
				item.interactive_rebase = r.flag
			}
			if conflicts := p.invoke(&repo, none, RepoRequest{ op: .resolved_conflicts }, &token, &output) {
				item.resolved_conflicts = conflicts.texts.clone()
			}
		}
		if shallow := p.invoke(&repo, none, RepoRequest{ op: .is_shallow }, &token, &output) {
			item.shallow = shallow.flag
		}
		lfs := p.invoke(&repo, none, RepoRequest{ op: .uses_lfs }, &token, &output) or { return err }
		item.lfs = lfs.flag
		if submodules := p.invoke(&repo, none, RepoRequest{ op: .uninitialized_submodules }, &token, &output) {
			item.uninitialized_submodules = submodules.texts.clone()
		}
		if p.config.trusted {
			if remotes := p.invoke(&repo, none, RepoRequest{ op: .has_remotes }, &token, &output) {
				item.has_remotes = remotes.flag
			}
		}
		result << item
	}
	return result
}

pub fn vcs_file_at(host &Host, window &string, path string, rev ?string) !Maybe[string] {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	if mut p := host.project(window) {
		defer { p.drop() }
		enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: rev }) or { return err }
		reply := p.call_of(&path, RepoRequest{ op: .file_at, path: path.clone(), rev: rev, encoding: enc.charset.clone() }, &token, &output) or { return err }
		return reply.maybe_text.clone()
	}
	repo := external_log_of(host, window, &path) or { return failure(.unavailable, 'external Git log is not open') }
	reply := host.raw(RepoRequest{ op: .file_at, root: repo.root.clone(), handle: repo.handle, path: path, rev: rev, encoding: 'utf-8' }, &token, &output) or { return err }
	return reply.maybe_text.clone()
}

pub fn vcs_file_mode(host &Host, window &string, path string, rev ?string) !Maybe[string] {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	reply := with_revision_repo(host, window, &path, RepoRequest{ op: .file_mode_at, path: path.clone(), rev: rev }, &token, &output) or { return err }
	return reply.maybe_text.clone()
}

pub fn vcs_image_at(host &Host, window &string, path string, rev string) !Maybe[string] {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mime := host.primitive(RepoRequest{ op: .image_mime, path: path.clone() }) or { return err }
	if !mime.found { return failure(.invalid_input, '${path} is not a supported image') }
	if mut p := host.project(window) {
		defer { p.drop() }
		local := host.primitive(RepoRequest{ op: .on_local_drive, path: path.clone() }) or { return err }
		if !local.flag && external_log_of(host, window, &path) == none {
			mut opened := false
			for repo in p.config.repositories {
				share := host.primitive(RepoRequest{ op: .same_share, path: path.clone(), root: repo.root.clone() }) or { return err }
				if share.flag {
					opened = true
					break
				}
			}
			if !opened {
				return failure(.invalid_input, 'image is not on a local drive or an opened share')
			}
		}
	}
	reply := with_revision_repo(host, window, &path, RepoRequest{ op: .file_bytes_at_bounded, path: path.clone(), rev: rev, byte_limit: max_image_size }, &token, &output) or { return err }
	if !reply.found { return Maybe[string]{} }
	return some('data:${mime.text};base64,${encode_image_bytes(&reply.bytes)}')
}

pub fn vcs_diff_entries(host &Host, window &string, entries []DiffEntryRequest) ![]Maybe[DiffEntry] {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut result := []Maybe[DiffEntry]{}
	for entry in entries {
		if mut p := host.project(window) {
			defer { p.drop() }
			reply := p.call_of(&entry.path, RepoRequest{ op: .diff_entry_at, path: entry.path.clone(), revision: entry.rev.clone() }, &token, &output) or {
				result << Maybe[DiffEntry]{}
				continue
			}
			result << reply.maybe_diff_entry.clone()
			continue
		}
		mut matching := []Repo{}
		for repo in host.external_repos(window) {
			if path_contains(&repo.root, &entry.path) && path_components(&repo.root) != path_components(&entry.path) && (matching.len == 0 || path_components(&repo.root).len > path_components(&matching[0].root).len) {
				matching = [repo.clone()]
			}
		}
		if matching.len == 0 {
			result << Maybe[DiffEntry]{}
			continue
		}
		reply := host.raw(RepoRequest{ op: .diff_entry_at, root: matching[0].root.clone(), handle: matching[0].handle, path: entry.path.clone(), revision: entry.rev.clone() }, &token, &output) or {
			result << Maybe[DiffEntry]{}
			continue
		}
		result << reply.maybe_diff_entry.clone()
	}
	return result
}

pub fn vcs_blame(host &Host, window &string, path string, text ?string, revision ?string) ![]BlameLine {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut current := text
	if current == none {
		r := p.primitive(RepoRequest{ op: .document_text, path: path.clone() }) or { return err }
		current = r.optional_text
	}
	enc := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: revision }) or { return err }
	repo := p.for_path(&path) or { return err }
	reply := p.invoke(&repo, none, RepoRequest{
		op:                if repo.is_git {
			RepoOp.blame_with_options
		} else {
			RepoOp.blame
		}
		path:              path
		optional_text:     current
		optional_revision: revision
		encoding:          enc.charset.clone()
		annotate:          p.config.annotate.clone()
	}, &token, &output) or { return err }
	return reply.blame_line_list.clone()
}

pub fn vcs_log(host &Host, window &string, repo ?string, query LogQuery) ![]Commit {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	request := query.request
	mut token := if id := request {
		host.begin_project_read_request(window, id)
	} else {
		new_cancellation_token()
	}
	defer {
		if id := request { host.end_request(id) }
		token.drop()
	}
	output := Output(DiscardOutput{})
	p.with_log_repo_at(repo, RepoRequest{ op: .enable_log_index, path: p.cache.clone() }, &token, &output) or { return err }
	r := p.with_log_repo_at(repo, RepoRequest{ op: .log, query: query }, &token, &output) or { return err }
	return r.commit_list.clone()
}

pub fn vcs_open_external_log(host &Host, window &string, path string) !string {
	host.ensure_git_enabled(window) or { return err }
	if !path_exists(&path) { return failure(.io, 'path does not exist') }
	canonical := canonical_path(&path)
	r := host.primitive(RepoRequest{ op: .discover, path: canonical }) or { return err }
	if r.repo.values.len == 0 { return failure(.unavailable, 'folder is not a Git worktree') }
	repo := r.repo.values[0].clone()
	host.primitive(RepoRequest{ op: .set_execution_allowed, root: repo.root.clone(), handle: repo.handle, enabled: false }) or { return err }
	host.primitive(RepoRequest{ op: .enable_log_index, root: repo.root.clone(), path: git_log_cache(host) }) or { return err }
	if mut p := host.project(window) {
		defer { p.drop() }
		p.primitive(RepoRequest{ op: .open_external_log, path: repo.root.clone() }) or { return err }
	}
	host.add_external_repo(window, repo.clone())
	return repo.root.clone()
}

pub fn vcs_ignore_blame_revision(host &Host, window &string, path string, commit string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	p.begin_disk() or { return err }
	p.call_of(&path, RepoRequest{ op: .ignore_blame_revision, commit: commit }, &token, &output) or {
		p.end_disk()
		return err
	}
	p.end_disk()
	p.changed()
}

pub fn vcs_add_to_ignore(host &Host, window &string, paths []string, destination IgnoreDestination) ![]string {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	for path in paths {
		in_project := path_components(&path) != path_components(&p.config.root) && path_contains(&p.config.root, &path)
		if !in_project {
			p.for_path(&path) or { return failure(.invalid_input, 'Ignore selection is outside the project') }
		}
	}
	p.begin_disk() or { return err }
	r := p.primitive(RepoRequest{ op: .add_to_ignore, paths: paths, destination: destination }) or {
		p.end_disk()
		p.primitive(RepoRequest{ op: .reload_ignore_rules }) or {}
		p.changed()
		return err
	}
	p.end_disk()
	p.primitive(RepoRequest{ op: .reload_ignore_rules }) or {}
	p.changed()
	return r.texts.clone()
}

pub fn vcs_rollback_submodules(host &Host, window &string, paths []string, source SubmoduleRollbackSource, restore_checkout bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	groups := group_paths(&p, &paths)
	if groups.len == 0 {
		repo := p.at(none) or { return err }
		rollback_submodule_group(&p, &repo, &paths, source, restore_checkout, &token, &output) or { return err }
		return
	}
	for group in groups {
		rollback_submodule_group(&p, &group.repo, &group.paths, source, restore_checkout, &token, &output) or { return err }
	}
}

fn rollback_submodule_group(p &Project, repo &Repo, paths &[]string, source SubmoduleRollbackSource, restore_checkout bool, token &CancellationToken, output &Output) ! {
	p.raw(RepoRequest{ op: .begin_recorded, root: repo.root.clone(), recorded: 'Rollback' }, token, output) or { return err }
	defer { p.primitive(RepoRequest{ op: .end_recorded, root: repo.root.clone(), recorded: 'Rollback' }) or {} }
	for path in paths {
		p.invoke(repo, none, RepoRequest{ op: .rollback_submodule, path: path.clone(), submodule_rollback_source: source, restore_checkout: restore_checkout }, token, output) or { return err }
	}
}

pub fn vcs_checkout_affected_files(host &Host, window &string, repositories []string, branch string) ![]RepoFiles {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return affected_repo_files(&p, repositories, RepoRequest{ op: .checkout_affected_files, branch: branch })
}

pub fn vcs_merge_affected_files(host &Host, window &string, repositories []string, branch string) ![]RepoFiles {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	return affected_repo_files(&p, repositories, RepoRequest{ op: .merge_affected_files, branch: branch })
}

pub fn vcs_create_branch(host &Host, window &string, repo ?string, name string, start ?string, checkout bool, overwrite ?bool, expected_tip ?string, options ?CheckoutOptions, shelf_batch ?string) !BranchCreationOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	batch := with_shelf_batch(&p, shelf_batch) or { return err }
	defer { finish_batch_scope(&p, &batch) }
	recorded := if checkout { ?string('Git checkout') } else { ?string(none) }
	mut selected := ?CheckoutOptions(none)
	if checkout { selected = options or { CheckoutOptions{} } }
	r := p.call_at(repo, recorded, RepoRequest{ op: .create_branch_with, name: name, start: start, checkout_options_option: selected, force: overwrite or { false }, expected_tip: expected_tip, recording: true }, &token, &output) or { return err }
	return r.branch_creation_outcome.clone()
}

pub fn vcs_restore_head(host &Host, window &string, repo ?string, before string, after string, branch ?string, checkout ?HistoryTip) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	recorded := if branch != none { ?string('Git rollback') } else { ?string(none) }
	if tip := checkout {
		name := branch or { return failure(.invalid_input, 'The rebased branch is required') }
		p.call_at(repo, recorded, RepoRequest{ op: .restore_rebase_checkout, before: before, after: after, branch: name, history_tip_checkout: tip, recording: true }, &token, &output) or { return err }
	} else {
		p.call_at(repo, recorded, RepoRequest{ op: .restore_head_on_branch, before: before, after: after, optional_branch: branch, recording: true }, &token, &output) or { return err }
	}
}

pub fn vcs_merge(host &Host, window &string, repo ?string, branch string, shelf_batch ?string, smart bool) !MergeOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	batch := with_shelf_batch(&p, shelf_batch) or { return err }
	defer { finish_batch_scope(&p, &batch) }
	r := p.call_at(repo, 'Git merge', RepoRequest{ op: .merge_attempt, branches: [branch], merge_options: MergeOptions{}, smart: smart, recording: true }, &token, &output) or { return err }
	return r.merge_outcome.clone()
}

pub fn vcs_finish_shelf_batch(host &Host, window &string, batch string, repositories []Maybe[string]) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut errors := []IdeError{}
	for root in repositories {
		at := if root.values.len > 0 { ?string(root.values[0].clone()) } else { ?string(none) }
		p.call_at(at, 'Restore shelved changes', RepoRequest{ op: .finish_shelf_batch, batch: batch.clone(), recording: true }, &token, &output) or {
			errors << error_record(err)
			continue
		}
	}
	if errors.len == 1 { return errors[0].clone() }
	if errors.len > 1 {
		return failure(.invalid_input, errors.map(it.message.clone()).join('
'))
	}
}

pub fn vcs_stash_push(host &Host, window &string, repo ?string, message ?string, include_untracked bool, keep_index bool, paths ?[]string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	selected := paths or { []string{} }
	q := RepoRequest{ op: .stash_push, optional_message: message, include_untracked: include_untracked, keep_index: keep_index, recording: true }
	if selected.len == 0 {
		p.call_at(repo, 'Git stash', q, &token, &output) or { return err }
		return
	}
	per_repo(&p, &selected, 'Git stash', q, &token, &output) or { return err }
}

pub fn vcs_project_update_plan(host &Host, window &string, roots []Maybe[string]) ![]ProjectUpdateTarget {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.refresh()
	r := p.primitive(RepoRequest{ op: .project_update_plan, roots: roots }) or { return err }
	return r.project_update_target_list.clone()
}

pub fn vcs_update_branches(host &Host, window &string, repo ?string, request u64, branches []string, on_output Output, shelf_batch ?string) ![]BranchUpdate {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_request(request)
	defer {
		host.end_request(request)
		token.drop()
	}
	batch := with_shelf_batch(&p, shelf_batch) or { return err }
	defer { finish_batch_scope(&p, &batch) }
	r := p.call_at(repo, 'Git pull', RepoRequest{ op: .update_branches_with_tags, branches: branches, tags_mode: p.config.fetch_tags_mode, recording: true }, &token, &on_output) or { return err }
	return r.branch_update_list.clone()
}

pub fn vcs_remotes(host &Host, window &string, repo ?string) ![]Remote {
	mut p := new_log_access(host, window, repo)
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	r := p.with_log_repo_at(repo, RepoRequest{ op: .remotes }, &token, &output) or { return err }
	mut remotes := r.remote_list.clone()
	for i in 0 .. remotes.len {
		resolved := host.primitive(RepoRequest{ op: .resolve_ssh_remote_url, url: remotes[i].url.clone() }) or { return err }
		if resolved.text != remotes[i].url { remotes[i].resolved_url = resolved.text.clone() }
	}
	return remotes
}

pub fn vcs_prune_worktrees(host &Host, window &string, repo ?string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	p.call_at(repo, none, RepoRequest{ op: .prune_worktrees, recording: true }, &token, &output) or {
		p.refresh()
		return err
	}
	p.refresh()
}

pub fn vcs_compare_scope(host &Host, window &string, paths []string) !CompareScope {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	r := p.primitive(RepoRequest{ op: .compare_scope, paths: paths }) or { return err }
	return r.compare_scope.clone()
}

pub fn vcs_compare_paths(host &Host, window &string, paths []string, revision string, repositories ?[]string, request u64) !CompareResult {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_request(request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(DiscardOutput{})
	r := p.raw(RepoRequest{ op: .compare_paths, paths: paths, revision: revision, optional_roots: repositories }, &token, &output) or { return err }
	return r.compare_result.clone()
}
