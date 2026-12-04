module agentmemory

import os
import encoding.utf8
import strings

const max_description_chars = 200
const claude_memory_index_line_cap = u32(200)
const claude_memory_index_warn_lines = u32(180)
const claude_memory_index_byte_cap = u64(25 * 1024)
const claude_memory_index_warn_bytes = u64(22 * 1024)
const instruction_warn_lines = u32(200)
const max_staged_system_bytes = 32 * 1024
const skip_monorepo_dirs = ['node_modules', 'target', 'dist', 'build', 'out', 'vendor', 'coverage',
	'.git', '.openidea', '.idea']

fn is_false(value bool) bool { return !value }

pub fn default_memory_policy() MemoryPolicy { return MemoryPolicy{} }

fn ascii_alphanumeric(c rune) bool {
	return (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || (c >= `0` && c <= `9`)
}

// Rust char::is_whitespace follows Unicode White_Space; V trim_space is ASCII-only.
fn white(c rune) bool {
	return c in [rune(9), 10, 11, 12, 13, 32, 0x85, 0xa0, 0x1680, 0x2028, 0x2029, 0x202f, 0x205f,
		0x3000] || (c >= 0x2000 && c <= 0x200a)
}

fn trim_start(text &string) string {
	runes := text.runes()
	mut index := 0
	for index < runes.len && white(runes[index]) { index++ }
	return runes[index..].string()
}

fn trim_end(text &string) string {
	runes := text.runes()
	mut index := runes.len
	for index > 0 && white(runes[index - 1]) { index-- }
	return runes[..index].string()
}

fn trim(text &string) string {
	left := trim_start(text)
	return trim_end(&left)
}

fn rust_lines(text &string) []string {
	if text.len == 0 { return [] }
	parts := text.split('\n')
	mut out := []string{}
	for index in 0 .. parts.len {
		if index == parts.len - 1 && parts[index].len == 0 { continue }
		line := &parts[index]
		if index < parts.len - 1 && line.ends_with('\r') {
			out << line[..line.len - 1].clone()
		} else {
			out << line.clone()
		}
	}
	return out
}

fn read_utf8(path &string) !string {
	text := os.read_file(path.clone()) or { return err }
	if !utf8.validate_str(text) { return error('stream did not contain valid UTF-8') }
	return text.clone()
}

fn strip_ansi(text &string) string {
	if !text.contains('\x1b') { return text.clone() }
	mut out := strings.new_builder(text.len)
	chars := text.runes()
	mut i := 0
	for i < chars.len {
		c := chars[i]
		i++
		if c != 0x1b {
			out.write_string(c.str())
			continue
		}
		if i < chars.len && chars[i] == `[` {
			i++
			for i < chars.len {
				last := chars[i]
				i++
				if (last >= `a` && last <= `z`) || (last >= `A` && last <= `Z`) || last == `~` {
					break
				}
			}
		} else if i < chars.len {
			i++
		}
	}
	return out.str()
}

pub fn normalize_provider_id(provider &string) string {
	base := if provider.ends_with('-acp') {
		provider[..provider.len - 4].clone()
	} else {
		provider.clone()
	}
	if base == 'hermes' || base.starts_with('hermes-') { return 'hermes' }
	return base.clone()
}

pub fn matches_agent_filter(agents &[]string, provider &string) bool {
	if agents.len == 0 { return true }
	target := normalize_provider_id(provider)
	for raw in agents {
		clean := trim(raw)
		normalized := normalize_provider_id(&clean)
		if clean.to_lower_ascii() == provider.to_lower_ascii() || normalized.to_lower_ascii() == target.to_lower_ascii() {
			return true
		}
	}
	return false
}

fn source_key(source AgentMemorySource) string {
	return match source {
		.workspace { 'workspace' }
		.claude_workspace { 'claudeWorkspace' }
		.claude_user { 'claudeUser' }
		.claude_auto { 'claudeAuto' }
		.github_workspace { 'githubWorkspace' }
		.copilot_user { 'copilotUser' }
		.codex_user { 'codexUser' }
		.codex_auto { 'codexAuto' }
		.cursor_workspace { 'cursorWorkspace' }
		.gemini_workspace { 'geminiWorkspace' }
		.gemini_user { 'geminiUser' }
		.hermes_auto { 'hermesAuto' }
	}
}

pub fn (source AgentMemorySource) is_workspace() bool {
	return source in [.workspace, .claude_workspace, .github_workspace, .cursor_workspace,
		.gemini_workspace]
}

pub fn (source AgentMemorySource) is_auto() bool {
	return source in [.claude_auto, .codex_auto, .hermes_auto]
}

pub fn entry_id(source AgentMemorySource, rel &string) string {
	clean := rel.replace('\\', '/').trim_left('/')
	return '${source_key(source)}::${clean}'
}

fn estimate_tokens(text &string) u32 {
	chars := text.runes().len
	return u32((u64(chars) + 3) / 4)
}

fn count_lines(text &string) u32 { return u32(rust_lines(text).len) }

fn truncate(text &string) string {
	chars := text.runes()
	if chars.len <= max_description_chars { return text.clone() }
	prefix := chars[..max_description_chars].string()
	return '${trim_end(&prefix)}…'
}

fn unquote(value &string) string {
	if value.len >= 2 && (((*value)[0] == `"` && (*value)[value.len - 1] == `"`) || ((*value)[0] == `'` && (*value)[value.len - 1] == `'`)) {
		return value[1..value.len - 1].clone()
	}
	return value.clone()
}

struct Field implements IClone {
mut:
	key   string
	value string
}

struct ListField implements IClone {
mut:
	key    string
	values []string
}

struct Frontmatter implements IClone {
mut:
	fields []Field
	lists  []ListField
	body   int
}

fn parse_frontmatter(text &string) Frontmatter {
	bom_len := if text.starts_with('\ufeff') { 3 } else { 0 }
	stripped := text[bom_len..]
	lines := stripped.split('\n')
	mut out := Frontmatter{ body: bom_len }
	if lines.len == 0 { return out }
	first := trim_end(&lines[0])
	if first != '---' { return out }
	mut offset := bom_len + lines[0].len + if lines.len > 1 { 1 } else { 0 }
	for index in 1 .. lines.len {
		// split_inclusive excludes a synthetic final empty line.
		if index == lines.len - 1 && lines[index].len == 0 { break }
		offset += lines[index].len + if index < lines.len - 1 { 1 } else { 0 }
		line := trim_end(&lines[index])
		if line == '---' {
			out.body = offset
			return out
		}
		last_empty := out.fields.len > 0 && out.fields[out.fields.len - 1].value.len == 0
		unindented_list_item := (line == '-' || line.starts_with('- ') || line.starts_with('-\t')) && last_empty
		if line.starts_with(' ') || line.starts_with('\t') || unindented_list_item {
			clean := trim(&line)
			if clean.starts_with('-') && (clean.len == 1 || clean[1] == ` ` || clean[1] == `\t`) && out.fields.len > 0 {
				item_raw := trim(&clean[1..])
				item := unquote(&item_raw)
				if item.len > 0 {
					key := out.fields[out.fields.len - 1].key.clone()
					mut found := false
					for k in 0 .. out.lists.len {
						if out.lists[k].key == key {
							out.lists[k].values << item.clone()
							found = true
							break
						}
					}
					if !found { out.lists << ListField{ key: key.clone(), values: [item.clone()] } }
				}
				if unindented_list_item { continue }
			}
			if out.fields.len > 0 {
				i := out.fields.len - 1
				out.fields[i].value += if out.fields[i].value.len == 0 {
					clean.clone()
				} else {
					' ${clean}'
				}
			}
			continue
		}
		if colon := line.index(':') {
			value := trim(&line[colon + 1..])
			field_value := if value in ['>', '|', '>-', '|-'] { '' } else { unquote(&value) }
			out.fields << Field{ key: trim(&line[..colon]), value: field_value.clone() }
		}
	}
	return Frontmatter{ body: bom_len }
}

fn (meta &Frontmatter) get(key &string) ?string {
	for i in 0 .. meta.fields.len {
		field := &meta.fields[i]
		if field.key.to_lower_ascii() == key.to_lower_ascii() { return field.value.clone() }
	}
	return none
}

fn (meta &Frontmatter) list(key &string) ?[]string {
	for i in 0 .. meta.lists.len {
		field := &meta.lists[i]
		if field.key.to_lower_ascii() == key.to_lower_ascii() { return field.values.clone() }
	}
	return none
}

fn (meta &Frontmatter) body_text(text &string) string {
	if meta.body < 0 || meta.body > text.len { return '' }
	return text[meta.body..].clone()
}

fn (meta &Frontmatter) description(text &string) string {
	if value := meta.get('description'.to_owned()) {
		stripped := strip_ansi(&value)
		clean := trim(&stripped)
		if clean.len > 0 { return truncate(&clean) }
	}
	body := meta.body_text(text)
	for line in rust_lines(&body) {
		stripped := strip_ansi(&line)
		without_markers := trim(&stripped).trim_left('#-*')
		clean := trim(&without_markers)
		if clean.len > 0 && !clean.starts_with('<!--') { return truncate(&clean) }
	}
	return ''
}

fn parse_globs(meta &Frontmatter) []string {
	for key in ['paths', 'applyTo', 'globs'] {
		if items := meta.list(&key) {
			mut cleaned := []string{}
			for item in items {
				stripped := strip_ansi(&item)
				clean := trim(&stripped)
				if clean.len > 0 { cleaned << clean.clone() }
			}
			if cleaned.len > 0 { return cleaned.clone() }
		}
		if raw := meta.get(&key) {
			stripped := strip_ansi(&raw)
			clean := trim(&stripped)
			inner := if clean.starts_with('[') && clean.ends_with(']') {
				clean[1..clean.len - 1].clone()
			} else {
				clean.clone()
			}
			mut cleaned := []string{}
			for part in inner.split(',') {
				part_trim := trim(&part)
				quoted := unquote(&part_trim)
				item := trim(&quoted)
				if item.len > 0 { cleaned << item.clone() }
			}
			if cleaned.len > 0 { return cleaned.clone() }
		}
	}
	return []
}
