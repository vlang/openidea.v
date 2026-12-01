# Native core settings

`coresettings` translates rank 14, `crates/ide-core/src/settings.rs`, at
OpenIDEA commit `37e2e250e935cbf0f8db9d00535bae027d5045f3`. Its exact
120,074-byte, 2,792-line source snapshot is
`reference/ide_core_settings.rs`.

The port covers all **86 named functions** (47 production functions and 39
embedded tests), **79 selected data types**, **five constants**, and **476 source
comments**. `translation.json` maps each selected function and declaration to
real native V definitions; `source_comments.v` retains the complete comment
ledger. These inventories establish coverage and provenance; native tests
establish the exercised behavior.

## Data and behavior

The native model preserves every selected field and source default. It includes
agent preferences, MCP servers, skills and memory policies; appearance and
editor settings; keymaps; language/toolchain and formatter configuration;
Maven/Gradle settings; project structure, libraries, facets and artifacts; and
the top-level settings record. Public fields have native scalar, enum, struct,
array or map types. Arbitrary JSON is limited to the source's explicit
`serde_json::Value` fields and plugin settings.

The JSON codecs preserve camelCase names, enum wire names (including retry
windows `15m`, `1h`, `4h`, and `24h`), omitted versus null optional properties,
empty arrays/maps, and required fields on records without `serde(default)`.
Nested partial records use their own source type defaults, as Serde does; this
is not an application settings-layer merge. Ordinary malformed scalars, enums
or collections fail. The exact `or_default` fields instead recover to that
field type's default, including resetting an entire invalid collection.
`agent_defaults` filters each agent table to string-valued options; imported
encoding mappings filter to string labels. Removed One themes map to their
Islands replacements.

The JSON reader preserves integer versus floating-point tokens and full-width
unsigned values in plugin data. Direct typed readers reject duplicate struct
fields while retaining last-value-wins map semantics; fields read through the
source's tolerant JSON-value helpers retain that helper's semantics. Unknown
fields are ignored without coercing their numeric contents. Encoding sorts
map keys, matching Rust's ordered settings maps.

Source-local methods retain Maven profile ordering, deduplication and negative
profile exclusions; Maven thread-count validation; run-target interpreter
selection; custom language-server detection; formatter selection; configured
tool lookup; full-path module lookup; and project/file exclusion composition.
Trimming follows Rust's Unicode whitespace set. Module matching compares
lexical full paths, with no filesystem access, symlink resolution or basename
matching.

## Supporting data boundary

The selected settings model embeds types from five sibling settings modules.
The port includes their bounded, reachable **68-type data/default/codec
closure**, bringing the complete model to **147 typed records/enums and 841
fields**. `dependencies.json` lists the precise pinned source paths, snapshots,
hashes and supporting type names. Those DTOs are supplied to make the selected
file's defaults and round trips complete. Their unrelated runtime methods and
embedded tests are not claimed as translated ranked files.

The imported ignored-name constant is retained exactly. The separately defined
ignored-name matcher remains an explicit typed `IgnoredNamesFactory` service.
`Settings.ignored_names(factory)` delegates the configured patterns to that
service; `MissingIgnoredNamesFactory` returns an unavailable error. Settings
loading, TOML layers, application persistence and merging belong to
`ide-workspace`, outside this selected source file.

## Ownership and APIs

The module requires `v -ownership`. Native getters borrow their settings
record. `tool_path`, `run_target`, `thread_count`, `module_settings` and
`formatter` return independently owned snapshots instead of Rust borrowed
views, so later settings edits cannot invalidate a returned value. Every
record has a native field-by-field `clone()`; no JSON round trip is used to
clone data.

Rust `Option<T>` uses a concrete `Optional…` record containing a zero-or-one
owned `values` array, consistent with the repository's owned optional data
convention. `some_array_string([]string{})` is present and empty;
`OptionalArrayString{}` is absent. Constructors such as `some_string`,
`some_bool` and `some_array_c_make_profile` establish the populated form, and
`is_some()` checks presence. This also avoids the pinned compiler's cleanup
limitations for borrowed optional aggregates.

```v
import coresettings

settings := coresettings.settings_from_json(
    '{"languages":{"java":{"maven":{"threads":"2.5C"}}}}'
) or { panic(err) }
threads := settings.languages.java.maven.thread_count() or { 'automatic' }
assert threads == '2.5C'

mut copy := settings.clone()
copy.languages.java.maven.threads = '4'
assert settings.languages.java.maven.threads == '2.5C'
```

Native field identifiers that are V keywords use explicit safe names, for
example `FacetConfig.module_name`, `EncodingSettings.global_encoding`,
`InspectionSettings.default_profile` and `LanguagesSettings.go_settings`.
Their JSON keys remain the original source names.

## Reproduction and validation

Use unmodified V commit `f8d1a90af9e56cb7b3bac851071e6b8845ef38ed`:

```sh
python3 coresettings/generate_types.py
v fmt -w coresettings cmd/check_coresettings
python3 coresettings/generate_types.py --check
python3 coresettings/generate_mapping.py --check
v -ownership -no-skip-unused -cc gcc -check cmd/check_coresettings
v fmt -verify coresettings cmd/check_coresettings
v -ownership -no-skip-unused -cc gcc -o bin/check_coresettings cmd/check_coresettings
bin/check_coresettings
v -ownership -no-skip-unused -cc gcc -o bin/coresettings_tests coresettings/runtime_test.v
bin/coresettings_tests
```

`generate_types.py` rejects unhandled Serde metadata instead of silently
ignoring it. Its freshness mode compares generated V tokens and comments,
allowing only canonical formatting differences, and compares JSON inventories
exactly. All 43 native tests pass with the pinned compiler. The suite includes all 39 selected-source tests plus strict
malformed-input, optional/empty/null, clone independence, Unicode whitespace,
lookup/exclusion, duplicate-key and JSON scalar regressions. Ownership fixtures
under `tests/ownership_rust/coresettings_*` exercise native clones and repeated
borrows, reject reuse of directly constructed and decoded settings after
transfer, and reject builds without ownership mode.
