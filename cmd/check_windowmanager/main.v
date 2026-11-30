module main

import windowmanager

fn main() {
	assert windowmanager.next_label(['main', 'project-1']) == 'project-2'
	label := 'settings-main'
	action := 'file.newFile'
	assert windowmanager.menu_destination(label, action).label == 'main'
}
