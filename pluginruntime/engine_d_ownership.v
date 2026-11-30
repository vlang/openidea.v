module pluginruntime

import os
import time
import sync.arc
import crypto.blake3

// Imported component engine/JIT; native policy remains here.
pub struct EngineConfig implements IClone {
pub:
	component_model     bool = true
	consume_fuel        bool = true
	epoch_interruption  bool = true
	wasi_sync           bool = true
	task_refill_imports []string
}

pub struct Component implements IClone {
pub:
	handle  u64
	imports []string
	exports []string
}

pub struct SandboxPolicy implements IClone {
pub:
	memory_bytes         u64
	instances            u32  = 32
	tables               u32  = 64
	memories             u32  = 8
	trap_on_grow_failure bool = true
	stderr_capacity      int  = stderr_capacity
	preopened_dirs       []string
	environment          []Pair
	arguments            []string
	network              bool
	initial_fuel         u64
	epoch_deadline       u64 = 1
}

pub interface EngineBackend {
	configure(config EngineConfig) !
	compatibility_hash() u64
	compile(bytes []u8) !Component
	deserialize(bytes []u8) !Component
	serialize(component &Component) ![]u8
	check_link(component &Component) !
	instantiate(component &Component, policy &SandboxPolicy, mut data StoreData) !GuestInstance
	increment_epoch()
}

pub struct MissingEngine {}

fn (b MissingEngine) configure(_config EngineConfig) ! {
	return error('native component engine adapter is unavailable')
}

fn (b MissingEngine) compatibility_hash() u64 { return 0 }

fn (b MissingEngine) compile(_bytes []u8) !Component {
	return error('native component compiler is unavailable')
}

fn (b MissingEngine) deserialize(_bytes []u8) !Component {
	return error('native component cache loader is unavailable')
}

fn (b MissingEngine) serialize(_component &Component) ![]u8 {
	return error('native component serializer is unavailable')
}

fn (b MissingEngine) check_link(_component &Component) ! {
	return error('native component linker is unavailable')
}

fn (b MissingEngine) instantiate(_component &Component, _policy &SandboxPolicy, mut _data StoreData) !GuestInstance {
	return error('native component instance is unavailable')
}

fn (b MissingEngine) increment_epoch() {}

pub struct EngineState {
pub:
	backend EngineBackend
	stop    arc.Atomic[bool]
	writes  arc.Atomic[u64]
}

pub struct PluginEngine implements Drop {
	cell arc.Arc[EngineState]
mut:
	ticker thread
	closed bool
}

pub fn new_plugin_engine(backend EngineBackend) !PluginEngine {
	config := EngineConfig{ task_refill_imports: bind_task_fuel_refill() }
	backend.configure(config) or { return error('wasm engine: ${err.msg()}') }
	cell := arc.new(EngineState{ backend: backend, stop: arc.new_atomic(false), writes: arc.new_atomic(u64(0)) })
	ticker := spawn epoch_loop(cell.clone())
	return PluginEngine{ cell: cell, ticker: ticker }
}

fn epoch_loop(cell arc.Arc[EngineState]) {
	for !cell.get().stop.load() {
		cell.get().backend.increment_epoch()
		time.sleep(epoch_tick)
	}
}

pub fn (mut engine PluginEngine) drop() {
	if engine.closed { return }
	engine.closed = true
	engine.cell.get().stop.store(true)
	engine.ticker.wait()
	engine.cell.drop()
}

pub fn (engine &PluginEngine) engine() &EngineState { return engine.cell.get() }

pub fn (engine &PluginEngine) compile(wasm &string) !Component {
	bytes := os.read_bytes(wasm.clone()) or { return error('${*wasm}: ${err.msg()}') }
	return engine.compile_bytes(&bytes) or { return error('${*wasm}: ${err.msg()}') }
}

pub fn (engine &PluginEngine) compile_bytes(bytes &[]u8) !Component {
	return engine.cell.get().backend.compile(bytes.clone()) or { return error('not a valid plugin component: ${err.msg()}') }
}

pub fn (engine &PluginEngine) cache_key(bytes &[]u8) string {
	module_hash := blake3.sum256(bytes.clone()).hex()
	compatibility := engine.cell.get().backend.compatibility_hash()
	return '${module_hash[..32]}-${compatibility:016x}'
}

pub fn (engine &PluginEngine) compile_cached(wasm &string, cache_dir &string) !Component {
	bytes := os.read_bytes(wasm.clone()) or { return error('${*wasm}: ${err.msg()}') }
	file := os.join_path(cache_dir.clone(), '${engine.cache_key(&bytes)}.cwasm')
	if os.is_file(file.clone()) {
		if cached := os.read_bytes(file.clone()) {
			if component := engine.cell.get().backend.deserialize(cached) { return component }
		}
		os.rm(file.clone()) or {}
	}
	component := engine.compile_bytes(&bytes) or { return error('${*wasm}: ${err.msg()}') }
	engine.store_precompiled(&component, &file)
	return component
}

pub fn (engine &PluginEngine) precompile(wasm &string, cache_dir &string) !string {
	bytes := os.read_bytes(wasm.clone()) or { return error('${*wasm}: ${err.msg()}') }
	name := '${engine.cache_key(&bytes)}.cwasm'
	file := os.join_path(cache_dir.clone(), name.clone())
	if !os.is_file(file.clone()) {
		component := engine.compile_bytes(&bytes) or { return err }
		engine.store_precompiled(&component, &file)
	}
	return name
}

pub fn (engine &PluginEngine) store_precompiled(component &Component, file &string) {
	bytes := engine.cell.get().backend.serialize(component) or { return }
	os.mkdir_all(os.dir(file.clone())) or { return }
	// Per-engine sequence plus monotonic stamp and pid prevent temp-file races.
	sequence := engine.cell.get().writes.add(1)
	temporary := '${*file}.tmp${os.getpid()}-${time.sys_mono_now()}-${sequence}'
	os.write_file_array(temporary.clone(), bytes) or {
		os.rm(temporary.clone()) or {}
		return
	}
	os.rename(temporary.clone(), file.clone()) or { os.rm(temporary.clone()) or {} }
}

pub fn (engine &PluginEngine) check_component(component &Component) !Optional[ApiVersion] {
	mut foreign := []string{}
	mut names := component.imports.clone()
	for name in component.imports {
		if !name.starts_with(plugin_package_prefix) && !name.starts_with('wasi:') {
			foreign << name.clone()
		}
	}
	if foreign.len > 0 {
		return error('the component imports interfaces the IDE does not provide: ${foreign.join(', ')}')
	}
	names << component.exports.clone()
	built_for := component_api(&names) or { return err }
	host_version := host_api()
	if built_for.present { check_api(&built_for.value, &host_version) or { return err } }
	engine.cell.get().backend.check_link(component) or { return error(link_error(err.msg())) }
	return built_for
}

pub fn link_error(detail string) string {
	return "the component doesn't match the plugin API of this IDE (${api_version}): ${detail}. If it was built for a newer OpenIDEA, update OpenIDEA; otherwise rebuild it with the ${api_version} SDK"
}

pub fn host_api() ApiVersion { return ApiVersion{ major: 1, minor: 19, patch: 0 } }

pub fn component_api(names &[]string) !Optional[ApiVersion] {
	mut highest := Optional[ApiVersion]{}
	for name in names {
		if !name.starts_with(plugin_package_prefix) { continue }
		rest := name[plugin_package_prefix.len..]
		at := rest.index('@') or { return error('the component uses the unversioned plugin interface "${name}"') }
		version_text := rest[at + 1..].clone()
		version := parse_api_version(&version_text) or { return error('bad plugin API version in "${name}": ${err.msg()}') }
		if !highest.present || highest.value.less(&version) {
			highest = Optional[ApiVersion]{ present: true, value: version }
		}
	}
	return highest
}

pub fn check_api(built_for &ApiVersion, host &ApiVersion) ! {
	same_line := built_for.major == host.major && (host.major > 0 || built_for.minor == host.minor)
	if same_line && built_for.minor <= host.minor { return }
	newer := built_for.major > host.major || (built_for.major == host.major && built_for.minor > host.minor)
	b := '${built_for.major}.${built_for.minor}'
	h := '${host.major}.${host.minor}'
	if newer {
		return error("the component was built for plugin API ${b}, newer than this IDE's ${h}: update OpenIDEA")
	}
	return error('the component was built for plugin API ${b}; this IDE runs ${h}: rebuild it with the ${h} SDK')
}

pub fn bind_task_fuel_refill() []string {
	// The adapter shadows these imports, then resets guest fuel to active_fuel
	// after each native task call, where JIT locals can observe the new budget.
	iface := 'openidea:plugin/tasks@${engine_version}'
	return ['${iface}/begin', '${iface}/[method]task.report', '${iface}/[method]task.is-cancelled']
}
