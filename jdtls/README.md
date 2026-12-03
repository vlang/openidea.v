# JDTLS Java launch and project coordination

This module translates rank **27**, `crates/ide-lsp/src/jdtls.rs`, from
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The unchanged snapshot contains **91,685 bytes, 1,941 lines, 81 named functions
(54 production functions and 27 embedded test/helper functions), 24 non-module
declarations and 146 comments**. `translation.json` identifies the native target
of every source item; `source_comments.v` preserves the complete comment ledger.

## Native behavior

* Source settings merge with the Java initialization defaults. Project compiler
  output is confined to its module; referenced libraries retain existing globs,
  exclusions and source attachments. Web facets contribute their `WEB-INF/lib`
  glob only to the matching module.
* Trigger discovery examines at most 4,000 entries per source root, to depth 32,
  without following symlinks. Compiler preference application requires redirected
  Eclipse metadata, a Maven project, and no existing `.settings` target. The last
  JVM metadata property wins, and explicit protocol settings override defaults.
* Diagnostic scoping resolves existing ancestors and symlinks, recognizes Maven
  and Gradle output directories and project references, includes dependencies,
  and excludes dependency tests. Any unresolved non-archive classpath entry keeps
  the full diagnostic set. Errors are sorted by path/position and capped at ten.
* Launch orchestration starts JDTLS on demand, retries pending imports, preserves
  build-file error details, serializes builds and classpath queries, and respects
  a caller's already-held external build lock. Deleted output directories trigger
  one full rebuild per still-missing path. A failed refresh retains the previous
  classpath, while cancellation and structured build problems propagate.
* `JavaExternalBuild` owns the suspension and build lock. Its idempotent `drop()`
  restores the **current** configuration and releases the lock, including after
  preparation/notification failure. A launch with only unrelated workspace errors
  becomes successful only when its dependency scope was resolved.
* Project refresh attaches generated sources before refreshing tokens,
  inheritance and diagnostics. Configuration warmup checks generation and
  capabilities. Background startup and failure reporting retain explicit weak
  manager handles; active work retains strong owners.
* Archive lookup uses actual JDT workspace-symbol handles, including outer
  classes inside multi-release archives. Debug startup applies optional debug
  settings, validates the port and remembers the associated module.
* Maven plugin and Gradle sync failures retain actionable causes, strip unrelated
  repository details where the source does, cap Gradle causes at 500 Unicode
  characters, and deduplicate delayed notifications.

## Dependency boundary

`Host` is the typed adapter for the existing LSP manager's private live server
registry, JSON-RPC transport, diagnostics, documents, configuration and shared
locks. It also exposes the separately ranked/unselected `generated::scan`,
`virtual_doc::pick_class`, and `reserved_names::import_failure_hint` siblings.
These dependencies are recorded explicitly in the mapping. `MissingHost`
returns unavailable errors for required operations; it never fabricates a Java
server, successful build, classpath, archive handle or debug port.

The host must keep server IDs/generations stable, share build locks with all
callers, honor the supplied cancellation/deadline on blocking calls, and return
effective configuration reflecting autobuild suspension. Cancelling a readiness
wait must leave shared server startup/import running. This port does not itself
install Java/JDTLS or wire the adapter into the existing `lspmanager` module.

The adapter supplies JSON protocol values as `json2.Any`. That decoder represents
ordinary JSON numbers as `f64`, so integer readers require finite, exactly
integral values within the destination range. Numeric strings retain the source
parser's trimming and range validation.

## Ownership and validation

All native code requires `v -ownership`. Managers own their host through
`sync.arc.Arc`; delayed work uses `Weak` handles. A capacity-one channel protects
debug-port, missing-output and notification state. Cancellation clones share an
atomic flag. Returned paths, settings and launch data own their contents.

The native tests cover the upstream embedded cases plus lock reuse, external
guard cleanup/restoration, one-time rebuilding, failed classpath refresh,
cancellation/build-error precedence, scoped status correction, debug settings
failure and real archive-handle selection. Platform filesystem cases use local
temporary directories and symlinks. Protocol scenarios use a typed scripted host;
they do not claim an end-to-end run of a real Java language server.

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc -no-parallel' --modules jdtls --mode all
python3 scripts/generate_jdtls_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The ownership fixtures exercise cloned launch data, shared manager/cancellation
handles, rejection of reuse after transferring the project root, and rejection
of importing the module without ownership checking.

There are 37 runtime tests: 28 in `jdtls_test.v` and nine in
`orchestration_test.v`. Both suites passed the additional Linux memory-safety
run with the same pinned compiler:

```sh
mkdir -p bin
for suite in jdtls_test orchestration_test; do
  /path/to/v -ownership -no-skip-unused -cc gcc -no-parallel -nocache -gc none -g \
    -cflags '-fsanitize=address -fno-omit-frame-pointer' \
    -ldflags '-fsanitize=address' -o "bin/${suite}_asan" "jdtls/${suite}.v"
  ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 "bin/${suite}_asan"
done
```

The final build and runtime logs were empty. Leak detection is disabled in this
diagnostic run, so it does not establish leak freedom.

The final **37 native test cases** (28 configuration/filesystem/diagnostic cases
and nine orchestration cases) pass with the pinned, unmodified compiler
`V 0.5.2 675daad`, `-ownership -no-skip-unused -cc gcc -no-parallel -gc none`
and GCC AddressSanitizer. Both build and runtime logs are clean. The sanitizer
uses `ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`; this verifies access/free
behavior in these cases and does not claim a global leak scan.

```sh
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 \
  /path/to/v -ownership -no-skip-unused -cc gcc -no-parallel -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' -stats jdtls/jdtls_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 \
  /path/to/v -ownership -no-skip-unused -cc gcc -no-parallel -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' -stats jdtls/orchestration_test.v
```
