# Rust implementation translations

## Sources and scope

The source inventory retains the baseline used for the first port:
[`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`](https://github.com/l0ng-ai/openidea/commit/37e2e250e935cbf0f8db9d00535bae027d5045f3).
The ranking and exclusion rules in `top100.txt` and `source.json` are unchanged.
For ranks 4–6, a fresh `git clone --depth 1` fetched
[`c0b5789dd6215e4fab9c0118f8ea5438d52417d8`](https://github.com/l0ng-ai/openidea/commit/c0b5789dd6215e4fab9c0118f8ea5438d52417d8).
All three selected files are byte-identical to the recorded ranking baseline.
Ranks 7–9 continue from that shallow source checkout and retain the same exact
ranking baseline. SDK apply and project lifecycle are byte-identical to its
current commit; `src-tauri/src/windows.rs` has changed upstream, so its port
uses the recorded 159,712-byte, 3,761-line baseline instead of silently changing
the source being translated.

| Rank | Upstream source | Bytes | Lines | Native module |
| --- | --- | ---: | ---: | --- |
| 2 | `crates/ide-agent/src/lib.rs` | 290,104 | 6,716 | `agentmanager` |
| 3 | `crates/ide-host/src/plugins/api.rs` | 252,503 | 5,788 | `pluginapi` |
| 4 | `crates/ide-lsp/src/lib.rs` | 212,297 | 4,788 | `lspmanager` |
| 5 | `crates/ide-build/src/maven.rs` | 198,141 | 4,518 | `maven` |
| 6 | `crates/ide-host/src/plugins/mod.rs` | 170,331 | 4,027 | `pluginhost` |
| 7 | `src-tauri/src/windows.rs` | 159,712 | 3,761 | `windowmanager` |
| 8 | `crates/ide-sdk/src/apply.rs` | 158,693 | 3,291 | `sdkapply` |
| 9 | `crates/ide-host/src/project.rs` | 143,150 | 3,044 | `projecthost` |
| 10 | `crates/ide-plugin/src/wit_host.rs` | 140,911 | 3,454 | `withost` |
| 11 | `crates/ide-host/src/ops/lsp.rs` | 136,988 | 3,330 | `lsphost` |
| 12 | `crates/ide-plugin/src/runtime.rs` | 136,203 | 3,154 | `pluginruntime` |
| 13 | `crates/ide-host/src/ops/vcs/commands.rs` | 123,955 | 3,450 | `vcscommands` |
| 14 | `crates/ide-core/src/settings.rs` | 120,074 | 2,792 | `coresettings` |
| 15 | `crates/ide-dap/src/lib.rs` | 114,616 | 2,618 | `dapmanager` |
| 16 | `crates/ide-run/src/tomcat.rs` | 113,839 | 2,420 | `tomcatrun` |
| 19 | `crates/ide-vcs/src/lib.rs` | 111,110 | 2,723 | `vcsrepo` |
| 20 | `crates/ide-db/src/lib.rs` | 109,734 | 2,527 | `dbmanager` |
| 21 | `crates/ide-vfs/src/watch.rs` | 109,640 | 2,347 | `vfswatch` |
| 22 | `crates/ide-vcs/src/write.rs` | 108,916 | 2,622 | `vcswrite` |
| 24 | `sdk/rust/openidea-plugin/src/host.rs` | 98,150 | 2,424 | `sdkhost` |
| 25 | `crates/ide-sdk/src/discover.rs` | 93,390 | 2,103 | `sdkdiscover` |
| 26 | `crates/ide-db/src/conn.rs` | 92,295 | 2,202 | `dbconn` |
| 27 | `crates/ide-lsp/src/jdtls.rs` | 91,685 | 1,941 | `jdtls` |
| 28 | `crates/ide-build/src/compile/mod.rs` | 91,422 | 2,165 | `javacompile` |
| 31 | `crates/ide-tools/src/lib.rs` | 87,914 | 1,981 | `toolsmanager` |
| 33 | `crates/ide-agent/src/worktree.rs` | 87,285 | 1,947 | `agentworktree` |
| 34 | `crates/ide-sdk/src/java.rs` | 87,182 | 1,870 | `javasdk` |
| 35 | `crates/ide-workspace/src/settings.rs` | 85,061 | 1,789 | `workspacesettings` |
| 36 | `crates/ide-db/src/sql.rs` | 84,912 | 1,568 | `dbsql` |
| 39 | `sdk/rust/openidea-plugin/src/lib.rs` | 83,459 | 1,836 | `pluginsdk` |
| 40 | `crates/ide-host/src/plugins/ui_points.rs` | 81,973 | 1,878 | `pluginuipoints` |
| 41 | `crates/ide-agent/src/memory.rs` | 81,948 | 2,039 | `agentmemory` |
| 42 | `crates/ide-db/src/clickhouse.rs` | 81,004 | 1,741 | `dbclickhouse` |
| 43 | `crates/ide-host/src/ops/agent.rs` | 80,737 | 2,070 | `agenthost` |
| 57 | `crates/ide-lsp/src/convert.rs` | 72,606 | 1,746 | `lspmanager` |
| 60 | `crates/ide-build/src/gradle.rs` | 71,467 | 1,751 | `gradlemodel` |
| 65 | `crates/ide-core/src/process.rs` | 69,109 | 1,561 | `childprocess` |
| 67 | `crates/ide-language/src/registry.rs` | 68,963 | 1,525 | `languageregistry` |
| 69 | `crates/ide-agent/src/skills.rs` | 68,395 | 1,520 | `agentmanager` |
| 75 | `crates/ide-run/src/import/jetbrains.rs` | 66,105 | 1,414 | `runimport` |
| 80 | `crates/ide-tools/src/registry.rs` | 63,271 | 1,598 | `toolregistry` |
| 87 | `crates/ide-lsp/src/server.rs` | 59,267 | 1,442 | `lspmanager` |
| 89 | `crates/ide-vcs/src/cli.rs` | 57,295 | 1,445 | `gitcli` |
| 94 | `crates/ide-plugin/src/sandbox.rs` | 55,716 | 1,205 | `pluginsandbox` |
| 97 | `crates/ide-build/src/compile/single.rs` | 54,988 | 1,107 | `javacbuild` |

Ranks 10 and later use the exact recorded baseline checkout.
Only completed ports listed above are registered in the audit and build driver.

Exact source snapshots are committed under `reference/` and identified by
path and SHA-256 in `rust_ports.json`. The implementation is V; these Rust files
are provenance for review and do not participate in the build.

## Agent skills

Rank 69 shares `agentmanager`'s skill records, policy hooks and protocol
delivery types. The default manager discovers skills in workspace, profile
and plugin directories, applies trust and policy precedence, and filters the
command menu. Session staging publishes provider-specific trees for Claude,
Copilot and Codex. Failed staging retains the previous publication.

The `agentmanager` build and runtime suite cover both ranks 2 and 69. Rank 69
has its own source inventory and mapping. [Rank 69 mapping](agentmanager/agentskills_translation.json)

## Language server conversions

Rank 57 shares `lspmanager` with rank 4. The manager converts protocol replies
into IDE coordinates and records, using the document snapshot, other open
documents, or text read from disk. Completion defaults and resolve requests
round-trip through the native conversion. Workspace edits retain document
versions, operation order and non-overlapping changes from additional servers.

[Rank 57 mapping](lspmanager/lspconvert_translation.json)

## Language server state

Rank 87 shares `lspmanager` with ranks 4 and 57. Startup, readiness, retirement
and crash backoff use the current generation of each server. A stable run resets
the crash budget, and expired builds wait for a manual restart. Progress and
retired diagnostics are delivered in order even if the event sink reenters
the manager.

The manager tracks pushed and pulled diagnostics in server coordinates and
publishes UTF-16 locations to the IDE. Transient documents can receive a private
diagnostic snapshot.

[Rank 87 mapping](lspmanager/lspserver_translation.json)

## JetBrains run configurations

`runimport.jetbrains_files` discovers shared and workspace run files in
precedence order. `runimport.jetbrains_entries` converts each source configuration
and returns either the launch settings or the skip reason. The conversion covers
Python, Django, JavaScript, JVM, Go, Flutter, Dockerfile, shell, and compound
configurations. It borrows the project root and environment and returns owned
entries.

The caller receives entries before IDs, duplicate names, and compound members
are resolved. Those operations belong to the upstream import coordinator.
[Rank 75 mapping](runimport/translation.json)

## Git command runner

`gitcli` selects the configured or detected Git executable, prepares its
environment and defaults repository calls to restricted execution. It exposes
bounded and unbounded binary capture, cancellation, line streaming, index
lock retries, path batching, and index write tracking. The existing VCS
version command uses the shared detector and runner.

Nonempty binary input is written to a private per-invocation file and removed
after execution. The process pump drains both output streams independently.
Git arguments and captured output own their storage, and repository settings
are borrowed for each invocation.

## Tomcat installations and deployments

`tomcatrun` translates rank 16's Tomcat/TomEE discovery, IntelliJ server and
library imports, version and port parsing, isolated runtime preparation, XML
patching, WAR deployment and incremental output synchronization. Runtime paths
are derived from configuration identities and reject overlap with source homes
or custom bases, including resolved symlink ancestors. Preparation preserves
artifact identity metadata and the source installation while configuring the
private runtime and its startup/shutdown commands.

The selected file's 86 functions, seven non-module declarations and 80 comments
are mapped and preserved. There are no unavailable selected-source bodies or
imported engine placeholders. The native ZIP reader owns and closes the pinned
V distribution's archive codec; deployment, enclosure, XML and launch policy
remain V. Archive compatibility includes stored/deflated ZIP64 entries and the
pinned Rust reader's filename decoding and path rules.

Resource-only synchronization preserves classes and libraries, including stale
entries, while ordinary updates remove obsolete files. WAR freshness includes
module dependencies, build files and custom web roots, with subsecond native
timestamps. Installation/context character classification uses the same Rust
Unicode table and provenance as the existing LSP host. The module README
documents ownership, archive compatibility and platform-specific validation.

## Repository facade

`vcsrepo` translates rank 19's repository configuration, execution scopes,
content and conflict assembly, log-detail batching, signature caching, patch
guards, branch outcomes, stash locking and pull coordination. It reuses `gitcli`
for native Git commands, including repository discovery, index/revision data,
signature verification and reference queries. Full branch references are
shortened structurally, so a same-named tag cannot change the checked-out branch
identity. Query output follows Rust's lossy UTF-8 conversion.

The selected file's 179 functions, 76 non-module declarations and 416 comments
are mapped and preserved. Its 104 imported primitive boundaries remain explicit
typed adapters for unselected sibling engines. These include write/status/
history operations and exact Histogram/partial-patch algorithms. Missing
operations fail explicitly; the native index reader queries current disk state
and exposes a separate callback for the upstream disposable log cache.

Signature batching retains caller order and duplicates while verifying each
uncached signed object once. Cache generation prevents invalidated in-flight
results from being republished. Pull restores preserved work on both success
and failure, retaining the original typed operation error if restoration also
fails. The module README documents execution permissions, callback ownership,
encoding and remaining IDE integration boundaries.

## Database manager

`dbmanager` translates rank 20's source and credential lifecycle, database and
catalog metadata conversion, query routing, cursor paging, manual transactions,
console identity checks, statement history, and table editing. It reuses the
native `dbsql` module for SQL construction. Source changes invalidate an opening
connection before its old settings can be published, and the history recorder
uses an ordered, unbounded native queue with project-scoped storage identities.

The selected file's 103 functions, 28 non-module declarations and 179 comments
are mapped and preserved. Drivers, source-file storage, credential vaults, SSH,
tunnel approval, watchers and other sibling engines have 70 explicit typed
primitive interfaces. The default manager reports unavailable services; a host
must supply these adapters to open a real database connection. The regression
fixtures exercise the manager's sequencing and data transformations, including
failure and cancellation paths, without claiming live driver integration.

See [`dbmanager/README.md`](dbmanager/README.md) for callback resource contracts,
scope identities and validation commands.

## Filesystem watcher

`vfswatch` translates rank 21's event queue, debounce worker, filtering and
directory registration. Distinct transitions retain their arrival order, and
the 100 ms quiet window is bounded by a 1,000 ms maximum delay. Native Linux
inotify and portable polling feed the same source-local decisions. Watch-limit
exhaustion replaces the native tree with polling while retaining queued changes.

All 102 functions, 20 non-module declarations and 246 comments are mapped and
preserved. Seven typed callbacks supply the actual imported exclusion, ignore
cache, repository identity, directory listing and atomic-temp primitives.
The test matcher is only a fixture. Native macOS and Windows notification
adapters remain unavailable, with an explicit reason and polling fallback.

The unique watcher joins its worker on destruction. A separate stop signal can
interrupt tree registration while it owns the state gate; callback contexts
remain alive until worker shutdown completes. See
[`vfswatch/README.md`](vfswatch/README.md) for backend and callback contracts.

## Repository writes

`vcswrite` translates rank 22's index, commit, partial-selection, blame, branch,
merge/rebase, stash, push and linked-worktree write coordination. Native logic
retains literal pathspecs, temporary-index isolation, expected-tip receipts,
reviewed push leases, original error precedence and cancellation behavior.
All 106 functions, nine non-module declarations and 124 comments are mapped
and preserved.

The writer owns a `vcsrepo.Repo` and an `Arc` of typed services. Nineteen genuine
imported boundaries cover Histogram and partial-patch algorithms, preservation,
commit rewrite, blame parsing, stash identity, push reporting and the in-process
configuration snapshot. Missing providers fail explicitly. The snapshot callback
preserves ignore-revision lookup's no-subprocess contract; other repository
queries can use the existing scoped Git CLI where Rust used Gitoxide.

`vcswrite.dependencies(services)` connects native non-encoding write operations
to the existing repository facade. Encoding-sensitive operations use
`new_writer` and the full `vcswrite.TextEncoding` contract, which distinguishes
raw decoding, display conversion and BOM handling. The older facade codec lacks
those fields, so its encoding-sensitive callbacks retain their explicit
unavailable defaults. See [`vcswrite/README.md`](vcswrite/README.md) for the exact
factory coverage and integration contracts.

## Plugin SDK host API

`sdkhost` translates rank 24's plugin-facing SDK facade. Its explicit client
owns a typed host context; resource handles retain that client, and invocation
handles borrow their client and call token. Native conversions retain complete
SDK fields, ordered headers and optional values. Editor selection transforms
keep the original selections and retry once against a fresh document version.
Settings retain the source's boolean, string and floating-point parsing.

All 352 functions, 25 non-module declarations and 375 comments are mapped and
preserved. The 159 generated WIT imports and resource-release operation are
explicit typed host adapters. Their absent implementations fail explicitly;
capability checks and actual IDE effects remain the supplied host's responsibility.
Native support for the imported event, text and SSE helpers preserves the SDK's
data conversions and consuming response-stream transfer. These support routines
do not register another ranked source as a completed port.

See [`sdkhost/README.md`](sdkhost/README.md) for the API, adapter contracts,
ownership rules and observed validation.

## Database connections and execution

`dbconn` translates rank 26's connection setup, pooling and statement
execution. Native logic retains PostgreSQL read-only startup/TLS fallback,
MySQL TLS and legacy EOF retry order, SQL Server connection/error policies,
source properties and session initialization, paged stream draining, SQL NULL
and binary/text conversion, UTF-16 cell limits and FNV-1a truncation hashes.
Held connections track schema and transaction state, restore their defaults,
and discard unusable physical connections after cancellation or rollback
failure. Oracle pool acquisition preserves the driver's session context.

The selected code coordinates typed native driver primitives and explicit
interfaces to the unselected database engines, startup-script splitter,
PostgreSQL protected-transaction policy and workspace reader. These imports
are not replaced by successful synthetic queries. Callbacks receive the
retained backend context and applicable cancellation/deadline contracts.
A workspace read shares one total time budget across its operations. See
[`dbconn/README.md`](dbconn/README.md) for adapter obligations, native coverage
and live-driver integration limits.

## Java language server extensions

`jdtls` translates rank 27's Java language-server extensions. Native
configuration logic merges source roots, compiler output, project libraries,
source attachments and web-facet libraries while protecting project-owned
Eclipse settings. It preserves startup/import waits, build commands, generated
source refresh, runtime/test classpaths, JDK lookup, launch diagnostic scoping,
missing-output rebuild decisions, archive class lookup and Java debug setup.
The external-build owner suspends autobuild under the shared build lock and
restores current settings when released, including preparation failures.

The typed `Host` contract supplies the existing manager/server state, RPC
transport, shared locks, events and imported generated-source, virtual-document
and reserved-name services. Default required operations return unavailable.
Native tests use deterministic host adapters and real temporary filesystem
layouts; they do not establish interoperability with a live JDTLS JVM. See
[`jdtls/README.md`](jdtls/README.md) for host obligations and the source mapping.

## SDK discovery

`sdkdiscover` translates rank 25's installed interpreter and toolchain discovery.
It preserves project virtualenv and pinned-install preference, Pipenv path hashes,
Hatch project/environment naming, Conda registry and executable selection,
Poetry and uv locations, native version probes, and stable version ordering.
The native process adapter uses argv, drains both output pipes, applies the
source probe budgets and kills/reaps timed-out children. Ordered workers retain
source candidate order before sorting or deduplication.

Version-manager and pin registries, Java installation registries, Ruby/Flutter
discovery and native TypeScript identification remain explicit imported
service contracts. Their defaults report an unavailable adapter instead of
quietly presenting an incomplete discovery result as an empty installation
list. Source-local filesystem, naming and version-query functions can be used
independently. See [`sdkdiscover/README.md`](sdkdiscover/README.md) for the
API, platform-specific behavior and exact mappings.

## Build planning and execution

`javacompile` translates rank 28's build planner and runner. It selects the
source's Maven, Gradle, .NET, Cargo, Go, TypeScript and CMake routes; retains
linked-project and module scope; validates Go workspace members; and preserves
Maven reactor selection, launch dependencies and output-directory ordering.
Existing `maven`, `gradlemodel`, `javacbuild` and `childprocess` modules supply
their already-translated types and primitives.

Execution preserves action and command ordering, streamed output and progress,
parser suppression/replacement, final flush, cancellation and failed-build
summaries. Diagnostic identity uses path, range and text. Native coordinate
conversion handles byte, Unicode-scalar and UTF-16 columns, including non-BMP
text and positions beyond the end of a line. Xcode diagnostics deduplicate
architecture/retry output and stop parsing after the build result.

All 81 functions, 13 non-module declarations and 113 comments are mapped and
preserved. Four explicit interfaces cover the unselected output parser,
incremental Maven narrowing, project-structure actions and process engine.
Missing required services fail explicitly. A native Unix process adapter
provides real argv execution, bounded capture, pipe drainage and process-group
cancellation. Windows process decoding requires the documented adapter.
The exact serde codecs retain tagged event fields, null options and
`durationMs`; source-local plans and diagnostics remain native V data.
See [`javacompile/README.md`](javacompile/README.md) for the complete contracts,
ownership discipline and reproducible validation.

## Managed language tools

`toolsmanager` translates rank 31's language-server and debugger tool manager.
It reuses `toolregistry` for the installable tool definitions and preserves
managed/custom/PATH detection, language usage and alternatives, runtime-scoped
installer commands, update checks, and uninstall policy. Native installation
coordination lets concurrent callers join one operation and share cancellation.
Buffered progress is drained before the independently owned final result is
returned, including when the event channel has already closed.

Release selection retains GitHub API-to-web fallback and the original error
precedence. Download retries discard the previous candidate's partial archive.
A mirror requires an official checksum; a mirror mismatch can fall back to the
official host, while an official-host mismatch fails. Replacing an installation
restores the previous directory if the new directory cannot be moved into place.
The explicit JSON encoders preserve camelCase tool fields, `onPath`, tagged
install events and nullable progress.

All 86 functions, 12 non-module declarations and 189 comments are mapped and
preserved. Twenty-six typed imported boundaries cover HTTP, release metadata,
archive operations, mirrors, tool paths and sibling runtime helpers. Required
missing adapters fail explicitly. Native argv execution is available, while
live package registries and archive installers require those host adapters.
See [`toolsmanager/README.md`](toolsmanager/README.md) for the service contracts,
ownership rules and validation commands.

## Agent worktrees and rollback

`agentworktree` translates rank 33's worktree lifecycle, task baselines and
turn rollback. Nested repositories retain their own HEADs and own their paths;
attribution restricts diff queries to the touched repositories when paths can
be mapped back reliably. Local tasks distinguish the task-start revision from
later user commits, while isolated worktrees retain their recorded base.

Acceptance preserves the checkout's own edits and unreadable files, recognizes
the committed LF text in a CRLF checkout, and preflights both sides of case-only
renames. Both roots reject paths into Git metadata or through direct links and
resolved escapes. Canonicalization retains the pinned dependency's Windows
verbatim-path rules, and direct-link detection distinguishes name-surrogate
reparse points from ordinary reparse files. Missing trailing components are
preserved; native path and stamp queries reject embedded NUL before entering C.

Snapshots retain exact length/nanosecond stamps. Saved pre-task edits, shared
turn copies, pruning and rollback keep their original SipHash/BLAKE3 naming and
read-before-write policy. Restore planning validates every required saved copy
before writes; application removes old names before restoring content. Native
serde preserves omitted fields, absent versus empty change sets, and full
unsigned 128-bit timestamp tokens.

All 89 functions, 10 non-module declarations and 175 comments are mapped and
preserved. Native Git primitives reuse `gitcli`. Fourteen explicit imported
callbacks supply unselected nested discovery, status/history/diff, Histogram
and encoding engines; required missing services fail explicitly. Separate
saved-text and repository decoders retain their distinct BOM contracts.
The real-repository regression fixtures do not replace these production
adapters. See [`agentworktree/README.md`](agentworktree/README.md) for native
integration, ownership and validation details.

## Database SQL

`dbsql` generates catalog queries, completion queries, paginated reads, row
edits, and DDL using each driver's quoting and syntax. Its public dialect and
object enums preserve the Rust variants. JDBC clients can supply their own
identifier quoter to `table_select`. The other JDBC catalog paths belong to the
driver's metadata API, as in the Rust source.

The module has no external placeholders. It is callable independently of the
unported database manager and does not open connections. The caller owns
generated SQL. By-value string arguments transfer ownership. Row-edit, DDL
extras, and completion scope records are explicitly borrowed.

## Gradle projects

`gradlemodel` discovers linked builds, reads Groovy and Kotlin Gradle scripts,
and merges task and project reports. The Java planner shares its model types.
The project host uses it for build discovery and reads published Gradle project
reports for source, resource, excluded and external roots. Maven and Gradle
share the same bounded filesystem walk for build markers.

The module preserves the distinction between automatic discovery and an empty
explicit linkage list. It follows local applied scripts with cycle detection
and the upstream traversal limits. Running Gradle sync and publishing its report
belong to the build sync driver.

## Child processes

`childprocess` prepares tool environments from the host, login shell, overlay,
proxy settings, and the deepest containing project. The caller can override
or remove any variable. The module removes AppImage mount entries from Linux
child environments and compacts oversized Windows batch search paths.

Unix launches use a process group for termination. Windows callers can use
descendant snapshots and job objects. Owned Windows handles are closed through
`Drop`. Maven and Gradle classpath probes use the shared launch helpers, and
Maven fingerprints its inherited environment when checking a cached classpath.

## Language registry

`languageregistry` embeds the 92 pinned language TOML files and loads user
overrides by language id. Lookup checks exact file overrides, names, globs,
framework folders, compound extensions, and first-line rules in source
order. Project forks retain the shared, revisioned plugin overlay. Plugin
servers and debuggers are included when the granting host supplies matching
approved process pins.

The registry uses checked V ownership, native TOML decoding and
`regex.pcre`. `languagemarkers` implements glob, TOML table, and JSONC key
markers for the registry and `lspmanager` routing.
The tool registry tests check their command names against the native language
definitions.

## Tool registry

`toolregistry` preserves 79 tool specifications, including installation
methods, runtime requirements, version probes, release patterns, and host
relationships for plugins. Lookups borrow the static registry and asset
queries return owned results.

The module includes platform asset selection and the bounded executable
search used by the upstream tests. It embeds the pinned Lombok jar with its
checksum, license, and source provenance in
[`toolregistry/assets/lombok`](toolregistry/assets/lombok).

`pluginsandbox` confines plugin filesystem operations to project roots or
declared grants. It distinguishes entry operations from writes through
symlinks, checks background edits against symlinks and control directories,
and rejects disallowed Windows paths before resolving them. Text and binary
reads enforce the source byte limit. The WIT host uses the native sandbox by
default for resolution, containment, and both read methods.

`javacbuild` plans single-file Java compilation from linked Maven and Gradle
models. Maven uses the native `maven` port to select modules, resolve reactor
outputs, and track launch inputs. Native cache records add an invocation and
input digest. Existing version 1 records can still supply a classpath for a
launch that skips compilation. Probes use unique filenames so concurrent
invocations can capture their own classpaths.

Gradle writes and runs the pinned source-set init script with the command,
linked projects and environment supplied by the caller. The resulting plan owns
its arguments, classpath and source roots. All 27 production functions and the
11 embedded tests with their two helpers have native implementations.

## Agent manager

The manager implementation covers task creation, queues, shell context,
configuration changes, model selection, session loading/forking/rollback,
permission requests, shutdown and interruption recovery, network retry windows,
usage limits, persistence, streamed entry updates, and VCS orchestration.

| Files | Responsibility |
| --- | --- |
| `models_d_ownership.v`, `state_types_d_ownership.v` | Native domain records, typed variants, shared task state and ownership |
| `manager_*.v` | Public manager operations and their state transitions |
| `task_state_d_ownership.v`, `task_run_d_ownership.v` | Task lifecycle, persistence scheduling, cancellation and recovery |
| `task_session_d_ownership.v`, `client_session_d_ownership.v` | Session negotiation, client callbacks, replay, permissions and opening-peer cleanup |
| `history_d_ownership.v`, `history_wire_d_ownership.v`, `codecs_d_ownership.v`, `json_wire_d_ownership.v` | Task history, persisted wire shapes, exact JSON numeric kinds and full-width timestamps |
| `protocol_helpers_d_ownership.v`, `protocol_dependencies_d_ownership.v` | Shell-wrapper parsing, content blocks, capabilities, retries, titles and migrations |
| `streaming_d_ownership.v` | Message/tool deltas, incremental SipHash-1-3 and UTF-16 offsets |
| `network_probe_d_ownership.c.v` | Native three-second TCP connect probes with owned socket cleanup |
| `external_boundaries_d_ownership.v`, `session_boundaries_d_ownership.v`, `config_boundary_d_ownership.v`, `conversation_boundary_d_ownership.v` | Named dependencies and the small native adapters used by the selected implementation |

### Behavior preserved at difficult boundaries

Owned task records and queued prompts transfer by value. Inspections borrow
their input; retained data is cloned. Snapshot replacement uses fresh `Arc`
values, so existing readers keep the old snapshot. `Weak` callback references
avoid turning task callbacks into owning cycles.

The opening connection is cleaned up on early return. Successful session
establishment hands ownership to the live session while retaining the ordering
needed for cancellation to find a peer during the handshake.

Streaming offsets count UTF-16 code units, including two units for a non-BMP
character. Tool output deltas are emitted only while the rest of the tool entry
is unchanged. Identical tool updates are suppressed; completion or metadata
changes produce a whole entry. Session cache keys distinguish the main session
(`None`) from a named session whose name happens to be empty.

Rate-limit handling retains all three states: no limit, a limit with an unknown
reset, and a limit with a known reset. Authentication errors do not trigger the
transient-network recovery path. TCP probes preserve proxy precedence, try at
most three resolved addresses per target, and use a three-second connect limit.

The JSON reader retains the distinction between unsigned integers, signed
integers and floating-point tokens. This matters because the generic V
`json2.Any` decoder prefers floating point for all numeric values; using it
directly would change Rust's `as_u64` decisions and lose precision above 2^53.
The reader validates JSON syntax, preserves full `u64`/`i64` precision, and
returns owned values. It uses native V parsing and the standard string decoder.
The matching native writer retains floating-point tokens such as `2.0` so that
serializing and reparsing a value does not change its integer classification.

History headers count entries without constructing their values. Body readers
skip unrelated metadata and decode only history. Typed worktree timestamps keep
all 128 bits and retain their original `null` or `[length,timestamp]` JSON shape.
The header's separate generic-JSON path retains the upstream integer range
checks. Regression tests exercise the maximum `u128`, overflow, duplicate fields,
and values deliberately ignored by the source deserializers.

VCS orchestration retains the source's ordering and attribution rules: a rename
restores the new path before the old path, rollback restamps original user edits,
rewind is limited to the dropped turns when those records are complete, and
accept skips files that remain unchanged from the user's pre-task edits.

## Plugin host API

The plugin port implements workspace and editor operations, lifecycle cleanup,
prompts and command dispatch, settings and output channels, decoration checks,
storage and secret migration, process execution and bounded streaming, network
request limits, and the source's VCS/build/console orchestration.

| Files | Responsibility |
| --- | --- |
| `types_d_ownership.v`, `errors_d_ownership.v`, `constants_d_ownership.v` | Typed host API records, errors, constants and native clone operations |
| `workspace_d_ownership.v` | Host ownership, weak workspace adapters, projects, editor state, search and edit translation |
| `shared_d_ownership.v`, `lifecycle_d_ownership.v` | Shared registries, events, prompts, task/terminal cleanup and plugin lifecycle |
| `storage_d_ownership.v`, `secrets_d_ownership.v` | Storage quotas, private replacement files, symlink checks, secret vault/fallback migration |
| `process_d_ownership.v`, `process_native_d_ownership.c.v` | Owned subprocess resources, stdin, cancellation, deadlines, output limits and process-group cleanup |
| `project_api_d_ownership.v`, `execution_api_d_ownership.v` | Project, VCS, build, debugger and console operations |
| `network_api_d_ownership.v` | HTTP/WebSocket host policies, bounded bodies and permission questions |
| `ui_api_d_ownership.v` | Native UI events, clipboard requests, prompts, command recursion and decorations |
| `external_d_ownership.v`, `external_placeholders.json` | Explicit native adapters for unported imported engines |

Mutable shared state lives in a capacity-one native channel owned through an
`Arc`. Taking and returning the state serializes access without raw-pointer
casts. Workspace adapters retain a `Weak` reference to their host. Subprocess
workers own cloned `Arc` handles and release file descriptors and children
through explicit cleanup. The code retains the distinction between tail
capture and lossless streaming with backpressure.

The supervised subprocess adapter is implemented and tested on POSIX systems.
Windows child-stdio integration is a named unavailable dependency; attempting
that launch reports an error before starting a child. HTTP redirects reapply
the permission policy at every hop. Header/body timeouts and body overflow
cancel their request-owned transport token without cancelling the caller's
parent token.

## Language server manager (rank 4)

`lspmanager/` translates server discovery and lazy startup, document attachment
and synchronization, initialization and restart state, merged language requests,
completion and navigation, code actions, formatting, call hierarchies, virtual
documents, watched-file changes and reconfiguration. The manager owns shared
state through `Arc`; capacity-one channels serialize mutations, and workers own
cloned handles. Requests retain cancellation tokens and source timeouts.

The LSP transport, language registry, protocol conversions and language-specific
helpers originate in other source modules. `Services` names those boundaries;
callers provide implementations to launch and communicate with actual servers.
The default dependencies report unavailable operations. Source-local routing,
version checks, synchronization, merging, fallback decisions and state changes
remain in the V implementation. Native positions preserve the IDE's UTF-16
contract and the negotiated server encoding.

See [lspmanager/README.md](lspmanager/README.md) for the concrete interface and
runtime tests, and [lspmanager/translation.json](lspmanager/translation.json) for
all 177 source functions, 41 non-module declarations and 375 comments.

## Maven model and navigation (rank 5)

`maven/` reads POM files without launching Maven. It translates parent-chain and
local-repository lookup, property interpolation, dependency and plugin
management, imported BOMs, profiles, reactor discovery, linked and unlinked
projects, wrapper selection, plugin goals, effective-POM output, dependency-tree
output and POM navigation. Owned models and resolver caches provide explicit
clone operations; inspections borrow their inputs.

The native XML reader and JAR descriptor support make the selected algorithms
usable without the rest of the build crate. The module documentation identifies
external adapters and platform-specific text-decoding boundaries. Source
navigation maps UTF-16 positions to byte offsets and back, including non-BMP
characters. Input discovery retains the distinction between source inputs,
activation files, build output directories and inherited build files.

See [maven/README.md](maven/README.md) and
[maven/translation.json](maven/translation.json) for all 167 source functions,
35 non-module declarations and 373 comments.

## Plugin host lifecycle (rank 6)

`pluginhost/` translates package discovery, trust and consent decisions,
installation and rollback orchestration, activation, actor calls, cancellation,
call budgets, crash recovery, event queues, status snapshots, themes and native
UI contribution data. Wasm compilation and execution, extension preparation,
package installation and other imported engines are explicit service boundaries.
Host logic retains ownership of its state and coordinates those services.

The host reuses `pluginapi.Shared` for the actual plugin-facing workspace,
locale, grants, process pins, UI declarations and session host approvals.
Replacement and revocation update that shared state while preserving other
plugins' entries. Workspace snapshots hold independent Arc handles, so clearing
the host's workspace does not invalidate an already retained snapshot.

See [pluginhost/README.md](pluginhost/README.md) and
[pluginhost/translation.json](pluginhost/translation.json) for all 171 source
functions, 27 non-module declarations and 341 comments.

## Native window management (rank 7)

`windowmanager/` translates project and auxiliary-window identities, pending
launches, file/caret routing, local versus remote projects, initial and later
application launches, focus cycling, geometry and work-area constraints,
appearance, settings-window decisions and coordinated close. Its native
window-service boundary replaces Tauri's application/window handles. Rendering
belongs to V `ui2`; no Tauri page or webview UI is ported.

The source contains 203 functions and 55 non-module declarations. Twelve
functions/tests exclusively configure WebView2 profiles, WKWebView creation or
WebKit writing-tools behavior; four declarations exist only to support that
code. They are explicitly marked `excluded_ui` under the user's native UI
instruction. The other 191 functions and 51 declarations require native target
definitions. All 341 comments, including comments for excluded UI glue, remain
in source order. The audit permits only the exact reviewed exclusions and does
not count them as translated implementations.

See [windowmanager/README.md](windowmanager/README.md) and
[windowmanager/translation.json](windowmanager/translation.json) for the
implementation, native-host contract and precise UI exclusions.

## SDK and toolchain application (rank 8)

`sdkapply/` translates how selected interpreters and toolchains affect language
servers, run configurations and terminal activation. Its policies cover
Python/virtual environments, Ruby, Java/JDKs, Node/TypeScript, Rust, Go, PHP,
Zig and other source branches, Maven/Gradle command and import configuration,
language-server options/plugins, environment precedence and user overrides.
Discovery and language-specific engines from other files are named service
dependencies; their selected-file precedence and transformation logic remains
in the V module.

See [sdkapply/README.md](sdkapply/README.md) and
[sdkapply/translation.json](sdkapply/translation.json) for all 142 source
functions, 7 non-module declarations and 357 comments.

## Project lifecycle and services (rank 9)

`projecthost/` translates project and LightEdit construction, trust and close
state, repository and external-log routing, content/navigation/language-server
roots, workspace-member exclusions, index and filesystem-event coordination,
encoding selection, local-history actions and document observers. Shared
project lifetimes and callbacks retain the Rust ownership relationships;
external document, index, build, VCS and watcher engines are explicit native
service boundaries.

See [projecthost/README.md](projecthost/README.md) and
[projecthost/translation.json](projecthost/translation.json) for all 125 source
functions, 13 non-module declarations and 269 comments.

## WIT host imports and resources (rank 10)

The WIT host translates the selected file's capability checks, guest errors,
resource table, invocation/project/editor handles, filesystem access, network
and process resources, tasks and cancellation, diagnostics, events, prompts,
progress and native UI registrations. Typed host callbacks retain an explicit
owned context. Transport resources retain their host owner and release native
handles during resource teardown; invalid handles are checked by resource kind.

Soft cancellation remains distinct from hard interruption when granting host-I/O
grace. Task activity renews the appropriate budgets, and cleanup ends tasks at
call completion. Runtime integrations must share this actual store state for
budgets and resource handles. Imported application, sandbox,
transport and operating-system services remain documented typed dependencies.

See [withost/README.md](withost/README.md) and
[withost/translation.json](withost/translation.json) for all
232 source functions/signatures, 34 non-module declarations
and 119 source comments.

## Host LSP operations (rank 11)

The host LSP operations coordinate request cancellation, injection refresh,
completion and provider resumption, navigation and index fallbacks, rename,
code actions, document features, formatting and workspace edits. Imported
project, plugin, index and language-server operations use typed adapters.
Cancellation can end a request while injection refresh is still pending.

Completion prefix scanning preserves UTF-16 positions and the Rust Unicode
Alphabetic-or-Number predicate. Its generated range table is pinned to Rust
1.96.0's Unicode 17.0.0 data, with source hash, generator and license retained in
`lsphost/`. Edit conversion preserves file-operation ordering, rename overlap
rules, content-root checks and symlink/.git confinement. Native formatter tests
exercise unsaved document text through a subprocess. The native command registry
retains all 67 source entries: 61 require project trust and 6 remain available
in Restricted Mode.

See [lsphost/README.md](lsphost/README.md) and
[lsphost/translation.json](lsphost/translation.json) for all
128 source functions/signatures, 7 non-module declarations
and 144 source comments.

## Plugin component runtime (rank 12)

The component runtime translates engine and component ownership, epoch
interruption, compilation/cache policy, semantic-version checks, store setup,
required and optional export probing, ordered loading, per-call budgets,
cancellation, stderr/trap reporting, provider calls and native view data
conversion. It uses the actual `withost.StoreData` for host imports, invocation
resources, tasks, capability state and cancellation.

Native code controls the source's prepare/probe/instantiate/load sequence and
releases partially initialized resources on failure. Optional probe failures
mean an interface is absent; failure to load a present interface is fatal.
Engine callbacks borrow an explicit owned context. Wasmtime, WASI and generated
component ABI execution remain typed external engine primitives; this port
does not bundle a WebAssembly engine. Their default adapters report that the
required dependency is unavailable.

See [pluginruntime/README.md](pluginruntime/README.md) and
[pluginruntime/translation.json](pluginruntime/translation.json) for all
245 source functions/signatures, 38 non-module declarations
and 255 source comments.

## Host VCS operations (rank 13)

`vcscommands` implements repository and external-log routing, remote and history
operations, patch and shelf coordination, cancellation and command trust policy.
Its source inventory maps all 161 named functions,
19 non-module declarations and 144 source comments.
Imported services and supporting data are documented separately in
[vcscommands/README.md](vcscommands/README.md); they are not counted as additional
translated ranked files. Native regression tests and ownership fixtures exercise
the selected implementation and its dependency boundaries.

## Core settings (rank 14)

`coresettings` implements complete settings data and defaults, strict JSON codecs,
tolerant field readers, theme migration, tool and formatter lookup, Maven options and
project exclusions.
Its source inventory maps all 86 named functions,
84 non-module declarations and 476 source comments.
Imported services and supporting data are documented separately in
[coresettings/README.md](coresettings/README.md); they are not counted as additional
translated ranked files. Native regression tests and ownership fixtures exercise
the selected implementation and its dependency boundaries.

## Debug adapter manager (rank 15)

`dapmanager` implements debugger launch and configuration, owner-scoped breakpoints,
session lifecycle and cancellation, stack and variable requests, stepping, memory and
JVM service coordination.
Its source inventory maps all 112 named functions,
34 non-module declarations and 311 source comments.
Imported services and supporting data are documented separately in
[dapmanager/README.md](dapmanager/README.md); they are not counted as additional
translated ranked files. Native regression tests and ownership fixtures exercise
the selected implementation and its dependency boundaries.

## Java SDK discovery and configuration (rank 34)

`javasdk` translates installed-JDK discovery, metadata-sensitive executable
probes, cached scans, manually added and downloaded homes, server/project JDK
selection, JDTLS configuration and manifest-derived Java requirements. Native
selection preserves discovery order, duplicate-version choices, explicit user
settings and isolation of runtimes downloaded only for language servers. JSON
workspace hashes use sorted object keys and the pinned serde_json/zmij float
spelling so source, output, library and Lombok changes retain their cache keys.

All six bundled JARs are exact assets from the pinned upstream commit, with Git
and SHA-256 identities recorded in `javasdk/assets/provenance.json`. Installation
repairs damaged files, accepts concurrent publication only after exact-byte
verification, and preserves unrelated bundles during cleanup. ZIP lookup keeps
case-sensitive names, Unicode overrides, last-duplicate precedence and CRC
validation; the pinned native miniz codec supplies stored/deflate and ZIP64.

The inventory covers 87 source functions (54 production functions, 31 tests and
two test helpers), 18 non-module declarations and 159 exact comments. Three
genuine sibling imports remain explicit typed adapters: version-manager
installations, JDTLS launcher resolution and proxy JVM arguments. Missing
adapters fail with their dependency name. Native helpers supply the imported
JDK-module check, Lombok recognition and JVM-option precedence without marking
those sibling source files as completed. See [`javasdk/README.md`](javasdk/README.md).

The shared `sdkdiscover` process adapter also distinguishes temporarily empty
pipes from EOF. This lets completed probes return promptly while preserving
buffered tails and output from descendants that inherited a pipe.

## Plugin SDK registration and exports (rank 39)

`pluginsdk` translates the SDK entry point's lifecycle, registration, dispatch
and boundary conversions. A native `Component[T]` lazily creates one plugin,
retains it across commands and provider calls, preserves it after failed
activation, and releases it after deactivation. All 25 optional export labels
route through the same instance. The default lifecycle and event hooks remain
available through `DefaultPlugin`; the command and MCP call contracts remain
required interfaces.

The selected macro-generated wrappers are implemented as native methods,
including syntax, providers, views, indexing, diagnostics, execution, search,
commit checks and the 14 language-feature/injection forwarding wrappers.
Conversions retain every field of the pinned SDK/WIT contracts, distinguish
file operations and all view/event variants, preserve plugin error variants,
and saturate syntax byte offsets at the WIT `u32` boundary.

The inventory maps 108 named functions/signatures (106 bodies and two abstract
methods), seven non-module declarations and 77 exact source comments. A pinned
contract manifest also checks the native shapes of 102 records and ten variant
sets. The `language_features::wasm` sibling remains a typed callback boundary;
missing callbacks report unavailability. Actual WebAssembly Component Model
binary generation belongs to the external `wit-bindgen` toolchain. These
imported engines are separate from the native selected dispatch implementation.
See [`pluginsdk/README.md`](pluginsdk/README.md).

## Imported modules and UI

The selected Rust files import substantial functionality from other source
files. Those engines are represented by typed V dependency interfaces and
named default placeholders. A caller supplies real implementations to connect
providers/transports, catalogs, Git/worktrees, secret vaults, plugin security,
HTTP/WebSockets, builds, debugging and consoles.

Default placeholders report unavailability, empty discovery results, or no
optional service, according to their documented contract. They do not claim
that an external operation ran. The per-module `translation.json` files keep
these boundaries separate from functions defined in the selected source files.

The selected Rust logic is backend and native-window orchestration. Widget
rendering remains outside this batch; browser-specific code in rank 7 is
explicitly excluded. UI interfaces are typed native event boundaries for `ui2`.
The existing `cmd/openidea` demonstration uses the actual V `ui2` module. No web
frontend, embedded browser, or HTML UI has been added. The previously documented
upstream `ui2` ownership/build limitations apply to that optional demonstration,
not to the registered ownership-checked backend modules.

## Auditing and validation

The observed build, runtime and ownership results are recorded in
[RUST_VALIDATION.md](RUST_VALIDATION.md).

`rust_ports.json` contains 5,043 named functions: 4,914 bodies and 129 abstract trait
methods. It also records declarations, signatures, source locations, body
hashes, embedded-test context, and all 8,255 comments. Every source function has
one mapping in its module's `translation.json`, including the 12 explicitly
excluded browser-only functions/tests. Thus 5,031 functions/signatures require
native targets. Where V combines source helpers
or changes a method name, the mapping identifies its actual native definitions
and explains shared targets.

The scanner independently inventories Rust syntax, including raw strings,
lifetimes, nested comments, and nested functions. The audit checks source
hashes, ranking, actual V definitions, declaration coverage, the full ordered
comment ledger, reviewed UI exclusions, and the separation of imported placeholders from selected-file
logic. Inventory coverage is accompanied by native behavioral tests; it is not
a proof of semantic equivalence by itself.

```sh
python3 scripts/audit_rust_ports.py
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc' --mode all
```

The concrete agent wire codecs can be regenerated without an upstream checkout:

```sh
python3 agentmanager/tools/generate_codecs.py
```

The committed field shapes and serde metadata are pinned to the source snapshot.
`--upstream /path/to/openidea-upstream` refreshes that metadata when deliberately
updating the source version. The handwritten typed timestamp reader/writer is
kept separately so regeneration does not lose its full-width numeric handling.

Builds enable `-ownership`; production, runtime and positive-fixture native
builds also enable `-no-skip-unused` so generic Arc cleanup retains its private
custom Drop definitions. The committed test driver builds test files directly
because the validated compiler's generic `v test` bootstrap has unrelated
ownership errors. Each test executable runs against the real translated module.
The driver compiles sequentially and saves logs and JSON results under
`bin/rust_ports`.

Production source files use V's `_d_ownership` filename condition. Without that
mode the module exposes its explicit compile-error guard, so borrowed-array
syntax cannot obscure the required-mode diagnostic during parsing. Source
comments and test names remain independently discoverable.

Ownership contract fixtures cover value transfer, move-while-borrowed rejection,
shared strong/weak lifetimes, cancellation propagation, borrowed window scopes,
and owned storage results. A negative fixture succeeds only when the compiler
reports its expected ownership diagnostic. All registered Rust modules reject imports without
ownership mode.

Two separate probes record a limitation in the pinned V checker: it accepts
moving a window scope or storage byte array after a lifetime-bound borrow has
been returned from a fallible function. These probes are reported as known
compiler limitations, never as successful ownership rejections. The port keeps
explicit lifetime signatures and keeps each owner alive throughout its actual
borrowed use. Callers must do the same; see [OWNERSHIP.md](OWNERSHIP.md).

The validated compiler is V 0.5.2 at
`675daad7e308485b49b6dee6b499df8dc628dcc0`, without local compiler changes.
Fallible owned values use explicit `or` handling to retain the move tracking
described in [OWNERSHIP.md](OWNERSHIP.md). Native validation is performed on
Linux; external production adapters still need their own integration testing.

## Workspace settings (rank 35)

`workspacesettings` implements layered defaults, user and project settings; comment-preserving TOML edits; locale initialization; settings bundles and JetBrains imports. The pinned source's 68 functions and 108 comments are mapped and preserved. Imported engine boundaries are explicit in the module README and source map.

See [workspacesettings/README.md](workspacesettings/README.md) for the native API, ownership rules, compatibility details and tests, and [workspacesettings/translation.json](workspacesettings/translation.json) for each source mapping.

## Plugin UI declarations (rank 40)

`pluginuipoints` implements plugin contribution validation, ordered typed settings schemas, API and capability gates, and view, editor, asset and locale metadata. The pinned source's 61 functions and 171 comments are mapped and preserved. Imported engine boundaries are explicit in the module README and source map.

See [pluginuipoints/README.md](pluginuipoints/README.md) for the native API, ownership rules, compatibility details and tests, and [pluginuipoints/translation.json](pluginuipoints/translation.json) for each source mapping.

## Agent memory (rank 41)

`agentmemory` implements instruction, rule and auto-memory discovery; workspace trust and policy resolution; provider delivery staging; memory creation, promotion, deletion and reset. The pinned source's 64 functions and 79 comments are mapped and preserved. No unavailable imported-engine placeholders are registered.

See [agentmemory/README.md](agentmemory/README.md) for the native API, ownership rules, compatibility details and tests, and [agentmemory/translation.json](agentmemory/translation.json) for each source mapping.

## ClickHouse database transport (rank 42)

`dbclickhouse` implements ClickHouse session setup, request construction, bounded streaming row decoding, cancellation, error handling and workspace reads. The pinned source's 67 functions and 22 comments are mapped and preserved. Imported engine boundaries are explicit in the module README and source map.

See [dbclickhouse/README.md](dbclickhouse/README.md) for the native API, ownership rules, compatibility details and tests, and [dbclickhouse/translation.json](dbclickhouse/translation.json) for each source mapping.

## Agent host operations (rank 43)

`agenthost` implements agent command routing, trust checks, login sessions, provider operations, task coordination, memory and skill host APIs. The pinned source's 114 functions and 141 comments are mapped and preserved. Imported engine boundaries are explicit in the module README and source map.

See [agenthost/README.md](agenthost/README.md) for the native API, ownership rules, compatibility details and tests, and [agenthost/translation.json](agenthost/translation.json) for each source mapping.

The integration also corrects the borrow order in `agentmanager.AgentManager.create`: memory overrides are normalized before optional request fields are consumed. This keeps the existing behavior while allowing the new host entry point to compile under the pinned ownership checker.
