// Preserved comments from crates/ide-vcs/src/lib.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module vcsrepo

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Git integration. Reads (status, diff, blame, log) use gitoxide in-process;
// @upstream-comment 2
// //! writes (commit, checkout, push/pull, stash, merge) shell out to `git` so
// @upstream-comment 3
// //! hooks, credentials and signing behave exactly as on the command line.
// @upstream-comment 4
// /// Staged change, if any.
// @upstream-comment 5
// /// Unstaged (working tree) change, if any.
// @upstream-comment 6
// /// `None` when HEAD is detached.
// @upstream-comment 7
// /// The upstream as configured on the current branch, even before its tracking ref is fetched.
// @upstream-comment 8
// /// Outgoing commits to the default Push destination, when it has a local tracking ref.
// @upstream-comment 9
// /// Merge / rebase / cherry-pick in progress.
// @upstream-comment 10
// /// Full local tracking ref, which may use a custom fetch refspec.
// @upstream-comment 11
// /// Line-level change against HEAD for editor gutter markers (0-based lines).
// @upstream-comment 12
// /// Lines in the current text (0 for pure deletions).
// @upstream-comment 13
// /// Original text of the hunk, for the inline diff popup / rollback.
// @upstream-comment 14
// /// The file blamed for this line when it had another path in the attributed commit.
// @upstream-comment 15
// /// History for Selection: the commits that changed a block of lines, newest first.
// @upstream-comment 16
// /// The selected lines in HEAD (0-based, inclusive); None when none of them is committed.
// @upstream-comment 17
// /// Those lines as HEAD has them, each ending with `\n`; None from servers that predate it.
// @upstream-comment 18
// /// The commit and line range used by every query in one selection history tab.
// @upstream-comment 19
// /// The revision list and its eagerly loaded diffs. `diffs` holds the first revisions
// @upstream-comment 20
// /// (all of them for small selections or short histories); `rest` holds the headers of
// @upstream-comment 21
// /// any remaining revisions, whose diffs load on navigation.
// @upstream-comment 22
// /// The selected lines as HEAD has them, each ending with `\n`.
// @upstream-comment 23
// /// Line ranges `git log -L` followed in this commit, so its diff can be read starting
// @upstream-comment 24
// /// here instead of re-walking from the anchor; empty for diff-less commits (merges),
// @upstream-comment 25
// /// None when the path cannot be passed back to Git (not UTF-8).
// @upstream-comment 26
// /// Where a selection history row's diff comes from: the line ranges `git log -L` followed
// @upstream-comment 27
// /// in that commit, so its diff can be read starting there instead of walking down from the
// @upstream-comment 28
// /// anchor.
// @upstream-comment 29
// /// The ranges in this commit; empty when Git shows the commit without a diff (a merge).
// @upstream-comment 30
// /// None when they cannot be passed back to Git (a path that is not UTF-8).
// @upstream-comment 31
// /// Lines `start..=end` (1-based) of `path` (repository-relative) in a commit.
// @upstream-comment 32
// /// A commit that changed the block, with the block in its first parent and in it.
// @upstream-comment 33
// /// Repository-relative path of the file in this commit (before a later rename).
// @upstream-comment 34
// /// The block before the commit; empty when the commit added it.
// @upstream-comment 35
// /// 0-based first line of the block before and after the commit.
// @upstream-comment 36
// /// Connections in the filtered graph; never use these as revision/diff parents.
// @upstream-comment 37
// /// Repository-relative filename at this revision in rename-following history.
// @upstream-comment 38
// /// Newest committer time at or after this row if newer than the row's commit.
// @upstream-comment 39
// /// Reachability from HEAD, computed independently of the visible filters.
// @upstream-comment 40
// /// Committer time (Log › View Options › Commit Timestamp).
// @upstream-comment 41
// /// Legacy alias of `graph_dashed`, indexed by displayed parents.
// @upstream-comment 42
// /// Git's verification code: G/U good, B bad, E error, N unsigned, X/Y expired, R revoked.
// @upstream-comment 43
// /// Order of the Git Log (Graph Options › Sort).
// @upstream-comment 44
// /// `--topo-order`: lines of history are not intermixed.
// @upstream-comment 45
// /// `--date-order`: commit time, but never a parent before its children.
// @upstream-comment 46
// // Topological grouping with incoming merge parents visited before the main line.
// @upstream-comment 47
// /// Jump directly to an indexed window containing this commit (50 rows of context).
// @upstream-comment 48
// /// File history follows renames; structure filters retain fixed paths.
// @upstream-comment 49
// /// A revision range such as `@{u}..HEAD` (commits reachable from the right side but
// @upstream-comment 50
// /// not the left). Takes precedence over `branch`.
// @upstream-comment 51
// /// Additional ranges unioned with each other and with selected branches.
// @upstream-comment 52
// /// `text` is a regular expression (Log filter `.*`).
// @upstream-comment 53
// /// `text` matches case-sensitively (Log filter `Cc`).
// @upstream-comment 54
// /// More starting revisions next to `branch` (Log Branch filter with several branches).
// @upstream-comment 55
// /// More author needles next to `author`; a commit matches any of them (Log User filter).
// @upstream-comment 56
// /// Follow only the first parent of merges (`--first-parent`).
// @upstream-comment 57
// /// Leave out merge commits (`--no-merges`); their children link to their parents.
// @upstream-comment 58
// /// Committer time bounds (epoch ms; `since` inclusive, `until` exclusive). Parents
// @upstream-comment 59
// /// outside the range are rewritten to their nearest shown ancestors (or dropped when
// @upstream-comment 60
// /// older), so the graph stays connected.
// @upstream-comment 61
// /// Inclusive refresh boundary. Clients join only verified linear prefixes.
// @upstream-comment 62
// /// Tip commit id.
// @upstream-comment 63
// /// What Update Selected did to one local branch.
// @upstream-comment 64
// /// Diverged from its upstream: left as it is.
// @upstream-comment 65
// /// Why it failed.
// @upstream-comment 66
// /// Linked worktree where the update was attempted.
// @upstream-comment 67
// /// Commit Options (IDEA's commit options popup).
// @upstream-comment 68
// /// Amend this older commit instead of HEAD, with the history snapshot selected in the UI.
// @upstream-comment 69
// /// `--author`, e.g. `Name <mail@example.com>`; `None` or blank uses the configured user.
// @upstream-comment 70
// /// Explicit Git author date, e.g. an ISO 8601 timestamp with a time zone.
// @upstream-comment 71
// /// False skips the pre-commit and commit-msg hooks (`--no-verify`).
// @upstream-comment 72
// /// Files committed with only some of their changes (IDEA's partial commit). They are
// @upstream-comment 73
// /// committed through a temporary index, so neither the working tree nor the other
// @upstream-comment 74
// /// entries of the index change; afterwards their index entries match the new commit.
// @upstream-comment 75
// /// Files committed with their working-tree content, staged or not.
// @upstream-comment 76
// /// Staged files left out of the commit; they stay staged afterwards.
// @upstream-comment 77
// /// Remote-tracking branch names protected from history rewrites.
// @upstream-comment 78
// /// A file of a partial commit: which of its changes against HEAD to commit.
// @upstream-comment 79
// /// The hunks to commit, as [`diff_hunks`] of the HEAD and on-disk texts reports them.
// @upstream-comment 80
// /// Hunks whose added and removed lines have individual inclusion.
// @upstream-comment 81
// /// Before-commit edits against the exact text selected by these hunks.
// @upstream-comment 82
// /// LF version of the selected text before running the language server.
// @upstream-comment 83
// /// The normalised texts that the user selected from, used to detect stale selections.
// @upstream-comment 84
// /// Included deletions and additions, 0-based offsets within their respective sides.
// @upstream-comment 85
// /// A hunk identified by its line ranges (0-based), see [`LineHunk`].
// @upstream-comment 86
// /// Set when the entry is a symbolic link (git mode `120000`); only revision diffs fill it.
// @upstream-comment 87
// /// What a symbolic link in a revision points to, resolved inside that revision's tree.
// @upstream-comment 88
// /// Dangling, outside the repository (absolute or above its root), or a link loop.
// @upstream-comment 89
// /// Added and deleted lines of one file between two revisions (`git diff --numstat`).
// @upstream-comment 90
// /// A rename keeps the counts of the content change; a pure rename is `0`/`0`.
// @upstream-comment 91
// /// Path after the change (the only path, when the file was not renamed).
// @upstream-comment 92
// /// A file changed across several commits: its content at `before` ↔ at `after`.
// @upstream-comment 93
// /// Repository-relative path after the change (before it, for a deletion).
// @upstream-comment 94
// /// Path at `before`, for a rename.
// @upstream-comment 95
// /// Commit holding the old content; `None` when the file was added.
// @upstream-comment 96
// /// Commit holding the new content; `None` when the file was deleted.
// @upstream-comment 97
// /// Set when the entry is a symbolic link, resolved at `after` (`before`, for a deletion).
// @upstream-comment 98
// /// The stash commit; its changes are those against `base`.
// @upstream-comment 99
// /// The commit the stash was made on (the stash commit's first parent).
// @upstream-comment 100
// /// The stash's third parent, when untracked files were included.
// @upstream-comment 101
// /// Applying or popping a stash can leave the working tree with conflicts.
// @upstream-comment 102
// /// The entry's position when the operation started.
// @upstream-comment 103
// /// Push dialog › Push tags: every tag, or only annotated tags on the pushed commits.
// @upstream-comment 104
// /// Options of [`Repo::push_branch_to`]: which commits to push and where to.
// @upstream-comment 105
// /// Push only up to this commit of the branch (`None`: the whole branch).
// @upstream-comment 106
// /// Remote branch name (`None` keeps the upstream's / the local name).
// @upstream-comment 107
// /// Remote to push to (`None` keeps the upstream's / the default remote).
// @upstream-comment 108
// /// `git push --force-with-lease`.
// @upstream-comment 109
// /// `git push --force` (Force push anyway after a rejected force-with-lease push).
// @upstream-comment 110
// /// Record the target as the branch's upstream even when it already has one.
// @upstream-comment 111
// /// Skip the pre-push hook (`--no-verify`).
// @upstream-comment 112
// /// Options of [`Repo::push_with`]: the Push dialog's choices for the current branch.
// @upstream-comment 113
// /// `git push --force-with-lease`.
// @upstream-comment 114
// /// `git push --force` (Force push anyway after a rejected force-with-lease push).
// @upstream-comment 115
// /// Push to the branch's remote under the same name and record it as upstream.
// @upstream-comment 116
// /// Push tags too.
// @upstream-comment 117
// /// Skip the pre-push hook (`--no-verify`).
// @upstream-comment 118
// /// What an interactive rebase does with one commit.
// @upstream-comment 119
// /// Pick with a new message ([`RebaseEntry::message`]).
// @upstream-comment 120
// /// Stop after applying, to amend it (Stop to Edit).
// @upstream-comment 121
// /// Meld into the previous commit, combining the messages.
// @upstream-comment 122
// /// Meld into the previous commit, keeping the previous message.
// @upstream-comment 123
// /// One line of an interactive rebase plan.
// @upstream-comment 124
// /// New message for a reword, or for the result of a squash group (set on its last line).
// @upstream-comment 125
// /// `git reset` modes offered by Reset Current Branch to Here.
// @upstream-comment 126
// /// A change list on the shelf.
// @upstream-comment 127
// /// Folder name under the shelf directory.
// @upstream-comment 128
// /// Branch checked out when the changes were shelved.
// @upstream-comment 129
// /// Path base of the patch: the owning repository or a common directory for multiple repositories.
// @upstream-comment 130
// /// Paths relative to the patch base.
// @upstream-comment 131
// /// One file of a patch (Apply Patch preview).
// @upstream-comment 132
// /// Path relative to the repository root (after the change).
// @upstream-comment 133
// /// Applies cleanly to the working tree (otherwise a 3-way merge is attempted).
// @upstream-comment 134
// /// Repository-relative paths changed without conflicts.
// @upstream-comment 135
// /// Repository-relative paths left with conflicts (index stages for the merge UI).
// @upstream-comment 136
// /// How Checkout treats local changes that the switch would overwrite (IDEA's Smart
// @upstream-comment 137
// /// Checkout dialog).
// @upstream-comment 138
// /// Fail with [`CheckoutOutcome::LocalChanges`] and change nothing.
// @upstream-comment 139
// /// Stash local changes, switch, and restore them (conflicts are left to resolve).
// @upstream-comment 140
// /// Discard the local changes in the way (`git switch --discard-changes`).
// @upstream-comment 141
// /// Checking out remote `origin/x` while local `x` has commits `origin/x` lacks.
// @upstream-comment 142
// /// Rebase local `x` onto `origin/x` (IDEA "Rebase onto Remote").
// @upstream-comment 143
// /// Reset local `x` to `origin/x` (IDEA "Drop Local Commits").
// @upstream-comment 144
// /// Required when checking out a remote branch whose local namesake is ahead of it.
// @upstream-comment 145
// /// Check the branch out even though another worktree has it checked out.
// @upstream-comment 146
// /// Result of [`Repo::checkout_with`].
// @upstream-comment 147
// /// These local changes (repository-relative paths) would be overwritten.
// @upstream-comment 148
// /// These untracked files (repository-relative paths) would be overwritten by the
// @upstream-comment 149
// /// checkout; with `removed`, they would be removed by it (tracked here, absent
// @upstream-comment 150
// /// from the target).
// @upstream-comment 151
// /// Local branch `local` has commits that remote branch `remote` does not.
// @upstream-comment 152
// /// Switched, but restoring the local changes (Smart Checkout) or the rebase stopped
// @upstream-comment 153
// /// on conflicts in these files.
// @upstream-comment 154
// /// Switched, but the saved changes could not be restored.
// @upstream-comment 155
// /// Git refused: `branch` is checked out in the linked worktree at `path`. Nothing
// @upstream-comment 156
// /// changed; the branch can be worked on there.
// @upstream-comment 157
// /// HEAD before and after a history rewrite, for its Undo.
// @upstream-comment 158
// /// The branch tip before and after creation, used to roll back a partially successful operation.
// @upstream-comment 159
// /// Present once the branch was created, even if restoring local changes needs attention.
// @upstream-comment 160
// /// Branch and tip confirmed in the UI before editing history.
// @upstream-comment 161
// /// The refs shown before checking out and rebasing a branch onto the current branch.
// @upstream-comment 162
// /// A deleted local branch, enough to restore it (IDEA's "Restore" notification action).
// @upstream-comment 163
// /// The commit the branch pointed at.
// @upstream-comment 164
// /// Its upstream (`origin/x`), restored with it.
// @upstream-comment 165
// /// Configured remote and source branch, if the upstream is remote.
// @upstream-comment 166
// /// Tip that Git compared the deleted branch with when deciding it was unmerged.
// @upstream-comment 167
// /// Git required a force delete because the branch was not fully merged.
// @upstream-comment 168
// /// A deleted tag, enough to restore it (Restore in the tag-deleted notification).
// @upstream-comment 169
// /// What the tag pointed at: its tag object (annotated tags) or commit.
// @upstream-comment 170
// /// Who stands on each side of the conflicts of the operation in progress (merge editor
// @upstream-comment 171
// /// titles, as IDEA labels them).
// @upstream-comment 172
// /// `merge`, `rebase`, `cherry-pick`, `revert`…; `None` outside an operation.
// @upstream-comment 173
// /// Git's "ours" is not the user's work: during a rebase stage 2 holds the commits
// @upstream-comment 174
// /// rebased onto and stage 3 the user's commit being replayed. [`MergeVersions`] is
// @upstream-comment 175
// /// already swapped; conflict markers in the file are not.
// @upstream-comment 176
// /// The current branch (for a rebase: the branch being rebased).
// @upstream-comment 177
// /// Short id of the commit being applied (REBASE_HEAD, CHERRY_PICK_HEAD, REVERT_HEAD)
// @upstream-comment 178
// /// or merged (MERGE_HEAD).
// @upstream-comment 179
// /// The other branch: the one being merged, or the one rebased onto.
// @upstream-comment 180
// /// Which version the user accepts, relative to the merge editor's labels.
// @upstream-comment 181
// /// The versions of a conflicted file as the merge editor shows them.
// @upstream-comment 182
// /// Binary versions are available for whole-file acceptance, without decoding their data.
// @upstream-comment 183
// /// The user's side ("Accept Yours"): git's stage 2, or stage 3 when `sides.reversed`.
// @upstream-comment 184
// /// Three-way merge of the versions above: non-conflicting changes merged, each
// @upstream-comment 185
// /// conflict left as a diff3 block (yours / base / theirs). `None` when a side is
// @upstream-comment 186
// /// missing (deleted on one side).
// @upstream-comment 187
// /// User change lists of a project and which list each changed file belongs to.
// @upstream-comment 188
// /// Id of the active list (receives new changes).
// @upstream-comment 189
// /// Project-relative path → list id. Files not listed belong to the active list.
// @upstream-comment 190
// /// Clones `url` into `dest` (which must not exist or be empty), streaming progress.
// @upstream-comment 191
// /// `depth` creates a shallow clone containing at most that many commits.
// @upstream-comment 192
// // Cloning must not inherit an enclosing project's executable Git settings.
// @upstream-comment 193
// // No repository's config applies in that empty folder, so the user's git runs as it is.
// @upstream-comment 194
// /// Creates an empty repository in `dir` (`git init`).
// @upstream-comment 195
// // `git init` runs nothing a repository config names, so the configured git runs as it is.
// @upstream-comment 196
// /// Line hunks of `new_text` against `old_text` (CRLF-normalised, Histogram diff), in the
// @upstream-comment 197
// /// order [`build_partial_patch`] indexes them.
// @upstream-comment 198
// /// An open git repository (worktree). Cheap to keep around; all reads re-check the
// @upstream-comment 199
// /// on-disk state, so it never needs to be reopened after external changes.
// @upstream-comment 200
// /// Working-tree status from `git status` instead of gitoxide.
// @upstream-comment 201
// /// Set once the worktree or its git directory is no longer valid so callers stop retrying it.
// @upstream-comment 202
// /// Uses the project's Shelf for automatic preservation when configured by the host.
// @upstream-comment 203
// /// Restores this batch's pending Shelf after its repository commands have returned.
// @upstream-comment 204
// /// Discovers the repository containing `path`; `Ok(None)` when not under git. The
// @upstream-comment 205
// /// repository is in Restricted Mode until [`Repo::set_execution_allowed`] says otherwise.
// @upstream-comment 206
// /// The worktree root.
// @upstream-comment 207
// /// Whether this repository's worktree or git directory has been detected as missing/invalid.
// @upstream-comment 208
// /// git's own folders for this worktree: its git dir and the common one (they differ for a
// @upstream-comment 209
// /// linked worktree, whose `.git` file points into the main repository).
// @upstream-comment 210
// /// Untracked files with one of these names (or under such a folder) are not reported.
// @upstream-comment 211
// /// Read the working-tree status with `git status` rather than in process: for file systems
// @upstream-comment 212
// /// (encryption or protection layers) whose metadata only the system git reads correctly.
// @upstream-comment 213
// /// Staged (HEAD↔index) and unstaged (index↔worktree, incl. untracked) changes,
// @upstream-comment 214
// /// sorted by path. Conflicted files report `unstaged: Conflicted` and no staged kind.
// @upstream-comment 215
// /// Status of `paths` only (absolute; those outside the repository are ignored), for the
// @upstream-comment 216
// /// dirty-scope refresh after a watcher batch. An empty list is the full status.
// @upstream-comment 217
// // Restricted Mode reads this through git too: `cli::command` strips what the repository's
// @upstream-comment 218
// // config could run, and the status call empties its clean/process filters. The full
// @upstream-comment 219
// // gitoxide status it used to answer with walked the whole tree for one changed file.
// @upstream-comment 220
// /// Current branch (short name; `None` when detached) and HEAD commit, without
// @upstream-comment 221
// /// upstream tracking (cheap enough to call for every repository on each refresh).
// @upstream-comment 222
// /// Merge / rebase / cherry-pick… in progress (cheap: no ref walking).
// @upstream-comment 223
// /// Whether Git is running an interactive rebase in this worktree.
// @upstream-comment 224
// /// Content of `path` at `rev` (default HEAD); `None` if absent there.
// @upstream-comment 225
// /// `rev` may be any revision git understands, or `":"` / `":0"` for the index.
// @upstream-comment 226
// /// The file's git mode at `rev` as printed by git (`100644`, `100755`, `120000`…),
// @upstream-comment 227
// /// `None` when absent there. `rev` follows `file_at`'s rules, `WT` reads the worktree.
// @upstream-comment 228
// /// Raw revision bytes, for encoding detection when the working file is absent.
// @upstream-comment 229
// /// Stage selected decoded hunks, retaining the index encoding, BOM and line endings.
// @upstream-comment 230
// /// Hunks of `current_text` against HEAD (or the index when `against_index`).
// @upstream-comment 231
// ///
// @upstream-comment 232
// /// Deletions have `lines == 0` and `start` = the line of the current text that now
// @upstream-comment 233
// /// follows the removed block (equal to the line count when removed at the end).
// @upstream-comment 234
// /// Files absent from the base yield one `Added` hunk; ignored files, binary files and
// @upstream-comment 235
// /// paths outside the worktree yield no hunks.
// @upstream-comment 236
// /// One entry per line of the current text (`current_text`, or the file on disk).
// @upstream-comment 237
// /// Lines not yet committed carry an all-zero commit id and author "Not Committed Yet".
// @upstream-comment 238
// /// `revision` is the history to blame against (default `HEAD`); the merge view
// @upstream-comment 239
// /// blames each side pane on the branch it belongs to (e.g. `MERGE_HEAD`).
// @upstream-comment 240
// /// Adds `commit` to the list `blame.ignoreRevsFile` names, so annotate skips it; with none
// @upstream-comment 241
// /// configured, to `.git-blame-ignore-revs` at the worktree root, which the local config then names.
// @upstream-comment 242
// /// History for Selection: commits that changed `lines` (0-based, inclusive, of the
// @upstream-comment 243
// /// current text: `current_text`, or the file on disk), mapped to HEAD's lines first.
// @upstream-comment 244
// /// History for Selection summary: streams `git log -L` once, returning the initial diff
// @upstream-comment 245
// /// batch (or all diffs while within the inline byte budget) plus headers and spots for
// @upstream-comment 246
// /// any remaining revisions.
// @upstream-comment 247
// /// Diffs for up to four revisions starting at `index` from `anchor`.
// @upstream-comment 248
// /// Diffs for up to four revisions from their spots, each read starting at its own
// @upstream-comment 249
// /// commit: the same diffs as [`Self::block_history_revisions`] in constant time.
// @upstream-comment 250
// /// Commits newest-first in topological order (children before parents).
// @upstream-comment 251
// ///
// @upstream-comment 252
// /// `branch` is any revision; when absent, HEAD plus all local and remote branches are
// @upstream-comment 253
// /// walked. `path` limits to commits touching the path (file or directory), `author`
// @upstream-comment 254
// /// matches name or email and `text` the message (both case-insensitive substrings).
// @upstream-comment 255
// /// `skip`/`limit` paginate over the filtered result; `limit == 0` means no limit.
// @upstream-comment 256
// /// `refs` decorations are `HEAD`, branch names (`main`, `origin/main`) and `tag: <name>`.
// @upstream-comment 257
// /// Commits unique to `source` that have no equivalent on `target`; `None` if a ref is absent.
// @upstream-comment 258
// /// Enables the disposable, content-addressed log cache outside the worktree.
// @upstream-comment 259
// /// Reference names and peeled commit ids, including tags and detached HEAD.
// @upstream-comment 260
// /// Lists one immutable revision directory. Directory names end in `/`.
// @upstream-comment 261
// /// Files changed by `commit` relative to its first parent (renames detected).
// @upstream-comment 262
// /// Combined changes of several commits (oldest first): per file, before the first commit
// @upstream-comment 263
// /// that touched it ↔ after the last one (IDEA's multi-commit Git Log selection).
// @upstream-comment 264
// /// The combined changes of a selection whose display order can differ from history.
// @upstream-comment 265
// /// Local and remote branches; the current branch first, then most recent first.
// @upstream-comment 266
// /// Stash entries, newest (`stash@{0}`) first.
// @upstream-comment 267
// /// Working tree against a revision, optionally restricted to a file. Bounded and cancellable.
// @upstream-comment 268
// /// Unified diff of a file: index↔worktree (`staged == false`, untracked files diff
// @upstream-comment 269
// /// against /dev/null) or HEAD↔index (`staged == true`). Empty when unchanged.
// @upstream-comment 270
// /// `git config --get <key>` (all scopes); `None` when unset.
// @upstream-comment 271
// /// Reads a boolean in Git's own config syntax, including implicit true.
// @upstream-comment 272
// /// Sets `user.name` and `user.email` for commits: in this repository's config, or in the
// @upstream-comment 273
// /// user's global one (`global`).
// @upstream-comment 274
// // ---- writes (git CLI) ----
// @upstream-comment 275
// /// Restores the selected worktree files from the index.
// @upstream-comment 276
// /// Applies a unified-diff patch to the index (partial staging of hunks/lines).
// @upstream-comment 277
// /// Zero-context patches (see [`build_partial_patch`]) are accepted.
// @upstream-comment 278
// /// Stages a formatter's edits against the index text it started from.
// @upstream-comment 279
// /// Discards unstaged changes: tracked paths are restored from the index (staged
// @upstream-comment 280
// /// changes are kept), untracked files and directories are deleted. A submodule goes back
// @upstream-comment 281
// /// to the commit the index records, with its tracked files restored.
// @upstream-comment 282
// /// Commits the index; returns the new HEAD commit id. An empty message with
// @upstream-comment 283
// /// `amend` keeps the previous message.
// @upstream-comment 284
// /// Commits with the Commit Options popup's choices.
// @upstream-comment 285
// /// Appends the commit prepared during a failed earlier Amend.
// @upstream-comment 286
// /// The text a partial commit would put in the index, without changing it.
// @upstream-comment 287
// /// Included paths whose selected content contains CRLF without a Git line-ending policy.
// @upstream-comment 288
// /// Check the selected sources for large files, respecting this repo's Git LFS configuration.
// @upstream-comment 289
// /// What [`Repo::commit_with`] would commit with `options`, file by file, without
// @upstream-comment 290
// /// committing or touching the index: patches against HEAD, `max_bytes` in all.
// @upstream-comment 291
// /// Switches to `branch`. With `create`, creates it at HEAD. Without, a remote branch
// @upstream-comment 292
// /// (`origin/x`) gets a local tracking branch and any other revision is checked out
// @upstream-comment 293
// /// detached.
// @upstream-comment 294
// /// [`Repo::checkout`] as IDEA does it: local changes in the way are reported (or
// @upstream-comment 295
// /// stashed / discarded per `options.mode`), and a remote branch whose local namesake
// @upstream-comment 296
// /// is behind fast-forwards that branch, while one that is ahead is reported (or
// @upstream-comment 297
// /// rebased / reset per `options.diverged`).
// @upstream-comment 298
// /// Finds tracked local changes that may block a switch to `branch` without changing HEAD,
// @upstream-comment 299
// /// the index, or the worktree.
// @upstream-comment 300
// /// Creates branch `name` at `start` (default HEAD), optionally switching to it. A
// @upstream-comment 301
// /// remote-tracking start point (`origin/x`) becomes the new branch's upstream.
// @upstream-comment 302
// /// Creates a branch or moves its tip when overwrite is explicitly enabled.
// @upstream-comment 303
// /// Undo Commit: resets the current branch to the parent of `commit` (which must be
// @upstream-comment 304
// /// HEAD and not a merge) keeping its changes staged; undoing the initial commit
// @upstream-comment 305
// /// leaves an unborn branch. Returns the undone commit's message.
// @upstream-comment 306
// /// Edit Commit Message without touching the index or the working tree; returns HEAD
// @upstream-comment 307
// /// before and after.
// @upstream-comment 308
// /// Move selected file changes into a new commit immediately after the original.
// @upstream-comment 309
// /// Removes selected file changes from a commit, replaying later commits on the replacement.
// @upstream-comment 310
// /// Undoes a history rewrite: HEAD goes from `after` back to `before`, local changes kept.
// @upstream-comment 311
// /// Deletes a local branch (`git branch -d`, `-D` when `force`).
// @upstream-comment 312
// /// Deletes a local branch as IDEA does: without asking, force-deleting one that is not
// @upstream-comment 313
// /// fully merged (reported as `unmerged`), and returning what [`Repo::restore_branch`]
// @upstream-comment 314
// /// needs to undo it.
// @upstream-comment 315
// /// Deletes a local branch selected for cleanup with its remote branch.
// @upstream-comment 316
// /// Deletes a branch offered for cleanup after a merge, with a tip and HEAD ancestry check.
// @upstream-comment 317
// /// Recreates a deleted branch at its old tip, with its upstream.
// @upstream-comment 318
// /// Renames a local branch (`git branch -m`); its upstream configuration moves with it,
// @upstream-comment 319
// /// unless `unset_upstream` drops the tracking instead.
// @upstream-comment 320
// /// Merges `branch` into HEAD; local changes are stashed and restored around it. On
// @upstream-comment 321
// /// conflicts an error is returned and the repository is left mid-merge
// @upstream-comment 322
// /// (`branch_info().operation == Some("merge")`).
// @upstream-comment 323
// /// Rebases the current branch onto `onto`; local changes are stashed and restored.
// @upstream-comment 324
// /// Rebases the selected branch onto the original HEAD and leaves it checked out.
// @upstream-comment 325
// /// `paths` (absolute) stashes only those files; empty stashes the whole working tree.
// @upstream-comment 326
// /// `keep_index`: changes already staged stay in the index (and the working tree).
// @upstream-comment 327
// /// `reinstate_index`: also restore what was staged when the stash was made.
// @upstream-comment 328
// /// Creates and checks out `branch` at the commit the stash was made on, applies the
// @upstream-comment 329
// /// stash there (index included) and drops it.
// @upstream-comment 330
// /// Restores the selected entry. Pop and branch creation remove it only after a successful restore.
// @upstream-comment 331
// /// Removes `stash@{index}` without applying it.
// @upstream-comment 332
// /// Removes the selected stash, returning the position from which it was removed.
// @upstream-comment 333
// /// Removes the repository's stash reflog without changing the index or working files.
// @upstream-comment 334
// /// Deletes a branch on a remote (`git push <remote> --delete <branch>`); `branch` is the
// @upstream-comment 335
// /// remote-tracking name, e.g. `origin/feature`.
// @upstream-comment 336
// /// Network operations stream progress lines through `on_output`.
// @upstream-comment 337
// /// Fetches all remotes (pruning deleted branches).
// @upstream-comment 338
// /// Fetches the ancestors missing from a shallow checkout using Git's default fetch remote.
// @upstream-comment 339
// /// Update Project: pulls the upstream by merge or rebase. Local changes are stashed
// @upstream-comment 340
// /// and restored; the merge mode fast-forwards when possible whatever `pull.ff` says.
// @upstream-comment 341
// /// Pushes the current branch. `set_upstream` pushes to the branch's remote (or
// @upstream-comment 342
// /// `origin`) under the same name and records it as upstream.
// @upstream-comment 343
// /// [`Repo::push`] that also pushes tags (Push dialog › Push tags).
// @upstream-comment 344
// /// Pushes the current branch with the Push dialog's options.
// @upstream-comment 345
// /// Pushes the exact source and destination chosen in the Push dialog.
// @upstream-comment 346
// /// Repeats a rejected push with the exact lease reviewed in the dialog.
// @upstream-comment 347
// /// Whether the repository has an executable hook `name` (e.g. `pre-push`), wherever
// @upstream-comment 348
// /// `core.hooksPath` puts it: the Push dialog then offers to skip it.
// @upstream-comment 349
// /// Pushes a local branch, or its history up to `revision`, to its upstream (Git Log
// @upstream-comment 350
// /// › Push…, Push All up to Here).
// @upstream-comment 351
// /// [`Repo::push_branch`] to remote branch `target` (None keeps the upstream's name)
// @upstream-comment 352
// /// and/or remote `remote` (None keeps the upstream's remote). The Push dialog's
// @upstream-comment 353
// /// editable target and remote picker.
// @upstream-comment 354
// /// Update Project › Reset to the Remote Branch: the current branch is moved to its
// @upstream-comment 355
// /// freshly fetched tracked branch; local commits are dropped, local changes kept.
// @upstream-comment 356
// /// Fast-forwards the requested branches to their upstreams, including branches
// @upstream-comment 357
// /// checked out in a linked worktree. Fetches each remote once.
// @upstream-comment 358
// // ---- in-progress operations, history rewriting, tags ----
// @upstream-comment 359
// /// Continues the merge / rebase / cherry-pick / revert in progress; fails while
// @upstream-comment 360
// /// conflicts are unresolved.
// @upstream-comment 361
// /// Stage and Retry: stages the changes of tracked files, then continues.
// @upstream-comment 362
// /// Continues the operation and reports the number of empty picks handled during it.
// @upstream-comment 363
// /// Finishes the merge reviewed in the conflict resolver, using its prepared message.
// @upstream-comment 364
// /// Aborts the operation in progress if it matches the operation the caller confirmed.
// @upstream-comment 365
// /// Skips the current commit of a rebase / cherry-pick / revert.
// @upstream-comment 366
// /// Skips the current step and handles empty picks later in the sequence.
// @upstream-comment 367
// /// Cherry-picks `commits` in order (oldest first). Stops mid-way on conflicts.
// @upstream-comment 368
// /// [`Repo::cherry_pick`]; `record_origin` adds "(cherry picked from commit …)" (`-x`).
// @upstream-comment 369
// /// Cherry-picks oldest first, adding Git's origin line to the specified commits.
// @upstream-comment 370
// /// Cherry-picks oldest first and reports the number of empty picks handled.
// @upstream-comment 371
// /// Reverts `commits` in order (newest first) with git's default messages.
// @upstream-comment 372
// /// Interactive rebase of `base..HEAD` (`None`: from the root) following `entries`,
// @upstream-comment 373
// /// oldest first. Local changes are stashed and restored. Stops (leaving the rebase in
// @upstream-comment 374
// /// progress) on conflicts and at `Edit` entries.
// @upstream-comment 375
// /// Moves the current branch to `commit` (`git reset --<mode>`).
// @upstream-comment 376
// /// Creates tag `name` on `commit` (annotated when `message` is given).
// @upstream-comment 377
// /// Deletes a local tag, returning what [`Repo::restore_tag`] needs to undo it.
// @upstream-comment 378
// /// Recreates a deleted tag (annotated ones with their message).
// @upstream-comment 379
// /// Pushes one tag to `remote` (Push Tag › Push to …).
// @upstream-comment 380
// /// Deletes a tag on `remote` (Delete on Remote, after deleting it locally).
// @upstream-comment 381
// /// Deletes a locally removed tag on the configured remotes only at its original tip.
// @upstream-comment 382
// /// Files that differ between revisions `from` and `to`.
// @upstream-comment 383
// /// Added and deleted lines between `from` and `to`. `paths` limits the diff to those
// @upstream-comment 384
// /// repository-relative paths (both names of a rename); empty diffs every file.
// @upstream-comment 385
// /// Tracked files whose working-tree content differs from `rev`.
// @upstream-comment 386
// /// `(repo-relative path, added lines, deleted lines)` of the tracked files whose
// @upstream-comment 387
// /// working-tree content differs from `rev`.
// @upstream-comment 388
// // ---- patches and shelf ----
// @upstream-comment 389
// /// Patch of the local changes of `paths` against HEAD (untracked files included).
// @upstream-comment 390
// /// Patch of the selected sides of the index, with paths relative to the export base.
// @upstream-comment 391
// /// Patch of the changes made by `commits` (oldest first).
// @upstream-comment 392
// /// A binary-safe patch of the selected files between two revisions.
// @upstream-comment 393
// /// Applies a patch to the working tree, 3-way merging when it does not apply cleanly.
// @upstream-comment 394
// /// Applies the file sections with the selected destination paths.
// @upstream-comment 395
// /// Saves the changes of `paths` under `shelf_dir` and reverts them.
// @upstream-comment 396
// /// Who is on each side of the conflicts of the operation in progress.
// @upstream-comment 397
// /// Files with saved resolutions from an ongoing Git operation.
// @upstream-comment 398
// /// Restores the original conflict stages and worktree contents for resolved files.
// @upstream-comment 399
// /// Resolves each selected path using the chosen index stage, including its mode or deletion.
// @upstream-comment 400
// /// The versions of a conflicted file with the user's work as `ours`, as IDEA's merge
// @upstream-comment 401
// /// dialog shows them (sides swapped during a rebase).
// @upstream-comment 402
// /// For conflict resolution: (base, ours, theirs) versions of a conflicted file.
// @upstream-comment 403
// /// What git started on this thread may do, and which executable it is.
// @upstream-comment 404
// // `None`: nobody has decided yet. Git started now is restricted, and the first scope entered
// @upstream-comment 405
// // decides. The grant governs the git CLI only: gitoxide follows the repository's own flag.
// @upstream-comment 406
// /// The outermost scope decides; a scope inside it can only restrict.
// @upstream-comment 407
// /// The git executable of the repository whose scope this thread is in, when it may execute.
// @upstream-comment 408
// /// Runs `f` with `git` (a project's Path to Git executable; `None` for the default) as the git
// @upstream-comment 409
// /// executable of every [`Repo`] opened in it on this thread, and of [`init`]: for work on behalf
// @upstream-comment 410
// /// of a project that opens its own repositories. It grants no execution.
// @upstream-comment 411
// /// Whether git may run what the repository's config names (hooks, filters, the fsmonitor,
// @upstream-comment 412
// /// signature verifiers, a promisor) and use the configured git executable. A repository
// @upstream-comment 413
// /// starts without it: only a caller that knows the project is trusted grants it.
// @upstream-comment 414
// /// The git executable from this repository's project settings (`None` or empty: the default,
// @upstream-comment 415
// /// see [`set_default_git_executable`]). A relative path resolves against the worktree root.
// @upstream-comment 416
// /// Used only while execution is allowed.
// END UPSTREAM COMMENT AUDIT
