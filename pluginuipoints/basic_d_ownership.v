module pluginuipoints

import strconv

fn commands(pkg &Package) []string {
	mut result := []string{}
	for command in pkg.command_ids {
		if command !in result { result << command.clone() }
	}
	result.sort()
	return result.clone()
}

fn declared_view(pkg &Package, id &string) ?DeclaredView {
	for view in pkg.declared_views { if view.id == *id { return view.clone() } }
	return none
}

fn declared_command(pkg &Package, point string, command &string) ! {
	if *command !in commands(pkg) {
		return error('contributes.${point}: command ${quoted(command)} is not declared under [[contributes.commands]]')
	}
}

fn title(point string, value &string) ! {
	if rust_trim(value).len == 0 || value.len > max_title {
		return error('contributes.${point}: titles are 1–${max_title} bytes')
	}
}

pub fn menu(pkg &Package, raw &string) !UiDecl {
	d := decode_menu_decl(raw) or { return error('contributes.menus: ${err}') }
	if d.menu !in menu_ids {
		return error('contributes.menus: unknown menu ${quoted(&d.menu)} (one of ${menu_ids.join(', ')})')
	}
	declared_command(pkg, menus.clone(), &d.command) or { return err }
	if d.menu in ['editor.title', 'mainToolbar', 'problems.context', 'searchResults.context'] {
		pkg.needs_api('contributes.menus: language workbench menus', 4) or { return err }
	}
	if d.menu == commit_message_menu {
		pkg.needs_api('contributes.menus: ${commit_message_menu}', 3) or { return err }
	}
	if d.menu in services_menus {
		pkg.needs_api('contributes.menus: ${d.menu}', 18) or { return err }
	}
	if when := d.when_copy() {
		validate_when(&when) or { return error('contributes.menus: ${err}') }
	}
	if submenu := d.submenu_copy() {
		if !d.menu.ends_with('.context') {
			return error('contributes.menus: `submenu` is only for context menus, not ${quoted(&d.menu)}')
		}
		title(menus.clone(), &submenu) or { return err }
		pkg.needs_api('contributes.menus: submenu', 3) or { return err }
	}
	mut key := '${d.menu}/${d.command}'
	if d.menu == view_item_menu {
		id := d.view_copy() or { return error('contributes.menus: ${view_item_menu} needs `view`') }
		pkg.needs_api('contributes.menus: ${view_item_menu}', 2) or { return err }
		declared := declared_view(pkg, &id) or { return error('contributes.menus: view ${quoted(&id)} is not declared under [[contributes.views]]') }
		if declared.has_web {
			return error('contributes.menus: view ${quoted(&id)} is a web view (viewItem.context needs a tree or list the plugin renders)')
		}
		key = '${view_item_menu}/${id}/${d.command}'
	} else if d.view != none {
		return error('contributes.menus: `view` is only for ${view_item_menu}')
	}
	return UiDecl{ key: key.clone(), label: d.command.clone(), json: json(&d) }
}

pub fn validate_binding(binding &string) ! {
	strokes := binding.split(' ')
	if strokes.len == 0 || strokes.len > 2 {
		return error('${quoted(binding)}: one stroke, or two for a chord')
	}
	for stroke in strokes {
		parts := stroke.split('+')
		key := parts[parts.len - 1]
		mut seen := []string{}
		for modifier in parts[..parts.len - 1] {
			if modifier !in modifiers || modifier in seen {
				return error('${quoted(binding)}: unknown or repeated modifier ${quoted(&modifier)}')
			}
			seen << modifier.clone()
		}
		mut function := false
		if key.starts_with('F') {
			n := strconv.parse_uint(key[1..], 10, 8) or { u64(0) }
			function = n >= 1 && n <= 24
		}
		plain := key.len == 1 && (ascii_upper(key[0]) || key[0].is_digit())
		if !(function || plain || key in named_keys) {
			return error('${quoted(binding)}: unknown key ${quoted(&key)}')
		}
		if !function && seen.all(it == 'Shift') {
			return error('${quoted(binding)}: needs Ctrl, Alt or Meta (plain keys are for typing)')
		}
	}
}

pub fn keymap(pkg &Package, raw &string) !UiDecl {
	d := decode_keymap_decl(raw) or { return error('contributes.keymaps: ${err}') }
	declared_command(pkg, keymaps.clone(), &d.command) or { return err }
	mac := d.mac_copy() or { ''.to_owned() }
	is_escape := d.key == escape || mac == escape
	if is_escape {
		if d.key != escape || (d.mac != none && mac != escape) {
			return error('contributes.keymaps: an Escape binding is Escape on every platform')
		}
		pkg.needs_api('contributes.keymaps key = "Escape"', 10) or { return err }
		when := d.when_copy() or { return error('contributes.keymaps: an Escape binding needs a `when` clause') }
		validate_when(&when) or { return error('contributes.keymaps: ${err}') }
	} else if d.when != none {
		return error('contributes.keymaps: `when` is only for an Escape binding')
	}
	if d.key != escape {
		validate_binding(&d.key) or { return error('contributes.keymaps: ${err}') }
	}
	if d.mac != none && mac != escape {
		validate_binding(&mac) or { return error('contributes.keymaps: ${err}') }
	}
	return UiDecl{ key: d.command.clone(), label: d.key.clone(), json: json(&d) }
}

fn right() string { return 'right'.to_owned() }

pub fn status_item(pkg &Package, raw &string) !UiDecl {
	d := decode_status_decl(raw) or { return error('contributes.statusBar: ${err}') }
	validate_item_id(&d.id, 'status bar item id') or { return err }
	tooltip := d.tooltip_copy() or { ''.to_owned() }
	if d.text.len == 0 || d.text.len > 128 || tooltip.len > 1024 {
		return error('status bar item ${quoted(&d.id)}: `text` 1–128 bytes, `tooltip` up to 1 KiB')
	}
	if d.align !in ['left', 'right'] {
		return error('status bar item ${quoted(&d.id)}: `align` is left or right')
	}
	if d.priority > 1000 {
		return error('status bar item ${quoted(&d.id)}: `priority` is 0–1000')
	}
	if command := d.command_copy() {
		declared_command(pkg, status_bar.clone(), &command) or { return err }
	}
	return UiDecl{ key: d.id.clone(), label: d.text.clone(), json: json(&d) }
}

pub fn commit_check(pkg &Package, raw &string) !UiDecl {
	d := decode_commit_check_decl(raw) or { return error('contributes.commitChecks: ${err}') }
	pkg.needs_api('contributes.${commit_checks}', 3) or { return err }
	validate_item_id(&d.id, 'commit check id') or { return err }
	title(commit_checks.clone(), &d.title) or { return err }
	if pkg.wasm == none {
		return error("contributes.${commit_checks}: needs `wasm` (the checks run in the plugin's code)")
	}
	if !has_capability(pkg, 'vcs.read') {
		return error('contributes.${commit_checks}: needs the `vcs.read` capability (checks read the commit)')
	}
	return UiDecl{ key: d.id.clone(), label: d.title.clone(), json: json(&d) }
}

pub fn valid_run_anything_prefix(prefix &string) bool {
	if prefix.len < 1 || prefix.len > 32 || !(ascii_lower((*prefix)[0]) || (*prefix)[0].is_digit()) {
		return false
	}
	for c in prefix.bytes() {
		if !(ascii_lower(c) || c.is_digit() || c in [`.`, `_`, `-`]) { return false }
	}
	return true
}

pub fn run_anything(pkg &Package, raw &string) !UiDecl {
	d := decode_run_anything_decl(raw) or { return error('contributes.runAnything: ${err}') }
	pkg.needs_api('contributes.${run_anything_point}', 18) or { return err }
	if !valid_run_anything_prefix(&d.prefix) {
		return error('contributes.${run_anything_point}: `prefix` ${quoted(&d.prefix)} is one lowercase word (letters, digits, `.`, `_`, `-`; at most 32)')
	}
	if t := d.title_copy() { title(run_anything_point.clone(), &t) or { return err } }
	if pkg.wasm == none {
		return error("contributes.${run_anything_point}: needs `wasm` (its lines run in the plugin's code)")
	}
	label := d.title_copy() or { ''.to_owned() }
	return UiDecl{ key: d.prefix.clone(), label: label.clone(), json: json(&d) }
}

pub fn server_command(pkg &Package, raw &string) !UiDecl {
	d := decode_server_command_decl(raw) or { return error('contributes.serverCommands: ${err}') }
	pkg.needs_api('contributes.${server_commands}', 9) or { return err }
	if d.command.len == 0 || d.command.len > 256 {
		return error('contributes.${server_commands}: command names are 1–256 bytes')
	}
	declared_command(pkg, server_commands.clone(), &d.run) or { return err }
	server := rust_trim(&d.server)
	if server.len == 0 {
		return error('contributes.${server_commands}: capability "lsp:" needs a value after \':\'')
	}
	if server.len > 128 || server.runes().any(rust_whitespace(it) || is_control(it) || it == `:`) {
		return error("contributes.${server_commands}: use the server's name in its language definition")
	}
	grant := 'lsp:${server}'
	if !has_capability(pkg, grant.clone()) {
		return error('contributes.${server_commands}: needs the `${grant}` capability (the command comes from that server)')
	}
	return UiDecl{ key: '${d.server}:${d.command}', label: d.command.clone(), json: json(&d) }
}
