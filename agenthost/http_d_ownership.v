module agenthost

import agentmanager
import coresettings
import time
import x.json2

fn json_hex4(text &string, at int) !u32 {
	if at + 4 > text.len { return error('incomplete JSON Unicode escape'.to_owned()) }
	mut value := u32(0)
	for i in at .. at + 4 {
		b := (*text)[i]
		digit := if b >= `0` && b <= `9` {
			int(b - `0`)
		} else if b >= `a` && b <= `f` {
			int(b - `a`) + 10
		} else if b >= `A` && b <= `F` {
			int(b - `A`) + 10
		} else {
			-1
		}
		if digit < 0 { return error('invalid JSON Unicode escape'.to_owned()) }
		value = value * 16 + u32(digit)
	}
	return value
}

fn validate_json_unicode(text &string) ! {
	mut i := 0
	for i < text.len {
		if (*text)[i] != `"` {
			i++
			continue
		}
		i++
		mut closed := false
		for i < text.len {
			if (*text)[i] == `"` {
				i++
				closed = true
				break
			}
			if (*text)[i] < 32 { return error('control character in JSON string'.to_owned()) }
			if (*text)[i] != `\\` {
				i++
				continue
			}
			i++
			if i >= text.len { return error('incomplete JSON escape'.to_owned()) }
			if (*text)[i] != `u` {
				i++
				continue
			}
			code := json_hex4(text, i + 1) or { return err }
			i += 5
			if code >= 0xd800 && code <= 0xdbff {
				if i + 6 > text.len || (*text)[i] != `\\` || (*text)[i + 1] != `u` {
					return error('unpaired JSON high surrogate'.to_owned())
				}
				low := json_hex4(text, i + 2) or { return err }
				if low < 0xdc00 || low > 0xdfff {
					return error('invalid JSON low surrogate'.to_owned())
				}
				i += 6
			} else if code >= 0xdc00 && code <= 0xdfff {
				return error('unpaired JSON low surrogate'.to_owned())
			}
		}
		if !closed { return error('unterminated JSON string'.to_owned()) }
	}
}

fn decode_json_value(text &string) !json2.Any {
	validate_json_unicode(text) or { return err }
	return agentmanager.j_decode((*text).clone()) or { return err }
}

fn j_get(value &json2.Any, key string) ?json2.Any {
	if value is map[string]json2.Any {
		if item := value[key] { return agentmanager.j_clone(&item) }
	}
	return none
}

fn j_string(value &json2.Any) ?string {
	if value is string { return value.clone() }
	return none
}

fn response_value(value json2.Any) !json2.Any {
	if problem := j_get(&value, 'error'.to_owned()) {
		if message := j_get(&problem, 'message'.to_owned()) {
			if text := j_string(&message) { return error(text) }
		}
		return error('JSON-RPC error'.to_owned())
	}
	if result := j_get(&value, 'result'.to_owned()) { return result }
	return value
}

pub fn parse_mcp_http_response(body &string) !json2.Any {
	trimmed := rust_trim((*body).clone())
	if trimmed.len == 0 { return json2.Any(map[string]json2.Any{}) }
	if msg := decode_json_value(&trimmed) { return response_value(msg) or { return err } }
	for line in rust_lines(&trimmed) {
		if !line.starts_with('data:'.to_owned()) { continue }
		rest := rust_trim(line[5..].clone())
		if msg := decode_json_value(&rest) {
			if msg is map[string]json2.Any {
				if 'result' in msg || 'error' in msg {
					return response_value(msg) or { return err }
				}
			}
		}
	}
	return error('Unexpected non-JSON MCP response'.to_owned())
}

fn valid_header_name(name &string) bool {
	if name.len == 0 { return false }
	for b in name.bytes() {
		if !((b >= `a` && b <= `z`) || (b >= `A` && b <= `Z`) || (b >= `0` && b <= `9`) || b in [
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

fn valid_header_value(value &string) bool {
	for b in value.bytes() { if (b < 32 && b != `\t`) || b == 127 { return false } }
	return true
}

fn header_text(value &string) bool {
	for b in value.bytes() { if b > 126 || (b < 32 && b != `\t`) { return false } }
	return true
}

fn elapsed_millis(start u64) u32 {
	n := u64(time.sys_mono_now() - start) / 1000000
	return if n > 0xffffffff { u32(0xffffffff) } else { u32(n) }
}

fn failed_probe(start u64, message string) agentmanager.McpProbeResult {
	return agentmanager.McpProbeResult{ ok: false, duration_ms: elapsed_millis(start), error: message }
}

struct RpcResponse {
	session []string
	payload json2.Any
}

fn rpc_headers(defaults &map[string]string, session &[]string) map[string]string {
	mut headers := (*defaults).clone()
	headers['content-type'] = 'application/json'
	if session.len > 0 { headers['mcp-session-id'] = (*session)[0].clone() }
	return headers
}

fn post_rpc(client &HttpClient, headers &map[string]string, url &string, session &[]string, body string) !RpcResponse {
	request := HttpRequest{ url: (*url).clone(), headers: rpc_headers(headers, session), body: body }
	response := client.post(&request) or { return error('Request to `${*url}` failed: ${err.msg()}'.to_owned()) }
	mut next := (*session).clone()
	for key, value in response.headers {
		if key.to_lower() == 'mcp-session-id' && header_text(&value) {
			next = [value.clone()]
			break
		}
	}
	if message := response.read_error_copy() {
		return error('Failed reading response: ${message}'.to_owned())
	}
	if response.status < 200 || response.status >= 300 {
		detail := rust_trim(response.text.clone())
		status := status_display(response.status)
		if detail.len == 0 { return error('HTTP ${status}'.to_owned()) }
		chars := detail.runes()
		limited := chars[..if chars.len < 240 { chars.len } else { 240 }].string()
		return error('HTTP ${status}: ${limited}'.to_owned())
	}
	payload := parse_mcp_http_response(&response.text) or { return err }
	return RpcResponse{ session: next, payload: payload }
}

fn probe_payloads(init &json2.Any, tools_reply &json2.Any, duration u32) agentmanager.McpProbeResult {
	mut name := ?string(none)
	mut version := ?string(none)
	mut protocol := ?string(none)
	if info := j_get(init, 'serverInfo'.to_owned()) {
		if raw := j_get(&info, 'name'.to_owned()) { name = j_string(&raw) }
		if raw := j_get(&info, 'version'.to_owned()) { version = j_string(&raw) }
	}
	if raw := j_get(init, 'protocolVersion'.to_owned()) { protocol = j_string(&raw) }
	mut tools := []agentmanager.McpToolSummary{}
	if raw := j_get(tools_reply, 'tools'.to_owned()) {
		if raw is []json2.Any {
			for tool in raw {
				if raw_name := j_get(&tool, 'name'.to_owned()) {
					if text := j_string(&raw_name) {
						clean := rust_trim(text.clone())
						if clean.len == 0 { continue }
						mut description := ?string(none)
						if value := j_get(&tool, 'description'.to_owned()) {
							if d := j_string(&value) {
								trimmed := rust_trim(d.clone())
								if trimmed.len > 0 { description = trimmed }
							}
						}
						tools << agentmanager.McpToolSummary{ name: clean, description: description }
					}
				}
			}
		}
	}
	return agentmanager.McpProbeResult{ ok: true, server_name: name, server_version: version, protocol_version: protocol, tools: tools, duration_ms: duration }
}

fn probe_http_mcp_server(host &Host, server &coresettings.AgentMcpServer) agentmanager.McpProbeResult {
	start := time.sys_mono_now()
	raw_url := core_optional(&server.url) or { return failed_probe(start, 'URL is empty'.to_owned()) }
	url := rust_trim(raw_url.clone())
	if url.len == 0 { return failed_probe(start, 'URL is empty'.to_owned()) }
	mut headers := map[string]string{
		'accept': 'application/json, text/event-stream'
	}
	mut names := server.headers.keys()
	names.sort()
	for name in names {
		value := server.headers[name]
		if valid_header_name(&name) && valid_header_value(&value) {
			headers[name.to_lower()] = value.clone()
		}
	}
	client := host.cell.get().services.cell.get().value.http_client(&headers, 12000) or { return failed_probe(start, 'HTTP client error: ${err.msg()}'.to_owned()) }
	version := json2.encode(host.cell.get().config.package_version.clone())
	init_body := '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"OpenIDEA","version":${version}}}}'
	init := post_rpc(&client, &headers, &url, &[]string{}, init_body) or { return failed_probe(start, err.msg()) }
	notification := HttpRequest{ read_body: false, url: url.clone(), headers: rpc_headers(&headers, &init.session), body: '{"jsonrpc":"2.0","method":"notifications/initialized","params":{}}' }
	client.post(&notification) or {}
	mut tools := json2.Any(map[string]json2.Any{})
	if reply := post_rpc(&client, &headers, &url, &init.session, '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'.to_owned()) {
		tools = agentmanager.j_clone(&reply.payload)
	}
	return probe_payloads(&init.payload, &tools, elapsed_millis(start))
}
