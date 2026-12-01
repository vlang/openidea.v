// vtest vflags: -ownership
module lspmanager

import os
import rand
import time
import x.json2

fn fixture_dir() string {
	path := os.join_path(os.temp_dir(), 'openidea-lsp-${rand.uuid_v4()}')
	os.mkdir_all(path.clone()) or { panic(err) }
	return path
}

fn fixture_manager(root string) LspManager {
	return new(root, [LanguageDefinition{ id: 'go', extensions: ['go'], servers: [LanguageServerConfig{ name: 'gopls', command: 'gopls', root_markers: [
		'go.work',
		'go.mod',
	] }] }])
}

fn fixture_route(manager &LspManager, path string) u64 {
	config := LanguageServerConfig{ name: 'gopls', command: 'gopls', root_markers: [
		'go.work',
		'go.mod',
	] }
	return manager.server_for(&config, 'go', path)
}

fn fixture_module(root string, name string) string {
	dir := os.join_path(root, name)
	os.mkdir_all(dir.clone()) or { panic(err) }
	os.write_file(os.join_path(dir.clone(), 'go.mod'), 'module example.test/${name}\n') or { panic(err) }
	return os.join_path(dir, 'main.go')
}

fn test_sdk_configuration_fields_survive_independent_snapshots() {
	original := LanguageServerConfig{
		name: 'vtsls'
		command: 'vtsls'
		requires_env: ['NODE_HOME']
		max_java: u32(21)
		display_name: 'Workspace TypeScript'
		pinned: 'managed-vtsls'
		resync_on_configuration: true
		tsserver_project_extras: ProjectExtras{
			extensions: ['.vue']
			paths: {'@app/*': ['src/*']}
		}
	}
	mut snapshot := original.clone()
	assert snapshot.requires_env == ['NODE_HOME']
	assert snapshot.max_java == ?u32(21)
	assert snapshot.display_name == ?string('Workspace TypeScript')
	assert snapshot.pinned == ?string('managed-vtsls')
	assert snapshot.resync_on_configuration
	snapshot.requires_env[0] = 'NEW_NODE_HOME'
	snapshot.tsserver_project_extras.extensions[0] = '.svelte'
	snapshot.tsserver_project_extras.paths['@app/*'][0] = 'changed/*'
	snapshot.display_name = 'Updated TypeScript'
	assert original.requires_env == ['NODE_HOME']
	assert original.tsserver_project_extras.extensions == ['.vue']
	assert original.tsserver_project_extras.paths['@app/*'] == ['src/*']
	assert original.display_name == ?string('Workspace TypeScript')
}

fn test_source_kinds_skip_diagnostics() {
	assert source_actions_only(['source.organizeImports'])
	assert source_actions_only(['source', 'source.fixAll'])
	assert !source_actions_only([]string{})
	assert !source_actions_only(['quickfix'])
	assert !source_actions_only(['source.organizeImports', 'refactor'])
	assert !source_actions_only(['sourcefoo'])
}

fn test_incremental_content_does_not_build_the_full_document() {
	mut full := []json2.Any{}
	event := obj({
		'range': range_json(Range{ end: Pos{ col: 1 } })
		'text':  json2.Any('x')
	})
	events := {
		u8(16): [j_clone(&event)]
	}
	result := did_change_content(.incremental, true, 16, &events, mut full, '1 MB document')
	assert result == arr([j_clone(&event)])
	assert full.len == 0
}

fn test_full_sync_reuses_the_full_document_payload() {
	mut full := []json2.Any{}
	events := map[u8][]json2.Any{}
	first := did_change_content(.full, true, 16, &events, mut full, 'whole document')
	second := did_change_content(.full, true, 16, &events, mut full, 'whole document')
	assert first == arr([obj({
		'text': json2.Any('whole document')
	})])
	assert second == first
	assert full.len == 1
}

fn test_out_of_sync_incremental_change_sends_the_full_document() {
	mut full := []json2.Any{}
	events := map[u8][]json2.Any{}
	result := did_change_content(.incremental, false, 16, &events, mut full, 'whole document')
	assert result == arr([obj({
		'text': json2.Any('whole document')
	})])
}

fn test_external_go_file_reuses_first_module_without_creating_another_server() {
	root := fixture_dir()
	cache := fixture_dir()
	defer {
		os.rmdir_all(root.clone()) or {}
		os.rmdir_all(cache.clone()) or {}
	}
	a := fixture_module(root.clone(), 'a')
	b := fixture_module(root.clone(), 'b')
	dependency := os.join_path(cache.clone(), 'dependency.go')
	for order in [[a.clone(), b.clone()], [b.clone(), a.clone()]] {
		manager := fixture_manager(root.clone())
		first := fixture_route(&manager, order[0].clone())
		second := fixture_route(&manager, order[1].clone())
		assert first != second
		assert fixture_route(&manager, dependency.clone()) == first
		assert fixture_route(&manager, dependency.clone()) == first
		assert manager.servers().len == 2
	}
}

fn test_external_go_file_restored_first_keeps_project_root_fallback() {
	root := fixture_dir()
	cache := fixture_dir()
	defer {
		os.rmdir_all(root.clone()) or {}
		os.rmdir_all(cache.clone()) or {}
	}
	a := fixture_module(root.clone(), 'a')
	dependency := os.join_path(cache.clone(), 'dependency.go')
	manager := fixture_manager(root.clone())
	restored := fixture_route(&manager, dependency.clone())
	restored_server := manager.server(restored) or { panic('missing') }
	assert restored_server.root == root
	consumer := fixture_route(&manager, a)
	assert consumer != restored
	assert fixture_route(&manager, dependency.clone()) == restored
	assert manager.servers().len == 2
}

fn owned_feature_worker(manager LspManager) bool {
	token := new_cancellation_token()
	manager.completion(1, Pos{}, none, &token) or {}
	manager.hover(1, Pos{}, &token) or {}
	manager.code_lens(1) or {}
	manager.workspace_symbols(''.to_owned(), &token) or {}
	manager.call_hierarchy(1, Pos{}, .incoming, &token) or {}
	manager.restart(1) or {}
	manager.semantic_tokens(1) or {}
	manager.code_actions(1, Range{}, []string{}) or {}
	manager.will_rename_files([]FileMove{}, &token) or {}
	manager.shutdown_all()
	return true
}

fn assert_send(manager LspManager) thread bool { return spawn owned_feature_worker(manager) }

fn test_futures_are_send() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	manager := new(root.clone(), []LanguageDefinition{})
	worker := assert_send(manager.clone())
	assert worker.wait()
}

fn test_owned_state_and_cancellation_clones_share_only_explicit_handles() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	manager := new(root.clone(), []LanguageDefinition{})
	other := manager.clone()
	assert manager.first_message('gopls'.to_owned(), 'hello'.to_owned())
	assert !other.first_message('gopls'.to_owned(), 'hello'.to_owned())
	assert other.shown_message_containing('gopls'.to_owned(), 'ell'.to_owned())
	token := new_cancellation_token()
	clone := token.clone()
	clone.cancel()
	assert token.is_cancelled()
}

fn test_utf_position_conversions_and_invalid_change() {
	text := 'a😀éz\nend'.to_owned()
	assert convert_position(text.clone(), Pos{ col: 3 }, .utf16, .utf8) == Pos{ col: 5 }
	assert convert_position(text.clone(), Pos{ col: 3 }, .utf16, .utf32) == Pos{ col: 2 }
	assert byte_offset(text.clone(), Pos{ col: 2 }, .utf16) == none
	change := AppliedChange{ range: Range{ start: Pos{ col: 1 }, end: Pos{ col: 3 } }, text: 'x' }
	edited := apply_change(text.clone(), &change) or { panic(err) }
	assert edited == 'axéz\nend'
	invalid := AppliedChange{ range: Range{ start: Pos{ line: 9 }, end: Pos{ line: 9 } }, text: 'x' }
	if _ := apply_change(text, &invalid) {
		assert false
	}
}

fn test_outcome_success_wins_and_cancellation_precedes_error() {
	mut outcome := new_outcome()
	outcome.fail(failure(.protocol, 'first'))
	outcome.fail(cancelled())
	outcome.fail(failure(.unavailable, 'last'))
	if _ := outcome.finish(j_null()) {
		assert false
	} else {
		assert is_cancelled(err)
	}
	outcome.value = arr([]json2.Any{})
	value := outcome.finish(j_null()) or { panic(err) }
	assert value == arr([]json2.Any{})
}

struct Notice {
	method string
	params json2.Any
}

fn fixture_external(symbol string, value json2.Any) !json2.Any {
	if symbol == 'virtual_doc::normalize_uris' { return value }
	if symbol == 'injections::bound_completion' { return field(&value, 'item') }
	return j_null()
}

fn ready_fixture(root string, services Services, encoding Encoding) (LspManager, u64) {
	manager := with_launcher(root.clone(), [LanguageDefinition{ id: 'go', extensions: ['go'] }], services)
	config := LanguageServerConfig{ name: 'gopls', command: 'gopls' }
	id := manager.route(&config, 'go', os.join_path(root, 'main.go'))
	mut server := manager.server(id) or { panic('missing server') }
	server.peer = 1
	server.status = .ready
	server.generation = 1
	server.caps = ServerCaps{ raw: obj({
		'completionProvider': obj({})
		'referencesProvider': json2.Any(true)
		'colorProvider':      json2.Any(true)
	}), open_close: true, sync_kind: .incremental, encoding: encoding }
	manager.save_server(server)
	return manager, id
}

fn test_document_changes_encode_incremental_ranges_and_close_current_generation() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	notices := chan Notice{cap: 20}
	services := Services{ external: fixture_external, notify: fn [notices] (_ u64, method string, params json2.Any) ! {
		notices <- Notice{ method: method, params: params }
	} }
	manager, id := ready_fixture(root.clone(), services, .utf8)
	manager.attach(7, os.join_path(root.clone(), 'main.go'), 'file:///main.go', 'go', 1, 'a😀b', [id])
	changes := [AppliedChange{ range: Range{ start: Pos{ col: 1 }, end: Pos{ col: 3 } }, text: 'x' }]
	manager.did_change(7, 2, &changes, fn () string {
		panic('incremental edit must not request the full text')
		return ''
	})
	text := manager.text_for_path(os.join_path(root.clone(), 'main.go')) or { panic('missing text') }
	assert text == 'axb'
	manager.did_close(7)
	opened := <-notices
	changed := <-notices
	closed := <-notices
	assert opened.method == 'textDocument/didOpen'
	assert changed.method == 'textDocument/didChange'
	assert closed.method == 'textDocument/didClose'
	range := j_ptr(&changed.params, '/contentChanges/0/range') or { panic('missing range') }
	assert json_range(&range) == Range{ start: Pos{ col: 1 }, end: Pos{ col: 5 } }
}

fn test_stale_requests_retry_twice_and_real_cancellation_is_observed() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	count := chan int{cap: 1}
	count <- 0
	services := Services{
		external: fixture_external
		request:  fn [count] (_ u64, _ string, _ json2.Any, token &CancellationToken, _ time.Duration) !json2.Any {
			if token.is_cancelled() { return cancelled() }
			current := <-count
			count <- current + 1
			if current < 2 { return cancelled() }
			return json2.Any('ok')
		}
	}
	manager, id := ready_fixture(root.clone(), services, .utf16)
	server := manager.server(id) or { panic('missing') }
	target := Target{ server: server }
	value := manager.call_retrying(&target, 'textDocument/semanticTokens/full', obj({}), default_timeout) or { panic(err) }
	assert value == json2.Any('ok')
	calls := <-count
	count <- calls
	assert calls == 3
	token := new_cancellation_token()
	token.cancel()
	if _ := manager.call(&target, 'anything', obj({}), &token, default_timeout) {
		assert false
	} else {
		assert is_cancelled(err)
	}
}

fn test_virtual_cache_is_bounded_and_notes_original_server() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	manager := new(root.clone(), []LanguageDefinition{})
	for i in 0 .. virtual_cache_limit + 1 {
		manager.store_virtual('test:${i}', 'text'.to_owned(), none, none, []string{}, 7, server_text())
	}
	mut state := <-manager.cell.get().state
	assert state.virtual_docs.len == 1
	assert state.virtual_origins['test:256'] == 7
	manager.cell.get().state <- state
}

fn test_file_watch_skips_open_changes_but_delivers_deletions() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	notices := chan Notice{cap: 10}
	services := Services{ external: fixture_external, notify: fn [notices] (_ u64, method string, params json2.Any) ! {
		notices <- Notice{ method: method, params: params }
	} }
	manager, id := ready_fixture(root.clone(), services, .utf16)
	path := os.join_path(root.clone(), 'main.go')
	manager.attach(1, path.clone(), path_uri(path.clone()), 'go', 1, 'package main', [id])
	_ = <-notices
	manager.watched_files_changed([path.clone()], [path.clone()], [path.clone()], []string{})
	notice := <-notices
	assert notice.method == 'workspace/didChangeWatchedFiles'
	changes := field(&notice.params, 'changes')
	assert j_array(&changes).len == 1
	kind := j_ptr(&notice.params, '/changes/0/type') or { panic('no kind') }
	assert integer(&kind) == 3
}

fn test_sample_files_skips_build_and_hidden_directories() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	for name in ['.hidden', 'node_modules', 'target', 'src'] {
		dir := os.join_path(root.clone(), name.clone())
		os.mkdir_all(dir.clone()) or { panic(err) }
		os.write_file(os.join_path(dir, 'a.v'), 'module a') or { panic(err) }
	}
	files := sample_files(root.clone(), 100)
	assert files.len == 1
	assert files[0].ends_with('/src/a.v')
	assert sample_files(root.clone(), 0).len == 0
}

fn test_settings_merge_and_removed_java_source_paths_force_restart() {
	config := LanguageServerConfig{ name: 'jdtls', initialization_options: obj({
		'settings': obj({
			'java': obj({
				'project': obj({
					'sourcePaths': arr([json2.Any('src')])
				})
				'format':  obj({
					'enabled': json2.Any(true)
				})
			})
		})
	}), settings: obj({
		'settings': obj({
			'java': obj({
				'format': obj({
					'enabled': json2.Any(false)
				})
			})
		})
		'java':     obj({
			'completion': obj({
				'enabled': json2.Any(true)
			})
		})
	}) }
	merged := all_settings(&config)
	enabled := j_ptr(&merged, '/java/format/enabled') or { panic('missing merged flag') }
	assert j_bool(&enabled) == ?bool(false)
	completion := j_ptr(&merged, '/java/completion/enabled') or { panic('missing direct flag') }
	assert j_bool(&completion) == ?bool(true)
	assert j_ptr(&merged, '/java/project/sourcePaths') != none
	next := LanguageServerConfig{ name: 'jdtls', settings: obj({
		'java': obj({
			'completion': obj({
				'enabled': json2.Any(true)
			})
		})
	}) }
	assert source_paths_removed(&config, &next)
	other := LanguageServerConfig{ name: 'gopls', initialization_options: j_clone(&config.initialization_options) }
	assert !source_paths_removed(&other, &next)
}

fn test_rename_retries_the_widened_query() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	count := chan int{cap: 1}
	count <- 0
	services := Services{
		external: fn (symbol string, value json2.Any) !json2.Any {
			if symbol == 'scope::open_candidates' {
				return obj({
					'queryAgain': json2.Any(true)
				})
			}
			if symbol == 'virtual_doc::normalize_uris' { return value }
			return j_null()
		}
		request:  fn [count] (_ u64, _ string, _ json2.Any, _ &CancellationToken, _ time.Duration) !json2.Any {
			n := <-count
			count <- n + 1
			if n in [1, 2] { return cancelled() }
			return obj({
				'changes': obj({
					'file:///main.go': arr([obj({
						'range': range_json(Range{})
						'newText': json2.Any(n.str())
					})])
				})
			})
		}
	}
	manager, id := ready_fixture(root.clone(), services, .utf16)
	server := manager.server(id) or { panic('missing server') }
	t := Target{ server: server }
	token := new_cancellation_token()
	snap := DocSnap{ path: 'main.go', uri: 'file:///main.go', text: 'name', language: 'go' }
	result := manager.rename_on(&snap, &t, Pos{}, 'changed', &token) or { panic(err) }
	calls := <-count
	count <- calls
	assert calls == 4
	round := j_ptr(&result.edit, '/files/0/edits/0/newText') or { panic('missing edit') }
	assert j_string(&round) == ?string('3')
}

fn test_angular_rename_stays_in_its_native_scope() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	services := Services{
		external: fn (symbol string, value json2.Any) !json2.Any {
			assert !symbol.starts_with('scope::') && !symbol.starts_with('go_scope::')
			if symbol == 'virtual_doc::normalize_uris' { return value }
			return j_null()
		}
		request:  fn (_ u64, _ string, _ json2.Any, _ &CancellationToken, _ time.Duration) !json2.Any {
			return obj({
				'files': arr([]json2.Any{})
			})
		}
	}
	manager, id := ready_fixture(root.clone(), services, .utf16)
	mut server := manager.server(id) or { panic('missing server') }
	server.name = 'angular'
	server.indexing = true
	t := Target{ server: server }
	token := new_cancellation_token()
	snap := DocSnap{ path: 'component.ts', uri: 'file:///component.ts', text: 'name', language: 'typescript' }
	result := manager.rename_on(&snap, &t, Pos{}, 'changed', &token) or { panic(err) }
	assert result.incomplete == ?string('indexing')
}

fn test_launch_context_is_weak_generation_checked_and_delivers_applied_edits() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	manager, id := ready_fixture(root.clone(), Services{ external: fixture_external }, .utf16)
	manager.set_apply_edit_hook(fn (edit json2.Any) bool {
		files := array_field(&edit, 'files')
		return files.len == 1 && txt(&files[0], 'kind') == 'edit'
	})
	context := LaunchContext{ manager: manager.cell.downgrade(), server: id, generation: 1 }
	reply := context.request('workspace/applyEdit', obj({
		'edit': obj({
			'changes': obj({
				'file:///main.go': arr([obj({
					'range': range_json(Range{})
					'newText': json2.Any('first')
				})])
			})
		})
	})) or { panic(err) }
	assert j_flag(&reply, 'applied')
	context.stderr('compiler message'.to_owned())
	server := manager.server(id) or { panic('missing server') }
	assert server.stderr == ['compiler message']
	stale := LaunchContext{ manager: manager.cell.downgrade(), server: id, generation: 0 }
	if _ := stale.request('workspace/applyEdit', obj({})) {
		assert false
	} else {
		assert is_cancelled(err)
	}
}

fn test_close_policy_receives_exit_code_without_invented_retries() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	received := chan int{cap: 1}
	services := Services{ external: fixture_external, on_closed: fn [received] (_ &Server, _ u64, code ?int) !ClosedDecision {
		received <- (code or { -1 })
		return ClosedDecision{ status: .crashed, message: 'process failed' }
	} }
	manager, id := ready_fixture(root.clone(), services, .utf16)
	manager.on_instance_closed(id, 1, 42)
	assert <-received == 42
	server := manager.server(id) or { panic('missing server') }
	assert server.status == .crashed
	assert server.start_error == 'process failed'
}

fn test_reconfigure_merges_live_settings_and_restarts_for_removed_source_paths() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	notices := chan Notice{cap: 16}
	next_settings := chan json2.Any{cap: 1}
	launch_attempt := chan bool{cap: 1}
	config := LanguageServerConfig{ name: 'jdtls', command: 'jdtls', settings: obj({
		'java': obj({
			'project': obj({
				'sourcePaths': arr([json2.Any('src')])
			})
			'format':  obj({
				'enabled': json2.Any(true)
			})
		})
	}) }
	next_settings <- obj({
		'settings': obj({
			'java': obj({
				'project': obj({
					'sourcePaths': arr([json2.Any('src')])
				})
				'format':  obj({
					'enabled': json2.Any(false)
				})
			})
		})
	})
	services := Services{
		external: fixture_external
		launch:   fn [launch_attempt] (_ &LanguageServerConfig, _ string, _ &CancellationToken, _ LaunchContext) !LaunchResult {
			launch_attempt <- true
			return failure(.unavailable, 'mock launch stopped after restart was requested')
		}
		notify:   fn [notices] (_ u64, method string, params json2.Any) ! {
			notices <- Notice{ method: method, params: params }
		}
		request:  fn [notices] (_ u64, method string, params json2.Any, _ &CancellationToken, _ time.Duration) !json2.Any {
			notices <- Notice{ method: method, params: params }
			return j_null()
		}
		closed:   fn (_ u64, _ time.Duration) !int { return 0 }
		kill:     fn (_ u64, _ bool) ! {}
	}
	manager := with_launcher(root.clone(), [LanguageDefinition{ id: 'java', extensions: ['java'], servers: [config.clone()] }], services)
	id := manager.route(&config, 'java', os.join_path(root.clone(), 'Main.java'))
	mut initial := manager.server(id) or { panic('missing server') }
	initial.status = .ready
	initial.generation = 1
	initial.peer = 1
	manager.save_server(initial)
	manager.set_config_hook(fn [next_settings] (mut c LanguageServerConfig, _ string) {
		settings := <-next_settings
		c.settings = j_clone(&settings)
		next_settings <- settings
	})
	manager.reconfigure()
	configured := <-notices
	assert configured.method == 'workspace/didChangeConfiguration'
	enabled := j_ptr(&configured.params, '/settings/java/format/enabled') or { panic('missing flattened configuration') }
	assert j_bool(&enabled) == ?bool(false)
	unchanged := manager.server(id) or { panic('missing server') }
	assert unchanged.generation == 1
	assert unchanged.status == .ready
	_ = <-next_settings
	next_settings <- obj({
		'java': obj({
			'format': obj({
				'enabled': json2.Any(false)
			})
		})
	})
	manager.reconfigure()
	shutdown := <-notices
	exiting := <-notices
	assert shutdown.method == 'shutdown'
	assert exiting.method == 'exit'
	assert <-launch_attempt
	restarted := manager.server(id) or { panic('missing restarted server') }
	assert restarted.generation == 2
}

fn test_startup_runs_language_hooks_before_publishing_ready_generation() {
	for name in ['jdtls', 'arduino-language-server'] {
		root := fixture_dir()
		defer { os.rmdir_all(root.clone()) or {} }
		steps := chan string{cap: 32}
		requests := chan json2.Any{cap: 1}
		services := Services{
			available: fn (_ &LanguageServerConfig, _ string) bool { return true }
			launch:    fn [steps] (_ &LanguageServerConfig, _ string, _ &CancellationToken, context LaunchContext) !LaunchResult {
				steps <- 'launch'.to_owned()
				context.stderr('starting'.to_owned())
				return LaunchResult{ peer: 1, pid: 123 }
			}
			external:  fn [steps] (symbol string, value json2.Any) !json2.Any {
				steps <- symbol.clone()
				if symbol == 'jdtls::source_trigger' { return json2.Any('/workspace/Trigger.java') }
				if symbol == 'arduino::sanitize_server_capabilities' {
					return obj({
						'hoverProvider':    json2.Any(true)
						'textDocumentSync': json2.Any(2)
					})
				}
				if symbol == 'arduino::configure_client_capabilities' { return value }
				return j_null()
			}
			request:   fn [steps, requests] (_ u64, method string, params json2.Any, _ &CancellationToken, _ time.Duration) !json2.Any {
				assert method == 'initialize'
				steps <- method
				requests <- params
				return obj({
					'capabilities': obj({
						'textDocumentSync': json2.Any(2)
					})
				})
			}
			notify:    fn [steps] (_ u64, method string, _ json2.Any) ! { steps <- method }
			kill:      fn (_ u64, _ bool) ! {}
		}
		config := LanguageServerConfig{ name: name.clone(), command: name.clone(), settings: if name == 'jdtls' {
			obj({
				'java': obj({
					'project': obj({
						'sourcePaths': arr([json2.Any('src')])
					})
				})
			})
		} else {
			j_null()
		} }
		manager := with_launcher(root.clone(), []LanguageDefinition{}, services)
		id := manager.route(&config, 'java', os.join_path(root.clone(), 'Main.java'))
		mut starting := manager.server(id) or { panic('missing server') }
		starting.status = .starting
		starting.generation = 1
		manager.save_server(starting)
		manager.run_instance(id, 1)
		initialized := <-requests
		server := manager.server(id) or { panic('missing ready server') }
		assert server.status == .ready
		assert server.generation == 1
		assert server.stderr == ['starting']
		mut observed := []string{}
		for steps.len > 0 { observed << <-steps }
		assert observed.index('launch') < observed.index('initialize')
		assert observed.index('initialize') < observed.index('initialized')
		assert observed.index('initialized') < observed.index('workspace/didChangeConfiguration')
		if name == 'jdtls' {
			assert observed.index('jdtls::source_trigger') < observed.index('initialize')
			triggers := j_ptr(&initialized, '/initializationOptions/triggerFiles') or { panic('missing trigger files') }
			assert triggers == arr([json2.Any('file:///workspace/Trigger.java')])
		} else {
			assert observed.index('initialize') < observed.index('arduino::sanitize_server_capabilities')
			assert observed.index('arduino::sanitize_server_capabilities') < observed.index('initialized')
			assert server.caps.has('hoverProvider')
		}
	}
}

fn test_routing_uses_the_outermost_matching_json_root_marker() {
	dir := fixture_dir()
	defer { os.rmdir_all(dir.clone()) or {} }
	root := os.real_path(dir)
	app := os.join_path(root, 'app')
	child := os.join_path(app, 'child')
	os.mkdir_all(child.clone()) or { panic(err) }
	os.write_file(os.join_path(app.clone(), 'package.json'), '{"eslintConfig":{"root":true}}') or {
		panic(err)
	}
	os.write_file(os.join_path(child.clone(), 'package.json'), '{"eslintConfig":{}}') or {
		panic(err)
	}
	manager := new(root, [])
	config := LanguageServerConfig{
		name: 'eslint'
		command: 'vscode-eslint-language-server'
		root_markers: ['package.json#eslintConfig']
		require_root_marker: true
	}
	id := manager.route(&config, 'javascript', os.join_path(child, 'index.js'))
	routed := manager.server(id) or { panic('missing routed server') }
	assert routed.root == app
}

fn test_completion_converts_wire_defaults_in_the_manager() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	services := Services{
		external: fixture_external
		notify: fn (_ u64, _ string, _ json2.Any) ! {}
		request: fn (_ u64, method string, _ json2.Any, _ &CancellationToken, _ time.Duration) !json2.Any {
			assert method == 'textDocument/completion'
			return json2.decode[json2.Any](r'{
				"isIncomplete":true,
				"itemDefaults":{"editRange":{"start":{"line":0,"character":4},"end":{"line":0,"character":6}},"insertTextFormat":2},
				"items":[{"label":"call","kind":3,"textEditText":"call(${1:arg})$0"}]
			}')!
		}
	}
	manager, id := ready_fixture(root.clone(), services, .utf8)
	path := os.join_path(root.clone(), 'main.go')
	manager.attach(1, path.clone(), path_uri(path.clone()), 'go', 1, '😀xy', [id])
	token := new_cancellation_token()
	got := manager.completion(1, Pos{col: 4}, none, &token)!
	assert got.is_incomplete && got.items.len == 1
	item := got.items[0]
	assert txt(&item, 'insertText') == r'call(${1:arg})$0'
	assert j_flag(&item, 'isSnippet')
	assert txt(&item, 'kind') == 'function'
	range := field(&item, 'replaceRange')
	assert json_range(&range) == Range{start: Pos{col: 2}, end: Pos{col: 4}}
}
