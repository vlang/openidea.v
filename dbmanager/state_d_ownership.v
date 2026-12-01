module dbmanager

import os
import sync.arc
import time

pub const max_meta_rows = u64(100000)
pub const max_schema_completion_rows = u64(1000000)
const source_edit_gate = new_edit_gate()

fn new_edit_gate() chan bool {
	gate := chan bool{cap: 1}
	gate <- true
	return gate
}

struct PoolEntry {
	id   string
	pool Pool
}

struct ManagerState {
mut:
	global_scope           ?StoreScope
	session_passwords      map[string]string
	sessions               map[string]u64
	pools                  []PoolEntry
	generations            map[string]u64
	on_disk                []DataSource
	watching               bool
	local_external_tunnels bool
}

struct HistoryRecord implements IClone {
	source string
	entry  HistoryEntry
}

struct HistoryQueue {
mut:
	records  []HistoryRecord
	stopping bool
}

struct ManagerCell implements Drop {
	root          string
	passwords     string
	history       string
	catalogs      string
	services      arc.Arc[DependencyCell]
	state         chan ManagerState
	recorder      chan HistoryQueue
	recorder_wake chan bool
	recorder_done chan bool
}

pub struct DbManager implements IClone, Drop {
	cell arc.Arc[ManagerCell]
}

pub fn new(root string, passwords string, history string) DbManager {
	return with_dependencies(root, passwords, history, Dependencies{})
}

pub fn with_dependencies(root string, passwords string, history string, services Dependencies) DbManager {
	deps := arc.new(DependencyCell{ value: services })
	state := chan ManagerState{cap: 1}
	state <- ManagerState{}
	records := chan HistoryQueue{cap: 1}
	records <- HistoryQueue{}
	wake := chan bool{cap: 1}
	done := chan bool{cap: 1}
	parent := os.dir(history.clone())
	catalogs := os.join_path(if parent == '' { root.clone() } else { parent.clone() }, 'db-catalogs')
	spawn record_history(deps.clone(), StoreScope{ path: history.clone(), root: root.clone() }, records, wake, done)
	return DbManager{ cell: arc.new(ManagerCell{ root: root, passwords: passwords, history: history, catalogs: catalogs, services: deps, state: state, recorder: records, recorder_wake: wake, recorder_done: done }) }
}

fn record_history(owner arc.Arc[DependencyCell], scope StoreScope, queue chan HistoryQueue, wake chan bool, done chan bool) {
	mut services := owner
	defer {
		services.drop()
		done <- true
	}
	for {
		_ := <-wake
		mut pending := <-queue
		records := pending.records.clone()
		pending.records = []HistoryRecord{}
		stopping := pending.stopping
		queue <- pending
		d := &services.get().value
		for record in records {
			d.history_add(&d.context, &scope, &record.source, &record.entry) or {}
		}
		if stopping { break }
	}
}

fn notify_recorder(wake chan bool) {
	select {
		wake <- true {
		}
		else {
		}
	}
}

pub fn (m &DbManager) clone() DbManager { return DbManager{ cell: m.cell.clone() } }

pub fn (mut m DbManager) drop() { m.cell.drop() }

fn (mut c ManagerCell) drop() {
	mut history := <-c.recorder
	history.stopping = true
	c.recorder <- history
	notify_recorder(c.recorder_wake)
	_ := <-c.recorder_done
	_ := <-c.recorder
	c.recorder.close()
	c.recorder_wake.close()
	c.recorder_done.close()
	mut st := <-c.state
	d := &c.services.get().value
	for key, session in st.sessions {
		d.session(&d.context, &SessionRequest{ kind: .rollback_release, target: key.clone(), session: session }) or {}
	}
	for i in 0 .. st.pools.len { st.pools[i].pool.drop() }
	st.pools = []PoolEntry{}
	st.session_passwords = map[string]string{}
	st.on_disk = []DataSource{}
	st.sessions = map[string]u64{}
	st.generations = map[string]u64{}
	c.state.close()
	c.services.drop()
}

fn (m &DbManager) deps() &Dependencies { return &m.cell.get().services.get().value }

fn (m &DbManager) project_scope() StoreScope {
	return StoreScope{ path: m.cell.get().passwords.clone(), root: m.cell.get().root.clone() }
}

fn (m &DbManager) global_scope() ?StoreScope {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	if scope := st.global_scope { return scope.clone() }
	return none
}

pub fn (m &DbManager) with_global_sources(directory string) DbManager {
	mut st := <-m.cell.get().state
	st.global_scope = StoreScope{ path: m.cell.get().passwords.clone(), root: directory, global: true }
	m.cell.get().state <- st
	return m.clone()
}

pub fn (m &DbManager) with_local_external_tunnels(enabled bool) DbManager {
	mut st := <-m.cell.get().state
	st.local_external_tunnels = enabled
	m.cell.get().state <- st
	return m.clone()
}

fn (m &DbManager) local_external_tunnels() bool {
	mut st := <-m.cell.get().state
	value := st.local_external_tunnels
	m.cell.get().state <- st
	return value
}

struct PoolCell implements Drop {
	spec     PoolSpec
	services arc.Arc[DependencyCell]
}

pub struct Pool implements IClone, Drop {
	cell arc.Arc[PoolCell]
}

fn make_pool(spec PoolSpec, services arc.Arc[DependencyCell]) Pool {
	return Pool{ cell: arc.new(PoolCell{ spec: spec, services: services }) }
}

pub fn (p &Pool) clone() Pool { return Pool{ cell: p.cell.clone() } }

pub fn (mut p Pool) drop() { p.cell.drop() }

fn (mut p PoolCell) drop() {
	d := &p.services.get().value
	d.pool_release(&d.context, p.spec.handle)
	p.services.drop()
}

fn (p &Pool) spec() &PoolSpec { return &p.cell.get().spec }

fn (p &Pool) deps() &Dependencies { return &p.cell.get().services.get().value }

fn (p &Pool) driver() DbDriver { return p.spec().driver }

fn (p &Pool) rows(statement &string, cap u64) ![][]Cell {
	d := p.deps()
	return d.rows(&d.context, p.spec().handle, statement, cap)
}

fn (p &Pool) metadata(arguments []string) ![][]Cell {
	d := p.deps()
	return d.metadata(&d.context, p.spec().handle, &arguments)
}

fn (p &Pool) query(request &QueryRequest, cancel &CancellationToken) !QueryResult {
	d := p.deps()
	return d.query(&d.context, p.spec().handle, request, cancel)
}

fn (p &Pool) close() {
	d := p.deps()
	d.pool_close(&d.context, p.spec().handle) or {}
}

// Connection-slot routing is imported from route.rs. The manager retains each
// published pool owner, so callbacks never outlive their owning context.
fn (m &DbManager) pool(id &string) !Pool {
	source_id, _ := split_target(id)
	mut st := <-m.cell.get().state
	source_generation := st.generations[source_id]
	target_generation := st.generations[*id]
	for i in 0 .. st.pools.len {
		if st.pools[i].id == *id {
			pool := st.pools[i].pool.clone()
			m.cell.get().state <- st
			return pool
		}
	}
	m.cell.get().state <- st
	source := m.source(id)!
	password := m.password(&source)
	d := m.deps()
	spec := d.connection(&d.context, id, &source, password)!
	mut candidate := make_pool(spec, m.cell.get().services.clone())
	defer { candidate.drop() }
	mut publish := <-m.cell.get().state
	if publish.generations[source_id] != source_generation || publish.generations[*id] != target_generation {
		m.cell.get().state <- publish
		candidate.close()
		return failure(.cancelled, 'database connection was invalidated while opening')
	}
	for i in 0 .. publish.pools.len {
		if publish.pools[i].id == *id {
			existing := publish.pools[i].pool.clone()
			m.cell.get().state <- publish
			return existing
		}
	}
	publish.pools << PoolEntry{ id: id.clone(), pool: candidate.clone() }
	m.cell.get().state <- publish
	return candidate.clone()
}

fn (m &DbManager) opened_pool(id &string) ?Pool {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	for i in 0 .. st.pools.len { if st.pools[i].id == *id { return st.pools[i].pool.clone() } }
	return none
}

pub fn (m &DbManager) is_connected(id &string) bool {
	mut st := <-m.cell.get().state
	defer { m.cell.get().state <- st }
	for i in 0 .. st.pools.len { if st.pools[i].id == *id { return true } }
	return false
}

fn (m &DbManager) disconnect(id &string, whole_source bool) {
	mut st := <-m.cell.get().state
	st.generations[id.clone()] = st.generations[*id] + 1
	mut retired := []Pool{}
	mut sessions := []u64{}
	mut kept := []PoolEntry{}
	for i in 0 .. st.pools.len {
		key, _ := split_target(&st.pools[i].id)
		if st.pools[i].id == *id || (whole_source && key == *id) {
			retired << st.pools[i].pool.clone()
		} else {
			kept << PoolEntry{ id: st.pools[i].id.clone(), pool: st.pools[i].pool.clone() }
		}
		st.pools[i].pool.drop()
	}
	st.pools = kept
	for key, value in st.sessions {
		source, _ := split_target(&key)
		if key == *id || (whole_source && source == *id) {
			sessions << value
			st.sessions.delete(key)
		}
	}
	m.cell.get().state <- st
	d := m.deps()
	for session in sessions { m.end_session(session) }
	for i in 0 .. retired.len {
		retired[i].close()
		retired[i].drop()
	}
	d.disconnect(&d.context, id, whole_source)
}

fn (m &DbManager) end_session(session u64) {
	d := m.deps()
	d.session(&d.context, &SessionRequest{ kind: .rollback_release, session: session }) or {}
}

pub fn keep_alive(pool &Pool, every time.Duration) {
	if every <= 0 { return }
	spawn keep_alive_worker(pool.cell.downgrade(), every)
}

fn keep_alive_worker(owner arc.Weak[PoolCell], every time.Duration) {
	mut weak := owner
	defer { weak.drop() }
	started := time.sys_mono_now()
	// The Rust worker consumes the interval's immediate first tick before pinging.
	mut next_tick := keep_alive_next_deadline(started, started, every)
	for {
		mut now := time.sys_mono_now()
		for now < next_tick {
			time.sleep(time.Duration(next_tick - now))
			now = time.sys_mono_now()
		}
		// Advance when the tick is consumed, before the ping takes any time.
		next_tick = keep_alive_next_deadline(next_tick, now, every)
		mut strong := weak.upgrade() or { return }
		d := &strong.get().services.get().value
		handle := strong.get().spec.handle
		if d.pool_closed(&d.context, handle) {
			strong.drop()
			return
		}
		d.pool_ping(&d.context, handle) or {}
		strong.drop()
	}
}

fn keep_alive_next_deadline(scheduled u64, observed u64, every time.Duration) u64 {
	// Tokio Interval::poll_tick keeps the original cadence for up to 5 ms of
	// timer jitter; MissedTickBehavior::Delay reschedules from a later tick.
	if observed > scheduled && observed - scheduled > u64(5 * time.millisecond) {
		return observed + u64(every)
	}
	return scheduled + u64(every)
}

fn (p &Pool) rows_text(statement string, cap u64) ![][]Cell { return p.rows(&statement, cap) }

fn (m &DbManager) history_scope() StoreScope {
	return StoreScope{ path: m.cell.get().history.clone(), root: m.cell.get().root.clone() }
}

fn (m &DbManager) catalog_scope() StoreScope {
	return StoreScope{ path: m.cell.get().catalogs.clone(), root: m.cell.get().root.clone() }
}
