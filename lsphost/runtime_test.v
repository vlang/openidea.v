// vtest vflags: -ownership -no-skip-unused
module lsphost

import os
import rand
import time
import sync.arc
import lspmanager
import x.json2

fn fresh_root() string {
	root := os.join_path(os.vtmp_dir(), 'lsphost-' + rand.uuid_v4())
	os.mkdir_all(root.clone()) or { panic(err) }
	return os.real_path(root)
}

fn fixture_project(root &string, services Services) Project {
	return new_project(ProjectConfig{ root: root.clone(), window: 'main'.to_owned(), services: services, trusted: true }, lspmanager.new(root.clone(), []lspmanager.LanguageDefinition{}))
}

fn fixture_host(root &string, services Services) Host {
	h := new()
	h.add_project(fixture_project(root, services))
	return h
}

fn span(start int, end int) Range {
	return Range{ start: lspmanager.Pos{ line: 0, col: start }, end: lspmanager.Pos{ line: 0, col: end } }
}

fn loc(path string, line int) Location {
	return Location{ path: path, range: Range{ start: lspmanager.Pos{ line: line }, end: lspmanager.Pos{ line: line, col: 4 } } }
}

fn plugin_code_action(plugin &string, root &string, a PluginCodeAction) CodeAction {
	return plugin_code_action_in(plugin, [root.clone()], a)
}

fn action_stub() CodeAction { return CodeAction{ server: 7 } }

fn fixture_load_document(q &DocumentRequest) !DocumentReply {
	text := os.read_file(q.path.clone()) or { return err }
	return DocumentReply{ found: true, snapshot: Snapshot{ path: q.path.clone(), text: text.replace('\r\n', '\n').replace('\r', '\n'), large: text.len > q.limit } }
}

fn fixture_snapshot_document(q &DocumentRequest, _ &CancellationToken) !DocumentReply {
	match q.op {
		.load_file { return fixture_load_document(q) or { return err } }
		.prepare_edit { return DocumentReply{ edit: q.edit.clone() } }
		.apply_edit, .apply_agent_edit {
			apply_fixture_workspace(&q.edit) or { return err }
			return DocumentReply{}
		}
		.by_path { return DocumentReply{} }
		.language_of {
			return DocumentReply{ language: if q.path.ends_with('.py') { 'python' } else { 'text' } }
		}
		.language_name { return DocumentReply{ language: q.text.clone() } }
		.record_history, .undo, .redo { return DocumentReply{} }
		else { return failure(.not_found, 'fixture document not found') }
	}
}

struct EditAt {
	start int
	end   int
	index int
	text  string
}

fn apply_fixture_edits(text &string, edits &[]TextEdit) !string {
	mut offsets := []EditAt{}
	for index, e in edits {
		start := utf16_offset(text, Pos(e.range.start)) or { return error('invalid start') }
		end := utf16_offset(text, Pos(e.range.end)) or { return error('invalid end') }
		offsets << EditAt{ start: start, end: end, index: index, text: e.new_text.clone() }
	}
	offsets.sort_with_compare(fn (a &EditAt, b &EditAt) int {
		if a.start != b.start { return b.start - a.start }
		if a.end != b.end { return b.end - a.end }
		return b.index - a.index
	})
	mut result := text.clone()
	for e in offsets { result = result[..e.start] + e.text + result[e.end..] }
	return result
}

fn apply_fixture_workspace(edit &WorkspaceEdit) ! {
	for f in edit.files {
		match f.kind {
			.edit {
				text := os.read_file(f.path.clone()) or { return err }
				changed := apply_fixture_edits(&text, &f.edits) or { return err }
				os.write_file(f.path.clone(), changed) or { return err }
			}
			.create {
				if !f.overwrite && os.exists(f.path) { return error('exists') }
				os.mkdir_all(os.dir(f.path.clone())) or { return err }
				os.write_file(f.path.clone(), '') or { return err }
			}
			.rename { os.mv(f.from.clone(), f.to.clone()) or { return err } }
			.delete { os.rm(f.path.clone()) or { return err } }
		}
	}
}

fn offset_pos(text &string, offset int) lspmanager.Pos {
	mut line := 0
	mut col := 0
	for ch in text[..offset].runes() {
		if ch == `\n` {
			line++
			col = 0
		} else {
			col += if ch > 0xffff { 2 } else { 1 }
		}
	}
	return lspmanager.Pos{ line: line, col: col }
}

fn fixture_ruff(project &Project, q &ExternalRequest, _ &CancellationToken) !ExternalReply {
	if q.op != .python_import_edits { return failure(.unavailable, 'fixture external unavailable') }
	snap := project.snapshot(q.doc) or { return err }
	if snap.language != 'python' { return ExternalReply{} }
	executable := os.join_path(q.root.clone(), 'ruff')
	if !os.exists(executable) {
		return HostError{ kind: .unavailable, message: 'Ruff missing', missing_tool: true }
	}
	mut process := os.new_process(executable)
	process.set_args(['check', '--extend-select', 'I', '--fixable', 'I,F401'])
	process.set_redirect_stdio()
	stdin_path := os.join_path(q.root.clone(), 'ruff-input.txt')
	os.write_file(stdin_path.clone(), snap.text.clone()) or { return err }
	defer { os.rm(stdin_path.clone()) or {} }
	process.set_stdin_path(stdin_path.clone())
	process.run()
	output := process.stdout_slurp()
	process.wait()
	code := process.code
	process.close()
	if code != 0 { return failure(.protocol, 'fixture Ruff failed ${code}') }
	mut start := 0
	for start < snap.text.len && start < output.len && snap.text[start] == output[start] { start++ }
	mut end := snap.text.len
	mut out_end := output.len
	for end > start && out_end > start && snap.text[end - 1] == output[out_end - 1] {
		end--
		out_end--
	}
	return ExternalReply{ present: true, path: snap.path.clone(), edits: [TextEdit{ range: Range{ start: offset_pos(&snap.text, start), end: offset_pos(&snap.text, end) }, new_text: output[start..out_end].clone() }] }
}

fn test_a_completion_word_is_its_line_and_what_precedes_it() {
	a := completion_word_at('Book.findByTitle'.to_owned(), Pos{ col: 16 }) or { panic('word') }
	assert a.before == 'Book.'
	assert completion_word_at('Book.findByTitleA'.to_owned(), Pos{ col: 17 }) == completion_word_at('Book.findBy'.to_owned(), Pos{ col: 11 })
	assert completion_word_at('Book.findBy'.to_owned(), Pos{ col: 5 }) == completion_word_at('Book.findBy'.to_owned(), Pos{ col: 11 })
	assert completion_word_at('a\nBook.find'.to_owned(), Pos{ line: 1, col: 9 }) != completion_word_at('Book.find\na'.to_owned(), Pos{ col: 9 })
	assert completion_word_at('Book.find'.to_owned(), Pos{ col: 9 }) != completion_word_at('Look.find'.to_owned(), Pos{ col: 9 })
	emoji := completion_word_at('😀 x.ab'.to_owned(), Pos{ col: 7 }) or { panic('emoji') }
	assert emoji.before == '😀 x.'
	crlf := completion_word_at('x.ab\r\nnext'.to_owned(), Pos{ col: 4 }) or { panic('CRLF') }
	assert crlf.before == 'x.'
	assert completion_word_at('short'.to_owned(), Pos{ col: 9 }) == none
	assert completion_word_at('short'.to_owned(), Pos{ line: 3 }) == none
	// A position inside a surrogate pair follows the same next-scalar boundary
	// as the source CompletionWord loop; strict indexed ranges reject it below.
	middle := completion_word_at('😀x'.to_owned(), Pos{ col: 1 }) or { panic('surrogate cursor') }
	assert middle.before == '😀'
}

fn test_python_optimize_imports_without_a_server_runs_ruff_on_the_unsaved_text() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	path := os.join_path(root.clone(), 'main.py')
	os.write_file(path.clone(), 'import os\n') or { panic(err) }
	executable := os.join_path(root.clone(), 'ruff')
	os.write_file(executable.clone(), '#!/bin/sh\n[ "$1 $2 $3 $4 $5" = "check --extend-select I --fixable I,F401" ] || exit 2\nsed \'/^import sys$/d\'\n') or { panic(err) }
	os.chmod(executable.clone(), 0o755) or { panic(err) }
	host := fixture_host(&root, Services{ document: fixture_snapshot_document, external: fixture_ruff })
	p := host.project('main'.to_owned()) or { panic(err) }
	p.put_snapshot(Snapshot{ doc: 1, path: path.clone(), language: 'python', version: 2, text: 'import sys\nimport os\n' })
	token := new_cancellation_token()
	only := [organize_imports]
	kept := with_ruff_organize_imports(&host, 'main'.to_owned(), 1, &only, &ServerOutcome{ reply: ServerReply{ actions: [CodeAction{ ...action_stub(), kind: organize_imports }] } }, &token) or { panic(err) }
	assert kept.len == 1 && kept[0].server == 7
	fallback := with_ruff_organize_imports(&host, 'main'.to_owned(), 1, &only, &ServerOutcome{ error_value: HostError{ kind: .unavailable, message: 'no server' } }, &token) or { panic(err) }
	assert fallback.len == 1 && organizes_imports(&fallback[0]) && fallback[0].disabled_reason == none
	edit := fallback[0].edit or { panic('edit') }
	assert edit.files[0].edits == [TextEdit{ range: Range{ start: lspmanager.Pos{ col: 7 }, end: lspmanager.Pos{ line: 1, col: 7 } } }]
	assert os.read_file(path.clone()) or { panic(err) } == 'import os\n'
	p.put_snapshot(Snapshot{ doc: 2, path: os.join_path(root.clone(), 'imports.py'), language: 'python', text: 'import sys\n' })
	all := ruff_organize_imports(&host, 'main'.to_owned(), 2, &token) or { panic(err) }
	action := all.value or { panic('action') }
	all_edit := action.edit or { panic('edit') }
	assert all_edit.files[0].edits == [TextEdit{ range: Range{ end: lspmanager.Pos{ line: 1 } } }]
	p.put_snapshot(Snapshot{ doc: 3, path: 'notes.txt', language: 'text', text: 'import sys\n' })
	non_python := ruff_organize_imports(&host, 'main'.to_owned(), 3, &token) or { panic(err) }
	assert non_python.value == none
	assert (with_ruff_organize_imports(&host, 'main'.to_owned(), 1, []string{}, &ServerOutcome{}, &token) or { panic(err) }).len == 0
	for kind in [ErrorKind.cancelled, .out_of_sync, .invalid_input] {
		if _ := with_ruff_organize_imports(&host, 'main'.to_owned(), 1, &only, &ServerOutcome{ error_value: HostError{ kind: kind, message: 'must propagate' } }, &token) {
			assert false
		} else {
			assert error_kind(&err) == kind
		}
	}
	os.rm(executable.clone()) or { panic(err) }
	missing := ruff_organize_imports(&host, 'main'.to_owned(), 1, &token) or { panic(err) }
	disabled := missing.value or { panic('disabled action') }
	assert disabled.disabled_reason != none && disabled.edit == none
	token.cancel()
	if _ := with_ruff_organize_imports(&host, 'main'.to_owned(), 1, &only, &ServerOutcome{}, &token) {
		assert false
	} else {
		assert error_kind(&err) == .cancelled
	}
}

fn test_language_features_merge_without_overwriting_lsp_ranges_or_masking_errors() {
	range := span(0, 1)
	existing := Location{ path: '/p/a', range: range }
	merged := merge_language_locations([existing.clone()], [existing.clone(),
		Location{ path: '/p/b', range: range }])
	assert merged.len == 2 && merged[0] == existing
	highlights := merge_language_highlights([Highlight{ range: range, kind: .read }], [PluginHighlight{ range: range, kind: 'write' }])
	assert highlights == [Highlight{ range: range, kind: .read }]
	absent := provider_server(&ServerOutcome{ error_value: HostError{ kind: .unavailable, message: 'no server' } }) or { panic(err) }
	assert absent.locations.len == 0
	if _ := provider_server(&ServerOutcome{ error_value: HostError{ kind: .cancelled, message: 'cancelled' } }) {
		assert false
	} else {
		assert error_kind(&err) == .cancelled
	}
}

fn test_indexed_names_survive_native_refusal_without_hiding_cancellation_or_staleness() {
	for kind in [ErrorKind.not_found, .unavailable] {
		got := indexed_lsp_error(failure(kind, 'no native provider')) or { panic(err) }
		assert got.value == none
	}
	protocol := indexed_lsp_error(failure(.protocol, 'not a native identifier')) or { panic(err) }
	assert protocol.value or { '' } == 'serverFailed'
	for kind in [ErrorKind.cancelled, .out_of_sync, .invalid_input] {
		if _ := indexed_lsp_error(failure(kind, 'must propagate')) {
			assert false
		} else {
			assert error_kind(&err) == kind
		}
	}
}

fn test_indexed_results_merge_with_lsp_locations_edits_and_incompleteness() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	shared := os.join_path(root.clone(), 'shared.idx')
	native := os.join_path(root.clone(), 'native.txt')
	os.write_file(shared.clone(), 'old old') or { panic(err) }
	os.write_file(native.clone(), 'old') or { panic(err) }
	range := span(0, 3)
	other := span(4, 7)
	symbol := IndexedSymbol{
		range: range
		files: [IndexedAnchors{
			path:   shared.clone()
			hash:   native_snapshot_hash('old old'.to_owned())
			ranges: [
				range,
				other,
			]
		}]
	}
	location := Location{ path: shared.clone(), range: range }
	native_location := Location{ path: native.clone(), range: range }
	merged := merge_indexed_references(References{
		locations:         [location.clone(), native_location.clone()]
		incomplete:        'indexing'
		libraries_skipped: true
	}, &symbol)
	assert merged.locations == [location.clone(), native_location.clone(),
		Location{ path: shared.clone(), range: other }]
	assert merged.incomplete or { '' } == 'indexing'
	assert merged.libraries_skipped
	p := fixture_project(&root, Services{ document: fixture_snapshot_document })
	mut renamed := Renamed{
		edit:       WorkspaceEdit{
			files: [
				FileEdit{ path: shared.clone(), edits: [TextEdit{ range: range, new_text: 'new' }] },
				FileEdit{ path: native.clone(), edits: [TextEdit{ range: range, new_text: 'new' }] },
			]
		}
		incomplete: 'filesSkipped'
	}
	merge_indexed_rename(mut renamed, &symbol, 'new'.to_owned(), &p)
	assert renamed.preview && renamed.edit.files.len == 2 && (renamed.incomplete or { '' }) == 'filesSkipped'
	apply_fixture_workspace(&renamed.edit) or { panic(err) }
	assert os.read_file(shared.clone()) or { panic(err) } == 'new new'
	assert os.read_file(native.clone()) or { panic(err) } == 'new'
	os.write_file(shared.clone(), 'old old') or { panic(err) }
	mut rewritten := Renamed{ edit: WorkspaceEdit{ files: [FileEdit{ path: shared.clone(), edits: [TextEdit{ range: range, new_text: 'old: new' }] }] } }
	merge_indexed_rename(mut rewritten, &symbol, 'new'.to_owned(), &p)
	apply_fixture_workspace(&rewritten.edit) or { panic(err) }
	assert os.read_file(shared.clone()) or { panic(err) } == 'old: new new'
	os.write_file(shared.clone(), 'old old') or { panic(err) }
	moved := os.join_path(root.clone(), 'moved.idx')
	mut moved_edit := Renamed{
		edit: WorkspaceEdit{
			files: [
				FileEdit{ kind: .rename, from: shared.clone(), to: moved.clone() },
				FileEdit{ path: moved.clone(), edits: [TextEdit{ range: range, new_text: 'moved' }] },
			]
		}
	}
	merge_indexed_rename(mut moved_edit, &symbol, 'moved'.to_owned(), &p)
	apply_fixture_workspace(&moved_edit.edit) or { panic(err) }
	assert !os.exists(shared)
	assert os.read_file(moved) or { panic(err) } == 'moved moved'
}

fn test_indexed_edits_yield_to_native_intersections_but_keep_boundary_insertions() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	path := os.join_path(root.clone(), 'shared.idx')
	os.write_file(path.clone(), 'old old') or { panic(err) }
	p := fixture_project(&root, Services{ document: fixture_snapshot_document })
	symbol := IndexedSymbol{ range: span(0, 3), files: [IndexedAnchors{ path: path.clone(), hash: native_snapshot_hash('old old'.to_owned()), ranges: [span(0, 3)] }] }
	cases := [[0, 3], [0, 4], [1, 4], [1, 2], [1, 1], [0, 0], [3, 3], [3, 4], [4, 7]]
	expected := ['native old', 'nativeold', 'onativeold', 'onatived old', 'onativeld old',
		'nativeindexed old', 'indexednative old', 'indexednativeold', 'indexed native']
	for i, pair in cases {
		native := TextEdit{ range: span(pair[0], pair[1]), new_text: 'native' }
		mut renamed := Renamed{ edit: WorkspaceEdit{ files: [FileEdit{ path: path.clone(), edits: [native.clone()] }] } }
		merge_indexed_rename(mut renamed, &symbol, 'indexed'.to_owned(), &p)
		mut edits := []TextEdit{}
		for f in renamed.edit.files { edits << f.edits.clone() }
		assert edits.any(it == native)
		got := apply_fixture_edits('old old'.to_owned(), &edits) or { panic(err) }
		assert got == expected[i], '${pair}: ${got}'
	}
}

fn test_a_plugin_action_with_data_and_no_edits_is_resolved_by_its_plugin() {
	lazy := plugin_code_action('acme.x'.to_owned(), '/p'.to_owned(), PluginCodeAction{ title: 'Fix', data: 'ref' })
	assert lazy.edit == none
	reference := action_ref(&lazy.data) or { panic('reference') }
	assert reference.plugin == 'acme.x' && (reference.data or { '' }) == 'ref'
	eager := plugin_code_action('acme.x'.to_owned(), '/p'.to_owned(), PluginCodeAction{ title: 'Fix', data: 'ref', edits: [PluginEdits{ path: '/a', edits: [TextEdit{ new_text: 'x' }] }] })
	assert eager.edit != none && eager.data is json2.Null
}

fn test_plugin_definitions_own_strings_and_join_the_server_elsewhere() {
	xml := loc('/p/UserMapper.xml', 3)
	java := loc('/p/UserMapper.java', 7)
	helper := loc('/p/_ide_helper.php', 1)
	route := loc('/p/routes/web.php', 2)
	guess := loc('/p/app/helpers.php', 9)
	merged := definition_targets(&ServerOutcome{
		reply: ServerReply{
			locations: [
				java.clone(),
				helper.clone(),
			]
		}
	}, [xml.clone()], false) or { panic(err) }
	assert merged == [xml.clone(), java.clone()]
	deduped := definition_targets(&ServerOutcome{
		reply: ServerReply{
			locations: [
				xml.clone(),
				java.clone(),
			]
		}
	}, [xml.clone()], false) or { panic(err) }
	assert deduped == [xml.clone(), java.clone()]
	string_result := definition_targets(&ServerOutcome{
		reply: ServerReply{
			locations: [
				guess.clone(),
				helper.clone(),
			]
		}
	}, [route.clone()], true) or { panic(err) }
	assert string_result == [route.clone()]
	fallback := definition_targets(&ServerOutcome{ error_value: HostError{ kind: .unavailable, message: 'no server' } }, [route.clone()], false) or { panic(err) }
	assert fallback == [route.clone()]
	no_plugin := definition_targets(&ServerOutcome{
		reply: ServerReply{
			locations: [
				helper.clone(),
				guess.clone(),
			]
		}
	}, []Location{}, false) or { panic(err) }
	assert no_plugin == [guess.clone()]
}

fn test_declaration_names_are_told_apart_from_uses() {
	for parent in ['method_declaration', 'interface_declaration', 'function_definition',
		'function_declarator'] {
		assert is_declaration_name(&NodeAt{ node: SyntaxNode{ kind: 'identifier', field: 'name' }, ancestors: [SyntaxNode{ kind: parent.clone() }] })
	}
	assert !is_declaration_name(&NodeAt{ node: SyntaxNode{ kind: 'identifier', field: 'name' }, ancestors: [SyntaxNode{ kind: 'method_invocation' }] })
	assert !is_declaration_name(&NodeAt{ node: SyntaxNode{ kind: 'integral_type', field: 'type' }, ancestors: [SyntaxNode{ kind: 'method_declaration' }] })
}

fn test_positions_inside_string_literals_are_told_apart() {
	for kind in ['string', 'string_literal', 'heredoc_body', 'nowdoc_body'] {
		assert string_at_node(&NodeAt{ node: SyntaxNode{ kind: kind.clone() } })
	}
	assert string_at_node(&NodeAt{ node: SyntaxNode{ kind: 'string_content' }, ancestors: [SyntaxNode{ kind: 'encapsed_string' }] })
	assert string_at_node(&NodeAt{ node: SyntaxNode{ kind: 'escape_sequence' }, ancestors: [SyntaxNode{ kind: 'string_literal' }] })
	for kind in ['name', 'identifier', 'variable_name'] {
		assert !string_at_node(&NodeAt{ node: SyntaxNode{ kind: kind.clone() }, ancestors: [SyntaxNode{ kind: 'encapsed_string' }] })
	}
}

fn test_indexed_names_on_code_identifiers_are_told_apart_from_strings_and_comments() {
	for kind in ['identifier', 'type_identifier', 'name', 'constant', 'label_name', 'variable_name',
		'instance_variable', 'class_variable', 'global_variable'] {
		assert identifier_at_node(&NodeAt{ node: SyntaxNode{ kind: kind.clone() } })
	}
	for kind in ['string_literal', 'string_content', 'plain_scalar', 'attribute_name', 'comment',
		'ERROR'] {
		assert !identifier_at_node(&NodeAt{ node: SyntaxNode{ kind: kind.clone() } })
	}
}

fn test_generated_ide_helpers_give_way_to_real_declarations() {
	real := loc('/app/app/Models/User.php', 0)
	helper := loc('/app/_ide_helper_models.php', 0)
	meta := loc('/app/.phpstorm.meta.php', 0)
	vendor := loc('/app/vendor/_laravel_idea/_ide_helper.php', 0)
	assert without_generated_helpers([helper.clone(), real.clone(), meta.clone(), vendor.clone()]) == [real.clone()]
	assert without_generated_helpers([helper.clone(), meta.clone()]) == [
		helper.clone(),
		meta.clone(),
	]
	assert without_generated_helpers([]Location{}).len == 0
}

fn edits_action(path string) PluginCodeAction {
	return PluginCodeAction{ title: 'Add import', kind: 'quickfix', edits: [PluginEdits{ path: path, edits: [TextEdit{ new_text: 'x' }] }] }
}

fn test_plugins_file_actions_confine_content_writes_and_preserve_link_entries() {
	$if windows {
		return
	}
	base := fresh_root()
	defer { os.rmdir_all(base.clone()) or {} }
	root := os.join_path(base.clone(), 'project')
	os.mkdir(root.clone()) or { panic(err) }
	outside := os.join_path(base.clone(), 'outside.txt')
	target := os.join_path(root.clone(), 'target.txt')
	os.write_file(outside.clone(), 'unchanged') or { panic(err) }
	os.write_file(target.clone(), 'inside') or { panic(err) }
	os.symlink(outside.clone(), os.join_path(root.clone(), 'outside')) or { panic(err) }
	os.symlink(os.join_path(base.clone(), 'missing.txt'), os.join_path(root.clone(), 'dangling')) or { panic(err) }
	os.symlink(target.clone(), os.join_path(root.clone(), 'inside')) or { panic(err) }
	for name in ['outside', 'dangling'] {
		path := os.join_path(root.clone(), name)
		created := PluginCodeAction{ title: 'Update files', operations: [PluginFileOperation{ kind: .create, path: path.clone(), text: 'text', overwrite: true }], open: target.clone() }
		if _, _ := plugin_file_edits([root.clone()], &created) {
			assert false
		}
		edited := edits_action(path.clone())
		if _, _ := plugin_file_edits([root.clone()], &edited) {
			assert false
		}
	}
	inside := PluginCodeAction{ operations: [PluginFileOperation{ kind: .create, path: os.join_path(root.clone(), 'inside'), text: 'text', overwrite: true }], open: target.clone() }
	files, _ := plugin_file_edits([root.clone()], &inside) or { panic(err) }
	assert files[0].kind == .create && files[0].path == target
	entries := PluginCodeAction{
		operations: [
			PluginFileOperation{ kind: .rename, from: os.join_path(root.clone(), 'outside'), to: os.join_path(root.clone(), 'dangling') },
			PluginFileOperation{ kind: .delete, path: os.join_path(root.clone(), 'outside') },
		]
		open:       target.clone()
	}
	entry_files, _ := plugin_file_edits([root.clone()], &entries) or { panic(err) }
	assert entry_files[0].from == os.join_path(root.clone(), 'outside') && entry_files[0].to == os.join_path(root.clone(), 'dangling')
	assert entry_files[1].path == os.join_path(root.clone(), 'outside')
	assert os.read_file(outside) or { panic(err) } == 'unchanged'
}

fn test_a_plugin_action_maps_its_file_operations_before_its_edits_and_stays_in_the_project() {
	base := fresh_root()
	defer { os.rmdir_all(base.clone()) or {} }
	root := os.join_path(base.clone(), 'project')
	os.mkdir(root.clone()) or { panic(err) }
	home := os.join_path(root.clone(), 'views/home.html')
	a := PluginCodeAction{
		title:       'Create view'
		kind:        'quickfix'
		edits:       [PluginEdits{ path: os.join_path(root.clone(), 'a.txt'), edits: [TextEdit{ new_text: 'x' }] }]
		operations:  [
			PluginFileOperation{ kind: .create, path: 'views/home.html', text: '<h1/>' },
			PluginFileOperation{ kind: .rename, from: os.join_path(root.clone(), 'old.txt'), to: os.join_path(root.clone(), 'new.txt') },
			PluginFileOperation{ kind: .delete, path: os.join_path(root.clone(), 'gone.txt') },
		]
		open:        home.clone()
		file_action: true
	}
	created := plugin_code_action('acme.x'.to_owned(), &root, a)
	assert created.disabled_reason == none
	edit := created.edit or { panic('edit') }
	assert edit.files.len == 5
	assert edit.files[0].kind == .create && edit.files[0].path == home && !edit.files[0].overwrite
	assert edit.files[1].kind == .edit && edit.files[1].edits[0].new_text == '<h1/>'
	assert edit.files[2].kind == .rename && edit.files[2].to == os.join_path(root.clone(), 'new.txt')
	assert edit.files[3].kind == .delete && !edit.files[3].recursive && edit.files[4].path == os.join_path(root.clone(), 'a.txt')
	reference := action_ref(&created.data) or { panic('reference') }
	assert reference.data == none && reference.file && (reference.open or { '' }) == home
	outside := os.join_path(base.clone(), 'evil.txt')
	open_outside := plugin_code_action('acme.x'.to_owned(), &root, PluginCodeAction{ open: outside.clone() })
	assert open_outside.disabled_reason != none
	edit_outside := plugin_code_action('acme.x'.to_owned(), &root, edits_action(outside.clone()))
	assert edit_outside.disabled_reason != none
	edit_created := plugin_code_action('acme.x'.to_owned(), &root, PluginCodeAction{ operations: [PluginFileOperation{ kind: .create, path: 'n.txt', text: 'x' }], edits: [PluginEdits{ path: 'n.txt' }] })
	assert edit_created.disabled_reason != none
	for path in [outside.clone(), '../evil.txt'] {
		for operation in [PluginFileOperation{ kind: .create, path: path.clone() },
			PluginFileOperation{ kind: .rename, from: os.join_path(root.clone(), 'old.txt'), to: path.clone() },
			PluginFileOperation{ kind: .delete, path: path.clone() }] {
			rejected := plugin_code_action('acme.x'.to_owned(), &root, PluginCodeAction{ operations: [operation.clone()] })
			reason := rejected.disabled_reason or { panic('missing refusal') }
			assert reason.contains('outside the project root')
			empty := rejected.edit or { panic('edit') }
			assert empty.files.len == 0
		}
	}
	lazy := plugin_code_action('acme.x'.to_owned(), &root, PluginCodeAction{ data: 'ref', file_action: true })
	assert lazy.edit == none
	ref := action_ref(&lazy.data) or { panic('reference') }
	assert ref.file && (ref.data or { '' }) == 'ref'
}

fn test_a_plugin_edits_only_action_stays_in_the_project_and_off_git() {
	base := fresh_root()
	defer { os.rmdir_all(base.clone()) or {} }
	root := os.join_path(base.clone(), 'project')
	os.mkdir_all(os.join_path(root.clone(), '.git')) or { panic(err) }
	os.write_file(os.join_path(root.clone(), '.git/config'), '[core]\n') or { panic(err) }
	os.write_file(os.join_path(root.clone(), 'a.txt'), 'a') or { panic(err) }
	allowed := plugin_code_action('acme.x'.to_owned(), &root, edits_action(os.join_path(root.clone(), 'a.txt')))
	assert allowed.disabled_reason == none
	outside := plugin_code_action('acme.x'.to_owned(), &root, edits_action(os.join_path(base.clone(), 'evil.txt')))
	reason := outside.disabled_reason or { panic('outside') }
	assert reason.contains('outside the project root')
	e := outside.edit or { panic('edit') }
	assert e.files.len == 0
	git := plugin_code_action('acme.x'.to_owned(), &root, edits_action(os.join_path(root.clone(), '.git/config')))
	why := git.disabled_reason or { panic('git') }
	assert why.contains("git's own files")
}

fn test_a_plugin_action_reaches_the_content_roots_but_not_their_git() {
	base := fresh_root()
	defer { os.rmdir_all(base.clone()) or {} }
	for directory in ['group/.openidea', 'member/.git', 'member/src', 'elsewhere'] {
		os.mkdir_all(os.join_path(base.clone(), directory)) or { panic(err) }
	}
	file := os.join_path(base.clone(), 'member/src/a.txt')
	os.write_file(file.clone(), 'a') or { panic(err) }
	os.write_file(os.join_path(base.clone(), 'member/.git/config'), '[core]\n') or { panic(err) }
	roots := [os.join_path(base.clone(), 'group'), os.join_path(base.clone(), 'member')]
	allowed := plugin_code_action_in('acme.x'.to_owned(), &roots, edits_action(file))
	assert allowed.disabled_reason == none
	created := plugin_code_action_in('acme.x'.to_owned(), &roots, PluginCodeAction{ operations: [PluginFileOperation{ kind: .create, path: os.join_path(base.clone(), 'member/src/b.txt') }] })
	assert created.disabled_reason == none
	for path in ['member/.git/config', 'elsewhere/c.txt'] {
		rejected := plugin_code_action_in('acme.x'.to_owned(), &roots, edits_action(os.join_path(base.clone(), path)))
		assert rejected.disabled_reason != none
		empty := rejected.edit or { panic('edit') }
		assert empty.files.len == 0
	}
	hook := plugin_code_action_in('acme.x'.to_owned(), &roots, PluginCodeAction{ operations: [PluginFileOperation{ kind: .create, path: os.join_path(base.clone(), 'member/.git/hooks/pre-commit'), text: 'x' }] })
	assert hook.disabled_reason != none
}

fn assert_refused(root &string, a PluginCodeAction, reason string) {
	offered := plugin_code_action('acme.x'.to_owned(), root, a)
	message := offered.disabled_reason or { panic('missing refusal') }
	assert message.contains(reason), message
	edit := offered.edit or { panic('edit') }
	assert edit.files.len == 0
}

fn test_a_plugin_action_cannot_change_or_open_git_files() {
	base := fresh_root()
	defer { os.rmdir_all(base.clone()) or {} }
	root := os.join_path(base.clone(), 'project')
	worktree := os.join_path(base.clone(), 'worktree')
	os.mkdir_all(os.join_path(root.clone(), '.git/hooks')) or { panic(err) }
	os.mkdir(worktree.clone()) or { panic(err) }
	os.write_file(os.join_path(root.clone(), '.git/config'), '[core]\n') or { panic(err) }
	os.write_file(os.join_path(root.clone(), 'a.txt'), 'a') or { panic(err) }
	os.write_file(os.join_path(worktree.clone(), '.git'), 'gitdir: elsewhere\n') or { panic(err) }
	outside := os.join_path(base.clone(), 'profile.txt')
	os.write_file(outside.clone(), 'outside') or { panic(err) }
	for path in [os.join_path(root.clone(), '.git/config'), os.join_path(root.clone(), '.GIT/config'),
		'.git/hooks/pre-commit', '.git./config', '.git /config', '.git:stream'] {
		assert_refused(&root, edits_action(path.clone()), "git's own files")
	}
	for op in [
		PluginFileOperation{ kind: .create, path: os.join_path(root.clone(), '.git/hooks/pre-commit'), text: '#!/bin/sh\n' },
		PluginFileOperation{ kind: .rename, from: os.join_path(root.clone(), 'a.txt'), to: os.join_path(root.clone(), '.git/config') },
		PluginFileOperation{ kind: .rename, from: os.join_path(root.clone(), '.git/config'), to: os.join_path(root.clone(), 'b.txt') },
		PluginFileOperation{ kind: .delete, path: os.join_path(root.clone(), '.git/config') },
	] {
		assert_refused(&root, PluginCodeAction{ operations: [op.clone()] }, "git's own files")
	}
	assert_refused(&root, PluginCodeAction{ open: os.join_path(root.clone(), '.git/config') }, "git's own files")
	assert_refused(&worktree, edits_action(os.join_path(worktree.clone(), '.git')), "git's own files")
	$if !windows {
		os.symlink(outside.clone(), os.join_path(root.clone(), 'link.txt')) or { panic(err) }
		os.symlink(os.join_path(root.clone(), '.git/config'), os.join_path(root.clone(), 'alias')) or { panic(err) }
		assert_refused(&root, edits_action(os.join_path(root.clone(), 'link.txt')), 'outside the project root')
		assert_refused(&root, edits_action(os.join_path(root.clone(), 'alias')), "git's own files")
		assert_refused(&root, PluginCodeAction{ open: os.join_path(root.clone(), 'link.txt') }, 'outside the project root')
		assert_refused(&root, PluginCodeAction{ open: os.join_path(root.clone(), 'alias') }, "git's own files")
	}
}

fn test_every_completion_kind_the_plugin_api_documents_is_understood() {
	docs := os.read_file(os.join_path(@VMODROOT, 'lsphost/fixtures/completion_kind_docs.wit')) or { panic(err) }
	mut collected := []string{}
	for line in docs.split_into_lines() {
		part := line.trim_space().trim_string_left('///').trim_space()
		if part.starts_with('kind:') { break }
		collected << part
	}
	listed := collected.join(' ').all_after('Icon and sort group:').all_before('. Unknown').replace(' or ', ', ')
	mut kinds := []string{}
	for part in listed.split(',') {
		kind := part.trim_space()
		if kind != '' { kinds << kind.clone() }
	}
	assert kinds.len == 25
	for index, kind in kinds {
		value := plugin_completion_kind(&kind) or { panic(kind) }
		assert int(value) == index
	}
	assert plugin_completion_kind('unknown'.to_owned()) == none
	item := plugin_completion(PluginCompletionItem{ label: 'item', kind: 'enum-member', documentation: 'docs', insert_text: 'value', snippet: true })
	kind := item.kind or { panic('completion kind') }
	assert kind == CompletionKind.enum_member && item.server == plugin_server && item.is_snippet
	doc := item.documentation or { panic('markup') }
	assert doc.kind == 'markdown' && doc.value == 'docs'
}

fn test_completion_words_use_rust_unicode_properties() {
	for ch in [rune(0x345), rune(0x5b0), rune(0x11f02)] {
		text := 'prefix.a' + ch.str()
		col := 7 + if ch > 0xffff { 2 } else { 1 }
		word := completion_word_at(&text, Pos{ col: col + 1 }) or { panic('unicode word') }
		assert word.before == 'prefix.'
	}
	accent := 'prefix.a' + rune(0x301).str()
	word := completion_word_at(&accent, Pos{ col: 9 }) or { panic('combining accent') }
	assert word.before == accent
	assert !completion_identifier_rune(rune(-1))
	assert !completion_identifier_rune(rune(0x110000))
}

struct CompletionTrace {
mut:
	server_calls      int
	plugin_only       [][]string
	server_incomplete bool
	providers         bool = true
}

fn test_completion_resumes_only_incomplete_plugins_when_server_is_complete() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	trace := chan CompletionTrace{cap: 1}
	trace <- CompletionTrace{}
	services := Services{
		server:    fn [trace] (_ &Project, q &ServerRequest, _ &CancellationToken) !ServerReply {
			match q.op {
				.refresh_injections { return ServerReply{} }
				.injected_document { return ServerReply{ doc: q.doc } }
				.completion {
					mut state := <-trace
					state.server_calls++
					incomplete := state.server_incomplete
					trace <- state
					return ServerReply{ completion: CompletionList{ is_incomplete: incomplete, items: [CompletionItem{ label: 'server' }] } }
				}
				else { return failure(.unavailable, 'unexpected fixture operation') }
			}
		}
		providers: fn [trace] (kind ProviderKind) bool {
			state := <-trace
			present := state.providers
			trace <- state
			return kind == .completion && present
		}
		plugin:    fn [trace] (q &PluginRequest, _ &CancellationToken) !PluginReply {
			mut state := <-trace
			only := q.only or { []string{} }
			state.plugin_only << only.clone()
			trace <- state
			if only.len > 0 {
				assert only == ['pending']
				return PluginReply{ completion: CompletionAnswer{ items: [ProviderCompletion{ plugin: 'pending', item: PluginCompletionItem{ label: 'pending-new' } }], incomplete: ['pending'] } }
			}
			return PluginReply{
				completion: CompletionAnswer{
					items:      [
						ProviderCompletion{ plugin: 'complete', item: PluginCompletionItem{ label: 'plugin-kept' } },
						ProviderCompletion{ plugin: 'pending', item: PluginCompletionItem{ label: 'pending-old' } },
					]
					incomplete: ['pending']
				}
			}
		}
	}
	host := fixture_host(&root, services)
	window := 'main'
	p := host.project(&window) or { panic(err) }
	p.put_snapshot(Snapshot{ doc: 1, path: os.join_path(root.clone(), 'a.v'), text: 'Book.f', version: 1 })
	first := lsp_completion(&host, &window, 1, 1, Pos{ col: 6 }, none) or { panic(err) }
	assert first.is_incomplete
	assert first.items.map(it.label) == ['server', 'plugin-kept', 'pending-old']
	p.put_snapshot(Snapshot{ doc: 1, path: os.join_path(root.clone(), 'a.v'), text: 'Book.fi', version: 2 })
	resumed := lsp_completion(&host, &window, 2, 1, Pos{ col: 7 }, none) or { panic(err) }
	assert resumed.items.map(it.label) == ['server', 'plugin-kept', 'pending-new']
	mut state := <-trace
	assert state.server_calls == 1 && state.plugin_only == [[]string{}, ['pending']]
	state.providers = false
	trace <- state
	without := lsp_completion(&host, &window, 3, 1, Pos{ col: 7 }, none) or { panic(err) }
	assert !without.is_incomplete && without.items.map(it.label) == ['server', 'plugin-kept']
	assert p.completion_session() == none
	mut state2 := <-trace
	state2.providers = true
	state2.server_incomplete = true
	trace <- state2
	lsp_completion(&host, &window, 4, 1, Pos{ col: 7 }, none) or { panic(err) }
	lsp_completion(&host, &window, 5, 1, Pos{ col: 7 }, none) or { panic(err) }
	state3 := <-trace
	assert state3.server_calls == 3 && state3.plugin_only.len == 4
	trace <- state3
	assert host.active_requests() == 0
}

fn waiting_position(host Host, window string, result chan ErrorKind) {
	_, _ := begin_position_request(&host, &window, 44, 1, Pos{}) or {
		result <- error_kind(&err)
		return
	}
	host.end_request(44)
	result <- ErrorKind.internal
}

fn test_cancellation_releases_pending_injection_request_and_error_cleans_registry() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	entered := chan bool{cap: 1}
	release := chan bool{cap: 1}
	completed := chan bool{cap: 1}
	host := fixture_host(&root, Services{
		server: fn [entered, release, completed] (_ &Project, q &ServerRequest, _ &CancellationToken) !ServerReply {
			if q.op == .refresh_injections {
				entered <- true
				_ = <-release
				return ServerReply{}
			}
			completed <- true
			return ServerReply{ doc: q.doc }
		}
	})
	result := chan ErrorKind{cap: 1}
	spawn waiting_position(host.clone(), 'main', result)
	_ = <-entered
	assert host.active_requests() == 1
	host.cancel_request(44)
	mut returned := false
	select {
		kind := <-result {
			returned = true
			assert kind == .cancelled
		}
		1000 * time.millisecond {
		}
	}
	release <- true
	_ = <-completed
	assert returned
	assert host.active_requests() == 0
	window := 'absent'
	if _, _ := begin_position_request(&host, &window, 45, 1, Pos{}) {
		assert false
	} else {
		assert error_kind(&err) == .not_found
	}
	assert host.active_requests() == 0
}

fn test_action_preparation_checks_version_before_preparing_edits() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	calls := chan int{cap: 1}
	calls <- 0
	p := fixture_project(&root, Services{
		document: fn [calls] (q &DocumentRequest, _ &CancellationToken) !DocumentReply {
			assert q.op == .prepare_edit
			n := <-calls
			calls <- n + 1
			return DocumentReply{ edit: WorkspaceEdit{ files: q.edit.files.clone(), preconditions: [json2.Any('prepared')] } }
		}
	})
	p.put_snapshot(Snapshot{ doc: 1, version: 2, text: 'new' })
	actions := [CodeAction{ title: 'edit', edit: WorkspaceEdit{ files: [FileEdit{ path: 'a.v' }] } }]
	if _ := prepare_actions(&p, 1, 1, actions.clone()) {
		assert false
	} else {
		assert error_kind(&err) == .out_of_sync
	}
	before := <-calls
	assert before == 0
	calls <- before
	prepared := prepare_actions(&p, 1, 2, actions.clone()) or { panic(err) }
	edit := prepared[0].edit or { panic('prepared edit') }
	assert edit.preconditions == [json2.Any('prepared')]
	after := <-calls
	assert after == 1
}

fn test_indexed_validation_checks_version_hash_and_utf16_boundaries() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	path := os.join_path(root.clone(), 'names.txt')
	os.write_file(path.clone(), '😀name\r\n') or { panic(err) }
	p := fixture_project(&root, Services{ document: fixture_snapshot_document })
	token := new_cancellation_token()
	text := '😀name\n'
	good := IndexedSymbol{ files: [IndexedAnchors{ path: path.clone(), hash: native_snapshot_hash(&text), ranges: [span(2, 6)] }] }
	validate_indexed_symbol(&p, &good, &token) or { panic(err) }
	invalid := IndexedSymbol{ files: [IndexedAnchors{ path: path.clone(), hash: native_snapshot_hash(&text), ranges: [span(1, 6)] }] }
	assert_validation_error(&p, &invalid, &token, .invalid_input)
	p.put_snapshot(Snapshot{ doc: 1, path: path.clone(), text: text.clone(), version: 3 })
	stale_version := IndexedSymbol{ files: [IndexedAnchors{ path: path.clone(), hash: native_snapshot_hash(&text), version: 2, ranges: [span(2, 6)] }] }
	assert_validation_error(&p, &stale_version, &token, .out_of_sync)
	p.put_snapshot(Snapshot{ doc: 1, path: path.clone(), text: 'changed', version: 3 })
	assert_validation_error(&p, &good, &token, .out_of_sync)
	token.cancel()
	assert_validation_error(&p, &good, &token, .cancelled)
}

fn test_native_json_codec_preserves_command_strings_and_edit_shape() {
	argument := 'a "quoted"\nvalue'
	encoded := json_strings([json2.Any(argument.clone()), json2.Any(json2.Null{}), json2.Any(true)])
	assert encoded == ['"a \\"quoted\\"\\nvalue"'.replace('\\\\', '\\'), 'null', 'true']
	decoded := json2.decode[json2.Any](encoded[0]) or { panic(err) }
	assert decoded == json2.Any(argument.clone())
	c := Command{ title: 'Run', command: 'acme.run', arguments: [json2.Any(argument.clone())] }
	item := CompletionItem{ label: 'Item', kind: .enum_member, insert_text: 'item', is_snippet: true, documentation: Markup{ kind: 'markdown', value: 'docs' }, command: c.clone(), additional_edits: [TextEdit{ range: span(0, 1), new_text: 'x' }], server: 9 }
	value := completion_json(&item)
	restored := decode_completion(&value)
	assert restored == item
	action := CodeAction{
		title:   'Fix'
		server:  9
		command: c.clone()
		kind:    'quickfix'
		edit:    WorkspaceEdit{
			files: [
				FileEdit{ kind: .create, path: 'x', overwrite: true },
				FileEdit{ path: 'x', edits: [TextEdit{ new_text: 'new' }], version: 7 },
				FileEdit{ kind: .rename, from: 'x', to: 'y' },
				FileEdit{ kind: .delete, path: 'z', recursive: true },
			]
		}
		data:    json2.Any({
			'token': json2.Any(argument.clone())
		})
	}
	action_value := action_json(&action)
	assert decode_action(&action_value) == action
}

struct TrackedServiceContext implements Drop {
	calls chan string
mut:
	marker arc.Arc[int]
}

fn (mut c TrackedServiceContext) drop() {
	c.calls <- 'drop'
	c.marker.drop()
}

fn (c &TrackedServiceContext) document(q &DocumentRequest, token &CancellationToken) !DocumentReply {
	c.calls <- 'document'
	assert *c.marker.get() == 31
	return fixture_snapshot_document(q, token) or { return err }
}

fn (c &TrackedServiceContext) server(p &Project, q &ServerRequest, token &CancellationToken) !ServerReply {
	return native_server(p, q, token) or { return err }
}

fn (c &TrackedServiceContext) providers(_ ProviderKind) bool { return false }

fn (c &TrackedServiceContext) plugin_host() bool { return false }

fn (c &TrackedServiceContext) plugin(q &PluginRequest, token &CancellationToken) !PluginReply {
	return missing_plugin(q, token) or { return err }
}

fn (c &TrackedServiceContext) external(p &Project, q &ExternalRequest, token &CancellationToken) !ExternalReply {
	return missing_external(p, q, token) or { return err }
}

fn (c &TrackedServiceContext) snapshot_hash(text &string) string {
	return native_snapshot_hash(text)
}

fn (c &TrackedServiceContext) answer_message(id u32, choice ?string) ! {
	missing_answer_message(id, choice) or { return err }
}

fn (c &TrackedServiceContext) warning(message &string) { c.calls <- message.clone() }

fn test_owned_service_context_is_released_after_last_project_clone() {
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	calls := chan string{cap: 8}
	mut marker := arc.new(31)
	mut services := new_services(TrackedServiceContext{ calls: calls, marker: marker.clone() })
	mut p := fixture_project(&root, services.clone())
	mut other := p.clone()
	mut host := new()
	host.add_project(p.clone())
	window := 'main'
	mut retrieved := host.project(&window) or { panic(err) }
	roster := host.projects()
	assert p.cell.strong_count() == 5
	drop_owned(roster)
	assert p.cell.strong_count() == 4
	services.drop()
	token := new_cancellation_token()
	p.document(DocumentRequest{ op: .prepare_edit }, &token) or { panic(err) }
	assert <-calls == 'document'
	assert marker.strong_count() == 2
	p.drop()
	assert marker.strong_count() == 2
	other.drop()
	retrieved.drop()
	host.drop()
	mut dropped := false
	select {
		event := <-calls {
			assert event == 'drop'
			dropped = true
		}
		1000 * time.millisecond {
		}
	}
	assert dropped
	assert marker.strong_count() == 1
	marker.drop()
}

fn assert_validation_error(p &Project, symbol &IndexedSymbol, token &CancellationToken, kind ErrorKind) {
	mut failed := false
	validate_indexed_symbol(p, symbol, token) or {
		failed = true
		assert error_kind(&err) == kind
	}
	assert failed
}

fn test_command_domain_retains_trust_classes_and_rejects_unknown_names() {
	descriptors := command_descriptors()
	assert descriptors.len == 67 && descriptors.filter(it.trust == .trusted).len == 61
	root := fresh_root()
	defer { os.rmdir_all(root.clone()) or {} }
	host := new()
	host.add_project(new_project(ProjectConfig{ root: root.clone(), window: 'main' }, lspmanager.new(root.clone(), []lspmanager.LanguageDefinition{})))
	window := 'main'
	completion := 'lsp_completion'
	listing := 'lsp_servers'
	unknown := 'missing'
	mut denied := false
	authorize_command(&host, &window, &completion) or {
		denied = true
		assert error_kind(&err) == .unavailable
	}
	assert denied
	authorize_command(&host, &window, &listing) or { panic(err) }
	mut rejected := false
	authorize_command(&host, &window, &unknown) or {
		rejected = true
		assert error_kind(&err) == .not_found
	}
	assert rejected
}
