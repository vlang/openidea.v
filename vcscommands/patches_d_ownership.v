module vcscommands

import os

fn mapped_patch(p &Project, repo ?string, base ?string, patch &string, paths ?[]string, mappings &[]PatchPathMapping) !MappedPatch {
	checked_base := copy_string_option(&base)
	if dir := checked_base {
		if !os.is_abs_path(dir) || !path_contains(&dir, &p.config.root) {
			return failure(.invalid_input, 'The patch base is outside the project')
		}
	}
	r := p.primitive(RepoRequest{ op: .mapped_patch_new, at: repo, optional_base: copy_string_option(&base), patch: patch.clone(), optional_paths: paths, patch_path_mapping_mappings: mappings.clone(), repositories: p.config.repositories.map(it.root.clone()) }) or { return err }
	return r.mapped_patch.clone()
}

fn (m &MappedPatch) require_destinations() ! {
	for placement in m.placements {
		if e := placement.error { return failure(.invalid_input, '${placement.path}: ${e}') }
	}
	for file in m.files {
		if file.missing_base { return failure(.invalid_input, '${file.path}: missing base file') }
	}
}

fn create_staging_patch(p &Project, entries []StagingPatchEntry, reverse bool, base ?string) !string {
	mut grouped := map[string][]StagingPatchEntry{}
	for entry in entries {
		repo := p.for_path(&entry.path) or { return failure(.invalid_input, 'no files selected') }
		mut selected := if repo.root in grouped {
			grouped[repo.root].clone()
		} else {
			[]StagingPatchEntry{}
		}
		selected << entry.clone()
		grouped[repo.root.clone()] = selected
	}
	mut roots := grouped.keys()
	roots.sort()
	mut common := ?string(none)
	if base == none && roots.len > 1 {
		common = common_ancestor(&p.config.root, &roots) or { return failure(.invalid_input, 'The selected repositories have no common directory') }
	}
	mut patch := ''.to_owned()
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	for root in roots {
		mut prefix := ''.to_owned()
		if parent := common {
			if path_components(&root) != path_components(&parent) {
				prefix = relative_components(&root, &parent) + '/'
			}
		}
		r := p.call_at(root.clone(), none, RepoRequest{ op: .create_staging_patch, staging_entries: grouped[root].clone(), reverse: reverse, prefix: prefix }, &token, &output) or { return err }
		patch += export_patch(p, r.text.clone(), &root, base) or { return err }
	}
	return patch
}

pub fn vcs_create_patch(host &Host, window &string, repo ?string, source PatchSource, base ?string) !string {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut target := ?string(none)
	if base_path := base { target = patch_export_base(&p, base_path) or { return err } }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	match source {
		PatchSourceChanges {
			if repo != none || target == none {
				r := p.at(repo) or { return err }
				reply := p.invoke(&r, none, RepoRequest{ op: .create_patch, paths: source.paths.clone(), reverse: source.reverse }, &token, &output) or { return err }
				return export_patch(&p, reply.text.clone(), &r.root, target) or { return err }
			}
			groups := group_paths(&p, &source.paths)
			mut total := 0
			for group in groups { total += group.paths.len }
			if groups.len == 0 || total != source.paths.len {
				return failure(.invalid_input, 'The selected files must belong to Git repositories')
			}
			mut patch := ''.to_owned()
			for group in groups {
				reply := p.invoke(&group.repo, none, RepoRequest{ op: .create_patch, paths: group.paths.clone(), reverse: source.reverse }, &token, &output) or { return err }
				patch += export_patch(&p, reply.text.clone(), &group.repo.root, target) or { return err }
			}
			return patch
		}
		PatchSourceStaging {
			return create_staging_patch(&p, source.entries.clone(), source.reverse, target) or { return err }
		}
		PatchSourceCommits {
			r := p.at(repo) or { return err }
			reply := p.invoke(&r, none, RepoRequest{ op: .create_commits_patch, commits: source.commits.clone(), reverse: source.reverse }, &token, &output) or { return err }
			return export_patch(&p, reply.text.clone(), &r.root, target) or { return err }
		}
		PatchSourceRevisions {
			r := p.at(repo) or { return err }
			reply := p.invoke(&r, none, RepoRequest{ op: .create_revisions_patch, before: source.before.clone(), after: source.after.clone(), paths: source.paths.clone() }, &token, &output) or { return err }
			return export_patch(&p, reply.text.clone(), &r.root, target) or { return err }
		}
	}
}

pub fn vcs_pending_patch(host &Host, window &string, repo ?string, options CommitOptions) !string {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	r := p.call_at(repo, none, RepoRequest{ op: .pending_changes, commit_options: options, pending_limit: max_patch, encoding_policy: .current }, &token, &output) or { return err }
	mut patch := ''.to_owned()
	for change in r.pending_changes { if diff := change.diff { patch += diff } }
	return patch
}

pub fn vcs_patch_preview(host &Host, window &string, repo ?string, patch string, target ?PatchTarget, mappings ?[]PatchPathMapping) !PatchPreview {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	only_repo := if t := target { t == .repository } else { false }
	only_project := if t := target { t == .project } else { false }
	mut plans := []PatchPlan{}
	if !only_repo && (p.config.repositories.len > 1 || target != none) {
		r := p.primitive(RepoRequest{ op: .project_patch_discover, patch: patch.clone(), automatic: target == none, repositories: p.config.repositories.map(it.root.clone()) }) or { return err }
		if plan := r.patch_plan { plans << plan.clone() }
	}
	mut base := ?string(none)
	if plans.len > 0 {
		base = plans[0].base.clone()
	} else if only_project {
		base = p.root()
	}
	default_repo := p.at(repo) or { return failure(.unavailable, 'The patch repository is not in the project') }
	overrides := mappings or { []PatchPathMapping{} }
	discovered := p.primitive(RepoRequest{ op: .discover_patch_directories, root: default_repo.root.clone(), optional_base: copy_string_option(&base), only_repository: only_repo, automatic: target == none && !p.config.indexing, patch: patch.clone(), patch_path_mapping_mappings: overrides.clone(), repositories: p.config.repositories.map(it.root.clone()) }) or { return err }
	directory_matches := discovered.directory_matches.clone()
	automatic_mappings := discovered.automatic_mappings.clone()
	if mappings != none || automatic_mappings.len > 0 || (plans.len == 0 && base != none) {
		mut effective := overrides.clone()
		effective << automatic_mappings.clone()
		mut mapped := mapped_patch(&p, repo, copy_string_option(&base), &patch, none, &effective) or { return err }
		for group in mapped.groups {
			r := p.call_at(group.root.clone(), none, RepoRequest{ op: .patch_group_preview, patch_group: group.clone(), patch_files: mapped.files.clone(), mapped: true }, &token, &output) or { return err }
			mapped.files = r.patch_files.clone()
		}
		return PatchPreview{ files: mapped.files.clone(), base: base, placements: mapped.placements.clone(), directory_matches: directory_matches, automatic_mappings: automatic_mappings }
	}
	if plans.len > 0 {
		mut files := []PatchFile{}
		for group in plans[0].groups {
			r := p.call_at(group.root.clone(), none, RepoRequest{ op: .patch_group_preview, patch_group: group.clone() }, &token, &output) or { return err }
			files << r.patch_files.clone()
		}
		return PatchPreview{ files: files, base: plans[0].base.clone(), placements: none, directory_matches: directory_matches, automatic_mappings: automatic_mappings }
	}
	r := p.call_at(repo, none, RepoRequest{ op: .patch_preview, patch: patch }, &token, &output) or { return err }
	return PatchPreview{ files: r.patch_files.clone(), base: none, placements: none, directory_matches: directory_matches, automatic_mappings: automatic_mappings }
}

pub fn vcs_patch_file_diff(host &Host, window &string, repo ?string, base ?string, patch string, path string, mappings ?[]PatchPathMapping) !PatchFileDiff {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	if overrides := mappings {
		plan := mapped_patch(&p, repo, base, &patch, [path.clone()], &overrides) or { return err }
		plan.require_destinations() or { return err }
		if plan.groups.len == 0 {
			return failure(.invalid_input, 'The patch file has no repository')
		}
		group := plan.groups[0].clone()
		r := p.call_at(group.root.clone(), none, RepoRequest{ op: .patch_group_file_diff, patch_group: group, path: path, encoding_policy: .staged_bytes, mapped: true }, &token, &output) or { return err }
		return r.patch_file_diff.clone()
	}
	if at := base {
		r := p.primitive(RepoRequest{ op: .project_patch_at_base, base: at, patch: patch.clone(), optional_paths: [path.clone()], repositories: p.config.repositories.map(it.root.clone()) }) or { return err }
		plan := r.patch_plan or { return failure(.invalid_input, 'The patch file has no repository') }
		if plan.groups.len == 0 {
			return failure(.invalid_input, 'The patch file has no repository')
		}
		group := plan.groups[0].clone()
		diff := p.call_at(group.root.clone(), none, RepoRequest{ op: .patch_group_file_diff, patch_group: group, path: path, encoding_policy: .staged_bytes }, &token, &output) or { return err }
		return diff.patch_file_diff.clone()
	}
	r := p.call_at(repo, none, RepoRequest{ op: .patch_file_diff, patch: patch, path: path, encoding_policy: .staged_bytes }, &token, &output) or { return err }
	return r.patch_file_diff.clone()
}

pub fn vcs_apply_patch(host &Host, window &string, repo ?string, patch string, paths ?[]string) !ApplyOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut q := RepoRequest{ op: .apply_patch, patch: patch, recording: true }
	if selected := paths {
		q.op = .apply_selected_patch
		q.paths = selected.clone()
	}
	r := p.call_at(repo, none, q, &token, &output) or { return err }
	return r.apply_outcome.clone()
}

fn apply_patch_groups(p &Project, groups []PatchGroup, mapped bool) !ProjectPatchOutcome {
	p.begin_disk() or { return err }
	defer { p.end_disk() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut outcome := ProjectPatchOutcome{}
	for group in groups {
		r := p.call_at(group.root.clone(), none, RepoRequest{ op: .patch_group_apply, patch_group: group.clone(), mapped: mapped }, &token, &output) or {
			outcome.failures << ProjectPatchFailure{ root: group.root.clone(), error: error_record(err) }
			continue
		}
		if r.apply_outcome.conflicts.len > 0 {
			outcome.conflicted_repositories << group.root.clone()
		}
		outcome.outcome.applied << r.apply_outcome.applied.clone()
		outcome.outcome.conflicts << r.apply_outcome.conflicts.clone()
	}
	return outcome
}

pub fn vcs_apply_project_patch(host &Host, window &string, base string, patch string, paths ?[]string) !ProjectPatchOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	r := p.primitive(RepoRequest{ op: .project_patch_at_base, base: base, patch: patch, optional_paths: paths, repositories: p.config.repositories.map(it.root.clone()) }) or { return err }
	plan := r.patch_plan or { return failure(.invalid_input, 'No project patch plan') }
	return apply_patch_groups(&p, plan.groups.clone(), false) or { return err }
}

pub fn vcs_apply_mapped_patch(host &Host, window &string, repo ?string, base ?string, patch string, paths ?[]string, mappings []PatchPathMapping) !ProjectPatchOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	plan := mapped_patch(&p, repo, base, &patch, paths, &mappings) or { return err }
	plan.require_destinations() or { return err }
	return apply_patch_groups(&p, plan.groups.clone(), true) or { return err }
}
