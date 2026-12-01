module agentmanager

import term

const max_skill_menu_description = 200
const max_skill_description = 1024

struct SkillField implements IClone {
mut:
	key   string
	value string
	items []string
}

struct SkillFrontmatter {
	fields []SkillField
	body   int
}

fn parse_skill_frontmatter(text &string) SkillFrontmatter {
	start := if text.starts_with('\ufeff') { 3 } else { 0 }
	rows := text[start..].split('\n')
	if rows.len == 0 || rows[0].trim_right(' \t\r') != '---' {
		return SkillFrontmatter{}
	}
	mut offset := start + rows[0].len + 1
	mut fields := []SkillField{}
	for i in 1 .. rows.len {
		raw := rows[i].clone()
		offset += raw.len + 1
		line := raw.trim_right(' \t\r')
		if line == '---' {
			return SkillFrontmatter{ fields: fields, body: if offset <= text.len {
				offset
			} else {
				text.len
			} }
		}
		list_item := line == '-' || line.starts_with('- ') || line.starts_with('-\t')
		at := fields.len - 1
		unindented := list_item && at >= 0 && fields[at].value == ''
		if line.starts_with(' ') || line.starts_with('\t') || unindented {
			if at >= 0 {
				append_skill_frontmatter_line(mut fields[at], &line, unindented)
			}
		} else if colon := line.index(':') {
			key := line[..colon].trim_space()
			raw_value := line[colon + 1..].trim_space()
			value := if raw_value in ['>', '|', '>-', '|-'] {
				''
			} else {
				unquote_skill_text(&raw_value)
			}
			fields << SkillField{ key: key, value: value }
		}
	}
	return SkillFrontmatter{}
}

fn append_skill_frontmatter_line(mut field SkillField, line &string, unindented bool) {
	trimmed := line.trim_space()
	if trimmed == '-' || trimmed.starts_with('- ') || trimmed.starts_with('-\t') {
		raw_item := trimmed[1..].trim_space()
		item := unquote_skill_text(&raw_item)
		if item != '' {
			field.items << item
		}
		if unindented {
			return
		}
	}
	field.value = if field.value == '' { trimmed.clone() } else { field.value + ' ' + trimmed }
}

fn (meta &SkillFrontmatter) get(key string) ?string {
	for field in meta.fields {
		if field.key.to_lower_ascii() == key.to_lower_ascii() {
			return field.value.clone()
		}
	}
	return none
}

fn (meta &SkillFrontmatter) list(key string) []string {
	for field in meta.fields {
		if field.key.to_lower_ascii() == key.to_lower_ascii() && field.items.len > 0 {
			return field.items.clone()
		}
	}
	return []
}

fn (meta &SkillFrontmatter) command(name string, text &string, source AgentCommandSource) AgentCommand {
	mut description := meta.get('description') or { '' }
	if description == '' {
		for raw in text[meta.body..].split_into_lines() {
			line := raw.trim_space().trim_left('#').trim_space()
			if line != '' {
				description = line.clone()
				break
			}
		}
	}
	hint := meta.get('argument-hint') or { '' }
	return AgentCommand{
		name:        name
		source:      source
		description: truncate_skill_text(&description)
		hint:        if hint == '' { ?string(none) } else { ?string(hint.clone()) }
	}
}

fn unquote_skill_text(value &string) string {
	if value.len >= 2 && (*value)[0] in [`"`, `'`] && (*value)[0] == (*value)[value.len - 1] {
		return value[1..value.len - 1]
	}
	return value.clone()
}

fn truncate_skill_text(value &string) string {
	chars := value.runes()
	if chars.len <= max_skill_menu_description {
		return value.clone()
	}
	prefix := chars[..max_skill_menu_description].string()
	return prefix.trim_right(' \t\r\n') + '…'
}

fn valid_skill_name(name &string) bool {
	if name.len == 0 || name.len > 64 {
		return false
	}
	for ch in name.bytes() {
		if !(ch >= `a` && ch <= `z`) && !(ch >= `0` && ch <= `9`) && ch != `-` {
			return false
		}
	}
	return true
}

fn skill_text(value &string) string {
	return term.strip_ansi(value.clone()).trim_space()
}

fn skill_meta_text(meta &SkillFrontmatter, key string) string {
	value := meta.get(key) or { return '' }
	return skill_text(&value)
}

fn skill_meta_is(meta &SkillFrontmatter, key string, expected string) bool {
	value := meta.get(key) or { return false }
	return value.to_lower_ascii() == expected
}

fn parse_skill_file(dir &string, folder &string, text &string, source AgentSkillSource) AgentSkill {
	meta := parse_skill_frontmatter(text)
	label := skill_meta_text(&meta, 'name')
	name := if label == '' { folder.clone() } else { label.clone() }
	mut warnings := []string{}
	if !valid_skill_name(&name) {
		warnings << '`name: ${name}` is not 1-64 lowercase letters, digits or hyphens'
	}
	if name != *folder {
		warnings << '`name: ${name}` does not match the folder `${*folder}`'
	}
	description := skill_meta_text(&meta, 'description')
	if description == '' {
		warnings << 'no `description`: the model never sees when to use it'
	} else if description.runes().len > max_skill_description {
		warnings << '`description` is over ${max_skill_description} characters'
	}
	hint := skill_meta_text(&meta, 'argument-hint')
	return AgentSkill{
		name:                     name
		description:              truncate_skill_text(&description)
		hint:                     if hint == '' { ?string(none) } else { ?string(hint.clone()) }
		path:                     dir.clone()
		source:                   source
		user_invocable:           !skill_meta_is(&meta, 'user-invocable', 'false')
		disable_model_invocation: skill_meta_is(&meta, 'disable-model-invocation', 'true')
		context_fork:             skill_meta_text(&meta, 'context').to_lower_ascii() == 'fork'
		paths:                    parse_skill_paths(&meta)
		valid:                    warnings.len == 0
		warnings:                 warnings
	}
}

fn parse_skill_paths(meta &SkillFrontmatter) []string {
	for key in ['paths', 'globs'] {
		mut cleaned := []string{}
		for item in meta.list(key.clone()) {
			if value := nonempty_skill_path(&item) {
				cleaned << value
			}
		}
		if cleaned.len != 0 {
			return cleaned
		}
		raw := skill_meta_text(meta, key)
		inner := if raw.starts_with('[') && raw.ends_with(']') {
			raw[1..raw.len - 1]
		} else {
			raw.clone()
		}
		for entry in inner.split(',') {
			trimmed := entry.trim_space()
			value := unquote_skill_text(&trimmed).trim_space()
			if value != '' {
				cleaned << value
			}
		}
		if cleaned.len != 0 {
			return cleaned
		}
	}
	return []
}

fn nonempty_skill_path(path &string) ?string {
	clean := skill_text(path)
	if clean == '' {
		return none
	}
	return clean
}
