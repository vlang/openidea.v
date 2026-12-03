module toolsmanager

import json2
import encoding.utf8

fn manifest_to_json(manifest &Manifest) string {
	version := if manifest.version != none {
		json2.encode(manifest.version.clone())
	} else {
		'null'.to_owned()
	}
	source := if manifest.source != none {
		json2.encode(manifest.source.clone())
	} else {
		'null'.to_owned()
	}
	return '{"version":' + version + ',"source":' + source + '}'
}

fn read_manifest(text &string) ?Manifest {
	if !utf8.validate_str(*text) || manifest_duplicate_field(text) { return none }
	if !text.trim_space().starts_with('{') { return none }
	fields := json2.decode[map[string]json2.Any](text.clone()) or { return none }
	mut version := ?string(none)
	mut source := ?string(none)
	if value := fields['version'] {
		if value is string {
			version = value.clone()
		} else if value !is json2.Null {
			return none
		}
	}
	if value := fields['source'] {
		if value is string {
			source = value.clone()
		} else if value !is json2.Null {
			return none
		}
	}
	return Manifest{ version: version, source: source }
}

// Serde rejects duplicate declared fields, including escaped spellings, while
// unknown fields remain ignorable. The normal decoder validates JSON syntax;
// this lexical pass retains the top-level key occurrence information it drops.
fn manifest_duplicate_field(input &string) bool {
	text := input.clone()
	mut seen := map[string]bool{}
	mut depth := 0
	mut index := 0
	for index < text.len {
		match text[index] {
			`{`, `[` {
				depth++
				index++
			}
			`}`, `]` {
				depth--
				index++
			}
			`"` {
				start := index
				index++
				for index < text.len {
					if text[index] == `\\` {
						index += 2
						continue
					}
					if text[index] == `"` {
						index++
						break
					}
					index++
				}
				if index > text.len { return false }
				mut next := index
				for next < text.len && text[next] in [` `, `\t`, `\r`, `\n`] { next++ }
				if depth == 1 && next < text.len && text[next] == `:` {
					key := json2.decode[string](text[start..index].clone()) or { return false }
					if key in ['version', 'source'] {
						if key in seen { return true }
						seen[key.clone()] = true
					}
				}
			}
			else { index++ }
		}
	}
	return false
}
