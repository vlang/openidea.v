module javasdk

import os
import strings
import encoding.utf8

pub fn parse_release(release &string) ?u32 {
	for line in rust_lines(release) {
		trimmed := trim_unicode(line)
		if !trimmed.starts_with('JAVA_VERSION=') { continue }
		value := trim_unicode(trimmed[13..]).trim('"')
		parts := value.replace_each(['_', '.', '-', '.', '+', '.']).split('.')
		first := strict_u32(parts[0]) or { return none }
		if first != 1 { return first }
		if parts.len < 2 { return none }
		return strict_u32(parts[1])
	}
	return none
}

pub fn jdk_at(home &string) ?Jdk {
	bundle := path_join(home, 'Contents/Home'.to_owned())
	actual := if os.is_dir(bundle) { bundle.clone() } else { home.clone() }
	release := read_text(path_join(actual, 'release'.to_owned())) or { return none }
	if !os.is_file(java_executable(actual)) { return none }
	major := parse_release(release) or { return none }
	resolved := launch_path(actual) or { actual.clone() }
	return Jdk{ major: major, home: resolved }
}

pub fn java_executable(home &string) string {
	return path_join(path_join(home, 'bin'.to_owned()), exe('java'.to_owned()))
}

pub fn server_jdk_incomplete_message(jdk &Jdk, min_java u32) string {
	return 'The language server JDK (${lossy_utf8(jdk.home)}) must be a full JDK with jdk.compiler, jdk.jdi and jdk.unsupported for Java language support and debugging. jdtls needs JDK ${min_java} or newer. Download JDK ${min_java}, choose a full JDK in ${server_jdk_setting}, or set it to Auto.'
}

pub fn server_jdk_too_old_message(jdk &Jdk, min_java u32) string {
	return 'The language server JDK (${lossy_utf8(jdk.home)}, JDK ${jdk.major}) is too old: jdtls needs JDK ${min_java} or newer. Download JDK ${min_java}, choose another one in ${server_jdk_setting}, or set it to Auto.'
}

pub fn server_jdk_metadata_error(jdk &Jdk, min_java u32) ?string {
	if jdk.major < min_java { return server_jdk_too_old_message(jdk, min_java) }
	if !supports_java_bundles(jdk.home) { return server_jdk_incomplete_message(jdk, min_java) }
	return none
}

pub fn found_jdks(jdks &[]Jdk) string {
	mut majors := []u32{}
	for j in jdks { if j.major !in majors { majors << j.major } }
	majors.sort()
	if majors.len == 0 { return 'no JDK was found' }
	mut values := []string{}
	for major in majors { values << major.str() }
	return 'found JDK ' + values.join(', ')
}

pub fn missing_runtime_message(jdks &[]Jdk, min_java u32) string {
	return 'jdtls needs JDK ${min_java} or newer to run (${found_jdks(jdks)}). Download JDK ${min_java}, or pick an installed one in ${server_jdk_setting} (it restarts automatically); the project can still target an older Java version.'
}

pub fn missing_jdk_message(jdks &[]Jdk, release ?u32) ?string {
	major := release or { return none }
	for j in jdks { if j.major >= major { return none } }
	return 'This project targets Java ${major}: it needs JDK ${major} or newer (${found_jdks(jdks)}). Download JDK ${major}, or choose a Project JDK in Settings › Languages & Frameworks › Java.'
}

pub fn pick_jdk(jdks &[]Jdk, release ?u32) ?Jdk {
	if jdks.len == 0 { return none }
	mut newest := 0
	for i in 1 .. jdks.len { if jdks[i].major >= jdks[newest].major { newest = i } }
	major := release or { return jdks[newest].clone() }
	mut next := -1
	for i, j in jdks {
		if j.major == major { return j.clone() }
		if j.major > major && (next < 0 || j.major < jdks[next].major) { next = i }
	}
	return jdks[if next >= 0 { next } else { newest }].clone()
}

pub fn project_java_version(module_dir &string) ?u32 {
	if pom := read_text(path_join(module_dir, 'pom.xml'.to_owned())) {
		for tag in ['java.version', 'maven.compiler.release', 'release', 'maven.compiler.source',
			'maven.compiler.target'] {
			if text := xml_value(pom, tag) {
				if major := parse_java_version(text) { return major }
			}
		}
	}
	for filename in ['build.gradle.kts', 'build.gradle'] {
		text := read_text(path_join(module_dir, filename)) or { continue }
		for key in ['JavaLanguageVersion.of(', 'jvmToolchain('] {
			if at := text.index(key) {
				rest := text[at + key.len..].all_before(')')
				if major := parse_java_version(rest) { return major }
			}
		}
		for key in ['sourceCompatibility', 'targetCompatibility'] {
			if at := text.index(key) {
				rest := text[at + key.len..].trim_left(' =\t')
				mut token := strings.new_builder(rest.len)
				for ch in rest.runes() {
					if rust_whitespace(ch) { break }
					token.write_rune(ch)
				}
				value := token.str().trim('\'"').replace('JavaVersion.VERSION_', '').replace('_', '.')
				if major := parse_java_version(value) { return major }
			}
		}
	}
	return none
}

pub fn xml_value(text &string, tag &string) ?string {
	open := '<${*tag}>'
	start := (text.index(open) or { return none }) + open.len
	end := text[start..].index('<') or { return none }
	return trim_unicode(text[start..start + end])
}

pub fn parse_java_version(value &string) ?u32 {
	trimmed := trim_unicode(value).trim('"\'')
	parts := trimmed.split('.')
	first := strict_u32(trim_unicode(parts[0])) or { return none }
	if first != 1 { return first }
	if parts.len < 2 { return none }
	return strict_u32(trim_unicode(parts[1]))
}

pub fn text_key(text &string) string { return bytes_key(text.bytes()) }

pub fn path_key(path &string) string { return text_key(lossy_utf8(path)) }

fn bytes_key(bytes []u8) string {
	mut hash := u64(0xcbf29ce484222325)
	for b in bytes { hash = (hash ^ u64(b)) * u64(0x100000001b3) }
	return '${hash:016x}'
}

fn strict_u32(value &string) ?u32 {
	if value.len == 0 { return none }
	start := if (*value)[0] == `+` { 1 } else { 0 }
	if start == value.len { return none }
	mut result := u64(0)
	for ch in value[start..].bytes() {
		if ch < `0` || ch > `9` { return none }
		result = result * 10 + u64(ch - `0`)
		if result > 0xffffffff { return none }
	}
	return u32(result)
}

fn read_text(path &string) ?string {
	text := os.read_file(path.clone()) or { return none }
	if !utf8.validate_str(text.clone()) { return none }
	return text
}

fn rust_lines(text &string) []string {
	mut result := []string{}
	parts := text.split('\n')
	for i, line in parts {
		if i == parts.len - 1 && line == '' { continue }
		if i < parts.len - 1 && line.ends_with('\r') {
			result << line[..line.len - 1].clone()
		} else {
			result << line.clone()
		}
	}
	return result
}

fn rust_whitespace(ch rune) bool {
	return ch in [rune(9), 10, 11, 12, 13, 32, 0x85, 0xa0, 0x1680, 0x2028, 0x2029, 0x202f, 0x205f,
		0x3000] || (ch >= 0x2000 && ch <= 0x200a)
}

fn trim_unicode(text &string) string {
	runes := text.runes()
	mut start := 0
	mut end := runes.len
	for start < end && rust_whitespace(runes[start]) { start++ }
	for end > start && rust_whitespace(runes[end - 1]) { end-- }
	return runes[start..end].string()
}

// Native implementation of the small ide_core::java_runtime import.
pub fn supports_java_bundles(home &string) bool {
	release := read_text(path_join(home, 'release'.to_owned())) or { return false }
	image := release_property(release, 'IMAGE_TYPE='.to_owned()) or { ''.to_owned() }
	if image.to_lower_ascii() == 'jre'.to_owned() || !os.is_file(path_join(path_join(home, 'bin'.to_owned()), exe('javac'.to_owned()))) {
		return false
	}
	if modules := release_property(release, 'MODULES='.to_owned()) {
		words := unicode_words(modules)
		return 'jdk.compiler' in words && 'jdk.jdi' in words && 'jdk.unsupported' in words
	}
	for name in ['jdk.compiler', 'jdk.jdi', 'jdk.unsupported'] {
		filename := name + '.jmod'
		if !os.is_file(path_join(path_join(home, 'jmods'.to_owned()), filename)) { return false }
	}
	return true
}

fn release_property(release &string, key &string) ?string {
	for line in rust_lines(release) {
		value := trim_unicode(line)
		if value.starts_with(*key) { return trim_unicode(value[key.len..]).trim('"') }
	}
	return none
}

fn unicode_words(text &string) []string {
	mut words := []string{}
	mut current := []rune{}
	for ch in text.runes() {
		if rust_whitespace(ch) {
			if current.len > 0 {
				words << current.clone().string()
				current.clear()
			}
		} else {
			current << ch
		}
	}
	if current.len > 0 { words << current.clone().string() }
	return words
}
