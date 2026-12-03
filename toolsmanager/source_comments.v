// Preserved comments from crates/ide-tools/src/lib.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module toolsmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Language server / debug adapter installer.
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! A registry of installable tools keyed by the server / adapter `name` used
// @upstream-comment 4
// //! in `languages/*.toml`, detection (managed tools dir, then `PATH`), and
// @upstream-comment 5
// //! installers that never need `sudo`: everything goes to
// @upstream-comment 6
// //! `<app-data>/tools/<name>/` (npm packages to `<app-data>/tools/node_modules`),
// @upstream-comment 7
// //! except toolchain-managed components (`rustup component`, `pip --user`).
// @upstream-comment 8
// //!
// @upstream-comment 9
// //! Language servers find managed tools once [`extend_process_path`] has put
// @upstream-comment 10
// //! [`tools_bin_dirs`] on the process `PATH` at startup.
// @upstream-comment 11
// //!
// @upstream-comment 12
// //! GitHub API downloads prefer `GITHUB_TOKEN`, then `GH_TOKEN`, then the active
// @upstream-comment 13
// //! `github.com` account from `gh auth token --hostname github.com`. The CLI is
// @upstream-comment 14
// //! optional; absent credentials retain anonymous downloads. Tokens are passed
// @upstream-comment 15
// //! to curl over stdin, never stored in tool manifests or command arguments, and
// @upstream-comment 16
// //! are not sent to other download origins. CLI lookup is cancellable and bounded.
// @upstream-comment 17
// /// Installed by the IDE (managed tools dir or a toolchain component it manages).
// @upstream-comment 18
// /// Found on the system `PATH`.
// @upstream-comment 19
// /// The executable chosen in settings.
// @upstream-comment 20
// /// UI-facing state of one tool.
// @upstream-comment 21
// /// Server / adapter name from `languages/*.toml`.
// @upstream-comment 22
// /// The executable the IDE launches.
// @upstream-comment 23
// /// Names of the languages using this tool.
// @upstream-comment 24
// /// How it gets installed, e.g. `npm`, `GitHub release`; `None` when not installable.
// @upstream-comment 25
// /// Why install is impossible right now (missing npm, no build for this platform, …).
// @upstream-comment 26
// /// Manual install instructions from the language definition.
// @upstream-comment 27
// /// Why the executable chosen in settings cannot be used (status is then `Missing`).
// @upstream-comment 28
// /// A language server's arguments from its language definition.
// @upstream-comment 29
// /// A language server's `initializationOptions` from its language definition, as JSON text.
// @upstream-comment 30
// /// The interchangeable servers this one belongs to, in preference order: a
// @upstream-comment 31
// /// server and the `fallback` ones after it. Empty when it has none.
// @upstream-comment 32
// /// A language server used for part of what its languages need (`features` in its
// @upstream-comment 33
// /// definition: pylsp-rope's refactorings next to basedpyright). Not offered for install
// @upstream-comment 34
// /// when missing; the Language Servers page lists it.
// @upstream-comment 35
// /// Streamed install progress.
// @upstream-comment 36
// /// One line of installer output.
// @upstream-comment 37
// /// Download progress; `fraction` is 0..1 when the size is known.
// @upstream-comment 38
// /// A newer version of a tool the IDE installed, as its install source offers it now.
// @upstream-comment 39
// /// The installed version.
// @upstream-comment 40
// /// The version installing the tool again would get.
// @upstream-comment 41
// /// `typescript@6` → `typescript`, `@vue/language-server` unchanged.
// @upstream-comment 42
// /// Where a [`registry::Method::PipTarget`] tool's package lives (`<tools>/<name>/lib`).
// @upstream-comment 43
// /// Every directory a managed tool's executables can live in (existing or not,
// @upstream-comment 44
// /// so a `PATH` computed at startup also covers tools installed later).
// @upstream-comment 45
// /// Prepends [`tools_bin_dirs`] to this process's `PATH` so language servers,
// @upstream-comment 46
// /// debug adapters and terminals find managed tools, and appends the Windows user
// @upstream-comment 47
// /// `PATH` entries a process may not inherit, for agent detection and for what the
// @upstream-comment 48
// /// tools found there run in turn. Call once at startup, before other threads start
// @upstream-comment 49
// /// (it mutates the process environment).
// @upstream-comment 50
// // SAFETY: documented to run at startup before any other thread reads the environment.
// @upstream-comment 51
// /// `path` (a `PATH` value) with [`tools_bin_dirs`] in front, those it lacks, and the
// @upstream-comment 52
// /// mise / asdf shims when their shell hook didn't put them there.
// @upstream-comment 53
// /// An in-flight install another request can join: extra callers subscribe to
// @upstream-comment 54
// /// its event stream, share its cancellation (any caller cancels it) and wait
// @upstream-comment 55
// /// for the same result instead of failing with "already being installed".
// @upstream-comment 56
// /// A second Settings window (its own JS state) hits this when it re-installs
// @upstream-comment 57
// /// while a first window's install is still running.
// @upstream-comment 58
// /// Mutual exclusion for work that cannot be joined (JDK downloads, uninstalls):
// @upstream-comment 59
// /// a second caller while the name is busy fails fast.
// @upstream-comment 60
// /// Marks `name` as installing (the slot is removed when the owner finishes) or
// @upstream-comment 61
// /// returns the existing slot to join.
// @upstream-comment 62
// // The owner's token: its own Cancel and a joined caller's both stop the run.
// @upstream-comment 63
// // Only the owner removes its slot (a replaced one is not ours).
// @upstream-comment 64
// /// Follows a running install: forwards its events to `emit`, lets `cancel`
// @upstream-comment 65
// /// cancel it, and waits for its result.
// @upstream-comment 66
// // Fast path: already done.
// @upstream-comment 67
// // Re-check: the install may have finished between the fast path and subscribing.
// @upstream-comment 68
// // Drain whatever was queued so the listener vector drops our sender.
// @upstream-comment 69
// // Events wake the loop; a timeout wakes it for cancellation/result checks.
// @upstream-comment 70
// // `finish` cleared the listeners: the channel closed, the result is up.
// @upstream-comment 71
// // Drain events emitted before the result landed so the log stays ordered.
// @upstream-comment 72
// /// Which languages use which tool, from the language definitions.
// @upstream-comment 73
// // An adapter named like a server but launched differently (ElixirLS's
// @upstream-comment 74
// // `elixir-ls-debugger`) is a tool of its own, listed by its command.
// @upstream-comment 75
// // A server's defaults come from the first definition using it.
// @upstream-comment 76
// /// Extracts the first version-looking token (`1.2.3`, `v0.16.1`, `2024-12-18`) from tool output.
// @upstream-comment 77
// /// A Windows App Execution Alias (`%LOCALAPPDATA%\Microsoft\WindowsApps\python.exe`).
// @upstream-comment 78
// /// A tool whose "command" is a plugin jar (e.g. a jdtls bundle) rather than an executable.
// @upstream-comment 79
// /// Path of an app-provided or installed plugin jar. Embedded jars are materialized on demand.
// @upstream-comment 80
// /// The `location` of the npm tsserver plugin `name` (the folder holding its `node_modules`),
// @upstream-comment 81
// /// when the package is installed at the registry's pinned version.
// @upstream-comment 82
// /// The installed version of an npm plugin's package, and whether it is the pinned one
// @upstream-comment 83
// /// (any version when unpinned). `None` for other tools or when it is not installed.
// @upstream-comment 84
// /// Installer and detector over one tools directory.
// @upstream-comment 85
// /// Search path for system tools (excludes our own dirs).
// @upstream-comment 86
// /// `PATH` handed to installer child processes.
// @upstream-comment 87
// /// Executables chosen in settings, by command.
// @upstream-comment 88
// /// Executables found outside the search path (app bundles), by command.
// @upstream-comment 89
// /// The project the tools are used for: tools that install into "the active runtime" (gems) run here,
// @upstream-comment 90
// /// so a version manager picks the project's Ruby.
// @upstream-comment 91
// /// Tools › Download sources: the mirror prefix and its fallback behaviour.
// @upstream-comment 92
// /// Tools under `<app_data>/tools` using [`ide_core::tool_path::search_path`].
// @upstream-comment 93
// /// [`Self::downloads`] from Tools › Download sources.
// @upstream-comment 94
// /// Applies the project's SDKs to prerequisite lookup, probes and installer children.
// @upstream-comment 95
// /// Reports the executables chosen in settings (command → path) as the tools' location.
// @upstream-comment 96
// /// Reports executables located outside the search path (command → path) as on the PATH.
// @upstream-comment 97
// /// Runs per-project installs (see [`registry::Method::GemActive`]) in `dir`.
// @upstream-comment 98
// /// [`Tools::command`] in the project directory.
// @upstream-comment 99
// /// `python` started in an empty private directory: Python puts the working directory
// @upstream-comment 100
// /// first on `sys.path` for `-c` / `-m`, and the IDE's own (inherited from wherever it
// @upstream-comment 101
// /// was launched, e.g. a project) could hold modules that shadow the standard library,
// @upstream-comment 102
// /// pip or the tool being probed. Not `-I`: that also hides `pip install --user` packages.
// @upstream-comment 103
// /// The interpreter that installs and probes Python tools. Windows installs `python.exe`
// @upstream-comment 104
// /// and the `py` launcher, not `python3.exe`; its `WindowsApps` entries are App Execution
// @upstream-comment 105
// /// Aliases that only open the Store unless the Store's Python is installed, so they count
// @upstream-comment 106
// /// only when they run.
// @upstream-comment 107
// /// Executable `cmd` inside `dir`, honouring Windows suffixes.
// @upstream-comment 108
// /// Whether an installed npm tool other than `tool` also installs `package`.
// @upstream-comment 109
// /// The installer that owns this tool: a managed copy is refreshed and removed by the
// @upstream-comment 110
// /// fallback that made it, even if the primary installer has appeared since.
// @upstream-comment 111
// /// [`Method::label`], naming the installer that will actually run: a virtualenv is
// @upstream-comment 112
// /// made with uv when it is on `PATH` (see `install_venv`).
// @upstream-comment 113
// /// Requirement check for installing `spec` right now.
// @upstream-comment 114
// /// What the install method itself lacks (npm, a build for this platform, …).
// @upstream-comment 115
// /// Overrides the detected location with the executable chosen in settings.
// @upstream-comment 116
// // The version command is the tool itself, whatever the chosen file is called.
// @upstream-comment 117
// // The rustup proxy exists even without the component; it only answers when installed.
// @upstream-comment 118
// // Importable by the default interpreter (pip install --user / a system package).
// @upstream-comment 119
// // Installed for the Ruby active in the project, not merely a shim of some other version's.
// @upstream-comment 120
// // Homebrew's Ruby keeps its gem bindir off PATH: ask the Ruby where it is.
// @upstream-comment 121
// /// Status of every registry tool plus every other server / adapter the
// @upstream-comment 122
// /// language definitions mention, sorted by display name.
// @upstream-comment 123
// /// Installs (or reinstalls / updates) `name`, streaming output to `emit`.
// @upstream-comment 124
// /// A second call for a name already installing joins that run: it gets the
// @upstream-comment 125
// /// same live events and result instead of an "already installing" error,
// @upstream-comment 126
// /// and cancelling either request cancels the shared run.
// @upstream-comment 127
// // The install uses the slot's token: every caller's cancel reaches it.
// @upstream-comment 128
// // Fan the events out to joined callers as well as this request's emit.
// @upstream-comment 129
// /// Where the project's Ruby installs gem executables (`Gem.bindir`, `Gem.user_dir`'s `bin`).
// @upstream-comment 130
// /// An installed gem's executable: on the search path, else in one of the Ruby's gem bin directories.
// @upstream-comment 131
// /// `gem install` into the active Ruby, then makes version-manager shims see the new executable.
// @upstream-comment 132
// // mise / asdf / rbenv list executables in shims written at install time; a gem installed
// @upstream-comment 133
// // afterwards has none until they are regenerated. Best effort: the tool may not be installed.
// @upstream-comment 134
// // RubyGems' stubs only find their gems through GEM_HOME / GEM_PATH.
// @upstream-comment 135
// // `gems/gems/<gem>-<version>/`
// @upstream-comment 136
// // The tool's apphost looks for .NET in the default location only; a
// @upstream-comment 137
// // Homebrew / user-local SDK must be named through DOTNET_ROOT.
// @upstream-comment 138
// // `Package Id      Version      Commands` table.
// @upstream-comment 139
// /// The `--version` to install `package` with: `None` for the latest, or the newest version
// @upstream-comment 140
// /// the installed SDK supports. Fails when there is no SDK, or no version runs on it.
// @upstream-comment 141
// /// The .NET install `dotnet` runs from: `Microsoft.NETCore.App 9.0.1 [<root>/shared/Microsoft.NETCore.App]`.
// @upstream-comment 142
// /// A command running pip, before its arguments. The interpreter's own pip when it has one;
// @upstream-comment 143
// /// a virtualenv made by uv has none, so then pip through `uv tool run`, or another Python
// @upstream-comment 144
// /// on `PATH` that has it.
// @upstream-comment 145
// // pip runs in uv's own Python: the same private working directory applies.
// @upstream-comment 146
// /// The universal (`py3-none-any`) wheel, so the copy works with every interpreter
// @upstream-comment 147
// /// version a project selects, not just the one that installed it.
// @upstream-comment 148
// // Shared IP addresses can run out of unauthenticated API requests (403/429).
// @upstream-comment 149
// /// Resolve a GitHub release from its web pages when the API is unavailable.
// @upstream-comment 150
// // A PHP archive keeps its name and runs through `php` (Windows can't launch it itself).
// @upstream-comment 151
// // Downloads made by the IDE itself are not quarantined, but archives may carry the flag.
// @upstream-comment 152
// // The previous install is removed in the background once replaced: deleting a large
// @upstream-comment 153
// // tool takes a while, and there is nothing left to cancel by then.
// @upstream-comment 154
// // A plugin jar loaded by another tool: a stable name, no launcher script.
// @upstream-comment 155
// /// Newer versions of the tools the IDE installed into its tools folder, for the install
// @upstream-comment 156
// /// sources that can be asked: release downloads (GitHub, Open VSX, Maven Central, …) and
// @upstream-comment 157
// /// npm packages. A tool whose lookup fails (offline, rate limited) is left out.
// @upstream-comment 158
// /// The version of `spec` in the IDE's tools folder, when `method` (how it was installed)
// @upstream-comment 159
// /// can tell the latest one.
// @upstream-comment 160
// // A pinned package (`typescript@6`) stays on its major version.
// @upstream-comment 161
// /// The version installing with `method` would get now.
// @upstream-comment 162
// // The registry the user's npm configuration names (a mirror, a proxy). A cold npm
// @upstream-comment 163
// // on a slow registry takes several seconds per package, more when run side by side.
// @upstream-comment 164
// /// Removes a tool the IDE installed.
// @upstream-comment 165
// // Uninstalling mid-install would tear down the directory under the running installer.
// @upstream-comment 166
// // App-owned resources remain available for every project/window.
// @upstream-comment 167
// // Shared dependencies (`typescript`) stay while another installed tool needs them.
// @upstream-comment 168
// // A copy an older version installed under the tools directory.
// @upstream-comment 169
// /// Downloads `dl` from the best source that answers (Tools › Download sources) and checks its
// @upstream-comment 170
// /// SHA-256 when one is published; returns the downloaded file.
// @upstream-comment 171
// ///
// @upstream-comment 172
// /// A mirror may only deliver bytes that can be checked: when neither the release nor its
// @upstream-comment 173
// /// checksum file gives a hash, an archive from a mirror is discarded and the official host is
// @upstream-comment 174
// /// tried, because a third party must not be the only word on what gets installed.
// @upstream-comment 175
// // Bytes a failed source left behind must not be resumed or mistaken for this one's.
// @upstream-comment 176
// // Only worth saying when there is a choice of source: with one candidate the line
// @upstream-comment 177
// // would just repeat the download message that follows.
// @upstream-comment 178
// // A mismatch from a mirror is that mirror's failure: the official host below
// @upstream-comment 179
// // still gets its chance. From the official host it is the download's failure.
// @upstream-comment 180
// // Cancelling stops the install: the remaining sources are not tried.
// @upstream-comment 181
// /// The SHA-256 `dl` must match, when one is published.
// @upstream-comment 182
// ///
// @upstream-comment 183
// /// The checksum file is read from its official URL, never through the mirror: otherwise a
// @upstream-comment 184
// /// mirror could vouch for bytes it chose itself.
// @upstream-comment 185
// /// Checks `archive` against `expected`, if any. `via_mirror` refuses an archive nothing can
// @upstream-comment 186
// /// vouch for rather than installing unverifiable bytes from a third party.
// @upstream-comment 187
// /// Removes the quarantine flag archives may carry, so macOS runs what was unpacked.
// @upstream-comment 188
// /// Moves the unpacked `pkg` to `dest`, moving a previous install aside to `aside`.
// @upstream-comment 189
// /// Cancelling stops it until then: the last point where the previous install is untouched.
// END UPSTREAM COMMENT AUDIT
