// Preserved comments from crates/ide-build/src/gradle.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module gradlemodel

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Gradle projects for the Gradle tool window: the project structure from
// @upstream-comment 2
// //! `settings.gradle(.kts)` (read statically) and the task list from
// @upstream-comment 3
// //! `gradle tasks --all` (after a sync; until then the usual tasks of the
// @upstream-comment 4
// //! applied plugins are shown).
// @upstream-comment 5
// /// Project-relative directory of the build (where `settings.gradle` is); `""` = project root.
// @upstream-comment 6
// /// The root project first, then subprojects in `include` order.
// @upstream-comment 7
// /// `gradlew` of the build (absolute), else `gradle`.
// @upstream-comment 8
// /// Environment for runs (`JAVA_HOME`); filled in by the shell.
// @upstream-comment 9
// /// When the task list was last read from Gradle (Unix ms); `None` = static defaults.
// @upstream-comment 10
// /// Gradle path: `:` for the root project, `:app`, `:libs:core`; for a project of a
// @upstream-comment 11
// /// nested build its identity path (`:lib:core`), which addresses its tasks from the root.
// @upstream-comment 12
// /// Project-relative directory.
// @upstream-comment 13
// /// Project-relative build script, if any.
// @upstream-comment 14
// /// Configurations Gradle can resolve, or null before Gradle reports the project.
// @upstream-comment 15
// /// Identity path of the nested build holding the project (`:lib` for `includeBuild`,
// @upstream-comment 16
// /// `:buildSrc`); null for the opened build.
// @upstream-comment 17
// /// Lower-case group (`build`, `build setup`, `other`).
// @upstream-comment 18
// /// A Groovy / Kotlin script with `//` and `/* */` comments removed.
// @upstream-comment 19
// /// Quoted string literals in `s`.
// @upstream-comment 20
// /// Arguments of `include(...)` (Kotlin) or `include 'a', 'b'` (Groovy, continued
// @upstream-comment 21
// /// over lines that end with a comma).
// @upstream-comment 22
// /// What a settings script declares, read statically.
// @upstream-comment 23
// /// Included project paths (`:app`), in declaration order.
// @upstream-comment 24
// /// Project directories that differ from the default `<path>` under the build
// @upstream-comment 25
// /// dir, relative to it: `includeFlat` siblings and literal `projectDir = file(..)`.
// @upstream-comment 26
// /// The included projects, root project name and directory overrides of a settings script.
// @upstream-comment 27
// /// Interpolated (`"$m"`) names and directories cannot be read without Gradle and are skipped.
// @upstream-comment 28
// // `includeFlat 'a'` is the sibling directory `../a` of the root project.
// @upstream-comment 29
// // `project(':a').projectDir = file('../a')`; a later assignment wins, as in Gradle.
// @upstream-comment 30
// /// `a/b/../c` → `a/c`, without touching the filesystem.
// @upstream-comment 31
// /// The first automatically discovered build, for callers operating on one build.
// @upstream-comment 32
// /// How long [`cached_build_dirs`] reuses a walk. Project roots, content roots and the index
// @upstream-comment 33
// /// ask for the builds many times while a project opens; on a network share each walk is
// @upstream-comment 34
// /// thousands of round trips. A build file changing in a project calls [`forget_build_dirs`].
// @upstream-comment 35
// /// Walks for builds now; the result also refreshes [`cached_build_dirs`].
// @upstream-comment 36
// /// Forgets the discovered Gradle builds of `root`, and of folders above or below it
// @upstream-comment 37
// /// (after a build or settings script appeared, changed or was removed there).
// @upstream-comment 38
// /// The tasks Gradle's own plugins add, for display before the first sync.
// @upstream-comment 39
// /// Reads the Gradle build under `root` (no Gradle run), or `None` when there is none.
// @upstream-comment 40
// /// The project `path` in `pdir`, with the default tasks of its build script.
// @upstream-comment 41
// /// Outside `root` the directory stays absolute (`rel` falls back).
// @upstream-comment 42
// /// A project as Gradle evaluated it (the sync's init script, `gradle-model.gradle`).
// @upstream-comment 43
// /// Absolute, canonical.
// @upstream-comment 44
// /// Absolute output folder (`layout.buildDirectory`).
// @upstream-comment 45
// /// Toolchain language version, else target compatibility.
// @upstream-comment 46
// /// Identity path of the nested build (included build, buildSrc) reporting the project.
// @upstream-comment 47
// /// Absolute source folders (Java, Kotlin, Groovy, …), which need not exist.
// @upstream-comment 48
// /// Absolute resource folders.
// @upstream-comment 49
// /// Set when Gradle changes the resources while copying them (filters, `expand`, renames,
// @upstream-comment 50
// /// includes / excludes, extra sources), which the Java language server's copy does not.
// @upstream-comment 51
// /// The task that copies a source set's resources, and where it writes them.
// @upstream-comment 52
// /// Task name in its project (`processResources`).
// @upstream-comment 53
// /// Absolute output folder.
// @upstream-comment 54
// /// The projects printed by `gradle-model.gradle`; malformed lines are skipped.
// @upstream-comment 55
// /// Source roots of the reported source sets: `(absolute folder, role, absolute folder of its project)`.
// @upstream-comment 56
// // A folder shared by `main` and another set is `main`'s, as in IDEA.
// @upstream-comment 57
// // IDEA excludes the build folder of every module.
// @upstream-comment 58
// /// Role of a folder a Gradle sync reported.
// @upstream-comment 59
// /// Replaces the statically read projects with the ones Gradle reported (root first):
// @upstream-comment 60
// /// settings scripts may compute their projects, which no static reading sees.
// @upstream-comment 61
// // buildSrc is built before the build, never addressable as `:buildSrc:<task>`.
// @upstream-comment 62
// // Each build reports its projects when it is evaluated (nested builds first).
// @upstream-comment 63
// // One JDK runs the whole build: the newest any module needs.
// @upstream-comment 64
// /// Project directories outside `root`, outermost only (`../svc`, not also `../svc/sources/app`):
// @upstream-comment 65
// /// the folders IDEA shows as extra top-level module roots.
// @upstream-comment 66
// /// Loads exactly this build, without searching its child folders.
// @upstream-comment 67
// // Linked builds are saved with forward slashes; rebuild the path so the launcher
// @upstream-comment 68
// // and module folders use the platform's separators.
// @upstream-comment 69
// /// Validates user-selected build folders and stores a stable, deduplicated identity.
// @upstream-comment 70
// /// The form `normalize_linked_projects` saves `dir` in, also for a folder that no longer
// @upstream-comment 71
// /// exists, so a path the UI sends (`C:\…` on Windows) matches the saved entry.
// @upstream-comment 72
// /// Linked build identities without reading their scripts, as of now (a sync, a build).
// @upstream-comment 73
// /// [`linked_dirs`] for hot paths (project and index roots): discovered builds are reused for a while.
// @upstream-comment 74
// /// A build's task paths are local to it, so sync caches must be local to its identity too.
// @upstream-comment 75
// /// `JavaLanguageVersion.of(21)` / `sourceCompatibility = JavaVersion.VERSION_17` in a build script.
// @upstream-comment 76
// /// Configurations whose dependencies are libraries (`testFixturesImplementation` ends in one).
// @upstream-comment 77
// /// `(group, artifact, version)` of the external dependencies a build script declares:
// @upstream-comment 78
// /// `implementation 'g:a:v'`, `api("g:a:v:classifier@jar")`, and the map notation
// @upstream-comment 79
// /// `implementation group: 'g', name: 'a', version: 'v'` (Groovy) / `group = "g", …` (Kotlin).
// @upstream-comment 80
// /// Versions written as `${gsonVersion}` are filled in from `properties` (`ext` values, see
// @upstream-comment 81
// /// [`script_properties`]); ranges, unknown names and catalog aliases (`libs.x`) are skipped.
// @upstream-comment 82
// /// `line` split at `{` and `;` outside quoted strings, so a `${version}` stays in one piece.
// @upstream-comment 83
// /// `apply from: 'x.gradle'` (Groovy) and `apply(from = "x.gradle.kts")` (Kotlin DSL)
// @upstream-comment 84
// /// targets, as written in the script.
// @upstream-comment 85
// /// Literal extra properties declared by Groovy's `ext` or Kotlin's `extra`.
// @upstream-comment 86
// /// The build script of a project and, recursively, the scripts it applies with `apply from`,
// @upstream-comment 87
// /// read from disk: absolute path and text. Targets that do not exist are skipped.
// @upstream-comment 88
// /// Relative targets are project-scoped, with a lenient fallback beside the applying script.
// @upstream-comment 89
// /// `2.8.9` for `${gsonVersion}` / `$gsonVersion` / `${ext.gsonVersion}`; unknown names and
// @upstream-comment 90
// /// expressions are left as written, so ranges and catalogs stay skipped.
// @upstream-comment 91
// /// Whether `index` starts a whole word in `text` (not `reapply`, `my.apply`).
// @upstream-comment 92
// /// Identifiers outside quoted strings, with their byte positions.
// @upstream-comment 93
// // Do not turn a computed value (`'1.' + suffix`) into a concrete version.
// @upstream-comment 94
// /// The quoted string at the start of `s`, and how many bytes it spans.
// @upstream-comment 95
// /// Byte index of the `}` closing a `{` that was already consumed, ignoring quoted text.
// @upstream-comment 96
// /// `name = 'value'` pairs in `text`.
// @upstream-comment 97
// /// Every settings and build script of the model (for change detection).
// @upstream-comment 98
// // Scripts a build script applies are build files too: editing one can change the model.
// @upstream-comment 99
// // The settings of each nested build (its root project's folder).
// @upstream-comment 100
// // What IDEA's auto-import also watches: properties, the wrapper and version catalogs.
// @upstream-comment 101
// /// A build script without comments and with whitespace runs collapsed, so editing a
// @upstream-comment 102
// /// comment or reformatting does not make a sync stale (IDEA hashes lexer tokens alike).
// @upstream-comment 103
// /// `(project path, task)` from `gradle tasks --all` console output; tasks listed as
// @upstream-comment 104
// /// `app:run` belong to `:app`, unqualified ones to the root project `:`.
// @upstream-comment 105
// /// Static fallback until Gradle has reported its tasks.
// @upstream-comment 106
// // A walk per call is thousands of round trips on a network share.
// @upstream-comment 107
// // A sync sees a new build at once, and so does every later lookup.
// @upstream-comment 108
// // Saved by linking; unlinking may send a native, absolute or non-canonical spelling.
// @upstream-comment 109
// // A folder deleted since it was linked still matches its saved entry.
// @upstream-comment 110
// // Even a local path resembling a URL must not be read.
// @upstream-comment 111
// // In evaluation order, as the init script prints it: nested builds first.
// END UPSTREAM COMMENT AUDIT
