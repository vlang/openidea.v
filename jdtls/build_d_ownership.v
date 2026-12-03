module jdtls

import x.json2

pub struct JavaExternalBuild implements Drop {
mut:
	manager Manager
	server  Server
	active  bool
}

// Explicit drop is idempotent. Settings are fetched after clearing suspension,
// so changes made while the external compiler runs are preserved on restoration.
pub fn (mut guard JavaExternalBuild) drop() {
	if !guard.active { return }
	guard.active = false
	guard.manager.cell.get().host.suspend_autobuild(&guard.server, false) or {}
	current := guard.manager.cell.get().host.server(guard.server.id) or { guard.server.clone() }
	settings := all_settings(&current.config)
	guard.manager.cell.get().host.notify(&guard.server, &rpc_configuration, object({
		'settings': settings
	})) or {}
	guard.manager.cell.get().host.release_build(&guard.server)
	guard.server = Server{}
	guard.manager.drop()
}

pub fn (m &Manager) java_external_build(path &string, cancel &CancellationToken) !JavaExternalBuild {
	server := m.jdtls(path, cancel) or { return err }
	m.cell.get().host.acquire_build(&server, cancel) or { return err }
	if cancel.is_cancelled() {
		m.cell.get().host.release_build(&server)
		return cancelled()
	}
	m.cell.get().host.suspend_autobuild(&server, true) or {
		m.cell.get().host.release_build(&server)
		return err
	}
	mut guard := JavaExternalBuild{ manager: m.clone(), server: server.clone(), active: true }
	current := m.cell.get().host.server(server.id) or {
		guard.drop()
		return err
	}
	settings := all_settings(&current.config)
	m.cell.get().host.notify(&server, &rpc_configuration, object({
		'settings': settings
	})) or {
		guard.drop()
		return err
	}
	return guard
}

pub fn (m &Manager) java_build(path &string, full bool, cancel &CancellationToken) !JavaBuildStatus {
	server := m.jdtls(path, cancel) or { return err }
	m.cell.get().host.acquire_build(&server, cancel) or { return err }
	defer { m.cell.get().host.release_build(&server) }
	mut result := m.jdtls_request(path, &rpc_build, json2.Any(full), build_timeout, cancel) or { return err }
	current := m.jdtls(path, cancel) or { return err }
	changed := m.java_configure_compiler(&current, cancel) or { return err }
	options := compiler_defaults(&current.config)
	recheck := (as_i64(&result) or { i64(0) }) == 2 && as_object(&options).len > 0
	if changed || recheck {
		result = m.jdtls_request(path, &rpc_build, json2.Any(full), build_timeout, cancel) or { return err }
	}
	return java_build_status_from_code(as_i64(&result) or { i64(0) })
}

pub fn (m &Manager) java_classpath(path &string, test bool, cancel &CancellationToken) !JavaClasspath {
	uri := path_to_uri(path)
	options := object({
		'scope': json2.Any(if test { 'test' } else { 'runtime' })
	})
	value := m.jdtls_project_command(path, &command_get_classpaths, [json2.Any(uri),
		json2.Any(options.str())], cancel) or { return err }
	return parse_classpaths(&value)
}

pub fn (m &Manager) java_vm_location(path &string, cancel &CancellationToken) !StringOption {
	uri := path_to_uri(path)
	value := m.jdtls_project_command(path, &command_get_settings, [json2.Any(uri),
		json2.Any([json2.Any('org.eclipse.jdt.ls.core.vm.location')])], cancel) or { return err }
	return StringOption{ value: parse_vm_location(&value) }
}

struct LaunchContext {
mut:
	classpath     JavaClasspath
	has_classpath bool
	java_home     ?string
}

fn (m &Manager) launch_context(module &string, test bool, build ?JavaBuildStatus, lock_held bool, cancel &CancellationToken) !LaunchContext {
	server := m.jdtls(module, cancel) or { return err }
	if !lock_held { m.cell.get().host.acquire_build(&server, cancel) or { return err } }
	defer { if !lock_held { m.cell.get().host.release_build(&server) } }
	mut context := LaunchContext{}
	classpath := m.java_classpath(module, test, cancel) or {
		if is_cancelled_error(err) || is_build_problem(err) { return err }
		problem := m.unconfigured_module(module, cancel) or { return err }
		if value := problem.value { return value }
		status := build or { JavaBuildStatus.succeeded }
		if status !in [.with_errors, .failed] { return err }
		// Failed builds retain diagnostics even when no classpath can be resolved.
		home := m.java_vm_location(module, cancel) or {
			if is_cancelled_error(err) { return err }
			return context
		}
		context.java_home = home.value
		return context
	}
	context.classpath = classpath
	context.has_classpath = true
	home := m.java_vm_location(module, cancel) or {
		if is_cancelled_error(err) { return err }
		return context
	}
	context.java_home = home.value
	return context
}

pub fn (m &Manager) java_launch(module &string, test bool, build bool, full_build bool, build_lock_held bool, cancel &CancellationToken) !JavaLaunchInfo {
	mut outcome := ?JavaBuildStatus(none)
	if build { outcome = m.java_build(module, full_build, cancel) or { return err } }
	if (outcome or { JavaBuildStatus.succeeded }) == .cancelled { return cancelled() }
	mut context := m.launch_context(module, test, outcome, build_lock_held, cancel) or { return err }
	mut missing := []string{}
	if outcome != none && context.has_classpath && !full_build && !build_lock_held {
		server := m.jdtls(module, cancel) or { return err }
		mut state := <-m.cell.get().state
		absent := (state.absent_outputs[server.id] or { []string{} }).clone()
		m.cell.get().state <- state
		for path in missing_outputs(&context.classpath, &m.cell.get().root) {
			if path !in absent { missing << path.clone() }
		}
	}
	if missing.len > 0 {
		rebuilt := m.java_build(module, true, cancel) or { return err }
		if rebuilt == .cancelled { return cancelled() }
		outcome = rebuilt
		server := m.jdtls(module, cancel) or { return err }
		m.refresh_launch_classpath(mut context, &server, module, test, cancel) or { return err }
		if context.has_classpath {
			absent := missing_outputs(&context.classpath, &m.cell.get().root)
			mut state := <-m.cell.get().state
			mut known := (state.absent_outputs[server.id] or { []string{} }).clone()
			for path in absent { if path !in known { known << path.clone() } }
			state.absent_outputs[server.id] = known
			m.cell.get().state <- state
		}
	}
	mut errors := []JavaCompileError{}
	mut count := u32(0)
	mut scoped := false
	status := outcome or { JavaBuildStatus.succeeded }
	if status in [.with_errors, .failed] || (outcome == none && build_lock_held) {
		cp := if context.has_classpath {
			?JavaClasspath(context.classpath.clone())
		} else {
			?JavaClasspath(none)
		}
		scope := new_launch_scope(module, test, cp)
		scoped = scope.scoped
		found, total := m.java_compile_errors(module, &scope, cancel) or { return err }
		errors = found.clone()
		count = total
	}
	if outcome == none && build_lock_held && count > 0 {
		outcome = JavaBuildStatus.with_errors
	} else if status == .with_errors && count == 0 && scoped {
		outcome = JavaBuildStatus.succeeded
	}
	mut separator := ':'
	$if windows {
		separator = ';'
	}
	return JavaLaunchInfo{
		build:               outcome
		project_root:        context.classpath.project_root
		class_paths:         context.classpath.class_paths
		module_paths:        context.classpath.module_paths
		path_list_separator: separator
		java_home:           context.java_home
		errors:              errors
		error_count:         count
	}
}

fn (m &Manager) refresh_launch_classpath(mut context LaunchContext, server &Server, module &string, test bool, cancel &CancellationToken) ! {
	m.cell.get().host.acquire_build(server, cancel) or { return err }
	defer { m.cell.get().host.release_build(server) }
	fresh := m.java_classpath(module, test, cancel) or {
		if is_cancelled_error(err) { return err }
		return
	}
	context.classpath = fresh
	context.has_classpath = true
}

pub fn (m &Manager) java_compile_errors(module &string, scope &LaunchScope, cancel &CancellationToken) !([]JavaCompileError, u32) {
	server := m.jdtls(module, cancel) or { return err }
	mut diagnostics := m.cell.get().host.diagnostics(&server) or { return err }
	mut has_errors := false
	for diagnostic in diagnostics {
		if diagnostic.severity == 1 {
			has_errors = true
			break
		}
	}
	if !has_errors {
		m.cell.get().host.wait_diagnostics(&server, errors_wait, cancel) or {
			if is_cancelled_error(err) { return err }
		}
		diagnostics = m.cell.get().host.diagnostics(&server) or { return err }
	}
	if cancel.is_cancelled() { return cancelled() }
	return launch_compile_errors(scope, diagnostics)
}
