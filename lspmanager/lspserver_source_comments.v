// Preserved comments from crates/ide-lsp/src/server.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in lspserver_translation.json.
module lspmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! One configured server for a `(name, root)` pair and the state of its current instance.
// @upstream-comment 2
// /// An instance that stayed up this long ran fine: earlier crashes no longer count.
// @upstream-comment 3
// /// Diagnostics a server publishes for a transiently opened file shortly after
// @upstream-comment 4
// /// its `didClose` (analysis that was already running) are dropped too.
// @upstream-comment 5
// /// A live, initialized instance.
// @upstream-comment 6
// /// `workspace/didChangeWatchedFiles` registrations.
// @upstream-comment 7
// /// Binary not found; restart re-checks.
// @upstream-comment 8
// /// Gave up (spawn failure or repeated crashes); restart re-checks.
// @upstream-comment 9
// /// A file opened on the server by the client itself (not by the user) for the
// @upstream-comment 10
// /// duration of a request, e.g. to widen a references search.
// @upstream-comment 11
// /// Requests holding the file open.
// @upstream-comment 12
// /// The user opened the file meanwhile: its `didOpen` replaced ours.
// @upstream-comment 13
// /// Set while the server accepts `window/workDoneProgress/cancel` for it.
// @upstream-comment 14
// /// When the server last reported on this token; a task that stops reporting is stuck.
// @upstream-comment 15
// /// Last percentage, so a stalled task does not lose its bar.
// @upstream-comment 16
// /// Marked after the stale window of silence. The task stays visible, but no longer
// @upstream-comment 17
// /// counts as busy: the work may resume and finish in the same task.
// @upstream-comment 18
// /// Nothing came for `stale` and the task is not already marked: the work behind it is
// @upstream-comment 19
// /// blocked on something that never answers (an HTTP read with no response header, Maven
// @upstream-comment 20
// /// waiting for a repository). Its task must not hold the IDE while that lasts.
// @upstream-comment 21
// /// Configuration from the language definition.
// @upstream-comment 22
// /// `config` with the settings hook applied, as the current instance was launched.
// @upstream-comment 23
// /// The instance being initialized, from `initialized` until ready: registrations
// @upstream-comment 24
// /// sent right after `initialized` must not be lost.
// @upstream-comment 25
// /// Fired when the instance being started is abandoned (stop / restart while starting).
// @upstream-comment 26
// /// Consecutive crashes of short-lived instances.
// @upstream-comment 27
// /// When the current instance became ready: only time spent running counts as uptime,
// @upstream-comment 28
// /// not the time spent starting (an `initialize` that hangs for minutes is not a stable run).
// @upstream-comment 29
// /// Why the current instance's `initialize` failed, for the crash report.
// @upstream-comment 30
// /// What the editor shows per path: the pushed and the pulled diagnostics together.
// @upstream-comment 31
// /// `publishDiagnostics` per path.
// @upstream-comment 32
// /// `textDocument/diagnostic` reports per path, and the latest pull asked for each.
// @upstream-comment 33
// /// When diagnostics were last published per path (empty lists included).
// @upstream-comment 34
// /// Woken on every `publishDiagnostics` (Inspect Code waits on it).
// @upstream-comment 35
// /// Woken when an empty answer stops being suspect (see [`Server::indexing`]).
// @upstream-comment 36
// /// `experimental/serverStatus` (rust-analyzer): `None` until the server sends
// @upstream-comment 37
// /// one, then whether it is still loading the project.
// @upstream-comment 38
// /// Woken whenever a `$/progress` task ends or the server's loading state changes.
// @upstream-comment 39
// /// Classpath folders still missing after a full build (a module without output), so a
// @upstream-comment 40
// /// launch rebuilds for a missing output folder only once.
// @upstream-comment 41
// /// JDT retirement waits for launch and initialization cleanup, even before `Ready`.
// @upstream-comment 42
// /// The instance whose just registered external project is loading, until an open file's
// @upstream-comment 43
// /// diagnostics arrive (0: none).
// @upstream-comment 44
// /// jdtls sent `ServiceReady` on this instance: the project is imported.
// @upstream-comment 45
// /// kotlin-lsp's project import as the current instance last reported it.
// @upstream-comment 46
// /// Configuration of the current (or last) instance; the base config before the first launch.
// @upstream-comment 47
// /// The configured server's display name for the current (or last) instance.
// @upstream-comment 48
// // ---- instance state machine ----
// @upstream-comment 49
// /// Idle → Starting; returns the new generation.
// @upstream-comment 50
// // A crash report quotes only this instance's output, not its predecessors'.
// @upstream-comment 51
// /// Publishes instance `generation`'s import state unless a newer start replaced it; checked
// @upstream-comment 52
// /// under the state lock so it cannot land after [`Self::begin_start`]'s reset.
// @upstream-comment 53
// /// Starting → Missing/Failed, publishing the status the failed start reports
// @upstream-comment 54
// /// before waiters wake: a request that wakes on `Phase::Down` reads the status
// @upstream-comment 55
// /// to say why it has no server, and must not still see `Starting`.
// @upstream-comment 56
// /// Starting → Ready. False when the start was superseded or cancelled.
// @upstream-comment 57
// /// Records why instance `generation` failed to initialize, so its crash report says so.
// @upstream-comment 58
// /// Wakes requests waiting for the instance (after status and documents are in place).
// @upstream-comment 59
// /// The server will not run until something changes: its binary is missing, its
// @upstream-comment 60
// /// configuration can't launch it, or it crashed too often (or its build expired).
// @upstream-comment 61
// /// Servers that crashed and are about to restart are not given up on.
// @upstream-comment 62
// /// The instance told `initialized`, ready or not.
// @upstream-comment 63
// /// Generation `generation` once it was told `initialized`, ready or not.
// @upstream-comment 64
// /// The running instance if it is still generation `generation`.
// @upstream-comment 65
// /// Instance `generation` is starting or running: not stopped, crashed or replaced.
// @upstream-comment 66
// /// Work it reports before it is ready (a Gradle import answers `initialize` late) still counts.
// @upstream-comment 67
// /// Waits through startup or a planned restart; returns the instance once ready.
// @upstream-comment 68
// // Read both under the writer's lock: a restart can begin just after a wakeup.
// @upstream-comment 69
// /// Ready → Stopping, returning the instance to shut down. An in-flight
// @upstream-comment 70
// /// start is abandoned instead.
// @upstream-comment 71
// // invalidates the in-flight start
// @upstream-comment 72
// /// Cancelled when the current start is abandoned.
// @upstream-comment 73
// /// Retires a crashed instance before another generation can start. Intentional
// @upstream-comment 74
// /// closes belong to `end_stop`; a late supervisor must not clear its successor.
// @upstream-comment 75
// // Starting the same build again can't help: only an update can.
// @upstream-comment 76
// /// Records a crash; returns the backoff before restarting, or `None` once
// @upstream-comment 77
// /// [`MAX_RESTARTS`] instances in a row died before running [`STABLE_UPTIME`]
// @upstream-comment 78
// /// (a server that crashes on every start, however slowly, is not restarted forever).
// @upstream-comment 79
// /// An instance that never became ready has run for no time at all.
// @upstream-comment 80
// // ---- status ----
// @upstream-comment 81
// /// One drainer preserves event order, including when a sink reenters
// @upstream-comment 82
// /// the server. No state or manager lock is held across an external callback.
// @upstream-comment 83
// /// Ready ⇄ Busy depending on active `$/progress` tokens.
// @upstream-comment 84
// /// Whether the server reports work in progress (indexing, analysis). A task marked
// @upstream-comment 85
// /// stuck stays visible but no longer holds the server busy.
// @upstream-comment 86
// /// Whether the server says it is still loading the project, so an empty
// @upstream-comment 87
// /// answer may not be final. Only `serverStatus` tells: `$/progress` also
// @upstream-comment 88
// /// covers background work (indexing, builds) during which answers are final.
// @upstream-comment 89
// /// Records `experimental/serverStatus`: `quiescent` false while the project loads (also
// @upstream-comment 90
// /// set while vtsls loads an external project, see `external_project`).
// @upstream-comment 91
// /// Whether an empty search answer may only mean the server has not indexed the project
// @upstream-comment 92
// /// yet. jdtls' searches wait for its index themselves, and the progress it reports once
// @upstream-comment 93
// /// the project is imported is background work (builds, validation): only the import counts.
// @upstream-comment 94
// /// Records jdtls' `ServiceReady`.
// @upstream-comment 95
// /// Whether progress token `token` is still running on this instance.
// @upstream-comment 96
// /// Whether token `token` has reported nothing for `stale`.
// @upstream-comment 97
// /// Called after a `$/progress` task ended.
// @upstream-comment 98
// /// Woken when the next loading phase ends.
// @upstream-comment 99
// /// Waits until [`Server::indexing`] ends; false on timeout or cancellation.
// @upstream-comment 100
// /// Waits until no `$/progress` task is active, background work included (jdtls' builds,
// @upstream-comment 101
// /// rust-analyzer's `cargo check`), unlike [`Server::wait_indexed`]; false on timeout or
// @upstream-comment 102
// /// cancellation.
// @upstream-comment 103
// // ---- transiently opened files ----
// @upstream-comment 104
// /// Registers a holder of the transient file `path` on instance `generation`;
// @upstream-comment 105
// /// true when the caller must send `didOpen` (first holder).
// @upstream-comment 106
// /// Drops a holder of `path`; true when the caller must send `didClose`
// @upstream-comment 107
// /// (last holder, same instance, and the user did not open the file meanwhile).
// @upstream-comment 108
// /// The user opens `path` on instance `generation`: true when a transient
// @upstream-comment 109
// /// copy is open there and must be closed before the user's `didOpen`.
// @upstream-comment 110
// /// Whether diagnostics published for `path` belong to a transient copy
// @upstream-comment 111
// /// and must not reach the Problems view.
// @upstream-comment 112
// /// Delivers a snapshot report privately. Other transient files discard their reports.
// @upstream-comment 113
// // ---- bookkeeping ----
// @upstream-comment 114
// /// JetBrains preview builds (kotlin-lsp) refuse to run past their expiry date and
// @upstream-comment 115
// /// exit with "This build of kotlin-server has expired".
// @upstream-comment 116
// /// Records the diagnostics the server pushed for `path`; returns what the file now shows.
// @upstream-comment 117
// /// [`Server::set_diagnostics`] for a publication tagged with a document version older than
// @upstream-comment 118
// /// the text the server has now: shown, but not an answer for the current text, so
// @upstream-comment 119
// /// [`Server::last_published`] keeps its time.
// @upstream-comment 120
// /// Records a pulled report for `path` (`None` items: unchanged since `result_id`'s
// @upstream-comment 121
// /// predecessor); returns what the file now shows.
// @upstream-comment 122
// /// Forgets the pulled report of a closed file; `None` when there was none.
// @upstream-comment 123
// /// The `resultId` of the last report pulled for `path`.
// @upstream-comment 124
// /// Starts a pull for `path`, superseding earlier ones; see [`Server::is_latest_pull`].
// @upstream-comment 125
// /// When diagnostics for `path` were last published by this server.
// @upstream-comment 126
// /// Every published diagnostic, by file.
// @upstream-comment 127
// /// The current diagnostics of each file that has some.
// @upstream-comment 128
// /// A file's last `textDocument/diagnostic` report.
// @upstream-comment 129
// /// The last `n` stderr lines, led by the exception headline: Node.js / Python /
// @upstream-comment 130
// /// JVM crashes print the error first and a stack after it, so a plain tail
// @upstream-comment 131
// /// shows frames without saying what went wrong.
// @upstream-comment 132
// // A report puts the task back to work, whatever it was doing.
// @upstream-comment 133
// // Never ready: crashes after a slow start count however long the start took.
// @upstream-comment 134
// // Even crashes spread minutes apart count while each instance dies young.
// @upstream-comment 135
// // The race behind "jdtls is not ready (Starting)": a request woken by the
// @upstream-comment 136
// // phase change reads the status to say why it has no server, so the status
// @upstream-comment 137
// // must already be the failure's.
// @upstream-comment 138
// // A manual restart (after an update) starts it again.
// @upstream-comment 139
// // Any other crash is restarted.
// @upstream-comment 140
// // abandons the start and invalidates its generation
// @upstream-comment 141
// // Node.js 24 crash of vue-language-server (issue #25), verbatim shape.
// @upstream-comment 142
// // "Error" in prose is not a headline.
// END UPSTREAM COMMENT AUDIT
