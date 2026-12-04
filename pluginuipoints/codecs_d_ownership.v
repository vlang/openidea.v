// Strict declaration codecs: unknown, duplicate and absent required fields fail.
module pluginuipoints

fn decode_menu_decl(raw &string) !MenuDecl {
	fields := checked_fields(raw, &['menu', 'command', 'when', 'view', 'submenu'], &[
		'menu',
		'command',
	]) or { return err }
	v_menu := get_string(&fields, 'menu', '') or { return err }
	v_command := get_string(&fields, 'command', '') or { return err }
	v_when := get_optional_string(&fields, 'when') or { return err }
	v_view := get_optional_string(&fields, 'view') or { return err }
	v_submenu := get_optional_string(&fields, 'submenu') or { return err }
	return MenuDecl{
		menu:    v_menu.clone()
		command: v_command.clone()
		when:    v_when.option()
		view:    v_view.option()
		submenu: v_submenu.option()
	}
}

fn decode_keymap_decl(raw &string) !KeymapDecl {
	fields := checked_fields(raw, &['command', 'key', 'mac', 'when'], &['command', 'key']) or { return err }
	v_command := get_string(&fields, 'command', '') or { return err }
	v_key := get_string(&fields, 'key', '') or { return err }
	v_mac := get_optional_string(&fields, 'mac') or { return err }
	v_when := get_optional_string(&fields, 'when') or { return err }
	return KeymapDecl{
		command: v_command.clone()
		key:     v_key.clone()
		mac:     v_mac.option()
		when:    v_when.option()
	}
}

fn decode_status_decl(raw &string) !StatusDecl {
	fields := checked_fields(raw, &['id', 'text', 'tooltip', 'command', 'align', 'priority'], &[
		'id',
		'text',
	]) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_text := get_string(&fields, 'text', '') or { return err }
	v_tooltip := get_optional_string(&fields, 'tooltip') or { return err }
	v_command := get_optional_string(&fields, 'command') or { return err }
	v_align := get_string(&fields, 'align', 'right') or { return err }
	v_priority := get_u32(&fields, 'priority', 0) or { return err }
	return StatusDecl{
		id:       v_id.clone()
		text:     v_text.clone()
		tooltip:  v_tooltip.option()
		command:  v_command.option()
		align:    v_align.clone()
		priority: v_priority
	}
}

fn decode_settings_decl(raw &string) !SettingsDecl {
	fields := checked_fields(raw, &['title', 'schema', 'pages'], &[]string{}) or { return err }
	v_title := get_optional_string(&fields, 'title') or { return err }
	v_schema := get_optional_string(&fields, 'schema') or { return err }
	mut v_pages := []SettingsPage{}
	if raw_items := raw_field(&fields, 'pages') {
		items := raw_array(&raw_items) or { return err }
		for item in items { v_pages << decode_settings_page(&item) or { return err } }
	}
	return SettingsDecl{
		title:  v_title.option()
		schema: v_schema.option()
		pages:  v_pages.clone()
	}
}

fn decode_settings_page(raw &string) !SettingsPage {
	fields := checked_fields(raw, &['id', 'title', 'schema', 'actions'], &['id', 'title', 'schema']) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_title := get_string(&fields, 'title', '') or { return err }
	v_schema := get_string(&fields, 'schema', '') or { return err }
	mut v_actions := []SettingsAction{}
	if raw_items := raw_field(&fields, 'actions') {
		items := raw_array(&raw_items) or { return err }
		for item in items { v_actions << decode_settings_action(&item) or { return err } }
	}
	return SettingsPage{
		id:      v_id.clone()
		title:   v_title.clone()
		schema:  v_schema.clone()
		actions: v_actions.clone()
	}
}

fn decode_settings_action(raw &string) !SettingsAction {
	fields := checked_fields(raw, &['title', 'command'], &['title', 'command']) or { return err }
	v_title := get_string(&fields, 'title', '') or { return err }
	v_command := get_string(&fields, 'command', '') or { return err }
	return SettingsAction{
		title:   v_title.clone()
		command: v_command.clone()
	}
}

fn decode_setting_example(raw &string) !SettingExample {
	fields := required_fields(raw, &['text', 'style']) or { return err }
	v_text := get_string(&fields, 'text', '') or { return err }
	v_style := get_string(&fields, 'style', '') or { return err }
	return SettingExample{
		text:  v_text.clone()
		style: v_style.clone()
	}
}

fn decode_view_decl(raw &string) !ViewDecl {
	fields := checked_fields(raw, &['id', 'title', 'icon', 'location', 'secondary', 'group', 'when',
		'detail', 'header', 'web', 'frames'], &['id', 'title']) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_title := get_string(&fields, 'title', '') or { return err }
	v_icon := get_optional_string(&fields, 'icon') or { return err }
	v_location := get_string(&fields, 'location', 'right') or { return err }
	v_secondary := get_optional_bool(&fields, 'secondary') or { return err }
	v_group := get_optional_string(&fields, 'group') or { return err }
	v_when := get_optional_string(&fields, 'when') or { return err }
	v_detail := get_bool(&fields, 'detail', false) or { return err }
	v_header := get_optional_string(&fields, 'header') or { return err }
	v_web := get_optional_string(&fields, 'web') or { return err }
	v_frames := get_strings(&fields, 'frames') or { return err }
	return ViewDecl{
		id:        v_id.clone()
		title:     v_title.clone()
		icon:      v_icon.option()
		location:  v_location.clone()
		secondary: v_secondary.option()
		group:     v_group.option()
		when:      v_when.option()
		detail:    v_detail
		header:    v_header.option()
		web:       v_web.option()
		frames:    v_frames.clone()
	}
}

fn decode_custom_editor_decl(raw &string) !CustomEditorDecl {
	fields := checked_fields(raw, &['id', 'title', 'patterns', 'priority', 'layout', 'web', 'binary',
		'frames'], &['id', 'title', 'patterns']) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_title := get_string(&fields, 'title', '') or { return err }
	v_patterns := get_strings(&fields, 'patterns') or { return err }
	v_priority := get_string(&fields, 'priority', 'default') or { return err }
	v_layout := get_string(&fields, 'layout', 'tab') or { return err }
	v_web := get_optional_string(&fields, 'web') or { return err }
	v_binary := get_optional_bool(&fields, 'binary') or { return err }
	v_frames := get_strings(&fields, 'frames') or { return err }
	return CustomEditorDecl{
		id:       v_id.clone()
		title:    v_title.clone()
		patterns: v_patterns.clone()
		priority: v_priority.clone()
		layout:   v_layout.clone()
		web:      v_web.option()
		binary:   v_binary.option()
		frames:   v_frames.clone()
	}
}

fn decode_editor_panel_decl(raw &string) !EditorPanelDecl {
	fields := checked_fields(raw, &['id', 'web', 'width', 'when', 'frames'], &['id', 'web', 'width']) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_web := get_string(&fields, 'web', '') or { return err }
	v_width := get_u32(&fields, 'width', 0) or { return err }
	v_when := get_optional_string(&fields, 'when') or { return err }
	v_frames := get_strings(&fields, 'frames') or { return err }
	return EditorPanelDecl{
		id:     v_id.clone()
		web:    v_web.clone()
		width:  v_width
		when:   v_when.option()
		frames: v_frames.clone()
	}
}

fn decode_overlay_decl(raw &string) !OverlayDecl {
	fields := checked_fields(raw, &['id', 'web', 'width', 'height', 'anchor', 'when', 'interactive'], &[
		'id',
		'web',
		'width',
		'height',
	]) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_web := get_string(&fields, 'web', '') or { return err }
	v_width := get_u32(&fields, 'width', 0) or { return err }
	v_height := get_u32(&fields, 'height', 0) or { return err }
	v_anchor := get_string(&fields, 'anchor', 'bottom-right') or { return err }
	v_when := get_optional_string(&fields, 'when') or { return err }
	v_interactive := get_bool(&fields, 'interactive', true) or { return err }
	return OverlayDecl{
		id:          v_id.clone()
		web:         v_web.clone()
		width:       v_width
		height:      v_height
		anchor:      v_anchor.clone()
		when:        v_when.option()
		interactive: v_interactive
	}
}

fn decode_dialog_decl(raw &string) !DialogDecl {
	fields := checked_fields(raw, &['id', 'title', 'web', 'width', 'height'], &['id', 'title',
		'web', 'width', 'height']) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_title := get_string(&fields, 'title', '') or { return err }
	v_web := get_string(&fields, 'web', '') or { return err }
	v_width := get_u32(&fields, 'width', 0) or { return err }
	v_height := get_u32(&fields, 'height', 0) or { return err }
	return DialogDecl{
		id:     v_id.clone()
		title:  v_title.clone()
		web:    v_web.clone()
		width:  v_width
		height: v_height
	}
}

fn decode_file_icon_decl(raw &string) !FileIconDecl {
	fields := checked_fields(raw, &['id', 'patterns', 'icon', 'iconDark'], &['id', 'icon']) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_patterns := get_strings(&fields, 'patterns') or { return err }
	v_icon := get_string(&fields, 'icon', '') or { return err }
	v_icon_dark := get_optional_string(&fields, 'iconDark') or { return err }
	return FileIconDecl{
		id:        v_id.clone()
		patterns:  v_patterns.clone()
		icon:      v_icon.clone()
		icon_dark: v_icon_dark.option()
	}
}

fn decode_marker_icon_decl(raw &string) !MarkerIconDecl {
	fields := checked_fields(raw, &['id', 'icon', 'iconDark', 'markers', 'tooltip'], &[
		'id',
		'icon',
	]) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_icon := get_string(&fields, 'icon', '') or { return err }
	v_icon_dark := get_optional_string(&fields, 'iconDark') or { return err }
	v_markers := get_strings(&fields, 'markers') or { return err }
	v_tooltip := get_optional_string(&fields, 'tooltip') or { return err }
	return MarkerIconDecl{
		id:        v_id.clone()
		icon:      v_icon.clone()
		icon_dark: v_icon_dark.option()
		markers:   v_markers.clone()
		tooltip:   v_tooltip.option()
	}
}

fn decode_file_template_decl(raw &string) !FileTemplateDecl {
	fields := checked_fields(raw, &['id', 'name', 'extension', 'fileName', 'variables', 'path'], &[
		'id',
		'name',
		'path',
	]) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_name := get_string(&fields, 'name', '') or { return err }
	v_extension := get_string(&fields, 'extension', '') or { return err }
	v_file_name := get_optional_string(&fields, 'fileName') or { return err }
	mut v_variables := ?[]FileTemplateVariable(none)
	if raw_items := raw_field(&fields, 'variables') {
		if raw_items != 'null' {
			items := raw_array(&raw_items) or { return err }
			mut values := []FileTemplateVariable{}
			for item in items { values << decode_file_template_variable(&item) or { return err } }
			v_variables = values.clone()
		}
	}
	v_path := get_string(&fields, 'path', '') or { return err }
	return FileTemplateDecl{
		id:        v_id.clone()
		name:      v_name.clone()
		extension: v_extension.clone()
		file_name: v_file_name.option()
		variables: v_variables
		path:      v_path.clone()
	}
}

fn decode_file_template_variable(raw &string) !FileTemplateVariable {
	fields := checked_fields(raw, &['name', 'prompt'], &['name', 'prompt']) or { return err }
	v_name := get_string(&fields, 'name', '') or { return err }
	v_prompt := get_string(&fields, 'prompt', '') or { return err }
	return FileTemplateVariable{
		name:   v_name.clone()
		prompt: v_prompt.clone()
	}
}

fn decode_commit_check_decl(raw &string) !CommitCheckDecl {
	fields := checked_fields(raw, &['id', 'title'], &['id', 'title']) or { return err }
	v_id := get_string(&fields, 'id', '') or { return err }
	v_title := get_string(&fields, 'title', '') or { return err }
	return CommitCheckDecl{
		id:    v_id.clone()
		title: v_title.clone()
	}
}

fn decode_run_anything_decl(raw &string) !RunAnythingDecl {
	fields := checked_fields(raw, &['prefix', 'title'], &['prefix']) or { return err }
	v_prefix := get_string(&fields, 'prefix', '') or { return err }
	v_title := get_optional_string(&fields, 'title') or { return err }
	return RunAnythingDecl{
		prefix: v_prefix.clone()
		title:  v_title.option()
	}
}

fn decode_server_command_decl(raw &string) !ServerCommandDecl {
	fields := checked_fields(raw, &['server', 'command', 'run'], &['server', 'command', 'run']) or { return err }
	v_server := get_string(&fields, 'server', '') or { return err }
	v_command := get_string(&fields, 'command', '') or { return err }
	v_run := get_string(&fields, 'run', '') or { return err }
	return ServerCommandDecl{
		server:  v_server.clone()
		command: v_command.clone()
		run:     v_run.clone()
	}
}
