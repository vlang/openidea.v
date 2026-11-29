module bindings

import json2

// Nullable and optional payload containers are concrete generated structs in
// types.v. Their zero-or-one-element owned arrays preserve recursive DTOs and
// avoid nested-generic code-generation defects in the current V compiler.

pub enum CallStatus {
	ok
	error
}

// CallResult is the source typedError success/error envelope. Native failures
// travel through V's `!` result instead, just as JavaScript Error is rethrown.
pub struct CallResult[T] {
pub:
	status CallStatus
	data   ?T
	error  ?IdeError
	// The source uses `as any` for non-native rejections. Keep that payload even
	// if it is not a well-formed IdeError, instead of turning it into a throw.
	raw_error ?json2.Any
}

// InvokeReply represents a resolved value or a non-native rejected value from
// the host. A native/transport failure is returned as a V error by Host.invoke.
pub struct InvokeReply {
pub:
	rejected bool
	value    json2.Any = json2.Null{}
}

// Host replaces the imported Tauri invoke function at the native V boundary.
// Arguments and replies own their JSON data; the mutable receiver is borrowed.
// Implementors may use V threads/channels to schedule asynchronous native work.
pub interface Host {
mut:
	invoke(command string, args map[string]json2.Any) !InvokeReply
}

pub struct Commands {
pub mut:
	host     Host
	channels ChannelHub
}

pub fn new_commands(host Host) Commands {
	return Commands{
		host: host
	}
}

// spawn_call is the native equivalent of scheduling a Promise-producing call.
// Move a host/client into the worker closure. Receive an owning result with
// .wait() or { return err } to preserve ownership in the pinned V checker.
// ui2 callbacks should schedule blocking host work instead of waiting on it.
pub fn spawn_call[T](work fn () !T) thread !T {
	return spawn work()
}

// MissingHost is the explicit placeholder for the untranslated native modules.
// Every command returns a useful error; none fabricates a successful response.
pub struct MissingHost {}

pub fn (mut host MissingHost) invoke(command string, args map[string]json2.Any) !InvokeReply {
	return error('native host command "${command}" is not translated yet')
}

// RejectedValueError preserves a rejected payload for direct (unwrapped)
// invocations. The source's 69 direct commands do not call typedError.
pub struct RejectedValueError {
pub:
	value json2.Any
}

pub fn (e RejectedValueError) msg() string {
	return 'native host rejected invocation: ' + json2.encode(e.value)
}

pub fn (e RejectedValueError) code() int {
	return 1
}

// Channel is a typed native event endpoint. Its identifier is serialized as the
// imported Tauri channel marker; the native host dispatches events through the
// Commands channel hub. Calling code supplies unique identifiers per endpoint.
pub struct Channel[T] {
pub:
	id         u64
	on_message ?fn (T)
}

// deliver transfers one owned event to its callback, retaining the endpoint.
pub fn (channel &Channel[T]) deliver(value T) ! {
	if callback := channel.on_message {
		callback(value)
	} else {
		return error('channel ${channel.id} has no event handler')
	}
}

interface ChannelHandler {
	dispatch(value &json2.Any) !
}

struct TypedChannelHandler[T] {
	channel Channel[T]
	decode  fn (&json2.Any) !T @[required]
}

fn (handler &TypedChannelHandler[T]) dispatch(value &json2.Any) ! {
	decoded := handler.decode(value) or { return err }
	handler.channel.deliver(decoded)!
}

// ChannelHub owns registered callbacks. Reusing a channel id replaces its
// handler, while unregister releases a completed or cancelled subscription.
pub struct ChannelHub {
mut:
	handlers map[u64]ChannelHandler
}

pub fn (mut hub ChannelHub) register[T](channel Channel[T], decode fn (&json2.Any) !T) {
	id := channel.id
	hub.handlers[id] = TypedChannelHandler[T]{
		channel: channel
		decode:  decode
	}
}

pub fn (hub &ChannelHub) dispatch(id u64, value &json2.Any) ! {
	// Invoke on the stored projection, without creating a local owning copy of
	// the interface whose cleanup could release the registered endpoint.
	if id !in hub.handlers {
		return error('unknown or closed native channel ${id}')
	}
	hub.handlers[id].dispatch(value)!
}

pub fn (mut hub ChannelHub) unregister(id u64) {
	hub.handlers.delete(id)
}

pub fn (hub &ChannelHub) contains(id u64) bool {
	return id in hub.handlers
}

pub fn (hub &ChannelHub) count() int {
	return hub.handlers.len
}
