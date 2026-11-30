module main

import withost

fn main() {
	mut state := withost.new_store('check'.to_owned(), withost.HostApi{}, withost.SandboxServices{}, [], withost.Limits{})
	assert state.remaining() > 0
	path := '/native/project'
	withost.validate_ui_path(&path) or { panic(err) }
	state.drop()
	println('withost native ownership smoke passed')
}
