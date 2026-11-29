module agentmanager

import x.json2

pub enum RpcErrorKind {
	server
	transport
	closed
	cancelled
	timeout
	protocol
}

pub struct RpcError implements IClone {
pub mut:
	kind    RpcErrorKind = .server
	code    i64
	message string
	data    ?json2.Any
}

pub fn (e &RpcError) is_server() bool { return e.kind == .server }

pub fn (e &RpcError) msg() string {
	return match e.kind {
		.server { 'server error ${e.code}: ${e.message}' }
		.closed { 'connection closed' }
		.cancelled { 'request cancelled' }
		.timeout { 'timed out' }
		.protocol { 'invalid message: ${e.message}' }
		.transport { e.message.clone() }
	}
}

pub fn (e &RpcError) code() int { return int(e.code) }

// ACP's external negotiated record is held by value in Live. Its nested JSON
// remains owned; helpers return clones rather than references escaping a lock.
pub struct Negotiated implements IClone {
pub mut:
	generation   u8        = 1
	capabilities json2.Any = json2.Any(map[string]json2.Any{})
	agent_info   ?json2.Any
	auth_methods []json2.Any
	meta         ?json2.Any
}

pub fn (n &Negotiated) prompt(name string) bool {
	value := j_ptr(&n.capabilities, '/promptCapabilities/${name}') or { return false }
	return j_bool(&value) or { false }
}

pub fn (n &Negotiated) mcp(name string) bool {
	value := j_ptr(&n.capabilities, '/mcpCapabilities/${name}') or { return false }
	return j_bool(&value) or { false }
}

pub fn (n &Negotiated) session(name string) bool {
	value := j_ptr(&n.capabilities, '/sessionCapabilities/${name}') or { return false }
	return value !is json2.Null
}

pub fn (n &Negotiated) meta_value(pointer string) ?json2.Any {
	meta := j_get(&n.capabilities, '_meta') or { return none }
	return j_ptr(&meta, pointer)
}

pub fn (n &Negotiated) load_session() bool {
	return j_flag(&n.capabilities, 'loadSession') || n.session('resume')
}

pub fn (n &Negotiated) resume_instead_of_load() bool {
	return !j_flag(&n.capabilities, 'loadSession') && n.session('resume')
}

pub fn (n &Negotiated) mcp_stdio() bool {
	value := j_ptr(&n.capabilities, '/mcpCapabilities/stdio') or { return n.generation == 1 }
	return j_bool(&value) or { n.generation == 1 }
}

pub fn (n &Negotiated) agent_auth_method() ?string {
	for method in n.auth_methods {
		kind := j_text(&method, 'type') or { 'agent' }
		if kind != 'agent' { continue }
		if _ := j_ptr(&method, '/_meta/terminal-auth') { continue }
		id := j_text(&method, 'id') or { continue }
		if id != '' { return id.clone() }
	}
	return none
}

// Explicit ACP module boundary: adapt the version-two shape into version-one
// capabilities, which is what the translated manager's native state machine uses.
pub fn negotiated_from_initialize(response &json2.Any) Negotiated {
	mut n := Negotiated{}
	if meta := j_get(response, '_meta') {
		if j_is_object(&meta) { n.meta = j_clone(&meta) }
	}
	if !j_has(response, 'info') {
		n.capabilities = j_get(response, 'agentCapabilities') or { json2.Any(map[string]json2.Any{}) }
		n.agent_info = j_get(response, 'agentInfo')
		methods := j_get(response, 'authMethods') or { json2.Any([]json2.Any{}) }
		n.auth_methods = j_array(&methods)
		return n
	}
	n.generation = 2
	n.agent_info = j_get(response, 'info')
	caps := j_get(response, 'capabilities') or { j_null() }
	session := j_get(&caps, 'session') or { j_null() }
	prompt := j_get(&session, 'prompt') or { j_null() }
	mcp := j_get(&session, 'mcp') or { j_null() }
	mut capability := map[string]json2.Any{}
	capability['loadSession'] = json2.Any(session is map[string]json2.Any)
	capability['promptCapabilities'] = json2.Any({
		'image':           json2.Any(j_has(&prompt, 'image'))
		'audio':           json2.Any(j_has(&prompt, 'audio'))
		'embeddedContext': json2.Any(j_has(&prompt, 'embeddedContext'))
	})
	capability['mcpCapabilities'] = json2.Any({
		'stdio': json2.Any(j_has(&mcp, 'stdio'))
		'http':  json2.Any(j_has(&mcp, 'http'))
		'sse':   json2.Any(false)
	})
	if j_is_object(&session) {
		mut sc := {
			'list':   json2.Any(map[string]json2.Any{})
			'resume': json2.Any(map[string]json2.Any{})
			'close':  json2.Any(map[string]json2.Any{})
		}
		for key in ['fork', 'delete', 'additionalDirectories'] {
			if j_has(&session, key.clone()) {
				j_insert(mut sc, key.clone(), json2.Any(map[string]json2.Any{}))
			}
		}
		j_insert(mut capability, 'sessionCapabilities', json2.Any(sc))
	}
	if meta := j_get(&caps, '_meta') {
		if j_is_object(&meta) { j_insert(mut capability, '_meta', j_clone(&meta)) }
	}
	n.capabilities = json2.Any(capability)
	methods := j_get(response, 'authMethods') or { json2.Any([]json2.Any{}) }
	for method in j_array(&methods) {
		id := j_get(&method, 'methodId') or { continue }
		mut m := j_object(&method)
		m.delete('methodId')
		j_insert(mut m, 'id', id)
		n.auth_methods << json2.Any(m)
	}
	return n
}

// Imported ACP initialize payload adapter, shared with the lightweight probe.
fn acp_initialize_params(info &json2.Any) json2.Any {
	return json2.Any({
		'protocolVersion':    json2.Any(2)
		'info':               j_clone(info)
		'capabilities':       json2.Any(map[string]json2.Any{})
		'clientInfo':         j_clone(info)
		'clientCapabilities': json2.Any({
			'fs':          json2.Any({
				'readTextFile':  json2.Any(false)
				'writeTextFile': json2.Any(false)
			})
			'terminal':    json2.Any(false)
			'subagents':   json2.Any(map[string]json2.Any{})
			'elicitation': json2.Any({
				'form': json2.Any(map[string]json2.Any{})
			})
			'_meta':       json2.Any({
				'parameterizedModelPicker': json2.Any(true)
			})
		})
	})
}
