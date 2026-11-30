// Preserved comments from crates/ide-plugin/src/wit_host.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module withost

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! The host side of the `openidea:plugin@1.0.0` world: bindings, resource
// @upstream-comment 2
// //! types and the implementation of every import. Capabilities are checked
// @upstream-comment 3
// //! here; a missing one returns `error::denied` (the plugin can degrade).
// @upstream-comment 4
// /// The optional `syntax-provider` export, bound on its own when present.
// @upstream-comment 5
// /// The optional `hover-actions` export, bound on its own when present.
// @upstream-comment 6
// /// The optional `completion-list-provider` export (API 1.16), bound on its own when present.
// @upstream-comment 7
// /// The optional `providers` export.
// @upstream-comment 8
// /// The optional `view-provider` export.
// @upstream-comment 9
// /// A project handle: its root and generation when borrowed.
// @upstream-comment 10
// /// A program a plugin started behind a handle (`process.start`); dropping the
// @upstream-comment 11
// /// handle ends it if it still runs.
// @upstream-comment 12
// /// A project-bound background WebSocket owned by this plugin instance.
// @upstream-comment 13
// /// Releasing the component resource closes the underlying transport.
// @upstream-comment 14
// /// A response body still arriving, owned by this plugin instance. Releasing
// @upstream-comment 15
// /// the component resource closes the connection.
// @upstream-comment 16
// /// The invoking window's focused editor.
// @upstream-comment 17
// /// The current call's invocation (read from [`StoreData`]).
// @upstream-comment 18
// /// Upper bound for a WebSocket handshake; the call's remaining time can make it shorter.
// @upstream-comment 19
// /// Filters of a `ui.pick-file` dialog, and extensions of each.
// @upstream-comment 20
// /// Most output one `poll` / `wait` hands out, per stream.
// @upstream-comment 21
// /// Most text one `write` puts into a process's stdin.
// @upstream-comment 22
// /// A guest's `error` as text (`denied: net:example.com`, `stale`, …).
// @upstream-comment 23
// /// `path` as the real path an `fs.read:…` grant covers, or what the plugin
// @upstream-comment 24
// /// should be told instead (`denied` naming the capability to declare).
// @upstream-comment 25
// /// The private plugin-dir and the install directory are readable without a
// @upstream-comment 26
// /// grant; writing still needs `fs.write` or the private dir.
// @upstream-comment 27
// /// The same for `fs.write:…`: a file that does not exist yet is resolved
// @upstream-comment 28
// /// through the directory it would be created in.
// @upstream-comment 29
// /// Private plugin-dir and install directory: readable without an `fs.read`
// @upstream-comment 30
// /// grant; `editor.open` / `open-location` may use them without project.read.
// @upstream-comment 31
// /// Asks the user and waits; the wait doesn't count against the call's
// @upstream-comment 32
// /// wall-clock budget.
// @upstream-comment 33
// /// The user's answer for a request to `host` under `net:ask`:
// @upstream-comment 34
// /// `Some(_)` allows it (`true`: the host is remembered). `None` when
// @upstream-comment 35
// /// nobody could be asked or the user refused. Commands and view actions pass
// @upstream-comment 36
// /// their window; background and scheduled calls ask nobody, so only an
// @upstream-comment 37
// /// already-allowed host connects there.
// @upstream-comment 38
// // The wait doesn't count against the call's wall-clock budget.
// @upstream-comment 39
// /// A status item with its checked menu (`ui.set-status-item-menu`).
// @upstream-comment 40
// /// APIs reserved for commands and events exclude code-action resolution.
// @upstream-comment 41
// /// Checks a status item's menu (`ui.set-status-item-menu`); the host checks that its commands are declared.
// @upstream-comment 42
// /// Checks `ui.notify` buttons; the host checks that their commands are declared.
// @upstream-comment 43
// // A plain notification has nothing the host could refuse.
// @upstream-comment 44
// // Kept as JSON text, which the windows parse into their context.
// @upstream-comment 45
// // Nothing to remove under an invalid key.
// @upstream-comment 46
// // Never unattended: not from an event handler, a web view message or a command
// @upstream-comment 47
// // another plugin ran through `command-runner` (its chain is not empty).
// @upstream-comment 48
// // The window may ask the user first: the wait doesn't count against the call's budget.
// @upstream-comment 49
// // A suggested file name only: the dialog starts where the user last was, never at a
// @upstream-comment 50
// // directory the plugin names.
// @upstream-comment 51
// // Only a project that is still open: a closed window's root is no project any more.
// @upstream-comment 52
// // Paths reach plugins in IPC form (`/` on Windows), as the UI's event paths do, so they compare as text.
// @upstream-comment 53
// // The bytes on disk: an unsaved text buffer does not apply, binary files are the point.
// @upstream-comment 54
// // The directories it goes in are created, like a new file in the project view.
// @upstream-comment 55
// /// A `project` resource's path: inside the resource's root, or — for a
// @upstream-comment 56
// /// project window group — inside any of its member roots (as the editor and
// @upstream-comment 57
// /// LSP resolve them). When no root accepts the path, the resource root's own
// @upstream-comment 58
// /// refusal is the error, as if there were no members.
// @upstream-comment 59
// /// [`Self::resolve_in_project`] for a content write's destination.
// @upstream-comment 60
// /// A background document edit is the only plugin operation that changes an
// @upstream-comment 61
// /// editor on behalf of a remote peer.  It therefore rejects links and IDE
// @upstream-comment 62
// /// control directories instead of using the normal read resolver.
// @upstream-comment 63
// /// Whether a `project` resource's path lands inside the resource's root or
// @upstream-comment 64
// /// any member of its workspace group, without requiring it to exist.
// @upstream-comment 65
// // Owned by the host for the duration of the call.
// @upstream-comment 66
// // Waiting for the window (saving, diffing) doesn't count against the call's budget.
// @upstream-comment 67
// /// Longest commit message a plugin may set.
// @upstream-comment 68
// /// The most paths one plugin watches outside one project (`events.watch-paths`).
// @upstream-comment 69
// // The call may now run for the background budget.
// @upstream-comment 70
// // A task that is still reporting is still working: the call gets another
// @upstream-comment 71
// // background budget, so long work isn't cut off at the first deadline
// @upstream-comment 72
// // while a task that goes quiet still is.
// @upstream-comment 73
// // At most ~10 updates per second reach the UI.
// @upstream-comment 74
// // Asking whether to stop is the same sign of life as reporting is.
// @upstream-comment 75
// /// Headroom reserved before `StoreData::deadline` so a timed-out host subprocess
// @upstream-comment 76
// /// or HTTP request can unwind as a recoverable `wit::Error` in guest code instead
// @upstream-comment 77
// /// of immediately tripping the Wasm epoch trap on re-entry.
// @upstream-comment 78
// /// Lets the running call reach `from` plus the background budget (the
// @upstream-comment 79
// /// longer of it and what was left), so a task that keeps saying it is alive
// @upstream-comment 80
// /// isn't cut off at the first deadline.
// @upstream-comment 81
// /// What is left of the running call's wall-clock budget (host operations
// @upstream-comment 82
// /// can't be interrupted by the epoch callback, so they get this as timeout).
// @upstream-comment 83
// /// Budget handed to a blocking host I/O call (`process.run`, `net.fetch`),
// @upstream-comment 84
// /// leaving room before `self.deadline` when possible so a timed-out I/O call
// @upstream-comment 85
// /// returns `Err` to the guest instead of trapping the Wasm instance.
// @upstream-comment 86
// /// Grants at most one short unwind window per call when a blocking host I/O
// @upstream-comment 87
// /// call failed at or near `self.deadline` without caller cancellation. An
// @upstream-comment 88
// /// error well before the deadline leaves the window for a later call.
// @upstream-comment 89
// /// The host request for `req` once its grants (asking under `net:ask`),
// @upstream-comment 90
// /// secrets and body size are checked: shared by `fetch` and `fetch-stream`.
// @upstream-comment 91
// // `net:ask`: an HTTPS (or loopback) host the manifest does not list
// @upstream-comment 92
// // may ask the user — commands and view actions from a window only. Plain
// @upstream-comment 93
// // HTTP elsewhere always needs `net.http:<host>`.
// @upstream-comment 94
// // A cancelled or failed question is not a refusal.
// @upstream-comment 95
// /// The `command` of `process.run-command` / `process.start`, checked: the
// @upstream-comment 96
// /// program is the one the user approved, the sizes stay in the limits.
// @upstream-comment 97
// /// The project a call runs in, when it named one.
// @upstream-comment 98
// /// `project.stat` and `fs.stat`: the metadata of `real`, named `shown` in errors.
// @upstream-comment 99
// /// A refused `fs` call as the plugin sees it: `denied` carries the capability
// @upstream-comment 100
// /// string, so the plugin can say exactly what its manifest lacks.
// @upstream-comment 101
// /// Files outside the open projects, gated by `fs.read:<path>` and
// @upstream-comment 102
// /// `fs.write:<path>` grants.
// @upstream-comment 103
// // One byte over: a file that grew past the limit is refused, not truncated.
// @upstream-comment 104
// // Sorted, so what a plugin picks doesn't depend on the disk's order.
// @upstream-comment 105
// /// The limits of a log tab, the same a web view's `open-log-tab` has.
// @upstream-comment 106
// /// Largest message between a plugin and its view's frame.
// @upstream-comment 107
// /// The optional `detail-provider` export.
// @upstream-comment 108
// /// The optional `commit-checker` export.
// @upstream-comment 109
// /// The optional `file-actions` export.
// @upstream-comment 110
// /// Paths belong to the UI machine, which can have a different OS than the plugin host.
// @upstream-comment 111
// // Components built for API 1.18 or later have a registration from an outdated
// @upstream-comment 112
// // handle refused; older ones keep registering whatever the generation.
// @upstream-comment 113
// /// An IPC connection owned by this plugin instance.
// @upstream-comment 114
// /// A desktop OAuth listener; its URI remains available after the one-shot wait.
// @upstream-comment 115
// /// Shared by `set` and `set-markdown`: both replace the same set-id namespace.
// @upstream-comment 116
// /// The longest method name and params a plugin may send a language server.
// @upstream-comment 117
// /// Optional API 1.5 run-target launch validation.
// @upstream-comment 118
// /// The optional `run-anything-provider` export (API 1.18), bound on its own when present.
// @upstream-comment 119
// /// The optional `run-configuration-completion` export (API 1.18), bound on its own when present.
// END UPSTREAM COMMENT AUDIT
