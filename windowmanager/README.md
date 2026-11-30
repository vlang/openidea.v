# Native window and launch manager

This module translates rank **7**, `src-tauri/src/windows.rs`, from the exact
`top100.txt` baseline `37e2e250e935cbf0f8db9d00535bae027d5045f3`. The reference
contains **3,761 lines, 203 functions, 55 non-module declarations, and 341
comments**. The later shallow source checkout has a different windows.rs;
`reference/tauri_windows.rs` deliberately retains the ranked version.

`translation.json` maps **191 functions and 51 declarations** to independently
scanned V definitions. **Twelve functions and four declarations** are explicitly
excluded because they exclusively configure or test WebView2/WKWebView. These
are exclusions under the native `ui2` requirement, not implemented no-ops.
All 341 original comments remain in `source_comments.v`, including comments
associated with those exclusions. The inventory is a coverage check, not a
claim of semantic equivalence.

## Implemented behavior

The module implements independent pending/opening launches, persistent editor
launches, caret positions, diff/file arrival ordering, focus history, quit and
restart state, close barriers, one interactive prompt per close cohort, aborted
batches and coalesced hiding. Close-change subscriptions notify all current
waiters. State is owned by a real `sync.arc.Arc` and serialized through an owned
capacity-one channel; cloned handles share the same state.

Path planning routes folders to an existing project, a free window or a new
window. Files join the deepest matching local project, the preferred local
window, an existing LightEdit window, or their own new LightEdit window. Explicit
CLI project requests keep external files with the selected project. WSL share
spellings, verbatim UNC, saved SSH/WSL/dev-container locations, remote-folder
identity, UTF-8 validation and URI encoding retain the source distinctions.

The native CLI adapter preserves `--file`, zero-based caret conversion,
`--line`/`--column` unknown values, end-of-options, the leading `diff` subcommand,
canonical file validation and startup/second-instance FIFO processing. Serialized
file URLs retain Unix local-host rules and Windows UNC/drive paths, with exactly
one percent decoding; this conversion follows the baseline’s `url` 2.5.9. Workers
own their application handle and complete requested window creation before
routing the next CLI request.

Auxiliary windows retain per-kind labels, multiplicity, minimum sizes, project
ownership, menu routing, settings reuse and diff identity. Diff identity uses
Rust-compatible zero-key SipHash-1-3 over the relevant variant fields and ignores
reveal position. Geometry includes monitor scaling, clamped placement, Cocoa
coordinate conversion, maximized/restored sizes and atomic persistence.
Built-in startup colors were checked against the five themes at the ranked
source revision; there is no CSS runtime or web renderer.

## Native ui2 integration boundary

The actual dependency inspected for this port is
`vlang/ui2@066b1e95295d9d72004bf7bdf9b95d35afe9b390`. It exposes a main-window
`run_window`/`run_window_with_options` API, title and chrome operations, and
minimize/maximize helpers. It does **not** expose Tauri's labeled multi-window
registry. `Services` therefore defines the missing native application-host
boundary: window creation/snapshots, native operations, events/dialogs, project
and remote registries, settings and window groups. Defaults explicitly report
unavailable side effects; absence of a project/group/monitor is represented as
absence. This module does not claim that a complete multi-window ui2 host has
already been supplied. The repository's optional native ui2 demo is separate.

`Services.context` is an **owned `NativeContext` interface**. Plain callback
functions receive it by borrow. Put callback backing state and its Arc owners
in this context, not in implicit owning closure captures. The pinned compiler
keeps an Arc captured by a plain function-valued field after the field is
replaced; an explicit owned interface gives the backing state a real destructor.
The runtime regression verifies the final strong count, rather than manually
compensating for leaked captured owners.

The host must serialize UI operations onto ui2's UI thread. On macOS, native
snapshots used by Cocoa fitting describe logical points in bottom-left space;
on other platforms, outer/inner geometry and monitor work area are physical
pixels with explicit scale factors. `fit_bounds` requests carry the source's
2-second synchronous scheduling deadline. Geometry tracking calls
`record_auxiliary_geometry` on resize and `flush_auxiliary_geometry` on close.

The external HTTP(S) link hook opens documentation in a system browser when a
native opener is supplied; it always denies creation of an embedded browser
window. No HTML, JavaScript, Tauri webview or WebKit method patch is included.

## Ownership and validation

Build with the pinned V compiler and **`-ownership -no-skip-unused`**. Without
`-ownership`, the module guard intentionally rejects compilation.
`-no-skip-unused` is needed because the pinned compiler can otherwise prune
private custom Drop methods reached through generic Arc destruction and emit
calls to missing C functions. This flag includes all production methods; it
does not disable ownership checks.

Borrowed clone accessors read owning optional fields. They preserve the source
record while avoiding the pinned compiler's duplicate cleanup when an owning
optional field is destructured directly from an owning record. Owned channel
state is returned explicitly before a result leaves the method, so cleanup
cannot run after state has been published to another caller.

The runtime file contains **47 tests**: 42 translated source test cases (the two WebKit-only
cases are excluded), plus regressions for missing native adapters, independent
snapshots and final Arc owners, owned callback contexts, geometry reload and exactly-once file-URL decoding.
Source test helpers and test-enabled geometry functions account for the larger
`test_functions` inventory count.

```sh
python3 windowmanager/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules windowmanager
```

The ownership fixtures exercise the actual module: an owned launch moves into
`WindowsState.set_launch`, independently cloned data remains usable, and a read
of the consumed launch must be rejected. Native `ui2` rendering and the existing
optional demo retain their separately documented upstream ownership and native
library limitations.
