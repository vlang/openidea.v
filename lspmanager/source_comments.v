// Preserved comments from crates/ide-lsp/src/lib.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module lspmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Language server manager.
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! Servers start lazily per `(server name, workspace root)` when a document of
// @upstream-comment 4
// //! a matching language opens. Several servers may serve one language (e.g.
// @upstream-comment 5
// //! `vtsls` + `eslint`); results are merged. Every request takes positions in
// @upstream-comment 6
// //! IDE coordinates (UTF-16, 0-based) and returns IDE types from [`types`],
// @upstream-comment 7
// //! never `lsp-types`, so the IPC surface stays stable.
// @upstream-comment 8
// /// How long a server may take to answer `initialize`. Some import the whole
// @upstream-comment 9
// /// build there (kotlin-lsp, jdtls on a large Gradle project) and need minutes
// @upstream-comment 10
// /// on a cold start; the status shows "starting" meanwhile, and a crash still
// @upstream-comment 11
// /// ends the wait at once.
// @upstream-comment 12
// /// How long a request waits for a server that is still initializing.
// @upstream-comment 13
// /// File moves may start a server (jdtls takes a while to import).
// @upstream-comment 14
// /// Files of a moved folder looked at to find the languages involved.
// @upstream-comment 15
// /// Adjusts a server's configuration (env, initialization options) from user
// @upstream-comment 16
// /// settings before each launch; receives the server's workspace root.
// @upstream-comment 17
// /// Prepares dependencies on a blocking worker immediately before launching an installed server.
// @upstream-comment 18
// /// The servers a language uses, from its definition's list (user settings
// @upstream-comment 19
// /// disable some and add others).
// @upstream-comment 20
// /// Instance generation the document was `didOpen`ed on, if any.
// @upstream-comment 21
// /// `path` with links resolved, to recognise a document under another name.
// @upstream-comment 22
// /// Open YAML document whose filename does not match a Compose glob and whose content is Compose.
// @upstream-comment 23
// /// The notebook a code cell belongs to: synced through `notebookDocument/*`, not as a file.
// @upstream-comment 24
// /// When the servers last got new text (open or change): diagnostics published before are stale.
// @upstream-comment 25
// /// The Dart server's closing labels for the current text; dropped on the next change.
// @upstream-comment 26
// /// The widget tree last published for a document, valid while that server instance runs.
// @upstream-comment 27
// /// ponytail: positions lag edits until the server's next publish, which follows each analysis.
// @upstream-comment 28
// /// A server instance a request can be sent to.
// @upstream-comment 29
// /// [`DocState::changed`].
// @upstream-comment 30
// /// Whether `t` is asked about `pos`: the Angular server not about the
// @upstream-comment 31
// /// TypeScript outside a component's template and styles (see [`angular`]).
// @upstream-comment 32
// /// Receives the folders outside the project that servers want watched.
// @upstream-comment 33
// /// Maven projects linked from outside `project_root`. jdtls scans them as extra
// @upstream-comment 34
// /// workspace folders; `projectConfigurations` stays unset so the opened root is
// @upstream-comment 35
// /// still discovered automatically.
// @upstream-comment 36
// /// java-debug DAP port → the module path whose jdtls serves it.
// @upstream-comment 37
// /// `window/showMessage` texts already surfaced; servers repeat them on every restart/reconfigure.
// @upstream-comment 38
// /// go.mod files whose upgrades gopls has been asked to check this session.
// @upstream-comment 39
// /// Virtual (non-`file:`) URIs a server returned, by the server that owns them.
// @upstream-comment 40
// /// Contents fetched for virtual URIs.
// @upstream-comment 41
// /// Modification time of the archive behind a cached library class, so a jar
// @upstream-comment 42
// /// replaced in place (a SNAPSHOT installed again) is read again.
// @upstream-comment 43
// /// Open notebooks by path. Locked before `docs` when both are.
// @upstream-comment 44
// /// Fetched virtual documents kept before the cache is reset.
// @upstream-comment 45
// /// Sends the user's `didOpen` for `path`, closing a transient copy of the file
// @upstream-comment 46
// /// first (one a references search opened).
// @upstream-comment 47
// /// No target for `feature`: names the running servers that lack it, so the UI can
// @upstream-comment 48
// /// tell "the server can't do this" from "no server is running" (the UI's
// @upstream-comment 49
// /// `unavailableText` matches the "… doesn't support …" wording).
// @upstream-comment 50
// /// vscode-css-language-server, which lists a selector's own rule among its references.
// @upstream-comment 51
// /// Folds per-server results: any success wins over errors; errors surface only
// @upstream-comment 52
// /// when every server failed (cancellation first).
// @upstream-comment 53
// /// How often a rename the server withdrew (`ContentModified`) is asked, and the pause between.
// @upstream-comment 54
// /// How often a semantic tokens, inlay hints or code lens request the server withdrew
// @upstream-comment 55
// /// (`ContentModified`) is asked again, and the pause between.
// @upstream-comment 56
// /// Implementation requests of one line-marker pass in flight at once.
// @upstream-comment 57
// /// How a virtual document's content was decoded, and whether it can be
// @upstream-comment 58
// /// re-decoded ("Reload with Encoding").
// @upstream-comment 59
// /// Text the server decoded itself: no raw bytes here to re-read.
// @upstream-comment 60
// /// jdtls' source attachment of a `jdt:` class (`java.project.resolveSourceAttachment`).
// @upstream-comment 61
// /// Reads a `jar:` document's source: an entry as is, a class from the sources
// @upstream-comment 62
// /// jar next to its binary. `encoding` decodes with it instead of detecting.
// @upstream-comment 63
// /// Library classes in `jar:` targets (the official Kotlin LSP) go to their source
// @upstream-comment 64
// /// in the artifact's sources jar when it is cached, at the declaration of the
// @upstream-comment 65
// /// name navigated from; [`LspManager::virtual_document`] serves it.
// @upstream-comment 66
// // The path names the class's source file (`Db.kt`); the handle in the query, the class.
// @upstream-comment 67
// // A class JDT finds in a project's class folder (Kotlin compiled for Java code):
// @upstream-comment 68
// // the project's source file, not the decompiled class.
// @upstream-comment 69
// /// jdtls' locations of the implementations of the method at a position in the classes named
// @upstream-comment 70
// /// with it, for implementation classes in dependencies: its standard request puts those at the
// @upstream-comment 71
// /// start of the decompiled class instead of at the method.
// @upstream-comment 72
// /// The answer of [`JAVA_IMPLEMENTATIONS`]: `complete` when the type is declared in the
// @upstream-comment 73
// /// sources, so no dependency can implement it.
// @upstream-comment 74
// /// The answer of [`JAVA_IMPLEMENTATION_LOCATIONS`]: one entry per requested class, `None` when
// @upstream-comment 75
// /// it has no implementation of the method.
// @upstream-comment 76
// /// Receives the implementations found so far, before a slower search for the rest.
// @upstream-comment 77
// /// Receives the references found so far, before a slower search for the rest.
// @upstream-comment 78
// /// `first`, then those of `more` not in it (same file and start).
// @upstream-comment 79
// /// Like [`LspManager::new`] with a custom way of starting servers (tests, remote setups).
// @upstream-comment 80
// // ---- server lookup & lifecycle ----
// @upstream-comment 81
// /// Directories of Maven projects linked from outside the opened root. The jdtls
// @upstream-comment 82
// /// rooted at the opened project scans them together with that root. An empty list
// @upstream-comment 83
// /// leaves discovery as the single `rootUri` scan.
// @upstream-comment 84
// /// Shares JDT LS within this manager; callers reconfigure after the hook's value changes.
// @upstream-comment 85
// // The opened project's server also scans linked external Maven projects.
// @upstream-comment 86
// // Other in-root builds keep their own server and their own root.
// @upstream-comment 87
// /// `path` as the project's roots spell it ([`ide_language::project_spelling`]).
// @upstream-comment 88
// // One server for the opened root and a linked external Maven project, so
// @upstream-comment 89
// // Java completion and navigation see the import jdtls made of both.
// @upstream-comment 90
// // Outside the project (library sources, …): reuse a running instance.
// @upstream-comment 91
// /// The servers serving `path`: every regular one, and each `fallback` one
// @upstream-comment 92
// /// only while all servers listed before it have given up (missing, not
// @upstream-comment 93
// /// launchable, or crashed for good). One that requires a root marker serves
// @upstream-comment 94
// /// only files below one, and stands in for no other. One that a server before
// @upstream-comment 95
// /// it `replaces` is left out while that server serves the file.
// @upstream-comment 96
// /// The definitions of the servers `language` uses.
// @upstream-comment 97
// /// A server turned out to be missing: attach the fallbacks it was hiding
// @upstream-comment 98
// /// to the open documents (and start them). Also attaches servers newly
// @upstream-comment 99
// /// enabled in settings.
// @upstream-comment 100
// // In definition order: the first server answers hover, rename and symbols.
// @upstream-comment 101
// // A server dropped meanwhile (disabled in settings, shadowed by another) must not come
// @upstream-comment 102
// // back as a process nothing lists, serves or stops: a crash backoff can outlive it.
// @upstream-comment 103
// // `begin_start` only claims Idle servers, so a claimed server is never a
// @upstream-comment 104
// // live one. Its root is the process's working directory: starting with
// @upstream-comment 105
// // one deleted from disk fails (`os error 267` on Windows). Such a
// @upstream-comment 106
// // server can never serve again, so drop it instead of leaving a
// @upstream-comment 107
// // permanently "Crashed" entry behind (e.g. the root vanishing during
// @upstream-comment 108
// // the crash-restart backoff, or an open-file request arriving later).
// @upstream-comment 109
// // Includes settings/prepare, blocking-pool queueing, launch and initialize.
// @upstream-comment 110
// // The settings hook may touch the filesystem (e.g. scanning for JDKs); TCP
// @upstream-comment 111
// // servers may take a while to start listening.
// @upstream-comment 112
// // The project's direnv environment (a Nix devshell) may hold the server and its
// @upstream-comment 113
// // toolchain: start once it has loaded.
// @upstream-comment 114
// // A missing binary still asks to be installed first.
// @upstream-comment 115
// // The server is exiting: let it, so the crash report has its exit code and last output.
// @upstream-comment 116
// // Treated like a crash so transient failures retry with backoff.
// @upstream-comment 117
// // Sent even without settings: servers that don't ask with `workspace/configuration`
// @upstream-comment 118
// // only learn settings this way, and Pyright, given workspace folders, waits for it
// @upstream-comment 119
// // before asking and loading the workspace.
// @upstream-comment 120
// // Publish readiness and (re)open attached documents atomically w.r.t. did_change.
// @upstream-comment 121
// // Gave up (crashed repeatedly, or its build expired): the fallbacks it hid take over.
// @upstream-comment 122
// // jdtls imports `initializationOptions.workspaceFolders` by scanning each
// @upstream-comment 123
// // directory. It ignores the LSP workspace folder list for that first import,
// @upstream-comment 124
// // and a `projectConfigurations` list replaces the scan. Extra Maven projects
// @upstream-comment 125
// // are therefore folders here, not an explicit build-file list, so projects
// @upstream-comment 126
// // under the opened root are still discovered.
// @upstream-comment 127
// // Re-import cached invisible projects with the current source model.
// @upstream-comment 128
// /// True the first time `server` shows `text` in this project.
// @upstream-comment 129
// /// Whether `server` has shown a message containing `needle` in this project.
// @upstream-comment 130
// /// Text of an open document by path, for position-encoding conversion.
// @upstream-comment 131
// // ---- document sync (driven by ide-workspace's DocumentObserver) ----
// @upstream-comment 132
// /// Opens a read-only virtual document (`jdt://…`) on the server that
// @upstream-comment 133
// /// returned its URI (`didOpen` only: it is never changed or saved).
// @upstream-comment 134
// // Waits for a server still starting, so it is not tied to `running()` below.
// @upstream-comment 135
// // Servers that have this document open on their current instance.
// @upstream-comment 136
// /// Sends the documents open on instance `generation` of `server` again, as a `didChange`
// @upstream-comment 137
// /// with their unchanged text, so the server parses them with the settings it just read.
// @upstream-comment 138
// // ---- request plumbing ----
// @upstream-comment 139
// // A cell is asked only of the servers its notebook is open on (those that sync notebooks).
// @upstream-comment 140
// /// [`Self::call`], asked again when the server withdrew the answer because the text changed
// @upstream-comment 141
// /// (`ContentModified`, which arrives as a cancellation as no cancel token is passed).
// @upstream-comment 142
// /// The client advertises `retryOnContentModified` for the methods that use it.
// @upstream-comment 143
// // ---- features ----
// @upstream-comment 144
// /// LSP 3.18 `textDocument/inlineCompletion` from every server advertising
// @upstream-comment 145
// /// `inlineCompletionProvider` (`automatic`: triggered by typing, not explicitly).
// @upstream-comment 146
// // Still loading: no documentation yet, not an error.
// @upstream-comment 147
// /// Go to Implementation, with the implementations found first passed to `partial` while
// @upstream-comment 148
// /// the search goes on: jdtls answers from the project's sources quickly, then searches every
// @upstream-comment 149
// /// dependency jar for a type declared in one. Returns them all, the first ones first.
// @upstream-comment 150
// /// Implementations of the symbols at each of `positions` (gutter line
// @upstream-comment 151
// /// markers), one list per position in order. A position whose request
// @upstream-comment 152
// /// fails gets an empty list; when every one fails, the first error is
// @upstream-comment 153
// /// returned (an unavailable server is not "no implementations").
// @upstream-comment 154
// /// jdtls: the implementations in the project's sources (`openidea.java.implementations`),
// @upstream-comment 155
// /// and whether they are all there are. Its standard request builds the type hierarchy over
// @upstream-comment 156
// /// every dependency jar too, which takes long in a project with many dependencies.
// @upstream-comment 157
// /// Library classes in `jar:` targets that have no cached sources jar: the official Kotlin
// @upstream-comment 158
// /// LSP decompiles them to signatures only (`/* compiled code */`). When jdtls is running,
// @upstream-comment 159
// /// the same class from its Java model instead, decompiled with method bodies and navigable.
// @upstream-comment 160
// /// Its documents belong to jdtls ([`Self::virtual_document`] records it).
// @upstream-comment 161
// // The Kotlin server may name the jar by another path than jdtls (its own copy of a
// @upstream-comment 162
// // `system`-scope jar): its stub would be all the user gets, so take jdtls' only class
// @upstream-comment 163
// // of that name.
// @upstream-comment 164
// // jdtls' own class: its range is exact (overloads included) unless it maps a
// @upstream-comment 165
// // Lombok-generated member onto the annotation or class header, which doesn't
// @upstream-comment 166
// // name the member; only then look the declaration up in the source.
// @upstream-comment 167
// /// jdtls: where the implementation methods of the method at `pos` are declared in the
// @upstream-comment 168
// /// dependency classes `locs` point at. Its standard request answers those with `0:0`, the
// @upstream-comment 169
// /// start of the class file's decompiled source; [`JAVA_IMPLEMENTATION_LOCATIONS`] resolves
// @upstream-comment 170
// /// the declaration itself.
// @upstream-comment 171
// /// Refines the implementation `locs` of the method at `pos`: jdtls puts an implementation in
// @upstream-comment 172
// /// a dependency at the start of its decompiled class instead of at the method, which matters
// @upstream-comment 173
// /// when the gutter marker's targets are opened one by one.
// @upstream-comment 174
// // Found in the sources before the standard request searches the dependencies too.
// @upstream-comment 175
// // Only explicit Go to Implementation: gutter markers ask for every line.
// @upstream-comment 176
// // Those shown stay valid when the rest can't be found.
// @upstream-comment 177
// /// References of the symbol at `pos`. With `project_wide`, files outside
// @upstream-comment 178
// /// the servers' analysis scope that mention the name are opened for the
// @upstream-comment 179
// /// search (see [`scope`]); without, only what the servers analyse counts
// @upstream-comment 180
// /// (cheap, for bulk scans over many symbols). Java: without `libraries`,
// @upstream-comment 181
// /// only the workspace's sources are searched (`libraries_skipped`); with
// @upstream-comment 182
// /// it and `project_wide`, those found there arrive on `partial` before
// @upstream-comment 183
// /// the dependencies and the JDK are searched.
// @upstream-comment 184
// // Scoped probes back code lenses and bulk analysis. Keep their native cost;
// @upstream-comment 185
// // configuration indexing is reserved for explicit, project-wide usages.
// @upstream-comment 186
// // The configuration index is rebuilt after Java changes, which takes seconds in a
// @upstream-comment 187
// // project with many dependencies: the usages found meanwhile are shown first.
// @upstream-comment 188
// // The extension preserves method identity before JDT collapses references to locations.
// @upstream-comment 189
// // Old/custom servers retain the standard protocol, including cancellation and scope widening.
// @upstream-comment 190
// // `sources`: the workspace's source folders only, without dependency jars and the JDK.
// @upstream-comment 191
// // A library method has thousands of usages in the dependencies and the JDK,
// @upstream-comment 192
// // which take seconds to search: those in the sources (where scope widening
// @upstream-comment 193
// // searches again) are shown first, then the rest are searched once.
// @upstream-comment 194
// // Scoped probes (usage counts, bulk scans) run for many symbols at once:
// @upstream-comment 195
// // without `libraries`, the dependencies and the JDK are not searched.
// @upstream-comment 196
// // A changed source also invalidates an earlier answer retained by scope widening.
// @upstream-comment 197
// // Scope widening can retain the first answer after a failed second query.
// @upstream-comment 198
// // Prefer the second query's metadata for repeated locations.
// @upstream-comment 199
// // The Angular server searches the file's own project only: more open
// @upstream-comment 200
// // files don't widen it.
// @upstream-comment 201
// // With one server, what it finds in its own scope is shown while the files beyond
// @upstream-comment 202
// // it are searched. The CSS server's answer still loses the rule's own selector.
// @upstream-comment 203
// // The Angular server lists the declaration even when not asked to: the one
// @upstream-comment 204
// // the definition at `pos` points to is taken out of its answer. So does the CSS server
// @upstream-comment 205
// // with a selector's own rule (`.button`), always: where CSS Modules Kit defines the class
// @upstream-comment 206
// // name (`button`), vtsls lists the declaration itself when asked.
// @upstream-comment 207
// // Usages in other modules take a view per module: those in reach come first.
// @upstream-comment 208
// /// The document's widget tree, when its running Dart server published one.
// @upstream-comment 209
// /// The arguments of the call at `pos` the Flutter Property Editor shows; `None` outside a
// @upstream-comment 210
// /// call, or when no Dart server serves the document.
// @upstream-comment 211
// /// Sets the argument `name` of the call at `pos` to `value` (`None` passes null). The server
// @upstream-comment 212
// /// sends the edit back as `workspace/applyEdit`, which the apply-edit hook applies.
// @upstream-comment 213
// /// Records a published outline; whether what the open documents of `path` show changed.
// @upstream-comment 214
// /// Records published closing labels; whether what the open documents of `path` show changed.
// @upstream-comment 215
// // Not `self.conv`: it would lock `docs` again for a UTF-8 server's text.
// @upstream-comment 216
// /// Like [`Self::code_actions`], cancellable, with the servers' advertised kinds.
// @upstream-comment 217
// // Servers may ignore `only`, and the kinds kept for this one.
// @upstream-comment 218
// /// Where other files import `doc`'s file (VS Code's Find File References): tsserver's
// @upstream-comment 219
// /// `fileReferences` through vtsls' `typescript.tsserverRequest`, which also answers for a
// @upstream-comment 220
// /// `.vue` component with the Vue TypeScript plugin (vtsls' own command refuses non-TS
// @upstream-comment 221
// /// documents). Unavailable when no TypeScript server serves the document.
// @upstream-comment 222
// /// Whether a server of `doc` (`server`, when given) provides the command `name`. Code actions
// @upstream-comment 223
// /// can carry commands other editors' extensions run themselves after the edit (vtsls'
// @upstream-comment 224
// /// `_typescript.didOrganizeImports`): no server provides those.
// @upstream-comment 225
// /// Resolve only after explicit invocation; previews must never ask for input.
// @upstream-comment 226
// // Nothing to ask for a command its server doesn't provide (executing it decides).
// @upstream-comment 227
// /// Execute on the originating server and return files from successfully applied edits.
// @upstream-comment 228
// /// What `t` renames at `pos`; one without `prepareRename` renames the word there.
// @upstream-comment 229
// /// Renames across the project: like [`Self::references_streaming`], files outside the
// @upstream-comment 230
// /// server's analysis scope that mention the name are opened for the request.
// @upstream-comment 231
// /// Every server that can rename there does: the Angular server adds the
// @upstream-comment 232
// /// templates to vtsls's edit, whose own edits win where both change the same text.
// @upstream-comment 233
// /// The servers that can rename at `pos`, the first one when none can (a
// @upstream-comment 234
// /// single one is asked without `prepareRename`).
// @upstream-comment 235
// // CSS Modules Kit (vtsls) renames a class in the stylesheet and its scripts; the CSS
// @upstream-comment 236
// // server's own edit replaces the whole selector (`.button`) and would drop the dot.
// @upstream-comment 237
// // A server still analysing an edit withdraws the rename (`ContentModified`, which
// @upstream-comment 238
// // arrives as a cancellation). The user asked for it: ask again shortly instead of
// @upstream-comment 239
// // dropping it without a word, and say why if it keeps being withdrawn.
// @upstream-comment 240
// // The Angular server renames in the file's own project only, whatever is open.
// @upstream-comment 241
// // The second edit covers the first: its files stay analysed.
// @upstream-comment 242
// // ---- file operations (`workspace/willRenameFiles`, `workspace/didRenameFiles`) ----
// @upstream-comment 243
// /// Servers that may care about `paths` (with `is_dir`) moving: those serving
// @upstream-comment 244
// /// their languages (started when needed) and every other running server.
// @upstream-comment 245
// /// `{ files: [{ oldUri, newUri }] }` for the moves `t`'s `op` filters accept.
// @upstream-comment 246
// /// Some servers (tsserver) only answer for files of a loaded project: when
// @upstream-comment 247
// /// `t` has no document open, one moved file of its languages is opened for the request.
// @upstream-comment 248
// // A move may have already removed the sampled entry on disk.
// @upstream-comment 249
// /// Asks the servers for the edits that keep references intact when files or
// @upstream-comment 250
// /// folders move (`moves`: from → to, before the move happens).
// @upstream-comment 251
// /// Tells running servers that files or folders moved (`moves`: from → to, after the move).
// @upstream-comment 252
// /// Files that changed on disk, outside the editor too (a checkout, another tool), sent to
// @upstream-comment 253
// /// running servers through `workspace/didChangeWatchedFiles`. A server that registered file
// @upstream-comment 254
// /// watchers hears of what they match, including `excluded_dirs` (folders in excluded or
// @upstream-comment 255
// /// ignored trees whose entries came or went, reported as created): a package installed
// @upstream-comment 256
// /// into `.venv` or a `go.mod` rewritten by `go get` is picked up without a restart. Other
// @upstream-comment 257
// /// servers hear of their languages' files under their root; without it jdtls's incremental
// @upstream-comment 258
// /// build never sees them, so a launch runs stale classes.
// @upstream-comment 259
// ///
// @upstream-comment 260
// /// Creates and changes for documents synced on a server's current instance are left out.
// @upstream-comment 261
// /// Their text reaches the server through `didOpen`/`didChange`, including clean-buffer
// @upstream-comment 262
// /// reloads. A server that re-reads the file on the watched change (csharp-ls) would apply
// @upstream-comment 263
// /// the reload and then the `didChange` computed against the pre-reload copy, so it would
// @upstream-comment 264
// /// keep analysing content that diverges from both the disk and the editor (#1780).
// @upstream-comment 265
// /// Deletions still reach it: document sync does not describe workspace membership.
// @upstream-comment 266
// // jdtls owns its annotation-processor output; javac's copy of those files is not an edit.
// @upstream-comment 267
// // Dart watches the filesystem itself and rejects this unregistered notification.
// @upstream-comment 268
// /// Called with the folders outside the project that servers registered file watchers
// @upstream-comment 269
// /// for (a virtualenv elsewhere, a path dependency), whenever they change. Changes
// @upstream-comment 270
// /// below them go to [`Self::watched_files_changed`].
// @upstream-comment 271
// // Sorted, so a folder's subfolders follow it.
// @upstream-comment 272
// /// Checks initialized capabilities, including dynamic registrations, before choosing a formatter.
// @upstream-comment 273
// // A primary server can become unavailable while it initializes.
// @upstream-comment 274
// /// Use a transient URI so requests in the editor still see the working buffer.
// @upstream-comment 275
// /// The document's links; ones without a target are resolved when the server can.
// @upstream-comment 276
// /// The colors the servers find in the document (`textDocument/documentColor`), each tagged with
// @upstream-comment 277
// /// its server for [`Self::color_presentations`]. An answer for an older version is dropped.
// @upstream-comment 278
// /// How `color.server` would write `color` at its range (`textDocument/colorPresentation`).
// @upstream-comment 279
// // Callers are references: they may sit in files outside the server's scope.
// @upstream-comment 280
// /// The type at `pos` as the server's type hierarchy names it (with its `detail`, the
// @upstream-comment 281
// /// package for Java); `None` when there is no type there.
// @upstream-comment 282
// // Items stay raw JSON: they go back to the server as they came (`data`),
// @upstream-comment 283
// // and lsp-types mistypes `tags` (jdtls sends an array).
// @upstream-comment 284
// // ---- virtual documents ----
// @upstream-comment 285
// /// Remembers which server returned virtual URIs, so their contents and
// @upstream-comment 286
// /// requests inside them go back to it.
// @upstream-comment 287
// /// The binary archive behind a library document, never its displayed tab title.
// @upstream-comment 288
// /// Open an attached archive at the declaration under the decompiled editor's caret.
// @upstream-comment 289
// /// Whether the archive behind a cached library class changed since it was read.
// @upstream-comment 290
// /// Stats the archive: call from a blocking worker.
// @upstream-comment 291
// /// Archives behind cached library classes that changed since they were read.
// @upstream-comment 292
// /// Stats each archive: call from a blocking worker.
// @upstream-comment 293
// /// Drop cached text after JDT LS reopens the archives. A request could have
// @upstream-comment 294
// /// read the old attachment while the binary already had its new timestamp.
// @upstream-comment 295
// /// Contents of a virtual document, from the server that owns `uri`:
// @upstream-comment 296
// /// `workspace/textDocumentContent` (LSP 3.18) when the server serves the
// @upstream-comment 297
// /// scheme, jdtls' `java/classFileContents` for `jdt:` URIs. A `jar:` entry
// @upstream-comment 298
// /// is read from its archive, a `jar:` class shown as its library source
// @upstream-comment 299
// /// (see [`library_source`]) or else decompiled by the server. Cached.
// @upstream-comment 300
// // The official Kotlin LSP: `decompile` answers `{ code, language }`.
// @upstream-comment 301
// // jdtls decodes attached sources itself: its attachment encoding is
// @upstream-comment 302
// // the document's real charset, and editable ones can be re-decoded.
// @upstream-comment 303
// /// Caches `text` as the virtual document `uri`, titled `title` (else after the URI).
// @upstream-comment 304
// /// Caches a decoded `jar:` entry under the document's original URI, titled
// @upstream-comment 305
// /// after the entry; the backend owns these bytes, so they can be re-decoded.
// @upstream-comment 306
// /// The source attachment jdtls resolves for a `jdt:` class; `None` when the
// @upstream-comment 307
// /// command is unavailable or the class's container cannot be queried.
// @upstream-comment 308
// /// Updates a `jdt:` class's source attachment encoding. The command drops
// @upstream-comment 309
// /// the attachment when the path is omitted, so the resolved path is always
// @upstream-comment 310
// /// sent along with the encoding.
// @upstream-comment 311
// /// Waits until the resolved attachment reports `encoding`; `false` once
// @upstream-comment 312
// /// `until` passes. Maven applies attachment updates in a background job,
// @upstream-comment 313
// /// so the new encoding is not visible immediately after the update.
// @upstream-comment 314
// /// "Reload with Encoding" for a virtual document: re-reads its origin with
// @upstream-comment 315
// /// `encoding` and replaces the cached content. `jar:` entries are re-read
// @upstream-comment 316
// /// here; `jdt:` sources are decoded by jdtls, so its source attachment
// @upstream-comment 317
// /// encoding is updated and the contents fetched again (keeping the server's
// @upstream-comment 318
// /// text and positions in sync). Server-generated content cannot be re-decoded.
// @upstream-comment 319
// // Maven containers apply the update in a background job (persist
// @upstream-comment 320
// // attached sources, then refresh the classpath): wait until the
// @upstream-comment 321
// // resolved attachment reports the new encoding, else the refetch
// @upstream-comment 322
// // below would still decode with the old one.
// @upstream-comment 323
// // jdtls matches the existing encoding attribute by reference
// @upstream-comment 324
// // (`==`), so an entry restored from the saved container state
// @upstream-comment 325
// // gains a duplicate attribute and keeps the old value. That
// @upstream-comment 326
// // update still refreshes the container, after which a second
// @upstream-comment 327
// // update replaces the value correctly.
// @upstream-comment 328
// // JDT keeps the class file's decoded buffer cached, so
// @upstream-comment 329
// // classFileContents would still return the old decoding: re-read
// @upstream-comment 330
// // the attached source entry here, like `jar:` documents. The
// @upstream-comment 331
// // server's open document is kept in sync by the regular
// @upstream-comment 332
// // document change flow.
// @upstream-comment 333
// // Attachments that are not readable archives (e.g. folders):
// @upstream-comment 334
// // fall back to the server's contents.
// @upstream-comment 335
// /// Called when a server sends `workspace/applyEdit`; installed by `src-tauri`
// @upstream-comment 336
// /// so edits flow through `ide-workspace::Documents`.
// @upstream-comment 337
// /// Installed by `src-tauri` to apply the servers enabled / defined in settings.
// @upstream-comment 338
// /// The server's base configuration with the settings hook applied.
// @upstream-comment 339
// /// Restarts running servers whose settings-derived configuration changed
// @upstream-comment 340
// /// (e.g. a new project interpreter); stopped ones pick it up on their next start.
// @upstream-comment 341
// /// A change of `settings` alone reaches a running server without a restart.
// @upstream-comment 342
// /// Servers no longer enabled stop; newly enabled ones attach to open documents.
// @upstream-comment 343
// /// [`Self::reconfigure`] on the manager's runtime, for callers outside one (file watchers).
// @upstream-comment 344
// // Created in this pass (the jdtls of a new workspace layout): it starts with the
// @upstream-comment 345
// // current configuration, though it may not have recorded it yet.
// @upstream-comment 346
// // The settings hook may run tools (`npm root -g`), as when the server starts.
// @upstream-comment 347
// // Missing / crashed / misconfigured servers retry with the new configuration (e.g. a new PATH).
// @upstream-comment 348
// // Opens attach atomically with root selection; no document can acquire an old
// @upstream-comment 349
// // instance between removing the registry entries and detaching its documents.
// @upstream-comment 350
// /// A server gave up: its fallbacks take over the open documents, and the servers
// @upstream-comment 351
// /// they replace leave.
// @upstream-comment 352
// /// A server enabled again shadows the fallbacks attached in its place, and a
// @upstream-comment 353
// /// fallback that took over may replace a server attached earlier: they leave the
// @upstream-comment 354
// /// open documents, and stop once no document uses them.
// @upstream-comment 355
// /// Stops and forgets the servers that none of their languages uses any more.
// @upstream-comment 356
// /// Drops stopped servers from the list and tells the UI they are gone.
// @upstream-comment 357
// /// Emits every server's current diagnostics again: a UI that (re)loaded
// @upstream-comment 358
// /// after they were published has missed those events.
// @upstream-comment 359
// // Only the restart itself holds the lock: a start can take minutes (a Gradle or
// @upstream-comment 360
// // Maven import), and `reconfigure` and `shutdown_all` wait for it.
// @upstream-comment 361
// // Started again: it shadows the fallbacks that took over while it was down.
// @upstream-comment 362
// // Still importing the project: the restart worked, the server is just not ready yet.
// @upstream-comment 363
// /// Stops `server` on request. It stays down until a document it serves is opened again,
// @upstream-comment 364
// /// which starts it like any first start.
// @upstream-comment 365
// /// Gracefully stops the current instance (`shutdown` + `exit`, then kill).
// @upstream-comment 366
// // A server we connected to without starting it (an open Godot editor) is not
// @upstream-comment 367
// // ours to shut down: only the connection closes.
// @upstream-comment 368
// /// Up to `limit` files below `dir` (hidden folders, `node_modules` and `target` skipped).
// @upstream-comment 369
// /// Whole-file `source.*` actions (Optimize Imports, fix all) don't act on
// @upstream-comment 370
// /// diagnostics; passing them makes some servers hold back (tsserver keeps
// @upstream-comment 371
// /// unused imports while the file has errors).
// @upstream-comment 372
// /// Preparing a call / type hierarchy found no symbol at the position: the UI
// @upstream-comment 373
// /// then retries at the enclosing declaration.
// @upstream-comment 374
// // Characterize the fallback, not a promise that this is the correct consumer
// @upstream-comment 375
// // context for a shared dependency. No gopls process is launched in these tests.
// END UPSTREAM COMMENT AUDIT
