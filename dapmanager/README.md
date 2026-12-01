# Native DAP manager

Port of rank 15, `crates/ide-dap/src/lib.rs`, from OpenIDEA commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3`: **114,616 bytes, 2,618 lines,
112 named functions, 34 non-module declarations and 311 comments**.
The 112 functions include the nested recursive port-substitution helper and
one `cfg(test)` setter, `set_jvm_finder`. The selected file contains no actual
`#[test]` test bodies. The native suite exercises that setter's ownership along
with the selected production behavior.

`translation.json` maps every selected function and declaration to a real V
definition. `source_comments.v` retains all selected comments in source order.
Both are independently checked against the unchanged Rust snapshot. These
inventories establish coverage and source identity; they do not alone establish
semantic equivalence.

## Native behavior

The module implements launch configuration merging and debugger preparation,
Ruby/Bundler command construction, Flutter discovery/navigation, lazy and cached
`${freePort}` substitution, external `debugServer` validation, subprocess
connection selection, Cargo launch preparation, and debugger-specific launch
arguments. JSON integer tokens retain their signed/unsigned integer kind; a
floating-point token such as `4711.0` cannot silently become an integer port.
Public `j_decode` and `j_encode` implement this boundary with the reviewed native
JSON core also used by `agentmanager`. Installed connection adapters should use
that reader for DAP bodies and retain exact integer IDs in `json2.Any`.

Session policy is native V. It maintains monotonic IDs, insertion order,
owner-scoped breakpoint stores, first-session verification states, parent/child
sessions, notebook cell filtering, initialization and launch state, explicit
cancellation, and failed-start cleanup. Configuration sends launch/attach
independently from awaiting its reply. Its initialized-versus-launch race,
early-response error handling, GDB 15 delayed launch, Kotlin JDWP setup and
fatal breakpoint errors, Unity thread/settling order, configurationDone handling,
and page networking notification follow the selected source.

Request wrappers implement variables and parallel lazy-variable resolution,
evaluation context fallback, completions, threads, stack-frame fallback,
resume/pause/steps, run to cursor and forced-step breakpoint restoration,
restart/targets, hot reload/restart/code replacement, and memory/disassembly
capability gates. JVM inspection and stream-trace wrappers preserve typed
results, unavailable results, run/session selection and backend replacement.
The small imported `session::Suspension` and `kotlin_lsp::Quirks` rules are native
supporting state: newer stops survive stale resume responses, synthetic Continued
notifications are emitted once, and Kotlin's known threads are tracked by stop
generation independently from suspended threads.

Shutdown preserves the selected terminate/disconnect/signal order, graceful
termination wait, program-exit wait, console drain, final close/removal and Delve
binary cleanup. A retained Session does not retain a closed session's JVM
inspector or JDWP link: those owners are released when processes are killed.
Mirrors and the connection's remaining native resources are released when the
last Session owner drops.

## Imported engine boundary

`new()` installs explicit unavailable dependencies. Offline stores and pure
helpers work immediately; starting a real debugger requires `with_launcher` and
an installed `Dependencies` record. Missing adapter resolution, process launch,
DAP transport, breakpoints, terminal, memory/disassembly and JVM/trace engines
return errors naming the untranslated primitive. Optional providers and lookups
return absence. No default adapter simulates a successful debug session.

The 47 reviewed dependency entries in `translation.json` identify definitions
outside the selected Rust file. Adapter/process I/O, Connection framing and
pending-reply storage, the imported event loop, Java/Kotlin engines, source
mirroring, terminal input and actual JVM inspection remain integration work.
The selected manager does not delegate its configuration or shutdown sequence to
one opaque callback. Imported operations use separate typed callbacks or a typed
`SessionOperation` for the corresponding imported Session helper. Imported
result records are field-complete native DTOs from the pinned sibling modules.

The callback contract is:

- `Dependencies.context` owns the implementation. Every callback borrows that
  explicit owner and must support the concurrency used by parallel breakpoint
  and variable requests. An owning closure capture is unnecessary.
- `launch` creates an `AdapterIo` handle. `open_connection` transfers its native
  resources on success; `release_io` releases them after an opening failure.
  Numeric handles identify resources owned by the installed context.
- `send_request` sends a request and returns a pending-reply ticket without
  awaiting its response. `wait_startup` observes initialization or reply
  readiness; `wait_reply` consumes the reply exactly once. A Closed response is
  a normal failed reply. `ErrorKind.reply_dropped` represents only an outer
  pending receiver disappearing, which page networking treats differently.
- `event_loop` and `drain_output` install their background work and return. The
  former receives owned Session and WeakDebugManager handles. It records state
  through Session's public methods, emits events, and calls `session_closed`
  when the connection ends. It must not retain a strong manager cycle.
- Every blocking callback that accepts a CancellationToken must honor it.
  Configuration races its worker against the caller and Stop tokens; all
  configuration-time requests, breakpoint primitives and exception helpers
  receive that combined token. A cancelled start initiates cleanup immediately;
  an owned result-draining worker releases the cancelled worker's final reply.
  A backend that ignores its cancellation contract cannot be forcibly interrupted
  by V. Shutdown uses its own token so a cancelled start can still disconnect.
- `release_resources` releases the listed connection, mirror and JDWP handles
  idempotently while the dependency context remains alive. A zero connection
  denotes no connection in a partial release. Closing releases the inspector and
  JDWP owners before releasing their numeric link handles; final Session cleanup
  does not release those links twice. The empty default backend cannot allocate
  native resources, so its resource-release callback has nothing to release.

Tests install typed deterministic primitive callbacks. They exercise the native
manager's decisions and event/request order without implementing a fake
production debugger or requiring external debugger binaries.

## Ownership and concurrency

The module requires `v -ownership`. DebugManager, Session, event sinks and
opaque backend contexts retain real `sync.arc.Arc` owners. Event loops retain
real Weak manager references. Capacity-one channels serialize owned manager,
session, suspension and exception-turn state; snapshots return independent
clones. Parallel workers own their Session/token clones and return owned results
through ordered channels, retaining Rust `join_all` result order.

Explicit scoped start/Cargo guards release owned callback contexts on every
early return. They also cover the pinned compiler's heap-lifted callback
parameter cleanup omission. Worker owners are released before sending awaited
completion results. Explicit Arc-array cleanup and `-no-skip-unused` retain
private Drop implementations invoked through generic Arc destructors.

Borrowed map getters clone through explicit iteration. This avoids the pinned
compiler's shallow temporary cleanup for owning map-value `or` expressions.
Byte-validation predicates use borrowed helpers instead of an inlined `any`
break that would incorrectly clean the surrounding owning loop values in this
compiler. Neither workaround changes the compiler or disables cleanup.

`BackendHandle.context()` has an explicit receiver/return lifetime. Callers keep
the owning handle alive while using that view. As documented at repository
level, the pinned compiler has limitations in enforcing some fallible returned
borrows; clients should retain the owner explicitly rather than rely on a borrow
to extend its lifetime. Backend owner replacement and final cleanup are tested
with actual Arc strong counts.

## Validation

Use the repository's unmodified V 0.5.2 compiler at
`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed`, with GCC:

```sh
v -ownership -no-skip-unused -cc gcc -check cmd/check_dapmanager
v -ownership -no-skip-unused -cc gcc -o bin/check_dapmanager cmd/check_dapmanager
bin/check_dapmanager
v -ownership -no-skip-unused -cc gcc -o bin/dapmanager_runtime_test dapmanager/runtime_test.v
bin/dapmanager_runtime_test
python3 dapmanager/generate_mapping.py --check
```

The 24 behavioral regressions include configuration and Unity ordering, child-page and
notebook sessions, first-owner breakpoint states, failed/cancelled starts,
cancellation while a breakpoint request is blocked, retained-session cleanup,
exact numeric/URI/address boundaries, repeated cloned-store getters, variable
and stack fallback, filesystem cleanup, Kotlin generations and stale-resume
event ordering. Ownership fixtures include a positive native executable,
rejected reuse of consumed `config.name`, and the missing-mode module guard.

Validation in this environment uses Linux and deterministic native primitives.
Windows/macOS platform branches and real adapter/JVM integration have not been
exercised here. The default imported engines remain explicitly unavailable.
