// Preserved comments from crates/ide-host/src/plugins/api.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module pluginapi

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! [`HostApi`] for one plugin's code: what its imports reach in the IDE.
// @upstream-comment 2
// //! Capabilities were checked by the runtime before any of this runs.
// @upstream-comment 3
// /// Largest storage of one plugin (keys + values).
// @upstream-comment 4
// /// Most status bar items per plugin.
// @upstream-comment 5
// /// Most diff text of a pending commit, all files together.
// @upstream-comment 6
// /// How long a window may take to describe its pending commit (it saves editors first).
// @upstream-comment 7
// /// (window or `None` for every window, plugin, key).
// @upstream-comment 8
// /// What plugins see of the open projects; provided by the app
// @upstream-comment 9
// /// ([`super::PluginHost::set_workspace`]), over [`crate::Host`] on the desktop.
// @upstream-comment 10
// /// Execution host of the Database subsystem; absent on unsupported hosts.
// @upstream-comment 11
// /// A freshly resolved configuration owned by this plugin in the invoking project.
// @upstream-comment 12
// /// Window-owned reports shared with the MCP tools.
// @upstream-comment 13
// /// Shared Find in Files service, preferring the invoking window's document store.
// @upstream-comment 14
// /// Problems view reports for this window's project.
// @upstream-comment 15
// /// Fork a recorded native agent session into a new task in the invoking
// @upstream-comment 16
// /// window's project, returning the new task id (API 1.18).
// @upstream-comment 17
// /// Roots of the open projects.
// @upstream-comment 18
// /// Roots of the workspace members attached to the project at `root` (a
// @upstream-comment 19
// /// project window group's folders, as the editor and LSP resolve them).
// @upstream-comment 20
// /// Empty for a plain project.
// @upstream-comment 21
// /// Unsaved text of the open document at `path`.
// @upstream-comment 22
// /// A window's unsaved text, with the normal project overlay as fallback.
// @upstream-comment 23
// /// An editor owned by this window.
// @upstream-comment 24
// /// Whether the editor holds changes for `path` that are not on disk yet;
// @upstream-comment 25
// /// writing such a file would lose them.
// @upstream-comment 26
// /// Up to `limit` files of the project index below `root` whose root-relative path satisfies
// @upstream-comment 27
// /// `matches`; `None` when no index covers `root` yet (the caller walks the disk instead).
// @upstream-comment 28
// /// Sends `method` to the running language server named `server` of the project at
// @upstream-comment 29
// /// `root`: a request, or with `notify` a notification (the result is null).
// @upstream-comment 30
// /// What the IDE has resolved of the Maven / Gradle builds of the project at `root`;
// @upstream-comment 31
// /// never runs a build tool.
// @upstream-comment 32
// /// Current index of the project rooted at `root`; never reads disk or calls LSP.
// @upstream-comment 33
// /// Version and text of the open document at `path`.
// @upstream-comment 34
// /// Applies `edits` to the open document at `path` if it is still at
// @upstream-comment 35
// /// `version`, as one change: one undo step in the editor, or none for a
// @upstream-comment 36
// /// `background` caller (a plugin event rather than a command).
// @upstream-comment 37
// /// Code from the project may run (git hooks and config on fetch).
// @upstream-comment 38
// /// Git roots with the same directory mappings as the VCS tool window.
// @upstream-comment 39
// /// The git executable of the project at `root` (see [`crate::Project::git_executable`]).
// @upstream-comment 40
// /// Settings › Version Control › Git › Enable Git integration of the project at `root`:
// @upstream-comment 41
// /// off, plugins find no repository there.
// @upstream-comment 42
// /// Root of the project open in `window`.
// @upstream-comment 43
// /// Windows showing the open project at `root`, the most recently focused first.
// @upstream-comment 44
// /// Shows `items` as producer `source`'s diagnostics of `path` (replacing earlier ones).
// @upstream-comment 45
// /// The encoding git content of `path` is read in (the project's file encoding).
// @upstream-comment 46
// /// The user's values of `plugin`'s settings: the project's at `root`
// @upstream-comment 47
// /// (over global), or global.
// @upstream-comment 48
// /// Where plugin secrets live (the OS keychain on the desktop). Plugins can
// @upstream-comment 49
// /// only ask whether one is set; values go out only inside `net` requests.
// @upstream-comment 50
// /// Sets, or (`None`) deletes.
// @upstream-comment 51
// /// Fallback [`SecretStore`]: one file per plugin, readable only by the user.
// @upstream-comment 52
// /// Plugin secrets in the OS credential store (Secret Service, Windows Credential
// @upstream-comment 53
// /// Manager), like saved SSH and agent values. Without a credential store a value
// @upstream-comment 54
// /// stays in the owner-only [`FileSecretStore`] file, which also still answers for
// @upstream-comment 55
// /// values saved there by an older version until they are set again.
// @upstream-comment 56
// /// `dir`: the plugins' data directory (the index file and the fallback files live there).
// @upstream-comment 57
// /// Drops a value from the fallback file, writing it only when it held one.
// @upstream-comment 58
// /// Largest response body a plugin receives.
// @upstream-comment 59
// /// Largest stdout / stderr kept from a process by default.
// @upstream-comment 60
// /// Hard ceiling for configurable process output capture.
// @upstream-comment 61
// /// Default in-flight stream buffer for lossless streaming backpressure.
// @upstream-comment 62
// /// Default total lifetime stream output limit for lossless streaming.
// @upstream-comment 63
// /// Most processes one plugin keeps running at once.
// @upstream-comment 64
// /// Most output one stream of a handle holds until the plugin reads it.
// @upstream-comment 65
// /// Most files `find-files` walks before giving up.
// @upstream-comment 66
// /// Runtime for plugin HTTP requests (actor threads block on it).
// @upstream-comment 67
// /// Replaces `{{secret:<name>}}` in `value` with the plugin's secrets.
// @upstream-comment 68
// /// A plugin task shown in the UI.
// @upstream-comment 69
// /// A question a plugin's call waits on: the user's (a prompt) or a window's.
// @upstream-comment 70
// /// What a window read from its clipboard, as `ui.read-clipboard` returns it. Oversized text
// @upstream-comment 71
// /// or images fail here, before the base64 is decoded.
// @upstream-comment 72
// // The longest base64 of `max` bytes.
// @upstream-comment 73
// /// A process a plugin started and has not released (API 1.3 `process.start`, API 1.15 `process.start-stream`).
// @upstream-comment 74
// /// Two reader threads copy its output into bounded buffers; the handle lives
// @upstream-comment 75
// /// as long as the plugin instance that started it.
// @upstream-comment 76
// /// What it printed and the plugin hasn't read yet.
// @upstream-comment 77
// /// Its exit status once it ended (a code, or -1 when a signal ended it).
// @upstream-comment 78
// /// Reader threads still copying its pipes into the buffers above.
// @upstream-comment 79
// /// Active wait_process callers. While positive, reader threads buffer up to
// @upstream-comment 80
// /// max_total instead of buffer_limit so producers emitting more than the chunk
// @upstream-comment 81
// /// buffer do not deadlock waiting for process exit.
// @upstream-comment 82
// /// Ends a child whose output went over the limit. `kill_tree` reaps it, so its status
// @upstream-comment 83
// /// is noted here: a later reap must not wait on a process id that is already gone.
// @upstream-comment 84
// /// Which pipe a reader thread drains.
// @upstream-comment 85
// /// Copies `pipe` into the matching buffer until it closes, keeping the last
// @upstream-comment 86
// /// [`MAX_PENDING`] bytes (in tail mode) or pausing on backpressure (in lossless mode),
// @upstream-comment 87
// /// then notes that the reader finished.
// @upstream-comment 88
// // While wait_process is active, allow readers to buffer up to max_total
// @upstream-comment 89
// // to prevent pipe write backpressure from hanging the child process.
// @upstream-comment 90
// /// Notes its exit status if it ended (dropping its stdin then).
// @upstream-comment 91
// /// Ends it and reaps it, so its status is known right away; killing twice
// @upstream-comment 92
// /// does nothing.
// @upstream-comment 93
// /// What it printed since the last call, each stream at most `max` bytes. The status
// @upstream-comment 94
// /// comes with the last chunk only: once it ended, its pipes reached the end and
// @upstream-comment 95
// /// nothing is left to read, so a caller can stop at the first chunk that has one.
// @upstream-comment 96
// /// Decodes complete characters within the byte budget, retaining partial UTF-8
// @upstream-comment 97
// /// until the reader gets the rest (or EOF). Even a tiny budget makes progress.
// @upstream-comment 98
// /// Ends descendants before reaping an exited leader, while its process id is
// @upstream-comment 99
// /// still reserved. Otherwise inherited pipes can keep a completed call waiting.
// @upstream-comment 100
// // Use the platform's Command key comparison, including non-ASCII names.
// @upstream-comment 101
// /// Validates against the environment after `prepare`, then freezes that snapshot
// @upstream-comment 102
// /// so only new keys are added, including when the host environment changes later.
// @upstream-comment 103
// /// Approved project-specific programs.
// @upstream-comment 104
// /// State shared by the host and every plugin's [`PluginApi`].
// @upstream-comment 105
// /// `<plugins>/.data`: one directory per plugin id.
// @upstream-comment 106
// /// (plugin, handle id) → the processes it started and has not released.
// @upstream-comment 107
// /// Plugins being stopped: their calls may not open new prompts (taken before `prompts`).
// @upstream-comment 108
// /// One network question per plugin; refusals throttle all hosts for 30 seconds.
// @upstream-comment 109
// /// Setting-derived approvals kept for the session only (remote hosts),
// @upstream-comment 110
// /// plugin → `net:setting:` grant → its approved host.
// @upstream-comment 111
// /// (plugin, item id) → item, for windows opened later.
// @upstream-comment 112
// /// plugin → its console highlight rules, in order.
// @upstream-comment 113
// /// (scope, plugin, key) → JSON value.
// @upstream-comment 114
// /// plugin → kinds subscribed at run time (kept across idle reclaim).
// @upstream-comment 115
// /// Paths outside their project that plugins watch (kept across idle reclaim).
// @upstream-comment 116
// /// plugin → files it shows problems for, withdrawn when it stops.
// @upstream-comment 117
// /// (plugin, `process:` capability) → the approved program.
// @upstream-comment 118
// /// The grant ledger, shared with the [`super::PluginHost`]: `net:ask`
// @upstream-comment 119
// /// looks up and records "always allow" hosts right where a request runs.
// @upstream-comment 120
// /// Validated UI declarations (settings schemas, declared views).
// @upstream-comment 121
// /// Extension points plugins declare and what was contributed to them.
// @upstream-comment 122
// /// The UI language the windows report (BCP 47).
// @upstream-comment 123
// /// (plugin, window) → the log tabs its code opened there, oldest first:
// @upstream-comment 124
// /// what a tab may run when it starts.
// @upstream-comment 125
// /// A window's log tabs of one plugin: key → what it runs, oldest first.
// @upstream-comment 126
// /// The settings key a `net:setting:` grant derives its host from.
// @upstream-comment 127
// /// The host a setting value names: a bare host, or a URL the user pasted
// @upstream-comment 128
// /// (`https://jira.corp.example/`), checked with the manifest host rules — a `*`
// @upstream-comment 129
// /// is refused. `Ok(None)` when the value is empty (the setting is cleared).
// @upstream-comment 130
// /// Log tabs a plugin's code may have open in one window; opening more forgets
// @upstream-comment 131
// /// the oldest (that tab can no longer start its program).
// @upstream-comment 132
// /// Moves a closed project's generation on rather than forgetting it, so a handle
// @upstream-comment 133
// /// taken before the close stays stale if the project is opened again.
// @upstream-comment 134
// /// Shows `plugin`'s problems of `path`, remembering the file until they are
// @upstream-comment 135
// /// cleared (by the plugin, or when it stops).
// @upstream-comment 136
// // First contact since the plugin loaded (fresh install, update,
// @upstream-comment 137
// // re-enable): hand over every current key, so the synthetic
// @upstream-comment 138
// // post-install `settings-changed` wakes the plugin instead of being
// @upstream-comment 139
// // dropped for having no diff yet.
// @upstream-comment 140
// /// Cancels prompts and drops context keys scoped to window `client` (it closed).
// @upstream-comment 141
// /// Refuses further writes for it (late commands) until [`Self::reopen_client`].
// @upstream-comment 142
// // Window destruction runs on the UI thread; tree shutdown may wait.
// @upstream-comment 143
// /// A window labelled `client` is being created (labels are reused after a close).
// @upstream-comment 144
// /// What the log tab `key` that `plugin`'s code opened in `window` runs.
// @upstream-comment 145
// /// Forgets the log tabs of a closed window, or of a stopped plugin.
// @upstream-comment 146
// /// Withdraws a plugin's run-time state (it stopped or failed). Its
// @upstream-comment 147
// /// subscriptions go only with `subscriptions`, as they survive restarts.
// @upstream-comment 148
// // Its problems go with it (an idle reclaim keeps them: it isn't cleared then).
// @upstream-comment 149
// /// Ends every process `plugin` started: its handles go with its instance
// @upstream-comment 150
// /// (it stopped, was disabled, or was reclaimed while idle).
// @upstream-comment 151
// /// The user cancelled a task in the UI.
// @upstream-comment 152
// /// Closes the prompts `plugin` waits on: the calls waiting for the user
// @upstream-comment 153
// /// wake up cancelled (dropping the senders).
// @upstream-comment 154
// /// `plugin` is about to be stopped: withdraws its prompts, and its queued
// @upstream-comment 155
// /// calls can't open new ones (they'd keep the stop waiting) until
// @upstream-comment 156
// /// [`allow_prompts`](Self::allow_prompts).
// @upstream-comment 157
// /// A window other than `client` where `plugin` waits for the user's answer (a prompt or a
// @upstream-comment 158
// /// Commit request). The plugin runs one call at a time, so anything else asked of it waits
// @upstream-comment 159
// /// behind that answer.
// @upstream-comment 160
// /// The user answered (`Some`) or dismissed (`None`) a prompt.
// @upstream-comment 161
// /// A window answered a [`CommitRequest`].
// @upstream-comment 162
// /// The window a [`PluginEvent::ClipboardRequested`] went to answered it.
// @upstream-comment 163
// /// The plugin's stored values: one file per key, so a write only
// @upstream-comment 164
// /// rewrites its own value.
// @upstream-comment 165
// /// A key's file name: its hash, since keys may hold any character.
// @upstream-comment 166
// /// A stored entry: the key's length (2 bytes, little-endian), the key, then the value.
// @upstream-comment 167
// /// The stored entries' files and the bytes of their keys and values.
// @upstream-comment 168
// // a write that didn't finish
// @upstream-comment 169
// /// The storage directory, after moving a `storage.json` written by an
// @upstream-comment 170
// /// older version into it.
// @upstream-comment 171
// /// The program approved for the (already checked) `process:` grant,
// @upstream-comment 172
// /// verified right before it starts.
// @upstream-comment 173
// /// `request` with its secrets filled in and a redirect policy that checks
// @upstream-comment 174
// /// every hop against its grants; the caller sets the timeout.
// @upstream-comment 175
// // Granted without a pinned file: the program wasn't found when it was
// @upstream-comment 176
// // allowed, and installing it later approves nothing by itself.
// @upstream-comment 177
// /// Runs an approved program until it exits or `cancel` fires, passing
// @upstream-comment 178
// /// each output line to `on_line`; returns its exit code.
// @upstream-comment 179
// // Bounded: a program printing faster than the lines are sent waits on its pipe.
// @upstream-comment 180
// // Revoking the grant removes the pin: stop then.
// @upstream-comment 181
// // Both pipes closed: the program is done (or detached them).
// @upstream-comment 182
// /// Longest output line a followed program sends; the rest of the line is dropped.
// @upstream-comment 183
// /// Passes `pipe`'s lines (without `\r\n`, at most `max` bytes each) to `line`
// @upstream-comment 184
// /// until it returns false or the pipe closes, holding at most one line.
// @upstream-comment 185
// // Too long: skip to the end of the line.
// @upstream-comment 186
// /// Kills a program spawned in its own group and what it started. A kill that
// @upstream-comment 187
// /// lands while the program forks can miss the new process, so the group is
// @upstream-comment 188
// /// signalled again before the program is reaped (until then its group id
// @upstream-comment 189
// /// can't be reused).
// @upstream-comment 190
// /// Sends `request` to `client`'s window and waits for its answer, until
// @upstream-comment 191
// /// `cancel` fires, the plugin stops or `timeout` passes.
// @upstream-comment 192
// /// Where `cmd` runs: the project root it names, else the plugin's data
// @upstream-comment 193
// /// directory (created as needed).
// @upstream-comment 194
// /// The process handle `id`, if this plugin started it and it is still open.
// @upstream-comment 195
// /// The changes `selection` commits, diffed repository by repository.
// @upstream-comment 196
// // Both callers have checked that the window's project is trusted.
// @upstream-comment 197
// /// `cwd` of `open-terminal-session-in`: a directory of the project, relative to `root`
// @upstream-comment 198
// /// (`""` is the root), that exists and stays inside the project once symlinks are resolved.
// @upstream-comment 199
// /// The value of `key` the user set for this plugin, as a plain string
// @upstream-comment 200
// /// (`None` when unset or not a string).
// @upstream-comment 201
// /// The plugin's `net:setting:` grants with their hosts: the approved host
// @upstream-comment 202
// /// while the setting still holds it, and the pending one to approve
// @upstream-comment 203
// /// otherwise (`None` when the value is unset or not a host).
// @upstream-comment 204
// // An approval covers requests only while the setting still holds it.
// @upstream-comment 205
// // Precedence: user-saved override > per-invocation override > plugin default.
// @upstream-comment 206
// // Trust and the program pin stay the project's; the directory only moves the shell.
// @upstream-comment 207
// // Emitted under the lock so replacements cannot arrive out of order.
// @upstream-comment 208
// // A remote window asks the user first, so there is no deadline: the call's own
// @upstream-comment 209
// // cancellation, the plugin stopping or the window closing ends the wait.
// @upstream-comment 210
// // A tool window comes to the front; a dialog (API 1.18) opens.
// @upstream-comment 211
// // Edits from a window's command are undoable; `editor.apply-edits-at` from a background event isn't.
// @upstream-comment 212
// // A link to a nested worktree directory denotes that worktree, not its entry in the parent.
// @upstream-comment 213
// // The server reads and edits the project on the plugin's behalf, as a process would.
// @upstream-comment 214
// // The graph comes from running the project's build, as `vcs.read` does git.
// @upstream-comment 215
// // Project scope visits hidden files and folders (`.github`, `.config`):
// @upstream-comment 216
// // only `.git` internals stay out, as in the walk below.
// @upstream-comment 217
// // The project index already lists the files: walking a large tree on every call can take
// @upstream-comment 218
// // longer than an editor provider's deadline (the plugin is then stopped as crashed).
// @upstream-comment 219
// // A project window group's members are project scope too (their files
// @upstream-comment 220
// // are in the group's index, and a group root holds none of them).
// @upstream-comment 221
// // Only the wait for the headers is bounded: the body may keep coming.
// @upstream-comment 222
// /// The `net:ask` answer: a host the user allowed with "always" is
// @upstream-comment 223
// /// remembered in the ledger (no dialog again, background included); a new
// @upstream-comment 224
// /// host is asked about in `client`'s window when there is one. Dismissal
// @upstream-comment 225
// /// and refusal both deny and throttle further questions.
// @upstream-comment 226
// // A host the plugin derives from a setting is approved in Settings,
// @upstream-comment 227
// // not asked about here: pending or revoked, it stays denied without a
// @upstream-comment 228
// // dialog (#3809).
// @upstream-comment 229
// // run_captured fails explicitly if either stdout or stderr exceeds the configured limit.
// @upstream-comment 230
// // Documented legacy behavior for run / run-command: stdout overflow fails, but
// @upstream-comment 231
// // stderr overflow is silently truncated to 16 MiB.
// @upstream-comment 232
// // Always piped: `write` may come later, and a plugin that never
// @upstream-comment 233
// // writes closes it (or loses it when it releases the handle).
// @upstream-comment 234
// // Track active waiters and wake reader threads so lossless streams continue
// @upstream-comment 235
// // draining into the retained buffer up to max_total without pipe deadlock.
// @upstream-comment 236
// // Its output is only complete once its pipes reached the end too.
// @upstream-comment 237
// // Fails now, rather than in the tab, when the approved file is gone or changed.
// @upstream-comment 238
// // Unsaved editor contents win, as they do for project files.
// @upstream-comment 239
// // Write back in the file's own encoding, so a GBK properties file stays
// @upstream-comment 240
// // one; a file that is not there yet becomes UTF-8.
// @upstream-comment 241
// /// Approved write paths are already resolved. Refuse substitutions since approval.
// @upstream-comment 242
// /// A file that is not there, or cannot be read, as the plugin sees it.
// @upstream-comment 243
// /// Refuses to replace a file the editor holds unsaved changes for: the write
// @upstream-comment 244
// /// would lose them.
// @upstream-comment 245
// /// A write that did not land, as the plugin sees it.
// @upstream-comment 246
// /// Notification buttons must name commands the plugin declares.
// @upstream-comment 247
// /// [`PluginWorkspace`] over the desktop host's open projects.
// @upstream-comment 248
// // A project window group's member root: its files belong to the
// @upstream-comment 249
// // group's project, like everywhere else in the editor.
// @upstream-comment 250
// /// The open project whose workspace group contains `root` (the group root
// @upstream-comment 251
// /// itself matches `p.root == root` and needs no member lookup).
// @upstream-comment 252
// /// The project holding an open document at `path`, and its id.
// @upstream-comment 253
// // Scans the recorded transcripts on disk; plugin calls already run off the UI thread.
// @upstream-comment 254
// // Matches must land in the project root or, for a project window group,
// @upstream-comment 255
// // in any of its members.
// @upstream-comment 256
// // Restrict project.read to the project root and its workspace
// @upstream-comment 257
// // members, including symlink targets.
// @upstream-comment 258
// // The host records every `Diagnostics` event it emits (language servers,
// @upstream-comment 259
// // builds, spelling, plugin providers), so this sees a file's problems
// @upstream-comment 260
// // whatever window opened it — not just the ones its UI reported.
// @upstream-comment 261
// // The index covering `root`: the project rooted there, or the workspace
// @upstream-comment 262
// // group project whose member it is (a member's files are in the group's).
// @upstream-comment 263
// // The symbols of the requested root and, for a project window group, of
// @upstream-comment 264
// // its members (a member's symbols are in the group's index).
// @upstream-comment 265
// // A server that stopped while the request was on its way is as absent as one never started.
// @upstream-comment 266
// // A workspace member is as trusted as the group's project it was opened with.
// @upstream-comment 267
// // Any open project may publish problems for any file: annotations follow the
// @upstream-comment 268
// // file, not the window (an editor can show a file outside every project root).
// @upstream-comment 269
// // A project window group's member files report through the group's project.
// @upstream-comment 270
// // A member root reads the settings of the group's project, like the
// @upstream-comment 271
// // group's own root does.
// @upstream-comment 272
// /// Plugin secrets go to the credential store; a value an older version left in
// @upstream-comment 273
// /// the owner-only file keeps working until it is set again, and then leaves the file.
// @upstream-comment 274
// /// Without a credential store a value stays in the owner-only file.
// @upstream-comment 275
// /// A project index that lists `files` (root-relative), whatever is on disk.
// @upstream-comment 276
// // Listed by the index, not walked: none of these exist on disk.
// @upstream-comment 277
// // Hidden folders are visited like any project scope; `.git` internals are not.
// @upstream-comment 278
// // Another root: no index covers it, so the disk is walked.
// @upstream-comment 279
// /// A workspace whose container root has no files: the member holds them.
// @upstream-comment 280
// // The container holds no sources: the member's files are project scope.
// @upstream-comment 281
// // A member root lists its own files, like any project root.
// @upstream-comment 282
// // And a path outside the group is never listed.
// @upstream-comment 283
// // Environment overrides must be rejected before spawn, so no executable is needed.
// @upstream-comment 284
// // stdout within the limit comes back whole; stderr beyond it is truncated (stdout beyond it fails).
// @upstream-comment 285
// // Stderr overflow in run_captured also fails explicitly
// @upstream-comment 286
// // Emits 64 KiB, which is 16x larger than the 4 KiB buffer. Calling wait drains without blocking on pipe.
// @upstream-comment 287
// // Allowed while the program was missing: say how to fix it rather than "not granted".
// @upstream-comment 288
// /// The window a user action invoked the plugin from: browser tabs and clipboard writes
// @upstream-comment 289
// /// follow what the user did, never background work (which would reach every window).
// @upstream-comment 290
// /// `url` without the `user:password@` a remote may carry (`https://user:token@host/…`):
// @upstream-comment 291
// /// `vcs.read` must not hand out credentials. scp-style `git@host:path` has no password.
// @upstream-comment 292
// /// The repository of `root`, which may execute only when `root` is a trusted project.
// @upstream-comment 293
// /// Status needs it there: a restricted repository is read without its config, so it knows
// @upstream-comment 294
// /// no upstream. The other reads use [`Self::read_repo`] and never execute.
// @upstream-comment 295
// // An item with its own colors (API 1.17) may leave the style empty.
// @upstream-comment 296
// // The decoration follows the file, not the window's project: editors render
// @upstream-comment 297
// // whatever they have open, including files outside every project root. The
// @upstream-comment 298
// // set's root stays the path's own (deepest open) project for tree filtering.
// @upstream-comment 299
// // A plugin may spread one file's annotations across sets, but the combined limit is fixed.
// @upstream-comment 300
// // Emit while holding the state lock so replacement snapshots cannot arrive out of order.
// @upstream-comment 301
// /// A `set-styled` color as the editor renders it: `#rrggbb` or `#rrggbbaa`, lower case.
// @upstream-comment 302
// // Styled items (API 1.17): colors are validated and normalized; an empty style needs colors.
// @upstream-comment 303
// // Decorations follow the file: a path outside the open project is accepted too.
// @upstream-comment 304
// // No capability, and no trusted project, is needed: the rules read nothing.
// @upstream-comment 305
// // Inspection Lens colours typos and weak warnings with their own styles; the
// @upstream-comment 306
// // host must keep them, not silently drop them the way an unknown style is dropped.
// @upstream-comment 307
// /// Security audit lead 2: status has no trust check to stop it, so in Restricted Mode the
// @upstream-comment 308
// /// repository it opens must not run what its config names.
// @upstream-comment 309
// // Same length as the committed text: only reading the file tells them apart.
// @upstream-comment 310
// // Control: the same call runs the fixture's filter in a trusted project.
// END UPSTREAM COMMENT AUDIT
