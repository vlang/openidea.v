// Preserved comments from crates/ide-sdk/src/discover.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module sdkdiscover

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Finding installed interpreters and toolchains.
// @upstream-comment 2
// /// `conda env list` starts conda's own Python and reports the frozen state of every
// @upstream-comment 3
// /// registered prefix — seconds even on a warm machine (26.x measured 2–3 s), which a
// @upstream-comment 4
// /// `--version` budget cannot spare (#3729).
// @upstream-comment 5
// /// Installed SDKs of `kind`, project-local ones (`root`) first. Blocking: runs
// @upstream-comment 6
// /// `--version` queries in parallel.
// @upstream-comment 7
// /// Moves the install the project pins for mise / asdf after the project's own SDKs
// @upstream-comment 8
// /// (virtualenvs), ahead of the rest.
// @upstream-comment 9
// /// Runs `f` over `items` on scoped threads (version queries spawn processes).
// @upstream-comment 10
// // ------------------------------------------------------------------ python
// @upstream-comment 11
// /// Project-local virtualenv directories checked by auto-detection, in order.
// @upstream-comment 12
// /// `<root>/<venv>/bin/python` of the first project virtualenv or pixi environment, else the
// @upstream-comment 13
// /// interpreter of the project's Pipenv environment or its `default` Hatch environment, in that order.
// @upstream-comment 14
// /// Pipenv's active workon home first, followed by the other conventional location.
// @upstream-comment 15
// /// How many folders pipenv searches for a `Pipfile`, the project's own and those above it
// @upstream-comment 16
// /// (`PIPENV_MAX_DEPTH`, 10 by default).
// @upstream-comment 17
// /// The folder of the `Pipfile` pipenv uses for a project opened at `root`: the nearest one in
// @upstream-comment 18
// /// `root` or the folders above it, searched as pipenv does.
// @upstream-comment 19
// /// The folder name pipenv gives the environment of the project whose `Pipfile` is in `dir`
// @upstream-comment 20
// /// (`venv_locator._get_virtualenv_hash`): the folder's name with shell-special characters
// @upstream-comment 21
// /// replaced and cut to 42 characters, `-`, and the URL-safe base64 of the first 6 bytes of
// @upstream-comment 22
// /// the SHA-256 of the `Pipfile` path.
// @upstream-comment 23
// /// The project a Pipenv virtualenv belongs to. Pipenv records the project folder in
// @upstream-comment 24
// /// `<venv>/.project`; virtualenvwrapper does too, so the environment must also carry the
// @upstream-comment 25
// /// name pipenv derives from that project's `Pipfile`, or be the project's own `.venv`.
// @upstream-comment 26
// /// The interpreter of the Pipenv environment `pipenv --venv` names for the project at `root`,
// @upstream-comment 27
// /// found without starting pipenv, which takes about a second.
// @upstream-comment 28
// /// A project-local environment, an explicitly selected path or name, or Pipenv's hashed name.
// @upstream-comment 29
// // Pipenv hashes the path it was started in, which may or may not have its symlinks resolved.
// @upstream-comment 30
// /// `/usr/bin/python3` on macOS is a stub that opens an installer dialog when
// @upstream-comment 31
// /// the Command Line Tools are missing; never run it then.
// @upstream-comment 32
// /// Prefixes named by `conda env list`: `base * /opt/conda`, `myenv  /opt/conda/envs/myenv`,
// @upstream-comment 33
// /// a `--prefix` env shown as a bare path, comment lines skipped (#2240).
// @upstream-comment 34
// // `name   /path` or a bare `/path` (a --prefix env shows no name): the path
// @upstream-comment 35
// // starts at the first rooted prefix — a drive letter, '/', '~' or '\\\\' —
// @upstream-comment 36
// // so names and the stripped "# conda environments:" header never leak, and
// @upstream-comment 37
// // paths with spaces (C:\\Program Files\\...) stay whole.
// @upstream-comment 38
// /// Prefixes from conda's `~/.conda/environments.txt` registry: one absolute path per
// @upstream-comment 39
// /// line, blanks and `#` comments skipped (#3729).
// @upstream-comment 40
// /// Default conda installation folders: per-user ones in the home directory, Homebrew's and
// @upstream-comment 41
// /// `/opt`'s, and the all-users install in `%ProgramData%` on Windows.
// @upstream-comment 42
// /// The `conda` executable of the installation at `root`: `Scripts\conda.exe` on Windows,
// @upstream-comment 43
// /// `bin/conda` elsewhere.
// @upstream-comment 44
// /// The conda installation a conda interpreter belongs to: its own prefix for `base`
// @upstream-comment 45
// /// (it holds `condabin/`), else the installation whose `envs/` holds it.
// @upstream-comment 46
// /// The conda to create an environment with when `base` is the interpreter picked for its
// @upstream-comment 47
// /// Python version: the conda of `base`'s own installation, else [`conda_exe`].
// @upstream-comment 48
// // A bare version (`3.12`) names no installation.
// @upstream-comment 49
// /// The conda to run: the one on PATH, else `CONDA_EXE`, else the conda of an installation
// @upstream-comment 50
// /// in a default folder or behind a prefix in `~/.conda/environments.txt`. The Windows
// @upstream-comment 51
// /// installers leave conda off PATH by default, while its environments are still listed.
// @upstream-comment 52
// /// [`conda_exe`] past PATH, with the default folders (`guesses`) passed in.
// @upstream-comment 53
// // A registered prefix is an installation itself (`base`) or `<installation>/envs/<name>`.
// @upstream-comment 54
// /// Environment for running an installation's conda without activating it: on Windows its
// @upstream-comment 55
// /// DLLs (`Library\bin`, which holds OpenSSL) must be on PATH, as activation would put them.
// @upstream-comment 56
// /// The PATH conda's activation puts in front for the installation of `conda`
// @upstream-comment 57
// /// (`<root>\Scripts\conda.exe` or `<root>\condabin\conda.bat`), then `current`.
// @upstream-comment 58
// /// The host's directory conventions; a parameter so tests cover every platform.
// @upstream-comment 59
// /// Where Poetry creates virtualenvs: `POETRY_VIRTUALENVS_PATH`, else `virtualenvs` in its
// @upstream-comment 60
// /// cache dir — `POETRY_CACHE_DIR`, else `%LOCALAPPDATA%\pypoetry\Cache` (Windows),
// @upstream-comment 61
// /// `~/Library/Caches/pypoetry` (macOS) or `$XDG_CACHE_HOME/pypoetry` / `~/.cache/pypoetry`.
// @upstream-comment 62
// /// Hatch's name for the environment every project has.
// @upstream-comment 63
// /// Where Hatch keeps virtual environments: `env/virtual` in its data directory, which is
// @upstream-comment 64
// /// `HATCH_DATA_DIR`, else `%LOCALAPPDATA%\hatch` (Windows), `~/Library/Application Support/hatch`
// @upstream-comment 65
// /// (macOS) or `$XDG_DATA_HOME/hatch` / `~/.local/share/hatch`.
// @upstream-comment 66
// /// The folder name Hatch derives from a project's path: the first 8 characters of the URL-safe
// @upstream-comment 67
// /// base64 SHA-256 of the path, which it case-folds on Windows and macOS.
// @upstream-comment 68
// /// Python's `str.casefold()` for the letters a path is likely to hold: lower case, with the
// @upstream-comment 69
// /// letters that case-fold to more than their lower case expanded (`ß` → `ss`). `ponytail:` the
// @upstream-comment 70
// /// rest of Unicode's full case folding (Cherokee, Greek symbol variants, iota subscripts) is
// @upstream-comment 71
// /// lower-cased only; a project path with them gets no default environment picked.
// @upstream-comment 72
// /// The Hatch project and environment a virtualenv is, told by where it lives:
// @upstream-comment 73
// /// `…/env/virtual/<project name>/<project id>/<environment>`, the `default` environment being
// @upstream-comment 74
// /// the one named after the project. `None` for Hatch's internal environments (`hatch-test.py3.12`, …).
// @upstream-comment 75
// /// The folder Hatch takes as the project for `root`: the nearest one, `root` or above it, with a
// @upstream-comment 76
// /// `pyproject.toml` or `setup.py`, else `root` itself when it has a `hatch.toml`.
// @upstream-comment 77
// /// Resolve the default when applying a runtime or language server without starting Hatch.
// @upstream-comment 78
// // Hatch hashes the path it was started in, which may or may not have its symlinks resolved.
// @upstream-comment 79
// /// Where uv installs Pythons (`uv python dir`): `UV_PYTHON_INSTALL_DIR`, else `python` in its
// @upstream-comment 80
// /// data dir — `%APPDATA%\uv` on Windows (`%APPDATA%\uv\data` when an older uv made it), else
// @upstream-comment 81
// /// `$XDG_DATA_HOME/uv` / `~/.local/share/uv` (older uv on macOS: `~/Library/Application Support/uv`).
// @upstream-comment 82
// /// The interpreter of a uv-managed install: `python.exe` at its root on Windows, `bin/python3` elsewhere.
// @upstream-comment 83
// // pixi environments (`.pixi/envs/<env>`), which are no virtualenvs.
// @upstream-comment 84
// // The selected Pipenv environment may already be a project-local virtualenv.
// @upstream-comment 85
// // Virtualenvs managed by virtualenvwrapper / pipenv / poetry.
// @upstream-comment 86
// // Hatch environments of every project: `<project name>/<project id>/<environment>`.
// @upstream-comment 87
// // Conda's own registry of known prefixes (`~/.conda/environments.txt`, one path
// @upstream-comment 88
// // per line, kept current on create/remove/activation): names `--prefix` envs kept
// @upstream-comment 89
// // outside `envs/` just like `conda env list`, and reads even when the query below
// @upstream-comment 90
// // comes up empty — conda 26.x starts slowly enough to miss a short timeout, and a
// @upstream-comment 91
// // missed query hid every such env (#3729).
// @upstream-comment 92
// // A conda on PATH reveals a non-default install root (Anaconda on D:\, Miniconda
// @upstream-comment 93
// // in ProgramData): the binary lives at <root>/Scripts/conda.exe (Windows) or
// @upstream-comment 94
// // <root>/bin/conda. Without this, an install outside the home-dir guesses keeps
// @upstream-comment 95
// // every `envs/` environment invisible (#2240).
// @upstream-comment 96
// // `conda env list` also names `--prefix` envs kept outside `envs/` and envs_dirs
// @upstream-comment 97
// // configured in .condarc — every env the user sees on the CLI shows up here.
// @upstream-comment 98
// // Conda prefixes keep `python.exe` at the env root on Windows (`envs/x/python.exe`),
// @upstream-comment 99
// // not under Scripts/ like a virtualenv — probe every conventional location (#2240).
// @upstream-comment 100
// // A virtualenv's python is a symlink to its base interpreter: dedupe venvs by
// @upstream-comment 101
// // their own path, the rest by the resolved binary.
// @upstream-comment 102
// /// A runnable Python executable or virtualenv folder, named like detected SDKs.
// @upstream-comment 103
// // Run Python code: --version and pyvenv.cfg can still work after the base
// @upstream-comment 104
// // installation (including its standard library) has been removed.
// @upstream-comment 105
// // Every project has a `default`: the project names it, as Pipenv's are named.
// @upstream-comment 106
// // `.venv` inside a project reads better as the folder that holds it (the project,
// @upstream-comment 107
// // or a member such as `backend`), like PyCharm.
// @upstream-comment 108
// /// The prefix of a conda interpreter: `<env>/bin/python` on Unix, `<env>/python.exe` on Windows.
// @upstream-comment 109
// /// The name conda gives an environment: `base` for the installation itself (it holds
// @upstream-comment 110
// /// `condabin/`), else the prefix's folder (`envs/<name>`, or a `--prefix` env's directory).
// @upstream-comment 111
// /// `.pixi/envs/<env>` of a pixi interpreter (`<env>/python`, `<env>/bin/python`).
// @upstream-comment 112
// /// The name of a pixi interpreter's environment (`<env>` of `.pixi/envs/<env>`).
// @upstream-comment 113
// // ------------------------------------------------------------------ node
// @upstream-comment 114
// /// Node's own version managers, by where they keep installs below the home directory.
// @upstream-comment 115
// /// Where a Node on the search path comes from: its version manager, "system" for one
// @upstream-comment 116
// /// of the system's own bin directories, "path" for anything else the user put on `PATH`.
// @upstream-comment 117
// /// Where a PHP on the search path comes from: its version manager or distribution,
// @upstream-comment 118
// /// "system" for one of the system's own bin directories, "path" for anything else.
// @upstream-comment 119
// /// A PHP CLI named with its version, as Debian / Ubuntu (`ppa:ondrej/php`) install them:
// @upstream-comment 120
// /// `php8.1`, `php81`. Not `php-cgi8.1`, `phpize8.1` or `phpdbg8.1`.
// @upstream-comment 121
// /// The versioned PHP CLIs in `dirs`, in `PATH` order (sorted by name within a directory).
// @upstream-comment 122
// /// `php` CLIs: every one on `PATH` (also versioned ones, `php8.1`), Homebrew's versioned
// @upstream-comment 123
// /// formulae, PHP version managers, Laravel Herd, and the usual Windows distributions (XAMPP, Laragon).
// @upstream-comment 124
// // After the plain `php`: deduplication keeps `/usr/bin/php` over the `php8.3` it links to.
// @upstream-comment 125
// /// Newest version first, number by number (8.3.12 before 8.3.9); stable, so on equal
// @upstream-comment 126
// /// versions the `PATH` install stays first.
// @upstream-comment 127
// // Every Node on the search path, not only the first one `which` finds: an SSH
// @upstream-comment 128
// // session's minimal PATH puts /usr/bin ahead of the user's own ~/.local/bin, so
// @upstream-comment 129
// // /usr/bin/node would be the only install listed (#440).
// @upstream-comment 130
// // A mise / asdf shim picks the version by directory: its installs are listed instead.
// @upstream-comment 131
// // ------------------------------------------------------------------ rust
// @upstream-comment 132
// // A rustc not managed by rustup (Homebrew, distro packages).
// @upstream-comment 133
// // ------------------------------------------------------------------ go
// @upstream-comment 134
// // ------------------------------------------------------------------ zig
// @upstream-comment 135
// /// The directory holding the `zig` executable of the install rooted at `base`,
// @upstream-comment 136
// /// the way the common distributions lay it out: `zig` at the root (official
// @upstream-comment 137
// /// tarballs, mise / asdf installs), `<base>/bin/zig` (Homebrew) or one
// @upstream-comment 138
// /// directory down (zvm's nested version folders).
// @upstream-comment 139
// /// Zig toolchains: PATH, Homebrew, zvm and mise / asdf installs. `path` is the
// @upstream-comment 140
// /// directory holding `zig`, which is what `languages.zig.zig` stores.
// @upstream-comment 141
// /// The SDKs `dotnet --list-sdks` reports, newest first: only the `dotnet` that runs
// @upstream-comment 142
// /// `dotnet new` can use them.
// @upstream-comment 143
// /// `10.0.401 [/usr/local/share/dotnet/sdk]` lines, oldest first, as SDKs newest first.
// @upstream-comment 144
// // Official tarballs and mise / asdf installs: `zig` at the root.
// @upstream-comment 145
// // Homebrew: <opt>/bin/zig.
// @upstream-comment 146
// // zvm: one directory down.
// @upstream-comment 147
// // ------------------------------------------------------------------ typescript
// @upstream-comment 148
// /// `node_modules/typescript/lib` of the project (root or a direct workspace member).
// @upstream-comment 149
// // TypeScript 7 has no `tsserver.js`; its package directory stands for it (`native_tsdk`).
// @upstream-comment 150
// // ------------------------------------------------------------------ jdk
// @upstream-comment 151
// /// `KEY="value"` of a JDK `release` file.
// @upstream-comment 152
// /// A JDK as the SDK pickers list it (`Eclipse Adoptium 25.0.1`).
// @upstream-comment 153
// // ------------------------------------------------------------------ maven
// @upstream-comment 154
// /// Maven version from `lib/maven-core-<version>.jar`.
// @upstream-comment 155
// /// A Maven home (`bin/mvn` and `lib/`); Homebrew's formula keeps it in `libexec`.
// @upstream-comment 156
// // Windows' Maven ships `mvn.cmd` only (`which` looks for `mvn.exe`).
// @upstream-comment 157
// // Distributions the Maven wrapper downloaded: `dists/apache-maven-3.9.6-bin/<hash>/apache-maven-3.9.6`,
// @upstream-comment 158
// // or since wrapper 3.3 the home itself, `dists/apache-maven-3.9.6/<hash>`.
// @upstream-comment 159
// // Drive letters are shared across nextest's test processes; hold the lock until unmapping.
// @upstream-comment 160
// // A second env sorts after; the first with a Python wins.
// @upstream-comment 161
// // `base64.urlsafe_b64encode(sha256(path)).decode()[:8]`, the path case-folded on Windows and macOS.
// @upstream-comment 162
// // `"Straße".casefold()` is `strasse`, where lower-casing keeps the `ß`.
// @upstream-comment 163
// // Another project of the same name keeps its environments under its own id.
// @upstream-comment 164
// // Hatch's own test environments live beside the project's.
// @upstream-comment 165
// // Named by their project, as every project has a `default`.
// @upstream-comment 166
// // A project whose name starts like Hatch's internal environments keeps its `default`.
// @upstream-comment 167
// // A virtualenv that merely sits three folders deep is no Hatch environment.
// @upstream-comment 168
// // `sanitize(folder)[:42] + "-" + urlsafe_b64encode(sha256(Pipfile path).digest()[:6])`, from pipenv.
// @upstream-comment 169
// // virtualenvwrapper's `mkproject` writes `.project` too: its environment is not pipenv's,
// @upstream-comment 170
// // though it comes first and its project has a Pipfile.
// @upstream-comment 171
// // Opened in a sub-folder, the project is the one pipenv finds above it.
// @upstream-comment 172
// // Windows: python.exe at the prefix root.
// @upstream-comment 173
// // Unix: <prefix>/bin/python.
// @upstream-comment 174
// // A `--prefix` env outside envs/.
// @upstream-comment 175
// // `conda env list` on Windows with Anaconda on a second drive (#2240).
// @upstream-comment 176
// // conda 26.9.4 on Windows (`conda create -p D:\condaenvs\camera`) (#3729): the
// @upstream-comment 177
// // header grew the active/frozen legend, `--prefix` envs list bare paths, the
// @upstream-comment 178
// // install root repeats (registered twice), and nothing is active in that shell.
// @upstream-comment 179
// // `~/.conda/environments.txt` written by the same conda 26.9.4 (#3729).
// @upstream-comment 180
// // Windows: python.exe at the install root.
// @upstream-comment 181
// // Unix: bin/python3.
// @upstream-comment 182
// // uv's own bookkeeping folders (`.temp`, `.cache`) hold no interpreter.
// @upstream-comment 183
// /// A conda installation at `root`, its executable where conda puts it on this OS.
// @upstream-comment 184
// // Anaconda on another drive, known only because one of its environments is registered.
// @upstream-comment 185
// // A default install wins over the registry; CONDA_EXE wins over both.
// @upstream-comment 186
// // Native paths: the PATH logic only runs on Windows, but is checked everywhere.
// END UPSTREAM COMMENT AUDIT
