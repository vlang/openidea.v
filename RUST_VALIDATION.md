# Validation of ranked Rust sources 2 and 3

Validated on Linux on 2026-11-29 using the unmodified V compiler
`f8d1a90af9e56cb7b3bac851071e6b8845ef38ed` (V 0.5.2).
The upstream snapshot is
`37e2e250e935cbf0f8db9d00535bae027d5045f3`.

## Source coverage

| Source | Functions / signatures | Bodies | Abstract methods | Non-module declarations | Comments |
| --- | ---: | ---: | ---: | ---: | ---: |
| `crates/ide-agent/src/lib.rs` | 260 / 260 | 256 | 4 | 73 / 73 | 524 / 524 |
| `crates/ide-host/src/plugins/api.rs` | 354 / 354 | 345 | 9 | 43 / 43 | 310 / 310 |
| **Total** | **614 / 614** | **601** | **13** | **116 / 116** | **834 / 834** |

`scripts/audit_rust_ports.py` passes with zero errors. It verifies source
identity, the unchanged ranking, real V definitions for every mapped function,
declarations, exact ordered comment preservation, and the separation of imported
dependency placeholders from selected-source bodies. Small wrapper targets in
large translated operations produce review warnings; their delegation and
source behavior have been reviewed and documented in `translation.json` notes.
The audit is an inventory and provenance check, not a proof of semantic
equivalence.

The existing TypeScript binding audit also passes: 963 command wrappers, 1,304
source types, 4,011 comments, 100 ranking records, and test exclusions remain
intact. Agent codec regeneration is byte-identical using the committed metadata.

## Native builds and behavior

| Gate | Latest result |
| --- | --- |
| Entire `agentmanager` module, `-ownership -no-skip-unused` | Native build and smoke program pass |
| Entire `pluginapi` module, `-ownership -no-skip-unused` | Native build and smoke program pass |
| Agent history wire tests | 3 / 3 pass |
| Agent session and permission tests | 9 / 9 pass |
| Agent VCS orchestration tests | 4 / 4 pass |
| Agent protocol, streaming and socket tests | 17 / 17 pass |
| Agent state, worker and ownership tests | 7 / 7 pass |
| Plugin runtime tests | 52 / 52 pass |
| **Native runtime total** | **92 / 92 pass** |
| Positive ownership programs | 2 / 2 compile and run |
| Required negative ownership cases | 7 / 7 produce their intended errors |

These are the latest successful results for each gate. The VCS test executable
was rebuilt and rerun after the final optional-Arc clone fix; both complete
production builds were rerun after that fix. No compiler patch, disabled
ownership check, or skipped production function was used.

The tests exercise actual native subprocesses and pipes, process-group cleanup,
filesystem storage and symlink checks, loopback TCP connections, exact numeric
JSON parsing, full-width u128 timestamps, history selection, UTF-16 stream
offsets, rename rollback order, task epochs, permission replies and cancellation.
External engines are supplied through typed test adapters where the requested
source files depend on other modules.

## Ownership regressions checked at runtime

Opening-peer cleanup now runs exactly once when a handshake fails and is disarmed
on successful handoff. Temporary strong references acquired from `Weak` are
released at scope exit, including notification, request, stderr, workspace-read,
catalog-event and idle-release paths. Tests compare actual `strong_count()`
values, check weak expiry after the final owner is dropped, and repeat reads to
detect accidental transfer out of shared state.

The implementation retains native `Drop` types and uses explicit idempotent
`defer` cleanup where this compiler does not emit a drop after optional result
extraction. Optional shared snapshots are explicitly cloned before crossing
ownership boundaries, and adapters borrow them for inspection.

Seven negative fixtures verify moved prompt fields, moving a directly borrowed
prompt, moved process commands, moved clipboard text, moved storage results, and
both modules' mandatory ownership-mode guards.

## Known compiler and integration limits

Two additional negative probes reproduce a limitation in the pinned V checker:
it accepts moving an owner after a fallible function returns a reference with an
explicit lifetime. The affected probes are the borrowed window name and the
borrowed storage-byte view. They are reported as **known compiler limitations**,
not as successful ownership rejections. Actual port call sites retain their
owners throughout borrowed use; callers must follow the same discipline.

Imported engines remain explicit dependency interfaces and named unavailable
adapters, as requested. Native subprocess supervision is implemented for POSIX;
Windows child-stdio integration reports unavailability before launching a child.
Linux binary fingerprints retain nanoseconds through `statx`; the portable
metadata fallback has V `os.stat`'s whole-second precision.

UI calls remain typed native boundaries for a V `ui2` consumer. The existing
optional `cmd/openidea` demonstration uses the real `ui2` module. Its previously
documented upstream ownership/native-library limitations are separate from the
two compiled backend modules. No browser frontend is included.

## Reproduce

```sh
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v --mode all
python3 agentmanager/tools/generate_codecs.py
```

The test driver invokes native test files directly because the pinned compiler's
generic `v test` bootstrap has unrelated ownership failures. It checks expected
negative diagnostics and reports the two known limitations separately. Logs and
machine-readable results are written under the ignored `bin/rust_ports` directory.

See [RUST_PORTS.md](RUST_PORTS.md), [OWNERSHIP.md](OWNERSHIP.md), and the module
READMEs for the implementation and dependency contracts.
