module main

import toolsmanager

fn main() {
	assert toolsmanager.npm_name('typescript@6'.to_owned()) == 'typescript'
	assert toolsmanager.parse_version('tool v1.2.3'.to_owned()) or { '' } == '1.2.3'
	println('toolsmanager: native installer policies ready')
}
