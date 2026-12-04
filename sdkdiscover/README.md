# SDK and toolchain discovery

This module translates rank **25**, `crates/ide-sdk/src/discover.rs`, from
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`.
The unchanged snapshot is `reference/ide_sdk_discover.rs`: **93,390 bytes,
2,103 lines, 111 named functions (74 production and 37 test/helper functions),
and 186 comments**. `translation.json` records each native target and the
source SHA-256. `source_comments.v` retains every upstream comment in order.

## Native behavior

`Discovery.detect` dispatches to the per-language policies and moves a project
pin behind existing project-local environments. Discovery probes run in parallel;
results retain candidate order and failed probes are omitted. Stable version
sorting preserves the earlier candidate when versions compare equally.

The Python implementation retains project virtualenv ordering, pixi prefixes,
Pipenv ancestor lookup, sanitized/hash-derived environment names, `.venv` pointer
files and custom names, Poetry/uv directory conventions, Hatch project hashes and
configuration overrides, and Hatch's own `env show` / `env find` results. Conda
discovery combines install guesses, explicit prefixes, its environments registry,
its own executable location, and the longer-budget `conda env list` query. Virtual
environments are deduplicated by their own canonical homes; ordinary interpreters
are deduplicated by their resolved executable. The SDK labels retain the source's
Pipenv, Hatch, conda, pixi, pyenv, uv and version-manager distinctions.

Other policies cover all Node executables on the shared search path, versioned
PHP names and Homebrew/Herd/PHP-manager layouts, package-manager versions, rustup
and standalone Rust installations, Go roots and standard-library locations, Zig
distribution layouts, .NET SDK-list parsing, workspace TypeScript installations,
JDK release-file labels, and Maven environment, wrapper and package-manager homes.

Native subprocess queries use argv arrays and the existing `childprocess` module
for host/project environments and process ownership. They collect stdout and
stderr separately, prefer nonempty stdout, reject nonzero exit status, and kill
and reap timed-out children. Ordinary version queries use four seconds; Conda's
environment query uses twelve. No Rust subprocess or browser runtime is used.
The pipe adapter distinguishes an empty live pipe from EOF, so completed probes
return promptly while buffered output and writes from inherited child pipes are
still collected. It uses `poll`/`FIONREAD` on Unix and `PeekNamedPipe` on Windows.
The shared search path retains host/project, login, Windows user, conventional
user, nvm, pyenv, mise/asdf and system entries in source order, removes duplicate
and relative entries, and uses the source's numeric component version ordering.

## Imports and integration

The selected Rust file imports several other source files that have not been
translated as part of this module. `Services` exposes typed callbacks for project
pins, version-manager installations and attribution, the complete JDK registry
and provenance, Ruby, Flutter, and native TypeScript package validation. Their
default callbacks **fail explicitly with an adapter-is-not-installed message**.
They do not turn missing integration into a successful empty result. Supply these
services before calling the affected full-discovery routes.

The imported `ide_core::output_encoding::decode_tool_output` decoder remains
outside this port. The native query adapter retains collected output bytes in
a V string before trimming, so valid UTF-8 text is preserved. It does not yet
replace invalid UTF-8 on Unix or apply the source's per-line Windows ANSI code
page fallback. Non-UTF-8 tool output therefore has an explicit integration gap;
Windows legacy-encoded output parity is not claimed.

The independent path, parser, label and subprocess helpers work without those
registries. `python_interpreter_sdk`, for example, validates a Python executable
by running Python code, while `project_venv_python` resolves project-local/Pipenv/
Hatch environments from their real filesystem metadata. Fixture services in the
regression tests describe an explicitly empty version-manager inventory; they
are not production fallbacks.

Public text and path inputs use immutable V references. An empty root denotes
no project for APIs corresponding to Rust's `Option<&Path>`. Returned SDKs own
all fields, and `Sdk.clone()` duplicates the optional strings as well as the
ordinary fields. Parallel workers own their probe inputs and transfer results
through bounded native channels. Builds without `-ownership` are rejected.
The individual probe helpers keep their owning version strings in separate
function scopes: the pinned compiler otherwise generates duplicate cleanup for
same-named owning locals in different early-returning match branches. This
workaround preserves native ownership and destructor execution.

## Validation entry points

The repository's registered checks compile every definition with ownership
checking, run the smoke program and runtime tests, and verify both the positive
ownership fixture and exact moved-value/missing-ownership diagnostics:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc -no-parallel -nocache' --modules sdkdiscover --mode all
python3 sdkdiscover/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The native regressions retain the source's project/Pipenv/Hatch/pixi/Conda/Poetry/
uv/Zig/.NET cases, plus subprocess timeout, stdout selection, exact argv, stable
PHP sorting, ordered concurrent probes and Unicode lowercase expansion checks.
Three pipe regressions cover prompt success and empty output, stderr selection,
buffered tails, independent stdout/stderr closure, and inherited pipe writers.
`windows_test.v` preserves the Windows SUBST-drive/junction cases and serializes
mapping with a real OS file lock. Windows-only branches are not reported as
executed on Linux. The external Java registry's mapped-drive contract is checked
at the native launch-path boundary rather than represented as a completed Java
registry port.

The mechanical inventory verifies source identity, declarations, mappings and
comments. It is not a proof of semantic equivalence or a claim that the remaining
IDE integrations are complete.

The main runtime suite has 31 test functions. It also passes the following Linux
memory-safety run with the pinned compiler; its final runtime log is empty:

```sh
mkdir -p bin
/path/to/v -ownership -no-skip-unused -cc gcc -no-parallel -nocache -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' -o bin/sdkdiscover_asan sdkdiscover/runtime_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 bin/sdkdiscover_asan
```

Leak detection is disabled, so this diagnostic run does not establish leak
freedom. The two additional Windows-only test functions are cross-checked with
`-os windows -ownership -no-skip-unused -check sdkdiscover/windows_test.v`;
their assertion bodies require a Windows runtime.
