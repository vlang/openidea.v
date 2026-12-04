# Java SDK discovery and JDTLS configuration

This is the native V port of rank 34, `crates/ide-sdk/src/java.rs`, pinned to
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`. The preserved
`reference/ide_sdk_java.rs` snapshot contains 87,182 bytes and 1,870 newlines.
`translation.json` maps all 54 production functions, all 31 original tests and
their two helpers, and all 18 non-module declarations. `source_comments.v`
preserves the exact 159 source comments and their source locations.

## Native behavior

`Java` owns the application registry. `clone()` retains its shared `Arc` owner;
independent contexts isolate tests or independent applications. Five separate
capacity-one channels implement the source's mutex-protected executable probes,
download roots, manually added homes, installed scan and bundle requirement
cache. The selected source's discovery order, first/last tie choices, expiry,
cache invalidation and metadata comparisons remain native V. Returned JDK
arrays own independent immutable snapshots of the source `Arc<[Jdk]>` contents.

Discovery follows `JAVA_HOME`, the first Java on `PATH`, ordinary system and
user locations, download roots, Windows vendors, version managers, then manually
added homes. macOS bundles, Homebrew layouts, canonicalization, mapped Windows
drives and component-aware path prefixes are handled explicitly. Executable
probes run real argv through the existing `sdkdiscover.query` process primitive.
The probe lock is released during subprocess execution. Unchanged successful
probes remain usable; unsuccessful probes are retried after ten seconds, or
immediately after modification, size or permissions change. Filesystem timestamp
nanoseconds are retained by a small native metadata accessor.

`configure_jdtls` uses the already ported `sdkapply.LanguageServerConfig` and
initialization merge. It selects an appropriate server JDK while preserving
project compiler versions, explicit selections, unresolved user `JAVA_HOME`,
existing launch errors and runtime-only download isolation. Generated workspace
keys account for the project path, effective Lombok agent, source/output/library
models and excluded JDKs. The JSON serialization used for those hashes sorts
object keys and follows the pinned serde_json/zmij float spelling. The Lombok
argument recognizer, default JVM option precedence and required JDK-module check
are small native supporting translations from genuine sibling imports; those
siblings are not registered as completed files.

Manifest headers, folded lines, OSGi capability requirements, Maven/Gradle target
versions, JUnit launcher lookup and bundle lifecycle decisions are native V.
The pinned V distribution's miniz library replaces Rust's external ZIP codec
(stored/deflate and ZIP64). Native code retains zip 9.2.3's exact case-sensitive
raw/effective-name lookup, Unicode Path override rules, duplicate precedence,
UTF-8 validation and EOF CRC validation. Manifest reads have no arbitrary prefix
limit; the V array capacity is the resource ceiling.

All six JARs are exact pinned upstream assets embedded at compile time. See
`assets/provenance.json`, `assets/README.md` and `assets/verify_assets.py` for
byte lengths, Git object hashes, SHA-256, manifest metadata and license provenance.
The Java build fingerprint is `92cc5db683b0c231`. Publication writes a temporary
file and atomically renames it; damaged installations are repaired and concurrent
winners are accepted only after exact-byte verification. Cleanup preserves other
stems, custom JARs, recent/future temporary files and unrecognized filenames.
Kotlin intentionally retains its separate source cleanup behavior.

## Explicit integration contracts

Construct one context with `new_java(Services{...})`, and retain it for the
application lifetime. Three adapters are required only when their corresponding
operation is used:

| Adapter | Contract |
|---|---|
| `version_installs` | Ordered Java installation directories from `ide_core::version_managers::installs(Java)`. Used by installed discovery. |
| `script_for` | Resolved JDTLS release launcher path, including platform executable/Scoop shim resolution, or `none` when the configured command is not a supported launcher. Used for manifest-derived JDTLS requirements. |
| `proxy_jvm_args` | Current application proxy settings converted to their JVM-property list. Used by JDTLS configuration. |

An absent adapter panics with its exact dependency name; it never pretends that a
registry is empty, a launcher was found or a proxy was configured. No selected
source algorithm is replaced by a host callback. The `jdtls` module already in
this repository ports LSP orchestration, which is a different Rust source from
this launcher import.

`configure_jdtls` consumes optional project/server JDK snapshots and the optional
Lombok string. Callers that retain these values pass explicit clones. Other
public inputs are borrowed; returned paths, messages, JDKs and JSON values own
their storage. Builds require `-ownership` and `-no-skip-unused` so generic Arc
payload destructors are retained.

## Validation

Use the repository's pinned V compiler and ordinary ownership validation flags.
`cmd/check_javasdk` checks release/manifest parsing, exact Java-build identity,
bundle installation and launcher classification. `java_test.v` contains 41 tests:
all 31 embedded Rust tests plus ten native regressions for ownership, probe concurrency and
cache repair, scan snapshots, metadata precision, component paths, JDK module
checks, ZIP64/CRC/name behavior, UTF-8, serde/zmij hashes and bundle preservation.
`fixtures/generate.py` regenerates the deterministic standard-library ZIP
fixtures. The Windows fixture uses a native V executable instead of requiring a
Rust compiler; Windows path and prefix helpers are exercised on every host, while
Windows process/filesystem execution requires a Windows validation host.

Regenerate or verify source accounting with:

```sh
python3 scripts/generate_javasdk_mapping.py
python3 scripts/generate_javasdk_mapping.py --check
python3 javasdk/assets/verify_assets.py
```

The positive ownership fixture exercises explicit JDK cloning and shared registry
ownership; the two negative fixtures require use-after-move rejection and the
module's mandatory ownership diagnostic.
