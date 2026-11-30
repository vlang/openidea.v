// Preserved comments from crates/ide-plugin/src/runtime.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module pluginruntime

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Wasmtime glue for the `openidea:plugin@1.0.0` world (`wit/`): one shared
// @upstream-comment 2
// //! engine, one `Store` per plugin. Everything a call may do outside the
// @upstream-comment 3
// //! sandbox goes through [`HostApi`], implemented by the host; the imports
// @upstream-comment 4
// //! themselves are in `wit_host`.
// @upstream-comment 5
// /// The API version of the world above, `major.minor` of [`host_api`].
// @upstream-comment 6
// /// The most text, and the most PNG bytes, `ui.read-clipboard` returns.
// @upstream-comment 7
// /// Message of a call interrupted through [`Runtime::cancel_handle`].
// @upstream-comment 8
// /// What plugin code may ask of the IDE, per plugin. Implemented by the host,
// @upstream-comment 9
// /// which routes notifications and status items to windows and edits to open
// @upstream-comment 10
// /// documents. Capabilities are already checked when these are called.
// @upstream-comment 11
// /// Where `settings.open` / `settings.open-permissions` take the user.
// @upstream-comment 12
// /// The plugin's settings node, or the declared sub-page with this id.
// @upstream-comment 13
// /// Settings › Plugins with the plugin's permissions in view.
// @upstream-comment 14
// /// Creates/replaces this plugin's non-secret project connection settings.
// @upstream-comment 15
// /// Removes only an owned data source and its credentials.
// @upstream-comment 16
// /// Private ids of only this plugin's sources.
// @upstream-comment 17
// /// Writes a password to the Database credential store, without a read path.
// @upstream-comment 18
// /// Requests normal connection/introspection in the invoking project's window.
// @upstream-comment 19
// /// Sends `method` to the running language server named `server` of the project at
// @upstream-comment 20
// /// `root`: a request (the result as JSON), or with `notify` a notification (`null`).
// @upstream-comment 21
// /// `params` is JSON. Never starts a server.
// @upstream-comment 22
// /// The flat dependency graph of the Maven / Gradle builds of the project at `root`
// @upstream-comment 23
// /// (of the module `module` only, when given), as the IDE last resolved it; never runs
// @upstream-comment 24
// /// a build tool.
// @upstream-comment 25
// /// Stdio argv only; no URL or bearer token.
// @upstream-comment 26
// /// What other plugins contributed to `point`, as (plugin id, JSON). Only the
// @upstream-comment 27
// /// plugin that declares the point may read it.
// @upstream-comment 28
// /// Registers a project-scoped wrapper after validating its process grant and pin.
// @upstream-comment 29
// /// Withdraws this plugin's target, preserving the user's remembered prompt answer.
// @upstream-comment 30
// /// Starts one of this plugin's configurations in a window.
// @upstream-comment 31
// /// Opens/reuses a keyed terminal, retained across idle instance reclamation; `cwd`
// @upstream-comment 32
// /// (API 1.18) is a directory relative to the window's project root.
// @upstream-comment 33
// /// Writes only to an owned, live terminal.
// @upstream-comment 34
// /// Opens a content tab through the shared editor implementation.
// @upstream-comment 35
// /// Opens a diff of two texts in the invoking window; a `None` side doesn't exist.
// @upstream-comment 36
// /// Answers a content action in the invoking window.
// @upstream-comment 37
// /// The invoking window's editors.
// @upstream-comment 38
// /// Opens a validated file and optionally selects a range.
// @upstream-comment 39
// /// Changes the selections, or reveals a range, only in an editor of this window.
// @upstream-comment 40
// /// Find in Files with the project's document overlay.
// @upstream-comment 41
// /// Window-reported Problems view snapshot.
// @upstream-comment 42
// /// Replace or clear an editor decoration set.
// @upstream-comment 43
// /// Replace or clear a tree decoration set.
// @upstream-comment 44
// /// Replace all `(path, icon)` entries of a tree decoration set at once (API 1.8).
// @upstream-comment 45
// /// Fork a recorded native agent session into a new task in the invoking
// @upstream-comment 46
// /// window's project, returning the new task id (API 1.18).
// @upstream-comment 47
// /// Trusted repository history.
// @upstream-comment 48
// /// Trusted repository attribution, including unsaved documents.
// @upstream-comment 49
// /// Trusted repository working-tree patch, bounded to 4 MiB.
// @upstream-comment 50
// /// Shows a notification; `actions` name commands the plugin declares.
// @upstream-comment 51
// /// [`HostApi::notify`] in the most recently focused window of the open project at
// @upstream-comment 52
// /// `root`; not-found (and nothing shown) once it has closed.
// @upstream-comment 53
// /// The clipboard of the machine `client`'s window runs on, as that window reads it;
// @upstream-comment 54
// /// waits for the window until `cancel` fires.
// @upstream-comment 55
// /// Shows `prompt` in `client`'s window and waits for the answer until the
// @upstream-comment 56
// /// user gives one or `cancel` fires: the chosen keys (`QuickPick`), the
// @upstream-comment 57
// /// text (`Input`, one element) or any value (`Confirm`: OK); `None` when
// @upstream-comment 58
// /// dismissed.
// @upstream-comment 59
// /// Brings the plugin's declared view to the front in `client`'s window.
// @upstream-comment 60
// /// Opens Settings in `client`'s window at one of the plugin's own pages
// @upstream-comment 61
// /// (`settings.open`, `settings.open-permissions`).
// @upstream-comment 62
// /// Whether this stable id is a command declared by this plugin.
// @upstream-comment 63
// /// Executes a stable command in the invoking window and waits for its result.
// @upstream-comment 64
// /// Appends text, or clears (`None`), in a plugin-owned output channel.
// @upstream-comment 65
// /// Reveals an output channel in the invoking window.
// @upstream-comment 66
// /// Checks manifest minimum API requirements for new declarations or subscriptions.
// @upstream-comment 67
// /// Sets (`Some`) or removes the plugin's status bar item `id`.
// @upstream-comment 68
// /// Checks a status item menu before it is set: its actions name commands the plugin declares.
// @upstream-comment 69
// /// Sets or removes the status override in the invoking window.
// @upstream-comment 70
// /// Replaces the plugin's console highlight rules (API 1.12); empty removes them.
// @upstream-comment 71
// /// Sets (`Some`, validated JSON text) or removes the plugin's context key,
// @upstream-comment 72
// /// for window `client` (every window if `None`).
// @upstream-comment 73
// /// Roots of the open projects.
// @upstream-comment 74
// /// Roots of the workspace members attached to the project at `root` (a
// @upstream-comment 75
// /// project window group's folders, as the editor and LSP resolve them).
// @upstream-comment 76
// /// Empty for a plain project.
// @upstream-comment 77
// /// The most specific open project containing a document (including a new file).
// @upstream-comment 78
// /// Searches the current in-memory index of an open project.
// @upstream-comment 79
// /// Unsaved text of an open editor's file.
// @upstream-comment 80
// /// Version and text of the open document at `path`.
// @upstream-comment 81
// /// Applies edits to the open document at `path` if it is still at `version`.
// @upstream-comment 82
// /// Sets, or (`None`) deletes.
// @upstream-comment 83
// /// The commit being prepared in `client`'s window (`None`: no repository),
// @upstream-comment 84
// /// waiting for the window until `cancel` fires.
// @upstream-comment 85
// /// Replaces the commit message of `client`'s window if its draft is still at
// @upstream-comment 86
// /// `revision` (else [`HostError::Stale`]).
// @upstream-comment 87
// /// Subscribes to (or unsubscribes from) a kind of workbench event.
// @upstream-comment 88
// /// Project files matching `glob` (root-relative), at most `limit`.
// @upstream-comment 89
// /// Replaces the plugin's diagnostics for `path`.
// @upstream-comment 90
// /// Performs `request` (its host is granted), filling in secret placeholders.
// @upstream-comment 91
// /// As [`HostApi::fetch`], returning once the headers arrive (`request.timeout`
// @upstream-comment 92
// /// bounds only that wait); the body is read with [`HostApi::http_stream_read`].
// @upstream-comment 93
// /// The next body bytes of an owned stream, at most `max`: empty and not done
// @upstream-comment 94
// /// when nothing arrived within `timeout`; `true` once the body has ended.
// @upstream-comment 95
// /// Closes an owned stream, including when its resource is dropped.
// @upstream-comment 96
// /// The `net:ask` answer for a request to HTTPS host `host` of this plugin
// @upstream-comment 97
// /// (`subject`): `Some(true)` allowed and remembered (a host the user
// @upstream-comment 98
// /// already allowed connects without asking again, also in the background),
// @upstream-comment 99
// /// `Some(false)` allowed for this request only, `None` refused — also when
// @upstream-comment 100
// /// nobody could be asked (`client` is `None` outside commands and native view actions).
// @upstream-comment 101
// /// Stores or deletes a secret declared by this plugin; never returns its value.
// @upstream-comment 102
// /// Creates a desktop loopback listener and returns its handle and redirect URI.
// @upstream-comment 103
// /// Awaits a browser redirect, excluded from the caller's execution budget.
// @upstream-comment 104
// /// Releases a desktop listener when its resource or plugin stops.
// @upstream-comment 105
// /// Connects to an approved host-local socket; owned by this plugin instance.
// @upstream-comment 106
// /// Writes to an owned IPC connection.
// @upstream-comment 107
// /// Reads from an owned IPC connection, empty on timeout or EOF.
// @upstream-comment 108
// /// Closes an owned IPC connection, including when its resource is dropped.
// @upstream-comment 109
// /// Runs the approved file of `process:<program>` with `cmd.env` added to
// @upstream-comment 110
// /// the inherited environment, and waits.
// @upstream-comment 111
// /// Runs `cmd` with configurable capture options (API 1.15).
// @upstream-comment 112
// /// Delivers every event of `kind`, dropping its path filter.
// @upstream-comment 113
// /// Delivers `kind` (`file-opened`, `file-saved`, `files-changed`) only for matching paths.
// @upstream-comment 114
// /// Delivers `kind` with optional debounce window in milliseconds (API 1.18).
// @upstream-comment 115
// /// Monotonically increasing project generation (API 1.18).
// @upstream-comment 116
// /// Replaces what this plugin watches outside `project` for the window `client`
// @upstream-comment 117
// /// (API 1.18): `paths` are real paths an `fs.read` grant covers, already checked.
// @upstream-comment 118
// /// Empty stops watching.
// @upstream-comment 119
// /// Starts `cmd` and returns the handle to it without waiting.
// @upstream-comment 120
// /// Starts `cmd` with streaming options (API 1.15).
// @upstream-comment 121
// /// What process `id` printed since the last call, each stream at most
// @upstream-comment 122
// /// `max` bytes (the rest waits for the next call), and its status once it
// @upstream-comment 123
// /// ended.
// @upstream-comment 124
// /// Writes `text` to the stdin of process `id`.
// @upstream-comment 125
// /// Closes the stdin of process `id`.
// @upstream-comment 126
// /// Ends process `id`; not an error if it already ended.
// @upstream-comment 127
// /// Forgets the handle and ends its process if it still runs.
// @upstream-comment 128
// /// Waits up to `timeout` for process `id` to end (`ZERO` only checks) and
// @upstream-comment 129
// /// returns what it printed meanwhile with its status once it ended.
// @upstream-comment 130
// /// Starts a progress indicator; cancelling it from the UI cancels `cancel`.
// @upstream-comment 131
// /// The plugin's view (or custom editors) `view` must be rendered again.
// @upstream-comment 132
// /// A message for the script of the `html` body of `view`.
// @upstream-comment 133
// /// Opens a terminal in `client`'s window running the approved file of
// @upstream-comment 134
// /// `process:<program>` in `cwd`.
// @upstream-comment 135
// /// Opens a log tab `key` in `client`'s window following `log` (already
// @upstream-comment 136
// /// checked against the plugin's grants and limits).
// @upstream-comment 137
// /// The IDE's UI language as a BCP 47 tag.
// @upstream-comment 138
// /// A setting of the plugin as JSON (project over global over the schema default).
// @upstream-comment 139
// /// Reads and decodes a text file outside the project, whose real path an
// @upstream-comment 140
// /// `fs.read` grant already covers: the unsaved buffer wins, then the disk.
// @upstream-comment 141
// /// `max` bounds the bytes read.
// @upstream-comment 142
// /// The plugin's private directory, independent of the current invocation.
// @upstream-comment 143
// /// The plugin's install / package directory (read-only for the guest).
// @upstream-comment 144
// /// Replaces the text of a file whose real path the caller already checked:
// @upstream-comment 145
// /// in one step, keeping its encoding and BOM (a new file is UTF-8). Refused
// @upstream-comment 146
// /// while an editor holds unsaved changes for it.
// @upstream-comment 147
// /// Replaces the bytes of a file whose real path the caller already checked,
// @upstream-comment 148
// /// in one step. Refused while an editor holds unsaved changes for it.
// @upstream-comment 149
// /// Shared compilation engine plus an epoch ticker thread for wall-clock limits.
// @upstream-comment 150
// // Cranelift caches fuel in a JIT local across `new_epoch` yields and only
// @upstream-comment 151
// // reloads `VMStoreContext::fuel_consumed` across host import calls, so
// @upstream-comment 152
// // `tasks` host calls refill `StoreContextMut::set_fuel` directly on return.
// @upstream-comment 153
// /// Compiles `wasm`, or loads it precompiled from `cache_dir`: the key is the module's hash plus the engine's compatibility hash,
// @upstream-comment 154
// /// so an engine upgrade simply misses and recompiles. Cache failures only
// @upstream-comment 155
// /// cost the compilation.
// @upstream-comment 156
// // SAFETY: the cache directory belongs to the IDE (inside its plugins
// @upstream-comment 157
// // directory) and is written only by `store_precompiled` below from
// @upstream-comment 158
// // components this engine compiled; a corrupt file fails validation.
// @upstream-comment 159
// /// Fills the cache for `wasm` if needed (background warm-up). Returns the
// @upstream-comment 160
// /// cache file name, to keep it when pruning.
// @upstream-comment 161
// /// Rejects a component this host can't run, with a message that says what
// @upstream-comment 162
// /// to do: one importing interfaces outside the plugin API and WASI, or one
// @upstream-comment 163
// /// built for a plugin API this host doesn't implement (another major, or a
// @upstream-comment 164
// /// newer minor), or one that doesn't link: an import the host lacks or
// @upstream-comment 165
// /// declares with another type (same API version, different WIT), or a
// @upstream-comment 166
// /// missing plugin export. Returns the API version the component was built
// @upstream-comment 167
// /// for (`None`: it uses no plugin interface).
// @upstream-comment 168
// /// Explains a component that doesn't link against this host's plugin API.
// @upstream-comment 169
// /// Interface names of the plugin API start with this (`openidea:plugin/log@1.0.0`).
// @upstream-comment 170
// /// The plugin API this host implements: the version of the `wit/` package.
// @upstream-comment 171
// /// The plugin API version a component was built for: the highest version on
// @upstream-comment 172
// /// its `openidea:plugin/*` imports and exports. An unversioned plugin
// @upstream-comment 173
// /// interface is an error, since nothing could tell compatible hosts apart.
// @upstream-comment 174
// /// A component built for `built_for` runs on a host implementing `host` when
// @upstream-comment 175
// /// the major versions match and the host's minor is at least as new (1.x only
// @upstream-comment 176
// /// adds; patches change no interface; 0.x makes no promise, so there every
// @upstream-comment 177
// /// minor is its own API).
// @upstream-comment 178
// // Unique per write: two threads may store the same component at once, and a
// @upstream-comment 179
// // shared temporary file could be renamed into place half written.
// @upstream-comment 180
// /// Interrupts the running call: the epoch callback traps on `flag`, host
// @upstream-comment 181
// /// operations (a fetch) watch `token`. Reset when a call starts.
// @upstream-comment 182
// /// Cooperative cancellation: host operations (`net`, `process`, fetch)
// @upstream-comment 183
// /// return `cancelled` and tasks report it; the guest keeps its instance.
// @upstream-comment 184
// /// The running call is interrupted at the next epoch tick past this.
// @upstream-comment 185
// /// Wall-clock limit of the running call (for the message).
// @upstream-comment 186
// /// The running call is a command or an event.
// @upstream-comment 187
// /// The user ran it: a command, or a view action other than a web view message.
// @upstream-comment 188
// /// Gates what must not happen unattended (`net:ask` prompts, reading the clipboard).
// @upstream-comment 189
// /// Editor window for pick, pick-many, input and confirm during action resolution.
// @upstream-comment 190
// /// Tasks begun by the running call and not ended yet.
// @upstream-comment 191
// /// One-shot unwind window after a blocking host I/O call times out.
// @upstream-comment 192
// /// Fuel budget active for the running call (scales when a background task begins).
// @upstream-comment 193
// /// New guest stderr output since the last call (panic messages, eprintln!).
// @upstream-comment 194
// /// A call failed: either the plugin returned an error (it stays usable) or it
// @upstream-comment 195
// /// trapped / ran out of budget (the instance is poisoned and must be dropped).
// @upstream-comment 196
// /// The plugin returned an error.
// @upstream-comment 197
// /// The instance trapped (panic, fuel, memory, timeout) and is unusable.
// @upstream-comment 198
// /// An error a plugin returned (the API's `error` variant).
// @upstream-comment 199
// /// A capability it needs is not granted.
// @upstream-comment 200
// /// The user cancelled, or the plugin is being stopped.
// @upstream-comment 201
// /// Whether this is the plugin failing, as opposed to an outcome the
// @upstream-comment 202
// /// user or the host caused (cancelling, a missing grant, bad input).
// @upstream-comment 203
// /// Capabilities granted to the plugin.
// @upstream-comment 204
// /// Whose grant this is (installed id, or the package directory of a
// @upstream-comment 205
// /// linked or project plugin): what `net:ask` answers are remembered for.
// @upstream-comment 206
// /// What the component exports: the `plugin` world, plus optional interfaces.
// @upstream-comment 207
// /// Most results one syntax call may return (more are dropped).
// @upstream-comment 208
// /// Most events per delivered batch.
// @upstream-comment 209
// // No preopened dirs, env, args or network: host imports are the only way out.
// @upstream-comment 210
// // Checked every epoch tick: the per-call deadline and cancellation.
// @upstream-comment 211
// /// Run Anything entries for `text` (API 1.18); none without the export.
// @upstream-comment 212
// /// Runs a Run Anything line (API 1.18): whether the plugin claimed it.
// @upstream-comment 213
// /// Completions for `field` of this plugin's configuration `config` (API 1.18); none
// @upstream-comment 214
// /// without the export. Items whose range falls outside `text` are dropped.
// @upstream-comment 215
// /// Missing optional validators allow the launch without a guest call.
// @upstream-comment 216
// /// Complete configurations from the optional API 1.18 export, else API 1.9, else API 1.4.
// @upstream-comment 217
// /// Selects tests under the same budget as the test parser.
// @upstream-comment 218
// /// One editor-budget batch of a plugin test parser.
// @upstream-comment 219
// /// The component exports `syntax-provider`.
// @upstream-comment 220
// /// Completion items and whether the plugin marked them incomplete: from the
// @upstream-comment 221
// /// `completion-list-provider` export (API 1.16) when the plugin has it, else
// @upstream-comment 222
// /// from `providers.completion`, which is never incomplete.
// @upstream-comment 223
// /// The edits of an action `provide_code_actions` returned with `data`.
// @upstream-comment 224
// /// Content of a view or custom editor (`invocation.editor`: its document).
// @upstream-comment 225
// /// An on-demand category query, always non-interactive and bounded.
// @upstream-comment 226
// /// Project routes, with an explicit project invocation and background budget.
// @upstream-comment 227
// /// The Services pane of node `key` of the plugin's services view `view`.
// @upstream-comment 228
// /// Runs the plugin's before-commit check `check` on `draft`.
// @upstream-comment 229
// /// A user action in a view or custom editor.
// @upstream-comment 230
// /// Delivers a batch of events (from the window in `invocation`).
// @upstream-comment 231
// /// Best effort; errors are logged.
// @upstream-comment 232
// /// Interrupts the running call when cancelled (the instance is then
// @upstream-comment 233
// /// poisoned, like after a timeout). Reset when the next call starts.
// @upstream-comment 234
// // Tasks don't outlive the call that began them.
// @upstream-comment 235
// // Typically the panic message: "panicked at src/lib.rs:1:2:\nboom".
// @upstream-comment 236
// /// Most items one provider call may return (more are dropped).
// @upstream-comment 237
// /// Resets the budgets for the next call: fuel, deadline, cancellation.
// @upstream-comment 238
// // The callback above runs every tick and decides.
// @upstream-comment 239
// /// Most table rows one render returns (and a viewport asks for).
// @upstream-comment 240
// /// Most tree / list items and form fields per view.
// @upstream-comment 241
// /// Most additional edits of a completion item.
// @upstream-comment 242
// /// A `table` body carried by the `other` case (the sortable variant, plugins/
// @upstream-comment 243
// /// README.md §10): the usual table fields as JSON plus `sort`, the column the
// @upstream-comment 244
// /// plugin orders by and the direction, or null. Anything unparsable degrades
// @upstream-comment 245
// /// like a body this host doesn't know.
// @upstream-comment 246
// // The plain body predates sortable headers; `other` kind `table` opts in.
// @upstream-comment 247
// // A sortable table's header click, as an `other` view-event (plugins/
// @upstream-comment 248
// // README.md §10): the SDKs decode the kinds they know.
// @upstream-comment 249
// /// [`Self::language_feature_call`] for an editor of the project at `project`, which the
// @upstream-comment 250
// /// call has as its invocation's project (`workspace.project-of` prefers it).
// @upstream-comment 251
// /// Gutter actions of `doc`, open in an editor of the project at `project`.
// @upstream-comment 252
// /// Hover actions of `doc`, open in an editor of the project at `project`.
// @upstream-comment 253
// /// Optional MCP export, with the same wall-clock and fuel budgets as commands.
// @upstream-comment 254
// // No sort yet: still clickable headers, just no arrow.
// @upstream-comment 255
// // Broken JSON degrades like any body the host doesn't know.
// END UPSTREAM COMMENT AUDIT
