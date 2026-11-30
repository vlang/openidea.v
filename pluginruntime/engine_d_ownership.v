module pluginruntime

import crypto.blake3
import os
import sync.arc
import time

pub struct EngineConfig {
pub:
	component_model    bool = true
	consume_fuel       bool = true
	epoch_interruption bool = true
}

pub struct ComponentInfo implements IClone {
pub:
	handle  u64
	imports []string
	exports []string
}

// Wasmtime and its generated canonical ABI are imported engines, not Rust
// source-local logic. Native adapters implement this typed resource contract.
// Every operation which needs an engine reports unavailable by default.
pub interface EngineContext {
	name() string
}

struct EmptyEngineContext {}

fn (_ &EmptyEngineContext) name() string { return 'unconfigured native component engine' }

pub struct EngineServices {
pub:
	context            EngineContext = EmptyEngineContext{}
	create             fn (&EngineContext, &EngineConfig) !u64              = missing_create_engine
	link_wasi          fn (&EngineContext, u64) !                           = missing_link_wasi
	link_plugin        fn (&EngineContext, u64) !                           = missing_link_plugin
	task_hooks         fn (&EngineContext, u64, &string, &[]string, bool) ! = missing_task_hooks
	increment_epoch    fn (&EngineContext, u64)                                   = absent_epoch
	release_engine     fn (&EngineContext, u64)                                   = absent_release
	compile            fn (&EngineContext, u64, &[]u8) !ComponentInfo             = missing_compile
	deserialize        fn (&EngineContext, u64, &string) !ComponentInfo           = missing_deserialize
	serialize          fn (&EngineContext, u64) ![]u8                             = missing_serialize
	release_component  fn (&EngineContext, u64)                                   = absent_release
	compatibility_hash fn (&EngineContext, u64) u64                               = absent_compatibility
	prepare            fn (&EngineContext, u64, u64) !u64                         = missing_prepare
	release_prepared   fn (&EngineContext, u64)                                   = absent_release
	probe              fn (&EngineContext, u64, &string) !u64                     = missing_probe
	create_store       fn (&EngineContext, u64, &StoreConfig, mut StoreData) !u64 = missing_create_store
	release_store      fn (&EngineContext, u64) = absent_release
	instantiate        fn (&EngineContext, u64, u64, mut StoreData) !u64                = missing_instantiate
	load               fn (&EngineContext, u64, u64, u64) !u64                          = missing_load
	set_fuel           fn (&EngineContext, u64, u64) !                                  = missing_set_fuel
	set_epoch_deadline fn (&EngineContext, u64, u64)                                    = absent_epoch_deadline
	invoke             fn (&EngineContext, u64, &CallRequest, mut StoreData) GuestReply = missing_invoke
	release_instance   fn (&EngineContext, u64)              = absent_release
	log                fn (&EngineContext, &string, &string) = discard_log
}

struct EngineCell implements Drop {
	handle u64
mut:
	services EngineServices
	writes   arc.Atomic[u64]
}

pub struct PluginEngine implements IClone, Drop {
	cell arc.Arc[EngineCell]
}

pub fn new_engine(services EngineServices) !PluginEngine {
	handle := services.create(&services.context, &EngineConfig{}) or { return error('wasm engine: ${err.msg()}') }
	services.link_wasi(&services.context, handle) or {
		services.release_engine(&services.context, handle)
		return err
	}
	services.link_plugin(&services.context, handle) or {
		services.release_engine(&services.context, handle)
		return err
	}
	bind_task_fuel_refill(handle, &services) or {
		services.release_engine(&services.context, handle)
		return err
	}
	engine := PluginEngine{ cell: arc.new(EngineCell{ handle: handle, services: services, writes: arc.new_atomic(u64(0)) }) }
	worker := engine.cell.downgrade()
	// The worker owns only a Weak: the final engine owner stops it naturally.
	spawn epoch_worker(worker)
	return engine
}

fn epoch_worker(input arc.Weak[EngineCell]) {
	mut weak := input
	defer { weak.drop() }
	for {
		mut owner := weak.upgrade() or { return }
		owner.get().services.increment_epoch(&owner.get().services.context, owner.get().handle)
		owner.drop()
		time.sleep(epoch_tick)
	}
}

pub fn (engine &PluginEngine) clone() PluginEngine {
	return PluginEngine{ cell: engine.cell.clone() }
}

pub fn (mut engine PluginEngine) drop() { engine.cell.drop() }

fn (mut cell EngineCell) drop() {
	cell.services.release_engine(&cell.services.context, cell.handle)
	cell.services = EngineServices{}
	cell.writes.drop()
}

pub fn (engine &PluginEngine) engine() u64 { return engine.cell.get().handle }

struct ComponentCell implements Drop {
mut:
	info   ComponentInfo
	engine PluginEngine
}

pub struct Component implements IClone, Drop {
	cell arc.Arc[ComponentCell]
}

pub fn (component &Component) clone() Component { return Component{ cell: component.cell.clone() } }

pub fn (mut component Component) drop() { component.cell.drop() }

fn (mut cell ComponentCell) drop() {
	cell.engine.cell.get().services.release_component(&cell.engine.cell.get().services.context, cell.info.handle)
	cell.engine.drop()
	cell.info = ComponentInfo{}
}

fn wrap_component(engine &PluginEngine, info ComponentInfo) Component {
	return Component{ cell: arc.new(ComponentCell{ info: info, engine: engine.clone() }) }
}

pub fn (engine &PluginEngine) compile(wasm &string) !Component {
	bytes := os.read_bytes(wasm.clone()) or { return error('${*wasm}: ${err.msg()}') }
	return engine.compile_bytes(&bytes) or { return error('${*wasm}: ${err.msg()}') }
}

pub fn (engine &PluginEngine) compile_bytes(bytes &[]u8) !Component {
	info := engine.cell.get().services.compile(&engine.cell.get().services.context, engine.engine(), bytes) or {
		return error('not a valid plugin component: ${err.msg()}')
	}
	return wrap_component(engine, info)
}

pub fn (engine &PluginEngine) cache_key(bytes &[]u8) string {
	module_hash := blake3.sum256(bytes).hex()
	compatibility := engine.cell.get().services.compatibility_hash(&engine.cell.get().services.context, engine.engine())
	return '${module_hash[..32]}-${compatibility:016x}'
}

pub fn (engine &PluginEngine) compile_cached(wasm &string, cache_dir &string) !Component {
	bytes := os.read_bytes(wasm.clone()) or { return error('${*wasm}: ${err.msg()}') }
	file := os.join_path(cache_dir.clone(), engine.cache_key(&bytes) + '.cwasm')
	if os.is_file(file) {
		if info := engine.cell.get().services.deserialize(&engine.cell.get().services.context, engine.engine(), &file) {
			return wrap_component(engine, info)
		} else {
			message := 'discarding precompiled ${file}: ${err.msg()}'
			log_context := 'cache'
			engine.cell.get().services.log(&engine.cell.get().services.context, &log_context, &message)
			os.rm(file) or {}
		}
	}
	component := engine.compile_bytes(&bytes) or { return error('${*wasm}: ${err.msg()}') }
	store_precompiled(&component, &file)
	return component
}

pub fn (engine &PluginEngine) precompile(wasm &string, cache_dir &string) !string {
	bytes := os.read_bytes(wasm.clone()) or { return error('${*wasm}: ${err.msg()}') }
	name := engine.cache_key(&bytes) + '.cwasm'
	file := os.join_path(cache_dir.clone(), name.clone())
	if !os.is_file(file) {
		component := engine.compile_bytes(&bytes) or { return err }
		store_precompiled(&component, &file)
	}
	return name
}

pub fn (engine &PluginEngine) check_component(component &Component) !VersionOption {
	info := &component.cell.get().info
	mut foreign := []string{}
	for name in info.imports {
		if !name.starts_with(plugin_package_prefix) && !name.starts_with('wasi:') {
			foreign << name.clone()
		}
	}
	if foreign.len > 0 {
		return error('the component imports interfaces the IDE does not provide: ${foreign.join(', ')}')
	}
	mut names := info.imports.clone()
	names << info.exports.clone()
	built_for := component_api(&names) or { return err }
	if built_for.present { check_api(&built_for.value, host_api()) or { return err } }
	services := &engine.cell.get().services
	prepared := services.prepare(&services.context, engine.engine(), info.handle) or { return error(link_error(err.msg())) }
	defer { services.release_prepared(&services.context, prepared) }
	plugin_name := 'plugin'
	_ := services.probe(&services.context, prepared, &plugin_name) or { return error(link_error(err.msg())) }
	return built_for
}

pub fn link_error(detail &string) string {
	return "the component doesn't match the plugin API of this IDE (${api_version}): ${*detail}. If it was built for a newer OpenIDEA, update OpenIDEA; otherwise rebuild it with the ${api_version} SDK"
}

fn store_precompiled(component &Component, file &string) {
	engine := &component.cell.get().engine
	bytes := engine.cell.get().services.serialize(&engine.cell.get().services.context, component.cell.get().info.handle) or { return }
	os.mkdir_all(os.dir(file.clone())) or {}
	// Engine-owned atomic write IDs plus process ID are unique for concurrent
	// writes. A component is never exposed through a partially written cache file.
	write_id := engine.cell.get().writes.add(1)
	tmp := file.all_before_last('.') + '.tmp${os.getpid()}-${engine.engine()}-${write_id}'
	os.write_file_array(tmp, bytes) or {
		os.rm(tmp) or {}
		return
	}
	os.rename(tmp, file.clone()) or { os.rm(tmp) or {} }
}

pub fn bind_task_fuel_refill(handle u64, services &EngineServices) ! {
	interface_name := 'openidea:plugin/tasks@${engine_version}'
	methods := ['begin', '[method]task.report', '[method]task.is-cancelled']
	// The adapter shadows these exact imports. After their real Host method
	// returns it calls StoreData.refill_task_fuel before returning to Wasm, so
	// Cranelift reloads the store fuel at its host-call boundary.
	services.task_hooks(&services.context, handle, &interface_name, &methods, true) or { return err }
}

fn missing_create_engine(_ &EngineContext, _ &EngineConfig) !u64 {
	return error('native Wasm component engine is not translated yet')
}

fn missing_link_wasi(_ &EngineContext, _ u64) ! {
	return error('WASI linker adapter is not translated yet')
}

fn missing_link_plugin(_ &EngineContext, _ u64) ! {
	return error('plugin canonical ABI linker adapter is not translated yet')
}

fn missing_task_hooks(_ &EngineContext, _ u64, _ &string, _ &[]string, _ bool) ! {
	return error('component host-call fuel hooks are not translated yet')
}

fn absent_epoch(_ &EngineContext, _ u64) {}

fn absent_release(_ &EngineContext, _ u64) {}

fn absent_compatibility(_ &EngineContext, _ u64) u64 { return 0 }

fn absent_epoch_deadline(_ &EngineContext, _ u64, _ u64) {}

fn missing_compile(_ &EngineContext, _ u64, _ &[]u8) !ComponentInfo {
	return error('native component compiler is not translated yet')
}

fn missing_deserialize(_ &EngineContext, _ u64, _ &string) !ComponentInfo {
	return error('native component cache loader is not translated yet')
}

fn missing_serialize(_ &EngineContext, _ u64) ![]u8 {
	return error('native component serializer is not translated yet')
}

fn missing_prepare(_ &EngineContext, _ u64, _ u64) !u64 {
	return error('native component linker is not translated yet')
}

fn missing_probe(_ &EngineContext, _ u64, _ &string) !u64 {
	return error('native component export indices are not translated yet')
}

fn missing_create_store(_ &EngineContext, _ u64, _ &StoreConfig, mut _ StoreData) !u64 {
	return error('native component store is not translated yet')
}

fn missing_load(_ &EngineContext, _ u64, _ u64, _ u64) !u64 {
	return error('native component export loading is not translated yet')
}

fn missing_instantiate(_ &EngineContext, _ u64, _ u64, mut _ StoreData) !u64 {
	return error('native component instantiation is not translated yet')
}

fn missing_set_fuel(_ &EngineContext, _ u64, _ u64) ! {
	return error('native component fuel adapter is not translated yet')
}

fn missing_invoke(_ &EngineContext, _ u64, _ &CallRequest, mut _ StoreData) GuestReply {
	return GuestReply{ trap: Trap{ kind: .error, message: 'native component call adapter is not translated yet' } }
}

fn discard_log(_ &EngineContext, _ &string, _ &string) {}
