module pluginuipoints

import os
import encoding.utf8
import crypto.blake3
import json2

pub fn file_icon_asset(id &string, dark bool) string {
	variant := if dark { 'dark' } else { 'light' }
	return 'fileIcon/${*id}/${variant}'
}

fn asset_revision(assets &[]Asset) string {
	mut tuples := []string{}
	for asset in assets {
		pair := [quoted(&asset.id), quoted(&asset.text)]
		tuples << json_array(&pair)
	}
	bytes := json_array(&tuples).bytes()
	return blake3.sum256(bytes).hex()
}

pub fn file_icon(pkg &Package, raw &string) !UiDecl {
	d := decode_file_icon_decl(raw) or { return error('contributes.fileIcons: ${err}') }
	validate_item_id(&d.id, 'file icon id') or { return err }
	what := 'file icon ${quoted(&d.id)}'
	if d.patterns.len == 0 {
		pkg.needs_api('contributes.fileIcons without patterns', 8) or { return err }
	} else {
		file_patterns(pkg, &d.patterns, &what) or { return err }
	}
	mut files := []string{}
	mut assets := []Asset{}
	light := pkg.services.read_icon(pkg, &d.icon, 64 << 10) or { return err }
	assets << Asset{ id: file_icon_asset(&d.id, false), text: light.clone() }
	files << d.icon.clone()
	if dark := d.icon_dark_copy() {
		svg := pkg.services.read_icon(pkg, &dark, 64 << 10) or { return err }
		assets << Asset{ id: file_icon_asset(&d.id, true), text: svg.clone() }
		files << dark.clone()
	}
	revision := asset_revision(&assets)
	fields := [json_field('id', quoted(&d.id)), json_field('patterns', json(&d.patterns)),
		json_field('dark', (d.icon_dark != none).str()), json_field('revision', quoted(&revision))]
	label := if d.patterns.len == 0 { d.id.clone() } else { d.patterns.join(', ') }
	return UiDecl{ key: d.id.clone(), label: label.clone(), json: json_object(&fields), files: files.clone(), assets: assets.clone() }
}

pub fn marker_icon(pkg &Package, raw &string) !UiDecl {
	pkg.needs_api('contributes.markerIcons', 3) or { return err }
	d := decode_marker_icon_decl(raw) or { return error('contributes.markerIcons: ${err}') }
	validate_item_id(&d.id, 'marker icon id') or { return err }
	if d.icon.len > 256 { return error('marker icon paths are up to 256 bytes') }
	if d.markers.len > max_patterns || d.markers.any(it.len == 0 || it.len > 256) {
		return error('marker icon ${quoted(&d.id)}: `markers` lists up to ${max_patterns} key prefixes of 1–256 bytes')
	}
	mut tooltip_json := 'null'.to_owned()
	if tooltip := d.tooltip_copy() {
		if d.markers.len == 0 {
			return error('marker icon ${quoted(&d.id)}: `tooltip` applies to indexed markers; set `markers`')
		}
		if rust_trim(&tooltip).len == 0 || tooltip.len > max_title {
			return error('marker icon ${quoted(&d.id)}: tooltips are 1–${max_title} bytes')
		}
		tooltip_json = quoted(&tooltip)
	}
	mut files := []string{}
	mut assets := []Asset{}
	svg := pkg.services.read_icon(pkg, &d.icon, 64 << 10) or { return err }
	assets << Asset{ id: 'markerIcon/${d.id}/light', text: svg.clone() }
	files << d.icon.clone()
	mut dark_svg := ''.to_owned()
	if dark := d.icon_dark_copy() {
		dark_svg = pkg.services.read_icon(pkg, &dark, 64 << 10) or { return err }
		assets << Asset{ id: 'markerIcon/${d.id}/dark', text: dark_svg.clone() }
		files << dark.clone()
	}
	revision := asset_revision(&assets)
	fields := [json_field('id', quoted(&d.id)), json_field('icon', quoted(&d.icon)),
		json_field('markers', json(&d.markers)), json_field('tooltip', tooltip_json.clone()),
		json_field('revision', quoted(&revision))]
	return UiDecl{ key: d.id.clone(), label: d.id.clone(), json: json_object(&fields), files: files.clone(), assets: assets.clone() }
}

fn safe_template_filename(name &string) bool {
	first := name.all_before('.')
	stem := rust_trim_end(&first).to_upper()
	bad_device := stem in ['CON', 'PRN', 'AUX', 'NUL']
		|| (stem.len == 4 && (stem.starts_with('COM') || stem.starts_with('LPT')) && stem[3] >= `1` && stem[3] <= `9`)
	return name.len > 0 && name.len <= 255 && rust_trim(name) == *name && !name.ends_with('.') && *name !in [
		'.',
		'..',
	]
		&& !name.runes().any(is_control(it) || it in [`/`, `\\`, `<`, `>`, `:`, `"`, `|`, `?`,
			`*`]) && !bad_device
}

pub fn file_template(pkg &Package, raw &string) !UiDecl {
	d := decode_file_template_decl(raw) or { return error('contributes.fileTemplates: ${err}') }
	validate_item_id(&d.id, 'file template id') or { return err }
	title(file_templates.clone(), &d.name) or { return err }
	what := 'file template ${quoted(&d.id)}'
	if d.file_name != none || d.variables != none {
		pkg.needs_api('contributes.fileTemplates: fileName / variables', 3) or { return err }
	}
	mut filename_json := 'null'.to_owned()
	if name := d.file_name_copy() {
		if !safe_template_filename(&name) {
			return error('${what}: `fileName` must be a safe single file name')
		}
		filename_json = quoted(&name)
	}
	variables := d.variables_copy() or { []FileTemplateVariable{} }
	if variables.len > 32 { return error('${what}: at most 32 variables are allowed') }
	mut names := []string{}
	for variable in variables {
		name := &variable.name
		mut valid := name.len > 0 && name.len <= 64
		for i, c in name.bytes() {
			if !(c.is_letter() || c == `_` || (i > 0 && c.is_digit())) { valid = false }
		}
		if !valid || *name in ['NAME', 'FILE_NAME', 'PACKAGE', 'PACKAGE_NAME', 'PROJECT_NAME',
			'USER', 'DATE', 'TIME', 'YEAR', 'END'] || *name in names {
			return error('${what}: invalid, reserved or duplicate variable name ${quoted(name)}')
		}
		names << name.clone()
		title('file template variable prompt', &variable.prompt) or { return err }
	}
	ext := d.extension.trim_left('.')
	if (ext.len == 0 && d.file_name == none) || ext.len > 32 || ext.bytes().any(!(it.is_alnum() || it in [
		`.`,
		`-`,
		`_`,
	])) {
		return error('${what}: `extension` is a file extension like "md" (${quoted(&d.extension)})')
	}
	body := pkg.read_text(&d.path) or { return err }
	if body.len > max_template {
		return error('${what}: ${d.path} is larger than ${max_template >> 10} KiB')
	}
	fields := [json_field('id', quoted(&d.id)), json_field('name', quoted(&d.name)),
		json_field('extension', quoted(&ext)), json_field('body', quoted(&body)),
		json_field('fileName', filename_json.clone()), json_field('variables', json(&variables))]
	return UiDecl{ key: d.id.clone(), label: d.name.clone(), json: json_object(&fields), files: [d.path.clone()] }
}

pub fn locale_asset(tag &string) string { return 'locale/${*tag}' }

fn locale_tag_ok(tag &string) bool {
	parts := tag.split('-')
	language := parts[0]
	if language.len < 2 || language.len > 3 || language.bytes().any(!it.is_letter()) {
		return false
	}
	for part in parts[1..] {
		if part.len < 1 || part.len > 8 || part.bytes().any(!it.is_alnum()) { return false }
	}
	return true
}

pub fn locales(pkg &Package, _ &string) !UiDecl {
	entries := os.ls(os.join_path(pkg.dir, 'locales')) or { return error('locales: ${err}') }
	mut names := []string{}
	for name in entries {
		if utf8.validate_str(name.clone()) && name.ends_with('.json') { names << name.clone() }
	}
	names.sort()
	mut tags := []string{}
	mut files := []string{}
	mut assets := []Asset{}
	for name in names {
		mut tag := name.clone()
		for tag.ends_with('.json') { tag = tag[..tag.len - 5].clone() }
		if !locale_tag_ok(&tag) {
			return error('locales/${name}: the file name must be a language tag such as fr or zh-CN')
		}
		file := os.join_path('locales', name)
		text := pkg.read_text(&file) or { return err }
		catalog := raw_object(&text) or { return error('${file}: not a JSON object of strings (${err})') }
		mut keys := []string{}
		for item in catalog { if item.key !in keys { keys << item.key.clone() } }
		if keys.len > max_catalog_entries {
			return error('${file}: more than ${max_catalog_entries} entries')
		}
		keys.sort()
		for key in keys {
			value := raw_field(&catalog, key.clone()) or { return error('catalog field disappeared') }
			if !value.starts_with('"') {
				return error('${file}: the value of ${quoted(&key)} is not a string')
			}
			_ := json2.decode[string](value.clone()) or { return error('${file}: not a JSON object of strings (${err})') }
		}
		assets << Asset{ id: locale_asset(&tag), text: text.clone() }
		tags << tag.clone()
		files << file.clone()
	}
	fields := [json_field('tags', json(&tags))]
	return UiDecl{ key: 'locales'.to_owned(), label: tags.join(', '), json: json_object(&fields), files: files.clone(), assets: assets.clone() }
}
