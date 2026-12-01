// Preserved comments from crates/ide-tools/src/registry.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module toolregistry

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! The installable tools, keyed by the server / adapter `name` used in
// @upstream-comment 2
// //! `languages/*.toml`.
// @upstream-comment 3
// /// Loaded into another tool's process, e.g. a jdtls agent.
// @upstream-comment 4
// /// A command the IDE itself runs, e.g. the Dev Containers CLI.
// @upstream-comment 5
// /// Where release archives come from.
// @upstream-comment 6
// /// One pinned archive, verified against its SHA-256 before extraction.
// @upstream-comment 7
// /// Latest GitHub release of `owner/repo`; assets plus links in the release notes.
// @upstream-comment 8
// /// Assets from a specific GitHub release tag.
// @upstream-comment 9
// /// `api.releases.hashicorp.com` product.
// @upstream-comment 10
// /// Latest Eclipse JDT LS milestone tarball from download.eclipse.org.
// @upstream-comment 11
// /// Latest version of a VS Code extension (`.vsix`) on open-vsx.org.
// @upstream-comment 12
// /// Latest release of a Maven Central artifact (the `.jar` itself).
// @upstream-comment 13
// /// An app-owned plugin jar, materialized without a network download.
// @upstream-comment 14
// /// `rustup component add <component>`.
// @upstream-comment 15
// /// npm / pnpm packages installed into `<tools>/node_modules`; the first is the primary one.
// @upstream-comment 16
// /// `go install <module>` with `GOBIN=<tools>/<name>/bin`.
// @upstream-comment 17
// /// A private virtualenv at `<tools>/<name>/venv` (uv when available).
// @upstream-comment 18
// /// `python3 -m pip install --user <package>`; detected by importing `module`.
// @upstream-comment 19
// /// A pure-Python package unpacked into `<tools>/<name>/lib` (`pip install --target`,
// @upstream-comment 20
// /// universal wheel), put on `PYTHONPATH` of whichever interpreter runs it.
// @upstream-comment 21
// /// `gem install` into `<tools>/<name>/gems`, launched through `GEM_HOME` wrappers in `bin/`.
// @upstream-comment 22
// /// `gem install <gem>` into the active Ruby (the project's, installed from a project window),
// @upstream-comment 23
// /// launched through that Ruby's own executables. For tools that re-launch themselves under
// @upstream-comment 24
// /// Bundler (ruby-lsp), which breaks in a gem home under a path with spaces
// @upstream-comment 25
// /// (`~/Library/Application Support`: Bundler `exec`s a lone path string, and Ruby splits it).
// @upstream-comment 26
// /// `dotnet tool install --tool-path <tools>/<name>/tool <package>`, launched
// @upstream-comment 27
// /// through `DOTNET_ROOT` wrappers in `bin/`.
// @upstream-comment 28
// /// Platform archive download into `<tools>/<name>/`.
// @upstream-comment 29
// /// Executables provided; the first is the one launched by the IDE. A `.jar`
// @upstream-comment 30
// /// is a plugin bundle loaded by another tool (copied to `bin/` under this name).
// @upstream-comment 31
// /// Used when the primary installer is unavailable.
// @upstream-comment 32
// /// Version query: a command (looked up next to the main binary first) and its args.
// @upstream-comment 33
// /// Runtimes the tool runs on, found on `PATH`: command and why it is needed.
// @upstream-comment 34
// /// The TypeScript these npm servers load as a library (`tsserver.js`, `ts.server`):
// @upstream-comment 35
// /// TypeScript 7 (the native port) ships neither, and `@latest` resolves to it.
// @upstream-comment 36
// /// The CSS Modules tsserver plugin vtsls loads, at an exact version: a newer one comes with a
// @upstream-comment 37
// /// new pin here (the installed one then reads as missing and is offered again).
// @upstream-comment 38
// // Linter and formatter: `biome lsp-proxy` lints, and Reformat Code runs `biome format`.
// @upstream-comment 39
// // An npm plugin has no executable: this is the package vtsls loads from `<tools>/node_modules`.
// @upstream-comment 40
// // Brings the TypeScript and `@angular/language-service` it loads.
// @upstream-comment 41
// // Brings Tailwind CSS 3 and 4 for projects whose own `tailwindcss` isn't installed yet.
// @upstream-comment 42
// // One PHP archive for every platform, run through the project's PHP.
// @upstream-comment 43
// // Plain binaries per platform (`server-v*-<arch>-<os>[.exe]`).
// @upstream-comment 44
// // Plain binaries per platform (`phoxite-lsp-<target triple>[.exe]`), each with a
// @upstream-comment 45
// // `.sha256` beside it.
// @upstream-comment 46
// // The standalone DAP server; a Node script, launched through `node` by the bin wrapper.
// @upstream-comment 47
// // These distributions include the native JAR indexer next to the server.
// @upstream-comment 48
// // The single-binary .gz and Windows .zip assets do not.
// @upstream-comment 49
// // The jdtls bundle from vscode-java-debug (java-debug itself is EPL-1.0).
// @upstream-comment 50
// // Equinox removed getModuleClassLoader(boolean), breaking lombok.config lookup (lombok#4059);
// @upstream-comment 51
// // ECJ 3.46.200 keeps the constructor call in a constructor's statements, which
// @upstream-comment 52
// // @SneakyThrows / @NonNull must not wrap or precede (lombok#4089).
// @upstream-comment 53
// // Builders on compact record constructors need the patch in java/lombok/patches.
// @upstream-comment 54
// // Return to Maven Central once an official release includes all of these fixes.
// @upstream-comment 55
// // Source commit, build instructions and checksum: java/lombok/README.md.
// @upstream-comment 56
// // Current releases (kotlin-server-*): the CLI distribution is a
// @upstream-comment 57
// // .sit on macOS, .tar.gz on Linux and .win.zip on Windows. x64 ships as the
// @upstream-comment 58
// // un-suffixed archive, aarch64 as `-aarch64`; the un-suffixed one
// @upstream-comment 59
// // comes first in the release notes, which is what the x64 pattern
// @upstream-comment 60
// // matches first. Without a matching rule the installer used to fall
// @upstream-comment 61
// // through to a loose `kotlin-*.zip` pattern and POSIX picked the
// @upstream-comment 62
// // Windows archive (#723).
// @upstream-comment 63
// // Old releases named the archives kotlin-lsp-*.
// @upstream-comment 64
// // `bin/intellij-server` is the launcher; current releases still ship the
// @upstream-comment 65
// // `kotlin-lsp.sh` / `kotlin-lsp.cmd` wrappers around it, deprecated, and old ones only those.
// @upstream-comment 66
// // ElixirLS ships launcher scripts only: on first start they build the server
// @upstream-comment 67
// // with the Elixir / OTP found for the project (Mix.install, needs network).
// @upstream-comment 68
// /// Plugin tools and the tool that loads them.
// @upstream-comment 69
// // The Unity debugger comes with Unity projects, apart from the C# debugger.
// @upstream-comment 70
// // The host selects the formatter of each file (Prettier, oxfmt, Biome or dprint) and runs its own CLIs.
// @upstream-comment 71
// /// The v263 kotlin-server-* release notes: the CLI distribution archives plus
// @upstream-comment 72
// /// the VS Code extension and checksums; each platform must pick its native
// @upstream-comment 73
// /// distribution and the aarch64 archive must never be picked on x64.
// @upstream-comment 74
// // Current releases: `kotlin-lsp.sh` warns that it will go and execs `bin/intellij-server`.
// @upstream-comment 75
// // Older releases have only the script.
// END UPSTREAM COMMENT AUDIT
