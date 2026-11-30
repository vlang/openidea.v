# Native WIT host imports (rank 10)

This module translates `crates/ide-plugin/src/wit_host.rs` from
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The pinned source has 3,454 lines, 232 named functions (including its embedded
cross-platform path test), 34 non-module declarations and 119 comments.
`translation.json` maps each source definition to native V. The complete comment
ledger is `source_comments.v`; source provenance remains in `reference/`.

## Native contracts

`StoreData` owns a `pluginapi.PluginApi`, capability grants, invocation state,
cancellation tokens, budgets and resource tables. Import methods use descriptive
namespace prefixes where Rust traits supplied overlapping names (`project_*`,
`editor_*`, `vcs_*`, `net_*`, `child_*`, `ipc_*`, and so on). Parameters and
results remain typed. Equal existing `pluginapi` records are reused; complete
native records are retained for diagnostics, build dependencies, database
connection details, content-reply diffs and run-target command overrides. Content
diffs retain required sides, while file diffs preserve an absent file separately
from an existing empty file.

Resource handles carry an ID and kind. An invalid, released or wrong-kind handle
returns `ResourceTrap`. Guest-visible failures retain `pluginapi.HostError`
kinds. V `!T` transports both categories without flattening table errors into
ordinary guest errors. Optional resources are zero-or-one-element arrays;
optional strings use `pluginapi.MaybeString`, retaining absence versus empty.
Handles are not reused within an instance. Resource deletion closes child
processes, WebSockets, response streams, IPC connections and OAuth listeners.
Instance destruction closes remaining resources and explicitly releases owned
fields, including the host's shared owner and cancellation tokens. `host()`
borrows the API owner held in a zero-or-one-element array.

`pluginruntime` owns this same import `StoreData`, so calls and imports observe
one set of invocation, deadline, fuel, cancellation and task state. `arm_call`,
`set_call_context`, `set_hard_cancel`, `finish_call`, and `active_task_count`
provide the runtime lifecycle interface. Cooperative cancellation and hard-stop
tokens are distinct: a cooperative cancellation may still receive the one-time
host-I/O unwind grace, matching the Rust hard-cancellation check.

## Policies preserved

Capability and API-version gates, UI interaction restrictions, native resource
traps, per-operation limits, UTF-8 clipping, status menus, notification actions,
process environments, request bodies, secrets and `net:ask` refusal distinctions
remain in native code. File and editor reads retain foreground-buffer versus
disk-byte behavior. Background edits retain a separate strict sandbox resolution
mode. Project resolver fallbacks retain the original root's error when member
roots also refuse a path.

Prompts, clipboard requests, pending commit requests, database connections and
loopback authorization waits are excluded from guest wall-clock budgets. Task
reports renew background budgets and throttle ordinary updates to ten per
second while allowing completion immediately. Blocking I/O reserves 250 ms for
guest error handling and may grant that grace once after a near-deadline failure.

The path validator accepts Unix absolute paths, Windows drive-rooted paths and
UNC paths independently of the host OS. Capabilities preserve host-name
normalization, subdomain wildcard restrictions, lexical filesystem prefixes and
IPC last-segment wildcard semantics. IPC expansion reads only the three source
prefixes (`HOME`, `TMPDIR`, `XDG_RUNTIME_DIR`) without invoking a shell.

## Imported engine boundaries

Wasmtime's generated component ABI belongs to the runtime guest engine; this
module exposes native typed operations rather than implementing a Wasm VM.
The source's 26 bindgen worlds are inventoried in `wit_worlds.json`. No Rust
runtime, browser UI or JavaScript execution is introduced.

`Services` names the remaining imported engines. Default implementations return
explicit missing-dependency failures. The sandbox must implement granted and
writable path resolution, project/member resolution, strict background document
resolution, containment queries and bounded text/binary reads. It is never
replaced by a permissive lexical path check. Complete editor-open selection, diagnostic, dependency,
run-target and database adapters are separate because older translated
`pluginapi` DTOs omit some of those fields. Other compatible host operations
reuse `pluginapi` and inherit its documented external dependencies.

Native filesystem helpers implement metadata, bounded binary reading, sorted
capped directory results and write-size checks. Resolution always goes through
the sandbox service before filesystem access. Directory results are capped
after V's standard library enumerates the directory; the enumeration itself is
not a streaming iterator.

## Verification

Use the repository-pinned V compiler with ownership enabled. All import bodies
must be emitted with `-no-skip-unused` so resource cleanup and unused native
entry points are checked and linked:

```sh
v -ownership -no-skip-unused -check cmd/check_withost
v -ownership -no-skip-unused -cc gcc -o bin/check_withost cmd/check_withost
./bin/check_withost
v -ownership -no-skip-unused -cc gcc -o bin/withost_tests withost/runtime_test.v
./bin/withost_tests
v fmt -verify withost cmd/check_withost
python3 scripts/map_withost.py
python3 scripts/audit_rust_ports.py
```

Ownership fixtures prove a retained clone stays usable, a consumed process
command cannot be reused, and imports fail to compile without `-ownership`.
The audit checks declaration coverage, source identity and exact comments; it
is not a proof of semantic equivalence or a complete IDE build.

The native suite contains 15 regression tests covering the original UI-path test,
capability matching and refusal classes, invalid/stale handles, cancellation and
budget renewal, task cleanup, prompt waits, payload bounds, process approval
context, full diagnostic conversion, explicit dependency refusal, bounded binary
I/O (including empty files), directory ordering, atomic editor-open selection and
owned optional payloads. Generated-C inspection also verifies resource deletion
releases owned table values and final `StoreData.drop` traverses the host owner,
its `Shared` handle, all remaining tables and both cancellation tokens.

The pinned compiler can duplicate cleanup for owning locals in nested early
returns. The native implementation keeps those temporaries in single-scope
helpers and borrows owning optional fields during validation. Final runtime gates
reject allocator diagnostics even if an executable otherwise exits successfully.
