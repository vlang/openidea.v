# Native repository facade

`vcsrepo` translates rank 19, `crates/ide-vcs/src/lib.rs`, from OpenIDEA commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The source snapshot contains 179 named
functions, 76 non-module declarations and 416 comments. `translation.json` maps
each selected declaration and body to a real V definition; `source_comments.v`
retains every original comment.

## Native behavior

The native facade implements the selected source's clone/init argument handling,
repository configuration, relative-path filtering, content and conflict
assembly, log-detail batching, signature-cache generation/expiry policy,
revision-directory parsing, configuration queries, working-tree patch guards,
formatted staging checks, branch-creation outcomes, stash locking, shallow-history
updates and pull orchestration. Convenience methods preserve the source defaults
and translate their arguments before invoking their imported operations.

The existing `gitcli` module runs native commands. Default adapters provide
repository discovery, revision/index blobs and modes, commit objects, signature
verification, branch containment, reference decorations, merge-file execution and
other low-level queries. These adapters read current disk state. Their index
adapter answers directly instead of maintaining the upstream disposable persistent
log cache; `enable_log_index` still computes the exact BLAKE3 path and exposes an
installable cache callback.

`log_details_batch_cancellable` retains result order and duplicates, verifies each
uncached signed object only once, respects restricted mode, detects both `gpgsig`
and `gpgsig-sha256`, checks cancellation before reading each object, and prevents
an in-flight verification from repopulating an invalidated cache. The 60-second
signature TTL and 1,000-entry bound match the imported cache contract.

Execution grants are local to each thread. The outer scope chooses the Git
executable; nested scopes can restrict permission and cannot elevate it. A
separate opening-executable setting does not grant execution. Scope guards restore
the preceding state on returns and errors. Ordinary and fallible callbacks use
`with_git_executable` and `with_git_executable_result`, respectively. The stash guard locks the persistent
`openidea-stash.lock` in the common Git directory, including linked worktrees;
Unix uses `flock`, and Windows uses `LockFileEx` through `os.filelock`.

## Imported modules

Most methods in the selected Rust file delegate to implementations in sibling
files such as `write.rs`, `history.rs`, `status.rs`, `ops.rs`, `patch/`, `shelf/`
and `block_history/`. Their algorithms are outside rank 19. `Dependencies` gives
each such operation a separate typed callback and owns an explicit
`DependencyContext`. `imported_dependencies.json` identifies the corresponding
Rust symbols. Missing engines return an explicit unavailable error. No successful
fake mutation or synthetic repository status is returned.

The infallible Histogram and partial-patch engines require their exact imported
implementation. `diff_hunks` receives a `LineDiffer`; repository methods receive
`Dependencies.line_diff` and `Dependencies.partial_patch`. The absent defaults
panic with the named imported dependency instead of treating absence as an empty
diff. This port does not substitute a different line-diff algorithm.

Continuation and skip operations receive a typed resume callback, so installed
`ops` implementations retain their preparation and post-callback cleanup. Pull
preservation is an acquisition/restoration pair around the native action; the
original operation error, including its code and concrete error value, takes
precedence over a restoration failure.

Document encoding is also a typed service: `TextEncoding` contains decoding,
encoding and binary-detection functions. UTF-8 is supplied by default, while the
host can install its document charset and ASCII-conversion functions. Optional
content uses `Maybe[T]` to distinguish missing data from a present empty payload;
this avoids the compiler's unsupported `Result<Option<T>>` syntax. Three-way
conflict results use ordered `base`, `ours` and `theirs` fields.

The module is usable independently through these native entry points and typed
adapters. Connecting all operations to a full IDE still requires the unported
sibling engines and the host's repository-service adapter.

## Ownership and verification

All code requires `v -ownership`. `Repo` is an explicit `sync.arc.Arc` owner.
Clones share configuration and caches through an owned state channel; dependency
calls borrow their retained context. Public content/DTO results own their data.
The root getter returns an owned snapshot instead of exposing an Arc-derived
borrow. Scope and stash guards release their resources exactly once.

The 31-test regression suite includes the original clone-argument test, tests of imported
argument/default forwarding, restricted/nested/thread-local grants, stale staging,
conflict direction, signature caching and invalidation, pull restoration, and real
Git fixtures for configuration, index bytes and revision filenames. Unix filename
coverage includes invalid UTF-8 and ordinary Unicode. Additional Git fixtures
check a branch and tag with the same name, detached HEAD validation, and stash-lock
contention through a linked worktree's common Git directory.

The final runtime suite also passes with `-ownership -no-skip-unused -gc none`
and AddressSanitizer, using `ASAN_OPTIONS=detect_leaks=0:halt_on_error=1`.
The sanitizer validates invalid accesses in these fixtures; leak freedom is not
established by that run. Its opening-scope regression requires an owned map-entry
record and indexed cloning to avoid the pinned compiler's cleanup of a borrowed
string binding.

Run the registered gates from the repository root using the documented compiler:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v --vflags='-cc gcc -no-parallel' --modules vcsrepo --mode all
python3 vcsrepo/generate_mapping.py --check
python3 scripts/audit_rust_ports.py
```

The module's positive ownership fixture shares a repository, drops its first
owner and uses the remaining clone. Negative fixtures reject reuse of a moved
root string and compiling without ownership checking. Builds retain all functions
with `-no-skip-unused`; no compiler modification or disabled ownership check is
used.
