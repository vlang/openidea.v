// Preserved comments from crates/ide-host/src/project.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module projecthost

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! One open project folder: documents, index, language servers, repositories,
// @upstream-comment 2
// //! watchers and the per-project services, opened by [`crate::Host::open_project`].
// @upstream-comment 3
// /// Everything bound to one open project folder.
// @upstream-comment 4
// /// Cancelled synchronously when this project incarnation begins closing.
// @upstream-comment 5
// /// Window-scoped event sink, for commands that emit project events.
// @upstream-comment 6
// /// The app's language definitions with this project's File Types applied.
// @upstream-comment 7
// /// Undo stack of file move / rename refactorings.
// @upstream-comment 8
// /// Git repositories: the one containing the project root and those nested below it.
// @upstream-comment 9
// /// Explicitly opened external logs remain read-only and outside project indexing.
// @upstream-comment 10
// /// Incrementally maintained syntax trees of the open documents.
// @upstream-comment 11
// /// Tree-sitter structure queries (LSP fallback) over `syntax`.
// @upstream-comment 12
// /// Roots auto-detected from build files; see [`Project::roots`].
// @upstream-comment 13
// /// The excluded folders of the workspace's other projects; see [`member_excludes`].
// @upstream-comment 14
// /// Per-project cache directory (build tool sync results…).
// @upstream-comment 15
// /// Pending launches and retained snapshots, scoped to each workspace project.
// @upstream-comment 16
// /// Reasons this window was already told why Kotlin is debugged with kotlin-debug-adapter.
// @upstream-comment 17
// /// Files each Xcode configuration's last `xcodebuild` reported problems in, by configuration id.
// @upstream-comment 18
// /// The completion only some plugins asked to complete again ([`crate::ops::lsp::lsp_completion`]).
// @upstream-comment 19
// /// Database tool window: data sources and their connections.
// @upstream-comment 20
// /// HTTP Client responses (IDEA's `.idea/httpRequests`), in the app data dir.
// @upstream-comment 21
// /// Coding agent tasks (Agents tool window).
// @upstream-comment 22
// /// Native notebooks and owned kernels, scoped to this project incarnation.
// @upstream-comment 23
// /// Flutter's devices; its daemon starts when the UI first asks for them.
// @upstream-comment 24
// /// Flutter DevTools; its server starts when the UI first asks for it.
// @upstream-comment 25
// /// Flutter Widget Preview; its server starts when its tool window first opens.
// @upstream-comment 26
// /// Watchers of the Project Structure content roots outside the project folder.
// @upstream-comment 27
// /// Watchers of folders outside the project that language servers registered file
// @upstream-comment 28
// /// watchers for (a virtualenv elsewhere, a path dependency).
// @upstream-comment 29
// /// Git metadata of repositories whose git directory lies outside the project folder.
// @upstream-comment 30
// /// Picks up data sources edited on disk outside the Database tool window.
// @upstream-comment 31
// /// The Plots tool window's folder watch, started by the first Python run ([`crate::ops::plots`]).
// @upstream-comment 32
// /// A LightEdit window's loose files ([`Host::open_light`]): global settings only,
// @upstream-comment 33
// /// nothing indexed, no language servers, repositories or project services.
// @upstream-comment 34
// // Untitled buffers belong to the window, not a project: they follow it
// @upstream-comment 35
// // into the project's fresh document registry.
// @upstream-comment 36
// // Reject a damaged manifest before replacing the currently open project.
// @upstream-comment 37
// // The window reloaded (or asked again) for the project it already has: keep
// @upstream-comment 38
// // it, with its warm index, language servers and unsaved documents.
// @upstream-comment 39
// // A window takes the root over from the MCP server's background project, whose
// @upstream-comment 40
// // shutdown the wait below sits out; none opens until this open is over.
// @upstream-comment 41
// // Before anything the project starts: its children get the project's environment.
// @upstream-comment 42
// // Builds may have changed while no watcher was looking.
// @upstream-comment 43
// // The project's own registry: File Types associations may be project-scoped.
// @upstream-comment 44
// // Workspace members have independent settings.
// @upstream-comment 45
// // After the global plugins: they keep the IDE's copies.
// @upstream-comment 46
// // Attached dependency projects are source, so basedpyright/Pyright should
// @upstream-comment 47
// // resolve imports into them. A container target already supplies its own
// @upstream-comment 48
// // `extraPaths` (the site-packages snapshot); don't mix local sources into it.
// @upstream-comment 49
// // The folders added to the paths of the interpreter this server analyses with.
// @upstream-comment 50
// // Before anything reads the install the command resolves to.
// @upstream-comment 51
// // A workspace member keeps its build model under its own key (Build Project).
// @upstream-comment 52
// // After the overrides: the PHP version they may set decides the storage.
// @upstream-comment 53
// // After the import settings: they extend the workspace folder's name.
// @upstream-comment 54
// // Shared handle: `unwatched_reason` is a live query on the watcher,
// @upstream-comment 55
// // filled after `start` returns so the on-change callback can reach it.
// @upstream-comment 56
// // One-shot latch for the post-start watch-limit warning (#1915): the
// @upstream-comment 57
// // synchronous startup walk and a later batch can both observe it.
// @upstream-comment 58
// // Not while loading: a first `use flake` may write `flake.lock` itself.
// @upstream-comment 59
// // Atomic saves by external tools surface as `created`.
// @upstream-comment 60
// // A framework's root marker (`angular.json`) created or deleted: its
// @upstream-comment 61
// // templates gain or lose their mode. Markers in `node_modules` only
// @upstream-comment 62
// // count here when the folder isn't excluded (it is by default).
// @upstream-comment 63
// // Build files / conventional folders changed: re-detect roots.
// @upstream-comment 64
// // Detected excluded folders (`target`, `build`) leave the index too.
// @upstream-comment 65
// // A repository was cloned / initialised / removed below the project:
// @upstream-comment 66
// // its `.git/HEAD` appeared or went. A linked worktree's `.git` is a
// @upstream-comment 67
// // plain gitfile, and that file is the only marker written inside the
// @upstream-comment 68
// // worktree itself, so the `.git` path counts too.
// @upstream-comment 69
// // A linked worktree was registered or unregistered in the main
// @upstream-comment 70
// // gitdir: `git worktree add` / `remove` creates or deletes
// @upstream-comment 71
// // `.git/worktrees/<name>`. Its own gitfile is written before the
// @upstream-comment 72
// // watcher can watch the new directory, so this entry is what
// @upstream-comment 73
// // Linux per-directory watchers see.
// @upstream-comment 74
// // the `.git` component itself
// @upstream-comment 75
// // A repository folder moved or restored into the project: no `.git` event is
// @upstream-comment 76
// // written inside it before the watcher sees the new directory, its creation is
// @upstream-comment 77
// // the signal. A `git clone` / `git init` inside the project already arrives
// @upstream-comment 78
// // through the `.git` paths above; this covers the whole tree being brought in.
// @upstream-comment 79
// // A watch limit hit after startup (per-directory mode, Linux):
// @upstream-comment 80
// // folders past the limit never sync — surface it once, like
// @upstream-comment 81
// // the polling fallback below (#1915). The check itself is
// @upstream-comment 82
// // deferred to here, on a batch that already had events.
// @upstream-comment 83
// // A watch can also be refused part-way through the synchronous startup
// @upstream-comment 84
// // walk (large tree, SYNC_WATCH_BUDGET) — after start() returns, before
// @upstream-comment 85
// // any batch. Emit the same warning so the limit isn't silent there either.
// @upstream-comment 86
// // Scratch files live outside the project; watch them too so the
// @upstream-comment 87
// // Project view and open editors follow changes made there.
// @upstream-comment 88
// /// Database connections, HTTP Client history and coding agents of the project at `root`.
// @upstream-comment 89
// // Outside the app data dir: its path has spaces on macOS, which trips up build scripts.
// @upstream-comment 90
// // The skill policies sessions resolve against: both settings layers and the
// @upstream-comment 91
// // workspace's trust as it stands when a session starts.
// @upstream-comment 92
// /// Opens `window` for editing loose files (LightEdit), `file` first: documents
// @upstream-comment 93
// /// with syntax highlighting, saving and Local History over the global settings,
// @upstream-comment 94
// /// without an index, language servers, repositories or project settings. A
// @upstream-comment 95
// /// window already in LightEdit keeps its session; only its watchers grow.
// @upstream-comment 96
// /// LightEdit without a file (a welcome window's File › New File): rooted
// @upstream-comment 97
// /// at the user's home folder, watching nothing until a buffer is saved
// @upstream-comment 98
// /// into a real folder ([`Project::watch_light_dir`]).
// @upstream-comment 99
// // Untitled buffers belong to the window: they follow it out of a project.
// @upstream-comment 100
// // A quiet private folder stands in until the first save brings a
// @upstream-comment 101
// // real folder in.
// @upstream-comment 102
// /// LightEdit: follow external changes to the files of `dir` (its own entries only).
// @upstream-comment 103
// /// The documents of a project whose languages and UI modes `languages` detects,
// @upstream-comment 104
// /// looking for frameworks' root markers up to `root` (anywhere for loose files).
// @upstream-comment 105
// /// Data sources edited on disk outside the Database tool window (by hand, by a coding
// @upstream-comment 106
// /// agent): connections made with the old settings close and the tree re-reads them,
// @upstream-comment 107
// /// without reopening the project.
// @upstream-comment 108
// /// `flutter` / `dart` as Settings › Flutter chooses them, read each time the daemon or DevTools starts.
// @upstream-comment 109
// /// Looks for repositories nested below the project (and the one containing it);
// @upstream-comment 110
// /// emits `VcsChanged` when the set of roots changed.
// @upstream-comment 111
// /// The repository containing `root` and those nested below it or below a content root,
// @upstream-comment 112
// /// with the project's Directory Mappings applied.
// @upstream-comment 113
// /// The project-open scan and the watcher's rescan share these skip rules.
// @upstream-comment 114
// // Git integration off: the project has no repositories, so nothing runs git for it.
// @upstream-comment 115
// /// The repository roots detection finds, before Directory Mappings exclude or add any.
// @upstream-comment 116
// /// Settings › Version Control › Git › Enable Git integration (effective value).
// @upstream-comment 117
// /// Settings › Version Control › Git › Path to Git executable, this project's value (its own
// @upstream-comment 118
// /// layer over the global one); `None` when it is empty or the project is not trusted.
// @upstream-comment 119
// /// Every git started for the project runs it: the project's repositories carry it, and work
// @upstream-comment 120
// /// that opens repositories of its own (agent worktrees, gh, plugins) passes it to
// @upstream-comment 121
// /// [`ide_vcs::with_git_executable`].
// @upstream-comment 122
// /// The project's git repositories.
// @upstream-comment 123
// /// Runs `f` with the repository whose root is `at`, the project's primary repository
// @upstream-comment 124
// /// when `None`; fails when there is none (a repository-scoped command never falls back
// @upstream-comment 125
// /// to another repository).
// @upstream-comment 126
// /// Log read operations may also use an explicitly opened external worktree.
// @upstream-comment 127
// /// Mutations continue to use `with_repo_at` and cannot reach these repositories.
// @upstream-comment 128
// /// Runs `f` with the repository `path` (a file or folder) belongs to.
// @upstream-comment 129
// /// `with_repo_of` through the backend-agnostic Changes-view surface.
// @upstream-comment 130
// /// `with_repo_at` through the backend-agnostic Changes-view surface.
// @upstream-comment 131
// /// `with_log_repo_at` through the backend-agnostic Changes-view surface.
// @upstream-comment 132
// /// `with_log_repo_of` through the backend-agnostic Changes-view surface.
// @upstream-comment 133
// /// `with_repo_recorded` through the backend-agnostic Changes-view surface.
// @upstream-comment 134
// /// Runs `f` with the project's primary git repository, or fails when the project is not under git.
// @upstream-comment 135
// // Failed operations can also leave changed files (for example merge conflicts).
// @upstream-comment 136
// /// Runs a VCS operation that rewrites the working tree (checkout, merge,
// @upstream-comment 137
// /// rebase, pull, reset, stash, rollback): Local History gets a label and a
// @upstream-comment 138
// /// snapshot of every locally changed file before, and a label after.
// @upstream-comment 139
// /// Clean buffers follow the resulting files before returning; `None` omits the history labels.
// @upstream-comment 140
// /// Local History snapshots of `paths` before a refactoring changes them.
// @upstream-comment 141
// /// Effective source / test / resource / excluded roots (detected + Project Structure marks).
// @upstream-comment 142
// /// Where the Maven / Gradle tool windows cache what the build tools reported.
// @upstream-comment 143
// /// File masks (`ide_search::FileMask`) for Find in Files and inspections: the
// @upstream-comment 144
// /// excluded roots, the ignored names and the "Exclude files" patterns (files,
// @upstream-comment 145
// /// and everything under such folders).
// @upstream-comment 146
// /// [`Self::search_excludes`] for paths below `dir` (the project folder or a content root),
// @upstream-comment 147
// /// relative to it: an attached project's own excluded folders apply there, not this project's.
// @upstream-comment 148
// /// Project files of `q.languages` under `q.root` containing `q.word` as a whole
// @upstream-comment 149
// /// word (unsaved buffers included; excluded roots, ignored names and
// @upstream-comment 150
// /// `.gitignore`d folders skipped, while `.gitignore`d files elsewhere count, as
// @upstream-comment 151
// /// in IDEA's project scope): the files a references search opens on its server.
// @upstream-comment 152
// // Directories the server analyses fully: their files are never read.
// @upstream-comment 153
// /// `files.exclude`, the ignored names and the effective excluded roots (user-marked and detected).
// @upstream-comment 154
// /// The exclude globs below `dir` (the project folder or a content root), relative to it: a
// @upstream-comment 155
// /// project attached to this one has its own excluded folders, the other roots share these.
// @upstream-comment 156
// /// The workspace projects outside this one's folder, which have exclusions of their own.
// @upstream-comment 157
// /// Where `path`'s exclusions are matched from: the workspace project outside this one holding
// @upstream-comment 158
// /// it, else the project folder (whose globs cover the projects inside it, anchored there).
// @upstream-comment 159
// /// Project Structure content roots besides the project folder (existing directories).
// @upstream-comment 160
// /// Applies Settings › File Types; open documents whose language changed are
// @upstream-comment 161
// /// re-detected (language servers and syntax trees follow) and the index
// @upstream-comment 162
// /// re-parses the files whose language changed.
// @upstream-comment 163
// /// Applies changed content roots and exclude settings to the index (which
// @upstream-comment 164
// /// rescans in the background) and the file watchers, without reopening the project.
// @upstream-comment 165
// /// Use the open document's selected encoding, or the same detection/settings as opening it.
// @upstream-comment 166
// // The working file only when it is a regular file: a path that is a directory there
// @upstream-comment 167
// // (a committed symlink to a folder, a file replaced by a folder) has only its blob.
// @upstream-comment 168
// /// Current text of `path`: the open buffer when available, else the file on disk.
// @upstream-comment 169
// /// Files the watcher reports per batch that Local History snapshots.
// @upstream-comment 170
// /// Local History for changes made outside the IDE (other tools, VCS, deletions).
// @upstream-comment 171
// /// Contents equal to the last snapshot (e.g. the IDE's own saves) are skipped.
// @upstream-comment 172
// /// The batch's ignored files (`.env`), split into those still on disk and those removed.
// @upstream-comment 173
// /// Only explicit workspace containers exclude their root from indexed content.
// @upstream-comment 174
// /// Excluded folders (as `/`-anchored globs) by workspace project.
// @upstream-comment 175
// /// The excluded folders of the workspace's projects besides `root`, each from its own Project
// @upstream-comment 176
// /// Structure settings and build files (as when it is opened alone), relative to its folder.
// @upstream-comment 177
// // A workspace folder is no project of its own: its excluded folders apply in every member.
// @upstream-comment 178
// /// The exclude globs below the workspace project `dir`: the ignored names and "Exclude files"
// @upstream-comment 179
// /// patterns apply everywhere, excluded folders only in the project that marked them.
// @upstream-comment 180
// /// The excluded folders of the workspace projects inside `root` (those its walk covers),
// @upstream-comment 181
// /// anchored at `root`.
// @upstream-comment 182
// /// The member roots of an explicit workspace container (empty for a plain
// @upstream-comment 183
// /// project): how the editor and the language servers resolve a file's own
// @upstream-comment 184
// /// project in a project window group. Also the roots the plugin surface may
// @upstream-comment 185
// /// reach into — see `plugins::api`.
// @upstream-comment 186
// /// Workspace members in manifest order, or the attached projects outside the project and
// @upstream-comment 187
// /// those inside it that its walk skips as ignored (a git worktree under an ignored folder),
// @upstream-comment 188
// /// extra Project Structure directories, Gradle project folders outside the project, and
// @upstream-comment 189
// /// directories of Maven POMs linked from outside it and, when `trusted`, of the Maven reactor's
// @upstream-comment 190
// /// modules there (`build_cache` holds the Gradle and Maven sync results).
// @upstream-comment 191
// /// The content roots plus the projects attached inside this one. The index covers those
// @upstream-comment 192
// /// already, but each is a project of its own (a git worktree under the project, a nested
// @upstream-comment 193
// /// Cargo workspace), so its files get a language server rooted there, not at this root.
// @upstream-comment 194
// /// The roots a file may navigate into: its own root (the workspace member containing it, or
// @upstream-comment 195
// /// the project root) plus that root's configured dependencies. A workspace member depends
// @upstream-comment 196
// /// only on the roots picked per member in Project Structure › Dependencies —
// @upstream-comment 197
// /// being attached to the workspace never makes its code navigable by itself.
// @upstream-comment 198
// /// Cached navigation roots per (project, file), with the instant they were computed.
// @upstream-comment 199
// // Hover probes and import-segment clicks repeat these lookups for the same file,
// @upstream-comment 200
// // and each uncached call re-reads the workspace file: memoize briefly. The short
// @upstream-comment 201
// // TTL keeps settings and workspace edits near-immediate.
// @upstream-comment 202
// /// The dependency roots configured for `own`, keyed by IPC path. The settings UI writes
// @upstream-comment 203
// /// keys as it received the member paths (IPC form); a hand-edited settings.toml may not,
// @upstream-comment 204
// /// so compare normalized rather than only by exact match.
// @upstream-comment 205
// /// Dependency roots of `root`, for a Python language server's `analysis.extraPaths`.
// @upstream-comment 206
// /// In a workspace a member depends only on the roots picked for it in Project
// @upstream-comment 207
// /// Structure › Dependencies; outside one, the project-level `dependencies` list applies.
// @upstream-comment 208
// // A `src` layout keeps its packages one level down; basedpyright searches a
// @upstream-comment 209
// // project's own `src` by itself, but not an extra path's.
// @upstream-comment 210
// /// Watches a content root outside the project: the index, open documents and
// @upstream-comment 211
// /// Local History follow its changes like the project folder's.
// @upstream-comment 212
// /// Watches `roots` (outside the project) for the language servers that asked to.
// @upstream-comment 213
// // Not project files: nothing else hears of them.
// @upstream-comment 214
// // A workspace member's PHP language level follows its own composer.json.
// @upstream-comment 215
// // A member outside the project folder: its repository changes (commit, checkout,
// @upstream-comment 216
// // fetch, pull) reach the UI only through this watcher.
// @upstream-comment 217
// /// A tsconfig.json / jsconfig.json (or a `tsconfig.*.json` one extends) changed: the tsserver
// @upstream-comment 218
// /// plugins it declares are part of vtsls' configuration.
// @upstream-comment 219
// /// Whether the `composer.json` of `root` is among `paths`: the PHP language level follows it
// @upstream-comment 220
// /// (`ide_sdk::php`).
// @upstream-comment 221
// /// Where agent tasks create their worktrees: next to the project, `<parent>/<name>.worktrees`,
// @upstream-comment 222
// /// so they sit on the project's drive and outside its tree (not indexed, watched or shown in
// @upstream-comment 223
// /// its git status); `fallback` for a project at a filesystem root.
// @upstream-comment 224
// /// The unlinked Maven POMs jdtls leaves out, and the build files (`file:` URIs) it is to
// @upstream-comment 225
// /// import when that takes more than exclusions: an unlinked module of a linked reactor.
// @upstream-comment 226
// /// Those then include the Gradle build, which jdtls would otherwise find by itself.
// @upstream-comment 227
// /// Explicit Gradle imports must retain Eclipse projects without re-importing generated build metadata.
// @upstream-comment 228
// /// The detected roots with the last Gradle sync's source sets first: Gradle evaluated what
// @upstream-comment 229
// /// static detection guesses. Folders outside the project keep their absolute path, which
// @upstream-comment 230
// /// `normalize` turns into the same form the UI compares (`Users/me/svc/src/main/java`);
// @upstream-comment 231
// /// their `detected_from` owner keeps its leading `/` or drive (`<project>/Gradle`) so
// @upstream-comment 232
// /// module lists still address them as absolute paths.
// @upstream-comment 233
// // `<module>/Gradle`, like the `<module>/build.gradle` static detection reports, so the
// @upstream-comment 234
// // UI still finds the module after a sync. Projects outside the root keep their
// @upstream-comment 235
// // absolute owner (without `normalize`, which strips a leading `/`), except an ancestor
// @upstream-comment 236
// // of the root (opened from a subproject) or a filesystem/drive root, which stay
// @upstream-comment 237
// // `Gradle` so they cannot shadow in-project modules or collapse to a bare drive `D:`.
// @upstream-comment 238
// // Stable FNV-1a directory name per project for caches.
// @upstream-comment 239
// /// The environment values of agent files in [`crate::agent_secrets::AgentSecrets`]; the
// @upstream-comment 240
// /// window is told (once) when they had to go to the owner-only file instead.
// @upstream-comment 241
// // Language servers choke on huge files (IDEA disables code insight too);
// @upstream-comment 242
// // changes to documents never opened on a server are ignored.
// @upstream-comment 243
// /// Feeds the code cells of open notebooks to the Python language servers that sync notebooks.
// @upstream-comment 244
// // Notebooks run Python kernels only.
// @upstream-comment 245
// /// Feeds document edits into the per-project syntax tree cache.
// @upstream-comment 246
// /// Documents edited since they were opened: only the first edit looks for a missing original.
// @upstream-comment 247
// // The file on disk still has its content from before the edit.
// @upstream-comment 248
// /// Uploads saved files: remote files' local copies, and automatic upload to the default server.
// @upstream-comment 249
// /// Reports a failed automatic transfer (successes stay quiet).
// @upstream-comment 250
// // The whole reactor unlinked: the import exclusions are enough.
// @upstream-comment 251
// // External links must not replace jdtls's scan of the opened root with a build-file list.
// @upstream-comment 252
// /// Commits, checkouts and resets made outside the IDE in a git directory the project
// @upstream-comment 253
// /// watcher doesn't see (the project is a subfolder of its repository, or a linked worktree).
// @upstream-comment 254
// /// Whether a VCS metadata path changed for a reason other than our own status run
// @upstream-comment 255
// /// refreshing an index: the main repository's `.git/index` or a linked worktree's
// @upstream-comment 256
// /// `.git/worktrees/<id>/index`.
// @upstream-comment 257
// // What static detection reports for this layout before the first sync.
// @upstream-comment 258
// // A project outside the root keeps its absolute owner so module lists still address it.
// @upstream-comment 259
// // Opened at `composite/app` while Gradle discovers parent `composite/settings.gradle`
// @upstream-comment 260
// // (so `composite` is an ancestor of `root`), plus external roots owned by `/` or `D:/`.
// @upstream-comment 261
// // Opened at canonical `real/app`, while Gradle reports projects through the symlink `link`.
// @upstream-comment 262
// // Same contents, different stat data: status must refresh the index.
// @upstream-comment 263
// // Project-level dependencies are ignored: inside a workspace, members pick their own.
// @upstream-comment 264
// // The index walks the nested project as part of the root ...
// @upstream-comment 265
// // ... while its files go to a language server of its own.
// @upstream-comment 266
// // The project's own folders, and those of the project its walk covers, anchored there.
// @upstream-comment 267
// // A workspace folder's own excluded folders apply in every member, as before.
// @upstream-comment 268
// /// A commit made in a terminal refreshes the project's VCS state when the project folder
// @upstream-comment 269
// /// is the repository root, a subfolder of it, or a linked worktree, and for a submodule.
// END UPSTREAM COMMENT AUDIT
