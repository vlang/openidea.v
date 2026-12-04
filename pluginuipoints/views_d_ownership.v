module pluginuipoints

pub fn frame_origin(frame &string, services &Services) !string {
	url := services.parse_url(frame) or { return error('not a URL (${err})') }
	if url.scheme != 'https' && !(url.scheme == 'http' && url.loopback) {
		return error('an origin is https://, or http:// to localhost')
	}
	host := url.host_copy() or { return error('name one exact host') }
	if host.contains('*') { return error('name one exact host') }
	if url.username.len > 0 || url.has_password { return error('no user name or password') }
	if url.path != '/' || url.has_query || url.has_fragment {
		return error('an origin only: no path, query or fragment')
	}
	return url.ascii_origin.clone()
}

fn frame_origins(pkg &Package, frames &[]string, web bool, what &string) ![]string {
	if frames.len == 0 { return []string{} }
	pkg.needs_api('${*what}: `frames`', 16) or { return err }
	if !web { return error('${*what}: `frames` is for a web page (`web`)') }
	if frames.len > max_frames { return error('${*what}: at most ${max_frames} `frames`') }
	mut origins := []string{}
	for frame in frames {
		origin := frame_origin(frame, &pkg.services) or { return error('${*what}: frames: ${quoted(frame)}: ${err}') }
		// net_capability yields net:<host> for HTTPS and exact loopback HTTP.
		url := pkg.services.parse_url(&origin) or { return error('${*what}: frames: ${quoted(frame)}: ${err}') }
		host := url.host_copy() or { return error('${*what}: frames: no host') }
		if !net_covers(pkg, &host) {
			return error('${*what}: frames: ${quoted(frame)} needs the `net:${host}` capability (required or optional)')
		}
		if origin !in origins { origins << origin.clone() }
	}
	return origins.clone()
}

fn web_or_code(pkg &Package, entry &string, has_web bool, what &string) ![]string {
	if has_web { return pkg.services.web_files(pkg, entry, what) or { return err } }
	if pkg.wasm == none {
		return error('${*what}: give a web page (`web`) or the code that renders it (`wasm`)')
	}
	return []string{}
}

pub fn view(pkg &Package, raw &string) !UiDecl {
	mut d := decode_view_decl(raw) or { return error('contributes.views: ${err}') }
	validate_item_id(&d.id, 'view id') or { return err }
	title(views.clone(), &d.title) or { return err }
	if group := d.group_copy() {
		pkg.needs_api('contributes.views.group', 3) or { return err }
		validate_item_id(&group, 'view group') or { return err }
	}
	if when := d.when_copy() {
		pkg.needs_api('contributes.views.when', 3) or { return err }
		validate_when(&when) or { return error('contributes.views: ${err}') }
	}
	what := 'view ${quoted(&d.id)}'
	entry := d.web_copy() or { ''.to_owned() }
	files := web_or_code(pkg, &entry, d.web != none, &what) or { return err }
	d.frames = frame_origins(pkg, &d.frames, d.web != none, &what) or { return err }
	if d.location !in ['left', 'right', 'bottom', services_location] {
		return error('${what}: `location` is left, right, bottom or services')
	}
	if d.location == services_location {
		pkg.needs_api('${what}: `location = "services"`', 3) or { return err }
		if d.web != none {
			return error("${what}: a services view is rendered by the plugin's code (no `web`)")
		}
	}
	if d.secondary != none {
		pkg.needs_api('contributes.views.secondary', 3) or { return err }
		if d.location == services_location {
			return error('${what}: `secondary` does not apply to a services view')
		}
	}
	if d.detail {
		pkg.needs_api('${what}: `detail`', 3) or { return err }
		if d.web != none {
			return error('${what}: `detail` needs a tree or list rendered by the plugin (no `web`)')
		}
	}
	if header := d.header_copy() {
		pkg.needs_api('contributes.views.header', 3) or { return err }
		if header !in ['default', 'none'] { return error('${what}: `header` is default or none') }
		if header == 'none' && (d.web == none || d.group != none) {
			return error('${what}: `header = "none"` is only for ungrouped tool-window web views (`web`)')
		}
	}
	icon := d.icon_copy() or { ''.to_owned() }
	if icon.len > 64 { return error('${what}: icon names are up to 64 bytes') }
	mut out := UiDecl{ key: d.id.clone(), label: d.title.clone(), json: json(&d), files: files.clone() }
	if d.icon != none && icon.ends_with('.svg') {
		svg := pkg.services.read_icon(pkg, &icon, 64 << 10) or { return err }
		out.assets << Asset{ id: view_icon_asset(&d.id), text: svg.clone() }
		out.files << icon.clone()
	}
	return out.clone()
}

pub fn view_icon_asset(id &string) string { return 'viewIcon/${*id}' }

fn default_priority() string { return 'default'.to_owned() }

fn default_layout() string { return 'tab'.to_owned() }

fn file_patterns(pkg &Package, patterns &[]string, what &string) ! {
	if patterns.len == 0 || patterns.len > max_patterns {
		return error('${*what}: 1–${max_patterns} file name `patterns`')
	}
	for pattern in patterns {
		if pattern.len == 0 || pattern.len > 128 || pattern.contains('/') || pattern.contains('\\') {
			return error('${*what}: invalid file name pattern ${quoted(pattern)}')
		}
		pkg.services.validate_glob(pattern) or { return error('${*what}: invalid file name pattern ${quoted(pattern)}: ${err}') }
	}
}

pub fn custom_editor(pkg &Package, raw &string) !UiDecl {
	mut d := decode_custom_editor_decl(raw) or { return error('contributes.customEditors: ${err}') }
	validate_item_id(&d.id, 'custom editor id') or { return err }
	title(custom_editors.clone(), &d.title) or { return err }
	what := 'custom editor ${quoted(&d.id)}'
	entry := d.web_copy() or { ''.to_owned() }
	files := web_or_code(pkg, &entry, d.web != none, &what) or { return err }
	d.frames = frame_origins(pkg, &d.frames, d.web != none, &what) or { return err }
	file_patterns(pkg, &d.patterns, &what) or { return err }
	if d.priority !in ['default', 'option'] {
		return error('${what}: `priority` is default or option')
	}
	if d.layout !in ['tab', 'split', 'preview'] {
		return error('${what}: `layout` is tab, split or preview')
	}
	if binary := d.binary {
		pkg.needs_api('contributes.customEditors.binary', 16) or { return err }
		if binary && (d.web == none || d.layout != 'tab') {
			return error('${what}: `binary` requires a web editor with `layout = "tab"`')
		}
	}
	return UiDecl{ key: d.id.clone(), label: d.title.clone(), json: json(&d), files: files.clone() }
}

pub fn editor_panel(pkg &Package, raw &string) !UiDecl {
	mut d := decode_editor_panel_decl(raw) or { return error('contributes.editorPanels: ${err}') }
	pkg.needs_api('contributes.${editor_panels}', 9) or { return err }
	validate_item_id(&d.id, 'editor panel id') or { return err }
	what := 'editor panel ${quoted(&d.id)}'
	if d.width < editor_panel_width[0] || d.width > editor_panel_width[1] {
		return error('${what}: `width` is 40–400 pixels')
	}
	if when := d.when_copy() { validate_when(&when) or { return error('${what}: ${err}') } }
	if !has_capability(pkg, 'editor.read') {
		return error('${what}: needs the `editor.read` capability (the page sees the files editors show)')
	}
	files := pkg.services.web_files(pkg, &d.web, &what) or { return err }
	d.frames = frame_origins(pkg, &d.frames, true, &what) or { return err }
	return UiDecl{ key: d.id.clone(), label: d.id.clone(), json: json(&d), files: files.clone() }
}

fn default_overlay_anchor() string { return 'bottom-right'.to_owned() }

fn default_true() bool { return true }

pub fn overlay(pkg &Package, raw &string) !UiDecl {
	d := decode_overlay_decl(raw) or { return error('contributes.overlays: ${err}') }
	pkg.needs_api('contributes.${overlays}', 18) or { return err }
	validate_item_id(&d.id, 'overlay id') or { return err }
	what := 'overlay ${quoted(&d.id)}'
	for name, value in {
		'width':  d.width
		'height': d.height
	} {
		if value < overlay_size[0] || value > overlay_size[1] {
			return error('${what}: `${name}` is 40–800 pixels')
		}
	}
	if d.anchor !in overlay_anchors {
		return error('${what}: `anchor` is one of ${overlay_anchors.join(', ')}')
	}
	if when := d.when_copy() { validate_when(&when) or { return error('${what}: ${err}') } }
	files := pkg.services.web_files(pkg, &d.web, &what) or { return err }
	return UiDecl{ key: d.id.clone(), label: d.id.clone(), json: json(&d), files: files.clone() }
}

pub fn dialog(pkg &Package, raw &string) !UiDecl {
	d := decode_dialog_decl(raw) or { return error('contributes.dialogs: ${err}') }
	pkg.needs_api('contributes.${dialogs}', 18) or { return err }
	validate_item_id(&d.id, 'dialog id') or { return err }
	what := 'dialog ${quoted(&d.id)}'
	if declared_view(pkg, &d.id) != none { return error('${what}: a view has the same id') }
	if rust_trim(&d.title).len == 0 || d.title.len > 256 {
		return error('${what}: `title` is 1–256 bytes')
	}
	if d.width < dialog_width[0] || d.width > dialog_width[1] {
		return error('${what}: `width` is 320–1600 pixels')
	}
	if d.height < dialog_height[0] || d.height > dialog_height[1] {
		return error('${what}: `height` is 200–1200 pixels')
	}
	files := pkg.services.web_files(pkg, &d.web, &what) or { return err }
	return UiDecl{ key: d.id.clone(), label: d.title.clone(), json: json(&d), files: files.clone() }
}
