module hostlsp

import os
import x.json2

pub fn lsp_inlay_hints(h &Host, window string, doc u64, range Range) ![]ProtocolValue {
	h.require_trust(window.clone()) or { return err }
	if d := plugin_providers(h, window.clone(), doc, .inlay_hints) {
		worker := spawn answer_worker(h.clone(), .inlay_hints, Call{ window: window.clone(), doc: doc, range: range }, new_cancellation_token())
		p := h.optional_plugin(.inlay_hints, Call{ window: window.clone(), doc: doc, provider: d, range: range })
		server := worker.wait()
		if p.values.len > 0 {
			r := provider_server(&server) or { return err }
			merged := h.cell.get().services.merge(.inlay_hints, &r, &p, range) or { return err }
			return merged.values.clone()
		}
		r := server.unwrap() or { return err }
		return r.values.clone()
	}
	r := h.query(.inlay_hints, Call{ window: window.clone(), doc: doc, range: range }) or { return err }
	return r.values.clone()
}

pub fn lsp_semantic_tokens(h &Host, window string, doc u64) !Maybe[ProtocolValue] {
	h.require_trust(window.clone()) or { return err }
	if d := plugin_providers(h, window.clone(), doc, .semantic_tokens) {
		worker := spawn answer_worker(h.clone(), .semantic_tokens, Call{ window: window.clone(), doc: doc }, new_cancellation_token())
		p := h.optional_plugin(.semantic_tokens, Call{ window: window.clone(), doc: doc, provider: d })
		server := worker.wait()
		if p.values.len > 0 {
			r := provider_server(&server) or { return err }
			merged := h.cell.get().services.merge(.semantic_tokens, &r, &p, Range{}) or { return err }
			return Maybe[ProtocolValue]{ value: merged.optional_value }
		}
		r := server.unwrap() or { return err }
		return Maybe[ProtocolValue]{ value: r.optional_value }
	}
	r := h.query(.semantic_tokens, Call{ window: window.clone(), doc: doc }) or { return err }
	return Maybe[ProtocolValue]{ value: r.optional_value }
}

pub fn lsp_code_lens(h &Host, window string, doc u64) ![]CodeLens {
	h.require_trust(window.clone()) or { return err }
	server := h.simple_answer(.code_lens, Call{ window: window.clone(), doc: doc })
	if d := plugin_providers(h, window.clone(), doc, .code_lenses) {
		p := h.optional_plugin(.code_lenses, Call{ window: window, doc: doc, provider: d })
		r := provider_server(&server) or { return err }
		mut out := r.lenses.clone()
		for i in p.lenses {
			argument := if text := i.argument { json2.Any(text).json_str() } else { 'null' }
			out << CodeLens{ range: i.range, command: Command{ title: i.title.clone(), command: 'openidea.plugin-language:${i.plugin}:${i.command}', arguments: [json2.Any(argument)] } }
		}
		return out.clone()
	}
	r := server.unwrap() or { return err }
	return r.lenses.clone()
}

fn virtual_uri(path string) bool {
	index := path.index(':') or { return false }
	if index < 2 { return false }
	scheme := path[..index]
	if scheme.to_lower() == 'file' || !scheme[0].is_letter() { return false }
	for b in scheme.bytes() {
		if !(b.is_letter() || b.is_digit() || b in [`+`, `-`, `.`]) { return false }
	}
	return true
}

pub fn lsp_document_links(h &Host, window string, doc u64) ![]DocumentLink {
	h.require_trust(window.clone()) or { return err }
	server := h.simple_answer(.document_links, Call{ window: window.clone(), doc: doc })
	if d := plugin_providers(h, window.clone(), doc, .document_links) {
		project := h.project(window.clone()) or { return err }
		p := h.optional_plugin(.document_links, Call{ window: window, doc: doc, provider: d })
		r := provider_server(&server) or { return err }
		mut out := r.links.clone()
		for item in p.links {
			url := item.target.starts_with('https://') || item.target.starts_with('http://')
			if !url && virtual_uri(item.target.clone()) { continue }
			if url {
				out << DocumentLink{ range: item.range, url: item.target.clone() }
			} else {
				path := if os.is_abs_path(item.target.clone()) {
					item.target.clone()
				} else {
					os.join_path(project.root.clone(), item.target.clone())
				}
				out << DocumentLink{ range: item.range, path: path }
			}
		}
		return out.clone()
	}
	r := server.unwrap() or { return err }
	return r.links.clone()
}

pub fn plugin_language_visuals(h &Host, window string, doc u64) !PluginLanguageVisuals {
	h.require_trust(window.clone()) or { return err }
	p := h.project(window.clone()) or { return err }
	snap := h.snapshot(window.clone(), doc) or { return err }
	generation := h.query(.injection_generation, Call{ window: window.clone() }) or { return err }
	d := ProviderDocument{ path: snap.path.clone(), language: snap.language.clone(), text: snap.text.clone(), version: u64(snap.version) }
	mut out := PluginLanguageVisuals{ version: d.version }
	if d.text.len <= max_document_bytes && h.cell.get().services.has_plugins() {
		call := Call{ window: window.clone(), doc: doc, provider: d.clone(), root: p.root.clone() }
		out.injections = h.optional_plugin(.injections, call.clone()).injections.clone()
		out.colors = h.optional_plugin(.colors, call.clone()).colors.clone()
		out.gutter_actions = h.optional_plugin(.gutter_actions, call.clone()).visuals.clone()
		out.hover_actions = h.optional_plugin(.hover_actions, call.clone()).visuals.clone()
	}
	h.query(.set_injections, Call{ window: window.clone(), doc: doc, version: snap.version, generation: generation.generation, injections: out.injections.clone() }) or { h.warn(window.clone(), err.msg()) }
	return out.clone()
}

pub fn plugin_color_presentations(h &Host, window string, doc u64, plugin string, color PluginColor) ![]string {
	h.require_trust(window.clone()) or { return err }
	snap := h.snapshot(window.clone(), doc) or { return err }
	if pos_before(color.range.end, color.range.start) {
		return failure(.invalid, 'Invalid color range')
	}
	for pos in [color.range.start, color.range.end] {
		utf16_offset(snap.text.clone(), pos) or { return failure(.invalid, 'Invalid color range') }
	}
	if !h.cell.get().services.has_plugins() { return []string{} }
	d := ProviderDocument{ path: snap.path.clone(), language: snap.language.clone(), text: snap.text.clone(), version: u64(snap.version) }
	r := h.optional_plugin(.color_presentations, Call{ window: window, doc: doc, plugin: plugin, provider: d, plugin_color: color })
	return r.strings.clone()
}

pub fn plugin_formatters(h &Host) ![]ProtocolValue {
	if !h.cell.get().services.has_plugins() { return []ProtocolValue{} }
	p := h.optional_plugin(.formatter_choices, Call{})
	return p.values.clone()
}
