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

fn test_delivery_materializes_valid_unicode_pairs_and_escaped_known_keys() {
	text := '{"claudeInstructionFiles":"\\uD83D\\uDE00","claudeMdExcludes":["\\ud800\\udc00","\\uDBFF\\uDFFF"],"claude\\u0041ddDir":"prefix \\uD83D\\uDE00 suffix","\\uD83D\\uDE00":"ignored"}'
	delivery := delivery_from_json(&text) or { panic(err) }
	assert delivery.claude_instruction_files == ?string('😀')
	assert delivery.claude_add_dir == ?string('prefix 😀 suffix')
	assert delivery.claude_md_excludes == [rune(0x10000).str(), rune(0x10ffff).str()]
	literal := '{"claudeInstructionFiles":"\\\\uD800"}'
	decoded := delivery_from_json(&literal) or { panic(err) }
	assert decoded.claude_instruction_files == ?string('\\uD800')
}

fn test_delivery_rejects_invalid_unicode_pairs_in_keys_and_known_values() {
	for escape in ['\\uD800', '\\uDC00', '\\uD800\\uE000', '\\uDBFF\\uFFFF', '\\uD800\\uDBFF',
		'\\uD800x', '\\uD800\\\\uDC00'] {
		for name in ['autoMemory', 'claudeInstructionFiles', 'claudeAddDir',
			'codexDeveloperInstructions', 'copilotSystemMessage'] {
			text := '{"${name}":"${escape}"}'
			if _ := delivery_from_json(&text) {
				assert false, 'malformed Unicode accepted in ${name}'
			} else {
				assert err.msg().contains('surrogate')
			}
		}
		for text in ['{"${escape}":null}', '{"claudeMdExcludes":["ok","${escape}"]}',
			'{"ignored":"${escape}","claude\\u0041ddDir":"${escape}"}'] {
			if _ := delivery_from_json(&text) {
				assert false, 'malformed materialized Unicode was accepted'
			} else {
				assert err.msg().contains('surrogate')
			}
		}
	}
}

fn test_delivery_ignored_fields_preserve_uninterpreted_unicode_escapes() {
	for escape in ['\\uD800', '\\uDC00', '\\uD800\\uE000', '\\uD800\\uD800', '\\uDBFF\\uDFFF'] {
		text := '{"claudeInstructionFiles":"kept","ignored":"${escape}","nested":{"${escape}":["${escape}",{"x":"${escape}"}]},"autoMemory":"off"}'
		original := text.clone()
		decoded := delivery_from_json(&text) or { panic(err) }
		assert decoded.auto_memory == .off
		assert decoded.claude_instruction_files == ?string('kept')
		assert text == original
	}
}

fn test_delivery_ignored_fields_still_validate_escape_syntax_and_controls() {
	for escape in ['\\u12', '\\uZZZZ', '\\uD800\\u12', '\\x41', '\\a', '\n'] {
		text := '{"ignored":"${escape}","autoMemory":"off"}'
		if _ := delivery_from_json(&text) {
			assert false, 'invalid ignored-field JSON string was accepted'
		}
	}
}

fn test_delivery_rejects_invalid_utf8_before_string_scanning() {
	for name in ['claudeInstructionFiles', 'ignored'] {
		text := '{"${name}":"' + [u8(0xff)].bytestr() + '"}'
		if _ := delivery_from_json(&text) {
			assert false, 'invalid UTF-8 Delivery input was accepted'
		} else {
			assert err.msg() == 'invalid UTF-8 in Delivery JSON'
		}
	}
}
