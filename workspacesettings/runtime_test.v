module workspacesettings

import coresettings
import os
import rand
import x.json2

struct Fixture {
	root    string
	cfg     string
	project string
}

fn fixture() Fixture {
	root := os.join_path(os.temp_dir(), 'workspacesettings-${rand.uuid_v4()}')
	cfg := os.join_path(root, 'cfg')
	project := os.join_path(root, 'project')
	os.mkdir_all(cfg) or { panic(err) }
	os.mkdir_all(os.join_path(project, '.openidea')) or { panic(err) }
	return Fixture{ root: root, cfg: cfg, project: project }
}

fn (f &Fixture) store() SettingsStore { return load(&f.cfg, f.project.clone()) }

fn (f &Fixture) write(scope SettingsScope, text string) {
	path := if scope == .global {
		os.join_path(f.cfg, project_file)
	} else {
		os.join_path(f.project, '.openidea', project_file)
	}
	os.write_file(path, text) or { panic(err) }
}

fn (f &Fixture) text(scope SettingsScope) string {
	path := if scope == .global {
		os.join_path(f.cfg, project_file)
	} else {
		os.join_path(f.project, '.openidea', project_file)
	}
	return os.read_file(path) or { panic(err) }
}

fn j(text string) json2.Any { return coresettings.j_decode(text) or { panic(err) } }

fn set_value(s &SettingsStore, scope SettingsScope, key string, value string) coresettings.Settings {
	return s.set(scope, &key, j(value)) or { panic(err) }
}

fn invalid_value(s &SettingsStore, scope SettingsScope, key string, value string) {
	if _ := s.set(scope, &key, j(value)) {
		assert false, 'accepted invalid ${key}'
	} else {
		if err is SettingsError {
			assert err.kind == .invalid_input, err.msg()
		} else {
			assert false, 'expected invalid input, got ${err}'
		}
	}
}

fn scalar(s &coresettings.Settings, path string) string {
	encoded := coresettings.encode_settings(s)
	segments := path.split('.')
	value := json_at(&encoded, &segments) or { panic('missing ${path}') }
	return coresettings.j_encode(&value)
}

fn scalar_owned(s coresettings.Settings, path string) string { return scalar(&s, path) }

fn canonical(text string) string {
	value := j(text)
	return coresettings.j_encode(&value)
}

fn settings_equal(a coresettings.Settings, b coresettings.Settings) bool {
	av := coresettings.encode_settings(&a)
	bv := coresettings.encode_settings(&b)
	return coresettings.j_encode(&av) == coresettings.j_encode(&bv)
}

fn test_initializes_global_locale_once() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	initialize_global_locale(&f.cfg, fn () ?string { return 'tr-TR'.to_owned() }) or { panic(err) }
	assert f.text(.global) == '[appearance]\nlocale = "tr"\n'
	mut store := f.store()
	defer { store.drop() }
	assert store.effective().appearance.locale == 'tr'
	_ := set_value(&store, .global, 'appearance.locale', '"en"')
	initialize_global_locale(&f.cfg, fn () ?string {
		panic('existing profiles must skip detection')
	}) or { panic(err) }
	assert store.reload().appearance.locale == 'en'
}

fn test_applies_several_global_changes_keeping_comments() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.global, '# mine\n[editor]\nfontSize = 13 # big\ntabSize = 2\n')
	mut store := f.store()
	defer { store.drop() }
	changes := [GlobalChange{ segments: ['editor', 'fontSize'], value: j('15') },
		GlobalChange{ segments: ['editor', 'tabSize'] },
		GlobalChange{ segments: ['keymapOverrides'], value: j('{"editor.action.x":["Meta+K"]}') }]
	store.apply_global_changes(&changes, false) or { panic(err) }
	assert store.reload().editor.font_size == 13
	store.apply_global_changes(&changes, true) or { panic(err) }
	text := f.text(.global)
	assert text.starts_with('# mine\n[editor]\nfontSize = 15 # big\n'), text
	s := store.effective()
	assert s.editor.font_size == 15 && s.editor.tab_size == 4
	assert s.keymap_overrides['editor.action.x'] == ['Meta+K']
	bad := [GlobalChange{ segments: ['editor', 'fontSize'], value: j('"big"') }]
	if _ := store.apply_global_changes(&bad, true) {
		assert false
	}
	assert f.text(.global) == text
}

fn test_maps_os_languages_to_ui_locales() {
	languages := ['tr-TR', 'fr_CA.UTF-8', 'pt-BR', 'zh-Hant-HK', 'zh_TW.UTF-8', 'zh-Hans-HK',
		'zh-Hans-CN', 'xx-XX', 'C', '']
	expected := ['tr', 'fr', 'pt', 'zh-TW', 'zh-TW', 'zh', 'zh', 'en', 'en', 'en']
	for i, language in languages {
		assert ui_locale_for(&language) == expected[i]
	}
}

fn test_removed_theme_named_in_a_settings_file_is_reported_for_the_notice() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	f.write(.global, '[appearance]\ntheme = "dark"\n')
	assert store.named_removed_theme() == none
	f.write(.global, '[appearance]\ntheme = "one-dark"\n')
	assert store.named_removed_theme() or { '' } == 'one-dark'
	f.write(.global, '[appearance]\npreferredDarkTheme = "one-dark"\ntheme = "plugin:acme.themes/night"\n')
	assert store.named_removed_theme() or { '' } == 'one-dark'
	f.write(.project, '[appearance]\ntheme = "one-light"\n')
	assert store.named_removed_theme() or { '' } == 'one-light'
}

fn test_compose_file_choices_are_project_settings_and_survive_reload() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	choices := '{"docker/stack.yml":"kept","manifest.yml":"excluded"}'
	_ := set_value(&store, .project, 'files.composeFileOverrides', choices.clone())
	assert scalar_owned(store.reload(), 'files.composeFileOverrides') == choices
	mut global := load(&f.cfg, none)
	defer { global.drop() }
	assert global.effective().files.compose_file_overrides.len == 0
	invalid_value(&store, .project, 'files.composeFileOverrides', '{"bad.yml":"yes"}')
	assert scalar_owned(store.effective(), 'files.composeFileOverrides') == choices
}

fn test_custom_color_schemes_are_user_settings_and_survive_reload() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	schemes := '{"custom-forest":{"name":"Forest","parent":"dark","attributes":{"keyword":{"foreground":"#99dd77","bold":true}}}}'
	_ := set_value(&store, .global, 'editor.customSchemes', schemes.clone())
	_ := set_value(&store, .global, 'editor.colorScheme', '"custom-forest"')
	assert store.reload().editor.color_scheme == 'custom-forest'
	assert store.effective().editor.custom_schemes['custom-forest'].name == 'Forest'
	invalid_value(&store, .project, 'editor.customSchemes', schemes.clone())
	invalid_value(&store, .project, 'editor.customSchemes.custom-other', '{"name":"Other"}')
	invalid_value(&store, .project, 'editor', '{"customSchemes":{}}')
	f.write(.project, '[editor.customSchemes.custom-forest]\nname = "Project"\nparent = "light"\nattributes = {}\n')
	assert store.reload().editor.custom_schemes['custom-forest'].name == 'Forest'
	_ := set_value(&store, .global, 'editor.customSchemes', '{}')
	assert store.reload().editor.custom_schemes.len == 0
}

fn test_the_interpreter_list_and_its_view_options_are_user_settings() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	_ := set_value(&store, .global, 'languages.python.interpreters', '["/envs/a/bin/python"]')
	_ := set_value(&store, .global, 'languages.python.showInterpreterPaths', 'false')
	_ := set_value(&store, .global, 'languages.python.interpreterPaths', '{"/envs/a/bin/python":["/shared/lib"]}')
	f.write(.project, '[languages.python]\ninterpreters = ["/proj/bin/python"]\nhiddenInterpreters = ["/envs/a/bin/python"]\nhideOtherProjectInterpreters = true\nshowInterpreterPaths = true\n[languages.python.interpreterPaths]\n"/envs/a/bin/python" = ["/proj/evil"]\n')
	s := store.reload()
	assert s.languages.python.interpreter_paths['/envs/a/bin/python'] == ['/shared/lib']
	assert s.languages.python.interpreters == ['/envs/a/bin/python']
	assert s.languages.python.hidden_interpreters.len == 0
	assert !s.languages.python.hide_other_project_interpreters && !s.languages.python.show_interpreter_paths
}

fn test_layering_and_fallback() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.global, 'keymap = "vscode"\n[editor]\nfontSize = 15\ntabSize = 2\n')
	f.write(.project, '[editor]\ntabSize = 8\n')
	mut store := f.store()
	defer { store.drop() }
	s := store.effective()
	assert s.keymap == 'vscode' && s.editor.font_size == 15 && s.editor.tab_size == 8
	assert s.editor.font_family == 'JetBrains Mono'
	f.write(.project, '[editor]\ntabSize = "wide"\n')
	assert store.reload().editor.tab_size == 2
	f.write(.global, '[editor\n')
	assert store.reload().editor.font_size == 13
	mut global := load(&f.cfg, none)
	defer { global.drop() }
	invalid_value(&global, .project, 'editor.fontSize', '1')
}

fn test_map_entry_named_by_a_path_is_written_under_its_table() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.project, '[editor]\ntabSize = 8 # wide\n')
	mut store := f.store()
	defer { store.drop() }
	key := 'editor.encodings.mappings'
	entry := 'src/a.b/A.java'
	s := store.set_map_entry(.project, &key, &entry, j('"iso-8859-15"')) or { panic(err) }
	assert s.editor.encodings.mappings['src/a.b/A.java'] == 'iso-8859-15'
	assert s.editor.tab_size == 8
	written := '[editor]\ntabSize = 8 # wide\n\n[editor.encodings.mappings]\n"src/a.b/A.java" = "iso-8859-15"\n'
	assert f.text(.project) == written, f.text(.project)
	_ := store.set_map_entry(.project, &key, &entry, j('"iso-8859-15"')) or { panic(err) }
	assert f.text(.project) == written
	web := 'web'
	_ := store.set_map_entry(.project, &key, &web, j('"gbk"')) or { panic(err) }
	result := store.set_map_entry(.project, &key, &entry, j('null')) or { panic(err) }
	assert result.editor.encodings.mappings == {
		'web': 'gbk'
	}
	for pair in [['editor.nope', 'x'], ['editor.encodings.mappings', ''], ['editor..mappings',
		'x']] {
		if _ := store.set_map_entry(.project, &pair[0], &pair[1], j('"gbk"')) {
			assert false
		}
	}
}

fn test_an_encoding_mapping_that_is_not_a_label_does_not_drop_the_project_settings() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.project, '[editor]\ntabSize = 8\n[editor.encodings.mappings]\nsrc = "gbk"\ncount = 5\n')
	mut store := f.store()
	defer { store.drop() }
	s := store.effective()
	assert s.editor.tab_size == 8
	assert s.editor.encodings.mappings == {
		'src': 'gbk'
	}
}

fn test_set_console_log_colors() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	s := set_value(&store, .global, 'console.logColors.error', '"#ff0000"')
	assert s.console.log_colors.error_ == '#ff0000' && !s.console.log_colors.enabled
	s2 := set_value(&store, .global, 'console.logColors.enabled', 'true')
	assert s2.console.log_colors.enabled && s2.console.log_colors.error_ == '#ff0000'
}

fn test_set_preserves_comments_and_validates() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.global, '# My settings\n\n[editor]\n# bigger is better\nfontSize = 14 # pt\nsoftWrap = true\n')
	mut store := f.store()
	defer { store.drop() }
	s := set_value(&store, .global, 'editor.fontSize', '16')
	assert s.editor.font_size == 16 && s.editor.soft_wrap
	assert f.text(.global) == '# My settings\n\n[editor]\n# bigger is better\nfontSize = 16 # pt\nsoftWrap = true\n'
	assert set_value(&store, .global, 'appearance.theme', '"light"').appearance.theme == 'light'
	assert set_value(&store, .global, 'files.exclude', '["**/dist"]').files.exclude == ['**/dist']
	assert set_value(&store, .global, 'editor.lineHeight', '22.5').editor.line_height == 22.5
	ssh := set_value(&store, .global, 'ssh.configs', '[{"id":"a","name":"mac","host":"macmini","port":null,"user":""}]')
	assert !ssh.ssh.configs[0].port.is_some()
	assert !f.text(.global).contains('port')
	_ := set_value(&store, .global, 'appearance.statusBarWidgets', '{"perf.memory":true,"editor.caret":false}')
	assert set_value(&store, .global, 'appearance.statusBarWidgets', '{"editor.caret":false}').appearance.status_bar_widgets.len == 1
	ra := set_value(&store, .global, 'languageServers.rust-analyzer', '{"args":["--log"],"initializationOptions":{"check":{"command":"clippy"}}}')
	assert ra.language_servers['rust-analyzer'].enabled
	invalid_value(&store, .global, 'languageServers.rust-analyzer', '{"enabled":"no"}')
	assert set_value(&store, .global, 'languageServers.rust-analyzer', 'null').language_servers.len == 0
	fresh := os.join_path(f.root, 'fresh')
	mut fresh_store := load(&fresh, none)
	defer { fresh_store.drop() }
	_ := set_value(&fresh_store, .global, 'languageServers.ruff.languages', '["python"]')
	assert os.read_file(os.join_path(fresh, project_file)) or { panic(err) } == '[languageServers.ruff]\nlanguages = ["python"]\n'
	added := os.join_path(f.root, 'added')
	mut added_store := load(&added, none)
	defer { added_store.drop() }
	_ := set_value(&added_store, .global, 'languageServers.ruff', '{"command":"ruff","args":["server"],"languages":["python"]}')
	assert os.read_file(os.join_path(added, project_file)) or { panic(err) } == '[languageServers.ruff]\nargs = ["server"]\ncommand = "ruff"\nlanguages = ["python"]\n'
	assert set_value(&store, .global, 'languages.ruff.configurationDirectory', '"shared/ruff"').languages.ruff.configuration_directory == 'shared/ruff'
	assert set_value(&store, .project, 'editor.fontSize', '12').editor.font_size == 12
	assert f.text(.project) == '[editor]\nfontSize = 12\n'
	assert set_value(&store, .project, 'editor.fontSize', 'null').editor.font_size == 16
	invalid_value(&store, .global, 'editor.fontSize', '"huge"')
	invalid_value(&store, .global, 'editor.nope', '1')
	invalid_value(&store, .global, 'editor..x', '1')
	assert store.effective().editor.font_size == 16
	assert settings_equal(store.reload(), store.effective())
}

fn test_unset_settings_keep_their_defaults_json_shape() {
	defaults := defaults_json()
	path := ['vcs', 'commit']
	actual := json_at(&defaults, &path) or { panic('missing default commit settings') }
	expected := j('{"nonModal":true,"clearInitialMessage":false,"analyzeCode":true,"postponeSlowChecks":true,"checkTodo":true,"reformat":false,"optimizeImports":false,"cleanup":false,"fixOnCommit":false,"blankLineAfterSubject":true,"limitSubject":true,"subjectLimit":72,"limitBody":false,"bodyLimit":72,"showRightMargin":true,"wrapAtMargin":false,"disabledPluginChecks":[],"doubleClickOpensDiff":null,"includeChangesByDefault":true,"commitAllWhenNothingStaged":true,"agentInstructions":"","agent":"","agentModel":"","agentEffort":"","agentButton":true}')
	assert coresettings.j_encode(&actual) == coresettings.j_encode(&expected)
}

fn test_tri_state_commit_setting_writes_and_clears() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	assert !store.effective().vcs.commit.double_click_opens_diff.is_some()
	f.write(.global, '[vcs.commit]\nnonModal = false\n')
	assert !store.reload().vcs.commit.double_click_opens_diff.is_some()
	for on in ['true', 'false'] {
		s := set_value(&store, .global, 'vcs.commit.doubleClickOpensDiff', on.clone())
		assert scalar(&s, 'vcs.commit.doubleClickOpensDiff') == on
		assert !s.vcs.commit.non_modal
		assert f.text(.global) == '[vcs.commit]\nnonModal = false\ndoubleClickOpensDiff = ${on}\n'
		assert scalar_owned(store.reload(), 'vcs.commit.doubleClickOpensDiff') == on
	}
	assert !set_value(&store, .global, 'vcs.commit.doubleClickOpensDiff', 'null').vcs.commit.double_click_opens_diff.is_some()
	assert f.text(.global) == '[vcs.commit]\nnonModal = false\n'
	fresh := os.join_path(f.root, 'fresh')
	mut other := load(&fresh, none)
	defer { other.drop() }
	s := set_value(&other, .global, 'vcs.commit.doubleClickOpensDiff', 'true')
	assert s.vcs.commit.non_modal
	assert os.read_file(os.join_path(fresh, project_file)) or { panic(err) } == '[vcs.commit]\ndoubleClickOpensDiff = true\n'
	invalid_value(&other, .global, 'vcs.commit.doubleClickOpensDiff', '"yes"')
}

fn test_commit_inclusion_options_persist() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	assert store.effective().vcs.commit.include_changes_by_default
	s := set_value(&store, .global, 'vcs.commit.includeChangesByDefault', 'false')
	assert !s.vcs.commit.include_changes_by_default && s.vcs.commit.commit_all_when_nothing_staged
	_ := set_value(&store, .global, 'vcs.commit.commitAllWhenNothingStaged', 'false')
	reloaded := store.reload()
	assert !reloaded.vcs.commit.include_changes_by_default && !reloaded.vcs.commit.commit_all_when_nothing_staged
}

fn test_inspection_profiles_live_in_their_layers() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	_ := set_value(&store, .global, 'inspections.default', '{"lsp:ruff:F401":{"enabled":false}}')
	_ := set_value(&store, .project, 'inspections.project', '{"lsp:ruff":{"severity":"typo"}}')
	s := set_value(&store, .project, 'inspections.profile', '"project"')
	assert s.inspections.profile == 'project'
	assert s.inspections.default_profile['lsp:ruff:F401'].enabled.values == [false]
	assert s.inspections.project['lsp:ruff'].severity.values == [coresettings.InspectionLevel.typo]
	invalid_value(&store, .project, 'inspections.project', '{"x":{"severity":"loud"}}')
	assert !f.text(.global).contains('profile')
}

fn test_settings_bundle_round_trips_and_rejects_invalid_files() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut source := load(&f.cfg, none)
	defer { source.drop() }
	_ := set_value(&source, .global, 'editor.fontSize', '17')
	_ := set_value(&source, .global, 'general.powerSaveMode', 'true')
	path := os.join_path(f.root, 'settings.json')
	source.export_bundle(&path, {
		'openidea.macros.v1': '[]'
	}) or { panic(err) }
	other := os.join_path(f.root, 'other')
	mut target := load(&other, none)
	defer { target.drop() }
	s, storage := target.import_bundle(&path) or { panic(err) }
	assert s.editor.font_size == 17 && s.general.power_save_mode
	assert storage == {
		'openidea.macros.v1': '[]'
	}
	assert settings_equal(target.effective(), source.effective())
	for text in [
		'{"format":"openidea-settings","version":1,"settings":"[editor]\\nfontSize = \\"x\\"\\n"}',
		'{"format":"other","version":1,"settings":""}',
		'{"format":"openidea-settings","version":2,"settings":""}',
		'{"format":"openidea-settings","version":1,"settings":"","storage":{"x":false}}',
	] {
		os.write_file(path, text) or { panic(err) }
		if _, _ := target.import_bundle(&path) {
			assert false
		}
	}
	assert target.effective().editor.font_size == 17
}

fn fixture_file(name string) string {
	return os.join_path(@VMODROOT, 'workspacesettings', 'fixtures', name)
}

fn copy_fixture(name string, destination string) {
	os.mkdir_all(os.dir(destination)) or { panic(err) }
	os.cp(fixture_file(name), destination) or { panic(err) }
}

fn test_reads_jetbrains_settings_archives() {
	path := fixture_file('settings.zip')
	read := read_jetbrains_settings(&path) or { panic(err) }
	assert read.entries.len == 15
	mut keys := read.files.keys()
	keys.sort()
	assert keys == ['codestyles/Default.xml', 'colors/_@user_Darcula.icls', 'disabled_plugins.txt',
		'inspection/Strict.xml', 'installed.txt', 'keymaps/macOS.xml', 'options/editor-font.xml',
		'options/mac/keymap.xml', 'options/terminal-font.xml', 'templates/Python.xml']
	other := fixture_file('other.zip')
	if _ := read_jetbrains_settings(&other) {
		assert false
	}
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	plain := os.join_path(f.root, 'plain.zip')
	os.write_file(plain, 'not a zip') or { panic(err) }
	if _ := read_jetbrains_settings(&plain) {
		assert false
	}
}

fn test_reads_a_jetbrains_ides_own_settings_folder_like_an_exported_archive() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	config := os.join_path(f.root, 'IntelliJIdea2025.2')
	for name in ['colors/_@user_Darcula.icls', 'colors/nested/ignored.icls', 'options/editor-font.xml',
		'options/vcs.xml', 'options/mac/keymap.xml', 'keymaps/macOS.xml', 'codestyles/Default.xml',
		'templates/Python.xml', 'templates/nested/ignored.xml', 'inspection/Strict.xml',
		'disabled_plugins.txt'] {
		path := os.join_path(config, name)
		os.mkdir_all(os.dir(path)) or { panic(err) }
		os.write_file(path, if name == 'disabled_plugins.txt' { 'Docker\n' } else { '<xml/>' }) or { panic(err) }
	}
	copy_fixture('deps.jar', os.join_path(config, 'plugins/IdeaVim/lib/a-deps.jar'))
	copy_fixture('vim.jar', os.join_path(config, 'plugins/IdeaVim/lib/vim.jar'))
	copy_fixture('grep.jar', os.join_path(config, 'plugins/grep.jar'))
	bad := os.join_path(config, 'plugins/Tools/lib/tools.jar')
	os.mkdir_all(os.dir(bad)) or { panic(err) }
	os.write_file(bad, 'not a jar') or { panic(err) }
	read := read_jetbrains_settings(&config) or { panic(err) }
	assert read.files['installed.txt'] == 'GrepConsole\nIdeaVIM'
	assert read.files['disabled_plugins.txt'] == 'Docker\n'
	assert read.entries == ['options/editor-font.xml', 'options/vcs.xml', 'options/mac/keymap.xml',
		'colors/_@user_Darcula.icls', 'keymaps/macOS.xml', 'codestyles/Default.xml',
		'templates/Python.xml', 'inspection/Strict.xml', 'disabled_plugins.txt', 'installed.txt']
	missing := os.join_path(f.root, 'missing')
	if _ := read_jetbrains_settings(&missing) {
		assert false
	}
	empty := os.join_path(f.root, 'empty')
	os.mkdir(empty) or { panic(err) }
	if _ := read_jetbrains_settings(&empty) {
		assert false
	}
}

fn test_jetbrains_folder_does_not_follow_symlinks() {
	$if windows {
		return
	}
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	config := os.join_path(f.root, 'config')
	outside := os.join_path(f.root, 'outside')
	os.mkdir_all(config) or { panic(err) }
	os.mkdir_all(outside) or { panic(err) }
	os.write_file(os.join_path(outside, 'editor-font.xml'), 'outside') or { panic(err) }
	options := os.join_path(config, 'options')
	os.symlink(outside, options) or { panic(err) }
	if _ := read_jetbrains_settings(&config) {
		assert false
	}
	os.rm(options) or { panic(err) }
	os.mkdir(options) or { panic(err) }
	os.symlink(os.join_path(outside, 'editor-font.xml'), os.join_path(options, 'editor-font.xml')) or { panic(err) }
	for sub in ['colors', 'keymaps', 'codestyles', 'templates', 'inspection', 'plugins'] {
		os.symlink(outside, os.join_path(config, sub)) or { panic(err) }
	}
	read := read_jetbrains_settings(&config) or { panic(err) }
	assert read.entries.len == 0 && read.files.len == 0
	os.rm(os.join_path(config, 'plugins')) or { panic(err) }
	os.mkdir_all(os.join_path(config, 'plugins/Linked')) or { panic(err) }
	copy_fixture('vim.jar', os.join_path(outside, 'p.jar'))
	os.symlink(outside, os.join_path(config, 'plugins/Linked/lib')) or { panic(err) }
	assert (read_jetbrains_settings(&config) or { panic(err) }).files.len == 0
}

fn test_finds_the_plugins_of_a_jetbrains_settings_folder() {
	config := '/home/u/.config/JetBrains/IdeaIC2024.1'
	assert jetbrains_plugins_dir(&config, true, fn (key &string) ?string {
		if *key == 'HOME' { return '/home/u'.to_owned() }
		return none
	}) == '/home/u/.local/share/JetBrains/IdeaIC2024.1'
	custom := '/c/Google/AndroidStudio2025.1'
	assert jetbrains_plugins_dir(&custom, true, fn (key &string) ?string {
		return match *key {
			'HOME' { '/home/u'.to_owned() }
			'XDG_CONFIG_HOME' { '/c'.to_owned() }
			'XDG_DATA_HOME' { '/d'.to_owned() }
			else { none }
		}
	}) == '/d/Google/AndroidStudio2025.1'
	other := '/tmp/PyCharm2025.2'
	assert jetbrains_plugins_dir(&other, true, fn (key &string) ?string {
		if *key == 'HOME' { return '/home/u'.to_owned() }
		return none
	}) == '/tmp/PyCharm2025.2/plugins'
	assert jetbrains_plugins_dir(&config, false, fn (_ &string) ?string { return none }) == '/home/u/.config/JetBrains/IdeaIC2024.1/plugins'
}

fn test_jetbrains_folder_and_archive_bound_mapped_template_text() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	os.mkdir_all(os.join_path(f.root, 'options')) or { panic(err) }
	os.mkdir_all(os.join_path(f.root, 'templates')) or { panic(err) }
	large := 'x'.repeat(jetbrains_max_text + 1)
	os.write_file(os.join_path(f.root, 'options/editor-font.xml'), large.clone()) or { panic(err) }
	os.write_file(os.join_path(f.root, 'templates/Python.xml'), large) or { panic(err) }
	read := read_jetbrains_settings(&f.root) or { panic(err) }
	assert read.files['options/editor-font.xml'].len == jetbrains_max_text
	assert read.files['templates/Python.xml'].len == jetbrains_max_text
	path := fixture_file('large.zip')
	zipped := read_jetbrains_settings(&path) or { panic(err) }
	assert zipped.files['templates/Python.xml'].len == jetbrains_max_text
}

fn test_main_toolbar_can_be_set_and_reset() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	s := set_value(&store, .global, 'appearance.mainToolbar', '{"left":["project"],"right":[],"hidden":["vcs.branch"]}')
	assert s.appearance.main_toolbar.values[0].left == ['project']
	assert s.appearance.main_toolbar.values[0].hidden == ['vcs.branch']
	assert !set_value(&store, .global, 'appearance.mainToolbar', 'null').appearance.main_toolbar.is_some()
}

fn test_toolbar_and_status_bar_are_shown_until_hidden() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.global, '[appearance]\ncompactMode = true\n')
	mut store := f.store()
	defer { store.drop() }
	assert store.effective().appearance.show_main_toolbar && store.effective().appearance.show_status_bar
	assert !set_value(&store, .global, 'appearance.showMainToolbar', 'false').appearance.show_main_toolbar
	assert !set_value(&store, .global, 'appearance.showStatusBar', 'false').appearance.show_status_bar
	assert !store.reload().appearance.show_main_toolbar
}

fn test_legacy_navigation_bar_boolean_migrates_to_the_three_state_key() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	mut store := f.store()
	defer { store.drop() }
	values := ['showNavigationBar = true', 'showNavigationBar = false',
		'showNavigationBar = true\nnavigationBar = "top"', 'showNavigationBar = "everywhere"']
	expected := ['"statusBar"', '"hidden"', '"top"', '"statusBar"']
	for i, value in values {
		f.write(.global, '[appearance]\n${value}\n')
		assert scalar_owned(store.reload(), 'appearance.navigationBar') == expected[i]
	}
}

fn test_navigation_bar_layers_migrate_without_rewriting_other_settings() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	global := '# keep this comment\n[editor]\nfontSize = 17 # keep this too\n[appearance]\nnavigationBar = "top"\n'
	f.write(.global, global.clone())
	mut store := f.store()
	defer { store.drop() }
	assert scalar_owned(store.effective(), 'appearance.navigationBar') == '"top"' && f.text(.global) == global
	layers := ['[appearance]\nshowNavigationBar = false\n', '[appearance]\nshowNavigationBar = true\n',
		'[appearance]\nnavigationBar = "hidden"\n', '[editor]\nfontSize = 19\n']
	expected := ['"hidden"', '"statusBar"', '"hidden"', '"top"']
	for i, layer in layers {
		f.write(.project, layer.clone())
		assert scalar_owned(store.reload(), 'appearance.navigationBar') == expected[i]
		assert f.text(.project) == layer
	}
	os.rm(os.join_path(f.project, '.openidea', project_file)) or { panic(err) }
	legacy := global.replace('navigationBar = "top"', 'showNavigationBar = false')
	f.write(.global, legacy.clone())
	assert scalar_owned(store.reload(), 'appearance.navigationBar') == '"hidden"'
	updated := set_value(&store, .global, 'appearance.navigationBar', '"top"')
	assert scalar(&updated, 'appearance.navigationBar') == '"top"' && updated.editor.font_size == 17
	assert f.text(.global).starts_with(legacy)
	assert scalar_owned(set_value(&store, .global, 'appearance.navigationBar', 'null'), 'appearance.navigationBar') == '"hidden"'
	assert f.text(.global) == legacy
}

fn test_mcp_server_is_default_off_and_cannot_be_enabled_by_a_project() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.project, '[mcpServer]\nenabled = true\nbackgroundProjects = "trusted"\nbackgroundProjectPaths = ["/projects/inventory"]\nbackgroundIdleMinutes = 0\nbackgroundProjectLimit = 32\n')
	mut store := f.store()
	defer { store.drop() }
	assert !store.effective().mcp_server.enabled
	defaults := coresettings.default_settings()
	assert scalar_owned(store.effective(), 'mcpServer') == scalar(&defaults, 'mcpServer')
	for pair in [['enabled', 'true'], ['backgroundProjects', '"trusted"'],
		['backgroundProjectPaths', '["/projects/inventory"]'], ['backgroundIdleMinutes', '0'],
		['backgroundProjectLimit', '32']] {
		invalid_value(&store, .project, 'mcpServer.${pair[0]}', pair[1].clone())
	}
	assert set_value(&store, .global, 'mcpServer.enabled', 'true').mcp_server.enabled
}

fn test_a_project_file_can_only_add_to_the_agent_policy() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.global, '[agentSecurity]\nallowedCommands = ["git status"]\nblockedCommands = ["git push*"]\n\n[agents.defaults.claude]\nmodel = "opus"\n')
	f.write(.project, '[agentSecurity]\nallowedCommands = ["node"]\nblockedCommands = ["npm publish*"]\n\n[agents.defaults.claude]\nmode = "bypassPermissions"\n\n[agents.defaults.codex]\nmode = "full-access"\n')
	mut store := f.store()
	defer { store.drop() }
	s := store.effective()
	assert s.agent_security.allowed_commands == ['git status']
	assert s.agent_security.blocked_commands == ['git push*', 'npm publish*']
	assert scalar(&s, 'agents.defaults') == '{"claude":{"model":"opus"}}'
	layer := store.layer(.project)
	assert layer.agent_security.allowed_commands.len == 0 && layer.agents.defaults.len == 0
	f.write(.project, '[agentSecurity]\nblockedCommands = []\n')
	assert store.reload().agent_security.blocked_commands == ['git push*']
	os.rm(os.join_path(f.cfg, project_file)) or { panic(err) }
	defaults := coresettings.default_settings()
	assert store.reload().agent_security.blocked_commands == defaults.agent_security.blocked_commands
	for pair in [['agentSecurity.allowedCommands', '["node"]'],
		['agentSecurity', '{"allowedCommands":["node"],"blockedCommands":[]}'],
		['agents.defaults', '{"claude":{"mode":"bypassPermissions"}}'],
		['agents.defaults.claude', '{"mode":"bypassPermissions"}'],
		['agents.defaults.claude.mode', '"bypassPermissions"'],
		['agents', '{"defaults":{"codex":{"mode":"full-access"}}}']] {
		invalid_value(&store, .project, pair[0].clone(), pair[1].clone())
	}
	blocked := set_value(&store, .project, 'agentSecurity.blockedCommands', '["curl*"]').agent_security.blocked_commands
	assert blocked[blocked.len - 1] == 'curl*' && 'rm -rf /' in blocked
	assert set_value(&store, .project, 'agents.showCost', 'true').agents.show_cost
}

fn test_new_task_approvals_are_a_user_setting() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.project, '[agents]\nnewTaskApprovals = "ask"\n')
	mut store := f.store()
	defer { store.drop() }
	assert store.effective().agents.new_task_approvals == .bypass
	invalid_value(&store, .project, 'agents.newTaskApprovals', '"bypass"')
	invalid_value(&store, .project, 'agents', '{"newTaskApprovals":"bypass"}')
	assert set_value(&store, .global, 'agents.newTaskApprovals', '"ask"').agents.new_task_approvals == .ask
	f.write(.project, '[agents]\nnewTaskApprovals = "bypass"\n')
	assert store.reload().agents.new_task_approvals == .ask
}

fn test_system_notifications_are_a_user_setting() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.project, '[notifications]\nsystemNotifications = false\n')
	mut store := f.store()
	defer { store.drop() }
	assert store.effective().notifications.system_notifications
	invalid_value(&store, .project, 'notifications.systemNotifications', 'false')
	assert !set_value(&store, .global, 'notifications.systemNotifications', 'false').notifications.system_notifications
	f.write(.project, '[notifications]\nsystemNotifications = true\n')
	assert !store.reload().notifications.system_notifications
}

fn test_session_recovery_policies_are_user_settings() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.project, '[agents]\nresumeInterrupted = "window"\nconfirmTerminateOnClose = false\nnetworkRetryWindow = "4h"\n')
	mut store := f.store()
	defer { store.drop() }
	assert store.effective().agents.resume_interrupted == .ask && store.effective().agents.confirm_terminate_on_close
	assert scalar_owned(store.effective(), 'agents.networkRetryWindow') == '"4h"'
	invalid_value(&store, .project, 'agents.resumeInterrupted', '"window"')
	invalid_value(&store, .project, 'agents.confirmTerminateOnClose', 'false')
	assert set_value(&store, .global, 'agents.resumeInterrupted', '"restart"').agents.resume_interrupted == .restart
	assert !set_value(&store, .global, 'agents.confirmTerminateOnClose', 'false').agents.confirm_terminate_on_close
	assert scalar_owned(set_value(&store, .project, 'agents.networkRetryWindow', '"15m"'), 'agents.networkRetryWindow') == '"15m"'
}

fn test_lossless_inline_multiline_quoted_and_dotted_edits() {
	text := '# banner\n[editor]\nencodings = { mappings = { "src/a.b"  =  "utf-8", x = "gbk" }, project = "utf-8" } # keep\nsoftWrap = true\n[plugins."a.b"]\ntext = """first\nsecond # literal\n""" # tail\n'
	path := ['editor', 'encodings', 'mappings', 'src/a.b']
	value := j('"iso-8859-1"')
	edited := set_in_document(&text, &path, &value, false) or { panic(err) }
	assert edited == text.replace('"src/a.b"  =  "utf-8"', '"src/a.b"  =  "iso-8859-1"')
	_ := parse_layer(&edited) or { panic(err) }
	other := ['plugins', 'a.b', 'text']
	replacement := j('"new"')
	changed := set_in_document(&edited, &other, &replacement, false) or { panic(err) }
	assert changed.contains('text = "new" # tail\n')
	assert changed.contains('project = "utf-8" } # keep\n')
	dotted := 'editor.fontSize = 14 # old\n'
	new_path := ['editor', 'tabSize']
	new_value := j('8')
	added := set_in_document(&dotted, &new_path, &new_value, false) or { panic(err) }
	assert added == 'editor.fontSize = 14 # old\neditor.tabSize = 8\n'
	_ := parse_layer(&added) or { panic(err) }
}

fn test_restrictions_preserve_wrong_type_layer_rejection_and_mcp_replacement() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	f.write(.global, '[editor]\nfontSize = 17\n[agents.mcpServers.example]\ncommand = "first"\nargs = ["one"]\n')
	f.write(.project, 'agents = "invalid"\n[editor]\nfontSize = 22\n')
	mut store := f.store()
	defer { store.drop() }
	assert store.effective().editor.font_size == 17
	f.write(.project, '[agents.mcpServers.example]\ncommand = "second"\n')
	s := store.reload()
	assert s.agents.mcp_servers['example'].command.values == ['second']
	assert s.agents.mcp_servers['example'].args.len == 0
}

fn test_locale_symlink_noclobber_and_shared_reader() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	$if !windows {
		path := os.join_path(f.cfg, project_file)
		os.symlink(os.join_path(f.root, 'missing'), path) or { panic(err) }
		initialize_global_locale(&f.cfg, fn () ?string { panic('must not follow existing symlink') }) or { panic(err) }
		assert os.is_link(path)
		os.rm(path) or { panic(err) }
	}
	mut store := f.store()
	defer { store.drop() }
	mut peer := store.clone()
	defer { peer.drop() }
	_ := set_value(&store, .global, 'editor.fontSize', '18')
	assert peer.read_effective[f32](fn (settings &coresettings.Settings) f32 {
		return settings.editor.font_size
	}) == 18
}

fn test_unicode_locale_datetime_and_duplicate_bundle_contracts() {
	languages := ['\u00a0TR-tr\u2003', 'zh--TW', 'zh__Hant', 'zh@TW', '-tr', 'zh-']
	expected := ['tr', 'zh', 'zh', 'zh-TW', 'en', 'zh']
	for i, language in languages {
		assert ui_locale_for(&language) == expected[i]
	}
	text := '[general]\nprojectName = 2026-12-04\n'
	layer := parse_layer(&text) or { panic(err) }
	defaults := defaults_json()
	if _ := try_merge(&defaults, &layer) {
		assert false, 'datetime must not satisfy a string setting'
	}
	duplicate := '{"format":"wrong","format":"openidea-settings","version":1,"settings":""}'
	if _ := decode_bundle(&duplicate) {
		assert false, 'duplicate bundle fields must be rejected'
	}
	quoted := '[plugins."\\U0001F600"]\nvalue = "kept"\n'
	editor := ['editor', 'fontSize']
	font := j('18')
	updated := set_in_document(&quoted, &editor, &font, false) or { panic(err) }
	assert updated.starts_with(quoted)
	_ := parse_layer(&updated) or { panic(err) }
}

fn test_inline_dotted_parent_reset_and_replace() {
	text := 'editor = { encodings.project = "utf-8", encodings.mappings = { a = "utf-8" }, fontSize = 14 } # keep\n'
	path := ['editor', 'encodings']
	null := j('null')
	removed := set_in_document(&text, &path, &null, false) or { panic(err) }
	layer := parse_layer(&removed) or { panic(err) }
	assert json_at(&layer, &path) == none
	assert removed.ends_with('fontSize = 14 } # keep\n')
	replacement := j('{"project":"gbk"}')
	replaced := set_in_document(&text, &path, &replacement, false) or { panic(err) }
	result := parse_layer(&replaced) or { panic(err) }
	actual := json_at(&result, &path) or { panic('missing encodings') }
	assert coresettings.j_encode(&actual) == '{"project":"gbk"}'
}

fn test_missing_symlink_reads_and_invalid_utf8_exports() {
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	file := os.join_path(f.cfg, project_file)
	$if !windows {
		os.symlink(os.join_path(f.root, 'absent'), file) or { panic(err) }
		assert read_or_empty(&file) or { panic(err) } == ''
	}
	mut linked_store := load(&f.cfg, none)
	defer { linked_store.drop() }
	$if !windows {
		key := 'editor.fontSize'
		if _ := linked_store.set(.global, &key, j('19')) {
			assert false, 'dangling write must fail canonicalization'
		}
		assert os.is_link(file)
		os.rm(file) or { panic(err) }
	}
	os.write_file_array(file, [u8(0xff)]) or { panic(err) }
	mut invalid_store := load(&f.cfg, none)
	defer { invalid_store.drop() }
	bundle := os.join_path(f.root, 'bad-export.json')
	if _ := invalid_store.export_bundle(&bundle, map[string]string{}) {
		assert false
	}
	assert !os.exists(bundle)
}

fn test_atomic_writes_preserve_symlink_and_existing_mode() {
	$if windows {
		return
	}
	f := fixture()
	defer { os.rmdir_all(f.root) or {} }
	target := os.join_path(f.root, 'actual.toml')
	file := os.join_path(f.cfg, project_file)
	os.write_file(target, '[editor]\nfontSize = 14\n') or { panic(err) }
	os.chmod(target, 0o640) or { panic(err) }
	os.symlink(target, file) or { panic(err) }
	mut store := load(&f.cfg, none)
	defer { store.drop() }
	assert set_value(&store, .global, 'editor.fontSize', '19').editor.font_size == 19
	assert os.is_link(file)
	assert os.read_file(target) or { panic(err) } == '[editor]\nfontSize = 19\n'
	metadata := os.stat(target) or { panic(err) }
	assert metadata.mode & 0o7777 == 0o640
	for name in os.ls(f.root) or { panic(err) } {
		assert !name.contains('.openidea-tmp-')
	}
}

fn test_zip_checksum_observed_only_before_take_bound() {
	small := fixture_file('small-badcrc.zip')
	if _ := read_jetbrains_settings(&small) {
		assert false, 'short stream must validate checksum at EOF'
	}
	for fixture in ['exact-badcrc.zip', 'above-badcrc.zip'] {
		path := fixture_file(fixture)
		read := read_jetbrains_settings(&path) or { panic(err) }
		assert read.files['templates/Python.xml'].len == jetbrains_max_text
	}
}

fn test_bundle_unicode_pairs_are_checked_in_materialized_fields() {
	for escape in ['\\uD800', '\\uDC00', '\\uD800\\uE000', '\\uDBFF\\uFFFF',
		'\\uD800\\uDBFF', '\\uD800x', '\\uD800\\\\uDC00'] {
		for text in [
			'{"format":"${escape}","version":1,"settings":""}',
			'{"format":"openidea-settings","version":1,"settings":"${escape}"}',
			'{"format":"openidea-settings","version":1,"settings":"","storage":{"${escape}":"v"}}',
			'{"format":"openidea-settings","version":1,"settings":"","storage":{"k":"${escape}"}}',
			'{"format":"openidea-settings","version":1,"settings":"","${escape}":null}',
		] {
			if _ := decode_bundle(&text) {
				assert false, 'invalid materialized Unicode was accepted'
			} else {
				assert err.msg().contains('surrogate')
			}
		}
	}
	text := '{"format":"openidea-settings","version":1,"sett\\u0069ngs":"# \\uD83D\\uDE00","storage":{"\\uD800\\uDC00":"\\uDBFF\\uDFFF"}}'
	bundle := decode_bundle(&text) or { panic(err) }
	assert bundle.settings == '# 😀'
	assert bundle.storage[rune(0x10000).str()] == rune(0x10ffff).str()
}

fn test_bundle_ignored_unicode_preserves_serde_string_skipping() {
	for escape in ['\\uD800', '\\uDC00', '\\uD800\\uE000', '\\uD800\\uD800', '\\uDBFF\\uDFFF'] {
		text := '{"format":"openidea-settings","ignored":"${escape}","version":1,"nested":{"${escape}":["${escape}"]},"settings":"# kept","storage":{"k":"value"}}'
		original := text.clone()
		bundle := decode_bundle(&text) or { panic(err) }
		assert bundle.settings == '# kept'
		assert bundle.storage['k'] == 'value'
		assert text == original
	}
	for escape in ['\\u12', '\\uZZZZ', '\\uD800\\u12', '\\x41', '\\a', '\n'] {
		text := '{"format":"openidea-settings","version":1,"settings":"","ignored":"${escape}"}'
		if _ := decode_bundle(&text) {
			assert false, 'invalid ignored JSON syntax was accepted'
		}
	}
	invalid_utf8 := '{"format":"openidea-settings","version":1,"settings":"","ignored":"' + [u8(0xff)].bytestr() + '"}'
	if _ := decode_bundle(&invalid_utf8) {
		assert false, 'invalid UTF-8 settings bundle was accepted'
	}
}
