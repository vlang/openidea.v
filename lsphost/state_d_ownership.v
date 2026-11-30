module lsphost

import sync.arc
import lspmanager

struct ProjectState {
mut:
	completion []CompletionSession
	snapshots  map[u64]Snapshot
}

struct ProjectCell implements Drop {
mut:
	root          string
	window        string
	content_roots []string
	trusted       bool
	kotlin_bridge bool
	manager       lspmanager.LspManager
	services      Services
	state         chan ProjectState
}

pub struct Project implements IClone, Drop {
	cell arc.Arc[ProjectCell]
}

pub struct ProjectConfig implements IClone {
pub:
	root          string
	window        string
	content_roots []string
	trusted       bool
	kotlin_bridge bool
	services      Services
}

pub fn new_project(config ProjectConfig, manager lspmanager.LspManager) Project {
	state := chan ProjectState{cap: 1}
	state <- ProjectState{}
	return Project{ cell: arc.new(ProjectCell{ root: config.root.clone(), window: config.window.clone(), content_roots: config.content_roots.clone(), trusted: config.trusted, kotlin_bridge: config.kotlin_bridge, services: config.services.clone(), manager: manager, state: state }) }
}

pub fn (p &Project) clone() Project { return Project{ cell: p.cell.clone() } }

pub fn (mut p Project) drop() { p.cell.drop() }

fn (mut c ProjectCell) drop() {
	state := <-c.state
	drop_owned(state)
	c.state.close()
	c.manager.drop()
	c.root = ''.to_owned()
	c.window = ''.to_owned()
	c.content_roots = []string{}
	c.services.drop()
	c.services = Services{}
}

pub fn (p &Project) root() string { return p.cell.get().root.clone() }

pub fn (p &Project) window() string { return p.cell.get().window.clone() }

pub fn (p &Project) require_trust() ! {
	if !p.cell.get().trusted {
		return failure(.unavailable, 'Project is in Restricted Mode. Trust the project to enable execution.')
	}
}

pub fn (p &Project) put_snapshot(snapshot Snapshot) {
	mut state := <-p.cell.get().state
	state.snapshots[snapshot.doc] = snapshot
	p.cell.get().state <- state
}

pub fn (p &Project) remove_snapshot(doc u64) {
	mut state := <-p.cell.get().state
	state.snapshots.delete(doc)
	p.cell.get().state <- state
}

pub fn (p &Project) snapshot(doc u64) !Snapshot {
	state := <-p.cell.get().state
	mut found := []Snapshot{}
	if doc in state.snapshots { found << state.snapshots[doc].clone() }
	p.cell.get().state <- state
	if found.len > 0 { return found[0].clone() }
	cancel := new_cancellation_token()
	reply := p.document(DocumentRequest{ op: .snapshot, doc: doc }, &cancel) or { return err }
	return reply.snapshot.clone()
}

fn (p &Project) version(doc u64) !u32 {
	s := p.snapshot(doc) or { return err }
	return s.version
}

fn (p &Project) by_path(path &string) ?Snapshot {
	state := <-p.cell.get().state
	mut found := []Snapshot{}
	for _, s in state.snapshots {
		if s.path == *path {
			found << s.clone()
			break
		}
	}
	p.cell.get().state <- state
	if found.len > 0 { return found[0].clone() }
	cancel := new_cancellation_token()
	r := p.document(DocumentRequest{ op: .by_path, path: path.clone() }, &cancel) or { return none }
	if !r.found { return none }
	return r.snapshot.clone()
}

fn (p &Project) document(request DocumentRequest, token &CancellationToken) !DocumentReply {
	mut q := request.clone()
	q.root = p.root()
	q.window = p.window()
	return p.cell.get().services.call_document(&q, token) or { return err }
}

fn (p &Project) server(request ServerRequest, token &CancellationToken) !ServerReply {
	return p.cell.get().services.call_server(p, &request, token) or { return err }
}

fn (p &Project) external(request ExternalRequest, token &CancellationToken) !ExternalReply {
	mut q := request.clone()
	q.root = p.root()
	q.window = p.window()
	return p.cell.get().services.call_external(p, &q, token) or { return err }
}

fn (p &Project) plugin(request PluginRequest, token &CancellationToken) !PluginReply {
	mut q := request.clone()
	q.root = p.root()
	q.window = p.window()
	return p.cell.get().services.call_plugin(&q, token) or { return err }
}

fn (p &Project) completion_session() ?CompletionSession {
	state := <-p.cell.get().state
	session := state.completion.clone()
	p.cell.get().state <- state
	if session.len == 0 { return none }
	return session[0].clone()
}

fn (p &Project) set_completion_session(session []CompletionSession) {
	mut state := <-p.cell.get().state
	state.completion = session
	p.cell.get().state <- state
}

fn (p &Project) update_incomplete(previous &[]string, fresh []string) {
	mut state := <-p.cell.get().state
	if state.completion.len > 0 && state.completion[0].incomplete == *previous {
		state.completion[0].incomplete = fresh
	}
	p.cell.get().state <- state
}

struct HostState {
mut:
	projects map[string]Project
	requests map[u64]CancellationToken
}

struct HostCell implements Drop {
mut:
	state chan HostState
}

pub struct Host implements IClone, Drop {
	cell arc.Arc[HostCell]
}

pub fn new() Host {
	state := chan HostState{cap: 1}
	state <- HostState{}
	return Host{ cell: arc.new(HostCell{ state: state }) }
}

pub fn (h &Host) clone() Host { return Host{ cell: h.cell.clone() } }

pub fn (mut h Host) drop() { h.cell.drop() }

fn (mut c HostCell) drop() {
	mut state := <-c.state
	// Generic nested Arc cleanup is explicit for the pinned ownership generator.
	for _, mut p in state.projects { p.drop() }
	for _, mut token in state.requests {
		token.cancel()
		token.drop()
	}
	state.projects = map[string]Project{}
	state.requests = map[u64]CancellationToken{}
	c.state.close()
}

pub fn (h &Host) add_project(project Project) {
	key := project.window()
	mut state := <-h.cell.get().state
	state.projects[key] = project
	h.cell.get().state <- state
}

pub fn (h &Host) project(window &string) !Project {
	state := <-h.cell.get().state
	if *window !in state.projects {
		h.cell.get().state <- state
		return failure(.not_found, 'no project for window ${*window}')
	}
	project := state.projects[*window].clone()
	h.cell.get().state <- state
	return project
}

pub fn (h &Host) projects() []Project {
	state := <-h.cell.get().state
	mut out := []Project{}
	for key in state.projects.keys() { out << state.projects[key].clone() }
	h.cell.get().state <- state
	return out
}

pub fn (h &Host) begin_request(request u64) CancellationToken {
	token := new_cancellation_token()
	mut state := <-h.cell.get().state
	state.requests[request] = token.clone()
	h.cell.get().state <- state
	return token
}

pub fn (h &Host) end_request(request u64) {
	mut state := <-h.cell.get().state
	state.requests.delete(request)
	h.cell.get().state <- state
}

pub fn (h &Host) cancel_request(request u64) {
	state := <-h.cell.get().state
	if request in state.requests { state.requests[request].cancel() }
	h.cell.get().state <- state
}

pub fn (h &Host) active_requests() int {
	state := <-h.cell.get().state
	n := state.requests.len
	h.cell.get().state <- state
	return n
}
