// Preserved comments from crates/ide-host/src/ops/vcs/commands.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module vcscommands

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// /// Read-only repository access also works in a standalone log window.
// @upstream-comment 2
// /// Immutable Git objects exposed through the editor's ordinary read-only VFS.
// @upstream-comment 3
// /// `encoding` re-decodes the blob with it ("Reload with Encoding") instead of
// @upstream-comment 4
// /// the project's detection.
// @upstream-comment 5
// /// Revision text with the charset it was decoded with and whether a matching
// @upstream-comment 6
// /// BOM was stripped; `None` when the file is absent at the revision.
// @upstream-comment 7
// /// `with_log_repo_at` through the backend-agnostic Changes-view surface.
// @upstream-comment 8
// /// A repository of the project (IDEA's VCS root).
// @upstream-comment 9
// /// Worktree root.
// @upstream-comment 10
// /// Root representing all mapped worktrees of the same Git repository in branch lists.
// @upstream-comment 11
// /// Merge / rebase / cherry-pick / revert in progress.
// @upstream-comment 12
// /// The current rebase uses Git's interactive mode.
// @upstream-comment 13
// /// Current branch; `None` when HEAD is detached (or unreadable).
// @upstream-comment 14
// /// HEAD commit; `None` before the first commit.
// @upstream-comment 15
// /// The history ends at a shallow boundary rather than at the initial commit.
// @upstream-comment 16
// /// The root `.gitattributes` tracks files with Git LFS.
// @upstream-comment 17
// /// Submodules (repository-relative) whose checkout was never initialized.
// @upstream-comment 18
// /// Remote availability is unknown in Restricted Mode or when config cannot be read.
// @upstream-comment 19
// /// Conflicts staged during the current operation that can be reopened.
// @upstream-comment 20
// /// The incoming-commit poll keeps Git's tag handling and uses saved credentials only.
// @upstream-comment 21
// /// Git › Pull LFS Objects.
// @upstream-comment 22
// /// Git › Submodules › Initialize Submodules.
// @upstream-comment 23
// /// Git › Submodules › Sync Submodule URLs.
// @upstream-comment 24
// /// Update Project › Reset to the Remote Branch.
// @upstream-comment 25
// /// Push dialog › Push tags.
// @upstream-comment 26
// /// Plain `--force` (Force push anyway).
// @upstream-comment 27
// /// Push dialog › Run Git hooks unchecked (`--no-verify`).
// @upstream-comment 28
// /// Deletes a remote branch; `branch` is the remote-tracking name (`origin/feature`).
// @upstream-comment 29
// /// Pushes local `branch` (only up to `revision` when set) to its upstream, or to
// @upstream-comment 30
// /// remote branch `target`; `remote` overrides the upstream's remote (Push dialog's
// @upstream-comment 31
// /// remote picker).
// @upstream-comment 32
// /// Record the target as upstream (Push dialog › Set upstream).
// @upstream-comment 33
// /// Push Tag › Push to `remote`.
// @upstream-comment 34
// /// Deletes tag `tag` on `remote` (Delete on Remote).
// @upstream-comment 35
// /// Pull dialog: `branches` of `remote` (none = the configured merge branch).
// @upstream-comment 36
// /// Explicit rebase or merge. Null uses Git's configured pull behavior.
// @upstream-comment 37
// /// `git version …` output.
// @upstream-comment 38
// /// The executable that was run.
// @upstream-comment 39
// // ---- in-progress operations, history rewriting (Git Log actions) ----
// @upstream-comment 40
// /// Continue the merge / rebase / cherry-pick / revert in progress.
// @upstream-comment 41
// /// Stage and Retry: stage the changes of tracked files, then continue.
// @upstream-comment 42
// /// Commits oldest first; add the origin for all commits or the specified subset.
// @upstream-comment 43
// /// Commits newest first.
// @upstream-comment 44
// /// Rebases `base..HEAD` (`base: None` = from the root) following `entries`, oldest first.
// @upstream-comment 45
// /// Runs `f` once per repository with the `paths` that belong to it.
// @upstream-comment 46
// /// `per_repo` through the backend-agnostic Changes-view surface.
// @upstream-comment 47
// // ---- patches ----
// @upstream-comment 48
// /// Local changes of these files (absolute paths).
// @upstream-comment 49
// /// Changes selected on either side of the index in the staging tree.
// @upstream-comment 50
// /// Changes made by these commits (oldest first).
// @upstream-comment 51
// /// Selected files between two revisions, including both paths of a rename.
// @upstream-comment 52
// // ---- shelf (`.openidea/shelf`) and change lists (`.openidea/changelists.json`) ----
// @upstream-comment 53
// /// Directory Mappings: the repository roots detection finds, before any are excluded or added.
// @upstream-comment 54
// /// The project's repositories, the primary one first.
// @upstream-comment 55
// /// Gutter change markers for a file, computed against its current (unsaved) text.
// @upstream-comment 56
// /// An image at the selected Git revision or index stage as a data URL, absent if the path is missing.
// @upstream-comment 57
// /// The file's git mode at `rev` (`100644`, `100755`, `120000`…), `"WT"` for the
// @upstream-comment 58
// /// worktree; `None` when absent there. Lets the diff viewer report a mode-only change.
// @upstream-comment 59
// // An explicit text wins (merge view annotates its side panes, not the worktree).
// @upstream-comment 60
// /// History for Selection: commits that changed `lines` (0-based, inclusive) of `path`'s
// @upstream-comment 61
// /// editor text. Cancellable with `cancel_request(request)`.
// @upstream-comment 62
// /// History for Selection summary: revision headers plus the initial diff batch
// @upstream-comment 63
// /// (or all diffs for small selections/histories). Cancellable with `cancel_request(request)`.
// @upstream-comment 64
// /// Diffs for up to four revisions of a selection history, walking from `anchor` with `--skip`.
// @upstream-comment 65
// /// The diffs of up to four revisions read from their spots ([`Repo::block_history_revisions_at`]).
// @upstream-comment 66
// /// Clears cached verification results before refreshing the Git Log.
// @upstream-comment 67
// /// Combined changes of several commits, `commits` oldest first.
// @upstream-comment 68
// // Adds `commit` to annotate's ignore list in `path`'s repository (the file `blame.ignoreRevsFile`
// @upstream-comment 69
// // names, else `.git-blame-ignore-revs`, which the local config then names).
// @upstream-comment 70
// // The Changes view lists every repository of the window (the project's and the
// @upstream-comment 71
// // attached ones'): a path inside the project folder, or in any of those repositories.
// @upstream-comment 72
// // The folder check stays so a request right after opening, before the repositories
// @upstream-comment 73
// // are discovered, still works.
// @upstream-comment 74
// // Exclude may live outside a worktree's watched directory. Refresh filters and UI explicitly.
// @upstream-comment 75
// // Commit hooks may run for a long time.
// @upstream-comment 76
// /// Keeps the prepared amend commit after a conflicting history replay.
// @upstream-comment 77
// /// New Branch: creates `name` at `start` (HEAD when absent), optionally checking it out.
// @upstream-comment 78
// /// Undo Commit: moves HEAD back to the commit's parent, keeping its changes staged.
// @upstream-comment 79
// /// Returns the undone commit's message.
// @upstream-comment 80
// /// Edit Commit Message: rewrites the commit and its descendants without touching the
// @upstream-comment 81
// /// working tree.
// @upstream-comment 82
// /// Undo of a history rewrite (Edit Commit Message, Drop, Squash).
// @upstream-comment 83
// /// Deletes a local tracking branch the user selected along with its remote branch.
// @upstream-comment 84
// /// Deletes a branch offered for cleanup by a successful merge.
// @upstream-comment 85
// /// Tag › Delete: the result is what "Restore" needs.
// @upstream-comment 86
// /// "Restore" of the tag-deleted notification.
// @upstream-comment 87
// /// "Restore" of the branch-deleted notification.
// @upstream-comment 88
// /// Restores the batch's ready repositories. A repository with an operation in progress keeps its Shelf.
// @upstream-comment 89
// /// Chooses the destination of a local branch or the current HEAD.
// @upstream-comment 90
// /// Chooses the source branch and configured destination for a single Git Log commit.
// @upstream-comment 91
// /// Resolves the push source and the configured destination for each remote.
// @upstream-comment 92
// /// Reads the selected push target without prompting for remote credentials.
// @upstream-comment 93
// /// Network operation; progress lines stream through `on_output`. Cancellable.
// @upstream-comment 94
// /// Branches › Update Selected: fast-forwards local `branches` to their upstreams, one
// @upstream-comment 95
// /// fetch per remote; the result says what happened to each. Cancellable.
// @upstream-comment 96
// /// The user's side is `ours` (sides swapped during a rebase, as in IDEA).
// @upstream-comment 97
// /// Line hunks between two arbitrary texts (diff viewer, commit dialog).
// @upstream-comment 98
// // Off the main thread: diffing two large texts would freeze the window.
// @upstream-comment 99
// /// Stages only the selected hunks of a file's working-tree changes.
// @upstream-comment 100
// /// Indices refer to `vcs_diff_hunks(index_text, worktree_text)`.
// @upstream-comment 101
// /// Clones a repository (Get from VCS). Works without an open project.
// @upstream-comment 102
// /// `git init` in `dir` (VCS › Create Git Repository…): with the git of the window's project when
// @upstream-comment 103
// /// it is trusted, the default one in a window without a project. The project's repositories are
// @upstream-comment 104
// /// detected again before it returns, so the new one is known to the next command.
// @upstream-comment 105
// /// Settings › Git › Test: runs `git --version` on `path`, or on the auto-detected
// @upstream-comment 106
// /// executable when `path` is empty.
// @upstream-comment 107
// /// The auto-detected git executable (shown as the field's placeholder).
// @upstream-comment 108
// /// `git config --get <key>` in the project repository; `None` when unset.
// @upstream-comment 109
// /// The effective signing settings for one registered Git repository.
// @upstream-comment 110
// /// Lists OpenPGP key metadata using the signer Git uses for this repository.
// @upstream-comment 111
// /// Lists SSH public keys from ssh-agent and `~/.ssh` for SSH commit signing.
// @upstream-comment 112
// /// Git LFS files of the repository still checked out as pointer files, and whether git-lfs runs.
// @upstream-comment 113
// /// Updates the selected repository's Git config.
// @upstream-comment 114
// /// Streams Git's prepared commit message and template for the selected worktree.
// @upstream-comment 115
// // Git and editors can emit several events for a single atomic save.
// @upstream-comment 116
// /// Git User Name Is Not Defined: sets `user.name` / `user.email` for commits in the
// @upstream-comment 117
// /// repository, or globally.
// @upstream-comment 118
// /// Local history operation that may take a while (hooks, large checkouts); git's
// @upstream-comment 119
// /// output streams through `on_output`. Cancellable.
// @upstream-comment 120
// /// Merge dialog: merges `branches` into the current branch.
// @upstream-comment 121
// /// Rebase dialog: rebases a branch onto an upstream, or replays it from the root.
// @upstream-comment 122
// /// Whether a revision resolves to an existing Git commit.
// @upstream-comment 123
// // A linked worktree may share config from outside the project's watched tree.
// @upstream-comment 124
// // Setup warnings report partial success without offering to repeat checkout.
// @upstream-comment 125
// // A worktree below the project is a new repository: rescan so its files
// @upstream-comment 126
// // join the status and gutter queries (the watcher picks the gitfile up
// @upstream-comment 127
// // too, but only as a debounced event later).
// @upstream-comment 128
// // Move Worktree…: moves the linked worktree at `path` to `to`.
// @upstream-comment 129
// /// Compare with Local: tracked files that differ between `rev` and the working tree.
// @upstream-comment 130
// /// Files that differ between two revisions (the "N files updated" of Update Project).
// @upstream-comment 131
// /// Added and deleted lines between two revisions (Git Log › lines added and deleted).
// @upstream-comment 132
// /// `paths` limits the diff to those repository-relative paths; empty diffs every file.
// @upstream-comment 133
// /// Whether the repository has the executable Git hook `name` (Push dialog › Run Git hooks).
// @upstream-comment 134
// /// The best common ancestor of `a` and `b` (`git merge-base`), if any.
// @upstream-comment 135
// // The New Pull Request tab's three-dot diff.
// @upstream-comment 136
// // The changes a commit with `options` would make in `repo`, as one patch (what Commit
// @upstream-comment 137
// // commits: the index with the selection applied, partial files' chosen hunks only).
// @upstream-comment 138
// /// Shelve Changes: saves the changes of `paths` as a patch on the shelf and reverts them.
// @upstream-comment 139
// /// Unshelve: applies the shelved patch (3-way merging; conflicts are left for the
// @upstream-comment 140
// /// merge UI); with `remove`, deletes it from the shelf.
// @upstream-comment 141
// // Synchronous on purpose: the UI saves without waiting (debounced), and on the main thread
// @upstream-comment 142
// // the saves land in order, so an older state can't overwrite a newer one.
// @upstream-comment 143
// /// Create Patch › Save to file.
// @upstream-comment 144
// /// Reads a patch without normalizing its hunk line endings.
// END UPSTREAM COMMENT AUDIT
