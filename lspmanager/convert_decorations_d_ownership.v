module lspmanager

import math
import x.json2

fn tooltip_text(raw &json2.Any) json2.Any {
	if raw is string { return json2.Any(raw.clone()) }
	return field(raw, 'value')
}

fn inlay_hint(mut c Conv, path &string, h &json2.Any) json2.Any {
	raw := field(h, 'label')
	mut labels := []string{}
	mut parts := []json2.Any{}
	if raw is []json2.Any {
		for part in raw {
			text := txt(&part, 'value')
			loc := field(&part, 'location')
			tip := field(&part, 'tooltip')
			labels << text.clone()
			parts << obj({
				'value':    json2.Any(text.clone())
				'tooltip':  tooltip_text(&tip)
				'location': if location := converted_location(mut c, &loc) {
					ide_location_json(&location)
				} else {
					j_null()
				}
			})
		}
	} else if raw is string {
		labels << raw.clone()
	}
	kind := match numeric_field(h, 'kind') {
		1 { 'type' }
		2 { 'parameter' }
		else { 'other' }
	}
	tip := field(h, 'tooltip')
	position := field(h, 'position')
	edits := field(h, 'textEdits')
	return obj({
		'position':     ide_pos_json(c.pos(path, json_pos(&position)))
		'label':        json2.Any(labels.join(''))
		'kind':         json2.Any(kind)
		'paddingLeft':  json2.Any(j_flag(h, 'paddingLeft'))
		'paddingRight': json2.Any(j_flag(h, 'paddingRight'))
		'tooltip':      tooltip_text(&tip)
		'parts':        arr(parts)
		'textEdits':    arr(c.text_edits(path, &edits))
	})
}

struct SemanticToken {
	value [5]u32
	order int
}

fn compare_tokens(a &SemanticToken, b &SemanticToken) int {
	for key in 0 .. 2 {
		if a.value[key] != b.value[key] {
			return if a.value[key] < b.value[key] { -1 } else { 1 }
		}
	}
	return a.order - b.order
}

fn add_saturated(a i64, b i64) i64 {
	if b > 0 && a > max_i64 - b { return max_i64 }
	if b < 0 && a < min_i64 - b { return min_i64 }
	return a + b
}

fn bounded_col(col i64) int {
	return if col > max_int { max_int } else { int(col) }
}

fn decode_semantic_tokens(data &[]i64, enc Encoding, text ?string) []u32 {
	mut out := []SemanticToken{cap: data.len / 5}
	mut line := i64(0)
	mut start := i64(0)
	for i := 0; i + 4 < data.len; i += 5 {
		dl := (*data)[i]
		ds := (*data)[i + 1]
		len := (*data)[i + 2]
		if dl == 0 {
			start = add_saturated(start, ds)
		} else {
			line = add_saturated(line, dl)
			start = ds
		}
		if line < 0 || line > 0xffffffff || start < 0 || start > 0xffffffff || len < 0 || len > 0xffffffff {
			continue
		}
		mut col := u32(start)
		mut width := u32(len)
		if enc != .utf16 {
			if source := text {
				row := document_line(&source, bounded_col(line))
				a, b := convert_offsets(&row, bounded_col(start), bounded_col(start + len), enc)
				col = u32(a)
				width = u32(b - a)
			}
		}
		out << SemanticToken{
			value: [u32(line), col, width, u32((*data)[i + 3]), u32((*data)[i + 4])]!
			order: i
		}
	}
	out.sort_with_compare(compare_tokens)
	mut flat := []u32{cap: out.len * 5}
	for i, token in out {
		if i == 0 || token.value != out[i - 1].value {
			for field in token.value { flat << field }
		}
	}
	return flat
}

fn signed_wire_number(value &json2.Any) i64 {
	return match value {
		i64 { value }
		i32 { i64(value) }
		int { i64(value) }
		i16 { i64(value) }
		i8 { i64(value) }
		u64 { i64(value) }
		u32 { i64(value) }
		u16 { i64(value) }
		u8 { i64(value) }
		f64 {
			if value >= f64(min_i64) && value < f64(max_i64) { i64(value) } else { 0 }
		}
		else { 0 }
	}
}

fn code_lens(mut c Conv, path &string, l &json2.Any) json2.Any {
	cmd := field(l, 'command')
	return obj({
		'range':   c.range_field(path, l, 'range')
		'command': if valid_command(&cmd) { command(&cmd) } else { j_null() }
	})
}

fn document_link(mut c Conv, path &string, link &json2.Any) ?json2.Any {
	target := j_text(link, 'target')?
	mut fragment := j_null()
	mut file := j_null()
	mut url := j_null()
	if p := lsp_uri_path(&target) {
		file = json2.Any(p)
		if at := target.index('#') {
			tail := target[at + 1..]
			decoded := decode_percent(&tail)
			if decoded != '' { fragment = json2.Any(decoded.runes().string()) }
		}
	} else {
		url = json2.Any(target.clone())
	}
	return obj({
		'range':    c.range_field(path, link, 'range')
		'path':     file
		'fragment': fragment
		'url':      url
		'tooltip':  field(link, 'tooltip')
	})
}

fn bounded_color(color &json2.Any, channel string) f32 {
	raw := field(color, channel)
	v := f32(j_number(&raw) or { 0.0 })
	if math.is_nan(v) || math.is_inf(v, 0) { return 0.0 }
	if v < 0 { return 0.0 }
	if v > 1 { return 1.0 }
	return v
}

fn document_color(mut c Conv, path &string, server u64, item &json2.Any) json2.Any {
	color := field(item, 'color')
	return obj({
		'range':  c.range_field(path, item, 'range')
		'red':    json2.Any(bounded_color(&color, 'red'))
		'green':  json2.Any(bounded_color(&color, 'green'))
		'blue':   json2.Any(bounded_color(&color, 'blue'))
		'alpha':  json2.Any(bounded_color(&color, 'alpha'))
		'server': json2.Any(server)
	})
}

fn color_presentation(mut c Conv, path &string, range Range, p &json2.Any) json2.Any {
	label := txt(p, 'label')
	main := field(p, 'textEdit')
	first := if main is json2.Null {
		obj({
			'range':   ide_range_json(range)
			'newText': json2.Any(label.clone())
		})
	} else {
		c.text_edit(path, &main)
	}
	mut edits := [first]
	extras := field(p, 'additionalTextEdits')
	for extra in c.text_edits(path, &extras) {
		edits << j_clone(&extra)
	}
	return obj({
		'label': json2.Any(label)
		'edits': arr(edits)
	})
}
