module main

import sdkapply

fn main() {
	s := sdkapply.Settings{}
	assert sdkapply.setting_path('/project', 'sdk')? == '/project/sdk'
	assert sdkapply.tsdk('/project', &s) == none
}
