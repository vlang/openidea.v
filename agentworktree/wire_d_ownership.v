module agentworktree

import x.json2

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

fn stamp_json(value &Stamp) string {
	if !value.present { return 'null'.to_owned() }
	return '[${value.length},${stamp_decimal(value.modified_high, value.modified_low)}]'
}

fn decode_stamp(text string) !Stamp {
	if text.trim_space() == 'null' { return Stamp{} }
	parts := j_raw_array(text) or { return err }
	if parts.len != 2 { return error('expected two stamp elements') }
	length_high, length_low := parse_stamp_decimal(&parts[0])!
	if length_high != 0 { return error('u64 length out of range') }
	hi, low := parse_stamp_decimal(&parts[1])!
	return Stamp{ present: true, length: length_low, modified_high: hi, modified_low: low }
}

// Exact serde shape: absent and empty members are omitted, except changed=Some
// (empty), which remains []. Stamp timestamps are unsigned 128-bit JSON numbers.
pub fn (start &TurnStart) to_json() string {
	mut fields := []string{}
	if head := start.head { fields << '"head":' + json2.encode(head.clone()) }
	if start.heads.len != 0 {
		mut pairs := []string{}
		for key in sorted_keys(&start.heads) {
			pairs << json2.encode(key.clone()) + ':' + json2.encode(start.heads[key].clone())
		}
		fields << '"heads":{' + pairs.join(',') + '}'
	}
	if start.before.len != 0 {
		mut pairs := []string{}
		for key in sorted_keys(&start.before) {
			value := start.before[key]
			pairs << json2.encode(key.clone()) + ':' + stamp_json(&value)
		}
		fields << '"before":{' + pairs.join(',') + '}'
	}
	if start.saved.len != 0 { fields << '"saved":' + json2.encode(sorted_keys(&start.saved)) }
	if start.changed.present {
		fields << '"changed":' + json2.encode(sorted_keys(&start.changed.paths))
	}
	if !is_false(&start.stamped) { fields << '"stamped":true' }
	return '{' + fields.join(',') + '}'
}

fn decode_set(text string) !map[string]bool {
	parts := j_raw_array(text)!
	mut output := map[string]bool{}
	for part in parts {
		key := decode_wire_string(part.clone())!
		output[key.clone()] = true
	}
	return output
}

fn decode_wire_string(text string) !string {
	if !text.starts_with('"') { return error('expected JSON string') }
	return json2.decode[string](text)!
}

pub fn decode_turn_start(text string) !TurnStart {
	fields := j_raw_object(text, ['head', 'heads', 'before', 'saved', 'changed', 'stamped'], true)!
	mut output := TurnStart{}
	if 'head' in fields {
		raw := fields['head'].clone()
		if raw != 'null' { output.head = decode_wire_string(raw)! }
	}
	if 'heads' in fields {
		values := j_raw_object(fields['heads'].clone(), [], false)!
		for key, raw in values {
			value := decode_wire_string(raw.clone())!
			output.heads[key.clone()] = value.clone()
		}
	}
	if 'before' in fields {
		values := j_raw_object(fields['before'].clone(), [], false)!
		for key, raw in values { output.before[key.clone()] = decode_stamp(raw.clone())! }
	}
	if 'saved' in fields { output.saved = decode_set(fields['saved'].clone())! }
	if 'changed' in fields {
		raw := fields['changed'].clone()
		if raw != 'null' { output.changed = Touched{ present: true, paths: decode_set(raw)! } }
	}
	if 'stamped' in fields {
		raw := fields['stamped']
		if raw != 'true' && raw != 'false' { return error('expected JSON boolean') }
		output.stamped = raw == 'true'
	}
	return output
}
