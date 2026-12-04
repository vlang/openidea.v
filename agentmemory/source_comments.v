// Preserved comments from crates/ide-agent/src/memory.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module agentmemory

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Unified Agent Memory hub (#6810): discovers curated instruction files, path-scoped
// @upstream-comment 2
// //! rules, and cross-session learned auto-memories across every coding agent (`claude`,
// @upstream-comment 3
// //! `codex`, `copilot`, `cursor`, `gemini`, `hermes`, `opencode`, and custom ACP agents),
// @upstream-comment 4
// //! deduplicates symlinks and `@AGENTS.md` imports, resolves `[agents.memory]` policies
// @upstream-comment 5
// //! under Workspace Trust without mutating tracked repository files, stages per-session
// @upstream-comment 6
// //! `_meta.openidea.memory` delivery for each driver.
// @upstream-comment 7
// /// Both global and workspace `[agents.memory]` settings plus workspace roots and trust.
// @upstream-comment 8
// /// Per-session memory payload attached to `session/new`, `session/load`, and `session/fork`
// @upstream-comment 9
// /// at `_meta.openidea.memory`.
// @upstream-comment 10
// /// Builds a deterministic entry ID (`"<source>::<rel_key>"` with forward slashes).
// @upstream-comment 11
// /// Resolves Hermes' root directory, honoring an isolated `home` override (such as tests or
// @upstream-comment 12
// /// custom sandboxes) before falling back to `%LOCALAPPDATA%\hermes` on Windows.
// @upstream-comment 13
// /// Discovers all instruction files, path-scoped rules, and local auto-memory notes across
// @upstream-comment 14
// /// `workspaces` (including 2-level nested monorepo packages) and `home`.
// @upstream-comment 15
// /// Symlinked copies and thin `@AGENTS.md` wrapper files collapse onto the canonical entry,
// @upstream-comment 16
// /// recording secondary locations in [`AgentMemoryEntry::also_in`].
// @upstream-comment 17
// // Collapse a thin `CLAUDE.md` wrapper whose sole body is `@AGENTS.md` onto the sibling `AGENTS.md`.
// @upstream-comment 18
// // 1. Portable Workspace instructions
// @upstream-comment 19
// // 2. Claude Code workspace instructions & rules
// @upstream-comment 20
// // 3. GitHub Copilot repository instructions
// @upstream-comment 21
// // 4. Cursor rules
// @upstream-comment 22
// // 5. Gemini CLI workspace instruction
// @upstream-comment 23
// // Claude User (`~/.claude/CLAUDE.md`, `~/.claude/rules/**`)
// @upstream-comment 24
// // Claude Auto Memory (`~/.claude/projects/<escaped>/memory/**` or user `autoMemoryDirectory`)
// @upstream-comment 25
// // Copilot User (`~/.copilot/copilot-instructions.md`, `~/.copilot/instructions/**/*.instructions.md`)
// @upstream-comment 26
// // Codex User (`~/.codex/AGENTS.md`, `AGENTS.override.md`) & Auto (`~/.codex/memories*`)
// @upstream-comment 27
// // Gemini User (`~/.gemini/GEMINI.md`)
// @upstream-comment 28
// // Hermes profiles (`<hermes_root>/memories/{MEMORY.md,USER.md}` and `<hermes_root>/profiles/*/memories/*`)
// @upstream-comment 29
// /// Resolves the full [`AgentMemoryCatalog`] (entries + per-provider auto-memory statuses)
// @upstream-comment 30
// /// against `policy` and optional per-session `session_overrides`.
// @upstream-comment 31
// /// Resolves every discovered memory entry's effective [`AgentMemoryMode`] with precedence:
// @upstream-comment 32
// /// `Workspace Trust > Session Override > Workspace Settings > User Settings > Default (Auto)`.
// @upstream-comment 33
// /// Resolves the effective [`AutoMemoryMode`] for one `provider` (`claude`, `codex`, `copilot`, `hermes`, etc.).
// @upstream-comment 34
// /// Directory under `<store_dir>/session-memory/<task_id>` holding per-session staged rules.
// @upstream-comment 35
// /// Removes a deleted task's staged memory folder, if any.
// @upstream-comment 36
// /// Computes the per-session [`Delivery`] payload (`_meta.openidea.memory`) for `provider`,
// @upstream-comment 37
// /// staging non-native rules into `farm` where needed (e.g. Claude `.claude/rules/`).
// @upstream-comment 38
// // Claude Code has one boolean (`autoMemoryEnabled`): ReadOnly and Off both stop background writes;
// @upstream-comment 39
// // existing `MEMORY.md` entries that remain `Auto`/`Always` can still be staged as read-only rules.
// @upstream-comment 40
// // Stage `Always` rules from other agents, or a `ReadOnly` `ClaudeAuto` `MEMORY.md`,
// @upstream-comment 41
// // into `<farm>/.claude/rules/`.
// @upstream-comment 42
// // Path-scoped rules only enter un-scoped system prompts when explicitly set to `Always`.
// @upstream-comment 43
// // ─── File Operations: Create, Promote, Delete & Reset ───────────────────────────────
// @upstream-comment 44
// /// Creates a new instruction or rule file on disk and returns its path.
// @upstream-comment 45
// /// Promotes a learned auto-memory note into `<workspace>/AGENTS.md`, optionally removing the
// @upstream-comment 46
// /// source note afterwards.
// @upstream-comment 47
// /// Deletes a writable memory entry (learned auto-memory notes).
// @upstream-comment 48
// /// Clears local auto-memory files for `provider` (`claude`, `codex`, or `hermes`).
// @upstream-comment 49
// // ─── Internal Helpers: Parsing, Validation & Discovery ───────────────────────────────
// @upstream-comment 50
// // Custom `autoMemoryDirectory` in `~/.claude/settings.json`
// @upstream-comment 51
// /// Detects when a `CLAUDE.md` file contains only a single `@AGENTS.md` (or `@./AGENTS.md`)
// @upstream-comment 52
// /// import and no additional instructions, returning the canonical target path so the two
// @upstream-comment 53
// /// collapse into one unified row.
// @upstream-comment 54
// /// Checks `@path` imports outside Markdown fenced code blocks and inline code spans,
// @upstream-comment 55
// /// returning relative targets with a `.md` / `.mdc` / `.txt` / `.json` extension (or explicit `./` / `../`)
// @upstream-comment 56
// /// that do not exist on disk.
// @upstream-comment 57
// // Thin `@AGENTS.md` wrapper in `CLAUDE.md` collapses onto `AGENTS.md`.
// @upstream-comment 58
// // Claude auto-memory + near-cap `MEMORY.md`
// @upstream-comment 59
// // Codex auto-memory + Hermes profile memory + Gemini user instructions
// @upstream-comment 60
// // `CLAUDE.md` collapsed onto `AGENTS.md`
// @upstream-comment 61
// // Glob normalization across Claude (`paths`), Copilot (`applyTo`), and Cursor (`globs`)
// @upstream-comment 62
// // Monorepo subpackage discovered
// @upstream-comment 63
// // Claude `MEMORY.md` cap warning & feedback category
// @upstream-comment 64
// // ANSI stripped on the user's Gemini instructions
// @upstream-comment 65
// // Codex & Hermes discovered
// @upstream-comment 66
// // Untrusted workspace tries to turn user memory `Always` on (ignored!) and another `Off` (honored).
// @upstream-comment 67
// // Workspace entry locked `Off` by Trust
// @upstream-comment 68
// // Untrusted workspace could NOT escalate `claudeUser::CLAUDE.md` or `autoMemory`
// @upstream-comment 69
// // Session override wins in a trusted workspace
// @upstream-comment 70
// // `Always` delivers another agent's files to every agent, path scope dropped.
// @upstream-comment 71
// // 1. Claude delivery
// @upstream-comment 72
// // 2. Codex delivery
// @upstream-comment 73
// // 3. Copilot delivery
// @upstream-comment 74
// // Copilot reads `.github/instructions` natively: not repeated in the system message.
// @upstream-comment 75
// // 4. Hermes delivery updates config.yaml
// @upstream-comment 76
// // Reject path traversal in a new rule's name
// @upstream-comment 77
// // Simulate Claude auto-memory note and promote it into `AGENTS.md` with source cleanup
// @upstream-comment 78
// // Curated `AGENTS.md` refuses `delete_memory`
// @upstream-comment 79
// // Provider reset clears Codex memories
// END UPSTREAM COMMENT AUDIT
