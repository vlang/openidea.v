# Native plugin component runtime

`pluginruntime` translates rank 12, `crates/ide-plugin/src/runtime.rs`, from
OpenIDEA commit `37e2e250e935cbf0f8db9d00535bae027d5045f3`. The exact
3,154-line Rust snapshot is in `reference/ide_plugin_runtime.rs`.

The module requires V's `-ownership` mode. `translation.json` maps all 245
named Rust functions (131 bodies and 114 abstract HostApi methods) and all
38 non-module declarations to actual V definitions. Seven original tests
and their helper are translated; `source_comments.v` preserves all 255
source comments. `generate_mapping.py --check` checks the native inventory.
This inventory checks coverage, not behavioral equivalence by itself.

## Native behavior

The runtime owns engine/component handles, per-call context, resource cleanup,
cancellation, deadlines, task-driven fuel renewal, capped stderr, error shaping,
compiled-component caching, strict API version validation and all selected-file
provider conversions. It preserves the exact required and optional export
probe/load order. Optional probe failures are ignored; loading an interface
that was successfully probed is fatal. Fuel and the epoch deadline are armed
before a component start function can run. Every failure path releases the
resources created before it.

`StoreData.host` is the actual `withost.StoreData` from rank 10. There is one
live resource table, HostApi context, invocation, capability grant set, deadline,
active fuel budget, task registry and hard/soft cancellation token. No mirrored
host budget is synchronized after the fact. `RuntimeSetup.host` transfers the
complete `withost.HostApi` callback record directly into that store. A generic
borrowed owner exchange leaves valid empty records in the consumed setup for
error cleanup; this avoids the pinned compiler's partial-field move cleanup
limitation. The local
`HostApi` facade exposes all source trait operations and their field-complete
rank-10 DTOs. Source defaults for project selection, path subscription
and path watching have native bodies.

All guest calls use a typed `CallRequest` and `GuestReply`. Native call wrappers
select the export, initialize invocation resources and interaction permissions,
clip result sizes, convert diagnostics and positions, and always clean tasks and
invocation state after the ABI returns. A guest-declared error remains distinct
from a VM trap. Trap messages include the source's bounded stderr tail and use
the actual renewed fuel budget.

The cache combines the native BLAKE3 module digest with the engine's 64-bit
compatibility identity. Corrupt precompiled artifacts are removed and compiled
again. Writes go through a unique temporary path followed by native rename.

## Imported engine boundary

Wasmtime, generated canonical ABI bindings, and the application's concrete host
services are imported dependencies. They are represented by typed adapters,
not reimplemented by this selected-file port. The default adapter fails with an
explicit unavailable error; it never claims to compile or run a Wasm component.
`EngineServices` provides primitive create/link/compile/prepare/probe/load/invoke
operations. Native code retains source-local orchestration around those
primitives. `translation.json` lists each external dependency and its behavior.

An installed engine adapter owns `EngineServices.context`, implementing
`EngineContext`. Every callback receives a borrowed `&EngineContext`; owning
closure captures must not be hidden in function fields. The weak epoch worker
releases its temporary strong owner before sleeping and stops once the final
engine owner disappears. Components retain an engine owner until they release
their VM handle. Instances release their handles before their store and host
contexts. Explicit `.drop()` calls are idempotent where exposed.

An adapter must install `StoreData.epoch_check()` as the one-tick store callback,
use the actual `StoreData.host` for WIT imports, provide the VM's compatibility
hash, and shadow the three exact tasks imports with the registered fuel-refill
hook. After the host task method returns, `StoreData.refill_task_fuel()` applies
the host's current active fuel budget to the VM. ABI marshalling and actual
Wasm execution require this adapter; tests use deterministic typed primitives
to verify the native policy and cleanup, not to claim a Wasmtime implementation.

## Native UI

Views remain native typed tree, list, form, table and message models. The
released extension cases support readonly text, labels, sortable tables and
row/sort events. Unknown or malformed extensions degrade as in the Rust source.
HTML payload clipping is preserved as inert data; `native_view()` turns an HTML
body into a native unsupported-view message. No browser, webview or executable
HTML renderer is introduced.

## Validation

With V 0.5.2 commit `f8d1a90` and the repository modules available:

```sh
v fmt -verify pluginruntime cmd/check_pluginruntime
v -ownership -cc gcc -check cmd/check_pluginruntime
v -ownership -cc gcc -no-skip-unused -o bin/check_pluginruntime cmd/check_pluginruntime
v -ownership -cc gcc -no-skip-unused -o bin/pluginruntime_tests pluginruntime/runtime_test.v
bin/check_pluginruntime
bin/pluginruntime_tests
python3 pluginruntime/generate_mapping.py --check
```

The native tests cover original view/event/path cases, UTF-8 clipping and lossy
stderr decoding, full-width semantic versions, shared hard/soft cancellation,
required versus optional exports, cleanup after each instantiation failure,
invocation/task cleanup, guest versus trap errors, cache corruption recovery,
UTF-16 completion bounds, result limits, interaction flags and final context
release. The `tests/ownership_rust/pluginruntime_*` fixtures check explicit
cloning and borrowed reads, require ownership mode, and reject reusing consumed
runtime setup or engine service values.
