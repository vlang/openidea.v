module agentmanager

import x.json2

// Concrete ownership boundary for sibling conversation/timeline modules. The
// manager keeps native entries and serializes only when crossing ACP or disk.
pub struct SavedSubagent implements IClone {
pub mut:
	id      string
	parent  ?string
	entries []AgentEntry
}

struct Timeline {
mut:
	entries []AgentEntry
}

struct Conversation {
mut:
	main      Timeline
	subagents []SavedSubagent
}

fn (mut timeline Timeline) push(entry AgentEntry) int {
	index := timeline.entries.len
	timeline.entries << entry
	return index
}

fn conversation_restore(entries []AgentEntry, subs []SavedSubagent) Conversation {
	return Conversation{ main: Timeline{ entries: entries }, subagents: subs }
}

fn (c &Conversation) saved_subagents() []SavedSubagent { return c.subagents.clone() }

fn (c &Conversation) entries(session ?string) ?[]AgentEntry {
	if id := session {
		for sub in c.subagents { if sub.id == id { return sub.entries.clone() } }
		return none
	}
	return c.main.entries.clone()
}

fn (c &Conversation) entry(session ?string, index int) ?AgentEntry {
	if id := session {
		for sub in c.subagents {
			if sub.id == id && index >= 0 && index < sub.entries.len {
				return sub.entries[index].clone()
			}
		}
		return none
	}
	if index < 0 || index >= c.main.entries.len { return none }
	return c.main.entries[index].clone()
}

fn (c &Conversation) owner(session ?string) ?string {
	if id := session {
		for sub in c.subagents { if sub.id == id { return id.clone() } }
	}
	return none
}

fn (c &Conversation) label(id string) ?string {
	for entry in c.main.entries {
		if entry is AgentEntrySubagent && entry.id == id {
			return entry.title or { entry.description or { return none } }
		}
	}
	return none
}

fn (mut c Conversation) truncate(length int) {
	if length < c.main.entries.len { c.main.entries = c.main.entries[..length].clone() }
	if length == 0 { c.subagents.clear() }
}

fn (mut c Conversation) end_turn(done ?f64) []DirtyIndex {
	mut out := []DirtyIndex{}
	for i, mut entry in c.main.entries {
		match mut entry {
			AgentEntryUser {
				if entry.done_ms == none && !entry.steered {
					entry.done_ms = done
					out << DirtyIndex{ index: i }
				}
			}
			AgentEntryTool {
				if entry.status in [.pending, .running] {
					entry.status = .completed
					entry.ended_ms = done
					out << DirtyIndex{ index: i }
				}
			}
			else {}
		}
	}
	return out
}

fn (mut c Conversation) settle(now f64) []DirtyIndex { return c.end_turn(now) }

fn (mut c Conversation) apply(session ?string, update &json2.Any, now f64) []DirtyIndex {
	session_owner := OptionalValue[string]{ value: c.owner(session) }
	mut entries := c.entries(conversation_session_copy(&session_owner)) or { return []DirtyIndex{} }
	kind := j_text(update, 'sessionUpdate') or { '' }
	mut changed := []int{}
	if kind in ['agent_message_chunk', 'agent_thought_chunk', 'user_message_chunk'] {
		content := j_get(update, 'content') or { j_null() }
		text := j_text(&content, 'text') or { '' }
		if text != '' {
			mut append := false
			if entries.len > 0 {
				mut last := entries[entries.len - 1].clone()
				match mut last {
					AgentEntryAgent {
						if kind == 'agent_message_chunk' {
							last.text += text
							append = true
						}
					}
					AgentEntryThought {
						if kind == 'agent_thought_chunk' {
							last.text += text
							append = true
						}
					}
					else {}
				}
				if append {
					entries[entries.len - 1] = last
					changed << entries.len - 1
				}
			}
			if !append {
				entry := if kind == 'agent_thought_chunk' {
					AgentEntry(AgentEntryThought{ text: text.clone(), started_ms: now })
				} else if kind == 'user_message_chunk' {
					AgentEntry(AgentEntryUser{ text: text.clone(), sent_ms: now })
				} else {
					AgentEntry(AgentEntryAgent{ text: text.clone() })
				}
				changed << entries.len
				entries << entry
			}
		}
	} else if kind in ['tool_call', 'tool_call_update'] {
		id := j_text(update, 'toolCallId') or { return []DirtyIndex{} }
		mut index := -1
		for i, e in entries {
			if e is AgentEntryTool && e.id == id {
				index = i
				break
			}
		}
		mut tool := AgentEntryTool{ id: id.clone(), started_ms: now }
		if index >= 0 {
			old := entries[index].clone()
			if old is AgentEntryTool { tool = copy_tool_entry(old) }
		}
		if title := j_text(update, 'title') { tool.title = title.clone() }
		if tool_kind := j_text(update, 'kind') { tool.kind = tool_kind.clone() }
		if status := j_text(update, 'status') {
			tool.status = match status {
				'in_progress' { .running }
				'completed' { .completed }
				'failed' { .failed }
				else { .pending }
			}
			if tool.status in [.completed, .failed] { tool.ended_ms = now }
		}
		if content := j_get(update, 'content') {
			mut text := []string{}
			for item in j_array(&content) {
				block := j_get(&item, 'content') or { j_clone(&item) }
				if t := j_text(&block, 'text') { text << t.clone() }
			}
			if text.len > 0 { tool.output = text.join('\n') }
		}
		if index < 0 {
			index = entries.len
			entries << AgentEntry(tool)
		} else {
			entries[index] = AgentEntry(tool)
		}
		changed << index
	}
	if id := conversation_session_copy(&session_owner) {
		for mut sub in c.subagents {
			if sub.id == id {
				sub.entries = entries.clone()
				break
			}
		}
	} else {
		c.main.entries = entries.clone()
	}
	mut out := []DirtyIndex{}
	for i in changed {
		out << DirtyIndex{ session: conversation_session_copy(&session_owner), index: i }
	}
	return out
}

fn copy_tool_entry(entry &AgentEntryTool) AgentEntryTool { return entry.clone() }

fn conversation_session_copy(value &OptionalValue[string]) ?string {
	if session := value.value { return session.clone() }
	return none
}
