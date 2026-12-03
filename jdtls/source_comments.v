// Preserved comments from crates/ide-lsp/src/jdtls.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module jdtls

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! jdtls extensions used to run and debug Java: workspace build, runtime
// @upstream-comment 2
// //! classpaths and the project's JDK (`java.project.*`), and the java-debug
// @upstream-comment 3
// //! bundle's debug server (`vscode.java.startDebugSession`).
// @upstream-comment 4
// //!
// @upstream-comment 5
// //! jdtls is started on demand for the module, so a run configuration works
// @upstream-comment 6
// //! without a Java editor open.
// @upstream-comment 7
// /// First start imports the Maven / Gradle model, which can take minutes.
// @upstream-comment 8
// /// A workspace build of a large multi-module project can take far longer than
// @upstream-comment 9
// /// an editor request; the user can always cancel the launch waiting on it.
// @upstream-comment 10
// /// How long to retry while the project is still being imported.
// @upstream-comment 11
// /// Compile errors listed with a launch; the rest are only counted.
// @upstream-comment 12
// /// Build markers can be published just after `java/buildWorkspace` answers.
// @upstream-comment 13
// /// Keep the source model in protocol settings so jdtls's invisible-project
// @upstream-comment 14
// /// initialization and configuration use the same roots as workspace builds.
// @upstream-comment 15
// /// Applies Project Structure compiler output path, project libraries (and source attachments),
// @upstream-comment 16
// /// and Web facet `WEB-INF/lib` directories to jdtls `java.project.*` settings.
// @upstream-comment 17
// // The dialog stores paths relative to the project, JDT expects the server root.
// @upstream-comment 18
// // JDT resolves relative library globs against its own root, which may be a submodule.
// @upstream-comment 19
// // Runs can start jdtls without an editor. Invisible-project import still
// @upstream-comment 20
// // needs a Java trigger file; discovery is bounded and runs off async workers.
// @upstream-comment 21
// // updateSettings persists project options. Only use it when jdtls redirects
// @upstream-comment 22
// // generated metadata into its workspace, and never touch an existing .settings.
// @upstream-comment 23
// // jdtls commands use Java's `file:/p` as well as LSP's `file:///p`.
// @upstream-comment 24
// /// Result of `java/buildWorkspace` (jdtls `BuildWorkspaceStatus`).
// @upstream-comment 25
// /// Compiled, but some project has compile errors.
// @upstream-comment 26
// /// What it takes to start a JVM for a module: classpath entries in order and
// @upstream-comment 27
// /// the JDK jdtls compiles the project against.
// @upstream-comment 28
// /// Everything needed to launch a class of a module: build outcome, classpath and JDK.
// @upstream-comment 29
// /// `None` when no build was requested.
// @upstream-comment 30
// /// Path list separator of the host that runs the JVM.
// @upstream-comment 31
// /// JDK home jdtls compiles the project against.
// @upstream-comment 32
// /// The `java` launcher to use (filled in by the caller from the installed JDKs).
// @upstream-comment 33
// /// How a launcher that builds the command line itself must shorten it (java-debug's
// @upstream-comment 34
// /// `shortenCommandLine`: `none` | `jarmanifest` | `argfile`; filled in by the caller).
// @upstream-comment 35
// /// First compile errors of the workspace when the build had errors.
// @upstream-comment 36
// /// All compile errors (`errors` is capped).
// @upstream-comment 37
// /// Likely causes of the errors worth telling the user (e.g. a missing Lombok agent).
// @upstream-comment 38
// /// One error diagnostic; `line` / `column` are 1-based for display.
// @upstream-comment 39
// /// Holds off JDT writers while an external compiler builds and snapshots launch outputs.
// @upstream-comment 40
// /// Restores current settings even when preparation fails or is cancelled.
// @upstream-comment 41
// /// The Gradle tooling API's own messages for a build that failed, ahead of its cause.
// @upstream-comment 42
// /// A diagnostic's message on one line. Buildship marks a Gradle project whose sync failed with
// @upstream-comment 43
// /// the tooling API's message on the first line and the build's own error last ("… failed with
// @upstream-comment 44
// /// an exception.\nA problem occurred evaluating root project 'app'.\n<the error>"); that error is
// @upstream-comment 45
// /// kept as the cause.
// @upstream-comment 46
// /// Error diagnostics sorted by file and position, capped at `limit`, and their total.
// @upstream-comment 47
// // Resolve existing ancestors too: diagnostics may name a file that was just deleted.
// @upstream-comment 48
// /// The runtime classpath identifies the launched module's dependencies: a directory
// @upstream-comment 49
// /// filter alone either drops their errors or includes unrelated reactor modules.
// @upstream-comment 50
// /// None means the dependency scope could not be resolved; retain all errors.
// @upstream-comment 51
// /// JDTLS reports all imported projects; report errors for the launch and its dependencies.
// @upstream-comment 52
// /// `java.project.getClasspaths` result.
// @upstream-comment 53
// /// Folders of `cp` inside the project that don't exist: build outputs deleted outside
// @upstream-comment 54
// /// the IDE. Archives and folders outside the project (dependencies) are left out.
// @upstream-comment 55
// /// `vscode.java.startDebugSession` answers the port as a number (or numeric string).
// @upstream-comment 56
// /// `java.project.getSettings` → the project's VM install location, if any.
// @upstream-comment 57
// /// Errors that mean "jdtls has not imported this project (yet)".
// @upstream-comment 58
// /// Errors on the build files of `module` and the builds enclosing it, nearest first, as
// @upstream-comment 59
// /// `path: message` (relative to `root`). When m2e or Buildship can't configure a module (a build
// @upstream-comment 60
// /// plugin or parent that doesn't resolve), it stays out of the Java model and these say why.
// @upstream-comment 61
// /// The java-debug bundle is not loaded into jdtls.
// @upstream-comment 62
// /// Cancel local waits without interrupting a shared server's startup or import.
// @upstream-comment 63
// /// m2e generates a project-specific forbidden-reference error, overriding
// @upstream-comment 64
// /// workspace defaults. Apply those defaults only to cache-owned metadata.
// @upstream-comment 65
// // An existing .settings is owned by the project, even if it currently
// @upstream-comment 66
// // contains preferences for another Eclipse plugin.
// @upstream-comment 67
// /// Start Java in trusted build-root projects during idle startup, so configuration
// @upstream-comment 68
// /// navigation can warm after import even when no Java editor has been opened.
// @upstream-comment 69
// // The extension only queues bounded, low-priority work; this request
// @upstream-comment 70
// // never waits for the configuration index itself to be built.
// @upstream-comment 71
// /// jdtls reports `ProjectStatus` when an import or project update ends (a POM
// @upstream-comment 72
// /// change, a Maven sync, other Maven profiles), but does not check open documents
// @upstream-comment 73
// /// again against the new classpath: their errors would stay until the next edit.
// @upstream-comment 74
// /// Open editors may have cached empty tokens or inheritance results during the import.
// @upstream-comment 75
// /// Attach generated Maven sources before refreshing either, so both see the new classpath.
// @upstream-comment 76
// /// Puts Maven plugin output that already exists on disk (`target/generated-sources/...`)
// @upstream-comment 77
// /// onto the jdtls classpath. Best-effort: only a jdtls that is already running is
// @upstream-comment 78
// /// touched, so a Maven build does not start the language server by itself.
// @upstream-comment 79
// /// The jdtls instance serving `path` (a module directory or source file),
// @upstream-comment 80
// /// started if needed and waited for.
// @upstream-comment 81
// // A restart publishes Down while reaping its old JVM. Its successor may
// @upstream-comment 82
// // also have a new identity after changing the shared workspace.
// @upstream-comment 83
// /// `workspace/executeCommand` on the jdtls serving `path`.
// @upstream-comment 84
// /// Cancellable delegate commands for project-owned background services.
// @upstream-comment 85
// /// Like [`jdtls_command`](Self::jdtls_command), retried while the project is still importing.
// @upstream-comment 86
// // An import that failed on the build file won't finish by waiting.
// @upstream-comment 87
// /// Why jdtls has no Java project for the module at `path`, when its build files say so.
// @upstream-comment 88
// /// Re-imports projects even when their build files did not change. Wait for
// @upstream-comment 89
// /// the Maven configuration job when a source refresh depends on its binaries.
// @upstream-comment 90
// /// Asks jdtls to re-read library archives replaced in place.
// @upstream-comment 91
// /// Pause autobuild before resolving the launch classpath. That query takes the
// @upstream-comment 92
// /// Java project's workspace scheduling rule, draining the interrupted autobuild.
// @upstream-comment 93
// /// Keep this guard until Maven outputs have been copied out of JDT's reach.
// @upstream-comment 94
// /// Incremental build of the jdtls workspace (`java/buildWorkspace`), so
// @upstream-comment 95
// /// class files are up to date before a launch.
// @upstream-comment 96
// /// `full` asks jdtls for a clean build (`java/buildWorkspace(true)`, IDEA's Rebuild).
// @upstream-comment 97
// // The first build can finish the Maven import before ServiceReady is handled.
// @upstream-comment 98
// // ServiceReady can update the options concurrently with that first build.
// @upstream-comment 99
// /// Runtime (`test == false`) or test classpath of the project containing `path`.
// @upstream-comment 100
// /// The JDK home jdtls uses for the project containing `path`.
// @upstream-comment 101
// /// Builds (when asked), then resolves the classpath and JDK of the module at `module`.
// @upstream-comment 102
// /// The classpath queries take the module's workspace scheduling rule like the build
// @upstream-comment 103
// /// commands do, so they run under the build lock; pass `build_lock_held` when the caller
// @upstream-comment 104
// /// already holds it (the delegated external build), or the wait would deadlock.
// @upstream-comment 105
// // The build "fails" on the build file's errors alone, with no compile errors to show.
// @upstream-comment 106
// // An output folder deleted outside the IDE (`mvn clean` in a terminal) leaves JDT's
// @upstream-comment 107
// // incremental state current: the build compiles nothing and the launch fails with
// @upstream-comment 108
// // NoClassDefFoundError. Rebuild fully, once per folder that stays missing.
// @upstream-comment 109
// /// Wait for late build markers only when no error diagnostics have arrived yet.
// @upstream-comment 110
// /// jdtls' document for class file `entry` of archive `jar`, from its Java model. With
// @upstream-comment 111
// /// `any_archive`, the one class of that name the model has when it knows `jar` by another path.
// @upstream-comment 112
// /// Resolve a disk/archive class to the server's class document, opened decompiled.
// @upstream-comment 113
// /// Archive URIs must come from JDT's Java model: fabricated handles cannot map debug lines.
// @upstream-comment 114
// /// A class in an output directory opens as itself even when its project source exists:
// @upstream-comment 115
// /// the user asked for the compiled class, not the file it was built from.
// @upstream-comment 116
// // classFileContents accepts file URIs for classes outside the Java model.
// @upstream-comment 117
// /// Starts (or reuses) java-debug's DAP server inside jdtls and returns its port.
// @upstream-comment 118
// // Hot code replace after each (auto-)build; errors only cost the feature.
// @upstream-comment 119
// // java-debug NPEs on a missing level (java.util.logging names).
// @upstream-comment 120
// /// The module path whose jdtls started the debug server on `port`.
// @upstream-comment 121
// /// m2e couldn't compute a build plan because a build plugin (or one of its dependencies) doesn't
// @upstream-comment 122
// /// resolve, e.g. a default version a company mirror lacks: "Plugin g:a:v or one of its dependencies
// @upstream-comment 123
// /// could not be resolved", without the repository details that follow.
// @upstream-comment 124
// /// The error m2e puts on a `pom.xml` whose build plan can't be computed, as (plugin, notification
// @upstream-comment 125
// /// body). A plugin the Java configuration needs (`maven-compiler-plugin`) leaves the module without
// @upstream-comment 126
// /// it, so navigation finds nothing, with only this marker to tell.
// @upstream-comment 127
// /// The same failure when m2e only logs it: an unresolved plugin of the build itself (such as
// @upstream-comment 128
// /// `maven-resources-plugin`) fails the import's last step and every build, but marks no file.
// @upstream-comment 129
// /// How long a failed Gradle sync waits for jdtls' incompatible-JDK message (sent a few ms later).
// @upstream-comment 130
// /// Buildship's log when a Gradle sync fails ("Synchronize project app failed due to an error
// @upstream-comment 131
// /// connecting to the Gradle build.", then the stack trace), as (project, notification body).
// @upstream-comment 132
// /// jdtls logs it below error level, so without this the import fails silently: every Java file
// @upstream-comment 133
// /// shows unresolved types and nothing says why. The deepest `Caused by` is the build's own error.
// @upstream-comment 134
// // `org.gradle.Some.Exception: what happened` → what happened
// @upstream-comment 135
// /// A failed Gradle sync of `project` (see [`gradle_sync_failure`]), shown once. jdtls follows
// @upstream-comment 136
// /// a sync that failed on an incompatible JDK with "Can't use Java … to import Gradle project
// @upstream-comment 137
// /// …", which has its own notification with the fix; wait for it so that one is the only one.
// @upstream-comment 138
// /// JDT LS aborted its import with `message`: when reserved Windows device names
// @upstream-comment 139
// /// below `root` are the cause, say which (once). The walk runs off the RPC thread.
// @upstream-comment 140
// // m2e's log when `maven-resources-plugin` is missing: no marker on pom.xml.
// @upstream-comment 141
// // Only the message itself counts, not a cause deep in a stack trace.
// @upstream-comment 142
// // Without a `Caused by`, the logged exception's own message.
// @upstream-comment 143
// // A cause that is a plain sentence keeps its colons.
// @upstream-comment 144
// // Other messages keep their first line only.
// @upstream-comment 145
// // A project's explicit error severity must still be respected.
// @upstream-comment 146
// // Module-specific compiler output overrides project-wide compiler output.
// END UPSTREAM COMMENT AUDIT
