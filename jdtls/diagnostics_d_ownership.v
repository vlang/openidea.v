module jdtls

import os

pub fn launch_message(message &string) string {
	mut lines := []string{}
	for line in message.split_into_lines() {
		trimmed := line.trim_space()
		if trimmed != '' { lines << trimmed.clone() }
	}
	if lines.len == 0 { return '' }
	if lines.len > 1 {
		for prefix in gradle_tooling_failures {
			if lines[0].contains(prefix) { return '${lines[0]} Cause: ${lines[lines.len - 1]}' }
		}
	}
	return lines[0].clone()
}

pub fn compile_errors(diagnostics []Diagnostic, limit int) ([]JavaCompileError, u32) {
	mut errors := []JavaCompileError{}
	for diagnostic in diagnostics {
		if diagnostic.severity != 1 { continue }
		errors << JavaCompileError{
			path:    diagnostic.path.clone()
			line:    diagnostic.line + 1
			column:  diagnostic.column + 1
			message: launch_message(&diagnostic.message)
		}
	}
	errors.sort_with_compare(fn (a &JavaCompileError, b &JavaCompileError) int {
		if a.path < b.path { return -1 }
		if a.path > b.path { return 1 }
		if a.line < b.line { return -1 }
		if a.line > b.line { return 1 }
		if a.column < b.column { return -1 }
		if a.column > b.column { return 1 }
		return 0
	})
	count := u32(errors.len)
	if errors.len > limit && limit >= 0 { errors = errors[..limit].clone() }
	return errors, count
}

pub fn new_launch_scope(module &string, test bool, cp ?JavaClasspath) LaunchScope {
	normalized := launch_path(module)
	mut roots := [normalized.clone()]
	mut has_output := false
	if classpath := cp {
		mut paths := classpath.class_paths.clone()
		paths << classpath.module_paths.clone()
		for entry in paths {
			path := project_path(&entry) or { entry.clone() }
			extension := os.file_ext(path).to_lower()
			if extension in ['.jar', '.zip'] { continue }
			output := launch_path(&path)
			root := classpath_project_root(&output) or {
				return LaunchScope{ module: normalized.clone(), test: test }
			}
			has_output = true
			if root !in roots { roots << root }
		}
	}
	return LaunchScope{
		module: normalized.clone()
		roots:  if has_output {
			roots.clone()
		} else {
			[]string{}
		}
		scoped: has_output
		test:   test
	}
}

fn classpath_project_root(path &string) ?string {
	mut ancestor := path.clone()
	for {
		relative := strip_path_prefix(path, &ancestor) or { '' }
		name := path_name(&ancestor)
		is_output := (name == 'target' && relative in ['classes', 'test-classes'])
			|| (name == 'build' && (relative == 'classes' || relative.starts_with('classes/') || relative == 'resources' || relative.starts_with('resources/')))
		if is_output { return path_parent(&ancestor) }
		ancestor = path_parent(&ancestor) or { break }
	}
	ancestor = path.clone()
	for {
		for marker in ['pom.xml', 'build.gradle', 'build.gradle.kts', '.project'] {
			file := path_join(&ancestor, &marker)
			if os.is_file(file) { return ancestor.clone() }
		}
		ancestor = path_parent(&ancestor) or { break }
	}
	return none
}

pub fn (scope &LaunchScope) includes(path &string) bool {
	if !scope.scoped { return true }
	normalized := launch_path(path)
	mut best := ''
	for root in scope.roots {
		if strip_path_prefix(&normalized, &root) != none && root.len > best.len {
			best = root.clone()
		}
	}
	if best == '' { return false }
	relative := strip_path_prefix(&normalized, &best) or { return false }
	parts := relative.split('/')
	mut test_source := false
	for i in 0 .. parts.len - 1 {
		if parts[i] == 'src' && parts[i + 1] == 'test' {
			test_source = true
			break
		}
	}
	return !test_source || (scope.test && best == scope.module)
}

pub fn launch_compile_errors(scope &LaunchScope, diagnostics []Diagnostic) ([]JavaCompileError, u32) {
	mut filtered := []Diagnostic{}
	for diagnostic in diagnostics {
		if scope.includes(&diagnostic.path) { filtered << diagnostic.clone() }
	}
	return compile_errors(filtered, max_launch_errors)
}

pub fn not_imported(err IError) bool {
	message := err.msg().to_lower()
	return message.contains('does not belong to any java project') || message.contains('not a java project') || message.contains('no project') || message.contains('cannot find')
}

pub fn missing_bundle(err IError) bool {
	message := err.msg().to_lower()
	return message.contains('no delegatecommandhandler') || message.contains('unsupported command') || message.contains('not supported')
}

struct BuildFileError {
	depth   int
	order   int
	message string
}

pub fn build_file_errors(diagnostics &[]Diagnostic, root &string, module &string) []string {
	mut records := []BuildFileError{}
	for i, diagnostic in diagnostics {
		if diagnostic.severity != 1 || path_name(&diagnostic.path) !in build_files { continue }
		directory := path_parent(&diagnostic.path) or { continue }
		if strip_path_prefix(module, &directory) == none { continue }
		message := launch_message(&diagnostic.message).trim_space().trim_right(':')
		path := strip_path_prefix(&diagnostic.path, root) or { diagnostic.path.clone() }
		records << BuildFileError{ depth: normalize_path(&diagnostic.path).split('/').len, order: i, message: '${path}: ${message}' }
	}
	records.sort_with_compare(fn (a &BuildFileError, b &BuildFileError) int {
		if a.depth != b.depth { return b.depth - a.depth }
		return a.order - b.order
	})
	mut out := []string{}
	for record in records { if record.message !in out { out << record.message.clone() } }
	return out
}

pub fn unresolved_build_plugin(message &string) ?string {
	prefix := 'Could not calculate build plan:'
	start := message.index(prefix) or { return none }
	rest := message[start + prefix.len..]
	unresolved := 'could not be resolved'
	mut reason := ''
	if end := rest.index(unresolved) {
		reason = rest[..end + unresolved.len].clone()
	} else {
		lines := rest.split_into_lines()
		reason = if lines.len > 0 { lines[0].clone() } else { rest.clone() }
	}
	return reason.trim_space().trim_right(':')
}

pub fn build_plan_failure(path &string, root &string, diagnostics &[]Diagnostic) ?Notification {
	if path_name(path) != 'pom.xml' { return none }
	for diagnostic in diagnostics {
		if diagnostic.severity != 1 { continue }
		reason := unresolved_build_plugin(&diagnostic.message) or { continue }
		relative := strip_path_prefix(path, root) or { path.clone() }
		return Notification{ key: reason.clone(), body: '${relative}: ${reason}. Java navigation and completion may not work in this module until Maven resolves it: ${build_plan_fix}' }
	}
	return none
}

pub fn logged_build_plan_failure(message &string) ?Notification {
	lines := message.split_into_lines()
	head := lines[..if lines.len < 2 { lines.len } else { 2 }].join('\n')
	reason := unresolved_build_plugin(&head) or { return none }
	return Notification{ key: reason.clone(), body: "${reason}. Maven can't build this project in the IDE, and Java navigation and completion may be incomplete until it resolves: ${build_plan_fix}" }
}

pub fn gradle_sync_failure(message &string) ?Notification {
	lines := message.split_into_lines()
	if lines.len == 0 { return none }
	prefix := 'Synchronize project '
	start := lines[0].index(prefix) or { return none }
	rest := lines[0][start + prefix.len..]
	end := rest.index(' failed due to ') or { return none }
	project := rest[..end].clone()
	mut cause := ''
	mut found_cause := false
	for i := lines.len - 1; i >= 0; i-- {
		line := lines[i].trim_left(' \t')
		if line.starts_with('Caused by: ') {
			cause = line[11..].clone()
			found_cause = true
			break
		}
	}
	if !found_cause && lines.len > 1 { cause = lines[1].clone() }
	if split := cause.index(': ') {
		class := cause[..split]
		if class.contains('.') && !class.contains_any(' \t\r\n') {
			cause = cause[split + 2..].clone()
		}
	}
	cause = cause.trim_space()
	if cause.starts_with('at ') { cause = '' }
	characters := cause.runes()
	if characters.len > 500 { cause = characters[..500].string() + '…' }
	mut body := 'Gradle could not sync ${project}. Java code insight may not work until the build syncs. Fix the build, then reload the Gradle project.'
	if cause != '' { body += ' Cause: ${cause}' }
	return Notification{ key: project.clone(), body: body }
}
