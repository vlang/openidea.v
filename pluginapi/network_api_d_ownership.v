module pluginapi

import time
import net.urllib
import json2

pub fn fill_secrets(template &string, secrets &SecretStore, plugin &string) !string {
	mut output := ''
	mut offset := 0
	for {
		at := template[offset..].index('{{secret:') or { break }
		start := offset + at
		output += template[offset..start]
		name_start := start + 9
		end := template[name_start..].index('}}') or { return invalid('unterminated {{secret:…}}') }
		name := template[name_start..name_start + end]
		value := secrets.get(plugin, &name) or { return not_found('secret ${name} is not set') }
		output += value
		offset = name_start + end + 2
	}
	output += template[offset..]
	return output
}

fn (api &PluginApi) fill_secret_values(template &string) !string {
	store := api.shared.secrets()
	return fill_secrets(template, &store.cell.get().store, api.id())
}

fn http_token(value &string) bool {
	if value.len == 0 { return false }
	for c in value.bytes() {
		if !((c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || (c >= `0` && c <= `9`) || c in [
			`!`,
			`#`,
			`$`,
			`%`,
			`&`,
			`'`,
			`*`,
			`+`,
			`-`,
			`.`,
			`^`,
			`_`,
			`\x60`,
			`|`,
			`~`,
		]) {
			return false
		}
	}
	return true
}

// The native redirect loop invokes this policy before the next one-hop transport call.
pub fn (request &HttpRequest) check_redirect(previous &[]string, to &string) ! {
	if previous.len >= 10 { return failed('too many redirects') }
	from := if previous.len > 0 { previous[previous.len - 1].clone() } else { '' }
	wanted := if previous.len == 0 {
		redirect_capability(to, to) or { return err }
	} else {
		redirect_capability(&from, to) or { return err }
	}
	for grant in request.grants { if grant.covers(&wanted) { return } }
	return RedirectDenied{ capability: wanted.name() }
}

pub struct RedirectDenied implements IError {
	capability string
}

pub fn (err &RedirectDenied) msg() string {
	return '${err.capability} is not granted for this redirect'
}

pub fn (err &RedirectDenied) code() int { return 0 }

fn network_error(err IError) IError {
	if err is RedirectDenied { return denied(err.capability.clone()) }
	if err is HostError { return HostError{ kind: err.kind, message: err.message.clone() } }
	return failed(err.msg())
}

fn response_headers(response &NetworkResponse) []Pair { return clone_array_pair(&response.headers) }

fn (api &PluginApi) http_request(request HttpRequest) !HttpRequest {
	mut prepared := request
	mut headers := []Pair{}
	for pair in prepared.headers {
		value := api.fill_secret_values(&pair.value) or { return err }
		if !http_token(&pair.key) { return invalid('invalid HTTP header name ${pair.key}') }
		for c in value.bytes() {
			if c == 0 || c == 10 || c == 13 || c == 127 || c < 32 && c != 9 {
				return invalid('invalid HTTP header value')
			}
		}
		headers << Pair{ key: pair.key.clone(), value: value }
	}
	prepared.headers = headers
	prepared.method = prepared.method.to_upper()
	if !http_token(&prepared.method) { return invalid('invalid HTTP method') }
	_ = urllib.parse(prepared.url.clone()) or { return invalid(err.msg()) }
	return prepared
}

struct TransportAnswer {
	response NetworkResponse
	failure  ?HostError
}

// reqwest's redirect machinery is represented explicitly: the callback transports one hop only.
// Each response owns the child cancellation token for that hop, so early returns close its body.
fn send_following_redirects(services Services, request HttpRequest, cancel &CancellationToken, headers_only bool) !NetworkResponse {
	mut current := request
	mut previous := []string{}
	for {
		if cancel.is_cancelled() { return cancelled() }
		hop := cancel.child_token()
		mut response := services.http_send(current.clone(), &hop, headers_only) or {
			hop.cancel()
			return network_error(err)
		}
		response.cancel = hop.clone()
		if response.status !in [u16(301), 302, 303, 307, 308] { return response }
		mut location := ''
		for header in response.headers {
			if header.key.to_lower() == 'location' {
				location = header.value.clone()
				break
			}
		}
		if location.len == 0 { return response }
		base := urllib.parse(current.url.clone()) or { return failed(err.msg()) }
		relative := urllib.parse(location) or { return response }
		next := base.resolve_reference(&relative) or { return response }
		next_url := next.str()
		previous << current.url.clone()
		current.check_redirect(&previous, &next_url) or { return err }
		// reqwest removes sensitive headers when redirecting to a different authority.
		if base.hostname() != next.hostname() || base.port() != next.port() {
			mut kept := []Pair{}
			for header in current.headers {
				if header.key.to_lower() !in ['authorization', 'cookie', 'cookie2',
					'proxy-authorization', 'www-authenticate'] {
					kept << header.clone()
				}
			}
			current.headers = kept
		}
		if (response.status in [u16(301), 302] && current.method == 'POST') || (response.status == 303 && current.method != 'HEAD') {
			current.method = 'GET'
			current.body = none
			mut kept := []Pair{}
			for header in current.headers {
				if header.key.to_lower() !in ['content-type', 'content-length', 'transfer-encoding'] {
					kept << header.clone()
				}
			}
			current.headers = kept
		}
		response.cancel.cancel()
		current.url = next_url
		// This iteration's response drops before another connection is opened.
	}
	return cancelled()
}

fn request_worker(services Services, request HttpRequest, cancel CancellationToken, headers_only bool, tx chan TransportAnswer) {
	response := send_following_redirects(services, request, &cancel, headers_only) or {
		mapped := network_error(err)
		kind := if mapped is HostError { mapped.kind } else { ErrorKind.failed }
		tx <- TransportAnswer{ failure: HostError{ kind: kind, message: mapped.msg() } }
		return
	}
	tx <- TransportAnswer{ response: response }
}

fn discard_transport_answer(tx chan TransportAnswer) { _ := <-tx }

fn (api &PluginApi) response(request HttpRequest, cancel &CancellationToken, headers_only bool) !NetworkResponse {
	timeout := request.timeout
	prepared := api.http_request(request) or { return err }
	operation := cancel.child_token()
	tx := chan TransportAnswer{cap: 1}
	mut received := false
	defer {
		if !received {
			operation.cancel()
			spawn discard_transport_answer(tx)
		}
	}
	spawn request_worker(api.shared.cell.get().services, prepared, operation.clone(), headers_only, tx)
	until := deadline(timeout)
	for {
		if cancel.is_cancelled() { return cancelled() }
		if now() >= until {
			return failed(if headers_only {
				'timed out waiting for the response headers'
			} else {
				'HTTP request timed out'
			})
		}
		select {
			answer := <-tx {
				received = true
				if e := answer.failure {
					operation.cancel()
					return e
				}
				return answer.response
			}
			time.millisecond {
			}
		}
	}
	return cancelled()
}

pub fn (api &PluginApi) fetch(request HttpRequest, cancel &CancellationToken) !HttpResponse {
	until := deadline(request.timeout)
	response := api.response(request, cancel, false) or { return network_error(err) }
	defer { response.cancel.cancel() }
	headers := response_headers(&response)
	mut body := []u8{}
	for {
		if cancel.is_cancelled() { return cancelled() }
		if now() >= until { return failed('HTTP request timed out') }
		select {
			chunk := <-response.chunks {
				if message := chunk.error_message { return failed(message.clone()) }
				if body.len + chunk.bytes.len > max_response {
					return failed('response larger than 16 MiB')
				}
				body << chunk.bytes
				if chunk.eof {
					return HttpResponse{ status: response.status, headers: headers, body: body }
				}
			}
			time.millisecond {
			}
		}
	}
	return cancelled()
}

pub fn (api &PluginApi) fetch_stream(request HttpRequest, cancel &CancellationToken) !HttpStreamHead {
	api.shared.cell.get().services.http_stream_check(api.id()) or { return err }
	response := api.response(request, cancel, true) or { return err }
	status := response.status
	headers := response_headers(&response)
	transport := response.cancel.clone()
	id := api.shared.cell.get().services.http_stream_insert(api.id(), response) or {
		transport.cancel()
		return err
	}
	return HttpStreamHead{ id: id, status: status, headers: headers }
}

pub fn (api &PluginApi) http_stream_read(id u64, max int, timeout time.Duration, cancel &CancellationToken) !HttpRead {
	return api.shared.cell.get().services.http_stream_read(api.id(), id, max, timeout, cancel)
}

pub fn (api &PluginApi) http_stream_close(id u64) {
	api.shared.cell.get().services.http_stream_close(api.id(), id) or {}
}

pub fn (api &PluginApi) websocket_connect(root &string, request WebSocketRequest, timeout time.Duration) !u64 {
	mut prepared := request
	mut headers := []Pair{}
	for pair in prepared.headers {
		headers << Pair{ key: pair.key.clone(), value: api.fill_secret_values(&pair.value) or { return err } }
	}
	prepared.headers = headers
	return api.shared.cell.get().services.websocket_connect(api.id(), root, prepared, timeout)
}

pub fn (api &PluginApi) websocket_send(connection u64, bytes []u8) ! {
	api.shared.cell.get().services.websocket_send(api.id(), connection, bytes) or { return failed(err.msg()) }
}

pub fn (api &PluginApi) websocket_drain(connection u64, limit int) !WebSocketBatch {
	return api.shared.cell.get().services.websocket_drain(api.id(), connection, limit) or { return invalid(err.msg()) }
}

pub fn (api &PluginApi) websocket_close(connection u64) {
	api.shared.cell.get().services.websocket_close(api.id(), connection) or {}
}

fn (api &PluginApi) setting_value(key &string) ?string {
	value := api.setting(&Scope{}, key) or { return none }
	decoded := json2.decode[json2.Any](value) or { return none }
	if decoded is string { return decoded.clone() }
	return none
}

pub fn (api &PluginApi) net_setting_hosts(subject &string) []NetSettingHost {
	mut capabilities := []Capability{}
	for c in api.pkg.manifest.capabilities {
		if c.kind == .net_setting { capabilities << c.clone() }
	}
	if capabilities.len == 0 { return []NetSettingHost{} }
	mut state := <-api.shared.cell.get().state
	grant := if g := state.grants[*subject] { g.clone() } else { Grant{} }
	session := state.session_setting_hosts[*api.id()].clone()
	api.shared.cell.get().state <- state
	mut out := []NetSettingHost{}
	for cap in capabilities {
		// Keep the parsed host in one owned slot. Unwrapping a mutable optional
		// consumes it in the pinned checker, but both result fields need it.
		mut current := []string{}
		if value := api.setting_value(&cap.key) {
			parsed := setting_host(&value) or { MaybeString{} }
			if host := parsed.value { current << host.clone() }
		}
		mut approved := false
		if current.len > 0 {
			key := cap.name()
			if grant.confirmed {
				if h := grant.setting_hosts[key] {
					if h == current[0] { approved = true }
				}
			}
			if !approved {
				if h := session[key] {
					if h == current[0] { approved = true }
				}
			}
		}
		out << NetSettingHost{
			capability: cap.clone()
			approved:   if approved {
				current[0].clone()
			} else {
				none
			}
			pending:    if !approved && current.len > 0 {
				current[0].clone()
			} else {
				none
			}
		}
	}
	return out
}

fn grant_has(grant &Grant, kind CapabilityKind) bool {
	for cap in grant.capabilities { if cap.kind == kind { return true } }
	return false
}

pub fn (api &PluginApi) net_ask(subject &string, scope &Scope, host_input &string, cancel &CancellationToken) !MaybeBool {
	if cancel.is_cancelled() { return cancelled() }
	mut declared := false
	for cap in api.pkg.manifest.capabilities { if cap.kind == .net_ask { declared = true } }
	if !declared { return MaybeBool{} }
	host := host_input.trim_right('.').to_lower()
	for cap in api.pkg.manifest.capabilities {
		if cap.kind == .net_setting && !cap.http {
			if value := api.setting_value(&cap.key) {
				candidate := setting_host(&value) or { MaybeString{} }
				if pending := candidate.value {
					if pending == host { return MaybeBool{} }
				}
			}
		}
	}
	mut state := <-api.shared.cell.get().state
	if grant := state.grants[*subject] {
		if grant.confirmed && grant_has(&grant, .net_ask) && host in grant.net_hosts {
			api.shared.cell.get().state <- state
			return MaybeBool{ value: true }
		}
	}
	if host in state.session_net_hosts[*api.id()] {
		api.shared.cell.get().state <- state
		return MaybeBool{ value: true }
	}
	if !scope.present || state.closed_clients[scope.window] || state.prompts_blocked[*api.id()] {
		api.shared.cell.get().state <- state
		return MaybeBool{}
	}
	if until := state.net_prompts[*api.id()] {
		if until == 0 || until > now() {
			api.shared.cell.get().state <- state
			return MaybeBool{}
		}
	}
	state.net_prompts[api.id().clone()] = 0
	api.shared.cell.get().state <- state
	session_only := api.shared.cell.get().net_hosts_session_only.load()
	answer := api.ask(scope, Prompt{ kind: .net_permission, host: host.clone(), session_only: session_only }, cancel) or {
		mut latest := <-api.shared.cell.get().state
		latest.net_prompts[api.id().clone()] = deadline(30 * time.second)
		api.shared.cell.get().state <- latest
		return err
	}
	keys := answer.keys or { []string{} }
	mut allowed := ?bool(none)
	mut persist := []Grant{}
	if keys == ['session'] || keys == ['always'] {
		mut latest := <-api.shared.cell.get().state
		if cancel.is_cancelled() {
			latest.net_prompts[api.id().clone()] = deadline(30 * time.second)
			api.shared.cell.get().state <- latest
			return cancelled()
		}
		if g := latest.grants[*subject] {
			if g.confirmed && grant_has(&g, .net_ask) {
				if session_only || keys == ['session'] {
					mut hosts := latest.session_net_hosts[*api.id()].clone()
					if host !in hosts { hosts << host.clone() }
					latest.session_net_hosts[api.id().clone()] = hosts
				} else {
					mut updated := g.clone()
					if host !in updated.net_hosts { updated.net_hosts << host.clone() }
					latest.grants[subject.clone()] = updated
					for _, grant in latest.grants { persist << grant.clone() }
				}
				allowed = true
				emit_locked(mut latest, &Scope{}, Event{ kind: .commands_changed })
			}
		}
		api.shared.cell.get().state <- latest
	} else if keys == ['once'] {
		allowed = false
	}
	if persist.len > 0 { api.shared.cell.get().services.ledger_save(persist) or {} }
	mut ending := <-api.shared.cell.get().state
	if allowed != none {
		ending.net_prompts.delete(*api.id())
	} else {
		ending.net_prompts[api.id().clone()] = deadline(30 * time.second)
	}
	api.shared.cell.get().state <- ending
	return MaybeBool{ value: allowed }
}

pub fn (api &PluginApi) secret_is_set(name &string) bool {
	store := api.shared.secrets()
	return store.get(api.id(), name) != none
}

pub fn (api &PluginApi) secret_set(name &string, value &Scope) ! {
	mut found := false
	for item in api.shared.ui_items(&literal_9d4e3ad689, api.id()) {
		if item.key == *name { found = true }
	}
	if !found { return not_found('undeclared secret ${*name}') }
	store := api.shared.secrets()
	store.set(api.id(), name, value) or { return failed(err.msg()) }
}

pub fn (api &PluginApi) begin_loopback(client &string, path &string) !LoopbackStart {
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if state.closed_clients[*client] || state.prompts_blocked[*api.id()] { return cancelled() }
	return api.shared.cell.get().services.loopback_begin(api.id(), client, path)
}

pub fn (api &PluginApi) wait_loopback(id u64, timeout time.Duration, cancel &CancellationToken) !MaybeString {
	return api.shared.cell.get().services.loopback_wait(api.id(), id, timeout, cancel)
}

pub fn (api &PluginApi) close_loopback(id u64) {
	api.shared.cell.get().services.loopback_close(api.id(), id) or {}
}

pub fn (api &PluginApi) ipc_connect(name &string, cancel &CancellationToken, timeout time.Duration) !u64 {
	return api.shared.cell.get().services.ipc_connect(api.id(), name, cancel, timeout)
}

pub fn (api &PluginApi) ipc_write(id u64, bytes []u8, cancel &CancellationToken, timeout time.Duration) ! {
	api.shared.cell.get().services.ipc_write(api.id(), id, bytes, cancel, timeout) or { return err }
}

pub fn (api &PluginApi) ipc_read(id u64, max int, timeout time.Duration, cancel &CancellationToken) ![]u8 {
	return api.shared.cell.get().services.ipc_read(api.id(), id, max, timeout, cancel)
}

pub fn (api &PluginApi) ipc_close(id u64) {
	api.shared.cell.get().services.ipc_close(api.id(), id) or {}
}
