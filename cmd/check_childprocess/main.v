module main

import childprocess
import os

fn main() {
	assert childprocess.process_alive(u32(os.getpid()))
	name := 'gradle'
	assert childprocess.executable_names(&name, true, none).len == 4
}
