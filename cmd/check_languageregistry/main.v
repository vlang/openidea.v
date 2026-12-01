module main

import languageregistry

fn main() {
	registry := languageregistry.load(none) or { panic(err) }
	assert registry.all().len == 92
	path := 'Cargo.toml'
	assert registry.detect(&path, none) == 'toml'
	file := 'script'
	assert registry.detect(&file, '#!/usr/bin/python3') == 'python'
}
