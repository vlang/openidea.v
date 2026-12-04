module agentmemory

import os

struct Workspace {
	path   string
	prefix ?string
}

struct Collector {
mut:
	entries    []AgentMemoryEntry
	path_index map[string]int
}

fn (mut collected Collector) push(entry AgentMemoryEntry) {
	mut value := entry.clone()
	canon := canonical(&value.path)
	value.path = canon.clone()
	if index := collected.path_index[canon] {
		if collected.entries[index].source != value.source && value.source !in collected.entries[index].also_in {
			collected.entries[index].also_in << value.source
		}
		return
	}
	if value.source == .claude_workspace {
		if imported := sole_import_target(&canon) {
			if index := collected.path_index[imported] {
				if value.source !in collected.entries[index].also_in {
					collected.entries[index].also_in << value.source
				}
				return
			}
		}
	}
	collected.path_index[canon.clone()] = collected.entries.len
	collected.entries << value.clone()
}

fn qualify(prefix ?&string, rel &string) string {
	if value := prefix { return '${*value}/${*rel}' }
	return rel.clone()
}

fn (mut collected Collector) add_file(root &string, rel &string, prefix ?&string, source AgentMemorySource, kind ?AgentMemoryKind, writable bool, boundary ?&string) {
	path := os.join_path(root.clone(), rel.clone())
	if !os.is_file(path) { return }
	qualified := qualify(prefix, rel)
	if entry := parse_entry(&path, &qualified, source, kind, writable, boundary) {
		collected.push(entry)
	}
}

fn (mut collected Collector) add_tree(root &string, directory &string, suffix &string, depth int, prefix ?&string, source AgentMemorySource, kind ?AgentMemoryKind, writable bool, boundary ?&string) {
	path := os.join_path(root.clone(), directory.clone())
	for file in files_matching_suffix(&path, suffix, depth) {
		rel := rel_from(root, &file)
		qualified := qualify(prefix, &rel)
		if source == .cursor_workspace {
			if entry := parse_cursor_mdc(&file, &qualified) { collected.push(entry) }
		} else if entry := parse_entry(&file, &qualified, source, kind, writable, boundary) {
			collected.push(entry)
		}
	}
}

pub fn discover_memories(workspaces &[]string, home ?&string) []AgentMemoryEntry {
	mut collected := Collector{}
	mut seen := map[string]bool{}
	mut all := []Workspace{}
	mut bases := []string{}
	for workspace in workspaces {
		canon := canonical(workspace)
		if canon !in seen {
			seen[canon.clone()] = true
			all << Workspace{ path: workspace.clone() }
			bases << workspace.clone()
		}
	}
	multi_ws := all.len > 1
	for workspace in bases {
		for sub in monorepo_subdirs(&workspace, 2) {
			canon := canonical(&sub)
			if canon !in seen {
				seen[canon.clone()] = true
				prefix := rel_from(&workspace, &sub)
				all << Workspace{ path: sub.clone(), prefix: if prefix.len == 0 {
					none
				} else {
					?string(prefix.clone())
				} }
			}
		}
	}
	for workspace in all {
		ws := &workspace.path
		mut prefix := ?string(none)
		if saved := workspace.prefix {
			prefix = saved.clone()
		} else if multi_ws {
			prefix = file_name(ws)
		}
		prefix_text := prefix or { '' }
		prefix_ref := if prefix_text.len > 0 { ?&string(&prefix_text) } else { ?&string(none) }
		for file in ['AGENTS.md', 'AGENTS.override.md'] {
			collected.add_file(ws, &file, prefix_ref, .workspace, AgentMemoryKind.instruction, false, ws)
		}
		for file in ['CLAUDE.md', '.claude/CLAUDE.md', 'CLAUDE.local.md'] {
			collected.add_file(ws, &file, prefix_ref, .claude_workspace, AgentMemoryKind.instruction, false, ws)
		}
		collected.add_tree(ws, '.claude/rules'.to_owned(), '.md'.to_owned(), 4, prefix_ref, .claude_workspace, none, false, ws)
		collected.add_file(ws, '.github/copilot-instructions.md'.to_owned(), prefix_ref, .github_workspace, AgentMemoryKind.instruction, false, ws)
		collected.add_tree(ws, '.github/instructions'.to_owned(), '.instructions.md'.to_owned(), 4, prefix_ref, .github_workspace, AgentMemoryKind.rule, false, ws)
		collected.add_tree(ws, '.cursor/rules'.to_owned(), '.mdc'.to_owned(), 4, prefix_ref, .cursor_workspace, none, false, none)
		collected.add_file(ws, '.cursorrules'.to_owned(), prefix_ref, .cursor_workspace, AgentMemoryKind.instruction, false, ws)
		collected.add_file(ws, 'GEMINI.md'.to_owned(), prefix_ref, .gemini_workspace, AgentMemoryKind.instruction, false, ws)
	}
	if base := home {
		claude := os.join_path(base.clone(), '.claude')
		collected.add_file(&claude, 'CLAUDE.md'.to_owned(), none, .claude_user, AgentMemoryKind.instruction, false, &claude)
		collected.add_tree(&claude, 'rules'.to_owned(), '.md'.to_owned(), 4, none, .claude_user, none, false, &claude)
		for memory_dir in claude_auto_memory_dirs(&claude, base, &bases) {
			for path in markdown_files(&memory_dir, 2) {
				rel := rel_from(&memory_dir, &path)
				if entry := parse_claude_auto_note(&path, &rel) { collected.push(entry) }
			}
		}
		copilot := os.join_path(base.clone(), '.copilot')
		collected.add_file(&copilot, 'copilot-instructions.md'.to_owned(), none, .copilot_user, AgentMemoryKind.instruction, false, &copilot)
		collected.add_tree(&copilot, 'instructions'.to_owned(), '.instructions.md'.to_owned(), 4, none, .copilot_user, AgentMemoryKind.rule, false, &copilot)
		codex := os.join_path(base.clone(), '.codex')
		for file in ['AGENTS.md', 'AGENTS.override.md'] {
			collected.add_file(&codex, &file, none, .codex_user, AgentMemoryKind.instruction, false, &codex)
		}
		if memory_dir := active_codex_memory_dir(&codex) {
			for file in ['MEMORY.md', 'memory_summary.md'] {
				collected.add_file(&memory_dir, &file, none, .codex_auto, AgentMemoryKind.auto_note, true, none)
			}
			collected.add_tree(&memory_dir, 'rollout_summaries'.to_owned(), '.md'.to_owned(), 1, none, .codex_auto, AgentMemoryKind.auto_note, true, none)
		}
		gemini := os.join_path(base.clone(), '.gemini')
		collected.add_file(&gemini, 'GEMINI.md'.to_owned(), none, .gemini_user, AgentMemoryKind.instruction, false, none)
		if root := hermes_root(base) {
			for profile in hermes_profiles(&root) {
				profile_home := if profile == 'default' {
					root.clone()
				} else {
					os.join_path(root, 'profiles', profile)
				}
				for fname in ['MEMORY.md', 'USER.md'] {
					path := os.join_path(profile_home, 'memories', fname)
					if !os.is_file(path) { continue }
					rel := if profile == 'default' { fname.clone() } else { '${profile}/${fname}' }
					if entry := parse_entry(&path, &rel, .hermes_auto, AgentMemoryKind.auto_note, true, none) {
						mut categorized := entry.clone()
						categorized.category = if fname == 'MEMORY.md' {
							'memory'
						} else {
							'profile'
						}
						collected.push(categorized)
					}
				}
			}
		}
	}
	return collected.entries.clone()
}
