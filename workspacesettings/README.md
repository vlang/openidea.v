# Workspace settings

Native V translation of rank 35, `crates/ide-workspace/src/settings.rs`, from
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`. The unchanged source
snapshot is `reference/ide_workspace_settings.rs` (85,061 bytes, 1,789 newlines).
The source map accounts for all 37 production functions and all 31 embedded
tests, 17 non-module declarations and 108 exact source comments.

## Settings and persistence

`load` creates a store with defaults, the global `settings.toml`, and an optional
project `.openidea/settings.toml`. `coresettings` supplies the existing typed
defaults, full schema and serde-compatible JSON codecs. A malformed or
wrong-typed layer is ignored in full. The original project restrictions,
additive blocked-command policy, Python interpreter restrictions, navigation
bar migration and replacement of each named MCP server remain native V.

`SettingsStore` explicitly shares its state through `sync.arc`. Its capacity-one
ownership channel protects the cached typed settings. `effective` returns a
deep owned snapshot; `read_effective` invokes a borrowing callback while the
cell is held. Callbacks must not recursively lock the same store. `clone`
retains the shared store, while `for_project` creates the independent project
view specified by the source. `file` returns an owned filename instead of a
borrow that could escape the store owner.

Writes validate the entire prospective layer stack before publication. A
same-directory temporary file is created exclusively, synced and published with
`rename` on Unix or `MoveFileExW` on Windows. The imported VFS contract retains
existing permissions, writes through symlinks and retries transient Windows
rename failures. Its narrowly defined permission-denied fallback writes an
existing target in place when the directory cannot create a temporary file. Locale initialization checks symlink metadata,
calls language detection only for a missing file, and publishes with a
no-clobber hard link. Concurrent winners are accepted only for the existing-file
condition. Locale matching retains Rust's Unicode whitespace trim and ASCII
case conversion.

Global batches can validate without writing. Bundle export preserves global
TOML verbatim and frontend storage strings; import checks the format, version,
required types, duplicate known fields and complete settings validity before
replacing the global layer. Materialized keys and strings require valid Unicode
surrogate pairs. Unknown bundle values retain Serde's ignored-string behavior,
including uninterpreted surrogate escapes, while still checking JSON syntax.

## TOML representation

The pinned V distribution's native `toml` parser replaces the Rust `toml` syntax
decoder. `document_d_ownership.v` implements the selected conversion and
editing algorithms. Its scanner records byte spans of already validated TOML;
scalar updates replace only value bytes, preserving surrounding spaces and
comments. Inline-table child edits preserve untouched entries and decoration.
Quoted keys, dotted assignments, multiline strings/arrays and table boundaries
are retained. New map entries use their own tables when appropriate; newly
required parents stay implicit. Deleting/replacing a table affects its own
tokens and leaves sibling content intact.

The code does not regenerate the whole settings file from a JSON object.
Date/time tokens retain `toml_datetime`'s private serde object shape instead of
becoming strings, so a datetime cannot silently satisfy a string setting. TOML
non-finite numbers become JSON null as `serde_json::to_value` specifies. JSON
objects omit null fields during TOML conversion; null inside an array is an
explicit invalid-input error.

The regression suite exercises exact output for the source's comment, map,
language-server and optional-setting cases, plus inline/dotted/multiline
preservation. Grammar acceptance depends on the pinned V TOML parser; the
translation does not claim exhaustive differential testing of both parsers.

## JetBrains imports

Folders must have a real `options/` directory. The selected source's directory
order, sorted names, mapped-file allowlist, XDG plugin location, 500-entry plugin
scan bound, plugin-id/name fallback and comment removal are translated directly.
Symlink directories/files are excluded where the source uses `symlink_metadata`
or `DirEntry::file_type`. Reads are limited to 4 MiB and checked as UTF-8,
including a multibyte character cut by the limit.

ZIP/JAR storage and deflate decoding use the same pinned miniz resource adapter
already used by `javasdk`; the shared header is included directly. The V archive
owner closes the handle on every path. Effective ZIP names, Unicode-path extra
fields, duplicate selection and CP437 conversion retain the existing reviewed
V implementation. A streaming bounded reader avoids allocating an entire large
ZIP entry. Policy, plugin discovery and entry selection remain V code.

## Imported workspace contract

The only application adapter is `Services.workspace`, corresponding to the
unselected sibling `crate::workspace::Workspace::{load,is_container}`. It
returns `WorkspaceLookup` with an optional resolved `WorkspaceContainer`:

* `name` is the container's project name.
* `projects` contains the container's already converted IPC content-root paths.
* No container is represented by an empty optional value.
* Discovery errors are ignored exactly as the source's `if let Ok(...)` branch.

Use `load_with_services` when container workspaces are available. The default
adapter returns an explicit missing-dependency error; it does not invent a
workspace. Ordinary settings layering still works because source computation
treats workspace discovery errors as absence of the optional override.

## Validation

Use the repository's unmodified pinned V compiler with ownership enabled:

```sh
python3 workspacesettings/fixtures/generate.py
python3 scripts/generate_workspacesettings_mapping.py --check
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules workspacesettings
```

`runtime_test.v` includes all 31 source tests and additional regressions for
inline/dotted/multiline edits, whole-layer rejection after project filtering,
MCP replacement, Unicode locales, datetime, duplicate-bundle and Unicode-wire behavior,
no-clobber symlink initialization and shared borrowing. ZIP/JAR fixtures are
deterministic and generated with Python's standard library. Production code
does not run Python, Rust, shell commands or an external TOML editor.

The positive ownership fixture exercises shared settings, independent JSON
cloning and cloned export storage. Negative fixtures require the explicit
missing-ownership diagnostic and rejection of reuse of storage consumed by
`export_bundle`. Linux native runs validate the tested filesystem behavior;
Windows/macOS native execution requires those hosts.
