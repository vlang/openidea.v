module pluginuipoints

// Borrow the containing aggregate when inspecting an Option, then return an
// explicit independent clone. This avoids shallow extraction from owning locals.

fn (v &Package) wasm_copy() ?string {
	if field := v.wasm { return field.clone() }
	return none
}

fn (v &MenuDecl) when_copy() ?string {
	if field := v.when { return field.clone() }
	return none
}

fn (v &MenuDecl) view_copy() ?string {
	if field := v.view { return field.clone() }
	return none
}

fn (v &MenuDecl) submenu_copy() ?string {
	if field := v.submenu { return field.clone() }
	return none
}

fn (v &KeymapDecl) mac_copy() ?string {
	if field := v.mac { return field.clone() }
	return none
}

fn (v &KeymapDecl) when_copy() ?string {
	if field := v.when { return field.clone() }
	return none
}

fn (v &StatusDecl) tooltip_copy() ?string {
	if field := v.tooltip { return field.clone() }
	return none
}

fn (v &StatusDecl) command_copy() ?string {
	if field := v.command { return field.clone() }
	return none
}

fn (v &SettingsDecl) title_copy() ?string {
	if field := v.title { return field.clone() }
	return none
}

fn (v &SettingsDecl) schema_copy() ?string {
	if field := v.schema { return field.clone() }
	return none
}

fn (v &SettingSchema) description_copy() ?string {
	if field := v.description { return field.clone() }
	return none
}

fn (v &SettingSchema) options_copy() ?[]string {
	if field := v.options { return field.clone() }
	return none
}

fn (v &SettingSchema) group_copy() ?string {
	if field := v.group { return field.clone() }
	return none
}

fn (v &SettingSchema) example_copy() ?SettingExample {
	if field := v.example { return field.clone() }
	return none
}

fn (v &ViewDecl) icon_copy() ?string {
	if field := v.icon { return field.clone() }
	return none
}

fn (v &ViewDecl) group_copy() ?string {
	if field := v.group { return field.clone() }
	return none
}

fn (v &ViewDecl) when_copy() ?string {
	if field := v.when { return field.clone() }
	return none
}

fn (v &ViewDecl) header_copy() ?string {
	if field := v.header { return field.clone() }
	return none
}

fn (v &ViewDecl) web_copy() ?string {
	if field := v.web { return field.clone() }
	return none
}

fn (v &CustomEditorDecl) web_copy() ?string {
	if field := v.web { return field.clone() }
	return none
}

fn (v &EditorPanelDecl) when_copy() ?string {
	if field := v.when { return field.clone() }
	return none
}

fn (v &OverlayDecl) when_copy() ?string {
	if field := v.when { return field.clone() }
	return none
}

fn (v &FileIconDecl) icon_dark_copy() ?string {
	if field := v.icon_dark { return field.clone() }
	return none
}

fn (v &MarkerIconDecl) icon_dark_copy() ?string {
	if field := v.icon_dark { return field.clone() }
	return none
}

fn (v &MarkerIconDecl) tooltip_copy() ?string {
	if field := v.tooltip { return field.clone() }
	return none
}

fn (v &FileTemplateDecl) file_name_copy() ?string {
	if field := v.file_name { return field.clone() }
	return none
}

fn (v &FileTemplateDecl) variables_copy() ?[]FileTemplateVariable {
	if field := v.variables { return field.clone() }
	return none
}

fn (v &RunAnythingDecl) title_copy() ?string {
	if field := v.title { return field.clone() }
	return none
}

fn (v &ParsedUrl) host_copy() ?string {
	if field := v.host { return field.clone() }
	return none
}
