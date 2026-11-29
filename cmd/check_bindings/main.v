module main

import bindings

fn main() {
	mut client := bindings.new_commands(bindings.MissingHost{})
	client.agent_archive('ownership-smoke'.to_owned()) or {
		assert err.msg() == 'native host command "agent_archive" is not translated yet'
		println('OpenIDEA V bindings compiled with ownership; missing backend reported explicitly.')
		return
	}
	panic('the missing native host must never fabricate a successful reply')
}
