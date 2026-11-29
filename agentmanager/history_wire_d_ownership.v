module agentmanager

import x.json2

// SavedBody and serde_json::to_vec deserialize/serialize typed u128 stamps.
// SavedHead deliberately retains its separate JSON Value (u64) path. Keeping
// the typed wire here preserves that distinction without alternate JSON shapes.
fn stamp_decimal(high u64, low u64) string {
	if high == 0 { return low.str() }
	mut words := [u32(low), u32(low >> 32), u32(high), u32(high >> 32)]!
	mut digits := []u8{}
	for words[0] != 0 || words[1] != 0 || words[2] != 0 || words[3] != 0 {
		mut remainder := u64(0)
		for index := 3; index >= 0; index-- {
			part := (remainder << 32) | u64(words[index])
			words[index] = u32(part / 10)
			remainder = part % 10
		}
		digits << u8(remainder) + `0`
	}
	digits.reverse_in_place()
	return digits.bytestr()
}

fn parse_stamp_decimal(text &string) !(u64, u64) {
	if text.len == 0 || (text.len > 1 && (*text)[0] == `0`) { return error('invalid u128 stamp') }
	mut words := [u32(0), u32(0), u32(0), u32(0)]!
	for byte in text.bytes() {
		if byte < `0` || byte > `9` { return error('expected unsigned integer stamp') }
		mut carry := u64(byte - `0`)
		for index in 0 .. 4 {
			part := u64(words[index]) * 10 + carry
			words[index] = u32(part)
			carry = part >> 32
		}
		if carry != 0 { return error('u128 stamp out of range') }
	}
	return (u64(words[3]) << 32) | u64(words[2]), (u64(words[1]) << 32) | u64(words[0])
}

fn stamp_json_text(value &Stamp) string {
	if !value.exists { return 'null' }
	return '[${value.len},${stamp_decimal(value.modified_hi, value.modified_ns)}]'
}

fn snapshot_json_text(value &map[string]Stamp) string {
	mut keys := value.keys()
	keys.sort()
	mut fields := []string{}
	for key in keys {
		stamp := value[key] or { continue }
		fields << json2.encode(key.clone()) + ':' + stamp_json_text(&stamp)
	}
	return '{' + fields.join(',') + '}'
}

fn json_add_raw_field(object string, name string, value string) string {
	separator := if object.len > 2 { ',' } else { '' }
	return object[..object.len - 1] + separator + json2.encode(name) + ':' + value + '}'
}

fn turn_start_json_text(value &TurnStart) string {
	mut fields := map[string]json2.Any{}
	if head := value.head { j_insert(mut fields, 'head', encode_string(&head)) }
	if value.heads.len > 0 { j_insert(mut fields, 'heads', encode_map_string(&value.heads)) }
	if value.saved.values.len > 0 { j_insert(mut fields, 'saved', encode_string_set(&value.saved)) }
	if changed := value.changed { j_insert(mut fields, 'changed', encode_string_set(&changed)) }
	if value.stamped { j_insert(mut fields, 'stamped', json2.Any(true)) }
	wire_value := json2.Any(fields)
	text := j_encode(&wire_value)
	return if value.before.len > 0 {
		json_add_raw_field(text, 'before', snapshot_json_text(&value.before))
	} else {
		text
	}
}

fn task_file_json_text(value &TaskFile) string {
	// Only stamp fields need a typed numeric writer; all other native codecs keep
	// their serde field names, defaults and omission rules.
	mut fields := map[string]json2.Any{}
	j_insert(mut fields, 'task', encode_agent_task(&value.task))
	if item := value.session_id {
		j_insert(mut fields, 'sessionId', encode_string(&item))
	} else {
		j_insert(mut fields, 'sessionId', j_null())
	}
	j_insert(mut fields, 'entries', encode_array_agent_entry(&value.entries))
	j_insert(mut fields, 'wanted', encode_array_agent_config_choice(&value.wanted))
	if item := value.pending_switch {
		j_insert(mut fields, 'pendingSwitch', encode_pending_model(&item))
	}
	if item := value.saved { j_insert(mut fields, 'saved', encode_string(&item)) }
	if item := value.touched { j_insert(mut fields, 'touched', encode_string_set(&item)) }
	if value.subagents.len > 0 {
		j_insert(mut fields, 'subagents', encode_array_saved_subagent(&value.subagents))
	}
	if value.pending_rollback != 0 {
		j_insert(mut fields, 'pendingRollback', encode_u32(&value.pending_rollback))
	}
	if value.title_renamed { j_insert(mut fields, 'titleRenamed', json2.Any(true)) }
	if value.ephemeral { j_insert(mut fields, 'ephemeral', json2.Any(true)) }
	if item := value.pending_native_fork {
		j_insert(mut fields, 'pendingNativeFork', encode_fork_start(&item))
	}
	wire_value := json2.Any(fields)
	mut text := j_encode(&wire_value)
	if value.before.len > 0 {
		text = json_add_raw_field(text, 'before', snapshot_json_text(&value.before))
	}
	if value.turns.len > 0 {
		mut turns := []string{}
		for turn in value.turns {
			if start := turn {
				turns << turn_start_json_text(&start)
			} else {
				turns << 'null'
			}
		}
		text = json_add_raw_field(text, 'turns', '[' + turns.join(',') + ']')
	}
	return text
}

fn decode_stamp_text(source string) !Stamp {
	if source.trim_space() == 'null' { return Stamp{} }
	parts := j_raw_array(source) or { return err }
	if parts.len != 2 { return error('expected two stamp elements') }
	length := j_decode(parts[0].clone()) or { return err }
	len := decode_u64(&length) or { return err }
	modified := parts[1].clone()
	hi, lo := parse_stamp_decimal(&modified) or { return err }
	return Stamp{ exists: true, len: len, modified_hi: hi, modified_ns: lo }
}

fn decode_snapshot_text(source string) !map[string]Stamp {
	fields := j_raw_object(source, [], false) or { return err }
	mut result := map[string]Stamp{}
	for name, raw in fields {
		stamp := decode_stamp_text(raw.clone()) or { return err }
		insert_map_stamp(mut result, name.clone(), stamp)
	}
	return result
}

fn decode_turn_start_text(source string) !OptionalValue[TurnStart] {
	if source.trim_space() == 'null' { return OptionalValue[TurnStart]{} }
	fields := j_raw_object(source, ['head', 'heads', 'before', 'saved', 'changed', 'stamped'], true) or { return err }
	mut rest := map[string]json2.Any{}
	mut before := map[string]Stamp{}
	for name, raw in fields {
		if name == 'before' {
			before = decode_snapshot_text(raw.clone()) or { return err }
		} else {
			parsed := j_decode(raw.clone()) or { return err }
			j_insert(mut rest, name.clone(), parsed)
		}
	}
	value := json2.Any(rest)
	mut turn := decode_turn_start(&value) or { return err }
	turn.before = before
	return OptionalValue[TurnStart]{ value: turn }
}

fn decode_turns_text(source string) ![]?TurnStart {
	parts := j_raw_array(source) or { return err }
	mut turns := []?TurnStart{}
	for part in parts {
		turn := decode_turn_start_text(part.clone()) or { return err }
		turns << turn.value
	}
	return turns
}
