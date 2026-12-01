module childprocess

import os
import rand
import time

fn var(name string, value string) Variable {
	return Variable{ name: name, value: value }
}

fn fixture_variables(pairs [][]string) []Variable {
	mut vars := []Variable{}
	for pair in pairs {
		vars << var(pair[0].clone(), pair[1].clone())
	}
	return vars
}

fn fix(name string, value ?string) Change {
	return Change{ name: name, value: value }
}

fn fixture_fixes(pairs [][]string) []Change {
	vars := fixture_variables(pairs)
	return appimage_env_fixes(&vars)
}

fn temp_workspace() !string {
	path := os.join_path(os.temp_dir(), 'openidea-child-' + rand.uuid_v4())
	os.mkdir_all(path.clone())!
	return os.real_path(path)
}

fn child_variable(cmd &os.Process, name string) ?string {
	for entry in cmd.env {
		if entry.all_before('=') == name {
			return entry.all_after('=')
		}
	}
	return none
}

fn test_process_alive_tells_live_from_dead_pids() {
	assert process_alive(u32(os.getpid()))
	assert !process_alive(0)
	program := $if windows { 'cmd.exe' } $else { '/usr/bin/true' }
	mut child := os.new_process(program)
	$if windows {
		child.set_args(['/D', '/C', 'exit 0'])
	}
	child.run()
	pid := u32(child.pid)
	assert pid > 0
	child.wait()
	child.close()
	assert !process_alive(pid)
}

fn test_append_path_entries_keeps_the_order_and_adds_what_is_missing() {
	windows := native_windows()
	first := join_path_entries(&['a', 'b'], windows) or { panic('invalid first path') }
	second := join_path_entries(&['b', 'c'], windows) or { panic('invalid second path') }
	expected := join_path_entries(&['a', 'b', 'c'], windows) or { panic('invalid final path') }
	empty := ''
	c := 'c'
	assert append_path_entries(&first, &second) == expected
	assert append_path_entries(&empty, &c) == c
}

fn test_shell_env_adds_only_what_the_process_lacks_and_the_overlay_wins() {
	defer {
		set_env_overlay([]Change{})
		set_shell_env([]Variable{})
	}
	set_shell_env([var('OPENIDEA_SHELL_ONLY_VAR', '1'), var('PATH', '/from/shell')])
	assert shell_env() == [var('OPENIDEA_SHELL_ONLY_VAR', '1')]
	set_shell_env([var('OPENIDEA_OVERLAY_A', 'shell'), var('OPENIDEA_OVERLAY_B', 'b')])
	set_env_overlay([fix('OPENIDEA_OVERLAY_A', 'project'), fix('PATH', '/reloaded'), fix('HOME', none)])
	mut cmd := os.new_process('true')
	cmd.set_environment({
		'PATH': '/custom'
	})
	explicit := []Change{}
	host_env(mut cmd, &explicit)
	assert (child_variable(cmd, 'OPENIDEA_OVERLAY_A') or { '' }) == 'project'
	assert (child_variable(cmd, 'PATH') or { '' }) == '/custom'
	assert child_variable(cmd, 'HOME') == none
	assert shell_env() == [var('OPENIDEA_OVERLAY_B', 'b')]
	assert (child_variable(cmd, 'OPENIDEA_OVERLAY_B') or { '' }) == 'b'

	mut own := os.new_process('true')
	own.set_environment({
		'OPENIDEA_OVERLAY_B': 'old'
	})
	custom := [fix('OPENIDEA_OVERLAY_B', 'call site')]
	host_env(mut own, &custom)
	assert (child_variable(own, 'OPENIDEA_OVERLAY_B') or { '' }) == 'call site'
	shell_only := 'OPENIDEA_OVERLAY_B'
	search := 'PATH'
	assert (host_var_os(&shell_only) or { '' }) == 'b'
	assert (host_var_os(&search) or { '' }) == '/reloaded'
	vars := host_vars()
	assert !vars.any(it.name == 'HOME')
	assert vars.any(it.name == 'OPENIDEA_OVERLAY_A' && it.value == 'project')
	assert host_env_fixes().len == env_overlay().len
}

fn test_a_child_inside_a_project_gets_its_environment() ! {
	dir := temp_workspace()!
	defer { os.rmdir_all(dir) or {} }
	root := os.join_path(dir, 'project')
	child_dir := os.join_path(root, 'src')
	outside := os.join_path(dir, 'other')
	os.mkdir_all(child_dir.clone())!
	os.mkdir_all(outside.clone())!
	constant := 'OPENIDEA_PROJECT_TEST_VAR'
	devshell := $if windows { r'C:\nix\store\x-devshell\bin' } $else { '/nix/store/x-devshell/bin' }
	set_project_env(&root, [fix(constant.clone(), 'devshell'), fix('PATH', devshell.clone()),
		fix('OPENIDEA_PROJECT_TEST_UNSET', none)])
	defer { set_project_env(&root, []Change{}) }
	prev := [fix(constant.clone(), 'proxy')]
	set_proxy_env(prev)
	defer { set_proxy_env([]Change{}) }
	mut inside := os.new_process('true')
	inside.set_work_folder(child_dir)
	explicit := [fix(constant.clone(), 'call site')]
	prepare(mut inside, &explicit)
	assert (child_variable(inside, 'PATH') or { '' }) == devshell
	assert child_variable(inside, 'OPENIDEA_PROJECT_TEST_UNSET') == none
	assert (child_variable(inside, constant.clone()) or { '' }) == 'call site'
	set_proxy_env([]Change{})

	mut other := os.new_process('true')
	other.set_work_folder(outside)
	empty := []Change{}
	host_env(mut other, &empty)
	assert child_variable(other, constant.clone()) == none
	mut no_dir := os.new_process('true')
	host_env(mut no_dir, &empty)
	assert child_variable(no_dir, constant.clone()) == none
	changes := host_env_fixes_in(&root)
	assert changes.any(it.name == constant && it.value != none)
	vars := host_vars_in(&root)
	assert vars.any(it.name == constant && it.value == 'devshell')
	assert (host_var_os_in(&root, &constant) or { '' }) == 'devshell'
	assert host_var_os(&constant) == none
	search := 'PATH'
	assert (host_var_os_in(&root, &search) or { '' }) == devshell
	set_project_env(&root, []Change{})
	assert !host_vars_in(&root).any(it.name == constant)
}

fn test_changes_apply_in_order() {
	input := [var('A', '1'), var('B', '2')]
	changes := [fix('A', '3'), fix('B', none), fix('C', '4'), fix('D', none)]
	assert apply_changes(input, &changes) == [var('A', '3'), var('C', '4')]
}

fn test_appimage_entries_are_dropped_and_host_entries_kept() {
	got := fixture_fixes([
		['APPDIR', '/tmp/.mount_OpenIDabc'],
		['LD_LIBRARY_PATH',
			'/tmp/.mount_OpenIDabc/usr/lib/:/tmp/.mount_OpenIDabc/usr/lib/x86_64-linux-gnu/:/opt/cuda/lib64:/usr/local/lib'],
		['PATH',
			'/tmp/.mount_OpenIDabc/usr/bin/:/tmp/.mount_OpenIDabc/usr/sbin/:/usr/local/bin:/usr/bin'],
		['XDG_DATA_DIRS', '/tmp/.mount_OpenIDabc/usr/share:/usr/share:/usr/local/share:/usr/share'],
		['HOME', '/home/me'],
		['JAVA_HOME', '/opt/jdk'],
	])
	assert got == [fix('APPDIR', none), fix('LD_LIBRARY_PATH', '/opt/cuda/lib64:/usr/local/lib'),
		fix('PATH', '/usr/local/bin:/usr/bin'),
		fix('XDG_DATA_DIRS', '/usr/share:/usr/local/share:/usr/share')]
}

fn test_entries_of_a_previous_updates_mount_are_dropped() {
	got := fixture_fixes([
		['APPDIR', '/tmp/.mount_OpenIDjIlFFA'],
		['LD_LIBRARY_PATH',
			'/tmp/.mount_OpenIDjIlFFA/usr/lib/:/tmp/.mount_OpenIDdaNGfM/usr/lib/:/usr/local/lib'],
		['PATH', '/tmp/.mount_OpenIDjIlFFA/usr/bin/:/tmp/.mount_OpenIDdaNGfM/usr/bin/:/usr/bin'],
		['GIO_MODULE_DIR', '/tmp/.mount_OpenIDdaNGfM/usr/lib/gio/modules'],
	])
	assert got == [fix('APPDIR', none), fix('LD_LIBRARY_PATH', '/usr/local/lib'),
		fix('PATH', '/usr/bin'), fix('GIO_MODULE_DIR', none)]
}

fn test_variables_left_empty_are_removed() {
	items := fixture_fixes([
		['APPIMAGE', '/opt/openidea/OpenIDEA.AppImage'],
		['APPDIR', '/tmp/.mount_x/'],
		['ARGV0', '/opt/openidea/OpenIDEA.AppImage'],
		['OWD', '/home/me'],
		['LD_LIBRARY_PATH', '/tmp/.mount_x/usr/lib/:/tmp/.mount_x/lib/:'],
		['GIO_MODULE_DIR', '/tmp/.mount_x/usr/lib/gio/modules'],
		['GTK_DATA_PREFIX', '/tmp/.mount_x'],
		['GDK_PIXBUF_MODULE_FILE', '/tmp/.mount_x/usr/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache'],
		['GST_PLUGIN_SYSTEM_PATH_1_0', '/tmp/.mount_x/usr/lib/gstreamer-1.0'],
		['GTK_THEME', ''],
	])
	assert items.all(it.value == none)
	assert items.map(it.name.clone()) == ['APPIMAGE', 'APPDIR', 'ARGV0', 'OWD', 'LD_LIBRARY_PATH',
		'GIO_MODULE_DIR', 'GTK_DATA_PREFIX', 'GDK_PIXBUF_MODULE_FILE', 'GST_PLUGIN_SYSTEM_PATH_1_0',
		'GTK_THEME']
}

fn test_a_saved_original_value_wins() {
	got := fixture_fixes([
		['APPDIR', '/tmp/.mount_x'],
		['LD_LIBRARY_PATH', '/tmp/.mount_x/usr/lib:/opt/lib'],
		['LD_LIBRARY_PATH_ORIG', '/opt/lib:/home/me/lib'],
		['PYTHONHOME', '/tmp/.mount_x/usr'],
		['PYTHONHOME_ORIG', ''],
	])
	assert got == [fix('APPDIR', none), fix('LD_LIBRARY_PATH', '/opt/lib:/home/me/lib'),
		fix('PYTHONHOME', none)]
}

fn test_outside_an_appimage_nothing_changes() {
	assert fixture_fixes([['LD_LIBRARY_PATH', '/opt/lib:'], ['PATH', '/usr/bin'], ['GTK_THEME',
		'']]).len == 0
	assert fixture_fixes([['APPDIR', ''], ['PATH', '/usr/bin']]).len == 0
	assert fixture_fixes([['APPDIR', '/'], ['PATH', '/usr/bin']]).len == 0
}

fn test_host_env_keeps_what_the_call_site_set() {
	mut cmd := os.new_process('true')
	explicit := [fix('PATH', '/custom')]
	prepare(mut cmd, &explicit)
	assert (child_variable(cmd, 'PATH') or { '' }) == '/custom'
}

fn test_unix_uses_the_name_as_is() {
	name := 'kotlinc'
	assert executable_names(&name, false, '.BAT') == ['kotlinc']
}

fn test_windows_appends_pathext_extensions() {
	kotlin := 'kotlinc'
	node := 'npx'
	rust := 'rustc.EXE'
	gradle := 'gradlew.bat'
	python := 'python3.12'
	assert executable_names(&kotlin, true, none) == ['kotlinc.com', 'kotlinc.exe', 'kotlinc.bat',
		'kotlinc.cmd']
	assert executable_names(&node, true, '.EXE;.CMD;;') == ['npx.exe', 'npx.cmd']
	assert executable_names(&node, true, '  ') == executable_names(&node, true, none)
	assert executable_names(&rust, true, none) == ['rustc.EXE']
	assert executable_names(&gradle, true, none) == ['gradlew.bat']
	assert executable_names(&python, true, '.EXE') == ['python3.12.exe']
}

fn test_finds_batch_files_and_skips_extensionless_scripts_on_windows() ! {
	root := temp_workspace()!
	defer { os.rmdir_all(root) or {} }
	a := os.join_path(root, 'a')
	b := os.join_path(root, 'b')
	os.mkdir_all(a.clone())!
	os.mkdir_all(b.clone())!
	os.write_file(os.join_path(a, 'tsx'), '#!/bin/sh\n')!
	os.write_file(os.join_path(b, 'tsx.cmd'), '@echo off\n')!
	os.write_file(os.join_path(b, 'kotlinc.bat'), '@echo off\n')!
	dirs := [a.clone(), b.clone()]
	win_search := join_path_entries(&dirs, true) or { return error('failed to construct Windows path') }
	posix_search := join_path_entries(&dirs, false) or { a.clone() }
	node := 'tsx'
	kotlin := 'kotlinc'
	nope := 'nope'
	assert (find_executable_in(&node, &win_search, true, none) or { '' }) == os.join_path(b, 'tsx.cmd')
	assert (find_executable_in(&kotlin, &win_search, true, none) or { '' }) == os.join_path(b, 'kotlinc.bat')
	$if !windows {
		assert (find_executable_in(&node, &posix_search, false, none) or { '' }) == os.join_path(a, 'tsx')
		assert find_executable_in(&kotlin, &posix_search, false, none) == none
	}
	assert find_executable_in(&nope, &win_search, true, none) == none
}

fn test_find_executable_finds_bare_names_on_the_given_path() ! {
	root := temp_workspace()!
	defer { os.rmdir_all(root) or {} }
	a := os.join_path(root, 'a')
	b := os.join_path(root, 'b')
	os.mkdir_all(a.clone())!
	os.mkdir_all(b.clone())!
	posix := os.join_path(a, 'agent')
	batch := os.join_path(b, 'agent.cmd')
	os.write_file(posix.clone(), '#!/bin/sh\n')!
	os.write_file(batch.clone(), '@echo off\n')!
	dirs := [a.clone(), b.clone()]
	search := join_path_entries(&dirs, native_windows()) or { return error('failed to construct path') }
	name := 'agent'
	failed := 'nope'
	want := $if windows { batch.clone() } $else { posix.clone() }
	assert (find_executable(&name, &search) or { '' }) == want
	assert find_executable(&failed, &search) == none
}

$if !windows {
	fn test_process_alive_rejects_ids_that_are_not_a_single_process() {
		assert !process_alive(u32(0xffffffff))
	}

	fn test_process_tree_lists_the_child_of_a_shell() {
		mut child := os.new_process('/bin/sh')
		own_group(mut child)
		child.set_args(['-c', 'sleep 5 & wait'])
		child.run()
		defer {
			kill_tree(mut child)
			child.close()
		}
		stopwatch := time.new_stopwatch()
		mut tree := process_tree(child.pid)
		for tree.len < 2 && stopwatch.elapsed() < 2 * time.second {
			time.sleep(20 * time.millisecond)
			tree = process_tree(child.pid)
		}
		assert tree[0] == child.pid
		assert tree.len >= 2
		assert !(child.pid in tree[1..])
	}

	fn start(script string, root &string, ready string) !&os.Process {
		mut child := os.new_process('/bin/sh')
		own_group(mut child)
		child.set_args(['-c', script])
		child.set_work_folder(*root)
		child.run()
		path := os.join_path(*root, ready)
		stopwatch := time.new_stopwatch()
		for !os.exists(path) {
			if stopwatch.elapsed() >= 5 * time.second {
				kill_tree(mut child)
				child.close()
				return error('the child script did not become ready')
			}
			time.sleep(10 * time.millisecond)
		}
		return child
	}

	fn assert_gone(pid u32) {
		stopwatch := time.new_stopwatch()
		for process_alive(pid) && stopwatch.elapsed() < 5 * time.second {
			time.sleep(20 * time.millisecond)
		}
		assert !process_alive(pid), 'child process survived group termination'
	}

	const pid_script = r'sleep 30 & echo $! > pid.tmp && mv pid.tmp pid; wait'

	fn test_kill_tree_of_reaches_what_the_child_started() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		mut child := start(pid_script, &root, 'pid')!
		defer {
			kill_tree(mut child)
			child.close()
		}
		pid := os.read_file(os.join_path(root, 'pid'))!.trim_space().u32()
		assert pid > 0 && process_alive(pid)
		assert pid in descendants(u32(child.pid))
		kill_tree_of(u32(child.pid))
		child.wait()
		assert_gone(pid)
	}

	fn test_kill_tree_kills_what_the_child_started() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		mut child := start(pid_script, &root, 'pid')!
		defer { child.close() }
		pid := os.read_file(os.join_path(root, 'pid'))!.trim_space().u32()
		kill_tree(mut child)
		assert !child.is_alive()
		assert_gone(pid)
	}

	fn test_terminate_tree_lets_the_child_clean_up() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		mut child := start("trap 'touch cleaned; exit 0' TERM; touch ready; sleep 30 & wait", &root,
			'ready')!
		defer { child.close() }
		terminate_tree(mut child, 500 * time.millisecond)
		assert os.exists(os.join_path(root, 'cleaned'))
		assert !child.is_alive()
	}

	fn test_terminate_tree_still_kills_a_child_that_ignores_sigterm() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		mut child := start("trap '' TERM; touch ready; while :; do sleep 1; done", &root, 'ready')!
		defer { child.close() }
		stopwatch := time.new_stopwatch()
		terminate_tree(mut child, 50 * time.millisecond)
		assert !child.is_alive()
		assert stopwatch.elapsed() < 5 * time.second
	}
}

$if windows {
	fn C.RegCreateKeyExW(voidptr, &u16, u32, voidptr, u32, u32, voidptr, voidptr, voidptr) int
	fn C.RegDeleteTreeW(voidptr, &u16) int

	fn test_batch_launch_keeps_runtime_paths_when_cmd_would_drop_path() ! {
		root := temp_workspace()!
		defer { os.rmdir_all(root) or {} }
		script := os.join_path(root, 'server.CMD')
		os.write_file(script.clone(), '@echo off\r\nif not defined PATH exit /b 42\r\n')!
		selected := os.join_path(root, 'Selected Runtime')
		fallback := os.join_path(root, 'Fallback Runtime')
		os.mkdir_all(selected.clone())!
		os.mkdir_all(fallback.clone())!
		missing := os.join_path(root, 'uninstalled-'.repeat(12))
		unc := r'\\openidea-test\share\bin'
		mut dirs := [selected.clone()]
		for _ in 0 .. 60 {
			dirs << missing.clone()
		}
		dirs << [unc.clone(), 'relative', fallback.clone()]
		path := join_path_entries(&dirs, true) or { return error('invalid test PATH') }
		available := [selected.clone(), unc.clone(), 'relative', fallback.clone()]
		compact := join_path_entries(&available, true) or { return error('invalid compact PATH') }
		explicit := [fix('PATH', path.clone())]

		mut cmd := os.new_process(script)
		defer { cmd.close() }
		cmd.set_work_folder(root.clone())
		prepare(mut cmd, &explicit)
		assert (child_variable(cmd, 'PATH') or { '' }) == compact
		cmd.run()
		assert cmd.pid > 0, cmd.err
		cmd.wait()
		assert cmd.code == 0, cmd.err

		mut native := os.new_process(os.join_path(root, 'server.exe'))
		defer { native.close() }
		prepare(mut native, &explicit)
		assert (child_variable(native, 'PATH') or { '' }) == path
	}

	fn test_user_path_reads_the_current_users_path() {
		if path := user_path() {
			assert path.trim_space() != ''
			assert path_entries(&path, true).len > 0
		}
	}

	struct RegistryTestState {
		key      voidptr
		name     string
		variable string
		previous ?string
	}

	fn (state &RegistryTestState) cleanup() {
		C.RegCloseKey(state.key)
		name := wide(&state.name)
		C.RegDeleteTreeW(voidptr(C.HKEY_CURRENT_USER), name.data)
		variable := state.variable.clone()
		if previous := state.previous {
			os.setenv(variable, previous.clone(), true)
		} else {
			os.unsetenv(variable)
		}
	}

	fn write_registry_test_value(key voidptr, label string, kind u32, value string) {
		name := wide(&label)
		units := wide(&value)
		assert C.RegSetValueExW(key, name.data, 0, kind, &u8(units.data), u32(units.len * 2)) == 0
	}

	fn test_registry_strings_expand_and_stay_terminator_free() {
		name := 'Software\\ai.l0ng.openidea.registry-read-test-${os.getpid()}'
		variable := 'OPENIDEA_TEST_REGVAR_${os.getpid()}'
		long := 'x'.repeat(600)
		units := wide(&name)
		mut key := voidptr(unsafe { nil })
		assert C.RegCreateKeyExW(voidptr(C.HKEY_CURRENT_USER), units.data, 0, unsafe { nil },
			C.REG_OPTION_VOLATILE, C.KEY_READ | C.KEY_WRITE, unsafe { nil }, &key, unsafe { nil }) == 0
		state := RegistryTestState{
			key:      key
			name:     name
			variable: variable.clone()
			previous: os.getenv_opt(variable.clone())
		}
		defer { state.cleanup() }
		assert os.setenv(variable.clone(), long.clone(), true) == 0
		plain := 'Plain'
		expand := 'Expand'
		expanded_long := 'ExpandLong'
		trailing := 'TrailingGarbage'
		expand_trailing := 'ExpandTrailingGarbage'
		empty := 'Empty'
		missing := 'Missing'
		write_registry_test_value(key, plain.clone(), C.REG_SZ, 'plain')
		write_registry_test_value(key, expand.clone(), C.REG_EXPAND_SZ, '%${variable}%\\bin')
		write_registry_test_value(key, expanded_long.clone(), C.REG_EXPAND_SZ, '%${variable}%')
		write_registry_test_value(key, trailing.clone(), C.REG_SZ, 'C:\\Zed\\bin\0n')
		write_registry_test_value(key, expand_trailing.clone(), C.REG_EXPAND_SZ, '%${variable}%\\bin\0n')
		write_registry_test_value(key, empty.clone(), C.REG_SZ, '')
		assert read_registry_string(key, &plain) == ?string('plain')
		assert read_registry_string(key, &expand) == ?string('${long}\\bin')
		assert read_registry_string(key, &expanded_long) == ?string(long.clone())
		assert read_registry_string(key, &trailing) == ?string('C:\\Zed\\bin')
		assert read_registry_string(key, &expand_trailing) == ?string('${long}\\bin')
		assert read_registry_string(key, &empty) == ?string('')
		assert read_registry_string(key, &missing) == none
	}

	fn launch_tree() !&os.Process {
		mut cmd := os.new_process('cmd.exe')
		cmd.set_args(['/D', '/S', '/C', 'set /p ready= && ping -n 60 127.0.0.1 >NUL'])
		cmd.create_no_window = true
		cmd.set_redirect_stdio()
		cmd.run()
		if cmd.pid <= 0 {
			cmd.close()
			return error('cmd.exe did not start')
		}
		return cmd
	}

	fn capture_launched_tree(mut cmd os.Process) ProcessTree {
		cmd.stdin_write('start\r\n')
		stopwatch := time.new_stopwatch()
		for descendants(u32(cmd.pid)).len == 0 && stopwatch.elapsed() < 5 * time.second {
			time.sleep(20 * time.millisecond)
		}
		return capture_process_tree(u32(cmd.pid))
	}

	fn assert_windows_tree_gone(tree &ProcessTree) {
		stopwatch := time.new_stopwatch()
		for tree.is_running() && stopwatch.elapsed() < 10 * time.second {
			time.sleep(20 * time.millisecond)
		}
		assert !tree.is_running(), 'the tree survived the job'
	}

	fn test_job_terminates_the_tree_the_root_started() ! {
		mut cmd := launch_tree()!
		defer {
			kill_tree(mut cmd)
			cmd.close()
		}
		job := job_for_child(cmd) or { return error('the job must take the launch') }
		tree := capture_launched_tree(mut cmd)
		assert tree.handles.len > 1
		assert tree.is_running()
		assert job.is_running()
		assert job.terminate()
		assert_windows_tree_gone(&tree)
		assert !job.is_running()
		cmd.wait()
	}

	fn test_a_later_spawned_root_joins_the_job() ! {
		mut first := launch_tree()!
		defer {
			kill_tree(mut first)
			first.close()
		}
		job := job_for_child(first) or { return error('the job must take the launch') }
		mut second := launch_tree()!
		defer {
			kill_tree(mut second)
			second.close()
		}
		assert job.assign_pid(u32(second.pid))
		assert job.contains_pid(u32(second.pid))
		tree := capture_launched_tree(mut second)
		assert tree.handles.len > 1
		assert job.terminate()
		assert_windows_tree_gone(&tree)
		first.wait()
		second.wait()
	}

	fn test_a_dead_pid_makes_no_job() {
		assert job_for_pid(u32(0xffffffff)) == none
	}
}
