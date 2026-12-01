module pluginsandbox

import os

const resolvers = ['read_root', 'read_roots', 'inside_root', 'inside_roots', 'new_root', 'new_roots',
	'write_root', 'write_roots', 'grant', 'write_grant', 'innermost']

fn spellings(name &string) []string {
	return [
		r'\\.\pipe\' + *name,
		'//./pipe/' + *name,
		r'\\?\pipe\' + *name,
		r'\\?\GLOBALROOT\Device\NamedPipe\' + *name,
		r'\\127.0.0.1\pipe\' + *name,
		r'\\?\UNC\127.0.0.1\pipe\' + *name,
	]
}

fn test_pipe_and_network_paths_are_refused_without_being_opened() {
	root := r'C:\project'
	bases := [root.clone()]
	name := 'openidea-sandbox-test'
	for i, path in spellings(&name) {
		expected := if i < 4 { Lexical.refused } else { Lexical.outside }
		assert judge(&path, &bases, true) == expected, path
	}
	$if windows {
		dir := windows_workspace() or { panic(err) }
		defer { os.rmdir_all(dir) or {} }
		for path in spellings(&name) {
			for mode in resolvers {
				assert !(accepts(mode.clone(), &dir, &path) or { false }), path
			}
		}
	}
}

fn test_streams_and_device_names_are_refused() {
	root := r'C:\project'
	bases := [root.clone()]
	for relative in ['a.txt:hidden', 'a.txt::$DATA', 'NUL', 'con.txt', 'sub/COM1', 'LPT1.log',
		'CONIN$', 'aux. ', 'lpt¹.log'] {
		absolute := root + '\\' + relative
		assert judge(&relative, &bases, true) == .refused
		assert judge(&absolute, &bases, true) == .refused
	}
	$if windows {
		dir := windows_workspace() or { panic(err) }
		defer { os.rmdir_all(dir) or {} }
		for path in ['a.txt:hidden', 'a.txt::$DATA', 'NUL', 'sub/COM1', 'CONIN$'] {
			absolute := os.join_path(dir, path.clone())
			for mode in resolvers {
				assert !(accepts(mode.clone(), &dir, &path) or { false }), path
				assert !(accepts(mode.clone(), &dir, &absolute) or { false }), absolute
			}
		}
	}
}

fn test_a_share_path_is_resolved_only_under_a_root_on_that_share() {
	existing := [r'\\?\UNC\server\share\proj']
	for allowed in [r'\\server\share\proj\a.txt', r'\\SERVER\Share\Proj\src\..\a.txt',
		r'\\?\UNC\server\share\proj', r'C:\proj\a.txt', r'\\?\C:\elsewhere\a.txt', r'D:\x'] {
		assert judge(&allowed, &existing, true) == .resolvable, allowed
	}
	local := [r'C:\proj']
	for outside in [r'\\server\other\a.txt', r'\\elsewhere\share\proj\a.txt',
		r'\\server\share\proj\..\..\other\a.txt', r'\\server\share\project\a.txt'] {
		assert judge(&outside, &existing, true) == .outside, outside
		assert judge(&outside, &local, true) == .outside, outside
	}
	stream := r'\\server\share\proj\a.txt:s'
	assert judge(&stream, &existing, true) == .refused
	for regular in ['console.log', 'com10', 'aux_utils.rs'] {
		assert !names_device(&regular)
	}
}

$if windows {
	fn accepts(mode string, root &string, path &string) !bool {
		roots := [root.clone()]
		return match mode {
			'read_root' { resolve_in_root(root, path)!.len != 0 }
			'read_roots' { resolve_in_roots(&roots, path)!.len != 0 }
			'inside_root' { inside_root(root, path)! }
			'inside_roots' { inside_roots(&roots, path)! }
			'new_root' { resolve_new_in_root(root, path)!.len != 0 }
			'new_roots' { resolve_new_in_roots(&roots, path)!.len != 0 }
			'write_root' { resolve_writable_in_root(root, path)!.len != 0 }
			'write_roots' { resolve_writable_in_roots(&roots, path)!.len != 0 }
			'grant' { resolve_granted(&roots, path)!.len != 0 }
			'write_grant' { resolve_writable(&roots, path)!.len != 0 }
			'innermost' { innermost_root(&roots, path) != none }
			else { panic('unknown resolver') }
		}
	}

	fn test_grant_paths_simplify_drive_paths_and_preserve_unc_prefixes() {
		path := r'\\?\C:\project\a.txt'
		assert strip_verbatim(&path) == r'C:\project\a.txt'
		for plain in [r'C:\project\a.txt', r'\\?\UNC\server\share\a.txt', r'\\server\share\a.txt',
			r'\\?\C:\project\folder.\a.txt'] {
			assert strip_verbatim(&plain) == plain
		}
	}

	fn test_resolvers_return_plain_paths_for_plain_and_verbatim_inputs() ! {
		dir := windows_workspace()!
		defer { os.rmdir_all(dir) or {} }
		root := os.join_path(dir, 'project')
		os.mkdir_all(root.clone())!
		file := os.join_path(root, 'a.txt')
		os.write_file(file.clone(), 'hi')!
		long_root := r'\\?\' + root
		missing := os.join_path(root, 'new', 'deep', 'a.txt')
		roots := [root.clone(), long_root.clone()]
		for base in roots {
			for asked in ['a.txt', file.clone(), r'\\?\' + file] {
				assert resolve_in_root(&base, &asked)! == file
				assert resolve_new_in_root(&base, &asked)! == file
				assert inside_root(&base, &asked)!
			}
			for asked in [r'new\deep\a.txt', missing.clone(), r'\\?\' + missing] {
				assert resolve_new_in_root(&base, &asked)! == missing
				assert inside_root(&base, &asked)!
			}
			grants := [base.clone()]
			assert resolve_granted(&grants, &file)! == file
			assert resolve_writable(&grants, &file)! == file
		}
	}

	fn windows_workspace() !string {
		dir := os.join_path(os.temp_dir(), 'openidea-sandbox-' + os.getpid().str())
		os.mkdir_all(dir.clone())!
		return canonical(&dir)
	}
}
