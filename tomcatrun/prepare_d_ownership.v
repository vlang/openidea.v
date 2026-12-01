module tomcatrun

import os
import strconv
import time

pub fn script_command(home &string, windows bool, verb &string) (string, []string) {
	if windows { return '"${os.join_path(*home, 'bin/catalina.bat')}" ${*verb}', []string{} }
	return 'sh', [os.join_path(*home, 'bin/catalina.sh'), verb.clone()]
}

fn wants_attach_listener(opts &string, windows bool) bool {
	return !windows && !opts.contains('StartAttachListener') && !opts.contains('DisableAttachMechanism')
}

fn parse_optional_port(params &map[string]string, key string, label string) !OptionalPort {
	raw := params[key] or { return OptionalPort{} }
	trimmed := raw.trim_space()
	if trimmed == '' { return OptionalPort{} }
	value := port_value(&trimmed) or { return invalid('${label} must be between 1 and 65535') }
	return OptionalPort{ value: value }
}

pub fn patch_catalina_properties(props &string, extra_jars &[]string) string {
	if extra_jars.len == 0 { return props.clone() }
	mut suffix := ''
	for path in extra_jars { suffix += ',"' + path.replace('\\', '/') + '"' }
	mut patched := false
	mut lines := []string{}
	for line in props.split_into_lines() {
		if line.trim_left(' \t\r\n').starts_with('common.loader=') && !line.ends_with('\\') {
			patched = true
			lines << line + suffix
		} else {
			lines << line.clone()
		}
	}
	if !patched {
		lines << 'common.loader="\${catalina.base}/lib","\${catalina.base}/lib/*.jar","\${catalina.home}/lib","\${catalina.home}/lib/*.jar"' + suffix
	}
	return lines.join('\n') + '\n'
}

struct ArtifactRecord {
	path  string
	bytes []u8
}

fn shell_quoted(path &string) string { return "'" + path.replace("'", "'\\''") + "'" }

fn native_windows() bool {
	$if windows {
		return true
	}
	return false
}

pub fn prepare(root &string, cache &string, mut config RunConfig) ! {
	mut classpath := ''
	mut startup := ''
	mut start_script := ''
	mut stop_script := ''
	home_value := config.extras.params['tomcatHome'] or { return invalid('Choose a Tomcat installation directory') }
	home := canonical_existing(joined(root, &home_value))!
	validate_home(&home)!
	base := effective_base_dir(root, cache, &config)!
	source := source_base_dir(root, &config)!
	raw_port := config.extras.params['httpPort'] or { '8080' }
	port_number := strconv.parse_uint(raw_port, 10, 16) or { return invalid(err.msg()) }
	if raw_port != raw_port.trim_space() { return invalid('invalid digit found in string') }
	if port_number == 0 { return invalid('HTTP port must be between 1 and 65535') }
	port := u16(port_number)
	https := parse_optional_port(&config.extras.params, 'httpsPort', 'HTTPS port')!
	ajp := parse_optional_port(&config.extras.params, 'ajpPort', 'AJP port')!
	shutdown_value := parse_optional_port(&config.extras.params, 'shutdownPort', 'Shutdown port')!
	jmx_value := parse_optional_port(&config.extras.params, 'jmxPort', 'JMX port')!
	shutdown := shutdown_value.value or { free_port()! }
	jmx := jmx_value.value or { free_port()! }
	secret := 'OPENIDEA_${os.getpid()}_${time.now().unix_nano()}'
	xml := read_text(os.join_path(source, 'conf/server.xml'))!
	server := patch_server_xml_with_ports(&xml, TomcatPorts{ http: port, https: https.value, ajp: ajp.value, shutdown: shutdown }, &secret)!
	deployments := deployment_configs(&config)!
	mut metadata := []ArtifactRecord{}
	for deployment_config in deployments {
		dir := state_dir(&base, &deployment_config)
		for name in artifact_records {
			path := os.join_path(dir, name)
			if bytes := os.read_bytes(path) {
				metadata << ArtifactRecord{ path: path.clone(), bytes: bytes.clone() }
			}
		}
	}
	if os.exists(base) { os.rmdir_all(base)! }
	os.mkdir_all(base)!
	for record in metadata {
		os.mkdir_all(os.dir(record.path))!
		os.write_file_array(record.path, record.bytes)!
	}
	copy_tree(os.join_path(source, 'conf'), os.join_path(base, 'conf'))!
	deploy_apps := config.extras.params['deployTomcatApps'] == 'true'
	hosts := os.join_path(base, 'conf/Catalina')
	if !deploy_apps && os.is_dir(hosts) {
		for host in os.ls(hosts)! {
			dir := os.join_path(hosts, host)
			if os.is_dir(dir) && !os.is_link(dir) {
				for name in os.ls(dir)! {
					if os.file_ext(name).to_lower() == '.xml' { os.rm(os.join_path(dir, name))! }
				}
			}
		}
	}
	for dir in ['logs', 'temp', 'work', 'webapps', 'conf/Catalina/localhost'] {
		os.mkdir_all(os.join_path(base, dir))!
	}
	if deploy_apps && os.is_dir(os.join_path(source, 'webapps')) {
		copy_tree(os.join_path(source, 'webapps'), os.join_path(base, 'webapps'))!
	}
	contexts := os.join_path(base, 'conf/Catalina/localhost')
	os.write_file(os.join_path(base, 'conf/server.xml'), server)!
	debug := config.extras.params['tomcatDebug'] == 'true'
	mut deployed := map[string]bool{}
	for deployment_config in deployments {
		doc := deployment(root, state_dir(&base, &deployment_config), &deployment_config, false)!
		path := effective_context(&deployment_config, &doc)
		context := context_name(&path)!
		if context in deployed {
			return invalid('Two deployments use the application context ${path}')
		}
		deployed[context.clone()] = true
		mut custom := ?string(none)
		if descriptor := deployment_config.extras.params['contextDescriptor'] {
			if descriptor.trim_space() != '' { custom = joined(root, descriptor.trim_space()) }
		}
		content := deployed_context_xml_with_descriptor(&doc, custom, !debug)!
		os.write_file(os.join_path(contexts, context + '.xml'), content)!
	}
	jre_value := config.extras.params['jre'] or { '' }
	if jre_value.trim_space() != '' {
		jre := canonical_existing(joined(root, &jre_value))!
		config.env['JAVA_HOME'] = jre.clone()
		config.env['JRE_HOME'] = jre.clone()
	} else if 'JAVA_HOME' in config.env {
		config.env['JRE_HOME'] = config.env['JAVA_HOME'].clone()
	}
	vm := config.extras.params['vmOptions'] or { '' }
	mut opts := config.env['CATALINA_OPTS'] or { '' }
	opts += ' ${vm} -Dcom.sun.management.jmxremote.port=${jmx} -Dcom.sun.management.jmxremote.rmi.port=${jmx} -Dcom.sun.management.jmxremote.host=127.0.0.1 -Djava.rmi.server.hostname=127.0.0.1 -Dcom.sun.management.jmxremote.authenticate=false -Dcom.sun.management.jmxremote.ssl=false'
	if debug {
		if wants_attach_listener(&opts, native_windows()) { opts += ' -XX:+StartAttachListener' }
		debug_value := parse_optional_port(&config.extras.params, 'debugPort', 'Debug port')!
		debug_port := debug_value.value or { u16(0) }
		opts += ' -agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=127.0.0.1:${debug_port}'
	}
	config.env['CATALINA_OPTS'] = opts
	if libraries := config.extras.params['tomcatLibraries'] {
		if libraries.trim_space() != '' {
			mut items := []string{}
			for item in libraries.split(';') {
				if item.trim_space() != '' { items << item.trim_space() }
			}
			separator := if native_windows() { ';' } else { ':' }
			classpath = items.clone().join(separator)
			if classpath != '' { config.env['CLASSPATH'] = classpath.clone() }
			home_lib := os.join_path(home, 'lib')
			mut extra := []string{}
			for item in items { if !path_within(&item, &home_lib) { extra << item.clone() } }
			properties := os.join_path(base, 'conf/catalina.properties')
			if extra.len > 0 {
				if props := read_text(&properties) {
					os.write_file(properties, patch_catalina_properties(&props, &extra))!
				}
			}
		}
	}
	if config.extras.params['passEnvVars'] != 'false' {
		key := if debug { 'startupEnvDebug' } else { 'startupEnvRun' }
		startup = config.extras.params[key] or { config.extras.params['startupEnv'] or { '' } }
		for pair in startup.split('\n') {
			line := pair.trim_space()
			if at := line.index('=') {
				name := line[..at].trim_space()
				if name != '' { config.env[name] = line[at + 1..].clone() }
			}
		}
	}
	// These two owned-runtime variables take precedence over user startup overrides.
	config.env['CATALINA_HOME'] = home.clone()
	config.env['CATALINA_BASE'] = base.clone()
	start := config.extras.params['startupScript'] or { '' }
	if config.extras.params['useDefaultStartup'] == 'false' && start.trim_space() != '' {
		start_script = joined(root, start.trim_space())
		if native_windows() {
			config.command = '"${start_script}"'
			config.args = []string{}
		} else {
			config.command = 'sh'
			config.args = [start_script.clone()]
		}
	} else {
		command, args := script_command(&home, native_windows(), 'run'.to_owned())
		config.command = command
		config.args = args
	}
	stop := config.extras.params['shutdownScript'] or { '' }
	if config.extras.params['useDefaultShutdown'] == 'false' && stop.trim_space() != '' {
		stop_script = joined(root, stop.trim_space())
		config.extras.stop_command = if native_windows() {
			'"${stop_script}"'
		} else {
			'sh ' + shell_quoted(&stop_script)
		}
	} else if native_windows() {
		command, _ := script_command(&home, true, 'stop'.to_owned())
		config.extras.stop_command = command
	} else {
		config.extras.stop_command = 'sh ' + shell_quoted(os.join_path(home, 'bin/catalina.sh')) + ' stop'
	}
	config.extras.emulate_terminal = false
}

pub fn update(root &string, cache &string, config &RunConfig, mode &string) ! {
	if *mode !in ['resources', 'classes', 'redeploy'] {
		return invalid('Unknown Tomcat update operation')
	}
	base := effective_base_dir(root, cache, config)!
	for deployment_config in deployment_configs(config)! {
		doc := deployment(root, state_dir(&base, &deployment_config), &deployment_config, *mode == 'resources')!
		context := context_name(effective_context(&deployment_config, &doc))!
		file := os.join_path(base, 'conf/Catalina/localhost', context + '.xml')
		if !os.is_file(file) {
			return invalid('Start this Tomcat configuration before updating it')
		}
		if *mode == 'redeploy' {
			bytes := os.read_bytes(file)!
			os.write_file_array(file, bytes)!
		}
	}
}
