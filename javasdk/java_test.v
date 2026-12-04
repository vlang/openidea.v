module javasdk

import os
import time
import sdkapply
import sdkdiscover
import compress.szip
import x.json2

fn fixture_installs() []string { return []string{} }

fn fixture_proxy() []string { return []string{} }

fn fixture_script(cfg &sdkapply.LanguageServerConfig) ?string {
	return canonical_path(&cfg.command) or { none }
}

fn fixture_context() Java {
	return new_java(Services{ version_installs: fixture_installs, script_for: fixture_script, proxy_jvm_args: fixture_proxy })
}

fn fixture_dir() string {
	path := os.join_path(os.temp_dir(), 'javasdk-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(path) or { panic(err) }
	return path
}

fn write_test_java(home &string) {
	java := java_executable(home)
	$if windows {
		source := os.join_path(home.clone(), 'java_fixture.v')
		os.write_file(source, "fn main() { println('openjdk version 25') }\n") or { panic(err) }
		mut process := os.new_process(@VEXE)
		defer { process.close() }
		process.set_args(['-o', java.clone(), source.clone()])
		process.run()
		process.wait()
		assert process.code == 0
	} $else {
		os.write_file(java, "#!/bin/sh\necho 'openjdk version 25'\n") or { panic(err) }
		os.chmod(java, 0o755) or { panic(err) }
	}
}

fn fixture_jdk(root &string, major u32, name &string) Jdk {
	home := os.join_path(root.clone(), name.trim_left('/'))
	os.mkdir_all(os.join_path(home, 'bin')) or { panic(err) }
	os.write_file(os.join_path(home, 'release'), 'JAVA_VERSION="${major}"\nMODULES="java.base jdk.compiler jdk.jdi jdk.unsupported"\n') or { panic(err) }
	write_test_java(&home)
	os.write_file(os.join_path(home, 'bin', exe('javac'.to_owned())), '') or { panic(err) }
	return Jdk{ major: major, home: canonical_path(&home) or { panic(err) } }
}

fn fixture_cfg() sdkapply.LanguageServerConfig {
	return sdkapply.LanguageServerConfig{ name: 'jdtls', command: 'jdtls' }
}

fn config_data(cfg &sdkapply.LanguageServerConfig) string {
	for i, arg in cfg.args {
		if arg == '-data' && i + 1 < cfg.args.len { return cfg.args[i + 1].clone() }
	}
	panic('workspace missing')
}

fn config_error(cfg &sdkapply.LanguageServerConfig) string {
	if value := cfg.launch_error { return value.clone() }
	return ''.to_owned()
}

fn config_runtimes(cfg &sdkapply.LanguageServerConfig) []json2.Any {
	values := sdkapply.j_path(&cfg.initialization_options, 'settings.java.configuration.runtimes') or { return []json2.Any{} }
	mut result := []json2.Any{}
	if values is []json2.Any {
		for item in values { result << sdkapply.j_clone(&item) }
	}
	return result
}

fn json_field(value &json2.Any, key string) string {
	item := sdkapply.j_get(value, key) or { return ''.to_owned() }
	if item is string { return item.clone() }
	return serde_json(&item)
}

fn configure_fixture(j &Java, jdks &[]Jdk, root &string, project ?Jdk, server ?Jdk, minimum u32) sdkapply.LanguageServerConfig {
	mut cfg := fixture_cfg()
	j.configure_jdtls(mut cfg, root, root, jdks, project, server, minimum, &[]string{}, none)
	return cfg
}

fn test_release_versions() {
	$if javasdk_trace ? {
		eprintln('running test_release_versions')
	}
	for entry in [['IMPLEMENTOR="x"\nJAVA_VERSION="21.0.3"\n', '21'],
		['JAVA_VERSION="1.8.0_372"', '8'], ['JAVA_VERSION="25"', '25']] {
		assert parse_release(&entry[0]) or { 0 } == entry[1].u32()
	}
	assert parse_release('OTHER=1'.to_owned()) == none
}

fn test_java_runtime_accepts_a_jre_without_a_compiler() {
	$if javasdk_trace ? {
		eprintln('running test_java_runtime_accepts_a_jre_without_a_compiler')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jre := fixture_jdk(&root, 17, 'jre'.to_owned())
	os.rm(os.join_path(jre.home, 'bin', exe('javac'.to_owned()))) or { panic(err) }
	jdks := [fixture_jdk(&root, 11, 'old'.to_owned()), jre.clone()]
	assert (j.java_runtime(&jdks, 17) or { panic('runtime missing') }) == jre
	assert j.java_runtime(&jdks, 21) == none
}

fn test_unmanaged_source_models_have_separate_jdtls_workspaces() {
	$if javasdk_trace ? {
		eprintln('running test_unmanaged_source_models_have_separate_jdtls_workspaces')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	mut paths := []string{}
	for settings in ['null', '{"java":{"project":{"sourcePaths":["src/main/java"]}}}',
		'{"java":{"project":{"sourcePaths":["src/main/java","src/test/java"]}}}',
		'{"java":{"project":{"sourcePaths":["src/main/java"]}}}', 'null'] {
		mut cfg := fixture_cfg()
		cfg.settings = json2.decode[json2.Any](settings) or { panic(err) }
		j.configure_jdtls(mut cfg, &root, &root, &[]Jdk{}, none, none, 25, &[]string{}, none)
		paths << config_data(&cfg)
	}
	assert paths[0] != paths[1] && paths[1] != paths[2]
	assert paths[1] == paths[3] && paths[0] == paths[4]
}

fn test_provisioning_runtime_preserves_implicit_project_jdk() {
	$if javasdk_trace ? {
		eprintln('running test_provisioning_runtime_preserves_implicit_project_jdk')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	project := fixture_jdk(&root, 21, 'tools/jdks/temurin-21'.to_owned())
	installed := [project.clone()]
	assert (pick_jdk(&installed, none) or { panic('missing') }) == project
	assert j.jdtls_runtime(runtime_candidates(&installed, &root), 25) == none
	runtime := fixture_jdk(&root, 25, 'language-server-runtimes/temurin-25'.to_owned())
	candidates := runtime_candidates(&installed, &root)
	assert (j.jdtls_runtime(&candidates, 25) or { panic('missing') }) == runtime
	assert (j.jdtls_runtime(&candidates, 21) or { panic('missing') }) == project
	assert (pick_jdk(&installed, none) or { panic('missing') }) == project
	cfg := configure_fixture(&j, &candidates, &root, none, none, 25)
	assert cfg.env['JAVA_HOME'] == runtime.home
	values := config_runtimes(&cfg)
	assert values.len == 1 && json_field(&values[0], 'path') == project.home
	assert json_field(&values[0], 'default') == 'true'
}

fn test_jdtls_rejects_jre_for_auto_explicit_and_managed_runtimes() {
	$if javasdk_trace ? {
		eprintln('running test_jdtls_rejects_jre_for_auto_explicit_and_managed_runtimes')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jre := fixture_jdk(&root, 25, 'jre'.to_owned())
	os.write_file(os.join_path(jre.home, 'release'), 'JAVA_VERSION="25"\nMODULES="java.base java.compiler"\n') or { panic(err) }
	jdk := fixture_jdk(&root, 25, 'jdk'.to_owned())
	installed := [jre.clone(), jdk.clone()]
	assert (j.jdtls_runtime(&installed, 25) or { panic('missing') }) == jdk
	assert j.jdtls_runtime(&[jre.clone()], 25) == none
	managed := os.join_path(language_server_runtimes_dir(&root), 'temurin-25')
	os.mkdir_all(os.dir(managed)) or { panic(err) }
	os.rename(jre.home, managed) or { panic(err) }
	assert j.jdtls_runtime(runtime_candidates(&[]Jdk{}, &root), 25) == none
	managed_jre := jdk_at(&managed) or { panic('missing') }
	for override in [false, true] {
		mut cfg := fixture_cfg()
		if override { cfg.env['JAVA_HOME'] = managed_jre.home.clone() }
		j.configure_jdtls(mut cfg, &root, &root, &installed[1..], none, managed_jre.clone(), 25, &[]string{}, none)
		message := config_error(&cfg)
		assert message.contains('full JDK with jdk.compiler, jdk.jdi and jdk.unsupported')
		assert message.contains('Download JDK 25') && message.contains(server_jdk_setting)
	}
	os.write_file(os.join_path(managed, 'release'), 'JAVA_VERSION="25"\nMODULES="java.base jdk.compiler jdk.jdi jdk.unsupported"\n') or { panic(err) }
	assert j.jdtls_runtime(runtime_candidates(&[]Jdk{}, &root), 25) != none
}

fn test_implicit_compiler_default_matches_project_pick_with_duplicate_versions() {
	$if javasdk_trace ? {
		eprintln('running test_implicit_compiler_default_matches_project_pick_with_duplicate_versions')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	installed := [fixture_jdk(&root, 21, 'jdk21a'.to_owned()),
		fixture_jdk(&root, 21, 'jdk21b'.to_owned())]
	server := fixture_jdk(&root, 25, 'server'.to_owned())
	cfg := configure_fixture(&j, &installed, &root, none, server.clone(), 25)
	values := config_runtimes(&cfg)
	chosen := pick_jdk(&installed, none) or { panic('missing') }
	assert values.len == 1 && json_field(&values[0], 'path') == chosen.home
	assert json_field(&values[0], 'default') == 'true'
	assert cfg.env['JAVA_HOME'] == server.home
}

fn test_issue_1668_unrunnable_jdk_does_not_hide_valid_runtimes() {
	$if javasdk_trace ? {
		eprintln('running test_issue_1668_unrunnable_jdk_does_not_hide_valid_runtimes')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	broken := fixture_jdk(&root, 8, 'jdk1.8.0_202.jdk/Contents/Home'.to_owned())
	os.write_file(os.join_path(broken.home, 'release'), 'JAVA_VERSION="1.8.0_202"\n') or { panic(err) }
	os.write_file(java_executable(&broken.home), '#!/bin/sh\nexit 126\n') or { panic(err) }
	working := fixture_jdk(&root, 8, 'working8'.to_owned())
	os.write_file(os.join_path(working.home, 'release'), 'JAVA_VERSION="1.8.0_372"\n') or { panic(err) }
	server := fixture_jdk(&root, 25, 'server'.to_owned())
	installed := [broken.clone(), working.clone(), server.clone()]
	for selected in [false, true] {
		for explicit in [false, true] {
			project := if selected { ?Jdk(broken.clone()) } else { ?Jdk(none) }
			chosen := if explicit { ?Jdk(server.clone()) } else { ?Jdk(none) }
			cfg := configure_fixture(&j, &installed, &root, project, chosen, 25)
			assert cfg.launch_error == none && cfg.env['JAVA_HOME'] == server.home
			values := config_runtimes(&cfg)
			assert json_field(&values[0], 'path') == working.home
			for value in values {
				assert json_field(&value, 'path') != broken.home
			}
		}
	}
}

fn test_unusable_server_jdks_are_skipped_or_reported_without_losing_the_selected_path() {
	$if javasdk_trace ? {
		eprintln('running test_unusable_server_jdks_are_skipped_or_reported_without_losing_the_selected_path')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	server := fixture_jdk(&root, 25, 'good25'.to_owned())
	for failure in ['exit126', 'not-executable', 'missing-javac', 'jre', 'timeout'] {
		bad := fixture_jdk(&root, 25, &failure)
		java := java_executable(&bad.home)
		match failure {
			'exit126' { os.write_file(java, '#!/bin/sh\nexit 126\n') or { panic(err) } }
			'not-executable' { os.chmod(java, 0o644) or { panic(err) } }
			'missing-javac' { os.rm(os.join_path(bad.home, 'bin/javac')) or { panic(err) } }
			'jre' {
				os.write_file(os.join_path(bad.home, 'release'), 'JAVA_VERSION="25"\nIMAGE_TYPE="JRE"\n') or { panic(err) }
			}
			'timeout' { os.write_file(java, '#!/bin/sh\nexec /bin/sleep 10\n') or { panic(err) } }
			else {}
		}
		installed := [bad.clone(), server.clone()]
		assert (j.jdtls_runtime(&installed, 25) or { panic(failure.clone()) }) == server
		values := j.runtimes(&installed)
		assert json_field(&values[0], 'path') == server.home
		for override in [false, true] {
			mut cfg := fixture_cfg()
			if override { cfg.env['JAVA_HOME'] = bad.home.clone() }
			j.configure_jdtls(mut cfg, &root, &root, &installed, none, bad.clone(), 25, &[]string{}, none)
			message := config_error(&cfg)
			assert message.contains(bad.home) && !message.contains(server.home)
		}
		write_test_java(&bad.home)
		if failure in ['exit126', 'not-executable', 'timeout'] {
			assert j.java_runs(&java)
		}
	}
	mut cfg := fixture_cfg()
	cfg.launch_error = 'invalid selected JDK /outside/scan'
	j.configure_jdtls(mut cfg, &root, &root, &[]Jdk{}, none, none, 25, &[]string{}, none)
	assert config_error(&cfg) == 'invalid selected JDK /outside/scan'
}

fn test_a_java_that_ran_is_not_probed_again_while_unchanged() {
	$if javasdk_trace ? {
		eprintln('running test_a_java_that_ran_is_not_probed_again_while_unchanged')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jdk := fixture_jdk(&root, 25, 'busy25'.to_owned())
	java := java_executable(&jdk.home)
	busy := os.join_path(root, 'busy')
	probes := os.join_path(root, 'probes')
	os.write_file(java, "#!/bin/sh\necho >> '${probes}'\n[ -f '${busy}' ] && exec /bin/sleep 10\nexit 0\n") or { panic(err) }
	assert j.java_runs(&java)
	os.write_file(busy, '') or { panic(err) }
	mut cache := <-j.cell.get().java_probes
	old := cache.values[java]
	cache.values[java.clone()] = JavaProbe{ ...old, at: time.sys_mono_now() - u64(2 * rescan_after) }
	j.cell.get().java_probes <- cache
	assert j.java_runs(&java) && j.java_execution_error(&java) == none
	assert (os.read_file(probes) or { panic(err) }) == '\n'
}

fn test_a_jdk_8_slow_on_its_first_run_stays_the_java_8_runtime() {
	$if javasdk_trace ? {
		eprintln('running test_a_jdk_8_slow_on_its_first_run_stays_the_java_8_runtime')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jdk8 := fixture_jdk(&root, 8, 'rosetta8'.to_owned())
	jdk25 := fixture_jdk(&root, 25, 'native25'.to_owned())
	os.write_file(java_executable(&jdk8.home), "#!/bin/sh\n/bin/sleep 6\necho 'openjdk version 1.8'\n") or { panic(err) }
	values := j.runtimes(&[jdk8.clone(), jdk25.clone()])
	assert json_field(&values[0], 'name') == 'JavaSE-1.8'
	assert json_field(&values[0], 'path') == jdk8.home
	assert json_field(&values[1], 'name') == 'JavaSE-25'
}

fn probe_worker(j Java, java string, result chan bool) { result <- j.java_runs(&java) }

fn test_slow_java_probe_does_not_hold_the_cache_lock() {
	$if javasdk_trace ? {
		eprintln('running test_slow_java_probe_does_not_hold_the_cache_lock')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jdk := fixture_jdk(&root, 25, 'slow25'.to_owned())
	java := java_executable(&jdk.home)
	ready := os.join_path(root, 'ready')
	os.write_file(java, "#!/bin/sh\ntouch '${ready}'\nexec /bin/sleep 2\n") or { panic(err) }
	result := chan bool{cap: 1}
	spawn probe_worker(j.clone(), java.clone(), result)
	started := time.sys_mono_now()
	for !os.exists(ready) && time.sys_mono_now() - started < u64(5 * time.second) {
		time.sleep(10 * time.millisecond)
	}
	assert os.exists(ready)
	mut obtained := false
	select {
		cache := <-j.cell.get().java_probes {
			j.cell.get().java_probes <- cache
			obtained = true
		}
		else {
		}
	}
	assert obtained
	assert <-result
	result.close()
}

fn excluded_workspace(j &Java, root &string, installed &[]Jdk, project &Jdk, server &Jdk, custom bool) string {
	mut cfg := fixture_cfg()
	if custom { cfg.args = ['-data', '/own/workspace'] }
	j.configure_jdtls(mut cfg, root, root, installed, project.clone(), server.clone(), 25, &[]string{}, none)
	return config_data(&cfg)
}

fn test_only_excluded_jdks_change_the_generated_workspace() {
	$if javasdk_trace ? {
		eprintln('running test_only_excluded_jdks_change_the_generated_workspace')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	project := fixture_jdk(&root, 8, 'project8'.to_owned())
	server := fixture_jdk(&root, 25, 'server25'.to_owned())
	other := fixture_jdk(&root, 26, 'server26'.to_owned())
	installed := [project.clone(), server.clone()]
	before := excluded_workspace(&j, &root, &installed, &project, &server, false)
	assert before == os.join_path(root, 'lsp', 'jdtls', path_key(&root))
	assert before == excluded_workspace(&j, &root, &[]Jdk{}, &project, &other, false)
	os.write_file(java_executable(&project.home), '#!/bin/sh\nexit 126\n') or { panic(err) }
	after := excluded_workspace(&j, &root, &installed, &project, &server, false)
	assert before != after
	assert after == excluded_workspace(&j, &root, &installed, &project, &server, false)
	assert after == excluded_workspace(&j, &root, &[other.clone()], &project, &other, false)
	assert after == excluded_workspace(&j, &root, &[server.clone(), project.clone(), project.clone()], &project, &server, false)
	assert excluded_workspace(&j, &root, &installed, &project, &server, true) == '/own/workspace'
	write_test_java(&project.home)
	assert before == excluded_workspace(&j, &root, &installed, &project, &server, false)
}

fn test_jdtls_workspace_and_runtimes() {
	$if javasdk_trace ? {
		eprintln('running test_jdtls_workspace_and_runtimes')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jdks := [fixture_jdk(&root, 25, 'jdk25'.to_owned()), fixture_jdk(&root, 21, 'jdk21a'.to_owned()),
		fixture_jdk(&root, 21, 'jdk21b'.to_owned()), fixture_jdk(&root, 8, 'jdk8'.to_owned())]
	bundles := ['/tools/java-debug/bin/com.microsoft.java.debug.plugin.jar']
	mut cfg := fixture_cfg()
	j.configure_jdtls(mut cfg, '/p/demo'.to_owned(), '/data'.to_owned(), &jdks, none, none, jdtls_minimum_java, &bundles, none)
	for i, arg in default_vm_args {
		assert cfg.args[i] == '--jvm-arg=${arg}'
	}
	assert cfg.args[default_vm_args.len] == '-data'
	assert config_data(&cfg).starts_with('/data/lsp/jdtls/')
	assert '--jvm-arg=-D${metadata_property}=false' in cfg.args
	assert '--jvm-arg=${zip64_leniency}' in cfg.args
	values := config_runtimes(&cfg)
	assert values.len == 3
	assert json_field(&values[0], 'name') == 'JavaSE-1.8' && json_field(&values[0], 'path') == jdks[3].home
	assert json_field(&values[1], 'name') == 'JavaSE-21' && json_field(&values[1], 'path') == jdks[1].home
	assert json_field(&values[2], 'name') == 'JavaSE-25' && json_field(&values[2], 'default') == 'true'
	assert cfg.env['JAVA_HOME'] == jdks[0].home && cfg.launch_error == none
	loaded := sdkapply.j_path(&cfg.initialization_options, 'bundles') or { panic('no bundles') }
	assert sdkapply.j_strings(&loaded) == bundles
	before_args := cfg.args.clone()
	before_options := serde_json(&cfg.initialization_options)
	j.configure_jdtls(mut cfg, '/p/demo'.to_owned(), '/data'.to_owned(), &jdks, none, none, jdtls_minimum_java, &bundles, none)
	assert cfg.args == before_args && serde_json(&cfg.initialization_options) == before_options
	project := jdks[2].clone()
	project_cfg := configure_fixture(&j, &jdks, &root, project.clone(), none, jdtls_minimum_java)
	project_values := config_runtimes(&project_cfg)
	assert json_field(&project_values[1], 'path') == project.home && json_field(&project_values[1], 'default') == 'true'
	assert project_cfg.env['JAVA_HOME'] == project.home
	mut other := sdkapply.LanguageServerConfig{ name: 'pyright', command: 'x' }
	j.configure_jdtls(mut other, &root, &root, &jdks, none, none, 21, &bundles, none)
	assert other.args.len == 0 && other.initialization_options is json2.Null
}

fn test_jdtls_proxy_properties_respect_exact_user_overrides() {
	$if javasdk_trace ? {
		eprintln('running test_jdtls_proxy_properties_respect_exact_user_overrides')
	}
	proxy := ['-Dhttp.proxyHost=ide.proxy', '-Dhttp.proxyPort=3128', '-Dhttps.proxyHost=ide.proxy',
		'-Dhttps.proxyPort=3128']
	for i, user_arg in ['--jvm-arg=-Dhttp.proxyHost=user.proxy', '--jvm-arg=-Dhttp.proxyHost',
		'--jvm-arg=-Dhttp.proxyHostSuffix=unrelated', '--jvm-arg=-Dother=-Dhttp.proxyHost',
		'/workspace/-Dhttp.proxyHost'] {
		mut forms := [[user_arg.clone()]]
		if user_arg.starts_with('--jvm-arg=') { forms << ['--jvm-arg', user_arg[10..].clone()] }
		for form in forms {
			mut args := form.clone()
			add_jdtls_proxy_args(mut args, &proxy)
			assert args[..form.len] == form
			assert ('--jvm-arg=-Dhttp.proxyHost=ide.proxy' in args) == (i >= 2)
			assert '--jvm-arg=-Dhttps.proxyHost=ide.proxy' in args
			before := args.clone()
			add_jdtls_proxy_args(mut args, &proxy)
			assert args == before
		}
	}
}

fn test_a_jar_jdk_25_rejects_loads_and_the_users_value_wins() {
	$if javasdk_trace ? {
		eprintln('running test_a_jar_jdk_25_rejects_loads_and_the_users_value_wins')
	}
	mut args := []string{}
	set_jvm_property(mut args, &zip64_leniency)
	assert args == ['--jvm-arg=-Djdk.util.zip.disableZip64ExtraFieldValidation=true']
	set_jvm_property(mut args, &zip64_leniency)
	assert args.len == 1
	for user in ['--jvm-arg=-Djdk.util.zip.disableZip64ExtraFieldValidation=false',
		'--jvm-arg=-Djdk.util.zip.disableZip64ExtraFieldValidation'] {
		mut own := [user.clone()]
		set_jvm_property(mut own, &zip64_leniency)
		assert own == [user.clone()]
	}
}

fn test_jdtls_lombok_agent() {
	$if javasdk_trace ? {
		eprintln('running test_jdtls_lombok_agent')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jar := '/m2/lombok-1.18.48.jar'
	mut cfg := fixture_cfg()
	j.configure_jdtls(mut cfg, &root, &root, &[]Jdk{}, none, none, 21, &[]string{}, jar.clone())
	agent := '--jvm-arg=-javaagent:${jar}'
	assert agent in cfg.args
	plain := configure_fixture(&j, &[]Jdk{}, &root, none, none, 21)
	assert config_data(&plain) != config_data(&cfg)
	mut paths := [config_data(&cfg), config_data(&plain)]
	for patched in ['/managed/lombok-1.18.48-openidea.3.jar', '/managed/lombok-1.18.48-openidea.2.jar'] {
		mut fixed := fixture_cfg()
		j.configure_jdtls(mut fixed, &root, &root, &[]Jdk{}, none, none, 21, &[]string{}, patched.clone())
		path := config_data(&fixed)
		assert path !in paths
		paths << path
	}
	before := cfg.args.clone()
	j.configure_jdtls(mut cfg, &root, &root, &[]Jdk{}, none, none, 21, &[]string{}, jar.clone())
	assert cfg.args == before
	mut own := fixture_cfg()
	own.args << '--jvm-arg=-javaagent:/own/lombok.jar'
	j.configure_jdtls(mut own, &root, &root, &[]Jdk{}, none, none, 21, &[]string{}, jar.clone())
	assert agent !in own.args
	mut own_plain := fixture_cfg()
	own_plain.args << '--jvm-arg=-javaagent:/own/lombok.jar'
	j.configure_jdtls(mut own_plain, &root, &root, &[]Jdk{}, none, none, 21, &[]string{}, none)
	assert own.args == own_plain.args
}

fn test_jdtls_needs_a_new_enough_jdk_to_run() {
	$if javasdk_trace ? {
		eprintln('running test_jdtls_needs_a_new_enough_jdk_to_run')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	old := [fixture_jdk(&root, 17, 'jdk17'.to_owned()), fixture_jdk(&root, 8, 'jdk8'.to_owned())]
	cfg := configure_fixture(&j, &old, &root, none, none, 21)
	message := config_error(&cfg)
	assert 'JAVA_HOME' !in cfg.env
	assert message.contains('JDK 21 or newer') && message.contains('found JDK 8, 17')
	assert message.contains(server_jdk_setting) && !message.contains('point JAVA_HOME at it')
	empty := configure_fixture(&j, &[]Jdk{}, &root, none, none, 21)
	assert config_error(&empty).contains('no JDK was found')
	mut own := fixture_cfg()
	own.env['JAVA_HOME'] = '/custom'
	j.configure_jdtls(mut own, &root, &root, &old, none, none, 21, &[]string{}, none)
	assert own.env['JAVA_HOME'] == '/custom' && own.launch_error == none
	mixed := [old[0].clone(), fixture_jdk(&root, 21, 'jdk21'.to_owned())]
	assert (j.jdtls_runtime(&mixed, 21) or { panic('missing') }).major == 21
	modern := configure_fixture(&j, &mixed, &root, none, none, 25)
	assert config_error(&modern).contains('JDK 25 or newer') && config_error(&modern).contains('found JDK 17, 21')
	assert config_error(&modern).contains('Download JDK 25')
}

fn test_issue_49_jdtls_needs_25_with_8_17_21_installed() {
	$if javasdk_trace ? {
		eprintln('running test_issue_49_jdtls_needs_25_with_8_17_21_installed')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	installed := [fixture_jdk(&root, 21, 'jdk21'.to_owned()),
		fixture_jdk(&root, 17, 'jdk17'.to_owned()), fixture_jdk(&root, 8, 'jdk8'.to_owned())]
	cfg := configure_fixture(&j, &installed, &root, none, none, 25)
	assert config_error(&cfg).starts_with('jdtls needs JDK 25 or newer to run (found JDK 8, 17, 21)')
	assert config_error(&cfg).contains('Download JDK 25')
	temurin := fixture_jdk(&root, 25, 'tools/jdks/temurin-25'.to_owned())
	mut downloaded := clone_jdks(&installed)
	downloaded << temurin.clone()
	ready := configure_fixture(&j, &downloaded, &root, none, none, 25)
	assert ready.launch_error == none && ready.env['JAVA_HOME'] == temurin.home
}

fn test_issue_2227_a_project_java_home_too_old_for_the_server_is_replaced() {
	$if javasdk_trace ? {
		eprintln('running test_issue_2227_a_project_java_home_too_old_for_the_server_is_replaced')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	project := fixture_jdk(&root, 8, 'jdk8'.to_owned())
	server := fixture_jdk(&root, 25, 'jdk25'.to_owned())
	for scenario in 0 .. 4 {
		mut cfg := fixture_cfg()
		cfg.env['JAVA_HOME'] = if scenario == 2 {
			server.home.clone()
		} else {
			project.home.clone()
		}
		mut installed := [project.clone()]
		if scenario in [1, 2] { installed << server.clone() }
		explicit := if scenario == 0 { ?Jdk(server.clone()) } else { ?Jdk(none) }
		j.configure_jdtls(mut cfg, &root, &root, &installed, none, explicit, 25, &[]string{}, none)
		if scenario == 3 {
			assert config_error(&cfg).contains('JDK 25 or newer')
		} else {
			assert cfg.launch_error == none && cfg.env['JAVA_HOME'] == server.home
		}
	}
}

fn test_missing_jdk_for_the_project_release() {
	$if javasdk_trace ? {
		eprintln('running test_missing_jdk_for_the_project_release')
	}
	jdks := [Jdk{ major: 17, home: '/jdk17' }, Jdk{ major: 8, home: '/jdk8' }]
	assert missing_jdk_message(&jdks, u32(17)) == none
	assert missing_jdk_message(&jdks, u32(11)) == none
	assert missing_jdk_message(&jdks, none) == none
	message := missing_jdk_message(&jdks, u32(21)) or { panic('missing') }
	assert message.contains('needs JDK 21 or newer (found JDK 8, 17)') && message.contains('Download JDK 21')
	assert (missing_jdk_message(&[]Jdk{}, u32(8)) or { panic('missing') }).contains('no JDK was found')
}

fn test_downloaded_jdks_are_found() {
	$if javasdk_trace ? {
		eprintln('running test_downloaded_jdks_are_found')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	home := fixture_jdk(&root, 25, 'jdks/temurin-25.0.1'.to_owned())
	bundle := fixture_jdk(&root, 21, 'jdks/temurin-21.0.5/Contents/Home'.to_owned())
	j.add_jdk_root(os.join_path(root, 'jdks'))
	found := j.rescan_jdks()
	assert home in found && bundle in found
	assert j.is_downloaded(&home.home) && !j.is_downloaded('/elsewhere'.to_owned())
}

fn fixture_false(_ &string) bool { return false }

fn fixture_true(_ &string) bool { return true }

fn test_jdks_added_by_hand_are_listed_until_removed() {
	$if javasdk_trace ? {
		eprintln('running test_jdks_added_by_hand_are_listed_until_removed')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jdk := fixture_jdk(&root, 17, 'odd place/my-jdk.jdk/Contents/Home'.to_owned())
	os.write_file(os.join_path(jdk.home, 'release'), 'JAVA_VERSION="17.0.9"\nIMPLEMENTOR="Acme"\n') or { panic(err) }
	bundle := os.join_path(root, 'odd place/my-jdk.jdk')
	j.set_added_jdks(&[bundle.clone()])
	assert jdk in j.installed_jdks() && j.is_added(&jdk.home)
	// This assertion crosses the already ported sdkdiscover boundary, as Rust does.
	discovery := sdkdiscover.Discovery{ services: sdkdiscover.Services{ is_downloaded_jdk: fixture_false, is_added_jdk: fixture_true } }
	sdk := discovery.jdk_sdk(&sdkdiscover.Jdk{ major: jdk.major, home: jdk.home.clone() })
	assert sdk.name == 'Acme 17.0.9' && sdk.source == 'added'
	j.set_added_jdks(&[]string{})
	assert jdk !in j.installed_jdks() && !j.is_added(&jdk.home)
}

fn test_jdtls_runs_on_the_chosen_server_jdk() {
	$if javasdk_trace ? {
		eprintln('running test_jdtls_runs_on_the_chosen_server_jdk')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	installed := [fixture_jdk(&root, 25, 'jdk25'.to_owned()),
		fixture_jdk(&root, 21, 'jdk21'.to_owned()), fixture_jdk(&root, 17, 'jdk17'.to_owned())]
	project := installed[2].clone()
	chosen := configure_fixture(&j, &installed, &root, project.clone(), installed[1].clone(), 21)
	assert chosen.launch_error == none && chosen.env['JAVA_HOME'] == installed[1].home
	values := config_runtimes(&chosen)
	assert json_field(&values[0], 'name') == 'JavaSE-17' && json_field(&values[0], 'path') == project.home && json_field(&values[0], 'default') == 'true'
	auto_cfg := configure_fixture(&j, &installed, &root, project.clone(), none, 21)
	assert auto_cfg.env['JAVA_HOME'] == installed[0].home
	own := fixture_jdk(&root, 25, 'opt/own-jdk'.to_owned())
	own_cfg := configure_fixture(&j, &installed, &root, project.clone(), own.clone(), 25)
	assert own_cfg.env['JAVA_HOME'] == own.home
	old_cfg := configure_fixture(&j, &installed, &root, project.clone(), installed[1].clone(), 25)
	assert 'JAVA_HOME' !in old_cfg.env
	assert config_error(&old_cfg).contains(installed[1].home) && config_error(&old_cfg).contains('JDK 25 or newer')
	assert config_error(&old_cfg).contains(server_jdk_setting)
}

fn write_jar(path &string, manifest &string) {
	mut zip := szip.open(path.clone(), .no_compression, .write) or { panic(err) }
	zip.open_entry('META-INF/MANIFEST.MF') or { panic(err) }
	zip.write_entry(manifest.bytes()) or { panic(err) }
	zip.close()
}

fn test_bundle_manifests_give_the_java_jdtls_needs() {
	$if javasdk_trace ? {
		eprintln('running test_bundle_manifests_give_the_java_jdtls_needs')
	}
	assert manifest_min_java('Bundle-RequiredExecutionEnvironment: JavaSE-25\n'.to_owned()) or { 0 } == 25
	assert manifest_min_java('Bundle-RequiredExecutionEnvironment: JavaSE-17, JavaSE-1.8\n'.to_owned()) or { 0 } == 8
	folded := 'Require-Capability: osgi.service;filter:="(x=1)",osgi.ee;filter:="(&(osgi.ee=Ja\r\n vaSE)(version=21))"\r\nBundle-RequiredExecutionEnvironment: JavaSE-17\r\n'
	assert manifest_min_java(&folded) or { 0 } == 21
	assert manifest_min_java('Bundle-Name: x\n'.to_owned()) == none
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	plugins := os.join_path(root, 'plugins')
	os.mkdir_all(plugins) or { panic(err) }
	write_jar(os.join_path(plugins, 'org.eclipse.jdt.ls.core_1.63.0.jar'), 'Require-Capability: osgi.ee;filter:="(&(osgi.ee=JavaSE)(version=21))"\n'.to_owned())
	write_jar(os.join_path(plugins, 'org.eclipse.core.filesystem_1.12.0.jar'), 'Bundle-RequiredExecutionEnvironment: JavaSE-25\n'.to_owned())
	write_jar(os.join_path(plugins, 'plain.jar'), 'Manifest-Version: 1.0\n'.to_owned())
	os.write_file(os.join_path(plugins, 'notes.txt'), 'not a jar') or { panic(err) }
	assert j.bundles_min_java(&root) or { 0 } == 25
	assert j.bundles_min_java(os.join_path(root, 'missing')) == none
}

fn test_picks_the_jdk_matching_the_project() {
	$if javasdk_trace ? {
		eprintln('running test_picks_the_jdk_matching_the_project')
	}
	jdks := [Jdk{ major: 25, home: '/jdk25' }, Jdk{ major: 21, home: '/jdk21' },
		Jdk{ major: 17, home: '/jdk17' }]
	assert (pick_jdk(&jdks, u32(21)) or { panic('missing') }).major == 21
	assert (pick_jdk(&jdks, u32(19)) or { panic('missing') }).major == 21
	assert (pick_jdk(&jdks, u32(26)) or { panic('missing') }).major == 25
	assert (pick_jdk(&jdks, none) or { panic('missing') }).major == 25
	assert pick_jdk(&[]Jdk{}, u32(21)) == none
	assert java_executable('/jdk21'.to_owned()) == os.join_path('/jdk21', 'bin', exe('java'.to_owned()))
}

fn test_project_java_versions() {
	$if javasdk_trace ? {
		eprintln('running test_project_java_versions')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	assert project_java_version(&root) == none
	pom := os.join_path(root, 'pom.xml')
	os.write_file(pom, '<properties>\n<java.version>21</java.version>\n</properties>') or { panic(err) }
	assert project_java_version(&root) or { 0 } == 21
	os.write_file(pom, '<maven.compiler.source>1.8</maven.compiler.source>') or { panic(err) }
	assert project_java_version(&root) or { 0 } == 8
	os.rm(pom) or { panic(err) }
	gradle := os.join_path(root, 'build.gradle.kts')
	for pair in [
		['java { toolchain { languageVersion = JavaLanguageVersion.of(17) } }', '17'],
		['java { sourceCompatibility = JavaVersion.VERSION_11 }', '11'],
		["sourceCompatibility = '1.8'", '8'],
		['kotlin { jvmToolchain(21) }', '21'],
		['kotlin { jvmToolchain(17) }', '17'],
		['kotlin { jvmToolchain(projectVersion) }', '0'],
	] {
		os.write_file(gradle, pair[0]) or { panic(err) }
		assert project_java_version(&root) or { 0 } == pair[1].u32()
	}
}

fn test_embeds_both_runtime_targets_and_repairs_a_damaged_installation() {
	$if javasdk_trace ? {
		eprintln('running test_embeds_both_runtime_targets_and_repairs_a_damaged_installation')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	path := kotlin_bridge_bundle(&root) or { panic('missing bundle') }
	expected := os.read_bytes(path) or { panic(err) }
	for pair in [['KotlinLibraries', '65'], ['IsolatedOutput', '52']] {
		bytes := jar_entry(&path, 'ai/openidea/kotlin/${pair[0]}.class'.to_owned()) or { panic('missing class') }
		assert (u16(bytes[6]) << 8 | u16(bytes[7])) == u16(pair[1].int())
	}
	os.write_file(path, 'incomplete') or { panic(err) }
	assert kotlin_bridge_bundle(&root) or { ''.to_owned() } == path
	assert (os.read_bytes(path) or { panic(err) }) == expected
}

fn test_finds_the_launcher_of_the_engine_version_in_maven_and_gradle_repositories() {
	$if javasdk_trace ? {
		eprintln('running test_finds_the_launcher_of_the_engine_version_in_maven_and_gradle_repositories')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	maven := os.join_path(root, 'm2/org/junit/platform')
	gradle := os.join_path(root, 'gradle/files-2.1/org.junit.platform')
	maven_engine := os.join_path(maven, 'junit-platform-engine/1.11.3/junit-platform-engine-1.11.3.jar')
	maven_launcher := os.join_path(maven, 'junit-platform-launcher/1.11.3/junit-platform-launcher-1.11.3.jar')
	gradle_engine := os.join_path(gradle, 'junit-platform-engine/1.10.2/aaa/junit-platform-engine-1.10.2.jar')
	gradle_launcher := os.join_path(gradle, 'junit-platform-launcher/1.10.2/bbb/junit-platform-launcher-1.10.2.jar')
	for jar in [maven_engine.clone(), maven_launcher.clone(), gradle_engine.clone(),
		gradle_launcher.clone()] {
		os.mkdir_all(os.dir(jar.clone())) or { panic(err) }
		os.write_file(jar, '') or { panic(err) }
	}
	assert junit_launcher(&['classes', maven_engine.clone()]) == JunitLauncher{ kind: .found, path: maven_launcher.clone() }
	assert junit_launcher(&[gradle_engine.clone()]) == JunitLauncher{ kind: .found, path: gradle_launcher.clone() }
	other := os.join_path(root, 'lib/junit-platform-engine-1.9.0.jar')
	assert junit_launcher(&[other.clone()]) == JunitLauncher{ kind: .missing, version: '1.9.0' }
	assert junit_launcher(&[other.clone(), '/x/junit-platform-launcher-1.9.0.jar']).kind == .on_classpath
	assert junit_launcher(&['/x/junit-4.13.2.jar']).kind == .junit4
	assert junit_launcher(&['/x/testng-7.10.2.jar']).kind == .no_platform
}

fn test_cleans_old_bundles_and_abandoned_temporary_files_on_install_and_reuse() {
	$if javasdk_trace ? {
		eprintln('running test_cleans_old_bundles_and_abandoned_temporary_files_on_install_and_reuse')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	for _ in 0 .. 2 {
		old := os.join_path(root, 'java-usages-1.0.0.jar')
		stale := os.join_path(root, 'java-usages-123-456.tmp')
		os.write_file(old, 'old') or { panic(err) }
		os.write_file(stale, 'partial') or { panic(err) }
		stamp := time.now().unix() - 48 * 60 * 60
		os.utime(stale, stamp, stamp) or { panic(err) }
		for name in ['java-usages-123-789.tmp', 'java-usages-custom.jar', 'other.jar',
			'java-usages-not-ours.tmp'] {
			os.write_file(os.join_path(root, name), 'keep') or { panic(err) }
		}
		jar := usages_bundle(&root) or { panic('install failed') }
		assert os.exists(jar) && !os.exists(old) && !os.exists(stale)
		assert (os.ls(root) or { panic(err) }).len == 5
	}
}

fn test_jvm_inspect_bundle_installs_and_cleans_old_versions() {
	$if javasdk_trace ? {
		eprintln('running test_jvm_inspect_bundle_installs_and_cleans_old_versions')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	for name in ['jvm-inspect-0.9.0.jar', 'java-usages-1.7.0.jar'] {
		os.write_file(os.join_path(root, name), 'old') or { panic(err) }
	}
	jar := jvm_inspect_bundle(&root) or { panic('install failed') }
	assert jar == os.join_path(root, 'jvm-inspect-1.2.0.jar')
	embedded := $embed_file('assets/openidea-jvm-inspect.jar')
	assert (os.read_bytes(jar) or { panic(err) }) == embedded.to_bytes()
	assert !os.exists(os.join_path(root, 'jvm-inspect-0.9.0.jar'))
	assert (os.read_file(os.join_path(root, 'java-usages-1.7.0.jar')) or { panic(err) }) == 'old'
}

fn test_installs_the_exact_bundle_and_reuses_it() {
	$if javasdk_trace ? {
		eprintln('running test_installs_the_exact_bundle_and_reuses_it')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	jar := usages_bundle(&root) or { panic('install failed') }
	embedded := $embed_file('assets/openidea-java-usages.jar')
	assert (os.read_bytes(jar) or { panic(err) }) == embedded.to_bytes()
	assert usages_bundle(&root) or { ''.to_owned() } == jar
	assert (os.ls(root) or { panic(err) }).len == 1
}

fn test_native_strict_versions_unicode_and_invalid_utf8() {
	$if javasdk_trace ? {
		eprintln('running test_native_strict_versions_unicode_and_invalid_utf8')
	}
	for invalid in ['', 'JAVA_VERSION="-1"', 'JAVA_VERSION="4294967296"', 'JAVA_VERSION="1."',
		'JAVA_VERSION="25garbage"', 'JAVA_VERSION=" 25 "'] {
		assert parse_release(&invalid) == none
	}
	assert parse_release('\u0085JAVA_VERSION=\u2003"21.0"\u3000\n'.to_owned()) or { 0 } == 21
	assert parse_release('JAVA_VERSION="+21.0"'.to_owned()) == none
	assert parse_java_version('+21.0'.to_owned()) or { 0 } == 21
	assert parse_java_version('\u2003"1. 8"\u3000'.to_owned()) or { 0 } == 8
	assert parse_java_version('25-ea'.to_owned()) == none
	assert manifest_min_java('Require-Capability: osgi.ee;filter:="(version=4294967296)"\nBundle-RequiredExecutionEnvironment: JavaSE-17\n'.to_owned()) or { 0 } == 17
	assert manifest_min_java('Bundle-RequiredExecutionEnvironment: JavaSE-25\r'.to_owned()) or { 0 } == 25
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	jdk := fixture_jdk(&root, 21, 'jdk'.to_owned())
	os.write_file_array(os.join_path(jdk.home, 'release'), [u8(0xff)]) or { panic(err) }
	assert jdk_at(&jdk.home) == none
	mut invalid_pom := '<java.version>25</java.version>'.bytes()
	invalid_pom << u8(0xff)
	os.write_file_array(os.join_path(root, 'pom.xml'), invalid_pom) or { panic(err) }
	assert project_java_version(&root) == none
}

fn test_native_failed_probe_cache_and_nanosecond_repair() {
	$if javasdk_trace ? {
		eprintln('running test_native_failed_probe_cache_and_nanosecond_repair')
	}
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	jdk := fixture_jdk(&root, 25, 'jdk'.to_owned())
	java := java_executable(&jdk.home)
	flag := os.join_path(root, 'works')
	os.write_file(java, "#!/bin/sh\n[ -f '${flag}' ]\n") or { panic(err) }
	assert !j.java_runs(&java)
	os.write_file(flag, '') or { panic(err) }
	assert !j.java_runs(&java)
	mut cache := <-j.cell.get().java_probes
	old := cache.values[java]
	cache.values[java.clone()] = JavaProbe{ ...old, at: time.sys_mono_now() - u64(2 * rescan_after) }
	j.cell.get().java_probes <- cache
	assert j.java_runs(&java)
	os.write_file(java, '#!/bin/sh\nexit 0\n') or { panic(err) }
	assert j.java_runs(&java)
	os.write_file(java, '#!/bin/sh\nexit 1\n') or { panic(err) }
	assert !j.java_runs(&java)
	os.write_file(java, '#!/bin/sh\nexit 0\n') or { panic(err) }
	assert j.java_runs(&java)
}

fn test_native_shared_registry_cache_invalidation_and_snapshot_ownership() {
	$if javasdk_trace ? {
		eprintln('running test_native_shared_registry_cache_invalidation_and_snapshot_ownership')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	peer := j.clone()
	initial := j.installed_jdks()
	jdk := fixture_jdk(&root, 25, 'jdks/download'.to_owned())
	j.add_jdk_root(os.join_path(root, 'jdks'))
	assert peer.is_downloaded(&jdk.home)
	assert jdk !in peer.installed_jdks()
	found := peer.rescan_jdks()
	assert jdk in found && jdk !in initial
	assert !peer.is_downloaded(os.join_path(root, 'jdks-other', 'jdk'))
	odd := fixture_jdk(&root, 17, 'odd/manual'.to_owned())
	peer.set_added_jdks(&['', odd.home.clone()])
	assert odd in j.installed_jdks() && j.is_added(&odd.home)
	peer.set_added_jdks(&[]string{})
	assert odd !in j.installed_jdks() && !j.is_added(&odd.home)
	assert jdk in found
}

fn test_native_bundle_cache_observes_directory_timestamp_and_full_jdk_modules() {
	$if javasdk_trace ? {
		eprintln('running test_native_bundle_cache_observes_directory_timestamp_and_full_jdk_modules')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	plugins := os.join_path(root, 'plugins')
	os.mkdir_all(plugins) or { panic(err) }
	jar := os.join_path(plugins, 'core.jar')
	write_jar(&jar, 'Bundle-RequiredExecutionEnvironment: JavaSE-21\n'.to_owned())
	assert j.bundles_min_java(&root) or { 0 } == 21
	write_jar(&jar, 'Bundle-RequiredExecutionEnvironment: JavaSE-25\n'.to_owned())
	assert j.bundles_min_java(&root) or { 0 } == 21
	stamp := time.now().unix() + 5
	os.utime(plugins, stamp, stamp) or { panic(err) }
	assert j.bundles_min_java(&root) or { 0 } == 25
	jdk := fixture_jdk(&root, 25, 'jdk'.to_owned())
	os.write_file(os.join_path(jdk.home, 'release'), 'JAVA_VERSION="25"\n') or { panic(err) }
	assert !supports_java_bundles(&jdk.home)
	os.mkdir_all(os.join_path(jdk.home, 'jmods')) or { panic(err) }
	for name in ['jdk.compiler', 'jdk.jdi', 'jdk.unsupported'] {
		os.write_file(os.join_path(jdk.home, 'jmods', name + '.jmod'), '') or { panic(err) }
	}
	assert supports_java_bundles(&jdk.home)
	os.write_file(os.join_path(jdk.home, 'release'), 'JAVA_VERSION="25"\nIMAGE_TYPE="jRe"\n') or { panic(err) }
	assert !supports_java_bundles(&jdk.home)
}

fn test_native_jdk_cap_ties_and_explicit_runtime_only_project() {
	$if javasdk_trace ? {
		eprintln('running test_native_jdk_cap_ties_and_explicit_runtime_only_project')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	j := fixture_context()
	first := fixture_jdk(&root, 21, 'a'.to_owned())
	last := fixture_jdk(&root, 21, 'b'.to_owned())
	managed := fixture_jdk(&root, 25, 'language-server-runtimes/own'.to_owned())
	jdks := [first.clone(), last.clone(), managed.clone()]
	mut cfg := sdkapply.LanguageServerConfig{ max_java: u32(21) }
	cfg.env['JAVA_HOME'] = managed.home.clone()
	cap_java_home(mut cfg, &jdks)
	assert cfg.env['JAVA_HOME'] == last.home
	cfg.env['JAVA_HOME'] = first.home.clone()
	cap_java_home(mut cfg, &jdks)
	assert cfg.env['JAVA_HOME'] == first.home
	assert (pick_jdk(&jdks, u32(21)) or { panic('missing') }) == first
	assert (pick_jdk(&[first.clone(), last.clone()], u32(20)) or { panic('missing') }) == first
	assert (pick_jdk(&[first.clone(), last.clone()], none) or { panic('missing') }) == last
	explicit := configure_fixture(&j, &jdks, &root, managed.clone(), none, 25)
	values := config_runtimes(&explicit)
	assert values.len == 2 && json_field(&values[1], 'path') == managed.home && json_field(&values[1], 'default') == 'true'
}

fn test_native_json_workspace_hash_is_serde_compatible() {
	$if javasdk_trace ? {
		eprintln('running test_native_json_workspace_hash_is_serde_compatible')
	}
	mut first := json2.decode[json2.Any](r'{"z":["a/b",null,true],"a":{"β":"\u0001\\\"","a":2}}') or { panic(err) }
	mut second := json2.decode[json2.Any](r'{"a":{"a":2,"β":"\u0001\\\""},"z":["a/b",null,true]}') or { panic(err) }
	// JSON2's generic decoder produces f64. Model serde's integer number variant
	// explicitly, as the SDK's typed settings values do.
	sdkapply.j_set_path(mut first, 'a.a', json2.Any(i64(2)))
	sdkapply.j_set_path(mut second, 'a.a', json2.Any(i64(2)))
	assert serde_json(json2.Any(i64(2))) == '2'
	assert serde_json(json2.Any(f64(2))) == '2.0'
	assert serde_json(&first) == r'{"a":{"a":2,"β":"\u0001\\\""},"z":["a/b",null,true]}'
	assert serde_json(&first) == serde_json(&second)
	assert text_key(''.to_owned()) == 'cbf29ce484222325'
	assert text_key('hello'.to_owned()) == 'a430d84680aabd0b'
	assert serde_float(1.0) == '1.0'
	assert serde_float(1e16) == '1e+16'
	assert serde_float(1e-6) == '1e-6'
}

fn test_native_all_embedded_jars_install_repair_and_keep_foreign_files() {
	$if javasdk_trace ? {
		eprintln('running test_native_all_embedded_jars_install_repair_and_keep_foreign_files')
	}
	root := fixture_dir()
	defer { os.rmdir_all(root) or {} }
	for installer in [jdbc_bridge_jar, junit_runner_jar, java_build_jar, kotlin_bridge_bundle] {
		jar := installer(&root) or { panic('install failed') }
		expected := os.read_bytes(jar) or { panic(err) }
		assert expected.len > 100
		os.write_file(jar, 'broken') or { panic(err) }
		assert installer(&root) or { ''.to_owned() } == jar
		assert (os.read_bytes(jar) or { panic(err) }) == expected
	}
	assert java_build_version() == '92cc5db683b0c231'
	file := os.join_path(root, 'not-a-directory')
	os.write_file(file, 'keep') or { panic(err) }
	assert usages_bundle(&file) == none
	assert (os.read_file(file) or { panic(err) }) == 'keep'
	for name in ['java-usages-1.2.jar', 'java-usages-1.2.3.4.jar', 'java-usages--1.2.3.jar',
		'java-usages-١.2.3.jar', 'java-usages-1-2-extra.tmp', 'java-usages-7-8.tmp'] {
		os.write_file(os.join_path(root, name), 'keep') or { panic(err) }
	}
	future := os.join_path(root, 'java-usages-7-8.tmp')
	stamp := time.now().unix() + 48 * 60 * 60
	os.utime(future, stamp, stamp) or { panic(err) }
	_ := usages_bundle(&root) or { panic('install failed') }
	for name in ['java-usages-1.2.jar', 'java-usages-1.2.3.4.jar', 'java-usages--1.2.3.jar',
		'java-usages-١.2.3.jar', 'java-usages-1-2-extra.tmp', 'java-usages-7-8.tmp'] {
		assert (os.read_file(os.join_path(root, name)) or { panic(err) }) == 'keep'
	}
}

fn test_native_manifest_codec_case_duplicate_unicode_zip64_and_crc() {
	$if javasdk_trace ? {
		eprintln('running test_native_manifest_codec_case_duplicate_unicode_zip64_and_crc')
	}
	root := os.join_path(@VMODROOT, 'javasdk', 'fixtures')
	assert jar_manifest(os.join_path(root, 'case_sensitive.zip')) == none
	assert jar_manifest(os.join_path(root, 'invalid_utf8.zip')) == none
	assert jar_manifest(os.join_path(root, 'bad_crc.zip')) == none
	assert (jar_manifest(os.join_path(root, 'empty_deflated.zip')) or { panic('empty deflate failed') }) == ''
	for name in ['last_duplicate.zip', 'unicode_override.zip', 'local_zip64.zip', 'central_zip64.zip',
		'block_deflated.zip'] {
		manifest := jar_manifest(os.join_path(root, name)) or { panic(name.clone()) }
		assert manifest_min_java(&manifest) or { 0 } == 25
		if name == 'block_deflated.zip' {
			assert manifest.len == 32768
		}
	}
}

fn test_native_zmij_float_goldens() {
	$if javasdk_trace ? {
		eprintln('running test_native_zmij_float_goldens')
	}
	assert serde_float(0.0) == '0.0'
	assert serde_float(-f64(0.0)) == '-0.0'
	assert serde_float(1e15) == '1000000000000000.0'
	assert serde_float(1e16) == '1e+16'
	assert serde_float(1e-5) == '0.00001'
	assert serde_float(1e-6) == '1e-6'
	assert serde_float(5.444310685350916e14) == '544431068535091.6'
	assert serde_float(5e-324) == '5e-324'
	assert serde_float(2.9802322387695312e-8) == '2.9802322387695312e-8'
	assert serde_float(5.960464477539063e-8) == '5.960464477539063e-8'
	assert serde_float(6.606854224493745e-17) == '6.606854224493745e-17'
	assert serde_float(-5942736479622170.0) == '-5942736479622170.0'
}

fn test_native_rust_path_components_parent_and_windows_push() {
	$if javasdk_trace ? {
		eprintln('running test_native_rust_path_components_parent_and_windows_push')
	}
	for pair in [['a/b/.', 'a'], ['a/./b/c', 'a/./b'], ['a/../b', 'a/..'], ['./a', '.'], ['a',
		''], ['.', ''], ['/a/./', '/']] {
		assert parent_for(&pair[0], false) or { 'missing'.to_owned() } == pair[1]
	}
	assert parent_for('/'.to_owned(), false) == none
	assert parent_for(''.to_owned(), false) == none
	assert filename_for('a/b/.'.to_owned(), false) or { ''.to_owned() } == 'b'
	assert filename_for('a/..'.to_owned(), false) == none
	for triple in [
		[r'C:\old\base', r'\new', r'C:\new'],
		[r'\\server\share\old', r'\new', r'\\server\share\new'],
		[r'C:\old', r'D:relative', r'D:relative'],
		[r'C:', r'child', r'C:child'],
		[r'\\?\C:\a\b', r'../c', r'\\?\C:\a\c'],
		[r'\\?\UNC\server\share\a', r'\new', r'\\?\UNC\server\share\new'],
		[r'C:\old', r'\\other\share', r'\\other\share'],
	] {
		assert path_join_for(&triple[0], &triple[1], true) == triple[2]
	}
	assert parent_for(r'C:\a\b\.'.to_owned(), true) or { ''.to_owned() } == r'C:\a'
	assert parent_for(r'C:\'.to_owned(), true) == none
	assert parent_for(r'C:'.to_owned(), true) == none
	assert parent_for(r'\\server\share'.to_owned(), true) == none
	assert parent_for(r'C:child'.to_owned(), true) or { ''.to_owned() } == r'C:'
	assert filename_for(r'\\?\C:\a/b'.to_owned(), true) or { ''.to_owned() } == 'a/b'
	assert path_join_for('/base'.to_owned(), 'literal\\name'.to_owned(), false) == '/base/literal\\name'
}
