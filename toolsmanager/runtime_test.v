module toolsmanager

import crypto.sha256
import os
import rand
import time
import toolregistry

fn temporary() string {
	path := os.join_path(os.temp_dir(), 'toolsmanager-${rand.uuid_v4()}')
	os.mkdir_all(path) or { panic(err) }
	return path
}

fn write_fixture(path string, text string) {
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path, text) or { panic(err) }
}

struct RecordingSink {
	events chan []InstallEvent
}

fn new_recording_sink() RecordingSink {
	events := chan []InstallEvent{cap: 1}
	events <- []InstallEvent{}
	return RecordingSink{ events: events }
}

fn (s &RecordingSink) emit(event &InstallEvent) {
	mut events := <-s.events
	events << event.clone()
	s.events <- events
}

fn (s &RecordingSink) texts() []string {
	events := <-s.events
	mut texts := []string{}
	for event in events { texts << event.text.clone() }
	s.events <- events
	return texts
}

struct DownloadHost {
	MissingHost
	candidates     []Candidate
	reports        chan []string
	responses      map[string]string
	failures       map[string]ErrorKind
	cancel_url     string
	checksum       string
	checksum_error bool
}

fn report_channel() chan []string {
	records := chan []string{cap: 1}
	records <- []string{}
	return records
}

fn (h &DownloadHost) record(text string) {
	mut reports := <-h.reports
	reports << text
	h.reports <- reports
}

fn (h &DownloadHost) mirror_candidates(_ &string, _ &DownloadSettings) []Candidate {
	return h.candidates.clone()
}

fn (h &DownloadHost) mirror_report(mirror &string, succeeded bool) {
	h.record('report:${*mirror}:${succeeded}')
}

fn (h &DownloadHost) http_download(_ &Http, url &string, path &string, _ ?u64, cancel &CancellationToken, _ &Sink) ! {
	h.record('download:${*url}:${os.exists(*path)}')
	text := h.responses[*url] or { 'partial'.to_owned() }
	os.write_file(*path, text.clone())!
	if *url == h.cancel_url {
		cancel.cancel()
		return
	}
	if kind := h.failures[*url] { return failure(kind, 'fixture ${*url}') }
}

fn (h &DownloadHost) http_get(_ &Http, url &string, _ &CancellationToken) !string {
	h.record('get:${*url}')
	if h.checksum_error { return failure(.io, 'checksum unavailable') }
	return h.checksum.clone()
}

fn (_ &DownloadHost) parse_checksum(text &string, _ &string) ?string {
	if text.len == 64 { return text.clone() }
	return none
}

fn test_parse_versions_and_scoped_package_names() {
	cases := {
		'typescript@6':             'typescript'
		'@vue/language-server':     '@vue/language-server'
		'@vue/language-server@2.1': '@vue/language-server'
		'a':                        'a'
	}
	for input, want in cases {
		assert npm_name(&input) == want
	}
	versions := {
		'tool (v0.16.1), other': '0.16.1'
		'release V2024-12-18:':  '2024-12-18'
		'version 1.2.3; ready':  '1.2.3'
		'tool\u20031.4.2':       '1.4.2'
		'x 1.2.3+dev_2':         '1.2.3+dev_2'
	}
	for input, want in versions {
		assert (parse_version(&input) or { '' }) == want, input
	}
	invalid := 'build 123 1.a invalid.1'
	assert parse_version(&invalid) == none
}

fn test_managed_dirs_use_fallback_and_deduplicate() {
	root := '/fixture/tools'
	spec := toolregistry.ToolSpec{ name: 'x', method: toolregistry.GemActive{ gem: 'x' }, fallback: toolregistry.PipVenv{ package: 'x' } }
	assert (managed_bin_dir(&root, &spec, toolregistry.Platform{ os: .windows, arch: .x64 }) or { '' }) == '/fixture/tools/x/venv/Scripts'
	dirs := bin_dirs_in(&root, toolregistry.Platform{ os: .linux, arch: .x64 })
	mut count := 0
	for dir in dirs { if dir == '/fixture/tools/node_modules/.bin' { count++ } }
	assert count == 1
}

fn test_usage_precedence_fallbacks_companions_and_plugins() {
	langs := [
		LanguageConfig{
			name:             'One'
			formatter:        'same'
			language_servers: [
				LanguageServer{ name: 'same', command: 'server', args: ['first'] },
				LanguageServer{ name: 'jdtls', command: 'jdtls', args: ['head'] },
				LanguageServer{ name: 'backup', command: 'backup', fallback: true, features: ['rename'] },
			]
		},
		LanguageConfig{ name: 'Two', language_servers: [LanguageServer{ name: 'same', command: 'server2', args: ['second'] }], debugger: Debugger{ adapter: 'same', command: 'debugger', install_hint: 'manual' } },
	]
	usage := usages(&langs)
	assert usage['same'].languages == ['One', 'Two']
	assert (usage['same'].kind or { panic('kind') }) == toolregistry.ToolKind.formatter
	assert usage['same'].args == ['first']
	assert usage['jdtls'].alternatives == ['jdtls', 'backup']
	assert usage['backup'].companion
	assert (usage['debugger'].kind or { panic('kind') }) == toolregistry.ToolKind.debugger
	assert usage['lombok'].languages == ['One']
}

fn test_mirror_checksum_mismatch_retries_official_and_cleans_partial() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	records := report_channel()
	host := DownloadHost{
		reports:    records
		candidates: [
			Candidate{ url: 'mirror', mirror: 'proxy', description: 'proxy' },
			Candidate{ url: 'official', description: 'official' },
		]
		responses:  {
			'mirror':   'wrong'
			'official': 'correct'
		}
	}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	dl := Download{ name: 'tool.zip', url: 'official', sha256: sha256.hexhash('correct') }
	sink := new_recording_sink()
	path := fetch_verified(&DownloadSettings{}, host, &Http{}, &dl, &root, &cancel, sink) or { panic(err) }
	assert os.read_file(path) or { '' } == 'correct'
	rows := <-records
	assert rows == ['download:mirror:false', 'report:proxy:true', 'download:official:false']
	assert sink.texts().last() == 'Checksum verified (SHA-256)'
}

fn test_unverifiable_mirror_is_discarded_but_official_is_allowed() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	records := report_channel()
	host := DownloadHost{
		reports:    records
		candidates: [
			Candidate{ url: 'mirror', mirror: 'proxy', description: 'proxy' },
			Candidate{ url: 'official', description: 'official' },
		]
		responses:  {
			'mirror':   'wrong'
			'official': 'correct'
		}
	}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	dl := Download{ name: 'tool.zip', url: 'official' }
	sink := new_recording_sink()
	path := fetch_verified(&DownloadSettings{}, host, &Http{}, &dl, &root, &cancel, sink) or { panic(err) }
	assert os.read_file(path) or { '' } == 'correct'
	assert sink.texts().last() == 'No checksum published; skipping verification'
	rows := <-records
	assert rows.len == 3
}

fn test_official_checksum_mismatch_is_fatal() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	records := report_channel()
	host := DownloadHost{
		reports:    records
		candidates: [
			Candidate{ url: 'official', description: 'official' },
			Candidate{ url: 'later', description: 'later' },
		]
		responses:  {
			'official': 'wrong'
		}
	}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	dl := Download{ name: 'tool.zip', url: 'official', sha256: sha256.hexhash('correct') }
	fetch_verified(&DownloadSettings{}, host, &Http{}, &dl, &root, &cancel, QuietSink{}) or {
		assert err.msg().contains('checksum mismatch')
		rows := <-records
		assert rows == ['download:official:false']
		return
	}
	assert false
}

fn test_download_cancellation_does_not_report_mirror_failure_or_try_official() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	records := report_channel()
	host := DownloadHost{
		reports:    records
		candidates: [
			Candidate{ url: 'mirror', mirror: 'proxy', description: 'proxy' },
			Candidate{ url: 'official', description: 'official' },
		]
		failures:   {
			'mirror': ErrorKind.cancelled
		}
	}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	dl := Download{ name: 'tool.zip', url: 'official' }
	fetch_verified(&DownloadSettings{}, host, &Http{}, &dl, &root, &cancel, QuietSink{}) or {
		assert is_kind(err, .cancelled)
		rows := <-records
		assert rows == ['download:mirror:false']
		return
	}
	assert false
}

fn test_cancellation_after_successful_download_prevents_publication() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	records := report_channel()
	host := DownloadHost{ reports: records, candidates: [Candidate{ url: 'official', description: 'official' }], cancel_url: 'official' }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	dl := Download{ name: 'tool.zip', url: 'official' }
	fetch_verified(&DownloadSettings{}, host, &Http{}, &dl, &root, &cancel, QuietSink{}) or {
		assert is_kind(err, .cancelled)
		return
	}
	assert false
}

fn test_checksum_file_is_requested_at_official_url() {
	records := report_channel()
	checksum := sha256.hexhash('payload')
	host := DownloadHost{ reports: records, checksum: checksum.clone() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	dl := Download{ name: 'tool.zip', url: 'official', checksum_url: 'https://official/checksums' }
	result := expected_sha256(host, &Http{}, &dl, &cancel) or { panic(err) }
	assert (result.value or { '' }) == checksum
	rows := <-records
	assert rows == ['get:https://official/checksums']
}

fn test_failed_package_move_restores_previous_install() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	dest := os.join_path(root, 'installed')
	aside := os.join_path(root, 'previous')
	missing := os.join_path(root, 'missing')
	write_fixture(os.join_path(dest, 'old'), 'working')
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	put_in_place(&missing, &dest, &aside, &cancel) or {
		assert os.read_file(os.join_path(dest, 'old')) or { '' } == 'working'
		assert !os.exists(aside)
		return
	}
	assert false
}

fn test_cancelled_replacement_leaves_previous_and_staging_untouched() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	dest := os.join_path(root, 'installed')
	pkg := os.join_path(root, 'package')
	aside := os.join_path(root, 'previous')
	write_fixture(os.join_path(dest, 'old'), 'old')
	write_fixture(os.join_path(pkg, 'new'), 'new')
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	cancel.cancel()
	put_in_place(&pkg, &dest, &aside, &cancel) or {
		assert is_kind(err, .cancelled)
		assert os.exists(os.join_path(dest, 'old'))
		assert os.exists(os.join_path(pkg, 'new'))
		return
	}
	assert false
}

fn test_exclusive_guard_releases_once() {
	name := 'guard-${rand.uuid_v4()}'
	mut guard := acquire_install_guard(&name) or { panic(err) }
	acquire_install_guard(&name) or { assert is_kind(err, .already_exists) }
	guard.drop()
	guard.drop()
	mut second := acquire_install_guard(&name) or { panic(err) }
	second.drop()
}

fn test_slot_finish_drains_closed_buffer_without_phantom_events() {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	name := 'queued-${rand.uuid_v4()}'
	claim := install_slot(&name, &cancel)
	mut slot := claim.slot.clone()
	defer { slot.drop() }
	events := chan EventPacket{cap: 256}
	mut state := <-slot.cell.get().state
	state.listeners << events
	slot.cell.get().state <- state
	slot.broadcast(InstallEvent{ text: 'first' })
	slot.broadcast(InstallEvent{ text: '' })
	slot.broadcast(InstallEvent{ text: 'last' })
	slot.finish(Outcome{ ok: true, info: ToolInfo{ name: 'result' } })
	sink := new_recording_sink()
	drain_events(events, sink)
	drain_events(events, sink)
	assert sink.texts() == ['first', '', 'last']
	release_install_slot(&name, &slot)
}

fn test_slow_listener_is_disconnected_with_queued_events_intact() {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	name := 'full-${rand.uuid_v4()}'
	claim := install_slot(&name, &cancel)
	mut slot := claim.slot.clone()
	defer { slot.drop() }
	events := chan EventPacket{cap: 2}
	mut state := <-slot.cell.get().state
	state.listeners << events
	slot.cell.get().state <- state
	for text in ['a', 'b', 'c'] { slot.broadcast(InstallEvent{ text: text.clone() }) }
	assert events.closed
	sink := new_recording_sink()
	drain_events(events, sink)
	assert sink.texts() == ['a', 'b']
	slot.finish(Outcome{ ok: true })
	release_install_slot(&name, &slot)
}

fn joined_worker(slot InstallSlot, cancel CancellationToken, sink RecordingSink, reply chan Outcome) {
	mut owned := slot
	defer { owned.drop() }
	mut token := cancel
	defer { token.drop() }
	result := join_install(&owned, &token, sink) or {
		reply <- Outcome{ failure: preserve_error(err) }
		return
	}
	reply <- Outcome{ ok: true, info: result }
}

fn test_joined_caller_cancels_owner_and_receives_same_failure() {
	mut owner := new_cancellation_token()
	defer { owner.drop() }
	mut joiner := new_cancellation_token()
	defer { joiner.drop() }
	name := 'joined-${rand.uuid_v4()}'
	claim := install_slot(&name, &owner)
	mut slot := claim.slot.clone()
	defer { slot.drop() }
	joined := install_slot(&name, &joiner)
	assert !joined.owner
	mut duplicate := joined.slot.clone()
	defer { duplicate.drop() }
	sink := new_recording_sink()
	reply := chan Outcome{cap: 1}
	spawn joined_worker(duplicate.clone(), joiner.clone(), sink, reply)
	for _ in 0 .. 200 {
		if sink.texts().len > 0 { break }
		time.sleep(time.millisecond)
	}
	joiner.cancel()
	for _ in 0 .. 200 {
		if owner.is_cancelled() { break }
		time.sleep(time.millisecond)
	}
	assert owner.is_cancelled()
	slot.broadcast(InstallEvent{ text: 'last log' })
	slot.finish(Outcome{ failure: ToolError{ kind: .cancelled, message: 'shared cancellation' } })
	result := <-reply
	assert !result.ok && result.failure.message == 'shared cancellation'
	assert sink.texts() == ['Joined the install already in progress…', 'last log']
	release_install_slot(&name, &slot)
}

struct ProcessHost {
	NativeHost
	calls     chan []Command
	commands  map[string]string
	pip_retry bool
	fail      bool
	output    string = 'tool 1.2.3'
}

fn command_channel() chan []Command {
	c := chan []Command{cap: 1}
	c <- []Command{}
	return c
}

fn (h &ProcessHost) find_command(name &string, _ &string, _ &string, _ bool) ?string {
	if path := h.commands[*name] { return path.clone() }
	return none
}

fn (h &ProcessHost) run(command &Command, _ time.Duration, _ RunMode, _ &CancellationToken, _ &Sink) !RunResult {
	mut calls := <-h.calls
	calls << command.clone()
	h.calls <- calls
	if h.fail { return failure(.io, 'fixture failure') }
	if h.pip_retry && '--break-system-packages' !in command.args {
		return RunResult{ output: 'externally-managed-environment', status: 'first' }
	}
	return RunResult{ ok: true, output: h.output.clone(), status: '0' }
}

fn test_runtime_filter_only_retains_method_runtime_and_go_root() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	calls := command_channel()
	mut tools := with_paths(os.join_path(root, 'tools'), '/system'.to_owned(), toolregistry.Platform{ os: .linux }, ProcessHost{ calls: calls })
	defer { tools.drop() }
	tools.with_runtime({
		'go':     '/go/bin/go'
		'python': '/python/bin/python'
		'node':   '/node/bin/node'
	}, {
		'GOROOT':      '/go'
		'VIRTUAL_ENV': '/python'
		'EXTRA':       'bad'
	})
	method := toolregistry.Method(toolregistry.Go{ module_path: 'example@latest' })
	mut runtime := tools.for_method(&method)
	defer { runtime.drop() }
	assert runtime.runtime_commands == {
		'go': '/go/bin/go'
	}
	assert runtime.runtime_env == {
		'GOROOT': '/go'
	}
	assert runtime.system_path == '/go/bin:/system'
	assert tools.runtime_commands.len == 3
}

fn test_pip_user_retries_only_externally_managed_error_in_private_cwd() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	calls := command_channel()
	mut tools := with_paths(root.clone(), ''.to_owned(), toolregistry.Platform{ os: .linux }, ProcessHost{
		calls:     calls
		commands:  {
			'python3': '/python'
		}
		pip_retry: true
	})
	defer { tools.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	tools.install_pip_user('debugpy'.to_owned(), &cancel, QuietSink{}) or { panic(err) }
	recorded := <-calls
	assert recorded.len == 2
	assert recorded[0].args == ['-m', 'pip', 'install', '--user', '--upgrade',
		'--disable-pip-version-check', 'debugpy']
	assert recorded[1].args == ['-m', 'pip', 'install', '--user', '--upgrade',
		'--disable-pip-version-check', '--break-system-packages', 'debugpy']
	assert recorded[0].cwd == os.join_path(root, '.python-cwd')
}

fn test_uv_venv_keeps_selected_python() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	calls := command_channel()
	mut tools := with_paths(root.clone(), ''.to_owned(), toolregistry.Platform{ os: .linux }, ProcessHost{
		calls:    calls
		commands: {
			'uv': '/uv'
		}
	})
	defer { tools.drop() }
	tools.with_runtime({
		'python': '/selected/python'
	}, map[string]string{})
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	spec := toolregistry.ToolSpec{ name: 'fixture', commands: ['fixture'], method: toolregistry.PipVenv{ package: 'fixture' } }
	tools.install_venv(&spec, 'fixture'.to_owned(), &cancel, QuietSink{}) or { panic(err) }
	recorded := <-calls
	assert recorded.len == 2
	assert recorded[0].args == ['venv', os.join_path(root, 'fixture', 'venv'), '--python',
		'/selected/python']
	assert recorded[1].args == ['pip', 'install', '--python',
		os.join_path(root, 'fixture', 'venv', 'bin', 'python'), 'fixture']
}

fn test_failed_go_install_removes_partial_install() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	calls := command_channel()
	mut tools := with_paths(root.clone(), ''.to_owned(), toolregistry.Platform{ os: .linux }, ProcessHost{
		calls:    calls
		commands: {
			'go': '/go'
		}
		fail:     true
	})
	defer { tools.drop() }
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	spec := toolregistry.ToolSpec{ name: 'fixture', commands: ['fixture'], method: toolregistry.Go{ module_path: 'example@latest' } }
	tools.install_go(&spec, 'example@latest'.to_owned(), &cancel, QuietSink{}) or {
		assert !os.exists(os.join_path(root, 'fixture'))
		return
	}
	assert false
}

fn test_custom_missing_path_keeps_underlying_uninstall_state() {
	root := temporary()
	defer { os.rmdir_all(root) or {} }
	calls := command_channel()
	mut tools := with_paths(root.clone(), ''.to_owned(), toolregistry.Platform{ os: .linux }, ProcessHost{ calls: calls })
	defer { tools.drop() }
	tools.with_custom_paths({
		'command': os.join_path(root, 'absent')
	})
	info := tools.apply_custom(ToolInfo{ command: 'command', status: .installed, can_uninstall: true, version: '1.2' }, none)
	assert info.status == .missing && info.path == none && info.version == none
	assert info.can_uninstall
	assert (info.custom_error or { '' }).ends_with('does not exist')
}

fn test_native_argv_process_cancellation_and_timeout() {
	$if windows {
		return
	}
	host := NativeHost{}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	command := Command{ program: '/bin/sh', args: ['-c', 'printf "hello\\n"; printf "error\\n" >&2'] }
	result := host.run(&command, time.second, .collect, &cancel, QuietSink{}) or { panic(err) }
	assert result.ok && result.output.contains('hello') && result.output.contains('error')
	sleeping := Command{ program: '/bin/sh', args: ['-c', 'sleep 10'] }
	host.run(&sleeping, 20 * time.millisecond, .quiet, &cancel, QuietSink{}) or {
		assert err.msg().contains('timed out')
		return
	}
	assert false
}

fn test_strict_manifest_options() {
	empty := '{}'
	assert (read_manifest(&empty) or { panic('valid missing fields') }).version == none
	valid := '{"version":null,"source":"x","ignored":true}'
	manifest := read_manifest(&valid) or { panic('valid null') }
	assert (manifest.source or { '' }) == 'x'
	invalid := '{"version":42}'
	assert read_manifest(&invalid) == none
	duplicate := '{"version":"1","version":"2"}'
	assert read_manifest(&duplicate) == none
	escaped := '{"source":null,"sour\\u0063e":null}'
	assert read_manifest(&escaped) == none
	unknown := '{"extra":1,"extra":2,"version":"1"}'
	assert (read_manifest(&unknown) or { panic('ignore repeated unknown fields') }).version != none
	for invalid_root in ['null', '[]', '42', 'true', '"string"'] {
		assert read_manifest(&invalid_root) == none
	}
}

fn test_owned_optional_snapshots_survive_repeated_cloning() {
	info := ToolInfo{ name: 'owned'.to_owned(), version: '1.2.3'.to_owned(), path: '/tool'.to_owned(), install_method: 'npm'.to_owned(), unavailable_reason: 'reason'.to_owned(), install_hint: 'hint'.to_owned(), homepage: 'home'.to_owned(), custom_error: 'error'.to_owned(), default_initialization_options: '{}'.to_owned(), languages: ['Rust'.to_owned()] }
	for _ in 0 .. 4 {
		cloned := info.clone()
		assert (cloned.version or { '' }) == '1.2.3'
		assert (cloned.path or { '' }) == '/tool'
	}
	assert (info.version or { '' }) == '1.2.3'
	assert (info.path or { '' }) == '/tool'
}

fn test_native_lines_strip_one_cr_and_keep_partial_text() {
	sink := new_recording_sink()
	first := 'a\r'
	pending := forward_lines(''.to_owned(), &first, sink)
	next := '\r\nlast'
	tail := forward_lines(pending, &next, sink)
	assert sink.texts() == ['a\r']
	assert tail == 'last'
}

fn test_manifest_encoder_borrows_owned_fields() {
	manifest := Manifest{ version: '1.2.3'.to_owned(), source: 'source'.to_owned() }
	for _ in 0 .. 3 {
		text := manifest_to_json(&manifest)
		parsed := read_manifest(&text) or { panic('valid manifest') }
		assert (parsed.version or { '' }) == '1.2.3'
	}
	assert (manifest.source or { '' }) == 'source'
}
