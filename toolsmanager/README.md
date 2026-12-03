# Native tool installation manager

`toolsmanager` translates rank 31, `crates/ide-tools/src/lib.rs`, from
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`. The unchanged
87,914-byte, 1,981-line source is `reference/ide_tools_lib.rs`. Its 86 function
bodies, 12 non-module declarations and 189 comments have exact inventories and
native targets. The source's separate `mod tests` is not an embedded test body
and is not counted as a translated ranked file.

## Implemented behavior

The module uses the existing native `toolregistry` registry and types. Managed
tool directories, fallback-installer ownership, scoped npm package pins,
Python import probes, project Ruby execution, prerequisite checks and custom
executable selection remain native. Language usage combines formatter, server,
debugger and plugin-host definitions, retaining first-definition defaults,
fallback chains, companion status and language order. Eight workers query the
tool list before sorting by display name. Update checks preserve registry order
while running independent lookups concurrently.

Installers build native argv and environment records for rustup, npm/pnpm, Go,
Ruby gems, .NET tools, Python virtual environments, user-site packages and
private universal wheels. Runtime selection keeps only the runtime relevant to
the installer and keeps `GOROOT` only for Go. Python probes and pip commands use
an empty private working directory. Managed-package failures remove the partial
installation. User-site pip retries with `--break-system-packages` only for the
source's externally-managed-environment diagnostic. Uninstall preserves shared
npm dependencies and rejects an install already running under the same name.

Release coordination retains GitHub API-to-web fallback, tag selection,
Open VSX platform redirects, Eclipse milestone lookup and configured-registry
restrictions. Downloads query published checksums at the official URL. A mirror
without an official checksum cannot supply the installed bytes; a mirror hash
mismatch may fall back, whereas an official mismatch fails immediately. Retry
attempts remove partial bytes. Cancellation neither reports a mirror transport
failure nor starts another candidate, and it is checked again after successful
verification. SHA-256 hashing streams through a bounded buffer.

Installation publication moves the previous directory aside and restores it if
the staged-directory rename fails. Cancellation leaves both directories
untouched before that move. Launcher selection preserves `.phar`, plugin-jar,
Unity/Mono and Windows executable-name rules. The replaced directory is removed
by an owning background worker after publication.

`tool_status_name`, `tool_info_to_json`, `install_event_to_json` and
`tool_update_to_json` preserve the Rust wire names and variant shapes. Optional
fields remain explicit JSON nulls. Manifest readers accept missing or null
optional strings, ignore unknown fields and reject invalid known types and
duplicate known fields, including escaped key spellings. Non-object JSON roots
are rejected rather than decoded into an empty manifest.

## Imported services

`Host` is the typed boundary for implementations in other upstream files. It
retains exact primitive inputs for tool-path and version-manager discovery,
HTTP transport, release metadata parsing, mirror selection and health,
archive extraction and launcher generation, .NET version compatibility,
Ruby introspection and npm registry fallback. Every required operation has an
explicit `MissingHost` default. Fallible operations return an unavailable error;
infallible or optional operations panic with the missing adapter's name. No
required backend is represented as a successful empty discovery or download.

`NativeHost` supplies native argv execution with separate pipe draining,
process-group cleanup, cancellation and optional timeout. It preserves valid
UTF-8 output but does not implement the imported output decoder's Windows
legacy-code-page behavior. It also requires an adapter for NuGet diagnostic
selection. Hosts needing that behavior override `run`. The HTTP implementation
must apply the source's GitHub-only token-origin restrictions and pass credentials
through stdin rather than command arguments; this module does not synthesize an
HTTP client or store credentials in manifests. `Http` carries both the system
and installer search paths so the imported transport can perform the same curl
and optional `gh` lookup.

The `npm_install` adapter receives the already-selected command prefix,
normalized package specifications, npm/pnpm choice and public-fallback policy.
It must insert retry flags before package arguments and honor the synchronous
cancel/sink contract. `SourceRequest` distinguishes each release parser and
retains metadata, release tag, optional notes, asset rules and platform. Archive
types preserve all six source variants. `DownloadSettings` retains the complete
upstream `github_mirror` and `configured_registries_only` fields.

These imported modules are not registered as completed translations by this
port. Native regression hosts are deterministic fixtures; they do not establish
interoperability with live registries, GitHub authentication or archive codecs.

## Ownership and concurrency

All production definitions require `v -ownership` and are checked with
`-no-skip-unused`. `Tools` owns configuration strings and maps and an `Arc` that
retains its host implementation. Its builders take exclusive mutable receivers
and consume their configuration arguments. `clone` copies configuration while
retaining the same service owner. `root` returns an explicitly borrowed path.

Global per-name install slots share an `Arc`, a cancellation token and a
serialized state channel. An installing caller owns slot removal; joined callers
subscribe to bounded event queues and receive independently cloned outcomes.
Cancellation from either caller reaches the owner's token. Full listeners are
disconnected, matching Rust `try_send`, while their already-queued events remain
readable. Typed event packets distinguish a real empty log line from V's
closed-channel default. Closed buffered channels are drained directly, and
completed installations never produce a phantom event.

The fan-out sink uses explicit borrowed lifetimes. `InstallSlot` is heap-marked
to satisfy the pinned compiler's escape check; the sink is still scoped to its
install call. Host methods must not retain borrowed sinks, cancellations or
request values. Owned worker inputs and channel replies keep concurrent work
alive without closure-captured resources. `Drop` releases explicit owners and
resets owned fields; no ownership check is disabled.

Source-level patterns accommodate the pinned compiler's ownership code
generation. Optional string fields are borrowed and their payloads explicitly
cloned in place, avoiding a by-value optional helper that can release its
caller's storage. Checksum acquisition keeps owned response text in the outer
function scope to avoid duplicate cleanup at a nested return. Extracting a slot
from an owning claim uses `claim.slot.clone()` so the claim and its heap-marked
slot each retain an independent `Arc` owner. The compiler itself is unchanged.

## Validation

The repository driver runs the complete build, module smoke program, runtime
suite and positive/negative ownership fixtures:

```sh
export TMPDIR=/path/to/writable/tmp
export VMODULES=/path/to/writable/vmodules
V=/path/to/v-compiler/v
python3 scripts/check_rust_ports.py --v "$V" \
  --vflags='-cc gcc -no-parallel' --mode all --modules toolsmanager
python3 scripts/generate_toolsmanager_mapping.py --check
make rust-audit
```

Use the repository's pinned V compiler and `-cc gcc -no-parallel -ownership
-no-skip-unused` for direct builds. `tests/ownership_rust/toolsmanager_positive.vv`
checks shared cancellation, independent owning snapshots and repeated borrows.
`toolsmanager_moved_info.vv` must reject reuse of the transferred `info.name`,
and `toolsmanager_without_ownership.vv` must reject a missing ownership flag.
The runtime suite covers source-local decisions, real temporary files,
publication rollback, mirror trust and cleanup, cancellation, install joining,
installer argv, strict manifests and native subprocess cleanup. The separate
wire suite checks the exact serialized forms and reuse of borrowed inputs.

There are 25 runtime regression functions and six wire regression functions.
Both suites also run with the pinned compiler's garbage collector disabled and
GCC AddressSanitizer. Run these commands from the repository root:

```sh
mkdir -p bin/rust_ports
for suite in runtime wire; do
  "$V" -nocache -path '@vlib|.|@vmodules' -cc gcc -no-parallel \
    -ownership -no-skip-unused -gc none -g \
    -cflags '-fsanitize=address -fno-omit-frame-pointer' \
    -ldflags '-fsanitize=address' \
    -o "bin/rust_ports/toolsmanager_${suite}_asan" \
    "toolsmanager/${suite}_test.v"
  ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 \
    "bin/rust_ports/toolsmanager_${suite}_asan"
done
```

Leak detection is disabled because this checks invalid memory access and
duplicate frees; it does not establish leak freedom for the pinned V runtime.
The native process tests ran on Linux. Windows and macOS conditional paths are
retained and compiled where selected, but have not been exercised on those hosts.
