module vcsrepo

import gitcli
import os
import rand

fn command_failure(output &gitcli.Output, command string) string {
	mut message := output.stderr.bytestr().trim_space()
	stdout := output.stdout_str().trim_space()
	if message == '' { message = stdout.clone() }
	if message == '' {
		return if code := output.code {
			'git ${command} failed with exit code ${code}'
		} else {
			'git ${command} was terminated'
		}
	}
	return message
}

fn native_resolve(_ &DependencyContext, repo &Repo, revision &string) !string {
	args := ['rev-parse', '--verify', '--end-of-options', revision.clone()]
	out := repo.command(&args)!
	return out.stdout_str().trim_space()
}

struct TreeEntry {
	mode string
	id   string
}

fn native_entry(repo &Repo, path &string, revision &string) !Maybe[TreeEntry] {
	if revision.starts_with(':') {
		stage := revision[1..]
		if stage !in ['', '0', '1', '2', '3'] { return error('invalid index stage :${stage}') }
		expected := if stage == '' { '0' } else { stage.clone() }
		args := ['--literal-pathspecs', 'ls-files', '--stage', '-z', '--', path.clone()]
		output := repo.command(&args)!
		for record in output.stdout.bytestr().split('\x00') {
			if at := record.index('\t') {
				fields := record[..at].split(' ')
				if fields.len == 3 && fields[2] == expected && record[at + 1..] == *path {
					return some(TreeEntry{ mode: fields[0].clone(), id: fields[1].clone() })
				}
			}
		}
		return Maybe[TreeEntry]{}
	}
	d := &repo.cell.get().dependencies
	id := d.resolve(&d.context, repo, revision) or {
		if *revision == 'HEAD' {
			args := ['rev-parse', '--verify', '--quiet', 'HEAD']
			result := repo.raw_command(&args)!
			if !result.success() { return Maybe[TreeEntry]{} }
		}
		return err
	}
	args := ['--literal-pathspecs', 'ls-tree', '-z', id, '--', path.clone()]
	output := repo.command(&args)!
	for record in output.stdout.bytestr().split('\x00') {
		if at := record.index('\t') {
			fields := record[..at].split(' ')
			if fields.len == 3 && record[at + 1..] == *path && fields[1] != 'tree' {
				return some(TreeEntry{ mode: fields[0].clone(), id: fields[2].clone() })
			}
		}
	}
	return Maybe[TreeEntry]{}
}

fn native_blob(_ &DependencyContext, repo &Repo, path &string, revision &string) !Maybe[[]u8] {
	entry := native_entry(repo, path, revision)!
	if entry.values.len == 0 || entry.values[0].mode == '160000' { return Maybe[[]u8]{} }
	args := ['cat-file', 'blob', entry.values[0].id.clone()]
	output := repo.command(&args)!
	return some(output.stdout.clone())
}

fn native_mode_at(_ &DependencyContext, repo &Repo, path &string, revision &string) !Maybe[string] {
	entry := native_entry(repo, path, revision)!
	if entry.values.len == 0 { return Maybe[string]{} }
	return some(entry.values[0].mode.clone())
}

fn native_worktree_mode(_ &DependencyContext, repo &Repo, path &string) !Maybe[string] {
	absolute := os.join_path(repo.cell.get().root_path, *path)
	if os.is_link(absolute) { return some('120000'.to_owned()) }
	if !os.is_file(absolute) { return Maybe[string]{} }
	$if windows {
		return some('100644'.to_owned())
	} $else {
		info := os.stat(absolute) or { return Maybe[string]{} }
		return some(if info.mode & 0o111 != 0 { '100755'.to_owned() } else { '100644'.to_owned() })
	}
}

fn native_is_ignored(_ &DependencyContext, repo &Repo, path &string) !bool {
	args := ['check-ignore', '--quiet', '--no-index', '--', path.clone()]
	result := repo.raw_command(&args)!
	if result.code == ?int(0) { return true }
	if result.code == ?int(1) { return false }
	return error(command_failure(&result, 'check-ignore'))
}

fn native_commit_object(_ &DependencyContext, repo &Repo, revision &string) !CommitObject {
	args := ['rev-parse', '--verify', '--end-of-options', '${*revision}^{commit}']
	resolved := repo.command(&args)!
	id := resolved.stdout_str().trim_space()
	cat_args := ['cat-file', 'commit', id.clone()]
	data := repo.command(&cat_args)!
	return CommitObject{ id: id, data: data.stdout.clone() }
}

fn native_shallow_commits(_ &DependencyContext, repo &Repo) ![]string {
	repo.require_live()!
	path := os.join_path(repo.cell.get().common_directory, 'shallow')
	if !os.exists(path) { return []string{} }
	text := os.read_file(path)!
	mut result := []string{}
	for line in text.split_into_lines() {
		if line.len !in [40, 64] || !line.bytes().all((it >= `0` && it <= `9`) || (it >= `a` && it <= `f`) || (it >= `A` && it <= `F`)) {
			return error('invalid shallow commit id')
		}
		result << line.clone()
	}
	return result
}

fn native_message(_ &DependencyContext, _ &Repo, object &CommitObject) !string {
	text := object.data.bytestr()
	if index := text.index('\n\n') { return text[index + 2..].clone() }
	return ''
}

fn native_signatures(_ &DependencyContext, repo &Repo, commits &[]string, cancel gitcli.Cancellation) !map[string]LogSignature {
	if commits.len == 0 { return map[string]LogSignature{} }
	stdin := (commits.join('\n') + '\n').bytes()
	args := ['log', '--no-walk=unsorted', '--no-show-signature', '--no-notes', '--no-decorate',
		'-z', '--format=%H%x00%G?%x00%GS%x00%GK%x00%GF', '--stdin', '--']
	cli := repo.cli_repository()
	output := gitcli.run_cancellable_stdin(&cli, &args, &stdin, cancel)!
	fields := output.stdout_str().split('\x00')
	mut signatures := map[string]LogSignature{}
	for index := 0; index + 4 < fields.len; index += 5 {
		id := fields[index]
		if id.len !in [40, 64] || !id.bytes().all((it >= `0` && it <= `9`) || (it >= `a` && it <= `f`) || (it >= `A` && it <= `F`)) {
			continue
		}
		code := if fields[index + 1] in ['G', 'U', 'B', 'E', 'X', 'Y', 'R'] {
			fields[index + 1].clone()
		} else {
			'E'
		}
		signatures[id.clone()] = LogSignature{ code: code, signer: fields[index + 2].clone(), key: fields[index + 3].clone(), fingerprint: fields[index + 4].clone() }
	}
	return signatures.clone()
}

fn native_containing_branches(_ &DependencyContext, repo &Repo, commits &[]string, _ &[]string, cancel gitcli.Cancellation) ![][]string {
	cli := repo.cli_repository()
	mut result := [][]string{cap: commits.len}
	for commit in commits {
		cancelled(cancel)!
		args := ['for-each-ref', '--contains', commit.clone(), '--format=%(refname:short)', 'refs/heads',
			'refs/remotes']
		out := gitcli.run_cancellable(&cli, &args, cancel)!
		mut names := out.stdout_str().split_into_lines().filter(it != '')
		names.sort()
		result << names.clone()
	}
	return result
}

// The default adapter computes answers directly and has no buffered persistent index.
fn native_flush_index(_ &DependencyContext, _ &Repo) {}

fn native_open_index(_ &DependencyContext, _ &Repo, path &string) { os.mkdir_all(*path) or {} }

fn native_ref_decorations(_ &DependencyContext, repo &Repo) !map[string][]string {
	args := ['for-each-ref',
		'--format=%(refname)%00%(objectname)%00%(*objectname)%00%(objecttype)%00%(*objecttype)',
		'refs/heads', 'refs/remotes', 'refs/tags']
	out := repo.command(&args)!
	mut result := map[string][]string{}
	for line in out.stdout_str().split_into_lines() {
		fields := line.split('\x00')
		if fields.len < 5 { continue }
		id := if fields[4] == 'commit' {
			fields[2].clone()
		} else if fields[3] == 'commit' {
			fields[1].clone()
		} else {
			continue
		}
		name := if fields[0].starts_with('refs/heads/') {
			fields[0]['refs/heads/'.len..].clone()
		} else if fields[0].starts_with('refs/remotes/') {
			fields[0]['refs/remotes/'.len..].clone()
		} else {
			'tag: ' + fields[0]['refs/tags/'.len..]
		}
		result[id] << name
	}
	head := native_head(&EmptyContext{}, repo)!
	head_commit := head.commit or { '' }
	if head_commit != '' { result[head_commit.clone()] << 'HEAD' }
	return result
}

fn native_head(_ &DependencyContext, repo &Repo) !HeadState {
	repo.require_live()!
	branch_args := ['symbolic-ref', '-q', 'HEAD']
	branch := repo.raw_command(&branch_args)!
	if !branch.success() && branch.code != ?int(1) {
		return error(command_failure(&branch, 'symbolic-ref'))
	}
	commit_args := ['rev-parse', '--verify', '--quiet', 'HEAD']
	commit := repo.raw_command(&commit_args)!
	return HeadState{
		branch: if branch.success() {
			?string(short_reference_name(branch.stdout_str().trim_space()))
		} else {
			?string(none)
		}
		commit: if commit.success() {
			?string(commit.stdout_str().trim_space())
		} else {
			?string(none)
		}
	}
}

fn short_reference_name(name string) string {
	for prefix in ['refs/heads/', 'refs/tags/', 'refs/remotes/'] {
		if name.starts_with(prefix) { return name[prefix.len..].clone() }
	}
	return name
}

fn native_operation(_ &DependencyContext, repo &Repo) !Maybe[string] {
	repo.require_live()!
	dir := repo.cell.get().git_directory.clone()
	if os.is_dir(os.join_path(dir, 'rebase-apply')) {
		return some(if os.is_file(os.join_path(dir, 'rebase-apply', 'rebasing')) {
			'rebase'.to_owned()
		} else {
			'am'.to_owned()
		})
	}
	if os.is_dir(os.join_path(dir, 'rebase-merge')) { return some('rebase'.to_owned()) }
	for item in [['MERGE_HEAD', 'merge'], ['CHERRY_PICK_HEAD', 'cherry-pick'],
		['REVERT_HEAD', 'revert'], ['BISECT_LOG', 'bisect']] {
		if os.is_file(os.join_path(dir, item[0])) { return some(item[1].clone()) }
	}
	todo := os.read_file(os.join_path(dir, 'sequencer', 'todo')) or { return Maybe[string]{} }
	words := todo.all_before('\n').fields()
	if words.len != 0 {
		if words[0] == 'pick' { return some('cherry-pick'.to_owned()) }
		if words[0] == 'revert' { return some('revert'.to_owned()) }
	}
	return Maybe[string]{}
}

fn native_require_checked_out_branch(_ &DependencyContext, repo &Repo, branch &string, cancel gitcli.Cancellation) ! {
	cancelled(cancel)!
	args := ['symbolic-ref', '-q', 'HEAD']
	cli := repo.cli_repository()
	out := gitcli.run_cancellable_raw(&cli, &args, cancel)!
	if out.stdout_str().trim_space() != 'refs/heads/${*branch}' {
		return error("Branch '${*branch}' is no longer checked out")
	}
}

fn native_pull_tag_config(_ &DependencyContext, repo &Repo, tags FetchTagsMode) ![]string {
	if tags == .auto { return []string{} }
	prune := if tags == .sync { 'true' } else { 'false' }
	mut result := ['fetch.pruneTags=${prune}']
	head := repo.head()!
	if branch := head.branch {
		key := 'branch.${branch}.remote'
		remote := repo.config_get(&key)!
		if remote.values.len > 0 { result << 'remote.${remote.values[0]}.pruneTags=${prune}' }
	}
	return result
}

fn fetch_tag_args(mode FetchTagsMode, prune bool) []string {
	mut args := []string{}
	if prune || mode == .sync { args << '--prune' }
	match mode {
		.auto {}
		.sync { args << '--prune-tags' }
		.always { args << ['--tags', '--no-prune-tags'] }
		.never { args << ['--no-tags', '--no-prune-tags'] }
	}
	return args
}

fn native_merge_file(_ &DependencyContext, repo &Repo, ours &string, base &string, theirs &string) !string {
	dir := os.join_path(os.temp_dir(), 'openidea-vcs-merge-' + rand.uuid_v4())
	os.mkdir(dir)!
	defer { os.rmdir_all(dir) or {} }
	o := os.join_path(dir, 'ours')
	b := os.join_path(dir, 'base')
	t := os.join_path(dir, 'theirs')
	os.write_file(o, *ours)!
	os.write_file(b, *base)!
	os.write_file(t, *theirs)!
	args := ['merge-file', '-p', '--diff3', '-L', 'yours', '-L', 'base', '-L', 'theirs', o, b,
		t]
	out := repo.raw_command(&args)!
	if code := out.code {
		if code >= 0 { return out.stdout_str() }
	}
	return error(command_failure(&out, 'merge-file'))
}
