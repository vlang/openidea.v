module main

import lspmanager

fn main() {
	m := lspmanager.new('.'.to_owned(), []lspmanager.LanguageDefinition{})
	cloned := m.clone()
	assert cloned.servers().len == 0
	println('lspmanager ownership state passed')
}
