# Native Rust plugin SDK registration and exports

This is the native V port of `sdk/rust/openidea-plugin/src/lib.rs`, rank 39 in
`top100.txt`, from `l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The exact snapshot is `reference/openidea_plugin_lib.rs`: 83,459 bytes, 1,836 LF,
Git blob `609f138c1f0c0567b5c7fe55d64c35e625109717`.

The source inventory contains **108 named functions: 106 bodies and two required
trait methods**, seven non-module declarations and 77 comments. The source has
no embedded tests. `translation.json` maps every selected function and declaration
to production V; `source_comments.v` retains every original comment. This includes
the source's registration/export macros and fourteen inline language-feature and
injection dispatchers. Macro bodies are implemented, not classified as missing
dependencies.

## Native execution and ownership

`register_plugin[T](factory, exports)` creates a move-only `Component[T]`. The
factory corresponds to Rust's `Default::default`; it must be an ordinary function,
with all mutable state owned by the returned plugin. Registration verifies the
required `Plugin` contract. Selecting `mcp` also requires `McpProvider.call`.

The component owns a private zero-or-one array containing T. It creates T only
when first called, so all exports observe the same retained mutable instance.
Every call borrows the component exclusively; a busy guard rejects reentrant
dispatch. Native callers retain this exclusive ownership when moving work between
threads. Independent components have independent instances. The concrete type
parameter makes the source's "one plugin type per component" downcast invariant
static, replacing the source's thread-local `RefCell<Option<Box<dyn Any>>>` with an
explicit native owner.

`activate` preserves all four context fields and keeps the instance even when
activation returns an error. `deactivate` creates the default instance if none
exists, calls its hook, and then drops the owner. A subsequent call constructs a
new instance. Dropping an initialized component releases its plugin once without
implicitly calling `deactivate`, matching the source's separate hook and destructor
semantics. Runtime tests observe construction, hook and destructor order.

Embed `DefaultPlugin` to inherit the three selected default hooks: successful
activation, no-op deactivation and no-op event handling. **`run_command` remains
required**. Optional providers have typed concrete plugin methods; absent provider
behavior is never replaced by a successful empty response in this port.

The public native export methods combine the source's Guest macro dispatcher and
its `__rt` adapter. Optional calls check the registered export set. Native plugin
methods receive borrowed input snapshots and return owned results; conversion
helpers produce independent owned output snapshots. The callback passed to
`with_plugin` borrows the retained T for the call and returns an owned result.

Invocation-bearing exports take a borrowed `sdkhost.Client` and
`sdkhost.InvocationRef`, construct the existing lifetime-bound `sdkhost.Invocation`,
and borrow it only for the plugin callback. They neither clone the invocation
resource nor release the host-owned token. Existing `sdkhost` conversions handle
events, diagnostics, ranges and commit drafts.

## Export contract

All 25 optional source export labels are represented by `Export`.

| Export label | Native component method(s) | Plugin method(s) |
| --- | --- | --- |
| Core lifecycle/commands/events | `activate`, `deactivate`, `run_command`, `handle_events` | Same names |
| `providers` | `completion`, `inline_completion`, `code_actions`, `resolve_code_action`, `definition`, `line_markers` | Same names |
| `completion_list` | `completion_list` | `completion_list` |
| `hover_actions` | `hover_actions` | `hover_actions` |
| `file_actions` | `file_actions`, `resolve_file_action` | Same names |
| `indexing` | `index_document` | `index` |
| `semantic_tokens` | `semantic_tokens` | `semantic_tokens` |
| `diagnostics` | `diagnostics` | `diagnostics` |
| `hover` | `hover` | `hover` |
| `inlay_hints` | `inlay_hints` | `inlay_hints` |
| `views` | `render_view`, `view_event` | `render`, `handle` |
| `mcp` | `mcp_call` | Required `McpProvider.call` |
| `run_anything` | `run_anything_suggest`, `run_anything_run` | `suggest`, `run` |
| `run_configuration_completion` | `run_configuration_complete` | `complete` |
| `run_target_validation` | `validate_run_target` | `validate` |
| `run_configurations` | `configurations` | `run_configurations` |
| `launch_configurations` | `launch_configurations` | `launch_configurations` |
| `execution_configurations` | `execution_configurations` | `execution_configurations` |
| `test_results` | `test_results`, `select_tests` | `parse`, `select_tests` |
| `search` | `search` | `search` |
| `endpoints` | `endpoints` | `endpoints` |
| `details` | `service_detail` | `detail` |
| `commit_checks` | `commit_check` | `check` |
| `syntax` | `highlights`, `outline`, `folding` | `highlights`, `outline`, `syntax_folding` |
| `language_features` | `format`, `signature_help`, `document_highlights`, `document_links`, `code_lenses`, `selection_ranges`, `language_folding`, `colors`, `color_presentations`, `document_symbols`, `implementation`, `type_definition`, `gutter_actions` | Through `LanguageFeatureApi[T]` |
| `injections` | `injections` | Through `LanguageFeatureApi[T]` |

Rust permits the three configuration traits and the two folding traits to reuse
method names. The V contract gives those colliding methods distinct names while
preserving their inputs, outputs and dispatch destinations.

## Field-complete protocol values

`types_d_ownership.v` contains 102 owned record contracts and ten tagged unions.
`imported_contracts.json` records their fields and variants and the exact Git blobs
of the inspected SDK siblings and WIT schemas. The mapping generator independently
checks the native record fields and variants against that manifest. These sibling
contracts are not counted as additional completed `top100.txt` files.

SDK and WIT records with identical shapes share a native type. SDK `(path, edits)`
and environment `(name, value)` tuples use field-complete named records. Choice
fields and signature offset labels similarly retain both tuple payloads. All
strings, nested arrays and optional payloads remain owned; there are no lossy
string or generic-JSON replacements for structured provider values.

Conversions preserve:

- Completion detail, kind, insert/snippet flags, optional replacement, sort/filter
  text, documentation, additional edits and the completion-list incomplete flag.
- Zero-based UTF-16 positions, document versions and complete range endpoints.
- Both directions of code actions and create/rename/delete file operations,
  including overwrite, open, deferred data and edit ordering.
- Index definitions, references, aliases and markers; exact semantic kind and
  modifier names; diagnostic details and inlay padding.
- Every view body, form value and event variant, including unknown extension
  kind/data, nested table rows, toolbar state and present-empty status strings.
- Nested run/launch/execution configuration flattening, both debugger variants,
  environments and Pipes/Pty output modes.
- All seven test-result variants, optional locations and durations, search
  command/location targets, endpoint method/handler options, all detail panes
  and optional commit-problem locations.
- UTF-8 syntax byte offsets, saturated to `u32::MAX`, outline parent indices and
  the `region`/`comment`/`imports` folding vocabulary.

`sdkhost.MaybeString`, `sdkhost.MaybeStrings` and `MaybeViewport` preserve absent
versus present-empty values while borrowing the enclosing owner at callbacks.
Plugin errors map all six SDK variants to `sdkhost.WireError`; stale and cancelled
carry no payload. V callbacks returning an unrelated native error are reported as
the SDK's failed variant. Target validation deliberately retains its separate
plain-string rejection protocol.

## Explicit imported engines

**Native component registration and execution are implemented. Actual
`wit-bindgen` WebAssembly Component Model binary emission remains external.**
`emit_wasm_component()` returns an explicit unavailable-engine error; this module
does not claim to generate or execute a Wasm binary.

The fourteen `language_features::wasm` conversion functions live in an unselected
sibling. Their selected `lib.rs` macro wrappers are implemented through
`LanguageFeatureApi[T]`. Each callback receives the same retained mutable T and
the exact typed, wire-shaped arguments and return values. Install an adapter with
`set_language_feature_api`; mutable callback state belongs in T. An omitted
formatting adapter returns a typed failure naming the import. Omitted infallible
adapters panic naming the missing import, because their released protocol has no
error result. Tests install explicit fixture adapters for every wrapper and check
that all fourteen calls update the same retained plugin.

Host facilities are supplied by the existing `sdkhost.HostApi` boundary. Its
unconfigured functions retain that module's explicit missing-import failures.
This port does not supply IDE rendering, plugin-specific provider algorithms,
sandbox policy, scheduling or binary generation. `BodyHtml` remains an owned
protocol payload; no browser or HTML renderer is introduced.

## Verification

The unmodified V compiler is pinned to
`675daad7e308485b49b6dee6b499df8dc628dcc0`. Ownership is required by the module
guard; no compiler patches, ownership-disable flags, allocator-error suppression
or alternate runtime implementations are used.

From the repository root, with the compiler available at the session path:

```sh
export TMPDIR=/workspace/scratch/de6b29f1d831/tmp
export VMODULES=/workspace/scratch/de6b29f1d831/vmodules
V=/workspace/scratch/de6b29f1d831/v-compiler/v

python3 scripts/generate_pluginsdk_mapping.py --check

flock /workspace/scratch/de6b29f1d831/v-build.lock "$V" \
  -nocache -ownership -no-skip-unused -cc gcc -no-parallel \
  -path '@vlib|/workspace/scratch/de6b29f1d831/openidea.v|@vmodules' \
  -o "$TMPDIR/check_pluginsdk" cmd/check_pluginsdk
"$TMPDIR/check_pluginsdk"

flock /workspace/scratch/de6b29f1d831/v-build.lock "$V" \
  -nocache -ownership -no-skip-unused -cc gcc -no-parallel \
  -path '@vlib|/workspace/scratch/de6b29f1d831/openidea.v|@vmodules' \
  -o "$TMPDIR/pluginsdk_tests" pluginsdk/pluginsdk_test.v
"$TMPDIR/pluginsdk_tests"

flock /workspace/scratch/de6b29f1d831/v-build.lock "$V" \
  -nocache -ownership -no-skip-unused -cc gcc -no-parallel \
  -path '@vlib|/workspace/scratch/de6b29f1d831/openidea.v|@vmodules' \
  -gc none -cflags '-fsanitize=address -fno-omit-frame-pointer -g' \
  -ldflags '-fsanitize=address' \
  -o "$TMPDIR/pluginsdk_tests_asan" pluginsdk/pluginsdk_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 "$TMPDIR/pluginsdk_tests_asan"
```

The eight integration tests instantiate every native export group and every
selected inline language wrapper. They cover input forwarding and protocol
fields, all tagged variants, empty/absent options, activation errors, persistent
state, borrowed invocations, generic `with_plugin`, required interfaces,
destructor order, independent conversion ownership and explicit imported failures.
The smoke program checks lazy construction, state retention, teardown/recreation
and saturating offsets.

Ownership fixtures:

| Fixture | Expected result |
| --- | --- |
| `tests/ownership_rust/pluginsdk_positive.vv` | Compiles and runs with `-ownership`; explicit context clone and file-action round trip retain their original owners. |
| `tests/ownership_rust/pluginsdk_moved_context.vv` | Rejected with `use of moved value` for `context.plugin_id`. |
| `tests/ownership_rust/pluginsdk_without_ownership.vv` | Rejected with exactly the module guard, `pluginsdk requires v -ownership`. |

The negative fixtures must fail for those specified diagnostics; parser, import,
code-generation or unrelated errors do not count as successful ownership checks.
Allocator double-free diagnostics fail validation even if the process exits zero.
