// Preserved comments from crates/ide-run/src/tomcat.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module tomcatrun

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Isolated local Tomcat installations and deployments. Never writes to CATALINA_HOME.
// @upstream-comment 2
// // Stable and collision-free for configuration IDs, including Windows path characters.
// @upstream-comment 3
// /// Resolve existing ancestors before comparing paths, including aliases of a not-yet-created base.
// @upstream-comment 4
// /// All launch, build and update writes use this IDE-owned directory, never an installation source.
// @upstream-comment 5
// /// The deployment fields of a Tomcat config; the first deployment keeps them as plain params.
// @upstream-comment 6
// /// One more deployment of a Tomcat config (IDEA's Deployment list), stored as JSON in
// @upstream-comment 7
// /// `extraDeployments`; the first one is the config's own params.
// @upstream-comment 8
// /// The artifact's module, as `cwd` is for the first deployment.
// @upstream-comment 9
// /// Every deployment of `config` as a config of its own: the first is `config`, each further one
// @upstream-comment 10
// /// carries its fields in place of the first's and `deploymentIndex` (from 1), which gives it its
// @upstream-comment 11
// /// own state directory (see [`state_dir`]).
// @upstream-comment 12
// /// Where a deployment keeps its built-archive records and exploded copy: the runtime base for
// @upstream-comment 13
// /// the first deployment, `deployments/<n>` below it for the others.
// @upstream-comment 14
// /// The archive records a build leaves in a deployment's state directory, kept across launches.
// @upstream-comment 15
// /// The web app's own `META-INF/context.xml`, from an exploded directory or a WAR.
// @upstream-comment 16
// /// The context descriptor for `conf/Catalina/localhost`. Tomcat ignores the app's
// @upstream-comment 17
// /// `META-INF/context.xml` once a descriptor exists there, so its content (`<Resource>`,
// @upstream-comment 18
// /// `<Environment>`, `<Valve>`…) is carried over, with `docBase` and `reloadable` set by the IDE.
// @upstream-comment 19
// /// Synchronize an archive into a private exploded deployment, preserving unchanged class timestamps.
// @upstream-comment 20
// /// Updates the exploded artifact deployment from the module's own class output directories and
// @upstream-comment 21
// /// its web resources ([`web_sources`]), file by file and only what changed, instead of
// @upstream-comment 22
// /// rebuilding and re-exploding the WAR. `module` and `class_paths` are absolute.
// @upstream-comment 23
// /// `Ok(false)`: not possible this way (not deployed from the artifact yet, the module's output
// @upstream-comment 24
// /// isn't on the classpath, or a module it depends on was compiled since the last update, whose
// @upstream-comment 25
// /// archive in `WEB-INF/lib` would be stale) — rebuild the WAR instead.
// @upstream-comment 26
// /// The folders whose files the WAR puts at its root (or under the second path): the web app
// @upstream-comment 27
// /// folder (`src/main/webapp`, maven-war-plugin's `warSourceDirectory`, Gradle's
// @upstream-comment 28
// /// `webAppDirName` / `webAppDirectory`), then maven-war-plugin's `webResources`.
// @upstream-comment 29
// /// The `<plugin>` element of maven-war-plugin in `pom`, if it is configured there.
// @upstream-comment 30
// /// The text of the first `<name>` element in `xml`.
// @upstream-comment 31
// /// Copies changed files of `from` (below `root`) to `to`; unchanged files keep their timestamps,
// @upstream-comment 32
// /// so Tomcat only reloads when a class really changed. Records each source file as `prefix/rel`.
// @upstream-comment 33
// /// A built `*.war` under a module's usual output directory (`target/`, `build/libs/`).
// @upstream-comment 34
// /// The module directory a config's `cwd` names (absolute, or relative to the project root).
// @upstream-comment 35
// /// The module directory a Tomcat config's WAR belongs to. Created configs carry it as `cwd`
// @upstream-comment 36
// /// (set from the selected artifact); when it is missing, the selected artifact id still names
// @upstream-comment 37
// /// the module — `maven:<pom>` its POM, `gradle:…` its build — instead of falling back to the
// @upstream-comment 38
// /// project root, whose own `src` rarely exists and would make every launch look current.
// @upstream-comment 39
// // `maven:pom.xml` is the root module itself.
// @upstream-comment 40
// // `gradle:<project path>` for the root build, else `gradle:["<build dir>", "<path>"]`.
// @upstream-comment 41
// /// Maps a Gradle project path (`:` for the build itself, `:web` for a subproject) below its
// @upstream-comment 42
// /// build directory. Custom `projectDir` mappings are invisible here, so this is the
// @upstream-comment 43
// /// conventional layout; still closer than the project root.
// @upstream-comment 44
// /// The newest modification time of `path` or, for a directory, anything below it.
// @upstream-comment 45
// /// The newest `*.war` a build tool left in the module's output directories. Used when no
// @upstream-comment 46
// /// build ran this launch and nothing was recorded, so a project that was already built can
// @upstream-comment 47
// /// start directly (IDEA deploys the existing artifact instead of rebuilding it).
// @upstream-comment 48
// /// Whether the WAR a Tomcat config deploys is newer than the module's sources, so its
// @upstream-comment 49
// /// "Before launch › Build" task can be skipped (IDEA's up-to-date check). Conservative:
// @upstream-comment 50
// /// a missing WAR or a newer source/build file means it is not current. Besides the WAR
// @upstream-comment 51
// /// module's sources, web resources and build files, the sources and build files of every
// @upstream-comment 52
// /// module in `modules` (project-relative build modules) are inspected: a mapper XML or
// @upstream-comment 53
// /// class in a module the WAR depends on is packaged into it as a JAR.
// @upstream-comment 54
// // Web content packaged from outside `src` (a custom `warSourceDirectory`, `webResources`
// @upstream-comment 55
// // directories, a custom Gradle web app dir) also lands in the WAR — the running-session
// @upstream-comment 56
// // sync copies it from these same folders — so a save there must rebuild too (#2685).
// @upstream-comment 57
// // A build run this launch records its archive here. Without one (Before launch ›
// @upstream-comment 58
// // Build removed, as IDEA allows), reuse the last build's archive, or an archive a
// @upstream-comment 59
// // build tool already left in the module output, instead of rebuilding.
// @upstream-comment 60
// /// Platform-neutral plan; Windows uses the process manager's raw cmd quoting for batch scripts.
// @upstream-comment 61
// /// The memory view finds the debuggee through its attach socket, and has no Windows support;
// @upstream-comment 62
// /// a user's own choice about the attach mechanism wins.
// @upstream-comment 63
// // Batch scripts and their environment variables require ordinary Windows paths.
// @upstream-comment 64
// // Build runs before prepare; retain each deployment's archive identity while recreating the runtime.
// @upstream-comment 65
// // Unreadable or not a context: the IDE's own descriptor, as before.
// @upstream-comment 66
// // Not deployed from the artifact yet.
// @upstream-comment 67
// // A dependency module compiled since: its archive in WEB-INF/lib is stale.
// @upstream-comment 68
// // An Eclipse-style layout: the JSPs come in through webResources.
// @upstream-comment 69
// // Files the WAR brought that no source here maps to stay.
// @upstream-comment 70
// // No artifact-path.txt / artifact-id.txt: it was never built through Tomcat.
// @upstream-comment 71
// // The WAR was packed after the source was written.
// @upstream-comment 72
// // A previous IDE build recorded its archive, as `ide_build::web::build` leaves behind.
// @upstream-comment 73
// // Older configs may not carry the artifact's module as `cwd` (the UI sets it today).
// @upstream-comment 74
// // The UI keeps `cwd` on the artifact's module; it wins over a stale selection.
// @upstream-comment 75
// /// `CATALINA_OPTS` of a prepared Tomcat configuration (`debug` or run) with the given user options.
// @upstream-comment 76
// // Serialized library lists use semicolons, including Windows drive letters.
// @upstream-comment 77
// // The configured base, rather than HOME, supplies configuration and applications.
// @upstream-comment 78
// // The first deployment's own fields don't leak into the others.
// @upstream-comment 79
// // A build recorded for the second deployment survives the runtime's recreation.
// @upstream-comment 80
// // Redeploy touches each context; a context path used twice is refused.
// END UPSTREAM COMMENT AUDIT
