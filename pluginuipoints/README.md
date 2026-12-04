# Plugin UI contribution declarations

Native V translation of rank 40, `crates/ide-host/src/plugins/ui_points.rs`,
from `l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`. The unchanged
source is `reference/ide_host_plugins_ui_points.rs` (81,973 bytes, 1,878 lines).
The source map covers all 44 production functions, including the two nested
visitor methods; all 16 source tests and their one helper; 59 non-module
declarations; and all 171 exact source comments.

## Native declaration validation

`validate_json` dispatches the source's sixteen contribution points. The
individual `menu`, `keymap`, `status_item`, `settings`, `view`, `custom_editor`,
`editor_panel`, `overlay`, `dialog`, `file_icon`, `marker_icon`, `file_template`,
`commit_check`, `run_anything`, `server_command`, and `locales` validators are
also available. Their results own their key, label, serialized payload, tracked
file paths and asset texts.

The port retains the selected source's typed declaration decoding, defaults,
identifier and title rules, menu and view relationships, keyboard grammar, API
version gates, capability checks, UI size bounds, icon revision hashes,
template filename and variable policy, and locale catalog rules. Web entry
metadata and frame-origin policy remain validation data for the native host.
This module does not install a browser renderer; native UI integration belongs
to the repository's `ui2` path.

Callers provide the type-preserving JSON representation of an already parsed
TOML contribution value. This corresponds to the source's imported
`ide_extension::point::decode` boundary. The strict native codecs reject
unknown fields where the Rust declaration has `deny_unknown_fields`, duplicate
known fields, missing required fields, incorrect scalar types and out-of-range
unsigned values. Optional nulls are absent; required nulls are invalid. A
`SettingExample` permits unknown fields and has last-value semantics for
duplicate keys because its input is an already materialized JSON value. No
TOML parser or manifest loader is hidden in this module.

## Typed settings schemas

`parse_settings_schema` retains property input order and rejects duplicate
setting keys before any map conversion can discard them. Table columns keep
their own local order. The supported nested forms are precisely the source's
top-level arrays of strings or objects and scalar columns within those objects.
Defaults, enum choices, titles, descriptions, groups, examples, page actions,
file tracking and cross-page key uniqueness are checked natively.

`SettingSchema.accepts` takes serialized JSON, and `default_value` retains that
representation. This preserves the distinction between integer `1` and numeric
`1.0` or `1e0`, both signed and unsigned 64-bit integer boundaries, and the
source's rejection of negative zero as an integer. JSON number parsing rejects
non-finite overflow. Strings are bounded by decoded UTF-8 byte length and arrays
by element count. Object values use the source's last-duplicate-key semantics;
schema property maps separately reject duplicates. The strict lexical scanner
also checks UTF-8 and UTF-16 surrogate pairing independently of the imported
JSON string decoder. Unknown top-level schema metadata follows Serde's
ignored-value path: escape syntax is checked, while unused surrogate code units
and unused out-of-range numbers are not materialized. Every actual setting
value, including its unknown metadata, still receives full value validation.

## Manifest and imported service contracts

`Package` is the borrowed native manifest view needed by this selected file.
Its command IDs, declared-view metadata, wasm presence and capability strings
must come from the validated manifest. `admitted_api_minors` contains the exact
older minor versions for which `1.m.u64::MAX` matches the manifest's engine
requirement. It must not be replaced with an approximate minimum version.
`legacy` retains the source's unconditional legacy-package restriction.

`Package.read_text` implements the imported package-file contract with native
filesystem operations: relative component validation, canonical containment
including symlink ancestors, an 8 MiB file bound and strict UTF-8 decoding.
Selected validators retain their smaller per-resource bounds. Path separator
handling follows the native operating system.

Four genuinely imported engines remain explicit typed `Services` adapters.
Their default implementations return missing-import errors. Each adapter
borrows its inputs and returns independent owned results:

| Adapter | Required behavior |
| --- | --- |
| `web_files` | The unselected `plugins::web::web_files` entry and referenced-asset validation, including package-relative containment and its complete HTML/CSS/resource rules; return the exact tracked file list. |
| `read_icon` | The unselected `plugins::icons::read_icon` UTF-8 read, supplied size limit and SVG sanitization; return the sanitized SVG text. |
| `parse_url` | `url::Url::parse` WHATWG/IDNA behavior, with canonical scheme, host, loopback classification, username/password presence, path, query/fragment presence and ASCII serialized origin. `host` is canonical and **unbracketed for IPv6**, as required by `net:<host>` capability matching. |
| `validate_glob` | The imported `globset::Glob::new` grammar and error behavior. |

The frame validators themselves enforce the selected source's HTTPS or
loopback HTTP policy, reject credentials and non-origin URL components, require
appropriate net capabilities, normalize through the URL adapter, deduplicate
canonical origins, and enforce the API and count limits. The test-only URL,
web, icon and glob fixtures are deliberately controlled inputs for these
validators; they are not production implementations of the four engines.

The supporting `when` expression parser is native V and retains the pinned
`ide-extension/src/when.rs` grammar and byte-level whitespace behavior. Its
Unicode 17 alphanumeric table is reused from the already translated
`lsphost/unicode_d_ownership.v`; `unicode_license.txt` preserves the Rust table
attribution and license.

## Ownership and validation

The module requires the repository's unmodified pinned compiler with
`-ownership`. DTOs and recursively owned schemas implement `IClone`; consumers
can clone results without sharing mutable backing storage. Validators borrow
packages and inputs. Optional owned fields are inspected through borrowed
aggregate accessors. There are no retained raw pointers, captured callbacks,
global mutable state, Rust subprocesses or compiler modifications.

```sh
python3 scripts/generate_pluginuipoints_mapping.py --check
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules pluginuipoints
```

`ui_points_test.v` includes every embedded source test plus focused regressions
for exact numeric widths, decoded string and array bounds, malformed surrogate
pairs, strict wire fields, serialized defaults, asset revision changes,
template filenames and variables, package paths and exact API admissions. The
positive ownership fixture checks independent result and schema clones. The
negative fixtures require the explicit missing-ownership diagnostic and reject
reuse of a consumed declaration. The native Linux runs exercise the selected
policy and filesystem paths; native Windows/macOS execution and production
integration of the four imported engines require those environments.
