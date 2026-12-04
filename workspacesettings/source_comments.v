// Preserved comments from crates/ide-workspace/src/settings.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module workspacesettings

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// /// The UI languages the frontend ships (`LOCALES` in `src/platform/i18n.ts`).
// @upstream-comment 2
// /// Maps an OS language tag (`tr-TR`, `fr_CA.UTF-8`, `zh-Hant-HK`) to one of [`UI_LOCALES`], English otherwise.
// @upstream-comment 3
// /// Seeds `appearance.locale` from the OS language when the profile has no global settings yet.
// @upstream-comment 4
// /// Layered settings: defaults → `<app-config>/settings.toml` → `<project>/.openidea/settings.toml`.
// @upstream-comment 5
// /// Writes go through `toml_edit` so user comments survive.
// @upstream-comment 6
// ///
// @upstream-comment 7
// /// TOML keys use the camelCase names of the serde [`Settings`] struct, e.g.
// @upstream-comment 8
// /// `[editor]` / `fontSize = 14`. A layer that fails to parse or holds values of
// @upstream-comment 9
// /// the wrong type is logged and ignored as a whole.
// @upstream-comment 10
// /// Settings a project's own file can't hold: the IDE's MCP server, imported color schemes, and
// @upstream-comment 11
// /// what agents may do without asking (commands run without asking, the modes new tasks start in,
// @upstream-comment 12
// /// whether new tasks ask for approvals).
// @upstream-comment 13
// // OS notification centre: machine-local; projects must not enable/disable.
// @upstream-comment 14
// /// The [`USER_ONLY`] setting that writing `value` at `key` would set, as a dotted key.
// @upstream-comment 15
// /// Applies a project layer's limits before it merges onto `below`: [`USER_ONLY`] settings are
// @upstream-comment 16
// /// dropped, and its blocked agent commands add to the ones below instead of replacing them.
// @upstream-comment 17
// // The IDE-wide interpreter list, its view options and the project interpreters of
// @upstream-comment 18
// // other projects belong to the user's settings, not to one project.
// @upstream-comment 19
// /// Older settings stored the navigation bar choice as a boolean (`showNavigationBar`,
// @upstream-comment 20
// /// `true` = enabled). Remap it into the three-state `navigationBar` before
// @upstream-comment 21
// /// deserialization, so a plain `navigationBar` field is all specta has to export.
// @upstream-comment 22
// // Already migrated; leave invalid values alone so the layer is rejected as a whole.
// @upstream-comment 23
// // Not a boolean: leave it out and let the default apply, rather than silently
// @upstream-comment 24
// // turning the navigation bar back on.
// @upstream-comment 25
// /// Reads one layer; `None` when missing or invalid (logged).
// @upstream-comment 26
// /// The first appearance theme key of `file` naming a removed theme, if any. Plugin themes
// @upstream-comment 27
// /// (`plugin:<id>/<theme>`) carry their plugin's id, so a plain id can only be a built-in's.
// @upstream-comment 28
// /// Merges `layer` onto `merged` if the result still deserializes.
// @upstream-comment 29
// // Migrate the legacy boolean every layer carries it, before it can clobber
// @upstream-comment 30
// // the three-state key coming from a lower-priority layer.
// @upstream-comment 31
// // Each named MCP server in a higher layer replaces a server of the same name in a lower layer as a whole.
// @upstream-comment 32
// // TOML has no null: an unset optional field is left out.
// @upstream-comment 33
// /// Sets (or removes, for `None`) a dotted key in a TOML document. A new
// @upstream-comment 34
// /// `map_entry` object becomes a `[languageServers.ruff]` table rather than an
// @upstream-comment 35
// /// inline table under an explicit `[languageServers]` header.
// @upstream-comment 36
// // Implicit: no `[languageServers]` header above `[languageServers.ruff]`.
// @upstream-comment 37
// // Keep the key's decor (comments, spacing) when replacing a value.
// @upstream-comment 38
// /// The settings of the project at `root` under the same user settings.
// @upstream-comment 39
// /// The removed built-in theme id (`REMOVED_THEMES`) a settings file still names, if any.
// @upstream-comment 40
// /// `Settings` reports its stand-in, so this reads the files again: it is what a settings
// @upstream-comment 41
// /// file named, not what the theme rows show now.
// @upstream-comment 42
// /// Effective (merged) settings.
// @upstream-comment 43
// /// Reads part of the effective settings without copying all of them.
// @upstream-comment 44
// /// Settings defined in `scope`'s file alone (without merging the other layer).
// @upstream-comment 45
// /// Sets one dotted key, e.g. `editor.fontSize`, to a JSON value in `scope`.
// @upstream-comment 46
// /// `null` removes the key from that layer. Unknown keys and values of the
// @upstream-comment 47
// /// wrong type are rejected with `InvalidInput`; the file is left untouched.
// @upstream-comment 48
// /// Sets (`null`: removes) the `entry` of the map setting `map`, e.g. `editor.encodings.mappings`.
// @upstream-comment 49
// /// Unlike a dotted key of [`set`](Self::set), `entry` may hold dots: a file path.
// @upstream-comment 50
// // An entry of a map setting (`languageServers.rust-analyzer`): the merge below validates it.
// @upstream-comment 51
// // Validate the resulting stack before touching the disk.
// @upstream-comment 52
// /// The global settings file as JSON, as written (no defaults); empty when there is none.
// @upstream-comment 53
// /// Sets (`Some`) or removes (`None`) several global settings, by key segments, in one write
// @upstream-comment 54
// /// that keeps the file's comments; rejected as a whole if the result does not deserialize.
// @upstream-comment 55
// /// `write: false` only checks that.
// @upstream-comment 56
// /// Re-reads all layers from disk.
// @upstream-comment 57
// /// File › Manage IDE Settings › Export Settings…: the global layer plus
// @upstream-comment 58
// /// frontend-held IDE state (`storage`: keymaps' companions such as live
// @upstream-comment 59
// /// templates, macros) as one JSON file.
// @upstream-comment 60
// /// Import Settings…: replaces the global layer with the bundle's (validated
// @upstream-comment 61
// /// first) and returns the new effective settings and the bundle's `storage`.
// @upstream-comment 62
// /// A JetBrains IDE's settings folder or exported archive: every
// @upstream-comment 63
// /// entry name, and the text of the entries OpenIDEA maps (the frontend does the mapping).
// @upstream-comment 64
// /// Entry name → text, for the files OpenIDEA reads: `colors/*.icls`, `keymaps/*.xml`,
// @upstream-comment 65
// /// `codestyles/*.xml`, `templates/*.xml`, `inspection/*.xml`, some of `options/`, and the plugin lists
// @upstream-comment 66
// /// `installed.txt` and `disabled_plugins.txt` (plugin ids, one per line).
// @upstream-comment 67
// // The active keymap is stored per operating system.
// @upstream-comment 68
// /// Folders whose files are all read: (folder, extension).
// @upstream-comment 69
// /// The settings of a JetBrains IDE: an exported `settings.zip`, or the IDE's own settings folder
// @upstream-comment 70
// /// (`options/`, `colors/`, … as an installed IDE keeps them).
// @upstream-comment 71
// /// Plugin ids, one per line: installed from the marketplace (an export writes it), and disabled.
// @upstream-comment 72
// /// Plugin folders scanned for ids in a settings folder.
// @upstream-comment 73
// /// Folders of the settings folder whose files are listed (their names say what the user customised).
// @upstream-comment 74
// // An exported archive lists the plugins in `installed.txt`; here they sit in a folder.
// @upstream-comment 75
// /// Where the IDE of settings folder `config` keeps its plugins: its `plugins/`, except under the XDG
// @upstream-comment 76
// /// layout (Linux), where `$XDG_CONFIG_HOME/<vendor>/<IDE>` keeps them in `$XDG_DATA_HOME/<vendor>/<IDE>`.
// @upstream-comment 77
// /// Ids of the plugins in a plugins folder: each is a jar there, or a folder whose `lib/*.jar`
// @upstream-comment 78
// /// holds `META-INF/plugin.xml`. Links are not followed.
// @upstream-comment 79
// /// `<id>` of the jar's `META-INF/plugin.xml` (`<name>` when it has none, as IDEA does).
// @upstream-comment 80
// /// The global `settings.toml`, verbatim (comments included).
// @upstream-comment 81
// // Nothing to report without a removed id.
// @upstream-comment 82
// // The theme the notice is about, and the light one for good measure.
// @upstream-comment 83
// // A project layer naming it wins over the global one.
// @upstream-comment 84
// // A project's own settings.toml cannot change the IDE-wide list or its view options.
// @upstream-comment 85
// // Invalid project layer: ignored, global still applies.
// @upstream-comment 86
// // Broken TOML in the global layer: defaults.
// @upstream-comment 87
// // Setting it again changes nothing; another entry joins the table; `null` removes one.
// @upstream-comment 88
// // An unset optional field (null) inside an object is left out.
// @upstream-comment 89
// // Map-valued setting whose keys contain dots, replaced as a whole.
// @upstream-comment 90
// // One entry of a map setting, set and removed on its own.
// @upstream-comment 91
// // New parent tables stay implicit: no empty `[languageServers]` header.
// @upstream-comment 92
// // A whole new entry: a table of its own, still under an implicit parent.
// @upstream-comment 93
// // Project layer is created on demand and wins.
// @upstream-comment 94
// // `SettingsStore::set` validates a key path against this JSON: a new field that
// @upstream-comment 95
// // serializes away when unset (`skip_serializing_if`) cannot be written.
// @upstream-comment 96
// // A layer without the key: the unset state.
// @upstream-comment 97
// // `null` removes the key from the layer: back to following the interface.
// @upstream-comment 98
// // A layer already lacking the table keeps its other keys when the key is set.
// @upstream-comment 99
// // Wrong types are still rejected.
// @upstream-comment 100
// // A plugin folder whose lib/ is a link.
// @upstream-comment 101
// // Elsewhere (an unpacked export, macOS, Windows) the plugins sit in the folder.
// @upstream-comment 102
// // `true` → `statusBar`, where the bar lived before the three-state choice.
// @upstream-comment 103
// // `false` → `hidden`.
// @upstream-comment 104
// // An explicit three-state value wins over the migrated legacy key.
// @upstream-comment 105
// // A non-boolean legacy value is dropped and the default (status bar) is used.
// @upstream-comment 106
// // An empty project list doesn't clear the user's, nor the built-in one.
// @upstream-comment 107
// // Project scope cannot force auto-resume or disable close warnings.
// @upstream-comment 108
// // Global user scope updates USER_ONLY settings; project layer still overrides networkRetryWindow until cleared.
// END UPSTREAM COMMENT AUDIT
