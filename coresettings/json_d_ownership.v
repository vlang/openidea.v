module coresettings

import math
import x.json2

pub fn j_clone(value &json2.Any) json2.Any {
	return match value {
		string { json2.Any(value.clone()) }
		[]json2.Any {
			mut out := []json2.Any{}
			for item in value { out << j_clone(&item) }
			json2.Any(out)
		}
		map[string]json2.Any {
			mut out := map[string]json2.Any{}
			for key, item in value { j_insert(mut out, key.clone(), j_clone(&item)) }
			json2.Any(out)
		}
		else { *value }
	}
}

fn j_insert(mut out map[string]json2.Any, key string, value json2.Any) { out[key] = value }

fn j_null() json2.Any { return json2.Any(json2.Null{}) }

pub fn encode_json(value &json2.Any) json2.Any { return j_clone(value) }

pub fn decode_json(value &json2.Any) !json2.Any { return j_clone(value) }

pub fn clone_json(value &json2.Any) json2.Any { return j_clone(value) }

pub fn encode_string(value &string) json2.Any { return json2.Any(value.clone()) }

pub fn decode_string(value &json2.Any) !string {
	if value is string { return value.clone() }
	return error('expected string')
}

pub fn clone_string(value &string) string { return value.clone() }

pub fn encode_bool(value &bool) json2.Any { return json2.Any(*value) }

pub fn decode_bool(value &json2.Any) !bool {
	if value is bool { return value }
	return error('expected boolean')
}

pub fn clone_bool(value &bool) bool { return *value }

fn unsigned(value &json2.Any, maximum u64) !u64 {
	match value {
		u64 {
			if value <= maximum { return value }
		}
		u32 { return u64(value) }
		u16 { return u64(value) }
		u8 { return u64(value) }
		i64 {
			if value >= 0 && u64(value) <= maximum { return u64(value) }
		}
		int {
			if value >= 0 && u64(value) <= maximum { return u64(value) }
		}
		else {}
	}
	return error('expected unsigned integer within range')
}

pub fn encode_u8(value &u8) json2.Any { return json2.Any(u64(*value)) }

pub fn decode_u8(value &json2.Any) !u8 {
	n := unsigned(value, 255) or { return err }
	if n > 255 { return error('integer out of range') }
	return u8(n)
}

pub fn clone_u8(value &u8) u8 { return *value }

pub fn encode_u16(value &u16) json2.Any { return json2.Any(u64(*value)) }

pub fn decode_u16(value &json2.Any) !u16 {
	n := unsigned(value, 65535) or { return err }
	if n > 65535 { return error('integer out of range') }
	return u16(n)
}

pub fn clone_u16(value &u16) u16 { return *value }

pub fn encode_u32(value &u32) json2.Any { return json2.Any(u64(*value)) }

pub fn decode_u32(value &json2.Any) !u32 {
	n := unsigned(value, 4294967295) or { return err }
	if n > 4294967295 { return error('integer out of range') }
	return u32(n)
}

pub fn clone_u32(value &u32) u32 { return *value }

pub fn encode_f32(value &f32) json2.Any { return json2.Any(f64(*value)) }

pub fn decode_f32(value &json2.Any) !f32 {
	number := match value {
		f64 { value }
		f32 { f64(value) }
		u64 { f64(value) }
		i64 { f64(value) }
		i32 { f64(value) }
		i16 { f64(value) }
		i8 { f64(value) }
		u32 { f64(value) }
		u16 { f64(value) }
		u8 { f64(value) }
		int { f64(value) }
		else { return error('expected number') }
	}
	if math.is_inf(number, 0) || math.is_nan(number) { return error('expected finite number') }
	return f32(number)
}

pub fn clone_f32(value &f32) f32 { return *value }
