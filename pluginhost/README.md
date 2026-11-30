# Native plugin host

This module translates rank 6 in `top100.txt`,
`crates/ide-host/src/plugins/mod.rs`, at upstream revision
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The selected input contains 4,027
lines, 171 named functions including its test context, 27 non-module
declarations, and 341 comments. `translation.json` maps each selected function
and declaration to its V definition. `source_comments.v` retains the complete
comment ledger, including comments inside the three upstream regression tests.
The independent repository audit checks these counts and targets.

## Implemented orchestration

The host owns the package catalog, persisted enabled/theme state, consent ledger,
plugin runtime actors, extension contribution snapshots, event queues, and
pending install/uninstall transactions. Its native code implements:

- Package validation before installation, prepare/commit ordering, lazy code
  activation, linked and project package synchronization, restricted-project
  checks, startup activation, idle reclamation, crash accounting and retry delay.
- Required and optional permission decisions; consent and capability updates;
  persistent and session-only setting-derived hosts; remembered host revocation;
  executable choices, project overrides, and Blake3 content pins.
- Update previews, signature decisions, active/previous version handling,
  restoration of earlier grants after an update fails, and retryable uninstall
  journals with path containment and symlink checks.
- Command, run-anything, run-configuration, view, service, syntax, and commit-check
  dispatch through one serialized runtime actor, with cancellation, call budgets,
  error accounting, and owned replies.
- Event subscriptions, filesystem merging, debounce and maximum-wait rules,
  protected terminal events, per-window mailboxes, project generations, deferred
  execution-time eligibility checks, and completion guards.
- Native theme, locale, assets, contribution, workspace, process, prompt, and
  status APIs. Syntax providers retain a weak host reference, so they return no
  result after the host's last strong owner is gone.

`PluginHost.registry()` returns a typed live `ExtensionRegistry` handle for
extension-point registration and contribution access. `ui_snapshot()` is the
separate UI contribution snapshot. The two source concepts remain distinct.

## Ownership and concurrency

Build with **`v -ownership`**. `ownership_notd_ownership.v` rejects ordinary
builds; implementation files use the `_d_ownership.v` selection convention.
There is no `manualfree`, unchecked shared global, raw-pointer ownership
substitute, or ownership-disabled path.

`PluginHost`, `LoadedPlugin`, actor handles, and event completion guards use
real `sync.arc.Arc`; syntax and queued actor references use `Weak`. Independent
owners are retained with explicit `.clone()`. Identifier accessors have explicit
borrow lifetimes. A capacity-one channel contains each mutable state value;
taking it transfers exclusive access to the operation until the value is put
back. Catalog state is released before invoking runtime, extension, or UI
callbacks. The lifecycle gate serializes operations that replace packages or
change their permissions.

The actor keeps an unbounded owned FIFO inside its state. Admission and shutdown
share that state gate: an accepted request is executed or receives a stopped
reply, and post-shutdown requests are rejected. Runtime handles are opaque;
identity comparisons use `arc.ptr_eq`, including when an external runtime reuses
a numeric handle. A trap stops the actor, publishes its crash, releases the
external instance once, and drains pending requests.

Filesystem mailbox extraction, generation/project checks, path-filter checks,
and running-batch metadata happen when the actor actually dequeues a batch.
Changes that arrive while it is busy therefore merge into the same pending
filesystem batch. An `Arc[BatchTicket]` keeps the completion guard alive across
explicitly cloned delivery/job handoffs; the last owner decrements pending work
and removes only the mailbox/running token belonging to that batch. Explicit
cleanup also covers rejected jobs and weak-reference upgrades. The actor job
stores its optional delivery as a zero-or-one owned array and borrows the
indexed element while executing it. This keeps ownership explicit at a compiler
edge: extracting a custom-destructible value from a borrowed optional generated
a shallow temporary followed by a destructor, releasing the original payload
too early. The Arc guard and array boundary avoid that premature destruction.
Custom destructors explicitly release their Arc fields and replace owned
collections with empty values; the pinned compiler does not automatically
destroy fields after calling a custom destructor. Actor shutdown also detects
its own worker thread and skips joining itself when the final host owner is
released by a completed delivery.

Owned result handles and catalog snapshots have explicit scope cleanup. Snapshot
loops borrow indexed entries instead of creating extra Arc owners for each loop
binding. State values are sent back to their channels before returning derived
results; the pinned compiler can otherwise destroy local fields after a deferred
send. Native owner-count assertions cover teardown as well as functional output.

## Integration with the existing PluginApi port

The runtime activation adapter receives an owned `pluginapi.PluginApi` bound to
the host's actual `pluginapi.Shared`. Host changes update that same Shared:
consent and revocation, executable pins, session-only hosts, contribution
replacement, locale, workspace, and cleanup are visible to runtime API calls.
The host reads runtime-installed subscription kinds, current debounce values,
and path-filter snapshots from Shared. Removed debounce subscriptions disappear
from the next dispatch snapshot.

Native ledger persistence uses `grants.v.json` with a versioned envelope and an
explicit migration-completion flag. Failed or unavailable legacy migration
remains pending across ordinary consent saves and process restarts. The native
format does not imply compatibility with Rust's ledger serialization. The
legacy-migration service receives complete grant requests and must return the
proper migrated grants, including `ask_on_use` semantics.

## Explicit external-module boundaries

`Services` in `services_d_ownership.v` names dependencies imported from other
Rust modules. These are the extension points for later translation; selected
`plugins/mod.rs` functions have native bodies. The production defaults report
an explicit dependency error when an unavailable engine is needed. They do not
pretend to parse a manifest, run Wasm, verify a signature, install a package, or
complete a legacy migration.

| Boundary | Contract for an adapter |
| --- | --- |
| Manifest, docs, icon, registry | Parse/validate the original package format, return typed declarations, prepare without side effects, and commit contributions transactionally. The small manifest docs/icon fallback only exposes already supplied native fields. |
| Wasm engine and runtime | Compile/check components, activate with the supplied PluginApi and granted capabilities, execute typed `CallRequest` values, and release an instance through the paired stop hook. |
| Runtime traps | Catch guest and host panics inside the runtime adapter and return `ActorReply{failure: .trap}`. Native V `panic` terminates the process; it is not used as a recoverable exception mechanism. |
| Signatures and installation | Verify/revoke signer identities, hash complete package content, copy/version packages, activate prior versions, prune, and recover transactions. |
| Dependencies and subsystem cleanup | Supply extension dependency relationships and cleanup for the unported watcher, database, skill, language, and run-configuration subsystems. |
| Path filters | Inspect the supplied Shared path-filter snapshot and implement the imported glob/filter engine. Without a matching installed filter the default passes events through; with one it reports an explicit unavailable-engine error. |
| Relative events and watcher snapshots | Supply the imported event payload/path conversion and native watcher changes. WorkbenchEvent retains native typed dispatch metadata; richer external variant payloads require the corresponding adapter. |
| Legacy grant migration | Return migrated grants for complete required/optional requests. The default reports the missing ledger migration engine and leaves migration pending. |

Empty cleanup/release hooks represent no registered resources. An integration
that creates such resources must also install the matching hook. The callback
boundary is native V and carries owned values or borrows with explicit lifetimes.

## Native ui2 boundary

This host module contains no browser, HTML, JavaScript, Tauri, or webview UI
implementation. UI-facing output is native `HostEvent`, `UiContribution`, theme,
view, and status data for the application's **V ui2** adapter. The original Rust
comments remain in the provenance ledger; their historical Tauri references do
not select a web transport in this implementation. UI modules themselves are
outside this selected-file port.

## Validation

The repository driver uses the pinned V compiler and enables ownership for
checks, native builds, runtime tests, and move/borrow contract fixtures:

```sh
python3 scripts/check_rust_ports.py --help
python3 scripts/audit_rust_ports.py
```

To compile a standalone smoke binary from the repository root:

```sh
v -nocache -ownership -cc gcc -no-skip-unused \
  -path '@vlib|.|@vmodules' -o bin/check_pluginhost cmd/check_pluginhost
```

The module's runtime tests exercise the translated orchestration with explicit
fixture adapters. They preserve the upstream glob, actor-trap, and concurrent
activation/dispatch regressions, and add transaction rollback, actual PluginApi
grant/session/pin synchronization, blocked-actor filesystem merging, debounce
removal, closed-generation rejection, protected-event saturation, post-shutdown
guard cleanup, reused runtime-handle identity, weak-host expiry, and persistent
migration retry cases. Fixture manifests are deliberately JSON supplied through
the injected parser; they do not claim that the production TOML/Wasm engines
have been translated.
