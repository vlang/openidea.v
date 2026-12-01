module languageregistry

import coresettings
import languagemarkers
import net
import os
import rand
import regex.pcre
import toml

fn reg() LanguageRegistry {
	return load(none) or { panic(err) }
}

fn detect(registry &LanguageRegistry, path string) string {
	return registry.detect(&path, none)
}

fn config(registry &LanguageRegistry, language string) LanguageConfig {
	return registry.get(&language) or { panic('missing language ${language}') }
}

fn server(registry &LanguageRegistry, language string, name string) LanguageServer {
	cfg := config(registry, language)
	for entry in cfg.language_servers {
		if entry.name == name {
			return entry.clone()
		}
	}
	panic('${language} has no ${name} server')
}

fn server_names(cfg &LanguageConfig) []string {
	return cfg.language_servers.map(it.name.clone())
}

fn fixture() string {
	root := os.join_path(os.temp_dir(), 'openidea-language-${rand.uuid_v4()}')
	os.mkdir_all(root) or { panic(err) }
	return os.real_path(root)
}

fn put(root &string, path string, source string) {
	full := os.join_path(*root, path)
	os.mkdir_all(os.dir(full)) or { panic(err) }
	os.write_file(full, source) or { panic(err) }
}

fn directory(root &string, path string) {
	os.mkdir_all(os.join_path(*root, path)) or { panic(err) }
}

fn route(root &string, path string, markers &[]string) string {
	full := os.join_path(*root, path)
	return languagemarkers.marked_root(root.clone(), &full, markers) or { '' }
}

fn test_builtins_parse_and_detect() {
	registry := reg()
	assert detect(&registry, 'src/main.rs') == 'rust'
	assert detect(&registry, 'a/b.TS') == 'typescript'
	for path in ['guide.adoc', 'guide.asciidoc', 'GUIDE.ADOC'] {
		assert detect(&registry, path) == 'asciidoc'
	}
	asciidoc := config(&registry, 'asciidoc')
	assert (asciidoc.ui_mode or { '' }) == 'AsciiDoc'
	assert (asciidoc.line_comment or { '' }) == '//'
	for path in ['guide.rst', 'README.RST'] {
		assert detect(&registry, path) == 'restructuredtext'
	}
	rst := config(&registry, 'restructuredtext')
	assert (rst.ui_mode or { '' }) == 'reStructuredText'
	assert (rst.line_comment or { '' }) == '..'
	p := 'script'
	assert registry.detect(&p, '#!/usr/bin/env python3') == 'python'
	assert detect(&registry, 'README') == 'plaintext'
	assert detect(&registry, 'unknown.zzz') == 'plaintext'
	bat := config(&registry, 'bat')
	assert (bat.line_comment or { '' }) == '@REM'
	rust := config(&registry, 'rust')
	assert rust.language_servers[0].name == 'rust-analyzer'
}

fn test_rainbow_bracket_nodes_reach_the_ui() {
	registry := reg()
	tsx := config(&registry, 'typescriptreact')
	assert tsx.rainbow_brackets.angle == ['TypeArgList', 'TypeParamList']
	assert 'JSXOpenTag' in tsx.rainbow_brackets.tags
	html := config(&registry, 'html')
	assert html.rainbow_brackets.tags == ['OpenTag', 'CloseTag', 'SelfClosingTag']
	python := config(&registry, 'python')
	assert python.rainbow_brackets.angle.len == 0 && python.rainbow_brackets.tags.len == 0
}

fn test_alternative_servers_are_fallbacks() {
	registry := reg()
	for language, alternatives in {
		'python':     ['basedpyright', 'pyright', 'ty', 'pyrefly']
		'typescript': ['vtsls', 'typescript-language-server']
		'java':       ['jdtls', 'java-analyzer', 'kmp-lsp']
		'kotlin':     ['kotlin-lsp', 'kotlin-language-server', 'kmp-lsp']
	} {
		cfg := config(&registry, language)
		mut names := []string{}
		for item in cfg.language_servers {
			if !item.require_root_marker && item.features.len == 0 {
				assert item.fallback == (names.len > 0)
				names << item.name.clone()
			}
		}
		assert names == alternatives
	}
}

fn test_angular_server_joins_typescript_and_html_in_angular_projects() {
	registry := reg()
	ts := config(&registry, 'typescript')
	html := config(&registry, 'html')
	assert server_names(&ts) == ['vtsls', 'typescript-language-server', 'angular-language-server',
		'oxlint', 'eslint', 'biome', 'tailwindcss-language-server']
	assert server_names(&html) == ['angular-language-server', 'vscode-html-language-server',
		'tailwindcss-language-server']
	for language in ['typescript', 'html'] {
		angular := server(&registry, language, 'angular-language-server')
		assert angular.require_root_marker && !angular.fallback
		assert angular.root_markers == ['angular.json', 'node_modules/@angular/core']
	}
}

fn test_oxlint_serves_js_files_only_below_its_config() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	directory(&root, 'apps/web/src')
	put(&root, 'apps/web/.oxlintrc.json', '{}')
	for language in ['javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'vue', 'svelte',
		'astro'] {
		lsp := server(&registry, language, 'oxlint')
		assert lsp.command == 'oxlint' && lsp.args == ['--lsp']
		assert lsp.require_root_marker && !lsp.fallback
		assert route(&root, 'apps/web/src/main.ts', &lsp.root_markers) == os.join_path(root, 'apps/web')
		assert route(&root, 'apps/api/main.ts', &lsp.root_markers) == ''
	}
}

fn test_biome_lints_files_below_its_config_or_installation() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	directory(&root, 'apps/web/src')
	directory(&root, 'apps/admin/node_modules/@biomejs/biome')
	directory(&root, 'apps/api')
	put(&root, 'apps/web/biome.jsonc', '{}')
	for language in ['javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'json',
		'jsonc', 'css', 'graphql'] {
		lsp := server(&registry, language, 'biome')
		assert lsp.command == 'biome' && lsp.args == ['lsp-proxy']
		assert lsp.require_root_marker && !lsp.fallback
		assert lsp.features == ['code-action', 'diagnostics']
		assert route(&root, 'apps/web/src/main.ts', &lsp.root_markers) == os.join_path(root, 'apps/web')
		assert route(&root, 'apps/admin/main.ts', &lsp.root_markers) == os.join_path(root, 'apps/admin')
		assert route(&root, 'apps/api/main.ts', &lsp.root_markers) == ''
	}
}

fn test_eslint_serves_js_files_only_below_its_config() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'apps/web/eslint.config.mjs', 'export default [];')
	put(&root, 'apps/admin/package.json', '{"eslintConfig":{"root":true}}')
	put(&root, 'apps/api/package.json', '{"name":"api"}')
	for language in ['javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'vue', 'svelte',
		'astro'] {
		lsp := server(&registry, language, 'eslint')
		assert lsp.command == 'vscode-eslint-language-server'
		assert lsp.require_root_marker && !lsp.fallback
		settings := lsp.settings or { panic('missing eslint settings') }
		assert settings.value('validate').string() == 'on'
		assert settings.value('experimental') is map[string]toml.Any
		assert route(&root, 'apps/web/src/main.ts', &lsp.root_markers) == os.join_path(root, 'apps/web')
		assert route(&root, 'apps/admin/src/main.ts', &lsp.root_markers) == os.join_path(root, 'apps/admin')
		assert route(&root, 'apps/api/main.ts', &lsp.root_markers) == ''
	}
}

fn test_tailwind_serves_web_files_only_in_tailwind_projects() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'v3/tailwind.config.js', 'module.exports = {};')
	put(&root, 'v4/package.json', '{"devDependencies":{"tailwindcss":"^4.1.0"}}')
	put(&root, 'plain/package.json', '{"devDependencies":{"vite":"^7.0.0"}}')
	for language in ['html', 'css', 'javascript', 'javascriptreact', 'typescript', 'typescriptreact',
		'vue', 'svelte', 'astro'] {
		cfg := config(&registry, language)
		tailwind := cfg.language_servers.last()
		assert tailwind.name == 'tailwindcss-language-server'
		assert tailwind.args == ['--stdio']
		assert tailwind.require_root_marker && !tailwind.fallback
		assert route(&root, 'v3/src/app.css', &tailwind.root_markers) == os.join_path(root, 'v3')
		assert route(&root, 'v4/src/app.css', &tailwind.root_markers) == os.join_path(root, 'v4')
		assert route(&root, 'plain/src/app.css', &tailwind.root_markers) == ''
	}
}

fn test_sourcekit_lsp_serves_xcode_projects() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	for path in ['App/App.xcodeproj', 'Suite/Suite.xcworkspace', 'Bsp/.bsp', 'Plain/Sources'] {
		directory(&root, path)
	}
	lsp := server(&registry, 'swift', 'sourcekit-lsp')
	assert route(&root, 'App/Sources/View.swift', &lsp.root_markers) == os.join_path(root, 'App')
	assert route(&root, 'Suite/Sources/View.swift', &lsp.root_markers) == os.join_path(root, 'Suite')
	assert route(&root, 'Bsp/View.swift', &lsp.root_markers) == os.join_path(root, 'Bsp')
	assert route(&root, 'Plain/Sources/View.swift', &lsp.root_markers) == ''
}

fn test_stylelint_serves_style_sheets_only_below_its_config() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'apps/web/stylelint.config.mjs', 'export default {};')
	put(&root, 'apps/admin/package.json', '{"stylelint":{"extends":[]}}')
	put(&root, 'apps/api/package.json', '{"name":"api"}')
	for language in ['css', 'scss', 'less'] {
		lsp := server(&registry, language, 'stylelint')
		assert lsp.command == 'stylelint-language-server'
		assert lsp.require_root_marker && !lsp.fallback
		assert lsp.features == ['code-action', 'diagnostics']
		settings := lsp.settings or { panic('missing stylelint settings') }
		assert settings.value('validate').array().map(it.string()) == ['css', 'scss', 'less']
		assert route(&root, 'apps/web/src/app.css', &lsp.root_markers) == os.join_path(root, 'apps/web')
		assert route(&root, 'apps/admin/src/app.css', &lsp.root_markers) == os.join_path(root, 'apps/admin')
		assert route(&root, 'apps/api/src/app.css', &lsp.root_markers) == ''
	}
}

fn test_laravel_lsp_serves_php_files_only_below_artisan() {
	registry := reg()
	cfg := config(&registry, 'php')
	assert server_names(&cfg) == ['intelephense', 'phpactor', 'phoxite', 'devsense-php-ls',
		'laravel-lsp']
	phoxite := server(&registry, 'php', 'phoxite')
	assert phoxite.fallback && phoxite.replaces == ['laravel-lsp']
	devsense := server(&registry, 'php', 'devsense-php-ls')
	assert devsense.fallback && devsense.replaces == ['laravel-lsp']
	assert devsense.command == 'devsense-php-ls'
	assert (devsense.install_hint or { '' }) == 'npm i -g devsense-php-ls'
	lsp := server(&registry, 'php', 'laravel-lsp')
	assert lsp.command == 'laravel-lsp'
	assert lsp.args.len == 0
	assert lsp.require_root_marker && !lsp.fallback
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'shop/artisan', '')
	assert route(&root, 'shop/app/Models/Order.php', &lsp.root_markers) == os.join_path(root, 'shop')
	assert route(&root, 'lib/src/Parser.php', &lsp.root_markers) == ''
}

fn test_pylsp_adds_only_rope_refactorings_to_python() {
	registry := reg()
	lsp := server(&registry, 'python', 'pylsp')
	assert !lsp.fallback && !lsp.require_root_marker
	assert lsp.features == ['code-action']
	assert lsp.code_action_kinds == ['refactor']
	options := lsp.initialization_options or { panic('missing pylsp options') }
	plugins := options.value('pylsp.plugins').as_map()
	assert 'jedi_completion' in plugins
	for _, plugin in plugins {
		setting := plugin.value('enabled')
		assert setting is bool && !setting
	}
}

fn test_ruff_serves_python_files_only_below_its_config() {
	registry := reg()
	cfg := config(&registry, 'python')
	assert server_names(&cfg) == ['basedpyright', 'pyright', 'ty', 'pyrefly', 'ruff', 'pylsp']
	lsp := server(&registry, 'python', 'ruff')
	assert lsp.command == 'ruff' && lsp.args == ['server']
	assert lsp.require_root_marker && !lsp.fallback
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'lint/ruff.toml', '')
	put(&root, 'dot/.ruff.toml', '')
	put(&root, 'pyproject/pyproject.toml', '[tool.ruff]\nline-length = 100')
	put(&root, 'plain/pyproject.toml', '[project]\nname = "plain"')
	for path in ['lint', 'dot', 'pyproject'] {
		assert route(&root, '${path}/pkg/main.py', &lsp.root_markers) == os.join_path(root, path)
	}
	assert route(&root, 'plain/main.py', &lsp.root_markers) == ''
}

fn mode(registry &LanguageRegistry, root &string, language string, file string) string {
	full := os.join_path(*root, file)
	return registry.framework_ui_mode(&language, &full, root.clone()) or { '' }
}

fn test_angular_projects_use_framework_modes() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	directory(&root, 'apps/web/node_modules/@angular/core')
	put(&root, 'apps/admin/angular.json', '{}')
	assert mode(&registry, &root, 'html', 'apps/web/src/app/app.html') == 'Angular Template'
	assert mode(&registry, &root, 'html', 'apps/admin/src/index.html') == 'Angular Template'
	assert mode(&registry, &root, 'html', 'docs/index.html') == ''
	for file in ['apps/web/src/app/app.ts', 'apps/admin/src/app.mts', 'apps/admin/src/app.cts'] {
		assert mode(&registry, &root, 'typescript', file) == 'Angular TypeScript'
	}
	assert mode(&registry, &root, 'typescript', 'docs/example.ts') == ''
	assert mode(&registry, &root, 'javascript', 'apps/web/src/app/app.js') == ''
	assert mode(&registry, &root, 'typescriptreact', 'apps/web/src/app/app.tsx') == ''
	assert registry.is_framework_marker(os.join_path(root, 'apps/admin/angular.json'))
	assert !registry.is_framework_marker(os.join_path(root, 'apps/admin/package.json'))
}

fn test_spring_template_folders_make_html_thymeleaf() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	directory(&root, 'web/src/main/resources/templates/fragments')
	directory(&root, 'docs')
	for file in ['web/src/main/resources/templates/index.html',
		'web/src/main/resources/templates/fragments/nav.html'] {
		assert mode(&registry, &root, 'html', file) == 'Thymeleaf'
	}
	assert mode(&registry, &root, 'html', 'docs/index.html') == ''
	assert registry.is_framework_marker(os.join_path(root, 'web/src/main/resources/templates'))
}

fn test_django_projects_make_html_in_templates_folders_templates() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	directory(&root, 'src/orders/templates/orders/email')
	directory(&root, 'site/templates')
	put(&root, 'src/manage.py', '')
	assert detect(&registry, os.join_path(root, 'src/orders/templates/orders/detail.html')) == 'django-html'
	assert detect(&registry, os.join_path(root, 'src/orders/templates/orders/email/body.TXT')) == 'django-html'
	assert detect(&registry, os.join_path(root, 'src/templates/base.html')) == 'django-html'
	assert detect(&registry, os.join_path(root, 'src/orders/templates/orders/data.json')) == 'json'
	assert detect(&registry, os.join_path(root, 'src/orders/static/orders/page.html')) == 'html'
	assert detect(&registry, os.join_path(root, 'site/templates/index.html')) == 'html'
	assert detect(&registry, 'page.djhtml') == 'django-html'
	assert registry.is_framework_marker(os.join_path(root, 'src/manage.py'))
}

fn test_jinja_templates_are_html_only_by_inner_extension() {
	registry := reg()
	for file in ['templates/base.jinja', 'roles/web/templates/nginx.conf.J2', 'templates/values.yaml.j2'] {
		assert detect(&registry, file) == 'jinja'
	}
	for file in ['templates/page.html.jinja2', 'templates/page.HTML.j2', 'templates/mail.htm.jinja'] {
		assert detect(&registry, file) == 'jinja-html'
	}
	assert config(&registry, 'jinja').language_servers.len == 0
	assert config(&registry, 'jinja-html').language_servers.len == 1
}

fn test_helm_charts_make_yaml_and_notes_in_templates_folders_helm_templates() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	directory(&root, 'charts/podinfo/templates/tests')
	directory(&root, 'k8s/templates')
	put(&root, 'charts/podinfo/Chart.yaml', 'apiVersion: v2\nname: podinfo\n')
	put(&root, 'manage.py', '')
	for file in ['deployment.yaml', 'tests/connection.yml', '_helpers.tpl', 'NOTES.txt',
		'dashboard.json', 'config.yaml.gotmpl', 'config.yaml.go.tmpl', 'tests/templates/check.YAML'] {
		assert detect(&registry, os.join_path(root, 'charts/podinfo/templates', file)) == 'helm-template'
	}
	for file, language in {
		'charts/podinfo/Chart.yaml':                     'yaml'
		'charts/podinfo/values.yaml':                    'yaml'
		'charts/podinfo/docs/templates/deployment.yaml': 'yaml'
		'charts/podinfo/docs/templates/_helpers.tpl':    'plaintext'
		'charts/podinfo/docs/templates/sample.tmpl':     'gotmpl'
		'charts/podinfo/docs/templates/notes.txt':       'django-html'
		'k8s/templates/deployment.yaml':                 'yaml'
		'site/index.tpl':                                'plaintext'
	} {
		assert detect(&registry, os.join_path(root, file)) == language
	}
	assert registry.is_framework_marker(os.join_path(root, 'charts/podinfo/Chart.yaml'))
	assert registry.is_framework_marker(os.join_path(root, 'charts/podinfo/Chart.yml'))
}

fn test_standalone_go_templates_are_detected_by_extension() {
	registry := reg()
	for file in ['common.gotmpl', 'email.tmpl', 'config.go.tmpl', 'config.GO.TMPL',
		'docker-stack.yaml.tmpl'] {
		assert detect(&registry, file) == 'gotmpl'
	}
	assert detect(&registry, 'docker-stack.yaml') == 'yaml'
	assert detect(&registry, 'main.go') == 'go'
}

fn test_the_django_fixture_has_templates_and_a_page() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'manage.py', '')
	put(&root, 'shop/templates/shop/product_list.html', '{% for product in products %}{{ product }}{% endfor %}')
	put(&root, 'shop/templates/shop/email/order.txt', 'Order {{ order.id }}')
	put(&root, 'pages/promo.html', '<p>Promo</p>')
	assert detect(&registry, os.join_path(root, 'shop/templates/shop/product_list.html')) == 'django-html'
	assert detect(&registry, os.join_path(root, 'shop/templates/shop/email/order.txt')) == 'django-html'
	assert detect(&registry, os.join_path(root, 'pages/promo.html')) == 'html'
	assert config(&registry, 'django-html').debugger == none
}

fn test_templates_spelt_differently_from_the_project_use_framework_modes() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	project := os.join_path(root, 'Develop/shop')
	directory(&project, 'node_modules/@angular/core')
	relative := 'apps/myapp/src/app/example.component.html'
	put(&project, relative, '<button>Confirm</button>')
	language := 'html'
	$if !windows {
		link := os.join_path(root, 'shop')
		os.symlink(project, link) or { panic(err) }
		page := os.join_path(link, relative)
		assert (registry.framework_ui_mode(&language, &page, project.clone()) or { '' }) == 'Angular Template'
	}
	lowercase := os.join_path(root, 'develop/shop', relative)
	if os.exists(lowercase) {
		assert (registry.framework_ui_mode(&language, &lowercase, project.clone()) or { '' }) == 'Angular Template'
	}
	other := os.join_path(root, 'other/index.html')
	assert registry.framework_ui_mode(&language, &other, project.clone()) == none
}

fn test_markers_outside_the_project_do_not_make_angular_templates() {
	registry := reg()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	directory(&root, 'node_modules/@angular/core')
	project := os.join_path(root, 'work/site')
	page := os.join_path(project, 'index.html')
	language := 'html'
	assert registry.framework_ui_mode(&language, &page, project.clone()) == none
	assert (registry.framework_ui_mode(&language, &page, none) or { '' }) == 'Angular Template'
}

fn test_every_builtin_file_is_registered_and_parses() {
	mut on_disk := []string{}
	for file in os.ls(os.join_path(@VMODROOT, 'languageregistry', 'languages')) or { panic(err) } {
		if file.ends_with('.toml') {
			on_disk << file[..file.len - 5]
		}
	}
	registered := builtin_definitions.map(it.name.clone())
	assert on_disk.sorted() == registered.sorted()
	for definition in builtin_definitions {
		cfg := parse(&definition.source) or { panic(err) }
		assert cfg.name != ''
		if pattern := cfg.first_line {
			pcre.compile(pattern.clone()) or { panic(err) }
		}
		for lsp in cfg.language_servers {
			assert lsp.command != '' && lsp.install_hint != none
			if address := lsp.connect {
				check_connect_address(address)
			}
		}
		if debugger := cfg.debugger {
			assert debugger.transport in ['stdio', 'tcp']
			assert debugger.install_hint != none
			if address := debugger.connect {
				assert debugger.transport == 'tcp'
				check_connect_address(address)
			}
		}
		check_scratch_template(&cfg)
		for ext in cfg.extensions {
			assert ext == ext.to_lower_ascii()
			assert !ext.starts_with('.')
		}
	}
}

fn check_scratch_template(cfg &LanguageConfig) {
	if scratch := cfg.scratch_template {
		assert scratch.count('\$END\$') == 1
		assert cfg.extensions.len != 0
	}
}

fn check_connect_address(address string) {
	host, _ := net.split_address(address) or { panic(err) }
	assert host != ''
	// The shipped TCP configs refer to numeric IPv4 addresses.
	for component in host.split('.') {
		assert component != '' && component.bytes().all(it.is_digit())
		assert component.int() <= 255
	}
	assert host.count('.') == 3
}

fn test_ids_are_unique() {
	registry := reg()
	assert registry.all().len == builtin_definitions.len
}

fn test_extensions_and_filenames_do_not_collide() {
	registry := reg()
	mut extensions := map[string]bool{}
	mut filenames := map[string]bool{}
	for cfg in registry.all() {
		for ext in cfg.extensions {
			assert ext !in extensions
			extensions[ext] = true
		}
		for name in cfg.filenames {
			assert name !in filenames
			filenames[name] = true
		}
	}
}

fn test_ui_modes_exist_in_codemirror_language_data() {
	registry := reg()
	for cfg in registry.all() {
		if mode := cfg.ui_mode {
			assert mode in ui_modes
		}
		for framework in cfg.framework_ui_modes {
			assert framework.ui_mode in ui_modes
		}
	}
}

fn test_tree_sitter_names_are_bundled() {
	registry := reg()
	for cfg in registry.all() {
		if name := cfg.tree_sitter {
			assert name in bundled_grammar_names
		}
	}
}

fn test_avalonia_xaml_is_xml_with_its_own_server() {
	registry := reg()
	cfg := config(&registry, 'axaml')
	assert (cfg.tree_sitter or { '' }) == 'xml'
	assert (cfg.ui_mode or { '' }) == 'XML'
	assert server_names(&cfg) == ['axsg-lsp', 'lemminx']
	assert !cfg.language_servers[0].fallback && cfg.language_servers[1].fallback
}

fn test_gdscript_definition() {
	registry := reg()
	cfg := config(&registry, 'gdscript')
	assert (cfg.line_comment or { '' }) == '#'
	indent := cfg.indent or { panic('missing indent') }
	assert !indent.insert_spaces
	assert (cfg.tree_sitter or { '' }) == 'gdscript'
	lsp := &cfg.language_servers[0]
	assert lsp.name == 'godot' && lsp.command == 'godot'
	assert (lsp.connect or { '' }) == '127.0.0.1:6005'
	assert lsp.root_markers == ['project.godot']
	assert '\${port}' in lsp.args && '\${root}' in lsp.args
	debugger := cfg.debugger or { panic('missing debugger') }
	assert debugger.adapter == 'godot' && debugger.transport == 'tcp'
	assert (debugger.connect or { '' }) == '127.0.0.1:6006'
	assert '--dap-port' in debugger.args
	resource := config(&registry, 'godot-resource')
	assert (resource.line_comment or { '' }) == ';'
}

fn test_go_enables_semantic_tokens_when_the_server_initializes() {
	registry := reg()
	cfg := config(&registry, 'go')
	options := cfg.language_servers[0].initialization_options or { panic('missing gopls options') }
	semantic := options.value('semanticTokens')
	assert semantic is bool && semantic
}

fn test_indented_sass_has_its_own_server() {
	registry := reg()
	sass := config(&registry, 'sass')
	assert server_names(&sass) == ['some-sass-language-server']
	settings := sass.language_servers[0].settings or { panic('missing Sass settings') }
	item := settings.value('somesass')
	assert item is map[string]toml.Any && item.len == 0
	for language in ['scss', 'css', 'less'] {
		cfg := config(&registry, language)
		names := server_names(&cfg)
		assert names[0] == 'vscode-css-language-server'
		assert 'some-sass-language-server' !in names
	}
}

fn test_astro_server_leaves_typescript_sdk_resolution_to_the_launcher() {
	registry := reg()
	astro := config(&registry, 'astro')
	if options := astro.language_servers[0].initialization_options {
		assert options.value('typescript.tsdk') is toml.Null
	}
}

fn test_wildcard_matching() {
	for pattern, file in {
		'Dockerfile.*':    'Dockerfile.dev'
		'tsconfig.*.json': 'tsconfig.base.json'
		'*.Dockerfile':    'web.Dockerfile'
		'a*b*c':           'aXbYc'
		'file?.txt':       'file1.txt'
		'*':               ''
		'a**':             'abc'
	} {
		assert wildcard_match(&pattern, &file)
	}
	for pattern, file in {
		'Dockerfile.*':    'Dockerfile'
		'tsconfig.*.json': 'tsconfig.json'
		'a*b*c':           'aXcYb'
		'file?.txt':       'file.txt'
	} {
		assert !wildcard_match(&pattern, &file)
	}
	pattern := 'file?.txt'
	file := 'file🦉.txt'
	assert wildcard_match(&pattern, &file)
}

fn assoc(patterns []string, removed []string, hashbangs []string) coresettings.FileTypeAssociation {
	return coresettings.FileTypeAssociation{ patterns: patterns, removed_patterns: removed, hashbangs: hashbangs }
}

fn test_user_file_types_add_remove_and_win() {
	registry := reg()
	files := FileTypes{
		associations: {
			'python':      assoc(['*.foo', 'Pipfile.lock', 'build_*.cfg', '*.LOG'], [], ['mypy'])
			'groovy':      assoc([], ['Jenkinsfile'], [])
			'shellscript': assoc(['Jenkinsfile'], [], [])
			'rust':        assoc([], ['*.rs'], [])
		}
	}
	assert registry.set_file_types(files.clone())
	assert !registry.set_file_types(files)
	for file, language in {
		'a/x.foo':       'python'
		'x.FOO':         'python'
		'Pipfile.lock':  'python'
		'build_dev.cfg': 'python'
		'setup.cfg':     'ini'
		'server.log':    'python'
		'Jenkinsfile':   'shellscript'
		'main.rs':       'plaintext'
	} {
		assert detect(&registry, file) == language
	}
	path := 'tool'
	assert registry.detect(&path, '#!/usr/bin/env mypy --strict') == 'python'
	assert registry.detect(&path, '#!/usr/bin/env mypyc') == 'plaintext'
	registry.set_file_types(FileTypes{})
	assert detect(&registry, 'main.rs') == 'rust'
	assert detect(&registry, 'x.foo') == 'plaintext'
}

fn test_override_file_type_per_file() {
	registry := reg().fork()
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	absolute := os.join_path(root, 'abs', 'run')
	project := os.join_path(root, 'proj')
	mut overrides := {
		'notes.txt': 'markdown'
		'master.rs': 'python'
		'bad.txt':   'no-such-language'
	}
	overrides[absolute.clone()] = 'python'
	files := coresettings.FileSettings{ file_type_overrides: overrides }
	registry.set_file_types(file_types_from_settings(&files, project.clone()))
	assert detect(&registry, os.join_path(project, 'notes.txt')) == 'markdown'
	assert detect(&registry, os.join_path(project, 'master.rs')) == 'python'
	assert detect(&registry, os.join_path(root, 'other/notes.txt')) == 'plaintext'
	assert detect(&registry, absolute) == 'python'
	assert detect(&registry, os.join_path(project, 'bad.txt')) == 'plaintext'
}

fn test_user_overrides_replace_builtins() {
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'rust.toml', 'id = "rust"\nname = "My Rust"\nextensions = ["rs", "rsx"]')
	put(&root, 'broken.toml', 'id = ')
	registry := load(root.clone()) or { panic(err) }
	assert config(&registry, 'rust').name == 'My Rust'
	assert detect(&registry, 'x.rsx') == 'rust'
	assert registry.all().filter(it.id == 'rust').len == 1
}

fn test_forks_refresh_plugin_languages_and_pins_without_changing_file_types() {
	registry := reg()
	plugins := new_plugin_languages()
	registry.attach_plugins(&plugins)
	forked := registry.fork()
	registry.set_file_types(FileTypes{
		associations: {
			'python': assoc(['*.proj'], [], [])
		}
	})
	snapshot := registry.snapshot()
	registry.set_file_types(FileTypes{})
	assert detect(&snapshot, 'entry.proj') == 'python'
	assert detect(&forked, 'entry.proj') == 'plaintext'
	mut registration := plugins.add('author.sol', LanguageConfig{
		id:               'solidity'
		name:             'Solidity'
		extensions:       ['sol', 'RS']
		filenames:        ['Dockerfile']
		language_servers: [LanguageServer{ name: 'solidity-lsp', command: 'solc-lsp' }]
		debugger:         Debugger{ adapter: 'solidity-dap', command: 'solc-dap' }
	})
	assert detect(&forked, 'Contract.sol') == 'solidity'
	assert detect(&forked, 'main.rs') == 'rust'
	assert detect(&forked, 'Dockerfile') == 'dockerfile'
	before := config(&forked, 'solidity')
	assert before.language_servers.len == 0 && before.debugger == none
	plugins.set_process_pins('author.sol', {
		'solc-lsp': ProgramPin{ path: '/approved/solc-lsp', hash: 'lsp-hash' }
		'solc-dap': ProgramPin{ path: '/approved/solc-dap', hash: 'dap-hash' }
	})
	after := config(&forked, 'solidity')
	pin := after.language_servers[0].pinned or { panic('missing approved language server') }
	assert pin.path == '/approved/solc-lsp' && pin.hash == 'lsp-hash'
	dbg := after.debugger or { panic('missing approved debugger') }
	dbg_pin := dbg.pinned or { panic('missing approved debugger pin') }
	assert dbg_pin.hash == 'dap-hash'
	plugins.set_process_pins('author.sol', map[string]ProgramPin{})
	assert config(&snapshot, 'solidity').language_servers.len == 0
	registration.drop()
	assert detect(&forked, 'Contract.sol') == 'plaintext'
}

fn test_jsonc_marker_inherits_local_bases_and_respects_explicit_false() {
	root := fixture()
	defer { os.rmdir_all(root) or {} }
	put(&root, 'configs/tsconfig.base.json', '{"cmkOptions": {"enabled": true,},}')
	put(&root, 'app/tsconfig.json', '{\n// local config\n"extends": ["external", "../configs/tsconfig.base",],}')
	markers := ['tsconfig.json#cmkOptions.enabled']
	assert route(&root, 'app/src/main.ts', &markers) == os.join_path(root, 'app')
	put(&root, 'app/tsconfig.json', '{"extends": "../configs/tsconfig.base", "cmkOptions": {"enabled": false}}')
	assert route(&root, 'app/src/main.ts', &markers) == ''
}

fn test_malformed_toml_types_do_not_override_builtin_definitions() {
	for doc in [
		'id = 42\nname = "Rust"',
		'id = "rust"\nname = "Rust"\nextensions = [true]',
		'id = "rust"\nname = "Rust"\nblock-comment = ["/*"]',
		'id = "rust"\nname = "Rust"\n[debugger]\nadapter = "a"',
		'id = "rust"\nname = "Rust"\n[[language-servers]]\nname = "a"\ncommand = "b"\nmax-java = -1',
	] {
		parse(&doc) or { continue }
		assert false, 'malformed definition accepted: ${doc}'
	}
}

// The mode inventory is from the pinned Rust test.
const ui_modes = [
	'AsciiDoc',
	'Batch',
	'C',
	'C++',
	'CQL',
	'CSS',
	'Go',
	'Go Template',
	'HTML',
	'Java',
	'JavaScript',
	'Jinja',
	'Jinja HTML',
	'JSON',
	'JSX',
	'LESS',
	'Liquid',
	'MariaDB SQL',
	'Markdown',
	'MS SQL',
	'MySQL',
	'PHP',
	'PLSQL',
	'PostgreSQL',
	'Python',
	'Rust',
	'Sass',
	'SCSS',
	'SQL',
	'SQLite',
	'TSX',
	'TypeScript',
	'WebAssembly',
	'XML',
	'YAML',
	'APL',
	'PGP',
	'ASN.1',
	'Asterisk',
	'Brainfuck',
	'Cobol',
	'C#',
	'Django Template',
	'Clojure',
	'ClojureScript',
	'Closure Stylesheets (GSS)',
	'CMake',
	'CoffeeScript',
	'Common Lisp',
	'Cypher',
	'Cython',
	'Crystal',
	'D',
	'Dart',
	'diff',
	'Dockerfile',
	'DTD',
	'Dylan',
	'EBNF',
	'ECL',
	'edn',
	'Eiffel',
	'Elm',
	'Erlang',
	'Esper',
	'Factor',
	'FCL',
	'Forth',
	'Fortran',
	'F#',
	'Gas',
	'Gherkin',
	'Groovy',
	'Haskell',
	'Haxe',
	'Helm Template',
	'HXML',
	'HTTP',
	'IDL',
	'JSON-LD',
	'Julia',
	'Kotlin',
	'LiveScript',
	'Log',
	'Lua',
	'mIRC',
	'Mathematica',
	'Modelica',
	'MUMPS',
	'Mbox',
	'Nginx',
	'NSIS',
	'NTriples',
	'Objective-C',
	'Objective-C++',
	'OCaml',
	'Octave',
	'Oz',
	'Pascal',
	'Perl',
	'Pig',
	'PowerShell',
	'Properties files',
	'ProtoBuf',
	'Pug',
	'Puppet',
	'Q',
	'R',
	'RPM Changes',
	'RPM Spec',
	'reStructuredText',
	'Ruby',
	'SAS',
	'Scala',
	'Scheme',
	'Shell',
	'Sieve',
	'Smalltalk',
	'Solr',
	'SML',
	'SPARQL',
	'Spreadsheet',
	'Squirrel',
	'Stylus',
	'Swift',
	'sTeX',
	'LaTeX',
	'SystemVerilog',
	'Tcl',
	'Textile',
	'TiddlyWiki',
	'Tiki wiki',
	'TOML',
	'Troff',
	'TTCN',
	'TTCN_CFG',
	'Turtle',
	'Typst',
	'Web IDL',
	'VB.NET',
	'VBScript',
	'Velocity',
	'Verilog',
	'VHDL',
	'XQuery',
	'Yacas',
	'Z80',
	'MscGen',
	'Xù',
	'MsGenny',
	'Vue',
	'Angular Template',
	'Angular TypeScript',
	'Thymeleaf',
	'ERB',
	'JSP',
	'FreeMarker',
	'Astro',
	'GoMod',
]

// The grammar names are the pinned syntax::grammars::SPECS inventory.
const bundled_grammar_names = [
	'rust',
	'typescript',
	'tsx',
	'javascript',
	'python',
	'go',
	'java',
	'kotlin',
	'scala',
	'c',
	'cpp',
	'csharp',
	'swift',
	'ruby',
	'php',
	'lua',
	'dart',
	'zig',
	'elixir',
	'haskell',
	'ocaml',
	'ocaml_interface',
	'bash',
	'html',
	'xml',
	'css',
	'json',
	'yaml',
	'toml',
	'markdown',
	'hcl',
	'nix',
	'proto',
	'graphql',
	'prisma',
	'make',
	'cmake',
	'gdscript',
]

struct DetectionCase {
	input    string
	language string
}

fn test_detects_the_catalogue() {
	registry := reg()
	for item in [
		DetectionCase{'lib.rs', 'rust'},
		DetectionCase{'index.d.ts', 'typescript'},
		DetectionCase{'App.tsx', 'typescriptreact'},
		DetectionCase{'a.mjs', 'javascript'},
		DetectionCase{'Button.jsx', 'javascriptreact'},
		DetectionCase{'stub.pyi', 'python'},
		DetectionCase{'main.go', 'go'},
		DetectionCase{'go.mod', 'go.mod'},
		DetectionCase{'Main.java', 'java'},
		DetectionCase{'Main.kt', 'kotlin'},
		DetectionCase{'build.gradle.kts', 'kotlin'},
		DetectionCase{'build.gradle', 'groovy'},
		DetectionCase{'Jenkinsfile', 'groovy'},
		DetectionCase{'App.scala', 'scala'},
		DetectionCase{'build.sbt', 'scala'},
		DetectionCase{'x.c', 'c'},
		DetectionCase{'x.h', 'c'},
		DetectionCase{'x.hpp', 'cpp'},
		DetectionCase{'x.cc', 'cpp'},
		DetectionCase{'blink.ino', 'arduino'},
		DetectionCase{'P.cs', 'csharp'},
		DetectionCase{'V.swift', 'swift'},
		DetectionCase{'AppDelegate.m', 'objective-c'},
		DetectionCase{'a.rb', 'ruby'},
		DetectionCase{'Gemfile', 'ruby'},
		DetectionCase{'show.html.erb', 'erb'},
		DetectionCase{'index.ftl', 'freemarker'},
		DetectionCase{'page.ftlh', 'freemarker'},
		DetectionCase{'index.php', 'php'},
		DetectionCase{'init.lua', 'lua'},
		DetectionCase{'main.dart', 'dart'},
		DetectionCase{'build.zig', 'zig'},
		DetectionCase{'mix.exs', 'elixir'},
		DetectionCase{'Main.hs', 'haskell'},
		DetectionCase{'a.ml', 'ocaml'},
		DetectionCase{'a.mli', 'ocaml.interface'},
		DetectionCase{'analysis.R', 'r'},
		DetectionCase{'a.jl', 'julia'},
		DetectionCase{'deploy.sh', 'shellscript'},
		DetectionCase{'.zshrc', 'shellscript'},
		DetectionCase{'Build.ps1', 'powershell'},
		DetectionCase{'build.bat', 'bat'},
		DetectionCase{'run.cmd', 'bat'},
		DetectionCase{'schema.sql', 'sql'},
		DetectionCase{'api.http', 'http'},
		DetectionCase{'api.rest', 'http'},
		DetectionCase{'index.html', 'html'},
		DetectionCase{'a.css', 'css'},
		DetectionCase{'a.scss', 'scss'},
		DetectionCase{'a.less', 'less'},
		DetectionCase{'App.vue', 'vue'},
		DetectionCase{'App.svelte', 'svelte'},
		DetectionCase{'index.jsp', 'jsp'},
		DetectionCase{'WEB-INF/tags/card.tag', 'jsp'},
		DetectionCase{'index.astro', 'astro'},
		DetectionCase{'package.json', 'json'},
		DetectionCase{'tsconfig.json', 'jsonc'},
		DetectionCase{'tsconfig.app.json', 'jsonc'},
		DetectionCase{'ci.yml', 'yaml'},
		DetectionCase{'Cargo.toml', 'toml'},
		DetectionCase{'Cargo.lock', 'toml'},
		DetectionCase{'pom.xml', 'xml'},
		DetectionCase{'Views/MainWindow.axaml', 'axaml'},
		DetectionCase{'MainWindow.xaml', 'xml'},
		DetectionCase{'README.md', 'markdown'},
		DetectionCase{'Intro.mdx', 'mdx'},
		DetectionCase{'Dockerfile', 'dockerfile'},
		DetectionCase{'Dockerfile.dev', 'dockerfile'},
		DetectionCase{'Makefile', 'makefile'},
		DetectionCase{'rules.mk', 'makefile'},
		DetectionCase{'CMakeLists.txt', 'cmake'},
		DetectionCase{'api.proto', 'proto'},
		DetectionCase{'schema.graphql', 'graphql'},
		DetectionCase{'checkout.feature', 'gherkin'},
		DetectionCase{'schema.prisma', 'prisma'},
		DetectionCase{'main.tf', 'terraform'},
		DetectionCase{'prod.tfvars', 'terraform-vars'},
		DetectionCase{'job.nomad', 'hcl'},
		DetectionCase{'flake.nix', 'nix'},
		DetectionCase{'setup.cfg', 'ini'},
		DetectionCase{'app.properties', 'properties'},
		DetectionCase{'.env', 'dotenv'},
		DetectionCase{'.env.local', 'dotenv'},
		DetectionCase{'.gitignore', 'ignore'},
		DetectionCase{'.worktreeinclude', 'ignore'},
		DetectionCase{'.gitattributes', 'gitattributes'},
		DetectionCase{'server.log', 'log'},
		DetectionCase{'player.gd', 'gdscript'},
		DetectionCase{'main.tscn', 'godot-resource'},
		DetectionCase{'theme.tres', 'godot-resource'},
		DetectionCase{'project.godot', 'godot-resource'},
		DetectionCase{'icon.svg.import', 'godot-resource'},
		DetectionCase{'export_presets.cfg', 'godot-resource'},
		DetectionCase{'water.gdshader', 'gdshader'},
		DetectionCase{'app-window.slint', 'slint'},
		DetectionCase{'notes.txt', 'plaintext'},
	] {
		assert detect(&registry, item.input) == item.language, item.input
	}
}

fn test_detects_shebangs() {
	registry := reg()
	for item in [
		DetectionCase{'#!/bin/bash', 'shellscript'},
		DetectionCase{'#!/usr/bin/env zsh', 'shellscript'},
		DetectionCase{'#!/bin/sh -e', 'shellscript'},
		DetectionCase{'#!/usr/bin/env node', 'javascript'},
		DetectionCase{'#!/usr/bin/env ruby', 'ruby'},
		DetectionCase{'#!/usr/bin/perl -w', 'perl'},
		DetectionCase{'<?php', 'php'},
		DetectionCase{'<?xml version="1.0"?>', 'xml'},
		DetectionCase{'<!DOCTYPE html>', 'html'},
	] {
		path := 'noext'
		assert registry.detect(&path, item.input) == item.language, item.input
	}
}

fn test_lookups_release_state_snapshots() {
	registry := reg()
	mut owner := registry.state()
	defer { owner.drop() }
	assert owner.strong_count() == 2
	path := 'main.rs'
	rust := 'rust'
	assert registry.detect(&path, none) == rust
	assert registry.get(&rust) != none
	assert registry.all().len == 92
	assert registry.framework_ui_mode(&rust, &path, none) == none
	assert !registry.is_framework_marker(&path)
	assert owner.strong_count() == 2
}
