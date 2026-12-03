// Preserved comments from crates/ide-vcs/src/write.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module vcswrite

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Operations delegated to the git CLI (all writes, plus blame and textual diffs).
// @upstream-comment 2
// /// Runs a path-taking git command with literal pathspecs, in as many invocations as
// @upstream-comment 3
// /// the platform's command-line limit needs (a large rollback would otherwise fail with
// @upstream-comment 4
// /// `os error 206` on Windows).
// @upstream-comment 5
// /// The annotate ignore list at the worktree root: git's conventional `blame.ignoreRevsFile`.
// @upstream-comment 6
// /// The file `blame.ignoreRevsFile` names, resolved from the worktree root as git does (it may not
// @upstream-comment 7
// /// exist). The value comes from the gitoxide config snapshot, which Restricted Mode still parses,
// @upstream-comment 8
// /// so resolving it starts no program.
// @upstream-comment 9
// /// Arguments for the file `blame.ignoreRevsFile` names, which git does not accept as an
// @upstream-comment 10
// /// absent file: with a value configured but missing from disk, `--no-ignore-revs-file`
// @upstream-comment 11
// /// clears it so annotate still works.
// @upstream-comment 12
// /// `existing` (an ignore list's text) with `commit` appended: lines keep their text and order, a
// @upstream-comment 13
// /// listed commit isn't repeated, and the result ends with a newline in the list's line ending.
// @upstream-comment 14
// /// Adds `commit` to the list `blame.ignoreRevsFile` names; with none configured, to
// @upstream-comment 15
// /// `.git-blame-ignore-revs` at the worktree root, which the local config then names.
// @upstream-comment 16
// // Restricted blame reads committed blobs only. Feeding working-tree bytes to
// @upstream-comment 17
// // Git's --contents path would run configured clean filters, so it blames the
// @upstream-comment 18
// // revision plain. Git learned to combine `--contents` with a revision in 2.41;
// @upstream-comment 19
// // older releases reject the pair (`fatal: cannot use --contents with final
// @upstream-comment 20
// // commit object name`) and take the same plain path — the edited lines are
// @upstream-comment 21
// // marked uncommitted below either way (issue #755).
// @upstream-comment 22
// // Defensive: always exactly one entry per line.
// @upstream-comment 23
// // Untracked: show the whole file as added.
// @upstream-comment 24
// // An intent-to-add entry stands in for an absent file, even though Git gives it an empty blob.
// @upstream-comment 25
// /// Paths with unresolved conflicts (index stages 1–3).
// @upstream-comment 26
// /// Rolls conflicted files back to HEAD (index and working tree), which also resolves
// @upstream-comment 27
// /// them; files absent from HEAD (added by the other side) are removed.
// @upstream-comment 28
// // `git restore --worktree` refuses unmerged paths: roll those back to HEAD first.
// @upstream-comment 29
// // A plain restore leaves a submodule alone. This one checks out the commit the index
// @upstream-comment 30
// // records there and restores its tracked files, keeping its untracked ones.
// @upstream-comment 31
// // `git clean` keeps ignored files and refuses paths outside the worktree.
// @upstream-comment 32
// // An explicitly named untracked file that clean skipped (e.g. ignored) is still removed.
// @upstream-comment 33
// // A commit concluding a merge brings back the local changes put aside for it.
// @upstream-comment 34
// /// Removes the temporary index however the partial commit ends.
// @upstream-comment 35
// /// Whether `options` commit something else than the index as it is.
// @upstream-comment 36
// /// Commits a selection of the changes through a copy of the index (`GIT_INDEX_FILE`):
// @upstream-comment 37
// /// see [`select_into`]. The working tree and the user's index are left alone
// @upstream-comment 38
// /// except that the committed files' entries end up matching the new commit, so changes
// @upstream-comment 39
// /// left out keep their staged state.
// @upstream-comment 40
// // The user's index still holds the partial files' previous entries: align them with
// @upstream-comment 41
// // the commit so the remaining changes show as unstaged, nothing as staged.
// @upstream-comment 42
// /// Fills `tmp`, a copy of the index, with what a commit of `options` holds: `exclude`
// @upstream-comment 43
// /// goes back to HEAD, `stage` takes its working-tree content and `partial` only the
// @upstream-comment 44
// /// chosen hunks. Returns the root-relative paths of `stage` and `partial`.
// @upstream-comment 45
// // Git uses the index timestamp to decide which same-size files need a content check.
// @upstream-comment 46
// /// Overrides for files whose selected content comes from outside the index.
// @upstream-comment 47
// // Git converts CRLF on commit for `input` and for every spelling of a true boolean.
// @upstream-comment 48
// /// The changes a commit of `options` would make, as `git diff` reports them (renames
// @upstream-comment 49
// /// detected), from HEAD (an empty tree without one). Nothing is committed and the
// @upstream-comment 50
// /// working tree and the index are left alone: a selection is made in a copy of the
// @upstream-comment 51
// /// index. Patches stop growing at `max_bytes` in all.
// @upstream-comment 52
// // `--cached` compares with HEAD, or with an empty tree on an unborn branch.
// @upstream-comment 53
// // Whole lines only, at a character boundary.
// @upstream-comment 54
// /// A file a pending commit changes ([`Repo::pending_changes`]).
// @upstream-comment 55
// /// The path before a rename or copy.
// @upstream-comment 56
// /// `added`, `modified`, `deleted`, `renamed`, `copied` or `type-changed`.
// @upstream-comment 57
// /// Its section of the unified diff; `None` for binary content.
// @upstream-comment 58
// /// `diff` was cut at the size limit.
// @upstream-comment 59
// /// `git diff --name-status -z`: `M\0path\0`, `R100\0old\0new\0`.
// @upstream-comment 60
// /// The per-file sections of a patch, each starting at its `diff --git` line.
// @upstream-comment 61
// // A tag or commit: detached HEAD.
// @upstream-comment 62
// /// What a checkout of `branch` runs.
// @upstream-comment 63
// /// `git rebase <remote> <local>`.
// @upstream-comment 64
// // Revision expressions such as `HEAD~1` are not branch names.
// @upstream-comment 65
// // A local namesake with its own commits needs the user's choice.
// @upstream-comment 66
// // The dry run leaves the index and worktree alone, but reports only the first failure.
// @upstream-comment 67
// // A three-way merge can also refuse staged edits even on paths unchanged by the incoming branch.
// @upstream-comment 68
// /// Files git refuses to overwrite with local changes, from its error message.
// @upstream-comment 69
// /// Untracked files git refuses to lose, from its error message: they would be *removed*
// @upstream-comment 70
// /// by the checkout (tracked here, absent from the target) or *overwritten* by it (present
// @upstream-comment 71
// /// in the target). Returns the files and whether they would be removed.
// @upstream-comment 72
// /// The branch git refused to check out or update because another worktree has it, from
// @upstream-comment 73
// /// its error message: a switch says `'<branch>' is already used by worktree at '<path>'`,
// @upstream-comment 74
// /// a forced update says `cannot force update the branch '<branch>' used by worktree at
// @upstream-comment 75
// /// '<path>'`; git before 2.42 says `'<branch>' is already checked out at '<path>'`.
// @upstream-comment 76
// /// Creates `name` at `start` (default HEAD); a remote-tracking start point is tracked.
// @upstream-comment 77
// // Git checks all worktrees and clears the tracking config it may have added.
// @upstream-comment 78
// /// Whether `start` is a remote-tracking branch with another name than the new branch
// @upstream-comment 79
// /// `name`. Git would make it the upstream, so pushing the new branch would go to the
// @upstream-comment 80
// /// start branch (`feature` from `origin/main` pushes to `main`); such a branch is left
// @upstream-comment 81
// /// without upstream and gets its own one on the first push. A remote branch under the
// @upstream-comment 82
// /// same name stays tracked.
// @upstream-comment 83
// /// Undo of a history rewrite: moves HEAD from `after` back to `before`, preserving local changes.
// @upstream-comment 84
// // Reset --keep preserves the files on disk but unstages previously staged changes.
// @upstream-comment 85
// /// Returns to the original checkout and restores the branch that was rebased.
// @upstream-comment 86
// // A refused switch leaves both refs untouched. Update the rebased branch by its exact
// @upstream-comment 87
// // name and expected tip after it is no longer checked out.
// @upstream-comment 88
// // The initial commit: back to an unborn branch; the index keeps every file (staged as added).
// @upstream-comment 89
// // ':' cannot name a remote. With no upstream, Git checks HEAD for reachability
// @upstream-comment 90
// // and still refuses to delete branches in use by any worktree.
// @upstream-comment 91
// // The environment form accepts '=' in a branch name, which '-c key=value' splits.
// @upstream-comment 92
// // Keep the configured upstream even if its remote-tracking ref was pruned.
// @upstream-comment 93
// /// `unset_upstream` drops the tracking that `git branch -m` moves to the new name.
// @upstream-comment 94
// /// The short name of a full branch ref (`refs/heads/x`, `refs/remotes/origin/x`) when it
// @upstream-comment 95
// /// names that same branch: git writes the name it is given into the merge message and the
// @upstream-comment 96
// /// reflog. A name a tag shares stays a full ref, the case IDEA also passes in full.
// @upstream-comment 97
// // An ambiguous name prints nothing (git reports it on stderr).
// @upstream-comment 98
// /// Local changes are stashed and restored around the merge (IDEA's "save local changes").
// @upstream-comment 99
// // The three-way strategy prints an undelimited list of staged paths, some of which may contain spaces.
// @upstream-comment 100
// // Literal pathspecs only for the chosen files: git's whole-tree stash passes itself `:/`,
// @upstream-comment 101
// // which a literal pathspec turns into a file of that name.
// @upstream-comment 102
// /// Linked worktrees have different indexes but share this stash reflog.
// @upstream-comment 103
// // Git resolves an index again when a pop finishes. Use the saved commit for the
// @upstream-comment 104
// // restore, then look up the entry again before removing it.
// @upstream-comment 105
// // Longest matching remote name wins (remotes may contain '/').
// @upstream-comment 106
// // Another repository may have just deleted the branch from the same remote.
// @upstream-comment 107
// // A previous push URL may have accepted the branch itself. In that case the
// @upstream-comment 108
// // result needs review instead of an automatic update and retry.
// @upstream-comment 109
// // This destination was shown as a new branch. Refuse a concurrent creation.
// @upstream-comment 110
// // Force applies to the selected destination only, even when tags travel with it.
// @upstream-comment 111
// /// `--force` / `--force-with-lease` and `--no-verify` of a push.
// @upstream-comment 112
// /// Remote and branch name a local branch pulls from (`branch.<b>.remote` / `.merge`).
// @upstream-comment 113
// /// Pushes local `branch` (or only up to `opts.revision`) to its upstream; a branch
// @upstream-comment 114
// /// without one goes to the default remote under the same name and, when pushed whole,
// @upstream-comment 115
// /// gets it as upstream.
// @upstream-comment 116
// // An explicit remote keeps the upstream's branch name but pushes elsewhere.
// @upstream-comment 117
// /// Fetches each remote once, then fast-forwards ref-only branches and checked-out worktrees.
// @upstream-comment 118
// /// Update Project › Reset to the Remote Branch: fetches the current branch's tracked
// @upstream-comment 119
// /// branch and moves the branch to it, dropping local commits. Local changes are put
// @upstream-comment 120
// /// aside and brought back (an error with the conflicts left in place when they clash).
// @upstream-comment 121
// /// The remote the current branch pushes to (`origin`, or the only remote, by default).
// @upstream-comment 122
// /// The remote and ref HEAD's branch tracks when the ref has another name: a plain
// @upstream-comment 123
// /// `git push` refuses that under the default `push.default=simple`.
// @upstream-comment 124
// // Git headers contain UTF-8 paths; only source lines use the file's encoding.
// END UPSTREAM COMMENT AUDIT
