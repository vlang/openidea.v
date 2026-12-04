// Preserved comments from crates/ide-host/src/ops/agent.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module agenthost

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Agents tool window: coding agent tasks of the project (over ACP). In a remote
// @upstream-comment 2
// //! window they run on the host, next to the project they work on.
// @upstream-comment 3
// /// Streams the project's agent events to `subscriber`, one of the project's windows (a remote
// @upstream-comment 4
// /// host sees them all as one `window`); returns every task.
// @upstream-comment 5
// /// Stops the events of a window that closed.
// @upstream-comment 6
// /// Reads the ACP registry's install state for every provider from disk, so it runs on the
// @upstream-comment 7
// /// blocking pool.
// @upstream-comment 8
// /// Hermes Agent profiles on this machine (`default` first); empty without Hermes.
// @upstream-comment 9
// /// Refreshes the model catalog; force bypasses freshness, not the cooldown.
// @upstream-comment 10
// // Refreshes the selected agent's model catalog without sending a prompt.
// @upstream-comment 11
// /// Probes Copilot's model catalog for a staged GitHub account without persisting until Apply.
// @upstream-comment 12
// /// Overrides built-in agent `id`'s command with `command` (its agent file keeps the
// @upstream-comment 13
// /// built-in's driver and arguments), or returns it to auto-detection with `None`.
// @upstream-comment 14
// /// Sets additional launch arguments for a built-in ACP agent; an empty list resets them.
// @upstream-comment 15
// /// Environment variables built-in agent `id` starts with (saved in its agent file);
// @upstream-comment 16
// /// an empty map clears them.
// @upstream-comment 17
// /// Default Copilot CLI sign-in status alongside authenticated `github.com` accounts in `gh`.
// @upstream-comment 18
// // Skip `gh`'s `termenv` OSC 11 background-color probe during interactive login (`gh auth login`
// @upstream-comment 19
// // renders no markdown); if an OSC 11 reply arrives late over a PTY or SSH link, `survey` aborts
// @upstream-comment 20
// // with `unexpected escape sequence from terminal: ['\x1b' ']']`.
// @upstream-comment 21
// // `openidea-server` spawns sign-in commands in a real PTY even inside WSL, dev containers,
// @upstream-comment 22
// // and `--web`, where `SSH_*` variables are absent; mark the session remote so CLIs such as
// @upstream-comment 23
// // `copilot login` choose OAuth device-code sign-in over a remote-only loopback server.
// @upstream-comment 24
// /// Starts agent `id`'s interactive sign-in flow in an IDE-managed PTY and streams its output and exit code.
// @upstream-comment 25
// /// Starts `gh auth login --hostname github.com` in an IDE-managed PTY (with ambient token
// @upstream-comment 26
// /// variables cleared) and streams its output and exit code.
// @upstream-comment 27
// /// Saves a new custom ACP agent through its agent file.
// @upstream-comment 28
// /// Removes a custom agent's file (registry installs go through `registry_remove`).
// @upstream-comment 29
// /// Imports a JetBrains `acp.json` file's `agent_servers` entries as custom agents.
// @upstream-comment 30
// /// Where ACP Registry agents are saved (`<config>/agents`, like the user's own) and installed.
// @upstream-comment 31
// /// Agents of the ACP Registry this machine can run, with what is installed; the list
// @upstream-comment 32
// /// saved earlier when the registry is unreachable. Cancel with `cancel_request(request)`.
// @upstream-comment 33
// /// Registry installs in progress, by agent id. An install outlives the Settings page
// @upstream-comment 34
// /// that started it, so a second one of the same agent is refused rather than racing it
// @upstream-comment 35
// /// for the same folder.
// @upstream-comment 36
// /// Marks agent `id` as installing until dropped.
// @upstream-comment 37
// /// Installs the registry's current version of agent `id` (also to update it), streaming
// @upstream-comment 38
// /// progress through `on_event`. Cancel with `cancel_request(request)`.
// @upstream-comment 39
// // The agent then shows in `agent_providers`.
// @upstream-comment 40
// // Also a background task of every project window, so it stays visible and can be
// @upstream-comment 41
// // stopped there once the Settings page is closed.
// @upstream-comment 42
// /// Removes a registry agent: its agent file and installed files.
// @upstream-comment 43
// /// Slash commands to complete for `provider` in `task`'s directory, or in the project
// @upstream-comment 44
// /// before a task exists (skills and custom commands on disk included).
// @upstream-comment 45
// /// Entries of `task`'s conversation, or of its subagent `subagent`'s. On the blocking pool:
// @upstream-comment 46
// /// the first read of a saved conversation parses its task file, and a long one is cloned
// @upstream-comment 47
// /// and serialised.
// @upstream-comment 48
// /// Sessions of the project on this machine that no task holds yet, newest first.
// @upstream-comment 49
// // Reads transcripts from disk on the blocking pool.
// @upstream-comment 50
// /// Imports an external session as a task: its first turn loads and replays it.
// @upstream-comment 51
// /// Forks a recorded external session into a new task: its first turn continues the recording
// @upstream-comment 52
// /// as the agent's own fork, under an id the host chooses. `cwd` must be where it was recorded.
// @upstream-comment 53
// /// Sends a message; while the agent works it is queued, or with `now` it interrupts the turn.
// @upstream-comment 54
// /// Runs a `!` line of the composer in the task's folder with the user's shell, without
// @upstream-comment 55
// /// starting a turn; its output goes to the agent with the next message.
// @upstream-comment 56
// /// Answers a non-blocking question, without cancelling the current turn.
// @upstream-comment 57
// /// Drops a queued message and returns it (to edit it).
// @upstream-comment 58
// /// Sends a queued message now, interrupting the current turn.
// @upstream-comment 59
// /// Changes a session setting (model, mode, thinking effort…).
// @upstream-comment 60
// /// Copies the task's conversation into a new task, up to its first `turns` turns (all when `None`).
// @upstream-comment 61
// /// Drops the task's turns after its first `turns`; returns the message of the first dropped one.
// @upstream-comment 62
// /// With `files`, the files those turns changed go back as they were before them.
// @upstream-comment 63
// /// Checks the selected installation without modifying it.
// @upstream-comment 64
// /// Installs the exact version offered if the selected installation still matches.
// @upstream-comment 65
// /// What the agent reports about itself when it starts (no session: no MCP servers, hooks
// @upstream-comment 66
// /// or sign-in run). Remembered until `refresh`.
// @upstream-comment 67
// /// Reads the running session's context categories without sending a prompt.
// @upstream-comment 68
// /// Stops the task's current turn, or with `subagent` only that subagent's work.
// @upstream-comment 69
// /// Resumes an interrupted task with a continuation turn (or immediately wakes a task waiting
// @upstream-comment 70
// /// in the transient network outage retry loop).
// @upstream-comment 71
// /// Resumes all interrupted tasks in the project and returns their IDs.
// @upstream-comment 72
// /// Clears a task's interrupted state without sending a continuation prompt.
// @upstream-comment 73
// /// Marks a task as read (`unread = false`) when viewed by the user.
// @upstream-comment 74
// /// Overrides the recovery / network auto-retry window (`None` = global default,
// @upstream-comment 75
// /// `Some(0)` = Off / Ask, `Some(minutes)` = override) for `task`.
// @upstream-comment 76
// /// Arms or clears the one-shot auto-resume flag on active/interrupted tasks before window close.
// @upstream-comment 77
// /// Wakes any task waiting in the transient network outage loop so reachability is probed now.
// @upstream-comment 78
// /// Reconciles interrupted tasks once per `AgentManager` incarnation according to the user's
// @upstream-comment 79
// /// recovery policy and safety guardrails.
// @upstream-comment 80
// /// Stops one of the task's background tasks.
// @upstream-comment 81
// /// Answers a permission request; `option: null` cancels it.
// @upstream-comment 82
// /// The task's changed files as `view` compares them (without: since it started).
// @upstream-comment 83
// /// The task's uncommitted changes and the commits made since it started.
// @upstream-comment 84
// /// Content of `path` as `view` compares it (without: when the task started), the left side of its diff.
// @upstream-comment 85
// /// Rollback: the task's changed files among `paths` (all without) back as `view` compares them.
// @upstream-comment 86
// /// Accept: copies a worktree task's changed files among `paths` (all without) into the
// @upstream-comment 87
// /// local checkout, uncommitted; files the checkout changed itself are left alone and reported.
// @upstream-comment 88
// /// Where the values of the user's MCP servers are kept in [`AgentSecrets`]. A project's own
// @upstream-comment 89
// /// servers keep their values in the project's file, where the project shares them.
// @upstream-comment 90
// /// Every environment variable and header value of `map`, by its key in [`AgentSecrets`].
// @upstream-comment 91
// /// Fills in the saved values. A value written in the settings file wins: an empty one stands for the saved one.
// @upstream-comment 92
// /// Saves the values of `map` and empties them in it; values of servers and names no
// @upstream-comment 93
// /// longer in it are forgotten.
// @upstream-comment 94
// /// Values written into the user settings (by hand, by an older version, by an import) move to [`AgentSecrets`].
// @upstream-comment 95
// /// Workspace servers the user hasn't turned on in Settings are listed as off: agents don't start them.
// @upstream-comment 96
// /// The MCP servers agent sessions of the project at `root` get: the user's, values filled in, and
// @upstream-comment 97
// /// the project's the user turned on.
// @upstream-comment 98
// /// Lists configured and discovered MCP servers across User, Workspace, Plugin, and Built-In scopes.
// @upstream-comment 99
// // Configured servers of the User (`settings.toml`) and Workspace (`.openidea/settings.toml`) scopes.
// @upstream-comment 100
// /// Creates or updates a User or Workspace MCP server and returns the updated list.
// @upstream-comment 101
// // A Workspace server saved here is one the user turned on.
// @upstream-comment 102
// /// Parses and saves one or more MCP servers from a pasted JSON snippet (`{"mcpServers": {...}}` or
// @upstream-comment 103
// /// single server object).
// @upstream-comment 104
// // Workspace servers explicitly saved here by the user are approved.
// @upstream-comment 105
// /// Enables or disables an MCP server and returns the updated list.
// @upstream-comment 106
// /// Removes a User or Workspace MCP server and returns the updated list.
// @upstream-comment 107
// /// Copies MCP servers from `.mcp.json` and `.vscode/mcp.json` into the workspace settings once.
// @upstream-comment 108
// // They stay off until the user turns them on.
// @upstream-comment 109
// /// Discovers external MCP configuration files on disk (CLI user configs + workspace `.mcp.json`).
// @upstream-comment 110
// /// Imports selected servers from discovered external MCP configuration files into User or Workspace scope.
// @upstream-comment 111
// // Imported Workspace entries remain unapproved (disabled) until the user explicitly enables them.
// @upstream-comment 112
// /// Tests an MCP server by connecting (`initialize`) and listing its tools (`tools/list`).
// @upstream-comment 113
// // Best-effort `notifications/initialized` + `tools/list`.
// @upstream-comment 114
// // Streamable HTTP SSE frames (`data: {...}`).
// @upstream-comment 115
// /// Updates per-session MCP server enable/disable overrides on `task`.
// @upstream-comment 116
// /// Updates per-session skill modes on `task`.
// @upstream-comment 117
// /// Updates per-session memory overrides (auto-memory mode and per-entry modes) on `task`.
// @upstream-comment 118
// /// Every skill discovered in the project, the user's folders and enabled plugins, with
// @upstream-comment 119
// /// the mode a session runs it with (without any session's own overrides).
// @upstream-comment 120
// /// Sets how `name` may run in `scope`, in the settings file of that scope, and returns the
// @upstream-comment 121
// /// updated list. `SKILL.md` files are never touched; the default `auto` removes the entry.
// @upstream-comment 122
// /// Resolves a GitHub `owner/repo[/path][@ref]` source and lists the `SKILL.md` skills in it.
// @upstream-comment 123
// /// Fetches one skill's `SKILL.md`, file list, and static security scan warnings before installation.
// @upstream-comment 124
// /// Installs the selected skill subtree into `~/.agents/skills` (User) or `<workspace>/.agents/skills` (Workspace).
// @upstream-comment 125
// /// The user's and the workspace's skill policies (`[agents.skills.<name>]`).
// @upstream-comment 126
// /// Saves `map` into its scope's settings and tells the windows.
// @upstream-comment 127
// /// Workspace folders to scan for skills: the project root plus any multi-repo workspace members.
// @upstream-comment 128
// /// The skill policies a session of `project` (or global Settings without a project) resolves against.
// @upstream-comment 129
// /// Discovers every agent instruction file, path-scoped rule, and learned auto-memory note
// @upstream-comment 130
// /// with resolved modes and per-provider auto-memory statuses.
// @upstream-comment 131
// /// Sets how memory entry `id` runs in `scope` (`settings.toml` vs `.openidea/settings.toml`),
// @upstream-comment 132
// /// never modifying the file on disk.
// @upstream-comment 133
// /// Sets the cross-session auto-memory policy (`Inherit`, `ReadWrite`, `ReadOnly`, `Off`)
// @upstream-comment 134
// /// globally or for one `provider` in `scope`.
// @upstream-comment 135
// /// Creates a new instruction or path-scoped rule file on disk.
// @upstream-comment 136
// /// Promotes a learned auto-memory note into `<workspace>/AGENTS.md`.
// @upstream-comment 137
// /// Deletes a writable memory entry (learned auto-memory note or OpenIDEA shared memory file).
// @upstream-comment 138
// /// Clears local auto-memory files for `provider` (`claude`, `codex`, or `hermes`).
// @upstream-comment 139
// // A user server's saved values reach the session; the file keeps only the names.
// @upstream-comment 140
// // Remembered across restarts, and only for this project.
// @upstream-comment 141
// // Preserves existing SSH/remote indicators, browser settings, and GLAMOUR_STYLE.
// END UPSTREAM COMMENT AUDIT
