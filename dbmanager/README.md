# Database manager

Native V translation of rank **20**, `crates/ide-db/src/lib.rs`, from
`l0ng-ai/openidea` at `37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The unchanged source snapshot is `reference/ide_db_lib.rs`. This module requires
`v -ownership`.

## Implemented behavior

The selected source has 103 named functions, including eight embedded tests and
one test fixture helper, 28 non-module declarations, and 179 comments. Every
function and declaration has an explicit native target in `translation.json`.
The complete original comments are retained in `source_comments.v`.

The native manager implements project/global source precedence, source-list
partitioning and updates, folder cleanup, visibility-only connection retention,
source-change reconciliation, saved-credential migration and deletion, session
secret precedence, Snowflake/JDBC credential isolation, and SSO token retention.
It also implements the selected source's SSH/test-connection/tool sequencing,
read-only checks, database creation and drop ordering, catalog conversions,
foreign-key grouping, PostgreSQL legacy catalog retry, DDL construction,
completion limits, cursor routing, manual transactions and console identity
checks, statement history, explain sequencing, table paging, and edit batching.
SQL generation reuses the existing `dbsql` translation.

The history recorder runs on a native worker with an ordered, unbounded queue;
callbacks run outside the queue's short critical section. Final manager release
drains the queue. Keep-alive workers retain only a weak pool reference between
ticks and stop after pool closure or final release. Monotonic deadlines preserve
the configured cadence while pings run. A tick more than five milliseconds late
starts a new cadence, matching Tokio's `MissedTickBehavior::Delay`; the first ping
still waits one interval. A source invalidation also
prevents a connection already opening with old settings from being published.

`types_d_ownership.v` preserves the selected source's metadata records.
`imported_types_d_ownership.v` defines the typed records needed at sibling-engine
boundaries, including SQL NULL cells, optional affected-row counts, complete
query timing and truncation metadata, catalog timestamps, and flat plan nodes.
The existing generated bindings remain the host's wire-format boundary.

## Integration boundary

`new(root, passwords, history)` constructs a manager with explicit unavailable
services. `with_dependencies(root, passwords, history, services)` installs native
adapters. No database or tunnel is opened by the default services. Source-file
loading/saving, OS credential storage, database drivers and pools, SSH, external
tunnel/JDBC approval, filesystem watching, history/catalog storage, execution-plan
parsers and client-tool execution belong to sibling Rust modules that were not
selected in this rank. Their 70 typed primitive boundaries are listed separately
in the mapping; none is counted as a translated selected-source function body.

Fallible unconfigured operations name the missing primitive in an `unavailable`
error. Optional credential/token lookups report absence, and release callbacks
for resources that cannot have been allocated are empty. The callbacks must be
installed for a functional database connection. The manager does not substitute
an in-memory database, save passwords in plaintext, or execute an external
program as an implicit approval.

The callback contracts are:

- `Dependencies.context` transfers into an `Arc` owner. Each callback receives a
  temporary borrow. A callback must retain its own explicit owner if it starts
  work that outlives the call.
- `connection` and `open_pool` return a retained `PoolSpec.handle`; the final
  `Pool` owner invokes `pool_release` once. `pool_close` closes a pool without
  consuming its reference. The manager retains published connections and drops
  retired owners outside its state gate.
- `acquire` returns a held connection. A `cursor_start` query consumes that
  handle, including on failure. Ordinary held queries remain owned by the
  manager until `held_release`; cancellation sets its `discard` argument.
- Session primitives implement the imported reusable manual-session owner.
  `finish` preserves manual mode; `rollback_release` releases the session.
  PostgreSQL console entries remain distinct from source-wide sessions.
- Source, credential, history and catalog callbacks receive a `StoreScope`
  containing both the storage location and project/global scope. App-wide file
  paths do not collapse two projects' histories or credentials.
- `watch_start` owns its `ChangeSink` until `watch_stop`. `SourcesWatch` retains
  the dependency owner for the whole watcher lifetime.

These are synchronous native callback boundaries. Integrations should run
potentially blocking operations on their worker/executor and retain cancellation
and resource owners as specified. The translated manager's ordered history and
weak keep-alive workers are native threads.

`ConsoleId` snapshots borrowed constructor inputs instead of retaining Rust-style
borrowed string slices through cursor or callback lifetimes. Cloning a console,
source or metadata record preserves independent owned strings and containers.

## Validation

The 27-test native runtime suite exercises the selected source's eight embedded
scenarios against explicit deterministic sibling-engine fixtures. It also checks guarded-script
rollback, stale transaction modes, protected cursor paging, held-connection
cancellation/discard, read-only database mutations, default-schema completion
limits, legacy catalog errors, table metadata fallback, DDL metadata, empty
DuckDB schemas, source invalidation during connection opening, ordered project
history and final callback-owner release, and weak keep-alive lifetimes. A
deterministic deadline regression covers ordinary ping duration, the five-millisecond
missed-tick boundary, and rescheduling after a slow ping without long sleeps.

The credential-store migration and tunnel/JDBC approval implementations in the
tests are **fixtures for unported sibling engines**. These tests establish
manager orchestration and contract behavior; they do not establish real database,
OS keychain, SSH, tunnel-process, filesystem-watcher or JDBC integration.

Run from the repository root with the documented compiler:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc -no-parallel' --modules dbmanager --mode all
python3 dbmanager/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The ownership fixtures cover independent source/console snapshots, surviving
manager clones, rejection of source-list reuse after transfer, and the required
ownership-mode guard. The preceding 26-test runtime suite also passed an AddressSanitizer
build with `-ownership -no-skip-unused -gc none` and `detect_leaks=0`; this checks
invalid memory access and resource lifetimes, not leak freedom. Native builds retain all definitions with
`-no-skip-unused`; no compiler patch or disabled ownership check is used.
