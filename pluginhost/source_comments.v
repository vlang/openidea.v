// Preserved comments from crates/ide-host/src/plugins/mod.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module pluginhost

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! The plugin host: assembles the extension
// @upstream-comment 2
// //! registry (`ide-extension`), the grant ledger and the Wasm runtime
// @upstream-comment 3
// //! (`ide-plugin`). It runs where the project is — in the desktop app for local
// @upstream-comment 4
// //! projects, in `openidea-server` for remote ones; the desktop shell only adapts
// @upstream-comment 5
// //! it to Tauri commands.
// @upstream-comment 6
// //!
// @upstream-comment 7
// //! Lifecycle of a package: its manifest is parsed and every declaration
// @upstream-comment 8
// //! validated by its extension point (no side effects); the grant ledger decides
// @upstream-comment 9
// //! whether it may load (project and new plugins wait for the user's consent);
// @upstream-comment 10
// //! then its contributions are committed all or nothing. Code is instantiated
// @upstream-comment 11
// //! only when one of its activation events fires (a command runs, or start-up
// @upstream-comment 12
// //! finished for `on-startup-finished`).
// @upstream-comment 13
// //!
// @upstream-comment 14
// //! Sources: `<plugins_dir>/<id>/` (installed), `<project>/.openidea/plugins/*/`
// @upstream-comment 15
// //! (project plugins, loaded by [`PluginHost::sync_project`] for trusted
// @upstream-comment 16
// //! projects) and folders linked with `openidea-plugin link` (`links.json`).
// @upstream-comment 17
// /// Project plugins live here, relative to a project root.
// @upstream-comment 18
// /// Marketplace index URL (or folder path).
// @upstream-comment 19
// /// The theme's window frame colour as the UI resolved it (`#rrggbb[aa]`), so
// @upstream-comment 20
// /// new windows open in it before the plugin is loaded.
// @upstream-comment 21
// /// Capabilities the ledger granted (valid while live).
// @upstream-comment 22
// /// Required capabilities still awaiting consent (`NeedsConsent`).
// @upstream-comment 23
// /// Capabilities the declarations need beyond the manifest (`process:` of a language server).
// @upstream-comment 24
// /// Durations of the recent calls (ms), for the p95.
// @upstream-comment 25
// /// Consecutive crashes; reset by a call that returns.
// @upstream-comment 26
// /// No restart before this (backoff after a crash).
// @upstream-comment 27
// /// The component exports `syntax-provider` (known once activated).
// @upstream-comment 28
// /// Known before activation can publish target registrations.
// @upstream-comment 29
// /// Next `on-schedule` activation.
// @upstream-comment 30
// /// The trusted publisher of a signed installed package.
// @upstream-comment 31
// /// Calls kept for the latency percentile.
// @upstream-comment 32
// /// Events waiting for one plugin (from one window).
// @upstream-comment 33
// /// Most events queued per plugin and window; older ones are dropped.
// @upstream-comment 34
// /// How long events for a plugin that is not running are collected before it
// @upstream-comment 35
// /// is activated to receive them.
// @upstream-comment 36
// /// Maximum delay for debounced events before forcing delivery.
// @upstream-comment 37
// /// Read at load so disabled and failed plugins show it too.
// @upstream-comment 38
// /// Resolved Overview / What's New docs and their locale variants.
// @upstream-comment 39
// /// The manifest failed to parse: `pkg` is a placeholder.
// @upstream-comment 40
// /// Project that owns a project plugin.
// @upstream-comment 41
// /// Serializes starting and stopping this plugin's instance so `runtime`
// @upstream-comment 42
// /// stays a leaf lock and never spans Wasm activation or host callbacks.
// @upstream-comment 43
// /// The running instance, on its own thread.
// @upstream-comment 44
// /// Event batches handed to the actor and not finished yet.
// @upstream-comment 45
// /// Posted, not finished.
// @upstream-comment 46
// /// Kinds of the batch being handled right now.
// @upstream-comment 47
// /// Dropping a posted job must release its mailbox even when the actor never runs it.
// @upstream-comment 48
// /// Statistics of one call; a call that returned (`healthy`) ends a crash streak.
// @upstream-comment 49
// /// The user's answer on an install or consent page.
// @upstream-comment 50
// /// Optional capabilities the user accepted (`net:crates.io`, …). Required
// @upstream-comment 51
// /// ones are implied by consenting at all.
// @upstream-comment 52
// /// The user accepted a package signed by another key than the installed
// @upstream-comment 53
// /// copy ([`InstallPreview::signer_changed`]).
// @upstream-comment 54
// /// Accept everything the plugin asks for (tests, trusted official plugins).
// @upstream-comment 55
// /// What the install page shows before anything is copied.
// @upstream-comment 56
// /// Version currently installed under the same id.
// @upstream-comment 57
// /// Not signed by a publisher the marketplace index trusts: warn the user.
// @upstream-comment 58
// /// The verified publisher.
// @upstream-comment 59
// /// Replaces an installed copy signed with another key, which didn't
// @upstream-comment 60
// /// endorse this package's (or this one is unsigned): the user confirms it
// @upstream-comment 61
// /// ([`Consent::signer_change`]).
// @upstream-comment 62
// /// Something to confirm: a first install, an unsigned package, another
// @upstream-comment 63
// /// signer, or capabilities the installed version wasn't granted or
// @upstream-comment 64
// /// refused. Without, an update installs with the grants it has.
// @upstream-comment 65
// /// (plugin, window) of a batch of workbench events.
// @upstream-comment 66
// /// Extension points (declared by plugins) whose contributions changed, until their owners are told.
// @upstream-comment 67
// /// `[[contributes.javaAgents]]` of enabled plugins.
// @upstream-comment 68
// /// `[[contributes.skills]]` of enabled plugins.
// @upstream-comment 69
// /// `[[contributes.providers]]` of enabled plugins.
// @upstream-comment 70
// /// Validated UI declarations of installed packages (start-up reuses them).
// @upstream-comment 71
// /// What every plugin's [`api::PluginApi`] shares: sink, registry,
// @upstream-comment 72
// /// workspace, status items, tasks, subscriptions.
// @upstream-comment 73
// /// Workbench events waiting for delivery: (plugin, window) → batch.
// @upstream-comment 74
// /// Serializes loading / unloading so concurrent windows can't race.
// @upstream-comment 75
// /// Set once the first [`load_all`](Self::load_all) has finished.
// @upstream-comment 76
// /// `on-startup-finished` has fired.
// @upstream-comment 77
// /// The theme last announced with `ThemeChanged`.
// @upstream-comment 78
// /// [`PluginLanguages::revision`] last announced with `LanguagesChanged`.
// @upstream-comment 79
// /// [`skills::PluginSkills::revision`] last announced to open projects.
// @upstream-comment 80
// /// `PATH` used to resolve `process:` programs at grant time.
// @upstream-comment 81
// /// (plugin id, `process:` capability) → the approved program; read by the
// @upstream-comment 82
// /// language store's policy (plugin language servers and debug adapters).
// @upstream-comment 83
// /// The last marketplace index read: trust root for signatures, revocations.
// @upstream-comment 84
// /// The official publisher's keys the index is pinned to (none: as listed).
// @upstream-comment 85
// /// `id@version` of the updates last announced.
// @upstream-comment 86
// /// The marketplace used while the user has set none (the app's official one).
// @upstream-comment 87
// /// Tools › Download sources: where plugin packages are fetched from first.
// @upstream-comment 88
// /// Updates not confirmed yet (the new version hasn't started once): what
// @upstream-comment 89
// /// to roll back to.
// @upstream-comment 90
// /// Current decoration snapshots for windows opening after a plugin published them.
// @upstream-comment 91
// /// Every plugin's console highlight rules, for windows opening after they were set.
// @upstream-comment 92
// /// Creates the host; call [`load_all`](Self::load_all) to load installed plugins.
// @upstream-comment 93
// // Revalidate SVGs accepted before URL-valued CSS functions were rejected.
// @upstream-comment 94
// /// The extension registry: feature crates register their points here.
// @upstream-comment 95
// /// `PATH` for resolving `process:` programs when they are granted.
// @upstream-comment 96
// /// Loads every installed and linked package (already loaded ones are kept).
// @upstream-comment 97
// /// Instantiates no Wasm: code runs on its activation events.
// @upstream-comment 98
// // Every package is listed before any starts: a plugin's requirements are
// @upstream-comment 99
// // decided against all of them, and each starts after the plugins it needs.
// @upstream-comment 100
// /// Fires `on-startup-finished`: activates the plugins waiting for it.
// @upstream-comment 101
// /// Plugins loaded afterwards with that event activate right away.
// @upstream-comment 102
// /// Where compiled components are kept between runs.
// @upstream-comment 103
// /// Precompiles every loaded plugin's component that is not cached yet and
// @upstream-comment 104
// /// drops cache entries no loaded plugin uses (after an engine upgrade or an
// @upstream-comment 105
// /// uninstall), compiled components and indexed contributions alike. Slow;
// @upstream-comment 106
// /// call it on a background thread after start-up.
// @upstream-comment 107
// /// Fires an activation event from the UI (`on-language:rust`, `on-file:…`, `on-view:…`).
// @upstream-comment 108
// /// Waits (at most `timeout`) for the first [`load_all`](Self::load_all), so a
// @upstream-comment 109
// /// listing made at startup already holds the installed plugins and the
// @upstream-comment 110
// /// selected theme. Returns whether loading has finished.
// @upstream-comment 111
// /// Whether project plugins of a root may load (project trust).
// @upstream-comment 112
// /// Unloads the project plugins of `root` (the project became untrusted or closed).
// @upstream-comment 113
// /// Loads new project plugins from `<root>/.openidea/plugins/` (trusted
// @upstream-comment 114
// /// projects only) and unloads vanished ones. Each still needs the user's
// @upstream-comment 115
// /// consent before it runs.
// @upstream-comment 116
// /// Re-reads `links.json` (written by `openidea-plugin link`): loads new
// @upstream-comment 117
// /// linked plugins and unloads unlinked ones.
// @upstream-comment 118
// /// Links a development plugin folder (loaded until unlinked; granted by path).
// @upstream-comment 119
// /// Installed and linked plugins plus the project plugins of `project`.
// @upstream-comment 120
// /// UI contributions of one point (all live plugins).
// @upstream-comment 121
// /// Validated assets of a plugin whose id starts with `prefix` (icon theme SVGs).
// @upstream-comment 122
// /// Keeps hosts allowed through `net:ask` in memory for this host's lifetime.
// @upstream-comment 123
// /// The UI language windows run in, as `locale()` reports it to plugin code.
// @upstream-comment 124
// // Plugins that need this one stop or start with it.
// @upstream-comment 125
// /// Re-reads a plugin from disk (e.g. after rebuilding a dev plugin).
// @upstream-comment 126
// /// Validates a package for the install page: nothing is copied or run.
// @upstream-comment 127
// // An update shows what the installed version was granted.
// @upstream-comment 128
// /// Installs the package in `src` (manifest + the files its declarations
// @upstream-comment 129
// /// reference) with the user's `consent`, replacing an installed version
// @upstream-comment 130
// /// with the same id atomically.
// @upstream-comment 131
// // A signature that doesn't hold is worse than none.
// @upstream-comment 132
// // Consent covers what the install page showed.
// @upstream-comment 133
// // Confirmed once the new version's code has started (or right away without code).
// @upstream-comment 134
// /// Makes `previous` the active version of `id` again and drops `failed`
// @upstream-comment 135
// /// (its directory, its consent). Called with the plugin unloaded or not.
// @upstream-comment 136
// /// An update whose code failed to start: back to the previous version.
// @upstream-comment 137
// /// Returns the message for the user when it rolled back.
// @upstream-comment 138
// // The caller may hold the lifecycle lock (activation during start-up): don't wait for it forever.
// @upstream-comment 139
// /// Settings › Plugins › Roll Back: the version the last update replaced.
// @upstream-comment 140
// // The earlier version's consent: what it declared, as granted now where it overlaps.
// @upstream-comment 141
// /// Confirms a plugin waiting for consent (project plugins, new capabilities).
// @upstream-comment 142
// // Plugins that need this one follow it: running again, or blocked while it can't run.
// @upstream-comment 143
// /// Revokes one exact host remembered through `net:ask`.
// @upstream-comment 144
// // Plugins that need this one follow it: running again, or blocked while it can't run.
// @upstream-comment 145
// /// Approves the host the plugin's `net:setting:<key>` grant derives from
// @upstream-comment 146
// /// the setting's value right now: the dialog when the user applies the
// @upstream-comment 147
// /// value in Settings, or the pending row's Approve action. `expected` is
// @upstream-comment 148
// /// the host the user was shown: when the setting changed since (the plugin
// @upstream-comment 149
// /// can write its own settings), nothing is approved. On a remote host the
// @upstream-comment 150
// /// approval is kept for the session only, like `net:ask` (#3809).
// @upstream-comment 151
// // Plugins that need this one follow it: running again, or blocked while it can't run.
// @upstream-comment 152
// /// The host a `net:setting:<key>` grant derives from `value` (a bare host
// @upstream-comment 153
// /// or a URL), for the approval dialog; an error refuses the value.
// @upstream-comment 154
// /// Drops the approved host of a `net:setting:<key>` grant (its revoke
// @upstream-comment 155
// /// action, or the setting's value being cleared). Nothing recorded: still
// @upstream-comment 156
// /// fine, the state is already as asked.
// @upstream-comment 157
// // Plugins that need this one follow it: running again, or blocked while it can't run.
// @upstream-comment 158
// /// Grants or revokes one declared capability (Settings › Plugins › Permissions).
// @upstream-comment 159
// /// Revoking a required one stops the plugin until consent is given again.
// @upstream-comment 160
// // A session-only approval of a setting-derived host goes with its grant.
// @upstream-comment 161
// // Plugins that need this one follow it: running again, or blocked while it can't run.
// @upstream-comment 162
// /// The program a `process:` grant allows, checked against the file
// @upstream-comment 163
// /// approved for it. Errors ask the user to confirm again.
// @upstream-comment 164
// /// Resolves the approved executable for the invoking project, verifying its pinned content.
// @upstream-comment 165
// /// Records a user-approved executable choice; removing it revalidates the fallback or revokes the grant.
// @upstream-comment 166
// // Plugins that need this one follow it: running again, or blocked while it can't run.
// @upstream-comment 167
// // Its secrets (kept outside its directory, in the OS keychain on the desktop) go with it.
// @upstream-comment 168
// // A broken manifest has no trusted identity to journal; keep its existing removal path.
// @upstream-comment 169
// // Retain registration for retry, but prevent concurrent on-demand activation.
// @upstream-comment 170
// // Keep the installed package and registration available until cleanup succeeds.
// @upstream-comment 171
// // Every version (`<id>/<version>`), or the flat directory of an older install.
// @upstream-comment 172
// /// Runs a plugin command, activating the plugin first when needed
// @upstream-comment 173
// /// (`on-command`). Blocks for up to the configured time limit.
// @upstream-comment 174
// /// Runs a command with request-scoped cancellation, without cancelling other queued calls.
// @upstream-comment 175
// // Queued behind a prompt open in another window, the command would sit there with no
// @upstream-comment 176
// // sign of life until that prompt is answered: point the user at it instead.
// @upstream-comment 177
// /// Run Anything entries (API 1.18) of the plugin that declares `prefix`, for the
// @upstream-comment 178
// /// field's `text` in `window`'s project: from what it already knows, within 300 ms.
// @upstream-comment 179
// /// Runs a Run Anything line whose first word is `prefix` (API 1.18): whether the
// @upstream-comment 180
// /// plugin claimed it. A failed call is an error, which the caller treats as claimed.
// @upstream-comment 181
// /// Completions (API 1.18) for `field` of the plugin run configuration `config_id`
// @upstream-comment 182
// /// (`plugin:<plugin>:<id>`, also a user's override of one), as `window`'s project
// @upstream-comment 183
// /// currently has it, for the field's `text` and UTF-16 `caret`: from what the owning
// @upstream-comment 184
// /// plugin already knows, within 300 ms.
// @upstream-comment 185
// /// Content of a declared view, or of a custom editor (`invocation.editor`
// @upstream-comment 186
// /// is its document). Activates the plugin (`on-view`).
// @upstream-comment 187
// /// A user action in a view or custom editor.
// @upstream-comment 188
// /// The detail tabs of item `key` of a Services or `detail = true` view.
// @upstream-comment 189
// /// Runs the program of the log tab `tab` of node `key`'s pane, with the
// @upstream-comment 190
// /// arguments of the toggles in `on`, streaming its output until it exits
// @upstream-comment 191
// /// or `cancel` fires; returns its exit code. The pane is asked of the
// @upstream-comment 192
// /// plugin again, so the UI never names what runs. Needs the plugin's
// @upstream-comment 193
// /// `process:<program>` grant.
// @upstream-comment 194
// /// One call into a plugin's code for the UI: checks it may run (asking
// @upstream-comment 195
// /// for missing consent), activates it, retries once when the instance was
// @upstream-comment 196
// /// reclaimed meanwhile, and reports crashes.
// @upstream-comment 197
// // Migrated from 0.1: ask for what was not granted automatically, on first use.
// @upstream-comment 198
// // Twice at most: the instance may be reclaimed between picking it and queueing the call.
// @upstream-comment 199
// // Cancelling or a missing grant is not the plugin failing.
// @upstream-comment 200
// /// Interrupts the plugin's running call, if any. Its instance is dropped
// @upstream-comment 201
// /// and started again on next use; this does not count as a crash.
// @upstream-comment 202
// /// Runs a `syntax-provider` call of the plugin contributing `language`,
// @upstream-comment 203
// /// activating it on first use. `None` when no running plugin provides it
// @upstream-comment 204
// /// (or the call failed: the editor then shows plain text).
// @upstream-comment 205
// // Known not to provide syntax (activated before without it).
// @upstream-comment 206
// // Edit path: stop waiting at the soft deadline (the result is dropped
// @upstream-comment 207
// // but the instance kept); interrupt at the hard one.
// @upstream-comment 208
// /// Plugins' `runDetectors`, for [`ide_run::set_external_detection`].
// @upstream-comment 209
// /// Plugins' `javaAgents`, for [`ide_run::java_agent::set_java_agent_source`].
// @upstream-comment 210
// /// The syntax of plugin languages, for [`ide_language::set_external_syntax`].
// @upstream-comment 211
// /// The UI reports which file its focused editor shows (`editor-focused`).
// @upstream-comment 212
// /// The editor snapshot carries the caret so line-scoped features stay current.
// @upstream-comment 213
// /// Where plugin secrets are kept (default: files under the plugins
// @upstream-comment 214
// /// directory; the desktop app uses the OS keychain).
// @upstream-comment 215
// /// Keeps plugin secrets in the OS credential store, with the owner-only
// @upstream-comment 216
// /// files under the plugins directory as the fallback.
// @upstream-comment 217
// /// Stores (or, with `None`, deletes) a secret the plugin declares under
// @upstream-comment 218
// /// `[[contributes.secrets]]`.
// @upstream-comment 219
// /// The declared secrets of a plugin and whether each is set.
// @upstream-comment 220
// /// What plugins see of the open projects (documents, edits, trust).
// @upstream-comment 221
// /// Every plugin status bar item: (plugin, item id, item).
// @upstream-comment 222
// /// Plugin context keys in effect for window `client`: global keys overlaid with its own.
// @upstream-comment 223
// /// A window labelled `label` is about to exist again (labels are reused).
// @upstream-comment 224
// /// Window `label` closed: cancels its prompts, drops its context keys and queued
// @upstream-comment 225
// /// events, and ignores context writes of commands still running for it.
// @upstream-comment 226
// /// A project closed (or the last window for it detached). Closes the project
// @upstream-comment 227
// /// generation, drops queued events for that window and project, withdraws run
// @upstream-comment 228
// /// targets and run configurations, and delivers
// @upstream-comment 229
// /// `project-closed` to subscribed plugins.
// @upstream-comment 230
// // In-flight work is not cancelled: an instance serves every project, and its
// @upstream-comment 231
// // results for this one are refused now that the project's generation moved on.
// @upstream-comment 232
// /// The user cancelled a plugin task (`task_id` from `TaskStarted`).
// @upstream-comment 233
// /// The user answered (`Some`) or dismissed (`None`) a prompt
// @upstream-comment 234
// /// (`PromptRequested`); false when it is no longer waiting.
// @upstream-comment 235
// /// A window answered a plugin's `CommitRequested`; false when the call no
// @upstream-comment 236
// /// longer waits.
// @upstream-comment 237
// /// A window answered a plugin's `ClipboardRequested`; false when the call no longer
// @upstream-comment 238
// /// waits or asked another window.
// @upstream-comment 239
// /// Runs the plugins' before-commit checks `checks` (`(plugin, check)`) on
// @upstream-comment 240
// /// what `selection` commits. A check that fails or isn't available is
// @upstream-comment 241
// /// reported with `error`, so the commit still stops for it.
// @upstream-comment 242
// /// Kinds of workbench events some running or activatable plugin wants;
// @upstream-comment 243
// /// the UI reports only these.
// @upstream-comment 244
// /// Whether `plugin` gets `kind` events: subscribed at run time or with
// @upstream-comment 245
// /// `on-event:<kind>`, the capability granted, and able to run.
// @upstream-comment 246
// /// Queues workbench events from window `client` for the plugins that want
// @upstream-comment 247
// /// them; [`flush_events`](Self::flush_events) delivers them in batches.
// @upstream-comment 248
// /// Queues what `events.watch-paths` watchers saw for their plugin and window,
// @upstream-comment 249
// /// while that window still shows the project the watch belongs to.
// @upstream-comment 250
// // Only the plugin that declares a point hears about its contributions.
// @upstream-comment 251
// /// Delivers queued events: to running plugins right away, to idle ones
// @upstream-comment 252
// /// (which must be activated) after [`IDLE_BATCH`], so frequent events
// @upstream-comment 253
// /// don't keep waking them. Filesystem events are already debounced by
// @upstream-comment 254
// /// the watcher and bypass that delay. Call it a few times a second.
// @upstream-comment 255
// // Already debounced by the watcher, like project file changes.
// @upstream-comment 256
// // Batches that crashed since.
// @upstream-comment 257
// /// Waits (at most `timeout`) until every posted event batch was handled.
// @upstream-comment 258
// /// Returns whether they all were.
// @upstream-comment 259
// /// Hands one batch to the plugin's `event-handler.handle` without waiting
// @upstream-comment 260
// /// for it. A newer batch of the same kinds cooperatively cancels the one
// @upstream-comment 261
// /// being handled (a save while the previous save is still being checked).
// @upstream-comment 262
// /// Filesystem deltas must all run: a newer delta cannot replace an older one.
// @upstream-comment 263
// /// Returns whether the plugin was activated.
// @upstream-comment 264
// /// Selects a plugin theme (`None` restores the built-in theme).
// @upstream-comment 265
// /// Records the selected theme's resolved window frame colour (`#rgb`,
// @upstream-comment 266
// /// `#rrggbb` or `#rrggbbaa`); ignored without a selected theme.
// @upstream-comment 267
// /// Frame colour for a new window: the recorded one of the selected theme,
// @upstream-comment 268
// /// unless its plugin is disabled. Available before plugins are loaded.
// @upstream-comment 269
// /// The selected plugin theme, when its plugin is enabled and live.
// @upstream-comment 270
// /// Languages contributed by live plugins.
// @upstream-comment 271
// /// Plugin languages for a remote project's server, with the programs each
// @upstream-comment 272
// /// plugin was granted ([`remote::RemotePluginLanguages::sync`]).
// @upstream-comment 273
// /// The overlay of plugin languages (for the language registry).
// @upstream-comment 274
// /// Plugin packages found in `dirs` (first occurrence of an id wins). Invalid
// @upstream-comment 275
// /// manifests are skipped; packages that fail validation carry a `problem`.
// @upstream-comment 276
// /// Deactivates every plugin (also done on drop).
// @upstream-comment 277
// /// Periodic upkeep (every few seconds): reports crashes nobody waited
// @upstream-comment 278
// /// for, reclaims idle instances and fires due `on-schedule` activations
// @upstream-comment 279
// /// (which don't keep a plugin alive: it is reclaimed again when idle).
// @upstream-comment 280
// /// [`tick`](Self::tick) as if it were `now` (schedules only; tests).
// @upstream-comment 281
// // Activates it if needed and calls `handle([scheduled])`.
// @upstream-comment 282
// /// Number of plugins with a live Wasm instance.
// @upstream-comment 283
// // ---- internals ----
// @upstream-comment 284
// /// Validates the manifest's icon, docs and every declaration of `pkg`; the
// @upstream-comment 285
// /// icon and doc files join the package files the declarations reference.
// @upstream-comment 286
// /// Parses and validates a package directory; nothing takes effect.
// @upstream-comment 287
// // Precompiled on the way: the installed copy has the same bytes.
// @upstream-comment 288
// /// Loads one package and starts it unless disabled. Returns the plugin id.
// @upstream-comment 289
// /// Reads one package and lists it as a plugin. Returns its id and the plugin
// @upstream-comment 290
// /// when it is to be started (valid, enabled, not already loaded).
// @upstream-comment 291
// // Installed directory names retain identity when discovery metadata is damaged.
// @upstream-comment 292
// // Installed copies don't change: their validated UI declarations are indexed.
// @upstream-comment 293
// /// Validates, checks grants and commits the contributions; activates code
// @upstream-comment 294
// /// whose activation event already fired.
// @upstream-comment 295
// // Setting-derived network grants materialize their approved host while
// @upstream-comment 296
// // the setting holds it: `net:setting:server` acts as `net:<host>`, so
// @upstream-comment 297
// // the request path keeps its rules (`net_capability` / `covers`).
// @upstream-comment 298
// /// The plugin's running instance, instantiating and activating its code
// @upstream-comment 299
// /// first if needed. Returns whether it was activated now.
// @upstream-comment 300
// // Crashed while nobody was waiting for it.
// @upstream-comment 301
// // An update's first start: confirmed.
// @upstream-comment 302
// /// Clears `actor` from the plugin if it ended, reporting its crash once.
// @upstream-comment 303
// // Cancelled on request: restart on next use, no backoff.
// @upstream-comment 304
// /// A trap dropped the plugin's instance: restart it on next use after a
// @upstream-comment 305
// /// backoff, or stop it for the session after too many crashes in a row.
// @upstream-comment 306
// /// Ends an idle instance; the plugin activates again on its next event.
// @upstream-comment 307
// // Its handles go with its instance; an idle reclaim is one.
// @upstream-comment 308
// // A call waiting on the user would keep the join below waiting.
// @upstream-comment 309
// /// Contributions or statuses changed: tell the UI and re-announce the theme if it changed.
// @upstream-comment 310
// // Held by this thread when called from a grant change, which refreshed them already.
// @upstream-comment 311
// // Grants of programs that exist only on a remote host change no local pin,
// @upstream-comment 312
// // but what a remote server may start (`LanguagesChanged` re-syncs it).
// @upstream-comment 313
// /// Recomputes the approved programs of every plugin; plugin languages
// @upstream-comment 314
// /// pick up a change on their next lookup.
// @upstream-comment 315
// /// The installed package's recorded hash; development plugins are granted by path.
// @upstream-comment 316
// // Installed before hashes were recorded: hash once and remember.
// @upstream-comment 317
// /// One-time migration from 0.1, where declaring a permission granted it.
// @upstream-comment 318
// /// `agent_jar`: the jar of the plugin's `javaAgents` declaration, recorded when
// @upstream-comment 319
// /// `java.agent` is accepted.
// @upstream-comment 320
// // Before `meta` below: this reads the other plugins' statuses.
// @upstream-comment 321
// // The ledger before a plugin's `meta`, as everywhere (`refresh_pins` holds the
// @upstream-comment 322
// // ledger and locks each plugin's): the other order deadlocks.
// @upstream-comment 323
// // Hosts remembered through `net:ask` are grants of their own: listed
// @upstream-comment 324
// // separately so the user can revoke them one by one.
// @upstream-comment 325
// // Setting-derived hosts, listed next to the `net:ask` ones: the
// @upstream-comment 326
// // approved host, and a pending one the setting now holds.
// @upstream-comment 327
// /// The jar of a package's `javaAgents` declaration with its hash now, for a `java.agent` grant.
// @upstream-comment 328
// /// `net:setting:<key>` grants name a `string` setting of the plugin's own
// @upstream-comment 329
// /// settings schema; checked like the other manifest checks, at install and
// @upstream-comment 330
// /// start (#3809).
// @upstream-comment 331
// /// Consent / Settings: surface exact contributed JVM flags on the `java.agent` permission.
// @upstream-comment 332
// // What declarations need (a language server's `process:`) is optional:
// @upstream-comment 333
// // refusing it keeps the rest of the plugin working.
// @upstream-comment 334
// /// `**` matches across `/`, `*` and `?` within one segment.
// @upstream-comment 335
// /// Subdirectories of `dir` that contain a `plugin.toml`, sorted.
// @upstream-comment 336
// /// The active version of every installed plugin (`<id>/<version>`, or `<id>`
// @upstream-comment 337
// /// for installs from before versioning).
// @upstream-comment 338
// /// Stand-in for a package whose manifest failed to parse, so it still shows up (as failed).
// @upstream-comment 339
// /// [`PluginHost::syntax_provider`]: plugin languages' `syntax-provider` exports.
// @upstream-comment 340
// /// A syntax call with its own copies of the arguments, to run on the plugin's thread.
// @upstream-comment 341
// // Re-enable to reset the supervisor before testing the next call path.
// END UPSTREAM COMMENT AUDIT
