module pluginsdk

import sdkhost

pub const api_version = '1.19'

// A factory is the native equivalent of Default::default. It is called lazily,
// once per activation lifetime, and cannot hide an unretained closure owner.
pub interface Plugin {
mut:
	activate(ctx &Context) !
	deactivate()
	run_command(id &string, ctx &sdkhost.Invocation, arg &sdkhost.MaybeString) !sdkhost.MaybeString
	handle_events(events &[]sdkhost.Event, ctx &sdkhost.Invocation)
}

pub interface McpProvider {
mut:
	call(tool &string, arguments &string, ctx &sdkhost.Invocation) !string
}

// Embed this in a plugin to inherit exactly the three default Plugin hooks.
// run_command remains required; optional provider methods have no fake defaults.
pub struct DefaultPlugin {}

pub fn (mut p DefaultPlugin) activate(ctx &Context) ! {}

pub fn (mut p DefaultPlugin) deactivate() {}

pub fn (mut p DefaultPlugin) handle_events(events &[]sdkhost.Event, ctx &sdkhost.Invocation) {}

// The private zero-or-one owner replaces the source's thread-local Any slot.
// A Component has one concrete T, is move-only, and all dispatch requires an
// exclusive mutable borrow. Separate components never share their instance.
pub struct Component[T] {
mut:
	instance     []T
	busy         bool
	factory      fn () T = unsafe { nil }
	exports      []Export
	language_api LanguageFeatureApi[T]
}

pub fn register_plugin[T](factory fn () T, exports []Export) Component[T] {
	$if T !is Plugin {
		$compile_error('register_plugin requires Plugin: activate, deactivate, run_command and handle_events')
	}
	if .mcp in exports {
		$if T !is McpProvider {
			panic('MCP export requires McpProvider.call')
		}
	}
	return Component[T]{ factory: factory, exports: exports }
}

pub fn (c &Component[T]) registered_exports() []Export { return c.exports.clone() }

pub fn (c &Component[T]) is_initialized() bool { return c.instance.len != 0 }

pub fn (mut c Component[T]) set_language_feature_api(api LanguageFeatureApi[T]) {
	if c.busy { panic('plugin instance is already mutably borrowed') }
	c.language_api = api
}

fn (mut c Component[T]) begin(capability ?Export) {
	if c.busy { panic('plugin instance is already mutably borrowed') }
	if kind := capability {
		if kind !in c.exports { panic('plugin export is not registered: ${kind}') }
	}
	c.busy = true
	if c.instance.len == 0 { c.instance << c.factory() }
}

fn (mut c Component[T]) finish() { c.busy = false }

pub fn with_plugin[T, R](mut c Component[T], callback fn (mut T) R) R {
	c.begin(none)
	defer { c.finish() }
	return callback(mut c.instance[0])
}

pub fn (mut c Component[T]) activate(ctx &Context) ! {
	c.begin(none)
	defer { c.finish() }
	converted := Context{ plugin_id: ctx.plugin_id.clone(), plugin_version: ctx.plugin_version.clone(), api_version: ctx.api_version.clone(), capabilities: ctx.capabilities.clone() }
	c.instance[0].activate(&converted) or { return export_error(err) }
}

pub fn (mut c Component[T]) deactivate() {
	c.begin(none)
	defer { c.finish() }
	c.instance[0].deactivate()
	// Assignment drops the old array and its sole T, including T's Drop hook.
	c.instance = []T{}
}

pub fn (mut c Component[T]) run_command(id &string, client &sdkhost.Client, invocation &sdkhost.InvocationRef, arg &sdkhost.MaybeString) !sdkhost.MaybeString {
	c.begin(none)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	return c.instance[0].run_command(id, &ctx, arg) or { return export_error(err) }
}

pub fn (mut c Component[T]) handle_events(events &[]sdkhost.WireEvent, client &sdkhost.Client, invocation &sdkhost.InvocationRef) {
	c.begin(none)
	defer { c.finish() }
	mut converted := []sdkhost.Event{cap: events.len}
	for event in events { converted << sdkhost.event(&event) }
	ctx := sdkhost.new_invocation(client, invocation)
	c.instance[0].handle_events(&converted, &ctx)
}

pub fn (mut c Component[T]) mcp_call(tool &string, arguments &string, client &sdkhost.Client, invocation &sdkhost.InvocationRef) !string {
	c.begin(.mcp)
	defer { c.finish() }
	ctx := sdkhost.new_invocation(client, invocation)
	return c.instance[0].call(tool, arguments, &ctx) or { return export_error(err) }
}

// Native dispatch is implemented here; binary Component Model generation is
// owned by the unselected wit-bindgen toolchain and cannot succeed silently.
pub fn emit_wasm_component() ![]u8 {
	return error('unavailable imported engine: wit-bindgen WebAssembly Component Model generation')
}

pub fn error_out(e &sdkhost.Error) sdkhost.WireError {
	return match e.kind {
		.denied { sdkhost.WireError{ kind: .denied, message: e.message.clone() } }
		.stale { sdkhost.WireError{ kind: .stale } }
		.not_found { sdkhost.WireError{ kind: .not_found, message: e.message.clone() } }
		.invalid { sdkhost.WireError{ kind: .invalid, message: e.message.clone() } }
		.cancelled { sdkhost.WireError{ kind: .cancelled } }
		.failed { sdkhost.WireError{ kind: .failed, message: e.message.clone() } }
	}
}

fn export_error(err IError) sdkhost.WireError {
	if err is sdkhost.Error { return error_out(&err) }
	if err is sdkhost.WireError {
		return sdkhost.WireError{ kind: err.kind, message: err.message.clone() }
	}
	return sdkhost.WireError{ kind: .failed, message: err.msg() }
}
