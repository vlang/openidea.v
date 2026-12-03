module javacompile

import math
import x.json2

fn json_put(mut values map[string]json2.Any, key string, value json2.Any) { values[key] = value }

fn json_clone(value &json2.Any) json2.Any {
	return match value {
		string { json2.Any(value.clone()) }
		[]json2.Any {
			mut out := []json2.Any{}
			for item in value { out << json_clone(&item) }
			json2.Any(out)
		}
		map[string]json2.Any {
			mut out := map[string]json2.Any{}
			for key, item in value { json_put(mut out, key.clone(), json_clone(&item)) }
			json2.Any(out)
		}
		else { *value }
	}
}

fn json_field(value &json2.Any, key string) ?json2.Any {
	if value is map[string]json2.Any {
		for name, item in value { if name == key { return json_clone(&item) } }
	}
	return none
}

fn required(value &json2.Any, key string) !json2.Any {
	return json_field(value, key.clone()) or { return error('missing property ${key}') }
}

fn require_string(value &json2.Any) !string {
	if value is string { return value.clone() }
	return error('expected string')
}

fn string_field(value &json2.Any, key string) !string {
	item := required(value, key) or { return err }
	return require_string(&item)
}

fn bool_field(value &json2.Any, key string) !bool {
	item := required(value, key) or { return err }
	if item is bool { return item }
	return error('expected boolean')
}

struct OptionalText {
	present bool
	text    string
}

fn (value &OptionalText) option() ?string {
	if value.present { return value.text.clone() }
	return none
}

fn optional_string(value &json2.Any, key string) !OptionalText {
	item := json_field(value, key) or { return OptionalText{} }
	if item is json2.Null { return OptionalText{} }
	text := require_string(&item) or { return err }
	return OptionalText{ present: true, text: text }
}

fn number(value &json2.Any) !f64 {
	return match value {
		i64, int, i32, i16, i8, u64, u32, u16, u8, f64, f32 { value.f64() }
		else { return error('expected number') }
	}
}

fn unsigned(value &json2.Any) !u32 {
	match value {
		i64, int, i32, i16, i8 {
			n := value.i64()
			if n >= 0 && n <= 0xffffffff { return u32(n) }
		}
		u64, u32, u16, u8 {
			n := value.u64()
			if n <= 0xffffffff { return u32(n) }
		}
		else {}
	}
	return error('expected unsigned 32-bit integer')
}

fn unsigned_field(value &json2.Any, key string) !u32 {
	item := required(value, key) or { return err }
	return unsigned(&item)
}

fn finite_json(value f64) json2.Any {
	if math.is_nan(value) || math.is_inf(value, 0) { return json2.Any(json2.Null{}) }
	return json2.Any(value)
}

pub fn build_kind_json(value BuildKind) json2.Any { return json2.Any(value.str()) }

pub fn decode_build_kind(value &json2.Any) !BuildKind {
	text := require_string(value) or { return err }
	return match text {
		'build' { .build }
		'rebuild' { .rebuild }
		'artifacts' { .artifacts }
		else { return error('invalid BuildKind: ${text}') }
	}
}

pub fn build_system_json(value BuildSystem) json2.Any { return json2.Any(value.str()) }

pub fn decode_build_system(value &json2.Any) !BuildSystem {
	text := require_string(value) or { return err }
	return match text {
		'maven' { .maven }
		'gradle' { .gradle }
		'cargo' { .cargo }
		'go' { .go }
		'typescript' { .typescript }
		'cmake' { .cmake }
		'dotnet' { .dotnet }
		'javac' { .javac }
		else { return error('invalid BuildSystem: ${text}') }
	}
}

fn severity(value &json2.Any) !Severity {
	text := require_string(value) or { return err }
	return match text {
		'error' { .error }
		'warning' { .warning }
		'info' { .info }
		'hint' { .hint }
		else { return error('invalid Severity: ${text}') }
	}
}

fn position_json(value Pos) json2.Any {
	return json2.Any({
		'line': json2.Any(value.line)
		'col':  json2.Any(value.col)
	})
}

fn range_json(value Range) json2.Any {
	return json2.Any({
		'start': position_json(value.start)
		'end':   position_json(value.end)
	})
}

fn decode_position(value &json2.Any) !Pos {
	return Pos{ line: unsigned_field(value, 'line')!, col: unsigned_field(value, 'col')! }
}

fn decode_range(value &json2.Any) !Range {
	start := required(value, 'start') or { return err }
	end := required(value, 'end') or { return err }
	return Range{ start: decode_position(&start)!, end: decode_position(&end)! }
}

pub fn message_json(value &BuildMessage) json2.Any {
	return json2.Any({
		'severity': json2.Any(value.severity.str())
		'text':     json2.Any(value.text.clone())
		'path':     if value.path != none {
			json2.Any(value.path.clone())
		} else {
			json2.Any(json2.Null{})
		}
		'range':    if range := value.range { range_json(range) } else { json2.Any(json2.Null{}) }
		'code':     if value.code != none {
			json2.Any(value.code.clone())
		} else {
			json2.Any(json2.Null{})
		}
	})
}

pub fn decode_message(value &json2.Any) !BuildMessage {
	level := required(value, 'severity') or { return err }
	mut range := ?Range(none)
	if item := json_field(value, 'range') {
		if item !is json2.Null { range = decode_range(&item) or { return err } }
	}
	path := optional_string(value, 'path') or { return err }
	code := optional_string(value, 'code') or { return err }
	text := string_field(value, 'text') or { return err }
	return BuildMessage{ severity: severity(&level)!, text: text, path: path.option(), range: range, code: code.option() }
}

pub fn event_json(value &BuildEvent) json2.Any {
	mut out := map[string]json2.Any{}
	json_put(mut out, 'kind', json2.Any(value.kind.str()))
	match value.kind {
		.started {
			json_put(mut out, 'system', build_system_json(value.system))
			json_put(mut out, 'title', json2.Any(value.title.clone()))
		}
		.step {
			json_put(mut out, 'command', json2.Any(value.command.clone()))
			json_put(mut out, 'cwd', json2.Any(value.cwd.clone()))
		}
		.output {
			json_put(mut out, 'text', json2.Any(value.text.clone()))
			json_put(mut out, 'stderr', json2.Any(value.stderr))
		}
		.message { json_put(mut out, 'message', message_json(&value.message)) }
		.progress {
			json_put(mut out, 'message', json2.Any(value.progress_message.clone()))
			json_put(mut out, 'fraction', if f := value.fraction {
				finite_json(f64(f))
			} else {
				json2.Any(json2.Null{})
			})
		}
	}
	return json2.Any(out)
}

pub fn decode_event(value &json2.Any) !BuildEvent {
	kind := string_field(value, 'kind') or { return err }
	match kind {
		'started' {
			system := required(value, 'system') or { return err }
			title := string_field(value, 'title') or { return err }
			return BuildEvent{ kind: .started, system: decode_build_system(&system)!, title: title }
		}
		'step' {
			command := string_field(value, 'command') or { return err }
			cwd := string_field(value, 'cwd') or { return err }
			return BuildEvent{ kind: .step, command: command, cwd: cwd }
		}
		'output' {
			text := string_field(value, 'text') or { return err }
			return BuildEvent{ kind: .output, text: text, stderr: bool_field(value, 'stderr')! }
		}
		'message' {
			message := required(value, 'message') or { return err }
			decoded := decode_message(&message) or { return err }
			return BuildEvent{ kind: .message, message: decoded }
		}
		'progress' {
			mut fraction := ?f32(none)
			if raw := json_field(value, 'fraction') {
				if raw !is json2.Null { fraction = f32(number(&raw)!) }
			}
			text := string_field(value, 'message') or { return err }
			return BuildEvent{ kind: .progress, progress_message: text, fraction: fraction }
		}
		else { return error('invalid BuildEvent kind: ${kind}') }
	}
}

pub fn result_json(value &BuildResult) json2.Any {
	mut messages := []json2.Any{}
	for message in value.messages { messages << message_json(&message) }
	return json2.Any({
		'system':     build_system_json(value.system)
		'title':      json2.Any(value.title.clone())
		'success':    json2.Any(value.success)
		'errors':     json2.Any(value.errors)
		'warnings':   json2.Any(value.warnings)
		'durationMs': finite_json(value.duration_ms)
		'messages':   json2.Any(messages)
	})
}

pub fn decode_result(value &json2.Any) !BuildResult {
	system := required(value, 'system') or { return err }
	duration := required(value, 'durationMs') or { return err }
	raw_messages := required(value, 'messages') or { return err }
	mut messages := []BuildMessage{}
	if raw_messages is []json2.Any {
		for raw in raw_messages { messages << decode_message(&raw) or { return err } }
	} else {
		return error('expected messages array')
	}
	title := string_field(value, 'title') or { return err }
	return BuildResult{ system: decode_build_system(&system)!, title: title, success: bool_field(value, 'success')!, errors: unsigned_field(value, 'errors')!, warnings: unsigned_field(value, 'warnings')!, duration_ms: number(&duration)!, messages: messages }
}
