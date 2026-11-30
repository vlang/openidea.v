module sdkapply

import os
import rand
import x.json2

fn jdk_setting(root string, value string, s &Settings) ?JdkSetting {
	path := setting_path(root, value) or { return none }
	parents := ancestors(path)
	for i in 0 .. int_min(parents.len, 3) {
		if jdk := s.services.jdk_at(parents[i]) {
			return JdkSetting{ path: path.clone(), jdk: jdk }
		}
	}
	return JdkSetting{ path: path.clone() }
}

pub fn project_jdk(root string, s &Settings) ?Jdk {
	if configured := jdk_setting(root, s.text('languages.java.jdk'), s) {
		if jdk := configured.jdk { return jdk.clone() }
		warn('project JDK ' + not_a_jdk(configured.path))
		return none
	}
	dir := s.services.pinned_install(root, .java) or { return none }
	return s.services.jdk_at(dir)
}

fn module_settings(root string, module_path string, s &Settings) json2.Any {
	modules := j_path(&s.values, 'projectStructure.modules') or { return json2.Any(json2.Null{}) }
	if modules is map[string]json2.Any {
		for key, value in modules { if join(root, key) == module_path { return j_clone(&value) } }
	}
	if modules is []json2.Any {
		for value in modules {
			if join(root, j_text(&value, 'path')) == module_path { return j_clone(&value) }
		}
	}
	return json2.Any(json2.Null{})
}

pub fn module_jdk(root string, module_path string, s &Settings) ?Jdk {
	cfg := module_settings(root, module_path, s)
	if configured := jdk_setting(root, j_text(&cfg, 'jdk'), s) {
		if jdk := configured.jdk { return jdk.clone() }
		warn('module JDK ' + not_a_jdk(configured.path))
		return none
	}
	return project_jdk(root, s)
}

pub fn effective_java_language_level(root string, module_path string, s &Settings) ?string {
	cfg := module_settings(root, module_path, s)
	if level := non_empty(j_text(&cfg, 'languageLevel')) { return level }
	return non_empty(s.text('languages.java.languageLevel'))
}

pub fn jdtls_jdk(root string, s &Settings) !OptionalJdk {
	configured := jdk_setting(root, s.text('languages.java.jdtlsJdk'), s) or { return OptionalJdk{} }
	if jdk := configured.jdk {
		s.services.validate_server_jdk(jdk.clone())!
		return OptionalJdk{ value: jdk.clone() }
	}
	return error('The language server JDK ${not_a_jdk(configured.path)} (Settings › Languages & Frameworks › Java).')
}

fn not_a_jdk(path string) string {
	if os.exists(path) { return '${path} is not a JDK home' }
	return '${path} does not exist; choose another JDK or clear the setting to detect one'
}

pub fn maven_jdk(root string, s &Settings, release ?u32) ?Jdk {
	if configured := jdk_setting(root, s.text('languages.java.maven.runnerJre'), s) {
		if jdk := configured.jdk { return jdk.clone() }
		warn('Maven runner JRE ' + not_a_jdk(configured.path))
		return none
	}
	if jdk := project_jdk(root, s) { return jdk }
	if major := release { return pick_jdk(s.services.installed_jdks(), major) }
	return none
}

fn pick_jdk(installed &[]Jdk, release u32) ?Jdk {
	mut above := -1
	mut newest := -1
	for i in 0 .. installed.len {
		if installed[i].major == release { return installed[i].clone() }
		if installed[i].major > release && (above < 0 || installed[i].major < installed[above].major) {
			above = i
		}
		if newest < 0 || installed[i].major > installed[newest].major { newest = i }
	}
	index := if above >= 0 { above } else { newest }
	if index < 0 { return none }
	return installed[index].clone()
}

pub fn maven_build_env(root string, s &Settings, release ?u32) map[string]string {
	mut env := map[string]string{}
	if jdk := maven_jdk(root, s, release) { env['JAVA_HOME'] = jdk.home.clone() }
	return env
}

fn gradle_run_jdk(release ?u32, configured ?Jdk, installed &[]Jdk, gradle ?Version) ?Jdk {
	if jdk := configured { return jdk.clone() }
	major := release or { return none }
	if version := gradle {
		mut compatible := []Jdk{}
		for i in 0 .. installed.len {
			if gradle_supports_java(version, installed[i].major) {
				compatible << installed[i].clone()
			}
		}
		return pick_jdk(compatible, major)
	}
	return pick_jdk(installed, major)
}

fn newest_gradle_jdk(gradle Version, installed &[]Jdk) ?Jdk {
	mut index := -1
	for i in 0 .. installed.len {
		if gradle_supports_java(gradle, installed[i].major) && (index < 0 || installed[i].major > installed[index].major) {
			index = i
		}
	}
	if index < 0 { return none }
	return installed[index].clone()
}

pub fn gradle_build_env(root string, build_dir string, command string, s &Settings, release ?u32) map[string]string {
	configured := project_jdk(root, s)
	installed := s.services.installed_jdks()
	mut wanted := release
	if wanted == none { wanted = s.services.project_java_version(build_dir) }
	mut env := map[string]string{}
	if jdk := gradle_run_jdk(wanted, configured, installed, gradle_distribution_version(build_dir, command)) {
		env['JAVA_HOME'] = jdk.home.clone()
	}
	return gradle_env(root, s, env)
}

fn gradle_supports_java(gradle Version, java u32) bool {
	minimum := match java {
		8 { Version{2, 0} }
		9 { Version{4, 3} }
		10 { Version{4, 7} }
		11 { Version{5, 0} }
		12 { Version{5, 4} }
		13 { Version{6, 0} }
		14 { Version{6, 3} }
		15 { Version{6, 7} }
		16 { Version{7, 0} }
		17 { Version{7, 3} }
		18 { Version{7, 5} }
		19 { Version{7, 6} }
		20 { Version{8, 3} }
		21 { Version{8, 5} }
		22 { Version{8, 8} }
		23 { Version{8, 10} }
		24 { Version{8, 14} }
		25 { Version{9, 1} }
		26 { Version{9, 4} }
		27 { Version{9, 8} }
		else { return false }
	}
	return version_at_least(gradle, minimum) && (java >= 17 || gradle.major < 9)
}

fn version_at_least(actual Version, minimum Version) bool {
	return actual.major > minimum.major || (actual.major == minimum.major && actual.minor >= minimum.minor)
}

fn parse_version(text string) ?Version {
	parts := text.split('.')
	if parts.len < 2 { return none }
	return Version{rust_u32(parts[0])?, rust_u32(parts[1])?}
}

// Rust's FromStr<u32> accepts a leading plus but rejects whitespace, separators,
// negative numbers, and overflow. Keep those boundaries for both version readers.
fn rust_u32(text string) ?u32 {
	digits := if text.starts_with('+') { text[1..] } else { text.clone() }
	if digits == '' || digits.bytes().any(it < `0` || it > `9`) { return none }
	value := digits.parse_uint(10, 32) or { return none }
	return u32(value)
}

fn gradle_distribution_version(build_dir string, command string) ?Version {
	if file_stem(command) == 'gradlew' {
		properties := os.read_file(join(build_dir, 'gradle/wrapper/gradle-wrapper.properties')) or { return none }
		for line in properties.split_into_lines() {
			trimmed := line.trim_space()
			if trimmed.starts_with('distributionUrl=') {
				if !trimmed.contains('gradle-') { return none }
				return parse_version(trimmed.all_after_last('gradle-').all_before('-'))
			}
		}
		return none
	}
	path := if os.is_abs_path(command) {
		command.clone()
	} else {
		which(command) or { return none }
	}
	if !os.exists(path) { return none }
	home := parent_dir(parent_dir(os.real_path(path)))
	for lib in [join(home.clone(), 'lib'), join(home, 'libexec/lib')] {
		entries := os.ls(lib) or { continue }
		for name in entries {
			if name.starts_with('gradle-launcher-') && name.ends_with('.jar') {
				return parse_version(name['gradle-launcher-'.len..name.len - 4])
			}
		}
	}
	return none
}

pub fn gradle_env(root string, s &Settings, env map[string]string) map[string]string {
	mut out := env.clone()
	if home := setting_path(root, s.text('languages.java.gradle.jvm')) { out['JAVA_HOME'] = home }
	if home := setting_path(root, s.text('languages.java.gradle.userHome')) {
		out['GRADLE_USER_HOME'] = home
	}
	return out
}

pub fn configure_gradle_runtime(mut cfg LanguageServerConfig, root string, build_dir string, s &Settings) {
	if cfg.name != 'jdtls' { return }
	mut gradle := json2.Any(map[string]json2.Any{})
	if s.text('languages.java.gradle.distribution') == 'local' {
		if home := setting_path(root, s.text('languages.java.gradle.home')) {
			j_set_path(mut gradle, 'home', json2.Any(home))
			j_set_path(mut gradle, 'wrapper.enabled', json2.Any(false))
		}
	}
	mut gradle_build := false
	for name in ['settings.gradle', 'settings.gradle.kts', 'build.gradle', 'build.gradle.kts'] {
		if os.is_file(join(build_dir, name)) { gradle_build = true }
	}
	mut env := map[string]string{}
	if gradle_build {
		command := gradle_command(root, build_dir, s)
		env = gradle_build_env(root, build_dir, command, s, none)
		if 'JAVA_HOME' !in env {
			if version := gradle_distribution_version(build_dir, command) {
				if jdk := newest_gradle_jdk(version, s.services.installed_jdks()) {
					env['JAVA_HOME'] = jdk.home.clone()
				}
			}
		}
	} else {
		env = gradle_env(root, s, map[string]string{})
	}
	if 'GRADLE_USER_HOME' in env {
		j_set_path(mut gradle, 'user.home', json2.Any(env['GRADLE_USER_HOME'].clone()))
	}
	if 'JAVA_HOME' in env {
		j_set_path(mut gradle, 'java.home', json2.Any(env['JAVA_HOME'].clone()))
	}
	if j_object(&gradle).len > 0 { set_settings(mut cfg, 'java.import.gradle', gradle) }
}

fn missing_serial_version(inspections &InspectionSettings) ?string {
	for key, value in inspections.active {
		if key != serial_version_inspection { continue }
		if enabled := value.enabled {
			if !enabled { return none }
		} else {
			return none
		}
		if severity := value.severity {
			return match severity {
				.error { 'error' }
				.warning { 'warning' }
				else { 'info' }
			}
		}
		return 'warning'
	}
	return none
}

pub fn configure_java_compiler(mut cfg LanguageServerConfig, data_dir string, inspections &InspectionSettings) {
	configure_java_compiler_with_level(mut cfg, data_dir, inspections, none)
}

fn java_compliance(level string) ?JavaCompliance {
	text := level.trim_space()
	bare := if text.starts_with('1.') { text[2..] } else { text.clone() }
	major := rust_u32(bare)?
	if major >= 5 && major <= 8 { return JavaCompliance{major.str(), '1.${major}'} }
	if major >= 9 && major <= 99 && !text.starts_with('1.') {
		return JavaCompliance{major.str(), major.str()}
	}
	return none
}

pub fn configure_java_compiler_with_level(mut cfg LanguageServerConfig, data_dir string, inspections &InspectionSettings, language_level ?string) {
	mut stem := 'compiler-defaults'.to_owned()
	mut content := defaults.to_owned()
	if level := missing_serial_version(inspections) {
		stem += '-serial-' + level
		content += 'org.eclipse.jdt.core.compiler.problem.missingSerialVersion=${level}\n'
	}
	if value := language_level {
		if normalized := java_compliance(value) {
			stem += '-level-' + normalized.tag
			for key in ['source', 'compliance', 'codegen.targetPlatform'] {
				content += 'org.eclipse.jdt.core.compiler.${key}=${normalized.value}\n'
			}
		}
	}
	file := join(data_dir, 'lsp/jdtls/' + stem + '.prefs')
	os.mkdir_all(parent_dir(file)) or {
		warn('jdtls: cannot write compiler defaults: ${err}')
		return
	}
	existing_text := os.read_file(file) or { '' }
	if existing_text != content {
		write_atomic(file, content) or {
			warn('jdtls: cannot write compiler defaults: ${err}')
			return
		}
	}
	url := file_uri(file)
	existing := j_clone(&cfg.initialization_options)
	set_init(mut cfg, 'settings.java.settings.url', json2.Any(url))
	if existing !is json2.Null { merge_init_options(mut cfg, existing) }
}

fn write_atomic(path string, text string) ! {
	// Atomic replacement, with an owned unique same-directory temporary name.
	temporary := path + '.sdkapply-' + rand.uuid_v4()
	defer { os.rm(temporary) or {} }
	os.write_file(temporary, text)!
	os.mv(temporary, path)!
}

fn file_uri(path string) string {
	if !os.is_abs_path(path) { return path.clone() }
	mut encoded := ''.to_owned()
	for byte in path.replace('\\', '/').bytes() {
		if (byte >= `a` && byte <= `z`) || (byte >= `A` && byte <= `Z`) || (byte >= `0` && byte <= `9`) || byte in [
			`/`,
			`:`,
			`-`,
			`_`,
			`.`,
			`~`,
		] {
			encoded += byte.ascii_str()
		} else {
			encoded += '%' + byte.hex().to_upper()
		}
	}
	if encoded.starts_with('/') { return 'file://' + encoded }
	return 'file:///' + encoded
}

fn int_min(a int, b int) int { return if a < b { a } else { b } }
