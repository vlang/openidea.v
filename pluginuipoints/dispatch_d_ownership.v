module pluginuipoints

// Own the serialized form of the already parsed TOML declaration. Primitive
// token types are preserved and strict codecs reject coercions. Borrowed direct
// entry points avoid copies when the caller already retains the declaration.
pub fn validate_json(pkg &Package, point string, raw string) !UiDecl {
	return match point {
		'menus' { menu(pkg, &raw) or { return err } }
		'keymaps' { keymap(pkg, &raw) or { return err } }
		'statusBar' { status_item(pkg, &raw) or { return err } }
		'settings' { settings(pkg, &raw) or { return err } }
		'views' { view(pkg, &raw) or { return err } }
		'customEditors' { custom_editor(pkg, &raw) or { return err } }
		'editorPanels' { editor_panel(pkg, &raw) or { return err } }
		'overlays' { overlay(pkg, &raw) or { return err } }
		'dialogs' { dialog(pkg, &raw) or { return err } }
		'fileIcons' { file_icon(pkg, &raw) or { return err } }
		'markerIcons' { marker_icon(pkg, &raw) or { return err } }
		'fileTemplates' { file_template(pkg, &raw) or { return err } }
		'commitChecks' { commit_check(pkg, &raw) or { return err } }
		'runAnything' { run_anything(pkg, &raw) or { return err } }
		'serverCommands' { server_command(pkg, &raw) or { return err } }
		'locales' { locales(pkg, &raw) or { return err } }
		else { return error('unknown UI contribution point ${point}') }
	}
}
