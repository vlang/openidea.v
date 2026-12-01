# Native Tomcat installations and deployments

`tomcatrun` translates rank 16, `crates/ide-run/src/tomcat.rs`, from the pinned
OpenIDEA commit `37e2e250e935cbf0f8db9d00535bae027d5045f3`. The source snapshot
is `reference/ide_run_tomcat.rs`. All 48 production functions and 38 embedded
test/helper functions have native targets. The comment ledger preserves all
80 source comments, and `translation.json` maps all seven non-module declarations.

The module validates Tomcat/TomEE homes and reads version information from
`catalina.jar`, imports IntelliJ application servers and library paths, and
searches environment, Homebrew and conventional installation locations. It
owns every returned installation, path and launch configuration record.
`detect_installations_in` additionally accepts a borrowed environment snapshot.

Runtime directories are derived from hex-encoded configuration identifiers.
Existing symlink ancestors are resolved before path comparisons, including
not-yet-created leaves. Runtime directories may not overlap either the Tomcat
home or a custom source base in either direction. Preparation preserves archive
identity records while recreating only the private runtime, copies source
configuration and optionally instance applications, patches ports, retains app
context descriptors and prepares startup/shutdown commands and environment.
User startup environment values are applied before the final `CATALINA_HOME`
and `CATALINA_BASE` values, so installation and private-runtime ownership are
maintained. Preparation changes the supplied configuration; it does not start
Tomcat or require a Java installation to plan a launch.

WAR extraction normalizes and validates enclosed archive paths, copies changed files only,
preserves unchanged class timestamps, and removes stale files. Resource-only
updates preserve class files and `WEB-INF/lib`, including stale entries. Native
output synchronization tracks its own copied-file manifest. Artifact freshness
checks include the WAR module, dependent modules, build files and custom web
resource locations; native filesystem metadata retains subsecond timestamps.

XML processing keeps original comments, text and unaffected context children.
Changed attributes are escaped and connector selection preserves the source's
HTTP/TLS/AJP distinctions. Public operations borrow input paths/configuration,
`prepare` takes an exclusive mutable configuration borrow, and returned values
own independent storage. Fallible optional ports use a result containing an
`OptionalPort` record. XML lookup helpers return owned slices instead of views
into a potentially temporary source string.

The imported `ide-run::RunConfig` record is represented locally, with the fields
used by this source and the standard launch fields. The broader run manager is
not part of this selected file. There are no unavailable source-body placeholders
or Rust runtime dependencies. ZIP decoding uses the pinned V distribution's
`thirdparty/zip` codec through an owned, explicitly closed native reader. This
retains stored/deflated and ZIP64 support without modifying the compiler or its
standard library. The adapter copies exact central-directory names and extra
fields into owned V storage. Its metadata follows the source's `zip` 9.2.3
dependency: UTF-8 first with CP437 fallback, validated UnicodePath overrides,
raw-name-first lookup and the last duplicate entry at its original position.
Embedded NULs remain visible to V's path validator. The source's ZIP dependency
also enables only deflate.

Archive path enclosure follows `zip` 9.2.3 and its pinned `typed-path` 0.13.0
dependency: Windows separators and prefixes are parsed on every host, parent
components may not escape the destination, and verbatim components containing
additional separators are rejected. Windows device, character, trailing-dot,
trailing-space and UTF-16 length restrictions are retained. Windows-only native
path/device assertions remain platform-gated and require Windows for execution;
the component-validation rules also have portable regression coverage.

`unicode_d_ownership.v` uses the same Rust Unicode 17 Alphabetic/Numeric table
as `lsphost`, with its Rust license and generation provenance retained. The
small platform metadata helper obtains filesystem timestamps; all deployment,
XML, archive, path, discovery and launch policy is V.

## Verification

The native suites contain 39 main regression functions and four archive-name
tests. Two original main-suite assertion bodies require Windows and are gated
on Linux; the portable Windows-component validator cases still run there.
The suites passed no-GC AddressSanitizer checks with leak detection disabled.
The main suite was rerun after the final component-prefix fix with an empty
sanitizer log. These runs check exercised invalid accesses, not leak freedom.

Run from the repository root using the documented pinned V compiler:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc -no-parallel' --modules tomcatrun --mode all
v -ownership -no-skip-unused -no-parallel -cc gcc -o bin/check_tomcatrun cmd/check_tomcatrun
./bin/check_tomcatrun
v -ownership -no-skip-unused -no-parallel -cc gcc -o bin/tomcatrun_tests tomcatrun/runtime_test.v
./bin/tomcatrun_tests
v -ownership -no-skip-unused -no-parallel -cc gcc -o bin/tomcatrun_archive_names tomcatrun/archive_name_test.v
./bin/tomcatrun_archive_names
python3 tomcatrun/generate_mapping.py --check
```

The embedded tests cover port selection, context preservation, WAR extraction,
resource updates, custom web roots, artifact freshness, configuration splitting,
startup/debug options, private runtime recreation, source immutability and
symlink/overlap rejection. Additional regressions cover same-second source
changes, exact Unicode context characters, malformed deployment JSON, custom
scripts and environment precedence, filesystem ancestor failures, ZIP64,
archive filename encodings and duplicate entries, and cross-platform archive
path normalization. Incremental output paths also preserve Rust's lexical
component behavior for interior dots, repeated separators and parent components.
`generate_zip_fixtures.py` reproduces all seven archive fixtures byte for byte.
