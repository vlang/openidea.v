module agentmemory

fn test_delivery_rejects_duplicate_known_fields_after_json_key_decoding() {
	for name in delivery_field_names {
		text := '{"${name}":null,"${name}":null}'
		if _ := validate_delivery_keys(&text) {
			assert false, 'duplicate known field ${name} was accepted'
		} else {
			assert err.msg() == 'duplicate field `${name}`'
		}
	}
	for text in [
		'{"autoMemory":"inherit","auto\\u004demory":"off"}',
		'{"\\u0063odexUseMemories":null,"codexUseMemories":true}',
		'{"claudeMdExcludes":[],"claudeMdExcludes":[]}',
	] {
		if _ := delivery_from_json(&text) {
			assert false, 'duplicate decoded Delivery field was accepted'
		} else {
			assert err.msg().starts_with('duplicate field `')
		}
	}
}

fn test_delivery_duplicate_check_ignores_unknown_fields_and_nested_keys() {
	text := '{"ignored":{"autoMemory":0,"autoMemory":1},"ignored":[{"codexUseMemories":1,"codexUseMemories":2}],"claudeInstructionFiles":"quoted \\\" autoMemory,{}[]", "autoMemory":"off"}'
	delivery := delivery_from_json(&text) or { panic(err) }
	assert delivery.auto_memory == .off
	assert delivery.claude_instruction_files == ?string('quoted " autoMemory,{}[]')
	escaped := '{"unknown\\\"name":0,"unknown\\\"name":1,"autoMemory":"readOnly"}'
	decoded := delivery_from_json(&escaped) or { panic(err) }
	assert decoded.auto_memory == .read_only
}

fn test_delivery_duplicate_scanner_handles_empty_and_malformed_inputs() {
	for text in ['', ' ', '[]', 'null', '{'] {
		validate_delivery_keys(&text) or { panic(err) }
	}
	for text in ['{"autoMemory', '{"x":"unterminated', '{"x":"trailing\\'] {
		if _ := validate_delivery_keys(&text) {
			assert false, 'unterminated string was accepted by scanner'
		}
	}
}
