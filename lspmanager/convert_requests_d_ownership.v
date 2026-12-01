module lspmanager

import x.json2

fn (m &LspManager) response_conv(enc Encoding, snap &DocSnap) Conv {
	mut cache := map[string]CachedText{}
	if snap.path != '' {
		cache[snap.path] = CachedText{ found: true, text: snap.text.clone() }
	}
	return Conv{ enc: enc, manager: m.clone(), cache: cache }
}

fn (m &LspManager) convert(kind string, snap &DocSnap, target &Target, value json2.Any) !json2.Any {
	mut c := m.response_conv(target.enc(), snap)
	path := &snap.path
	return match kind {
		'hover' { hover(mut c, path, &value) }
		'signature_help' { signature_help(c.enc, &value) }
		'document_symbols' { arr(document_symbols(mut c, path, &value)) }
		'workspace_symbols' { arr(workspace_symbols(mut c, &value)) }
		'lsp_completion_item' { lsp_completion_item(&snap.text, c.enc, &value) }
		'overlay_completion' {
			original := field(&value, 'original')
			resolved := field(&value, 'resolved')
			mut out := j_object(&original)
			overlay_completion(mut c, path, mut out, &resolved, false)
			obj(out)
		}
		'inline_completion_items' {
			arr(inline_completion_items(mut c, path, &value, target.server.id))
		}
		'code_action' { code_action(mut c, path, &value, target.server.id, &target.server.name) }
		'lsp_code_action' { lsp_code_action(&value) }
		'merge_code_action' {
			original := field(&value, 'original')
			resolved := field(&value, 'resolved')
			merge_code_action(mut c, &original, &resolved)
		}
		'workspace_edit' { workspace_edit(mut c, &value) }
		'type_item' {
			if item := type_item_from_json(&value) {
				type_item(mut c, &item) or { j_null() }
			} else {
				j_null()
			}
		}
		'call_item' { convert_call_item(mut c, &value) }
		'decode_semantic_tokens' {
			data := j_array(&value).map(signed_wire_number(&it))
			arr(decode_semantic_tokens(&data, c.enc, snap.text).map(json2.Any(it)))
		}
		'highlights', 'inlay_hints', 'code_lenses', 'document_links', 'document_colors' {
			arr(convert_decoration_list(mut c, path, &value, &kind, target.server.id))
		}
		else { return failure(.internal, 'unknown language-server conversion: ${kind}') }
	}
}

fn convert_decoration_list(mut c Conv, path &string, value &json2.Any, kind &string, server u64) []json2.Any {
	mut out := []json2.Any{}
	for item in j_array(value) {
		match *kind {
			'highlights' { out << highlight(mut c, path, &item) }
			'inlay_hints' { out << inlay_hint(mut c, path, &item) }
			'code_lenses' { out << code_lens(mut c, path, &item) }
			'document_links' {
				if link := document_link(mut c, path, &item) { out << link }
			}
			'document_colors' { out << document_color(mut c, path, server, &item) }
			else {}
		}
	}
	return out
}

fn convert_call_item(mut c Conv, value &json2.Any) json2.Any {
	node := field(value, 'item')
	outgoing := txt(value, 'direction') == 'outgoing'
	source := if outgoing { field(value, 'source') } else { j_clone(&node) }
	uri := txt(&source, 'uri')
	path, _ := lsp_uri_target(&uri)
	mut ranges := []json2.Any{}
	for range in array_field(value, 'ranges') {
		ranges << ide_range_json(c.range(&path, json_range(&range)))
	}
	mut item := call_item(mut c, &node, ranges) or { return j_null() }
	if outgoing { j_put(mut item, 'fromPath', json2.Any(path.clone())) }
	return item
}
