module javacbuild

import os

fn classpath_separator() string {
	$if windows {
		return ';'
	} $else {
		return ':'
	}
}

fn is_java_file(file &string) !string {
	if os.file_ext(*file).to_lower_ascii() != '.java' {
		return problem(.invalid, 'only Java sources can be compiled as a single file')
	}
	if !os.is_file(*file) {
		return problem(.not_found, 'no Java source found for single-file compilation')
	}
	return os.base(*file)
}

fn is_test_source(relative &string) bool {
	parts := relative.split_any('/\\')
	for i in 1 .. parts.len {
		if parts[i - 1] == 'src' && parts[i] == 'test' {
			return true
		}
	}
	return false
}

fn language_release(level &string) ?u32 {
	mut digits := level.trim_space().replace('_', '.')
	for prefix in ['JDK_', 'jdk', '1.'] {
		if digits.starts_with(prefix) {
			digits = digits[prefix.len..]
		}
	}
	token := digits.all_before('.').all_before(' ')
	decimal := if token.starts_with('+') { token[1..] } else { token.clone() }
	if decimal == '' || decimal.bytes().any(!it.is_digit()) {
		return none
	}
	number := decimal.parse_uint(10, 32) or { return none }
	if number == 0 {
		return none
	}
	return u32(number)
}

fn java_home_major(env &map[string]string) ?u32 {
	home := env['JAVA_HOME'] or { return none }
	if home.trim_space() == '' {
		return none
	}
	release := os.read_file(os.join_path(home, 'release')) or { return none }
	return java_release_major(&release)
}

fn java_release_major(release &string) ?u32 {
	for line in release.split_into_lines() {
		trimmed := line.trim_space()
		if trimmed.starts_with('JAVA_VERSION=') {
			value := trimmed.all_after('=').trim_space().trim('"\'')
			return language_release(&value)
		}
	}
	return none
}

fn release_args(level ?u32, jdk_major ?u32) []string {
	release := level or { return []string{} }
	if major := jdk_major {
		if major < 9 {
			return ['-source', '1.${release}', '-target', '1.${release}']
		}
	}
	return ['--release', release.str()]
}

fn join_classpath(entries &[]string) string {
	mut seen := map[string]bool{}
	mut unique := []string{}
	for entry in entries {
		if *entry != '' && *entry !in seen {
			seen[*entry] = true
			unique << entry.clone()
		}
	}
	return unique.join(classpath_separator())
}

fn build_javac_step(javac &string, cwd &string, output &string, class_path &string, sources &[]string, release []string, file &string, env &map[string]string) !BuildStep {
	os.mkdir_all(*output) or { return problem(.internal, 'cannot create ${*output} (${err})') }
	mut args := ['-encoding', 'UTF-8', '-g', '-d', output.clone()]
	if class_path.len > 0 {
		args << '-cp'
		args << class_path.clone()
	}
	if sources.len > 0 {
		args << '-sourcepath'
		args << sources.join(classpath_separator())
		args << '-implicit:none'
	}
	args << release
	args << file.clone()
	return BuildStep{
		program: javac.clone()
		args:    args
		cwd:     cwd.clone()
		env:     env.clone()
		format:  .gradle
		mkdirs:  [output.clone()]
	}
}

pub fn find_javac(env &map[string]string) string {
	executable := $if windows { 'javac.exe' } $else { 'javac' }
	if home := env['JAVA_HOME'] {
		path := os.join_path(home, 'bin', executable)
		if os.is_file(path) {
			return path.clone()
		}
	}
	return executable
}

pub fn javac_step(target &SingleFileTarget, file &string, class_path &string, javac &string) !BuildStep {
	sources := source_roots(target)
	release := release_args(target.java_version, java_home_major(&target.top.env))
	return build_javac_step(javac, &target.module, &target.out_dir, class_path, &sources, release, file, &target.top.env)
}

struct SourceScope {
	source    string
	generated string
}

fn source_roots(target &SingleFileTarget) []string {
	mut scopes := []SourceScope{}
	if target.test {
		scopes << SourceScope{'src/test/java', 'target/generated-test-sources'}
	}
	scopes << SourceScope{'src/main/java', 'target/generated-sources'}
	mut paths := []string{}
	for scope in scopes {
		source := os.join_path(target.module, scope.source)
		if os.is_dir(source) {
			paths << source.clone()
		}
		generated := os.join_path(target.module, scope.generated)
		entries := os.ls(generated) or { continue }
		for entry in entries.sorted() {
			path := os.join_path(generated, entry)
			if os.is_dir(path) {
				paths << path
			}
		}
	}
	return paths
}
