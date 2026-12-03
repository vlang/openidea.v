module sdkhost

pub enum ErrorKind {
	denied
	stale
	not_found
	invalid
	cancelled
	failed
}

pub struct Error implements IError, IClone {
pub:
	kind    ErrorKind
	message string
}

pub struct WireError implements IError, IClone {
pub:
	kind    ErrorKind
	message string
}

pub fn (e &Error) msg() string {
	return match e.kind {
		.denied { 'permission denied: ${e.message} is not granted' }
		.stale { 'the document changed in the meantime' }
		.not_found { 'not found: ${e.message}' }
		.invalid { 'invalid: ${e.message}' }
		.cancelled { 'cancelled' }
		.failed { e.message.clone() }
	}
}

pub fn (e &Error) code() int { return int(e.kind) }

pub fn (e &WireError) msg() string { return e.message.clone() }

pub fn (e &WireError) code() int { return int(e.kind) }

// A native ABI error retains the exact recoverable error variant and payload.
pub fn error_in(e &WireError) Error {
	return match e.kind {
		.denied { Error{ kind: .denied, message: e.message.clone() } }
		.stale { Error{ kind: .stale } }
		.not_found { Error{ kind: .not_found, message: e.message.clone() } }
		.invalid { Error{ kind: .invalid, message: e.message.clone() } }
		.cancelled { Error{ kind: .cancelled } }
		.failed { Error{ kind: .failed, message: e.message.clone() } }
	}
}

fn host_error(e IError) IError {
	if e is WireError { return error_in(e) }
	return e
}

fn unavailable(operation string) Error {
	return Error{ kind: .failed, message: 'native SDK ABI ${operation} is unavailable' }
}

pub fn range_in(r Range) Range {
	return Range{ start: Position{ line: r.start.line, character: r.start.character }, end: Position{ line: r.end.line, character: r.end.character } }
}

pub fn range_out(r Range) Range {
	return Range{ start: Position{ line: r.start.line, character: r.start.character }, end: Position{ line: r.end.line, character: r.end.character } }
}

pub fn range_from(r Range) Range { return range_in(r) }

pub fn range_to(r Range) Range { return range_out(r) }

fn wit_status_item(item &StatusItem) StatusItem {
	return StatusItem{
		text:    item.text.clone()
		tooltip: if value := item.tooltip {
			value.clone()
		} else {
			none
		}
		command: if value := item.command { value.clone() } else { none }
	}
}

fn wit_status_menu(menu &[]StatusMenuEntry) []StatusMenuEntry {
	mut result := []StatusMenuEntry{}
	for i in 0 .. menu.len {
		entry := menu[i]
		match entry {
			StatusMenuAction {
				result << StatusMenuAction{
					label:       entry.label.clone()
					description: if value := entry.description {
						value.clone()
					} else {
						none
					}
					command:     entry.command.clone()
					argument:    if value := entry.argument {
						value.clone()
					} else {
						none
					}
				}
			}
			StatusMenuSeparator { result << StatusMenuSeparator{} }
			StatusMenuHeader { result << StatusMenuHeader{ label: entry.label.clone() } }
		}
	}
	return result
}

fn pick_items(items &[]PickItem) []PickItem {
	mut result := []PickItem{}
	for i in 0 .. items.len {
		result << PickItem{
			key:         items[i].key.clone()
			label:       items[i].label.clone()
			description: if value := items[i].description {
				value.clone()
			} else {
				none
			}
		}
	}
	return result
}

pub struct WireDiagnostic implements IClone {
pub mut:
	range    Range
	severity Severity
	message  string
	code     ?string
	source   ?string
	tags     []string
	related  []RelatedInformation
}

pub struct WireFileProblems implements IClone {
pub mut:
	path        string
	source      string
	diagnostics []WireDiagnostic
}

pub fn diagnostic_in(d &WireDiagnostic) Diagnostic {
	mut related := []RelatedInformation{}
	for i in 0 .. d.related.len {
		related << RelatedInformation{ location: Location{ path: d.related[i].location.path.clone(), range: range_in(d.related[i].location.range) }, message: d.related[i].message.clone() }
	}
	return Diagnostic{
		range:       range_in(d.range)
		severity:    d.severity
		message:     d.message.clone()
		code:        if value := d.code {
			value.clone()
		} else {
			none
		}
		source:      if value := d.source { value.clone() } else { none }
		unnecessary: 'unnecessary' in d.tags
		deprecated:  'deprecated' in d.tags
		related:     related
	}
}

pub fn diagnostic_to(d &Diagnostic) WireDiagnostic {
	mut tags := []string{}
	if d.unnecessary { tags << 'unnecessary'.to_owned() }
	if d.deprecated { tags << 'deprecated'.to_owned() }
	mut related := []RelatedInformation{}
	for i in 0 .. d.related.len {
		related << RelatedInformation{ location: Location{ path: d.related[i].location.path.clone(), range: range_out(d.related[i].location.range) }, message: d.related[i].message.clone() }
	}
	return WireDiagnostic{
		range:    range_out(d.range)
		severity: d.severity
		message:  d.message.clone()
		code:     if value := d.code {
			value.clone()
		} else {
			none
		}
		source:   if value := d.source { value.clone() } else { none }
		tags:     tags
		related:  related
	}
}

pub fn diagnostic_to_wire(d &Diagnostic) WireDiagnostic { return diagnostic_to(d) }

pub fn draft_in(d &CommitDraft) CommitDraft {
	mut changes := []CommitChange{}
	for i in 0 .. d.changes.len { changes << d.changes[i].clone() }
	return CommitDraft{ revision: d.revision, message: d.message.clone(), amend: d.amend, changes: changes }
}

fn file_kind(kind FileKind) FileKind {
	return match kind {
		.file { FileKind.file }
		.directory { FileKind.directory }
		.symlink { FileKind.symlink }
		.other { FileKind.other }
	}
}

fn file_stat(s FileStat) FileStat {
	return FileStat{ kind: file_kind(s.kind), size: s.size, modified: s.modified }
}

pub struct WireHeader implements IClone {
pub mut:
	name  string
	value string
}

pub struct WireRequest implements IClone {
pub mut:
	method     string
	url        string
	headers    []WireHeader
	body       ?[]u8
	timeout_ms ?u32
}

pub struct WireHttpResponse implements IClone {
pub mut:
	status  u16
	headers []WireHeader
	body    []u8
}

pub struct WireWebSocketRequest implements IClone {
pub mut:
	url         string
	headers     []WireHeader
	subprotocol string
}

fn headers_out(headers &[]Pair) []WireHeader {
	mut result := []WireHeader{}
	for i in 0 .. headers.len {
		result << WireHeader{ name: headers[i].key.clone(), value: headers[i].value.clone() }
	}
	return result
}

fn headers_in(headers &[]WireHeader) []Pair {
	mut result := []Pair{}
	for i in 0 .. headers.len {
		result << Pair{ key: headers[i].name.clone(), value: headers[i].value.clone() }
	}
	return result
}

fn net_request(req &HttpRequest) WireRequest {
	return WireRequest{
		method:     req.method.clone()
		url:        req.url.clone()
		headers:    headers_out(&req.headers)
		body:       if body := req.body {
			body.clone()
		} else {
			none
		}
		timeout_ms: req.timeout_ms
	}
}

fn websocket_request_to(req &WebSocketRequest) WireWebSocketRequest {
	return WireWebSocketRequest{ url: req.url.clone(), headers: headers_out(&req.headers), subprotocol: req.subprotocol.clone() }
}

fn content_action_to(v &ContentAction) ContentAction {
	return ContentAction{
		id:      v.id.clone()
		label:   v.label.clone()
		icon:    if value := v.icon {
			value.clone()
		} else {
			none
		}
		primary: v.primary
		save:    v.save
	}
}

fn content_tab_to(v &ContentTab) ContentTab {
	mut actions := []ContentAction{}
	for i in 0 .. v.actions.len { actions << content_action_to(&v.actions[i]) }
	return ContentTab{
		key:       v.key.clone()
		title:     v.title.clone()
		file_name: if value := v.file_name {
			value.clone()
		} else {
			none
		}
		language:  if value := v.language { value.clone() } else { none }
		content:   v.content.clone()
		read_only: v.read_only
		actions:   actions
	}
}

fn content_diff_to(v &ContentDiff) ContentDiff {
	return ContentDiff{
		left:        v.left.clone()
		right:       v.right.clone()
		left_label:  if value := v.left_label {
			value.clone()
		} else {
			none
		}
		right_label: if value := v.right_label { value.clone() } else { none }
		title:       if value := v.title {
			value.clone()
		} else {
			none
		}
	}
}

fn file_diff_to(v &FileDiff) FileDiff {
	return FileDiff{
		left:        if value := v.left { value.clone() } else { none }
		right:       if value := v.right {
			value.clone()
		} else {
			none
		}
		left_label:  if value := v.left_label { value.clone() } else { none }
		right_label: if value := v.right_label {
			value.clone()
		} else {
			none
		}
		title:       if value := v.title { value.clone() } else { none }
	}
}

fn content_tab_reply_to(v &ContentTabReply) ContentTabReply {
	return ContentTabReply{
		content:   if value := v.content { value.clone() } else { none }
		saved:     v.saved
		read_only: v.read_only
		status:    if value := v.status {
			value.clone()
		} else {
			none
		}
		error:     if value := v.error { value.clone() } else { none }
		diff:      if diff := v.diff {
			content_diff_to(&diff)
		} else {
			none
		}
	}
}

fn chunk_in(c &Chunk) Chunk {
	return Chunk{ stdout: c.stdout.clone(), stderr: c.stderr.clone(), status: c.status }
}

fn event_kind_name(kind EventKind) string {
	return kind.str().replace('_', '-')
}
