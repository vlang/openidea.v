module pluginruntime

import withost
import sync.arc
import time

struct CancelCell implements Drop {
mut:
	flag  arc.Atomic[bool]
	token chan withost.CancelToken
}

pub struct CallCancel implements IClone, Drop {
	cell arc.Arc[CancelCell]
}

pub fn new_call_cancel() CallCancel {
	token := chan withost.CancelToken{cap: 1}
	token <- withost.new_cancel_token()
	return CallCancel{ cell: arc.new(CancelCell{ flag: arc.new_atomic(false), token: token }) }
}

pub fn (c &CallCancel) clone() CallCancel { return CallCancel{ cell: c.cell.clone() } }

pub fn (mut c CallCancel) drop() { c.cell.drop() }

fn (mut c CancelCell) drop() {
	mut token := <-c.token
	token.drop()
	c.token.close()
	c.flag.drop()
}

pub fn (c &CallCancel) cancel() {
	c.cell.get().flag.store(true)
	token := <-c.cell.get().token
	token.cancel()
	c.cell.get().token <- token
}

pub fn (c &CallCancel) cancel_soft() {
	token := <-c.cell.get().token
	token.cancel_soft()
	c.cell.get().token <- token
}

pub fn (c &CallCancel) token() withost.CancelToken {
	token := <-c.cell.get().token
	result := token.clone()
	c.cell.get().token <- token
	return result
}

pub fn (c &CallCancel) is_set() bool { return c.cell.get().flag.load() }

pub fn (c &CallCancel) reset() {
	c.cell.get().flag.store(false)
	mut token := <-c.cell.get().token
	c.cell.get().token <- withost.new_cancel_token()
	token.drop()
}

pub struct StoreConfig implements IClone {
pub:
	memory_bytes         u64
	instances            u32  = 32
	tables               u32  = 64
	memories             u32  = 8
	trap_on_grow_failure bool = true
	stderr_capacity      int  = stderr_capacity
	initial_fuel         u64
	epoch_deadline       u64 = 1
	// No preopens, environment, argv, or network are inherited into the guest.
	preopened_directories []string
	environment           map[string]string
	arguments             []string
	network               bool
}

pub struct WasiContext {
pub:
	config   StoreConfig
	store_id u64
}

pub struct StoreData implements Drop {
pub mut:
	host        withost.StoreData
	cancel      CallCancel = new_call_cancel()
	config      StoreConfig
	stderr      []u8
	stderr_seen int
	closed      bool
	instance    u64
	engine      PluginEngine @[required]
}

pub fn (mut data StoreData) drop() {
	if data.closed { return }
	data.closed = true
	data.host.drop()
	data.cancel.drop()
	data.engine.drop()
	data.config = StoreConfig{}
	data.stderr = []u8{}
}

pub fn (data &StoreData) ctx() WasiContext {
	return WasiContext{ config: data.config.clone(), store_id: data.instance }
}

pub fn (mut data StoreData) write_stderr(bytes &[]u8) ! {
	if data.stderr.len + bytes.len > stderr_capacity {
		return error('guest stderr pipe capacity exceeded')
	}
	data.stderr << bytes.clone()
}

pub fn (mut data StoreData) drain_stderr() string {
	start := min(data.stderr_seen, data.stderr.len)
	new_bytes := data.stderr[start..].clone()
	data.stderr_seen = data.stderr.len
	// Rust from_utf8_lossy replaces malformed subsequences, never drops them.
	return utf8_lossy(&new_bytes)
}

pub fn (data &StoreData) epoch_check(now i64) ! {
	if data.host.cancel.is_set() { return error(cancelled) }
	if now >= data.host.deadline { return error('timed out after ${data.host.timeout}') }
}

pub fn (mut data StoreData) refill_task_fuel() ! {
	data.engine.cell.get().services.set_fuel(&data.engine.cell.get().services.context, data.instance, data.host.active_fuel) or { return err }
}

fn (mut data StoreData) new_invocation() !withost.Handle {
	return data.host.new_invocation() or { return err }
}

fn (mut data StoreData) drop_invocation(handle withost.Handle) { data.host.drop_invocation(handle) }

pub struct RuntimeSetup {
pub:
	plugin_id string
	version   string
	granted   []withost.Capability
	subject   string
	limits    Limits
pub mut:
	host    withost.HostApi
	sandbox withost.SandboxServices
}

pub struct Exports implements IClone {
pub:
	handles map[string]u64
}

fn (exports &Exports) has(name string) bool { return name in exports.handles }

pub struct Runtime implements Drop {
mut:
	store    StoreData
	exports  Exports
	engine   PluginEngine
	limits   Limits
	version  string
	handle   u64
	released bool
}

pub fn (mut runtime Runtime) drop() {
	if runtime.released { return }
	runtime.released = true
	runtime.engine.cell.get().services.release_instance(&runtime.engine.cell.get().services.context, runtime.handle)
	runtime.engine.cell.get().services.release_store(&runtime.engine.cell.get().services.context, runtime.store.instance)
	runtime.store.drop()
	runtime.engine.drop()
	runtime.exports = Exports{}
	runtime.version = ''
}

pub fn (runtime &Runtime) cancel_handle() CallCancel { return runtime.store.cancel.clone() }

pub fn (runtime &Runtime) has_syntax() bool { return runtime.exports.has('syntax-provider') }

pub fn (runtime &Runtime) has_run_anything() bool {
	return runtime.exports.has('run-anything-provider')
}

pub fn (runtime &Runtime) has_run_target_validation() bool {
	return runtime.exports.has('run-target-validation')
}

fn arm(mut data StoreData, limits &Limits, timeout time.Duration, services &EngineServices) ! {
	services.set_fuel(&services.context, data.instance, limits.fuel) or { return err }
	now := time.sys_mono_now()
	data.host.call_started = now
	data.host.deadline = now + i64(timeout)
	data.host.timeout = timeout
	data.host.last_report = none
	data.host.host_io_grace_used = false
	data.host.active_fuel = limits.fuel
	data.cancel.reset()
	data.host.cancel.drop()
	data.host.cancel = data.cancel.token()
	services.set_epoch_deadline(&services.context, data.instance, 1)
}

fn (mut runtime Runtime) call(invocation withost.Invocation, timeout time.Duration, request CallRequest, options CallOptions) !GuestReply {
	services := &runtime.engine.cell.get().services
	arm(mut runtime.store, &runtime.limits, timeout, services) or { return CallError{ is_trap: true, detail: err.msg() } }
	runtime.store.host.invocation = invocation
	runtime.store.host.interactive = options.interactive
	runtime.store.host.user_invoked = options.user_invoked
	runtime.store.host.action_prompt_client = clone_optional_string(options.action_prompt_client)
	mut outgoing := request
	interface_name := outgoing.kind.interface_name()
	outgoing.export_handle = runtime.exports.handles[interface_name]
	if options.resource {
		id := runtime.store.new_invocation() or {
			runtime.finish_call()
			return CallError{ is_trap: true, detail: err.msg() }
		}
		outgoing.invocation_resource = id.id
	}
	result := services.invoke(&services.context, runtime.handle, &outgoing, mut runtime.store)
	if id := outgoing.invocation_resource {
		runtime.store.drop_invocation(withost.Handle{ id: id, kind: .invocation })
	}
	runtime.finish_call()
	stderr := runtime.store.drain_stderr()
	if stderr.trim_space().len > 0 {
		services.log(&services.context, &runtime.store.host.plugin_id, &stderr)
	}
	if trap := result.trap {
		mut message := describe_trap(&trap, &runtime.limits, runtime.store.host.active_fuel)
		mut detail := []string{}
		for line in stderr.split_into_lines() {
			if line.trim_space().len > 0 && !line.starts_with('note:') { detail << line.clone() }
		}
		if detail.len > 0 {
			tail := detail[max(0, detail.len - 4)..].join('\n')
			message += '\n' + clip(tail, 1024)
		}
		return CallError{ is_trap: true, detail: message }
	}
	return result
}

fn (mut runtime Runtime) finish_call() {
	runtime.store.host.finish_call()
}

struct CallOptions {
	resource             bool
	interactive          bool
	user_invoked         bool
	action_prompt_client ?string
}

fn (reply &GuestReply) check_guest() ! {
	if guest := reply.guest_error { return CallError{ guest: guest.clone() } }
}

fn (runtime &Runtime) require_export(name string) ! {
	if !runtime.exports.has(name.clone()) { return missing_export(name) }
}
