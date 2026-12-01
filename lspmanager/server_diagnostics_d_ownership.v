module lspmanager

import sync.arc
import time
import x.json2

struct Transient implements IClone {
mut:
	holders    int
	generation u64
	taken      bool
	closed_at  ?u64
	watch      ?TransientWatch
}

struct TransientReport implements IClone {
pub mut:
	revision u64
	items    []json2.Any
	closed   bool
}

struct TransientWatchCell implements Drop {
mut:
	report chan TransientReport
}

fn (mut c TransientWatchCell) drop() {
	c.report.close()
}

pub struct TransientWatch implements IClone, Drop {
	cell arc.Arc[TransientWatchCell]
}

pub fn (w &TransientWatch) clone() TransientWatch {
	return TransientWatch{ cell: w.cell.clone() }
}

pub fn (mut w TransientWatch) drop() {
	w.cell.drop()
}

fn new_transient_watch() TransientWatch {
	report := chan TransientReport{cap: 1}
	report <- TransientReport{}
	return TransientWatch{ cell: arc.new(TransientWatchCell{ report: report }) }
}

pub fn (w &TransientWatch) snapshot() TransientReport {
	report := <-w.cell.get().report
	w.cell.get().report <- report.clone()
	return report
}

fn (w &TransientWatch) replace(items &[]json2.Any) {
	mut report := <-w.cell.get().report
	if !report.closed {
		report.revision++
		report.items = items.clone()
	}
	w.cell.get().report <- report
}

fn (w &TransientWatch) finish() {
	mut report := <-w.cell.get().report
	report.closed = true
	w.cell.get().report <- report
}

fn (t &Transient) in_grace(now u64) bool {
	if closed := t.closed_at {
		return elapsed_since(now, closed) < transient_grace
	}
	return false
}

fn (mut s Server) hold_transient(path &string, generation u64) bool {
	now := time.sys_mono_now()
	for key in s.transient.keys() {
		if existing := s.transient[key] {
			if existing.holders == 0 && !existing.in_grace(now) {
				s.transient.delete(key)
			}
		}
	}
	mut current := (s.transient[*path] or { Transient{} }).clone()
	if current.holders == 0 || current.generation != generation {
		if watch := current.watch { watch.finish() }
		s.transient[*path] = Transient{ holders: 1, generation: generation }
		return true
	}
	current.holders++
	s.transient[*path] = current
	return false
}

fn (mut s Server) release_transient(path &string, generation u64) bool {
	mut t := (s.transient[*path] or { return false }).clone()
	if t.holders == 0 || t.generation != generation {
		return false
	}
	t.holders--
	if t.holders > 0 {
		s.transient[*path] = t
		return false
	}
	if watch := t.watch { watch.finish() }
	if t.taken {
		s.transient.delete(*path)
		return false
	}
	t.watch = none
	t.closed_at = time.sys_mono_now()
	s.transient[*path] = t
	return true
}

fn (mut s Server) take_transient(path &string, generation u64) bool {
	mut t := (s.transient[*path] or { return false }).clone()
	open := t.holders > 0 && !t.taken && t.generation == generation
	if t.holders == 0 {
		s.transient.delete(*path)
	} else {
		if watch := t.watch { watch.finish() }
		t.taken = true
		t.watch = none
		s.transient[*path] = t
	}
	return open
}

pub fn (s &Server) suppresses_diagnostics(path &string) bool {
	if t := s.transient[*path] {
		return !t.taken && (t.holders > 0 || t.in_grace(time.sys_mono_now()))
	}
	return false
}

fn (mut s Server) watch_transient_diagnostics(path &string) TransientWatch {
	watch := new_transient_watch()
	if current := s.transient[*path] {
		mut t := current.clone()
		if previous := t.watch { previous.finish() }
		t.watch = watch.clone()
		s.transient[*path] = t
	} else {
		watch.finish()
	}
	return watch
}

fn (s &Server) redirect_transient_diagnostics(path &string, generation u64, version ?int, mut items []json2.Any) bool {
	t := s.transient[*path] or { return false }
	if t.taken || t.generation != generation {
		return false
	}
	if watch := t.watch {
		if (version or { 0 }) == 0 {
			watch.replace(&items)
			items.clear()
		}
	}
	return t.holders > 0 || t.in_grace(time.sys_mono_now())
}

struct Pulled implements IClone {
mut:
	result_id ?string
	items     []json2.Any
}

pub struct DiagnosticRecord implements IClone {
pub:
	path  string
	items []json2.Any
}

fn (mut s Server) set_diagnostics(path &string, items []json2.Any) []json2.Any {
	set_or_remove(mut s.pushed, path, items)
	return s.combine_diagnostics(path, false)
}

fn (mut s Server) set_obsolete_diagnostics(path &string, items []json2.Any) []json2.Any {
	set_or_remove(mut s.pushed, path, items)
	return s.combine_diagnostics(path, true)
}

fn (mut s Server) set_pulled(path &string, result_id ?string, items ?[]json2.Any) []json2.Any {
	mut report := (s.pulled[*path] or { Pulled{} }).clone()
	report.result_id = result_id
	if update := items {
		report.items = update.clone()
	}
	s.pulled[*path] = report
	return s.combine_diagnostics(path, false)
}

fn (mut s Server) clear_pulled(path &string) ?[]json2.Any {
	s.pulls.delete(*path)
	if *path !in s.pulled { return none }
	s.pulled.delete(*path)
	return s.combine_diagnostics(path, false)
}

pub fn (s &Server) pulled_result_id(path &string) ?string {
	report := s.pulled[*path] or { return none }
	return report.result_id
}

pub fn (m &LspManager) next_pull(server u64, generation u64, path &string) ?u64 {
	mut state := <-m.cell.get().state
	defer { m.cell.get().state <- state }
	mut s := (state.servers[server] or { return none }).clone()
	if !s.is_live(generation) { return none }
	id := state.next_pull
	state.next_pull++
	s.pulls[*path] = id
	state.servers[server] = s
	return id
}

pub fn (s &Server) is_latest_pull(path &string, id u64) bool {
	current := s.pulls[*path] or { return false }
	return current == id
}

fn (mut s Server) combine_diagnostics(path &string, obsolete bool) []json2.Any {
	pushed := s.pushed[*path] or { []json2.Any{} }
	mut items := pushed.clone()
	if report := s.pulled[*path] {
		for item in report.items {
			if !items.any(json_equal(&it, &item)) {
				items << j_clone(&item)
			}
		}
	}
	if !obsolete {
		s.published[*path] = time.sys_mono_now()
	}
	set_or_remove(mut s.diagnostics, path, items.clone())
	s.published_epoch++
	return items
}

pub fn (s &Server) last_published(path &string) ?u64 {
	published := s.published[*path] or { return none }
	return published
}

pub fn (s &Server) diagnostics_for(path &string) []json2.Any {
	items := s.diagnostics[*path] or { return []json2.Any{} }
	return items.clone()
}

pub fn (s &Server) diagnostics_snapshot() []DiagnosticRecord {
	mut result := []DiagnosticRecord{}
	for path, items in s.diagnostics {
		for item in items {
			result << DiagnosticRecord{ path: path.clone(), items: [j_clone(&item)] }
		}
	}
	return result
}

pub fn (s &Server) diagnostics_by_path() []DiagnosticRecord {
	mut result := []DiagnosticRecord{}
	for path, items in s.diagnostics {
		result << DiagnosticRecord{ path: path.clone(), items: items.clone() }
	}
	return result
}

fn (mut s Server) take_diagnostic_paths() []string {
	paths := s.diagnostics.keys()
	s.published.clear()
	s.pushed.clear()
	s.pulled.clear()
	s.pulls.clear()
	s.diagnostics.clear()
	return paths
}

fn set_or_remove(mut reports map[string][]json2.Any, path &string, items []json2.Any) {
	if items.len == 0 {
		reports.delete(*path)
	} else {
		reports[*path] = items.clone()
	}
}

fn (s &Server) diagnostics_event(path &string, items []json2.Any) Event {
	return Event{ kind: 'diagnostics', server: s.id, path: path.clone(), source: s.name.clone(), value: arr(items) }
}

// Publishes protocol diagnostics only for the current generation. A transient request
// can consume its own version-zero reports without updating the Problems view.
pub fn (m &LspManager) publish_diagnostics(id u64, generation u64, path &string, version ?int, items []json2.Any) {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if !s.is_live(generation) {
		m.cell.get().state <- state
		return
	}
	mut incoming := items.clone()
	if s.redirect_transient_diagnostics(path, generation, version, mut incoming) {
		m.cell.get().state <- state
		return
	}
	mut obsolete := false
	if published := version {
		for _, doc in state.docs {
			if doc.path == *path && doc.version > published && doc.servers.any(it.server == id && it.opened_gen == ?u64(generation)) {
				obsolete = true
				break
			}
		}
	}
	shown := if obsolete {
		s.set_obsolete_diagnostics(path, incoming.clone())
	} else {
		s.set_diagnostics(path, incoming.clone())
	}
	event := state.convert_diagnostics(&s, path, &shown)
	state.queue_event(event)
	state.servers[id] = s
	m.cell.get().state <- state
	m.publish_server(id)
}

pub fn (m &LspManager) publish_pulled(id u64, generation u64, pull u64, path &string, result_id ?string, items ?[]json2.Any) bool {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return false
	}).clone()
	if !s.is_live(generation) || !s.is_latest_pull(path, pull) {
		m.cell.get().state <- state
		return false
	}
	shown := s.set_pulled(path, result_id, items)
	event := state.convert_diagnostics(&s, path, &shown)
	state.queue_event(event)
	state.servers[id] = s
	m.cell.get().state <- state
	m.publish_server(id)
	return true
}

pub fn (m &LspManager) clear_pulled_diagnostics(id u64, generation u64, path &string) {
	mut state := <-m.cell.get().state
	mut s := (state.servers[id] or {
		m.cell.get().state <- state
		return
	}).clone()
	if s.is_live(generation) {
		if shown := s.clear_pulled(path) {
			event := state.convert_diagnostics(&s, path, &shown)
			state.queue_event(event)
		}
		state.servers[id] = s
	}
	m.cell.get().state <- state
	m.publish_server(id)
}

fn (mut state ManagerState) convert_diagnostics(server &Server, path &string, raw &[]json2.Any) Event {
	mut cache := map[string]CachedText{}
	if server.caps.encoding != .utf16 {
		for _, doc in state.docs {
			if doc.path == *path {
				cache[*path] = CachedText{ found: true, text: doc.text.clone() }
				break
			}
		}
	}
	mut converter := Conv{ enc: server.caps.encoding, cache: cache }
	mut items := []json2.Any{cap: raw.len}
	for item in *raw {
		items << diagnostic(mut converter, path, &item, &server.name)
	}
	return server.diagnostics_event(path, items)
}

fn (m &LspManager) receive_diagnostics(server &Server, params &json2.Any) {
	uri := j_text(params, 'uri') or { return }
	path, _ := lsp_uri_target(&uri)
	raw := array_field(params, 'diagnostics')
	version_value := field(params, 'version')
	version := if version_value is json2.Null { ?int(none) } else { ?int(integer(&version_value)) }
	m.publish_diagnostics(server.id, server.generation, &path, version, raw)
}

fn (m &LspManager) resend_diagnostic_path(id u64, generation u64, path &string) {
	mut state := <-m.cell.get().state
	if s := state.servers[id] {
		if s.is_live(generation) && *path in s.diagnostics {
			items := s.diagnostics_for(path)
			event := state.convert_diagnostics(&s, path, &items)
			state.queue_event(event)
		}
	}
	m.cell.get().state <- state
	m.publish_server(id)
}

pub fn (s &Server) diagnostics_epoch() u64 {
	return s.published_epoch
}

pub fn (m &LspManager) wait_diagnostics(id u64, generation u64, epoch u64, timeout time.Duration, cancel &CancellationToken) bool {
	started := time.sys_mono_now()
	for !cancel.is_cancelled() {
		s := m.server(id) or { return false }
		if !s.is_live(generation) { return false }
		if s.diagnostics_epoch() != epoch { return true }
		if elapsed_since(time.sys_mono_now(), started) >= timeout { return false }
		wait_server_tick(started, timeout)
	}
	return false
}
