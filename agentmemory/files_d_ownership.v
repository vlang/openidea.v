module agentmemory

import os
import encoding.utf8
import jsonc
import x.json2

fn file_name(path &string) ?string {
	parts := components(path)
	if parts.len == 0 { return none }
	name := &parts[parts.len - 1]
	if *name in ['.', '..', '/', ''] || !utf8.validate_str(name.clone()) { return none }
	$if windows {
		normalized := path.replace('\\', '/')
		if parts.len == 1 && name.ends_with(':') { return none }
		if normalized.starts_with('//') && !normalized.starts_with('//?/') && parts.len <= 3 {
			return none
		}
		if normalized.starts_with('//?/UNC/') && parts.len <= 5 { return none }
		if normalized.starts_with('//?/') && parts.len <= 3 { return none }
	}
	return name.clone()
}

fn canonical(path &string) string {
	return canonical_result(path) or { path.clone() }
}

fn components(path &string) []string {
	mut spelling := path.clone()
	$if windows {
		spelling = spelling.replace('\\', '/')
	}
	mut out := []string{}
	if spelling.starts_with('/') { out << '/' }
	for index, part in spelling.split('/') {
		if part.len == 0 { continue }
		if part == '.' {
			if index == 0 && !spelling.starts_with('/') { out << '.' }
			continue
		}
		out << part.clone()
	}
	return out
}

fn rel_from(base &string, path &string) string {
	base_parts := components(base)
	path_parts := components(path)
	if base_parts.len > path_parts.len { return path.replace('\\', '/') }
	for index in 0 .. base_parts.len {
		if base_parts[index] != path_parts[index] { return path.replace('\\', '/') }
	}
	return path_parts[base_parts.len..].join('/')
}

fn sorted_entries(dir &string) []string {
	names := os.ls(dir.clone()) or { return [] }
	mut out := []string{}
	for name in names {
		if !name.starts_with('.') && utf8.validate_str(name) {
			out << os.join_path(dir.clone(), name.clone())
		}
	}
	out.sort()
	return out
}

fn files_matching_suffix(root &string, suffix &string, max_depth int) []string {
	if max_depth <= 0 || !os.is_dir(root.clone()) { return [] }
	mut out := []string{}
	for path in sorted_entries(root) {
		if os.is_dir(path.clone()) {
			if max_depth > 1 { out << files_matching_suffix(&path, suffix, max_depth - 1) }
		} else if name := file_name(&path) {
			if name.ends_with(*suffix) { out << path.clone() }
		}
	}
	return out
}

fn markdown_files(root &string, max_depth int) []string {
	return files_matching_suffix(root, '.md'.to_owned(), max_depth)
}

fn monorepo_subdirs(root &string, max_depth int) []string {
	if max_depth <= 0 { return [] }
	mut out := []string{}
	for path in sorted_entries(root) {
		name := file_name(&path) or { continue }
		if name in skip_monorepo_dirs { continue }
		if !os.is_dir(path.clone()) || os.is_link(path.clone()) { continue }
		has_memory := os.is_file(os.join_path(path, 'AGENTS.md')) || os.is_file(os.join_path(path, 'CLAUDE.md')) || os.is_file(os.join_path(path, 'GEMINI.md')) || os.is_dir(os.join_path(path, '.claude/rules')) || os.is_dir(os.join_path(path, '.cursor/rules'))
		if has_memory { out << path.clone() }
		if max_depth > 1 { out << monorepo_subdirs(&path, max_depth - 1) }
	}
	return out
}

fn outside_inline_code_tokens(line &string) []string {
	mut out := []string{}
	for index, part in line.split('`') {
		if index % 2 != 0 { continue }
		mut word := []rune{}
		for ch in part.runes() {
			if white(ch) {
				if word.len > 0 {
					out << word.clone().string()
					word.clear()
				}
			} else {
				word << ch
			}
		}
		if word.len > 0 { out << word.clone().string() }
	}
	return out
}

fn broken_imports(file_path &string, body &string, _boundary &string) []string {
	base_dir := os.dir(file_path.clone())
	mut missing := []string{}
	mut seen := map[string]bool{}
	mut in_fence := false
	for line in rust_lines(body) {
		clean := trim_start(&line)
		if clean.starts_with('```') || clean.starts_with('~~~') {
			in_fence = !in_fence
			continue
		}
		if in_fence { continue }
		for token in outside_inline_code_tokens(&line) {
			if !token.starts_with('@') { continue }
			candidate := token[1..].trim_right(',.;)]')
			if candidate.len == 0 || candidate.contains('://') || candidate.starts_with('~') {
				continue
			}
			if !(candidate.starts_with('./') || candidate.starts_with('../') || candidate.ends_with('.md') || candidate.ends_with('.mdc') || candidate.ends_with('.txt')) {
				continue
			}
			resolved := if os.is_abs_path(candidate) {
				candidate.clone()
			} else {
				os.join_path(base_dir, candidate)
			}
			if !os.exists(resolved) && candidate !in seen {
				seen[candidate.clone()] = true
				missing << candidate.clone()
			}
		}
	}
	return missing
}

fn sole_import_target(path &string) ?string {
	text := read_utf8(path) or { return none }
	clean := trim(&text)
	if rust_lines(&clean).len != 1 || !clean.starts_with('@') { return none }
	rel := trim(&clean[1..])
	if rel.len == 0 { return none }
	for ch in rel.runes() { if white(ch) { return none } }
	target := if os.is_abs_path(rel) {
		rel.clone()
	} else {
		os.join_path(os.dir(path.clone()), rel)
	}
	if !os.exists(target) { return none }
	return canonical_result(&target) or { return none }
}

fn parse_entry(path &string, rel &string, source AgentMemorySource, forced_kind ?AgentMemoryKind, writable bool, import_boundary ?&string) ?AgentMemoryEntry {
	text := read_utf8(path) or { return none }
	meta := os.stat(path.clone()) or { return none }
	fm := parse_frontmatter(&text)
	paths := parse_globs(&fm)
	kind := forced_kind or { if paths.len == 0 {
		AgentMemoryKind.instruction
	} else {
		AgentMemoryKind.rule
	} }
	mut title := rel.clone()
	if raw := fm.get('name'.to_owned()) {
		stripped := strip_ansi(&raw)
		clean := trim(&stripped)
		if clean.len > 0 { title = clean.clone() }
	}
	mut category := ?string(none)
	category_raw := fm.get('type'.to_owned()) or { fm.get('category'.to_owned()) or { '' } }
	category_stripped := strip_ansi(&category_raw)
	category_clean := trim(&category_stripped)
	if category_clean.len > 0 { category = category_clean.clone() }
	line_count := count_lines(&text)
	mut warnings := []string{}
	if kind == .instruction && line_count > instruction_warn_lines {
		warnings << '${line_count} lines (over ${instruction_warn_lines}-line recommendation; consider moving procedures into path-scoped rules or skills)'
	}
	if boundary := import_boundary {
		if source in [.workspace, .claude_workspace, .claude_user, .github_workspace, .copilot_user] {
			body := fm.body_text(&text)
			for broken in broken_imports(path, &body, boundary) {
				warnings << 'Unresolved `@${broken}` import'
			}
		}
	}
	return AgentMemoryEntry{
		id:            entry_id(source, rel)
		title:         title.clone()
		description:   fm.description(&text)
		kind:          kind
		source:        source
		path:          path.clone()
		paths:         paths.clone()
		category:      category
		approx_tokens: estimate_tokens(&text)
		line_count:    line_count
		byte_len:      meta.size
		modified_ms:   modified_millis(path)
		writable:      writable
		valid:         true
		warnings:      warnings.clone()
	}
}

fn parse_claude_auto_note(path &string, rel &string) ?AgentMemoryEntry {
	mut entry := parse_entry(path, rel, .claude_auto, AgentMemoryKind.auto_note, true, none) or { return none }
	if (file_name(path) or { '' }) == 'MEMORY.md' {
		if entry.line_count > claude_memory_index_line_cap || entry.byte_len > claude_memory_index_byte_cap {
			entry.valid = false
			entry.warnings << "`MEMORY.md` exceeds Claude Code's startup limit (${entry.line_count} lines / ${entry.byte_len} bytes; cap is ${claude_memory_index_line_cap} lines or 25 KB)"
		} else if entry.line_count >= claude_memory_index_warn_lines || entry.byte_len >= claude_memory_index_warn_bytes {
			entry.warnings << "`MEMORY.md` is near Claude Code's 200-line / 25 KB startup truncation cap (${entry.line_count} lines)"
		}
	}
	return entry.clone()
}

fn parse_cursor_mdc(path &string, rel &string) ?AgentMemoryEntry {
	text := read_utf8(path) or { return none }
	meta := os.stat(path.clone()) or { return none }
	fm := parse_frontmatter(&text)
	always := (fm.get('alwaysApply'.to_owned()) or { '' }).to_lower_ascii() == 'true'
	paths := if always { []string{} } else { parse_globs(&fm) }
	mut title := rel.clone()
	if raw := fm.get('name'.to_owned()) {
		stripped := strip_ansi(&raw)
		clean := trim(&stripped)
		if clean.len > 0 { title = clean.clone() }
	}
	description := fm.get('description'.to_owned()) or { '' }
	mut warnings := []string{}
	if !always && paths.len == 0 && trim(&description).len == 0 {
		warnings << 'Manual Cursor rule (`alwaysApply: false` with no `globs` or `description`): only loads when `@`-mentioned'
	}
	return AgentMemoryEntry{
		id:            entry_id(.cursor_workspace, rel)
		title:         title.clone()
		description:   fm.description(&text)
		kind:          if always { .instruction } else { .rule }
		source:        .cursor_workspace
		path:          path.clone()
		paths:         paths.clone()
		approx_tokens: estimate_tokens(&text)
		line_count:    count_lines(&text)
		byte_len:      meta.size
		modified_ms:   modified_millis(path)
		writable:      false
		valid:         true
		warnings:      warnings.clone()
	}
}

fn claude_escape(path &string) string {
	mut out := []rune{}
	for ch in path.runes() { out << if ascii_alphanumeric(ch) { ch } else { rune(`-`) } }
	return out.string()
}

fn push_existing_dir(mut out []string, mut seen map[string]bool, path string) {
	if !os.is_dir(path) { return }
	canon := canonical(&path)
	if canon !in seen {
		seen[canon.clone()] = true
		out << path.clone()
	}
}

fn claude_auto_memory_dirs(claude_home &string, home &string, workspaces &[]string) []string {
	mut dirs := []string{}
	mut seen := map[string]bool{}
	settings_path := os.join_path(claude_home.clone(), 'settings.json')
	if text := read_utf8(&settings_path) {
		stripped := jsonc.strip(&text)
		if value := json2.decode[json2.Any](stripped) {
			if value is map[string]json2.Any {
				if raw := value['autoMemoryDirectory'] {
					if raw is string {
						clean := trim(&raw)
						if clean.len > 0 {
							resolved := if clean.starts_with('~/') {
								os.join_path(home.clone(), clean[2..])
							} else {
								clean.clone()
							}
							if os.is_abs_path(resolved) {
								push_existing_dir(mut dirs, mut seen, resolved.clone())
							}
						}
					}
				}
			}
		}
	}
	projects := os.join_path(claude_home.clone(), 'projects')
	for ws in workspaces {
		canon := canonical(ws)
		for candidate in [ws.clone(), canon.clone()] {
			key := claude_escape(&candidate)
			push_existing_dir(mut dirs, mut seen, os.join_path(projects, key, 'memory'))
		}
	}
	return dirs.clone()
}

fn active_codex_memory_dir(codex_home &string) ?string {
	v2 := os.join_path(codex_home.clone(), 'memories_v2')
	if os.is_dir(v2) { return v2.clone() }
	v1 := os.join_path(codex_home.clone(), 'memories')
	if os.is_dir(v1) { return v1.clone() }
	return none
}

fn hermes_root(home ?&string) ?string {
	if base := home {
		dot := os.join_path(base.clone(), '.hermes')
		if os.exists(dot) { return dot.clone() }
		$if windows {
			if (os.getenv_opt('USERPROFILE') or { '' }) != *base { return dot.clone() }
		}
	}
	$if windows {
		if local := os.getenv_opt('LOCALAPPDATA') { return os.join_path(local, 'hermes') }
	}
	if base := home { return os.join_path(base.clone(), '.hermes') }
	return none
}

fn hermes_profiles(root &string) []string {
	if !os.is_dir(root.clone()) { return [] }
	profiles := os.join_path(root.clone(), 'profiles')
	mut names := []string{}
	for name in os.ls(profiles) or { []string{} } {
		if name == 'default' || !utf8.validate_str(name) { continue }
		for identity in ['config.yaml', '.env', 'SOUL.md', 'profile.yaml', 'auth.json', 'state.db'] {
			if os.exists(os.join_path(profiles, name, identity)) {
				names << name.clone()
				break
			}
		}
	}
	names.sort()
	mut out := ['default']
	out << names
	return out
}

fn profile_slug(name &string) string {
	mut out := []rune{}
	for ch in name.to_lower_ascii().runes() {
		if ascii_alphanumeric(ch) {
			out << ch
		} else if out.len > 0 && out[out.len - 1] != `-` {
			out << rune(`-`)
		}
	}
	return out.string().trim_right('-')
}

fn hermes_profile_home(root &string, provider &string) ?string {
	if *provider in ['hermes', 'hermes-default'] { return root.clone() }
	if !provider.starts_with('hermes-') { return none }
	slug := provider['hermes-'.len..]
	for profile in hermes_profiles(root) {
		if profile_slug(&profile) == slug { return os.join_path(root.clone(), 'profiles', profile) }
	}
	return none
}
