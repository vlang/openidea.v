module main

import gitcli

fn main() {
	paths := ['first', 'second']
	assert gitcli.batch_paths(0, &paths, 10).len == 2
	args := []string{}
	assert gitcli.base_command_line_len(&args) > 0
}
