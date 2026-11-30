// Preserved comments from crates/ide-host/src/ops/lsp.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module lsphost

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// /// Select an embedded server only for point requests; formatting and rename keep the host.
// @upstream-comment 2
// // Typing on in a word whose list only some plugins marked incomplete: ask those plugins
// @upstream-comment 3
// // again and keep the rest (the language server's list, the other plugins' items).
// @upstream-comment 4
// // Plugin providers (`[[contributes.providers]]`) add theirs.
// @upstream-comment 5
// // Only a complete server list can be kept; else typing on asks everyone, as before.
// @upstream-comment 6
// /// The word completion is asked in: its line and the line's text before the word.
// @upstream-comment 7
// /// The identifier ending at `pos` in `text` (possibly empty, right after a `.`).
// @upstream-comment 8
// /// A completion whose list some plugins marked incomplete (API 1.16): while the user types on in
// @upstream-comment 9
// /// the same word, only those plugins are asked again.
// @upstream-comment 10
// /// The language server's list (complete) and the other plugins' items.
// @upstream-comment 11
// /// The plugins asked again.
// @upstream-comment 12
// /// The plugin host and the document, when some plugin provides `kind`.
// @upstream-comment 13
// /// Plugin calls block (the plugin's actor thread does the work).
// @upstream-comment 14
// /// Items from plugins (and the host's own Ruff Optimize Imports) carry no server: commands don't apply, and a code
// @upstream-comment 15
// /// action is resolved by the plugin named in its `data` ([`PluginActionRef`]).
// @upstream-comment 16
// /// `data` of a plugin's code action whose edits it computes when picked.
// @upstream-comment 17
// /// Opened once the action is applied.
// @upstream-comment 18
// /// Listed by the plugin's `file-actions` export, which resolves it.
// @upstream-comment 19
// /// A plugin's `completion-item.kind` (wit/providers.wit lists them).
// @upstream-comment 20
// /// Inline (ghost text) suggestions at `pos`; `automatic` when triggered by typing.
// @upstream-comment 21
// // Plugins: cancelled (cooperatively) when the editor cancels the request.
// @upstream-comment 22
// /// The Flutter Property Editor's arguments of the call at `pos`.
// @upstream-comment 23
// /// Sets an argument of the call at `pos`; the edit reaches the document as the server's
// @upstream-comment 24
// /// `workspace/applyEdit`, undoable like any other.
// @upstream-comment 25
// // ⌘B on a declaration shows its usages, also when a plugin's index links the name elsewhere
// @upstream-comment 26
// // (a MyBatis mapper method to its XML statement): the server's answer comes along for the
// @upstream-comment 27
// // editor to tell.
// @upstream-comment 28
// // A notebook cell is a language-server document only: no plugin navigates in it.
// @upstream-comment 29
// // A Maven placeholder (`@profileActive@` in `application.yml` or `.properties`) navigates to its pom.
// @upstream-comment 30
// /// Whether the syntax tree puts the identifier at `pos` as a declaration's name (`int f()`'s `f`).
// @upstream-comment 31
// /// Gutter markers of plugin `line-markers` providers for an open document.
// @upstream-comment 32
// /// Where other files import the document's file (Find Usages on a file, a Vue component's
// @upstream-comment 33
// /// usages). Cancel with `cancel_request(request)`.
// @upstream-comment 34
// /// Implementations of the symbols at `positions`, one list per position (the
// @upstream-comment 35
// /// editor's "is implemented / overridden" gutter markers). Cancel with
// @upstream-comment 36
// /// `cancel_request(request)`.
// @upstream-comment 37
// /// Refines the implementations `targets` of the method at `pos` to their declarations (Java
// @upstream-comment 38
// /// dependencies' class files point at the start of the class). Cancel with
// @upstream-comment 39
// /// `cancel_request(request)`.
// @upstream-comment 40
// /// Go to Implementation of the symbol at `pos`. Implementations found before a
// @upstream-comment 41
// /// slower search for the rest arrive on `on_partial`; the result has them all.
// @upstream-comment 42
// /// Cancel with `cancel_request(request)`.
// @upstream-comment 43
// // Java: the project's implementations arrive before the dependencies'.
// @upstream-comment 44
// /// Contents of a read-only language-server document, including JDT library
// @upstream-comment 45
// /// classes and disk class files. Cached per project.
// @upstream-comment 46
// // Whether this class belongs to the project's Maven local repository.
// @upstream-comment 47
// // Download with the project's Maven configuration, or attach an archive selected by the user.
// @upstream-comment 48
// // Opens compiled classes through JDT as decompiled class documents.
// @upstream-comment 49
// /// References of the symbol at `pos`. `project_wide` also searches project files
// @upstream-comment 50
// /// outside the language server's analysis scope; bulk scans over many symbols
// @upstream-comment 51
// /// leave it off. Java, `project_wide`: without `libraries`, the dependencies and the JDK
// @upstream-comment 52
// /// are not searched; with it, those found in the sources arrive on `on_partial` before
// @upstream-comment 53
// /// the slower search for the rest, and the result has them all. Cancel with
// @upstream-comment 54
// /// `cancel_request(request)`.
// @upstream-comment 55
// // Java: without `libraries`, the dependencies and the JDK are not searched.
// @upstream-comment 56
// /// Native servers can decline names owned by indexers. A failed native query
// @upstream-comment 57
// /// keeps the graph usable but must not look like a complete merged result.
// @upstream-comment 58
// /// `result` and, when organize imports is asked for and no server offers it, Ruff's Optimize
// @upstream-comment 59
// /// Imports for a Python file: for the editor and for the MCP tools alike.
// @upstream-comment 60
// // A missing provider permits a fallback. Stale, invalid and cancelled requests must still fail.
// @upstream-comment 61
// /// Optimize Imports with Ruff's CLI for a Python file no language server organizes; a missing Ruff
// @upstream-comment 62
// /// is a disabled action that says so. Like a plugin's, the action carries its edit and is applied as is.
// @upstream-comment 63
// /// Where a plugin's code action may change or open files: the project root and its content
// @upstream-comment 64
// /// roots (a group's members, extra Project Structure folders), never git's own files.
// @upstream-comment 65
// // With `data` and nothing to apply, the plugin computes the edits when the action is picked.
// @upstream-comment 66
// /// The action's file operations, then its text edits, as one workspace edit's files, and the
// @upstream-comment 67
// /// file to open. Every path stays inside `roots` (the project root first) and off git's own
// @upstream-comment 68
// /// files: one that does not disables the action.
// @upstream-comment 69
// // Opening a file hands its text to the plugin, so a link is judged by the file it leads to.
// @upstream-comment 70
// /// A code action resolved by whoever offered it: its language server, or
// @upstream-comment 71
// /// the plugin its `data` names.
// @upstream-comment 72
// /// Cancellable code actions with the kinds the servers advertise (Refactor This, refactoring availability).
// @upstream-comment 73
// /// Resolves a code action's edit without applying it (intention preview).
// @upstream-comment 74
// /// Resolves (if needed), applies the edit, then runs the command of a code action.
// @upstream-comment 75
// // A lazy action may carry a follow-up command beside its unresolved edit (vtsls' refactorings).
// @upstream-comment 76
// /// The plugin and the file its action asks to show once applied.
// @upstream-comment 77
// /// Opens the file a plugin's action asked to show, now that the action is applied.
// @upstream-comment 78
// /// A command after a code action's edit that no server provides: what other editors'
// @upstream-comment 79
// /// extensions do once the edit is applied (vtsls' `_typescript.didOrganizeImports`). The edit
// @upstream-comment 80
// /// is the action; there is nothing to run.
// @upstream-comment 81
// /// The Throwable class the caret at `pos` names, for the exception breakpoint intention.
// @upstream-comment 82
// /// The class at `pos` and the members Pull Members Up / Push Members Down can move.
// @upstream-comment 83
// /// Checks Pull Members Up / Push Members Down and computes the edit without applying it.
// @upstream-comment 84
// // The signature of the method at `pos`, for Change Signature.
// @upstream-comment 85
// // Checks changing the method at `pos` to `signature` and computes the edit without applying it.
// @upstream-comment 86
// // Where a Java Move code action of `kind` can go; `args` (JSON) carries the code action's own
// @upstream-comment 87
// // arguments back unchanged, and each destination comes back as JSON.
// @upstream-comment 88
// // The project's Java source types, for moving a member or type into a class.
// @upstream-comment 89
// // Checks a Java move and computes its edit without applying it.
// @upstream-comment 90
// // The Java class to extract an interface from: its members and the packages for the interface.
// @upstream-comment 91
// // Checks extracting a Java interface and computes its edit without applying it; `destination`
// @upstream-comment 92
// // is one of the info's packages.
// @upstream-comment 93
// /// Computes the rename edit without applying it, so the UI can preview conflicts.
// @upstream-comment 94
// /// Apply Ruff's safe lint fixes (`ruff check --fix-only`) to the current unsaved Python document.
// @upstream-comment 95
// /// Apply Ruff's safe lint fixes to a Python text snapshot without writing the file.
// @upstream-comment 96
// /// Links in a document (`href`s, Markdown links, `#include`s…) from its language servers.
// @upstream-comment 97
// /// Colors in a document from its language servers (Tailwind classes, CSS values…).
// @upstream-comment 98
// /// How the server that reported `color` writes it with new components.
// @upstream-comment 99
// /// Answers a server's `window/showMessageRequest` question (`null`: dismissed). It runs where the
// @upstream-comment 100
// /// language server runs: the question waits in that process, a remote project's server included.
// @upstream-comment 101
// /// Re-emits the language servers' current diagnostics (the UI loaded after they arrived).
// @upstream-comment 102
// /// Stops a language server; it starts again when a file it serves is opened.
// @upstream-comment 103
// /// Restarts the language servers named `name` in every open project, so a tool installed or
// @upstream-comment 104
// /// updated from one window is what all of them run (not only that window's project).
// @upstream-comment 105
// /// Applies a (previewed) workspace edit, e.g. after rename confirmation.
// @upstream-comment 106
// /// [`apply_workspace_edit`] for the MCP server's tools: undoable the same way, but the UI does
// @upstream-comment 107
// /// not announce it as a refactoring.
// @upstream-comment 108
// /// Multi-file edits leave a Local History point to go back to.
// @upstream-comment 109
// /// Runs a server command (`workspace/executeCommand`), e.g. a completion item's
// @upstream-comment 110
// /// follow-up command. Edits the server requests arrive via `workspace/applyEdit`.
// @upstream-comment 111
// /// Runs `command` through the plugin that claims it (`[[contributes.serverCommands]]`)
// @upstream-comment 112
// /// when no server of the document executes it itself: a code lens, code action or inlay
// @upstream-comment 113
// /// hint may carry a command the server leaves to the client. `None` when no plugin does.
// @upstream-comment 114
// // Resolves an interactive command without applying edits or executing it.
// @upstream-comment 115
// // Applies an explicitly invoked action after the interactive answers have been validated.
// @upstream-comment 116
// // A plugin's action may name a file to show once applied; the caller opens it.
// @upstream-comment 117
// /// Commands of this module the remote server answers.
// @upstream-comment 118
// /// Versioned plugin visuals, refreshed after the editor synchronizes its buffer.
// @upstream-comment 119
// // Typing on in the word, or deleting back into it, is the same word.
// @upstream-comment 120
// // Another line, or a change before the word, is another one.
// @upstream-comment 121
// // Columns count UTF-16 units; CRLF line ends don't count.
// @upstream-comment 122
// // A stand-in Ruff that checks its arguments and removes the unused import.
// @upstream-comment 123
// // A server that offers organize imports keeps the request to itself.
// @upstream-comment 124
// // No server: the Ruff action, for the editor and the MCP tools alike.
// @upstream-comment 125
// // "import sys\nimport os\n" loses "sys\nimport " and keeps "import os\n".
// @upstream-comment 126
// // Exercise legacy verbatim index paths alongside ordinary native URI paths.
// @upstream-comment 127
// // Native rewrites preserve syntax (for example a shorthand property key).
// @upstream-comment 128
// // A class rename may move its file before editing the new path. Indexed
// @upstream-comment 129
// // anchors still describe the original file and must join that text batch.
// @upstream-comment 130
// // With edits, `data` is the plugin's business: applied as is.
// @upstream-comment 131
// // `data` and nothing to apply: the file-actions export computes it when picked.
// @upstream-comment 132
// /// Advisory #4b: an action carrying only text edits (no file operation, no `open`) must still
// @upstream-comment 133
// /// be confined to the project root and kept off git's own files. A plugin needs no grant to
// @upstream-comment 134
// /// offer a quick fix, so this is decided here.
// @upstream-comment 135
// // In the project root: allowed.
// @upstream-comment 136
// // Outside the root: disabled (previously an edits-only action was not confined).
// @upstream-comment 137
// // Into .git: disabled.
// @upstream-comment 138
// /// A project window group's files live in its members, outside the container root: a quick
// @upstream-comment 139
// /// fix reaches them, and their `.git` stays out of reach.
// @upstream-comment 140
// /// Advisory #4b: a quick fix's file operations and its `open` are held to the same rule as its
// @upstream-comment 141
// /// edits, under every name that reaches git's own files.
// @upstream-comment 142
// // Opening a file hands its text to the plugin's providers.
// @upstream-comment 143
// // An edit lands in the file a link leads to, and `open` shows that file: both are judged by it.
// @upstream-comment 144
// // A linked worktree's `.git` file, under the short name Windows opens it by as well.
// END UPSTREAM COMMENT AUDIT
