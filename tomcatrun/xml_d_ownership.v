module tomcatrun

import encoding.xml
import net
import strconv
import strings

// An owned lexical event retains original text for comments, declarations,
// whitespace and unchanged tags. Only selected start tags are reserialized.
enum XmlKind {
	text
	start
	empty
	end
	eof
}

struct XmlAttr implements IClone {
	name      string
	value     string
	raw_value string
}

struct XmlEvent implements IClone {
	kind XmlKind
	name string
	raw  string
mut:
	attrs []XmlAttr
}

fn (e &XmlEvent) attr(key string) ?string {
	for a in e.attrs {
		if a.name.to_lower() == key.to_lower() { return a.value.clone() }
	}
	return none
}

fn (e &XmlEvent) attribute(key string) string { return e.attr(key) or { '' } }

fn (mut e XmlEvent) set(key string, value string) {
	mut attrs := []XmlAttr{}
	for a in e.attrs { if a.name != key { attrs << a.clone() } }
	attrs << XmlAttr{ name: key, value: value.clone(), raw_value: escape(&value) }
	e.attrs = attrs
}

fn xml_space(raw &string, start int) int {
	mut i := start
	for i < raw.len && (*raw)[i] in [` `, `\t`, `\r`, `\n`] { i++ }
	return i
}

fn xml_name_end(raw &string, start int) int {
	mut i := start
	for i < raw.len && (*raw)[i] !in [` `, `\t`, `\r`, `\n`, `=`, `/`, `>`, `<`, `"`, `'`] { i++ }
	return i
}

fn xml_section(raw &string, start int, close string) !int {
	at := raw.index_after(close, start) or { return invalid('Unclosed XML section') }
	return at + close.len
}

fn xml_doctype(raw &string, start int) !int {
	mut i := start
	mut depth := 0
	mut quote := u8(0)
	for i < raw.len {
		ch := (*raw)[i]
		if quote != 0 {
			if ch == quote { quote = 0 }
		} else if ch in [`"`, `'`] {
			quote = ch
		} else if ch == `[` {
			depth++
		} else if ch == `]` && depth > 0 {
			depth--
		} else if ch == `>` && depth == 0 {
			return i + 1
		}
		i++
	}
	return invalid('Unclosed XML document type')
}

struct XmlReaderState {
mut:
	cursor int
	stack  []string
}

fn next_xml(raw &string, mut reader XmlReaderState) !XmlEvent {
	start := reader.cursor
	if start >= raw.len {
		if reader.stack.len > 0 { return invalid('Unclosed XML element') }
		return XmlEvent{ kind: .eof }
	}
	if (*raw)[start] != `<` {
		reader.cursor = raw.index_after('<', start) or { raw.len }
		return XmlEvent{ kind: .text, raw: raw[start..reader.cursor].clone() }
	}
	tail := &raw[start..]
	if tail.starts_with('<!--') {
		reader.cursor = xml_section(raw, start + 4, '-->')!
	} else if tail.starts_with('<![CDATA[') {
		reader.cursor = xml_section(raw, start + 9, ']]>')!
	} else if tail.starts_with('<?') {
		reader.cursor = xml_section(raw, start + 2, '?>')!
	} else if tail.starts_with('<!DOCTYPE') {
		reader.cursor = xml_doctype(raw, start + 9)!
	} else if tail.starts_with('<!') {
		return invalid('Invalid XML declaration')
	} else if tail.starts_with('</') {
		end := raw.index_after('>', start + 2) or { return invalid('Unclosed XML end tag') }
		name := raw[start + 2..end].trim_right(' \r\n\t')
		if reader.stack.len == 0 || reader.stack.last() != name {
			return invalid('Mismatched XML end tag ${name}')
		}
		reader.stack.delete_last()
		reader.cursor = end + 1
		return XmlEvent{ kind: .end, name: name, raw: raw[start..reader.cursor].clone() }
	} else {
		mut i := xml_name_end(raw, start + 1)
		if i == start + 1 { return invalid('Missing XML element name') }
		name := raw[start + 1..i].clone()
		mut attrs := []XmlAttr{}
		mut keys := map[string]bool{}
		for i < raw.len {
			before := i
			i = xml_space(raw, i)
			if i >= raw.len { break }
			if (*raw)[i] == `>` || ((*raw)[i] == `/` && i + 1 < raw.len && (*raw)[i + 1] == `>`) {
				empty := (*raw)[i] == `/`
				reader.cursor = i + if empty { 2 } else { 1 }
				if !empty { reader.stack << name.clone() }
				return XmlEvent{ kind: if empty { .empty } else { .start }, name: name, attrs: attrs, raw: raw[start..reader.cursor].clone() }
			}
			if i == before { return invalid('Expected whitespace before XML attribute') }
			key_start := i
			key_end := xml_name_end(raw, i)
			i = xml_space(raw, key_end)
			if key_end == key_start || i >= raw.len || (*raw)[i] != `=` {
				return invalid('XML attribute lacks a value')
			}
			i = xml_space(raw, i + 1)
			if i >= raw.len || (*raw)[i] !in [`"`, `'`] {
				return invalid('XML attribute must be quoted')
			}
			quote := (*raw)[i]
			i++
			value_start := i
			for i < raw.len && (*raw)[i] != quote { i++ }
			if i >= raw.len { return invalid('Unclosed XML attribute') }
			key := raw[key_start..key_end].clone()
			if key in keys { return invalid('Duplicate XML attribute ${key}') }
			keys[key.clone()] = true
			raw_value := raw[value_start..i].clone()
			normalized := raw_value.replace_each(['\r\n', ' ', '\r', ' ', '\n', ' ', '\t', ' '])
			value := xml.unescape_text(normalized) or { return invalid(err.msg()) }
			attrs << XmlAttr{ name: key, value: value, raw_value: raw_value }
			i++
		}
		return invalid('Unclosed XML start tag')
	}
	return XmlEvent{ kind: .text, raw: raw[start..reader.cursor].clone() }
}

fn xml_events(raw &string, tolerant bool) ![]XmlEvent {
	mut events := []XmlEvent{}
	mut reader := XmlReaderState{}
	for {
		event := next_xml(raw, mut reader) or {
			if tolerant { break }
			return err
		}
		if event.kind == .eof { break }
		events << event
	}
	return events
}

fn write_tag(e &XmlEvent, raw_values bool) string {
	mut b := strings.new_builder(e.raw.len + 64)
	b.write_string('<' + e.name)
	for a in e.attrs {
		value := if raw_values { a.raw_value.clone() } else { escape(&a.value) }
		b.write_string(' ' + a.name + '="' + value + '"')
	}
	b.write_string(if e.kind == .empty { '/>' } else { '>' })
	return b.str()
}

fn escape(text &string) string { return xml.escape_text(text.clone()) }

pub fn free_port() !u16 {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	address := listener.addr()!
	return address.port()
}

fn port_value(raw &string) ?u16 {
	if raw.len == 0 || raw.trim_space() != *raw { return none }
	value := strconv.parse_uint(*raw, 10, 16) or { return none }
	if value == 0 { return none }
	return u16(value)
}

pub fn read_server_xml_ports(raw &string) (?u16, ?u16, ?u16, ?u16) {
	mut http := ?u16(none)
	mut https := ?u16(none)
	mut ajp := ?u16(none)
	mut shutdown := ?u16(none)
	events := xml_events(raw, true) or { return http, https, ajp, shutdown }
	for e in events {
		if e.kind !in [.start, .empty] { continue }
		port := port_value(e.attribute('port'))
		if e.name == 'Server' && shutdown == none {
			shutdown = port
		} else if e.name == 'Connector' {
			protocol := e.attribute('protocol')
			ssl := e.attribute('SSLEnabled').to_lower() == 'true' || e.attribute('scheme').to_lower() == 'https' || e.attribute('secure').to_lower() == 'true'
			is_ajp := protocol.to_upper().contains('AJP')
			if ssl && https == none {
				https = port
			} else if is_ajp && ajp == none {
				ajp = port
			} else if !ssl && !is_ajp && http == none && (protocol == '' || protocol.contains('HTTP') || protocol.contains('Http')) {
				http = port
			}
		}
	}
	return http, https, ajp, shutdown
}

pub fn context_xml(doc_base &string, reload bool) string {
	return '<Context docBase="${escape(doc_base)}" reloadable="${reload}" />\n'
}

fn merge_context_xml(app &string, doc_base &string, reload bool) !string {
	events := xml_events(app, false)!
	mut b := strings.new_builder(app.len + 64)
	mut root := false
	for e in events {
		if e.kind in [.start, .empty] && !root {
			if e.name != 'Context' { return invalid('the root element is not <Context>') }
			root = true
			mut changed := e.clone()
			mut attrs := []XmlAttr{}
			for a in e.attrs {
				if a.name !in ['docBase', 'reloadable', 'path'] { attrs << a.clone() }
			}
			changed.attrs = attrs
			changed.set('docBase', doc_base.clone())
			changed.set('reloadable', reload.str())
			b.write_string(write_tag(&changed, true))
		} else {
			b.write_string(e.raw)
		}
	}
	if !root { return invalid('no <Context> element') }
	return b.str()
}

pub fn patch_server_xml(raw &string, http u16, shutdown u16, secret &string) !string {
	return patch_server_xml_with_ports(raw, TomcatPorts{ http: http, shutdown: shutdown }, secret)
}

pub fn patch_server_xml_with_ports(raw &string, ports TomcatPorts, secret &string) !string {
	events := xml_events(raw, false)!
	mut http_found := false
	mut https_found := false
	mut ajp_found := false
	mut b := strings.new_builder(raw.len + 128)
	for event in events {
		if event.kind !in [.start, .empty] {
			b.write_string(event.raw)
			continue
		}
		mut e := event.clone()
		protocol := e.attribute('protocol')
		ssl := e.attribute('SSLEnabled').to_lower() == 'true' || e.attribute('scheme').to_lower() == 'https' || e.attribute('secure').to_lower() == 'true'
		ajp := protocol.to_upper().contains('AJP')
		match e.name {
			'Server' {
				e.set('port', ports.shutdown.str())
				e.set('address', '127.0.0.1')
				e.set('shutdown', secret.clone())
			}
			'Connector' {
				if ssl && !https_found {
					p := ports.https or { free_port()! }
					e.set('port', p.str())
					https_found = true
				} else if ajp && !ajp_found {
					p := ports.ajp or { free_port()! }
					e.set('port', p.str())
					ajp_found = true
				} else if !ssl && !ajp && !http_found && (protocol == '' || protocol.contains('HTTP') || protocol.contains('Http')) {
					e.set('port', ports.http.str())
					http_found = true
					if p := ports.https { e.set('redirectPort', p.str()) }
				} else {
					e.set('port', free_port()!.str())
				}
			}
			'Engine' { e.set('name', 'Catalina') }
			'Host' {
				e.set('name', 'localhost')
				e.set('appBase', 'webapps')
				e.set('autoDeploy', 'true')
				e.set('deployOnStartup', 'true')
			}
			else {}
		}
		b.write_string(write_tag(&e, false))
	}
	if !http_found { return invalid('Tomcat server.xml has no HTTP connector') }
	if ports.https != none && !https_found {
		return invalid('Tomcat server.xml has no HTTPS connector')
	}
	if ports.ajp != none && !ajp_found { return invalid('Tomcat server.xml has no AJP connector') }
	return b.str()
}
