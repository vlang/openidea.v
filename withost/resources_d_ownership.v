module withost

import sync.arc

pub struct WebSocketRes implements Drop {
	id   u64
	host arc.Arc[HostApi]
mut:
	released bool
}

pub fn (mut r WebSocketRes) drop() {
	if r.released { return }
	r.released = true
	r.host.get().websocket_close(&r.host.get().context, r.id) or { eprintln(err.msg()) }
	r.host.drop()
}

pub struct ResponseStreamRes implements Drop {
	id      u64
	host    arc.Arc[HostApi]
	status  u16
	headers []Pair
mut:
	released bool
}

pub fn (mut r ResponseStreamRes) drop() {
	if r.released { return }
	r.released = true
	r.host.get().http_stream_close(&r.host.get().context, r.id) or { eprintln(err.msg()) }
	r.host.drop()
}

pub struct ChildRes implements Drop {
	id   u64
	host arc.Arc[HostApi]
mut:
	released bool
}

pub fn (mut r ChildRes) drop() {
	if r.released { return }
	r.released = true
	r.host.get().release_process(&r.host.get().context, r.id) or { eprintln(err.msg()) }
	r.host.drop()
}

pub struct ConnectionRes implements Drop {
	id   u64
	host arc.Arc[HostApi]
mut:
	released bool
}

pub fn (mut r ConnectionRes) drop() {
	if r.released { return }
	r.released = true
	r.host.get().ipc_close(&r.host.get().context, r.id) or { eprintln(err.msg()) }
	r.host.drop()
}

pub struct LoopbackRes implements Drop {
	id   u64
	host arc.Arc[HostApi]
	uri  string
mut:
	released bool
}

pub fn (mut r LoopbackRes) drop() {
	if r.released { return }
	r.released = true
	r.host.get().close_loopback(&r.host.get().context, r.id) or { eprintln(err.msg()) }
	r.host.drop()
}
