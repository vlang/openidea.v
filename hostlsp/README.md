# Host LSP operations (rank 11)

This native V module translates `crates/ide-host/src/ops/lsp.rs` at
`37e2e250e935cbf0f8db9d00535bae027d5045f3`: 136,988 bytes, 3,330 lines,
128 named functions (108 production and 20 in test scopes), seven non-module
constants/struct declarations, and 144 comments. The unchanged Rust snapshot
is `reference/ide_host_ops_lsp.rs`. `translation.json` maps each source item to
its actual V definition. `source_comments.v` retains every original comment in
source order. The inventory is a coverage check, not proof of equivalence.

## Native implementation

The host owns project snapshots, cancellation registrations and per-window
completion sessions through `sync.arc.Arc` and a capacity-one state channel.
`clone()` creates an independent Arc handle. Required operations return `!T`;
when the Rust result also permits absence, V returns `!Maybe[T]`.

The translated logic includes:

- Embedded-document selection for point requests; formatting and rename retain
  their host document. Request cleanup also runs after refresh errors, backend
  failures and cancellation. Project-scoped requests are cancelled when a
  window changes roots; write requests also cancel when trust is revoked.
- Completion resumption within the same UTF-16 word. Only the plugins that
  previously reported incomplete results are asked again. A complete server
  list and complete plugin items remain stable. Every documented plugin
  completion kind is mapped, and plugin items have server ID zero.
- Native plugin workers, joined concurrent server/provider requests for hover,
  inlay hints and semantic tokens, and parallel implementation queries grouped
  by their injected document. Partial reference streams retain indexed names.
- Navigation priority for declarations, string-owned plugin definitions,
  Maven placeholders and generated PHP IDE helpers. Location and highlight
  merging keeps native ranges and source error-classification rules.
- Indexed reference and rename merging, BLAKE3 snapshot verification, version
  checks, bounded text reads, UTF-16 boundary checks, native rename refusal and
  stale-document errors. Indexed edits yield to intersecting native rewrites;
  insertions on an indexed range's boundary remain distinct. File renames
  retarget subsequent indexed edits before workspace preparation. Workspace
  deduplication preserves ordered inserts within one entry, incompatible
  version constraints and resource-operation batch boundaries.
- Code-action preparation and resolution, plugin provenance, Ruff Optimize
  Imports fallback, disabled reasons, advertised kinds, edit-first command
  ordering, contributed server-command routing and client follow-up filtering.
  A lazy action is resolved by its provider only when needed.
- Plugin file operations before text edits; project/content-root confinement;
  separate content-write versus symlink-entry operations; Git metadata
  exclusion; and opening a plugin target only after applying its edit.
- Refactoring version checks, source-download owner/profile selection,
  snapshot-size gates, diagnostics, links, colors, visual injection generation,
  local-history checkpoints and server administration across open projects.

No browser or Rust runtime is required by these V implementations. Visual
operations return typed native data for the application's UI integration.

## Integration contracts

Construct a `Host` with native `Project` snapshots and a `Services` value.
The native host integration calls `Host.set_projects` whenever windows, roots
or trust change. Every service call receives owned identifiers and typed
arguments through `Call`; long operations receive a borrowed, live
`CancellationToken`. Implementations must observe cancellation and return
promptly. Native workers are always joined, so an adapter that ignores its
cancellation token can delay completion.

`Services.run` dispatches the `Operation` enum. It adapts implementations
imported by this Rust file: `LspManager`, document preparation/application,
formatter, Maven discovery/download, history, and Kotlin bridge scheduling.
`Reply` carries separate typed result fields. The adapter must populate the
field associated with the requested operation; this is an internal native
boundary, not a JSON command router. `Operation.library_plan` receives
`kind: 'availability'` or `'download'` so an adapter can preserve cheap
availability checks versus full model loading. Owner selection and profile
argument construction execute in this module.

`Services.snapshot` must return the current unsaved document text/version.
`by_path` supplies open-document identities. An absent identity causes indexed
validation to read the bounded disk file. `node_at` supplies actual syntax AST
nodes; this module applies the original declaration/string/identifier
predicates. It does not approximate syntax using regexes.

`Services.available` supplies active provider registrations and `has_plugins`
reports the process's plugin host. `Services.plugin` adapts the actor/provider
engine and receives `PluginOperation` plus native arguments. Navigation calls
include a `version_for_path` callback so the index can verify open documents.
`NavigationFound` distinguishes no navigation answer from a present answer
whose target list is empty. `Services.merge` names the three imported complex
hover/inlay/semantic-token mergers. The simple location/highlight mergers
belong to this source and are implemented directly.

Imported protocol records that this file never inspects (for example Java
method signatures, hierarchy forms and diagnostic payloads) use the named
`ProtocolValue` boundary and preserve the complete `json2.Any` wire value.
Their schemas belong to `ide-lsp/types.rs`, which is not one of the selected
files. Records inspected by the source, including completions, edits, actions,
locations, reference results, plugin visual envelopes and source-download
plans, have native fields. The optional/absent distinction is retained. The
native JSON boundary preserves full-width signed/unsigned integers and the
distinction between integer and floating-point values in refactoring arguments.

Missing required engines return explicit `HostError{kind: .unavailable}`.
There are no successful fake LSP responses. The source's deliberately optional
providers and best-effort syntax/notification paths preserve their absent or
ignored-error behavior. `external_placeholders` in the mapping identifies each
such imported dependency. The module does not install live Host/LspManager or
plugin-engine adapters automatically; building the full IDE requires them.

Trust annotations from the Rust command dispatcher are enforced at the native
entry points that start trusted operations. Workspace-edit preparation,
application/undo/redo, server status and diagnostics replay retain the source's
always-available behavior. The globally scoped message-answer function takes
an explicit `Host` adapter rather than accessing a process-global Rust runtime.

## Validation

Run the repository gates with the previously validated V revision
`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed`:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' --modules hostlsp --mode all
python3 hostlsp/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
/path/to/v fmt -verify hostlsp cmd/check_hostlsp
```

`-ownership -no-skip-unused` is required for native builds and tests, ensuring
all translated bodies and generic Arc destructors are emitted. Positive and
negative fixtures cover cloning, shared cancellation, a consumed project path
and the compile-time rejection of importing without ownership mode.

`runtime_test.v` contains 30 tests and ports the embedded assertions for completion, error precedence,
Ruff action policy, indexed editing/navigation, syntax classifications and file
confinement. It also covers completion sessions through actual service calls,
request-registration cleanup, hash/staleness checks and project-scope
cancellation. The original end-to-end Rust tests invoke unported formatter,
document and tree-sitter engines; the native tests explicitly supply those
imported boundaries and verify the selected file's decisions. They do not
claim to test a native Ruff process runner or all language grammars. The mapping
records these differences on the affected test entries.

`text_paths_test.v` adds seven path and Unicode edge-case regressions. The smoke
entry builds all functions, verifies Arc/cancellation behavior, UTF-16
completion identity, deduplication and explicit missing-engine failure.
