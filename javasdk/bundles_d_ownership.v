module javasdk

import os
import time
import encoding.utf8
import sdkapply

const java_build = $embed_file('assets/openidea-java-build.jar')

pub fn (j &Java) jdtls_min_java(cfg &sdkapply.LanguageServerConfig) u32 {
	return j.jdtls_required_java(cfg) or { jdtls_minimum_java }
}

pub fn (j &Java) jdtls_required_java(cfg &sdkapply.LanguageServerConfig) ?u32 {
	script := j.cell.get().services.script_for(cfg) or { return none }
	bin := parent_path(script) or { return none }
	home := parent_path(bin) or { return none }
	major := j.bundles_min_java(home) or { return none }
	return if major < jdtls_minimum_java { jdtls_minimum_java } else { major }
}

fn (j &Java) bundles_min_java(home &string) ?u32 {
	mut plugins := ''.to_owned()
	for path in [path_join(home, 'plugins'.to_owned()), path_join(home, 'libexec/plugins'.to_owned())] {
		if os.is_dir(path) {
			plugins = path.clone()
			break
		}
	}
	if plugins == '' { return none }
	metadata := os.stat(plugins.clone()) or { return none }
	nano := metadata_nsec(plugins) or { return none }
	mut cache := <-j.cell.get().bundle_java
	mut hit := false
	mut required := ?u32(none)
	if entry := cache.values[plugins] {
		if entry.modified == metadata.mtime && entry.nanoseconds == nano {
			hit = true
			required = entry.major
		}
	}
	if !hit {
		entries := os.ls(plugins.clone()) or {
			j.cell.get().bundle_java <- cache
			return none
		}
		for name in entries {
			if name == '.jar' || !name.ends_with('.jar') { continue }
			if manifest := jar_manifest(path_join(plugins, name)) {
				if major := manifest_min_java(manifest) {
					if major > (required or { u32(0) }) || required == none { required = major }
				}
			}
		}
		cache.values[plugins.clone()] = BundleRequirement{ modified: metadata.mtime, nanoseconds: nano, major: required }
	}
	j.cell.get().bundle_java <- cache
	return required
}

pub fn jar_manifest(jar &string) ?string {
	bytes := jar_entry(jar, 'META-INF/MANIFEST.MF'.to_owned()) or { return none }
	text := bytes.bytestr()
	if !utf8.validate_str(text.clone()) { return none }
	return text
}

fn jar_entry(jar &string, name &string) ?[]u8 {
	mut archive := open_zip(jar) or { return none }
	defer { archive.drop() }
	archive.open_entry(name) or { return none }
	return archive.read_entry_bytes() or { return none }
}

pub fn manifest_min_java(manifest &string) ?u32 {
	mut headers := []string{}
	for line in rust_lines(manifest) {
		if line.starts_with(' ') && headers.len > 0 {
			headers[headers.len - 1] += line[1..]
		} else {
			headers << line.clone()
		}
	}
	if caps := manifest_header(headers, 'Require-Capability'.to_owned()) {
		for clause in caps.split(',') {
			if !trim_unicode(clause).starts_with('osgi.ee') { continue }
			parts := clause.split('version=')
			if parts.len < 2 { continue }
			mut end := 0
			for end < parts[1].len && parts[1][end] >= `0` && parts[1][end] <= `9` { end++ }
			if major := strict_u32(parts[1][..end]) { return major }
		}
	}
	value := manifest_header(headers, 'Bundle-RequiredExecutionEnvironment'.to_owned()) or { return none }
	mut minimum := ?u32(none)
	for item in value.split(',') {
		ee := trim_unicode(item)
		if !ee.starts_with('JavaSE-') { continue }
		v := ee[7..]
		major := if v == '1.8' { u32(8) } else { strict_u32(v) or { continue } }
		if minimum == none || major < (minimum or { u32(0) }) { minimum = major }
	}
	return minimum
}

fn manifest_header(headers &[]string, name &string) ?string {
	prefix := *name + ':'
	for header in headers {
		if header.starts_with(prefix) { return trim_unicode(header[prefix.len..]) }
	}
	return none
}

pub fn kotlin_bridge_bundle(data_dir &string) ?string {
	embedded := $embed_file('assets/openidea-kotlin-bridge.jar')
	return publish_bundle(data_dir, 'kotlin-bridge'.to_owned(), '1.0.0'.to_owned(), embedded.to_bytes(), false)
}

pub fn usages_bundle(data_dir &string) ?string {
	embedded := $embed_file('assets/openidea-java-usages.jar')
	return install_bundle(data_dir, 'java-usages'.to_owned(), '1.19.0'.to_owned(), embedded.to_bytes())
}

pub fn jdbc_bridge_jar(data_dir &string) ?string {
	embedded := $embed_file('assets/openidea-jdbc-bridge.jar')
	return install_bundle(data_dir, 'jdbc-bridge'.to_owned(), '2.0.0'.to_owned(), embedded.to_bytes())
}

pub fn junit_runner_jar(data_dir &string) ?string {
	embedded := $embed_file('assets/openidea-junit-runner.jar')
	return install_bundle(data_dir, 'junit-runner'.to_owned(), '1.0.0'.to_owned(), embedded.to_bytes())
}

pub fn java_build_jar(data_dir &string) ?string {
	return install_bundle(data_dir, 'java-build'.to_owned(), '1.0.0'.to_owned(), java_build.to_bytes())
}

pub fn java_build_version() string { return bytes_key(java_build.to_bytes()) }

pub fn jvm_inspect_bundle(data_dir &string) ?string {
	embedded := $embed_file('assets/openidea-jvm-inspect.jar')
	return install_bundle(data_dir, 'jvm-inspect'.to_owned(), '1.2.0'.to_owned(), embedded.to_bytes())
}

fn install_bundle(data_dir &string, stem &string, version &string, bytes []u8) ?string {
	return publish_bundle(data_dir, stem, version, bytes, true)
}

fn publish_bundle(data_dir &string, stem &string, version &string, bytes []u8, cleanup bool) ?string {
	extension := path_join(data_dir, '${*stem}-${*version}.jar'.to_owned())
	if exact_bytes(extension, bytes) {
		if cleanup { clean_bundles(data_dir, stem, extension) }
		return extension.clone()
	}
	now := time.now()
	if now.unix() < 0 { return none }
	nonce := u64(now.unix()) * 1000000000 + u64(now.nanosecond)
	temporary := path_join(data_dir, '${*stem}-${os.getpid()}-${nonce}.tmp'.to_owned())
	write_then_rename(data_dir, temporary, extension, bytes) or {
		return recover_publish(data_dir, stem, temporary, extension, bytes, cleanup, err.msg())
	}
	if cleanup { clean_bundles(data_dir, stem, extension) }
	return extension.clone()
}

fn write_then_rename(data_dir &string, temporary &string, extension &string, bytes []u8) ! {
	os.mkdir_all(data_dir.clone())!
	os.write_file_array(temporary.clone(), bytes)!
	os.rename(temporary.clone(), extension.clone())!
}

fn recover_publish(data_dir &string, stem &string, temporary &string, extension &string, bytes []u8, cleanup bool, message &string) ?string {
	os.rm(temporary.clone()) or {}
	if !cleanup { eprintln('Kotlin bridge extension unavailable: ${*message}') }
	if exact_bytes(extension, bytes) {
		if cleanup { clean_bundles(data_dir, stem, extension) }
		return extension.clone()
	}
	if cleanup { eprintln('JDT LS extension ${*stem} unavailable: ${*message}') }
	return none
}

fn exact_bytes(path &string, expected []u8) bool {
	bytes := os.read_bytes(path.clone()) or { return false }
	return bytes == expected
}

fn clean_bundles(data_dir &string, stem &string, current &string) {
	entries := os.ls(data_dir.clone()) or { return }
	prefix := *stem + '-'
	for name in entries {
		if !utf8.validate_str(name.clone()) || !name.starts_with(prefix) { continue }
		path := path_join(data_dir, name)
		suffix := name[prefix.len..]
		mut old_jar := false
		if suffix.ends_with('.jar') {
			parts := suffix[..suffix.len - 4].split('.')
			old_jar = parts.len == 3 && numeric(parts[0]) && numeric(parts[1]) && numeric(parts[2]) && path_components(path) != path_components(current)
		}
		mut stale_temp := false
		if suffix.ends_with('.tmp') {
			value := suffix[..suffix.len - 4]
			if dash := value.index('-') {
				if numeric(value[..dash]) && numeric(value[dash + 1..]) {
					if metadata := os.stat(path.clone()) {
						// as_secs() truncates the positive duration, including nanoseconds.
						now := time.now()
						nano := metadata_nsec(path) or { i64(0) }
						seconds := now.unix() - metadata.mtime - if i64(now.nanosecond) < nano {
							i64(1)
						} else {
							i64(0)
						}
						stale_temp = seconds > 24 * 60 * 60
					}
				}
			}
		}
		if old_jar || stale_temp { os.rm(path.clone()) or {} }
	}
}

fn numeric(text &string) bool {
	if text.len == 0 { return false }
	for b in text.bytes() { if b < `0` || b > `9` { return false } }
	return true
}

pub fn junit_launcher(class_paths &[]string) JunitLauncher {
	for path in class_paths {
		name := file_name(path) or { ''.to_owned() }
		if utf8.validate_str(name.clone()) && name.starts_with('junit-platform-launcher-') {
			return JunitLauncher{ kind: .on_classpath }
		}
	}
	mut engine := ''.to_owned()
	mut version := ''.to_owned()
	for path in class_paths {
		name := file_name(path) or { continue }
		if utf8.validate_str(name.clone()) && name.starts_with('junit-platform-engine-') && name.ends_with('.jar') {
			engine = path.clone()
			version = name[22..name.len - 4].clone()
			break
		}
	}
	if engine == '' {
		for path in class_paths {
			name := file_name(path) or { ''.to_owned() }
			if utf8.validate_str(name.clone()) && (name.starts_with('junit-4.') || name.starts_with('junit-dep-4.')) && name.ends_with('.jar') {
				return JunitLauncher{ kind: .junit4 }
			}
		}
		return JunitLauncher{ kind: .no_platform }
	}
	mut ancestor := engine.clone()
	mut artifact := ''.to_owned()
	for {
		if (file_name(ancestor) or { ''.to_owned() }) == 'junit-platform-engine' {
			artifact = ancestor.clone()
			break
		}
		next := parent_path(ancestor) or { break }
		ancestor = next
	}
	if artifact != '' {
		if root := parent_path(artifact) {
			dir := path_join(path_join(root, 'junit-platform-launcher'.to_owned()), version)
			jar := 'junit-platform-launcher-${version}.jar'
			direct := path_join(dir, jar)
			if os.is_file(direct) { return JunitLauncher{ kind: .found, path: direct.clone() } }
			// read_dir order is intentional: Rust chooses the first cache directory.
			for name in os.ls(dir.clone()) or { []string{} } {
				candidate := path_join(path_join(dir, name), jar)
				if os.is_file(candidate) {
					return JunitLauncher{ kind: .found, path: candidate.clone() }
				}
			}
		}
	}
	return JunitLauncher{ kind: .missing, version: version.clone() }
}
