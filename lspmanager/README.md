# Native LSP manager

Port of rank 4, `crates/ide-lsp/src/lib.rs`, at OpenIDEA commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3`: 4,788 lines, 177 named functions
including 11 test/context functions, and 375 comments. `translation.json`
maps every source function and declaration; `source_comments.v` retains every
source comment in source order. The ledger is checked independently against the
unchanged Rust snapshot.

## Ownership and concurrency

The module requires `v -ownership`. `LspManager` is an explicitly clonable
`sync.arc.Arc` owner. A capacity-one owned channel serializes access to mutable
manager state. Snapshots clone the data they retain; they never return a borrow
that outlives a state lock. Separate gates serialize document changes and
reconfiguration. Native workers own manager/token clones and return owned
answers through channels. Ordered answer channels preserve Rust `join_all`
result ordering while work runs concurrently. Implementation batches keep the
source's concurrency limit of four.

Launch callbacks and supervisors retain `Weak` handles, so a long-lived
connection does not create an ownership cycle. Dropping the final manager owner
cancels starts and asks its transport adapter to kill every owned live peer.
Explicit `shutdown_all` performs the graceful shutdown/exit sequence first.
Externally owned connections are disconnected rather than asked to shut down.

The Rust fallback Tokio runtime has no separate runtime object in this port:
V's native `spawn` workers implement the same independently scheduled work.
The port uses result channels instead of arrays of `thread OwnedStruct` because
the pinned compiler's ownership C generator emits incorrect destructors for
the latter. Ownership checking stays enabled throughout.

Project integration uses an explicitly owned `HookContext`. Its eight methods
cover configuration, preparation, server selection, edits, shared workspaces,
watch roots, reference candidates and project exclusions. A dispatch retains
an Arc snapshot while the state gate is released, so a hook may re-enter or
clear its registration. Replacing or clearing a context releases its last
retired owner outside the state gate; context destructors may also re-enter.
Clearing restores the legacy function hooks and refreshes their watch roots.
Plain legacy callbacks remain supported; store owning callback environments
in `HookContext` rather than implicit closure captures, which the pinned
compiler does not reliably destroy.

Concrete Arc-array cleanup and scoped dispatch cleanup are explicit because
the pinned generator omits some inferred destructors for this interface-bearing
generic payload. The tests require final strong counts to return to their
original values. `-no-skip-unused` also prevents private custom Drop functions
from being pruned while generic Arc cleanup still references them.

## Implemented behavior

Server routing preserves workspace and content roots, shared JDT workspaces,
linked external Maven roots, root markers, definition ordering, fallback and
replacement rules, and the external Go document routing cases from upstream.
Lifecycle code enforces project execution permission, generation guards,
lazy starts, initialization, settings changes, restarts, fallback takeover,
supervision and shutdown. Settings merging and the removed-Java-source-path
restart predicate are small native adapters for the sibling helpers needed by
the source file.

Document synchronization maintains UTF-16 IDE positions and converts them to
UTF-8/UTF-32 server coordinates. Incremental ranges are computed against each
preceding edit. Out-of-sync edits request the full document once; full-sync
payloads are reused within the notification batch. Generation checks prevent
changes/saves/closes from reaching an instance that never opened a document.
Watched-file notifications suppress creation/change events for synced open
documents while preserving deletions.

Requests preserve source ordering and error aggregation: any success wins;
cancellation takes priority only when every server failed. Completion, inline
completion, code actions, lenses, links, colors, symbols and hints merge
answers; navigation and the first-answer features preserve their selection
rules. Content-modified retries apply to both initial and widened rename
queries. Java implementations and classified usages retain early results,
dependency searching and standard-protocol fallback. Incoming call hierarchy,
references and rename retain their explicit scope-expansion boundaries.
Rank 57 implements response conversion in this module, including UTF-16
positions, completion item defaults, and workspace edit version guards.

Virtual-document code preserves server origins, bounded caching, archive
invalidation, archive/source lookup, attached-source encoding updates and
refetching. File-operation requests temporarily open an appropriate file and
close it after the request. Native events carry status, diagnostics and
dependency failures to the existing `ui2` integration; no UI module or web
renderer is translated here.

## Explicit external dependencies

`Services` is the boundary for unported Rust modules, not a fake language
server. Its defaults report a missing-dependency error. Supply adapters for:

- Process/TCP launch, request/notification transport, deadlines, cancellation,
  closing and killing connections. `Services.launch` receives a `LaunchContext`
  exposing generation-checked server-to-client requests, notifications and
  stderr. Its ownership is weak and safe to retain in a native transport.
- The sibling server crash/backoff policy through `Services.on_closed`, which
  receives the actual exit code and returns an optional retry duration. The
  manager does not invent a retry count or silently simulate a successful
  restart when that policy is unavailable.
- Sibling `injections`, `scope`, `pull`, language-specific support,
  library/archive IO, file-operation filter matching, watcher matching and
  client-handler methods through `Services.external`.

External calls carry the exact Rust helper name and an owned JSON record.
Wire values remain JSON at these explicit dependency boundaries; live
documents, server state, positions, locations, lifecycle data, references,
virtual documents and cancellation are typed V values. In addition to named
transport callbacks, a scope adapter returns `queryAgain`, `incomplete` and
lease information from `scope::open_candidates`; the manager reruns its native
query and releases the lease through `scope::close_transient`.

The imported scope and external-project engines can call the manager's typed
`candidates(query, cancel)` and `project_excludes()` entry points. They dispatch
to the project's owned weak context; a cleared/expired project yields empty
results. Candidate discovery receives the real borrowed cancellation token.
Scope filtering, transient document IO and the external-project engine remain
separate imported modules.

Unimplemented optional language integrations are skipped where upstream has a
fallback. Required conversion/IO operations return their dependency error.
When requested scope expansion is unavailable, the in-scope answer carries an
explicit incomplete reason. This is a compilable backend port, not a complete
standalone language-server transport or IDE.

## Validation

```sh
v -ownership -cc gcc -no-skip-unused -o bin/check_lspmanager cmd/check_lspmanager
v -ownership -cc gcc -no-skip-unused -o bin/lspmanager_tests lspmanager/runtime_test.v
v -ownership -cc gcc -no-skip-unused -o bin/lspmanager_context_tests lspmanager/context_test.v
./bin/check_lspmanager
./bin/lspmanager_tests
./bin/lspmanager_context_tests
```

Tests include all upstream embedded tests, ownership transfer to native
workers, UTF position conversion, invalid-edit recovery, cancellation and
outcome ordering, generation-aware document sync, stale retries, cache limits,
watched-file deletion behavior, settings merge/source-path removal, retrying
the widened rename query, Angular scope isolation, weak launch callbacks and
the exit-code policy boundary, live settings reconfiguration versus source-path
removal restarts, startup ordering for JDT and Arduino capability hooks, lossless
SDK configuration snapshots, and owned hook dispatch/replacement/re-entry/final
release. The two native test files contain 25 tests. Repository-level fixtures separately check
valid manager/config/token cloning and reject use of an owned root after move.
