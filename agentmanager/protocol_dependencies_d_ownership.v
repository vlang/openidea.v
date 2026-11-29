module agentmanager

import x.json2

// This small method is the exact dependency in model.rs: inspect decoded bytes
// instead of trusting a pasted image's possibly incorrect MIME declaration.
pub fn (image &AgentImage) media_type() string {
	head := protocol_base64(image.data[..if image.data.len < 16 { image.data.len } else { 16 }])
	if head.len >= 4 && head[0] == 0x89 && head[1] == `P` && head[2] == `N` && head[3] == `G` {
		return 'image/png'
	}
	if head.len >= 3 && head[0] == 0xff && head[1] == 0xd8 && head[2] == 0xff {
		return 'image/jpeg'
	}
	if head.len >= 4 && head[0] == `G` && head[1] == `I` && head[2] == `F` && head[3] == `8` {
		return 'image/gif'
	}
	if head.len >= 12 && head[..4].bytestr() == 'RIFF' && head[8..12].bytestr() == 'WEBP' {
		return 'image/webp'
	}
	return image.mime_type.clone()
}

// acp::normalize_base64 accepts URL-safe characters, skips padding/other bytes,
// and decodes partial heads; strict standard-library decoders differ here.
fn protocol_base64(data &string) []u8 {
	mut out := []u8{cap: data.len * 3 / 4}
	mut acc := u32(0)
	mut bits := u32(0)
	for b in data.bytes() {
		value := if b >= `A` && b <= `Z` {
			b - `A`
		} else if b >= `a` && b <= `z` {
			b - `a` + 26
		} else if b >= `0` && b <= `9` {
			b - `0` + 52
		} else if b in [`+`, `-`] {
			u8(62)
		} else if b in [`/`, `_`] {
			u8(63)
		} else {
			continue
		}
		acc = (acc << 6) | u32(value)
		bits += 6
		if bits >= 8 {
			bits -= 8
			out << u8(acc >> bits)
			acc &= (u32(1) << bits) - 1
		}
	}
	return out
}

// The driver a session's staged skills are staged for (`skills::stage` matches on it):
// the native CLIs take the farm, everything else (an ACP agent) gets the `/` menu filter.
pub fn stage_key(driver Driver) string {
	return match driver {
		.claude { 'claude' }
		.codex { 'codex' }
		.copilot { 'copilot' }
		.acp { 'acp' }
	}
}

// The session parameters `session/new`, `session/load` and `session/fork` share: the MCP
// servers, and the ones off for this session, so an agent that also loads its own
// configuration (Claude Code) can keep a same-named server of it off too — plus the
// session's staged skills for the drivers that take them, and the workspace's other roots.
pub fn session_params(cwd &string, mcp &McpForSession, skills ?&SkillsDelivery, memory ?&MemoryDelivery, roots &[]string) json2.Any {
	mut servers := []json2.Any{}
	for server in mcp.servers { servers << j_clone(&server) }
	mut params := json2.Any({
		'cwd':        json2.Any(cwd.clone())
		'mcpServers': json2.Any(servers)
	})
	if roots.len > 0 { j_put(mut params, 'additionalDirectories', j_values_strings(roots)) }
	mut meta := map[string]json2.Any{}
	if mcp.off.len > 0 { j_insert(mut meta, 'mcpServersOff', j_values_strings(mcp.off)) }
	if delivery := skills { j_insert(mut meta, 'skills', encode_skills_delivery(delivery)) }
	if delivery := memory {
		value := encode_memory_delivery(delivery)
		if j_is_object(&value) {
			object := j_object(&value)
			if object.len > 0 { j_insert(mut meta, 'memory', value) }
		}
	}
	if meta.len > 0 {
		j_put(mut params, '_meta', json2.Any({
			'openidea': json2.Any(meta)
		}))
	}
	return params
}
