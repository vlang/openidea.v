// Native port of crates/ide-tools/src/registry.rs from OpenIDEA (Apache-2.0).
module toolregistry

const java_runtime = [RuntimeRequirement{ command: 'java', reason: 'Java is required (https://adoptium.net)' }]
const node_runtime = [RuntimeRequirement{ command: 'node', reason: 'Node.js is required (https://nodejs.org)' }]
const elixir_runtime = [RuntimeRequirement{ command: 'elixir', reason: 'Elixir is required (https://elixir-lang.org/install.html)' }]

const elixir_ls_assets = [any_arch(.mac, 'elixir-ls-v*.zip'), any_arch(.linux, 'elixir-ls-v*.zip'),
	any_arch(.windows, 'elixir-ls-v*.zip')]

fn ver(command string) VersionQuery {
	return VersionQuery{ command: command, args: ['--version'] }
}

fn mono_if_needed() []RuntimeRequirement {
	$if windows {
		return []
	} $else {
		return [RuntimeRequirement{
			command: 'mono'
			reason:  'Mono is required to run the Unity debugger (https://www.mono-project.com)'
		}]
	}
}

pub const typescript = 'typescript@6'
pub const css_modules_kit = '@css-modules-kit/ts-plugin@1.4.2'

pub const plugin_hosts = [
	PluginHost{ plugin: 'lombok', host: 'jdtls' },
	PluginHost{ plugin: 'css-modules-kit', host: 'vtsls' },
]

pub const tools = [
	ToolSpec{
		name:     'unity-debug'
		display:  'Unity Debugger'
		kind:     .debugger
		commands: ['unity-debug']
		method:   Release{
			source: Fixed{
				version: '3.0.1'
				url:     'https://github.com/Unity-Technologies/vscode-unity-debug/releases/download/Version-3.0.1/unity-debug-3.0.1.vsix'
				sha256:  '4fa00660e0b52b0413726f80962e7d3d6efd41ac6cfd4df39520cae4a8ba5bd0'
			}
			assets: [any_arch(.mac, '*.vsix'), any_arch(.linux, '*.vsix'),
				any_arch(.windows, '*.vsix')]
			locate: ['UnityDebug.exe']
		}

		homepage: 'https://github.com/Unity-Technologies/vscode-unity-debug'
		needs:    mono_if_needed()
	},
	ToolSpec{
		name:     'prettier'
		display:  'Prettier'
		kind:     .formatter
		commands: ['prettier']
		method:   Npm{ packages: ['prettier'] }
		version:  ver('prettier')
		needs:    node_runtime
		homepage: 'https://prettier.io'
	},
	ToolSpec{
		name:     'devcontainer'
		display:  'Dev Containers CLI'
		kind:     .cli
		commands: ['devcontainer']
		method:   Npm{ packages: ['@devcontainers/cli'] }
		version:  ver('devcontainer')
		needs:    node_runtime
		homepage: 'https://github.com/devcontainers/cli'
	},
	ToolSpec{
		name:     'gh'
		display:  'GitHub CLI'
		kind:     .cli
		commands: ['gh']
		method:   Release{
			source: GitHub{ repo: 'cli/cli' }
			assets: [
				rule(.mac, .arm64, 'gh_*_macOS_arm64.zip'),
				rule(.mac, .x64, 'gh_*_macOS_amd64.zip'),
				rule(.linux, .arm64, 'gh_*_linux_arm64.tar.gz'),
				rule(.linux, .x64, 'gh_*_linux_amd64.tar.gz'),
				rule(.windows, .arm64, 'gh_*_windows_arm64.zip'),
				rule(.windows, .x64, 'gh_*_windows_amd64.zip'),
			]
			locate: ['gh']
		}
		version:  ver('gh')
		needs:    []
		homepage: 'https://cli.github.com'
	},
	ToolSpec{
		name:     'oxfmt'
		display:  'oxfmt'
		kind:     .formatter
		commands: ['oxfmt']
		method:   Npm{ packages: ['oxfmt'] }
		version:  ver('oxfmt')
		needs:    node_runtime
		homepage: 'https://oxc.rs/docs/guide/usage/formatter'
	},
	ToolSpec{
		name:     'dprint'
		display:  'dprint'
		kind:     .formatter
		commands: ['dprint']
		method:   Npm{ packages: ['dprint'] }
		version:  ver('dprint')
		needs:    node_runtime
		homepage: 'https://dprint.dev'
	},
	ToolSpec{
		name:     'oxlint'
		display:  'oxlint'
		kind:     .language_server
		commands: ['oxlint']
		method:   Npm{ packages: ['oxlint'] }
		version:  ver('oxlint')
		needs:    node_runtime
		homepage: 'https://oxc.rs/docs/guide/usage/linter'
	},
	// Linter and formatter: `biome lsp-proxy` lints, and Reformat Code runs `biome format`.
	ToolSpec{
		name:     'biome'
		display:  'Biome'
		kind:     .language_server
		commands: ['biome']
		method:   Npm{ packages: ['@biomejs/biome'] }
		version:  ver('biome')
		needs:    node_runtime
		homepage: 'https://biomejs.dev'
	},
	ToolSpec{
		name:     'eslint'
		display:  'ESLint Language Server'
		kind:     .language_server
		commands: ['vscode-eslint-language-server']
		method:   Npm{ packages: ['vscode-langservers-extracted'] }

		homepage: 'https://github.com/hrsh7th/vscode-langservers-extracted'
		needs:    node_runtime
	},
	ToolSpec{
		name:     'stylelint'
		display:  'Stylelint Language Server'
		kind:     .language_server
		commands: ['stylelint-language-server']
		method:   Npm{ packages: ['@stylelint/language-server'] }

		homepage: 'https://github.com/stylelint/vscode-stylelint'
		needs:    node_runtime
	},
	ToolSpec{
		name:     'rust-analyzer'
		display:  'rust-analyzer'
		kind:     .language_server
		commands: ['rust-analyzer']
		method:   Rustup{ component: 'rust-analyzer' }
		fallback: Method(Release{
			source: OpenVsx{ namespace: 'rust-lang', extension: 'rust-analyzer' }
			assets: [
				rule(.mac, .arm64, 'rust-lang.rust-analyzer-*@darwin-arm64.vsix'),
				rule(.mac, .x64, 'rust-lang.rust-analyzer-*@darwin-x64.vsix'),
				rule(.linux, .arm64, 'rust-lang.rust-analyzer-*@linux-arm64.vsix'),
				rule(.linux, .x64, 'rust-lang.rust-analyzer-*@linux-x64.vsix'),
				rule(.windows, .arm64, 'rust-lang.rust-analyzer-*@win32-arm64.vsix'),
				rule(.windows, .x64, 'rust-lang.rust-analyzer-*@win32-x64.vsix'),
			]
			locate: ['rust-analyzer']
		})
		version:  ver('rust-analyzer')
		homepage: 'https://rust-analyzer.github.io'
		needs:    []
	},
	ToolSpec{
		name:     'vtsls'
		display:  'vtsls (TypeScript)'
		kind:     .language_server
		commands: ['vtsls']
		method:   Npm{ packages: ['@vtsls/language-server'] }

		homepage: 'https://github.com/yioneko/vtsls'
		needs:    []
	},
	ToolSpec{
		name:     'css-modules-kit'
		display:  'CSS Modules Kit (tsserver plugin)'
		kind:     .plugin
		// An npm plugin has no executable: this is the package vtsls loads from `<tools>/node_modules`.
		commands: ['@css-modules-kit/ts-plugin']
		method:   Npm{ packages: [css_modules_kit] }

		homepage: 'https://github.com/mizdra/css-modules-kit'
		needs:    []
	},
	ToolSpec{
		name:     'typescript-language-server'
		display:  'typescript-language-server'
		kind:     .language_server
		commands: ['typescript-language-server']
		method:   Npm{ packages: ['typescript-language-server', typescript] }
		version:  ver('typescript-language-server')
		homepage: 'https://github.com/typescript-language-server/typescript-language-server'
		needs:    []
	},
	ToolSpec{
		name:     'pyright'
		display:  'Pyright'
		kind:     .language_server
		commands: ['pyright-langserver', 'pyright']
		method:   Npm{ packages: ['pyright'] }
		version:  ver('pyright')
		homepage: 'https://github.com/microsoft/pyright'
		needs:    []
	},
	ToolSpec{
		name:     'basedpyright'
		display:  'basedpyright'
		kind:     .language_server
		commands: ['basedpyright-langserver', 'basedpyright']
		method:   PipVenv{ package: 'basedpyright' }
		version:  ver('basedpyright')
		homepage: 'https://docs.basedpyright.com'
		needs:    []
	},
	ToolSpec{
		name:     'ty'
		display:  'ty (Python)'
		kind:     .language_server
		commands: ['ty']
		method:   PipVenv{ package: 'ty' }
		version:  ver('ty')
		homepage: 'https://docs.astral.sh/ty/'
		needs:    []
	},
	ToolSpec{
		name:     'pylsp'
		display:  'pylsp-rope (Python refactorings)'
		kind:     .language_server
		commands: ['pylsp']
		method:   PipVenv{ package: 'pylsp-rope' }
		version:  ver('pylsp')
		homepage: 'https://github.com/python-rope/pylsp-rope'
		needs:    []
	},
	ToolSpec{
		name:     'pyrefly'
		display:  'Pyrefly (Python)'
		kind:     .language_server
		commands: ['pyrefly']
		method:   PipVenv{ package: 'pyrefly' }
		version:  ver('pyrefly')
		homepage: 'https://pyrefly.org'
		needs:    []
	},
	ToolSpec{
		name:     'ruff'
		display:  'Ruff'
		kind:     .language_server
		commands: ['ruff']
		method:   PipVenv{ package: 'ruff' }
		version:  ver('ruff')
		homepage: 'https://docs.astral.sh/ruff/'
		needs:    []
	},
	ToolSpec{
		name:     'black'
		display:  'Black'
		kind:     .formatter
		commands: ['black']
		method:   PipVenv{ package: 'black' }
		version:  ver('black')
		homepage: 'https://black.readthedocs.io'
		needs:    []
	},
	ToolSpec{
		name:     'djlsp'
		display:  'Django Template LSP'
		kind:     .language_server
		commands: ['djlsp']
		method:   PipVenv{ package: 'django-template-lsp' }
		version:  ver('djlsp')
		homepage: 'https://github.com/fourdigits/django-template-lsp'
		needs:    []
	},
	ToolSpec{
		name:     'bash-language-server'
		display:  'Bash Language Server'
		kind:     .language_server
		commands: ['bash-language-server']
		method:   Npm{ packages: ['bash-language-server'] }
		version:  ver('bash-language-server')
		homepage: 'https://github.com/bash-lsp/bash-language-server'
		needs:    []
	},
	ToolSpec{
		name:     'yaml-language-server'
		display:  'YAML Language Server'
		kind:     .language_server
		commands: ['yaml-language-server']
		method:   Npm{ packages: ['yaml-language-server'] }

		homepage: 'https://github.com/redhat-developer/yaml-language-server'
		needs:    []
	},
	ToolSpec{
		name:     'vscode-json-language-server'
		display:  'JSON Language Server'
		kind:     .language_server
		commands: ['vscode-json-language-server']
		method:   Npm{ packages: ['vscode-langservers-extracted'] }

		homepage: 'https://github.com/hrsh7th/vscode-langservers-extracted'
		needs:    []
	},
	ToolSpec{
		name:     'vscode-css-language-server'
		display:  'CSS Language Server'
		kind:     .language_server
		commands: ['vscode-css-language-server']
		method:   Npm{ packages: ['vscode-langservers-extracted'] }

		homepage: 'https://github.com/hrsh7th/vscode-langservers-extracted'
		needs:    []
	},
	ToolSpec{
		name:     'some-sass-language-server'
		display:  'Some Sass Language Server'
		kind:     .language_server
		commands: ['some-sass-language-server']
		method:   Npm{ packages: ['some-sass-language-server'] }

		homepage: 'https://github.com/wkillerud/some-sass'
		needs:    []
	},
	ToolSpec{
		name:     'vscode-html-language-server'
		display:  'HTML Language Server'
		kind:     .language_server
		commands: ['vscode-html-language-server']
		method:   Npm{ packages: ['vscode-langservers-extracted'] }

		homepage: 'https://github.com/hrsh7th/vscode-langservers-extracted'
		needs:    []
	},
	ToolSpec{
		name:     'dockerfile-language-server'
		display:  'Dockerfile Language Server'
		kind:     .language_server
		commands: ['docker-langserver']
		method:   Npm{ packages: ['dockerfile-language-server-nodejs'] }

		homepage: 'https://github.com/rcjsuen/dockerfile-language-server'
		needs:    []
	},
	ToolSpec{
		name:     'astro-ls'
		display:  'Astro Language Server'
		kind:     .language_server
		commands: ['astro-ls']
		method:   Npm{ packages: ['@astrojs/language-server', typescript] }

		homepage: 'https://github.com/withastro/astro/tree/main/packages/language-tools'
		needs:    node_runtime
	},
	ToolSpec{
		name:     'mdx-language-server'
		display:  'MDX Language Server'
		kind:     .language_server
		commands: ['mdx-language-server']
		method:   Npm{ packages: ['@mdx-js/language-server', typescript] }

		homepage: 'https://github.com/mdx-js/mdx-analyzer'
		needs:    node_runtime
	},
	ToolSpec{
		name:     'svelte-language-server'
		display:  'Svelte Language Server'
		kind:     .language_server
		commands: ['svelteserver']
		method:   Npm{ packages: ['svelte-language-server', typescript] }

		homepage: 'https://github.com/sveltejs/language-tools'
		needs:    []
	},
	ToolSpec{
		name:     'vue-language-server'
		display:  'Vue Language Server'
		kind:     .language_server
		commands: ['vue-language-server']
		method:   Npm{ packages: ['@vue/language-server', typescript] }

		homepage: 'https://github.com/vuejs/language-tools'
		needs:    []
	},
	ToolSpec{
		name:     'angular-language-server'
		display:  'Angular Language Server'
		kind:     .language_server
		commands: ['ngserver']
		// Brings the TypeScript and `@angular/language-service` it loads.
		method:   Npm{ packages: ['@angular/language-server'] }

		homepage: 'https://angular.dev/tools/language-service'
		needs:    []
	},
	ToolSpec{
		name:     'tailwindcss-language-server'
		display:  'Tailwind CSS Language Server'
		kind:     .language_server
		commands: ['tailwindcss-language-server']
		// Brings Tailwind CSS 3 and 4 for projects whose own `tailwindcss` isn't installed yet.
		method:   Npm{ packages: ['@tailwindcss/language-server'] }

		homepage: 'https://github.com/tailwindlabs/tailwindcss-intellisense'
		needs:    node_runtime
	},
	ToolSpec{
		name:     'graphql-lsp'
		display:  'GraphQL Language Server'
		kind:     .language_server
		commands: ['graphql-lsp']
		method:   Npm{ packages: ['graphql-language-service-cli'] }

		homepage: 'https://github.com/graphql/graphiql'
		needs:    []
	},
	ToolSpec{
		name:     'prisma-language-server'
		display:  'Prisma Language Server'
		kind:     .language_server
		commands: ['prisma-language-server']
		method:   Npm{ packages: ['@prisma/language-server'] }

		homepage: 'https://github.com/prisma/language-tools'
		needs:    []
	},
	ToolSpec{
		name:     'intelephense'
		display:  'Intelephense (PHP)'
		kind:     .language_server
		commands: ['intelephense']
		method:   Npm{ packages: ['intelephense'] }

		homepage: 'https://intelephense.com'
		needs:    []
	},
	ToolSpec{
		name:     'phpactor'
		display:  'Phpactor (PHP)'
		kind:     .language_server
		commands: ['phpactor']
		// One PHP archive for every platform, run through the project's PHP.
		method:   Release{
			source: GitHub{ repo: 'phpactor/phpactor' }
			assets: [
				any_arch(.mac, 'phpactor.phar'),
				any_arch(.linux, 'phpactor.phar'),
				any_arch(.windows, 'phpactor.phar'),
			]
			locate: ['phpactor.phar']
		}
		version:  ver('phpactor')
		homepage: 'https://phpactor.readthedocs.io'
		needs:    [RuntimeRequirement{ command: 'php', reason: 'Phpactor runs on PHP' }]
	},
	ToolSpec{
		name:     'laravel-lsp'
		display:  'Laravel LSP'
		kind:     .language_server
		commands: ['laravel-lsp']
		// Plain binaries per platform (`server-v*-<arch>-<os>[.exe]`).
		method:   Release{
			source: GitHub{ repo: 'laravel/lsp' }
			assets: [
				rule(.mac, .arm64, 'server-v*-arm64-darwin'),
				rule(.mac, .x64, 'server-v*-x64-darwin'),
				rule(.linux, .arm64, 'server-v*-arm64-linux'),
				rule(.linux, .x64, 'server-v*-x64-linux'),
				rule(.windows, .x64, 'server-v*-x64-win32.exe'),
			]
			locate: [
				'laravel-lsp',
				'server-v*-arm64-darwin',
				'server-v*-x64-darwin',
				'server-v*-arm64-linux',
				'server-v*-x64-linux',
				'server-v*-x64-win32',
			]
		}
		version:  ver('laravel-lsp')
		homepage: 'https://github.com/laravel/lsp'
		needs:    []
	},
	ToolSpec{
		name:     'phoxite'
		display:  'Phoxite'
		kind:     .language_server
		commands: ['phoxite-lsp']
		// Plain binaries per platform (`phoxite-lsp-<target triple>[.exe]`), each with a
		// `.sha256` beside it.
		method:   Release{
			source: GitHub{ repo: 'samehelhawary/phoxite' }
			assets: [
				rule(.mac, .arm64, 'phoxite-lsp-aarch64-apple-darwin'),
				rule(.mac, .x64, 'phoxite-lsp-x86_64-apple-darwin'),
				rule(.linux, .arm64, 'phoxite-lsp-aarch64-unknown-linux-gnu'),
				rule(.linux, .x64, 'phoxite-lsp-x86_64-unknown-linux-gnu'),
				rule(.windows, .arm64, 'phoxite-lsp-aarch64-pc-windows-msvc.exe'),
				rule(.windows, .x64, 'phoxite-lsp-x86_64-pc-windows-msvc.exe'),
			]
			locate: [
				'phoxite-lsp',
				'phoxite-lsp-aarch64-apple-darwin',
				'phoxite-lsp-x86_64-apple-darwin',
				'phoxite-lsp-aarch64-unknown-linux-gnu',
				'phoxite-lsp-x86_64-unknown-linux-gnu',
				'phoxite-lsp-aarch64-pc-windows-msvc',
				'phoxite-lsp-x86_64-pc-windows-msvc',
			]
		}
		version:  ver('phoxite-lsp')
		homepage: 'https://github.com/samehelhawary/phoxite'
		needs:    []
	},
	ToolSpec{
		name:     'helm-ls'
		display:  'helm-ls'
		kind:     .language_server
		commands: ['helm_ls']
		method:   Release{
			source: GitHubTag{ repo: 'mrjosh/helm-ls', tag: 'v0.5.4' }
			assets: [
				rule(.mac, .arm64, 'helm_ls_darwin_arm64'),
				rule(.mac, .x64, 'helm_ls_darwin_amd64'),
				rule(.linux, .arm64, 'helm_ls_linux_arm64'),
				rule(.linux, .x64, 'helm_ls_linux_amd64'),
				rule(.windows, .x64, 'helm_ls_windows_amd64.exe'),
			]
			locate: ['helm_ls']
		}
		version:  VersionQuery{ command: 'helm_ls', args: ['version'] }
		homepage: 'https://github.com/mrjosh/helm-ls'
		needs:    []
	},
	ToolSpec{
		name:     'gopls'
		display:  'gopls'
		kind:     .language_server
		commands: ['gopls']
		method:   Go{ module_path: 'golang.org/x/tools/gopls@latest' }
		version:  VersionQuery{ command: 'gopls', args: ['version'] }
		homepage: 'https://pkg.go.dev/golang.org/x/tools/gopls'
		needs:    []
	},
	ToolSpec{
		name:     'sqls'
		display:  'sqls'
		kind:     .language_server
		commands: ['sqls']
		method:   Go{ module_path: 'github.com/sqls-server/sqls@latest' }
		version:  VersionQuery{ command: 'sqls', args: ['--version'] }
		homepage: 'https://github.com/sqls-server/sqls'
		needs:    []
	},
	ToolSpec{
		name:     'delve'
		display:  'Delve (Go debugger)'
		kind:     .debugger
		commands: ['dlv']
		method:   Go{ module_path: 'github.com/go-delve/delve/cmd/dlv@latest' }
		version:  VersionQuery{ command: 'dlv', args: ['version'] }
		homepage: 'https://github.com/go-delve/delve'
		needs:    []
	},
	ToolSpec{
		name:     'debugpy'
		display:  'debugpy (Python debugger)'
		kind:     .debugger
		commands: ['python3']
		method:   PipTarget{ package: 'debugpy', module_name: 'debugpy' }

		homepage: 'https://github.com/microsoft/debugpy'
		needs:    []
	},
	ToolSpec{
		name:     'clangd'
		display:  'clangd'
		kind:     .language_server
		commands: ['clangd']
		method:   Release{
			source: GitHub{ repo: 'clangd/clangd' }
			assets: [
				any_arch(.mac, 'clangd-mac-*.zip'),
				rule(.linux, .x64, 'clangd-linux-*.zip'),
				rule(.windows, .x64, 'clangd-windows-*.zip'),
			]
			locate: ['clangd']
		}
		version:  ver('clangd')
		homepage: 'https://clangd.llvm.org'
		needs:    []
	},
	ToolSpec{
		name:     'lua-language-server'
		display:  'Lua Language Server'
		kind:     .language_server
		commands: ['lua-language-server']
		method:   Release{
			source: GitHub{ repo: 'LuaLS/lua-language-server' }
			assets: [
				rule(.mac, .arm64, 'lua-language-server-*-darwin-arm64.tar.gz'),
				rule(.mac, .x64, 'lua-language-server-*-darwin-x64.tar.gz'),
				rule(.linux, .x64, 'lua-language-server-*-linux-x64.tar.gz'),
				rule(.linux, .arm64, 'lua-language-server-*-linux-arm64.tar.gz'),
				rule(.windows, .x64, 'lua-language-server-*-win32-x64.zip'),
			]
			locate: ['lua-language-server']
		}
		version:  ver('lua-language-server')
		homepage: 'https://luals.github.io'
		needs:    []
	},
	ToolSpec{
		name:     'marksman'
		display:  'Marksman (Markdown)'
		kind:     .language_server
		commands: ['marksman']
		method:   Release{
			source: GitHub{ repo: 'artempyanykh/marksman' }
			assets: [
				any_arch(.mac, 'marksman-macos'),
				rule(.linux, .x64, 'marksman-linux-x64'),
				rule(.linux, .arm64, 'marksman-linux-arm64'),
				rule(.windows, .x64, 'marksman.exe'),
			]
			locate: ['marksman']
		}
		version:  ver('marksman')
		homepage: 'https://github.com/artempyanykh/marksman'
		needs:    []
	},
	ToolSpec{
		name:     'taplo'
		display:  'Taplo (TOML)'
		kind:     .language_server
		commands: ['taplo']
		method:   Release{
			source: GitHub{ repo: 'tamasfe/taplo' }
			assets: [
				rule(.mac, .arm64, 'taplo-darwin-aarch64.gz'),
				rule(.mac, .x64, 'taplo-darwin-x86_64.gz'),
				rule(.linux, .x64, 'taplo-linux-x86_64.gz'),
				rule(.linux, .arm64, 'taplo-linux-aarch64.gz'),
				rule(.windows, .x64, 'taplo-windows-x86_64.zip'),
				rule(.windows, .arm64, 'taplo-windows-aarch64.zip'),
			]
			locate: ['taplo']
		}
		version:  ver('taplo')
		homepage: 'https://taplo.tamasfe.dev'
		needs:    []
	},
	ToolSpec{
		name:     'zls'
		display:  'ZLS (Zig)'
		kind:     .language_server
		commands: ['zls']
		method:   Release{
			source: GitHub{ repo: 'zigtools/zls' }
			assets: [
				rule(.mac, .arm64, 'zls-aarch64-macos.tar.xz'),
				rule(.mac, .x64, 'zls-x86_64-macos.tar.xz'),
				rule(.linux, .x64, 'zls-x86_64-linux.tar.xz'),
				rule(.linux, .arm64, 'zls-aarch64-linux.tar.xz'),
				rule(.windows, .x64, 'zls-x86_64-windows.zip'),
				rule(.windows, .arm64, 'zls-aarch64-windows.zip'),
			]
			locate: ['zls']
		}
		version:  ver('zls')
		homepage: 'https://github.com/zigtools/zls'
		needs:    []
	},
	ToolSpec{
		name:     'terraform-ls'
		display:  'Terraform Language Server'
		kind:     .language_server
		commands: ['terraform-ls']
		method:   Release{
			source: HashiCorp{ product: 'terraform-ls' }
			assets: [
				rule(.mac, .arm64, 'terraform-ls_*_darwin_arm64.zip'),
				rule(.mac, .x64, 'terraform-ls_*_darwin_amd64.zip'),
				rule(.linux, .x64, 'terraform-ls_*_linux_amd64.zip'),
				rule(.linux, .arm64, 'terraform-ls_*_linux_arm64.zip'),
				rule(.windows, .x64, 'terraform-ls_*_windows_amd64.zip'),
				rule(.windows, .arm64, 'terraform-ls_*_windows_arm64.zip'),
			]
			locate: ['terraform-ls']
		}
		version:  VersionQuery{ command: 'terraform-ls', args: ['version'] }
		homepage: 'https://github.com/hashicorp/terraform-ls'
		needs:    []
	},
	ToolSpec{
		name:     'codelldb'
		display:  'CodeLLDB'
		kind:     .debugger
		commands: ['codelldb']
		method:   Release{
			source: GitHub{ repo: 'vadimcn/codelldb' }
			assets: [
				rule(.mac, .arm64, 'codelldb-darwin-arm64.vsix'),
				rule(.mac, .arm64, 'codelldb-aarch64-darwin.vsix'),
				rule(.mac, .x64, 'codelldb-darwin-x64.vsix'),
				rule(.mac, .x64, 'codelldb-x86_64-darwin.vsix'),
				rule(.linux, .x64, 'codelldb-linux-x64.vsix'),
				rule(.linux, .x64, 'codelldb-x86_64-linux.vsix'),
				rule(.linux, .arm64, 'codelldb-linux-arm64.vsix'),
				rule(.linux, .arm64, 'codelldb-aarch64-linux.vsix'),
				rule(.windows, .x64, 'codelldb-win32-x64.vsix'),
				rule(.windows, .x64, 'codelldb-x86_64-windows.vsix'),
			]
			locate: ['codelldb']
		}

		homepage: 'https://github.com/vadimcn/codelldb'
		needs:    []
	},
	ToolSpec{
		name:     'js-debug'
		display:  'JavaScript Debugger (vscode-js-debug)'
		kind:     .debugger
		commands: ['js-debug-adapter']
		// The standalone DAP server; a Node script, launched through `node` by the bin wrapper.
		method:   Release{
			source: GitHub{ repo: 'microsoft/vscode-js-debug' }
			assets: [
				any_arch(.mac, 'js-debug-dap-*.tar.gz'),
				any_arch(.linux, 'js-debug-dap-*.tar.gz'),
				any_arch(.windows, 'js-debug-dap-*.tar.gz'),
			]
			locate: ['dapDebugServer.js']
		}

		homepage: 'https://github.com/microsoft/vscode-js-debug'
		needs:    []
	},
	ToolSpec{
		name:     'jdtls'
		display:  'Eclipse JDT Language Server'
		kind:     .language_server
		commands: ['jdtls']
		method:   Release{
			source: EclipseJdtls{}
			assets: [
				any_arch(.mac, 'jdt-language-server-*.tar.gz'),
				any_arch(.linux, 'jdt-language-server-*.tar.gz'),
				any_arch(.windows, 'jdt-language-server-*.tar.gz'),
			]
			locate: ['jdtls', 'jdtls.bat']
		}

		homepage: 'https://github.com/eclipse-jdtls/eclipse.jdt.ls'
		needs:    []
	},
	ToolSpec{
		name:     'java-analyzer'
		display:  'java-analyzer'
		kind:     .language_server
		commands: ['java-analyzer']
		method:   Release{
			source: GitHub{ repo: 'l0ng-ai/java-analyzer' }
			assets: [
				rule(.mac, .arm64, 'java-analyzer-macos-aarch64.gz'),
				rule(.mac, .x64, 'java-analyzer-macos-x86_64.gz'),
				rule(.linux, .arm64, 'java-analyzer-linux-aarch64.gz'),
				rule(.linux, .x64, 'java-analyzer-linux-x86_64.gz'),
				rule(.windows, .arm64, 'java-analyzer-windows-aarch64.zip'),
				rule(.windows, .x64, 'java-analyzer-windows-x86_64.zip'),
			]
			locate: ['java-analyzer']
		}
		version:  ver('java-analyzer')
		homepage: 'https://github.com/l0ng-ai/java-analyzer'
		needs:    []
	},
	ToolSpec{
		name:     'kmp-lsp'
		display:  'kmp-lsp'
		kind:     .language_server
		commands: ['kmp-lsp']
		method:   Release{
			source: GitHub{ repo: 'Hessesian/kmp-lsp' }
			// These distributions include the native JAR indexer next to the server.
			// The single-binary .gz and Windows .zip assets do not.
			assets: [
				rule(.mac, .arm64, 'kmp-lsp-darwin-aarch64.tar.gz'),
				rule(.mac, .x64, 'kmp-lsp-darwin-x86_64.tar.gz'),
				rule(.linux, .arm64, 'kmp-lsp-linux-aarch64.tar.gz'),
				rule(.linux, .x64, 'kmp-lsp-linux-x86_64.tar.gz'),
				rule(.windows, .arm64, 'kmp-lsp-win32-arm64-*.vsix'),
				rule(.windows, .x64, 'kmp-lsp-win32-x64-*.vsix'),
			]
			locate: ['kmp-lsp']
		}
		version:  ver('kmp-lsp')
		homepage: 'https://github.com/Hessesian/kmp-lsp'
		needs:    []
	},
	ToolSpec{
		name:     'java-debug'
		display:  'Java Debugger (Microsoft java-debug)'
		kind:     .debugger
		commands: ['com.microsoft.java.debug.plugin.jar']
		// The jdtls bundle from vscode-java-debug (java-debug itself is EPL-1.0).
		method:   Release{
			source: OpenVsx{ namespace: 'vscjava', extension: 'vscode-java-debug' }
			assets: [
				any_arch(.mac, 'vscjava.vscode-java-debug-*.vsix'),
				any_arch(.linux, 'vscjava.vscode-java-debug-*.vsix'),
				any_arch(.windows, 'vscjava.vscode-java-debug-*.vsix'),
			]
			locate: ['com.microsoft.java.debug.plugin-*.jar']
		}

		homepage: 'https://github.com/microsoft/java-debug'
		needs:    []
	},
	ToolSpec{
		name:     'lombok'
		display:  'Lombok (jdtls agent)'
		kind:     .plugin
		commands: ['lombok.jar']
		// Equinox removed getModuleClassLoader(boolean), breaking lombok.config lookup (lombok#4059);
		// ECJ 3.46.200 keeps the constructor call in a constructor's statements, which
		// @SneakyThrows / @NonNull must not wrap or precede (lombok#4089).
		// Builders on compact record constructors need the patch in java/lombok/patches.
		// Return to Maven Central once an official release includes all of these fixes.
		// Source commit, build instructions and checksum: java/lombok/README.md.
		method:   Bundled{
			filename: 'lombok-1.18.48-openidea.3.jar'
			version:  '1.18.48-openidea.3'
			bytes:    $embed_file('assets/lombok/lombok-1.18.48-openidea.3.jar').to_bytes()
		}

		homepage: 'https://projectlombok.org'
		needs:    []
	},
	ToolSpec{
		name:     'kotlin-lsp'
		display:  'Kotlin LSP (JetBrains)'
		kind:     .language_server
		commands: ['kotlin-lsp']
		method:   Release{
			source: GitHub{ repo: 'Kotlin/kotlin-lsp' }
			assets: [
				// Current releases (kotlin-server-*): the CLI distribution is a
				// .sit on macOS, .tar.gz on Linux and .win.zip on Windows. x64 ships as the
				// un-suffixed archive, aarch64 as `-aarch64`; the un-suffixed one
				// comes first in the release notes, which is what the x64 pattern
				// matches first. Without a matching rule the installer used to fall
				// through to a loose `kotlin-*.zip` pattern and POSIX picked the
				// Windows archive (#723).
				rule(.mac, .arm64, 'kotlin-server-*-aarch64.sit'),
				rule(.mac, .x64, 'kotlin-server-*.sit'),
				rule(.linux, .arm64, 'kotlin-server-*-aarch64.tar.gz'),
				rule(.linux, .x64, 'kotlin-server-*.tar.gz'),
				rule(.windows, .x64, 'kotlin-server-*.win.zip'),
				rule(.windows, .arm64, 'kotlin-server-*-aarch64.win.zip'),
				// Old releases named the archives kotlin-lsp-*.
				rule(.mac, .arm64, 'kotlin-lsp-*-mac-aarch64.zip'),
				rule(.mac, .x64, 'kotlin-lsp-*-mac-x64.zip'),
				rule(.linux, .x64, 'kotlin-lsp-*-linux-x64.zip'),
				rule(.linux, .arm64, 'kotlin-lsp-*-linux-aarch64.zip'),
				rule(.windows, .x64, 'kotlin-lsp-*-win-x64.zip'),
			]
			// `bin/intellij-server` is the launcher; current releases still ship the
			// `kotlin-lsp.sh` / `kotlin-lsp.cmd` wrappers around it, deprecated, and old ones only those.
			locate: ['intellij-server', 'kotlin-lsp', 'kotlin-lsp.sh', 'kotlin-lsp.cmd']
		}

		homepage: 'https://github.com/Kotlin/kotlin-lsp'
		needs:    []
	},
	// ElixirLS ships launcher scripts only: on first start they build the server
	// with the Elixir / OTP found for the project (Mix.install, needs network).
	ToolSpec{
		name:     'elixir-ls'
		display:  'ElixirLS'
		kind:     .language_server
		commands: ['elixir-ls']
		method:   Release{
			source: GitHub{ repo: 'elixir-lsp/elixir-ls' }
			assets: elixir_ls_assets
			locate: ['language_server.sh', 'language_server.bat']
		}

		homepage: 'https://github.com/elixir-lsp/elixir-ls'
		needs:    elixir_runtime
	},
	ToolSpec{
		name:     'elixir-ls-debugger'
		display:  'ElixirLS Debugger'
		kind:     .debugger
		commands: ['elixir-ls-debugger']
		method:   Release{
			source: GitHub{ repo: 'elixir-lsp/elixir-ls' }
			assets: elixir_ls_assets
			locate: ['debug_adapter.sh', 'debug_adapter.bat']
		}

		homepage: 'https://github.com/elixir-lsp/elixir-ls'
		needs:    elixir_runtime
	},
	ToolSpec{
		name:     'buf'
		display:  'Buf (Protocol Buffers)'
		kind:     .language_server
		commands: ['buf']
		method:   Release{
			source: GitHub{ repo: 'bufbuild/buf' }
			assets: [
				rule(.mac, .arm64, 'buf-Darwin-arm64.tar.gz'),
				rule(.mac, .x64, 'buf-Darwin-x86_64.tar.gz'),
				rule(.linux, .x64, 'buf-Linux-x86_64.tar.gz'),
				rule(.linux, .arm64, 'buf-Linux-aarch64.tar.gz'),
				rule(.windows, .x64, 'buf-Windows-x86_64.zip'),
				rule(.windows, .arm64, 'buf-Windows-arm64.zip'),
			]
			locate: ['buf']
		}
		version:  ver('buf')
		homepage: 'https://buf.build'
		needs:    []
	},
	ToolSpec{
		name:     'clojure-lsp'
		display:  'clojure-lsp'
		kind:     .language_server
		commands: ['clojure-lsp']
		method:   Release{
			source: GitHub{ repo: 'clojure-lsp/clojure-lsp' }
			assets: [
				rule(.mac, .arm64, 'clojure-lsp-native-macos-aarch64.zip'),
				rule(.mac, .x64, 'clojure-lsp-native-macos-amd64.zip'),
				rule(.linux, .x64, 'clojure-lsp-native-linux-amd64.zip'),
				rule(.linux, .arm64, 'clojure-lsp-native-linux-aarch64.zip'),
				rule(.windows, .x64, 'clojure-lsp-native-windows-amd64.zip'),
			]
			locate: ['clojure-lsp']
		}

		homepage: 'https://clojure-lsp.io'
		needs:    []
	},
	ToolSpec{
		name:     'texlab'
		display:  'TexLab (LaTeX)'
		kind:     .language_server
		commands: ['texlab']
		method:   Release{
			source: GitHub{ repo: 'latex-lsp/texlab' }
			assets: [
				rule(.mac, .arm64, 'texlab-aarch64-macos.tar.gz'),
				rule(.mac, .x64, 'texlab-x86_64-macos.tar.gz'),
				rule(.linux, .x64, 'texlab-x86_64-linux.tar.gz'),
				rule(.linux, .arm64, 'texlab-aarch64-linux.tar.gz'),
				rule(.windows, .x64, 'texlab-x86_64-windows.zip'),
				rule(.windows, .arm64, 'texlab-aarch64-windows.zip'),
			]
			locate: ['texlab']
		}
		version:  ver('texlab')
		homepage: 'https://github.com/latex-lsp/texlab'
		needs:    []
	},
	ToolSpec{
		name:     'tinymist'
		display:  'Tinymist (Typst)'
		kind:     .language_server
		commands: ['tinymist']
		method:   Release{
			source: GitHub{ repo: 'Myriad-Dreamin/tinymist' }
			assets: [
				rule(.mac, .arm64, 'tinymist-aarch64-apple-darwin.tar.gz'),
				rule(.mac, .x64, 'tinymist-x86_64-apple-darwin.tar.gz'),
				rule(.linux, .x64, 'tinymist-x86_64-unknown-linux-gnu.tar.gz'),
				rule(.linux, .arm64, 'tinymist-aarch64-unknown-linux-gnu.tar.gz'),
				rule(.windows, .x64, 'tinymist-x86_64-pc-windows-msvc.zip'),
				rule(.windows, .arm64, 'tinymist-aarch64-pc-windows-msvc.zip'),
			]
			locate: ['tinymist']
		}
		version:  ver('tinymist')
		homepage: 'https://myriad-dreamin.github.io/tinymist/'
		needs:    []
	},
	ToolSpec{
		name:     'slint-lsp'
		display:  'Slint LSP'
		kind:     .language_server
		commands: ['slint-lsp']
		method:   Release{
			source: GitHub{ repo: 'slint-ui/slint' }
			assets: [
				any_arch(.mac, 'slint-lsp-universal-apple-darwin.tar.gz'),
				rule(.linux, .x64, 'slint-lsp-x86_64-unknown-linux-gnu.tar.gz'),
				rule(.linux, .arm64, 'slint-lsp-aarch64-unknown-linux-gnu.tar.gz'),
				rule(.windows, .x64, 'slint-lsp-x86_64-pc-windows-msvc.zip'),
				rule(.windows, .arm64, 'slint-lsp-aarch64-pc-windows-msvc.zip'),
			]
			locate: ['slint-lsp']
		}
		version:  ver('slint-lsp')
		homepage: 'https://slint.dev'
		needs:    []
	},
	ToolSpec{
		name:     'neocmakelsp'
		display:  'neocmakelsp (CMake)'
		kind:     .language_server
		commands: ['neocmakelsp']
		method:   Release{
			source: GitHub{ repo: 'Decodetalkers/neocmakelsp' }
			assets: [
				any_arch(.mac, 'neocmakelsp-universal-apple-darwin.tar.gz'),
				rule(.linux, .x64, 'neocmakelsp-x86_64-unknown-linux-gnu.tar.gz'),
				rule(.linux, .arm64, 'neocmakelsp-aarch64-unknown-linux-gnu.tar.gz'),
				rule(.windows, .x64, 'neocmakelsp-x86_64-pc-windows-msvc.zip'),
				rule(.windows, .arm64, 'neocmakelsp-aarch64-pc-windows-msvc.zip'),
			]
			locate: ['neocmakelsp']
		}
		version:  ver('neocmakelsp')
		homepage: 'https://github.com/Decodetalkers/neocmakelsp'
		needs:    []
	},
	ToolSpec{
		name:     'lemminx'
		display:  'LemMinX (XML)'
		kind:     .language_server
		commands: ['lemminx']
		method:   Release{
			source: GitHub{ repo: 'redhat-developer/vscode-xml' }
			assets: [
				rule(.mac, .arm64, 'lemminx-osx-aarch_64.zip'),
				rule(.mac, .x64, 'lemminx-osx-x86_64.zip'),
				rule(.linux, .x64, 'lemminx-linux-x86_64.zip'),
				rule(.linux, .arm64, 'lemminx-linux-aarch_64.zip'),
				rule(.windows, .x64, 'lemminx-win32.zip'),
			]
			locate: ['lemminx-*']
		}

		homepage: 'https://github.com/eclipse/lemminx'
		needs:    []
	},
	ToolSpec{
		name:     'perlnavigator'
		display:  'Perl Navigator'
		kind:     .language_server
		commands: ['perlnavigator']
		method:   Release{
			source: GitHub{ repo: 'bscan/PerlNavigator' }
			assets: [
				any_arch(.mac, 'perlnavigator-macos-x86_64.zip'),
				rule(.linux, .x64, 'perlnavigator-linux-x86_64.zip'),
				rule(.windows, .x64, 'perlnavigator-win-x86_64.zip'),
			]
			locate: ['perlnavigator']
		}

		homepage: 'https://github.com/bscan/PerlNavigator'
		needs:    [RuntimeRequirement{ command: 'perl', reason: 'Perl is required (https://www.perl.org/get.html)' }]
	},
	ToolSpec{
		name:     'kotlin-language-server'
		display:  'Kotlin Language Server (fwcd)'
		kind:     .language_server
		commands: ['kotlin-language-server']
		method:   Release{
			source: GitHub{ repo: 'fwcd/kotlin-language-server' }
			assets: [any_arch(.mac, 'server.zip'), any_arch(.linux, 'server.zip'),
				any_arch(.windows, 'server.zip')]
			locate: ['kotlin-language-server']
		}

		homepage: 'https://github.com/fwcd/kotlin-language-server'
		needs:    java_runtime
	},
	ToolSpec{
		name:     'kotlin-debug-adapter'
		display:  'Kotlin Debug Adapter'
		kind:     .debugger
		commands: ['kotlin-debug-adapter']
		method:   Release{
			source: GitHub{ repo: 'fwcd/kotlin-debug-adapter' }
			assets: [any_arch(.mac, 'adapter.zip'), any_arch(.linux, 'adapter.zip'),
				any_arch(.windows, 'adapter.zip')]
			locate: ['kotlin-debug-adapter']
		}

		homepage: 'https://github.com/fwcd/kotlin-debug-adapter'
		needs:    java_runtime
	},
	ToolSpec{
		name:     'netcoredbg'
		display:  'netcoredbg (.NET debugger)'
		kind:     .debugger
		commands: ['netcoredbg']
		method:   Release{
			source: GitHub{ repo: 'Samsung/netcoredbg' }
			assets: [
				rule(.mac, .arm64, 'netcoredbg-osx-arm64.zip'),
				rule(.linux, .x64, 'netcoredbg-linux-amd64.tar.gz'),
				rule(.linux, .arm64, 'netcoredbg-linux-arm64.tar.gz'),
				rule(.windows, .x64, 'netcoredbg-win64.zip'),
			]
			locate: ['netcoredbg']
		}

		homepage: 'https://github.com/Samsung/netcoredbg'
		needs:    []
	},
	ToolSpec{
		name:     'bash-debug'
		display:  'Bash Debug'
		kind:     .debugger
		commands: ['bash-debug-adapter']
		method:   Release{
			source: OpenVsx{ namespace: 'rogalmic', extension: 'bash-debug' }
			assets: [
				any_arch(.mac, 'rogalmic.bash-debug-*.vsix'),
				any_arch(.linux, 'rogalmic.bash-debug-*.vsix'),
				any_arch(.windows, 'rogalmic.bash-debug-*.vsix'),
			]
			locate: ['bashDebug.js']
		}

		homepage: 'https://github.com/rogalmic/vscode-bash-debug'
		needs:    node_runtime
	},
	ToolSpec{
		name:     'php-debug'
		display:  'PHP Debug (Xdebug)'
		kind:     .debugger
		commands: ['php-debug-adapter']
		method:   Release{
			source: OpenVsx{ namespace: 'xdebug', extension: 'php-debug' }
			assets: [
				any_arch(.mac, 'xdebug.php-debug-*.vsix'),
				any_arch(.linux, 'xdebug.php-debug-*.vsix'),
				any_arch(.windows, 'xdebug.php-debug-*.vsix'),
			]
			locate: ['phpDebug.js']
		}

		homepage: 'https://github.com/xdebug/vscode-php-debug'
		needs:    node_runtime
	},
	ToolSpec{
		name:     'ruby-lsp'
		display:  'Ruby LSP (Shopify)'
		kind:     .language_server
		commands: ['ruby-lsp']
		method:   GemActive{ gem: 'ruby-lsp' }

		homepage: 'https://shopify.github.io/ruby-lsp'
		needs:    []
	},
	ToolSpec{
		name:     'solargraph'
		display:  'Solargraph (Ruby)'
		kind:     .language_server
		commands: ['solargraph']
		method:   Gem{ gem: 'solargraph' }
		version:  ver('solargraph')
		homepage: 'https://solargraph.org'
		needs:    []
	},
	ToolSpec{
		name:     'csharp-ls'
		display:  'csharp-ls'
		kind:     .language_server
		commands: ['csharp-ls']
		method:   DotnetTool{ package: 'csharp-ls' }

		homepage: 'https://github.com/razzmatazz/csharp-language-server'
		needs:    []
	},
	ToolSpec{
		name:     'fsautocomplete'
		display:  'FsAutoComplete (F#)'
		kind:     .language_server
		commands: ['fsautocomplete']
		method:   DotnetTool{ package: 'fsautocomplete' }

		homepage: 'https://github.com/ionide/FsAutoComplete'
		needs:    []
	},
]

pub fn find(name string) ?&ToolSpec {
	for i in 0 .. tools.len {
		if tools[i].name == name {
			return &tools[i]
		}
	}
	return none
}
