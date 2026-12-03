# Database connections and statement execution

Native V translation of rank **26**, `crates/ide-db/src/conn.rs`, from
`l0ng-ai/openidea` at `37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The unchanged snapshot is `reference/ide_db_conn.rs` (92,295 bytes, 2,202 lines).
This module requires `v -ownership`.

## Translated behavior

The source inventory has **109 function bodies**, including the SQLx handle/manager macro bodies
shared by PostgreSQL and MySQL, **18 embedded tests and three test helpers**,
26 non-module declarations, and 115 comments. Every inventoried function and
declaration has an explicit target in `translation.json`; `source_comments.v`
retains every original comment in source order.

The implementation includes:

- Connection setup and property validation for PostgreSQL, MySQL, SQLite,
  SQL Server, Oracle, ClickHouse and Snowflake; typed TLS settings, certificates,
  connection timeouts, statement cache options, startup ordering and StarRocks
  handshake flags.
- PostgreSQL startup read-only verification, the precise pooler-error hints,
  login-only TLS retry, and fallback to protected transactions after a rejected
  startup parameter. The fallback removes the checkbox-supplied parameter while
  retaining user properties and disables statement caching. MySQL TLS and legacy
  EOF retries remain bounded and ordered. SQL Server preserves its single
  connection redirect and encryption/certificate policy.
- Native shared pool and exclusively owned held-connection lifetimes, a maximum
  of four ordinary physical connections, validation at checkout, closure,
  discarding and cancellation-aware checkout. Physical session context survives
  checkouts. Oracle acquisition transfers the sibling engine's context and
  returns or discards that exact held resource through its explicit adapter.
- Statement context invalidation and restoration, MySQL transaction tracking,
  reopening when an absent default database cannot be restored with `USE`,
  and rejection of that reopening while a transaction is active.
- Streaming result drainage with skipped rows left undecoded, one lookahead row
  retained for the next page, affected-row aggregation, SQL Server result
  metadata, empty-query-result column preparation, and execution/fetch timing.
- Text/binary/NULL cell conversion, uppercase binary hex, invalid-UTF-8 display
  versus catalog behavior, and SQL Server integer, float, money, exact decimal,
  GUID, XML, date, time and offset-date conversion. Decimal coefficients retain
  the full signed 128-bit range as decimal text at the driver boundary.
- UTF-16 cell limits that preserve characters and surrogate pairs, original
  lengths and client-compatible FNV-1a hashes.
- Server cancellation and held-resource disposal, protected PostgreSQL
  transaction sequencing, edit transaction expected-row checks, rollback after
  failure, SQL Server discard after failed rollback, and MySQL's accepted
  zero-affected-row edit case.
- PostgreSQL workspace reads with transaction read-only verification, safe
  backend cancellation ordering, an overall 30-second read budget, and bounded
  cancellation/rollback cleanup. Successful rollback never sends a later
  PID-based cancel after the backend may have returned to a pooler.

`dbsql` supplies the already translated identifier quoting and schema-selection
statements. `types_d_ownership.v` carries the required typed source settings and
native driver/result records; it does not import `dbmanager`, so the two modules
can be connected through a subsequent manager adapter without a dependency
cycle.

## Driver and sibling integration boundary

`connect(source, password, root)` uses explicit unavailable driver defaults.
`connect_with_services(..., services)` installs a `Dependencies` owner containing
native callbacks. `from_engine` transfers a JDBC, Oracle, ClickHouse or Snowflake
pool opened by its sibling module, corresponding to constructing the source's
public `Pool` variants. No default callback opens a connection or reports a
successful query.

SQLx, bb8 and Tiberius wire implementations are not present in this repository.
The sibling `oracle`, `clickhouse`, `snowflake`, `jdbc`, `split`, `pg_read_only`,
`workspace_input` and `ide_ssh` implementations also remain explicit integration
boundaries. Their primitives are individually named in `external_placeholders`;
none is mapped as an implementation of a selected-source body. Unconfigured
fallible operations return named `unavailable` errors. Optional release hooks
are empty only because an unconfigured service cannot have allocated a resource;
a missing engine-closed lookup returns true.

The callback contracts are precise:

1. `Services` retains its concrete `BackendContext` through an `Arc`; every pool
   and held connection retains that owner. Numeric identities represent native
   resources owned by that context. `connect` creates one ordinary connection
   or a sibling-engine pool, and `disconnect` releases it exactly once.
2. Ordinary `connect` consumes only `ConnectOptions` as driver settings. The
   module runs its selected-source startup and context logic. Sibling-engine
   connection callbacks receive the full typed source/setup records and own
   their engine-specific connection setup.
3. `stream_open` returns a stream identity and SQL Server metadata.
   `stream_next` returns one typed row, affected-row marker or end marker;
   `stream_close` releases the stream. Raw cells expose SQL NULL, text decoding,
   bytes and SQL Server typed values separately. Driver errors retain their
   structured category/code for retry and error mapping.
4. `engine_acquire` returns an Oracle physical identity and its `Context`.
   `engine_release` receives both the pool and physical identities plus a
   discard flag. Ordinary release and discard do not close the shared pool.
5. PostgreSQL `pg_startup`, `pg_validate`, `pg_check_single`, `pg_start`,
   `pg_end` and `pg_select_path` are separate imported policy primitives.
   The holder validates protected statements before the server check; startup
   initialization calls the source's separate single-statement check.
6. Potentially blocking callbacks must execute on the integration's worker or
   executor, respond to the cancellation token, and enforce
   `token.remaining_ns(per_call_timeout_seconds)`. A nonzero `deadline_ns` is an
   absolute monotonic deadline and must not be reset on each callback.
   `is_cancelled()` distinguishes explicit cancellation from `is_expired()`;
   `check()` reports the appropriate error. All workspace-read primitives share
   one token; rollback and cancellation cleanup receive independent bounded
   tokens. An adapter that ignores these obligations cannot provide the source's
   asynchronous cancellation or timeout behavior.

The native tests use deterministic primitive adapters, plus a real closed local
TCP port for SQL Server connection-error propagation. They establish selected
source control flow, formatting and resource ownership. They do not establish
real PostgreSQL/MySQL/TDS/SQLite/Oracle/HTTP/JDBC protocol interoperability,
TLS negotiation, authentication, vendor SQL parsing or a functioning database
manager integration.

## Validation

The runtime suite has **32 tests**, including all 18 embedded source tests.
Additional cases exercise paging carry, context reset and transaction flags,
PostgreSQL retry/verification distinctions, cancellation-before-discard, bounded
MySQL retries, expected-row rollback, Oracle engine context/release, a shared
workspace-read deadline, cancellation while pool slots are busy, empty-result
metadata, closure and unavailable defaults.

The registered ownership fixtures run an independent result snapshot and
cancellation-owner handoff, reject reuse of the consumed `Fetched` result, and
reject building without ownership checking. Whole-module builds retain every
function with `-no-skip-unused`.

Run from the repository root with the pinned compiler documented in
`OWNERSHIP.md`:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel -nocache' --modules dbconn --mode all
python3 dbconn/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The additional memory-safety run uses the same runtime suite with `-gc none`
and GCC AddressSanitizer:

```sh
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 \
  /path/to/v -ownership -no-skip-unused -cc gcc -no-parallel -nocache -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' -stats dbconn/runtime_test.v
```

Leak reporting is disabled in this diagnostic run; it checks invalid memory
access and frees, not exhaustive leak freedom. No compiler modifications or
disabled ownership checks are required.
