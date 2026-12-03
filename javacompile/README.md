# Native build planning and execution

This module translates rank 28, `crates/ide-build/src/compile/mod.rs`, at
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The exact 91,422-byte source snapshot
is `reference/ide_build_compile_mod.rs`. Its 81 named functions, 13 non-module
declarations and 113 comments are mapped in `translation.json` and preserved in
`source_comments.v`.

## Native behavior

`plan` selects Maven, Gradle, .NET, Cargo, Go, TypeScript or CMake with the source
precedence. File/module builds select the deepest linked project scope. Direct
Gradle builds own their reported projects ahead of composite builds; absolute
linked roots remain usable. A root containing both linked Maven and Gradle
projects plans both in source order. Maven plans retain reactor selection,
settings/environment and the compile-only JaCoCo skip flag. Go workspace plans
validate every member and set canonical `GOWORK` and working-directory paths.
Invalid UTF-8 workfiles and failed filesystem canonicalization propagate as
errors, as in Rust's `read_to_string` and `dunce::canonicalize` calls.
Windows canonicalization follows the pinned
[dunce 1.0.5 policy](https://docs.rs/dunce/1.0.5/src/dunce/lib.rs.html): only a safe
verbatim disk prefix is removed. Verbatim UNC paths, reserved device names,
trailing dots/spaces and paths beyond the legacy UTF-16 limits retain their
prefix so the same file remains selected.
CMake keeps explicit job counts and inserts its CPU-based default before `--`.

`run` streams typed native events. It preserves parser console suppression and
replacement, progress ordering, final parser flush, build-wide diagnostic
deduplication, action/process error handling, cancellation and failure summaries.
Deduplication uses path, range and text, as in Rust; severity and diagnostic code
do not change message identity. Native diagnostics resolve compiler paths through
the project/canonical-root map and convert byte or Unicode-scalar columns to
UTF-16, including non-BMP characters and positions beyond the line end.

`XcodebuildMessages` preserves architecture/retry deduplication and stops parsing
the app's console after an Xcode build result. Symlink paths map back to the IDE's
project paths. `diagnostics_from` returns owned per-file editor records with the
selected source/server identifier.

JVM launch planning follows only the selected Maven reactor's resolved module
dependencies, bounds cycles, excludes transitive test dependencies and combines
launches into one sorted `-pl … -am` selection. Returned output directories keep
the launch module first, then dependencies. Required-class-directory discovery
skips annotation-free `package-info.java`, matching the source heuristic.

## Imported services

The selected source imports several engines implemented in other files:

| Interface | Obligation |
| --- | --- |
| `ParserFactory` / `OutputParser` | Create one stateful parser per command/output dialect, return optional console replacements and owned raw messages, then flush remaining messages at `finish`. The unselected `compile/parse.rs` implementation is not replaced with a production approximation. `MissingParser` fails before launching the command. |
| `MavenNarrowing` | Supply the unselected incremental module/cache engine. It receives the native `MavenRecipe`, exact model and cancellation token. An absent narrowed result differs from a present empty list. `plan_with` accepts this service; `plan` reports unavailable if cache-aware incremental narrowing is requested without it. |
| `Action` | Supply the unselected project-structure operation's display and cancellable execution. The step owns its captured title and retains the action through an explicit `Arc`. |
| `ProcessFactory` / `BuildProcess` | Own the running child and its pipes; deliver interleaved complete lines until EOF, return bounded captured output, and kill/reap on cancellation or abandonment. The runner closes each started process on success and failure. |

`NativeProcessFactory` supplies real Unix process execution through the existing
`childprocess` module, with argv, explicit environments, process-group
cancellation, separate stdout/stderr draining, a 1 MiB line budget and a 32 MiB
capture limit. Output may continue for at most one second after the leader exits.
It decodes output as Rust's lossy UTF-8. Windows must supply a `ProcessFactory`
that also implements the upstream system-code-page decoding policy; the default
native factory returns an explicit unavailable error there. This platform
boundary does not affect planning or the source-local execution state machine.

The small imported Go-workfile tokenizer, package-manager lookup, jobs argument
policy, Maven progress parser, ANSI filter and error-summary helper are native
support code checked against the same pinned Rust revision. Those sibling files
are not registered as completed ports. Unicode identifier classification reuses
the audited Unicode 17 table and license from `lsphost`.

## Wire and ownership contracts

`build_kind_json`, `build_system_json`, `message_json`, `event_json` and
`result_json`, with their matching decoders, preserve the Rust serde names and
shapes: lowercase system/kind variants, tagged events containing only their
variant fields, nullable options, and `durationMs`. Decoding validates enum names,
required fields and unsigned position/count values.

All native builds require `v -ownership`. Plans, events, diagnostics and launch
results own strings and collections. Callers borrow models, paths, parsers and
event sinks for each synchronous operation; nothing retains a callback closure.
Maven traversals return stable indices into the caller's live model instead of
returning references extracted from temporary optional values. Action owners
survive cloned plans and are released after the last plan owner. Cancellation
tokens reuse the existing shared `javacbuild` atomic owner.

The pinned compiler required several explicit ownership boundaries. Planner
error paths and progress formatting keep decoded strings in a single owning
scope; file decoding and progress-word selection have small native helpers,
while Maven module selection uses an early return for the unscoped case. This
avoids duplicate generated cleanup for nested result/option branches. A narrowed
step list is explicitly cloned before its temporary result container is
released. Wire and editor diagnostics clone optional strings directly from
borrowed records instead of passing those fields to consuming optional-value
helpers. Regression tests exercise the failure paths, retain plans across
clones, release action owners once, and repeatedly encode owned optional fields.
No compiler flag disables move checking or destructor execution.

## Validation

The runtime suite has 31 test functions. It translates all embedded source test cases and adds wire,
incremental-narrowing, action sequencing, deduplication, UTF-8/UTF-16 and active
process-cancellation regressions. Parser tests use a deterministic typed fixture
for the unselected parser. Shell execution uses real subprocesses on Unix. The
optional Go integration fixture runs only when a real Go compiler is available;
Go planning tests always run.

Run the registered module gate with the repository's pinned compiler:

```sh
python3 scripts/check_rust_ports.py --v /path/to/pinned/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules javacompile
python3 scripts/generate_javacompile_mapping.py --check
```

The shared gate uses `-ownership -no-skip-unused`; the positive ownership fixture
checks cloned-plan and cancellation lifetimes. Negative fixtures require the
specific moved-plan diagnostic and missing-ownership guard. Source audit and
mapping freshness are independent of native semantic regression tests.

The same runtime suite is also checked with AddressSanitizer and native frees:

```sh
mkdir -p bin/rust_ports
/path/to/pinned/v -g -nocache -ownership -no-skip-unused \
  -cc gcc -no-parallel -gc none -path '@vlib|.|@vmodules' \
  -cflags '-fsanitize=address -fno-omit-frame-pointer -g' \
  -ldflags '-fsanitize=address' -o bin/rust_ports/javacompile_asan \
  javacompile/compile_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 ./bin/rust_ports/javacompile_asan
```

Leak detection is disabled; this check validates the exercised memory accesses
and frees and does not establish leak freedom. The optional real-Go test retains
its compiler-availability skip in this configuration. Platform-independent tests
exercise Windows drive/UNC roots and dunce's safe-prefix predicate. The Windows
surface is additionally type checked with
`v -os windows -ownership -no-skip-unused -check cmd/check_javacompile`;
Windows native runtime execution has not been validated here.
