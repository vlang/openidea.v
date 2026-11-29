// Preserved comments from crates/ide-agent/src/lib.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module agentmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Coding agents (Claude Code, Codex, Gemini CLI…) driven over the Agent Client Protocol.
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! A task is one agent conversation, working in its own git worktree or in the project
// @upstream-comment 4
// //! checkout. Each task runs its agent's ACP server as a child process (newline-delimited
// @upstream-comment 5
// //! JSON-RPC over stdio), folds `session/update` notifications into a timeline, and streams
// @upstream-comment 6
// //! timeline and status changes to the subscribed window. Tasks are saved under the
// @upstream-comment 7
// //! project's store directory and survive restarts; the agent session is reloaded on the
// @upstream-comment 8
// //! next prompt when the agent supports `session/load`.
// @upstream-comment 9
// /// Resolves agent `id`'s interactive sign-in command without an open project.
// @upstream-comment 10
// /// Queries Copilot's default CLI sign-in status alongside authenticated `gh` accounts.
// @upstream-comment 11
// /// Receives the events of one project's tasks.
// @upstream-comment 12
// /// Returns the active command execution security policy for the project.
// @upstream-comment 13
// /// Returns the user's choice of the approvals new tasks start with.
// @upstream-comment 14
// /// Returns the roots of the project's workspace an agent may work in: the project and the
// @upstream-comment 15
// /// attached projects the user trusts.
// @upstream-comment 16
// /// Returns the project's git executable (`None`: the default), which the tasks' git runs.
// @upstream-comment 17
// /// Whether the project's Git integration is on (Settings › Version Control › Git).
// @upstream-comment 18
// /// Returns the user's transient network retry window and cold-reopen recovery policy.
// @upstream-comment 19
// /// Entry changes are batched for this long before they are sent.
// @upstream-comment 20
// /// A save asked for with `persist_soon` waits this long for others to join it.
// @upstream-comment 21
// /// Updates that arrive this late after `session/load` returns are still replayed history.
// @upstream-comment 22
// /// Notifications are delivered on their own thread: the last `session/update`s of a turn
// @upstream-comment 23
// /// can trail its `session/prompt` response by this much.
// @upstream-comment 24
// /// An agent idle this long after its turn is stopped when it can reload its session
// @upstream-comment 25
// /// (`session/load`): the next message starts it again where it left off.
// @upstream-comment 26
// /// Updates of a session's state rather than its conversation.
// @upstream-comment 27
// /// A native agent's own update: it is about to retry a failed API request (see [`AgentRetry`]).
// @upstream-comment 28
// /// A native agent's own update: the usage limits of its account (see [`AgentLimit`]).
// @upstream-comment 29
// /// A native agent's own update: the background tasks its session runs
// @upstream-comment 30
// /// (see [`TaskState::background_tasks`]).
// @upstream-comment 31
// /// A native agent's diagnostic, including warnings emitted before a session exists.
// @upstream-comment 32
// /// Referenced files up to this size are embedded in the prompt (when the agent takes it).
// @upstream-comment 33
// /// How long a probe waits for the agent to answer `initialize`.
// @upstream-comment 34
// /// How long deleting a task waits for its agent to exit before removing the worktree.
// @upstream-comment 35
// /// Change lists can each open several Git pipes; leave room for interactive VCS operations.
// @upstream-comment 36
// /// The agent tasks of one project.
// @upstream-comment 37
// /// One `<task id>.json` per task.
// @upstream-comment 38
// /// Parent of the tasks' worktrees.
// @upstream-comment 39
// /// Settings each agent offered last time (shared by all projects), and its commands per project.
// @upstream-comment 40
// /// Shared by every project/window on this backend.
// @upstream-comment 41
// /// User-defined agents, one `<id>.toml` each (`name`, `command`, `args`, `env`).
// @upstream-comment 42
// /// The user's home: its `.claude` holds their own skills and commands.
// @upstream-comment 43
// /// Where the values of the agent files' environment variables are kept; without it they stay in the files.
// @upstream-comment 44
// /// Keeps the values of agent files' environment variables (`agent/<id>/env/<name>`) out of
// @upstream-comment 45
// /// the files, which keep only the names; the app keeps them in the OS credential store.
// @upstream-comment 46
// /// The keys that start with `prefix`.
// @upstream-comment 47
// /// Starts the ACP server of a provider in a directory, speaking to `client`.
// @upstream-comment 48
// /// Returns the configured MCP servers (User and Workspace) for this project.
// @upstream-comment 49
// /// Returns the executable of the running built-in MCP server, if any.
// @upstream-comment 50
// /// The `[agents.skills.<name>]` policies a session resolves against: the user's (global
// @upstream-comment 51
// /// `settings.toml`), the workspace's (`.openidea/settings.toml`), and whether the workspace
// @upstream-comment 52
// /// is trusted (an untrusted one can only turn skills off).
// @upstream-comment 53
// /// All workspace folders (the project root plus any multi-repo workspace members).
// @upstream-comment 54
// /// Validated `<dir>` folders contributed by live OpenIDEA plugins (`[[contributes.skills]]`).
// @upstream-comment 55
// /// Returns the skill policies for this project.
// @upstream-comment 56
// /// Returns the memory policies for this project.
// @upstream-comment 57
// /// Last probe of each provider.
// @upstream-comment 58
// /// `type: "terminal"` login arguments reported during `initialize`, by provider id.
// @upstream-comment 59
// /// Copilot CLI installs where `--headless` failed and fell back to `--acp`.
// @upstream-comment 60
// /// [`IDLE_RELEASE`], in milliseconds (shorter in tests).
// @upstream-comment 61
// /// Monotonic id for [`AgentEvent::Attention`] episodes.
// @upstream-comment 62
// /// Bumped on every [`AgentManager::shutdown`]: in-flight turns, session opens,
// @upstream-comment 63
// /// permissions, notifications and delayed saves started before a shutdown check
// @upstream-comment 64
// /// their captured epoch and exit quietly instead of failing the task or overwriting
// @upstream-comment 65
// /// what shutdown persisted.
// @upstream-comment 66
// /// What an agent offered, for the New Task page.
// @upstream-comment 67
// /// By project root: skills and custom commands differ per project.
// @upstream-comment 68
// /// Model catalogs by project root, valid for the launch context they were read with.
// @upstream-comment 69
// /// The workspace roots offered to a session besides its own directory and project, for an
// @upstream-comment 70
// /// agent that takes them (`sessionCapabilities.additionalDirectories`).
// @upstream-comment 71
// /// The MCP servers passed to a session, and the names of the ones off for it.
// @upstream-comment 72
// // Model-specific options are offered separately, never as provider-wide defaults.
// @upstream-comment 73
// /// The commands the agent offered last time in this project.
// @upstream-comment 74
// /// Keeps the commands a session offered and the effort levels it reported for `model`, the
// @upstream-comment 75
// /// only model whose levels it describes.
// @upstream-comment 76
// // Discovery reads one model's options; a session on another model reports that model's.
// @upstream-comment 77
// // Restore each option's agent default so a session's manual overrides never pollute the catalog.
// @upstream-comment 78
// /// Settings the user chose, re-applied to every new or reloaded session.
// @upstream-comment 79
// /// Pending model option id in task files saved before pending settings were stored separately.
// @upstream-comment 80
// /// In the project's own checkout: files already changed when the task started.
// @upstream-comment 81
// /// The folder (in the task store) with copies of the `before` files, for rolling back.
// @upstream-comment 82
// /// In the project's own checkout, where the user and other tasks change files too: the
// @upstream-comment 83
// /// files that changed while one of this task's turns ran, the only ones its changes list.
// @upstream-comment 84
// /// `None` for a worktree task, and a task saved before these were recorded.
// @upstream-comment 85
// /// The checkout as the last turn started, in task files saved before every turn's was kept.
// @upstream-comment 86
// /// The checkout as each turn of the conversation started (by turn, `None` where it wasn't
// @upstream-comment 87
// /// recorded), the copies in the store's `<id>.turn` folder.
// @upstream-comment 88
// /// Turns to drop from the session once it is loaded (a fork of an earlier point).
// @upstream-comment 89
// /// The user named the task: its agent's own title updates no longer replace it.
// @upstream-comment 90
// /// [`NewAgentTask::ephemeral`]: the task file is never written, and new sessions ask the
// @upstream-comment 91
// /// agent not to save their history.
// @upstream-comment 92
// /// Start the first session as a fork of a recorded native one (once).
// @upstream-comment 93
// /// A task file with its history left unread: what is decoded for every task at startup.
// @upstream-comment 94
// /// The history in a task file, the rest left unread.
// @upstream-comment 95
// /// The length of a JSON array, its items skipped.
// @upstream-comment 96
// /// A task file without its history (empty in the result), and how many entries its
// @upstream-comment 97
// /// conversation has.
// @upstream-comment 98
// /// The history saved in the task file at `path`.
// @upstream-comment 99
// /// A session to start as a fork of the recorded one: its source, and the id the host
// @upstream-comment 100
// /// chooses for the fork (claude); codex assigns its own.
// @upstream-comment 101
// /// A canonical lowercase UUID, the only session id shape either native agent writes.
// @upstream-comment 102
// /// Native Codex intent, including when this model cannot expose a Fast control.
// @upstream-comment 103
// /// The changed files of a checkout, stamped.
// @upstream-comment 104
// /// Holds `TaskState::busy` for the duration of an operation so concurrent prompts or rollbacks
// @upstream-comment 105
// /// wait until it finishes.
// @upstream-comment 106
// /// A task's conversation and the checkout as each of its turns started.
// @upstream-comment 107
// /// See `TaskFile::turns`.
// @upstream-comment 108
// /// The task file's conversation couldn't be read: the task shows an empty one, and saving
// @upstream-comment 109
// /// it is refused so the file keeps what it has.
// @upstream-comment 110
// // Saved with the last turn's only: the turns before it have none.
// @upstream-comment 111
// /// The history saved in the task file at `path`, settled: the agent that was running
// @upstream-comment 112
// /// when it was saved did not survive the restart.
// @upstream-comment 113
// /// A task's [`History`], read from its file the first time anything needs it: most tasks of
// @upstream-comment 114
// /// a project aren't opened between two starts, and their conversations are most of what the
// @upstream-comment 115
// /// task store holds.
// @upstream-comment 116
// /// The task file, for a history not read yet.
// @upstream-comment 117
// /// Whether the history is already loaded in memory.
// @upstream-comment 118
// /// The conversation and its turns' checkouts, read from the task file on first use.
// @upstream-comment 119
// /// See `TaskFile::touched`.
// @upstream-comment 120
// /// The user named the task; see `TaskFile::title_renamed`.
// @upstream-comment 121
// /// [`NewAgentTask::ephemeral`].
// @upstream-comment 122
// /// See `TaskFile::pending_native_fork`: cleared once a session is established.
// @upstream-comment 123
// /// A turn is running or about to (prompts arriving now are queued).
// @upstream-comment 124
// /// Prompt handed to a spawned `run()` before `show_prompt` has appended it to `entries`,
// @upstream-comment 125
// /// so a shutdown landing in between still preserves it.
// @upstream-comment 126
// /// Background tasks the agent reported as running (`run_in_background` commands and
// @upstream-comment 127
// /// the like), as it sent them: unlike a turn they outlive it, so an idle release
// @upstream-comment 128
// /// waits for the last one. A (re)started process runs nothing yet.
// @upstream-comment 129
// /// Shell commands the user ran with `!` since the last prompt, as the text block that
// @upstream-comment 130
// /// goes ahead of the next one.
// @upstream-comment 131
// /// A running agent and its session.
// @upstream-comment 132
// /// `promptCapabilities.embeddedContext`: referenced files are sent with their text.
// @upstream-comment 133
// /// `session/load`: the process can be stopped between turns and the session reloaded.
// @upstream-comment 134
// /// Peer currently running `open_session` before it is published to `live`, so `kill()`
// @upstream-comment 135
// /// can terminate it immediately during shutdown, archive or delete.
// @upstream-comment 136
// /// Serializes starting the agent.
// @upstream-comment 137
// /// Serializes replies from multiple windows to the same async question.
// @upstream-comment 138
// /// Unanswered permission requests: where to send the chosen option id.
// @upstream-comment 139
// /// Set while `session/load` replays the session's history.
// @upstream-comment 140
// /// The task has a session but none of its history (an imported session): the next load's
// @upstream-comment 141
// /// replay becomes the task's history instead of being dropped.
// @upstream-comment 142
// /// The saved session failed to load and the user was told: the next start opens a new one.
// @upstream-comment 143
// /// The current turn is being cancelled to send the first queued message right away.
// @upstream-comment 144
// /// The user stopped the current turn. A stop that reaches the agent before it took the
// @upstream-comment 145
// /// prompt can be ignored, so it is sent again once the turn shows signs of life.
// @upstream-comment 146
// /// Set when the user explicitly clicked Stop (rather than steering/shutting down), so an
// @upstream-comment 147
// /// active turn or network retry wait settles to plain `Ready` instead of `Failed`/`Interrupted`.
// @upstream-comment 148
// /// One-shot flag armed from the Close/Quit guard dialog so `finish_shutdown` records
// @upstream-comment 149
// /// `auto_resume_once: true` on the interrupted task.
// @upstream-comment 150
// /// Wakes `wait_for_network` immediately for an explicit user "Resume Now".
// @upstream-comment 151
// /// Notified on browser `online`, explicit Stop, Resume Now, or recovery window edits.
// @upstream-comment 152
// /// Sliding-window timestamps of automatic resumes to guard against crash/retry loops.
// @upstream-comment 153
// /// The agent reported something for the current turn.
// @upstream-comment 154
// /// Turns sent so far: an idle release scheduled before the latest one is void.
// @upstream-comment 155
// /// Bumped when the agent's last background task finishes: an idle release scheduled
// @upstream-comment 156
// /// before that is void, the usual delay starts over from the report.
// @upstream-comment 157
// /// Turned on when per-session MCP overrides changed while a turn was busy; dropped once idle.
// @upstream-comment 158
// /// Turned on when per-session skill overrides changed while a turn was busy; dropped once idle.
// @upstream-comment 159
// /// Turned on when per-session memory overrides changed while a turn was busy; dropped once idle.
// @upstream-comment 160
// /// Settings already sent this session (`(option, value)`), so a refusal is not retried.
// @upstream-comment 161
// /// What was last sent of the entries that stream, so the next flush sends the rest.
// @upstream-comment 162
// /// Saves asked for (see `persist`); the file holds those up to `file.saved`.
// @upstream-comment 163
// /// Held while the file is written, so saves land in order and none follows a delete.
// @upstream-comment 164
// /// What the task's file on disk holds.
// @upstream-comment 165
// /// Set by `delete`: nothing is written any more.
// @upstream-comment 166
// /// The saves asked for that the file holds.
// @upstream-comment 167
// /// Loads the project's saved tasks. Spawned work runs on `runtime`.
// @upstream-comment 168
// // Only the task's own fields: its conversation is read when something needs it.
// @upstream-comment 169
// // The agent process did not survive the restart: whatever was in flight is over.
// @upstream-comment 170
// // What an archived task's agent offered is only a cache, and a long list
// @upstream-comment 171
// // repeated in every archived task: its next session reports its own.
// @upstream-comment 172
// /// Routes events to `sink`, replacing only the sink `subscriber` (a view of the project) had;
// @upstream-comment 173
// /// returns every task.
// @upstream-comment 174
// /// A closed view releases its sink, never the task or its agent process.
// @upstream-comment 175
// /// Sets the callback used to read the active command execution security policy.
// @upstream-comment 176
// /// Sets the callback that reads which approvals new tasks start with.
// @upstream-comment 177
// /// Sets the callback that reads session recovery and transient network retry settings.
// @upstream-comment 178
// /// Unique identifier for this `AgentManager` process incarnation.
// @upstream-comment 179
// /// Sets the callback that lists the workspace roots offered to agents besides a task's own.
// @upstream-comment 180
// /// Sets the callback that reads the project's git executable.
// @upstream-comment 181
// /// Sets the callback that tells whether Git integration is on; off, tasks run no git.
// @upstream-comment 182
// /// Directory holding linked Git worktrees created for agent tasks of this project.
// @upstream-comment 183
// /// The agents (custom ones re-read), whether each is installed, and what they offered last time.
// @upstream-comment 184
// /// Resolves the interactive sign-in command for agent `id`.
// @upstream-comment 185
// /// Queries Copilot's default CLI sign-in status alongside authenticated `gh` accounts.
// @upstream-comment 186
// /// Overrides built-in `id`'s command with `command` (the driver and arguments stay
// @upstream-comment 187
// /// the built-in's) through its agent file, or returns it to auto-detection with `None`.
// @upstream-comment 188
// /// Sets the extra arguments of a directly launched built-in ACP agent; empty resets them.
// @upstream-comment 189
// /// Sets the environment variables built-in `id` starts with; empty clears them.
// @upstream-comment 190
// /// Saves a new custom ACP agent through its agent file.
// @upstream-comment 191
// /// Removes a custom agent's file (registry installs go through `registry_remove`).
// @upstream-comment 192
// /// Imports a JetBrains `acp.json` file's `agent_servers` entries as custom agents.
// @upstream-comment 193
// /// Re-reads configured/installed agents, drops cached probes, and notifies subscribers.
// @upstream-comment 194
// /// Provides the user and workspace MCP servers configured in settings.
// @upstream-comment 195
// /// Provides the executable of the running built-in MCP server for this host.
// @upstream-comment 196
// /// Provides the user and workspace skill policies and the workspace's trust.
// @upstream-comment 197
// /// Provides the user and workspace memory policies and the workspace's trust.
// @upstream-comment 198
// /// The slash commands to complete for `provider`, in `task`'s directory or (without one)
// @upstream-comment 199
// /// in the project: what the agent offered last time there, unadvertised builtins,
// @upstream-comment 200
// /// for Claude Code the skills and custom commands on disk it has not listed (for
// @upstream-comment 201
// /// Hermes, its profile's skills), and the skills hub's active skills for every agent.
// @upstream-comment 202
// // A task without a session's list yet (archived, or just unarchived) offers
// @upstream-comment 203
// // what its agent offered last time in the project.
// @upstream-comment 204
// // Commands the agent implements itself and never lists (its CLI builtins):
// @upstream-comment 205
// // merged without duplicating what `availableCommands` or the disk offer.
// @upstream-comment 206
// // The hub's active skills complete on every agent; its `off` ones drop out here
// @upstream-comment 207
// // (including entries `offered` already held), which is all the enforcement an ACP agent gets.
// @upstream-comment 208
// /// The task to resolve skills for, when the commands are for one and its provider matches.
// @upstream-comment 209
// /// The entries of the task's conversation, or of its subagent `subagent`'s.
// @upstream-comment 210
// /// Session ids the tasks already hold (native drivers reuse the CLI's own id).
// @upstream-comment 211
// /// Sessions of this project on this machine that no task holds yet, newest first. Reads
// @upstream-comment 212
// /// transcripts from disk: call it off the UI and command threads.
// @upstream-comment 213
// /// Imports an external session as a task, loading it in the background to show its history (#312).
// @upstream-comment 214
// /// Forks a recorded external session into a new task: its first turn continues the
// @upstream-comment 215
// /// recording as the agent's own fork, under an id the host chooses. The session must
// @upstream-comment 216
// /// belong to this project and have been recorded in `cwd`.
// @upstream-comment 217
// // The host names the fork's session id for claude; codex assigns its own.
// @upstream-comment 218
// // Loading the session replays its history into the task, so it shows before a first message.
// @upstream-comment 219
// /// Creates the task (and its worktree) and sends `req.prompt` as its first message, unless
// @upstream-comment 220
// /// `req.idle`.
// @upstream-comment 221
// // The UI offers worktrees for git projects only; state it when it isn't one.
// @upstream-comment 222
// // Until the session reports its own, show what the agent offered last time with the choices applied.
// @upstream-comment 223
// // Copies of the files the user had changed already, for rolling back the task's changes to them.
// @upstream-comment 224
// /// Sends a message. While the agent works it is queued, or with `now` the current turn
// @upstream-comment 225
// /// is cancelled and the message goes next.
// @upstream-comment 226
// // An agent that takes messages mid-turn gets it right away.
// @upstream-comment 227
// /// Runs `command` (a composer line starting with `!`) in the task's folder with the user's
// @upstream-comment 228
// /// shell, without starting a turn: it shows as one entry with its output and exit code,
// @upstream-comment 229
// /// and goes to the agent with the next message.
// @upstream-comment 230
// /// Drops a queued message.
// @upstream-comment 231
// /// Sends queued message `queued` now: into the running turn when the agent takes
// @upstream-comment 232
// /// messages mid-turn, else next, cancelling the current turn if there is one.
// @upstream-comment 233
// // Out of the queue while it is steered, so the turn ending meanwhile doesn't send it twice.
// @upstream-comment 234
// // The turn ended while steering was tried: nothing is left to interrupt.
// @upstream-comment 235
// /// Changes a session setting (model, mode…): right away when the agent runs, else when it next starts.
// @upstream-comment 236
// // Cursor's `session/set_config_option` (Fast, effort) can take seconds. Show the
// @upstream-comment 237
// // choice first so the switch and slider move immediately.
// @upstream-comment 238
// // The task's copy holds its model's per-model options unless a model switch the agent
// @upstream-comment 239
// // never reported dropped them: caching that copy would erase the model's known levels.
// @upstream-comment 240
// // Another selection may have superseded this discovery while it was waiting.
// @upstream-comment 241
// // Old model controls were removed above, so these came from an update
// @upstream-comment 242
// // that preceded the response.
// @upstream-comment 243
// /// Copies the task's conversation into a new task in the same directory, up to its
// @upstream-comment 244
// /// first `turns` turns (all of them when `None`). The copy loads its own session on
// @upstream-comment 245
// /// its first message.
// @upstream-comment 246
// // The copies are the source's: the fork's turns are recorded as it runs them.
// @upstream-comment 247
// // Copying may have started the source's agent: it stops again once idle.
// @upstream-comment 248
// /// Drops the task's turns after its first `turns`, in the agent's session and in the
// @upstream-comment 249
// /// conversation; returns the message that started the first dropped turn. With `files`,
// @upstream-comment 250
// /// the files the dropped turns changed go back as they were when the first of them
// @upstream-comment 251
// /// started; otherwise they stay as they are.
// @upstream-comment 252
// // Read and checked before anything changes: a file that can't go back stops it all.
// @upstream-comment 253
// // Dropping every turn starts the conversation over, which needs no agent-side
// @upstream-comment 254
// // rewind — and some agents cannot rewind past their first turn (a resumed
// @upstream-comment 255
// // Claude Code session). A fresh session avoids both.
// @upstream-comment 256
// // The fresh session reports its own usage; nothing carries over.
// @upstream-comment 257
// // Undoing may have started the agent: it stops again once idle.
// @upstream-comment 258
// /// What `provider` reports about itself, from `initialize` alone: no session is opened,
// @upstream-comment 259
// /// so no MCP server, hook or sign-in runs. A successful answer is remembered until
// @upstream-comment 260
// /// `refresh`; a failed one is not, so a transient startup failure (a CLI updating itself,
// @upstream-comment 261
// /// a busy machine) is retried on the next call instead of being shown for the rest of
// @upstream-comment 262
// /// the session.
// @upstream-comment 263
// /// Stops the current turn (`session/cancel`); pending permission requests are cancelled.
// @upstream-comment 264
// /// Queued messages stay queued. With `subagent`, stops only that subagent's work.
// @upstream-comment 265
// /// Resumes an interrupted task with a continuation turn (or immediately wakes a task
// @upstream-comment 266
// /// waiting in the transient network outage loop).
// @upstream-comment 267
// /// Resumes every currently interrupted task and returns their IDs.
// @upstream-comment 268
// /// Clears a task's interrupted state without sending a continuation prompt.
// @upstream-comment 269
// /// Marks a task as read (`unread = false`) when the user opens or focuses it.
// @upstream-comment 270
// /// Overrides the recovery / network auto-retry window (`None` = global default,
// @upstream-comment 271
// /// `Some(0)` = Off / Ask, `Some(m)` = `m` minutes) for task `id`.
// @upstream-comment 272
// /// Arms or clears the one-shot auto-resume flag on active/interrupted tasks before
// @upstream-comment 273
// /// closing the project window or quitting OpenIDEA.
// @upstream-comment 274
// /// Wakes any task waiting in the transient network outage retry loop (e.g. when the
// @upstream-comment 275
// /// frontend receives a browser `online` event) so reachability is probed immediately.
// @upstream-comment 276
// /// Reconciles interrupted tasks once per `AgentManager` incarnation according to the
// @upstream-comment 277
// /// user's recovery policy and safety guardrails, returning what was auto-resumed vs left
// @upstream-comment 278
// /// waiting for manual confirmation.
// @upstream-comment 279
// /// Stops background task `background` of task `id`.
// @upstream-comment 280
// /// Answers permission request `permission` with option `option` (`None` cancels it).
// @upstream-comment 281
// /// Replies to a non-blocking question without interrupting the agent's current turn.
// @upstream-comment 282
// /// Stops the agent and moves the task to Archived; its worktree stays.
// @upstream-comment 283
// // Not kept while archived; see `AgentManager::new`.
// @upstream-comment 284
// /// Returns an archived task to the active list without starting the agent.
// @upstream-comment 285
// /// Renames the task; the agent's own later title updates keep the user's choice.
// @upstream-comment 286
// /// Forgets the task; with `remove_worktree` also deletes its worktree (the branch stays).
// @upstream-comment 287
// // A copy of the task (a fork) may work in the same worktree.
// @upstream-comment 288
// // The list drops the task now; removing a large worktree's folder can take a while.
// @upstream-comment 289
// // On Windows the agent's processes lock the folder (their working directory,
// @upstream-comment 290
// // open files) until they have exited.
// @upstream-comment 291
// /// Files the task changed since it started.
// @upstream-comment 292
// /// The task's uncommitted changes and, for a worktree task, the commits made since it
// @upstream-comment 293
// /// started (newest first). Both are read against the same `HEAD`.
// @upstream-comment 294
// /// The files the task's last turn changed, against the checkout as it started (while a
// @upstream-comment 295
// /// turn runs: that turn's so far). None before the task's first turn.
// @upstream-comment 296
// /// Content of `path` (in the task's directory) as `view` compares it: when the task
// @upstream-comment 297
// /// started, in `HEAD`, or when the last turn started.
// @upstream-comment 298
// /// What rolling the task's files back to the start of its turn `turn` writes.
// @upstream-comment 299
// // The task's own start is the first turn's.
// @upstream-comment 300
// // In the project's own checkout, only files the rolled-back turns changed are put back.
// @upstream-comment 301
// /// Writes what `plan_rewind` planned on the blocking VCS pool and computes any `before`
// @upstream-comment 302
// /// restamps off-lock.
// @upstream-comment 303
// /// Drops the records of the turns from `turn` on and applies any restamps to `before`.
// @upstream-comment 304
// /// Rollback: puts the task's changed files among `rel_paths` (all with `None`) back as
// @upstream-comment 305
// /// `view` compares them: as they were when it started, as they are in `HEAD`, or as they
// @upstream-comment 306
// /// were when its last turn started.
// @upstream-comment 307
// // A rename goes back to its old path too; the new one is taken away first, so a
// @upstream-comment 308
// // case-only rename on a case-insensitive disk ends as the old file.
// @upstream-comment 309
// // Back to the user's own edits: not a change of the task any more.
// @upstream-comment 310
// // Rolled back further than the last turn: what it changed there is gone, not the turn's to list.
// @upstream-comment 311
// /// Puts the last turn's changed files among `rel_paths` (all with `None`) back as they
// @upstream-comment 312
// /// were when it started.
// @upstream-comment 313
// // Back to the user's own edits from before the task: not a change of the task.
// @upstream-comment 314
// /// Accept: copies the task's changed files among `rel_paths` (all with `None`) from its
// @upstream-comment 315
// /// worktree into the local checkout, uncommitted, for the user to review and commit.
// @upstream-comment 316
// /// Files the checkout changed itself are left alone and reported. Only worktree tasks
// @upstream-comment 317
// /// have anything to accept.
// @upstream-comment 318
// /// Updates per-session MCP server enable/disable overrides (`server_name` -> `enabled`).
// @upstream-comment 319
// /// When the task is idle and holds a resumable live session without running background tasks,
// @upstream-comment 320
// /// stops the idle process so the next turn reloads the session with the updated MCP servers;
// @upstream-comment 321
// /// when busy, schedules the reload for as soon as the turn finishes.
// @upstream-comment 322
// /// Sets the session's skill modes; like MCP overrides, a change reaches the agent when
// @upstream-comment 323
// /// its idle session is recycled and the next turn starts fresh.
// @upstream-comment 324
// /// Sets the session's memory overrides (auto-memory mode and per-entry modes); like MCP
// @upstream-comment 325
// /// and skill overrides, an idle resumable session recycles so the next turn starts with
// @upstream-comment 326
// /// the updated delivery.
// @upstream-comment 327
// /// Recycles idle resumable live sessions (or schedules reload after the running turn) when
// @upstream-comment 328
// /// global, workspace, or built-in IDE MCP server settings change.
// @upstream-comment 329
// /// Stops sending events to UI sinks (project closing).
// @upstream-comment 330
// /// Stops every agent (project closed or trust revoked).
// @upstream-comment 331
// /// Stops every agent and records `reason` on any turn that was still in flight.
// @upstream-comment 332
// /// The skills offered in this project: every discovery resolved against the policies
// @upstream-comment 333
// /// and the task's overrides.
// @upstream-comment 334
// /// Stages the session's skills into the task's farm and reports what its CLI takes.
// @upstream-comment 335
// /// Nothing staged for an ACP agent (its `/` menu is filtered instead), and a failed
// @upstream-comment 336
// /// stage (locked files, full disk) runs the session without the farm.
// @upstream-comment 337
// /// Resolves and stages the session's memory delivery (`_meta.openidea.memory`).
// @upstream-comment 338
// /// A task whose conversation is at hand (a new task, a copy).
// @upstream-comment 339
// /// A task read from the store without its conversation (`head`, see [`read_head`]): the
// @upstream-comment 340
// /// conversation is read from `path` once something needs it.
// @upstream-comment 341
// /// The task from the parts of `file` other than its history, which `history` holds.
// @upstream-comment 342
// /// The files already changed when the task started, and the files its turns changed.
// @upstream-comment 343
// /// Where the copies of the files already changed as the turns started are kept.
// @upstream-comment 344
// /// The checkout as the last turn started, with the folder of its copies.
// @upstream-comment 345
// /// Records the checkout as a turn starts (its message shown): what the turn's changes are
// @upstream-comment 346
// /// compared with, and what rolling back to its message puts back.
// @upstream-comment 347
// /// Records the files that changed in the checkout while the turn ran: the turn's, and in
// @upstream-comment 348
// /// the project's own checkout also the task's.
// @upstream-comment 349
// /// Takes the item and, for Send now, claims an idle turn under the same lock.
// @upstream-comment 350
// /// Shows (or clears) the agent's pending retry; emitted only when it changes.
// @upstream-comment 351
// /// Keeps the agent's background tasks that outlive its turn. Returns whether the last
// @upstream-comment 352
// /// one just finished, so the idle release starts over from this report.
// @upstream-comment 353
// // Void a release scheduled while the tasks still ran: it would stop the
// @upstream-comment 354
// // agent sooner than the usual delay after this one.
// @upstream-comment 355
// // Saved first: whoever reacts to the status change finds it on disk.
// @upstream-comment 356
// /// Like [`Self::set_status`], but drops the update if `shutdown()` ran since `epoch`.
// @upstream-comment 357
// // Saved first: whoever reacts to the status change finds it on disk.
// @upstream-comment 358
// /// `Running` again after the agent started or a request was answered: the turn's next stop
// @upstream-comment 359
// /// saves what changed, and the turn start saved the message that began it.
// @upstream-comment 360
// /// After NeedsInput + optional auto-approve: notify only when the user must still answer.
// @upstream-comment 361
// // One lock at a time: `approve_pending` takes state then permissions, so holding the
// @upstream-comment 362
// // permissions guard (a temporary that lives to the end of the statement) while taking
// @upstream-comment 363
// // state could deadlock against it.
// @upstream-comment 364
// /// Writes the task file, with everything changed so far, before it returns.
// @upstream-comment 365
// /// Has the task file written within `SAVE_DELAY`, once for every change asked for by then:
// @upstream-comment 366
// /// for what the next `persist` (the turn's next stop, shutdown) saves anyway, and a crash
// @upstream-comment 367
// /// before it costs at most what changed in this window.
// @upstream-comment 368
// /// Writes the file unless it holds every save asked for. The state is locked only to copy
// @upstream-comment 369
// /// it: turning a long transcript into JSON and writing it is no reader's wait.
// @upstream-comment 370
// // Held from the copy to the rename, so saves land in order and none follows a delete.
// @upstream-comment 371
// // Read before the copy: whatever was asked for up to now is in it.
// @upstream-comment 372
// // A throwaway task is never written: one its caller couldn't delete (a window closed
// @upstream-comment 373
// // while it ran) is gone after a restart.
// @upstream-comment 374
// /// Settles any turn interrupted by `shutdown()` and flushes unsaved state without
// @upstream-comment 375
// /// rewriting untouched or archived tasks.
// @upstream-comment 376
// /// Folds an update made here (not by the agent) into the main conversation.
// @upstream-comment 377
// /// Removes the task's own entries and returns them.
// @upstream-comment 378
// /// Runs `prompt`, then the queued messages, until the queue is empty, a turn fails, or
// @upstream-comment 379
// /// the user stops one. The caller set `busy`.
// @upstream-comment 380
// // The message shows before the checkout is recorded, which can take a while in a large repository.
// @upstream-comment 381
// // Kill any broken child session before waiting for network to return.
// @upstream-comment 382
// // Ensure status shows Running while holding the outage retry state.
// @upstream-comment 383
// /// Drops an idle resumable live session so the next turn reloads it.
// @upstream-comment 384
// // A prompt starting during the switch must not grab the peer we're about to recycle.
// @upstream-comment 385
// // Catalog discovery never owns the chat session. Let a newer model choice supersede it.
// @upstream-comment 386
// /// Stops the agent's process once the task has stayed idle for [`IDLE_RELEASE`], so
// @upstream-comment 387
// /// finished tasks don't keep an agent (and what it started) running. Only an agent that
// @upstream-comment 388
// /// reloads its session: the next message starts it again with the conversation intact.
// @upstream-comment 389
// /// A turn's background tasks outlive it: the release waits for the last one, and the
// @upstream-comment 390
// /// delay runs again once the agent reports it done.
// @upstream-comment 391
// // Stopping now would orphan what the agent still runs in the background: its
// @upstream-comment 392
// // result would never reach the conversation. Wait for the last task; when it
// @upstream-comment 393
// // is done, its report voids this schedule and starts the delay over.
// @upstream-comment 394
// /// Ends a turn that failed: nothing it started stays open.
// @upstream-comment 395
// // The next message starts the agent again (loading the session): what failed may
// @upstream-comment 396
// // be fixed outside it meanwhile (signed in, updated, another model chosen).
// @upstream-comment 397
// /// Adds `prompt` to the running turn when the agent takes that; gives it back otherwise.
// @upstream-comment 398
// // `_session/steering` answers with an outcome: only `injected` joined the turn
// @upstream-comment 399
// // (`promptRequired`: no turn is running any more).
// @upstream-comment 400
// // The turn ended meanwhile: the message waits for the next one instead.
// @upstream-comment 401
// /// Adds the user's message to the conversation and shows the task starting.
// @upstream-comment 402
// // Launching the agent can take a while (`npx` fetches its adapter on first use).
// @upstream-comment 403
// /// Sends one prompt, starting the agent first if needed; returns the stop reason.
// @upstream-comment 404
// // Stopped while the agent started: the prompt is never sent.
// @upstream-comment 405
// /// The prompt as ACP content blocks for `live`'s agent.
// @upstream-comment 406
// /// What a failed request means for the user: signed out, out of quota, or the agent's message.
// @upstream-comment 407
// /// Runs `method` and, on an auth error, tries the agent's own ACP `authenticate` once before retrying.
// @upstream-comment 408
// // Speaks ACP v1 or v2, whichever the agent chooses; the task sees v1 either way.
// @upstream-comment 409
// // Agents that compare canonical paths fail in a symlinked directory (macOS `/tmp`).
// @upstream-comment 410
// // Restore intent even when the resumed model cannot expose the Fast control.
// @upstream-comment 411
// // The replay goes before what this turn already showed (the user's message).
// @upstream-comment 412
// // A failed load may still have replayed part of it.
// @upstream-comment 413
// // Not silently: a new session would lose the conversation and replace the saved id.
// @upstream-comment 414
// // A fork of an earlier point: the copied session still has the later turns.
// @upstream-comment 415
// // The session's settings, then the user's choices on top.
// @upstream-comment 416
// // A session that reports none keeps the last known ones, but what is set is unknown.
// @upstream-comment 417
// // Changing model can replace the effort / context-tier choices; validate those only afterwards.
// @upstream-comment 418
// // An option the session doesn't offer yet is set once it does (`apply_late_choices`).
// @upstream-comment 419
// // A displayed tier can be inherited. Preserve an explicit Fast/Standard choice
// @upstream-comment 420
// // even when it currently looks the same, so subsequent turns receive the override.
// @upstream-comment 421
// // The recorded session is forked (or the fork resumed): the one-shot intent is spent.
// @upstream-comment 422
// // The (re)started process runs nothing yet: whatever it reports next is all of it.
// @upstream-comment 423
// /// Sends the user's choices that the session offers only now: an option advertised
// @upstream-comment 424
// /// after the session started, or a value that appears once a model that has it runs.
// @upstream-comment 425
// // As in `set_config`: a copy without per-model options can't vouch for them.
// @upstream-comment 426
// /// A user-facing message for a failed request, with the agent's last stderr lines when it died.
// @upstream-comment 427
// /// Applies a `session/update` of session `session` (the task's, or one of its subagents').
// @upstream-comment 428
// // A subagent's title, settings and usage are its own, not the task's.
// @upstream-comment 429
// // The last one finished while the agent is up: the usual delay starts over.
// @upstream-comment 430
// // The agent's own title for the session replaces the first line of the prompt,
// @upstream-comment 431
// // unless the user named the task.
// @upstream-comment 432
// // Check and write under one lock: a rename landing between them would be lost.
// @upstream-comment 433
// // Session state (also while `session/load` replays history).
// @upstream-comment 434
// // The first sign that the agent took the prompt: a stop sent before it is repeated.
// @upstream-comment 435
// /// A user message of the adopted history: live turns show the user's own, so only a replay's count.
// @upstream-comment 436
// // The chunks of one message arrive in a row.
// @upstream-comment 437
// // Output again: the retried request went through.
// @upstream-comment 438
// // A subagent can start or finish after the turn that started it: nothing else saves it then.
// @upstream-comment 439
// /// Blocks the calling (blocking-pool) thread until the user answers.
// @upstream-comment 440
// // An agent that answers by index titles its request "Ask user N question(s)"; its
// @upstream-comment 441
// // first question says what it wants, as the Claude Code adapter titles its own.
// @upstream-comment 442
// // What the card names as the command: not for a request that grants more than running it.
// @upstream-comment 443
// // An agent that answers by index reads the answers beside the outcome, keyed by
// @upstream-comment 444
// // question index, with its Submit option chosen; anything less cancels the request.
// @upstream-comment 445
// /// A request from a subagent is answered in the task's conversation, named after the subagent.
// @upstream-comment 446
// /// An agent's form (`elicitation/create`): asked in the conversation like a permission
// @upstream-comment 447
// /// request, and answered with its values, declined or cancelled. Blocks like `ask_permission`.
// @upstream-comment 448
// /// Records the answer to the request at `entry`; the turn runs on once nothing else waits.
// @upstream-comment 449
// /// Saved before it returns, which is before the agent is told: a restart after that keeps the answer.
// @upstream-comment 450
// // A request with questions is never satisfied by a bypass: its Submit option
// @upstream-comment 451
// // would answer with no answers.
// @upstream-comment 452
// // Also before the turn has started; nothing to stop when idle.
// @upstream-comment 453
// /// Stops the agent; returns its connection, to wait for its process to exit.
// @upstream-comment 454
// /// Answers the agent's requests on behalf of one task.
// @upstream-comment 455
// /// Config replays belong to the candidate connection until its model and settings are confirmed.
// @upstream-comment 456
// /// The prompt trimmed, or `None` when there is nothing to send.
// @upstream-comment 457
// // Network approvals describe the host rather than approving command execution.
// @upstream-comment 458
// /// A command as a permission card shows it: the script of a `<shell> -c <script>` line.
// @upstream-comment 459
// /// The script of a `<shell> -c <quoted script>` command line, when the whole line is exactly that.
// @upstream-comment 460
// // Adjacent quoted words, e.g. 'a'\''b' or "a \"b\"".
// @upstream-comment 461
// /// The questions a permission request asks, and whether they answer by question index.
// @upstream-comment 462
// /// The Claude Code adapter carries them as `_meta.questions`, answered as the option id;
// @upstream-comment 463
// /// Qwen Code (ACP) as `_meta.qwenQuestions`, answered with `answers` keyed by index beside
// @upstream-comment 464
// /// the id of its Submit option.
// @upstream-comment 465
// /// ACP content blocks: the text, each file (embedded when its text is in `contents`, else
// @upstream-comment 466
// /// a `resource_link`), then the images.
// @upstream-comment 467
// /// The text of a referenced file, when it is a small UTF-8 file.
// @upstream-comment 468
// /// A task file from before a field existed, with that field's empty value.
// @upstream-comment 469
// /// Fills in what an entry saved by an earlier version leaves out.
// @upstream-comment 470
// /// Why a turn failed.
// @upstream-comment 471
// /// The usage limit was reached: `Some(when it resets, if known)`.
// @upstream-comment 472
// /// Failed due to a transient outbound network / transport error.
// @upstream-comment 473
// /// Whether `e` reports a usage or rate limit, and when it resets: as native agents report
// @upstream-comment 474
// /// it (`data.openidea.usageLimit.resetsAtMs`), or as ACP agents word it.
// @upstream-comment 475
// /// An error's message with the detail ACP agents put in `data` (`{"details": …}` or a string):
// @upstream-comment 476
// /// generic codes such as "Internal error" say nothing without it.
// @upstream-comment 477
// /// What the agent said it can do, and whether it takes embedded files.
// @upstream-comment 478
// /// The method that adds a message to the running turn: OpenIDEA's own, or the
// @upstream-comment 479
// /// `_session/steering` extension an agent advertises in the response's top-level `_meta`
// @upstream-comment 480
// /// (OMP).
// @upstream-comment 481
// /// The turns of a conversation: the user's messages that started one.
// @upstream-comment 482
// /// The MCP servers of a session, and the names of the ones off for it.
// @upstream-comment 483
// /// The driver a session's staged skills are staged for (`skills::stage` matches on it):
// @upstream-comment 484
// /// the native CLIs take the farm, everything else (an ACP agent) gets the `/` menu filter.
// @upstream-comment 485
// /// The session parameters `session/new`, `session/load` and `session/fork` share: the MCP
// @upstream-comment 486
// /// servers, and the ones off for this session, so an agent that also loads its own
// @upstream-comment 487
// /// configuration (Claude Code) can keep a same-named server of it off too — plus the
// @upstream-comment 488
// /// session's staged skills for the drivers that take them, and the workspace's other roots.
// @upstream-comment 489
// /// `_meta.openidea.ephemeral` of `session/new`: the native drivers start the session without
// @upstream-comment 490
// /// saving it (Claude Code `--no-session-persistence`, Codex `ephemeral` threads).
// @upstream-comment 491
// /// The retry a [`RETRY_UPDATE`] announces, timed from `now`.
// @upstream-comment 492
// /// Commands the agent implements on its own and never lists in `availableCommands`.
// @upstream-comment 493
// // Codex app-server has no command-list API, so the native adapter supplies its
// @upstream-comment 494
// // stable builtins and merges the session's dynamic skills separately.
// @upstream-comment 495
// // OpenCode ACP handles `/compact` via session.summarize but omits it from its command list.
// @upstream-comment 496
// /// `file://` URI of an absolute path, percent-encoded.
// @upstream-comment 497
// /// The title of a task: the first line of the prompt that says something. Text inside a code
// @upstream-comment 498
// /// fence (```` ```text ````) is pasted material, so a line outside the fences wins; a prompt
// @upstream-comment 499
// /// that is all one pasted block still names its task from inside it.
// @upstream-comment 500
// /// The user's home, for tools that keep state there (Codex sessions).
// @upstream-comment 501
// /// How many times each file was written, in test builds: lets a test count a task's saves.
// @upstream-comment 502
// /// [`blocking`] for work that runs git: the repositories it opens run the project's git.
// @upstream-comment 503
// /// Fails without running it while Git integration is off.
// @upstream-comment 504
// // Dropping the caller doesn't cancel a blocking job. Keep the slot with the work.
// @upstream-comment 505
// /// The name agents know the built-in server by (its tools are `mcp__OpenIDEA__…` in Claude Code).
// @upstream-comment 506
// /// What was sent of a streaming text: its first `bytes` (`utf16` UTF-16 units), hashed. The
// @upstream-comment 507
// /// text only grows while it streams; the hash tells one that went on from one that was replaced
// @upstream-comment 508
// /// (at its end or anywhere before) without keeping a copy of it.
// @upstream-comment 509
// /// `text` at `index` as sent after this, when it is this text with more at the end.
// @upstream-comment 510
// /// Whether `text` is exactly what was sent.
// @upstream-comment 511
// /// A running tool call as last sent: the entry without its output, and what was sent of that.
// @upstream-comment 512
// /// What each window was last sent of the entries that stream, so the next flush sends the rest.
// @upstream-comment 513
// /// The message each session streams now.
// @upstream-comment 514
// /// The tool calls still running, by session and entry index.
// @upstream-comment 515
// /// The event that brings the UI's copy of entry `i` up to date: only the new text when
// @upstream-comment 516
// /// it extends the message (or the tool output) last sent, else the whole entry; `None`
// @upstream-comment 517
// /// when the UI's copy of a tool already is the entry.
// @upstream-comment 518
// /// [`entry_event`] for a tool call: the output it grew by while the rest of it is unchanged.
// @upstream-comment 519
// /// Registers an opening peer on `task.connecting_peer` so `kill()` can terminate it
// @upstream-comment 520
// /// mid-handshake, and kills it on early error return.
// @upstream-comment 521
// /// Hands ownership to `ensure_session`, which clears `connecting_peer` right after
// @upstream-comment 522
// /// publishing `live` so there is no gap where `kill()` could miss the peer.
// @upstream-comment 523
// /// Keeps `task.usage.size` aligned with the active model and `context_tier` when pricing
// @upstream-comment 524
// /// metadata reports the selected tier's token limit.
// END UPSTREAM COMMENT AUDIT
