module main

import dapmanager
import x.json2

fn main() {
	mut manager := dapmanager.new()
	defer { manager.drop() }
	states := manager.set_breakpoints('window', '/project/main.v', [dapmanager.Breakpoint{ line: 7, enabled: true }]) or { panic(err) }
	assert states.len == 1 && !states[0].verified && states[0].line == 7
	arguments := dapmanager.launch_arguments(&dapmanager.LaunchConfig{ name: 'Native', adapter: 'codelldb', request: 'launch', program: '/project/app' }) or { panic(err) }
	typ := dapmanager.j_get(&arguments, 'type') or { panic('type missing') }
	assert dapmanager.j_string(&typ) or { '' } == 'lldb'
	frame := dapmanager.frame_from(&json2.Any({
		'id':     json2.Any(i64(4))
		'line':   json2.Any(u64(8))
		'column': json2.Any(u64(2))
	}))
	assert frame.line == 7 && frame.column == 1
	assert manager.sessions(none).len == 0
	println('dapmanager: native ownership smoke passed')
}
