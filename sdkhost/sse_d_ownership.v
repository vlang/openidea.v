module sdkhost

// Native support for the imported SSE EventStream constructor. The host facade
// transfers its owning response into this parser; it does not close it early.
pub struct SseEvent implements IClone {
pub mut:
	event string
	data  string
	id    ?string
	retry ?u32
}

pub struct MaybeSseEvent implements IClone {
pub mut:
	value ?SseEvent
}

pub struct SseParser {
mut:
	line       []u8
	after_cr   bool
	started    bool
	event_name string
	data       string
	has_data   bool
	ids        []string
	retry      ?u32
}

pub fn (mut p SseParser) push(bytes &[]u8) []SseEvent {
	mut result := []SseEvent{}
	for i in 0 .. bytes.len {
		byte := bytes[i]
		if p.after_cr {
			p.after_cr = false
			if byte == `\n` { continue }
		}
		if byte == `\n` || byte == `\r` {
			p.after_cr = byte == `\r`
			line := p.line.clone()
			p.line.clear()
			if event := p.line_done(&line) { result << event }
		} else {
			p.line << byte
		}
	}
	return result
}

fn (mut p SseParser) line_done(bytes &[]u8) ?SseEvent {
	mut line := utf8_lossy(bytes)
	if !p.started {
		p.started = true
		if line.starts_with('\ufeff') { line = line[3..].clone() }
	}
	if line.len == 0 { return p.dispatch() }
	if line.starts_with(':') { return none }
	colon := line.index(':') or { -1 }
	field := if colon < 0 { line.clone() } else { line[..colon].clone() }
	mut value := if colon < 0 { ''.to_owned() } else { line[colon + 1..].clone() }
	if value.starts_with(' ') { value = value[1..].clone() }
	match field {
		'event' { p.event_name = value.clone() }
		'data' {
			if p.has_data { p.data += '\n' }
			p.data += value
			p.has_data = true
		}
		'id' {
			if !value.contains('\0') { p.ids = [value.clone()] }
		}
		'retry' {
			if retry := parse_sse_retry(&value) { p.retry = retry }
		}
		else {}
	}
	return none
}

fn parse_sse_retry(text &string) ?u32 {
	value := *text
	start := if value.starts_with('+') { 1 } else { 0 }
	if start == value.len { return none }
	for i in start .. value.len { if value[i] < `0` || value[i] > `9` { return none } }
	digits := value[start..].clone()
	number := digits.parse_uint(10, 32) or { return none }
	return u32(number)
}

fn (mut p SseParser) dispatch() ?SseEvent {
	event_name := p.event_name.clone()
	retry := p.retry
	p.event_name = ''.to_owned()
	p.retry = none
	if !p.has_data { return none }
	p.has_data = false
	data := p.data.clone()
	p.data = ''.to_owned()
	return SseEvent{
		event: if event_name.len == 0 { 'message'.to_owned() } else { event_name }
		data:  data
		id:    if p.ids.len > 0 {
			p.ids[0].clone()
		} else {
			none
		}
		retry: retry
	}
}

pub struct EventStream implements Drop {
	stream ResponseStream
mut:
	parser   SseParser
	queued   []SseEvent
	done     bool
	released bool
}

pub fn (stream ResponseStream) events() EventStream {
	return EventStream{ stream: stream }
}

pub fn (s &EventStream) response() &ResponseStream { return &s.stream }

pub fn (mut s EventStream) next(timeout_ms u32) !MaybeSseEvent {
	for {
		if s.queued.len > 0 {
			item := s.queued[0].clone()
			s.queued.delete(0)
			return MaybeSseEvent{ value: item }
		}
		if s.done { return MaybeSseEvent{} }
		chunk := s.stream.read(64 << 10, timeout_ms) or { return err }
		s.done = chunk.done
		s.queued << s.parser.push(&chunk.bytes)
		if chunk.bytes.len == 0 && !chunk.done { return MaybeSseEvent{} }
	}
	return MaybeSseEvent{}
}

pub fn (s &EventStream) is_done() bool { return s.done && s.queued.len == 0 }

pub fn (mut s EventStream) drop() {
	if s.released { return }
	s.released = true
	s.stream.drop()
	s.queued.clear()
	s.parser.line.clear()
	s.parser.event_name = ''.to_owned()
	s.parser.data = ''.to_owned()
	s.parser.ids.clear()
}

// Rust-compatible lossy UTF-8, also used by the existing plugin runtime.
fn utf8_lossy(bytes &[]u8) string {
	mut out := []u8{}
	mut i := 0
	for i < bytes.len {
		lead := bytes[i]
		if lead < 0x80 {
			out << lead
			i++
			continue
		}
		length := if lead >= 0xc2 && lead <= 0xdf {
			2
		} else if lead >= 0xe0 && lead <= 0xef {
			3
		} else if lead >= 0xf0 && lead <= 0xf4 {
			4
		} else {
			0
		}
		if length == 0 {
			out << [u8(0xef), 0xbf, 0xbd]
			i++
			continue
		}
		mut valid := 1
		for valid < length && i + valid < bytes.len {
			byte := bytes[i + valid]
			if byte < 0x80 || byte > 0xbf { break }
			if valid == 1 && ((lead == 0xe0 && byte < 0xa0) || (lead == 0xed && byte > 0x9f) || (lead == 0xf0 && byte < 0x90) || (lead == 0xf4 && byte > 0x8f)) {
				break
			}
			valid++
		}
		if valid == length { out << bytes[i..i + length] } else { out << [u8(0xef), 0xbf, 0xbd] }
		i += valid
	}
	return out.bytestr()
}
