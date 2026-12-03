module main

import pluginsdk
import sdkhost

struct EchoPlugin {
	pluginsdk.DefaultPlugin
mut:
	calls int
}

fn new_echo() EchoPlugin { return EchoPlugin{} }

fn (mut p EchoPlugin) run_command(id &string, ctx &sdkhost.Invocation, arg &sdkhost.MaybeString) !sdkhost.MaybeString {
	p.calls++
	return sdkhost.MaybeString{ value: '${*id}:${p.calls}' }
}

fn main() {
	mut component := pluginsdk.register_plugin[EchoPlugin](new_echo, [])
	assert !component.is_initialized()
	client := sdkhost.new_client(sdkhost.HostApi{})
	invocation := sdkhost.InvocationRef(7)
	id := 'echo'
	arg := sdkhost.MaybeString{}
	first := component.run_command(&id, &client, &invocation, &arg) or { panic(err) }
	assert first.value? == 'echo:1'
	second := component.run_command(&id, &client, &invocation, &arg) or { panic(err) }
	assert second.value? == 'echo:2'
	component.deactivate()
	assert !component.is_initialized()
	third := component.run_command(&id, &client, &invocation, &arg) or { panic(err) }
	assert third.value? == 'echo:1'
	assert pluginsdk.offset(u64(4294967296)) == u32(4294967295)
	println('pluginsdk smoke passed: lazy retained instance, teardown/recreation and saturating offsets')
}
