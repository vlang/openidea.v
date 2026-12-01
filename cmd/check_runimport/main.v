module main

import os
import runimport

fn main() {
	root := os.getwd()
	for entry in runimport.jetbrains_entries(&root, &map[string]string{}) {
		println(entry.name)
	}
}
