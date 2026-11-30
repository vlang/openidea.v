module pluginruntime

fn min(a int, b int) int { return if a < b { a } else { b } }

fn max(a int, b int) int { return if a > b { a } else { b } }

fn clone_optional_location(value ?Location) ?Location {
	if location := value { return location.clone() }
	return none
}

fn clone_optional_string(value ?string) ?string {
	if text := value { return text.clone() }
	return none
}

pub fn clip(text string, maximum int) string {
	if text.len <= maximum { return text }
	mut end := max(0, maximum)
	for end > 0 && (text[end] & 0xc0) == 0x80 { end-- }
	return text[..end].clone()
}

pub fn opt_clip(value ?string, maximum int) ?string {
	if text := value { return clip(text.clone(), maximum) }
	return none
}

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
			b := bytes[i + valid]
			if b < 0x80 || b > 0xbf { break }
			if valid == 1 && ((lead == 0xe0 && b < 0xa0) || (lead == 0xed && b > 0x9f) || (lead == 0xf0 && b < 0x90) || (lead == 0xf4 && b > 0x8f)) {
				break
			}
			valid++
		}
		if valid == length { out << bytes[i..i + length] } else { out << [u8(0xef), 0xbf, 0xbd] }
		i += valid
	}
	return out.bytestr()
}

pub fn to_ipc(path &string) string {
	$if windows {
		return windows_ipc(path)
	}
	return path.clone()
}

pub fn windows_ipc(path &string) string {
	mut normalized := path.replace('\\', '/')
	if normalized.starts_with('//?/UNC/') {
		normalized = '//' + normalized[8..]
	} else if normalized.starts_with('//?/') {
		normalized = normalized[4..].clone()
	}
	return normalized
}

pub fn pos_to_wit(value Pos) WitPosition {
	return WitPosition{ line: value.line, character: value.col }
}

pub fn range_to_wit(value Range) WitRange {
	return WitRange{ start: pos_to_wit(value.start), end: pos_to_wit(value.end) }
}

pub fn range_from_wit(value WitRange) Range {
	return Range{ start: Pos{ line: value.start.line, col: value.start.character }, end: Pos{ line: value.end.line, col: value.end.character } }
}

pub fn location_from_wit(value WitLocation) Location {
	return Location{ path: value.path, range: range_from_wit(value.range) }
}

pub fn doc_to_wit(value &ProviderDocument) WitDocument {
	return WitDocument{ path: to_ipc(&value.path), language: value.language.clone(), version: value.version, text: value.text.clone() }
}

pub fn file_action_doc(value &ProviderDocument) WitDocument { return doc_to_wit(value) }

pub fn edit_from_wit(value WitTextEdit) TextEdit {
	return TextEdit{ range: range_from_wit(value.range), new_text: value.text }
}

fn edit_to_wit(value &TextEdit) WitTextEdit {
	return WitTextEdit{ range: range_to_wit(value.range), text: value.new_text.clone() }
}

fn file_edits_from(values &[]WitFileEdit) []FileEdit {
	mut out := []FileEdit{}
	for item in *values {
		mut edits := []TextEdit{}
		for edit in item.edits { edits << edit_from_wit(edit.clone()) }
		out << FileEdit{ path: item.path.clone(), edits: edits }
	}
	return out
}

fn file_edits_to(values &[]FileEdit) []WitFileEdit {
	mut out := []WitFileEdit{}
	for item in *values {
		mut edits := []WitTextEdit{}
		for edit in item.edits { edits << edit_to_wit(&edit) }
		out << WitFileEdit{ path: to_ipc(&item.path), edits: edits }
	}
	return out
}

pub fn code_action_from_wit(value WitCodeAction) CodeAction {
	return CodeAction{ title: clip(value.title.clone(), max_title), kind: opt_clip(clone_optional_string(value.kind), 64), preferred: value.preferred, edits: file_edits_from(&value.edits), data: opt_clip(clone_optional_string(value.data), 64 << 10) }
}

pub fn code_action_to_wit(value &CodeAction) WitCodeAction {
	return WitCodeAction{ title: value.title.clone(), kind: clone_optional_string(value.kind), preferred: value.preferred, edits: file_edits_to(&value.edits), data: clone_optional_string(value.data) }
}

pub fn file_action_from_wit(value WitCodeAction) CodeAction {
	mut operations := []FileOperation{}
	for op in value.operations[..min(value.operations.len, max_file_operations)] {
		operations << operation_from_wit(op.clone())
	}
	return CodeAction{ title: clip(value.title.clone(), max_title), kind: opt_clip(clone_optional_string(value.kind), 64), preferred: value.preferred, edits: file_edits_from(&value.edits), operations: operations, open: clone_optional_string(value.open), data: opt_clip(clone_optional_string(value.data), 64 << 10), file_action: true }
}

pub fn file_action_to_wit(value &CodeAction) WitCodeAction {
	mut operations := []FileOperation{}
	for op in value.operations {
		operations << FileOperation{ kind: op.kind, path: to_ipc(&op.path), new_path: to_ipc(&op.new_path), text: op.text.clone(), overwrite: op.overwrite }
	}
	open := if path := value.open { ?string(to_ipc(&path)) } else { ?string(none) }
	return WitCodeAction{ title: value.title.clone(), kind: clone_optional_string(value.kind), preferred: value.preferred, edits: file_edits_to(&value.edits), operations: operations, open: open, data: clone_optional_string(value.data) }
}

pub fn operation_from_wit(value FileOperation) FileOperation {
	return match value.kind {
		.create {
			FileOperation{ kind: .create, path: value.path.clone(), text: value.text.clone(), overwrite: value.overwrite }
		}
		.rename {
			FileOperation{ kind: .rename, path: value.path.clone(), new_path: value.new_path.clone() }
		}
		.delete { FileOperation{ kind: .delete, path: value.path.clone() } }
	}
}

pub fn commit_problem_from_wit(value WitCommitProblem) CommitProblem {
	if location := value.location {
		return CommitProblem{ message: clip(value.message.clone(), 4096), path: clip(location.path.clone(), 4096), range: range_from_wit(location.range) }
	}
	return CommitProblem{ message: clip(value.message.clone(), 4096) }
}

pub fn service_tab_from_wit(value ServiceTab) ServiceTab {
	mut body := ServicePane{}
	match value.body.kind {
		.message {
			body = ServicePane{ kind: .message, text: clip(value.body.text.clone(), 16 << 10) }
		}
		.text { body = ServicePane{ kind: .text, text: clip(value.body.text.clone(), max_text) } }
		.log {
			log := &value.body.log
			mut fit := args_fit(&log.args) && log.toggles.len <= max_log_toggles
			for toggle in log.toggles { if !args_fit(&toggle.args) { fit = false } }
			if fit {
				mut toggles := []ServiceLogToggle{}
				for toggle in log.toggles {
					toggles << ServiceLogToggle{ id: clip(toggle.id.clone(), 64), label: clip(toggle.label.clone(), max_title), args: toggle.args.clone() }
				}
				body = ServicePane{ kind: .log, log: ServiceLog{ program: clip(log.program.clone(), 256), args: log.args.clone(), toggles: toggles } }
			} else {
				body = ServicePane{ kind: .message, text: 'This log asks for more than ${max_log_args} arguments of ${max_log_arg} bytes or ${max_log_toggles} toggles.' }
			}
		}
	}
	return ServiceTab{ id: clip(value.id.clone(), 64), label: clip(value.label.clone(), max_title), body: body }
}

fn args_fit(args &[]string) bool {
	if args.len > max_log_args { return false }
	for arg in *args { if arg.len > max_log_arg { return false } }
	return true
}

pub fn parameter_label_from(value ParameterLabel) ParameterLabel {
	return match value.kind {
		.text { ParameterLabel{ kind: .text, text: clip(value.text.clone(), 4096) } }
		.offsets { ParameterLabel{ kind: .offsets, start: value.start, end: value.end } }
	}
}

pub fn parameter_from(value Parameter) Parameter {
	return Parameter{ label: parameter_label_from(value.label.clone()), documentation: opt_clip(clone_optional_string(value.documentation), 65536) }
}

pub fn signature_from(value Signature) Signature {
	mut parameters := []Parameter{}
	for p in value.parameters[..min(value.parameters.len, 10000)] {
		parameters << parameter_from(p.clone())
	}
	return Signature{ label: clip(value.label.clone(), 65536), documentation: opt_clip(clone_optional_string(value.documentation), 65536), parameters: parameters }
}

pub fn signature_help_from(value SignatureHelp) SignatureHelp {
	mut signatures := []Signature{}
	for s in value.signatures[..min(value.signatures.len, 10000)] {
		signatures << signature_from(s.clone())
	}
	return SignatureHelp{ signatures: signatures, active_signature: value.active_signature, active_parameter: value.active_parameter }
}

pub fn highlight_from(value WitHighlight) Highlight {
	return Highlight{ range: range_from_wit(value.range), kind: clip(value.kind, 65536) }
}

pub fn document_link_from(value WitDocumentLink) DocumentLink {
	return DocumentLink{ range: range_from_wit(value.range), target: clip(value.target, 65536) }
}

pub fn code_lens_from(value WitCodeLens) CodeLens {
	return CodeLens{ range: range_from_wit(value.range), title: clip(value.title.clone(), 65536), command: clip(value.command.clone(), 65536), argument: opt_clip(clone_optional_string(value.argument), 65536) }
}

pub fn fold_range_from(value FoldRange) FoldRange {
	return FoldRange{ start_line: value.start_line, end_line: value.end_line, kind: clip(value.kind, 65536) }
}

pub fn color_info_from(value WitColorInfo) ColorInfo {
	return ColorInfo{ range: range_from_wit(value.range), red: value.red, green: value.green, blue: value.blue, alpha: value.alpha }
}

pub fn document_symbol_from(value WitDocumentSymbol) DocumentSymbol {
	return DocumentSymbol{ name: clip(value.name.clone(), 65536), detail: clip(value.detail.clone(), 65536), kind: clip(value.kind.clone(), 65536), range: range_from_wit(value.range), selection_range: range_from_wit(value.selection_range), parent: value.parent }
}

pub fn gutter_action_from(value GutterAction) GutterAction {
	return GutterAction{ line: value.line, icon: opt_clip(clone_optional_string(value.icon), 65536), tooltip: clip(value.tooltip.clone(), 65536), command: clip(value.command.clone(), 65536), argument: opt_clip(clone_optional_string(value.argument), 65536) }
}

pub fn hover_action_from(value HoverAction) HoverAction {
	return HoverAction{ line: value.line, start_line: value.start_line, end_line: value.end_line, icon: opt_clip(clone_optional_string(value.icon), 65536), label: clip(value.label.clone(), 65536), tooltip: opt_clip(clone_optional_string(value.tooltip), 65536), command: clip(value.command.clone(), 65536), argument: opt_clip(clone_optional_string(value.argument), 65536) }
}

pub fn test_event_from_wit(value WitTestEvent) PluginTestEvent {
	location := if loc := value.location {
		?Location(location_from_wit(loc.clone()))
	} else {
		?Location(none)
	}
	// Variant fields stay typed; preserve IDs, duration and text without clipping.
	return match value.kind {
		.suite_started, .test_started {
			PluginTestEvent{ kind: value.kind, id: value.id.clone(), parent: clone_optional_string(value.parent), name: value.name.clone(), location: clone_optional_location(location) }
		}
		.passed {
			PluginTestEvent{ kind: .passed, id: value.id.clone(), duration_ms: value.duration_ms }
		}
		.failed {
			PluginTestEvent{ kind: .failed, id: value.id.clone(), duration_ms: value.duration_ms, message: value.message.clone(), expected: clone_optional_string(value.expected), actual: clone_optional_string(value.actual), location: clone_optional_location(location) }
		}
		.skipped {
			PluginTestEvent{ kind: .skipped, id: value.id.clone(), reason: clone_optional_string(value.reason) }
		}
		.output { PluginTestEvent{ kind: .output, id: value.id.clone(), text: value.text.clone() } }
		.other { PluginTestEvent{ kind: .other, extension: value.extension.clone() } }
	}
}
