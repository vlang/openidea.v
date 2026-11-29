module bindings

import json2

// Each fixture validates the exact wire request and creates a fresh reply.
// Nothing reaches Tauri, the filesystem, the network, or a real native host.
enum FixtureMode {
	zoom
	typed_rejection
	malformed_rejection
	native_failure
	direct_rejection
	login
	null_answer
	owned_answer
	assets
	invalid_assets
}

struct FixtureHost {
	mode FixtureMode
}

fn fixture_reply(source string, rejected bool) !InvokeReply {
	return InvokeReply{
		rejected: rejected
		value:    json2.decode[json2.Any](source)!
	}
}

fn fixture_string(args &map[string]json2.Any, name string) !string {
	for key, value in args {
		if key == name {
			return require_string(value)!
		}
	}
	return error('missing fixture argument ${name}')
}

fn fixture_number(args &map[string]json2.Any, name string) !f64 {
	for key, value in args {
		if key == name {
			return require_number(value)!
		}
	}
	return error('missing fixture argument ${name}')
}

fn (mut host FixtureHost) invoke(command string, args map[string]json2.Any) !InvokeReply {
	match host.mode {
		.zoom {
			assert command == 'window_toggle_zoom'
			assert args.len == 0
			return fixture_reply('true', false)
		}
		.typed_rejection {
			assert command == 'window_toggle_zoom'
			return fixture_reply('{"kind":"permissionDenied","message":"access denied","data":null}', true)
		}
		.malformed_rejection {
			assert command == 'window_toggle_zoom'
			return fixture_reply('"plain rejection"', true)
		}
		.native_failure {
			assert command == 'window_toggle_zoom'
			return error('transport closed')
		}
		.direct_rejection {
			assert command == 'cancel_request'
			assert args.len == 1
			assert fixture_number(&args, 'id')! == 73
			return fixture_reply('{"reason":"already completed","retry":false}', true)
		}
		.login {
			assert command == 'agent_login_spawn'
			assert args.len == 4
			assert fixture_string(&args, 'id')! == 'agent-a'
			assert fixture_number(&args, 'cols')! == 120
			assert fixture_number(&args, 'rows')! == 40
			assert 'onEvent' in args
			assert 'on_event' !in args
			assert fixture_string(&args, 'onEvent')! == '__CHANNEL__:41'
			return fixture_reply('{"id":7,"title":"Agent sign-in","pid":null}', false)
		}
		.null_answer {
			assert command == 'agent_answer_question'
			assert args.len == 3
			assert fixture_string(&args, 'task')! == 'task-a'
			assert fixture_string(&args, 'question')! == 'question-a'
			assert 'answer' in args
			answer := args['answer'] or { return error('missing answer') }
			assert answer is json2.Null
			return fixture_reply('null', false)
		}
		.owned_answer {
			assert command == 'agent_answer_question'
			assert fixture_string(&args, 'task')! == 'owned task'
			assert fixture_string(&args, 'question')! == 'owned question'
			assert fixture_string(&args, 'answer')! == 'owned answer'
			return fixture_reply('null', false)
		}
		.assets {
			assert command == 'plugin_assets'
			assert args.len == 2
			assert 'pluginId' in args
			assert 'plugin_id' !in args
			assert fixture_string(&args, 'pluginId')! == 'theme.demo'
			assert fixture_string(&args, 'prefix')! == 'icons/'
			return fixture_reply('[["icons/open.svg","<svg/>"]]', false)
		}
		.invalid_assets {
			assert command == 'plugin_assets'
			return fixture_reply('[["only one tuple element"]]', false)
		}
	}
}

fn assert_json_value(actual &json2.Any, expected string) {
	wanted := json2.decode[json2.Any](expected) or { panic(err) }
	assert clone_json(actual) == wanted
}

fn test_string_union_owns_payload_after_repeated_decode_and_input_replacement() {
	mut raw := json2.Any('owned union payload'.to_owned())
	first := decode_argument_value_value_1514(&raw) or { panic(err) }
	second := decode_argument_value_value_1514(&raw) or { panic(err) }
	lsp := decode_lsp_edit_argument_value_value_3215(&raw) or { panic(err) }
	assert_json_value(&raw, '"owned union payload"')

	// A successful string candidate moves into its sum while input stays borrowed.
	raw = json2.Any('replacement'.to_owned())
	first_wire := encode_argument_value_value_1514(&first)
	second_wire := encode_argument_value_value_1514(&second)
	lsp_wire := encode_lsp_edit_argument_value_value_3215(&lsp)
	assert_json_value(&first_wire, '"owned union payload"')
	assert_json_value(&second_wire, '"owned union payload"')
	assert_json_value(&lsp_wire, '"owned union payload"')
	assert_json_value(&raw, '"replacement"')
}

fn test_typed_success_keeps_bool_result() {
	mut client := new_commands(FixtureHost{ mode: .zoom })
	result := client.window_toggle_zoom() or { panic(err) }
	assert result.status == .ok
	assert result.data or { panic('missing successful bool') }
	assert result.error == none
	assert result.raw_error == none
}

fn test_typed_rejection_is_a_value_and_retains_original_payload() {
	mut client := new_commands(FixtureHost{ mode: .typed_rejection })
	result := client.window_toggle_zoom() or { panic(err) }
	assert result.status == .error
	assert result.data == none
	detail := result.error or { panic('missing typed IdeError') }
	assert detail.kind == .permission_denied
	assert detail.message == 'access denied'
	assert detail.data.is_set
	assert detail.data.value[0].is_null
	raw := result.raw_error or { panic('rejected JSON was discarded') }
	assert_json_value(&raw, '{"kind":"permissionDenied","message":"access denied","data":null}')
}

fn test_non_error_rejection_keeps_arbitrary_json() {
	mut client := new_commands(FixtureHost{ mode: .malformed_rejection })
	result := client.window_toggle_zoom() or { panic(err) }
	assert result.status == .error
	assert result.data == none
	assert result.error == none
	raw := result.raw_error or { panic('plain rejection was discarded') }
	assert_json_value(&raw, '"plain rejection"')
}

fn test_native_host_failure_propagates_through_result() {
	mut client := new_commands(FixtureHost{ mode: .native_failure })
	if result := client.window_toggle_zoom() {
		assert false, 'native error became a ${result.status} value'
	} else {
		assert err.msg() == 'transport closed'
	}
}

fn test_direct_command_preserves_rejected_payload_as_error() {
	mut client := new_commands(FixtureHost{ mode: .direct_rejection })
	if _ := client.cancel_request(RequestId(73)) {
		assert false, 'direct rejection must not become a successful null'
	} else {
		if err is RejectedValueError {
			assert_json_value(&err.value, '{"reason":"already completed","retry":false}')
		} else {
			assert false, 'direct rejected payload lost its error type'
		}
	}
}

fn test_missing_host_is_an_explicit_failure() {
	mut client := new_commands(MissingHost{})
	if _ := client.window_toggle_zoom() {
		assert false, 'an untranslated native module must not report success'
	} else {
		assert err.msg().contains('window_toggle_zoom')
		assert err.msg().contains('not translated yet')
	}
}

fn test_command_preserves_camel_case_and_channel_marker() {
	mut client := new_commands(FixtureHost{ mode: .login })
	result := client.agent_login_spawn('agent-a', 120, 40, Channel[AgentLoginEvent]{
		id:         41
		on_message: fn (_ AgentLoginEvent) {}
	}) or { panic(err) }
	assert result.status == .ok
	terminal := result.data or { panic('missing terminal result') }
	assert terminal.id == TerminalId(7)
	assert terminal.title == 'Agent sign-in'
	assert terminal.pid.is_null
	assert client.channels.contains(41)
	assert client.channels.count() == 1
}

fn test_nullable_argument_is_sent_as_explicit_null() {
	mut client := new_commands(FixtureHost{ mode: .null_answer })
	result := client.agent_answer_question('task-a', 'question-a', NullableString{}) or {
		panic(err)
	}
	assert result.status == .ok
	assert result.data != none
}

fn test_optional_nullable_property_roundtrips_all_three_states() {
	missing_json := json2.decode[json2.Any]('{"label":"a","name":"A","root":null,"current":true}') or { panic(err) }
	missing := decode_window_tab_deserialize_1288(&missing_json) or { panic(err) }
	assert !missing.remote_host.is_set
	assert missing.remote_host.value.len == 0
	missing_wire := encode_window_tab_deserialize_1288(&missing)
	assert_json_value(&missing_wire, '{"label":"a","name":"A","root":null,"current":true}')

	null_json := json2.decode[json2.Any]('{"label":"a","name":"A","root":null,"current":true,"remoteHost":null}') or { panic(err) }
	null_tab := decode_window_tab_deserialize_1288(&null_json) or { panic(err) }
	assert null_tab.remote_host.is_set
	assert null_tab.remote_host.value.len == 1
	assert null_tab.remote_host.value[0].is_null
	null_wire := encode_window_tab_deserialize_1288(&null_tab)
	assert_json_value(&null_wire, '{"label":"a","name":"A","root":null,"current":true,"remoteHost":null}')

	value_tab := WindowTabDeserialize{
		label:       'a'
		name:        'A'
		current:     true
		remote_host: make_optional_nullable_string(make_nullable_string('build.example'.to_owned()))
	}
	value_wire := encode_window_tab_deserialize_1288(&value_tab)
	assert_json_value(&value_wire, '{"label":"a","name":"A","root":null,"current":true,"remoteHost":"build.example"}')
	value_roundtrip := decode_window_tab_deserialize_1288(&value_wire) or { panic(err) }
	assert value_roundtrip.remote_host.is_set
	assert !value_roundtrip.remote_host.value[0].is_null
	assert value_roundtrip.remote_host.value[0].value[0] == 'build.example'
}

fn test_plugin_asset_tuples_are_typed_and_length_checked() {
	mut client := new_commands(FixtureHost{ mode: .assets })
	result := client.plugin_assets('theme.demo', 'icons/') or { panic(err) }
	items := result.data or { panic('missing asset result') }
	assert items.len == 1
	assert items[0].item0 == 'icons/open.svg'
	assert items[0].item1 == '<svg/>'

	mut invalid := new_commands(FixtureHost{ mode: .invalid_assets })
	if _ := invalid.plugin_assets('theme.demo', 'icons/') {
		assert false, 'short tuple was accepted'
	} else {
		assert err.msg().contains('2-element tuple')
	}
}

fn test_abort_union_and_heterogeneous_tuple_roundtrip() {
	raw := json2.decode[json2.Any]('{"kind":"stuck","holders":[[12,"worker"],[27,"editor"]]}') or { panic(err) }
	direct := decode_abort_state_stuck_1309(&raw) or { panic(err) }
	assert direct.holders.len == 2
	assert_json_value(&raw, '{"kind":"stuck","holders":[[12,"worker"],[27,"editor"]]}')
	if _ := decode_abort_state_interrupted_1305(&raw) {
		assert false, 'stuck state matched interrupted variant'
	}
	assert_json_value(&raw, '{"kind":"stuck","holders":[[12,"worker"],[27,"editor"]]}')
	state := decode_abort_state_1(&raw) or { panic(err) }
	// A borrowed wire tree must remain intact after both successful and failed
	// union alternatives, and remain usable for a second independent decode.
	assert_json_value(&raw, '{"kind":"stuck","holders":[[12,"worker"],[27,"editor"]]}')
	again := decode_abort_state_1(&raw) or { panic(err) }
	assert again is AbortStateStuck
	// An unknown property prevents an exact round trip, exercising the scored
	// fallback path that decodes the winning variant after candidate inspection.
	extra := json2.decode[json2.Any]('{"kind":"stuck","holders":[[12,"worker"]],"future":true}') or { panic(err) }
	fallback := decode_abort_state_1(&extra) or { panic(err) }
	fallback_again := decode_abort_state_1(&extra) or { panic(err) }
	assert fallback_again is AbortStateStuck
	fallback_wire := encode_abort_state_1(&fallback)
	assert_json_value(&fallback_wire, '{"kind":"stuck","holders":[[12,"worker"]]}')
	assert_json_value(&extra, '{"kind":"stuck","holders":[[12,"worker"]],"future":true}')
	wire := encode_abort_state_1(&state)
	assert_json_value(&wire, '{"kind":"stuck","holders":[[12,"worker"],[27,"editor"]]}')
	if state is AbortStateStuck {
		assert state.holders.len == 2
		assert state.holders[0].item0 == 12
		assert state.holders[0].item1 == 'worker'
		assert state.holders[1].item0 == 27
	} else {
		assert false, 'tag selected the wrong AbortState variant'
	}
	bad := json2.decode[json2.Any]('{"kind":"stuck","holders":[[12]]}') or { panic(err) }
	if _ := decode_abort_state_1(&bad) {
		assert false, 'invalid holder tuple was accepted'
	}
}

fn test_enum_wire_spellings_and_invalid_discriminants() {
	context_menu := json2.Any('contextMenu')
	assert decode_action_source_4(&context_menu) or { panic(err) } == .context_menu
	wrong_spelling := json2.Any('context_menu')
	if _ := decode_action_source_4(&wrong_spelling) {
		assert false, 'V spelling must not replace the upstream enum wire value'
	}
	invalid := json2.decode[json2.Any]('{"kind":"unknown"}') or { panic(err) }
	if _ := decode_abort_state_1(&invalid) {
		assert false, 'unknown discriminant was accepted'
	}
}

fn test_arbitrary_json_clone_outlives_replaced_source() {
	mut source := json2.decode[json2.Any]('{"text":"π and \\u0000","nested":[null,true,42.5,{"key":["a","b"]}],"empty":{}}') or { panic(err) }
	retained := clone_json(&source)
	source = json2.Any('replacement'.to_owned())
	assert_json_value(&retained, '{"text":"π and \\u0000","nested":[null,true,42.5,{"key":["a","b"]}],"empty":{}}')
	assert_json_value(&source, '"replacement"')
}

fn test_decoded_nested_map_owns_each_inserted_value() {
	mut source := json2.decode[json2.Any]('{"first":{"key":"one"},"second":{"key":"two"}}') or { panic(err) }
	decoded := decode_map_string_map_string_string_1465(&source) or { panic(err) }
	assert_json_value(&source, '{"first":{"key":"one"},"second":{"key":"two"}}')
	// Both map entries retain their owned descendants after the input is gone.
	source = json2.Any('replacement'.to_owned())
	encoded := encode_map_string_map_string_string_1465(&decoded)
	assert_json_value(&encoded, '{"first":{"key":"one"},"second":{"key":"two"}}')
	assert_json_value(&source, '"replacement"')
}

fn test_channel_hub_delivers_typed_events_and_unregisters() {
	events := chan bool{cap: 2}
	mut hub := ChannelHub{}
	hub.register[bool](Channel[bool]{
		id:         9
		on_message: fn [events] (value bool) {
			events <- value
		}
	}, require_boolean)
	assert hub.count() == 1
	payload := json2.Any(true)
	hub.dispatch(9, &payload) or { panic(err) }
	select {
		value := <-events {
			assert value
		}
		else {
			assert false, 'registered handler was not called'
		}
	}
	// Dispatch borrows the registered handler, so the same callback is reusable.
	hub.dispatch(9, &payload) or { panic(err) }
	select {
		value := <-events {
			assert value
		}
		else {
			assert false, 'dispatch consumed the registered handler'
		}
	}

	// Registering the same id replaces the callback without adding a second entry.
	hub.register[bool](Channel[bool]{
		id:         9
		on_message: fn [events] (value bool) {
			events <- !value
		}
	}, require_boolean)
	assert hub.count() == 1
	hub.dispatch(9, &payload) or { panic(err) }
	select {
		value := <-events {
			assert !value
		}
		else {
			assert false, 'replacement handler was not called'
		}
	}
	hub.unregister(9)
	assert !hub.contains(9)
	assert hub.count() == 0
	hub.dispatch(9, &payload) or {
		assert err.msg().contains('unknown or closed native channel')
		return
	}
	assert false, 'closed channel accepted another event'
}

fn test_owned_inputs_remain_usable_when_explicitly_cloned() {
	mut client := new_commands(FixtureHost{ mode: .owned_answer })
	task := 'owned task'.to_owned()
	question := 'owned question'.to_owned()
	answer := 'owned answer'.to_owned()
	result := client.agent_answer_question(task.clone(), question.clone(), make_nullable_string(answer.clone())) or { panic(err) }
	assert result.status == .ok
	assert task == 'owned task'
	assert question == 'owned question'
	assert answer == 'owned answer'
}

fn test_spawn_call_preserves_values_and_errors() {
	worker := spawn_call[bool](fn () !bool { return true })
	assert worker.wait() or { panic(err) }
	failed := spawn_call[bool](fn () !bool { return error('background failure') })
	if _ := failed.wait() {
		assert false, 'background error was discarded'
	} else {
		assert err.msg() == 'background failure'
	}
}

fn test_indent_config_preserves_distinct_serialize_and_deserialize_keys() {
	serialize := IndentConfigSerialize{
		tab_size:      4
		insert_spaces: true
	}
	serialized := encode_indent_config_serialize_643(&serialize)
	assert_json_value(&serialized, '{"tabSize":4,"insertSpaces":true}')
	serialize_decoded := decode_indent_config_641(&serialized) or { panic(err) }
	if serialize_decoded is IndentConfigSerialize {
		assert serialize_decoded.tab_size == 4
		assert serialize_decoded.insert_spaces
	} else {
		assert false, 'camelCase keys selected the deserialize shape'
	}

	deserialize := IndentConfigDeserialize{
		tab_size:      8
		insert_spaces: false
	}
	deserialized := encode_indent_config_deserialize_642(&deserialize)
	assert_json_value(&deserialized, '{"tab-size":8,"insert-spaces":false}')
	deserialize_decoded := decode_indent_config_641(&deserialized) or { panic(err) }
	if deserialize_decoded is IndentConfigDeserialize {
		assert deserialize_decoded.tab_size == 8
		assert !deserialize_decoded.insert_spaces
	} else {
		assert false, 'hyphenated keys selected the serialize shape'
	}
}

fn test_never_property_rejects_fields_from_another_window_request_variant() {
	valid := json2.decode[json2.Any]('{"kind":"databaseConnect","id":"db-a"}') or { panic(err) }
	decoded := decode_window_request_deserialize_1285(&valid) or { panic(err) }
	assert decoded is WindowRequestDeserializeDatabaseConnect

	// `operation?: never` must be absent, even if its supplied value is null.
	invalid := json2.decode[json2.Any]('{"kind":"databaseConnect","id":"db-a","operation":null}') or { panic(err) }
	if _ := decode_window_request_deserialize_1285(&invalid) {
		assert false, 'a forbidden property from a different variant was accepted'
	}
}
