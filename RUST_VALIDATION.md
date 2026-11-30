# Validation of ranked Rust sources 2–6

The rank 4–6 implementation and integration checks were performed on Linux on
2026-11-30 with the unmodified V compiler
`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed` (V 0.5.2), GCC, and **`-ownership`**.
Whole-module native builds additionally use **`-no-skip-unused`**.

The source inventory is pinned to
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The fresh depth-one upstream clone
fetched `c0b5789dd6215e4fab9c0118f8ea5438d52417d8`; all three newly selected
files are byte-identical to the ranked baseline. The ranking was not changed.

## Source and comment coverage

| Rank | Source | Functions / signatures | Bodies | Abstract methods | Non-module declarations | Comments |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 2 | `crates/ide-agent/src/lib.rs` | 260 / 260 | 256 | 4 | 73 / 73 | 524 / 524 |
| 3 | `crates/ide-host/src/plugins/api.rs` | 354 / 354 | 345 | 9 | 43 / 43 | 310 / 310 |
| 4 | `crates/ide-lsp/src/lib.rs` | 177 / 177 | 177 | 0 | 41 / 41 | 375 / 375 |
| 5 | `crates/ide-build/src/maven.rs` | 167 / 167 | 167 | 0 | 35 / 35 | 373 / 373 |
| 6 | `crates/ide-host/src/plugins/mod.rs` | 171 / 171 | 171 | 0 | 27 / 27 | 341 / 341 |
| **Total** | | **1,129 / 1,129** | **1,116** | **13** | **219 / 219** | **1,923 / 1,923** |

The three new ports cover **13,333 source lines, 515 named functions, 103
non-module declarations, and 1,089 comments**. Embedded tests and their helpers
are included in the inventory; production-function counts are 166 for LSP,
107 for Maven, and 161 for plugin host.

`scripts/audit_rust_ports.py` passes with zero errors. It independently checks
source hashes and sizes, the unchanged ranking, native definitions for every
mapped function and declaration, exact ordered comment preservation, and the
separation of imported dependency placeholders from selected-source bodies.
Ten small-target review warnings identify wrappers or helpers whose mappings
also point to their shared implementation and explain the delegation. This is
an inventory and provenance check, not a proof of semantic equivalence.

The first TypeScript port is unchanged. Its previously recorded audit results
remain in `VALIDATION.md`; that audit was not rerun in this round because the
development-only TypeScript package was not installed. The native ports do not
depend on Node or TypeScript at runtime.

## Whole-module native builds

| Module | Latest result |
| --- | --- |
| `agentmanager` | `-ownership -no-skip-unused` native build and smoke pass |
| `pluginapi` | `-ownership -no-skip-unused` native build and smoke pass |
| `lspmanager` | `-ownership -no-skip-unused` native build and smoke pass |
| `maven` | `-ownership -no-skip-unused` native build and smoke pass |
| `pluginhost` | `-ownership -no-skip-unused` native build and smoke pass |

Every production definition participates in these native builds, including
functions not called by the smoke program. No compiler patch, disabled
ownership check, or excluded production function is used.

## Native behavior

| Suite | Latest result and scope |
| --- | --- |
| LSP | 22 / 22 pass: source scenarios plus synchronization, UTF positions, cancellation, retry, generation, scope, weak callbacks, settings, and startup order |
| Maven | 57 / 57 pass after the parser ownership-boundary change; no allocator diagnostics |
| Plugin host | 17 / 17 pass: 13 actor/lifecycle/event tests and 4 migration/persistence tests |
| Plugin API integration | 6 / 6 pass: real Shared state, cancellation descendants, and pending/approved setting hosts |
| Existing plugin API runtime | 52 / 52 pass after the integration changes |
| Existing agent manager | 40 / 40 in the prior 2026-11-29 baseline; source and tests are unchanged, and the entire native production build was rerun |

The plugin API integration review corrected path subscriptions so they also
register their event kind. Switching to a broad subscription removes the old
path filter and debounce. Tests exercise the actual `PluginApi` and the same
`Shared` instance read by the new host. A native HTTP cancellation fixture now
waits for its completed marker payload, retaining the original deadline,
instead of racing the worker between file creation and writing.

The cancellation token's custom destructor now releases its retained ancestor
handles. Indexed ancestor access avoids temporary Atomic clones that the pinned
compiler did not release. Fresh generated-C inspection confirms cleanup of the
original array and exactly one retained ancestor per explicit clone; the native
suite checks cancellation after intermediate and root owners are dropped.

Setting-derived network hosts retain separate pending and approved snapshots.
The integration regression covers a missing approval, persistent approval, a
stale approval, session approval, and forgotten approval without consuming the
parsed host while constructing either output field.

Maven's suite includes all 55 embedded Rust scenarios and two additional
regressions for retained-cache invalidation after a same-size edit and disabled
profile precedence. Native XML/JAR/POM/navigation tests require no Maven
installation or network access. LSP tests use typed transport and language
adapters to exercise selected-source routing, lifecycle, and request logic.

Plugin-host tests use a native serialized actor and typed runtime adapter.
They cover trap replies, concurrent activation and event dispatch,
transactional prepare/commit failure, grants reaching the actual plugin API,
event coalescing, debounce removal, generation closure, and persistent migration.
Imported production engines still require their own integration tests.

The 13 actor/lifecycle/event tests also pass an AddressSanitizer diagnostic
build with ownership checking, `-gc none`, and `detect_leaks=0`. This detects
invalid accesses; it is not a global leak scan. Explicit Arc-count regressions
verify final plugin and batch-owner release. The recorded 17-case native result
uses ordinary GCC/default-GC builds with ownership enabled.

## Ownership contracts and cleanup

| Contract gate | Result |
| --- | --- |
| Positive ownership programs | 5 / 5 compile and run |
| Required negative ownership cases | 14 / 14 produce their intended diagnostics |
| Returned-borrow compiler probes | 2 pre-existing limitations reproduced and reported separately |

Fixtures import the actual translated modules. Negative cases pass only when
compilation fails with the expected ownership diagnostic; an unrelated parser
error or missing dependency is a failure. All five Rust modules reject imports
without ownership mode. Positive programs check cloned and borrowed data as
well as shared manager, cancellation, and plugin-host handles.

Several implementation patterns address defects observed in the pinned compiler
while keeping ownership checking enabled:

- LSP workers return owned answers through ordered channels. This preserves
  concurrency and result order without arrays of owning `thread T`, for which
  this compiler emits incorrect cleanup code.
- The Maven JDK-range matcher keeps owned bounds at one function scope. This
  avoids duplicate cleanup generated for a nested early return. Native tests
  must run without allocator diagnostics, even when the process otherwise exits
  successfully.
- Both public effective-POM parser entry points explicitly clone the shared
  private parser's result once. The compiler otherwise loses move inference
  for the loop-built result array. The original use-after-move probe and a
  repository-aware counterpart require the intended rejection; positive callers
  continue to compile and use the owned results.
- Plugin actor deliveries use a zero-or-one owned array with indexed borrowing.
  An AddressSanitizer diagnostic identified premature destruction of a shallow
  temporary produced for a borrowed optional custom-`Drop` payload. The array
  avoids that lowering; explicit Arc guards retain batch completion ownership.
  A fresh cloned event also avoids an owning self-update that freed its source
  fields. Final gates use ordinary GCC builds with ownership enabled.

Actual `Arc`/`Weak` handles retain shared ownership. Snapshots copy retained
data and do not return borrows into a released state gate. Native drop guards
and explicit cleanup cover resources and actor/event work; tests also exercise
final-owner release, weak expiry, and independent retained snapshots.

## Known compiler and integration boundaries

Two pre-existing negative probes reproduce a limitation in the pinned checker:
it accepts moving an owner after a fallible function returns a lifetime-bound
reference. The affected cases are the plugin window name and storage-byte view.
They are reported as **known compiler limitations**, never as successful
ownership rejections. Actual call sites retain their owners for the full
borrowed use. See `OWNERSHIP.md` for this and the previously documented
fallible-result shorthand limitation in the binding port.

LSP transport, sibling conversion/language helpers, Wasm compilation/runtime,
extension engines, marketplace verification, installation, and legacy ledger
migration remain explicit external interfaces where their defining source
files were outside this request. Named unavailable adapters are recorded
separately in each module's mapping. They do not stand in for functions defined
in the three selected source files.

Native Maven adapters include XML parsing, declared-encoding conversion,
filesystem discovery, and JAR access. Unmarked invalid UTF-8 falls back to
Windows-1252; Rust's external language-based `chardetng` detector is not ported.
Rust's process-global Maven caches become reusable owned `Cache` instances;
callers retain a cache to share it across operations. Convenience functions use
an independent cache per call.

The plugin runtime adapter must translate guest/host traps into `ActorReply.trap`.
A native V process panic is not a recoverable exception. A configured runtime
also supplies interruption and release callbacks. Native subprocess supervision
in the existing plugin API is implemented for POSIX; its Windows child-stdio
boundary remains explicitly unavailable.

UI calls are native data/event boundaries for **V `ui2`**. No UI source module,
browser frontend, HTML renderer, or webview was translated. The existing optional
`cmd/openidea` demonstration imports real `ui2`; its previously documented
upstream ownership/native-library limitations are separate from the compiled
backend modules.

## Reproduce

```sh
python3 scripts/audit_rust_ports.py
python3 pluginhost/generate_mapping.py --check
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' --mode all
```

For the newly selected modules only:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' --mode all --modules lspmanager maven pluginhost
```

The driver builds test files directly because the pinned compiler's generic
`v test` bootstrap has unrelated ownership failures. Native builds run
sequentially with `-nocache` to bound temporary storage. It checks required
negative diagnostics and records known limitations separately. Allocator
double-free messages fail the gate even if the program exits zero. Logs and
machine-readable reports, including results retained for each selected module
subset, are written under the ignored `bin/rust_ports` directory.

See `RUST_PORTS.md`, `OWNERSHIP.md`, and each module's README and
`translation.json` for the implementation and dependency contracts.
