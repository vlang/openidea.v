module agentmemory

import os

fn validate_slug(raw &string) !string {
	mut clean := trim(raw)
	for suffix in ['.instructions.md', '.mdc', '.md'] {
		for clean.ends_with(suffix) { clean = clean[..clean.len - suffix.len].clone() }
	}
	if clean.len == 0 || clean.len > 80 {
		return error('Memory name must be 1–80 characters (letters, digits, hyphens, or underscores)')
	}
	if clean.contains('..') || clean.contains('/') || clean.contains('\\') {
		return error('Memory name must not contain path separators or `..`')
	}
	for ch in clean.runes() {
		if !ascii_alphanumeric(ch) && ch != `-` && ch != `_` {
			return error('Memory name `${clean}` may only contain ASCII letters, digits, `-`, or `_`')
		}
	}
	return clean.clone()
}

fn sanitize_slug(raw &string) string {
	mut out := []rune{}
	for ch in raw.runes() {
		if ascii_alphanumeric(ch) || ch == `-` || ch == `_` {
			out << if ch >= `A` && ch <= `Z` { ch + 32 } else { ch }
		} else if out.len == 0 || out[out.len - 1] != `-` {
			out << rune(`-`)
		}
	}
	clean := out.string().trim('-')
	return if clean.len == 0 { 'memory' } else { clean.clone() }
}

fn format_markdown_with_frontmatter(description ?&string, paths_key &string, paths &[]string, category ?&string, body &string) string {
	if description == none && paths.len == 0 && category == none { return '${*body}\n' }
	mut out := '---\n'
	if cat := category { out += 'type: "${cat.replace('"', '\\"')}"\n' }
	if desc := description { out += 'description: "${desc.replace('"', '\\"')}"\n' }
	if paths.len > 0 {
		out += '${*paths_key}:\n'
		for path in paths { out += '  - "${path.replace('"', '\\"')}"\n' }
	}
	return out + '---\n\n${*body}\n'
}

fn format_copilot_instruction(description ?&string, globs &[]string, body &string) string {
	mut out := '---\n'
	if desc := description { out += 'description: "${desc.replace('"', '\\"')}"\n' }
	joined := globs.join(', ')
	return out + 'applyTo: "${joined.replace('"', '\\"')}"\n---\n\n${*body}\n'
}

fn format_cursor_mdc(description ?&string, globs &[]string, always_apply bool, body &string) string {
	mut out := '---\n'
	if desc := description { out += 'description: "${desc.replace('"', '\\"')}"\n' }
	if globs.len > 0 { out += 'globs: ${globs.join(', ')}\n' }
	return out + 'alwaysApply: ${always_apply}\n---\n\n${*body}\n'
}

pub fn create_memory(input &CreateAgentMemoryInput, workspace_root ?&string, home ?&string) !string {
	body := trim(&input.content)
	if body.len == 0 { return error('Memory content cannot be empty') }
	mut paths := []string{}
	for raw in input.paths {
		clean := trim(&raw)
		if clean.len > 0 { paths << clean.clone() }
	}
	description_raw := input.description or { '' }
	description := trim(&description_raw)
	desc := if description.len == 0 { ?&string(none) } else { ?&string(&description) }
	mut dest := ''
	mut formatted := ''
	if input.target == .agents_md {
		if input.scope == .workspace {
			root := workspace_root or { return error('Open a project to create workspace instructions') }
			dest = os.join_path(root.clone(), 'AGENTS.md')
		} else {
			root := home or { return error('Home directory is unavailable') }
			dest = os.join_path(root.clone(), '.codex/AGENTS.md')
		}
		if os.is_file(dest) {
			existing := read_utf8(&dest) or { return err }
			formatted = '${trim_end(&existing)}\n\n${body}\n'
		} else {
			formatted = '${body}\n'
		}
	} else {
		slug := validate_slug(&input.name) or { return err }
		mut base := ''
		if input.scope == .workspace {
			root := workspace_root or { return error('Open a project to create workspace memory') }
			base = root.clone()
		} else {
			root := home or { return error('Home directory is unavailable') }
			base = root.clone()
		}
		match input.target {
			.claude_rule {
				dest = os.join_path(base, '.claude/rules', '${slug}.md')
				formatted = format_markdown_with_frontmatter(desc, 'paths'.to_owned(), &paths, none, &body)
			}
			.copilot_instruction {
				dir := if input.scope == .workspace {
					'.github/instructions'
				} else {
					'.copilot/instructions'
				}
				dest = os.join_path(base, dir, '${slug}.instructions.md')
				if paths.len == 0 { paths << '**' }
				formatted = format_copilot_instruction(desc, &paths, &body)
			}
			.cursor_rule {
				if input.scope != .workspace {
					return error('Cursor `.mdc` rules live in a workspace (`.cursor/rules`)')
				}
				dest = os.join_path(base, '.cursor/rules', '${slug}.mdc')
				formatted = format_cursor_mdc(desc, &paths, paths.len == 0 && desc == none, &body)
			}
			.agents_md {}
		}
	}
	os.mkdir_all(os.dir(dest)) or { return err }
	os.write_file(dest, formatted) or { return err }
	return dest.clone()
}

pub fn promote_memory(input &PromoteAgentMemoryInput, entries &[]AgentMemoryEntry, workspace_root &string) !string {
	mut selected := -1
	for index in 0 .. entries.len {
		if entries[index].id == input.source_id {
			selected = index
			break
		}
	}
	if selected < 0 { return error('Memory entry `${input.source_id}` was not found') }
	source := &(*entries)[selected]
	raw := read_utf8(&source.path) or { return err }
	fm := parse_frontmatter(&raw)
	body_raw := fm.body_text(&raw)
	body := trim(&body_raw)
	if body.len == 0 { return error('Source memory note is empty') }
	dest := os.join_path(workspace_root.clone(), 'AGENTS.md')
	heading_raw := input.heading or { '' }
	heading := trim(&heading_raw)
	block := if heading.len == 0 {
		'${body}\n'
	} else if heading.starts_with('#') {
		'${heading}\n\n${body}\n'
	} else {
		'## ${heading}\n\n${body}\n'
	}
	mut next := block.clone()
	if os.is_file(dest) {
		existing := read_utf8(&dest) or { return err }
		if trim(&existing).len > 0 { next = '${trim_end(&existing)}\n\n${block}' }
	}
	os.write_file(dest, next) or { return err }
	if input.remove_source && source.writable { unlink_file(&source.path) or {} }
	return dest.clone()
}

pub fn delete_memory(id &string, entries &[]AgentMemoryEntry) ! {
	mut selected := -1
	for index in 0 .. entries.len {
		if entries[index].id == *id {
			selected = index
			break
		}
	}
	if selected < 0 { return error('Memory entry `${*id}` was not found') }
	entry := &(*entries)[selected]
	if !entry.writable {
		return error('Curated instruction and rule files cannot be deleted here; open the file or set its mode to Off.')
	}
	unlink_file(&entry.path) or { return err }
}

pub fn reset_provider_memory(provider &string, workspaces &[]string, home ?&string) !u32 {
	base := home or { return error('Home directory is unavailable') }
	mut removed := u32(0)
	normal := normalize_provider_id(provider)
	match normal {
		'claude' {
			claude := os.join_path(base.clone(), '.claude')
			for dir in claude_auto_memory_dirs(&claude, base, workspaces) {
				for path in markdown_files(&dir, 2) {
					if unlink_file(&path) or { false } { removed++ }
				}
			}
		}
		'codex' {
			for rel in ['.codex/memories', '.codex/memories_v2'] {
				root := os.join_path(base.clone(), rel)
				if !os.is_dir(root) { continue }
				for path in markdown_files(&root, 2) {
					if unlink_file(&path) or { false } { removed++ }
				}
			}
		}
		'hermes' {
			if root := hermes_root(base) {
				target := hermes_profile_home(&root, provider) or { root.clone() }
				for fname in ['MEMORY.md', 'USER.md'] {
					path := os.join_path(target, 'memories', fname)
					if os.is_file(path) {
						if unlink_file(&path) or { false } { removed++ }
					}
				}
			}
		}
		else { return error('Local auto-memory reset is not supported for `${normal}`') }
	}
	return removed
}
