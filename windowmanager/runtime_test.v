module windowmanager

import os
import math
import time
import x.json2
import sync.arc

fn p(value string) string { return value }

fn s(values []string) []string { return values }

fn w(label string, holds Holds) WindowHolds { return WindowHolds{ label: label, holds: holds } }

fn take(state &WindowsState, label string) Launch {
	return state.take_launch(label) or { panic('missing launch ${label}') }
}

fn temp_dir() string {
	path := os.join_path(os.temp_dir(), 'openidea-window-${time.now().unix_nano()}')
	os.mkdir_all(path) or { panic(err) }
	return os.real_path(path)
}

fn test_diff_window_identity_keeps_revisions_distinct_and_ignores_reveal_line() {
	mut diff := DiffLaunch{ path: '/p/a.txt', left: DiffSide{ kind: .rev, rev: 'HEAD' }, right: DiffSide{ kind: .worktree } }
	id := diff_window_id(diff)
	diff.line = u32(12)
	diff.col = u32(3)
	diff.line_side = .right
	assert diff_window_id(diff) == id
	diff.middle = DiffSide{ kind: .rev, rev: ':0' }
	assert diff_window_id(diff) != id
	diff.middle = none
	diff.right = DiffSide{ kind: .rev, rev: ':0' }
	assert diff_window_id(diff) != id
	diff.path = '/p/b.txt'
	assert diff_window_id(diff) != id
}

fn test_diff_window_keeps_file_and_selection_label_details() {
	for source in ['{"type":"worktree","label":"file.rs","labelDetail":"src"}',
		'{"type":"text","text":"let x = 1;","label":"Selection from file.rs","labelDetail":""}',
		'{"type":"text","text":"let x = 2;","label":"From Clipboard"}'] {
		parsed := diff_side_from_json(source) or { panic(err) }
		actual := json2.decode[json2.Any](diff_side_to_json(parsed)) or { panic(err) }
		expected := json2.decode[json2.Any](source) or { panic(err) }
		assert actual == expected
	}
}

fn test_a_project_window_starts_with_the_header_its_page_draws() {
	mut a := Appearance{}
	assert initial_titlebar_height(a, true) == 40
	a.compact_mode = true
	assert initial_titlebar_height(a, true) == 32
	a.show_main_toolbar = false
	assert initial_titlebar_height(a, true) == 30
	assert initial_titlebar_height(a, false) == 32
	a.zoom = 150
	assert initial_titlebar_height(a, true) == 45
	a.zoom = 900
	assert initial_titlebar_height(a, true) == 90
}

fn test_frame_color_follows_theme_and_os_mode() {
	mut a := Appearance{}
	assert frame_color(a, true) == Color{0xe9, 0xea, 0xee, 255}
	a.theme = 'dark-hc'
	assert frame_color(a, false) == Color{0x1a, 0x1b, 0x1e, 255}
	a.sync_with_os = true
	assert frame_color(a, false) == Color{0xe9, 0xea, 0xee, 255}
	assert frame_color(a, true) == Color{0x26, 0x28, 0x2c, 255}
}

fn test_additional_palettes_keep_native_startup_and_os_preferences_in_sync() {
	ids := ['solarized-light', 'solarized-dark']
	colors := [Color{0xee, 0xe8, 0xd5, 255}, Color{7, 0x36, 0x42, 255}]
	for i in 0 .. ids.len {
		mut a := Appearance{ theme: ids[i].clone() }
		assert frame_color(a, false) == colors[i]
		assert frame_color(a, true) == colors[i]
		a.sync_with_os = true
		a.preferred_light_theme = ids[i].clone()
		a.preferred_dark_theme = ids[i].clone()
		assert frame_color(a, false) == colors[i]
		assert frame_color(a, true) == colors[i]
	}
}

fn test_frame_colours_from_the_ui_parse_as_hex() {
	values := ['#eaeaeb', '#21252b', '#8040bfcc', '#fff']
	colors := [Color{0xea, 0xea, 0xeb, 255}, Color{0x21, 0x25, 0x2b, 255},
		Color{0x80, 0x40, 0xbf, 0xcc}, Color{255, 255, 255, 255}]
	for i in 0 .. values.len {
		assert (hex_color(values[i]) or { panic('color') }) == colors[i]
	}
	assert hex_color(p('hsl(220, 13%, 15%)')) == none
	assert hex_color(p('#xyz')) == none
}

fn test_labels_sort_main_first_then_numerically() {
	assert sorted_labels(['project-10', 'project-2', 'main', 'x']) == s(['main', 'project-2',
		'project-10', 'x'])
}

fn test_next_label_fills_gaps() {
	assert next_label(['main']) == 'project-1'
	assert next_label(['main', 'project-1', 'project-3']) == 'project-2'
}

fn test_cycling_wraps_both_ways() {
	labels := s(['main', 'project-1', 'project-2'])
	assert (cycle_target(labels, p('main'), true) or { '' }) == 'project-1'
	assert (cycle_target(labels, p('project-2'), true) or { '' }) == 'main'
	assert (cycle_target(labels, p('main'), false) or { '' }) == 'project-2'
	assert cycle_target(['main'], p('main'), true) == none
}

fn test_cli_path_skips_flags_and_resolves_relative() {
	cwd := '/work'
	assert (cli_path(['openidea', '--verbose', 'proj'], cwd) or { '' }) == '/work/proj'
	assert (cli_path(['openidea', '/abs/p'], cwd) or { '' }) == '/abs/p'
	assert cli_path(['openidea'], cwd) == none
	assert cli_path(['openidea', '-psn_0_123'], cwd) == none
	assert (cli_path(['openidea', '--line', '120', '--column', '8', 'src/Main.java'], cwd) or { '' }) == '/work/src/Main.java'
	assert (cli_path(['openidea', '--line=3', 'a b/文件.rs'], cwd) or { '' }) == '/work/a b/文件.rs'
}

fn test_cli_launch_keeps_diff_pairs_and_single_file_fallback() {
	cwd := '/work'
	for args in [['openidea', 'diff', 'a.txt', 'b.txt'],
		['openidea', 'diff', '--line', '3', 'a.txt', 'b.txt']] {
		launches := cli_launch(args, cwd) or { panic(err) }
		assert launches.len == 1
		diff := launches[0].diff_files() or { panic('diff') }
		assert diff == DiffFilesLaunch{ left: '/work/a.txt', right: '/work/b.txt' }
		assert launches[0].files.len == 0
	}
	launch := cli_launch(['openidea', 'diff', 'a.txt', '--line=3'], cwd) or { panic(err) }
	assert launch[0].files == ['/work/a.txt']
	assert launch[0].positions == [FilePosition{ path: '/work/a.txt', line: 2 }]
	assert launch[0].diff == none
	assert (cli_launch(['openidea', 'diff'], cwd) or { panic(err) }).len == 0
	assert (cli_path(['openidea', 'proj', 'diff', 'a.txt'], cwd) or { '' }) == '/work/proj'
}

fn test_installed_command_positions_follow_canonical_file_paths() {
	root := temp_dir()
	defer { os.rmdir_all(root) or {} }
	first := os.join_path(root, 'first.cs')
	second := os.join_path(root, 'second.cs')
	os.write_file(first, '') or { panic(err) }
	os.write_file(second, '') or { panic(err) }
	positions := target_positions([
		CliTarget{ path: os.join_path(root, './first.cs'), line: u32(12), column: u32(5) },
		CliTarget{ path: second.clone(), line: u32(3) },
		CliTarget{ path: root.clone(), line: u32(9), column: u32(2) },
		CliTarget{ path: first.clone() },
	])
	assert positions == [FilePosition{ path: first.clone(), line: 11, column: 4 },
		FilePosition{ path: second.clone(), line: 2 }]
	state := new_windows_state()
	state.add_files_at(p('main'), [first.clone()], positions)
	state.add_files_at(p('project-1'), [second.clone()], positions)
	assert take(state, 'main').positions == [positions[0].clone()]
	assert take(state, 'project-1').positions == [positions[1].clone()]
}

fn test_diff_and_file_requests_keep_each_others_pending_data() {
	state := new_windows_state()
	diff := DiffFilesLaunch{ left: '/a.txt', right: '/b.txt' }
	position := FilePosition{ path: '/project/a.cs', line: 8, column: 2 }
	for diff_first in [true, false] {
		state.set_launch(p('main'), path_launch_of('/project', []string{}))
		if diff_first { state.add_diff(p('main'), diff.clone()) }
		state.add_files_at(p('main'), ['/project/a.cs'], [position.clone()])
		if !diff_first { state.add_diff(p('main'), diff.clone()) }
		launch := take(state, 'main')
		assert (launch.project_path() or { '' }) == '/project'
		assert launch.files == ['/project/a.cs']
		assert launch.positions == [position.clone()]
		assert (launch.diff_files() or { panic('diff') }) == diff
		assert launch.diff_before_files == diff_first
		state.complete_launch(p('main'))
	}
	state.add_diff(p('main'), diff.clone())
	state.add_files_at(p('main'), []string{}, []FilePosition{})
	assert !(state.pending(p('main')) or { panic('pending') }).diff_before_files
	state.add_files_at(p('main'), ['/project/a.cs'], []FilePosition{})
	assert (state.pending(p('main')) or { panic('pending') }).diff_before_files
	state.add_diff(p('main'), diff.clone())
	assert !take(state, 'main').diff_before_files
}

fn test_a_launch_carries_the_positions_of_its_files() {
	state := new_windows_state()
	file := os.executable()
	state.add_files_at(p('main'), [file.clone()], [
		FilePosition{ path: file.clone(), line: 11, column: 4 },
		FilePosition{ path: '/not-opened', line: 1 },
	])
	assert take(state, 'main').positions == [FilePosition{ path: file.clone(), line: 11, column: 4 }]
	state.add_files_at(p('main'), [file.clone()], []FilePosition{})
	assert take(state, 'main').positions.len == 0
}

fn test_later_positions_replace_an_unconsumed_cold_launch_position() {
	state := new_windows_state()
	file := os.executable()
	state.set_launch(p('main'), Launch{ files: [file.clone()], positions: [FilePosition{ path: file.clone(), line: 1 }] })
	state.add_files_at(p('main'), [file.clone()], [FilePosition{ path: file.clone(), line: 9, column: 3 }])
	assert take(state, 'main').positions == [FilePosition{ path: file.clone(), line: 9, column: 3 }]
}

fn test_windows_keep_independent_positions_for_the_same_external_file() {
	state := new_windows_state()
	file := '/shared-package/Type.cs'
	first := FilePosition{ path: file, line: 11, column: 4 }
	second := FilePosition{ path: file, line: 33, column: 8 }
	state.set_launch(p('main'), Launch{ project: '/project-a', files: [file], positions: [first.clone()] })
	state.set_launch(p('project-1'), Launch{ project: '/project-b' })
	state.add_files_at(p('project-1'), [file], [second.clone()])
	a := take(state, 'main')
	b := take(state, 'project-1')
	assert a.positions == [first.clone()]
	assert b.positions == [second.clone()]
	assert (a.project_path() or { '' }) == '/project-a'
	assert (b.project_path() or { '' }) == '/project-b'
	state.add_files_at(p('main'), [file], []FilePosition{})
	assert take(state, 'main').positions.len == 0
}

fn test_external_open_has_an_explicit_project_and_validates_paths() {
	root := temp_dir()
	defer { os.rmdir_all(root) or {} }
	project := os.join_path(root, 'Game with spaces')
	os.mkdir_all(os.join_path(project, 'Assets')) or { panic(err) }
	file := os.join_path(project, 'Assets', '角色.cs')
	os.write_file(file, 'class Player {}\n') or { panic(err) }
	launch := cli_launch(['openidea', project.clone(), '--file', 'Assets/角色.cs', '--line=12',
		'--column=5'], root) or { panic(err) }
	assert (launch[0].project_path() or { '' }) == project
	assert launch[0].files == [file.clone()]
	assert launch[0].positions == [FilePosition{ path: file.clone(), line: 11, column: 4 }]
	for args in [['openidea', '--file', project.clone()], ['openidea', '--file', 'missing.cs'],
		['openidea', '--file', '--line', '2']] {
		mut failed := false
		_ = cli_launch(args, root) or {
			failed = true
			[]Launch{}
		}
		assert failed
	}
}

fn test_explicit_project_routes_external_files_to_the_requested_window() {
	windows := [w('main', Holds{ kind: .project, root: '/package-cache' }),
		w('project-1', Holds{ kind: .project, root: '/game' })]
	launch := path_launch_of('/game', ['/package-cache/Package.cs'])
	steps := plan_cli_launch(launch.clone(), windows)
	assert steps.len == 1 && steps[0].kind == .files && steps[0].label == 'project-1'
	assert steps[0].files == launch.files
	new := plan_cli_launch(launch.clone(), []WindowHolds{})
	assert new[0].kind == .new_window && (new[0].project_path() or { '' }) == '/game'
	free := plan_cli_launch(launch.clone(), [w('main', Holds{})])
	assert free[0].kind == .launch && free[0].launch == launch
}

fn test_command_line_folders_open_as_projects_and_files_in_light_edit() {
	directory := path_launch(os.temp_dir())
	assert directory.project != none
	file := os.executable()
	launch := path_launch(file.clone())
	assert launch.project == none && launch.files == [file.clone()]
}

fn test_first_launch_keeps_wsl_files_apart_from_wsl_folders() {
	share := r'\\wsl.localhost\Ubuntu\home\me\app'
	folder := launch_for(share, true)
	remote := folder.remote_launch() or { panic('remote') }
	assert remote.target == RemoteTarget{ kind: .wsl, name: 'Ubuntu' } && remote.path == '/home/me/app'
	file := launch_for(share + '\\main.py', false)
	assert file.remote == none && file.project == none && file.files.len == 1
}

fn test_a_saved_wsl_project_reopens_as_a_remote_launch_without_the_share() {
	for path in [r'\\wsl.localhost\Ubuntu\home\me\app', 'wsl://Ubuntu/home/me/app',
		'//wsl$/Ubuntu/home/me/app', r'\\?\UNC\WSL.LOCALHOST\Ubuntu\home\me\app\'] {
		launch := saved_project_launch(path) or { panic(path) }
		remote := launch.remote_launch() or { panic('remote') }
		assert remote.target.name == 'Ubuntu' && remote.path == '/home/me/app'
		assert launch.project == none
	}
	assert same_saved_project(p(r'\\wsl.localhost\Ubuntu\home\me\app'), p('wsl://Ubuntu/home/me/app/'))
	ssh := saved_project_launch(p('ssh://box/srv/app')) or { panic('ssh') }
	assert (ssh.remote_launch() or { panic('remote') }).target.kind == .ssh
	container := saved_project_launch(p('devcontainer://%2Fwork%2Fapp:devcontainer.json/workspaces/app')) or { panic('container') }
	remote := container.remote_launch() or { panic('remote') }
	assert remote.target.name == '/work/app' && remote.target.config == 'devcontainer.json'
	assert saved_project_launch(p('/no/such/local/project-openidea')) == none
	assert wsl_launch(p('//wsl.localhost/')) == none
	assert saved_remote(p('ssh://%FF/srv')) == none
}

fn test_opening_at_launch_gives_the_first_window_files_or_folder() {
	windows := [w('main', Holds{})]
	files := plan_open([PathEntry{ path: '/a.txt' }, PathEntry{ path: '/b.txt' }], windows)
	assert files.len == 1 && files[0].kind == .launch && files[0].label == 'main'
	assert files[0].launch.files == ['/a.txt', '/b.txt'] && files[0].launch.project == none
	folders := plan_open([PathEntry{ path: '/project', is_dir: true },
		PathEntry{ path: '/other', is_dir: true }], windows)
	assert folders.len == 2 && folders[0].kind == .launch && folders[1].kind == .new_window
	assert (folders[0].launch.project_path() or { '' }) == '/project' && (folders[1].project_path() or { '' }) == '/other'
}

fn test_files_opened_at_launch_join_files_from_the_command_line() {
	initial := Launch{ files: ['/first.txt'] }
	windows := [w('main', pending_holds(initial))]
	steps := plan_open([PathEntry{ path: '/second.txt' }], windows)
	assert steps.len == 1 && steps[0].kind == .files && steps[0].label == 'main'
	state := new_windows_state()
	state.set_launch(p('main'), initial.clone())
	state.add_files_at(p('main'), steps[0].files.clone(), []FilePosition{})
	assert take(state, 'main').files == ['/first.txt', '/second.txt']
}

fn test_files_inside_an_open_project_open_in_its_window_and_the_others_in_light_edit() {
	windows := [w('main', Holds{}), w('project-1', Holds{ kind: .project, root: '/proj' }),
		w('project-2', Holds{ kind: .project, root: '/proj/nested' })]
	paths := [PathEntry{ path: '/proj/a.rs' }, PathEntry{ path: '/proj/nested/b.rs' },
		PathEntry{ path: '/proj2/c.rs' }, PathEntry{ path: '/proj/a.rs' }]
	steps := plan_open(paths, windows)
	assert steps.len == 3
	assert steps[0].label == 'project-1' && steps[0].files == ['/proj/a.rs']
	assert steps[1].label == 'project-2' && steps[1].files == ['/proj/nested/b.rs']
	assert steps[2].kind == .launch && steps[2].label == 'main' && steps[2].launch.files == ['/proj2/c.rs']
}

fn test_files_inside_a_folder_being_opened_open_in_its_project() {
	steps := plan_open([PathEntry{ path: '/p/a.rs' }, PathEntry{ path: '/p/nested/b.rs' },
		PathEntry{ path: '/p', is_dir: true }, PathEntry{ path: '/p/nested', is_dir: true },
		PathEntry{ path: '/loose' }], [w('main', Holds{})])
	assert steps.len == 3
	assert steps[0].kind == .launch && (steps[0].launch.project_path() or { '' }) == '/p' && steps[0].launch.files == ['/p/a.rs']
	assert steps[1].kind == .new_window && (steps[1].project_path() or { '' }) == '/p/nested' && steps[1].files == ['/p/nested/b.rs']
	assert steps[2].kind == .new_window && steps[2].project == none && steps[2].files == ['/loose']
}

fn test_remote_projects_do_not_take_local_files() {
	steps := plan_open([PathEntry{ path: '/local' }], [w('main', Holds{ kind: .other })])
	assert steps.len == 1 && steps[0].kind == .new_window && steps[0].files == ['/local']
}

fn test_wsl_folders_open_as_wsl_projects() {
	share := r'\\wsl.localhost\Ubuntu\home\me\app'
	remote := wsl_launch(share) or { panic('wsl') }
	windows := [w('main', Holds{})]
	steps := plan_open([PathEntry{ path: share, is_dir: true }], windows)
	assert steps[0].kind == .launch && (steps[0].launch.remote_launch() or { panic('remote') }) == remote
	open := holds_of_remote(remote)
	again := plan_open([PathEntry{ path: share, is_dir: true }], [w('main', Holds{}),
		w('project-1', open.clone())])
	assert again.len == 1 && again[0].kind == .focus && again[0].label == 'project-1'
	different := Holds{ kind: .wsl, distro: 'Ubuntu-other', root: remote.path.clone() }
	assert !different.is_wsl_folder(remote)
	lower := Holds{ kind: .wsl, distro: 'ubuntu', root: remote.path.clone() + '/' }
	assert lower.is_wsl_folder(remote)
}

fn test_files_opened_from_a_window_go_to_their_project_window_else_light_edit() {
	welcome := [w('main', Holds{}), w('project-2', Holds{}), w('project-3', Holds{ kind: .other })]
	a, b := plan_open_files(p('main'), ['/x/b.txt'], welcome)
	assert a.len == 0 && b == ['/x/b.txt']
	light := [w('main', Holds{ kind: .light_edit }),
		w('project-1', Holds{ kind: .project, root: '/proj' }),
		w('project-2', Holds{ kind: .light_edit })]
	c, d := plan_open_files(p('main'), ['/proj/src/a.rs', '/x/b.txt'], light)
	assert c.len == 1 && c[0].label == 'project-1' && c[0].files == ['/proj/src/a.rs'] && d == ['/x/b.txt']
	e, f := plan_open_files(p('main'), ['/x/b.txt'], [w('main', Holds{}),
		w('project-2', Holds{ kind: .light_edit })])
	assert e.len == 1 && e[0].label == 'project-2' && f.len == 0
	g, h := plan_open_files(p('project-3'), ['/proj/src/a.rs', '/x/b.txt'], [
		w('project-3', Holds{ kind: .other }),
		w('main', Holds{}),
		w('project-1', Holds{ kind: .project, root: '/proj' }),
	])
	assert g.len == 2 && g[0].label == 'project-1' && g[1].kind == .new_window && h.len == 0
}

fn test_files_opened_while_running_join_the_focused_window_else_a_free_one_else_a_new_one() {
	project := [w('main', Holds{ kind: .project, root: '/proj' }), w('project-1', Holds{}),
		w('project-2', Holds{ kind: .light_edit })]
	first := plan_open([PathEntry{ path: '/x/a.txt' }], project)
	assert first[0].kind == .files && first[0].label == 'main'
	available := [w('main', Holds{ kind: .other }),
		w('project-2', Holds{ kind: .project, root: '/proj' }), w('project-1', Holds{})]
	second := plan_open([PathEntry{ path: '/x/a.txt' }], available)
	assert second[0].kind == .launch && second[0].label == 'project-1'
	third := plan_open([PathEntry{ path: '/x/a.txt' }], [w('main', Holds{ kind: .other })])
	assert third[0].kind == .new_window && third[0].project == none
}

fn test_folders_opened_while_running_focus_their_window_else_open_as_projects() {
	windows := [w('main', Holds{ kind: .light_edit }),
		w('project-1', Holds{ kind: .project, root: '/a' })]
	steps := plan_open([PathEntry{ path: '/a', is_dir: true }, PathEntry{ path: '/b', is_dir: true },
		PathEntry{ path: '/b', is_dir: true }], windows)
	assert steps.len == 2 && steps[0].kind == .focus && steps[0].label == 'project-1' && steps[1].kind == .new_window
	opening := path_launch_of('/a', []string{})
	again := plan_open([PathEntry{ path: '/a', is_dir: true }], [w('project-2', pending_holds(opening))])
	assert again.len == 1 && again[0].kind == .focus && again[0].label == 'project-2'
}

fn test_launches_are_taken_once() {
	state := new_windows_state()
	state.set_launch(p('project-1'), Launch{ project: '/p' })
	assert (take(state, 'project-1').project_path() or { '' }) == '/p'
	assert state.take_launch(p('project-1')) == none
}

fn test_editor_launch_survives_webview_reload_until_window_closes() {
	state := new_windows_state()
	launch := Launch{ editor: EditorLaunch{ input: '{"kind":"agent-session","key":"agent:running-task"}' } }
	state.set_launch(p('editor-main-3'), launch.clone())
	assert take(state, 'editor-main-3') == launch
	assert take(state, 'editor-main-3') == launch
	state.forget(p('editor-main-3'))
	assert state.take_launch(p('editor-main-3')) == none
}

fn test_a_taken_launch_owns_its_window_until_completion() {
	cases := [path_launch_of('/project', ['/project/a.cs']), path_launch_of(none, ['/loose/a.cs']),
		Launch{ diff: DiffFilesLaunch{ left: '/a', right: '/b' } },
		Launch{ remote: RemoteLaunch{ target: RemoteTarget{ kind: .wsl, name: 'Ubuntu' }, path: '/project' } }]
	for i in 0 .. cases.len {
		state := new_windows_state()
		expected := pending_holds(cases[i])
		state.set_launch(p('main'), cases[i].clone())
		assert take(state, 'main') == cases[i]
		assert state.take_launch(p('main')) == none
		pending := state.pending(p('main')) or { panic('pending') }
		assert pending_holds(pending) == expected
		steps := plan_open([PathEntry{ path: '/other-project', is_dir: true }], [w('main', pending_holds(pending))])
		assert steps.len == 1 && steps[0].kind == .new_window
		state.complete_launch(p('main'))
		assert state.pending(p('main')) == none
	}
}

fn test_completing_a_launch_keeps_later_requests_and_forgetting_clears_both() {
	state := new_windows_state()
	state.set_launch(p('main'), path_launch_of('/project', []string{}))
	_ = take(state, 'main')
	state.add_files_at(p('main'), ['/project/late.cs'], []FilePosition{})
	pending := state.pending(p('main')) or { panic('pending') }
	assert pending_holds(pending).root == '/project'
	state.complete_launch(p('main'))
	assert take(state, 'main').files == ['/project/late.cs']
	state.add_files_at(p('main'), ['/project/later.cs'], []FilePosition{})
	state.forget(p('main'))
	assert state.pending(p('main')) == none && state.take_launch(p('main')) == none
}

fn test_auxiliary_windows_map_to_their_parent() {
	assert settings_label(p('project-2')) == 'settings-project-2'
	labels := ['settings-main', 'comparison-project-2-14', 'diff-project-2-3', 'editor-project-2-3',
		'deployment-project-2', 'new-project-project-2', 'new-project-main', 'clone-project-2',
		'connect-main']
	parents := ['main', 'project-2', 'project-2', 'project-2', 'project-2', 'project-2', 'main',
		'project-2', 'main']
	for i in 0 .. labels.len {
		assert (auxiliary(labels[i]) or { panic(labels[i]) }).parent == parents[i]
	}
	for label in ['main', 'project-1', 'comparison-main', 'comparison-main-x', 'settings-',
		'settingsmain'] {
		assert auxiliary(label) == none
	}
	for label in ['comparison-main-3', 'diff-main-3', 'editor-main-3'] {
		assert state_key(label) == label.all_before('-')
	}
	assert state_key(p('project-3')) == 'project-3'
}

fn test_menu_items_chosen_in_settings_run_in_its_project_window() {
	assert menu_destination(p('main'), p('app.about')).kind == .own
	assert menu_destination(p('main'), p('editor.closeTab')).kind == .own
	for label in ['settings-main', 'new-project-main', 'clone-main', 'connect-main'] {
		result := menu_destination(label, p('file.newFile'))
		assert result.kind == .parent && result.label == 'main' && result.raise
	}
	for label in ['settings-main', 'comparison-main-0'] {
		result := menu_destination(label, p('app.quit'))
		assert result.kind == .parent && !result.raise
	}
	assert menu_destination(p('comparison-main-0'), p('editor.closeTab')).kind == .close
	assert menu_destination(p('diff-main-1'), p('vcs.diff.next')).kind == .own
	assert menu_destination(p('deployment-main'), p('app.about')).kind == .own
}

fn test_a_new_window_fits_the_work_area() {
	size, minimum := fit_new_window(Size{1440, 900}, Size{400, 500}, Size{1280, 688})
	assert size == Size{1280, 688} && minimum == Size{400, 500}
	_, clamped := fit_new_window(Size{1440, 900}, Size{400, 800}, Size{1280, 688})
	assert clamped == Size{400, 688}
	big, min_big := fit_new_window(Size{1440, 900}, Size{400, 500}, Size{2560, 1400})
	assert big == Size{1440, 900} && min_big == Size{400, 500}
	unknown, min_unknown := fit_new_window(Size{1440, 900}, Size{400, 500}, Size{})
	assert unknown == big && min_unknown == min_big
}

fn test_settings_bounds_fit_current_work_area() {
	parents := [Bounds{0, 0, 1280, 600}, Bounds{100, 60, 1440, 900}, Bounds{100, 50, 1440, 900},
		Bounds{-1800, 100, 1400, 900}, Bounds{1700, 900, 800, 600}, Bounds{0, 0, 800, 600},
		Bounds{100, 60, 1440, 900}]
	sizes := [Size{980, 720}, Size{980, 720}, Size{2400, 1600}, Size{980, 720}, Size{980, 720},
		Size{980, 720}, Size{350, 177}]
	works := [Bounds{0, 0, 1280, 1040.0 / 1.5}, Bounds{0, 0, 1536, 816}, Bounds{0, 24, 1920, 1016},
		Bounds{-1870, 24, 1870, 1016}, Bounds{0, 0, 1920, 1040}, Bounds{0, 0, 600, 360},
		Bounds{0, 0, 1728, 1080}]
	wanted := [Bounds{150, 0, 980, 1040.0 / 1.5}, Bounds{330, 96, 980, 720}, Bounds{0, 24, 1920, 1016},
		Bounds{-1590, 190, 980, 720}, Bounds{940, 320, 980, 720}, Bounds{0, 0, 600, 360},
		Bounds{370, 160, 900, 700}]
	for i in 0 .. parents.len {
		assert fit_bounds(parents[i], sizes[i], settings_min_size, works[i]) == wanted[i]
	}
}

fn test_macos_auxiliary_windows_bypass_physical_window_state_and_clamp_cocoa_bounds() {
	assert keeps_window_state(p('main'))
	assert keeps_window_state(p('project-2'))
	for label in ['settings', 'comparison', 'diff', 'deployment', 'settings-main',
		'comparison-project-2-0', 'diff-main-9', 'deployment-main', 'new-project-main', 'clone-main',
		'connect-main'] {
		assert !keeps_window_state(label)
	}
	assert resolve_aux_geometry(AuxGeometry{ width: 350, height: 177 }, settings_size, settings_min_size) == AuxGeometry{ width: 900, height: 700 }
	assert resolve_aux_geometry(none, settings_size, settings_min_size) == AuxGeometry{ width: 980, height: 720 }
	assert resolve_aux_geometry(AuxGeometry{ width: 1180, height: 820, maximized: true }, settings_size, settings_min_size) == AuxGeometry{ width: 1180, height: 820, maximized: true }
	assert resolve_aux_geometry(AuxGeometry{ width: math.inf(1), height: 720 }, settings_size, settings_min_size) == AuxGeometry{ width: 980, height: 720 }
	assert cocoa_fit_bounds(Bounds{100, 140, 1440, 900}, Size{980, 720}, settings_min_size, Bounds{0, 50, 1728, 1040}) == Bounds{330, 230, 980, 720}
	assert cocoa_fit_bounds(Bounds{-2200, 200, 1600, 1000}, Size{350, 177}, settings_min_size, Bounds{-2560, 0, 2560, 1415}) == Bounds{-1850, 350, 900, 700}
	assert cocoa_fit_bounds(Bounds{0, 200, 1000, 500}, Size{900, 700}, settings_min_size, Bounds{0, 0, 1728, 1040}) == Bounds{50, 0, 900, 700}
}

fn test_settings_window_is_centred_over_parent() {
	assert centered(100, 50, 1440, 900, 980, 720) == Point{330, 140}
	assert centered(0, 50, 800, 500, 600, 720) == Point{100, 50}
}

fn test_menu_settings_launch_routes_to_parent_and_respects_separate_window_and_pending_launch() {
	ordinary := menu_settings_launch(p('main'), false, true, p('file.settings'), none) or { panic('menu') }
	assert ordinary.parent == 'main' && ordinary.page == none && !ordinary.new_projects
	nested := menu_settings_launch(p('diff-project-2-42'), false, true, p('file.settings'), 'keymap') or { panic('menu') }
	assert nested.parent == 'project-2' && (nested.page or { '' }) == 'keymap'
	global := menu_settings_launch(p('settings-main'), false, true, p('file.newProjectsSettings'), none) or { panic('menu') }
	assert global.parent == 'main' && (global.page or { '' }) == 'languages.java' && global.new_projects
	assert menu_settings_launch(p('main'), false, false, p('file.settings'), none) == none
	assert menu_settings_launch(p('main'), true, true, p('file.settings'), none) == none
	assert menu_settings_launch(p('main'), false, true, p('file.openProject'), none) == none
}

fn test_parallel_close_coordination_tracks_ready_prompt_and_abort() {
	state := new_windows_state()
	state.close_requested(p('main'))
	state.close_requested(p('project-1'))
	assert state.is_closing(p('main'))
	assert state.has_other_pending_closes(p('main'))
	assert state.try_acquire_prompt(p('main')) or { panic(err) }
	assert !(state.try_acquire_prompt(p('project-1')) or { panic(err) })
	assert state.has_prompt_holder()
	assert state.mark_ready(p('main'))
	assert !state.has_prompt_holder()
	assert state.try_acquire_prompt(p('project-1')) or { panic(err) }
	first := state.close_changes()
	second := state.close_changes()
	state.abort_all_closing('project-1')
	assert <-first
	assert <-second
	assert !state.has_prompt_holder()
	assert state.take_aborted(p('main'))
	assert !state.is_closing(p('main'))
	assert !state.take_aborted(p('project-1'))
	state.close_requested(p('main'))
	assert state.claim_hide(['main', 'project-1']) == ['main', 'project-1']
	assert state.claim_hide(['main', 'project-1']).len == 0
	state.abort_batch(['main'])
	assert !state.mark_ready(p('main'))
}

fn test_native_missing_adapter_reports_failure_and_preserves_state() {
	app := new_app([WindowConfig{}], p(''), Services{})
	mut failed := false
	_ = create_main_window(app) or {
		assert err.msg().contains('native ui2')
		failed = true
		WindowSnapshot{}
	}
	assert failed
	state := app.windows_state()
	state.set_launch(p('main'), Launch{ project: '/retained' })
	saved := state.pending(p('main')) or { panic('pending') }
	state.set_launch(p('main'), Launch{ project: '/replacement' })
	assert (saved.project_path() or { '' }) == '/retained'
}

fn test_state_final_owner_notifies_waiters_and_retains_independent_launch_snapshots() {
	mut state := new_windows_state()
	mut other := state.clone()
	weak := state.cell.downgrade()
	assert state.cell.strong_count() == 2
	label := 'main'
	state.set_launch(label, Launch{ files: ['/source'.clone()], positions: [FilePosition{ path: '/source'.clone(), line: 4 }] })
	snapshot := state.pending(label) or { panic('snapshot') }
	receiver := state.close_changes()
	state.drop()
	assert other.cell.strong_count() == 1
	assert snapshot.files == ['/source']
	other.forget(label)
	assert snapshot.positions[0].line == 4
	other.drop()
	assert weak.upgrade() == none
	_ := <-receiver or { false }
	assert snapshot.files == ['/source']
}

struct TestNativeContext implements Drop {
mut:
	owner arc.Arc[int]
}

fn (_ &TestNativeContext) name() string { return 'test native host' }

fn (mut ctx TestNativeContext) drop() { ctx.owner.drop() }

fn context_windows(context &NativeContext) []WindowSnapshot {
	if context is TestNativeContext {
		assert *context.owner.get() == 17
	}
	return []WindowSnapshot{}
}

fn test_app_final_owner_releases_window_state_and_callback_owners() {
	owner := arc.new(17)
	mut app := new_app([WindowConfig{}], p(''), Services{ context: TestNativeContext{ owner: owner.clone() }, windows: context_windows })
	weak_app := app.cell.downgrade()
	weak_state := app.cell.get().state.cell.downgrade()
	assert project_window_labels(app).len == 0
	assert owner.strong_count() == 2
	app.drop()
	assert weak_app.upgrade() == none
	assert weak_state.upgrade() == none
	assert owner.strong_count() == 1
}

fn test_auxiliary_geometry_persistence_keeps_last_restored_size() {
	root := temp_dir()
	defer { os.rmdir_all(root) or {} }
	app := new_app_for([WindowConfig{}], root.clone(), Services{}, .macos)
	first := aux_geometry_for(app, app.cell.get().state, .settings, settings_size, settings_min_size)
	assert first == AuxGeometry{ width: 980, height: 720 }
	normal := WindowSnapshot{ label: 'settings-main', outer: Bounds{100, 100, 1180, 820}, inner: Size{1180, 820}, monitor: Monitor{ work: Bounds{0, 0, 1728, 1040} } }
	record_auxiliary_geometry(app, normal, .settings, settings_size, settings_min_size, true)
	maximized := WindowSnapshot{ label: 'settings-main', outer: Bounds{0, 0, 1728, 1040}, inner: Size{1728, 1040}, monitor: Monitor{ work: Bounds{0, 0, 1728, 1040} } }
	record_auxiliary_geometry(app, maximized, .settings, settings_size, settings_min_size, true)
	flush_auxiliary_geometry(app)
	reopened := new_app_for([WindowConfig{}], root.clone(), Services{}, .macos)
	result := aux_geometry_for(reopened, reopened.cell.get().state, .settings, settings_size, settings_min_size)
	assert result == AuxGeometry{ width: 1180, height: 820, maximized: true }
}

fn test_file_urls_decode_percent_escapes_once() {
	$if windows {
		urls := ['file:///C:/workspace/a%252Fb.v', 'file:///C:/workspace/a%20b.v',
			'file:///C:/workspace/100%25.v', 'https://example.com/file.v']
		assert opened_paths(urls) == ['C:\\workspace\\a%2Fb.v', 'C:\\workspace\\a b.v',
			'C:\\workspace\\100%.v']
	} $else {
		urls := ['file:///workspace/a%252Fb.v', 'file:///workspace/a%20b.v',
			'file:///workspace/100%25.v', 'https://example.com/file.v']
		assert opened_paths(urls) == ['/workspace/a%2Fb.v', '/workspace/a b.v', '/workspace/100%.v']
	}
	assert (url_file_path(p('file:///workspace/a%252Fb.v'), .linux) or { panic('file URL') }) == '/workspace/a%2Fb.v'
	assert (url_file_path(p('file:////workspace/a.v'), .linux) or { panic('double path slash') }) == '//workspace/a.v'
	assert (url_file_path(p('file:/%2F%2Fworkspace/a.v'), .linux) or { panic('encoded path slash') }) == '///workspace/a.v'
	assert (url_file_path(p('file://LOCALHOST/workspace/a.v'), .linux) or { panic('localhost') }) == '/workspace/a.v'
	assert url_file_path(p('file://server/share/a.v'), .linux) == none
	assert (url_file_path(p('file://SERVER/share/a%252Fb.v'), .windows) or { panic('UNC host') }) == '\\\\server\\share\\a%2Fb.v'
	assert (url_file_path(p('file:///C:/workspace/a%20b.v'), .windows) or { panic('drive') }) == 'C:\\workspace\\a b.v'
	assert (url_file_path(p('file://localhost/C%3a/workspace/a.v'), .windows) or { panic('encoded colon') }) == 'C:\\workspace\\a.v'
	assert (url_file_path(p('file:///C:/'), .windows) or { panic('drive root') }) == 'C:\\'
	assert url_file_path(p('file:///workspace/a.v'), .windows) == none
	assert url_file_path(p('file:///C:/invalid%FF.v'), .windows) == none
}
