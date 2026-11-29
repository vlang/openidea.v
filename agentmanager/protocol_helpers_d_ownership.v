module agentmanager

import encoding.utf8
import os
import strings
import time
import x.json2

// Translated from crates/ide-agent/src/lib.rs. Inputs written as references stay
// borrowed; returned prompts, strings, arrays and JSON values own their contents.

pub fn clean(prompt AgentPrompt) ?AgentPrompt {
	mut out := prompt
	out.text = out.text.trim_space().clone()
	if out.text != '' || out.images.len > 0 || out.files.len > 0 { return out }
	return none
}

pub fn permission_title(params &json2.Any) string {
	call := j_get(params, 'toolCall') or { j_null() }
	title := j_text(&call, 'title') or { '' }
	if (j_text(&call, 'kind') or { '' }) == 'execute' {
		command_value := j_ptr(&call, '/rawInput/command') or { j_null() }
		command := j_string(&command_value) or { '' }
		// Network approvals describe the host rather than approving command execution.
		if command != '' && !title.starts_with('Allow network access to ') {
			return 'Run ' + shown_command(command)
		}
		if title == '' {
			content := j_get(&call, 'content') or { j_null() }
			for part in j_array(&content) {
				value := j_ptr(&part, '/content/text') or { continue }
				text := j_string(&value) or { continue }
				return 'Run ' + text
			}
		}
	}
	return if title != '' { title.clone() } else { 'The agent asks for permission' }
}

// A command as a permission card shows it: the script of a `<shell> -c <script>` line.
pub fn shown_command(command &string) string {
	return shell_script(command) or { command.clone() }
}

// The script of a `<shell> -c <quoted script>` command line, when the whole line is exactly that.
pub fn shell_script(command &string) ?string {
	space := command.index(' ') or { return none }
	shell := (*command)[..space]
	if shell.all_after_last('/') !in ['sh', 'bash', 'zsh'] { return none }
	rest := (*command)[space + 1..]
	quoted := if rest.starts_with('-lc ') {
		rest[4..]
	} else if rest.starts_with('-c ') {
		rest[3..]
	} else {
		return none
	}
	chars := quoted.runes()
	mut out := []rune{}
	mut i := 0
	// Adjacent quoted words, e.g. 'a'\''b' or "a \"b\"".
	for i < chars.len {
		c := chars[i]
		i++
		match c {
			`'` {
				for {
					if i >= chars.len { return none }
					next := chars[i]
					i++
					if next == `'` { break }
					out << next
				}
			}
			`"` {
				for {
					if i >= chars.len { return none }
					next := chars[i]
					i++
					if next == `"` { break }
					if next != `\\` {
						out << next
						continue
					}
					if i >= chars.len { return none }
					escaped := chars[i]
					i++
					if escaped in [`"`, `\\`, `$`, rune(96)] {
						out << escaped
					} else if escaped != `\n` {
						out << `\\`
						out << escaped
					}
				}
			}
			`\\` {
				if i >= chars.len { return none }
				out << chars[i]
				i++
			}
			else { return none }
		}
	}
	return out.string()
}

// The questions a permission request asks, and whether they answer by question index.
// The Claude Code adapter carries them as `_meta.questions`, answered as the option id;
// Qwen Code (ACP) as `_meta.qwenQuestions`, answered with `answers` keyed by index beside
// the id of its Submit option.
pub fn asked_questions(params &json2.Any) ([]AgentQuestion, bool) {
	for i, pointer in ['/toolCall/_meta/questions', '/toolCall/_meta/qwenQuestions'] {
		value := j_ptr(params, pointer) or { continue }
		questions := protocol_questions(&value) or { continue }
		if questions.len > 0 { return questions, i == 1 }
	}
	return []AgentQuestion{}, false
}

// A typed decode of the external model preserves serde's required/default fields.
fn protocol_questions(value &json2.Any) ?[]AgentQuestion {
	if value !is []json2.Any { return none }
	mut out := []AgentQuestion{}
	for question in value {
		if !j_is_object(&question) { return none }
		text := j_text(&question, 'question') or { return none }
		header := protocol_default_string(&question, 'header') or { return none }
		answer_key := protocol_optional_string(&question, 'answerKey') or { return none }
		multi_value := j_get(&question, 'multiSelect') or { json2.Any(false) }
		multi := j_bool(&multi_value) or { return none }
		options_value := j_get(&question, 'options') or { return none }
		if options_value !is []json2.Any { return none }
		mut options := []AgentQuestionOption{}
		for option in options_value {
			if !j_is_object(&option) { return none }
			label := j_text(&option, 'label') or { return none }
			description := protocol_default_string(&option, 'description') or { return none }
			preview := protocol_optional_string(&option, 'preview') or { return none }
			options << AgentQuestionOption{ label: label, description: description, preview: preview.value }
		}
		out << AgentQuestion{ question: text, header: header, answer_key: answer_key.value, multi_select: multi, options: options }
	}
	return out
}

struct ProtocolOptionalString {
	value ?string
}

fn protocol_optional_string(value &json2.Any, key string) ?ProtocolOptionalString {
	field := j_get(value, key) or { return ProtocolOptionalString{} }
	if field is json2.Null { return ProtocolOptionalString{} }
	text := j_string(&field) or { return none }
	return ProtocolOptionalString{ value: text }
}

fn protocol_default_string(value &json2.Any, key string) ?string {
	field := j_get(value, key) or { return '' }
	return j_string(&field)
}

// ACP content blocks: the text, each file (embedded when its text is in `contents`, else
// a `resource_link`), then the images.
pub fn blocks(prompt &AgentPrompt, contents &[]?string) []json2.Any {
	mut out := []json2.Any{}
	if prompt.text != '' {
		out << json2.Any({
			'type': json2.Any('text')
			'text': json2.Any(prompt.text.clone())
		})
	}
	for i, path in prompt.files {
		uri := file_uri(path)
		if i < contents.len {
			if text := contents[i] {
				out << json2.Any({
					'type':     json2.Any('resource')
					'resource': json2.Any({
						'uri':  json2.Any(uri)
						'text': json2.Any(text.clone())
					})
				})
				continue
			}
		}
		out << json2.Any({
			'type': json2.Any('resource_link')
			'uri':  json2.Any(uri)
			'name': json2.Any(file_name(path))
		})
	}
	for item in prompt.images {
		out << json2.Any({
			'type':     json2.Any('image')
			'mimeType': json2.Any(item.media_type())
			'data':     json2.Any(item.data.clone())
		})
	}
	return out
}

// The text of a referenced file, when it is a small UTF-8 file.
pub fn embeddable(path &string) ?string {
	if !os.is_file(path) || os.file_size(path) > 256 * 1024 { return none }
	data := os.read_bytes(path) or { return none }
	text := data.bytestr()
	if !utf8.validate_str(text) { return none }
	return text
}

// A task file from before a field existed, with that field's empty value.
pub fn upgrade(file json2.Any) json2.Any {
	mut out := file
	if original_task := j_get(&out, 'task') {
		if j_is_object(&original_task) {
			mut task := j_object(&original_task)
			for key in ['config', 'commands', 'queue'] {
				if key !in task { j_insert(mut task, key.clone(), json2.Any([]json2.Any{})) }
			}
			if 'usage' !in task { j_insert(mut task, 'usage', j_null()) }
			if 'mcpOverrides' !in task {
				j_insert(mut task, 'mcpOverrides', json2.Any(map[string]json2.Any{}))
			}
			j_put(mut out, 'task', json2.Any(task))
		}
	}
	if original_entries := j_get(&out, 'entries') {
		if original_entries is []json2.Any {
			mut entries := []json2.Any{}
			for original in original_entries {
				mut entry := j_clone(&original)
				upgrade_entry(mut entry)
				entries << entry
			}
			j_put(mut out, 'entries', json2.Any(entries))
		}
	}
	return out
}

// Fills in what an entry saved by an earlier version leaves out.
pub fn upgrade_entry(mut entry json2.Any) {
	if (j_text(&entry, 'type') or { '' }) != 'user' { return }
	if entry is map[string]json2.Any {
		if 'attachments' !in entry { j_put(mut entry, 'attachments', json2.Any([]json2.Any{})) }
	}
}

pub enum NetworkWaitKind {
	recovered
	expired
	cancelled
	shut_down
}

pub struct NetworkWaitOutcome {
pub:
	kind   NetworkWaitKind
	forced bool
}

pub struct UsageLimit {
pub:
	resets_ms ?f64
}

// Why a turn failed.
pub struct Failure implements IClone {
pub:
	message string
	// The usage limit was reached: `Some(when it resets, if known)`.
	limit ?UsageLimit
	// Failed due to a transient outbound network / transport error.
	network bool
}

pub fn failure_from(message string) Failure {
	lower := message.to_lower()
	network := is_transient_network_text(lower)
	return Failure{ message: message, network: network }
}

pub fn is_transient_network_error(e &RpcError) bool {
	if !e.is_server() || acp_auth_required(e.code, e.message) { return false }
	if _ := usage_limit(e) { return false }
	if data := e.data {
		flag := j_ptr(&data, '/openidea/network') or { j_null() }
		if (j_bool(&flag) or { false }) || (j_text(&data, 'failureKind') or { '' }) == 'transport' {
			return true
		}
	}
	full := if data := e.data {
		with_details(e.message.clone(), &data).to_lower()
	} else {
		e.message.to_lower()
	}
	return is_transient_network_text(full)
}

pub fn is_transient_network_text(lower &string) bool {
	for word in ['400', '401', '403', '404', '422', 'bad request', 'unauthorized', 'forbidden',
		'invalid model'] {
		if lower.contains(word) { return false }
	}
	for word in ['network error', 'network is unreachable', 'connection reset', 'connection refused',
		'connection closed', 'connection timed out', 'tls handshake', 'enotfound', 'eai_again',
		'econnreset', 'econnrefused', 'etimedout', 'ehostunreach', 'enetunreach',
		'temporary failure in name resolution', 'failed to lookup address', 'failed to connect',
		'transport error', '502 bad gateway', '503 service unavailable', '504 gateway timeout'] {
		if lower.contains(word) { return true }
	}
	return false
}

pub fn proxy_host_port(raw &string) ?string {
	trimmed := raw.trim_space()
	if trimmed == '' { return none }
	without_scheme := if offset := trimmed.index('://') {
		trimmed[offset + 3..]
	} else {
		trimmed.clone()
	}
	authority := without_scheme.all_before('/')
	host_port := authority.all_after_last('@')
	if host_port == '' { return none }
	return if host_port.contains(':') { host_port.clone() } else { host_port + ':80' }
}

pub fn continuation_prompt_for(reason InterruptionReason) AgentPrompt {
	cause := match reason {
		.window_close { 'the project window was closed' }
		.quit { 'OpenIDEA quit' }
		.restart { 'OpenIDEA restarted' }
		.backend_upgrade { 'the OpenIDEA backend upgraded' }
		.backend_stop { 'the OpenIDEA backend stopped' }
		.unexpected_exit { 'OpenIDEA exited unexpectedly' }
		.network_timeout { 'the network connection dropped' }
	}
	return AgentPrompt{ text: 'The previous turn was interrupted because ${cause}. Inspect the current workspace and git state before repeating any side-effecting commands, then continue from where you left off.' }
}

// Whether `e` reports a usage or rate limit, and when it resets: as native agents report
// it (`data.openidea.usageLimit.resetsAtMs`), or as ACP agents word it.
pub fn usage_limit(e &RpcError) ?UsageLimit {
	if !e.is_server() { return none }
	if data := e.data {
		if limit := j_ptr(&data, '/openidea/usageLimit') {
			reset := j_get(&limit, 'resetsAtMs') or { j_null() }
			return UsageLimit{ resets_ms: j_number(&reset) }
		}
	}
	message := e.message.to_lower()
	for word in ['usage limit', 'rate limit', 'rate_limit', 'quota', 'too many requests', '429'] {
		if message.contains(word) { return UsageLimit{} }
	}
	return none
}

// An error's message with the detail ACP agents put in `data` (`{"details": …}` or a string):
// generic codes such as "Internal error" say nothing without it.
pub fn with_details(message string, data ?&json2.Any) string {
	mut details := ''
	if item := data {
		details = if item is string { item.clone() } else { j_text(item, 'details') or { '' } }
	}
	trimmed := details.trim_space()
	if trimmed == '' || message.contains(trimmed) { return message }
	if message.trim_space() == '' { return trimmed.clone() }
	return message + ': ' + trimmed
}

pub fn client_info() json2.Any {
	return json2.Any({
		'name':    json2.Any('OpenIDEA')
		'version': json2.Any('0.1.55')
	})
}

// What the agent said it can do, and whether it takes embedded files.
pub fn shown_background(tasks &[]json2.Any, known &[]AgentBackgroundTask) []AgentBackgroundTask {
	now := now_ms()
	mut out := []AgentBackgroundTask{}
	for task in tasks {
		id := j_text(task, 'task_id') or { continue }
		mut started := now
		for seen in known {
			if seen.id == id {
				started = seen.started_ms
				break
			}
		}
		out << AgentBackgroundTask{ id: id, kind: j_text(task, 'task_type') or { '' }, description: j_text(task, 'description') or { '' }, started_ms: started }
	}
	return out
}

// The method that adds a message to the running turn: OpenIDEA's own, or the
// `_session/steering` extension an agent advertises in the response's top-level `_meta`
// (OMP).
pub fn steer_method(init &Negotiated) ?string {
	if value := init.meta_value('/openidea/steer') {
		if j_bool(&value) or { false } { return '_openidea/steer' }
	}
	if meta := init.meta {
		if value := j_ptr(&meta, '/steering/supported') {
			if j_bool(&value) or { false } { return '_session/steering' }
		}
	}
	return none
}

pub fn capabilities_of(init &Negotiated) (AgentCapabilities, bool) {
	capabilities := AgentCapabilities{
		images:           init.prompt('image')
		fork:             init.session('fork')
		rollback:         protocol_meta_flag(init, '/openidea/rollback')
		steer:            if _ := steer_method(init) { true } else { false }
		background_tasks: protocol_meta_flag(init, '/openidea/backgroundTasks')
		context_usage:    protocol_meta_flag(init, '/openidea/contextUsage')
	}
	return capabilities, init.prompt('embeddedContext')
}

fn protocol_meta_flag(init &Negotiated, pointer string) bool {
	value := init.meta_value(pointer) or { return false }
	return j_bool(&value) or { false }
}

// The turns of a conversation: the user's messages that started one.
pub fn turn_starts(entries &[]AgentEntry) []int {
	mut out := []int{}
	for i, entry in entries {
		if entry is AgentEntryUser {
			if !entry.steered { out << i }
		}
	}
	return out
}

// The MCP servers of a session, and the names of the ones off for it.
pub struct McpForSession implements IClone {
pub mut:
	servers []json2.Any
	off     []string
}

// `_meta.openidea.ephemeral` of `session/new`: the native drivers start the session without
// saving it (Claude Code `--no-session-persistence`, Codex `ephemeral` threads).
pub fn mark_ephemeral(mut params json2.Any) {
	mut meta := j_get(&params, '_meta') or { json2.Any(map[string]json2.Any{}) }
	mut openidea := j_get(&meta, 'openidea') or { json2.Any(map[string]json2.Any{}) }
	if openidea !is map[string]json2.Any { openidea = json2.Any(map[string]json2.Any{}) }
	j_put(mut openidea, 'ephemeral', json2.Any(true))
	j_put(mut meta, 'openidea', openidea)
	j_put(mut params, '_meta', meta)
}

pub fn is_false(value &bool) bool { return !*value }

pub fn is_zero(value &u32) bool { return *value == 0 }

// The retry a [`RETRY_UPDATE`] announces, timed from `now`.
pub fn retry_of(update &json2.Any, now f64) ?AgentRetry {
	attempt_value := j_get(update, 'attempt') or { return none }
	attempt := j_u64(&attempt_value) or { return none }
	mut maximum := ?u32(none)
	if value := j_get(update, 'maxRetries') {
		if n := j_u64(&value) {
			if n <= u64(0xffffffff) { maximum = u32(n) }
		}
	}
	delay_value := j_get(update, 'retryDelayMs') or { j_null() }
	delay := j_u64(&delay_value) or { u64(0) }
	mut error_message := ?string(none)
	if message := j_text(update, 'error') {
		if message != '' { error_message = message.clone() }
	}
	return AgentRetry{
		attempt:     u32(if attempt > u64(0xffffffff) {
			u64(0xffffffff)
		} else {
			attempt
		})
		max_retries: maximum
		retry_at_ms: now + f64(delay)
		error:       error_message
	}
}

pub fn model_of(config &[]AgentConfigOption) ?string {
	for option in config {
		if (option.category or { '' }) == 'model' {
			value := option.current or { return none }
			return value.clone()
		}
	}
	return none
}

pub fn file_name(path &string) string {
	// Rust Path::file_name ignores trailing separators and current-directory
	// components, but returns no file name for a root, parent, or bare dot.
	mut normalized := path.clone()
	$if windows {
		normalized = normalized.replace('\\', '/')
	}
	parts := normalized.split('/')
	for index := parts.len - 1; index >= 0; index-- {
		part := parts[index]
		if part == '' || part == '.' { continue }
		if part == '..' { return path.clone() }
		return part.clone()
	}
	return path.clone()
}

// `file://` URI of an absolute path, percent-encoded.
pub fn file_uri(path &string) string {
	value := path.replace('\\', '/')
	mut out := strings.new_builder(value.len + 8)
	out.write_string(if value.starts_with('/') { 'file://' } else { 'file:///' })
	for b in value.bytes() {
		if (b >= `a` && b <= `z`) || (b >= `A` && b <= `Z`) || (b >= `0` && b <= `9`) || b in [
			`/`,
			`-`,
			`.`,
			`_`,
			`~`,
			`:`,
		] {
			out.write_u8(b)
		} else {
			out.write_string('%${b:02X}')
		}
	}
	return out.str()
}

// The title of a task: the first line of the prompt that says something. Text inside a code
// fence (```` ```text ````) is pasted material, so a line outside the fences wins; a prompt
// that is all one pasted block still names its task from inside it.
pub fn title_of(prompt &AgentPrompt) string {
	mut inside := ''
	mut outside := ''
	mut fenced := false
	for raw in prompt.text.split_into_lines() {
		line := raw.trim_space()
		if line.starts_with('```') || line.starts_with('~~~') {
			fenced = !fenced
		} else if line != '' {
			if fenced {
				if inside == '' { inside = line.clone() }
			} else {
				outside = line.clone()
				break
			}
		}
	}
	line := if outside != '' {
		outside.clone()
	} else if inside != '' {
		inside.clone()
	} else if prompt.files.len > 0 {
		file_name(prompt.files[0])
	} else {
		'Image'
	}
	chars := line.runes()
	return if chars.len > 60 { chars[..60].string() + '…' } else { line.clone() }
}

pub fn now_ms() f64 {
	millis := time.now().unix_milli()
	return if millis < 0 { 0.0 } else { f64(millis) }
}

// The user's home, for tools that keep state there (Codex sessions).
pub fn home_dir() ?string {
	if value := os.getenv_opt('HOME') { return value.clone() }
	return os.getenv_opt('USERPROFILE')
}

pub fn is_headless_protocol_error(code i64) bool {
	return code in [i64(-32700), -32600, -32601, -32602]
}

// Keeps `task.usage.size` aligned with the active model and `context_tier` when pricing
// metadata reports the selected tier's token limit.
pub fn sync_usage_context_size(mut task AgentTask) {
	mut usage := task.usage or { return }
	mut model_index := -1
	for i, option in task.config {
		if (option.category or { '' }) == 'model' {
			model_index = i
			break
		}
	}
	if model_index < 0 { return }
	model_id := task.config[model_index].current or { return }
	mut value_index := -1
	for i, value in task.config[model_index].values {
		if value.value == model_id {
			value_index = i
			break
		}
	}
	if value_index < 0 { return }
	pricing := task.config[model_index].values[value_index].pricing or { return }
	mut tier := 'default'
	for option in task.config {
		if config_is_context_option(option.id) {
			tier = (option.current or { 'default' }).clone()
			break
		}
	}
	selected := if tier in pricing.tiers {
		tier.clone()
	} else if 'default' in pricing.tiers {
		'default'
	} else {
		'long_context'
	}
	if selected !in pricing.tiers { return }
	tokens := pricing.tiers[selected].context_tokens or { return }
	if tokens > 0 {
		usage.size = tokens
		task.usage = usage
	}
}

// Exact small dependencies from acp/mod.rs and config.rs, retained here so these
// protocol decisions are functional while the surrounding modules are unported.
pub fn acp_auth_required(code i64, message &string) bool {
	if code == -32000 { return true }
	mut words := []string{}
	mut current := []rune{}
	for r in message.to_lower().runes() {
		if utf8.is_letter(r) || utf8.is_number(r) {
			current << r
		} else if current.len > 0 {
			words << current.string()
			current = []rune{}
		}
	}
	if current.len > 0 { words << current.string() }
	for i, word in words {
		if word == 'auth' || word.starts_with('authenticat') || word.starts_with('authoriz') || word.starts_with('unauthenticat') || word.starts_with('unauthoriz') || word.starts_with('oauth') {
			return true
		}
		if i + 2 < words.len && words[i] == 'not' && words[i + 1] == 'logged' && words[i + 2] == 'in' {
			return true
		}
		if i + 1 < words.len {
			if (word == 'logged' && words[i + 1] == 'out') || (word in ['sign', 'log'] && words[i + 1] == 'in') || (word == 'login' && words[i + 1] == 'required') {
				return true
			}
		}
	}
	return false
}

pub fn config_is_context_option(id &string) bool {
	return *id in ['context', 'context_tier', 'contextTier']
}
