module pluginuipoints

import json2

// The raw-value visitor retains source order and rejects duplicates before any
// dictionary conversion can erase them.
fn ordered_properties(raw &string) ![]RawProperty {
	fields := raw_object(raw) or { return error('expected an object of setting schemas: ${err}') }
	mut seen := []string{}
	for field in fields {
		if field.key in seen { return error('duplicate setting key ${quoted(&field.key)}') }
		seen << field.key.clone()
	}
	return fields.clone()
}

fn (p &Properties) expecting() string { return 'an object of setting schemas'.to_owned() }

fn (p &Properties) visit_map(raw &string) !PropertyValues {
	return ordered_properties(raw) or { return err }
}

fn schema_file(raw &string) !SchemaFile {
	fields := raw_object_mode(raw, true) or { return err }
	mut count := 0
	for field in fields { if field.key == 'properties' { count++ } }
	if count == 0 { return error('missing field `properties`') }
	if count > 1 { return error('duplicate field `properties`') }
	properties := raw_field(&fields, 'properties') or { return error('missing field `properties`') }
	return SchemaFile{ properties: ordered_properties(&properties) or { return err } }
}

// Serialized JSON is intentionally retained at Value boundaries. Numeric token
// form distinguishes 1 from 1.0, and signed/unsigned 64-bit limits stay exact.
pub fn (s &SettingSchema) accepts(raw &string) bool {
	value := raw.trim_space()
	if !valid_json(&value) { return false }
	match s.kind {
		'boolean' { return value in ['true', 'false'] }
		'integer' { return is_integer(&value) }
		'number' { return is_number(&value) }
		'array' {
			items := raw_array(&value) or { return false }
			if items.len > 1000 || s.items.len != 1 { return false }
			for item in items { if !s.items[0].accepts(&item) { return false } }
			return true
		}
		'object' {
			fields := raw_object(&value) or { return false }
			mut keys := []string{}
			for field in fields { if field.key !in keys { keys << field.key.clone() } }
			if keys.len != s.properties.len { return false }
			for property in s.properties {
				item := raw_field(&fields, property.key.clone()) or { return false }
				if !property.accepts(&item) { return false }
			}
			return true
		}
		else {
			if !value.starts_with('"') { return false }
			text := json2.decode[string](value.clone()) or { return false }
			if text.len > 64 << 10 { return false }
			if options := s.options_copy() { return text in options }
			return true
		}
	}
}

fn setting(key &string, raw &string) !SettingSchema {
	return setting_at(key, raw, 0) or { return err }
}

fn setting_array_item(key &string, raw string) !SettingSchema {
	array := ArraySchema{ items: raw }
	item_key := 'item'.to_owned()
	item := setting_at(&item_key, &array.items, 1) or { return err }
	if item.kind !in ['string', 'object'] {
		return error('setting ${quoted(key)}: items must be strings or objects')
	}
	return item.clone()
}

fn setting_text(fields &[]RawProperty, key &string, name string, maximum int) !OptionalString {
	if value := raw_field(fields, name.clone()) {
		if value.starts_with('"') {
			text := json2.decode[string](value.clone()) or { return err }
			if text.len <= maximum { return OptionalString{ values: [text] } }
		}
		return error('setting ${quoted(key)}: `${name}` is a string up to ${maximum} bytes')
	}
	return OptionalString{}
}

fn setting_at(key &string, raw &string, depth u8) !SettingSchema {
	if key.len == 0 || key.len > 64 || key.bytes().any(!(it.is_alnum() || it in [`-`, `_`, `.`])) {
		return error('setting ${quoted(key)}: keys are 1–64 of [A-Za-z0-9._-]')
	}
	fields := raw_object(raw) or { return error('setting ${quoted(key)}: expected an object') }
	kind_raw := raw_field(&fields, 'type') or { 'null'.to_owned() }
	kind := if kind_raw.starts_with('"') {
		json2.decode[string](kind_raw.clone()) or { return err }
	} else {
		''.to_owned()
	}
	mut items := []SettingSchema{}
	mut properties := []SettingSchema{}
	mut fallback := 'null'.to_owned()
	match kind {
		'boolean' { fallback = 'false'.to_owned() }
		'string' { fallback = '""'.to_owned() }
		'number', 'integer' { fallback = '0'.to_owned() }
		'array' {
			if depth != 0 {
				return error('setting ${quoted(key)}: unsupported setting type ${quoted(&kind)}')
			}
			mut item_count := 0
			for field in fields { if field.key == 'items' { item_count++ } }
			if item_count != 1 {
				return error('setting ${quoted(key)}: missing or duplicate field `items`')
			}
			raw_items := raw_field(&fields, 'items') or { return error('missing field `items`') }
			item := setting_array_item(key, raw_items) or { return err }
			items << item.clone()
			fallback = '[]'.to_owned()
		}
		'object' {
			if depth != 1 {
				return error('setting ${quoted(key)}: unsupported setting type ${quoted(&kind)}')
			}
			schema := schema_file(raw) or { return err }
			if schema.properties.len == 0 || schema.properties.len > max_settings {
				return error('setting ${quoted(key)}: table needs 1–${max_settings} columns')
			}
			mut defaults := []string{}
			for property in schema.properties {
				entry := setting_at(&property.key, &property.raw, 2) or { return err }
				defaults << json_field(entry.key.clone(), entry.default_value.clone())
				properties << entry.clone()
			}
			fallback = json_object(&defaults)
		}
		else { return error('setting ${quoted(key)}: unsupported setting type ${quoted(&kind)}') }
	}
	default_value := raw_field(&fields, 'default') or { fallback.clone() }
	mut options := ?[]string(none)
	if raw_options := raw_field(&fields, 'enum') {
		if kind != 'string' {
			return error('setting ${quoted(key)}: `enum` is 1–100 strings of a string setting')
		}
		values := raw_array(&raw_options) or { return error('setting ${quoted(key)}: `enum` is 1–100 strings of a string setting') }
		if values.len == 0 || values.len > 100 {
			return error('setting ${quoted(key)}: `enum` is 1–100 strings of a string setting')
		}
		mut strings := []string{}
		for value in values {
			if !value.starts_with('"') {
				return error('setting ${quoted(key)}: `enum` lists strings')
			}
			strings << json2.decode[string](value.clone()) or { return err }
		}
		options = strings.clone()
	}
	mut example := ?SettingExample(none)
	if raw_example := raw_field(&fields, 'example') {
		e := decode_setting_example(&raw_example) or { return error('setting ${quoted(key)}: `example` is {"text", "style"}: ${err}') }
		if e.text.len == 0 || e.text.len > 300 {
			return error('setting ${quoted(key)}: `example.text` is 1–300 bytes')
		}
		if e.style.len > 32 || e.style.bytes().any(!ascii_lower(it)) {
			return error('setting ${quoted(key)}: `example.style` is a lowercase style name')
		}
		example = e.clone()
	}
	title_value := setting_text(&fields, key, 'title', max_title) or { return err }
	description := setting_text(&fields, key, 'description', 4096) or { return err }
	group := setting_text(&fields, key, 'group', max_title) or { return err }
	label := title_value.option() or { key.clone() }
	multiline := raw_field(&fields, 'multiline') or { 'false'.to_owned() }
	s := SettingSchema{
		key:           key.clone()
		kind:          kind.clone()
		title:         label.clone()
		description:   description.option()
		default_value: default_value.clone()
		options:       options
		multiline:     multiline == 'true'
		group:         group.option()
		example:       example
		items:         items.clone()
		properties:    properties.clone()
	}
	if !s.accepts(&s.default_value) {
		return error('setting ${quoted(key)}: the default does not match its type')
	}
	return s.clone()
}

pub fn parse_settings_schema(text &string) ![]SettingSchema {
	file := schema_file(text) or { return err }
	if file.properties.len > max_settings { return error('more than ${max_settings} settings') }
	mut properties := []SettingSchema{}
	for p in file.properties { properties << setting(&p.key, &p.raw) or { return err } }
	return properties.clone()
}

pub fn (s &SettingSchema) to_json() string {
	mut fields := [json_field('key', quoted(&s.key)), json_field('type', quoted(&s.kind)),
		json_field('title', quoted(&s.title)), json_field('default', s.default_value.clone()),
		json_field('multiline', s.multiline.str())]
	if description := s.description_copy() {
		fields << json_field('description', quoted(&description))
	}
	if options := s.options_copy() { fields << json_field('options', json(&options)) }
	if group := s.group_copy() { fields << json_field('group', quoted(&group)) }
	if example := s.example_copy() { fields << json_field('example', json(&example)) }
	if s.items.len == 1 { fields << json_field('items', s.items[0].to_json()) }
	if s.properties.len > 0 { fields << json_field('properties', schemas_json(&s.properties)) }
	return json_object(&fields)
}

fn schemas_json(properties &[]SettingSchema) string {
	mut out := []string{}
	for property in properties { out << property.to_json() }
	return json_array(&out)
}

fn load_settings(pkg &Package, path &string, mut keys []string, mut files []string) ![]SettingSchema {
	text := pkg.read_text(path) or { return err }
	properties := parse_settings_schema(&text) or { return error('${*path}: ${err}') }
	for property in properties {
		if property.key in keys {
			return error('settings: duplicate key ${quoted(&property.key)} across pages')
		}
		keys << property.key.clone()
		if property.group != none || property.kind == 'array' {
			pkg.needs_api('settings: groups / arrays', 3) or { return err }
		}
	}
	if keys.len > max_settings { return error('more than ${max_settings} settings') }
	files << path.clone()
	return properties.clone()
}

fn title_ok(value &string) ! { title(settings_point.clone(), value) or { return err } }

pub fn settings(pkg &Package, raw &string) !UiDecl {
	d := decode_settings_decl(raw) or { return error('contributes.settings: ${err}') }
	if (d.schema != none) == (d.pages.len > 0) {
		return error('settings: use either `schema` or nonempty `pages`')
	}
	if d.pages.len > 32 { return error('settings: at most 32 pages') }
	label := d.title_copy() or { pkg.name.clone() }
	title_ok(&label) or { return err }
	mut files := []string{}
	mut keys := []string{}
	mut properties := []SettingSchema{}
	mut pages := []string{}
	if path := d.schema_copy() {
		properties = load_settings(pkg, &path, mut keys, mut files) or { return err }
	} else {
		pkg.needs_api('contributes.settings.pages', 3) or { return err }
		mut ids := []string{}
		for page in d.pages {
			validate_item_id(&page.id, 'settings page id') or { return err }
			if page.id.contains('.') || page.id in ids {
				return error('settings: page id ${quoted(&page.id)} must be unique and contain no dots')
			}
			ids << page.id.clone()
			title_ok(&page.title) or { return err }
			if page.actions.len > 32 { return error('settings: at most 32 actions per page') }
			for action in page.actions {
				title_ok(&action.title) or { return err }
				declared_command(pkg, settings_point.clone(), &action.command) or { return err }
			}
			fields := load_settings(pkg, &page.schema, mut keys, mut files) or { return err }
			for field in fields { properties << field.clone() }
			page_fields := [json_field('id', quoted(&page.id)),
				json_field('title', quoted(&page.title)),
				json_field('properties', schemas_json(&fields)),
				json_field('actions', json(&page.actions))]
			pages << json_object(&page_fields)
		}
	}
	fields := [json_field('title', quoted(&label)),
		json_field('properties', schemas_json(&properties)), json_field('pages', json_array(&pages))]
	return UiDecl{ key: 'settings'.to_owned(), label: label.clone(), json: json_object(&fields), files: files.clone() }
}
