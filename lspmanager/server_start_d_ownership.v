module lspmanager

fn (m &LspManager) publish_starting(id u64, generation u64) bool {
	mut state := <-m.cell.get().state
	mut server := (state.servers[id] or {
		m.cell.get().state <- state
		return false
	}).clone()
	cancel := state.starting_status(mut server, generation) or {
		m.cell.get().state <- state
		return false
	}
	state.servers[id] = server
	m.cell.get().state <- state
	m.publish_server(id)
	return !cancel.is_cancelled()
}

fn (m &LspManager) register_launch(id u64, generation u64, config &LanguageServerConfig, launch &LaunchResult) ?Server {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut server := (state.servers[id] or { return none }).clone()
	if !server.is_live(generation) || !server.is_starting() || server.start_token.is_cancelled() {
		return none
	}
	server.set_effective_config(generation, config)
	server.set_resolved_binary(generation, launch.binary)
	server.peer = launch.peer
	server.pid = launch.pid
	state.servers[id] = server.clone()
	return server
}

fn (m &LspManager) record_start_error(id u64, generation u64, reason string) {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut server := (state.servers[id] or { return }).clone()
	if server.is_starting() && server.is_live(generation) {
		server.set_start_error(generation, reason)
		state.servers[id] = server
	}
}

fn (m &LspManager) register_initializing(id u64, diagnostic &Server) bool {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut server := (state.servers[id] or { return false }).clone()
	run := diagnostic.running_snapshot()
	if server.start_token.is_cancelled() || !server.set_initializing(&run) {
		return false
	}
	server.caps = run.caps.clone()
	state.servers[id] = server
	return true
}

fn (m &LspManager) publish_ready(id u64, generation u64) bool {
	mut state := <-m.cell.get().state
	mut server := (state.servers[id] or {
		m.cell.get().state <- state
		return false
	}).clone()
	if server.running_gen(generation) == none {
		m.cell.get().state <- state
		return false
	}
	state.refresh_busy_status(mut server)
	server.announce_ready(generation)
	state.servers[id] = server
	m.cell.get().state <- state
	m.publish_server(id)
	return true
}

enum TransientOperation {
	hold
	release
	take
}

fn (m &LspManager) update_transient(server u64, generation u64, path &string, op TransientOperation) bool {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut s := (state.servers[server] or { return false }).clone()
	if !s.is_live(generation) { return false }
	notify := match op {
		.hold { s.hold_transient(path, generation) }
		.release { s.release_transient(path, generation) }
		.take { s.take_transient(path, generation) }
	}
	state.servers[server] = s
	return notify
}

pub fn (m &LspManager) watch_transient(id u64, generation u64, path &string) ?TransientWatch {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut s := (state.servers[id] or { return none }).clone()
	if !s.is_live(generation) { return none }
	watch := s.watch_transient_diagnostics(path)
	state.servers[id] = s
	return watch
}

fn (m &LspManager) update_effective(id u64, generation u64, config &LanguageServerConfig) bool {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut server := (state.servers[id] or { return false }).clone()
	if !server.is_live(generation) { return false }
	server.set_effective_config(generation, config)
	state.servers[id] = server
	return true
}
