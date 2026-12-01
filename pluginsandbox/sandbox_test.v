module pluginsandbox

import os
import rand

fn workspace() !string {
	path := os.join_path(os.temp_dir(), 'openidea-sandbox-' + rand.uuid_v4())
	os.mkdir_all(path.clone())!
	return canonical(&path)
}

fn text_at(dir &string, name string, body string) !string {
	file := os.join_path(*dir, name)
	os.mkdir_all(os.dir(file.clone()))!
	os.write_file(file.clone(), body)!
	return canonical(&file)
}

fn group(dir &string) !([]string, string, string) {
	container := os.join_path(*dir, 'workspace')
	alpha := os.join_path(*dir, 'alpha')
	beta := os.join_path(*dir, 'beta')
	os.mkdir_all(container.clone())!
	os.mkdir_all(alpha.clone())!
	os.mkdir_all(beta.clone())!
	return [container.clone(), alpha.clone(), beta.clone()], container, alpha
}

type RootResolver = fn (&string, &string) !string

fn assert_refused(resolve RootResolver, root &string, requested string, message string) {
	resolve(root, &requested) or {
		assert err.msg().contains(message), err.msg()
		return
	}
	assert false, requested
}

fn test_confines_reads_to_root() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	root := os.join_path(dir, 'proj')
	file := text_at(&root, 'src/a.txt', 'hi')!
	secret := text_at(&dir, 'secret.txt', 's')!
	path := 'src/a.txt'
	local := resolve_in_root(&root, &path)!
	assert local == file && read_text(&local)! == 'hi'
	assert resolve_in_root(&root, &file)! == file
	parent := 'src/../src/a.txt'
	assert resolve_in_root(&root, &parent)! == file
	assert_refused(resolve_in_root, &root, '../secret.txt', 'outside the project root')
	assert_refused(resolve_in_root, &root, secret.clone(), 'outside the project root')
	assert_refused(resolve_in_root, &root, '', 'empty path')
	assert_refused(resolve_in_root, &root, 'missing.txt', 'no such file')
	src := os.join_path(root, 'src')
	read_text(&src) or {
		assert err.msg().contains('not a file')
		return
	}
	assert false
}

fn test_inside_root_covers_missing_paths() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	root := os.join_path(dir, 'proj')
	text_at(&root, 'src/a.txt', 'hi')!
	secret := text_at(&dir, 'secret.txt', 's')!
	for name in ['src/a.txt', 'src', 'missing.txt', 'missing/deep/nested.txt', 'missing/../src/a.txt'] {
		assert inside_root(&root, &name)!
	}
	for name in ['../secret.txt', 'missing/../../secret.txt', 'missing/sub/../../../secret.txt',
		secret.clone()] {
		assert !inside_root(&root, &name)!
	}
	blank := ''
	inside_root(&root, &blank) or {
		assert err.msg() == 'empty path'
		return
	}
	assert false
}

fn test_member_roots_accept_their_files_and_the_container_still_confines() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	roots, container, alpha := group(&dir)!
	notes := text_at(&container, 'src/notes.txt', 'hi')!
	member := text_at(&alpha, 'src/mapper.xml', 'hi')!
	secret := text_at(&dir, 'secret.txt', 's')!
	assert resolve_in_roots(&roots, &member)! == member
	assert (innermost_root(&roots, &member) or { '' }) == alpha
	path := 'src/notes.txt'
	assert resolve_in_roots(&roots, &path)! == notes
	missing := os.join_path(container, 'src', 'gone.txt')
	if _ := resolve_in_roots(&roots, &missing) {
		assert false
	} else {
		assert err.msg() == '${missing}: no such file'
	}
	if _ := resolve_in_roots(&roots, &secret) {
		assert false
	} else {
		assert err.msg().contains('outside the project root')
	}
	assert inside_roots(&roots, &member)!
	assert !inside_roots(&roots, &secret)!
	deep := 'missing/one.txt'
	member_missing := os.join_path(alpha, 'src', 'new.xml')
	assert inside_roots(&roots, &deep)!
	assert inside_roots(&roots, &member_missing)!
	single := [container.clone()]
	assert resolve_in_roots(&single, &path)! == notes
	assert !inside_roots(&single, &member)!
}

fn test_new_and_writable_paths_accept_members() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	roots, container, alpha := group(&dir)!
	member := os.join_path(alpha, 'src', 'new.xml')
	own := os.join_path(container, 'src', 'new.txt')
	relative := 'src/new.txt'
	assert resolve_new_in_roots(&roots, &member)! == member
	assert resolve_writable_in_roots(&roots, &member)! == member
	assert resolve_writable_in_roots(&roots, &relative)! == own
	outside_file := os.join_path(dir, 'escape.txt')
	resolve_writable_in_roots(&roots, &outside_file) or {
		assert err.msg().contains('outside the project root')
		return
	}
	assert false
}

fn test_new_paths_are_confined_to_root() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	root := os.join_path(dir, 'proj')
	os.mkdir_all(os.join_path(root, 'src'))!
	nested := 'src/new/a.txt'
	assert resolve_new_in_root(&root, &nested)! == os.join_path(root, 'src/new/a.txt')
	relative := 'src/../b.txt'
	assert resolve_new_in_root(&root, &relative)! == os.join_path(root, 'b.txt')
	for name in ['../x.txt', 'src/../../x.txt', os.join_path(dir, 'elsewhere.txt')] {
		assert_refused(resolve_new_in_root, &root, name, 'outside')
	}
	assert_refused(resolve_new_in_root, &root, '', 'empty path')
}

fn test_writes_cannot_reach_git_metadata() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	root := os.join_path(dir, 'proj')
	text_at(&root, '.git/config', '[core]\n')!
	os.mkdir_all(os.join_path(root, 'src'))!
	path := 'src/ok.txt'
	assert resolve_new_in_root(&root, &path)! == resolve_writable_in_root(&root, &path)!
	for name in ['.git/config', '.git/hooks/pre-commit', '.GIT/config', 'src/../.git/config',
		'.git./config', '.git /config'] {
		assert_refused(resolve_new_in_root, &root, name.clone(), "git's own files")
		assert_refused(resolve_writable_in_root, &root, name, "git's own files")
	}
}

fn test_background_document_edits_are_relative_and_exclude_control_directories() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	root := os.join_path(dir, 'proj')
	source := text_at(&root, 'src/main.rs', 'fn main() {}\n')!
	text_at(&root, '.git/hooks/pre-commit', '#!/bin/sh\n')!
	text_at(&root, '.openidea/state', 'state\n')!
	path := 'src/main.rs'
	assert resolve_background_document_in_root(&root, &path)! == source
	assert_refused(resolve_background_document_in_root, &root, source.clone(), 'project-relative')
	for name in ['../outside', 'src/../.git/hooks/pre-commit'] {
		assert_refused(resolve_background_document_in_root, &root, name, 'must not leave')
	}
	for name in ['.git/hooks/pre-commit', '.openidea/state'] {
		assert_refused(resolve_background_document_in_root, &root, name, 'control files')
	}
}

fn test_git_folder_is_recognised_under_every_spelling_that_opens_it() {
	for path in ['proj/.git/hooks/pre-commit', 'proj/.git/config', 'proj/sub/.git', 'proj/.GIT/config',
		'proj/.git./config', 'proj/.git /config', 'proj/.git::$INDEX_ALLOCATION/config',
		'repo/.git/modules/lib/hooks/pre-commit'] {
		parts := path_parts(&path)
		assert names_git_dir(&parts)
	}
	for path in ['proj/.gitignore', 'proj/.github/workflows/ci.yml', 'proj/src/git/.gitkeep',
		'proj/a.git/x'] {
		parts := path_parts(&path)
		assert !names_git_dir(&parts)
	}
}

fn test_rejects_binary() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	path := os.join_path(dir, 'b.bin')
	os.write_file_array(path.clone(), [u8(255), 254, 0])!
	read_text(&path) or {
		assert err.msg().contains('UTF-8')
		return
	}
	assert false
}

fn test_read_bytes_returns_the_exact_bytes_up_to_the_cap() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	file := os.join_path(dir, 'b.bin')
	binary := [u8(0x25), 0x50, 0x44, 0x46, 0, 255, 254, 0x1b]
	os.write_file_array(file.clone(), binary.clone())!
	assert read_bytes(&file)! == binary
	if _ := read_bytes(&dir) {
		assert false
	} else {
		assert err.msg().contains('not a file')
	}
	at_cap := os.join_path(dir, 'at-cap.bin')
	os.write_file_array(at_cap.clone(), []u8{len: max_read_bytes, init: 7})!
	assert read_bytes(&at_cap)!.len == max_read_bytes
	over_cap := os.join_path(dir, 'big.bin')
	os.write_file_array(over_cap.clone(), []u8{len: max_read_bytes + 1})!
	read_bytes(&over_cap) or {
		assert err.msg().contains('larger than')
		return
	}
	assert false
}

fn grant_for(dir &string) ![]string {
	path := canonical(dir)!
	return [strip_verbatim(&path)]
}

fn assert_invalid_grant(grants &[]string, path &string, message string) {
	resolve_granted(grants, path) or {
		assert err.code() == 0 && err.msg().contains(message), err.msg()
		return
	}
	assert false, *path
}

fn assert_denied_grant(grants &[]string, path &string) {
	resolve_granted(grants, path) or {
		assert err.code() == 1 && err.msg().starts_with('fs.read:'), err.msg()
		return
	}
	assert false, *path
}

fn test_a_file_outside_every_grant_is_denied_naming_the_capability() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	file := text_at(&dir, 'app.properties', 'name=YonBIP\n')!
	assert_denied_grant(&[]string{}, &file)
	elsewhere := os.join_path(dir, 'elsewhere')
	os.mkdir_all(elsewhere.clone())!
	grants := grant_for(&elsewhere)!
	assert_denied_grant(&grants, &file)
}

fn test_a_grant_covers_what_is_under_it_but_not_a_sibling_with_its_prefix() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	granted := os.join_path(dir, 'seeyon')
	file := text_at(&granted, 'conf/server.xml', '<server/>')!
	other := text_at(&dir, 'seeyon-old/app.properties', 'x=1')!
	grants := grant_for(&granted)!
	assert resolve_granted(&grants, &file)! == file
	assert resolve_granted(&grants, &granted)! == granted
	assert_denied_grant(&grants, &other)
}

fn test_a_granted_symlink_target_must_still_be_covered() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	granted := os.join_path(dir, 'granted')
	os.mkdir_all(granted.clone())!
	secret := text_at(&dir, 'secret.txt', 's')!
	grants := grant_for(&granted)!
	$if !windows {
		link := os.join_path(granted, 'link')
		os.symlink(secret.clone(), link.clone())!
		assert_denied_grant(&grants, &link)
	} $else {
		assert resolve_granted(&grants, &granted)! == granted
	}
}

fn test_a_path_must_be_absolute_and_exist() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	grants := grant_for(&dir)!
	relative := 'app.properties'
	assert_invalid_grant(&grants, &relative, 'absolute')
	missing := os.join_path(dir, 'missing')
	assert_invalid_grant(&grants, &missing, 'no such file')
}

fn test_a_root_grant_is_refused() ! {
	dir := workspace()!
	defer { os.rmdir_all(dir) or {} }
	file := text_at(&dir, 'a.txt', 'hi')!
	root := $if windows { file[..3] } $else { '/' }
	grants := [root.clone()]
	assert_invalid_grant(&grants, &file, 'whole file system')
}

fn test_a_tilde_starts_at_the_users_home() {
	mut home := os.getenv('HOME')
	if home == '' {
		home = os.getenv('USERPROFILE')
	}
	if home == '' {
		return
	}
	for requested, expected in {
		'~':                home.clone()
		'~/app.properties': os.join_path(home, 'app.properties')
		'relative/x':       'relative/x'
	} {
		assert expand_tilde(&requested) == expected
	}
}

$if !windows {
	fn test_a_grant_declared_through_a_symlinked_directory_covers_its_files() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		real := os.join_path(dir, 'real')
		file := text_at(&real, 'a.txt', 'a')!
		link := os.join_path(dir, 'link')
		os.symlink(real, link.clone())!
		grants := [link.clone()]
		through_link := os.join_path(link, 'a.txt')
		assert resolve_granted(&grants, &through_link)! == file
		assert resolve_granted(&grants, &file)! == file
	}

	fn test_a_symlink_is_named_not_followed() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'proj')
		file := text_at(&root, 'target.txt', 't')!
		link := os.join_path(root, 'link.txt')
		os.symlink(file, link.clone())!
		os.symlink(dir.clone(), os.join_path(root, 'out'))!
		path := 'link.txt'
		assert resolve_new_in_root(&root, &path)! == link
		assert_refused(resolve_new_in_root, &root, 'out/x.txt', 'outside')
	}

	fn test_background_document_edits_refuse_final_and_ancestor_symlinks() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'proj')
		file := text_at(&root, 'src/main.rs', 'fn main() {}\n')!
		os.symlink(file, os.join_path(root, 'final-link.rs'))!
		os.symlink(os.join_path(root, 'src'), os.join_path(root, 'linked-src'))!
		for path in ['final-link.rs', 'linked-src/main.rs'] {
			assert_refused(resolve_background_document_in_root, &root, path, 'symbolic links')
		}
	}

	fn test_writable_paths_follow_existing_and_dangling_symlinks() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'proj')
		outside_file := text_at(&dir, 'outside.txt', 'unchanged')!
		inside_file := text_at(&root, 'inside.txt', 'before')!
		for name, target in {
			'outside':          outside_file.clone()
			'dangling-outside': os.join_path(dir, 'missing.txt')
			'inside':           'inside.txt'
			'dangling-inside':  'new/deep.txt'
			'chain':            'dangling-outside'
			'cycle':            'cycle'
		} {
			os.symlink(target, os.join_path(root, name))!
		}
		for name in ['outside', 'dangling-outside', 'chain'] {
			assert_refused(resolve_writable_in_root, &root, name.clone(), 'outside the project root')
			assert_refused(resolve_writable_in_root, &root, 'missing/../${name}', 'outside the project root')
		}
		assert_refused(resolve_writable_in_root, &root, 'cycle', 'too many symbolic links')
		inside := 'inside'
		assert resolve_writable_in_root(&root, &inside)! == inside_file
		dangling := 'dangling-inside'
		assert resolve_writable_in_root(&root, &dangling)! == os.join_path(root, 'new/deep.txt')
		assert os.read_file(outside_file)! == 'unchanged'
		assert !os.exists(os.join_path(dir, 'missing.txt'))
	}

	fn test_writable_grants_confine_dangling_symlink_targets() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'granted')
		os.mkdir_all(root.clone())!
		grants := grant_for(&root)!
		outside_link := os.join_path(root, 'outside')
		inside_link := os.join_path(root, 'inside')
		os.symlink('../missing.txt', outside_link.clone())!
		os.symlink('new.txt', inside_link.clone())!
		assert resolve_writable(&grants, &inside_link)! == os.join_path(root, 'new.txt')
		resolve_writable(&grants, &outside_link) or {
			assert err.code() == 1 && err.msg().starts_with('fs.write:')
			return
		}
		assert false
	}

	fn test_entry_operations_do_not_follow_outside_symlinks() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'proj')
		os.mkdir_all(root.clone())!
		outside_file := text_at(&dir, 'outside.txt', 'unchanged')!
		os.symlink(outside_file.clone(), os.join_path(root, 'link'))!
		link := 'link'
		renamed := 'renamed'
		from := resolve_new_in_root(&root, &link)!
		to := resolve_new_in_root(&root, &renamed)!
		os.rename(from.clone(), to.clone())!
		assert !os.exists(from)
		assert os.is_link(to.clone())
		os.rm(resolve_new_in_root(&root, &renamed)!)!
		assert !os.is_link(to)
		assert os.read_file(outside_file)! == 'unchanged'
	}

	fn test_symlinks_cannot_escape() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'proj')
		os.mkdir_all(root.clone())!
		secret := text_at(&dir, 'secret.txt', 's')!
		os.symlink(secret, os.join_path(root, 'link'))!
		os.symlink(dir.clone(), os.join_path(root, 'dirlink'))!
		assert_refused(resolve_in_root, &root, 'link', 'outside')
		for name in ['link', 'link/../x', 'dirlink/secret.txt', 'dirlink/missing.txt'] {
			assert !inside_root(&root, &name)!
		}
	}

	fn test_backslashes_are_literal_in_unix_names() ! {
		dir := workspace()!
		defer { os.rmdir_all(dir) or {} }
		path := r'sub\file.txt'
		expected := dir + '/' + path
		os.write_file(expected.clone(), 'literal')!
		assert resolve_in_root(&dir, &path)! == expected
		assert resolve_writable_in_root(&dir, &path)! == expected
		assert resolve_new_in_root(&dir, &path)! == expected
	}
}
