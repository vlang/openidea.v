# Validation of ranked Rust sources 2–12

The rank 10–12 ports were implemented in parallel and integrated on Linux on
**2026-11-30**. Validation uses the unmodified V compiler
`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed` (V 0.5.2), GCC, and **`-ownership`**.
Production, runtime-test and positive-fixture native builds retain every
production definition with **`-no-skip-unused`**. No compiler patch or disabled
ownership check is used.

The new source snapshots were read from a checkout of the exact ranking
baseline, `37e2e250e935cbf0f8db9d00535bae027d5045f3`. Their byte counts, line
counts and hashes match the committed inventory. `top100.txt` is unchanged.

## Rank 10–12 source coverage

| Rank | Module | Rust lines | Functions/signatures | Non-module declarations | Original comments |
| --- | --- | ---: | ---: | ---: | ---: |
| 10 | `withost` | 3,454 | 232 / 232 | 34 / 34 | 119 / 119 |
| 11 | `hostlsp` | 3,330 | 128 / 128 | 7 / 7 | 144 / 144 |
| 12 | `pluginruntime` | 3,154 | 245 / 245 | 38 / 38 | 255 / 255 |
| **Batch** | | **9,938** | **605 / 605** | **79 / 79** | **518 / 518** |

The batch contains 491 function bodies and 114 abstract `HostApi` methods. The
abstract signatures are preserved as a complete typed contract, separately from
the executable bodies. No function or declaration in this batch is excluded.
Embedded source tests/helpers remain in the mapping, with explicit native
fixture differences for tests whose imported engines have not been translated.

Across ranks 2–12, the inventory now contains **2,204 signatures** (2,077 bodies
and 127 abstract methods), **373 non-module declarations**, and **3,408 original
comments**. There are 2,192 native function/signature mappings and 369 native
declaration mappings. The only exclusions remain the previously reviewed 12
browser-only functions/tests and four browser-only declarations at rank 7.

The source audit passes with zero errors. It verifies exact source identity,
actual named V definitions, declarations, ordered comments, and explicit
imported dependency boundaries. Thirteen short-target warnings are reviewed:
the prior eleven retain their earlier explanation below; runtime task-import
registration is accompanied by three complete native refill wrappers, while
`test_event_from_wit` clones a unified native record that carries every source
variant and field. Generated component ABI bindings perform the external type
boundary conversion. Inventory coverage is not proof of semantic equivalence.

## Current batch native results

| Module | Complete production check/build and smoke | Native tests | Positive ownership fixture | Required negative cases |
| --- | --- | ---: | --- | --- |
| `withost` | Pass | **15 / 15** | Pass | **2 / 2** intended diagnostics |
| `hostlsp` | Pass | **40 / 40** | Pass | **2 / 2** intended diagnostics |
| `pluginruntime` | Pass | **15 / 15** | Pass | **2 / 2** intended diagnostics |
| `pluginapi` integration | Pass | **60 / 60** | Pass | **4 / 4** intended diagnostics |

The new negative cases cover moved commands, moved host paths and moved runtime
text, plus each module's mandatory ownership guard. An unrelated parser or
undefined-symbol error does not satisfy a negative case. Allocator double-free
diagnostics fail the driver even when the executable exits zero.

### Host import behavior

The WIT host tests cover resource type/lifetime checks, capability semantics,
command/environment validation, task progress and cleanup, prompt accounting,
soft versus hard cancellation, one-shot I/O grace, input/output limits,
notification and status conversion, complete diagnostics, bounded filesystem
operations and explicit missing adapters. Resource traps remain distinct from
guest-visible host errors. Rich imported records retain fields that the earlier
plugin API subset does not represent.

Native tests exposed duplicate cleanup emitted by the pinned compiler for
owning values in nested early-return scopes. Single-scope helpers and explicit
borrowed option inspection preserve the same behavior while avoiding duplicate
cleanup. Tests retain optional menu/action, clipboard and request-body values
through validation. Empty and bounded binary reads are covered as well. The complete content-diff
record preserves required empty sides when converting into the broader host DTO.

### Host LSP behavior

The LSP suite has 30 orchestration tests and ten text/path regressions. It
preserves the 18 embedded Rust tests and adds coverage for completion-session
resumption, request cleanup, live cancellation, indexed snapshot hashes and
versions, UTF-16 positions, refactoring JSON, code-action ordering, source
selection, joined parallel implementation requests and workspace-edit merging.
The merge regressions retain server edits while inspecting them, preserve
same-entry insertion order and conflicting versions, and canonicalize paths
only before resource operations.

Completion uses native Unicode 17 property ranges derived from Rust 1.96's
pinned tables, including alphabetic combining marks. The generator verifies
its source Git blob. Independent review compared every Unicode codepoint with
the pinned Rust lookup and found no mismatches; third-party provenance is
recorded in `THIRD_PARTY_LICENSES.md`. Snapshot hashing and Document-style
coordinate validation retain CRLF/lone-CR normalization.

Path tests distinguish content writes from entry operations, resolve parent
steps after directory links, apply Git metadata checks relative to a project
root, reject absent roots, preserve ordinary missing paths with redundant
separators, and avoid spending a symlink budget on missing parent components.
Windows-specific runtime behavior remains unexecuted on Linux.

### Runtime and integration behavior

The runtime suite contains seven embedded source tests and eight additional
regressions, plus the mapped source helper. A typed recording engine exercises
API compatibility and strict `u64` semantic versions, metadata total ordering without duplicate cleanup of trimmed temporaries,
cache fallback, foreign imports, optional exports, UTF-8 clipping, UTF-16 ranges,
full-width event numbers, guest rejection, trap poisoning and stderr tails.

Runtime initializers and later calls use the actual `withost.StoreData`, sharing
invocation context, resources, cancellation tokens, deadlines, fuel and tasks.
Native tests verify task fuel refill and cleanup on both successful calls and
traps. The engine ticker is stopped and joined during destruction.

The existing plugin API suite was rerun because the combined module build
exposed optional-value ownership patterns in settings-page validation and
process approval selection. Borrowed copy accessors preserve the settings page
through event emission and preserve the complete command through approval and
launch. Two added regressions bring the suite to 53 runtime and seven host
integration tests. Runtime construction also adopts explicit independent
owners before the pinned compiler releases a heap-promoted setup record.

## Integration limits and earlier results

Component compilation, generated ABI bindings and actual WebAssembly execution
still require `EngineBackend`/`GuestInstance`; `MissingEngine` reports explicit
unavailable errors. The sandbox resolver and full document, syntax, indexing,
history and protocol engines are typed imported boundaries. Required missing
operations fail; fixture adapters verify this batch's orchestration and policy,
not the unported engine implementations. No browser renderer is introduced.
Native workers join their results, but adapters must observe cancellation. A V
panic remains a process failure rather than a recoverable Rust join error.

The two existing plugin API returned-borrow probes still reproduce the pinned
compiler limitation: moving an owner after a fallible lifetime-bound borrow is
accepted. These are reported separately and are not successful rejection tests.
No Windows/macOS native execution or whole-IDE completion is claimed.

Unmodified older modules retain the evidence in the historical record below;
their full suites were not rerun for this batch. The plugin API is the exception
and has the current 60-case result above. The TypeScript record is unchanged.

## Reproduce this batch

```sh
python3 scripts/audit_rust_ports.py
python3 hostlsp/generate_mapping.py --check
python3 pluginruntime/generate_mapping.py
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules withost hostlsp pluginruntime
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules pluginapi
v fmt -verify withost/*.v hostlsp/*.v pluginruntime/*.v \
  cmd/check_withost/main.v cmd/check_hostlsp/main.v cmd/check_pluginruntime/main.v
```

Configure `TMPDIR` and `VTMP` for the local environment when needed. Builds use
`-nocache`, compile test files directly and write detailed logs and JSON reports
to ignored `bin/rust_ports`. The generic `v test` bootstrap remains subject to
the previously documented unrelated ownership failures. All eleven Rust
modules are included when `--modules` is omitted.

## Historical rank 7–9 validation record

The following record is retained from commit
`4e2d4da616e2223fff95a54bbb4538139a415508`. Its references to the current/new
batch mean ranks 7–9, and its counts describe that earlier tree. The current
rank 10–12 and plugin API results are recorded above.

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
