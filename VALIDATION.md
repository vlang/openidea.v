# Validation of the first source translation

Validation date: 2026-11-29.

## Pinned inputs

| Input | Revision |
| --- | --- |
| OpenIDEA source | `37e2e250e935cbf0f8db9d00535bae027d5045f3` |
| V compiler | `f8d1a90af9e56cb7b3bac851071e6b8845ef38ed` (`V 0.5.2 f8d1a90`) |
| Optional ui2 module | `066b1e95295d9d72004bf7bdf9b95d35afe9b390` |
| TypeScript parser | `5.9.3`, development dependency only |

The source checkout is shallow and contains exactly one commit. Its unchanged
`src/bindings.ts` snapshot has SHA-256
`50e99d2ea597c0e14d51f38c208779cf1261aaa314e07495658b85a39d7cca21`.

## Coverage audit — passed

The independent `scripts/audit_translation.cjs` auditor verifies source AST
declarations against actual V tokens, rather than trusting the generator's
inventory alone:

| Item | Verified count |
| --- | ---: |
| Commands | 963 |
| Commands using typed error envelopes | 894 |
| Direct commands | 69 |
| Registered typed channel parameters | 59 |
| Exported source types | 1,304 |
| Original comments, preserving order and multiplicity | 4,011 |
| Ranked source records | 100 |

Checks include exact wire command identifiers, JSON argument keys **and the V
parameter encoded for each key**, source and V signatures, error propagation,
typed versus direct result handling, channel registration, and snapshot hashes.
All 100 ranking records were also independently compared with `git ls-tree`
blob sizes and source line counts. There are 5,041 eligible upstream sources.

Reproduce the audit with `npm ci && make audit`.

## Ownership compilation

The ordinary core ownership build and executable smoke check passed:

```sh
v -ownership -o bin/check_bindings cmd/check_bindings
./bin/check_bindings
```

The executable confirms that an untranslated host command reports the explicit
missing-module error. It does not return a fabricated successful result.

The whole-surface build is also checked with unused-code elimination disabled,
so the C backend must emit and link every translated wrapper and codec:

```sh
make check-all V=/path/to/v
```

Whole-surface result: **passed**, with zero compiler diagnostics. The checked
command used `-cc gcc` and completed in approximately 204 seconds. The linked
binary ran successfully. Native symbol inspection confirmed all **963 command
methods**, **3,455 encoders**, and **3,455 decoders** in the executable, including
functions that the smoke program does not call. The generated binary and
intermediate C files are not committed.

A separate compiler probe confirmed that `-ownership` is active: consuming an
owned string and then reading it fails with `use of moved value`. The positive
counterpart borrows the original, clones deliberately, and consumes the clone.
No ownership checks are disabled and the V compiler is unmodified.

## Runtime regression tests — all 18 passed

The test executable compiled under ownership with no diagnostics and completed
with exit status 0. Reproduce with `make test V=/path/to/v`, which runs:

```sh
v -nocache -ownership -o bin/runtime_tests bindings/runtime_test.v
./bin/runtime_tests
```

The direct test-executable build is deliberate: this V revision's automatic
`v test` runner bootstrap itself reports upstream ownership errors. Compiling
the `_test.v` executable directly keeps ownership checking enabled for the actual
port and all tests, without relying on that runner bootstrap.

The suite covers:

1. Successful typed boolean replies.
2. Typed `IdeError` rejections with their original payload.
3. Arbitrary non-native rejection values, including strings.
4. Propagated native/transport failures.
5. Direct command rejections retaining their JSON payload.
6. Explicit missing-host failures.
7. Original camelCase argument keys and channel markers.
8. Explicit null command arguments.
9. Omitted, null and present object-property round trips.
10. Typed asset tuples and invalid tuple-length rejection.
11. Tagged unions and heterogeneous tuples, including input preservation after
    successful, failed and repeated decoding.
12. Enum wire spellings and invalid-discriminator rejection.
13. Arbitrary nested JSON surviving replacement of the original source value.
14. Repeated event delivery, handler replacement and unregistration.
15. Explicitly cloned owned inputs remaining usable after command invocation.
16. Asynchronous worker results and error propagation.
17. Distinct serialize/deserialize wire keys, including hyphenated keys.
18. Rejection of forbidden properties from source `?: never` constraints.

The fixtures are in-memory hosts. They do not run real IDE backend commands or
exercise modules that have not yet been translated.

## Representation choices required by ownership mode

The full build and regression tests exposed issues that a syntax-only check did
not catch. The generated code uses safe representations that work with the
pinned compiler:

- TypeScript's transparent primitive aliases are canonicalized inside generic
  result envelopes. The public aliases remain exported.
- Nullable and optional containers are concrete generated structs, with owned
  zero-or-one-element payload arrays. This avoids recursive-generic and nested
  generic clone-name problems without unsafe pointer boxes.
- JSON object decoders use explicit borrowed lookup helpers and independent
  copies. This prevents cleanup of a temporary map value from consuming the
  caller's input when a union decoder tries multiple alternatives.
- Event dispatch invokes the stored interface projection directly, preserving
  the registered endpoint across repeated deliveries.

These choices do not replace the API with untyped JSON or remove source fields.

## Optional ui2 demo

The demo uses the real native `ui2` module. `v -check cmd/openidea` passed.
Full native linking was not completed in the build environment because X11
development headers and unversioned native linker libraries were absent.
Current upstream ui2 also reports ownership errors, so the optional demo has a
separate ordinary V build target. There is no web UI, fake ui2 module, or compiler
patch that hides these limitations.

The ownership-checked bindings and runtime do not import ui2 because the selected
upstream file contains no UI implementation.
