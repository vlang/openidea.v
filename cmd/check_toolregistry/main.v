module main

import toolregistry

fn main() {
	lsp := toolregistry.find('rust-analyzer') or { panic('rust-analyzer specification missing') }
	assert lsp.method.label() == 'rustup'
	fallback := lsp.fallback or { panic('expected release fallback') }
	assert fallback.label() == 'Open VSX'
}
