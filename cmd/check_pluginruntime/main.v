module main

import pluginruntime

fn main() {
	version := pluginruntime.host_api()
	assert version.major == 1 && version.minor == 19
	assert pluginruntime.clip('hello'.to_owned(), 2) == 'he'
	println('pluginruntime native ownership smoke passed')
}
