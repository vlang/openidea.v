module agentworktree

import os
import rand
import time

$if windows {
	#include "@VMODROOT/agentworktree/windows_fixture.h"
}

fn C.openidea_agent_lock_file(&char) u64
fn C.openidea_agent_unlock_file(u64)
fn C.openidea_agent_locked_remove_error(&char) int

struct WindowsLockedFile implements Drop {
mut:
	handle u64
}

fn (mut resource WindowsLockedFile) drop() {
	$if windows {
		if resource.handle != 0 {
			C.openidea_agent_unlock_file(resource.handle)
			resource.handle = 0
		}
	}
}

fn release_windows_lock(resource WindowsLockedFile) {
	time.sleep(800 * time.millisecond)
	mut owner := resource
	owner.drop()
}

struct RetryFailures {
mut:
	failures u32
	calls    u32
	vanish   bool
}

fn (mut operation RetryFailures) run() ! {
	operation.calls++
	if operation.vanish && operation.calls > 1 { return error_with_code('not found', 2) }
	if operation.calls <= operation.failures { return error_with_code('sharing violation', 32) }
}

// These native Git adapters are deterministic test fixtures for unselected VCS
// engines. They are deliberately confined to test discovery, not production
// defaults or a claim that the full status/history/Histogram engines were ported.
fn fixture_services() Services {
	return Services{
		repositories:       fixture_repositories
		status:             fixture_status
		diff_worktree:      fixture_diff_worktree
		numstat_worktree:   fixture_numstat_worktree
		log:                fixture_log
		commit_files:       fixture_commit_files
		diff_numstat:       fixture_diff_numstat
		diff_revisions:     fixture_diff_revisions
		line_diff:          fixture_line_diff
		load_encoding:      fixture_load_encoding
		encoding_for_label: fixture_encoding_for_label
		detect_encoding:    fixture_detect_encoding
		decode:             fixture_decode
		decode_raw:         fixture_decode
	}
}

fn fixture_runtime() Worktrees { return new_worktrees(fixture_services()) }

fn fixture_root() string {
	path := os.join_path(os.temp_dir(), 'openidea-agentworktree-' + rand.uuid_v4())
	os.mkdir_all(path) or { panic(err) }
	return os.real_path(path)
}

fn git(directory &string, args []string) {
	repository := Repository{ root: directory.clone(), execution_allowed: true }
	mut full := ['-c', 'user.name=t', '-c', 'user.email=t@t', '-c', 'commit.gpgsign=false', '-c',
		'core.autocrlf=false']
	full << args
	_ = run(&repository, full) or { panic(err) }
}

fn fixture_init(path &string, text string) {
	os.mkdir_all(*path) or { panic(err) }
	git(path, ['init', '-q', '-b', 'main'])
	os.write_file(os.join_path(*path, 'a.txt'), text) or { panic(err) }
	git(path, ['add', '.'])
	git(path, ['commit', '-q', '-m', 'init'])
}

fn fixture_write(path &string, text string) {
	os.mkdir_all(os.dir(*path)) or { panic(err) }
	os.write_file(*path, text) or { panic(err) }
}

fn fixture_repositories(context &Context, cwd &string) ![]string {
	mut found := []string{}
	containing := native_discover(context, cwd)!
	if containing.len != 0 { found << containing[0].root.clone() }
	mut pending := [cwd.clone()]
	for pending.len != 0 {
		directory := pending.pop()
		if os.is_dir(os.join_path(directory, '.git')) && directory !in found {
			found << directory.clone()
		}
		entries := os.ls(directory) or { continue }
		for entry in entries {
			if entry == '.git' { continue }
			path := os.join_path(directory, entry)
			if os.is_dir(path) && !os.is_link(path) { pending << path }
		}
	}
	found.sort()
	return found
}

fn fixture_change(code u8) ?ChangeKind {
	return match code {
		`A` { ChangeKind.added }
		`D` { ChangeKind.deleted }
		`R`, `C` { ChangeKind.renamed }
		`?` { ChangeKind.untracked }
		`!` { ChangeKind.ignored }
		`U` { ChangeKind.conflicted }
		`M`, `T` { ChangeKind.modified }
		else { none }
	}
}

fn fixture_status(_ &Context, repository &Repository) ![]FileStatus {
	result := run(repository, ['status', '--porcelain=v1', '-z', '--untracked-files=all'])!
	rows := result.stdout.bytestr().split('\x00')
	mut output := []FileStatus{}
	mut index := 0
	for index < rows.len {
		row := rows[index].clone()
		index++
		if row.len < 4 { continue }
		path := row[3..].clone()
		mut old := ?string(none)
		if (row[0] in [`R`, `C`] || row[1] in [`R`, `C`]) && index < rows.len {
			old = rows[index].clone()
			index++
		}
		output << FileStatus{ path: path_join(&repository.root, &path), rel_path: path, staged: fixture_change(row[0]), unstaged: fixture_change(row[1]), renamed_from: old }
	}
	return output
}

fn fixture_changed(repository &Repository, args []string) ![]ChangedFile {
	result := run(repository, args)!
	rows := result.stdout.bytestr().split('\x00')
	mut output := []ChangedFile{}
	mut index := 0
	for index + 1 < rows.len {
		status := rows[index].clone()
		index++
		if status == '' { continue }
		first := rows[index].clone()
		index++
		mut path := first.clone()
		mut old := ?string(none)
		if status[0] in [`R`, `C`] && index < rows.len {
			old = first.clone()
			path = rows[index].clone()
			index++
		}
		kind := fixture_change(status[0]) or { ChangeKind.modified }
		output << ChangedFile{ path: path, kind: kind, old_path: old }
	}
	return output
}

fn fixture_diff_worktree(_ &Context, repository &Repository, revision &string) ![]ChangedFile {
	return fixture_changed(repository, ['diff', '--no-ext-diff', '--no-textconv', '--name-status',
		'-z', '-M', revision.clone(), '--']) or { return err }
}

fn fixture_diff_revisions(_ &Context, repository &Repository, first &string, second &string) ![]ChangedFile {
	return fixture_changed(repository, ['diff', '--no-ext-diff', '--no-textconv', '--name-status',
		'-z', '-M', first.clone(), second.clone(), '--']) or { return err }
}

fn fixture_numstat(repository &Repository, revisions []string) ![]Numstat {
	mut args := ['diff', '--no-ext-diff', '--no-textconv', '--numstat', '-z', '-M']
	args << revisions
	args << '--'
	result := run(repository, args)!
	rows := result.stdout.bytestr().split('\x00')
	mut output := []Numstat{}
	mut index := 0
	for index < rows.len {
		row := rows[index].clone()
		index++
		fields := row.split('\t')
		if fields.len < 3 { continue }
		mut path := fields[2..].join('\t')
		if path == '' && index + 1 < rows.len {
			index++
			path = rows[index].clone()
			index++
		}
		output << Numstat{ path: path, added: fields[0].u32(), removed: fields[1].u32() }
	}
	return output
}

fn fixture_numstat_worktree(_ &Context, repository &Repository, revision &string) ![]Numstat {
	return fixture_numstat(repository, [revision.clone()]) or { return err }
}

fn fixture_diff_numstat(_ &Context, repository &Repository, first &string, second &string) ![]Numstat {
	return fixture_numstat(repository, [first.clone(), second.clone()]) or { return err }
}

fn fixture_log(_ &Context, repository &Repository, range_ &string) ![]Commit {
	result := run(repository, ['log', '-z', '--format=%H%x00%h%x00%s%x00%B%x00%ct%x00%P',
		range_.clone(), '--'])!
	fields := result.stdout.bytestr().split('\x00')
	mut output := []Commit{}
	for index := 0; index + 5 < fields.len; index += 6 {
		parents := if fields[index + 5] == '' { []string{} } else { fields[index + 5].split(' ') }
		output << Commit{ id: fields[index].clone(), short_id: fields[index + 1].clone(), summary: fields[index + 2].clone(), message: fields[index + 3].clone(), time_ms: fields[index + 4].f64() * 1000, parents: parents }
	}
	return output
}

fn fixture_commit_files(context &Context, repository &Repository, commit &string) ![]ChangedFile {
	result := run(repository, ['rev-list', '--parents', '-n', '1', commit.clone(), '--'])!
	fields := result.stdout_str().trim_space().split(' ')
	if fields.len > 1 {
		return fixture_diff_revisions(context, repository, &fields[1], commit) or { return err }
	}
	return fixture_changed(repository, ['diff-tree', '--root', '--no-commit-id', '-r', '--name-status',
		'-z', '-M', commit.clone(), '--']) or { return err }
}

fn fixture_line_diff(_ &Context, old &string, current &string) []LineHunk {
	previous := old.replace('\r\n', '\n').replace('\r', '\n').trim_right('\n').split('\n')
	next := current.replace('\r\n', '\n').replace('\r', '\n').trim_right('\n').split('\n')
	m := if *old == '' { 0 } else { previous.len }
	n := if *current == '' { 0 } else { next.len }
	mut lengths := []int{len: (m + 1) * (n + 1)}
	for i in 1 .. m + 1 {
		for j in 1 .. n + 1 {
			lengths[i * (n + 1) + j] = if previous[i - 1] == next[j - 1] {
				lengths[(i - 1) * (n + 1) + j - 1] + 1
			} else {
				a := lengths[(i - 1) * (n + 1) + j]
				b := lengths[i * (n + 1) + j - 1]
				if a > b { a } else { b }
			}
		}
	}
	lcs := lengths[m * (n + 1) + n]
	return [LineHunk{ lines: u32(n - lcs), old_lines: u32(m - lcs) }]
}

fn fixture_load_encoding(_ &Context, path &string) !string {
	_ = os.read_bytes(*path)!
	return 'utf-8'.to_owned()
}

fn fixture_encoding_for_label(_ &Context, label &string) ?string {
	if label.to_lower() in ['utf-8', 'utf8'] { return 'utf-8'.to_owned() }
	return none
}

fn fixture_detect_encoding(_ &Context, _ &[]u8) string { return 'utf-8'.to_owned() }

fn fixture_decode(_ &Context, _ &string, bytes &[]u8) string {
	if bytes.len >= 3 && bytes[0] == 0xef && bytes[1] == 0xbb && bytes[2] == 0xbf {
		body := bytes[3..].clone()
		return lossy_utf8(&body)
	}
	return lossy_utf8(bytes)
}

fn accept_repo() (string, string, Created) {
	root := fixture_root()
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'one\ntwo\n')
	fixture_write(os.join_path(repo, 'gone.txt'), 'bye\n')
	git(&repo, ['add', '.'])
	git(&repo, ['commit', '-q', '-m', 'gone'])
	work := fixture_runtime()
	directory := os.join_path(root, 'wt')
	title := 'Edit A'
	created := work.create(&repo, &directory, &title, none) or { panic(err) }
	return root, repo, created
}

fn listed(work &Worktrees, cwd &string, base &string) []AgentChange {
	return without_untouched(work.changes(cwd, base) or { panic(err) }, &map[string]Stamp{})
}

fn change_names(changes &[]AgentChange) []string {
	mut names := []string{}
	for change in changes { names << change.rel_path.clone() }
	return names
}

fn skipped_names(changes &[]AgentAcceptSkipped) []string {
	mut names := []string{}
	for change in changes { names << change.path.clone() }
	return names
}

fn test_removing_is_retried_while_a_file_is_still_in_use() {
	for failures in [u32(0), 3, remove_attempts - 1, remove_attempts] {
		mut operation := RetryFailures{ failures: failures }
		mut okay := true
		retrying(remove_attempts, 0, mut operation) or { okay = false }
		assert okay == (failures < remove_attempts)
		assert operation.calls == if failures + 1 < remove_attempts {
			failures + 1
		} else {
			remove_attempts
		}
	}
	mut operation := RetryFailures{ failures: 1, vanish: true }
	retrying(remove_attempts, 0, mut operation) or { panic(err) }
	assert operation.calls == 2
}

fn test_slugs_are_branch_safe() {
	for title, expected in {
		'Fix lexer UTF-16 columns!': 'fix-lexer-utf-16-columns'
		'修复 lexer 越界':           'lexer'
		'修复越界':                  'task'
	} {
		assert slugify(&title) == expected
	}
	long := 'a'.repeat(50)
	assert slugify(&long).len == 32
	base := 'x'
	assert unique_slug(&base, fn (name &string) bool { return *name in ['x', 'x-2'] }) == 'x-3'
}

fn test_outside_a_repository_there_is_nothing_to_compare() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	directory := os.join_path(root, 'plain')
	os.mkdir(directory) or { panic(err) }
	fixture_write(os.join_path(directory, 'a.txt'), 'one\n')
	work := fixture_runtime()
	head := 'HEAD'
	assert (work.changes(&directory, &head) or { panic(err) }).len == 0
	assert (work.snapshot(&directory) or { panic(err) }).len == 0
	assert !(work.file_at(&directory, os.join_path(directory, 'a.txt'), &head) or { panic(err) }).present
	title := 'Edit A'
	if _ := work.create(&directory, os.join_path(root, 'wt'), &title, none) {
		assert false
	}
	work.remove(&directory, &root, &directory) or { return }
	assert false
}

fn test_worktree_changes_are_listed_against_the_base() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'one\ntwo\n')
	work := fixture_runtime()
	directory := os.join_path(root, 'wt')
	title := 'Edit A'
	created := work.create(&repo, &directory, &title, none) or { panic(err) }
	assert created.branch == 'agent/edit-a' && created.base == 'main'
	fixture_write(os.join_path(created.path, 'a.txt'), 'one\nTWO\nthree\n')
	fixture_write(os.join_path(created.path, 'new.txt'), 'x\ny\n')
	got := work.changes(&created.path, &created.base_commit) or { panic(err) }
	assert change_names(&got) == ['a.txt', 'new.txt']
	assert got[0].kind == .modified && got[0].added == 2 && got[0].removed == 1
	assert got[1].kind == .added && got[1].added == 2 && got[1].removed == 0
	old := work.file_at(&created.path, os.join_path(created.path, 'a.txt'), &created.base_commit) or { panic(err) }
	assert old.present && old.value == 'one\ntwo\n'
	before := work.snapshot(&created.path) or { panic(err) }
	fixture_write(os.join_path(created.path, 'b.txt'), 'b\n')
	head := 'HEAD'
	first := without_untouched(work.changes(&created.path, &head) or { panic(err) }, &before)
	assert change_names(&first) == ['b.txt']
	time.sleep(10 * time.millisecond)
	fixture_write(os.join_path(created.path, 'new.txt'), 'x\ny\nz\n')
	second := without_untouched(work.changes(&created.path, &head) or { panic(err) }, &before)
	assert change_names(&second) == ['b.txt', 'new.txt']
	other := work.create(&repo, &directory, &title, none) or { panic(err) }
	assert other.branch == 'agent/edit-a-2'
	work.remove(&repo, &directory, &created.path) or { panic(err) }
	assert !os.exists(created.path)
}

fn test_a_project_with_nested_repositories_sees_changes_in_each_one() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	nested := os.join_path(root, 'libs', 'validation')
	deeper := os.join_path(nested, 'pkg', 'sdk')
	for repo in [root.clone(), nested.clone(), deeper.clone()] { fixture_init(&repo, 'one\n') }
	work := fixture_runtime()
	assert work.spans_repos(&root)
	fixture_write(os.join_path(root, 'mine.txt'), "the user's\n")
	before := work.snapshot(&root) or { panic(err) }
	assert sorted_keys(&before) == ['mine.txt']
	for repo in [root.clone(), nested.clone(), deeper.clone()] {
		fixture_write(os.join_path(repo, 'a.txt'), 'two\n')
	}
	fixture_write(os.join_path(nested, 'b.txt'), 'new\n')
	at := local(root.clone(), none)
	changed := at.changes(&work, &before, &Touched{}) or { panic(err) }
	assert change_names(&changed) == ['a.txt', 'libs/validation/a.txt', 'libs/validation/b.txt',
		'libs/validation/pkg/sdk/a.txt']
	assert changed[0].repo == ?string(root) && changed[1].repo == ?string(nested) && changed[3].repo == ?string(deeper)
	assert (at.grouped_changes(&work, &before) or { panic(err) }).uncommitted.len == 4
	head := 'HEAD'
	assert (work.file_at(&root, os.join_path(nested, 'a.txt'), &head) or { panic(err) }).value == 'one\n'
	rev := at.rev(&work) or { panic(err) }
	for change in changed {
		work.restore(&root, &rev, change, &before, &MaybeString{}) or { panic(err) }
	}
	for repo in [root.clone(), nested.clone(), deeper.clone()] {
		assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'one\n'
	}
	assert !os.exists(os.join_path(nested, 'b.txt')) && os.exists(os.join_path(root, 'mine.txt'))
	os.rm(os.join_path(deeper, 'a.txt')) or { panic(err) }
	touched := touched(['libs/validation/pkg/sdk/a.txt'])
	removed := at.changes(&work, &before, &touched) or { panic(err) }
	assert removed.len == 1 && removed[0].repo == ?string(deeper) && removed[0].kind == .deleted
}

fn test_attributed_changes_only_diff_the_owning_checkout() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	for number in 0 .. 15 {
		repo := os.join_path(root, 'repo${number:02}')
		fixture_init(&repo, 'one\n')
		fixture_write(os.join_path(repo, 'a.txt'), 'two\n')
	}
	work := fixture_runtime()
	at := local(root.clone(), none)
	before := map[string]Stamp{}
	all := at.changes(&work, &before, &Touched{}) or { panic(err) }
	one := touched(['repo07/a.txt'])
	selected := at.changes(&work, &before, &one) or { panic(err) }
	empty := at.changes(&work, &before, &touched([]string{})) or { panic(err) }
	assert all.len == 15
	assert selected == made_by_task(all.clone(), &one)
	assert empty.len == 0
	// A provider failing outside the chosen checkout proves owner filtering occurs
	// before diff/numstat dispatch, not merely after reading every repository.
	guarded := new_worktrees(Services{ ...fixture_services(), diff_worktree: only_repo_seven_diff })
	assert (at.changes(&guarded, &before, &one) or { panic(err) }) == selected
	assert (at.changes(&guarded, &before, &touched([]string{})) or { panic(err) }).len == 0
}

fn only_repo_seven_diff(context &Context, repository &Repository, revision &string) ![]ChangedFile {
	if os.file_name(repository.root) != 'repo07' { return error('diffed an unrelated repository') }
	return fixture_diff_worktree(context, repository, revision) or { return err }
}

fn test_a_turn_copies_only_what_changed_since_the_last_one() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'base\n')
	dir := os.join_path(root, 'turn')
	work := fixture_runtime()
	fixture_write(os.join_path(repo, 'a.txt'), 'turn 1\n')
	fixture_write(os.join_path(repo, 'b.txt'), 'b\n')
	first := work.start_turn(&repo, &dir) or { panic(err) }
	assert sorted_keys(&first.saved) == ['a.txt', 'b.txt']
	a := 'a.txt'
	b := 'b.txt'
	fixture_write(os.join_path(dir, first.copy_name(&b) or { panic('missing copy') }), 'kept\n')
	time.sleep(10 * time.millisecond)
	fixture_write(os.join_path(repo, 'a.txt'), 'turn two\n')
	second := work.start_turn(&repo, &dir) or { panic(err) }
	assert sorted_keys(&second.saved) == ['a.txt', 'b.txt']
	assert os.read_file(os.join_path(dir, second.copy_name(&a) or { panic('missing') })) or { panic(err) } == 'turn two\n'
	assert os.read_file(os.join_path(dir, second.copy_name(&b) or { panic('missing') })) or { panic(err) } == 'kept\n'
	at := work.turn_repos(&repo) or { panic(err) }
	assert (work.at_turn_start(&at, &a, &first, &dir) or { panic(err) }).bytes.bytestr() == 'turn 1\n'
	git(&repo, ['checkout', '--', 'a.txt'])
	third := work.start_turn(&repo, &dir) or { panic(err) }
	assert sorted_keys(&third.saved) == ['b.txt']
	assert (work.at_turn_start(&at, &a, &third, &dir) or { panic(err) }).bytes.bytestr() == 'base\n'
	prune_turn_copies(&dir, &[third.clone()])
	assert (os.ls(dir) or { panic(err) }).len == 1
	assert os.read_file(os.join_path(dir, third.copy_name(&b) or { panic('missing') })) or { panic(err) } == 'kept\n'
}

fn test_put_back_removes_new_name_before_writing_old_name_for_case_only_rename() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'upper\n')
	git(&repo, ['mv', 'a.txt', 'A.txt'])
	git(&repo, ['commit', '-q', '-m', 'upper'])
	dir := os.join_path(root, 'turn')
	work := fixture_runtime()
	start := work.start_turn(&repo, &dir) or { panic(err) }
	git(&repo, ['mv', 'A.txt', 'a.txt'])
	changed := work.changed_in_turn(&repo, &start) or { panic(err) }
	planned := work.rewind(&repo, &start, &dir, &changed.all) or { panic(err) }
	_ = put_back(planned, &map[string]Stamp{}, &MaybeString{}) or { panic(err) }
	assert os.read_file(os.join_path(repo, 'A.txt')) or { panic(err) } == 'upper\n'
	assert (os.ls(repo) or { panic(err) }).filter(it != '.git') == ['A.txt']
}

fn test_a_turns_start_is_found_through_another_spelling_of_the_checkout() {
	$if !windows {
		root := fixture_root()
		defer { os.rmdir_all(root) or {} }
		repo := os.join_path(root, 'repo')
		fixture_init(&repo, 'base\n')
		work := fixture_runtime()
		dir := os.join_path(root, 'turn')
		fixture_write(os.join_path(repo, 'a.txt'), 'turn 1\n')
		start := work.start_turn(&repo, &dir) or { panic(err) }
		fixture_write(os.join_path(repo, 'a.txt'), 'turn 2\n')
		fixture_write(os.join_path(repo, 'new.txt'), 'new\n')
		link := os.join_path(root, 'link')
		os.symlink(repo, link) or { panic(err) }
		for at in [repo.clone(), link.clone()] {
			assert (work.turn_text(&repo, os.join_path(at, 'a.txt'), &start, &dir) or { panic(err) }).value == 'turn 1\n'
			assert !(work.turn_text(&repo, os.join_path(at, 'new.txt'), &start, &dir) or { panic(err) }).present
		}
		if _ := work.turn_text(&repo, os.join_path(root, 'elsewhere.txt'), &start, &dir) {
			assert false
		}
	}
}

fn test_commits_since_the_base_are_listed_with_their_files() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'one\n')
	work := fixture_runtime()
	title := 'Edit A'
	created := work.create(&repo, os.join_path(root, 'wt'), &title, none) or { panic(err) }
	assert (work.commits(&created.path, &created.base_commit, &created.base_commit) or { panic(err) }).len == 0
	fixture_write(os.join_path(created.path, 'a.txt'), 'one\ntwo\n')
	git(&created.path, ['add', '.'])
	git(&created.path, ['commit', '-q', '-m', 'change a'])
	fixture_write(os.join_path(created.path, 'b.txt'), 'b\n')
	git(&created.path, ['add', '.'])
	git(&created.path, ['commit', '-q', '-m', 'add b'])
	_, head := work.head_of(&created.path) or { panic(err) }
	log := work.commits(&created.path, &created.base_commit, &head) or { panic(err) }
	assert log.len == 2 && log[0].summary == 'add b' && log[1].summary == 'change a'
	assert change_names(&log[0].files) == ['b.txt'] && change_names(&log[1].files) == ['a.txt']
	for commit in log {
		assert commit.files[0].added == 1 && commit.files[0].removed == 0
		assert commit.parent != none && commit.message != ''
	}
	at := worktree(created.path.clone(), created.base_commit.clone())
	grouped := at.grouped_changes(&work, &map[string]Stamp{}) or { panic(err) }
	assert grouped.uncommitted.len == 0 && grouped.commits.len == 2
	fixture_write(os.join_path(created.path, 'a.txt'), 'one\ntwo\nthree\n')
	next := at.grouped_changes(&work, &map[string]Stamp{}) or { panic(err) }
	assert change_names(&next.uncommitted) == ['a.txt'] && next.commits.len == 2
}

fn test_a_rename_in_a_commit_keeps_its_old_path() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'one\ntwo\nthree\nfour\nfive\n')
	work := fixture_runtime()
	_, base := work.head_of(&repo) or { panic(err) }
	os.rename(os.join_path(repo, 'a.txt'), os.join_path(repo, 'b.txt')) or { panic(err) }
	fixture_write(os.join_path(repo, 'b.txt'), 'one\ntwo\nthree\nfour\nFIVE\n')
	git(&repo, ['add', '.'])
	git(&repo, ['commit', '-q', '-m', 'rename a'])
	_, head := work.head_of(&repo) or { panic(err) }
	log := work.commits(&repo, &base, &head) or { panic(err) }
	assert log.len == 1 && log[0].files.len == 1
	assert log[0].files[0].rel_path == 'b.txt' && log[0].files[0].old_path == ?string('a.txt') && log[0].files[0].kind == .renamed
}

fn test_a_local_task_has_no_commits() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'one\n')
	fixture_write(os.join_path(repo, 'a.txt'), 'one\ntwo\n')
	work := fixture_runtime()
	at := local(repo.clone(), none)
	grouped := at.grouped_changes(&work, &map[string]Stamp{}) or { panic(err) }
	assert grouped.commits.len == 0 && change_names(&grouped.uncommitted) == ['a.txt']
}

fn test_a_broken_worktree_registration_still_leaves_a_deletable_folder() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'one\n')
	work := fixture_runtime()
	directory := os.join_path(root, 'wt')
	title := 'Edit A'
	created := work.create(&repo, &directory, &title, none) or { panic(err) }
	os.rmdir_all(os.join_path(repo, '.git', 'worktrees', os.file_name(created.path))) or { panic(err) }
	work.remove(&repo, &directory, &created.path) or { panic(err) }
	assert !os.exists(created.path)
	title_b := 'Edit B'
	other := work.create(&repo, &directory, &title_b, none) or { panic(err) }
	os.rm(os.join_path(other.path, '.git')) or { panic(err) }
	work.remove(&repo, &directory, &other.path) or { panic(err) }
	assert !os.exists(other.path)
	elsewhere := os.join_path(root, 'elsewhere')
	fixture_write(os.join_path(elsewhere, 'keep.txt'), 'x\n')
	work.remove(&repo, &directory, &elsewhere) or {
		assert os.exists(os.join_path(elsewhere, 'keep.txt'))
		return
	}
	assert false
}

fn test_accept_moves_a_renamed_file_and_maps_paths_from_a_project_folder() {
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	os.mkdir(os.join_path(created.path, 'app')) or { panic(err) }
	git(&created.path, ['mv', 'a.txt', 'app/moved.txt'])
	fixture_write(os.join_path(created.path, 'app', 'new.txt'), 'n\n')
	git(&created.path, ['add', '.'])
	git(&created.path, ['commit', '-q', '-m', 'move'])
	project := os.join_path(repo, 'app')
	os.mkdir(project) or { panic(err) }
	changes := listed(&work, &created.path, &created.base_commit)
	outcome := work.accept(&project, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert outcome.skipped.len == 0
	assert os.read_file(os.join_path(repo, 'app', 'moved.txt')) or { panic(err) } == 'one\ntwo\n'
	assert os.read_file(os.join_path(repo, 'app', 'new.txt')) or { panic(err) } == 'n\n'
	assert !os.exists(os.join_path(repo, 'a.txt')) && !os.exists(os.join_path(repo, 'app', 'app'))
}

fn test_accept_treats_a_crlf_checkout_of_the_base_as_unchanged() {
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	fixture_write(os.join_path(repo, 'a.txt'), 'one\r\ntwo\r\n')
	fixture_write(os.join_path(created.path, 'a.txt'), 'one\nTWO\n')
	git(&created.path, ['mv', 'gone.txt', 'kept.txt'])
	fixture_write(os.join_path(repo, 'gone.txt'), 'bye\r\n')
	changes := listed(&work, &created.path, &created.base_commit)
	outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert outcome.skipped.len == 0
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'one\nTWO\n'
	assert os.exists(os.join_path(repo, 'kept.txt')) && !os.exists(os.join_path(repo, 'gone.txt'))
}

fn test_accept_applies_a_case_only_rename() {
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	git(&created.path, ['mv', 'a.txt', 'A.txt'])
	changes := listed(&work, &created.path, &created.base_commit)
	outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert outcome.skipped.len == 0
	assert (os.ls(repo) or { panic(err) }).filter(it.to_lower() == 'a.txt') == ['A.txt']
}

fn test_a_case_only_rename_keeps_a_file_the_checkout_has_at_the_new_name() {
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	fixture_write(os.join_path(repo, 'A.txt'), 'mine\n')
	if os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'mine\n' { return }
	git(&created.path, ['mv', 'a.txt', 'A.txt'])
	changes := listed(&work, &created.path, &created.base_commit)
	outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert skipped_names(&outcome.skipped) == ['A.txt']
	assert os.read_file(os.join_path(repo, 'A.txt')) or { panic(err) } == 'mine\n'
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'one\ntwo\n'
}

fn test_accept_leaves_a_checkout_file_it_cannot_read() {
	$if !windows {
		root, repo, created := accept_repo()
		defer { os.rmdir_all(root) or {} }
		work := fixture_runtime()
		fixture_write(os.join_path(created.path, 'new.txt'), 'task\n')
		path := os.join_path(repo, 'new.txt')
		fixture_write(&path, 'mine\n')
		os.chmod(path, 0o200) or { panic(err) }
		defer { os.chmod(path, 0o644) or {} }
		if _ := os.read_bytes(path) { return }
		changes := listed(&work, &created.path, &created.base_commit)
		outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
		assert skipped_names(&outcome.skipped) == ['new.txt']
		os.chmod(path, 0o644) or { panic(err) }
		assert os.read_file(path) or { panic(err) } == 'mine\n'
	}
}

fn test_accept_refuses_paths_that_lead_into_git_metadata_under_any_spelling() {
	root, repo, _ := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	repositories := work.discover(&repo) or { panic(err) }
	checkout := new_confined(&repo, &repositories) or { panic(err) }
	for rel in ['.git/hooks/pre-commit', '.GIT/hooks/pre-commit', '.git./hooks/pre-commit',
		'.git /hooks/pre-commit', '.git::$INDEX_ALLOCATION/hooks/pre-commit', 'sub/.git/config',
		'../outside.txt'] {
		assert !checkout.allows(&rel), rel
	}
	source := 'src/new.txt'
	github := '.github/workflows/ci.yml'
	assert checkout.allows(&source) && checkout.allows(&github)
	separate := os.join_path(root, 'separate')
	os.mkdir(separate) or { panic(err) }
	git(&separate, ['init', '-q', '--separate-git-dir', 'meta', '-b', 'main'])
	separate_repos := work.discover(&separate) or { panic(err) }
	side := new_confined(&separate, &separate_repos) or { panic(err) }
	meta := 'meta/hooks/pre-commit'
	ordinary := 'metadata.txt'
	assert !side.allows(&meta) && side.allows(&ordinary)
}

fn test_accept_does_not_follow_links_on_either_side() {
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	outside := os.join_path(root, 'outside')
	fixture_write(os.join_path(outside, 'secret.txt'), 'secret\n')
	$if windows {
		mut command := os.new_process('cmd')
		command.set_args(['/c', 'mklink', '/J', os.join_path(repo, 'linked'), outside.clone()])
		command.run()
		command.wait()
		assert command.code == 0
		command.close()
	} $else {
		os.symlink(outside, os.join_path(repo, 'linked')) or { panic(err) }
	}
	fixture_write(os.join_path(created.path, 'linked', 'new.txt'), 'x\n')
	fixture_write(os.join_path(created.path, 'a.txt'), 'one\nTWO\n')
	mut file_link := true
	os.symlink(os.join_path(outside, 'secret.txt'), os.join_path(created.path, 'copied.txt')) or { file_link = false }
	changes := listed(&work, &created.path, &created.base_commit)
	outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert !os.exists(os.join_path(outside, 'new.txt')) && !os.exists(os.join_path(repo, 'copied.txt'))
	assert 'a.txt' in outcome.accepted
	assert skipped_names(&outcome.skipped) == if file_link {
		['copied.txt', 'linked/new.txt']
	} else {
		['linked/new.txt']
	}
}

fn test_accept_copies_new_modified_and_deleted_files_into_the_checkout() {
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	fixture_write(os.join_path(created.path, 'a.txt'), 'one\nTWO\n')
	fixture_write(os.join_path(created.path, 'new.txt'), 'x\n')
	os.rm(os.join_path(created.path, 'gone.txt')) or { panic(err) }
	changes := listed(&work, &created.path, &created.base_commit)
	outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert outcome.skipped.len == 0 && outcome.accepted == ['a.txt', 'gone.txt', 'new.txt']
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'one\nTWO\n'
	assert os.read_file(os.join_path(repo, 'new.txt')) or { panic(err) } == 'x\n'
	assert !os.exists(os.join_path(repo, 'gone.txt'))
	again := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert again.skipped.len == 0 && again.accepted == ['a.txt', 'gone.txt', 'new.txt']
}

fn fixture_commit(work &Worktrees, repo &string, name string) string {
	fixture_write(os.join_path(*repo, name), 'x\n')
	git(repo, ['add', '.'])
	git(repo, ['commit', '-q', '-m', name])
	_, head := work.head_of(repo) or { panic(err) }
	return head
}

fn test_a_local_task_goes_back_to_its_start_unless_the_user_committed_on_top_of_it() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	os.mkdir(repo) or { panic(err) }
	git(&repo, ['init', '-q', '-b', 'main'])
	work := fixture_runtime()
	empty := local(repo.clone(), none)
	assert !(empty.rev(&work) or { panic(err) }).present
	first := fixture_commit(&work, &repo, 'a.txt')
	assert (empty.rev(&work) or { panic(err) }).value == first
	start := fixture_commit(&work, &repo, 'b.txt')
	at := local(repo.clone(), start.clone())
	assert (at.rev(&work) or { panic(err) }).value == start
	ahead := fixture_commit(&work, &repo, 'c.txt')
	assert (at.rev(&work) or { panic(err) }).value == ahead
	git(&repo, ['reset', '-q', '--soft', first.clone()])
	assert (at.rev(&work) or { panic(err) }).value == start
	git(&repo, ['checkout', '-q', '-b', 'side'])
	_ = fixture_commit(&work, &repo, 'd.txt')
	assert (at.rev(&work) or { panic(err) }).value == start
	unknown := local(repo.clone(), '0123456789abcdef0123456789abcdef01234567')
	_, head := work.head_of(&repo) or { panic(err) }
	assert (unknown.rev(&work) or { panic(err) }).value == head
	isolated := worktree(repo.clone(), start.clone())
	assert (isolated.rev(&work) or { panic(err) }).value == start
}

fn test_accept_leaves_files_the_checkout_changed_itself() {
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	fixture_write(os.join_path(created.path, 'a.txt'), 'one\nTWO\n')
	fixture_write(os.join_path(created.path, 'gone.txt'), 'bye\nbye\n')
	fixture_write(os.join_path(repo, 'a.txt'), 'one\nMINE\n')
	changes := listed(&work, &created.path, &created.base_commit)
	outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
	assert outcome.accepted == ['gone.txt'] && skipped_names(&outcome.skipped) == ['a.txt'] && outcome.skipped[0].reason != ''
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'one\nMINE\n'
	assert os.read_file(os.join_path(repo, 'gone.txt')) or { panic(err) } == 'bye\nbye\n'
}

fn test_a_turn_changed_the_files_whose_state_moved() {
	start := {
		'edited':   Stamp{ present: true, length: 1, modified_low: 1 }
		'same':     Stamp{ present: true, length: 2, modified_low: 2 }
		'reverted': Stamp{ present: true, length: 3, modified_low: 3 }
	}
	end := {
		'edited': Stamp{ present: true, length: 1, modified_low: 9 }
		'same':   Stamp{ present: true, length: 2, modified_low: 2 }
		'new':    Stamp{ present: true, length: 4, modified_low: 4 }
	}
	mut changed := changed_between(&start, &end)
	changed.sort()
	assert changed == ['edited', 'new', 'reverted']
}

fn test_saved_restore_plan_is_atomic_and_restamps_user_copies() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'base\n')
	work := fixture_runtime()
	saved := os.join_path(root, 'saved')
	fixture_write(os.join_path(repo, 'a.txt'), 'user\n')
	before := work.snapshot(&repo) or { panic(err) }
	assert work.save_before(&repo, &before, &saved) or { panic(err) }
	fixture_write(os.join_path(repo, 'a.txt'), 'task\n')
	fixture_write(os.join_path(repo, 'new.txt'), 'task new\n')
	at := local(repo.clone(), none)
	if _ := work.plan_restore(&at, &before, &MaybeString{}, &Touched{}) {
		assert false
	}
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'task\n'
	assert os.exists(os.join_path(repo, 'new.txt'))
	saved_dir := some_text(saved.clone())
	planned := work.plan_restore(&at, &before, &saved_dir, &Touched{}) or { panic(err) }
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'task\n'
	restamped := put_back(planned, &before, &saved_dir) or { panic(err) }
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'user\n'
	assert !os.exists(os.join_path(repo, 'new.txt'))
	assert restamped.len == 1 && restamped[0].rel == 'a.txt' && restamped[0].stamp.present
}

fn test_rewind_missing_copy_fails_without_writes() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'base\n')
	work := fixture_runtime()
	dir := os.join_path(root, 'turn')
	fixture_write(os.join_path(repo, 'a.txt'), 'first\n')
	start := work.start_turn(&repo, &dir) or { panic(err) }
	fixture_write(os.join_path(repo, 'a.txt'), 'second\n')
	fixture_write(os.join_path(repo, '0new.txt'), 'new\n')
	a := 'a.txt'
	os.rm(os.join_path(dir, start.copy_name(&a) or { panic('missing') })) or { panic(err) }
	if _ := work.rewind(&repo, &start, &dir, &{
		'0new.txt': true
		'a.txt':    true
	}) {
		assert false
	}
	assert os.read_file(os.join_path(repo, 'a.txt')) or { panic(err) } == 'second\n'
	assert os.exists(os.join_path(repo, '0new.txt'))
	listed := work.turn_changes(&repo, &start, &dir, &{
		'a.txt': true
	}) or { panic(err) }
	assert listed.len == 1 && listed[0].kind == .modified && listed[0].added == 0 && listed[0].removed == 0
}

fn test_component_paths_and_missing_parent_aliases() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'base\n')
	work := fixture_runtime()
	head := 'HEAD'
	spelling := repo + '//./a.txt'
	assert rel_in(&repo, &spelling) or { panic(err) } == 'a.txt'
	assert (work.file_at(&repo, &spelling, &head) or { panic(err) }).value == 'base\n'
	repos := work.discover(&repo) or { panic(err) }
	side := new_confined(&repo, &repos) or { panic(err) }
	metadata := './.git//config'
	assert !side.allows(&metadata)
	unicode_name := '.gİt/config'
	assert !names_git_dir(&unicode_name)
	outside_file := os.join_path(root, 'outside.txt')
	fixture_write(&outside_file, 'outside\n')
	assert !side.allows(&outside_file)
	check_unix_component_paths(&work, &root, &repo, &side, &head)
}

fn check_unix_component_paths(work &Worktrees, root &string, repo &string, side &Confined, head &string) {
	$if !windows {
		outside := os.join_path(*root, 'outside')
		name := 'literal\\name'
		literal_path := path_join(repo, &name)
		os.mkdir(outside) or { panic(err) }
		os.symlink(outside, os.join_path(*repo, 'escape')) or { panic(err) }
		missing := 'escape/missing/file'
		assert !side.allows(&missing)
		fixture_write(&literal_path, 'literal\n')
		git(repo, ['add', '.'])
		git(repo, ['commit', '-q', '-m', 'literal filename'])
		assert (work.file_at(repo, &literal_path, head) or { panic(err) }).value == 'literal\n'
		assert rel_in(repo, &literal_path) or { panic(err) } == name
	}
}

fn test_turn_wire_preserves_u128_options_and_serde_validation() {
	maximum := Stamp{ present: true, length: u64(0xffffffffffffffff), modified_low: u64(0xffffffffffffffff), modified_high: u64(0xffffffffffffffff) }
	start := TurnStart{
		head:    'commit'
		heads:   {
			'root': 'head'
		}
		before:  {
			'wide': maximum
			'gone': Stamp{}
		}
		saved:   {
			'wide': true
		}
		changed: Touched{ present: true }
		stamped: true
	}
	wire := start.to_json()
	assert wire.contains('[18446744073709551615,340282366920938463463374607431768211455]')
	decoded := decode_turn_start(wire.clone()) or { panic(err) }
	assert decoded == start
	empty := TurnStart{}
	assert empty.to_json() == '{}'
	changed := decode_turn_start('{"changed":[],"future":1e400}') or { panic(err) }
	assert changed.changed.present && changed.changed.paths.len == 0
	absent := decode_turn_start('{"changed":null,"head":null}') or { panic(err) }
	assert !absent.changed.present && absent.head == none
	repeated := decode_turn_start('{"before":{"x":[1,2],"x":[3,4]}}') or { panic(err) }
	assert repeated.before['x'].length == 3
	for invalid in ['{"stamped":true,"stamped":false}',
		'{"before":{"x":[1,340282366920938463463374607431768211456]}}',
		'{"before":{"x":[18446744073709551616,1]}}', '{"before":{"x":[1,1.0]}}', '{"saved":null}',
		'{"heads":[]}', '{"stamped":null}', '{"saved":[null]}', '{"heads":{"x":null}}', '{"head":0}'] {
		if _ := decode_turn_start(invalid.clone()) {
			assert false, invalid
		}
	}
}

fn test_case_only_policy_uses_rust_unicode_lowercase() {
	for original, expected in {
		'İ':        'i\u0307'
		'ΟΣ':       'ος'
		'ΟΣΑ':      'οσα'
		'ΟΣ.':      'ος.'
		'ΟΣ.a':     'οσ.a'
		'AΣ\u0301': 'aς\u0301'
		'\uA7CB':   '\u0264'
	} {
		assert unicode_lower(&original) == expected
	}
	root, repo, created := accept_repo()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	old := 'İ'
	renamed := 'i\u0307'
	old_file := path_join(&repo, &old)
	fixture_write(&old_file, 'base\n')
	git(&repo, ['add', '.'])
	git(&repo, ['commit', '-q', '-m', 'unicode'])
	git(&created.path, ['reset', '--hard', 'main'])
	head := work.head_commit(&repo) or { panic(err) }
	git(&created.path, ['mv', old.clone(), renamed.clone()])
	fixture_write(&old_file, 'user\n')
	changes := listed(&work, &created.path, &head.value)
	outcome := work.accept(&repo, &created.path, &head.value, &changes) or { panic(err) }
	assert outcome.accepted.len == 0 && skipped_names(&outcome.skipped) == [old]
	assert !os.exists(path_join(&repo, &renamed))
	assert os.read_file(old_file) or { panic(err) } == 'user\n'
}

fn test_selected_source_error_kinds_are_retained() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	work := fixture_runtime()
	title := 'x'
	if _, _ := work.head_of(&root) {
		assert false
	} else {
		assert err is WorktreeError
		if err is WorktreeError {
			assert err.kind == .unavailable
		}
	}
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'base\n')
	if _ := work.create(&repo, os.join_path(root, 'wt'), &title, 'unknown-ref') {
		assert false
	} else {
		assert err is WorktreeError
		if err is WorktreeError {
			assert err.kind == .not_found
		}
	}
	outside := os.join_path(root, 'missing.txt')
	if _ := rel_in(&repo, &outside) {
		assert false
	} else {
		assert err is WorktreeError
		if err is WorktreeError {
			assert err.kind == .invalid
		}
	}
	file := os.join_path(root, 'not-directory')
	fixture_write(&file, 'x')
	if _ := work.create(&repo, os.join_path(file, 'wt'), &title, none) {
		assert false
	} else {
		assert err is WorktreeError
		if err is WorktreeError {
			assert err.kind == .internal
		}
	}
}

fn mismatched_encoding(_ &Context, _ &string) !string { return 'windows-1252'.to_owned() }

fn accepts_label(_ &Context, label &string) ?string { return label.clone() }

fn bom_decoding(_ &Context, encoding &string, bytes &[]u8) string {
	assert *encoding == 'windows-1252'
	assert bytes.len == 4 && bytes[0] == 0xff && bytes[1] == 0xfe
	return [bytes[2]].bytestr()
}

fn raw_decoding(_ &Context, encoding &string, bytes &[]u8) string {
	assert *encoding == 'windows-1252'
	return 'raw:' + bytes.hex()
}

fn test_turn_text_and_repository_text_keep_distinct_bom_contracts() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	repo := os.join_path(root, 'repo')
	fixture_init(&repo, 'base\n')
	path := os.join_path(repo, 'a.txt')
	os.write_file_array(path, [u8(0xff), 0xfe, 0x41, 0]) or { panic(err) }
	git(&repo, ['add', '.'])
	git(&repo, ['commit', '-q', '-m', 'binary encoding'])
	work := new_worktrees(Services{ ...fixture_services(), load_encoding: mismatched_encoding, encoding_for_label: accepts_label, decode: bom_decoding, decode_raw: raw_decoding })
	os.write_file_array(path, [u8(0xff), 0xfe, 0x42, 0]) or { panic(err) }
	dir := os.join_path(root, 'turn')
	start := work.start_turn(&repo, &dir) or { panic(err) }
	assert (work.turn_text(&repo, &path, &start, &dir) or { panic(err) }).value == 'B'
	head := 'HEAD'
	assert (work.file_at(&repo, &path, &head) or { panic(err) }).value == 'raw:fffe4100'
}

fn test_removing_waits_for_a_windows_file_lock_to_be_released() {
	$if windows {
		root := fixture_root()
		defer { os.rmdir_all(root) or {} }
		repo := os.join_path(root, 'repo')
		fixture_init(&repo, 'one\n')
		work := fixture_runtime()
		directory := os.join_path(root, 'wt')
		title := 'Locked file'
		created := work.create(&repo, &directory, &title, none) or { panic(err) }
		path := os.join_path(created.path, 'a.txt')
		handle := unsafe { C.openidea_agent_lock_file(&char(path.str)) }
		assert handle != 0
		assert unsafe { C.openidea_agent_locked_remove_error(&char(path.str)) } == 32
		worker := spawn release_windows_lock(WindowsLockedFile{ handle: handle })
		mut failure := ''
		work.remove(&repo, &directory, &created.path) or { failure = err.msg() }
		worker.wait()
		assert failure == ''
		assert !os.exists(created.path)
	}
}

fn test_accept_does_not_write_into_the_checkouts_git_folder_through_its_short_name() {
	$if windows {
		root, repo, created := accept_repo()
		defer { os.rmdir_all(root) or {} }
		work := fixture_runtime()
		if !os.is_file(os.join_path(repo, 'GIT~1', 'HEAD')) { return }
		os.rename(os.join_path(created.path, '.git'), os.join_path(created.path, 'gitfile')) or { panic(err) }
		fixture_write(os.join_path(created.path, 'GIT~1', 'hooks', 'pre-commit'), '#!/bin/sh\nexit 0\n')
		os.rename(os.join_path(created.path, 'gitfile'), os.join_path(created.path, '.git')) or { panic(err) }
		fixture_write(os.join_path(created.path, 'a.txt'), 'one\nTWO\n')
		changes := listed(&work, &created.path, &created.base_commit)
		assert 'GIT~1/hooks/pre-commit' in change_names(&changes)
		outcome := work.accept(&repo, &created.path, &created.base_commit, &changes) or { panic(err) }
		assert !os.exists(os.join_path(repo, '.git', 'hooks', 'pre-commit'))
		assert outcome.accepted == ['a.txt'] && skipped_names(&outcome.skipped) == ['GIT~1/hooks/pre-commit']
	}
}

fn test_resolve_real_retains_trailing_components_and_rejects_nul() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	missing := root + os.path_separator + 'new'
	trailing := missing + os.path_separator
	parent_tail := missing + os.path_separator + '..' + os.path_separator
	dotted_tail := missing + os.path_separator + '.' + os.path_separator
	nested_tail := missing + os.path_separator + 'tail' + os.path_separator
	nested_expected := missing + os.path_separator + 'tail'
	file := os.join_path(root, 'existing')
	invalid := file + '\x00ignored'
	fixture_write(&file, 'present\n')
	assert resolve_real(&trailing) == missing
	assert resolve_real(&parent_tail) == root
	assert resolve_real(&dotted_tail) == missing
	assert resolve_real(&nested_tail) == nested_expected
	assert stamp(&file).present
	assert !stamp(&invalid).present
	assert !direct_link(&invalid)
	if _ := canonical_native(&invalid) {
		assert false
	} else {
		assert err.code() == 22
	}
}

fn test_windows_canonical_simplification_keeps_verbatim_targets() {
	for path in [r'\\?\C:\repo.', r'\\?\C:\repo ', r'\\?\C:\con.. .txt', r'\\?\C:\COM1', r'\\?\C:\a\..\b',
		r'\\?\C:\a\.\b', r'\\?\C:\a/b', r'\\?\UNC\server\share\file', r'\\?\GLOBALROOT\Device\disk\file',
		r'\\?\c:foo'] {
		assert simplify_windows_canonical(&path) == path
	}
	for path, expected in {
		r'\\?\C:\ordinary': r'C:\ordinary'
		r'\\?\C:\.CON':     r'C:\.CON'
		r'\\?\C:\not.CON':  r'C:\not.CON'
		r'\\?\z:\😀\🎃\':   r'z:\😀\🎃\'
	} {
		assert simplify_windows_canonical(&path) == expected
	}
	boundary := r'\\?\C:\' + 'a'.repeat(253)
	overlong := r'\\?\C:\' + 'a'.repeat(254)
	multibyte := r'\\?\C:\' + '®'.repeat(160)
	component_ok := '®'.repeat(255)
	component_long := '®'.repeat(256)
	disk := r'\\?\C:\repo.\child'
	share := r'\\?\UNC\server\share\repo.'
	relative_child := '../next/./file'
	rooted_child := '/next'
	assert simplify_windows_canonical(&boundary) == boundary[4..]
	assert simplify_windows_canonical(&overlong) == overlong
	assert simplify_windows_canonical(&multibyte) == multibyte[4..]
	assert windows_filename_regular(&component_ok)
	assert !windows_filename_regular(&component_long)
	assert windows_verbatim_join(&disk, &relative_child) == r'\\?\C:\repo.\next\file'
	assert windows_verbatim_join(&share, &rooted_child) == r'\\?\UNC\server\share\next'
	check_windows_canonical_targets()
}

fn check_windows_canonical_targets() {
	$if windows {
		root := fixture_root()
		defer { os.rmdir_all(root) or {} }
		if root.starts_with('\\\\') { return }
		exact := r'\\?\' + root.replace('/', '\\') + r'\literal.'
		os.mkdir(exact) or { panic(err) }
		defer { os.rmdir(exact) or { panic(err) } }
		resolved := canonical_native(&exact) or { panic(err) }
		assert resolved == exact
		assert stamp(&resolved).present
	}
}

fn test_windows_reparse_tags_distinguish_name_surrogates() {
	assert windows_name_surrogate(0x400, 0xa000000c) // symbolic link
	assert windows_name_surrogate(0x410, 0xa0000003) // directory junction
	assert !windows_name_surrogate(0x400, 0x80000017) // WOF
	assert !windows_name_surrogate(0x400, 0x9000001a) // cloud placeholder
	assert !windows_name_surrogate(0, 0xa000000c)
}
