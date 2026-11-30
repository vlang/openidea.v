// Preserved comments from src-tauri/src/windows.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module windowmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Project windows: one project per window, labelled `main` or `project-<n>`.
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! A new window is built from the `main` window config (overlay title bar,
// @upstream-comment 4
// //! traffic lights, min size, background colour). What it should open is kept
// @upstream-comment 5
// //! here as a pending [`Launch`] that its frontend takes on startup
// @upstream-comment 6
// //! (`window_take_launch`), and re-taken whenever [`LAUNCH_EVENT`] fires (a
// @upstream-comment 7
// //! second app instance asking an already-loaded window to open a path).
// @upstream-comment 8
// //!
// @upstream-comment 9
// //! Auxiliary windows ([`AuxKind`]: Settings, Compare with Local, Diff, Sync with Deployed, New Project, Get from VCS, Remote Development) belong to a project window and share its project (see
// @upstream-comment 10
// //! [`AppState::project`]). Their labels name the kind and the parent
// @upstream-comment 11
// //! (`settings-main`, `comparison-project-2-3`, `diff-main-0`); their [`Launch`] says what to show.
// @upstream-comment 12
// /// Tells a window that a pending launch is waiting for it.
// @upstream-comment 13
// /// What a freshly opened window should do once its frontend is up.
// @upstream-comment 14
// /// Project folder to open.
// @upstream-comment 15
// /// Files to open in the editor: in `project` once it is open, else in this
// @upstream-comment 16
// /// window's project or (without one) in LightEdit.
// @upstream-comment 17
// /// Remote project to open (Remote Development).
// @upstream-comment 18
// /// Settings windows: the page to show.
// @upstream-comment 19
// /// Settings windows: edit the global layer only ("Settings for New Projects").
// @upstream-comment 20
// /// Where to place the caret in some of `files` (`openidea --line 12 --column 5 <file>`).
// @upstream-comment 21
// /// Comparison windows: the revisions to compare (boxed: most launches have none).
// @upstream-comment 22
// /// Diff windows: the diff to show (boxed: most launches have none).
// @upstream-comment 23
// /// `openidea diff a.txt b.txt`: the two files to open in the diff viewer (boxed: most launches have none).
// @upstream-comment 24
// /// Files requested after the pending diff take focus after it opens.
// @upstream-comment 25
// /// Deployment windows: the server and local selection to compare.
// @upstream-comment 26
// /// Editor windows: the file to show (Open in New Window → lightweight aux editor).
// @upstream-comment 27
// /// Get from VCS windows: the repository URL to fill in.
// @upstream-comment 28
// /// What a lightweight editor window shows: a file, with optional caret / selection (0-based), or
// @upstream-comment 29
// /// the tab of another editor kind.
// @upstream-comment 30
// /// The tab's editor input, as JSON.
// @upstream-comment 31
// /// Local files to compare with a deployment server (Sync with Deployed).
// @upstream-comment 32
// /// Deployment server id.
// @upstream-comment 33
// /// A Git revision and how the comparison window names it.
// @upstream-comment 34
// /// Limits a comparison to some paths (Compare with Branch on a selection).
// @upstream-comment 35
// /// Files that differ between `from` and `to` (the working tree when `None`).
// @upstream-comment 36
// /// One side of a diff window's comparison (the UI's `DiffSide`, `diffInput.ts`).
// @upstream-comment 37
// /// File content at a Git revision (`HEAD`, `:0` = index, a commit id).
// @upstream-comment 38
// /// The working file (unsaved editor buffer included).
// @upstream-comment 39
// /// Another file (Compare With…, Compare Files).
// @upstream-comment 40
// /// Literal text, such as clipboard contents or an editor selection.
// @upstream-comment 41
// /// A Local History revision.
// @upstream-comment 42
// /// The diff a diff window shows (IDEA's "Show Diff in New Window"), from the UI's `DiffData`.
// @upstream-comment 43
// /// Absolute path of the file (the right side's path).
// @upstream-comment 44
// /// 0-based line to reveal.
// @upstream-comment 45
// /// The two files of a command-line diff (`openidea diff a.txt b.txt`), both sides editable.
// @upstream-comment 46
// /// A caret position for a file opened from the command line: 0-based line and column.
// @upstream-comment 47
// /// A project folder on an SSH host, in a WSL distribution or in a dev container.
// @upstream-comment 48
// /// The remote launch for a folder of the `\\wsl.localhost\<distro>` share, if it is one.
// @upstream-comment 49
// /// A saved project path that is a remote location: `ssh://`, `wsl://`, `devcontainer://`,
// @upstream-comment 50
// /// or a `\\wsl.localhost` share remembered before those locations existed.
// @upstream-comment 51
// /// What reopening `path` should launch. A remote location is recognised before any stat,
// @upstream-comment 52
// /// so a WSL share that is down still comes back as a remote project.
// @upstream-comment 53
// /// The same project, including a WSL share and the `wsl://` location of that folder.
// @upstream-comment 54
// /// The project `label` has open: a remote location (`wsl://` and the rest), else its local root.
// @upstream-comment 55
// /// Reopens a project saved at quit. Remote locations become a remote launch; a missing
// @upstream-comment 56
// /// local folder is skipped. An already connected window is focused instead of duplicated.
// @upstream-comment 57
// /// Serialises writes of the saved session. Holds the previous run's session once read: it is
// @upstream-comment 58
// /// read before this run first overwrites the file, so restoring still sees it.
// @upstream-comment 59
// /// A taken launch still owns its window until the frontend finishes opening it.
// @upstream-comment 60
// /// Most recently focused window label (menu events go there).
// @upstream-comment 61
// /// Set by Quit while windows close in parallel.
// @upstream-comment 62
// /// The last closed project opted out of Welcome; macOS keeps its app in the Dock.
// @upstream-comment 63
// /// Coordinates parallel window/tab-group closes so clean tabs hide together in one frame
// @upstream-comment 64
// /// and interactive prompts still run one at a time.
// @upstream-comment 65
// /// Project tabs closing in parallel (Close Other Tabs and friends).
// @upstream-comment 66
// /// Relaunch once the quit completes (after installing an update).
// @upstream-comment 67
// /// Numbers windows of kinds that can open several times per project window.
// @upstream-comment 68
// /// Logical sizes remembered per [`AuxKind`] on macOS (`auxiliary-windows.json`), avoiding
// @upstream-comment 69
// /// `tauri-plugin-window-state`'s physical-pixel scale-factor drift across mixed-DPI displays.
// @upstream-comment 70
// /// How long an auxiliary window waits for the main thread to fit it over its parent.
// @upstream-comment 71
// /// Windows asked to close whose guards have not finished. AppKit closes a whole tab group at
// @upstream-comment 72
// /// once, so its members ask together; Quit and Close Other Tabs also close members in parallel.
// @upstream-comment 73
// /// Members that passed their close guard and are waiting at the batch barrier before destroying.
// @upstream-comment 74
// /// Members whose batch was cancelled while they waited; they stay open.
// @upstream-comment 75
// /// Windows already hidden as part of their closing cohort so hiding only runs once per batch.
// @upstream-comment 76
// /// Window currently showing an interactive close dialog (at most one across a batch).
// @upstream-comment 77
// /// Marks `label` ready to destroy. Returns `false` if its batch was already cancelled.
// @upstream-comment 78
// /// Marks `labels` as hidden once and returns those newly claimed for hiding.
// @upstream-comment 79
// /// Marks `labels` as aborted so peers waiting at the close barrier or prompt turn stay open.
// @upstream-comment 80
// /// Aborts every in-flight close except `initiator` (used when cancelling Quit).
// @upstream-comment 81
// /// Tries to acquire the interactive prompt turn. `Err(())` means this close was aborted.
// @upstream-comment 82
// /// Whether the window `label` is created to open a project (local or remote).
// @upstream-comment 83
// // Lightweight windows need their launch again when their webview reloads.
// @upstream-comment 84
// /// Adds `files` to `label`'s pending launch, so files sent before its frontend took the last batch aren't lost.
// @upstream-comment 85
// /// A window that belongs to a project window (its parent) and shares its project.
// @upstream-comment 86
// /// Label prefix, and the key of the one remembered geometry shared by every window of the kind.
// @upstream-comment 87
// /// Several per project window (`<kind>-<parent>-<n>`), else one (`<kind>-<parent>`).
// @upstream-comment 88
// /// Shows the project's documents: gets its parent's events and edits made in sibling windows,
// @upstream-comment 89
// /// and asks about its own unsaved changes before the parent closes it.
// @upstream-comment 90
// /// Has no actions of its own: menu items run in its project window, which owns the menu.
// @upstream-comment 91
// /// Needs its parent to have a project open.
// @upstream-comment 92
// /// A dialog in its own window (Settings, New Project, Get from VCS, Remote Development):
// @upstream-comment 93
// /// works without the parent's project or documents, and leaves the menu to the parent.
// @upstream-comment 94
// /// The kind and parent of an auxiliary window (`comparison-project-2-3` → `Comparison`, `project-2`).
// @upstream-comment 95
// /// Where a menu item chosen while window `label` is focused runs.
// @upstream-comment 96
// /// The window's own frontend.
// @upstream-comment 97
// /// The project window `label`; `raise` brings it to the front so what the action shows is seen.
// @upstream-comment 98
// /// The window itself is the tab: Close Tab closes it.
// @upstream-comment 99
// /// Actions an auxiliary window always leaves to its project window.
// @upstream-comment 100
// /// Where menu item `action` runs while window `label` is focused. As in IDEA, the menu stays usable
// @upstream-comment 101
// /// with Settings open: it runs in the project window, whose enablement (no focused editor) the menu shows.
// @upstream-comment 102
// /// The project window an auxiliary window belongs to (`settings-main` → `main`).
// @upstream-comment 103
// /// Held from choosing a project window's label until the window exists.
// @upstream-comment 104
// /// Windows being built to join a window group, which takes their frame from the group.
// @upstream-comment 105
// /// Whether the window-state plugin restores and tracks `label`'s geometry. A window joining a
// @upstream-comment 106
// /// group takes the group's frame instead; auxiliary windows store logical sizes in
// @upstream-comment 107
// /// `auxiliary-windows.json` and place themselves over their parent, avoiding physical-pixel
// @upstream-comment 108
// /// scale drift and async restore races across mixed-DPI displays.
// @upstream-comment 109
// /// The window state key: one geometry per auxiliary kind, else the label itself.
// @upstream-comment 110
// /// `parent`'s auxiliary windows that show its project's documents.
// @upstream-comment 111
// /// Closes `parent`'s auxiliary windows: they show (and would apply to) the project it is leaving.
// @upstream-comment 112
// /// Windows with documents are destroyed: the parent's leave guard has already settled their
// @upstream-comment 113
// /// unsaved changes (`closeAuxiliaryWindows` in the UI).
// @upstream-comment 114
// /// Project windows, excluding auxiliary windows, for counting and cycling.
// @upstream-comment 115
// /// Sort key: `main` first, then `project-<n>` by n, then anything else.
// @upstream-comment 116
// /// Lowest free `project-<n>` label.
// @upstream-comment 117
// /// The window after (or before) `current` in label order, wrapping around.
// @upstream-comment 118
// /// The first path, for ordinary opening and the Windows recent-project shortcut.
// @upstream-comment 119
// /// A positional folder plus `--file` opens that file in its project. Without a folder,
// @upstream-comment 120
// /// ordinary files retain LightEdit behavior; an existing project window can claim them.
// @upstream-comment 121
// /// CLI failures also need to be visible before the webview has subscribed to notifications.
// @upstream-comment 122
// /// Closes every project window in parallel without flipping focus across clean tabs.
// @upstream-comment 123
// /// Windows that need user confirmation acquire the prompt turn one at a time via `begin_prompt`.
// @upstream-comment 124
// /// Exits once every project window has finished closing during Quit.
// @upstream-comment 125
// // Close any window that appeared after Quit began and was not yet asked to close.
// @upstream-comment 126
// /// The window whose open project is `root` (already canonical).
// @upstream-comment 127
// /// Hands `files` to the already loaded `window` (its frontend takes them on [`LAUNCH_EVENT`]) and focuses it.
// @upstream-comment 128
// /// The focused window, else the last focused, else any.
// @upstream-comment 129
// /// The theme's `--bg-frame` (tokens.css), mirroring `resolveThemeId` in theme.ts.
// @upstream-comment 130
// /// A `#rgb` / `#rrggbb` / `#rrggbbaa` colour sent by the UI (Tauri's own parser).
// @upstream-comment 131
// /// Builds a project window painted in the saved theme's frame colour, so it
// @upstream-comment 132
// /// doesn't flash the light default before its page (and splash) loads.
// @upstream-comment 133
// // A plugin theme replaces the built-in one in either OS mode; the UI records its resolved frame.
// @upstream-comment 134
// // Windows opens a project window at the configured size (window-state restores only the
// @upstream-comment 135
// // maximized flag there), which Restore Down returns to.
// @upstream-comment 136
// // "Sync with OS" needs the OS mode, known once the window exists.
// @upstream-comment 137
// /// Wayland: tao already makes frameless windows client-side decorated (an empty GTK title bar, so
// @upstream-comment 138
// /// the compositor adds no frame), but undecorated GTK windows get no shadow or resize margin.
// @upstream-comment 139
// /// Decorating keeps that empty title bar, so GTK adds the theme's shadow and resize edges and
// @upstream-comment 140
// /// nothing else. X11 has no such title bar: decorating there would bring back the WM frame.
// @upstream-comment 141
// /// Sets the saved IDE zoom before the page loads; applied later by the frontend,
// @upstream-comment 142
// /// it would visibly scale up the splash.
// @upstream-comment 143
// /// Aligns the native window buttons before the page reports its title bar height,
// @upstream-comment 144
// /// so they don't visibly move once it loads.
// @upstream-comment 145
// /// The title bar height (AppKit points) the page will draw. Only a project window hides its
// @upstream-comment 146
// /// toolbar for View › Appearance › Toolbar, and it is known to be one when it opens a project.
// @upstream-comment 147
// // `--h-titlebar` and `--h-compact-header` in tokens.css.
// @upstream-comment 148
// /// The first window (`create: false` in tauri.conf.json so it can take the theme's colour).
// @upstream-comment 149
// /// Creates a new project window; `project` is opened by its frontend on load.
// @upstream-comment 150
// /// [`create_window`] that also opens `files` (without `project`: in LightEdit).
// @upstream-comment 151
// /// Restoring a saved group preserves its membership and selected tab.
// @upstream-comment 152
// // The label is free only until the window exists, so concurrent opens take turns.
// @upstream-comment 153
// // Cascade from the window the user is looking at; window-state overrides
// @upstream-comment 154
// // this with the remembered geometry when it has one for the label.
// @upstream-comment 155
// // Selecting it in the group shows it; shown before, a window opened over a fullscreen
// @upstream-comment 156
// // group lands on the desktop and takes the screen there.
// @upstream-comment 157
// // Plugins hear of the window from the main thread's queue; forget it after them.
// @upstream-comment 158
// /// `create_window` off the event-loop thread (building a window from a
// @upstream-comment 159
// /// main-thread callback can deadlock on Windows).
// @upstream-comment 160
// /// How `open_project_window` satisfied the request.
// @upstream-comment 161
// /// Already open in `label`; that window was focused.
// @upstream-comment 162
// /// A new window `label` was created and opens the project itself.
// @upstream-comment 163
// /// The caller should open the project in its own window.
// @upstream-comment 164
// /// Opens folder `path` as a project and then `files` in its editor; see [`OpenOutcome`]
// @upstream-comment 165
// /// (`Current`: the caller opens both itself).
// @upstream-comment 166
// // Before touching the share: a stat on `\\wsl.localhost` is what makes it slow.
// @upstream-comment 167
// /// Opens `file` in a forced new window: `project` (None: LightEdit) plus the
// @upstream-comment 168
// /// single file, always creating a window even when the project is already open
// @upstream-comment 169
// /// in another one (unlike [`open_project_window`], which focuses it). Used to
// @upstream-comment 170
// /// detach an editor tab out of its window.
// @upstream-comment 171
// /// Loose local `files` asked for by window `caller` (File | Open File, a drop on the Welcome
// @upstream-comment 172
// /// screen), routed by [`plan_open`]; returns the files `caller` opens itself.
// @upstream-comment 173
// /// [`open_project_window`] for folder `path` of `target` (Remote Development).
// @upstream-comment 174
// /// What a window holds, for routing paths opened from outside (command line, Finder).
// @upstream-comment 175
// /// Nothing yet (Welcome screen): free to take a launch.
// @upstream-comment 176
// /// A project inside a WSL distribution (`path` is the Linux path).
// @upstream-comment 177
// /// An SSH or dev container remote project.
// @upstream-comment 178
// /// What window `label` holds: its open project, else what its pending launch is about to open.
// @upstream-comment 179
// /// One step of opening paths from outside; see [`plan_open`].
// @upstream-comment 180
// /// The window already has the folder open.
// @upstream-comment 181
// /// Files open in this window: in its project, or join its LightEdit session.
// @upstream-comment 182
// /// A free window opens this (boxed: the enum stays small).
// @upstream-comment 183
// /// A new window opens the project folder or (without one) the files in LightEdit.
// @upstream-comment 184
// /// A new window connects to a WSL distribution.
// @upstream-comment 185
// /// Where a file inside a project goes: a window with it open, or the step opening it.
// @upstream-comment 186
// /// Routes canonical `paths` (with whether each is a folder) over `windows` (the preferred
// @upstream-comment 187
// /// one first). A folder focuses the window that has it open, else takes a free window,
// @upstream-comment 188
// /// else a new one. A file inside a local project being opened (the deepest root if nested)
// @upstream-comment 189
// /// opens in that project's window; the others join the preferred window when it holds a local
// @upstream-comment 190
// /// project or LightEdit, else the LightEdit window, else a free window or a new one switches to
// @upstream-comment 191
// /// LightEdit for them.
// @upstream-comment 192
// // A folder of a WSL distro opens as a WSL project, not as a network folder.
// @upstream-comment 193
// /// [`plan_open`] for loose `files` asked for by window `caller` (listed first in `windows`):
// @upstream-comment 194
// /// no other free window takes them. Returns the steps for other windows and the files
// @upstream-comment 195
// /// `caller` opens itself (in its LightEdit session, or turning into one).
// @upstream-comment 196
// /// Canonical existing `paths` with whether each is a folder; the others are logged and dropped.
// @upstream-comment 197
// /// Opens paths from Finder's Open With or the Dock:
// @upstream-comment 198
// /// see [`plan_open`]; the focused window is the preferred free one.
// @upstream-comment 199
// /// What each window holds, `preferred` first.
// @upstream-comment 200
// /// Opens external paths while the app is starting, before `main` exists: it takes them as its launch.
// @upstream-comment 201
// /// CLI workers wait for new windows so the next request can route to them.
// @upstream-comment 202
// /// Local files and folders of the URLs macOS asks the app to open (Finder's Open With, the Dock).
// @upstream-comment 203
// /// What a window opens for a command-line path: a folder as its project, a file in LightEdit.
// @upstream-comment 204
// /// [`path_launch`] once the path is known to be a folder or not: only a WSL *folder* is a
// @upstream-comment 205
// /// remote project, a file of the share stays a LightEdit file.
// @upstream-comment 206
// /// Second instance launched: focus this one and open its path argument.
// @upstream-comment 207
// /// Focuses the window the user last looked at, else opens a new one.
// @upstream-comment 208
// /// Opens the installed command's targets, carrying each file's position with its launch.
// @upstream-comment 209
// /// Opens the command's local diff pair in a local project window, never an auxiliary or remote window.
// @upstream-comment 210
// /// An explicit project owns the requested files, including sources outside its root.
// @upstream-comment 211
// /// Drain requests received while plugins and the first window were being initialized.
// @upstream-comment 212
// // Creating a webview must not block the event-loop thread. Finish each creation
// @upstream-comment 213
// // before routing the next request so a not-yet-visible window can be reused.
// @upstream-comment 214
// /// An auxiliary window to open over its parent.
// @upstream-comment 215
// /// `#rrggbb` painted until the page has loaded (the theme's frame colour).
// @upstream-comment 216
// /// Opens an auxiliary window of `caller`'s project window, centred over it. A matching window
// @upstream-comment 217
// /// receives the new launch ([`LAUNCH_EVENT`]) and is focused.
// @upstream-comment 218
// // Asked from an auxiliary window itself: open it for that window's parent.
// @upstream-comment 219
// // Frameless on Windows and Linux like project windows (tauri.<os>.conf.json): the page draws
// @upstream-comment 220
// // the title bar in the app theme instead of a system caption that follows the OS theme.
// @upstream-comment 221
// // Paint the theme's frame colour before the page loads.
// @upstream-comment 222
// // Windows: an owned child (WS_POPUP) of a borderless parent gets no DWM
// @upstream-comment 223
// // shadow, leaving the frameless window flat against its parent.
// @upstream-comment 224
// // Ownership is tracked by the `<kind>-<parent>` label instead
// @upstream-comment 225
// // (parent-close cleanup, menu modality), so only Linux keeps the native
// @upstream-comment 226
// // parent link. AppKit child windows can disappear when dragged to another
// @upstream-comment 227
// // display's Space, so macOS keeps it too.
// @upstream-comment 228
// // Fit size and position to the parent's current display before showing.
// @upstream-comment 229
// /// Effective appearance settings of project window `parent_label` (client layer on remote windows).
// @upstream-comment 230
// /// Whether `parent_label` opens Settings in its own native window.
// @upstream-comment 231
// /// Opens Settings directly from a native menu click when separate-window mode is enabled,
// @upstream-comment 232
// /// avoiding a round-trip through the parent window's JS thread.
// @upstream-comment 233
// /// Opens (or focuses) the settings window of `parent` showing `page`: a
// @upstream-comment 234
// /// separate window centred over its parent, sized like IDEA's Settings.
// @upstream-comment 235
// /// Opens a window listing the files that differ between two revisions (Compare with Local and
// @upstream-comment 236
// /// friends), next to its project window like IDEA's diff windows.
// @upstream-comment 237
// /// Opens a window showing one diff of the project ("Show Diff in New Window"), like IDEA's
// @upstream-comment 238
// /// diff window next to the Commit tool window.
// @upstream-comment 239
// /// Opens a lightweight editor window for `editor.path` ("Open in New Window"), sharing the
// @upstream-comment 240
// /// parent's project documents and language servers.
// @upstream-comment 241
// /// Opens (or focuses and hands over to) the project window's Sync with Deployed window: local
// @upstream-comment 242
// /// files next to their copies on a deployment server, like IDEA's.
// @upstream-comment 243
// /// Opens (or focuses) the New Project window of `parent`'s project window: a separate window
// @upstream-comment 244
// /// centred over it, so the wizard can be moved and sized on its own.
// @upstream-comment 245
// /// Opens (or focuses, filling in `url`) the Get from VCS window of `parent`'s project window.
// @upstream-comment 246
// /// Opens (or focuses) the Remote Development window of `parent`'s project window.
// @upstream-comment 247
// /// Fit outer bounds in AppKit's global bottom-left point space, centred over `parent` inside
// @upstream-comment 248
// /// `visible` (`NSScreen::visibleFrame`) and clamped to `[min_size, visible]`.
// @upstream-comment 249
// /// Synchronously fits and centres `window` over `parent` on `parent`'s `NSScreen` in AppKit
// @upstream-comment 250
// /// logical points, avoiding `tao`'s async main-queue position/size race across mixed-DPI displays.
// @upstream-comment 251
// // A stopped event loop never runs the closure: don't block this thread forever.
// @upstream-comment 252
// /// A new window's size and minimum size (logical pixels) shrunk to fit `area`, the work area of
// @upstream-comment 253
// /// the monitor it opens on: the default 1440×900 is taller than a 1920×1080 laptop screen at
// @upstream-comment 254
// /// 150 % scaling once the taskbar is taken off.
// @upstream-comment 255
// /// Centres the settings window over its owner, inside the owner's monitor work area. The window
// @upstream-comment 256
// /// may still be on another display with a different scale, so its size is converted with its own
// @upstream-comment 257
// /// scale and its position is given in physical pixels.
// @upstream-comment 258
// // Placement setters leave maximized mode. Fit the restored frame, then reapply the saved state.
// @upstream-comment 259
// // A restored fullscreen window already covers its display and must not be fitted to the work area.
// @upstream-comment 260
// // On Wayland, the frame is GTK's CSD shadow margin, which tao's inner size includes.
// @upstream-comment 261
// // Sizes are set on the client area, and even an undecorated window has a resize frame.
// @upstream-comment 262
// /// Top-left corner that centres a `w`×`h` window over the parent rectangle
// @upstream-comment 263
// /// (never above the parent's top edge, so the title bar stays reachable).
// @upstream-comment 264
// /// A link in an embedded page that asks for a new window (Flutter DevTools' documentation links)
// @upstream-comment 265
// /// opens in the system browser; the IDE itself never needs such a window.
// @upstream-comment 266
// /// On Windows every window keeps WebView2's profile (localStorage, IndexedDB) in the local
// @upstream-comment 267
// /// data directory, so a custom location from Settings › System Settings › Caches holds it too;
// @upstream-comment 268
// /// Tauri would always use the default one. All windows share it: one WebView2 browser process
// @upstream-comment 269
// /// serves a single profile folder.
// @upstream-comment 270
// /// Configure macOS `WKWebViewConfiguration` before `WKWebView` creation:
// @upstream-comment 271
// /// - Disable macOS 15+ Apple Intelligence Writing Tools (`writingToolsBehavior = None`) and, on
// @upstream-comment 272
// ///   macOS 27 where `WKWebView` ignores `writingToolsBehavior = None` for the Siri selection
// @upstream-comment 273
// ///   affordance (WebKit bug 327446), also disable `TextInputClientSelectionUpdatesEnabled` on
// @upstream-comment 274
// ///   `WKPreferences` and override `allowsWritingToolsAffordance` on `WryWebView` so the floating
// @upstream-comment 275
// ///   affordance never appears over Markdown previews, Quick Documentation, chat, or editors.
// @upstream-comment 276
// /// - In debug builds, optionally reproduce WKWebView's user-font restriction when
// @upstream-comment 277
// ///   `OPENIDEA_DEV_DISALLOW_USER_FONTS=1` is set (absent from release builds).
// @upstream-comment 278
// // SAFETY: Created and configured exclusively on the main thread, then moved untouched into
// @upstream-comment 279
// // `WebviewWindowBuilder::with_webview_configuration`, which transfers it back to the main
// @upstream-comment 280
// // thread when Wry constructs the WKWebView.
// @upstream-comment 281
// // Secondary project windows (`spawn_window`) and auxiliary windows (`open_auxiliary_window`)
// @upstream-comment 282
// // build off the main thread; create the configuration on the AppKit main thread and fall back
// @upstream-comment 283
// // to the default builder if the event loop cannot service it.
// @upstream-comment 284
// /// Work around WebKit bug 327446 on macOS 27: `WebViewImpl::selectionDidChange` sends selection
// @upstream-comment 285
// /// updates to `NSTextInputContext` whenever `TextInputClientSelectionUpdatesEnabled` is true
// @upstream-comment 286
// /// without checking `writingToolsBehavior == None`, triggering the Siri selection affordance.
// @upstream-comment 287
// /// Turning this embedder feature off keeps `inputContext()` active for editable content (IME
// @upstream-comment 288
// /// composition, dictation) while skipping non-editable selection notifications.
// @upstream-comment 289
// /// Work around WebKit bug 327446 on macOS 27: `-[WKWebView allowsWritingToolsAffordance]` ignores
// @upstream-comment 290
// /// `writingToolsBehavior == None` and returns `YES` for any ranged or editable selection. Override
// @upstream-comment 291
// /// `allowsWritingToolsAffordance` on the `WKWebView` subclass (`WryWebView`) so AppKit always
// @upstream-comment 292
// /// suppresses the affordance even if `NSTextInputContext` queries the view directly.
// @upstream-comment 293
// // Only patch subclasses of WKWebView (such as WryWebView), never WKWebView itself.
// @upstream-comment 294
// // Welcome, Settings and a window whose project comes later keep the full bar.
// @upstream-comment 295
// // If WebKit exposes the `TextInputClientSelectionUpdatesEnabled` embedder feature
// @upstream-comment 296
// // (macOS 27+), `configure_macos_webview_configuration` must turn it off.
// @upstream-comment 297
// // If `WKWebView` implements `allowsWritingToolsAffordance`, overriding a `WKWebView`
// @upstream-comment 298
// // subclass (`WryWebView`) must replace `allowsWritingToolsAffordance` with `NO` while
// @upstream-comment 299
// // leaving `WKWebView` itself untouched.
// @upstream-comment 300
// // Off-thread scheduling failure falls back to None instead of panicking.
// @upstream-comment 301
// // Off-thread callback without a main-thread marker falls back to None instead of panicking.
// @upstream-comment 302
// // When a main thread is available (e.g. nextest or --test-threads=1), dispatching from a
// @upstream-comment 303
// // worker thread constructs and configures WKWebViewConfiguration on the main thread.
// @upstream-comment 304
// // A flag's value is not the path.
// @upstream-comment 305
// // Taken once: the next launch of that file opens it where it was.
// @upstream-comment 306
// // Folder and files: the folder takes the first window, the files a new LightEdit one.
// @upstream-comment 307
// // `/projects` is not inside `/proj`; loose files join the focused project window.
// @upstream-comment 308
// // The deepest root wins.
// @upstream-comment 309
// // A free window connects, else a new one; the window that has it open is focused.
// @upstream-comment 310
// // Another distro's folder is a different project.
// @upstream-comment 311
// // With no local project or LightEdit window, the Welcome window turns into LightEdit itself.
// @upstream-comment 312
// // A LightEdit window keeps loose files, even with another one open.
// @upstream-comment 313
// // An existing LightEdit window takes them from a Welcome window.
// @upstream-comment 314
// // A project window in the background doesn't take them from a Welcome window.
// @upstream-comment 315
// // A remote project window gets a new LightEdit window, never a free one or its own.
// @upstream-comment 316
// // The focused local project window takes them, even with a LightEdit window open.
// @upstream-comment 317
// // A project window in the background doesn't.
// @upstream-comment 318
// // A window still opening the folder (pending launch) counts as having it.
// @upstream-comment 319
// // #3625: Settings has no actions of its own; the rest of the menu runs in the project window.
// @upstream-comment 320
// // 1920×1080 at 150 % with a 48-pixel taskbar (#5750).
// @upstream-comment 321
// // A minimum larger than the screen gives way too.
// @upstream-comment 322
// // A large screen keeps the configured size; an unknown work area changes nothing.
// @upstream-comment 323
// // 1920×1080 at 150% scaling, with a 40-physical-pixel taskbar.
// @upstream-comment 324
// // 3840×2160 at 250% scaling: an owner taller than the work area must not push it off screen.
// @upstream-comment 325
// // Restored geometry from a larger display.
// @upstream-comment 326
// // Secondary display with a negative origin and reserved top/left space.
// @upstream-comment 327
// // Parent near the lower-right edge.
// @upstream-comment 328
// // Work area smaller than the normal minimum size.
// @upstream-comment 329
// // Restored geometry shrunk below minimum size (e.g. from a lower-DPI monitor) clamps up to min_size.
// @upstream-comment 330
// // Undersized or invalid saved auxiliary geometry clamps up to min_size.
// @upstream-comment 331
// // Cocoa bottom-left visibleFrame: y=50..1090 (Dock=50, menu=37 on 1127pt display),
// @upstream-comment 332
// // parent=(100, 140, 1440, 900) -> top=1040, centre=(820, 590).
// @upstream-comment 333
// // Settings (980×720) centres at x=330, y=590 - 360 = 230.
// @upstream-comment 334
// // Secondary QHD display at negative x=(-2560, 0, 2560, 1415), undersized 350×177 clamps to 900×700.
// @upstream-comment 335
// // Taller than parent: top edge aligns with parent's top edge (y + h == 200 + 500 = 700 -> y = 0).
// @upstream-comment 336
// // Taller than the parent: aligned with its top edge.
// @upstream-comment 337
// // Separate-window off, pending cold launch, or unrelated menu actions fall back to frontend dispatch.
// @upstream-comment 338
// // Prompt turn allows only one holder at a time.
// @upstream-comment 339
// // Marking ready releases the prompt turn.
// @upstream-comment 340
// // Cancelling the batch aborts waiting ready peers and clears the prompt holder.
// @upstream-comment 341
// // A fresh close clears any stale aborted state and claims hide once per cohort.
// END UPSTREAM COMMENT AUDIT
