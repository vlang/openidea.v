module vcscommands

import os

struct RepoGroup implements IClone {
	repo  Repo
	paths []string
}

fn group_paths(p &Project, paths &[]string) []RepoGroup {
	mut grouped := map[string][]string{}
	mut repos := map[string]Repo{}
	for path in paths {
		repo := p.for_path(path) or { continue }
		mut selected := if repo.root in grouped { grouped[repo.root].clone() } else { []string{} }
		selected << path.clone()
		grouped[repo.root.clone()] = selected
		repos[repo.root.clone()] = repo.clone()
	}
	mut keys := []string{}
	for path in paths {
		repo := p.for_path(path) or { continue }
		if repo.root !in keys { keys << repo.root.clone() }
	}
	mut result := []RepoGroup{}
	for key in keys { result << RepoGroup{ repo: repos[key].clone(), paths: grouped[key].clone() } }
	return result
}

fn per_repo(p &Project, paths &[]string, recorded ?string, request RepoRequest, token &CancellationToken, output &Output) ! {
	groups := group_paths(p, paths)
	if groups.len == 0 {
		mut q := request.clone()
		q.paths = paths.clone()
		q.recording = true
		p.call_at(none, recorded, q, token, output) or { return err }
		return
	}
	for group in groups {
		mut q := request.clone()
		q.paths = group.paths.clone()
		q.recording = true
		p.invoke(&group.repo, recorded, q, token, output) or { return err }
	}
}

fn per_backend(p &Project, paths &[]string, recorded ?string, request RepoRequest, token &CancellationToken, output &Output) ! {
	per_repo(p, paths, recorded, request, token, output) or { return err }
}

fn common_ancestor(root &string, repositories &[]string) ?string {
	mut base := root.clone()
	for {
		if repositories.all(path_contains(&base, &it)) { return base.clone() }
		parent := os.dir(base.clone())
		if parent == base || parent == '.' { break }
		base = parent
	}
	return none
}

fn canonical_uuid(text &string) ?string {
	mut value := text.clone()
	if value.starts_with('urn:uuid:') { value = value[9..].clone() }
	if value.starts_with('{') && value.ends_with('}') { value = value[1..value.len - 1].clone() }
	if value.len == 36 {
		for i in [8, 13, 18, 23] { if value[i] != `-` { return none } }
		value = value.replace('-', '')
	}
	if value.len != 32 || !value.bytes().all(it.is_hex_digit()) { return none }
	value = value.to_lower()
	return '${value[..8]}-${value[8..12]}-${value[12..16]}-${value[16..20]}-${value[20..]}'
}

fn with_shelf_batch(p &Project, batch ?string) !Maybe[string] {
	id := batch or { return Maybe[string]{} }
	canonical := canonical_uuid(&id) or { return Maybe[string]{} }
	roots := p.config.repositories.map(it.root.clone())
	base := common_ancestor(&p.config.root, &roots) or { return Maybe[string]{} }
	p.primitive(RepoRequest{ op: .begin_shelf_batch, batch: canonical.clone(), batch_base: base }) or { return err }
	return some(canonical)
}

fn finish_batch_scope(p &Project, batch &Maybe[string]) {
	if batch.values.len > 0 {
		p.primitive(RepoRequest{ op: .end_shelf_batch, batch: batch.values[0].clone() }) or {}
	}
}

fn affected_repo_files(p &Project, repositories []string, request RepoRequest) []RepoFiles {
	mut found := []RepoFiles{}
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	for root in repositories {
		reply := p.call_at(root.clone(), none, request.clone(), &token, &output) or { continue }
		if reply.texts.len > 0 {
			found << RepoFiles{ root: root.clone(), files: reply.texts.clone() }
		}
	}
	return found
}

fn patch_export_base(p &Project, base string) !string {
	joined := if os.is_abs_path(base) { base.clone() } else { os.join_path(p.config.root, base) }
	if !os.is_dir(joined) { return failure(.invalid_input, 'Choose an existing base directory') }
	return os.real_path(joined)
}

fn export_patch(p &Project, patch string, root &string, base ?string) !string {
	if target := base {
		reply := p.primitive(RepoRequest{ op: .rebase_patch, patch: patch, root: root.clone(), base: target, prefix: '' }) or { return err }
		return reply.text.clone()
	}
	return patch
}

fn shelf_dir(root &string) string { return os.join_path(root, '.openidea', 'shelf') }

fn keep_private(p &Project) {
	p.primitive(RepoRequest{ op: .ensure_ignored, path: os.join_path(p.config.root, '.openidea'), paths: private_entries.clone() }) or {}
}

fn check_rebase_state(p &Project, repo &Repo, expected ?RebaseState, token &CancellationToken, output &Output) ! {
	if value := expected {
		reply := p.invoke(repo, none, RepoRequest{ op: .branch_info }, token, output) or { return err }
		if current := reply.branch_info.rebase {
			if current == value { return }
		}
		return failure(.invalid_input, 'The rebase changed before it could be resumed or aborted')
	}
}

fn relative_components(path &string, base &string) string {
	parts := path_components(path)
	parent := path_components(base)
	return parts[parent.len..].join('/')
}

fn copy_string_option(value ?&string) ?string {
	if text := value { return text.clone() }
	return none
}
