// Preserved comments from crates/ide-build/src/maven.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module maven

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Maven projects for the Maven tool window, read straight from `pom.xml`:
// @upstream-comment 2
// //! coordinates, `<modules>` (aggregators), profiles, plugins (declared plus
// @upstream-comment 3
// //! the default lifecycle bindings of the packaging) and direct dependencies.
// @upstream-comment 4
// //!
// @upstream-comment 5
// //! `${properties}` are resolved through the parent chain, which is followed
// @upstream-comment 6
// //! into the local repository (`~/.m2/repository`) when the parent is not in the
// @upstream-comment 7
// //! project, together with imported BOMs. Nothing here runs Maven: [`crate::sync`]
// @upstream-comment 8
// //! later replaces plugins and dependencies with the effective build.
// @upstream-comment 9
// /// Lets the IDE's own Maven runs (Reload, Build) use what the local repository already
// @upstream-comment 10
// /// has. Maven 3.9 re-resolves an artifact whose recorded origin repository (`_remote.repositories`)
// @upstream-comment 11
// /// isn't declared in the build, such as a vendor jar downloaded through another project or
// @upstream-comment 12
// /// installed by hand, and fails when no declared repository has it. Tracking under another
// @upstream-comment 13
// /// file name makes such artifacts count as locally installed. Maven goals the user runs keep
// @upstream-comment 14
// /// plain Maven's behaviour.
// @upstream-comment 15
// /// Phases shown under "Lifecycle" (IDEA's default list).
// @upstream-comment 16
// /// Pre-order: every aggregator comes before its modules.
// @upstream-comment 17
// /// Profiles declared by any project, first declaration wins.
// @upstream-comment 18
// /// When the effective build was last read (Unix ms); `None` = only the static POM parse.
// @upstream-comment 19
// /// Build files changed since that sync.
// @upstream-comment 20
// /// Owning project folder when displayed in a workspace.
// @upstream-comment 21
// /// Project-relative, `/`-separated (`pom.xml`, `core/pom.xml`).
// @upstream-comment 22
// /// Project-relative directory; `""` = the project root.
// @upstream-comment 23
// /// `<name>` (resolved), else the artifactId.
// @upstream-comment 24
// /// `groupId:artifactId:version` of the parent POM.
// @upstream-comment 25
// /// `pom` paths of this aggregator's modules.
// @upstream-comment 26
// /// Listed as a module of another project here.
// @upstream-comment 27
// /// Profile ids declared in this POM.
// @upstream-comment 28
// /// Java feature version the project compiles for (`maven.compiler.release`, `java.version`…).
// @upstream-comment 29
// /// Maven launcher: the nearest `mvnw` (absolute), else `mvn`. Inside the opened
// @upstream-comment 30
// /// project the search stops at its root; outside it, the search stops before
// @upstream-comment 31
// /// that root so a linked project keeps its own wrapper.
// @upstream-comment 32
// /// Options before the goals (`-s`, `-Dmaven.repo.local=`); filled in by the shell from settings.
// @upstream-comment 33
// /// Environment for runs (`JAVA_HOME` of the matching JDK); filled in by the shell.
// @upstream-comment 34
// /// Goal prefix (`clean`, `spring-boot`): goals run as `<prefix>:<goal>`.
// @upstream-comment 35
// /// Sorted goal names.
// @upstream-comment 36
// /// `jar`, `pom`, `test-jar`…
// @upstream-comment 37
// /// Transitive dependencies (only after a sync).
// @upstream-comment 38
// /// Why Maven left this occurrence out of the resolved graph (`dependency:tree -Dverbose`).
// @upstream-comment 39
// /// The version that won when `omitted` is `Conflict`.
// @upstream-comment 40
// /// The version requested before `<dependencyManagement>` replaced it.
// @upstream-comment 41
// /// Part of the resolved graph (not a verbose-tree placeholder for an omitted occurrence).
// @upstream-comment 42
// /// Why a dependency occurrence is not part of the resolved graph.
// @upstream-comment 43
// /// Another occurrence of the same version is nearer the root.
// @upstream-comment 44
// /// Another version is nearer the root (or declared first) and wins.
// @upstream-comment 45
// /// The artifact depends on itself through this path.
// @upstream-comment 46
// /// Owning project folder when displayed in a workspace.
// @upstream-comment 47
// // ---------------------------------------------------------------- raw POM
// @upstream-comment 48
// /// Goals bound by `<executions>`.
// @upstream-comment 49
// /// `<activation><jdk>` (the common `1.8`, `21` and `[17,)` forms).
// @upstream-comment 50
// /// `maven-compiler-plugin` `<release>` / `<source>` of `<build><plugins>`, else of
// @upstream-comment 51
// /// `<pluginManagement>`.
// @upstream-comment 52
// /// Child modules of a project or profile: `<modules>` (model 4.0.0) plus `<subprojects>`,
// @upstream-comment 53
// /// which Maven 4 (model 4.1.0) uses instead.
// @upstream-comment 54
// /// `maven-compiler-plugin` `<release>` / `<source>` among the plugins at `path`.
// @upstream-comment 55
// // `<relativePath/>` (empty) means "look it up in the repository".
// @upstream-comment 56
// // ---------------------------------------------------------------- properties
// @upstream-comment 57
// /// Replaces `${key}` with `props[key]` (also `pom.x` → `project.x`, `env.X`), repeatedly
// @upstream-comment 58
// /// for nested references; unknown keys are kept as written.
// @upstream-comment 59
// // ---------------------------------------------------------------- inheritance
// @upstream-comment 60
// /// Everything a POM inherits, with raw (uninterpolated) values: Maven interpolates
// @upstream-comment 61
// /// after inheritance, so `${project.version}` in a parent means the child's version.
// @upstream-comment 62
// /// The nearest `maven-compiler-plugin` `<release>` / `<source>`: a module usually
// @upstream-comment 63
// /// inherits its compiler level from the parent's (managed) plugin configuration.
// @upstream-comment 64
// /// `<id>`, `activeByDefault`: profiles of the POM and its ancestors —
// @upstream-comment 65
// /// Maven lets a child enable a parent's profiles with `-P`.
// @upstream-comment 66
// /// The chosen profiles (`-P` entries; `!id` / `-id` deactivates).
// @upstream-comment 67
// /// The JDK Maven runs on, for `<activation><jdk>` profiles.
// @upstream-comment 68
// /// `~/.m2/repository`, or `<localRepository>` from `~/.m2/settings.xml`.
// @upstream-comment 69
// /// The user `settings.xml` a build reads: the configured one (`~/` and project-relative
// @upstream-comment 70
// /// paths allowed), else `~/.m2/settings.xml`.
// @upstream-comment 71
// /// The profiles a `settings.xml` defines, for the Profiles list beside the POMs' own (as
// @upstream-comment 72
// /// IDEA lists them): checked by default when `<activeProfiles>` names them or they are
// @upstream-comment 73
// /// `activeByDefault`.
// @upstream-comment 74
// /// `<localRepository>` of a settings file, when it names one: the repository a build
// @upstream-comment 75
// /// with `-s <file>` resolves into, which is not necessarily the user's default.
// @upstream-comment 76
// /// The local repository a Maven run with these options resolves into: `-Dmaven.repo.local=`
// @upstream-comment 77
// /// first, then `<localRepository>` of the `-s` settings, then the user's default.
// @upstream-comment 78
// /// A goal of the IDE's own (`help:evaluate`, `dependency:build-classpath`, …) by its plugin's
// @upstream-comment 79
// /// coordinates rather than its prefix: offline, Maven resolves a prefix only from group metadata
// @upstream-comment 80
// /// in the local repository, which a repository filled from a private mirror often lacks even when
// @upstream-comment 81
// /// the plugin itself is there. Uses the newest 3.x version already in `repo`, so nothing is
// @upstream-comment 82
// /// downloaded, else a pinned one.
// @upstream-comment 83
// /// The newest release of `org.apache.maven.plugins:<artifact>` whose jar is in `repo`,
// @upstream-comment 84
// /// from major version `min_major` up.
// @upstream-comment 85
// /// The active profiles of a POM: chosen ones, JDK-activated ones, and the
// @upstream-comment 86
// /// `activeByDefault` ones not turned off while another profile is active.
// @upstream-comment 87
// /// The parent POM file of the POM in `dir`: in the project via `relativePath`
// @upstream-comment 88
// /// (default `../pom.xml`) when its coordinates match, else in the local repository.
// @upstream-comment 89
// /// What the POM at `path` hands down to its children (its parents' plus its own).
// @upstream-comment 90
// // Managed dependencies: own entries win; imported BOMs fill the gaps.
// @upstream-comment 91
// /// Managed dependencies of a BOM, interpolated with the BOM's own properties.
// @upstream-comment 92
// /// Properties visible in `pom`: inherited and own `<properties>` plus `project.*` built-ins.
// @upstream-comment 93
// /// Files and source/resource trees consumed by a launch build. Unresolved custom
// @upstream-comment 94
// /// roots disable reuse rather than silently omitting an input.
// @upstream-comment 95
// /// The POM chains (with imported BOMs) of `projects` and the files their profiles activate
// @upstream-comment 96
// /// on: what Maven's model of them is built from, without their sources.
// @upstream-comment 97
// // Profile activation may depend on the presence of an otherwise unrelated file.
// @upstream-comment 98
// // A source root under Maven's build directory is generated by the build itself.
// @upstream-comment 99
// // Skip it without resolving the property: `<build><directory>` may be custom, and
// @upstream-comment 100
// // hashing its rewritten files would make every launch look changed.
// @upstream-comment 101
// // Other properties can be overridden by -D, profiles or settings. Without
// @upstream-comment 102
// // Maven's effective model, leave them unresolved to conservatively disable reuse.
// @upstream-comment 103
// // Conventional generated sources under target are also build outputs.
// @upstream-comment 104
// // Include all conventional language/resource roots, including nonstandard files under src.
// @upstream-comment 105
// // Also track imported BOMs read while resolving inheritance.
// @upstream-comment 106
// // ---------------------------------------------------------------- plugins
// @upstream-comment 107
// /// `maven-clean-plugin` → `clean`, `spring-boot-maven-plugin` → `spring-boot`.
// @upstream-comment 108
// /// Goals of every plugin jar read so far, by the path of that jar.
// @upstream-comment 109
// /// `<goal>` names of the plugin descriptor inside its jar (`META-INF/maven/plugin.xml`),
// @upstream-comment 110
// /// which is where Maven itself takes the list `plugin:help` prints. Empty when the jar
// @upstream-comment 111
// /// is not in the local repository yet.
// @upstream-comment 112
// // Keyed by the jar itself, not by its coordinates: a repository can be replaced
// @upstream-comment 113
// // between runs, and a test's empty repository must not answer for another's.
// @upstream-comment 114
// // One `push` per group segment: the layout is `<repo>/<group as directories>/…` on
// @upstream-comment 115
// // every platform, Windows' separator included.
// @upstream-comment 116
// // A failed read is not remembered: the jar may be half written by Maven right now.
// @upstream-comment 117
// /// The plugin's jar in its version directory: `<artifactId>-<version>.jar`, or — for a
// @upstream-comment 118
// /// SNAPSHOT installed from a repository, whose file name carries a timestamp — the newest
// @upstream-comment 119
// /// `<artifactId>-*.jar` that is neither sources nor javadoc.
// @upstream-comment 120
// /// Goals of well-known plugins, for a jar that is not in the local repository yet.
// @upstream-comment 121
// /// Plugins Maven binds to the default lifecycle of `packaging` (plus clean and site).
// @upstream-comment 122
// /// A plugin as shown in the tree: the goals its jar declares, the ones known by name for
// @upstream-comment 123
// /// the common plugins, and the ones the project binds in `<executions>`, sorted. IDEA lists
// @upstream-comment 124
// /// a plugin's goals the same way, which is why a plugin outside the table (checkstyle, say)
// @upstream-comment 125
// /// still shows every goal it offers instead of only the bound one.
// @upstream-comment 126
// // An unresolved `${…}` version names no jar: the table and the bound goals stand in.
// @upstream-comment 127
// // ---------------------------------------------------------------- loading
// @upstream-comment 128
// /// The POMs that are not modules of another one: the root `pom.xml`, else the
// @upstream-comment 129
// /// shallowest `pom.xml` of each branch (a folder holding several builds). An
// @upstream-comment 130
// /// aggregate POM directly inside `src/` counts too (issue #1001: `src/pom.xml`
// @upstream-comment 131
// /// with its modules beside it, `src/app/pom.xml` and so on).
// @upstream-comment 132
// /// Whether `root` holds a Maven build (cheap: the same search as [`load`] without parsing).
// @upstream-comment 133
// /// The `mvnw` nearest to `dir`. Inside `root` the walk stops at `root`. Outside it,
// @upstream-comment 134
// /// the walk stops before entering `root` or any ancestor of `root`: a sibling project
// @upstream-comment 135
// /// keeps its own wrapper, and the search does not continue to the filesystem root.
// @upstream-comment 136
// // `parent` inside the opened project, or an ancestor of it (the common parent,
// @upstream-comment 137
// // then the filesystem root). Stop before inspecting those.
// @upstream-comment 138
// /// Reads every Maven project under `root` from its POMs (no Maven run).
// @upstream-comment 139
// /// [`load`] with the POMs `settings` link (Add Maven Projects).
// @upstream-comment 140
// /// Maven `<activation><jdk>` matching for the forms used by real POMs: exact/prefix
// @upstream-comment 141
// /// (`21`, `1.8`), negation (`!21`) and major-version ranges (`[17,)`).
// @upstream-comment 142
// /// The `-P` entries' choice for profile `id`: on, off (`!id` / `-id`), or none (the last wins).
// @upstream-comment 143
// /// The `pom.xml` files `linked` names. Each entry is used as written (project-relative,
// @upstream-comment 144
// /// `../sibling/pom.xml`, or absolute) and canonicalized; a path that is not an existing
// @upstream-comment 145
// /// `pom.xml` is skipped. Nothing here lists a directory or walks parents looking for builds.
// @upstream-comment 146
// /// Identity of `path` (both canonical) within `root`: project-relative inside it,
// @upstream-comment 147
// /// otherwise the absolute path with forward slashes.
// @upstream-comment 148
// /// Canonical `pom.xml` paths named by `linked`, keyed by the spelling to store and to
// @upstream-comment 149
// /// show so unlink removes the same entry settings hold. The first spelling wins.
// @upstream-comment 150
// /// Stable, deduplicated form of `poms` for `languages.java.maven.linkedProjects`.
// @upstream-comment 151
// /// An existing `pom.xml` inside `root` is project-relative; one outside it is the
// @upstream-comment 152
// /// canonical absolute path. Spellings of the same file (`../B/pom.xml`, an absolute
// @upstream-comment 153
// /// path, a symlink) collapse to one entry. A path that exists and is not a `pom.xml`
// @upstream-comment 154
// /// is dropped. A `pom.xml` that cannot be resolved yet is kept, so a link is not
// @upstream-comment 155
// /// discarded while its volume is offline. No directory is scanned.
// @upstream-comment 156
// /// Directories of linked `pom.xml` files that sit outside `root` (the opened project
// @upstream-comment 157
// /// stays the root). Callers keep the outermost directory only. Modules a POM declares
// @upstream-comment 158
// /// outside its own directory are not included: a linked file cannot widen the indexed
// @upstream-comment 159
// /// tree to an arbitrary path.
// @upstream-comment 160
// /// The POM files a reactor walk read or looked for, the module folders it found outside the
// @upstream-comment 161
// /// root, and the folders of every project in the reactor (canonical, the root's first).
// @upstream-comment 162
// /// Folders of the modules that the reactor of `root/pom.xml` lists outside `root`
// @upstream-comment 163
// /// (`<module>../service-a</module>`), with their own modules in turn, including those of
// @upstream-comment 164
// /// the active `profiles`. An `unlinked` POM leaves out its modules too. A folder that
// @upstream-comment 165
// /// holds `root` (`<module>..</module>`) is not a module beside the project and is skipped.
// @upstream-comment 166
// /// Callers keep the outermost directory only. Memoized on the POMs' modification times and
// @upstream-comment 167
// /// sizes: content roots are read on hot paths (every references search, Find in Files).
// @upstream-comment 168
// /// Folders of every project in the reactor of `root/pom.xml` (canonical): `root` itself and its
// @upstream-comment 169
// /// modules, theirs in turn, including those of the active `profiles`. A POM elsewhere below `root`
// @upstream-comment 170
// /// that no `<module>` reaches is a separate build.
// @upstream-comment 171
// /// Reads only the POMs the reactor lists (no parent resolution and no directory walk).
// @upstream-comment 172
// /// Whether `root` holds a Maven build or the settings link one inside it.
// @upstream-comment 173
// /// The model with the chosen `profiles` (`-P` entries; `!id` deactivates: their modules,
// @upstream-comment 174
// /// dependencies and properties are part of the model, those turned off are not) and the
// @upstream-comment 175
// /// `linked` POMs (Add Maven Projects): builds that no reactor lists, shown as independent
// @upstream-comment 176
// /// top-level projects, including a `pom.xml` outside the opened root. A linked POM that
// @upstream-comment 177
// /// turns out to be a module of the root reactor stays that module. The same canonical file
// @upstream-comment 178
// /// is loaded once, so a cycle or a second spelling does not duplicate it or edit either POM.
// @upstream-comment 179
// /// [`load_with_linked`] with the JDK Maven runs on, so `<activation><jdk>`
// @upstream-comment 180
// /// profiles contribute the same modules, properties and management as the build.
// @upstream-comment 181
// // Canonical POM → its project, for a module listed again by a later aggregator.
// @upstream-comment 182
// // (pom, aggregated); the root reactor and its modules come before linked POMs.
// @upstream-comment 183
// // (pom, listed by): a module carries the top-level project its chain started from and
// @upstream-comment 184
// // whether the aggregator listing it lies inside the opened root.
// @upstream-comment 185
// // Found as a top-level POM first, then listed by an aggregator elsewhere
// @upstream-comment 186
// // (`<module>../</module>` of `parent/pom.xml`): it is that aggregator's module.
// @upstream-comment 187
// // Not when the chain leads back to where it started (a cycle), and not for an
// @upstream-comment 188
// // aggregator outside the opened root: a linked sibling does not take it over.
// @upstream-comment 189
// // The project can activate the profiles of its own POM and its ancestors'.
// @upstream-comment 190
// /// Shared linkage decision for every Maven consumer, including modules outside a reactor directory.
// @upstream-comment 191
// /// The POMs the Java language server should import when an unlinked POM is a module of a
// @upstream-comment 192
// /// linked reactor, else `None` (excluding the unlinked directories is enough then).
// @upstream-comment 193
// ///
// @upstream-comment 194
// /// jdtls imports an aggregator together with all of its modules, whatever its import
// @upstream-comment 195
// /// exclusions say, so a reactor keeping an unlinked module is left out; its other linked
// @upstream-comment 196
// /// modules are listed on their own. Such an aggregator (`pom` packaging) has no sources.
// @upstream-comment 197
// // Whether `pom`'s module tree reaches an unlinked POM.
// @upstream-comment 198
// // Keep a drive letter (`C:`) and a leading `..` that has nothing to climb.
// @upstream-comment 199
// /// Every POM of the model (for change detection).
// @upstream-comment 200
// /// Projects and their plugins / dependencies from `mvn help:effective-pom` output
// @upstream-comment 201
// /// (`<project>` or `<projects>`), keyed `groupId:artifactId`.
// @upstream-comment 202
// /// The same, with the local repository the project actually builds against (a
// @upstream-comment 203
// /// `-Dmaven.repo.local` of the build, say): the plugin goals come from jars there,
// @upstream-comment 204
// /// rather than from the user's default one.
// @upstream-comment 205
// /// `g:a:type[:classifier]:version[:scope]` from a `dependency:tree` line, with the
// @upstream-comment 206
// /// `-Dverbose` annotations: `(g:a:jar:1:compile - omitted for conflict with 2)`,
// @upstream-comment 207
// /// `g:a:jar:1:compile (version managed from 0.9)`, `(optional)`.
// @upstream-comment 208
// // A parenthesised line is always an omitted occurrence, even with an unknown reason.
// @upstream-comment 209
// /// Dependency trees from `mvn dependency:tree` console output, keyed `groupId:artifactId`
// @upstream-comment 210
// /// of the module; each value is the module's direct dependencies with their transitive ones.
// @upstream-comment 211
// // The module's own coordinates; Maven may log other lines first ("Loaded … prefixes").
// @upstream-comment 212
// // Tree lines: depth = 3 characters of `|  ` / `   ` per level before `+- ` / `\- `.
// @upstream-comment 213
// // ---------------------------------------------------------------- goto declaration
// @upstream-comment 214
// /// What a go-to-declaration in a POM found, and where.
// @upstream-comment 215
// /// Absolute path of the file with the declaration: the POM itself, or a parent
// @upstream-comment 216
// /// POM of the local repository when the definition is inherited from one.
// @upstream-comment 217
// /// What was found.
// @upstream-comment 218
// /// The declaration as named for the user (`example.version`, `com.example:example-lib`).
// @upstream-comment 219
// /// The kind of declaration a POM go-to-declaration found.
// @upstream-comment 220
// /// A `<properties>` entry of the POM or one of its parents.
// @upstream-comment 221
// /// A `<dependencyManagement>` entry providing the dependency's version.
// @upstream-comment 222
// /// A `<pluginManagement>` entry providing the plugin's version.
// @upstream-comment 223
// /// The POM of the artifact itself: a project module's, else the local repository's.
// @upstream-comment 224
// /// A dependency or plugin whose version comes from a management declaration.
// @upstream-comment 225
// /// 0-based line of the `<dependency>` or `<plugin>` declaration.
// @upstream-comment 226
// /// The interpolated version the management entry provides, when it has one.
// @upstream-comment 227
// /// The management entry, possibly in a parent POM or an imported BOM.
// @upstream-comment 228
// /// Resolution settings shared by POM navigation and managed-version gutters.
// @upstream-comment 229
// /// `-P` choices that decide which profile's management and properties apply.
// @upstream-comment 230
// /// Maven's runtime JDK major, for `<activation><jdk>`.
// @upstream-comment 231
// /// A Maven project of the workspace, for going to a dependency on it.
// @upstream-comment 232
// /// The coordinates that select a `<dependencyManagement>` entry. Type and
// @upstream-comment 233
// /// classifier participate because Maven can manage the same artifact in several
// @upstream-comment 234
// /// classifier-specific variants (the common `jdk8` / `jdk21` setup).
// @upstream-comment 235
// /// A management declaration plus the version it supplies, used to resolve the
// @upstream-comment 236
// /// artifact POM for dependencies that omit `<version>`.
// @upstream-comment 237
// /// Byte offset of `pos` (0-based line / UTF-16 column), clamped to `text`.
// @upstream-comment 238
// /// 0-based line / UTF-16 column of byte offset `at`.
// @upstream-comment 239
// /// The `${property}` reference covering byte offset `at`: its name and the span of
// @upstream-comment 240
// /// the whole reference. `None` when `at` is outside one (a closing `${…}` before it
// @upstream-comment 241
// /// ends the search: references do not nest).
// @upstream-comment 242
// // `at` may sit on the `$` itself.
// @upstream-comment 243
// /// The elements containing `at`, from the root down to the innermost one.
// @upstream-comment 244
// /// The `<groupId>` / `<artifactId>` of a dependency or plugin element, with the
// @upstream-comment 245
// /// plugin default (`org.apache.maven.plugins`) applied.
// @upstream-comment 246
// /// The go-to-declaration target at `pos` (0-based line / UTF-16 column) of the POM
// @upstream-comment 247
// /// `text` stored at `path` (the current buffer text when the file is open): a
// @upstream-comment 248
// /// `${property}` reference to the `<properties>` entry that defines it along the
// @upstream-comment 249
// /// parent chain, or a dependency / plugin to the `<dependencyManagement>` /
// @upstream-comment 250
// /// `<pluginManagement>` entry that provides its version (a parent POM, followed into
// @upstream-comment 251
// /// the local repository when it is not in the project). `None` when there is no
// @upstream-comment 252
// /// resolvable declaration here.
// @upstream-comment 253
// /// The declaration of the property `name` in the pom at `path`, for files it configures
// @upstream-comment 254
// /// outside the pom itself (a YAML resource's `@name@`): the first `<properties>` entry
// @upstream-comment 255
// /// along the parent chain declaring it, `project.*` built-ins included.
// @upstream-comment 256
// /// [`goto_declaration`], where a `<parent>` and a dependency or plugin whose version no
// @upstream-comment 257
// /// management entry provides (or a management entry itself) go to the artifact's own
// @upstream-comment 258
// /// POM: the project module among `modules` with its coordinates, else the local
// @upstream-comment 259
// /// repository's POM of its version.
// @upstream-comment 260
// /// [`goto_declaration_in`] with the active profiles and Maven runtime JDK that decide
// @upstream-comment 261
// /// profile properties and `<dependencyManagement>` entries.
// @upstream-comment 262
// // The build model is expensive to assemble and most navigation targets do not
// @upstream-comment 263
// // need it (properties, parent POMs in the local repository, BOM imports), so
// @upstream-comment 264
// // only read it when a project module can be the answer.
// @upstream-comment 265
// // A management entry itself describes an artifact (a BOM import, for example),
// @upstream-comment 266
// // not a declaration whose version is inherited from another management entry.
// @upstream-comment 267
// // IDEA's Ctrl/Cmd-click on a coordinate opens the artifact POM. A dependency on a
// @upstream-comment 268
// // reactor module therefore opens that module even when the root POM also manages
// @upstream-comment 269
// // its version. If the artifact POM is unavailable, the management entry remains a
// @upstream-comment 270
// // useful fallback instead of leaving the coordinate without navigation.
// @upstream-comment 271
// // An explicit version wins over dependencyManagement. If its artifact POM is not
// @upstream-comment 272
// // available, never navigate to a management entry for a different version.
// @upstream-comment 273
// /// Where every unversioned direct dependency / plugin gets its version. These are
// @upstream-comment 274
// /// the gutter markers IDEA labels "Navigate to managing dependency"; a declaration
// @upstream-comment 275
// /// with its own `<version>` is intentionally absent because that value wins.
// @upstream-comment 276
// /// [`managed_declarations`] with active profiles and the Maven runtime JDK.
// @upstream-comment 277
// /// The `<parent>` target: the POM found through `relativePath` / the local repository,
// @upstream-comment 278
// /// else a project module from another opened build with the same coordinates.
// @upstream-comment 279
// // Prefer the source POM when the parent is another project in the workspace;
// @upstream-comment 280
// // an installed copy in the local repository is only the fallback. A stale module
// @upstream-comment 281
// // entry must not hide that fallback when its file has since disappeared.
// @upstream-comment 282
// /// The artifact's own POM for a dependency or plugin element `e`.
// @upstream-comment 283
// /// A versioned dependency resolves only to the workspace module with the same
// @upstream-comment 284
// /// version; unresolved/property versions fall back to coordinates alone.
// @upstream-comment 285
// /// The POM at `path` as a target, at its `<artifactId>`.
// @upstream-comment 286
// /// The parent POMs of the POM in `text` at `path`, child-first (its `<parent>` refs,
// @upstream-comment 287
// /// via `relativePath` in the project or the local repository), with their texts.
// @upstream-comment 288
// /// The properties visible in the POM at `chain[i]`: inherited (its parents' and
// @upstream-comment 289
// /// ancestors' own entries) plus its own, and the `project.*` built-ins.
// @upstream-comment 290
// /// Where the property `name` is declared: the `project.*` built-ins go to their
// @upstream-comment 291
// /// coordinate elements, the rest to the first `<properties>` entry along the parent
// @upstream-comment 292
// /// chain declaring it (a child's definition wins over a parent's; an active
// @upstream-comment 293
// /// profile's counts as the POM's own). The winner's path, element range and name.
// @upstream-comment 294
// // `project.parent.*` (and the legacy `parent.*` spellings) are declared by the
// @upstream-comment 295
// // clicked POM's own `<parent>` section.
// @upstream-comment 296
// // No other `project.parent.*` property has a declaration.
// @upstream-comment 297
// // Built-in coordinates (`project.artifactId`, and the bare `@artifactId@`
// @upstream-comment 298
// // shorthand resource filtering resolves the same way): the POM's own element,
// @upstream-comment 299
// // else the first ancestor declaring one. Any other name under `project.` is a
// @upstream-comment 300
// // custom property (`project.port`, `project.servlet.path`), which the
// @upstream-comment 301
// // `<properties>` lookup below resolves.
// @upstream-comment 302
// // `project.basedir`, `project.build.directory`… have no element of their own.
// @upstream-comment 303
// // The bare shorthand of a built-in; a custom property of that name wins.
// @upstream-comment 304
// /// A property of `<properties>`: the first POM of the chain (child-first) that
// @upstream-comment 305
// /// declares it, at project level or in an active profile.
// @upstream-comment 306
// // Project level first, then the first active profile declaring the property.
// @upstream-comment 307
// /// The `<dependencyManagement>` / `<pluginManagement>` entry providing the version
// @upstream-comment 308
// /// of the dependency / plugin element `e`. Direct entries in the current POM win,
// @upstream-comment 309
// /// then its imported BOMs, then the same order in each parent (the nearest model
// @upstream-comment 310
// /// wins). Coordinates include type and classifier, matching Maven's management key.
// @upstream-comment 311
// /// State shared by the recursive management lookup: visited BOMs prevent import
// @upstream-comment 312
// /// cycles, and the module loader stays lazy until a project BOM is encountered.
// @upstream-comment 313
// // Profile entries overlay the POM's base model; later active profiles win.
// @upstream-comment 314
// // An imported BOM contributes management entries at the importing POM's
// @upstream-comment 315
// // position, so direct entries above win; profile imports overlay the base.
// @upstream-comment 316
// // An import without a version can't be resolved; the remaining imports and parents still can.
// @upstream-comment 317
// // A source module is authoritative over an installed copy: the local
// @upstream-comment 318
// // repository may be stale or may not contain current workspace edits.
// @upstream-comment 319
// /// Maven's dependency-management key: group, artifact, type (default `jar`) and
// @upstream-comment 320
// /// classifier all have to match. Plugins are keyed by group and artifact.
// @upstream-comment 321
// /// The range of element `e` in `text`.
// @upstream-comment 322
// /// `parent_chain` returns paths normalized by `dunce::canonicalize`, so the
// @upstream-comment 323
// /// expected values compared against them must go through the same call: the
// @upstream-comment 324
// /// temp dirs sit behind symlinks on macOS (`/var` → `/private/var`) and under
// @upstream-comment 325
// /// an 8.3 short name on Windows, and raw paths would not match on those runners.
// @upstream-comment 326
// /// A plugin jar in `repo` whose descriptor declares `goals`.
// @upstream-comment 327
// // A settings file that names none leaves Maven's default alone.
// @upstream-comment 328
// // No repository known: a pinned version, still by coordinates.
// @upstream-comment 329
// // Without that repository the plugin is unknown: only what the project binds.
// @upstream-comment 330
// // A sibling sources jar must not win.
// @upstream-comment 331
// /// Add Maven Projects: a POM inside the project that no reactor lists becomes an
// @upstream-comment 332
// /// independent top-level project; one the root reactor lists stays its module.
// @upstream-comment 333
// // Deeper than the folder search reaches: only the link makes it a Maven project.
// @upstream-comment 334
// /// A sibling Maven project is linked beside the opened root. Its reactor, including a
// @upstream-comment 335
// /// module that points back at the opened project, is read once. Neither POM is rewritten,
// @upstream-comment 336
// /// and only the linked project's directory is an extra content root — not the common
// @upstream-comment 337
// /// parent and not a module that lives outside that directory.
// @upstream-comment 338
// /// The launcher recorded on an external project is that project's wrapper, and
// @upstream-comment 339
// /// running it uses the external directory as the working directory.
// @upstream-comment 340
// /// #2877: an aggregator in a subfolder lists the root POM as `../`; linked, it holds every
// @upstream-comment 341
// /// module, the root one included, under the same POM paths the projects have.
// @upstream-comment 342
// // A cycle (the root lists the aggregator, which lists the root) keeps the root on top.
// @upstream-comment 343
// // Choosing another profile of the POM turns its activeByDefault one off (as `-P` does).
// @upstream-comment 344
// // `-Pjdk8` on the module activates the parent's profile, so it is listed.
// @upstream-comment 345
// // Issue #2439: a GBK `pom.xml` is not valid UTF-8; it must still load
// @upstream-comment 346
// // instead of vanishing as "No maven project".
// @upstream-comment 347
// // Issue #1001: `src/pom.xml` aggregating modules under `src/` is recognized,
// @upstream-comment 348
// // with its modules loaded — while `src` stays unsearched otherwise.
// @upstream-comment 349
// /// `mvn org.apache.maven.plugins:maven-dependency-plugin:3.8.1:tree -Dverbose` on a project
// @upstream-comment 350
// /// whose libraries ask for different commons-lang3 / commons-text / guava versions.
// @upstream-comment 351
// // (line, omitted, conflict winner, managed from, optional)
// @upstream-comment 352
// // ---------------------------------------------------- goto declaration
// @upstream-comment 353
// /// The position of the first character of `needle` (a click on it).
// @upstream-comment 354
// /// A parent POM and a child of it in `tmp`: the parent at `tmp/pom.xml`, the
// @upstream-comment 355
// /// child at `tmp/app/pom.xml` (found through the default `../pom.xml`).
// @upstream-comment 356
// // `${project.basedir}` has no element and no custom property: still nothing.
// @upstream-comment 357
// // `@artifactId@` in a filtered resource resolves to the own coordinate.
// @upstream-comment 358
// // A custom property of the bare name wins over the shorthand. The click
// @upstream-comment 359
// // sits inside the reference: the second one's `$` is behind the first's
// @upstream-comment 360
// // closing `}`, which `property_ref_at` does not take for the `$` itself.
// @upstream-comment 361
// // The property is declared nowhere along the chain.
// @upstream-comment 362
// // The dependency names its own version and no local repository has its POM.
// @upstream-comment 363
// // A management entry declares the version; its artifact's POM is not at hand either.
// @upstream-comment 364
// // Offsets beyond the document, and non-POM documents, find nothing.
// @upstream-comment 365
// // A BOM import in <dependencyManagement> opens the BOM from the local repository.
// @upstream-comment 366
// // A dependency on a project module opens the module's POM.
// @upstream-comment 367
// // The <parent> section opens the parent POM.
// @upstream-comment 368
// // r ─┬─ x
// @upstream-comment 369
// //    ├─ y ─┬─ y/y1
// @upstream-comment 370
// //    │     └─ y/y2
// @upstream-comment 371
// //    └─ z          other/ is a separate root.
// @upstream-comment 372
// // Nothing unlinked, or whole roots: the import exclusions do it.
// @upstream-comment 373
// // A module of a linked reactor: every other linked POM, minus the aggregators above it.
// END UPSTREAM COMMENT AUDIT
