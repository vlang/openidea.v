// Preserved comments from crates/ide-plugin/src/sandbox.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module pluginsandbox

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Capability checks for host functions that touch the file system.
// @upstream-comment 2
// /// Largest file `read-file` returns.
// @upstream-comment 3
// /// The most entries `fs.read-dir` hands over: the same cap as `find-files`.
// @upstream-comment 4
// /// The largest file s.write may write, in bytes.
// @upstream-comment 5
// /// What a requested path is, judged from its text alone — before anything opens it. On
// @upstream-comment 6
// /// Windows even resolving a path opens it, and opening a network or pipe path connects to
// @upstream-comment 7
// /// that host or pipe, so every resolver asks this first and checks the real path after.
// @upstream-comment 8
// /// A local path, or a network path under one of the allowed bases.
// @upstream-comment 9
// /// A network path outside every allowed base.
// @upstream-comment 10
// /// A device, pipe or file stream, which is never a file a plugin may use.
// @upstream-comment 11
// /// Judges `path` against `bases` (absolute paths a resolver allows) from the text alone.
// @upstream-comment 12
// /// `path` split into comparable parts, `.` and `..` applied, a verbatim drive or share
// @upstream-comment 13
// /// spelled like the plain one and, on Windows, case-folded; with whether it names a network
// @upstream-comment 14
// /// location. `None` for a device or pipe (`\\.\…`, `\\?\GLOBALROOT\…`, `NUL`, `COM1`) or an
// @upstream-comment 15
// /// NTFS stream (`a.txt:s`).
// @upstream-comment 16
// /// A name Windows opens as a device in every folder (`NUL`, `COM1`, `con.txt`): what comes
// @upstream-comment 17
// /// before the first `.`, trailing spaces ignored.
// @upstream-comment 18
// /// The canonical `root` and the absolute form of `path` (absolute, or relative to `root`) —
// @upstream-comment 19
// /// before any symlink or existence check — when [`judge`] lets it be resolved inside `root`.
// @upstream-comment 20
// /// `Ok(None)` for a network path outside `root`.
// @upstream-comment 21
// /// Resolves `path` (absolute, or relative to `root`) and checks that the real
// @upstream-comment 22
// /// path — after following `..` and symlinks — stays inside `root`.
// @upstream-comment 23
// /// [`resolve_in_root`] over several roots: the project root and, for a project
// @upstream-comment 24
// /// window group, its member roots. `roots` is tried in order (the project root
// @upstream-comment 25
// /// first), and the first root that contains `path` wins; a relative path may
// @upstream-comment 26
// /// name a file of any member. When no root contains it, the project root's
// @upstream-comment 27
// /// refusal is the error, as if there had been no members at all.
// @upstream-comment 28
// /// Resolves an already-open document for a background edit without following a
// @upstream-comment 29
// /// symbolic link, junction, or other Windows reparse point.  Unlike ordinary
// @upstream-comment 30
// /// project reads, background edits may have originated with another machine:
// @upstream-comment 31
// /// accepting a link would let that machine change an unexpected file when the
// @upstream-comment 32
// /// user later saves the editor buffer.
// @upstream-comment 33
// ///
// @upstream-comment 34
// /// The input is deliberately project-relative.  Existing path components are
// @upstream-comment 35
// /// examined with `symlink_metadata` from the canonical project root; no
// @upstream-comment 36
// /// canonicalization happens after the walk, so a link is never traversed.
// @upstream-comment 37
// /// [`resolve_background_document_in_root`] over a workspace group's roots.
// @upstream-comment 38
// // FILE_ATTRIBUTE_REPARSE_POINT
// @upstream-comment 39
// /// Whether `path` (absolute, or relative to `root`) lands inside `root`,
// @upstream-comment 40
// /// without requiring it to exist: `Ok(true)` also for a missing path, so
// @upstream-comment 41
// /// callers distinguish "outside" from "absent". Existing symlinks are
// @upstream-comment 42
// /// followed; a missing tail is judged at its would-be location.
// @upstream-comment 43
// /// [`inside_root`] over several roots, as [`resolve_in_roots`] does: a path is
// @upstream-comment 44
// /// inside when any of them contains it.
// @upstream-comment 45
// /// The most specific of `roots` containing `path` (absolute, and possibly not existing yet),
// @upstream-comment 46
// /// judged where it really lands. A network path outside every root is not resolved at all.
// @upstream-comment 47
// /// Like [`resolve_in_root`] for a path that may not exist yet (a file about to
// @upstream-comment 48
// /// be created) or that names a symlink itself (to delete or rename it): the
// @upstream-comment 49
// /// directory part is resolved through symlinks, the final name is kept as is,
// @upstream-comment 50
// /// and the result must stay inside `root`.
// @upstream-comment 51
// /// Resolves a content write's destination, including existing and dangling
// @upstream-comment 52
// /// symlinks in the final component. Entry operations use [`resolve_new_in_root`].
// @upstream-comment 53
// /// [`resolve_writable_in_root`] over several roots, as [`resolve_in_roots`] does.
// @upstream-comment 54
// /// [`resolve_new_in_root`] over several roots, as [`resolve_in_roots`] does.
// @upstream-comment 55
// /// `resolve` against the project root, then each member; the project root's refusal when none
// @upstream-comment 56
// /// accepts `path`.
// @upstream-comment 57
// /// Reads a UTF-8 file that `resolve_in_root` already approved.
// @upstream-comment 58
// /// Reads the bytes of a file that `resolve_in_root` already approved: binary
// @upstream-comment 59
// /// content is fine, the size cap is the same as [`read_text`]'s.
// @upstream-comment 60
// /// Why a read outside the project was refused.
// @upstream-comment 61
// /// No `fs.read:<path>` grant covers the file; names the capability to declare.
// @upstream-comment 62
// /// The path cannot be read as asked.
// @upstream-comment 63
// /// Expands a leading `~` or `~/` to the user's home; everything else as written.
// @upstream-comment 64
// /// Which grant a path is resolved against.
// @upstream-comment 65
// /// `fs.read` / `fs.write`, for messages.
// @upstream-comment 66
// /// The real path of `path` when an `fs.read:<path>` grant covers it.
// @upstream-comment 67
// ///
// @upstream-comment 68
// /// The grant is compared with the **real** path, so a symlink pointing out of
// @upstream-comment 69
// /// a granted tree is refused, and `fs.read:/srv/app` covers `/srv/app/x` but
// @upstream-comment 70
// /// not `/srv/application`. Windows' `\\?\` prefix (what `canonicalize` adds)
// @upstream-comment 71
// /// is stripped from the file side so a manifest may spell `C:\Program Files\X`.
// @upstream-comment 72
// /// The real path `path` would be written to, when an `fs.write:<path>` grant
// @upstream-comment 73
// /// covers it.
// @upstream-comment 74
// ///
// @upstream-comment 75
// /// Missing paths and dangling links are resolved to their target location;
// @upstream-comment 76
// /// an existing file (or link) is followed first. The destination's directory
// @upstream-comment 77
// /// must exist.
// @upstream-comment 78
// // The grant is compared where it really is too: `/tmp/x` is `/private/tmp/x`
// @upstream-comment 79
// // on macOS, and `~` is the home directory.
// @upstream-comment 80
// // A directory that is its own parent is a root: `/`, `C:\`.
// @upstream-comment 81
// /// Where `asked` would be created, including a dangling link's target.
// @upstream-comment 82
// /// Simplifies Windows drive paths only when the plain form preserves their meaning.
// @upstream-comment 83
// /// A project window group: the container root and its member roots.
// @upstream-comment 84
// // A member's absolute file resolves through its member root.
// @upstream-comment 85
// // The container's own files still resolve as before.
// @upstream-comment 86
// // A missing path is `no such file`, wherever it would land.
// @upstream-comment 87
// // Outside every root is refused with the container's refusal.
// @upstream-comment 88
// // `inside_roots` accepts member paths, including missing ones, and
// @upstream-comment 89
// // refuses what no root contains.
// @upstream-comment 90
// // No members: exactly the single-root behaviour.
// @upstream-comment 91
// /// Advisory #4: a content write may not reach git's own `.git` metadata, which git runs as
// @upstream-comment 92
// /// code (hooks, `gpg.program`, filters). The `.git` folder is inside the project root, so the
// @upstream-comment 93
// /// root confinement alone does not stop it.
// @upstream-comment 94
// // An ordinary write is fine; each refusal below is the `.git` rule.
// @upstream-comment 95
// // A project opened from inside a git folder is git's own files all the way down.
// @upstream-comment 96
// // The bytes binary files carry survive, where read_text refuses them.
// @upstream-comment 97
// // A directory is not a file; the size cap is read_text's.
// @upstream-comment 98
// /// The grant a manifest author would write for `dir`: the plain path, no
// @upstream-comment 99
// /// `\\?\` prefix.
// @upstream-comment 100
// // A grant on another tree does not cover it either.
// @upstream-comment 101
// // The directory itself, asked for explicitly, is covered too.
// @upstream-comment 102
// // `/x/seeyon` must not cover `/x/seeyon-old/app.properties`.
// @upstream-comment 103
// // `/tmp/tool` on macOS is `/private/tmp/tool`: the grant is resolved too.
// @upstream-comment 104
// // The grant is compared with the real path, so a link inside a granted
// @upstream-comment 105
// // tree cannot be used to read outside it.
// @upstream-comment 106
// // Creating symlinks needs a privilege tests do not have; hard links
// @upstream-comment 107
// // to the same file are covered by the parent directory anyway, so
// @upstream-comment 108
// // only the textual check is exercised here.
// @upstream-comment 109
// /// Resolving a path must not open what it names before the path is known to be allowed:
// @upstream-comment 110
// /// on Windows, opening a pipe or network path (even only to canonicalize it) connects to
// @upstream-comment 111
// /// that pipe or host. Streams and reserved device names are never project files.
// @upstream-comment 112
// /// Every spelling of the local pipe `name` that Windows opens: device, verbatim, object
// @upstream-comment 113
// /// manager and network (through the SMB redirector, as a remote host would be reached).
// @upstream-comment 114
// /// Each resolver, as `(name, accepts root path)`.
// END UPSTREAM COMMENT AUDIT
