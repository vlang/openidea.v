module agentworktree

import gitcli
import os

pub interface Context {
	description() string
}

pub struct EmptyContext {}

pub fn (_ EmptyContext) description() string { return 'agent worktree native services' }

// Every callback is an imported primitive from another source file. Source-local
// attribution, acceptance and rollback policy always remain in this module.
// The retained context owns callback backing state; callbacks borrow it.
pub struct Services {
pub:
	context            Context = EmptyContext{}
	discover           fn (&Context, &string) ![]Repository                        = native_discover
	repositories       fn (&Context, &string) ![]string                            = missing_repositories
	head               fn (&Context, &Repository) !Head                            = native_head
	branch_info        fn (&Context, &Repository) !Head                            = native_head
	merge_base         fn (&Context, &Repository, &string, &string) !Content       = native_merge_base
	add_worktree       fn (&Context, &Repository, &string, &string, &string) !     = native_add_worktree
	remove_worktree    fn (&Context, &Repository, &string, bool) !                 = native_remove_worktree
	status             fn (&Context, &Repository) ![]FileStatus                    = missing_status
	diff_worktree      fn (&Context, &Repository, &string) ![]ChangedFile          = missing_diff_worktree
	numstat_worktree   fn (&Context, &Repository, &string) ![]Numstat              = missing_numstat_worktree
	log                fn (&Context, &Repository, &string) ![]Commit               = missing_log
	commit_files       fn (&Context, &Repository, &string) ![]ChangedFile          = missing_commit_files
	diff_numstat       fn (&Context, &Repository, &string, &string) ![]Numstat     = missing_diff_numstat
	diff_revisions     fn (&Context, &Repository, &string, &string) ![]ChangedFile = missing_diff_revisions
	file_bytes         fn (&Context, &Repository, &string, &string) !Content       = native_file_bytes
	line_diff          fn (&Context, &string, &string) []LineHunk                  = missing_line_diff
	load_encoding      fn (&Context, &string) !string       = missing_load_encoding
	encoding_for_label fn (&Context, &string) ?string       = missing_encoding_for_label
	detect_encoding    fn (&Context, &[]u8) string          = missing_detect_encoding
	decode             fn (&Context, &string, &[]u8) string = missing_decode
	decode_raw         fn (&Context, &string, &[]u8) string = missing_decode_raw
}

fn missing_repositories(_ &Context, _ &string) ![]string {
	return error('agentworktree imported ide_vcs::Repos::discover adapter is unavailable')
}

fn missing_status(_ &Context, _ &Repository) ![]FileStatus {
	return error('agentworktree imported Repo::status adapter is unavailable')
}

fn missing_diff_worktree(_ &Context, _ &Repository, _ &string) ![]ChangedFile {
	return error('agentworktree imported Repo::diff_with_worktree adapter is unavailable')
}

fn missing_numstat_worktree(_ &Context, _ &Repository, _ &string) ![]Numstat {
	return error('agentworktree imported Repo::numstat_with_worktree adapter is unavailable')
}

fn missing_log(_ &Context, _ &Repository, _ &string) ![]Commit {
	return error('agentworktree imported Repo::log adapter is unavailable')
}

fn missing_commit_files(_ &Context, _ &Repository, _ &string) ![]ChangedFile {
	return error('agentworktree imported Repo::commit_files adapter is unavailable')
}

fn missing_diff_numstat(_ &Context, _ &Repository, _ &string, _ &string) ![]Numstat {
	return error('agentworktree imported Repo::diff_numstat adapter is unavailable')
}

fn missing_diff_revisions(_ &Context, _ &Repository, _ &string, _ &string) ![]ChangedFile {
	return error('agentworktree imported Repo::diff_revisions adapter is unavailable')
}

fn missing_line_diff(_ &Context, _ &string, _ &string) []LineHunk {
	panic('agentworktree imported ide_vcs::diff_hunks Histogram adapter is unavailable')
}

fn missing_load_encoding(_ &Context, _ &string) !string {
	return error('agentworktree imported ide_vfs::load_text adapter is unavailable')
}

fn missing_encoding_for_label(_ &Context, _ &string) ?string {
	panic('agentworktree imported encoding_rs::Encoding::for_label adapter is unavailable')
}

fn missing_detect_encoding(_ &Context, _ &[]u8) string {
	panic('agentworktree imported ide_vfs::detect_encoding adapter is unavailable')
}

fn missing_decode(_ &Context, _ &string, _ &[]u8) string {
	panic('agentworktree imported encoding_rs::Encoding::decode adapter is unavailable')
}

fn missing_decode_raw(_ &Context, _ &string, _ &[]u8) string {
	panic('agentworktree imported ide_vcs::text_encoding::decode_raw adapter is unavailable')
}

fn cli(repo &Repository) gitcli.Repository {
	return gitcli.Repository{ root: repo.root.clone(), executable: repo.executable, execution_allowed: repo.execution_allowed }
}

fn run_raw(repo &Repository, args []string) !gitcli.Output {
	working := cli(repo)
	input := []u8{}
	return gitcli.run_raw(&working, &args, &input) or { return err }
}

fn run(repo &Repository, args []string) !gitcli.Output {
	working := cli(repo)
	input := []u8{}
	return gitcli.run(&working, &args, &input) or { return err }
}

fn native_discover(_ &Context, path &string) ![]Repository {
	start := if os.is_file(*path) { os.dir(*path) } else { path.clone() }
	probe := Repository{ root: start }
	root_result := run_raw(&probe, ['rev-parse', '--show-toplevel'])!
	if !root_result.success() {
		message := root_result.stderr.bytestr()
		if message.contains('not a git repository') || message.contains('must be run in a work tree') {
			return []Repository{}
		}
		return error(message)
	}
	root := os.abs_path(root_result.stdout_str().trim_space())
	result := run(&probe, ['rev-parse', '--absolute-git-dir', '--git-common-dir'])!
	lines := result.stdout_str().split_into_lines()
	if lines.len < 2 { return error('Git did not report repository metadata directories') }
	common := if os.is_abs_path(lines[1]) {
		lines[1].clone()
	} else {
		path_join(probe.root, lines[1])
	}
	return [Repository{ root: root, metadata: [os.norm_path(lines[0]), os.norm_path(common)] }]
}

fn native_head(_ &Context, repo &Repository) !Head {
	if !os.is_dir(repo.root) || repo.metadata.len == 0 || !os.is_dir(repo.metadata[0]) {
		return worktree_error(.unavailable, 'git repository worktree or metadata directory is no longer available')
	}
	head := run_raw(repo, ['rev-parse', '--verify', '--quiet', 'HEAD'])!
	branch := run_raw(repo, ['symbolic-ref', '--quiet', 'HEAD'])!
	if !branch.success() && branch.code != ?int(1) { return error(branch.stderr.bytestr()) }
	name := branch.stdout_str().trim_space()
	return Head{
		branch: if branch.success() {
			?string(if name.starts_with('refs/heads/') {
				name['refs/heads/'.len..].clone()
			} else {
				name.clone()
			})
		} else {
			?string(none)
		}
		commit: if head.success() { ?string(head.stdout_str().trim_space()) } else { ?string(none) }
	}
}

fn native_merge_base(_ &Context, repo &Repository, first &string, second &string) !Content {
	output := run_raw(repo, ['merge-base', '--', first.clone(), second.clone()])!
	if output.success() { return content(output.stdout_str().trim_space().bytes()) }
	if output.code == ?int(1) || output.stderr.bytestr().contains('Not a valid') || output.stderr.bytestr().contains('not a valid') {
		return Content{}
	}
	return error(output.stderr.bytestr())
}

fn native_add_worktree(_ &Context, repo &Repository, path &string, base &string, branch &string) ! {
	_ = run(repo, ['worktree', 'add', '-b', branch.clone(), '--', path.clone(), base.clone()])!
}

fn native_remove_worktree(_ &Context, repo &Repository, path &string, force bool) ! {
	mut args := ['worktree', 'remove']
	if force { args << '--force' }
	args << ['--', path.clone()]
	_ = run(repo, args)!
}

fn native_file_bytes(_ &Context, repo &Repository, path &string, revision &string) !Content {
	relative_path := relative_file(&repo.root, path)!
	rel := relative_path.replace(os.path_separator, '/')
	resolved := run(repo, ['rev-parse', '--verify', '--end-of-options', revision.clone()])!
	id := resolved.stdout_str().trim_space()
	listed := run(repo, ['--literal-pathspecs', 'ls-tree', '-z', id, '--', rel.clone()])!
	for row in listed.stdout.bytestr().split('\x00') {
		at := row.index('\t') or { continue }
		fields := row[..at].split(' ')
		if fields.len != 3 || row[at + 1..] != rel || fields[1] != 'blob' { continue }
		output := run(repo, ['cat-file', 'blob', fields[2].clone()])!
		return content(output.stdout.clone())
	}
	return Content{}
}
