module main

import vcswrite

fn main() {
	options := vcswrite.commit_metadata_flags(true, false, none, none)
	assert options == ['--signoff', '--no-verify']
	println('vcswrite: native write coordination available')
}
