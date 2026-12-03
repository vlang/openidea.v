module vcswrite

import math
import encoding.utf8
import os
import time
import vcsrepo

pub const uncommitted_author = 'Not Committed Yet'
pub const blame_ignore_revs_file = '.git-blame-ignore-revs'

fn configured_ignore_revs(r &Repo) ?string {
	borrowed_literal_1 := 'blame.ignoreRevsFile'

	s := r.services.get()
	configured := s.snapshot_config(&s.context, r, &borrowed_literal_1) or { return none }
	value := rust_trim(configured.clone())
	if value == '' { return none }
	return if os.is_abs_path(value) { value.clone() } else { os.join_path(r.root(), value) }
}

fn ignore_revs_args(r &Repo) []string {
	if path := configured_ignore_revs(r) {
		return if os.is_file(path) {
			['--ignore-revs-file', path.clone()]
		} else {
			['--no-ignore-revs-file']
		}
	}
	return []string{}
}

fn append_revision(existing &string, commit &string) string {
	revision := rust_trim(commit.clone())
	newline := if existing.contains('\r\n') { '\r\n' } else { '\n' }
	mut lines := rust_lines(existing.clone())
	if revision != '' && !lines.any(rust_trim(it.clone()) == revision) { lines << revision.clone() }
	return if lines.len == 0 { '' } else { lines.join(newline) + newline }
}

pub fn ignore_blame_revision(r &Repo, commit &string) ! {
	configured := configured_ignore_revs(r)
	was_configured := configured != none
	path := configured or { os.join_path(r.root(), blame_ignore_revs_file) }
	existing := os.read_file(path) or {
		if os.exists(path) { return err }
		''.to_owned()
	}
	if !utf8.validate_str(existing.clone()) {
		return error('ignore revisions file is not valid UTF-8: ${path}')
	}
	updated := append_revision(&existing, commit)
	if updated != existing {
		os.mkdir_all(os.dir(path.clone()))!
		os.write_file(path, updated)!
	}
	if !was_configured {
		_ = run(r, ['config', '--local', 'blame.ignoreRevsFile', blame_ignore_revs_file], []u8{})!
	}
}

pub fn blame(r &Repo, path &string, current_text ?string, revision ?string, encoding &TextEncoding, options &vcsrepo.GitAnnotateSettings) ![]vcsrepo.BlameLine {
	rel := r.rel_path(path)!
	rev := if value := revision { check_rev(&value)! } else { 'HEAD'.to_owned() }
	absolute := r.abs_path(&rel)
	disk := os.read_bytes(absolute) or {
		if current_text == none { return err }
		[]u8{}
	}
	text := if value := current_text { value.clone() } else { encoding.decode(&disk) }
	mut args := ['--literal-pathspecs', 'blame', '--porcelain']
	if options.ignore_whitespace { args << '-w' }
	match options.movement {
		.within_file { args << '-M' }
		.across_files { args << '-C' }
		else {}
	}
	if !r.allowed() { args << '--no-textconv' }
	args << ignore_revs_args(r)
	mut plain := args.clone()
	plain << [rev.clone(), '--', rel.clone()]
	if encoding.ascii_conversion {
		return converted_blame(r, path, &rel, &rev, &text, encoding, &plain, options.ignore_whitespace) or { return err }
	}
	disk_text := encoding.decode(&disk)
	mut contents := disk.clone()
	mut replacement := ''
	if current_text != none && normalized(&text) != normalized(&disk_text) {
		eol := if disk_text.contains('\r\n') {
			'\r\n'
		} else if disk_text.contains('\r') {
			'\r'
		} else {
			'\n'
		}
		replacement = normalized(&text).replace('\n', eol)
		contents = encoding.encode(&replacement, encoding.has_bom(&disk))!
	}
	line_count := inclusive_lines(&text).len
	tracked := blob(r, &rel, &rev)!
	if tracked.values.len == 0 { return uncommitted_lines(line_count) }
	mut contents_blame := false
	mut output := if r.allowed() {
		args << ['--contents', '-']
		if rev != 'HEAD' { args << rev.clone() }
		args << ['--', rel.clone()]
		out := raw(r, args.clone(), contents.clone())!
		if out.success() {
			contents_blame = true
			out.clone()
		} else if lossy(&out.stderr).contains('cannot use --contents') {
			run(r, plain.clone(), []u8{})!
		} else {
			return failure(&out, args.clone())
		}
	} else {
		run(r, plain.clone(), []u8{})!
	}
	s := r.services.get()
	raw_text := output.stdout_str()
	root := r.root()
	mut lines := s.parse_blame(&s.context, &raw_text, &root, &rel)
	for mut line in lines {
		if line.commit.bytes().all(it == `0`) {
			line.author = uncommitted_author
			line.summary = ''
			line.origin_path = none
		}
	}
	if !contents_blame {
		base := file_text(r, path, &rev, encoding)!
		hunks := blame_hunks(r, &base, &text, options.ignore_whitespace)
		for i := hunks.len - 1; i >= 0; i-- {
			h := hunks[i]
			start := math.min(int(h.old_start), lines.len)
			end := math.min(start + int(h.old_lines), lines.len)
			mut next := lines[..start].clone()
			next << uncommitted_lines(int(h.lines))
			next << lines[end..].clone()
			lines = next.clone()
		}
	}
	if lines.len > line_count { lines = lines[..line_count].clone() }
	for lines.len < line_count { lines << uncommitted_lines(1) }
	return lines
}

fn blame_hunks(r &Repo, base &string, text &string, ignore_whitespace bool) []vcsrepo.LineHunk {
	s := r.services.get()
	if !ignore_whitespace { return s.line_hunks(&s.context, base, text) }
	old := blame_strip(base)
	new := blame_strip(text)
	return s.line_hunks(&s.context, &old, &new)
}

fn blame_strip(text &string) string {
	value := normalized(text)
	mut result := value.replace(' ', '').replace('\t', '').replace('\v', '').replace('\f', '')
	if value != '' && !value.ends_with('\n') { result += '\n' }
	return result
}

fn converted_blame(r &Repo, path &string, rel &string, revision &string, text &string, encoding &TextEncoding, args &[]string, ignore_whitespace bool) ![]vcsrepo.BlameLine {
	current := normalized(text)
	mut result := uncommitted_lines(inclusive_lines(&current).len)
	base := blob(r, path, revision)!
	if base.values.len == 0 { return result }
	output := run(r, args.clone(), []u8{})!
	s := r.services.get()
	raw_text := output.stdout_str()
	root := r.root()
	physical := s.parse_blame(&s.context, &raw_text, &root, rel)
	raw_decoded := encoding.decode_raw(&base.values[0])
	raw_text_lines := normalized(&raw_decoded)
	raw_lines := inclusive_lines(&raw_text_lines)
	mut logical := []vcsrepo.BlameLine{}
	for i := 0; i < raw_lines.len && i < physical.len; i++ {
		displayed := encoding.display_text(&raw_lines[i])
		normalized_display := normalized(&displayed)
		for _ in 0 .. inclusive_lines(&normalized_display).len { logical << physical[i].clone() }
	}
	decoded := encoding.decode(&base.values[0])
	hunks := blame_hunks(r, &decoded, &current, ignore_whitespace)
	mut old := 0
	mut new := 0
	for h in hunks {
		unchanged := int(h.start) - new
		for i in 0 .. unchanged {
			if old + i < logical.len && new + i < result.len {
				result[new + i] = logical[old + i].clone()
			}
		}
		old = int(h.old_start + h.old_lines)
		new = int(h.start + h.lines)
	}
	old = math.min(old, logical.len)
	for new < result.len && old < logical.len {
		result[new] = logical[old].clone()
		new++
		old++
	}
	return result
}

fn uncommitted_lines(n int) []vcsrepo.BlameLine {
	now := f64(time.now().unix_milli())
	mut result := []vcsrepo.BlameLine{}
	for _ in 0 .. n {
		result << vcsrepo.BlameLine{ commit: '0'.repeat(40), author: uncommitted_author, time_ms: now }
	}
	return result
}

pub fn diff_text(r &Repo, path &string, staged bool, encoding &TextEncoding) !string {
	borrowed_literal_1 := ':0'

	rel := r.rel_path(path)!
	if !r.allowed() {
		old_rev := if staged { 'HEAD' } else { ':0' }
		old := file_text(r, path, &old_rev, encoding)!
		new := if staged {
			file_text(r, path, &borrowed_literal_1, encoding)!
		} else {
			bytes := os.read_bytes(r.abs_path(&rel)) or { []u8{} }
			encoding.decode(&bytes)
		}
		s := r.services.get()
		hunks := s.line_hunks(&s.context, &old, &new)
		selected := []int{len: hunks.len, init: index}
		return s.partial_patch(&s.context, &rel, &old, &new, &selected)
	}
	mut args := ['-c', 'diff.noprefix=false', '-c', 'diff.mnemonicPrefix=false', '-c', 'diff.external=',
		'--literal-pathspecs']
	entries := index_entries(r)!
	in_index := entries.any(it.path == rel)
	if !staged && !in_index {
		args << ['diff', '--no-color', '--no-ext-diff', '--no-index', '--', '/dev/null', rel.clone()]
		output := raw(r, args.clone(), []u8{})!
		if output.code == ?int(0) || output.code == ?int(1) {
			return decode_diff(&output.stdout, encoding)
		}
		return failure(&output, args.clone())
	}
	args << ['diff', '--no-color', '--no-ext-diff']
	if staged { args << '--cached' }
	args << ['--', rel.clone()]
	output := run(r, args.clone(), []u8{})!
	return decode_diff(&output.stdout, encoding)
}

fn decode_diff(bytes &[]u8, encoding &TextEncoding) string {
	mut hunks := false
	mut output := ''
	mut start := 0
	for i := 0; i <= bytes.len; i++ {
		if i < bytes.len && bytes[i] != `\n` { continue }
		end := if i < bytes.len { i + 1 } else { i }
		if end == start { continue }
		line := bytes[start..end].clone()
		start = end
		if line.clone().bytestr().starts_with('diff --git ') { hunks = false }
		if line.clone().bytestr().starts_with('@@ ') { hunks = true }
		output += if hunks { encoding.decode_raw(&line) } else { lossy(&line) }
	}
	return output
}
