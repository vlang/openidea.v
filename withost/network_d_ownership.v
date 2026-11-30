module withost

import pluginapi
import time

pub fn (mut s StoreData) net_request(req NetRequest) !pluginapi.HttpRequest {
	capability := pluginapi.redirect_capability(&req.url, &req.url) or { return invalid(err.msg()) }
	mut grants := clone_grants(&s.granted)
	s.require(&capability) or {
		original := err
		ask := pluginapi.Capability{ kind: .net_ask }
		mut askable := false
		for g in s.granted { if capability_covers(&g, &ask) { askable = true } }
		if capability.kind != .net || !askable { return original }
		answer := s.ask_net(&capability.host) or { return err }
		if answer.value == none { return original }
		grants << capability.clone()
	}
	for h in req.headers {
		if h.value.contains('{{secret:') {
			s.require_named('secrets') or { return err }
			break
		}
	}
	validate_request_body(&req) or { return err }
	wanted := time.Duration(req.timeout_ms or { u32(30000) }) * time.millisecond
	return pluginapi.HttpRequest{ method: req.method, url: req.url, headers: req.headers, body: req.body, timeout: min(wanted, s.io_timeout()), grants: grants }
}

pub fn (mut s StoreData) net_fetch(req NetRequest) !pluginapi.HttpResponse {
	request := s.net_request(req) or { return err }
	return s.host().fetch(request, &s.cancel) or {
		s.grant_io_error_grace()
		return err
	}
}

pub fn (mut s StoreData) net_fetch_stream(req NetRequest) !Resource {
	request := s.net_request(req) or { return err }
	head := s.host().fetch_stream(request, &s.cancel) or {
		s.grant_io_error_grace()
		return err
	}
	return s.push(ResponseStreamRes{ id: head.id, status: head.status, headers: head.headers }) or {
		s.host().http_stream_close(head.id)
		return err
	}
}

fn websocket_capability(url &string) !pluginapi.Capability {
	transformed := if url.starts_with('wss://') {
		'https://' + url[6..]
	} else if url.starts_with('ws://') {
		'http://' + url[5..]
	} else {
		return invalid('expected a ws:// or wss:// URL')
	}
	return pluginapi.redirect_capability(&transformed, &transformed) or { return invalid(err.msg()) }
}

pub fn (mut s StoreData) websocket_connect(project Resource, req pluginapi.WebSocketRequest) !Resource {
	capability := websocket_capability(&req.url) or { return err }
	s.require(&capability) or { return err }
	for h in req.headers {
		if h.value.contains('{{secret:') {
			s.require_named('secrets') or { return err }
			break
		}
	}
	root := s.project_root(project) or { return err }
	timeout := min(websocket_handshake_timeout, s.io_timeout())
	id := s.host().websocket_connect(&root, req, timeout) or {
		s.grant_io_error_grace()
		return err
	}
	return s.push(WebSocketRes{ id: id }) or {
		s.host().websocket_close(id)
		return err
	}
}

pub fn (s &StoreData) websocket_id(socket Resource) !u64 {
	return s.resource_id(socket, .websocket) or { return err }
}

pub fn (s &StoreData) websocket_send(socket Resource, bytes []u8) ! {
	id := s.resource_id(socket, .websocket) or { return err }
	s.host().websocket_send(id, bytes) or { return err }
}

pub fn (s &StoreData) websocket_drain(socket Resource, limit u32) !WebsocketBatch {
	id := s.resource_id(socket, .websocket) or { return err }
	batch := s.host().websocket_drain(id, int(limit)) or { return err }
	return WebsocketBatch{ messages: batch.messages, closed: batch.closed }
}

pub fn (s &StoreData) websocket_close(socket Resource) ! {
	id := s.resource_id(socket, .websocket) or { return err }
	s.host().websocket_close(id)
}

pub fn (mut s StoreData) websocket_drop(socket Resource) ! {
	s.check_resource(socket, .websocket) or { return err }
	s.delete_resource(socket) or { return err }
}

pub fn (s &StoreData) response_status(stream Resource) !u16 {
	s.check_resource(stream, .response_stream) or { return err }
	return s.streams_table[stream.id].status
}

pub fn (s &StoreData) response_headers(stream Resource) ![]pluginapi.Pair {
	s.check_resource(stream, .response_stream) or { return err }
	mut out := []pluginapi.Pair{}
	for h in s.streams_table[stream.id].headers { out << h.clone() }
	return out
}

pub fn (mut s StoreData) response_read(stream Resource, max_bytes u32, timeout_ms u32) !BodyChunk {
	id := s.resource_id(stream, .response_stream) or { return err }
	timeout := min(time.Duration(timeout_ms) * time.millisecond, s.io_timeout())
	result := s.host().http_stream_read(id, int(min(max_bytes, u32(1 << 20))), timeout, &s.cancel) or {
		s.grant_io_error_grace()
		return err
	}
	return BodyChunk{ bytes: result.bytes, done: result.eof }
}

pub fn (s &StoreData) response_close(stream Resource) ! {
	id := s.resource_id(stream, .response_stream) or { return err }
	s.host().http_stream_close(id)
}

pub fn (mut s StoreData) response_drop(stream Resource) ! {
	s.check_resource(stream, .response_stream) or { return err }
	s.delete_resource(stream) or { return err }
}

pub fn (s &StoreData) secret_set(name string, value string) ! {
	s.require_named('secrets') or { return err }
	if name.len > 128 || value.len > 64 << 10 { return invalid('secret name or value too long') }
	scope := pluginapi.Scope{ present: true, window: value }
	s.host().secret_set(&name, &scope) or { return err }
}

pub fn (s &StoreData) secret_delete(name string) ! {
	s.require_named('secrets') or { return err }
	scope := pluginapi.Scope{}
	s.host().secret_set(&name, &scope) or { return err }
}

pub fn (s &StoreData) secret_is_set(name string) bool {
	s.require_named('secrets') or { return false }
	return s.host().secret_is_set(&name)
}

pub fn (mut s StoreData) ipc_connect(name string) !Resource {
	s.services.ipc_name(&name, false) or { return invalid(err.msg()) }
	s.require_named('ipc:${name}') or { return err }
	expanded := s.services.ipc_name(&name, true) or { return invalid(err.msg()) }
	id := s.host().ipc_connect(&expanded, &s.cancel, s.remaining()) or { return err }
	return s.push(ConnectionRes{ id: id }) or {
		s.host().ipc_close(id)
		return err
	}
}

pub fn (s &StoreData) ipc_write(connection Resource, bytes []u8) ! {
	if bytes.len > 1 << 20 { return invalid('at most 1 MiB per write') }
	id := s.resource_id(connection, .connection) or { return err }
	s.host().ipc_write(id, bytes, &s.cancel, s.remaining()) or { return err }
}

pub fn (s &StoreData) ipc_read(connection Resource, max_bytes u32, timeout_ms u32) ![]u8 {
	id := s.resource_id(connection, .connection) or { return err }
	timeout := min(time.Duration(timeout_ms) * time.millisecond, s.remaining())
	return s.host().ipc_read(id, int(min(max_bytes, u32(1 << 20))), timeout, &s.cancel) or { return err }
}

pub fn (s &StoreData) ipc_close(connection Resource) ! {
	id := s.resource_id(connection, .connection) or { return err }
	s.host().ipc_close(id)
}

pub fn (mut s StoreData) ipc_drop(connection Resource) ! {
	s.check_resource(connection, .connection) or { return err }
	s.delete_resource(connection) or { return err }
}

pub fn (mut s StoreData) begin_loopback(path string) !Resource {
	s.require_window() or { return err }
	result := s.host().begin_loopback(&s.invocation.client.window, &path) or { return err }
	return s.push(LoopbackRes{ id: result.id, uri: result.url }) or {
		s.host().close_loopback(result.id)
		return err
	}
}

pub fn (s &StoreData) loopback_redirect_uri(loopback Resource) !string {
	s.check_resource(loopback, .loopback) or { return err }
	return s.loopbacks_table[loopback.id].uri.clone()
}

pub fn (mut s StoreData) loopback_wait(loopback Resource, timeout_ms u32) !pluginapi.MaybeString {
	s.require_window() or { return err }
	id := s.resource_id(loopback, .loopback) or { return err }
	started := time.sys_mono_now()
	defer { s.exclude_wait(started) }
	return s.host().wait_loopback(id, time.Duration(timeout_ms) * time.millisecond, &s.cancel) or { return err }
}

pub fn (mut s StoreData) loopback_drop(loopback Resource) ! {
	s.check_resource(loopback, .loopback) or { return err }
	s.delete_resource(loopback) or { return err }
}

fn validate_request_body(req &NetRequest) ! {
	if body := req.body {
		if body.len > max_request_body { return invalid('request body larger than 8 MiB') }
	}
}
