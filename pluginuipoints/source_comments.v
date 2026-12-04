// Preserved comments from crates/ide-host/src/plugins/ui_points.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module pluginuipoints

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Declarative UI contributions: menus, key
// @upstream-comment 2
// //! bindings, status bar items and settings (L0, shown before any code runs),
// @upstream-comment 3
// //! and the views and custom editors whose content plugin code renders (L2).
// @upstream-comment 4
// //! Everything is validated here; the client only projects the JSON.
// @upstream-comment 5
// //!
// @upstream-comment 6
// //! ```toml
// @upstream-comment 7
// //! [[contributes.menus]]
// @upstream-comment 8
// //! menu = "editor.context"          # projectView.context, editorTab.context, tools, viewItem.context, commit.message,
// @upstream-comment 9
// //!                                  # services.context / services.toolbar (API 1.18: the Services tree's own nodes)
// @upstream-comment 10
// //! command = "check"
// @upstream-comment 11
// //! when = "editorLang == java"
// @upstream-comment 12
// //! # view = "<view id>"             # required for (only allowed on) viewItem.context
// @upstream-comment 13
// //!
// @upstream-comment 14
// //! [[contributes.keymaps]]
// @upstream-comment 15
// //! command = "check"
// @upstream-comment 16
// //! key = "Ctrl+Alt+C"               # `mac` for a different binding on macOS (`Meta+Alt+C`)
// @upstream-comment 17
// //! # key = "Escape" + when = "…"     # API 1.10: Escape in an editor that the IDE had no use for
// @upstream-comment 18
// //!
// @upstream-comment 19
// //! [[contributes.statusBar]]
// @upstream-comment 20
// //! id = "branch"
// @upstream-comment 21
// //! text = "…"                       # code replaces it with `set-status-item("branch", …)`
// @upstream-comment 22
// //! command = "show"
// @upstream-comment 23
// //!
// @upstream-comment 24
// //! [contributes.settings]
// @upstream-comment 25
// //! schema = "settings.schema.json"  # {"properties": {"key": {"type": "boolean", "default": true, …}}}
// @upstream-comment 26
// //!
// @upstream-comment 27
// //! [[contributes.views]]
// @upstream-comment 28
// //! id = "jobs"
// @upstream-comment 29
// //! title = "Jobs"
// @upstream-comment 30
// //! icon = "server"
// @upstream-comment 31
// //! location = "right"               # left, right, bottom, services (nodes of the Services tool window)
// @upstream-comment 32
// //!
// @upstream-comment 33
// //! [[contributes.customEditors]]
// @upstream-comment 34
// //! id = "table"
// @upstream-comment 35
// //! title = "Table"
// @upstream-comment 36
// //! patterns = ["*.csv", "*.tsv"]
// @upstream-comment 37
// //! priority = "default"             # or "option": only through Open With
// @upstream-comment 38
// //! layout = "tab"                   # or "split" / "preview": beside the text editor
// @upstream-comment 39
// //! web = "web/index.html"           # a web page from the package instead of rendered content
// @upstream-comment 40
// //! frames = ["https://example.com"] # API 1.16: origins the page may embed; each needs `net:<host>`
// @upstream-comment 41
// //!
// @upstream-comment 42
// //! [[contributes.editorPanels]]
// @upstream-comment 43
// //! id = "minimap"
// @upstream-comment 44
// //! web = "web/index.html"           # beside each editor group's text editor; needs `editor.read`
// @upstream-comment 45
// //! width = 110                      # pixels, 40–400
// @upstream-comment 46
// //! when = "plugin.<id>.enabled"     # optional
// @upstream-comment 47
// //!
// @upstream-comment 48
// //! [[contributes.overlays]]
// @upstream-comment 49
// //! id = "stage"
// @upstream-comment 50
// //! web = "web/stage.html"           # floats over the workbench, never takes the focus (API 1.18)
// @upstream-comment 51
// //! width = 320                      # pixels, 40–800; the page can resize it within those bounds
// @upstream-comment 52
// //! height = 240
// @upstream-comment 53
// //! anchor = "bottom-right"          # top-left … bottom-right (nine); the page can move it
// @upstream-comment 54
// //! when = "plugin.<id>.showing"     # optional
// @upstream-comment 55
// //! interactive = true               # optional; false lets every click through to the IDE
// @upstream-comment 56
// //!
// @upstream-comment 57
// //! [[contributes.dialogs]]
// @upstream-comment 58
// //! id = "preview"
// @upstream-comment 59
// //! title = "SQL Preview"            # the dialog's title bar
// @upstream-comment 60
// //! web = "web/preview.html"         # modal, resizable; opened by `views.reveal("preview")` (API 1.18)
// @upstream-comment 61
// //! width = 900                      # pixels, 320–1600
// @upstream-comment 62
// //! height = 600                     # pixels, 200–1200
// @upstream-comment 63
// //!
// @upstream-comment 64
// //! [[contributes.fileIcons]]
// @upstream-comment 65
// //! id = "drawing"
// @upstream-comment 66
// //! patterns = ["*.excalidraw"]
// @upstream-comment 67
// //! icon = "icons/drawing.svg"
// @upstream-comment 68
// //! iconDark = "icons/drawing_dark.svg"
// @upstream-comment 69
// //!
// @upstream-comment 70
// //! [[contributes.commitChecks]]
// @upstream-comment 71
// //! id = "conventional"
// @upstream-comment 72
// //! title = "Conventional Commits"   # Commit Options › Before Commit; `commit-checker.check` runs it
// @upstream-comment 73
// //!
// @upstream-comment 74
// //! [[contributes.serverCommands]]
// @upstream-comment 75
// //! server = "phoxite"               # the language server whose results carry the command
// @upstream-comment 76
// //! command = "laravel.modelView"    # a command the server leaves to the client
// @upstream-comment 77
// //! run = "model-view"               # this plugin's command; needs `lsp:phoxite`
// @upstream-comment 78
// //!
// @upstream-comment 79
// //! [[contributes.fileTemplates]]
// @upstream-comment 80
// //! id = "drawing"
// @upstream-comment 81
// //! name = "Excalidraw Drawing"
// @upstream-comment 82
// //! extension = "excalidraw"
// @upstream-comment 83
// //! path = "templates/drawing.excalidraw"
// @upstream-comment 84
// //! ```
// @upstream-comment 85
// /// A view whose tree shows in the Services tool window; the plugin's
// @upstream-comment 86
// /// `detail-provider` renders the selected node's pane.
// @upstream-comment 87
// /// The points whose declarations can name a `web` page (served, messaged, sent view events).
// @upstream-comment 88
// /// The toolbar above the commit message (Commit tool window and dialog).
// @upstream-comment 89
// /// The Services tool window's context menu and toolbar for the IDE's own nodes (run
// @upstream-comment 90
// /// configurations, Docker containers…): the command gets the selected services.
// @upstream-comment 91
// /// Command ids the package declares.
// @upstream-comment 92
// /// Groups the plugin's entries of one context menu that name the same
// @upstream-comment 93
// /// submenu under it.
// @upstream-comment 94
// /// Only with an `Escape` binding (API 1.10): when the command clears something.
// @upstream-comment 95
// /// The one plain key a plugin may bind (API 1.10): in a focused editor, after the IDE's own uses of
// @upstream-comment 96
// /// Escape (popups, completion, rename, selection, extra carets, Vim) found nothing to do, like a
// @upstream-comment 97
// /// handler at the end of IDEA's EditorEscape chain.
// @upstream-comment 98
// /// `Ctrl+Alt+C`, `Meta+K Meta+C` (a chord): at least one modifier per
// @upstream-comment 99
// /// stroke but for function keys, so plugins can't take plain typing.
// @upstream-comment 100
// // Preserve schema field order locally, without changing serde_json maps throughout the host.
// @upstream-comment 101
// /// A sample shown in a setting's own style (the Colour Scheme colours), e.g. the
// @upstream-comment 102
// /// message an Inspection Lens severity produces.
// @upstream-comment 103
// /// `error`, `warning`, `weak`, `typo`, `info` or `muted`: which sample style to draw.
// @upstream-comment 104
// /// One setting of a plugin.
// @upstream-comment 105
// /// A scalar, top-level `array`, or `object` table row.
// @upstream-comment 106
// /// Whether `v` is a valid value of this setting.
// @upstream-comment 107
// /// The validated settings of a `[contributes.settings]` schema file.
// @upstream-comment 108
// /// Place the tool window in the secondary split of its dock (`left` → Left Bottom,
// @upstream-comment 109
// /// `right` → Right Bottom, `bottom` → Bottom Right).
// @upstream-comment 110
// /// Show the selected tree/list item's detail-provider tabs beside it.
// @upstream-comment 111
// /// `default` or `none` (tool-window web views that render their own header row).
// @upstream-comment 112
// /// A web page of the package (`web/index.html`) instead of content the code renders.
// @upstream-comment 113
// /// Origins the web page may embed in `<iframe>`s (API 1.16).
// @upstream-comment 114
// /// Most origins one web page may declare in `frames`.
// @upstream-comment 115
// /// Checks a web page's `frames` and returns them as origins (`https://host[:port]`).
// @upstream-comment 116
// /// Each is HTTPS, or HTTP to a loopback host, and must be covered by a `net:` or
// @upstream-comment 117
// /// `net.http:` capability of the manifest, so the install page lists it; the page
// @upstream-comment 118
// /// gets only the ones the user granted.
// @upstream-comment 119
// /// `https://host[:port]` (or `http://` to a loopback host) with nothing after it.
// @upstream-comment 120
// /// The files of a `web` entry, or a check that the code renders the view.
// @upstream-comment 121
// /// `tab`: the file opens in this editor's own tab. `split` / `preview`:
// @upstream-comment 122
// /// the file opens in the text editor with this editor beside it (Editor /
// @upstream-comment 123
// /// Editor and Preview / Preview); the value is the layout files start in.
// @upstream-comment 124
// /// Origins the web page may embed (API 1.16).
// @upstream-comment 125
// /// File name globs (`*.csv`, `{a,b}.json`): no directories.
// @upstream-comment 126
// /// Origins the page may embed (API 1.16).
// @upstream-comment 127
// /// `[[contributes.editorPanels]]` (API 1.9): a web page at the right edge of every
// @upstream-comment 128
// /// editor group, beside its text editor. It sees each file the group shows, so it
// @upstream-comment 129
// /// needs `editor.read`.
// @upstream-comment 130
// /// Where an overlay can sit in the window (the page may move it to another).
// @upstream-comment 131
// /// `[[contributes.overlays]]` (API 1.18): a web page floating over the workbench at
// @upstream-comment 132
// /// one of nine anchors, shown while `when` holds. It never takes the keyboard focus,
// @upstream-comment 133
// /// sits under dialogs and popups, and sees nothing of the IDE, so it needs no
// @upstream-comment 134
// /// capability.
// @upstream-comment 135
// /// `[[contributes.dialogs]]` (API 1.18): a package web page in a modal, resizable IDE
// @upstream-comment 136
// /// dialog with a title bar, opened by the plugin's code with `views.reveal(id)` in the
// @upstream-comment 137
// /// invoking window. Like a web view it sees nothing of the IDE beyond its messages, so
// @upstream-comment 138
// /// it needs no capability.
// @upstream-comment 139
// // `views.reveal(id)` opens it, so it can't share an id with a tool window.
// @upstream-comment 140
// /// Asset id of a file icon's SVG (`dark`: its dark-theme variant).
// @upstream-comment 141
// /// `[[contributes.fileIcons]]`: an icon for the files matching `patterns` (or
// @upstream-comment 142
// /// assigned dynamically through `decorations.set-file-icon` when `patterns` is
// @upstream-comment 143
// /// omitted in API 1.8), whatever icon theme is in use (the user's own file type
// @upstream-comment 144
// /// icons still win).
// @upstream-comment 145
// /// Key prefixes of document-indexer markers drawn with this icon.
// @upstream-comment 146
// /// Shown above the targets of those markers.
// @upstream-comment 147
// // A changed SVG must reproject even when its declared path stays the same.
// @upstream-comment 148
// /// Without the dot.
// @upstream-comment 149
// /// The new file's content (`$NAME$`, `$END$` and the other template variables work).
// @upstream-comment 150
// /// `[[contributes.fileTemplates]]`: an entry of the New menu.
// @upstream-comment 151
// /// `[[contributes.commitChecks]]`: a before-commit check run by the plugin's
// @upstream-comment 152
// /// `commit-checker` export, listed in Commit Options.
// @upstream-comment 153
// /// The first word of the Run Anything lines the plugin answers (`task`).
// @upstream-comment 154
// /// The heading of its entries (default: the plugin's name).
// @upstream-comment 155
// /// Whether `prefix` can start a Run Anything line: a lowercase word of letters, digits,
// @upstream-comment 156
// /// `.`, `_` or `-` that commands begin with (`task`, `just`, `make`).
// @upstream-comment 157
// /// `[[contributes.runAnything]]` (API 1.18): Run Anything lines starting with `prefix`
// @upstream-comment 158
// /// are suggested and run by the plugin's `run-anything-provider` export.
// @upstream-comment 159
// /// A command a language server's code lens, code action or inlay hint carries and
// @upstream-comment 160
// /// leaves to the client, and the plugin command that runs it.
// @upstream-comment 161
// /// The server's name in its language definition.
// @upstream-comment 162
// /// The plugin's command (`[[contributes.commands]]`); it gets the arguments as JSON.
// @upstream-comment 163
// /// `[[contributes.serverCommands]]` (API 1.9): routes a command no server executes
// @upstream-comment 164
// /// itself to the plugin's own command.
// @upstream-comment 165
// /// `locales/<tag>.json`: English source text → translation, for the plugin's own strings.
// @upstream-comment 166
// // Other bindings are unchanged.
// @upstream-comment 167
// // Pages need API 1.3: without the fixture's 1.19 `[capabilities]`, that is the gate.
// @upstream-comment 168
// // A Windows checkout may have CRLF line ends; the edits below match on `\n`.
// @upstream-comment 169
// // Declared as optional, the capability is still shown at install.
// @upstream-comment 170
// // `net:ask` is not a listed host: the install page would not show the origin.
// @upstream-comment 171
// // A Windows checkout may have CRLF line ends; the edits below match on `\n`.
// END UPSTREAM COMMENT AUDIT
