module lspmanager

import os
import rand
import x.json2

fn wire(raw string) json2.Any {
	return json2.decode[json2.Any](raw) or { panic(err) }
}

fn convert_test_pos(line int, col int) Pos {
	return Pos{ line: line, col: col }
}

fn span(line int, start int, end int) Range {
	return Range{ start: convert_test_pos(line, start), end: convert_test_pos(line, end) }
}

fn test_code_action_diagnostics_use_ide_coordinates_and_round_trip_for_resolve() {
	path := '/go.mod'
	name := 'gopls'
	mut conv := new_conv(.utf8, fn (_ &string) ?string { return '😀 dependency' })
	raw := wire('{"range":{"start":{"line":0,"character":5},"end":{"line":0,"character":15}},"message":"unused","severity":2,"code":123,"source":"go mod tidy","data":{"fix":"remove"}}')
	incoming := obj({
		'title':       json2.Any('Remove dependency')
		'diagnostics': arr([j_clone(&raw)])
	})
	action := code_action(mut conv, &path, &incoming, 1, &name)
	converted := array_field(&action, 'diagnostics')
	expected := diagnostic(mut conv, &path, &raw, &name)
	assert converted == [expected]
	assert range_in(&converted[0], 'range') == span(0, 3, 13)
	assert txt(&converted[0], 'code') == '123'
	serial := wire(action.str())
	back := lsp_code_action(&serial)
	assert array_field(&back, 'diagnostics') == [j_clone(&raw)]
	empty := wire('{}')
	resolved := merge_code_action(mut conv, &serial, &empty)
	back_again := lsp_code_action(&resolved)
	assert array_field(&back_again, 'diagnostics') == [j_clone(&raw)]
	assert array_field(&resolved, 'diagnostics').len == 1
}

fn test_code_actions_without_diagnostics_keep_them_absent_for_resolve() {
	mut conv := utf16_conv()
	path := '/a'
	server := 'srv'
	for input in ['{"title":"Fix"}', '{"title":"Fix","command":"fix"}'] {
		raw := wire(input.clone())
		action := code_action(mut conv, &path, &raw, 1, &server)
		assert array_field(&action, 'diagnostics').len == 0
		back := lsp_code_action(&action)
		assert j_get(&back, 'diagnostics') == none
	}
	input := wire('{"title":"Fix","diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":0}},"message":"problem"}]}')
	action := code_action(mut conv, &path, &input, 1, &server)
	diagnostics := array_field(&action, 'diagnostics')
	assert diagnostics.len == 1
	assert txt(&diagnostics[0], 'source') == 'srv'
}

fn rename_test_edit(line int, col int, value string) json2.Any {
	return obj({
		'range':   ide_range_json(span(line, col, col + 5))
		'newText': json2.Any(value)
	})
}

fn test_merged_rename_edits_keep_the_first_servers_ones() {
	path := '/a.ts'
	template := '/a.html'
	first := obj({
		'files': arr([file_text_edits(&path, [
			rename_test_edit(3, 2, 'items: entries'),
			rename_test_edit(9, 4, 'entries'),
		], j_null())])
	})
	second := obj({
		'files': arr([
			file_text_edits(&path, [rename_test_edit(9, 4, 'entries'),
				rename_test_edit(3, 2, 'entries'), rename_test_edit(1, 14, 'entries')], j_null()),
			file_text_edits(&template, [rename_test_edit(0, 7, 'entries')], j_null()),
		])
	})
	merged := merge_workspace_edit(&first, &second)
	files := array_field(&merged, 'files')
	assert files.len == 2
	edits := array_field(&files[0], 'edits')
	assert edits == [rename_test_edit(1, 14, 'entries'), rename_test_edit(3, 2, 'items: entries'),
		rename_test_edit(9, 4, 'entries')]
	assert txt(&files[1], 'path') == template
}

fn test_snippet_text_takes_placeholder_defaults() {
	call := r'foo(${1:a}, $2)$0'
	nested := r'${1:outer ${2:inner}} \$x ${3|one,two|}${TM_FILENAME}'
	plain := 'plain'
	assert snippet_text(&call) == 'foo(a, )'
	assert snippet_text(&nested) == 'outer inner \$x one'
	assert snippet_text(&plain) == plain
}

fn test_inline_completion_shapes() {
	mut conv := utf16_conv()
	path := '/a.rs'
	list := wire('[{"insertText":"x"}]')
	assert inline_completion_items(mut conv, &path, &list, 1).len == 1
	null := j_null()
	assert inline_completion_items(mut conv, &path, &null, 1).len == 0
	invalid := wire('{"items":[{"label":"no text"}]}')
	assert inline_completion_items(mut conv, &path, &invalid, 1).len == 0
	snippet := wire(r'{"items":[{"insertText":{"kind":"snippet","value":"f(${1:x})$0"}},{"insertText":""}]}')
	converted := inline_completion_items(mut conv, &path, &snippet, 1)
	assert converted.len == 1
	assert txt(&converted[0], 'insertText') == 'f(x)'
}

fn test_type_hierarchy_items_accept_tag_arrays() {
	raw := wire('{"name":"Base","kind":5,"tags":[1],"uri":"file:///p/Base.java","range":{"start":{"line":2,"character":13},"end":{"line":2,"character":16}},"selectionRange":{"start":{"line":2,"character":13},"end":{"line":2,"character":16}},"data":{"element":"=x"}}')
	item := type_item_from_json(&raw) or { panic('invalid hierarchy item') }
	assert txt(&item, 'name') == 'Base'
	assert !j_has(&item, 'tags')
	invalid := wire('{"name":"x"}')
	assert type_item_from_json(&invalid) == none
}

fn test_locations_keep_virtual_targets() {
	mut conv := utf16_conv()
	jdt := 'jdt://contents/a.jar/p/C.class?=x/%5C/a.jar%3Cp%28C.class'
	r := range_json(span(1, 2, 5))
	links := arr([obj({
		'targetUri':            json2.Any(jdt.clone())
		'targetSelectionRange': j_clone(&r)
	})])
	locations := goto_response(mut conv, &links)
	assert locations == [Location{ path: jdt.clone(), range: span(1, 2, 5), uri: jdt.clone() }]
}

fn test_virtual_hierarchy_and_document_symbols() {
	mut conv := utf16_conv()
	uri := 'jdt://contents/a.jar/p/C.class'
	range := range_json(span(1, 2, 5))
	node := obj({
		'uri':            json2.Any(uri.clone())
		'name':           json2.Any('C')
		'kind':           json2.Any(5)
		'range':          j_clone(&range)
		'selectionRange': j_clone(&range)
	})
	hierarchy := type_item(mut conv, &node) or { panic('missing hierarchy item') }
	assert txt(&hierarchy, 'path') == uri
	assert txt(&hierarchy, 'uri') == uri
	flat := arr([obj({
		'name':     json2.Any('C')
		'kind':     json2.Any(5)
		'location': obj({
			'uri':   json2.Any(uri.clone())
			'range': j_clone(&range)
		})
	})])
	assert document_symbols(mut conv, &uri, &flat).len == 1
}

fn test_completion_with_defaults_and_insert_replace() {
	input := wire(r'{
		"isIncomplete":true,
		"itemDefaults":{"editRange":{
			"insert":{"start":{"line":0,"character":4},"end":{"line":0,"character":6}},
			"replace":{"start":{"line":0,"character":4},"end":{"line":0,"character":9}}},
			"insertTextFormat":2,"data":{"k":1}},
		"items":[
			{"label":"println!","kind":3,"insertText":"println!($0)","labelDetails":{"detail":"(…)","description":"std"}},
			{"label":"bad","kind":"not-a-number"},
			{"label":"x","textEdit":{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"newText":"xx"},
			 "insertTextFormat":1,"tags":[1],"data":{"own":true}}]}')
	incomplete, items := parse_completion_response(&input)
	assert incomplete && items.len == 2
	mut conv := utf16_conv()
	path := '/a.rs'
	a := completion_item(mut conv, &path, &items[0], 1)
	assert txt(&a, 'insertText') == r'println!($0)'
	assert j_flag(&a, 'isSnippet')
	assert txt(&a, 'labelDetail') == '(…)'
	assert txt(&a, 'labelDescription') == 'std'
	assert txt(&a, 'detail') == 'std'
	assert txt(&a, 'kind') == 'function'
	assert range_in(&a, 'replaceRange') == span(0, 4, 6)
	assert range_in(&a, 'replaceRangeTab') == span(0, 4, 9)
	assert j_ptr(&a, '/data/k') != none
	b := completion_item(mut conv, &path, &items[1], 1)
	assert txt(&b, 'insertText') == 'xx'
	assert !j_flag(&b, 'isSnippet') && j_flag(&b, 'deprecated')
	assert !j_has(&b, 'replaceRangeTab')
	assert j_ptr(&b, '/data/own') != none
	text := 'let printl'
	back := lsp_completion_item(&text, .utf16, &a)
	edit := field(&back, 'textEdit')
	assert range_in(&edit, 'insert') == span(0, 4, 6)
	assert range_in(&edit, 'replace') == span(0, 4, 9)
	details := field(&back, 'labelDetails')
	assert txt(&details, 'detail') == '(…)'
	assert txt(&details, 'description') == 'std'
	resolved := wire('{"label":"println!","documentation":"resolved"}')
	mut result := j_object(&a)
	overlay_completion(mut conv, &path, mut result, &resolved, false)
	merged := obj(result)
	assert range_in(&merged, 'replaceRangeTab') == span(0, 4, 9)
	docs := field(&merged, 'documentation')
	assert txt(&docs, 'value') == 'resolved'
}

fn test_jdtls_completion_defaults_preserve_prefix_range_and_edit_text() {
	for end in [19, 24] {
		range := range_json(span(2, 19, end))
		edit_range := obj({
			'insert':  j_clone(&range)
			'replace': j_clone(&range)
		})
		item := wire(r'{"label":"print","labelDetails":{"detail":"(Object obj)","description":"void"},
			"kind":2,"detail":"PrintStream.print(Object obj) : void","filterText":"print(Object obj) : void",
			"insertText":"print","textEditText":"print(${0});","data":{"pid":"0","rid":"0"}}')
		input := obj({
			'itemDefaults': obj({
				'editRange':        j_clone(&edit_range)
				'insertTextFormat': json2.Any(2)
			})
			'items':        arr([j_clone(&item)])
		})
		_, items := parse_completion_response(&input)
		mut conv := utf16_conv()
		path := '/Main.java'
		converted := completion_item(mut conv, &path, &items[0], 1)
		assert range_in(&converted, 'replaceRange') == span(2, 19, end)
		assert !j_has(&converted, 'replaceRangeTab')
		assert txt(&converted, 'labelDetail') == '(Object obj)'
		assert txt(&converted, 'labelDescription') == 'void'
		assert txt(&converted, 'detail') == 'PrintStream.print(Object obj) : void'
		assert txt(&converted, 'filterText') == 'print(Object obj) : void'
		assert txt(&converted, 'insertText') == r'print(${0});'
		assert j_flag(&converted, 'isSnippet')
	}
}

fn test_hover_normalisation() {
	mut c := utf16_conv()
	path := '/a'
	raw := wire('{"contents":["plain *md*",{"language":"rust","value":"fn f()"}]}')
	h := hover(mut c, &path, &raw)
	contents := field(&h, 'contents')
	assert txt(&contents, 'kind') == 'markdown'
	assert txt(&contents, 'value') == 'plain *md*\n\n```rust\nfn f()\n```'
	empty := wire('{"contents":{"kind":"markdown","value":" "}}')
	assert hover(mut c, &path, &empty) == j_null()
}

fn test_signature_parameters() {
	raw := wire('{"signatures":[{"label":"fn f(a: i32, b: 😀)","parameters":[{"label":"a: i32"},{"label":"b: 😀"}],"activeParameter":1},{"label":"g(x)","parameters":[{"label":[2,3]}]}],"activeSignature":0}')
	s := signature_help(.utf16, &raw)
	signatures := array_field(&s, 'signatures')
	assert array_field(&signatures[0], 'parameters') == [
		arr([json2.Any(5), json2.Any(11)]),
		arr([json2.Any(13), json2.Any(18)]),
	]
	assert array_field(&signatures[1], 'parameters') == [arr([json2.Any(2), json2.Any(3)])]
	assert numeric_field(&s, 'activeParameter') == 1
}

fn test_location_links_use_target_selection_range() {
	mut c := utf16_conv()
	raw := wire('[{"targetUri":"file:///x/a.rs","targetRange":{"start":{"line":1,"character":0},"end":{"line":5,"character":1}},"targetSelectionRange":{"start":{"line":1,"character":3},"end":{"line":1,"character":7}}}]')
	locations := goto_response(mut c, &raw)
	assert locations.len == 1
	assert locations[0].range == span(1, 3, 7)
	assert locations[0].path == os.from_slash('/x/a.rs')
}

fn symbol_fixture(name string, kind int, start int, end int) json2.Any {
	return obj({
		'name':     json2.Any(name)
		'kind':     json2.Any(kind)
		'location': obj({
			'uri':   json2.Any('file:///a.ts')
			'range': range_json(Range{ start: convert_test_pos(start, 0), end: convert_test_pos(end, 0) })
		})
	})
}

fn test_flat_symbols_nest_by_range() {
	mut c := utf16_conv()
	path := os.from_slash('/a.ts')
	raw := arr([symbol_fixture('m', 6, 2, 3), symbol_fixture('C', 5, 1, 9),
		symbol_fixture('f', 12, 10, 12), symbol_fixture('n', 6, 4, 5)])
	out := document_symbols(mut c, &path, &raw)
	assert out.len == 2
	assert txt(&out[0], 'name') == 'C'
	assert txt(&out[0], 'kind') == 'class'
	assert array_field(&out[0], 'children').map(txt(&it, 'name')) == ['m', 'n']
	assert txt(&out[1], 'name') == 'f'
}

fn converter_fixture_dir() string {
	dir := os.join_path(os.temp_dir(), 'lsp-convert-${rand.uuid_v4()}')
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

fn converter_test_uri(path &string) string {
	$if windows {
		return 'file:///${path.replace('\\', '/')}'
	} $else {
		return 'file://${*path}'
	}
}

fn test_workspace_edit_leaves_out_operations_their_ignore_options_make_no_ops() {
	mut c := utf16_conv()
	dir := converter_fixture_dir()
	defer { os.rmdir_all(dir) or {} }
	existing := os.join_path(dir, 'e.ts')
	os.write_file(existing, '')!
	missing := os.join_path(dir, 'm.ts')
	gone := os.join_path(dir, 'gone.ts')
	e := converter_test_uri(&existing)
	m := converter_test_uri(&missing)
	g := converter_test_uri(&gone)
	input := wire('{"documentChanges":[
		{"kind":"create","uri":"${e}","options":{"ignoreIfExists":true}},
		{"kind":"create","uri":"${m}","options":{"ignoreIfExists":true}},
		{"kind":"rename","oldUri":"${m}","newUri":"${e}","options":{"ignoreIfExists":true}},
		{"kind":"delete","uri":"${g}","options":{"ignoreIfNotExists":true}},
		{"kind":"delete","uri":"${e}","options":{"ignoreIfNotExists":true}}]}')
	edit := workspace_edit(mut c, &input)
	files := array_field(&edit, 'files')
	assert files.len == 2
	assert txt(&files[0], 'kind') == 'create' && txt(&files[0], 'path') == missing
	assert txt(&files[1], 'kind') == 'delete' && txt(&files[1], 'path') == existing
}

fn test_workspace_edit_document_changes() {
	mut c := utf16_conv()
	input := wire('{"documentChanges":[
		{"kind":"create","uri":"file:///n.rs","options":{"overwrite":true}},
		{"textDocument":{"uri":"file:///n.rs","version":null},"edits":[
			{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":0}},"newText":"x"},
			{"range":{"start":{"line":1,"character":0},"end":{"line":1,"character":0}},"newText":"y","annotationId":"a"}]},
		{"kind":"rename","oldUri":"file:///a.rs","newUri":"file:///b.rs"},
		{"kind":"delete","uri":"file:///d","options":{"recursive":true}}]}')
	edit := workspace_edit(mut c, &input)
	files := array_field(&edit, 'files')
	assert files.len == 4
	assert j_flag(&files[0], 'overwrite') && txt(&files[0], 'path') == os.from_slash('/n.rs')
	assert array_field(&files[1], 'edits').map(txt(&it, 'newText')) == ['x', 'y']
	assert txt(&files[2], 'from') == os.from_slash('/a.rs')
	assert txt(&files[2], 'to') == os.from_slash('/b.rs')
	assert j_flag(&files[3], 'recursive')
	changes := wire('{"changes":{"file:///z.rs":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"newText":"q"}]}}')
	edit_map := workspace_edit(mut c, &changes)
	mapped := array_field(&edit_map, 'files')
	assert array_field(&mapped[0], 'edits').map(txt(&it, 'newText')) == ['q']
}

fn versioned_edit(version string) json2.Any {
	return wire('{"documentChanges":[{"textDocument":{"uri":"file:///a.rs","version":${version}},"edits":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"newText":"x"}]}]}')
}

fn test_workspace_edits_preserve_document_versions_and_merge_guards() {
	mut c := utf16_conv()
	original := versioned_edit('7')
	unversioned := versioned_edit('null')
	conflict := versioned_edit('8')
	edit := workspace_edit(mut c, &original)
	second := workspace_edit(mut c, &unversioned)
	third := workspace_edit(mut c, &conflict)
	merged := merge_workspace_edit(&edit, &second)
	files := array_field(&merged, 'files')
	assert files.len == 1
	assert numeric_field(&files[0], 'version') == 7
	final := merge_workspace_edit(&merged, &third)
	result := array_field(&final, 'files')
	assert result.len == 2
	assert numeric_field(&result[1], 'version') == 8
}

fn test_semantic_token_decoding() {
	data := [i64(1), 2, 3, 0, 1, 0, 5, 2, 1, 0, 2, 0, 4, 2, 3]
	assert decode_semantic_tokens(&data, .utf16, none) == [u32(1), 2, 3, 0, 1, 1, 7, 2, 1, 0, 3,
		0, 4, 2, 3]
	utf8_data := [i64(0), 4, 2, 0, 0]
	assert decode_semantic_tokens(&utf8_data, .utf8, '😀ab') == [u32(0), 2, 2, 0, 0]
	utf32_data := [i64(0), 1, 2, 0, 0]
	assert decode_semantic_tokens(&utf32_data, .utf32, '😀ab') == [u32(0), 2, 2, 0, 0]
}

fn test_semantic_tokens_out_of_order() {
	data := [
		i64(0),
		8,
		4,
		0,
		0,
		2,
		7,
		4,
		0,
		4096,
		0,
		5,
		4,
		0,
		4096,
		0,
		5,
		9,
		1,
		5184,
		2,
		0,
		6,
		11,
		0,
		0,
		7,
		5,
		11,
		0,
		0,
		6,
		5,
		1,
		1104,
		0,
		6,
		1,
		6,
		16,
		0,
		10,
		6,
		1,
		65,
		0,
		-8,
		7,
		11,
		0,
		1,
		8,
		9,
		1,
		1088,
		0,
		10,
		1,
		6,
		2048,
		-1,
		37,
		7,
		11,
		0,
		1,
		8,
		9,
		1,
		1088,
		0,
		10,
		1,
		6,
		2048,
		1,
		4,
		7,
		11,
		0,
		0,
		12,
		5,
		8,
		144,
		2,
		9,
		1,
		7,
		1040,
		1,
		8,
		5,
		8,
		128,
	]
	out := decode_semantic_tokens(&data, .utf16, none)
	mut positions := []u32{}
	for i := 0; i < out.len; i += 5 {
		positions << out[i]
		positions << out[i + 1]
	}
	assert positions == [u32(0), 8, 2, 7, 2, 12, 2, 17, 4, 0, 4, 7, 4, 13, 4, 19, 4, 21, 4, 29,
		4, 37, 5, 8, 5, 18, 6, 4, 6, 16, 8, 9, 9, 8]
	negative := [i64(0), -1, 2, 0, 0, 0, 5, 1, 0, 0]
	assert decode_semantic_tokens(&negative, .utf16, none) == [u32(0), 4, 1, 0, 0]
}

fn test_diagnostics_mapping() {
	mut c := utf16_conv()
	path := '/a'
	server := 'srv'
	raw := wire('{"range":{"start":{"line":0,"character":1},"end":{"line":0,"character":2}},"severity":2,"code":42,"message":"unused","tags":[1,2]}')
	d := diagnostic(mut c, &path, &raw, &server)
	assert txt(&d, 'severity') == 'warning'
	assert txt(&d, 'code') == '42'
	assert txt(&d, 'source') == server
	assert j_flag(&d, 'unnecessary') && j_flag(&d, 'deprecated')
}

fn test_utf8_conversion_uses_lookup() {
	path := '/a'
	mut conv := new_conv(.utf8, fn (_ &string) ?string { return 'é = 1' })
	assert conv.pos(&path, convert_test_pos(0, 2)) == convert_test_pos(0, 1)
	assert conv.pos(&path, convert_test_pos(0, 1)) == convert_test_pos(0, 0)
	assert conv.pos(&path, convert_test_pos(0, 100)) == convert_test_pos(0, 5)
	text := 'é = 1'
	out := lsp_range(&text, .utf8, span(0, 1, 4))
	assert json_range(&out) == span(0, 2, 5)
}

fn test_inlay_label_parts_join() {
	mut c := utf16_conv()
	path := '/a'
	raw := wire('{"position":{"line":0,"character":3},"label":[{"value":": "},{"value":"Vec<u8>"}],"kind":1,"paddingLeft":true}')
	hint := inlay_hint(mut c, &path, &raw)
	assert txt(&hint, 'label') == ': Vec<u8>'
	assert txt(&hint, 'kind') == 'type'
	assert j_flag(&hint, 'paddingLeft') && !j_flag(&hint, 'paddingRight')
	parts := array_field(&hint, 'parts')
	assert parts.len == 2 && parts.all(!j_has(&it, 'location'))
	assert array_field(&hint, 'textEdits').len == 0
}

fn test_inlay_text_edits_carry_over() {
	mut c := utf16_conv()
	path := '/a'
	raw := wire(r'{"position":{"line":2,"character":5},"label":": Any","kind":1,"textEdits":[
		{"range":{"start":{"line":2,"character":5},"end":{"line":2,"character":5}},"newText":": Any"},
		{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":0}},"newText":"from typing import Any\n"}]}')
	hint := inlay_hint(mut c, &path, &raw)
	edits := array_field(&hint, 'textEdits')
	assert edits.len == 2
	assert range_in(&edits[0], 'range') == span(2, 5, 5)
	assert txt(&edits[0], 'newText') == ': Any'
	assert range_in(&edits[1], 'range') == span(0, 0, 0)
	assert txt(&edits[1], 'newText') == 'from typing import Any\n'
}

fn test_inlay_label_parts_keep_locations() {
	mut c := utf16_conv()
	path := '/a'
	raw := wire('{"position":{"line":0,"character":3},"label":[{"value":": "},{"value":"Foo","tooltip":"struct Foo","location":{"uri":"file:///p/foo.rs","range":{"start":{"line":4,"character":7},"end":{"line":4,"character":10}}}}]}')
	hint := inlay_hint(mut c, &path, &raw)
	assert txt(&hint, 'label') == ': Foo'
	parts := array_field(&hint, 'parts')
	assert txt(&parts[1], 'value') == 'Foo'
	assert txt(&parts[1], 'tooltip') == 'struct Foo'
	location := field(&parts[1], 'location')
	assert txt(&location, 'path') == os.from_slash('/p/foo.rs')
	assert range_in(&location, 'range').start == convert_test_pos(4, 7)
	assert txt(&hint, 'kind') == 'other'
}

fn test_document_colors_keep_their_server_and_clamp_components() {
	mut c := utf16_conv()
	path := '/p/a.html'
	raw := wire('{"range":{"start":{"line":2,"character":14},"end":{"line":2,"character":24}},"color":{"red":0.937,"green":0.267,"blue":0.267,"alpha":1.5}}')
	color := document_color(mut c, &path, 3, &raw)
	assert range_in(&color, 'range') == span(2, 14, 24)
	assert numeric_value(&color, 'red') == f64(f32(0.937))
	assert numeric_value(&color, 'alpha') == 1
	assert numeric_field(&color, 'server') == 3
}

fn numeric_value(value &json2.Any, key string) f64 {
	raw := field(value, key)
	return j_number(&raw) or { 0 }
}

fn test_color_presentations_replace_the_color_unless_the_server_gives_an_edit() {
	mut c := utf16_conv()
	path := '/p/a.css'
	color := span(0, 7, 10)
	raw := wire('{"label":"#00ff00"}')
	plain := color_presentation(mut c, &path, color, &raw)
	assert txt(&plain, 'label') == '#00ff00'
	edits := array_field(&plain, 'edits')
	assert edits.len == 1 && txt(&edits[0], 'newText') == '#00ff00'
	assert range_in(&edits[0], 'range') == color
	written := wire('{"label":"rgb(0 255 0)","textEdit":{"range":{"start":{"line":0,"character":7},"end":{"line":0,"character":10}},"newText":"rgb(0 255 0)"},"additionalTextEdits":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":0}},"newText":"/* x */"}]}')
	formatted := color_presentation(mut c, &path, color, &written)
	changed := array_field(&formatted, 'edits')
	assert changed.map(txt(&it, 'newText')) == ['rgb(0 255 0)', '/* x */']
	assert range_in(&changed[1], 'range') == span(0, 0, 0)
}

fn test_document_links_split_file_targets_and_urls() {
	mut c := utf16_conv()
	path := '/p/index.html'
	raw := wire('{"range":{"start":{"line":0,"character":6},"end":{"line":0,"character":15}},"target":"file:///p/a%20b.md#L12"}')
	file := document_link(mut c, &path, &raw) or { panic('missing file link') }
	assert txt(&file, 'path') == os.from_slash('/p/a b.md')
	assert txt(&file, 'fragment') == 'L12'
	assert range_in(&file, 'range') == span(0, 6, 15)
	target := wire('{"target":"https://example.com/#top"}')
	web := document_link(mut c, &path, &target) or { panic('missing web link') }
	assert !j_has(&web, 'path') && !j_has(&web, 'fragment')
	assert txt(&web, 'url') == 'https://example.com/#top'
	missing := wire('{"target":null}')
	assert document_link(mut c, &path, &missing) == none
}

fn test_references_to_a_file_and_its_symlink_are_one_location() {
	$if !windows {
		dir := converter_fixture_dir()
		defer { os.rmdir_all(dir) or {} }
		real := os.join_path(dir, 'main.cpp')
		alias := os.join_path(dir, 'alias.cpp')
		os.write_file(real, 'add()')!
		os.symlink(real, alias)!
		mut locations := [Location{ path: real.clone(), range: span(0, 0, 3) },
			Location{ path: alias.clone(), range: span(0, 0, 3) }]
		dedup_locations(mut locations)
		assert locations.len == 1 && locations[0].path == os.real_path(real)
	}
}

fn test_converter_location_and_edit_mappers_are_applied() {
	mut c := utf16_conv()
	c.with_injections(fn (_ Location) ?Location {
		return none
	}, fn (mut edit json2.Any) {
		j_put(mut edit, 'preconditions', arr([obj({
			'path': json2.Any('/a.rs')
			'hash': json2.Any('snapshot')
		})]))
	})
	uri := 'jdt://contents/a.jar/p/C.class'
	assert c.location(&uri, span(0, 0, 3)) == none
	raw := wire('{"changes":{"file:///a.rs":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"newText":"x"}]}}')
	edit := workspace_edit(mut c, &raw)
	assert array_field(&edit, 'files').len == 1
	guards := array_field(&edit, 'preconditions')
	assert guards.len == 1 && txt(&guards[0], 'hash') == 'snapshot'
}
