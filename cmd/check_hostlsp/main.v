module main

import hostlsp

fn main() {
	host := hostlsp.new([hostlsp.Project{ window: 'main', root: '/p', trusted: true }], hostlsp.Services{})
	peer := host.clone()
	cancel := host.begin_request(7)
	peer.cancel_request(7)
	assert cancel.is_cancelled()
	host.end_request(7)
	assert peer.request_count() == 0
	word := hostlsp.completion_word_at('😀 x.ab', hostlsp.Pos{ col: 7 }) or { panic('word missing') }
	assert word.before == '😀 x.'
	kind := hostlsp.plugin_completion_kind('type-parameter') or { panic('kind missing') }
	assert kind == .type_parameter
	location := hostlsp.Location{ path: '/p/a' }
	merged := hostlsp.merge_language_locations([location.clone()], [location.clone()])
	assert merged.len == 1
	if _ := hostlsp.lsp_virtual_document(&host, 'main', 'jdt://contents/Class') {
		panic('missing imported engine reported success')
	} else {
		if err is hostlsp.HostError {
			assert err.kind == .unavailable
		} else {
			panic(err)
		}
	}
	println('hostlsp smoke: PASS (requests, ownership, UTF-16 completion, merging, unavailable engine)')
}
