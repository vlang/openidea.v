module sdkapply

import os
import x.json2

const script = $embed_file('assets/gradle-classpath.init.gradle').to_string()

pub fn maven_command(root string, s &Settings) ?string {
	if s.flag('languages.java.maven.daemon', false) {
		if daemon := mvnd_command(root, s) {
			jdk := maven_jdk(root, s, none)
			if selected := jdk {
				if selected.major >= 17 { return daemon.clone() }
				warn('Maven daemon: the runner JRE is older than the Java 17 its daemon needs; building with mvn')
			} else {
				return daemon.clone()
			}
		} else {
			warn('Maven daemon is enabled but mvnd was not found; building with mvn')
		}
	}
	name := command_script('mvn')
	if path := setting_path(root, s.text('languages.java.maven.home')) {
		if found := executable_in_home(path, name) { return found }
		warn('Maven home ${path} has no ${name}')
		return none
	}
	if os.is_file(join(root, 'mvnw')) || os.is_file(join(root, 'mvnw.cmd')) { return none }
	dir := s.services.pinned_install(root, .maven) or { return none }
	entries := os.ls(dir) or { return none }
	first := join(dir, 'bin/' + name)
	if os.is_file(first) { return first }
	for entry in entries {
		candidate := join(join(dir, entry), 'bin/' + name)
		if os.is_file(candidate) { return candidate }
	}
	return none
}

fn executable_in_home(path string, name string) ?string {
	for candidate in [path.clone(), join(path, 'bin/' + name), join(path, name)] {
		if os.is_file(candidate) { return candidate.clone() }
	}
	return none
}

pub fn mvnd_command(root string, s &Settings) ?string {
	name := command_script('mvnd')
	if path := setting_path(root, s.text('languages.java.maven.mvndHome')) {
		if found := executable_in_home(path, name) { return found }
		warn('Maven Daemon home ${path} has no ${name}')
		return none
	}
	home := os.getenv_opt('MVND_HOME')
	if path := home {
		for candidate in [join(path, 'bin/' + name), join(path, name)] {
			if os.is_file(candidate) { return candidate.clone() }
		}
		warn('MVND_HOME ${path} has no ${name}')
		return none
	}
	if found := which(name) { return found }
	user := os.home_dir()
	if user == '' { return none }
	for dir in [join(user, '.sdkman/candidates/mvnd/current'), '/opt/homebrew/opt/mvnd',
		'/usr/local/opt/mvnd'] {
		candidate := join(dir, 'bin/' + name)
		if os.is_file(candidate) { return candidate }
	}
	return none
}

pub fn gradle_command(root string, build_dir string, s &Settings) string {
	return resolve_gradle_command(root, build_dir, s, true)
}

fn resolve_gradle_command(root string, build_dir string, s &Settings, use_wrapper bool) string {
	name := gradle_script('gradle')
	if s.text('languages.java.gradle.distribution') == 'local' {
		if home := setting_path(root, s.text('languages.java.gradle.home')) {
			return join(home, 'bin/' + name)
		}
	}
	wrapper := join(build_dir, gradle_script('gradlew'))
	if use_wrapper && os.is_file(wrapper) {
		if os.is_file(join(build_dir, 'gradle/wrapper/gradle-wrapper.jar')) { return wrapper }
		home := setting_path(root, s.text('languages.java.gradle.userHome')) or {
			os.getenv_opt('GRADLE_USER_HOME') or { if os.home_dir() == '' {
				''
			} else {
				join(os.home_dir(), '.gradle')
			} }
		}
		if home != '' {
			if gradle := unpacked_wrapper_distribution(build_dir, home) { return gradle }
		}
		return wrapper
	}
	if home := s.services.pinned_install(build_dir, .gradle) { return join(home, 'bin/' + name) }
	return name
}

fn gradle_script(name string) string {
	$if windows {
		return name + '.bat'
	}
	return name.clone()
}

fn unpacked_wrapper_distribution(build_dir string, gradle_user_home string) ?string {
	properties := os.read_file(join(build_dir, 'gradle/wrapper/gradle-wrapper.properties')) or { return none }
	mut zip := ''.to_owned()
	for line in properties.split_into_lines() {
		text := line.trim_space()
		if text.starts_with('distributionUrl=') {
			zip = text.all_after('=').trim_space().replace('\\:', ':').all_after_last('/')
			break
		}
	}
	if !zip.ends_with('.zip') { return none }
	name := zip[..zip.len - 4]
	dists := join(gradle_user_home, 'wrapper/dists/' + name)
	hashes := os.ls(dists) or { return none }
	for hash in hashes {
		dir := join(dists, hash)
		if !os.is_file(join(dir, zip + '.ok')) { continue }
		entries := os.ls(dir) or { continue }
		for entry in entries {
			candidate := join(join(dir, entry), 'bin/' + gradle_script('gradle'))
			if os.is_file(candidate) { return candidate }
		}
	}
	return none
}

pub fn configure_gradle_classpath(mut cfg LanguageServerConfig, dirs &[]string) {
	if cfg.name != 'jdtls' { return }
	content := cfg.services.gradle_classpath_script() or {
		warn('Gradle classpath script adapter is unavailable')
		return
	}
	hash := fnv_hash(content.bytes(), u64(0xcbf29ce484222325))
	name := 'openidea-classpath-${hash:016x}.init.gradle'
	for dir in dirs {
		file := join(dir, name)
		if file.runes().any(rune_whitespace(it)) { continue }
		existing := os.read_file(file) or { '' }
		if existing != content {
			os.mkdir_all(parent_dir(file)) or { continue }
			os.write_file(file, content) or { continue }
		}
		set_settings(mut cfg, 'java.import.gradle.arguments', json_strings([
			'--init-script',
			file,
		]))
		return
	}
	warn('no directory without spaces for the Gradle classpath init script')
}

fn fnv_hash(bytes &[]u8, initial u64) u64 {
	mut hash := initial
	for byte in bytes { hash = (hash ^ u64(byte)) * u64(0x100000001b3) }
	return hash
}

pub fn configure_maven_sources(mut cfg LanguageServerConfig, s &Settings) {
	if cfg.name != 'jdtls' { return }
	set_settings(mut cfg, 'java.maven.downloadSources', json2.Any(s.flag('languages.java.maven.downloadSources', false)))
	set_settings(mut cfg, 'java.maven.updateSnapshots', json2.Any(s.flag('languages.java.maven.updateSnapshots', false)))
}

pub fn maven_options(root string, s &Settings) []string {
	mut out := []string{}
	if file := setting_path(root, s.text('languages.java.maven.userSettings')) {
		out << '-s'
		out << file
	}
	if file := setting_path(root, s.text('languages.java.maven.toolchains')) {
		out << '-t'
		out << file
	}
	if dir := setting_path(root, s.text('languages.java.maven.localRepository')) {
		out << '-Dmaven.repo.local=${dir}'
	}
	if threads := maven_thread_count(s.text('languages.java.maven.threads')) {
		out << '-T'
		out << threads
	}
	if profiles := non_empty(s.text('languages.java.maven.activeProfiles')) {
		out << '-P'
		out << profiles
	}
	if s.flag('languages.java.maven.updateSnapshots', false) { out << '-U' }
	return out
}

fn maven_settings_prefixes(args &[]string) []int {
	mut prefixes := [0]
	mut i := 0
	for i < args.len {
		n := maven_option_len(args[i..]) or { break }
		i += n
		prefixes << i
	}
	return prefixes
}

fn generated_maven_goal(config &RunConfig) bool {
	return config.id.starts_with('maven:goal:') && config.extras.params.len == 0
}

fn maven_goal_prefix(config &RunConfig) ?int {
	if !config.id.contains('.xml:') { return none }
	goals := config.id.all_after('.xml:')
	for start in maven_settings_prefixes(config.args) {
		for end in start + 1 .. config.args.len + 1 {
			if config.args[start..end].join(' ') == goals { return start }
		}
	}
	return none
}

pub fn maven_local_repository(root string, s &Settings) ?string {
	if repo := setting_path(root, s.text('languages.java.maven.localRepository')) { return repo }
	file := setting_path(root, s.text('languages.java.maven.userSettings')) or { return none }
	return settings_local_repository(file, os.home_dir())
}

pub fn default_maven_repository() ?string {
	home := os.home_dir()
	if home == '' { return none }
	return default_maven_repository_in(home)
}

pub fn default_maven_repository_in(home string) ?string {
	if repo := settings_local_repository(join(home, '.m2/settings.xml'), home) { return repo }
	return join(home, '.m2/repository')
}

fn settings_local_repository(file string, home string) ?string {
	text := os.read_file(file) or { return none }
	masked := mask_xml_comments(text)
	start := find_xml_tag(masked, '<localRepository', 0) or { return none }
	open_end := index_after(masked, '>', start) or { return none }
	end := index_after(masked, '</localRepository', open_end) or { return none }
	repo := xml_unescape(text[open_end + 1..end].trim_space()).replace('\${user.home}', home)
	if repo == '' || repo.contains('\${') { return none }
	return repo
}

fn xml_escape(text string) string {
	return text.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
}

fn xml_unescape(text string) string {
	return text.replace('&lt;', '<').replace('&gt;', '>').replace('&quot;', '"').replace('&apos;', "'").replace('&amp;', '&')
}

fn mask_xml_comments(text &string) string {
	mut bytes := text.bytes()
	mut offset := 0
	for offset < text.len {
		start := index_after(text, '<!--', offset) or { break }
		close := index_after(text, '-->', start + 4) or { text.len - 3 }
		end := int_min(close + 3, text.len)
		for i in start .. end { bytes[i] = ` ` }
		offset = end
	}
	return bytes.bytestr()
}

fn index_after(text &string, needle string, start int) ?int {
	if start < 0 || start > text.len { return none }
	index := text[start..].index(needle) or { return none }
	return start + index
}

fn find_xml_tag(text &string, name string, offset int) ?int {
	mut at := offset
	for at < text.len {
		found := index_after(text, name, at) or { return none }
		end := found + name.len
		if end == text.len || text.bytes()[end] in [`>`, `/`, ` `, `\t`, `\r`, `\n`] {
			return found
		}
		at = end
	}
	return none
}

pub fn with_local_repository(settings_xml &string, repo string) ?string {
	masked := mask_xml_comments(settings_xml)
	element := '<localRepository>${xml_escape(repo)}</localRepository>'
	if start := find_xml_tag(masked, '<localRepository', 0) {
		open_end := index_after(masked, '>', start) or { return none }
		mut end := open_end + 1
		if open_end == 0 || masked[open_end - 1] != `/` {
			close := index_after(masked, '</localRepository', open_end) or { return none }
			end = (index_after(masked, '>', close) or { return none }) + 1
		}
		return settings_xml[..start] + element + settings_xml[end..]
	}
	start := find_xml_tag(masked, '<settings', 0) or { return none }
	end := index_after(masked, '>', start) or { return none }
	if end > 0 && masked[end - 1] == `/` { return none }
	return settings_xml[..end + 1] + element + settings_xml[end + 1..]
}

fn rune_whitespace(value rune) bool {
	return value in [rune(9), 10, 11, 12, 13, 32, 0x85, 0xa0, 0x1680, 0x2028, 0x2029, 0x202f, 0x205f,
		0x3000] || (value >= 0x2000 && value <= 0x200a)
}

fn maven_thread_count(value string) ?string {
	text := value.trim_space()
	number := if text.ends_with('C') { text[..text.len - 1] } else { text.clone() }
	parts := number.split('.')
	if parts.len > 2 || number.f64() <= 0 { return none }
	for part in parts { if part == '' || part.bytes().any(it < `0` || it > `9`) { return none } }
	return text.clone()
}

pub fn m2e_user_settings(root string, s &Settings, home string) SettingsText {
	mut files := []string{}
	if configured := setting_path(root, s.text('languages.java.maven.userSettings')) {
		files << configured
	} else {
		standard := join(home, '.m2/settings.xml')
		if os.is_file(standard) { files << standard }
	}
	mut text := '<settings>\n</settings>\n'.to_owned()
	if files.len > 0 { text = os.read_file(files[0]) or { text.clone() } }
	if repo := setting_path(root, s.text('languages.java.maven.localRepository')) {
		text = with_local_repository(text, repo) or { text.clone() }
	}
	if files.len > 0 { return SettingsText{ file: files[0].clone(), text: text } }
	return SettingsText{ text: text }
}

fn write_m2e_settings(root string, text string, s &Settings) ?string {
	file := s.services.project_cache_path(root, 'maven-settings.xml')
	os.mkdir_all(parent_dir(file)) or { return none }
	existing := os.read_file(file) or { '' }
	if existing != text { os.write_file(file, text) or { return none } }
	return file
}

pub fn maven_user_settings_for_m2e(root string, s &Settings) ?string {
	return maven_user_settings_for_m2e_in(root, s, os.home_dir())
}

pub fn maven_user_settings_for_m2e_in(root string, s &Settings, home string) ?string {
	_ := setting_path(root, s.text('languages.java.maven.localRepository')) or { return none }
	merged := m2e_user_settings(root, s, home)
	if file := merged.file {
		original := os.read_file(file) or { '' }
		if original == merged.text { return file.clone() }
	}
	if file := write_m2e_settings(root, merged.text, s) { return file }
	return setting_path(root, s.text('languages.java.maven.userSettings'))
}

pub fn maven_global_settings(root string, s &Settings) ?string {
	mut commands := []string{}
	if mvn := maven_command(root, s) {
		commands << mvn
	} else {
		if os.is_file(join(root, 'mvnw')) || os.is_file(join(root, 'mvnw.cmd')) { return none }
		commands << (which('mvn') or { return none })
	}
	command := if os.exists(commands[0]) { os.real_path(commands[0]) } else { commands[0].clone() }
	file := join(parent_dir(parent_dir(command)), 'conf/settings.xml')
	if os.is_file(file) { return file }
	return none
}
