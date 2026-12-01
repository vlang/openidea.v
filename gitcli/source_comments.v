// Preserved comments from crates/ide-vcs/src/cli.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module gitcli

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Thin wrapper around the `git` executable used for every mutating operation.
// @upstream-comment 2
// /// How long a cancelled git's process group (remote helpers, `ssh`, credential helpers) gets
// @upstream-comment 3
// /// to exit on `SIGTERM` before `SIGKILL`: git removes its `index.lock` on `SIGTERM`.
// @upstream-comment 4
// /// Longest the wait for a captured child sleeps before it looks at cancellation again.
// @upstream-comment 5
// /// A throwaway index file in the repository's Git directory.
// @upstream-comment 6
// /// Git executable of the user's global settings (`None` = auto-detect). Never a project's: a
// @upstream-comment 7
// /// project's repositories carry their own ([`crate::Repo::set_git_executable`]).
// @upstream-comment 8
// /// Sets (or clears, with `None` / an empty path) the git executable of repositories that have
// @upstream-comment 9
// /// none of their own, from the global settings only.
// @upstream-comment 10
// /// Environment that routes credential prompts (`ssh` passphrases and host keys,
// @upstream-comment 11
// /// HTTPS user names and passwords) to the UI; empty = prompts fail.
// @upstream-comment 12
// /// Called once per git child with its id, success flag, and stderr.
// @upstream-comment 13
// /// Installs the completion observer and the environment variable carrying each
// @upstream-comment 14
// /// child's unique id to its credential helper.
// @upstream-comment 15
// // Cancellation or an I/O error discards only this child's pending answers.
// @upstream-comment 16
// /// Locates the auto-detected git executable once per process.
// @upstream-comment 17
// ///
// @upstream-comment 18
// /// GUI apps on macOS start with a minimal `PATH`, so a few well-known install
// @upstream-comment 19
// /// locations are probed after the `PATH` lookup.
// @upstream-comment 20
// /// The auto-detected git executable, if any.
// @upstream-comment 21
// /// The executable of the repository this thread works in, else the default, else the detected one.
// @upstream-comment 22
// /// `git --version` of `executable` (or the default / detected one), e.g. `git version 2.44.0`.
// @upstream-comment 23
// /// `CreateProcessW` takes at most 32767 chars including the NUL; leave slack for quoting.
// @upstream-comment 24
// /// (The same limits as `ide_run::java_cmdline`'s shortened java command lines.)
// @upstream-comment 25
// /// Linux caps one argument at 128 KiB (`MAX_ARG_STRLEN`); macOS the whole `ARG_MAX` (1 MiB, env included).
// @upstream-comment 26
// /// The longest command line this platform's process spawning accepts.
// @upstream-comment 27
// /// Slack for the program path and the `-c` options [`command`] adds.
// @upstream-comment 28
// /// Budget for `base` (two quotes and one separator per argument) plus [`COMMAND_LINE_SLACK`].
// @upstream-comment 29
// /// Splits `paths` into runs whose length (`base_len` plus each path, two quotes, and a separator)
// @upstream-comment 30
// /// stays within `limit`. A path that alone exceeds the remaining room still gets a batch
// @upstream-comment 31
// /// of its own, so every call makes progress; an empty list yields no batches.
// @upstream-comment 32
// // Windows quotes arguments containing spaces or tabs; reserve both quotes on every platform.
// @upstream-comment 33
// /// [`run`] with a list of paths appended after `--`, split into as many invocations as
// @upstream-comment 34
// /// the platform's command-line limit needs (a large rollback would otherwise fail with
// @upstream-comment 35
// /// `os error 206` on Windows). `args` must already carry `--literal-pathspecs` and
// @upstream-comment 36
// /// end with `--`; the first error stops the remaining batches.
// @upstream-comment 37
// /// [`run_paths_env`] without extra environment variables.
// @upstream-comment 38
// // `git diff` writes the index back after refreshing it, and that write runs the hooks a
// @upstream-comment 39
// // config names for `post-index-change`, which `core.hooksPath` does not reach.
// @upstream-comment 40
// /// The keys that name a signature verifier; `gpg.openpgp.program` is an alias of `gpg.program`.
// @upstream-comment 41
// /// A program path git opens directly and cannot find, as nothing exists below a regular file.
// @upstream-comment 42
// /// An empty name is not enough: Git for Windows looks it up on `PATH` and runs a file named `.exe`.
// @upstream-comment 43
// /// Keeps `cmd`, a git that reads a repository, from running what that repository's config names
// @upstream-comment 44
// /// for a read: the fsmonitor hook, hooks, the external diff, a signature verifier and a lazy
// @upstream-comment 45
// /// fetch. Call it before the subcommand is added. Clean and process filters have a key per
// @upstream-comment 46
// /// driver ([`filter_overrides_from`] empties those); signing, transport and credential helpers
// @upstream-comment 47
// /// are not covered.
// @upstream-comment 48
// /// Builds a `git` command with the environment every invocation needs.
// @upstream-comment 49
// /// Runs git to completion, optionally feeding `stdin`. Never fails on a non-zero exit.
// @upstream-comment 50
// /// [`run_raw`] with extra environment variables (e.g. a temporary `GIT_INDEX_FILE`).
// @upstream-comment 51
// /// git reporting that it could not replace `.git/index`: on Windows the file cannot be
// @upstream-comment 52
// /// renamed over while another process still has it open, which is no `index.lock` conflict.
// @upstream-comment 53
// // These builtins take the index lock before changing the index, worktree or refs.
// @upstream-comment 54
// // switch folds post-checkout hook failures to exit 1, unlike checkout/restore
// @upstream-comment 55
// // path operations, whose hooks can return 128 after files have already changed.
// @upstream-comment 56
// // Keep commit, update-index, merge, rebase, stash and streaming operations out:
// @upstream-comment 57
// // a lock error there can follow partial work. Interactive modes are excluded too.
// @upstream-comment 58
// // `.git/index` keeps its previous entries when the new file could not replace it, so
// @upstream-comment 59
// // rerunning is safe for the builtins that take the lock before changing anything.
// @upstream-comment 60
// // switch may already have updated the worktree by then, and `rm` without `--cached`
// @upstream-comment 61
// // has deleted the files before it writes the index.
// @upstream-comment 62
// // A broken pipe just means git stopped reading early; its exit status tells the story.
// @upstream-comment 63
// /// `git diff` against the working tree rewrites the index when it meets files whose stat data
// @upstream-comment 64
// /// is stale (`diff.autoRefreshIndex`), even under `--no-optional-locks`. Like status's
// @upstream-comment 65
// /// write-back, that is a side effect of reading: recorded as ours, watchers don't report it as
// @upstream-comment 66
// /// a repository change. Otherwise a view that re-reads on repository changes re-triggers itself,
// @upstream-comment 67
// /// endlessly where git and gix disagree on stat data (Windows, #4792).
// @upstream-comment 68
// /// The index of the working tree at `root`: `.git/index`, or a linked worktree's own index
// @upstream-comment 69
// /// in the gitdir its `.git` file names.
// @upstream-comment 70
// /// Captures binary/NUL-delimited read output while allowing cancellation to kill git.
// @upstream-comment 71
// /// Cancellable capture preserving exit codes for commands with documented non-error states.
// @upstream-comment 72
// /// Like `run_cancellable`, feeding `stdin` to git. Revisions and paths passed through
// @upstream-comment 73
// /// `--stdin` are not bound by the command-line length limit (Windows: ~32K characters).
// @upstream-comment 74
// /// Options for a `git diff` that reads the working tree in Restricted Mode: git asks a submodule
// @upstream-comment 75
// /// with changes for its own status, and for its own diff when `diff.submodule` says so, and both
// @upstream-comment 76
// /// run under the submodule's config.
// @upstream-comment 77
// /// Neutralizes repository clean/process filters for a read of working-tree bytes.
// @upstream-comment 78
// /// Git still applies them with --no-ext-diff and --no-textconv.
// @upstream-comment 79
// /// `-c` arguments that empty every clean and process filter in `config`, the output of
// @upstream-comment 80
// /// `git config --null --list`. Fails when one of them cannot be emptied this way: git splits
// @upstream-comment 81
// /// `-c name=value` at the first `=`, and a name that is not UTF-8 does not reach git as it is
// @upstream-comment 82
// /// on every platform.
// @upstream-comment 83
// /// Cancellable capture with bounded stdout and stderr; stops git on overflow.
// @upstream-comment 84
// /// Quiet transport that may still obtain credentials from the IDE's saved store.
// @upstream-comment 85
// // A broken pipe just means git stopped reading early; its exit status tells the story.
// @upstream-comment 86
// // When both readers finish, their senders disconnect the channel and wake the child wait.
// @upstream-comment 87
// // Cancellation and overflow are only noticed between wake-ups, so wait at most one
// @upstream-comment 88
// // `POLL` for them; the pipes closing ends the wait at once.
// @upstream-comment 89
// // Reap promptly after EOF, but back off if the child keeps running without its pipes.
// @upstream-comment 90
// /// Hands git's stdout to `on_line` one line at a time (each with its `\n`, if any) instead
// @upstream-comment 91
// /// of holding it, for output too large to keep; cancellation kills git. Fails like
// @upstream-comment 92
// /// [`run_cancellable`] on a non-zero exit status.
// @upstream-comment 93
// /// Runs git and maps a non-zero exit status to an error carrying git's message.
// @upstream-comment 94
// /// [`run`] with extra environment variables.
// @upstream-comment 95
// // Merge/rebase/stash report conflicts on stdout; keep them next to the error.
// @upstream-comment 96
// /// Runs a (network) command, streaming every progress line to `on_output`.
// @upstream-comment 97
// ///
// @upstream-comment 98
// /// Lines are split on both `\r` and `\n` so git's in-place progress counters arrive
// @upstream-comment 99
// /// as separate updates. The child (and, on Unix, its whole process group — ssh,
// @upstream-comment 100
// /// remote helpers) is killed promptly once `cancel` fires.
// @upstream-comment 101
// /// Also feeds machine-readable stdout to the caller, separately from progress and stderr.
// @upstream-comment 102
// /// Also feeds Git's ref status lines on stderr to the caller.
// @upstream-comment 103
// /// [`run_streaming`] with extra environment variables (e.g. a sequence editor).
// @upstream-comment 104
// /// Like `run_streaming_env`, with a predicate for sessions that can stop cooperatively.
// @upstream-comment 105
// // Keep the tail of stderr and machine-readable failures from stdout.
// @upstream-comment 106
// // Pipes are closed; the process is exiting. Still honour cancellation while waiting.
// @upstream-comment 107
// // cancellation discards this command's state
// @upstream-comment 108
// // The whole list would not have fit one invocation.
// @upstream-comment 109
// // git started outside an execution scope is restricted and has no signing program, so the
// @upstream-comment 110
// // user's `commit.gpgsign` must not reach this commit.
// @upstream-comment 111
// // Hooks run only in a trusted repository.
// @upstream-comment 112
// // switch's post-checkout hook can fail after the switch succeeded.
// @upstream-comment 113
// // Windows cannot rename over `.git/index` while the IDE's own status scan has it
// @upstream-comment 114
// // open: git then reports a write failure instead of an index.lock conflict.
// @upstream-comment 115
// // The worktree may already be updated by switch, and `rm` deletes its files before
// @upstream-comment 116
// // it writes the index, so neither is repeated.
// @upstream-comment 117
// // The same failure with output on stdout is not this message alone; and a
// @upstream-comment 118
// // different exit code is not git's fatal.
// @upstream-comment 119
// // Both pipes fill at once: a wait that stopped draining one while blocked on the other,
// @upstream-comment 120
// // or on the exit, would deadlock here.
// END UPSTREAM COMMENT AUDIT
