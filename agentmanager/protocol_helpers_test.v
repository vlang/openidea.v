module agentmanager

import net
import os
import time
import x.json2

fn protocol_fixture(source string) json2.Any {
	return j_decode(source) or { panic(err) }
}

fn assert_script(source string, expected string) {
	actual := shell_script(&source) or { panic('expected a shell wrapper: ${source}') }
	assert actual == expected
}

fn test_shell_wrapper_preserves_quotes_unicode_and_escapes() {
	assert_script("/bin/bash -lc 'echo hi'", 'echo hi')
	assert_script("zsh -c 'λ😀'", 'λ😀')
	assert_script("sh -c 'a'\\''b'", "a'b")
	assert_script('sh -c "a \\"b\\""', 'a "b"')
	assert_script('sh -c "\\q"', '\\q')
	assert_script("sh -c ''", '')
	for text in ['sh -c echo hi', "sh -c 'hi' trailing", "fish -c 'hi'", "sh -c 'unclosed",
		'sh -c "unclosed', "sh  -c 'hi'"] {
		assert shell_script(&text) == none
	}
}

fn test_permission_title_distinguishes_network_and_execution() {
	command := protocol_fixture('{"toolCall":{"kind":"execute","title":"Execute","rawInput":{"command":"bash -lc \'echo hi\'"}}}')
	assert permission_title(&command) == 'Run echo hi'
	network := protocol_fixture('{"toolCall":{"kind":"execute","title":"Allow network access to example.org","rawInput":{"command":"curl example.org"}}}')
	assert permission_title(&network) == 'Allow network access to example.org'
	content := protocol_fixture('{"toolCall":{"kind":"execute","content":[{}, {"content":{"text":"pwd"}}]}}')
	assert permission_title(&content) == 'Run pwd'
	empty := protocol_fixture('{}')
	assert permission_title(&empty) == 'The agent asks for permission'
}

fn test_permission_question_shape_and_fallback_are_strict() {
	value := protocol_fixture('{"toolCall":{"_meta":{"questions":[{"question":1,"options":[]}],"qwenQuestions":[{"question":"Choose","options":[{"label":"Yes"}]}]}}}')
	questions, by_index := asked_questions(&value)
	assert by_index
	assert questions.len == 1
	assert questions[0].question == 'Choose'
	assert questions[0].header == ''
	assert questions[0].options[0].description == ''
	invalid := protocol_fixture('{"toolCall":{"_meta":{"questions":[{"question":"Choose","options":[{"label":"Yes","description":null}]}]}}}')
	bad, _ := asked_questions(&invalid)
	assert bad.len == 0
	valid := protocol_fixture('{"toolCall":{"_meta":{"questions":[{"question":"Choose","answerKey":"a","multiSelect":true,"options":[]}]}}}')
	good, numeric := asked_questions(&valid)
	assert !numeric
	assert good[0].multi_select
	assert (good[0].answer_key or { '' }) == 'a'
}

fn test_json_borrows_leave_nested_source_intact() {
	value := protocol_fixture('{"a/b":{"~key":[{"text":"owned"}]},"other":"kept"}')
	for _ in 0 .. 3 {
		part := j_ptr(&value, '/a~1b/~0key/0/text') or { panic('missing pointer') }
		assert (j_string(&part) or { '' }) == 'owned'
		assert (j_text(&value, 'other') or { '' }) == 'kept'
	}
	assert j_ptr(&value, '/a~1b/~0key/00') == none
	assert j_ptr(&value, '/a~1b/~0key/+0') == none
	assert j_ptr(&value, '/a~1b/~0key/-') == none
}

fn test_file_uris_content_blocks_and_image_signatures() {
	path := '/tmp/a b/λ.png'
	assert file_uri(&path) == 'file:///tmp/a%20b/%CE%BB.png'
	windows := 'C:\\Users\\a b\\x.txt'
	assert file_uri(&windows) == 'file:///C:/Users/a%20b/x.txt'
	prompt := AgentPrompt{ text: 'look', files: ['/tmp/a.txt', '/tmp/b.txt'], images: [AgentImage{ mime_type: 'image/png', data: '/9j/' }] }
	contents := [?string('hello'), ?string(none)]
	values := blocks(&prompt, &contents)
	assert values.len == 4
	assert (j_text(&values[0], 'type') or { '' }) == 'text'
	assert (j_text(&values[1], 'type') or { '' }) == 'resource'
	assert (j_text(&values[2], 'type') or { '' }) == 'resource_link'
	assert (j_text(&values[3], 'mimeType') or { '' }) == 'image/jpeg'
	assert prompt.text == 'look'
}

fn test_embeddable_rejects_non_utf8_directories_and_large_files() {
	dir := os.join_path(os.temp_dir(), 'openidea_protocol_${time.now().unix_nano()}')
	os.mkdir_all(dir) or { panic(err) }
	defer { os.rmdir_all(dir) or {} }
	path := os.join_path(dir, 'text')
	os.write_file(path, 'λ😀') or { panic(err) }
	assert (embeddable(&path) or { '' }) == 'λ😀'
	assert embeddable(&dir) == none
	os.write_file_array(path, [u8(0xff)]) or { panic(err) }
	assert embeddable(&path) == none
	os.write_file(path, 'a'.repeat(256 * 1024 + 1)) or { panic(err) }
	assert embeddable(&path) == none
}

fn test_upgrade_inserts_absent_fields_and_keeps_explicit_null() {
	value := protocol_fixture('{"task":{"config":null},"entries":[{"type":"user","text":"hi"},{"type":"agent","text":"ok"},{"type":"user","attachments":null}]}')
	upgraded := upgrade(value)
	assert (j_ptr(&upgraded, '/task/config') or { panic('missing config') }) is json2.Null
	queue := j_ptr(&upgraded, '/task/queue') or { panic('missing queue') }
	assert queue is []json2.Any
	assert j_ptr(&upgraded, '/entries/0/attachments') != none
	assert j_ptr(&upgraded, '/entries/1/attachments') == none
	assert (j_ptr(&upgraded, '/entries/2/attachments') or { panic('missing attachments') }) is json2.Null
}

fn test_rate_limits_network_and_auth_are_separate() {
	unknown := RpcError{ message: 'quota exceeded' }
	limit := usage_limit(&unknown) or { panic('expected unknown reset') }
	assert limit.resets_ms == none
	data := protocol_fixture('{"openidea":{"usageLimit":{"resetsAtMs":125.5}}}')
	known := RpcError{ message: 'network error', data: data }
	assert (usage_limit(&known) or { panic('expected reset') }).resets_ms == ?f64(125.5)
	assert !is_transient_network_error(&known)
	auth := RpcError{ code: -32000, message: 'connection closed' }
	assert !is_transient_network_error(&auth)
	transport := RpcError{ kind: .transport, message: 'network error' }
	assert !is_transient_network_error(&transport)
	detail := protocol_fixture('{"details":"connection reset"}')
	failure := RpcError{ message: 'Internal error', data: detail }
	assert is_transient_network_error(&failure)
	assert is_transient_network_error(&failure)
	for text in ['network error 403', 'invalid model: connection closed', '400 bad request'] {
		assert !is_transient_network_text(&text)
	}
}

fn test_proxy_parser_and_retry_unsigned_numbers() {
	proxy := ' https://u:p@proxy.example:3128/path '
	assert (proxy_host_port(&proxy) or { '' }) == 'proxy.example:3128'
	bare := 'proxy.example'
	assert (proxy_host_port(&bare) or { '' }) == 'proxy.example:80'
	blank := ' '
	assert proxy_host_port(&blank) == none
	update := protocol_fixture('{"attempt":4294967296,"maxRetries":4294967296,"retryDelayMs":20,"error":"again"}')
	retry := retry_of(&update, 100.0) or { panic('missing retry') }
	assert retry.attempt == 0xffffffff
	assert retry.max_retries == none
	assert retry.retry_at_ms == 120.0
	float_attempt := json2.Any({
		'attempt': json2.Any(f64(1.0))
	})
	assert retry_of(&float_attempt, 0.0) == none
	large := json2.Any(u64(0xffffffffffffffff))
	assert (j_u64(&large) or { 0 }) == u64(0xffffffffffffffff)
}

fn test_json_wire_reader_keeps_integer_precision_and_rejects_invalid_json() {
	value := j_decode('{"max":18446744073709551615,"min":-9223372036854775808,"float":1.0,"zero":-0,"text":"\\uD83D\\uDE00","same":1,"same":2}') or { panic(err) }
	maximum := j_get(&value, 'max') or { panic('missing max') }
	assert (j_u64(&maximum) or { 0 }) == u64(0xffffffffffffffff)
	minimum := j_get(&value, 'min') or { panic('missing min') }
	assert minimum is i64
	if minimum is i64 {
		assert minimum == i64(-9223372036854775807) - 1
	}
	float_value := j_get(&value, 'float') or { panic('missing float') }
	zero := j_get(&value, 'zero') or { panic('missing zero') }
	assert j_u64(&float_value) == none
	assert float_value is f64
	assert zero is f64
	assert (j_text(&value, 'text') or { '' }) == '😀'
	last := j_get(&value, 'same') or { panic('missing repeated key') }
	assert (j_u64(&last) or { 0 }) == 2
	for invalid in ['01', '1.', '1e', '+1', '[1,]', '{"x":1,}', 'true false', '1e9999', '"\\z"',
		'"\n"'] {
		if _ := j_decode(invalid.clone()) {
			assert false, 'accepted invalid JSON: ${invalid}'
		}
	}
}

fn test_selective_history_readers_count_without_decoding_ignored_values() {
	head := j_decode_selected('{"entries":[1e400,{"not":"an entry"},false],"task":{},"turns":"ignored","subagents":null}', true) or { panic(err) }
	assert head.entry_count == 3
	entries := j_get(&head.value, 'entries') or { panic('missing entries') }
	assert j_array(&entries).len == 0
	assert j_get(&head.value, 'turns') == none
	assert j_get(&head.value, 'subagents') == none
	body := j_decode_selected('{"task":1e400,"entries":[],"subagents":[]}', false) or { panic(err) }
	assert j_get(&body.value, 'task') == none
	assert j_get(&body.value, 'subagents') != none
	for invalid in ['{"entries":null}', '{"entries":[],"entries":[]}', '{"entries":[1,]}'] {
		if _ := j_decode_selected(invalid.clone(), true) {
			assert false, 'accepted invalid saved head'
		}
	}
}

fn test_native_json_writer_preserves_float_and_integer_kinds() {
	float_value := json2.Any(f64(2))
	assert j_encode(&float_value) == '2.0'
	float_again := j_decode(j_encode(&float_value)) or { panic(err) }
	assert j_u64(&float_again) == none
	integer_value := json2.Any(u64(18446744073709551615))
	assert j_encode(&integer_value) == '18446744073709551615'
	integer_again := j_decode(j_encode(&integer_value)) or { panic(err) }
	assert j_u64(&integer_again) or { panic('missing integer') } == u64(18446744073709551615)
	negative_zero := j_decode('-0.0') or { panic(err) }
	assert j_encode(&negative_zero) == '-0.0'
}

fn test_titles_fences_and_unicode_length() {
	text := AgentPrompt{ text: '```rust\npasted\n```\n\nReal title' }
	assert title_of(&text) == 'Real title'
	inside := AgentPrompt{ text: '~~~\npasted\n~~~' }
	assert title_of(&inside) == 'pasted'
	long := AgentPrompt{ text: '😀'.repeat(61) }
	assert title_of(&long) == '😀'.repeat(60) + '…'
	file := AgentPrompt{ files: ['/tmp/file.txt'] }
	assert title_of(&file) == 'file.txt'
}

fn test_stream_hash_prefix_and_utf16_offsets() {
	empty := ''
	assert sent_digest(&empty) == u64(0xd1fba762150c532c)
	first := 'a😀'
	second := 'a😀λ'
	old := new_sent(2, &first)
	assert old.utf16 == 3
	extended := old.extended(2, &second) or { panic('expected extension') }
	assert extended.utf16 == 4
	assert extended.hash == sent_digest(&second)
	assert old.extended(3, &second) == none
	assert old.extended(2, &first) == none
	assert old.matches_text(&first)
	mut streamed := Streamed{}
	task := 't'
	entry := AgentEntry(AgentEntryAgent{ text: first.clone() })
	assert (entry_event(&task, mut streamed, none, 2, &entry) or { panic('missing entry') }) is AgentEventEntry
	next := AgentEntry(AgentEntryAgent{ text: second.clone() })
	delta := entry_event(&task, mut streamed, none, 2, &next) or { panic('missing append') }
	assert delta is AgentEventAppend
	if delta is AgentEventAppend {
		assert delta.from == 3
		assert delta.text == 'λ'
	}
	// A distinct Some("") session cannot reuse the main session's cache.
	assert (entry_event(&task, mut streamed, ?string(''), 2, &next) or { panic('missing new session') }) is AgentEventEntry
}

fn test_tool_streaming_suppresses_identical_output_but_preserves_metadata() {
	mut streamed := Streamed{}
	task := 't'
	first := AgentEntry(AgentEntryTool{ id: 'tool', title: 'Run', status: .running, output: '😀' })
	assert (entry_event(&task, mut streamed, none, 0, &first) or { panic('missing first') }) is AgentEventEntry
	assert entry_event(&task, mut streamed, none, 0, &first) == none
	next := AgentEntry(AgentEntryTool{ id: 'tool', title: 'Run', status: .running, output: '😀ok' })
	event := entry_event(&task, mut streamed, none, 0, &next) or { panic('missing output') }
	assert event is AgentEventToolOutput
	if event is AgentEventToolOutput {
		assert event.from == 2
		assert event.text == 'ok'
	}
	done := AgentEntry(AgentEntryTool{ id: 'tool', title: 'Run', status: .completed, output: '😀ok' })
	assert (entry_event(&task, mut streamed, none, 0, &done) or { panic('missing completion') }) is AgentEventEntry
	assert streamed.tools.len == 0
}

fn test_context_limit_tier_fallback_and_no_fallback_for_zero_limit() {
	mut task := AgentTask{
		usage:  AgentUsage{ size: 1 }
		config: [
			AgentConfigOption{
				category: 'model'
				current:  'm'
				values:   [AgentConfigValue{
					value:   'm'
					pricing: AgentModelPricing{
						tiers: {
							'default':      AgentTokenPricing{ context_tokens: 100 }
							'long_context': AgentTokenPricing{ context_tokens: 200 }
							'zero':         AgentTokenPricing{ context_tokens: 0 }
						}
					}
				}]
			},
			AgentConfigOption{ id: 'contextTier', current: 'missing' },
		]
	}
	sync_usage_context_size(mut task)
	assert (task.usage or { panic('missing usage') }).size == 100
	task.config[1].current = 'long_context'
	sync_usage_context_size(mut task)
	assert (task.usage or { panic('missing usage') }).size == 200
	task.config[1].current = 'zero'
	sync_usage_context_size(mut task)
	assert (task.usage or { panic('missing usage') }).size == 200
}

fn test_tcp_probe_uses_native_loopback_and_releases_its_socket() {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0') or { panic(err) }
	defer { listener.close() or {} }
	address := listener.addr() or { panic(err) }
	target := address.str()
	assert tcp_reachable(&target, time.second)
	mut accepted := listener.accept() or { panic(err) }
	defer { accepted.close() or {} }
	mut byte := []u8{len: 1}
	assert accepted.read(mut byte) or { 0 } == 0
}
