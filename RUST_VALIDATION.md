# Validation of ranked Rust sources

## Rank 25

The SDK discovery port passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Production checking, the full native
build, smoke program, both runtime files and the positive ownership fixture
passed. Both negative fixtures produced their intended moved-SDK and
missing-ownership errors, with no unrelated compiler errors.

The main suite contains 31 runtime test functions. The two additional SUBST-drive
and junction tests retain their Windows conditions and do not execute their
assertion bodies on Linux. Their Windows whole-surface cross check passed;
Windows runtime behavior was not exercised.

The same final 31-test main suite passed with `-gc none`, GCC AddressSanitizer
and `ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`, with an empty runtime log.
Leak freedom is not established. Separate per-language probe functions avoid
duplicate string cleanup generated for same-named owning locals in separate
early-returning match arms. The fix retains normal ownership checking and
destructor execution, and the threaded probe regression is included in the
final ordinary and sanitizer runs.

Tests cover project/Pipenv/Hatch/pixi/Conda/Poetry/uv discovery and naming,
environment precedence, canonical interpreter versus virtualenv deduplication,
platform path conventions, Zig layouts, stable version ordering, Unicode
lowercase expansion, and ordered concurrent probes. Native subprocess cases
verify exact argv handling, stdout preference and timeout cleanup.

Mapping freshness, native formatting and the complete registered source audit
passed. All 111 functions, nine non-module declarations and 186 comments are
accounted for. Nine explicit imported boundaries document the unselected
registries, language-specific discoverers and output decoder. Missing required
registry callbacks fail explicitly instead of returning successful empty
inventories. No selected-source body is replaced by an unavailable placeholder.

The native query adapter preserves valid UTF-8 output. The separately imported
decoder's invalid-UTF-8 replacement on Unix and per-line ANSI fallback on
Windows remain unported; non-UTF-8 output parity is not claimed. The complete
JDK registry, project pins, version-manager attribution and other named sibling
services require their typed adapters. These boundaries are documented in
[`sdkdiscover/README.md`](sdkdiscover/README.md). The exact pinned Rust snapshot
and unchanged `top100.txt` are retained.

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules sdkdiscover
python3 sdkdiscover/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_sdkdiscover_results.json`; the module README records the
sanitizer command.

## Rank 26

The database connection port passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Production checking, the full native
build, smoke program, all 32 runtime tests and the positive ownership fixture
passed. Both negative fixtures produced only their intended moved-result and
missing-ownership diagnostics.

The same final 32-test suite passed with `-gc none`, GCC AddressSanitizer and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`, with no sanitizer or allocator
diagnostics. That run does not establish leak freedom. A SQLite close regression
exposed an owning-array transfer problem; extracting scalar resource identities
under the pool gate before releasing them resolved it without compiler changes
or disabled ownership checking.

Tests include all 18 embedded source tests and cover paged stream drainage,
lookahead and empty-result metadata, UTF-16 limits and hashes, SQL Server value
formatting, PostgreSQL read-only verification and bounded retries, MySQL context
and transaction tracking, expected-row rollback, cancellation-before-discard,
Oracle engine context and release, and closed-pool behavior. Checkout passes one
absolute deadline through waiting, validation pings and fresh initialization.
Workspace reads begin their separate 30-second budget after checkout, matching
the source, and use independent bounded cleanup tokens.

Mapping freshness, native formatting and the complete registered source audit
passed. All 109 functions, 26 non-module declarations and 115 comments are
accounted for, with no module-specific audit warnings. There are 23 explicit
typed imported primitives; no selected-source body is counted as an unavailable
dependency. The exact pinned Rust snapshot and unchanged `top100.txt` are retained.

Deterministic native driver adapters exercise the connection and statement
orchestration, and a real closed local TCP port exercises SQL Server I/O failure.
Live database protocols, TLS/authentication, sibling engines and a connected
`dbmanager` integration were not exercised. Adapter ownership, cancellation and
stream contracts are documented in [`dbconn/README.md`](dbconn/README.md).

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules dbconn
python3 dbconn/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_dbconn_results.json`; the module README records the
sanitizer command.

## Rank 27

The Java language-server extension port passed its complete registered gate on
Linux with unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC,
and `-ownership -no-skip-unused -no-parallel`. Production checking, the full
native build, smoke program, both runtime suites and the positive ownership
fixture passed. Both negative fixtures produced only their intended moved-root
and missing-ownership diagnostics.

The 28-test settings/filesystem suite and nine-test orchestration suite also
passed with `-gc none`, GCC AddressSanitizer and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`. All four final sanitizer build/run
logs were empty; leak freedom is not established. An owning-field self-update
in a scripted server fixture was replaced with explicit owned clones before
the final orchestration run. No compiler modifications or ownership exceptions
were required.

Coverage includes the embedded source cases, real temporary paths and symlinks,
Java configuration and redirected Eclipse metadata, diagnostic dependency
scoping, lock reuse, failed preparation and guard restoration, one-time missing
output rebuilds, retained classpaths after failed refresh, cancellation and
build-error precedence, scoped build-status correction, actual archive-symbol
handles, and debug-setting failures. Numeric JSON regressions cover integral
decoder values, and error parsing covers an empty unresolved-plugin cause.

Mapping freshness, native formatting and the complete registered source audit
passed. All 81 functions, 24 non-module declarations and 146 comments are
accounted for. The two short asynchronous entry points are mapped together
with their complete workers and reviewed ownership/delegation notes. Four
explicit imported boundaries supply the live LSP manager/transport and sibling
services; none substitutes for an omitted selected-source body.

Protocol tests use a typed scripted host. They do not establish a live JDTLS
JVM session or automatic integration with `lspmanager`. The host's shared locks,
cancellation, deadlines and effective-configuration obligations are documented
in [`jdtls/README.md`](jdtls/README.md). The exact pinned Rust snapshot and
unchanged `top100.txt` are retained.

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules jdtls
python3 scripts/generate_jdtls_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_jdtls_results.json`; the module README records the
sanitizer commands.

## Rank 28

The build planner/runner passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Whole-production checking, the full
native build, smoke program, runtime suite and positive ownership fixture
passed. Both negative fixtures produced only their intended moved-plan-field
and missing-ownership diagnostics.

The same final 31-function runtime suite passed with `-gc none`, GCC
AddressSanitizer and `ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`, with an empty
runtime log. Leak freedom is not established. The optional real-Go integration
case retained its availability skip because this environment has no Go
compiler; all deterministic Go planning cases ran. Real Unix shell processes
exercise streaming, active cancellation, closing and error handling.

Coverage includes the embedded source tests and regressions for linked project
scope, Maven reactor launch dependencies and merged selections, Go workspace
members and invalid UTF-8, path/canonicalization failures, CMake argument
ordering, UTF-16 diagnostic columns, source-path aliases, parser final flush,
severity-independent deduplication, fallback errors, exact event/result JSON,
repeated borrowed encoding and action-owner lifetimes across cloned plans.
Single owning scopes and explicit snapshots resolve the pinned compiler's
nested cleanup and temporary-result lifetime hazards without compiler changes.

Platform-independent tests cover Windows drive/UNC components and the pinned
`dunce` 1.0.5 canonical-prefix rules, including reserved names and UTF-16 limits.
The Windows whole-production ownership check also passed. All selected-source
canonicalization routes use the same fallible native helper; optional callers
retain absence on failure. Windows runtime behavior was not exercised.

Mapping freshness, native formatting and the full registered source audit
passed. All 81 functions, 13 non-module declarations and 113 comments are
accounted for, with no module-specific audit warnings. Four explicit imported
boundaries retain the unselected parser, incremental Maven narrowing,
project-structure action and process contracts. Tests use a deterministic
parser fixture; live build-system/parser integration and a full IDE launch are
not established. The native process implementation covers Unix, while Windows
system-code-page decoding requires a process adapter.

Reproduce from the repository root with writable `TMPDIR` and `VMODULES`:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules javacompile
python3 scripts/generate_javacompile_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_javacompile_results.json`. The exact pinned source and
unchanged `top100.txt` are retained. See
[`javacompile/README.md`](javacompile/README.md) for native service contracts,
ownership details and the sanitizer reproduction command.

## Rank 31

The managed-tool port passed its whole-production ownership check, full native
build, smoke program, 25 runtime regressions, six wire regressions and positive
ownership fixture on Linux. Validation used unmodified V 0.5.2 at
`675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Both negative fixtures reject their
intended moved-field and missing-ownership cases without unrelated errors.

The initial all-mode run passed every production, runtime and positive check;
its no-ownership fixture also referenced a definition excluded by that build,
producing an unrelated unknown-enum error. The fixture now imports the module
with an empty main, and the complete ownership-only rerun passed. Production
code was unchanged between those runs. The original and corrected evidence is
retained in ignored `bin/rust_ports/all_toolsmanager_results.json` and
`bin/rust_ports/ownership_toolsmanager_results.json` respectively.

Both final runtime suites also passed with `-gc none`, GCC AddressSanitizer and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`; their runtime logs are empty.
Leak freedom is not established. These runs exposed owning-option aliases,
duplicate string cleanup in nested checksum returns and partial-move cleanup
of shared install slots. Inline payload clones, a single owning checksum scope
and explicit Arc clones resolved them without compiler modifications or
disabled destructor execution.

Regressions cover official-checksum trust for mirrors, fallback and partial-file
cleanup, cancellation before publication, failed-directory-swap rollback,
joined install cancellation, full and closed event queues, scoped runtime
environments, pip/uv/Go command planning and failure cleanup, custom-path
status, subprocess cancellation/timeouts, strict manifests and exact JSON
variant shapes. Dynamically allocated optional strings and nested arrays remain
intact after repeated borrowed serialization. Channel regressions distinguish
a real empty line from a closed channel's default packet and retain buffered
events in source order.

Mapping freshness, formatting and the complete registered source audit passed.
All 86 functions, 12 non-module declarations and 189 comments are preserved.
Four short helper warnings were reviewed together with their complete native
delegation groups. Twenty-six typed imported boundaries cover unselected
transport, registry, release, archive and runtime services. Deterministic hosts
exercise the selected source's policy; live package registries, authenticated
downloads, archive codecs and Windows/macOS execution were not exercised.
The native process adapter preserves valid UTF-8 output; imported legacy-code-
page decoding and NuGet diagnostic selection require host adapters.

Reproduce from the repository root with writable `TMPDIR` and `VMODULES`:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules toolsmanager
python3 scripts/generate_toolsmanager_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The exact pinned Rust source and unchanged `top100.txt` are retained. See
[`toolsmanager/README.md`](toolsmanager/README.md) for the complete native
service contracts and sanitizer reproduction commands.

## Rank 33

The agent-worktree port passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Whole-production checking, the full
native build, smoke program, 36-function runtime suite and positive ownership
fixture passed. Both negative fixtures produced only their intended moved-root
and missing-ownership diagnostics.

The same final reviewed runtime suite passed with `-gc none`, GCC
AddressSanitizer and `ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`, with empty
runtime output. Leak freedom is not established. The source's Windows-only
file-lock and 8.3-name tests retain their platform conditions, and the unreadable
file test retains its account-permission skip. A further guarded Windows case
checks a real trailing-dot directory. These Windows assertion bodies were
checked but were not executed on this Linux host.

Real temporary Git repositories exercise worktree creation/removal, broken
registrations, nested attribution, base revisions and commit/file history,
shared turn-copy retention/pruning, CRLF acceptance, case-only renames,
checkout-edit protection and link/metadata confinement. Focused regressions
cover complete restore preflights, missing required copies, removal-before-write
ordering, typed errors, exact serde omission rules, full u128 timestamp tokens,
and distinct saved-text versus repository BOM decoding contracts.

Independent source/FFI review checked timestamp limb arithmetic and native
resource cleanup. Four identified path-boundary differences were corrected
before the final gate: pinned `dunce` verbatim-prefix policy, Windows
name-surrogate reparse classification, missing trailing-component resolution,
and rejection of embedded NUL before native queries. Portable policy tests
exercise these cases on Linux; the Windows whole-surface ownership check also
passed. Windows native execution and macOS execution remain unverified.

Mapping freshness, native formatting and the full registered source audit
passed. All 89 functions, 10 non-module declarations and 175 comments are
preserved. The two short skip/refuse constructors were reviewed with the
complete acceptance group. Generated Unicode lowercase properties were also
checked against the pinned Rust data for all 1,112,064 Unicode scalar values.

Fourteen typed imported callbacks retain unselected nested discovery,
status/history/diff, Histogram and encoding services. Deterministic test
adapters make these selected-source decisions observable; they do not certify
the remaining engines or automatically connect this module to `agentmanager`.
Required missing services fail explicitly. The native Git transport reuses
the existing `gitcli` module.

Reproduce from the repository root with writable `TMPDIR` and `VMODULES`:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules agentworktree
python3 scripts/generate_agentworktree_mapping.py --check
python3 agentworktree/generate_unicode.py --check --verify-all
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_agentworktree_results.json`. The exact pinned source and
unchanged `top100.txt` are retained. See
[`agentworktree/README.md`](agentworktree/README.md) for integration contracts,
ownership rules and direct sanitizer/Windows-check commands.

## Rank 21

The filesystem watcher passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Production checking, the full native
build, smoke program, all 41 runtime test functions and the positive ownership
fixture passed. Both negative fixtures produced only their intended moved-path
and missing-ownership diagnostics.

The same final 41-function suite passed with `-gc none`, GCC AddressSanitizer and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`; build and runtime logs were empty.
This does not establish leak freedom. The original Windows-specific quick-removal
test retains its platform condition; the equivalent Linux regression exercises
inotify. Native macOS and Windows notification backends were not exercised and
remain explicit unavailable adapters with polling fallback.

The suite covers exhaustive distinct event-history triples, a 100,000-event
coalescing case, debounce and maximum-delay behavior, rule invalidation, ignored
and excluded trees, registration budgets, native notifications, polling after
watch-limit exhaustion and joined callback-owner release. The final handoff
regressions cover a real inotify backlog larger than the four-read budget and
an empty surfaced batch with unread native records. Retaining the old backend
across bounded worker iterations preserves those changes while allowing deadline
and shutdown checks between drains.

Mapping freshness, native formatting and the complete registered source audit
passed. All 102 functions, 20 non-module declarations and 246 comments are
accounted for. The short Windows-only test wrapper is mapped with its full helper
and reviewed platform notes. Seven genuine sibling rule, cache, listing,
repository-identity and atomic-temp primitives remain typed dependencies.
The exact pinned source and unchanged `top100.txt` are retained.

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules vfswatch
python3 vfswatch/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_vfswatch_results.json`; the module README records the
sanitizer command and backend contracts.

## Rank 22

The repository writer passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Production checking, the full native
build, smoke program, all 37 runtime tests and the positive ownership fixture
passed. Both negative fixtures produced only their intended moved-repository
and missing-ownership diagnostics.

The same final 37-test suite passed with `-gc none`, GCC AddressSanitizer and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`, with no sanitizer or allocator
diagnostics. Leak freedom is not established by that run. Explicit owners for
branch-parser results, optional returns and cached fetch errors resolved the
pinned compiler's duplicate cleanup paths without compiler changes.

Tests use disposable local Git repositories for staging and literal pathspecs,
unborn indexes, ignored-file discard, temporary-index commits, pending budgets,
branch receipts and restore guards, blame/BOM handling, stash identities,
execution restrictions and facade integration. Targeted regressions verify
that expected-tracking deletion rejects missing tracking, CRLF preflights
propagate configuration-read failures, ignore-revision lookup starts no Git
process, and cached remote failures survive reuse across branch results.
The service context is released exactly once after its final facade owner.

Mapping freshness, native formatting and the complete registered source audit
passed. All 106 functions, nine non-module declarations and 124 comments are
accounted for. Nineteen genuine imported algorithms and coordinators remain
typed service boundaries. The short checkout action is reviewed with its complete
switch implementation and mapped source-local closure. Tests exercise native orchestration around deterministic
providers; live network pushes and the imported preservation/diff engines were
not exercised. Native platform validation here is Linux.

The factory connects non-encoding write operations to `vcsrepo`. Encoding-sensitive
calls use the public writer with its complete codec contract; the older facade's
reduced codec is not silently treated as UTF-8. Exact adapter coverage and
query/platform differences are documented in [`vcswrite/README.md`](vcswrite/README.md).
The exact pinned Rust snapshot and unchanged `top100.txt` are retained.

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules vcswrite
python3 vcswrite/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_vcswrite_results.json`; the module README records the
sanitizer command.

## Rank 24

The plugin SDK host passed its complete registered gate on Linux with unmodified
V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Production checking, the full native
build, smoke program, all 23 runtime tests and the positive ownership fixture
passed. Both negative fixtures produced only their intended moved-command and
missing-ownership diagnostics.

The same final 23-test suite passed with `-gc none`, GCC AddressSanitizer and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`, with no sanitizer diagnostics.
Leak freedom is not established by that run. The tests exercise exact settings
parsing, Unicode coordinates, selection retry/error behavior, conversions,
resource and context destruction, cross-client rejection and SSE transfer.
A retained SSE event ID uses an owned optional-value record after runtime
testing exposed consumption of a mutable optional field in the pinned compiler.

Mapping freshness, native formatting and the complete registered source audit
passed. The audit maps 352 functions and 25 non-module declarations and preserves
all 375 comments, with 160 explicit imported host/resource boundaries and no
unavailable selected-source bodies. Two scanner regressions cover lifetime-bound
structs, return types and constructors while retaining quoted array strings.
The exact pinned source and unchanged `top100.txt` are retained.

The suite uses deterministic native host adapters. Actual IDE capability policy,
component execution, process, database and network effects require the supplied
host services and were not exercised as live integrations.

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules sdkhost
python3 sdkhost/generate_mapping.py --check
python3 tests/rust_port_audit_test.py
python3 scripts/audit_rust_ports.py
```

The registered report is written to ignored
`bin/rust_ports/all_sdkhost_results.json`; the module README records the
sanitizer command.

## Rank 16

The Tomcat deployment port passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. The production type check, full native
build, smoke program, both runtime suites and positive ownership fixture passed.
The negative fixtures produced only the intended moved-configuration and
missing-ownership errors.

The main suite contains 39 test functions and the archive-name suite contains
four. Two original main-suite assertion bodies require Windows and are gated
on Linux: reserved-device extraction and preparation from a verbatim root.
Portable Windows-component validator assertions also run on Linux. The suites
exercise installation/XML discovery, runtime/source isolation, symlink and
overlap checks, port/context changes, startup environment precedence, WAR and
incremental output updates, resource-only preservation and artifact freshness.

Archive regressions cover stored/deflated ZIP64 files, embedded NULs, mixed
separators and enclosure, CP437 names, UnicodePath overrides, lookup precedence,
duplicate-entry metadata and unchanged class timestamps. The seven committed
archive fixtures reproduce byte for byte. The final incremental-output
regression covers interior dots and repeated separators without resolving
lexical parent components before symlinks.

Both suites passed `-gc none` AddressSanitizer checks with leak detection
disabled. The 39-test main suite was rebuilt and rerun after the final lexical
prefix change; its exit code was zero and its sanitizer log was empty. Earlier
sanitizer findings in optional/map/branch cleanup were resolved in native source
without compiler patches or disabled ownership checks. These runs do not
establish leak freedom.

The source audit maps all 86 functions and seven non-module declarations and
preserves all 80 comments, with zero unavailable source-body placeholders.
The short installation-discovery wrapper was reviewed together with its mapped
native implementation. Mapping freshness, native formatting and the full
registered source audit passed. The exact Rust snapshot is retained, and
`top100.txt` is unchanged. This port prepares native launch configurations;
starting a live Tomcat server is outside the selected source's behavior.

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules tomcatrun
python3 tomcatrun/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The detailed report is written to ignored
`bin/rust_ports/all_tomcatrun_results.json`.

## Rank 19

The repository facade passed its complete registered gate on Linux with
unmodified V 0.5.2 at `675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. Production checking, the full native
build, smoke program, all 31 runtime tests, positive ownership fixture and both
negative fixtures passed. The negative fixtures reject reuse of the moved root
and absence of ownership checking, accepting only their intended diagnostics.

The same 31 tests passed with `-gc none`, AddressSanitizer and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`. The final runtime log was empty.
Sanitizer testing found a borrowed map-string cleanup problem in opening-scope
restoration. An owned `OpeningGit` record and an explicit indexed clone fixed
that lifetime without changing the compiler or disabling ownership checks.
Leak freedom is not established by the sanitizer run.

The suite exercises restrictive and thread-local execution scopes, fallible
callback restoration, signature batching/order/expiry/invalidation, patch
guards, conflict direction, pull cleanup and original typed-error precedence.
Real Git fixtures cover index bytes, lossy UTF-8 revision filenames, ambiguous
branch/tag names, detached-HEAD checks and persistent stash locking across
linked worktrees. The Unix lock path ran on Linux; Windows lock runtime behavior
still requires a Windows host.

The source audit maps all 179 functions and 76 non-module declarations and
preserves all 416 comments. Mapping freshness, native formatting and the full
registered source audit passed. The reused `gitcli` module also passed its
ownership type check; its previously recorded complete suite was not repeated.
There are 104 explicitly identified sibling-engine primitives. Exact Histogram,
partial-patch and other imported write/status/history engines remain adapters;
the default native index reader queries disk instead of implementing the
upstream persistent disposable cache.

Reproduce with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules vcsrepo
python3 vcsrepo/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The detailed report is written to ignored
`bin/rust_ports/all_vcsrepo_results.json`.

## Rank 20

The database manager passed its complete registered validation gate on Linux
with unmodified V 0.5.2 at
`675daad7e308485b49b6dee6b499df8dc628dcc0`, GCC, and
`-ownership -no-skip-unused -no-parallel`. The production type check, full native
build, smoke program, all 27 runtime tests, and positive ownership fixture
passed. The negative fixtures produced the intended moved-source-list and
missing-ownership diagnostics, with no unrelated compiler errors.

The preceding 26-test runtime suite also passed with `-gc none` and AddressSanitizer, using
`ASAN_OPTIONS=detect_leaks=0`. Sanitizer testing exposed cleanup of owners
reassigned after channel transfer; fresh ownership bindings fixed the affected
fixture, pool-publication and manual-session-publication paths. The rebuilt
suite had no sanitizer or allocator double-free diagnostics. Leak freedom is
not established by that run.

A follow-up review corrected keep-alive scheduling to use monotonic deadlines
instead of adding each ping's duration to every interval. The additional
deterministic regression checks ordinary cadence, Tokio's five-millisecond
missed-tick grace and `Delay` rescheduling after a slow ping. The complete
registered gate passed again with 27 tests. The arithmetic-only correction
retains the existing weak-owner upgrade/release boundaries; sanitizer validation
was not repeated for that follow-up.

The audit maps all 103 functions and 28 non-module declarations and preserves
all 179 comments. Mapping freshness, native formatting and the full registered
source audit passed. The source snapshot matches the pinned Rust checkout;
`top100.txt` is unchanged. The reused `dbsql` module also passed its ownership
type check; its previously recorded complete suite was not repeated.

The tests cover source reconciliation and connection races, secret precedence
and migration, manual-mode and cursor guards, cancellation/discard, read-only
mutations, catalog and DDL conversion, ordered project history and weak
keep-alive lifetimes. The 70 imported sibling-engine primitives remain explicit
typed adapters. Driver, keychain, SSH, watcher and JDBC integration are outside
this suite; its deterministic fixtures verify manager policy and sequencing.

Reproduce the integrated gate with writable `TMPDIR` and `VMODULES` directories:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules dbmanager
python3 dbmanager/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The detailed report is written to ignored
`bin/rust_ports/all_dbmanager_results.json`.

## Rank 87

The server state suite passed 22 tests on macOS, including the 19 upstream
cases and coverage of pushed, pulled and transient diagnostics. The LSP manager
and host builds, runtime suites and ownership fixtures passed as well. The
server state suite passed under AddressSanitizer with `-gc none` and leak
detection disabled, and cross-compiled for x86-64 Linux and Windows.

The audit maps 97 functions and 14 declarations, preserves all 142 comments
and records zero placeholders for this source. The default parallel build hit
a V compiler crash while generating project host C code. `make all` with
`VFLAGS=-no-parallel` built the bindings and all 23 Rust modules with ownership
checking and ran their smoke programs.

## Rank 57

The LSP converter passed 29 runtime tests on macOS, including all 27 upstream
cases. The existing LSP manager and host suites and ownership fixtures also
passed. The converter tests passed under AddressSanitizer with `-gc none`
and leak detection disabled. They cross-compiled for x86-64 Linux and Windows.

The audit maps 83 functions and four declarations, preserves 51 comments,
and records zero placeholders for this source. `make all` compiled the bindings
and all 23 registered Rust translation modules with ownership checking and ran
their smoke programs.

## Rank 75

The JetBrains importer passed its ownership type check, native build, smoke
program, and ownership fixtures on macOS. Its 12 runtime tests include the
seven upstream tests and project fixtures for each supported configuration
type. They also passed with `-gc none` and AddressSanitizer with leak
detection disabled. The suite cross-compiled for x86-64 Linux and Windows.

The source audit maps 64 functions and 24 declarations, preserves all 122
comments, and records zero placeholders for this source. `make all` built
the bindings and all 23 native Rust translation modules with ownership
checking, then ran their smoke programs.

## Rank 89

The Git command runner and VCS command type checks, builds, smoke programs,
runtime suites and ownership fixtures passed on macOS. The runner suite
exercised real index lock retries, binary input and output, line streaming,
restricted command preparation and cancellation. It also passed under
`-gc none` and AddressSanitizer. Its suite cross-compiled for x86-64 Linux
and Windows.

The audit maps 84 functions and 26 declarations, preserves 120 comments and
records zero placeholders for this source. `make all` built the bindings and
all 22 native Rust translation modules with ownership checking and ran their
smoke programs.

## Rank 69

The agent manager and language registry runtime suites and ownership fixtures
passed on macOS. The skills suite exercised discovery, policy precedence,
staging and menu behavior through the new defaults. It also passed under
`-gc none` and AddressSanitizer. The suite cross-compiled for x86-64 Linux
and Windows.

The source audit maps 61 functions and nine declarations, preserves 125
comments and records zero placeholders for this rank. `make all` built the
bindings and all 21 native Rust translation modules with ownership checking
and ran their smoke programs. The agent manager build covers ranks 2 and 69.

## Rank 65

The `childprocess` and `javacbuild` type checks, builds, smoke programs,
runtime suites and ownership fixtures passed on macOS. The process suite
also passed under `-gc none` and AddressSanitizer. The Maven regression
exercises a project environment change in both the spawned probe and its
cached classpath. The smoke program and process suite cross-compiled for
x86-64 Linux and Windows. Windows registry, batch launch and job runtime
checks require a Windows host.

The audit maps 93 functions and 15 declarations, preserves 229 comments and
records zero placeholders for the selected source. `make all` built the
bindings and all 21 registered Rust ports with ownership checking, then ran
each port's smoke program.

## Rank 60

The `gradlemodel` runtime suite passed all 30 translated tests on macOS.
The tests cover build discovery and invalidation, explicit linkage, Groovy
and Kotlin parsing, applied-script traversal, composite projects, and task
reports. The suite also passed with `-gc none` and AddressSanitizer, and
cross-compiled for x86-64 Windows. The project host suite exercised its
default service against a published Gradle cache. The Java compilation suite loaded the linked model
through the native Gradle loader before resolving its classpath.

The ownership fixtures check that parsed models own their contents, reject
use after transfer, and require `-ownership`. The source audit maps 80
functions and 17 declarations and preserves all 111 comments. The bindings
and all native ports built with ownership checking. The database SQL target
passed on a separate retry after the aggregate build ran out of disk space.

## Rank 94

The `pluginsandbox` type check, full build, smoke program, and ownership fixtures
passed on macOS. The runtime suites ran 26 translated cases and a regression
for Unix filenames with literal backslashes. The filesystem cases also passed
under `-gc none` and AddressSanitizer. The WIT host suite passed with its default
filesystem callbacks and exercises a granted read and an out-of-grant refusal.

The Windows native module and both test suites cross-compiled to x86-64.
Windows lexical path cases ran on macOS. The Windows filesystem fixtures
require Windows to run, and the pipe cases check refusal without a live pipe
server. The source audit maps 62 functions and eight declarations and preserves
all 114 comments.

## Rank 97

The `javacbuild` ownership check, full module build, and smoke program passed on
macOS with V 0.5.2 at `675daad`. Eleven translated tests and a regression for
overlapping probes exercise local Maven and Gradle wrapper fixtures. They passed
with both the default allocator and `-gc none`. The Windows x86-64 smoke program cross-compiled. The ownership
fixtures check independent clones, shared cancellation, and the expected
rejections for a moved build step and a build without `-ownership`.

The source audit maps 40 functions and seven declarations and preserves all 90
comments. The Rust source and Gradle probe asset match the pinned checkout byte
for byte.

## Rank 67

The `languageregistry` type check, full build, and smoke program passed with
`-ownership -no-skip-unused` on macOS. The 92 embedded TOML definitions match
the pinned checkout byte for byte. The 42 native regression cases include
the 38 upstream scenarios and cover file detection, framework roots, user
overrides, and plugin revisions. The suite also passed with `-gc none`.

The ownership fixtures exercise cloning a configuration before transfer,
rejection of moved configuration reuse, and the ownership-mode module guard.
The LSP routing and tool registry suites exercise the new shared marker and
language-definition code through their normal entry points.

## Rank 80

The `toolregistry` type check, full build, smoke program, and runtime tests
passed with `-ownership -no-skip-unused` on macOS. The suite runs eight
translated cases covering registry consistency and archive selection, plus a
checksum test for the bundled Lombok jar. The runtime suite also passed with
`-gc none`. The ownership fixtures cover reuse of the registry after clearing
a copied asset list and rejection when ownership is disabled.
An independent comparison against the pinned Rust registry matched all 79
specifications, including release rule order and optional fallback methods.

## Rank 36

The `dbsql` port was checked on macOS using V 0.5.2 at
`675daad7e308485b49b6dee6b499df8dc628dcc0` with
`-ownership -no-skip-unused`.

- All 38 production functions, 24 embedded tests, and their fixture helper
  have native targets in the source audit.
- The native build and smoke program passed. All 24 tests also passed with
  `-gc none`.
- The positive ownership fixture ran. The two negative fixtures rejected
  reuse of an owned input after a move and compiling without ownership.
- A differential run against the pinned Rust source returned byte-identical
  text for 220 cases across the seven SQL dialects.

## Ranks 13–15

The completed ports at ranks 13, 14, 15 were checked from the integrated main
checkout on **2026-12-01** using unmodified V compiler
**`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed`** (V 0.5.2), GCC and
**`-ownership`**. Native production, runtime-test and positive-fixture builds
retain all definitions with **`-no-skip-unused`**. Source snapshots remain pinned
to `37e2e250e935cbf0f8db9d00535bae027d5045f3`; `top100.txt` is unchanged.

### Current source and comment coverage

| Rank | Native module | Mapped / source functions | Non-module declarations | Preserved / source comments |
| --- | --- | ---: | ---: | ---: |
| 13 | `vcscommands` | 161 / 161 | 19 | 144 / 144 |
| 14 | `coresettings` | 86 / 86 | 84 | 476 / 476 |
| 15 | `dapmanager` | 112 / 112 | 34 | 311 / 311 |

These ports added **8,860 Rust lines, 359 named functions and
931 comments**. At that checkpoint, the Rust inventory contained
**2,563 named functions/signatures and 4,339 comments**.
The 12 reviewed browser-only function exclusions remain confined to rank 7.
Inventory includes test-only helpers and abstract signatures where present;
neither is claimed as an additional production implementation or native test.

The independent source audit passes with zero errors. Short constructor and
delegating targets are reviewed with their complete mapped target groups and
explanatory notes; inventory coverage alone is not a semantic-equivalence proof.
Settings default constructors, for example, map to both their native constructor
and the complete declaration containing each field default.

### Native validation

| Module | Ownership type-check | Full native build + smoke | Behavioral tests | Positive ownership fixture | Negative ownership fixtures |
| --- | --- | --- | ---: | --- | --- |
| `vcscommands` | Pass | Pass | 28 passed | Pass | 2 expected rejections |
| `coresettings` | Pass | Pass | 43 passed | Pass | 3 expected rejections |
| `dapmanager` | Pass | Pass | 24 passed | Pass | 2 expected rejections |

All registered checks for these modules passed. Negative fixtures are accepted
only when every compiler error matches the intended diagnostic; missing-mode
fixtures produce only the module's ownership guard. Runtime gates also reject
allocator double-free diagnostics even when an executable exits zero. Format,
source mapping and available generator freshness checks passed.

Per-module reports and logs are retained under ignored `bin/rust_ports/`,
including `all_<module>_results.json`. The earlier modules retain the validation
records below; their full suites were not repeated. The existing plugin-runtime
full native build and smoke were additionally checked while preparing this
batch's exact compiler.

### Scope and reproduction

Each module's README records its source-local behavior, meaningful regression
cases, supporting data and imported service boundaries. The unported services
identified there still require native application adapters; default missing
operations fail explicitly.

```sh
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules vcscommands coresettings dapmanager
```

Omit `--modules` to validate every registered Rust module. The previously
documented returned-borrow checker and optional native ui2 limitations remain.

## Previous ranks 10–12 validation record

The following record is retained from the preceding batch.

The new completed ports at ranks 10, 11, 12 were checked on Linux on **2026-11-30**
with the unmodified V compiler **`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed`**
(V 0.5.2), GCC and **`-ownership`**. Production, runtime-test and positive-fixture
builds also use **`-no-skip-unused`**. All source snapshots remain pinned to
`37e2e250e935cbf0f8db9d00535bae027d5045f3`; `top100.txt` is unchanged.

### Current source and comment coverage

| Rank | Native module | Source functions/signatures | Native mappings | UI exclusions | Native declarations / source declarations | Comments preserved |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 2 | `agentmanager` | 260 | 260 | 0 | 73 / 73 | 524 / 524 |
| 3 | `pluginapi` | 354 | 354 | 0 | 43 / 43 | 310 / 310 |
| 4 | `lspmanager` | 177 | 177 | 0 | 41 / 41 | 375 / 375 |
| 5 | `maven` | 167 | 167 | 0 | 35 / 35 | 373 / 373 |
| 6 | `pluginhost` | 171 | 171 | 0 | 27 / 27 | 341 / 341 |
| 7 | `windowmanager` | 203 | 191 | 12 | 51 / 55 | 341 / 341 |
| 8 | `sdkapply` | 142 | 142 | 0 | 7 / 7 | 357 / 357 |
| 9 | `projecthost` | 125 | 125 | 0 | 13 / 13 | 269 / 269 |
| 10 | `withost` | 232 | 232 | 0 | 34 / 34 | 119 / 119 |
| 11 | `lsphost` | 128 | 128 | 0 | 7 / 7 | 144 / 144 |
| 12 | `pluginruntime` | 245 | 245 | 0 | 38 / 38 | 255 / 255 |
| **Total** | | **2,204** | **2,192** | **12** | **369 / 373** | **3,408 / 3,408** |

The new completed ports add **9,938 Rust lines,
605 named functions/signatures, 79 non-module declarations
and 518 comments**. Source inventories include embedded tests and
abstract trait methods; a signature is not counted as an executable body.
The independent source audit passes with zero errors. Its previously reviewed
warnings in older modules remain documented in the earlier record below.

### Native validation

Each new module passed all applicable checks in the registered validation
driver from the integrated main checkout. The smoke and runtime builds retain
all production definitions.

| Module | Ownership check | Full native build + smoke | Behavioral tests | Positive ownership fixture | Negative ownership fixtures |
| --- | --- | --- | ---: | --- | --- |
| `withost` | Pass | Pass | 15 passed | Pass | 2 expected rejections |
| `lsphost` | Pass | Pass | 26 passed | Pass | 2 expected rejections |
| `pluginruntime` | Pass | Pass | 14 passed | Pass | 3 expected rejections |

Negative fixtures passed only for their expected diagnostic. Runtime gates also
reject allocator double-free diagnostics even when an executable exits zero.
Per-module logs and original reports are retained under ignored `bin/rust_ports/`.
`validated_<module>_results.json` records the full run plus any newer focused
ownership rerun, retaining each source report. The new modules' format checks
and generator
freshness checks passed. The unchanged earlier modules retain their recorded
validation below; this record does not claim their complete suites were rerun.

### WIT host imports and resources (rank 10)

Resource kind checks, failed resource allocation, explicit close followed by
Drop, capability gates, soft/hard cancellation, task budget renewal, prompt
context, UI-path validation, diagnostics and bounded native file access are
covered by the committed runtime tests. Explicit callback contexts and resource
owners are checked for correct release.

### Host LSP operations (rank 11)

The selected source scenarios cover completion triggers and resumption,
index freshness, rename overlap, edit ordering, root/symlink confinement and
unsaved-text formatting. Regressions additionally exercise cancellation during
blocked refresh, JSON string round trips, Unicode identifier boundaries and
command trust policy.
The generated Unicode predicate was compared with Rust's compressed property
tables for all 1,112,064 valid Unicode scalars; a compiled V classifier also
matched the expected bitmap over all 0x110000 code-point slots.

### Plugin component runtime (rank 12)

The source tests and engine fixtures cover version parsing, cache reuse and
corruption recovery, required/optional export handling and load order, failed
initialization cleanup, shared cancellation, call/task cleanup, trap details,
provider conversion limits, UTF-16 completion bounds and interaction flags.
Tests supply explicit engine primitives and exercise the real shared WIT host
store; they do not establish that a production WebAssembly engine is wired.

### Reproduction

```sh
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules withost lsphost pluginruntime
```

Use the pinned compiler and writable `TMPDIR`/`VMODULES` directories. Omit
`--modules` to validate every registered Rust module. External application and
engine adapters still need production integration. The existing returned-borrow
checker and optional ui2 limitations remain unchanged.

## Previous ranks 7–9 validation record

The following record is retained from the preceding batch. Its totals and
module counts describe that earlier revision.

The rank 7–9 ports and their integration with the existing LSP and Maven modules
were checked on Linux on **2026-11-30**. Validation uses the unmodified V compiler
`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed` (V 0.5.2), GCC, and **`-ownership`**.
Native production, runtime and positive-fixture builds also use
**`-no-skip-unused`**. No compiler patch or disabled ownership check is used.

The source inventory remains pinned to
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The depth-one upstream checkout is
`c0b5789dd6215e4fab9c0118f8ea5438d52417d8`. SDK apply and project lifecycle are
identical at these revisions. The window source changed upstream, so its exact
159,712-byte ranking-baseline snapshot is used. `top100.txt` and its ranking
rules are unchanged.

### Source and comment coverage

| Rank | Native module | Source functions/signatures | Native mappings | UI exclusions | Native declarations / source declarations | Comments preserved |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 2 | `agentmanager` | 260 | 260 | 0 | 73 / 73 | 524 / 524 |
| 3 | `pluginapi` | 354 | 354 | 0 | 43 / 43 | 310 / 310 |
| 4 | `lspmanager` | 177 | 177 | 0 | 41 / 41 | 375 / 375 |
| 5 | `maven` | 167 | 167 | 0 | 35 / 35 | 373 / 373 |
| 6 | `pluginhost` | 171 | 171 | 0 | 27 / 27 | 341 / 341 |
| 7 | `windowmanager` | 203 | 191 | 12 | 51 / 55 | 341 / 341 |
| 8 | `sdkapply` | 142 | 142 | 0 | 7 / 7 | 357 / 357 |
| 9 | `projecthost` | 125 | 125 | 0 | 13 / 13 | 269 / 269 |
| **Total** | | **1,599** | **1,587** | **12** | **290 / 294** | **2,890 / 2,890** |

The new batch contains **10,096 Rust lines, 470 named functions, 75 non-module
declarations and 967 comments**. Of these, 458 functions and 71 declarations
have native targets. The 12 function/test exclusions and four declaration
exclusions are exclusively WebView2/WKWebView configuration and support code,
excluded under the native `ui2` requirement. Their comments are still preserved;
the exclusions are not counted as translated implementations.

`scripts/audit_rust_ports.py` passes with zero errors. It checks source hashes,
sizes and ranking, actual V definitions, declaration coverage, exact ordered
comment preservation, and the separation of imported dependency placeholders
from selected-source bodies. Only the exact reviewed browser-only exclusions
are allowed. Embedded source tests/helpers are included in the inventory.

Eleven short-target warnings were reviewed. Ten are the previously documented
agent/LSP/Maven delegating wrappers. The project warning covers its owned
repository-scan worker, which forwards to the separately mapped full scan
implementation. The weak watch, exclusion and Git hooks were also reviewed;
their explicit cleanup preserves their source forwarding behavior.
The source-local closures in the large `open_project` function were
also reviewed, including candidates, exclusions, server setup and agent hooks.
Inventory coverage is provenance evidence, not proof of semantic equivalence.

### Current native results

| Module | Whole production build and smoke | Runtime tests | Positive ownership fixture | Required negative cases |
| --- | --- | ---: | --- | --- |
| `windowmanager` | Pass | **47 / 47** | Pass | **2 / 2** intended diagnostics |
| `sdkapply` | Pass | **44 / 44** | Pass | **2 / 2** intended diagnostics |
| `projecthost` | Pass | **38 / 38** | Pass | **2 / 2** intended diagnostics |
| `lspmanager` integration | Pass | **25 / 25** | Pass | **2 / 2** intended diagnostics |

Whole-module native builds include every production definition, even methods
not called by the smoke executable. All final runtime builds use the actual
translated modules, not stand-in implementations of selected-source functions.
Imported engine fixtures are explicit and retain their own integration limits.
Allocator double-free messages fail the driver even if an executable exits zero.

#### Window behavior

The window suite contains 42 translated source tests and five additional
regressions. It covers pending/opening snapshots, coordinated close and prompt
cohorts, focus order, remote and local project routing, CLI/file/caret behavior,
diff identity, geometry persistence, missing native adapters and final owners.
The file-URL regression checks exactly-once percent decoding and the distinction
between URL authority separators and path separators, including native Windows
drive/UNC conversion through platform-parameterized cases on Linux.

The preceding 46-case window suite also passed an AddressSanitizer diagnostic
build with `-ownership -no-skip-unused -g -gc none` and
`detect_leaks=0:halt_on_error=1`, without allocator or sanitizer diagnostics.
This was before the added file-URL regression and its correction; it is not a
claim that the final 47-case tree received a second sanitizer run. The final
recorded suite uses ordinary GCC with ownership enabled. Explicit strong-count
assertions check final app/context release; the sanitizer run is not a global
leak scan.

#### SDK behavior

The SDK suite contains all 27 executable source tests and 17 additional
regressions. It tests toolchain/server selection, command and environment
precedence, generated versus explicit `JAVA_HOME`, stale JDK removal, fixed-point
derived-environment cleanup, owning-project Python fallback, retained `uv run`
options, plugin-target bypass, Maven options/profiles/relaunch, Gradle wrapper
and distribution selection, protocol/plugin ordering and shell activation.

The final run includes checked Rust-compatible u32 parsing, optional leading
`+`, overflow rejection, the first `distributionUrl` property, `gradlew.bat`, and
the explicit owned Compose-schema insertion needed by the combined project
build. The exact upstream Gradle init script is embedded as a native resource.
No SDK sanitizer result is claimed.

#### Project and LSP integration

The project suite contains 21 translated source tests and 17 added regressions.
It exercises warm-project reuse, carried untitled buffers, malformed manifests
before replacement, restricted startup, final project ownership/weak expiry,
watch routing and one-shot warnings, external read-only Git logs, VCS failure
synchronization, history observers, complete SDK/LSP configuration roundtrips,
member-specific hook ordering, formatter warning deduplication, profile merging,
cancellation and large-document behavior.

The lifecycle regression also checks LightEdit warm-reuse owner counts, final
close weak expiry, opening-gate ownership, failed service initialization,
watcher shutdown and distinct project-incarnation release notifications.

Each project holds the actual translated LSP manager and calls the actual SDK
configuration functions. Maven imports use the translated Maven model. The
candidate/exclusion regression enters through the LSP manager's owned context,
checks root/skip decisions and the live cancellation token, and checks that
project strong counts return to their original value after callback execution.

The LSP integration rerun covers its previous 22 tests, one complete SDK DTO
snapshot regression and two owned-context regressions. The context tests cover
all eight dispatch methods, independently retained snapshots, replacement,
clearing, final owner release, callback self-clearing and destructor re-entry.
Clearing restores and refreshes legacy watch callbacks. Nested configuration
arrays/maps remain independent after cloning.

### Ownership and compiler-specific implementation choices

All eight Rust modules have explicit guards against imports without ownership
mode. The new negative fixtures consume an owned window launch, SDK run command
or host configuration path, then require the specific moved-value diagnostic.
A parser error, missing symbol or unrelated compiler failure does not count.
Positive fixtures borrow and clone the actual native records and shared handles.

The implementation retains real `sync.arc.Arc`/`Weak` ownership. Mutable shared
state lives in owned capacity-one channels. Retained snapshots own their data;
no returned view borrows data after its state gate is released.

The pinned compiler needs several explicit source patterns:

- `-no-skip-unused` retains private custom Drop methods called by generic Arc
  cleanup. Ordinary reachability pruning can otherwise remove their definitions
  while leaving native calls to them.
- Window `NativeContext` and LSP `HookContext` interfaces own callback backing
  state. Plain callbacks borrow that state. Function-valued fields with implicit
  owning captures were observed to retain captured owners after replacement;
  the new project/window paths use explicit context destructors instead.
- LSP dispatches explicitly drop their retained context handles. Concrete
  indexed Arc drops release the interface payload before freeing its array.
  Retired contexts stay owned until the state gate is returned, so their
  destructors can safely re-enter manager APIs.
- Project weak upgrades and optional host lookups use scoped mutable owners
  with explicit `defer { owner.drop() }`. Opening gates and partial project
  initialization release their owners on every exit. Successful transfers
  return or retain an explicit clone before the local owner is released.
  Generated C confirmed that spawned workers already destroy their consumed
  project parameters, so those transfers retain ordinary native cleanup.
- Borrowed clone accessors preserve owning window options without the duplicate
  cleanup emitted for direct owning-option pattern bindings. Explicit owned
  copies also establish array/JSON replacement boundaries in combined builds.

These patterns do not patch the compiler, bypass the checker or decrement an
unrelated owner to conceal a leak. The strict owner-count assertions remain in
the committed tests. See `OWNERSHIP.md` and the module READMEs for the complete
supported lifetime discipline and the earlier thread-array/parser workarounds.

### Earlier modules and known limitations

The untouched agent manager, plugin API, Maven and plugin-host sources retain
their earlier validation results; their full suites were **not rerun in this
batch**. Their most recent recorded native counts are 40, 58 (52 runtime plus
six integration), 57 and 17 respectively. Their whole-production builds and
the previous five positive/14 negative Rust fixtures passed in the rank 4–6
round. The detailed earlier record is available in this file at commit
`c0b09695e09ce70a48e91d0e3f3bfc3bff319808`.

The two existing returned-borrow checker probes remain documented limitations:
the pinned compiler accepts moving a plugin window owner or storage-byte owner
after a fallible function returns a lifetime-bound view. They are reported
separately, never counted as successful ownership rejections. The TypeScript
binding audit/runtime record in `VALIDATION.md` is unchanged and was not rerun;
the development-only TypeScript package is not needed by the native modules.

Imported settings/discovery, native OS watching, document/index/history engines,
transport, scope filtering, language-specific helpers, Wasm execution and other
unselected source modules remain explicit typed service boundaries. Required
missing operations return unavailable errors; optional discovery returns its
documented absence. Fixture services do not certify those unported engines.

The native `ui2` dependency was inspected at
`066b1e95295d9d72004bf7bdf9b95d35afe9b390`. It provides main-window APIs, but a
Tauri-style labeled multi-window application registry is still an explicit
native-host adapter. No web UI, HTML renderer, WebKit patch or embedded browser
was added. The existing optional `cmd/openidea` demo uses real `ui2`; its
previously documented upstream ownership/native-library limitations are
separate from the compiled backend ports. Windows/macOS branches have not been
executed on those operating systems in this Linux validation run.

### Reproduce

Use the pinned compiler and run from the repository root:

```sh
python3 scripts/audit_rust_ports.py
python3 windowmanager/generate_mapping.py --check
python3 sdkapply/generate_mapping.py --check
python3 projecthost/generate_mapping.py --check
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules windowmanager sdkapply projecthost lspmanager
```

To run every Rust module, omit `--modules`. Configure `TMPDIR` and `VMODULES`
for the local compiler installation when needed. Native builds are sequential,
use `-nocache`, and compile test files directly because this compiler's generic
`v test` bootstrap has unrelated ownership failures. Logs and machine-readable
reports are written under ignored `bin/rust_ports`; subset reports are retained
so independent runs do not overwrite their evidence.

See `RUST_PORTS.md`, `OWNERSHIP.md`, and each module's README and
`translation.json` for source mapping, interfaces and dependency contracts.

## Rank 39 — plugin SDK registration and exports

The `pluginsdk` registered gate passed on Linux with the unmodified V 0.5.2
compiler at `675daad7e308485b49b6dee6b499df8dc628dcc0`, using
`-ownership -no-skip-unused -nocache -cc gcc -no-parallel` for native builds.
A separate final AddressSanitizer build ran all eight tests with `-gc none`,
`-fsanitize=address -fno-omit-frame-pointer -g`, and
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`; it exited zero without diagnostics.
All nine registered checks passed: frontend and complete native builds, smoke
execution, the eight-test native executable, positive ownership build/run,
and the two expected negative diagnostics. No allocator diagnostic was emitted.

The eight integration tests instantiate all optional export groups and the
14 language/injection adapters, and exercise retained state, activation-error
retention, deactivate-before-first-use, recreation, final destruction, invocation
borrows, field conversions, view and file-operation variants, plugin errors and
syntax offset saturation. The selected Rust file has no embedded tests; these
are native behavioral regressions for its dispatch and conversion contracts.

The source audit and mapping generator pass for all 108 source signatures
(106 bodies, two abstract methods), seven non-module declarations and 77 exact
comments. The generator additionally validates 102 native record shapes and ten
variant sets against the pinned imported SDK/WIT contract manifest.

```sh
python3 scripts/generate_pluginsdk_mapping.py --check
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules pluginsdk
```

The registered evidence is `bin/rust_ports/all_pluginsdk_results.json` and its
per-check logs. Native dispatch is validated; actual WebAssembly component
emission and production host/language adapters remain external integration
work, as described in [`pluginsdk/README.md`](pluginsdk/README.md).

## Rank 34 — Java SDK discovery and JDTLS configuration

All nine `javasdk` registered checks passed on Linux with the same unmodified
V compiler at `675daad7e308485b49b6dee6b499df8dc628dcc0`. The complete native
build, smoke executable, 41-test executable, positive ownership build/run and
both intended negative diagnostics passed with
`-ownership -no-skip-unused -nocache -cc gcc -no-parallel`. The negative fixtures
reject a moved `jdk.home` and a build without ownership; no unrelated compiler
error is accepted as evidence.

The 41 tests include all 31 embedded source tests and ten native regressions.
They exercise discovery and scan invalidation, JRE/full-JDK selection, slow and
concurrent executable probes, metadata nanoseconds and permission changes,
JDTLS runtime isolation and configuration, bundle installation/repair/cleanup,
all six embedded assets, JUnit lookup, ZIP64/name/CRC behavior, component-aware
Windows path helpers, UTF-8 and the pinned serde_json/zmij workspace hashes.
Repeated serialization also verifies that borrowed JSON inputs stay intact.

The final AddressSanitizer build ran all 41 tests with `-gc none`,
`-cflags '-fsanitize=address -fno-omit-frame-pointer -g'`,
`-ldflags '-fsanitize=address'`, `-d javasdk_trace` and `-keepc`.
Execution used `ASAN_OPTIONS=detect_leaks=0:halt_on_error=1` with `LD_PRELOAD`
unset and exited zero without sanitizer or allocator diagnostics. Its only
application warning is intentional: a failure-path fixture supplies a regular
file where a bundle installation directory is required. A compiler warning on
the canonical serializer's sum-type map access remains: every accessed key is
collected from that same map, and direct borrowing preserves ownership.

The shared SDK process adapter was corrected because completed children could
otherwise wait until their query deadline after empty pipes reached EOF. Its
full `sdkdiscover` gate passed all 13 checks. Three additional pipe tests verify
prompt empty/successful output, stderr selection, buffered tails, independently
closed streams and descendants holding inherited pipe writers. Those three
tests also passed a separate AddressSanitizer run without diagnostics.

Source accounting verifies 87 functions (54 production, 31 tests and two test
helpers), 18 non-module declarations and all 159 exact comments. The source
audit reports zero errors. Asset verification independently checks all six JAR
Git blob/SHA-256 identities, ZIP CRCs and Java-build fingerprint
`92cc5db683b0c231`. Formatting and mapping freshness pass.

```sh
python3 scripts/generate_javasdk_mapping.py --check
python3 javasdk/assets/verify_assets.py
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules javasdk sdkdiscover
```

Registered evidence is retained in `bin/rust_ports/all_javasdk_results.json`
and `bin/rust_ports/all_sdkdiscover_results.json` with per-check logs. Windows
path algorithms are exercised on Linux; Windows/macOS process and filesystem
execution is not claimed. Genuine launcher, proxy and version-manager imports
remain the typed contracts documented in [`javasdk/README.md`](javasdk/README.md).

## Workspace settings validation (rank 35)

Validated on Linux with unmodified V `675daad7e308485b49b6dee6b499df8dc628dcc0`, using `-ownership -no-skip-unused -cc gcc -no-parallel`. All **9 driver checks passed**: whole-module checking, native compilation and smoke execution, behavioral tests, the positive ownership fixture, and the specified negative ownership diagnostics. Windows and macOS execution was not performed in this environment.

The source audit preserves the exact rank-35 snapshot (85,061 bytes, 1,789 lines), 68 function bodies and 108 comments. The module README records the behavioral coverage and imported-engine boundaries.

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules workspacesettings
python3 scripts/generate_workspacesettings_mapping.py --check
python3 scripts/audit_rust_ports.py
```

Use writable `TMPDIR` and `VMODULES` directories. Results are recorded in `bin/rust_ports/all_workspacesettings_results.json`; the source inventory and `top100.txt` remain pinned to the original upstream commit.

## Plugin UI declarations validation (rank 40)

Validated on Linux with unmodified V `675daad7e308485b49b6dee6b499df8dc628dcc0`, using `-ownership -no-skip-unused -cc gcc -no-parallel`. All **9 driver checks passed**: whole-module checking, native compilation and smoke execution, behavioral tests, the positive ownership fixture, and the specified negative ownership diagnostics. Windows and macOS execution was not performed in this environment.

The source audit preserves the exact rank-40 snapshot (81,973 bytes, 1,878 lines), 61 function bodies and 171 comments. The module README records the behavioral coverage and imported-engine boundaries.

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules pluginuipoints
python3 scripts/generate_pluginuipoints_mapping.py --check
python3 scripts/audit_rust_ports.py
```

Use writable `TMPDIR` and `VMODULES` directories. Results are recorded in `bin/rust_ports/all_pluginuipoints_results.json`; the source inventory and `top100.txt` remain pinned to the original upstream commit.

## Agent memory validation (rank 41)

Validated on Linux with unmodified V `675daad7e308485b49b6dee6b499df8dc628dcc0`, using `-ownership -no-skip-unused -cc gcc -no-parallel`. All **11 driver checks passed**: whole-module checking, native compilation and smoke execution, behavioral tests, the positive ownership fixture, and the specified negative ownership diagnostics. Windows and macOS execution was not performed in this environment.

The source audit preserves the exact rank-41 snapshot (81,948 bytes, 2,039 lines), 64 function bodies and 79 comments. The module README records the behavioral coverage and imported-engine boundaries.

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules agentmemory
python3 scripts/generate_agentmemory_mapping.py --check
python3 scripts/audit_rust_ports.py
```

Use writable `TMPDIR` and `VMODULES` directories. Results are recorded in `bin/rust_ports/all_agentmemory_results.json`; the source inventory and `top100.txt` remain pinned to the original upstream commit.

## ClickHouse database transport validation (rank 42)

Validated on Linux with unmodified V `675daad7e308485b49b6dee6b499df8dc628dcc0`, using `-ownership -no-skip-unused -cc gcc -no-parallel`. All **9 driver checks passed**: whole-module checking, native compilation and smoke execution, behavioral tests, the positive ownership fixture, and the specified negative ownership diagnostics. Windows and macOS execution was not performed in this environment.

The source audit preserves the exact rank-42 snapshot (81,004 bytes, 1,741 lines), 67 function bodies and 22 comments. The module README records the behavioral coverage and imported-engine boundaries.

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules dbclickhouse
python3 scripts/generate_dbclickhouse_mapping.py --check
python3 scripts/audit_rust_ports.py
```

Use writable `TMPDIR` and `VMODULES` directories. Results are recorded in `bin/rust_ports/all_dbclickhouse_results.json`; the source inventory and `top100.txt` remain pinned to the original upstream commit.

## Agent host operations validation (rank 43)

Validated on Linux with unmodified V `675daad7e308485b49b6dee6b499df8dc628dcc0`, using `-ownership -no-skip-unused -cc gcc -no-parallel`. All **9 driver checks passed**: whole-module checking, native compilation and smoke execution, behavioral tests, the positive ownership fixture, and the specified negative ownership diagnostics. Windows and macOS execution was not performed in this environment.

The source audit preserves the exact rank-43 snapshot (80,737 bytes, 2,070 lines), 114 function bodies and 141 comments. The module README records the behavioral coverage and imported-engine boundaries.

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules agenthost
python3 scripts/generate_agenthost_mapping.py --check
python3 scripts/audit_rust_ports.py
```

Use writable `TMPDIR` and `VMODULES` directories. Results are recorded in `bin/rust_ports/all_agenthost_results.json`; the source inventory and `top100.txt` remain pinned to the original upstream commit.
