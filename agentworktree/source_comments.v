// Preserved comments from crates/ide-agent/src/worktree.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module agentworktree

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Task worktrees and the changes made in them.
// @upstream-comment 2
// /// The repository of `path`, free to execute: the host runs every agent command that
// @upstream-comment 3
// /// reaches a repository only in a trusted project.
// @upstream-comment 4
// /// The repositories of a project with nested ones (an own `.git` under the project root, not a
// @upstream-comment 5
// /// submodule), with the folder their files are named from: the root of the repository holding
// @upstream-comment 6
// /// `cwd`, else `cwd`. `None` when only the repository holding `cwd` (if any) is there.
// @upstream-comment 7
// /// Whether the project at `cwd` holds repositories nested in it: its changes are each one's.
// @upstream-comment 8
// /// The repositories a turn's files are in, and the folder those files are named from.
// @upstream-comment 9
// /// The project holds nested repositories: each one's `HEAD` is recorded on its own.
// @upstream-comment 10
// /// The innermost repository holding `path`.
// @upstream-comment 11
// /// `repo`'s `HEAD` as the turn `start` began.
// @upstream-comment 12
// /// `path` as a task in `base` names it, if it is not in a repository nested below `repo` (that
// @upstream-comment 13
// /// one lists it itself; to `repo` its folder is untracked).
// @upstream-comment 14
// /// The uncommitted changes in every repository of the project, against each one's `HEAD`.
// @upstream-comment 15
// // Match deletions too: find the owner by path components, not by opening the file.
// @upstream-comment 16
// // Display paths use slash separators and lossy Unicode (see nested_rel). If a checkout's
// @upstream-comment 17
// // name cannot round-trip from that representation, keep the full-read fallback.
// @upstream-comment 18
// /// The current branch (or commit when detached) and its commit.
// @upstream-comment 19
// /// `HEAD`'s commit in `cwd`, `None` outside a repository or before its first commit.
// @upstream-comment 20
// /// `git worktree add -b agent/<slug> <dir>/<slug> <base>`.
// @upstream-comment 21
// /// `git worktree remove --force -- <path>`. When git no longer recognizes the
// @upstream-comment 22
// /// worktree (a pruned registration, a moved repository, a deleted `.git` file)
// @upstream-comment 23
// /// it fails with "is not a working tree". A folder under `worktrees_dir` is still
// @upstream-comment 24
// /// ours, so it is removed directly to keep the task deletable (a stale
// @upstream-comment 25
// /// registration prunes later); anything else keeps git's error.
// @upstream-comment 26
// /// On Windows a folder can't be deleted while a process still has a file in it open
// @upstream-comment 27
// /// (os error 32): an agent's helper that outlived it, an antivirus scan, the search indexer.
// @upstream-comment 28
// /// Those let go within moments, so removing is retried for a few seconds.
// @upstream-comment 29
// /// Files under `cwd` that differ from `base` (untracked files included), with line counts.
// @upstream-comment 30
// /// Outside a repository there is nothing to compare against: no changes.
// @upstream-comment 31
// /// Files renamed since `rev`, by their new repository-relative path: the old path, as a deletion
// @upstream-comment 32
// /// to roll back along with the rename.
// @upstream-comment 33
// /// The commits from `base` (exclusive) to `head` (inclusive) in `cwd`, newest first, each
// @upstream-comment 34
// /// with the files it changed against its first parent and their line counts.
// @upstream-comment 35
// // A root commit has no parent to count lines against; its files still show.
// @upstream-comment 36
// /// Whether two paths name one file (a case-insensitive disk resolving both spellings).
// @upstream-comment 37
// /// The bytes of `path` (`Some(None)`: no file there), or `None` when it is there but can't be read.
// @upstream-comment 38
// /// Where a task works and what its changes are measured against.
// @upstream-comment 39
// /// A worktree of its own: everything since the commit it was created from, the agent's
// @upstream-comment 40
// /// own commits included.
// @upstream-comment 41
// /// The project's checkout, where the user works and commits too. `start` is the commit it
// @upstream-comment 42
// /// started from (`None` in a repository without commits, or an imported session).
// @upstream-comment 43
// /// The files the task changed, less those changed before it started and untouched since.
// @upstream-comment 44
// // What is uncommitted, as the Commit tool window lists it: commits made since the task
// @upstream-comment 45
// // started drop out.
// @upstream-comment 46
// // HEAD moved (a reset, a checkout, a pull): a file that is as it was when the task
// @upstream-comment 47
// // started is the user's doing, not the task's. Git compares tracked files, with its
// @upstream-comment 48
// // line-ending and other filters: the bytes on disk and in the commit differ under
// @upstream-comment 49
// // `core.autocrlf`.
// @upstream-comment 50
// // Untracked since (a mixed reset): git doesn't diff it, so compare the bytes,
// @upstream-comment 51
// // CRLF on disk matching LF committed.
// @upstream-comment 52
// /// The task's uncommitted changes and, for a worktree task, the commits made since it
// @upstream-comment 53
// /// started (newest first). Both read the same `HEAD`, so a commit landing between the two
// @upstream-comment 54
// /// reads cannot put a file in both lists.
// @upstream-comment 55
// // No commits yet: every file is new, as in `changes` for a local task.
// @upstream-comment 56
// /// The revision the task's changed files go back to on rollback, and are compared with:
// @upstream-comment 57
// /// the commit the task started from, or the current `HEAD` once the user committed on top
// @upstream-comment 58
// /// of it, so those commits stay. `None` while the repository has no commits.
// @upstream-comment 59
// // Each repository goes back to its own `HEAD`.
// @upstream-comment 60
// // A start commit git no longer knows (garbage-collected) can't be gone back to.
// @upstream-comment 61
// /// One side of an Accept (the task's worktree or the checkout): where its files really are, and
// @upstream-comment 62
// /// git's own folders for it.
// @upstream-comment 63
// /// Whether `rel` may be read or written here: it doesn't name git's metadata under any
// @upstream-comment 64
// /// spelling (case, trailing dots or spaces, stream suffixes, short names), stays in the tree
// @upstream-comment 65
// /// once links are followed, and isn't a link itself.
// @upstream-comment 66
// /// Copies the task's `changes` (against `base`) from the worktree `cwd` into the
// @upstream-comment 67
// /// local checkout `root`, uncommitted: the user reviews and commits them with the
// @upstream-comment 68
// /// VCS tools. Files the checkout changed itself are left alone and reported, so
// @upstream-comment 69
// /// accepting never destroys the user's own edits. Returns accepted and skipped paths.
// @upstream-comment 70
// // Change paths are repository-relative, and the task's project may be a folder inside it.
// @upstream-comment 71
// // Paths come from what the agent left in its worktree: neither side may lead into git's own
// @upstream-comment 72
// // files or out through a link.
// @upstream-comment 73
// // The task's version of one path of the checkout (`Some(None)`: absent there), or `None` when
// @upstream-comment 74
// // the checkout changed it itself.
// @upstream-comment 75
// // A file there that can't be read is the checkout's own: never written over.
// @upstream-comment 76
// // The checkout may hold the committed LF text with CRLF line ends (`core.autocrlf`).
// @upstream-comment 77
// // Puts `bytes` (`None`: nothing) at `rel` of the checkout.
// @upstream-comment 78
// // Brings one path of the checkout to the task's version, unless the checkout changed it itself.
// @upstream-comment 79
// // A case-only rename (`a.txt` → `A.txt`). Where the disk resolves both
// @upstream-comment 80
// // spellings to one file it is renamed in place and `apply` then refreshes
// @upstream-comment 81
// // the content. On a case-sensitive disk the two names are different files:
// @upstream-comment 82
// // both are checked before either changes — the old one must be the file the
// @upstream-comment 83
// // checkout had, the new one absent or already the task's — then the task's
// @upstream-comment 84
// // version lands at the new name before the old one goes.
// @upstream-comment 85
// // A rename also takes the file away from its old path (a case-only rename
// @upstream-comment 86
// // is handled above).
// @upstream-comment 87
// /// Size and modification time of a file, `None` once it is gone.
// @upstream-comment 88
// /// The files already changed in `cwd` against `HEAD`, stamped so later edits to them show.
// @upstream-comment 89
// // Paths and stamps only: no diff and no line counts, which read every untracked file
// @upstream-comment 90
// // and held up starting a task in a checkout with many of them.
// @upstream-comment 91
// /// The files whose state changed between two snapshots of a checkout: edited, new, deleted,
// @upstream-comment 92
// /// or back to as committed.
// @upstream-comment 93
// /// The changes among `changes` that the task made, when it records the files its turns
// @upstream-comment 94
// /// changed (`None`: every change counts).
// @upstream-comment 95
// /// Drops the changes that were there before the task and haven't been touched since.
// @upstream-comment 96
// /// Files larger than this that were changed before the task keep no copy: they can't be rolled back.
// @upstream-comment 97
// /// Copies the files in `before` (already changed in the checkout at `cwd` when the task started)
// @upstream-comment 98
// /// into `dir`, so rolling back the task's changes to them restores the user's own edits.
// @upstream-comment 99
// /// Whether anything was saved.
// @upstream-comment 100
// /// Rolls `change` back: to the copy saved when the task started when the file had changes
// @upstream-comment 101
// /// then (`before`, `saved` holding the copies), otherwise to `rev` (removed when `rev` lacks
// @upstream-comment 102
// /// it, or when there is no `rev`: the repository had no commits).
// @upstream-comment 103
// /// The files the task changed since it started, with what to put back. Fails, changing
// @upstream-comment 104
// /// nothing, when one can't be put back.
// @upstream-comment 105
// /// Writes `content` to `path`, or removes the file when there is none.
// @upstream-comment 106
// /// The bytes of the copy of `rel` saved in `dir`, if there is one.
// @upstream-comment 107
// /// The checkout as one of the task's turns started: what that turn's changes are compared with
// @upstream-comment 108
// /// and rolled back to. Recorded like the task's own start: `HEAD`, the files already changed,
// @upstream-comment 109
// /// and copies of those.
// @upstream-comment 110
// /// `HEAD` then (`None` outside a repository or before its first commit).
// @upstream-comment 111
// /// With nested repositories, each one's `HEAD` then, by its root.
// @upstream-comment 112
// /// The files already changed then, stamped.
// @upstream-comment 113
// /// The files among `before` with a copy in the task's turn folder.
// @upstream-comment 114
// /// The files that changed while the turn ran, recorded as it ended (`None` while it runs).
// @upstream-comment 115
// /// The copies are named by file and stamp, so the turns share them; the turn recorded
// @upstream-comment 116
// /// before that named them by file alone.
// @upstream-comment 117
// /// The name of the copy of `rel` as stamped `stamp`: the same while the file is unchanged.
// @upstream-comment 118
// /// The name of the copy saved of `rel` as the turn began.
// @upstream-comment 119
// /// Records the checkout at `cwd` as a turn starts, with copies of its changed files in `dir`.
// @upstream-comment 120
// /// A copy an earlier turn saved of a file unchanged since is used rather than made again, so
// @upstream-comment 121
// /// starting a turn copies little more than what the turn before it changed.
// @upstream-comment 122
// // As the turn's end is read, so the two compare.
// @upstream-comment 123
// // One that can't be copied is listed but can't be rolled back, as a large one.
// @upstream-comment 124
// /// Removes the copies in `dir` that none of `turns` uses any more.
// @upstream-comment 125
// /// A file to put back as it was.
// @upstream-comment 126
// /// Relative to the checkout, as the task names it.
// @upstream-comment 127
// /// `None`: there was no file.
// @upstream-comment 128
// /// The files among `rels` that differ from how they were as the turn `start` began, with what
// @upstream-comment 129
// /// to put back. Fails, changing nothing, when one can't be put back.
// @upstream-comment 130
// // A folder (a submodule, say) has nothing to put back.
// @upstream-comment 131
// // On a case-insensitive disk, `existing(&path)` can read a case-only rename's new name;
// @upstream-comment 132
// // keep the write so `put_back` deletes the new name and recreates the old one.
// @upstream-comment 133
// /// Writes what `rewind` or `plan_restore` planned, returning the files back to their saved
// @upstream-comment 134
// /// pre-task copy so `before` can be restamped.
// @upstream-comment 135
// // Removals first so a case-only rename on a case-insensitive disk ends at its old name.
// @upstream-comment 136
// /// The files that changed in `cwd` since the turn `start` began: in the working tree (as
// @upstream-comment 137
// /// `changed_between` sees them), and in the commits made since.
// @upstream-comment 138
// // Named from the base, as the working tree's files are.
// @upstream-comment 139
// /// The content of `rel` as the turn `start` began (`None`: no file), its copies in `dir`.
// @upstream-comment 140
// /// Added and removed lines from `old` to `new`; none for binary content.
// @upstream-comment 141
// /// The files among `changed` that differ from how they were as the turn `start` began.
// @upstream-comment 142
// // A folder (a submodule, say) or a file that can't be read has nothing to compare.
// @upstream-comment 143
// // Its start wasn't saved: listed, without counts.
// @upstream-comment 144
// /// The text of `path` as the turn `start` began, `None` when there was no file.
// @upstream-comment 145
// /// `path` relative to the repository at `root`, with `/` separators.
// @upstream-comment 146
// // Another spelling of the same place (a link, `/var` and `/private/var`); the file may be gone.
// @upstream-comment 147
// /// Puts `change` back as it was when the turn `start` began.
// @upstream-comment 148
// // With nested repositories, the file's own one.
// @upstream-comment 149
// /// A short ASCII branch-safe name from the task title.
// @upstream-comment 150
// // A sharing violation as Windows reports it (os error 32), a vanished folder, other errors.
// @upstream-comment 151
// // Hermetic line endings: a developer or CI runner with
// @upstream-comment 152
// // `core.autocrlf=true` would otherwise check the fixtures out as CRLF.
// @upstream-comment 153
// // Count real Git diff processes, not walks to discover the topology.
// @upstream-comment 154
// // A deleted file cannot be canonicalized, but still belongs to its innermost repo.
// @upstream-comment 155
// // Changes already in the checkout drop out until they are edited again.
// @upstream-comment 156
// // A second task with the same title gets its own worktree.
// @upstream-comment 157
// // A copy made again would replace this mark.
// @upstream-comment 158
// // The first turn keeps its own copy of the file changed since.
// @upstream-comment 159
// // Back as committed: nothing to keep a copy of, and the committed text is the start.
// @upstream-comment 160
// // Dropping the earlier turns drops the copies only they used.
// @upstream-comment 161
// // Nothing is uncommitted after the commits; editing a committed file brings it back.
// @upstream-comment 162
// // A pruned registration (the repository moved, `git worktree prune` ran).
// @upstream-comment 163
// // A deleted `.git` file in the worktree itself.
// @upstream-comment 164
// // A folder outside the worktrees directory is never deleted by hand.
// @upstream-comment 165
// // Hermetic line endings: a machine with `core.autocrlf=true` would check
// @upstream-comment 166
// // the fixtures and the worktree out as CRLF.
// @upstream-comment 167
// // The task's project is the repository's `app` folder.
// @upstream-comment 168
// // The checkout holds the committed text with CRLF line ends, as core.autocrlf leaves it.
// @upstream-comment 169
// // Written in the worktree under the name the checkout's `.git` folder also has.
// @upstream-comment 170
// // git's folder under another name inside the tree (`--separate-git-dir`).
// @upstream-comment 171
// /// A link the task left in its worktree, or a linked folder in the checkout: neither is followed.
// @upstream-comment 172
// // A folder link in the checkout (a junction on Windows, which needs no privilege).
// @upstream-comment 173
// // A file link in the worktree, where the platform lets this user create one.
// @upstream-comment 174
// // Accepting again changes nothing: the checkout already matches.
// @upstream-comment 175
// // The user's own edit survives; the other file comes over.
// END UPSTREAM COMMENT AUDIT
