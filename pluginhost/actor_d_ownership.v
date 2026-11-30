module pluginhost

import pluginapi
import sync
import sync.arc
import time

// Native mailbox for an external Wasm runtime. A runtime adapter must convert
// guest/host traps to ActorReply.trap before returning; native V panic aborts are
// not an exception mechanism. Mailbox state and request data remain V-owned.
struct ActorJob implements IClone, Drop {
mut:
	request CallRequest
	cancel  pluginapi.CancellationToken
	budget  time.Duration
	reply   chan ActorReply
	// Zero or one owned delivery. Indexed borrowing avoids a shallow temporary
	// destructor when the pinned ownership compiler unwraps a borrowed Option.
	deliveries []EventDelivery
}

fn (job &ActorJob) clone() ActorJob {
	mut deliveries := []EventDelivery{}
	for i in 0 .. job.deliveries.len { deliveries << job.deliveries[i].clone() }
	return ActorJob{ request: job.request.clone(), cancel: job.cancel.clone(), budget: job.budget, reply: job.reply, deliveries: deliveries }
}

fn (mut job ActorJob) drop() {
	job.deliveries = []EventDelivery{}
	job.cancel.drop()
	job.request = CallRequest{}
}

struct ActorState {
mut:
	alive     bool = true
	busy      bool
	last_used i64
	crash     ?string
	running   ?pluginapi.CancellationToken
	queue     []ActorJob
}

struct ActorCell implements Drop {
	id        u64
	state     chan ActorState
	stopped   arc.Atomic[bool]
	exited    arc.Atomic[bool]
	released  arc.Atomic[bool]
	worker_id arc.Atomic[u64]
	invoke    fn (u64, &CallRequest, &pluginapi.CancellationToken, time.Duration) ActorReply = missing_runtime_call
	release   fn (u64, bool) = dependency_runtime_stop
}

struct Actor implements IClone, Drop {
	cell arc.Arc[ActorCell]
}

fn (a &Actor) clone() Actor { return Actor{ cell: a.cell.clone() } }

fn (mut a Actor) drop() { a.cell.drop() }

fn (mut c ActorCell) drop() {
	state := <-c.state
	drop_owned(state)
	c.state.close()
	c.stopped.drop()
	c.exited.drop()
	c.released.drop()
	c.worker_id.drop()
}

fn new_actor(instance RuntimeInstance, services &Services) Actor {
	state := chan ActorState{cap: 1}
	state <- ActorState{ last_used: monotonic_now() }
	a := Actor{
		cell: arc.new(ActorCell{
			id:        instance.handle
			state:     state
			stopped:   arc.new_atomic(false)
			exited:    arc.new_atomic(false)
			released:  arc.new_atomic(false)
			worker_id: arc.new_atomic(u64(0))
			invoke:    services.runtime_call
			release:   services.runtime_stop
		})
	}
	worker := a.clone()
	spawn actor_worker(worker)
	return a
}

fn actor_worker(input Actor) {
	mut a := input
	defer { a.drop() }
	a.cell.get().worker_id.store(sync.thread_id())
	for {
		mut state := <-a.cell.get().state
		if a.cell.get().stopped.load() {
			// Admission and final drain share the same exclusive gate. The owned
			// array is unbounded, matching Rust's mpsc without dropping terminal events.
			state.alive = false
			state.busy = false
			if state.queue.len > 0 {
				mut pending := state.queue.pop_left()
				defer { pending.drop() }
				a.cell.get().state <- state
				actor_process_job(&a, &pending)
				continue
			}
			a.cell.get().state <- state
			a.cell.get().exited.store(true)
			return
		}
		if state.queue.len == 0 {
			a.cell.get().state <- state
			time.sleep(time.millisecond)
			continue
		}
		mut job := state.queue.pop_left()
		defer { job.drop() }
		a.cell.get().state <- state
		actor_process_job(&a, &job)
	}
}

// The job owns its event preparation and BatchTicket until actual dequeue.
// This is the same synchronization point as Rust actor.post's closure.
fn actor_process_job(a &Actor, job &ActorJob) {
	if a.cell.get().stopped.load() {
		job.reply <- ActorReply{ failure: .stopped }
		return
	}
	if job.cancel.is_cancelled() {
		job.reply <- ActorReply{ failure: .cancelled }
		return
	}
	mut state := <-a.cell.get().state
	state.busy = true
	state.running = job.cancel.clone()
	a.cell.get().state <- state
	reply := if job.deliveries.len > 0 {
		execute_event_delivery(a, &job.deliveries[0], &job.cancel, job.budget)
	} else {
		a.cell.get().invoke(a.cell.get().id, &job.request, &job.cancel, job.budget)
	}
	mut finished := <-a.cell.get().state
	finished.busy = false
	finished.running = none
	finished.last_used = monotonic_now()
	if reply.failure == .trap {
		finished.alive = false
		finished.crash = reply.message.clone()
		a.cell.get().stopped.store(true)
	}
	a.cell.get().state <- finished
	if reply.failure == .trap { a.release_runtime(false) }
	job.reply <- reply
}

fn (a &Actor) enqueue(job &ActorJob) bool {
	mut state := <-a.cell.get().state
	if !state.alive || a.cell.get().stopped.load() {
		a.cell.get().state <- state
		return false
	}
	state.queue << job.clone()
	a.cell.get().state <- state
	return true
}

fn (a &Actor) post_event(delivery &EventDelivery) {
	budget := delivery.host.cell.get().limits.timeout
	mut job := ActorJob{ deliveries: [delivery.clone()], cancel: pluginapi.new_cancellation_token(), budget: budget, reply: chan ActorReply{cap: 1} }
	defer { job.drop() }
	_ := a.enqueue(&job)
}

fn (a &Actor) is_alive() bool {
	state := <-a.cell.get().state
	live := state.alive && !a.cell.get().stopped.load()
	a.cell.get().state <- state
	return live
}

fn (a &Actor) is_busy() bool {
	state := <-a.cell.get().state
	busy := state.busy
	a.cell.get().state <- state
	return busy
}

fn (a &Actor) idle_for() time.Duration {
	state := <-a.cell.get().state
	last := state.last_used
	a.cell.get().state <- state
	return time.Duration(monotonic_now() - last)
}

fn (a &Actor) take_crash() ?string {
	mut state := <-a.cell.get().state
	if message := state.crash {
		value := message.clone()
		state.crash = none
		a.cell.get().state <- state
		return value
	}
	a.cell.get().state <- state
	return none
}

fn (a &Actor) cancel_soft() {
	state := <-a.cell.get().state
	if running := state.running { running.cancel() }
	a.cell.get().state <- state
}

fn (a &Actor) release_runtime(wait bool) {
	if !a.cell.get().released.swap(true) { a.cell.get().release(a.cell.get().id, wait) }
}

fn (a &Actor) stop(wait bool) {
	if !a.cell.get().stopped.swap(true) { a.cancel_soft() }
	join_worker := wait && a.cell.get().worker_id.load() != sync.thread_id()
	a.release_runtime(join_worker)
	if join_worker {
		// The runtime release contract interrupts blocked Wasm calls before joining.
		for !a.cell.get().exited.load() { time.sleep(time.millisecond) }
	}
}

fn (a &Actor) cancel() {
	mut state := <-a.cell.get().state
	state.crash = 'CANCELLED: interrupted by the user'
	a.cell.get().state <- state
	a.stop(false)
}

fn (a &Actor) call(request CallRequest, cancel &pluginapi.CancellationToken, soft time.Duration, hard time.Duration) ActorReply {
	if !a.is_alive() { return ActorReply{ failure: .stopped } }
	if cancel.is_cancelled() { return ActorReply{ failure: .cancelled } }
	reply := chan ActorReply{cap: 1}
	deadline := if soft > 0 { monotonic_now() + i64(soft) } else { i64(0) }
	mut job := ActorJob{ request: request, cancel: cancel.clone(), budget: hard, reply: reply }
	defer { job.drop() }
	if !a.enqueue(&job) { return ActorReply{ failure: .stopped, message: 'actor is stopped' } }

	for {
		select {
			result := <-reply {
				return result
			}
			5 * time.millisecond {
			}
		}
		if cancel.is_cancelled() { return ActorReply{ failure: .cancelled } }
		if deadline > 0 && monotonic_now() >= deadline {
			return ActorReply{ failure: .soft_timeout }
		}
		if a.cell.get().exited.load() {
			select {
				result := <-reply {
					return result
				}
				else {
					return ActorReply{ failure: .stopped }
				}
			}
		}
	}
}
