# Agent memory discovery, policy and delivery

This module ports rank 41, `crates/ide-agent/src/memory.rs`, from the exact
`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3` snapshot. Its
81,948 bytes and 2,039 newlines are preserved in
`reference/ide_agent_memory.rs`. `translation.json` maps all 64 functions
(58 production functions, five embedded tests and their file-writing helper),
all 11 non-module declarations, and all 79 exact source comments.

## Native behavior

`discover_memories` scans the same ordered workspace, Claude, Copilot, Codex,
Cursor, Gemini and Hermes locations as the Rust source. Root identities and
file identities use native canonicalization, with the original path as the
source-prescribed fallback. Source order determines the primary row; symlinks
and single-line `@AGENTS.md` Claude wrappers add secondary sources in encounter
order. Monorepo scans have the original two-directory depth, skipped directory
names, hidden-entry exclusion and no-directory-symlink policy. Rule trees retain
their separate depth limits. Relative IDs use path components, so redundant
separators and interior `.` components do not alter a discovered file's ID.

Frontmatter handles BOMs, CRLF, folded/continued fields, indented and unindented
lists, quoted values, and the original case-insensitive lookup precedence.
Descriptions strip ANSI escapes, use Rust's Unicode whitespace set, and truncate
at 200 Unicode scalar values. Token estimates count scalars; staging and Claude's
startup-size warning count UTF-8 bytes. Invalid UTF-8 files fail to parse, as
`read_to_string` does upstream. Import diagnostics retain the original fenced
and inline-code exclusions; the source's unused import-boundary parameter does
not impose an additional filesystem restriction.

`resolve_entries` and `resolve_catalog` preserve Workspace Trust precedence,
session overrides, workspace/user entry policy, agent-filter inheritance, and
per-provider auto-memory settings. Case-insensitive map fallback follows sorted
key order, matching Rust's `BTreeMap`. Entry vectors transfer into these APIs;
all returned states own their data. Provider counters preserve saturated token
addition, the source note-count rules and Hermes configuration fallback.

`stage` implements each driver's own settings and rule delivery. Claude receives
file exclusions and a private rule directory, Codex receives bounded developer
instructions, Copilot receives its native-instruction and memory-tool controls,
and Hermes receives the source's targeted `config.yaml` update. System text
stops at the first chunk exceeding 32 KiB. Explicit `Always` rules drop path
scope; automatic scoped rules do not enter an unscoped system prompt. Each stage
clears the prior Claude rule directory even for a different provider. Removing
a root symlink removes the link itself and preserves its target.

`create_memory`, `promote_memory`, `delete_memory`, `reset_provider_memory`,
`farm_dir` and `remove_farm` perform native filesystem operations. Filename
validation, append formatting, source-cleanup eligibility, provider locations,
reset depths and errors follow the selected source. A narrow operating-system
unlink/DeleteFile wrapper prevents a writable record from deleting an empty
directory; missing files alone are accepted as already deleted. Frontmatter
formatting and Hermes block updates preserve the source's exact output and its
handling of unrelated configuration.

`Delivery.to_json` and `delivery_from_json` preserve the source's camelCase wire
names, default values, optional false/empty values, and omission of empty arrays
and false flags. Decoding rejects incorrect known-field types and duplicate
known keys, including escaped-equivalent JSON key spellings, and invalid UTF-8.
Materialized keys and known string values require valid UTF-16 escape pairs. Unknown fields and
their duplicate nested keys remain ignored; their Unicode escapes are checked
for four hex digits without interpreting surrogate code units, matching
`serde_json` 1.0.154's `IgnoredAny` path. A private decoder copy normalizes those
ignored escapes and leaves the input unchanged.

## Dependencies and integration

All selected-file algorithms are implemented. There are no unavailable engine
callbacks or selected-body placeholders. The already translated `jsonc` module
supplies JSONC stripping. Small supporting helpers are native translations of
these pinned imports:

- `ide-agent/hermes.rs`: root, ordered profile discovery and provider profile lookup.
- `ide-agent/native/claude/history.rs`: ASCII-alphanumeric project-path escaping.
- `ide-agent/provider.rs`: profile-name slugification.
- `ide-core/output_encoding.rs`: ANSI escape removal.
- `dunce` 1.0.5 canonical-path simplification, using the same reviewed native
  helper policy already present in `agentworktree`.

`native_metadata.h` supplies only OS metadata, canonicalization and file unlink
primitives. It retains millisecond timestamp precision and treats pre-epoch
modification times as absent. Selection, parsing, policy, staging and all file
operation control flow remain V.

The public imported model records match the existing `agentmanager` records,
but this standalone module owns its own types. An IDE host connects its existing
memory port to this module by transferring model snapshots and the `Delivery`
wire value. The earlier `agentmanager.ExternalPorts.stage_memory` callback is
still an explicit host integration boundary; this port does not change that
separate source file or its external driver lifecycle.

## Ownership and validation

Builds require `v -ownership`; positive programs retain every definition with
`-no-skip-unused`. Configuration, paths, frontmatter and state arrays are
borrowed for reads; consumed entry vectors and returned records own independent
storage. Explicit `IClone` copies preserve nested strings, arrays and maps.
No raw retained owner pointer, disabled ownership check, or finalizer shortcut
is used.

The runtime suite includes all five embedded Rust scenarios and eight additional
regressions for source identity, Unicode/frontmatter boundaries, policy ordering,
clone independence, staging limits, native file-operation errors, exact wire
shapes and Windows canonical-name policy. Eight additional wire tests cover
known/unknown duplicates, escaped keys, supplementary Unicode, ignored-field
surrogates and malformed input. The native smoke
program exercises the public policy and provider API. Ownership fixtures require
both independent cloned-entry reuse and rejection after a consuming resolution;
importing the module without ownership must fail with the module guard.

Run from the repository root with writable `TMPDIR` and `VMODULES`:

```sh
python3 scripts/check_rust_ports.py --v /path/to/v \
  --vflags='-cc gcc -no-parallel' --mode all --modules agentmemory
python3 scripts/generate_agentmemory_mapping.py --check
```

Linux native filesystem and symlink cases are exercised locally. Portable Windows
canonical-name cases run on every host; Windows API and filesystem execution
still requires a Windows validation host.
