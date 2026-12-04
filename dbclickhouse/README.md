# ClickHouse HTTP pool and streamed results

Native V translation of rank **42**, `crates/ide-db/src/clickhouse.rs`, pinned to
OpenIDEA commit `37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The unchanged reference snapshot contains 81,004 bytes and 1,741 newline-delimited
lines. Its inventory has **67 functions: 31 production functions and 36 test or
test-helper functions**, 11 non-module declarations and 22 comments. Every item
is explicitly mapped in `translation.json`; the complete original comments are
retained in `source_comments.v`.

## Native selected-source behavior

The module implements connection-option validation, TLS configuration ordering,
HTTP endpoint construction, default database/user selection, startup statements,
shared and per-console sessions, session release, pool closure and idle-session
pings. Strict read-only fallback changes only the driver-managed result settings;
named sessions verify server protection in a new session before omitting the
`readonly` request setting. Stateless read-only requests retain `readonly=1` on
every request. Session expiry is reported without replaying SQL or silently
creating a replacement server session.

Request construction preserves parameter order and duplicates. Workspace reads
filter only the exact lowercase overflow settings, install their stricter bounds,
and respect user-provided exact-name limits. Grid paging saturates server row
limits, skips earlier rows without decoding them, retains only the requested
page, and continues reading to detect late server exceptions. Native SQL-prefix
parsing rejects transactions and stateless `SET`, while allowing the persistent
`SET DEFAULT ROLE` form through nested comments and Unicode whitespace.

The streaming reader preserves raw JSON numeric, object and array lexemes,
including integers beyond floating-point precision, exponent text, interior
whitespace and deeply nested raw values. Its iterative raw-value validator does
not impose materialized JSON's recursion limit. Header strings and string cells
are decoded separately with strict UTF-8 and surrogate-pair validation. SQL NULL
remains distinct from the string `"null"`. Rows skipped by paging are not parsed,
but non-array exception lines still fail the query.

Cancellation takes priority over completed fetches and sends an independent
three-second `KILL QUERY` request outside the busy HTTP session. A failed KILL
changes an ordinary cancellation's message; workspace failures retain their
original error after best-effort KILL. Native polling enforces connection and
response-inactivity budgets, the complete startup budget and the 25-second
workspace budget. A response timeout reports an unknown query outcome and its
query ID. Workspace read/connect timeouts retain their HTTP error context and
are distinguished from the outer workspace deadline.

Server error prefixes are bounded to 16,384 bytes, decoded lossily, reduced to
exception text and bounded again by Unicode scalar count. Authentication status
and exception codes retain their categories; session-loss guidance and password
redaction are native. Canonical status reasons follow the upstream pinned
`http` 1.5.0 table. Header values use its exact visible-ASCII-or-tab `to_str`
filter before interpretation.

## Imported transport and sibling boundaries

`connect(source, password, setup)` installs explicit unavailable transport
services. `connect_with_services(..., services)` accepts a retained adapter for
reqwest's URL, certificate, identity, client and streamed-response primitives.
The default callbacks do not open a connection or fabricate a successful query.
Application proxy configuration and TLS negotiation remain responsibilities of
that adapter. `read_pem` performs native file reads after the explicit imported
`ide_ssh::expand` path operation.

`dbconn` supplies the already translated `DataSource`, `Setup`, `QueryResult`,
`ResultColumn`, nullable cells, structured errors and cancellation tokens.
Callers supply the normalized `Setup` produced by that sibling's setup path,
including the statements returned by its SQL splitter. `dbsql` supplies native
ClickHouse identifier quoting. The small imported `split::clickhouse_keyword`
primitive has a native compatibility implementation here.

Transport adapters have precise responsibilities:

- `Services` owns its concrete `TransportContext` through `Arc`. Client and
  request identities must refer to resources owned by that context. Returned
  request snapshots must be independently retained if the adapter needs them
  after the call.
- `client_open` applies the supplied TLS/proxy/timeouts/user-agent configuration,
  disables redirects, permits four idle connections per host, and retains a
  reusable HTTP client. `client_close` releases it exactly once after the final
  active client/request owner is gone.
- `request_open` creates a request and returns its resource identity without
  waiting for network I/O; its first progress is reported through polling. It applies
  HTTP Basic authentication from the separate credentials, the optional content
  type, ordered query pairs and body. Credentials are never query parameters.
- `request_poll` is bounded and nonblocking. It emits connection establishment,
  complete response headers, each body chunk, end-of-stream, or `HttpFailure`.
  It must distinguish connection timeouts from later read timeouts and provide
  error messages with any attached URL removed, plus their causal messages.
  `request_close` terminates/drains/releases that request exactly once.
- `now` is a monotonic nanosecond clock and `pause` yields between polls. The
  defaults use the native monotonic clock and a one-millisecond wait. Tests may
  inject clock advancement; production budgets and their ordering remain V code.
- A workspace `Consumer` is borrowed exclusively for the call; each chunk is a
  temporary borrow. Consumers must copy data they retain and return structured
  `dbconn.DbError` failures when preserving an IDE error category matters.

No concrete HTTP/TLS/proxy adapter is installed in this port. The deterministic
transport tests establish request policy, streaming behavior, cancellation,
timeouts, resource lifetimes and session concurrency. They do **not** establish
real TCP keepalive, ClickHouse server interoperability, TLS certificate
verification, proxy behavior, live Cloud authentication or network cancellation.
The two source tests that require external ClickHouse servers retain their SQL
and result expectations using explicit fixtures; they are not reported as live
server tests.

## Ownership and validation

This module requires `v -ownership`; production and test builds retain all
functions with `-no-skip-unused`. A shared pool owns its HTTP client slot,
shared-session slot and console map. Each session slot uses a capacity-one
ownership channel. A lease serializes named-session operations and returns its
owned snapshot on every path. Stateless requests release the lease before
network activity, allowing ordinary and workspace requests to overlap.

Client and request owners retain their transport context through real `Arc`
handles; no raw backing-owner pointer is retained. Closing the pool cancels
active work and removes its client reference, while active requests retain the
client for their cleanup/KILL path. Custom destructors explicitly release their
owned payloads, session snapshots and backing contexts with `drop_owned` or the
corresponding owner destructor.

The runtime suite contains **31 tests**, covering all 26 source test scenarios
and five focused regressions. The additional cases check raw JSON nesting and
Unicode distinctions, workspace settings/limits/KILL and original-error
retention, inactivity versus overall deadlines, exact header/status/error-prefix
behavior, and exactly-once shared-client release. The ownership fixtures check
owned result snapshots, moved `Setup` rejection and the module guard.

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc -no-parallel' --modules dbclickhouse --mode all
python3 scripts/generate_dbclickhouse_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The validated compiler is the repository's unmodified V revision
`675daad7e308485b49b6dee6b499df8dc628dcc0`.
