module jdtls

import x.json2
import math

pub fn clone_json(value &json2.Any) json2.Any {
	return match value {
		string { json2.Any(value.clone()) }
		[]json2.Any {
			mut out := []json2.Any{}
			for item in value { out << clone_json(&item) }
			json2.Any(out)
		}
		map[string]json2.Any {
			mut out := map[string]json2.Any{}
			for key, item in value { put_json(mut out, key.clone(), clone_json(&item)) }
			json2.Any(out)
		}
		else { *value }
	}
}

fn put_json(mut object map[string]json2.Any, key string, value json2.Any) { object[key] = value }

fn object(value map[string]json2.Any) json2.Any { return json2.Any(value) }

fn get_json(value &json2.Any, key string) ?json2.Any {
	if value is map[string]json2.Any {
		for name, item in value { if name == key { return clone_json(&item) } }
	}
	return none
}

pub fn json_at(value &json2.Any, pointer string) ?json2.Any {
	if pointer == '' { return clone_json(value) }
	if !pointer.starts_with('/') { return none }
	return json_at_parts(value, pointer[1..].split('/'), 0)
}

fn json_at_parts(value &json2.Any, parts &[]string, depth int) ?json2.Any {
	if depth == parts.len { return clone_json(value) }
	part := parts[depth].replace('~1', '/').replace('~0', '~')
	next := get_json(value, part) or { return none }
	return json_at_parts(&next, parts, depth + 1)
}

fn as_object(value &json2.Any) map[string]json2.Any {
	mut out := map[string]json2.Any{}
	if value is map[string]json2.Any {
		for key, item in value { put_json(mut out, key.clone(), clone_json(&item)) }
	}
	return out
}

fn as_array(value &json2.Any) []json2.Any {
	mut out := []json2.Any{}
	if value is []json2.Any {
		for item in value { out << clone_json(&item) }
	}
	return out
}

fn clone_values(values &[]json2.Any) []json2.Any {
	mut out := []json2.Any{}
	for value in values { out << clone_json(value) }
	return out
}

fn as_string(value &json2.Any) ?string {
	if value is string { return value.clone() }
	return none
}

fn as_i64(value &json2.Any) ?i64 {
	return match value {
		f64 {
			if math.is_nan(value) || math.is_inf(value, 0) || value < -9223372036854775808.0 || value >= 9223372036854775808.0 {
				none
			} else if value == f64(i64(value)) {
				i64(value)
			} else {
				none
			}
		}
		int { i64(value) }
		i64 { value }
		i32 { i64(value) }
		i16 { i64(value) }
		i8 { i64(value) }
		u8 { i64(value) }
		u16 { i64(value) }
		u32 { i64(value) }
		u64 {
			if value <= u64(max_i64) { i64(value) } else { none }
		}
		else { none }
	}
}

fn set_json_path(value &json2.Any, parts []string, item json2.Any) json2.Any {
	if parts.len == 0 { return item }
	mut map_value := as_object(value)
	child := get_json(value, parts[0]) or { object({}) }
	put_json(mut map_value, parts[0].clone(), set_json_path(&child, parts[1..].clone(), item))
	return object(map_value)
}

fn merge_json(base &json2.Any, update &json2.Any) json2.Any {
	if base is map[string]json2.Any && update is map[string]json2.Any {
		mut result := as_object(base)
		for key, value in update {
			old := get_json(base, key.clone()) or { json2.Any(json2.Null{}) }
			put_json(mut result, key.clone(), merge_json(&old, &value))
		}
		return object(result)
	}
	return clone_json(update)
}

fn strings_json(values &[]string) json2.Any {
	mut out := []json2.Any{}
	for value in values { out << json2.Any(value.clone()) }
	return json2.Any(out)
}

fn json_strings(value &json2.Any) []string {
	mut out := []string{}
	if value is []json2.Any {
		for item in value { if text := as_string(&item) { out << text } }
	}
	return out
}

pub fn all_settings(config &LanguageServerConfig) json2.Any {
	mut initial := clone_json(&config.initialization_options)
	if config.name == server_name {
		initial = get_json(&initial, 'settings') or { object({}) }
		if wrapped := get_json(&config.settings, 'settings') {
			initial = merge_json(&initial, &wrapped)
		}
		mut direct := as_object(&config.settings)
		direct.delete('settings')
		value := object(direct)
		return merge_json(&initial, &value)
	}
	if config.settings !is json2.Null { return merge_json(&initial, &config.settings) }
	return initial
}
