module jdtls

import x.json2

pub fn (m &Manager) archive_class(jar string, entry string, any_archive bool) !string {
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	m.jdtls(&m.cell.get().root, &cancel) or { return err }
	mut normalized := entry.clone()
	prefix := 'META-INF/versions/'
	if normalized.starts_with(prefix) {
		rest := normalized[prefix.len..]
		if separator := rest.index('/') { normalized = rest[separator + 1..].clone() }
	}
	if !normalized.ends_with('.class') { return failure(.not_found, 'expected a class file') }
	class := normalized[..normalized.len - 6]
	outer := class.all_before('$')
	query := outer.replace('/', '.')
	mut package := ''
	mut name := outer.clone()
	if separator := outer.last_index('/') {
		package = outer[..separator].replace('/', '.')
		name = outer[separator + 1..].clone()
	}
	result := m.cell.get().host.workspace_symbols(&query, &cancel) or { return err }
	chosen := m.cell.get().host.pick_class(&result, &jar, &package, &name, any_archive) or { return err }
	return chosen.value or { return failure(.not_found, 'jdtls could not resolve ${outer} in ${jar}') }
}

pub fn (m &Manager) java_class_file(path &string, archive ?ArchiveEntry) !string {
	if entry := archive {
		return m.archive_class(entry.jar.clone(), entry.entry.clone(), false) or { return err }
	}
	mut cancel := new_cancellation_token()
	defer { cancel.drop() }
	m.jdtls(&m.cell.get().root, &cancel) or { return err }
	return path_to_uri(path)
}

pub fn (m &Manager) java_debug_server(path &string) !u16 {
	value := m.jdtls_command(path, &command_start_debug, []json2.Any{}) or {
		if missing_bundle(err) {
			return failure(.unavailable, 'the Java debugger (java-debug) is not loaded into jdtls')
		}
		return err
	}
	settings := object({
		'debugSupportOnDecompiledSource': json2.Any('on')
		'hotCodeReplace':                 json2.Any('auto')
		'showStaticVariables':            json2.Any(false)
		'showQualifiedNames':             json2.Any(false)
		'showLogicalStructure':           json2.Any(true)
		'showToString':                   json2.Any(true)
		'maxStringLength':                json2.Any(0)
		'logLevel':                       json2.Any('WARNING')
	})
	m.jdtls_command(path, &command_debug_settings, [json2.Any(settings.str())]) or {}
	port := parse_port(&value) or { return failure(.protocol, 'unexpected debug server port: ${value}') }
	mut state := <-m.cell.get().state
	state.debug_servers[port] = path.clone()
	m.cell.get().state <- state
	return port
}

pub fn (m &Manager) java_debug_server_module(port u16) ?string {
	mut state := <-m.cell.get().state
	mut found := ?string(none)
	if value := state.debug_servers[port] { found = value.clone() }
	m.cell.get().state <- state
	return found
}
