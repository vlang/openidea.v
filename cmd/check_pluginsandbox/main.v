module main

import os
import pluginsandbox

fn main() {
	root := os.getwd()
	path := '.'
	assert pluginsandbox.inside_root(&root, &path) or { false }
}
