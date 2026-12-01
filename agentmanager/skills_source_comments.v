// Preserved comments from crates/ide-agent/src/skills.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in agentskills_translation.json.
module agentmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Slash commands and skills on disk. Claude Code's own discovery (`.claude/skills` and
// @upstream-comment 2
// //! `.claude/commands` of the working directory tree and `~/.claude`, and a Hermes profile's
// @upstream-comment 3
// //! `skills`) for completion before (or without) a session, plus the multi-level skills hub
// @upstream-comment 4
// //! of #3897: every CLI's skill folders discovered once, deduplicated by canonical path,
// @upstream-comment 5
// //! resolved against the `[agents.skills.<name>]` policies of the global and workspace
// @upstream-comment 6
// //! settings, and staged into a per-session folder the CLIs each receive their own way.
// @upstream-comment 7
// /// Command directories nest this deep at most (`a/b/c.md` → `a:b:c`).
// @upstream-comment 8
// /// The commands Claude Code finds from `cwd`: nearest directory first, the user's last;
// @upstream-comment 9
// /// the first of a name wins.
// @upstream-comment 10
// /// The skills of a Hermes profile: `<profile>/skills/<skill>` and `<profile>/skills/<category>/<skill>`;
// @upstream-comment 11
// /// the first of a name wins.
// @upstream-comment 12
// /// `first` (the agent's own list) plus the commands of `more` it lacks.
// @upstream-comment 13
// // No closing fence: not frontmatter.
// @upstream-comment 14
// /// `description`, else the body's first line.
// @upstream-comment 15
// // ─── The skills hub (#3897): discovery, policy, delivery ────────────────────────────
// @upstream-comment 16
// /// A skill's `name` must be this and lowercase letters, digits and hyphens only.
// @upstream-comment 17
// /// A `SKILL.md`'s description is at most this many characters.
// @upstream-comment 18
// /// The workspace folders skills are discovered in, by the source they report.
// @upstream-comment 19
// /// The home folders skills are discovered in, by the source they report.
// @upstream-comment 20
// /// Every skill found under `workspace` (a project, scanned even for a worktree task, whose
// @upstream-comment 21
// /// checkout lacks untracked skills) and `home`, in source precedence order, symlinked
// @upstream-comment 22
// /// duplicates collapsed by canonical path: the first of a path wins, and so does the first
// @upstream-comment 23
// /// of a name (the higher source), so a session never sees one skill twice.
// @upstream-comment 24
// /// Every skill found across `workspaces` (a project and any workspace/monorepo member
// @upstream-comment 25
// /// folders) and `home`, in source precedence order, symlinked duplicates collapsed by
// @upstream-comment 26
// /// canonical path while recording secondary sources in [`AgentSkill::also_in`].
// @upstream-comment 27
// /// [`discover_skills_in`] plus the `<dir>` skill folders contributed by enabled OpenIDEA
// @upstream-comment 28
// /// plugins (`[[contributes.skills]]`). Workspace and user skills take precedence on a name
// @upstream-comment 29
// /// clash; a plugin skill is never silently renamed.
// @upstream-comment 30
// // Nested monorepo packages (up to two levels below each workspace root, e.g. `apps/web`).
// @upstream-comment 31
// /// Validates a plugin-contributed `<folder>/SKILL.md` against the hub's folder-name and
// @upstream-comment 32
// /// frontmatter rules (`name` 1–64 `[a-z0-9-]`, matching `folder`, non-empty `description` ≤ 1024 chars).
// @upstream-comment 33
// /// Discovers skill roots inside `~/.copilot/installed-plugins`, supporting both Copilot CLI's
// @upstream-comment 34
// /// 2-level `<marketplace-or-_direct>/<plugin>` layout (and `config.json` `installedPlugins`
// @upstream-comment 35
// /// enablement) and flat 1-level `<plugin>` folders.
// @upstream-comment 36
// // 2-level `<marketplace>/<plugin>` or `_direct/<plugin>`.
// @upstream-comment 37
// /// The skills of one root: `<name>/SKILL.md` folders and `<category>/<name>/SKILL.md`
// @upstream-comment 38
// /// category folders, validated.
// @upstream-comment 39
// // Warn when a user drops `SKILL.md` directly inside a `skills/` root instead of `<name>/SKILL.md`.
// @upstream-comment 40
// // Category folder (`<root>/<category>/<skill>/SKILL.md`): only entered when `<dir>` itself
// @upstream-comment 41
// // has no `SKILL.md`, so a skill's own subdirectories remain resources rather than skills.
// @upstream-comment 42
// /// A skill's mode, as one policy layer of the settings has it.
// @upstream-comment 43
// /// Resolves every skill's mode: a session override, then the workspace's and the user's
// @upstream-comment 44
// /// `[agents.skills.<name>]` policy, then the frontmatter default (`slashOnly` when
// @upstream-comment 45
// /// `disable-model-invocation: true`, else `auto`) — with an untrusted workspace able to
// @upstream-comment 46
// /// turn skills off only: its own skills stay off (whatever the session chose), and its
// @upstream-comment 47
// /// policies hold only when they turn a skill off.
// @upstream-comment 48
// // Workspace trust gates the workspace's own skills, whatever else says.
// @upstream-comment 49
// /// What one CLI session receives for its active skills. Sent to the shims in
// @upstream-comment 50
// /// `session/new`'s `_meta.openidea.skills`, so each driver applies its own fields.
// @upstream-comment 51
// /// Claude Code: the farm passed as `--add-dir` (its `.claude/skills` holds the staged copies).
// @upstream-comment 52
// /// Claude Code: the `--settings` JSON with `skillOverrides` (the native skills too).
// @upstream-comment 53
// /// Copilot: `skillDirectories` (the farm's `copilot` tree).
// @upstream-comment 54
// /// Copilot: `disabledSkills`, spelled as the skills are.
// @upstream-comment 55
// /// Codex: `skills/extraRoots/set` roots (the farm's `codex` tree).
// @upstream-comment 56
// /// Codex: `skills.config` entries turning skills off by path.
// @upstream-comment 57
// /// Stages the skills a session of `provider` runs with into `farm` — linking (copying on
// @upstream-comment 58
// /// Windows, where directory symlinks need Developer Mode) every active skill folder into
// @upstream-comment 59
// /// the CLI's tree — and reports what to hand the CLI. For Claude Code and Codex, skills
// @upstream-comment 60
// /// the CLI discovers natively (its own folders of the working directory and the home) are
// @upstream-comment 61
// /// not staged again so the CLI does not see duplicates. For Copilot (`copilot --headless`),
// @upstream-comment 62
// /// config discovery is off by default (enabling it would also auto-load workspace `.mcp.json`
// @upstream-comment 63
// /// outside OpenIDEA's MCP approvals), so every active `Auto` skill is staged into
// @upstream-comment 64
// /// `skillDirectories`. Skills `off` are never staged; the CLI's native disable (where it has
// @upstream-comment 65
// /// one) receives their names or paths. An ACP agent gets nothing here: its `/` menu is
// @upstream-comment 66
// /// filtered instead.
// @upstream-comment 67
// // Only the native drivers take the farm, each its own tree; `provider` is their key
// @upstream-comment 68
// // (`claude`, `copilot`, `codex`), anything else (an ACP agent) gets the `/` menu filter.
// @upstream-comment 69
// // Restage from scratch: a skill turned off or deleted since the last session must not
// @upstream-comment 70
// // linger in the tree. Removing a tree removes its links, never the skills they point at.
// @upstream-comment 71
// // Claude Code runs a slash-only skill on `/name`, so it has to see the folder;
// @upstream-comment 72
// // Copilot and Codex have no slash-only toggle and disable model auto-loading.
// @upstream-comment 73
// // Claude Code's `skillOverrides` and Copilot's `disabledSkills` take the names of the
// @upstream-comment 74
// // off and slash-only skills — the native copies included.
// @upstream-comment 75
// /// Codex `[[skills.config]]` matches `path` against the canonical `SKILL.md` document path.
// @upstream-comment 76
// // Skill roots are joined as `.agents/skills`; rebuilding from components gives Windows
// @upstream-comment 77
// // one separator when the path could not be canonicalized.
// @upstream-comment 78
// /// Claude Code sees this skill without the farm when `<dir>/.claude/skills/<name>` in `cwd`
// @upstream-comment 79
// /// (or `~/.claude/skills/<name>`) already resolves to `skill.path` — including when `.claude/skills/<name>`
// @upstream-comment 80
// /// is a symlink to `.agents/skills/<name>`. Category-nested skills are not direct children, so
// @upstream-comment 81
// /// they still get staged flat into the farm.
// @upstream-comment 82
// /// Codex natively scans `.codex/skills` and `.agents/skills` in `cwd` and `home`.
// @upstream-comment 83
// /// Puts `name` into the farm tree: a directory symlink where they work, a copy otherwise
// @upstream-comment 84
// /// (Windows needs Developer Mode for directory symlinks).
// @upstream-comment 85
// /// Removes a task's farm (task deleted or archived); missing is fine.
// @upstream-comment 86
// /// Where a task's staged skills live.
// @upstream-comment 87
// /// A task id is a uuid, but never trust it with a path segment.
// @upstream-comment 88
// /// The `/` menu's skills: active user-invocable skills as commands (the agent's own listing
// @upstream-comment 89
// /// wins on a name clash, including Codex's `$name` spelling). `Off` and `user-invocable: false`
// @upstream-comment 90
// /// skills are actively stripped from `offered` too, so previously cached or CLI-advertised
// @upstream-comment 91
// /// entries cannot leak back into OpenIDEA's `/` completion.
// @upstream-comment 92
// // Home is an ancestor of the project, so the walk stops there instead of climbing
// @upstream-comment 93
// // past it into the real profile (a temp dir under the user's home holds its skills).
// @upstream-comment 94
// // No frontmatter name: the directory's.
// @upstream-comment 95
// // A parent directory's commands apply too.
// @upstream-comment 96
// // The user's: shadowed by the project's skill of the same name.
// @upstream-comment 97
// // Above home: not the user's, and not this project's.
// @upstream-comment 98
// // A symlink to `dep` in the home (the same canonical folder): collapsed.
// @upstream-comment 99
// // Hidden folders and files are not skills.
// @upstream-comment 100
// // Same name from a lower-precedence source: the workspace one wins.
// @upstream-comment 101
// // Session > workspace policy > user policy.
// @upstream-comment 102
// // Without a workspace policy the user's applies.
// @upstream-comment 103
// // Untrusted: the workspace's own skills stay off whatever the session chose, its
// @upstream-comment 104
// // policies hold only when they turn a skill off, and user skills keep resolving.
// @upstream-comment 105
// // Discovery reports canonical paths (macOS's temp folder is a symlink).
// @upstream-comment 106
// // The staged folders must exist: Windows copies them (symlinks need Developer Mode).
// @upstream-comment 107
// // Copilot headless does not run disk config discovery unless explicitly opted in, so
// @upstream-comment 108
// // every active `Auto` skill — including `.github/skills`, `.agents/skills`, `~/.agents/skills`,
// @upstream-comment 109
// // `~/.copilot/installed-plugins`, `.openidea/skills`, and `~/.codex/skills` — must be staged.
// @upstream-comment 110
// // A worktree task also stages all active workspace, user, and plugin skills.
// @upstream-comment 111
// // Slash-only reaches Claude as `user-invocable-only`, off as `off`.
// @upstream-comment 112
// // Restaging after a session turned `lint` off drops its link and leaves the skill on disk.
// @upstream-comment 113
// // An ACP agent gets no farm.
// @upstream-comment 114
// // The farm goes away with the task.
// @upstream-comment 115
// // Even when the agent itself (or cached `known_commands` / Codex `$lint`) already offered
// @upstream-comment 116
// // `lint` or `bg-only`, `menu_commands` strips them, and merges `$tdd` without duplicating `tdd`.
// @upstream-comment 117
// // Category subfolder in `.agents/skills/testing/coverage/SKILL.md`.
// @upstream-comment 118
// // Nested monorepo subpackage `apps/web/.agents/skills/web-e2e/SKILL.md`.
// @upstream-comment 119
// // Second workspace member root `ws-b`.
// @upstream-comment 120
// // Misplaced top-level `SKILL.md` directly inside `.claude/skills/SKILL.md`.
// @upstream-comment 121
// // Copilot 2-level marketplace & `_direct` plugins + disabled plugin in `config.json`.
// @upstream-comment 122
// // `disable-model-invocation: true` resolves to `SlashOnly` by default, and because
// @upstream-comment 123
// // `.claude/skills/coverage` symlinks to it in `ws_a`, Claude does not stage a duplicate.
// @upstream-comment 124
// // Turning a plugin skill off omits it from every CLI's staged farm.
// @upstream-comment 125
// // Staging passes `SKILL.md` through untouched so native CLIs execute `context: fork` / `paths`.
// END UPSTREAM COMMENT AUDIT
