# Ownership in the V translation

The `bindings`, `agentmanager`, `pluginapi`, `lspmanager`, `maven`, `pluginhost`,
`windowmanager`, `sdkapply`, `projecthost`, `withost`, `lsphost`, `pluginruntime`,
`vcscommands`, `coresettings`, `dapmanager`, `tomcatrun`, `vcsrepo`, `dbmanager`,
`vfswatch`, `vcswrite`, `sdkhost`, `sdkdiscover`, `dbconn`, `jdtls`, `dbsql`,
`gradlemodel`, `childprocess`, `languageregistry`, `runimport`, `toolregistry`,
`gitcli`, `pluginsandbox`, `javacbuild`, `javacompile`, `toolsmanager`,
`agentworktree`, `pluginsdk`, `javasdk`, `workspacesettings`, `pluginuipoints`, `agentmemory`, `dbclickhouse`, `agenthost` modules require
**`v -ownership`**.
Each has a module guard that rejects a build without the flag. The bindings contain
[`ownership_notd_ownership.v`](bindings/ownership_notd_ownership.v), which produces
a compile error when the ownership build option is absent. The ordinary core
build, runtime tests, and whole-surface build all enable ownership checking.

The implementation was reviewed against the
[official V ownership guide](https://github.com/vlang/v/blob/master/doc/ownership.md),
including the guide at revision
[`c23cc1e8421aef547fe555768709e7408c9e2eea`](https://github.com/vlang/v/blob/c23cc1e8421aef547fe555768709e7408c9e2eea/doc/ownership.md).
The current compiler revision is `675daad7e308485b49b6dee6b499df8dc628dcc0`.
Explicit lifetime parameters use `['a]` and borrowed types use `&'a T`.
The committed contract checks exercise value moves, aggregate ownership,
borrowing, and cloning.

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
| Concurrent LSP results | Native workers transfer owned results through ordered channels; retained manager and cancellation handles are explicit Arc clones |
| Maven resolver and metadata caches | Owned `Cache` values are exclusively borrowed for updates; DTO clones retain independent arrays, maps, and strings |
| Plugin actor and event ownership | The actor owns its runtime; accepted messages own their arguments and replies; event preparation runs when the serialized actor dequeues the message |
| Native window/project callbacks | Owned context interfaces retain backing state; plain callbacks borrow it and project hooks upgrade explicit Weak owners only during a call |

The modules do not disable ownership checking or use raw pointers to bypass
the checker. Narrow platform FFI calls implement native sockets/processes;
their resource owners and control flow remain V. A borrowed reference is not
kept alive by a temporary JSON value or a freed callback owner.

Native production, runtime-test and positive-fixture builds use
`-no-skip-unused`. In the pinned compiler, ordinary reachability pruning can
remove a private custom `Drop` method that generated generic `Arc` cleanup
still calls. Retaining definitions fixes that native linking problem and also
ensures the complete production surface participates in validation. It does
not disable move checking or skip destructor execution.

The project/SDK bridge retains complete owned language-server configurations.
The LSP DTO includes required environment variables, Java constraints,
TypeScript project extensions/path maps, resynchronization policy, display
name and pin metadata. A native regression checks these fields survive cloning
and that changes to nested arrays/maps in one snapshot do not alter another.

The window service owns a concrete `NativeContext`; the LSP manager owns an
Arc-backed `HookContext`. Owning data lives in those explicit fields instead
of function-value capture environments, which the pinned compiler does not
reliably destroy. Each LSP dispatch retains a context snapshot, returns the
state gate, invokes the hook, then explicitly drops the snapshot. Replacement
and clearing retain the retired context until the gate is returned, permitting
destructor re-entry. Indexed Arc drops release the interface-bearing payload
before its array storage is reset. Strict tests check owner counts after
replacement, clearing, independent snapshots and final manager/app release;
they do not compensate for leaked captures by manually decrementing a separate
owner.

Owned project handles extracted from optional lookups or weak upgrades use
explicit scoped cleanup with the pinned compiler: `mut project := ... or { ... }`
followed by `defer { project.drop() }`. The compiler otherwise omits some local
destructors after optional extraction. Host lookup snapshots, opening gates and
partial initialization use the same discipline. An outgoing handle is explicitly
cloned before its local owner is released. Consumed worker parameters retain
the native destructor that generated-C inspection confirmed already exists.
Lifecycle regressions check reuse, close, failed creation, watcher release and
expired weak handles in addition to callback strong counts.

Run the additional contracts with:

```sh
make rust-ownership-check V=/path/to/v
```

The positive fixtures run against the actual modules. The negative fixtures
must produce the specific expected move/borrow diagnostic, and importing any
translated module without `-ownership` must fail. See [RUST_PORTS.md](RUST_PORTS.md) for the
complete backend scope and native runtime validation.

The rank 4–6 fixtures exercise independently cloned LSP configurations,
shared manager and cancellation handles, repeatedly borrowed Maven XML inputs,
deep Maven-model clones, and plugin-host shared ownership. Their required
negative cases exercise actual owning entry points, including the LSP root,
Maven parsed result, and plugin directory, as well as every module guard.

The rank 7–9 fixtures additionally check launch snapshots, SDK configuration
clones and shared project/host ownership. Required negative cases transfer an
owned window launch, SDK run command and host configuration path, then verify
that reuse is rejected. Every new module has its own missing-ownership guard.

The new ports add contracts for owned host callback contexts, shared cancellation and resource-table owners; owned request workers, explicit service contexts and project/host handles; explicit engine contexts, component/store lifetimes and shared live WIT state.
Each has positive runtime fixtures, exact moved-value rejections and a missing-ownership
guard. Callback backing owners are stored explicitly so their release does not
depend on the pinned compiler destroying an owning closure capture.

The LSP port uses owned result channels instead of arrays of `thread T` for
owning result types: the pinned compiler emits invalid cleanup code for that
thread-array form. Ordered channels preserve the source's result order and
parallel work. Maven's JDK-range matcher keeps its owned bound strings at one
function scope to avoid the compiler emitting duplicate cleanup on a nested
early return. Neither workaround disables ownership checking or changes the
compiler. Runtime gates reject allocator double-free diagnostics even when an
executable otherwise exits successfully.

The same compiler loses return-ownership inference for some arrays populated
only inside loops. The Maven effective-POM parsers therefore share a private
implementation and each public entry point returns one explicit `.clone()` of
its result. This adds one output copy and establishes the owned API boundary;
the repository-aware and ordinary parser both reject reuse after transfer in
separate negative fixtures. The original failing move probe remains in the
suite, so the workaround is checked against the behavior that exposed the gap.

Custom `Drop` methods perform their own owning-field cleanup: this compiler does
not automatically traverse fields afterward. Cancellation tokens release their
atomic flag and reset the original ancestor array, which emits destruction of
the retained owners. Their cloning and cancellation checks use indexed borrowed
access, avoiding extra loop-variable Atomic copies. The native integration test
keeps descendant and cloned tokens valid after intermediate owners are dropped.

The plugin actor stores its optional owning delivery as a zero-or-one-element
array and borrows the indexed element. A diagnostic sanitizer run traced the
compiler's borrowed optional/custom-`Drop` lowering to a shallow temporary that
was destroyed while the job still retained the same owners. The array preserves
the optional contract without that temporary. `Arc[BatchTicket]` retains pending
work through explicit handoffs, and actor shutdown skips joining its own worker,
matching the Rust dependency's final-owner behavior.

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

## Ranks 13–15 ownership contracts

The completed modules at ranks 13, 14, 15 have independent positive runtime fixtures,
specific moved-value rejection fixtures and a missing-ownership guard. The shared
driver rejects unrelated compiler errors as evidence of an expected rejection.
Their module READMEs describe owned snapshots, explicit dependency contexts and
resource lifetimes. These contracts run against the actual translated modules
with the same pinned compiler and full-definition build flags.

Owning map-entry arrays are cloned through explicit borrowed access. The pinned
compiler can otherwise destroy an aliased source array when an inline map lookup
with an `or` fallback is immediately cloned. The native repeated-read regressions
check retained data and reject duplicate cleanup; the compiler and ownership
checks remain unmodified.

## Tomcat deployment ownership

The rank 16 `tomcatrun` port borrows source paths and configuration inputs and
returns independently owned records. `prepare` takes an exclusive mutable
configuration borrow. XML slices, installation records, archive entries and
deployment metadata are copied into owned values before the underlying input
or archive is released. `NativeZip` implements `Drop` and closes its native
reader exactly once on success and error paths.

The `tomcatrun_positive` fixture verifies independent configuration copies and
borrowed path inputs. `tomcatrun_moved_config` rejects reuse after transfer and
`tomcatrun_without_ownership` requires the module guard. Deployment tests check
runtime/source isolation and repeated archive/XML operations; native builds
retain every definition with `-no-skip-unused`.

## Repository facade ownership

The rank 19 `vcsrepo` port retains repository state and dependency context with
`sync.arc.Arc`. Repository clones share configuration and signature caches;
public paths, content and metadata are owned snapshots. Callbacks borrow the
retained context for each invocation. Signature verification runs outside the
state gate and checks the cache generation before publishing its result.

Execution and opening-executable scopes use per-thread state with owned guards
that restore the preceding scope on returns and errors. Nested execution scopes
retain the outer executable and can only restrict permission. Stash guards own
their operating-system lock and hold it through the operation; linked worktrees
share the persistent lock in their common Git directory.

The `vcsrepo_positive` fixture drops the initial repository owner and uses its
remaining clone. `vcsrepo_moved_root` requires rejection of root-string reuse
after transfer, and `vcsrepo_without_ownership` requires the module guard.
Runtime regressions cover nested/fallible scope restoration, stale signature
publication, repeated repository queries and shared worktree locking.

## Database manager ownership

The rank 20 `dbmanager` port owns shared manager and pool state through
`sync.arc.Arc`. Its dependency context remains alive for callbacks, published
pools, watchers and the ordered history worker. Final manager release drains
queued history before releasing that context. Retired pools are dropped outside
the manager's state gate; a connection opened from invalidated source settings
cannot be published afterward.

Keep-alive workers retain `Weak` pool owners between ticks and release each
temporary upgrade before waiting again. Held query connections have an explicit
release path, and cancellation discards the connection before reporting the
cancelled result. Console identities and source snapshots own their strings and
containers instead of retaining temporary input views.

The `dbmanager_positive` fixture checks independent source/console snapshots and
shared manager lifetime. The `dbmanager_moved_sources` fixture requires rejection
of source-list reuse after transfer; `dbmanager_without_ownership` requires the
module's ownership-mode diagnostic. Runtime tests also check final callback-owner
release, weak keep-alive lifetime, ordered history and concurrent invalidation.

## Build plan ownership

The rank 28 `javacompile` port gives plans, steps, messages and launch results
owned strings and collections. Models, parser factories, event sinks and
paths are borrowed for each operation. A step retains its project action in an
explicit Arc; cloned plans preserve that owner until the final plan releases
it. Native processes close pipes and release child resources on completion,
error or cancellation. Cancellation clones retain the existing `javacbuild`
shared atomic owner.

Maven traversal uses stable indices into the caller's live model instead of
references extracted from temporary optional values. Returned narrowed steps
are explicitly cloned before their temporary result is destroyed. Borrowed
wire and diagnostic options clone their string payloads inline. Owning strings
in workfile parsing, Maven selection and progress parsing have explicit single
scopes, avoiding duplicate cleanup from nested early returns in the pinned
compiler without disabling ownership checks.

The positive fixture consumes a cloned plan and retains its original nested
arguments, then checks shared cancellation. The moved-plan fixture requires
the specific `plan.title` diagnostic; the import-only fixture requires the
missing-ownership guard. Runtime tests additionally verify action-owner
release, exactly-once process close and repeated borrowed serialization.

## Managed tool ownership

The rank 31 `toolsmanager` port retains its explicit host context with
`sync.arc.Arc`. Tool configurations and returned information own their strings,
arrays and maps; native callbacks borrow request arguments and sinks for the
duration of each operation. A shared install slot owns its cancellation token,
serialized listener state and completed result. Joined callers receive cloned
outcomes, and only the matching owner can remove its slot from the registry.
Exclusive guards release busy names on both success and failure.

Typed event packets distinguish a real empty output line from a closed V
channel's default receive value. Draining a completed slot reads buffered
packets directly because the pinned compiler's nonblocking select skips closed
channels. This preserves the source's ordered delivery without weakening
ownership checks. ToolInfo's JSON writer encodes its typed fields directly to
avoid an invalid array-in-sum return generated by the pinned compiler.

Optional string snapshots clone their borrowed payloads inline. A helper taking
an owning option by value caused the pinned compiler to free the original
payload. Checksum acquisition keeps owning strings in one function scope to
avoid duplicate cleanup on nested early returns. Extracting a shared install
slot explicitly clones its Arc: a direct partial move left generated cleanup
attached to the original parent field. Native sanitizer regressions exercise
these paths with the unmodified compiler and ordinary destructor execution.

The `toolsmanager_positive` fixture checks independent tool snapshots and shared
cancellation-token lifetime. `toolsmanager_moved_info` requires the moved `info.name`
diagnostic, and `toolsmanager_without_ownership` requires the module guard.
Wire regressions also serialize the same borrowed information repeatedly and
check that its nested arrays and optional strings remain intact.

## Worktree and rollback ownership

The rank 33 `agentworktree` service consumes its retained callback context.
Callbacks borrow that context, repository handles, paths and snapshots for
each call and return owned data. Task constructors consume their root and
revision inputs. Task paths returned to callers are independent snapshots;
turn records, change lists and restore plans own their strings, bytes, arrays
and maps. Wide timestamps are scalar limbs, preserving all source bits without
an owning numeric wrapper or floating-point conversion.

Restore planning collects and validates every required content copy before
the separate write phase. The resulting owned plan survives the read scopes,
and applying it removes old names before writing replacements. Native
filesystem helpers copy canonical paths into owned V strings and close/free
their OS resources on every reviewed exit. Windows file-lock tests transfer
one owning Drop resource to the release worker.

The positive ownership fixture checks consuming construction, independent
snapshot clones and exact wide-stamp persistence. Negative fixtures require
the moved `root` diagnostic and missing-ownership guard. The runtime suite
checks shared saved copies, complete restore preflights and native resource
handling under ownership and AddressSanitizer.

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

## Filesystem watcher ownership

Rank 21's `vfswatch.Watcher` uniquely owns its joined worker. Shared state and
filter identities use `Arc`, while a capacity-one channel transfers each mutable
state owner. An independent stop signal remains available during tree traversal.
Destruction signals shutdown, wakes and joins the worker, then closes backend
resources and releases state. No callback runs after destruction returns.

The event queue owns its paths and preserves independent delivery snapshots.
Callbacks borrow their owned context and run after the state gate is returned,
allowing read-only watcher queries during delivery. A callback must not drop the
watcher whose worker is executing it, because that would try to join itself.
Negative fixtures reject reading a consumed path and importing without ownership
checking. Runtime regressions cover final callback-owner release, startup failure
and shutdown during traversal.

## Repository write ownership

Rank 22's `vcswrite.Repo` owns the repository facade and an `Arc[Services]`.
Native operations borrow that writer and their input records; returned branch
receipts, reports and text own their storage. The facade factory retains its
service context across temporary writer adapters until the final repository
owner is released. Providers using `gitcli` retain the writer's execution scope
through the complete CLI operation.

Temporary-index and stash-lock guards have idempotent cleanup on both success
and error. Cached fetch errors retain explicit string owners, allowing several
branch results to reuse the same remote failure safely. Runtime checks exercise
service lifetime, independent error/result storage and cleanup paths. The moved
repository fixture rejects access after transfer into `new_writer`; the separate
guard rejects importing without ownership checking.

## Plugin SDK host ownership

Rank 24's `sdkhost.Client` owns an `Arc` of its typed host API and explicit
callback context. Resource wrappers uniquely own their host IDs and retain the
client until release. `Invocation` borrows both the client and its call token.
Command builders consume their command, while ordinary API calls borrow input
records and copy any retained fields. Consuming `ResponseStream.events()`
transfers the response into the SSE reader. Cross-client project arguments are
rejected before host calls.

The runtime contracts check resource release, final context destruction,
independent conversions, selection retries and stream transfer. The negative
fixtures reject command reuse after a consuming builder and importing the module
without ownership mode. Native source support keeps the SSE last-event ID in an
owned optional-value record, avoiding a mutable optional extraction that consumed
the retained parser state in the pinned compiler.

## Database connections and execution ownership

`dbconn` retains backend services in an explicit Arc owner shared by pools
and checked-out connections. A serialized pool state owns idle physical
connections; each held value owns its checkout until it returns, releases or
discards it. Driver and engine resource identities remain tied to the retained
context. Row cells preserve SQL NULL separately from an owned empty string.
Cancellation tokens share their cancellation flag and propagate a single
absolute deadline through workspace reads; cleanup uses its own bounded
context. Native regressions exercise checkout/release, cancellation ordering,
context restoration and failed-rollback disposal. Positive and negative
fixtures verify owned input transfer and the required ownership build mode.

## Java language server extensions

`jdtls` retains its host context and serialized coordination state in an
Arc-owned manager. Startup and notification workers use explicit strong or
weak owners according to their lifetime. Settings, server snapshots, classpaths
and diagnostics own their strings and collections. Cancellable waits stop the
caller without cancelling shared server startup. The external-build guard
retains the manager and server identity until it restores current settings
and releases the host's shared build lock. Native regressions cover failed
preparation, restoration and repeated explicit cleanup; fixtures verify a
transferred project root cannot be reused and ownership mode is required.

## SDK discovery

`sdkdiscover` owns returned SDK records, paths and optional strings.
Discovery borrows caller inputs; cloning a returned record creates independent
owned fields. Parallel probes transfer owned jobs and results through bounded
channels, while the native process owner closes its handles and reaps children
on success, failure and timeout. Imported registry functions receive typed
arguments and must return owned results. The positive fixture exercises
borrowing and independent SDK clones; negative fixtures reject reuse of a
transferred SDK and importing the module without ownership mode.

## Java SDK registry ownership

`javasdk.Java` retains an application-scoped `Arc` owner. Five capacity-one
channels hold the source's independently locked probe, discovery, added-root,
download-root and bundle caches. Cloning a handle retains shared state; returned
JDK arrays and strings are independent owned snapshots. The process probe releases
the cache lock before execution and reacquires it only to publish metadata and
the result. Final destruction drains the owners before closing their channels.

The JDTLS configuration method consumes optional project/server JDK snapshots
and the optional Lombok path. Callers retaining those values pass clones;
ordinary path and configuration inputs use immutable borrows. Native ZIP owners
close their archive and file exactly once, including failed name decoding and
manifest reads. The embedded JAR assets are immutable and copied only when
published to the application data directory.

The positive fixture exercises retained registry handles and explicit JDK
cloning. The negatives require a moved `jdk.home` diagnostic and rejection of a
build without ownership. Production builds also retain private generic payload
destructors with `-no-skip-unused`. See [`javasdk/README.md`](javasdk/README.md).

## Plugin SDK component ownership

Rank 39's `pluginsdk.Component[T]` uniquely owns its lazy plugin slot. Exclusive
mutable borrows serialize dispatch, and a reentrancy check detects a second
mutable call. The factory runs only when the slot is empty. Failed activation
retains the instance; deactivation calls the hook, drops the plugin and permits
later recreation. Separate components have independent instances.

Host invocations borrow their client and invocation token for the call. SDK
records own their nested strings, arrays, options and variants; explicit clones
make retained conversions independent. Language-feature adapters receive the
same mutable `T`, so their state stays in the component owner. The native tests
exercise plugin destruction, repeated lifecycles, error retention, invocation
borrows and all optional dispatch groups. The negative fixtures require a moved
`Context.plugin_id` rejection and the explicit ownership-mode import guard.

## Separate ui2 build

Widget rendering is outside the translated backend modules. Rank 7's project
and auxiliary-window logic uses typed native ui2 application-host services;
its WebView2/WKWebView-specific functions are explicitly excluded and audited
separately. The pinned ui2 module provides main-window APIs, while a labeled
multi-window application registry remains an explicit native integration
dependency.

The optional native `ui2` demo is separate and does not import the bindings.
Its previously documented upstream ownership and native-library limitations
remain in effect. These do not disable ownership checking in any of the translated modules or authorize introducing a browser UI.

## Workspace settings ownership (rank 35)

`workspacesettings` requires `-ownership` and exposes explicitly owned results and borrowed inputs. Its native production and test builds retain all definitions with `-no-skip-unused`. The module's positive fixture exercises the public API, while negative fixtures check moved-value diagnostics and rejection when the ownership flag is absent.

The specific data and resource lifetimes are documented in [workspacesettings/README.md](workspacesettings/README.md). The validation driver accepts only the expected ownership diagnostics, not unrelated compilation errors.

## Plugin UI declarations ownership (rank 40)

`pluginuipoints` requires `-ownership` and exposes explicitly owned results and borrowed inputs. Its native production and test builds retain all definitions with `-no-skip-unused`. The module's positive fixture exercises the public API, while negative fixtures check moved-value diagnostics and rejection when the ownership flag is absent.

The specific data and resource lifetimes are documented in [pluginuipoints/README.md](pluginuipoints/README.md). The validation driver accepts only the expected ownership diagnostics, not unrelated compilation errors.

## Agent memory ownership (rank 41)

`agentmemory` requires `-ownership` and exposes explicitly owned results and borrowed inputs. Its native production and test builds retain all definitions with `-no-skip-unused`. The module's positive fixture exercises the public API, while negative fixtures check moved-value diagnostics and rejection when the ownership flag is absent.

The specific data and resource lifetimes are documented in [agentmemory/README.md](agentmemory/README.md). The validation driver accepts only the expected ownership diagnostics, not unrelated compilation errors.

## ClickHouse database transport ownership (rank 42)

`dbclickhouse` requires `-ownership` and exposes explicitly owned results and borrowed inputs. Its native production and test builds retain all definitions with `-no-skip-unused`. The module's positive fixture exercises the public API, while negative fixtures check moved-value diagnostics and rejection when the ownership flag is absent.

The specific data and resource lifetimes are documented in [dbclickhouse/README.md](dbclickhouse/README.md). The validation driver accepts only the expected ownership diagnostics, not unrelated compilation errors.

## Agent host operations ownership (rank 43)

`agenthost` requires `-ownership` and exposes explicitly owned results and borrowed inputs. Its native production and test builds retain all definitions with `-no-skip-unused`. The module's positive fixture exercises the public API, while negative fixtures check moved-value diagnostics and rejection when the ownership flag is absent.

The specific data and resource lifetimes are documented in [agenthost/README.md](agenthost/README.md). The validation driver accepts only the expected ownership diagnostics, not unrelated compilation errors.
