module agentmemory

import x.json2

const delivery_field_names = ['autoMemory', 'claudeAutoMemory', 'claudeMdExcludes',
	'claudeInstructionFiles', 'claudeAddDir', 'claudeAdditionalDirsClaudeMd', 'codexUseMemories',
	'codexGenerateMemories', 'codexDeveloperInstructions', 'copilotExcludeStoreMemory',
	'copilotEnableMemory', 'copilotDisableCustomInstructions', 'copilotSystemMessage']

// Serde rejects a repeated declared struct field before a map could discard the
// earlier value. Unknown fields (including their nested objects) remain ignored.
// Full JSON syntax and value types are checked by delivery_from_json's decoder.
fn validate_delivery_keys(text &string) ! {
	mut start := 0
	for start < text.len && (*text)[start] in [` `, `\t`, `\r`, `\n`] {
		start++
	}
	if start == text.len || (*text)[start] != `{` {
		return
	}
	mut index := start
	mut depth := 0
	mut expecting_key := false
	mut seen := map[string]bool{}
	for index < text.len {
		c := (*text)[index]
		if c == `"` {
			end := delivery_string_end(text, index) or { return err }
			if depth == 1 && expecting_key {
				raw := (*text)[index..end]
				key := json2.decode[string](raw) or { return err }
				if key in delivery_field_names {
					if key in seen {
						return error('duplicate field `${key}`')
					}
					seen[key.clone()] = true
				}
				expecting_key = false
			}
			index = end
			continue
		}
		if c == `{` || c == `[` {
			depth++
			if depth == 1 {
				expecting_key = true
			}
		} else if c == `}` || c == `]` {
			depth--
			if depth <= 0 {
				return
			}
		} else if c == `,` && depth == 1 {
			expecting_key = true
		}
		index++
	}
}

fn delivery_string_end(text &string, start int) !int {
	mut index := start + 1
	for index < text.len {
		if (*text)[index] == `"` {
			return index + 1
		}
		if (*text)[index] == `\\` {
			index += 2
		} else {
			index++
		}
	}
	return error('unterminated JSON string')
}
