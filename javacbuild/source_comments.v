// Preserved comments from crates/ide-build/src/compile/single.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module javacbuild

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Single-file Java compilation with `javac` for the Recompile action (#2476).
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! A module build (`-pl … -am`) still walks every upstream module, and packaging
// @upstream-comment 4
// //! walks the whole reactor; compiling one file only needs that file's module
// @upstream-comment 5
// //! outputs plus its dependency classpath, which is much faster to assemble.
// @upstream-comment 6
// /// Output file of the `dependency:build-classpath` probe, relative to each module.
// @upstream-comment 7
// // Older records include undeclared reactor test outputs even in runtime classpaths.
// @upstream-comment 8
// /// `--release N` from JDK 9 on; older compilers only know `-source` / `-target`.
// @upstream-comment 9
// // Raw `javac` prints `path:line: error: …`, the same form Gradle forwards.
// @upstream-comment 10
// // Classes of the module that were never built (or are older than their source) are read
// @upstream-comment 11
// // from its sources; only `file` is written, so a test compile never puts main classes
// @upstream-comment 12
// // into test-classes.
// @upstream-comment 13
// /// The last resolved dependency classpath for one module and scope. A fingerprint
// @upstream-comment 14
// /// permits reuse during a build; NoBuild also uses records without one.
// @upstream-comment 15
// /// A `.java` source and the module build that compiles it.
// @upstream-comment 16
// /// Absolute module directory.
// @upstream-comment 17
// /// The source is under `src/test`: compile to test classes with the test classpath.
// @upstream-comment 18
// /// Absolute `target/classes` (or `target/test-classes`).
// @upstream-comment 19
// /// Reactor root building the module (owns the Maven command and options).
// @upstream-comment 20
// /// `-pl` value of the module relative to the reactor root; empty when the
// @upstream-comment 21
// /// module is the root itself.
// @upstream-comment 22
// /// `maven.compiler.release` (or equivalent) of the module's project.
// @upstream-comment 23
// /// Locates the linked Maven module owning a `.java` source file.
// @upstream-comment 24
// // The innermost project whose directory contains the file owns it; the
// @upstream-comment 25
// // aggregator root (`""`) is a prefix of everything, so take the longest match.
// @upstream-comment 26
// // An aggregator owns no sources itself: a file that only matches it
// @upstream-comment 27
// // belongs to no linked module.
// @upstream-comment 28
// // Test sources see the test classpath and compile into test classes.
// @upstream-comment 29
// /// The Maven reactor target for a launch module whose source file is not known yet.
// @upstream-comment 30
// /// `javac` for the module: its `JAVA_HOME`, else `PATH`.
// @upstream-comment 31
// /// Dependency classpath of the module: existing reactor class directories plus
// @upstream-comment 32
// /// `mvn dependency:build-classpath` (which resolves without compiling anything,
// @upstream-comment 33
// /// so `-am` stays cheap). Entries are platform-separated (`;` on Windows).
// @upstream-comment 34
// /// Runtime (or test) dependency classpath for a launch module.
// @upstream-comment 35
// ///
// @upstream-comment 36
// /// The Java language server runs on its own JDK, so its Maven model can select a
// @upstream-comment 37
// /// different JDK profile and dependency classifier than the project launch. Use the
// @upstream-comment 38
// /// same Maven process that builds the module instead.
// @upstream-comment 39
// /// Uses the last launch classpath, or probes dependencies without invoking the compile lifecycle.
// @upstream-comment 40
// /// [`module_classpath`] of `modules[0]`. The other modules, launched together with it
// @upstream-comment 41
// /// (#3971), share its Maven probe when they have no cached classpath, which leaves
// @upstream-comment 42
// /// theirs cached for their own launches.
// @upstream-comment 43
// // Another module's failure must not cost this launch its own probe.
// @upstream-comment 44
// /// A module whose classpath the Maven probe resolves, with its cache key and file.
// @upstream-comment 45
// /// One cache file per module and scope. Mirroring the module path keeps nested
// @upstream-comment 46
// /// modules and their different dependency scopes from overwriting each other.
// @upstream-comment 47
// /// Best-effort cache persistence. A failed write only costs one later Maven
// @upstream-comment 48
// /// probe, so the launch still succeeds even when the cache directory is unusable.
// @upstream-comment 49
// /// A cache entry stays valid while every file exists. Maven also emits reactor
// @upstream-comment 50
// /// output directories for modules with no classes, which may legitimately never be
// @upstream-comment 51
// /// created; the launch snapshot already supplies the module's classes in that case.
// @upstream-comment 52
// // Temp directories on macOS are commonly reached through `/var`, while Maven
// @upstream-comment 53
// // reports the canonical `/private/var` path. Compare against both spellings.
// @upstream-comment 54
// /// The classpath of each of `targets` (modules of one reactor) from one Maven probe.
// @upstream-comment 55
// // The reactor root among them builds every module.
// @upstream-comment 56
// // A launch build may only have reached `compile`. Running `compile` in this
// @upstream-comment 57
// // same Maven session lets the dependency plugin resolve Reactor siblings from
// @upstream-comment 58
// // their target/classes without paying for package-phase plugins.
// @upstream-comment 59
// // Maven reports reactor/dependency failures on stdout, not only stderr.
// @upstream-comment 60
// /// The classpath of `target` after a probe: its reactor class directories, then
// @upstream-comment 61
// /// the dependencies Maven wrote to the module's probe file.
// @upstream-comment 62
// // The module's own classes first: the file almost always uses classes next to it.
// @upstream-comment 63
// // Upstream reactor modules first: their freshly built classes shadow
// @upstream-comment 64
// // installed snapshots of the same artifacts.
// @upstream-comment 65
// // A dependency's tests are not exported with its main artifact. Any explicitly
// @upstream-comment 66
// // declared test artifact is supplied by Maven's resolved classpath below.
// @upstream-comment 67
// // With `-am` every visited module writes its own file; only this module's counts.
// @upstream-comment 68
// /// The `javac` step compiling `file` into `target`'s output directory.
// @upstream-comment 69
// /// The module's Java source folders that exist, generated ones included; test sources see
// @upstream-comment 70
// /// the main ones too.
// @upstream-comment 71
// /// Resolves the classpath and plans the `javac` invocation for one Java source.
// @upstream-comment 72
// /// Cancellable [`compile_file_plan`].
// @upstream-comment 73
// /// Whether `file` lies inside a linked Gradle project of `model`.
// @upstream-comment 74
// /// Resolves the compile classpath from Gradle and plans a single-file `javac` step.
// @upstream-comment 75
// // Test sources resolve their own and the main sources, without writing them.
// @upstream-comment 76
// // No `JAVA_HOME`: plain `javac` from `PATH`.
// @upstream-comment 77
// /// The classpath probe runs the project's Maven command with `-pl … -am`
// @upstream-comment 78
// /// `dependency:build-classpath`; the fake `mvnw` below only records its
// @upstream-comment 79
// /// arguments and writes a canned classpath file for the `-pl` module.
// @upstream-comment 80
// // Reactor class directories first, so fresh outputs shadow installed snapshots.
// @upstream-comment 81
// // The module's own classes come first once they exist.
// @upstream-comment 82
// /// Launches request Maven's matching scope without adding reactor test outputs.
// @upstream-comment 83
// /// Modules launched together resolve their classpaths in one Maven probe and leave
// @upstream-comment 84
// /// the others' cached; a probe another module breaks still resolves the first one.
// @upstream-comment 85
// // A probe another module breaks is retried for the first module alone.
// @upstream-comment 86
// // The first module's own failure stays its failure.
// @upstream-comment 87
// /// The launch classpath follows the Maven runner JDK and is reused until that
// @upstream-comment 88
// /// build input changes; the probe does not run packaging plugins.
// @upstream-comment 89
// // `dependency:build-classpath` reports reactor outputs as absolute paths. Keep
// @upstream-comment 90
// // the fake probe faithful so the cache's existence check sees the output.
// END UPSTREAM COMMENT AUDIT
