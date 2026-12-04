module pluginuipoints

import os
import time
import net.urllib

// Controlled fixture adapters stand in for genuine external dependencies; they
// test selected validation policy and error propagation, not a replacement URL,
// glob, SVG-sanitization or web-asset engine.
fn fixture_web(pkg &Package, entry &string, _ &string) ![]string {
	if !entry.contains('/') { return error('web entry needs a directory of its own') }
	_ := pkg.read_text(entry) or { return err }
	return [entry.clone()]
}

fn fixture_icon(pkg &Package, path &string, maximum int) !string {
	svg := pkg.read_text(path) or { return err }
	if svg.len > maximum { return error('larger than ${maximum >> 10} KiB') }
	if !svg.starts_with('<svg') || svg.contains('<script') {
		return error('fixture sanitizer refused SVG')
	}
	return svg.clone()
}

fn fixture_glob(pattern &string) ! {
	if *pattern !in ['*.bin', '*.csv', '*.x', '*.json', '{a,b}.json'] {
		return error('fixture Glob syntax rejected')
	}
}

fn fixture_url(source &string) !ParsedUrl {
	// ASCII fixture URLs are decoded by the V RFC3986 parser only inside tests.
	// Production requires the imported WHATWG parser and its IDNA result.
	url := urllib.parse(source.clone()) or { return err }
	if url.scheme.len == 0 { return error('relative URL without a base') }
	scheme := url.scheme.to_lower()
	host := url.hostname().to_lower()
	port := url.port()
	path := if url.path.len == 0 { '/'.to_owned() } else { url.path.clone() }
	mut authority := host.clone()
	if host.contains(':') { authority = '[${host}]' }
	if port.len > 0 && !((scheme == 'https' && port == '443') || (scheme == 'http' && port == '80')) {
		authority += ':${port}'
	}
	mut username := ''.to_owned()
	mut has_password := false
	if user := url.user {
		username = user.username.clone()
		has_password = user.password_set
	}
	return ParsedUrl{
		scheme:       scheme.clone()
		host:         if host.len == 0 { none } else { host.clone() }
		loopback:     host in ['localhost', '127.0.0.1', '::1']
		username:     username.clone()
		has_password: has_password
		path:         path.clone()
		has_query:    source.contains('?')
		has_fragment: source.contains('#')
		ascii_origin: '${scheme}://${authority}'
	}
}

fn fixture_package(root &string, minor u64) Package {
	return Package{
		name:                'Test'.to_owned()
		dir:                 root.clone()
		admitted_api_minors: [minor]
		wasm:                'p.wasm'.to_owned()
		command_ids:         ['check'.to_owned(), 'clear'.to_owned(), 'reload'.to_owned(),
			'test'.to_owned(), 'run'.to_owned()]
		capabilities:        ['editor.read'.to_owned(), 'net:example.com'.to_owned(),
			'net:*.games.test'.to_owned(), 'net:localhost'.to_owned(), 'vcs.read'.to_owned(),
			'lsp:phoxite'.to_owned()]
		services:            Services{ web_files: fixture_web, read_icon: fixture_icon, parse_url: fixture_url, validate_glob: fixture_glob }
	}
}

fn fixture_root() string {
	root := os.join_path(os.temp_dir(), 'plugin-ui-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(os.join_path(root, 'web')) or { panic(err) }
	os.write_file(os.join_path(root, 'web', 'index.html'), '<p>fixture</p>') or { panic(err) }
	os.write_file(os.join_path(root, 'web', 'view.html'), '<p>fixture</p>') or { panic(err) }
	os.write_file(os.join_path(root, 'web', 'preview.html'), '<p>fixture</p>') or { panic(err) }
	return root.clone()
}

fn result_field(decl &UiDecl, key string) string {
	fields := raw_object(&decl.json) or { panic(err) }
	return raw_field(&fields, key.clone()) or { panic('missing key ${key}') }
}

fn reject(pkg &Package, point string, raw string, message string) {
	if value := validate_json(pkg, point.clone(), raw.clone()) {
		panic('unexpected success ${value.json}')
	} else {
		assert err.msg().contains(message), err.msg()
	}
}

fn parsed(text string) []SettingSchema { return parse_settings_schema(&text) or { panic(err) } }

fn accepted(s &SettingSchema, raw string) bool { return s.accepts(&raw) }

fn schema_rejected(text string) bool {
	_ := parse_settings_schema(&text) or { return true }
	return false
}

fn test_api4_menu_locations_require_api4_and_declared_commands() {
	root := '/unused'.to_owned()
	for location in ['editor.title', 'mainToolbar', 'problems.context', 'searchResults.context'] {
		for minor in [u64(3), 4] {
			pkg := fixture_package(&root, minor)
			raw := '{"menu":"${location}","command":"check","when":"editorLang == sql"}'
			if minor == 4 {
				_ := validate_json(&pkg, 'menus', raw.clone()) or { panic(err) }
			} else {
				reject(&pkg, 'menus', raw.clone(), '1.4')
			}
			reject(&pkg, 'menus', '{"menu":"${location}","command":"foreign"}', 'not declared')
		}
	}
}

fn test_services_menus_require_api_1_18() {
	root := '/unused'.to_owned()
	for location in services_menus {
		for minor in [u64(17), 18] {
			pkg := fixture_package(&root, minor)
			raw := '{"menu":"${location}","command":"reload","when":"serviceKind == \'spring-boot\' && serviceRunning"}'
			if minor == 18 {
				_ := validate_json(&pkg, 'menus', raw.clone()) or { panic(err) }
			} else {
				reject(&pkg, 'menus', raw.clone(), '1.18')
			}
		}
	}
	pkg := fixture_package(&root, 18)
	_ := validate_json(&pkg, 'menus', '{"menu":"services.context","command":"reload","submenu":"Hot Reload"}') or { panic(err) }
	reject(&pkg, 'menus', '{"menu":"services.toolbar","command":"reload","submenu":"Hot Reload"}', 'only for context menus')
}

fn test_escape_bindings_need_api_1_10_and_a_when_clause() {
	root := '/unused'.to_owned()
	mut pkg := fixture_package(&root, 10)
	raw := '{"command":"clear","key":"Escape","when":"plugin.test.active"}'.to_owned()
	out := validate_json(&pkg, 'keymaps', raw.clone()) or { panic(err) }
	assert result_field(&out, 'when') == '"plugin.test.active"'
	_ := validate_json(&pkg, 'keymaps', raw.replace('}', ',"mac":"Escape"}')) or { panic(err) }
	pkg.admitted_api_minors = [u64(9)]
	reject(&pkg, 'keymaps', raw.clone(), '1.10')
	pkg.admitted_api_minors = [u64(10)]
	for input, message in {
		'{"command":"clear","key":"Escape"}':                           'when'
		'{"command":"clear","key":"Escape","when":"a &&"}':             'when'
		'{"command":"clear","key":"Escape","when":"x","mac":"Meta+K"}': 'every platform'
		'{"command":"clear","key":"Ctrl+K","when":"x","mac":"Escape"}': 'every platform'
		'{"command":"clear","key":"Ctrl+K","when":"x"}':                'only for an Escape'
		'{"command":"clear","key":"Enter"}':                            'needs Ctrl'
		'{"command":"clear","key":"Shift+Escape"}':                     'needs Ctrl'
	} {
		reject(&pkg, 'keymaps', input.clone(), message.clone())
	}
	pkg.admitted_api_minors = [u64(9)]
	_ := validate_json(&pkg, 'keymaps', '{"command":"clear","key":"Ctrl+Alt+C"}') or { panic(err) }
}

fn test_bindings_need_a_modifier() {
	for binding in ['Ctrl+Alt+C', 'Meta+Shift+K', 'F5', 'Shift+F6', 'Meta+K Meta+C', 'Alt+Enter'] {
		validate_binding(&binding) or { panic(err) }
	}
	for binding in ['C', 'Shift+C', 'Hyper+C', 'Ctrl+Ctrl+C', 'Ctrl+é', 'Ctrl+A B C', ''] {
		mut bad := false
		validate_binding(&binding) or { bad = true }
		assert bad
	}
}

fn test_settings_schemas_are_typed() {
	s := parsed('{"properties":{"context":{"type":"string","title":"Context","default":""},"watch":{"type":"boolean","default":true},"mode":{"type":"string","enum":["a","b"],"default":"b"},"limit":{"type":"integer","default":100}}}')
	assert s.len == 4
	assert accepted(&s[2], '"a"') && !accepted(&s[2], '"c"')
	assert schema_rejected('{"properties":{"x":{"type":"string","default":3}}}')
	assert schema_rejected('{"properties":{"x":{"type":"object"}}}')
}

fn test_collections_validate_every_cell_and_keep_schema_order() {
	schema := parsed('{"properties":{"profiles":{"type":"array","items":{"type":"object","properties":{"name":{"type":"string"},"provider":{"type":"string","enum":["openai","local"],"default":"local"},"baseUrl":{"type":"string"},"model":{"type":"string"},"enabled":{"type":"boolean"},"temperature":{"type":"number"},"limit":{"type":"integer"}}}}}}')
	profile := &schema[0]
	item := &profile.items[0]
	assert item.properties.map(it.key) == ['name', 'provider', 'baseUrl', 'model', 'enabled',
		'temperature', 'limit']
	assert accepted(profile, '[${item.default_value}]')
	for field, value in {
		'provider': '"unknown"'
		'enabled':  '"true"'
		'limit':    '1.5'
		'model':    'null'
	} {
		rows := raw_object(&item.default_value) or { panic(err) }
		mut changed := []string{}
		for row in rows {
			changed << json_field(row.key.clone(), if row.key == field {
				value.clone()
			} else {
				row.raw.clone()
			})
		}
		assert !accepted(profile, '[${json_object(&changed)}]')
	}
	assert !accepted(profile, '[{}]')
	for items in ['{"type":"number"}', '{"type":"array","items":{"type":"string"}}',
		'{"type":"object","properties":{}}',
		'{"type":"object","properties":{"nested":{"type":"object"}}}'] {
		assert schema_rejected('{"properties":{"x":{"type":"array","items":${items}}}}')
	}
	lists := parsed('{"properties":{"z":{"type":"array","items":{"type":"string"}},"a":{"type":"boolean"}}}')
	assert lists[0].key == 'z'
	assert accepted(&lists[0], '["feat","fix"]')
	assert !accepted(&lists[0], '[1]')
}

fn test_schema_order_is_local_and_duplicate_fields_are_rejected() {
	fields := parsed('{"properties":{"z":{"type":"string"},"a":{"type":"boolean"}}}')
	assert fields.map(it.key) == ['z', 'a']
	for raw in ['{"properties":{"x":{"type":"string"},"x":{"type":"boolean"}}}',
		'{"properties":{"rows":{"type":"array","items":{"type":"object","properties":{"x":{"type":"string"},"x":{"type":"boolean"}}}}}}'] {
		if _ := parse_settings_schema(&raw) {
			panic('duplicate accepted')
		} else {
			assert err.msg().contains('duplicate setting key')
		}
	}
}

fn test_settings_pages_validate_manifest_files_commands_and_api() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	os.write_file(os.join_path(root, 'llm.json'), '{"properties":{"profiles":{"type":"array","items":{"type":"string"}}}}') or { panic(err) }
	os.write_file(os.join_path(root, 'templates.json'), '{"properties":{"enabled":{"type":"boolean"},"context":{"type":"string"}}}') or { panic(err) }
	mut pkg := fixture_package(&root, 3)
	raw := '{"pages":[{"id":"llm","title":"LLM","schema":"llm.json","actions":[{"title":"Test","command":"test"}]},{"id":"templates","title":"Templates","schema":"templates.json"}]}'.to_owned()
	out := validate_json(&pkg, 'settings', raw.clone()) or { panic(err) }
	assert out.files == ['llm.json', 'templates.json']
	pages := result_field(&out, 'pages')
	properties := result_field(&out, 'properties')
	assert (raw_array(&pages) or { panic(err) }).len == 2
	assert (raw_array(&properties) or { panic(err) }).len == 3
	pkg.admitted_api_minors = [u64(2)]
	reject(&pkg, 'settings', raw.clone(), '1.3')
	pkg.admitted_api_minors = [u64(3)]
	for bad in [raw.replace('"id":"llm"', '"id":"templates"'), raw.replace('"test"', '"missing"'),
		raw.replace('llm.json', 'missing.json'), raw.replace('llm.json', '../outside.json'),
		raw.replace('llm.json', 'templates.json'), raw.replace('"id":"llm"', '"id":"llm.child"')] {
		if _ := validate_json(&pkg, 'settings', bad.clone()) { panic('invalid page accepted') }
	}
	os.write_file(os.join_path(root, 'legacy.json'), '{"properties":{"enabled":{"type":"boolean"}}}') or { panic(err) }
	pkg.admitted_api_minors = [u64(0)]
	_ := validate_json(&pkg, 'settings', '{"schema":"legacy.json"}') or { panic(err) }
	for field in ['{"type":"string","group":"Provider"}', '{"type":"array","items":{"type":"string"}}'] {
		os.write_file(os.join_path(root, 'legacy.json'), '{"properties":{"x":${field}}}') or { panic(err) }
		for minor in [u64(0), 2, 3] {
			pkg.admitted_api_minors = [minor]
			if minor == 3 {
				_ := validate_json(&pkg, 'settings', '{"schema":"legacy.json"}') or { panic(err) }
			} else {
				reject(&pkg, 'settings', '{"schema":"legacy.json"}', '1.3')
			}
		}
	}
}

fn test_editor_panels_validate_api_width_when_capability_and_page() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	mut pkg := fixture_package(&root, 9)
	raw := '{"id":"minimap","web":"web/index.html","width":110}'.to_owned()
	out := validate_json(&pkg, 'editorPanels', raw.clone()) or { panic(err) }
	assert out.key == 'minimap' && out.files == ['web/index.html']
	assert out.json == raw
	when := validate_json(&pkg, 'editorPanels', raw.replace('}', ',"when":"plugin.editor-panel.enabled"}')) or { panic(err) }
	assert result_field(&when, 'when') == '"plugin.editor-panel.enabled"'
	for width in ['40', '400'] {
		_ := validate_json(&pkg, 'editorPanels', raw.replace('110', width)) or { panic(err) }
	}
	pkg.admitted_api_minors = [u64(8)]
	reject(&pkg, 'editorPanels', raw.clone(), '1.9')
	pkg.admitted_api_minors = [u64(9)]
	for input, message in {
		raw.replace('110', '39'):                           '40–400'
		raw.replace('110', '401'):                          '40–400'
		raw.replace('110', '-1'):                           'u32'
		raw.replace(',"width":110', ''):                    'width'
		raw.replace('}', ',"when":"a &&"}'):                'when'
		raw.replace('}', ',"side":"left"}'):                'side'
		raw.replace('web/index.html', 'index.html'):        'directory of its own'
		raw.replace('web/index.html', 'web/missing.html'):  'no such file'
		raw.replace('web/index.html', '../web/index.html'): 'package'
		raw.replace('minimap', 'Mini Map'):                 'id'
	} {
		reject(&pkg, 'editorPanels', input.clone(), message.clone())
	}
	pkg.capabilities = []string{}
	reject(&pkg, 'editorPanels', raw.clone(), 'editor.read')
	pkg.capabilities = ['editor.read'.to_owned()]
	_ := validate_json(&pkg, 'editorPanels', raw.clone()) or { panic(err) }
}

fn test_binary_custom_editor_requires_api_1_16() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	mut pkg := fixture_package(&root, 16)
	raw := '{"id":"data","title":"Data","patterns":["*.bin"],"web":"web/view.html"}'.to_owned()
	for value in ['true', 'false'] {
		input := raw.replace('}', ',"binary":${value}}')
		out := validate_json(&pkg, 'customEditors', input.clone()) or { panic(err) }
		assert result_field(&out, 'binary') == value
		pkg.admitted_api_minors = [u64(15)]
		reject(&pkg, 'customEditors', input.clone(), '1.16')
		pkg.admitted_api_minors = [u64(16)]
	}
	pkg.admitted_api_minors = [u64(15)]
	out := validate_json(&pkg, 'customEditors', raw.clone()) or { panic(err) }
	assert !out.json.contains('binary')
}

fn test_web_pages_declare_frames_their_net_capabilities_cover() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	mut pkg := fixture_package(&root, 16)
	base := '{"id":"v","title":"V","web":"web/index.html"}'.to_owned()
	frames := '["https://EXAMPLE.com/","https://a.games.test:8443","http://localhost:5173"]'.to_owned()
	out := validate_json(&pkg, 'views', base.replace('}', ',"frames":${frames}}')) or { panic(err) }
	assert result_field(&out, 'frames') == '["https://example.com","https://a.games.test:8443","http://localhost:5173"]'
	plain := validate_json(&pkg, 'views', base.clone()) or { panic(err) }
	assert !plain.json.contains('frames')
	for point, raw in {
		'customEditors': '{"id":"e","title":"E","patterns":["*.x"],"web":"web/index.html","frames":["https://example.com"]}'
		'editorPanels':  '{"id":"m","width":110,"web":"web/index.html","frames":["https://example.com"]}'
	} {
		valid := validate_json(&pkg, point.clone(), raw.clone()) or { panic(err) }
		assert result_field(&valid, 'frames') == '["https://example.com"]'
	}
	for frame, message in {
		'https://other.com':        '`net:other.com` capability'
		'https://games.test':       '`net:games.test` capability'
		'http://example.com':       'https://, or http:// to localhost'
		'ftp://example.com':        'https://, or http:// to localhost'
		'https://example.com/room': 'no path'
		'https://example.com?x':    'no path'
		'https://example.com/#x':   'no path'
		'https://*.games.test':     'one exact host'
		'https://me@example.com':   'user name'
		'example.com':              'not a URL'
		'data:text/html,x':         'https://'
	} {
		reject(&pkg, 'views', base.replace('}', ',"frames":["${frame}"]}'), message.clone())
	}
	many := []string{len: 17, init: '"https://example.com"'.to_owned()}
	reject(&pkg, 'views', base.replace('}', ',"frames":[${many.join(',')}]}'), 'at most 16')
	pkg.admitted_api_minors = [u64(15)]
	reject(&pkg, 'views', base.replace('}', ',"frames":["https://example.com"]}'), '1.16')
	pkg.admitted_api_minors = [u64(16)]
	reject(&pkg, 'views', '{"id":"v","title":"V","frames":["https://example.com"]}', 'for a web page')
	pkg.capabilities = ['net:ask'.to_owned()]
	reject(&pkg, 'views', base.replace('}', ',"frames":["https://example.com"]}'), 'capability')
}

fn test_overlays_validate_api_size_anchor_when_and_page() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	mut pkg := fixture_package(&root, 18)
	raw := '{"id":"probe","web":"web/index.html","width":260,"height":140}'.to_owned()
	out := validate_json(&pkg, 'overlays', raw.clone()) or { panic(err) }
	assert out.key == 'probe' && out.files == ['web/index.html']
	assert result_field(&out, 'anchor') == '"bottom-right"' && result_field(&out, 'interactive') == 'true'
	placed := validate_json(&pkg, 'overlays', raw.replace('}', ',"anchor":"top-center","interactive":false}')) or { panic(err) }
	assert result_field(&placed, 'anchor') == '"top-center"' && result_field(&placed, 'interactive') == 'false'
	when := validate_json(&pkg, 'overlays', raw.replace('}', ',"when":"plugin.overlay.showing"}')) or { panic(err) }
	assert result_field(&when, 'when') == '"plugin.overlay.showing"'
	for size in ['40', '800'] {
		_ := validate_json(&pkg, 'overlays', raw.replace('260', size)) or { panic(err) }
	}
	pkg.admitted_api_minors = [u64(17)]
	reject(&pkg, 'overlays', raw.clone(), '1.18')
	pkg.admitted_api_minors = [u64(18)]
	for input, message in {
		raw.replace('260', '39'):                          '40–800'
		raw.replace('140', '801'):                         'height'
		raw.replace(',"height":140', ''):                  'height'
		raw.replace('}', ',"anchor":"left"}'):             'anchor'
		raw.replace('}', ',"when":"a &&"}'):               'when'
		raw.replace('}', ',"focus":true}'):                'focus'
		raw.replace('web/index.html', 'index.html'):       'directory of its own'
		raw.replace('web/index.html', 'web/missing.html'): 'no such file'
		raw.replace('probe', 'Pro Be'):                    'id'
	} {
		reject(&pkg, 'overlays', input.clone(), message.clone())
	}
}

fn test_dialogs_validate_api_title_size_id_and_page() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	mut pkg := fixture_package(&root, 18)
	raw := '{"id":"preview","title":"SQL Preview","web":"web/preview.html","width":900,"height":600}'.to_owned()
	out := validate_json(&pkg, 'dialogs', raw.clone()) or { panic(err) }
	assert out.key == 'preview' && out.label == 'SQL Preview' && out.json == raw && out.files == ['web/preview.html']
	pkg.admitted_api_minors = [u64(17)]
	reject(&pkg, 'dialogs', raw.clone(), '1.18')
	pkg.admitted_api_minors = [u64(18)]
	for input, message in {
		raw.replace('900', '319'):                           '320–1600'
		raw.replace('600', '1201'):                          'height'
		raw.replace('SQL Preview', ' '):                     'title'
		raw.replace('}', ',"modal":false}'):                 'modal'
		raw.replace('web/preview.html', 'web/missing.html'): 'no such file'
		raw.replace('"preview"', '"Pre View"'):              'id'
	} {
		reject(&pkg, 'dialogs', input.clone(), message.clone())
	}
	pkg.declared_views = [DeclaredView{ id: 'preview'.to_owned() }]
	reject(&pkg, 'dialogs', raw.clone(), 'same id')
}

fn test_run_anything_validates_api_prefix_title_and_code() {
	root := '/unused'.to_owned()
	mut pkg := fixture_package(&root, 18)
	out := validate_json(&pkg, 'runAnything', '{"prefix":"task"}') or { panic(err) }
	assert out.key == 'task' && out.json == '{"prefix":"task"}'
	named := validate_json(&pkg, 'runAnything', '{"prefix":"task","title":"Go Task"}') or { panic(err) }
	assert result_field(&named, 'title') == '"Go Task"'
	for prefix in ['go-task', 'mvn.w', 'x2'] {
		_ := validate_json(&pkg, 'runAnything', '{"prefix":"${prefix}"}') or { panic(err) }
	}
	pkg.admitted_api_minors = [u64(17)]
	reject(&pkg, 'runAnything', '{"prefix":"task"}', '1.18')
	pkg.admitted_api_minors = [u64(18)]
	pkg.wasm = none
	reject(&pkg, 'runAnything', '{"prefix":"task"}', 'wasm')
	pkg.wasm = 'p.wasm'.to_owned()
	reject(&pkg, 'runAnything', '{"prefix":"task","command":"x"}', 'command')
	for prefix in ['Task', 'task build', '', '-x', 't/x', 't'.repeat(33)] {
		reject(&pkg, 'runAnything', '{"prefix":"${prefix}"}', 'prefix')
	}
}

fn package_with_catalogs(files &[]Asset) (string, Package) {
	root := fixture_root()
	os.mkdir_all(os.join_path(root, 'locales')) or { panic(err) }
	for file in files {
		os.write_file(os.join_path(root, 'locales', file.id), file.text) or { panic(err) }
	}
	return root.clone(), fixture_package(&root, 0)
}

fn test_catalogs_become_assets_by_language_tag() {
	files := [
		Asset{ id: 'fr.json'.to_owned(), text: '{"Refresh":"Actualiser"}'.to_owned() },
		Asset{ id: 'zh-CN.json'.to_owned(), text: '{"Refresh":"刷新"}'.to_owned() },
		Asset{ id: 'notes.txt'.to_owned(), text: 'ignored'.to_owned() },
	]
	root, pkg := package_with_catalogs(&files)
	defer { os.rmdir_all(root) or {} }
	out := validate_json(&pkg, 'locales', '{}') or { panic(err) }
	assert result_field(&out, 'tags') == '["fr","zh-CN"]'
	assert out.assets.map(it.id) == ['locale/fr', 'locale/zh-CN']
}

fn test_invalid_catalogs_are_refused() {
	for file in [Asset{ id: 'fr.json'.to_owned(), text: '{'.to_owned() },
		Asset{ id: 'fr.json'.to_owned(), text: '["Refresh"]'.to_owned() },
		Asset{ id: 'fr.json'.to_owned(), text: '{"Refresh":3}'.to_owned() },
		Asset{ id: 'fr.json'.to_owned(), text: '{"Refresh":{"a":"b"}}'.to_owned() },
		Asset{ id: 'french!.json'.to_owned(), text: '{}'.to_owned() }] {
		root, pkg := package_with_catalogs(&[file.clone()])
		if _ := validate_json(&pkg, 'locales', '{}') { panic('invalid catalog accepted') }
		os.rmdir_all(root) or { panic(err) }
	}
}

fn test_schema_numeric_width_and_collection_limits() {
	s := parsed('{"properties":{"integer":{"type":"integer"},"number":{"type":"number"},"text":{"type":"string"},"list":{"type":"array","items":{"type":"string"}}}}')
	for value in ['-9223372036854775808', '9223372036854775807', '18446744073709551615'] {
		assert accepted(&s[0], value.clone())
	}
	for value in ['-9223372036854775809', '18446744073709551616', '-0', '1.0', '1e0', 'true', 'null'] {
		assert !accepted(&s[0], value.clone())
	}
	for value in ['-0', '1.0', '1e0', '1e308'] {
		assert accepted(&s[1], value.clone())
	}
	for value in ['1e309', '-1e309', 'NaN', 'Infinity', '01', '+1'] {
		assert !accepted(&s[1], value.clone())
	}
	boundary := 'x'.repeat(64 << 10)
	assert accepted(&s[2], quoted(&boundary))
	too_long := boundary + 'x'
	assert !accepted(&s[2], quoted(&too_long))
	list := []string{len: 1000, init: '"x"'.to_owned()}
	assert accepted(&s[3], json_array(&list))
	assert !accepted(&s[3], '[' + list.join(',') + ',"x"]')
	assert schema_rejected('{"properties":{"x":{"type":"integer","default":18446744073709551616}}}')
}

fn test_json_surrogate_pairs_are_validated_before_decoding() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	os.mkdir_all(os.join_path(root, 'locales')) or { panic(err) }
	pkg := fixture_package(&root, 18)
	for escaped in [r'\uD800', r'\uDC00', r'\uD800\u0041', r'\uD800\uE000', r'\uDBFF\uFFFF'] {
		raw := '{"id":"bad","text":"${escaped}"}'
		reject(&pkg, 'statusBar', raw.clone(), 'surrogate')
		os.write_file(os.join_path(root, 'locales', 'en.json'), '{"key":"${escaped}"}') or { panic(err) }
		reject(&pkg, 'locales', '{}', 'surrogate')
	}
	valid := r'{"id":"good","text":"\uD83D\uDE00"}'.to_owned()
	out := validate_json(&pkg, 'statusBar', valid.clone()) or { panic(err) }
	assert out.label == '😀'
	os.write_file(os.join_path(root, 'locales', 'en.json'), r'{"key":"\uD83D\uDE00"}') or { panic(err) }
	catalog := validate_json(&pkg, 'locales', '{}') or { panic(err) }
	assert catalog.assets.len == 1
}

fn test_declaration_wire_strictness_and_serialization_defaults() {
	root := '/unused'.to_owned()
	pkg := fixture_package(&root, 18)
	for raw in ['{"id":"x","text":"ok","unknown":true}', '{"id":"x","id":"y","text":"ok"}',
		'{"id":null,"text":"ok"}', '{"id":"x","text":"ok","priority":4294967296}',
		'{"id":"x","text":"ok","priority":1.0}'] {
		if _ := validate_json(&pkg, 'statusBar', raw.clone()) {
			panic('invalid typed declaration accepted')
		}
	}
	out := validate_json(&pkg, 'statusBar', '{"id":"x","text":"ok","tooltip":null}') or { panic(err) }
	assert result_field(&out, 'align') == '"right"'
	assert result_field(&out, 'priority') == '0'
	fields := raw_object(&out.json) or { panic(err) }
	assert !has_field(&fields, 'tooltip') && !has_field(&fields, 'command')
	s := parsed('{"properties":{"x":{"type":"string","example":{"text":"demo","style":"string","unknown":true}}}}')
	assert s[0].example != none
	duplicate := parsed('{"properties":{"x":{"type":"string","example":{"text":"a","text":"b","style":"string"}}}}')
	example := duplicate[0].example_copy() or { panic('missing example') }
	assert example.text == 'b'
}

fn test_schema_ignored_metadata_retains_serde_ignored_any_behavior() {
	for extra in [r'"\uD800"', r'{"nested":["\uDC00"]}', '1e999'] {
		fields := parsed('{"metadata":${extra},"properties":{"x":{"type":"string"}}}')
		assert fields.len == 1 && fields[0].key == 'x'
	}
	for extra in [r'"\uD80X"', r'"\q"', '[1,]'] {
		assert schema_rejected('{"metadata":${extra},"properties":{"x":{"type":"string"}}}')
	}
	assert schema_rejected(r'{"properties":{"x":{"type":"string","metadata":"\uD800"}}}')
	assert schema_rejected(r'{"properties":{"x":{"type":"string","example":{"text":"x","style":"string","metadata":"\uD800"}}}}')
}

fn test_asset_revision_and_template_file_rules() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	os.write_file(os.join_path(root, 'icon.svg'), '<svg/>') or { panic(err) }
	os.write_file(os.join_path(root, 'dark.svg'), '<svg id="dark"/>') or { panic(err) }
	os.write_file(os.join_path(root, 'body.txt'), r'Hello ${NAME}') or { panic(err) }
	pkg := fixture_package(&root, 18)
	icon := validate_json(&pkg, 'fileIcons', '{"id":"sample","icon":"icon.svg","iconDark":"dark.svg","patterns":["*.x"]}') or { panic(err) }
	assert icon.files == ['icon.svg', 'dark.svg']
	assert icon.assets.map(it.id) == ['fileIcon/sample/light', 'fileIcon/sample/dark']
	assert result_field(&icon, 'dark') == 'true'
	os.write_file(os.join_path(root, 'icon.svg'), '<svg id="changed"/>') or { panic(err) }
	changed := validate_json(&pkg, 'fileIcons', '{"id":"sample","icon":"icon.svg","iconDark":"dark.svg","patterns":["*.x"]}') or { panic(err) }
	assert result_field(&icon, 'revision') != result_field(&changed, 'revision')
	template := validate_json(&pkg, 'fileTemplates', '{"id":"sample","name":"Sample","path":"body.txt","extension":"..md","fileName":"README.md","variables":[{"name":"author","prompt":"Author"}]}') or { panic(err) }
	assert template.files == ['body.txt']
	assert result_field(&template, 'extension') == '"md"'
	for filename in ['CON', 'nul.txt', 'COM1.md', 'foo.', '../escape', 'name:stream', ' trailing',
		'trailing '] {
		reject(&pkg, 'fileTemplates', '{"id":"sample","name":"Sample","path":"body.txt","extension":"md","fileName":${quoted(&filename)}}', 'safe single file name')
	}
	for name in ['NAME', '1bad', 'bad-name'] {
		reject(&pkg, 'fileTemplates', '{"id":"sample","name":"Sample","path":"body.txt","extension":"md","variables":[{"name":${quoted(&name)},"prompt":"Value"}]}', 'invalid, reserved or duplicate')
	}
	oversize := 'x'.repeat((256 << 10) + 1)
	os.write_file(os.join_path(root, 'body.txt'), oversize) or { panic(err) }
	too_large := '{"id":"sample","name":"Sample","path":"body.txt","extension":"md"}'.to_owned()
	reject(&pkg, 'fileTemplates', too_large.clone(), 'larger than 256 KiB')
}

fn test_package_file_boundaries_and_exact_api_admissions() {
	root := fixture_root()
	defer { os.rmdir_all(root) or {} }
	mut pkg := fixture_package(&root, 18)
	for path in ['', '.', './web/index.html', '../outside', '/etc/passwd', 'web/../web/index.html'] {
		if _ := pkg.read_text(&path) { panic('invalid package path accepted') }
	}
	pkg.admitted_api_minors = [u64(3), 18]
	reject(&pkg, 'menus', '{"menu":"editor.title","command":"check"}', '1.4')
	pkg.admitted_api_minors = []u64{}
	_ := validate_json(&pkg, 'menus', '{"menu":"editor.title","command":"check"}') or { panic(err) }
	pkg.legacy = true
	reject(&pkg, 'menus', '{"menu":"editor.title","command":"check"}', '1.4')
}
