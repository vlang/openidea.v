# Native plugin host API port

This module translates `crates/ide-host/src/plugins/api.rs` from OpenIdea commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3`, rank 3 of the repository's test-excluding
source-file ranking. The selected production file's inline tests remain in scope.

`translation.json` maps all 354 named source functions: 345 bodies and 9 abstract
methods. This includes 79 functions in test contexts, of which 43 are annotated
Rust tests. It also maps all 43 declarations outside Rust module declarations.
`source_comments.v` preserves all 310 comments in source order. The repository's
independent audit checks source identity, actual V definitions, mappings and the
comment ledger. That mechanical check supplements the behavioral tests; it does
not establish equivalence by itself.

## Ownership and lifetime representation

Build with `v -ownership`. An ordinary build is rejected by the module's compile
flag guard. Production files carry the `_d_ownership.v` filename gate (before `.c.v`
for platform ABI code), so ordinary mode reaches that guard before parsing
ownership-only array-borrow signatures. The native implementation uses:

- `sync.arc.Arc` for shared host, plugin, process, workspace and credential state;
  `sync.arc.Weak` for the desktop workspace's reference to its host.
- Explicit `clone()` implementations for independent owned values and shared Arc
  handles. Owned arguments move into operations, channels and worker functions.
- Capacity-one channels holding owned state to implement exclusive mutable access.
  State is returned on all scope exits; cell destructors drain and close it.
- `&` arguments for borrowed values, `mut` for exclusive mutation, and explicit
  `'a` lifetimes for returned window and storage-byte views.
- `Drop` and explicit `defer` cleanup for native resources. Temporary Weak
  upgrades explicitly drop their acquired Arc at scope exit, preventing retained
  strong counts in the pinned compiler. HTTP requests use child
  cancellation tokens: header timeout cancels the request; body completion,
  overflow, failure and timeout cancel the response's transport. A successful
  streaming handoff transfers that response's lifetime to the stream registry.
- Explicit `or` blocks when unpacking fallible owned payloads, avoiding the pinned
  compiler's ownership inference gap with postfix result unwrapping.

The pinned compiler accepts the two intentional returned-borrow misuse probes
under `tests/ownership_rust/` even though their types retain explicit lifetimes.
Those probes are reported separately as upstream checker limitations, not as
successful rejections. Port call sites keep the borrowed `Scope` and byte buffer
owners alive. Genuine moved command, text and storage-result probes are rejected.
No compiler patch, unsafe ownership cast or ownership-check suppression is used.

## Native behavior and external modules

The module implements the selected file's workspace/host methods, validation,
trust and capability checks, storage encoding and quotas, secret fallback,
process ownership and output handling, tasks and prompts, settings, status and
context state, decorations, subscriptions, commit requests, and the orchestration
of execution, database, VCS and network operations.

The native document adapter preserves version checks, UTF-16 positions, stale and
invalid edits, and the foreground/background distinction: foreground changes
retain one undo record and a local-change count; background changes do not.

The 77 entries in `external_placeholders.json` identify dependencies implemented
in other source modules or crates. Their typed interfaces and callbacks fail
explicitly when no implementation has been installed, except where the source
contract uses an absent optional value or a best-effort void operation. Major
boundaries include:

| Dependency | Native boundary contract |
| --- | --- |
| HTTP transport | Send one hop with automatic redirects disabled; native code validates every redirect before the next call. Observe cancellation during connection, body reads and blocked chunk sends. |
| HTTP streams, WebSocket, IPC, loopback | Typed owned responses, handles, cancellation and bounded reads; concrete service implementations remain external. |
| `globset` and `ignore` | Compile one complete glob matcher; borrow it in both index and disk paths. An owned walker exposes `next`/`close`, with source traversal options and native early termination. |
| Project index, search, documents and VFS | Typed symbol search, text matching and bounded loading. Native code retains scope, limits, output conversion and unsaved-buffer precedence. |
| Credential vault | Typed Arc-owned vault interface with source-required private file fallback and migration. |
| VCS, SDK, language servers, build graphs and agent fork | Typed host adapters; trust, validation and source-local result processing remain here. |
| Window operations and UI | Native typed event queue and reply lifecycle; a desktop **ui2** consumer is an explicit external integration boundary. There is no browser renderer or web UI adapter. |
| Windows supervised process I/O | Explicit missing dependency before process launch. The implemented and validated process adapter is POSIX. |

POSIX process handling uses native V process ownership plus small libc ABI calls
for `waitid`, group termination and pipe writes. It observes child exit before
reaping, terminates descendants while the group leader's PID remains reserved,
and then reaps. Reader and writer workers own their pipes and Arc handles.

Test fixtures for external services are confined to `runtime_test.v`; their
simplified matching, repository and transport implementations are not installed
as production defaults.

## Native plugin-host integration

The rank-6 `pluginhost` port reuses this module's actual `Shared` state. Public
bridges expose owned grant, subscription and path-filter snapshots, update
locale/workspace, replace one plugin's native UI declarations, and revoke grants,
program pins and session host approvals. Other plugins' records remain intact.
Path subscriptions insert their event kind, and a broad subscription removes the
older path filter, matching the source `Subscriptions` operations.

`host_integration_test.v` verifies these cross-module contracts, retained Arc
workspace snapshots, independent locale/grant/filter copies, revocation
isolation, cancellation descendants surviving intermediate owner release, and
independent pending/approved setting-host snapshots. It adds six integration
tests to the original runtime suite. Cancellation tokens explicitly release
retained ancestor handles in their custom destructor.

## Verification

From the repository root, use `make rust-check`, `make rust-build`,
`make rust-test`, `make rust-ownership-check`, and `make rust-audit` with the pinned V
compiler and the documented environment. The full checker and build include
unused native definitions, so compilation is not limited to the small smoke
program's reachable methods. The ownership runner distinguishes real rejected
moves from known accepted upstream borrow probes.

The native runtime suite passes **52 of 52 tests** with the pinned compiler
under `-nocache -ownership`, with zero V errors, warnings or notices.

The runtime suite covers actual filesystem and POSIX subprocess behavior,
capability and trust policies, storage quotas and symlink substitutions,
credential fallback, UTF-8 output boundaries, lossless streaming/backpressure,
process cancellation/timeouts, prompt ownership, decorations, typed external
boundaries, HTTP cancellation and redirects, and native Arc/Weak lifetimes.
