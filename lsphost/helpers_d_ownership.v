module lsphost

import os
import crypto.blake3
import x.json2
import lspmanager

pub fn completion_word_at(text &string, pos Pos) ?CompletionWord {
	lines := text.split('\n')
	if pos.line < 0 || pos.line >= lines.len || pos.col < 0 { return none }
	line := lines[pos.line].trim_right('\r')
	mut col := 0
	mut end := line.len
	mut offset := 0
	for r in line.runes() {
		if col >= pos.col {
			end = offset
			break
		}
		col += if r > 0xffff { 2 } else { 1 }
		offset += r.str().len
	}
	if col < pos.col { return none }
	head := line[..end]
	mut word_len := 0
	runes := head.runes()
	for i := runes.len - 1; i >= 0; i-- {
		r := runes[i]
		if !(completion_identifier_rune(r) || r == `_` || r == `$`) { break }
		word_len += r.str().len
	}
	return CompletionWord{ line: pos.line, before: head[..head.len - word_len].clone() }
}

pub fn (s &CompletionSession) resumes(doc u64, word &CompletionWord) bool {
	return s.doc == doc && s.word == *word && s.incomplete.len > 0
}

// A result is represented explicitly only while it must be merged with another
// provider. Ordinary public entry points still use V ! results.
struct ServerOutcome {
	reply       ServerReply
	error_value ?HostError
}

fn query(p &Project, q ServerRequest, cancel &CancellationToken) ServerOutcome {
	r := p.server(q, cancel) or { return ServerOutcome{ error_value: error_record(err) } }
	return ServerOutcome{ reply: r }
}

fn (o &ServerOutcome) value() !ServerReply {
	if err := o.error_value { return err.clone() }
	return o.reply.clone()
}

fn provider_server(server &ServerOutcome) !ServerReply {
	if err := server.error_value {
		if err.kind in [.not_found, .unavailable] { return ServerReply{} }
		return err.clone()
	}
	return server.reply.clone()
}

pub fn merge_language_locations(server []Location, plugin &[]Location) []Location {
	mut out := server
	for l in plugin { if !out.any(it == l) { out << l.clone() } }
	return out
}

pub fn merge_language_highlights(server []Highlight, plugin &[]PluginHighlight) []Highlight {
	mut out := server
	for h in plugin {
		if !out.any(it.range == h.range) {
			out << Highlight{
				range: h.range
				kind:  match h.kind {
					'read' { .read }
					'write' { .write }
					else { .text }
				}
			}
		}
	}
	return out
}

pub fn plugin_completion_kind(kind &string) ?CompletionKind {
	return match *kind {
		'text' { .text }
		'method' { .method }
		'function' { .function }
		'constructor' { .constructor }
		'field' { .field }
		'variable' { .variable }
		'class' { .class }
		'interface' { .interface_ }
		'module' { .module_ }
		'property' { .property }
		'unit' { .unit }
		'value' { .value }
		'enum' { .enum_ }
		'keyword' { .keyword }
		'snippet' { .snippet }
		'color' { .color }
		'file' { .file }
		'reference' { .reference }
		'folder' { .folder }
		'enum-member' { .enum_member }
		'constant' { .constant }
		'struct' { .struct_ }
		'event' { .event }
		'operator' { .operator }
		'type-parameter' { .type_parameter }
		else { none }
	}
}

pub fn plugin_completion(item PluginCompletionItem) CompletionItem {
	kind := if k := item.kind { plugin_completion_kind(&k) } else { ?CompletionKind(none) }
	documentation := if d := item.documentation {
		?Markup(Markup{ kind: 'markdown', value: d.clone() })
	} else {
		?Markup(none)
	}
	return CompletionItem{ label: item.label, detail: item.detail, kind: kind, documentation: documentation, sort_text: item.sort_text, filter_text: item.filter_text, insert_text: item.insert_text, is_snippet: item.snippet, replace_range: item.replace, additional_edits: item.additional_edits, server: plugin_server }
}

pub fn is_declaration_name(at &NodeAt) bool {
	field := at.node.field or { return false }
	if field != 'name' || at.ancestors.len == 0 { return false }
	return ['declaration', 'definition', 'declarator'].any(at.ancestors[0].kind.ends_with(it))
}

fn stringy(kind &string) bool {
	return kind.contains('string') || kind.contains('heredoc') || kind.contains('nowdoc')
}

pub fn string_at_node(at &NodeAt) bool {
	if stringy(&at.node.kind) { return true }
	part := ['content', 'fragment', 'escape'].any(at.node.kind.contains(it))
	return part && at.ancestors.len > 0 && stringy(&at.ancestors[0].kind)
}

pub fn identifier_at_node(at &NodeAt) bool {
	return at.node.kind.contains('identifier') || at.node.kind in ['name', 'constant', 'label_name',
		'variable_name', 'instance_variable', 'class_variable', 'global_variable']
}

fn definition_targets(server &ServerOutcome, plugin []Location, in_string bool) ![]Location {
	if plugin.len == 0 {
		r := server.value() or { return err }
		return without_generated_helpers(r.locations)
	}
	if in_string { return plugin }
	mut out := plugin
	for l in without_generated_helpers(server.reply.locations.clone()) {
		if !out.any(it.path == l.path && it.range.start.line == l.range.start.line) {
			out << l.clone()
		}
	}
	return out
}

fn generated_helper(location &Location) bool {
	path := location.path.replace('\\', '/')
	file := path.all_after_last('/')
	return file.starts_with('_ide_helper') || file == '.phpstorm.meta.php' || path.contains('/vendor/_laravel_ide')
}

pub fn without_generated_helpers(locations []Location) []Location {
	if locations.all(generated_helper(&it)) { return locations }
	return locations.filter(!generated_helper(&it))
}

pub fn indexed_lsp_error(err IError) !MaybeString {
	return match error_kind(&err) {
		.not_found, .unavailable { MaybeString{} }
		.protocol { MaybeString{ value: 'serverFailed'.to_owned() } }
		else { return err }
	}
}

fn simplify_path(path &string) string {
	$if windows {
		if path.starts_with('\\\\?\\UNC\\') { return '\\\\' + path[8..] }
		if path.starts_with('\\\\?\\') { return path[4..].clone() }
	}
	return path.clone()
}

pub fn merge_indexed_references(server References, symbol &IndexedSymbol) References {
	mut out := server
	for file in symbol.files {
		path := simplify_path(&file.path)
		for range in file.ranges {
			if !out.locations.any(simplify_path(&it.path) == path && it.range == range && it.uri == none) {
				out.locations << Location{ path: file.path.clone(), range: range }
			}
		}
	}
	return out
}

fn pos_lt(a lspmanager.Pos, b lspmanager.Pos) bool {
	return a.line < b.line || (a.line == b.line && a.col < b.col)
}

pub fn utf16_offset(text &string, pos Pos) ?int {
	if pos.line < 0 || pos.col < 0 { return none }
	mut line := 0
	mut col := 0
	mut offset := 0
	for r in text.runes() {
		if line == pos.line && col == pos.col { return offset }
		if r == `\n` {
			if line == pos.line { return none }
			line++
			col = 0
		} else {
			col += if r > 0xffff { 2 } else { 1 }
		}
		offset += r.str().len
	}
	if line == pos.line && col == pos.col { return offset }
	return none
}

pub fn native_snapshot_hash(text &string) string {
	return blake3.sum256(text.replace('\r\n', '\n').replace('\r', '\n').bytes()).hex()
}

fn contains_path(root &string, path &string) bool {
	if *root == *path { return true }
	return path.starts_with(root.trim_right('/\\') + os.path_separator)
}

fn git_name(path &string) bool {
	return path.replace('\\', '/').split('/').any(it.all_before(':').trim_right('. ').to_lower() == '.git')
}

fn resolve_symbolic_target(path &string, depth int) !string {
	target := os.readlink(*path) or { return err }
	joined := if os.is_abs_path(target) {
		target.clone()
	} else {
		os.join_path(os.dir(*path), target)
	}
	// Keep the owned link target and joined path in one function scope. The
	// recursive result has a separate owner when this scope is released.
	resolved := resolve_write_target(&joined, depth - 1) or { return err }
	return resolved
}

fn resolve_write_target(path &string, depth int) !string {
	if depth < 0 { return failure(.invalid_input, 'too many symbolic links') }
	if os.is_link(*path) {
		return resolve_symbolic_target(path, depth) or { return err }
	}
	if os.exists(*path) { return os.real_path(*path) }
	parent := os.dir(*path)
	if parent == *path { return failure(.invalid_input, 'no directory to put it in') }
	real := resolve_write_target(&parent, depth) or { return err }
	joined := os.join_path(real, os.file_name(*path))
	if joined != *path { return resolve_write_target(&joined, depth) or { return err } }
	return joined
}

fn resolve_entry(path &string) !string {
	clean := os.norm_path(*path)
	name := os.file_name(clean)
	if name == '' || clean == os.dir(clean) {
		return failure(.invalid_input, 'path has no filename')
	}
	mut parent := os.dir(clean)
	mut missing := []string{}
	for !os.exists(parent) {
		if os.is_link(parent.clone()) { return failure(.invalid_input, 'dangling parent link') }
		name_part := os.file_name(parent.clone())
		above := os.dir(parent.clone())
		if above == parent { return failure(.invalid_input, 'path has no existing parent') }
		missing << name_part
		parent = above
	}
	mut real := os.real_path(parent)
	for i := missing.len - 1; i >= 0; i-- { real = os.join_path(real, missing[i]) }
	return os.join_path(real, name)
}

fn resolve_for_root(root &string, path &string, writable bool) !string {
	if path.len == 0 { return failure(.invalid_input, 'empty path') }
	if !os.is_dir(*root) { return failure(.invalid_input, 'project root unavailable') }
	real_root := os.real_path(*root)
	joined := if os.is_abs_path(*path) { path.clone() } else { os.join_path(real_root, *path) }
	real := if writable {
		resolve_write_target(&joined, 40) or { return err }
	} else {
		resolve_entry(&joined) or { return err }
	}
	if !contains_path(&real_root, &real) {
		return failure(.invalid_input, '${*path}: access outside the project root is not allowed')
	}
	rel := real[real_root.len..]
	canonical := os.real_path(real)
	canonical_rel := if contains_path(&real_root, &canonical) {
		canonical[real_root.len..].clone()
	} else {
		''.to_owned()
	}
	if git_name(&rel) || git_name(&canonical_rel) {
		return failure(.invalid_input, "${*path}: writing git's own files is not allowed")
	}
	return real
}

pub fn native_resolve_path(roots &[]string, path &string, writable bool) !string {
	mut refusal := '${*path}: access outside the project root is not allowed'
	for i, root in roots {
		resolved := resolve_for_root(root, path, writable) or {
			if i == 0 { refusal = err.msg() }
			continue
		}
		return resolved
	}
	return failure(.invalid_input, refusal)
}

fn action_ref_json(r &PluginActionRef) json2.Any {
	mut out := map[string]json2.Any{}
	out['plugin'] = json2.Any(r.plugin.clone())
	out['data'] = if d := r.data { json2.Any(d.clone()) } else { json2.Any(json2.Null{}) }
	out['open'] = if p := r.open { json2.Any(p.clone()) } else { json2.Any(json2.Null{}) }
	if r.file { out['file'] = json2.Any(true) }
	return json2.Any(out)
}

fn action_ref(value &json2.Any) ?PluginActionRef {
	plugin := lspmanager.j_get(value, 'plugin') or { return none }
	name := lspmanager.j_string(&plugin) or { return none }
	d := lspmanager.j_get(value, 'data') or { json2.Any(json2.Null{}) }
	p := lspmanager.j_get(value, 'open') or { json2.Any(json2.Null{}) }
	f := lspmanager.j_get(value, 'file') or { json2.Any(false) }
	if d !is string && d !is json2.Null { return none }
	if p !is string && p !is json2.Null { return none }
	if f !is bool { return none }
	return PluginActionRef{ plugin: name, data: lspmanager.j_string(&d), open: lspmanager.j_string(&p), file: f }
}

fn json_argument(args &string) !json2.Any {
	return json2.decode[json2.Any](*args) or { return failure(.invalid_input, 'invalid refactoring arguments: ${err.msg()}') }
}

fn json_strings(values &[]json2.Any) []string {
	mut out := []string{}
	for value in values { out << value.json_str() }
	return out
}
