module main

import vcscommands

fn main() {
	mut h := vcscommands.new(vcscommands.HostConfig{})
	defer { h.drop() }
	assert h.active_requests() == 0
	println('vcscommands native smoke passed')
}
