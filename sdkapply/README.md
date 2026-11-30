# SDK and toolchain application (rank 8)

Native V translation of `crates/ide-sdk/src/apply.rs`, selected by the unchanged
`top100.txt` ranking at upstream commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The exact source has 3,291 lines and
158,693 bytes; its SHA-256 is recorded in `rust_ports.json`. It is also identical
to the file in the shallow source clone at `c0b5789dd6215e4fab9c0118f8ea5438d52417d8`.

The module requires **`v -ownership`**. It contains the selected file's
108 production functions and 34 test/helper functions, all seven non-module
declarations, and all 357 comments. `translation.json` maps every source item to
its actual V definition; `source_comments.v` retains the complete ordered
comment inventory. Inventory checks establish coverage, not semantic proof.

## Native behavior

| Files | Behavior |
| --- | --- |
| `interpreters_d_ownership.v` | Setting paths, Ruff configuration, Python/user paths and per-server/per-module interpreter selection, Ruby/Node/PHP/Rust/Go/Zig toolchain paths, tool-install environment, Flutter/Dart launchers, and selected TypeScript |
| `java_d_ownership.v` | Project/module/Maven/JDT JDK policy, Gradle/JDK compatibility, version discovery, Gradle import runtime, inspection/compiler defaults, Java language-level normalization, and atomic preference writes |
| `buildtools_d_ownership.v` | Maven/Maven Daemon/Gradle launcher precedence, wrapper distribution fallback, Maven settings/options/repository adaptation, and the actual embedded Gradle classpath init script |
| `imports_d_ownership.v` | Maven/Gradle import scopes, workspace identity hashes, Python dependency roots, custom server selection, launch/protocol override precedence, and Vue/path-alias/CSS/tsconfig plugin ordering |
| `servers_d_ownership.v` | All `configure_server` language branches, interpreter/toolchain environment, Compose schema overrides, Rust/Go/Java settings, TS7 replacement versus Vue hybrid mode, PHP/Ruby/Angular policy, and project-local Biome |
| `runs_d_ownership.v` | Run targets, module/fallback toolchain cache, Python runner preservation, package managers, build-tool environments/options, generated Maven relaunch, and fixed-point removal of derived values before saving |
| `terminal_d_ownership.v` | Native virtualenv and conda activation for the supported shells, quoting, existing-environment checks, and hook/script availability |
| `types_d_ownership.v`, `json_d_ownership.v` | Native owned records, borrowed settings/config inspection, deep clones, JSON merge, and initialization validation |
| `services_d_ownership.v` | Named adapters for imported discovery, language-specific, build-tool, and run-config modules |

No UI module is translated here. This is the backend settings layer used by
native window/project management; it creates no browser, HTML, or webview UI.

### Decisions preserved at integration boundaries

Explicit user choices keep their precedence. A user `JAVA_HOME` survives
Maven/Gradle application; a generated tool-window task's `JAVA_HOME` is replaced
or removed when the setting changes. `without_derived_in` repeatedly removes
environment entries until no further value can be reproduced from settings,
including the dependency between `VIRTUAL_ENV` and `PATH`. It uses the same
fallback project when probing inherited Python environments.

Python runners keep options belonging to the runner itself, such as
`uv run --with rich …`. Detected pytest runs use the selected interpreter with
`-m pytest`; explicitly chosen interpreter commands retain their command.
Plugin run targets bypass local toolchain changes after the target is chosen.

Maven recognizes short, attached, long, and split property options. Settings
precede goals, explicit options win, and generated tool-window profile choices
are additive only when the original goals did not explicitly choose profiles.
Generated Maven relaunch strips the stale settings prefix recorded ahead of
the original goals and searches for the project wrapper again.

JDT workspace suffixes use the source FNV-1a algorithm, including zero-byte
separators and the separate `folder:` namespace. Literal glob characters in
excluded paths are escaped. Explicit empty Gradle links disable Gradle import;
an absent links value leaves discovery unchanged.

Vue projects with an available Vue server retain vtsls as the plugin host even
when TypeScript 7 is selected. Other applicable TypeScript routes become the
native server. Hybrid mode keeps the single-server/heap policy, while explicit
memory settings and protocol overrides retain their source priority. Global
plugins are excluded from project tsconfig probe packages.

## Ownership and data representation

`Settings.values` is an owned JSON-compatible snapshot of the external settings
module, using its camelCase keys. The complete tree is retained, including keys
this file does not inspect. `LanguageServerConfig`, `RunConfig`, `Jdk`, and
their nested records are native V types. `Null` represents absent protocol
settings/initialization options; `?[]string` retains absent versus explicitly
empty override arrays. The boxed/optional external pinned-program payload is an
opaque optional string at this adapter boundary; applying a custom command
clears it as the Rust implementation does.

Settings and configuration inspection borrow their records. Deep clone methods
copy retained JSON trees, strings, maps, arrays, and nested records. Helpers that
returned borrowed Rust strings/slices return owned copies in V; this avoids
returning views into temporary normalized paths. The source's `Result<Option<T>>`
is represented by a result containing `OptionalPath` or `OptionalJdk`.

Configurations are copied out of mutable arrays, modified, and replaced; this
avoids retaining a reference across an array mutation. JSON mutations work on
owned subtrees and write them back explicitly. No raw pointer casts, compiler
patches, disabled ownership checking, or ownership-escaping closure captures
are used. `Services` defaults/tests use plain function values. A stateful host
adapter should carry state in an explicit owner/context interface instead of
capturing owning handles in V callbacks; the pinned compiler has known captured
callback lifetime limitations elsewhere in the port.

## External dependencies and limits

The source calls many functions defined outside `apply.rs`. Their boundary is
the typed `Services` record. Callers can supply the actual discovery/plugin/run
engines while retaining this file's decisions. `translation.json` lists each
adapter and its default behavior separately from translated source bodies.

Defaults provide native filesystem/config fallbacks for common virtualenvs,
explicit JDKs and `JAVA_HOME`, direct TypeScript installations, Vue manifests,
explicit Go/PHP settings, executable lookup, and `.openidea` paths. The full
version-manager/Pipenv/Hatch/pixi/platform JDK/package-hoisting/Ruby Gem/Composer
discovery modules are not claimed to be translated in this batch. Missing plugin
generators return unavailable/absent results; imported Astro/MDX/Arduino
configuration engines set an explicit launch error. No plugin installation or
runtime is fabricated.

The selected Gradle init resource is present verbatim under
`assets/gradle-classpath.init.gradle`; production writes the actual script,
named by its content hash. The source's external project-owner inference has a
native fallback using explicit `extras.params.owner`, then `cwd`, then root;
the project/run integration must provide the richer owning-module metadata when
its detector is ported. Settings serialization and complete external DTO
conversion belong to their respective modules.

## Validation

The source suite has 27 executable tests plus seven fixture helpers. A separate
17-test regression suite covers owning snapshots, Ruff parsing/priority,
Maven option forms/profile behavior, stale generated JDK removal, explicit user
JDK preservation, Python runner options, inherited interpreters, fixed-point
cleanup, run targets, custom server overrides, Maven settings derivation,
completed Gradle distributions, Rust-compatible numeric parsing, shell activation,
and deep initialization merge.

Tests for discovery implemented in other source files use plain typed fixture
services. They exercise the actual translated selection/filtering/control flow;
they do not claim the unported discovery engines have been tested.

Validation commands use the repository's pinned V compiler and GCC:

```sh
python3 sdkapply/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' \
  --mode all --modules sdkapply
```

Whole-module and test builds enable `-ownership -no-skip-unused`; ownership
fixtures use the actual public records, deep clone operations, and result trees.
The move-negative case must reject reuse of `run.command`, and importing without
`-ownership` must reject with the module guard. The current run's final results
are recorded in the repository's `RUST_VALIDATION.md`.

The pinned compiler's GCC builds passed for the complete production module,
the smoke executable, all 27 translated source tests, all 17 additional
regressions, and the positive ownership fixture. The negative move fixture and
missing-ownership guard both produced their required diagnostics. The source
identity/declaration/comment audit and deterministic mapping check also passed.
These checks ran on Linux; platform-specific shell and path code retains the
source branches but has not been executed on Windows or macOS in this run.
