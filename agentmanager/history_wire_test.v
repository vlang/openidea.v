module agentmanager

import os
import rand
import x.json2

fn test_typed_stamp_wire_preserves_all_128_bits_and_rejects_overflow() {
	maximum := '340282366920938463463374607431768211455'
	hi, lo := parse_stamp_decimal(&maximum) or { panic(err) }
	assert hi == u64(0xffffffffffffffff)
	assert lo == u64(0xffffffffffffffff)
	assert stamp_decimal(hi, lo) == maximum
	stamp := Stamp{ exists: true, len: u64(0xffffffffffffffff), modified_hi: hi, modified_ns: lo }
	wire := stamp_json_text(&stamp)
	assert wire == '[18446744073709551615,340282366920938463463374607431768211455]'
	decoded := decode_stamp_text(wire.clone()) or { panic(err) }
	assert decoded == stamp
	for invalid in ['340282366920938463463374607431768211456', '-0', '1.0', '1e2', '00'] {
		if _ := decode_stamp_text('[1,${invalid}]') {
			assert false, 'accepted invalid u128 stamp ${invalid}'
		}
	}
	assert decode_stamp_text('null') or { panic(err) } == Stamp{}
}

fn test_typed_history_roundtrip_and_head_value_range_remain_distinct() {
	path := os.join_path(os.temp_dir(), 'openidea-history-u128-${rand.uuid_v4()}.json')
	defer { os.rm(path) or {} }
	wide := Stamp{ exists: true, len: 7, modified_hi: 1, modified_ns: 9 }
	file := TaskFile{
		task:  AgentTask{ id: 'wide' }
		turns: [
			?TurnStart(TurnStart{
				before: {
					'path': wide
				}
			}),
		]
	}
	wire := task_file_json_text(&file)
	assert wire.contains('[7,18446744073709551625]')
	os.write_file(path.clone(), wire) or { panic(err) }
	head, count := read_head(path.clone()) or { panic(err) }
	assert count == 0
	assert head.turns.len == 0
	body := read_body(path.clone()) or { panic(err) }
	turn := body.turns[0] or { panic('missing turn') }
	assert turn.get().before['path'] == wide
	// SavedHead uses serde_json::Value for its metadata, while the writer remains
	// able to serialize a typed u128. Preserve the original range error here.
	metadata := TaskFile{
		task:   AgentTask{ id: 'wide' }
		before: {
			'path': wide
		}
	}
	os.write_file(path.clone(), task_file_json_text(&metadata)) or { panic(err) }
	if _, _ := read_head(path.clone()) {
		assert false, 'head accepted a non-u64 JSON Value stamp'
	}
	_ := read_body(path.clone()) or { panic(err) }
}

fn test_typed_history_ignores_unknown_fields_and_checks_duplicate_struct_fields() {
	turn := decode_turn_start_text('{"future":1e400,"before":{"path":[1,0],"path":[2,1]},"changed":[]}') or { panic(err) }
	value := turn.value or { panic('missing turn') }
	assert value.before['path'].len == 2
	assert value.before['path'].modified_ns == 1
	assert value.changed != none
	if _ := decode_turn_start_text('{"stamped":true,"stamped":false}') {
		assert false, 'accepted duplicate struct field'
	}
	ordinary := TaskFile{
		task:   AgentTask{ id: 'ordinary' }
		before: {
			'a': Stamp{ exists: true, len: 1, modified_ns: 2 }
		}
		turns:  [?TurnStart(TurnStart{})]
	}
	text := task_file_json_text(&ordinary)
	actual := j_decode(text) or { panic(err) }
	expected_value := encode_task_file(&ordinary)
	expected := j_decode(j_encode(&expected_value)) or { panic(err) }
	assert actual == expected
	assert json2.encode(actual).contains('"turns"')
}
