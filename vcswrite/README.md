# Native V repository writes

This module translates all **104 production functions, two embedded tests, and nine
non-module declarations** in `crates/ide-vcs/src/write.rs` at OpenIDEA commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3` (rank 22 of `top100.txt`).
`reference/ide_vcs_write.rs` is the exact Rust snapshot. `translation.json` maps
each named function and declaration to its native implementation;
`source_comments.v` retains all 124 source comments in order.

## Native behavior

The implementation keeps the selected file's decisions and command sequencing in
V. It includes literal pathspec batching; unborn-index staging and unstaging;
intent-to-add rejection; conflict-aware discard; commit metadata and partial
selection; temporary index copying; CRLF and large-file preflights; pending-change
patch budgets; blame projection and raw versus displayed text decoding; branch
switch planning and refusal classification; expected-tip creation/deletion/undo
receipts; merge and rebase coordination; stash identity and common-directory
locking; selected and rejected push leases; and linked-worktree fast-forward
checks. The two source-local parser/list tests are preserved, with additional
behavioral coverage against disposable Git repositories.

`new_writer(repository, services)` takes ownership of a `vcsrepo.Repo` and an
explicit `Services` context. Pass `repository.clone()` when the caller retains
its facade handle. Public operations borrow the writer and their inputs and
return owned results. `writer.repository()` returns an independently retained
facade handle. An imported provider that directly uses `gitcli` must retain
`writer.execution_scope()` until it finishes using `writer.cli_repository()`;
this carries configured executable and execution-permission restrictions.

The complete codec contract is `vcswrite.TextEncoding`, with distinct `decode`,
`decode_raw`, `display_text`, `encode(text, bom)`, `has_bom`, `is_binary`, and
`ascii_conversion` behavior. The built-in UTF-8 codec removes an initial UTF-8
BOM when decoding and adds it only when requested during encoding. Callers
provide `EncodingResolver` for per-file encodings. The native blame path expands
metadata from physical encoded lines to displayed logical lines before applying
changed-line hunks. Partial commit text retains the committed blob's BOM.

## Imported engines

`write.rs` invokes sibling modules that have not been selected for translation.
`Services` gives those actual boundaries typed arguments and an explicitly owned
`ServiceContext`. Their defaults return an unavailable error for fallible
operations, or panic with an unavailable message for infallible algorithms.
They never return a successful fake diff, push, preservation transaction, or
stash operation. The optional `snapshot_config` callback must read configuration
in-process, mapping snapshot-read failure or an absent key to `none`; its
unconfigured default panics explicitly. This preserves the source helper's
no-subprocess contract for ignore-revision configuration.

| Imported engine | Service contract |
| --- | --- |
| In-process repository configuration snapshot | `snapshot_config` |
| Histogram diff and partial text operations | `line_hunks`, `selected_text`, `selected_lines_text`, `replace_text`, `partial_patch` |
| Patch parsing and encoding | `parse_patch_paths`, `stage_converted_patch`, `encode_text_patch` |
| Porcelain blame parsing | `parse_blame` |
| Amend/rewrite coordinator | `amend` |
| Automatic preservation and restoration | `preserve_save`, `preserve_restore`, `preserve_around`, `preserve_checkout` |
| Manual unstash conflict coordinator | `manual_unstash` |
| Stash inventory and push-selection resolution | `stashes`, `selection_refs` |
| Streaming porcelain push reporting | `push_report` |

`preserve_around` receives a native `AroundAction` and owned `ActionData`; it must
invoke the action between its preservation and restoration steps and propagate
the typed `ActionResult`. `preserve_checkout` receives a native `CheckoutAction`
and the exact switch arguments, and returns restoration conflicts or a
restoration error separately from a switch error. The command body of each
source-local closure stays in this module. The default `remote_push_urls` uses
a real scoped `git remote get-url --push --all` command and may be replaced by a
provider.

Tests use deterministic providers only at these imported boundaries, and check
the arguments, order, failure behavior, and native operations around them. They
do not claim that an unported Histogram, preservation, or network push engine
has been implemented. All real Git writes in the suite use local disposable
repositories.

## Facade integration

`vcswrite.dependencies(services)` constructs a `vcsrepo.Dependencies` value that
routes these existing facade callbacks through the native writer:

- `ignore_blame_revision`, `stage`, `stage_without_content`, `unstage`,
  `restore_unstaged`, `discard`;
- `checkout`, `checkout_with`, `checkout_affected_files`, `create_branch_with`,
  `undo_branch_creation`, `undo_commit`, `restore_head_on_branch`,
  `restore_rebase_checkout`, `delete_branch`, `delete_branch_restorable`,
  `delete_merged_branch`, `restore_branch`, `rename_branch`;
- `merge`, `rebase`, `rebase_branch`, `checkout_rebase`;
- `unstash_selected`, `drop_selected_stash`, `stash_push`, `stash_apply`,
  `stash_branch`, `stash_drop`;
- `delete_remote_branch`, `push_with`, `push_selected`, `force_push_rejected`,
  `has_hook`, `push_branch_to`, `reset_to_upstream_with_tags`,
  `update_branches_with_tags`.

The existing `vcsrepo.TextEncoding` callback contract does not expose raw
charset decoding, ASCII display conversion, or explicit BOM decisions. The
factory therefore leaves encoding-sensitive facade callbacks at their existing
unavailable defaults: `blame_with_options`, `diff_text`, `stage_patch`,
`commit_with`, `commit_crlf_paths`, `commit_large_files`, and `pending_changes`.
Use the corresponding public `vcswrite` functions with `new_writer` and the full
codec contract. The factory also leaves unrelated facade operations from other
Rust source files unchanged. It introduces no `vcsrepo` → `vcswrite` import cycle.

## Query and platform boundaries

Gitoxide query calls are represented by native scoped Git queries and the
existing repository facade. Relative paths retain the source's lexical root
checks, existing-ancestor canonicalization and case-insensitive index spelling;
`child/../file` is allowed when it remains within the repository. Literal
pathspecs are preserved when constructing write commands. Other Git CLI query
primitives can start a restricted Git subprocess where Rust used an in-process
repository reader. The ignore-revisions configuration lookup preserves its
explicit no-subprocess contract through `snapshot_config`; a regression installs
a recording Git executable and verifies that this lookup never starts it.

Temporary index copying preserves file permissions and subsecond modification
time through the narrow `file_metadata.h` bridge. All index selection,
mutation, cleanup, and commit logic remains V. POSIX stash guards use `flock`
on the persistent common-directory lock file; the Windows branch uses the
existing native filelock abstraction. Runtime validation was performed on
Linux. The Windows and macOS branches have not been exercised here.

## Ownership and validation

The module requires **`v -ownership`** and an unmodified compiler pinned at
`675daad7e308485b49b6dee6b499df8dc628dcc0`. `Repo` owns its facade and an
`Arc[Services]`. Factory adapters retain the same services while a temporary
writer calls the selected body. A lifecycle regression checks that the service
context survives intermediate facade releases and is destroyed exactly once
when the final repository owner is dropped. Temporary index and stash guards
have idempotent cleanup paths; temporary indexes and lock companions are removed
on both success and error.

The pinned compiler emits duplicate cleanup for some nested owning early-return
locals. These locals are kept at function scope or their optional value is
extracted once before returning. This changes neither the compiler nor the
ownership mode. Every production definition is built with `-no-skip-unused`, as
required for generic Arc destructor linking elsewhere in this repository.

The ownership fixtures import the real module. The positive fixture retains a
writer after dropping another repository handle and checks borrowed inputs. The
negative fixture must reject using a repository after ownership transfers to
`new_writer`; the separate guard fixture must fail without `-ownership`.

The final normal runtime suite passes **37 of 37 tests** with no allocator
diagnostics. Production ownership typechecking, the native smoke executable,
and the positive ownership fixture pass. The two negative fixtures fail with
exactly the expected moved-repository and missing-ownership diagnostics. The
snapshot, 124-comment ledger and generated 106-function mapping also match.
The same **37 of 37 tests** also pass with `-gc none` and GCC AddressSanitizer
using `detect_leaks=0:halt_on_error=1`: no AddressSanitizer access/free errors
and no allocator diagnostics were reported. Both runs used the pinned,
unmodified compiler and retained every production definition.

Reproduce the native runtime and sanitizer checks from the repository root:

```sh
export TMPDIR="$PWD/.tooling/tmp"
export VMODULES="$PWD/.tooling/vmodules"
mkdir -p "$TMPDIR" "$VMODULES"
V=/path/to/pinned/v
"$V" -ownership -no-skip-unused -cc gcc -no-parallel -stats vcswrite/runtime_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 \
  "$V" -ownership -no-skip-unused -cc gcc -no-parallel -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' -stats vcswrite/runtime_test.v
python3 vcswrite/generate_mapping.py --check
```

AddressSanitizer validation disables leak reporting and checks access/free
errors; it is not a claim of exhaustive leak freedom. The source audit and
registered ownership gate are maintained by the repository's central scripts.
