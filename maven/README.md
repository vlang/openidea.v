# Maven project model and POM navigation

This is the native V translation of rank **5** in `top100.txt`,
`crates/ide-build/src/maven.rs` at upstream commit
`37e2e250e935cbf0f8db9d00535bae027d5045f3`. The selected 4,518-line source
contains 107 production functions, 60 embedded test/helper functions, 35
non-module declarations, and 373 comments. `translation.json` maps every
function and declaration to its V definition. `source_comments.v` preserves
all original comments with stable source identities; the repository audit
checks their content against the pinned Rust snapshot.

## Implemented behavior

The module reads POM files directly. It discovers independent builds,
recursively loads aggregators and profile-selected modules, retains linked
external projects, chooses each project's bounded Maven wrapper, and supplies
the project model for a native UI consumer. It follows relative and local
repository parents with the original depth/cycle bounds, resolves property
references, inherits direct and managed dependencies, reads imported BOMs,
merges declared and lifecycle plugins, and computes Java compilation levels.

Plugin goals combine the original known-goal table, lifecycle bindings,
explicit executions, and `META-INF/maven/plugin.xml` from installed plugin
JARs. The version selection and timestamped snapshot lookup operate on the
local repository. The module also parses Maven's effective-POM and verbose
dependency-tree output, including transitive children, managed versions,
optional dependencies, conflicts, duplicates, and cycles.

Navigation uses byte ranges internally and returns UTF-16 editor positions.
It resolves local and inherited property definitions, managed dependency and
plugin versions, workspace artifacts, local repository artifacts, and
imported BOM declarations. A supplied `ModuleLoader` is evaluated lazily and
at most once within a navigation request. Managed-version gutter entries
share the same resolver and active-profile/JDK decisions.

Launch/model input tracking, linked-POM normalization, reactor membership,
external directories, and the transitive exclusions for unlinked projects
are also implemented. The model-loading code never launches Maven; the
source wrapper execution regression uses a small fixture script.

## Ownership and public entry points

Compile this module with **`v -ownership`**. Its implementation files use the
`_d_ownership.v` convention, and the non-ownership variant deliberately emits
a compile error. Owning DTOs implement `IClone` for independent copies;
parsers borrow input strings, resolver accessors borrow their receiver,
and option/string copies are explicit. Native archive entry and archive
handles are closed on every return path. No manual memory-management bypass
or unowned shared global cache is used.

The pinned V compiler (`f8d1a90`) can lose returned ownership inference for
arrays populated inside loops. Both `parse_effective_pom` and
`parse_effective_pom_in` call one private parser and deep-clone its result once
at their public return boundary. This adds one output copy and establishes
the owned result for both entry points, including empty results. Positive
and use-after-move checks cover both APIs with ownership mode enabled.

The source's mutex-protected process-global caches become reusable **owned
`Cache` instances**. Keep a cache per workspace and exclusively borrow it
on the worker handling that workspace. `Cache.plugin` retains successful
JAR descriptor reads, and `Cache.reactor_member_dirs` /
`Cache.reactor_external_dirs` retain reactor scans with their profile and
exclusion keys. Every observed POM is checked for size and modification
stamp before reuse. The native stat adapter preserves nanoseconds on Linux,
FreeBSD and macOS and FILETIME resolution on Windows. The same-named
module-level convenience functions create an independent cache; their
results match the retained-cache versions but they do not retain data
between separate calls. A model load shares one cache across its plugins.

Useful APIs include:

- `load`, `load_with`, `load_with_repo`, `load_with_linked`,
  `load_with_linked_jdk`, and `load_linked` for project models.
- `default_local_repo`, `local_repository_for`, `settings_profiles`, and `plugin_goal`
  for local Maven settings and launcher goals.
- `parse_effective_pom`, `parse_effective_pom_in`,
  `parse_dependency_tree`, and `interpolate` for owned parsed results.
- `goto_declaration*`, `property_declaration`, and `managed_declarations*`
  for editor navigation and gutters.
- `launch_inputs`, `model_inputs`, `build_files`, `normalize_linked_poms`,
  `external_pom_dirs`, reactor functions, and `UnlinkedProjects` methods
  for change tracking and import filtering.

The public Maven DTO fields retain the source's camelCase JSON field names
through V field annotations, including the dependency's `type` field.
No HTML, browser UI, or Rust/TypeScript UI implementation is included.
A native UI2 consumer can use these owned models directly.

## Dependencies and boundaries

All logic in the selected source file has concrete native definitions. No
selected-file function is replaced by a stub, and no external placeholder
is needed for the implemented entry points. Dependencies outside the
selected file are provided by small native adapters:

- `xml_d_ownership.v` is a forgiving, namespace-aware XML reader with byte
  spans, comments, entities, CDATA, processing instructions, and partial-tag
  recovery. V's `encoding.iconv` handles explicitly declared encodings and
  UTF-8/UTF-16 BOMs. **Compatibility boundary:** unmarked invalid UTF-8 is
  decoded as Windows-1252; the external Rust `chardetng` language-based
  encoding detector has not been ported. XML with an encoding declaration
  uses that declaration, including the source GBK regression.
- The filesystem discovery adapter uses the external source's bounded
  depth, ignored-directory, and no-directory-symlink rules. Canonicalization
  uses `os.real_path` for existing files and preserves the source spelling
  as a fallback for missing files.
- `MavenSettings` exposes the fields consumed by this selected file:
  `user_settings`, comma-separated `active_profiles`, `linked_projects`,
  and `unlinked_projects`; it applies the corresponding disabled-profile
  precedence. It is not a replacement for the entire IDE settings module.
- V's `compress.szip` reads/writes ZIP entries. The external `gradle`
  normalization helper is represented by native lexical path normalization.
- Rust's `completion` and `sources` submodules are outside this selected
  file. They are not imported by the translated core and are not claimed
  as translated here. No background synchronization, UI2 window, or JVM
  language-server integration is part of this module.

## Verification

`runtime_test.v` translates all 55 embedded Rust test scenarios and their
five named helpers. Additional regressions exercise retained reactor cache
invalidation after same-size edits and settings profile precedence. Fixtures
include the exact source parent/child XML constants and verbose dependency
tree text. The suite checks local POM, parent, property, BOM, profile/JDK,
dependency, plugin/JAR, wrapper, external-project, navigation, and exclusion
behavior without requiring a Maven installation or network access.

From the repository root, with a V compiler on `PATH`:

```sh
v -ownership -cc gcc -no-skip-unused -o bin/check_maven cmd/check_maven
bin/check_maven
v -ownership -cc gcc -o bin/maven_tests maven/runtime_test.v
bin/maven_tests
python3 scripts/audit_rust_ports.py
```

The source inventory audit proves source identity, mapping coverage, and
comment preservation. Regression tests provide behavioral evidence; the
inventory is not a proof that every possible Rust/V execution is equivalent.
`generate_mapping.py` refreshes this module's mapping and comment ledger
from the repository's independently scanned manifest.
