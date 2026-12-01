module lspmanager

import x.json2

fn goto_response(mut c Conv, value &json2.Any) []Location {
	items := if value is []json2.Any {
		j_array(value)
	} else {
		[j_clone(value)]
	}
	mut out := []Location{}
	for item in items {
		if location := converted_location(mut c, &item) {
			out << location
		}
	}
	dedup_locations(mut out)
	return out
}

fn converted_location(mut c Conv, value &json2.Any) ?Location {
	if uri := j_text(value, 'targetUri') {
		return c.location(&uri, range_in(value, 'targetSelectionRange'))
	}
	if uri := j_text(value, 'uri') {
		return c.location(&uri, range_in(value, 'range'))
	}
	if path := j_text(value, 'path') {
		range := c.range(&path, range_in(value, 'range'))
		return c.map_location(Location{ path: path, range: range })
	}
	return none
}

fn dedup_locations(mut values []Location) {
	mut canonical_paths := map[string]string{}
	mut out := []Location{}
	mut seen := map[string]bool{}
	for loc in values {
		mut path := loc.path.clone()
		if loc.uri == none {
			if found := canonical_paths[path] {
				path = found.clone()
			} else {
				real := canonical(path.clone())
				canonical_paths[path] = real.clone()
				path = real.clone()
			}
		}
		next := Location{ path: path, range: loc.range, uri: loc.uri }
		key := location_key(&next)
		if key !in seen {
			seen[key] = true
			out << next
		}
	}
	values = out.clone()
}

fn location_key(loc &Location) string {
	uri := loc.uri or { '' }
	r := loc.range
	return '${loc.path.len}:${loc.path}${loc.uri != none}:${uri.len}:${uri}:${r.start.line}:${r.start.col}:${r.end.line}:${r.end.col}'
}

fn ide_location_json(location &Location) json2.Any {
	return obj({
		'path':  json2.Any(location.path.clone())
		'range': ide_range_json(location.range)
		'uri':   if uri := location.uri { json2.Any(uri.clone()) } else { j_null() }
	})
}

fn highlight(mut c Conv, path &string, h &json2.Any) json2.Any {
	kind := match numeric_field(h, 'kind') {
		2 { 'read' }
		3 { 'write' }
		else { 'text' }
	}
	return obj({
		'range': c.range_field(path, h, 'range')
		'kind':  json2.Any(kind)
	})
}

struct OutlineNode implements IClone {
	name      string
	detail    json2.Any
	kind      string
	range     Range
	selection Range
	order     int
mut:
	children []OutlineNode
}

fn document_symbols(mut c Conv, path &string, response &json2.Any) []json2.Any {
	items := j_array(response)
	mut nodes := []OutlineNode{}
	flat := items.len > 0 && j_has(&items[0], 'location')
	for i, item in items {
		if flat {
			location := field(&item, 'location')
			uri := txt(&location, 'uri')
			target, _ := lsp_uri_target(&uri)
			if target != *path { continue }
			range := c.range(path, range_in(&location, 'range'))
			nodes << OutlineNode{
				name:      txt(&item, 'name')
				detail:    field(&item, 'containerName')
				kind:      symbol_kind(numeric_field(&item, 'kind'))
				range:     range
				selection: range
				order:     i
			}
		} else if j_has(&item, 'range') {
			nodes << document_symbol(mut c, path, &item)
		}
	}
	if flat {
		nodes.sort_with_compare(compare_outline)
		return outline_json(nest(&nodes))
	}
	return outline_json(nodes.clone())
}

fn document_symbol(mut c Conv, path &string, item &json2.Any) OutlineNode {
	mut children := []OutlineNode{}
	for child in array_field(item, 'children') {
		children << document_symbol(mut c, path, &child)
	}
	detail := txt(item, 'detail')
	return OutlineNode{
		name:      txt(item, 'name')
		detail:    if detail != '' { json2.Any(detail.clone()) } else { j_null() }
		kind:      symbol_kind(numeric_field(item, 'kind'))
		range:     c.range(path, range_in(item, 'range'))
		selection: c.range(path, range_in(item, 'selectionRange'))
		children:  children
	}
}

fn outline_json(nodes []OutlineNode) []json2.Any {
	mut out := []json2.Any{cap: nodes.len}
	for node in nodes {
		out << obj({
			'name':            json2.Any(node.name.clone())
			'detail':          j_clone(&node.detail)
			'kind':            json2.Any(node.kind.clone())
			'range':           ide_range_json(node.range)
			'selection_range': ide_range_json(node.selection)
			'children':        arr(outline_json(node.children.clone()))
			'visibility':      j_null()
		})
	}
	return out
}

fn compare_outline(a &OutlineNode, b &OutlineNode) int {
	if a.range.start != b.range.start {
		return if strict_pos_before(a.range.start, b.range.start) { -1 } else { 1 }
	}
	if a.range.end != b.range.end {
		return if strict_pos_before(b.range.end, a.range.end) { -1 } else { 1 }
	}
	return a.order - b.order
}

fn contains_outline(outer Range, inner Range) bool {
	return outer != inner && pos_before(outer.start, inner.start) && pos_before(inner.end, outer.end)
}

fn nest(sorted &[]OutlineNode) []OutlineNode {
	nodes, _ := nest_outline(sorted, 0, none)
	return nodes
}

fn nest_outline(sorted &[]OutlineNode, start int, parent ?Range) ([]OutlineNode, int) {
	mut index := start
	mut out := []OutlineNode{}
	for index < sorted.len {
		mut node := sorted[index].clone()
		if bounds := parent {
			if !contains_outline(bounds, node.range) { break }
		}
		children, next := nest_outline(sorted, index + 1, node.range)
		index = next
		node.children = children.clone()
		out << node
	}
	return out, index
}

fn workspace_symbols(mut c Conv, value &json2.Any) []json2.Any {
	mut out := []json2.Any{}
	for item in j_array(value) {
		raw := field(&item, 'location')
		location := if j_has(&raw, 'range') {
			converted_location(mut c, &raw) or { continue }
		} else {
			uri := j_text(&raw, 'uri') or { continue }
			path, virtual_uri := lsp_uri_target(&uri)
			c.map_location(Location{ path: path, uri: virtual_uri }) or { continue }
		}
		out << obj({
			'name':      json2.Any(txt(&item, 'name'))
			'kind':      json2.Any(symbol_kind(numeric_field(&item, 'kind')))
			'container': field(&item, 'containerName')
			'location':  ide_location_json(&location)
		})
	}
	return out
}

fn call_item(mut c Conv, item &json2.Any, from_ranges []json2.Any) ?json2.Any {
	uri := j_text(item, 'uri') or { return none }
	path, virtual_uri := lsp_uri_target(&uri)
	return obj({
		'name':           json2.Any(txt(item, 'name'))
		'kind':           json2.Any(symbol_kind(numeric_field(item, 'kind')))
		'detail':         field(item, 'detail')
		'path':           json2.Any(path.clone())
		'uri':            if u := virtual_uri { json2.Any(u.clone()) } else { j_null() }
		'range':          c.range_field(&path, item, 'range')
		'selectionRange': c.range_field(&path, item, 'selectionRange')
		'fromRanges':     arr(from_ranges)
		'fromPath':       j_null()
	})
}

fn type_item_from_json(value &json2.Any) ?json2.Any {
	if j_text(value, 'uri') == none || j_text(value, 'name') == none { return none }
	kind := field(value, 'kind')
	range := field(value, 'range')
	selection := field(value, 'selectionRange')
	if !valid_lsp_u32(&kind) || !protocol_range_valid(&range) || !protocol_range_valid(&selection) {
		return none
	}
	mut item := j_object(value)
	item.delete('tags')
	return obj(item)
}

fn type_item(mut c Conv, value &json2.Any) ?json2.Any {
	return call_item(mut c, value, []json2.Any{})
}

fn signature_help(enc Encoding, raw &json2.Any) json2.Any {
	items := array_field(raw, 'signatures')
	if items.len == 0 { return j_null() }
	active := numeric_field(raw, 'activeSignature')
	index := if active >= items.len {
		items.len - 1
	} else if active < 0 {
		0
	} else {
		active
	}
	selected := j_clone(&items[index])
	parameter := j_get(&selected, 'activeParameter') or { j_null() }
	active_parameter := if parameter is json2.Null {
		numeric_field(raw, 'activeParameter')
	} else {
		integer(&parameter)
	}
	mut signatures := []json2.Any{}
	for item in items {
		label := txt(&item, 'label')
		mut search_from := 0
		mut parameters := []json2.Any{}
		for param in array_field(&item, 'parameters') {
			p := field(&param, 'label')
			mut a := 0
			mut b := 0
			if p is []json2.Any {
				if p.len == 2 {
					a, b = convert_offsets(&label, integer(&p[0]), integer(&p[1]), enc)
				}
			} else if p is string {
				if index_of_label := label.index_after(p.clone(), search_from) {
					search_from = index_of_label + p.len
					a, b = convert_offsets(&label, index_of_label, search_from, .utf8)
				}
			}
			parameters << arr([json2.Any(a), json2.Any(b)])
		}
		raw_doc := field(&item, 'documentation')
		signatures << obj({
			'label':         json2.Any(label.clone())
			'documentation': documentation(&raw_doc)
			'parameters':    arr(parameters)
		})
	}
	return obj({
		'signatures':      arr(signatures)
		'activeSignature': json2.Any(index)
		'activeParameter': json2.Any(active_parameter)
	})
}
