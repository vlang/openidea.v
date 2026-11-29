# Ownership in the V translation

The `bindings`, `agentmanager`, and `pluginapi` modules require **`v -ownership`**.
Each has a module guard that rejects a build without the flag. The bindings contain
[`ownership_notd_ownership.v`](bindings/ownership_notd_ownership.v), which produces
a compile error when the ownership build option is absent. The ordinary core
build, runtime tests, and whole-surface build all enable ownership checking.

The implementation was reviewed against the
[official V ownership guide](https://github.com/vlang/v/blob/master/doc/ownership.md),
including the guide at revision
[`c23cc1e8421aef547fe555768709e7408c9e2eea`](https://github.com/vlang/v/blob/c23cc1e8421aef547fe555768709e7408c9e2eea/doc/ownership.md).
The pinned compiler remains `f8d1a90af9e56cb7b3bac851071e6b8845ef38ed`; the
owned-value, aggregate, borrowing, and cloning rules used here are supported by
that compiler and exercised by the committed contract checks.

## Concrete mapping

The first selected file, `src/bindings.ts`, is a generated API layer. It exposes Rust
data and command signatures through TypeScript, but does not contain Rust
implementation bodies or their internal lifetimes. The port preserves owned
values and borrowing at the translated native boundary.

Representative Rust command definitions were also checked in the pinned
[`crates/ide-host/src/ops/agent.rs`](https://github.com/l0ng-ai/openidea/blob/37e2e250e935cbf0f8db9d00535bae027d5045f3/crates/ide-host/src/ops/agent.rs):
`agent_archive` receives an owned task `String`, `agent_answer_question` receives
owned task/question strings and `Option<String>`, and `agent_accept_changes`
receives an owned task and `Option<Vec<String>>`. The corresponding V methods
consume owned arguments and transfer owned response values to their callers.

| Ownership contract | V representation in this port |
| --- | --- |
| Owned strings | By-value `string` arguments; `.to_owned()` creates an explicitly owned string and `.clone()` makes an independent copy |
| Owned arrays, maps and data records | Native arrays, maps and structs; ownership is inferred from their fields |
| Map insertion | Concrete private helpers borrow `mut destination` and consume each decoded key/value without another payload copy |
| Owned optional or nullable payloads | Concrete generated containers with an owned zero-or-one-element array; passing the container by value transfers the aggregate |
| Read-only access | Codecs receive `&T` or `&json2.Any`, borrowing their input |
| Stateful client access | Command methods borrow `mut client Commands`; the client is usable after the call returns |
| Retained data derived from borrowed input | Decoders explicitly copy retained strings and JSON trees; caller input remains intact |
| Returned values | V results and decoded records transfer ownership to the caller |
| Fallible owning payloads | Explicit `or { return err }` branches preserve move tracking for decoded strings, arrays and maps in the validated compiler |
| Event endpoints | Registration transfers a `Channel[T]` into the hub; dispatch borrows its stored handler and transfers the event payload to the callback |
| Scalar values | Numbers, booleans and scalar aliases remain copyable |

There is no blanket `Owned` annotation. Strings, containers and records with
owning fields already receive move checking through V's field-based ownership
inference. Forcing ownership on scalar-only values would change their semantics.

The translated interface does not return borrowed views into temporary inputs.
Consequently, it does not need to invent explicit lifetime parameters for wire
records. The additional Rust implementation ports use the guide's explicit
lifetimes and `sync.arc` where the source has shared or borrowed state.

## Rust implementation ownership

| Rust behavior | Native V implementation |
| --- | --- |
| `Arc<Task>` / `Arc<Shared>` and immutable snapshots | Real `sync.arc.Arc`; explicit `.clone()` retains shared ownership |
| Weak callbacks and workspace ownership | Real `sync.arc.Weak`; upgrade can fail once the strong owner is gone |
| Interior mutable task state | V `shared` state with `lock`/`rlock`, preserving critical-section order |
| Serialized mutable plugin registries | An `Arc` owns a capacity-one channel; each operation takes and returns the owned state |
| Borrowed strings and slices | `&string`, `&[]T`, borrowed records, and explicit lifetimes for returned window/identifier references |
| `Drop` guards | Native owned guards release opening peers, sockets, process pipes and shared native resources |
| One-shot permission replies | Native channels with cancellation and exactly one retained permission slot |
| `Result<Option<T>>` | A result containing a typed optional-value record, because the pinned compiler cannot express `!?T` |
| `Option<Option<f64>>` usage limit | `?UsageLimit` with `resets_ms ?f64`, retaining absent/unknown/known distinctions |
| Owned variants and deep clone | Native tagged variants and typed clone dispatch; no JSON roundtrip for object cloning |

The modules do not disable ownership checking or use raw pointers to bypass
the checker. Narrow platform FFI calls implement native sockets/processes;
their resource owners and control flow remain V. A borrowed reference is not
kept alive by a temporary JSON value or a freed callback owner.

Run the additional contracts with:

```sh
make rust-ownership-check V=/path/to/v
```

The positive fixtures run against the actual modules. The negative fixtures
must produce the specific expected move/borrow diagnostic, and importing either
module without `-ownership` must fail. See [RUST_PORTS.md](RUST_PORTS.md) for the
complete backend scope and native runtime validation.

### Returned-borrow checker limitation

The pinned V compiler accepts two deliberately invalid probes: moving the
window scope after `from_window` returns its borrowed name, and moving storage
bytes after `decode_entry` returns their borrowed view. Both APIs retain explicit
lifetimes. The limitation is the compiler's tracking of a returned borrow
through fallible result extraction, not a disabled check in these modules.

The test driver reports these two cases separately as known compiler
limitations and recognizes the expected rejection if a future compiler fixes
them. They are **not** counted as successful ownership rejections. The port's
runtime paths keep the original scope or byte buffer alive until all returned
views are finished. Callers must also keep those owners alive and avoid moving
or replacing them while a returned view is still in use. The positive fixtures
exercise this supported lifetime discipline.

## Ownership behavior, not just a compiler flag

Run:

```sh
make ownership-check V=/path/to/v
```

[`scripts/check_ownership.py`](scripts/check_ownership.py) compiles fixtures that
import the real bindings. It requires a positive fixture to compile **and run**,
then checks specific compiler errors for the negative fixtures. A missing module,
syntax error, or unrelated compiler failure does not count as an expected pass.

| Fixture | Required result |
| --- | --- |
| `positive.vv` | Cloning before transfer preserves the caller's value; codec borrows allow repeated access; a mutable client can be reused; decoded data survives input replacement; numeric IDs stay copyable |
| `moved_command_argument.vv` | Reusing an owned string after passing it to `agent_archive` is rejected |
| `moved_aggregate_argument.vv` | Reusing a nullable aggregate after passing it to `agent_answer_question` is rejected, including when its string originally came from a literal |
| `move_while_borrowed.vv` | Moving an owned value while a live borrow still refers to it is rejected |
| `moved_decoded_result.vv` | Reusing a decoded string after explicit error handling and transfer is rejected |
| `moved_command_result.vv` | Reusing the owned string returned by `term_default_shell` after transfer is rejected |
| `moved_decoded_array.vv` | Reusing an array after explicit error handling and transfer is rejected |
| `moved_decoded_map.vv` | Reusing a map after explicit error handling and transfer is rejected |
| `without_ownership.vv` | Importing the binding module without ownership mode is rejected |

The `.vv` extension keeps intentional compile failures out of ordinary V test
discovery. The script copies each fixture into the ignored `bin/ownership`
directory and records its diagnostic and result there.

The 20 runtime regression tests additionally exercise unchanged decoder inputs,
repeated union decoding, independent JSON copies, repeated channel delivery,
handler replacement and unregistration, asynchronous value/error transfer,
string-union and nested-map payloads surviving input replacement, and scored
union fallback.
See [`VALIDATION.md`](VALIDATION.md) for the observed results.

## Fallible owning results: supported calling pattern

Use an explicit `or` branch when receiving a string, array or map from a fallible API:

```v
decoded := bindings.decode_string_1313(&raw) or { panic(err) }
container := bindings.make_nullable_string(decoded)
// println(decoded) // Rejected: decoded was moved into container.
```

Inside a fallible function, `or { return err }` propagates the original error.
The same rule applies to `client.term_default_shell()`, string-alias decoders,
array/map decoders, and corresponding command results. Clone the returned value
before transferring it if it must remain
usable in the calling scope.

The validated V revision has a compiler limitation: receiving these owning
payloads with the `!` result-unwrapping shorthand can lose move tracking, even
when a string callee explicitly returns `.to_owned()`. The decoder already
copies borrowed input; adding another clone inside the callee does not fix this
caller-side issue. The explicit `or` form above was checked against the actual
bindings and correctly rejects use after move.

The generated decoders, direct command payload extraction, typed result helper
and channel payload extraction use this explicit error handling internally.
Union candidates use a single-attempt loop with `or { break }`, preserving the
original failed-alternative behavior. They retain a copyable winning index and
score, then decode a non-exact fallback winner once more. This avoids carrying a
moved optional candidate across loop scopes while preserving variant order,
first-candidate tie behavior and the selected data.

The contract suite retains three separate probes for the shorthand limitation
(string, array and map) and reports them separately from passing ownership
contracts. It also recognizes an upstream fix when a probe starts producing
the expected ownership error.
The relevant ownership-checker file is unchanged between the validated compiler
and the reviewed guide revision `c23cc1e8421aef547fe555768709e7408c9e2eea`.
No compiler patch or disabled ownership check is used.

## Separate ui2 build

The selected source has no UI implementation. The optional native `ui2` demo is
separate and does not import the bindings. Its previously documented upstream
ownership and native-library limitations remain in effect. The ownership guard
applies to all programs that import the translated binding module.
