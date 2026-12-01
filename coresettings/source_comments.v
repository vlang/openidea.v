// Preserved comments from crates/ide-core/src/settings.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module coresettings

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! User-facing settings. Layered: defaults → global `settings.toml` →
// @upstream-comment 2
// //! project `.openidea/settings.toml`. Loading/merging lives in `ide-workspace`.
// @upstream-comment 3
// /// Per-action keybinding overrides on top of the `keymap` preset: action id →
// @upstream-comment 4
// /// bindings (`Meta+Shift+O`, chords space-separated). An empty list unbinds.
// @upstream-comment 5
// /// User keymaps (Keymap › Duplicate…): id → name, parent preset and the
// @upstream-comment 6
// /// keymap's own overrides. `keymap` may name one of these ids.
// @upstream-comment 7
// /// System Settings › HTTP Proxy (global only).
// @upstream-comment 8
// /// Interpreters / toolchains per language (Python, Node.js, Rust, Go, TypeScript).
// @upstream-comment 9
// /// Project Structure: source / test / resource / excluded folders (project-relative).
// @upstream-comment 10
// /// Version Control (Git, Commit, Confirmation, Issue Navigation).
// @upstream-comment 11
// /// Build, Execution, Deployment › Compiler (Build tool window).
// @upstream-comment 12
// /// Build, Execution, Deployment › Console.
// @upstream-comment 13
// /// Tools › Terminal.
// @upstream-comment 14
// /// Tools › Diff & Merge › External Diff Tools.
// @upstream-comment 15
// /// Language servers / debug adapters at a user-chosen location, by the
// @upstream-comment 16
// /// command the language definition launches (`elixir-ls`, `codelldb`).
// @upstream-comment 17
// /// Per language server, by name (`rust-analyzer`): launch and protocol
// @upstream-comment 18
// /// options on top of the language definition, or a server defined here.
// @upstream-comment 19
// /// Languages & Frameworks › JSON Schema Mappings: schemas for JSON and YAML files.
// @upstream-comment 20
// /// Tools › Download sources: a mirror prefix for the release archives the installer fetches.
// @upstream-comment 21
// /// Editor › Inspections profiles.
// @upstream-comment 22
// /// Editor › Natural Languages › Spelling.
// @upstream-comment 23
// /// Tools › SSH Configurations.
// @upstream-comment 24
// /// Build, Execution, Deployment › Deployment.
// @upstream-comment 25
// /// Build, Execution, Deployment › Run Targets.
// @upstream-comment 26
// /// Settings › Agents.
// @upstream-comment 27
// /// Agents › MCP Server (global only).
// @upstream-comment 28
// /// Tools › Agents: Command Execution Policy.
// @upstream-comment 29
// /// Appearance & Behavior › Scopes: named file sets other settings refer to.
// @upstream-comment 30
// /// Appearance & Behavior › File Colors.
// @upstream-comment 31
// /// Database › Query Execution, Languages & Frameworks › SQL Resolution Scopes.
// @upstream-comment 32
// /// Settings › Settings Sync (global only, never synced itself).
// @upstream-comment 33
// /// Plugin settings (`[contributes.settings]`): plugin id → its values by key.
// @upstream-comment 34
// /// Settings › Agents: what the conversation shows and how messages are sent.
// @upstream-comment 35
// /// Context window use.
// @upstream-comment 36
// /// Time the agent spent on the task.
// @upstream-comment 37
// /// The account's usage-limit windows (Claude's 5-hour and weekly limits).
// @upstream-comment 38
// /// What the session has cost so far, as the agent reports it.
// @upstream-comment 39
// /// Streaming text is revealed at a steady pace rather than chunk by chunk.
// @upstream-comment 40
// /// Conversations and the composer expand to the full width of the pane instead of staying in a centred column.
// @upstream-comment 41
// /// Chat text follows the interface font (Appearance › Use custom font).
// @upstream-comment 42
// /// Chat text family when it does not follow the interface font.
// @upstream-comment 43
// /// Covers characters the chat font lacks.
// @upstream-comment 44
// /// Code in chat follows the built-in code font.
// @upstream-comment 45
// /// Code family when it does not follow the built-in code font.
// @upstream-comment 46
// /// Covers characters the code font lacks.
// @upstream-comment 47
// /// A tool call's output (a command's, a diff) is shown without opening it.
// @upstream-comment 48
// /// What sending does while the agent works: queue the message for after the turn, or
// @upstream-comment 49
// /// send it into the turn.
// @upstream-comment 50
// /// Whether new tasks start in the agent's mode that approves everything (Claude Code's
// @upstream-comment 51
// /// bypass permissions, Codex's full access) or in one that asks. User settings only.
// @upstream-comment 52
// /// How long an in-flight turn hit by a transient network outage waits and probes for
// @upstream-comment 53
// /// connectivity before degrading to a manual Resume prompt.
// @upstream-comment 54
// /// What opening a project does with tasks interrupted when OpenIDEA closed or restarted.
// @upstream-comment 55
// /// User settings only.
// @upstream-comment 56
// /// Warn before closing a local window whose project still has running agent tasks.
// @upstream-comment 57
// /// User settings only.
// @upstream-comment 58
// /// Settings new tasks of an agent start with: agent id → option id → value.
// @upstream-comment 59
// /// MCP servers passed to coding agents in `session/new`, `session/load` and `session/fork`,
// @upstream-comment 60
// /// keyed by server name (`[agents.mcpServers.<name>]`).
// @upstream-comment 61
// /// How agent skills may run, keyed by skill name (`[agents.skills.<name>]`); `SKILL.md`
// @upstream-comment 62
// /// files on disk are never modified.
// @upstream-comment 63
// /// Agent memory policies (`[agents.memory]`): cross-session auto-memory mode, built-in
// @upstream-comment 64
// /// MCP memory bridge, and per-entry modes; tracked files on disk are never modified.
// @upstream-comment 65
// /// Transport of an MCP server configured in Settings › Agents › MCP Servers.
// @upstream-comment 66
// /// An MCP server passed to coding agents in `session/new`, `session/load` and `session/fork`.
// @upstream-comment 67
// /// Agent provider ids this server is enabled for (e.g. `["claude", "codex"]`);
// @upstream-comment 68
// /// empty means enabled for all agents.
// @upstream-comment 69
// /// How an agent skill may run (`[agents.skills.<name>] mode = …`).
// @upstream-comment 70
// /// The model decides when to use it.
// @upstream-comment 71
// /// Only when the user invokes it with `/name`.
// @upstream-comment 72
// /// Never.
// @upstream-comment 73
// /// A skill's policy in Settings › Agents › Skills, stored without touching its `SKILL.md`.
// @upstream-comment 74
// /// How an agent instruction, rule, or memory entry may load (`[agents.memory.entries.<id>] mode = …`).
// @upstream-comment 75
// /// Load according to its native rules (always for instructions, matching files for path-scoped rules).
// @upstream-comment 76
// /// Force-load into every session regardless of path scoping.
// @upstream-comment 77
// /// Exclude from sessions where the harness supports it.
// @upstream-comment 78
// /// How an agent's automatic cross-session memory runs (`[agents.memory] autoMemory = …`).
// @upstream-comment 79
// /// Leave the agent's own configuration untouched.
// @upstream-comment 80
// /// Read past memories and record new ones.
// @upstream-comment 81
// /// Read past memories without recording new ones.
// @upstream-comment 82
// /// Neither read nor record cross-session auto-memories.
// @upstream-comment 83
// /// One memory or instruction entry's policy in Settings › Agents › Memory.
// @upstream-comment 84
// /// Agent provider ids this entry applies to; empty means all agents.
// @upstream-comment 85
// /// Per-provider auto-memory policy (`[agents.memory.providers.<id>]`).
// @upstream-comment 86
// /// Agent memory settings (`[agents.memory]`).
// @upstream-comment 87
// /// Default cross-session auto-memory policy across agents.
// @upstream-comment 88
// /// Optional per-provider auto-memory overrides (`[agents.memory.providers.<provider>]`).
// @upstream-comment 89
// /// Per-entry modes (`[agents.memory.entries.<id>]`).
// @upstream-comment 90
// /// A hand-edited value these settings don't know reads as the default, rather than
// @upstream-comment 91
// /// failing the whole settings file.
// @upstream-comment 92
// /// The built-in themes that were removed (#2981; the One Dark Pro plugin
// @upstream-comment 93
// /// maintains their look) and the built-in that stands in for each: read by
// @upstream-comment 94
// /// [`theme_id`], and the removal notice looks for them in settings files.
// @upstream-comment 95
// /// A theme id, with the built-in themes that were removed read as the Islands theme of their kind.
// @upstream-comment 96
// /// [`AgentSettings::defaults`], keeping only the text values of each agent's table.
// @upstream-comment 97
// /// How the agent's reasoning shows.
// @upstream-comment 98
// /// Open while it streams, folded once it ends.
// @upstream-comment 99
// /// How tool calls between messages show.
// @upstream-comment 100
// /// A run of calls is one line saying what they did ("Read 4 files · Edited 2 files").
// @upstream-comment 101
// /// Each call on its own line.
// @upstream-comment 102
// /// The key that sends a message; the other one starts a new line.
// @upstream-comment 103
// /// The approvals new agent tasks start with.
// @upstream-comment 104
// /// The agent's mode that approves everything without asking, when it has one.
// @upstream-comment 105
// /// A mode in which the agent asks before edits and commands.
// @upstream-comment 106
// /// Default auto-retry window for transient network outages during an active agent turn.
// @upstream-comment 107
// /// How interrupted agent tasks are handled when a project reopens.
// @upstream-comment 108
// /// Show Interrupted markers, banner and balloon; wait for the user to click Resume.
// @upstream-comment 109
// /// Auto-resume tasks interrupted by an IDE restart or backend upgrade within 15 minutes.
// @upstream-comment 110
// /// Auto-resume tasks interrupted by close, quit or restart within the session recovery window.
// @upstream-comment 111
// /// Settle quietly to Ready with no Interrupted markers or balloons.
// @upstream-comment 112
// /// Which folders without an open window the MCP server still serves tools for.
// @upstream-comment 113
// /// Only projects open in a window.
// @upstream-comment 114
// /// Also folders the user trusts: trusted projects, recent projects and the repositories inside
// @upstream-comment 115
// /// trusted locations.
// @upstream-comment 116
// /// Only the folders in [`McpServerSettings::background_project_paths`] (and below them).
// @upstream-comment 117
// /// Agents › MCP Server: agents use the IDE's built-in tools.
// @upstream-comment 118
// /// Serve the tools on [`Self::address`] while the IDE runs.
// @upstream-comment 119
// /// Run the tools that change the project or start processes without asking first
// @upstream-comment 120
// /// (IDEA's brave mode). Read from the IDE's own settings only, never a project's.
// @upstream-comment 121
// /// Finished agent tabs (`run_command`) the Run tool window shows; older ones are archived.
// @upstream-comment 122
// /// Archived agent tabs kept; older ones are closed.
// @upstream-comment 123
// /// The IP address to listen on: `127.0.0.1` (this computer only, the default), another
// @upstream-comment 124
// /// address of this computer, or `0.0.0.0` / `::` for every address.
// @upstream-comment 125
// /// Listen on [`Self::port`] in every run, rather than a free port each time, so HTTP clients and
// @upstream-comment 126
// /// port forwards keep working after a restart.
// @upstream-comment 127
// /// The port of [`Self::fixed_port`].
// @upstream-comment 128
// /// Keep the bearer token across runs (in the app data, readable by this user only) rather than
// @upstream-comment 129
// /// make a new one each run.
// @upstream-comment 130
// /// Serve tools for folders that have no open window (see [`McpBackgroundProjects`]); the
// @upstream-comment 131
// /// project loads when an agent first asks for it.
// @upstream-comment 132
// /// The folders [`McpBackgroundProjects::Listed`] serves, and the ones `Trusted` serves even
// @upstream-comment 133
// /// when untrusted.
// @upstream-comment 134
// /// Minutes a background project may go without a tool call before it is unloaded, at most
// @upstream-comment 135
// /// 1440; 0 keeps it until the IDE quits.
// @upstream-comment 136
// /// Background projects loaded at once, 1 to 32; the least recently used one makes room.
// @upstream-comment 137
// /// The default of [`McpServerSettings::port`].
// @upstream-comment 138
// /// The default of [`McpServerSettings::address`]: this computer only.
// @upstream-comment 139
// /// Tools › Download sources: mirrors the installer tries, in order, when `github.com` is slow
// @upstream-comment 140
// /// or unreachable.
// @upstream-comment 141
// ///
// @upstream-comment 142
// /// A mirror is a proxy prefix: the official URL is appended to it unchanged
// @upstream-comment 143
// /// (`https://mirror.example/https://github.com/o/r/releases/download/…`), which is what the
// @upstream-comment 144
// /// public GitHub proxies speak. Only `github.com` downloads are affected — those proxies
// @upstream-comment 145
// /// hard-code that host, so Eclipse JDT LS and Open VSX keep their official addresses. Empty by
// @upstream-comment 146
// /// default, so every download stays on its official host until the user opts in.
// @upstream-comment 147
// /// Proxy prefixes prepended to `https://github.com/…` archive addresses only, separated by
// @upstream-comment 148
// /// commas or whitespace and tried in order before the official host; empty keeps every
// @upstream-comment 149
// /// download on its official host.
// @upstream-comment 150
// /// Package registries only as configured (a company Nexus or Artifactory): npm and pnpm
// @upstream-comment 151
// /// installs and update checks never retry against the public npm registry, and the IDE
// @upstream-comment 152
// /// fetches nothing from public package registries itself (the JUnit Platform launcher from
// @upstream-comment 153
// /// Maven Central, dependency version completion from Maven Central, npm, PyPI and
// @upstream-comment 154
// /// crates.io). Off by default.
// @upstream-comment 155
// /// Settings › Settings Sync: the Git repository the IDE settings sync through, and what syncs.
// @upstream-comment 156
// /// Clone URL (a secret GitHub Gist's works too, though anyone with its link can read it);
// @upstream-comment 157
// /// empty = sync off.
// @upstream-comment 158
// /// Sync on startup and after the settings change, besides Sync Now.
// @upstream-comment 159
// /// Editor settings, color schemes, code style, inspections and spelling.
// @upstream-comment 160
// /// Every other setting that is not machine-specific.
// @upstream-comment 161
// /// Live, file and postfix templates.
// @upstream-comment 162
// /// Tool window layouts and view options.
// @upstream-comment 163
// /// The list of installed plugins: missing ones are offered, never installed or removed.
// @upstream-comment 164
// /// Absent profiles retain automatic discovery for existing projects.
// @upstream-comment 165
// /// Empty uses cmake-build-<lowercase build type>.
// @upstream-comment 166
// /// Executable to launch instead of the managed / `PATH` one; empty = auto-detect.
// @upstream-comment 167
// /// `false` keeps the server from starting for any language.
// @upstream-comment 168
// /// Executable to launch instead of the definition's; required for a server
// @upstream-comment 169
// /// defined here (one with `languages`).
// @upstream-comment 170
// /// Replaces the definition's arguments.
// @upstream-comment 171
// /// Added to the server's environment.
// @upstream-comment 172
// /// Merged over the definition's `initializationOptions` (sent once at startup).
// @upstream-comment 173
// /// Answers the server's `workspace/configuration` requests; changes are pushed
// @upstream-comment 174
// /// with `workspace/didChangeConfiguration` without a restart.
// @upstream-comment 175
// /// Language ids a server defined here serves (`python`); empty for the servers
// @upstream-comment 176
// /// of the language definitions.
// @upstream-comment 177
// /// Files marking a workspace root for a server defined here (`pyproject.toml`).
// @upstream-comment 178
// /// Replaces the definition's `features`: what the server is used for
// @upstream-comment 179
// /// (`code-action`, `hover`, …); an empty list means everything.
// @upstream-comment 180
// /// Replaces the definition's `code-action-kinds` (`refactor`); an empty
// @upstream-comment 181
// /// list keeps every kind.
// @upstream-comment 182
// /// A server defined in settings rather than by a language definition.
// @upstream-comment 183
// /// The configured executable for `command`, if any (`~/` not yet expanded).
// @upstream-comment 184
// /// IDEA's keymap for the OS (`src/platform/keymaps/`).
// @upstream-comment 185
// /// A named set of files: `file:src//*.ts && !file:*.test.ts` (project-relative path patterns
// @upstream-comment 186
// /// joined with `||`, `&&`, `!` and parentheses).
// @upstream-comment 187
// /// A schema for the JSON and YAML files matching `files`; wins over a built-in SchemaStore mapping.
// @upstream-comment 188
// /// A URL, or a file path relative to the project.
// @upstream-comment 189
// /// Project-relative paths or glob patterns (`config/*.json`, `**/*.app.yaml`).
// @upstream-comment 190
// /// Scope → colour; the first scope that holds a file gives its colour.
// @upstream-comment 191
// /// A built-in scope (`Tests`, `Production`, `Project Files`, `Non-Project Files`) or a
// @upstream-comment 192
// /// `scopes` entry, by name.
// @upstream-comment 193
// /// A palette name (`blue`, `green`, `orange`, `rose`, `violet`, `yellow`, `gray`) or `#rrggbb`.
// @upstream-comment 194
// /// Bundled preset the keymap derives from, e.g. `intellij-macos`.
// @upstream-comment 195
// /// Action id → bindings on top of `parent`; an empty list unbinds.
// @upstream-comment 196
// /// When on, the last window closes instead of showing the Welcome screen.
// @upstream-comment 197
// /// When on, closing a window drops its saved editor tabs, so they are not restored next time.
// @upstream-comment 198
// /// Where Open… puts a project while one is open: `ask` | `new` | `same` | `attach`.
// @upstream-comment 199
// /// Initial folder of the Open / Clone dialogs; empty = the OS default.
// @upstream-comment 200
// /// Save all files after `idle_seconds` without input.
// @upstream-comment 201
// /// File › Power Save Mode: no automatic popups (completion, parameter info,
// @upstream-comment 202
// /// quick documentation) or background highlighting (usages, code vision).
// @upstream-comment 203
// /// File › Rename Project… (project layer): the name shown for the project; empty = its folder name.
// @upstream-comment 204
// /// Where updates come from: `auto` (the CNB mirror for the Chinese UI, else GitHub) | `github` | `cnb`.
// @upstream-comment 205
// /// System Settings › Updates: open the What's New page after the app starts a new version.
// @upstream-comment 206
// /// The version the app last started with, so the first start after an update is recognisable.
// @upstream-comment 207
// /// System Settings › Date Formats (Git log, Local History, blame).
// @upstream-comment 208
// /// Use `pattern` / `use24_hour` instead of the system locale's format.
// @upstream-comment 209
// /// `dd`, `MM`, `MMM`, `yy`, `yyyy` placeholders.
// @upstream-comment 210
// /// "Today", "Yesterday", "5 min ago".
// @upstream-comment 211
// /// Notifications page: global switches and the per-group display type.
// @upstream-comment 212
// /// Mirror balloon notifications to the OS when no OpenIDEA window is focused.
// @upstream-comment 213
// /// Terminal command completions (#3712): `off` | `longRunning` | `all`.
// @upstream-comment 214
// /// `longRunning`: the run time a finished command must reach, in seconds.
// @upstream-comment 215
// /// Group id → display; groups not listed use their default.
// @upstream-comment 216
// /// `balloon` | `sticky` | `none`
// @upstream-comment 217
// /// Also list it in the Notifications tool window.
// @upstream-comment 218
// /// Where the Navigation Bar (the file path breadcrumbs) is shown. Mirrors
// @upstream-comment 219
// /// IDEA's `View | Appearance | Navigation Bar` (Top / Status Bar / Don't show).
// @upstream-comment 220
// /// Above the editor, below the main menu / toolbar.
// @upstream-comment 221
// /// In the footer, next to the status bar widgets — the default, matching
// @upstream-comment 222
// /// where the bar lived before the three-state choice existed.
// @upstream-comment 223
// /// Not shown at all.
// @upstream-comment 224
// /// A built-in theme id (`light`, `dark`, `dark-hc`, …), `system` (legacy
// @upstream-comment 225
// /// "Sync with OS"), or a plugin's theme: `plugin:<plugin-id>/<theme-id>`.
// @upstream-comment 226
// /// Follow the OS light/dark mode with the preferred themes below.
// @upstream-comment 227
// /// A plugin's file icon theme (`<plugin-id>/<theme-id>`); empty = the built-in icons.
// @upstream-comment 228
// /// IDE zoom in percent (50–300).
// @upstream-comment 229
// /// Apply `ui_font_family` / `ui_font_size` (otherwise the theme's).
// @upstream-comment 230
// /// Font tried when `ui_font_family` lacks a glyph; empty = none.
// @upstream-comment 231
// /// Adjust colours for red-green vision deficiency.
// @upstream-comment 232
// /// Turn off animations and transitions (also on when the OS asks for reduced motion).
// @upstream-comment 233
// /// IDEA "Use smaller indents in trees": tool window trees indent less per level.
// @upstream-comment 234
// /// Linux: WebKit animates each mouse wheel step
// @upstream-comment 235
// /// Strength of the project colour tint in the window header, in percent (10–70).
// @upstream-comment 236
// /// `hamburger` | `merged` | `toolbar` (a separate row): main menu presentation in the frameless title bar.
// @upstream-comment 237
// /// A lone Alt press focuses or opens the main menu (IDEA `ide.windows.main.menu.focus.on.alt`).
// @upstream-comment 238
// /// Settings open in a native window of their own (IDEA parity); off opens them
// @upstream-comment 239
// /// as a dialog inside the project window, which needs no new webview.
// @upstream-comment 240
// /// `subpixel` | `greyscale` | `none`
// @upstream-comment 241
// /// Each tool window keeps its own size; off, the windows of a side share one.
// @upstream-comment 242
// /// Tool window shortcuts hide an open unfocused window right away instead of focusing it first.
// @upstream-comment 243
// /// View › Appearance › Toolbar; hidden leaves IDEA's compact window header.
// @upstream-comment 244
// /// View › Appearance › Navigation Bar: the file path breadcrumbs, shown in
// @upstream-comment 245
// /// the status bar by default, above the editor, or not at all.
// @upstream-comment 246
// /// Status bar widgets shown (`true`) or hidden (`false`) by the user
// @upstream-comment 247
// /// (status bar context menu); widgets not listed use their default.
// @upstream-comment 248
// /// Customize Main Toolbar; `None` = the default toolbar.
// @upstream-comment 249
// /// Appearance › Background Image: an image shown through the IDE window.
// @upstream-comment 250
// /// Appearance › Presentation Assistant: the name and shortcut of each action run.
// @upstream-comment 251
// /// Appearance › Presentation Assistant: shows the name and shortcut of each action the user runs.
// @upstream-comment 252
// /// `small` | `medium` | `large`.
// @upstream-comment 253
// /// How long each popup stays, in seconds.
// @upstream-comment 254
// /// `top-left`, `top`, `top-right`, `bottom-left`, `bottom` or `bottom-right` of the window.
// @upstream-comment 255
// /// Also show the shortcut of the other platform's keymap (macOS ⇄ Windows/Linux).
// @upstream-comment 256
// /// Appearance › Background Image. An empty `path` shows no image.
// @upstream-comment 257
// /// Percent, 0–100.
// @upstream-comment 258
// /// `scale` (cover the window) | `plain` (original size) | `tile`.
// @upstream-comment 259
// /// Where the image is anchored: `center`, `top-left`, `top`, `top-right`, `left`, `right`,
// @upstream-comment 260
// /// `bottom-left`, `bottom`, `bottom-right`.
// @upstream-comment 261
// /// Main toolbar entries per side, in order: title widget ids (`project`,
// @upstream-comment 262
// /// `vcs.branch`…) or `action:<id>`. Widgets in neither list nor `hidden`
// @upstream-comment 263
// /// (registered later) keep their default place.
// @upstream-comment 264
// /// Centred in the toolbar (between the other two groups when they leave too little room).
// @upstream-comment 265
// /// Widgets the user removed.
// @upstream-comment 266
// /// Imported editor colour scheme on top of a built-in base.
// @upstream-comment 267
// /// Editor colour scheme id; `theme-default` follows the IDE theme.
// @upstream-comment 268
// /// Imported editor schemes, stored in user settings.
// @upstream-comment 269
// /// Color Scheme edits: scheme id → attribute id → override.
// @upstream-comment 270
// /// Color Scheme › Language Defaults › Semantic highlighting: local variables and
// @upstream-comment 271
// /// parameters get a colour derived from their name (IDEA's rainbow identifiers).
// @upstream-comment 272
// /// Docstring markup format whose tags and keywords the Python editor highlights
// @upstream-comment 273
// /// (`plain`, `rest`, `epytext`, `google`, `numpy`).
// @upstream-comment 274
// /// Color Scheme › Language Defaults › Rainbow brackets: `()`, `[]`, `{}` coloured by depth.
// @upstream-comment 275
// /// The bracket kinds rainbow brackets colour.
// @upstream-comment 276
// /// Colours the rainbow bracket depth cycles through (2–5).
// @upstream-comment 277
// /// Editor › Font and Tools › Terminal › Font: the font pickers list only monospaced fonts.
// @upstream-comment 278
// /// Fallback font for glyphs the main font lacks; empty = none.
// @upstream-comment 279
// /// Typography Settings › Main font weight (CSS 100–900), as IDEA.
// @upstream-comment 280
// /// Typography Settings › Bold font weight: wherever the editor renders bold.
// @upstream-comment 281
// /// Gutter icon groups turned off (`run`, `breakpoints`, `bookmarks`, `vcs`, `blame`).
// @upstream-comment 282
// /// Color Scheme › Language Defaults › Rainbow brackets: which delimiters are coloured.
// @upstream-comment 283
// /// Type argument / parameter delimiters and markup tags, where the syntax tree marks them.
// @upstream-comment 284
// /// Save on focus loss / tab switch, like IDEA.
// @upstream-comment 285
// /// Re-check open files against disk when the IDE window gains focus.
// @upstream-comment 286
// /// Ignored Files and Folders: name patterns hidden everywhere; see [`crate::ignored`].
// @upstream-comment 287
// /// Local History keeps changes from this many working days (days with changes), like IDEA.
// @upstream-comment 288
// /// Upper bound for a project's Local History in MB; the oldest revisions go first.
// @upstream-comment 289
// /// File Types › Recognized File Types: the user's changes, by language id.
// @upstream-comment 290
// /// Override File Type: file (project-relative and `/`-separated, or absolute) → language id.
// @upstream-comment 291
// /// File Types › Files opened in associated applications: file-name patterns
// @upstream-comment 292
// /// (`*.xlsx`) opened with the system application instead of an editor.
// @upstream-comment 293
// /// Compose detection choices, keyed by project-relative file path.
// @upstream-comment 294
// /// One language's file name and hashbang patterns on top of its definition.
// @upstream-comment 295
// /// Added file name patterns: `*.foo`, `Jenkinsfile`, `Dockerfile.*` (`*` and `?` wildcards).
// @upstream-comment 296
// /// Patterns of the definition (`*.ext`, file names) the user removed.
// @upstream-comment 297
// /// Interpreters run by a `#!` first line, e.g. `node` for `#!/usr/bin/env node`.
// @upstream-comment 298
// /// Explicit plugin formatter, by language id. Empty entries use the normal formatter policy.
// @upstream-comment 299
// /// dprint formats every file its configuration covers: `languages` is unused.
// @upstream-comment 300
// /// Arduino tool discovery paths and default board FQBN, configured in `settings.toml`.
// @upstream-comment 301
// /// Languages & Frameworks › Markdown. Like IDEA's, it is application-level only.
// @upstream-comment 302
// /// Preview (and notebook Markdown cell) font size in px; unset follows the editor font size.
// @upstream-comment 303
// /// "Detect commands that can be run right from Markdown files": gutter run icons on
// @upstream-comment 304
// /// shell code blocks and on command lines in code blocks.
// @upstream-comment 305
// /// Where those commands run; unset asks when the project and the file's folder differ.
// @upstream-comment 306
// /// The project's root folder.
// @upstream-comment 307
// /// The Markdown file's parent folder.
// @upstream-comment 308
// /// A formatter that runs outside the language servers, with its own settings group.
// @upstream-comment 309
// /// The name of the tool in the tool registry.
// @upstream-comment 310
// /// The languages Biome formats (of those Prettier formats).
// @upstream-comment 311
// /// An external formatter (Prettier, oxfmt, Biome, dprint, Ruff, Black) and the languages it formats.
// @upstream-comment 312
// /// Empty path: project node_modules (Prettier/oxfmt/Biome/dprint), managed installation, then PATH.
// @upstream-comment 313
// /// Ruff only: directory containing its configuration, or a configuration file.
// @upstream-comment 314
// /// Prefer this formatter even when a language server offers formatting.
// @upstream-comment 315
// /// Ruff only: apply safe lint fixes (`ruff check --fix-only`) on save, independently of formatting.
// @upstream-comment 316
// /// Project interpreter executable; empty = auto-detect (project venv, else `python3`);
// @upstream-comment 317
// /// `target:<run-target-id>` = the Python of a Docker or Compose run target.
// @upstream-comment 318
// /// Activate the interpreter's virtualenv in new terminal sessions.
// @upstream-comment 319
// /// Interpreters the user added to Settings › Python › All Interpreters (executable paths).
// @upstream-comment 320
// /// Detection contributes the rest; `hidden_interpreters` removes some of them.
// @upstream-comment 321
// /// Interpreters the user removed from that list, as executable paths: detection does
// @upstream-comment 322
// /// not list them again.
// @upstream-comment 323
// /// Hide interpreters that belong to another project (a virtualenv inside its folder).
// @upstream-comment 324
// /// Show each interpreter's path under its name on the interpreters page.
// @upstream-comment 325
// /// Folders the user added to an interpreter's `sys.path` (All Interpreters › Show Paths),
// @upstream-comment 326
// /// by interpreter executable; absolute or `~/`.
// @upstream-comment 327
// /// Default test runner (Settings › Python › Testing): `auto` (pytest when the project uses
// @upstream-comment 328
// /// it, else unittest), `pytest` or `unittest`.
// @upstream-comment 329
// /// What Profile runs Python under (Settings › Python › Profiler): `auto` (py-spy where it
// @upstream-comment 330
// /// is installed and samples without root, else cProfile), `cprofile` or `py-spy`.
// @upstream-comment 331
// /// Show matplotlib figures of Python runs in the Plots tool window (the IDE sets `MPLBACKEND`
// @upstream-comment 332
// /// unless the run sets it); off: matplotlib's own window.
// @upstream-comment 333
// /// What `interpreter` starts with when the project interpreter is a run target's.
// @upstream-comment 334
// /// The run target whose Python is the project interpreter (`target:<id>`), if one is.
// @upstream-comment 335
// /// `php` CLI executable; empty = the one on `PATH`.
// @upstream-comment 336
// /// Run PHP/Composer or Node/package-manager commands in this target; empty = project default, `local` = local.
// @upstream-comment 337
// /// PHP version the language server checks the code against (`7.4`); empty = from
// @upstream-comment 338
// /// `composer.json` (`config.platform.php`, else the lowest version `require.php` allows).
// @upstream-comment 339
// /// Folders outside the project whose code the language server indexes too (a platform a
// @upstream-comment 340
// /// module extends); absolute, `~/`, or relative to the project.
// @upstream-comment 341
// /// Intelephense stub sets loaded on top of its defaults and the `ext-*` entries of
// @upstream-comment 342
// /// `composer.json` (`wordpress`).
// @upstream-comment 343
// /// PHPStan configuration file for checking saved files; empty = the `phpstan.neon`,
// @upstream-comment 344
// /// `phpstan.neon.dist` or `phpstan.dist.neon` PHPStan finds in the project root. Absolute,
// @upstream-comment 345
// /// `~/`, or relative to the project.
// @upstream-comment 346
// /// Project interpreter executable; empty = auto-detect (`.ruby-version`, mise / asdf, else `ruby` on PATH).
// @upstream-comment 347
// /// `node` executable; empty = the one on `PATH`.
// @upstream-comment 348
// /// Run PHP/Composer or Node/package-manager commands in this target; empty = project default, `local` = local.
// @upstream-comment 349
// /// `npm` | `pnpm` | `yarn`; empty = detect from the lock file / `packageManager`.
// @upstream-comment 350
// /// Runtime for running JavaScript / TypeScript files: `node` | `bun` | `deno`; empty = from the
// @upstream-comment 351
// /// project (`deno.json` → Deno, `bun.lock` → Bun, else Node.js).
// @upstream-comment 352
// /// Directory holding `cargo` / `rustc`; empty = `PATH` / rustup default.
// @upstream-comment 353
// /// Standard library sources (`RUST_SRC_PATH`); empty = from the toolchain.
// @upstream-comment 354
// /// Run the external linter on save (rust-analyzer `checkOnSave`).
// @upstream-comment 355
// /// `check` | `clippy` (rust-analyzer `check.command`).
// @upstream-comment 356
// /// Extra arguments for rustfmt (rust-analyzer `rustfmt.extraArgs`), space-separated.
// @upstream-comment 357
// /// Directory holding the `zig` executable; empty = the one on `PATH`.
// @upstream-comment 358
// /// The Flutter plugin's "Flutter SDK path".
// @upstream-comment 359
// /// Flutter SDK root (holding `bin/flutter`); its `flutter` and Dart replace the ones on
// @upstream-comment 360
// /// `PATH`. Empty = `PATH`.
// @upstream-comment 361
// /// Empty = the `go` on `PATH`.
// @upstream-comment 362
// /// Empty = `go env GOPATH`.
// @upstream-comment 363
// /// Format with gofumpt, a stricter gofmt (gopls `gofumpt`).
// @upstream-comment 364
// /// Empty values inherit the selected toolchain's defaults.
// @upstream-comment 365
// /// Empty = automatic, "1" = enabled, "0" = disabled.
// @upstream-comment 366
// /// Project JDK home; empty = per module, the installed JDK matching the
// @upstream-comment 367
// /// Java version it targets.
// @upstream-comment 368
// /// Project Java language level (`8`, `11`, `17`, `21`, `25`); empty = SDK default.
// @upstream-comment 369
// /// JDK home the Java language server (jdtls) runs on, apart from the project
// @upstream-comment 370
// /// JDK (IDEA's "JDK for importer"); empty = the project JDK when new enough,
// @upstream-comment 371
// /// else the first installed one that is.
// @upstream-comment 372
// /// Extra JVM options for the Java language server (jdtls), space-separated
// @upstream-comment 373
// /// (VS Code's `java.jdt.ls.vmargs`).
// @upstream-comment 374
// /// Share one JDT LS across builds in an ordinary project window; other windows remain separate.
// @upstream-comment 375
// /// JDK homes added by hand (Platform Settings › SDKs › Add JDK from Disk…), listed with the
// @upstream-comment 376
// /// detected ones.
// @upstream-comment 377
// /// Build Tools › Maven.
// @upstream-comment 378
// /// Build Tools › Gradle.
// @upstream-comment 379
// /// Build Tools › Gradle.
// @upstream-comment 380
// /// Linked build directories; absent preserves automatic discovery, empty unlinks all builds.
// @upstream-comment 381
// /// Empty = Project JDK; otherwise a JDK home.
// @upstream-comment 382
// /// Used only for the local distribution.
// @upstream-comment 383
// /// Empty = Gradle's default user home.
// @upstream-comment 384
// /// IDEA's "Build and run using": who builds and launches an Application main.
// @upstream-comment 385
// /// IDEA's "Build and run using" for Gradle builds; IDEA defaults to Gradle.
// @upstream-comment 386
// /// A `JavaExec` task on the source set's runtime classpath (`gradleRun.gradle`).
// @upstream-comment 387
// /// The Java language server's classpath, launched by OpenIDEA.
// @upstream-comment 388
// /// Build Tools › Maven.
// @upstream-comment 389
// /// JDK home used to run Maven; empty = Project JDK, else the POM's Java version.
// @upstream-comment 390
// /// Project-relative root POMs removed from the Maven project model.
// @upstream-comment 391
// /// POMs added as independent top-level projects. Inside the opened project the path is
// @upstream-comment 392
// /// project-relative (`tools/pom.xml`); outside it, the canonical absolute path. Linking
// @upstream-comment 393
// /// does not edit either POM.
// @upstream-comment 394
// /// Maven home (or its `mvn` executable); empty = the project's `mvnw`, else `mvn` on `PATH`.
// @upstream-comment 395
// /// User `settings.xml` (`-s`); empty = `~/.m2/settings.xml`.
// @upstream-comment 396
// /// Toolchains file (`-t`); empty = `~/.m2/toolchains.xml`.
// @upstream-comment 397
// /// Local repository (`-Dmaven.repo.local`); empty = from `settings.xml`.
// @upstream-comment 398
// /// Run Maven through the Maven Daemon (`mvnd`) for faster builds. mvnd embeds
// @upstream-comment 399
// /// its own Maven, so `home` and the project's `mvnw` are bypassed when it is on.
// @upstream-comment 400
// /// Maven Daemon home (or its `mvnd` executable); empty = `$MVND_HOME`, else
// @upstream-comment 401
// /// `mvnd` on `PATH` / common install dirs. Only used when `daemon` is on.
// @upstream-comment 402
// /// Thread count of Maven builds (`-T`): a number of threads (`4`) or a core
// @upstream-comment 403
// /// multiplier (`2C`, `2.5C`); empty = Maven's default (one thread per module).
// @upstream-comment 404
// /// Active Maven profiles (`-P`), comma-separated; empty leaves profiles to the POM/settings.
// @upstream-comment 405
// /// Delegate IDE build/run actions to Maven: launches build with Maven (`javac`) instead of jdtls (ECJ).
// @upstream-comment 406
// /// Download `-sources.jar` of dependencies when the Java language server imports the
// @upstream-comment 407
// /// project (jdtls `java.maven.downloadSources`). Off: sources are fetched on demand
// @upstream-comment 408
// /// from a library class's Download Sources banner.
// @upstream-comment 409
// /// Always update snapshots (`-U`): Maven checks remote repositories for newer SNAPSHOT
// @upstream-comment 410
// /// dependencies on every sync, build and run, and jdtls on import (`java.maven.updateSnapshots`).
// @upstream-comment 411
// /// Who runs the JUnit 5 tests of the gutter's Run / Debug.
// @upstream-comment 412
// /// Build Tools › Maven › Run tests using. IDEA runs a Maven project's tests itself unless its build
// @upstream-comment 413
// /// and run actions are delegated to Maven.
// @upstream-comment 414
// /// OpenIDEA's JUnit Platform runner on the language server's test classpath (`java/junit-runner`).
// @upstream-comment 415
// /// Surefire (`mvn test -Dtest=…`).
// @upstream-comment 416
// /// Settings profiles followed by the Maven tool window's choices.
// @upstream-comment 417
// /// The `-T` value when it is one Maven accepts: a thread count (`4`) or a
// @upstream-comment 418
// /// core multiplier with an optional decimal fraction (`1C`, `2.5C`).
// @upstream-comment 419
// /// Anything else is dropped: a bad `-T` would make every Maven run fail.
// @upstream-comment 420
// /// `bundled` (the server's own TypeScript), `workspace` (`node_modules/typescript`),
// @upstream-comment 421
// /// or a path to a TypeScript `lib` directory.
// @upstream-comment 422
// /// tsserver heap limit in MB. `0` = automatic: 8192 when vtsls hosts the Vue
// @upstream-comment 423
// /// plugin (hybrid mode; a Vue project's program alone needs ~3 GiB, and the
// @upstream-comment 424
// /// vtsls default 3072 dies in a GC death spiral), else unset (vtsls default).
// @upstream-comment 425
// /// Problems › TypeScript project errors: the project's own `tsc --watch` per root
// @upstream-comment 426
// /// `tsconfig.json` reports the errors of files that are not open.
// @upstream-comment 427
// /// Dependency scope for a module dependency or project library (IDEA's Modules › Dependencies).
// @upstream-comment 428
// /// A project-level library (Project Structure › Libraries).
// @upstream-comment 429
// /// Class archives (`.jar`) or class directories.
// @upstream-comment 430
// /// Source archives (`-sources.jar`, `.zip`) or source directories.
// @upstream-comment 431
// /// Documentation archives (`-javadoc.jar`) or directories.
// @upstream-comment 432
// /// Dependency entry of a module (Project Structure › Modules › Dependencies).
// @upstream-comment 433
// /// `"library"` (references a `ProjectLibrary` by name or path) or `"module"` (references another module).
// @upstream-comment 434
// /// Per-module Project Structure overrides (SDK, language level, output paths, dependencies).
// @upstream-comment 435
// /// Module SDK home override; empty = inherit Project SDK.
// @upstream-comment 436
// /// Module language level override; empty = inherit Project language level.
// @upstream-comment 437
// /// Module compiler output directory override; empty = inherit Project compiler output.
// @upstream-comment 438
// /// Module test compiler output directory override; empty = default.
// @upstream-comment 439
// /// Additional module dependencies.
// @upstream-comment 440
// /// Framework facet attached to a module (Project Structure › Facets).
// @upstream-comment 441
// /// `"web"` | `"spring"` | `"jpa"`.
// @upstream-comment 442
// /// Module relative path (`"."` for root module).
// @upstream-comment 443
// /// Deployment descriptor path (e.g. `src/main/webapp/WEB-INF/web.xml`, `src/main/resources/META-INF/persistence.xml`).
// @upstream-comment 444
// /// Web resource root directory for Web facets (e.g. `src/main/webapp`).
// @upstream-comment 445
// /// Packaging type of a Project Structure artifact.
// @upstream-comment 446
// /// Packaging artifact definition (Project Structure › Artifacts).
// @upstream-comment 447
// /// Module relative path (`"."` for root module).
// @upstream-comment 448
// /// Output directory (relative to project root or absolute).
// @upstream-comment 449
// /// Main class for executable JAR artifacts.
// @upstream-comment 450
// /// Project library names included in the packaged artifact (`WEB-INF/lib` or JAR manifest).
// @upstream-comment 451
// /// Project-relative folders, `/`-separated.
// @upstream-comment 452
// /// Excluded from the project tree, search and indexing.
// @upstream-comment 453
// /// Auto-detected roots (from `pom.xml`, `build.gradle`, `Cargo.toml`, …) the user unmarked.
// @upstream-comment 454
// /// Content roots besides the project folder (absolute paths), shown and searched with it.
// @upstream-comment 455
// /// Other projects (absolute paths) this project depends on; indexed and navigable like content roots.
// @upstream-comment 456
// /// Per-workspace-member dependencies: member root (IPC path) → the roots it depends on.
// @upstream-comment 457
// /// A member not listed here (or with an empty list) navigates only into itself.
// @upstream-comment 458
// /// "Exclude files": `;`-separated name patterns (`*.log;tmp*`) excluded at any depth.
// @upstream-comment 459
// /// Project compiler output directory (relative to project root or absolute; empty = default).
// @upstream-comment 460
// /// Per-module SDK, language level, output paths and dependency overrides, keyed by module relative path (`"."` for root).
// @upstream-comment 461
// /// Project-level libraries (`JAR`s / class folders / source archives).
// @upstream-comment 462
// /// Module framework facets (`web`, `spring`, `jpa`).
// @upstream-comment 463
// /// Packaging artifacts (`jar`, `war`, `warExploded`).
// @upstream-comment 464
// /// Overrides belong to the module's full path, never just its directory name.
// @upstream-comment 465
// /// The "Exclude files" name patterns.
// @upstream-comment 466
// /// `files.exclude`, the ignored names and the Project Structure excluded folders as globs.
// @upstream-comment 467
// /// `files.exclude`, `files.ignoredNames` and the Project Structure "Exclude files"
// @upstream-comment 468
// /// patterns (a bare name matches at any depth).
// @upstream-comment 469
// // The unset value shows up as `null` in the defaults: `SettingsStore::set` only
// @upstream-comment 470
// // accepts a key path it finds there.
// @upstream-comment 471
// // Explicit `null` reads back as unset.
// @upstream-comment 472
// // Old settings files predate the daemon fields; `serde(default)` keeps them loadable.
// @upstream-comment 473
// // Empty = Maven's default (one thread per module).
// @upstream-comment 474
// // A thread count, and a core multiplier whose fraction may be decimal.
// @upstream-comment 475
// // Everything else a `-T` would make every Maven run reject is dropped.
// @upstream-comment 476
// // Old settings files predate the thread count; `serde(default)` keeps them loadable.
// END UPSTREAM COMMENT AUDIT
