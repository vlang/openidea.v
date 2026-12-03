# Agent worktrees and turn rollback

This module translates rank **33**, `crates/ide-agent/src/worktree.rs`, from
[`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`](https://github.com/l0ng-ai/openidea/blob/37e2e250e935cbf0f8db9d00535bae027d5045f3/crates/ide-agent/src/worktree.rs).
The exact snapshot is `reference/ide_agent_worktree.rs`: **87,285 bytes,
1,947 lines, 89 named functions, ten non-module declarations and 175 comments**.
The functions comprise 60 production functions, 26 tests and three test helpers.
Every selected function has a native target. `translation.json` records the
reviewable mappings and source SHA-256; `source_comments.v` preserves the exact
upstream comments in source order.

## Native behavior

`Worktrees` creates named linked worktrees, chooses branch-safe unique names,
resolves requested bases, and removes worktrees with the source's retry policy.
If Git registration is broken, removal can still delete a strict descendant
of the supplied worktrees folder. `TaskBase` represents either an isolated
worktree with a mandatory base revision or a local checkout with an optional
task-start revision. Its change, grouped-history and revision methods preserve
the distinction between agent commits and subsequent user commits.

Nested projects retain a base path and each repository's HEAD. The innermost
repository owns a path, including deleted paths. Attribution restricts diff
queries to the repositories that own touched files when displayed paths can
round-trip to their real roots. Otherwise it retains the source's full-read
fallback. Parent repositories omit nested repositories' folders and changes;
returned changes are deduplicated and sorted by their task-relative names.

`accept` copies task changes into the checkout while preserving the checkout's
own edits. An unreadable existing file differs from an absent file. A checkout
containing the base text with CRLF line endings remains eligible for acceptance.
For a case-only rename on a case-sensitive filesystem, both old and new paths
are checked before either is changed; the new version is written before the
old path is removed. On a case-insensitive filesystem, the existing file is
renamed in place and then refreshed.

Both sides of acceptance are confined to the canonical repository root.
Direct symlinks, resolved escapes through ancestors, names that resolve into
`.git`, and repository metadata directories are rejected. The path helpers
retain Rust's component-based prefix comparison, absolute right-hand joins,
Unix backslash filenames and alternate spellings of deleted files through a
canonical parent. Canonicalization fails explicitly when the OS cannot resolve
the path; it does not silently substitute the unresolved input as a successful
canonical root. Narrow native OS helpers supply canonical paths and nanosecond
metadata, and close their handles before returning.

Windows canonicalization follows the pinned
[`dunce` 1.0.5 prefix policy](https://docs.rs/dunce/1.0.5/src/dunce/lib.rs.html):
only safe verbatim disk paths are simplified. Verbatim UNC paths and disk paths
with reserved names, unsafe endings or excessive UTF-16 lengths retain their
prefix, preserving their actual target. Appending to a verbatim root retains
Rust's path-component rules. Windows direct-link detection checks the reparse
tag's name-surrogate bit; ordinary cloud/WOF reparse points are not rejected
merely for carrying a reparse attribute. Missing trailing path components and
parent components survive ancestor resolution. Native metadata and
canonicalization reject interior NUL before crossing the C string boundary.
The Windows string boundary requires valid Unicode; unpaired surrogate names
fail explicitly instead of being replaced with a different path.

`snapshot` collects paths and stamps without diffing untracked content.
`save_before` protects existing user changes up to the source's 8 MiB limit.
`start_turn` shares unchanged copies between turns using the original BLAKE3
path/stamp naming format. Legacy task copies retain Rust DefaultHasher's
zero-key SipHash-1-3 names. `prune_turn_copies` keeps all copies referenced by
the supplied turns and removes the rest best-effort.

`plan_restore` and `rewind` finish their reads and validation before any file
is changed. Missing required user-edit copies fail the complete plan.
`put_back` applies all removals before writes, so case-only renames return to
their original spelling, and restamps only exact restored pre-task copies.
Turn changes include both filesystem-state changes and files in commits made
since the recorded HEAD. Binary content has zero line counts; text counts
aggregate the imported exact Histogram hunks.

The case-only comparisons used by acceptance and rewind reproduce Rust's full
Unicode lowercase behavior, including dotted `İ` expansion and contextual
Greek final sigma. `unicode_source.json` retains the exact Rust 1.96 / Unicode
17 source identity and compressed property data, with `unicode_license.txt`.
The runtime uses generated native tables, with no Python or Rust process.

## Persistence and typed errors

`TurnStart.to_json()` and `decode_turn_start()` implement the persisted Rust
serde representation. Use these methods for persistence; generic V JSON would
serialize the native helper records differently.

| Source value | Persisted representation |
| --- | --- |
| Absent `head` | Field omitted; JSON null is accepted when decoding |
| Empty `heads`, `before` or `saved` | Field omitted |
| `changed = None` | Field omitted; JSON null is accepted when decoding |
| `changed = Some(empty)` | `"changed": []` |
| `stamped = false` | Field omitted |
| Absent `Stamp` | `null` |
| Present `Stamp` | `[u64_length, u128_nanoseconds]` with integer JSON tokens |

The native `Stamp` uses a presence bit and two unsigned 64-bit timestamp limbs.
The lexical JSON scanner and decimal conversion preserve all 128 bits without
floating-point conversion. Ordered map/set output follows Rust's BTree order.
The reader rejects duplicate known struct fields, wrong types and numeric
overflow; nested map duplicates retain the last value, as Rust maps do.
Unknown fields are skipped without numerically rounding their contents.

`WorktreeError` preserves the selected source's `unavailable`, `not_found`,
`invalid` and `internal` categories. Imported failures propagate as their
original `IError`. Application error codes are separate from OS NotFound, which
the removal retry loop treats as success.

## Imported services and integration

`new_worktrees(Services{...})` consumes the service owner. `Services.context`
retains any backing state, and callbacks borrow that context and their inputs.
Callbacks must return owned records; borrowed references must not escape a call.

The default native adapters use the existing `gitcli` argv transport for
repository discovery, HEAD/branch identity, merge-base, worktree add/remove and
literal-path blob reads. Branch identity is shortened from a full
`refs/heads/` reference so a same-named tag cannot change it. Repository records
carry the root, metadata directories, optional Git executable and execution
permission. Discovery returns an empty or single-repository array; the
selected wrapper enables execution in exactly the routes that Rust does.

Fourteen genuine imported primitives remain explicit typed boundaries:

| Services callbacks | Imported responsibility |
| --- | --- |
| `repositories` | Complete nested-repository discovery and exclusions |
| `status` | Staged/unstaged status, absolute paths and rename origins |
| `diff_worktree`, `numstat_worktree` | Base-to-worktree changes and statistics |
| `log`, `commit_files` | Ordered commit history and each commit's changed files |
| `diff_numstat`, `diff_revisions` | Revision-to-revision statistics and changes |
| `line_diff` | The exact upstream Histogram hunk algorithm |
| `load_encoding`, `encoding_for_label`, `detect_encoding` | Live-document encoding, label aliases and encoding detection |
| `decode` | `encoding_rs::Encoding::decode`, including BOM override |
| `decode_raw` | Repository raw decoding with only a matching BOM stripped and no BOM override |

These defaults fail explicitly: fallible callbacks return an unavailable-adapter
error and infallible callbacks panic. Supply the actual sibling engines before
using routes that need them. The port does not claim a complete IDE or an
automatic bridge to the existing agent manager.

The two decoders are intentionally distinct. `turn_text` uses `decode` for a
saved turn's bytes; `file_at` uses the repository `decode_raw` contract. For
example, selecting Windows-1252 while the bytes begin with a UTF-16 BOM must
dispatch different decoding behavior. The source's `From<&Encoding>` carries
no ASCII conversion, and this port does not add one.

The regression fixtures use real temporary Git repositories and deterministic
test adapters for these external services. Their Git parsing and small LCS
fixture are confined to `runtime_test.v`; they are not production substitutes
for the full status/history/Histogram engines.

## Ownership and validation

All production definitions require `v -ownership` and are compiled with
`-no-skip-unused`. Public operations borrow worktree services, paths and
snapshots; returned changes, plans, bytes and persisted records own their
storage. Task constructors consume their path/revision inputs. `IClone` gives
independent maps, arrays and strings. `TaskBase.cwd()` returns an owned path
snapshot instead of allowing a borrowed field to escape. Windows lock tests
transfer an owning `Drop` resource to the releasing worker.

The positive ownership fixture exercises consuming task construction,
independent snapshot clones and wide-timestamp persistence. The moved-root
fixture requires the specific moved-value diagnostic; the missing-ownership
fixture requires the module guard.

Run these commands from the repository root. Use writable temporary and module
cache directories; the ignored `bin/rust_ports` tree can hold both:

```sh
mkdir -p bin/rust_ports/tmp bin/rust_ports/vmodules
export TMPDIR="$PWD/bin/rust_ports/tmp"
export VMODULES="$PWD/bin/rust_ports/vmodules"
```

```sh
python3 scripts/generate_agentworktree_mapping.py --check
python3 agentworktree/generate_unicode.py --check --verify-all
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel -nocache' --modules agentworktree --mode all
```

The native runtime suite has **36 test functions**, retaining all 26 source
tests and ten additional focused regressions. It covers nested ownership
restriction, worktree baselines and history, copy sharing/pruning, CRLF and
rename acceptance, metadata/link confinement, local user changes, atomic
restore planning, exact serde/u128 values, distinct decoding contracts and
typed errors. The two Windows-only tests preserve real file sharing locks and
8.3 metadata aliases; their assertion bodies require Windows. The unreadable
file test retains the source's explicit skip when the current account can
still read the protected file.

The Windows prefix and reparse-tag policy regressions also execute on Linux.
They cover safe and unsafe disk prefixes, verbatim UNC, reserved filenames,
UTF-16 length boundaries, mixed-separator joins, and surrogate versus ordinary
reparse tags. A guarded Windows helper additionally checks an actual directory
whose name ends in a dot. Filesystem regressions cover missing trailing
components and embedded-NUL rejection.

The Windows bodies can be checked from Linux with:

```sh
/path/to/v -path '@vlib|.|@vmodules' -os windows -ownership -no-skip-unused \
  -check agentworktree/runtime_test.v
```

The Linux memory-safety gate builds the same runtime suite without garbage
collection and with AddressSanitizer:

```sh
/path/to/v -path '@vlib|.|@vmodules' -ownership -no-skip-unused \
  -cc gcc -no-parallel -nocache -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' -o bin/rust_ports/agentworktree_asan agentworktree/runtime_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 bin/rust_ports/agentworktree_asan
```

The native runtime suite, ownership fixtures and this sanitizer run pass with
the unmodified pinned V 0.5.2 compiler at `675daad7e308485b49b6dee6b499df8dc628dcc0`.
The sanitizer run exits successfully with an empty runtime log. Windows
assertion bodies pass the cross-platform ownership check described above.

Leak detection is disabled, so this gate does not establish leak freedom.
Source inventory and mapping checks establish traceability rather than a proof
of semantic equivalence. Windows runtime behavior and the remaining imported
IDE services require their own integration environments.
