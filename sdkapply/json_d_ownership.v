module sdkapply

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

fn j_insert(mut value map[string]json2.Any, key string, item json2.Any) { value[key] = item }

pub fn j_get(value &json2.Any, key string) ?json2.Any {
	if value is map[string]json2.Any {
		for name, item in value { if name == key { return j_clone(&item) } }
	}
	return none
}

pub fn j_path(value &json2.Any, path string) ?json2.Any {
	return j_segments(value, path.split('.'), 0)
}

fn j_segments(value &json2.Any, segments &[]string, at int) ?json2.Any {
	if at >= segments.len { return j_clone(value) }
	next := j_get(value, segments[at]) or { return none }
	return j_segments(&next, segments, at + 1)
}

pub fn j_string(value &json2.Any) ?string {
	if value is string { return value.clone() }
	return none
}

pub fn j_strings(value &json2.Any) []string {
	mut out := []string{}
	if value is []json2.Any {
		for item in value { if item is string { out << item.clone() } }
	}
	return out
}

fn j_text(value &json2.Any, key string) string {
	item := j_get(value, key) or { return '' }
	return j_string(&item) or { '' }
}

fn j_flag(value &json2.Any, key string, fallback bool) bool {
	item := j_get(value, key) or { return fallback }
	if item is bool { return item }
	return fallback
}

fn j_string_list(value &json2.Any, key string) []string {
	item := j_get(value, key) or { return []string{} }
	return j_strings(&item)
}

fn j_string_map(value &json2.Any) map[string]string {
	mut out := map[string]string{}
	if value is map[string]json2.Any {
		for key, item in value { if item is string { out[key.clone()] = item.clone() } }
	}
	return out
}

fn j_object(value &json2.Any) map[string]json2.Any {
	mut out := map[string]json2.Any{}
	if value is map[string]json2.Any {
		for key, item in value { j_insert(mut out, key.clone(), j_clone(&item)) }
	}
	return out
}

fn j_array(value &json2.Any) []json2.Any {
	mut out := []json2.Any{}
	if value is []json2.Any {
		for item in value { out << j_clone(&item) }
	}
	return out
}

fn json_strings(values &[]string) json2.Any {
	mut out := []json2.Any{}
	for value in values { out << json2.Any(value.clone()) }
	return json2.Any(out)
}

pub fn j_set_path(mut value json2.Any, path string, item json2.Any) {
	j_set_segments(mut value, path.split('.'), 0, item)
}

fn j_set_segments(mut value json2.Any, keys &[]string, at int, item json2.Any) {
	if at == keys.len {
		value = item
		return
	}
	mut object := j_object(&value)
	mut child := j_get(&value, keys[at]) or { json2.Any(map[string]json2.Any{}) }
	j_set_segments(mut child, keys, at + 1, item)
	j_insert(mut object, keys[at].clone(), child)
	value = json2.Any(object)
}

// Rust object_entry yields a mutable map slot. V uses an owned subtree and
// writes it back explicitly, keeping the parent's borrow out of nested calls.
fn object_entry(value &json2.Any, key string) json2.Any {
	item := j_get(value, key) or { return json2.Any(map[string]json2.Any{}) }
	if j_is_object(&item) { return item }
	return json2.Any(map[string]json2.Any{})
}

pub fn merge(mut base json2.Any, layer json2.Any) {
	if j_is_object(&base) && layer is map[string]json2.Any {
		mut out := j_object(&base)
		for key, value in layer {
			mut existing := j_get(&base, key.clone()) or { json2.Any(json2.Null{}) }
			merge(mut existing, j_clone(&value))
			j_insert(mut out, key.clone(), existing)
		}
		base = json2.Any(out)
	} else {
		base = layer
	}
}

fn j_is_object(value &json2.Any) bool { return value is map[string]json2.Any }

fn j_is_array(value &json2.Any) bool { return value is []json2.Any }

fn layer(path string, value json2.Any) json2.Any {
	mut result := json2.Any(map[string]json2.Any{})
	j_set_path(mut result, path, value)
	return result
}

pub fn merge_init_options(mut cfg LanguageServerConfig, value json2.Any) {
	mut current := json2.Any(j_object(&cfg.initialization_options))
	merge(mut current, value)
	if toml_compatible(&current) { cfg.initialization_options = current }
}

// TOML cannot represent nulls. Rust's TOML serialization rejects the whole
// initialization layer in this case; preserve its original value as it does.
fn toml_compatible(value &json2.Any) bool {
	return match value {
		json2.Null { false }
		[]json2.Any {
			mut valid := true
			for item in value {
				if !toml_compatible(&item) {
					valid = false
					break
				}
			}
			valid
		}
		map[string]json2.Any {
			mut valid := true
			for _, item in value {
				if !toml_compatible(&item) {
					valid = false
					break
				}
			}
			valid
		}
		else { true }
	}
}

fn set_init(mut cfg LanguageServerConfig, path string, value json2.Any) {
	merge_init_options(mut cfg, layer(path, value))
}

fn set_settings(mut cfg LanguageServerConfig, path string, value json2.Any) {
	mut current := json2.Any(j_object(&cfg.settings))
	merge(mut current, layer(path, value))
	cfg.settings = current
}
