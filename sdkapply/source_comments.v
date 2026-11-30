// Preserved comments from crates/ide-sdk/src/apply.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module sdkapply

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Applying the selected interpreters / toolchains (`languages.*` settings) to
// @upstream-comment 2
// //! language servers, run configurations and terminals.
// @upstream-comment 3
// /// Resolves `~/` and project-relative paths of a setting.
// @upstream-comment 4
// /// Whether the TOML `file` has the dotted `table` (`tool.ruff`).
// @upstream-comment 5
// /// The Ruff configuration file selected by `languages.ruff.configurationDirectory`.
// @upstream-comment 6
// /// A file can be chosen directly; a directory resolves `ruff.toml`, `.ruff.toml`,
// @upstream-comment 7
// /// then a `pyproject.toml` containing `[tool.ruff]`.
// @upstream-comment 8
// /// The project interpreter: the configured one, else a project virtualenv
// @upstream-comment 9
// /// (`.venv`, `venv`, …) or pixi environment (`.pixi/envs/<env>`) in the project
// @upstream-comment 10
// /// root, else the project's Pipenv environment, else its `default` Hatch environment,
// @upstream-comment 11
// /// else the Python the project pins for mise / asdf. A configured interpreter whose executable is gone (uninstalled,
// @upstream-comment 12
// /// moved) is skipped like PyCharm's "Invalid" SDKs, so runs fall back instead of
// @upstream-comment 13
// /// failing on a dead path.
// @upstream-comment 14
// /// `None` when the project interpreter is a run target's (see [`crate::container_python`]).
// @upstream-comment 15
// /// An absolute or `~/` path from the settings; `None` for anything else.
// @upstream-comment 16
// /// Why a folder added to an interpreter's paths stays off the import path.
// @upstream-comment 17
// /// Not an existing folder.
// @upstream-comment 18
// /// Not absolute or `~/`, or it holds the separator of `PYTHONPATH`.
// @upstream-comment 19
// /// A folder added to an interpreter's paths (All Interpreters › Show Paths), as it goes on the
// @upstream-comment 20
// /// import path.
// @upstream-comment 21
// // `PYTHONPATH` cannot hold a path with its separator in it: joining would fail every launch.
// @upstream-comment 22
// /// Whether the settings key `key` names the interpreter `python`. Paths are compared as
// @upstream-comment 23
// /// written, not through symlinks: a virtualenv's `python` links to its base interpreter, and
// @upstream-comment 24
// /// the two are different interpreters.
// @upstream-comment 25
// /// The folders the user added to `python`'s paths that can be imported from.
// @upstream-comment 26
// /// The interpreter a Python language server started for `server_root` analyses with: that
// @upstream-comment 27
// /// folder's own virtualenv unless an interpreter is configured, else the project interpreter.
// @upstream-comment 28
// /// An explicit project interpreter wins; otherwise use the closest virtualenv to the file.
// @upstream-comment 29
// /// The project Ruby: the configured one, else the `.ruby-version` / mise / asdf
// @upstream-comment 30
// /// install, else `ruby` on PATH.
// @upstream-comment 31
// /// The configured `node` executable's directory, else the `bin` of the Node.js the
// @upstream-comment 32
// /// project pins for mise / asdf.
// @upstream-comment 33
// /// The directory of the configured `php` executable (it also holds the matching `phpize`,
// @upstream-comment 34
// /// `pecl`…): put on the `PATH` so `#!/usr/bin/env php` scripts such as `vendor/bin/phpunit`
// @upstream-comment 35
// /// and Composer run on the selected interpreter.
// @upstream-comment 36
// /// The configured Rust toolchain's `bin` directory and rustup toolchain name.
// @upstream-comment 37
// /// The configured GOROOT, else the Go the project pins for mise / asdf.
// @upstream-comment 38
// /// The directory of the configured Zig install (holding `zig`), else `None` for `PATH`.
// @upstream-comment 39
// /// Runtime choices for package-manager based IDE tool installs.
// @upstream-comment 40
// /// Uses the same configured / project-pinned SDKs as Run and language servers.
// @upstream-comment 41
// /// Build tags and target OS settings intentionally do not apply to host tools.
// @upstream-comment 42
// /// A JDK setting: a JDK home, its `bin` or its `bin/java`.
// @upstream-comment 43
// /// The project JDK (`languages.java.jdk`), else the JDK the project pins for mise / asdf.
// @upstream-comment 44
// /// Module-specific JDK from `projectStructure.modules`, falling back to [`project_jdk`].
// @upstream-comment 45
// /// Effective Java language level (`8`, `11`, `17`, `21`, `25`) for `module`, checking
// @upstream-comment 46
// /// `projectStructure.modules` first, then `languages.java.languageLevel`.
// @upstream-comment 47
// /// The JDK chosen to run jdtls (`languages.java.jdtlsJdk`): `Ok(None)` when not
// @upstream-comment 48
// /// set, `Err` (the message) when it is not a JDK home.
// @upstream-comment 49
// /// Why the configured JDK path `p` is not used: gone (e.g. a version manager removed
// @upstream-comment 50
// /// it on upgrade) or not a JDK.
// @upstream-comment 51
// /// Maven runner JRE, falling back to the project JDK and then the POM's Java version.
// @upstream-comment 52
// /// Default environment shared by Maven sync, builds and run configurations.
// @upstream-comment 53
// /// `mvn` of the configured Maven home (`languages.java.maven.home`): the
// @upstream-comment 54
// /// executable itself, `<home>/bin/mvn` or `<bin>/mvn`; else of the Maven the project
// @upstream-comment 55
// /// pins for mise / asdf when it has no Maven wrapper. With `maven.daemon` on, the
// @upstream-comment 56
// /// Maven Daemon (`mvnd`) replaces all of that — it embeds its own Maven — unless
// @upstream-comment 57
// /// it is not installed or the runner JRE is older than the Java 17 its daemon
// @upstream-comment 58
// /// needs, in which case the build stays on mvn (with a logged warning).
// @upstream-comment 59
// // Without a selected JDK, mvnd picks its own Java, which may still be new enough.
// @upstream-comment 60
// /// The `mvnd` executable when the Maven Daemon is enabled: the configured home
// @upstream-comment 61
// /// (`languages.java.maven.mvndHome`, the executable itself or `<home>/bin/mvnd`),
// @upstream-comment 62
// /// else `$MVND_HOME`, else `mvnd` on `PATH`, else the common Homebrew / sdkman
// @upstream-comment 63
// /// locations. `None` = not found; the caller falls back to `mvn`.
// @upstream-comment 64
// /// Project launcher policy for sync and tool-window tasks.
// @upstream-comment 65
// // `gradlew` can't start without its jar, which `.gitignore`s with `*.jar` often leave
// @upstream-comment 66
// // out: run the distribution the wrapper already unpacked instead.
// @upstream-comment 67
// // Nothing to run instead: the wrapper's failure explains what is missing.
// @upstream-comment 68
// /// `bin/gradle` of the distribution `gradle/wrapper/gradle-wrapper.properties` names, once the
// @upstream-comment 69
// /// wrapper has unpacked it in `<gradle_user_home>/wrapper/dists` (and marked it complete).
// @upstream-comment 70
// // One directory per distribution URL hash, each holding the unpacked `gradle-<version>`.
// @upstream-comment 71
// // An unknown Gradle version cannot narrow the choice: the release alone decides.
// @upstream-comment 72
// /// The newest installed JDK that Gradle `gradle` runs on.
// @upstream-comment 73
// /// Default environment shared by Gradle model builds and Run configurations.
// @upstream-comment 74
// // https://docs.gradle.org/current/userguide/compatibility.html#java_runtime
// @upstream-comment 75
// /// Gradle JVM overrides Project JDK; model callers supply the module's fallback environment.
// @upstream-comment 76
// /// Settings › Build Tools › Gradle → jdtls `java.import.gradle.*`: the Java import of the Gradle
// @upstream-comment 77
// /// build in `build_dir` runs the same Gradle installation, user home and JVM as the IDE's own
// @upstream-comment 78
// /// Gradle runs ([`gradle_build_env`]: Gradle JVM, else the Project JDK, else an installed JDK
// @upstream-comment 79
// /// this Gradle version runs on). Without it a project that ships no wrapper is never imported,
// @upstream-comment 80
// /// one whose caches live in a configured user home resolves no dependencies, and an older Gradle
// @upstream-comment 81
// /// fails on the JDK jdtls itself runs on. The wrapper stays jdtls's default unless a local
// @upstream-comment 82
// /// distribution is chosen.
// @upstream-comment 83
// // No Project JDK and no Java version the build declares: jdtls would import on its own
// @upstream-comment 84
// // runtime, which an older Gradle cannot run on. Use an installed JDK this Gradle supports.
// @upstream-comment 85
// /// Gradle's Eclipse model, which jdtls imports the build through, leaves out project dependencies
// @upstream-comment 86
// /// a source set only compiles against (`compileOnly(project(":a"))`) and marks some as test-only,
// @upstream-comment 87
// /// so their classes don't resolve in the editor although Gradle compiles. jdtls's Gradle import
// @upstream-comment 88
// /// runs an init script that adds them, written to the first of `dirs` whose path has no
// @upstream-comment 89
// /// whitespace: Buildship stores the import's arguments joined by spaces and splits them again,
// @upstream-comment 90
// /// so `Application Support` would break the path. The name carries the script's hash, so
// @upstream-comment 91
// /// releases running side by side never overwrite each other's script.
// @upstream-comment 92
// /// Settings › Build Tools › Maven › Automatically download sources and Always update
// @upstream-comment 93
// /// snapshots → jdtls `java.maven.downloadSources` / `java.maven.updateSnapshots`.
// @upstream-comment 94
// /// Maven options from settings, placed before the goals: `-s <settings.xml>`,
// @upstream-comment 95
// /// `-t <toolchains.xml>`, `-Dmaven.repo.local=<dir>`, `-T <count>`, `-P <profiles>` and `-U`.
// @upstream-comment 96
// /// Applies the current Maven settings at launch, including temporary configurations
// @upstream-comment 97
// /// made before build-tool defaults stopped being stored in their command and arguments.
// @upstream-comment 98
// // The id records the user's original goals; only the settings prefix before them is derived.
// @upstream-comment 99
// /// The Maven local repository from settings: the configured one, else
// @upstream-comment 100
// /// `<localRepository>` of the configured user `settings.xml`; `None` = Maven's default.
// @upstream-comment 101
// /// The local repository a plain `mvn` uses when nothing is configured: `<localRepository>` of
// @upstream-comment 102
// /// `~/.m2/settings.xml`, else `~/.m2/repository`.
// @upstream-comment 103
// /// `<localRepository>` of a Maven `settings.xml`, with `${user.home}` expanded.
// @upstream-comment 104
// /// `settings_xml` with `<localRepository>` set to `repo`: an existing one is replaced, else
// @upstream-comment 105
// /// one goes right after the `<settings>` open tag. `None` without a `<settings>` element.
// @upstream-comment 106
// /// The user settings m2e (the JDTLS Maven import) reads, as a file and its text: the
// @upstream-comment 107
// /// configured `settings.xml`, else `~/.m2/settings.xml`, with the configured local
// @upstream-comment 108
// /// repository as its `<localRepository>`. m2e reads mirrors, servers and the local
// @upstream-comment 109
// /// repository from this file only, never from `-Dmaven.repo.local`, which is how the IDE's
// @upstream-comment 110
// /// own `mvn` runs get the configured repository (#1739). The file is `None` when there is none.
// @upstream-comment 111
// /// The user settings file m2e should read (see [`m2e_user_settings`]): the configured
// @upstream-comment 112
// /// `settings.xml` as it is when no local repository is configured or it already names that
// @upstream-comment 113
// /// one, else a derived copy under `<root>/.openidea/`. `None` = m2e's default applies.
// @upstream-comment 114
// /// `conf/settings.xml` of the Maven installation the IDE's `mvn` runs use (Settings ›
// @upstream-comment 115
// /// Maven home, a version manager's pin, else `mvn` on `PATH`; none with a project wrapper):
// @upstream-comment 116
// /// `mvn` reads its mirrors and repositories as global settings, m2e only when told to.
// @upstream-comment 117
// /// TypeScript `lib` directory for the selected version; `None` = the server's bundled one.
// @upstream-comment 118
// /// TypeScript 7's native executable when the selected TypeScript is one (see
// @upstream-comment 119
// /// [`native_typescript`]); `None` for the bundled one and TypeScript 6 and older.
// @upstream-comment 120
// /// Excludes project-relative Maven POM paths and the project's excluded folders (everything
// @upstream-comment 121
// /// below them, such as checkouts in `.worktrees`) from JDTLS import, preserving user exclusions.
// @upstream-comment 122
// /// `build_files` (`file:` URIs), when given, are the only build files jdtls imports: the
// @upstream-comment 123
// /// exclusions cannot leave out a module of a reactor jdtls imports.
// @upstream-comment 124
// // Java NIO glob syntax treats these characters specially even in literal paths.
// @upstream-comment 125
// // Builds below an excluded folder repeat the coordinates of the project's own builds (a
// @upstream-comment 126
// // checkout of the same repository) and would take their place: one project per name.
// @upstream-comment 127
// // A fresh workspace cannot retain Maven projects imported before unlinking.
// @upstream-comment 128
// // Folders hash apart from POMs of the same name; projects without excluded
// @upstream-comment 129
// // folders keep the workspace their unlinked POMs already had.
// @upstream-comment 130
// /// Explicit Gradle links constrain discovery and isolate JDT's persisted import state.
// @upstream-comment 131
// /// The settings section a Python type checker reads its analysis settings from:
// @upstream-comment 132
// /// basedpyright uses its own section, Pyright the `python` one. `None` for servers
// @upstream-comment 133
// /// that have no `analysis.extraPaths` (ty, pyrefly, Ruff, pylsp, …).
// @upstream-comment 134
// /// Adds attached dependency roots to basedpyright/Pyright's `analysis.extraPaths`, so
// @upstream-comment 135
// /// imports into projects configured in Project Structure › Dependencies resolve in the
// @upstream-comment 136
// /// editor too — not just in the IDE's own index/navigation.
// @upstream-comment 137
// ///
// @upstream-comment 138
// /// Existing paths (from the user's `pyrightconfig.json` / `[tool.basedpyright]`, or a
// @upstream-comment 139
// /// container run target) are kept first and de-duplicated: `merge` replaces arrays
// @upstream-comment 140
// /// wholesale, so it cannot be used here. Paths are IPC-style (`/`-separated) to match
// @upstream-comment 141
// /// the container snapshot's `extraPaths`.
// @upstream-comment 142
// /// `value[key]`, made an empty object when it is missing or not an object; `value` too.
// @upstream-comment 143
// /// Editor › Inspections › Java: "Serializable class without 'serialVersionUID'" (off by default,
// @upstream-comment 144
// /// as in IntelliJ IDEA). ECJ reports it, so it is a compiler option rather than a filter.
// @upstream-comment 145
// /// ECJ's level for a missing `serialVersionUID`, from the inspection profile in effect.
// @upstream-comment 146
// /// Workspace compiler defaults; Eclipse project preferences still take precedence.
// @upstream-comment 147
// /// Each variant has its own file, so changing an inspection restarts the server with it.
// @upstream-comment 148
// /// A Java language level as (file-name tag, JDT compliance value): `6` / `1.6` → `("6", "1.6")`,
// @upstream-comment 149
// /// `17` → `("17", "17")`. Levels 5–8 use JDT's `1.x` spelling; unknown values are ignored.
// @upstream-comment 150
// /// Like [`configure_java_compiler`], also applying the Project Structure Java language level
// @upstream-comment 151
// /// (`source`, `compliance`, `codegen.targetPlatform`) when configured.
// @upstream-comment 152
// // A `file:` URI: jdtls parses the setting as a URI when matching watched-file
// @upstream-comment 153
// // changes, which fails on a bare path with spaces. Explicit server settings win later.
// @upstream-comment 154
// /// Adjusts a language server's launch configuration from settings: interpreter
// @upstream-comment 155
// /// paths, toolchain `PATH`, env (`GOROOT`, `RUST_SRC_PATH`, `VIRTUAL_ENV`) and
// @upstream-comment 156
// /// server settings (`python.pythonPath`, rust-analyzer `check.command`, `typescript.tsdk`).
// @upstream-comment 157
// /// `root` is the project root, `server_root` the server's workspace root.
// @upstream-comment 158
// /// The executable to launch for `command`: the one chosen in settings, else for
// @upstream-comment 159
// /// commands with well-known install locations (Godot) the one found there.
// @upstream-comment 160
// /// `flutter` / `dart` of the Flutter SDK in Settings › Languages & Frameworks › Flutter, else
// @upstream-comment 161
// /// `None` (the search path). Dart is the SDK's own (`bin/cache/dart-sdk`), else its `bin/dart`
// @upstream-comment 162
// /// wrapper, which downloads it on first use.
// @upstream-comment 163
// /// Points a run configuration launching a bare tool name at the executable from
// @upstream-comment 164
// /// [`tool_command`] (Godot apps live outside the search path; `flutter` / `dart` follow the
// @upstream-comment 165
// /// Flutter SDK setting).
// @upstream-comment 166
// /// The environment folder holding `python` (`<env>/bin/python`, `<env>/Scripts/python.exe`):
// @upstream-comment 167
// /// a virtualenv, or a conda or pixi environment.
// @upstream-comment 168
// // An executable chosen from a Node.js installation (`~/.nvm/versions/node/v26/bin/tsc`,
// @upstream-comment 169
// // its `npx`) runs on that Node: its `#!/usr/bin/env node` finds the `node` beside it.
// @upstream-comment 170
// // `java -jar` servers run on the project JDK when there is one, like JAR Application runs.
// @upstream-comment 171
// // Django's template tags, filters and template folders are read by running a script
// @upstream-comment 172
// // with the interpreter in one of these environment folders.
// @upstream-comment 173
// // Only non-default values: rust-analyzer's own defaults (and the
// @upstream-comment 174
// // language definition's options) stay untouched otherwise.
// @upstream-comment 175
// // gopls retains omitted keys on reconfiguration. Explicit empty values
// @upstream-comment 176
// // restore defaults when the last project constraint is cleared.
// @upstream-comment 177
// // Settings › Language Servers options are merged later, so look at them too.
// @upstream-comment 178
// // The jdtls launcher forwards `--jvm-arg=` values to the JVM it starts.
// @upstream-comment 179
// // m2e (the Maven import) reads mirrors, servers and `<localRepository>`
// @upstream-comment 180
// // from the settings file — never from `-Dmaven.repo.local`. The
// @upstream-comment 181
// // derived file carries the configured local repository so the import
// @upstream-comment 182
// // downloads where the IDE's own `mvn` runs do (#1739).
// @upstream-comment 183
// // The JVM system property is still forwarded for JVM-level consumers,
// @upstream-comment 184
// // but it is the settings file above that m2e honors. A
// @upstream-comment 185
// // `-Dmaven.repo.local` the user put in their own jdtls VM options wins.
// @upstream-comment 186
// // Unset, java-analyzer finds a JDK and the Maven local repository the way Maven does;
// @upstream-comment 187
// // the server's own `initializationOptions` in settings are merged later and win.
// @upstream-comment 188
// // TypeScript 7 serves LSP itself: it replaces the tsserver-based server, whose plugin
// @upstream-comment 189
// // host goes away with it. The Vue language server's `@vue/typescript-plugin` loads into
// @upstream-comment 190
// // that host, so a Vue project that has the server keeps the vtsls route and its `.vue`
// @upstream-comment 191
// // support; elsewhere the native server still wins.
// @upstream-comment 192
// // Completing a JSX prop adds `=""` or `={}` by its type, as vtsls does by default;
// @upstream-comment 193
// // TypeScript 7 adds no value unless asked.
// @upstream-comment 194
// // Hybrid mode: one program holds every .vue's virtual TypeScript, so the
// @upstream-comment 195
// // heap must clear it (vtsls' default 3072 dies in a GC death spiral), and
// @upstream-comment 196
// // the syntax tsserver duplicates the plugin and its file watching.
// @upstream-comment 197
// // A configured project resolves its own types; the typings installer only
// @upstream-comment 198
// // serves inferred projects and keeps scanning npm in the background.
// @upstream-comment 199
// // The project's own Vite / Rollup / esbuild aliases replace the Vue template's `@`.
// @upstream-comment 200
// // Intelephense reads it as `intelephense.environment.phpVersion` (`workspace/configuration`).
// @upstream-comment 201
// // Node-based servers (`#!/usr/bin/env node`) run on the selected Node.js.
// @upstream-comment 202
// // PHP servers (phpactor, `php intelephense`-style wrappers) on the selected PHP.
// @upstream-comment 203
// // Gems install to the Ruby's bindir, which is not always on `PATH` (Homebrew).
// @upstream-comment 204
// // Last: it finds the server on the `PATH` set above.
// @upstream-comment 205
// // Biome lints with the project's own version (its configuration follows that version's
// @upstream-comment 206
// // schema); an explicit executable setting still wins.
// @upstream-comment 207
// /// Registers the companion module-resolution plugin for the Vue hybrid mode's tsserver.
// @upstream-comment 208
// /// The Vue plugin only resolves imports that name the
// @upstream-comment 209
// /// `.vue` file: a directory `index.js` re-exporting a sibling `.vue`
// @upstream-comment 210
// /// (`import ChildButton from './ChildButton'`) leaves the component `any`, and with it every
// @upstream-comment 211
// /// `@event="method"` handler type in the project's templates (#3728; VS Code patches tsserver
// @upstream-comment 212
// /// itself for this). The companion plugin retries only what tsserver and the Vue plugin left
// @upstream-comment 213
// /// unresolved, so it is registered after theirs. No-op without it (no Vue language server).
// @upstream-comment 214
// /// Registers the tsserver plugin that adds the Vite / Rollup / esbuild path aliases of each
// @upstream-comment 215
// /// package under `server_root` to that package's tsserver projects' `paths`, below
// @upstream-comment 216
// /// tsconfig.json / jsconfig.json's own (#6020). Only vtsls hosts tsserver plugins (not
// @upstream-comment 217
// /// TypeScript 7's native server). No-op without aliases.
// @upstream-comment 218
// /// Registers CSS Modules Kit (`@css-modules-kit/ts-plugin`, installed under `location`) as a
// @upstream-comment 219
// /// vtsls global plugin when a tsconfig.json at, above or below `server_root` sets
// @upstream-comment 220
// /// `cmkOptions.enabled` (#6071). No-op elsewhere, and without the plugin (`None`).
// @upstream-comment 221
// // Both are Volar plugins sharing the tools' one `@volar/typescript`, which decorates a
// @upstream-comment 222
// // tsserver project once: only the first of them to load works. Outside a Vue project
// @upstream-comment 223
// // CSS Modules Kit goes first; a Vue project keeps Vue's (`<style module>` is Vue's own).
// @upstream-comment 224
// // ponytail: a monorepo whose root isn't the Vue package gives CSS Modules Kit the project.
// @upstream-comment 225
// /// Adds `plugin` to vtsls' `globalPlugins`, replacing an entry of the same name.
// @upstream-comment 226
// /// Adds `plugin` to vtsls' `globalPlugins` (replacing an entry of the same name), in front of
// @upstream-comment 227
// /// the plugin named `before` when that one is there, else last.
// @upstream-comment 228
// /// Leaves out CSS's vtsls route (`languages/css.toml`) while the CSS Modules Kit plugin is not
// @upstream-comment 229
// /// installed: without it vtsls has nothing for CSS files.
// @upstream-comment 230
// /// Lets vtsls load the tsserver plugins that the project's tsconfig.json / jsconfig.json
// @upstream-comment 231
// /// declare (Next.js) with any TypeScript version, from a plugin probe location under
// @upstream-comment 232
// /// `data_dir` that loads the project's packages (#6336). A plugin the IDE registers globally
// @upstream-comment 233
// /// keeps the IDE's copy, also when a tsconfig names it, so call this after those are
// @upstream-comment 234
// /// registered. No-op without declared plugins, and for TypeScript 7's native server.
// @upstream-comment 235
// /// The servers `language` uses after Settings › Language Servers: the
// @upstream-comment 236
// /// definition's ones that aren't disabled, then the ones defined in settings for it.
// @upstream-comment 237
// /// Built-in servers given an executable path in Settings › Language Servers, as
// @upstream-comment 238
// /// (definition's command, path): they run that executable (see [`server_launch_overrides`]).
// @upstream-comment 239
// /// Adds the servers defined in settings to the languages they serve (to list
// @upstream-comment 240
// /// them with the tools); disabled ones stay so they can be turned back on.
// @upstream-comment 241
// /// Command and arguments from Settings › Language Servers; applied before
// @upstream-comment 242
// /// [`configure_server`] so toolchain adjustments (a custom path, JVM args) still follow.
// @upstream-comment 243
// // The user's own program, not the one approved for a plugin.
// @upstream-comment 244
// // A server shipped as a runnable jar (groovy-language-server-all.jar) runs on `java -jar`;
// @upstream-comment 245
// // `configure_server` then picks the project JDK's `java`.
// @upstream-comment 246
// /// Environment, features, `initializationOptions` and `workspace/configuration`
// @upstream-comment 247
// /// settings from Settings › Language Servers; applied last so they win over derived values.
// @upstream-comment 248
// /// vue-language-server loads TypeScript as a library (`--tsdk`, else its own
// @upstream-comment 249
// /// `require('typescript')`): the selected version, else its own, else the
// @upstream-comment 250
// /// project's — whichever still has the language-service API.
// @upstream-comment 251
// /// ngserver loads TypeScript and `@angular/language-service` from probe
// @upstream-comment 252
// /// locations: its own package (it depends on both), then the project. A selected
// @upstream-comment 253
// /// TypeScript version goes first (`--tsdk`); the project's Angular version decides
// @upstream-comment 254
// /// the template syntax. Without its package the server can't start.
// @upstream-comment 255
// // Found as the launcher finds it; missing, it asks to be installed.
// @upstream-comment 256
// // The server splits the list at commas.
// @upstream-comment 257
// // Launch the server whose package is probed, not another one on the path.
// @upstream-comment 258
// // The project root is an ancestor of the server's.
// @upstream-comment 259
// /// Whether `cmd` is a Python executable by its name (`python`, `python3.12`, `python.exe`).
// @upstream-comment 260
// /// [`maven_options`] grouped with each option's value.
// @upstream-comment 261
// /// Whether the configuration sets the same option, including attached and long forms.
// @upstream-comment 262
// /// Settings options precede the goals. Tool-window checkbox profiles are additive;
// @upstream-comment 263
// /// profiles explicitly typed in the configuration replace the Settings profiles.
// @upstream-comment 264
// /// The interpreter target or project default; an explicit local choice returns an empty id.
// @upstream-comment 265
// // The project interpreter is a run target's: Python runs there.
// @upstream-comment 266
// /// Whether the configuration's `JAVA_HOME` is the one Settings choose (the Maven runner JRE,
// @upstream-comment 267
// /// the Gradle JVM) rather than a choice of its own: an IDE-generated build-tool configuration —
// @upstream-comment 268
// /// a Maven goal or Gradle task from the tool window — carries the model's `JAVA_HOME`, which
// @upstream-comment 269
// /// Settings derived when the model was built (IDEA has no JRE field on such a task either).
// @upstream-comment 270
// /// Such a value is derived: Settings win, and [`without_derived`] drops it, so a corrected JDK
// @upstream-comment 271
// /// applies to the next run, also across a restart (#2433). Every other configuration keeps its
// @upstream-comment 272
// /// own `JAVA_HOME`, even one this build cannot parse.
// @upstream-comment 273
// /// Applies the `JAVA_HOME` of `env` (the one Settings resolved) to `c`. A derived value is
// @upstream-comment 274
// /// replaced, also when Settings resolve none (a dead path must not outlive the setting it came
// @upstream-comment 275
// /// from); an explicit `JAVA_HOME` of the configuration still wins.
// @upstream-comment 276
// /// The Maven environment from Settings (the runner JRE), applied to `c`: a derived `JAVA_HOME`
// @upstream-comment 277
// /// is replaced, an explicit one stays (see [`apply_java_home`]).
// @upstream-comment 278
// /// Points run configurations at the selected toolchains: Python configs use the
// @upstream-comment 279
// /// project interpreter, npm scripts the chosen package manager and Node.js,
// @upstream-comment 280
// /// cargo / go configs the selected toolchain, Maven / Gradle their runner JDK
// @upstream-comment 281
// /// (and Maven the configured home and options).
// @upstream-comment 282
// /// [`apply_to_run_configs`] with an inherited fallback project: a workspace member
// @upstream-comment 283
// /// (`root`) with no Python of its own (no interpreter setting, virtualenv or pin)
// @upstream-comment 284
// /// runs on the primary project's (`fallback`) — the module SDK a member without its
// @upstream-comment 285
// /// own inherits in IDEA. `None` keeps the configuration's own project.
// @upstream-comment 286
// // An interpreter whose executable is gone is skipped (like PyCharm's "Invalid"
// @upstream-comment 287
// // SDKs): the run configuration uses the venv / fallback instead of a dead path.
// @upstream-comment 288
// // Module-local toolchains, looked up once per owning module and only for the kinds using them.
// @upstream-comment 289
// // A module outside the project (an external linked build) keeps the project's choices.
// @upstream-comment 290
// // A member with no Python of its own runs on the primary project's.
// @upstream-comment 291
// // The member's explicit interpreter, else the inherited one, else the
// @upstream-comment 292
// // member's own venv / pin.
// @upstream-comment 293
// // Options for the runner itself (`uv run --with rich …`, `--no-sync`,
// @upstream-comment 294
// // `--project member`) only mean something to it: keep that command (#5874).
// @upstream-comment 295
// // `uv run python …` → `<interpreter> …`
// @upstream-comment 296
// // The configuration's own Node interpreter, else the project's.
// @upstream-comment 297
// // `ruby`, `bundle`, `rake`, `rspec` of the chosen interpreter when installed
// @upstream-comment 298
// // alongside it; the rest (a project `bin/rspec` binstub) stays as is.
// @upstream-comment 299
// // JAR Application's default JRE is the project JDK; a chosen JRE is an absolute `java`.
// @upstream-comment 300
// // A JUnit configuration runs the module's own Maven or Gradle command line: it needs
// @upstream-comment 301
// // that build's environment (its JDK), not another launcher or extra options.
// @upstream-comment 302
// /// `config` as it should be saved: without what [`apply_to_run_configs`] derives from
// @upstream-comment 303
// /// settings, so a configuration read from the run list, edited and saved keeps following
// @upstream-comment 304
// /// Languages & Frameworks instead of freezing today's toolchain (and the IDE's whole
// @upstream-comment 305
// /// `PATH`) into `run.toml`. A value counts as derived when applying settings to the
// @upstream-comment 306
// /// configuration without it produces it again: an environment entry (`PATH`,
// @upstream-comment 307
// /// `VIRTUAL_ENV`, `JAVA_HOME`, `GOROOT`, …) or an absolute command its bare name
// @upstream-comment 308
// /// resolves to (the project interpreter, a toolchain's `cargo` / `go`, Maven's `mvn`).
// @upstream-comment 309
// /// [`without_derived`] with the inherited fallback project the configuration runs with
// @upstream-comment 310
// /// (see [`apply_to_run_configs_in`]): a derived command or environment entry is derived
// @upstream-comment 311
// /// only when re-applying settings with the same fallback reproduces it.
// @upstream-comment 312
// // Until nothing changes: some entries are derived only once others are gone
// @upstream-comment 313
// // (the virtualenv's `PATH` is added only without `VIRTUAL_ENV`). An entry derived before
// @upstream-comment 314
// // the configuration's own choice (an npm script's Node interpreter) is derived too.
// @upstream-comment 315
// // Settings choose the `JAVA_HOME` of a generated build-tool configuration, also when
// @upstream-comment 316
// // a corrected setting no longer reproduces the value the model froze there (#2433).
// @upstream-comment 317
// // Settings › Maven's options, which applying puts back ahead of the goals.
// @upstream-comment 318
// // Generated configurations name the bare program (`java`), also on Windows where the
// @upstream-comment 319
// // derived path ends in `java.exe` (`flutter.bat`).
// @upstream-comment 320
// /// Command typed into a new terminal to activate the project virtualenv
// @upstream-comment 321
// /// (Tools › Terminal › "Activate virtualenv"). `shell` must be the resolved PTY shell.
// @upstream-comment 322
// // Not a shell (e.g. `docker exec` in a terminal tab): type nothing.
// @upstream-comment 323
// /// The prefix of the conda environment `python` belongs to (it holds `conda-meta/`).
// @upstream-comment 324
// /// `conda activate <prefix>` for a conda interpreter, as PyCharm does for a Conda project
// @upstream-comment 325
// /// interpreter: conda envs have no activate script of their own, and the shells' conda hook
// @upstream-comment 326
// /// comes from the installation (the env itself for `base`, the parent of `envs/`, else
// @upstream-comment 327
// /// `CONDA_EXE` or the `conda` on PATH). `name` is the shell's lowercased file stem.
// @upstream-comment 328
// // `<base>/bin/conda`, `<base>/condabin/conda[.bat]`, `<base>\Scripts\conda.exe`.
// @upstream-comment 329
// // Gone, duplicated, relative and a file: none of them reach the import path.
// @upstream-comment 330
// // One entry with the separator in it would make `PYTHONPATH` impossible to build.
// @upstream-comment 331
// // A configured interpreter is the one every server of the project uses.
// @upstream-comment 332
// // The Java import of a build that declares no Java version still needs a JVM its Gradle runs on.
// @upstream-comment 333
// // The Vue package the hybrid block finds through the command's package dir.
// @upstream-comment 334
// // A user-set limit wins over the automatic one.
// @upstream-comment 335
// // The IDE's Vue plugin is not replaced by the project's.
// @upstream-comment 336
// // TypeScript 7's native server hosts no plugins.
// @upstream-comment 337
// // The Vue server, as the hybrid block finds it through the tool's package dir.
// @upstream-comment 338
// // A Vue project whose TypeScript is 7: the native executable would take over.
// @upstream-comment 339
// // vtsls hosts the Vue plugin's tsserver; the native server cannot, so it loses.
// @upstream-comment 340
// // typescript-language-server gets no plugin route: the native server still applies.
// @upstream-comment 341
// // No tsconfig/jsconfig anywhere: inferred projects still want the typings installer.
// @upstream-comment 342
// // Without the Vue package there is no hybrid mode: nothing is injected. The
// @upstream-comment 343
// // command points at a bare binary, so the package lookup finds nothing
// @upstream-comment 344
// // (a bare name would resolve on the host's PATH and break the test).
// @upstream-comment 345
// // A user-set limit applies to plain TypeScript projects too.
// @upstream-comment 346
// // The wrapper distribution keeps the wrapper even with a home left over.
// @upstream-comment 347
// // Inside the script's closures a bare `apply` is the init script's own: on Gradle 7 the
// @upstream-comment 348
// // Eclipse plugin then fails to start and the whole import fails.
// @upstream-comment 349
// // An explicit Gradle JVM wins over the Project JDK.
// @upstream-comment 350
// // The folder and everything below it; glob characters in the path stay literal.
// @upstream-comment 351
// // Projects imported before the folder was excluded stay in the old workspace.
// @upstream-comment 352
// // Nothing unlinked: jdtls finds the build files itself.
// @upstream-comment 353
// // Homebrew's Ruby: `Gem.bindir` is not on `PATH`.
// @upstream-comment 354
// /// A conda prefix with its interpreter where conda puts it on this OS.
// @upstream-comment 355
// // A `--prefix` env elsewhere finds the installation through CONDA_EXE or PATH.
// @upstream-comment 356
// // Not a conda prefix.
// @upstream-comment 357
// // Outside the project: not the project's installation.
// END UPSTREAM COMMENT AUDIT
