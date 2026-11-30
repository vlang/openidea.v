module lspmanager

import x.json2

// JSON is confined to the ACP wire and persisted format. The live manager uses
// typed domain records; cloning a borrowed wire value gives its receiver ownership.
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

pub fn j_get(value &json2.Any, key string) ?json2.Any {
	if value is map[string]json2.Any {
		for name, item in value { if name == key { return j_clone(&item) } }
	}
	return none
}

pub fn j_ptr(value &json2.Any, pointer string) ?json2.Any {
	if pointer == '' { return j_clone(value) }
	if !pointer.starts_with('/') { return none }
	return j_ptr_segments(value, pointer[1..].split('/'), 0)
}

fn j_ptr_segments(value &json2.Any, segments &[]string, depth int) ?json2.Any {
	if depth == segments.len { return j_clone(value) }
	key := segments[depth].replace('~1', '/').replace('~0', '~')
	match value {
		map[string]json2.Any {
			for name, item in value {
				if name == key { return j_ptr_segments(&item, segments, depth + 1) }
			}
		}
		[]json2.Any {
			if key == '' || (key.len > 1 && key[0] == `0`) || key.bytes().any(it < `0` || it > `9`) {
				return none
			}
			index := key.parse_uint(10, 64) or { return none }
			if index >= u64(value.len) { return none }
			for i, item in value {
				if u64(i) == index { return j_ptr_segments(&item, segments, depth + 1) }
			}
		}
		else {}
	}
	return none
}

pub fn j_string(value &json2.Any) ?string {
	if value is string { return value.clone() }
	return none
}

pub fn j_bool(value &json2.Any) ?bool {
	if value is bool { return value }
	return none
}

pub fn j_array(value &json2.Any) []json2.Any {
	if value is []json2.Any {
		mut out := []json2.Any{}
		for item in value { out << j_clone(&item) }
		return out
	}
	return []json2.Any{}
}

pub fn j_object(value &json2.Any) map[string]json2.Any {
	if value is map[string]json2.Any {
		mut out := map[string]json2.Any{}
		for key, item in value { j_insert(mut out, key.clone(), j_clone(&item)) }
		return out
	}
	return map[string]json2.Any{}
}

pub fn j_number(value &json2.Any) ?f64 {
	return match value {
		f64 { value }
		f32 { f64(value) }
		int { f64(value) }
		i64 { f64(value) }
		i32 { f64(value) }
		i16 { f64(value) }
		i8 { f64(value) }
		u64 { f64(value) }
		u32 { f64(value) }
		u16 { f64(value) }
		u8 { f64(value) }
		else { none }
	}
}

pub fn j_u64(value &json2.Any) ?u64 {
	return match value {
		u64 { value }
		u32 { u64(value) }
		u16 { u64(value) }
		u8 { u64(value) }
		i64 {
			if value < 0 { none } else { u64(value) }
		}
		int {
			if value < 0 { none } else { u64(value) }
		}
		i32 {
			if value < 0 { none } else { u64(value) }
		}
		i16 {
			if value < 0 { none } else { u64(value) }
		}
		i8 {
			if value < 0 { none } else { u64(value) }
		}
		else { none }
	}
}

fn j_null() json2.Any { return json2.Any(json2.Null{}) }

fn j_text(value &json2.Any, key string) ?string {
	item := j_get(value, key) or { return none }
	return j_string(&item)
}

fn j_flag(value &json2.Any, key string) bool {
	item := j_get(value, key) or { return false }
	return j_bool(&item) or { false }
}

fn j_has(value &json2.Any, key string) bool {
	item := j_get(value, key) or { return false }
	return item !is json2.Null
}

fn j_put(mut value json2.Any, key string, item json2.Any) {
	mut object := j_object(&value)
	j_insert(mut object, key, item)
	value = json2.Any(object)
}

fn j_values_strings(values &[]string) json2.Any {
	mut out := []json2.Any{}
	for value in values { out << json2.Any(value.clone()) }
	return json2.Any(out)
}

fn j_is_object(value &json2.Any) bool { return value is map[string]json2.Any }

fn j_is_array(value &json2.Any) bool { return value is []json2.Any }
