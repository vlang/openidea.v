module lsphost

import lspmanager
import x.json2

fn own_locations(values []lspmanager.Location) []Location {
	mut out := []Location{}
	for v in values { out << Location{ path: v.path.clone(), range: Range(v.range), uri: v.uri } }
	return out
}

fn native_locations(values &[]Location) []lspmanager.Location {
	mut out := []lspmanager.Location{}
	for v in values {
		out << lspmanager.Location{ path: v.path.clone(), range: Range(v.range), uri: v.uri }
	}
	return out
}

fn own_references(r lspmanager.References) References {
	return References{ locations: own_locations(r.locations), classified: r.classified, incomplete: r.incomplete, libraries_skipped: r.libraries_skipped }
}

fn native_server(p &Project, q &ServerRequest, token &CancellationToken) !ServerReply {
	m := p.cell.get().manager.clone()
	pos := lspmanager.Pos(q.pos)
	range := lspmanager.Range(q.range)
	match q.op {
		.completion {
			r := m.completion(q.doc, pos, q.trigger, &token.inner) or { return err }
			return ServerReply{ completion: CompletionList{ is_incomplete: r.is_incomplete, items: decode_completions(&r.items) } }
		}
		.inline_completion {
			values := m.inline_completion(q.doc, pos, q.automatic, &token.inner) or { return err }
			mut items := []InlineCompletionItem{}
			for v in values {
				c := field(&v, 'command')
				items << InlineCompletionItem{ insert_text: field_text(&v, 'insertText'), range: optional_range(&v, 'range'), filter_text: field_optional(&v, 'filterText'), command: decode_command(&c), server: field_u64(&v, 'server') }
			}
			return ServerReply{ inline_items: items }
		}
		.resolve_completion {
			v := m.resolve_completion(q.doc, completion_json(&q.item)) or { return err }
			return ServerReply{ item: decode_completion(&v) }
		}
		.hover {
			v := m.hover(q.doc, pos, &token.inner) or { return err }
			return ServerReply{ payload: v }
		}
		.signature_help {
			v := m.signature_help(q.doc, pos) or { return err }
			return ServerReply{ payload: v }
		}
		.editable_arguments {
			v := m.editable_arguments(q.doc, pos) or { return err }
			return ServerReply{ payload: v }
		}
		.edit_argument {
			m.edit_argument(q.doc, pos, q.name.clone(), lspmanager.j_clone(&q.payload)) or { return err }
			return ServerReply{}
		}
		.goto {
			v := m.goto(q.doc, pos, lspmanager.GotoKind(q.kind)) or { return err }
			return ServerReply{ locations: own_locations(v) }
		}
		.implementations {
			mut positions := []lspmanager.Pos{}
			for point in q.positions { positions << lspmanager.Pos(point) }
			values := m.implementations(q.doc, &positions, &token.inner) or { return err }
			mut out := [][]Location{}
			for list in values { out << own_locations(list.clone()) }
			return ServerReply{ grouped_locations: out }
		}
		.implementation_locations {
			v := m.implementation_locations(q.doc, pos, native_locations(&q.locations), &token.inner) or { return err }
			return ServerReply{ locations: own_locations(v) }
		}
		.goto_implementation {
			callback := q.partial_locations
			v := m.goto_implementation(q.doc, pos, &token.inner, fn [callback] (values []lspmanager.Location) {
				callback(own_locations(values))
			}) or { return err }
			return ServerReply{ locations: own_locations(v) }
		}
		.file_references {
			v := m.file_references(q.doc, &token.inner) or { return err }
			return ServerReply{ locations: own_locations(v) }
		}
		.virtual_document {
			v := m.virtual_document(q.path.clone()) or { return err }
			return ServerReply{
				payload: json2.Any({
					'uri':               json2.Any(v.uri.clone())
					'text':              json2.Any(v.text.clone())
					'languageId':        json2.Any(v.language_id.clone())
					'title':             json2.Any(v.title.clone())
					'description':       optional_json(v.description)
					'decompiled':        json2.Any(v.decompiled)
					'encoding':          json2.Any(v.encoding.clone())
					'hasBom':            json2.Any(v.has_bom)
					'canReloadEncoding': json2.Any(v.can_reload_encoding)
				})
			}
		}
		.library_source_location {
			v := m.library_source_location(q.path.clone(), q.name.clone(), pos, &token.inner) or { return err }
			return ServerReply{
				locations: if l := v.value {
					[Location{ path: l.path.clone(), range: Range(l.range), uri: l.uri }]
				} else {
					[]Location{}
				}
			}
		}
		.references {
			callback := q.partial_references
			v := m.references_streaming(q.doc, pos, q.include_declaration, q.project_wide, q.libraries, &token.inner, fn [callback] (r lspmanager.References) {
				callback(own_references(r))
			}) or { return err }
			return ServerReply{ references: own_references(v) }
		}
		.prepare_rename {
			r := m.prepare_rename(q.doc, pos) or { return err }
			return ServerReply{ range: if v := r.value { ?Range(Range(v)) } else { ?Range(none) } }
		}
		.rename {
			r := m.rename(q.doc, pos, q.name.clone(), &token.inner) or { return err }
			return ServerReply{ renamed: Renamed{ preview: r.preview, edit: decode_workspace(&r.edit), incomplete: r.incomplete } }
		}
		.document_highlights {
			values := m.document_highlights(q.doc, pos) or { return err }
			mut highlights := []Highlight{}
			for v in values {
				r := field(&v, 'range')
				highlights << Highlight{
					range: decode_range(&r)
					kind:  match field_text(&v, 'kind') {
						'read' { .read }
						'write' { .write }
						else { .text }
					}
				}
			}
			return ServerReply{ highlights: highlights }
		}
		.workspace_symbols {
			v := m.workspace_symbols(q.name.clone(), &token.inner) or { return err }
			return ServerReply{ items: v }
		}
		.code_actions {
			v := m.code_actions(q.doc, range, q.only.clone()) or { return err }
			return ServerReply{ actions: decode_actions(&v) }
		}
		.code_action_query {
			v := m.code_action_query(q.doc, range, q.only.clone(), &token.inner) or { return err }
			return ServerReply{ query: CodeActionQuery{ actions: decode_actions(&v.actions), advertised_kinds: v.advertised_kinds } }
		}
		.resolve_code_action {
			v := m.resolve_code_action(q.doc, action_json(&q.action)) or { return err }
			return ServerReply{ action: decode_action(&v) }
		}
		.inlay_hints {
			v := m.inlay_hints(q.doc, range) or { return err }
			return ServerReply{ items: v }
		}
		.semantic_tokens {
			v := m.semantic_tokens(q.doc) or { return err }
			return ServerReply{ payload: v }
		}
		.code_lens {
			values := m.code_lens(q.doc) or { return err }
			mut items := []CodeLens{}
			for v in values {
				r := field(&v, 'range')
				c := field(&v, 'command')
				items << CodeLens{ range: decode_range(&r), command: decode_command(&c) }
			}
			return ServerReply{ code_lenses: items }
		}
		.document_links {
			values := m.document_links(q.doc) or { return err }
			mut out := []DocumentLink{}
			for v in values {
				r := field(&v, 'range')
				out << DocumentLink{ range: decode_range(&r), path: field_optional(&v, 'path'), url: field_optional(&v, 'url'), fragment: field_optional(&v, 'fragment'), tooltip: field_optional(&v, 'tooltip') }
			}
			return ServerReply{ links: out }
		}
		.document_colors {
			v := m.document_colors(q.doc) or { return err }
			return ServerReply{ items: v }
		}
		.color_presentations {
			v := m.color_presentations(q.doc, lspmanager.j_clone(&q.payload)) or { return err }
			return ServerReply{ items: v }
		}
		.call_hierarchy {
			v := m.call_hierarchy(q.doc, pos, lspmanager.HierarchyDirection(q.direction), &token.inner) or { return err }
			return ServerReply{
				payload: json2.Any({
					'root':       if r := v.root {
						lspmanager.j_clone(&r)
					} else {
						json2.Any(json2.Null{})
					}
					'items':      json2.Any(v.items.clone())
					'incomplete': optional_json(v.incomplete)
				})
			}
		}
		.type_hierarchy {
			v := m.type_hierarchy(q.doc, pos, lspmanager.HierarchyDirection(q.direction)) or { return err }
			return ServerReply{ items: v }
		}
		.prepare_type_hierarchy {
			v := m.prepare_type_hierarchy(q.doc, pos) or { return err }
			return ServerReply{ payload: v }
		}
		.servers {
			mut values := []ServerInfo{}
			for s in m.servers() {
				values << ServerInfo{
					id:      s.id
					name:    s.name.clone()
					payload: json2.Any({
						'root':      json2.Any(s.root.clone())
						'languages': strings_json(&s.languages)
						'status':    json2.Any(s.status.str())
						'pid':       if n := s.pid { json2.Any(n) } else { json2.Any(json2.Null{}) }
						'label':     json2.Any(s.label.clone())
					})
				}
			}
			return ServerReply{ servers: values }
		}
		.resend_diagnostics {
			m.resend_diagnostics()
			return ServerReply{}
		}
		.restart {
			m.restart(q.server or { 0 }) or { return err }
			return ServerReply{}
		}
		.stop {
			m.stop(q.server or { 0 }) or { return err }
			return ServerReply{}
		}
		.provides_command {
			return ServerReply{ flag: m.provides_command(q.doc, q.server, q.command.command.clone()) }
		}
		.execute_command {
			m.execute_command(q.doc, command_json(&q.command)) or { return err }
			return ServerReply{}
		}
		.resolve_command {
			v := m.resolve_command(q.doc, q.server or { 0 }, command_json(&q.command), q.items.clone(), &token.inner) or { return err }
			return ServerReply{ payload: v }
		}
		.execute_action_command {
			v := m.execute_action_command(q.doc, q.server or { 0 }, command_json(&q.command), q.items.clone(), &token.inner) or { return err }
			return ServerReply{ paths: v }
		}
		else { return missing_server(q) or { return err } }
	}
}
