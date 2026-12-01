module tomcatrun

import encoding.utf8
import os

fn read_text(path &string) !string {
	text := os.read_file(*path)!
	if !utf8.validate_str(text.clone()) { return invalid('File is not valid UTF-8: ${*path}') }
	return text
}

fn archive_text(path &string, entry &string) !string {
	mut zip := open_zip(path)!
	defer { zip.drop() }
	zip.open_entry(entry)!
	bytes := zip.read_entry_bytes()!
	text := bytes.bytestr()
	if !utf8.validate_str(text.clone()) { return invalid('Archive entry is not valid UTF-8') }
	return text
}

pub fn is_tomee(home &string) bool {
	entries := os.ls(os.join_path(*home, 'lib')) or { return false }
	for name in entries {
		lower := name.to_lower()
		if lower.ends_with('.jar') && (lower.starts_with('tomee-') || lower.starts_with('openejb-core-')) {
			return true
		}
	}
	return false
}

pub fn discover_tomcat_libraries(home &string) []string {
	lib := os.join_path(*home, 'lib')
	mut out := []string{}
	for name in ['jsp-api.jar', 'servlet-api.jar'] {
		path := os.join_path(lib, name)
		if os.is_file(path) { out << path.clone() }
	}
	entries := os.ls(lib) or { return out }
	mut extras := []string{}
	for name in entries {
		path := os.join_path(lib, name)
		if os.is_file(path) && name.ends_with('-api.jar') && name !in ['jsp-api.jar', 'servlet-api.jar'] {
			extras << path.clone()
		}
	}
	extras.sort()
	out << extras
	return out
}

pub fn validate_home(home &string) !TomcatHome {
	jar := os.join_path(*home, 'lib/catalina.jar')
	if (!os.is_file(os.join_path(*home, 'bin/catalina.sh')) && !os.is_file(os.join_path(*home, 'bin/catalina.bat'))) || !os.is_file(jar) {
		return invalid('Tomcat home must contain bin/catalina.sh or bin/catalina.bat and lib/catalina.jar')
	}
	properties := archive_text(&jar, 'org/apache/catalina/util/ServerInfo.properties'.to_owned())!
	mut version := 'Apache Tomcat'
	for line in properties.split_into_lines() {
		if line.starts_with('server.info=') {
			version = line['server.info='.len..].trim_space()
			break
		}
	}
	libraries := discover_tomcat_libraries(home)
	tomee := is_tomee(home)
	xml := read_text(os.join_path(*home, 'conf/server.xml')) or { '' }
	http, https, ajp, shutdown := read_server_xml_ports(&xml)
	return TomcatHome{ version: version, libraries: libraries, tomee: tomee, http_port: http, https_port: https, ajp_port: ajp, shutdown_port: shutdown }
}

pub fn parse_idea_app_servers(raw &string, user_home &string) []IdeaTomcatServer {
	events := xml_events(raw, true) or { return []IdeaTomcatServer{} }
	mut servers := []IdeaTomcatServer{}
	mut libraries := map[string][]string{}
	mut name := ?string(none)
	mut integration := ?string(none)
	mut home := ?string(none)
	mut base := ?string(none)
	mut lib_name := ''
	mut has_library := false
	mut in_classes := false
	for e in events {
		if e.kind in [.start, .empty] {
			match e.name {
				'ServerDK' {
					name = e.attr('NAME')
					integration = none
					home = none
					base = none
				}
				'option' {
					if name != none {
						if n := e.attr('name') {
							if v := e.attr('value') {
								match n {
									'SOURCE_INTEGRATION_NAME', 'INTEGRATION_ID' {
										integration = v.clone()
									}
									'CATALINA_HOME' {
										if v.trim_space() != '' {
											home = v.trim_space().replace('\$USER_HOME\$', *user_home)
										}
									}
									'CATALINA_BASE' {
										if v.trim_space() != '' {
											base = v.trim_space().replace('\$USER_HOME\$', *user_home)
										}
									}
									else {}
								}
							}
						}
					}
				}
				'library' {
					lib_name = ''
					has_library = false
					if library := e.attr('name') {
						lib_name = library.clone()
						has_library = true
					}
				}
				'CLASSES' {
					if has_library { in_classes = true }
				}
				'root' {
					if in_classes {
						if has_library {
							if url := e.attr('url') {
								mut clean := url.clone()
								if clean.starts_with('jar://') {
									clean = clean[6..].clone()
								} else if clean.starts_with('file://') {
									clean = clean[7..].clone()
								}
								if clean.ends_with('!/') { clean = clean[..clean.len - 2].clone() }
								expanded := clean.replace('\$USER_HOME\$', *user_home)
								if expanded != '' {
									mut entries := library_values(&libraries, lib_name.clone())
									entries << expanded
									libraries[lib_name.clone()] = entries
								}
							}
						}
					}
				}
				else {}
			}
		} else if e.kind == .end {
			match e.name {
				'ServerDK' {
					kind := integration or { 'Tomcat' }
					if kind.contains('Tomcat') || kind.contains('TomEE') {
						if server_name := name {
							if server_home := home {
								copied_base := if server_base := base {
									?string(server_base.clone())
								} else {
									?string(none)
								}
								servers << IdeaTomcatServer{ name: server_name.clone(), home: server_home.clone(), base: copied_base }
							}
						}
					}
					name = none
					integration = none
					home = none
					base = none
				}
				'CLASSES' { in_classes = false }
				'library' {
					lib_name = ''
					has_library = false
					in_classes = false
				}
				else {}
			}
		}
	}
	for i in 0 .. servers.len {
		key := servers[i].name.clone()
		if key in libraries { servers[i].libraries = library_values(&libraries, key.clone()) }
		libraries.delete(key)
	}
	return servers
}

pub fn detect_installations() []TomcatInstallation {
	env := os.environ()
	return detect_installations_in(&env)
}

// Environment injection makes discovery deterministic without changing global state.
pub fn detect_installations_in(env &map[string]string) []TomcatInstallation {
	mut seen := map[string]bool{}
	mut found := []TomcatInstallation{}
	home_value := env['HOME'] or { env['USERPROFILE'] or { '' } }
	if home_value != '' {
		mut roots := [
			os.join_path(home_value, 'Library/Application Support/JetBrains'),
			os.join_path(home_value, '.config/JetBrains'),
		]
		if appdata := env['APPDATA'] { roots << os.join_path(appdata, 'JetBrains') }
		for root in roots {
			entries := os.ls(root) or { continue }
			mut dirs := []string{}
			for entry in entries {
				if entry.starts_with('IntelliJIdea') || entry.starts_with('IdeaIC') {
					dirs << os.join_path(root, entry)
				}
			}
			dirs.sort(a > b)
			for dir in dirs {
				xml := read_text(os.join_path(dir, 'options/javaeeAppServers.xml')) or { continue }
				for server in parse_idea_app_servers(&xml, &home_value) {
					canonical := canonical_existing(&server.home) or { continue }
					if canonical in seen { continue }
					seen[canonical.clone()] = true
					info := validate_home(&canonical) or { continue }
					mut base := ?string(none)
					if source_base := server.base {
						if resolved := canonical_existing(&source_base) {
							if resolved != canonical { base = resolved.clone() }
						}
					}
					mut name := ?string(none)
					if server.name.trim_space() != '' { name = server.name.clone() }
					libs := if server.libraries.len > 0 {
						server.libraries.clone()
					} else {
						info.libraries.clone()
					}
					found << TomcatInstallation{ path: canonical, version: info.version.clone(), libraries: libs, name: name, base: base, tomee: info.tomee }
				}
			}
		}
	}
	mut candidates := []string{}
	for key in ['CATALINA_HOME', 'TOMCAT_HOME'] {
		if value := env[key] {
			if value != '' { candidates << value.clone() }
		}
	}
	for root in ['/opt/homebrew/opt', '/usr/local/opt'] {
		for entry in os.ls(root) or { continue } {
			if entry.starts_with('tomcat') {
				candidates << os.join_path(root, entry, 'libexec')
				candidates << os.join_path(root, entry)
			}
		}
	}
	mut roots := ['/Library', '/opt', '/usr/share', '/usr/local',
		'C:/Program Files/Apache Software Foundation', 'C:/']
	if home_value != '' {
		for relative in ['Documents/tomcat', 'Documents', 'Downloads', 'Library', ''] {
			roots << joined(&home_value, &relative)
		}
	}
	for root in roots {
		for entry in os.ls(root) or { continue } {
			name := entry.to_lower()
			if name.starts_with('tomcat') || name.starts_with('apache-tomcat') || name.starts_with('apache-tomee') {
				candidates << os.join_path(root, entry)
				candidates << os.join_path(root, entry, 'libexec')
			}
		}
	}
	for candidate in candidates {
		canonical := canonical_existing(&candidate) or { continue }
		if canonical in seen { continue }
		seen[canonical.clone()] = true
		info := validate_home(&canonical) or { continue }
		found << TomcatInstallation{ path: canonical, version: info.version.clone(), libraries: info.libraries.clone(), tomee: info.tomee }
	}
	return found
}

fn app_context_xml(doc_base &string) ?string {
	if os.is_dir(*doc_base) {
		return read_text(os.join_path(*doc_base, 'META-INF/context.xml')) or { return none }
	}
	return archive_text(doc_base, 'META-INF/context.xml'.to_owned()) or { return none }
}

pub fn deployed_context_xml(doc_base &string, reload bool) string {
	app := app_context_xml(doc_base) or { return context_xml(doc_base, reload) }
	return merge_context_xml(&app, doc_base, reload) or { context_xml(doc_base, reload) }
}

pub fn deployed_context_xml_with_descriptor(doc_base &string, custom_descriptor ?string, reload bool) !string {
	custom := custom_descriptor or { return deployed_context_xml(doc_base, reload) }
	text := read_text(&custom) or { return invalid('Cannot read context descriptor ${custom}: ${err.msg()}') }
	return merge_context_xml(&text, doc_base, reload) or { return invalid('Invalid context descriptor ${custom}: ${err.msg()}') }
}

fn library_values(libraries &map[string][]string, key string) []string {
	values := libraries[key] or { return []string{} }
	return values.clone()
}
