# Plugin component runtime (rank 12)

Native V translation of `crates/ide-plugin/src/runtime.rs` at upstream commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The exact source snapshot contains
3,154 lines, 245 named functions (131 bodies and 114 abstract HostApi methods),
38 non-module declarations and 255 comments. `translation.json` maps every
selected function/declaration to an actual native definition; `source_comments.v`
retains the original comments in source order.

## Native policies

The module implements component API compatibility checks with unsigned 64-bit
semantic versions, highest imported/exported API selection, foreign-import
rejection, cache names and corrupt-cache recovery, unique temporary writes,
epoch ticker ownership, per-call fuel/deadline/cancellation arming, invocation
cleanup, task lifetime and fuel refill, stderr draining and trap descriptions.
The API rules distinguish major-zero minor lines, released API minor additions,
patch compatibility, and strict semantic-version syntax.
Highest-version selection follows Rust `semver::Version`'s total ordering,
including numeric build metadata and its leading-zero tiebreak.

`Runtime` exposes all selected lifecycle, command/event, view/service, syntax,
indexing, completion/action, diagnostics, hover/inlay, language-feature, run/test,
search/endpoint and MCP methods. Their source-local routing, optional-export
fallbacks, bounded result sets, string clipping and conversions are native V.
UTF-8 byte clipping never splits a code point; run configuration completion
ranges count UTF-16 code units. View extensions retain the source's unknown and
malformed-data fallbacks. HTML is retained only as bounded contribution data;
this module neither renders it nor introduces a browser UI.

## Shared host-import state

`pluginruntime.StoreData.imports` owns the actual `withost.StoreData`. Guest calls
and host imports therefore use the same deadline, active fuel, cancellation
tokens, invocation context, resource table and task list. `arm_call`,
`set_call_context` and `finish_call` are called around every guest invocation.
Hard cancellation signals both tokens; soft cancellation signals cooperative
host work while leaving the guest instance usable. All per-call tasks end on
success and on a trap. The engine's shadowed task imports use the concrete
`task_begin_refill`, `task_report_refill` and `task_cancelled_refill` wrappers,
which execute the import and then refill the running store from its active
fuel budget.

The 114 abstract `HostApi` signatures are retained as a typed contract. Existing
`pluginapi` DTOs are reused where they retain the full shape. Rich dependency,
run-target, data-source, diagnostic and invocation records use `withost` types.
The three source trait defaults remain executable native functions.
The default project lookup delegates to a typed sandbox root resolver, retaining
the imported resolver's real-path policy instead of approximating it lexically.

## Component engine boundary

Wasmtime and its generated component bindings are imported dependencies of the
selected source. They are represented by `EngineBackend` and `GuestInstance`.
The backend must implement native component compilation, serialization,
link/type checking, optional export discovery and guest execution. Engine
configuration requires component-model support, fuel consumption and epoch
interruption. Instantiation passes explicit memory/instance/table limits, a
bounded stderr sink and an empty WASI environment, argument list, directory
list and network grant. Epoch callbacks must invoke `StoreData.epoch_check`.
The backend must bind the task refill wrappers before executing components.
Component initializers receive the same armed StoreData and explicit initial
fuel/epoch settings as later calls; they have no separate unrestricted store.

`MissingEngine` returns explicit unavailable errors. This module does not
execute Wasm without a supplied native engine. Cache compatibility hashes are
provided by that engine; the module implements the BLAKE3 file hash and the
source's filename layout. Generated ABI records cross the adapter as typed
native records rather than untyped JSON. JSON is used only where the source's
released extension protocol carries JSON.

## Ownership and verification

Every production V file is guarded by the mandatory `-ownership` configuration.
The engine owns its ticker and stops/joins it during destruction; Arc-backed
cancellation handles can outlive an individual call without owning the runtime.
Calls consume owned requests/results, and conversions clone retained borrowed
data explicitly. A trapped native instance rejects later calls until replaced.

The native regression suite includes all eight selected test/helper functions
from the embedded Rust test module. Additional cases cover semantic-version
limits, API compatibility, UTF-8 and UTF-16 boundaries, cache fallback, optional
export precedence, task fuel refills, shared host context, cancellation, cleanup,
trap poisoning and stderr tails. Engine tests use a typed native recording
adapter; they test runtime policy, not Wasmtime implementation behavior.

Run from the repository root with the pinned compiler:

```sh
v -ownership -no-skip-unused -check cmd/check_pluginruntime
v -ownership -no-skip-unused -cc gcc -o bin/check_pluginruntime cmd/check_pluginruntime
v -ownership -no-skip-unused -cc gcc -o bin/pluginruntime_test pluginruntime/runtime_test.v
./bin/pluginruntime_test
v fmt -verify pluginruntime/*.v cmd/check_pluginruntime/main.v
python3 pluginruntime/generate_mapping.py
```

The root `rust-build`, `rust-test`, `rust-ownership-check` and `rust-audit` gates
include the module. Positive and negative ownership fixtures exercise the real
public API, including moved text and compilation without ownership mode.
