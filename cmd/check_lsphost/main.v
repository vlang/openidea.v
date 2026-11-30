module main

import lsphost
import lspmanager

fn main() {
	h := lsphost.new()
	p := lsphost.new_project(lsphost.ProjectConfig{ root: '.'.to_owned(), window: 'main'.to_owned() }, lspmanager.new('.'.to_owned(), []lspmanager.LanguageDefinition{}))
	h.add_project(p)
	token := h.begin_request(7)
	h.cancel_request(7)
	assert token.is_cancelled()
	h.end_request(7)
	assert h.active_requests() == 0
	println('lsphost ownership state passed')
}
