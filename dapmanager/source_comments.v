// Preserved comments from crates/ide-dap/src/lib.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module dapmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Debug Adapter Protocol client.
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! [`DebugManager`] owns every debug session plus the per-file breakpoint
// @upstream-comment 4
// //! store (independent of sessions; sent to each session during configuration
// @upstream-comment 5
// //! and updated live). Sessions emit `IdeEvent::Debug`; the UI then pulls
// @upstream-comment 6
// //! threads, frames, scopes and variables on demand.
// @upstream-comment 7
// //!
// @upstream-comment 8
// //! All lines and columns in this API are 0-based; the client tells adapters
// @upstream-comment 9
// //! `linesStartAt1`/`columnsStartAt1` and converts at this edge.
// @upstream-comment 10
// /// The adapter name of a notebook kernel's own debugger (see [`DebugManager::start_over`]).
// @upstream-comment 11
// /// How a notebook cell's breakpoints are keyed: `vscode-notebook-cell:<notebook>#<cell>`.
// @upstream-comment 12
// /// DAP adapter name from `languages/*.toml` (or a built-in: codelldb, debugpy, js-debug, delve, netcoredbg).
// @upstream-comment 13
// /// `launch` or `attach`.
// @upstream-comment 14
// /// Adapter specific extra arguments as JSON text, merged into the launch request.
// @upstream-comment 15
// /// A `"cargo": {"args": [...], "filter": {"name", "kind"}}` entry builds with cargo
// @upstream-comment 16
// /// and launches the produced executable; `"debugServer": <port>` connects to an
// @upstream-comment 17
// /// adapter already listening on that local port (e.g. java-debug inside jdtls)
// @upstream-comment 18
// /// instead of starting one, `"debugServer": "host:port"` to one on another machine
// @upstream-comment 19
// /// (`dlv --headless`, `debugpy --listen`).
// @upstream-comment 20
// /// Logpoint message; when set the breakpoint logs instead of suspending.
// @upstream-comment 21
// /// A method breakpoint (DAP function breakpoint). `name` uses the adapter's syntax:
// @upstream-comment 22
// /// `pkg.Class#method` for java-debug, `pkg.Func` / `pkg.(*T).Method` for Delve, a plain
// @upstream-comment 23
// /// function name for debugpy and LLDB.
// @upstream-comment 24
// /// A field watchpoint (DAP data breakpoint) on a `dataId` from [`DebugManager::data_breakpoint_info`]
// @upstream-comment 25
// /// (java-debug ids, `Class#field`, stay valid across sessions).
// @upstream-comment 26
// /// `read`, `write` or `readWrite` (adapter default when unset).
// @upstream-comment 27
// /// Answer of `dataBreakpointInfo`: `data_id` is `None` when the value cannot be watched.
// @upstream-comment 28
// /// A call on the current line that Smart Step Into can enter (`stepInTargets`).
// @upstream-comment 29
// /// 0-based, when the adapter reports where the call is.
// @upstream-comment 30
// /// What a session's adapter supports, for enabling actions.
// @upstream-comment 31
// /// `setVariable` or `setExpression`.
// @upstream-comment 32
// /// HotSwap ("Reload Changed Classes"): java-debug's `redefineClasses` request.
// @upstream-comment 33
// /// The session debugs a JVM, so it has a Memory view; [`DebugManager::jvm_memory_classes`]
// @upstream-comment 34
// /// says why when it has no data (platform, remote JVM, ...).
// @upstream-comment 35
// /// The session has a JVM inspector: instances, fields and referrers while suspended. Can
// @upstream-comment 36
// /// change during the session ([`ide_core::event::DebugEvent::Capabilities`]).
// @upstream-comment 37
// /// The session can be asked for a heap dump ([`DebugManager::jvm_heap_dump`]).
// @upstream-comment 38
// /// The session debugs a page in a browser: js-debug's requests for pages apply
// @upstream-comment 39
// /// ([`DebugManager::js_set_custom_breakpoints`]).
// @upstream-comment 40
// /// The adapter evaluates expressions while the program runs, without a stack frame.
// @upstream-comment 41
// /// A stream chain can be traced while the program runs it ([`DebugManager::stream_trace`]).
// @upstream-comment 42
// /// Can change during the session, like `jvm_instances`.
// @upstream-comment 43
// /// The program's raw memory can be read ([`DebugManager::read_memory`]): the Memory View.
// @upstream-comment 44
// /// The program's machine code can be disassembled ([`DebugManager::disassemble`]): the Disassembly view.
// @upstream-comment 45
// /// Steps can move by one instruction ([`DebugManager::step_instruction`]).
// @upstream-comment 46
// /// Result of [`DebugManager::redefine_classes`].
// @upstream-comment 47
// /// Fully qualified names of the classes reloaded (empty: nothing had changed).
// @upstream-comment 48
// /// Adapters that implement java-debug's hot code replace protocol.
// @upstream-comment 49
// /// java-debug's `HotCodeReplaceEvent.changeType` (an enum name, or its numeric code).
// @upstream-comment 50
// /// `subtle` frames (library/generated) are collapsed in the UI.
// @upstream-comment 51
// /// The frame's program counter, for [`DebugManager::disassemble`] (DAP `instructionPointerReference`).
// @upstream-comment 52
// /// > 0 when expandable.
// @upstream-comment 53
// /// `value` is not computed yet (DAP `presentationHint.lazy`): the single variable that
// @upstream-comment 54
// /// `variables` returns for `variables_reference` holds the value and its children.
// @upstream-comment 55
// /// Where the value points to or is stored, for [`DebugManager::read_memory`] (DAP `memoryReference`).
// @upstream-comment 56
// /// A completion the adapter offers for an expression (DAP `completions`).
// @upstream-comment 57
// /// What to insert, when it differs from `label`.
// @upstream-comment 58
// /// DAP item type: `method`, `field`, `variable`, `class`, `keyword`, …
// @upstream-comment 59
// /// An exception breakpoint filter offered by an adapter (`exceptionBreakpointFilters`).
// @upstream-comment 60
// /// Enabled unless the user chose otherwise.
// @upstream-comment 61
// /// Exception filters of one session (see [`DebugManager::exception_filters`]).
// @upstream-comment 62
// /// Set when the session takes exception breakpoints on a chosen class.
// @upstream-comment 63
// /// What triggered a hot reload; `flutter debug_adapter` takes it as `reason`.
// @upstream-comment 64
// /// A live session, as listed by [`DebugManager::sessions`].
// @upstream-comment 65
// /// Set for child sessions started by the adapter (`startDebugging`).
// @upstream-comment 66
// /// One owner's breakpoints, kept without a session and sent when one of its sessions starts.
// @upstream-comment 67
// /// Who started a session. Every event of the session, and of the child sessions
// @upstream-comment 68
// /// its adapter starts, goes to `sink` only; `key` (e.g. a window label) scopes
// @upstream-comment 69
// /// listings such as [`DebugManager::sessions`].
// @upstream-comment 70
// /// Redefining many classes in a large JVM can take a while.
// @upstream-comment 71
// /// Session start order, for "the first session" semantics.
// @upstream-comment 72
// /// Breakpoints by owner (window): each window's sessions get only its own.
// @upstream-comment 73
// /// Explicit exception filter choices (filter id → enabled); unset filters use the adapter default.
// @upstream-comment 74
// /// In-flight stops, by session: a second Stop sets `stop_force`, the waiting one kills.
// @upstream-comment 75
// /// rdbg (Ruby's debug gem) starts the debuggee itself and ignores `launch`'s program,
// @upstream-comment 76
// /// arguments and environment: they go on its command line after `--` and into its process.
// @upstream-comment 77
// /// In a Bundler project it runs from the bundle, which must have `debug`: the debuggee then
// @upstream-comment 78
// /// loads that version, and the gems rdbg needs (irb is not a default gem from Ruby 3.5).
// @upstream-comment 79
// // With only a command, Ruby's exec treats it as shell text. Ruby entry points
// @upstream-comment 80
// // without arguments go through -S so spaces and metacharacters stay literal.
// @upstream-comment 81
// /// The Gemfile Bundler uses in `dir`: `BUNDLE_GEMFILE`, else the closest `Gemfile` / `gems.rb` from `dir` up.
// @upstream-comment 82
// /// Whether the lockfile of `gemfile` lists the `debug` gem.
// @upstream-comment 83
// // The bundle's gems are the lines indented by four spaces: `    debug (1.9.2)`.
// @upstream-comment 84
// /// Whether the debugged project depends on the Flutter SDK, so it must go
// @upstream-comment 85
// /// through `flutter debug_adapter` instead of the plain Dart one.
// @upstream-comment 86
// ///
// @upstream-comment 87
// /// `dart debug_adapter` cannot start a program that imports `dart:ui`, and only
// @upstream-comment 88
// /// the Flutter adapter answers `hotReload` / `hotRestart`. `dir` is the launch
// @upstream-comment 89
// /// `cwd`; the program's own directory is tried first because a module inside a
// @upstream-comment 90
// /// larger repository has its `pubspec.yaml` above the program, not above `cwd`.
// @upstream-comment 91
// /// `flutter debug_adapter` passes `toolArgs` on to `flutter run` / `flutter attach`.
// @upstream-comment 92
// /// The source a `navigate` tool event points at (1-based there). A `package:` location comes
// @upstream-comment 93
// /// with the file the adapter resolved it to.
// @upstream-comment 94
// /// debugpy hands a subprocess (`subProcess: true`, forked or spawned) over as an `attach` whose
// @upstream-comment 95
// /// `connect` is its own client listener: the child session is another connection to the running
// @upstream-comment 96
// /// adapter, as VS Code makes it, not a new adapter that would take that port for a debug server.
// @upstream-comment 97
// /// The name of a child session: the adapter's, or the parent's when it gives none. js-debug
// @upstream-comment 98
// /// names a browser page's session after the page the browser starts on, before the URL
// @upstream-comment 99
// /// loads (`about:blank`, or nothing in a new profile), which says nothing about what is debugged.
// @upstream-comment 100
// /// `extra_json` key naming the run whose JVM an attach debugs; IDE-side, never sent to the
// @upstream-comment 101
// /// adapter.
// @upstream-comment 102
// /// Builds the `launch`/`attach` arguments: our fields first, then `extra_json` merged on top.
// @upstream-comment 103
// // VS Code puts `type`, `request` and `name` in the arguments; js-debug picks launch
// @upstream-comment 104
// // or attach from `request` there, not from the DAP command.
// @upstream-comment 105
// /// Placeholder in launch arguments for a free local port, the same one everywhere in a
// @upstream-comment 106
// /// launch: Deno's `--inspect-wait=127.0.0.1:${freePort}` and js-debug's
// @upstream-comment 107
// /// `"attachSimplePort": "${freePort}"` (a `port` / `…Port` attribute that is only the
// @upstream-comment 108
// /// placeholder becomes a number; everything else stays a string, e.g. `env` values).
// @upstream-comment 109
// /// Replaces [`FREE_PORT_PLACEHOLDER`] in every string of `value` with `port()` (called once, if used).
// @upstream-comment 110
// /// Where a running adapter listens: `debugServer` of the launch arguments.
// @upstream-comment 111
// /// `None` for the loopback interface (an adapter inside a local process such as jdtls).
// @upstream-comment 112
// /// Removes `debugServer` (VS Code's "connect to a running adapter" attribute) from the
// @upstream-comment 113
// /// launch arguments: a port (`4711`, `"4711"`) on this machine, or `"host:port"` /
// @upstream-comment 114
// /// `"[v6]:port"` of a remote one (`dlv --headless`, `debugpy --listen`).
// @upstream-comment 115
// /// DAP stack frame → [`StackFrame`] (1-based → 0-based).
// @upstream-comment 116
// /// Filter ids to enable: explicit choices win (`adapter:filter`, then the bare filter id,
// @upstream-comment 117
// /// since adapters reuse ids such as `uncaught`), otherwise the adapter's default.
// @upstream-comment 118
// /// States of a file's line breakpoints that no session has been sent.
// @upstream-comment 119
// /// States for breakpoints no session has verified yet.
// @upstream-comment 120
// /// A step request's outcome; a failed one leaves no step pending, so the next stop keeps its reason.
// @upstream-comment 121
// /// Delve compiles the debuggee to `__debug_bin` in the session's cwd (in DAP mode a
// @upstream-comment 122
// /// temp-file name, `__debug_bin<digits>`; on Windows with `.exe` before the digits) and
// @upstream-comment 123
// /// removes it on a graceful exit — a shutdown it doesn't always reach, so the files pile up. Sweep
// @upstream-comment 124
// /// the leftovers once the session is down. Runs after `session_closed`, so Delve
// @upstream-comment 125
// /// has already exited or been killed and holds no file locks; a leftover of a
// @upstream-comment 126
// /// still-building run is removed on that run's own shutdown.
// @upstream-comment 127
// // `__debug_bin`, then `.exe` on Windows, then DAP mode's temp-file digits.
// @upstream-comment 128
// // Suffixes like `.go` are user files.
// @upstream-comment 129
// // Windows: a just-killed dlv / debuggee can still hold this session's
// @upstream-comment 130
// // binary while the previous one's lock is already gone, so one try
// @upstream-comment 131
// // leaves exactly the current leftover behind. Retry on a short back-off
// @upstream-comment 132
// // to outlast the handle release; a truly busy file is retried into the
// @upstream-comment 133
// // next run's sweep anyway.
// @upstream-comment 134
// /// A variable's or evaluation result's `memoryReference`.
// @upstream-comment 135
// /// A value that cannot be computed stays lazy, so the row can still be opened by hand.
// @upstream-comment 136
// /// Like [`new`](Self::new) with a custom way to start adapters (tests use in-memory adapters).
// @upstream-comment 137
// /// `owner`'s sessions that take breakpoint requests.
// @upstream-comment 138
// /// Live sessions of `owner` (all owners when `None`).
// @upstream-comment 139
// /// Whether `s` is live and currently suspended (a breakpoint, step or manual pause).
// @upstream-comment 140
// /// `None` when the session has ended.
// @upstream-comment 141
// /// The thread of `s`'s most recent stop, when the adapter named one.
// @upstream-comment 142
// /// All stored breakpoints of `owner`, for tools that list or edit them. Line breakpoints
// @upstream-comment 143
// /// are keyed by file; function and data breakpoints have no file.
// @upstream-comment 144
// /// Starts a session: spawns the adapter, `initialize`, `launch`/`attach`,
// @upstream-comment 145
// /// waits for `initialized`, sends breakpoints, then `configurationDone`.
// @upstream-comment 146
// /// Events of the session (including cargo build output) go to `owner` only.
// @upstream-comment 147
// /// [`start`](Self::start) with the adapter executable chosen by `custom_command`
// @upstream-comment 148
// /// (the configured command → a user-chosen executable, from settings).
// @upstream-comment 149
// /// [`start_with`](Self::start_with), the session arming [`Self::set_exception_class_breakpoints`]
// @upstream-comment 150
// /// through `exception_classes`.
// @upstream-comment 151
// /// [`start_with_exception_classes`](Self::start_with_exception_classes), cancelling a pending
// @upstream-comment 152
// /// pre-launch build, adapter launch or configuration when `cancel` is triggered.
// @upstream-comment 153
// // An IDE-side marker (never sent to the adapter): the session is a Flutter
// @upstream-comment 154
// // one regardless of what the working directory holds.
// @upstream-comment 155
// // Also IDE-side: the device to run on, should this turn out to be a Flutter session.
// @upstream-comment 156
// // Delve looks up Go before applying the debuggee's launch environment.
// @upstream-comment 157
// // Flutter: a project depending on the Flutter SDK needs `flutter debug_adapter`
// @upstream-comment 158
// // (the Dart adapter cannot start a program importing `dart:ui`, and hot reload
// @upstream-comment 159
// // is Flutter-only). Plain Dart projects keep the configured `dart`. Before
// @upstream-comment 160
// // `custom_command`, which picks the Flutter SDK setting's `flutter`.
// @upstream-comment 161
// // debugpy: run the adapter with the debuggee's interpreter (venvs carry their own debugpy),
// @upstream-comment 162
// // or with the launcher's when the debuggee runs through a manager (`uv run python`).
// @upstream-comment 163
// // GDB's DAP env replaces the entire inferior environment. Ordinary run overrides
// @upstream-comment 164
// // instead belong on the adapter process, which the inferior inherits. Explicit
// @upstream-comment 165
// // launch JSON keeps GDB's replacement semantics.
// @upstream-comment 166
// // Attach to a Node process started without `--inspect`: open its inspector first.
// @upstream-comment 167
// // VS Code passes the workspace folder: js-debug's default `outFiles` (where it looks
// @upstream-comment 168
// // for compiled code of a TypeScript breakpoint before it loads) is relative to it.
// @upstream-comment 169
// // Godot compares `project` with its own (resolved) project path: `/tmp/game` is
// @upstream-comment 170
// // rejected by an editor that opened `/private/tmp/game`.
// @upstream-comment 171
// // The Debug Console and Evaluate Expression take expressions, as with every other
// @upstream-comment 172
// // debugger; LLDB commands still run with a leading backtick.
// @upstream-comment 173
// /// Starts an `attach` session named `name` over `io`: a debugger reached without an
// @upstream-comment 174
// /// adapter process, such as a notebook kernel's over its control channel
// @upstream-comment 175
// /// ([`NOTEBOOK_ADAPTER`]). `arguments` is the `attach` request's. `notebook_cells`, the
// @upstream-comment 176
// /// prefix of a notebook's cell URIs, gives the session that notebook's cell breakpoints.
// @upstream-comment 177
// /// `startDebugging` reverse request: a child session on the same adapter.
// @upstream-comment 178
// // rdbg execs the debuggee in its own process and sends no DAP process event.
// @upstream-comment 179
// // Announced before the event loop runs, so it precedes every adapter event.
// @upstream-comment 180
// // kotlin-lsp sends `invalidated` either way.
// @upstream-comment 181
// // The Kotlin adapters ignore the resolved classpath and project runtime on launch.
// @upstream-comment 182
// // Both blocks below run before the Kotlin link replaces the JVM's address with its own.
// @upstream-comment 183
// // Launch/attach may wait for a slow runtime or a remote target. Let the adapter report
// @upstream-comment 184
// // failure; Stop cancels configuration and a closed connection fails the pending reply.
// @upstream-comment 185
// // Many adapters answer only after `configurationDone`, so don't wait for the reply yet.
// @upstream-comment 186
// // GDB 15 is the exception: its `launch` starts the program itself (14 runs at
// @upstream-comment 187
// // `configurationDone`, 16+ defers the launch there), so its launch waits below.
// @upstream-comment 188
// // Launched before `initialized`; give the adapter a moment to send it.
// @upstream-comment 189
// // A fresh adapter has no breakpoints, so a file with none enabled needs no request; the
// @upstream-comment 190
// // others go out together, as VS Code sends them, instead of one round trip per file.
// @upstream-comment 191
// // Breakpoint states follow the owner's first session.
// @upstream-comment 192
// // GDB 15: the breakpoints are in, so its `run` cannot miss them.
// @upstream-comment 193
// // A page reports its requests from here on. This is the earliest js-debug takes the
// @upstream-comment 194
// // request (before its answer to `launch` the page has no adapter and the request is
// @upstream-comment 195
// // never answered), and the page is already loading: its document and first scripts
// @upstream-comment 196
// // are not in the list.
// @upstream-comment 197
// // Not waited for here: the page runs on. A refusal is told to the Network view,
// @upstream-comment 198
// // which would otherwise wait for requests that never come.
// @upstream-comment 199
// /// The connection dropped (adapter exited or `shutdown` finished).
// @upstream-comment 200
// /// Ends a session: `terminate` (when asked and supported) → `disconnect` → kill.
// @upstream-comment 201
// // java-debug runs the program itself and pipes its stdout over DAP. A `disconnect`
// @upstream-comment 202
// // ends that DAP session, so every line the program writes while shutting down is lost.
// @upstream-comment 203
// // Ask the program to exit ourselves and keep the adapter attached until it has drained
// @upstream-comment 204
// // the console (`terminated`), as IDEA does with the process it owns.
// @upstream-comment 205
// // rdbg's terminate exits the Ruby process without terminating its children.
// @upstream-comment 206
// // A program suspended in the debugger cannot act on SIGTERM, and on macOS not even die of
// @upstream-comment 207
// // SIGKILL while the debugger holds it: it is killed (with what it started) and the adapter
// @upstream-comment 208
// // is told to end it. A killed program has no shutdown output to wait for.
// @upstream-comment 209
// // Signal before anything else: waiting on a request the adapter may not answer
// @upstream-comment 210
// // would delay the shutdown the console is supposed to show.
// @upstream-comment 211
// // java-debug sends `terminated` only after it has drained the program's console
// @upstream-comment 212
// // (it waits up to 5 s for the output pump). Close on the process id alone and the
// @upstream-comment 213
// // last shutdown lines are dropped, so wait for that event here.
// @upstream-comment 214
// // An adapter answers `disconnect` before the program it launched has exited, and that
// @upstream-comment 215
// // program keeps its port until it is gone. Reporting the session as terminated then
// @upstream-comment 216
// // lets Run start again into an occupied port, so wait for the program first — with the
// @upstream-comment 217
// // connection still open, so a second Stop can find the session and kill it.
// @upstream-comment 218
// // The adapter reports `terminated` only after it has drained the program's console
// @upstream-comment 219
// // (java-debug waits up to 5 s for the pump): closing before that drops the last
// @upstream-comment 220
// // shutdown lines from the console.
// @upstream-comment 221
// /// `owner`'s breakpoints are kept per file even without a session and sent when one of
// @upstream-comment 222
// /// its sessions starts. Returns states from its first live session, or unverified states.
// @upstream-comment 223
// /// Replaces all of `owner`'s line breakpoints with `files` (the window's whole list), sending
// @upstream-comment 224
// /// the files that changed to its sessions. A file the window no longer lists can't stay
// @upstream-comment 225
// /// behind and be sent to every later session, whatever made the two lists diverge (#6116).
// @upstream-comment 226
// /// Drops `owner`'s breakpoints (its window closed).
// @upstream-comment 227
// /// Refresh fallback copies after an editor save.
// @upstream-comment 228
// /// Last known verification states of a file's breakpoints (after `BreakpointsChanged`).
// @upstream-comment 229
// /// Exception filters offered by the adapter of each live session of `owner` (all when `None`).
// @upstream-comment 230
// /// Stores exception filter choices (filter id → enabled; kept without a session, applied on
// @upstream-comment 231
// /// start) and sends them to every configured session that offers exception filters.
// @upstream-comment 232
// /// Changes a variable's value: `setVariable` in its container, or `setExpression`
// @upstream-comment 233
// /// on its evaluate name when the adapter only supports that. Returns the new value.
// @upstream-comment 234
// // Before sending: a stop that overtakes the reply must not take the reply's ids as its own.
// @upstream-comment 235
// // java-debug fails the whole request when one frame's source lookup throws (on Windows,
// @upstream-comment 236
// // a CGLIB proxy's `<generated>` source against `sourcePaths`): the frames come one at a
// @upstream-comment 237
// // time instead, without the ones it cannot describe.
// @upstream-comment 238
// // ponytail: one request per frame; page around the failing ones if deep stacks get slow.
// @upstream-comment 239
// /// Computes a lazy variable's value (DAP `presentationHint.lazy`); any other variable, or one
// @upstream-comment 240
// /// whose value the adapter does not give as a single variable, comes back unchanged.
// @upstream-comment 241
// /// Evaluates in the `repl` context.
// @upstream-comment 242
// /// Evaluates with an explicit DAP context: `repl` (default), `watch`, `hover`, `clipboard`.
// @upstream-comment 243
// /// Completions for `text` at `line` / `column` (0-based, UTF-16) in the frame's scope; none
// @upstream-comment 244
// /// when the adapter doesn't offer them.
// @upstream-comment 245
// // DAP: a response without the flag continued every thread.
// @upstream-comment 246
// /// Types `text` into the terminal the session's program runs in (see [`ide_core::event::DebugEvent::ProgramInput`]).
// @upstream-comment 247
// /// Flutter's DAP adapter: injects the changed sources into the running app.
// @upstream-comment 248
// /// Not part of the DAP standard; adapters that do not know the request reject it.
// @upstream-comment 249
// /// Flutter's DAP adapter: restarts the app without preserving state.
// @upstream-comment 250
// /// Step Over / Into Instruction: a step by one machine instruction (DAP `granularity`).
// @upstream-comment 251
// // A step runs its thread; other threads stopped by their own events stay stopped.
// @upstream-comment 252
// /// Run to cursor: a temporary breakpoint at `line` (0-based) plus `continue`;
// @upstream-comment 253
// /// the file's real breakpoints are restored on the next stop. `force` (Force Run
// @upstream-comment 254
// /// to Cursor) also suspends every other breakpoint until then.
// @upstream-comment 255
// // Before touching breakpoints: a refused `continue` would leave them replaced.
// @upstream-comment 256
// /// Sends empty breakpoint lists (line, function, data) to `session` until its next
// @upstream-comment 257
// /// stop, when the stored ones are restored. `except` is left to the caller.
// @upstream-comment 258
// // While paused the adapter holds the stored lists: only files with something enabled change.
// @upstream-comment 259
// /// Re-sends what [`suspend_breakpoints`](Self::suspend_breakpoints) / run to cursor replaced.
// @upstream-comment 260
// /// Force Step Over: `next` with every breakpoint suspended until the step ends.
// @upstream-comment 261
// /// Step into a specific call of the current line (Smart Step Into).
// @upstream-comment 262
// /// Calls on the current line of `frame_id` that can be stepped into.
// @upstream-comment 263
// /// Reset Frame (IDEA's Drop Frame): `restartFrame`, so execution re-enters the frame.
// @upstream-comment 264
// /// `count` bytes (at most [`MAX_READ`]) from `offset` bytes after `memory_reference`, which
// @upstream-comment 265
// /// comes from a variable, an evaluation result or an earlier read's address.
// @upstream-comment 266
// /// `count` instructions (at most [`MAX_INSTRUCTIONS`]) from `before` instructions ahead of
// @upstream-comment 267
// /// `memory_reference` (a frame's instruction pointer or an instruction's address). Adapters that
// @upstream-comment 268
// /// cannot disassemble backwards start at the reference instead.
// @upstream-comment 269
// // GDB (up to 17 at least) answers a negative instruction offset with the instructions after
// @upstream-comment 270
// // the reference, or fails: only an answer with the reference in its place is used.
// @upstream-comment 271
// /// Class table of the session's JVM (`GC.class_histogram -all`, or counted by the debugger
// @upstream-comment 272
// /// while suspended where no histogram can be taken), with deltas against the session's
// @upstream-comment 273
// /// previous snapshot from the same source.
// @upstream-comment 274
// /// Writes a heap dump of the session's JVM to `dir/dump.hprof`, one class-table or dump
// @upstream-comment 275
// /// request per session at a time. Anything but `Ready` deletes `dir`, unless `s` is not a
// @upstream-comment 276
// /// session. On `cancel` the result is `Cancelled` at once, while a dump the JVM is writing
// @upstream-comment 277
// /// still holds the session's turn until the JVM answers.
// @upstream-comment 278
// /// `Thread.print -l` of the session's JVM, taking the session's class-table turn, and on JDK
// @upstream-comment 279
// /// 21+ the JSON dump written into `json_dir`. A JVM the debugger holds suspended is asked
// @upstream-comment 280
// /// only when it is 17 or later and its listener already runs: otherwise the request would hang
// @upstream-comment 281
// /// until the program resumes.
// @upstream-comment 282
// /// `Thread.print -l` of `pid`, the JVM of `run`, when a live session debugs it (a build
// @upstream-comment 283
// /// tool's run started for Debug, Attach to Process): taken as [`Self::jvm_thread_dump`] takes
// @upstream-comment 284
// /// it, under that session's turn and suspension, so a suspended JVM is not asked for the JSON
// @upstream-comment 285
// /// dump either. `None` when no session debugs `pid`.
// @upstream-comment 286
// /// A session attached to `run` first: one whose JVM is not located yet (its attach-time scan
// @upstream-comment 287
// /// found no listener) still holds `pid`.
// @upstream-comment 288
// /// Gives the session the backend for [`Self::jvm_memory_instances`] and the debugger's class
// @upstream-comment 289
// /// counts; the UI is told to reload the session's capabilities.
// @upstream-comment 290
// /// Up to `limit` (clamped to `1..=MAX_INSTANCES`) instances of `class_name` while suspended.
// @upstream-comment 291
// /// Objects that point at `object`; `limit` 0 means `DEFAULT_REFERRERS`, at most `MAX_REFERRERS`.
// @upstream-comment 292
// /// Gives the session the backend for [`Self::stream_trace`] (used by java-debug sessions
// @upstream-comment 293
// /// only); the UI is told to reload the session's capabilities.
// @upstream-comment 294
// /// Traces the stream chain `plan` (the JSON of `ide_streams::RealRunPlan`) while the program
// @upstream-comment 295
// /// runs it, from `thread_id` stopped where the chain starts. Leaves the thread stopped right
// @upstream-comment 296
// /// after the chain's terminal operation. `cancel` stops keeping records; the program runs on.
// @upstream-comment 297
// /// Ends the running terminal operation by interrupting its thread, then by throwing into it.
// @upstream-comment 298
// /// `None` when no trace runs.
// @upstream-comment 299
// /// HotSwap: reloads the classes compiled since the session started (or since the
// @upstream-comment 300
// /// last reload) into the debuggee (java-debug `redefineClasses`).
// @upstream-comment 301
// /// Stores `owner`'s method breakpoints (kept without a session, sent on start) and sends them
// @upstream-comment 302
// /// to each of its configured sessions whose adapter supports them. States from the first one.
// @upstream-comment 303
// /// Stores `owner`'s field watchpoints and sends them to each of its configured sessions that
// @upstream-comment 304
// /// supports them.
// @upstream-comment 305
// /// Whether (and how) `name` in the variables container `container` can be watched.
// @upstream-comment 306
// /// Stops every session `key` started: the window that opened the project is closing.
// @upstream-comment 307
// /// Stops every debug session started from `root` or below — closing a project stops the
// @upstream-comment 308
// /// programs it launched even when the session's owner key does not name the window doing
// @upstream-comment 309
// /// the closing (window groups, auxiliary windows).
// @upstream-comment 310
// /// Stops a session and its child sessions. A second Stop while the first one waits kills
// @upstream-comment 311
// /// the program instead of waiting for it — even after the adapter dropped the session.
// END UPSTREAM COMMENT AUDIT
