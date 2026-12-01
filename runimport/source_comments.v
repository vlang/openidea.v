// Preserved comments from crates/ide-run/src/import/jetbrains.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module runimport

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! JetBrains run configurations (PyCharm, WebStorm, IntelliJ IDEA): the shared `.run/*.run.xml`
// @upstream-comment 2
// //! files, `.idea/runConfigurations/*.xml`, and the `RunManager` of `.idea/workspace.xml` without
// @upstream-comment 3
// //! its templates (`default="true"`) and temporary configurations. A configuration found in more
// @upstream-comment 4
// //! than one place is taken from the first, in that order.
// @upstream-comment 5
// //!
// @upstream-comment 6
// //! Python, Django server, Django tests, pytest, npm, Jest, Vitest, Node.js, Shell Script,
// @upstream-comment 7
// //! Application, JAR Application, Spring Boot, Go Application / Go Test, Flutter, Dockerfile and compound configurations become the
// @upstream-comment 8
// //! matching kinds; other types are skipped with their type.
// @upstream-comment 9
// //! `$PROJECT_DIR$` (and `$MODULE_DIR$`, `$MODULE_WORKING_DIR$`, `$ContentRoot$`,
// @upstream-comment 10
// //! `$ProjectFileDir$`, all the project directory here) and `$USER_HOME$` are replaced; another
// @upstream-comment 11
// //! path variable skips the configuration.
// @upstream-comment 12
// /// The files read, in order of precedence, with the name the summary gives them.
// @upstream-comment 13
// // IDEA writes a workspace.xml in every project it opens: it counts only with configurations to import.
// @upstream-comment 14
// /// The configurations of `manager` (`RunManager` in workspace.xml), without IDEA's templates for
// @upstream-comment 15
// /// new configurations and the temporary ones it makes for a single run.
// @upstream-comment 16
// // ------------------------------------------------------------------------- XML
// @upstream-comment 17
// /// An element of the file, with its attributes (values unescaped) and child elements.
// @upstream-comment 18
// /// `<option name="KEY" value="…"/>`, a direct child.
// @upstream-comment 19
// /// `<KEY value="…"/>` (the WebStorm types write their fields so).
// @upstream-comment 20
// // ------------------------------------------------------------------- mapping
// @upstream-comment 21
// /// What a `$NAME$` that isn't a known path macro does.
// @upstream-comment 22
// /// Skips the configuration: a path variable defined in the IDE, with no value here.
// @upstream-comment 23
// /// Stays as written: script text, where `$` belongs to the shell.
// @upstream-comment 24
// /// Modules `.idea/modules.xml` lists. `$MODULE_DIR$` is the module's content root: the project
// @upstream-comment 25
// /// directory in a single-module project, unknown here with several.
// @upstream-comment 26
// /// The configuration being converted used `$USER_HOME$`: its values belong to this machine.
// @upstream-comment 27
// /// A JSON string as the pytest configuration stores its `_new_*` fields (`"\"tests\""`).
// @upstream-comment 28
// /// A command line the run configuration forms parse back into `args` (`formatArgs` in the UI):
// @upstream-comment 29
// /// single quotes only where needed.
// @upstream-comment 30
// /// Regex-escaped for Jest / Vitest `-t`.
// @upstream-comment 31
// /// Replaces the path macros in `s`; another `$NAME$` skips the configuration.
// @upstream-comment 32
// /// Replaces the path macros in `s`, which IDEA writes in every option of a configuration
// @upstream-comment 33
// /// (script text included); `unknown` says what another `$NAME$` does.
// @upstream-comment 34
// // Which module's directory is unknown here when there are several.
// @upstream-comment 35
// /// A filesystem path: expand IDEA's macros before converting a file URL.
// @upstream-comment 36
// /// Words of a parameters field, split like IDEA's `ParametersListUtil.parse`.
// @upstream-comment 37
// /// Words of a command line, paths inside the project relative to `dir`.
// @upstream-comment 38
// /// The working directory (absolute) and the configuration's `cwd`.
// @upstream-comment 39
// // Values of this machine (its home) stay out of the shared run.toml.
// @upstream-comment 40
// // IDEA's "Allow multiple instances".
// @upstream-comment 41
// /// Keep Docker's form fields; the frontend resolves the server name to a saved connection
// @upstream-comment 42
// /// and uses the native Dockerfile type to generate the platform's run and stop commands.
// @upstream-comment 43
// // The resolved connection ID belongs to this machine, not to the shared project.
// @upstream-comment 44
// /// A Go Application (`GoApplicationRunConfiguration`) or Go Test configuration. Both share
// @upstream-comment 45
// /// the kind (package / file / directory), the target node, `go_parameters` (go tool
// @upstream-comment 46
// /// arguments) and envs; a test adds a `pattern` and program arguments go after `-args`.
// @upstream-comment 47
// // The form's module is the working directory relative to the project root.
// @upstream-comment 48
// /// The Flutter plugin's configuration (its `SdkFields`): `flutter run` in the entry's package,
// @upstream-comment 49
// /// `--flavor=<buildFlavor>` then `additionalArgs` after the entry, in the order the Flutter
// @upstream-comment 50
// /// form writes them. `attachArgs` (for Flutter Attach) is a form field: with it the form's
// @upstream-comment 51
// /// params are stored.
// @upstream-comment 52
// // `<option name="envs"><map><entry key=… value=…/></map></option>`.
// @upstream-comment 53
// // ------------------------------------------------------------- Python
// @upstream-comment 54
// /// The interpreter (`SDK_HOME` when the configuration doesn't use the module's), its
// @upstream-comment 55
// /// options, and the working directory.
// @upstream-comment 56
// // A flag (`AbstractPythonRunConfiguration.java:320-321`): `false` leaves nothing out.
// @upstream-comment 57
// /// `envs`, `PARENT_ENVS`, `ENV_FILES` and the EnvFile plugin's files.
// @upstream-comment 58
// // PyCharm 2024+: "Paths to .env files", joined with `File.pathSeparator`.
// @upstream-comment 59
// /// Environment variables, as written: IDEA doesn't put path macros there
// @upstream-comment 60
// /// (`RunConfigurationPathMacroFilter`), and the Python and Shell types pass `$NAME$` through as is.
// @upstream-comment 61
// /// The EnvFile plugin (`net.ashald.envfile`): its enabled `.env` entries.
// @upstream-comment 62
// /// `manage.py` relative to the working directory: there, at the root, or one level down.
// @upstream-comment 63
// // The Django tests form runs `manage.py` from the working directory; another place stays a Python run.
// @upstream-comment 64
// // A test configuration either way: the test tree reads `manage.py test` output in a Python run too.
// @upstream-comment 65
// // As `PyTestConfiguration` (intellij-community `PyTest.kt:151-153`, `:181-183`): parameters only
// @upstream-comment 66
// // follow a Python target (`name[params]`), keywords go to `-k` unless the target is custom.
// @upstream-comment 67
// // Not a module of the project (an installed package): pytest finds it by name.
// @upstream-comment 68
// // Single quotes group words here too (`PyTestsShared.kt:671`).
// @upstream-comment 69
// /// PyCharm's Unittests: a Python target (`tests.test_money.TestRound`) as unittest's name, a
// @upstream-comment 70
// /// file as its path, a folder discovered (`discover -s`, with the configuration's pattern).
// @upstream-comment 71
// /// PyCharm's Doctests: a file, or a Python target (`shop.money.round_eur`) as the IDE's
// @upstream-comment 72
// /// `file::qualname` (the module found on disk like pytest's targets).
// @upstream-comment 73
// /// A pytest Python target (`tests.test_money.TestRound.test_eur`) as the node id PyCharm
// @upstream-comment 74
// /// passes (`tests/test_money.py::TestRound::test_eur`, intellij-community `PyTestsShared.kt:366-400`):
// @upstream-comment 75
// /// the longest prefix that is a module on disk (`a/b.py` or `a/b/__init__.py`, from the working
// @upstream-comment 76
// /// directory, then the project root), then the rest as `::` symbols. Relative to `dir`.
// @upstream-comment 77
// // ------------------------------------------------------------- JavaScript
// @upstream-comment 78
// /// The configuration's own Node interpreter; `None` for the project's (`project`).
// @upstream-comment 79
// /// Kinds without an interpreter field keep the project's and list the setting as ignored.
// @upstream-comment 80
// // The npm form's fields, so the interpreter shows there (and the rest still match).
// @upstream-comment 81
// // ------------------------------------------------------------- Java
// @upstream-comment 82
// // IDEA also stores SDK names here; those don't identify a JRE on this machine.
// @upstream-comment 83
// /// IDEA's Application and Spring Boot types, as the `application` / `spring-boot` forms run
// @upstream-comment 84
// /// them: `java <vm options> -cp ${classpath} <main> [--spring.profiles.active=…] <arguments>`
// @upstream-comment 85
// /// with the module's runtime classpath.
// @upstream-comment 86
// // Options the forms have no field for.
// @upstream-comment 87
// // ------------------------------------------------------------- Shell
// @upstream-comment 88
// /// A script file (with its interpreter) or script text, kept as the Shell Script form's fields.
// @upstream-comment 89
// // Both default to true when missing (`ShRunConfiguration.java:148-149`).
// @upstream-comment 90
// // Run directly, the script is the program: `./run.sh`, so it isn't looked up on the PATH.
// @upstream-comment 91
// // IDEA writes `$PROJECT_DIR$` / `$USER_HOME$` into the text too; any other `$` is the shell's.
// @upstream-comment 92
// /// Which quotes group words in a parameters field.
// @upstream-comment 93
// /// IDEA's `ParametersListUtil.parse`: words split at whitespace, grouped by quotes (dropped);
// @upstream-comment 94
// /// a backslash escapes only a quote, so Windows paths (`C:\p\out`) keep theirs.
// @upstream-comment 95
// /// A relative path as a program: `run.sh` → `./run.sh` (`../x` and rooted paths stay; `/opt/x`
// @upstream-comment 96
// /// has no drive on Windows but isn't relative either).
// @upstream-comment 97
// /// How IDEA joins a configuration's `.env` files (`File.pathSeparator`).
// @upstream-comment 98
// /// The `ENV_FILES` paths, joined with `separator` (intellij-community
// @upstream-comment 99
// /// `AbstractPythonRunConfiguration.java:303-304`, `:337`).
// @upstream-comment 100
// // A URL's scheme and optional drive letter aren't list separators.
// @upstream-comment 101
// /// The path a `file:` URL names, and `value` unchanged when it is not one.
// @upstream-comment 102
// ///
// @upstream-comment 103
// /// IDEA writes path options as URLs (`file://$PROJECT_DIR$`), which expand to
// @upstream-comment 104
// /// `file://C:/project` on Windows: the drive letter lands where a URL's authority
// @upstream-comment 105
// /// belongs. Parsing that as a path yields `C:project`, a drive-relative path that
// @upstream-comment 106
// /// then resolves against the project directory instead of replacing it.
// @upstream-comment 107
// // A real authority (`file://server/share`): a UNC path.
// @upstream-comment 108
// /// Keywords without the quotes around them (`"not slow"` → `not slow`).
// @upstream-comment 109
// /// Modules in `.idea/modules.xml` (0 without the file).
// @upstream-comment 110
// /// The folder (relative, `""` for the project's own) of IDEA module `name`: a Maven module is
// @upstream-comment 111
// /// named after its `artifactId` (usually its folder), a Gradle one `<project>.<path>.<source set>`.
// @upstream-comment 112
// // A Maven module is named after its artifactId, so that match wins over a folder of the same
// @upstream-comment 113
// // name anywhere above it (a checkout folder named like a child module's artifactId).
// @upstream-comment 114
// /// The shallowest build folder under `root` (itself included) that `names` accepts.
// @upstream-comment 115
// /// The `artifactId` of the module's own `pom.xml` (not its parent's).
// @upstream-comment 116
// /// `--settings` from PyCharm's "Settings" field: a file (`mysite/settings/dev.py`, relative to
// @upstream-comment 117
// /// the project) becomes its module relative to the working directory; a module stays as it is.
// @upstream-comment 118
// // IDEA on Windows: the drive letter sits where the authority belongs.
// @upstream-comment 119
// // Not a URL: left alone, including a bare Windows path.
// @upstream-comment 120
// /// The property the bug broke: `working_dir` joins its `cwd` onto the project
// @upstream-comment 121
// /// directory, so a URL that reads as a relative path resolves inside it instead
// @upstream-comment 122
// /// of replacing it.
// END UPSTREAM COMMENT AUDIT
