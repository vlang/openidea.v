// Preserved comments from sdk/rust/openidea-plugin/src/host.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module sdkhost

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! The IDE functions and handles a plugin may use. Gated ones need the
// @upstream-comment 2
// //! capability in `plugin.toml` (`[capabilities] required = [...]`) and the
// @upstream-comment 3
// //! user's grant; without it they return [`Error::Denied`].
// @upstream-comment 4
// //! Calls through the `openidea:plugin@1.0.0` world.
// @upstream-comment 5
// /// Where a command or event batch comes from: the window's project and
// @upstream-comment 6
// /// focused editor.
// @upstream-comment 7
// /// The window's project.
// @upstream-comment 8
// /// The window's focused editor.
// @upstream-comment 9
// /// The files and folders the command was run on, as absolute paths. Empty when it was not
// @upstream-comment 10
// /// run on any, or when the menu was for a tab without a file (a virtual document).
// @upstream-comment 11
// /// A project open in the IDE.
// @upstream-comment 12
// /// Creates/replaces only this plugin's source. Requires database.sources and trust.
// @upstream-comment 13
// /// Removes an owned source and its credentials; other ids are not-found.
// @upstream-comment 14
// /// Lists only this plugin's private source ids.
// @upstream-comment 15
// /// Returns the monotonic generation of this project workspace (API 1.18).
// @upstream-comment 16
// /// Incremented whenever the project's filesystem or structure changes.
// @upstream-comment 17
// /// Writes directly to the Database secure store, without a read API.
// @upstream-comment 18
// /// Normal Database connection/introspection in this project's invoking command/event window.
// @upstream-comment 19
// /// Sends `method` to the language server named `server` (its name in the language
// @upstream-comment 20
// /// definition, e.g. `phoxite`) running for this project and returns the result as
// @upstream-comment 21
// /// JSON (API 1.9). `params` is JSON. Requires `lsp:<server>` and a trusted project.
// @upstream-comment 22
// ///
// @upstream-comment 23
// /// Only the server's own methods pass (`phoxite/laravel/routes`); LSP's own
// @upstream-comment 24
// /// (`textDocument/…`, `workspace/…`, `initialize`, `$/…`) are [`Error::Invalid`].
// @upstream-comment 25
// /// [`Error::NotFound`] when the server is not running: the call never starts one.
// @upstream-comment 26
// /// The same for a notification: no answer is awaited.
// @upstream-comment 27
// /// The Maven / Gradle dependency graph of `module` (a Maven `groupId:artifactId` or a
// @upstream-comment 28
// /// Gradle project path such as `:app`), or of every module with `None` (API 1.10), as
// @upstream-comment 29
// /// the IDE last resolved it: no build tool runs. A flat list, each module a root; see
// @upstream-comment 30
// /// [`DependencyNode`]. Gradle configurations appear once the Dependency Analyzer has
// @upstream-comment 31
// /// read them. An unknown module is [`Error::NotFound`]. Requires `build.read` and a
// @upstream-comment 32
// /// trusted project.
// @upstream-comment 33
// /// Find in Files with unsaved text, project excludes, cancellation and a 10,000 match cap.
// @upstream-comment 34
// /// Requires project.read; locations use zero-based lines and UTF-16 columns.
// @upstream-comment 35
// /// Trusted project history, newest first, at most 1000 commits. Requires vcs.read.
// @upstream-comment 36
// /// Trusted project attribution including unsaved text. Requires vcs.read.
// @upstream-comment 37
// /// Disk working tree versus HEAD or a revision, failing above 4 MiB. Requires vcs.read and trust.
// @upstream-comment 38
// /// [`notify_with_actions`] in a window of this project only (API 1.5), also from
// @upstream-comment 39
// /// scheduled or background work: the most recently focused one when it is open in
// @upstream-comment 40
// /// several, and its buttons run there. Once the project has closed this is
// @upstream-comment 41
// /// [`Error::NotFound`] and nothing is shown. Needs no capability.
// @upstream-comment 42
// /// Absolute path of the root. Needs `project.read`.
// @upstream-comment 43
// /// Reads a UTF-8 file inside the project (absolute or root-relative);
// @upstream-comment 44
// /// unsaved editor contents win. A missing path is `Error::NotFound`.
// @upstream-comment 45
// /// Needs `project.read`.
// @upstream-comment 46
// /// Reads the bytes of a file inside the project (absolute or
// @upstream-comment 47
// /// root-relative) — images, archives, fonts — at most 16 MiB, the file on
// @upstream-comment 48
// /// disk. Paths leaving the root are rejected; a missing path is
// @upstream-comment 49
// /// `Error::NotFound`. Needs `project.read`.
// @upstream-comment 50
// /// Versioned text of an explicitly named open document. This works from
// @upstream-comment 51
// /// background events and requires `project.read` plus `editor.read`.
// @upstream-comment 52
// /// Applies versioned edits to an explicitly named open document. Returns
// @upstream-comment 53
// /// [`Error::Stale`] without writing when its version changed.
// @upstream-comment 54
// /// Replaces the text of a file inside the project (absolute or
// @upstream-comment 55
// /// root-relative), or creates it with the directories it needs, at most
// @upstream-comment 56
// /// 16 MiB: in one step, keeping the file's encoding and BOM (a new file is
// @upstream-comment 57
// /// UTF-8). An editor holding unsaved changes for the file makes it
// @upstream-comment 58
// /// [`Error::Invalid`]. Needs `project.write`.
// @upstream-comment 59
// /// Whether `path` names an existing file or directory inside the project
// @upstream-comment 60
// /// — including hidden and ignored ones — without reading any content.
// @upstream-comment 61
// /// Needs `project.read`.
// @upstream-comment 62
// /// Metadata of an existing path inside the project; a missing path is
// @upstream-comment 63
// /// `Error::NotFound`. Needs `project.read`.
// @upstream-comment 64
// /// The repository containing the project (`None`: not under git). Needs `vcs.read`.
// @upstream-comment 65
// /// Configured remotes (`(name, fetch_url)`), in order. Needs `vcs.read`.
// @upstream-comment 66
// /// Mapped Git worktrees within or enclosing this project (API 1.16). Needs `vcs.read`.
// @upstream-comment 67
// /// The innermost mapped worktree for an existing file or directory in this project,
// @upstream-comment 68
// /// or `None` outside Git (API 1.16). Needs `vcs.read` and a trusted project.
// @upstream-comment 69
// /// Fetches all remotes. Needs `vcs.write`; long-running, so call it in a [`Task`].
// @upstream-comment 70
// /// Project files whose root-relative path matches `glob` (`**/*Mapper.xml`),
// @upstream-comment 71
// /// at most `limit`, as absolute paths; ignored files are skipped. Needs `project.read`.
// @upstream-comment 72
// /// Fuzzy search of this project's current in-memory index. Needs `project.read`.
// @upstream-comment 73
// /// Never waits for LSP or reads file contents. Only paths inside this project's
// @upstream-comment 74
// /// root are returned, including when the index has external content roots.
// @upstream-comment 75
// /// Search honours the current call's cancellation and deadline. Empty queries return no symbols;
// @upstream-comment 76
// /// queries over 256 UTF-8 bytes are invalid and limits are capped at 1000.
// @upstream-comment 77
// /// Results may be incomplete during indexing or lag unsaved edits. A closed
// @upstream-comment 78
// /// project returns `Error::NotFound`. Locations use UTF-16 columns.
// @upstream-comment 79
// /// Runs the approved `process:<program>` in this project's root.
// @upstream-comment 80
// /// The commit being prepared in the window the command or event came from:
// @upstream-comment 81
// /// the included files and changed blocks only, as Commit would commit them
// @upstream-comment 82
// /// (unsaved editors of those files are saved first). `None` when the window's
// @upstream-comment 83
// /// project has no repository. Only from a command or event of a window, in a
// @upstream-comment 84
// /// trusted project. Needs `vcs.read`.
// @upstream-comment 85
// /// Replaces the commit message of that window, only while its draft is still
// @upstream-comment 86
// /// at `revision` ([`CommitDraft::revision`]); [`Error::Stale`] when the user
// @upstream-comment 87
// /// changed the message or the included changes meanwhile, and nothing changes.
// @upstream-comment 88
// /// Needs `vcs.write`.
// @upstream-comment 89
// /// Replaces the plugin's diagnostics for `path` (absolute, in an open
// @upstream-comment 90
// /// project); an empty slice clears them. Needs `project.read`.
// @upstream-comment 91
// /// HTTPS with `net:<host>`; unencrypted HTTP with `net.http:<host>`
// @upstream-comment 92
// /// (loopback HTTP retains `net:<host>`). `{{secret:<name>}}` in a header is filled in by the IDE (needs
// @upstream-comment 93
// /// `secrets`). `Error::Cancelled` when the call was superseded.
// @upstream-comment 94
// /// As [`fetch`], with the same grants, secrets and redirects, but returns as
// @upstream-comment 95
// /// soon as the response headers arrive; the body is then read as it comes in
// @upstream-comment 96
// /// with [`ResponseStream::read`], or as server-sent events with
// @upstream-comment 97
// /// [`ResponseStream::events`] (API 1.19). `timeout_ms` bounds only the wait for
// @upstream-comment 98
// /// the headers. At most eight streams may be open at once.
// @upstream-comment 99
// /// A response whose body is still arriving (API 1.19). Dropping it closes the
// @upstream-comment 100
// /// connection.
// @upstream-comment 101
// /// The next piece of a [`ResponseStream`]'s body.
// @upstream-comment 102
// /// The body has ended: later reads return no more bytes.
// @upstream-comment 103
// /// The next bytes of the body, at most `max_bytes` (and 1 MiB). Waits up to
// @upstream-comment 104
// /// `timeout_ms` within the call's budget; no bytes and `done == false`
// @upstream-comment 105
// /// when nothing arrived in time. Zero only takes what already arrived.
// @upstream-comment 106
// /// Reads the body as `text/event-stream`.
// @upstream-comment 107
// /// Closes the connection; reads then fail. Dropping the stream also closes it.
// @upstream-comment 108
// /// A host-owned background WebSocket. Dropping it closes the connection.
// @upstream-comment 109
// // The WIT resource also closes on its own drop. Calling close here
// @upstream-comment 110
// // keeps the native mock faithful to that lifecycle; host close is
// @upstream-comment 111
// // intentionally idempotent.
// @upstream-comment 112
// /// Whether the user stored secret `name` (declared under `[[contributes.secrets]]`).
// @upstream-comment 113
// /// The content of view (or custom editor) `view` changed: the IDE renders it again.
// @upstream-comment 114
// /// Sends `message` to the script of view `view`'s HTML body.
// @upstream-comment 115
// /// Opens a terminal tab in the invoking window running the approved
// @upstream-comment 116
// /// `process:<program>` in the project root: logs that keep coming,
// @upstream-comment 117
// /// interactive sessions (`kubectl exec -it …`).
// @upstream-comment 118
// /// Opens (or focuses) the read-only log tab `key` in the invoking window,
// @upstream-comment 119
// /// following `log`'s program (the approved `process:<program>`) in the project
// @upstream-comment 120
// /// root, with its toggles above the output. Only from a command or event of a
// @upstream-comment 121
// /// window; `title` at most 256 characters, `key` 128, at most 32 toggles.
// @upstream-comment 122
// /// One of the plugin's settings (`[contributes.settings]`) as JSON: the
// @upstream-comment 123
// /// user's value (project over global) or the schema's default.
// @upstream-comment 124
// /// Opens Settings at one of the plugin's own pages in the window the current
// @upstream-comment 125
// /// command or event came from (API 1.19): `page` is the `id` of a
// @upstream-comment 126
// /// `[[contributes.settings.pages]]` entry, `None` for the plugin's settings
// @upstream-comment 127
// /// node itself. Lets a notice say "change it in Settings" with a button that
// @upstream-comment 128
// /// goes there. `Invalid` outside a command or event; `NotFound` for an
// @upstream-comment 129
// /// undeclared page.
// @upstream-comment 130
// /// Opens Settings › Plugins at this plugin's permissions (API 1.19), where the
// @upstream-comment 131
// /// user can grant an optional capability that was refused. `Invalid` outside
// @upstream-comment 132
// /// a command or event.
// @upstream-comment 133
// /// A boolean setting.
// @upstream-comment 134
// /// A string setting.
// @upstream-comment 135
// /// A number setting.
// @upstream-comment 136
// /// Runs the approved `process:<program>` in the plugin's data directory
// @upstream-comment 137
// /// (see [`Project::run_process`] to run it in a project).
// @upstream-comment 138
// /// A program with its arguments and the environment added to the inherited one.
// @upstream-comment 139
// /// Variables added to the inherited environment: at most 64, names at most
// @upstream-comment 140
// /// 256 bytes, values at most 4 KiB, no NUL or '=' in names, no NUL in values.
// @upstream-comment 141
// /// Existing names in the prepared child environment (including login-shell
// @upstream-comment 142
// /// PATH) fail with an error naming the key. Windows names compare without
// @upstream-comment 143
// /// case. Variables are never replaced or removed.
// @upstream-comment 144
// /// Selects the program approved by a `process:<program>` grant.
// @upstream-comment 145
// /// Appends one argument.
// @upstream-comment 146
// /// Appends arguments in order.
// @upstream-comment 147
// /// Adds a variable; an inherited or duplicate name is an error at spawn.
// @upstream-comment 148
// /// What a kept-running program printed since the last read, and its exit status
// @upstream-comment 149
// /// once it ended.
// @upstream-comment 150
// /// A program kept running behind a handle ([`start`]). Dropping it ends the
// @upstream-comment 151
// /// program, as the host does when the plugin instance goes away.
// @upstream-comment 152
// /// What it printed since the last read, up to 1 MiB per stream, or one
// @upstream-comment 153
// /// whole character when `max_bytes` is smaller. `status` is `Some` in the
// @upstream-comment 154
// /// chunk that holds the last of its output: poll until it is set.
// @upstream-comment 155
// /// Writes `text` to its stdin.
// @upstream-comment 156
// /// Closes its stdin, so a program reading it sees the end.
// @upstream-comment 157
// /// Ends it; `status` becomes known right away (-1 when a signal ended it).
// @upstream-comment 158
// /// Waits up to `timeout_ms` for it to end (0 only checks), then reads it.
// @upstream-comment 159
// /// When more is left than one chunk holds, `status` comes with a later [`poll`](Self::poll).
// @upstream-comment 160
// /// Runs a [`Command`] to its end (API 1.3). Its environment only adds new
// @upstream-comment 161
// /// variables; an existing key fails with an error naming it.
// @upstream-comment 162
// /// Options for process execution and streaming (API 1.15).
// @upstream-comment 163
// /// Maximum bytes captured per stream before returning an error (up to 128 MiB; default 16 MiB).
// @upstream-comment 164
// /// In-flight buffer size per stream for streaming backpressure (default 256 KiB, max 4 MiB).
// @upstream-comment 165
// /// Runs a [`Command`] with configurable capture options (API 1.15).
// @upstream-comment 166
// /// Starts a [`Command`] with backpressure-driven lossless streaming (API 1.15).
// @upstream-comment 167
// /// Starts a [`Command`] and keeps it running behind a [`Child`] (at most 8 per
// @upstream-comment 168
// /// plugin instance, API 1.3). Closing the invoking window ends its processes.
// @upstream-comment 169
// /// Projects open in any window. Needs `project.read`.
// @upstream-comment 170
// /// The deepest open project containing an absolute document path, including in providers.
// @upstream-comment 171
// /// Obtaining the handle needs no capability; reading it still needs `project.read`.
// @upstream-comment 172
// /// The project of the window this call serves (API 1.18): the invoking window's in commands
// @upstream-comment 173
// /// and events, the editor's window's in `gutter_actions` and `hover_actions`; `None` when the
// @upstream-comment 174
// /// call serves no window. Unlike [`project_of`], it tells overlapping projects apart.
// @upstream-comment 175
// /// Obtaining the handle needs no capability; reading it still needs `project.read`.
// @upstream-comment 176
// /// A file open in an editor.
// @upstream-comment 177
// /// Changes this window's selections. Commands/events only; no capability needed.
// @upstream-comment 178
// /// Scrolls a range into view in this window. Commands/events only; no capability needed.
// @upstream-comment 179
// /// Current version and text. Needs `editor.read`.
// @upstream-comment 180
// /// Selections when the command was invoked. Needs `editor.read`.
// @upstream-comment 181
// /// Applies `edits` (in `version`'s coordinates, not overlapping) as one
// @upstream-comment 182
// /// undoable change; [`Error::Stale`] if the document changed meanwhile.
// @upstream-comment 183
// /// Returns the new version. Needs `editor.write`.
// @upstream-comment 184
// /// Replaces every selection with `f(selected text)` in one undoable
// @upstream-comment 185
// /// change, retrying once if the user typed in between. Cursors get
// @upstream-comment 186
// /// `f("")` inserted. Needs `editor.read` and `editor.write`.
// @upstream-comment 187
// /// Long-running work shown in the status bar; dropping it ends it. While a
// @upstream-comment 188
// /// task is open, the current call may run for up to 60 s instead of 5 s.
// @upstream-comment 189
// /// `done` of `total` units (`None`: indeterminate), with a short status.
// @upstream-comment 190
// /// The user cancelled it: stop soon and return.
// @upstream-comment 191
// /// Starts a task (see [`Task`]).
// @upstream-comment 192
// /// Writes to the IDE log, tagged with the plugin id.
// @upstream-comment 193
// /// Shows a notification balloon in the window the command or events came
// @upstream-comment 194
// /// from (every window when there is none).
// @upstream-comment 195
// /// Shows or updates the plugin's status bar item `id` (at most 8).
// @upstream-comment 196
// /// Replaces the plugin's console highlight rules (API 1.12); an empty list removes them.
// @upstream-comment 197
// /// Every window applies them to the stdout and stderr lines of its Run and Debug consoles;
// @upstream-comment 198
// /// the plugin never sees the output. The first enabled whole-line rule that matches styles
// @upstream-comment 199
// /// the line instead of its log level colour; match-only rules style their matches on top, an
// @upstream-comment 200
// /// earlier rule winning where they overlap. At most 100 rules; an invalid one fails the call
// @upstream-comment 201
// /// and keeps the previous rules. They go away when the plugin stops. Needs no capability.
// @upstream-comment 202
// /// Sets the plugin's context key that `when` clauses test as `plugin.<id>.<key>`, in
// @upstream-comment 203
// /// the window the current command or event came from (every window when there is
// @upstream-comment 204
// /// none): `set_context("connected", true)`. A window's value takes precedence over
// @upstream-comment 205
// /// the global one. The key is 1-64 of `A-Za-z0-9_-`; at most 100 keys.
// @upstream-comment 206
// /// Removes the key [`set_context`] set in the same scope.
// @upstream-comment 207
// /// Copies `text` to the system clipboard. Needs `clipboard`.
// @upstream-comment 208
// /// API 1.11: the clipboard's text and image (PNG bytes) on the user's machine; both `None`
// @upstream-comment 209
// /// when it holds neither. Needs `clipboard.read`, and works only in a command the user ran
// @upstream-comment 210
// /// or a view action from a window: event handlers, background work, web view messages
// @upstream-comment 211
// /// and commands run through [`execute_command`] get `Error::Denied`. Text or an image over
// @upstream-comment 212
// /// 16 MiB is `Error::Failed`. In a remote project the user confirms first (refused: `Denied`).
// @upstream-comment 213
// /// Opens an `http://` or `https://` URL in the user's default browser.
// @upstream-comment 214
// /// Shows a list and waits for the chosen key, or `None` when dismissed.
// @upstream-comment 215
// /// Works in a command/event of a window, or while resolving a selected code
// @upstream-comment 216
// /// or file action in its editor's window; [`Error::Invalid`] otherwise.
// @upstream-comment 217
// /// Needs no capability. Waiting doesn't count against the call's budget,
// @upstream-comment 218
// /// but the plugin handles nothing else meanwhile.
// @upstream-comment 219
// /// Like [`pick`], with any number of items chosen.
// @upstream-comment 220
// /// Asks for a line of text, pre-filled with `value`; `None` when dismissed.
// @upstream-comment 221
// /// Same rules as [`pick`].
// @upstream-comment 222
// /// Asks for text over several lines, pre-filled with `value`; `None` when
// @upstream-comment 223
// /// dismissed. Only from a command or event of a window; the dialog confirms
// @upstream-comment 224
// /// on Cmd/Ctrl+Enter.
// @upstream-comment 225
// /// Asks for confirmation: `true` on OK, `false` on Cancel or Escape.
// @upstream-comment 226
// /// Same rules as [`pick`].
// @upstream-comment 227
// /// Brings one of the plugin's declared views to the front in the window the
// @upstream-comment 228
// /// current command or event came from.
// @upstream-comment 229
// /// The IDE's UI language as a BCP 47 tag (`en`, `fr`, `zh-CN`, …), for the
// @upstream-comment 230
// /// text the plugin builds itself (notifications, error messages, HTML). The
// @upstream-comment 231
// /// strings of the manifest and of views are translated by the IDE from the
// @upstream-comment 232
// /// package's `locales/<tag>.json`. Read it when the text is made: it follows
// @upstream-comment 233
// /// a change of language.
// @upstream-comment 234
// /// Subscribe to project-relative path globs for file-opened, file-saved or files-changed.
// @upstream-comment 235
// /// Replaces the previous filter. Empty globs pause delivery; `subscribe` restores all paths.
// @upstream-comment 236
// /// Requires `events`. Register during activation before the events you want to observe.
// @upstream-comment 237
// /// Subscribe to project-relative path globs with options (including debounce_ms).
// @upstream-comment 238
// /// Requires `events`. Register during activation before the events you want to observe (API 1.18).
// @upstream-comment 239
// /// Delivers `kind` events to [`crate::Plugin::handle_events`] for the rest of
// @upstream-comment 240
// /// the session (also after the instance is reclaimed: an event activates the
// @upstream-comment 241
// /// plugin again). Needs `events` (`events.input` for `ActionPerformed`).
// @upstream-comment 242
// /// Watches files and directories outside the project of the window this call
// @upstream-comment 243
// /// serves (a command or an event), replacing what the plugin watched for that
// @upstream-comment 244
// /// project; an empty list stops (API 1.18). Changes arrive as
// @upstream-comment 245
// /// [`crate::Event::WatchedFilesChanged`].
// @upstream-comment 246
// ///
// @upstream-comment 247
// /// Each path is absolute (or `~/…`), exists, and is covered by an `fs.read:<path>`
// @upstream-comment 248
// /// grant where it really is (a link out of the grant is `Denied`). Paths inside the
// @upstream-comment 249
// /// project are `Invalid`: [`crate::Event::FilesChanged`] reports them. At most 32.
// @upstream-comment 250
// /// A file is watched across atomic saves, removal and re-creation; a directory for
// @upstream-comment 251
// /// its own entries, not recursively, and once removed it is no longer watched.
// @upstream-comment 252
// /// Batches are debounced and coalesced, so read the files again rather than
// @upstream-comment 253
// /// replaying steps; a rename is the old path removed and the new one created.
// @upstream-comment 254
// /// Watches end when the project or its window closes or the plugin stops (also when
// @upstream-comment 255
// /// a grant is revoked); idle reclaim keeps them. Nothing remote is watched: files
// @upstream-comment 256
// /// behind a URL need the plugin's own refresh. Needs `events`.
// @upstream-comment 257
// /// Files outside the open projects, for a program the plugin integrates with
// @upstream-comment 258
// /// or a tool installed elsewhere. Outside [`fs::plugin_dir`] and the plugin's
// @upstream-comment 259
// /// install directory (read-only), paths need an `fs.read:<path>` (reading) or
// @upstream-comment 260
// /// `fs.write:<path>` (writing) grant covering it; without one a call returns
// @upstream-comment 261
// /// [`Error::Denied`] naming the capability the manifest has to declare. Paths
// @upstream-comment 262
// /// are absolute, or start with `~/` for the user's home. A file inside a
// @upstream-comment 263
// /// project is [`Project::read_file`] / [`Project::write_file`].
// @upstream-comment 264
// /// The plugin's private persistent directory (0700, owner-only ACL on
// @upstream-comment 265
// /// Windows), removed on uninstall. Files created here are owner-only and
// @upstream-comment 266
// /// need no `fs.*` grants. Suitable for editor content and large caches;
// @upstream-comment 267
// /// retained across idle reclaim, reload, and application restarts.
// @upstream-comment 268
// /// An entry of a directory ([`read_dir`]).
// @upstream-comment 269
// /// The entry's name, without its directory.
// @upstream-comment 270
// /// A text file, decoded as the editor decodes it (BOM and encoding
// @upstream-comment 271
// /// detection), at most 16 MiB; unsaved editor contents win.
// @upstream-comment 272
// /// The bytes of a file (images, class files, archives), at most 16 MiB.
// @upstream-comment 273
// /// Metadata of an existing path; a missing path is [`Error::NotFound`].
// @upstream-comment 274
// /// The entries directly under a directory, sorted by name, at most 4096;
// @upstream-comment 275
// /// a file is [`Error::Invalid`].
// @upstream-comment 276
// /// Replaces the text of a file, or creates it, at most 16 MiB: in one step,
// @upstream-comment 277
// /// keeping the file's encoding and BOM (a new file is UTF-8). Needs an
// @upstream-comment 278
// /// `fs.write:<path>` grant, which doesn't imply reading.
// @upstream-comment 279
// ///
// @upstream-comment 280
// /// [`Error::Invalid`] when the text can't be written in the file's
// @upstream-comment 281
// /// encoding, the directory is missing, the path is a directory, or an
// @upstream-comment 282
// /// editor holds unsaved changes for the file (save them first).
// @upstream-comment 283
// /// Replaces the bytes of a file, or creates it, at most 16 MiB, in one
// @upstream-comment 284
// /// step; fails like [`write_file`].
// @upstream-comment 285
// /// The plugin's persistent key-value store (≤ 64 MiB of UTF-8 keys and values).
// @upstream-comment 286
// /// Needs `storage`; rejected writes preserve the stored data.
// @upstream-comment 287
// /// Keys starting with `prefix`, sorted.
// @upstream-comment 288
// /// Chooses a directory on the UI machine. `None` when dismissed; no capability.
// @upstream-comment 289
// /// Only from a command or event of a window; waiting is excluded from the budget.
// @upstream-comment 290
// /// Choose a file in the invoking window. Returns its absolute host path or `None` on cancellation.
// @upstream-comment 291
// /// The choice grants no filesystem access and requires an interactive call.
// @upstream-comment 292
// /// Requests the normal File > Open flow, including project trust, in the
// @upstream-comment 293
// /// invoking window (`false`) or a new window (`true`). No capability.
// @upstream-comment 294
// /// Only commands/events of a window can request this; errors opening the
// @upstream-comment 295
// /// project are shown by that window. `path` belongs to the UI machine.
// @upstream-comment 296
// /// [`notify`] with up to three buttons; each runs one of this plugin's
// @upstream-comment 297
// /// declared commands in the balloon's window and dismisses the balloon. An
// @upstream-comment 298
// /// invalid action or an undeclared command is an error and nothing is shown.
// @upstream-comment 299
// /// Overrides an item in the invoking window, until removed or the window/plugin closes.
// @upstream-comment 300
// /// Removes this window's status override, exposing the global item.
// @upstream-comment 301
// /// [`set_status_item`] with a menu (API 1.14): clicking the item opens `menu`
// @upstream-comment 302
// /// anchored to it instead of running the item's command; choosing an action runs
// @upstream-comment 303
// /// its command. At most 64 entries; an empty menu is the same as [`set_status_item`].
// @upstream-comment 304
// /// Fails without changing anything when an action names a command the plugin
// @upstream-comment 305
// /// doesn't declare.
// @upstream-comment 306
// /// [`set_window_status_item`] with a menu, as [`set_status_item_menu`] (API 1.14).
// @upstream-comment 307
// /// An approved byte stream on the project machine (the server in remote projects).
// @upstream-comment 308
// /// Writes at most 1 MiB.
// @upstream-comment 309
// /// Reads up to 1 MiB; empty on timeout or EOF.
// @upstream-comment 310
// /// Closes this stream. Dropping it also closes it.
// @upstream-comment 311
// /// Connects to a granted absolute socket path or Windows named pipe (API 1.4).
// @upstream-comment 312
// /// Executes a stable action or plugin command in the invoking window (API 1.4).
// @upstream-comment 313
// /// Requires high-risk `ide.commands`, except for this plugin's declared commands.
// @upstream-comment 314
// /// IDE actions return `None`; plugin commands return their result. Waiting instances
// @upstream-comment 315
// /// cannot re-enter themselves; command nesting is bounded.
// @upstream-comment 316
// /// Stores a declared secret in the desktop keychain; requires `secrets`.
// @upstream-comment 317
// /// Deletes a declared secret; requires `secrets`.
// @upstream-comment 318
// /// A one-shot browser redirect on the desktop, including for remote projects.
// @upstream-comment 319
// /// The authorization flow's loopback redirect URI.
// @upstream-comment 320
// /// Awaits the raw query string; `None` on timeout. Waiting excludes the call budget.
// @upstream-comment 321
// /// Begins an OAuth redirect listener in the invoking window (no capability).
// @upstream-comment 322
// /// Appends to a plugin-owned Output tab's 1 MiB ring buffer.
// @upstream-comment 323
// /// Clears a plugin-owned output channel.
// @upstream-comment 324
// /// Reveals a read-only Output tab in the invoking window.
// @upstream-comment 325
// /// The invoking window's open editors. Requires editor.read; commands/events only.
// @upstream-comment 326
// /// Opens a project file (project.read), a plugin-dir file, or a file in the
// @upstream-comment 327
// /// plugin's install directory, optionally selecting a range.
// @upstream-comment 328
// /// Only available in commands/events of a window.
// @upstream-comment 329
// /// The invoking window's project Problems view. Requires project.read. Empty for remote projects.
// @upstream-comment 330
// /// Replace a file's editor decorations. Requires project.read; 10,000 items/file, 50 sets.
// @upstream-comment 331
// /// Replace a file's editor decorations with Markdown hover cards (API 1.16).
// @upstream-comment 332
// /// Requires project.read; the same limits and set ids as [`set_decorations`].
// @upstream-comment 333
// /// Replace a file's editor decorations with items that carry their own `#rrggbb` / `#rrggbbaa`
// @upstream-comment 334
// /// foreground and background (API 1.17); an item may leave `style` empty when it has colors.
// @upstream-comment 335
// /// Requires project.read; the same limits and set ids as [`set_decorations`].
// @upstream-comment 336
// /// Clear this plugin's editor decoration set in all projects. Requires project.read.
// @upstream-comment 337
// /// Set a project-tree badge/style. Requires project.read. Badge is at most two characters.
// @upstream-comment 338
// /// Clear this plugin's tree decoration set in all projects. Requires project.read.
// @upstream-comment 339
// /// Set a note shown after a file's name in the project tree, replacing this tree set's
// @upstream-comment 340
// /// annotation for the file (API 1.7). One line of at most 200 characters. Requires project.read.
// @upstream-comment 341
// /// Set a `[[contributes.fileIcons]]` icon for a file or folder in the project tree, replacing
// @upstream-comment 342
// /// this tree set's annotation for the path (API 1.8). Requires project.read.
// @upstream-comment 343
// /// Replace all `(path, icon)` entries of a tree icon set at once (API 1.8; at most 10,000 entries).
// @upstream-comment 344
// /// Requires project.read.
// @upstream-comment 345
// /// Starts an owned run configuration in the invoking window. Its id receives run-exited.
// @upstream-comment 346
// /// Starts an owned run configuration with launch options (API 1.18). Its id receives run-exited.
// @upstream-comment 347
// /// Opens/reuses a keyed, approved terminal with append-only environment variables.
// @upstream-comment 348
// /// [`open_terminal_session`] started in `cwd` (API 1.18): a directory of the window's
// @upstream-comment 349
// /// project relative to its root (`""` is the root), which must exist and stay inside the
// @upstream-comment 350
// /// project. Trust and the approved program stay the project's.
// @upstream-comment 351
// /// Writes to this plugin's running keyed terminal in the invoking window.
// @upstream-comment 352
// /// Opens a content editor through the existing content-tab protocol.
// @upstream-comment 353
// /// Replies to a content-tab-action event in its originating window.
// @upstream-comment 354
// /// API 1.7: opens two texts in the invoking window's diff viewer; `file_name` picks the
// @upstream-comment 355
// /// syntax highlighting.
// @upstream-comment 356
// /// API 1.10: like [`open_diff`] for a file missing on one side (`None`: added or deleted); the
// @upstream-comment 357
// /// diff viewer shows the other side alone. Both sides `None` is `Error::Invalid`.
// @upstream-comment 358
// /// Registers/replaces a read-only project target. Requires the program's process grant.
// @upstream-comment 359
// /// Registers a target with per-command working-directory control (API 1.5).
// @upstream-comment 360
// /// Requires the same process grant and project trust as register_run_target.
// @upstream-comment 361
// /// Withdraws a target owned by this plugin.
// @upstream-comment 362
// /// Stdio bridge argv for the invoking project, none while the built-in MCP server is off.
// @upstream-comment 363
// /// What other plugins contributed to `point`, an extension point this plugin
// @upstream-comment 364
// /// declares in `[[extension-points]]`, in the order those plugins started.
// @upstream-comment 365
// /// `Error::Denied` for another plugin's point, `Error::NotFound` while no
// @upstream-comment 366
// /// running plugin declares it. Contributions change when plugins are enabled,
// @upstream-comment 367
// /// disabled, updated or reloaded: subscribe to `EventKind::ExtensionsChanged`
// @upstream-comment 368
// /// to refresh what was derived from them. Needs `engines.openidea = "^1.4"`.
// @upstream-comment 369
// /// Fork a recorded native agent session into a new task in the open project,
// @upstream-comment 370
// /// returning the new task id (API 1.18). Requires the `agents` capability and an
// @upstream-comment 371
// /// invoking window. The session must belong to that window's project and have
// @upstream-comment 372
// /// been recorded in `cwd`; the host builds the fork invocation and names the
// @upstream-comment 373
// /// fork's session id for claude (codex assigns its own). `agent` is a
// @upstream-comment 374
// /// native provider (`claude` or `codex`). The new task's first turn continues the
// @upstream-comment 375
// /// recording as the agent's own fork. Needs `engines.openidea = "^1.18"`.
// END UPSTREAM COMMENT AUDIT
