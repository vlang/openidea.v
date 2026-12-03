@[has_globals]
module vcswrite

import math
import childprocess
import gitcli
import os
import sync
import vcsrepo

struct PendingSequence {
mut:
	mutex &sync.Mutex = unsafe { nil }
	value u64
}

__global pending_sequence = &PendingSequence{ mutex: sync.new_mutex() }

pub fn stage(r &Repo, paths &[]string) ! {
	rel := r.rel_paths(paths)!
	run_paths(r, ['add', '-A'], &rel)!
}

pub fn stage_without_content(r &Repo, paths &[]string) ! {
	rel := r.rel_paths(paths)!
	run_paths(r, ['add', '--intent-to-add'], &rel)!
}

pub fn restore_unstaged(r &Repo, paths &[]string) ! {
	rel := r.rel_paths(paths)!
	entries := index_entries(r)!
	for path in rel {
		if !entries.any(it.path == path && it.stage == 0 && !it.intent_to_add) {
			return invalid('No staged version to restore for ${path}')
		}
	}
	run_paths(r, ['restore', '--worktree'], &rel)!
}

pub fn unstage(r &Repo, paths &[]string) ! {
	rel := r.rel_paths(paths)!
	if r.has_head()! {
		run_paths(r, ['restore', '--staged'], &rel)!
	} else {
		run_paths(r, ['rm', '--cached', '-r', '-q', '--ignore-unmatch'], &rel)!
	}
}

pub fn stage_patch(r &Repo, patch &string, encoding EncodingResolver) ! {
	if rust_trim(patch.clone()) == '' { return }
	text := if patch.ends_with('\n') { patch.clone() } else { *patch + '\n' }
	s := r.services.get()
	paths := s.parse_patch_paths(&s.context, &text)!
	for path in paths {
		absolute := r.abs_path(&path)
		if charset := encoding(&absolute) {
			if charset.ascii_conversion {
				s.stage_converted_patch(&s.context, r, &text, encoding)!
				return
			}
		}
	}
	bytes := s.encode_text_patch(&s.context, r, &text, encoding)!
	_ = run(r, ['apply', '--cached', '--unidiff-zero', '--whitespace=nowarn', '--recount', '-'], bytes)!
}

pub fn unmerged_paths(r &Repo) ![]string {
	output := run(r, ['diff', '--cached', '--no-ext-diff', '--no-textconv', '--name-only',
		'--diff-filter=U', '-z'], []u8{})!
	return output.stdout_str().split('\x00').filter(it != '')
}

fn discard_unmerged(r &Repo, rel &[]string) ! {
	borrowed_literal_1 := 'HEAD'

	unmerged := unmerged_paths(r)!
	mut hit := []string{}
	for u in unmerged {
		for path in rel {
			if *path == '.' || *path == u || u.starts_with(path.trim_right('/') + '/') {
				hit << u.clone()
				break
			}
		}
	}
	if hit.len == 0 { return }
	mut in_head := []string{}
	mut added := []string{}
	for path in hit {
		mut present := false
		if r.has_head()! {
			found := blob(r, &path, &borrowed_literal_1)!
			present = found.values.len != 0
		}
		if present { in_head << path.clone() } else { added << path.clone() }
	}
	run_paths(r, ['restore', '--source=HEAD', '--staged', '--worktree'], &in_head)!
	run_paths(r, ['rm', '--cached', '-f', '-q', '--ignore-unmatch'], &added)!
	for path in added {
		absolute := r.abs_path(&path)
		if os.is_file(absolute) || os.is_link(absolute) { os.rm(absolute)! }
	}
}

pub fn discard(r &Repo, paths &[]string) ! {
	rel := r.rel_paths(paths)!
	discard_unmerged(r, &rel)!
	entries := index_entries(r)!
	mut tracked := []string{}
	mut untracked := []string{}
	mut submodules := []string{}
	for path in rel {
		mut exact := -1
		for i, entry in entries {
			if entry.path == path {
				exact = i
				break
			}
		}
		prefix := if path == '.' { '' } else { path.trim_right('/') + '/' }
		children := entries.filter(it.path.starts_with(prefix))
		if exact >= 0 {
			if entries[exact].mode == '160000' {
				submodules << path.clone()
			} else {
				tracked << path.clone()
			}
		} else if os.is_dir(r.abs_path(&path)) {
			if children.len > 0 {
				for child in children {
					if child.mode == '160000' { submodules << child.path.clone() }
				}
				tracked << path.clone()
			}
			untracked << path.clone()
		} else {
			untracked << path.clone()
		}
	}
	run_paths(r, ['restore', '--worktree'], &tracked)!
	if r.allowed() { run_paths(r, ['restore', '--recurse-submodules', '--worktree'], &submodules)! }
	if untracked.len > 0 {
		run_paths(r, ['clean', '-f', '-d', '-q'], &untracked)!
		for path in untracked {
			absolute := r.abs_path(&path)
			if os.is_file(absolute) || os.is_link(absolute) { os.rm(absolute)! }
		}
	}
}

pub fn commit_metadata_flags(sign_off bool, run_hooks bool, author ?string, author_date ?string) []string {
	mut flags := []string{}
	if sign_off { flags << '--signoff' }
	if !run_hooks { flags << '--no-verify' }
	if value := author {
		text := rust_trim(value.clone())
		if text != '' { flags << '--author=${text}' }
	}
	if value := author_date {
		text := rust_trim(value.clone())
		if text != '' { flags << '--date=${text}' }
	}
	return flags
}

pub fn commit(r &Repo, message &string, options &vcsrepo.CommitOptions, encoding EncodingResolver) !string {
	borrowed_literal_1 := 'HEAD'

	operation := r.operation()!
	if operation in ['cherry-pick', 'revert'] {
		return invalid('Use Continue to commit the paused cherry-pick or revert')
	}
	mut args := ['commit', '-q', '--cleanup=whitespace']
	if options.amend_target != none {
		if !options.amend { return invalid('an amend target requires Amend mode') }
		args << '--allow-empty'
	} else if options.amend {
		args << '--amend'
	}
	args << commit_metadata_flags(options.sign_off, options.run_hooks, options.author, options.author_date)
	s := r.services.get()
	if target := options.amend_target {
		args << ['-F', '-']
		return s.amend(&s.context, r, &target, message, &args, options, encoding) or { return err }
	}
	mut input := []u8{}
	if options.amend && rust_trim(message.clone()) == '' {
		args << '--no-edit'
	} else {
		if rust_trim(message.clone()) == '' { return invalid('commit message is empty') }
		args << ['-F', '-']
		input = message.bytes()
	}
	if selects(options) {
		commit_selected(r, &args, &input, options, encoding)!
	} else {
		_ = run(r, args.clone(), input.clone())!
	}
	preserve_restore(r) or {}
	return resolve(r, &borrowed_literal_1) or { return err }
}

struct TempIndex implements Drop {
mut:
	path string
}

fn (mut tmp TempIndex) drop() {
	if tmp.path == '' { return }
	os.rm(tmp.path) or {}
	os.rm(tmp.path + '.lock') or {}
	tmp.path = ''
}

fn selects(options &vcsrepo.CommitOptions) bool {
	return options.partial.len != 0 || options.stage.len != 0 || options.exclude.len != 0
}

fn index_env(path &string) []childprocess.Change {
	return [childprocess.Change{ name: 'GIT_INDEX_FILE', value: path.clone() }]
}

fn commit_selected(r &Repo, args &[]string, input &[]u8, options &vcsrepo.CommitOptions, encoding EncodingResolver) ! {
	folders := r.base.metadata_dirs()!
	mut tmp := TempIndex{ path: os.join_path(folders[0], 'openidea-partial-index') }
	defer { tmp.drop() }
	env := index_env(&tmp.path)
	rels := select_into(r, &tmp, options, encoding)!
	_ = run_env(r, args.clone(), input.clone(), &env)!
	run_paths(r, ['reset', '-q', 'HEAD'], &rels)!
}

fn select_into(r &Repo, tmp &TempIndex, options &vcsrepo.CommitOptions, encoding EncodingResolver) ![]string {
	folders := r.base.metadata_dirs()!
	path := os.join_path(folders[0], 'index')
	if os.exists(path) {
		os.cp(path, tmp.path)!
		copy_index_metadata(&path, &tmp.path)!
	}
	env := index_env(&tmp.path)
	return fill_commit_index(r, &env, options, encoding) or { return err }
}

pub fn fill_commit_index(r &Repo, env &[]childprocess.Change, options &vcsrepo.CommitOptions, encoding EncodingResolver) ![]string {
	exclude := r.rel_paths(&options.exclude)!
	if exclude.len > 0 {
		args := if r.has_head()! {
			['--literal-pathspecs', 'reset', '-q', 'HEAD', '--']
		} else {
			['--literal-pathspecs', 'rm', '--cached', '-r', '-q', '--ignore-unmatch', '--']
		}
		paths_env(r, args, &exclude, env)!
	}
	mut rels := r.rel_paths(&options.stage)!
	paths_env(r, ['--literal-pathspecs', 'add', '-A', '--'], &rels, env)!
	for file in options.partial {
		rel := r.rel_path(&file.path)!
		charset := encoding(&file.path)!
		selected := partial_commit_text(r, &rel, &file, &charset)!
		_ = run_env(r, ['--literal-pathspecs', 'reset', '-q', 'HEAD', '--', rel.clone()], []u8{}, env)!
		bytes := charset.encode(&selected.text, selected.bom)!
		_ = write_index_blob(r, &rel, &bytes, env)!
		rels << rel.clone()
	}
	return rels
}

pub struct PartialText implements IClone {
pub:
	text string
	bom  bool
}

pub fn partial_commit_text(r &Repo, rel &string, file &vcsrepo.PartialCommitFile, encoding &TextEncoding) !PartialText {
	selected := select_partial_commit_text(r, rel, file, encoding)!
	if prepared := file.prepared {
		if normalized(&selected.text) != prepared.before { return stale_partial(rel) }
		if prepared.text.contains('\x00') {
			return invalid('${*rel}: binary files cannot be committed partially')
		}
		s := r.services.get()
		text := s.replace_text(&s.context, &selected.text, &prepared.text)
		return PartialText{ text: text, bom: selected.bom }
	}
	return selected
}

fn stale_partial(rel &string) IError {
	return invalid('${*rel} changed on disk; review its changes again')
}

fn select_partial_commit_text(r &Repo, rel &string, file &vcsrepo.PartialCommitFile, encoding &TextEncoding) !PartialText {
	borrowed_literal_1 := 'HEAD'

	head := blob(r, rel, &borrowed_literal_1)!
	if head.values.len == 0 {
		return invalid('${*rel}: only changes of a file in HEAD can be committed partially')
	}
	disk := os.read_bytes(r.abs_path(rel))!
	base := &head.values[0]
	bom := encoding.has_bom(base)
	if encoding.is_binary(base) || encoding.is_binary(&disk) {
		return invalid('${*rel}: binary files cannot be committed partially')
	}
	old := encoding.decode(base)
	current := encoding.decode(&disk)
	s := r.services.get()
	hunks := s.line_hunks(&s.context, &old, &current)
	mut selected := []int{}
	for want in file.hunks { selected << find_hunk(&hunks, &want, rel)! }
	if file.line_hunks.len == 0 {
		return PartialText{ text: s.selected_text(&s.context, &old, &current, &selected), bom: bom }
	}
	normal := normalized(&current)
	lines := inclusive_lines(&normal)
	mut partial := map[int]vcsrepo.PartialCommitHunk{}
	for change in file.line_hunks {
		index := find_hunk(&hunks, &change.range, rel)!
		hunk := &hunks[index]
		start := int(hunk.start)
		end := int(hunk.start + hunk.lines)
		if end > lines.len || hunk.old_text != change.old_text || lines[start..end].join('') != change.new_text {
			return stale_partial(rel)
		}
		if index in selected || index in partial || change.deletions.any(it >= hunk.old_lines) || change.additions.any(it >= hunk.lines) {
			return invalid('${*rel}: invalid partial commit line selection')
		}
		partial[index] = change.clone()
	}
	return PartialText{ text: s.selected_lines_text(&s.context, &old, &current, &selected, &partial), bom: bom }
}

fn find_hunk(hunks &[]vcsrepo.LineHunk, want &vcsrepo.HunkRange, rel &string) !int {
	for i, h in hunks {
		if h.start == want.start && h.lines == want.lines && h.old_start == want.old_start && h.old_lines == want.old_lines {
			return i
		}
	}
	return stale_partial(rel)
}

// The Rust borrowed variant is represented by an index into borrowed CommitOptions.
struct CommitFileSource {
	partial bool
	index   int
}

fn commit_file_sources(r &Repo, options &vcsrepo.CommitOptions) !map[string]CommitFileSource {
	mut sources := map[string]CommitFileSource{}
	for path in options.stage {
		rel := r.rel_path(&path)!
		sources[rel] = CommitFileSource{}
	}
	for i, file in options.partial {
		rel := r.rel_path(&file.path)!
		sources[rel] = CommitFileSource{ partial: true, index: i }
	}
	return sources
}

pub fn commit_crlf_paths(r &Repo, paths &[]string, options &vcsrepo.CommitOptions, encoding EncodingResolver, cancel gitcli.Cancellation) ![]string {
	borrowed_literal_1 := 'core.autocrlf'

	if paths.len == 0 { return []string{} }
	configured := config(r, &borrowed_literal_1)!
	autocrlf := if configured.values.len == 0 {
		''.to_owned()
	} else {
		rust_trim(configured.values[0].clone())
	}
	if autocrlf.to_lower_ascii() in ['true', 'yes', 'on', '1', 'input'] { return []string{} }
	relative := r.rel_paths(paths)!
	sources := commit_file_sources(r, options)!
	args := ['--literal-pathspecs', 'ls-files', '--eol', '-z', '--cached', '--others',
		'--exclude-standard', '--']
	mut problems := []string{}
	for batch in gitcli.batch_paths(gitcli.base_command_line_len(&args), &relative, gitcli.command_line_limit()) {
		mut full := args.clone()
		full << relative[batch.start..batch.end].clone()
		output := cancellable(r, full, cancel)!
		for row in output.stdout_str().split('\x00') {
			cancelled(cancel)!
			tab := row.index('\t') or { continue }
			fields := row[..tab]
			rel := row[tab + 1..]
			marker := fields.index('attr/') or { continue }
			if rust_trim((fields[marker + 5..]).clone()) != '' || rel !in relative[batch.start..batch.end] {
				continue
			}
			eols := fields[..marker].fields()
			if eols.len < 2 { continue }
			staged := eols[0].trim_string_left('i/')
			working := eols[1].trim_string_left('w/')
			mut has_crlf := false
			if source := sources[rel] {
				if source.partial {
					file := &options.partial[source.index]
					if charset := encoding(&file.path) {
						if text := partial_commit_text(r, &rel, file, &charset) {
							has_crlf = text.text.contains('\r\n')
						}
					}
				} else {
					has_crlf = working in ['crlf', 'mixed']
				}
			} else {
				has_crlf = staged in ['crlf', 'mixed']
			}
			if has_crlf { problems << r.abs_path(&rel) }
		}
	}
	return sorted_unique(problems)
}

pub fn commit_large_files(r &Repo, paths &[]string, options &vcsrepo.CommitOptions, limit u64, encoding EncodingResolver, cancel gitcli.Cancellation) ![]vcsrepo.LargeCommitFile {
	borrowed_literal_1 := 'lfs.repositoryformatversion'

	if paths.len == 0 || limit == 0 { return []vcsrepo.LargeCommitFile{} }
	lfs := config(r, &borrowed_literal_1)!
	if lfs.values.len > 0 { return []vcsrepo.LargeCommitFile{} }
	relative := r.rel_paths(paths)!
	sources := commit_file_sources(r, options)!
	entries := index_entries(r)!
	mut result := []vcsrepo.LargeCommitFile{}
	for rel in relative {
		cancelled(cancel)!
		path := r.abs_path(&rel)
		mut size := ?u64(none)
		if source := sources[rel] {
			if source.partial {
				file := &options.partial[source.index]
				if charset := encoding(&file.path) {
					if text := partial_commit_text(r, &rel, file, &charset) {
						if bytes := charset.encode(&text.text, text.bom) { size = u64(bytes.len) }
					}
				}
			} else if !os.is_link(path) && os.is_file(path) {
				if info := os.stat(path) { size = u64(info.size) }
			}
		} else {
			for entry in entries {
				if entry.path != rel || entry.stage != 0 || entry.mode == '160000' { continue }
				if kind := raw(r, ['cat-file', '-t', entry.id.clone()], []u8{}) {
					if kind.success() && rust_trim((kind.stdout_str()).clone()) == 'blob' {
						if len := raw(r, ['cat-file', '-s', entry.id.clone()], []u8{}) {
							if len.success() { size = rust_trim((len.stdout_str()).clone()).u64() }
						}
					}
				}
				break
			}
		}
		if n := size {
			if n > limit { result << vcsrepo.LargeCommitFile{ path: path.clone(), size: n } }
		}
	}
	return result
}

pub struct PendingChange implements IClone {
pub mut:
	path      string
	old_path  ?string
	status    string
	diff      ?string
	truncated bool
}

pub fn pending_changes(r &Repo, options &vcsrepo.CommitOptions, max_bytes int, encoding EncodingResolver) ![]PendingChange {
	pending_sequence.mutex.lock()
	n := pending_sequence.value
	pending_sequence.value++
	pending_sequence.mutex.unlock()
	folders := r.base.metadata_dirs()!
	mut tmp := TempIndex{ path: os.join_path(folders[0], 'openidea-pending-index-${os.getpid()}-${n}') }
	defer { tmp.drop() }
	mut env := []childprocess.Change{}
	if selects(options) {
		_ = select_into(r, &tmp, options, encoding)!
		env = index_env(&tmp.path)
	}
	base := ['diff', '--cached', '-M', '--no-ext-diff', '--no-textconv', '--no-color', '--no-relative']
	mut names_args := base.clone()
	names_args << ['--name-status', '-z']
	mut patch_args := base.clone()
	patch_args << ['--patch', '--src-prefix=a/', '--dst-prefix=b/', '--full-index']
	names := run_env(r, names_args, []u8{}, &env)!
	patch := run_env(r, patch_args, []u8{}, &env)!
	root := r.root()
	mut changes := parse_name_status(&names.stdout, &root)
	sections := split_patch(&patch.stdout)
	mut budget := math.max(max_bytes, 0)
	for i := 0; i < changes.len && i < sections.len; i++ {
		if patch_is_binary(&sections[i]) { continue }
		charset := encoding(&changes[i].path) or { TextEncoding{} }
		text := charset.decode_raw(&sections[i])
		if text.len <= budget {
			budget -= text.len
			changes[i].diff = text.clone()
		} else {
			mut cut := math.min(budget, text.len)
			for cut > 0 && cut < text.len && (text[cut] & 0xc0) == 0x80 { cut-- }
			slice := text[..cut]
			kept := if at := slice.last_index('\n') { at + 1 } else { 0 }
			budget -= kept
			changes[i].diff = text[..kept].clone()
			changes[i].truncated = true
		}
	}
	return changes
}

fn parse_name_status(output &[]u8, root &string) []PendingChange {
	fields := lossy(output).split('\x00').filter(it != '')
	mut i := 0
	mut changes := []PendingChange{}
	for i < fields.len {
		code := fields[i]
		i++
		if i >= fields.len { break }
		status := match code[0] {
			`A` { 'added' }
			`D` { 'deleted' }
			`R` { 'renamed' }
			`C` { 'copied' }
			`T` { 'type-changed' }
			else { 'modified' }
		}
		first := os.join_path(*root, fields[i])
		i++
		mut old := ?string(none)
		mut path := first.clone()
		if code[0] in [`R`, `C`] {
			if i >= fields.len { break }
			old = first.clone()
			path = os.join_path(*root, fields[i])
			i++
		}
		changes << PendingChange{ path: path, old_path: old, status: status }
	}
	return changes
}

fn split_patch(patch &[]u8) [][]u8 {
	mut starts := []int{}
	mut at := 0
	for i := 0; i <= patch.len; i++ {
		if i < patch.len && patch[i] != `\n` { continue }
		if patch[at..i].bytestr().starts_with('diff --git ') { starts << at }
		at = i + 1
	}
	mut result := [][]u8{}
	for i, start in starts {
		end := if i + 1 < starts.len { starts[i + 1] } else { patch.len }
		result << patch[start..end].clone()
	}
	return result
}

fn patch_is_binary(section &[]u8) bool {
	for line in section.bytestr().split('\n') {
		if line.starts_with('@@') { break }
		if line.starts_with('Binary files ') || line.starts_with('GIT binary patch') { return true }
	}
	return false
}

pub fn write_index_blob(r &Repo, rel &string, bytes &[]u8, env &[]childprocess.Change) !string {
	entry := run_env(r, ['--literal-pathspecs', 'ls-files', '--stage', '--', rel.clone()], []u8{}, env)!
	fields := entry.stdout_str().fields()
	mode := if fields.len > 0 { fields[0].clone() } else { '100644'.to_owned() }
	output := run(r, ['hash-object', '-w', '--stdin'], bytes.clone())!
	id := rust_trim((output.stdout_str()).clone())
	_ = run_env(r, ['update-index', '--add', '--cacheinfo', mode, id.clone(), rel.clone()], []u8{}, env)!
	return id
}

pub fn stage_hunks(r &Repo, path &string, current &string, selected &[]int, encoding &TextEncoding) ! {
	borrowed_literal_1 := ':0'

	if selected.len == 0 { return }
	rel := r.rel_path(path)!
	base := blob(r, path, &borrowed_literal_1)!
	bytes := if base.values.len == 0 { []u8{} } else { base.values[0].clone() }
	if encoding.is_binary(&bytes) { return invalid('binary files cannot be staged partially') }
	old := encoding.decode(&bytes)
	s := r.services.get()
	hunks := s.line_hunks(&s.context, &old, current)
	if selected.any(it < 0 || it >= hunks.len) { return invalid('hunk no longer exists') }
	text := s.selected_text(&s.context, &old, current, selected)
	encoded := encoding.encode(&text, encoding.has_bom(&bytes))!
	env := []childprocess.Change{}
	_ = write_index_blob(r, &rel, &encoded, &env)!
}
