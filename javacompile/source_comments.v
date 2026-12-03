// Preserved comments from crates/ide-build/src/compile/mod.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module javacompile

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Build › Build Project / Rebuild / Build Module / Build Artifacts: picks the
// @upstream-comment 2
// //! build system of the project (or of the file's module), runs it in the
// @upstream-comment 3
// //! background with cancellation and parses the compiler output into messages
// @upstream-comment 4
// //! for the Build tool window, the Problems view and the editor.
// @upstream-comment 5
// /// Diagnostics source of build messages in the Problems view and the editor.
// @upstream-comment 6
// /// Incremental compile of sources and tests.
// @upstream-comment 7
// /// Clean, then build.
// @upstream-comment 8
// /// Package the outputs (`package`, `assemble`, `cargo build --release`, `npm run build`).
// @upstream-comment 9
// /// A Java project without a build tool, compiled from its Project Structure.
// @upstream-comment 10
// /// One command of a build.
// @upstream-comment 11
// /// Folders created before the command runs (a compiler's output).
// @upstream-comment 12
// /// Work done in the IDE instead of a command, with its console title.
// @upstream-comment 13
// /// A CMake configure/build invocation, parsed as compiler output in the Build view.
// @upstream-comment 14
// /// The command line as echoed in the console.
// @upstream-comment 15
// /// Tree root title: `demo` / `Build module 'core'`.
// @upstream-comment 16
// /// A compiler message in IDE coordinates (0-based line, UTF-16 column).
// @upstream-comment 17
// /// Absolute path; `None` for messages about the build itself.
// @upstream-comment 18
// /// The build starts: its tree root.
// @upstream-comment 19
// /// A command starts (echoed in the console).
// @upstream-comment 20
// /// Console output (one or more lines, each ending in `\n`).
// @upstream-comment 21
// /// Status bar progress; `fraction` 0..1 or `None` when indeterminate.
// @upstream-comment 22
// // ---------------------------------------------------------------- planning
// @upstream-comment 23
// /// Resolves a workspace-relative or absolute directory with native path separators.
// @upstream-comment 24
// /// Directories from `file`'s folder up to `root` (inclusive).
// @upstream-comment 25
// /// The build of `root`, or of the module containing `file` (Build Module / Recompile).
// @upstream-comment 26
// /// `cmake`: the CMake profiles of the settings (the first one is built), if any.
// @upstream-comment 27
// /// `cache` enables the module-scoped Maven narrowing of `Build` project builds;
// @upstream-comment 28
// /// `None` plans every build exactly as before.
// @upstream-comment 29
// // A folder of sibling projects has no build file itself; build every linked Gradle and Maven project in it.
// @upstream-comment 30
// // Go builds the file's package (a module holds many); a directory target builds itself.
// @upstream-comment 31
// // Never detected from a folder: it comes from the Project Structure (`structure_plan`).
// @upstream-comment 32
// // The IDE's compile builds are not coverage runs. JaCoCo's offline `instrument`
// @upstream-comment 33
// // rewrites target/classes in `process-classes`; `jacoco.skip` prevents that in this
// @upstream-comment 34
// // build. It does not restore classes instrumented by an earlier build: Rebuild's
// @upstream-comment 35
// // `clean` removes those, while an incremental Build can still reuse them.
// @upstream-comment 36
// // The reactor root containing the module builds it with what it depends on (`-pl … -am`).
// @upstream-comment 37
// /// CLion's Build Project for a CMake project: configures the build directory when it has no
// @upstream-comment 38
// /// `CMakeCache.txt` yet, then `cmake --build` (`--clean-first` to rebuild), one job per
// @upstream-comment 39
// /// logical CPU unless the profile's build arguments choose a count. The directory and
// @upstream-comment 40
// /// options come from the CMake profile; without one, a configured directory of the project
// @upstream-comment 41
// /// (the first by name), else `build`, as the generated run configurations use.
// @upstream-comment 42
// // Go compares workspace membership against cwd paths lexically.
// @upstream-comment 43
// /// The solution (`.sln` / `.slnx`) or project (`.csproj` / `.fsproj` / `.vbproj`) file `dir`
// @upstream-comment 44
// /// builds: a solution first, then a project; the first by name when there are several.
// @upstream-comment 45
// /// `dotnet build` of the directory's solution or project; Rebuild skips incremental builds,
// @upstream-comment 46
// /// Build Artifacts publishes. The summary that repeats every message is left out.
// @upstream-comment 47
// // The classic console logger prints the canonical `file(line,col): error` lines; the
// @upstream-comment 48
// // terminal logger (.NET 8+) only appears on a terminal, but rules it out for older SDKs too.
// @upstream-comment 49
// // ---------------------------------------------------------------- running
// @upstream-comment 50
// /// Project paths as the UI knows them: compilers may print the canonical path
// @upstream-comment 51
// /// (`/private/tmp/…` for `/tmp/…`).
// @upstream-comment 52
// // rustc prints workspace members' files relative to the workspace root, above
// @upstream-comment 53
// // the member's manifest directory (`base`) when a member is built on its own.
// @upstream-comment 54
// /// Removes `.` and resolvable `..` components without touching the file system.
// @upstream-comment 55
// /// Line texts of files, for converting printed columns to UTF-16.
// @upstream-comment 56
// /// 1-based column in `unit` → 0-based UTF-16 column of `text`.
// @upstream-comment 57
// /// UTF-16 length of the identifier starting at UTF-16 column `col` of `text`.
// @upstream-comment 58
// // A point: underline the identifier there, like the compilers' carets.
// @upstream-comment 59
// /// Runs `plan`, streaming console output, messages and progress to `on_event`.
// @upstream-comment 60
// /// Returns `cancelled` when `cancel` fires (the processes are killed).
// @upstream-comment 61
// /// Messages of an `xcodebuild` whose output arrives line by line (an Xcode run configuration),
// @upstream-comment 62
// /// each reported once: xcodebuild prints a message for every architecture and again on retries.
// @upstream-comment 63
// /// xcodebuild printed its result (`** BUILD SUCCEEDED **`); what follows is the app's console.
// @upstream-comment 64
// /// Relative paths resolve against `cwd`; paths under `root`'s canonical form map back to `root`.
// @upstream-comment 65
// /// Messages completed by `line` (without its line break).
// @upstream-comment 66
// /// The message still waiting for detail lines.
// @upstream-comment 67
// // xcodebuild prints the folder it was started in, which may be a symlink to the project.
// @upstream-comment 68
// /// Per-file editor / Problems diagnostics of the messages that have a position.
// @upstream-comment 69
// /// [`diagnostics`] reported by `source`.
// @upstream-comment 70
// // ---------------------------------------------------------------- JVM launches of non-Java modules
// @upstream-comment 71
// /// Whether the JVM module at `module` has Kotlin, Groovy or Scala sources, which jdtls does not compile.
// @upstream-comment 72
// /// A step running Maven, its output parsed as Maven's.
// @upstream-comment 73
// /// The linked reactor root building the project at `module` (project-relative).
// @upstream-comment 74
// /// The projects of the reactor `top`.
// @upstream-comment 75
// /// Launch module first, followed by its upstream modules in the same Maven reactor.
// @upstream-comment 76
// /// External artifacts and unrelated linked reactors are never rebuilt for this launch.
// @upstream-comment 77
// /// Whether a launch requires the external JVM compiler. Maven includes upstream
// @upstream-comment 78
// /// reactor dependencies; adapter selection remains a separate, module-local decision.
// @upstream-comment 79
// /// Directory of the linked Maven reactor that builds the launch module at `module`;
// @upstream-comment 80
// /// launches of one reactor can share a build ([`build_for_launches`]).
// @upstream-comment 81
// /// One Maven step building every module of `modules` (all of one reactor) with what they
// @upstream-comment 82
// /// depend on: `-pl a,b -am`, so their shared upstream modules build once (#3971).
// @upstream-comment 83
// // The reactor root itself builds every module.
// @upstream-comment 84
// /// Compiles the module at `module` with its build system before a JVM launch and
// @upstream-comment 85
// /// returns the class directories it wrote, to put ahead of the jdtls classpath.
// @upstream-comment 86
// /// The build's console, messages and progress stream to `on_event` as it runs.
// @upstream-comment 87
// /// [`build_for_launch`] of several modules of one Maven reactor in a single Maven run:
// @upstream-comment 88
// /// one result per module, in order, sharing the build's failure.
// @upstream-comment 89
// /// Maven output directories for a launch, including directories that have yet to be created.
// @upstream-comment 90
// /// The class directories of a Maven launch that must hold classes after its build: those of
// @upstream-comment 91
// /// the launch projects with sources in a conventional JVM source root. One that is missing
// @upstream-comment 92
// /// or holds no class was caught mid-rewrite, e.g. cleaned by a concurrent `mvn` (#5404).
// @upstream-comment 93
// // A package-info.java without annotations compiles to nothing.
// @upstream-comment 94
// // std canonicalization also exercises verbatim paths on Windows.
// @upstream-comment 95
// // Cover native paths, Windows verbatim paths and non-normalized module paths.
// @upstream-comment 96
// // A directly linked build owns its module even when another composite reports it too.
// @upstream-comment 97
// // Linked roots are saved with forward slashes, so on Windows the program mixes separators.
// @upstream-comment 98
// // One copy per architecture, then the linker's per-architecture lists.
// @upstream-comment 99
// // `count`, 0-based, underlined.
// @upstream-comment 100
// // An Xcode run configuration's output: the build, then the app's own console.
// @upstream-comment 101
// /// Launch outputs use the platform separator throughout, so they compare equal to
// @upstream-comment 102
// /// the same directories as JDT LS reports them.
// @upstream-comment 103
// // .NET: the solution, else the project; a module build is the file's project. An ASP.NET
// @upstream-comment 104
// // project's package.json (its front end) doesn't make it a TypeScript build.
// @upstream-comment 105
// // Build Module runs in the member; rustc names its files from the workspace root.
// @upstream-comment 106
// // A crate built from its own directory names them from there.
// @upstream-comment 107
// // Uses Unix absolute paths for the canonical root.
// @upstream-comment 108
// // A normal launch is incremental: no `clean` (IDEA's Make, not Rebuild).
// @upstream-comment 109
// // Rebuild cleans first, as IDEA's Rebuild does.
// @upstream-comment 110
// // One module: exactly the single launch's step.
// @upstream-comment 111
// // The reactor root among them builds the whole reactor.
// @upstream-comment 112
// // Another linked reactor can't join the step.
// @upstream-comment 113
// // Folder without a root build file builds both linked Gradle and Maven subprojects on Build Project.
// END UPSTREAM COMMENT AUDIT
