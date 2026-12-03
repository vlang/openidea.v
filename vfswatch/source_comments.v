// Preserved comments from crates/ide-vfs/src/watch.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module vfswatch

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Debounced file watching with ignore filtering and coalescing.
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! Two strategies: the platform's native recursive watch (FSEvents on macOS,
// @upstream-comment 4
// //! ReadDirectoryChangesW on Windows), or one non-recursive watch per directory
// @upstream-comment 5
// //! that skips explicitly excluded directories (Linux, where a recursive
// @upstream-comment 6
// //! inotify watch would register every excluded dependency/build directory and
// @upstream-comment 7
// //! exhaust `max_user_watches`). Ignored directories remain watched for filenames.
// @upstream-comment 8
// //!
// @upstream-comment 9
// //! When the OS watcher cannot start or runs out of watches (inotify limits
// @upstream-comment 10
// //! used up, a file system without change notifications), the same directories
// @upstream-comment 11
// //! are polled instead.
// @upstream-comment 12
// /// Upper bound on how long a continuous stream of events is held back.
// @upstream-comment 13
// /// How often the polling fallback rescans the watched directories.
// @upstream-comment 14
// /// Directories watched synchronously in [`Watcher::start`] before handing the
// @upstream-comment 15
// /// remainder of a large tree to the watcher thread.
// @upstream-comment 16
// /// How directories are registered with the OS.
// @upstream-comment 17
// /// One recursive watch on the root.
// @upstream-comment 18
// /// One non-recursive watch per directory, skipping explicit exclusions;
// @upstream-comment 19
// /// new directories are picked up as they appear.
// @upstream-comment 20
// /// The root's own entries only (loose files edited outside a project).
// @upstream-comment 21
// /// Debounced watcher. Emits `IdeEvent::FsChanged` to `sink` and invokes
// @upstream-comment 22
// /// `on_change` (used by the index) with the same batch. Stops when dropped;
// @upstream-comment 23
// /// no callback runs after `drop` returns.
// @upstream-comment 24
// // VCS-metadata-only batches (`batch.vcs`) carry no worktree paths:
// @upstream-comment 25
// // consumers that refresh on any `fsChanged` would reschedule purely
// @upstream-comment 26
// // from the backend's own `.git/index` write.
// @upstream-comment 27
// // Rather than failing to open the project, keep it in sync a little later.
// @upstream-comment 28
// /// Why changes are polled for instead of reported by the OS; `None` when they are.
// @upstream-comment 29
// /// A watch failure past startup (the OS watch limit ran out mid-tree): the
// @upstream-comment 30
// /// whole tree is polled from then on, as directories past the limit would
// @upstream-comment 31
// /// never sync (issue #1915). `None` while every directory has a live watch.
// @upstream-comment 32
// /// Replaces the exclude globs (Settings › Project Structure / File Types
// @upstream-comment 33
// /// changed): later events below newly excluded folders are dropped. In
// @upstream-comment 34
// /// per-directory mode, folders no longer excluded are watched once they change.
// @upstream-comment 35
// /// Explicit refresh for writes to Git common metadata outside the watched root.
// @upstream-comment 36
// // Outside a repository, everything cached up to the filesystem root may have probed for a
// @upstream-comment 37
// // `.git` that now exists (`git init`). `/` is no ancestor of `C:\…` on Windows, so take
// @upstream-comment 38
// // the watch root's own topmost ancestor.
// @upstream-comment 39
// /// The watched directory (canonical).
// @upstream-comment 40
// /// Repository enclosing the watched root, if any.
// @upstream-comment 41
// /// [`crate::read_dir`] reusing this watcher's ignore rules for directories below its root.
// @upstream-comment 42
// /// They are invalidated by the watcher's own events, so expanding folder after folder does not
// @upstream-comment 43
// /// look for `.git` and re-read every `.gitignore` up to the repository root each time.
// @upstream-comment 44
// /// Number of OS-level watches (1 in recursive and flat mode).
// @upstream-comment 45
// /// Polls per directory unless flat: a recursive poll would rescan
// @upstream-comment 46
// /// `node_modules` and `target` every round.
// @upstream-comment 47
// // A partly watched tree would never report changes in the rest of it:
// @upstream-comment 48
// // the caller polls instead. A poller has nothing to fall back to.
// @upstream-comment 49
// // Reads include our own ignore-rule loads and directory scans, so must never
// @upstream-comment 50
// // schedule another reload or resync. Writes are reported as Modify events.
// @upstream-comment 51
// /// One queued change for a path. A rename without a peer stays a rename so the batch
// @upstream-comment 52
// /// resolves its existence after the quiet window, as it always did.
// @upstream-comment 53
// /// The per-path result of one raw event, in arrival order. `merge` in the batch is
// @upstream-comment 54
// /// order-sensitive (create+remove ≠ remove+create), so a path keeps its sequence of
// @upstream-comment 55
// /// distinct changes, with repetitions collapsed. A storm repeating the same change
// @upstream-comment 56
// /// still leaves one entry per path; the order of real transitions is preserved.
// @upstream-comment 57
// /// The per-path changes one raw event contributes, classified exactly as `batch_detailed`
// @upstream-comment 58
// /// classifies it. A rename with both paths keeps from/removal and to/creation apart; one
// @upstream-comment 59
// /// without a peer is left for the batch to resolve by the path's existence.
// @upstream-comment 60
// // `classify` drops `.git/info/exclude` as VCS noise (the index handles it), but
// @upstream-comment 61
// // `batch_detailed` needs the event to reload repo-level ignore rules. Keep it queued;
// @upstream-comment 62
// // classification at batch time still drops it from the reported paths.
// @upstream-comment 63
// // `classify` applies the VCS/atomic-temp filters and merges; we only need to
// @upstream-comment 64
// // know the resulting single change for this one event at this path.
// @upstream-comment 65
// // A rename without a peer keeps the same resolution the batch applies to its
// @upstream-comment 66
// // `Modify(Name(_))` arm (created if the path exists, removed otherwise).
// @upstream-comment 67
// // Some backends emit a `Both` rename with a missing endpoint.
// @upstream-comment 68
// // Defer resolution: the batch checks existence after the quiet window, so a
// @upstream-comment 69
// // file created and removed within one window is not reported as created.
// @upstream-comment 70
// /// A directory's own mtime moving as entries come and go. Polling also reports
// @upstream-comment 71
// /// each changed entry through that directory's watch.
// @upstream-comment 72
// /// `io_error` with a fix hint when Linux's inotify limits are exhausted: one
// @upstream-comment 73
// /// instance per watcher (`EMFILE`, os error 24) or one watch per directory
// @upstream-comment 74
// /// (`ENOSPC`, mapped by notify to [`ErrorKind::MaxFilesWatch`]). A bare OS
// @upstream-comment 75
// /// error sends users off to search engines otherwise (issue #788).
// @upstream-comment 76
// /// The fix hint when an OS watch limit is hit, or `None` for other errors.
// @upstream-comment 77
// /// Events waiting for the debounce window, coalesced by path: each path keeps its distinct
// @upstream-comment 78
// /// changes in arrival order, so a storm repeating one change collapses to a single entry
// @upstream-comment 79
// /// while the batch still sees the exact sequence it would have received. Memory is bounded
// @upstream-comment 80
// /// by the number of paths and real transitions touched in the window, not by raw events.
// @upstream-comment 81
// /// Rebuild the events for `batch_detailed`, in the order each path received them.
// @upstream-comment 82
// /// `merge` is order-sensitive, so this preserves the exact transition sequence with
// @upstream-comment 83
// /// repetitions removed. A rename is emitted as `Modify(Name(Any))` so its existence
// @upstream-comment 84
// /// check stays in the batch, and a transient path stays a create+remove pair.
// @upstream-comment 85
// // Any kind classifies a VCS path as `Vcs` again, except a modified
// @upstream-comment 86
// // directory, which the batch drops as a lock-file touch.
// @upstream-comment 87
// /// Shared with the notify callback (weakly) and the debounce thread.
// @upstream-comment 88
// /// Set when a `watch()` call reports the OS watch limit (inotify
// @upstream-comment 89
// /// `ENOSPC`/`EMFILE`): later directories are never seen, so the tree is
// @upstream-comment 90
// /// polled instead — surfaced via [`Watcher::unwatched_reason`].
// @upstream-comment 91
// /// Coalesces one raw event into the pending batch. Everything `batch_detailed` does to
// @upstream-comment 92
// /// a path (VCS metadata, atomic-save temps, `merge` of repeated changes) is applied here
// @upstream-comment 93
// /// through `classify`, so the batch gets the same final state per path it always did.
// @upstream-comment 94
// /// Debounce loop: finishes any deferred startup watches, then waits for a
// @upstream-comment 95
// /// quiet period and processes each batch. `polled` is whether the watcher
// @upstream-comment 96
// /// already polls.
// @upstream-comment 97
// // One event can contribute two path changes (a `Both` rename), so the queued
// @upstream-comment 98
// // count can exceed the raw event count; never let the log arithmetic underflow.
// @upstream-comment 99
// // Again once polling: a refused directory was not read, and
// @upstream-comment 100
// // the poller won't report what is already in it.
// @upstream-comment 101
// /// Follows directory creation / removal and ignore-rule changes.
// @upstream-comment 102
// // Renames / atomic replaces of directories surface as `modified`.
// @upstream-comment 103
// // Ignored paths are index-only, but their directories still need watches
// @upstream-comment 104
// // and scans for files that arrived before registration.
// @upstream-comment 105
// // VCS metadata directories (`.git`, `.git/worktrees/<name>`) need
// @upstream-comment 106
// // watches too: a worktree registered in the main gitdir writes its
// @upstream-comment 107
// // entry below `.git/worktrees`, and the events in a gitdir created
// @upstream-comment 108
// // during this batch would otherwise never be seen.
// @upstream-comment 109
// // Recorded, not delivered: the watch may fail after start,
// @upstream-comment 110
// // on the debounce thread — the UI picks it up via
// @upstream-comment 111
// // `unwatched_reason()`.
// @upstream-comment 112
// /// Once the OS refused a watch for its limit, the directories left without
// @upstream-comment 113
// /// one would never report changes: polls the whole tree instead, running
// @upstream-comment 114
// /// `rewatch` before the rest of the tree. Returns whether the limit was
// @upstream-comment 115
// /// hit, so the caller stops asking.
// @upstream-comment 116
// // The OS watcher keeps reporting until the poller has seen the whole
// @upstream-comment 117
// // tree: a change in between would be neither reported nor polled.
// @upstream-comment 118
// // `None` once the watcher is being dropped.
// @upstream-comment 119
// // Fails harmlessly when the OS already dropped the watch.
// @upstream-comment 120
// /// Watches `dir` and every watchable directory below it. With `report`,
// @upstream-comment 121
// /// files and directories found inside (created before the watch was in
// @upstream-comment 122
// /// place) are appended to `found`.
// @upstream-comment 123
// /// Watches up to `budget` directories synchronously and returns any
// @upstream-comment 124
// /// remaining `(dir, parent_verified)` entries for background registration.
// @upstream-comment 125
// /// Re-applies ignore rules below `dir` after a `.gitignore` changed.
// @upstream-comment 126
// /// Created and removed again within the batch.
// @upstream-comment 127
// /// VCS metadata (`.git/HEAD`, …): always reported as modified.
// @upstream-comment 128
// // FSEvents reports a deleted file's history as create, remove, then modify: a
// @upstream-comment 129
// // modify can't bring back a path that went away, only a create can.
// @upstream-comment 130
// /// Relative to `.git/worktrees`: the first component is the worktree ID. Like the main
// @upstream-comment 131
// /// gitdir, a linked worktree's gitdir only reports the files that describe its state; the
// @upstream-comment 132
// /// rest is Git's (and our own) scratch space. Even read-only queries write there
// @upstream-comment 133
// /// (fsmonitor cookies, temporary indexes, reflogs), and reporting those would schedule
// @upstream-comment 134
// /// another query.
// @upstream-comment 135
// /// Directories below `.git/worktrees` that need a watch: the worktree entries and their refs.
// @upstream-comment 136
// /// `Some(true)` for interesting VCS metadata, `Some(false)` for other `.git`
// @upstream-comment 137
// /// internals, `None` outside `.git`.
// @upstream-comment 138
// // `refs` and `worktrees` are directories whose creation is itself a
// @upstream-comment 139
// // registration event (`git init`, the first `git worktree add`);
// @upstream-comment 140
// // they must surface even though the depth below them is handled
// @upstream-comment 141
// // separately.
// @upstream-comment 142
// // Linked-worktree gitdirs: a worktree added or removed below
// @upstream-comment 143
// // the project writes its HEAD here.
// @upstream-comment 144
// // The `.git` path itself: a linked worktree's `.git` is a plain
// @upstream-comment 145
// // file (gitfile), and it is the only marker a new worktree writes
// @upstream-comment 146
// // inside its own directory.
// @upstream-comment 147
// /// Whether a directory deserves its own watch in per-directory mode: not
// @upstream-comment 148
// /// explicitly excluded; inside `.git` only metadata needed by VCS and
// @upstream-comment 149
// /// repository-level ignore rules is watched.
// @upstream-comment 150
// /// Fast path when `dir`'s parent directory is already known to be watchable.
// @upstream-comment 151
// /// Files found before a new directory gained its watch need the same
// @upstream-comment 152
// /// index-only routing as ignored paths reported by the OS.
// @upstream-comment 153
// // Windows also reports a directory modification when Git creates or removes a lock.
// @upstream-comment 154
// // The entries carry the actual changes, including edits to a linked worktree's gitfile.
// @upstream-comment 155
// /// The coalesced, filtered batch plus the directories whose ignore rules
// @upstream-comment 156
// /// changed (their cached matchers have been rebuilt already).
// @upstream-comment 157
// // Rebuild ignore rules first, so files in the same batch are filtered
// @upstream-comment 158
// // by the new rules regardless of path order.
// @upstream-comment 159
// // A directory that appeared or vanished takes its cached rules with it.
// @upstream-comment 160
// // FSEvents coalesces history into one event with both "created" and
// @upstream-comment 161
// // "removed" flags, so a transient path may well be a real deletion of
// @upstream-comment 162
// // something the consumer knows; reporting an unknown path as removed
// @upstream-comment 163
// // is harmless, missing a deletion is not.
// @upstream-comment 164
// // Directories that match an exclude / gitignore rule themselves
// @upstream-comment 165
// // still report their own create / remove / modify — the tree
// @upstream-comment 166
// // needs to see `target/` or `node_modules/` appear (marked
// @upstream-comment 167
// // excluded/ignored) instead of silently swallowing the events
// @upstream-comment 168
// // `client install` produces.
// @upstream-comment 169
// // A removed path has no metadata to tell file from directory;
// @upstream-comment 170
// // let it through on the off chance it is the excluded directory
// @upstream-comment 171
// // itself — reporting one extra file removal is harmless.
// @upstream-comment 172
// // Only a file appearing or going changes what the folder lists.
// @upstream-comment 173
// // Also report the directory itself for subtree arrivals/removals.
// @upstream-comment 174
// /// Evidence for the bounded queue (issue #3936): 100,000 notifications over 1,000
// @upstream-comment 175
// /// distinct paths, measured before (one raw event each) and after (one change per path).
// @upstream-comment 176
// /// `cargo test -p ide-vfs --release --lib -- --ignored --nocapture storm_coalescing_numbers`
// @upstream-comment 177
// // One entry per path: a repeat of the same change never grows the queue.
// @upstream-comment 178
// // ReadDirectoryChangesW reports ordinary Windows writes as Modify(Any).
// @upstream-comment 179
// // create → modify → modify → remove resolves to the final state of the path;
// @upstream-comment 180
// // the event stream is lossless for every consumer that sees that final state.
// @upstream-comment 181
// // Path equality merges the spellings; one final state is all any consumer can see.
// @upstream-comment 182
// // The macOS FSEvents rename (no peer), and whole-event kinds the batch handles.
// @upstream-comment 183
// // A `Both` rename missing its second endpoint (some inotify backends).
// @upstream-comment 184
// // All three-event histories, with both present and absent final state.
// @upstream-comment 185
// // Each event is repeated to exercise coalescing after transitions.
// @upstream-comment 186
// /// Delivers a whole debounce window without depending on OS scheduling.
// @upstream-comment 187
// /// What FSEvents delivers when a file is deleted: its coalesced history flags as
// @upstream-comment 188
// /// create, remove, then modify events, all for a path that no longer exists.
// @upstream-comment 189
// /// Excluded contents remain pruned; ignored contents go only to the index.
// @upstream-comment 190
// // The ignored / excluded directory itself is reported.
// @upstream-comment 191
// // Ignored contents, including files below ignored folders, stay apart
// @upstream-comment 192
// // from normal worktree events. Explicitly excluded contents stay absent.
// @upstream-comment 193
// // An ignored file's edit and removal reach the index too (nothing else changes).
// @upstream-comment 194
// // A removed path can't tell file from folder: it goes out as a removal, as before.
// @upstream-comment 195
// // Sibling files in unignored directories still come through.
// @upstream-comment 196
// // Removing the ignored / excluded directory reports the directory.
// @upstream-comment 197
// // The `.git` path itself: a repo dir, or a linked worktree's gitfile.
// @upstream-comment 198
// // Linked-worktree gitdir metadata below the main repository.
// @upstream-comment 199
// // Scratch files Git and the IDE write during read-only queries.
// @upstream-comment 200
// // The depth-1 directories themselves: `git init` or the first
// @upstream-comment 201
// // `git worktree add` creates them in an already-watched gitdir.
// @upstream-comment 202
// // The nested .gitignore changes in the same batch as files it governs;
// @upstream-comment 203
// // `pkg/.gitignore` sorts after `pkg/-x.tmp`, so order must not matter.
// @upstream-comment 204
// // .git/info/exclude is not reported but rebuilds the repository rules.
// @upstream-comment 205
// // Linked-worktree gitdirs are watched so worktrees added below the
// @upstream-comment 206
// // project while it is open are discovered.
// @upstream-comment 207
// // Excludes are replaced in place (Watcher::set_excludes).
// @upstream-comment 208
// // root, src, src/a, lib, lib/out, .git, .git/refs, .git/refs/heads
// @upstream-comment 209
// // A new directory tree created in one go: its contents are reported
// @upstream-comment 210
// // even when written before the watch on it was registered.
// @upstream-comment 211
// // ...and later writes inside it are seen through the new watches.
// @upstream-comment 212
// // Un-ignoring lib/out keeps its existing filename watch.
// @upstream-comment 213
// // Removed directories drop their watches. Only checked with inotify:
// @upstream-comment 214
// // FSEvents (where this mode is not the default) sometimes drops the
// @upstream-comment 215
// // removal of a directory that is itself a watch root.
// @upstream-comment 216
// // root and every d*, but not node_modules
// @upstream-comment 217
// // The worktree's gitfile is written before any watch on the worktree
// @upstream-comment 218
// // directory could register it — the same window a real
// @upstream-comment 219
// // `git worktree add` runs into.
// @upstream-comment 220
// // Registering the worktree in the main gitdir surfaces as VCS metadata
// @upstream-comment 221
// // (the deepest directory itself may be created before its parent gains
// @upstream-comment 222
// // a watch, so `.git/worktrees` is the event that reliably fires)...
// @upstream-comment 223
// // ...and the registered gitdir gains a watch, so writes inside it are
// @upstream-comment 224
// // seen even though nothing reported the directory itself.
// @upstream-comment 225
// /// inotify that accepts `ALLOWED` watches and then runs out (`ENOSPC`, which
// @upstream-comment 226
// /// notify reports as `MaxFilesWatch`), and can't read directories named
// @upstream-comment 227
// /// `locked`. It reports no events, so only polling sees changes.
// @upstream-comment 228
// // Rule changes reclassify filenames without dropping ignored watches.
// @upstream-comment 229
// // Only the subtree arrival is delivered; its existing files
// @upstream-comment 230
// // predate their watches and must be discovered by the scan.
// @upstream-comment 231
// // A directory-only ignore must still match after metadata is gone.
// @upstream-comment 232
// // On the last of its 4 directories, and on the root: either way part
// @upstream-comment 233
// // of the tree would go unwatched, so the caller polls it instead.
// @upstream-comment 234
// // root, a, c
// @upstream-comment 235
// // Runs out while the rest of the tree is watched in the background.
// @upstream-comment 236
// // root, a, c: started with the last watch the OS had.
// @upstream-comment 237
// // Written before polling took over, so the poller never reports it.
// @upstream-comment 238
// // root, a, c, new, new/inner
// @upstream-comment 239
// /// The fallback used when the OS watcher cannot start.
// @upstream-comment 240
// // root, src, src/a
// @upstream-comment 241
// // Folders whose entries changed aren't reported as modified, as with inotify.
// @upstream-comment 242
// // Later writes inside a new folder are seen through its own poll.
// @upstream-comment 243
// /// #1915: a watch refused mid-tree must not stay silent — the limit is
// @upstream-comment 244
// /// reported through `unwatched_reason` so the UI can warn like the
// @upstream-comment 245
// /// polling fallback does.
// @upstream-comment 246
// // Past startup: a limit hit while the project opens fails the start instead.
// END UPSTREAM COMMENT AUDIT
