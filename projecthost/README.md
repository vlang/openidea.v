# Native project lifecycle and scope

This module translates rank **9** in `top100.txt`:
`crates/ide-host/src/project.rs` at
`37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The exact 143,150-byte, 3,044-line Rust snapshot is
[`reference/ide_host_project.rs`](../reference/ide_host_project.rs).

All **125 source functions** (103 production functions and 22 test/helper
functions), **13 non-module declarations**, and **269 comments** are indexed in
[`translation.json`](translation.json). [`source_comments.v`](source_comments.v)
preserves the complete ordered source comment ledger. Comments explaining native
ownership and adapter choices also sit beside the implementation. The inventory
checks source identity and actual V definitions; runtime tests and code review
are separate evidence of behavior.

## Implementation

| File | Responsibility |
| --- | --- |
| `lifecycle_d_ownership.v` | Project and LightEdit opening, per-window opening gates, warm-project reuse, replacement ordering, carried untitled buffers, startup and service paths |
| `state_d_ownership.v` | Owned `Project` handles, weak hooks, serialized snapshots, trust and close state, search scopes and navigation roots |
| `roots_d_ownership.v` | Member exclusions, content/index/server roots, dependency selection, Maven imports, Eclipse project traversal, Gradle source ownership, project keys |
| `repositories_d_ownership.v` | Repository selection, directory mappings, read-only external logs, local-history wrappers and document/text-encoding decisions |
| `server_hooks_d_ownership.v` | Complete native LSP configuration/prepare/selection hook logic and lossless SDK/LSP configuration conversion |
| `watchers_d_ownership.v` | Project/content/LightEdit/scratch/LSP/Git watch callbacks, root and repository rescans, warning latch, database reconciliation |
| `observers_d_ownership.v` | LSP/syntax/history/notebook/deployment observers, secret-storage notifications, live agent policies |
| `services_d_ownership.v` | Explicit imported engines and optional adapters; required missing services report unavailable errors |

There is no browser, webview or frontend UI in this module. The event sink emits
native typed events for the application's V `ui2` layer.

## Ownership and lifecycle

The module requires **`v -ownership`**. A guard rejects compilation without it.
`Project` and `Host` retain real `sync.arc.Arc` owners; callbacks use real
`sync.arc.Weak` handles. Each mutable registry lives in a capacity-one channel.
Operations return the state to its channel before returning owned snapshots or
calling external engines, so callbacks can re-enter without holding that gate.

Opening a project borrows its window and path, canonicalizes the path, and takes
that window's opening gate. A malformed workspace manifest is rejected before
the current project is replaced. Reopening the same normal project retains its
index, language servers and unsaved documents, while republishing an active
indexing status. Untitled buffers belong to the window and survive transitions
between normal projects and LightEdit. Project environments are applied before
the project starts dependent services; restricted projects skip execution setup.

Closing begins synchronously by setting the shared close flag and disabling
plugin file events. Worker calls retain owned project handles. Native engine
requests also carry a unique project-incarnation identifier, so adapters can
distinguish a reopened project from the old project at the same path and window.
The final owner releases watch handles and project services. The service engine
receives the same incarnation on its release operation.

The LSP manager owns an explicit `HookContext` instead of an owning closure
environment. Its methods borrow a `ProjectHooks` context and upgrade the weak
project only for the call. This avoids the pinned V compiler's unreleased owning
closure-capture environments. Native watcher and database adapters similarly
accept owned weak context values; they must release those values when their
handles stop. Imported service callbacks should be plain functions or use their
own explicit owned context; hidden owning closure captures are not claimed to be
leak-free.

The pinned compiler also omits some destructor calls for owned optional results
and cloned local handles. Native callbacks, opening gates, project lookup
snapshots and partially constructed projects therefore use explicit scoped
`drop` calls. Runtime ownership regressions verify their real Arc counts, weak
expiry, final watcher release and cleanup after failed initialization. Worker
parameters retain the compiler's generated ownership cleanup.

Consumers of the public `Host.project` and `ProjectHooks.upgrade` methods follow
that same rule. Both methods return an owned handle, including when the result
comes from an optional lookup:

```v
mut project := host.project(&window) or { return }
defer { project.drop() }
// Borrow project for synchronous work in this scope.
```

Use the same `mut` plus `defer` pattern after `hooks.upgrade()`. If the handle must
leave the scope, return `project.clone()` or hand a clone to the owned worker;
the defer releases the local handle independently. Do not manually decrement
the Arc counter or destroy the referenced project's payload.

Owned optional collections retain absence separately from a present empty value.
Several local records use zero-or-one owned arrays at boundaries where the
pinned compiler otherwise creates borrowed owning-option temporaries. Ordinary
immutable snapshots are cloned when retained, and owning strings/options/maps
are copied explicitly across the SDK/LSP bridge.

## Native integration with translated modules

Each project owns a real [`lspmanager.LspManager`](../lspmanager). Document open,
change, save and close notifications, content roots, import roots, execution
permission, watched files, reconfiguration and hook registration call that
translated module. Large documents skip LSP and syntax registration. Notebook
sync retains code cells only and identifies the source language as Python; the
notebook-specific LSP sibling engine remains an imported adapter.

The configuration bridge preserves every SDK/LSP configuration field, including
optional strings, full settings and initialization JSON, nested TypeScript
project paths, Java limits and pinned/display values. `Settings.sdk` retains the
full owned [`sdkapply.Settings`](../sdkapply) snapshot in addition to the typed
project fields read locally. A settings-store adapter supplies both views from
the same effective settings layer.

The source's configuration hook has native control flow for these phases:

1. Choose the deepest workspace member containing the server root and load that
   member's own effective settings and build-cache key.
2. Apply launch overrides, SDK server configuration, schemas/style and global
   plugins before workspace `tsconfig` plugins.
3. Configure a container Python target, or append local dependency/interpreter
   paths when the target is local. Container targets never inherit local roots.
4. Perform JDTLS wrapper/profile/offline setup, formatter warning deduplication,
   source/project structure, bundles, minimum Java, installed JDKs, Lombok,
   selected server/module JDKs, language level/compiler, Gradle and Maven setup.
5. Apply protocol overrides before Intelephense storage; apply Maven/Gradle import
   selection before choosing JDTLS's private workspace directory.

Available SDK operations call the real `sdkapply` implementation by default.
Imported schema, style, managed Java, formatter, bundle, Lombok, profile and
workspace helpers have individual typed adapters. The selected-file decision to
retain a JDTLS SDK-selection error in `launch_error` and continue with no selected
server JDK remains native. Java preparation receives the live cancellation token.

Maven root and import logic calls the real [`maven`](../maven) model and unlinking
functions. External reactor roots honor the profiles in `maven-profiles.json`,
merge them after configured profiles, preserve explicit disabling, and keep only
the outermost external directories. The native Eclipse traversal excludes
generated/build-managed metadata and stops below an independent `.project`.

## Scope decisions preserved

Workspace containers omit their own root from indexed content and retain members
in manifest order. A member's exclusions apply within that member; nested members
are anchored back to the parent project, while external members retain their
own exclusion root. A nested attached project can share the parent index walk
while receiving a separate language-server root. Navigation and Python paths
honor each member's configured dependencies instead of exposing every attached
project automatically.

Gradle-reported source roots take precedence over static detection. External
roots retain their absolute Gradle owner; ancestors and filesystem/drive roots
retain the plain `Gradle` owner. Symlinked Gradle project directories are
canonicalized before that choice.

External Git logs remain read-only and are reachable only through log operations.
Repository-scoped mutations never silently fall back to another repository. VCS
operations that rewrite files synchronize clean buffers even when the operation
fails, and recorded operations retain both the before and after history labels.

The project watcher preserves the source's ordering for ignore-rule changes,
index updates, language tools, document synchronization, plugin events, framework
redetection, local history, deployment, root changes and repository changes.
Ignored files still update documents/history when appropriate. Watch-limit
warnings are latched once, including limits reported after startup. A content
root watcher has its narrower source behavior; an LSP-only watch notifies only
language servers.

The navigation cache retains the source's initially absent state. The selected
Rust file initializes `CACHE` to `None` and never creates its map, so normal
lookups remain uncached. The translated TTL/capacity/update branches are retained
behind the same absent-state condition; the translation does not silently alter
settings refresh timing by enabling that cache.

## Imported dependencies and limits

`Services` explicitly identifies unported settings/workspace parsing, persistent
trust, root detection, native OS watches, VCS discovery/write tracking, document
storage, word search, history/index/syntax engines, database/notebook services, agent service
construction, deployment and secure secret storage. The default workspace
parser and required engine operations fail with an unavailable error. Optional
discovery adapters provide no results until installed, and best-effort failures
are surfaced as native dependency warnings.

The word-search adapter receives the borrowed project, containing content root,
query with its language filter and limit, native exclusion patterns and the live
LSP cancellation token. It can read unsaved text through the project document
adapter; unavailable search never reports fabricated matches.

The default small Gradle adapter honors explicit linked directories and build
files at the opened root. Full static and synchronized Gradle model discovery
belongs to the imported Gradle engine. Auto-detected root kinds and complete
settings-layer parsing also require their adapters. These limits do not replace
the selected file's root filtering, ordering, exclusion or routing algorithms.

Text-encoding and byte-loading engines are imported. Native methods preserve the
source choice between an open document, a regular working file and repository
blob bytes, and the native-to-ASCII conversion flag. The fallible V encoding
boundary reports an unavailable dependency instead of inventing decoded text.
The document registry is updated through `put_document` by an installed document
adapter; filesystem and workspace-edit engines remain responsible for canonical
document identities and actual edit application.

## Validation

The committed runtime suite has **38 tests**: 21 translated source scenarios and
17 additional ownership, lifecycle, watch, observer and SDK integration cases.
Source tests concerning imported Git watch delivery, index-write identities and
workspace-edit storage use explicit adapters; they do not certify an unported OS
watcher or document engine. Real Git repositories and linked worktrees are used
where they help verify metadata-path behavior.

The suite covers warm reuse, untitled-buffer preservation, manifest rejection
before replacement, restricted startup, final project ownership and weak expiry,
first-edit history recording, ignored-file watcher routing, one-shot warnings,
read-only external logs, failed-operation disk synchronization, complete SDK/LSP
configuration roundtrips, native SDK overrides, member-specific hook ordering,
formatter warning deduplication, cancellation, profiles and large documents.
Candidate-search and exclusion hooks run through the owned LSP context; the
regression verifies containing-root selection, safe skip-directory patterns,
query preservation, live cancellation and expired weak contexts.

Run the module with the repository's pinned V compiler and GCC:

```sh
python3 projecthost/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules projecthost
```

Whole-module native builds, runtime tests and the positive ownership fixture use
`-ownership -no-skip-unused`. The moved-host-path fixture must fail with the
specific moved-value diagnostic; the guard fixture must reject a build without
ownership checking. See the repository's [`RUST_VALIDATION.md`](../RUST_VALIDATION.md)
for the recorded build and runtime results.
