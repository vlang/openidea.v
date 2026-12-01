# Native WIT host imports (rank 10)

This module translates `crates/ide-plugin/src/wit_host.rs` at
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3` (140,911 bytes,
3,454 lines). Its source snapshot is `reference/ide_plugin_wit_host.rs`.
`translation.json` maps all **232 named Rust bodies** to concrete V definitions,
including the embedded UI-path regression test. All **34 non-module declarations**
and **119 source comments** are retained. The independent inventory is a coverage
and provenance check; the behavior tests separately exercise the implementation.

## Native interface

`new_store(plugin_id, host, sandbox, grants, limits)` returns an owned `StoreData`.
It holds the host in `sync.arc.Arc`, the call context, cancellation, capability
snapshot, budgets and the guest resource table. All code requires `-ownership`.
Native records retain the source wire fields: dependency graph status and parent
indices, diagnostic code/tags/server attribution, optional content-diff sides,
command overrides, invocation settings scope and command chains are preserved.
The default sandbox delegates path resolution, containment, and text and
binary reads to the native `pluginsandbox` port.

Each WIT interface becomes named `StoreData` methods. Prefixes disambiguate Rust
trait methods with the same name, such as `project_read_file`, `fs_read_file`,
`editor_drop`, `websocket_drop` and `response_drop`. WIT `option<T>` returns use
named `Maybe…` records containing `?T`; absent and empty values stay distinct.
The source's nested trapping/recoverable result uses native `!T` with **different
error types**: `WitError` is a recoverable guest error, while `TrapError` identifies
an invalid, released or wrongly typed resource. An engine adapter must preserve
this distinction when returning to guest code.

The selected Wasmtime `bindgen!` declarations are recorded by `binding_worlds()`
(26 world descriptors). Their component ABI generation and linking remain an
explicit dependency of the runtime's component-engine adapter. This module does
not claim to load or execute Wasm by itself, and it does not depend on Rust.

## Implemented source behavior

- Capability checks precede host work in the original order. Dynamic network
  consent distinguishes a refused answer from a temporary grant (`Some(false)`),
  secrets in headers need a separate grant, and request/process/editor/input
  limits retain their original byte units.
- Resources retain native IDs, exact types and owning store lifetimes. A handle
  lookup checks its type and live table entry. Drop releases children, IPC,
  WebSocket, response stream and OAuth listener resources; failed resource
  allocation also releases the newly opened transport. Explicit transport close
  leaves its resource live, so a later resource drop calls the idempotent host
  closer again, matching the source. Invocation resources remain host-owned.
- Prompt and user-wait operations pause both deadline and call-start accounting.
  Background tasks renew the budget, scale fuel with saturation, throttle reports
  and retain completion reports. Host I/O leaves a 250 ms unwind margin and grants
  a single grace window near the deadline. Hard and soft cancellation are separate:
  soft cancellation is visible to host operations but does not suppress that grace.
- Projects retain borrowed generations, member-root fallback and the difference
  between normal reads, content writes and stricter background document edits.
  Editor operations preserve foreground versus background scope and UTF-16
  position fields. Project reads prefer unsaved text buffers; binary reads use disk.
- UI paths are validated for the UI machine, accepting Unix, Windows-drive and UNC
  absolute paths independently of the plugin host OS. Native UI requests are typed
  host callbacks suitable for the V `ui2` adapter; no browser renderer is added.
- VCS, build, commit, events, external path watches, tasks, diagnostics, decorations,
  network/stream/process operations, run targets, keyed terminals, content tabs,
  output, settings, database sources, LSP, extension contributions and agent session
  forking retain the selected file's limits and orchestration.

`finish_call()` ends call-owned tasks and clears invocation/interactivity state
while leaving guest resource handles alive. Runtime supervision must invoke it
on each exit and synchronize the same live `StoreData` deadlines, fuel, task and
cancellation state. `CancelToken.clone()` shares the hard and soft flags.
`StoreData.drop()` performs final cleanup; an explicit destructor is safe before
V's automatic destructor. Host backends keep close/end operations idempotent.

## Imported engine boundaries

`HostApi` has **117 named, fully typed callbacks** corresponding to imported
runtime host operations. Their default implementations return an explicit error
naming the unavailable operation. Supply the IDE's implementations to perform real
host effects. The already translated `pluginapi` has some narrower DTOs, so this
module does not silently erase fields to force a connection to that interface.

`HostApi.context` owns a native `HostContext` interface. Each callback borrows
`&HostContext` as its first argument. Put callback owners in this explicit context
and provide plain functions; the pinned compiler does not reliably destroy owners
captured in function fields. `SandboxServices.context` follows the same rule.
The native resource destructors share the host's `Arc` and the final store release
releases both context owners. The regression checks backing-owner strong counts and
weak-pointer expiry, as well as transport close calls.

`SandboxServices` separately identifies the imported canonical path resolvers,
root-membership checks, project text/binary readers and URL-to-capability parser.
Those defaults fail explicitly. A resolver must retain the original canonical-path,
symlink, project control-directory and capability policy. Native caller code supplies
only the roots and capabilities intended for that exact operation. IPC name validation,
limited environment expansion and capability matching have native adapters.

Native `fs_read_bytes` bounds its streaming read at one byte beyond 16 MiB and rejects
oversized files; EOF is distinct from a real I/O failure. Metadata uses `lstat`, and
directory results are limited and sorted. Host-native file paths are converted to IPC
form on Windows where the selected implementation does so.

## Validation

Use V `f8d1a90af9e56cb7b3bac851071e6b8845ef38ed` with ownership enabled:

```sh
v -ownership -cc gcc -check cmd/check_withost
v fmt -verify withost cmd/check_withost
v -ownership -no-skip-unused -cc gcc -o bin/check_withost cmd/check_withost
./bin/check_withost
v -ownership -no-skip-unused -cc gcc -o bin/withost_runtime_test withost/runtime_test.v
./bin/withost_runtime_test
python3 withost/generate_mapping.py --check
```

The regression suite covers the upstream UI-path cases, Unicode byte clipping,
capability ordering, command validation, soft/hard cancellation, one-shot I/O grace,
background fuel saturation, transport close/drop and allocation failure, prompt scope
and paused budgets, menu/action limits, temporary network grants, secret/body gates,
diagnostic fields and truncation, generation-aware run target registration, missing
adapter failures, type-safe resource traps, binary reads, symlink metadata and final
release of host and sandbox backing owners.
Ownership fixtures under `tests/ownership_rust/withost_*` verify clones/shared
cancellation, reject reuse of a moved command and reject builds without ownership.
