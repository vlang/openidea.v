# Native agent manager

This module translates ranked source #2,
`crates/ide-agent/src/lib.rs` (6,716 lines), from OpenIDEA commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3` into native V.

The selected source's task manager, persistence, queued turns, cancellation,
network recovery, idle release, model switching, session setup, permission
handling, event batching, streaming, and Git orchestration are implemented here.
The source is a backend module: it does not introduce a web UI or a browser.

`translation.json` maps all 260 source functions and 73 non-module declarations
to actual V symbols. The complete 524-comment source ledger is in
`source_comments.v`; native files also explain the ownership and lifecycle
transformations beside the relevant code. The repository audit checks the exact
source snapshot, mapping targets and comment coverage.

## Ownership and concurrency

The module requires `v -ownership`; importing it without that flag fails at
compile time. `AgentManager` owns an `Arc<Shared>` and a locked registry of
`Arc<Task>` handles. Each task owns its state, transport handle, permission
channels, serialized save state and immutable snapshot Arcs. Task backreferences
and delayed idle callbacks use actual `sync.arc.Weak` handles.

Native `shared` records and `lock`/`rlock` preserve the Rust mutex/atomic critical
sections. Owned values cross the public API and event boundaries. Read-only
helpers borrow their input; values retained beyond a borrow are explicitly
cloned. Option payloads that must be read repeatedly are held in native typed
records with borrowed copy accessors, so the owning field is not moved out of a
locked record.

Tokio jobs become native V worker threads. Blocking Git operations capture the
selected Git executable, enter a host-provided `GitScope` on the worker, and
restore it on that same worker. The limit of four simultaneous change reads is
implemented by a bounded channel, with the permit retained until the worker
finishes on either success or error. Opening connections use an owned `Drop`
guard; rollback and model-discovery scopes use explicit, disarmable `defer`
guards.

## Persistence and wire formats

Task files use native typed records and concrete generated codecs. Required
fields, defaults, optional values, field names and serialization skips follow
the pinned serde definitions. Numeric decoding keeps integer lexemes exact and
rejects floating-point values for integer fields. Path sets use sorted arrays;
file stamps use `null` or the original two-element tuple.

Startup reads only task metadata and counts opaque history entries. History
loads on first access. The selective parser validates skipped JSON without
building a history DOM, and unreadable history is not silently overwritten by a
save. Typed history serialization preserves the complete `u128` timestamp range;
the task-head `Value` path retains the source's separate `u64` integer limit.
Atomic saves write a sibling temporary file and rename it. A test-only Arc and
locked map retain the source's successful-write counter.

The native codec generator and its pinned shape/serde metadata are checked in
under `tools/`. It regenerates `codecs_d_ownership.v` without an upstream checkout or a Rust
runtime. See [tools/README.md](tools/README.md).

## Imported-module boundaries

The selected Rust implementation imports provider, JSON-RPC, native CLI,
catalog, worktree, security, memory, timeline and configuration modules. Their missing
implementations are explicit typed boundaries in `ExternalPorts`, `SessionPorts`,
`Connector` and `PeerHooks`. `translation.json` records each group and the default
behavior.

The default skill callbacks use the native discovery, policy, staging and
menu implementation from rank 69. Both ranked files compile through the same
agent manager module. [Rank 69 mapping](agentskills_translation.json)

A host supplies provider discovery and a connector before actual agents can be
launched. Default transports and state-changing external operations fail with
an unavailable error. Missing discovery/catalog services return empty or absent
results. Optional cleanup and notification hooks are inert until installed.
The conversation/configuration adapters contain native supported shapes; adding
provider-specific timeline messages or option schemas belongs at those imported
boundaries. No selected manager function is replaced by a Rust interpreter or a
JSON-only state machine.

Native UI integration belongs to the surrounding V application. The manager
emits typed `AgentEvent` values through `AgentSink`; it has no DOM or web-view
implementation.

## Platform detail

The current validation environment is Linux. Copilot's executable fingerprint
uses the native `statx` interface there, retaining file length and modification
time down to nanoseconds. The portable fallback currently uses V's public
`os.stat` API, whose modification time has whole-second precision. A binary
replaced twice within one second on another operating system may therefore need
a platform-specific metadata extension to invalidate the fallback cache exactly
as Rust `SystemTime` does. Other-platform runtime behavior is not claimed as
validated by the Linux tests.

## Validation commands

From the repository root, with the documented pinned compiler:

```sh
v -ownership -no-skip-unused -check cmd/check_agentmanager
v -ownership -no-skip-unused -o bin/check_agentmanager cmd/check_agentmanager
v -ownership test agentmanager
python3 scripts/audit_rust_ports.py
python3 agentmanager/tools/generate_codecs.py --output /tmp/regenerated-codecs_d_ownership.v
cmp agentmanager/codecs_d_ownership.v /tmp/regenerated-codecs_d_ownership.v
```

The focused tests exercise actual manager/Task/Client/OpeningPeer ownership,
weak callback lifetime, handshake failure cleanup, stale epochs, durable
permission replies, lazy saved history, strict serde shapes, integer ranges,
streaming UTF-16 offsets and hash prefixes, TCP cleanup, Git rewind orchestration,
worker scope/permit cleanup, atomic write counts, and status/model transitions.
The root validation driver also checks expected move/borrow failures and the
mandatory ownership-mode guard against the real module.
