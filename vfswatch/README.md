# Debounced filesystem watcher

This module translates rank 21, `crates/ide-vfs/src/watch.rs`, from
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`. The unchanged
109,640-byte, 2,347-line source is in `reference/ide_vfs_watch.rs`.
`translation.json` maps all 102 named functions and 20 non-module declarations;
`source_comments.v` preserves all 246 source comments.

## Native behavior

The queue retains each path's distinct transitions in arrival order. Repeated
notifications collapse without losing create/remove or remove/create ordering.
Unknown-peer renames resolve existence after the debounce window; paired
renames retain their separate source and destination events. Path equality
follows component spelling rules and retains the first spelling for output.
The 100 ms quiet window is bounded by a 1,000 ms maximum delay.

Filtering separates worktree changes, VCS metadata, ignored paths, ignore-rule
invalidations and excluded-directory refreshes. Rule invalidations happen
before filtering the batch. `.git/info/exclude` survives queue classification
for its repository-level reload even though it is absent from reported paths.
Ignored directories keep filename watches; explicit exclusions prune their
subtrees. Git lockfiles, scratch directories and directory touches do not
create VCS feedback loops.

Per-directory startup installs at most 256 directories synchronously and
registers the remaining tree in the worker. New-directory scans report files
that arrived before registration, including index-only ignored files. Watch
limit errors at startup trigger a polling fallback. Errors after startup
replace the whole native tree with polling and rescan refused arrivals before
publishing their batch. The old native backend remains live throughout poll
registration. If its queued notifications exceed one read budget, the state
retains it while polling becomes active. Each worker iteration drains one
bounded batch from that old backend, checks normal debounce/shutdown deadlines,
and closes it only after the backlog is empty. A batch containing only filtered
kernel records does not incorrectly signal an empty backlog.

Linux uses inotify through a narrow descriptor API. The polling backend is
native V and rescans watched directories every two seconds, comparing entry
metadata with nanosecond modification timestamps. Flat mode watches only root
entries. Native FSEvents and ReadDirectoryChangesW adapters are not provided;
on those platforms the native attempt returns an explicit unavailable reason
and the same polling fallback applies. This does not claim native notification
parity on macOS or Windows.

## Imported VFS contracts

`start` and `start_with` require `Dependencies` for the source's unselected
VFS sibling engines. The context belongs to the filter and must represent the
canonical watched root. Its callbacks borrow that context:

| Callback | Upstream primitive |
| --- | --- |
| `match_exclude` | `ExcludeMatcher` compilation and self/ancestor matching |
| `is_ignored` | `GitignoreStack` layered or self-only matching |
| `invalidate` | Exact directory or subtree cache invalidation |
| `reload_repo_level` | Repository/common/global ignore reload |
| `repo_root` | The stack's enclosing repository identity |
| `is_atomic_temp` | `encoding::is_atomic_temp` |
| `read_dir` | `read_dir_with`, with a shared-rule-use flag |

The callbacks must implement the upstream matching/cache semantics and support
concurrent calls. They are explicit dependencies, not a second approximate
glob implementation. Missing infallible primitives panic with their names;
missing directory listing returns an error. The limited rule matcher in
`runtime_test.v` is a fixture used only to exercise watcher decisions. It is
never installed in production.

The imported `FileEntry` layout retains the source's kind, size, millisecond
mtime, hidden/excluded/ignored flags and optional symlink-target kind. Paths
cross the native interface as owned strings.

## Ownership and callback lifetime

The module requires `v -ownership`. `Watcher` is a unique owner and `Drop`
signals shutdown, wakes the worker and waits for it to finish. An independent
stop channel lets directory traversal notice shutdown even while it holds the
state gate. No callback runs after `drop` returns.

Shared filter/state identities use `sync.arc.Arc`. Each mutable state token
passes through a capacity-one channel. Pattern replacement consumes an owned
array, and queued events and delivered snapshots own their strings. `Emit`
owns its callback context; callbacks are plain functions borrowing that
context. Delivery happens after the state gate is returned, so callbacks may
query the watcher without deadlocking on that gate. A callback must not drop
the very watcher whose worker is executing it, which would try to join itself.

Root and repository getters return independent owned snapshots. Backend
descriptors, retained handoff backends and polling snapshots are closed before
the last state owner is released. The compiler is used without patches or disabled ownership checks.

## Validation

The runtime suite ports every embedded source test, including the original
100,000-event storm measurement, exhaustive distinct event-history triples,
rename/rule reload cases, metadata routing, ignored and excluded tree behavior,
large-tree startup, native events, joined shutdown and polling after startup
or mid-tree exhaustion. Handoff regressions cover an empty surfaced batch with
unread records and a real Linux inotify backlog larger than the four-read
(256 KiB) ordinary read budget; all preexisting paths still reach the batch. Equivalent Rust event subkinds that take the identical
watcher branch share one native event variant.

The original Windows quick-removal test retains its Windows condition and
requires a Windows native backend; it is not claimed as executed on Linux.
An additional Linux test exercises the same quick-removal assertions through
inotify. Native rule-engine integration is a separate host responsibility.

With the pinned V compiler and writable `TMPDIR`/`VMODULES`:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules vfswatch
python3 vfswatch/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The positive ownership fixture exercises event transfer, independent clones and
repeated borrowing. Negative fixtures reject a path read after it was consumed
and importing this module without ownership checking.

### Observed Linux validation

The final 41-function runtime suite passed with the unmodified compiler
`V 0.5.2 675daad7e308485b49b6dee6b499df8dc628dcc0`, `-ownership`,
`-no-skip-unused`, `-no-parallel`, and GCC. The runtime exited 0 with no
assertion failures or allocator diagnostics. This count includes the retained
Windows-only wrapper, whose body is conditional; the separate Linux native
quick-removal and multi-drain handoff regressions executed.

The same complete suite passed with `-gc none` and GCC AddressSanitizer, exiting
0 with no sanitizer or allocator diagnostics. The sanitizer settings were
`ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`; leak detection was disabled, so
this result does not claim a leak audit. The build flags were:

```sh
v -ownership -no-skip-unused -no-parallel -cc gcc -gc none -g \
  -cflags '-fsanitize=address -fno-omit-frame-pointer' \
  -ldflags '-fsanitize=address' \
  -o bin/rust_ports/vfswatch_asan vfswatch/runtime_test.v
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 bin/rust_ports/vfswatch_asan
```

The positive fixture compiled and ran. The two negative fixtures produced
only their expected moved-value and ownership-mode diagnostics. Mapping
regeneration/check and `v fmt -verify vfswatch cmd/check_vfswatch` also passed.
