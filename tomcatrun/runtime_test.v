module tomcatrun

import compress.szip
import crypto.sha256
import os
import time

struct ArchiveEntry {
	name string
	text string
}

fn temp_root() string {
	root := os.join_path(os.temp_dir(), 'openidea-tomcat-${os.getpid()}-${time.now().unix_nano()}')
	os.mkdir_all(root) or { panic(err) }
	return root
}

fn write(path string, text string) {
	os.mkdir_all(os.dir(path)) or { panic(err) }
	os.write_file(path, text) or { panic(err) }
}

fn archive(path &string, entries []ArchiveEntry) {
	os.mkdir_all(os.dir(*path)) or { panic(err) }
	mut zip := szip.open(path.clone(), .no_compression, .write) or { panic(err) }
	for entry in entries {
		zip.open_entry(entry.name) or { panic(err) }
		zip.write_entry(entry.text.bytes()) or { panic(err) }
		zip.close_entry()
	}
	zip.close()
}

fn config() RunConfig {
	return RunConfig{ id: 'local:demo', name: 'Tomcat', kind: 'tomcat', command: 'catalina', args: ['run'], debug_adapter: 'java-debug' }
}

fn make_home(root &string, relative string) string {
	home := os.join_path(*root, relative)
	write(os.join_path(home, 'bin/catalina.sh'), '')
	write(os.join_path(home, 'bin/catalina.bat'), '')
	archive(os.join_path(home, 'lib/catalina.jar'), [ArchiveEntry{'org/apache/catalina/util/ServerInfo.properties', 'server.info=Apache Tomcat/10.1\n'}])
	write(os.join_path(home, 'conf/server.xml'), "<Server port='8005'><Service><Connector port='8080'/><Engine name='Catalina'><Host name='localhost'/></Engine></Service></Server>")
	return home
}

fn directory_config(root &string) RunConfig {
	make_home(root, 'home')
	os.mkdir_all(os.join_path(*root, 'WebRoot')) or { panic(err) }
	mut c := config()
	c.extras.params = {
		'tomcatHome':     'home'
		'deployment':     'directory'
		'deploymentPath': 'WebRoot'
		'contextPath':    '/app'
	}
	return c
}

fn touch_future(path &string) {
	future := time.now().unix() + 60
	os.utime(*path, future, future) or { panic(err) }
}

fn test_explodes_wars_with_multibyte_path_components() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	war := os.join_path(root, 'app.war')
	entries := [ArchiveEntry{'bdms300-front/dist/img/ZC机柜.jpg', 'reported case'},
		ArchiveEntry{'img/A机柜.jpg', 'one ASCII byte'},
		ArchiveEntry{'img/😀.jpg', 'four-byte character'},
		ArchiveEntry{'img/abé.jpg', 'two-byte character'},
		ArchiveEntry{'ZC机柜/index.jsp', 'multibyte directory'},
		ArchiveEntry{'img/普通.jpg', 'character boundary'}]
	archive(&war, entries.clone())
	for resources in [false, true] {
		dest := os.join_path(root, 'out-${resources}')
		explode(&war, &dest, resources)!
		for entry in entries {
			assert os.read_file(os.join_path(dest, entry.name))! == entry.text
		}
	}
}

fn test_rejects_war_path_traversal() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	war := os.join_path(root, 'app.war')
	archive(&war, [ArchiveEntry{'../escape.txt', 'outside'}])
	if _ := explode(&war, os.join_path(root, 'out'), false) {
		assert false
	}
	assert !os.exists(os.join_path(root, 'escape.txt'))
}

fn test_rejects_war_reserved_device_paths() {
	$if windows {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		war := os.join_path(root, 'app.war')
		for name in ['CON.txt', 'NUL', 'COM1.txt', 'LPT¹', 'img/aux.jpg'] {
			archive(&war, [ArchiveEntry{name, 'device'}])
			if _ := explode(&war, os.join_path(root, 'out'), false) {
				assert false, name
			}
		}
	}
}

fn test_keeps_the_apps_own_context_descriptor() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	app := '<?xml version="1.0" encoding="UTF-8"?>\n<Context path="/old" docBase="old" reloadable="false" antiResourceLocking="true">\n  <!-- JNDI -->\n  <Resource name="jdbc/x" auth="Container" type="javax.sql.DataSource" url="jdbc:h2:mem:a;b=&amp;c"/>\n  <Environment name="mode" value="dev" type="java.lang.String"/>\n</Context>\n'
	dir := os.join_path(root, 'web app')
	write(os.join_path(dir, 'META-INF/context.xml'), app.clone())
	war := os.join_path(root, 'app.war')
	archive(&war, [ArchiveEntry{'META-INF/context.xml', app.clone()}, ArchiveEntry{'index.jsp', ''}])
	for doc in [dir.clone(), war.clone()] {
		xml := deployed_context_xml(&doc, true)
		assert xml.starts_with('<?xml version="1.0" encoding="UTF-8"?>\n<Context antiResourceLocking="true"')
		assert xml.contains('docBase="${escape(&doc)}" reloadable="true">')
		assert !xml.contains('/old') && !xml.contains('"old"') && !xml.contains('"false"')
		assert xml.contains('<!-- JNDI -->')
		assert xml.contains('<Resource name="jdbc/x" auth="Container" type="javax.sql.DataSource" url="jdbc:h2:mem:a;b=&amp;c"/>')
		assert xml.trim_space().ends_with('</Context>')
	}
	write(os.join_path(dir, 'META-INF/context.xml'), '<Context/>')
	assert deployed_context_xml(&dir, false) == '<Context docBase="${escape(&dir)}" reloadable="false"/>'
	for broken in ['<Context><Resource></Context>', '<Server/>', ''] {
		write(os.join_path(dir, 'META-INF/context.xml'), broken.clone())
		assert deployed_context_xml(&dir, false) == context_xml(&dir, false)
	}
	plain := os.join_path(root, 'plain')
	os.mkdir_all(plain)!
	assert deployed_context_xml(&plain, true) == context_xml(&plain, true)
	bare := os.join_path(root, 'bare.war')
	archive(&bare, [ArchiveEntry{'index.jsp', ''}])
	assert deployed_context_xml(&bare, true) == context_xml(&bare, true)
	wrong_case := os.join_path(root, 'wrong-case.war')
	archive(&wrong_case, [ArchiveEntry{'meta-inf/context.xml', '<Context><Resource name="wrong"/></Context>'}])
	assert deployed_context_xml(&wrong_case, true) == context_xml(&wrong_case, true)
}

fn test_validates_home_and_reads_version() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	if _ := validate_home(&root) {
		assert false
	}
	write(os.join_path(root, 'bin/catalina.bat'), '')
	archive(os.join_path(root, 'lib/catalina.jar'), [ArchiveEntry{'org/apache/catalina/util/ServerInfo.properties', 'server.info=Apache Tomcat/10.1.61\n'}])
	assert validate_home(&root)!.version == 'Apache Tomcat/10.1.61'
}

fn test_patches_ports_without_changing_comments_and_escapes_context() {
	xml := '<Server port=\'8005\' shutdown=\'SHUTDOWN\'><!-- <Connector port="8080"/> --><Service><Connector port=\'8080\' protocol=\'HTTP/1.1\'/><Connector port=\'8009\' protocol=\'AJP/1.3\'/><Engine name=\'Catalina\'><Host name=\'localhost\'/></Engine></Service></Server>'
	patched := patch_server_xml(&xml, 18080, 18005, 'SECRET'.to_owned())!
	assert patched.contains('port="18080"') && patched.contains('port="18005"')
	assert !patched.contains('port="8009"')
	assert patched.contains('<!-- <Connector port="8080"/> -->')
	assert context_name('/'.to_owned())! == 'ROOT'
	assert context_name('/a/b'.to_owned())! == 'a#b'
	for path in ['../escape', '/../escape', '/x#y', '/a//b', '/a/'] {
		if _ := context_name(&path) {
			assert false, path
		}
	}
	assert context_xml('/tmp/a & b/"web"'.to_owned(), false).contains('a &amp; b/&quot;web&quot;')
}

fn test_constructs_platform_commands_without_splitting_paths() {
	home := if native_windows() { 'C:/some path/tomcat' } else { '/some path/tomcat' }
	program, args := script_command(&home, false, 'run'.to_owned())
	assert program == 'sh'
	assert args == [os.join_path(home, 'bin/catalina.sh'), 'run']
	command, winargs := script_command(&home, true, 'run'.to_owned())
	assert command == '"${os.join_path(home, 'bin/catalina.bat')}" run'
	assert winargs.len == 0
}

fn test_resolves_manual_deployments_and_synchronizes_war_resources() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	war := os.join_path(root, 'web app.war')
	archive(&war, [ArchiveEntry{'index.html', 'old'},
		ArchiveEntry{'WEB-INF/classes/App.class', 'class1'}, ArchiveEntry{'removed.txt', 'delete'},
		ArchiveEntry{'WEB-INF/lib/keep.jar', 'jar1'}])
	base := os.join_path(root, 'cache')
	write(os.join_path(base, 'artifact-path.txt'), war.clone())
	mut c := config()
	dest := deployment(&root, &base, &c, false)!
	archive(&war, [ArchiveEntry{'index.html', 'new'},
		ArchiveEntry{'WEB-INF/classes/App.class', 'class2'}])
	deployment(&root, &base, &c, true)!
	assert os.read_file(os.join_path(dest, 'index.html'))! == 'new'
	assert os.read_file(os.join_path(dest, 'WEB-INF/classes/App.class'))! == 'class1'
	assert os.read_file(os.join_path(dest, 'WEB-INF/lib/keep.jar'))! == 'jar1'
	assert !os.exists(os.join_path(dest, 'removed.txt'))
	deployment(&root, &base, &c, false)!
	assert os.read_file(os.join_path(dest, 'WEB-INF/classes/App.class'))! == 'class2'
	assert !os.exists(os.join_path(dest, 'WEB-INF/lib/keep.jar'))
	c.extras.params['deployment'] = 'war'
	c.extras.params['deploymentPath'] = 'web app.war'
	assert deployment(&root, &base, &c, false)! == os.real_path(war)
	os.mkdir_all(os.join_path(root, 'WebContent'))!
	c.extras.params['deployment'] = 'directory'
	c.extras.params['deploymentPath'] = 'WebContent'
	assert deployment(&root, &base, &c, false)!.ends_with('WebContent')
}

fn test_updates_the_exploded_deployment_from_module_outputs() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	base := os.join_path(root, 'base')
	module_path := os.join_path(root, 'web')
	dest := os.join_path(base, 'deployment')
	out := os.join_path(module_path, 'target/classes')
	dep := os.join_path(root, 'core/target/classes')
	webapp := os.join_path(module_path, 'src/main/webapp')
	os.mkdir_all(dep)!
	for pair in [
		ArchiveEntry{os.join_path(dest, 'WEB-INF/classes/a/Same.class'), 'same'},
		ArchiveEntry{os.join_path(dest, 'WEB-INF/classes/a/App.class'), 'old'},
		ArchiveEntry{os.join_path(dest, 'index.jsp'), 'old'},
		ArchiveEntry{os.join_path(out, 'a/Same.class'), 'same'},
		ArchiveEntry{os.join_path(out, 'a/App.class'), 'new'},
		ArchiveEntry{os.join_path(out, 'app.properties'), 'new'},
		ArchiveEntry{os.join_path(webapp, 'index.jsp'), 'new'},
	] {
		write(pair.name, pair.text)
	}
	paths := [out.clone(), dep.clone(), os.join_path(root, 'lib.jar')]
	assert !sync_outputs(&base, &module_path, &paths, false)!
	write(os.join_path(base, 'artifact-path.txt'), 'web.war')
	same := os.join_path(dest, 'WEB-INF/classes/a/Same.class')
	before := modified_ns(&same)
	aliased_output := root + '/./web//target/classes'
	aliased_paths := [aliased_output.clone(), dep.clone()]
	assert path_within(&aliased_output, &module_path)
	assert !path_within('/project/web/../other'.to_owned(), '/project/other'.to_owned())
	assert !path_within('./web'.to_owned(), 'web'.to_owned())
	assert sync_outputs(&base, &module_path, &aliased_paths, true)!
	assert os.read_file(os.join_path(dest, 'WEB-INF/classes/a/App.class'))! == 'old'
	assert os.read_file(os.join_path(dest, 'WEB-INF/classes/app.properties'))! == 'new'
	assert os.read_file(os.join_path(dest, 'index.jsp'))! == 'new'
	assert sync_outputs(&base, &module_path, &paths, false)!
	assert os.read_file(os.join_path(dest, 'WEB-INF/classes/a/App.class'))! == 'new'
	assert modified_ns(&same) == before
	os.rm(os.join_path(out, 'app.properties'))!
	assert sync_outputs(&base, &module_path, &paths, false)!
	assert !os.exists(os.join_path(dest, 'WEB-INF/classes/app.properties'))
	assert os.exists(same)
	write(os.join_path(dep, 'Core.class'), '')
	touch_future(os.join_path(dep, 'Core.class'))
	assert !sync_outputs(&base, &module_path, &paths, false)!
}

fn test_web_sources_follow_the_war_plugin_and_gradle_settings() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	assert web_sources(&root) == [WebSource{ directory: os.join_path(root, 'src/main/webapp') }]
	write(os.join_path(root, 'pom.xml'), '<project><build><plugins><plugin><artifactId>maven-compiler-plugin</artifactId></plugin><plugin><artifactId>maven-war-plugin</artifactId><configuration><warSourceDirectory>\${basedir}/web</warSourceDirectory><webResources><resource><directory>WebContent</directory><includes><include>**/*</include></includes></resource><resource><directory>extra</directory><targetPath>static</targetPath></resource></webResources></configuration></plugin></plugins></build></project>')
	assert web_sources(&root) == [WebSource{ directory: os.join_path(root, 'web') },
		WebSource{ directory: os.join_path(root, 'WebContent') },
		WebSource{ directory: os.join_path(root, 'extra'), target: 'static' }]
	os.rm(os.join_path(root, 'pom.xml'))!
	write(os.join_path(root, 'build.gradle'), "plugins { id 'war' }\n// webAppDirName = 'old'\nwebAppDirName = 'WebContent'\n")
	assert web_sources(&root) == [WebSource{ directory: os.join_path(root, 'WebContent') }]
}

fn test_updates_web_resources_outside_src_main_webapp() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	base := os.join_path(root, 'base')
	module_path := os.join_path(root, 'web')
	dest := os.join_path(base, 'deployment')
	out := os.join_path(module_path, 'target/classes')
	os.mkdir_all(os.join_path(dest, 'WEB-INF/classes'))!
	os.mkdir_all(out)!
	write(os.join_path(module_path, 'pom.xml'), '<project><plugin><artifactId>maven-war-plugin</artifactId><configuration><webResources><resource><directory>WebContent</directory></resource></webResources></configuration></plugin></project>')
	write(os.join_path(dest, 'index.jsp'), 'old')
	write(os.join_path(module_path, 'WebContent/jsp/list.jsp'), 'new')
	write(os.join_path(base, 'artifact-path.txt'), 'web.war')
	assert sync_outputs(&base, &module_path, &[out.clone()], true)!
	assert os.read_file(os.join_path(dest, 'jsp/list.jsp'))! == 'new'
	assert os.read_file(os.join_path(dest, 'index.jsp'))! == 'old'
}

fn test_deployment_errors_identify_the_checked_path() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	base := os.join_path(root, 'cache')
	for path in ['missing.war', r'C:\工作\timesheet\target\timesheet.war',
		r'\\server\share\timesheet.war'] {
		write(os.join_path(base, 'artifact-path.txt'), path + '\r\n')
		deployment(&root, &base, config(), false) or {
			assert err.msg().contains(path)
			continue
		}
		assert false
	}
	for kind in ['war', 'directory'] {
		mut c := config()
		c.extras.params = {
			'deployment':     kind.clone()
			'deploymentPath': 'missing'
		}
		deployment(&root, &base, &c, false) or {
			assert err.msg().contains(os.join_path(root, 'missing'))
			continue
		}
		assert false
	}
}

fn test_reuses_a_built_war_when_no_build_ran() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	war := os.join_path(root, 'web/target/web.war')
	archive(&war, [ArchiveEntry{'index.jsp', 'existing'}])
	mut c := config()
	c.cwd = 'web'
	c.extras.params['artifact'] = 'maven:web/pom.xml'
	dest := deployment(&root, os.join_path(root, 'base'), &c, false)!
	assert os.read_file(os.join_path(dest, 'index.jsp'))! == 'existing'
}

fn test_reports_a_missing_artifact_when_nothing_was_built() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	deployment(&root, os.join_path(root, 'base'), config(), false) or {
		assert err.msg().contains('No built WAR artifact found')
		return
	}
	assert false
}

fn test_skips_the_build_when_the_built_war_is_current() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	base := os.join_path(root, 'base')
	source := os.join_path(root, 'src/main/java/App.java')
	write(source.clone(), 'class App {}')
	war := os.join_path(root, 'target/web.war')
	archive(&war, [ArchiveEntry{'index.jsp', 'built'}])
	mut c := config()
	assert artifact_is_current(&root, &base, &c, &[]string{})
	touch_future(&source)
	assert !artifact_is_current(&root, &base, &c, &[]string{})
	c.extras.params['deployment'] = 'directory'
	assert artifact_is_current(&root, &base, &c, &[]string{})
}

fn test_up_to_date_check_follows_the_selected_artifact_when_cwd_is_missing() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	base := os.join_path(root, 'base')
	source := os.join_path(root, 'web/src/main/java/App.java')
	write(source.clone(), 'class App {}')
	war := os.join_path(root, 'web/target/web.war')
	archive(&war, [ArchiveEntry{'index.jsp', 'built'}])
	mut c := config()
	c.extras.params['artifact'] = 'maven:web/pom.xml'
	assert artifact_is_current(&root, &base, &c, &[]string{})
	touch_future(&source)
	assert !artifact_is_current(&root, &base, &c, &[]string{})
}

fn test_up_to_date_check_watches_web_resources_outside_src() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	base := os.join_path(root, 'base')
	source := os.join_path(root, 'WebContent/list.jsp')
	write(source.clone(), 'before')
	write(os.join_path(root, 'pom.xml'), '<project><plugin><artifactId>maven-war-plugin</artifactId><configuration><webResources><resource><directory>WebContent</directory></resource></webResources></configuration></plugin></project>')
	war := os.join_path(root, 'target/web.war')
	archive(&war, [ArchiveEntry{'index.jsp', 'built'}])
	c := config()
	assert artifact_is_current(&root, &base, &c, &[]string{})
	touch_future(&source)
	assert !artifact_is_current(&root, &base, &c, &[]string{})
}

fn test_up_to_date_check_watches_the_modules_the_war_depends_on() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	base := os.join_path(root, 'base')
	source := os.join_path(root, 'core/src/main/resources/mapper.xml')
	write(source.clone(), 'before')
	war := os.join_path(root, 'web/target/web.war')
	archive(&war, [ArchiveEntry{'index.jsp', 'built'}])
	mut c := config()
	c.cwd = 'web'
	assert artifact_is_current(&root, &base, &c, &['core'])
	touch_future(&source)
	assert !artifact_is_current(&root, &base, &c, &['core'])
}

fn test_artifact_module_prefers_cwd_then_selected_artifact() {
	root := os.join_path(os.temp_dir(), 'project')
	mut c := config()
	assert artifact_module_dir(&root, &c) == root
	for pair in [ArchiveEntry{'maven:pom.xml', ''}, ArchiveEntry{'maven:web/pom.xml', 'web'},
		ArchiveEntry{'gradle::web', 'web'}, ArchiveEntry{'gradle::', ''},
		ArchiveEntry{'gradle:["builds/site",":app"]', 'builds/site/app'}] {
		c.extras.params['artifact'] = pair.name.clone()
		assert artifact_module_dir(&root, &c) == joined(&root, &pair.text)
	}
	c.cwd = 'explicit'
	assert artifact_module_dir(&root, &c) == os.join_path(root, 'explicit')
}

fn prepared_opts(debug bool, options &string, catalina_opts ?string) string {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	mut c := directory_config(&root)
	c.extras.params['tomcatDebug'] = debug.str()
	c.extras.params['vmOptions'] = options.clone()
	if opts := catalina_opts { c.env['CATALINA_OPTS'] = opts.clone() }
	prepare(&root, os.join_path(root, 'cache'), mut c) or { panic(err) }
	return c.env['CATALINA_OPTS'].clone()
}

fn test_prepares_isolated_base_and_jdwp_only_for_run() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	check_prepared_paths(&root)
}

fn test_starts_the_attach_listener_right_before_the_debug_agent() {
	opts := prepared_opts(true, '-Xmx256m'.to_owned(), none)
	assert opts.contains(' -XX:+StartAttachListener -agentlib:jdwp=transport=dt_socket') == !native_windows()
	assert !prepared_opts(false, '-Xmx256m'.to_owned(), none).contains('StartAttachListener')
}

fn test_no_attach_listener_for_windows() {
	assert wants_attach_listener(' -Xmx256m'.to_owned(), false)
	assert !wants_attach_listener(' -Xmx256m'.to_owned(), true)
	assert !wants_attach_listener(' -XX:+DisableAttachMechanism'.to_owned(), false)
}

fn test_keeps_user_attach_opt_out() {
	for vm in ['-XX:+DisableAttachMechanism', '-XX:+StartAttachListener', '-XX:-StartAttachListener'] {
		opts := prepared_opts(true, &vm, none)
		assert opts.count('StartAttachListener') == vm.count('StartAttachListener')
		assert opts.contains('-agentlib:jdwp=')
	}
	opts := prepared_opts(true, ''.to_owned(), '-XX:+DisableAttachMechanism')
	assert !opts.contains('StartAttachListener') && opts.contains('-agentlib:jdwp=')
}

fn test_prepares_plain_windows_paths_from_verbatim_root() {
	$if windows {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		verbatim := '\\\\?\\' + os.real_path(root)
		check_prepared_paths(&verbatim)
	}
}

fn test_requires_existing_optional_connectors_and_keeps_http_separate_from_tls() {
	xml := "<Server><Connector port='8443' SSLEnabled='true'/><Connector port='9443' SSLEnabled='true'/><Connector port='8080'/></Server>"
	http, https, ajp, shutdown := read_server_xml_ports(&xml)
	assert http == ?u16(8080) && https == ?u16(8443) && ajp == none && shutdown == none
	patched := patch_server_xml_with_ports(&xml, TomcatPorts{ http: 18080, https: 18443, shutdown: 18005 }, 'secret'.to_owned())!
	assert patched.contains('port="18080"') && patched.contains('port="18443"')
	plain := "<Server><Connector port='8080'/></Server>"
	for ports in [TomcatPorts{ http: 8080, https: 8443, shutdown: 8005 },
		TomcatPorts{ http: 8080, ajp: 8009, shutdown: 8005 }] {
		patch_server_xml_with_ports(&plain, ports, 'secret'.to_owned()) or {
			assert err.msg().contains(if ports.https != none { 'HTTPS' } else { 'AJP' })
			continue
		}
		assert false
	}
}

fn check_prepared_paths(root &string) {
	home := make_home(root, 'Tomcat Home')
	os.mkdir_all(os.join_path(*root, 'WebRoot')) or { panic(err) }
	server := os.read_file(os.join_path(home, 'conf/server.xml')) or { panic(err) }
	mut c := config()
	c.extras.params = {
		'tomcatHome':     'Tomcat Home'
		'deployment':     'directory'
		'deploymentPath': 'WebRoot'
		'contextPath':    '/app'
		'tomcatDebug':    'true'
		'vmOptions':      '-Xmx256m'
	}
	c.env['JAVA_HOME'] = '/jdk with spaces'
	cache := os.join_path(*root, 'cache')
	prepare(root, &cache, mut c) or { panic(err) }
	assert os.read_file(os.join_path(home, 'conf/server.xml')) or { panic(err) } == server
	base := c.env['CATALINA_BASE'].clone()
	context := os.join_path(base, 'conf/Catalina/localhost/app.xml')
	doc := os.real_path(os.join_path(*root, 'WebRoot'))
	assert os.read_file(context) or { panic(err) } == context_xml(&doc, false)
	assert c.env['CATALINA_HOME'] == os.real_path(home)
	assert base == os.real_path(base_dir(&cache, &c.id))
	assert c.env['CATALINA_OPTS'].contains('suspend=n,address=127.0.0.1:0') && c.env['CATALINA_OPTS'].contains('-Xmx256m')
	assert c.env['CATALINA_OPTS'].contains(' -XX:+StartAttachListener -agentlib:jdwp=') == !native_windows()
	assert c.env['JRE_HOME'] == '/jdk with spaces'
	stop := c.extras.stop_command or { panic('missing shutdown command') }
	assert stop.contains('stop') && stop.contains(if native_windows() {
		'catalina.bat'
	} else {
		'catalina.sh'
	})
	os.mkdir_all(os.join_path(*root, 'JDK Home')) or { panic(err) }
	c.extras.params['jre'] = 'JDK Home'
	prepare(root, &cache, mut c) or { panic(err) }
	for key in ['JAVA_HOME', 'JRE_HOME'] {
		assert c.env[key] == os.real_path(os.join_path(*root, 'JDK Home'))
	}
	assert !c.command.contains(r'\\?\')
	for arg in c.args {
		assert !arg.contains(r'\\?\')
	}
	for _, value in c.env {
		assert !value.contains(r'\\?\')
	}
	c.env.delete('CATALINA_OPTS')
	c.extras.params['tomcatLibraries'] = r'C:\Tomcat\lib\servlet-api.jar;D:\extra lib\extra.jar'
	c.extras.params['startupEnvDebug'] = 'EMPTY=\nJAVA_OPTS=-Dmode=debug'
	prepare(root, &cache, mut c) or { panic(err) }
	assert c.env['CLASSPATH'] == [r'C:\Tomcat\lib\servlet-api.jar', r'D:\extra lib\extra.jar'].join(if native_windows() {
		';'
	} else {
		':'
	})
	assert c.env['EMPTY'] == '' && c.env['JAVA_OPTS'] == '-Dmode=debug'
	assert c.env['CATALINA_OPTS'].count('-agentlib:jdwp') == 1
}

fn test_supports_idea_custom_base_ports_context_descriptor_and_instance_webapps() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	home := make_home(&root, 'Tomcat Home')
	server := "<Server><Service><Connector port='8080'/><Connector port='8443' SSLEnabled='true'/><Connector port='8009' protocol='AJP/1.3'/><Engine name='Old'><Host name='other'/></Engine></Service></Server>"
	write(os.join_path(home, 'conf/server.xml'), server.clone())
	write(os.join_path(home, 'webapps/manager/index.html'), 'manager')
	write(os.join_path(root, 'custom-context.xml'), '<Context privileged="true"><Parameter name="env" value="dev"/></Context>')
	os.mkdir_all(os.join_path(root, 'WebRoot'))!
	mut c := config()
	c.extras.params = {
		'tomcatHome':        'Tomcat Home'
		'tomcatBase':        'custom-base'
		'deployment':        'directory'
		'deploymentPath':    'WebRoot'
		'contextPath':       '/app'
		'contextDescriptor': 'custom-context.xml'
		'httpPort':          '18080'
		'httpsPort':         '18443'
		'ajpPort':           '18009'
		'shutdownPort':      '18005'
		'jmxPort':           '11099'
		'deployTomcatApps':  'true'
		'preserveSessions':  'false'
	}
	source := os.join_path(root, 'custom-base')
	copy_tree(os.join_path(home, 'conf'), os.join_path(source, 'conf'))!
	copy_tree(os.join_path(home, 'webapps'), os.join_path(source, 'webapps'))!
	cache := os.join_path(root, 'cache')
	prepare(&root, &cache, mut c)!
	base := c.env['CATALINA_BASE'].clone()
	assert base == os.real_path(base_dir(&cache, &c.id))
	patched := os.read_file(os.join_path(base, 'conf/server.xml'))!
	for port in ['18005', '18080', '18443', '18009'] {
		assert patched.contains('port="${port}"')
	}
	assert patched.contains('redirectPort="18443"') && os.is_file(os.join_path(base, 'webapps/manager/index.html'))
	ctx := os.read_file(os.join_path(base, 'conf/Catalina/localhost/app.xml'))!
	assert ctx.contains('privileged="true"') && ctx.contains('<Parameter name="env" value="dev"/>')
	assert c.env['CATALINA_OPTS'].contains('-Dcom.sun.management.jmxremote.port=11099')
}

fn hash_tree(dir &string, mut bytes []u8) {
	mut entries := os.ls(*dir) or { panic(err) }
	entries.sort()
	for name in entries {
		path := os.join_path(*dir, name)
		bytes << name.bytes()
		bytes << u8(0)
		if os.is_dir(path) && !os.is_link(path) {
			bytes << u8(1)
			hash_tree(&path, mut bytes)
		} else {
			bytes << u8(2)
			bytes << os.read_bytes(path) or { panic(err) }
		}
	}
}

fn tree_hash(root &string) string {
	mut bytes := []u8{}
	hash_tree(root, mut bytes)
	return sha256.hexhash(bytes.bytestr())
}

fn test_recreates_owned_runtime_from_read_only_sources_with_optional_instance_apps() {
	for custom in [false, true] {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		home := make_home(&root, 'Tomcat Home')
		source := if custom { os.join_path(root, 'custom-base') } else { home.clone() }
		if custom { copy_tree(os.join_path(home, 'conf'), os.join_path(source, 'conf'))! }
		for host in ['localhost', 'other-host'] {
			write(os.join_path(source, 'conf/Catalina', host, 'existing.xml'), "<Context reloadable='false'/>")
		}
		write(os.join_path(source, 'webapps/instance-app/index.html'), 'instance')
		write(os.join_path(source, 'conf/source.properties'), 'from=source')
		if custom {
			write(os.join_path(home, 'webapps/home-only/index.html'), 'home')
			text := os.read_file(os.join_path(source, 'conf/server.xml'))!
			write(os.join_path(source, 'conf/server.xml'), text.replace('<Server ', '<Server source="custom" '))
		}
		before_home := tree_hash(&home)
		before_source := tree_hash(&source)
		cache := os.join_path(root, 'cache')
		mut c := config()
		c.extras.params = {
			'tomcatHome':    'Tomcat Home'
			'artifact':      'maven:pom.xml'
			'contextPath':   '/app'
			'httpPort':      '18080'
			'startupEnvRun': 'CATALINA_BASE=${source}\nCATALINA_HOME=wrong'
		}
		if custom { c.extras.params['tomcatBase'] = 'custom-base' }
		base := effective_base_dir(&root, &cache, &c)!
		war := os.join_path(root, 'app.war')
		archive(&war, [ArchiveEntry{'WEB-INF/web.xml', '<web-app/>'},
			ArchiveEntry{'index.html', 'app'}])
		write(os.join_path(base, 'artifact-path.txt'), war.clone())
		write(os.join_path(base, 'artifact-id.txt'), 'maven:pom.xml')
		for deploy in [true, false, true] {
			write(os.join_path(base, 'work/stale'), 'old runtime')
			c.extras.params['deployTomcatApps'] = deploy.str()
			prepare(&root, &cache, mut c)!
			assert c.env['CATALINA_BASE'] == base && c.env['CATALINA_HOME'] == os.real_path(home)
			assert !os.exists(os.join_path(base, 'work/stale'))
			for dir in ['logs', 'temp', 'work'] {
				assert os.is_dir(os.join_path(base, dir))
			}
			assert os.read_file(os.join_path(base, 'conf/source.properties'))! == 'from=source'
			server := os.read_file(os.join_path(base, 'conf/server.xml'))!
			assert server.contains('port="18080"') && server.contains('source="custom"') == custom
			assert os.exists(os.join_path(base, 'webapps/instance-app/index.html')) == deploy
			assert !os.exists(os.join_path(base, 'webapps/home-only'))
			for host in ['localhost', 'other-host'] {
				assert os.exists(os.join_path(base, 'conf/Catalina', host, 'existing.xml')) == deploy
			}
			assert os.is_file(os.join_path(base, 'conf/Catalina/localhost/app.xml')) && os.is_file(os.join_path(base, 'deployment/WEB-INF/web.xml'))
			update(&root, &cache, &c, 'redeploy'.to_owned())!
			assert tree_hash(&home) == before_home && tree_hash(&source) == before_source
		}
	}
}

fn test_rejects_runtime_overlapping_either_source_before_any_write() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	make_home(&root, 'Tomcat Home')
	cache := os.join_path(root, 'cache')
	mut c := config()
	c.extras.params['tomcatHome'] = 'Tomcat Home'
	base := base_dir(&cache, &c.id)
	for source in [base.clone(), os.join_path(base, 'nested'), cache.clone()] {
		for key in ['tomcatHome', 'tomcatBase'] {
			mut altered := c.clone()
			altered.extras.params[key] = source.clone()
			before := tree_hash(&root)
			effective_base_dir(&root, &cache, &altered) or { assert err.msg().contains('must not overlap') }
			if _ := prepare(&root, &cache, mut altered) {
				assert false
			}
			if _ := update(&root, &cache, &altered, 'redeploy'.to_owned()) {
				assert false
			}
			assert tree_hash(&root) == before
		}
	}
}

fn test_rejects_runtime_overlaps_through_symlink_aliases() {
	$if !windows {
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		home := make_home(&root, 'Tomcat Home')
		alias := os.join_path(root, 'alias')
		os.symlink(home, alias)!
		mut c := config()
		c.extras.params['tomcatHome'] = 'Tomcat Home'
		before := tree_hash(&home)
		if _ := effective_base_dir(&root, os.join_path(alias, 'missing-cache'), &c) {
			assert false
		}
		if _ := prepare(&root, os.join_path(alias, 'missing-cache'), mut c) {
			assert false
		}
		cache := os.join_path(root, 'cache')
		base := base_dir(&cache, &c.id)
		os.mkdir_all(os.dir(base))!
		os.symlink(home, base)!
		if _ := effective_base_dir(&root, &cache, &c) {
			assert false
		}
		if _ := prepare(&root, &cache, mut c) {
			assert false
		}
		if _ := update(&root, &cache, &c, 'resources'.to_owned()) {
			assert false
		}
		assert tree_hash(&home) == before
		os.rm(base)!
		os.mkdir_all(base)!
		source_alias := os.join_path(root, 'base-alias')
		os.symlink(base, source_alias)!
		c.extras.params['tomcatBase'] = source_alias.clone()
		if _ := effective_base_dir(&root, &cache, &c) {
			assert false
		}
	}
}

fn test_imports_idea_app_servers_detects_tomee_reads_server_xml_ports_and_patches_catalina_properties() {
	xml := '<application><component name="AppserversManager"><ServerDK NAME="Tomcat 9"><option name="SOURCE_INTEGRATION_NAME" value="Tomcat Server"/><DATA><option name="CATALINA_HOME" value="\$USER_HOME\$/tomcat9"/><option name="CATALINA_BASE" value=""/></DATA></ServerDK><ServerDK NAME="Tomcat10"><option name="INTEGRATION_ID" value="Tomcat Server"/><DATA><option name="CATALINA_HOME" value="\$USER_HOME\$/tomcat10"/><option name="CATALINA_BASE" value="\$USER_HOME\$/base10"/></DATA></ServerDK><LibraryTable><library name="Tomcat10"><CLASSES><root url="jar://\$USER_HOME\$/tomcat10/lib/jsp-api.jar!/"/><root url="jar://\$USER_HOME\$/tomcat10/lib/servlet-api.jar!/"/></CLASSES></library></LibraryTable></component></application>'
	servers := parse_idea_app_servers(&xml, '/Users/demo'.to_owned())
	assert servers.len == 2 && servers[0].name == 'Tomcat 9' && servers[0].home == '/Users/demo/tomcat9' && servers[0].base == none
	assert servers[1].name == 'Tomcat10' && servers[1].home == '/Users/demo/tomcat10' && servers[1].base == ?string('/Users/demo/base10')
	assert servers[1].libraries == ['/Users/demo/tomcat10/lib/jsp-api.jar',
		'/Users/demo/tomcat10/lib/servlet-api.jar']
	server := "<Server port='8005'><Service><Connector port='8080' protocol='HTTP/1.1'/><Connector port='8443' SSLEnabled='true'/><Connector port='8009' protocol='AJP/1.3'/></Service></Server>"
	http, https, ajp, shutdown := read_server_xml_ports(&server)
	assert http == ?u16(8080) && https == ?u16(8443) && ajp == ?u16(8009) && shutdown == ?u16(8005)
	props := patch_catalina_properties('package.access=sun.\ncommon.loader="\${catalina.base}/lib","\${catalina.home}/lib/*.jar"\n'.to_owned(), &['/opt/extra/driver.jar'])
	assert props.contains('common.loader="\${catalina.base}/lib","\${catalina.home}/lib/*.jar","/opt/extra/driver.jar"')
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	home := make_home(&root, 'tomee')
	write(os.join_path(home, 'lib/tomee-catalina-9.1.2.jar'), '')
	write(os.join_path(home, 'conf/server.xml'), server.clone())
	info := validate_home(&home)!
	assert info.tomee && info.http_port == ?u16(8080) && info.https_port == ?u16(8443) && info.ajp_port == ?u16(8009) && info.shutdown_port == ?u16(8005)
}

fn test_splits_extra_deployments_into_configs_with_their_own_state() {
	mut c := config()
	c.cwd = 'web'
	c.extras.params = {
		'deployment':        'artifact'
		'artifact':          'maven:web/pom.xml'
		'contextPath':       '/web'
		'contextDescriptor': 'web/context.xml'
		'extraDeployments':  '[{"deployment":"artifact","artifact":"maven:service/pom.xml","artifactName":"service","contextPath":"/service","module":"service"},{"deployment":"directory","deploymentPath":"static"}]'
	}
	configs := deployment_configs(&c)!
	assert configs.len == 3 && configs[0] == c
	base := os.join_path(os.temp_dir(), 'base')
	assert state_dir(&base, &configs[0]) == base
	assert configs[1].extras.params['artifact'] == 'maven:service/pom.xml' && configs[1].extras.params['contextPath'] == '/service'
	assert 'contextDescriptor' !in configs[1].extras.params && 'extraDeployments' !in configs[1].extras.params
	assert configs[1].cwd == ?string('service') && state_dir(&base, &configs[1]) == os.join_path(base, 'deployments/1')
	assert configs[2].extras.params['deployment'] == 'directory' && configs[2].extras.params['deploymentPath'] == 'static'
	assert 'artifact' !in configs[2].extras.params && configs[2].cwd == none
	assert state_dir(&base, &configs[2]) == os.join_path(base, 'deployments/2')
	for bad in ['not json', '{}', '[null]', '[{"module":123}]', '[{"module":null,"module":"web"}]'] {
		c.extras.params['extraDeployments'] = bad.clone()
		if _ := deployment_configs(&c) {
			assert false, bad
		}
	}
}

fn test_deploys_every_deployment_with_its_own_context() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	make_home(&root, 'Tomcat Home')
	os.mkdir_all(os.join_path(root, 'WebRoot'))!
	os.mkdir_all(os.join_path(root, 'Admin'))!
	war := os.join_path(root, 'service/target/service.war')
	archive(&war, [ArchiveEntry{'WEB-INF/web.xml', '<web-app/>'}])
	mut c := config()
	c.extras.params = {
		'tomcatHome':       'Tomcat Home'
		'deployment':       'directory'
		'deploymentPath':   'WebRoot'
		'contextPath':      '/'
		'extraDeployments': '[{"deployment":"artifact","artifact":"maven:service/pom.xml","artifactName":"service","module":"service"},{"deployment":"directory","deploymentPath":"Admin","contextPath":"/admin"}]'
	}
	cache := os.join_path(root, 'cache')
	base := base_dir(&cache, &c.id)
	write(os.join_path(base, 'deployments/1/artifact-id.txt'), 'maven:service/pom.xml')
	write(os.join_path(base, 'deployments/1/artifact-path.txt'), war.clone())
	prepare(&root, &cache, mut c)!
	contexts := os.join_path(base, 'conf/Catalina/localhost')
	assert os.read_file(os.join_path(contexts, 'ROOT.xml'))!.contains('WebRoot')
	service := os.join_path(base, 'deployments/1/deployment')
	assert os.read_file(os.join_path(contexts, 'service.xml'))!.contains('docBase="${escape(&service)}"')
	assert os.is_file(os.join_path(service, 'WEB-INF/web.xml')) && os.is_file(os.join_path(base, 'deployments/1/artifact-path.txt'))
	assert os.read_file(os.join_path(contexts, 'admin.xml'))!.contains('Admin')
	update(&root, &cache, &c, 'redeploy'.to_owned())!
	c.extras.params['extraDeployments'] = '[{"deployment":"directory","deploymentPath":"Admin","contextPath":"/"}]'
	prepare(&root, &cache, mut c) or {
		assert err.msg().contains('Two deployments use the application context /')
		return
	}
	assert false
}

fn test_unicode_context_paths_and_strict_port_bounds() {
	assert context_name('/应用/é_42'.to_owned())! == '应用#é_42'
	assert context_name('/ͅ'.to_owned())! == 'ͅ' // Rust Alphabetic includes U+0345, beyond Unicode category L.
	if _ := context_name('/😀'.to_owned()) {
		assert false
	}
	for bad in ['0', '65536', '-1', '1x'] {
		params := {
			'port': bad.clone()
		}
		if _ := parse_optional_port(&params, 'port', 'Port') {
			assert false, bad
		}
	}
	assert parse_optional_port(&{
		'port': ' 65535 '
	}, 'port', 'Port')!.value == ?u16(65535)
}

fn test_same_second_source_change_invalidates_artifact() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	source := os.join_path(root, 'src/main/java/Main.java')
	write(source.clone(), 'class Main {}')
	war := os.join_path(root, 'target/web.war')
	archive(&war, [ArchiveEntry{'index.jsp', 'one'}])
	c := config()
	base := os.join_path(root, 'base')
	assert artifact_is_current(&root, &base, &c, &[]string{})
	time.sleep(2 * time.millisecond)
	write(source.clone(), 'class Main { int x; }')
	assert !artifact_is_current(&root, &base, &c, &[]string{})
	$if !windows {
		os.rmdir_all(os.join_path(root, 'src'))!
		os.utime(war.clone(), -10, -10)!
		assert artifact_is_current(&root, &base, &c, &[]string{})
	}
}

fn test_custom_scripts_environment_precedence_and_descriptor_errors() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	mut c := directory_config(&root)
	c.extras.params['useDefaultStartup'] = 'false'
	c.extras.params['startupScript'] = "start's script.sh"
	c.extras.params['useDefaultShutdown'] = 'false'
	c.extras.params['shutdownScript'] = "stop's script.sh"
	c.extras.params['startupEnv'] = 'CUSTOM=hello=world\nCATALINA_BASE=unsafe\nCATALINA_HOME=unsafe'
	cache := os.join_path(root, 'cache')
	prepare(&root, &cache, mut c)!
	assert c.env['CUSTOM'] == 'hello=world' && c.env['CATALINA_BASE'] != 'unsafe' && c.env['CATALINA_HOME'] != 'unsafe'
	assert c.extras.stop_command or { '' }.contains(if native_windows() {
		"stop's script.sh"
	} else {
		"stop'\\''s script.sh"
	})
	c.extras.params['contextDescriptor'] = 'missing.xml'
	prepare(&root, &cache, mut c) or {
		assert err.msg().contains('Cannot read context descriptor')
		return
	}
	assert false
}

fn test_canonical_path_propagates_non_directory_and_dangling_link_errors() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	write(os.join_path(root, 'file'), 'contents')
	if _ := canonical_path(os.join_path(root, 'file', 'missing')) {
		assert false
	}
	assert canonical_path(os.join_path(root, 'absent', 'leaf'))! == os.join_path(root, 'absent', 'leaf')
	$if !windows {
		link := os.join_path(root, 'dangling')
		os.symlink(os.join_path(root, 'absent'), link)!
		if _ := canonical_path(&link) {
			assert false
		}
		if _ := canonical_path(os.join_path(link, 'leaf')) {
			assert false
		}
		actual := os.join_path(root, 'actual', 'nested')
		os.mkdir_all(actual)!
		alias := os.join_path(root, 'alias')
		os.symlink(actual, alias)!
		assert canonical_path(joined(&alias, '../missing'.to_owned()))! == os.join_path(root, 'actual', 'missing')
	}
}

fn test_reads_zip64_archives_and_rejects_embedded_nul_names() {
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	zip64 := os.join_path(@VMODROOT, 'tomcatrun/fixtures/zip64.war')
	explode(&zip64, &root, false)!
	assert os.read_file(os.join_path(root, 'index.jsp'))! == 'zip64 deployment'
	descriptor := deployed_context_xml(&zip64, true)
	assert descriptor.contains('privileged="true"')
	assert descriptor.contains('<Resource name="zip64"/>')
	assert descriptor.contains('reloadable="true"')
	invalid_name := os.join_path(@VMODROOT, 'tomcatrun/fixtures/nul_name.war')
	if _ := explode(&invalid_name, &root, false) {
		assert false
	}
	assert !os.exists(os.join_path(root, 'bad'))
}

fn test_canonical_path_propagates_permission_errors() {
	$if !windows {
		if os.getuid() == 0 { return }
		root := temp_root()
		defer { os.rmdir_all(root) or {} }
		blocked := os.join_path(root, 'blocked')
		os.mkdir_all(blocked)!
		os.chmod(blocked, 0)!
		defer { os.chmod(blocked, 0o700) or {} }
		if _ := canonical_path(os.join_path(blocked, 'leaf')) {
			assert false
		}
	}
}

fn test_archive_paths_follow_windows_components_on_every_host() {
	for name in [r'WEB-INF\lib\driver.jar', 'WEB-INF/lib/driver.jar'] {
		assert archive_path(&name)! == os.join_path('WEB-INF', 'lib', 'driver.jar')
		assert skip_resource(archive_path(&name)!)
	}
	for name in [r'..\escape', r'a\..\..\escape', 'b/c:x', 'b/C:/y', '/c:..', r'\\?\C:\../b',
		r'\\?\C:\a/../../b', r'\\?\UNC\server\share\../b', r'\\?\C:\a\..\../b'] {
		if _ := archive_path(&name) {
			assert false, name
		}
	}
	for name in ['c:x', '/c:x', './c:x', 'a/../c:x', '/c:d:x'] {
		assert archive_path(&name)! == 'x'
	}
	assert archive_path('/c:'.to_owned())! == ''
	assert archive_path('/absolute.txt'.to_owned())! == 'absolute.txt'
	for name in [r'\\?\C:\foo\bar.txt', r'\\?\UNC\server\share\foo\bar.txt', r'\\.\C:\foo\bar.txt',
		r'\\server\share\foo\bar.txt', '//server/share/foo/bar.txt', '//?/C:/foo/bar.txt'] {
		assert archive_path(&name)! == os.join_path('foo', 'bar.txt')
	}
	for name in ['CON', 'con.txt', 'CONIN$', 'CONOUT$.dat', 'CLOCK$.txt', 'COM¹.dat', 'COM1 .dat',
		'bad.', 'bad ', 'bad:stream', 'bad?name', 'bad\x7fname', '😀'.repeat(128)] {
		assert windows_invalid_archive_component(&name), name
	}
	assert !windows_invalid_archive_component('normal.txt'.to_owned())
	assert !windows_invalid_archive_component('😀'.repeat(127))
	root := temp_root()
	defer { os.rmdir_all(root) or {} }
	war := os.join_path(root, 'backslash.war')
	dest := os.join_path(root, 'out')
	archive(&war, [ArchiveEntry{r'WEB-INF\lib\driver.jar', 'original'},
		ArchiveEntry{r'WEB-INF\classes\Main.class', 'original'}, ArchiveEntry{'index.jsp', 'old'}])
	explode(&war, &dest, false)!
	archive(&war, [ArchiveEntry{r'WEB-INF\lib\driver.jar', 'updated'},
		ArchiveEntry{r'WEB-INF\classes\Main.class', 'updated'}, ArchiveEntry{'index.jsp', 'new'}])
	explode(&war, &dest, true)!
	assert os.read_file(os.join_path(dest, 'WEB-INF/lib/driver.jar'))! == 'original'
	assert os.read_file(os.join_path(dest, 'WEB-INF/classes/Main.class'))! == 'original'
	assert os.read_file(os.join_path(dest, 'index.jsp'))! == 'new'
}
