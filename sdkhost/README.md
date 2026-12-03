# Plugin-facing native SDK host (rank 24)

`sdkhost` translates `sdk/rust/openidea-plugin/src/host.rs` from
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`: **98,150 bytes,
2,424 lines, 352 function bodies, 25 non-module declarations and 375 comments**.
The exact source is `reference/openidea_plugin_host.rs`. `translation.json`
maps each source function to its concrete native definition; `source_comments.v`
preserves every original comment in order. Inventory coverage is structural
evidence, not a claim that a live IDE was exercised.

## Native API and host boundary

Construct an owned `Client` with `new_client(HostApi{...})`. The source's free
host functions become methods of that explicit client; the nested `fs` and
`storage` functions use `fs_` and `storage_` prefixes. Project and editor methods
remain methods of their resource types. `new_invocation` borrows both the client and the call
invocation token for the invocation lifetime. The source's static constructors become
`new_command` and `websocket_connect`.

The client retains an `Arc[HostApi]`. Its **159 separately typed callbacks**
represent the generated WIT imports that the Rust SDK calls, and one typed
`release_resource` callback implements the imported handle destructors. The
adapter owns `HostApi.context`, whose `HostContext` interface is borrowed by
every callback. Store callback owners in this explicit context and use ordinary
functions rather than hidden owning closure captures. Unconfigured fallible
imports return a named `Error.failed`; unconfigured infallible imports and
resource releases panic with the operation name. They never synthesize a
successful host response.

The callback boundary represents the selected file's actual external dependency.
Capability grants, trust, path confinement, UI scope, process limits and host
effect execution remain responsibilities of the corresponding IDE/WIT service,
as in the Rust facade. The SDK neither implements those host policies twice nor
claims to execute a Wasm component. Native UI requests and view messages remain
typed data suitable for the application's native UI adapter.

SDK data records preserve every imported field, including diagnostic related
messages, duplicate HTTP headers, optional empty request bodies, command
environments, run-target working-directory overrides, content-tab actions and
reply fields. Structurally identical SDK and ABI records share exact native
declarations. Where their representations differ, explicit conversion functions
handle header names, diagnostic tags and additive events. The smaller existing
host DTOs are not used to erase SDK fields. Imported type provenance and exact
field inventories are recorded in `imported_contracts.json`.

## Source-local behavior

`TextEditor.transform_selections` reads the selection snapshot once and tries
at most twice. Each attempt reads the latest document, uses its version, computes
the original ranges in UTF-16 coordinates and omits unchanged replacements. It
submits an empty edit list too. Only a typed `Stale` error retries; other errors
return immediately. The transform's mutable backing state is an explicit
`SelectionTransform` interface borrowed for the duration of the call. The native
document helper retains the SDK's reversed-range normalization, line clamping
and behavior for a column inside a surrogate pair.

Typed settings follow the Rust helpers precisely. Boolean parsing accepts only
`true` and `false`. String parsing removes one pair of surrounding quotes and
uses the SDK's permissive unescape routine, including surrogate handling and
unknown escape behavior. Floating-point parsing retains Rust decimal syntax,
signed zero, infinities, NaN, overflow to infinity and underflow; it rejects
whitespace and trailing text. These helpers do not add fallback settings.

Event conversion recognizes the source's direct event variants and action
sources. The native support for imported `Event::from_other` decodes document,
WebSocket, file-batch and project-close records. It retains full-width `u64`
values, rejects duplicate known fields and invalid field kinds, ignores unknown
fields, and returns unknown or malformed payloads unchanged.

`Command.arg`, `with_args` and `with_env` consume their command, copy borrowed
input and retain argument/environment order. Duplicate environment entries are
passed through for the host's original spawn validation. `with_args` and
`with_env` disambiguate V methods from the native `args` and `env` fields.

## Ownership and resource lifetime

Every production build requires `v -ownership`. Borrowed strings, arrays and
records are not retained by SDK conversions. Optional borrowed strings use
`&MaybeString`; fallible optional results use named `Maybe...` records because
the pinned compiler cannot express `!?T`. Absent and present-empty values remain
distinct. Resource arguments carry typed scalar IDs at the ABI boundary, while
the public resource objects uniquely own their release obligation.

Project, editor, task, child, IPC, WebSocket, response-stream and loopback handles
retain their client after the caller drops its original client. Their custom
destructors release their resources once and then release the host context.
WebSocket destruction first performs the SDK's explicit close, ignoring its
error, and then invokes the WIT resource release; host close operations are
idempotent, as required by the source. Explicit `drop()` calls are idempotent;
released values must not be reused. Methods that accept both a client and a
project reject a project from another client before invoking the host.

`ResponseStream.events()` consumes the response and transfers it to a native
`EventStream`. Native support for the imported SSE parser preserves incremental
UTF-8 lines, CR/LF/CRLF, the initial BOM, event/data/id/retry fields, id carryover,
timeout versus EOF, queued event order and discarded unfinished EOF events.
The stream retains and finally releases the same response owner. This support
does not register another ranked source as a completed port.

## Validation

Use the unmodified pinned compiler, V 0.5.2
`675daad7e308485b49b6dee6b499df8dc628dcc0`, with writable `TMPDIR` and `VMODULES`:

```sh
v -ownership -no-parallel -no-skip-unused -cc gcc -check cmd/check_sdkhost
v -ownership -no-parallel -no-skip-unused -cc gcc -o bin/check_sdkhost cmd/check_sdkhost
bin/check_sdkhost
v -ownership -no-parallel -no-skip-unused -cc gcc -o bin/sdkhost_runtime_tests sdkhost/runtime_test.v
bin/sdkhost_runtime_tests
python3 sdkhost/generate_mapping.py --check
v -ownership -no-parallel -no-skip-unused -cc gcc -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' \
  -o bin/sdkhost_runtime_asan sdkhost/runtime_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 bin/sdkhost_runtime_asan
```

The 23 runtime tests exercise settings and Unicode edge cases, diagnostic and event
conversions, retry/error paths, unchanged selections, missing adapters, command
and process options, content/menu/run-target fields, owned resource destruction,
final host-context release, cross-client rejection and SSE ownership transfer.
The ownership fixtures check independent command clones and borrowed document
reads, reject command reuse after a consuming builder, and reject builds without
ownership enabled. The tests use deterministic native host adapters; they do not
establish live IDE, process, database, network or component-engine integration.

The 23-test runtime suite passes both the ordinary build and the no-GC GCC
AddressSanitizer build above, with no sanitizer diagnostics. Leak detection is
disabled in that diagnostic run; it is not evidence of a leak-free allocator.
The isolated source audit passes all 352 function mappings, 25 declarations and
375 ordered comments, with 160 explicitly documented imported boundaries and no
review warnings. The mapping freshness check also passes.
