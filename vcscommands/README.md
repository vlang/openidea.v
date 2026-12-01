# Native VCS host commands

This module translates rank 13, `crates/ide-host/src/ops/vcs/commands.rs`, from
OpenIdea commit `37e2e250e935cbf0f8db9d00535bae027d5045f3`. Its exact
123,955-byte, 3,450-line input is preserved in
`reference/ide_host_ops_vcs_commands.rs`.

`translation.json` maps all 161 source function bodies and all 19 declarations
to native V definitions. The source has no embedded tests. `source_comments.v`
preserves all 144 original comment tokens, with source positions and hashes.
`generate_mapping.py --check` independently checks the complete function and
declaration mapping and the ordered command domain against that snapshot.
The inventory establishes source coverage; runtime regressions exercise the
native behavior separately.

## Implemented behavior

The module owns repository and backend routing, grouped changes, project and
external-log access, revision documents, patch selection/preview/application,
Shelves, branch and history workflows, remote-operation dispatch, worktree
orchestration, commit-message watching, and interactive rebase prompt handling.

Repository grouping preserves first-selection order. Selecting a nested
repository's directory itself routes through its containing repository, as in
the source repository index. External-log file queries choose the deepest
matching path component prefix; explicit log queries require an exact root.
Path matching treats repeated separators and `.` lexically, retaining `..` and
avoiding an unintended symlink canonicalization. Registered repository lookup
also performs the source's filesystem canonical fallback.

Patch previews preserve absent mappings separately from explicitly supplied
empty mappings. Explicit patch bases must be absolute ancestors of the project
root. Mapped destinations are validated before mutation. Applying multiple
patch groups holds one disk-sync scope, continues after repository failures,
and aggregates applied files, conflicts, conflicted repositories and typed
errors. Shelving captures every selected group before writing the Shelf and
reverting files; unshelving validates all destination repositories before the
first application and keeps conflicted Shelves intact.

Remote dispatch covers every `RemoteOp` variant and preserves tag settings,
push inspections, force/lease options, background fetch report policy, Shelf
batch scope and history labels. Local operations preserve empty cherry-pick
counts, rebase state checks and rewritten history results. Worktree creation
returns copy/setup warnings after a successful checkout without repeating the
checkout. Ignore-file updates refresh rules and events even after a write
failure, after releasing disk sync.

Git revision URIs accept at most 32,768 ASCII hex characters, require even
length, validate UTF-8 JSON and required string fields, and ignore the display
suffix. Revision documents retain encoding labels, matching BOM detection,
first-line language detection, absence and reload support. Native Git discovery
and version checks preserve the lazy process cache, environment/PATH/fallback
selection, `LC_ALL=C`, null stdin, output validation and an argv-based child
process that drains stdout and stderr while running.
Staged text limits use bytes and run before project lookup.

## Native integration

`Host` owns project registrations, auxiliary-window ownership, external logs,
request scopes and cancellation. `ProjectConfig` is an owned snapshot of the
application's current repository/configuration state. The application can
replace it with `Host.add_project` after repository or settings changes. The
repository refresh service performs live discovery in the underlying backend;
applications should publish that result before starting subsequent commands.

The selected Rust file imports implementations from `ide_vcs`, the parent
Project, VFS and encoding, patch/Shelf engines, SSH, worktree setup and the rebase
editor registry. Those remain explicit native dependencies. `Services` owns an
Arc-backed `ServiceContext`; its `call` method receives a typed `RepoRequest`,
a borrowed live cancellation token and a borrowed output endpoint, and returns
a typed `RepoReply`. `RepoOp` names imported primitives rather than selected
host commands. Missing required primitives return an `unavailable` error that
names the operation; native policy decides which source-defined failures can
be ignored or aggregated.

The DTO surface retains complete dependency declarations and native integer
widths. `dependency_types.json` records exact source excerpts for 149 pinned
local/imported types, including full error payloads, update/push reports,
revision/blame data and patch/Shelf records. Fallible optional results use
`Maybe[T]`, an owned zero-or-one-element container, because the pinned compiler
does not represent `Result<Option<T>>` as `!?T`. An empty array inside a present
result remains distinct from absence. Native strings and arrays are owned;
borrowed input retained by an adapter must be explicitly cloned.

Two imported operations have explicit native API adaptations:

- `vcs_diff_hunks` receives `&Services` for the imported Histogram line-diff
  engine. A missing engine is an error; the module does not replace its diff
  algorithm with a different one.
- The blocking rebase editor engine uses start/poll/answer/finish primitives and
  an owned operation handle. Native code validates the expected state, numbers
  prompts monotonically, registers each reply slot before delivering the
  prompt, waits for the answer, preserves cancellation and determines the final
  HEAD result. The application supplies the engine and window/request/index
  reply registry.

Adapters must implement begin/end recording and disk synchronization as real
resource scopes. Finalization receives an uncancelled token, so cancellation of
work does not suppress cleanup or the source's final history label. A watcher
adapter owns its native watcher until `watch_close`; it uses the bounded
`WatchSignal` to notify the native 150 ms debounce loop. Required imported
operations receive live cancellation even while blocked and should honor it.

`command_descriptors` preserves the source `vcs_commands` domain: 141 commands,
81 requiring trust and 60 allowed in Restricted Mode. A native dispatcher calls
`authorize_command` before invoking a typed function. This is necessary for
commands whose Rust body relies on the command macro for its trust check.
Dynamic RPC decoding remains part of the imported command framework; this
module implements no browser UI.

## Ownership and cancellation

Compile with `-ownership`. The module guard rejects an import without that flag.
`Host`, `Project`, service contexts and cancellation tokens retain explicit
shared owners. Short state changes are serialized through capacity-one
channels; callbacks execute after the state has been returned. Custom `Drop`
implementations release their complete owned state and reset remaining fields.

Cancellation follows the Host contract: early cancellation is remembered for
120 seconds with a 1,024-entry limit and consumed once, replacing a request
cancels its previous token, auxiliary-window requests follow their owner,
closing a project cancels its scoped requests, and execution requests in a
restricted project start cancelled while read requests remain available.

The pinned compiler requires `-no-skip-unused` to retain private destructors
called through generated Arc/interface code. Sum-type clones use explicit
variant construction. Owning map values are cloned from direct borrowed entry
lookups, avoiding the compiler's temporary cleanup of an alias created by an
`or` expression. Optional values that need repeated access use explicit copies
or owned zero-or-one records. Ownership checking and destructor execution remain
enabled throughout.

## Verification

The runtime suite covers routing and repeated registry reads, URI/encoding/BOM
behavior, patch options and aggregate failures, Shelf validation, remote reports
and progress delivery, history guards, worktree warnings, byte limits, domain
trust policy, deep variant clones, all request-lifecycle rules, cancellation
while an imported operation is blocked, watcher debounce/deduplication/cleanup,
rebase registration-before-prompt ordering, final HEAD results, real executable
version validation and discovery caching, and final service
owner destruction. Imported Git/network/encoding engines are deterministic typed
fixtures in these tests, rather than claims of end-to-end backend coverage.
Windows-specific path/executable behavior is not exercised on Linux.

From the repository root with the unmodified pinned compiler
`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed`:

```sh
v -ownership -no-skip-unused -cc gcc -check cmd/check_vcscommands
v -ownership -no-skip-unused -cc gcc -o bin/check_vcscommands cmd/check_vcscommands
./bin/check_vcscommands
v -ownership -no-skip-unused -cc gcc -o bin/test_vcscommands vcscommands/runtime_test.v
./bin/test_vcscommands
python3 vcscommands/generate_mapping.py --check
```

`tests/ownership_rust/vcscommands_*` contains a valid cloning/cancellation
fixture, an owned-path use-after-move rejection, and the mandatory ownership
mode rejection. The root validation driver checks their exact diagnostics.
