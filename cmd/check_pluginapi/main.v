module main

import pluginapi

fn main() {
	s := pluginapi.new_shared()
	c := s.clone()
	s.put('a'.to_owned(), 'b'.to_owned())
	key := 'a'.to_owned()
	assert c.value(&key) or { panic('missing') } == 'b'
	println('pluginapi ownership state passed')
}
