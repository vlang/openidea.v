// Preserved comments from crates/ide-core/src/process.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module childprocess

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Child-process helpers shared by every crate that spawns tools.
// @upstream-comment 2
// /// The IDE's askpass helper may answer with saved credentials only.
// @upstream-comment 3
// /// Windows `CREATE_NO_WINDOW` creation flag, for call sites that combine it
// @upstream-comment 4
// /// with other flags (and then call [`host_env`] themselves). Prefer [`prepare`] otherwise.
// @upstream-comment 5
// /// Readies `cmd` for spawning any child (java, node, curl, git, a language server, ...).
// @upstream-comment 6
// /// For a `tokio::process::Command`, pass `cmd.as_std_mut()`.
// @upstream-comment 7
// ///
// @upstream-comment 8
// /// - Windows: release builds use the GUI subsystem, so without `CREATE_NO_WINDOW` every
// @upstream-comment 9
// ///   console child flashes a `cmd` window. Batch files also need a PATH small enough for cmd.
// @upstream-comment 10
// /// - Linux AppImage, reloaded and project variables: see [`host_env`].
// @upstream-comment 11
// ///
// @upstream-comment 12
// /// Explicit variables take precedence over the host environment. Call after setting
// @upstream-comment 13
// /// `current_dir` and any explicit `PATH`, and before `env_clear`.
// @upstream-comment 14
// // Rust runs these files through cmd.exe, which drops inherited variables over this limit.
// @upstream-comment 15
// // The IDE includes possible locations of as-yet uninstalled tools. Prune paths that are
// @upstream-comment 16
// // missing now, keeping search precedence and leaving UNC and relative paths alone.
// @upstream-comment 17
// /// Starts the child as the leader of its own process group on Unix, so [`kill_tree`] and
// @upstream-comment 18
// /// [`terminate_tree`] reach what it starts in turn (`gh` → `git`, `npm` → `node`, `mvnw` →
// @upstream-comment 19
// /// the JVM). A no-op elsewhere: on Windows the tree is found from the child's process id.
// @upstream-comment 20
// /// Kills the child and everything it started, then reaps it.
// @upstream-comment 21
// ///
// @upstream-comment 22
// /// - Unix: `SIGKILL` to its process group, so spawn it with [`own_group`].
// @upstream-comment 23
// /// - Windows: `taskkill /T /F`, which walks the tree from the child's process id, then a
// @upstream-comment 24
// ///   wait for what the child started to be gone.
// @upstream-comment 25
// /// [`kill_tree`] for a child known by its process id (a `tokio` child): `SIGKILL` to its
// @upstream-comment 26
// /// process group (spawn it with [`own_group`]) or `taskkill /T /F` and a wait for what the
// @upstream-comment 27
// /// child started to be gone. Call it before the child is reaped, so the id still names it.
// @upstream-comment 28
// /// The child itself is left to its owner to kill and reap.
// @upstream-comment 29
// // SAFETY: plain syscall; see `signal_group`.
// @upstream-comment 30
// /// Whether a process with this id exists. PID reuse makes this conservative: a reused id keeps
// @upstream-comment 31
// /// whatever was tied to the old process alive, a live process is never reported dead.
// @upstream-comment 32
// // `kill(0, 0)` would signal the caller's own process group.
// @upstream-comment 33
// // Above `i32::MAX` the id would wrap to a negative value, which `kill` reads as a group.
// @upstream-comment 34
// // SAFETY: signal 0 delivers nothing; it only checks that the process exists and is reachable.
// @upstream-comment 35
// // SAFETY: plain call; a non-null result is a process handle owned by this function.
// @upstream-comment 36
// // A process we may not open still exists.
// @upstream-comment 37
// // SAFETY: reads the thread's last error, set by the call above.
// @upstream-comment 38
// // SAFETY: `handle` is valid and nobody else owns it.
// @upstream-comment 39
// // SAFETY: a live process handle opened with query access; one out-parameter.
// @upstream-comment 40
// // A handle that cannot be queried is not evidence that the process is gone.
// @upstream-comment 41
// /// The program and everything it started: an adapter may report the launcher shell, whose
// @upstream-comment 42
// /// child is the debugged program, so stopping only the reported pid leaves the program alive.
// @upstream-comment 43
// /// Every process `pid` started, directly or not, parents before their children.
// @upstream-comment 44
// // SAFETY: a live process handle opened with query access.
// @upstream-comment 45
// /// [`kill_tree`] that first asks the group to exit: `SIGTERM`, then `grace`, then `SIGKILL`.
// @upstream-comment 46
// /// Git removes its `index.lock` on `SIGTERM`, where `SIGKILL` leaves it behind and the next
// @upstream-comment 47
// /// git command fails. Windows has no such signal to send from outside the child's console,
// @upstream-comment 48
// /// so there it is [`kill_tree`].
// @upstream-comment 49
// // Sleep rather than `try_wait`: the child stays unreaped, so its process id (and the
// @upstream-comment 50
// // group id) cannot be reused before the `SIGKILL` below.
// @upstream-comment 51
// // SAFETY: plain syscall. The child is not reaped yet, so `-pid` is still its group (or
// @upstream-comment 52
// // no group at all when it was not spawned with `own_group`, and the call fails).
// @upstream-comment 53
// /// How long killing a tree waits for the processes the child started to be gone.
// @upstream-comment 54
// /// `taskkill /T /F` from `pid`, then waits (up to [`TREE_EXIT_WAIT`]) until what the child
// @upstream-comment 55
// /// started is gone: termination is asynchronous, and until a process is gone the files it
// @upstream-comment 56
// /// holds open can't be opened or deleted. The child itself is left to its owner to reap.
// @upstream-comment 57
// // When the child started nothing, killing it alone is the whole job:
// @upstream-comment 58
// // `taskkill` would be a process spawn (measured at ~0.7 s here) for the
// @upstream-comment 59
// // same outcome, and the callers kill the child themselves.
// @upstream-comment 60
// /// Owned handles to a program and its current descendants, retained even if its launcher exits.
// @upstream-comment 61
// // SAFETY: an owned process handle opened with SYNCHRONIZE access.
// @upstream-comment 62
// /// Requests termination children first; poll `is_running` until termination completes.
// @upstream-comment 63
// // SAFETY: an owned process handle opened with TERMINATE access, never a reused pid.
// @upstream-comment 64
// /// Every process `root` started, directly or not, opened so it can be waited for. A
// @upstream-comment 65
// /// parent's id is reused once it is gone, so a process counts only if it started after
// @upstream-comment 66
// /// its parent.
// @upstream-comment 67
// // SAFETY: a live process handle opened with SYNCHRONIZE access.
// @upstream-comment 68
// /// (process id, parent process id) of every running process.
// @upstream-comment 69
// // SAFETY: a snapshot handle owned here and an entry sized as the API requires.
// @upstream-comment 70
// // SAFETY: plain call; a non-null result is a process handle owned by the caller.
// @upstream-comment 71
// // SAFETY: as above.
// @upstream-comment 72
// /// When the process started, in 100 ns ticks since 1601.
// @upstream-comment 73
// // SAFETY: a live process handle opened with query access; four out-parameters.
// @upstream-comment 74
// /// A kernel job object over one launched process tree. Everything a launch starts joins
// @upstream-comment 75
// /// the job by inheritance, so [`Job::terminate`] ends the whole tree — also processes
// @upstream-comment 76
// /// started after the launch's snapshot was taken, orphans of a launcher that already
// @upstream-comment 77
// /// exited (where a `taskkill /T /F` from the tracked pid no longer finds them), and
// @upstream-comment 78
// /// processes born in the window a process-enumeration kill would miss. Spawns assign
// @upstream-comment 79
// /// their root right after it starts; when the assignment fails (an enclosing job that
// @upstream-comment 80
// /// disallows nesting, an already-exited pid), callers fall back to `taskkill /T /F`.
// @upstream-comment 81
// /// A job object holding one launch's processes. The handle is kept open for the
// @upstream-comment 82
// /// launch's lifetime: `KILL_ON_JOB_CLOSE` ends anything still in the job when the
// @upstream-comment 83
// /// launch record (a run entry, a debug session) is finally dropped.
// @upstream-comment 84
// /// Takes the just-started `child` into a new job, so everything it starts is in
// @upstream-comment 85
// /// there too. `None` when the job could not be made or the process rejected the
// @upstream-comment 86
// /// assignment (callers fall back to `taskkill /T /F` from the child's pid).
// @upstream-comment 87
// // SAFETY: the child's own handle is a live process handle.
// @upstream-comment 88
// /// [`Job::for_child`] for a process known by its id (a PTY child, a follow-up run,
// @upstream-comment 89
// /// a `tokio` child). `None` when the id no longer names an openable process — a
// @upstream-comment 90
// /// caller that holds the child cannot have had it reaped, so this is a dead or
// @upstream-comment 91
// /// already-gone launch.
// @upstream-comment 92
// // SAFETY: plain call; a non-null result is a process handle owned by the caller.
// @upstream-comment 93
// // Assignment needs `SET_QUOTA | TERMINATE` on the process.
// @upstream-comment 94
// // SAFETY: the handle was just opened and is owned here.
// @upstream-comment 95
// // SAFETY: plain calls; a non-null result is a job handle owned by the caller.
// @upstream-comment 96
// // SAFETY: the job handle is owned here and `limits` is sized as the API requires.
// @upstream-comment 97
// // SAFETY: the job handle is owned here and `limits` is sized as the API requires.
// @upstream-comment 98
// // SAFETY: the process handle belongs to the just-spawned child and outlives
// @upstream-comment 99
// // this call; the job handle is owned here.
// @upstream-comment 100
// /// Adds another just-started root of the same launch to the job (a Go build's
// @upstream-comment 101
// /// follow-up run, a JVM a debug session starts itself). `false` when it did not
// @upstream-comment 102
// /// take; the process then relies on its own kill.
// @upstream-comment 103
// // SAFETY: plain call; the handle is opened only to assign it, and the job
// @upstream-comment 104
// // handle is owned and valid.
// @upstream-comment 105
// // SAFETY: both handles are valid for the duration of the call.
// @upstream-comment 106
// // SAFETY: the process handle was opened above and is owned here.
// @upstream-comment 107
// /// Whether the running process belongs to this specific launch's job.
// @upstream-comment 108
// // SAFETY: a non-null result is a process handle owned by this call.
// @upstream-comment 109
// // SAFETY: the process handle was just opened above and the job handle is owned here.
// @upstream-comment 110
// // SAFETY: both handles remain valid and `contained` is a writable BOOL.
// @upstream-comment 111
// /// Terminates every process in the job. `false` when the call failed (the job
// @upstream-comment 112
// /// handle is invalid): callers then fall back to `taskkill /T /F`. Termination is
// @upstream-comment 113
// /// asynchronous; poll [`Job::is_running`] (bounded by [`TREE_EXIT_WAIT`]) until
// @upstream-comment 114
// /// the tree is gone.
// @upstream-comment 115
// // SAFETY: a job handle owned here.
// @upstream-comment 116
// /// Whether any process of the launch is still in the job. When the job's state
// @upstream-comment 117
// /// cannot be read, reports gone: waits on this must not wedge, and a kill via
// @upstream-comment 118
// /// [`Job::terminate`] does not depend on the answer.
// @upstream-comment 119
// // A list of one is the common case; `ERROR_MORE_DATA` says the real list is
// @upstream-comment 120
// // longer, which means there are processes.
// @upstream-comment 121
// // SAFETY: the job handle is owned here and `list` is sized as the API requires.
// @upstream-comment 122
// /// Gives `cmd` the host's environment back when the IDE runs from an AppImage. `AppRun` and
// @upstream-comment 123
// /// its hooks point `LD_LIBRARY_PATH`, `PATH`, `XDG_DATA_DIRS`, `GIO_MODULE_DIR`, `GTK_PATH`,
// @upstream-comment 124
// /// `GST_PLUGIN_*`, ... into the mounted image for the IDE itself; a host program that
// @upstream-comment 125
// /// inherits them loads the image's (older) libraries and plugins next to its own, e.g.
// @upstream-comment 126
// /// `curl: symbol lookup error ... nghttp2_...`. The IDE process keeps its environment
// @upstream-comment 127
// /// (WebKit and GTK still need it). Then applies the [`set_env_overlay`] variables and
// @upstream-comment 128
// /// those of a manual HTTP proxy ([`crate::proxy_settings::ProxySettings::child_env`]),
// @upstream-comment 129
// /// and the login shell's variables this process lacks ([`shell_env`]: an app started from
// @upstream-comment 130
// /// Finder/Dock doesn't have what rc files export, such as `GOPATH`, `JAVA_HOME` or
// @upstream-comment 131
// /// `MAVEN_OPTS`). A child whose `current_dir` is inside a project also gets the project's
// @upstream-comment 132
// /// environment ([`crate::project_env`]), so set it first. Variables the call site has
// @upstream-comment 133
// /// already set are kept.
// @upstream-comment 134
// /// The [`host_env`] changes as `(name, value)` pairs, `None` meaning "remove", for spawners
// @upstream-comment 135
// /// that are not a `std::process::Command` (a PTY `CommandBuilder`). Apply before the call
// @upstream-comment 136
// /// site's own variables. Empty outside an AppImage without an overlay.
// @upstream-comment 137
// /// [`host_env_fixes`] for a child started in `dir`, the environment of the project holding it included.
// @upstream-comment 138
// /// This process's environment as a child should inherit it (see [`host_env`]), for call
// @upstream-comment 139
// /// sites that build a child's environment from the IDE's own instead of inheriting it.
// @upstream-comment 140
// /// [`host_vars`] for a child started in `dir`.
// @upstream-comment 141
// /// [`std::env::var_os`] as a child should see it (see [`host_env`]), the login shell's value
// @upstream-comment 142
// /// included when this process lacks the variable.
// @upstream-comment 143
// /// [`host_var_os`] for a child started in `dir`.
// @upstream-comment 144
// /// `vars` with `changes` applied (`None` removes), new names appended.
// @upstream-comment 145
// /// The AppImage fixes, the overlay, the manual proxy's, then those of the project holding
// @upstream-comment 146
// /// `dir` (a later one wins); one entry per name.
// @upstream-comment 147
// // A manual HTTP proxy reaches tools that read `HTTP_PROXY` (language servers, git, curl).
// @upstream-comment 148
// /// Read on every call, not cached: startup rewrites `PATH` (login shell, managed tools).
// @upstream-comment 149
// /// Variables the AppImage runtime sets to describe the IDE's own launch.
// @upstream-comment 150
// /// What to change in `vars` (an environment) so a child sees the host's environment rather
// @upstream-comment 151
// /// than the AppImage's: every `:`-separated entry inside `$APPDIR` — or inside *any*
// @upstream-comment 152
// /// AppImage mount, since an in-app update restart inherits the previous mount's entries
// @upstream-comment 153
// /// alongside the new one — is dropped (a saved `<NAME>_ORIG` wins when present),
// @upstream-comment 154
// /// variables left empty are removed, and so are the runtime's own launch variables.
// @upstream-comment 155
// /// Nothing changes when `APPDIR` is not set.
// @upstream-comment 156
// // AppImages extract to `/tmp/.mount_<name>`; an entry under another mount is
// @upstream-comment 157
// // another image's (e.g. the pre-update one a restart inherited), never the host's.
// @upstream-comment 158
// // linuxdeploy-plugin-gtk exports `GTK_THEME="$APPIMAGE_GTK_THEME"`, usually empty.
// @upstream-comment 159
// /// Records the login shell's environment: read at startup off the main thread, and again
// @upstream-comment 160
// /// by Reload Environment.
// @upstream-comment 161
// /// The login shell's environment as last read, all of it (`None` until it has been read).
// @upstream-comment 162
// /// The login shell's variables this process lacks: an app started from Finder/Dock gets only
// @upstream-comment 163
// /// PATH from the shell, not what rc files export (API keys and provider switches, SDK homes...).
// @upstream-comment 164
// /// Apply before a call site's own variables so those win. Empty until the shell has been read.
// @upstream-comment 165
// /// Names the overlay sets are left out: [`host_env`] gives them their value.
// @upstream-comment 166
// /// [`shell_env`] for a child started in `dir`: names the environment of the project holding
// @upstream-comment 167
// /// it sets are left out too.
// @upstream-comment 168
// /// Variables every child process gets on top of this process's environment (`None`: removed)
// @upstream-comment 169
// /// unless its call site sets them: an environment re-read after startup (this process's own
// @upstream-comment 170
// /// can't change safely once threads run) and the project's (`remoteEnv`). Replaces the
// @upstream-comment 171
// /// previous overlay; children already running keep what they started with.
// @upstream-comment 172
// /// The current [`set_env_overlay`] variables.
// @upstream-comment 173
// /// File names an executable `name` may have on disk. Unix: the name itself. Windows: the
// @upstream-comment 174
// /// name when it already ends in a `PATHEXT` extension, else the name with each
// @upstream-comment 175
// /// extension (an extensionless file is not executable there).
// @upstream-comment 176
// /// First `search` directory holding `name` (see [`executable_names`]).
// @upstream-comment 177
// /// Whether `program` is a script to start as `/bin/sh <program>`: on Unix, a `#!` script
// @upstream-comment 178
// /// without the execute bit — a `mvnw` / `gradlew` committed from Windows or unpacked from a
// @upstream-comment 179
// /// zip — which `exec` refuses with `EACCES`. The file's mode is left alone, as other IDEs do.
// @upstream-comment 180
// /// [`find_executable_in`] for this platform (`PATHEXT` from the environment).
// @upstream-comment 181
// /// The user's own `PATH` entries on Windows (`HKCU\Environment`), the part of the
// @upstream-comment 182
// /// merged `PATH` a process may not inherit — an IDE started before the variable was
// @upstream-comment 183
// /// edited, or as a different user, sees only the machine entries. `%VAR%` references
// @upstream-comment 184
// /// (`REG_EXPAND_SZ`) are expanded against the current environment. `None` elsewhere:
// @upstream-comment 185
// /// there a login shell already supplies the user's whole `PATH`.
// @upstream-comment 186
// /// The string of value `name` under open `key`: `REG_SZ` as-is, `REG_EXPAND_SZ` expanded
// @upstream-comment 187
// /// against the current environment. `None` when the value is missing or unreadable.
// @upstream-comment 188
// ///
// @upstream-comment 189
// /// A `REG_EXPAND_SZ` value's first size query reports the unexpanded size, so a value
// @upstream-comment 190
// /// that grows when expanded is re-read at the size the failed call reports. And the
// @upstream-comment 191
// /// terminating NUL can leak into the read buffer with a stray UTF-16 unit behind it —
// @upstream-comment 192
// /// seen with a `REG_EXPAND_SZ` user `Path`, where it made `env::set_var("PATH", …)`
// @upstream-comment 193
// /// panic with "strings passed to WinAPI cannot contain NULs" — so the text is cut at
// @upstream-comment 194
// /// the first NUL, not just stripped of trailing ones.
// @upstream-comment 195
// // SAFETY: `name` is NUL-terminated and the size query writes only `kind` and `len`.
// @upstream-comment 196
// // SAFETY: as above; the buffer holds at least the `len` bytes the call may write.
// @upstream-comment 197
// /// The user's own `PATH` entries; `None` outside Windows (see the Windows impl).
// @upstream-comment 198
// /// `path` followed by the [`user_path`] entries it lacks.
// @upstream-comment 199
// // Reparented to init once its parent is gone, which reaps it.
// @upstream-comment 200
// // This host has a user `Path` only when the test account set one; either way the call
// @upstream-comment 201
// // must not fail, and a present value is a non-empty `;`-joined list of directories.
// @upstream-comment 202
// // SAFETY: the key belongs to this test; Windows environment mutation is safe.
// @upstream-comment 203
// // SAFETY: Windows permits environment mutation. No other test uses this process-specific name.
// @upstream-comment 204
// // SAFETY: `key` is open for writing and `data` holds `data.len() * 2` bytes.
// @upstream-comment 205
// // Reproduce the reported interior terminator followed by a stale UTF-16 unit.
// @upstream-comment 206
// // Longer than its unexpanded form: needs the re-read at the expanded size.
// @upstream-comment 207
// // The overlay (process-wide too, hence the same test).
// @upstream-comment 208
// // Every child gets what the login shell exports and the IDE process lacks (a Finder
// @upstream-comment 209
// // launch: `GOPATH`, `JAVA_HOME`...), unless the call site sets it.
// @upstream-comment 210
// // Absolute on the platform: the search path drops relative entries.
// @upstream-comment 211
// // Spawners that build the environment themselves (PTYs, runs) and `PATH` lookups.
// @upstream-comment 212
// // An in-app update restart inherits the old mount's entries: a child's curl
// @upstream-comment 213
// // must not load the old image's libraries (they can still be mounted).
// @upstream-comment 214
// // AppRun prepends to an unset variable, leaving a trailing `:`; hooks set single paths.
// @upstream-comment 215
// // Already has an executable extension (any case): only that file.
// @upstream-comment 216
// // A dot that is not an executable extension (`clang++`, `python3.12`).
// @upstream-comment 217
// // `node_modules/.bin` style: a POSIX script next to its `.cmd` shim.
// @upstream-comment 218
// // The `.cmd` shim wins over a POSIX script `Command` can't start.
// @upstream-comment 219
// // The shell forks `sleep` after it starts, so the tree grows a moment later.
// @upstream-comment 220
// /// Runs `script` in `sh` as its own group's leader and waits for it to write `ready`.
// @upstream-comment 221
// // SAFETY: signal 0 only checks that the process exists.
// @upstream-comment 222
// /// `cmd` that keeps a `ping` grandchild for a minute, like a launcher that started an
// @upstream-comment 223
// /// application: the job must reach both.
// @upstream-comment 224
// /// Termination is asynchronous: the job reports its processes gone while their
// @upstream-comment 225
// /// handles still wait, so wait on the handles (the reused-pid-proof oracle).
// @upstream-comment 226
// // The captured tree's handles survive the root's death, so the wait below is the
// @upstream-comment 227
// // grandchild's, not a reused pid's.
// @upstream-comment 228
// // An id of a process this test cannot open (or that does not exist) gives no job,
// @upstream-comment 229
// // which is the callers' cue for the `taskkill /T /F` fallback.
// END UPSTREAM COMMENT AUDIT
