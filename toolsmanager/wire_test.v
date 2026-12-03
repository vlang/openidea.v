module toolsmanager

import json2
import math
import toolregistry

// These fixtures are the serde names/shapes declared by rank 31 and its
// imported ToolKind. Compare decoded JSON because object order is immaterial.
fn assert_wire(actual string, expected string) {
	left := json2.decode[json2.Any](actual) or { panic(err) }
	right := json2.decode[json2.Any](expected) or { panic(err) }
	assert left == right
}

fn test_status_and_kind_serde_names() {
	assert tool_status_name(.installed) == 'installed'
	assert tool_status_name(.on_path) == 'onPath'
	assert tool_status_name(.custom) == 'custom'
	assert tool_status_name(.missing) == 'missing'
	kinds := [toolregistry.ToolKind.language_server, .debugger, .plugin, .formatter, .cli]
	names := ['languageServer', 'debugger', 'plugin', 'formatter', 'cli']
	for index, kind in kinds {
		info := ToolInfo{ kind: kind }
		wire := json2.decode[map[string]json2.Any](tool_info_to_json(&info)) or { panic(err) }
		kind_value := wire['kind'] or { panic('missing kind') }
		assert kind_value == json2.Any(names[index].clone())
	}
}

fn test_complete_tool_info_wire_keeps_all_native_fields_and_borrowed_input() {
	info := ToolInfo{
		name:                           'sample'.to_owned()
		display_name:                   'Sample server'.to_owned()
		kind:                           .language_server
		command:                        'sample-ls'.to_owned()
		languages:                      ['Java', 'Kotlin']
		status:                         .on_path
		path:                           ['/tmp', 'tools', 'sample-ls'].join('/')
		version:                        ['1', '2', '3'].join('.')
		install_method:                 ['n', 'p', 'm'].join('')
		can_install:                    true
		unavailable_reason:             ['runtime', 'unavailable'].join(' ')
		can_uninstall:                  true
		install_hint:                   ['Install', 'the', 'runtime'].join(' ')
		homepage:                       ['https:', '', 'example.test', ''].join('/')
		custom_error:                   ['bad', 'path'].join(' ')
		default_args:                   ['--stdio', 'two words']
		default_initialization_options: ['{', '"enabled":true', '}'].join('')
		alternatives:                   ['sample', 'fallback']
		companion:                      true
	}
	expected := r'{"name":"sample","displayName":"Sample server","kind":"languageServer","command":"sample-ls","languages":["Java","Kotlin"],"status":"onPath","path":"/tmp/tools/sample-ls","version":"1.2.3","installMethod":"npm","canInstall":true,"unavailableReason":"runtime unavailable","canUninstall":true,"installHint":"Install the runtime","homepage":"https://example.test/","customError":"bad path","defaultArgs":["--stdio","two words"],"defaultInitializationOptions":"{\"enabled\":true}","alternatives":["sample","fallback"],"companion":true}'
	assert_wire(tool_info_to_json(&info), expected.clone())
	assert_wire(tool_info_to_json(&info), expected.clone())
	assert info.name == 'sample'
	assert info.languages == ['Java', 'Kotlin']
	assert info.default_args == ['--stdio', 'two words']
	assert (info.path or { panic('missing path') }) == '/tmp/tools/sample-ls'
	assert (info.version or { panic('missing version') }) == '1.2.3'
	assert (info.install_method or { panic('missing installer') }) == 'npm'
	assert (info.unavailable_reason or { panic('missing unavailable reason') }) == 'runtime unavailable'
	assert (info.install_hint or { panic('missing install hint') }) == 'Install the runtime'
	assert (info.homepage or { panic('missing homepage') }) == 'https://example.test/'
	assert (info.custom_error or { panic('missing custom error') }) == 'bad path'
	assert (info.default_initialization_options or { panic('missing initialization options') }) == '{"enabled":true}'
	assert info.alternatives == ['sample', 'fallback']
}

fn test_absent_tool_info_options_are_explicit_null() {
	info := ToolInfo{}
	assert_wire(tool_info_to_json(&info), '{"name":"","displayName":"","kind":"languageServer","command":"","languages":[],"status":"missing","path":null,"version":null,"installMethod":null,"canInstall":false,"unavailableReason":null,"canUninstall":false,"installHint":null,"homepage":null,"customError":null,"defaultArgs":[],"defaultInitializationOptions":null,"alternatives":[],"companion":false}')
}

fn test_line_event_contains_only_its_tag_and_escaped_text() {
	event := InstallEvent{
		kind:     .line
		text:     'quoted "text"\nnext\tline'.to_owned()
		fraction: 0.5
		message:  'unused'.to_owned()
	}
	assert_wire(install_event_to_json(&event), r'{"type":"line","text":"quoted \"text\"\nnext\tline"}')
	assert event.text == 'quoted "text"\nnext\tline'
}

fn test_progress_event_preserves_null_zero_fraction_and_variant_fields() {
	unknown := InstallEvent{ kind: .progress, text: 'unused', message: 'Downloading' }
	assert_wire(install_event_to_json(&unknown), '{"type":"progress","fraction":null,"message":"Downloading"}')
	zero := InstallEvent{ kind: .progress, fraction: 0.0, message: 'Starting' }
	assert_wire(install_event_to_json(&zero), '{"type":"progress","fraction":0,"message":"Starting"}')
	half := InstallEvent{ kind: .progress, fraction: 0.5, message: 'Halfway' }
	assert_wire(install_event_to_json(&half), '{"type":"progress","fraction":0.5,"message":"Halfway"}')
	for value in [math.nan(), math.inf(1), math.inf(-1)] {
		event := InstallEvent{ kind: .progress, fraction: value, message: 'Unknown' }
		assert_wire(install_event_to_json(&event), '{"type":"progress","fraction":null,"message":"Unknown"}')
	}
}

fn test_tool_update_wire_fields_are_exact() {
	update := ToolUpdate{ name: 'sample'.to_owned(), current: '1.0'.to_owned(), latest: '2.0-rc1'.to_owned() }
	assert_wire(tool_update_to_json(&update), '{"name":"sample","current":"1.0","latest":"2.0-rc1"}')
	assert update.current == '1.0'
}
