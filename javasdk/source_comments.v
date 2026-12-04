// Preserved comments from crates/ide-sdk/src/java.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module javasdk

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Installed JDKs and the jdtls launch configuration that depends on them.
// @upstream-comment 2
// /// A JDK home and its feature version (8, 11, 17, 21…).
// @upstream-comment 3
// /// `JAVA_VERSION="21.0.3"` (or `"1.8.0_372"`) from a JDK's `release` file.
// @upstream-comment 4
// /// The JDK at `home` (or a macOS bundle), if it has a `release` file and `bin/java`.
// @upstream-comment 5
// /// How long `java -version` may take before the JDK counts as unable to run. The first
// @upstream-comment 6
// /// run of a JDK can be slow: Rosetta translates an x86_64 JDK on Apple silicon, and
// @upstream-comment 7
// /// malware scans check a freshly downloaded one. Excluded, a project's JDK 8 leaves its
// @upstream-comment 8
// /// `JavaSE-1.8` to a newer JDK, and APIs JDK 8 has (`jdk.nashorn`) stop resolving.
// @upstream-comment 9
// /// Metadata can describe a JDK built for another architecture. Probe the executable
// @upstream-comment 10
// /// before giving it to JDT, with a short cache shared by server and project selection.
// @upstream-comment 11
// // An executable that ran keeps running while it is unchanged; probing it again
// @upstream-comment 12
// // on a busy machine (jdtls indexing, an antivirus scan) can time out and turn
// @upstream-comment 13
// // a working JDK into "cannot run" until the next probe.
// @upstream-comment 14
// /// First runnable Java installation in discovery order, including standalone JREs.
// @upstream-comment 15
// /// Vendor directories JDK installers use on Windows, under `Program Files`
// @upstream-comment 16
// /// and (per-user installs) `%LOCALAPPDATA%\Programs`.
// @upstream-comment 17
// /// Folders the IDE downloads JDKs into ([`add_jdk_root`]).
// @upstream-comment 18
// /// Scans the JDKs in `dir` (one per subfolder) too, e.g. where Download JDK puts them.
// @upstream-comment 19
// /// JDK homes added by hand (Settings › SDKs › Add JDK from Disk…).
// @upstream-comment 20
// /// Sets the JDK homes added by hand; the next scan lists them (a change drops the cached scan).
// @upstream-comment 21
// /// Whether `home` is a JDK added by hand.
// @upstream-comment 22
// /// Whether `home` lies in a folder registered with [`add_jdk_root`].
// @upstream-comment 23
// /// JDK homes in the usual install locations (macOS `JavaVirtualMachines`,
// @upstream-comment 24
// /// `/usr/lib/jvm`, SDKMAN, mise, asdf, IDEA's `~/.jdks`, Homebrew, Windows vendor
// @upstream-comment 25
// /// directories, the IDE's downloads), `JAVA_HOME` first, then the `java` on `PATH`.
// @upstream-comment 26
// // Through symlinks (`/usr/bin/java`, Homebrew, SDKMAN `current`) to `<home>/bin/java`.
// @upstream-comment 27
// // `ProgramFiles` and `ProgramW6432` are usually the same directory.
// @upstream-comment 28
// // mise keeps a macOS JDK as its bundle (`<version>/Contents/Home`), asdf flattens it.
// @upstream-comment 29
// /// How long a scan that found no JDK able to run jdtls is reused before
// @upstream-comment 30
// /// [`jdtls_jdks`] scans again.
// @upstream-comment 31
// /// Scans for installed JDKs again (Settings › Detect again).
// @upstream-comment 32
// /// Installed JDKs (scanned on first use; [`jdtls_jdks`] may refresh them).
// @upstream-comment 33
// /// Like [`installed_jdks`], but while none can run jdtls (on Java `min_java`)
// @upstream-comment 34
// /// the list is rescanned (at most every [`RESCAN_AFTER`]), so a JDK installed
// @upstream-comment 35
// /// after startup is picked up when the server is restarted.
// @upstream-comment 36
// /// Runtime-only downloads are never registered as project discovery roots.
// @upstream-comment 37
// /// For a server with `max-java`: when the `JAVA_HOME` it would get (its env,
// @upstream-comment 38
// /// else the IDE's) is a newer JDK, points it at the newest of `jdks` that fits.
// @upstream-comment 39
// /// Oldest Java version jdtls runs on when its install can't tell (its launcher's check).
// @upstream-comment 40
// /// The JDK to run jdtls with: the first found that is new enough (`JAVA_HOME` wins).
// @upstream-comment 41
// /// The Java version the jdtls that `cfg` launches needs: the highest any of its
// @upstream-comment 42
// /// bundles requires, never below [`JDTLS_MIN_JAVA`]. Its launcher only checks
// @upstream-comment 43
// /// for 21, but the Eclipse platform it ships moves on (1.63 needs 25), and on
// @upstream-comment 44
// /// an older JDK the server dies resolving its bundles.
// @upstream-comment 45
// /// [`jdtls_min_java`] when the installed jdtls tells; `None` when none is
// @upstream-comment 46
// /// installed or its bundles can't be read.
// @upstream-comment 47
// /// Per install: (plugins directory mtime, its requirement).
// @upstream-comment 48
// /// Highest Java version required by the bundles in `home`'s `plugins` (or Homebrew's
// @upstream-comment 49
// /// `libexec/plugins`); `None` when there are none to read.
// @upstream-comment 50
// /// The Java version an OSGi bundle manifest requires: its `osgi.ee` capability
// @upstream-comment 51
// /// (`version=25`), else the oldest of its `Bundle-RequiredExecutionEnvironment`s.
// @upstream-comment 52
// // Long headers continue on lines starting with a space.
// @upstream-comment 53
// /// jdtls `java.configuration.runtimes`: one JDK per Java version (the first
// @upstream-comment 54
// /// found, i.e. `JAVA_HOME` wins), named after its execution environment, so a
// @upstream-comment 55
// /// project targeting Java 21 compiles against a JDK 21 rather than the JDK
// @upstream-comment 56
// /// jdtls itself runs on.
// @upstream-comment 57
// /// Stable FNV-1a hash of a path, for per-workspace directories.
// @upstream-comment 58
// /// Adds `arg` as its own `--jvm-arg`, unless the user already set the property it
// @upstream-comment 59
// /// carries: a value of theirs wins, and a second call adds nothing.
// @upstream-comment 60
// /// JDK 25's `ZipFile` validates the ZIP64 extra field, and jars written by older tools
// @upstream-comment 61
// /// carry a size that check rejects: ECJ reports the dependency as "cannot be read or is
// @upstream-comment 62
// /// not a valid ZIP file", the project using it gets a build path error, and every project
// @upstream-comment 63
// /// depending on that one stops compiling — aspectjweaver 1.8.10 stalls a whole Maven
// @upstream-comment 64
// /// build that way, while the same jar loads fine on IDEA's JBR 21. This is how 25 is told
// @upstream-comment 65
// /// to behave the same.
// @upstream-comment 66
// /// jdtls: its Eclipse workspace (`-data`) lives under the IDE's data
// @upstream-comment 67
// /// directory, one per server root, and no Eclipse metadata is written into
// @upstream-comment 68
// /// the project; it runs on a JDK `min_java`+ (via `JAVA_HOME`, which its
// @upstream-comment 69
// /// launcher reads), installed JDKs are registered as runtimes and `bundles`
// @upstream-comment 70
// /// (e.g. the java-debug plugin jar) are loaded into the server. The project
// @upstream-comment 71
// /// JDK, when set, is the default runtime and preferred for running the server;
// @upstream-comment 72
// /// `server_jdk` (the user's choice for the server alone) overrides that.
// @upstream-comment 73
// // A Lombok agent from the user's JVM arguments wins.
// @upstream-comment 74
// // ECJ builds incrementally: classes compiled without (or with another) Lombok
// @upstream-comment 75
// // agent would be kept, so each agent gets its own workspace and a full build.
// @upstream-comment 76
// // Invisible projects retain a cached resource tree across restarts.
// @upstream-comment 77
// // A different source model needs a clean import, including new folders.
// @upstream-comment 78
// // jdtls reads this one as a system property (its file-system bundle
// @upstream-comment 79
// // relocates .project / .classpath / .settings into the workspace).
// @upstream-comment 80
// // jdtls resolves Maven dependencies through its own HTTP client, and a JVM reads none
// @upstream-comment 81
// // of the `HTTP_PROXY` / `HTTPS_PROXY` it inherits: pass the same proxy as system
// @upstream-comment 82
// // properties. One the user set in their own JVM arguments wins.
// @upstream-comment 83
// // ECJ reads the project's jars with the server JVM's own zip reader, so a jar JDK 25
// @upstream-comment 84
// // refuses to open takes the whole Maven build with it. IDEA never notices: its JBR 21
// @upstream-comment 85
// // accepts the same file.
// @upstream-comment 86
// // A `JAVA_HOME` the config inherits (e.g. the project's JDK 8 for
// @upstream-comment 87
// // compilation) must not run jdtls: a chosen `server_jdk`, else any
// @upstream-comment 88
// // usable JDK, replaces it when it probes as too old or incomplete for
// @upstream-comment 89
// // the server (issue #2227). A `JAVA_HOME` that cannot be probed is the
// @upstream-comment 90
// // user's call and is left untouched.
// @upstream-comment 91
// // Unresolvable explicit value: keep it, jdtls reports what it finds.
// @upstream-comment 92
// // JDT retains VM installs in its workspace even after they leave the runtime list.
// @upstream-comment 93
// /// Where the JDK that runs jdtls is chosen, named as the settings dialog shows it.
// @upstream-comment 94
// /// `found JDK 8, 17` / `no JDK was found`.
// @upstream-comment 95
// // The UI offers "Download JDK N" for messages saying "needs JDK N or newer".
// @upstream-comment 96
// /// Why a module targeting Java `release` can't be built or run with the installed
// @upstream-comment 97
// /// JDKs (none is that new), or `None` when one is (or the release is unknown).
// @upstream-comment 98
// /// The `java` launcher of a JDK home.
// @upstream-comment 99
// /// The JDK to run a project targeting Java `release` with: that exact version,
// @upstream-comment 100
// /// else the oldest newer one, else the newest installed (`None`: any, newest).
// @upstream-comment 101
// /// Java version a Maven / Gradle module targets: `<java.version>`,
// @upstream-comment 102
// /// `<maven.compiler.release|source|target>` / `<release>`, Gradle toolchains
// @upstream-comment 103
// /// (`JavaLanguageVersion.of(21)`) or `sourceCompatibility`.
// @upstream-comment 104
// /// `21`, `"17"`, `1.8`, `'11'` → feature version.
// @upstream-comment 105
// // `jdk_at` reports the canonical home; `configure_jdtls` writes it to
// @upstream-comment 106
// // JAVA_HOME, so tests compare against the same real path (macOS
// @upstream-comment 107
// // /var→/private/var, Windows 8.3 short names).
// @upstream-comment 108
// // Times out once `busy` exists, as `java -version` can on a loaded machine.
// @upstream-comment 109
// // Longer than the 5 seconds a first run under Rosetta used to be allowed.
// @upstream-comment 110
// // Unix paths and shells
// @upstream-comment 111
// // Deterministic (reconfigure compares configs) and idempotent.
// @upstream-comment 112
// // The project JDK is the default runtime, and runs the server when new enough.
// @upstream-comment 113
// // aspectjweaver 1.8.10 carries a ZIP64 extra field size 25 refuses to read; on the
// @upstream-comment 114
// // JVM that runs jdtls that is a build path error in every project using it.
// @upstream-comment 115
// // The user cannot be sent to JAVA_HOME alone: the language server JDK is a setting.
// @upstream-comment 116
// // An explicit JAVA_HOME is the user's call.
// @upstream-comment 117
// // A jdtls whose bundles need 25 doesn't start on 21, and says what it needs.
// @upstream-comment 118
// // Once a JDK 25 has been downloaded, Auto runs jdtls on it.
// @upstream-comment 119
// // A project's JAVA_HOME (JDK 8 for compilation) must not run jdtls when
// @upstream-comment 120
// // the chosen server_jdk — or any usable JDK — is new enough.
// @upstream-comment 121
// // The chosen server JDK overrides the project's JAVA_HOME.
// @upstream-comment 122
// // Auto picks any usable installed JDK over the stale JAVA_HOME.
// @upstream-comment 123
// // A JAVA_HOME new enough for the server stays.
// @upstream-comment 124
// // Nothing usable to replace it with: the too-old JAVA_HOME loses to the
// @upstream-comment 125
// // same missing-runtime error a missing JAVA_HOME gives.
// @upstream-comment 126
// // macOS bundles: <dir>/Contents/Home
// @upstream-comment 127
// // A macOS bundle picked as its folder: listed by its `Contents/Home`.
// @upstream-comment 128
// // Project on JDK 17, server on the chosen 21: each keeps its own JDK.
// @upstream-comment 129
// // Not set: the first installed JDK new enough, as before.
// @upstream-comment 130
// // A chosen JDK outside the scanned locations.
// @upstream-comment 131
// // Too old for this jdtls: the user's choice is not overridden, it is explained.
// @upstream-comment 132
// // The message embeds jdk.home as written to disk, so match that instead of the
// @upstream-comment 133
// // "/jdk21" literal: its separators are platform-native since test_jdk
// @upstream-comment 134
// // materializes real directories.
// @upstream-comment 135
// // The capability wins, also when folded over continuation lines.
// @upstream-comment 136
// /// The same jar supplies the JDT command and the private Maven output redirector.
// @upstream-comment 137
// /// Installs the app-owned JDT LS command bundle, falling back to ordinary LSP on IO failure.
// @upstream-comment 138
// /// Extracts the JDBC bridge into the application's data directory.
// @upstream-comment 139
// /// Extracts the JUnit test runner (`java/junit-runner`; JUnit Platform and JUnit 4) into the application's data directory.
// @upstream-comment 140
// /// The IDE's Java build (`java/java-build`): the resident javac server and the Maven
// @upstream-comment 141
// /// extension that records the build model.
// @upstream-comment 142
// /// Extracts the Java build jar into the application's data directory.
// @upstream-comment 143
// /// Changes whenever the embedded Java build jar does (FNV-1a of its bytes), so build models
// @upstream-comment 144
// /// recorded by an older extension are prepared again.
// @upstream-comment 145
// /// The JUnit Platform launcher a test classpath needs to start the runner.
// @upstream-comment 146
// /// The classpath has `junit-platform-launcher` already.
// @upstream-comment 147
// /// `junit-platform-launcher` of the engine's version, next to the engine jar in its repository.
// @upstream-comment 148
// /// Not found locally: the engine's version, to download.
// @upstream-comment 149
// /// No `junit-platform-engine`, but JUnit 4: the runner uses JUnit 4's own `JUnitCore`.
// @upstream-comment 150
// /// Neither the JUnit Platform nor JUnit 4 on the classpath (TestNG alone).
// @upstream-comment 151
// /// Like IDEA, the launcher must match the engine's version: a project usually depends on
// @upstream-comment 152
// /// `junit-jupiter` only, which brings the engine but no launcher. The Maven local repository
// @upstream-comment 153
// /// (`…/junit-platform-engine/<v>/…jar`) and the Gradle cache (`…/junit-platform-engine/<v>/<sha1>/…jar`)
// @upstream-comment 154
// /// keep the launcher in a sibling folder.
// @upstream-comment 155
// /// Installs the app-owned JDT LS bundle that inspects java-debug's JVMs.
// @upstream-comment 156
// /// `version` must match the jar's `Bundle-Version`: jdtls (OSGi) caches bundles by it.
// @upstream-comment 157
// // Write then rename: another window must never read a partially written jar.
// @upstream-comment 158
// // Preserve recent temporary files: another window may still be installing.
// @upstream-comment 159
// // A running server can hold an old bundle open on Windows.
// END UPSTREAM COMMENT AUDIT
