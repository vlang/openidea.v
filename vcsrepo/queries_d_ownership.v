module vcsrepo

import crypto.blake3
import gitcli
import os
import time

pub fn (repo &Repo) status_paths(paths &[]string) ![]FileStatus {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	dependencies := &repo.cell.get().dependencies
	if paths.len == 0 {
		return dependencies.status_paths(&dependencies.context, repo, paths) or { return err }
	}
	mut relative := []string{}
	for path in paths { if rel := repo.rel_path(path) { relative << rel } }
	if relative.len == 0 { return []FileStatus{} }
	return dependencies.status_paths(&dependencies.context, repo, &relative) or { return err }
}

pub fn (repo &Repo) head() !HeadState {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.head(&d.context, repo) or { return err }
}

pub fn (repo &Repo) operation() !Maybe[string] {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.operation(&d.context, repo) or { return err }
}

pub fn (repo &Repo) is_interactive_rebase() bool {
	for directory in ['rebase-merge', 'rebase-apply'] {
		path := os.join_path(repo.cell.get().git_directory, directory)
		if os.is_dir(path) { return os.is_file(os.join_path(path, 'interactive')) }
	}
	return false
}

pub fn (repo &Repo) file_bytes_at(path &string, rev ?string) !Maybe[[]u8] {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	rel := repo.rel_path(path)!
	revision := rev or { 'HEAD' }
	return d.blob(&d.context, repo, &rel, &revision) or { return err }
}

pub fn (repo &Repo) file_at(path &string, rev ?string, encoding &TextEncoding) !Maybe[string] {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	bytes := repo.file_bytes_at(path, rev)!
	if bytes.values.len == 0 { return Maybe[string]{} }
	return some(encoding.decode(&bytes.values[0]))
}

pub fn (repo &Repo) file_mode_at(path &string, rev ?string) !Maybe[string] {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	rel := repo.rel_path(path)!
	revision := rev or { 'HEAD' }
	if revision == 'WT' { return d.worktree_mode(&d.context, repo, &rel) or { return err } }
	return d.mode_at(&d.context, repo, &rel, &revision) or { return err }
}

pub fn (repo &Repo) line_hunks(path &string, current_text &string, against_index bool, encoding &TextEncoding) ![]LineHunk {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	rel := repo.rel_path(path) or { return []LineHunk{} }
	if rel == '' || rel == '.git' || rel.starts_with('.git/') { return []LineHunk{} }
	d := &repo.cell.get().dependencies
	rev := if against_index { ':0' } else { 'HEAD' }
	base := d.blob(&d.context, repo, &rel, &rev)!
	if base.values.len != 0 {
		if encoding.is_binary(&base.values[0]) { return []LineHunk{} }
		old := encoding.decode(&base.values[0])
		return d.line_diff(&d.context, repo, &old, current_text)
	}
	if d.is_ignored(&d.context, repo, &rel)! { return []LineHunk{} }
	return all_added(current_text)
}

pub fn (repo &Repo) blame(path &string, current_text ?string, revision ?string, encoding &TextEncoding) ![]BlameLine {
	options := GitAnnotateSettings{ ignore_whitespace: false }
	return repo.blame_with_options(path, current_text, revision, encoding, &options) or { return err }
}

pub fn (repo &Repo) log(query &LogQuery) ![]Commit {
	return repo.log_cancellable(query, no_cancel) or { return err }
}

pub fn (repo &Repo) log_cancellable(query &LogQuery, cancel gitcli.Cancellation) ![]Commit {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.log(&d.context, repo, query, cancel) or { return err }
}

pub fn (repo &Repo) enable_log_index(cache_dir &string) {
	key := blake3.sum256(repo.cell.get().git_directory.bytes()).hex()
	path := os.join_path(*cache_dir, key)
	d := &repo.cell.get().dependencies
	d.open_index(&d.context, repo, &path)
}

pub fn (repo &Repo) log_refs() !map[string]string {
	d := &repo.cell.get().dependencies
	decorations := d.ref_decorations(&d.context, repo)!
	mut result := map[string]string{}
	for id, names in decorations {
		for name in names { result[name.clone()] = id.clone() }
	}
	return result
}

pub fn (repo &Repo) log_users() ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	args := ['log', '--all', '--format=%an <%ae>']
	output := repo.command(&args)!
	mut users := map[string]bool{}
	for line in output.stdout_str().split_into_lines() {
		if line != '' { users[line.clone()] = true }
	}
	mut result := users.keys()
	result.sort()
	return result
}

pub fn (repo &Repo) log_details(revision &string) !LogDetails {
	return repo.log_details_cancellable(revision, no_cancel) or { return err }
}

pub fn (repo &Repo) log_details_cancellable(revision &string, cancel gitcli.Cancellation) !LogDetails {
	revisions := [revision.clone()]
	results := repo.log_details_batch_cancellable(&revisions, cancel)!
	if results.len == 0 { return error('commit not found') }
	return results[0].clone()
}

pub fn (repo &Repo) log_details_batch_cancellable(revisions &[]string, cancel gitcli.Cancellation) ![]LogDetails {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	allowed := execution_allowed()
	cell := repo.cell.get()
	d := &cell.dependencies
	shallow := d.shallow_commits(&d.context, repo)!
	mut result := []LogDetails{cap: revisions.len}
	mut ids := []string{cap: revisions.len}
	mut verify := map[string]bool{}
	mut uncached := []int{}
	now := time.sys_mono_now()
	state := <-cell.state
	generation := state.signature_generation
	cell.state <- state
	for revision in revisions {
		cancelled(cancel)!
		object := d.commit_object(&d.context, repo, revision)!
		ids << object.id.clone()
		bytes := object.data.bytestr()
		headers := bytes.all_before('\n\n')
		signed := headers.contains('\ngpgsig ') || headers.contains('\ngpgsig-')
		message := d.message(&d.context, repo, &object)!
		mut details := LogDetails{ message: message, signature: if signed { 'E' } else { 'N' } }
		if allowed && signed {
			if signature := repo.cached_signature(&object.id, now) {
				signature.apply(mut details)
			} else {
				verify[object.id.clone()] = true
				uncached << result.len
			}
		}
		result << details
	}
	checked_at := time.sys_mono_now()
	to_verify := verify.keys()
	signatures := d.signatures(&d.context, repo, &to_verify, cancel)!
	for index in uncached {
		if signature := signatures[ids[index]] { signature.apply(mut result[index]) }
	}
	repo.store_signatures(generation, checked_at, &signatures)
	branches := d.containing_branches(&d.context, repo, &ids, &shallow, cancel)!
	d.flush_index(&d.context, repo)
	for index in 0 .. (if result.len < branches.len { result.len } else { branches.len }) {
		result[index].containing_branches = branches[index].clone()
	}
	return result
}

pub fn (repo &Repo) revision_children(revision &string, directory &string) ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	id := d.resolve(&d.context, repo, revision)!
	rel := repo.rel_path(directory)!
	tree := if rel == '' { id.clone() } else { '${id}:${rel}' }
	args := ['ls-tree', '-z', '--', tree]
	output := repo.command(&args)!
	mut result := []string{}
	for record in output.stdout_str().split('\x00') {
		if index := record.index('\t') {
			prefix := if rel == '' { '' } else { rel + '/' }
			suffix := if record.starts_with('040000 ') { '/' } else { '' }
			result << prefix + record[index + 1..] + suffix
		}
	}
	return result
}

pub fn (repo &Repo) revision_files(revision &string) ![]string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	id := d.resolve(&d.context, repo, revision)!
	args := ['ls-tree', '-r', '-z', '--name-only', '--', id]
	output := repo.command(&args)!
	mut result := []string{}
	for path in output.stdout_str().split('\x00') { if path != '' { result << path.clone() } }
	return result
}

pub fn (repo &Repo) branches() ![]Branch {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	return d.branches(&d.context, repo) or { return err }
}

pub fn (repo &Repo) working_tree_patch(path ?string, against ?string, max_bytes int, cancel gitcli.Cancellation) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	rev := against or { 'HEAD' }
	if rev == '' || rev.starts_with('-') || rev.contains('\x00') {
		return error('invalid revision')
	}
	rel := if value := path { ?string(repo.rel_path(&value)!) } else { ?string(none) }
	cli := repo.cli_repository()
	mut args := gitcli.filter_overrides(&cli, cancel)!
	args << ['--literal-pathspecs', '--no-pager', 'diff', '--no-ext-diff', '--no-textconv']
	args << gitcli.submodule_guards(&cli)
	args << [rev.clone(), '--']
	if value := rel { args << value.clone() }
	output := gitcli.run_bounded(&cli, &args, cancel, max_bytes)!
	return output.stdout_str()
}

pub fn (repo &Repo) config_get(key &string) !Maybe[string] {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	args := ['config', '--get', key.clone()]
	output := repo.raw_command(&args)!
	if output.code == ?int(0) { return some(output.stdout_str().trim_space()) }
	return Maybe[string]{}
}

pub fn (repo &Repo) config_get_bool(key &string) !Maybe[bool] {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	args := ['config', '--type=bool', '--get', '--', key.clone()]
	output := repo.raw_command(&args)!
	text := output.stdout_str().trim_space()
	if output.code == ?int(0) {
		if text == 'true' { return some(true) }
		if text == 'false' { return some(false) }
	}
	if output.code == ?int(1) && output.stderr.len == 0 { return Maybe[bool]{} }
	return error(command_failure(&output, 'config'))
}

pub fn (repo &Repo) set_user_identity(name &string, email &string, global_ bool) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	config_scope := if global_ { '--global' } else { '--local' }
	for entry in [['user.name', name.trim_space()], ['user.email', email.trim_space()]] {
		if entry[1] == '' { return error('${entry[0]} must not be empty') }
		args := ['config', config_scope, entry[0].clone(), entry[1].clone()]
		_ = repo.command(&args)!
	}
}
