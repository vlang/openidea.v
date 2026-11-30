# Native LSP host operations

This module translates rank 11, `crates/ide-host/src/ops/lsp.rs`, from OpenIdea
commit `37e2e250e935cbf0f8db9d00535bae027d5045f3`. The exact 136,988-byte,
3,330-line source is preserved in `reference/ide_host_ops_lsp.rs`.

`translation.json` maps all 128 source function bodies, including 18 tests and
2 test helpers, and all 7 non-module declarations to actual V definitions.
`source_comments.v` preserves all 144 original comment tokens. The inventory is
coverage evidence; the native runtime tests separately exercise behavior.

## Implemented behavior

The host owns request registration and cancellation, embedded-document routing,
completion-session resumption, server/plugin fallback and merge policy, indexed
references and rename, code-action preparation and execution, language commands,
workspace edit history ordering, refactoring orchestration, library-source
selection/download orchestration, and plugin language visuals.

Completion resumption retains the complete server list and complete plugin
providers while requerying only providers that reported incomplete results.
The word boundary calculation follows the source's UTF-16 cursor handling,
including cursor positions inside a surrogate pair, CRLF trimming and Rust's
Unicode `char::is_alphanumeric` predicate. `generate_unicode.py` reproduces
that predicate from pinned Rust 1.96.0 / Unicode 17 tables; provenance and the
applicable license are adjacent to the generated helper.

Indexed references validate canonical project confinement, snapshot versions,
normalized text hashes, binary/large-file limits and strict UTF-16 boundaries.
Rename preserves native edits, accounts for renamed paths, suppresses indexed
intersections and keeps insertions at edit boundaries. Workspace deduplication
honors resource-operation boundaries and conflicting document versions.

Plugin file actions map resource operations before text edits, reject duplicate
initial text for newly created files, and confine edits/open requests to the
project and configured content roots. Content writes resolve symbolic-link
targets; rename/delete preserve the link directory entry. Git metadata is
rejected both before and after path resolution. Tests use actual files,
symbolic links and resulting edit application.

## Native integration

`Host` holds shared projects and request tokens. `Project` holds the existing
native `lspmanager.LspManager`, completion state, and optional in-memory document
snapshots. The default server adapter calls already translated manager methods
and converts complete typed commands, completions, actions, edits and locations.
`put_snapshot` can mirror unsaved document state; an installed document adapter
provides snapshots not present in the mirror.

Imported modules outside the selected Rust file remain explicit typed
boundaries in `Services` / `ServiceContext`:

- Document storage, syntax nodes, workspace edit preparation/application and
  history are supplied through `DocumentRequest` / `DocumentReply`.
- Plugin registries, providers, protocol merge helpers, language commands and
  visuals use `PluginRequest` / `PluginReply`.
- Maven models/downloads, Python/Ruff, formatting, Git revision documents and
  Kotlin bridge scheduling use `ExternalRequest` / `ExternalReply`.
- Injection, Java refactoring, snapshot and server-name methods from unported
  `ide_lsp` siblings use the named `ServerOp` variants.
- Server message-request answers require an installed registry callback.

Required missing operations return an `unavailable` error naming the missing
operation. An absent optional provider registry reports absence. The selected
source's policies decide which errors may be combined with plugin results;
cancellation and stale-document errors are preserved where the Rust source
requires them. The source itself intentionally allows plugin completions and
some definition results to replace a failed server result.

Native application integrations that retain owned data should implement
`ServiceContext` and pass it to `new_services`. Its explicit shared handle
ensures the environment is released with the final project/services owner.
Function fields remain available for stateless adapters and small test fixtures.
An application should use weak backreferences if its context refers back to the
project, avoiding a cycle of shared owners.

The selected `ide_command::domain!` list is represented by
`command_descriptors`: 67 commands, 61 requiring a trusted project and 6 usable
in Restricted Mode. A native frontend calls `authorize_command` before invoking
the corresponding typed operation. The generator checks names, order and trust
classes against the pinned source. Dynamic RPC argument decoding belongs to the
imported command framework. This module contains no browser or WebView UI.

## Ownership and concurrency

Compile with `-ownership`; importing the module without it fails intentionally.
`Host`, `Project`, cancellation tokens and service environments use explicit
shared ownership and cloning. State channels serialize short updates, and
callbacks execute after state has been returned to its channel.

Plugin and parallel server work run on native threads with owned request data.
Position requests wait on a buffered worker result while checking cancellation;
a cancelled request is removed promptly even while injection refresh remains
pending. A slow imported callback retains only its owned project/token until it
finishes, and does not borrow the cancelled caller's stack. The remaining
imported operations receive a live cancellation token and should honor it.

The pinned compiler needs `-no-skip-unused` for native builds so concrete private
`Drop` implementations used through generic `Arc`/interfaces are retained.
Nested aggregate ownership and early-return cleanup are expressed using named
helpers and explicit clones where required by that compiler; no ownership
checking is disabled.

## Verification

The native test suite preserves 18 upstream test scenarios and adds focused
regressions for Unicode properties, incomplete-provider sessions, cancellation
while refresh is blocked, stale actions/indexed anchors, JSON string roundtrips,
owned service-context destruction and command trust policy. The Ruff test runs
an actual local fixture process against unsaved text. Syntax tests use typed
node fixtures to exercise source-local predicates; they do not claim coverage
of imported Tree-sitter grammars. Windows-specific short-name filesystem cases
are not exercised on Linux.

From the repository root, with the project's pinned compiler:

```sh
v -ownership -check cmd/check_lsphost
v -ownership -cc gcc -no-skip-unused -o bin/check_lsphost cmd/check_lsphost
./bin/check_lsphost
v -ownership -cc gcc -no-skip-unused -o bin/test_lsphost lsphost/runtime_test.v
./bin/test_lsphost
python3 lsphost/generate_mapping.py --check
python3 lsphost/generate_unicode.py --check
```

The `tests/ownership_rust/lsphost_*` fixtures cover valid explicit cloning,
use-after-move rejection and the mandatory ownership guard. Their exact
compiler diagnostics are checked by the repository validation driver.
