// Preserved comments from crates/ide-language/src/registry.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module languageregistry

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// /// Built-in definitions, embedded at compile time. Add new languages here.
// @upstream-comment 2
// /// Built-in definitions and the user's `languages/*.toml`.
// @upstream-comment 3
// /// Languages of enabled plugins, shared by every fork; `base` wins on id clashes.
// @upstream-comment 4
// /// The effective definitions and their lookup tables (the user's file types applied).
// @upstream-comment 5
// /// [`PluginLanguages::revision`] they were built from.
// @upstream-comment 6
// /// The user's file type associations (Settings › Editor › File Types) and
// @upstream-comment 7
// /// per-file overrides (Override File Type), resolved for one project.
// @upstream-comment 8
// /// Language id → patterns added to / removed from its definition.
// @upstream-comment 9
// /// Absolute path → language id.
// @upstream-comment 10
// /// From `files.fileTypes` / `files.fileTypeOverrides`; relative override paths resolve against `root`.
// @upstream-comment 11
// /// File-name patterns with wildcards, e.g. `Dockerfile.*`, `tsconfig.*.json`; the user's first.
// @upstream-comment 12
// /// Interpreter names of user hashbang patterns.
// @upstream-comment 13
// /// How a file name pattern is looked up.
// @upstream-comment 14
// /// `*.ext` (lower-cased).
// @upstream-comment 15
// // The user's patterns win over the definitions'.
// @upstream-comment 16
// // More specific (longer) patterns first: `tsconfig.*.json` before `*.json`-like ones.
// @upstream-comment 17
// /// Whether the `#!` line runs `interpreter` (`#!/usr/bin/env node`, `#!/bin/node -x` for `node`).
// @upstream-comment 18
// /// Loads the built-in definitions plus `*.toml` overrides from `user_dir`
// @upstream-comment 19
// /// (a user file with the same `id` replaces the built-in one).
// @upstream-comment 20
// /// Builds a registry from explicit configs; later entries override earlier ones by id.
// @upstream-comment 21
// /// Adds the languages of enabled plugins (once, before projects fork the
// @upstream-comment 22
// /// registry). They follow the store: installing, disabling or changing a
// @upstream-comment 23
// /// grant takes effect on the next lookup in every fork.
// @upstream-comment 24
// /// A registry with the same definitions and no user file types (one per project).
// @upstream-comment 25
// /// The current effective state, rebuilt when the plugin languages changed.
// @upstream-comment 26
// // A plugin adds languages; it can't take over a built-in or user
// @upstream-comment 27
// // definition's id, extensions or file names (File Types can).
// @upstream-comment 28
// /// A copy with the same definitions and file types (to compare detection before / after a change).
// @upstream-comment 29
// /// Applies the user's file types; returns whether they changed.
// @upstream-comment 30
// /// Built-in, user and plugin definitions.
// @upstream-comment 31
// /// The `framework-ui-modes` mode of a `language` file at `path`: the first
// @upstream-comment 32
// /// whose root marker is in a directory above it, up to `project_root` (any
// @upstream-comment 33
// /// directory without one: loose files). `None` keeps the language's own
// @upstream-comment 34
// /// `ui-mode`.
// @upstream-comment 35
// /// Creating or removing `path` can change a file's `framework_ui_mode` or its
// @upstream-comment 36
// /// language (`framework-files`): it is a framework's root marker.
// @upstream-comment 37
// /// Detects by Override File Type, exact file name, then file-name pattern
// @upstream-comment 38
// /// (`Dockerfile.*`), then extension (longest compound first, e.g. `d.ts`),
// @upstream-comment 39
// /// then hashbang / first line; falls back to plaintext. The user's patterns
// @upstream-comment 40
// /// win over the definitions'.
// @upstream-comment 41
// /// `path` has a listed extension and lies under a matching folder with a root marker.
// @upstream-comment 42
// /// `*` matches any (possibly empty) run of characters, `?` exactly one; everything else is literal.
// @upstream-comment 43
// // Position after the last `*` and the name position it is matched up to.
// @upstream-comment 44
// /// `name`s exported by `@codemirror/language-data` or built into `src/editor/core/cm/languages.ts`
// @upstream-comment 45
// /// (the UI resolves `ui-mode` against these).
// @upstream-comment 46
// // Definitions without the table, as most are, get none.
// @upstream-comment 47
// // After the TypeScript fallback (an available server before it would hide
// @upstream-comment 48
// // it); before the HTML server (hover, rename and symbols take the first).
// @upstream-comment 49
// // Reformat Code runs `biome format`: the server's formatting would race the language's own.
// @upstream-comment 50
// // The server reads `experimental.useFlatConfig` and fails every request without the object.
// @upstream-comment 51
// // Last: the language's own servers answer hover first.
// @upstream-comment 52
// // The server lints only the languages in `validate` (CSS alone by default).
// @upstream-comment 53
// // After the fallback: hover, rename and symbols stay with Intelephense.
// @upstream-comment 54
// // Phoxite answers the Laravel strings itself.
// @upstream-comment 55
// // DEVSENSE runs without Node or PHP of its own (the npm launcher needs Node) and
// @upstream-comment 56
// // answers the Laravel strings itself. https://docs.devsense.com/other/lsp/docs/
// @upstream-comment 57
// // Its `lsp` command takes no options and speaks over stdio; `--stdio` stops it at startup.
// @upstream-comment 58
// // After the fallbacks: hover, rename and symbols stay with the type checker.
// @upstream-comment 59
// // No `manage.py` above this `templates` folder.
// @upstream-comment 60
// // The HTML server only serves the HTML ones.
// @upstream-comment 61
// // No `[debugger]` of its own: `find_config` would take it for debugpy instead of Python's.
// @upstream-comment 62
// /// #4061: the project root is canonical; a template reached under another
// @upstream-comment 63
// /// spelling of it is still the project's.
// @upstream-comment 64
// // Only on a case-insensitive disk (macOS, Windows): `develop` for `Develop`.
// @upstream-comment 65
// // Still nothing for files that are elsewhere under every spelling.
// @upstream-comment 66
// // A stray `~/node_modules/@angular/core` above an unrelated project.
// @upstream-comment 67
// // Loose files (LightEdit) have no project to stop at.
// END UPSTREAM COMMENT AUDIT
