module main

import pluginuipoints

fn main() {
	binding := 'Ctrl+Alt+C'.to_owned()
	pluginuipoints.validate_binding(&binding) or { panic(err) }
	pkg := pluginuipoints.Package{
		name:                'Plugin'.to_owned()
		admitted_api_minors: [u64(18)]
		wasm:                'plugin.wasm'.to_owned()
		command_ids:         ['check'.to_owned()]
	}
	menu := pluginuipoints.validate_json(&pkg, 'menus', '{"menu":"editor.context","command":"check"}') or { panic(err) }
	assert menu.key == 'editor.context/check'
	assert menu.json.contains('"command":"check"')
	text := '{"properties":{"enabled":{"type":"boolean"},"rows":{"type":"array","items":{"type":"string"}}}}'.to_owned()
	fields := pluginuipoints.parse_settings_schema(&text) or { panic(err) }
	assert fields.len == 2 && fields[0].key == 'enabled'
	value := '["one","two"]'.to_owned()
	assert fields[1].accepts(&value)
	assert fields[1].to_json().contains('"items"')
	println('pluginuipoints smoke passed')
}
