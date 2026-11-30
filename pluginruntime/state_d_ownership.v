module pluginruntime

import time
import sync.arc
import pluginapi
import withost

struct CancelState {
mut:
	hard  pluginapi.CancellationToken
	token pluginapi.CancellationToken
}

struct CancelCell implements Drop {
	state chan CancelState
}

fn (mut c CancelCell) drop() {
	state := <-c.state
	_ = state
	c.state.close()
}

pub struct CallCancel implements IClone, Drop {
	cell arc.Arc[CancelCell]
}

pub fn new_call_cancel() CallCancel {
	channel := chan CancelState{cap: 1}
	channel <- CancelState{ token: pluginapi.new_cancellation_token(), hard: pluginapi.new_cancellation_token() }
	return CallCancel{ cell: arc.new(CancelCell{ state: channel }) }
}

pub fn (c &CallCancel) clone() CallCancel { return CallCancel{ cell: c.cell.clone() } }

pub fn (mut c CallCancel) drop() { c.cell.drop() }

pub fn (c &CallCancel) cancel() {
	mut state := <-c.cell.get().state
	state.hard.cancel()
	state.token.cancel()
	c.cell.get().state <- state
}

pub fn (c &CallCancel) cancel_soft() {
	state := <-c.cell.get().state
	state.token.cancel()
	c.cell.get().state <- state
}

pub fn (c &CallCancel) token() pluginapi.CancellationToken {
	state := <-c.cell.get().state
	token := state.token.clone()
	c.cell.get().state <- state
	return token
}

pub fn (c &CallCancel) is_set() bool {
	state := <-c.cell.get().state
	flag := state.hard.is_cancelled()
	c.cell.get().state <- state
	return flag
}

pub fn (c &CallCancel) reset() {
	mut state := <-c.cell.get().state
	state.hard = pluginapi.new_cancellation_token()
	state.token = pluginapi.new_cancellation_token()
	c.cell.get().state <- state
}

pub struct WasiContext implements IClone {
pub:
	preopened_dirs []string
	environment    []Pair
	arguments      []string
	network        bool
}

// Budget, token, invocation and resource state have one authoritative owner.
pub struct StoreData {
pub mut:
	imports     withost.StoreData
	cancel      CallCancel = new_call_cancel()
	wasi        WasiContext
	stderr      []u8
	stderr_seen int
}

pub fn (d &StoreData) ctx() &WasiContext { return &d.wasi }

pub fn (mut d StoreData) drain_stderr() string {
	start := min(d.stderr_seen, d.stderr.len)
	output := lossy_utf8(d.stderr[start..])
	d.stderr_seen = d.stderr.len
	return output
}

pub fn (mut d StoreData) write_stderr(bytes &[]u8) {
	count := min(bytes.len, stderr_capacity - d.stderr.len)
	if count > 0 { d.stderr << bytes[..count].clone() }
}

fn lossy_utf8(bytes []u8) string {
	mut out := []u8{}
	mut i := 0
	for i < bytes.len {
		first := bytes[i]
		if first < 0x80 {
			out << first
			i++
			continue
		}
		width := if first >= 0xc2 && first <= 0xdf {
			2
		} else if first >= 0xe0 && first <= 0xef {
			3
		} else if first >= 0xf0 && first <= 0xf4 {
			4
		} else {
			0
		}
		mut valid := width > 0 && i + width <= bytes.len
		if valid {
			for n in 1 .. width { if (bytes[i + n] & 0xc0) != 0x80 { valid = false } }
			if width == 3 && ((first == 0xe0 && bytes[i + 1] < 0xa0) || (first == 0xed && bytes[i + 1] >= 0xa0)) {
				valid = false
			}
			if width == 4 && ((first == 0xf0 && bytes[i + 1] < 0x90) || (first == 0xf4 && bytes[i + 1] >= 0x90)) {
				valid = false
			}
		}
		if valid {
			out << bytes[i..i + width]
			i += width
		} else {
			out << [u8(0xef), 0xbf, 0xbd]
			mut consumed := 1
			if width > 0 {
				for consumed < width && i + consumed < bytes.len && (bytes[i + consumed] & 0xc0) == 0x80 {
					if consumed == 1 && ((first == 0xe0 && bytes[i + 1] < 0xa0) || (first == 0xed && bytes[i + 1] >= 0xa0) || (first == 0xf0 && bytes[i + 1] < 0x90) || (first == 0xf4 && bytes[i + 1] >= 0x90)) {
						break
					}
					consumed++
				}
			}
			i += consumed
		}
	}
	return out.bytestr()
}

pub fn (d &StoreData) epoch_check() ! {
	if d.cancel.is_set() { return EngineTrap{ kind: .interrupt, detail: cancelled } }
	if time.sys_mono_now() >= d.imports.deadline {
		return EngineTrap{ kind: .other, detail: 'timed out after ${d.imports.timeout}' }
	}
}

pub struct RuntimeSetup {
pub:
	plugin_id string
	version   string
	granted   []pluginapi.Capability
	subject   string
	host      pluginapi.PluginApi
	services  withost.Services
	limits    Limits
}

pub struct Runtime implements Drop {
pub mut:
	store   StoreData
	exports Exports
	limits  Limits
	version string
mut:
	guest    GuestInstance
	poisoned bool
	closed   bool
}

pub fn instantiate(engine &PluginEngine, component &Component, setup RuntimeSetup) !Runtime {
	// Adopt independent owners: the pinned compiler heap-promotes setup while
	// borrowing its limits on error paths, then releases the original fields.
	imports := withost.new_store(setup.host.clone(), withost.StoreConfig{ plugin_id: setup.plugin_id.clone(), subject: setup.subject.clone(), granted: clone_capabilities(&setup.granted), services: setup.services, limits: withost.Limits{ timeout: setup.limits.timeout, background: setup.limits.background, fuel: setup.limits.fuel } })
	mut store := StoreData{ imports: imports }
	store.imports.arm_call(withost.Invocation{}, store.cancel.token(), setup.limits.timeout)
	store.imports.set_hard_cancel(store.cancel.hard_token())
	policy := SandboxPolicy{ memory_bytes: setup.limits.memory_bytes, initial_fuel: setup.limits.fuel }
	// Initializers receive the same armed store as later guest/import calls.
	guest := engine.cell.get().backend.instantiate(component, &policy, mut store) or {
		message := describe_trap(err, &setup.limits, setup.limits.fuel)
		return error(if message.contains(plugin_package_prefix) {
			link_error(message)
		} else {
			message
		})
	}
	exports := guest.exports()
	if !exports.plugin {
		guest.close()
		return error(link_error('missing required plugin exports'))
	}
	return Runtime{ store: store, exports: exports, limits: setup.limits, version: setup.version.clone(), guest: guest }
}

pub fn (mut r Runtime) drop() {
	if r.closed { return }
	r.closed = true
	r.guest.close()
	r.guest = ClosedGuest{}
	r.store.imports.drop()
	r.store.cancel.drop()
	r.store.stderr = []u8{}
	r.store.wasi = WasiContext{}
	r.version = ''.to_owned()
}

pub fn (mut r Runtime) arm(invocation Invocation, timeout time.Duration) ! {
	r.guest.set_fuel(r.limits.fuel) or { return err }
	r.store.cancel.reset()
	r.store.imports.arm_call(invocation_to_host(&invocation), r.store.cancel.token(), timeout)
	r.store.imports.set_hard_cancel(r.store.cancel.hard_token())
	r.guest.set_epoch_deadline(1) or { return err }
}

fn invocation_to_host(inv &Invocation) withost.Invocation {
	client := if value := inv.client {
		pluginapi.Scope{ present: true, window: value.clone() }
	} else {
		pluginapi.Scope{}
	}
	root := if value := inv.workspace_root {
		pluginapi.Scope{ present: true, window: value.clone() }
	} else {
		pluginapi.Scope{}
	}
	mut editors := []withost.EditorContext{}
	if doc := inv.editor {
		mut selections := []pluginapi.Range{}
		for selection in doc.selections {
			selections << pluginapi.Range{ start: pluginapi.Position{ line: selection.start.line, character: selection.start.col }, end: pluginapi.Position{ line: selection.end.line, character: selection.end.col } }
		}
		editors << withost.EditorContext{ path: doc.path.clone(), language: doc.language.clone(), selections: selections }
	}
	return withost.Invocation{ client: client, workspace_root: root, editor: editors, selected_paths: inv.selected_paths.clone(), command_chain: inv.command_chain.clone(), global_settings: inv.global_settings }
}

pub fn describe_trap(err IError, limits &Limits, active_fuel u64) string {
	if err is EngineTrap {
		match err.kind {
			.out_of_fuel { return 'exceeded its CPU budget (${active_fuel} fuel per call)' }
			.interrupt { return cancelled }
			.unreachable { return 'crashed (panic / unreachable)' }
			.wasm { return 'trapped: ${err.detail}' }
			.other {}
		}
	}
	root := err.msg()
	if root.contains('memory') { return '${root} (memory limit ${limits.memory_bytes >> 20} MiB)' }
	return root
}

pub fn (r &Runtime) cancel_handle() CallCancel { return r.store.cancel.clone() }

fn (mut r Runtime) clean_call() string {
	r.store.imports.finish_call()
	stderr := r.store.drain_stderr()
	if stderr.trim_space() != '' {
		eprintln('plugin ${r.store.imports.plugin_id}: stderr: ${stderr.trim_right('\n')}')
	}
	return stderr
}

fn (mut r Runtime) call(invocation Invocation, timeout time.Duration, request GuestRequest) !GuestResponse {
	if r.closed || r.poisoned {
		return CallError{ kind: .trap, detail: 'the plugin instance is unusable after a trap' }
	}
	r.arm(invocation, timeout) or {
		r.poisoned = true
		return CallError{ kind: .trap, detail: err.msg() }
	}
	client := if value := request.action_prompt_client {
		pluginapi.Scope{ present: true, window: value.clone() }
	} else {
		pluginapi.Scope{}
	}
	r.store.imports.set_call_context(request.interactive, request.user_invoked, client)
	mut resource := withost.Resource{}
	if request.needs_invocation {
		resource = r.store.imports.new_invocation() or {
			r.clean_call()
			return CallError{ kind: .trap, detail: err.msg() }
		}
	}
	mut call_request := request
	call_request.invocation_resource = resource
	result := r.guest.call(call_request, mut r.store) or {
		if resource.id > 0 { r.store.imports.drop_invocation(resource) }
		stderr := r.clean_call()
		mut message := describe_trap(err, &r.limits, r.store.imports.active_fuel)
		mut details := []string{}
		for line in stderr.split_into_lines() {
			if line.trim_space() != '' && !line.starts_with('note:') { details << line.clone() }
		}
		if details.len > 0 {
			tail := details[max(0, details.len - 4)..].join('\n')
			message += '\n' + clip(tail, 1024)
		}
		r.poisoned = true
		return CallError{ kind: .trap, detail: message }
	}
	if resource.id > 0 { r.store.imports.drop_invocation(resource) }
	_ = r.clean_call()
	return result
}

fn check_guest(response &GuestResponse) ! {
	if failure := response.guest_error { return CallError{ kind: .guest, guest: failure.clone() } }
}

pub fn (c &CallCancel) hard_token() pluginapi.CancellationToken {
	state := <-c.cell.get().state
	token := state.hard.clone()
	c.cell.get().state <- state
	return token
}

// These are the three shadowing wrappers described by bind_task_fuel_refill.
// They operate on the exact host-import state used by the active guest call.
pub interface FuelStore {
	set_fuel(fuel u64) !
}

pub fn (mut d StoreData) task_begin_refill(fuel_store FuelStore, title string, cancellable bool) !withost.Resource {
	task := d.imports.task_begin(title, cancellable) or { return err }
	fuel_store.set_fuel(d.imports.active_fuel) or { return err }
	return task
}

pub fn (mut d StoreData) task_report_refill(fuel_store FuelStore, task withost.Resource, done u32, total ?u32, message ?string) ! {
	d.imports.task_report(task, done, total, message) or { return err }
	fuel_store.set_fuel(d.imports.active_fuel) or { return err }
}

pub fn (mut d StoreData) task_cancelled_refill(fuel_store FuelStore, task withost.Resource) !bool {
	result := d.imports.task_is_cancelled(task) or { return err }
	fuel_store.set_fuel(d.imports.active_fuel) or { return err }
	return result
}

fn clone_capabilities(items &[]pluginapi.Capability) []pluginapi.Capability {
	mut out := []pluginapi.Capability{}
	for item in items { out << item.clone() }
	return out
}
