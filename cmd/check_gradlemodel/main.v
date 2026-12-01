module main

import gradlemodel

fn main() {
	root := '.'
	dirs := gradlemodel.linked_dirs_cached(&root, ?[]string([]string{}))
	assert dirs.len == 0
}
