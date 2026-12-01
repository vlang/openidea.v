// vtest vflags: -ownership -no-skip-unused
module coresettings

fn settings_fixture(source string) Settings {
	return settings_from_json(source) or { panic(err) }
}

fn settings_round_trip(settings &Settings) Settings {
	encoded := settings.to_json()
	restored := settings_from_json(encoded) or { panic(err) }
	assert restored == *settings
	return restored
}

fn test_ruff_safe_fixes_on_save_default_off_and_round_trip() {
	old := settings_fixture('{"languages":{"ruff":{"runOnSave":true}}}')
	assert old.languages.ruff.run_on_save
	assert !old.languages.ruff.fix_on_save
	on := settings_fixture('{"languages":{"ruff":{"fixOnSave":true}}}')
	assert on.languages.ruff.fix_on_save
	assert on.to_json().contains('"fixOnSave":true')
	settings_round_trip(&on)
}

fn test_python_interpreter_may_name_a_run_target() {
	for text in ['target:web', ' target: web '] {
		settings := PythonSettings{ interpreter: text.clone() }
		assert settings.run_target() or { panic('missing target') } == 'web'
	}
	for text in ['', 'target:', '/usr/bin/python3', '.venv/bin/python', 'targets/python'] {
		settings := PythonSettings{ interpreter: text.clone() }
		assert settings.run_target() == none
	}
}

fn test_removed_one_themes_read_as_islands_themes() {
	settings := settings_fixture('{"appearance":{"theme":"one-dark","preferredLightTheme":"one-light","preferredDarkTheme":"one-dark"}}')
	assert settings.appearance.theme == 'dark'
	assert settings.appearance.preferred_light_theme == 'light'
	assert settings.appearance.preferred_dark_theme == 'dark'
	kept := settings_fixture('{"appearance":{"theme":"solarized-dark"}}')
	assert kept.appearance.theme == 'solarized-dark'
}

fn test_smooth_scrolling_defaults_on_and_round_trips() {
	old := settings_fixture('{"appearance":{"zoom":110}}')
	assert old.appearance.smooth_scrolling
	off := settings_fixture('{"appearance":{"smoothScrolling":false}}')
	assert !off.appearance.smooth_scrolling
	assert off.to_json().contains('"smoothScrolling":false')
	settings_round_trip(&off)
}

fn test_database_output_destination_defaults_and_round_trips() {
	old := settings_fixture('{"database":{"inEditorResults":true}}')
	assert old.database.output_destination == .database_output
	assert old.database.in_editor_results
	services := settings_fixture('{"database":{"outputDestination":"services"}}')
	assert services.database.output_destination == .services
	assert services.to_json().contains('"outputDestination":"services"')
	settings_round_trip(&services)
}

fn test_window_close_settings_default_off_and_round_trip() {
	for source in ['{}', '{"general":{"confirmExit":false}}'] {
		old := settings_fixture(source.clone())
		assert !old.general.close_without_welcome
		assert !old.general.close_tabs_with_window
	}
	for close_window in [false, true] {
		for close_tabs in [false, true] {
			mut settings := default_settings()
			settings.general.close_without_welcome = close_window
			settings.general.close_tabs_with_window = close_tabs
			assert settings.to_json().contains('"closeWithoutWelcome":${close_window}')
			assert settings.to_json().contains('"closeTabsWithWindow":${close_tabs}')
			settings_round_trip(&settings)
		}
	}
}

fn test_markdown_preview_layout_defaults_and_round_trips() {
	old := settings_fixture('{"languages":{"markdown":{"previewFontSize":16}}}')
	assert old.languages.markdown.preview_layout == .side_by_side
	assert old.languages.markdown.preview_font_size.values == [u32(16)]
	stacked := settings_fixture('{"languages":{"markdown":{"previewLayout":"stacked"}}}')
	assert stacked.languages.markdown.preview_layout == .stacked
	assert stacked.to_json().contains('"previewLayout":"stacked"')
	settings_round_trip(&stacked)
}

fn test_cmake_profile_argument_arrays_round_trip() {
	mut settings := default_settings()
	assert !settings.cmake.profiles.is_some()
	assert default_c_make_profile().cmake_args.len == 0
	assert default_c_make_profile().build_args.len == 0
	profile := CMakeProfile{
		cmake_args: ['-DMESSAGE=two words', '-DQUOTE="hello"', '']
		build_args: [
			'-j',
			'8',
			'--',
			"LABEL=it's a build",
		]
	}
	settings.cmake.profiles = some_array_c_make_profile([profile.clone()])
	restored := settings_round_trip(&settings)
	assert restored.cmake.profiles.values[0][0].cmake_args == profile.cmake_args
	assert restored.cmake.profiles.values[0][0].build_args == profile.build_args
}

fn test_file_icon_theme_options_default_empty_and_round_trip() {
	old := settings_fixture('{"appearance":{"fileIconTheme":"p/t"}}')
	assert old.appearance.file_icon_theme_options.len == 0
	settings := settings_fixture('{"appearance":{"fileIconThemeOptions":{"p/t":{"groups":{"tests":true},"choices":{"arrows":"plusminus"},"hideFiles":true,"hideFolders":false,"hollowFolders":true,"hideUiIcons":true,"hidePsiIcons":false,"monochrome":"#546e7a","saturation":5,"opacity":80,"iconSize":20,"rowHeight":30,"accent":"#009688"}}}}')
	options := settings.appearance.file_icon_theme_options['p/t'].clone()
	assert options.hide_files && options.hollow_folders && !options.hide_folders
	assert options.hide_ui_icons && !options.hide_psi_icons
	assert options.groups['tests']
	assert options.choices['arrows'] == 'plusminus'
	assert options.saturation.values == [u8(5)]
	assert options.opacity.values == [u8(80)]
	assert options.icon_size.values == [u8(20)]
	assert options.row_height.values == [u8(30)]
	assert options.monochrome.values == ['#546e7a']
	assert options.accent.values == ['#009688']
	settings_round_trip(&settings)
	plain := default_file_icon_theme_options().to_json()
	assert plain.contains('"hideFiles":false') && plain.contains('"hideUiIcons":false') && plain.contains('"hidePsiIcons":false')
	assert plain.contains('"monochrome":null') && plain.contains('"groups":{}')
}

fn test_ui_font_fallback_defaults_empty_and_round_trips() {
	old := settings_fixture('{"appearance":{"useCustomFont":true}}')
	assert old.appearance.ui_font_fallback.len == 0
	for family in ['', 'Songti SC', 'Maple Mono NF CN'] {
		mut settings := default_settings()
		settings.appearance.ui_font_fallback = family.clone()
		restored := settings_round_trip(&settings)
		assert restored.appearance.ui_font_fallback == family
	}
}

fn test_rainbow_bracket_options_default_and_round_trip() {
	old := settings_fixture('{"editor":{"rainbowBrackets":true}}')
	assert old.editor.rainbow_brackets
	assert old.editor.rainbow_bracket_kinds == default_rainbow_bracket_kinds()
	assert old.editor.rainbow_bracket_colors == 3
	defaults := default_editor_settings()
	assert !defaults.rainbow_brackets
	assert defaults.rainbow_bracket_kinds.round && defaults.rainbow_bracket_kinds.square && defaults.rainbow_bracket_kinds.curly && !defaults.rainbow_bracket_kinds.angle
	mut settings := default_settings()
	settings.editor.rainbow_bracket_kinds = RainbowBracketKinds{ round: false, square: true, curly: true, angle: true }
	settings.editor.rainbow_bracket_colors = 5
	restored := settings_round_trip(&settings)
	assert restored.editor.rainbow_bracket_kinds.angle
	assert restored.editor.rainbow_bracket_colors == 5
}

fn test_only_monospaced_fonts_defaults_on_and_round_trips() {
	old := settings_fixture('{"editor":{"ligatures":true}}')
	assert old.editor.only_monospaced_fonts
	mut settings := default_settings()
	settings.editor.only_monospaced_fonts = false
	assert settings.to_json().contains('"onlyMonospacedFonts":false')
	settings_round_trip(&settings)
}

fn test_docstring_format_defaults_and_round_trips() {
	old := settings_fixture('{"editor":{"semanticHighlighting":true}}')
	assert old.editor.docstring_format == 'rest'
	assert default_editor_settings().docstring_format == 'rest'
	for format in ['plain', 'rest', 'epytext', 'google', 'numpy'] {
		mut settings := default_settings()
		settings.editor.docstring_format = format.clone()
		restored := settings_round_trip(&settings)
		assert restored.editor.docstring_format == format
	}
}

fn test_tool_window_badges_default_on_and_round_trip() {
	old := settings_fixture('{"appearance":{"showToolWindowNames":true}}')
	assert old.appearance.show_tool_window_badges
	assert default_appearance_settings().show_tool_window_badges
	for enabled in [false, true] {
		mut settings := default_settings()
		settings.appearance.show_tool_window_badges = enabled
		restored := settings_round_trip(&settings)
		assert restored.appearance.show_tool_window_badges == enabled
	}
}

fn test_toggle_tool_windows_on_shortcut_defaults_off_and_round_trips() {
	old := settings_fixture('{"appearance":{"showToolWindowNames":true}}')
	assert !old.appearance.toggle_tool_windows_on_shortcut
	assert !default_appearance_settings().toggle_tool_windows_on_shortcut
	for enabled in [false, true] {
		mut settings := default_settings()
		settings.appearance.toggle_tool_windows_on_shortcut = enabled
		restored := settings_round_trip(&settings)
		assert restored.appearance.toggle_tool_windows_on_shortcut == enabled
	}
}

fn test_double_click_opens_diff_is_unset_by_default_and_round_trips() {
	old := settings_fixture('{"vcs":{"commit":{"nonModal":true}}}')
	assert !old.vcs.commit.double_click_opens_diff.is_some()
	assert default_commit_settings().to_json().contains('"doubleClickOpensDiff":null')
	for enabled in [true, false] {
		mut settings := default_settings()
		settings.vcs.commit.double_click_opens_diff = some_bool(enabled)
		restored := settings_round_trip(&settings)
		assert restored.vcs.commit.double_click_opens_diff.values == [enabled]
	}
	cleared := settings_fixture('{"vcs":{"commit":{"doubleClickOpensDiff":null}}}')
	assert !cleared.vcs.commit.double_click_opens_diff.is_some()
}

fn test_agent_meters_default_and_round_trip() {
	old := settings_fixture('{"agents":{"showCost":true,"foldTurns":true}}')
	assert old.agents.show_cost
	assert old.agents.show_context_usage && old.agents.show_work_time && old.agents.show_usage_limits
	assert !old.agents.fit_window_width
	assert !default_agent_settings().show_cost && !default_agent_settings().fit_window_width
	mut settings := default_settings()
	settings.agents.show_usage_limits = false
	settings.agents.fit_window_width = true
	assert settings.to_json().contains('"showUsageLimits":false') && settings.to_json().contains('"fitWindowWidth":true')
	settings_round_trip(&settings)
}

fn test_hand_edited_agent_values_it_does_not_know_keep_the_rest() {
	settings := settings_fixture('{"editor":{"fontSize":17},"agents":{"thinking":"open","sendWith":"modEnter","defaults":{"claude":{"model":"opus","effort":3},"codex":"x"}}}')
	assert settings.editor.font_size == 17
	assert settings.agents.thinking == .auto
	assert settings.agents.send_with == .mod_enter
	assert settings.agents.defaults == {
		'claude': {
			'model': 'opus'
		}
	}
}

fn test_main_menu_style_defaults_and_round_trips() {
	old := settings_fixture('{"appearance":{"compactMode":true}}')
	assert old.appearance.main_menu_style == 'hamburger' && old.appearance.main_menu_alt
	merged := settings_fixture('{"appearance":{"mainMenuStyle":"merged"}}')
	assert merged.appearance.main_menu_style == 'merged'
	assert merged.to_json().contains('"mainMenuStyle":"merged"')
	off := settings_fixture('{"appearance":{"mainMenuAlt":false}}')
	assert !off.appearance.main_menu_alt
	assert off.to_json().contains('"mainMenuAlt":false')
}

fn test_settings_open_in_a_separate_window_unless_turned_off() {
	old := settings_fixture('{"appearance":{"compactMode":true}}')
	assert old.appearance.settings_in_separate_window
	off := settings_fixture('{"appearance":{"settingsInSeparateWindow":false}}')
	assert !off.appearance.settings_in_separate_window
	assert off.to_json().contains('"settingsInSeparateWindow":false')
}

fn test_editor_font_weights_default_to_regular_and_bold() {
	defaults := default_editor_settings()
	assert defaults.font_weight == 400 && defaults.bold_font_weight == 700
	settings := settings_fixture('{"editor":{"fontWeight":300,"boldFontWeight":600}}')
	assert settings.editor.font_weight == 300 && settings.editor.bold_font_weight == 600
	assert settings.editor.font_size == 13
}

fn test_keymap_overrides_are_camel_case_and_default_empty() {
	settings := settings_fixture('{"keymapOverrides":{"file.save":["Meta+S","Ctrl+S"],"vcs.commit":[]}}')
	assert settings.keymap_overrides['file.save'] == ['Meta+S', 'Ctrl+S']
	assert settings.keymap_overrides['vcs.commit'].len == 0
	assert settings.keymap == default_keymap()
	assert default_settings().to_json().contains('"keymapOverrides":{}')
}

fn test_custom_keymaps_round_trip() {
	settings := settings_fixture('{"keymap":"custom.mine","customKeymaps":{"custom.mine":{"name":"Mine","parent":"vscode-macos","overrides":{"file.save":[]}}}}')
	keymap := settings.custom_keymaps['custom.mine'].clone()
	assert keymap.name == 'Mine' && keymap.parent == 'vscode-macos'
	assert keymap.overrides['file.save'].len == 0
	assert default_settings().to_json().contains('"customKeymaps":{}')
	settings_round_trip(&settings)
}

fn test_exclude_files_patterns_join_the_file_excludes() {
	settings := settings_fixture('{"files":{"exclude":[],"ignoredNames":[]},"projectStructure":{"excludeFiles":" *.log ; tmp*;;"}}')
	assert settings.project_structure.exclude_file_patterns() == ['*.log', 'tmp*']
	assert settings.file_excludes() == ['*.log', 'tmp*']
	assert default_file_settings().file_types.len == 0
}

fn test_project_structure_modules_libraries_facets_and_artifacts_round_trip() {
	old := settings_fixture('{"projectStructure":{"sourceRoots":["src"]}}')
	assert old.project_structure.compiler_output.len == 0 && old.project_structure.modules.len == 0
	assert old.project_structure.libraries.len == 0 && old.project_structure.facets.len == 0 && old.project_structure.artifacts.len == 0
	assert old.languages.java.language_level.len == 0
	mut settings := default_settings()
	settings.languages.java.language_level = '21'
	settings.project_structure.compiler_output = 'out/production'
	settings.project_structure.modules['backend'] = ModuleStructureSettings{ jdk: '/opt/jdk-21', language_level: '21', compiler_output: 'backend/target/classes', test_compiler_output: 'backend/target/test-classes', dependencies: [ModuleDependency{ kind: 'library', target: 'custom-lib', scope: .compile, exported: true }] }
	settings.project_structure.libraries = [ProjectLibrary{ name: 'custom-lib', classes: ['lib/custom.jar'], sources: ['lib/custom-sources.jar'], scope: .compile }]
	settings.project_structure.facets = [FacetConfig{ kind: 'web', module_name: 'backend', descriptor: 'src/main/webapp/WEB-INF/web.xml', web_root: 'src/main/webapp' }]
	settings.project_structure.artifacts = [ArtifactConfig{ name: 'backend:war exploded', kind: .war_exploded, module_name: 'backend', output_directory: 'out/artifacts/backend_war_exploded', include_libraries: ['custom-lib'] }]
	assert settings.to_json().contains('"kind":"warExploded"')
	settings_round_trip(&settings)
}

fn test_background_projects_default_to_off_with_no_paths_30_idle_minutes_and_a_limit_of_8() {
	for source in ['{}', '{"mcpServer":{"enabled":true}}'] {
		settings := settings_fixture(source.clone())
		assert settings.mcp_server.background_projects == .off
		assert settings.mcp_server.background_project_paths.len == 0
		assert settings.mcp_server.background_idle_minutes == 30 && settings.mcp_server.background_project_limit == 8
	}
}

fn test_a_bad_background_mode_or_path_list_reads_as_its_default_and_keeps_the_rest() {
	bad_mode := settings_fixture('{"appearance":{"theme":"solarized-dark"},"mcpServer":{"enabled":true,"port":7000,"backgroundProjects":"bogus","backgroundProjectPaths":["/projects/inventory"],"backgroundIdleMinutes":10,"backgroundProjectLimit":3}}')
	assert bad_mode.mcp_server.background_projects == .off
	assert bad_mode.mcp_server.background_project_paths == ['/projects/inventory']
	assert bad_mode.mcp_server.enabled && bad_mode.mcp_server.port == 7000
	assert bad_mode.mcp_server.background_idle_minutes == 10 && bad_mode.mcp_server.background_project_limit == 3
	assert bad_mode.appearance.theme == 'solarized-dark'
	bad_paths := settings_fixture('{"appearance":{"theme":"solarized-dark"},"mcpServer":{"enabled":true,"port":7000,"backgroundProjects":"listed","backgroundProjectPaths":5,"backgroundIdleMinutes":10,"backgroundProjectLimit":3}}')
	assert bad_paths.mcp_server.background_projects == .listed && bad_paths.mcp_server.background_project_paths.len == 0
	assert bad_paths.mcp_server.enabled && bad_paths.mcp_server.port == 7000
	assert bad_paths.mcp_server.background_idle_minutes == 10 && bad_paths.mcp_server.background_project_limit == 3
	assert bad_paths.appearance.theme == 'solarized-dark'
}

fn test_background_project_settings_round_trip() {
	for mode in [McpBackgroundProjects.off, .trusted, .listed] {
		mut settings := default_settings()
		settings.mcp_server.background_projects = mode
		settings.mcp_server.background_project_paths = ['/projects/inventory', '/projects/billing']
		settings.mcp_server.background_idle_minutes = 0
		settings.mcp_server.background_project_limit = 32
		assert settings.to_json().contains('"backgroundProjects":"')
		settings_round_trip(&settings)
	}
}

fn test_maven_runner_jre_defaults_and_round_trips() {
	mut settings := maven_settings_from_json('{"home":"/opt/maven"}') or { panic(err) }
	assert settings.runner_jre.len == 0 && !settings.delegate_build && settings.run_tests_using == .ide
	assert default_maven_settings().runner_jre.len == 0
	settings.runner_jre = '/opt/jdk-21'
	settings.delegate_build = true
	encoded := settings.to_json()
	assert encoded.contains('"runnerJre":"/opt/jdk-21"') && encoded.contains('"delegateBuild":true')
	restored := maven_settings_from_json(encoded) or { panic(err) }
	assert restored == settings
}

fn test_maven_linkage_defaults_and_round_trips() {
	mut settings := maven_settings_from_json('{"home":"/opt/maven"}') or { panic(err) }
	assert settings.unlinked_projects.len == 0
	settings.unlinked_projects = ['pom.xml', 'services/api/pom.xml']
	encoded := settings.to_json()
	assert encoded.contains('unlinkedProjects')
	restored := maven_settings_from_json(encoded) or { panic(err) }
	assert restored == settings
}

fn test_daemon_settings_round_trip() {
	mut settings := maven_settings_from_json('{"home":"/opt/maven"}') or { panic(err) }
	assert !settings.daemon && settings.mvnd_home.len == 0
	settings.daemon = true
	settings.mvnd_home = '/opt/mvnd'
	encoded := settings.to_json()
	assert encoded.contains('"daemon":true') && encoded.contains('mvndHome')
	restored := maven_settings_from_json(encoded) or { panic(err) }
	assert restored == settings
}

fn test_thread_count_takes_counts_and_core_multipliers_only() {
	for text, expected in {
		'4':    '4'
		' 2 ':  '2'
		'1C':   '1C'
		'2.0C': '2.0C'
		'0.5C': '0.5C'
		'2.5':  '2.5'
	} {
		settings := MavenSettings{ threads: text.clone() }
		assert settings.thread_count() or { panic('missing thread count') } == expected
	}
	for text in ['', '   ', 'abc', '4x', '0', '-4', '1e3', '2..5C', '.5C', '2.C', 'NaNC', '+2',
		'1c'] {
		settings := MavenSettings{ threads: text.clone() }
		assert settings.thread_count() == none
	}
}

fn test_maven_profiles_combine_settings_and_tool_window_choices() {
	settings := MavenSettings{ active_profiles: ' a, b, ,a ' }
	assert settings.profiles(['!b', 'c', 'a']) == ['a', '!b', 'c']
	excluded := MavenSettings{ active_profiles: '!a' }
	assert excluded.profiles(['a']) == ['!a']
}

fn test_maven_profiles_and_toolchains_round_trip_and_default_to_empty() {
	mut settings := maven_settings_from_json('{"home":"/opt/maven"}') or { panic(err) }
	assert settings.toolchains.len == 0 && settings.active_profiles.len == 0
	settings.toolchains = 'config files/toolchains.xml'
	settings.active_profiles = 'a,b,!c'
	restored := maven_settings_from_json(settings.to_json()) or { panic(err) }
	assert restored == settings
}

fn test_thread_count_round_trips_and_defaults_to_empty() {
	mut settings := maven_settings_from_json('{"home":"/opt/maven"}') or { panic(err) }
	assert settings.threads.len == 0 && settings.thread_count() == none
	settings.threads = '2C'
	assert settings.to_json().contains('"threads":"2C"')
	restored := maven_settings_from_json(settings.to_json()) or { panic(err) }
	assert restored == settings
}

fn test_shared_jdtls_defaults_off_and_round_trips() {
	for source in ['{}', '{"jdk":"/jdk"}'] {
		settings := java_settings_from_json(source.clone()) or { panic(err) }
		assert !settings.jdtls_shared
	}
	for enabled in [false, true] {
		settings := JavaSettings{ jdtls_shared: enabled }
		assert settings.to_json().contains('"jdtlsShared":${enabled}')
		restored := java_settings_from_json(settings.to_json()) or { panic(err) }
		assert restored == settings
	}
	if _ := java_settings_from_json('{"jdtlsShared":"true"}') {
		assert false, 'string must not decode as boolean'
	}
}

fn test_absent_and_explicitly_empty_gradle_links_remain_distinct() {
	automatic := gradle_settings_from_json('{}') or { panic(err) }
	unlinked := gradle_settings_from_json('{"linkedProjects":[]}') or { panic(err) }
	assert !automatic.linked_projects.is_some()
	assert unlinked.linked_projects.is_some() && unlinked.linked_projects.values[0].len == 0
	restored := gradle_settings_from_json(unlinked.to_json()) or { panic(err) }
	assert restored.linked_projects.is_some() && restored.linked_projects.values[0].len == 0
}

fn test_defaults_and_round_trip() {
	old := java_settings_from_json('{"jdk":"/jdk"}') or { panic(err) }
	assert old.gradle == default_gradle_settings()
	for distribution in [GradleDistribution.wrapper, .local] {
		mut settings := default_settings()
		settings.languages.java.gradle = GradleSettings{
			jvm:             '/jdk21'
			distribution:    distribution
			home:            '/gradle'
			user_home:       '/cache/gradle'
			run_using:       .ide
			linked_projects: some_array_string([
				'backend',
				'../shared',
			])
		}
		settings_round_trip(&settings)
	}
}

fn test_old_go_settings_inherit_module_defaults() {
	old := go_settings_from_json('{"goroot":"/go"}') or { panic(err) }
	assert old.modules.auto_vendor && old.modules.env.len == 0
	configured := go_settings_from_json('{"modules":{"autoVendor":false,"env":{"GOPRIVATE":"example.com/private"}}}') or { panic(err) }
	assert !configured.modules.auto_vendor && configured.modules.env['GOPRIVATE'] == 'example.com/private'
}

fn test_strict_values_nulls_required_fields_and_tolerant_boundaries() {
	for source in ['null', '[]', '{"general":null}', '{"general":{"confirmExit":1}}',
		'{"general":{"idleSeconds":-1}}', '{"general":{"idleSeconds":1.0}}',
		'{"general":{"idleSeconds":4294967296}}', '{"mcpServer":{"port":65536}}',
		'{"appearance":{"projectColorStrength":256}}', '{"appearance":{"theme":true}}',
		'{"appearance":{"navigationBar":"missing"}}', '{"files":{"exclude":[1]}}',
		'{"languageServers":{"x":{"args":[2]}}}', '{"customKeymaps":[]}',
		'{"languages":{"markdown":{"commandDirectory":"cwd"}}}',
		'{"editor":{"customSchemes":{"x":{"name":"only"}}}}'] {
		if _ := settings_from_json(source.clone()) {
			assert false, 'must reject ${source}'
		}
	}
	tolerant := settings_fixture('{"agents":{"thinking":null,"networkRetryWindow":12,"memory":{"providers":{"x":{"autoMemory":"bad"}},"entries":{"bad":{"agents":4}}},"mcpServers":{"x":{"args":[3]}}},"mcpServer":{"backgroundProjectPaths":["ok",5]}}')
	assert tolerant.agents.thinking == .auto && tolerant.agents.network_retry_window == .hour1
	assert tolerant.agents.memory.providers['x'].auto_memory == .inherit
	assert tolerant.agents.memory.entries.len == 0 && tolerant.agents.mcp_servers.len == 0
	assert tolerant.mcp_server.background_project_paths.len == 0
	assert default_agent_mcp_server().to_json() == '{"enabled":true,"transport":"stdio"}'
	server := agent_mcp_server_from_json('{"args":[],"env":{},"command":null,"url":""}') or { panic(err) }
	assert server.to_json() == '{"enabled":true,"transport":"stdio","url":""}'
	explicit := language_server_settings_from_json('{"args":[],"features":[],"settings":null}') or { panic(err) }
	assert explicit.args.is_some() && explicit.features.is_some() && !explicit.settings.is_some()
	assert explicit.to_json().contains('"args":[]') && !explicit.to_json().contains('"settings"')
}

fn test_complete_defaults_and_deep_clones_are_independent() {
	original := settings_fixture('{"agents":{"mcpServers":{"local":{"command":"tool","args":["a"],"env":{"A":"one"}}}},"plugins":{"demo":{"nested":{"key":[1,2,3]},"integer":18446744073709551615}},"cmake":{"profiles":[{"env":{"K":"before"}}]},"keymapOverrides":{"save":["Meta+S"]}}')
	mut copied := original.clone()
	copied.keymap_overrides['save'] = ['Ctrl+S']
	mut server := copied.agents.mcp_servers['local'].clone()
	server.args[0] = 'b'
	server.env['A'] = 'two'
	copied.agents.mcp_servers['local'] = server
	copied.cmake.profiles.values[0][0].env['K'] = 'after'
	assert original.keymap_overrides['save'] == ['Meta+S']
	assert original.agents.mcp_servers['local'].args == ['a']
	assert original.agents.mcp_servers['local'].env['A'] == 'one'
	assert original.cmake.profiles.values[0][0].env['K'] == 'before'
	assert original.to_json().contains('18446744073709551615')
	settings_round_trip(&original)
	assert copied.languages.biome.languages == biome_languages
	assert copied.languages.dprint.languages.len == 0
	assert copied.languages.ruff.languages == ['python'] && copied.languages.black.languages == ['python']
	assert copied.languages.prettier.languages.len == 14
	assert copied.file_colors.colors == [
		FileColor{ scope: 'Non-Project Files', color: 'yellow' },
		FileColor{ scope: 'Tests', color: 'green' },
	]
	assert copied.files.ignored_names == default_ignored_names
}

fn test_lookup_helpers_full_paths_and_exclusions() {
	settings := settings_fixture('{"tools":{"rust-analyzer":{"path":"  ~/bin/rust-analyzer  "},"empty":{"path":"  "}},"languages":{"python":{"interpreter":" target:web "}},"projectStructure":{"modules":{"server":{"jdk":"/jdk-server"},"client/server":{"jdk":"/jdk-client"},".":{"jdk":"/jdk-root"}},"excludeFiles":"*.log; dir/file ; tmp*","excluded":[" /cache/ ","///",""]},"files":{"exclude":["manual"],"ignoredNames":["  literal  "," "]}}')
	analyzer := 'rust-analyzer'
	empty := 'empty'
	missing := 'missing'
	root := '/repo'
	client := '/repo/client/server'
	server := '/repo/server'
	other := '/other/server'
	assert settings.tool_path(&analyzer) or { panic('missing') } == '~/bin/rust-analyzer'
	assert settings.tool_path(&empty) == none && settings.tool_path(&missing) == none
	assert settings.project_structure.module_settings(&root, &client) or { panic('missing') }.jdk == '/jdk-client'
	assert settings.project_structure.module_settings(&root, &server) or { panic('missing') }.jdk == '/jdk-server'
	assert settings.project_structure.module_settings(&root, &root) or { panic('missing') }.jdk == '/jdk-root'
	assert settings.project_structure.module_settings(&root, &other) == none
	empty_root := ''
	relative_server := 'server'
	assert settings.project_structure.module_settings(&empty_root, &relative_server) or { panic('missing relative module') }.jdk == '/jdk-server'
	$if windows {
	} $else {
		backslash_root := '/repo\\'
		backslash_child := '/repo\\/server'
		assert settings.project_structure.module_settings(&backslash_root, &backslash_child) or { panic('backslash is a Unix path character') }.jdk == '/jdk-server'
	}

	assert settings.file_excludes() == ['manual', '  literal  ', '*.log', 'tmp*']
	assert settings.exclude_globs() == ['manual', '  literal  ', '*.log', 'tmp*', '/cache']
	factory := IgnoredNamesFactory(MissingIgnoredNamesFactory{})
	if _ := settings.ignored_names(&factory) {
		assert false, 'missing matcher must fail explicitly'
	}
	custom := LanguageServerSettings{ languages: ['v'] }
	assert custom.is_custom()
	assert !default_language_server_settings().is_custom()
	names := ['prettier', 'oxfmt', 'biome', 'dprint', 'ruff', 'black']
	for i, tool in [ExternalFormatter.prettier, .oxfmt, .biome, .dprint, .ruff, .black] {
		assert tool.name() == names[i]
		mut formatter := settings.languages.formatter(tool)
		formatter.path = '/custom'
		assert settings.languages.formatter(tool).path == ''
		assert formatter.path == '/custom'
	}
	unicode := PythonSettings{ interpreter: ' target: web　' }
	assert unicode.run_target() or { panic('missing unicode-trimmed target') } == 'web'
	unicode_threads := MavenSettings{ threads: ' 2C　' }
	assert unicode_threads.thread_count() or { panic('missing unicode-trimmed threads') } == '2C'
	assert NetworkRetryWindow.off.minutes() == 0 && NetworkRetryWindow.minutes15.minutes() == 15 && NetworkRetryWindow.hour1.minutes() == 60 && NetworkRetryWindow.hours4.minutes() == 240 && NetworkRetryWindow.hours24.minutes() == 1440
}

fn test_typed_json_duplicate_and_ignored_field_semantics() {
	for text in ['{"keymap":"a","keymap":"b"}', '{"general":{"confirmExit":true,"confirmExit":false}}',
		'{"customKeymaps":{"x":{"name":"a","name":"b"}}}'] {
		if _ := settings_from_json(text.clone()) {
			assert false, 'duplicate typed field must fail'
		}
	}
	// Maps use their final value, and custom tolerant fields first read a JSON Value.
	settings := settings_fixture('{"unknown":1e10000,"unknown":null,"tools":{"same":{"path":"old"},"same":{"path":"new"}},"agents":{"mcpServers":{"x":{"command":"old","command":"new"}}}}')
	assert settings.tools['same'].path == 'new'
	assert settings.agents.mcp_servers['x'].command.values == ['new']
	for text in ['{"plugins":{"x":{"huge":1e10000}}}', r'{"keymap":"\uD800"}', r'{"keymap":"\uDC00"}',
		r'{"keymap":"\uD800A"}', r'{"keymap":"\uD800\u0020"}'] {
		if _ := settings_from_json(text.clone()) {
			assert false, 'invalid JSON value must fail'
		}
	}
	valid := settings_fixture(r'{"keymap":"\uD83D\uDE00"}')
	assert valid.keymap == '😀'
}
