@[has_globals]
module toolsmanager

import sync
import sync.arc
import time

struct Outcome implements IClone {
	ok      bool
	info    ToolInfo
	failure ToolError
}

fn (r &Outcome) clone() Outcome {
	return Outcome{ ok: r.ok, info: r.info.clone(), failure: r.failure.clone() }
}

fn (r &Outcome) result() !ToolInfo {
	if !r.ok { return r.failure.clone() }
	return r.info.clone()
}

struct EventPacket {
	present bool
	event   InstallEvent
}

struct SlotState {
mut:
	listeners []chan EventPacket
	result    []Outcome
}

struct SlotCell implements Drop {
	id     u64
	cancel CancellationToken
	state  chan SlotState
}

fn (mut c SlotCell) drop() {
	c.cancel.drop()
	mut state := <-c.state
	for listener in state.listeners { listener.close() }
	state.listeners = []chan EventPacket{}
	state.result = []Outcome{}
	c.state.close()
}

@[heap]
struct InstallSlot implements IClone, Drop {
	cell arc.Arc[SlotCell]
}

fn (s &InstallSlot) clone() InstallSlot { return InstallSlot{ cell: s.cell.clone() } }

fn (mut s InstallSlot) drop() { s.cell.drop() }

fn (s &InstallSlot) snapshot() ?Outcome {
	state := <-s.cell.get().state
	result := if state.result.len > 0 { ?Outcome(state.result[0].clone()) } else { ?Outcome(none) }
	s.cell.get().state <- state
	return result
}

fn (s &InstallSlot) broadcast(event &InstallEvent) {
	mut state := <-s.cell.get().state
	mut keep := []chan EventPacket{}
	for listener in state.listeners {
		owned := EventPacket{ present: true, event: event.clone() }
		select {
			listener <- owned {
				keep << listener
			}
			else {
				listener.close()
			}
		}
	}
	state.listeners = keep
	s.cell.get().state <- state
}

fn (s &InstallSlot) finish(result Outcome) {
	mut state := <-s.cell.get().state
	if state.result.len == 0 { state.result << result }
	for listener in state.listeners { listener.close() }
	state.listeners = []chan EventPacket{}
	s.cell.get().state <- state
}

struct Installing {
mut:
	mutex &sync.Mutex = unsafe { nil }
	slots map[string]InstallSlot
	next  u64
}

struct Exclusive {
mut:
	mutex &sync.Mutex = unsafe { nil }
	names map[string]bool
}

__global installing = &Installing{ mutex: sync.new_mutex() }
__global exclusive = &Exclusive{ mutex: sync.new_mutex() }

pub struct InstallGuard implements Drop {
mut:
	name   string
	active bool
}

pub fn acquire_install_guard(name &string) !InstallGuard {
	mut state := exclusive
	state.mutex.lock()
	defer { state.mutex.unlock() }
	if *name in state.names {
		return failure(.already_exists, '${*name} is already being installed')
	}
	state.names[name.clone()] = true
	return InstallGuard{ name: name.clone(), active: true }
}

pub fn (mut g InstallGuard) drop() {
	if !g.active { return }
	mut state := exclusive
	state.mutex.lock()
	state.names.delete(g.name)
	state.mutex.unlock()
	g.active = false
	g.name = ''.to_owned()
}

struct SlotClaim {
	slot  InstallSlot
	owner bool
}

fn install_slot(name &string, cancel &CancellationToken) SlotClaim {
	mut state := installing
	state.mutex.lock()
	defer { state.mutex.unlock() }
	if *name in state.slots { return SlotClaim{ slot: state.slots[*name].clone(), owner: false } }
	state.next++
	gate := chan SlotState{cap: 1}
	gate <- SlotState{}
	slot := InstallSlot{ cell: arc.new(SlotCell{ id: state.next, cancel: cancel.clone(), state: gate }) }
	state.slots[name.clone()] = slot.clone()
	return SlotClaim{ slot: slot, owner: true }
}

fn release_install_slot(name &string, slot &InstallSlot) {
	mut state := installing
	state.mutex.lock()
	defer { state.mutex.unlock() }
	if *name in state.slots && state.slots[*name].cell.get().id == slot.cell.get().id {
		state.slots.delete(*name)
	}
}

fn is_installing(name &string) bool {
	mut state := installing
	state.mutex.lock()
	defer { state.mutex.unlock() }
	return *name in state.slots
}

fn drain_events(events chan EventPacket, sink &Sink) {
	for events.len > 0 {
		packet := <-events or { return }
		if packet.present { sink.emit(&packet.event) }
	}
}

fn join_install(slot &InstallSlot, cancel &CancellationToken, sink &Sink) !ToolInfo {
	if result := slot.snapshot() { return result.result()! }
	events := chan EventPacket{cap: 256}
	mut state := <-slot.cell.get().state
	state.listeners << events
	slot.cell.get().state <- state
	line(sink, 'Joined the install already in progress…')
	if result := slot.snapshot() {
		drain_events(events, sink)
		return result.result()!
	}
	for {
		select {
			event := <-events {
				if event.present { sink.emit(&event.event) }
			}
			100 * time.millisecond {
			}
		}
		if cancel.is_cancelled() { slot.cell.get().cancel.cancel() }
		if result := slot.snapshot() {
			drain_events(events, sink)
			return result.result()!
		}
		if events.closed { break }
	}
	if result := slot.snapshot() { return result.result()! }
	return failure(.internal, 'install finished without a result')
}

struct FanSink['a] {
	owner &'a Sink
	slot  &'a InstallSlot
}

fn (f &FanSink) emit(event &InstallEvent) {
	f.owner.emit(event)
	f.slot.broadcast(event)
}
