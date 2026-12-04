module pluginuipoints

import json2
import encoding.utf8
import strconv
import math

fn quoted(value &string) string { return json2.encode(value.clone()) }

fn json[T](value &T) string { return json2.encode(value.clone()) }

fn raw_field(fields &[]RawProperty, key string) ?string {
	// Ordinary serde_json objects keep the last duplicate key. Property-schema
	// uniqueness is checked separately by ordered_properties.
	for i := fields.len - 1; i >= 0; i-- {
		if fields[i].key == key { return fields[i].raw.clone() }
	}
	return none
}

fn checked_fields(raw &string, known &[]string, required &[]string) ![]RawProperty {
	fields := raw_object(raw) or { return err }
	mut seen := []string{}
	for field in fields {
		if field.key !in *known { return error('unknown field `${field.key}`') }
		if field.key in seen { return error('duplicate field `${field.key}`') }
		seen << field.key.clone()
	}
	for name in required {
		if name !in seen { return error('missing field `${name}`') }
	}
	return fields.clone()
}

fn get_string(fields &[]RawProperty, name string, fallback string) !string {
	if raw := raw_field(fields, name.clone()) {
		if !raw.starts_with('"') { return error('`${name}` must be a string') }
		return json2.decode[string](raw.clone()) or { return err }
	}
	return fallback.clone()
}

struct OptionalString implements IClone {
	values []string
}

fn (v &OptionalString) option() ?string {
	if v.values.len == 0 { return none }
	return v.values[0].clone()
}

fn get_optional_string(fields &[]RawProperty, name string) !OptionalString {
	if raw := raw_field(fields, name.clone()) {
		if raw == 'null' { return OptionalString{} }
		if !raw.starts_with('"') { return error('`${name}` must be a string') }
		v := json2.decode[string](raw.clone()) or { return err }
		return OptionalString{ values: [v] }
	}
	return OptionalString{}
}

fn get_bool(fields &[]RawProperty, name string, fallback bool) !bool {
	if raw := raw_field(fields, name.clone()) {
		if raw == 'true' { return true }
		if raw == 'false' { return false }
		return error('`${name}` must be a boolean')
	}
	return fallback
}

struct OptionalBool {
	present bool
	value   bool
}

fn (v OptionalBool) option() ?bool {
	if !v.present { return none }
	return v.value
}

fn get_optional_bool(fields &[]RawProperty, name string) !OptionalBool {
	if raw := raw_field(fields, name.clone()) {
		if raw == 'null' { return OptionalBool{} }
		if raw == 'true' { return OptionalBool{ present: true, value: true } }
		if raw == 'false' { return OptionalBool{ present: true } }
		return error('`${name}` must be a boolean')
	}
	return OptionalBool{}
}

fn get_u32(fields &[]RawProperty, name string, fallback u32) !u32 {
	if raw := raw_field(fields, name.clone()) {
		if raw.len == 0 || raw.bytes().any(!it.is_digit()) {
			return error('`${name}` must be a u32')
		}
		value := strconv.parse_uint(raw.clone(), 10, 32) or { return error('`${name}` must be a u32') }
		return u32(value)
	}
	return fallback
}

fn get_strings(fields &[]RawProperty, name string) ![]string {
	if raw := raw_field(fields, name.clone()) {
		items := raw_array(&raw) or { return error('`${name}` must be an array') }
		mut out := []string{}
		for item in items {
			if !item.starts_with('"') { return error('`${name}` must list strings') }
			out << json2.decode[string](item.clone()) or { return err }
		}
		return out.clone()
	}
	return []string{}
}

fn has_field(fields &[]RawProperty, name string) bool {
	return raw_field(fields, name.clone()) != none
}

fn json_field(name string, value string) string { return quoted(name) + ':' + value.clone() }

fn json_object(fields &[]string) string { return '{' + fields.join(',') + '}' }

fn json_array(items &[]string) string { return '[' + items.join(',') + ']' }

fn valid_json(raw &string) bool {
	if !utf8.validate_str(raw.clone()) { return false }
	mut p := JsonWireParser{ source: raw.clone() }
	p.skip_value(0) or { return false }
	p.whitespace()
	return p.position == p.source.len
}

fn is_integer(raw &string) bool {
	if *raw == '-0' || raw.len == 0 || raw.contains('.') || raw.contains('e') || raw.contains('E') {
		return false
	}
	if !valid_json(raw) { return false }
	digits := if raw.starts_with('-') { raw[1..] } else { raw.clone() }
	if digits.len == 0 || digits.bytes().any(!it.is_digit()) { return false }
	maximum := if raw.starts_with('-') { '9223372036854775808' } else { '18446744073709551615' }
	return digits.len < maximum.len || (digits.len == maximum.len && digits <= maximum)
}

fn is_number(raw &string) bool {
	if raw.len == 0 || !((*raw)[0].is_digit() || (*raw)[0] == `-`) || !valid_json(raw) {
		return false
	}
	v := strconv.atof64(raw.clone()) or { return false }
	return !math.is_inf(v, 0) && !math.is_nan(v)
}

// SettingExample is deserialized from an already materialized serde_json::Value:
// duplicate object keys therefore have last-value semantics before decoding.
fn required_fields(raw &string, required &[]string) ![]RawProperty {
	fields := raw_object(raw) or { return err }
	for name in required {
		mut count := 0
		for field in fields { if field.key == *name { count++ } }
		if count == 0 { return error('missing field `${*name}`') }
	}
	return fields.clone()
}
