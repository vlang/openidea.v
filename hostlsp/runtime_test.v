module hostlsp

import os
import time
import x.json2

fn action_stub() CodeAction { return CodeAction{ server: 7 } }

fn make_fixture_host() Host {
	return new([Project{ window: 'main', root: os.getwd(), trusted: true }], Services{})
}

fn make_fixture_root(name string) string {
	root := os.join_path(os.temp_dir(), 'hostlsp_${name}_${os.getpid()}_${time.now().unix_micro()}')
	os.mkdir_all(root) or { panic(err) }
	return os.real_path(root)
}

fn loc(path string, col u32) Location {
	return Location{ path: path, range: Range{ start: Pos{ col: col }, end: Pos{ col: col + 3 } } }
}

fn span(start u32, end u32) Range { return Range{ start: Pos{ col: start }, end: Pos{ col: end } } }

fn test_a_completion_word_is_its_line_and_what_precedes_it() {
	assert (completion_word_at('Book.findByTitle', Pos{ col: 16 }) or { panic('no word') }).before == 'Book.'
	assert completion_word_at('Book.findByTitleA', Pos{ col: 17 }) == completion_word_at('Book.findBy', Pos{ col: 11 })
	assert completion_word_at('Book.findBy', Pos{ col: 5 }) == completion_word_at('Book.findBy', Pos{ col: 11 })
	assert completion_word_at('a\nBook.find', Pos{ line: 1, col: 9 }) != completion_word_at('Book.find\na', Pos{ col: 9 })
	assert completion_word_at('Book.find', Pos{ col: 9 }) != completion_word_at('Look.find', Pos{ col: 9 })
	assert (completion_word_at('😀 x.ab', Pos{ col: 7 }) or { panic('no word') }).before == '😀 x.'
	assert (completion_word_at('x.ab\r\nnext', Pos{ col: 4 }) or { panic('no word') }).before == 'x.'
	assert completion_word_at('short', Pos{ col: 9 }) == none
	assert completion_word_at('short', Pos{ line: 3 }) == none
}

fn ruff_fixture(op Operation, call &Call, cancel &CancellationToken) !Reply {
	if cancel.is_cancelled() { return cancelled() }
	if op == .python_import_edits {
		if call.doc == 2 { return Reply{} }
		return Reply{ path: '/p/main.py', edits: [TextEdit{ range: Range{ start: Pos{ col: 7 }, end: Pos{ line: 1, col: 7 } } }] }
	}
	return failure(.unavailable, 'fixture has no native language server')
}

fn test_python_optimize_imports_without_a_server_runs_ruff_on_the_unsaved_text() {
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{ run: ruff_fixture })
	cancel := new_cancellation_token()
	server := Answer{ reply: Reply{ actions: [CodeAction{ ...action_stub(), kind: organize_imports }] } }
	kept := with_ruff_organize_imports(&h, 'main', 1, [organize_imports], &server, &cancel) or { panic(err) }
	assert kept.len == 1 && kept[0].server == 7
	missing := Answer{ failure: failure(.unavailable, 'no server') }
	actions := with_ruff_organize_imports(&h, 'main', 1, [organize_imports], &missing, &cancel) or { panic(err) }
	assert actions.len == 1 && actions[0].kind == ?string(ruff_organize_imports_kind)
	assert organizes_imports(&actions[0]) && actions[0].disabled_reason == none
	edit := actions[0].edit or { panic('missing edit') }
	assert edit.files[0].edits[0].range == Range{ start: Pos{ col: 7 }, end: Pos{ line: 1, col: 7 } }
	assert (ruff_organize_imports(&h, 'main', 2, &cancel) or { panic(err) }).value == none
	for kind in [ErrorKind.cancelled, .out_of_sync, .invalid] {
		bad := Answer{ failure: failure(kind, 'must propagate') }
		if _ := with_ruff_organize_imports(&h, 'main', 1, [organize_imports], &bad, &cancel) {
			assert false
		} else {
			assert as_error(err).kind == kind
		}
	}
	cancel.cancel()
	if _ := with_ruff_organize_imports(&h, 'main', 1, [], &server, &cancel) {
		assert false
	} else {
		assert as_error(err).kind == .cancelled
	}
}

fn test_language_features_merge_without_overwriting_lsp_ranges_or_masking_errors() {
	range := span(0, 1)
	existing := Location{ path: '/p/a', range: range }
	merged := merge_language_locations([existing.clone()], [existing.clone(),
		Location{ path: '/p/b', range: range }])
	assert merged.len == 2 && merged[0] == existing
	highlights := merge_language_highlights([Highlight{ range: range, kind: .read }], [PluginHighlight{ range: range, kind: 'write' }])
	assert highlights.len == 1 && highlights[0].kind == .read
	assert (provider_server(&Answer{ failure: failure(.unavailable, 'none') }) or { panic(err) }).locations.len == 0
	if _ := provider_server(&Answer{ failure: cancelled() }) {
		assert false
	} else {
		assert as_error(err).kind == .cancelled
	}
}

fn test_indexed_names_survive_native_refusal_without_hiding_cancellation_or_staleness() {
	for kind in [ErrorKind.not_found, .unavailable] {
		assert (indexed_lsp_error(failure(kind, 'none')) or { panic(err) }).value == none
	}
	assert (indexed_lsp_error(failure(.protocol, 'declined')) or { panic(err) }).value == ?ReferencesIncomplete(.server_failed)
	for kind in [ErrorKind.cancelled, .out_of_sync, .invalid] {
		if _ := indexed_lsp_error(failure(kind, 'propagate')) {
			assert false
		} else {
			assert as_error(err).kind == kind
		}
	}
}

fn test_indexed_results_merge_with_lsp_locations_edits_and_incompleteness() {
	h := make_fixture_host()
	symbol := IndexedSymbol{
		range: span(0, 3)
		files: [IndexedAnchors{
			path:   '/p/shared'
			ranges: [
				span(0, 3),
				span(4, 7),
			]
		}]
	}
	refs := References{ locations: [loc('/p/shared', 0), loc('/p/native', 0)], incomplete: .indexing, libraries_skipped: true }
	merged := merge_indexed_references(refs, &symbol)
	assert merged.locations.len == 3 && merged.incomplete == ?ReferencesIncomplete(.indexing) && merged.libraries_skipped
	native := Renamed{
		edit:       WorkspaceEdit{
			files: [
				FileEdit{ path: '/p/shared', edits: [TextEdit{ range: span(0, 3), new_text: 'old: new' }] },
				FileEdit{ path: '/p/native', edits: [TextEdit{ range: span(0, 3), new_text: 'new' }] },
			]
		}
		incomplete: .files_skipped
	}
	rename := merge_indexed_rename(&h, 'main', native, &symbol, 'new')
	assert rename.preview && rename.incomplete == ?ReferencesIncomplete(.files_skipped)
	assert rename.edit.files.len == 2
	assert rename.edit.files[0].edits.len == 2 && rename.edit.files[0].edits[0].new_text == 'old: new', rename.edit.files.str()
	moved := Renamed{
		edit: WorkspaceEdit{
			files: [
				FileEdit{ kind: .rename, from: '/p/shared', to: '/p/moved' },
				FileEdit{ path: '/p/moved', edits: [TextEdit{ range: span(0, 3), new_text: 'moved' }] },
			]
		}
	}
	joined := merge_indexed_rename(&h, 'main', moved, &symbol, 'moved')
	assert joined.edit.files.len == 2 && joined.edit.files[1].path == '/p/moved' && joined.edit.files[1].edits.len == 2
}

fn test_indexed_edits_yield_to_native_intersections_but_keep_boundary_insertions() {
	h := make_fixture_host()
	symbol := IndexedSymbol{ range: span(0, 3), files: [IndexedAnchors{ path: '/p/a', ranges: [span(0, 3)] }] }
	for endpoints in [[u32(0), 3], [u32(0), 4], [u32(1), 4], [u32(1), 2], [u32(1), 1], [u32(0),
		0], [u32(3), 3], [u32(3), 4], [u32(4), 7]] {
		r := span(endpoints[0], endpoints[1])
		native := TextEdit{ range: r, new_text: 'native' }
		out := merge_indexed_rename(&h, 'main', Renamed{ edit: WorkspaceEdit{ files: [FileEdit{ path: '/p/a', edits: [native.clone()] }] } }, &symbol, 'indexed')
		expect_indexed := endpoints[0] >= 3 || (endpoints[0] == 0 && endpoints[1] == 0)
		assert out.edit.files[0].edits.len == if expect_indexed { 2 } else { 1 }, '${endpoints}: ${out.edit.files}'
		assert out.edit.files[0].edits[0] == native
	}
}

fn test_workspace_edit_deduplication_preserves_insert_order_versions_and_resource_batches() {
	base := make_fixture_root('deduplicate')
	defer { os.rmdir_all(base) or {} }
	path := os.join_path(base, 'source.txt')
	os.write_file(path, 'old') or { panic(err) }
	os.mkdir(os.join_path(base, 'sub')) or { panic(err) }
	alias := base + os.path_separator + 'sub' + os.path_separator + '..' + os.path_separator + 'source.txt'
	insert := TextEdit{ range: span(0, 0), new_text: 'x' }
	other := TextEdit{ range: span(1, 1), new_text: 'y' }
	input := WorkspaceEdit{
		files: [
			FileEdit{ path: path.clone(), edits: [insert.clone(), insert.clone()] },
			FileEdit{ path: alias.clone(), version: 4, edits: [insert.clone(), other.clone()] },
			FileEdit{ path: alias.clone(), version: 5, edits: [other.clone()] },
			FileEdit{ kind: .rename, from: path.clone(), to: os.join_path(base, 'next.txt') },
			FileEdit{ path: alias.clone(), edits: [insert.clone()] },
			FileEdit{ path: path.clone(), edits: [insert.clone()] },
		]
	}
	result := deduplicate_edit(&input)
	assert result.files.len == 5
	assert result.files[0].edits == [insert.clone(), insert.clone(), other.clone()]
	assert result.files[0].version == ?i32(4)
	assert result.files[1].version == ?i32(5) && result.files[1].edits == [other.clone()]
	assert result.files[2].kind == .rename
	assert result.files[3].path == alias && result.files[4].path == path
}

fn test_a_plugin_action_with_data_and_no_edits_is_resolved_by_its_plugin() {
	lazy := plugin_code_action('acme.x', '/p', PluginCodeAction{ title: 'Fix', data: 'ref' })
	assert lazy.edit == none
	r := decode_action_ref(lazy.data or { panic('missing ref') }) or { panic('invalid ref') }
	assert r.plugin == 'acme.x' && r.data == ?string('ref')
	eager := plugin_code_action('acme.x', '/p', PluginCodeAction{ title: 'Fix', data: 'ref', edits: [PathEdits{ path: '/a', edits: [TextEdit{ new_text: 'x' }] }] })
	assert eager.edit != none && eager.data == none
}

fn test_plugin_definitions_own_strings_and_join_the_server_elsewhere() {
	xml := loc('/p/UserMapper.xml', 0)
	java := loc('/p/UserMapper.java', 0)
	helper := loc('/p/_ide_helper.php', 0)
	server := Answer{ reply: Reply{ locations: [java.clone(), helper.clone()] } }
	out := definition_targets(&server, [xml.clone()], false) or { panic(err) }
	assert out == [xml.clone(), java.clone()]
	inside := definition_targets(&server, [xml.clone()], true) or { panic(err) }
	assert inside == [xml.clone()]
	missing := Answer{ failure: failure(.unavailable, 'none') }
	assert (definition_targets(&missing, [xml.clone()], false) or { panic(err) }) == [xml.clone()]
}

fn test_declaration_names_are_told_apart_from_uses() {
	for kind in ['method_declaration', 'class_definition', 'function_declarator'] {
		assert is_declaration_name(&NodeAt{ node: Node{ field: 'name' }, ancestors: [Node{ kind: kind.clone() }] })
	}
	assert !is_declaration_name(&NodeAt{ node: Node{ field: 'name' }, ancestors: [Node{ kind: 'method_invocation' }] })
	assert !is_declaration_name(&NodeAt{ node: Node{ field: 'type' }, ancestors: [Node{ kind: 'method_declaration' }] })
}

fn test_positions_inside_string_literals_are_told_apart() {
	for kind in ['string', 'heredoc_body', 'nowdoc'] {
		assert string_node(&NodeAt{ node: Node{ kind: kind.clone() } })
	}
	assert string_node(&NodeAt{ node: Node{ kind: 'escape_sequence' }, ancestors: [Node{ kind: 'string_literal' }] })
	assert !string_node(&NodeAt{ node: Node{ kind: 'variable_name' }, ancestors: [Node{ kind: 'string_literal' }] })
	assert !string_node(&NodeAt{ node: Node{ kind: 'identifier' } })
}

fn test_indexed_names_on_code_identifiers_are_told_apart_from_strings_and_comments() {
	for kind in ['identifier', 'type_identifier', 'name', 'constant', 'label_name', 'variable_name',
		'instance_variable', 'class_variable', 'global_variable'] {
		assert identifier_node(&NodeAt{ node: Node{ kind: kind.clone() } })
	}
	for kind in ['string', 'comment', 'attribute_name', 'text', 'plain_scalar'] {
		assert !identifier_node(&NodeAt{ node: Node{ kind: kind.clone() } })
	}
}

fn test_generated_ide_helpers_give_way_to_real_declarations() {
	input := [loc('/app/_ide_helper_models.php', 0), loc('/app/app/Models/User.php', 0),
		loc('/app/.phpstorm.meta.php', 0), loc('/app/vendor/_laravel_idea/_ide_helper.php', 0)]
	out := without_generated_helpers(input)
	assert out.len == 1 && out[0].path == '/app/app/Models/User.php'
	assert without_generated_helpers([loc('/app/_ide_helper.php', 0),
		loc('/app/.phpstorm.meta.php', 0)]).len == 2
	assert without_generated_helpers([]).len == 0
}

fn test_plugins_file_actions_confine_content_writes_and_preserve_link_entries() {
	$if windows {
		return
	}
	base := make_fixture_root('links')
	defer { os.rmdir_all(base) or {} }
	root := os.join_path(base, 'proj')
	os.mkdir(root) or { panic(err) }
	outside := os.join_path(base, 'outside.txt')
	os.write_file(outside, 'unchanged') or { panic(err) }
	inside := os.join_path(root, 'target.txt')
	os.write_file(inside, 'inside') or { panic(err) }
	for pair in [['outside', outside.clone()], ['dangling', os.join_path(base, 'missing.txt')],
		['inside', inside.clone()]] {
		os.symlink(pair[1], os.join_path(root, pair[0])) or { panic(err) }
	}
	for name in ['outside', 'dangling'] {
		a := PluginCodeAction{ operations: [FileOperation{ path: os.join_path(root, name), text: 'text', overwrite: true }] }
		if _, _ := plugin_file_edits([root.clone()], &a) {
			assert false
		}
	}
	a := PluginCodeAction{ operations: [FileOperation{ path: os.join_path(root, 'inside'), text: 'text', overwrite: true }] }
	files, _ := plugin_file_edits([root.clone()], &a) or { panic(err) }
	assert files[0].path == inside
	entries := PluginCodeAction{
		operations: [
			FileOperation{ kind: .rename, from: os.join_path(root, 'outside'), to: os.join_path(root, 'dangling') },
			FileOperation{ kind: .delete, path: os.join_path(root, 'outside') },
		]
	}
	ops, _ := plugin_file_edits([root.clone()], &entries) or { panic(err) }
	assert ops[0].from == os.join_path(root, 'outside') && ops[1].path == os.join_path(root, 'outside')
	assert os.read_file(outside) or { panic(err) } == 'unchanged'
}

fn test_a_plugin_action_maps_its_file_operations_before_its_edits_and_stays_in_the_project() {
	root := make_fixture_root('operations')
	defer { os.rmdir_all(root) or {} }
	action := PluginCodeAction{
		title:       'Create view'
		edits:       [PathEdits{ path: 'a.txt', edits: [TextEdit{ new_text: 'x' }] }]
		operations:  [
			FileOperation{ path: 'views/home.html', text: '<h1/>' },
			FileOperation{ kind: .rename, from: 'old.txt', to: 'new.txt' },
			FileOperation{ kind: .delete, path: 'gone.txt' },
		]
		open:        'views/home.html'
		file_action: true
	}
	offered := plugin_code_action('acme.x', root.clone(), action)
	assert offered.disabled_reason == none
	edit := offered.edit or { panic('no edit') }
	assert edit.files.len == 5
	assert edit.files[0].kind == .create && edit.files[1].edits[0].new_text == '<h1/>'
	assert edit.files[2].kind == .rename && edit.files[3].kind == .delete && !edit.files[3].recursive
	ref := decode_action_ref(offered.data or { panic('no ref') }) or { panic('bad ref') }
	assert ref.file && ref.data == none && ref.open == ?string(os.join_path(root, 'views/home.html'))
	duplicate := PluginCodeAction{ operations: [FileOperation{ path: 'n.txt', text: 'x' }], edits: [PathEdits{ path: 'n.txt' }] }
	assert plugin_code_action('acme.x', root.clone(), duplicate).disabled_reason != none
	for op in [FileOperation{ path: '../outside.txt' },
		FileOperation{ kind: .rename, from: 'old.txt', to: '../outside.txt' },
		FileOperation{ kind: .delete, path: '../outside.txt' }] {
		bad := plugin_code_action('acme.x', root.clone(), PluginCodeAction{ operations: [op.clone()] })
		assert bad.disabled_reason != none
		assert (bad.edit or { panic('expected eager edit') }).files.len == 0
	}
}

fn test_a_plugin_edits_only_action_stays_in_the_project_and_off_git() {
	root := make_fixture_root('edits_only')
	defer { os.rmdir_all(root) or {} }
	os.mkdir_all(os.join_path(root, '.git')) or { panic(err) }
	good := plugin_code_action('acme.x', root.clone(), PluginCodeAction{ edits: [PathEdits{ path: 'a.txt', edits: [TextEdit{ new_text: 'x' }] }] })
	assert good.disabled_reason == none
	for path in ['../outside.txt', '.git/config'] {
		bad := plugin_code_action('acme.x', root.clone(), PluginCodeAction{ edits: [PathEdits{ path: path.clone(), edits: [TextEdit{ new_text: 'x' }] }] })
		assert bad.disabled_reason != none
		assert (bad.edit or { panic('expected eager edit') }).files.len == 0
	}
}

fn test_a_plugin_action_reaches_the_content_roots_but_not_their_git() {
	base := make_fixture_root('content_roots')
	defer { os.rmdir_all(base) or {} }
	group := os.join_path(base, 'group')
	member := os.join_path(base, 'member')
	os.mkdir_all(group) or { panic(err) }
	os.mkdir_all(os.join_path(member, '.git')) or { panic(err) }
	roots := [group.clone(), member.clone()]
	good := plugin_code_action_in('acme.x', roots.clone(), PluginCodeAction{ edits: [PathEdits{ path: os.join_path(member, 'a.txt') }] })
	assert good.disabled_reason == none
	for path in [os.join_path(member, '.git/config'), os.join_path(base, 'elsewhere.txt')] {
		bad := plugin_code_action_in('acme.x', roots.clone(), PluginCodeAction{ edits: [PathEdits{ path: path.clone() }] })
		assert bad.disabled_reason != none
	}
}

fn test_a_plugin_action_cannot_change_or_open_git_files() {
	root := make_fixture_root('git')
	defer { os.rmdir_all(root) or {} }
	os.mkdir_all(os.join_path(root, '.git/hooks')) or { panic(err) }
	os.write_file(os.join_path(root, '.git/config'), '[core]\n') or { panic(err) }
	for path in ['.git/config', '.GIT/config', '.git/hooks/pre-commit'] {
		for action in [PluginCodeAction{ edits: [PathEdits{ path: path.clone() }] },
			PluginCodeAction{ open: path.clone() },
			PluginCodeAction{ operations: [FileOperation{ path: path.clone(), text: 'x' }] },
			PluginCodeAction{ operations: [FileOperation{ kind: .rename, from: 'a.txt', to: path.clone() }] },
			PluginCodeAction{ operations: [FileOperation{ kind: .delete, path: path.clone() }] }] {
			offer := plugin_code_action('acme.x', root.clone(), action.clone())
			assert offer.disabled_reason != none
			assert (offer.edit or { panic('expected eager edit') }).files.len == 0
		}
	}
	$if !windows {
		os.symlink(os.join_path(root, '.git/config'), os.join_path(root, 'alias')) or { panic(err) }
		assert plugin_code_action('acme.x', root.clone(), PluginCodeAction{ open: 'alias' }).disabled_reason != none
	}
}

fn test_every_completion_kind_the_plugin_api_documents_is_understood() {
	kinds := ['text', 'method', 'function', 'constructor', 'field', 'variable', 'class', 'interface',
		'module', 'property', 'unit', 'value', 'enum', 'keyword', 'snippet', 'color', 'file',
		'reference', 'folder', 'enum-member', 'constant', 'struct', 'event', 'operator',
		'type-parameter']
	assert kinds.len == 25
	for name in kinds {
		assert plugin_completion_kind(name.clone()) != none
	}
	assert plugin_completion_kind('nonsense') == none
}

fn fixture_snapshot(_ string, doc u64) !Snapshot {
	return Snapshot{ doc: doc, path: '/p/main.v', language: 'v', text: 'obj.ab', version: 3 }
}

fn fixture_provider(kind ProviderKind) bool { return kind == .completion }

fn test_completion_resumes_only_incomplete_plugins_and_cleans_request_registration() {
	events := chan string{cap: 32}
	defer { events.close() }
	run := fn [events] (op Operation, call &Call, _ &CancellationToken) !Reply {
		events <- op.str()
		return match op {
			.refresh_injections { Reply{} }
			.injected_document { Reply{ doc: call.doc } }
			.completion {
				Reply{ completion: CompletionList{ items: [CompletionItem{ label: 'server' }] } }
			}
			else { return failure(.unavailable, 'not provided') }
		}
	}
	plugin := fn [events] (op PluginOperation, call &Call, _ &CancellationToken) !PluginReply {
		assert op == .completion
		if call.only.len == 0 {
			events <- 'all'
			return PluginReply{
				completion: PluginCompletionAnswer{
					items:      [
						PluginCompletion{ plugin: 'stable', item: PluginCompletionItem{ label: 'stable' } },
						PluginCompletion{ plugin: 'typing', item: PluginCompletionItem{ label: 'first' } },
					]
					incomplete: ['typing']
				}
			}
		}
		assert call.only == ['typing']
		events <- 'typing'
		return PluginReply{ completion: PluginCompletionAnswer{ items: [PluginCompletion{ plugin: 'typing', item: PluginCompletionItem{ label: 'last' } }] } }
	}
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{ run: run, snapshot: fixture_snapshot, available: fixture_provider, plugin: plugin })
	first := lsp_completion(&h, 'main', 4, 1, Pos{ col: 6 }, none) or { panic(err) }
	assert first.is_incomplete && first.items.len == 3
	assert h.request_count() == 0
	second := lsp_completion(&h, 'main', 5, 1, Pos{ col: 6 }, none) or { panic(err) }
	assert !second.is_incomplete && second.items.len == 3
	assert second.items[0].label == 'server' && second.items[1].label == 'stable' && second.items[2].label == 'last'
	assert <-events == 'refresh_injections'
	assert <-events == 'injected_document'
	assert <-events == 'completion'
	assert <-events == 'all'
	assert <-events == 'typing'
}

fn test_request_cleanup_on_refresh_error_and_cancellation() {
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{})
	if _, _ := begin_position_request(&h, 'main', 20, 1, Pos{}) {
		assert false
	}
	assert h.request_count() == 0
	cancel := h.begin_request(21)
	h.cancel_request(21)
	assert cancel.is_cancelled()
	h.end_request(21)
	assert h.request_count() == 0
}

fn test_indexed_validation_checks_hash_staleness_and_utf16_boundaries() {
	root := make_fixture_root('indexed')
	defer { os.rmdir_all(root) or {} }
	path := os.join_path(root, 'names.idx')
	os.write_file(path, '😀 x') or { panic(err) }
	h := new([Project{ window: 'main', root: root.clone(), trusted: true }], Services{})
	cancel := new_cancellation_token()
	valid := IndexedSymbol{
		files: [IndexedAnchors{
			path:   path.clone()
			hash:   snapshot_hash('😀 x')
			ranges: [
				span(0, 2),
				span(3, 4),
			]
		}]
	}
	validate_indexed_symbol(&h, 'main', &valid, &cancel) or { panic(err) }
	bad := IndexedSymbol{ files: [IndexedAnchors{ path: path.clone(), hash: snapshot_hash('😀 x'), ranges: [span(0, 1)] }] }
	if _ := validate_indexed_symbol(&h, 'main', &bad, &cancel) {
		assert false
	} else {
		assert as_error(err).kind == .invalid
	}
	os.write_file(path, 'changed') or { panic(err) }
	if _ := validate_indexed_symbol(&h, 'main', &valid, &cancel) {
		assert false
	} else {
		assert as_error(err).kind == .out_of_sync
	}
}

fn test_json_refactoring_arguments_are_validated_before_request_registration() {
	h := make_fixture_host()
	if _ := lsp_java_move_destinations(&h, 'main', 50, 1, 'move', '{bad') {
		assert false
	} else {
		assert as_error(err).kind == .invalid
	}
	assert h.request_count() == 0
	values := json_strings([json2.Any('a'), json2.Any(true)])
	assert values == ['"a"', 'true']
}

fn test_project_scoped_requests_cancel_when_window_changes_root_or_trust() {
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{})
	write_request := h.begin_project_request('main', 100) or { panic(err) }
	read_request := h.begin_project_read_request('main', 101) or { panic(err) }
	h.set_projects([Project{ window: 'main', root: '/p', trusted: false }])
	assert write_request.is_cancelled() && !read_request.is_cancelled()
	h.set_projects([Project{ window: 'main', root: '/other', trusted: true }])
	assert read_request.is_cancelled()
	h.end_request(100)
	h.end_request(101)
	assert h.request_count() == 0
}

fn test_refactoring_json_retains_full_width_ids_and_float_kinds() {
	value := json_argument('{"id":18446744073709551615,"negative":-9223372036854775808,"floating":2.0}') or { panic(err) }
	encoded := j_encode(&value)
	assert encoded.contains('18446744073709551615')
	assert encoded.contains('-9223372036854775808')
	assert encoded.contains('2.0')
	assert json_strings([j_clone(&value)])[0] == encoded
}

fn test_code_action_versions_are_checked_after_server_work() {
	versions := chan u32{cap: 1}
	versions <- u32(1)
	defer { versions.close() }
	snapshot := fn [versions] (_ string, doc u64) !Snapshot {
		version := <-versions
		versions <- version
		return Snapshot{ doc: doc, path: '/p/a', text: 'text', version: version }
	}
	run := fn [versions] (op Operation, call &Call, _ &CancellationToken) !Reply {
		match op {
			.refresh_injections { return Reply{} }
			.injected_document { return Reply{ doc: call.doc } }
			.injected_request_range { return Reply{ range: call.range } }
			.code_actions {
				_ := <-versions
				versions <- u32(2)
				return Reply{ actions: [CodeAction{ title: 'Fix', edit: WorkspaceEdit{} }] }
			}
			else { return failure(.unavailable, 'unexpected operation') }
		}
	}
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{ run: run, snapshot: snapshot })
	if _ := lsp_code_actions(&h, 'main', 1, Range{}, []) {
		assert false
	} else {
		assert as_error(err).kind == .out_of_sync
	}
}

fn test_ruff_missing_tool_becomes_disabled_without_masking_protocol_errors() {
	run := fn (op Operation, _ &Call, _ &CancellationToken) !Reply {
		assert op == .python_import_edits
		return HostError{ kind: .unavailable, missing_tool: true, message: 'missing executable' }
	}
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{ run: run })
	cancel := new_cancellation_token()
	absent := Answer{ failure: failure(.unavailable, 'no server') }
	out := with_ruff_organize_imports(&h, 'main', 1, [organize_imports], &absent, &cancel) or { panic(err) }
	assert out.len == 1 && out[0].disabled_reason != none && out[0].edit == none
	bad := Answer{ failure: failure(.protocol, 'server rejected input') }
	if _ := with_ruff_organize_imports(&h, 'main', 1, [organize_imports], &bad, &cancel) {
		assert false
	} else {
		assert as_error(err).kind == .protocol
	}
}

fn test_action_edit_precedes_followup_and_unprovided_client_command_is_skipped() {
	events := chan string{cap: 10}
	defer { events.close() }
	run := fn [events] (op Operation, _ &Call, _ &CancellationToken) !Reply {
		events <- op.str()
		if op in [.apply_edit, .provides_command] { return Reply{} }
		return failure(.invalid, 'unexpected server command')
	}
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{ run: run })
	action := CodeAction{ server: 7, edit: WorkspaceEdit{}, command: Command{ command: '_typescript.didOrganizeImports' } }
	lsp_apply_code_action(&h, 'main', 1, action) or { panic(err) }
	assert <-events == 'apply_edit'
	assert <-events == 'provides_command'
}

fn test_library_source_download_selects_dependency_owner_and_profiles() {
	run := fn (op Operation, call &Call, _ &CancellationToken) !Reply {
		match op {
			.library_plan {
				return Reply{
					library: LibraryPlan{
						archive:    '/m2/g/a.jar'
						repository: '/m2'
						artifact:   MavenArtifact{ group: 'g', name: 'a' }
						projects:   [
							MavenOwner{ path: '/p/first' },
							MavenOwner{ path: '/p/owner', dependencies: [MavenArtifact{ group: 'g', name: 'a' }], options: ['-q'] },
						]
						profiles:   ['dev', 'extra']
					}
				}
			}
			.download_sources {
				assert call.owner.path == '/p/owner'
				assert call.owner.options == ['-q', '-Pdev,extra']
				return Reply{ path: '/m2/g/a-sources.jar' }
			}
			.library_source_location {
				assert call.path == '/m2/g/a-sources.jar'
				return Reply{ location: loc('/p/Source.java', 0) }
			}
			else { return failure(.invalid, 'unexpected operation') }
		}
	}
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{ run: run })
	found := lsp_library_sources(&h, 'main', 90, 'jdt://contents/A', Pos{}, none) or { panic(err) }
	assert (found.value or { panic('missing location') }).path == '/p/Source.java'
	assert h.request_count() == 0
}

fn test_implementation_groups_join_in_input_order_and_keep_successful_groups() {
	run := fn (op Operation, call &Call, _ &CancellationToken) !Reply {
		match op {
			.refresh_injections { return Reply{} }
			.injected_document {
				return Reply{ doc: if call.pos.col % 2 == 0 { u64(2) } else { u64(3) } }
			}
			.implementations {
				if call.doc == 3 { return failure(.protocol, 'one embedded server failed') }
				mut groups := [][]Location{}
				for pos in call.positions {
					groups << [Location{ path: '/p/found', range: Range{ start: pos, end: pos } }]
				}
				return Reply{ groups: groups }
			}
			else { return failure(.invalid, 'unexpected operation') }
		}
	}
	h := new([Project{ window: 'main', root: '/p', trusted: true }], Services{ run: run })
	out := lsp_implementations(&h, 'main', 77, 1, [Pos{ col: 2 }, Pos{ col: 1 }, Pos{ col: 0 }]) or { panic(err) }
	assert out.len == 3 && out[0][0].range.start.col == 2 && out[1].len == 0 && out[2][0].range.start.col == 0
	assert h.request_count() == 0
}
