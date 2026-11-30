module hostlsp

import os
import time

fn test_completion_word_uses_rust_unicode_alphabetic_marks() {
	text := 'let a' + rune(0x345).str() + rune(0x5b0).str()
	word := completion_word_at(text.clone(), Pos{ col: 7 }) or { panic('expected a completion word') }
	assert word.before == 'let '
	assert rust_alphanumeric(rune(0x345))
	assert rust_alphanumeric(rune(0x5b0))
	assert rust_alphanumeric(rune(0x105c0))
	assert !rust_alphanumeric(rune(0x301))
	assert !rust_alphanumeric(rune(0xd800))
	assert !rust_alphanumeric(rune(0x110000))
}

fn test_utf16_offsets_reject_split_surrogate_positions() {
	text := 'a' + rune(0x1f600).str() + 'b\n'
	assert utf16_offset(text.clone(), Pos{ col: 1 }) or { -1 } == 1
	assert utf16_offset(text.clone(), Pos{ col: 2 }) == none
	assert utf16_offset(text.clone(), Pos{ col: 3 }) or { -1 } == 5
	assert utf16_offset(text.clone(), Pos{ line: 1, col: 0 }) or { -1 } == 7
}

fn test_document_coordinates_and_hashes_normalize_crlf_and_cr() {
	text := 'a\r\n' + rune(0x1f600).str() + '\rb'
	normalized := 'a\n' + rune(0x1f600).str() + '\nb'
	assert snapshot_hash(text.clone()) == snapshot_hash(normalized.clone())
	assert utf16_offset(text.clone(), Pos{ col: 1 }) or { -1 } == 1
	assert utf16_offset(text.clone(), Pos{ col: 2 }) == none
	assert utf16_offset(text.clone(), Pos{ line: 1, col: 1 }) == none
	assert utf16_offset(text.clone(), Pos{ line: 1, col: 2 }) or { -1 } == 6
	assert utf16_offset(text.clone(), Pos{ line: 2, col: 0 }) or { -1 } == 7
	assert utf16_offset(text.clone(), Pos{ line: 2, col: 1 }) or { -1 } == 8
	assert snapshot_hash('one\r\ntwo\rthree\r\n') == snapshot_hash('one\ntwo\nthree\n')
	assert snapshot_hash('one\ntwo\nthree\n') != snapshot_hash('one\ntwo\nthree')
}

fn text_path_fixture(label string) string {
	path := os.join_path(os.vtmp_dir(), 'hostlsp_text_${label}_${os.getpid()}_${time.sys_mono_now()}')
	os.mkdir_all(path.clone()) or { panic(err) }
	return path
}

fn test_content_paths_resolve_parent_after_directory_link() {
	$if !windows {
		root := text_path_fixture('parents')
		defer { os.rmdir_all(root.clone()) or {} }
		deep := os.join_path(root.clone(), 'deep')
		inner := os.join_path(deep.clone(), 'inner')
		os.mkdir_all(inner.clone()) or { panic(err) }
		os.symlink(inner.clone(), os.join_path(root.clone(), 'alias')) or { panic(err) }
		write := resolve_in_roots([root.clone()], 'alias/../note.txt', true) or { panic(err) }
		entry := resolve_in_roots([root.clone()], 'alias/../note.txt', false) or { panic(err) }
		assert write == os.join_path(deep.clone(), 'note.txt')
		assert entry == os.join_path(root.clone(), 'note.txt')
		with_separators := resolve_in_roots([root.clone()], 'alias//../note.txt/', true) or { panic(err) }
		assert with_separators == os.join_path(deep.clone(), 'note.txt')
	}
}

fn test_missing_path_separators_do_not_duplicate_components() {
	root := text_path_fixture('separators')
	defer { os.rmdir_all(root.clone()) or {} }
	separator := os.path_separator
	expected := os.join_path(root.clone(), 'new', 'child')
	for relative in ['new${separator}child', 'new${separator}${separator}child',
		'new${separator}child${separator}', 'new${separator}${separator}child${separator}${separator}',
		'new${separator}.${separator}child${separator}'] {
		write := resolve_in_roots([root.clone()], relative.clone(), true) or { panic(err) }
		entry := resolve_in_roots([root.clone()], relative.clone(), false) or { panic(err) }
		ancestor := existing_ancestor(unresolved_join(root.clone(), relative.clone())) or { panic(err) }
		assert write == expected
		assert entry == expected
		assert ancestor == expected
	}
}

fn test_content_paths_keep_existing_file_trailing_separator_errors() {
	$if !windows {
		root := text_path_fixture('file_separator')
		defer { os.rmdir_all(root.clone()) or {} }
		os.write_file(os.join_path(root.clone(), 'file.txt'), 'unchanged') or { panic(err) }
		for path in ['file.txt/', 'file.txt//', 'file.txt/.'] {
			if result := resolve_in_roots([root.clone()], path.clone(), true) {
				assert false, 'file trailing separator unexpectedly accepted: ${result}'
			}
		}
	}
}

fn test_git_metadata_checks_are_relative_to_project_root() {
	base := text_path_fixture('relative')
	defer { os.rmdir_all(base.clone()) or {} }
	root := os.join_path(base.clone(), '.git', 'project')
	os.mkdir_all(root.clone()) or { panic(err) }
	path := resolve_in_roots([root.clone()], 'normal.txt', true) or { panic(err) }
	assert path == os.join_path(root.clone(), 'normal.txt')
	assert reaches_git(root.clone(), os.join_path(root.clone(), '.git', 'config'))
	assert git_component('.git:stream')
	assert !git_component('normal/.gitignore')
}

fn test_missing_parent_components_do_not_spend_symlink_budget() {
	root := text_path_fixture('deep')
	defer { os.rmdir_all(root.clone()) or {} }
	mut names := []string{}
	for i in 0 .. 60 { names << 'd${i}' }
	names << 'file.txt'
	part := names.join(os.path_separator)
	path := resolve_in_roots([root.clone()], part.clone(), true) or { panic(err) }
	assert path == unresolved_join(root.clone(), part.clone())
}

fn test_path_root_and_component_matching() {
	assert within(os.path_separator, os.path_separator)
	assert within(os.path_separator, os.path_separator + 'one')
	assert within('one', 'one' + os.path_separator + 'two')
	assert !within('one', 'one-more')
	assert windows_device_name('con.txt')
	assert windows_device_name('LPT¹.log')
	assert !windows_device_name('concrete.txt')
}

fn test_missing_project_roots_do_not_become_valid_implicitly() {
	base := text_path_fixture('roots')
	defer { os.rmdir_all(base.clone()) or {} }
	missing := os.join_path(base.clone(), 'absent')
	if result := resolve_in_roots([missing.clone()], 'file.txt', true) {
		assert false, 'missing project root unexpectedly accepted: ${result}'
	}
	path := resolve_in_roots([missing.clone(), base.clone()], 'file.txt', true) or { panic(err) }
	assert path == os.join_path(base.clone(), 'file.txt')
}
