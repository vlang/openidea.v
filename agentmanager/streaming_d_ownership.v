module agentmanager

// Rust DefaultHasher::new uses SipHash-1-3 with zero keys. Keeping this small
// native implementation preserves its byte hashing and incremental prefix
// checks without retaining text buffers or calling a Rust runtime.
struct StreamHasher {
mut:
	v0         u64 = 0x736f6d6570736575
	v1         u64 = 0x646f72616e646f6d
	v2         u64 = 0x6c7967656e657261
	v3         u64 = 0x7465646279746573
	tail       u64
	tail_bytes u32
	length     u64
}

fn stream_rotate(value u64, count u32) u64 { return (value << count) | (value >> (64 - count)) }

fn (mut h StreamHasher) round() {
	h.v0 += h.v1
	h.v1 = stream_rotate(h.v1, 13)
	h.v1 ^= h.v0
	h.v0 = stream_rotate(h.v0, 32)
	h.v2 += h.v3
	h.v3 = stream_rotate(h.v3, 16)
	h.v3 ^= h.v2
	h.v0 += h.v3
	h.v3 = stream_rotate(h.v3, 21)
	h.v3 ^= h.v0
	h.v2 += h.v1
	h.v1 = stream_rotate(h.v1, 17)
	h.v1 ^= h.v2
	h.v2 = stream_rotate(h.v2, 32)
}

fn (mut h StreamHasher) block(value u64) {
	h.v3 ^= value
	h.round()
	h.v0 ^= value
}

fn (mut h StreamHasher) write(text &string) {
	h.length += u64(text.len)
	for b in text.bytes() {
		h.tail |= u64(b) << (8 * h.tail_bytes)
		h.tail_bytes++
		if h.tail_bytes == 8 {
			h.block(h.tail)
			h.tail = 0
			h.tail_bytes = 0
		}
	}
}

fn (hasher &StreamHasher) finish() u64 {
	mut h := *hasher
	h.block(h.tail | ((h.length & 0xff) << 56))
	h.v2 ^= 0xff
	for _ in 0 .. 3 { h.round() }
	return h.v0 ^ h.v1 ^ h.v2 ^ h.v3
}

fn stream_utf16_length(text &string) int {
	mut length := 0
	for character in text.runes() { length += if character > 0xffff { 2 } else { 1 } }
	return length
}

pub struct Sent {
pub:
	index int
	bytes int
	utf16 int
	hash  u64
}

pub fn new_sent(index int, text &string) Sent {
	return Sent{ index: index, bytes: text.len, utf16: stream_utf16_length(text), hash: sent_digest(text) }
}

pub fn sent_digest(text &string) u64 {
	mut hasher := StreamHasher{}
	hasher.write(text)
	return hasher.finish()
}

// `text` at `index` as sent after this, when it is this text with more at the end.
pub fn (sent &Sent) extended(index int, text &string) ?Sent {
	if sent.index != index || text.len <= sent.bytes || sent.bytes < 0 || ((*text)[sent.bytes] & 0xc0) == 0x80 {
		return none
	}
	mut hasher := StreamHasher{}
	hasher.write((*text)[..sent.bytes])
	if hasher.finish() != sent.hash { return none }
	more := (*text)[sent.bytes..]
	hasher.write(more)
	return Sent{ index: index, bytes: text.len, utf16: sent.utf16 + stream_utf16_length(more), hash: hasher.finish() }
}

// Whether `text` is exactly what was sent.
pub fn (sent &Sent) matches_text(text &string) bool {
	return text.len == sent.bytes && sent_digest(text) == sent.hash
}

// A running tool call as last sent: the entry without its output, and what was sent of that.
pub struct SentTool implements IClone {
pub mut:
	call   AgentEntry
	output Sent
}

// What each window was last sent of the entries that stream, so the next flush sends the rest.
pub struct Streamed {
pub mut:
	// The message each session streams now. A tagged key preserves None versus Some("").
	messages map[string]Sent
	// The tool calls still running, by session and entry index.
	tools map[string]SentTool
}

pub fn (mut streamed Streamed) clear() {
	streamed.messages.clear()
	streamed.tools.clear()
}

fn stream_session_key(session ?&string) string {
	if id := session { return '1' + *id }
	return '0'
}

fn stream_session_copy(session ?&string) ?string {
	if id := session { return id.clone() }
	return none
}

fn stream_insert_tool(mut target map[string]SentTool, key string, value SentTool) {
	target[key] = value
}

// The event that brings the UI's copy of entry `i` up to date: only the new text when
// it extends the message (or the tool output) last sent, else the whole entry; `None`
// when the UI's copy of a tool already is the entry.
pub fn entry_event(task &string, mut streamed Streamed, subagent ?string, index int, entry &AgentEntry) ?AgentEvent {
	if entry is AgentEntryTool { return tool_event(task, mut streamed, subagent, index, entry) }
	key := stream_session_key(&subagent)
	text := match entry {
		AgentEntryAgent { entry.text.clone() }
		AgentEntryThought { entry.text.clone() }
		else {
			if sent := streamed.messages[key] {
				if sent.index == index { streamed.messages.delete(key) }
			}
			return AgentEvent(AgentEventEntry{ task: task.clone(), subagent: subagent, index: u32(index), entry: entry.clone() })
		}
	}
	if old := streamed.messages[key] {
		if sent := old.extended(index, text) {
			streamed.messages[key.clone()] = sent
			return AgentEvent(AgentEventAppend{ task: task.clone(), subagent: subagent, index: u32(index), from: u32(old.utf16), text: text[old.bytes..].clone() })
		}
	}
	streamed.messages[key.clone()] = new_sent(index, text)
	return AgentEvent(AgentEventEntry{ task: task.clone(), subagent: subagent, index: u32(index), entry: entry.clone() })
}

// [`entry_event`] for a tool call: the output it grew by while the rest of it is unchanged.
pub fn tool_event(task &string, mut streamed Streamed, subagent ?string, index int, entry &AgentEntry) ?AgentEvent {
	if entry !is AgentEntryTool { return none }
	tool := AgentEntryTool{
		id:         entry.id.clone()
		title:      entry.title.clone()
		kind:       entry.kind.clone()
		status:     entry.status
		locations:  entry.locations.clone()
		images:     entry.images.clone()
		diffs:      entry.diffs.clone()
		started_ms: entry.started_ms
		ended_ms:   entry.ended_ms
		command:    entry.command
	}
	call := AgentEntry(tool)
	text := (entry.output or { '' }).clone()
	session := stream_session_key(&subagent)
	key := '${session.len}:${session}:${index}'
	if sent := streamed.tools[key] {
		if sent.call == call {
			if output := sent.output.extended(index, text) {
				bytes := sent.output.bytes
				from := sent.output.utf16
				stream_insert_tool(mut streamed.tools, key.clone(), SentTool{ call: call.clone(), output: output })
				return AgentEvent(AgentEventToolOutput{ task: task.clone(), subagent: subagent, index: u32(index), from: u32(from), text: text[bytes..].clone() })
			}
			if sent.output.matches_text(text) { return none }
		}
	}
	if entry.status in [.pending, .running] {
		stream_insert_tool(mut streamed.tools, key.clone(), SentTool{ call: call, output: new_sent(index, text) })
	} else {
		streamed.tools.delete(key)
	}
	return AgentEvent(AgentEventEntry{ task: task.clone(), subagent: subagent, index: u32(index), entry: entry.clone() })
}
